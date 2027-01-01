# the open map of a square (min lon, min lat, max lon, max lat), politely: one after the other
D=$1; shift
while [ $# -gt 0 ]; do n=$1; b=$2; shift 2
 [ -s $D/$n.osm ] && grep -q "</osm>" $D/$n.osm && continue
 for k in 1 2 3; do curl -s -m 100 -A "map-reader/1.0" "https://api.openstreetmap.org/api/0.6/map?bbox=$b" -o $D/$n.osm; grep -q "</osm>" $D/$n.osm && break; echo "$n try $k: $(head -c 150 $D/$n.osm)"; sleep $((k*8)); done
 echo "$n $(stat -c %s $D/$n.osm)"; sleep 1
done
