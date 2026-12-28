extends Node3D
## 하늘에서 내려오는 초대형 바게트 한 발 (손 도구 8단계): 황금빛 기둥 → 바게트 운석 → 땅에 푹 박혔다가 부서진다.

const AIM := 1.20                  # 빛기둥이 켜지고 바게트가 내려오기까지
const FALL := .60                 # 내려오는 시간
const STUCK := 2.10               # 박혀 있는 시간
const LONG := 8. * .58                 # 바게트의 길이(m)
const FAT := 1.28                 # 멀리서도 보이게 통통하게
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
const Coins = preload("res://scripts/coin_mesh.gd")
const SPARKS := 18
var _coins := MultiMeshInstance3D.new()
var _warning := 0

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
	fx.ring(position+Vector3.UP*.05,2.1,AIM,GOLD)
	fx.ring(position+Vector3.UP*.05,1.65,AIM*.75,Color("#fff3c4"),.24)

func _process(delta: float) -> void:
	if GameState.paused:
		return
	_t += delta
	if _t<AIM and _warning<3 and _t>=_warning*.40:
		_warning += 1
		Sfx.cue("phone_tab_tap",-11.,1.+_warning*.25,60)
		fx.ring(position+Vector3.UP*.065,1.05,.38,GOLD)
	if _t>=AIM and _t-delta<AIM:
		Sfx.cue("stinger_whoosh",-7.,.8,200)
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
	if _hit:
		_fountain(after)
	if after>0.:
		wide *= 1.+1.4*minf(1.,after/.12)
	_beam.scale = Vector3(maxf(.01,wide),1.,maxf(.01,wide))
	_beam.visible = after<.42
	_light.set_shader_parameter("power",(.68+.21*cos(_t*TAU/.40))*(1. if after<0. else 1.-smoothstep(.02,.42,after)))
	_loaf.visible = _t>=AIM
	var u := clampf((_t-AIM)/FALL,0.,1.)
	var shiver := 0. if after<0. else .13*exp(-6.5*after)*sin(after*40.)
	var basis := _lean*Basis(Vector3.BACK,shiver)
	basis *= Basis(Vector3.RIGHT,-1.3*(1.-u))
	var fade := 1.-smoothstep(STUCK-.32,STUCK,after)
	var along := basis.x                          # 바게트가 누운 쪽. 아래로 내려꽂힌다
	var squash := 1. if after<0. else 1.-.16*exp(-9.*after)*cos(after*34.)
	_loaf.basis = basis.scaled_local(Vector3(squash,(2.-squash)*FAT,(2.-squash)*FAT)*_size)
	var mid := _loaf.mesh.get_aabb().get_center()
	_loaf.position = -along*(LONG*.5*fade-SUNK)-along*(12.*(1.-u*u))-_loaf.basis*mid
	if u>0. and u<1. and _t>=_trail:
		_trail = _t+.02
		var tail := position-along*(LONG*.7+12.*(1.-u*u))
		var ember := position-along*(.65+12.*(1.-u*u))
		fx.spawn(fx.STAR,ember,Vector3(randf_range(-2.,2.),3.,randf_range(-2.,2.)),.34,.25,GOLD,{"spin":6.})
		fx.spawn(fx.PUFF,ember,Vector3.UP*3.,.24,.52,Color("#ff9926"))
		fx.spawn(fx.PUFF,tail,Vector3(randf_range(-.6,.6),1.2,randf_range(-.6,.6)),.42,.75,Color("#ffd98a"),{"drag":3.})
		fx.spawn(fx.STAR,tail,Vector3(randf_range(-1.4,1.4),2.,randf_range(-1.4,1.4)),.36,.36,GOLD,{"spin":8.})

func _land() -> void:
	fx.ring(position+Vector3.UP*.05,3.6,.55,Color("#fff1c9"))
	fx.ring(position+Vector3.UP*.06,2.3,.42,GOLD,.05)
	fx.ring(position+Vector3.UP*.07,4.6,.75,Color("#ffe7a6"),.10)
	fx.ring(position+Vector3.UP*.08,14.,1.28,GOLD,.12)
	fx.feathers(position+Vector3.UP*.65,14)
	_coins.multimesh = MultiMesh.new()
	_coins.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_coins.multimesh.mesh = Coins.mesh("coin500")
	_coins.multimesh.instance_count = SPARKS
	_coins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_coins)
	fx.puffs(position+Vector3.UP*.15,18)
	fx.puffs(position+Vector3.UP*.45,10,Color("#fff6e2"))
	fx.stars(position+Vector3.UP*.8,16,Color("#ffe16a"),3.4)
	if on_hit.is_valid():
		on_hit.call(position)

# 연출 전용 동전. 실제 보상과 분리하고 바닥에 닿기 전에 사라진다.
func _fountain(elapsed: float) -> void:
	if elapsed>1.75:
		_coins.hide()
		return
	for i in SPARKS:
		var angle := i*2.4
		var u := clampf((elapsed-.06*(i%4))/(1.1+.12*(i%4)),0.,1.)
		var radius := .38+u*(1.8+.32*(i%5))
		var at := Vector3(cos(angle)*radius,.2+4.*u*(1.-u)*(1.6+.33*(i%5)),sin(angle)*radius)
		var size := .86*smoothstep(0.,.09,u)*(1.-smoothstep(.72,1.,u))
		var turn := Basis.from_euler(Vector3(2.*u,angle+u*10.,angle))
		_coins.multimesh.set_instance_transform(i,Transform3D(turn.scaled(Vector3.ONE*size),at))

func _crumble() -> void:
	for i in 5:
		fx.puffs(position+(-_lean.x)*(.2+.38*i),3,Color("#f0c887"))
