extends Node3D
class_name SwarmSim
## 먹이 투척: 손이나 살포기가 던진 먹이 → 착지 → 비둘기가 와서 먹는다 → 잠시 뒤 그 자리에 동전.
## 몇 마리가 모이고 얼마가 떨어지는지는 GameState.resolve_throw()가 정한다. 여기서는 보이는 것만 만든다.

const Ground = preload("res://scripts/plaza_ground.gd")
const PrepBait = preload("res://scripts/bait_prep_visual.gd")
const Bait = preload("res://scripts/bait_visual.gd")
const Lod = preload("res://scripts/flock_lod.gd")
const Mix = preload("res://scripts/flock_mix.gd")
const Specks = preload("res://scripts/speck_field.gd")

# Offsets in the thrower's view: x to the right, z back toward the eye. Vary depth
# so the crumbs do not land in a row. The flock uses the same points as the crumbs.
const SLICE_FAN := [
	Vector3(-6.35,0,2.90), Vector3(-4.62,0,1.25), Vector3(-3.35,0,2.28),
	Vector3(-1.74,0,-.31), Vector3.ZERO, Vector3(1.44,0,1.36),
	Vector3(3.08,0,.34), Vector3(4.78,0,1.84), Vector3(6.28,0,2.71)
]
const FAN := .40                  # 걷는 눈높이에서 본 부채꼴 너비
const REACH := Vector2(2.7,6.2)   # 발밑을 볼 때와 앞을 볼 때 먹이가 떨어지는 거리
const MAX_VISITORS := 14
const COIN_AFTER := 1.05          # 착지하고 동전이 튀기까지 (청둥오리가 오면 바로 튄다)

# Lane 4 always settles the throw. The birds gather at the first lanes of this list, one more for
# each extra piece (내 스펙).
const REWARD_LANES := [PrepBait.SLICE_MIDDLE,2,6,7,1,5]
# 조각이 늘 때마다 부스러기 하나가 더 날아간다. 이 차례의 부스러기에 짝이 붙어 조금 더 멀리 떨어진다.
const TWIN_LANES := [4,2,6,3,5,1,7,0,8]

var flock := preload("res://scripts/plaza_flock.gd").new()
var coins := preload("res://scripts/coin_field.gd").new()
var specks := Specks.new()        # 던진 먹이와 부스러기는 모두 여기서 한꺼번에 그린다
var _fx: Node3D
var _flying: Array[Dictionary] = []
var _crumbs: Array[Dictionary] = []
var _visitors: Array[Dictionary] = []
var _points: Array[Vector3] = []
var _turn := Basis.IDENTITY
var _crumb_size := {}             # 부스러기 모양 → 그 그물을 제 크기로 만드는 배율
static var _warm := 0             # 미리 만들어 둔 먹이의 수
var _debut := -1                  # 방금 처음 나온 색. 이번에 먹으러 오는 첫 새가 입고 온다

func _ready() -> void:
	_fx = Node3D.new()
	_fx.name = "BaitAndVisitorFX"
	add_child(_fx)
	specks.name = "Specks"
	add_child(specks)
	flock.name = "PlazaFlock"
	add_child(flock)
	coins.name = "Coins"
	add_child(coins)
	GameState.throw_resolved.connect(_on_throw_resolved)
	GameState.tier_unlocked.connect(func(index: int) -> void: _debut = index)

## 보고 있는 바닥. 화단이나 벽이면 던진 방향으로 가장 가까운 빈자리를 쓴다.
## 손 도구는 저마다 닿는 거리(range_m)가 다르다.
func landing(near := 1.0, range_m := REACH, aim := Vector3.ZERO) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera==null:
		return Ground.nearest(Vector3(0,0,1))
	var look := aim if not aim.is_zero_approx() else -camera.global_basis.z
	var flat := Vector3(look.x,0,look.z).normalized()
	_turn = Basis(Vector3.UP,atan2(-flat.x,-flat.z))
	var eye := camera.global_position
	var height := eye.y-Ground.height(eye.x,eye.z)
	var reach := clampf(height*Vector2(look.x,look.z).length()/maxf(.02,-look.y),range_m.x,range_m.y)*near
	var d := reach
	while d>1.2:
		var p := eye+flat*d
		if Ground.clear(p.x,p.z,.32):
			return Vector3(p.x,Ground.height(p.x,p.z),p.z)
		d -= .25
	return Ground.nearest(eye+flat*reach)

func _spot(center: Vector3, offset: Vector3) -> Vector3:
	var p := Ground.nearest(center+_turn*offset,.12)
	p.y += .045
	return p

## ============================================================================
## 던지기
## ============================================================================
func slice_targets(ctx: Dictionary) -> Array[Vector3]:
	var center := landing()+Vector3(randf_range(-.3,.3),0,randf_range(-.3,.3))
	var targets: Array[Vector3] = []
	for slot in mini(int(ctx.pieces),REWARD_LANES.size()):
		targets.append(_spot(center,SLICE_FAN[REWARD_LANES[slot]]*FAN))
	return targets

func launch_slice_crumb(ctx: Dictionary, index: int, origin: Vector3, targets: Array[Vector3], age: float) -> void:
	var slot := REWARD_LANES.find(index)
	if slot>=targets.size():
		slot = -1
	var id: String = ctx.bait_def.id
	var kind: int = PrepBait.DROP_ORDER[index]%3
	var look := "%s부스러기%d"%[id,kind]
	var dress := func(node: MeshInstance3D) -> void: _crumb_size[look] = PrepBait.apply_crumb(node,id,kind)
	var bit := specks.add(look,dress,origin)
	var size: float = _crumb_size[look]
	bit.size = size
	var k := int(ctx.bait_def.size)-1
	var twin := TWIN_LANES.find(index)
	if twin>=0 and twin<int(ctx.pieces)-1:
		var extra := specks.add(look,dress,origin)
		extra.size = size
		_flying.append({
			"bit":extra,"start":origin,"t":age,"ctx":ctx,"landed":false,"crumb_scale":size,
			"dur":.49+.03*k,"arc":.78+.09*k,"index":-1,"points":targets,"trail":0.0,"cosmetic":true,"crumb":true,
			"end":_spot(targets[0],(SLICE_FAN[index]+Vector3(randf_range(-.6,.6),0,randf_range(-2.4,-1.5)))*FAN),
		})
	var flight := {
		"bit":bit,"start":origin,"t":age,"ctx":ctx,"landed":false,"crumb_scale":size,
		"dur":.42+.03*k,"arc":.62+.09*k,"index":slot,"points":targets,"trail":0.0,
	}
	if slot>=0:
		flight.end = targets[slot]
	else:
		var lane := float(index-PrepBait.SLICE_MIDDLE)/PrepBait.SLICE_MIDDLE
		var fan: Vector3 = SLICE_FAN[index] if index<SLICE_FAN.size() else Vector3(3.9,0,1.25)
		flight.cosmetic = true
		flight.crumb = true
		flight.end = _spot(targets[0],fan*FAN)
		flight.dur += .007-.042*absf(lane)+.012*sin(index*2.4)
		flight.arc *= .81+.23*sin(index*2.4)
	_flying.append(flight)

## 과자와 사료: 한 줌이 흩어진다. 첫 조각이 정산하고 나머지 부스러기는 보이기만 한다.
func launch_bait_throw(ctx: Dictionary, start: Vector3) -> void:
	var food: Dictionary = ctx.bait_def
	var k := int(food.size)-1
	var feed: bool = food.family=="feed"
	var center := landing(.72 if feed else 1.0)
	var spread: float = Bait.SPREAD[k]*(.62 if feed else 1.0)
	var points: Array[Vector3] = []
	var count: int = ctx.pieces
	# 조각이 많아질수록 옆으로 넓게, 앞뒤로 엇갈려 떨어진다.
	var wide := spread*(1.+.07*(count-1))
	for i in count:
		var fan := (float(i)/(count-1)-.5)*2 if count>1 else 0.0
		points.append(_spot(center,Vector3(fan*wide,0,absf(fan)*.35+randf_range(-.1,.1)-(.34 if count>4 and i%2 else 0.))))
	for i in count:
		_piece(ctx,start,points,i,i*.05,{})
	for j in 5+2*k:
		var end := _spot(center,Vector3(randf_range(-1,1)*(spread+.35),0,randf_range(-.55,.75)))
		_piece(ctx,start,points,-1,randf_range(0,.07),{"end":end,"cosmetic":true,"crumb":true,
			"dur":float(Bait.FLIGHT[k])*randf_range(.85,1.12),"arc":float(Bait.ARC[k])*randf_range(.4,.75)})

## 보이기만 하는 먹이: 빵통에 던져 넣거나 물어다 준 것이 포물선을 그리고 닿는 순간 사라진다.
func toss(id: String, from: Vector3, to: Vector3, delay := 0., seconds := .42, arc := .5, big := .16) -> void:
	_piece({"bait_def":IncData.get_bait(id),"helper":"gift"},from,[to],-1,delay,{"cosmetic":true,"small":true,"dur":seconds,"arc":arc,"big":big,"gone":true})

## 살포기와 손 도구가 뿌리는 먹이: 조각마다 from 떠나는 곳 · to 떨어지는 곳 · delay 떠나는 때 · dur 나는 시간 · arc 솟는 높이가 다르다.
## big이 있으면 가장 긴 쪽이 그만한(m) 통째 먹이로 난다. 첫 조각이 바닥에 닿으면 정산하고, cosmetic은 보이기만 한다.
## along은 날아가는 동안 자리를 알려 주고 boom은 바닥에 닿는 순간 부른다. points를 주면 새와 동전은 그 자리들을 쓴다.
## lump는 거대 압축빵이다. 이것이 나는 동안에는 함께 던진 작은 조각이 먼저 닿아도 정산하지 않는다 (ctx.lump).
func spray(ctx: Dictionary, shots: Array[Dictionary], points: Array[Vector3] = []) -> void:
	if points.is_empty():
		for shot in shots:
			if not shot.has("cosmetic"):
				points.append(shot.to)
	var n := 0
	for shot in shots:
		if shot.has("cosmetic"):
			shot.end = shot.to
			_piece(ctx,shot.from,points,-1,shot.delay,shot)
		else:
			shot.end = shot.to
			_piece(ctx,shot.from,points,n,shot.delay,shot)
			n += 1

## 던진 조각이 아니라 다른 것이 바닥에 닿아 정산할 때 (궤도 바게트). 새와 동전은 points를 쓴다.
func settle(ctx: Dictionary, points: Array[Vector3]) -> void:
	_points = points
	GameState.resolve_throw(ctx)
	_points = []

## 먹이의 모습을 입힌다. piece면 베어 낸 한 조각, 아니면 통째.
static func dress_piece(node: MeshInstance3D, id: String, piece := true) -> void:
	if id=="snack_shrimp" or PrepBait.BREADS.has(id):
		PrepBait.apply(node,id,piece)
	else:
		Bait.apply(node,id,piece)

## 도구로 쏘는 먹이의 모습: 빵과 치즈는 통째로, 봉지나 깡통에 든 것은 꺼낸 조각으로.
static func dress_thrown(node: MeshInstance3D, id: String) -> void:
	dress_piece(node,id,IncData.get_bait(id).family!="bread" and id!="feed_cheese")

## 먹이 모습을 하나씩 미리 만든다. 처음 던지는 순간에 만들면 화면이 20ms쯤 멈칫한다. 남은 것이 없으면 false.
static func warm() -> bool:
	if _warm>=IncData.BAITS.size():
		return false
	var bit := MeshInstance3D.new()
	dress_piece(bit,IncData.BAITS[_warm].id)
	bit.free()
	_warm += 1
	return true

## 도구로 쏘는 먹이의 배율. size는 둥근 빵의 지름(m)이고, 길쭉한 빵은 실처럼 가늘어지지 않게 그만큼 더 길다.
static func thrown_scale(box: AABB, size: float) -> float:
	var side := [box.size.x,box.size.y,box.size.z]
	side.sort()
	return size*clampf(sqrt(side[2]/maxf(.001,side[1])),1.,2.4)/maxf(.01,side[2])

func _piece(ctx: Dictionary, start: Vector3, points: Array[Vector3], index: int, delay: float, extra: Dictionary) -> void:
	var food: Dictionary = ctx.bait_def
	var k := int(food.size)-1
	var big: float = extra.get("big",0.)
	var look: String = food.id if big<=0. else food.id+"통째"
	var dress := dress_piece.bind(food.id) if big<=0. else dress_thrown.bind(food.id)
	if extra.has("crumb_scale"):
		var kind: int = extra.kind
		look = "%s부스러기%d"%[food.id,kind]
		dress = func(node: MeshInstance3D) -> void: _crumb_size[look] = PrepBait.apply_crumb(node,food.id,kind)
	var bit := specks.add(look,dress,start)
	bit.visible = false
	var fb := {
		"bit":bit,"start":start,"end":points[clampi(index,0,points.size()-1)],"t":-delay,"dur":Bait.FLIGHT[k],
		"arc":Bait.ARC[k]*(.3 if food.family=="feed" else .62),"index":index,"ctx":ctx,"points":points,
		"landed":false,"trail":0.0,
	}
	fb.merge(extra,true)
	if big>0.:
		var box := specks.box(look)
		fb.whole = thrown_scale(box,big)
		fb.lift = -box.position.y*fb.whole-.035        # 바닥에 놓였을 때 밑면이 바닥에 닿는 높이
		fb.yaw = randf()*TAU
	_flying.append(fb)

func _advance_bait(fb: Dictionary, delta: float) -> bool:
	fb.t += delta
	var age: float = fb.t
	if age<float(fb.get("lies",0.)):      # 아직 손을 떠나지 않았거나, 바닥에 가만히 놓여 있다
		return false
	var bit: Specks.Speck = fb.bit
	var ctx: Dictionary = fb.ctx
	var food: Dictionary = ctx.bait_def
	var k := int(food.size)-1
	var feed: bool = food.family=="feed"
	var quiet: bool = fb.get("crumb",false) or fb.get("small",false)
	bit.visible = true
	var u := minf(1,age/fb.dur)
	var dst: Vector3 = fb.end
	var start: Vector3 = fb.start
	var scale_end := 1.35 if feed else (1.45 if fb.get("crumb",false) else 1.9)
	if fb.has("crumb_scale"):
		scale_end = 3.3 if fb.get("crumb",false) else 3.9
	bit.size = float(fb.get("crumb_scale",1.0))*lerpf(1.0,scale_end,smoothstep(0,.7,u))
	bit.rotation = Vector3(u*TAU*(.75 if feed else 1.65),u*TAU,fb.index+u*3)
	if fb.has("whole"):                   # 통째 먹이는 빙글빙글 돌다가 바닥에 반듯이 놓인다
		bit.size = fb.whole*lerpf(.55,1.,smoothstep(0,.25,u))
		bit.rotation = Vector3((1.-u)*TAU*1.5,fb.yaw+u*TAU,(1.-u)*2.2)
		dst.y += fb.lift
	if u<1:
		bit.position = start.lerp(dst,u)+Vector3.UP*(4*u*(1-u)*fb.arc)
		if age>=fb.trail and (fb.has("along") or food.family=="bread" and not quiet):
			fb.trail = age+.035
			if fb.has("along"):
				(fb.along as Callable).call(bit.position)
			else:
				_burst(bit.position,Color("#ffe5a1"),1,true)
		return false
	if fb.has("gone"):
		_burst(dst,food.color,3)
		if fb.has("boom"):
			(fb.boom as Callable).call(dst)
		specks.drop(bit)
		return true
	if not fb.landed:
		fb.landed = true
		if fb.has("boom"):
			(fb.boom as Callable).call(dst)
		if quiet:
			_burst(dst,food.color,4 if fb.has("whole") else 1)
		else:
			_burst(dst,food.color,Bait.CRUMBS[k] if fb.index==0 else 3)
		if fb.index==0 and ctx.has("lump")==fb.has("lump"):
			if not fb.get("small",false):
				Sfx.play_bait_land(food.family,k)
			_points = fb.points
			GameState.resolve_throw(ctx)
			_points = []
	var ground: float = age-fb.dur
	var bounces := 2 if food.family=="snack" or k==1 else 1
	var beat := ground/.112
	bit.position = dst
	if beat<bounces:
		bit.position.y += absf(sin(beat*PI))*(.06 if feed else .12)/(1+floorf(beat))
	# 새가 와서 쪼아 먹을 때까지 바닥에 남는다.
	var left := 1.5 if fb.get("cosmetic",false) else 1.9
	if beat>=bounces:
		fb.lies = fb.dur+left-.35
	bit.size *= 1-smoothstep(left-.35,left,ground)
	if ground>=left:
		specks.drop(bit)
		return true
	return false

## ============================================================================
## 정산이 끝났다: 새를 부르고 동전을 예약한다
## ============================================================================
func _on_throw_resolved(ctx: Dictionary, result: Dictionary) -> void:
	if not is_inside_tree():
		return
	var by_hand: bool = ctx.helper==""
	var points := _points
	if points.is_empty():
		points = [landing()+Vector3.UP*.045]
	if ctx.has("ultimate"):
		_erupt(ctx,result,points)
		return
	var more: int = maxi(0,int(ctx.used)-int(ctx.tool.breads)) if by_hand else 0      # 모아 던지면 그만큼 더 몰려든다
	flock.attract(points[0],points,ctx.get("crowd",46+mini(60,4*more) if by_hand else 12),.42 if by_hand else 0.)
	var near := _around(points)
	_invite(result.birds,points,5+mini(4,more/3) if by_hand else 1,near)
	if by_hand and not result.coins.is_empty():
		Sfx.play_coo()
	var after := 0. if GameState.helps("instant_coin_drop") else COIN_AFTER
	if by_hand:
		near.append_array(coins.around(points[0],_reach(points)))
	for i in result.coins.size():
		var from := points[i%points.size()]
		coins.drop(result.coins[i],from,after+.13*i,_open_side(from,near) if by_hand else Vector3.INF)

## 궤도 바게트가 떨어졌다: 구덩이에서 동전이 분수처럼 솟고, 광장과 지붕의 새가 모두 달려든다.
func _erupt(ctx: Dictionary, result: Dictionary, points: Array[Vector3]) -> void:
	var at: Vector3 = ctx.get("at",points[0])
	flock.stampede(at,points)
	_invite(result.birds,points,10,_around(points))
	Sfx.cue("pigeon_swarm_roar",-9.)
	var way: Vector3 = coins.player-at
	var home := atan2(way.z,way.x)
	for i in result.coins.size():
		var a: float = home+(i%7-3)*.42+randf_range(-.12,.12) if i%3 else randf()*TAU       # 셋 가운데 둘은 사람 쪽으로 떨어진다
		var end := Ground.nearest(at+Vector3(cos(a),0,sin(a))*randf_range(2.8,maxf(4.2,way.length()*.85)),.22)
		coins.drop(result.coins[i],at+Vector3(cos(a),0,sin(a))*.8,.06+.05*i,end,randf_range(3.4,5.6),randf_range(.95,1.3))

## 즉발 기습 휘파람: 지붕과 바닥의 새가 사람 앞으로 한꺼번에 몰려와 내려앉고, 동전이 톡톡 튀어 오른다.
func swoop(birds: int, won: Array[int]) -> Vector3:
	var at := landing(.85)
	var points: Array[Vector3] = []
	for i in 14:
		points.append(_spot(at,Vector3(cos(i*2.4),0,sin(i*2.4))*(.30+.17*i)))
	flock.stampede(at,points,45)
	var near := _around(points)
	_invite(birds,points,9,near)
	Sfx.cue("pigeon_swarm_roar",-13.)
	near.append_array(coins.around(points[0],_reach(points)))
	for i in won.size():
		var from := points[(i*2)%points.size()]
		coins.drop(won[i],from,.55+.06*i,_open_side(from,near),1.7,.7)
	return at

## 먹이가 떨어진 자리 둘레에서 새와 동전이 설 곳을 찾는 거리
func _reach(points: Array[Vector3]) -> float:
	var far := 0.
	for p in points:
		far = maxf(far,p.distance_to(points[0]))
	return far+3.

## 그 둘레에 있는 새들 [x, z, 몸 반지름]. 자리를 고를 때마다 광장의 새를 모두 훑지 않도록 한 번만 추려 둔다.
func _around(points: Array[Vector3]) -> PackedVector3Array:
	var out: PackedVector3Array = flock.around(points[0],_reach(points))
	for v in _visitors:
		out.append(Vector3(v.stand.x,v.stand.z,flock.girth(v.tier)))
	return out

## 그 자리에서 가장 가까운 것의 몸까지 남는 거리. enough보다 좁은 것이 드러나면 더 보지 않는다.
static func room_at(p: Vector3, near: PackedVector3Array, enough := -INF) -> float:
	var least := INF
	for o in near:
		least = minf(least,Vector2(o.x-p.x,o.y-p.z).length()-o.z)
		if least<=enough:
			break
	return least

## 동전이 떨어질 곳: 모여 선 새에 가리지 않게, 먹이에서 사람 쪽으로 조금 나온 가장 빈 자리. 고른 자리는 near에 보탠다.
func _open_side(from: Vector3, near: PackedVector3Array) -> Vector3:
	var out := coins.player-from
	out.y = 0.
	out = out.normalized() if out.length()>.5 else _turn*Vector3.BACK
	var best := from
	var most := -INF
	for k in 12:                      # 자리가 없으면 조금씩 더 사람 쪽으로 나온다
		var p := Ground.nearest(from+out.rotated(Vector3.UP,randf_range(-1.,1.))*randf_range(.7,1.25+.05*k),.22)
		var free := room_at(p,near,most)
		if free>most:
			most = free
			best = p
		if free>.35:
			break
	near.append(Vector3(best.x,best.z,coins.WIDE))
	return best

## 먹으러 온 새의 자리. 바닥의 새들이 비켜 준다.
func room() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for v in _visitors:
		if v.t>0.:
			out.append(Vector4(v.stand.x,v.stand.y,v.stand.z,flock.girth(v.tier)+.12))
	for fb in _flying:
		if fb.landed and fb.has("lump"):
			out.append(Vector4(fb.end.x,fb.end.y,fb.end.z,float(fb.big)*.40))
	return out

## 새로 온 비둘기를 대표하는 몇 마리는 관절 모델로 와서 먹고, 그 색의 자리가 있으면 그대로 무리에 낀다.
func _invite(birds: int, points: Array[Vector3], most: int, near: PackedVector3Array) -> void:
	var top := IncData.top_tier(GameState.pigeons)
	var list := Mix.arrivals(birds,top,mini(most,MAX_VISITORS-_visitors.size()))
	if _debut>=0 and not list.is_empty():
		list[0] = _debut
		_debut = -1
	for n in list.size():
		_visit(list[n],points[n%points.size()],n,near)

func _visit(tier: int, piece: Vector3, n: int, near: PackedVector3Array) -> void:
	var seed_value := randf()
	var tall := flock.height(tier,seed_value)
	var body := tall/ToonFactory.BIRD_TALL
	var stand := Vector3.INF
	var outward := Vector3.ZERO
	var reach := ToonFactory.strike(tier)*tall
	# 얼굴이 보이게 먹이 너머부터, 다른 새와 겹치지 않는 자리를 찾는다. 자리가 없으면 조금씩 물러난다.
	var side := 1. if n%2 else -1.
	var room_best := -INF
	for attempt in 24:
		var a := (n*.9+.45)*side+randf_range(-.25,.25)+attempt*.62*side
		var dir := _turn*Vector3(sin(a),0,-cos(a))
		var p := piece+dir*(reach+.04*attempt)
		if not Ground.open(p.x,p.z):
			continue
		var free := room_at(p,near,room_best)
		if free>room_best:
			room_best = free
			outward = dir
			stand = Vector3(p.x,Ground.height(p.x,p.z),p.z)
		if free>flock.girth(tier):
			break
	if stand==Vector3.INF:
		return
	near.append(Vector3(stand.x,stand.z,flock.girth(tier)))
	piece = Vector3(stand.x-outward.x*reach,piece.y,stand.z-outward.z*reach)      # 부리 앞의 부스러기
	var run := randf()<.42
	var start := Vector3.ZERO
	if run:
		run = false
		for attempt in 5:
			var dir := outward.rotated(Vector3.UP,randf_range(-1.3,1.3))
			start = stand+dir*randf_range(4.8,6.6)
			if Ground.straight(stand,start,.1):
				start.y = Ground.height(start.x,start.z)
				run = true
				break
	if not run:
		start = stand+_turn*Vector3(-side*randf_range(9.,13.),0,randf_range(-9.,3.))
		start.y = stand.y+randf_range(6.5,9.)
	var node := ToonFactory.pigeon(tier)
	ToonFactory.set_tier(node,tier,.92+.08*seed_value,seed_value)
	Lod.attach_contact(node,stand.y+.012)
	node.scale = Vector3.ONE*body
	node.set_meta("stride_scale",body*1.9)      # 달릴 때는 보폭이 길다
	node.position = start
	node.visible = false
	_fx.add_child(node)
	var morsel := MeshInstance3D.new()
	var chunk := BoxMesh.new()
	chunk.size = Vector3(.052,.030,.052)
	morsel.mesh = chunk
	morsel.material_override = ToonFactory.make_toon_mat(Color("#ffc35a"),.006)
	morsel.top_level = true
	morsel.position = piece
	morsel.visible = false
	node.add_child(morsel)
	_visitors.append({"node":node,"tier":tier,"start":start,"stand":stand,"t":-n*.13,"run":run,
		"dur":clampf(start.distance_to(stand)/4.4,1.1,1.5) if run else 1.10,"yaw":atan2(outward.x,outward.z),
		"morsel":morsel,"seed":seed_value,"popped":false,"stay":flock.reserve(tier)})

func _advance_visitor(v: Dictionary, delta: float) -> bool:
	v.t += delta
	var t: float = v.t
	var node: Node3D = v.node
	node.visible = t>=0.
	if t<0.:
		return false
	var morsel: MeshInstance3D = v.morsel
	if t<v.dur:
		ToonFactory.approach_bird(node,v.start,v.stand,v.yaw,t/v.dur,v.run)
		morsel.visible = t>v.dur*.4
		return false
	t -= v.dur
	if t<.93:
		if t>=.25+ToonFactory.STRIKE and not v.popped:
			v.popped = true
			_burst(morsel.position,Color("#ffd98a"),5)
			Sfx.play_coo()
		node.position = v.stand
		node.rotation.y = v.yaw
		morsel.visible = t<.25+ToonFactory.STRIKE
		morsel.scale = Vector3.ONE*(.55 if t>=ToonFactory.STRIKE else 1.)
		ToonFactory.feed_bird(node,t)
		return false
	if v.stay:
		flock.adopt(v.tier,v.stand,v.yaw,v.seed)
		node.queue_free()
		return true
	# 광장이 꽉 찼으면 먹고 날아간다.
	t -= .93
	var away := smoothstep(.03,.87,t)
	var out: Vector3 = v.start-v.stand
	node.rotation.y = lerp_angle(v.yaw,atan2(-out.x,-out.z),smoothstep(0.,.25,t))
	node.position = (v.stand as Vector3).lerp(v.start,away)
	node.position.y = v.stand.y+7.*away
	ToonFactory.depart_bird(node,t)
	if t>=.87:
		node.queue_free()
		return true
	return false

func _burst(pos: Vector3, col: Color, count: int, trail := false) -> void:
	for _i in count:
		sprinkle(pos,Vector3.ZERO if trail else Vector3(randf_range(-2.1,2.1),randf_range(1.8,3.7),randf_range(-2.1,2.1)),
			col,.22 if trail else .5,.87 if trail else 1.)

## 빵가루 한 톨을 vel로 튀긴다.
func sprinkle(pos: Vector3, vel: Vector3, col: Color, life := .5, size := 1.) -> void:
	var dot := specks.add("알갱이"+col.to_html(false),func(node: MeshInstance3D) -> void:
		var mesh := SphereMesh.new()
		mesh.radius = .022
		mesh.height = .044
		mesh.radial_segments = 6
		mesh.rings = 3
		node.mesh = mesh
		node.material_override = ToonFactory.make_toon_mat(col,.004),pos)
	dot.size = size
	_crumbs.append({"bit":dot,"size":size,"life":life,"vel":vel})

## 엔딩: 먹던 새와 부스러기만 치운다. 던진 먹이는 셈이 끝날 때까지, 동전은 그대로 둔다.
func tidy() -> void:
	for guest in _visitors:
		guest.node.queue_free()
	_visitors.clear()
	for crumb in _crumbs:
		specks.drop(crumb.bit)
	_crumbs.clear()

func clear() -> void:
	tidy()
	for food in _flying:
		specks.drop(food.bit)
	_flying.clear()
	specks.flush()
	coins.clear()

func _process(delta: float) -> void:
	if GameState.paused:
		return
	for i in range(_flying.size()-1,-1,-1):
		if _advance_bait(_flying[i],delta):
			_flying.remove_at(i)
	for i in range(_crumbs.size()-1,-1,-1):
		var c: Dictionary = _crumbs[i]
		c.life -= delta
		if c.life<=0.:
			specks.drop(c.bit)
			_crumbs.remove_at(i)
			continue
		c.vel.y -= 11.*delta
		c.bit.position += c.vel*delta
		c.bit.size = c.size*clampf(c.life*2.5,.05,1.)
	specks.flush()
	for i in range(_visitors.size()-1,-1,-1):
		if _advance_visitor(_visitors[i],delta):
			_visitors.remove_at(i)
