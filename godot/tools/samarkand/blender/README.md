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

### The streets that join it (v139)

Kurchatov, Alisher Navoiy, Gagarin, Shota Rustaveli, Laxutiy and Ogahiy streets lie on the same sheet; the sheet is a street wide along each of them, with
the blocks between left out as "pockets" (holes of the outline). The station road itself is kept to the centimetre:

- `areaw.py` widens the outline (`out/area.json`: `area`, `holes`), `splice.py layout|bld|land` puts the old houses, trees and heights back unchanged after
  each of `layout.py`, `mapw_bld.py`, `mapw_land.py`.
- Every house along these streets and along the station road got the look it has in street photographs (reference only, none is in the game):
  `sheet.py` puts numbers over the fronts, a person writes `number look storeys colour kind` into `labels.txt`, `looks.py` reads it. `cmp.py` shows
  photograph and game from the same spot. The middle of Navoiy, Laxutiy and Ogahiy have no photographs: map data and the neighbours decide there.
- Kurchatov street leaves the town at x -1199 to -1059: `mergew.py` ties it to the town's own edges, `seamn.py` and `bendin.py` know both openings,
  and `bendin.py` hands `bend.gd` the outline with its pockets as one ring.

### Houses one could live in, trees that are there (v139, all sheets)

What the open map lacks is put in by rule, and the rules come from street photographs and views from above (looked at, never copied):

- `infill.py`, `infcity.py`: in the old quarters wall stands by wall along every lane. Every street of such a quarter is closed with houses, each with its gate
  and a court behind; the added ones are raised by the same rules as the mapped ones. `planmap.py` draws the plan to check it. `parks.py`: what is open ground.
- `chm.py`, `treesat.py`: trees stand where the measured map of canopy heights has one, no others (about 7 600 in place of 28 000), never before a front or over
  the lanes; the boulevard keeps its planes. The same script fences parks and schools. `gtwig.py`: twigs with small leaves; `gprune.py`: crowns begin over people and cars.
- `facades.py`, `gtex.py`: 64 fronts, their glass and a mask of what is glass; `panes.py`: which window a point of a front belongs to, the finished rooms of the
  game (`--panes=DIR` takes their pictures) and what glass mirrors. `shaders/sam_house.gdshaderinc` puts curtains, rooms, goods, dust and rain marks on them.
- `small.py`: water tanks, dishes, aerials, chimneys on roofs, park fences, the stalls of Siyob bazaar (`bazaar.py` where, `bazpave.py` its paving, `bazget.py` and
  `bazpic.py` its fruit). `thingshade.py`: their shade on the ground, once after `bake.py`.
- `drive.py`: a driver's views for `--shots`.

Order for all three sheets: `bakeall.sh` (light, about 3 hours), `thingshade.py`, `light.py` for each, `seam.py`, `seamn.py`, `packw.py cut`; `placeall.sh` (trees, things),
`placetown.sh` (houses, street net, building of all `.res`), last `mapimg.py`.

Paths inside the scripts are those of the machine they were written on. Textures come from Poly Haven, the scans from
Sketchfab (see `assets/ASSET-CREDITS.md`).

## v146: the strip up to the railway

The strip now reaches z -4340: Daxbet street, the bridge over the canal, Motrid street with its bridge over the railway and the lanes on the ground
beside it. `north/build.sh` builds it (`over.py` the raised bridge, `rail.py` the railway below it, `under.py`, `sitew.py` the canal, `mergew.py` the
junction with the town's Daxbet street), `north/light.sh` works out its light, `north/finish.sh` turns light and shapes into the game's files.
`../../../tools/shirin/cut_spur.py` and `meet_strip.py` shorten the road to Shirin to where the strip now ends.

`north/grass.py` writes `models/samarkand3/grass.dat`: every square metre of lawn (and of yards near the streets) with its height, slope and shape, for the
blades of grass that `scripts/city_grass.gd` lets grow round the eye on the higher graphics levels; `../../shirin_lawn.gd` hands it Shirin's lawns.
`north/lattice.py` draws the lattice of the bridge's fences.

Two things to do again whenever the streets get new numbers (`north/gamew.sh` runs them): `north/bridgenet.py` keeps the bridge clear of the streets on the
ground below it, and `lanefix.py` moves lanes off the kerb in the middle. The latter reads what the game itself measured: empty `LANE.log`, run
`HILL="57,-2500,12,-2724" godot --headless --path . -- --hilltest`, and put its `LANEROOM` lines there (`HILL_TRACE=1` prints the car's way step by step).

## v147: the great streets as they are photographed

`labels147.txt` says for 407 houses of the great streets what stands there: look, storeys, colour of the wall, colour of the gate, shop or not, colour of the
roof. It was read house by house from street photographs (looked at, never copied); `labels147.json` tells which house of the open map each key is.

- `facades.py`: seven new fronts (`pnl_a` a plastered wall in fields between pilasters, `pgw` `pgb` `pgg` its white, carved and grey gate, `shu_a` roller shutters,
  `alu_a` a shop behind aluminium panels, `scr_a` the pierced metal screens) in the places of seven that hardly any house had; the yellow brick is lighter.
- `reface.py` gives the houses in the finished `full.pkl` their storeys, fronts, gates, colours and roofs; houses beside them that no picture shows follow their
  neighbours. It runs once on every sheet (on `samarkand2` without labels, only to move the pictures). `screens.py` then sets the screens beside the road to the
  station (strip only), `doorway.py` paves the ways to the new gates.
- Heights change, so the light of the sheets has to be worked out again: `walluv.py`, `SHEETS="sam4 sam" bakeall.sh`, `lightin.sh`, `north/finish.sh`.

`-- --tour=` (see `tools/film_tour.gd`) drives and walks the game's own camera along a list of shots for films about the city.

## Nothing passes through anything (v147)

Posts, barriers, rails, the bridge railings, signs, benches, people and parked cars are solid for the hero and for every
car. Signs, railings and benches give way to a fast car and fly (`City.FURNITURE`); lamp posts and concrete stop it.
People who are bumped stumble or fall and get up again (`scripts/jostle.gd`). The checks are in `tools/bumptest.gd`:

- `godot --headless --path godot -- --bumptest`: cars and the hero run into one of each kind of thing
- with `LANES=all`: a car's body along every lane of every street
- with `TURNS=1`: a car's body round every corner the traffic may take
- with `FLOW=1`: the real traffic watched at eight places

The streets are put right from the results by `laneclear.py`, `bridgeside.py`, `turnclear.py` and `postcut.py`.

## Colours of their own (v147)

- `hues.py W FULL.PKL AERIAL`: every pitched and flat roof takes the colour which a picture from above shows at that very place (only the number is taken;
  the picture itself is never copied; how far it lies off the map is found by itself, cell by cell). Houses which no street photograph shows are painted as
  the quarters of the town are: lime white, clay, ochre, blue wash, brick. `D['free']` says which ones and what frames their windows have.
- `trim.py -- PH OUT names`, then `gtex.py W OUT trim OUT`: `trim.webp`, one layer for each front: red = no wall (pipes, plinths, signs), green = doors and
  gates, blue = window frames. `sam_house.gdshaderinc` paints only the wall with the paint of the house; doors and frames of `free` houses get their own.
- a paint is stored as c/1.5 in 63 steps (so that the near shape and the far picture of a house agree to the last bit) and as the eye sees it: the shaders
  turn it into light (`pow 2.2`) before they multiply. A roof's colour is stored as sqrt(c)/2.
- `floaters.py FULL.PKL do`: crowns of gables that hung in the air over houses which `reface.py` had made lower.

## Sharp house fronts again (v148)
`front.webp` and `mask.webp` keep glass and shadow bearings in their fourth channel, not transparency. Saved without
`exact=True` WebP throws away the colour wherever that channel is 0: v147 went out with blurred, streaky walls.
Every such picture goes through `towebp.py`, which reads its own result back and fails when it differs.

## Inner streets, small things, trodden ground (v149)
Order: `mahalla.py` → `bare.py … fix` → `placetown.sh` → `edgein.sh` and `lifein.sh` → `--import`. `lifein.sh` reads the ids of `city.bin`, so it is
run again whenever the fronts change.

- `mahalla.py FULL.PKL`: houses which no street photograph shows get the fronts of a mahalla (long walls, one gate, a door, few windows); every front that
  somebody can see from near gets its real depth; bare walls that look at a park or an open place get windows. Heights, walls and roofs stay, so the
  baked light stays right. A plan carries `D['mahalla']` = 2 when it has been through it: start from the plan before it to run it anew.
- `bare.py FULL.PKL [fix]`: fronts marked "near as a shape" which have none would be holes; `fix` gives them their picture back.
- `edges.py` → `l_edge.png`: how far it is to the edge of the concrete strip along walls and gates (64 steps a metre, 128 = the edge), and how trodden
  the verge is. Lossless on purpose: packed in blocks, the edges turn into waves.
- `life.py` → `life.res` (`build.gd life`): yellow gas pipes on their posts, gutters and downpipes, number plates, benches, vine trellises, ditches with
  their slabs, wires from the poles to the houses; its light is worked out from the baked maps beside it. Drawn by `sam_life.gdshader`, near by only.

## v150: the sun goes its way

The light baked in Blender belongs to one place of the sun, where it stands at 9:35 on a day in March or September. At other hours `scripts/sunway.gd`
works the shade out anew from how high everything stands, and all materials of the city look into its sheet (`day_air`, `day_ground`, `past_houses`,
`of_sixteen` in `sam_air.gdshaderinc`; `turned` says how much of it holds).

After every change of the plan (houses, walls, trees), one after another, each needs the whole machine for a while:

- `blender/tops.py -- WORK full.pkl OUT.npz` for each of the three sheets (`sam`, `sam2`, `sam4`): the top of everything every half metre, seen straight
  from above in the very scene of the bake, and what of it is leaves. 2, 6 and 13 minutes.
- `ground.gd -- DIR`: the land every 8 m, the underpasses' floors, the houses outside (`ground.f32`, `under.f32`, `outside.f32`).
- `blender/heights.py DIR SHIRIN OUT` → `models/samarkand/heights.dat`: squares of 128 m at 0.5 m, the whole country at 2.5 m, the land. A height is a
  byte: 0.3 m each, 34 is the land, above 48 m 3.5 m each.
- `--suntest`: a day without jumps, no flash when the sheet is laid anew under a moving eye, and what it costs.

`HOUR=17.3 TIME=auto` sets the hour for pictures.

## Parks and the ground (v151)

Order after the plan: `mahalla.py` → `bare.py … fix` → `relawn.py` for each of the three sheets → `young.py` for each → `slabs.py` → `placetown.sh` → `placeall.sh` →
`edgein.sh`, `lifein.sh` → import → `bakeground.sh` (only the ground's light) → `groundin.sh` (light, heights for the moving sun, import, checks).

- `relawn.py WORK`: big pavings of the open map that are lawns with walks in reality are cut into both, out of the very triangles that lie there; a stone
  kerb goes round every lawn.
- `young.py`: young trees of parks and lawns, where the picture from above shows them (looked at only for their places).
- `slabs.py`: squares of grey concrete slabs become a kind of their own beside the warm tiles.
- The evening sky follows the clouds evenly (`DayNight._sky_cols`): `--suntest` found that it turned pink at a stroke whenever clouds gathered.

## v154: light in the shade, windows in the walls one can see

- `shaders/sam_air.gdshaderinc`: `corner()` and `thrown()` are the light every shader of the town puts into its shade. Before, the darkest yards had a
  hundredth of the light of the sunlit street (a tenth to a fifteenth in reality) and the picture's contrast made them black.
- `mahalla.py FULL.PKL walls` (once, after the plan is ready; `mahalla` becomes 3): walls that can be seen from streets, parks or yards get windows, only few
  stay bare. Plan, heights, roofs and their light stay. Then `bare.py … fix`, `placetown.sh`, `edgein.sh`, `lifein.sh`, `--import`.

## v156: what was still wrong

- **Cars in the air.** 454 parking places lay beyond the city's border wall, where the ground's height is not known yet while the city is built; their cars hung up to 30 m over the quarters there. `City._places` keeps only places inside.
- **People's shade.** The hero's follows his arms and legs (`CityShade._hero`, `bones` in `sam_shade.gdshader`), everybody else's has shoulders, arms and a neck.
- **Shirin.** Bushes stand on the ground; the lawn by the river ends in an earthen bank.
- **The camera** foresees turns, steps and stairs, and looks past thin poles.
- **Windows down in the earth.** On a slope the back of a house stands in the hill; 3820 pieces of front had their windows there. `sunk.py full.pkl layout2.json fix` (after `bare.py`) makes plain wall of them in all three plans, and windows of the 4396 doors and gates that hung in the air where the ground falls away. Then `placetown.sh`, `edgein.sh`, `lifein.sh`.

## v157: the city does not end

No street ends at a gate or a fence any more. The three sheets are the part built by hand; round them, and up to Shirin, stands the rest of the real city
(`outer/`, `scripts/quarters.gd`, `models/samarkand/outer.dat`, `outer_light.webp`, `outer_soft.webp`, `outmap.webp`), 760 m beyond the sheets and 620 m
to both sides of the road to Shirin. What lies further out is left open country.

- `outer/`: `get.sh` fetches the open map (OpenStreetMap) and Microsoft's building footprints, `read.py` -> `raw.pkl`, then `all.sh plan`: `plan.py` (streets with their widths, every
  footprint, storeys; `towers.py`: 28 new blocks of flats no map has yet, measured from above), `mesh.py` (houses, yard walls), `ground.py` (asphalt, kerbs, yards, water, rails,
  paint; one drives on the same triangles), `netout.py` (the net for traffic, hung on to the city's own), `poles.py`, `light.py` (crowns where the height of all that grows has one;
  sun, sky and lamps), `pack.py` (one file, 400 m squares), `webp.py`, `outmap3.py` (big map and minimap).
- `quarters.gd` reads squares as one comes near, draws far ones plain, and after a jump waits for the near ones.
- `big/`: real buildings where the sheets had small invented houses or nothing. `find.py` lists footprints hardly covered by houses of the plan (`cand.pkl`, `one.pkl`),
  `verdicts.json` says what each of them is (looked at one by one in the picture from above) and which mapped houses had too few storeys.
  `raise.py SHEET` (once, on the finished plan; `raised` in it says so) puts them up.
- **No house where there is none.** Half of the houses invented for v138 to fill the blocks stood where the real place has trees, a yard or parked cars. `shift.py` measures how the
  picture from above lies off the map (about 3 m), `empty.py` how much of a real roof and of green lies under each of them, `raise.py SHEET clear` takes 6800 of them away, puts
  3000 real footprints (small ones too) and the real trees (measured crowns) in their place, and closes the gap with a yard wall only where both neighbours stand on the street.
  `greens.py SHEET` adds the trees that show in the picture but are too low or too new for the measured crowns; `raise.py SHEET front` takes yard walls away that stand before a large
  building. Then `roofhue.py full.pkl`, `again.py full.pkl`, `mahalla.py full.pkl walls`, `bare.py … fix`, `sunk.py … fix`; `step.sh trial` builds it all with an even light for a first look;
  at last the light anew: `bakeall.sh`, `lightin.sh`, `groundin.sh`. `mapbig.py` draws the houses into the small map. `after.py "x,z …" R` draws mapped, kept and added houses over the picture.
- **Nothing in the way.** `fit.py`: houses of the outer quarters give way to those of the sheets and to every lane. `raise.py SHEET trim` cuts new houses back from the streets;
  `lanes.py` and `corner.py TURNS.log` turn what the tests found into ways that must be free, `raise.py SHEET open` clears them (also give the log's lines to `postcut.py`,
  for posts). `twice.py SHEET fix`: numbers that stand in one another. `move.py full.pkl`: shops and their rooms follow a front that was built anew. `treeway.py SHEET fix`: trees.
  After each of them `again.py … free`, `bare.py … fix`, `sunk.py … fix`, `step.sh trial`.
- **One ground.** The town and the hills were measured from two different models of the earth, up to 29 m apart along the town's northern border. `relief.py` lets the one go over into
  the other within 400 m; `under.py` keeps the hills' ground below the quarters and writes `models/shirin/land.dat` (run after `all.sh`); `seam.py` takes the exact heights of the
  sheets' edges. No street of the quarters is steeper than 15 %.
- Traffic lights and signs look for a place no car comes by, on the way or while turning (`signals.gd`, `RoadNet.in_lane`); where there is none the post is left out.
- Tests (`tools/bumptest.gd`): `CROSS=1` drives every street across the old border (obstacles, steps, holes), `OUTER=1` a car's body along every lane of the quarters,
  `LANES=1` and `TURNS=1` now cover the whole net.

## v164: gates that close something, a road to Gur-e Amir, closed ground

* `gates/`: every free-standing wall and gate must close something. `soldump.gd`/`wdump.gd` write out what the game bumps
  into and the walls one sees; `g1.py` finds the gates and how far it is to walk round each, `close.py` carries the ends on to the
  houses beside them, `round.py` and `close2.py` judge again until nothing changes (what closes nothing goes), `nofront.py`,
  `lifenear.py`, `why.py` look at single cases, `gatecut.py` + `gatecut.gd` put it into city/solid/life of all three sheets,
  `seats.py` + `seatcut.gd` take away benches that stood at walls now gone. They need `WORK` (a folder for their own files).
  A mesh made again with `add_surface_from_arrays` has to keep its CUSTOM0 format flags, or wires and pipes lose their place.
* `roadbuild.py GROUND SOLID OUT [plan.png]` lays a street by its real width on the land that is there: kerbs, pavement, lawn
  between the carriageways, zebra, lanes, dust. Under the old streets there is no land at all: it is filled first (see below). `roadbuild_things.py` moves
  lanes, paths, lamps, signs, wires and trees; `roadbuild_in.gd` puts all of it into the game. Streets so far: Bo'stonsaroy
  (to Gur-e Amir), Qo'qsaroy. `holes.py` then looks down on every 20 cm of them: anything to see, anything to stand on, the same height?
* `relight.py` and `reheight.py` correct the baked light and the heights for the moving sun only where a wall or a tree went or
  came; the old light is their input, so put the old pictures back before running them twice. `relight_trees.gd` gives the trees' real leaves.
* Asphalt: what is broader than a hand in its picture is evened out in `sam_ground.gdshader` (it looked like a leopard's skin).
* `roadbuild.py` also closes the holes left where the old street had no land below it: one smooth height field (the land's own
  height at the edges, the street's height further in), cut along one 2 m lattice so that neighbours share corners, with a dark
  sheet 12 cm lower for the hairlines. Odd ends of old paving at the edge of the new street (under 15 m²) go with it.
* `roadbuild_life.gd` (MODE=dump, then cut) and `roadbuild_life.py` take out the old street's water channels that lie on the new one.
* Slabs' rounded edges kept the picture coordinates of their old corners (stripes); `sam_ground.gdshader` lays layers 0–8 by the map's metres itself.
