# Finite-element crash of the 350Z

The crush shown in the crash range is computed offline with OpenCourant (the open OpenRadioss fork), not drawn.

    export OC=/path/to/OpenCourant
    export LD_LIBRARY_PATH=$OC/extlib/hm_reader/linux64:$OC/extlib/h3d/lib/linux64 RAD_CFG_PATH=$OC/hm_cfg_files OMP_STACKSIZE=400m
    python3 skin.py ../../models/vehicles/nissan_350z_2003.glb skin.ply 0.017
    mkdir run && python3 deck.py skin.ply run/Z350 0.066
    (cd run && $OC/exec/starter_linux64_gf -i Z350_0000.rad -np 1 && $OC/exec/engine_linux64_gf -i Z350_0001.rad -nt 4)
    python3 frames.py run frames.npz
    python3 field.py frames.npz field.bin 6 ../../models/vehicles/nissan_350z_2003.glb
    EDGE=0.026 node ../fe_morph_350z.mjs ../../models/vehicles/nissan_350z_2003.glb field.bin ../../lab/cars/nissan_350z_2003_crush.glb
    cp field.json ../../lab/cars/nissan_350z_2003_crush.json

Assumptions, not Nissan data: rails, crash boxes, bumper beam, aprons and radiator support use typical
sizes, gauges and steels. The body behind the dash is rigid. The engine bay is a crush spring (0 N up to
0.45 m, then 440-540 kN). The suspension holds the rails vertically at the front axle. There is no tearing.
Python needs numpy scipy trimesh embreex networkx pymeshlab matplotlib.
