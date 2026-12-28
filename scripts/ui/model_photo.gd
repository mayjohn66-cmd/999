extends RefCounted
class_name ModelPhoto
## ADR-028 "3D model photo" thumbnails: the real low-poly model is rendered once in a
## small studio SubViewport and the ViewportTexture is cached by kind:id.
## Swapping a .glb automatically updates gear thumbnails.
## 기획이 그려 준 그림(assets/ui/icons/ico_animal_* · ico_pigeon_* · ico_tool_* · ico_auto_*)이 있으면 늘 그것을 쓴다.
## 모델을 다른 동물로 바꾸면 그 그림도 새로 받아야 한다. 그림 파일을 지우면 사진관(photo_studio.gd)이 게임 안에서 모델을 찍어 쓴다.
## Baits and the animals without a drawing use baked transparent PNGs: tools/bake_bait_photos.gd and
## tools/bake_creature_photos.gd (tests/v5_assets.gd fails until the photos match the models).

const Bait = preload("res://scripts/bait_visual.gd")
const Gear = preload("res://scripts/gear_models.gd")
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

const ICONS := "res://assets/ui/icons/ico_%s.png"

## 기획이 그려 준 그림. 없으면 null
static func drawn(id: String) -> Texture2D:
	var file := "animal_" + id
	if id.begins_with("pigeon_"):
		file = "pigeon_" + id.get_slice("_", 2)
	elif id.begins_with("tool_"):
		file = IncData.ultimate().model if id==IncData.ultimate().id else IncData.get_tool(id).get("model", "")
	elif id.begins_with("auto_"):
		file = String(IncData.get_dispenser(id).get("model", "")).trim_prefix("prop_")
	return load(ICONS % file) if ResourceLoader.exists(ICONS % file) else null

## 동료 28종, 비둘기 8종, 산타 스킨의 그림. 그림이 없는 동물은 구워 둔 사진을 쓰고, 그 사진이 지금 모델과 다르면 새로 찍는다:
## 빈 그림을 먼저 주고, 찍히는 대로 바뀐다.
static func creature(id: String) -> Texture2D:
	var art := drawn(id)
	if art:
		return art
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

## 손 도구와 자동 살포기
static func gear(id: String) -> Texture2D:
	var art := drawn(id)
	return art if art else _photo("gear", id)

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
	var tex := vp.get_texture()
	_cache[key] = tex
	# Defer so the studio exists before the viewport enters the tree.
	_attach.call_deferred(vp)
	if kind == "gear":
		_fit(cam, Gear.outline(model))
		return tex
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
	return tex

## 점들이 화면에 꽉 차게 카메라를 놓는다. 모델은 이미 보기 좋은 쪽을 카메라로 향하고 있다.
static func _fit(cam: Camera3D, points: PackedVector3Array) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	cam.size = maxf(box.size.x, box.size.y) * 1.04
	cam.position = box.get_center() + Vector3.BACK * (box.size.z + 1.0)
	cam.far = box.size.z * 2.0 + 2.0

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
		"gear":
			root.add_child(Gear.photo_model(id))
	return root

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
