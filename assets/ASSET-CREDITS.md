# Free 3D asset credits and licences

Qirol Shahar uses the following genuine, downloadable 3D assets. The models are bundled with this game; they are not remote preview images.

## Townspeople — Microsoft Rocketbox Avatar Library

- Source: [Microsoft Rocketbox Avatar Library](https://github.com/microsoft/Microsoft-Rocketbox), © 2020 Microsoft, MIT licence (full text in `assets/people/LICENSES/Rocketbox-MIT.txt`).
- Files: `assets/people/rb_*.glb` — Male_Adult_02, 03, 05, 07, 10, 14, 15, 17, Female_Adult_02, 05, 06, 07, 09, 11 the police officers Security_Male_01 (`rb_p02`, shirt recoloured light blue) and Police_Male_03 (`rb_p03`), the GAI officer (`rb_g1`, Police_Male_03 with a lime reflective vest painted on), and the special unit Police_Male_02 (`rb_s1`) and Police_Female_01 (`rb_s2`).
- Changes for the game: converted from FBX to GLB, textures resized to 1024 px WebP, the facial blendshapes trimmed to 22 (visemes and ARKit-style expressions), bones renamed to the game rig, and the Ara 3D Gen motion clips listed below retargeted onto the Rocketbox skeleton.
- Microsoft does not endorse this game.
- The hero (`assets/people/qahramon.glb`, v151): made by us in Blender after the owner's own picture of the character, on the MakeHuman base body (CC0 1.0). From the MakeHuman / MPFB asset packs, all CC0 1.0: the jeans of `male_casualsuit01`, the shoes `shoes06`, the skin texture `young_lightskinned_male` and the skin relief `Aksel_Skin_NRM` (pack by mindfront). The vest, hair, beard, chain, watch and tattoos are our own work; the face and the tattoos are painted from the owner's picture. Bone names and motion follow the Microsoft Rocketbox skeleton (MIT). Scripts: `godot/tools/qahramon/`.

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
- `godot/textures/plants/hedge_*`: the foliage of clipped shrubs, laid together from the leaf picture of the poplar model above (evseevdaniil0011, CC-BY-4.0) with `godot/tools/bake_hedge.py`.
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

## Real sitting, jumping and a third walk (Godot v231)
- godot/mo/hdm_moves.res: sitting down on a chair and getting up, a standing jump (knees bend, push off, legs
  gathered in the air, the landing taken in the knees) and one steady walking stride, from the Motion Capture
  Database HDM05: M. Müller, T. Röder, M. Clausen, B. Eberhardt, B. Krüger, A. Weber, "Documentation Mocap Database
  HDM05", Technical Report CG-2007-2, Universität Bonn, 2007 (https://resources.mpi-inf.mpg.de/HDM05/). Licensed
  under Creative Commons Attribution-ShareAlike 3.0 (https://creativecommons.org/licenses/by-sa/3.0/).
- Changes: retargeted onto the game's Rocketbox skeleton (godot/tools/hdm/), resampled from 120 to 30 fps, clips
  cut from the takes, the jump's crouch played a little quicker, the stride closed into a loop. The file
  godot/mo/hdm_moves.res is shared under the same licence (CC BY-SA 3.0).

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
- v108: the desktop game's Nissan 350Z (`godot/models/vehicles/nissan_350z_2003.glb`) is "Nissan 350z Rocket Bunny"
  by Black Snow (https://sketchfab.com/BlackSnow02), https://sketchfab.com/3d-models/nissan-350z-rocket-bunny-c881a7e4285c42c2b359abf525fa7c95,
  licensed CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/). Changes: parts regrouped into the game's
  Body / W_<axle>_<side> / D_L / D_R nodes and turned to the game's axes, body colour set to green; geometry,
  materials and textures otherwise as published. The far copy in `godot/cars_far/` is a simplified derivative.

## Desktop game: photoreal car models (v114)
- The desktop game's other 41 cars (`godot/models/vehicles/*.glb`) were replaced by the models below, all published on Sketchfab
  under CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/) as stated by their uploaders. The file names are the game's old
  car slots, so some of them now hold a different car.
  Changes made to each: turned and scaled to the game's axes, parts regrouped into the Body / W_<axle>_<side> / D_L / D_R nodes,
  steered wheels set straight, plain-coloured parts merged onto one colour swatch, textures recompressed (WebP), very dense meshes
  thinned within fractions of a millimetre (the Audi TT by up to about 1.2 mm), a few colours the export had lost restored, number
  plates replaced by the game's fictional ones where one fits. Otherwise shape, materials and textures are as published.
  The far copies in `godot/cars_far/` and the crash nets in `godot/lab/cars/` are simplified derivatives of the same models.
  - `chevrolet_gentra` (Gentra Tuning): "Gentra" by uzb_rx7 (https://sketchfab.com/uzbek_supra), https://sketchfab.com/3d-models/gentra-99f158337e2741ac9af2848675f9128a, CC-BY-4.0
  - `chevrolet_cobalt_2014` (Cobalt): "Chevrolet Cobalt LTZ 2014" by Q.SARDOR (https://sketchfab.com/qsardor57913), https://sketchfab.com/3d-models/chevrolet-cobalt-ltz-2014-f91cbef731444f939e263041400216ca, CC-BY-4.0
  - `daewoo_nexia_2` (Nexia 2 Tuning): "Daewoo Nexia 2" by Q.SARDOR (https://sketchfab.com/qsardor57913), https://sketchfab.com/3d-models/daewoo-nexia-2-d416e61d3df443d8b021c094a54b6839, CC-BY-4.0
  - `chevrolet_malibu_2022` (Malibu 2): "2021 Chevrolet Malibu 2LZ Premier" by twr422 (https://sketchfab.com/twr422), https://sketchfab.com/3d-models/2021-chevrolet-malibu-2lz-premier-c1e8e127ce114b14a166e93100642424, CC-BY-4.0
  - `chevrolet_tahoe_2007` (Tahoe Z71): "2021 Unmarked Chevrolet Tahoe Z71 Premier Unit" by Emmanual Robinson, Jr. (https://sketchfab.com/3001105), https://sketchfab.com/3d-models/2021-unmarked-chevrolet-tahoe-z71-premier-unit-298b079768eb47948421a40a3311868b, CC-BY-4.0
  - `mercedes_g_class_2008` (G-Class): "Mercedes-Benz G-Class 2021" by ItsDiyor (https://sketchfab.com/ItsDiyor), https://sketchfab.com/3d-models/mercedes-benz-g-class-2021-1768618c049b49fcb0d09a86d6f67c8d, CC-BY-4.0
  - `toyota_corolla_2014` (Corolla): "2014 Toyota Corolla E180 EU (with interior)" by Armored Wave (https://sketchfab.com/armoredwave), https://sketchfab.com/3d-models/2014-toyota-corolla-e180-eu-with-interior-36f95efb0585464cae43a25a3b3392e8, CC-BY-4.0
  - `hyundai_tucson_2015` (Tucson L): "2022 Hyundai Tucson L 270T" by 007 (https://sketchfab.com/tangwang920), https://sketchfab.com/3d-models/2022-hyundai-tucson-l-270t-bc6ece4e0c044c07bbb6c61f0c582e49, CC-BY-4.0
  - `dacia_duster_2010` (Duster): "Renault Duster" by ANDREO12 (https://sketchfab.com/ANDREO12), https://sketchfab.com/3d-models/renault-duster-a253d913f99d4611860e8dd955c476d7, CC-BY-4.0
  - `mini_countryman_2017` (Mini Cooper S Classic): "Mini Cooper S" by kowalski_30 (https://sketchfab.com/kowalski_30), https://sketchfab.com/3d-models/mini-cooper-s-f4eaecb588254bfabf295fedfdf01775, CC-BY-4.0
  - `bmw_x4_2014` (BMW M3 E30): "\[FREE\] BMW M3 E30" by Martin Trafas (https://sketchfab.com/Bexxie), https://sketchfab.com/3d-models/free-bmw-m3-e30-ac3c7013434e403e8faff87948caf422, CC-BY-4.0
  - `audi_q7_2015` (Audi RS Q e-tron Dakar): "Audi RS Q e-tron" by Ander Artola (https://sketchfab.com/artola3d), https://sketchfab.com/3d-models/audi-rs-q-e-tron-b115a32f65704139b79d7e4643fbc5d2, CC-BY-4.0
  - `audi_tt_2014_roadster` (Audi TT Roadster): "Audi TT Roadster S Line" by SLB (https://sketchfab.com/SLBofficial), https://sketchfab.com/3d-models/audi-tt-roadster-s-line-6970857a156049b6b9a1f95d0bee12cc, CC-BY-4.0
  - `mercedes_sl65amg_2008_black` (Mercedes-AMG GT): "Mercedes-Benz AMG-GT 2015" by Márcio Meireles (https://sketchfab.com/marciomeireles), https://sketchfab.com/3d-models/mercedes-benz-amg-gt-2015-4d9e0a8cf9a844149bf6630da83eb97b, CC-BY-4.0
  - `volvo_v60_polestar_2013` (Volvo V60 Polestar): "Volvo V60 Polestar (2013)" by Myedsu (https://sketchfab.com/myedsu), https://sketchfab.com/3d-models/volvo-v60-polestar-2013-504ce39150fe49c7979f702d5f0f8580, CC-BY-4.0
  - `honda_prelude_1983` (Toyota AE86 Trueno): "Toyota AE86 Sprinter Trueno Zenki" by Martin Trafas (https://sketchfab.com/Bexxie), https://sketchfab.com/3d-models/toyota-ae86-sprinter-trueno-zenki-a5737bf3cc9b4179a6e5ebe173ff70d9, CC-BY-4.0
  - `nissan_skyline_gtr_1989` (GT-R Liberty Walk): "Nissan GTR R35 Liberty Walk" by Jan Esch (https://sketchfab.com/Njan), https://sketchfab.com/3d-models/nissan-gtr-r35-liberty-walk-6c207e792ecf48039d1ebbb4fb8e51bb, CC-BY-4.0
  - `tesla_model3_2017` (Tesla Model 3): "Tesla M3 model" by wintrez (https://sketchfab.com/wintrez), https://sketchfab.com/3d-models/tesla-m3-model-3a602469d7874d1397efa67182198705, CC-BY-4.0
  - `hyundai_ioniq_5_2022` (IONIQ 5): "2022+ Hyundai+IONIQ+5" by qkralsgur310 (https://sketchfab.com/qkralsgur310), https://sketchfab.com/3d-models/2022-hyundaiioniq5-b2fca33744e44313b2330044b4b87d01, CC-BY-4.0
  - `volvo_ex30_2024` (Hyundai N Vision 74): "HyundaiNV74" by BenSloane (https://sketchfab.com/bensloane), https://sketchfab.com/3d-models/hyundainv74-533816faf41649fea2d6700f4576c1ba, CC-BY-4.0
  - `gmc_hummer_2021` (Hummer EV): "GMC Hummer EV 2022" by Unn Interativa (https://sketchfab.com/unninterativa), https://sketchfab.com/3d-models/gmc-hummer-ev-2022-b686365d37a94cbdbb3a01d169f5a0de, CC-BY-4.0
  - `mercedes_sprinter_2006` (Sprinter): "Mercedes Benz Sprinter 2006" by Max (https://sketchfab.com/Max-5532), https://sketchfab.com/3d-models/mercedes-benz-sprinter-2006-f69de1315bb049c8946d57f6006acd73, CC-BY-4.0
  - `fiat_ducato_2014` (Step-Van Lowrider): "Step-Van Lowrider" by Andre_Rmntc (https://sketchfab.com/Andre_rmntc), https://sketchfab.com/3d-models/step-van-lowrider-2b6b8fed30534f22bb92d430f3452828, CC-BY-4.0
  - `iveco_daily_1982` (Iveco Daily 1990): "Iveco Daily 2nd gen" by Randonavt (https://sketchfab.com/Randonavt), https://sketchfab.com/3d-models/iveco-daily-2nd-gen-3f7d73f4cddf40ef8c00d2d35513baa7, CC-BY-4.0
  - `iveco_daily_2019` (Iveco Daily 2014): "Iveco Daily Van 2014" by Max (https://sketchfab.com/Max-5532), https://sketchfab.com/3d-models/iveco-daily-van-2014-30003fba5b074d6eb7bc74fd5e1e7d19, CC-BY-4.0
  - `mazda_titan_1992` (KamAZ Dekotora): "Kamaz dekotora" by own.guest (https://sketchfab.com/own.guest), https://sketchfab.com/3d-models/kamaz-dekotora-247cf361620c409aacbaef098b2cefbc, CC-BY-4.0
  - `mitsubishi_delica_1986` (Volkswagen T3): "Volkswagen T3 - Commercial" by datavis3d (https://sketchfab.com/oladoto), https://sketchfab.com/3d-models/volkswagen-t3-commercial-440b67b7d22f4d6b8436196a084741b6, CC-BY-4.0
  - `shacman_x6000_2019` (Shacman X6000): "shacman x6000 Highpoly" by mormphy (https://sketchfab.com/mormphy), https://sketchfab.com/3d-models/shacman-x6000-highpoly-86b9646fe142444fa259bd4594018f7b, CC-BY-4.0
  - `generic_compact_2007` (Fiat 500 Outlaw): "Fiat 500 x Outlaw" by Subin (https://sketchfab.com/subink), https://sketchfab.com/3d-models/fiat-500-x-outlaw-f412bdec4b494692b9d5d9c03f4178ad, CC-BY-4.0
  - `generic_hatchback_2007` (Golf R32): "Golf R32" by Nick Broad (https://sketchfab.com/nickbroad), https://sketchfab.com/3d-models/golf-r32-8171332b39be45e896a7fdf3c3e66354, CC-BY-4.0
  - `generic_hatchback_2011` (Toyota Supra): "Toyota Supra MK IV (1994)" by Martin Trafas (https://sketchfab.com/Bexxie), https://sketchfab.com/3d-models/toyota-supra-mk-iv-1994-eb9bb1eb41db431cb078088ae1ce45f8, CC-BY-4.0
  - `generic_sedan_1990` (Volga GAZ-3102): "Volga GAZ 3102" by Pipin (https://sketchfab.com/artemfesenko7), https://sketchfab.com/3d-models/volga-gaz-3102-156d3329c0644057b9becce591b98fa2, CC-BY-4.0
  - `generic_sedan_1991` (VAZ-2101 Rat Look): "VAZ 2101 Rat Look" by Terllok (https://sketchfab.com/terllok), https://sketchfab.com/3d-models/vaz-2101-rat-look-65c16bf7805d4e5d9d8073af60b10397, CC-BY-4.0
  - `generic_sedan_1994` (BMW E34 Stance): "BMW E34 \[stance style\]" by Myedsu (https://sketchfab.com/myedsu), https://sketchfab.com/3d-models/bmw-e34-stance-style-ffe1a3a1bcb34e0bb80f1aa41c9edb46, CC-BY-4.0
  - `generic_sedan_1995` (Honda Civic Type R): "Honda Civic Type R -98 (Free Asset)" by tiedtke (https://sketchfab.com/tiedtke), https://sketchfab.com/3d-models/honda-civic-type-r-98-free-asset-b9604dd71c6546ec842702682019492a, CC-BY-4.0
  - `generic_sedan_1998` (BMW E38 Cyberbody): "BMW e38 Cyberbody" by INANIS (https://sketchfab.com/inanis_exe), https://sketchfab.com/3d-models/bmw-e38-cyberbody-ff3d4b9cc7b6425f86cd7bca9c5f7ac6, CC-BY-4.0
  - `generic_sedan_1999` (Datsun 280Z Widebody): "\[FREE\] Datsun 280Z" by Martin Trafas (https://sketchfab.com/Bexxie), https://sketchfab.com/3d-models/free-datsun-280z-0789ab2ece9442de94b3c41595e0ecbd, CC-BY-4.0
  - `generic_sedan_2003` (BMW M3 E46): "BMW M3 E46" by Márcio Meireles (https://sketchfab.com/marciomeireles), https://sketchfab.com/3d-models/bmw-m3-e46-f1b00ff37d504629b10031da32bc7497, CC-BY-4.0
  - `generic_suv_1965` (UAZ Hunter): "UAZ Hunter expedition" by zhe_kan (https://sketchfab.com/zhe_kan), https://sketchfab.com/3d-models/uaz-hunter-expedition-e6db8a23a6c8406a8ad876f1c7a3290f, CC-BY-4.0
  - `generic_van_1992` (Damas): "Chevrolet Damas" by own.guest (https://sketchfab.com/own.guest), https://sketchfab.com/3d-models/chevrolet-damas-70f8556e4b3840e7b975f0e000b54757, CC-BY-4.0
  - `generic_wagon_1980` (Roadjack Wagon): "Roadjack Wagon" by Martin Trafas (https://sketchfab.com/Bexxie), https://sketchfab.com/3d-models/roadjack-wagon-2b734bf738dc405998c2074953965cc6, CC-BY-4.0
- Cabins (v116): cars published without an interior, or with a plain black box in its place, carry the dashboard, seats, console and door
  panels of these models (all CC-BY-4.0, Sketchfab), fitted by `godot/tools/fleet/cabin.py`; the lamps of some cars were given bowls,
  projectors and clear lenses of our own (`godot/tools/fleet/lampkit.py`), blank or noisy trim was given plain colours (`godot/tools/fleet/cars.json`), and all cars carry baked shade (`godot/tools/fleet/bake.c`):
  - "1997 Mercedes C-class W202" by Res1n (https://sketchfab.com/Res1n), https://sketchfab.com/3d-models/1997-mercedes-c-class-w202-d367d28eee22450da57ab4b7a2f0c56d, CC-BY-4.0: in `mercedes_g_class_2008`, `generic_hatchback_2007`
  - "BMW M3 E46" by Márcio Meireles (https://sketchfab.com/marciomeireles), https://sketchfab.com/3d-models/bmw-m3-e46-f1b00ff37d504629b10031da32bc7497, CC-BY-4.0: in `bmw_x4_2014`, `generic_sedan_1994`, `generic_sedan_1998`
  - "Generic Sport Coupé Car" by Márcio Meireles (https://sketchfab.com/marciomeireles), https://sketchfab.com/3d-models/generic-sport-coupe-car-820a13c4831c41959ce75e6c2014e882, CC-BY-4.0: in `audi_q7_2015`, `nissan_skyline_gtr_1989`, `volvo_ex30_2024`
  - "MMC Generic Small SUV Car" by MMC Works (https://sketchfab.com/mmcworks), https://sketchfab.com/3d-models/mmc-generic-small-suv-car-5db696c6ed5d4bdc87905c1040fa072a, CC-BY-4.0: in `volvo_v60_polestar_2013`
  - "2022 Hyundai Tucson L 270T" by 007 (https://sketchfab.com/tangwang920), https://sketchfab.com/3d-models/2022-hyundai-tucson-l-270t-bc6ece4e0c044c07bbb6c61f0c582e49, CC-BY-4.0: in `hyundai_ioniq_5_2022`, `chevrolet_tahoe_2007`
  - "Toyota Corolla Levin AE92 GT APEX Kouki" by Nix_Dektara (https://sketchfab.com/Nix_Dektara), https://sketchfab.com/3d-models/toyota-corolla-levin-ae92-gt-apex-kouki-66dcbaf822ae47468655a604a83af703, CC-BY-4.0: in `generic_hatchback_2011`
  - "1970 Nissan Skyline - High Poly Interior" by Marc Ed (https://sketchfab.com/marc.edouard.lepine17), https://sketchfab.com/3d-models/1970-nissan-skyline-high-poly-interior-b00cbb09d26449d3ae89f0ec3f534bfe, CC-BY-4.0: in `generic_sedan_1999`
- Police helicopter (v118, `godot/models/heli/`): "Military Helicopter AH-64 Apache (highpoly)" by Vavtrudner, https://sketchfab.com/3d-models/military-helicopter-ah-64-apache-highpoly-507777436a0c470c8a46fe424d8c04c9, CC-BY-4.0; light geometry with the original's detail baked in, black paint and lettering of our own
- The mountain road (v119, `godot/models/mountain/`): laid out, textured and lit by us in Blender for the Tracker film, then carried into the
  game with its light baked (`godot/tools/mountain/`). Made from Poly Haven assets, all CC0 1.0 (https://polyhaven.com): models
  namaqualand_cliff_02, mountainside, namaqualand_boulder_02, namaqualand_boulder_03, searsia_lucida, grass_medium_01, wild_rooibos_bush;
  textures marble_cliff_05, aerial_rocks_02, rocky_trail, gravel_floor_03, asphalt_02; sky kiara_8_sunset.
  v162: the same mountain again (`godot/models/pass/`, made by `tools/pass/make.py` and `godot/tools/pass/build.gd`), joined to the end of the town's
  northern road; its slopes wear Poly Haven's dry_ground_rocks, rocky_trail and rock_face_03 (CC0 1.0).
- The city of Samarkand (v125, `godot/models/samarkand/`, built by `godot/tools/samarkand/`): laid out, textured and lit by us in Blender.
  - Streets, buildings, crossings, trees along the streets: © OpenStreetMap contributors (https://www.openstreetmap.org/copyright), Open Database Licence (ODbL) 1.0.
  - Heights of the ground: Terrain Tiles on AWS (https://registry.opendata.aws/terrain-tiles/; Tilezen, Mapzen; made from SRTM and other open height data). v158: the same tiles give the mountains on the horizon (tools/samarkand/mountains).
  - Heights of the ground (v129): GEDTM30 by OpenLandMap / OpenGeoHub, CC-BY 4.0 (https://zenodo.org/records/15689805), and Copernicus DEM GLO-30
    (© DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018, provided under COPERNICUS by the European Union and ESA; all rights reserved).
    Rises and falls are drawn 1.5 times stronger than measured.
  - Which building stands where and what it is (v129): © OpenStreetMap contributors (ODbL 1.0) and Overture Maps Foundation (https://overturemaps.org; its building
    outlines contain Microsoft's, ODbL 1.0; its places CDLA-Permissive 2.0). The names on shops, hotels and restaurants are invented by us.
  - The rest of the city up to Shirin (v157, `outer.dat`): streets, lanes, crossings, traffic lights and named buildings © OpenStreetMap contributors (ODbL 1.0); the outlines
    of the houses the map has not got: Microsoft Global ML Building Footprints (https://github.com/microsoft/GlobalMLBuildingFootprints, ODbL 1.0). Some of them stand in the
    town itself too. The derived shapes in `outer.dat`, `city.bin` and the plans are offered under the ODbL as well. A few new blocks of flats were measured by us.
  - Registan, Gur-e Amir, Bibi-Khanym, Ruhobod and Oqsaroy (v129, `mon.res`, `mon.webp`): built and tiled anew by us in Blender (`montile.py`, `monkit.py`,
    `monbuild.py`). No mesh and no picture of a scan is in them; where they stand and how large they are was checked against the scans used until v128 and against photographs.
  - Statue of Amir Temur: "Samarkand Timor Throne Statue" by Global Digital Heritage and GDH-Afrika (https://sketchfab.com/GlobalDigitalHeritage),
    https://sketchfab.com/3d-models/samarkand-timor-throne-statue-7bed064cd1a946d5aaac1a5cb5adceaa, licensed under CC-BY-NC-4.0
    (http://creativecommons.org/licenses/by-nc/4.0/): **credit is required and no commercial use is allowed. It must be replaced, or permission obtained, before the
    game is sold or shows paid advertisements.** Changed for the game: simplified, textures repacked, light worked out anew.
  - Lettering on the monuments: Amiri and Reem Kufi, Inter (SIL Open Font Licence 1.1), Carlito (OFL 1.1), Caladea (Apache 2.0).
  - Boards over the doors, logos and the advertisements on the big screens (v129, `assets/samarkand-signs/`, `boards.webp`, `godot/reklama/`, `godot/ui/sign_*.webp`):
    pictures supplied by the owner of this project, for firms that do not exist.
  - Leaves on the city's trees (v128, `twigs.webp`): put together by us from ambientCG LeafSet001, 004, 005, 009, 010, 014, 019 and 023 (https://ambientcg.com), CC0.
  - Surfaces (ground, walls, bark): Poly Haven (https://polyhaven.com), CC0 1.0: asbestos_sheet_02, asphalt_02, asphalt_04, bark_platanus, beige_wall_002, bitumen, blue_painted_planks, blue_plaster_weathered, box_profile_metal_sheet, brick_wall_003, brick_wall_09, brick_wall_11, brown_planks_03, clay_plaster, concrete_pavement, concrete_pavers_03, corrugated_iron, dry_decay_leaves, floor_pavement, granite_tile_03, granite_tile_04, grass_ground, gravel_concrete_03, green_rough_planks, grey_plaster_02, grey_plaster_03, herringbone_pavement_02, japanese_sycamore, leafy_grass, marble_01, park_dirt, wood_planks, white_stucco, plastered_wall_03, painted_metal_shutter, dark_paneled_wood.
  - Where the trees stand (v139): Meta and World Resources Institute, "High Resolution Canopy Height Maps" (2023), CC BY 4.0
    (https://registry.opendata.aws/dataforgood-fb-forests/). Only the places and heights of trees are taken from it.
  - The bazaar's crates (`models/samarkand/goods.webp`, v139): pictures of the Poly Haven models food_apple_01, food_pomegranate_01, lemon, food_lime_01,
    food_pears_asian_01, sweet_potato, yellow_onion and food_avocado_01, CC0 1.0; crates and silk cloth drawn by us.
  - House fronts, road signs, lamps, benches, fences and trees were made by us in Blender.
- The crash-test zone and the machines of its test 20 (v133, `godot/models/zone/`, built by `godot/tools/crash_zone/`): laid out, modelled, textured and lit by us in
  Blender and Python. Made from Poly Haven pictures, all CC0 1.0 (https://polyhaven.com): surfaces aerial_asphalt_01, asphalt_02, concrete_floor_02,
  concrete_floor_worn_001, corrugated_iron, gravel_ground_01, green_metal_rust, rusty_metal_02, withered_grass; sky sunflowers_puresky. The leaves come from the city's
  own sheet of twigs (ambientCG, CC0, see above). The menu picture of test 20 is taken in the game itself.

## The rooms inside the houses (v135)

`godot/models/rooms/`, built by `godot/tools/rooms/`: laid out, furnished and lit by us in Blender and Python; walls, counters, shelves, goods, labels, pictures and
signs were made by us, for firms that do not exist. The furniture and things below were downloaded; each was simplified, resized and lit anew for the game.

- Models from Poly Haven (https://polyhaven.com), all CC0 1.0: CoffeeCart_01, GreenChair_01, Ottoman_01, Sofa_01, WetFloorSign_01, alarm_clock_01, bar_chair_round_01, barrel_03, bench_vice_01, brass_goblets, brass_pot_01, brass_pot_02, brass_vase_01, brass_vase_03, cardboard_box_01, carrot_cake, ceramic_vase_01, ceramic_vase_02, ceramic_vase_03, ceramic_vase_04, classic_laptop, cleaner_tin_01, coffee_table_round_01, combination_wrench, croissant, desk_lamp_arm_01, dining_chair_02, fire_alarm, gamepad, gaming_console, hamburger_buns, horse_statue_01, jug_01, korean_fire_extinguisher_01, ladder_sectioned_01, lemon, marble_bust_01, measuring_tape_01, metal_jerrycan, metal_tool_chest, metal_toolbox, metal_trash_can, mid_century_lounge_chair, modern_arm_chair_01, modern_coffee_table_01, office_notepads, old_tyre, ornate_mirror_01, painted_wooden_chair_01, planter_pot_clay, plastic_broom, plastic_crate_01, plastic_crate_02, pliers, pot_enamel_01, potted_plant_01, potted_plant_02, potted_plant_04, ratchet_wrench, rubber_duck_toy, screwdrivers_02, security_camera_01, side_table_01, sofa_02, sofa_03, standing_picture_frame_01, stationery_supplies, steel_frame_shelves_03, strawberry_chocolate_cake, tea_set_01, tool_cart, utility_box_01, vintage_electric_kettle, vintage_wooden_drawer_01, wall_clock, wicker_basket_01, wicker_basket_02, wine_bottles_01, wooden_bowl_01, wooden_crate_01, wooden_cutting_board.
- Surfaces from Poly Haven, all CC0 1.0: beige_wall_001, black_oak_veneer, brown_leather, concrete_floor_02, concrete_wall_008, cotton_jersey, curly_teddy_natural, denim_fabric, dirty_carpet, fabric_leather_01, gingham_check, granite_tile_03, herringbone_parquet, hessian_380, interior_tiles, kitchen_wood, knitted_fleece, laminate_floor_03, leather_white, marble_01, oak_veneer_01, oak_veneer_03, plank_flooring_02, plastered_wall_04, plywood, poly_wool_herringbone, rectangular_parquet, red_brick_03, rough_linen, smooth_concrete_floor, terrazzo_tiles, terry_cloth, tiled_floor_001, velour_velvet, walnut_veneer, white_stucco, wool_boucle.
- Models from Sketchfab (through Objaverse), all Creative Commons Attribution 4.0 (https://creativecommons.org/licenses/by/4.0/):
  - "Modern Chair" by jQueary: https://sketchfab.com/3d-models/c603a9922c6a4e77ab2306590f536ad6
  - "Sofa" by andree: https://sketchfab.com/3d-models/f5ca70f46c5549b8a754ee1abf42af68
  - "1" by modeling.of: https://sketchfab.com/3d-models/7f1392ba478242d7a2093930b213e954
  - "2" by modeling.of: https://sketchfab.com/3d-models/0776052b361b4002aba142e6ec6bd01e
  - "Shopping Trolley" by MehraN: https://sketchfab.com/3d-models/5770a906c5004041b65604126e71b620
  - "Coffee Maker" by Ryan_Nein: https://sketchfab.com/3d-models/383923d4412f4b66937d9c1779a9a0a2
  - "AD-012" by 杭州维界科技有限公司: https://sketchfab.com/3d-models/7d0e63fad86240a6a827fd4d9a9ba507
  - "Сhest of drawers" by Henry VIII: https://sketchfab.com/3d-models/ae54ed6897e7487484f96e0aae64d39d
  - "Coffe Machine New" by berke cakir: https://sketchfab.com/3d-models/9a87c4971eed4fd5aa6e1e3441cd1e70
  - "Coffee Machine scan (Trnio Plus - Beta)" by Norod78: https://sketchfab.com/3d-models/19039ee81e004877a958f4566aef9178
  - "Refrigerator" by alexworkflows: https://sketchfab.com/3d-models/14b8ae60eae240ff8bf1abdf9af5e49c
  - "Grey Suede Jacket" by IsraelK: https://sketchfab.com/3d-models/a01d9f81e26749aabd7bdca3726236f5
  - "AGC: Denim Tai Chi-fu (Chinese Martial Arts Top)" by TheMazinCoqui: https://sketchfab.com/3d-models/86bc7207cbe34ab787bf5a0cd66b988a
  - "Game Res US Army Jacket" by brand_onart: https://sketchfab.com/3d-models/5645433aa729429f9b60aa33bb921bdd
  - "Leather Jacket 2" by Matthew.J.Garcia: https://sketchfab.com/3d-models/d45c39547a9846a9a54840faee0f8990
  - "Denim Jacket" by k_Helferty99: https://sketchfab.com/3d-models/1f11ec52bd8c4421abc18f45197c198e
  - "AGC Jacket" by akhaller: https://sketchfab.com/3d-models/93ccd8bac0ed44c28ecfd0d60d8ceace
  - "Max MXT-70" by Stala: https://sketchfab.com/3d-models/ec1352ff44754308b602f3d75eb32acb
  - "SamMicroWm" by anybody: https://sketchfab.com/3d-models/69a33a97aa884e98be90b1cf87715cc2
  - "Built-in oven" by 3DDomino: https://sketchfab.com/3d-models/50be70931dcb4a838b906382233a28f1
  - "T-shirt Polo Lengan Pendek" by Ikal.Ichwan: https://sketchfab.com/3d-models/74c33d16b31346f1a46a55c3ec8e8a78
  - "T-shirt Polo Lengan Pendek (Model 2)" by Ikal.Ichwan: https://sketchfab.com/3d-models/0ca5cefbaecd4ece83e8b2fe9d011225
  - "Radiator" by Jiří Kuba: https://sketchfab.com/3d-models/5860d67cf13c41c9903a7f7de86c7187
  - "Common Projects Achilles Low" by alban: https://sketchfab.com/3d-models/5d7cb3916c074068aa8b69e8225583bf
  - "PB135 Shoe Low" by Makovetkyi Volodymyr: https://sketchfab.com/3d-models/1ed333dc22e74cf6b4aeb2c9dabd469c
  - "Lotta tra Como" by Francesco Coldesina: https://sketchfab.com/3d-models/2554c38364d0432dba69bf721fb14e5e
  - "max SOFA.unity" by kendra024: https://sketchfab.com/3d-models/b1155b5ebd7c478bb0d35747c2211e5f
  - "T-shirt - Lengan Pendek" by Ikal.Ichwan: https://sketchfab.com/3d-models/0f7c1ad13f114f2b9da596641bb47fa7
  - "Tshirt model" by 123muse: https://sketchfab.com/3d-models/3ae3b153415d4987b171a08aec95ddc9
  - "Toilet" by 1239899282: https://sketchfab.com/3d-models/883a2fb67b5045598a94cd172c790237
  - "Angelo Freestanding Bath" by tissinouk: https://sketchfab.com/3d-models/dcd691724f6b4d29a6d16def24d14e6e
  - "Bm7 C1" by KRONZI: https://sketchfab.com/3d-models/12b9545d618d4d02ad38e0262fba0cf8
  - "Woodcote54 SHWR K2 V1" by KRONZI: https://sketchfab.com/3d-models/d9c061979e9048dab4f780ff70337d9d
  - "Washing machine" by RMrando: https://sketchfab.com/3d-models/a7fc42a0751c4be6a4cc22775b9b2cc5

## The river bridge, its banks and the overpasses' concrete (v145)

- `godot/models/shirin/stuff.webp`, `stuffn.webp`: Poly Haven textures (https://polyhaven.com), all CC0 1.0, toned for the game's light:
  Concrete Wall 008, Wood Textured Concrete, Concrete Floor Worn 001, Rectangular Paving, Japanese Cedar Planks, Wood Planks Grey,
  Dry River Pebbles, Rock Wall 10, Gravelly Sand, Asphalt 02, Asphalt 04.
- `godot/models/samarkand/clouds.webp`: made by us (`tools/sky/bake_clouds.py`).

## Lettering and name boards (v157)

- `godot/fonts/Rubik-SemiBold.ttf` (the game's own writing) by The Rubik Project Authors, `godot/fonts/Montserrat-ExtraBold.ttf` by The Montserrat
  Project Authors: SIL Open Font License 1.1 (`godot/fonts/OFL-LICENSE.txt`).
- `godot/models/samarkand*/boards.webp`, `boards_e.webp`: signs made by us in Blender (`godot/tools/samarkand/blender/boards/`). Their letters are set in
  Montserrat, Playfair Display, Oswald, Lobster, Righteous, Comfortaa, Cinzel, Rubik and Russo One (all SIL Open Font License 1.1); their emblems are from
  Material Design Icons by Pictogrammers (Apache License 2.0). The names are invented.

## Playing with friends (v159)

- `godot/addons/webrtc/`: webrtc-native 1.1.0 by the Godot Engine contributors (MIT), with libdatachannel and libjuice by Paul-Louis Ageneau (MPL 2.0),
  usrsctp (BSD 3-Clause), libsrtp by Cisco (BSD 3-Clause), Mbed TLS (Apache 2.0) and plog (MIT). Their licences lie beside the libraries; the libraries
  are those of https://github.com/godotengine/webrtc-native/releases, unchanged.

## The lift game "BEBIP" and its house (v164)

- `godot/bebip/`: the owner's own game (people, voices, pictures and code as they sent it). `cast.dat` holds its thirty persons, the same numbers
  packed by `godot/tools/bebip_people.py` so that they load at once.
- `godot/models/bebip/`: the house beside the crash test centre, made by us in Blender (`godot/tools/bebip_house.py`, `bebip_light.py`, `bebip_art.py`);
  its posters are made of the game's own pictures. Brick and granite: Poly Haven "Brick Wall 10" (https://polyhaven.com/a/brick_wall_10) and
  "Granite Tile 03" (https://polyhaven.com/a/granite_tile_03), CC0.
