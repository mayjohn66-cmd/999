extends RefCounted
## 발밑의 부드러운 그늘. 서 있는 모델이 바닥에 붙어 보이게 한다.

static var _mat: ShaderMaterial

static func add(parent: Node3D, size: Vector2, at := Vector3.ZERO, strength := .49) -> MeshInstance3D:
	if _mat==null:
		_mat = ShaderMaterial.new()
		_mat.shader = Shader.new()
		_mat.shader.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never;
instance uniform float strength = 0.49;
void fragment() {
	vec2 p = abs(UV*2.-1.);
	float d = pow(p.x,3.) + pow(p.y,3.);
	ALBEDO = vec3(.09,.048,.026);
	ALPHA = strength*(1.-smoothstep(.02,1.,d));
}"""
	var node := MeshInstance3D.new()
	node.name = "SoftShadow"
	var quad := QuadMesh.new()
	quad.size = size
	quad.orientation = PlaneMesh.FACE_Y
	node.mesh = quad
	node.material_override = _mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_instance_shader_parameter("strength",strength)
	parent.add_child(node)
	node.position = at+Vector3.UP*.008
	return node
