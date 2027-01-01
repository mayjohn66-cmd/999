extends Node3D
## 잔향 빵가루. 한 박자에 한 번씩 새를 부르는 순간부터 바닥, 껍질, 빛줄기가 같이 호흡한다.

const PERIOD := 1.6
const BEGIN := .5
const FADE := 1.3
const MOTES := 38

var wreath := MeshInstance3D.new()
var _veil := MeshInstance3D.new()
var _motes := MultiMeshInstance3D.new()
var _layers: Array[ShaderMaterial] = []
var _glow := ShaderMaterial.new()
var _beat := -1

func setup(loaf: MeshInstance3D, mid: Vector3, up: Vector3) -> void:
	hide()
	_glow.shader = preload("res://scripts/bread_glow.gdshader")
	_glow.set_shader_parameter("mid",mid)
	_glow.render_priority = 1
	loaf.material_overlay = _glow
	var mat := QuadMesh.new()
	mat.orientation = PlaneMesh.FACE_Y
	mat.size = Vector2.ONE*9.6
	wreath.mesh = mat
	wreath.position.y = .059
	_layer(wreath,preload("res://scripts/aura_wheat.gdshader"),2)

	# 움직이는 띠가 기울어진 빵을 뚫지 않도록 기둥의 중심축을 맞춘다.
	var column := CylinderMesh.new()
	column.height = 7.2
	column.top_radius = 1.47
	column.bottom_radius = 1.93
	column.radial_segments = 80
	column.rings = 14
	column.cap_top = false
	column.cap_bottom = false
	_veil.mesh = column
	_veil.position.y = column.height*.5
	_veil.extra_cull_margin = 2.
	var mantle := _layer(_veil,preload("res://scripts/aura_light.gdshader"),2)
	mantle.set_shader_parameter("lean",Vector2(up.x,up.z)*column.height/up.y)

	# 한 묶음으로 그린다. 금화와 동물이 많아도 광장의 공용 파티클 수를 차지하지 않는다.
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = QuadMesh.new()
	group.instance_count = MOTES
	group.custom_aabb = AABB(Vector3(-5,0,-5),Vector3(10,8,10))
	for i in MOTES:
		group.set_instance_transform(i,Transform3D.IDENTITY)
	_motes.multimesh = group
	_layer(_motes,preload("res://scripts/aura_sparks.gdshader"),3)

func _layer(node: GeometryInstance3D, shader: Shader, priority: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_layers.append(mat)
	add_child(node)
	return mat

## 한 박자를 건너뛴 프레임에도 발동을 중복하지 않는다. 끝나기 직전 빛이 밑동으로 모인다.
func advance(age: float, duration: float) -> bool:
	var close := smoothstep(duration-FADE,duration,age)
	var power := smoothstep(.32,1.05,age)*(1.-close)
	visible = power>.001
	var beat := maxf(0.,age-BEGIN)/PERIOD
	_glow.set_shader_parameter("power",power*(.76+.24*cos(beat*TAU)))
	_glow.set_shader_parameter("beat",beat)
	if visible:
		wreath.scale = Vector3.ONE*(.59+.41*smoothstep(.32,1.22,age)-.53*close)
		for mat in _layers:
			mat.set_shader_parameter("power",power)
			mat.set_shader_parameter("beat",beat)
	if age<BEGIN or age>=duration-FADE or floori(beat)==_beat:
		return false
	_beat = floori(beat)
	return true
