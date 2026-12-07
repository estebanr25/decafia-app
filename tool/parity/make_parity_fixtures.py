"""Generate parity fixtures for the Dart ML pipeline from Ultralytics 8.4.148.

For every image:
  - <stem>.json   : Ultralytics YOLO.predict boxes (conf=0.5, iou=0.5, imgsz=640), original pixels
  - <stem>_letterbox.png : Ultralytics LetterBox output (RGB uint8, 640x640) = exact model input / 255
  - <stem>_raw.bin : raw ONNX output [1, C, 8400] float32 little-endian for that input
Also cross-checks that a hand-written decode of the raw output reproduces YOLO.predict.

Usage: python make_parity_fixtures.py <model.onnx> <image dir> <output dir>
Images: CoffeeLeaf-CO v2.1.0 test split (Zenodo DOI 10.5281/zenodo.24691602).
"""
import json, sys, hashlib, pathlib
import cv2, numpy as np, onnxruntime as ort, ultralytics
from ultralytics import YOLO
from ultralytics.data.augment import LetterBox

model_path, img_dir, out_dir = map(pathlib.Path, sys.argv[1:4])
out_dir.mkdir(parents=True, exist_ok=True)
sha = hashlib.sha256(model_path.read_bytes()).hexdigest()
yolo = YOLO(str(model_path), task='detect')
sess = ort.InferenceSession(str(model_path), providers=['CPUExecutionProvider'])
lb = LetterBox(new_shape=(640, 640), auto=False, stride=32)

def iou(a, b):
    ix = max(0, min(a[2], b[2]) - max(a[0], b[0])); iy = max(0, min(a[3], b[3]) - max(a[1], b[1]))
    i = ix * iy
    return i / ((a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - i + 1e-9)

manifest = {'generator': f'ultralytics {ultralytics.__version__}, onnxruntime {ort.__version__}',
            'model': model_path.name, 'model_sha256': sha, 'conf': 0.5, 'iou': 0.5, 'imgsz': 640, 'images': []}
for img_path in sorted(img_dir.glob('*.jpg')):
    stem = img_path.stem
    res = yolo.predict(str(img_path), conf=0.5, iou=0.5, imgsz=640, verbose=False)[0]
    h, w = res.orig_shape
    boxes = [{'cls': int(c), 'conf': float(s), 'x1': float(b[0]), 'y1': float(b[1]), 'x2': float(b[2]), 'y2': float(b[3])}
             for b, s, c in zip(res.boxes.xyxy.tolist(), res.boxes.conf.tolist(), res.boxes.cls.tolist())]

    bgr = cv2.imread(str(img_path))
    letter = lb(image=bgr)                      # BGR uint8 640x640, pad 114
    rgb = letter[..., ::-1]
    cv2.imwrite(str(out_dir / f'{stem}_letterbox.png'), letter)  # PNG stores BGR->RGB correctly via cv2
    x = (np.ascontiguousarray(rgb.transpose(2, 0, 1))[None].astype(np.float32) / 255.0)
    raw = sess.run(None, {'images': x})[0].astype('<f4')
    raw.tofile(out_dir / f'{stem}_raw.bin')

    # Independent decode of the raw tensor, to make sure the fixture is self-consistent.
    p = raw[0]; sc = p[4:]; cls = sc.argmax(0); conf = sc.max(0)
    r = min(640 / h, 640 / w); padx = round((640 - round(w * r)) / 2 - 0.1); pady = round((640 - round(h * r)) / 2 - 0.1)
    cands = sorted([(float(conf[i]), int(cls[i]), [p[0, i] - p[2, i] / 2, p[1, i] - p[3, i] / 2, p[0, i] + p[2, i] / 2, p[1, i] + p[3, i] / 2])
                    for i in np.where(conf > 0.5)[0]], key=lambda t: -t[0])
    keep = []
    for c in cands:
        if all(not (c[1] == k[1] and iou(c[2], k[2]) > 0.5) for k in keep): keep.append(c)
    mine = [(k[1], k[0], [min(max((k[2][0] - padx) / r, 0), w), min(max((k[2][1] - pady) / r, 0), h),
                          min(max((k[2][2] - padx) / r, 0), w), min(max((k[2][3] - pady) / r, 0), h)]) for k in keep]
    matched = 0
    for b in boxes:
        best = max(((iou([b['x1'], b['y1'], b['x2'], b['y2']], m[2]), abs(b['conf'] - m[1])) for m in mine if m[0] == b['cls']), default=(0, 1))
        matched += best[0] > 0.99 and best[1] < 1e-4
    print(f'{stem}: {w}x{h}  ultralytics={len(boxes)}  hand-decode={len(mine)}  matched={matched}  classes={sorted({b["cls"] for b in boxes})}')
    json.dump({'image': img_path.name, 'width': w, 'height': h, 'raw_shape': list(raw.shape), 'boxes': boxes},
              open(out_dir / f'{stem}.json', 'w'), indent=1)
    manifest['images'].append({'image': img_path.name, 'width': w, 'height': h, 'n_boxes': len(boxes)})
json.dump(manifest, open(out_dir / 'manifest.json', 'w'), indent=1)
