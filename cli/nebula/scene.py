import json
import os
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

from nebula import depth

VERSION = 3
KEEP = 12
SHARP = 2
RIM = 1.2
EDGE = (7.1, 9.9)
W, H = 460, 680
Q = 4
SHEET = 498
SHEET_TALL = 446
LINE = [(428, 150), (428, 124), (380, 140), (340, 124), (300, 104), (250, 88)]
STACK = [(210, 142), (184, 124), (156, 104)]
ROW_GAP = 14
CUTS = [0.10, 0.18, 0.28, 0.40, 0.52, 0.66]


def box_blur(a, r):
    r = int(r)
    if r < 1:
        return a.astype(np.float32)
    out = a.astype(np.float64)
    for ax in (0, 1):
        n = out.shape[ax]
        pad = [(0, 0)] * out.ndim
        pad[ax] = (r + 1, r)
        c = np.cumsum(np.pad(out, pad, mode="edge"), axis=ax)
        side = (slice(None),) * ax
        out = c[side + (slice(2 * r + 1, n + 2 * r + 1),)] - c[side + (slice(0, n),)]
        out /= 2 * r + 1
    return out.astype(np.float32)


def linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def lab(rgb):
    c = np.asarray(rgb)
    if c.dtype == np.uint8:
        c = linear(np.arange(256, dtype=np.float32) / 255.0)[c]
    else:
        c = linear(np.asarray(c, dtype=np.float32) / 255.0)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]], dtype=np.float32)
    x = c @ m.T / np.array([0.9505, 1.0, 1.089], dtype=np.float32)
    f = np.where(x > 0.008856, np.cbrt(x), 7.787 * x + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def unit(a):
    lo, hi = np.percentile(a, 2), np.percentile(a, 98)
    return np.clip((a - lo) / max(hi - lo, 1e-6), 0, 1)


class Sums:
    def __init__(self, a):
        self.t = np.pad(np.cumsum(np.cumsum(a.astype(np.float64), 0), 1), ((1, 0), (1, 0)))

    def mean(self, ys, xs, y0, x0, h, w):
        t = self.t
        a, b = ys + y0, xs + x0
        return (t[a + h, b + w] - t[a, b + w] - t[a + h, b] + t[a, b]) / (h * w)

    def many(self, ys, xs, q):
        n = self.t.shape[1]
        y, x, h, w = (q[:, i, None] for i in range(4))
        at = (ys + y) * n + (xs + x)
        t = self.t.ravel()
        return (t.take(at + h * n + w) - t.take(at + w) - t.take(at + h * n) + t.take(at)) / (h * w)


def maps(im, dep, ih):
    gw, gh = max(W // Q, round(im.width * ih / im.height / Q)), round(ih / Q)
    small = im.resize((gw, gh), Image.BOX)
    d = np.asarray(dep.resize((gw, gh), Image.BOX), dtype=np.float32) / 255.0
    lb = lab(small)
    ll = lb[..., 0]
    row = np.percentile(d, 35, axis=1, keepdims=True)
    rise = np.clip(d - row, 0, 1)
    mean = lb.reshape(-1, 3).mean(0)
    rare = unit(np.sqrt(((box_blur(lb, 1) - mean) ** 2).sum(-1)))
    odd = rare ** 2
    near = unit(rise) * min(1.0, float(rise.max()) * 2.5)
    lone = float(np.clip(1.15 - 3.2 * (odd > 0.4).mean(), 0.15, 0.95))
    sal = np.clip(np.maximum(0.9 * near, lone * odd), 0, 1)
    gy, gx = np.gradient(ll)
    edge = np.clip(np.hypot(gx, gy) / 12.0, 0, 1)
    dy, dx = np.gradient(d)
    jump = np.hypot(dx, dy)
    return ll, d, sal, edge, jump


def trim_bars(im):
    g = np.asarray(im.convert("L").resize((64, 360), Image.BOX), dtype=np.float32)
    flat = (g.max(1) < 14) & (g.std(1) < 2.5)
    top = 0
    while top < 90 and flat[top]:
        top += 1
    bot = 0
    while bot < 90 and flat[359 - bot]:
        bot += 1
    if min(top, bot) < 6 or abs(top - bot) > 12:
        return 0, im.height
    return round((top + 1) * im.height / 360), round((359 - bot) * im.height / 360)


def pad_down(a, rows):
    if a.shape[0] >= rows:
        return a
    return np.concatenate([a, a[::-1][:rows - a.shape[0]]], 0)


def clocks(prefer):
    out = []
    if prefer in ("auto", "line"):
        for w, h in LINE:
            xs = {(W - w) // 2}
            if w < 400:
                xs |= {20, W - w - 20}
            for x in sorted(xs):
                for y in range(28, 330 - h // 2, 16):
                    out.append(("line", x, y, w, h))
    if prefer != "line":
        for w, h in STACK:
            total = 2 * h + ROW_GAP
            sides = {"auto": ("left", "center", "right")}.get(prefer, (prefer,))
            for side in sides:
                x = {"left": 24, "center": (W - w) // 2, "right": W - w - 24}[side]
                for y in range(24, SHEET_TALL - 20 - total, 16):
                    out.append(("stack", x, y, w, h))
    return out


def cells(kind, x, y, w, h):
    if kind == "line":
        c = w / 4.5
        return [(round(x), y, round(c), h), (round(x + c), y, round(c), h),
                (round(x + 2.5 * c), y, round(c), h), (round(x + 3.5 * c), y, round(c), h)]
    c = w / 2
    return [(round(x + i * c), y + j * (h + ROW_GAP), round(c), h) for j in (0, 1) for i in (0, 1)]


def short_cells(kind, x, y, w, h):
    if kind != "line":
        return []
    c = w / 3.5
    return [(round(x), y, round(c), h), (round(x + 1.5 * c), y, round(c), h), (round(x + 2.5 * c), y, round(c), h)]


def boxes(kind, x, y, w, h):
    if kind == "line":
        return [(x, y, w, h)]
    return [(x, y, w, h), (x, y + h + ROW_GAP, w, h)]


def hit(a, b, gap=8):
    return not (a[0] + a[2] + gap <= b[0] or b[0] + b[2] + gap <= a[0] or a[1] + a[3] + gap <= b[1] or b[1] + b[3] + gap <= a[1])


SLIDERS = {
    "sides": [(12, 222, 52, 206), (396, 222, 52, 206)],
    "right": [(320, 28, 52, 206), (384, 28, 52, 206)],
    "left": [(24, 28, 52, 206), (88, 28, 52, 206)],
    "sheet": [],
}


def chips(sheet_y, clock):
    k, x, y, w, h = clock
    bottom = y + (h if k == "line" else 2 * h + ROW_GAP)
    side = "left" if x + w / 2 < 200 else "right" if x + w / 2 > 260 else "center"
    cx = {"left": x, "right": x + w - 204, "center": (W - 204) // 2}[side]
    cx = min(max(16, cx), W - 204 - 16)
    return [("bottom", (W - 204) // 2, sheet_y - 54), ("under", cx, bottom + 16), ("over", cx, y - 52), ("top", (W - 204) // 2, 20)]


def weigh(im, dep, ih, cand, floor):
    grid = maps(im, dep, ih)
    ll, d, sal, edge, jump = grid
    gh, gw = ll.shape
    ymax = max(0, (ih - floor) // Q)
    ys = np.array(sorted({0, ymax // 3, 2 * ymax // 3, ymax} if ih > 680 else {0, ymax // 2, ymax}))
    xs = np.arange(0, gw - W // Q + 1, max(2, (gw - W // Q) // 40 or 1))
    yy, xx = [m.ravel() for m in np.meshgrid(ys, xs, indexing="ij")]
    need = int(ys.max()) + H // Q
    ll, d, sal, edge, jump = [pad_down(a, need) for a in grid]
    total = float(sal[:gh].sum()) + 1e-6
    S = {"l": Sums(ll), "l2": Sums(ll * ll), "s": Sums(sal), "e": Sums(edge)}
    vis = S["s"].mean(yy, xx, 0, 0, SHEET // Q, W // Q) * (SHEET // Q) * (W // Q) / total
    rim = (S["s"].mean(yy, xx, 10, 0, (SHEET - 60) // Q, 3) + S["s"].mean(yy, xx, 10, W // Q - 3, (SHEET - 60) // Q, 3)) / 2
    under = S["s"].mean(yy, xx, SHEET // Q, 0, (H - SHEET) // Q, W // Q)
    cols = np.stack([S["s"].mean(yy, xx, 0, i * (W // Q // 5), SHEET // Q, W // Q // 5) for i in range(5)])
    lean = (cols * np.arange(-2, 3)[:, None]).sum(0) / np.maximum(cols.sum(0), 1e-4) / 2
    crop = 1.5 * np.minimum(vis, 0.8) - 0.30 * np.abs(lean) - 1.0 * rim - 0.15 * under - (0.10 if ih >= 900 else 0.04 if ih >= 780 else 0.06 if ih <= 540 else 0)
    masks = []
    for t in CUTS:
        m = (d > t).astype(np.float32)
        b = np.zeros_like(m)
        b[1:] = np.maximum(b[1:], np.abs(np.diff(m, axis=0)))
        b[:, 1:] = np.maximum(b[:, 1:], np.abs(np.diff(m, axis=1)))
        masks.append((Sums(m), Sums(b), Sums(b * np.clip(jump / 0.10, 0, 1)), Sums(sal * (1 - m))))
    found = {}
    for kind in ("line", "stack"):
        ids = [i for i, c in enumerate(cand) if c[0] == kind]
        if not ids:
            continue
        group = [cand[i] for i in ids]
        pick = lambda sets: [np.array([[v // Q for v in (b[1], b[0], b[3], b[2])] for b in col]) for col in zip(*sets)]
        g = pick([boxes(*c) for c in group])
        cs = pick([cells(*c) for c in group])
        cs3 = pick([short_cells(*c) for c in group]) if kind == "line" else []
        lid = np.array([(c[2] // Q, c[1] // Q, 4, c[3] // Q) for c in group])
        over = lambda s: sum(s.many(yy, xx, q) for q in g) / len(g)
        mean = over(S["l"])
        std = np.sqrt(np.maximum(over(S["l2"]) - mean * mean, 0))
        light, dark = (98 - mean) - 1.25 * std, (mean - 8) - 1.25 * std
        leg = np.maximum(light, dark)
        busy = over(S["e"])
        size = np.array([(c[3] * c[4] * len(g)) / (428 * 150) for c in group])[:, None]
        off = np.array([abs(c[2] - 60) for c in group])[:, None]
        base = crop + 0.9 * np.clip(leg / 55, -1, 1) - 1.1 * busy + 0.55 * np.minimum(size, 1.0) - 0.0006 * off
        if kind == "stack":
            base = base - 0.10
        read = leg - 40 * busy
        none = np.zeros(base.shape, bool)
        scores = [(None, base - 1.5 * over(S["s"]), none)]
        for t, (sm, sb, sj, ss) in zip(CUTS, masks):
            occ = [sm.many(yy, xx, q) for q in cs]
            worst = np.maximum.reduce(occ)
            lone = np.maximum.reduce([sm.many(yy, xx, q) for q in cs3]) if cs3 else worst
            wide = lone > np.maximum(0.20, worst + 0.03)
            above = sm.many(yy, xx, lid)
            avg = sum(occ) / 4
            peri = over(sb)
            crisp = over(sj) / np.maximum(peri, 1e-4)
            ok = (worst < 0.30) & (avg > 0.015) & (avg < 0.26) & (crisp > 0.45)
            gain = 0.50 * np.clip(avg / 0.10, 0, 1) * np.clip(crisp, 0, 1) - 0.9 * np.maximum(worst - 0.17, 0) - 1.2 * np.maximum(above - 0.15, 0) - 1.4 * np.clip(peri / np.maximum(avg, 1e-3) - 0.19, 0, 0.5) - 0.03 * wide
            scores.append((t, np.where(ok, base - 1.5 * over(ss) + gain, -9), wide))
        for j, (t, sc, wide) in enumerate(scores):
            at = sc.argmax(1)
            for r, i in enumerate(at):
                found[ids[r], j] = (float(sc[r, i]), ih, int(yy[i]), int(xx[i]), group[r], t, bool(light[r, i] >= dark[r, i]), float(read[r, i]), bool(wide[r, i]))
    return grid, [found[k] for k in sorted(found)]


def plan(im, dep, prefer="auto", floor=SHEET):
    cand = clocks(prefer)
    tall = [ih for ih in (540, 600, 680, 780, 900) if ih >= floor and im.width * ih / im.height >= W]
    with ThreadPoolExecutor(3) as pool:
        done = list(pool.map(lambda ih: weigh(im, dep, ih, cand, floor), tall))
    flat = [r for _, rows in done for r in rows]
    grids = {ih: grid for ih, (grid, _) in zip(tall, done)}
    flat.sort(key=lambda r: -r[0])
    best = None
    cache = {}
    for sc, ih, oy, ox, c, t, li, lg, wi in flat[:160]:
        if ih not in cache:
            ll, d, sal, edge, jump = grids[ih]
            cache[ih] = [pad_down(a, (ih - SHEET) // Q + H // Q + 2) for a in (ll, d, sal)]
        ll, d, sal = cache[ih]
        win = sal[oy:oy + H // Q, ox:ox + W // Q]
        clock_boxes = boxes(*c)
        for name, bars in SLIDERS.items():
            if any(hit(b, cb, 10) for b in bars for cb in clock_boxes):
                continue
            sheet_y = SHEET_TALL if name == "sheet" else SHEET
            if any(cb[1] + cb[3] > sheet_y - 14 for cb in clock_boxes):
                continue
            cost = sum(float(win[b[1] // Q:(b[1] + b[3]) // Q, b[0] // Q:(b[0] + b[2]) // Q].mean()) for b in bars) / 2
            cost = 1.3 * cost + {"sides": 0, "right": 0.05, "left": 0.06, "sheet": 0.14}[name]
            for where, cx, cy in chips(sheet_y, c):
                b = (cx, cy, 204, 38)
                if cy < 14 or cy + 38 > sheet_y - 12 or any(hit(b, o, 8) for o in clock_boxes + bars):
                    continue
                cc = 0.6 * float(win[cy // Q:(cy + 38) // Q, cx // Q:(cx + 204) // Q].mean()) + {"bottom": 0, "under": 0.01, "over": 0.03, "top": 0.03}[where]
                s = sc - cost - cc
                if best is None or s > best["score"]:
                    best = dict(score=round(s, 3), ih=ih, oy=oy * Q, ox=ox * Q, kind=c[0], clock=list(c[1:]), cut=t, light=li, clear=round(lg, 1), pad=wi,
                                sliders=name, chip=[cx, cy], chipAt=where)
    return best


def grow(a, r):
    return (box_blur(a, r) > 0.5 / (2 * r + 1) ** 2).astype(np.float32)


def guided(guide, a, r, eps):
    mg, ma = box_blur(guide, r), box_blur(a, r)
    k = (box_blur(guide * a, r) - mg * ma) / (box_blur(guide * guide, r) - mg * mg + eps)
    b = ma - k * mg
    return box_blur(k, r) * guide + box_blur(b, r)


def matte(rgb, near, cut):
    solid = (near > cut).astype(np.float32)
    outer, inner = grow(solid, 9), 1 - grow(1 - solid, 9)
    lb = lab(rgb)
    lb[..., 0] *= 1.1
    bg = 1 - outer
    r = 22
    fw, bw = box_blur(inner, r), box_blur(bg, r)
    f = box_blur(lb * inner[..., None], r) / np.maximum(fw, 1e-3)[..., None]
    b = box_blur(lb * bg[..., None], r) / np.maximum(bw, 1e-3)[..., None]
    gap = f - b
    dist = np.sqrt((gap ** 2).sum(-1))
    proj = np.clip(((lb - b) * gap).sum(-1) / np.maximum(dist ** 2, 1e-3), 0, 1)
    soft = np.clip(box_blur(solid, 2), 0, 1)
    trust = np.clip((dist - 10) / 22, 0, 1) * np.clip(np.minimum(fw, bw) / 0.04, 0, 1)
    a = trust * proj + (1 - trust) * soft
    a = np.where(inner > 0.5, 1, np.where(outer < 0.5, 0, a)).astype(np.float32)
    a = guided(lb[..., 0] / 100, a, 3, 1e-3)
    return np.clip((a - 0.12) / 0.74, 0, 1)


def matched_cut(near, ref):
    best, pick = -1, 0.5
    for t in np.linspace(0.04, 0.92, 45):
        m = near > t
        iou = float((m & ref).sum()) / max(1, float((m | ref).sum()))
        if iou > best:
            best, pick = iou, float(t)
    return pick, best


def step(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def soft(a, r):
    return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), dtype=np.float32) / 255.0


def far_from(solid, reach):
    n = solid.shape[0]
    at = np.arange(n, dtype=np.float32)[:, None]
    up = at - np.maximum.accumulate(np.where(solid, at, -1e4), 0)
    down = np.minimum.accumulate(np.where(solid, at, 1e5)[::-1], 0)[::-1] - at
    g = np.minimum(np.minimum(up, down), reach + 2) ** 2
    out = g.copy()
    for k in range(1, reach + 1):
        out[:, k:] = np.minimum(out[:, k:], g[:, :-k] + k * k)
        out[:, :-k] = np.minimum(out[:, :-k], g[:, k:] + k * k)
    return np.minimum(np.sqrt(out), reach)


def settle(a, px):
    wide = soft(a, 5 * px)
    a = np.where(wide < 0.13, 0, np.where(wide > 0.88, 1, a)).astype(np.float32)
    size = 2 * max(1, round(2 * px)) + 1
    a = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(size)), dtype=np.float32) / 255.0
    return step(soft(a, 1.35 * px), 0.32, 0.76)


def plate(rgb, free):
    h, w = free.shape
    q = (max(1, w // 4), max(1, h // 4))
    small = np.asarray(Image.fromarray((rgb * free[..., None]).astype(np.uint8)).resize(q, Image.BOX), dtype=np.float32)
    part = np.asarray(Image.fromarray((free * 255).astype(np.uint8)).resize(q, Image.BOX), dtype=np.float32) / 255.0
    out, have = np.zeros_like(small), np.zeros(part.shape, np.float32)
    for r in (3, 7, 16, 40):
        k = box_blur(box_blur(part, r), r)
        c = box_blur(box_blur(small, r), r) / np.maximum(k, 1e-4)[..., None]
        take = np.clip(k / 0.3, 0, 1) * (1 - have)
        out += c * take[..., None]
        have += take
    out /= np.maximum(have, 1e-3)[..., None]
    return np.asarray(Image.fromarray(out.clip(0, 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), dtype=np.float32)


def gaps(raw, px):
    tight = settle(raw, px)
    solid = (tight > 0.5) | ((raw > 0.5) & (far_from(tight > 0.5, 40) < 26 * px))
    return soft(far_from(solid, 24) / 24, 1.4 * px) * 24 / px


def rim(rgb, raw, px, edge=(7.6, 9.4)):
    far = gaps(raw, px)
    fill = plate(rgb.astype(np.float32), (far > 2.5).astype(np.float32))
    dim = 0.24 * np.exp(-np.clip(far - 1, 0, None) / 3.2)
    skin = (1 - step(far, 1.2, 4.2))[..., None]
    out = fill * (1 - dim[..., None]) * (1 - skin) + rgb * skin
    return out, 1 - step(far, *edge)


def frame(im, p, sc):
    k = p["ih"] * sc / im.height
    w, h = W * sc, H * sc
    box = (p["ox"] * sc / k, p["oy"] * sc / k, (p["ox"] + W) * sc / k, min(im.height, (p["oy"] + H) * sc / k))
    rows = min(h, round((box[3] - box[1]) * k))
    a = np.asarray(im.resize((w, rows), Image.LANCZOS, box=(box[0], box[1], min(im.width, box[2]), box[3])))
    return Image.fromarray(pad_down(a, h))


def cutout(pic, dep, p, fine=None):
    low = SHEET * SHARP
    w = W * SHARP
    rough = np.asarray(frame(dep, p, SHARP), dtype=np.float32)[:low] / 255.0
    near = rough
    if fine is not None:
        near = np.asarray(frame(fine, p, SHARP), dtype=np.float32)[:low]
    x, y, cw, ch = p["clock"]
    tall = ch if p["kind"] == "line" else 2 * ch + ROW_GAP
    m = 20
    x0, y0 = max(0, x - m) * SHARP, max(0, y - m) * SHARP
    x1, y1 = min(W, x + cw + m) * SHARP, min(SHEET, y + tall + m) * SHARP
    part = (slice(y0, y1), slice(x0, x1))
    cut = p["cut"]
    if fine is not None:
        cut, match = matched_cut(near[part], rough[part] > cut)
        if match < 0.45:
            return None, None
    rgb = np.asarray(pic)[part]
    near, a = rim(rgb, matte(rgb, near[part], cut), RIM, EDGE)
    out = np.dstack([near, a * 255]).clip(0, 255).round().astype(np.uint8)
    return Image.fromarray(out, "RGBA"), [x0 / SHARP, y0 / SHARP, (x1 - x0) / SHARP, (y1 - y0) / SHARP]


def shade(im, top, p):
    lack = min(1.0, max(0.0, (36 - p["clear"]) / 26))
    if lack <= 0:
        return im
    x, y, w, h = p["clock"]
    tall = h if p["kind"] == "line" else 2 * h + ROW_GAP
    rows = np.arange(im.height, dtype=np.float32) / SHARP + top
    u = np.clip(1 - np.maximum(np.maximum(y - rows, rows - (y + tall)), 0) / 110, 0, 1)
    a = ((0.16 + 0.20 * lack) * u * u * (3 - 2 * u))[:, None, None]
    px = np.asarray(im, dtype=np.float32)
    rgb = px[..., :3] * (1 - a) + (0 if p["light"] else 255) * a
    out = np.dstack([rgb, px[..., 3]]) if px.shape[2] == 4 else rgb
    return Image.fromarray(out.round().astype(np.uint8), im.mode)


def backdrop(pic, cut, box, p):
    small = pic.resize((W, H), Image.BOX)
    x, y, w, h = p["clock"]
    tall = h if p["kind"] == "line" else 2 * h + ROW_GAP
    rgb = np.asarray(small.crop((x, y, x + w, y + tall)), dtype=np.float32).reshape(-1, 3)
    if cut is not None:
        a = Image.new("L", (W, H), 0)
        a.paste(cut.getchannel("A").resize((round(box[2]), round(box[3])), Image.BOX), (round(box[0]), round(box[1])))
        free = np.asarray(a.crop((x, y, x + w, y + tall))).reshape(-1) < 60
        if free.sum() > 200:
            rgb = rgb[free]
    lum = lab(rgb)[:, 0]
    mean = rgb.mean(0).round().astype(int)
    return "#%02x%02x%02x" % tuple(mean), [round(float(v), 1) for v in np.percentile(lum, [12, 50, 88])]


def put(path, save):
    fd, tmp = tempfile.mkstemp(dir=path.parent, suffix=path.suffix)
    os.close(fd)
    save(tmp)
    os.replace(tmp, path)


def quick_path(out):
    return out.with_name(out.stem + "-quick.png")


def tidy(folder):
    plans = sorted(folder.glob("*.json"), key=lambda f: f.stat().st_mtime, reverse=True)
    for stale in plans[KEEP:]:
        for f in (stale, stale.with_suffix(".jpg"), stale.with_suffix(".png"), quick_path(stale)):
            f.unlink(missing_ok=True)


def make(src, out, depth_path, prefer="auto", floor=SHEET):
    srcp, outp = Path(src), Path(out)
    if outp.is_file() and outp.stat().st_mtime >= srcp.stat().st_mtime:
        try:
            old = json.loads(outp.read_text())
            if old.get("version") == VERSION and old.get("done", True) and Path(old["image"]).is_file() and (not old["cut"] or Path(old["cut"]).is_file()):
                os.utime(outp)
                return
        except (ValueError, KeyError):
            pass
    outp.parent.mkdir(parents=True, exist_ok=True)
    with depth.turn():
        build(src, outp, depth_path, prefer, floor)


def rows(a, y0, y1, tall):
    f = a.height / tall
    return a.crop((0, round(y0 * f), a.width, round(y1 * f)))


def build(src, outp, depth_path, prefer, floor):
    srcp = Path(src)
    im = Image.open(srcp).convert("RGB")
    im.thumbnail((3200, 1800), Image.LANCZOS)
    try:
        dep = Image.open(depth.make(src, depth_path)).convert("L")
        fine = Image.fromarray(depth.near(src, depth_path))
    except ImportError:
        dep = Image.new("L", (768, max(1, round(768 * im.height / im.width))), 0)
        fine = dep.convert("F")
    top, bottom = trim_bars(im)
    dep, fine = (rows(a, top, bottom, im.height) for a in (dep, fine))
    im = im.crop((0, top, im.width, bottom))
    if im.width * 900 / im.height < W:
        tall = round(im.width * 900 / W)
        y = (im.height - tall) // 4
        dep, fine = (rows(a, y, y + tall, im.height) for a in (dep, fine))
        im = im.crop((0, y, im.width, y + tall))
    p = plan(im, dep, prefer, floor) or plan(im, dep, "auto", floor)
    if p is None:
        raise RuntimeError("no place for the clock")
    pic = frame(im, p, SHARP)
    data = dict(version=VERSION, source=str(srcp), prefer=prefer, floor=floor, image=str(outp.with_suffix(".jpg")), kind=p["kind"], clock=p["clock"], gap=ROW_GAP,
                light=p["light"], pad=p["pad"], clear=p["clear"], sliders=p["sliders"], chip=p["chip"], chipAt=p["chipAt"], score=p["score"])
    shaded = shade(pic, 0, p)
    put(outp.with_suffix(".jpg"), lambda t: shaded.save(t, "JPEG", quality=92))

    def save(path, cut, box, done):
        if cut is not None:
            put(path, lambda t: cut.save(t, "PNG", compress_level=1))
        data.update(cut=str(path) if cut is not None else "", cutBox=box or [0, 0, 0, 0], done=done)
        put(outp, lambda t: Path(t).write_text(json.dumps(data)))

    if p["cut"] is None:
        data["back"], data["lum"] = backdrop(shaded, None, None, p)
        save(outp, None, None, True)
    else:
        cut, box = cutout(pic, dep, p, fine)
        if cut is None:
            data["back"], data["lum"] = backdrop(shaded, None, None, p)
        else:
            cut = shade(cut, box[1], p)
            data["back"], data["lum"] = backdrop(shaded, cut, box, p)
        save(outp.with_suffix(".png"), cut, box, True)
    tidy(outp.parent)


def main(src, out, depth_path, prefer, floor):
    depth.calm()
    try:
        make(src, out, depth_path, prefer, max(SHEET, min(H, floor)))
        print(Path(out), flush=True)
        return 0
    except ImportError as e:
        print(f"scene: missing python module ({e.name})", file=sys.stderr)
        return 2
    except Exception as e:
        print(f"scene: {e}", file=sys.stderr)
        return 1
