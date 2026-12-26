# How the city of Samarkand is made

These scripts run in Blender as a Python module (bpy) and in plain Python, not in the game. `map-data.tar.xz` holds the
OpenStreetMap extract (© OpenStreetMap contributors, ODbL 1.0) and the heights they start from.

1. `layout.py`, `city.py`, `streets.py`, `lots.py`, `facades.py`, `trees.py`, `signs.py`, `look.py`: the city's plan and its shapes.
2. `light.py`, `bake.py`, `sunmask.py`, `wallsun.py`, `lamps.py`: the light worked out beforehand.
3. `gamedata.py`, `props.py`, `gtree.py`, `gtex.py`, `netfix.py`: the files for the game.
4. The scanned monuments: `gscan.py`, `gclean.py`, `gfloor.py`, `gveg.py` (their trees), `gmend.py`, `gdark.py` (holes closed, black rims paved), `low.py` (the
   unseen floor); `gbakebibi.py`, `grelit.py`: Bibixonim's light once more without the gallery that stood in its portal.
   Afterwards: `gopen.py` (that gallery taken away), `gpine.py` (pines), `rails.py` (railings), `gprune.py` (crowns cut above
   the street), `gsheet.py` (the twigs' and the far trees' pictures).
   `gtwig.py` makes those twigs from photographs of single leaves.
5. The houses' street sides: `phget.py` (surfaces), `facades.py` + `fmesh.py` (44 fronts, pictured in Blender), `refront.py` (which house gets which:
   `layout2.json full.pkl full_r.pkl`), `export.py` (`WORK full_r.pkl WORK/light WORK/game/bin`), `gopen.py` (`layout2.json WORK/game`, once
   after every export), `gtex.py` (the pictures `front`, `frontn`, `mask`).
6. `gpark.py` (`layout2.json full.pkl net.json net.json`): where cars stand along the kerbs and in the car parks.
7. `godot --headless --path godot -s tools/samarkand/build.gd -- WORK/game models/samarkand/ city,scan,net,tree,props`

Paths inside the scripts are those of the machine they were written on. Textures come from Poly Haven, the scans from
Sketchfab (see `assets/ASSET-CREDITS.md`).
