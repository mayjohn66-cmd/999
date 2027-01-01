extends TextureRect
## 호출기를 내려다보던 시점에서 출발한다. 광장만 공유하고 플레이어의 위치와 조준은 그대로 둔다.

const CLOUD := .60                 # 렌즈가 구름 속에 잠겨 두 공간을 바꾸는 순간
const CLEAR := CLOUD+.41
const DURATION := 1.29             # 접힌 위성에 도착

var feed := SubViewport.new()
var eye := Camera3D.new()
var _start := Transform3D.IDENTITY
var _fov := 0.

func _ready() -> void:
	expand_mode = EXPAND_IGNORE_SIZE
	material = ShaderMaterial.new()
	material.shader = preload("res://scripts/orbit_ascent.gdshader")
	feed.gui_disable_input = true
	feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(feed)
	feed.add_child(eye)
	eye.current = true
	texture = feed.get_texture()
	hide()

func begin(ground: Camera3D) -> void:
	_start = ground.global_transform
	_fov = ground.fov
	feed.msaa_3d = ground.get_viewport().msaa_3d
	eye.near = ground.near
	eye.far = ground.far
	eye.cull_mask = ground.cull_mask

func stop() -> void:
	hide()
	feed.render_target_update_mode = SubViewport.UPDATE_DISABLED

func sample(t: float) -> void:
	if t<0. or t>=CLEAR:
		stop()
		return
	show()
	material.set_shader_parameter("crossing",t-CLOUD)
	if t>=CLOUD:
		feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# 먼저 시선을 들고 가속한다. 지붕을 넘을 즈음 광장을 짧게 내려다본 뒤 구름으로 고개를 든다.
	var launch := smoothstep(0.,.18,t)
	var climb := maxf(0.,(t-.021)/.474)
	var angle := _start.basis.get_euler()
	angle.x = lerpf(angle.x,-.13,launch)-.20*smoothstep(.18,.35,t)+.92*smoothstep(.35,.66,t)
	angle.z *= 1.-launch
	# 지면에서 떨어질 때 조금 물러서며 눈앞의 나뭇가지와 처마를 넓게 담는다.
	var retreat := Vector3.BACK.rotated(Vector3.UP,angle.y)*1.45*smoothstep(.075,.33,t)
	eye.global_transform = Transform3D(Basis.from_euler(angle),_start.origin+retreat+Vector3.UP*26.*pow(climb,2.59))
	eye.fov = lerpf(_fov,83.,smoothstep(.02,.48,t))

# 구름을 벗어날 때 남은 거리의 비율. 도착하면 기존 전개 카메라와 위치와 속도가 일치한다.
static func approach(t: float) -> float:
	var u := clampf((t-CLOUD)/(DURATION-CLOUD),0.,1.)
	return (1.-u)*(1.-u)
