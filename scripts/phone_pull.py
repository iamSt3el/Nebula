#!/usr/bin/env python3
import os
import sys
import time
import urllib.parse

from gi.repository import Gio, GLib

CHUNK = 1 << 20
TICK = 0.25


class View:
    def __init__(self, peer, total_files, total_bytes):
        self.bus = None
        self.path = ""
        self.cancelled = False
        self.peer = peer
        self.total_files = total_files
        self.total_bytes = total_bytes
        self.last = 0.0
        self.window = []
        try:
            self.bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
            res = self.bus.call_sync("org.kde.JobViewServer", "/JobViewServer", "org.kde.JobViewServerV2",
                                     "requestView", GLib.Variant("(sia{sv})", ("org.kde.kdeconnect.app", 1, {})),
                                     GLib.VariantType("(o)"), Gio.DBusCallFlags.NO_AUTO_START, 2000, None)
            self.path = res.unpack()[0]
        except GLib.Error:
            self.bus = None
            return
        for iface in ("org.kde.JobViewV3", "org.kde.JobViewV2"):
            self.bus.signal_subscribe(None, iface, "cancelRequested", self.path, None,
                                      Gio.DBusSignalFlags.NONE, self.on_cancel)

    def on_cancel(self, *args):
        self.cancelled = True

    def pump(self):
        ctx = GLib.MainContext.default()
        while ctx.pending():
            ctx.iteration(False)

    def send(self, method, sig, args):
        if self.bus is None:
            return
        self.bus.call("org.kde.JobViewServer", self.path, "org.kde.JobViewV3", method, GLib.Variant(sig, args),
                      None, Gio.DBusCallFlags.NO_AUTO_START, 2000, None, None, None)

    def update(self, name, done_files, done_bytes, force=False):
        self.pump()
        now = time.monotonic()
        if not force and now - self.last < TICK:
            return
        self.last = now
        self.window = [(t, b) for t, b in self.window if now - t < 3] + [(now, done_bytes)]
        t0, b0 = self.window[0]
        speed = int((done_bytes - b0) / (now - t0)) if now - t0 > 0.2 else 0
        pct = int(done_bytes * 100 / self.total_bytes) if self.total_bytes else 0
        word = "files" if self.total_files > 1 else "file"
        self.send("update", "(a{sv})", ({
            "title": GLib.Variant("s", f"Receiving {word} from {self.peer}"),
            "descriptionLabel1": GLib.Variant("s", "From"),
            "descriptionValue1": GLib.Variant("s", self.peer),
            "descriptionLabel2": GLib.Variant("s", "File"),
            "descriptionValue2": GLib.Variant("s", name),
            "totalFiles": GLib.Variant("t", self.total_files),
            "processedFiles": GLib.Variant("t", done_files),
            "totalBytes": GLib.Variant("t", self.total_bytes),
            "processedBytes": GLib.Variant("t", done_bytes),
            "percent": GLib.Variant("u", max(0, min(100, pct))),
            "speed": GLib.Variant("t", max(0, speed)),
        },))

    def finish(self, dest, code, message):
        if self.bus is None:
            return
        self.send("update", "(a{sv})", ({"destUrl": GLib.Variant("s", "file://" + urllib.parse.quote(dest))},))
        self.send("terminate", "(usa{sv})", (code, message, {}))
        self.bus.flush_sync(None)


def target_for(dest, name):
    stem, ext = name, ""
    if "." in name:
        s = name.rsplit(".", 1)[0]
        if s:
            stem, ext = s, "." + name.rsplit(".", 1)[1]
    t = os.path.join(dest, name)
    k = 1
    while os.path.lexists(t) or os.path.lexists(t + ".part"):
        t = os.path.join(dest, f"{stem} ({k}){ext}")
        k += 1
    return t


def say(tag, path):
    try:
        print(f"{tag}\t{path}", flush=True)
    except BrokenPipeError:
        pass


def main():
    dest, peer, files = sys.argv[1], sys.argv[2] or "your phone", sys.argv[3:]
    try:
        os.makedirs(dest, exist_ok=True)
    except OSError:
        for f in files:
            say("fail", f)
        return 1
    sizes = []
    for f in files:
        try:
            sizes.append(os.stat(f).st_size)
        except OSError:
            sizes.append(0)
    view = View(peer, len(files), sum(sizes))
    done_bytes = 0
    ok = []
    failed = 0
    for i, f in enumerate(files):
        name = os.path.basename(f)
        if view.cancelled:
            say("cancel", f)
            continue
        t = target_for(dest, name)
        part = t + ".part"
        start = done_bytes
        view.update(name, i, done_bytes, force=True)
        try:
            with open(f, "rb") as src, open(part, "wb") as out:
                while True:
                    buf = src.read(CHUNK)
                    if not buf:
                        break
                    out.write(buf)
                    done_bytes += len(buf)
                    view.update(name, i, done_bytes)
                    if view.cancelled:
                        break
            if view.cancelled:
                os.unlink(part)
                done_bytes = start
                say("cancel", f)
                continue
            st = os.stat(f)
            os.utime(part, ns=(st.st_atime_ns, st.st_mtime_ns))
            os.rename(part, t)
            ok.append(t)
            say("ok", t)
        except OSError:
            try:
                os.unlink(part)
            except OSError:
                pass
            done_bytes = start + sizes[i]
            failed += 1
            say("fail", f)
    view.update(os.path.basename(files[-1]) if files else "", len(files), done_bytes, force=True)
    final = ok[0] if len(ok) == 1 and len(files) == 1 else dest
    if view.cancelled:
        view.finish(final, 1, "")
    elif failed:
        view.finish(final, 2, f"{failed} of {len(files)} couldn't be copied")
    else:
        view.finish(final, 0, "")
    return 0


if __name__ == "__main__":
    sys.exit(main())
