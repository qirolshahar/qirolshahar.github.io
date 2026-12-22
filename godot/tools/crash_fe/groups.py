# Panel group of each visible mesh of nissan_350z_2003.glb (mesh numbers in trimesh order).
# 0 body shell, 1 front bumper, 2/3 left/right front wing with its flare, 4 bonnet, 5/6 left/right door,
# 7 rear bumper, 8 windscreen, 9/10 left/right door glass, 11 rear glass, 12 rear wing
SHELL, BUMPER, WING_L, WING_R, HOOD, DOOR_L, DOOR_R, REAR, WIND, GLASS_L, GLASS_R, BACK, SPOILER = range(13)
_front = {7, 8, 9, 10, 13, 14, 15, 16, 17, 18, 19, 20}
_rear = {60, 61, 62, 63, 64, 73, 136, 137, 138, 139, 184, 185, 204, 205, 206, 207, 208, 209, 210, 211, 212}
def group_of(name):
    if name in ("D_L_19", "D_R_19"): return GLASS_L if name == "D_L_19" else GLASS_R
    if name.startswith("D_"): return DOOR_L if name.startswith("D_L") else DOOR_R
    if not name.startswith('Body_'): return SHELL
    k = int(name.split('_')[1])
    if k in _front: return BUMPER
    if k in _rear: return REAR
    if k in (28, 29, 30, 31): return WING_L
    if k in (24, 25, 26, 27): return WING_R
    if k == 186: return HOOD
    if k == 145: return WIND
    if k in (21, 22, 23): return SPOILER
    return SHELL
