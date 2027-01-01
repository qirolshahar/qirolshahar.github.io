# The hero (v151)

The hero is made anew after the owner's picture of him: body, face, hair, vest, chain, tattoos, watch, jeans and shoes.
Work folder `hum/` (see the paths at the head of each script); pictures of the owner stay out of the repository.

Order: `all.sh` (`shape` → `skel` → `head` → `jeans` → `tank` → `vestout` → `skin`) → `hair.py`, `metal.py` → `togame.sh` (`glb.py`, `texout.py`, import).

- `human.py`, `shape.py`: the MakeHuman base body (CC0) with his build; `skel.py`, `rig.py`: the game's own bones at this body's joints, twist bones in
  both forearms, weights. Centimetre bones under a root of 0.01, turned like the motion library's: its clips are laid on as they are.
- `tank.py`, `xpbd.py`: the ribbed vest is cut on the body and hung on it as cloth; the folds come from the extra length. `vestout.py` bakes it down.
- `tat.py`: the ink is taken off the owner's picture as flat strips and laid round both arms.
- `glb.py`: one file with all parts, cloth bones for the vest's hem (`Etak_*`), the thighs (`Son_*`) and the trouser legs (`Pocha_*`), and socks.
- `grips.py`: closes the real skinned hands on the real gun models until the skin lies on them → `models/qahramon/ushlash.json`; `gripview.py` shows it.

In the game:

- `scripts/qahramon_qurol.gd`: rifle and pistol: carried, run with, aimed along the eye, recoil, reloading. Both hands stay on the gun, elbows and knees
  bend only where they can.
- `scripts/qahramon_libos.gd`, `shaders/qahramon.gdshader`: the surfaces, and the cloth that sways with the step.
- `scripts/qahramon_fizika.gd`: spring bones; the hem lies on hips and thighs (`_body`), so a raised knee lifts it.
- `scripts/qahramon_koz.gd`: blinking and small movements of the eyes.

To look at him: `lab.sh TAG OUT.jpg "name:gun:aim:speed:bone-or-height:angle:elevation:distance:frames[:pitch];…"` on a bare floor (`tools/herolab.gd`),
`pic.sh TAG idle,walk,run,ak_aim OUT.jpg` in the city (`tools/herotest.gd`).
