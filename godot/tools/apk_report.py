#!/usr/bin/env python3
"""v122: a short look inside the exported APK: size, entries, native code per ABI, what takes the room, and that
every stored (uncompressed) entry is 4-byte aligned, as Android requires."""
import collections
import struct
import sys
import zipfile

p = sys.argv[1]
z = zipfile.ZipFile(p)
inf = z.infolist()
size = sum(i.compress_size for i in inf)
print("APK entries=%d packed=%.0f MB unpacked=%.0f MB" % (len(inf), size / 1e6, sum(i.file_size for i in inf) / 1e6))
abis = sorted({i.filename.split("/")[1] for i in inf if i.filename.startswith("lib/")})
print("APK native code for:", ", ".join(abis))
kinds = collections.Counter()
for i in inf:
    n = i.filename
    kinds[n.rsplit(".", 1)[-1] if "." in n.rsplit("/", 1)[-1] else "-"] += i.compress_size
print("APK room:", ", ".join("%s %d MB" % (k, v // 1000000) for k, v in kinds.most_common(6)))
bad = 0
with open(p, "rb") as f:
    for i in inf:
        if i.compress_type != 0:
            continue
        f.seek(i.header_offset)
        h = f.read(30)
        n, e = struct.unpack("<HH", h[26:30])
        if (i.header_offset + 30 + n + e) % 4:
            bad += 1
print("APK unaligned stored entries:", bad)
sys.exit(1 if bad or "arm64-v8a" not in abis else 0)
