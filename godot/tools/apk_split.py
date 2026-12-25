#!/usr/bin/env python3
"""v124: makes the small phone APK from the full one Godot exported.

Samsung phones refused the 757 MB APK as an invalid package, while 51 MB ones install. So the APK keeps the engine,
the scripts, the scenes' small files and what the loading screen shows (ui/, fonts/), and leaves out the large
imported pictures, models, sounds and data; those come from the data pack (the same export as one .pck), which
boot.gd fetches at the first start. res://data_pack.cfg tells it where. The result still has to be zip-aligned and
signed again.

usage: python3 -I tools/apk_split.py full.apk small.apk pack_url pack_size pack_file
"""
import re
import sys
import zipfile

src, dst, url, size, name = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]), sys.argv[5]
BIG = 128 * 1024
KEEP_DIRS = ("assets/ui/", "assets/fonts/")

z = zipfile.ZipFile(src)
keep_imported = set()
for i in z.infolist():
    n = i.filename
    if n.startswith(KEEP_DIRS) and n.endswith(".import"):
        text = z.read(i).decode("utf-8", "replace")
        for p in re.findall(r'"res://(\.godot/imported/[^"]+)"', text):
            keep_imported.add("assets/" + p)

out = zipfile.ZipFile(dst, "w")
kept = dropped = 0
kept_bytes = dropped_bytes = 0
for i in z.infolist():
    n = i.filename
    if n.startswith("META-INF/"):
        continue                                   # the old signature: the APK is signed again
    drop = False
    if n.startswith("assets/") and not n.startswith(KEEP_DIRS) and n not in keep_imported \
            and n != "assets/project.binary" and not n.endswith((".gdc", ".gd", ".import", ".remap", ".cfg")):
        inner = n.startswith("assets/.godot/") and not n.startswith(("assets/.godot/imported/", "assets/.godot/exported/"))
        # the engine reads the resource ids and class names at start, before the data pack is there
        drop = not inner and (n.startswith("assets/.godot/imported/") or i.file_size > BIG)
    if drop:
        dropped += 1
        dropped_bytes += i.compress_size
        continue
    data = z.read(i)
    zi = zipfile.ZipInfo(n, date_time=i.date_time)
    zi.compress_type = i.compress_type
    zi.external_attr = i.external_attr
    out.writestr(zi, data)
    kept += 1
    kept_bytes += i.compress_size
cfg = '[pack]\n\nurl="%s"\nsize=%d\nfile="%s"\n' % (url, size, name)
out.writestr(zipfile.ZipInfo("assets/data_pack.cfg"), cfg, compress_type=zipfile.ZIP_DEFLATED)
out.close()
print("SPLIT kept %d entries (%.0f MB), left %d for the data pack (%.0f MB)" % (kept, kept_bytes / 1e6, dropped,
      dropped_bytes / 1e6))
