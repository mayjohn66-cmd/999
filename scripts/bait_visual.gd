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
	if not _mesh.has(id):
		var model: Node3D = MODELS[id].instantiate()
		_mesh[id] = [model.get_node("Held").mesh,model.get_node("Bite").mesh]
		model.free()
	node.mesh = _mesh[id][int(piece)]
	node.material_override = _mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
