"""Fine-tune an ImageNet MobileNetV2 on Kaggle DFU patches and export ONNX for OpenCV DNN.

Data: kaggle.com/datasets/laithjj/diabetic-foot-ulcer-dfu  (DFU/Patches)
Run:  python ml_dfu/train.py   (CPU, a few minutes)
"""
import json
import random
from pathlib import Path

import cv2
import numpy as np
import torch
import torch.nn as nn
from sklearn.metrics import confusion_matrix, roc_auc_score
from torchvision import models

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data/kaggle_dfu/x/DFU/Patches"
OUT = ROOT / "apps/footguard_lite/assets/model"
SIZE = 224
MEAN = np.array([0.485, 0.456, 0.406], np.float32)
STD = np.array([0.229, 0.224, 0.225], np.float32)

random.seed(0)
np.random.seed(0)
torch.manual_seed(0)


def dhash_variants(img):
    """Hashes of all 8 flips/rotations, so augmented copies land in one group."""
    g = cv2.resize(cv2.cvtColor(img, cv2.COLOR_BGR2GRAY), (32, 32), interpolation=cv2.INTER_AREA)
    out = []
    for flip in (False, True):
        a = cv2.flip(g, 1) if flip else g
        for k in range(4):
            s = cv2.resize(np.ascontiguousarray(np.rot90(a, k)), (9, 8), interpolation=cv2.INTER_AREA)
            out.append((s[:, 1:] > s[:, :-1]).flatten())
    return np.array(out)


def load():
    xs, ys, hs = [], [], []
    for label, folder in enumerate(["Normal(Healthy skin)", "Abnormal(Ulcer)"]):
        for p in sorted((DATA / folder).glob("*.*")):
            img = cv2.imread(str(p))
            if img is None:
                continue
            xs.append(cv2.cvtColor(cv2.resize(img, (SIZE, SIZE)), cv2.COLOR_BGR2RGB))
            ys.append(label)
            hs.append(dhash_variants(img))
    return np.stack(xs), np.array(ys), np.stack(hs)


def groups(hashes, max_bits=6):
    parent = list(range(len(hashes)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    first = hashes[:, 0]
    for i in range(len(hashes)):
        dist = (hashes[i][None, :, :] != first[:, None, :]).sum(-1).min(1)
        for j in np.nonzero(dist <= max_bits)[0]:
            parent[find(int(j))] = find(i)
    return np.array([find(i) for i in range(len(hashes))])


def augment(batch):
    """Random flips, rotation, zoom, colour and blur: phone photos vary a lot."""
    out = []
    for img in batch:
        if random.random() < 0.5:
            img = img[:, ::-1]
        img = np.ascontiguousarray(np.rot90(img, random.randrange(4)))
        m = cv2.getRotationMatrix2D((SIZE / 2, SIZE / 2), random.uniform(-25, 25), random.uniform(0.8, 1.35))
        img = cv2.warpAffine(img, m, (SIZE, SIZE), borderMode=cv2.BORDER_REFLECT)
        img = np.clip(img * random.uniform(0.7, 1.3) + random.uniform(-20, 20), 0, 255)
        img = img * np.random.uniform(0.92, 1.08, 3)
        if random.random() < 0.25:
            img = cv2.GaussianBlur(img, (5, 5), random.uniform(0.5, 1.5))
        out.append(np.clip(img, 0, 255))
    return tensor(np.stack(out))


def tensor(batch):
    a = (batch.astype(np.float32) / 255.0 - MEAN) / STD
    return torch.from_numpy(a.transpose(0, 3, 1, 2).copy())


class Normalize(nn.Module):
    """Baked into the ONNX file, so the app only feeds raw 0-255 RGB."""

    def forward(self, x):
        mean = torch.from_numpy(MEAN).view(1, 3, 1, 1)
        std = torch.from_numpy(STD).view(1, 3, 1, 1)
        return (x / 255.0 - mean) / std


def predict(net, x):
    net.eval()
    with torch.no_grad():
        return np.concatenate([torch.softmax(net(tensor(x[i:i + 32])), 1)[:, 1].numpy() for i in range(0, len(x), 32)])


def main():
    x, y, h = load()
    g = groups(h)
    ids = np.unique(g)
    np.random.shuffle(ids)
    test_ids, total = set(), 0
    for i in ids:
        if total >= 0.2 * len(y):
            break
        test_ids.add(i)
        total += int((g == i).sum())
    test = np.isin(g, list(test_ids))
    tr_x, tr_y, te_x, te_y = x[~test], y[~test], x[test], y[test]
    print(f"{len(y)} images, {len(ids)} groups, train {len(tr_y)}, test {len(te_y)}", flush=True)

    net = models.mobilenet_v2(weights=models.MobileNet_V2_Weights.IMAGENET1K_V2)
    net.classifier = nn.Sequential(nn.Dropout(0.2), nn.Linear(net.last_channel, 2))
    for p in net.features[:12].parameters():
        p.requires_grad = False

    opt = torch.optim.AdamW([
        {"params": net.features[12:].parameters(), "lr": 1e-4},
        {"params": net.classifier.parameters(), "lr": 1e-3},
    ], weight_decay=1e-4)
    epochs = 12
    sched = torch.optim.lr_scheduler.CosineAnnealingLR(opt, epochs)
    loss_fn = nn.CrossEntropyLoss(label_smoothing=0.05)

    for epoch in range(epochs):
        net.train()
        for m in net.features[:12].modules():
            if isinstance(m, nn.BatchNorm2d):
                m.eval()
        order = np.random.permutation(len(tr_y))
        total = 0.0
        for i in range(0, len(order), 32):
            idx = order[i:i + 32]
            opt.zero_grad()
            loss = loss_fn(net(augment(tr_x[idx])), torch.from_numpy(tr_y[idx]).long())
            loss.backward()
            opt.step()
            total += loss.item() * len(idx)
        sched.step()
        p = predict(net, te_x)
        print(f"epoch {epoch + 1:2d} loss {total / len(tr_y):.3f} test acc {((p > .5) == te_y).mean():.3f}", flush=True)

    p = predict(net, te_x)
    tn, fp, fn, tp = confusion_matrix(te_y, p > 0.5).ravel()
    metrics = {
        "dataset": "Kaggle laithjj/diabetic-foot-ulcer-dfu (patches)",
        "train_images": int(len(tr_y)),
        "test_images": int(len(te_y)),
        "accuracy": round(float((tp + tn) / len(te_y)), 3),
        "sensitivity": round(float(tp / (tp + fn)), 3),
        "specificity": round(float(tn / (tn + fp)), 3),
        "roc_auc": round(float(roc_auc_score(te_y, p)), 3),
    }
    print(metrics, flush=True)

    OUT.mkdir(parents=True, exist_ok=True)
    model = nn.Sequential(Normalize(), net, nn.Softmax(dim=1)).eval()
    path = OUT / "dfu.onnx"
    torch.onnx.export(model, torch.zeros(1, 3, SIZE, SIZE), str(path), opset_version=12,
                      input_names=["input"], output_names=["prob"], dynamo=False)

    dnn = cv2.dnn.readNetFromONNX(str(path))
    diff = 0.0
    for i in range(0, len(te_y), 11):
        blob = te_x[i:i + 1].transpose(0, 3, 1, 2).astype(np.float32)
        dnn.setInput(blob)
        diff = max(diff, abs(float(dnn.forward()[0, 1]) - float(p[i])))
    print(f"OpenCV DNN vs torch max diff {diff:.5f}, size {path.stat().st_size / 1e6:.1f} MB", flush=True)
    (OUT / "metrics.json").write_text(json.dumps(metrics, indent=2))
    torch.save(net.state_dict(), ROOT / "ml_dfu/dfu_mobilenetv2.pt")

    samples = ROOT / "apps/footguard_lite/assets/samples"
    samples.mkdir(parents=True, exist_ok=True)
    for name, label in (("healthy", 0), ("wound", 1)):
        cand = [i for i in range(len(te_y)) if te_y[i] == label]
        best = sorted(cand, key=lambda i: p[i], reverse=label == 1)[0]
        cv2.imwrite(str(samples / f"{name}.jpg"), cv2.cvtColor(te_x[best], cv2.COLOR_RGB2BGR))


if __name__ == "__main__":
    main()
