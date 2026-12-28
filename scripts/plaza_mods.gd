extends Node3D
## 스킬 개조 카드(v6.8)를 골라 달라진 것 가운데 어디에도 속하지 않는 것들. 규칙은 GameState가 정하고, 여기서는 보이는 것만 만든다.
##   기관총 손목         던질 때마다 빵가루가 탄피처럼 옆으로 튀고, 쉬지 않고 던지면 손목에서 김이 난다
##   즉발 기습 휘파람    부는 순간 사방의 비둘기가 한꺼번에 몰려와 내려앉는다
##   황금 음표 샤워      피버 동안 둘레에 금화가 뚝뚝 떨어진다
## 거대 압축빵과 산탄 폭죽은 charge_pile.gd, 필살기 셋은 bread_strike.gd, 살포기 셋은 plaza_feeders.gd,
## 교향곡의 쌍무지개와 오오라의 금빛 하늘은 plaza_sky.gd에 있다.

signal shaken(amount: float)
signal swooped                    # 비둘기가 한꺼번에 몰려왔다

const Ground = preload("res://scripts/plaza_ground.gd")
const WRIST := Vector3(.23,-.27,-.60)      # 카메라에서 본 오른손목
const CRUMBS := [Color("#e9a63c"),Color("#ffd98a")]
const GOLD := Color("#ffd84a")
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

func _on_rain(value: int) -> void:
	var front := -_camera.global_basis.z
	var way := Vector3(front.x,0,front.z).normalized().rotated(Vector3.UP,randf_range(-.95,.95))
	var end := Ground.nearest(_swarm.coins.player+way*randf_range(1.5,5.),.22)
	_swarm.coins.rain(value,end)
	_fx.spawn(_fx.NOTE if randf()<.5 else _fx.NOTES,end+Vector3(randf_range(-.5,.5),randf_range(2.6,4.2),randf_range(-.5,.5)),Vector3(0,-1.6,0),
		randf_range(.8,1.1),randf_range(.20,.30),GOLD,{"sway":.5})
	for i in 4:
		var a := TAU*i/4.+randf()
		_fx.spawn(_fx.STAR,end+Vector3.UP*.08,Vector3(cos(a)*1.1,randf_range(.7,1.5),sin(a)*1.1),randf_range(.3,.45),randf_range(.10,.16),GOLD if i%2 else Color.WHITE,
			{"delay":_swarm.coins.RAIN_FALL,"drag":2.4,"spin":4.})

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
