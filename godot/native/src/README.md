# The crash solver

A car is a net of 3 000–4 500 points: skin panels, frame, posts, welds, hinges, latches, glass, engine and four wheels.
Until something touches it, it is one rigid body on its wheels. From the first contact on every point moves by itself,
about 10 000 steps a second: members give way and fold, welds and hinges tear, glass breaks, wheels bend, burst and come
off. Once the wreck lies still it is one body again. No dent is drawn beforehand, everything follows from the blow.

* `body.cpp` the net and its members, `contact.cpp` everything that touches (obstacles, engine, wheels, sheet on sheet),
  `world.cpp` time, driving, water, wind, magnet, `meet.cpp` car against car, `bind.cpp` ties the drawn car to the net,
  `api.cpp` the door for the game, `rig.cpp` a bench without the game.
* `build.sh bench|linux|windows`. The game loads `../qirol_crash_*.dat` through `lab/live_solver.gd`; without a library
  for the machine it opens the older range with its precomputed cases.
* The nets (`lab/cars/*_live.dat`) come from `tools/crash_live`: `marks.py`, `skins.py`, `body.py`, each with the numbers
  of the cars. They are measured from the car models, so all 42 cars crumple in their own shape.
* `tools/crash_live/drive.gd` runs a test of the range without a screen and prints what happens, `shots.gd` takes
  pictures of one: `godot --path godot -s tools/crash_live/drive.gd -- TEST CAR KMH SECONDS near=30`.
* `tools/crash_live/cal.py` compares the 350Z with its finite-element runs (OpenRadioss, `tools/crash_fe`): at 64, 100
  and 270 km/h into a flat wall the front rails end within a few centimetres of each other, up to 0.4 m for the cell at 270.
* `Tune::lever`: the frame alone would take a head-on blow too low and throw the tail up (50 degrees at 110 km/h). The turning
  moment of a wall or a post is therefore held to a push 8 cm below the centre of mass (a chosen value, about half a metre
  above the road); over the 42 cars the tail now rises 2 degrees at 60 km/h and 15 at 110 on average, 36 at most. `rig NET wall 110 1 out.bin` prints the pitch.
* `gdextension_interface.h` is Godot's own header (MIT, godotengine.org/license). The rest was written for this game.

* Godot `lab/live_profile.gd` applies small construction-family coefficients to the packed member and rod arrays just before MODEL loads. These are gameplay estimates: SUV ladder frames carry more load low in the chassis, EV platform reinforcement is between the axles, while classic cars, roadsters and cab-over vehicles use different member distributions. The original net geometry, node masses and panel properties are untouched. No new native binary is required. `tools/test_vehicle_crash_profiles.gd` checks all 42 packed masses and an actual 60 km/h native wall comparison including the same SUV with its v204 coefficients.
