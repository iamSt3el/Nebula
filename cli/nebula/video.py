import hashlib
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

from nebula.paths import HOME, greeter_can_enter

VIDEO_EXTS = {".mp4", ".webm", ".mkv", ".mov", ".m4v"}
CACHE = HOME / ".cache" / "quickshell" / "video-wall"
DEVICE = "/dev/dri/renderD128"


def is_video(path) -> bool:
    return Path(str(path)).suffix.lower() in VIDEO_EXTS


def _key(src: str) -> str:
    st = os.stat(src)
    return hashlib.md5(f"{os.path.abspath(src)}:{st.st_size}:{int(st.st_mtime)}".encode()).hexdigest()


def _fresh(out: Path) -> bool:
    return out.is_file() and out.stat().st_size > 0


def poster(src: str) -> str:
    CACHE.mkdir(parents=True, exist_ok=True)
    greeter_can_enter(CACHE)
    out = CACHE / f"{_key(src)}.jpg"
    if _fresh(out):
        return str(out)
    tmp = out.with_suffix(f".{os.getpid()}.jpg")
    r = subprocess.run(["ffmpeg", "-nostdin", "-y", "-loglevel", "error", "-i", src,
                        "-frames:v", "1", "-q:v", "2", str(tmp)], capture_output=True, text=True)
    if r.returncode != 0 or not _fresh(tmp):
        tmp.unlink(missing_ok=True)
        sys.stderr.write(r.stderr)
        return ""
    tmp.replace(out)
    return str(out)


def probe(src: str) -> dict:
    r = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
                        "stream=codec_name,width,height,avg_frame_rate:format=duration,size",
                        "-of", "json", src], capture_output=True, text=True)
    try:
        j = json.loads(r.stdout)
        s = j["streams"][0]
        num, _, den = s.get("avg_frame_rate", "0/1").partition("/")
        fps = float(num) / float(den or 1) if float(den or 1) else 0
        return {"codec": s.get("codec_name", ""), "width": int(s.get("width", 0)),
                "height": int(s.get("height", 0)), "fps": round(fps, 3),
                "duration": float(j.get("format", {}).get("duration", 0) or 0),
                "size": int(j.get("format", {}).get("size", 0) or 0)}
    except Exception:
        return {}


def _encode(src: str, tmp: Path, height: int, fps: int) -> bool:
    scale = f"fps={fps},scale=-2:'min({height},ih)'"
    tries = []
    if os.path.exists(DEVICE):
        tries.append(["ffmpeg", "-nostdin", "-y", "-loglevel", "error", "-hwaccel", "vaapi",
                      "-hwaccel_device", DEVICE, "-hwaccel_output_format", "vaapi", "-i", src, "-an", "-sn",
                      "-vf", f"fps={fps},scale_vaapi=w=-2:h='min({height},ih)':format=nv12", "-c:v", "h264_vaapi",
                      "-qp", "16", "-g", str(fps), "-bf", "0", "-movflags", "+faststart", str(tmp)])
        tries.append(["ffmpeg", "-nostdin", "-y", "-loglevel", "error", "-vaapi_device", DEVICE, "-i", src,
                      "-an", "-sn", "-vf", f"{scale},format=nv12,hwupload", "-c:v", "h264_vaapi",
                      "-qp", "16", "-g", str(fps), "-bf", "0", "-movflags", "+faststart", str(tmp)])
    tries.append(["ffmpeg", "-nostdin", "-y", "-loglevel", "error", "-i", src, "-an", "-sn",
                  "-vf", scale, "-c:v", "libx264", "-preset", "veryfast", "-crf", "16", "-pix_fmt", "yuv420p",
                  "-g", str(fps), "-bf", "0", "-movflags", "+faststart", str(tmp)])
    for cmd in tries:
        r = subprocess.run(cmd, capture_output=True, text=True)
        if r.returncode == 0 and _fresh(tmp):
            return True
        tmp.unlink(missing_ok=True)
    return False


def needs_convert(src: str, height: int, fps: int) -> bool:
    info = probe(src)
    if not info:
        return True
    return (info["codec"] not in ("h264", "hevc", "vp9") or info["height"] > height
            or info["fps"] > fps + 0.5)


def preview(src: str) -> str:
    CACHE.mkdir(parents=True, exist_ok=True)
    out = CACHE / f"{_key(src)}-preview.webp"
    if _fresh(out):
        return str(out)
    tmp = CACHE / f".{out.stem}.{os.getpid()}.webp"
    r = subprocess.run(["ffmpeg", "-nostdin", "-y", "-loglevel", "error", "-t", "3", "-i", src, "-an",
                        "-vf", "fps=12,scale=480:-2:flags=lanczos", "-c:v", "libwebp_anim", "-q:v", "60",
                        "-loop", "0", str(tmp)], capture_output=True, text=True)
    if r.returncode != 0 or not _fresh(tmp):
        tmp.unlink(missing_ok=True)
        return ""
    tmp.replace(out)
    return str(out)


def prepare(src: str, height: int, fps: int, convert: bool, cached_only: bool = False) -> str:
    if not convert:
        return src
    CACHE.mkdir(parents=True, exist_ok=True)
    out = CACHE / f"{_key(src)}-{height}p{fps}q16.mp4"
    if _fresh(out):
        return str(out)
    if not needs_convert(src, height, fps):
        return src
    if cached_only:
        return ""
    tmp = CACHE / f".{out.stem}.{os.getpid()}.mp4"
    if not _encode(src, tmp, height, fps):
        print(f"[nebula] could not convert {src}; playing it as it is", file=sys.stderr)
        return src
    tmp.replace(out)
    return str(out)


def ready(src: str) -> str:
    try:
        made = [f for f in CACHE.glob(f"{_key(src)}-*.mp4") if _fresh(f)]
    except OSError:
        return src
    return str(max(made, key=lambda f: f.stat().st_mtime)) if made else src


def clean(keep: str, spare: int = 4) -> None:
    if not CACHE.is_dir():
        return
    old = sorted((p for p in CACHE.glob("*.mp4") if not p.name.startswith(".") and str(p) != keep),
                 key=lambda p: p.stat().st_mtime, reverse=True)
    for p in old[spare:]:
        p.unlink(missing_ok=True)
    previews = sorted(CACHE.glob("*-preview.webp"), key=lambda p: p.stat().st_mtime, reverse=True)
    for p in previews[40:]:
        p.unlink(missing_ok=True)


def main(a) -> int:
    if a.act in ("poster", "prepare", "info", "preview"):
        if not a.src or not os.path.isfile(a.src):
            print(f"nebula: no such video: {a.src}", file=sys.stderr)
            return 1
        if a.act == "poster":
            out = poster(a.src)
        elif a.act == "preview":
            still = poster(a.src)
            print(still)
            out = preview(a.src)
        elif a.act == "info":
            print(json.dumps(probe(a.src)))
            return 0
        else:
            out = prepare(a.src, a.height, a.fps, not a.no_convert, a.cached_only)
            if not out:
                return 3
            if out != a.src:
                clean(out)
        if not out:
            return 1
        print(out)
        return 0
    qs = shutil.which("qs") or shutil.which("quickshell")
    if not qs:
        print("nebula: quickshell is not installed", file=sys.stderr)
        return 1
    from nebula.paths import SHELL_DIR
    return subprocess.run([qs, "ipc", "--path", str(SHELL_DIR), "call", "videowall", a.act]).returncode
