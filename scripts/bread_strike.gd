extends Node3D
## 하늘에서 내려오는 초대형 바게트 한 발 (손 도구 8단계): 황금빛 기둥 → 바게트 운석 → 땅에 푹 박혔다가 부서진다.

const AIM := .40                  # 빛기둥이 켜지고 바게트가 내려오기까지
const FALL := .28                 # 내려오는 시간
const STUCK := 1.45               # 박혀 있는 시간
const LONG := 3.1                 # 바게트의 길이(m)
const FAT := 1.65                 # 멀리서도 보이게 통통하게
const SUNK := .65                 # 땅에 묻힌 깊이
const HIT := AIM+FALL
const GOLD := Color("#ffd257")

var fx: Node3D
var on_hit: Callable
var _beam := MeshInstance3D.new()
var _loaf := MeshInstance3D.new()
var _light := ShaderMaterial.new()
var _t := 0.
var _lean := Basis.IDENTITY
var _size := 1.
var _hit := false
var _trail := 0.

## at에 한 발을 부른다. side는 바게트가 기우는 쪽(라디안).
static func call_down(parent: Node, effects: Node3D, at: Vector3, side: float, landed: Callable) -> Node3D:
	var strike: Node3D = new()
	strike.fx = effects
	strike.on_hit = landed
	strike.position = at
	strike._lean = Basis(Vector3.UP,side)*Basis(Vector3.BACK,deg_to_rad(-74.))      # 길쭉한 쪽(X)을 세운다
	parent.add_child(strike)
	return strike

func _ready() -> void:
	var pillar := CylinderMesh.new()
	pillar.top_radius = 1.15
	pillar.bottom_radius = 1.
	pillar.height = 30.
	pillar.radial_segments = 28
	pillar.rings = 1
	pillar.cap_top = false
	pillar.cap_bottom = false
	_beam.mesh = pillar
	_beam.position.y = 15.
	_light.shader = preload("res://scripts/bread_beam.gdshader")
	_beam.material_override = _light
	add_child(_beam)
	SwarmSim.dress_piece(_loaf,"bread_baguette",false)
	_size = LONG/maxf(.01,_loaf.mesh.get_aabb().get_longest_axis_size())
	_loaf.visible = false
	add_child(_loaf)
	for node: GeometryInstance3D in [_beam,_loaf]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shape()
	fx.ring(position+Vector3.UP*.05,1.7,.42,GOLD)
	fx.ring(position+Vector3.UP*.05,1.2,.42,Color("#fff3c4"),.16)

func _process(delta: float) -> void:
	if GameState.paused:
		return
	_t += delta
	if not _hit and _t>=HIT:
		_hit = true
		_land()
	if _t>=HIT+STUCK:
		_crumble()
		queue_free()
		return
	_shape()

func _shape() -> void:
	var wide := smoothstep(0.,.12,_t)*(.34+.30*smoothstep(AIM*.5,HIT,_t))
	var after := _t-HIT
	if after>0.:
		wide *= 1.+1.4*minf(1.,after/.12)
	_beam.scale = Vector3(maxf(.01,wide),1.,maxf(.01,wide))
	_beam.visible = after<.42
	_light.set_shader_parameter("power",(.75+.25*sin(_t*70.))*(1. if after<0. else 1.-smoothstep(.02,.42,after)))
	_loaf.visible = _t>=AIM
	var u := clampf((_t-AIM)/FALL,0.,1.)
	var shiver := 0. if after<0. else .13*exp(-6.5*after)*sin(after*40.)
	var basis := _lean*Basis(Vector3.BACK,shiver)
	var along := basis.x                          # 바게트가 누운 쪽. 아래로 내려꽂힌다
	var squash := 1. if after<0. else 1.-.16*exp(-9.*after)*cos(after*34.)
	_loaf.basis = basis.scaled_local(Vector3(squash,(2.-squash)*FAT,(2.-squash)*FAT)*_size)
	var mid := _loaf.mesh.get_aabb().get_center()
	_loaf.position = -along*(LONG*.5-SUNK)-along*(17.*(1.-u))-_loaf.basis*mid
	if u>0. and u<1. and _t>=_trail:
		_trail = _t+.02
		var tail := position-along*(LONG+17.*(1.-u))
		fx.spawn(fx.PUFF,tail,Vector3(randf_range(-.6,.6),1.2,randf_range(-.6,.6)),.42,.75,Color("#ffd98a"),{"drag":3.})
		fx.spawn(fx.STAR,tail,Vector3(randf_range(-1.4,1.4),2.,randf_range(-1.4,1.4)),.36,.36,GOLD,{"spin":8.})

func _land() -> void:
	fx.ring(position+Vector3.UP*.05,3.6,.55,Color("#fff1c9"))
	fx.ring(position+Vector3.UP*.06,2.3,.42,GOLD,.05)
	fx.ring(position+Vector3.UP*.07,4.6,.75,Color("#ffe7a6"),.10)
	fx.puffs(position+Vector3.UP*.15,18)
	fx.puffs(position+Vector3.UP*.45,10,Color("#fff6e2"))
	fx.stars(position+Vector3.UP*.8,16,Color("#ffe16a"),3.4)
	if on_hit.is_valid():
		on_hit.call(position)

func _crumble() -> void:
	for i in 5:
		fx.puffs(position+(-_lean.x)*(.2+.38*i),3,Color("#f0c887"))
