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
7. `godot --headless --path godot -s tools/samarkand/build.gd -- WORK/game models/samarkand/ city,signs,props,scan,net,tree,mon`

## What v129 added (in this order)

1. Ground: `map_gedtm.py` (cut of GEDTM30 and Copernicus DEM), `map_land.py` (bare ground, 1.5 times the measured relief), `map_demcmp.py` (compares).
2. Buildings: `map_ov.py`, `map_poi.py` (Overture Maps), `map_bld.py` (outlines, heights, who is in them), `site.py` (forecourts, lawns), `looks.py`
   (which kind of house, from the map and from looking at photographs), `fit.py`, `facades.py`, `refront.py`.
3. Monuments built anew: `montile.py` (tilework), `monkit.py` (portals, domes, minarets, vaults), `monbuild.py` (the five buildings), `monmesh.py`,
   `monlight.py`, `mongame.py`; `monview.py` pictures them.
   After `monbuild.py`: `monflip.py` turns the faces whose front sees no sky while their back does; after `monlight.py`: `monbury.py` lights what is
   dug into the ground as its neighbours. `undermon.py` takes the city's ground out from under the monuments, `skirt.py` lets kerbs that hang reach down.
4. Boards and screens: `ads.py` (which crossroads), `signs.py WORK full.pkl WORK/light MODELS assets/samarkand-signs/peshlavha assets/samarkand-signs/logo`
   (which name goes where), `banners.py` (the owner's banners -> `reklama/ekran_NN.jpg`), `adclear.py` (no tree in front of a screen).
   `adpics.py` drew the first set of advertisements, no longer used.
5. `zebfix.py` (crossings painted twice), then `export.py`, `gplace.py`, `gpine.py`, `rails.py` and `build.gd`.
6. Light: `bake.py` (needs 5 GB of memory, 2 hours), `wallsun.py`, `lamps.py`, then `light.py WORK/light MODELS ground,roof,wall,new`.
7. `../meet.gd`: bends the mountain road's land to the new height of the city's northern edge.

`gscan.py` and the other scripts for scans are now needed for the statue of Amir Temur only.

Paths inside the scripts are those of the machine they were written on. Textures come from Poly Haven, the scans from
Sketchfab (see `assets/ASSET-CREDITS.md`).
