# The crash-test zone

A stretch of motorway among dry hills, modelled and lit in Blender, and the machines of test 20 ("Magistral").
Light and shadow are worked out once here and stored, so a computer without a graphics card has nothing to calculate.

Order (`OUT` = a work folder, `DL` = the Poly Haven pictures named in `assets/ASSET-CREDITS.md`, `GAME` = `godot/models/zone`):

1. `road.py DL OUT` – the road's picture and its fine grain
2. `zone.py OUT` – hills, second carriageway, works, pipeline, town
3. `plants.py TWIGS OUT` – shrubs, dry grass, palms, trees
4. `bake.py OUT SKY land,road` (bpy + embreex) – light on the ground
5. `vlight.py OUT` – light on buildings, `skin.py DL OUT` – walls, roofs, signs, `sky.py SKY.hdr SKY.npy OUT` – the sky
6. `pack.py OUT GAME`, `machines.py DL MACH GAME` (bpy) – pictures and meshes for the game
7. `godot --headless --path godot -s tools/crash_zone/build.gd -- OUT/pack MACH` – `zone.res`

Checks:

- `look.gd` takes pictures from anywhere, also in the middle of a crash (see its first lines).
- `motorway_test.gd` (headless; `-- plate`, `-- hits`, `-- lay` for one part): the plate gives the speed asked for,
  hammer and crushers break the car, and the plate can be laid down in the other tests.
- `film.gd` films a drive with its sound (Godot's `--write-movie`, see its first lines).
