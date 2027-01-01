import contextlib
import fcntl
import hashlib
import os
import sys
import tempfile
import urllib.request
from pathlib import Path

from nebula.paths import CACHE_DIR

MODEL_URL = "https://huggingface.co/onnx-community/depth-anything-v2-small/resolve/main/onnx/model_quantized.onnx"
MODEL = CACHE_DIR / "depth" / "model_quantized.onnx"
OUT_WIDTH = 768
FINE = 518
KEEP = 24


def calm():
    with contextlib.suppress(OSError, AttributeError):
        os.sched_setscheduler(0, os.SCHED_IDLE, os.sched_param(0))


@contextlib.contextmanager
def turn():
    folder = CACHE_DIR / "wallpaper-depth"
    folder.mkdir(parents=True, exist_ok=True)
    with open(folder / ".turn", "w") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        yield


def home(src) -> Path:
    return CACHE_DIR / "wallpaper-depth" / (hashlib.md5(str(src).encode()).hexdigest() + ".png")


def _model() -> Path:
    if MODEL.is_file() and MODEL.stat().st_size > 1_000_000:
        return MODEL
    MODEL.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=MODEL.parent, suffix=".part")
    os.close(fd)
    try:
        with urllib.request.urlopen(MODEL_URL, timeout=120) as r, open(tmp, "wb") as f:
            while True:
                chunk = r.read(1 << 20)
                if not chunk:
                    break
                f.write(chunk)
        os.replace(tmp, MODEL)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)
    return MODEL


def session(threads: int = 2):
    import onnxruntime as ort

    opts = ort.SessionOptions()
    opts.intra_op_num_threads = threads
    opts.inter_op_num_threads = 1
    opts.add_session_config_entry("session.intra_op.allow_spinning", "0")
    return ort.InferenceSession(str(_model()), sess_options=opts, providers=["CPUExecutionProvider"])


def infer(sess, im, short: int):
    import numpy as np
    from PIL import Image

    w, h = im.size
    s = short / min(w, h)
    iw = max(14, round(w * s / 14) * 14)
    ih = max(14, round(h * s / 14) * 14)
    x = np.asarray(im.resize((iw, ih), Image.BICUBIC), dtype=np.float32) / 255.0
    x = (x - np.array([0.485, 0.456, 0.406], dtype=np.float32)) / np.array([0.229, 0.224, 0.225], dtype=np.float32)
    d = sess.run(None, {sess.get_inputs()[0].name: x.transpose(2, 0, 1)[None].astype(np.float32)})[0].squeeze()
    lo, hi = np.percentile(d, 1), np.percentile(d, 99)
    return np.clip((d - lo) / max(hi - lo, 1e-6), 0, 1).astype(np.float32)


def tidy(folder: Path):
    maps = sorted(folder.glob("*.npy"), key=lambda f: f.stat().st_mtime, reverse=True)
    for stale in maps[KEEP:]:
        stale.unlink(missing_ok=True)


def near(src, out=None):
    import numpy as np
    from PIL import Image

    srcp, kept = Path(src), Path(out or home(src)).with_suffix(".npy")
    try:
        if kept.stat().st_mtime >= srcp.stat().st_mtime:
            d = np.load(kept)
            os.utime(kept)
            return d.astype(np.float32)
    except (OSError, ValueError):
        pass
    d = infer(session(), Image.open(srcp).convert("RGB"), FINE).astype(np.float16)
    kept.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=kept.parent, suffix=".part")
    with os.fdopen(fd, "wb") as f:
        np.save(f, d)
    os.replace(tmp, kept)
    tidy(kept.parent)
    return d.astype(np.float32)


def fresh(out: Path, src: Path) -> bool:
    return out.is_file() and out.stat().st_mtime >= src.stat().st_mtime


def make(src: str, out: str) -> str:
    srcp, outp = Path(src), Path(out)
    if fresh(outp, srcp):
        return str(outp)

    import numpy as np
    from PIL import Image, ImageFilter

    with Image.open(srcp) as im:
        w, h = im.size
    d = near(src, out)

    ow = OUT_WIDTH
    oh = max(1, round(ow * h / w))
    dm = Image.fromarray((d * 255).astype(np.uint8), "L").resize((ow, oh), Image.BICUBIC)
    dm = dm.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(2))

    outp.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=outp.parent, suffix=".png")
    os.close(fd)
    dm.save(tmp, "PNG")
    os.replace(tmp, outp)
    return str(outp)


def main(src: str, out: str) -> int:
    calm()
    try:
        with contextlib.nullcontext() if fresh(Path(out), Path(src)) else turn():
            print(make(src, out))
        return 0
    except ImportError as e:
        print(f"depth: missing python module ({e.name}); install python-onnxruntime", file=sys.stderr)
        return 2
    except Exception as e:
        print(f"depth: {e}", file=sys.stderr)
        return 1
