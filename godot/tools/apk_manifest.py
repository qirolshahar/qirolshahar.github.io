#!/usr/bin/env python3
"""v169: lets the phone change its settings while the game runs.

Android closes and reopens an app's window when a setting changes which the app did not say it can take (text size,
theme colours, a screen plugged in …). Godot's engine cannot be started twice in one process: the game was gone.
Godot writes only some of the changes into the APK's manifest; this writes all of them (also those Android has no
public name for, such as new theme colours). The APK has to be zip-aligned and signed again afterwards.

usage: python3 -I tools/apk_manifest.py in.apk out.apk
"""
import struct
import sys
import zipfile

CONFIG_CHANGES = 0x0101001F      # android:configChanges
ALL = 0xFFFFFFFF


def patch(m):
    """The manifest with every android:configChanges set to everything; how many there were."""
    m = bytearray(m)
    u16 = lambda o: struct.unpack_from("<H", m, o)[0]
    u32 = lambda o: struct.unpack_from("<I", m, o)[0]
    if u16(0) != 3 or u32(4) != len(m):
        raise SystemExit("APK MANIFEST not a binary manifest")
    ids, done, p = [], 0, u16(2)
    while p < len(m):
        kind, size = u16(p), u32(p + 4)
        if size < 8:
            raise SystemExit("APK MANIFEST broken chunk")
        if kind == 0x0180:                                  # which android attribute each name is
            ids = [u32(p + 8 + 4 * i) for i in range((size - 8) // 4)]
        elif kind == 0x0102:                                # an element begins
            first, step, count = p + 16 + u16(p + 24), u16(p + 26), u16(p + 28)
            for i in range(count):
                o = first + i * step
                name = u32(o + 4)
                if name < len(ids) and ids[name] == CONFIG_CHANGES and m[o + 15] in (0x10, 0x11):
                    print("APK MANIFEST configChanges 0x%x -> 0x%x" % (u32(o + 16), ALL))
                    struct.pack_into("<I", m, o + 16, ALL)
                    done += 1
        p += size
    return bytes(m), done


src, dst = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(src) as z, zipfile.ZipFile(dst, "w") as out:
    for i in z.infolist():
        if i.filename.startswith("META-INF/") and i.filename.endswith((".SF", ".RSA", ".DSA", ".EC", "MANIFEST.MF")):
            continue                                        # the old signature
        data = z.read(i)
        if i.filename == "AndroidManifest.xml":
            data, n = patch(data)
            if n != 1:
                raise SystemExit("APK MANIFEST expected one configChanges, found %d" % n)
        zi = zipfile.ZipInfo(i.filename, date_time=i.date_time)
        zi.compress_type, zi.external_attr = i.compress_type, i.external_attr
        out.writestr(zi, data)
print("APK MANIFEST ok")
