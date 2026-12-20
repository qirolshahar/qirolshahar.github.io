# Gentra load coupling

Run from the Godot project directory with imported assets.

    godot --headless -s res://tools/test_feedback.gd
    godot --headless -s res://tools/test_cage.gd
    godot --headless -s res://tools/test_range.gd
    godot --headless -s res://tools/test_parts.gd
    godot --headless -s res://tools/test_repeatability.gd

The Gentra uses the [Chevrolet Uzbekistan Lacetti AT-6 catalogue](https://www.chevrolet.uz/storage/images/price_catalog_uz/5/i6XnG3XRHSBDlFyBi5wYS1zOu04Jju33ia66wvTk.pdf) as a proxy. Curb mass 1265 kg, wheelbase 2.600 m, length 4.515 m, width 1.725 m, height 1.445 m and nominal 195/55 R15 tyre size. These inputs do not specify the stiffness of structural members.

The impact CSV export includes a companion 360 Hz trace. It samples loads at tick ends. Delta momentum includes the instantaneous separation impulse and bottom-out. Rebound reserve is recorded on the last sample only. Force samples alone cannot resolve the separation impulse. A nonzero unresolved energy indicates saturation. Do not use saturated outputs as structural predictions.

The control uses the same launcher, cartridge and hydraulic power limit with
the cage disabled. These are gameplay predictions from Godot 4.8, with
automatic slow motion and zero added payload.

| Scenario | Control stroke (mm) | Coupled stroke (mm) | Control peak (kN) | Coupled peak (kN) |
| --- | ---: | ---: | ---: | ---: |
| 56 km/h full width | 596 | 584 | 366.8 | 354.0 |
| 64 km/h offset | 905 | 926 | 390.9 | 353.2 |
| 72 km/h left post | 1103 | 1137 | 522.5 | 483.6 |
| Roof press | 1113 | 1113 | 171.3 | 85.3 |

The press has a fixed end stop. At 52 kW its time to reach the stop
changes with the load. The offset block consumes 30 kJ over 400 mm
before body loading in this simplified sequential model.

The solver projects the surviving members' axial yield loads
onto the loaded axis and divides by the undeformed section capacity.
This scales 65% of the strip or platen law for the next frame. The other
35% represents packed material. These fractions and the actuator and
barrier parameters are estimates. Cage plastic work is diagnostic only
since the crush integral already includes structural dissipation.

Guided impacts use 360 Hz motion and 180 Hz frame resistance updates. The press samples the cage at 60 Hz. Slow motion changes only tick scheduling in these two modes.

Limitations include estimated material properties,
a quasi-static lattice, approximate node clearance, scripted motion after
door release and unresolved energy at stroke saturation. No Gentra crash
measurements were used to validate these predictions.

v100 calibration: `Cage.FRONT_CALIBRATION` = 1.07 scales the coupled frontal
section capacity so the 56 km/h full-width stroke (584 mm) matches the 585 mm
NHTSA NCAP static crush of a 2004 Chevrolet Malibu (report CAL-04-01).
`Cage.ENGINE` = 0.70 sets the engine-bay block so the 64 km/h offset gives
A-pillar 6.0 cm and footwell about 13.5 cm rearward, against IIHS figures for
the 2005 Suzuki Forenza, the Lacetti/Gentra twin (A-pillar 6 cm, footwell
10-16 cm). The roof press is unchanged.

## v101: dense front soft body and physical part failures

`lab/softbody.gd` adds a 9 x 4 x 5 node dynamic soft body over the front 1.7 m
of the struck Gentra (nodes with mass and velocity, plastic XPBD beams, solid
stack, tearing). It runs at 1000 Hz from first contact until the metal is at
rest, then freezes. Its rear face follows the calibrated cage, so the
measured strokes do not change (56 km/h 584 mm, 64 km/h offset 926 mm). It
only shapes the folds (bonnet tent, wings, bumper) and places the parts.

Part failures (dynamics.gd `_front_parts`), all from the deformed structure:

| part | fails when | first full-width speed |
|---|---|---|
| bumper cover | barrier has pushed it 35 mm onto the beam | 12 km/h |
| cover clips | 100 mm stroke | 20 km/h |
| headlamps | barrier reaches their mounting point | 25 km/h |
| A/C condenser | stack ahead of it is solid (face within 45 mm) | 35 km/h |
| radiator | same, 50 mm further back; then coolant and steam | 35 km/h |
| airbags | 4.0 m/s lost within 50 ms of contact (+10 ms fire) | 16 km/h |
| front tyre | face past the tyre front by its 107 mm sidewall | offset only |

Cost on the CI-class CPU: 150 ms (56 km/h) to 370 ms (110 km/h) in total,
spread over about 1.8 s of slow motion; worst frame 8 to 11 ms.
`tools/test_softbody.gd` checks the thresholds, strokes and the freeze.
