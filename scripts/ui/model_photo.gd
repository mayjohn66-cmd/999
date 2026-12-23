extends RefCounted
class_name ModelPhoto
## ADR-028 "3D model photo" thumbnails: the real low-poly model is rendered once in a
## small warm studio SubViewport and the ViewportTexture is cached by kind:id.
## Swapping a .glb automatically updates creature and equipment thumbnails.
## Baits use baked PNGs instead: the live shot of the white bread came out as a close-up of
## its crust on a PC. After changing a bait .glb, run tools/bake_bait_photos.gd again
## (impl_contract_test fails until the photos match the models).

const Bait = preload("res://scripts/bait_visual.gd")
const SIZE := Vector2i(192, 192)
static var _cache: Dictionary = {}
static var _host: Node

const BAKED_DIR := "res://assets/ui/bait_photos/"

static func bait(id: String) -> Texture2D:
	var path := BAKED_DIR + id + ".png"
	return load(path) if ResourceLoader.exists(path) else _photo("bait", id)

static func creature(id: String) -> Texture2D:
	return _photo("creature", id)

static func equip(id: String) -> Texture2D:
	return _photo("equip", id)

static func _photo(kind: String, id: String) -> Texture2D:
	var key := kind + ":" + id
	if _cache.has(key):
		return _cache[key]
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or id == "":
		return null
	if _host == null or not is_instance_valid(_host):
		_host = Node.new()
		_host.name = "ModelPhotoStudio"
		tree.root.add_child.call_deferred(_host)
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#f3efe8")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#fff6e8")
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.96
	sun.rotation_degrees = Vector3(-40, -32, 0)
	vp.add_child(sun)
	var model := _build(kind, id)
	vp.add_child(model)
	var cam := Camera3D.new()
	cam.fov = 30
	vp.add_child(cam)
	var aabb := _bounds(model)
	var center := aabb.get_center()
	var radius := maxf(0.05, aabb.size.length() * 0.5)
	var dist := radius / sin(deg_to_rad(cam.fov * 0.5)) * 0.92
	var dir := Vector3(0.38, 0.42, 1.0).normalized()
	cam.position = center + dir * dist
	cam.look_at_from_position(cam.position, center, Vector3.UP)
	# Defer so the studio exists before the viewport enters the tree.
	_attach.call_deferred(vp)
	var tex := vp.get_texture()
	_cache[key] = tex
	return tex

static func _attach(vp: SubViewport) -> void:
	if _host and is_instance_valid(_host):
		if _host.is_inside_tree():
			_host.add_child(vp)
		else:
			_host.add_child.call_deferred(vp)

static func _build(kind: String, id: String) -> Node3D:
	var root := Node3D.new()
	match kind:
		"bait":
			var m := MeshInstance3D.new()
			Bait.apply(m, id)
			m.rotation_degrees = Vector3(0, -28, 0)
			root.add_child(m)
		"creature":
			var c: Node3D = ToonFactory.build_variant_creature_visual(id)
			c.rotation_degrees.y = 200
			root.add_child(c)
		"equip":
			root.add_child(_equip_prop(id))
	return root

static func _mat(c: Color) -> Material:
	var l := c.srgb_to_linear()
	return ToonFactory.make_toon_mat(Color(l.r / 5.0, l.g / 5.0, l.b / 5.0).linear_to_srgb(), 0.02)

static func _mesh(parent: Node3D, mesh: Mesh, col: Color, pos := Vector3.ZERO, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(col)
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)

## Simple low-poly props per slot; color comes from the item id so each looks distinct.
static func _equip_prop(id: String) -> Node3D:
	var e: Dictionary = IncData.get_equip(id)
	var slot := str(e.get("slot", "acc"))
	var hue := float(abs(hash(id)) % 360) / 360.0
	var col := Color.from_hsv(hue, 0.55, 0.92)
	var n := Node3D.new()
	match slot:
		"hat":
			var dome := SphereMesh.new()
			dome.radius = 0.5
			dome.height = 0.62
			dome.is_hemisphere = true
			_mesh(n, dome, col, Vector3(0, 0.05, 0))
			var brim := CylinderMesh.new()
			brim.top_radius = 0.72
			brim.bottom_radius = 0.72
			brim.height = 0.06
			_mesh(n, brim, col.darkened(0.15), Vector3(0, 0.05, 0.12))
		"top":
			var body := BoxMesh.new()
			body.size = Vector3(0.8, 0.9, 0.28)
			_mesh(n, body, col)
			for s in [-1, 1]:
				var sleeve := BoxMesh.new()
				sleeve.size = Vector3(0.42, 0.3, 0.26)
				_mesh(n, sleeve, col.darkened(0.1), Vector3(s * 0.52, 0.28, 0), Vector3(0, 0, s * -28))
		"bag":
			var pack := BoxMesh.new()
			pack.size = Vector3(0.72, 0.86, 0.38)
			_mesh(n, pack, col)
			var pocket := BoxMesh.new()
			pocket.size = Vector3(0.5, 0.32, 0.1)
			_mesh(n, pocket, col.darkened(0.18), Vector3(0, -0.18, 0.22))
			var strap := TorusMesh.new()
			strap.inner_radius = 0.16
			strap.outer_radius = 0.22
			_mesh(n, strap, Color("#3b3b44"), Vector3(0, 0.48, 0), Vector3(90, 0, 0))
		_:
			var phone := BoxMesh.new()
			phone.size = Vector3(0.46, 0.84, 0.08)
			_mesh(n, phone, Color("#2c2f3a"), Vector3.ZERO, Vector3(0, 0, -10))
			var screen := BoxMesh.new()
			screen.size = Vector3(0.38, 0.7, 0.02)
			_mesh(n, screen, col, Vector3(-0.012, 0.0, 0.05), Vector3(0, 0, -10))
	return n

static func _bounds(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is VisualInstance3D:
			var vi := cur as VisualInstance3D
			var xf := _local_xform(vi, node)
			var box := xf * vi.get_aabb()
			if first:
				out = box
				first = false
			else:
				out = out.merge(box)
		stack.append_array(cur.get_children())
	return out if not first else AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)

static func _local_xform(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root.get_parent():
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
