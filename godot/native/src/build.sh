#!/bin/bash
# build.sh [bench] [linux] [windows]: the crash solver. "bench" makes ./rig, a test bench without the game; "linux" and
# "windows" make the game's libraries and pack them into ../qirol_crash_*.dat (the game unpacks and loads them itself).
# Needs g++ 13 for Linux; for Windows zig (ziglang from pip will do), whose path goes into $ZIG.
cd "$(dirname "$0")"; mkdir -p obj/w obj/l obj/b
SRC="body contact world meet bind api"; ZIG=${ZIG:-zig}
F="$X -O3 -ffast-math -fno-finite-math-only -std=c++17 -Wall -Wno-misleading-indentation -Wno-unused-function"
bench() { rm -f obj/b/*.o; for f in body contact world meet rig; do g++ $F -march=x86-64-v2 -c $f.cpp -o obj/b/$f.o & done; wait; g++ -O3 obj/b/*.o -o rig -lpthread; }
linux() { rm -f obj/l/*.o; for f in $SRC; do g++ $F -fvisibility=hidden -march=x86-64-v2 -fPIC -c $f.cpp -o obj/l/$f.o & done; wait
	g++ -shared -O3 -static-libstdc++ -static-libgcc -Wl,--exclude-libs,ALL -s $(for f in $SRC; do echo obj/l/$f.o; done) -o obj/qirol_crash.so -lpthread && pack obj/qirol_crash.so linux; }
windows() { rm -f obj/w/*.obj; for f in $SRC; do $ZIG c++ -target x86_64-windows-gnu -mcpu=x86_64_v2 $F -fvisibility=hidden -c $f.cpp -o obj/w/$f.obj & done; wait
	$ZIG c++ -target x86_64-windows-gnu -mcpu=x86_64_v2 -shared -O3 -s $(for f in $SRC; do echo obj/w/$f.obj; done) -o obj/qirol_crash.dll && pack obj/qirol_crash.dll windows; }
pack() { python3 -c "
import gzip,sys
d=gzip.compress(open(sys.argv[1],'rb').read(),9,mtime=0); open('../qirol_crash_'+sys.argv[2]+'.dat','wb').write(d); print(sys.argv[2],len(d))" $1 $2; }
for t in ${@:-linux windows}; do $t & done; wait
