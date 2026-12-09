# DECAF IA — Android app

Offline detection of coffee-leaf problems from a photo: **roya** (*Hemileia
vastatrix*), **picudo** (leaf perforations attributed to adult weevils,
Curculionidae) and **minador** (*Leucoptera coffeella*). The model runs on the
phone; nothing is uploaded. UI in Spanish (Colombia).

> Support tool. It does not replace a technician's assessment.

- Website: <https://decaf-ia.netlify.app>
- Dataset: CoffeeLeaf-CO v2.1.0, Zenodo, doi:[10.5281/zenodo.24691602](https://doi.org/10.5281/zenodo.24691602) (CC BY 4.0)
- Model weights: <https://huggingface.co/estebanr25/decafia> (AGPL-3.0)

## What the app shows

| | |
|---|---|
| Classes | Roya, Picudo (internal key `coco`), Minador. "Healthy" is not a class: an empty result is shown as **Sin detecciones** |
| Model | `decafia_grouped_v1` (YOLOv8m, ONNX FP32, 640 px), SHA-256 `3fe3e5d9f78c20df39576f0e36934726e358c0073cb3bd0402b26650422ecadf` |
| Thresholds | confidence > 0.50, class-wise NMS IoU 0.50, max 300 detections (the parity tests run Ultralytics with the same settings) |
| Test metrics (split_grouped_v1, 356 images) | mAP50 0.929 / mAP50-95 0.734 — roya 0.841 / 0.537, picudo 0.962 / 0.795, minador 0.985 / 0.871 |

These are the only figures the app displays (`lib/content/model_card.dart`).
All user-facing text lives in `lib/copy/strings.dart` and
`lib/content/leaf_classes.dart`; descriptions come only from cited Cenicafé
chapters, and the app gives no doses, prices, deadlines or severity labels.

## Screens

Inicio · Historial · Mapa · Guía, plus the main action **Analizar hoja**
(camera or gallery → preview → analysis → result saved automatically, with
undo). The result draws the boxes on the photo (pinch to zoom) and can be
shared as a PNG without metadata. Ajustes and Acerca de (model card, credits,
licences, privacy) open from Inicio.

## Build

Requirements: Flutter **3.29.3** (Dart 3.7.2), JDK 17+, Android SDK 36.

```powershell
# Windows: downloads the model if missing, checks its SHA-256, builds.
.\build_apk.ps1 -Mode release -SplitPerAbi   # or -Mode debug / profile, -Bundle for an AAB
```

Manual:

```bash
curl -L -o assets/models/decafia_grouped_v1_best.onnx \
  https://huggingface.co/estebanr25/decafia/resolve/main/decafia_grouped_v1_best.onnx
sha256sum assets/models/decafia_grouped_v1_best.onnx   # must match the hash above
flutter pub get
flutter build apk --release --split-per-abi
```

The `.onnx` file is gitignored and must never be committed.

### Release signing

Copy `android/key.properties.example` to `android/key.properties` (gitignored)
and point it to a keystore kept **outside** the repository. Without it,
release builds are signed with debug keys and a Gradle warning is printed —
fine for testing, not for distribution.

## Tests

```bash
./tool/test_parity.sh test      # whole suite (sets LD_LIBRARY_PATH for ONNX Runtime)
SCREENSHOTS=1 flutter test test/screenshots   # renders key screens to build/screens/
```

- `test/ml/parity_test.dart`: letterbox, resize, decoding and end-to-end
  detections match Ultralytics/Python on fixtures from the test split
  (`tool/parity/make_parity_fixtures.py`).
- `test/copy/forbidden_terms_test.dart`: guards the definition of done
  (taxonomy, retired figures, doses, prices, severity labels).
- `test/theme/contrast_test.dart`: every text/background pair ≥ WCAG AA.

## Project layout

```
lib/
  copy/strings.dart        user-facing text (es-CO, "usted", decimal comma)
  content/                 class content with sources; model card figures
  ml/                      preprocessing, ONNX output parsing, NMS (Ultralytics parity)
  services/                ONNX Runtime session, SQLite, photo storage, GPS, sharing
  providers/               analysis → auto-save → history
  screens/  widgets/       UI
  theme/                   tokens from the landing page, hand-built Material 3 theme
assets/fonts/              Archivo, IBM Plex Mono, Source Serif 4 (SIL OFL 1.1)
assets/images/guide/       guide photos (credits in the app)
```

## Privacy

Photos, results and locations are stored only on the phone (Android backup is
disabled). The app uses the internet only to load OpenStreetMap tiles.
Location is requested once, after an in-app explanation, and is optional.

## Credits and licences

- Field photos: own photos, El Socorro (Santander), Colombia.
- Minador photos: Silva et al. (2020), Mendeley Data, doi:[10.17632/vfxf4trtcg.5](https://doi.org/10.17632/vfxf4trtcg.5) (CC BY 4.0).
- Sources cited in the app: Gaitán et al. (2013), Benavides et al. (2013) and
  Constantino et al. (2013), *Manual del cafetero colombiano*, t. 2, Cenicafé.
- Model weights: AGPL-3.0. Dataset: CC BY 4.0. Fonts: SIL OFL 1.1.
- App source code licence: **to be decided** before the first public release.

Developed by Luis Esteban Rosas Ruiz.
