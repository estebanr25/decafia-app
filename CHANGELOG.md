# Changelog

## 2.0.0+2 — unreleased

Complete redesign on branch `redesign/v2`.

### Model and analysis
- Official model `decafia_grouped_v1` (3 classes) through ONNX Runtime 1.23.2
  (`onnxruntime_v2`, 16 KB page-size compliant). Preprocessing and
  post-processing reproduce Ultralytics exactly (letterbox, cv2 bilinear
  resize, EXIF orientation, conf > 0.50, class-wise NMS); verified by parity
  tests on test-split images.
- Honest failure states (timeout, error, missing model); nothing is saved on
  failure. "Sin detecciones" is a normal result, never "healthy".

### Data
- SQLite schema v2 with detections, model id and hash, timing and app
  version; old rows kept and labelled "modelo anterior".
- Photos copied into app storage (the old app kept cache paths that Android
  could delete). Automatic save with undo; delete with undo in Historial.
- GPS never blocks the analysis; permission asked once after an explanation.
  Rows carrying the old fixed fallback coordinate are flagged as not real.

### Content
- All text reviewed: approved identities for the three classes, "Picudo" as
  the display name for `coco`, descriptions only from cited Cenicafé chapters,
  disclaimer on every result. Removed unsourced doses, prices, deadlines,
  loss figures, severity labels, wrong insect taxonomy and claims about
  diseases the model does not detect.
- Acerca de with the exact test metrics, model hash, data credits, licences
  and privacy.

### Design
- Visual identity of the landing page: herbarium paper, ink and cyanotype
  blue; Archivo, IBM Plex Mono and Source Serif 4; hairlines instead of
  shadows; WCAG AA contrast checked in tests.
- Four destinations (Inicio, Historial, Mapa, Guía) and an "Analizar hoja"
  button; onboarding; detection boxes on the photo with zoom; sharing as a
  PNG without metadata; scan-line progress; shared-axis transitions;
  reduced-motion respected.
- Launcher icon (adaptive and themed) and splash from the landing mark;
  app name "DECAF IA".

### Android
- Flutter 3.29.3, minSdk 24, compileSdk and targetSdk 36.
- Permissions reduced to location and internet; backups disabled.
- Release signing through `android/key.properties`.
