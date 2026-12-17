import json
import os
import pwd
import shlex
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from nebula.paths import CACHE_DIR, COLORS, CONFIG_DIR, HOME, SETTINGS, SHELL_DIR

ETC = Path("/etc/greetd")
CONFIG = ETC / "config.toml"
BACKUP = ETC / "config.toml.nebula-bak"
SWAY = ETC / "nebula-sway.conf"
LAUNCH = ETC / "nebula-greeter.sh"
SWAY_RUN = ETC / "nebula-greeter-sway.sh"
PREVIOUS = ETC / "nebula-previous-dm"
DM_LINK = Path("/etc/systemd/system/display-manager.service")
QML_DIR = HOME / ".local" / "lib" / "qt6" / "qml"
LOG = "/tmp/nebula-greeter.log"
SWAY_LOG = "/tmp/nebula-greeter-sway.log"
USER = "greeter"


def current_dm() -> str:
    if not DM_LINK.is_symlink() and not DM_LINK.exists():
        return ""
    name = Path(os.path.realpath(DM_LINK)).name
    return name[:-len(".service")] if name.endswith(".service") else name


def ours() -> bool:
    try:
        text = CONFIG.read_text(errors="ignore")
        return str(SWAY) in text or str(SWAY_RUN) in text
    except OSError:
        return False


def _has_user() -> bool:
    try:
        pwd.getpwnam(USER)
        return True
    except KeyError:
        return False


def status() -> dict:
    return {
        "greetd": bool(shutil.which("greetd")),
        "sway": bool(shutil.which("sway")),
        "user": _has_user(),
        "dm": current_dm(),
        "ours": ours(),
        "shellDir": str(SHELL_DIR),
    }


def _vt() -> str:
    try:
        for line in CONFIG.read_text(errors="ignore").splitlines():
            key, _, val = line.partition("=")
            if key.strip() == "vt" and val.strip():
                return val.strip()
    except OSError:
        pass
    return "1"


def _config_text() -> str:
    return (
        "[terminal]\n"
        f"vt = {_vt()}\n"
        "\n"
        "[default_session]\n"
        f'command = "{SWAY_RUN}"\n'
        f'user = "{USER}"\n'
    )


def _sway_text() -> str:
    return (
        "xwayland disable\n"
        f'exec "{LAUNCH}; swaymsg exit > /dev/null 2>&1"\n'
    )


def _sway_run_text() -> str:
    q = shlex.quote
    return (
        "#!/bin/sh\n"
        "printf '\\033[2J\\033[3J\\033[H\\033[?25l'\n"
        f"exec sway --config {q(str(SWAY))} > {SWAY_LOG} 2>&1\n"
    )


def _launch_text() -> str:
    q = shlex.quote
    return (
        "#!/bin/sh\n"
        f"export HOME={q(str(HOME))}\n"
        f"export XDG_CONFIG_HOME={q(str(CONFIG_DIR.parent))}\n"
        "export XDG_CACHE_HOME=/tmp/nebula-greeter-cache\n"
        "export QT_QPA_PLATFORM=wayland\n"
        f"export QML_IMPORT_PATH={q(str(QML_DIR))}\n"
        f"exec quickshell -p {q(str(SHELL_DIR / 'greeter.qml'))} > {LOG} 2>&1\n"
    )


def _acl(spec: str, path: Path, default: bool = False) -> bool:
    if not path.exists():
        return True
    args = ["setfacl", "-d", "-m", spec, str(path)] if default else ["setfacl", "-m", spec, str(path)]
    return subprocess.run(args, capture_output=True).returncode == 0


def _walk_down(target: Path) -> list:
    out = []
    try:
        rel = target.resolve().relative_to(HOME.resolve())
    except ValueError:
        return out
    p = HOME
    out.append(p)
    for part in rel.parts:
        p = p / part
        out.append(p)
    return out


def _wallpaper() -> Path | None:
    try:
        c = json.loads(COLORS.read_text())
    except (OSError, ValueError):
        return None
    w = c.get("wallpaper") or ""
    return Path(w) if w else None


def share() -> list:
    failed = []
    walk = []
    for target in (SHELL_DIR, CACHE_DIR, CONFIG_DIR, QML_DIR):
        walk += _walk_down(target)[:-1]
    wall = _wallpaper()
    if wall:
        walk += _walk_down(wall.parent)
    seen = set()
    for d in walk:
        if d in seen or not d.is_dir():
            continue
        seen.add(d)
        if not _acl(f"u:{USER}:x", d):
            failed.append(str(d))
    for d in (SHELL_DIR, CACHE_DIR, CONFIG_DIR, QML_DIR):
        if not _acl(f"u:{USER}:rx", d):
            failed.append(str(d))
    for d in (CACHE_DIR, CONFIG_DIR):
        _acl(f"u:{USER}:r", d, default=True)
    for f in (COLORS, SETTINGS, wall):
        if f and f.is_file() and not _acl(f"u:{USER}:r", f):
            failed.append(str(f))
    if CACHE_DIR.is_dir():
        for sub in CACHE_DIR.iterdir():
            if sub.is_dir():
                _acl(f"u:{USER}:rx", sub)
    return failed


def _sudo(*args) -> bool:
    r = subprocess.run(["sudo", *args])
    return r.returncode == 0


def _put(text: str, dest: Path, mode: str) -> bool:
    with tempfile.NamedTemporaryFile("w", delete=False) as t:
        t.write(text)
        tmp = t.name
    try:
        return _sudo("install", "-Dm" + mode, tmp, str(dest))
    finally:
        os.unlink(tmp)


def _greeter_reads(path: Path) -> bool:
    return subprocess.run(["sudo", "-u", USER, "test", "-r", str(path)], capture_output=True).returncode == 0


def check() -> list:
    must = [SHELL_DIR / "greeter.qml", SHELL_DIR / "shell.qml", COLORS, SETTINGS, QML_DIR / "Nebula" / "qmldir"]
    return [str(p) for p in must if p.exists() and not _greeter_reads(p)]


def enable() -> int:
    st = status()
    missing = [n for n in ("greetd", "sway") if not st[n]]
    if missing:
        print(f"nebula greeter: install {' and '.join(missing)} first (sudo pacman -S {' '.join(missing)})", file=sys.stderr)
        return 1
    if not st["user"]:
        print(f"nebula greeter: the '{USER}' user is missing; reinstall greetd", file=sys.stderr)
        return 1

    failed = share()
    if failed:
        print("nebula greeter: could not share these with the login screen: " + ", ".join(failed), file=sys.stderr)

    if not _sudo("usermod", "-aG", "video", USER):
        print(f"nebula greeter: could not add {USER} to the video group", file=sys.stderr)
        return 1

    blocked = check()
    if blocked:
        print("nebula greeter: the login screen can't read: " + ", ".join(blocked), file=sys.stderr)
        print("nebula greeter: left your current login screen as it is", file=sys.stderr)
        return 1

    if CONFIG.exists() and not ours() and not BACKUP.exists():
        if not _sudo("cp", "-a", str(CONFIG), str(BACKUP)):
            return 1
    if not (_put(_launch_text(), LAUNCH, "755") and _put(_sway_text(), SWAY, "644")
            and _put(_sway_run_text(), SWAY_RUN, "755")
            and _put(_config_text(), CONFIG, "644")):
        print("nebula greeter: could not write the files in /etc/greetd", file=sys.stderr)
        return 1
    print(f"Wrote {CONFIG}, {SWAY.name}, {SWAY_RUN.name} and {LAUNCH.name}")

    dm = st["dm"]
    if dm and dm != "greetd" and not PREVIOUS.exists():
        _put(dm + "\n", PREVIOUS, "644")
    if dm and dm != "greetd" and not _sudo("systemctl", "disable", dm + ".service"):
        print(f"nebula greeter: could not turn off {dm}", file=sys.stderr)
        return 1
    if dm != "greetd":
        if not _sudo("systemctl", "enable", "greetd.service"):
            print("nebula greeter: could not enable greetd", file=sys.stderr)
            if dm:
                _sudo("systemctl", "enable", dm + ".service")
            return 1
        print(f"greetd replaces {dm} from the next boot" if dm else "greetd starts from the next boot")
    print("If the login screen ever fails to show, press Ctrl+Alt+F2 for a text login.")
    return 0


def disable() -> int:
    if not ours():
        print("Nebula's login screen is not set up.")
        return 0
    prev = ""
    try:
        prev = PREVIOUS.read_text().strip()
    except OSError:
        pass
    ok = True
    if BACKUP.exists():
        ok = _sudo("mv", "-f", str(BACKUP), str(CONFIG)) and ok
    if prev:
        ok = _sudo("systemctl", "disable", "greetd.service") and ok
        ok = _sudo("systemctl", "enable", prev + ".service") and ok
        print(f"{prev} is the login screen again from the next boot")
    ok = _sudo("rm", "-f", str(SWAY), str(SWAY_RUN), str(LAUNCH), str(PREVIOUS)) and ok
    if not prev and not BACKUP.exists() and ours():
        print(f"greetd still points at Nebula's files; edit {CONFIG} to pick another greeter")
    return 0 if ok else 1


def main(action: str, as_json: bool = False) -> int:
    if action == "enable":
        return enable()
    if action == "disable":
        return disable()
    st = status()
    if as_json:
        print(json.dumps(st))
        return 0
    print(f"greetd: {'installed' if st['greetd'] else 'not installed'}")
    print(f"login screen in use: {st['dm'] or 'none'}")
    print(f"Nebula's greeter: {'on' if st['ours'] else 'off'}")
    return 0
