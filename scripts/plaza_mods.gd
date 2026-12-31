extends Node3D
## 스킬 개조를 골라 달라진 것 가운데 어디에도 속하지 않는 것들. 규칙은 GameState가 정하고, 여기서는 보이는 것만 만든다.
##   기관총 손목         던질 때마다 빵가루가 탄피처럼 옆으로 튀고, 쉬지 않고 던지면 손목에서 김이 난다
##   즉발 기습 휘파람    부는 순간 사방의 비둘기가 한꺼번에 몰려와 내려앉는다
##   황금 음표 샤워      피버 동안 앞쪽에 금화가 뚝뚝 떨어지고, 그 사이로 금빛 음표가 쏟아진다
## 거대 압축빵과 산탄 폭죽은 charge_pile.gd, 필살기 셋은 bread_strike.gd, 살포기 셋은 plaza_feeders.gd,
## 교향곡의 쌍무지개와 오오라의 금빛 하늘은 plaza_sky.gd에 있다.

signal shaken(amount: float)
signal swooped                    # 비둘기가 한꺼번에 몰려왔다

const Ground = preload("res://scripts/plaza_ground.gd")
const WRIST := Vector3(.23,-.27,-.60)      # 카메라에서 본 오른손목
const CRUMBS := [Color("#e9a63c"),Color("#ffd98a")]
const GOLD := Color("#ffcb2e")
const PALE := Color("#ffe68a")
const SHOWER := 5                 # 금화가 떨어질 때마다 함께 쏟아지는 금빛 음표
const HEAT := .20                 # 쉬지 않고 던지는 동안 1초에 손목이 달아오르는 만큼
const COOL := .45                 # 쉬는 동안 1초에 식는 만큼
const SMOKING := .40              # 이만큼 달아오르면 김이 난다 (2초쯤 이어 던졌을 때)

var _camera: Camera3D
var _swarm: SwarmSim
var _fx: Node3D
var _heat := 0.
var _hot := 0.                    # 이만큼 더 던지지 않으면 식기 시작한다(초)
var _steam := 0.

func setup(camera: Camera3D, swarm: SwarmSim, fx: Node3D) -> void:
	name = "SkillMods"
	_camera = camera
	_swarm = swarm
	_fx = fx
	GameState.bait_throw_started.connect(_on_throw)
	GameState.whistle_snapped.connect(_on_snap)
	GameState.coin_rained.connect(_on_rain)

func _on_throw(_ctx: Dictionary) -> void:
	if not GameState.has_mod("mod_throw_minigun"):
		return
	_hot = GameState.throw_seconds()*1.5+.1
	var from := _camera.to_global(WRIST)
	for i in 3:
		_swarm.sprinkle(from,_camera.global_basis*Vector3(randf_range(.9,1.9),randf_range(1.1,2.1),randf_range(-.3,.4)),CRUMBS[i%2],randf_range(.35,.55),randf_range(.5,.85))
	_fx.spawn(_fx.STAR,_camera.to_global(WRIST+Vector3(-.05,.09,-.22)),Vector3.ZERO,.09,.17,Color("#fff3c0"),{"spin":9.})

func _on_snap(birds: int, coins: Array[int]) -> void:
	var feet: Vector3 = _swarm.coins.player
	var at := _swarm.swoop(birds,coins)
	_fx.ring(feet+Vector3.UP*.08,11.,.62,Color.WHITE)
	_fx.ring(feet+Vector3.UP*.09,8.,.52,Color("#7fd0ff"),.06)
	_fx.puffs(at+Vector3.UP*.12,10,Color("#f2f6fb"))
	_fx.feathers(at+Vector3.UP*1.5,16)
	shaken.emit(.20)
	swooped.emit()

## 금화 하나의 값을 둘로 나눠(합은 그대로) 앞쪽에 떨어뜨리고, 그 사이로 금빛 음표를 쏟아붓는다.
func _on_rain(value: int) -> void:
	var feet: Vector3 = _swarm.coins.player
	var front := -_camera.global_basis.z
	front = Vector3(front.x,0,front.z).normalized()
	_gold(value-value/2,feet,front,0.)
	_gold(value/2,feet,front,IncData.RAIN_EVERY*.5)
	for i in SHOWER:                       # 음표는 돈이 아니므로 바닥에 닿기 전에 사라진다
		var spot := feet+front.rotated(Vector3.UP,randf_range(-.8,.8))*randf_range(3.,10.)
		var high := randf_range(4.2,7.2)
		var speed := randf_range(3.6,5.)
		_fx.spawn(_fx.NOTE if randf()<.5 else _fx.NOTES,spot+Vector3.UP*high,Vector3.DOWN*speed,high/speed,
			randf_range(.24,.40),GOLD if i%3 else PALE,{"delay":randf()*IncData.RAIN_EVERY,"sway":.45})

func _gold(value: int, feet: Vector3, front: Vector3, wait: float) -> void:
	var end := Ground.nearest(feet+front.rotated(Vector3.UP,randf_range(-.72,.72))*randf_range(2.2,7.),.22)
	var high: float = _swarm.coins.RAIN_HIGH
	var fall: float = _swarm.coins.RAIN_FALL
	_swarm.coins.rain(value,end,wait)
	for i in 3:                            # 지나온 길에 남는 반짝임
		var u := .45+.22*i
		_fx.spawn(_fx.STAR,end+Vector3(randf_range(-.06,.06),high*(1.-u*u),randf_range(-.06,.06)),Vector3.DOWN*.8,
			randf_range(.28,.42),randf_range(.12,.19),GOLD if i%2 else Color.WHITE,{"delay":wait+fall*u,"spin":5.})
	for i in 4:                            # 바닥에 닿으며 튀는 반짝임
		var a := TAU*i/4.+randf()
		_fx.spawn(_fx.STAR,end+Vector3.UP*.08,Vector3(cos(a)*1.1,randf_range(.7,1.5),sin(a)*1.1),randf_range(.3,.45),randf_range(.10,.16),GOLD if i%2 else Color.WHITE,
			{"delay":wait+fall,"drag":2.4,"spin":4.})

func _process(delta: float) -> void:
	if GameState.paused or _heat<=0. and _hot<=0.:
		return
	_heat = clampf(_heat+(HEAT if _hot>0. else -COOL)*delta,0.,1.)
	_hot = maxf(0.,_hot-delta)
	_steam -= delta
	if _heat>SMOKING and _steam<=0. and not GameState.title_active:
		_steam = lerpf(.13,.05,_heat)
		_fx.spawn(_fx.PUFF,_camera.to_global(WRIST+Vector3(randf_range(-.05,.07),randf_range(-.02,.05),0)),_camera.global_basis*Vector3(randf_range(-.06,.10),randf_range(.32,.55),0),
			randf_range(.5,.8),lerpf(.05,.11,_heat),Color(1.,1.,1.,.80),{"sway":.10})
