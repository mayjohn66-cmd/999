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
# The centre piece resolves the throw. A clip adds a separate last drop.
const SLICE_COUNT := 9
const SLICE_MIDDLE := 4
const SLICE_SWING := .285
const SLICE_FIRST := .046
const SLICE_STEP := .022
const SLICE_HIT := SLICE_FIRST + SLICE_MIDDLE*SLICE_STEP
const SLICE_BONUS := SLICE_HIT + .12

static var _mesh := {}
static var _mat: ShaderMaterial

static func apply(node: MeshInstance3D, id: String, piece := false) -> void:
	apply_part(node,id,"Bite" if piece else "Held")

static func handful(id: String) -> bool:
	return id.begins_with("bread_") or id == "feed_kibble"

static func prep_duration(id: String) -> float:
	if id == "bread_white":
		return 1.85
	if id == "feed_kibble":
		return 1.24
	if id == "feed_tuna":
		return .72
	return .84 if id.begins_with("bread_") else 0.0

static func apply_part(node: MeshInstance3D, id: String, part: String) -> void:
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
	if not _mesh.has(id):
		var model: Node3D = MODELS[id].instantiate()
		_mesh[id] = {}
		for child in model.get_children():
			if child is MeshInstance3D:
				_mesh[id][child.name] = child.mesh
		model.free()
	node.mesh = _mesh[id][part]
	node.material_override = _mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
