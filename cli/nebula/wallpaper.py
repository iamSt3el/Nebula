import json
import os
import random
import sys
from pathlib import Path

from nebula import settings
from nebula.paths import COLORS, HOME

IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".gif", ".bmp"}


def _scheme(args) -> None:
    from nebula import scheme
    saved = sys.argv
    sys.argv = ["nebula scheme generate", *args]
    try:
        scheme.main()
    except SystemExit as e:
        if e.code not in (None, 0):
            print(f"[nebula] scheme generate exited with {e.code}", file=sys.stderr)
    finally:
        sys.argv = saved


def defaults() -> dict:
    t = settings.section("theme")
    return {
        "scheme": t.get("matugenScheme", "scheme-content"),
        "mode": t.get("matugenTheme", "dark"),
    }


def apply(wallpaper, scheme, mode) -> int:
    if not os.path.isfile(wallpaper):
        print(f"[nebula] no such image: {wallpaper}", file=sys.stderr)
        return 1
    mode = mode.lower()
    from nebula import video
    if video.is_video(wallpaper):
        still = video.poster(wallpaper)
        if not still:
            print(f"[nebula] could not read a frame from {wallpaper}", file=sys.stderr)
            return 1
        _scheme([still, scheme, mode, "--source", wallpaper])
        return 0
    _scheme([wallpaper, scheme, mode])
    return 0


def current() -> str:
    try:
        c = json.loads(COLORS.read_text())
    except Exception:
        return ""
    return c.get("sourceWallpaper") or c.get("wallpaper") or ""


def wallpaper_dir() -> Path:
    d = settings.section("general").get("wallpaperDir") or str(HOME / "wallpaper")
    return Path(os.path.expanduser(d))


def pick_random(folder: Path) -> str:
    now = current()
    files = [str(p) for p in folder.rglob("*")
             if p.is_file() and p.suffix.lower() in IMAGE_EXTS and "/." not in str(p)]
    choices = [f for f in files if f != now] or files
    return random.choice(choices) if choices else ""
