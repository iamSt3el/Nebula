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
PAUSE = hypr.HYPR / "nebula/unbinds.lua"
EXAMPLE = Path("/usr/share/hypr/hyprland.lua")
MODES = {"nebula": "Nebula's only", "both": "Yours and Nebula's", "mine": "Only yours"}
NOTE = "-- Written by Nebula. `nebula keys use mine` takes it out again.\n"
ONLY = "-- Written by Nebula. Only Nebula's shortcuts work: the ones your config sets above this line are paused.\n"
PAUSE_NOTE = ONLY + "-- `nebula keys use mine` brings them back. Your own extra shortcuts can go at the end of hyprland.lua.\n"
GUARD = """local basics = package.searchpath("nebula.basics", package.path)
if not basics or not loadfile(basics) then
    return
end

"""
LEFT = "-- Written by Nebula. Left out, because your config uses these keys: "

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


def config_texts(main: Path) -> list:
    todo, seen, texts = [main], {*SETS.values(), PAUSE}, []
    while todo:
        path = todo.pop(0)
        if path in seen:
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
    return texts


def names_in(texts: list) -> dict:
    return {n: v for text in texts for n, _, v in re.findall(r"(\w+)\s*=\s*([\"'])(.*?)\2", text)}


def resolved(expr: str, names: dict) -> str:
    return re.sub(r"(?<![\w.\"'])(\w+)(?![\w\"'(.=]|\s*=)", lambda w: json.dumps(names[w.group(1)]) if w.group(1) in names else w.group(1), expr)


def switch_lines(texts: list):
    names, lines = names_in(texts), []
    for text in texts:
        for m in re.finditer(r"\bhl\.bind\s*\(", text):
            args = call_args(text, m.end())
            if len(args) < 2 or not key_text(args[0], names).lower().startswith("switch:"):
                continue
            line = ", ".join([json.dumps(key_text(args[0], names)), *(resolved(a, names) for a in args[1:])])
            bare = re.sub(r"\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*'", "", line)
            if set(re.findall(r"(?<![\w.])[A-Za-z_]\w*(?!\w|\s*=)", bare)) - {"hl", "true", "false", "nil"}:
                return None
            lines.append(f"hl.bind({line})\n")
    return lines


def binds_in(texts: list) -> list:
    names, binds = names_in(texts), []
    for text in texts:
        for m in re.finditer(r"\bhl\.(bind|unbind)\s*\(", text):
            args = call_args(text, m.end())
            if not args or not args[0]:
                continue
            key = family(key_text(args[0], names))
            if m.group(1) == "unbind":
                binds = [b for b in binds if b[0] != key]
            elif len(args) > 1:
                binds.append((key, resolved(args[1], names), key_text(args[0], names)))
    return binds


def user_binds() -> list:
    return binds_in(config_texts(hypr.MAIN))


def is_stock(own: list) -> bool:
    example = {b[:2] for b in binds_in(config_texts(EXAMPLE))}
    return all(b[:2] in example for b in own)


def plan(own: list) -> list:
    taken = {b[0] for b in own}
    rows = []
    for id_, does, same, binds in BASICS:
        free = [b for b in binds if family(b[0]) not in taken]
        mine = next((shown for _, d, shown in own if re.search(same, d)), "")
        rows.append({"id": id_, "does": does, "add": free, "all": binds, "first": binds[0][0],
                     "key": binds[0][0] if free else mine or binds[0][0],
                     "state": "add" if free else "yours" if mine else "taken"})
    return rows


def basics_lua(binds: list) -> str:
    out, loop = [], []
    for key, does, opts in binds:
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


def read(path: Path) -> str:
    try:
        return path.read_text()
    except OSError:
        return ""


def is_on(path: Path) -> bool:
    return path.exists() and hypr.is_required(f"nebula.{path.stem}")


def current() -> str:
    if is_on(PAUSE) and read(PAUSE).startswith(ONLY):
        return "nebula"
    return "both" if any(is_on(p) for p in SETS.values()) else "mine"


def reload_hyprland() -> None:
    if os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") and shutil.which("hyprctl"):
        subprocess.run(["hyprctl", "reload"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5)


def nebula_keys(text: str) -> dict:
    text = strip_comments(text)
    names, out = names_in([text]), {}
    for m in re.finditer(r"\bhl\.bind\s*\(", text):
        args = call_args(text, m.end())
        if len(args) > 1:
            action = re.search(r"quickshell:(\w+)", args[1])
            out[key_text(args[0], names)] = action.group(1) if action else ""
    return out


def without_taken(text: str, own: list) -> str:
    taken, names, kept, left = {b[0] for b in own}, names_in([text]), [], []
    for line in text.splitlines(keepends=True):
        m = re.match(r"\s*hl\.bind\s*\(", line)
        args = call_args(line, m.end()) if m else []
        key = key_text(args[0], names) if args else ""
        if key and family(key) in taken:
            left.append(key)
        else:
            kept.append(line)
    return LEFT + ", ".join(left) + "\n" + "".join(kept) if left else text


def left_out() -> list:
    head = read(SETS["nebula"]).split("\n", 1)[0]
    return head[len(LEFT):].split(", ") if head.startswith(LEFT) else []


def doubles(own: list) -> list:
    if not is_on(SETS["nebula"]) or is_on(PAUSE):
        return []
    return [k for k in nebula_keys(read(SETS["nebula"])) if any(b[0] == family(k) for b in own)]


def pause_lua(own: list) -> str:
    lids = switch_lines(config_texts(hypr.MAIN))
    if lids is not None:
        return PAUSE_NOTE + "\n" + GUARD + 'hl.unbind("all")\n' + "".join(lids)
    keys = [k.replace(DIGIT, str(i)) for _, _, k in own if not k.lower().startswith("switch:") for i in (range(10) if DIGIT in k else [0])]
    return PAUSE_NOTE + "\n" + GUARD + "".join(f"hl.unbind({json.dumps(k)})\n" for k in dict.fromkeys(keys))


def base_keybinds() -> str:
    text = read(SETS["nebula"])
    return text if text and not text.startswith(LEFT) else SHIPPED.read_text()


def retire(path: Path) -> None:
    text = read(path)
    if path == SETS["nebula"] and text and not text.startswith(LEFT) and text != SHIPPED.read_text():
        path.replace(path.with_name(path.name + ".bak"))
    else:
        path.unlink(missing_ok=True)


def files_for(mode: str, own: list) -> dict:
    if mode == "mine":
        return {}
    rows = plan(own)
    if mode == "nebula":
        return {PAUSE: pause_lua(own), SETS["basics"]: basics_lua([b for r in rows for b in r["all"]]), SETS["nebula"]: base_keybinds()}
    free = [b for r in rows for b in r["add"]]
    return {**({SETS["basics"]: basics_lua(free)} if free else {}), SETS["nebula"]: without_taken(base_keybinds(), own)}


def use(mode: str) -> str:
    if not hypr.MAIN.exists():
        return f"There is no {hypr.MAIN} to add shortcuts to."
    files = files_for(mode, user_binds())
    settled = mode == current() and all(is_on(p) for p in files)
    for path, text in files.items():
        if path == SETS["nebula"] and text.startswith(LEFT):
            retire(path)
        if read(path) != text:
            hypr.write_atomic(path, text)
    ours = [PAUSE, *SETS.values()]
    gone = [p for p in ours if p not in files]
    if settled:
        hypr.place_requires([module(p) for p in gone], [])
    else:
        tail = ["nebula.binds"] if files and hypr.is_required("nebula.binds") else []
        hypr.place_requires([module(p) for p in ours] + tail, [module(p) for p in files] + tail)
    for path in gone:
        retire(path)
    return ""


def module(path: Path) -> str:
    return f"nebula.{path.stem}"


def refresh() -> str:
    mode = current()
    if mode == "nebula" or left_out():
        use(mode)
        return ""
    both = doubles(user_binds())
    return ", ".join(both)


def state() -> dict:
    own = user_binds()
    shipped = set(nebula_keys(SHIPPED.read_text()).values())
    have = {m.group(1) for _, d, _ in own for m in [re.search(r"quickshell:(\w+)", d)] if m}
    return {"mode": current(), "stock": is_stock(own), "own": len(own), "have": len(have & shipped),
            "left": left_out(), "doubles": doubles(own),
            "rows": [{k: r[k] for k in ("id", "does", "first", "key", "state")} for r in plan(own)]}


def show() -> None:
    s = state()
    print(f"Shortcuts: {MODES[s['mode']]}")
    if s["mode"] == "nebula":
        print("The ones in your Hyprland config are paused.")
    elif s["doubles"]:
        print("These keys do two things, yours and Nebula's: " + ", ".join(s["doubles"]))
    elif s["left"]:
        print("Nebula leaves these keys to you: " + ", ".join(s["left"]))
    words = {"add": "", "yours": "you have this already", "taken": "you use this key for something else"}
    print("\nNebula's basic shortcuts:")
    for r in s["rows"]:
        key = r["first"] if s["mode"] == "nebula" else r["key"]
        key = re.sub(r"(?i)\b(left|right|up|down)$", "arrows", key).replace(DIGIT, "1-0")
        print(f"  {key:22} {r['does']:30} {'' if s['mode'] == 'nebula' else words[r['state']]}".rstrip())
    print("\nChange it:\n  nebula keys use nebula    only Nebula's, yours are paused\n"
          "  nebula keys use both      yours stay, Nebula's go on keys you don't use\n  nebula keys use mine      only yours")


def main(argv=None) -> None:
    a = list(sys.argv[1:] if argv is None else argv)
    quiet = "--no-reload" in a
    a = [x for x in a if x != "--no-reload"]
    if not a or a == ["list"]:
        show()
    elif a == ["list", "--json"]:
        print(json.dumps(state()))
    elif a == ["refresh"]:
        with hypr.locked():
            print(refresh())
    elif len(a) == 2 and a[0] == "use" and a[1] in MODES:
        with hypr.locked():
            problem = use(a[1])
        if problem:
            print(f"nebula: {problem}", file=sys.stderr)
            sys.exit(1)
        if not quiet:
            reload_hyprland()
        print(json.dumps(state()))
    else:
        print("usage: nebula keys [list [--json] | use nebula|both|mine] [--no-reload]", file=sys.stderr)
        sys.exit(2)


if __name__ == "__main__":
    main()
