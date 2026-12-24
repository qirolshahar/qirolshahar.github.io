class_name Phone
## v120: the Android phone build. Phones draw the same city with the light (OpenGL ES) renderer, a smaller picture, no
## sun shadows by default, fewer cars and people near the player and 30 frames a second, so the frame time stays even
## (a steady 30 looks smoother on a phone than 60 that drops). The touch buttons are in touch.gd.
## "-- --phone" on a PC starts the same phone setup, for the checks.

const FPS := 30
## picture size steps on a phone (no multisampling: phones pay most for it); the governor goes down them as on a PC
const FINE := [[0.75, Viewport.MSAA_DISABLED], [0.66, Viewport.MSAA_DISABLED], [0.58, Viewport.MSAA_DISABLED],
		[0.5, Viewport.MSAA_DISABLED]]
## frames a second under which the governor takes the next step (the cap is 30)
const PACE := 26.0
const CARS := 12              ## cars and people kept near the player (PC light renderer: 22 and 22)
const PEOPLE := 12
const FAR := 650.0            ## camera's far plane: the fog covers the end
const DRAW := 90.0            ## parked cars drawn this far (PC light renderer: 130 m)

static func on() -> bool:
	return OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--phone")
