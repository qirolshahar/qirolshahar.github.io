# Finite-element crashes of the 350Z

Everything the crash range shows of this car's damage is computed offline with OpenCourant (the open
OpenRadioss fork): one model of the whole car, one run per load case. The game only looks the results up.

    export OC=/path/to/OpenCourant
    export LD_LIBRARY_PATH=$OC/extlib/hm_reader/linux64:$OC/extlib/h3d/lib/linux64 RAD_CFG_PATH=$OC/hm_cfg_files OMP_STACKSIZE=400m
    GLB=../../models/vehicles/nissan_350z_2003.glb
    python3 wrap.py $GLB car_wrap.ply                      # closed outer shell of the visible car, panel by panel
    for c in front side press drop tail flank ctrl; do python3 skin.py $c skin_$c.npz; done
    for c in offset post post_l; do cp skin_front.npz skin_$c.npz; done

    # one run; NAME CASE SPEED(m/s) END(s) K
    #   front front 28 0.070 14     rigid wall at 101 km/h
    #   press press 12 0.075 12     plate from above
    #   drop  drop  20 0.055 12     on the wheels from 20 m
    #   slam  drop  44 0.034 12     on the wheels from 100 m
    #   side  side  18 0.060 12     1500 kg ram into the left door
    #   tail  tail  24 0.065 12     rigid wall from behind
    #   offset offset 25 0.075 12   rigid block over the left 40 % of the front
    #   post  post  24 0.075 12     steel post, 0.48 m, in the middle
    #   post_l post_l 24 0.075 12   the same post 0.45 m to the left
    #   flank flank 16 0.055 12     flat on its left side on the road
    mkdir r_$NAME && python3 deck.py $CASE skin_$CASE.npz r_$NAME/Z350 $SPEED $END
    (cd r_$NAME && $OC/exec/starter_linux64_gf_sp -i Z350_0000.rad -np 1 && $OC/exec/engine_linux64_gf_sp -i Z350_0001.rad -nt 4)
    python3 frames.py r_$NAME f_$NAME.npz && python3 view.py r_$NAME f_$NAME.npz look.png 10,20 skin front

    python3 ctrl.py                                        # control surface every case is transferred to (takes the wheels from r_drop)
    python3 transfer.py $CASE r_$NAME f_$NAME.npz $K t_$NAME    # displacement, strain, broken joints, work at K crush depths
    python3 pack.py ../../lab/cars/nissan_350z_2003_fe.dat front=t_front press=t_press drop=t_drop slam=t_slam side_l=t_side \
        tail=t_tail offset=t_offset post=t_post post_l=t_post_l flank_l=t_flank
    node ../fe_bind_350z.mjs $GLB ctrl.bin ../../lab/cars/nissan_350z_2003_fe.glb

The model: outer panels cut from the visible car (0.8 mm steel; FRP bumper covers and wing; laminated screen;
toughened door glass), rails, crash boxes, aprons, sills, pillars, roof rails and bows, roll cage, door beams,
floor, firewall, engine block, aluminium rims and pressurised tyres. Panels are spot-welded or hinged to the
structure; bumper covers hang on clips and the wheels on arms, ball joints and struts, all of which can break.
Steel tears, FRP cracks and glass shatters when an element passes its failure strain.

The `.dat` file is a JSON header and one gzip block per case (displacements to 1/2048 m), read when a test first
needs that case. Two more header entries: `shade`, a light copy of the control surface that throws the car's
shadow in place of its 700,000 triangles, and `touch`, the points of that surface a rolling or falling car can
land on. `energy.py` takes the work done on the car at every depth from the run's energy history.

In the game (`lab/dynamics.gd`, `lab/vehicle.gd`, `lab/fe.gdshaderinc`) the crush depth, or for a landing the
time since contact, picks the shape. The nose folds along the work curve of its run, so speed, depth and energy
agree; off the middle line the car also turns and drifts as it did in the run. A test faster than its run folds no
deeper than the run did and meets a load as much higher; the energy the metal of the run did not take is reported
apart. A car that falls from the broken
bridge, the loop, the magnet, a jump or the storm (`lab/fe_fall.gd`) is a rigid body whose faces give way with
the resistance of the runs: whichever face meets the ground takes the work, the points it stands on move with the
computed surface, and the metal never takes more than the contacts have put in. A bumper cover that has lost enough clips becomes a rigid body hung on
the clips that are left, each of which lets go when overloaded; a wheel whose links have all failed rolls away.

Assumptions, not Nissan data: sections, gauges, steels and joint strengths are typical values. Every depth of
a case comes from one fast run, so slower tests show the same shape at their own depth; landings are scaled
between the two computed falls. The right side, the right post and the right-hand landing are the left ones mirrored.

Python needs numpy scipy trimesh embreex pymeshlab matplotlib; node needs @gltf-transform.
