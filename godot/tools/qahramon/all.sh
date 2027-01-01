#!/bin/bash
# rebuild everything of the man, from the form to the parts
cd /tmp/claude-0/s/512271166213/scratchpad/hum; PY="../bl/venv/bin/python -W ignore"
for f in ${@:-shape skel head jeans tank vestout skin}; do $PY py/$f.py > out/$f.log 2>&1 || { echo "FAILED $f"; tail -n 6 out/$f.log; exit 1; }; done; echo built
