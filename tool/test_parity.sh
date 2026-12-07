#!/usr/bin/env bash
# Runs the ML tests on a Linux host, including the end-to-end parity layer (C),
# which needs the ONNX Runtime shared library shipped inside the `onnxruntime_v2`
# plugin. Requires assets/models/decafia_grouped_v1_best.onnx.
set -euo pipefail
cd "$(dirname "$0")/.."

ort_root=$(python3 -c "
import json
cfg = json.load(open('.dart_tool/package_config.json'))
print(next(p['rootUri'] for p in cfg['packages'] if p['name'] in ('onnxruntime_v2', 'onnxruntime')).replace('file://', ''))
")
lib_dir="$ort_root/linux"
if ! ls "$lib_dir"/libonnxruntime.so* > /dev/null 2>&1; then
  echo "No Linux ONNX Runtime library under $lib_dir" >&2
  exit 1
fi
# The plugin opens the versioned soname directly.
export LD_LIBRARY_PATH="$lib_dir${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
# Default to the ML tests when no test path is given.
has_path=0
for a in "$@"; do [[ "$a" == test/* ]] && has_path=1; done
[[ $has_path -eq 0 ]] && set -- "$@" test/ml
flutter test "$@"
