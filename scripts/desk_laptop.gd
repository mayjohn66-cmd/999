extends Node3D
class_name DeskLaptop
## ADR-028 rev. A (방식 A): the real 3D laptop on the room-302 desk. The LaptopOS screen is
## rendered live into a SubViewport and shown on the lid's display quad; mouse input is
## forwarded by ray → display plane → pixel. The bezel post-it is a second tiny viewport
## stuck on the lid's outer top-right corner. The lid really closes for the sleep sequence.

const UISkin = preload("res://scripts/ui_skin.gd")

const W := 0.86          # base/lid width
const D := 0.58          # base depth
const BASE_H := 0.034
const LID_H := 0.56
const LID_T := 0.022
const DISP := Vector2(0.80, 0.485)   # display quad (904:548 ≈ 1.65)
const DISP_Y := 0.296                # display centre on the lid
const OPEN_DEG := -14.0              # lid leans back
const CLOSED_DEG := 89.0
const SCALE_UI := 1.5                # viewport renders the 904×548 UI at 1.5× for crisp zoom-in
# Clear acrylic memo board clipped to the lid's right edge (like a monitor side memo bar):
# index flags on top, then the live post-it, then a scribbled orange note, all stacked.
const BOARD_W := 0.2
const BOARD_GAP := 0.012

var os: LaptopOS
var lid: Node3D
var display: MeshInstance3D
var vp := SubViewport.new()
var _postit_vp := SubViewport.new()
var _postit_lines: Array[Label] = []
var _postit_cache := ""
var _powered := false
var _held := false
var _lid_tw: Tween
var _poll := 0.0

func _ready() -> void:
	vp.size = Vector2i(roundi(LaptopOS.SCREEN.size.x * SCALE_UI), roundi(LaptopOS.SCREEN.size.y * SCALE_UI))
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.gui_embed_subwindows = true
	add_child(vp)
	_build_body()
	_build_postit()

func _mat(c: Color, rough := 0.0) -> Material:
	return ToonFactory.make_toon_mat(c, rough)

func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

func _build_body() -> void:
	var shell := _mat(Color("#2c3038"), 0.01)
	var deck := _mat(Color("#3a3f49"), 0.0)
	var keys := _mat(Color("#16181d"), 0.0)
	var pad := _mat(Color("#4a505c"), 0.0)
	_box(self, Vector3(W, BASE_H, D), shell, Vector3(0, BASE_H * 0.5, 0))
	_box(self, Vector3(W - 0.05, 0.004, D - 0.05), deck, Vector3(0, BASE_H + 0.001, 0))
	# keyboard: 5 rows of key strips + touchpad
	for r in 5:
		_box(self, Vector3(W - 0.14, 0.006, 0.042), keys, Vector3(0, BASE_H + 0.003, -D * 0.5 + 0.075 + r * 0.054))
	_box(self, Vector3(0.24, 0.005, 0.13), pad, Vector3(0, BASE_H + 0.003, D * 0.5 - 0.1))
	# lid on a hinge at the back edge
	lid = Node3D.new()
	lid.position = Vector3(0, BASE_H, -D * 0.5 + 0.01)
	lid.rotation_degrees.x = OPEN_DEG
	add_child(lid)
	_box(lid, Vector3(W, LID_H, LID_T), shell, Vector3(0, LID_H * 0.5, 0))
	_box(lid, Vector3(W * 0.6, 0.03, 0.03), _mat(Color("#20232a"), 0.0), Vector3(0, 0.0, 0))
	var bez := _box(lid, Vector3(W - 0.02, LID_H - 0.02, 0.002), _mat(Color("#111318"), 0.0), Vector3(0, LID_H * 0.5, LID_T * 0.5 + 0.001))
	bez.name = "Bezel"
	display = MeshInstance3D.new()
	display.name = "Display"
	var q := QuadMesh.new()
	q.size = DISP
	display.mesh = q
	display.position = Vector3(0, DISP_Y, LID_T * 0.5 + 0.0035)
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_texture = vp.get_texture()
	sm.albedo_color = Color(1.12, 1.12, 1.12)
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	display.material_override = sm
	lid.add_child(display)
	# small webcam dot
	_box(lid, Vector3(0.012, 0.012, 0.002), _mat(Color("#3b4252"), 0.0), Vector3(0, LID_H - 0.02, LID_T * 0.5 + 0.003))

func _build_postit() -> void:
	_postit_vp.size = Vector2i(176, 177)
	_postit_vp.transparent_bg = true
	_postit_vp.disable_3d = true
	_postit_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_postit_vp)
	var p := UISkin.image("ui_postit_bezel", Vector2(176, 177), TextureRect.STRETCH_SCALE)
	p.size = Vector2(176, 177)
	_postit_vp.add_child(p)
	var v := VBoxContainer.new()
	v.position = Vector2(22, 46)
	v.size = Vector2(140, 110)
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	for i in 3:
		var l := UISkin.text("", 16 if i == 0 else 15, Color("#2b2f3a"))
		v.add_child(l)
		_postit_lines.append(l)
	var board := _build_memo_board()
	var quad := MeshInstance3D.new()
	quad.name = "BezelPostit"
	var qm := QuadMesh.new()
	qm.size = Vector2(0.19, 0.19)
	quad.mesh = qm
	quad.position = Vector3(0, LID_H - 0.165, 0.006)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	sm.alpha_scissor_threshold = 0.4
	sm.albedo_texture = _postit_vp.get_texture()
	sm.albedo_color = Color(0.93, 0.93, 0.9)
	quad.material_override = sm
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board.add_child(quad)

func _build_memo_board() -> Node3D:
	var board := Node3D.new()
	board.name = "MemoBoard"
	board.position = Vector3(W * 0.5 + BOARD_GAP + BOARD_W * 0.5, 0, 0)
	lid.add_child(board)
	# acrylic plate + two clips biting the lid edge
	var acrylic := StandardMaterial3D.new()
	acrylic.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	acrylic.albedo_color = Color(0.86, 0.93, 1.0, 0.22)
	acrylic.roughness = 0.1
	acrylic.metallic_specular = 0.8
	var plate := _box(board, Vector3(BOARD_W, LID_H - 0.01, 0.006), acrylic, Vector3(0, LID_H * 0.5, 0))
	plate.name = "Acrylic"
	var rim := StandardMaterial3D.new()
	rim.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rim.albedo_color = Color(0.9, 0.96, 1.0, 0.45)
	_box(board, Vector3(BOARD_W, 0.006, 0.008), rim, Vector3(0, LID_H - 0.008, 0))
	_box(board, Vector3(BOARD_W, 0.006, 0.008), rim, Vector3(0, 0.012, 0))
	var clip := _mat(Color("#c9ced6"), 0.0)
	for y in [LID_H * 0.78, LID_H * 0.22]:
		_box(board, Vector3(0.05, 0.05, LID_T + 0.014), clip, Vector3(-BOARD_W * 0.5 - BOARD_GAP * 0.5, y, -LID_T * 0.5 + 0.003))
	# index flags: two columns of sticky tabs
	var flags := ["#ff6b8b", "#ffd43b", "#ff922b", "#74c0fc", "#8ce99a", "#e599f7"]
	for i in flags.size():
		var f := _paper(Color(flags[i]), Vector2(0.05, 0.016))
		f.position = Vector3(-BOARD_W * 0.5 + 0.034, LID_H - 0.03 - i * 0.019, 0.005)
		board.add_child(f)
	# orange note under the live post-it, with handwritten scribble lines
	var note := _paper(Color("#ffb37a"), Vector2(0.17, 0.15))
	note.position = Vector3(0.006, LID_H - 0.36, 0.005)
	board.add_child(note)
	var ink := _flat(Color("#5c3b24"))
	for i in 5:
		var line := MeshInstance3D.new()
		var lm := QuadMesh.new()
		lm.size = Vector2(0.11 - (i % 3) * 0.02, 0.006)
		line.mesh = lm
		line.material_override = ink
		line.position = Vector3(-0.01 + (i % 3) * -0.008, 0.05 - i * 0.024, 0.001)
		note.add_child(line)
	# white checklist note at the bottom
	var memo := _paper(Color("#f7f4ec"), Vector2(0.17, 0.1))
	memo.position = Vector3(0.006, LID_H - 0.5, 0.005)
	board.add_child(memo)
	for i in 3:
		var line := MeshInstance3D.new()
		var lm := QuadMesh.new()
		lm.size = Vector2(0.1, 0.005)
		line.mesh = lm
		line.material_override = _flat(Color("#6b7280"))
		line.position = Vector3(0.008, 0.025 - i * 0.022, 0.001)
		memo.add_child(line)
	return board

func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m

func _paper(c: Color, size: Vector2) -> MeshInstance3D:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	q.mesh = qm
	q.material_override = _flat(c * Color(0.93, 0.93, 0.9))
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return q

## Takes the LaptopOS screen (created by IncHUD) into this laptop's viewport.
func mount(screen: LaptopOS) -> void:
	os = screen
	if os.get_parent():
		os.reparent(vp, false)
	else:
		vp.add_child(os)
	os.position = Vector2.ZERO
	os.scale = Vector2.ONE * SCALE_UI

func set_powered(on: bool) -> void:
	_powered = on
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on:
		_postit_cache = ""
		_refresh_postit()

func open_lid() -> void:
	if _lid_tw:
		_lid_tw.kill()
	lid.rotation_degrees.x = OPEN_DEG

## 0.35s: screen powers off, lid comes down — 탁!
func close_lid() -> void:
	if os:
		os.close_lid()
	if _lid_tw:
		_lid_tw.kill()
	_lid_tw = create_tween()
	_lid_tw.tween_interval(0.06)
	_lid_tw.tween_property(lid, "rotation_degrees:x", CLOSED_DEG, 0.29).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_lid_tw.tween_callback(Sfx.play_laptop_close)

func _process(delta: float) -> void:
	if not _powered:
		return
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.4
		_refresh_postit()

func _refresh_postit() -> void:
	var m: Dictionary = GameState.get_laptop_model()
	var lines: Array = m.get("postit_lines", [])
	var key := "|".join(lines.map(func(x): return str(x)))
	if key == _postit_cache:
		return
	_postit_cache = key
	for i in _postit_lines.size():
		_postit_lines[i].text = str(lines[i]) if i < lines.size() else ""
	_postit_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

## Display hit for a screen-space mouse position → UI pixel (or (-1,-1) when it misses).
func screen_pixel(cam: Camera3D, mouse: Vector2, clamp_inside := false) -> Vector2:
	var from := cam.project_ray_origin(mouse)
	var dir := cam.project_ray_normal(mouse)
	var inv := display.global_transform.affine_inverse()
	var o := inv * from
	var d := inv.basis * dir
	if absf(d.z) < 1e-6:
		return Vector2(-1, -1)
	var t := -o.z / d.z
	if t <= 0.0:
		return Vector2(-1, -1)
	var hit := o + d * t
	var uv := Vector2(hit.x / DISP.x + 0.5, 0.5 - hit.y / DISP.y)
	if clamp_inside:
		uv = uv.clamp(Vector2.ZERO, Vector2.ONE)
	elif uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
		return Vector2(-1, -1)
	return uv * Vector2(vp.size)

## Forwards a mouse event onto the display. Returns false when it missed the screen.
func forward(event: InputEvent, cam: Camera3D) -> bool:
	if event is InputEventMouse:
		var px := screen_pixel(cam, event.position, _held)
		if px.x < 0.0:
			return false
		var e: InputEventMouse = event.duplicate()
		e.position = px
		e.global_position = px
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_held = (e as InputEventMouseButton).pressed
		vp.push_input(e, true)
		return true
	vp.push_input(event, true)
	return true

## Camera pose that frames the lid face-on (LAPTOP_FOCUS): the whole display plus the
## memo board with its post-its, with a little desk margin around.
func focus_transform(fov_deg: float, aspect: float, fill := 0.84) -> Transform3D:
	var xf := display.global_transform
	var sx := xf.basis.x.length()
	var sy := xf.basis.y.length()
	# frame rect in display-local units: lid left edge … board right edge, lid bottom … top
	var left := -W * 0.5
	var right := W * 0.5 + BOARD_GAP + BOARD_W
	var bottom := -DISP_Y
	var top := LID_H - DISP_Y
	var centre_local := Vector3((left + right) * 0.5, (bottom + top) * 0.5, 0)
	var c := xf * centre_local
	var n := xf.basis.z.normalized()
	var up := xf.basis.y.normalized()
	var w := (right - left) * sx
	var h := (top - bottom) * sy
	var tv := tan(deg_to_rad(fov_deg) * 0.5)
	var dist := maxf(h * 0.5 / (tv * fill), w * 0.5 / (tv * aspect * fill))
	return Transform3D.IDENTITY.translated(c + n * dist).looking_at(c, up)

## World AABB of the laptop body (for picking).
func world_aabb() -> AABB:
	var a := AABB()
	var first := true
	for m in find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		a = b if first else a.merge(b)
		first = false
	return a
