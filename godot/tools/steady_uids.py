#!/usr/bin/env python3
"""v165: the same files from the same sources, build after build.

Godot gives every picture, model and sound that has no .import file in the repository a random id, and writes the ids of
its pictures into each model: two builds of the same game differed in some 300 MB, all of which the players would have had
to fetch as an "update". Here every such file gets its id from its own path before the import, so only what was really
changed differs. Files that already have an id keep it.

usage: python3 -I tools/steady_uids.py PROJECT      (after prep.mjs, before the import)
"""
import hashlib
import os
import re
import sys

root = sys.argv[1]
KIND = {".glb": "scene", ".jpg": "texture", ".png": "texture", ".webp": "texture", ".mp3": "mp3", ".ogg": "oggvorbisstr",
        ".wav": "wav", ".ttf": "font_data_dynamic"}


def uid(path):
    n = int.from_bytes(hashlib.sha256(("qirolshahar:" + path).encode()).digest()[:8], "big") & 0x7FFFFFFFFFFFFFFE
    s = ""
    while n:                                       # ResourceUID::id_to_text
        n, c = divmod(n, 34)
        s = (chr(97 + c) if c < 25 else chr(48 + c - 25)) + s
    return "uid://" + s


new = given = kept = 0
seen = {}
for d, dirs, files in os.walk(root):
    rel = os.path.relpath(d, root).replace(os.sep, "/")
    rel = "" if rel == "." else rel + "/"
    if os.path.exists(os.path.join(d, ".gdignore")):
        dirs[:] = []
        continue
    dirs[:] = [x for x in dirs if not x.startswith(".") and rel + x not in ("build", "tools/node_modules")]
    for f in files:
        if f.endswith((".gd", ".gdshader", ".gdshaderinc")):            # scripts keep theirs in a small file beside them
            if not os.path.exists(os.path.join(d, f + ".uid")):
                open(os.path.join(d, f + ".uid"), "w").write(uid(rel + f) + "\n")
                new += 1
            continue
        kind = KIND.get(os.path.splitext(f)[1].lower())
        if not kind:
            continue
        p = os.path.join(d, f + ".import")
        mine = uid(rel + f)
        if os.path.exists(p):
            t = open(p, encoding="utf-8").read()
            m = re.search(r'^uid="(uid://[^"]+)"', t, re.M)
            if m:
                kept += 1
                mine = m.group(1)
            else:
                t = re.sub(r"^\[remap\]\n", '[remap]\n\nuid="%s"\n' % mine, t, count=1, flags=re.M)
                open(p, "w", encoding="utf-8").write(t)
                given += 1
        else:
            # (a model whose .import does not say how its parts are named would get Godot 4.0's names)
            open(p, "w", encoding="utf-8").write('[remap]\n\nimporter="%s"\nuid="%s"\n%s' % (
                kind, mine, "\n[params]\n\ngltf/naming_version=1\n" if kind == "scene" else ""))
            new += 1
        if mine in seen:
            sys.exit("two files with one id: %s and %s" % (seen[mine], rel + f))
        seen[mine] = rel + f
print("UIDS from the path: %d new, %d added; %d kept" % (new, given, kept))
