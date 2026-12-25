#!/usr/bin/env python3
"""v122: phone build only (run by godot-android.yml after the first import, before a second one).

Every 3D texture is made a GPU-compressed one (ETC2 on phones) no larger than LIMIT pixels a side. Textures that
were kept lossless are otherwise unpacked to full RGBA in the phone's memory and made the APK too big to install
(v120: 1.74 GB). The menu's and loading screen's pictures (ui/, fonts) stay as they are. The PC builds never run
this: it only changes the .import files in the CI checkout.

usage: python3 -I tools/mobile_textures.py <godot project dir> [limit]
"""
import os
import re
import sys

root = sys.argv[1]
LIMIT = int(sys.argv[2]) if len(sys.argv) > 2 else 1024
KEEP = ("ui/", "fonts/")

changed = 0
seen = 0
for dirpath, dirs, files in os.walk(root):
    rel_dir = os.path.relpath(dirpath, root).replace(os.sep, "/")
    if rel_dir.startswith(".godot") or rel_dir.startswith("build") or rel_dir.startswith("tools"):
        dirs[:] = []
        continue
    for name in files:
        if not name.endswith(".import"):
            continue
        rel = (rel_dir + "/" + name) if rel_dir != "." else name
        if rel.startswith(KEEP):
            continue
        path = os.path.join(dirpath, name)
        with open(path, encoding="utf-8") as f:
            text = f.read()
        if 'importer="texture"' not in text:
            continue
        seen += 1
        new = re.sub(r"^compress/mode=0$", "compress/mode=2", text, flags=re.M)
        new = re.sub(r"^process/size_limit=\d+$", "process/size_limit=%d" % LIMIT, new, flags=re.M)
        if "process/size_limit=" not in new:
            new = new.replace("[params]\n", "[params]\n\nprocess/size_limit=%d\n" % LIMIT, 1)
        if new != text:
            with open(path, "w", encoding="utf-8") as f:
                f.write(new)
            changed += 1

print("MOBILE TEXTURES %d of %d textures set to GPU-compressed, at most %d px" % (changed, seen, LIMIT))
