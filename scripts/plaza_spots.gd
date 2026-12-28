extends Node3D
## 광장 뒤지기 (ADR-044): 벤치 밑, 분리수거함, 화단 수풀, 자판기 반환구, 분수대, 우체통, 버스정류장 의자 밑에서 동전이 나온다.
## 돈과 먹이가 모두 떨어져도 여기서 식빵 값을 모을 수 있다.
## 차, 나무, 가로등, 먹이 금지 표지판은 동전 없이 반응만 한다: 경적, 떨어지는 잎, 댕~ 소리와 푸드덕 날아가는 새.

const Ground = preload("res://scripts/plaza_ground.gd")
const Layout = preload("res://scripts/plaza_layout.gd")
const Money = preload("res://scripts/coin_mesh.gd")
## 종류 → [조준할 높이, 조준 반지름, 손이 닿는 거리, 하는 말]
const KINDS := {
	"bench": [.30,.80,2.5,"벤치 밑 뒤지기"],
	"trash_bin": [.70,.60,2.2,"쓰레기통 뒤지기"],
	"bush_cluster": [.40,.72,2.7,"수풀 뒤지기"],
	"vending": [.45,.72,2.3,"동전 반환구 뒤지기"],
	"fountain": [.47,1.45,3.2,"분수대 동전 건지기"],
	"mailbox": [.30,.60,2.2,"우체통 밑 뒤지기"],
	"bus_stop": [.36,.85,2.4,"정류장 의자 밑 뒤지기"],
	"car_compact": [.72,1.10,2.9,"빵빵"],
	"tree_round": [1.05,.34,2.15,"나무 흔들기"],
	"lamppost": [1.55,.26,1.8,"가로등 두드리기"],
	"nopigeon_sign": [1.16,.38,1.9,"표지판 두드리기"],
}
const NO_COINS := ["car_compact","tree_round","lamppost","nopigeon_sign"]
## 뒤지는 자리가 소품의 한가운데가 아닌 것 (소품의 앞이 +z일 때): 자판기 앞면 오른쪽 아래의 반환구, 정류장 안쪽의 의자
const HOLE := {"vending":Vector3(.43,0,.40),"bus_stop":Vector3(.03,0,-.16)}
## 앞쪽에서 다가서는 소품과, 그때 소품의 한가운데에서 떨어져 서는 거리
const FRONT := {"vending":.80,"bench":.75,"mailbox":.75,"bus_stop":.42,"fountain":1.95,"trash_bin":.72}
const SPLASH := 1.12              # 분수대의 물은 가운데에서 이만큼 앞에서 튄다
## 건드리면 들썩이는 만큼. 적지 않은 것은 1이다
const SWAY := {"fountain":0.,"bus_stop":.22,"tree_round":.42,"lamppost":.2,"nopigeon_sign":.5}

var props: Node3D                 # park_props: 건드린 소품을 흔든다
var swarm: SwarmSim
var fx: Node3D
var player := Vector3(0,-99,0)
var spots: Array[Dictionary] = []
var _glints: MultiMesh
var _time := 0.0
var _shaken: Array[Array] = []        # 충격파가 닿기를 기다리는 소품 [남은 초, 자리, 세기]

func setup(plaza_props: Node3D, sim: SwarmSim, effects: Node3D) -> void:
	props = plaza_props
	swarm = sim
	fx = effects
	var placed := Layout.placements()
	for kind: String in KINDS:
		var rule: Array = KINDS[kind]
		for i in placed[kind].size():
			var at: Vector3 = placed[kind][i][0]
			var stand := Ground.nearest(at,.16)
			if absf(at.x)>22.3 or Vector2(stand.x-at.x,stand.z-at.z).length()>rule[2]-.35:
				continue           # 사람이 다가갈 수 없는 자리
			var point: Vector3 = at+Vector3.UP*float(rule[0])
			var turn := deg_to_rad(placed[kind][i][1])
			if HOLE.has(kind):
				point += (HOLE[kind] as Vector3).rotated(Vector3.UP,turn)
			if FRONT.has(kind):
				stand = Ground.nearest(at+Vector3(0,0,FRONT[kind]).rotated(Vector3.UP,turn),.16)
			spots.append({"kind":kind,"index":i,"at":at,"aim":point,"stand":stand,"wait":0.,"seed":randf()})
	var node := MultiMeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glints = MultiMesh.new()
	_glints.transform_format = MultiMesh.TRANSFORM_3D
	_glints.mesh = Money.star()
	_glints.instance_count = 24
	_glints.visible_instance_count = 0
	node.multimesh = _glints
	node.custom_aabb = AABB(Vector3(-60,-5,-60),Vector3(120,20,120))
	add_child(node)

func reset() -> void:
	_shaken.clear()
	for spot in spots:
		spot.wait = 0.

func find(_eye: Vector3, look: Vector3, feet: Vector3) -> Dictionary:
	var best := {}
	for spot in spots:
		var rule: Array = KINDS[spot.kind]
		var gap := minf(Vector2(spot.at.x-feet.x,spot.at.z-feet.z).length(),Vector2(spot.aim.x-feet.x,spot.aim.z-feet.z).length())
		if gap>rule[2]:
			continue
		var to: Vector3 = spot.aim-_eye
		var miss: float = look.cross(to).length()/rule[1]
		if look.dot(to)>0. and miss<1. and miss<best.get("miss",9.):
			best = {"miss":miss,"label":rule[3] if spot.wait<=0. or spot.kind in NO_COINS else "비었어요. 조금 뒤에 다시","act":_touch.bind(spot),"spot":spot,"lens":not spot.kind in NO_COINS}
	return best

func _touch(spot: Dictionary) -> void:
	match spot.kind:
		"car_compact":
			_sway(spot)
			if spot.wait<=0.:
				spot.wait = 1.2
				Sfx.play_horn()
				swarm.flock.startle(spot.at,5.5)
				fx.puffs(spot.at+Vector3.UP*.3,4)
			return
		"tree_round":
			_sway(spot)
			Sfx.play_scene("rustle",-6.,randf_range(.92,1.08))
			fx.shower(spot.at+Vector3.UP*1.75,24)
			swarm.flock.shoo(spot.at+Vector3.UP*3.7,1.6)
			return
		"lamppost":
			_sway(spot)
			Sfx.play_scene("clang",-8.,randf_range(.97,1.04))
			fx.spawn(fx.PUFF,spot.at+Vector3.UP*3.12,Vector3.ZERO,.55,.85,Color("#fff0ad"))
			fx.stars(spot.at+Vector3.UP*3.12,7,Color("#ffe16a"),1.2)
			fx.stars(spot.aim+(spot.stand-spot.at).normalized()*.12,5,Color("#fff3c0"),.9)
			swarm.flock.shoo(spot.at+Vector3.UP*3.6,.7)
			swarm.flock.startle(spot.at,2.2)
			return
		"nopigeon_sign":           # 얇은 철판이라 가볍게 댕. 위에 앉아 있던 비둘기는 할 수 없이 내려온다
			_sway(spot)
			Sfx.play_scene("clang",-11.,randf_range(1.32,1.42))
			fx.stars(spot.aim+(spot.stand-spot.at).normalized()*.12,5,Color("#fff3c0"),.9)
			swarm.flock.shoo(Layout.RULE_TOP,.4)
			return
	Sfx.play_rummage()
	rustle(spot)
	if spot.wait>0.:
		return
	spot.wait = GameState.ability("rummage_cooldown_mult")*randf_range(.85,1.2)
	var value := GameState.rummage()
	if value > 0:
		Sfx.cue("rummage_coin_find", -9.)
	swarm.coins.gift(value,spot.aim+(spot.stand-spot.at).normalized()*(SPLASH if spot.kind=="fountain" else .25))

## 땅이 울린다: 둘레의 소품이 모두 들썩이고 나뭇잎이 쏟아진다. 가까운 것부터 차례로 (궤도 바게트의 충격파).
func quake(at: Vector3, reach: float, seconds: float) -> void:
	for spot in spots:
		var d := Vector2(spot.at.x-at.x,spot.at.z-at.z).length()
		if d<reach:
			_shaken.append([seconds*d/reach,spot,1.-.6*d/reach])

func _tremble(delta: float) -> void:
	for row: Array in _shaken:
		row[0] -= delta
		if row[0]<=0.:
			_sway(row[1],row[2])
			match row[1].kind:
				"tree_round": fx.shower(row[1].at+Vector3.UP*1.75,ceili(8*row[2]))
				"fountain": fx.splash(row[1].at+Vector3.UP*.5,12)
	_shaken = _shaken.filter(func(row: Array) -> bool: return row[0]>0.)

func _sway(spot: Dictionary, amount := 1.) -> void:
	props.nudge(spot.kind,spot.index,amount*SWAY.get(spot.kind,1.))

## 뒤지는 자리가 들썩인다. 동물이 뒤질 때도 부른다 (동전은 저마다 따로 찾는다).
func rustle(spot: Dictionary, amount := 1.) -> void:
	_sway(spot,amount)
	match spot.kind:
		"bush_cluster": fx.leaves(spot.aim+Vector3.UP*.25,ceili(8*amount))
		"fountain": fx.splash(spot.aim+(spot.stand-spot.at).normalized()*SPLASH,ceili(9*amount))
		_: fx.puffs(spot.aim,ceili(4*amount))

func _process(delta: float) -> void:
	if GameState.paused or GameState.title_active or _glints==null:
		return
	_time += delta
	if not _shaken.is_empty():
		_tremble(delta)
	# 돈도 먹이도 없으면 멀리서도 반짝여서 어디를 뒤질지 알려 준다.
	var broke := GameState.stock_total()==0 and GameState.money<GameState.bait_won(IncData.START_BAIT)
	var near := 26. if broke else 6.5
	var used := 0
	for spot in spots:
		spot.wait = maxf(0.,spot.wait-delta)
		if spot.wait>0. or spot.kind in NO_COINS or used>=_glints.instance_count:
			continue
		if Vector2(spot.at.x-player.x,spot.at.z-player.z).length()>near:
			continue
		var u := fposmod(_time*(.62 if broke else .36)+spot.seed,1.)
		if u>.34:
			continue
		var s := sin(PI*u/.34)*(2.3 if broke else 1.35)
		var side: Vector3 = (spot.stand-spot.at).normalized()*(.45 if spot.kind=="bush_cluster" else SPLASH if spot.kind=="fountain" else .05 if spot.kind=="vending" else .30)
		_glints.set_instance_transform(used,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),spot.aim+side+Vector3(.12*sin(spot.seed*40.),.10,0)))
		used += 1
	_glints.visible_instance_count = used
