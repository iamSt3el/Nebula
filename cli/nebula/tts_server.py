#!/usr/bin/env python3
import fcntl
import json
import os
import queue
import socket
import sys
import threading
import time

HOME = os.path.expanduser("~/.local/share/nebula/tts")
RUN = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
SOCK = os.path.join(RUN, "nebula-tts.sock")
LOCK = os.path.join(RUN, "nebula-tts.lock")
IDLE = 10 * 60
RATE = 24000


def main():
    lock = open(LOCK, "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return 0

    import numpy as np
    import onnxruntime as ort
    import soundfile as sf
    from kokoro_onnx import Kokoro

    so = ort.SessionOptions()
    so.intra_op_num_threads = 4
    so.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
    sess = ort.InferenceSession(os.path.join(HOME, "kokoro-v1.0.onnx"), so, providers=["CPUExecutionProvider"])
    kokoro = Kokoro.from_session(sess, os.path.join(HOME, "voices-v1.0.bin"))
    voices = set(kokoro.get_voices())

    jobs = queue.PriorityQueue()
    last = [time.time()]
    seq = [0]

    def synth(text, voice, speed, out):
        if os.path.exists(out):
            return
        lang = "en-gb" if voice.startswith("b") else "en-us"
        audio, rate = kokoro.create(text, voice=voice, speed=speed, lang=lang)
        audio = np.asarray(audio, dtype=np.float32)
        loud = np.nonzero(np.abs(audio) > 0.01)[0]
        if loud.size:
            a = max(0, loud[0] - int(0.03 * rate))
            b = min(len(audio), loud[-1] + int(0.12 * rate))
            audio = audio[a:b]
        peak = float(np.max(np.abs(audio))) if audio.size else 0
        if peak > 0:
            audio = audio * min(4.0, 0.89 / peak)
        fade = min(len(audio), int(0.008 * rate))
        if fade:
            audio[:fade] *= np.linspace(0, 1, fade, dtype=np.float32)
        os.makedirs(os.path.dirname(out), exist_ok=True)
        tmp = out + ".part.wav"
        sf.write(tmp, audio, rate, subtype="PCM_16")
        os.replace(tmp, out)

    def worker():
        while True:
            _, _, job, done, result = jobs.get()
            try:
                synth(job["text"], job["voice"], job.get("speed", 1.0), job["out"])
                result["ok"] = True
            except Exception as e:
                result["ok"] = False
                result["error"] = str(e)
            last[0] = time.time()
            done.set()

    def handle(conn):
        with conn:
            data = b""
            while not data.endswith(b"\n"):
                chunk = conn.recv(65536)
                if not chunk:
                    break
                data += chunk
            try:
                job = json.loads(data.decode("utf-8"))
            except ValueError:
                return
            last[0] = time.time()
            if job.get("voice") not in voices:
                job["voice"] = "af_heart"
            if os.path.exists(job.get("out", "")):
                conn.sendall(b'{"ok": true}\n')
                return
            done, result = threading.Event(), {}
            seq[0] += 1
            jobs.put((0 if job.get("now") else 1, seq[0], job, done, result))
            done.wait(60)
            conn.sendall((json.dumps(result or {"ok": False, "error": "timeout"}) + "\n").encode())

    threading.Thread(target=worker, daemon=True).start()
    if os.path.exists(SOCK):
        os.remove(SOCK)
    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    srv.bind(SOCK)
    srv.listen(16)
    srv.settimeout(15)
    try:
        while True:
            try:
                conn, _ = srv.accept()
            except socket.timeout:
                if time.time() - last[0] > IDLE and jobs.empty():
                    break
                continue
            threading.Thread(target=handle, args=(conn,), daemon=True).start()
    finally:
        srv.close()
        try:
            os.remove(SOCK)
        except OSError:
            pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
