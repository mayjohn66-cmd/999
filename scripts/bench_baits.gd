extends Node3D
class_name BenchBaits
## ADR-026: today's baits sit on the bench at the bottom-left of the park view.
## One representative 3D bait per kind (max 4) next to a kraft paper bag, with a
## hand-written "×N". Click a bait = select it; click the plaza / Space = throw.

const Bait = preload("res://scripts/bait_visual.gd")
const MAX_KINDS := 4
const PICK_RADIUS := 58.0   # generous screen-space hitbox (px at 720p)
const ROOT_POS := Vector3(-2.45, 0.0, 7.7)
const ITEM_GAP := 0.42

var _items: Array[Dictionary] = []
var _hover_id := ""
var _bag: Node3D
var _t := 0.0

static func _cal(screen: Color) -> Color:
	# Toon lighting renders ~5x in linear space; convert a desired on-screen color to albedo.
	var l := screen.srgb_to_linear()
	return Color(l.r / 5.0, l.g / 5.0, l.b / 5.0).linear_to_srgb()

func _ready() -> void:
	position = ROOT_POS
	rotation_degrees.y = 14.0
	var wood := ToonFactory.make_toon_mat(_cal(Color("#b07a45")), 0.02)
	var wood_dark := ToonFactory.make_toon_mat(_cal(Color("#7a5230")), 0.02)
	_add_box(Vector3(2.15, 0.09, 0.62), wood, Vector3(0.55, 0.66, 0))
	_add_box(Vector3(2.15, 0.05, 0.08), wood_dark, Vector3(0.55, 0.60, 0.27))
	for x in [-0.4, 1.5]:
		_add_box(Vector3(0.12, 0.62, 0.5), wood_dark, Vector3(x, 0.31, 0))

	# Kraft paper bag, slightly crumpled open top.
	_bag = Node3D.new()
	_bag.position = Vector3(-0.32, 0.705, -0.02)
	_bag.rotation_degrees = Vector3(0, -18, 3)
	add_child(_bag)
	var kraft := ToonFactory.make_toon_mat(_cal(Color("#c89b62")), 0.022)
	var kraft_in := ToonFactory.make_toon_mat(_cal(Color("#8c6a40")), 0.0)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.34, 0.4, 0.22)
	body.mesh = bm
	body.material_override = kraft
	body.position.y = 0.2
	_bag.add_child(body)
	var mouth := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.3, 0.02, 0.18)
	mouth.mesh = mm
	mouth.material_override = kraft_in
	mouth.position.y = 0.405
	_bag.add_child(mouth)
	for side in [-1, 1]:
		var flap := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.34, 0.09, 0.012)
		flap.mesh = fm
		flap.material_override = kraft
		flap.position = Vector3(0, 0.43, side * 0.115)
		flap.rotation_degrees.x = side * 24
		_bag.add_child(flap)

	for i in MAX_KINDS:
		var holder := Node3D.new()
		holder.position = Vector3(0.12 + i * ITEM_GAP, 0.71, 0.02)
		add_child(holder)
		var glow := MeshInstance3D.new()
		var disk := CylinderMesh.new()
		disk.top_radius = 0.19
		disk.bottom_radius = 0.19
		disk.height = 0.012
		glow.mesh = disk
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.albedo_color = Color(1.0, 0.86, 0.25, 0.8)
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.material_override = gm
		glow.position.y = 0.006
		holder.add_child(glow)
		var mesh := MeshInstance3D.new()
		mesh.scale = Vector3.ONE
		holder.add_child(mesh)
		var label := Label3D.new()
		label.font = preload("res://assets/fonts/Jua-Regular.ttf")
		label.font_size = 56
		label.pixel_size = 0.0034
		label.outline_size = 14
		label.modulate = Color("#20283c")
		label.outline_modulate = Color("#fff8eb")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = false
		label.position = Vector3(0.07, 0.045, 0.25)
		holder.add_child(label)
		holder.visible = false
		_items.append({"holder": holder, "mesh": mesh, "glow": glow, "label": label, "id": "", "lift": 0.0})

	GameState.state_changed.connect(refresh)
	GameState.phase_changed.connect(func(_p): refresh())
	refresh()

func _add_box(sz: Vector3, mat: Material, pos: Vector3) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.material_override = mat
	m.position = pos
	add_child(m)

func refresh() -> void:
	var park: bool = GameState.phase == GameState.Phase.PARK_DAY and not GameState.title_active
	visible = park and not GameState.title_transitioning
	var model: Dictionary = GameState.get_bench_bait_model()
	var groups: Array = model.groups if park else []
	for i in MAX_KINDS:
		var it: Dictionary = _items[i]
		var holder: Node3D = it.holder
		if i >= groups.size():
			holder.visible = false
			it.id = ""
			continue
		var g: Dictionary = groups[i]
		holder.visible = true
		if it.id != g.bait_id:
			it.id = g.bait_id
			Bait.apply(it.mesh, g.bait_id)
			var mesh: MeshInstance3D = it.mesh
			mesh.rotation_degrees = Vector3(0, -12 + i * 7, 0)
			var bounds := Transform3D(Basis(mesh.quaternion), Vector3.ZERO) * mesh.get_aabb()
			var factor := minf(2.2, (ITEM_GAP - .07) / maxf(.001, bounds.size.x))
			factor = minf(factor, .39 / maxf(.001, bounds.size.y))
			mesh.scale = Vector3.ONE * factor
			var base := bounds.get_center()
			base.y = bounds.position.y
			mesh.position = -base * factor
			it.base_height = mesh.position.y + .015
			it.lift = 0.0
		(it.label as Label3D).text = str(g.count_text)
		it["selected"] = bool(g.selected)

func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var cam := get_viewport().get_camera_3d()
	var mouse := get_viewport().get_mouse_position()
	_hover_id = ""
	if cam and GameState.phase == GameState.Phase.PARK_DAY:
		_hover_id = pick(cam, mouse)
	for it in _items:
		if it.id == "":
			continue
		var sel: bool = it.get("selected", false)
		var target := 0.055 if sel else (0.06 if it.id == _hover_id else 0.0)
		it.lift = lerpf(it.lift, target, clampf(delta * 14.0, 0.0, 1.0))
		var mesh: Node3D = it.mesh
		mesh.position.y = it.base_height + it.lift + (sin(_t * 5.0) * 0.012 if sel else 0.0)
		var glow: MeshInstance3D = it.glow
		glow.visible = sel or it.id == _hover_id
		glow.transparency = 0.0 if sel else 0.55
		var s := 1.0 + (0.06 * sin(_t * 6.0) if sel else 0.0)
		glow.scale = Vector3(s, 1, s)

## Screen-space pick with a generous radius. Returns bait_id or "".
func pick(cam: Camera3D, screen_pos: Vector2) -> String:
	if not visible:
		return ""
	var vp := get_viewport().get_visible_rect().size
	var r := PICK_RADIUS * vp.y / 720.0
	var best := ""
	var best_d := r
	for it in _items:
		if it.id == "" or not (it.holder as Node3D).visible:
			continue
		var p: Vector3 = (it.holder as Node3D).global_position + Vector3(0, 0.08, 0)
		if cam.is_position_behind(p):
			continue
		var d := cam.unproject_position(p).distance_to(screen_pos)
		if d < best_d:
			best_d = d
			best = it.id
	return best

## Try to select a bait under the cursor. True when the click was consumed.
func try_click(cam: Camera3D, screen_pos: Vector2) -> bool:
	var id := pick(cam, screen_pos)
	if id == "":
		return false
	if GameState.select_bench_bait(id):
		Sfx.play_ui_click()
	return true
