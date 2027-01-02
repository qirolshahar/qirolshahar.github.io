#!/usr/bin/env python3
"""v165: does an installed game really renew itself? Makes an update for it here (a new number, a new file of 20 MB and one
changed file), serves it as the release page does (a redirect, then ranges; every third connection is cut half way), starts
the game twice and reads its log: the first start must fetch and install the update, the second must come up as the new game.

usage: python3 -I tools/update_trial.py GAME WORK_DIR          GAME: the exported program
"""
import gzip
import hashlib
import http.server
import json
import os
import random
import re
import subprocess
import sys
import threading
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mkupdate import listing  # noqa: E402

game, work = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
os.makedirs(work, exist_ok=True)
f, files = listing(game)


def read(name):
    f.seek(files[name][0])
    return f.read(files[name][1])


if "versiya.json" not in files:
    print("UPDATETRIAL this build is older than the updates: nothing to try")
    sys.exit(0)
me = json.loads(read("versiya.json"))
n = me["n"] + 1000000
index = {k: [v[2], v[1]] for k, v in files.items()}
pack = b""
md = lambda b: hashlib.md5(b).hexdigest()
some = next(k for k in sorted(files, key=lambda k: (not k.endswith(".json"), k)) if k != "versiya.json" and not k.startswith("."))
for name, b in (("versiya.json", json.dumps(dict(me, n=n, name="sinov")).encode()), ("yangi_sinov.dat", random.Random(1).randbytes(20 << 20)),
                (some, read(some) + b"\n")):
    z = gzip.compress(b, 6, mtime=0)
    index[name] = [md(b), len(b), 0, len(pack), len(z), 1]
    pack += z
idx = gzip.compress(json.dumps({"n": n, "packs": ["QirolShahar-Yangi-sinov-1.bin"], "files": index}).encode())
head = {"n": n, "name": "sinov", "news": ["Sinov."], "index": "sinov.idx", "index_size": len(idx), "index_md5": md(idx), "needs": 1}
have = {"QirolShahar-Yangi-%s.json" % me["platform"]: json.dumps(head).encode(), "sinov.idx": idx, "QirolShahar-Yangi-sinov-1.bin": pack}
count = [0, 0]


class H(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        pass

    def do_GET(self):
        name = self.path.split("/")[-1]
        b = have.get(name)
        if not self.path.startswith("/r/") or b is None:
            self.send_response(302 if b else 404)
            self.send_header("Location", "/r/" + name)
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        m = re.match(r"bytes=(\d+)-(\d+)", self.headers.get("Range") or "")
        self.send_response(206 if m else 200)
        b = b[int(m[1]):int(m[2]) + 1] if m else b
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        if m:
            count[0] += 1
            if count[0] % 3 == 2:
                count[1] += 1
                self.wfile.write(b[:len(b) // 2])
                self.close_connection = True
                return
        self.wfile.write(b)


srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
threading.Thread(target=srv.serve_forever, daemon=True).start()
url = "http://127.0.0.1:%d/" % srv.server_address[1]
logs = []
for i in (1, 2):
    log = os.path.join(work, "trial%d.log" % i)
    if os.path.exists(log):
        os.remove(log)
    p = subprocess.Popen([game, "--headless", "--log-file", log, "--", "--yangi=" + url], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    t0 = time.time()
    t = ""
    while time.time() - t0 < 300 and p.poll() is None:
        time.sleep(1)
        t = open(log, encoding="utf-8", errors="replace").read() if os.path.exists(log) else ""
        if "STARTUP" in t or "SCRIPT ERROR" in t:          # the city stands
            time.sleep(3)
            break
    print("start", i, "after", int(time.time() - t0), "s", "exit %s" % p.returncode if p.poll() is not None else "the city stands")
    if p.poll() is None:
        p.kill()
    p.wait()
    t = open(log, encoding="utf-8", errors="replace").read()
    logs.append(t)
    print("\n".join("   " + x for x in t.splitlines() if re.search(r"^(BOOT|UPDATE)|SCRIPT ERROR|STARTUP", x)))
ok = "UPDATE done" in logs[0] and "BOOT update yangi-" in logs[1] and "UPDATE here=%d newest=%d" % (n, n) in logs[1] \
    and not any("SCRIPT ERROR" in x for x in logs)
print("UPDATETRIAL ok=%s (%d pieces asked for, %d cut half way)" % (ok, *count))
sys.exit(0 if ok else 1)
