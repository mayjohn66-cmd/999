extends MultiMeshInstance3D
## 색종이 한 번 뿌리기. 자리와 회전은 모두 confetti.gdshader가 계산해서 거의 공짜다.

const COUNT := 260
const LIFE := 4.6
const COLORS := ["#ff5d5d","#ffd23f","#3fa7ff","#4fd18b","#ff9ed2","#fff6e0","#b18cff"]

var _clock := -1.0
var _mat := ShaderMaterial.new()

func _init() -> void:
	var paper := QuadMesh.new()
	paper.size = Vector2(.075,.12)
	_mat.shader = preload("res://scripts/confetti.gdshader")
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = paper
	multimesh.instance_count = COUNT
	multimesh.custom_aabb = AABB(Vector3(-16,-8,-16),Vector3(32,26,32))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in COUNT:
		multimesh.set_instance_transform(i,Transform3D.IDENTITY)
		multimesh.set_instance_color(i,Color(COLORS[i%COLORS.size()]))
		multimesh.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	hide()
	set_process(false)

func burst(at: Vector3, power := 7., reach := 6.) -> void:
	position = at
	_mat.set_shader_parameter("power",power)
	_mat.set_shader_parameter("reach",reach)
	_mat.set_shader_parameter("life",LIFE)
	_clock = 0.
	_mat.set_shader_parameter("clock",0.)
	show()
	set_process(true)

func clear() -> void:
	hide()
	set_process(false)

func _process(delta: float) -> void:
	if GameState.paused:
		return
	_clock += delta
	_mat.set_shader_parameter("clock",_clock)
	if _clock>LIFE:
		hide()
		set_process(false)
