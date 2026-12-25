extends Node3D
## 광장의 새 떼 (v5.5). 모은 새의 비율 그대로 네 종류가 섞여 산다.
##   바닥  제자리(_home) 둘레에서 놀다가 먹이(attract) · 휘파람(rally) · 사람(player)에 반응한다
##   지붕  plaza_layout의 자리 600곳. 휘파람을 불면 몇 마리가 내려온다
##   하늘  셰이더가 움직이는 새 띠
## 화면에 보이는 수는 population()이 정한다. 여기의 난수는 화면에만 쓰여 규칙을 바꾸지 않는다.

const Layout = preload("res://scripts/plaza_layout.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const Lod = preload("res://scripts/flock_lod.gd")
const Spacing = preload("res://scripts/flock_spacing.gd")
const MaterialShader = preload("res://scripts/flock.gdshader")
const SPECIES := IncData.SPECIES_IDS
const MAX_GROUND := 1200
const MAX_PERCH := 600
const MAX_SKY := 800
const MAX_NEAR := 72              # 원래 모델로 그리는 가까운 새
const NEAR_REACH := 7.5
const GOLDEN := 2.39996323
const MARCH_LENGTH := 3.6
## 모은 새, 바닥, 지붕, 하늘. 50마리까지는 한 마리씩 그대로 보인다.
const CROWD := [[50,50,0,0],[500,220,0,0],[5_000,420,60,0],[50_000,650,260,0],[500_000,800,420,160],
	[5_000_000,950,520,380],[50_000_000,1060,580,600],[250_000_000,1130,600,720],[1_000_000_000,MAX_GROUND,MAX_PERCH,MAX_SKY]]

# ADR-032 개체별 행동. 상태는 CPU, 자세는 셰이더가 맡는다
# (INSTANCE_CUSTOM.y 음수 = 웅크림, COLOR.a = 고개 좌우 0.5 정면).
const GIRTH := [.32,.18,.46,.52]     # 몸 반지름 (비둘기 크기를 1로 볼 때, SPECIES 순서)
enum B { WANDER, IDLE, PREEN, NAP, LOOK, SQUABBLE, FLEE, HOP, FEED, FLY, LEAVE }
const B_WEIGHTS := [[B.WANDER,40.0],[B.IDLE,16.0],[B.PREEN,7.0],[B.NAP,3.5],[B.LOOK,11.0],[B.SQUABBLE,12.0],[B.HOP,9.0]]

var count := Vector3i.ZERO        # 지금 보이는 바닥 · 지붕 · 하늘
var positions := PackedVector3Array()
var player := Vector3(0,.16,6)    # 사람이 선 자리 (main이 매 프레임 알려 준다)
var player_speed := 0.0
var guests: Array[Vector4] = []      # 쥐·고양이가 선 자리(x, y, z)와 비워 둘 둘레(w)
var march := -1.0                 # 10억 마리 장면: 모두 떠올라 구청 앞을 돈다
var aloft := false                # 부를 때까지 내려오지 않는다

var _rng := RandomNumberGenerator.new()
var _spacing := Spacing.new(MAX_GROUND+64)
var _seats := Layout.perches()
var _taken := {}                  # 도감 동물이 차지한 자리
var _targets := Vector3i.ZERO
var _center := Vector3(0,.16,1)
var _wanted := Vector3(0,.16,1)
var _time := 0.0
var _tick := 0
var _size := Layout.PIGEON_SCALE
var _step := 0.0
var _spread := 0.0                # 간격 벌리기는 프레임 속도와 상관없이 1초에 60번
var _plan_due := true
var _planned := 0
var _rally := 0.0
var _rally_plan := 0.0
var _trim := 0.0
var _reserved := 0                # 관절 모델 손님이 먹고 나서 무리에 낄 자리
var _away: Dictionary = {}        # 비어 있는 지붕 자리
var _near_reach := NEAR_REACH
var _near_count := 0
var _cam := Vector3(0,2,9)
var _seen := [0,0,0,0]

var _home := PackedVector3Array()
var _off := PackedVector3Array()
var _goal := PackedVector3Array()
var _from := PackedVector3Array()
var _focus := PackedVector3Array()
var _vel := PackedVector3Array()
var _st := PackedByteArray()
var _sp := PackedByteArray()
var _air := PackedByteArray()
var _bt := PackedFloat32Array()
var _bdur := PackedFloat32Array()
var _seed := PackedFloat32Array()
var _cycle := PackedFloat32Array()
var _yaw := PackedFloat32Array()
var _look := PackedFloat32Array()
var _look_to := PackedFloat32Array()
var _look_sent := PackedFloat32Array()
var _crouch := PackedFloat32Array()
var _arc := PackedFloat32Array()
var _radius := PackedFloat32Array()
var _pose := PackedColorArray()
var _mate := PackedInt32Array()
var _slot := PackedInt32Array()
var _near := PackedByteArray()
var _all: Array = []

var _materials: Array[ShaderMaterial] = []
var _contact := Lod.contact_material(true)
var _meshes: Array = [[],[]]      # [먼 새, 가까운 새][종] = MultiMesh
var _ids: Array = [[],[]]         # [먼 새, 가까운 새][종] = 칸 → 새 번호
var _scale_of := [1.0,1.0,1.0,1.0]
var roof: MultiMeshInstance3D
var sky: MultiMeshInstance3D

static func population(total: int) -> Vector3i:
	if total<=int(CROWD[0][0]):
		return Vector3i(total,0,0)
	for k in CROWD.size()-1:
		var a: Array = CROWD[k]
		var b: Array = CROWD[k+1]
		if total<int(b[0]):
			var u := log(float(total)/a[0])/log(float(b[0])/a[0])
			return Vector3i(Vector3(a[1],a[2],a[3]).lerp(Vector3(b[1],b[2],b[3]),u).round())
	return Vector3i(MAX_GROUND,MAX_PERCH,MAX_SKY)

func _ready() -> void:
	_rng.seed = 2032
	_all = [positions,_home,_off,_goal,_from,_focus,_vel,_st,_sp,_air,_bt,_bdur,_seed,_cycle,_yaw,_look,_look_to,
		_look_sent,_crouch,_arc,_radius,_pose,_mate,_slot,_near]
	for list in _all:
		list.resize(MAX_GROUND+64)
	for s in SPECIES.size():
		_scale_of[s] = ToonFactory.world_scale(SPECIES[s]+"_base",1.)
		_meshes[0].append(_batch("Far_"+SPECIES[s],MAX_GROUND+64))
		_meshes[1].append(_batch("Near_"+SPECIES[s],MAX_NEAR+8))
		_ids[0].append(PackedInt32Array())
		_ids[1].append(PackedInt32Array())
	roof = _layer("Perches",MAX_PERCH,1)
	sky = _layer("Sky",MAX_SKY,2)
	_dress()
	GameState.settings_changed.connect(func(key: String, _value: Variant) -> void:
		if key=="swarm_density":
			sync())
	GameState.birds_changed.connect(func(_total: int, _added: int) -> void: sync())
	GameState.skin_changed.connect(func(_id: String, _on: bool) -> void: _dress())
	sync()

func _batch(id: String, capacity: int) -> MultiMesh:
	var instance := MultiMeshInstance3D.new()
	instance.name = id
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.instance_count = capacity
	batch.visible_instance_count = 0
	batch.custom_aabb = AABB(Vector3(-58,-2,-70),Vector3(116,56,110))
	instance.multimesh = batch
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return batch

func _shader(layer: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = MaterialShader
	mat.set_shader_parameter("layer",layer)
	_materials.append(mat)
	return mat

func _layer(id: String, capacity: int, layer: int) -> MultiMeshInstance3D:
	var instance: MultiMeshInstance3D
	_batch(id,capacity)
	instance = get_node(id)
	instance.material_override = _shader(layer)
	return instance

## 모자를 쓴 모델과 벗은 모델을 갈아 끼운다.
func _dress() -> void:
	var hat := GameState.skin_on("santa")
	for s in SPECIES.size():
		var far := _shader(0) if _meshes[0][s].mesh==null else _meshes[0][s].mesh.surface_get_material(0) as ShaderMaterial
		_meshes[0][s].mesh = Lod.grounded(Lod.ground(SPECIES[s],hat),far,_contact)
		var data := ToonFactory.flock_mesh(SPECIES[s],hat)
		var body := ToonFactory.create_pigeon_flap_material(data.albedo_tex,.009,true,s==0)
		_meshes[1][s].mesh = Lod.grounded(data.mesh,body,_contact)
	roof.multimesh.mesh = Lod.ground("pigeon",hat)
	sky.multimesh.mesh = Lod.sky(hat)

func sync() -> void:
	var total := GameState.birds_total()
	var next := population(total)
	_targets = Vector3i((Vector3(next)*GameState.get_swarm_density_scale()).round())
	_targets.x = maxi(_targets.x,mini(total,50))

## 저장을 불러왔거나 새로 시작할 때: 날아오는 장면 없이 바로 채운다.
func settle(center: Vector3) -> void:
	_reserved = 0
	_rally = 0.
	march = -1.
	aloft = false
	lift_ring(0.)
	_center = Vector3(center.x,.16,center.z)
	_wanted = _center
	while count.x>0:
		_drop(count.x-1)
	sync()
	_away.clear()
	_taken.clear()
	_near_reach = NEAR_REACH
	while count.x<_targets.x:
		_add(_pick_species(),_center,0.)
	_plan()
	for i in count.x:
		positions[i] = _home[i]
	_fill_layers(true)
	_spacing.clear()
	_size = _bird_size()
	for i in count.x:
		_write(i)

## Current size of a ground pigeon. Visitors and residents are sized from it.
func bird_scale() -> float:
	return _size

func _bird_size() -> float:
	return lerpf(Layout.PIGEON_SCALE,.47,smoothstep(60,550,count.x))

# ---------------------------------------------------------------------------
# 새 넣기 · 빼기
# ---------------------------------------------------------------------------
## 모은 새의 비율에서 가장 모자란 종
func _pick_species() -> int:
	var total := maxf(1.,GameState.birds_total())
	var best := 0
	var most := -INF
	for s in 4:
		var lack: float = float(GameState.birds[SPECIES[s]])/total*(count.x+1)-_seen[s]
		if lack>most:
			most = lack
			best = s
	return best

func _add(species: int, at: Vector3, yaw: float) -> int:
	var i := count.x
	count.x += 1
	_seen[species] += 1
	positions[i] = at
	_off[i] = Vector3.ZERO
	_vel[i] = Vector3.ZERO
	_sp[i] = species
	_st[i] = B.IDLE
	_air[i] = 0
	_bt[i] = _rng.randf_range(.2,2.4)
	_bdur[i] = _bt[i]
	_seed[i] = _rng.randf()
	_cycle[i] = _rng.randf()
	_yaw[i] = yaw
	_look[i] = 0.
	_look_to[i] = 0.
	_look_sent[i] = 9.
	_crouch[i] = 0.
	_mate[i] = -1
	_radius[i] = GIRTH[species]
	_pose[i] = Color(0,0,0,0)
	_near[i] = 0
	_join(i,0)
	_home[i] = Ground.nearest(_center+_spiral(i),0.)
	_plan_due = true
	return i

func _drop(i: int) -> void:
	_quit(i)
	_seen[_sp[i]] -= 1
	var last := count.x-1
	if i!=last:
		for list in _all:
			list[i] = list[last]
		_ids[_near[i]][_sp[i]][_slot[i]] = i
		for k in count.x:
			if _mate[k]==last:
				_mate[k] = i
	count.x = last

## 새를 먼 모델이나 가까운 모델의 목록에 넣는다. 빠진 칸은 마지막 새로 메운다.
func _join(i: int, near: int) -> void:
	var ids: PackedInt32Array = _ids[near][_sp[i]]
	_near[i] = near
	_near_count += near
	_slot[i] = ids.size()
	ids.append(i)
	_ids[near][_sp[i]] = ids
	_meshes[near][_sp[i]].visible_instance_count = ids.size()
	_look_sent[i] = 9.

func _quit(i: int) -> void:
	var near := _near[i]
	var s := _sp[i]
	var ids: PackedInt32Array = _ids[near][s]
	var last := ids[ids.size()-1]
	_near_count -= near
	ids.resize(ids.size()-1)
	if last!=i:
		ids[_slot[i]] = last
		_slot[last] = _slot[i]
		_look_sent[last] = 9.
	_ids[near][s] = ids
	_meshes[near][s].visible_instance_count = ids.size()
	if last!=i:
		_write(last)

func _write(i: int) -> void:
	var batch: MultiMesh = _meshes[_near[i]][_sp[i]]
	var sc: float = _size*_scale_of[_sp[i]]*(.92+.08*_seed[i])
	batch.set_instance_transform(_slot[i],Transform3D(Basis(Vector3.UP,_yaw[i]).scaled(Vector3.ONE*sc),positions[i]))
	batch.set_instance_custom_data(_slot[i],_pose[i])
	batch.set_instance_color(_slot[i],_tint(i))
	_look_sent[i] = _look[i]

func _tint(i: int) -> Color:
	var base := Color.WHITE
	if _near[i]:
		base = ToonFactory.PIGEON_TINT if _sp[i]==0 else Color.WHITE
		base *= .92+.08*_seed[i]
	return Color(base,clampf(.5+.5*_look[i],0,1))

func _fly(i: int, to: Vector3, delay: float, seconds: float, arc: float, state := B.FLY) -> void:
	_st[i] = state
	_from[i] = positions[i]
	_goal[i] = to
	_bdur[i] = seconds
	_bt[i] = seconds+delay
	_arc[i] = arc
	_mate[i] = -1
	_look_to[i] = 0.

## 바깥 하늘에서 날아 들어온다.
func _arrive(species: int, delay: float) -> void:
	var a := _rng.randf()*TAU
	var far := _rng.randf_range(13.,20.)
	var i := _add(species,_center+Vector3(cos(a)*far,_rng.randf_range(7.,13.),sin(a)*far),0.)
	_fly(i,_home[i],delay,_rng.randf_range(1.5,2.2),0.)
	_mate[i] = -3     # 자리를 다시 나누면 도착지도 바뀐다

## 관절 모델 손님이 먹고 나서 무리에 들어올 수 있는지. 자리를 하나 맡아 둔다.
func reserve() -> bool:
	if count.x+_reserved>=_targets.x:
		return false
	_reserved += 1
	return true

func cancel_reserve() -> void:
	_reserved = maxi(0,_reserved-1)

func adopt(species: String, at: Vector3, yaw: float, seed_value: float) -> void:
	cancel_reserve()
	if count.x>=MAX_GROUND+60:
		return
	var i := _add(SPECIES.find(species),at,yaw)
	_seed[i] = seed_value
	_write(i)

func _fill_layers(instant := false) -> void:
	for i in range(count.y,_targets.y):
		_seat(i,_time-5. if instant else _time+_rng.randf()*1.6)
	for i in range(count.z,_targets.z):
		var r := fposmod((i+1)*.61803399,1.)
		sky.multimesh.set_instance_color(i,Color.WHITE)
		sky.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*(.32+r*.25)),Vector3.ZERO))
		sky.multimesh.set_instance_custom_data(i,Color(r*2.-1.,sin(i*1.736),0,_time-5. if instant else _time+r*1.4))
	count.y = _targets.y
	count.z = _targets.z
	roof.multimesh.visible_instance_count = count.y
	sky.multimesh.visible_instance_count = count.z

func _seat(i: int, birth: float) -> void:
	var perch := _seats[i]
	if _taken.has(i):
		_away[i] = true
		roof.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.0001),perch))
		return
	_away.erase(i)
	var basis := Basis(Vector3.UP,atan2(perch.x,perch.z-11.75)).scaled(Vector3.ONE*.49)
	roof.multimesh.set_instance_color(i,Color.WHITE)
	roof.multimesh.set_instance_transform(i,Transform3D(basis,perch))
	roof.multimesh.set_instance_custom_data(i,Color(0,0,0,birth))

## 도감 동물이 앉을 자리를 비운다.
func vacate(at: Vector3, reach: float) -> void:
	for i in _seats.size():
		if _seats[i].distance_squared_to(at)<reach*reach:
			_taken[i] = true
			if i<count.y:
				_seat(i,_time)

# ---------------------------------------------------------------------------
# 자리 나누기: 가운데(_center)에서 해바라기 씨처럼 퍼지고, 막힌 칸은 건너뛴다
# ---------------------------------------------------------------------------
## 그 자리에서 가장 가까운 바닥 새의 몸까지 남는 거리. 먹으러 가는 새는 설 자리로 센다. 많이 모이면 빈자리가 없으니 재지 않는다.
func elbow(p: Vector3) -> float:
	var least := INF
	if count.x>240:
		return least
	for i in count.x:
		var at := _goal[i] if _st[i]==B.FEED or _st[i]==B.FLY else positions[i]
		least = minf(least,Vector2(at.x-p.x,at.z-p.z).length()-_radius[i]*_size)
	return least

func girth(species: String) -> float:
	return GIRTH[SPECIES.find(species)]*_size

func _gap() -> float:
	return lerpf(1.2,.47,smoothstep(8,620,count.x))

func _spiral(k: int) -> Vector3:
	var r := (1.7 if _rally>0. else .5)+_gap()*.5642*sqrt(k+.5)
	return Vector3(cos(k*GOLDEN)*r,0,sin(k*GOLDEN)*r)

func _plan() -> void:
	_plan_due = false
	_planned = count.x
	var gap := _gap()*.5642
	var inner := 1.7 if _rally>0. else .5
	var i := 0
	var k := 0
	var most := count.x*4+260
	while i<count.x and k<most:
		var r := inner+gap*sqrt(k+.5)
		var x := _center.x+cos(k*GOLDEN)*r
		var z := _center.z+sin(k*GOLDEN)*r
		k += 1
		if Ground.open(x,z):
			_home[i] = Vector3(x,Ground.height(x,z),z)
			i += 1
	while i<count.x:
		_home[i] = _home[_rng.randi()%maxi(1,i/2)]
		i += 1
	for j in count.x:
		if _st[j]==B.FLY and _mate[j]==-3:
			_goal[j] = _home[j]

## 무리의 가운데를 옮긴다. 먼 새는 날고 가까운 새는 걸어온다.
func _move_center(to: Vector3, hurry: float) -> void:
	_wanted = Vector3(clampf(to.x,-20,20),.16,clampf(to.z,-18,13))
	if _wanted.distance_to(_center)<(.8 if _rally>0. else .4):
		return
	_center = _wanted
	_plan()
	for i in count.x:
		if _st[i]>=B.FEED:
			continue
		var d := positions[i].distance_to(_home[i])
		if d>9. or (d>3. and not Ground.straight(positions[i],_home[i],.0)):
			_fly(i,_home[i],_rng.randf()*.7/hurry+d*.03,clampf(d/9.,.55,1.9),clampf(d*.16,.5,2.6))

# ---------------------------------------------------------------------------
# 부르기
# ---------------------------------------------------------------------------
## 먹이가 떨어졌다: 가까운 새부터 달려가 조각 둘레에 선다.
## pull = 무리의 가운데를 먹이 쪽으로 얼마나 옮길지 (사람이 던지면 크고, 쥐가 던지면 거의 0)
func attract(point: Vector3, pieces: Array, crowd := 46, pull := .45) -> void:
	var spots: Array = pieces if not pieces.is_empty() else [point]
	if pull>0.:
		_move_center(_center.lerp(point,pull),1.)
	var reach := 7.5
	var eager: Array[Vector2] = []
	for i in count.x:
		if _st[i]<B.FEED:
			var d := positions[i].distance_squared_to(point)
			if d<reach*reach:
				eager.append(Vector2(d,i))
	eager.sort()
	var ranks := PackedInt32Array()
	ranks.resize(spots.size())
	for n in mini(crowd,eager.size()):
		_feed(int(eager[n].y),spots,ranks,0.)
	# 가까운 새가 적으면 멀리 있던 새도 날아온다.
	if pull>.2 and eager.size()<12:
		var more := 0
		for n in count.x:
			var i := (n*37+_tick)%count.x
			if more>=8:
				break
			if _st[i]<B.FEED and positions[i].distance_squared_to(point)>=reach*reach:
				more += 1
				_feed(i,spots,ranks,.1+.07*more)

func _feed(i: int, spots: Array, ranks: PackedInt32Array, fly_delay: float) -> void:
	var at := positions[i]
	var near := 0
	for k in range(1,spots.size()):
		if at.distance_squared_to(spots[k])<at.distance_squared_to(spots[near]):
			near = k
	var piece: Vector3 = spots[near]
	var body: float = _size*_scale_of[_sp[i]]
	var r := body*.62+_gap()*.5*sqrt(ranks[near]+.3)
	ranks[near] += 1
	var out := Vector3(at.x-piece.x,0,at.z-piece.z).normalized()
	if out.is_zero_approx():
		out = Vector3(cos(i*GOLDEN),0,sin(i*GOLDEN))
	out = out.rotated(Vector3.UP,_rng.randf_range(-.5,.5))
	var stand := piece+out*r
	if not Ground.open(stand.x,stand.z):
		stand = piece-out*r
		if not Ground.open(stand.x,stand.z):
			return
	stand.y = Ground.height(stand.x,stand.z)
	_focus[i] = piece
	_goal[i] = stand
	var d := at.distance_to(stand)
	if fly_delay>0. or d>6.:
		_fly(i,stand,fly_delay,clampf(d/9.5,.6,1.7),clampf(d*.14,.6,2.4))
		_mate[i] = -4  # 내려앉으면 먹는다
		return
	_st[i] = B.FEED
	_bdur[i] = 1.9+1.2*_seed[i]
	_bt[i] = _bdur[i]+d/5.6+.05*d
	_look_to[i] = 0.

## 휘이이익~: 가까운 새는 달려오고, 먼 새와 지붕의 새는 날아온다. 몇 초 동안 사람을 따라다닌다.
func rally(seconds := 6.0, from_roof := 22) -> void:
	_rally = maxf(_rally,seconds)
	_rally_plan = 0.
	var near: Array[Vector2] = []
	for i in count.y:
		if not _away.has(i):
			near.append(Vector2(_seats[i].distance_squared_to(player),i))
	near.sort()
	for n in mini(from_roof,near.size()):
		if count.x>=MAX_GROUND+48:
			break
		var seat := int(near[n].y)
		_away[seat] = true
		roof.multimesh.set_instance_transform(seat,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.0001),_seats[seat]))
		var i := _add(0,_seats[seat],0.)
		_fly(i,_home[i],.15+.06*n+_rng.randf()*.3,_rng.randf_range(1.3,1.9),.9)
		_mate[i] = -3
	_move_center(player,2.)

## 놀란 새들이 푸드덕 날아올라 옆으로 옮겨 앉는다.
func startle(at: Vector3, reach: float, most := 40) -> int:
	var flown := 0
	for i in count.x:
		if flown>=most:
			break
		if _st[i]>=B.FLY or positions[i].distance_squared_to(at)>=reach*reach:
			continue
		var out := Vector3(positions[i].x-at.x,0,positions[i].z-at.z).normalized().rotated(Vector3.UP,_rng.randf_range(-.8,.8))
		var to := Ground.nearest(positions[i]+out*_rng.randf_range(2.2,4.4),.14)
		_fly(i,to,_rng.randf()*.18,_rng.randf_range(.75,1.15),_rng.randf_range(1.,1.9))
		flown += 1
	if flown>2:
		Sfx.play_wingbeats()
	return flown

## 나무나 가로등 위에 앉은 새가 놀라 광장으로 내려온다.
func shoo(at: Vector3, reach: float) -> int:
	var flown := 0
	for seat in count.y:
		if _away.has(seat) or _seats[seat].distance_squared_to(at)>=reach*reach or count.x>=MAX_GROUND+48:
			continue
		_away[seat] = true
		roof.multimesh.set_instance_transform(seat,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.0001),_seats[seat]))
		var i := _add(0,_seats[seat],0.)
		_fly(i,_home[i],.05*flown,_rng.randf_range(1.2,1.8),1.1)
		_mate[i] = -3
		flown += 1
	if flown>0:
		Sfx.play_wingbeats()
	return flown

## 다 같이 폴짝폴짝 뛴다. reach를 주면 at 둘레의 새만.
func cheer(at := Vector3.ZERO, reach := INF) -> void:
	for i in count.x:
		if positions[i].distance_squared_to(at)>reach*reach:
			continue
		if _st[i]<=B.LOOK or _st[i]==B.HOP:
			_start_hop(i,Vector3(_rng.randf_range(-.4,.4),0,_rng.randf_range(-.4,.4)),_rng.randf()*1.6)
	Sfx.play_wingbeats()

func rallying() -> bool:
	return _rally>0.

## 10억 마리: 모두 떠올라 구청 앞에서 큰 고리를 그린다.
func launch(stay := false) -> void:
	march = 0.
	aloft = stay
	_rally = 0.
	_near_reach = 0.      # 가까운 모델은 하늘을 돌 줄 모른다
	Sfx.play_wingbeats()

## 도는 새 떼를 위로 띄운다. 사람 키에서 찍는 장면에서 카메라를 스치지 않게 한다.
func lift_ring(height: float) -> void:
	for mat in _materials:
		mat.set_shader_parameter("ring_up",height)

## 노을처럼 온 무리에 빛을 물들인다.
func light(tint: Color) -> void:
	for mat in _materials:
		mat.set_shader_parameter("light_tint",tint)

# ---------------------------------------------------------------------------
# 매 프레임
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	visible = not GameState.title_active
	if not visible or GameState.paused:
		return
	_time += delta
	if march>=0.:
		march += delta
		if march>MARCH_LENGTH and not aloft:
			march = -1.
			_near_reach = NEAR_REACH
	for mat in _materials:
		mat.set_shader_parameter("clock",_time)
		mat.set_shader_parameter("march",march)
	_contact.set_shader_parameter("march",march)
	if count.y!=_targets.y or count.z!=_targets.z:
		_fill_layers()
	var camera := get_viewport().get_camera_3d()
	if camera:
		_cam = camera.global_position
	_grow(delta)
	if march>=.56:
		return
	_step += delta
	if _step+1e-6>=1./60.:
		_simulate(minf(.05,_step))
		_step = 0.

func _grow(delta: float) -> void:
	var lack := _targets.x-_reserved-count.x
	if lack>0:
		for n in mini(lack,3 if lack<60 else 12):
			_arrive(_pick_species(),_rng.randf()*.5)
	elif count.x>_targets.x and _rally<=0.:
		_trim += delta
		if count.x>_targets.x+60:
			_drop(count.x-1)
		elif _trim>.35:
			_trim = 0.
			_send_off()
	if _rally>0.:
		_rally -= delta
		_rally_plan -= delta
		if _rally_plan<=0.:
			_rally_plan = .3
			_move_center(player,2.)
	if _plan_due and (count.x<80 or absi(count.x-_planned)>10):
		_plan()

## 넘치는 새 한 마리를 빈 지붕 자리나 바깥으로 보낸다.
func _send_off() -> void:
	for n in 12:
		var i := _rng.randi()%maxi(1,count.x)
		if _st[i]>=B.FEED:
			continue
		var out := _cam+(positions[i]-_cam).normalized()*26.
		out.y = 11.
		var seat := -1
		if _sp[i]==0 and _away.size()>_taken.size():
			var pick: int = _away.keys()[_rng.randi()%_away.size()]
			if not _taken.has(pick):
				seat = pick
				out = _seats[seat]
		_fly(i,out,0.,clampf(positions[i].distance_to(out)/9.,1.,2.4),1.2,B.LEAVE)
		_mate[i] = -10-seat if seat>=0 else -5
		return

func _simulate(dt: float) -> void:
	_tick += 1
	_size = move_toward(_size,_bird_size(),dt*.48)
	var n := count.x
	if n==0:
		return
	_think(dt)
	_spread = minf(_spread+dt*60.,3.)
	while _spread>.99:
		_spread -= 1.
		_spacing.solve(positions,_radius,_air,n,_size*lerpf(1.,.78,smoothstep(200,900,n)))
		for guest in guests:
			_spacing.part(positions,_air,Vector3(guest.x,0,guest.z),guest.w)
	var crowded := smoothstep(40,360,n)
	var roam := 1.-crowded*.75
	var following := _rally>0.
	var reach := _near_reach*_near_reach
	var near_total := 0
	var gone: Array[int] = []
	var quick_player := player_speed>2.
	for i in n:
		var p := positions[i]
		var cx := p.x-_cam.x
		var cz := p.z-_cam.z
		var away := cx*cx+cz*cz
		var near := _near[i]
		if away<reach*(1.25 if near else 1.):
			near_total += 1
			if near==0 and _near_count<MAX_NEAR:
				_quit(i)
				_join(i,1)
				near = 1
		elif near==1:
			_quit(i)
			_join(i,0)
			near = 0
		var st := _st[i]
		var h := dt
		# 멀리서 천천히 노는 새는 세 번에 한 번, 따라오는 새는 두 번에 한 번만 움직인다.
		if near==0 and st<B.FLEE:
			var skip := 2 if following else 3
			if (i+_tick)%skip!=0:
				continue
			h = dt*skip
		var v := _vel[i]
		var seed_value := _seed[i]
		var fly := 0.0
		var peck := 0.0
		var crouch_to := 0.0
		var face := false
		if st>=B.FLY:
			var left := _bt[i]-h
			_bt[i] = left
			var span := _bdur[i]
			if left<span:
				_air[i] = 1
				var f := clampf(1.-left/span,0.,1.)
				var k := 1.-(1.-f)*(1.-f) if _mate[i]==-3 else f*f*(3.-2.*f)
				var from := _from[i]
				var to := _goal[i]
				var was := p
				p = from.lerp(to,k)
				p.y = lerpf(from.y,to.y,smoothstep(0.,1.,f))+_arc[i]*4.*f*(1.-f)
				# 사람의 얼굴 앞을 가로지르지 않고 비켜 간다. 새마다 거리가 달라 한 줄로 겹치지 않는다.
				var sx := p.x-player.x
				var sz := p.z-player.z
				var clear := (2.4+2.*seed_value)*_arc_room(f)
				var side := sx*sx+sz*sz
				if side<clear*clear and p.y<_cam.y+2.2:
					var l := sqrt(side)+.001
					p.x = player.x+sx/l*lerpf(l,clear,.85)
					p.z = player.z+sz/l*lerpf(l,clear,.85)
				v = (p-was)/h
				fly = smoothstep(0.,.07,f)*(1.-smoothstep(.86,1.,f))
				if f>=1.:
					if st==B.LEAVE:
						gone.append(i)
						continue
					_air[i] = 0
					v = Vector3.ZERO
					if _mate[i]==-4:
						_st[i] = B.FEED
						_bdur[i] = 1.6+seed_value
						_bt[i] = _bdur[i]
					else:
						_set_state(i,B.IDLE,.3+seed_value*1.6,Vector3.ZERO)
			else:
				v = v.lerp(Vector3.ZERO,minf(1.,h*6.))
		elif st==B.HOP:
			var wait := _bt[i]-_bdur[i]
			if wait>0.:
				v = v.lerp(Vector3.ZERO,minf(1.,h*8.))
			else:
				var k := clampf(1.-_bt[i]/maxf(.01,_bdur[i]),0,1)
				var next := _home[i]+_from[i].lerp(_off[i],smoothstep(0.,1.,k))*roam
				var flat := next-p
				flat.y = 0.
				v = (flat*12.).limit_length(4.5)
				fly = sin(PI*k)
		else:
			var goal := _goal[i]
			var speed := 5.8
			var pull := 3.8
			if st!=B.FEED:
				goal = _home[i]+_off[i]*roam
				goal.x += .1*sin(_time*1.28+goal.z*.54)
				goal.z += .1*cos(_time*1.61+goal.x*.61)
				# 사람이 선 자리의 새들은 경계에 겹겹이 쌓이지 않고 둘레 3m 안에 고르게 비켜선다.
				var ux := goal.x-player.x
				var uz := goal.z-player.z
				var ur := ux*ux+uz*uz
				if ur<9. and not quick_player:
					ur = sqrt(ur)+.001
					var out := (1.2+.6*ur)/ur
					goal.x = player.x+ux*out
					goal.z = player.z+uz*out
				var gx := goal.x-p.x
				var gz := goal.z-p.z
				var far := gx*gx+gz*gz
				if following:
					speed = 6.4
					pull = 3.2 if far>.6 else 1.1
				elif st==B.FLEE:
					speed = 3.6
				else:
					speed = 1.25 if far<5. else 3.2
					pull = 1.1
			var d := Vector3(goal.x-p.x,0.,goal.z-p.z)
			v = v.lerp((d*pull).limit_length(speed),minf(1.,h*(8. if speed>3. else 4.)))
			if st==B.FEED and d.length_squared()<.2:
				peck = ToonFactory.peck_pulse(fposmod(_time+seed_value,.62))
				face = true
			elif st<B.FLEE:
				var pose := _idle_pose(i,seed_value)
				peck = pose.x
				crouch_to = pose.y
				if pose.z>=0.:
					fly = pose.z
		# 사람이 지나가면 길을 터 준다.
		if st<B.FLY:
			var ax := p.x-player.x
			var az := p.z-player.z
			var gap := ax*ax+az*az
			var room := 1.5 if quick_player else 1.05
			if gap<room*room:
				var l := sqrt(gap)+.001
				var shove := (room-l)*(9. if quick_player else 5.)
				v.x += ax/l*shove*h*6.
				v.z += az/l*shove*h*6.
				if quick_player and st!=B.HOP and st!=B.FLEE and _rng.randf()<.25:
					_start_hop(i,Vector3(ax/l,0,az/l)*_rng.randf_range(.9,1.6),0.)
			p.x += v.x*h
			p.z += v.z*h
			var floor_y := Ground.height(p.x,p.z)
			if st==B.HOP:
				p.y = floor_y+fly*.5*_size*roam
			else:
				p.y = move_toward(p.y,floor_y,h*2.4)
		var pace := Vector2(v.x,v.z).length()
		if face:
			_yaw[i] = lerp_angle(_yaw[i],atan2(p.x-_focus[i].x,p.z-_focus[i].z),minf(1.,h*11.))
		elif pace<.2 and (st==B.SQUABBLE or st==B.LOOK):
			_yaw[i] = _face_yaw(i,p)
		elif pace>.09:
			_yaw[i] = lerp_angle(_yaw[i],atan2(-v.x,-v.z),minf(1.,h*12.))
		var sc: float = _size*_scale_of[_sp[i]]*(.92+.08*seed_value)
		_cycle[i] = fposmod(_cycle[i]+minf(5.7,pace/(sc*.61))*h*(1.-fly),1.)
		_crouch[i] = move_toward(_crouch[i],crouch_to,h*2.)
		_look[i] = move_toward(_look[i],_look_to[i],h*(9. if st==B.LOOK else 2.5))
		if near and fly>.02:
			_cycle[i] = fposmod(_cycle[i]+h*(4.6 if st>=B.FLY else 6.),1.)   # 날갯짓
		var walking := smoothstep(.04,.38,pace)*(1.-fly)
		var pose_now := Color(_cycle[i],walking if _crouch[i]<.02 else -_crouch[i],peck,fly)
		_pose[i] = pose_now
		_vel[i] = v
		positions[i] = p
		var batch: MultiMesh = _meshes[near][_sp[i]]
		var at := _slot[i]
		batch.set_instance_transform(at,Transform3D(Basis(Vector3.UP,_yaw[i]).scaled(Vector3(sc,sc,sc)),p))
		batch.set_instance_custom_data(at,pose_now)
		if absf(_look[i]-_look_sent[i])>.008:
			_look_sent[i] = _look[i]
			batch.set_instance_color(at,_tint(i))
	# 가까운 새가 너무 많으면 원래 모델로 그리는 거리를 줄인다.
	_near_reach = clampf(_near_reach*(.96 if near_total>MAX_NEAR-6 else 1.01),1.6,NEAR_REACH)
	gone.reverse()
	for i in gone:
		if _mate[i]<=-10:
			_seat(-10-_mate[i],_time-5.)
		_drop(i)

# ---------------------------------------------------------------------------
# ADR-032 놀기: 산책 · 멍때리기 · 깃털 고르기 · 졸기 · 두리번 · 다툼(→도망) · 같이 폴짝
# ---------------------------------------------------------------------------
func _think(dt: float) -> void:
	for i in count.x:
		var st := _st[i]
		if st>=B.FLY:
			continue
		_bt[i] -= dt
		if _bt[i]>0.:
			continue
		if st==B.SQUABBLE:
			var j := _mate[i]
			if _rng.randf()<.5 and j>=0 and j<count.x:
				var away := (positions[i]-positions[j]).slide(Vector3.UP).normalized()
				if away.is_zero_approx():
					away = Vector3.RIGHT
				_set_state(i,B.FLEE,.55,_clamp_off(_off[i]+away*1.6))
				continue
		_pick_state(i)

func _pick_state(i: int) -> void:
	var r := _rng.randf()*98.5
	var st: int = B.WANDER
	for w in B_WEIGHTS:
		r -= float(w[1])
		if r<=0:
			st = int(w[0])
			break
	if _rally>0. and st in [B.NAP,B.PREEN,B.HOP]:
		st = B.LOOK
	match st:
		B.WANDER:
			var ang := _rng.randf()*TAU
			_set_state(i,B.WANDER,_rng.randf_range(2.,5.),_clamp_off(_off[i]+Vector3(cos(ang),0,sin(ang))*_rng.randf_range(.5,1.4)))
		B.PREEN:
			_set_state(i,B.PREEN,_rng.randf_range(2.,4.),_off[i])
			_look_to[i] = .85 if _rng.randf()<.5 else -.85
		B.SQUABBLE:
			var j := _nearest_free(i,_size*3.2)
			if j<0:
				_set_state(i,B.IDLE,_rng.randf_range(.6,1.4),_off[i])
				return
			var dur := _rng.randf_range(.5,.7)
			_set_state(i,B.SQUABBLE,dur,_off[i])
			_set_state(j,B.SQUABBLE,dur+.6,_off[j])
			_mate[i] = j
			_mate[j] = i
		B.HOP:
			var ang := _rng.randf()*TAU
			var shift := Vector3(cos(ang),0,sin(ang))*_rng.randf_range(1.,1.6)
			_start_hop(i,shift,0.)
			# 근처 2~4마리가 0.1~0.2초 시차로 같이 옮겨 앉는다.
			var followers := 0
			var want := _rng.randi_range(2,4)
			for k in 16:
				var j := _rng.randi()%maxi(1,count.x)
				if j==i or _st[j]>B.LOOK or positions[j].distance_squared_to(positions[i])>_size*_size*16.:
					continue
				followers += 1
				_start_hop(j,shift+Vector3(_rng.randf_range(-.3,.3),0,_rng.randf_range(-.3,.3)),.1*followers+_rng.randf()*.1)
				if followers>=want:
					break
		_:
			_set_state(i,st,{B.IDLE:_rng.randf_range(.8,2.6),B.NAP:_rng.randf_range(3.,6.),B.LOOK:_rng.randf_range(1.4,2.8)}[st],_off[i])
			if st==B.LOOK:
				_mate[i] = -2 if _rng.randf()<.35 or _rally>0. else -1 # -2 = 사람을 빤히

func _set_state(i: int, st: int, dur: float, off: Vector3) -> void:
	_st[i] = st
	_bt[i] = dur
	_bdur[i] = dur
	_off[i] = off
	_mate[i] = -1
	if st!=B.PREEN:
		_look_to[i] = 0.

func _start_hop(i: int, shift: Vector3, delay: float) -> void:
	_st[i] = B.HOP
	_bdur[i] = .55
	_bt[i] = .55+delay
	_from[i] = _off[i]
	_off[i] = _clamp_off(_off[i]+shift)
	_yaw[i] = atan2(-shift.x,-shift.z)
	_look_to[i] = 0.

func _clamp_off(o: Vector3) -> Vector3:
	o.y = 0
	return o.limit_length(1.8)

func _nearest_free(i: int, radius: float) -> int:
	var best := -1
	var best_d := radius*radius
	for k in 24:
		var j := _rng.randi()%maxi(1,count.x)
		if j==i or _st[j]>B.IDLE:
			continue
		var d := positions[j].distance_squared_to(positions[i])
		if d<best_d:
			best_d = d
			best = j
	return best

# 상태별 자세: x = 쪼기, y = 웅크림 목표, z = 날갯짓(-1 = 그대로)
func _idle_pose(i: int, seed_value: float) -> Vector3:
	var ph := seed_value*TAU
	match _st[i]:
		B.IDLE:
			return Vector3(ToonFactory.peck_pulse(fposmod(_time*.8+ph,1.3)),0,-1)
		B.PREEN:
			_look_to[i] = signf(_look_to[i] if _look_to[i]!=0 else 1.)*(.82+.08*sin(_time*7.+ph))
			return Vector3(.25+.2*sin(_time*11.+ph),.25,-1)
		B.NAP:
			_look_to[i] = .35
			return Vector3(.18+.06*sin(_time*1.6+ph),1,-1)
		B.LOOK:
			if _mate[i]==-2:
				_look_to[i] = .06*sin(_time*2.+ph)
				return Vector3.ZERO
			# 홱-홱-: 0.35~0.6초마다 왼쪽/정면/오른쪽으로 고개를 꺾는다.
			var slot := floori((_time+ph)/(.35+.25*seed_value))
			var q := posmod(slot+i,4)
			_look_to[i] = 0. if q&1 else (-.32 if q==0 else .32)
			return Vector3.ZERO
		B.SQUABBLE:
			return Vector3(0,0,.35+.35*sin(_time*34.+ph))
	return Vector3(0,0,-1)

## 날기 시작할 때와 내려앉을 때는 비키지 않는다(제자리에서 튀지 않게).
static func _arc_room(f: float) -> float:
	return smoothstep(0.,.25,f)*(1.-smoothstep(.72,.98,f))

func _face_yaw(i: int, p: Vector3) -> float:
	var to := Vector3.ZERO
	if _st[i]==B.SQUABBLE and _mate[i]>=0:
		to = positions[_mate[i]]-p
	elif _st[i]==B.LOOK and _mate[i]==-2:
		to = _cam-p
	if to.length_squared()<.0001:
		return _yaw[i]
	return lerp_angle(_yaw[i],atan2(-to.x,-to.z),.2)
