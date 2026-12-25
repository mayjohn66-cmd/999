extends Node3D
class_name SwarmSim
## 먹이 투척 (v5.5): 손이나 쥐가 던진 먹이 → 착지 → 새가 와서 먹는다 → 잠시 뒤 그 자리에 동전.
## 몇 마리가 모이고 얼마가 떨어지는지는 GameState.resolve_throw()가 정한다. 여기서는 보이는 것만 만든다.

# Reference lengths in cm, divided by each idle rig's beak-to-tail span.
# Uniform scaling keeps the walk, peck reach and flight silhouette together.
const PIGEON_SCALE := preload("res://scripts/plaza_layout.gd").PIGEON_SCALE
const Ground = preload("res://scripts/plaza_ground.gd")
const PrepBait = preload("res://scripts/bait_prep_visual.gd")
const Bait = preload("res://scripts/bait_visual.gd")
const Lod = preload("res://scripts/flock_lod.gd")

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
const COIN_AFTER := 1.05          # 착지하고 동전이 튀기까지

# Lane 4 always settles the throw. Other lanes carry the extra pieces of the 한 움큼 upgrade.
const REWARD_LANES := [PrepBait.SLICE_MIDDLE,2,6,7]

var flock := preload("res://scripts/plaza_flock.gd").new()
var coins := preload("res://scripts/coin_field.gd").new()
var _fx: Node3D
var _flying: Array[Dictionary] = []
var _crumbs: Array[Dictionary] = []
var _visitors: Array[Dictionary] = []
var _points: Array[Vector3] = []
var _turn := Basis.IDENTITY

func _ready() -> void:
	_fx = Node3D.new()
	_fx.name = "BaitAndVisitorFX"
	add_child(_fx)
	flock.name = "PlazaFlock"
	add_child(flock)
	coins.name = "Coins"
	add_child(coins)
	GameState.throw_resolved.connect(_on_throw_resolved)

## 보고 있는 바닥. 화단이나 벽이면 던진 방향으로 가장 가까운 빈자리를 쓴다.
func landing(near := 1.0) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera==null:
		return Ground.nearest(Vector3(0,0,1))
	var look := -camera.global_basis.z
	var flat := Vector3(look.x,0,look.z).normalized()
	_turn = Basis(Vector3.UP,atan2(-flat.x,-flat.z))
	var eye := camera.global_position
	var height := eye.y-Ground.height(eye.x,eye.z)
	var reach := clampf(height*Vector2(look.x,look.z).length()/maxf(.02,-look.y),REACH.x,REACH.y)*near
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
	for slot in int(ctx.pieces):
		targets.append(_spot(center,SLICE_FAN[REWARD_LANES[slot]]*FAN))
	return targets

func launch_slice_crumb(ctx: Dictionary, index: int, origin: Vector3, targets: Array[Vector3], age: float) -> void:
	var slot := REWARD_LANES.find(index)
	if slot>=targets.size():
		slot = -1
	var bit := MeshInstance3D.new()
	var size := PrepBait.apply_crumb(bit,ctx.bait_def.id,PrepBait.DROP_ORDER[index])
	_fx.add_child(bit)
	bit.position = origin
	var k := int(ctx.bait_def.size)-1
	var flight := {
		"node":bit,"start":origin,"t":age,"ctx":ctx,"landed":false,"crumb_scale":size,
		"dur":.42+.03*k,"arc":.62+.09*k,"index":slot,"points":targets,"trail":0.0,"gold":false,
	}
	if slot>=0:
		flight.end = targets[slot]
		flight.gold = slot==0 and bool(ctx.tank)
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
	for i in count:
		var fan := (float(i)/(count-1)-.5)*2 if count>1 else 0.0
		points.append(_spot(center,Vector3(fan*spread,0,absf(fan)*.35+randf_range(-.1,.1))))
	for i in count:
		_piece(ctx,start,points,i,i*.05,{"gold":i==0 and bool(ctx.tank)})
	for j in 5+2*k:
		var end := _spot(center,Vector3(randf_range(-1,1)*(spread+.35),0,randf_range(-.55,.75)))
		_piece(ctx,start,points,-1,randf_range(0,.07),{"end":end,"cosmetic":true,"crumb":true,
			"dur":float(Bait.FLIGHT[k])*randf_range(.85,1.12),"arc":float(Bait.ARC[k])*randf_range(.4,.75)})

## 쥐 도우미가 던진 한 조각
func launch_helper(ctx: Dictionary, start: Vector3, at: Vector3) -> void:
	var points: Array[Vector3] = [Ground.nearest(at,.2)+Vector3.UP*.045]
	_piece(ctx,start,points,0,0.0,{"dur":.5,"arc":.7,"small":true})

func _piece(ctx: Dictionary, start: Vector3, points: Array[Vector3], index: int, delay: float, extra: Dictionary) -> void:
	var food: Dictionary = ctx.bait_def
	var k := int(food.size)-1
	var node := MeshInstance3D.new()
	if food.id=="snack_shrimp" or PrepBait.BREADS.has(food.id):
		PrepBait.apply(node,food.id,true)
	else:
		Bait.apply(node,food.id,true)
	node.position = start
	node.visible = false
	_fx.add_child(node)
	var fb := {
		"node":node,"start":start,"end":points[maxi(0,index)],"t":-delay,"dur":Bait.FLIGHT[k],
		"arc":Bait.ARC[k]*(.3 if food.family=="feed" else .62),"index":index,"ctx":ctx,"points":points,
		"landed":false,"trail":0.0,"gold":false,
	}
	fb.merge(extra,true)
	_flying.append(fb)

func _advance_bait(fb: Dictionary, delta: float) -> bool:
	var node: MeshInstance3D = fb.node
	var ctx: Dictionary = fb.ctx
	var food: Dictionary = ctx.bait_def
	var k := int(food.size)-1
	var feed: bool = food.family=="feed"
	var quiet: bool = fb.get("crumb",false) or fb.get("small",false)
	fb.t += delta
	var age: float = fb.t
	if age<0:
		return false
	node.visible = true
	var u := minf(1,age/fb.dur)
	var dst: Vector3 = fb.end
	var start: Vector3 = fb.start
	var scale_end := 1.35 if feed else (1.45 if fb.get("crumb",false) else 1.9)
	if fb.has("crumb_scale"):
		scale_end = 3.3 if fb.get("crumb",false) else 3.9
	node.scale = Vector3.ONE*float(fb.get("crumb_scale",1.0))*lerpf(1.0,scale_end,smoothstep(0,.7,u))
	node.rotation = Vector3(u*TAU*(.75 if feed else 1.65),u*TAU,fb.index+u*3)
	if u<1:
		node.position = start.lerp(dst,u)+Vector3.UP*(4*u*(1-u)*fb.arc)
		if (fb.gold or food.family=="bread") and age>=fb.trail and not quiet:
			fb.trail = age+.035
			_burst(node.position,Color("#ffba17") if fb.gold else Color("#ffe5a1"),2 if fb.gold else 1,true)
		return false
	if not fb.landed:
		fb.landed = true
		if quiet:
			_burst(dst,food.color,1)
		else:
			_burst(dst,Color("#ffd144") if fb.gold else food.color,Bait.CRUMBS[k] if fb.index==0 else 3)
		if fb.index==0:
			if not fb.get("small",false):
				Sfx.play_bait_land(food.family,k)
			_points = fb.points
			GameState.resolve_throw(ctx)
			_points = []
	var ground: float = age-fb.dur
	var bounces := 2 if food.family=="snack" or k==1 else 1
	var beat := ground/.112
	node.position = dst
	if beat<bounces:
		node.position.y += absf(sin(beat*PI))*(.06 if feed else .12)/(1+floorf(beat))
	# 새가 와서 쪼아 먹을 때까지 바닥에 남는다.
	var left := 1.5 if fb.get("cosmetic",false) else 1.9
	node.scale *= 1-smoothstep(left-.35,left,ground)
	if ground>=left:
		node.queue_free()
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
	flock.attract(points[0],points,46 if by_hand else 12,.42 if by_hand else 0.)
	_invite(result,points,5 if by_hand else 1)
	for i in result.coins.size():
		var from := points[i%points.size()]
		coins.drop(result.coins[i],from,COIN_AFTER+.13*i,false,_open_side(from) if by_hand else Vector3.INF)
	if result.gold>0:
		coins.drop(result.gold,points[0],COIN_AFTER+.4,true,_open_side(points[0]) if by_hand else Vector3.INF)

## 동전이 떨어질 곳: 모여 선 새에 가리지 않게, 먹이에서 사람 쪽으로 조금 나온 가장 빈 자리
func _open_side(from: Vector3) -> Vector3:
	var out := coins.player-from
	out.y = 0.
	out = out.normalized() if out.length()>.5 else _turn*Vector3.BACK
	var best := from
	var most := -INF
	for k in 7:
		var p := Ground.nearest(from+out.rotated(Vector3.UP,randf_range(-1.,1.))*randf_range(.7,1.25),.22)
		var free := minf(_elbow(p),coins.gap(p)-.1)
		if free>most:
			most = free
			best = p
		if free>.35:
			break
	return best

## 그 자리에서 가장 가까운 새의 몸까지 남는 거리
func _elbow(p: Vector3) -> float:
	var least := flock.elbow(p)
	for v in _visitors:
		least = minf(least,Vector2(v.stand.x-p.x,v.stand.z-p.z).length()-flock.girth(v.species))
	return least

## 먹으러 온 새의 자리. 바닥의 새들이 비켜 준다.
func room() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for v in _visitors:
		if v.t>0.:
			out.append(Vector4(v.stand.x,v.stand.y,v.stand.z,flock.girth(v.species)+.2))
	return out

## 늘어난 새 가운데 몇 마리는 관절 모델로 와서 먹고, 자리가 있으면 그대로 무리에 낀다.
func _invite(result: Dictionary, points: Array[Vector3], most: int) -> void:
	var total: int = result.birds
	var used := {}
	for n in mini(mini(most,total),MAX_VISITORS-_visitors.size()):
		var best := ""
		var lack := -INF
		for id: String in result.by:
			var short := float(result.by[id])/total*(n+1)-int(used.get(id,0))
			if short>lack:
				lack = short
				best = id
		used[best] = int(used.get(best,0))+1
		_visit(best,points[n%points.size()],n)

func _visit(species: String, piece: Vector3, n: int) -> void:
	var seed_value := randf()
	var body := ToonFactory.world_scale(species+"_base",flock.bird_scale())*(.92+.08*seed_value)
	var stand := Vector3.INF
	var outward := Vector3.ZERO
	var reach := float(ToonFactory.ACTIONS[species][1])*1.30*body
	# 얼굴이 보이게 먹이 너머부터, 다른 새와 겹치지 않는 자리를 찾는다. 자리가 없으면 조금씩 물러난다.
	var side := 1. if n%2 else -1.
	var room_best := -INF
	for attempt in 24:
		var a := (n*.9+.45)*side+randf_range(-.25,.25)+attempt*.62*side
		var dir := _turn*Vector3(sin(a),0,-cos(a))
		var p := piece+dir*(reach+.04*attempt)
		if not Ground.open(p.x,p.z):
			continue
		var free := _elbow(p)
		if free>room_best:
			room_best = free
			outward = dir
			stand = Vector3(p.x,Ground.height(p.x,p.z),p.z)
		if free>flock.girth(species):
			break
	if stand==Vector3.INF:
		return
	piece = Vector3(stand.x-outward.x*reach,piece.y,stand.z-outward.z*reach)      # 부리 앞의 부스러기
	var run := randf()<.42
	var start := Vector3.ZERO
	if run:
		run = false
		for attempt in 5:
			var dir := outward.rotated(Vector3.UP,randf_range(-1.3,1.3))
			start = stand+dir*randf_range(6.5,9.)
			if Ground.straight(stand,start,.1):
				start.y = Ground.height(start.x,start.z)
				run = true
				break
	if not run:
		start = stand+_turn*Vector3(-side*randf_range(9.,13.),0,randf_range(-9.,3.))
		start.y = stand.y+randf_range(6.5,9.)
	var node := ToonFactory.build_variant_creature_visual(species+"_base")
	Lod.attach_contact(node,stand.y+.012)
	node.scale = Vector3.ONE*body
	node.set_meta("stride_scale",body)
	node.position = start
	node.visible = false
	_fx.add_child(node)
	var morsel := MeshInstance3D.new()
	var chunk := BoxMesh.new()
	chunk.size = Vector3(.075,.042,.075)
	morsel.mesh = chunk
	morsel.material_override = ToonFactory.make_toon_mat(Color("#ffc35a"),.012)
	morsel.top_level = true
	morsel.position = piece
	morsel.visible = false
	node.add_child(morsel)
	_visitors.append({"node":node,"species":species,"start":start,"stand":stand,"t":-n*.13,"run":run,
		"dur":clampf(start.distance_to(stand)/6.,1.1,1.7) if run else 1.10,"yaw":atan2(outward.x,outward.z),
		"morsel":morsel,"seed":seed_value,"popped":false,"stay":flock.reserve()})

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
		if t>=.375 and not v.popped:
			v.popped = true
			_burst(morsel.position,Color("#ffd98a"),5)
			Sfx.play_coo()
		node.position = v.stand
		node.rotation.y = v.yaw
		morsel.visible = t<.375
		morsel.scale = Vector3.ONE*(.55 if t>=.105 else 1.)
		ToonFactory.feed_bird(node,t)
		return false
	if v.stay:
		flock.adopt(v.species,v.stand,v.yaw,v.seed)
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
	var mesh := SphereMesh.new()
	mesh.radius = .026 if trail else .03
	mesh.height = mesh.radius*2
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := ToonFactory.make_toon_mat(col,.006)
	for _i in count:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = pos
		_fx.add_child(mi)
		_crumbs.append({"node":mi,"life":.22 if trail else .5,
			"vel":Vector3.ZERO if trail else Vector3(randf_range(-2.1,2.1),randf_range(1.8,3.7),randf_range(-2.1,2.1))})

## 엔딩: 먹던 새와 부스러기만 치운다. 던진 먹이는 셈이 끝날 때까지, 동전은 그대로 둔다.
func tidy() -> void:
	for list: Array in [_crumbs,_visitors]:
		for fx: Dictionary in list:
			fx.node.queue_free()
		list.clear()

func clear() -> void:
	for list: Array in [_flying,_crumbs,_visitors]:
		for fx: Dictionary in list:
			fx.node.queue_free()
		list.clear()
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
			c.node.queue_free()
			_crumbs.remove_at(i)
			continue
		c.vel.y -= 11.*delta
		c.node.position += c.vel*delta
		c.node.scale = Vector3.ONE*clampf(c.life*2.5,.05,1.)
	for i in range(_visitors.size()-1,-1,-1):
		if _advance_visitor(_visitors[i],delta):
			_visitors.remove_at(i)
