@tool
extends EditorScenePostImport

func _post_import(scene: Node) -> Object:
	for mesh in scene.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for index in mesh.mesh.get_surface_count():
			var mat := mesh.mesh.surface_get_material(index) as BaseMaterial3D
			if mat:
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.disable_receive_shadows = true
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				if mat.resource_name == "Baker_Portrait":
					mat.vertex_color_use_as_albedo = true
					continue
				var ink := ShaderMaterial.new()
				ink.shader = Shader.new()
				ink.shader.code = """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
varying vec3 tint;
void vertex() {
	float h = VERTEX.y;
	float side = abs(VERTEX.x);
	bool hand = side > 0.29 && h < 1.02;
	bool skin = hand || (h > 0.32 && h < 0.60);
	tint = h > 1.32 ? vec3(0.30, 0.16, 0.10) :
		(skin ? vec3(0.47, 0.20, 0.12) : vec3(0.085, 0.032, 0.024));
	VERTEX += NORMAL * (hand ? 0.0011 : 0.00165);
}
void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(tint) : tint;
}
"""
				mat.next_pass = ink
	return scene


