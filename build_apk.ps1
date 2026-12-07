#Requires -Version 5.1
<#
.SYNOPSIS
    Builds the DECAF IA Android app (APK or App Bundle) on Windows.

.DESCRIPTION
    - Locates flutter and a JDK (Android Studio JBR preferred) and sets JAVA_HOME.
    - Refuses to build if the official model is missing or its SHA-256 does not match.
    - Runs native tools through Invoke-Native, so stderr output (java -version,
      Gradle warnings) is logged instead of aborting the script. Success or failure
      is decided by the exit code only.

.EXAMPLE
    .\build_apk.ps1                      # release APK (universal)
    .\build_apk.ps1 -Mode profile        # profile APK, for performance measurements
    .\build_apk.ps1 -SplitPerAbi         # one APK per ABI
    .\build_apk.ps1 -Bundle              # release App Bundle (.aab)
#>
[CmdletBinding()]
param(
    [ValidateSet('debug', 'profile', 'release')]
    [string]$Mode = 'release',
    [switch]$SplitPerAbi,
    [switch]$Bundle,
    [switch]$Doctor
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ProjectDir   = $PSScriptRoot
$LogFile      = Join-Path $ProjectDir 'build_apk_log.txt'
$ModelPath    = Join-Path $ProjectDir 'assets\models\decafia_grouped_v1_best.onnx'
$ModelSha256  = '3fe3e5d9f78c20df39576f0e36934726e358c0073cb3bd0402b26650422ecadf'
$ModelUrl     = 'https://huggingface.co/estebanr25/decafia/resolve/main/decafia_grouped_v1_best.onnx'
$BuildStart   = Get-Date

try { Stop-Transcript | Out-Null } catch { }
Start-Transcript -Path $LogFile -Force | Out-Null

function Write-Step { param([int]$n, [string]$msg) Write-Host "`n[STEP $n] $msg" -ForegroundColor Cyan }
function Write-Ok   { param([string]$msg) Write-Host "  OK  $msg" -ForegroundColor Green }
function Write-Info { param([string]$msg) Write-Host "  >>  $msg" }
function Write-Warn { param([string]$msg) Write-Host "  !!  $msg" -ForegroundColor Yellow }

function Fail {
    param([string]$msg)
    Write-Host "`n[FAILED] $msg" -ForegroundColor Red
    Write-Host "  Full log: $LogFile" -ForegroundColor Yellow
    try { Stop-Transcript | Out-Null } catch { }
    exit 1
}

# Runs a native executable, echoes every output line (stdout and stderr) and
# returns its exit code. With $ErrorActionPreference = 'Stop', Windows
# PowerShell 5.1 turns redirected stderr lines into terminating
# NativeCommandError records; the local 'Continue' prevents that.
function Invoke-Native {
    param([string]$Exe, [string[]]$Arguments)
    $ErrorActionPreference = 'Continue'
    & $Exe @Arguments 2>&1 | ForEach-Object { Write-Host "  $_" }
    return $LASTEXITCODE
}

Write-Host ('=' * 70) -ForegroundColor Magenta
Write-Host "  DECAF IA build ($Mode)  -  $($BuildStart.ToString('yyyy-MM-dd HH:mm:ss'))" -ForegroundColor Magenta
Write-Host ('=' * 70) -ForegroundColor Magenta

# --- STEP 1: flutter --------------------------------------------------------
Write-Step 1 'Locating flutter'
$flutterCmd = Get-Command 'flutter.bat' -ErrorAction SilentlyContinue
if (-not $flutterCmd) { $flutterCmd = Get-Command 'flutter' -ErrorAction SilentlyContinue }
if (-not $flutterCmd) {
    foreach ($candidate in @('C:\flutter\bin\flutter.bat', 'C:\src\flutter\bin\flutter.bat',
                             (Join-Path $env:USERPROFILE 'flutter\bin\flutter.bat'))) {
        if (Test-Path $candidate) { $flutterCmd = Get-Command $candidate; break }
    }
}
if (-not $flutterCmd) { Fail 'Flutter SDK not found. Add flutter\bin to PATH (expected version 3.27.4).' }
$flutter = $flutterCmd.Source
Write-Ok "Using $flutter"
if ((Invoke-Native $flutter @('--version')) -ne 0) { Fail 'flutter --version failed.' }

# --- STEP 2: JDK --------------------------------------------------------------
Write-Step 2 'Locating a JDK'
$javaHome = $null
$asJbr = 'C:\Program Files\Android\Android Studio\jbr'
if (Test-Path (Join-Path $asJbr 'bin\java.exe')) {
    $javaHome = $asJbr
} elseif ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME 'bin\java.exe'))) {
    $javaHome = $env:JAVA_HOME
}
if (-not $javaHome) { Fail 'No JDK found. Install Android Studio (bundled JBR) or set JAVA_HOME to a JDK 17/21.' }
$env:JAVA_HOME = $javaHome
Write-Ok "JAVA_HOME = $javaHome"
# java -version prints to stderr by design; Invoke-Native keeps that from aborting.
if ((Invoke-Native (Join-Path $javaHome 'bin\java.exe') @('-version')) -ne 0) { Fail 'java -version failed.' }

# --- STEP 3: model ------------------------------------------------------------
Write-Step 3 'Checking the official model'
if (-not (Test-Path $ModelPath)) {
    Fail "Model not found: $ModelPath`n  Download it from $ModelUrl into assets\models\ and run again."
}
$actualSha = (Get-FileHash -Algorithm SHA256 -Path $ModelPath).Hash.ToLowerInvariant()
if ($actualSha -ne $ModelSha256) {
    Fail "Model SHA-256 mismatch.`n  expected $ModelSha256`n  actual   $actualSha"
}
Write-Ok "decafia_grouped_v1_best.onnx  SHA-256 $actualSha"

$staleModels = @(Get-ChildItem -Path (Join-Path $ProjectDir 'assets\models') -Filter '*.onnx' |
                 Where-Object { $_.Name -ne 'decafia_grouped_v1_best.onnx' })
if ($staleModels.Count -gt 0) {
    Write-Warn ('Other .onnx files in assets\models (not bundled, but move them out): ' +
                (($staleModels | ForEach-Object { $_.Name }) -join ', '))
}

# --- STEP 4: build ------------------------------------------------------------
Set-Location $ProjectDir
if ($Doctor) {
    Write-Step 4 'flutter doctor -v'
    $null = Invoke-Native $flutter @('doctor', '-v')
}

if ($Mode -eq 'release' -and -not (Test-Path (Join-Path $ProjectDir 'android\key.properties'))) {
    Write-Warn 'android\key.properties not found: this release build is NOT signed with your upload key.'
}

$target = 'apk'
if ($Bundle) { $target = 'appbundle' }
$buildArgs = @('build', $target, "--$Mode")
if ($SplitPerAbi -and -not $Bundle) { $buildArgs += '--split-per-abi' }

Write-Step 5 ("flutter " + ($buildArgs -join ' '))
if ((Invoke-Native $flutter $buildArgs) -ne 0) { Fail 'flutter build failed. Review the output above.' }

# --- STEP 6: report -----------------------------------------------------------
Write-Step 6 'Artifacts'
$outDirs = @((Join-Path $ProjectDir 'build\app\outputs\flutter-apk'),
             (Join-Path $ProjectDir 'build\app\outputs\bundle'))
$artifacts = @()
foreach ($dir in $outDirs) {
    if (Test-Path $dir) {
        $artifacts += @(Get-ChildItem -Path $dir -Recurse -Include '*.apk', '*.aab' |
                        Where-Object { $_.LastWriteTime -ge $BuildStart.AddSeconds(-5) })
    }
}
if ($artifacts.Count -eq 0) { Fail 'The build reported success but produced no new .apk/.aab.' }
foreach ($a in $artifacts) {
    Write-Ok ('{0}  {1:N1} MB' -f $a.FullName, ($a.Length / 1MB))
}

$elapsed = (Get-Date) - $BuildStart
Write-Host ("`nBuild finished in {0:N0} min {1:N0} s. Log: {2}" -f [math]::Floor($elapsed.TotalMinutes), ($elapsed.TotalSeconds % 60), $LogFile) -ForegroundColor Green
Write-Host '  Install on a connected phone:  adb install -r <apk>' -ForegroundColor Cyan
try { Stop-Transcript | Out-Null } catch { }
