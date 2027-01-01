# the whole chain: streets and houses -> what the game loads
S=/tmp/claude-0/s/512271166213/scratchpad; D0=$(dirname "$(realpath "$0")"); cd $S/outer; P="$S/bl/venv/bin/python -W ignore"; set -e -o pipefail; cp "$D0"/*.py .
[ "$1" = plan ] && $P plan.py raw.pkl plan0.pkl | tail -n 3
$P fit.py plan0.pkl plan.pkl | tail -n 1
$P mesh.py plan.pkl m | tee mesh.log | tail -n 1 | cut -c1-200
$P ground.py plan.pkl m | tail -n 2 & g=$!; $P netout.py plan.pkl net.json m/net.json | tail -n 2 & n=$!; wait $g; wait $n          # (one that fails stops the chain)
$P poles.py plan.pkl m; $P light.py plan.pkl m $S/chm/chm.npz | tail -n 2
M=/home/user/oyin/godot/models/samarkand; $P pack.py m plan.pkl $M/outer.dat & /tmp/claude-0/s/512271166213/scratchpad/bl/venv/bin/python webp.py m/outer_light.png $M/outer_light.webp & $S/bl/venv/bin/python webp.py m/outer_soft.png $M/outer_soft.webp & $P outmap3.py plan.pkl $M/outmap.webp & wait
ls -la $M/outer.dat $M/outer_light.webp | awk '{print $5,$9}'; echo CHAIN DONE
