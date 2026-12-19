import json
import os
import re
import subprocess
import sys

from nebula import __version__
from nebula.paths import SHELL_DIR, STATE_DIR

PENDING = STATE_DIR / "update-pending"
ALL_STEPS = ["base", "packages", "fonts", "python", "plugins", "system", "hypr"]
RULES = [
    ("plugins/", ["plugins"]),
    ("cli/launcher/", ["system"]),
    ("assets/applications/", ["system"]),
    ("assets/fonts/", ["fonts"]),
    ("config/hypr/nebula/", ["hypr"]),
    ("config/matugen/", ["system"]),
]

ENV = dict(os.environ, GIT_TERMINAL_PROMPT="0", LC_ALL="C")


def _git(*args, timeout=20):
    try:
        r = subprocess.run(["git", "-C", str(SHELL_DIR), *args], capture_output=True, text=True,
                           timeout=timeout, env=ENV, stdin=subprocess.DEVNULL)
    except (OSError, subprocess.TimeoutExpired):
        return 1, ""
    return r.returncode, r.stdout.strip()


def steps_for(files):
    if "install.sh" in files:
        return list(ALL_STEPS)
    want = set()
    for f in files:
        for prefix, steps in RULES:
            if f.startswith(prefix):
                want.update(steps)
    return [s for s in ALL_STEPS if s in want]


def pending() -> list:
    try:
        saved = PENDING.read_text().split()
    except OSError:
        return []
    return [s for s in ALL_STEPS if s in saved]


def _save_pending(steps):
    want = set(steps) | set(pending())
    if not want:
        return
    PENDING.parent.mkdir(parents=True, exist_ok=True)
    PENDING.write_text("".join(f"{s}\n" for s in ALL_STEPS if s in want))


def status(fetch=True) -> dict:
    out = {"repo": False, "behind": 0, "dirty": False, "changes": [], "current": "", "latest": "",
           "dir": str(SHELL_DIR), "error": "", "files": [], "steps": pending(),
           "unfinished": bool(pending()),
           "version": __version__, "latestVersion": ""}
    code, upstream = _git("rev-parse", "--abbrev-ref", "--symbolic-full-name", "@{u}")
    if code != 0 or not upstream:
        out["error"] = "This copy of Nebula does not follow a branch on GitHub, so it can't update itself."
        return out
    out["repo"] = True
    out["upstream"] = upstream
    if fetch:
        code, _ = _git("fetch", "--quiet", timeout=60)
        if code != 0:
            out["error"] = "Could not reach GitHub."
    _, out["current"] = _git("rev-parse", "--short", "HEAD")
    _, out["latest"] = _git("rev-parse", "--short", "@{u}")
    _, init = _git("show", "@{u}:cli/nebula/__init__.py")
    m = re.search(r'__version__\s*=\s*"([^"]+)"', init)
    out["latestVersion"] = m.group(1) if m else ""
    _, n = _git("rev-list", "--count", "HEAD..@{u}")
    out["behind"] = int(n) if n.isdigit() else 0
    _, dirty = _git("status", "--porcelain", "--untracked-files=no")
    out["dirty"] = dirty != ""
    if out["behind"]:
        _, log = _git("log", "--no-merges", "-n", "40", "--format=%h%x1f%s%x1f%cs", "HEAD..@{u}")
        for line in log.splitlines():
            parts = line.split("\x1f")
            if len(parts) == 3:
                out["changes"].append({"sha": parts[0], "subject": parts[1], "date": parts[2]})
        _, files = _git("diff", "--name-only", "HEAD", "@{u}")
        out["files"] = [f for f in files.splitlines() if f]
        want = set(steps_for(out["files"])) | set(out["steps"])
        out["steps"] = [s for s in ALL_STEPS if s in want]
    _, ahead = _git("rev-list", "--count", "@{u}..HEAD")
    out["ahead"] = int(ahead) if ahead.isdigit() else 0
    return out


def pull() -> int:
    s = status(fetch=True)
    if not s["repo"]:
        print(s["error"], file=sys.stderr)
        return 1
    if s["behind"] == 0:
        print("Already up to date.")
        return 0
    if s["dirty"]:
        print(f"Your Nebula folder has changes of its own ({s['dir']}). Commit or stash them, then update again.",
              file=sys.stderr)
        return 1
    code, _ = _git("merge", "--ff-only", "@{u}", timeout=60)
    if code != 0:
        print("Your Nebula folder has commits that are not on GitHub, so it can't move to the new version.",
              file=sys.stderr)
        return 1
    _save_pending(s["steps"])
    _, now = _git("rev-parse", "--short", "HEAD")
    print(f"Moved to {now} ({s['behind']} new {'change' if s['behind'] == 1 else 'changes'}).")
    return 0


def _print_changes(s):
    n = s["behind"]
    newer = s["latestVersion"] if s["latestVersion"] and s["latestVersion"] != s["version"] else ""
    head = f"Nebula {newer} is out. " if newer else ""
    print(f"{head}{n} new {'change' if n == 1 else 'changes'} on GitHub ({s['current']} → {s['latest']}):")
    for c in s["changes"][:15]:
        print(f"  {c['date']}  {c['subject']}")
    if len(s["changes"]) > 15:
        print(f"  … and {len(s['changes']) - 15} more")


def run(yes=False) -> int:
    s = status(fetch=True)
    if not s["repo"]:
        print(s["error"], file=sys.stderr)
        return 1
    if s["error"]:
        print(s["error"], file=sys.stderr)
        return 1
    if s["behind"] == 0 and not s["unfinished"]:
        print(f"Nebula is up to date ({s['current']}).")
        return 0
    if s["behind"]:
        _print_changes(s)
    else:
        print("The last update did not finish. Running the steps that are left.")
    if s["behind"] and s["dirty"]:
        print(f"\nYour Nebula folder has changes of its own ({s['dir']}). Commit or stash them, then update again.",
              file=sys.stderr)
        return 1
    if not yes and sys.stdin.isatty():
        ans = input("\nUpdate now? [Y/n] ").strip().lower()
        if ans in ("n", "no"):
            return 0
    if pull() != 0:
        return 1
    if not s["steps"]:
        print("Nothing to rebuild.")
        return 0
    print(f"Refreshing: {', '.join(s['steps'])}")
    code = subprocess.run(["bash", str(SHELL_DIR / "install.sh"), "--update", "--steps", ",".join(s["steps"])],
                          env=dict(os.environ, NEBULA_INSTALL_DIR=str(SHELL_DIR))).returncode
    if code != 0:
        print("nebula: the update stopped. Fix what it reported and run `nebula update` again.", file=sys.stderr)
        return code
    return 0


def main(action, as_json=False, fetch=True, yes=False) -> int:
    if action == "check":
        s = status(fetch=fetch)
        if as_json:
            print(json.dumps(s))
        elif not s["repo"]:
            print(s["error"])
        elif s["behind"] == 0 and s["unfinished"]:
            print("The last update did not finish. Run `nebula update` to finish it.")
        elif s["behind"] == 0:
            print(f"Nebula is up to date ({s['current']}).")
        else:
            _print_changes(s)
        return 0
    if action == "pull":
        return pull()
    return run(yes=yes)
