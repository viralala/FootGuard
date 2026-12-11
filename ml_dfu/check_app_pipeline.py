"""Runs the same steps as MainActivity.kt on a folder of photos, to sanity-check the app's verdicts.

Run:  python ml_dfu/check_app_pipeline.py <folder> [max_images]
"""
import sys
from pathlib import Path

import cv2
import numpy as np

net = cv2.dnn.readNetFromONNX(str(Path(__file__).resolve().parent.parent / "apps/footguard_lite/assets/model/dfu.onnx"))


def predict(img):
    small = cv2.resize(img, (224, 224), interpolation=cv2.INTER_AREA)
    net.setInput(cv2.dnn.blobFromImage(small, 1.0, (224, 224), (0, 0, 0), True, False))
    return float(net.forward()[0, 1])


def score(path):
    full = cv2.imread(str(path))
    side = min(full.shape[:2])
    y0, x0 = (full.shape[0] - side) // 2, (full.shape[1] - side) // 2
    img = cv2.resize(full[y0:y0 + side, x0:x0 + side], (640, 640), interpolation=cv2.INTER_AREA)
    s = predict(img)
    best = max(predict(img[y:y + 320, x:x + 320]) for y in (0, 160, 320) for x in (0, 160, 320))
    return 0.6 if s < 0.4 and best >= 0.9 else s


if __name__ == "__main__":
    files = sorted(p for p in Path(sys.argv[1]).iterdir() if p.suffix.lower() in (".jpg", ".jpeg", ".png"))
    files = files[: int(sys.argv[2]) if len(sys.argv) > 2 else 100]
    s = np.array([score(p) for p in files if cv2.imread(str(p)) is not None])
    print(f"{len(s)} photos: ok {np.mean(s < .4):.0%}, check {np.mean((s >= .4) & (s < .8)):.0%}, urgent {np.mean(s >= .8):.0%}")
