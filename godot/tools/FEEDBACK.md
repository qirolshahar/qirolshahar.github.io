# Gentra load coupling

Run from the Godot project directory with imported assets.

    godot --headless -s res://tools/test_feedback.gd
    godot --headless -s res://tools/test_cage.gd
    godot --headless -s res://tools/test_range.gd

The control uses the same launcher, cartridge and hydraulic power limit with
the cage disabled. These are gameplay predictions from Godot 4.8, with
automatic slow motion and zero added payload.

| Scenario | Control stroke (mm) | Coupled stroke (mm) | Control peak (kN) | Coupled peak (kN) |
| --- | ---: | ---: | ---: | ---: |
| 56 km/h full width | 596 | 614 | 376.9 | 346.2 |
| 64 km/h offset | 908 | 969 | 403.2 | 347.5 |
| 72 km/h left post | 1103 | 1187 | 536.8 | 473.3 |
| Roof press | 1086 | 1086 | 172.9 | 85.8 |

The press has a fixed end stop. At 52 kW its time to reach the stop
changes with the load. The offset block consumes 30 kJ over 400 mm
before body loading in this simplified sequential model.

Each simulation frame projects the surviving members' axial yield loads
onto the loaded axis and divides by the undeformed section capacity.
This scales 65% of the strip or platen law for the next frame. The other
35% represents packed material. These fractions and the actuator and
barrier parameters are estimates. Cage plastic work is diagnostic only
since the crush integral already includes structural dissipation.

Limitations include staggered updates (results can vary with slow motion),
a quasi-static lattice, approximate node clearance, scripted motion after
door release and unresolved energy at stroke saturation. No Gentra crash
measurements were used to validate these predictions.
