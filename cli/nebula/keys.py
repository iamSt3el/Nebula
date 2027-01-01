import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

from nebula import hypr

ORDER = ("SUPER", "SHIFT", "CTRL", "ALT")
ALIASES = {"CONTROL": "CTRL", "ENTER": "RETURN", "MOD4": "SUPER", "WIN": "SUPER", "LOGO": "SUPER"}
DIGIT = "#"
SHIPPED = Path(__file__).resolve().parents[2] / "config/hypr/nebula/keybinds.lua"
SETS = {"basics": hypr.HYPR / "nebula/basics.lua", "nebula": hypr.HYPR / "nebula/keybinds.lua"}
NOTE = "-- Written by Nebula. `nebula keys remove basics` takes it out again.\n"
UNBINDS = hypr.HYPR / "nebula/unbinds.lua"
UNBINDS_NOTE = "-- Written by Nebula. Your own shortcuts on these keys are paused so Nebula's work.\n-- `nebula keys first off` brings them back.\n"

ARROWS = (("left", "l"), ("right", "r"), ("up", "u"), ("down", "d"))
STEPS = {"left": (-50, 0), "right": (50, 0), "up": (0, -50), "down": (0, 50)}
HELD = "{ locked = true, repeating = true }"
LOCKED = "{ locked = true }"


def run_cmd(command: str) -> str:
    return f"hl.dsp.exec_cmd({json.dumps(command)})"


BASICS = [
    ("terminal", "Open kitty", r"exec_cmd\(\s*\"[^\"]*\b(kitty|foot|alacritty|wezterm|ghostty|konsole|ptyxis|gnome-terminal)\b",
     [("SUPER + RETURN", run_cmd("kitty"), "")]),
    ("files", "Open your files", r"exec_cmd\(\s*\"[^\"]*\b(dolphin|nautilus|thunar|nemo|pcmanfm|xdg-open ~)",
     [("SUPER + E", run_cmd("xdg-open ~"), "")]),
    ("browser", "Open the browser", r"exec_cmd\(\s*\"[^\"]*\b(firefox|chrom\w*|brave|zen|librewolf|vivaldi|default-web-browser)",
     [("SUPER + B", run_cmd('gtk-launch "$(xdg-settings get default-web-browser)"'), "")]),
    ("close", "Close the window", r"window\.close\(", [("SUPER + Q", "hl.dsp.window.close()", "")]),
    ("quit", "Force quit the app", r"window\.kill\(|\bkill\b", [("SUPER + SHIFT + Q", "hl.dsp.window.kill()", "")]),
    ("fullscreen", "Fullscreen", r"window\.fullscreen\(", [("SUPER + F", 'hl.dsp.window.fullscreen({ mode = "fullscreen" })', "")]),
    ("float", "Float the window", r"window\.float\(", [("SUPER + T", 'hl.dsp.window.float({ action = "toggle" })', "")]),
    ("split", "Flip the split", r"togglesplit", [("SUPER + J", 'hl.dsp.layout("togglesplit")', "")]),
    ("focus", "Move to another window", r"focus\(\{\s*direction",
     [(f"SUPER + {a}", f'hl.dsp.focus({{ direction = "{a}" }})', "") for a, _ in ARROWS]),
    ("swap", "Swap two windows", r"window\.swap\(",
     [(f"SUPER + ALT + {a}", f'hl.dsp.window.swap({{ direction = "{d}" }})', "") for a, d in ARROWS]),
    ("resize", "Resize the window", r"window\.resize\(\{|resizeactive",
     [(f"SUPER + SHIFT + {a}", f"hl.dsp.window.resize({{ x = {STEPS[a][0]}, y = {STEPS[a][1]}, relative = true }})", "{ repeating = true }")
      for a, _ in ARROWS]),
    ("drag", "Drag a window", r"window\.drag\(", [("SUPER + mouse:272", "hl.dsp.window.drag()", "{ mouse = true }")]),
    ("stretch", "Resize with the mouse", r"window\.resize\(\)", [("SUPER + mouse:273", "hl.dsp.window.resize()", "{ mouse = true }")]),
    ("cycle", "Switch windows", r"cycle_next",
     [("ALT + Tab", "hl.dsp.window.cycle_next()", "{ repeating = true }"), ("ALT + Tab", "hl.dsp.window.bring_to_top()", "{ repeating = true }")]),
    ("workspace", "Switch workspace", r"focus\(\{\s*workspace", [(f"SUPER + {DIGIT}", "hl.dsp.focus({ workspace = i })", "")]),
    ("send", "Move a window to a workspace", r"window\.move\(\{\s*workspace",
     [(f"SUPER + SHIFT + {DIGIT}", "hl.dsp.window.move({ workspace = i })", "")]),
    ("next", "Next workspace", r"workspace\s*=\s*\"[me]\+1", [("SUPER + Tab", 'hl.dsp.focus({ workspace = "m+1" })', "")]),
    ("previous", "Previous workspace", r"workspace\s*=\s*\"[me]-1", [("SUPER + SHIFT + Tab", 'hl.dsp.focus({ workspace = "m-1" })', "")]),
    ("scroll", "Scroll through workspaces", r"workspace\s*=\s*\"e[+-]1",
     [("SUPER + mouse_down", 'hl.dsp.focus({ workspace = "e+1" })', ""), ("SUPER + mouse_up", 'hl.dsp.focus({ workspace = "e-1" })', "")]),
    ("volume", "Volume keys", r"set-volume|set-mute|set-sink|set-source",
     [("XF86AudioRaiseVolume", run_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), HELD),
      ("XF86AudioLowerVolume", run_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), HELD),
      ("XF86AudioMute", run_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), LOCKED),
      ("XF86AudioMicMute", run_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), LOCKED)]),
    ("brightness", "Brightness keys", r"brightnessctl",
     [("XF86MonBrightnessUp", run_cmd("brightnessctl -e4 -n2 set 5%+"), HELD),
      ("XF86MonBrightnessDown", run_cmd("brightnessctl -e4 -n2 set 5%-"), HELD)]),
    ("media", "Play and skip keys", r"playerctl",
     [("XF86AudioPlay", run_cmd("playerctl play-pause"), LOCKED), ("XF86AudioPause", run_cmd("playerctl play-pause"), LOCKED),
      ("XF86AudioNext", run_cmd("playerctl next"), LOCKED), ("XF86AudioPrev", run_cmd("playerctl previous"), LOCKED)]),
]


def normalize(key: str) -> str:
    parts = [ALIASES.get(p, p) for p in (s.strip().upper() for s in key.split("+")) if p]
    mods = sorted({p for p in parts if p in ORDER}, key=ORDER.index)
    return " + ".join(mods + [p for p in parts if p not in ORDER])


def family(key: str) -> str:
    return re.sub(r"(^|\+ )\d$", lambda m: m.group(1) + DIGIT, normalize(key))


def strip_comments(text: str) -> str:
    text = re.sub(r"--\[\[.*?\]\]", "", text, flags=re.S)
    return re.sub(r'("(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\')|--[^\n]*', lambda m: m.group(1) or "", text)


def call_args(text: str, start: int) -> list:
    args, depth, begin, i = [], 0, start, start
    while i < len(text):
        c = text[i]
        if c in "\"'":
            i += 1
            while i < len(text) and text[i] != c:
                i += 2 if text[i] == "\\" else 1
        elif c in "({":
            depth += 1
        elif c in ")}":
            if depth == 0:
                return args + [text[begin:i].strip()]
            depth -= 1
        elif c == "," and depth == 0:
            args.append(text[begin:i].strip())
            begin = i + 1
        i += 1
    return args


def key_text(expr: str, names: dict) -> str:
    out = ""
    for part in re.split(r"\.\.", expr):
        part = part.strip()
        quoted = re.fullmatch(r"([\"'])(.*)\1", part, re.S)
        if quoted:
            out += quoted.group(2)
        elif part in names:
            out += names[part]
        elif re.fullmatch(r"\d+", part):
            out += part
        else:
            out += "SUPER" if "mod" in part.lower() else DIGIT
    return out


def modules(text: str) -> list:
    return re.findall(r"require\s*\(?\s*[\"']([\w./-]+)[\"']", text)


def user_binds(paused: bool = False) -> list:
    todo, seen, texts = [hypr.MAIN], set(), []
    while todo:
        path = todo.pop(0)
        if path in seen or path in SETS.values() or (paused and path == UNBINDS):
            continue
        seen.add(path)
        try:
            text = strip_comments(path.read_text())
        except OSError:
            continue
        texts.append(text)
        for name in modules(text):
            base = hypr.HYPR / name.replace(".", "/")
            todo.append(base.with_suffix(".lua") if base.with_suffix(".lua").exists() else base / "init.lua")
    names, binds = {}, []
    for text in texts:
        names.update({n: v for n, _, v in re.findall(r"(\w+)\s*=\s*([\"'])(.*?)\2", text)})
    for text in texts:
        for m in re.finditer(r"\bhl\.(bind|unbind)\s*\(", text):
            args = call_args(text, m.end())
            if not args or not args[0]:
                continue
            key = family(key_text(args[0], names))
            if m.group(1) == "unbind":
                binds = [b for b in binds if b[0] != key]
            elif len(args) > 1:
                does = re.sub(r"(?<![\w.\"'])(\w+)(?![\w\"'(.=]|\s*=)", lambda w: json.dumps(names[w.group(1)]) if w.group(1) in names else w.group(1), args[1])
                binds.append((key, does, key_text(args[0], names)))
    return binds


def plan() -> list:
    own = user_binds()
    taken = {b[0] for b in own}
    rows = []
    for id_, does, same, binds in BASICS:
        free = [b for b in binds if family(b[0]) not in taken]
        mine = next((shown for _, d, shown in own if re.search(same, d)), "")
        rows.append({"id": id_, "does": does, "add": free,
                     "key": binds[0][0] if free else mine or binds[0][0],
                     "state": "add" if free else "yours" if mine else "taken"})
    return rows


def basics_lua(rows: list) -> str:
    out, loop = [], []
    for key, does, opts in (b for r in rows for b in r["add"]):
        head, _, last = key.rpartition(" + ")
        name = 'mod .. "' + key[len("SUPER"):] + '"' if key.startswith("SUPER") else json.dumps(key)
        if last == DIGIT:
            loop.append(f'    hl.bind(mod .. "{head[len("SUPER"):]} + " .. key, {does})')
        else:
            out.append(f"hl.bind({name}, {does}{', ' + opts if opts else ''})")
    text = NOTE + 'local mod = "SUPER"\n\n' + "\n".join(out) + "\n"
    if loop:
        text += "\nfor i = 1, 10 do\n    local key = i % 10\n" + "\n".join(loop) + "\nend\n"
    return text


def is_on(which: str) -> bool:
    return SETS[which].exists() and hypr.is_required(f"nebula.{SETS[which].stem}")


def reload_hyprland() -> None:
    if os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") and shutil.which("hyprctl"):
        subprocess.run(["hyprctl", "reload"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5)


def nebula_keys() -> dict:
    path = SETS["nebula"] if SETS["nebula"].exists() else SHIPPED
    text = strip_comments(path.read_text())
    names = {n: v for n, _, v in re.findall(r"(\w+)\s*=\s*([\"'])(.*?)\2", text)}
    out = {}
    for m in re.finditer(r"\bhl\.bind\s*\(", text):
        args = call_args(text, m.end())
        if len(args) > 1:
            action = re.search(r"quickshell:(\w+)", args[1])
            out[key_text(args[0], names)] = action.group(1) if action else ""
    return out


def is_first() -> bool:
    return UNBINDS.exists() and hypr.is_required("nebula.unbinds")


def first(on: bool) -> str:
    if not on:
        hypr.drop_require("nebula.unbinds")
        UNBINDS.unlink(missing_ok=True)
        return ""
    if not is_on("nebula"):
        return "Nebula's shortcuts are off. Turn them on with `nebula keys add nebula`."
    hypr.write_atomic(UNBINDS, UNBINDS_NOTE + "\n" + "".join(f"hl.unbind({json.dumps(k)})\n" for k in nebula_keys()))
    hypr.ensure_require("nebula.unbinds", before="nebula.keybinds")
    return ""


def add(which: str) -> str:
    path = SETS[which]
    if not hypr.MAIN.exists():
        return f"There is no {hypr.MAIN} to add shortcuts to."
    if which == "basics":
        rows = plan()
        if not any(r["add"] for r in rows):
            return "You already have all of these."
        hypr.write_atomic(path, basics_lua(rows))
    elif not path.exists():
        hypr.write_atomic(path, SHIPPED.read_text())
    hypr.ensure_require(f"nebula.{path.stem}", before="nebula.binds")
    return first(True) if which == "nebula" else ""


def remove(which: str) -> str:
    path = SETS[which]
    if which == "nebula":
        first(False)
    hypr.drop_require(f"nebula.{path.stem}")
    if path.exists():
        if which == "nebula" and path.read_text() != SHIPPED.read_text():
            path.replace(path.with_name(path.name + ".bak"))
        else:
            path.unlink()
    return ""


def nebula_overlap() -> dict:
    ours = nebula_keys()
    own = user_binds(paused=True)
    have = {m.group(1) for _, d, _ in own for m in [re.search(r"quickshell:(\w+)", d)] if m}
    shared = [k for k, a in ours.items() if any(b[0] == family(k) and not (a and f"quickshell:{a}" in b[1]) for b in own)]
    return {"have": len(have & set(ours.values())), "clash": len(shared), "shared": shared, "first": is_first()}


def state() -> dict:
    rows = [{**r, "add": len(r["add"])} for r in plan()]
    return {"basics": {"on": is_on("basics"), "count": sum(r["add"] for r in rows), "rows": rows},
            "nebula": {"on": is_on("nebula"), **nebula_overlap()}}


def main(argv=None) -> None:
    a = list(sys.argv[1:] if argv is None else argv)
    quiet = "--no-reload" in a
    a = [x for x in a if x != "--no-reload"]
    if not a or a == ["list"]:
        s = state()
        for name in SETS:
            print(f"{name:8} {'on' if s[name]['on'] else 'off'}")
        both = s["nebula"]["shared"] if s["nebula"]["on"] else []
        if both:
            print("\n" + ("Yours are paused on: " if s["nebula"]["first"] else "These do two things, yours and Nebula's: ") + ", ".join(both))
            print("Bring yours back:    nebula keys first off" if s["nebula"]["first"] else "Let Nebula have them: nebula keys first on")
        print()
        words = {"add": "", "yours": "you have this already", "taken": "you use this key for something else"}
        for r in s["basics"]["rows"]:
            key = re.sub(r"(?i)\b(left|right|up|down)$", "arrows", r["key"]).replace(DIGIT, "1-0")
            print(f"  {key:22} {r['does']:30} {words[r['state']]}".rstrip())
        return
    if a == ["list", "--json"]:
        print(json.dumps(state()))
        return
    if a == ["shared"]:
        s = nebula_overlap()
        print(", ".join(s["shared"]) if is_on("nebula") and not s["first"] else "")
        return
    if len(a) == 2 and ((a[0] in ("add", "remove") and a[1] in SETS) or (a[0] == "first" and a[1] in ("on", "off"))):
        problem = first(a[1] == "on") if a[0] == "first" else add(a[1]) if a[0] == "add" else remove(a[1])
        if problem:
            print(f"nebula: {problem}", file=sys.stderr)
            sys.exit(1)
        if not quiet:
            reload_hyprland()
        print(json.dumps(state()))
        return
    print("usage: nebula keys [list [--json] | add basics|nebula | remove basics|nebula | first on|off] [--no-reload]", file=sys.stderr)
    sys.exit(2)


if __name__ == "__main__":
    main()
