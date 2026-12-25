extends Node3D
## 광장 뒤지기 (v5.5 · ADR-044): 벤치 밑, 분리수거함, 화단 수풀, 자판기 반환구에서 동전이 나온다.
## 돈과 먹이가 모두 떨어져도 여기서 식빵 값을 모을 수 있다. 차에 손대면 경적이 울린다.

const Ground = preload("res://scripts/plaza_ground.gd")
const Layout = preload("res://scripts/plaza_layout.gd")
const Money = preload("res://scripts/coin_mesh.gd")
## 종류 → [조준할 높이, 조준 반지름, 손이 닿는 거리, 하는 말]
const KINDS := {
	"bench": [.30,.80,2.5,"벤치 밑 뒤지기"],
	"trash_bin": [.62,.55,2.2,"쓰레기통 뒤지기"],
	"bush_cluster": [.40,.72,2.7,"수풀 뒤지기"],
	"vending": [.90,.62,2.3,"동전 반환구 뒤지기"],
	"car_compact": [.72,1.10,2.9,"빵빵"],
}

var props: Node3D                 # park_props: 건드린 소품을 흔든다
var swarm: SwarmSim
var fx: Node3D
var player := Vector3(0,-99,0)
var spots: Array[Dictionary] = []
var _glints: MultiMesh
var _time := 0.0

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
			if Vector2(stand.x-at.x,stand.z-at.z).length()>rule[2]-.35:
				continue           # 사람이 다가갈 수 없는 자리
			var point: Vector3 = at+Vector3.UP*float(rule[0])
			var turn := deg_to_rad(placed[kind][i][1])
			if kind=="vending":    # 반환구는 앞면 오른쪽에 있다
				point += Vector3(.375,0,.40).rotated(Vector3.UP,turn)
			if kind in ["vending","bench"]:   # 앞쪽에서 다가선다
				stand = Ground.nearest(at+Vector3(0,0,.75).rotated(Vector3.UP,turn),.16)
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
			best = {"miss":miss,"label":rule[3] if spot.wait<=0. or spot.kind=="car_compact" else "비었어요. 조금 뒤에 다시","act":_touch.bind(spot),"spot":spot}
	return best

func _touch(spot: Dictionary) -> void:
	props.nudge(spot.kind,spot.index)
	if spot.kind=="car_compact":
		if spot.wait<=0.:
			spot.wait = 1.2
			Sfx.play_horn()
			swarm.flock.startle(spot.at,5.5)
			fx.puffs(spot.at+Vector3.UP*.3,4)
		return
	Sfx.play_rummage()
	if spot.kind=="bush_cluster":
		fx.leaves(spot.aim+Vector3.UP*.25,8)
	else:
		fx.puffs(spot.aim,4)
	if spot.wait>0.:
		return
	spot.wait = IncData.RUMMAGE_COOLDOWN*randf_range(.85,1.2)
	var value := GameState.rummage()
	swarm.coins.gift(value,spot.aim+(spot.stand-spot.at).normalized()*.25)

func _process(delta: float) -> void:
	if GameState.paused or GameState.title_active or _glints==null:
		return
	_time += delta
	# 돈도 먹이도 없으면 멀리서도 반짝여서 어디를 뒤질지 알려 준다.
	var broke := GameState.stock_total()==0 and GameState.money<GameState.bait_price(IncData.START_BAIT)
	var near := 26. if broke else 6.5
	var used := 0
	for spot in spots:
		spot.wait = maxf(0.,spot.wait-delta)
		if spot.wait>0. or spot.kind=="car_compact" or used>=_glints.instance_count:
			continue
		if Vector2(spot.at.x-player.x,spot.at.z-player.z).length()>near:
			continue
		var u := fposmod(_time*(.62 if broke else .36)+spot.seed,1.)
		if u>.34:
			continue
		var s := sin(PI*u/.34)*(2.3 if broke else 1.35)
		var side: Vector3 = (spot.stand-spot.at).normalized()*(.45 if spot.kind=="bush_cluster" else .30)
		_glints.set_instance_transform(used,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),spot.aim+side+Vector3(.12*sin(spot.seed*40.),.10,0)))
		used += 1
	_glints.visible_instance_count = used
