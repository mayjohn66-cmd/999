extends Node3D
## 광장의 경고, 접촉 후 암전과 흑백 작화. 첫 세 번과 중계가 같은 시계를 쓴다.

const BLACK := .034
const SPARK := .066
const CUTS := .08
const DURATION := BLACK+SPARK+CUTS

var signpost := MeshInstance3D.new()
var glint := MeshInstance3D.new()
var _sign := ShaderMaterial.new()
var _cel := ShaderMaterial.new()

func _ready() -> void:
	var plate := QuadMesh.new()
	plate.size = Vector2.ONE
	_sign.shader = preload("res://scripts/strike_warning.gdshader")
	_cel.shader = preload("res://scripts/strike_glint.gdshader")
	_sign.render_priority = 4
	_cel.render_priority = 5
	signpost.material_override = _sign
	glint.material_override = _cel
	for card: MeshInstance3D in [signpost,glint]:
		card.mesh = plate
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.hide()
		add_child(card)

func warning(seconds: float, scale_factor: float) -> void:
	signpost.visible = seconds>=0. and seconds<1.36
	if not signpost.visible:
		return
	var beat := .5-.5*cos(seconds*TAU*2.5)
	var pop := smoothstep(0.,.13,seconds)*(1.-smoothstep(1.12,1.36,seconds))
	_sign.set_shader_parameter("opacity",pop)
	_sign.set_shader_parameter("beat",beat)
	signpost.scale = Vector3.ONE*(1.12+.12*beat+.20*sin(PI*pop))*scale_factor
	signpost.position.y = 1.61+.08*beat+.32*(1.-pop)

## -2 암전, -1..0 두 번의 반짝임, 0..1 쇼크 코마. 접촉 전에는 그리지 않는다.
func contact(elapsed: float, fullscreen: bool, bulk: float, overlay: ColorRect) -> void:
	var active := elapsed>=0. and elapsed<DURATION
	glint.visible = active and not fullscreen
	overlay.visible = active and fullscreen
	if not active:
		return
	var phase := -2.
	if elapsed>=BLACK+SPARK:
		phase = (elapsed-BLACK-SPARK)/CUTS
	elif elapsed>=BLACK:
		phase = (elapsed-BLACK)/SPARK-1.
	if glint.visible:
		glint.scale = Vector3.ONE*(7.4*clampf(bulk,.8,1.18))
		_cel.set_shader_parameter("phase",phase)
		return
	var view := get_viewport()
	var cam := view.get_camera_3d()
	var focus := Vector2(.5,.6)
	if cam and not cam.is_position_behind(global_position):
		focus = cam.unproject_position(global_position)/view.get_visible_rect().size
	overlay.material.set_shader_parameter("center",focus.clamp(Vector2.ZERO,Vector2.ONE))
	overlay.material.set_shader_parameter("phase",phase)
