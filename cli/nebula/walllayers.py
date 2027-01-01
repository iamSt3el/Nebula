import json
import os
import shutil
import signal
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

from nebula import depth, scene
from nebula import video as clips

VERSION = 2
KEEP = 12
WIDE = 2400
GRID = (64, 36)
CUTS = [round(0.06 + 0.045 * i, 3) for i in range(17)]
MOST = 3
STEADY = 0.6
PATCH = 8
REACH = 6
FIELD = 12


def edges(m):
    b = np.zeros_like(m)
    b[1:] = np.maximum(b[1:], np.abs(np.diff(m, axis=0)))
    b[:, 1:] = np.maximum(b[:, 1:], np.abs(np.diff(m, axis=1)))
    return b


def same(a, b):
    return float((a & b).sum()) / max(1, float((a | b).sum()))


def choose(near):
    h, w = near.shape
    small = np.asarray(Image.fromarray(near).resize((384, max(8, round(384 * h / w))), Image.BOX), dtype=np.float32)
    dy, dx = np.gradient(small)
    jump = np.hypot(dx, dy)
    found = []
    for cut in CUTS:
        m = (small > cut).astype(np.float32)
        area = float(m.mean())
        if not 0.012 < area < 0.88:
            continue
        b = edges(m)
        firm = np.clip(jump / 0.07, 0, 1)
        crisp = float((b * firm).sum() / max(1.0, b.sum()))
        found.append(dict(cut=cut, crisp=crisp, area=area, mask=m > 0, rim=b, loose=b * (1 - firm),
                          score=crisp - 0.25 * max(0.0, area - 0.55) - 0.15 * max(0.0, 0.05 - area) / 0.05))
    found.sort(key=lambda c: -c["score"])
    out = []
    for c in found:
        if len(out) == MOST or c["score"] < 0.22:
            break
        if all(same(c["mask"], o["mask"]) < 0.80 for o in out):
            out.append(c)
    return sorted(out, key=lambda c: c["cut"])


def frames(video, size, count=3):
    tool, probe = shutil.which("ffmpeg"), shutil.which("ffprobe")
    if not tool or not probe:
        return None

    w, h = size
    chip = ["-hwaccel", "vaapi", "-hwaccel_device", clips.DEVICE, "-hwaccel_output_format", "vaapi"]
    ways = {
        "key": (["-skip_frame", "nokey", "-noaccurate_seek"], f"scale={w}:{h}:flags=area"),
        "chip": (chip, f"scale_vaapi=w={w}:h={h}:format=nv12,hwdownload,format=nv12"),
        "slow": ([], f"scale={w}:{h}:flags=area"),
    }

    def shot(at, *names):
        for name in names:
            how, scale = ways[name]
            r = subprocess.run([tool, "-nostdin", "-v", "error", "-threads", "1", *how, "-ss", f"{at:.3f}", "-i", video, "-frames:v", "1",
                                "-vf", scale, "-f", "rawvideo", "-pix_fmt", "gray", "-"], capture_output=True, timeout=40)
            if len(r.stdout) == w * h:
                return np.frombuffer(r.stdout, np.uint8).reshape(h, w).astype(np.float32)
        return None

    was = signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    try:
        long = float(subprocess.run([probe, "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", video],
                                    capture_output=True, text=True, timeout=20).stdout.strip())
        spots = [long * (i + 0.6) / (count + 0.2) for i in range(count)]
        out = []
        for at in spots:
            a = shot(at, "key")
            if a is None or any(np.array_equal(a, b) for b in out):
                a = shot(at, "chip", "slow")
            if a is None:
                return None
            out.append(a)
        return out
    except (ValueError, OSError, subprocess.SubprocessError):
        return None
    finally:
        signal.signal(signal.SIGTERM, was)


def patches(a, ys, xs, r):
    dy, dx = np.mgrid[-r:r + 1, -r:r + 1]
    p = a[ys[:, None, None] + dy, xs[:, None, None] + dx].reshape(len(ys), -1)
    return p - p.mean(1, keepdims=True)


def held(still, shot, ys, xs):
    ref = patches(still, ys, xs, PATCH)
    size = np.sqrt((ref ** 2).sum(1))
    near, far = np.zeros(len(ys)), np.zeros(len(ys))
    for dy in range(-REACH, REACH + 1):
        for dx in range(-REACH, REACH + 1):
            p = patches(shot, ys + dy, xs + dx, PATCH)
            like = (ref * p).sum(1) / np.maximum(size * np.sqrt((p ** 2).sum(1)), 1e-3)
            if max(abs(dy), abs(dx)) <= 1:
                near = np.maximum(near, like)
            far = np.maximum(far, like)
    return float(((near > 0.5) & (near > far - 0.08)).mean())


def steady(video, still, layers):
    size = (384, max(8, round(192 * still.height / still.width) * 2))
    shots = frames(clips.ready(video), size)
    if shots is None:
        return []
    base = np.asarray(still.convert("L").resize(size, Image.BOX), dtype=np.float32)
    m = PATCH + REACH + 1
    kept = []
    for c in layers:
        rim = np.asarray(Image.fromarray(c["rim"]).resize(size, Image.NEAREST)) > 0
        ys, xs = np.nonzero(rim[m:-m, m:-m])
        if len(ys) < 12:
            continue
        pick = np.linspace(0, len(ys) - 1, min(240, len(ys))).astype(int)
        c["held"] = min(held(base, s, ys[pick] + m, xs[pick] + m) for s in shots)
        if c["held"] >= STEADY:
            kept.append(c)
    return kept


def blurred(mask, r):
    return np.asarray(Image.fromarray(mask.astype(np.uint8) * 255).filter(ImageFilter.BoxBlur(r)), dtype=np.uint8)


def resized(a, size, how=Image.BILINEAR):
    return np.asarray(Image.fromarray(a.astype(np.float32)).resize(size, how), dtype=np.float32)


def sides(lb, where, size):
    n = scene.box_blur(where, 6)
    return np.stack([resized(scene.box_blur(lb[..., k] * where, 6) / np.maximum(n, 1e-3), size) for k in range(3)], -1), resized(n, size)


def cutout(lb, low, near, cut, px):
    h, w = near.shape
    size = (w, h)
    solid = near > cut
    outer, inner = blurred(solid, 9) > 0, blurred(~solid, 9) == 0
    band = outer & ~inner
    if not band.any():
        return solid.astype(np.float32)
    y0, y1 = (lambda v: (max(0, v[0] - 24), v[-1] + 25))(np.flatnonzero(band.any(1)))
    x0, x1 = (lambda v: (max(0, v[0] - 24), v[-1] + 25))(np.flatnonzero(band.any(0)))
    q = low.shape[1], low.shape[0]
    f, fw = sides(low, resized(inner, q, Image.BOX), size)
    b, bw = sides(low, resized(~outer, q, Image.BOX), size)
    part = (slice(y0, y1), slice(x0, x1))
    f, b, fw, bw, l = f[part], b[part], fw[part], bw[part], lb[part]
    gap = f - b
    far = (gap ** 2).sum(-1)
    proj = np.clip(((l - b) * gap).sum(-1) / np.maximum(far, 1e-3), 0, 1)
    trust = np.clip((np.sqrt(far) - 10) / 22, 0, 1) * np.clip(np.minimum(fw, bw) / 0.04, 0, 1)
    a = trust * proj + (1 - trust) * (blurred(solid[part], 2) / 255.0)
    a = np.where(inner[part], 1, np.where(outer[part], a, 0)).astype(np.float32)
    a = np.clip((scene.guided(l[..., 0] / 100, a, 3, 1e-3) - 0.12) / 0.74, 0, 1)
    wide = scene.soft(a, 5 * px)
    a = np.where(wide < 0.13, 0, np.where(wide > 0.88, 1, a))
    a = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(5 if px > 0.75 else 3)), dtype=np.float32) / 255.0
    a = scene.step(scene.soft(a, 1.2 * px), 0.40, 0.84)
    out = solid.astype(np.float32)
    out[part] = np.where(band[part], a, out[part])
    return out


def table(a):
    return np.asarray(Image.fromarray(a.astype(np.float32)).resize(GRID, Image.BOX)).ravel()


def tidy(folder):
    plans = sorted(folder.glob("*.json"), key=lambda f: f.stat().st_mtime, reverse=True)
    for stale in plans[KEEP:]:
        stale.unlink(missing_ok=True)
        stale.with_suffix(".webp").unlink(missing_ok=True)


def fresh(out, src):
    try:
        old = json.loads(out.read_text())
        return (out.stat().st_mtime >= src.stat().st_mtime and old["version"] == VERSION
                and (not old["mask"] or Path(old["mask"]).is_file()))
    except (OSError, ValueError, KeyError):
        return False


def make(src, out, video):
    srcp, outp = Path(src), Path(out)
    if fresh(outp, srcp):
        os.utime(outp)
        return
    outp.parent.mkdir(parents=True, exist_ok=True)
    with depth.turn():
        build(src, outp, video)


def build(src, outp, video):
    srcp = Path(src)
    im = Image.open(srcp).convert("RGB")
    im.thumbnail((WIDE, WIDE), Image.LANCZOS)
    w, h = im.size
    near = np.asarray(Image.fromarray(depth.near(src)).resize((w, h), Image.BICUBIC), dtype=np.float32)
    layers = choose(near)
    if video and layers:
        layers = steady(video, im, layers)
    sheet = np.zeros((h, w, 3), np.uint8)
    scale = np.array([1.1, 1, 1], dtype=np.float32)
    lb = scene.lab(im).astype(np.float32) * scale if layers else None
    low = scene.lab(im.resize((w // 4, h // 4), Image.BOX)).astype(np.float32) * scale if layers else None
    told = []
    for i, c in enumerate(layers):
        a = cutout(lb, low, near, c["cut"], w / 2208)
        px = min(w / 1920, h / 1080)
        far = scene.soft(scene.far_from(a > 0.5, 24) / 24, 1.4 * px) * 24 / px
        sheet[..., i] = ((1 - np.clip(far / FIELD, 0, 1)) * 255).round().astype(np.uint8)
        told.append(dict(cut=c["cut"], crisp=round(c["crisp"], 3), cover=[int(v) for v in (table(a) * 100).round()],
                         rim=[int(v) for v in (table(c["rim"]) * 1000).round()],
                         loose=[int(v) for v in (table(c["loose"]) * 1000).round()]))
    if told:
        scene.put(outp.with_suffix(".webp"), lambda t: Image.fromarray(sheet).save(t, "WEBP", lossless=True, quality=20, method=1))
    data = dict(version=VERSION, source=str(srcp), mask=str(outp.with_suffix(".webp")) if told else "", grid=list(GRID), layers=told)
    scene.put(outp, lambda t: Path(t).write_text(json.dumps(data, separators=(",", ":"))))
    tidy(outp.parent)


def main(src, out, video):
    depth.calm()
    try:
        make(src, out, video)
        print(Path(out), flush=True)
        return 0
    except ImportError as e:
        print(f"walllayers: missing python module ({e.name})", file=sys.stderr)
        return 2
    except Exception as e:
        print(f"walllayers: {e}", file=sys.stderr)
        return 1
