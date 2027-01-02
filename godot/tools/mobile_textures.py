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
## close-up detail matters less on a phone screen than memory does (a Galaxy A23 has 4 GB for everything):
## cars, people and street props get half of that
SMALL = ("assets/vehicles/", "assets/people/", "assets/people_sd/", "assets/props/", "lab/", "assets/decals/")
## v136: the player's own hero is seen up close behind the camera all game: his skin and tattoos keep 2048 px
## (two textures, about 6 MB compressed), or the tattoos smear
HERO = ("assets/people/qahramon_",)
## v166: the sunlight on the ground and on the walls is a picture of the whole town: at 1024 px a shadow was 2.5 m to the dot
LIGHT = ("l_sun.webp.import", "l_wall.webp.import", "l_edge.png.import")
## v168: these are not pictures but measures (how thick a cloud is, where a mountain ends): squeezed, they showed squares in the sky.
## They stay as they are, at most so wide
EXACT = {"models/samarkand/clouds.webp.import": 2048, "textures/env/range.webp.import": 4096, "models/samarkand/noise.webp.import": 512}
scenes = 0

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
        if 'importer="scene"' in text:
            # the phone draws no sun shadows by default: no second copy of every mesh just for them
            new = re.sub(r"^meshes/create_shadow_meshes=true$", "meshes/create_shadow_meshes=false", text, flags=re.M)
            if new != text:
                with open(path, "w", encoding="utf-8") as f:
                    f.write(new)
                scenes += 1
            continue
        if 'importer="texture"' not in text:
            continue
        seen += 1
        lim = LIMIT * 2 if rel.startswith(HERO) or name in LIGHT else (LIMIT // 2 if rel.startswith(SMALL) else LIMIT)
        lim = EXACT.get(rel, lim)
        new = text if rel in EXACT else re.sub(r"^compress/mode=0$", "compress/mode=2", text, flags=re.M)
        new = re.sub(r"^process/size_limit=\d+$", "process/size_limit=%d" % lim, new, flags=re.M)
        if "process/size_limit=" not in new:
            new = new.replace("[params]\n", "[params]\n\nprocess/size_limit=%d\n" % lim, 1)
        if new != text:
            with open(path, "w", encoding="utf-8") as f:
                f.write(new)
            changed += 1

assert all(os.path.exists(os.path.join(root, e)) for e in EXACT), "a picture that is to stay exact is gone"
print("MOBILE TEXTURES %d of %d textures set to GPU-compressed, at most %d px (%d for cars, people, props); %d scenes "
      "without shadow meshes" % (changed, seen, LIMIT, LIMIT // 2, scenes))
