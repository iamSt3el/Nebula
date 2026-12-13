#!/usr/bin/env python3
import fcntl
import glob
import hashlib
import json
import os
import re
import shutil
import signal
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

from nebula.paths import CACHE_DIR, STATE_DIR

CACHE = CACHE_DIR / "words"
JOURNAL = STATE_DIR / "words.json"
RUN = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
STRIP = os.path.join(RUN, "nebula-words-strip.png")
LT_PORT = int(os.environ.get("NEBULA_LT_PORT", "8081"))
LT_URL = f"http://127.0.0.1:{LT_PORT}/v2"
LT_STAMP = STATE_DIR / "languagetool.stamp"
LT_LOCK = os.path.join(RUN, "nebula-languagetool.lock")
LT_LOG = STATE_DIR / "languagetool.log"
LT_IDLE = 15 * 60
UA = {"User-Agent": "nebula-words/1.0"}
DICT_TTL = 30 * 86400

INTENSIFIERS = {"very", "really", "extremely", "so", "quite", "pretty", "super", "totally", "too", "incredibly", "awfully"}

INFORMAL = {
    "big": "too casual for essays", "huge": "spoken English", "kids": "say “children”", "kid": "say “child”",
    "stuff": "vague and casual", "things": "vague; name the thing", "thing": "vague; name the thing",
    "awesome": "slang", "cool": "slang", "okay": "spoken English", "ok": "spoken English", "gonna": "slang",
    "wanna": "slang", "kinda": "slang", "sorta": "slang", "lots": "spoken English", "nice": "vague and casual",
    "good": "plain; a precise word scores better", "bad": "plain; a precise word scores better",
    "get": "casual; try obtain, become, receive", "got": "casual; try obtained, became, received",
    "really": "filler word", "very": "filler word", "pretty": "casual as “fairly”", "guy": "spoken English",
    "guys": "spoken English", "totally": "spoken English", "basically": "filler word", "literally": "filler word",
    "anyway": "spoken English", "plus": "casual as “also”", "mad": "slang", "crazy": "casual",
    "tons": "spoken English", "loads": "spoken English", "bit": "casual as “slightly”", "show": "plain; try demonstrate",
    "buy": "plain; try purchase", "help": "plain; try assist", "need": "plain; try require", "start": "plain; try begin",
    "end": "plain; try conclude", "use": "plain; try employ", "think": "plain; try believe, argue",
}

LEVELS = {1: "informal", 2: "everyday", 3: "neutral", 4: "formal"}

CLICHES = {
    "in today's world": None, "in today’s world": None, "in today's society": None, "in today’s society": None,
    "in this day and age": None, "in the modern world": None, "since the dawn of time": None,
    "since time immemorial": None, "at the end of the day": None, "last but not least": "finally",
    "in a nutshell": "in short", "each and every": "every", "needless to say": None, "it goes without saying": None,
    "all in all": "overall", "first and foremost": "first", "think outside the box": None,
    "a double-edged sword": None, "plays a vital role": "is essential", "plays an important role": "matters",
    "with the advent of": None, "the fact of the matter is": None, "in conclusion, we can say that": "in conclusion,",
}

WORDY = {
    "in order to": "to", "due to the fact that": "because", "owing to the fact that": "because",
    "despite the fact that": "although", "in spite of the fact that": "although", "at this point in time": "now",
    "at the present time": "now", "in the event that": "if", "a large number of": "many", "a great number of": "many",
    "the majority of": "most", "has the ability to": "can", "have the ability to": "can", "is able to": "can",
    "are able to": "can", "for the purpose of": "for", "with regard to": "about", "with respect to": "about",
    "in regard to": "about", "prior to": "before", "subsequent to": "after", "in close proximity to": "near",
    "a lot of": "many", "lots of": "many", "on a daily basis": "daily", "in the near future": "soon",
    "it is important to note that": "", "it should be noted that": "", "the reason why is because": "because",
    "the reason is because": "because", "whether or not": "whether", "each and every one": "each",
    "until such time as": "until", "in the process of": "", "make a decision": "decide", "come to a conclusion": "conclude",
}

STRONGER = {
    "big": "substantial", "large": "vast", "small": "minimal", "good": "excellent", "bad": "severe",
    "important": "crucial", "difficult": "challenging", "hard": "arduous", "easy": "effortless", "happy": "delighted",
    "sad": "sorrowful", "tired": "exhausted", "many": "numerous", "old": "ancient", "fast": "rapid", "quick": "rapid",
    "clear": "evident", "different": "distinct", "strong": "powerful", "interesting": "fascinating",
    "serious": "grave", "common": "widespread", "high": "considerable", "low": "negligible", "useful": "invaluable",
    "simple": "straightforward", "bright": "brilliant", "angry": "furious", "scared": "terrified", "cold": "freezing",
    "hot": "scorching", "rich": "affluent", "poor": "impoverished", "smart": "brilliant", "beautiful": "stunning",
    "ugly": "hideous", "much": "considerably", "often": "frequently", "necessary": "essential", "obvious": "evident",
    "worried": "anxious", "surprised": "astonished", "great": "exceptional", "harmful": "damaging",
}

CONTRACTIONS = {
    "don't": "do not", "doesn't": "does not", "didn't": "did not", "can't": "cannot", "won't": "will not",
    "isn't": "is not", "aren't": "are not", "wasn't": "was not", "weren't": "were not", "hasn't": "has not",
    "haven't": "have not", "hadn't": "had not", "shouldn't": "should not", "wouldn't": "would not",
    "couldn't": "could not", "mustn't": "must not", "it's": "it is", "that's": "that is", "there's": "there is",
    "what's": "what is", "let's": "let us", "i'm": "I am", "you're": "you are", "we're": "we are",
    "they're": "they are", "i've": "I have", "we've": "we have", "they've": "they have", "you've": "you have",
    "i'll": "I will", "we'll": "we will", "they'll": "they will", "you'll": "you will", "it'll": "it will",
    "i'd": "I would", "we'd": "we would", "they'd": "they would", "he's": "he is", "she's": "she is",
}

INFORMAL_WORDS = {
    "kids": "children", "kid": "child", "stuff": None, "gonna": "going to", "wanna": "want to", "kinda": "rather",
    "sorta": "somewhat", "awesome": "impressive", "okay": "acceptable", "ok": "acceptable", "guys": "people",
    "tons of": "a great deal of", "loads of": "a great deal of", "a bit": "slightly", "plus,": "moreover,",
    "anyways": "in any case", "nowadays": "today", "totally": "completely", "basically": None, "literally": None,
}

PARTICIPLES_EN = {
    "written", "given", "taken", "spoken", "broken", "chosen", "driven", "eaten", "forgotten", "hidden", "shown",
    "known", "seen", "done", "beaten", "stolen", "frozen", "proven", "fallen", "drawn", "grown", "thrown", "made",
    "said", "built", "found", "held", "kept", "left", "told", "thought", "brought", "bought", "caught", "taught",
    "sold", "sent", "spent", "paid", "led", "read", "heard", "felt", "met", "understood", "put", "set", "cut",
}

ADJ_PARTICIPLES = {
    "tired", "interested", "excited", "worried", "concerned", "married", "used", "supposed", "bored", "pleased",
    "satisfied", "scared", "surprised", "related", "based", "involved", "located", "required", "allowed",
    "prepared", "aged", "advanced", "experienced", "detailed", "limited", "skilled", "talented", "determined",
    "complicated", "sophisticated", "united", "inclined", "exposed", "convinced", "amazed", "confused",
    "disappointed", "embarrassed", "frightened", "annoyed", "relaxed", "shocked", "stressed", "overwhelmed",
    "connected", "isolated", "divided", "needed", "dedicated", "committed", "focused", "motivated", "educated",
}

STOP = set("""a an the and or but so of to in on at by for with from as is are was were be been being it its this that
these those there their they them he she his her we our you your i my me not no do does did have has had can could
will would should may might must also than then more most very much many such into about over under between
which who whom whose what when where why how all any each other some only just even""".split())


def out(obj):
    sys.stdout.write(json.dumps(obj, ensure_ascii=False))
    sys.stdout.flush()


def fail(msg):
    out({"ok": False, "error": msg})


def get_json(url, timeout=6, data=None):
    req = urllib.request.Request(url, headers=UA, data=data)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read().decode("utf-8"))


def cached(key, fn):
    CACHE.mkdir(parents=True, exist_ok=True)
    path = CACHE / (hashlib.sha1(key.encode()).hexdigest()[:20] + ".json")
    try:
        if time.time() - path.stat().st_mtime < DICT_TTL:
            return json.loads(path.read_text())
    except (OSError, ValueError):
        pass
    value = fn()
    if value is not None:
        try:
            path.write_text(json.dumps(value))
        except OSError:
            pass
    return value


def run(cmd, timeout=3, data=None):
    try:
        r = subprocess.run(cmd, capture_output=True, timeout=timeout, input=data)
        return r.stdout.decode("utf-8", "replace") if r.returncode == 0 else ""
    except (OSError, subprocess.SubprocessError):
        return ""


def cmd_grab(args):
    text = run(["wl-paste", "-p", "-n"], timeout=1.5)
    if len(text) > 20000:
        text = text[:20000]
    try:
        cur = json.loads(run(["hyprctl", "cursorpos", "-j"]) or "{}")
        mons = json.loads(run(["hyprctl", "monitors", "-j"]) or "[]")
    except ValueError:
        cur, mons = {}, []
    cx, cy = cur.get("x", 0), cur.get("y", 0)
    mon = None
    for m in mons:
        scale = m.get("scale") or 1
        w, h = m["width"] / scale, m["height"] / scale
        if m.get("transform", 0) % 2 == 1:
            w, h = h, w
        if m["x"] <= cx < m["x"] + w and m["y"] <= cy < m["y"] + h:
            mon = dict(m, lw=w, lh=h)
            break
    if mon is None and mons:
        m = next((m for m in mons if m.get("focused")), mons[0])
        scale = m.get("scale") or 1
        mon = dict(m, lw=m["width"] / scale, lh=m["height"] / scale)
    strip = ""
    if mon and shutil.which("grim") and len(text.split()) <= 3:
        x0 = max(mon["x"], cx - 520)
        x1 = min(mon["x"] + mon["lw"], cx + 520)
        y0 = max(mon["y"], cy - 24)
        y1 = min(mon["y"] + mon["lh"], cy + 24)
        if x1 - x0 > 40 and y1 - y0 > 16:
            geo = f"{int(x0)},{int(y0)} {int(x1 - x0)}x{int(y1 - y0)}"
            try:
                if os.path.exists(STRIP):
                    os.remove(STRIP)
                subprocess.run(["grim", "-g", geo, STRIP], timeout=2, capture_output=True)
                if os.path.exists(STRIP):
                    strip = STRIP
            except (OSError, subprocess.SubprocessError):
                pass
    out({"ok": True, "text": text, "monitor": mon["name"] if mon else "",
         "x": (cx - mon["x"]) if mon else 0, "y": (cy - mon["y"]) if mon else 0, "strip": strip})


def clean_phrase(text):
    t = re.sub(r"\s+", " ", text.strip())
    t = t.strip(" \t\n\"'“”‘’.,;:!?()[]{}<>")
    return t


def ocr_context(strip, phrase):
    if not strip or not os.path.exists(strip) or not shutil.which("tesseract"):
        return None
    txt = run(["tesseract", strip, "-", "--psm", "6", "-l", "eng"], timeout=4)
    if not txt:
        return None
    pat = re.compile(r"(?<![\w’'])" + r"\s+".join(re.escape(p) for p in phrase.split()) + r"(?![\w’'])", re.I)
    best = None
    for line in txt.splitlines():
        line = re.sub(r"\s+", " ", line).strip()
        m = pat.search(line)
        if m and (best is None or len(line) > len(best[0])):
            best = (line, m)
    if not best:
        return None
    line, m = best
    before, after = line[:m.start()], line[m.end():]
    lw = re.findall(r"[A-Za-z’']+", before)
    rw = re.findall(r"[A-Za-z’']+", after)
    lc = lw[-1].lower() if lw else ""
    rc = rw[0].lower() if rw else ""
    if len(before) > 70:
        before = "…" + before[-70:].lstrip()
    if len(after) > 70:
        after = after[:70].rstrip() + "…"
    return {"before": before, "after": after, "match": m.group(0), "lc": lc, "rc": rc}


def dictionary(word):
    def fetch():
        try:
            data = get_json("https://api.dictionaryapi.dev/api/v2/entries/en/" + urllib.parse.quote(word.lower()))
        except urllib.error.HTTPError as e:
            return {"missing": True} if e.code == 404 else None
        except (urllib.error.URLError, OSError, ValueError):
            return None
        if not isinstance(data, list) or not data:
            return {"missing": True}
        ipa, audio = "", ""
        senses, syns = [], []
        for entry in data:
            for p in entry.get("phonetics", []):
                if not ipa and p.get("text"):
                    ipa = p["text"]
                a = p.get("audio") or ""
                if a and (not audio or "-us" in a or ("-uk" in a and "-us" not in audio)):
                    audio = a
            if not ipa and entry.get("phonetic"):
                ipa = entry["phonetic"]
            for m in entry.get("meanings", []):
                pos = m.get("partOfSpeech", "")
                for s in m.get("synonyms", []):
                    if s not in syns:
                        syns.append(s)
                for d in m.get("definitions", []):
                    for s in d.get("synonyms", []):
                        if s not in syns:
                            syns.append(s)
                    if len([x for x in senses if x["pos"] == pos]) < 2 and len(senses) < 4:
                        senses.append({"pos": pos, "def": d.get("definition", ""), "ex": d.get("example", "")})
        return {"ipa": ipa, "audio": audio, "senses": senses, "syns": syns[:12]}
    return cached("dict:" + word.lower(), fetch)


def datamuse(params):
    q = urllib.parse.urlencode(params)
    def fetch():
        try:
            return get_json("https://api.datamuse.com/words?" + q)
        except (urllib.error.URLError, OSError, ValueError):
            return None
    return cached("dm:" + q, fetch) or []


def freq_of(tags):
    for t in tags or []:
        if t.startswith("f:"):
            try:
                return float(t[2:])
            except ValueError:
                pass
    return None


def pos_of(tags):
    for t in tags or []:
        if t in ("n", "v", "adj", "adv"):
            return t
    return ""


def level_for(word, freq):
    w = word.lower()
    if w in INFORMAL or w in INFORMAL_WORDS:
        return 1
    if freq is None:
        return 3
    if freq >= 100:
        return 2
    if freq >= 20:
        return 3
    return 4


def short_def(defs, pos):
    if not defs:
        return ""
    pick = defs[0]
    for d in defs:
        if pos and d.split("\t", 1)[0] == pos:
            pick = d
            break
    text = pick.split("\t", 1)[-1].strip()
    text = text[0].upper() + text[1:] if text else text
    if len(text) > 90:
        text = text[:88].rsplit(" ", 1)[0] + "…"
    return text


def cmd_lookup(args):
    if not args:
        return fail("usage: words lookup <text> [--strip PATH]")
    strip = ""
    if "--strip" in args:
        i = args.index("--strip")
        strip = args[i + 1] if i + 1 < len(args) else ""
        args = args[:i] + args[i + 2:]
    phrase = clean_phrase(" ".join(args))
    if not phrase:
        return fail("Nothing selected")
    words = phrase.split()
    head = words[-1]
    ctx = ocr_context(strip, phrase)
    lc = ctx["lc"] if ctx else ""
    rc = ctx["rc"] if ctx else ""
    multi = len(words) > 1
    with ThreadPoolExecutor(4) as pool:
        f_dict = pool.submit(dictionary, head if multi else phrase)
        f_self = pool.submit(datamuse, {"sp": phrase.lower(), "md": "dpfr", "ipa": "1", "max": "1"})
        f_alts = pool.submit(datamuse, {"ml": phrase.lower(), "md": "dpf", "max": "150"})
        f_coll = pool.submit(datamuse, {"rel_jjb": rc, "max": "150"}) if rc else None
        d = f_dict.result()
        me = f_self.result()
        alts = f_alts.result()
        coll = f_coll.result() if f_coll else []
    if d is None and not me and not alts:
        return fail("Can’t reach the dictionary. Check your connection.")
    d = d or {}
    me0 = me[0] if me and me[0].get("word", "").lower() == phrase.lower() else {}
    pos_tag_of = {"noun": "n", "verb": "v", "adjective": "adj", "adverb": "adv"}
    my_pos_tag = pos_of(me0.get("tags")) or pos_tag_of.get((d.get("senses") or [{}])[0].get("pos", ""), "")
    senses = list(d.get("senses") or [])
    senses.sort(key=lambda x: 0 if pos_tag_of.get(x["pos"]) == my_pos_tag else 1)
    if not senses and me0.get("defs"):
        pos_name = {"n": "noun", "v": "verb", "adj": "adjective", "adv": "adverb"}
        for x in me0["defs"][:3]:
            p, _, t = x.partition("\t")
            senses.append({"pos": pos_name.get(p, p), "def": t[0].upper() + t[1:] if t else t, "ex": ""})
    ipa = d.get("ipa", "")
    if not ipa:
        for t in me0.get("tags", []):
            if t.startswith("ipa_pron:"):
                ipa = "/" + t[9:] + "/"
    my_freq = freq_of(me0.get("tags"))
    intens = multi and words[0].lower() in INTENSIFIERS
    lvl = 1 if intens else level_for(head if multi else phrase, my_freq)
    register = {"level": lvl, "label": LEVELS[lvl],
                "note": (INFORMAL.get(phrase.lower()) or INFORMAL.get(head.lower(), "")) if lvl == 1 else ""}
    if intens:
        register["note"] = "use one strong word"

    coll_rank = {}
    if my_pos_tag == "adj":
        for i, x in enumerate(coll):
            coll_rank.setdefault(x.get("word", "").lower(), i)
    seen = {phrase.lower(), head.lower()}
    names = {a.get("word", "").lower() for a in alts} | seen
    spell_keys = {re.sub(r"is(e|ed|es|ing|ation)$", r"iz\1", x).replace("our", "or") for x in seen}
    ranked = []
    for i, a in enumerate(alts):
        w = a.get("word", "")
        wl = w.lower()
        if wl in seen or len(wl) < 3 or not re.fullmatch(r"[a-z][a-z'-]*" if not multi else r"[a-z][a-z' -]*", wl):
            continue
        tags = a.get("tags")
        p = pos_of(tags)
        if my_pos_tag and p and p != my_pos_tag:
            continue
        f = freq_of(tags)
        if f is not None and f < 0.5:
            continue
        if any(x.lower().split("\t", 1)[-1].startswith(("alternative spelling", "alternative form", "misspelling")) for x in a.get("defs", [])[:1]):
            continue
        key = re.sub(r"is(e|ed|es|ing|ation)$", r"iz\1", wl).replace("our", "or")
        if key in spell_keys:
            continue
        spell_keys.add(key)
        if re.search(r"(est|er)$", wl) and not re.search(r"(est|er)$", head.lower()):
            stem = re.sub(r"(i)?(est|er)$", lambda m: "y" if m.group(1) else "", wl)
            if stem in names or stem + "e" in names or (len(stem) > 2 and stem[-1] == stem[-2] and stem[:-1] in names):
                continue
        seen.add(wl)
        ranked.append({"w": w, "def": short_def(a.get("defs"), p or my_pos_tag), "level": level_for(w, f),
                       "fit": wl in coll_rank, "i": i})
    for s in d.get("syns", []):
        sl = s.lower()
        if sl not in seen and re.fullmatch(r"[a-z][a-z'-]*", sl):
            seen.add(sl)
            ranked.append({"w": s, "def": "", "level": 3, "fit": sl in coll_rank, "i": 1000 + len(ranked)})
    prefer_formal = lvl <= 2
    ranked.sort(key=lambda r: (0 if r["fit"] else 1, coll_rank.get(r["w"].lower(), 0),
                               (0 if r["level"] >= 3 else 1) if prefer_formal else 0, r["i"]))
    stronger = STRONGER.get(head.lower()) if intens else None
    if stronger and not any(r["w"].lower() == stronger for r in ranked[:4]):
        ranked = [r for r in ranked if r["w"].lower() != stronger]
        ranked.insert(0, {"w": stronger, "def": "", "level": 4, "fit": True, "i": -1})
    ranked = ranked[:6]
    for r in ranked:
        r.pop("i", None)
    missing_defs = [r["w"] for r in ranked if not r["def"]]
    if missing_defs:
        with ThreadPoolExecutor(4) as pool:
            got = list(pool.map(lambda w: datamuse({"sp": w.lower(), "md": "d", "max": "1"}), missing_defs))
        for w, res in zip(missing_defs, got):
            if res and res[0].get("defs"):
                for r in ranked:
                    if r["w"] == w:
                        r["def"] = short_def(res[0]["defs"], my_pos_tag)
    similar = [r["w"] for r in ranked[:4]]
    if ctx and lc in INTENSIFIERS and len(words) == 1:
        ctx["intensifier"] = lc
    out({"ok": True, "word": phrase, "ipa": ipa, "audio": d.get("audio", ""), "senses": senses[:3],
         "register": register, "alts": ranked, "similar": similar, "context": ctx,
         "found": bool(senses)})


TTS_HOME = os.path.expanduser("~/.local/share/nebula/tts")
TTS_PY = os.path.join(TTS_HOME, ".venv", "bin", "python")
TTS_SOCK = os.path.join(RUN, "nebula-tts.sock")
TTS_PREFS = STATE_DIR / "tts.json"
VOICES = [("af_heart", "US"), ("bf_emma", "UK"), ("am_michael", "US male"), ("bm_george", "UK male")]


def tts_ready():
    return os.path.exists(TTS_PY) and os.path.exists(os.path.join(TTS_HOME, "kokoro-v1.0.onnx"))


def current_voice():
    try:
        v = json.loads(TTS_PREFS.read_text()).get("voice", "")
    except (OSError, ValueError):
        v = ""
    return v if v in dict(VOICES) else VOICES[0][0]


def tts_path(text, voice):
    key = hashlib.sha1((voice + "|" + text.strip()).encode()).hexdigest()[:20]
    return str(CACHE / "tts" / f"{key}.wav")


def tts_send(job, timeout):
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.settimeout(timeout)
    try:
        s.connect(TTS_SOCK)
        s.sendall((json.dumps(job) + "\n").encode())
        data = b""
        while not data.endswith(b"\n"):
            chunk = s.recv(4096)
            if not chunk:
                break
            data += chunk
        return json.loads(data.decode() or "{}")
    finally:
        s.close()


def tts_start():
    server = os.path.join(os.path.dirname(os.path.abspath(__file__)), "tts_server.py")
    subprocess.Popen([TTS_PY, server], start_new_session=True, stdin=subprocess.DEVNULL,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def tts_make(text, voice, now):
    path = tts_path(text, voice)
    if os.path.exists(path):
        return path
    job = {"text": text, "voice": voice, "out": path, "now": now}
    end = time.time() + 20
    started = False
    while time.time() < end:
        try:
            r = tts_send(job, 60)
            return path if r.get("ok") and os.path.exists(path) else None
        except (OSError, ValueError):
            if not started:
                tts_start()
                started = True
            time.sleep(0.15)
    return None


def play(path):
    for cmd in (["pw-play", path], ["paplay", path], ["mpv", "--no-video", "--really-quiet", "--no-terminal", path]):
        if shutil.which(cmd[0]):
            subprocess.run(cmd, timeout=60, capture_output=True)
            return True
    return False


def dictionary_audio(url):
    if not url.startswith("https://") or not shutil.which("mpv"):
        return None
    adir = CACHE / "audio"
    adir.mkdir(parents=True, exist_ok=True)
    path = adir / (hashlib.sha1(url.encode()).hexdigest()[:16] + os.path.splitext(url)[1][:5])
    if not path.exists():
        try:
            req = urllib.request.Request(url, headers=UA)
            with urllib.request.urlopen(req, timeout=6) as r:
                path.write_bytes(r.read())
        except (urllib.error.URLError, OSError):
            return None
    return str(path)


def cmd_speak(args):
    prefetch = "--prefetch" in args
    args = [a for a in args if a != "--prefetch"]
    url = ""
    if "--audio" in args:
        i = args.index("--audio")
        url = args[i + 1] if i + 1 < len(args) else ""
        args = args[:i] + args[i + 2:]
    text = re.sub(r"\s+", " ", " ".join(args)).strip()[:600]
    if not text:
        return fail("usage: words speak <text> [--prefetch] [--audio URL]")
    voice = current_voice()
    label = dict(VOICES)[voice]
    if tts_ready():
        path = tts_make(text, voice, not prefetch)
        if path:
            if not prefetch:
                play(path)
            return out({"ok": True, "path": path, "voice": label, "via": "kokoro"})
    if prefetch:
        return out({"ok": False, "error": "voice not installed"})
    path = dictionary_audio(url) if url else None
    if path:
        subprocess.run(["mpv", "--no-video", "--really-quiet", "--no-terminal", path], timeout=15)
        return out({"ok": True, "via": "recording"})
    for tool in ("espeak-ng", "espeak"):
        if shutil.which(tool):
            subprocess.run([tool, "-v", "en-us", "-s", "150", text], timeout=30, capture_output=True)
            return out({"ok": True, "via": tool})
    fail("No voice available")


def cmd_voice(args):
    names = [v for v, _ in VOICES]
    cur = current_voice()
    if args and args[0] == "next":
        cur = names[(names.index(cur) + 1) % len(names)]
    elif args and args[0] in names:
        cur = args[0]
    if args:
        STATE_DIR.mkdir(parents=True, exist_ok=True)
        TTS_PREFS.write_text(json.dumps({"voice": cur}))
    out({"ok": True, "voice": cur, "label": dict(VOICES)[cur], "installed": tts_ready()})


def load_journal():
    try:
        data = json.loads(JOURNAL.read_text())
        return data if isinstance(data, list) else []
    except (OSError, ValueError):
        return []


ESSAY_WORDS = """
advocate ambiguous articulate assert bolster candid coherent compelling comprehensive concede concise
consensus constrain contemplate contend contentious conventional corroborate credible crucial culminate
debilitating deem detrimental deter discern disparity diverse dominant elaborate eloquent emphasise
empirical encompass endeavour enhance entail erode evident exacerbate explicit facilitate feasible
fluctuate foster fundamental hinder hypothesis illustrate imperative implicit incentive inevitable
infer inherent innovative integral integrity intricate intrinsic justify lucid mitigate nuanced
objective obsolete paradigm paramount persuasive pervasive pivotal plausible pragmatic precedent
predominant prevalent profound proliferate prominent prudent rationale reconcile refute reinforce
relevant reluctant resilient rigorous scrutinise significant simultaneous skeptical sophisticated
substantial subtle succinct superficial sustainable tangible tentative thorough transform transparent
trivial ubiquitous undermine unprecedented validate versatile viable vital volatile widespread
accentuate acknowledge adverse allocate alleviate anomaly apprehensive arbitrary assimilate attribute
benevolent catalyst circumvent cognisant collaborate commendable compatible complacent comprise
conducive conscientious consolidate conspicuous contemporary convey cultivate cumulative daunting
deliberate depict diminish discrepancy disseminate distort elicit eminent emulate enumerate
equitable exemplify extrapolate formidable futile generate hierarchy holistic impartial impede
indispensable insight instigate invoke juxtapose lament meticulous negligible notion overt
perceive perpetuate pertinent phenomenon pinnacle ponder premise prerequisite proponent quintessential
ramification reiterate remedy repercussion retain robust salient scrupulous sentiment solicit
stringent substantiate synthesise tenacious ubiquity unanimous underscore vindicate warrant
""".split()

REVIEW_DAYS = [1, 3, 7, 16, 35, 80]


def write_journal(items):
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    tmp = JOURNAL.with_suffix(".tmp")
    tmp.write_text(json.dumps(items, ensure_ascii=False, indent=1))
    os.replace(tmp, JOURNAL)


def find_entry(items, word):
    w = word.strip().lower()
    for it in items:
        if it.get("w", "").lower() == w:
            return it
    return None


def cmd_save(args):
    if not args:
        return fail("usage: words save <word> [context] [definition] [pos] [ipa]")
    word = clean_phrase(args[0])
    ctx = args[1] if len(args) > 1 else ""
    defi = args[2] if len(args) > 2 else ""
    pos = args[3] if len(args) > 3 else ""
    ipa = args[4] if len(args) > 4 else ""
    items = load_journal()
    now = int(time.time())
    it = find_entry(items, word)
    if it:
        it["seen"] = it.get("seen", 1) + 1
        it["last"] = now
        for k, v in (("ctx", ctx), ("def", defi), ("pos", pos), ("ipa", ipa)):
            if v and not it.get(k):
                it[k] = v
    else:
        items.append({"w": word, "ctx": ctx, "def": defi, "pos": pos, "ipa": ipa, "added": now, "last": now,
                      "seen": 1, "stage": 1, "streak": 0, "due": now + 86400})
    write_journal(items)
    out({"ok": True, "count": len(items)})


def cmd_journal(args):
    if not args:
        return fail("usage: words journal delete W | review W knew|again | practice W SENTENCE")
    sub, rest = args[0], args[1:]
    items = load_journal()
    now = int(time.time())
    if sub == "delete" and rest:
        it = find_entry(items, rest[0])
        if it:
            items.remove(it)
            write_journal(items)
        return out({"ok": True, "count": len(items)})
    if sub == "review" and len(rest) >= 2:
        it = find_entry(items, rest[0])
        if not it:
            return fail("Not in your journal")
        if rest[1] == "knew":
            streak = it.get("streak", 0)
            it["due"] = now + REVIEW_DAYS[min(streak, len(REVIEW_DAYS) - 1)] * 86400
            it["streak"] = streak + 1
            it["stage"] = max(it.get("stage", 1), 2)
        else:
            it["streak"] = 0
            it["due"] = now + 600
        it["reviewed"] = now
        write_journal(items)
        return out({"ok": True, "entry": it})
    if sub == "practice" and len(rest) >= 2:
        it = find_entry(items, rest[0])
        word, sentence = rest[0].strip(), " ".join(rest[1:]).strip()
        if not sentence:
            return fail("Write a sentence first")
        stem = re.escape(word.lower().rstrip("e")[: max(3, len(word) - 2)])
        used = re.search(r"(?<![a-z])" + stem + r"[a-z]*", sentence.lower()) is not None
        status = lt_ensure(wait=20)
        problems = []
        if status == "local":
            touch_stamp()
            try:
                problems = [i for i in lt_check(sentence, lt_lang()) if i["kind"] == "error"]
            except (urllib.error.URLError, OSError, ValueError):
                status = "failed"
        style = [i for i in style_issues(sentence) if i["kind"] == "style"]
        words_n = len(re.findall(r"[A-Za-z’']+", sentence))
        ok = used and not problems and words_n >= 5
        if not used:
            verdict = f"Use “{word}” itself in the sentence."
        elif words_n < 5:
            verdict = "Write a full sentence, at least five words."
        elif problems:
            verdict = problems[0]["message"]
        elif style:
            verdict = "Correct. To sound more formal: " + style[0]["title"].split(":", 1)[-1].strip()
        else:
            verdict = "Correct use. Nicely done."
        if it and ok:
            it["stage"] = 3
            it["practice"] = sentence
            it["practiced"] = now
            write_journal(items)
        fixes = [{"text": sentence[i["offset"]:i["offset"] + i["length"]], "replacement": i.get("replacement"),
                  "message": i["message"]} for i in problems[:3]]
        return out({"ok": True, "correct": ok, "used": used, "verdict": verdict, "fixes": fixes, "grammar": status})
    fail("unknown journal command")


def cmd_wotd(args):
    today = time.strftime("%Y-%m-%d")
    cache = STATE_DIR / "wotd.json"
    try:
        c = json.loads(cache.read_text())
        if c.get("date") == today and c.get("word") and "--fresh" not in args:
            c["saved"] = find_entry(load_journal(), c["word"]) is not None
            return out(dict(c, ok=True))
    except (OSError, ValueError):
        pass
    known = {it.get("w", "").lower() for it in load_journal()}
    pool = [w for w in ESSAY_WORDS if w not in known] or ESSAY_WORDS
    seed = int(hashlib.sha1(today.encode()).hexdigest(), 16)
    word = pool[seed % len(pool)]
    d = dictionary(word) or {}
    senses = d.get("senses") or []
    pos_rank = {"adjective": 0, "verb": 1, "noun": 2, "adverb": 3}
    sense = None
    for x in sorted(senses, key=lambda x: (0 if x.get("ex") else 1, pos_rank.get(x.get("pos"), 9))):
        sense = x
        break
    if not sense:
        me = datamuse({"sp": word, "md": "dpr", "ipa": "1", "max": "1"})
        if me and me[0].get("defs"):
            p, _, t = me[0]["defs"][0].partition("\t")
            sense = {"pos": {"n": "noun", "v": "verb", "adj": "adjective", "adv": "adverb"}.get(p, p),
                     "def": t[:1].upper() + t[1:], "ex": ""}
    if not sense:
        return fail("Can’t reach the dictionary. Check your connection.")
    res = {"date": today, "word": word, "ipa": d.get("ipa", ""), "pos": sense.get("pos", ""),
           "def": sense.get("def", ""), "ex": sense.get("ex", "")}
    if res["def"] or res["ex"]:
        STATE_DIR.mkdir(parents=True, exist_ok=True)
        cache.write_text(json.dumps(res, ensure_ascii=False))
    res["saved"] = word in known
    out(dict(res, ok=True))


def lt_command():
    if shutil.which("languagetool") and os.path.isdir("/usr/share/java/languagetool"):
        java = shutil.which("java")
        env = dict(os.environ)
        if java and not env.get("JAVA_HOME"):
            env["JAVA_HOME"] = os.path.dirname(os.path.dirname(os.path.realpath(java)))
        return ["languagetool", "--http", "--port", str(LT_PORT), "--allow-origin", "*"], env
    jars = sorted(glob.glob(os.path.expanduser("~/.local/share/nebula/languagetool/*/languagetool-server.jar")))
    if jars and shutil.which("java"):
        return ["java", "-cp", jars[-1], "org.languagetool.server.HTTPServer", "--port", str(LT_PORT),
                "--allow-origin", "*"], dict(os.environ)
    return None, None


def lt_up():
    try:
        get_json(LT_URL + "/languages", timeout=1.5)
        return True
    except (urllib.error.URLError, OSError, ValueError):
        return False


def touch_stamp():
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    LT_STAMP.touch()


def cmd_lt_serve(args):
    lock = open(LT_LOCK, "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return 0
    cmd, env = lt_command()
    if not cmd:
        return 1
    env["JAVA_TOOL_OPTIONS"] = "-Xmx640m -XX:+UseSerialGC"
    touch_stamp()
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    log = open(LT_LOG, "w")
    proc = subprocess.Popen(cmd, env=env, stdout=log, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL)
    def stop(*_):
        proc.terminate()
        try:
            proc.wait(10)
        except subprocess.TimeoutExpired:
            proc.kill()
        sys.exit(0)
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    while proc.poll() is None:
        time.sleep(20)
        try:
            idle = time.time() - LT_STAMP.stat().st_mtime
        except OSError:
            idle = LT_IDLE + 1
        if idle > LT_IDLE:
            stop()
    return 0


def lt_ensure(wait=30):
    if lt_up():
        return "local"
    cmd, _ = lt_command()
    if not cmd:
        return "missing"
    touch_stamp()
    py = sys.executable or "python3"
    pkg_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    env = dict(os.environ, PYTHONPATH=pkg_root + (":" + os.environ["PYTHONPATH"] if os.environ.get("PYTHONPATH") else ""))
    subprocess.Popen([py, "-m", "nebula", "words", "lt-serve"], env=env, start_new_session=True,
                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    end = time.time() + wait
    while time.time() < end:
        time.sleep(0.5)
        if lt_up():
            return "local"
    return "failed"


def lt_lang():
    if os.environ.get("NEBULA_LT_LANG"):
        return os.environ["NEBULA_LT_LANG"]
    loc = (os.environ.get("LC_ALL") or os.environ.get("LC_MESSAGES") or os.environ.get("LANG") or "").lower()
    for k, v in (("en_gb", "en-GB"), ("en_in", "en-GB"), ("en_au", "en-AU"), ("en_nz", "en-NZ"),
                 ("en_za", "en-ZA"), ("en_ca", "en-CA"), ("en_ie", "en-GB")):
        if loc.startswith(k):
            return v
    return "en-US"


def lt_check(text, lang):
    data = urllib.parse.urlencode({"text": text, "language": lang, "level": "picky"}).encode()
    res = get_json(LT_URL + "/check", timeout=30, data=data)
    issues = []
    for m in res.get("matches", []):
        rule = m.get("rule", {})
        cat = rule.get("category", {}).get("id", "")
        itype = rule.get("issueType", "")
        if cat in ("TYPOS", "GRAMMAR", "PUNCTUATION", "CASING", "CONFUSED_WORDS", "TYPOGRAPHY") or itype in ("misspelling", "grammar"):
            kind = "error"
        elif cat in ("STYLE", "REDUNDANCY", "PLAIN_ENGLISH", "COLLOQUIALISMS", "REPETITIONS_STYLE", "MISC"):
            kind = "style"
        else:
            kind = "tip"
        if cat == "TYPOGRAPHY" and itype not in ("misspelling", "grammar", "typographical"):
            kind = "tip"
        reps = [r.get("value", "") for r in m.get("replacements", [])[:3]]
        issues.append({"offset": m["offset"], "length": m["length"], "kind": kind,
                       "title": m.get("shortMessage") or (m.get("message", "") if len(m.get("message", "")) <= 48 else "") or rule.get("category", {}).get("name") or "Check this",
                       "message": m.get("message", ""), "replacement": reps[0] if reps else None,
                       "options": reps, "source": "lt", "rule": rule.get("id", "")})
    return issues


def match_case(src, rep):
    if rep is None:
        return None
    if src[:1].isupper() and rep[:1].islower():
        return rep[:1].upper() + rep[1:]
    return rep


def phrase_rules(text, table, kind, label, message, why):
    found = []
    for k, rep in table.items():
        for m in re.finditer(r"(?<![\w’'])" + re.escape(k) + r"(?![\w’'])", text, re.I):
            src = m.group(0)
            start, end = m.start(), m.end()
            if rep is None:
                title, r = f"{label}: “{src}”", None
            elif rep == "":
                while end < len(text) and text[end] in " ,":
                    end += 1
                title, r = f"{label}: cut “{src}”", ""
                at_start = start == 0 or text[start - 1] == "\n" or text[max(0, start - 2):start] in (". ", "! ", "? ")
                if at_start and end < len(text) and text[end].islower():
                    r = text[end].upper()
                    end += 1
            else:
                r = match_case(src, rep)
                title = f"{label}: “{src}” → “{rep}”"
            found.append({"offset": start, "length": end - start, "kind": kind, "title": title,
                          "message": message, "replacement": r, "why": why, "source": "style"})
    return found


def sentences_of(text):
    spans = []
    for m in re.finditer(r"[^.!?]+(?:[.!?]+[\"”’)]*|$)", text):
        s = m.group(0)
        if s.strip():
            lead = len(s) - len(s.lstrip())
            spans.append((m.start() + lead, m.end(), s.strip()))
    return spans


def syllables(word):
    w = word.lower()
    w = re.sub(r"[^a-z]", "", w)
    if not w:
        return 0
    if len(w) <= 3:
        return 1
    w = re.sub(r"(?:[^laeiouy]es|ed|[^laeiouy]e)$", "", w)
    w = re.sub(r"^y", "", w)
    return max(1, len(re.findall(r"[aeiouy]{1,2}", w)))


def style_issues(text):
    issues = []
    issues += phrase_rules(text, CLICHES, "style", "Cliché", "Examiners see this phrase constantly. Open with your actual point.",
                           "Clichés fill space without saying anything, so they read as padding.")
    issues += phrase_rules(text, WORDY, "style", "Wordy", "Same meaning in fewer words.",
                           "Short, direct phrasing is clearer and frees words for your argument.")
    issues += phrase_rules(text, INFORMAL_WORDS, "style", "Informal", "Too casual for a formal essay.",
                           "Essays use a neutral, formal register; slang and spoken words lose marks.")
    for m in re.finditer(r"(?<![\w’'])([A-Za-z]+[’']([a-z]{1,2}))(?![\w’'])", text):
        src = m.group(1)
        key = src.replace("’", "'").lower()
        if key in CONTRACTIONS:
            issues.append({"offset": m.start(1), "length": len(src), "kind": "style",
                           "title": f"Contraction: “{src}” → “{CONTRACTIONS[key]}”", "message": "Write contractions out in formal essays.",
                           "replacement": match_case(src, CONTRACTIONS[key]),
                           "why": "Contractions are normal in speech and emails but read as informal in essays.", "source": "style"})
    for m in re.finditer(r"(?<![\w’'])(very|really|extremely|so|quite|pretty|super|incredibly|awfully)\s+([a-z]+)(?![\w’'])", text, re.I):
        adj = m.group(2).lower()
        if adj in STRONGER:
            rep = match_case(m.group(0), STRONGER[adj])
            issues.append({"offset": m.start(), "length": m.end() - m.start(), "kind": "tip",
                           "title": f"Weak intensifier: “{m.group(0)}” → “{STRONGER[adj]}”",
                           "message": "One precise word is stronger than “" + m.group(1).lower() + " + word”.",
                           "replacement": rep, "why": "Intensifiers like “very” add length but little meaning.", "source": "style"})
    be = r"(?:is being|are being|was being|were being|has been|have been|had been|will be|is|are|was|were|be|been|being|am)"
    for m in re.finditer(r"(?<![\w’'])" + be + r"\s+(?:(?:\w+ly|also|often|always|never|still|now|not|being|usually|sometimes|rarely)\s+)?(\w+)(\s+by\b)?", text, re.I):
        w = m.group(1).lower()
        if w in ADJ_PARTICIPLES:
            continue
        if (w.endswith("ed") and len(w) > 4) or w in PARTICIPLES_EN:
            issues.append({"offset": m.start(), "length": m.end() - m.start(), "kind": "tip",
                           "title": "Passive: “" + m.group(0).strip() + "”", "message": "Say who does it: “Critics argue…” instead of “It is argued by critics…”.",
                           "replacement": None, "why": "Active sentences are shorter and make your argument sound more confident.", "source": "style"})
    for start, end, s in sentences_of(text):
        n = len(re.findall(r"[A-Za-z’']+", s))
        if n > 35:
            issues.append({"offset": start, "length": end - start, "kind": "tip", "title": f"Long sentence ({n} words)",
                           "message": "Split it into two. Aim for 15–25 words.", "replacement": None,
                           "why": "Long sentences make readers lose track of the main point.", "source": "style"})
        fw = re.match(r"(And|But|So|Also|Plus)\b,?", s)
        if fw:
            issues.append({"offset": start, "length": len(fw.group(0)), "kind": "tip",
                           "title": f"Starts with “{fw.group(1)}”", "message": "Use a linking phrase like “However,” or “Moreover,” in formal writing.",
                           "replacement": None, "why": "Starting with a conjunction reads as spoken English.", "source": "style"})
    counts = {}
    for m in re.finditer(r"[A-Za-z]+", text):
        w = m.group(0).lower()
        if len(w) >= 5 and w not in STOP:
            counts.setdefault(w, []).append(m)
    for w, ms in counts.items():
        if len(ms) >= 3:
            issues.append({"offset": ms[1].start(), "length": len(ms[1].group(0)), "kind": "tip",
                           "title": f"Repeated: “{w}” ×{len(ms)}", "message": "Vary it with a synonym or a pronoun.",
                           "replacement": None, "why": "Range of vocabulary is a marking criterion in most essay exams.",
                           "source": "style", "word": w})
    for m in re.finditer(r",\s+(however|therefore|moreover|furthermore|nevertheless|consequently|thus|hence|otherwise)(\s+)(?=[a-z])", text, re.I):
        rep = "; " + m.group(1).lower() + ","
        issues.append({"offset": m.start(), "length": m.end(2) - m.start() - 1, "kind": "error",
                       "title": "Comma splice", "message": "“" + m.group(1).lower() + "” joining two sentences needs a semicolon before it and a comma after it.",
                       "replacement": rep, "why": "A comma alone can’t join two complete sentences.", "source": "style"})
    plural = r"(studies|people|students|children|researchers|experts|parents|teachers|governments|countries|companies|scientists|users|individuals|citizens|adults|teenagers|workers|employees|critics|many|these|those|they|we|both)"
    fix_aux = {"has": "have", "is": "are", "was": "were", "does": "do", "doesn't": "don't", "isn't": "aren't", "wasn't": "weren't", "hasn't": "haven't"}
    def after_of(m):
        return re.search(r"\bof(\s+(the|these|those|our|my|their|his|her))?\s*$", text[max(0, m.start() - 14):m.start()], re.I) is not None
    for m in re.finditer(r"(?<![\w’'])" + plural + r"\s+(has|is|was|does|doesn't|isn't|wasn't|hasn't)(?![\w’'])", text, re.I):
        verb = m.group(2)
        if after_of(m):
            continue
        issues.append({"offset": m.start(2), "length": len(verb), "kind": "error",
                       "title": f"Agreement: “{m.group(1)} {verb}” → “{m.group(1)} {fix_aux[verb.lower()]}”",
                       "message": f"“{m.group(1)}” is plural, so the verb is “{fix_aux[verb.lower()]}”.",
                       "replacement": match_case(verb, fix_aux[verb.lower()]),
                       "why": "The verb follows the real subject: plural subjects take plural verbs.", "source": "style"})
    not_plural = {"this", "his", "its", "news", "physics", "mathematics", "maths", "economics", "politics", "series", "species",
                  "lens", "bus", "gas", "yes", "us", "thus", "plus", "always", "perhaps", "sometimes", "whereas", "unless",
                  "athletics", "ethics", "genetics", "statistics", "electronics", "linguistics", "gymnastics", "tennis", "chess"}
    seen_spans = {(i["offset"]) for i in issues}
    for m in re.finditer(r"(?<![\w’'])([A-Za-z]{3,}[^siu'’\W]s)\s+(is|has|was|does|doesn't|isn't|wasn't|hasn't)(?![\w’'])", text):
        noun, verb = m.group(1), m.group(2)
        if noun.lower() in not_plural or m.start(2) in seen_spans:
            continue
        if after_of(m):
            continue
        issues.append({"offset": m.start(2), "length": len(verb), "kind": "error",
                       "title": f"Agreement: “{noun} {verb}” → “{noun} {fix_aux[verb.lower()]}”",
                       "message": f"“{noun}” looks plural, so the verb is probably “{fix_aux[verb.lower()]}”.",
                       "replacement": match_case(verb, fix_aux[verb.lower()]),
                       "why": "The verb follows the real subject: plural subjects take plural verbs.", "source": "style"})
    third = r"(thinks|believes|says|makes|wants|needs|feels|knows|uses|spends|prefers|argues|claims|seems|likes|tends|gets|has)"
    for m in re.finditer(r"(?<![\w’'])" + plural + r"\s+(?:\w+ly\s+|also\s+|often\s+|always\s+)?" + third + r"(?![\w’'])", text, re.I):
        verb = m.group(2)
        if after_of(m):
            continue
        base = "have" if verb.lower() == "has" else re.sub(r"ies$", "y", verb) if verb.lower().endswith("ies") else verb[:-1]
        issues.append({"offset": m.start(2), "length": len(verb), "kind": "error",
                       "title": f"Agreement: “{verb}” → “{base}”",
                       "message": f"“{m.group(1)}” is plural, so drop the -s: “{base}”.",
                       "replacement": match_case(verb, base),
                       "why": "The verb follows the real subject: plural subjects take plural verbs.", "source": "style"})
    for m in re.finditer(r"!", text):
        issues.append({"offset": m.start(), "length": 1, "kind": "tip", "title": "Exclamation mark",
                       "message": "Formal essays make points calmly. Use a full stop.", "replacement": ".",
                       "why": "Exclamation marks read as emotional rather than reasoned.", "source": "style"})
    seen, unique = set(), []
    for i in issues:
        key = (i["offset"], i["length"])
        if key in seen:
            continue
        seen.add(key)
        unique.append(i)
    issues = unique
    return issues


LINKERS = {
    "addition": ["moreover", "furthermore", "in addition", "additionally", "also", "besides", "what is more"],
    "contrast": ["however", "on the other hand", "nevertheless", "nonetheless", "although", "whereas", "while", "in contrast", "despite", "even though", "yet"],
    "cause": ["because", "since", "as a result", "therefore", "consequently", "thus", "hence", "due to", "owing to", "so that"],
    "example": ["for example", "for instance", "such as", "in particular", "namely", "to illustrate"],
    "sequence": ["firstly", "first", "secondly", "second", "finally", "lastly", "to begin with", "then", "subsequently"],
    "conclusion": ["in conclusion", "to conclude", "to sum up", "overall", "in summary", "all in all", "ultimately"],
    "opinion": ["i believe", "in my opinion", "in my view", "i would argue", "it seems", "arguably", "admittedly"],
}
SUBORDINATORS = ("because", "although", "though", "whereas", "while", "which", "who", "whom", "whose", "that", "if", "unless",
                 "when", "whenever", "since", "until", "so that", "even though", "as long as", "whether")
FUNCTION_WORDS = set("""a an the and or but nor so yet for of to in on at by with from as into onto about over under after before
between through during without within against among is are was were be been being am do does did have has had will would
shall should can could may might must i you he she it we they me him her us them my your his its our their this that these
those there here not no very just than then more most some many much often other such also even only like well every each""".split())


def mattr(tokens, window=50):
    n = len(tokens)
    if n == 0:
        return 0.0
    if n <= window:
        return len(set(tokens)) / n
    counts, total = {}, 0.0
    for t in tokens[:window]:
        counts[t] = counts.get(t, 0) + 1
    total += len(counts) / window
    for i in range(window, n):
        out, inn = tokens[i - window], tokens[i]
        counts[out] -= 1
        if counts[out] == 0:
            del counts[out]
        counts[inn] = counts.get(inn, 0) + 1
        total += len(counts) / window
    return total / (n - window + 1)


def stats_of(text):
    words = re.findall(r"[A-Za-z’'-]+", text)
    sents = sentences_of(text)
    nw, ns = len(words), max(1, len(sents))
    syl = sum(syllables(w) for w in words)
    grade = 0.39 * (nw / ns) + 11.8 * (syl / max(1, nw)) - 15.59 if nw else 0
    long_words = sum(1 for w in words if syllables(w) >= 3)
    tokens = [w.lower().replace("’", "'") for w in words]
    content = [t for t in tokens if t not in FUNCTION_WORDS]
    lens = [len(re.findall(r"[A-Za-z’'-]+", s)) for _, _, s in sents] or [0]
    mean = sum(lens) / len(lens)
    sd = (sum((x - mean) ** 2 for x in lens) / len(lens)) ** 0.5
    low = " " + re.sub(r"\s+", " ", text.lower()) + " "
    linkers, used = {}, []
    for group, items in LINKERS.items():
        for it in items:
            c = len(re.findall(r"(?<![a-z])" + re.escape(it) + r"(?![a-z])", low))
            if c:
                linkers[group] = linkers.get(group, 0) + c
                used.append({"w": it, "n": c, "group": group})
    complex_sents = 0
    for _, _, s in sents:
        sl = " " + s.lower() + " "
        if any(re.search(r"(?<![a-z])" + re.escape(x) + r"(?![a-z])", sl) for x in SUBORDINATORS) or s.count(",") >= 2:
            complex_sents += 1
    openers = [re.findall(r"[A-Za-z’']+", s)[:1] for _, _, s in sents]
    openers = [o[0].lower() for o in openers if o]
    paragraphs = [p for p in re.split(r"\n\s*\n|\n", text) if p.strip()]
    freq = {}
    for t in content:
        if len(t) >= 4:
            freq[t] = freq.get(t, 0) + 1
    repeated = sorted([{"w": k, "n": v} for k, v in freq.items() if v >= 3], key=lambda x: -x["n"])[:6]
    return {"words": nw, "sentences": len(sents), "grade": round(max(0, grade), 1),
            "avgSentence": round(nw / ns, 1), "complex": round(100 * long_words / max(1, nw)),
            "mattr": round(mattr(tokens), 3), "contentMattr": round(mattr(content, 30), 3),
            "avgWordLen": round(sum(len(t) for t in tokens) / max(1, nw), 2),
            "longWords": round(100 * sum(1 for t in content if len(t) >= 8) / max(1, nw), 1),
            "sentLens": lens, "sentSd": round(sd, 1), "complexSents": round(100 * complex_sents / ns),
            "openerVariety": round(len(set(openers)) / max(1, len(openers)), 2),
            "paragraphs": len(paragraphs), "paraWords": [len(re.findall(r"[A-Za-z’'-]+", p)) for p in paragraphs],
            "linkers": linkers, "linkerList": used, "linkerVariety": len(used), "repeated": repeated}


CATS = [
    ("sva", "Subject–verb agreement", ("AGREEMENT", "SVA", "NON3PRS", "HE_VERB", "PERS_PRONOUN", "SUBJECT_VERB", "THEY_IS", "PLURAL_VERB", "SINGULAR_AGREEMENT", "DID_BASEFORM", "MANY_NN", "THERE_RB", "VBZ", "NNS_VB", "PEOPLE_VB", "DOES_X_HAS", "HAVE_VBZ")),
    ("article", "Articles (a, an, the)", ("EN_A_VS_AN", "A_PLURAL", "THE_SUPERLATIVE", "ARTICLE", "DT_", "A_UNCOUNTABLE", "MISSING_DETERMINER", "THE_SENT_START")),
    ("spelling", "Spelling", ("MORFOLOGIK", "SPELL", "TYPO")),
    ("countable", "Countable and uncountable nouns", ("INFORMATIONS", "UNCOUNTABLE", "MUCH_COUNTABLE", "FEWER_LESS", "ADVICES", "FURNITURES", "EQUIPMENTS", "KNOWLEDGES")),
    ("confused", "Confused words", ("CONFUS", "ITS_IT_S", "YOUR_YOU_RE", "THEN_THAN", "AFFECT_EFFECT", "LOOSE_LOSE", "THEIR_THERE")),
    ("tense", "Verb tense and form", ("TENSE", "PAST", "BASE_FORM", "MD_BASEFORM", "HAVE_PART", "GERUND", "TO_NON_BASE")),
    ("preposition", "Prepositions", ("PREPOSITION", "IN_ON", "AT_IN", "DEPEND_ON")),
    ("capitals", "Capital letters", ("UPPERCASE", "CASING", "LOWERCASE")),
    ("punctuation", "Punctuation", ("COMMA", "PUNCT", "APOS", "SENTENCE_FRAGMENT", "DOUBLE_PUNCT", "WHITESPACE")),
]
STYLE_CATS = {
    "Cliché": ("cliche", "Cliché openers"), "Wordy": ("wordy", "Wordy phrases"), "Informal": ("informal", "Informal words"),
    "Contraction": ("contraction", "Contractions"), "Weak intensifier": ("intensifier", "Weak intensifiers"),
    "Passive": ("passive", "Passive voice"), "Long sentence": ("long", "Long sentences"), "Starts with": ("conj-start", "Starting with And/But"),
    "Repeated": ("repeat", "Repeated words"), "Agreement": ("sva", "Subject–verb agreement"), "Comma splice": ("splice", "Comma splices"), "Exclamation mark": ("exclaim", "Exclamation marks"),
}


def categorize(i):
    if i.get("source") == "style":
        for prefix, (key, name) in STYLE_CATS.items():
            if i["title"].startswith(prefix):
                return key, name
        return "style", "Style"
    rid = (i.get("rule") or "").upper()
    msg = (i.get("message") or "").lower()
    if any(w in msg for w in ("third-person singular", "singular verb", "plural verb", "agreement", "agree with")):
        return "sva", "Subject–verb agreement"
    for key, name, needles in CATS:
        if any(n in rid for n in needles):
            return key, name
    if i["kind"] == "error":
        return "grammar", "Other grammar"
    return "style", "Style"


def cmd_check(args):
    text = " ".join(args) if args and args[0] != "-" else sys.stdin.read()
    if not text.strip():
        return fail("Nothing selected")
    text = text[:20000]
    lang = lt_lang()
    status = lt_ensure()
    issues = []
    if status == "local":
        touch_stamp()
        try:
            issues = lt_check(text, lang)
        except (urllib.error.URLError, OSError, ValueError):
            status = "failed"
    taken = [(i["offset"], i["offset"] + i["length"]) for i in issues]
    for s in style_issues(text):
        a, b = s["offset"], s["offset"] + s["length"]
        if s["kind"] != "tip" and any(a < y and x < b for x, y in taken):
            continue
        issues.append(s)
        if s["kind"] != "tip":
            taken.append((a, b))
    order = {"error": 0, "style": 1, "tip": 2}
    issues.sort(key=lambda i: (order[i["kind"]], i["offset"]))
    for n, i in enumerate(issues):
        i["id"] = n
        i["cat"], i["catName"] = categorize(i)
        i["text"] = text[i["offset"]:i["offset"] + i["length"]]
    out({"ok": True, "text": text, "lang": lang, "grammar": status, "stats": stats_of(text), "issues": issues})


def cmd_lt_status(args):
    cmd, _ = lt_command()
    out({"ok": True, "installed": bool(cmd), "running": lt_up(), "port": LT_PORT, "lang": lt_lang()})


def main():
    if len(sys.argv) < 2:
        return fail("usage: words grab | lookup <text> [--strip PATH] | check [-|text] | speak <text> [--prefetch] | voice [next] | save <word> [ctx] [def] | lt-status")
    cmd, args = sys.argv[1], sys.argv[2:]
    fn = {"grab": cmd_grab, "lookup": cmd_lookup, "check": cmd_check, "say": cmd_speak, "journal": cmd_journal, "wotd": cmd_wotd, "speak": cmd_speak, "voice": cmd_voice, "save": cmd_save,
          "lt-serve": cmd_lt_serve, "lt-status": cmd_lt_status}.get(cmd)
    if not fn:
        return fail("unknown command " + cmd)
    return fn(args)


if __name__ == "__main__":
    main()
