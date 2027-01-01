extends Node3D
## 광장의 비둘기 떼 (v5.6 · ADR-046). 비둘기 8종이 저마다 제 모델로 섞여 산다.
## 10억 마리를 많아야 150마리로 보여 준다: 색이 하나 오를 때마다 열 배를 대표하고(flock_mix),
## 군단이 커지면 낮은 색이 날아가고 높은 색이 날아와 자리를 바꾼다.
##   바닥  제자리(_home) 둘레에서 놀다가 먹이(attract) · 휘파람(rally) · 사람(player)에 반응한다
##   지붕  plaza_layout의 자리. 휘파람을 불면 몇 마리가 내려온다
##   하늘  셰이더가 움직이는 새 띠
## 거리에 따라 면 수가 다른 다섯 모델(flock_lod)을 쓴다. 모두 같은 새를 줄인 것이고 재질과 색도 같다.
## 품종마다 모델이 다르니 [품종 × 모델]마다 MultiMesh를 하나씩 두고, 새가 없는 것은 숨겨 그리기 비용을 없앤다.
## 여기의 난수는 화면에만 쓰여 규칙을 바꾸지 않는다.

const Layout = preload("res://scripts/plaza_layout.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const Lod = preload("res://scripts/flock_lod.gd")
const Spacing = preload("res://scripts/flock_spacing.gd")
const Mix = preload("res://scripts/flock_mix.gd")
const MAX_GROUND := 640
const MAX_PERCH := 600
const MAX_SKY := 800
const FEAST := Vector3i(600,MAX_PERCH,MAX_SKY)    # 엔딩에서만 온 광장을 가득 채운다
## 바닥의 새가 모델 0 · 1 · 2를 쓰는 거리: [가장 멀리, 붐빌 때, 한 번에 그릴 새]. 그 너머는 3
const REACH := [[4.4,1.8,40],[6.6,3.2,120],[8.8,6.4,300]]
const SPECK_AT := 16.0            # 지붕의 새는 이 너머에서 모델 4를 쓴다
const HIDDEN := Lod.LEVELS        # 화면 밖에 있어 그리지 않는 새
const ROW := 20                   # MultiMesh.buffer에서 새 한 마리가 차지하는 칸
const NEAR := 4                   # 바닥의 새가 쓰는 모델 수 (0~3)
const FIRST := 32                 # MultiMesh를 처음 만들 때의 칸 수. 모자라면 배로 늘린다
const GOLDEN := 2.39996323
const MARCH_LENGTH := 3.6
# ADR-032 개체별 행동. 상태는 CPU, 자세는 셰이더가 맡는다
# (INSTANCE_CUSTOM.y 음수 = 웅크림, COLOR.a = 고개 좌우 0.5 정면).
const ROOMY := Vector2(.80,.44)      # 서로 벌리는 거리(m): 몇 마리 없을 때와 붐빌 때
const RING := Vector2(.5,1.7)        # 무리 가운데와 휘파람을 분 사람 둘레에 비워 두는 반지름(m)
const PACE := {"stroll":.68,"catch_up":2.0,"flee":2.4,"feed":4.0,"follow":4.6}      # 걷고 뛰는 빠르기(m/초)
const ROAM := 1.25                   # 제자리에서 멀어져도 되는 거리(m)
const EMPEROR := 6                   # 황금 제왕은 가슴을 펴고 천천히 걷는다
const SWAGGER := .55
enum B { WANDER, IDLE, PREEN, NAP, LOOK, SQUABBLE, FLEE, HOP, FEED, FLY, LEAVE }
const BLOWN := -6                 # 낮은 비행으로 바깥쪽에 착지한다
const B_WEIGHTS := [[B.WANDER,40.0],[B.IDLE,16.0],[B.PREEN,7.0],[B.NAP,3.5],[B.LOOK,11.0],[B.SQUABBLE,12.0],[B.HOP,9.0]]

var count := Vector3i.ZERO        # 지금 보이는 바닥 · 지붕 · 하늘
var positions := PackedVector3Array()
var player := Vector3(0,.16,6)    # 사람이 선 자리 (main이 매 프레임 알려 준다)
var player_speed := 0.0
var guests: Array[Vector4] = []      # 쥐·고양이가 선 자리(x, y, z)와 비워 둘 둘레(w)
var march := -1.0                 # 10억 마리 장면: 모두 떠올라 소용돌이친다
var aloft := false                # 부를 때까지 내려오지 않는다

var _rng := RandomNumberGenerator.new()
var _spacing := Spacing.new(MAX_GROUND+64)
var _seats := Layout.perches()
var _taken := {}                  # 동물 동료가 차지한 자리
var _want: Array[PackedInt32Array] = []       # 색마다 바라는 수 [바닥, 지붕, 하늘]
var _have := PackedInt32Array()               # 바닥에 있거나 오는 중인 수 (떠나는 새는 뺀다)
var _held := PackedInt32Array()               # 관절 모델 손님이 먹고 나서 무리에 낄 자리
var _tiers := IncData.tiers()
var _feast := false
var _center := Vector3(0,.16,1)
var _wanted := Vector3(0,.16,1)
var _time := 0.0
var _tick := 0
var _step := 0.0
var _spread := 0.0                # 간격 벌리기는 프레임 속도와 상관없이 1초에 60번
var _plan_due := true
var _planned := 0
var _rally := 0.0
var _rally_plan := 0.0
var _rally_gap := 0.0
var _trim := 0.0
var _away: Dictionary = {}        # 비어 있는 지붕 자리
var _reach := [REACH[0][0],REACH[1][0],REACH[2][0]]
var _rim := 0.0                   # 외곽선을 지우는 거리로 재질에 넣어 둔 값
var _drawn := [0,0,0,0]           # 바닥 모델마다 지금 그리는 새
var _recoat := 0.0
var _cam := Vector3(0,2,9)
var _cam_was := Vector3.INF
var _ahead := Vector3.FORWARD     # 카메라가 보는 쪽
var _ahead_was := Vector3.FORWARD
var _view := Transform3D.IDENTITY # 광장의 자리를 카메라에서 본 자리로 바꾼다
var _tall := INF                  # 화면 끝까지의 기울기 (세로, 가로)
var _wide := INF

var _home := PackedVector3Array()
var _off := PackedVector3Array()
var _goal := PackedVector3Array()
var _from := PackedVector3Array()
var _focus := PackedVector3Array()
var _vel := PackedVector3Array()
var _st := PackedByteArray()
var _tier := PackedByteArray()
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
var _level := PackedByteArray()
var _crumbs := PackedByteArray()  # 1 = 쥐나 살포기의 먹이를 먹는 중. 사람이 던지면 두고 달려간다
var _landed := PackedFloat32Array()           # 내려앉은 지 몇 초인지
var _gust := PackedInt64Array()               # 바닥 새를 들어 올린 충격파. 연타 중에는 중복해서 들지 않는다.
var _launch := PackedVector4Array()           # xz 이동량, y 정점(음수면 낮은 비행), w 파면이 닿는 시각
var _drift := PackedVector3Array()
var _all: Array = []

var _skins: Array[ShaderMaterial] = []        # 바닥 새의 재질
var _airy: Array[ShaderMaterial] = []         # 지붕과 하늘 새의 재질: 늘 시계를 본다
var _wound: Array = []                        # 지붕과 하늘의 [MultiMesh, 그 재질들]
var _contact := Lod.contact_material(true)
var _meshes: Array[MultiMesh] = []            # 바닥의 새 [품종 * NEAR + 모델 0~3]
var _ids: Array[PackedInt32Array] = []        # 위와 같은 차례로: 칸 → 새 번호
var _roof: Array[MultiMesh] = []              # 지붕의 새 [품종 * NEAR + 모델 1~4]
var _rows: Array[PackedFloat32Array] = []     # 지붕 자리마다 MultiMesh에 넣을 값
var _seat_tier := PackedByteArray()
var _sky_tier := PackedByteArray()
var _roof_due := true
var _roof_from := Vector3.INF                 # 지붕의 새를 나눌 때 카메라가 있던 자리
var _sky: Array[MultiMesh] = []               # 하늘의 새 [품종]
var _sky_rows: Array[PackedFloat32Array] = []
var _sky_due := true
var _sky_birds: Array[ArrayMesh] = []         # 품종마다 [멀리 띠로 날 때, 가까이 와서 소용돌이칠 때]
var _holder := {}                             # MultiMesh → 그리는 노드
var _stride := PackedFloat32Array()           # 품종마다 한 걸음의 길이, 부리가 닿는 거리, 몸 반지름 (키를 1로 볼 때)
var _beak := PackedFloat32Array()
var _belly := PackedFloat32Array()

func _ready() -> void:
	_rng.seed = 2032
	_have.resize(Mix.TIERS)
	_held.resize(Mix.TIERS)
	_all = [positions,_home,_off,_goal,_from,_focus,_vel,_st,_tier,_air,_bt,_bdur,_seed,_cycle,_yaw,_look,_look_to,
		_look_sent,_crouch,_arc,_radius,_pose,_mate,_slot,_level,_crumbs,_landed,_gust,_launch,_drift]
	for list in _all:
		list.resize(MAX_GROUND+64)
	for t in Mix.TIERS:
		var body := ToonFactory.joints(t)
		_stride.append(body.gait[0])
		_beak.append(body.reach-.04)           # 부리 끝이 조각 가운데를 살짝 지나게 선다
		_belly.append(body.girth)
		for level in NEAR:
			_meshes.append(_batch("Ground_%d_%d" % [t,level]))
			_ids.append(PackedInt32Array())
		for level in NEAR:
			_roof.append(_batch("Perches_%d_%d" % [t,level+1]))
		_sky.append(_batch("Sky_%d" % t))
	_seat_tier.resize(MAX_PERCH)
	_sky_tier.resize(MAX_SKY)
	for i in MAX_PERCH:
		_rows.append(_perch_row(i))
	for i in MAX_SKY:
		_sky_rows.append(PackedFloat32Array())
	_dress()
	GameState.settings_changed.connect(func(key: String, _value: Variant) -> void:
		if key=="swarm_density":
			sync())
	GameState.pigeons_changed.connect(func(_total: int, _added: int) -> void: sync())
	GameState.skin_changed.connect(func(_id: String, _on: bool) -> void: _dress())
	sync()

func _batch(id: String) -> MultiMesh:
	var instance := MultiMeshInstance3D.new()
	instance.name = id
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.instance_count = FIRST
	batch.visible_instance_count = 0
	batch.custom_aabb = AABB(Vector3(-58,-2,-70),Vector3(116,56,110))
	instance.multimesh = batch
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visible = false
	add_child(instance)
	_holder[batch] = instance
	return batch

## 그릴 마릿수를 정한다. 하나도 없는 것은 숨긴다.
func _use(batch: MultiMesh, used: int) -> void:
	if batch.visible_instance_count!=used:
		batch.visible_instance_count = used
		(_holder[batch] as Node3D).visible = used>0

## 지붕과 하늘처럼 줄을 통째로 새로 적는 것
func _refill(batch: MultiMesh, rows: PackedFloat32Array) -> void:
	var used := rows.size()/ROW
	if used>0:
		var room := batch.instance_count
		while room<used:
			room *= 2
		if room!=batch.instance_count:
			batch.instance_count = room
		rows.resize(room*ROW)
		batch.buffer = rows
	_use(batch,used)

## 모자를 쓴 모델과 벗은 모델을 갈아 끼운다.
func _dress() -> void:
	var hat := GameState.skin_on("santa")
	_skins.clear()
	_airy.clear()
	_wound.clear()
	_sky_birds.clear()
	for t in Mix.TIERS:
		for level in NEAR:
			_meshes[t*NEAR+level].mesh = _bird(t,level,hat,0)
			var from := _airy.size()
			_roof[t*NEAR+level].mesh = _bird(t,level+1,hat,1)
			_wound.append([_roof[t*NEAR+level],_airy.slice(from)])
		var first := _airy.size()
		_sky_birds.append_array([_bird(t,Lod.SPECK,hat,2),_bird(t,Lod.FAR,hat,2)])
		_wound.append([_sky[t],_airy.slice(first)])
	_rim = 0.
	_wave()

## layer 1(지붕)과 2(하늘)는 셰이더가 시계를 보고 움직인다.
func _bird(tier: int, level: int, hat: bool, layer: int) -> ArrayMesh:
	var mesh := Lod.bird(level,hat,_contact if layer==0 else null,tier)
	var skin := mesh.surface_get_material(0) as ShaderMaterial
	while skin:
		skin.set_shader_parameter("layer",layer)
		(_skins if layer==0 else _airy).append(skin)
		skin = skin.next_pass as ShaderMaterial
	return mesh

## 10억 마리의 소용돌이가 몇 초째인지 모든 재질에 알린다.
func _wave() -> void:
	for skin in _skins+_airy:
		skin.set_shader_parameter("clock",_time)
		skin.set_shader_parameter("march",march)
	_contact.set_shader_parameter("march",march)
	for t in _sky.size():
		_sky[t].mesh = _sky_birds[t*2+int(march>=0.)]

## 지붕과 하늘의 새는 셰이더가 시계를 보고 움직인다. 지금 그리는 것만 시계를 맞춘다.
func _wind() -> void:
	for pair: Array in _wound:
		if pair[0].visible_instance_count>0:
			for skin: ShaderMaterial in pair[1]:
				skin.set_shader_parameter("clock",_time)

## 외곽선이 없는 모델로 바뀌는 거리에서 선이 다 사라지게 맞춘다.
func _fade_rim() -> void:
	if absf(_rim-_reach[2])>.02:
		_rim = _reach[2]
		for skin in _skins:
			skin.set_shader_parameter("rim",Vector2(_rim*.64,_rim))

## 지금 마릿수에 맞는 색 구성을 다시 셈한다. 실제로 바뀌는 것은 _grow()와 _recolor()가 조금씩 한다.
func sync() -> void:
	var most := roundi(Mix.MOST*GameState.get_swarm_density_scale())
	_want = Mix.layers(GameState.pigeons,maxi(most,mini(GameState.pigeons,50)))
	if _feast:
		for k in 3:
			_want[k] = _swell(_want[k],FEAST[k])

## 같은 색 비율로 수만 늘린다.
static func _swell(from: PackedInt32Array, to: int) -> PackedInt32Array:
	var all := Mix.count(from)
	var out := PackedInt32Array()
	var due := 0.
	for n in from:
		due += float(n)*to/maxi(1,all)
		out.append(roundi(due))
		due -= out[out.size()-1]
	return out

## 엔딩: 온 하늘과 지붕의 비둘기까지 모두 부른다. release()까지 이대로 있는다.
func summon() -> void:
	_feast = true
	sync()

func release() -> void:
	_feast = false
	sync()

## 저장을 불러왔거나 새로 시작할 때: 날아오는 장면 없이 바로 채운다.
func settle(center: Vector3) -> void:
	_held.fill(0)
	_rally = 0.
	march = -1.
	aloft = false
	_center = Vector3(center.x,.16,center.z)
	_wanted = _center
	while count.x>0:
		_drop(count.x-1)
	sync()
	_away.clear()
	_taken.clear()
	_wave()
	count.y = 0
	count.z = 0
	for n in Mix.count(_want[0]):
		_add(Mix.neediest(_want[0],_have),_center,0.)
	_plan()
	for i in count.x:
		positions[i] = _home[i]
	_fill_layers(true)
	_spacing.clear()
	for i in count.x:
		_write(i)

# ---------------------------------------------------------------------------
# 새 넣기 · 빼기
# ---------------------------------------------------------------------------
func _add(tier: int, at: Vector3, yaw: float) -> int:
	var i := count.x
	count.x += 1
	_have[tier] += 1
	positions[i] = at
	_off[i] = Vector3.ZERO
	_vel[i] = Vector3.ZERO
	_tier[i] = tier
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
	_radius[i] = girth(tier)
	_pose[i] = Color(0,0,0,0)
	_level[i] = HIDDEN
	_crumbs[i] = 0
	_landed[i] = 9.
	_gust[i] = 0
	_drift[i] = Vector3.ZERO
	_home[i] = Ground.nearest(_center+_spiral(i),0.)
	_plan_due = true
	return i

func _drop(i: int) -> void:
	_quit(i)
	if _st[i]!=B.LEAVE:
		_have[_tier[i]] -= 1
	var last := count.x-1
	if i!=last:
		for list in _all:
			list[i] = list[last]
		if _level[i]!=HIDDEN:
			_ids[_tier[i]*NEAR+_level[i]][_slot[i]] = i
		for k in count.x:
			if _mate[k]==last:
				_mate[k] = i
	count.x = last

## 새를 모델 하나의 목록에 넣는다. 빠진 칸은 마지막 새로 메운다.
func _join(i: int, level: int) -> void:
	var k := _tier[i]*NEAR+level
	var batch := _meshes[k]
	_level[i] = level
	_drawn[level] += 1
	_slot[i] = _ids[k].size()
	_ids[k].append(i)
	if _slot[i]>=batch.instance_count:
		batch.instance_count *= 2          # 칸을 늘리면 적어 둔 것이 지워진다
		for other in _ids[k]:
			_write(other)
	_use(batch,_ids[k].size())
	_look_sent[i] = 9.

func _quit(i: int) -> void:
	var level := _level[i]
	if level==HIDDEN:
		return
	var k := _tier[i]*NEAR+level
	var last := _ids[k][_ids[k].size()-1]
	_level[i] = HIDDEN
	_drawn[level] -= 1
	_ids[k].resize(_ids[k].size()-1)
	if last!=i:
		_ids[k][_slot[i]] = last
		_slot[last] = _slot[i]
	_use(_meshes[k],_ids[k].size())
	if last!=i:
		_write(last)

## 새 한 마리의 키(m): 종류마다 기획 표의 키에서 조금씩만 다르다
func _scale(i: int) -> float:
	return height(_tier[i],_seed[i])

static func height(tier: int, seed_value: float) -> float:
	return float(IncData.tiers()[tier].tall)*(.96+.08*seed_value)

func _write(i: int) -> void:
	if _level[i]==HIDDEN:
		return
	var batch := _meshes[_tier[i]*NEAR+_level[i]]
	batch.set_instance_transform(_slot[i],_frame(i))
	batch.set_instance_custom_data(_slot[i],_pose[i])
	batch.set_instance_color(_slot[i],_tint(i))
	_look_sent[i] = _look[i]

## 새가 선 자리. 내려앉은 순간에는 납작하게 눌렸다가 펴진다.
func _frame(i: int) -> Transform3D:
	var tall := ToonFactory.squash(_landed[i])
	var wide := 1.5-.5*tall
	return Transform3D(Basis(Vector3.UP,_yaw[i]).scaled(Vector3(wide,tall,wide)*_scale(i)),positions[i]+_drift[i])

## 색과 고개 방향. 소용돌이칠 때는 고개 자리에 새마다 다른 씨앗을 넣어 서로 다른 길로 난다.
func _tint(i: int) -> Color:
	return Lod.dress(_tier[i],_seed[i],_seed[i] if march>=0. else clampf(.5+.5*_look[i],0,1))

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
func _arrive(tier: int, delay: float) -> void:
	var a := _rng.randf()*TAU
	var far := _rng.randf_range(13.,20.)
	var i := _add(tier,_center+Vector3(cos(a)*far,_rng.randf_range(7.,13.),sin(a)*far),0.)
	_fly(i,_home[i],delay,_rng.randf_range(1.5,2.2),0.)
	_mate[i] = -3     # 자리를 다시 나누면 도착지도 바뀐다

## 관절 모델 손님이 먹고 나서 무리에 들어올 수 있는지. 그 색이 모자랄 때만 자리를 하나 맡아 둔다.
func reserve(tier: int) -> bool:
	if _have[tier]+_held[tier]>=_want[0][tier]:
		return false
	_held[tier] += 1
	return true

func adopt(tier: int, at: Vector3, yaw: float, seed_value: float) -> void:
	_held[tier] = maxi(0,_held[tier]-1)
	if count.x>=MAX_GROUND+60:
		return
	var i := _add(tier,at,yaw)
	_seed[i] = seed_value
	_join(i,1)           # 다음 프레임에 거리를 재기 전에도 자리가 비지 않게 한다
	_write(i)

func _fill_layers(instant := false) -> void:
	var seats := Mix.count(_want[1])
	var sky := Mix.count(_want[2])
	var have := PackedInt32Array()
	have.resize(Mix.TIERS)
	for i in mini(count.y,seats):
		have[_seat_tier[i]] += 1
	for i in range(count.y,seats):
		_seat_tier[i] = maxi(0,Mix.neediest(_want[1],have))
		have[_seat_tier[i]] += 1
		_seat(i,_time-5. if instant else _time+_rng.randf()*1.6)
	have.fill(0)
	for i in mini(count.z,sky):
		have[_sky_tier[i]] += 1
	for i in range(count.z,sky):
		_sky_tier[i] = maxi(0,Mix.neediest(_want[2],have))
		have[_sky_tier[i]] += 1
		_sky_rows[i] = _sky_row(i,_time-5. if instant else _time+fposmod((i+1)*.61803399,1.)*1.4)
	count.y = seats
	count.z = sky
	_sky_due = true
	_roof_due = true

## 하늘 새 한 마리의 크기, 색, 셰이더에 넘길 값 [흔들림 둘, 번호(나는 길), 내려오는 때]
func _sky_row(i: int, birth: float) -> PackedFloat32Array:
	var r := fposmod((i+1)*.61803399,1.)
	var size := height(_sky_tier[i],r)
	var coat := Lod.dress(_sky_tier[i],r)
	return PackedFloat32Array([size,0,0,0,0,size,0,0,0,0,size,0,coat.r,coat.g,coat.b,coat.a,r*2.-1.,sin(i*1.736),i,birth])

func _sort_sky() -> void:
	if not _sky_due:
		return
	_sky_due = false
	var rows: Array[PackedFloat32Array] = []
	for t in Mix.TIERS:
		rows.append(PackedFloat32Array())
	for i in count.z:
		rows[_sky_tier[i]].append_array(_sky_rows[i])
	for t in Mix.TIERS:
		_refill(_sky[t],rows[t])

## 지붕과 하늘의 새는 멀리 있다. 색 구성이 바뀌면 보이지 않거나 먼 새부터 한 마리씩 옷을 갈아입힌다.
func _recolor(delta: float) -> void:
	_recoat -= delta
	if _recoat>0. or _feast:
		return
	_recoat = .4
	for layer in 2:
		var list := _seat_tier if layer==0 else _sky_tier
		var most: int = count.y if layer==0 else count.z
		var have := PackedInt32Array()
		have.resize(Mix.TIERS)
		for i in most:
			have[list[i]] += 1
		var to := Mix.neediest(_want[layer+1],have)
		if to<0:
			continue
		var first := _rng.randi()%maxi(1,most)
		for n in most:
			var i := (first+n)%most
			if have[list[i]]<=_want[layer+1][list[i]] or layer==0 and not _away.has(i) and _seats[i].distance_to(_cam)<16. and _in_view(_seats[i]):
				continue
			list[i] = to
			if layer==0:
				_seat_tier = list
				_rows[i] = _perch_row(i)
				_seat(i,_time-5.)
			else:
				_sky_tier = list
				_sky_rows[i] = _sky_row(i,_sky_rows[i][ROW-1])
				_sky_due = true
			break

func _in_view(p: Vector3) -> bool:
	var q := _view*p
	return absf(q.x)<1.4-q.z*_wide and absf(q.y)<1.4-q.z*_tall

## 지붕 자리에 새를 앉힌다. birth에 하늘에서 내려온다.
func _seat(i: int, birth: float) -> void:
	_roof_due = true
	if _taken.has(i):
		_away[i] = true
		return
	_away.erase(i)
	_rows[i] = _perch_row(i)
	_rows[i][ROW-1] = birth

## 지붕 새 한 마리의 자리(3 x 4), 색, 셰이더에 넘길 값 [씨앗, -, -, 내려오는 때]
func _perch_row(i: int) -> PackedFloat32Array:
	var at := _seats[i]
	var seed_value := fposmod((i+1)*.61803399,1.)
	var turn := Basis(Vector3.UP,atan2(at.x,at.z-11.75)).scaled(Vector3.ONE*height(_seat_tier[i],seed_value))
	var coat := Lod.dress(_seat_tier[i],seed_value)
	return PackedFloat32Array([turn.x.x,turn.y.x,turn.z.x,at.x,turn.x.y,turn.y.y,turn.z.y,at.y,turn.x.z,turn.y.z,turn.z.z,at.z,
		coat.r,coat.g,coat.b,coat.a,seed_value,0,0,0])

## 지붕의 새도 가까울수록 자세한 모델로 그린다. 카메라가 조금 움직일 때마다 다시 나눈다.
func _sort_roof() -> void:
	if not _roof_due and _cam.distance_squared_to(_roof_from)<.25:
		return
	_roof_due = false
	_roof_from = _cam
	var rows: Array[PackedFloat32Array] = []
	for k in _roof.size():
		rows.append(PackedFloat32Array())
	for i in count.y:
		if not _away.has(i):
			var away := _seats[i].distance_to(_cam)
			var level := 0 if away<REACH[1][0] else 1 if away<REACH[2][0] else 2 if away<SPECK_AT or march>=0. else 3
			rows[_seat_tier[i]*NEAR+level].append_array(_rows[i])
	for k in _roof.size():
		_refill(_roof[k],rows[k])

## 동물 동료가 앉을 자리를 비운다.
func vacate(at: Vector3, reach: float) -> void:
	for i in _seats.size():
		if _seats[i].distance_squared_to(at)<reach*reach:
			_taken[i] = true
			if i<count.y:
				_seat(i,_time)

# ---------------------------------------------------------------------------
# 자리 나누기: 가운데(_center)에서 해바라기 씨처럼 퍼지고, 막힌 칸은 건너뛴다
# ---------------------------------------------------------------------------
## at에서 reach 안에 있는 바닥 새들 [x, z, 몸 반지름]. 먹으러 가는 새는 설 자리로 센다. 많이 모이면 빈자리가 없으니 재지 않는다.
func around(at: Vector3, reach: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	if count.x>240:
		return out
	for i in count.x:
		var p := _goal[i] if _st[i]==B.FEED or _st[i]==B.FLY else positions[i]
		if absf(p.x-at.x)<reach and absf(p.z-at.z)<reach:
			out.append(Vector3(p.x,p.z,_radius[i]))
	return out

func girth(tier: int) -> float:
	return _belly[tier]*float(_tiers[tier].tall)

func _gap() -> float:
	return lerpf(ROOMY.x,ROOMY.y,smoothstep(8,480,count.x))

func _spiral(k: int) -> Vector3:
	var r := (RING.y if _rally>0. else RING.x)+_gap()*.5642*sqrt(k+.5)
	return Vector3(cos(k*GOLDEN)*r,0,sin(k*GOLDEN)*r)

func _plan() -> void:
	_plan_due = false
	_planned = count.x
	var gap := _gap()*.5642
	var inner := RING.y if _rally>0. else RING.x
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
## pull = 무리의 가운데를 먹이 쪽으로 얼마나 옮길지 (사람이 던지면 크고, 쥐나 살포기가 던지면 0)
func attract(point: Vector3, pieces: Array, crowd := 46, pull := .45, reach := 7.5) -> void:
	var spots: Array = pieces if not pieces.is_empty() else [point]
	var by_hand := pull>0.
	if by_hand:
		_move_center(_center.lerp(point,pull),1.)
	var eager: Array[Vector2] = []
	for i in count.x:
		if _st[i]<B.FEED or by_hand and _st[i]==B.FEED and _crumbs[i]==1:
			var d := positions[i].distance_squared_to(point)
			if d<reach*reach:
				eager.append(Vector2(d,i))
	eager.sort()
	var ranks := PackedInt32Array()
	ranks.resize(spots.size())
	for n in mini(crowd,eager.size()):
		_feed(int(eager[n].y),spots,ranks,0.)
		_crumbs[int(eager[n].y)] = int(not by_hand)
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
				_crumbs[i] = 0

func _feed(i: int, spots: Array, ranks: PackedInt32Array, fly_delay: float) -> void:
	var at := positions[i]
	var near := 0
	for k in range(1,spots.size()):
		if at.distance_squared_to(spots[k])<at.distance_squared_to(spots[near]):
			near = k
	var piece: Vector3 = spots[near]
	var body := _scale(i)
	var r := body*_beak[_tier[i]]+_gap()*.5*sqrt(ranks[near]+.3)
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
	_bt[i] = _bdur[i]+d*(1./PACE.feed+.05)
	_look_to[i] = 0.

## 휘이이익~: 가까운 새는 달려오고, 먼 새와 지붕의 새는 날아온다. 몇 초 동안 사람을 따라다닌다.
## reach보다 멀리 있는 무리는 그만큼만 다가온다. 멀리 들릴수록 지붕에서도 많이 내려온다.
func rally(seconds := 6.0, reach := IncData.WHISTLE_RADIUS) -> void:
	var from_roof := roundi(22.*clampf(reach/IncData.WHISTLE_RADIUS,1.,2.5))
	_rally = maxf(_rally,seconds)
	_rally_plan = 0.
	_rally_gap = maxf(0.,Vector2(_center.x-player.x,_center.z-player.z).length()-reach)
	var near: Array[Vector2] = []
	for i in count.y:
		if not _away.has(i) and _seats[i].distance_to(player)<reach+8.:
			near.append(Vector2(_seats[i].distance_squared_to(player),i))
	near.sort()
	if not near.is_empty() and count.x < MAX_GROUND + 48:
		Sfx.cue("wing_flap_flock", -7.)
	Sfx.play_coo()
	for n in mini(from_roof,near.size()):
		if count.x>=MAX_GROUND+48:
			break
		var i := _leave_seat(int(near[n].y))
		_fly(i,_home[i],.15+.06*n+_rng.randf()*.3,_rng.randf_range(1.3,1.9),.9)
		_mate[i] = -3
	_move_center(_called(),2.)

## 휘파람 소리에 무리가 모이는 자리
func _called() -> Vector3:
	return player+(_center-player).slide(Vector3.UP).limit_length(_rally_gap)

## 지붕의 새 한 마리를 바닥 무리로 옮긴다. 모습은 그대로다.
func _leave_seat(seat: int) -> int:
	_away[seat] = true
	_roof_due = true
	var i := _add(_seat_tier[seat],_seats[seat],atan2(_seats[seat].x,_seats[seat].z-11.75))
	_seed[i] = _rows[seat][16]
	return i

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

## 대략 세 마리에 한 마리는 높이 뜨고, 나머지는 날개를 펴고 바깥쪽에 내린다.
func loft(wave: RefCounted) -> void:
	wave.released.connect(_ground_gust,CONNECT_ONE_SHOT)
	var source := wave.get_instance_id()
	var order := 0
	for i in count.x:
		if _gust[i]!=0 or _air[i]!=0 or _st[i]==B.LEAVE or _mate[i]==BLOWN:
			continue
		var d: Vector3 = positions[i]-wave.center
		if absf(d.y)>.8:
			continue
		d.y = 0.
		var r := d.length()
		if r>=wave.reach:
			continue
		var strength := (1.-smoothstep(.25,1.,r/wave.reach))*float(wave.impulse)
		var high := lerpf(1.35,2.65,_seed[i])*strength
		if high<.12:
			continue
		var out := d.normalized() if r>.01 else Vector3.RIGHT.rotated(Vector3.UP,i*GOLDEN)
		order += 1
		if order%3==1:
			out *= strength*lerpf(.52,1.18,_seed[i])
			var to_eye := (player-positions[i]).slide(Vector3.UP)
			if out.dot(to_eye)>0.:
				out = out.limit_length(maxf(0.,to_eye.length()-1.45))
		else:
			out = out.rotated(Vector3.UP,(_seed[i]-.5)*.72)*lerpf(2.9,5.2,_seed[i])*strength
			high = -lerpf(.42,.85,_seed[i])*strength
		_gust[i] = source
		_launch[i] = Vector4(out.x,high,out.z,_time+wave.arrival(r))

func _ground_gust(source: int) -> void:
	for i in count.x:
		if _gust[i]==source:
			_gust[i] = 0
			_drift[i] = Vector3.ZERO
			_write(i)

func _loft_step(i: int) -> void:
	var arc := _launch[i]
	var t := _time-arc.w
	if t<0.:
		return
	if arc.y<0.:
		_gust[i] = 0
		if _st[i]!=B.LEAVE and not _air[i]:
			_blow_out(i,Vector3(arc.x,0.,arc.z),-arc.y)
		return
	var u := t/sqrt(.4*arc.y)
	if u>=1.:
		_gust[i] = 0
		_drift[i] = Vector3.ZERO
		if not _air[i]:
			_landed[i] = 0.
		return
	var high := 4.*u*(1.-u)
	var side := high*(1.28-.56*u)
	_drift[i] = Vector3(arc.x*side,arc.y*high,arc.z*side)

## 가던 길로 되감지 않는다. 시야와 화단을 피해 실제 비행으로 밀려난 자리에 안착한다.
func _blow_out(i: int, push: Vector3, high: float) -> void:
	var start := positions[i]
	var far := push.length()
	var direction := push.normalized()
	var eye := (player-start).slide(Vector3.UP)
	if eye.dot(push)>0. and eye.length()<far+1.6 and absf(eye.cross(direction).y)<1.7:
		direction = direction.rotated(Vector3.UP,1.03 if eye.cross(direction).y>=0. else -1.03)
	var end := start
	var steps := ceili(far/.38)
	for k in steps:
		var p := start+direction*(far*(k+1)/steps)
		if not Ground.open(p.x,p.z) or absf(Ground.height(p.x,p.z)-start.y)>.35:
			break
		if Ground.clear(p.x,p.z,.14):
			end = p
	end.y = Ground.height(end.x,end.z)
	var span := clampf(.31+.096*start.distance_to(end)+.08*_seed[i],.34,.92)
	_fly(i,end,0.,span,high)
	_mate[i] = BLOWN

## 비둘기 대군 폭주: 광장의 새가 모두 point로 달려들고, 지붕의 새도 우르르 날아 내려온다.
func stampede(point: Vector3, pieces: Array, from_roof := 60) -> void:
	_move_center(point,2.)
	var near: Array[Vector2] = []
	for i in count.y:
		if not _away.has(i):
			near.append(Vector2(_seats[i].distance_squared_to(point),i))
	near.sort()
	for n in mini(from_roof,near.size()):
		if count.x>=MAX_GROUND+48:
			break
		var i := _leave_seat(int(near[n].y))
		_fly(i,_home[i],.25+.025*n+_rng.randf()*.4,_rng.randf_range(1.2,1.9),1.4)
		_mate[i] = -3
	attract(point,pieces,260,.9,30.)
	Sfx.play_wingbeats()

## 나무나 가로등 위에 앉은 새가 놀라 광장으로 내려온다.
func shoo(at: Vector3, reach: float) -> int:
	var flown := 0
	for seat in count.y:
		if _away.has(seat) or _seats[seat].distance_squared_to(at)>=reach*reach or count.x>=MAX_GROUND+48:
			continue
		var i := _leave_seat(seat)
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

## 10억 마리: 모두 떠올라 under의 머리 위에서 큰 소용돌이를 그린다.
func launch(stay := false, under := Vector3(0,.16,-8.5)) -> void:
	for skin in _skins+_airy:
		skin.set_shader_parameter("storm",under)
	aloft = stay
	_rally = 0.
	_set_march(0.)
	Sfx.play_wingbeats()

## 소용돌이치기 시작하거나 끝낼 때. 그리지 않던 새도 함께 난다.
func _set_march(at: float) -> void:
	march = at
	_roof_due = true
	_wave()
	for i in count.x:
		if march>=0. and _level[i]==HIDDEN:
			_join(i,Lod.FAR)
		_write(i)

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
		_wave()
		if march>MARCH_LENGTH and not aloft:
			_set_march(-1.)
	if count.y!=Mix.count(_want[1]) or count.z!=Mix.count(_want[2]):
		_fill_layers()
	var camera := get_viewport().get_camera_3d()
	if camera:
		_cam = camera.global_position
		_ahead = -camera.global_basis.z
		_view = camera.get_camera_transform().affine_inverse()
		_tall = tan(deg_to_rad(camera.fov)*.5)*1.2
		_wide = _tall*get_viewport().get_visible_rect().size.aspect()
	_grow(delta)
	_recolor(delta)
	if march<.56:
		_step += delta
		if _step+1e-6>=1./60.:
			_simulate(minf(.05,_step))
			_step = 0.
	if march<0.:
		_wind()

## 모자란 색은 하늘에서 날아오고, 남는 색은 한 마리씩 자리를 비켜 준다. 높은 색부터 온다.
## 색을 바꾸는 동안에도 바닥의 새가 정해진 수보다 많이 불어나지 않는다.
func _grow(delta: float) -> void:
	var burst := 12 if _feast or count.x<40 else mini(3,Mix.count(_want[0])+14-count.x)
	for t in range(Mix.TIERS-1,-1,-1):
		for n in _want[0][t]-_held[t]-_have[t]:
			if burst<=0 or count.x>=MAX_GROUND+48:
				break
			burst -= 1
			_arrive(t,_rng.randf()*.5)
	_trim += delta
	if _trim>.3 and _rally<=0.:
		_trim = 0.
		var spare := -1
		var most := 0
		var all := 0
		for t in Mix.TIERS:
			var over := _have[t]+_held[t]-_want[0][t]
			all += maxi(0,over)
			if over>most:
				most = over
				spare = t
		for n in mini(most,1+all/16):
			_send_off(spare)
	if _rally>0.:
		_rally -= delta
		_rally_plan -= delta
		if _rally_plan<=0.:
			_rally_plan = .3
			_move_center(_called(),2.)
	if _plan_due and (count.x<80 or absi(count.x-_planned)>10):
		_plan()

## 넘치는 색의 새 한 마리를 빈 지붕 자리나 바깥으로 보낸다. 되도록 사람 발밑의 새는 두고 먼 새를 보낸다.
func _send_off(tier: int) -> void:
	var pick := -1
	var most := -INF
	for n in 24:
		var i := _rng.randi()%maxi(1,count.x)
		if _tier[i]!=tier or _st[i]>=B.FEED:
			continue
		var far := positions[i].distance_squared_to(player)
		if far>most:
			most = far
			pick = i
	if pick<0:
		return
	var out := _cam+(positions[pick]-_cam).normalized()*26.
	out.y = 11.
	var seat := -1
	if _away.size()>_taken.size():
		var empty: int = _away.keys()[_rng.randi()%_away.size()]
		if not _taken.has(empty) and _seat_tier[empty]==tier:
			seat = empty
			out = _seats[seat]
	_fly(pick,out,0.,clampf(positions[pick].distance_to(out)/9.,1.,2.4),1.2,B.LEAVE)
	_have[tier] -= 1
	_mate[pick] = -10-seat if seat>=0 else -5

func _simulate(dt: float) -> void:
	_tick += 1
	var n := count.x
	_think(dt)
	_spread = minf(_spread+dt*60.,3.)
	while _spread>.99:
		_spread -= 1.
		_spacing.solve(positions,_radius,_air,n,lerpf(1.,.78,smoothstep(200,900,n)))
		for guest in guests:
			_spacing.part(positions,_air,Vector3(guest.x,0,guest.z),guest.w)
	var crowded := smoothstep(40,360,n)
	var roam := 1.-crowded*.75
	var following := _rally>0.
	var edge := PackedFloat32Array([_reach[0]*_reach[0],_reach[1]*_reach[1],_reach[2]*_reach[2],INF,0.,0.])
	# 천천히 노는 새는 멀수록 띄엄띄엄 움직인다: 모델마다 몇 번에 한 번인지 (끝은 화면 밖의 새)
	var rest := 2 if following else 3
	var every := PackedInt32Array([1,1 if n<400 else 2,2 if n<400 else rest,rest,rest,rest])
	# 카메라가 1도 넘게 돌거나 장면이 바뀌면 차례가 아닌 새도 화면에 들어왔는지 본다.
	var swept := _ahead.dot(_ahead_was)<.99985 or _cam.distance_squared_to(_cam_was)>.04
	_ahead_was = _ahead
	_cam_was = _cam
	var gone: Array[int] = []
	var quick_player := player_speed>2.
	for i in n:
		var st := _st[i]
		var level := _level[i]
		var h := dt
		var due := true
		if _gust[i]!=0:
			_loft_step(i)
			st = _st[i]
		elif st<B.FLEE:
			var skip := every[level]
			due = (i+_tick)%skip==0
			if not due and not swept:
				continue
			h = dt*skip
		var p := positions[i]
		if march<0.:
			# 거리에 맞는 모델을 고른다. 경계에서는 조금 더 멀어져야 바꾸고, 화면 밖의 새는 그리지 않는다.
			var q := _view*(p+_drift[i])
			var want := HIDDEN
			if absf(q.x)<1.4-q.z*_wide and absf(q.y)<1.4-q.z*_tall:
				var away := q.length_squared()
				want = 0 if away<edge[0] else 1 if away<edge[1] else 2 if away<edge[2] else 3
				if want>level and away<edge[level]*1.2:
					want = level
				while want<3 and want!=level and _drawn[want]>=int(REACH[want][2]):
					want += 1
			if want!=level:
				_quit(i)
				if want!=HIDDEN:
					_join(i,want)
					if not due:
						_write(i)
				level = want
		if not due:
			continue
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
				var k := 1.-(1.-f)*(1.-f) if _mate[i]==-3 or _mate[i]==BLOWN else f*f*(3.-2.*f)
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
					_landed[i] = 0.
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
			var speed: float = PACE.feed
			var pull := 3.8
			if st!=B.FEED:
				goal = _home[i]+_off[i]*roam
				goal.x += .07*sin(_time*1.28+goal.z*.54)
				goal.z += .07*cos(_time*1.61+goal.x*.61)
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
					speed = PACE.follow
					pull = 3.2 if far>.6 else 1.1
				elif st==B.FLEE:
					speed = PACE.flee
				else:
					speed = PACE.stroll if far<5. else PACE.catch_up
					pull = 1.1
					if _tier[i]==EMPEROR:
						speed = PACE.stroll*(SWAGGER if far<5. else 1.)
			var d := Vector3(goal.x-p.x,0.,goal.z-p.z)
			v = v.lerp((d*pull).limit_length(speed),minf(1.,h*(8. if speed>3. else 4.)))
			if st==B.FEED and d.length_squared()<.2:
				peck = ToonFactory.pecking(_time+seed_value)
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
				p.y = floor_y+fly*.5*_scale(i)*roam
			else:
				p.y = move_toward(p.y,floor_y,h*2.4)
		if _drift[i].y>0.:
			fly = maxf(fly,smoothstep(0.,.16,_drift[i].y))
			peck *= 1.-fly
			_crouch[i] = 0.
			crouch_to = 0.
		var pace := Vector2(v.x,v.z).length()
		if face:
			_yaw[i] = lerp_angle(_yaw[i],atan2(p.x-_focus[i].x,p.z-_focus[i].z),minf(1.,h*11.))
		elif pace<.2 and (st==B.SQUABBLE or st==B.LOOK):
			_yaw[i] = _face_yaw(i,p)
		elif pace>.09:
			_yaw[i] = lerp_angle(_yaw[i],atan2(-v.x,-v.z),minf(1.,h*12.))
		_vel[i] = v
		positions[i] = p
		if level==HIDDEN:
			continue
		var sc := _scale(i)
		_landed[i] += h
		_cycle[i] = fposmod(_cycle[i]+minf(5.7,pace/(sc*_stride[_tier[i]]))*h*(1.-fly),1.)
		_crouch[i] = move_toward(_crouch[i],crouch_to,h*2.)
		_look[i] = move_toward(_look[i],_look_to[i],h*(9. if st==B.LOOK else 2.5))
		if fly>.02:
			_cycle[i] = fposmod(_cycle[i]+h*(4.6 if st>=B.FLY else 6.),1.)   # 날갯짓
		var walking := smoothstep(.04,.38,pace)*(1.-fly)
		var pose_now := Color(_cycle[i],walking if _crouch[i]<.02 else -_crouch[i],peck,fly)
		_pose[i] = pose_now
		var batch := _meshes[_tier[i]*NEAR+level]
		var at := _slot[i]
		batch.set_instance_transform(at,_frame(i))
		batch.set_instance_custom_data(at,pose_now)
		if absf(_look[i]-_look_sent[i])>.008:
			_look_sent[i] = _look[i]
			batch.set_instance_color(at,_tint(i))
	# 가까운 새가 너무 많으면 자세한 모델로 그리는 거리를 줄인다.
	for k in 3:
		_reach[k] = clampf(_reach[k]*(.96 if _drawn[k]>REACH[k][2]*.92 else 1.01),REACH[k][1],REACH[k][0])
	gone.reverse()
	for i in gone:
		if _mate[i]<=-10:
			_seat(-10-_mate[i],_time-5.)
		_drop(i)
	_sort_roof()
	_sort_sky()
	_fade_rim()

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
		if st==B.HOP:
			_landed[i] = 0.
		if st==B.SQUABBLE:
			var j := _mate[i]
			if _rng.randf()<.5 and j>=0 and j<count.x:
				var away := (positions[i]-positions[j]).slide(Vector3.UP).normalized()
				if away.is_zero_approx():
					away = Vector3.RIGHT
				_set_state(i,B.FLEE,.55,_clamp_off(_off[i]+away*1.1))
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
			_set_state(i,B.WANDER,_rng.randf_range(2.,5.),_clamp_off(_off[i]+Vector3(cos(ang),0,sin(ang))*_rng.randf_range(.35,1.)))
		B.PREEN:
			_set_state(i,B.PREEN,_rng.randf_range(2.,4.),_off[i])
			_look_to[i] = .85 if _rng.randf()<.5 else -.85
		B.SQUABBLE:
			var j := _nearest_free(i,1.3)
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
			var shift := Vector3(cos(ang),0,sin(ang))*_rng.randf_range(.7,1.1)
			_start_hop(i,shift,0.)
			# 근처 2~4마리가 0.1~0.2초 시차로 같이 옮겨 앉는다.
			var followers := 0
			var want := _rng.randi_range(2,4)
			for k in 16:
				var j := _rng.randi()%maxi(1,count.x)
				if j==i or _st[j]>B.LOOK or positions[j].distance_squared_to(positions[i])>3.2:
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
	return o.limit_length(ROAM)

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
		B.IDLE:      # 까딱까딱, 왼쪽 보고 오른쪽 보고, 바닥을 콕콕
			var t := fposmod(_time+ph,3.2)
			_look_to[i] = -.30 if t>.8 and t<1.4 else .30 if t>1.4 and t<2. else 0.
			var nod := maxf(0.,sin(t*PI/.17))*float(t<.51 and fposmod(t,.34)<.17)
			return Vector3(maxf(.20*nod,ToonFactory.peck_pulse(t-2.35)+ToonFactory.peck_pulse(t-2.6)),0,-1)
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
		B.SQUABBLE:      # 날개만 퍼덕인다. 몸은 한 번 떠올랐다가 끝날 때 내려앉는다
			return Vector3(0,0,.6*smoothstep(0.,.18,minf(_bdur[i]-_bt[i],_bt[i])))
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
