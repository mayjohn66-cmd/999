extends RefCounted

const MODELS := {
	"bread_white": preload("res://assets/models/baits/bread_white.glb"),
	"bread_salt": preload("res://assets/models/baits/bread_salt.glb"),
	"bread_soboro": preload("res://assets/models/baits/bread_soboro.glb"),
	"bread_baguette": preload("res://assets/models/baits/bread_baguette.glb"),
	"snack_shrimp": preload("res://assets/models/baits/snack_shrimp.glb"),
	"snack_chips": preload("res://assets/models/baits/snack_chips.glb"),
	"snack_popcorn": preload("res://assets/models/baits/snack_popcorn.glb"),
	"feed_kibble": preload("res://assets/models/baits/feed_kibble.glb"),
	"feed_cheese": preload("res://assets/models/baits/feed_cheese.glb"),
	"feed_tuna": preload("res://assets/models/baits/feed_tuna.glb"),
}
const WIND := [.08, .11, .14]
const SWING := [.12, .15, .18]
const LOCK := [.24, .30, .36]
const ARC := [1.15, 1.45, 1.85]
const FLIGHT := [.28, .34, .40]
const SPREAD := [.45, .95, 1.55]
const PUNCH := [1.5, 2.2, 3.2]
const CRUMBS := [4, 8, 14]
static var _mesh := {}  # id → {parts, pbr}
static var _mat: ShaderMaterial

const MODEL_DIR := "res://assets/models/baits/"
const FALLBACK_ID := "bread_white"
# ADR-029 bread sizes, used until IncData carries the new breads.
const BREAD_SIZE := {"bread_morning": 1, "bread_croissant": 1, "bread_garlic": 1,
	"bread_soboro": 2, "bread_redbean": 2, "bread_twist": 2,
	"bread_castella": 3, "bread_pizza": 3, "bread_loaf": 3}
## Bread models must fit a palm. A part's longest side above this is scaled down,
## and a slice standing in XY (thin Z, e.g. the 13-node bread_white) is laid flat.
const PALM_MAX := 0.34
const SLICE_MAX := 0.17
const CRUMBS_PARTS := ["Crumb1", "Crumb2", "Crumb3"]

## THREAD-016 v3 (ADR-029): every bread .glb is one multipart scene whose children share
## the Held frame — Held · Left/Right · Torn/Pinch1 · TornTwice/Pinch2 · Remainder/Pinch3 ·
## Bite · Crumb1~3 (+ 3칸: TwoThird · Third · Mid · Chunk). Textured breads keep their own
## PBR surface materials (material_override = null); vertex-colour models (bread_white,
## snacks, feeds) use the COLOR_0 shader. Entry: {parts: {name: Mesh}, pbr: bool}.
static func _entry(id: String) -> Dictionary:
	if _mesh.has(id):
		return _mesh[id]
	var path := MODEL_DIR + id + ".glb"
	if not ResourceLoader.exists(path):
		_mesh[id] = _entry(FALLBACK_ID) if id != FALLBACK_ID else {}
		return _mesh[id]
	var model: Node3D = (MODELS[id] if MODELS.has(id) else load(path)).instantiate()
	var parts := {}
	var pbr := false
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		parts[str(mi.name)] = mi.mesh
		var m = mi.mesh.surface_get_material(0)
		if m is StandardMaterial3D and (m as StandardMaterial3D).albedo_texture != null:
			pbr = true
	if not parts.has("Held"):
		# a single unnamed mesh: treat it as the whole bait
		var first: Mesh = parts.values()[0] if not parts.is_empty() else null
		parts = {"Held": first}
	if not parts.has("Bite"):
		parts["Bite"] = parts["Held"]
	var fit := _fit_basis(parts["Held"])
	if fit != Basis.IDENTITY:
		for k in parts:
			parts[k] = _transformed(parts[k], fit)
	model.free()
	_mesh[id] = {"parts": parts, "pbr": pbr}
	return _mesh[id]

static func _fit_basis(held: Mesh) -> Basis:
	if held == null:
		return Basis.IDENTITY
	var size := held.get_aabb().size
	var longest := maxf(size.x, maxf(size.y, size.z))
	if size.z < .3*minf(size.x, size.y):
		# standing slice → lie it down like the old flat slice, palm sized
		return Basis(Vector3.RIGHT, -PI/2).scaled(Vector3.ONE*minf(1.0, SLICE_MAX/longest))
	if longest > PALM_MAX:
		return Basis.IDENTITY.scaled(Vector3.ONE*PALM_MAX/longest)
	return Basis.IDENTITY

static func _transformed(mesh: Mesh, basis: Basis) -> Mesh:
	var out := ArrayMesh.new()
	var normal_basis := basis.orthonormalized()
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in verts.size():
			verts[v] = basis*verts[v]
		arrays[Mesh.ARRAY_VERTEX] = verts
		if arrays[Mesh.ARRAY_NORMAL] != null:
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for v in normals.size():
				normals[v] = normal_basis*normals[v]
			arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(i, mesh.surface_get_material(i))
	return out

static func has_part(id: String, part: String) -> bool:
	var e := _entry(id)
	return not e.is_empty() and e.parts.has(part)

## Centre of a part in the Held frame (parts are offset, e.g. Right sits at +X).
static func part_center(id: String, part: String) -> Vector3:
	var e := _entry(id)
	if e.is_empty() or not e.parts.has(part):
		return Vector3.ZERO
	var box: AABB = (e.parts[part] as Mesh).get_aabb()
	return box.position + box.size*.5

static func has_model(id: String) -> bool:
	return MODELS.has(id) or ResourceLoader.exists(MODEL_DIR + id + ".glb")

static func _shader_mat() -> ShaderMaterial:
	if not _mat:
		_mat = ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex() {
	if (OUTPUT_IS_SRGB) COLOR.rgb = pow(COLOR.rgb,vec3(1./2.2));
}
void fragment() { ALBEDO = COLOR.rgb; }
"""
		_mat.shader = shader
	return _mat

static func apply(node: MeshInstance3D, id: String, piece := false) -> void:
	apply_part(node, id, "Bite" if piece else "Held")

## Show one named part of a multipart bait (falls back to Held / Bite when missing).
static func apply_part(node: MeshInstance3D, id: String, part: String) -> bool:
	var e := _entry(id)
	if e.is_empty():
		return false
	var found: bool = e.parts.has(part)
	if not found:
		part = "Bite" if part.begins_with("Crumb") or part.begins_with("Pinch") else "Held"
	var mesh: Mesh = e.parts[part]
	node.mesh = mesh
	node.material_override = null if e.pbr else _shader_mat()
	if e.pbr:
		for i in mesh.get_surface_count():
			node.set_surface_override_material(i, _exposed(mesh.surface_get_material(i)))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return found

## The park's toon lights run ~5× hot in linear space, which clips textured PBR bread to
## flat yellow. Keep DESIGN's own material (albedo/normal/roughness maps untouched) and only
## pull its albedo tint down to the exposure the toon-shaded world was authored at.
const PBR_EXPOSURE := 0.42
static var _exposed_cache := {}
static func _exposed(src: Material) -> Material:
	if not (src is StandardMaterial3D):
		return src
	if _exposed_cache.has(src):
		return _exposed_cache[src]
	var m: StandardMaterial3D = src.duplicate()
	m.albedo_color = Color(src.albedo_color.r*PBR_EXPOSURE, src.albedo_color.g*PBR_EXPOSURE, src.albedo_color.b*PBR_EXPOSURE, src.albedo_color.a)
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_exposed_cache[src] = m
	return m

## A random crumb part (Crumb1~3) for scatter debris.
static func random_crumb(id: String) -> String:
	return CRUMBS_PARTS[randi() % 3] if has_part(id, "Crumb1") else "Bite"

## juice-local 벤치 봉투(bench_baits)가 쓰는 빵 칸수 · 조각 파트 이름
const BREADS := {
	"bread_white":"식빵", "bread_salt":"소금빵", "bread_baguette":"바게트",
	"bread_morning":"모닝빵", "bread_croissant":"크루아상", "bread_garlic":"마늘빵",
	"bread_soboro":"소보로", "bread_redbean":"단팥빵", "bread_twist":"꽈배기",
	"bread_castella":"카스테라", "bread_pizza":"피자빵", "bread_loaf":"통식빵"
}
static func bread_slots(id: String) -> int:
	var d: Dictionary = IncData.get_bait(id) if IncData.BAITS.any(func(b): return b.id == id) else {}
	if not d.is_empty():
		return int(d.size)
	return int(BREAD_SIZE.get(id, 1))

static func portion_part(slots: int, portion: int) -> String:
	return ["Third","Mid","Chunk"][portion] if slots==3 else ["Left","Right"][portion]
