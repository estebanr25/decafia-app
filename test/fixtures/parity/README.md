# Parity fixtures

Reference outputs of Ultralytics 8.4.148 `YOLO(...).predict(conf=0.5, iou=0.5, imgsz=640)`
with the official ONNX model `decafia_grouped_v1_best.onnx`
(SHA-256 `3fe3e5d9f78c20df39576f0e36934726e358c0073cb3bd0402b26650422ecadf`).

| File | Content |
|---|---|
| `<stem>.jpg` | Test-split image, unmodified |
| `<stem>.json` | Ultralytics boxes in original pixels (`cls`: 0 roya, 1 coco, 2 minador) |
| `<stem>_letterbox.png` | Ultralytics `LetterBox(640, auto=False)` output = exact network input × 255 |
| `<stem>_raw.bin` | Raw ONNX output `[1, 7, 8400]`, float32 little-endian, for that input |
| `resize_cases.json` | Synthetic `cv2.resize(INTER_LINEAR)` cases |
| `exif/ROYA_P_A_44_orientation6.jpg` | `ROYA_P_A_44.jpg` stored rotated 90° CCW with EXIF orientation 6 |
| `manifest.json` | Generator versions, thresholds, image list |

## Images

Six images from the official test split `split_grouped_v1` (`test.txt`) of
**CoffeeLeaf-CO v2.1.0** (Zenodo, DOI 10.5281/zenodo.24691602, CC BY 4.0), chosen to cover
every class, a background image, landscape and portrait aspect ratios and an odd size.
None of them is in `audit_v1_test_exclusion_list.csv`.

| Image | Size | Source | Ultralytics boxes |
|---|---|---|---|
| ROYA_P_A_44.jpg | 960×512 | Own field images, El Socorro | 10 roya |
| ROYA_MA_20.jpg | 448×960 | Own field images, El Socorro | 20 roya |
| COCO_M_A_16.jpg | 832×960 | Own field images, El Socorro | 6 coco |
| MINADOR_15.jpg | 960×512 | Silva et al. (2020), DOI 10.17632/vfxf4trtcg.5, CC BY 4.0 | 10 minador |
| MINADO_RECORTES_126.jpg | 669×581 | Silva et al. (2020), DOI 10.17632/vfxf4trtcg.5, CC BY 4.0 | 9 minador |
| SANAS_SOCORRO_109.jpg | 960×704 | Own field images, El Socorro | 0 (background) |

## Regenerating

```bash
pip install ultralytics==8.4.148 onnxruntime opencv-python
python tool/parity/make_parity_fixtures.py \
  assets/models/decafia_grouped_v1_best.onnx <folder with the .jpg files> test/fixtures/parity
```
