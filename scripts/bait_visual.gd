extends RefCounted

const MODELS := {
	"bread_white": preload("res://assets/models/baits/bread_white.glb"),
	"bread_salt": preload("res://assets/models/baits/bread_salt.glb"),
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
static var _mesh := {}
static var _mat: ShaderMaterial

const MODEL_DIR := "res://assets/models/baits/"
const FALLBACK_ID := "bread_white"
const PIECE_SCALE := 0.55   # piece fallback when no split mesh file exists yet
# ADR-029 bread sizes, used until IncData carries the new breads.
const BREAD_SIZE := {"bread_morning": 1, "bread_croissant": 1, "bread_garlic": 1,
	"bread_soboro": 2, "bread_redbean": 2, "bread_twist": 2,
	"bread_castella": 3, "bread_pizza": 3, "bread_loaf": 3}

## THREAD-016 (ADR-029): models come in two kinds.
##  · built baits (tools/build_baits.py): "Held" + "Bite" meshes with vertex colours
##  · DESIGN's textured baits (docs/models/baits): one textured mesh; optional split
##    meshes <id>_half.glb / <id>_third.glb are used for the bite piece when present,
##    otherwise the whole mesh shrunk to PIECE_SCALE.
static func _entry(id: String) -> Array:
	if _mesh.has(id):
		return _mesh[id]
	var path := MODEL_DIR + id + ".glb"
	if not ResourceLoader.exists(path):
		_mesh[id] = _entry(FALLBACK_ID) if id != FALLBACK_ID else []
		return _mesh[id]
	var model: Node3D = (MODELS[id] if MODELS.has(id) else load(path)).instantiate()
	var entry: Array
	if model.has_node("Held"):
		entry = [model.get_node("Held").mesh, model.get_node("Bite").mesh, null]
	else:
		var mi: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
		var tex: Texture2D = null
		var src = mi.get_active_material(0)
		if src is StandardMaterial3D:
			tex = (src as StandardMaterial3D).albedo_texture
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if src is StandardMaterial3D and tex == null:
			m.albedo_color = (src as StandardMaterial3D).albedo_color
		var bd: Dictionary = IncData.get_bait(id)
		var size := int(bd.get("size", 1)) if str(bd.get("id", "")) == id else int(BREAD_SIZE.get(id, 1))
		var piece: Mesh = _split_mesh(id, "_third" if size >= 3 else "_half")
		if piece == null:
			piece = _scaled(mi.mesh, PIECE_SCALE)
		entry = [mi.mesh, piece, m]
	model.free()
	_mesh[id] = entry
	return entry

static func _split_mesh(id: String, suffix: String) -> Mesh:
	var path := MODEL_DIR + id + suffix + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var n: Node = load(path).instantiate()
	var found := n.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
	n.free()
	return mesh

static func _scaled(mesh: Mesh, k: float) -> Mesh:
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in verts.size():
			verts[v] *= k
		arrays[Mesh.ARRAY_VERTEX] = verts
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out

static func has_model(id: String) -> bool:
	return MODELS.has(id) or ResourceLoader.exists(MODEL_DIR + id + ".glb")

static func apply(node: MeshInstance3D, id: String, piece := false) -> void:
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
	var e := _entry(id)
	if e.is_empty():
		return
	node.mesh = e[int(piece)]
	node.material_override = e[2] if e[2] != null else _mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
