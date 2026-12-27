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

## The southern quarter (v136): a second sheet, z 1120 to 1800

The boulevard goes on past its western turning circle: Namozgoh street under its planes, the square with the three round halls, the streets
south of it. It is a sheet of its own (`models/samarkand2`) with its own light, so the first sheet's light need not be worked out again.
Scripts in `south/` replace those of the same name above; everything else is shared.

1. `join.py` (OpenStreetMap extracts put together), then `chain.sh`: `layout.py`, `map_bld.py`, `map_land.py`, `looks.py`, `site2.py` (planes, promenade,
   square, halls, mosque), `city.py`; afterwards `zebfix.py`, `skirt.py`, `signs.py` (`BOARDH=2048`: half a sheet of boards is enough).
2. `cuta.py` cuts the first sheet at the seam (z = 1120); `gamedata.py`, `netfix.py`, `gpark.py` run once over both plans: one net of streets.
3. `bake.sh` (ground, roofs, walls, lamps), `light.py`, then `seam.py OLD NEW 1120`: near the seam the new light goes over into the old.
4. `export.py`, `gplace.py`, `gpine.py`, `rails.py`, `props.py` for the new sheet, `merge2.py` joins trees, lamps and street furniture of both.
   `calm.py NET.json x,z`: a side street too narrow for a crossroads with lights is taken out of the traffic (at -317,1508).
5. `mapimg.py NETDIR map.webp OLDMAP`: the picture for the small map.
6. `build.gd -- SOUTH/game models/samarkand2/ city,signs` and `build.gd -- JOINED models/samarkand/ city,props,net,signs`.

## The road to the station (v137): a third sheet, x -3360 to 40, z -3860 to -980

Past the northern end of the boulevard: the crossroads with Rudakiy street, which runs below it, Rudakiy street with its tram line, the second
underpass at Gagarin street, the station and its square. A sheet of its own again (`models/samarkand3`), but long and slanting: its light is cut
into pieces of 240 m, laid side by side in one picture (`packw.py`), and `patches.json` says which piece lies where. Scripts in `north/` replace
those of the same name above.

1. `map_ov.py`, `map_gedtm.py`, `join3.py`, `mapw_bld.py`, `mapw_land.py` (map, heights, houses), `layout.py`, `axes.py` (middle lines of the underpasses).
2. `chainw.sh`: `sitew.py` (underpasses, tram, station square), `under.py` (tunnels, ramps, bridges, with `own.py`), `city.py`, `fixw.py`, `zebfix.py`,
   `skirt.py`, `walluv.py`, `signs.py`; and `stationw.py` (the hall and its clock tower).
3. The hills: `oldland.py`, `newland.py`, `skins.py`, then `../bend.gd -- ORIGINALS BENT` bends the mountain's land down to the street and makes the
   coarser copies seen from afar. `townedge.py` between `newland.py` and `bend.gd`: along the town's border (z -980) the hills come down to the
   town's own height, or one sees through under them.
4. `bakew.sh` (ground, roofs, walls, lamps), `bake.py ... own` (tunnels and station), `light.py`, `seamn.py OLD NEW` (the town's houses throw
   their shade over the border), `packw.py plan`, `packw.py cut NEW`.
5. `placew.sh` (street net, trees, lamps, furniture; `mergew.py` joins them to the town's; `cutover.py GAME/bin` right after `export.py`: ground and paint past the border go, the town has its own), then `netcut.py` (nobody walks along the open cuttings),
   `stfloor.py` (the station's floor), `ownbin.py`, `mapstrip.py map.webp`.
   `lanefix.py NET.json LANE.log`: lanes that run too near a kerb move over (measured by the game: `HILL="x,z,x,z" godot --headless -- --hilltest`,
   which also drives a car along that way and feels for holes in the underpasses).
6. `build.gd -- NORTH/game models/samarkand3/ city,signs,own` and `build.gd -- JOINED models/samarkand/ props,net`.

Paths inside the scripts are those of the machine they were written on. Textures come from Poly Haven, the scans from
Sketchfab (see `assets/ASSET-CREDITS.md`).
