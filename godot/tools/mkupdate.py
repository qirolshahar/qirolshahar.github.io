#!/usr/bin/env python3
"""v165: what the game needs to bring itself up to date (scripts/updater.gd reads it).

Every file inside a game pack carries its MD5. This tool reads the pack of the new build, compares it with the list of the
last published build and writes
  QirolShahar-Yangi-PLATFORM-N.bin   the files that changed, each gzipped where that helps, one after the other
  QirolShahar-Yangi-PLATFORM-N.idx   the list of all files of build N: md5, size and, for what was changed since updates
                                     began, in which .bin it lies (gzipped JSON)
  QirolShahar-Yangi-PLATFORM.json    the small file every game asks for at its start: the newest build and its list
The game compares the list with its own pack and fetches only what it lacks, from whichever build it comes.

usage: python3 -I tools/mkupdate.py GAME PLATFORM N OUT_DIR NEWS_FILE [LAST.json LAST.idx] [--data FILE]
       GAME: a .pck, or a program with one inside; --data: the phone's game data on the release
       python3 -I tools/mkupdate.py --stamp PROJECT PLATFORM N COMMIT       writes versiya.json into the project
"""
import gzip
import hashlib
import json
import os
import struct
import sys


def news(path):
    lines = [x.strip() for x in open(path, encoding="utf-8").read().splitlines() if x.strip()]
    return lines[0], lines[1:]


def listing(path):
    f = open(path, "rb")
    start = 0
    if f.read(4) != b"GDPC":
        f.seek(-12, 2)
        size, magic = struct.unpack("<Q4s", f.read(12))
        assert magic == b"GDPC", "no game pack in " + path
        start = f.seek(0, 2) - 12 - size
        f.seek(start)
        assert f.read(4) == b"GDPC"
    version, _, _, _, flags = struct.unpack("<5I", f.read(20))
    assert version == 2 and not flags & 1, (version, flags)
    base = struct.unpack("<Q", f.read(8))[0] + (start if flags & 2 else 0)
    f.read(64)
    out = {}
    for _ in range(struct.unpack("<I", f.read(4))[0]):
        name = f.read(struct.unpack("<I", f.read(4))[0]).rstrip(b"\0").decode()
        off, size, md5, fl = struct.unpack("<QQ16sI", f.read(36))
        assert fl == 0, (name, fl)
        out[name] = (base + off, size, md5.hex())
    return f, out


def main():
    a = sys.argv[1:]
    if a[0] == "--stamp":
        name, lines = news(os.path.join(a[1], "YANGILIK.txt"))
        with open(os.path.join(a[1], "versiya.json"), "w", encoding="utf-8") as f:
            json.dump({"n": int(a[3]), "platform": a[2], "name": name, "commit": a[4][:7]}, f)
        print("STAMP", name, a[2], a[3])
        return
    data = None
    if "--data" in a:
        i = a.index("--data")
        data = a[i + 1]
        del a[i:i + 2]
    game, platform, n, out, text = a[0], a[1], int(a[2]), a[3], a[4]
    f, files = listing(game)
    last = {"n": 0, "files": {}, "packs": []}
    if len(a) > 6:
        last = json.loads(gzip.decompress(open(a[6], "rb").read()))
        assert last["n"] == json.load(open(a[5], encoding="utf-8"))["n"] < n, "the last build is not older"
    first = not last["files"]
    packs = last["packs"]
    for v in last["files"].values():
        if len(v) > 2:
            v[2] = packs[v[2]]
    where = {v[0]: v[2:] for v in last["files"].values() if len(v) > 2}
    me = "QirolShahar-Yangi-%s-%d.bin" % (platform, n)
    os.makedirs(out, exist_ok=True)
    index = {}
    changed = raw = 0
    pack = open(os.path.join(out, me), "wb")
    for name in sorted(files):
        off, size, md5 = files[name]
        old = last["files"].get(name)
        if first or (old and old[0] == md5):
            index[name] = old or [md5, size]
            continue
        if md5 not in where:
            f.seek(off)
            b = f.read(size)
            assert hashlib.md5(b).hexdigest() == md5, name
            z = gzip.compress(b, 6, mtime=0) if size > 256 else b
            how = 1 if len(z) < size * 0.95 else 0
            b = z if how else b
            where[md5] = [me, pack.tell(), len(b), how]
            pack.write(b)
        changed += 1
        raw += size
        index[name] = [md5, size] + where[md5]
    size = pack.tell()
    pack.close()
    # packs as numbers; those nothing lies in any more are left out (and may go from the release)
    used = sorted({v[2] for v in index.values() if len(v) > 2})
    index = {k: v[:2] + [used.index(v[2])] + v[3:] if len(v) > 2 else v for k, v in index.items()}
    if me not in used:
        os.remove(os.path.join(out, me))
    idx = gzip.compress(json.dumps({"n": n, "packs": used, "files": index}, separators=(",", ":")).encode(), 9, mtime=0)
    idxname = me[:-3] + "idx"
    open(os.path.join(out, idxname), "wb").write(idx)
    name, lines = news(text)
    head = {"n": n, "name": name, "news": lines[:3], "index": idxname, "index_size": len(idx),
            "index_md5": hashlib.md5(idx).hexdigest(), "needs": 1}
    if data:
        head["data"] = {"file": os.path.basename(data), "size": os.path.getsize(data)}
    with open(os.path.join(out, "QirolShahar-Yangi-%s.json" % platform), "w", encoding="utf-8") as g:
        json.dump(head, g, ensure_ascii=False)
    print("UPDATE %s %d: %d files, %d changed (%.1f MB), to fetch %.1f MB, packs in use %d, list %d KB"
          % (platform, n, len(index), changed, raw / 1e6, size / 1e6, len(used), len(idx) // 1024))
    print("PACKS", " ".join(used))


if __name__ == "__main__":
    main()
