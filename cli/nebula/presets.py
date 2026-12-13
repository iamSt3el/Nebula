import json
from pathlib import Path

DATA = Path(__file__).with_name("presets.json")
ANSI_NAMES = ("black", "red", "green", "yellow", "blue", "magenta", "cyan", "white")


def themes() -> list:
    try:
        return json.loads(DATA.read_text())
    except Exception:
        return []


def _rgb(h: str) -> tuple:
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def _hex(rgb) -> str:
    return "#" + "".join(f"{max(0, min(255, round(v))):02x}" for v in rgb)


def mix(a: str, b: str, t: float) -> str:
    ra, rb = _rgb(a), _rgb(b)
    return _hex([x + (y - x) * t for x, y in zip(ra, rb)])


def _lum(h: str) -> float:
    def ch(v):
        v /= 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = _rgb(h)
    return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)


def contrast(a: str, b: str) -> float:
    x, y = _lum(a), _lum(b)
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)


def find(theme_id: str):
    return next((t for t in themes() if t["id"] == theme_id), None)


def flavour_for(theme: dict, want: str, is_dark: bool) -> dict:
    fl = theme["flavours"]
    chosen = next((f for f in fl if f["id"] == want and f["dark"] == is_dark), None)
    return chosen or next((f for f in fl if f["dark"] == is_dark), None) or fl[0]


def build(theme: dict, flavour: dict, accent: str = "") -> dict:
    alias = theme.get("alias", {}).get(flavour["id"], {})
    acc = flavour["accents"]

    def pick(name):
        return acc.get(alias.get(name, name)) or next(iter(acc.values()))

    dark = flavour["dark"]
    s = flavour["surfaces"]
    text, sub, overlay = flavour["text"], flavour["subtext"], flavour["overlay"]
    base = s[2]
    primary = acc.get(accent) or pick(theme["primary"])
    secondary, tertiary, error = pick(theme["secondary"]), pick(theme["tertiary"]), pick(theme["error"])

    def on(bg):
        return base if contrast(bg, base) >= contrast(bg, text) else text

    def container(c):
        return mix(base, c, 0.30 if dark else 0.20)

    def container_text(c):
        return mix(c, text, 0.35 if dark else 0.45)

    out = {
        "surfaceContainerLowest": s[0],
        "surfaceDim": s[1],
        "surface": base,
        "surfaceContainerLow": mix(base, s[3], 0.35 if dark else 0.5),
        "surfaceContainer": mix(base, s[3], 0.7) if dark else s[3],
        "surfaceContainerHigh": s[3] if dark else s[4],
        "surfaceContainerHighest": s[4] if dark else s[5],
        "surfaceBright": s[5],
        "surfaceVariant": s[4],
        "surfaceText": text,
        "surfaceVariantText": sub,
        "outline": overlay,
        "outlineVariant": s[4] if dark else s[5],
        "inverseSurface": text,
        "inverseSurfaceText": base,
        "inversePrimary": mix(primary, base, 0.45) if dark else mix(primary, "#ffffff", 0.45),
        "shadow": "#000000",
        "scrim": "#000000",
    }
    for role, c in (("primary", primary), ("secondary", secondary), ("tertiary", tertiary), ("error", error)):
        out[role] = c
        out[role + "Text"] = on(c)
        out[role + "Container"] = container(c)
        out[role + "ContainerText"] = container_text(c)
    for role, c in (("primary", primary), ("secondary", secondary), ("tertiary", tertiary)):
        cap = role[0].upper() + role[1:]
        out[role + "Fixed"] = mix(c, "#ffffff", 0.55)
        out[role + "FixedDim"] = mix(c, "#ffffff", 0.25)
        out["on" + cap + "Fixed"] = mix(c, "#000000", 0.8)
        out["on" + cap + "FixedVariant"] = mix(c, "#000000", 0.55)
    out["scheme"] = "preset"
    out["preset"] = f"{theme['id']}-{flavour['id']}"
    out["presetAnsi"] = list(flavour["ansi"])
    out["presetIsDark"] = bool(dark)
    return out


def terminal_colors(c: dict) -> dict:
    ansi = c["presetAnsi"]
    out = {"term_background": c["surface"]}
    for i, name in enumerate(ANSI_NAMES):
        out[f"term_{name}"] = ansi[i]
        out[f"term_bright_{name}"] = ansi[i + 8]
    out.update({
        "term_foreground": c["surfaceText"],
        "term_cursor": c["primary"],
        "term_cursor_text": c["primaryText"],
        "term_selection_background": c["surfaceContainerHighest"],
        "term_selection_foreground": c["surfaceText"],
        "term_url": c["primary"],
        "term_tab_inactive_background": c["surfaceContainerHigh"],
        "term_tab_inactive_foreground": c["surfaceVariantText"],
        "term_border_inactive": c["surfaceVariant"],
        "term_dim_opacity": "0.4",
        "term_text_composition": "platform",
    })
    return out


def from_settings(theme_section: dict, is_dark: bool):
    if (theme_section or {}).get("colorSource") != "preset":
        return None
    theme = find(theme_section.get("preset", "")) or (themes() or [None])[0]
    if not theme:
        return None
    want = theme_section.get("presetDark" if is_dark else "presetLight", "")
    flavour = flavour_for(theme, want, is_dark)
    accent = (theme_section.get("presetAccents") or {}).get(theme["id"], "")
    return build(theme, flavour, accent)
