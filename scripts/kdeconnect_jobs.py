#!/usr/bin/env python3
import html
import json
import os
import re
import sys
import time
import urllib.parse

from gi.repository import Gio, GLib

SERVER_PATH = "/JobViewServer"
NAMES = ("org.kde.JobViewServer", "org.kde.kuiserver")
THROTTLE = 0.4
KILLED = 1

SERVER_XML = """<node>
<interface name="org.kde.JobViewServer">
<method name="requestView">
<arg type="s" name="appName" direction="in"/>
<arg type="s" name="appIconName" direction="in"/>
<arg type="i" name="capabilities" direction="in"/>
<arg type="o" name="jobView" direction="out"/>
</method>
</interface>
<interface name="org.kde.JobViewServerV2">
<method name="requestView">
<arg type="s" name="desktopEntry" direction="in"/>
<arg type="i" name="capabilities" direction="in"/>
<arg type="a{sv}" name="hints" direction="in"/>
<arg type="o" name="jobView" direction="out"/>
</method>
</interface>
</node>"""

VIEW_XML = """<node>
<interface name="org.kde.JobViewV3">
<method name="terminate">
<arg type="u" name="errorCode" direction="in"/>
<arg type="s" name="errorMessage" direction="in"/>
<arg type="a{sv}" name="hints" direction="in"/>
</method>
<method name="update">
<arg type="a{sv}" name="data" direction="in"/>
</method>
<signal name="suspendRequested"/>
<signal name="resumeRequested"/>
<signal name="cancelRequested"/>
<signal name="updateRequested"/>
</interface>
<interface name="org.kde.JobViewV2">
<method name="terminate"><arg type="s" name="errorMessage" direction="in"/></method>
<method name="setSuspended"><arg type="b" name="suspended" direction="in"/></method>
<method name="setTotalAmount"><arg type="t" name="amount" direction="in"/><arg type="s" name="unit" direction="in"/></method>
<method name="setProcessedAmount"><arg type="t" name="amount" direction="in"/><arg type="s" name="unit" direction="in"/></method>
<method name="setPercent"><arg type="u" name="percent" direction="in"/></method>
<method name="setSpeed"><arg type="t" name="bytesPerSecond" direction="in"/></method>
<method name="setElapsedTime"><arg type="t" name="elapsedTime" direction="in"/></method>
<method name="setInfoMessage"><arg type="s" name="message" direction="in"/></method>
<method name="setDescriptionField">
<arg type="u" name="number" direction="in"/>
<arg type="s" name="name" direction="in"/>
<arg type="s" name="value" direction="in"/>
<arg type="b" name="res" direction="out"/>
</method>
<method name="clearDescriptionField"><arg type="u" name="number" direction="in"/></method>
<method name="setDestUrl"><arg type="v" name="destUrl" direction="in"/></method>
<signal name="suspendRequested"/>
<signal name="resumeRequested"/>
<signal name="cancelRequested"/>
</interface>
</node>"""

UNITS = {"bytes": "Bytes", "files": "Files", "dirs": "Directories", "items": "Items"}


def emit(obj):
    try:
        print(json.dumps(obj), flush=True)
    except BrokenPipeError:
        os._exit(0)


def human(n):
    n = float(n or 0)
    for unit in ("B", "KB", "MB", "GB"):
        if n < 1024 or unit == "GB":
            return f"{n:.0f} {unit}" if unit == "B" else f"{n:.1f} {unit}"
        n /= 1024
    return ""


def duration(s):
    s = int(max(1, s))
    if s < 60:
        return f"{s} s"
    if s < 3600:
        return f"{s // 60} min"
    return f"{s // 3600} h {s % 3600 // 60} min"


def local_path(value):
    v = str(value or "")
    if v.startswith("file://"):
        return urllib.parse.unquote(urllib.parse.urlparse(v).path)
    return v if v.startswith("/") else ""


class Job:
    def __init__(self, jid, app, caps, hints):
        self.id = jid
        self.app = app
        self.caps = caps
        self.path = f"{SERVER_PATH}/JobView_{jid}"
        self.data = dict(hints)
        self.regs = []
        self.notif = 0
        self.closed = False
        self.sending = False
        self.dirty = False
        self.ended = False
        self.cancel_asked = False
        self.result = None
        self.last = 0.0
        self.timer = 0
        self.names = []

    @property
    def ours(self):
        return "kdeconnect" in self.app.lower()


class Server:
    def __init__(self, bus):
        self.bus = bus
        self.jobs = {}
        self.next_id = 1
        self.acquired = set()
        self.view_info = Gio.DBusNodeInfo.new_for_xml(VIEW_XML).interfaces
        for iface in Gio.DBusNodeInfo.new_for_xml(SERVER_XML).interfaces:
            bus.register_object(SERVER_PATH, iface, self.on_server_call, None, None)
        bus.signal_subscribe(None, "org.freedesktop.Notifications", "ActionInvoked",
                             "/org/freedesktop/Notifications", None, Gio.DBusSignalFlags.NONE, self.on_action)
        bus.signal_subscribe(None, "org.freedesktop.Notifications", "NotificationClosed",
                             "/org/freedesktop/Notifications", None, Gio.DBusSignalFlags.NONE, self.on_closed)

    def on_server_call(self, conn, sender, path, iface, method, params, inv):
        args = params.unpack()
        if iface == "org.kde.JobViewServer":
            app, caps, hints = f"{args[0]} {args[1]}", args[2], {}
        else:
            app, caps, hints = args[0], args[1], args[2]
        job = Job(self.next_id, app, caps, hints)
        self.next_id += 1
        for info in self.view_info:
            job.regs.append(self.bus.register_object(job.path, info, self.on_view_call, None, None))
        self.jobs[job.path] = job
        inv.return_value(GLib.Variant("(o)", (job.path,)))

    def on_view_call(self, conn, sender, path, iface, method, params, inv):
        job = self.jobs.get(path)
        args = params.unpack()
        reply = None
        if job is not None:
            d = job.data
            if method == "update":
                d.update(args[0])
            elif method == "terminate":
                if iface == "org.kde.JobViewV3":
                    self.finish(job, int(args[0]), str(args[1]))
                else:
                    msg = str(args[0])
                    self.finish(job, KILLED if job.cancel_asked and not msg else (2 if msg else 0), msg)
            elif method == "setTotalAmount":
                d["total" + UNITS.get(args[1], args[1].title())] = args[0]
            elif method == "setProcessedAmount":
                d["processed" + UNITS.get(args[1], args[1].title())] = args[0]
            elif method == "setPercent":
                d["percent"] = args[0]
            elif method == "setSpeed":
                d["speed"] = args[0]
            elif method == "setInfoMessage":
                d["infoMessage"] = args[0]
            elif method == "setDescriptionField":
                n = max(1, int(args[0]))
                d[f"descriptionLabel{n}"] = args[1]
                d[f"descriptionValue{n}"] = args[2]
                reply = GLib.Variant("(b)", (True,))
            elif method == "clearDescriptionField":
                n = max(1, int(args[0]))
                d.pop(f"descriptionLabel{n}", None)
                d.pop(f"descriptionValue{n}", None)
            elif method == "setDestUrl":
                d["destUrl"] = args[0]
            elif method == "setSuspended":
                d["suspended"] = args[0]
            if method != "terminate":
                self.schedule(job)
        elif method == "setDescriptionField":
            reply = GLib.Variant("(b)", (False,))
        inv.return_value(reply)

    def schedule(self, job):
        if not job.ours or job.ended:
            return
        wait = THROTTLE - (time.monotonic() - job.last)
        if wait <= 0:
            self.push(job)
        elif not job.timer:
            job.timer = GLib.timeout_add(int(wait * 1000) + 1, self.flush, job)

    def flush(self, job):
        job.timer = 0
        if not job.ended:
            self.push(job)
        return False

    def describe(self, job):
        d = job.data
        title = str(d.get("title") or d.get("infoMessage") or "")
        inbound = bool(re.search(r"receiv|incoming|download", title, re.I))
        m = re.search(r"\b(?:from|to)\s+(.+)$", title, re.I)
        peer = m.group(1).strip() if m else "your phone"
        dest = local_path(d.get("destUrl"))
        name = ""
        for n in (1, 2):
            value = str(d.get(f"descriptionValue{n}") or "")
            if not value or value == peer:
                continue
            p = local_path(value)
            if p and not os.path.isdir(p):
                dest = dest or p
                name = os.path.basename(p)
            elif not p and re.search(r"\.[A-Za-z0-9]{1,8}$", value):
                name = os.path.basename(value)
        if not name and dest and not os.path.isdir(dest):
            name = os.path.basename(dest)
        if name and name not in job.names:
            job.names.append(name)
        files = int(d.get("totalFiles") or 0)
        done_files = int(d.get("processedFiles") or 0)
        total = int(d.get("totalBytes") or 0)
        done = int(d.get("processedBytes") or 0)
        if "percent" in d:
            pct = int(d["percent"])
        else:
            pct = int(done * 100 / total) if total else 0
        return {"inbound": inbound, "peer": peer, "name": name, "dest": dest, "files": files,
                "doneFiles": done_files, "total": total, "done": done, "pct": max(0, min(100, pct)),
                "speed": int(d.get("speed") or 0)}

    def push(self, job):
        job.last = time.monotonic()
        v = self.describe(job)
        verb = "Receiving" if v["inbound"] else "Sending"
        many = v["files"] > 1
        summary = f"{verb} {v['files']} files" if many else f"{verb} {v['name'] or 'a file'}"
        if many:
            body = f"{v['name'] or 'Starting'} · {min(v['doneFiles'] + 1, v['files'])} of {v['files']}"
        else:
            body = ("From " if v["inbound"] else "To ") + v["peer"]
        parts = []
        if v["total"]:
            parts.append(f"{human(v['done'])} of {human(v['total'])}")
        if v["speed"]:
            parts.append(f"{human(v['speed'])}/s")
            if v["total"] > v["done"]:
                parts.append(f"{duration((v['total'] - v['done']) / v['speed'])} left")
        if job.data.get("suspended"):
            parts.append("Paused")
        hints = {"value": GLib.Variant("i", v["pct"]), "resident": GLib.Variant("b", True),
                 "x-nebula-detail": GLib.Variant("s", " · ".join(parts)),
                 "desktop-entry": GLib.Variant("s", "org.kde.kdeconnect.app")}
        actions = ["cancel", "Cancel"] if job.caps & 1 else []
        emit({"ev": "progress", "id": job.id, "dir": "in" if v["inbound"] else "out", "name": v["name"],
              "files": v["files"], "pct": v["pct"], "peer": v["peer"]})
        self.notify(job, summary, body, actions, hints, 0)

    def finish(self, job, code, message):
        if job.ended:
            return
        job.ended = True
        if job.timer:
            GLib.source_remove(job.timer)
            job.timer = 0
        GLib.timeout_add_seconds(5, self.drop, job)
        if not job.ours:
            return
        v = self.describe(job)
        cancelled = code == KILLED
        job.result = {"dest": v["dest"]}
        many = v["files"] > 1
        what = f"{v['files']} files" if many else (v["name"] or "a file")
        hints = {"desktop-entry": GLib.Variant("s", "org.kde.kdeconnect.app")}
        actions = []
        if cancelled:
            summary = f"Cancelled {what}"
            body = ("From " if v["inbound"] else "To ") + v["peer"]
            hints["transient"] = GLib.Variant("b", True)
        elif code != 0:
            summary = f"Couldn't {'receive' if v['inbound'] else 'send'} {what}"
            body = message or "The phone went away"
            hints["category"] = GLib.Variant("s", "transfer.error")
        elif v["inbound"]:
            summary = f"Received {what}"
            folder = v["dest"] if os.path.isdir(v["dest"]) else os.path.dirname(v["dest"])
            if not many and v["dest"] and not os.path.isdir(v["dest"]):
                url = "file://" + urllib.parse.quote(v["dest"])
                body = f'<a href="{html.escape(url)}">{html.escape(v["name"] or os.path.basename(v["dest"]))}</a>'
                hints["category"] = GLib.Variant("s", "transfer.complete")
            else:
                body = f"Saved to {os.path.basename(folder) or 'Downloads'}" if folder else f"From {v['peer']}"
                if folder:
                    actions = ["folder", "Show in folder"]
        else:
            summary = f"Sent {what}"
            body = f"To {v['peer']}"
        emit({"ev": "end", "id": job.id, "dir": "in" if v["inbound"] else "out", "ok": code == 0,
              "cancelled": cancelled, "name": v["name"], "files": v["files"], "dest": v["dest"]})
        if job.closed:
            job.notif = 0
            job.closed = False
        self.notify(job, summary, body, actions, hints, -1)

    def drop(self, job):
        for reg in job.regs:
            self.bus.unregister_object(reg)
        job.regs = []
        self.jobs.pop(job.path, None)
        return False

    def notify(self, job, summary, body, actions, hints, timeout):
        if job.sending:
            job.dirty = (summary, body, actions, hints, timeout)
            return
        if job.closed and not job.ended:
            return
        job.sending = True
        params = GLib.Variant("(susssasa{sv}i)", ("KDE Connect", job.notif, "kdeconnect", summary, body,
                                                    actions, hints, timeout))
        self.bus.call("org.freedesktop.Notifications", "/org/freedesktop/Notifications",
                      "org.freedesktop.Notifications", "Notify", params, GLib.VariantType("(u)"),
                      Gio.DBusCallFlags.NONE, 3000, None, self.on_notified, job)

    def on_notified(self, bus, res, job):
        job.sending = False
        try:
            job.notif = bus.call_finish(res).unpack()[0]
        except GLib.Error:
            pass
        if job.dirty:
            args = job.dirty
            job.dirty = False
            self.notify(job, *args)

    def by_notif(self, nid):
        for job in self.jobs.values():
            if job.notif == nid:
                return job
        return None

    def on_action(self, conn, sender, path, iface, signal, params):
        nid, key = params.unpack()
        job = self.by_notif(nid)
        if job is None:
            return
        if key == "cancel" and not job.ended:
            job.cancel_asked = True
            for name in ("org.kde.JobViewV3", "org.kde.JobViewV2"):
                self.bus.emit_signal(None, job.path, name, "cancelRequested", None)
        elif key == "folder" and job.result:
            dest = job.result["dest"]
            folder = dest if os.path.isdir(dest) else os.path.dirname(dest)
            if folder:
                Gio.AppInfo.launch_default_for_uri("file://" + urllib.parse.quote(folder), None)

    def on_closed(self, conn, sender, path, iface, signal, params):
        nid = params.unpack()[0]
        job = self.by_notif(nid)
        if job is not None and not job.ended:
            job.closed = True

    def own(self):
        for name in NAMES:
            Gio.bus_own_name_on_connection(self.bus, name, Gio.BusNameOwnerFlags.ALLOW_REPLACEMENT | Gio.BusNameOwnerFlags.REPLACE | Gio.BusNameOwnerFlags.DO_NOT_QUEUE,
                                           self.on_acquired, self.on_lost)

    def on_acquired(self, conn, name):
        self.acquired.add(name)
        emit({"ev": "ready", "name": name})

    def on_lost(self, conn, name):
        if name == NAMES[0]:
            emit({"ev": "taken", "name": name})
            os._exit(3)


def main():
    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    server = Server(bus)
    server.own()
    GLib.MainLoop().run()


if __name__ == "__main__":
    sys.exit(main())
