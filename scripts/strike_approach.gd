extends Node3D
## 광장의 경고와 착탄 예고. 두 번 반짝인 뒤 같은 자리에서 흑백 작화로 넘어간다.

const TWINKLE := .50
const HEIGHT := .62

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
	glint.position.y = HEIGHT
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

## 중계와 연타의 후속타는 플레이어 시야 전체를 덮지 않고 착탄점만 흑백으로 터뜨린다.
func twinkle(before: float, flash: float, fullscreen: bool, bulk: float) -> void:
	glint.visible = before>0. and before<=TWINKLE and not (fullscreen and before<=flash)
	if not glint.visible:
		return
	glint.scale = Vector3.ONE*(6.2*clampf(bulk,.8,1.18))
	# 첫 두 박자는 작게, 크게. 뒤의 세 컷은 화면 전체 연출과 같은 시계를 쓴다.
	_cel.set_shader_parameter("phase",(flash-before)/(TWINKLE-flash) if before>flash else 1.-before/flash)
