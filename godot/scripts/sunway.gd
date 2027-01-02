class_name SunWay
extends Node
## The sun goes its way over Samarkand, and the shade of every house, wall and crown goes with it.
##
## The light worked out in Blender belongs to one place of the sun, where it stands at 9:35. Close to that hour the baked pictures are
## used as they are. At any other hour the shade is worked out here: from how high everything stands (models/samarkand/heights.dat:
## every half metre near by, every 2.5 m further off) a few small pictures are drawn, one a frame, which say for every spot up to what
## height it lies in the shade. All of the city's materials look into the last of them (`sun_sheet` in sam_air.gdshaderinc). It is
## drawn anew about three times a second: by then a shadow has crept on by a few centimetres, nobody sees a step.

const FILE := "res://models/samarkand/heights.dat"
const AREA := Rect2(-4104.0, -7608.0, 9088.0, 10176.0)      ## what the land and the far heights cover
const GROUND := 8.0                 ## metres from one height of the land to the next
const FAR := 2.5
const STEP := 0.3                   ## a height is so many of these, FLOOR of them below nothing: underpasses are cut into the land
const FLOOR := 34
const TILE := 128.0                 ## the near heights come in squares, 256 x 256 numbers each
const WAS := Vector3(0.6862, 0.6293, 0.3649)
const LAT := 0.69203                ## Samarkand, 39.65 degrees north
const DECL := 0.12089               ## a day at the end of March or the middle of September, on which the sun passes just where it stood in Blender
const NOON := 12.5

static var dir := WAS               ## towards the sun, as the materials have it now
static var turned := 0.0            ## 0 the baked light .. 1 the shade worked out here
static var one: SunWay

var city: City
var size := 1024
var wide := 512.0
var far_wide := 2560.0
var pace := 0.3                     ## seconds from one picture to the next
var made := 0                       ## how many pictures so far (for the tests)
var _tiles := {}                    ## square -> [where in the file, how long]
var _file: FileAccess
var _open := {}                     ## the squares near by, unpacked
var _near_img: Image
var _near_tex: ImageTexture
var _far_tex: ImageTexture
var _far_bytes: PackedByteArray
var _far_n := Vector2i.ZERO
var _far_m := FAR
var _land_tex: ImageTexture
var _steps: Array[SubViewport] = []
var _sheet: SubViewport
var _rects: Array[ColorRect] = []   ## of the sheet: near heights, near ground, far heights, far ground
var _corner := Vector2(1e9, 1e9)    ## of the near heights' picture
var _box := {}                      ## what lies in the sheet now: "near", "far" -> its corner
var _todo: Array = []
var _wait := 0.0
var _job_dir := WAS
var _told := Vector3.ZERO
var _first := true


## where the sun stands at an hour of the day
static func at(h: float) -> Vector3:
	var a := deg_to_rad((h - NOON) * 15.0)
	var up := sin(LAT) * sin(DECL) + cos(LAT) * cos(DECL) * cos(a)
	var west := cos(DECL) * sin(a)
	var south := sin(LAT) * cos(DECL) * cos(a) - cos(LAT) * sin(DECL)
	return Vector3(-west, up, south).normalized()


## how far the shade has turned, for trees and fronts whose own shade is known for sixteen turns: radians, clockwise seen from above
static func turn() -> float:
	return angle_difference(atan2(WAS.z, WAS.x), atan2(dir.z, dir.x))


func setup(c: City, level: int) -> void:
	one = self
	city = c
	name = "SunWay"
	dir = WAS
	turned = 0.0
	if not FileAccess.file_exists(FILE):
		return
	_file = FileAccess.open(FILE, FileAccess.READ)
	var head := _file.get_buffer(32).to_int32_array()          # mark, squares, far: across, down, bytes; land: across, down, bytes
	var list := _file.get_buffer(head[1] * 16).to_int32_array()
	var at_ := 32 + head[1] * 16
	_far_n = Vector2i(head[2], head[3])
	_far_bytes = _file.get_buffer(head[4]).decompress(head[2] * head[3] * 2, FileAccess.COMPRESSION_DEFLATE)
	var land := _file.get_buffer(head[7]).decompress(head[5] * head[6] * 4, FileAccess.COMPRESSION_DEFLATE)
	at_ += head[4] + head[7]
	for i in head[1]:
		_tiles[Vector2i(list[i * 4], list[i * 4 + 1])] = [at_ + list[i * 4 + 2], list[i * 4 + 3]]
	var far := Image.create_from_data(head[2], head[3], false, Image.FORMAT_RG8, _far_bytes)
	if Phone.on():                              # (v166: every five metres will do there: 45 MB less)
		far.resize(_far_n.x / 2, _far_n.y / 2, Image.INTERPOLATE_NEAREST)
		_far_m = FAR * 2.0
		_far_n = far.get_size()
		_far_bytes = far.get_data()
	_far_tex = ImageTexture.create_from_image(far)
	_land_tex = ImageTexture.create_from_image(Image.create_from_data(head[5], head[6], false, Image.FORMAT_RF, land))
	_near_img = Image.create(1024, 1024, false, Image.FORMAT_RG8)
	_near_tex = ImageTexture.create_from_image(_near_img)
	set_level(level)


## the light notebook works with a quarter of the spots
func set_level(level: int) -> void:
	if _file == null:
		return
	var n := 512 if level < 2 else 1024
	pace = 0.4 if level < 2 else 0.3
	if n == size and _sheet:
		return
	size = n
	for v in _steps:
		v.queue_free()
	_steps.clear()
	_rects.clear()
	if _sheet:
		_sheet.queue_free()
	for i in 2:
		var v := _view(size)
		_rect(v, "sun_first", Vector2.ZERO)
		_rect(v, "sun_next", Vector2.ZERO)
		_steps.append(v)
	_sheet = _view(size * 2)
	_sheet.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	for i in 4:
		_rects.append(_rect(_sheet, "sun_last", Vector2(i % 2, i / 2) * size))
		(_rects[i].material as ShaderMaterial).set_shader_parameter("ground", i % 2 == 1)
	for i in 2:
		_mat_of(_steps[i], 1).set_shader_parameter("was", _steps[1 - i].get_texture())
		_mat_of(_steps[i], 1).set_shader_parameter("far_sheet", _sheet.get_texture())
	_box = {}
	_todo.clear()
	turned = 0.0
	_told = Vector3.ZERO
	city.tell(&"turned", 0.0)
	city.tell(&"sun_sheet", _sheet.get_texture())


func _view(n: int) -> SubViewport:
	var v := SubViewport.new()
	v.size = Vector2i(n, n)
	v.disable_3d = true
	v.transparent_bg = true
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	v.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(v)
	return v


func _rect(v: SubViewport, shader: String, at_: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.position = at_
	r.size = Vector2(size, size)
	r.visible = false
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.set_shader_parameter("size", float(size))
	if shader != "sun_next":
		m.set_shader_parameter("land", _land_tex)
		m.set_shader_parameter("land_box", _box_of(AREA, Vector2(_land_tex.get_width(), _land_tex.get_height()), GROUND, true))
	r.material = m
	v.add_child(r)
	return r


func _mat_of(v: SubViewport, i: int) -> ShaderMaterial:
	return (v.get_child(i) as ColorRect).material


## (the land's numbers stand on the corners of its squares, not in their middles)
func _box_of(a: Rect2, n: Vector2, step_: float, on_corners := false) -> Vector4:
	var c := a.position - Vector2.ONE * (step_ * 0.5 if on_corners else 0.0)
	return Vector4(c.x, c.y, 1.0 / (n.x * step_), 1.0 / (n.y * step_))


## once a frame. want: where the sun stands now; eye: what is looked from
func step(dt: float, want: Vector3, eye: Vector3) -> void:
	if _file == null:
		return
	if want.y < 0.105:                                         # (lower than six degrees: its light is all but gone, the shade does not run off to the horizon)
		var flat := Vector2(want.x, want.z).normalized() * 0.99447
		want = Vector3(flat.x, 0.105, flat.y)
	var off := rad_to_deg(want.angle_to(WAS))
	if off < 1.0:
		if turned > 0.0:
			turned = 0.0
			dir = WAS
			_told = Vector3.ZERO
			_todo.clear()
			city.tell(&"turned", 0.0)
			city.tell(&"to_sun", WAS)
		return
	_wait -= dt
	if _todo.is_empty():
		var c := (Vector2(eye.x, eye.z) / TILE).round() * TILE - Vector2.ONE * wide * 0.5
		if _wait > 0.0 and c == _box.get("near", c) and not _first:
			return
		_wait = pace
		_job_dir = want
		var f := (Vector2(eye.x, eye.z) / 320.0).round() * 320.0 - Vector2.ONE * far_wide * 0.5
		if not _box.has("far") or made % 3 == 0 or f != _box.far:
			_plan("far", f, far_wide)
		_plan("near", c, wide)
	# the first pictures all at once: nothing is seen of the city yet, or the hour has just been changed
	var go := _todo.pop_front() as Callable
	go.call()


func _plan(what: String, corner: Vector2, metres: float) -> void:
	var far := what == "far"
	var st := metres / size
	var flat := Vector2(_job_dir.x, _job_dir.z)
	var fall := _job_dir.y / flat.length()
	var d := flat.normalized()
	var turns := 3 if far or size < 1024 else 4                # 64 or 256 steps
	_todo.append(func() -> void:
		if not far and corner != _corner:
			_gather(corner)
		var m := _mat_of(_steps[0], 0)
		m.set_shader_parameter("tops", _far_tex if far else _near_tex)
		m.set_shader_parameter("tops_box", _box_of(AREA, Vector2(_far_n), _far_m) if far else Vector4(corner.x, corner.y, 1.0 / wide, 1.0 / wide))
		m.set_shader_parameter("apart", far)
		m.set_shader_parameter("corner", corner)
		m.set_shader_parameter("wide", metres)
		m.set_shader_parameter("way", d * st)
		m.set_shader_parameter("drop", fall * st)
		_draw(_steps[0], 0))
	for i in range(1, turns):
		_todo.append(func() -> void:
			var v := _steps[i % 2]
			var m := _mat_of(v, 1)
			var k := pow(4.0, i)
			m.set_shader_parameter("way", d * k)
			m.set_shader_parameter("drop", fall * st * k)
			# whatever stands further off than these steps go is in the picture of the wider country
			var last: bool = not far and i == turns - 1 and _box.has("far")
			m.set_shader_parameter("beyond", st * k * 4.0 * fall if last else 0.0)
			if last:
				m.set_shader_parameter("far_at", Vector4(corner.x + d.x * st * k * 4.0 - _box.far.x, corner.y + d.y * st * k * 4.0 - _box.far.y, metres, far_wide))
			_draw(v, 1))
	_todo.append(func() -> void:
		var from := _steps[(turns - 1) % 2]
		for i in 4:
			_rects[i].visible = (i >= 2) == far
			if _rects[i].visible:
				var m := _rects[i].material as ShaderMaterial
				m.set_shader_parameter("was", from.get_texture())
				m.set_shader_parameter("corner", corner)
				m.set_shader_parameter("wide", metres)
				m.set_shader_parameter("drop", fall * st)
		_sheet.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE if _box.is_empty() else SubViewport.CLEAR_MODE_NEVER
		_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
		_box[what] = corner
		city.tell(&"sun_far" if far else &"sun_near", Vector4(corner.x, corner.y, metres, float(size)))
		if not far:
			made += 1
			_tell(_job_dir))


func _tell(d: Vector3) -> void:
	dir = d
	turned = smoothstep(1.2, 5.0, rad_to_deg(d.angle_to(WAS)))
	_first = false
	city.tell(&"to_sun", d)
	city.tell(&"turned", turned)
	city.tell(&"turn_by", turn())


func _draw(v: SubViewport, which: int) -> void:
	for i in v.get_child_count():
		(v.get_child(i) as ColorRect).visible = i == which
	v.render_target_update_mode = SubViewport.UPDATE_ONCE


## all at once, for an hour that jumps (a picture, a test, the menu): takes some frames
func hurry(want: Vector3, eye: Vector3) -> void:
	_todo.clear()
	_wait = 0.0
	_first = true
	step(0.0, want, eye)


## the heights of the squares round about, side by side
func _gather(corner: Vector2) -> void:
	_corner = corner
	var n := int(wide / TILE)
	var from := Vector2i((corner / TILE).round())
	var keep := {}
	for j in n:
		for i in n:
			var k := from + Vector2i(i, j)
			var im: Image = _open.get(k)
			if im == null:
				if _tiles.has(k):
					_file.seek(_tiles[k][0])
					im = Image.create_from_data(256, 256, false, Image.FORMAT_RG8, _file.get_buffer(_tiles[k][1]).decompress(131072, FileAccess.COMPRESSION_DEFLATE))
				else:
					im = Image.create(256, 256, false, Image.FORMAT_RG8)
					im.fill(Color8(FLOOR, 0, 0))
			keep[k] = im
			_near_img.blit_rect(im, Rect2i(0, 0, 256, 256), Vector2i(i, j) * 256)
	_open = keep
	_near_tex.update(_near_img)


## what of the sun gets to a place, reckoned from the same heights: 0..1 (for the lens, and for the light on people and cars)
static func clear(x: float, y: float, z: float) -> float:
	return 1.0 if one == null or one._file == null else one._clear(x, y, z)


func _clear(x: float, y: float, z: float) -> float:
	var flat := Vector2(dir.x, dir.z).length()
	var ux := dir.x / flat
	var uz := dir.z / flat
	var fall := dir.y / flat
	var t := 1.5
	var light := 1.0
	for i in 15:
		var px := x + ux * t
		var pz := z + uz * t
		var a := int((px - AREA.position.x) / _far_m)
		var b := int((pz - AREA.position.y) / _far_m)
		if a < 0 or b < 0 or a >= _far_n.x or b >= _far_n.y:
			break
		var k := (b * _far_n.x + a) * 2
		var h := (_far_bytes[k] - FLOOR) * STEP
		var crown := (_far_bytes[k + 1] - FLOOR) * STEP
		if h > 48.0:
			h = 48.0 + (h / STEP - 160.0) * 3.5      # (towers in coarser steps)
		if h > 0.5 or crown > 0.5:
			var over := y + fall * t - City.hy(px, pz)
			light -= 0.5 if h > over else 0.4 if crown > over else 0.0
			if light <= 0.0:
				return 0.0
		t += 1.6 + t * 0.16
	return light
