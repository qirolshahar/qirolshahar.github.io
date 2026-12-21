# Free 3D asset credits and licences

Qirol Shahar uses the following genuine, downloadable 3D assets. The models are bundled with this game; they are not remote preview images.

## Townspeople — Microsoft Rocketbox Avatar Library

- Source: [Microsoft Rocketbox Avatar Library](https://github.com/microsoft/Microsoft-Rocketbox), © 2020 Microsoft, MIT licence (full text in `assets/people/LICENSES/Rocketbox-MIT.txt`).
- Files: `assets/people/rb_*.glb` — Male_Adult_02, 03, 05, 07, 10, 14, 15, 17, Female_Adult_02, 05, 06, 07, 09, 11 the police officers Security_Male_01 (`rb_p02`, shirt recoloured light blue) and Police_Male_03 (`rb_p03`), the GAI officer (`rb_g1`, Police_Male_03 with a lime reflective vest painted on), and the special unit Police_Male_02 (`rb_s1`) and Police_Female_01 (`rb_s2`).
- Changes for the game: converted from FBX to GLB, textures resized to 1024 px WebP, the facial blendshapes trimmed to 22 (visemes and ARKit-style expressions), bones renamed to the game rig, and the Ara 3D Gen motion clips listed below retargeted onto the Rocketbox skeleton.
- Microsoft does not endorse this game.

## Motion clips — Ara 3D Gen


- Generator: [Ara 3D Gen](https://github.com/olatunde85/3d-gen), version 0.24.0 (the motion clips retargeted onto the Rocketbox people).
- Base human source data: MakeHuman, dedicated to the public domain under CC0 1.0.
- Rig and motion clips: the Ara 3D Gen source project documents its built-in motion-capture sources and clip export.
- Generated format: GLB, with a game rig and selected locomotion, shooter and emote animations.
- Generator code licence: MIT.
- Asset-use notes: Ara 3D Gen's project describes its MakeHuman-based character exports as free for commercial use. The character source data is CC0. Keep this credit file with redistributed builds.

- Required CMU acknowledgement for the bundled motion-capture clips: “The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.”

## Weapons — Glock pistol and AK-47

- Pistol: "High poly Glock 18 (no textures)" on OpenGameArt (https://opengameart.org/content/high-poly-glock-18-no-textures). Licence: CC0 1.0.
- Rifle: "High poly AK-47" on OpenGameArt (https://opengameart.org/content/high-poly-ak-47). Licence: CC0 1.0.
- Files: `assets/weapons/glock.glb`, `assets/weapons/ak47.glb`. Modified here: converted from OBJ, oriented and scaled to real size, parts split into steel / polymer / wood / magazine materials, simplified to about 6k triangles and Draco-compressed.
- The OMON side livery (`assets/decals/omon_side.webp`) was drawn for this game.

## Vehicle audio — six RPM engine loops

- Source: [OpenGameArt — racing car engine sound loops](https://opengameart.org/content/racing-car-engine-sound-loops).
- Licence: CC0 1.0 (public-domain dedication).
- Bundled files: `assets/audio/engine/loop_0.wav`, `loop_1_0.wav`, `loop_2_0.wav`, `loop_3_0.wav`, `loop_4_0.wav`, and `loop_5_0.wav`.
- Runtime: the six recorded RPM layers are crossfaded by vehicle speed and throttle, spatialized around the player, with a quieter procedural layer retained for low-frequency body and fallback.

## Desktop (Godot) engine sounds

- Source: Stunt Rally 3 (https://github.com/stuntrally/stuntrally3), folder `data/sounds/engines`, the series `v12d`, `b-v8`, `b-i6r`, `gv8`, `ct-v8`, `ds8`, `tsp`, `tsu`, `su-mid` and `su-low` (files `<series>-<n>.wav`).
- Author: CryHam. Licence: CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Recorded by the author in engine-sim (https://github.com/ange-yaghi/engine-sim) at steady rpm, then cut and equalised.
- Changes for this game (`godot/tools/import_engine.py`): each layer shifted to the game's rpm points by resampling, cut into seamless loops, and a softer off-throttle copy made with a lowpass. Output: `godot/sfx/engines/<series>/engine_on_*.wav`, `engine_off_*.wav`. Each car model uses one series (see `ENGINE_OF` in `godot/scripts/soundscape.gd`).
- The electric cars' motor (`godot/sfx/engines/ev/`) is synthesized for this game by `godot/tools/make_sfx.py`.
- Gentra preview bank (`godot/sfx/engines/recorded_i4/`): mic-recorded inline-four petrol engines used as a stand-in, **not a recording of a Gentra**. All source recordings are [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/): [Renault 19 underhood acceleration](https://freesound.org/people/lovretta/sounds/141240/) by lovretta, [2002 Mini Cooper idle](https://freesound.org/people/seth-m/sounds/269771/) by seth-m, and [190E-16V loaded](https://freesound.org/people/Chippy569/sounds/162510/) / [unloaded](https://freesound.org/people/Chippy569/sounds/162517/) dyno loops by Chippy569. Modified from the public HQ previews: downmixed, trimmed, RPM-aligned, filtered and crossfaded for looping (`godot/tools/import_recorded_i4.py`). Some coasting layers are filtered recordings from the loaded take; starter and other effects are unchanged.

- The credit is also shown in the game's pause menu.

## Runtime

- Three.js and its GLTFLoader are distributed under their own upstream licence.
- This game does not sell or claim ownership of the third-party source models.

## Photo textures (assets/tex)
- Building facades, asphalt, paving stones, grass: ambientCG (https://ambientcg.com) — Facade001, Facade018A/B, Facade019A/B, Facade020A/B, Asphalt031, PavingStones128, Grass004. License: CC0.
- Sky panorama for reflections: Poly Haven "Kloofendal 48d Partly Cloudy (Pure Sky)" (https://polyhaven.com). License: CC0.
- Leaves (LeafSet024) and bark (Bark007): ambientCG, CC0. Leaf-cluster atlas composed from it.
- Street props (assets/props): Poly Haven models painted_wooden_bench, metal_trash_can, fire_hydrant, planter_box_01, utility_box_01, exterior_aircon_unit, water_manhole_cover, trashbag, cardboard_box_01, wooden_crate_01, barrel_03, old_tyre, utility_box_02, concrete_road_barrier, outdoor_table_chair_set_01 — CC0, simplified for real-time use (512 px textures).

## Footstep sounds (assets/sfx)
- "Different steps on wood, stone, leaves, gravel and mud" by Kevin Dahl ([kdd]) on OpenGameArt (https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud). License: CC0. Trimmed, normalised and converted to mono MP3.

## GAI voice lines

- `vox/gai_*.mp3`, `vox/taxi_*.mp3`: generated with VoiceLab (voicelab.uz) Uzbek text-to-speech, voices "Akmal", "Azizbek" and "Dilzoda", model lison-v2, using the game owner's account.
- Uzbek facades (assets/tex/uz0_*, uz1_*): generated for this game with ElevenLabs image generation (Seedream), then cropped into seamless 3-bay x 2-floor tiles; night-window and normal maps derived from them.
- tex/of5_*, tex/of6_* — ambientCG Facade017 and Facade015 (https://ambientcg.com), CC0 1.0. Resized for the web.
- tex/gl0_* — glass curtain-wall facade generated with AI (ElevenLabs image), cropped to a seamless tile; night-light and normal maps derived procedurally.
- tex/gl1_*, tex/rs0_*, tex/lf0_* — teal glass tower, white-panel residential and brick loft facades generated by the game owner with ChatGPT image generation, cropped to seamless tiles here; night-light and normal maps derived procedurally.
- tex/shops_* (three shop rows combined), tex/rs1_*, gd0_*, tc0_*, bk0_*, lf1_* (facades), tex/asphalt_*, tex/pave_* — shop row, asphalt and sidewalk pavers generated by the game owner with ChatGPT image generation; pavers cropped to a seamless tile, night-glow and normal maps derived here.

## Vehicle library (assets/vehicles/openx)
- 37 vehicles from "OpenX Assets" by Dogan Ulus / vevalabs (https://github.com/vevalabs/openx-assets), release 20261015. License: MPL-2.0 AND CC-BY-4.0 (texts in assets/vehicles/openx/LICENSES, upstream per-file notice in REUSE-upstream.toml). Modified here: branding meshes removed, the two front doors kept as separate hinged parts (so they can open), the interior kept, meshes joined, simplified and Draco-compressed. A far-distance version of each car (assets/vehicles/openx/lod) is derived from the same model: flattened into three parts and decimated.
- assets/vehicles/openx/chevrolet_cobalt_2014.glb (+ lod/): "chevrolet Cobalt ltz" by uzb_rx7 on Sketchfab (https://sketchfab.com/3d-models/chevrolet-cobalt-ltz-6bbacfcb4c224acda978f5ee74554b58), license CC-BY-4.0 (as stated by the uploader). Modified here: converted to the OpenX part layout (body, hinged front doors, four wheels), materials remapped, simplified, Draco-compressed, and a far-distance LOD made from it.
- assets/vehicles/openx/daewoo_nexia_2.glb: "Daewoo Nexia 2" by Q.SARDOR on Sketchfab (https://sketchfab.com/3d-models/daewoo-nexia-2-046bb8f994c3472393551ac7f729a477), license CC-BY-4.0. Obtained from the public GitHub repo krupnikas/osm-racing (car/models/nexia, with its license.txt). Modified here: converted to the OpenX part layout (body, hinged front doors, four wheels), materials remapped, simplified, Draco-compressed.
- assets/vehicles/openx/chevrolet_malibu_2022.glb: "Chevrolet Malibu 2022" by slavanik24250794 on Sketchfab (https://sketchfab.com/3d-models/chevrolet-malibu-2022-a155e069dbf84db0b3454ba313d0e79f), license CC-BY-4.0. Obtained from the public GitHub repo nuraddin1708-ui/yoshlar-uchun (prava-bot/webapp/models). Modified here: converted to the OpenX part layout, duplicate wheel meshes removed, materials remapped, simplified, Draco-compressed.
- assets/vehicles/openx/chevrolet_tahoe_2007.glb: "Chevrolet Tahoe 2007" by David_Holiday on Sketchfab (https://sketchfab.com/3d-models/chevrolet-tahoe-2007-a11d407e141b4a88b2a424060075e357), license CC-BY-4.0. Obtained from the public GitHub repo raamzeez/real-driving-sim-models (game-assets/cars). Modified here: scaled to 5.13 m, converted to the OpenX part layout, materials remapped, simplified, Draco-compressed.
- assets/vehicles/openx/chevrolet_gentra.glb: "Gentra" by uzb_rx7 on Sketchfab (https://sketchfab.com/3d-models/gentra-99f158337e2741ac9af2848675f9128a), license CC-BY-4.0. Obtained from the public GitHub repo nuraddin1708-ui/yoshlar-uchun (prava-bot/webapp/models). Modified here: scaled to 4.52 m, converted to the OpenX part layout (body, hinged front doors, four wheels), materials remapped to a fixed blacked-out look (gloss black paint and trim, black tinted windows, black rims), body lowered 3 cm, simplified, Draco-compressed.
- Original 3D models (all CC-BY-4.0, via Sketchfab):
  - razor24: audi_q7_2015, audi_tt_2014_roadster, dacia_duster_2010, hyundai_tucson_2015, mini_countryman_2017, fiat_ducato_2014
  - Ajay Gawde (aagawde): mercedes_sl65amg_2008_black, gmc_hummer_2021
  - myedsu: volvo_v60_polestar_2013 · Mehdi Lagzouli (LagzDesign): volvo_ex30_2024 · mk2design: bmw_x4_2014
  - Blue3D (Blueberry12): honda_prelude_1983, nissan_350z_2003, nissan_skyline_gtr_1989
  - Daniel Zhabotinsky: generic_compact_2007, generic_hatchback_2007/2011, generic_sedan_1990/1991/1994/1995/1998/1999/2003, generic_van_1992, generic_wagon_1980, generic_suv_1965
  - Armored Wave: toyota_corolla_2014 · wintrez: tesla_model3_2017 · Lexyc16: mercedes_g_class_2008
  - andikapratamaw: hyundai_ioniq_5_2022 · mormphy: shacman_x6000_2019
  - Max (Max-7215): mercedes_sprinter_2006, iveco_daily_2019 · kekomag: iveco_daily_1982, mazda_titan_1992, mitsubishi_delica_1986
- Vehicle names refer to the real cars the models depict; no affiliation with or endorsement by the manufacturers.
- decals/* (taxi, police, ambulance liveries, Nonvoy/Tezkor/Muzqaymoq Bek van ads — fictional brands) — generated by the game owner with ChatGPT image generation; green background keyed out and cropped here.

## Trees and park grass (assets/trees)
- `linden.glb`: "Linden" by asiam on Sketchfab (https://sketchfab.com/3d-models/linden-5d2541d5e24f424ca87f610955eebc9d), CC-BY-4.0.
- `poplar.glb`: "POPLAR TREE - HIGHT TEXTURE LOW-POLY MODEL" by evseevdaniil0011 on Sketchfab (https://sketchfab.com/3d-models/poplar-tree-hight-texture-low-poly-model-ec7c1d301bbc43dca5fe5f0650148d13), CC-BY-4.0.
- godot/props_lite/tree_*.res (Godot v71): lighter copies of the same two trees (fewer trunk triangles, fewer and larger leaf cards) and pictures of them on crossed cards for far trees, made from the models above by tools/make_lite_trees.gd; same authors and CC-BY-4.0 licences.
- Both modified here: flattened into bark + leaf parts, scaled to metres, textures resized to 512 px (WebP / JPEG); drawn with a small wind sway.
- `grass_tuft.webp`: grass clumps cut from Poly Haven "Grass Medium 01" (https://polyhaven.com/a/grass_medium_01), CC0.
- Sound effects (assets/sfx/fx: pistol, rifle, shotgun, boom, crash, punch, door_open, door_shut, horn): generated for this game with ElevenLabs Sound Effects, trimmed and level-matched.

## HD pack (hd/assets — used only by the desktop app on Ultra/4K)
- hd/assets/vehicles/openx: the same OpenX and Sketchfab cars as above (same authors and licences), rebuilt from the originals without simplification (the Cobalt body at full detail).
- hd/assets/people: the same Rocketbox people (MIT) with the original 2048 px body and head textures from the Rocketbox repository (normal maps 1024 px), keeping the colour changes made for the game.
- hd/assets/props: the same CC0 Poly Haven props as above at full mesh detail with 1K textures.
- hd/assets/tex: ambientCG Facade017, Facade015 and Grass004 (CC0) at 2048 px, colour-matched to the game's versions; road and sidewalk tiles drawn at twice the resolution.
- hd/assets/trees: the linden and poplar bark (same Sketchfab authors and CC-BY-4.0 licences as above) at 1024 px from the original downloads.


## Radio music (godot/radio/)
- lazgi.ogg ("Lazgi ritmi"), kechki.ogg ("Kechki shahar"), yol.ogg ("Katta yo'l"): composed and synthesized for this game
  by tools/make_radio.py (no samples or outside recordings). Part of the game; no third-party licence.

## Landmarks, sky, shrubs, shop goods
- Madrasa, mosque, the sky with clouds, shrubs and the labels on the shop goods are built from code and shaders
  (scripts/landmarks.gd, shaders/koshin.gdshader, dome.gdshader, sky.gdshader, bush.gdshader, goods.gdshader).

## Godot street surfaces (v31)
- godot/assets/tex/ph_asphalt_c.jpg, ph_asphalt_n.jpg: Poly Haven "Asphalt 02" by Rob Tuytel
  (https://polyhaven.com/a/asphalt_02), CC0 1.0. Resized to 2048 px.
- godot/assets/tex/ph_pave_c.jpg, ph_pave_n.jpg: Poly Haven "Concrete Pavement 02" by Charlotte Baglioni
  (https://polyhaven.com/a/concrete_pavement_02), CC0 1.0. Resized to 2048 px.
- Building photo facades in the Godot game reuse the facade tiles listed above (uz0, uz1, rs0, rs1, gd0, tc0, bk0,
  lf0, lf1, gl0, gl1).

## Real ambience recordings (godot/sfx/amb)
- Taken from the Rediom ambient set (https://github.com/72F-Studio/rediom-ambient), which keeps the original Freesound recordings; looped and levelled for this game by `godot/tools/make_ambience.py`.
- `amb_birds.ogg`: "Forest birds - ambient seamless loop" by Magnesus, https://freesound.org/s/723913/, CC0 1.0.
- `amb_crickets.ogg`: "Forest at night, crickets, cicadas and insects in the Sian Ka'an Biosphere Reserve" by felix.blume, https://freesound.org/s/328293/, CC0 1.0.
- `amb_cafe.ogg`: "Café Atmo_loop.wav" by hannagreen, https://freesound.org/s/394702/, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/).
- `amb_rain.ogg`: "Rain Loop" by qubodup, https://freesound.org/s/212580/, CC BY 3.0 (also offered as CC0).
- `amb_storm.ogg`: "AMBIENT LOOP - Perfect Spectacular Hi-Quality Rain + Thunderstorm 001.mp3" by Arctura, https://freesound.org/s/39825/, CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/).

## Bank interior (Godot v44)
- assets/props: Poly Haven models bar_chair_round_01, classic_laptop, coffee_table_round_01, greenchair_01,
  metal_office_desk, mid_century_lounge_chair, modern_arm_chair_01, modern_coffee_table_01, ottoman_01,
  potted_plant_04, security_camera_01, sofa_01, sofa_03, wall_clock (https://polyhaven.com/models), CC0 1.0.
  1K textures, converted from glTF to GLB.

## Cafe, restaurant and showroom furnishing (Godot v56)
- assets/props: Poly Haven models brass_pot_01, carrot_cake, croissant, gallinera_chair, hanging_industrial_lamp,
  lantern_chandelier_01, modern_ceiling_lamp_01, modern_coffee_table_02, painted_wooden_chair_01, side_table_01,
  standing_chalkboard_01, strawberry_chocolate_cake, tea_set_01 (https://polyhaven.com/models), CC0 1.0.
  1K textures, converted from glTF to GLB.

## Fire safety fittings (Godot v60)
- assets/props/fire_alarm.glb: Poly Haven "Fire Alarm" by Slinc (https://polyhaven.com/a/fire_alarm), CC0 1.0.
- assets/props/fire_extinguisher.glb: Poly Haven "Korean Fire Extinguisher 01" by UM JOORIN
  (https://polyhaven.com/a/korean_fire_extinguisher_01), CC0 1.0; the Korean lettering on the stand and the
  inspection tag was painted out. 1K textures, converted from glTF to GLB.

## Ring-road billboard posters (Godot v61)
- assets/decals/bb_0.webp … bb_6.webp: original artwork drawn for this game by tools/make_billboards.py (made-up local firms).
  Lettering set in Inter by Rasmus Andersson, SIL Open Font License 1.1 (https://rsms.me/inter/).
- assets/decals/bus_win_l, bus_win_r, bus_door, bus_doorway, bus_stripe_l, bus_stripe_r, bus_rear (.webp): window glass, sliding door and city-bus stripe drawn for this game by a script (v63); projected onto the OpenX Mercedes Sprinter model to make the route minibus.

## Street crates and planters (Godot v65)
- assets/props: Poly Haven models plastic_crate_01, plastic_crate_02, wooden_crate_02, planter_box_02
  (https://polyhaven.com/models), CC0 1.0. 1K textures, converted from glTF to GLB.

## Car paint reflections (Godot v66)
- godot/textures/env/city_refl.jpg: a panorama rendered from the game's own city (tools/make_city_pano.py),
  no third-party content.

## Street things (Godot v68)
- assets/props/CoffeeCart_01.glb: Poly Haven "Coffee Cart 01" by Joe Seabuhr (https://polyhaven.com/a/CoffeeCart_01), CC0 1.0.
- assets/props/plastic_monobloc_chair_01.glb: Poly Haven "Plastic Monobloc Chair 01" by Kuutti Siitonen
  (https://polyhaven.com/a/plastic_monobloc_chair_01), CC0 1.0.
- assets/props/wooden_picnic_table.glb: Poly Haven "Wooden Picnic Table" by Ulan Cabanilla
  (https://polyhaven.com/a/wooden_picnic_table), CC0 1.0.
- assets/props/hand_truck.glb: Poly Haven "Hand Truck" by Mutanzom3D (https://polyhaven.com/a/hand_truck), CC0 1.0.
  1K textures, converted from glTF to GLB.

## Thunderstorm (Godot v75)
- godot/wx/thunder_0..2.wav: thunder made by the game's own generator (godot/tools/make_thunder.py), no third-party sound.

## Real movement (Godot v76)
- godot/mo/mm2.* and godot/mo/act.*: motion capture retargeted onto the Rocketbox people (full notes in godot/mo/LICENSE.txt).
- godot/mo/rb_moves.res (v102): the Microsoft Rocketbox library's own motion capture (standing, walking, running, sprinting; starts, stops, turns and sitting), © 2020 Microsoft, MIT licence, moved onto the game's Rocketbox skeleton by godot/tools/rb_moves.gd (notes in godot/mo/LICENSE.txt).
- Walking and standing: 100STYLE dataset, "Neutral" style, by Ian Mason, Sebastian Starke and Taku Komura
  (https://ianxmason.github.io/100style/), CC BY 4.0.
- Runs, starts, stops, turns (subjects 104, 9, 16), punching (143_23) and sitting down and getting up (113_15):
  CMU Graphics Lab Motion Capture Database, BVH conversion by Bruce Hahne. "The data used in this project was
  obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217."
- Changes: retargeted, resampled to 30 fps, mirrored, loops and clips cut, search features added.

## Qirol Test: node-beam crumple cage (v98)
- `godot/lab/cage.gd` and the cage branch of `godot/lab/body.gdshader` are written for this game. The approach
  (a coarse cage of physical nodes joined by plastic, breakable XPBD beams that moves the car mesh, plus a shader
  for small folds, scratches and paint wear) follows two MIT-licensed projects. No code was copied from them:
  - dicnunz/vehicle-physics (https://github.com/dicnunz/vehicle-physics), MIT License, Copyright (c) 2026 dicnunz.
  - RoniSaroniemi/car-sim-lowpoly (https://github.com/RoniSaroniemi/car-sim-lowpoly), MIT License, Copyright (c) 2026 Roni Saroniemi.
  - MIT License text: Permission is hereby granted, free of charge, to any person obtaining a copy of this software and
    associated documentation files (the "Software"), to deal in the Software without restriction, including without
    limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the
    Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
    The above copyright notice and this permission notice shall be included in all copies or substantial portions of
    the Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED.
- v99 calibration of the Gentra cage against published crash tests (figures only, no photos or text copied):
  NHTSA NCAP 56 km/h full-width rigid barrier, 2004 Chevrolet Malibu, report CAL-04-01 (maximum static crush 585 mm,
  crush profile 335/407/484/487/427/368 mm); IIHS moderate overlap 64 km/h test of the 2005 Suzuki Forenza, the US
  twin of the Chevrolet Lacetti/Gentra (footwell 10-16 cm, instrument panel 3-5 cm, steering column 5 cm, A-pillar 6 cm).
