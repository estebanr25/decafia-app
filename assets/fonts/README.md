# Fonts

The app bundles the same type families as the landing page. All are licensed
under the SIL Open Font License 1.1 (full texts in `licenses/`, also shown in
the app's license page).

| File | Source | Changes |
|---|---|---|
| `Archivo-{Regular,Medium,SemiBold,Bold}.ttf` | `google/fonts` `ofl/archivo/Archivo[wdth,wght].ttf` | Static instances at wdth 100, wght 400/500/600/700; subset to Latin |
| `ArchivoDisplay-Bold.ttf` | same | Static instance wdth 108, wght 720; renamed family "Archivo Display"; subset to Latin |
| `ArchivoDisplay-ExtraBold.ttf` | same | Static instance wdth 118, wght 800; renamed family "Archivo Display"; subset to Latin |
| `SourceSerif4-Italic.ttf` | `google/fonts` `ofl/sourceserif4/SourceSerif4-Italic[opsz,wght].ttf` | Static instance opsz 16, wght 400; subset to Latin |
| `IBMPlexMono-{Regular,Medium}.ttf` | `google/fonts` `ofl/ibmplexmono/` | **Unmodified.** "Plex" is a Reserved Font Name, so these files must not be subset or altered |

Archivo and Source Serif 4 declare no Reserved Font Name, so modified
(instanced/subset) versions may keep their names. Static instances were made
with fontTools `varLib.instancer` because Flutter does not map `FontWeight`
to a variable font's `wght` axis on every renderer.

Latin subset: U+0000-00FF, U+0131, U+0152-0153, U+02BB-02BC, U+02C6, U+02DA,
U+02DC, U+0304, U+0308, U+0329, U+2000-206F, U+20AC, U+2122, U+2190-2199,
U+2212, U+2215, U+2713, U+FEFF, U+FFFD.
