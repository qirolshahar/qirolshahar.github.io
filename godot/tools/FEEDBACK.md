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
| 56 km/h full width | 596 | 613 | 366.8 | 337.4 |
| 64 km/h offset | 905 | 958 | 390.9 | 351.2 |
| 72 km/h left post | 1103 | 1172 | 522.5 | 472.5 |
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
