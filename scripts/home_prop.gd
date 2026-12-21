extends RefCounted

const MODELS := {
	"ramen_cup": preload("res://assets/models/props/prop_ramen_cup.glb"),
	"trash_bin": preload("res://assets/models/props/prop_trash_bin.glb"),
	"water_ramen_pack": preload("res://assets/models/props/prop_water_ramen_pack.glb"),
	"bed": preload("res://assets/models/props/prop_bed.glb"),
	"laundry_basket": preload("res://assets/models/props/prop_laundry_basket.glb"),
	"food_bag": preload("res://assets/models/props/prop_food_bag.glb"),
	"slippers_mat": preload("res://assets/models/props/prop_slippers_mat.glb"),
	"laptop": preload("res://assets/models/props/prop_laptop.glb"),
	"desk_lamp": preload("res://assets/models/props/prop_desk_lamp.glb"),
	"hanger": preload("res://assets/models/props/prop_hanger.glb"),
	"hallway_cart": preload("res://assets/models/props/prop_hallway_cart.glb"),
	"chair_jacket": preload("res://assets/models/props/prop_chair_jacket.glb"),
}

static var _mats := {}
static var _shadow: ShaderMaterial

# All pivots are at floor level, Y up. Instances share meshes and materials.
static func place(parent: Node3D, key: String, at: Vector3, scale_factor: float, yaw := 0.0, footprint := Vector2.ZERO) -> Node3D:
	var prop: Node3D = preload("res://scripts/parcel_model.gd").make() if key == "parcel_box" else MODELS[key].instantiate()
	prop.name = key
	parent.add_child(prop, true)
	prop.position = at
	prop.rotation_degrees.y = yaw
	prop.scale = Vector3.ONE * scale_factor
	for node in prop.find_children("*", "MeshInstance3D", true, false):
		if not _mats.has(key):
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://scripts/home_prop.gdshader")
			var original: StandardMaterial3D = node.get_active_material(0)
			if original.albedo_texture:
				mat.set_shader_parameter("base",original.albedo_texture)
			else:
				mat.set_shader_parameter("use_palette",true)
			mat.set_shader_parameter("height",node.get_aabb().size.y)
			mat.set_shader_parameter("paper",key == "parcel_box")
			_mats[key] = mat
		node.material_override = _mats[key]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if footprint != Vector2.ZERO:
		shadow(prop,Vector3.ZERO,footprint/scale_factor)
	return prop

static func shadow(parent: Node3D, at: Vector3, size: Vector2) -> void:
	if not _shadow:
		_shadow = ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never;
void fragment() {
	vec2 p = abs(UV*2.-1.);
	float d = pow(p.x,3.) + pow(p.y,3.);
	ALBEDO = vec3(.09,.048,.026);
	ALPHA = .49*(1.-smoothstep(.02,1.,d));
}"""
		_shadow.shader = shader
	var plane := PlaneMesh.new()
	plane.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = _shadow
	mi.position = at + Vector3.UP*.006
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
