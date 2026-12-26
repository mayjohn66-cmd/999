extends RefCounted
class_name ModelPhoto
## ADR-028 "3D model photo" thumbnails: the real low-poly model is rendered once in a
## small studio SubViewport and the ViewportTexture is cached by kind:id.
## Swapping a .glb automatically updates creature and equipment thumbnails.
## Baits and plaza animals use baked transparent PNGs instead: tools/bake_bait_photos.gd and
## tools/bake_creature_photos.gd (tests/v5_assets.gd fails until the photos match the models).
## 동물 모델 파일을 바꿔 넣으면 굽지 않아도 된다. 사진관(photo_studio.gd)이 게임 안에서 새로 찍는다.

const Bait = preload("res://scripts/bait_visual.gd")
const SIZE := Vector2i(256, 256)
static var SIZE_NOW := SIZE       # 굽는 도구만 크게 바꾼다
static var _cache: Dictionary = {}
static var _host: Node

const BAKED_DIR := "res://assets/ui/bait_photos/"

static func bait(id: String) -> Texture2D:
	var path := BAKED_DIR + id + ".png"
	return load(path) if ResourceLoader.exists(path) else _photo("bait", id)

const CREATURE_DIR := "res://assets/ui/creature_photos/"
const Studio = preload("res://scripts/ui/photo_studio.gd")
const Cast = preload("res://scripts/companion_cast.gd")
static var _baked: Dictionary = {}      # 이름 → 구울 때 쓴 모델 {from, md5, bytes}
static var _studio: Node

## 동료 28종, 비둘기 8종, 산타 스킨의 사진. 새로 찍어야 하면 빈 그림을 먼저 주고, 찍히는 대로 바뀐다.
static func creature(id: String) -> Texture2D:
	var path := CREATURE_DIR + id + ".png"
	if _up_to_date(id) and ResourceLoader.exists(path):
		return load(path)
	var key := "creature:" + id
	if not _cache.has(key):
		var blank := Image.create(Studio.OUT, Studio.OUT, false, Image.FORMAT_RGBA8)
		_cache[key] = ImageTexture.create_from_image(blank)
		if _studio == null or not is_instance_valid(_studio):
			_studio = Studio.new()
			_studio.name = "PhotoStudio"
			(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_studio)
		_studio.order(id, _cache[key])
	return _cache[key]

## 구운 사진이 지금 쓰는 모델의 사진인지. 파일의 길과 크기만 본다 (자세한 비교는 tests/v5_assets.gd).
static func _up_to_date(id: String) -> bool:
	if not Cast.STAND_INS.has(id):
		return true
	if _baked.is_empty():
		_baked = JSON.parse_string(FileAccess.get_file_as_string(CREATURE_DIR + "sources.json"))
	var row: Dictionary = _baked.get(id, {})
	var from := Cast.source(id)
	if row.get("from", "") != from:
		return false
	var file := FileAccess.open(from, FileAccess.READ)      # 내보낸 게임에는 원본 파일이 없다
	return file == null or file.get_length() == int(row.bytes)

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
	vp.size = SIZE_NOW
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#f3efe8")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#fff6e8")
	e.ambient_light_energy = 0.95 if kind == "bait" else 0.5   # 빵 그림은 어두워서 더 밝게 찍는다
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
	var dir := Vector3(0.38, 0.42, 1.0).normalized()
	if kind == "bait" and aabb.size.y < 0.4 * maxf(aabb.size.x, aabb.size.z):
		dir = Vector3(0.12, 1.25, 1.0).normalized()   # 납작한 것은 위에서 찍어야 무엇인지 보인다
	cam.look_at_from_position(center + dir * 10.0, center, Vector3.UP)
	# 상자의 여덟 모서리가 화면에 꽉 차는 거리
	var reach := 0.05
	for k in 8:
		var p := cam.transform.affine_inverse() * aabb.get_endpoint(k)
		reach = maxf(reach, maxf(absf(p.x), absf(p.y)))
	cam.position = center + dir * (reach / tan(deg_to_rad(cam.fov * 0.5)) * 1.04 + aabb.size.length() * 0.2)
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

## Items whose slot stand-in would show the wrong thing (sunglasses as a cap, a coin as a phone).
static func _named_prop(n: Node3D, id: String) -> bool:
	match id:
		"hat_shades":
			for x in [-.36, .36]:
				var lens := CylinderMesh.new()
				lens.top_radius = .3
				lens.bottom_radius = .3
				lens.height = .07
				_mesh(n, lens, Color("#23262f"), Vector3(x, 0, 0), Vector3(90, 0, 0))
				var rim := TorusMesh.new()
				rim.inner_radius = .27
				rim.outer_radius = .35
				_mesh(n, rim, Color("#f2b632"), Vector3(x, 0, .01), Vector3(90, 0, 0))
				var glint := BoxMesh.new()
				glint.size = Vector3(.05, .26, .02)
				_mesh(n, glint, Color("#dff3ff"), Vector3(x - .07, .03, .045), Vector3(0, 0, -32))
				var arm := BoxMesh.new()
				arm.size = Vector3(.05, .06, .72)
				_mesh(n, arm, Color("#f2b632"), Vector3(signf(x) * .69, .06, -.35))
			var bridge := BoxMesh.new()
			bridge.size = Vector3(.12, .06, .06)
			_mesh(n, bridge, Color("#f2b632"), Vector3(0, .06, 0))
		"hat_catband":
			var band := TorusMesh.new()
			band.inner_radius = .5
			band.outer_radius = .58
			_mesh(n, band, Color("#3b3b44"), Vector3.ZERO, Vector3(90, 0, 0))
			for x in [-.32, .32]:
				for part in [[.21, .4, Color("#3b3b44"), 0.], [.12, .24, Color("#ff9fb2"), .1]]:
					var ear := CylinderMesh.new()
					ear.top_radius = 0
					ear.bottom_radius = part[0]
					ear.height = part[1]
					ear.radial_segments = 4
					_mesh(n, ear, part[2], Vector3(x, .62 - part[3] * .4, part[3]), Vector3(0, 0, -signf(x) * 18))
		"acc_coin":
			for part in [[.5, .1, Color("#c9ced6"), 0.], [.4, .12, Color("#e6eaf0"), 0.], [.13, .15, Color("#9aa2ae"), 0.]]:
				var disc := CylinderMesh.new()
				disc.top_radius = part[0]
				disc.bottom_radius = part[0]
				disc.height = part[1]
				_mesh(n, disc, part[2], Vector3.ZERO, Vector3(78, 0, 0))
		"acc_bell":
			var collar := TorusMesh.new()
			collar.inner_radius = .42
			collar.outer_radius = .52
			_mesh(n, collar, Color("#d9363e"), Vector3(0, .34, -.12), Vector3(18, 0, 0))
			var bell := SphereMesh.new()
			bell.radius = .27
			bell.height = .54
			_mesh(n, bell, Color("#f5bd2e"), Vector3(0, .02, .38))
			var slot := BoxMesh.new()
			slot.size = Vector3(.3, .05, .06)
			_mesh(n, slot, Color("#3b2a14"), Vector3(0, -.06, .63))
		"acc_cheese":
			var wedge := PrismMesh.new()
			wedge.size = Vector3(1., .62, .5)
			wedge.left_to_right = 0.
			_mesh(n, wedge, Color("#ffcb3d"))
			for hole in [Vector3(-.28, -.1, .25), Vector3(.02, -.18, .25), Vector3(-.33, .12, .25)]:
				var dot := SphereMesh.new()
				dot.radius = .075
				dot.height = .15
				_mesh(n, dot, Color("#c98a18"), hole)
		"acc_clip":
			for side in [-1., 1.]:
				var jaw := BoxMesh.new()
				jaw.size = Vector3(.96, .13, .16)
				_mesh(n, jaw, Color("#ff8a3d"), Vector3(0, side * .12, 0), Vector3(0, 0, side * 7))
			var spring := CylinderMesh.new()
			spring.top_radius = .1
			spring.bottom_radius = .1
			spring.height = .26
			_mesh(n, spring, Color("#c9ced6"), Vector3(.3, 0, 0), Vector3(90, 0, 0))
		_:
			return false
	return true

## Items whose name says the colour.
const NAMED_COLOR := {"hat_chick": Color("#ffd23f"), "top_hoodie": Color("#a9adb5"), "bag_plastic": Color("#f1f1ee")}

## Simple low-poly props per slot; color comes from the item id so each looks distinct.
static func _equip_prop(id: String) -> Node3D:
	var e: Dictionary = IncData.get_equip(id)
	var slot := str(e.get("slot", "acc"))
	var hue := float(abs(hash(id)) % 360) / 360.0
	var col: Color = NAMED_COLOR.get(id, Color.from_hsv(hue, 0.55, 0.92))
	var n := Node3D.new()
	if _named_prop(n, id):
		return n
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
