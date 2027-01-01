import json
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image

from nebula import depth, scene

VERSION = 2
KEEP = 10
GW = 320
ZOOMS = (1.0, 1.12, 1.25, 1.4, 1.58)
BASES = (0.40, 0.43, 0.46, 0.49, 0.52, 0.56)
LETTERS = 14
SIDE = 90 / 1920
SPANS = ((SIDE, 1 - SIDE), (SIDE, 0.81), (0.19, 1 - SIDE), (SIDE, 0.71), (0.29, 1 - SIDE))
TYPICAL = 384
RISE = 0.725
BODY = 0.54
TOP = 140
CORNERS = {
    "tl": (90, 54, 340, 52), "tc": (860, 50, 200, 56), "tr": (1290, 54, 540, 52),
    "bl": (90, 930, 340, 84), "br": (1560, 930, 270, 84),
}


def legible(mean, std):
    return (98 - mean) - 1.25 * std, (mean - 8) - 1.25 * std


def plan(im, dep, aspect, most):
    gh = round(GW / aspect)
    cover = max(GW / im.width, gh / im.height)
    grid = scene.maps(im, dep, round(im.height * cover) * scene.Q)
    ll, d, sal, edge, jump = grid
    rows, cols = ll.shape
    total = float(sal.sum()) + 1e-6
    whole = scene.Sums(sal)
    masks = []
    for t in (None, *scene.CUTS):
        m = np.zeros_like(d) if t is None else (d > t).astype(np.float32)
        b = np.zeros_like(m)
        b[1:] = np.maximum(b[1:], np.abs(np.diff(m, axis=0)))
        b[:, 1:] = np.maximum(b[:, 1:], np.abs(np.diff(m, axis=1)))
        free = 1 - m
        masks.append((t, scene.Sums(m), scene.Sums(b), scene.Sums(b * np.clip(jump / 0.10, 0, 1)), scene.Sums(free),
                      scene.Sums(ll * free), scene.Sums(ll * ll * free), scene.Sums(edge * free), scene.Sums(sal * free)))
    best = None
    for z in ZOOMS:
        if z > most and z > 1:
            break
        ww, wh = min(cols, round(GW / z)), min(rows, round(gh / z))
        ys = np.unique(np.linspace(0, rows - wh, 9).round().astype(int))
        xs = np.unique(np.linspace(0, cols - ww, 17).round().astype(int))
        yy, xx = [m.ravel() for m in np.meshgrid(ys, xs, indexing="ij")]
        px = wh / 1080
        seen = whole.mean(yy, xx, 0, 0, wh, ww) * wh * ww / total
        for base in BASES:
            for left, right in SPANS:
                share = (right - left) / (1 - 2 * SIDE)
                size = min(TYPICAL * share, (base * 1080 - TOP) / 0.75)
                y0, y1 = round((base * 1080 - RISE * size) * px), round(base * 1080 * px)
                yb = round((base * 1080 - BODY * size) * px)
                x0, x1 = round(left * ww), round(right * ww)
                w = (x1 - x0) / LETTERS
                letters = np.array([(yb, round(x0 + i * w), y1 - yb, round(x0 + (i + 1) * w) - round(x0 + i * w)) for i in range(LETTERS)])
                band = np.array([(y0, x0, y1 - y0, x1 - x0)])
                lid = np.array([(max(0, y0 - round(46 * px)), x0, max(1, round(40 * px)), x1 - x0)])
                floor = np.array([(round(wh * 0.86), 0, max(1, round(wh * 0.12)), ww)])
                for t, sm, sb, sj, sf, sl, sl2, se, ss in masks:
                    part = np.maximum(sf.many(yy, xx, band)[0], 0.05)
                    mean = sl.many(yy, xx, band)[0] / part
                    std = np.sqrt(np.maximum(sl2.many(yy, xx, band)[0] / part - mean * mean, 0))
                    light, dark = legible(mean, std)
                    clear = np.maximum(light, dark)
                    busy = se.many(yy, xx, band)[0] / part
                    open_ = sf.many(yy, xx, letters)
                    each = sl.many(yy, xx, letters) / np.maximum(open_, 0.02)
                    gapto = np.where(open_ > 0.3, np.where(light >= dark, 98 - each, each - 8), 99)
                    poor = np.clip((34 - gapto) / 26, 0, 1).sum(0)
                    score = (0.9 * np.clip(clear / 55, -1, 1) - 1.0 * busy - 1.4 * ss.many(yy, xx, band)[0] + 0.7 * np.minimum(seen, 0.9)
                             - 0.35 * (z - 1) + 0.25 * min(1, size / TYPICAL) - 0.3 * abs(base - 0.48) - 0.9 * (1 - share) - 0.3 * np.minimum(poor, 4))
                    if t is not None:
                        occ = sm.many(yy, xx, letters)
                        avg = occ.mean(0)
                        lost = np.maximum(occ - 0.45, 0).sum(0)
                        above = sm.many(yy, xx, lid)[0]
                        peri = sb.many(yy, xx, band)[0]
                        crisp = sj.many(yy, xx, band)[0] / np.maximum(peri, 1e-4)
                        mid = (occ * (np.arange(LETTERS)[:, None] + 0.5)).sum(0) / np.maximum(occ.sum(0), 1e-3) / LETTERS
                        ground = sm.many(yy, xx, floor)[0]
                        rim = np.maximum(np.maximum(occ[0], occ[1]), np.maximum(occ[-1], occ[-2]))
                        ok = (avg > 0.02) & (avg < 0.30) & (rim < 0.62) & (lost < 1.7) & (crisp > 0.40) & (above < 0.30)
                        gain = (0.30 + 0.42 * np.clip(avg / 0.11, 0, 1) * np.clip(crisp, 0, 1) - 0.34 * np.maximum(lost - 0.55, 0) - 1.0 * above
                                - 0.9 * np.maximum(rim - 0.12, 0) - 1.6 * np.maximum(avg - 0.15, 0)
                                - 0.5 * np.maximum(np.abs(mid - 0.5) - 0.12, 0) + 0.10 * ground
                                - 1.2 * np.clip(peri / np.maximum(avg, 1e-3) - 0.22, 0, 0.4))
                        score = np.where(ok, score + gain, -9)
                    else:
                        mid = np.full(len(yy), 0.5)
                    i = int(score.argmax())
                    if best is None or score[i] > best["score"]:
                        best = dict(score=float(score[i]), zoom=z, x=float(xx[i] / cols), y=float(yy[i] / rows), w=ww / cols, h=wh / rows, left=left, right=right,
                                    base=base, cut=t, light=bool(light[i] >= dark[i]), clear=float(clear[i]), mid=float(mid[i]), poor=float(poor[i]))
    return best


def cutout(pic, rough, fine, cut, top, px):
    near = np.asarray(rough, dtype=np.float32) / 255.0
    ref = near > cut
    fine = np.asarray(fine, dtype=np.float32)
    at, match = scene.matched_cut(fine[top:], ref[top:])
    if match < 0.5:
        return None
    rgb = np.asarray(pic)[top:]
    raw = scene.matte(rgb, fine[top:], at)
    return scene.rim(rgb, raw, px)


def corner_inks(lum, u):
    out = {}
    for name, (x, y, w, h) in CORNERS.items():
        x = x if name[1] == "l" else lum.shape[1] / u - 1920 + x if name[1] == "r" else lum.shape[1] / u / 2 - w / 2
        y = y if name[0] == "t" else lum.shape[0] / u - 1080 + y
        part = lum[round(y * u):round((y + h) * u), round(x * u):round((x + w) * u)]
        light = float(np.median(part)) < 56
        clear = 96 - float(np.percentile(part, 84)) if light else float(np.percentile(part, 16)) - 10
        out[name] = dict(light=light, clear=round(clear, 1), box=(x, y, w, h))
    return out


def shade(h, w, u, base, light, clear, corners):
    yy = np.arange(h, dtype=np.float32)[:, None] / u
    xx = np.arange(w, dtype=np.float32)[None] / u
    tone = np.zeros((h, w), np.float32)
    lack = min(1.0, max(0.0, (38 - clear) / 28))
    if lack > 0:
        low = base * h / u
        gap = np.maximum(np.maximum(low - 290 - yy, yy - low), 0)
        tone += scene.step(1 - gap / 170, 0, 1) * (0.12 + 0.22 * lack) * (-1 if light else 1)
    for c in corners.values():
        need = min(1.0, max(0.0, (40 - c["clear"]) / 30))
        if need <= 0:
            continue
        x, y, cw, ch = c["box"]
        gap = np.hypot(np.maximum(np.maximum(x - xx, xx - x - cw), 0), 1.5 * np.maximum(np.maximum(y - yy, yy - y - ch), 0))
        tone += scene.step(1 - gap / 340, 0, 1) * (0.10 + 0.24 * need) * (-1 if c["light"] else 1)
    return np.clip(tone, -0.5, 0.5)


def toned(rgb, tone):
    a = np.abs(tone)[..., None]
    return rgb * (1 - a) + np.where(tone > 0, 255, 0)[..., None] * a


def tidy(folder):
    plans = sorted(folder.glob("*.json"), key=lambda f: f.stat().st_mtime, reverse=True)
    for stale in plans[KEEP:]:
        for f in (stale, stale.with_suffix(".jpg"), stale.with_suffix(".webp")):
            f.unlink(missing_ok=True)


def fresh(out, src):
    try:
        old = json.loads(out.read_text())
        return (out.stat().st_mtime >= src.stat().st_mtime and old["version"] == VERSION
                and Path(old["image"]).is_file() and (not old["cut"] or Path(old["cut"]).is_file()))
    except (OSError, ValueError, KeyError):
        return False


def make(src, out, depth_path, full, size):
    srcp, outp = Path(src), Path(out)
    if fresh(outp, srcp):
        os.utime(outp)
        return
    outp.parent.mkdir(parents=True, exist_ok=True)
    with depth.turn():
        build(src, outp, depth_path, full, size)


def build(src, outp, depth_path, full, size):
    srcp = Path(src)
    im = Image.open(srcp).convert("RGB")
    sharp = im
    if full and full != src:
        big = Image.open(full)
        if abs(big.width / big.height - im.width / im.height) < 0.01 and big.width > im.width:
            big.draft("RGB", (size[0] * 2, size[1] * 2))
            sharp = big.convert("RGB")
    dep = Image.open(depth.make(src, depth_path)).convert("L")
    fine = Image.fromarray(depth.near(src, depth_path))
    y0, y1 = scene.trim_bars(im)
    f = dep.height / im.height
    cover = max(size[0] / sharp.width, size[1] / (sharp.height * (y1 - y0) / im.height))
    p = plan(im.crop((0, y0, im.width, y1)), dep.crop((0, round(y0 * f), dep.width, round(y1 * f))), size[0] / size[1], max(1.0, 1.55 / cover))
    span = (y1 - y0) / im.height
    crop = [p["x"], y0 / im.height + p["y"] * span, p["w"], p["h"] * span]
    wide, tall = crop[2] * im.width, crop[3] * im.height
    fit = min(wide, tall * size[0] / size[1])
    crop[0] += (wide - fit) / 2 / im.width
    crop[1] += (tall - fit * size[1] / size[0]) / 2 / im.height
    crop[2], crop[3] = fit / im.width, fit * size[1] / size[0] / im.height

    def taken(pic):
        box = (crop[0] * pic.width, crop[1] * pic.height, (crop[0] + crop[2]) * pic.width, (crop[1] + crop[3]) * pic.height)
        return pic.resize(size, Image.LANCZOS, box=tuple(max(0, min(v, m)) for v, m in zip(box, (pic.width, pic.height) * 2)))

    pic = taken(sharp)
    u = min(size[0] / 1920, size[1] / 1080)
    top = max(0, round(p["base"] * size[1] - 460 * u))
    got = cutout(pic, taken(dep), taken(fine), p["cut"], top, u) if p["cut"] is not None else None
    rgb = np.asarray(pic, dtype=np.float32)
    corners = corner_inks(scene.lab(pic.resize((size[0] // 2, size[1] // 2), Image.BOX))[..., 0], u / 2)
    tone = shade(size[1], size[0], u, p["base"], p["light"], p["clear"], corners)
    final = Image.fromarray(toned(rgb, tone).clip(0, 255).round().astype(np.uint8))
    scene.put(outp.with_suffix(".jpg"), lambda t: final.save(t, "JPEG", quality=92))
    if got is not None:
        near, a = got
        cut = Image.fromarray(np.dstack([toned(near, tone[top:]), a * 255]).clip(0, 255).round().astype(np.uint8), "RGBA")
        scene.put(outp.with_suffix(".webp"), lambda t: cut.save(t, "WEBP", quality=90, alpha_quality=100, method=2))
    data = dict(version=VERSION, source=str(srcp), image=str(outp.with_suffix(".jpg")), cut=str(outp.with_suffix(".webp")) if got else "",
                map=str(depth_path) if got else "", crop=[round(v, 5) for v in crop], top=round(top / size[1], 5), base=p["base"], span=[round(p["left"], 4), round(p["right"], 4)], gap=round(p["left"] + min(0.66, max(0.34, p["mid"])) * (p["right"] - p["left"]), 4) if got else round((p["left"] + p["right"]) / 2, 4), light=p["light"], clear=round(p["clear"], 1),
                inks={k: bool(c["light"]) for k, c in corners.items()}, zoom=p["zoom"], depth=p["cut"], score=round(p["score"], 3))
    scene.put(outp, lambda t: Path(t).write_text(json.dumps(data)))
    tidy(outp.parent)


def main(src, out, depth_path, full, size):
    depth.calm()
    try:
        w, h = (int(v) for v in size.split("x"))
        make(src, out, depth_path, full, (max(640, w), max(360, h)))
        print(Path(out), flush=True)
        return 0
    except ImportError as e:
        print(f"lockwords: missing python module ({e.name})", file=sys.stderr)
        return 2
    except Exception as e:
        print(f"lockwords: {e}", file=sys.stderr)
        return 1
