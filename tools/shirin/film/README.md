# Shirin, after the project's own film

The district is built by numbers, no downloaded models. `W` is any empty working folder.

1. `python gen.py W` – `plan.py` lays the district out (metres: u across, v from the river bank, h above y −66) and
   `gen.py` turns it into sheets: far masses, mid and near fronts, ground, water, the orange walk. `roads_uv.json` (the
   streets the game draws itself: ring and bridge road) must lie in `W`; nothing is put on them. Also writes `map.png`
   (saved as `godot/models/shirin/map.webp`) and `spots.json` (parked cars).
   Two more parts belong to it: `streets.py` (lanes, crossings, zebras, the paint on the asphalt, pavements and park walks) and
   `things.py` (benches, bins, signs, bus stops); they write `life.json` (`godot/models/shirin/life.json`), which
   `scripts/shirin_life.gd` joins to the city's streets: the city's cars, people and lights then go there too.
2. `python bake.py W` – the sun's depth picture, the sky's light, trees, solids, lamps.
3. `godot --headless --path godot -s tools/shirin/build_core.gd -- W` – `godot/models/shirin/core.res`.

`strip.py` left only the bridge, the river and its banks of the older model (`shirin.glb`, `shirin_far.glb`);
`lower.py` puts the fields' land under the plateau. `names.webp` holds the 32 invented names over the shops.
In the game: `scripts/shirin.gd`, `scripts/shirin_life.gd`, `shaders/shr_*`, and
`shaders/north_deck.gdshader` for the bridge's asphalt. Python needs numpy, shapely, mapbox_earcut, numba and cv2.

## The bridge over the river (v145)

1. `python bridge_stuff.py DIR_WITH_JPGS godot/models/shirin` - the photographed materials as one sheet (`stuff.webp`, `stuffn.webp`).
2. `python bridge.py bridge_line.npz W/bridge.npz` - its whole shape from the roadway's line (`bridge_line.npz`): deck, kerbs, footways,
   railings of steel posts, ropes and a wooden rail, guard rails, barrier, piers, pylons, cables, lamps; sun and sky on every corner, and two
   pictures of light: on the deck, and on the river and land beneath. Needs numpy and embreex.
3. `python bridge_pack.py W/bridge.npz W/raw godot/models/shirin` - the pictures, the raw arrays, and the old bridge out of `shirin*.glb`.
4. `godot --headless --path godot -s tools/shirin_bridge_res.gd -- W/raw` - `bridge.res`.
5. `python river.py godot/models/shirin/shirin.glb godot/models/shirin/river.webp` - how far each place is from the water (banks, shallows).
Shaders: `shr_bridge` (all but ropes), `shr_rope`, `north_deck`, `north_shore`, and `shr_bridge.gdshaderinc` for its shade on what lies round it.
