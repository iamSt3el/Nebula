import os
import sys
import tempfile
import urllib.request
from pathlib import Path

from nebula.paths import CACHE_DIR

MODEL_URL = "https://huggingface.co/onnx-community/depth-anything-v2-small/resolve/main/onnx/model_quantized.onnx"
MODEL = CACHE_DIR / "depth" / "model_quantized.onnx"
OUT_WIDTH = 768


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


def make(src: str, out: str) -> str:
    srcp, outp = Path(src), Path(out)
    if outp.is_file() and outp.stat().st_mtime >= srcp.stat().st_mtime:
        return str(outp)

    import numpy as np
    import onnxruntime as ort
    from PIL import Image, ImageFilter

    opts = ort.SessionOptions()
    opts.intra_op_num_threads = 2
    opts.inter_op_num_threads = 1
    sess = ort.InferenceSession(str(_model()), sess_options=opts, providers=["CPUExecutionProvider"])

    im = Image.open(srcp).convert("RGB")
    w, h = im.size
    s = 392 / min(w, h)
    iw = max(14, round(w * s / 14) * 14)
    ih = max(14, round(h * s / 14) * 14)
    x = np.asarray(im.resize((iw, ih), Image.BICUBIC), dtype=np.float32) / 255.0
    x = (x - np.array([0.485, 0.456, 0.406], dtype=np.float32)) / np.array([0.229, 0.224, 0.225], dtype=np.float32)
    d = sess.run(None, {sess.get_inputs()[0].name: x.transpose(2, 0, 1)[None].astype(np.float32)})[0].squeeze()
    lo, hi = np.percentile(d, 1), np.percentile(d, 99)
    d = np.clip((d - lo) / max(hi - lo, 1e-6), 0, 1)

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
    try:
        print(make(src, out))
        return 0
    except ImportError as e:
        print(f"depth: missing python module ({e.name}); install python-onnxruntime", file=sys.stderr)
        return 2
    except Exception as e:
        print(f"depth: {e}", file=sys.stderr)
        return 1
