extends Node3D
## 광장에 사는 도우미 (v5.5 · 기획서 4장). 쥐는 먹이를 진짜로 던지고, 고양이는 동전을 진짜로 물어 온다.
## 휘파람을 불면 귀를 세우고 달려와 한동안 따라다닌다. 새 10억 마리에는 들어가지 않는다.

const Actor = preload("res://scripts/critter_actor.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const PrepBait = preload("res://scripts/bait_prep_visual.gd")
const Bait = preload("res://scripts/bait_visual.gd")
## 처음 자리 잡는 곳: 벤치 옆과 화단 앞
const HOMES := {
	"rat_base": Vector3(-4.4,0,4.4), "cat_base": Vector3(4.3,0,6.4),
	"rat_hamster": Vector3(4.2,0,1.6), "cat_cheese": Vector3(-4.4,0,2.2),
	"rat_shrew": Vector3(-4.3,0,-4.4), "cat_raccoon": Vector3(4.4,0,-2.9),
	"rat_chef": Vector3(4.1,0,-8.2), "cat_calico": Vector3(-4.2,0,-9.0),
}
const FAR := 13.0                 # 사람이 이보다 멀어지면 근처로 자리를 옮긴다
const RAT_PACE := 3.1
const CAT_PACE := 3.5

var swarm: SwarmSim
var fx: Node3D
var player := Vector3(0,-99,0)
var rows := {}                    # 이름 → {actor, state, t, wait, base, ...}
var adopting := false             # 쓰다듬던 아이가 그대로 동료가 되는 중
var _follow := 0.0

## 새들이 비켜 줄 자리
func room() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for id: String in rows:
		var p: Vector3 = rows[id].actor.position
		out.append(Vector4(p.x,p.y,p.z,.62 if rows[id].kind=="rat" else .78))
	return out

func bodies() -> Array:
	var out := []
	for id: String in rows:
		out.append([rows[id].actor,.27 if rows[id].kind=="rat" else .38,true])
	return out

func setup(sim: SwarmSim, effects: Node3D) -> void:
	swarm = sim
	fx = effects
	GameState.helper_changed.connect(_on_helper_changed)
	GameState.fever_changed.connect(_on_fever)

## 저장해 둔 도우미를 제자리에 앉힌다.
func settle() -> void:
	for id: String in rows:
		rows[id].actor.queue_free()
	rows.clear()
	for def in IncData.HELPERS:
		if GameState.helper_level(def.id)>0:
			var home := Ground.nearest(HOMES[def.id],.3)
			_add(def.id,home,atan2(home.x,home.z-2.))

func _add(id: String, at: Vector3, yaw: float) -> Dictionary:
	var actor := Actor.new()
	add_child(actor)
	actor.setup(id,at,yaw)
	return _enlist(actor)

func _enlist(actor: Node3D) -> Dictionary:
	var row := {"actor":actor,"id":actor.id,"kind":actor.kind,"state":"idle","t":0.,"wait":randf_range(.8,2.4),
		"base":actor.position,"left":randi_range(3,6),"target":Vector3.ZERO,"again":0.,"coin":{},"swing":-1.,"replan":0.,"held":null,"ctx":{}}
	if actor.kind=="rat":
		var held := MeshInstance3D.new()
		held.visible = false
		held.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		actor.add_child(held)
		row.held = held
	rows[actor.id] = row
	return row

## 쓰다듬어 정이 든 길고양이·길쥐가 그 자리에서 동료가 된다.
func adopt(actor: Node3D) -> void:
	actor.reparent(self)
	var row := _enlist(actor)
	row.state = "greet"
	row.t = 0.

func _on_helper_changed(id: String, level: int) -> void:
	if rows.has(id):
		var row: Dictionary = rows[id]
		if level>1:
			row.actor.hop()
			fx.stars(row.actor.head_top(),6)
		return
	if GameState.title_active or adopting:
		return
	# 마켓에서 데려온 도우미는 화단 쪽에서 쪼르르 달려온다.
	var from := Ground.nearest(player+Vector3(randf_range(-4,4),0,-9.),.3)
	if from.distance_to(player)<4.:
		from = Ground.nearest(HOMES[id],.3)
	var row := _add(id,from,0.)
	row.state = "arrive"
	row.actor.go(_beside(1.5,0.),RAT_PACE*1.25 if row.kind=="rat" else CAT_PACE*1.2)

func _on_fever(mult: float, _seconds: float) -> void:
	if mult<IncData.CALICO_MULT or not rows.has("cat_calico"):
		return
	var actor: Node3D = rows.cat_calico.actor
	actor.hop(.28)
	Sfx.play_meow(.8)
	fx.ring(actor.position+Vector3.UP*.05,11.,1.1,Color("#ffcf4a"))
	fx.stars(actor.head_top(),9)

## 휘파람: 모두 귀를 세우고 모여든다.
## 축하할 일: 저마다 폴짝 뛴다.
func cheer() -> void:
	for id: String in rows:
		rows[id].actor.hop(randf_range(.16,.30))

func rally(seconds := 6.) -> void:
	_follow = maxf(_follow,seconds)
	for id: String in rows:
		var row: Dictionary = rows[id]
		row.actor.perk = 1.
		row.replan = randf_range(.1,.45)
		_drop_coin(row)
		if row.held:
			row.held.hide()
		row.state = "follow"
	if not rows.is_empty():
		if rows.keys().any(func(id: String) -> bool: return id.begins_with("cat")):
			Sfx.play_meow(1.1,3.)
		else:
			Sfx.play_squeak(1.,2.)

func _beside(r: float, turn: float) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var yaw := camera.global_rotation.y if camera else 0.
	return Ground.nearest(player+Vector3(sin(yaw+turn)*-r,0,-cos(yaw+turn)*r),.22)

func _follow_spot(id: String) -> Vector3:
	var i := rows.keys().find(id)
	var n := maxi(1,rows.size())
	return _beside(1.7+.32*(i%3),deg_to_rad(-78.+156.*(i+.5)/n))

func _process(delta: float) -> void:
	if GameState.paused or GameState.title_active:
		return
	_follow -= delta
	for id: String in rows:
		var row: Dictionary = rows[id]
		var actor: Node3D = row.actor
		row.t += delta
		actor.keep_off = player
		match row.state:
			"arrive":
				if not actor.moving():
					row.state = "greet"
					row.t = 0.
			"greet":
				actor.perk = 1.
				actor.look_at_point(player,delta)
				if row.t-delta<=0.:
					actor.hop(.2)
					fx.hearts(actor.head_top(),6)
				if row.t>1.8:
					actor.perk = 0.
					row.state = "idle"
					row.base = actor.position
			"follow":
				_tag_along(row,delta)
			_:
				if row.kind=="rat":
					_rat(row,delta)
				else:
					_cat(row,delta)
		_swing(row,delta)
		actor.advance(delta)

func _tag_along(row: Dictionary, delta: float) -> void:
	var actor: Node3D = row.actor
	row.replan -= delta
	var spot := _follow_spot(row.id)
	var gap := actor.position.distance_to(spot)
	if row.replan<=0.:
		row.replan = randf_range(.3,.5)
		if gap>.7:
			actor.go(spot,(RAT_PACE if row.kind=="rat" else CAT_PACE)*(2.1 if gap>5. else 1.5 if gap>2.2 else 1.))
	if not actor.moving():
		actor.look_at_point(player,delta)
		actor.rest(delta)
	if _follow<=0.:
		actor.perk = 0.
		row.state = "idle"
		row.t = 0.
		row.base = actor.position
		row.wait = randf_range(.4,1.4)

# ---------------------------------------------------------------------------
# 쥐: 자리를 잡고 서서 먹이를 던지고, 몇 번 던지면 옆으로 옮긴다
# ---------------------------------------------------------------------------
func _rat(row: Dictionary, delta: float) -> void:
	var actor: Node3D = row.actor
	row.wait -= delta
	if row.state=="walk":
		if actor.moving():
			return
		row.state = "idle"
		row.base = actor.position
	var every := GameState.helper_interval(row.id)
	if row.state=="idle":
		if row.wait<=.62:
			row.state = "stand"
			row.t = 0.
			row.target = _throw_spot(actor.position)
			row.ctx = GameState.helper_throw(row.id)
			if row.ctx.is_empty():
				return
			_hold(row)
			actor.play(&"Stand",1.65)
		elif row.wait>.7 and (row.left<=0 or actor.position.distance_to(player)>FAR):
			_move_on(row)
		else:
			actor.rest(delta)
		return
	# 서 있는 동안: 두 발로 먹이를 들고 있다가 몸을 젖혀 던진다.
	actor.look_at_point(row.target,delta,9.)
	if actor.clip()==&"Stand" and actor.clip_time()>2.9:
		actor._player.seek(1.05,true)
	if row.swing<0. and row.wait<=.16 and row.t>=.46 and not row.ctx.is_empty():
		row.swing = 0.
	if row.ctx.is_empty() and row.swing<0.:
		if row.again>0.:
			row.again -= delta
			if row.again<=0.:
				row.ctx = GameState.helper_throw(row.id)
				row.target = _throw_spot(actor.position)
				_hold(row)
				row.wait = 0.
		elif every<1.75 and row.left>0:
			row.ctx = GameState.helper_throw(row.id)
			row.target = _throw_spot(actor.position)
			_hold(row)
		elif row.t>1.35:
			row.state = "idle"
			actor.play(&"Idle")

func _swing(row: Dictionary, delta: float) -> void:
	if row.swing<0.:
		return
	var before: float = row.swing
	row.swing += delta/.42
	var u: float = row.swing
	row.actor.body.rotation.x = .30*sin(PI*clampf(u/.42,0.,1.))-.52*sin(PI*clampf((u-.36)/.64,0.,1.))
	if before<.46 and u>=.46 and not row.ctx.is_empty():
		var from: Vector3 = row.held.global_position
		row.held.hide()
		swarm.launch_helper(row.ctx,from,row.target)
		row.ctx = {}
		row.left -= 1
		row.wait = GameState.helper_interval(row.id)
		row.again = .12 if GameState.helper_throws_twice() else 0.
		row.t = .62
		if row.actor.position.distance_to(player)<9.:
			Sfx.play_squeak(1.,4.+row.actor.position.distance_to(player))
	if u>=1.:
		row.swing = -1.
		row.actor.body.rotation.x = 0.

## 앞발에 먹이를 든다.
func _hold(row: Dictionary) -> void:
	var held: MeshInstance3D = row.held
	var food: Dictionary = row.ctx.bait_def
	if food.id=="snack_shrimp" or PrepBait.BREADS.has(food.id):
		PrepBait.apply(held,food.id,true)
	else:
		Bait.apply(held,food.id,true)
	var size: float = row.actor.size
	var bounds := held.mesh.get_aabb().size
	var big := maxf(bounds.x,maxf(bounds.y,bounds.z))
	held.scale = Vector3.ONE*(size*(.58 if int(food.size)<3 else .82)/maxf(.01,big))
	held.position = Vector3(0,size*.80,-size*.46)
	held.rotation = Vector3(.3,.4,0)
	held.show()

## 사람 쪽으로 던지되, 새가 발밑에 몰려 화면을 가리지 않게 조금 떨어뜨린다.
func _throw_spot(from: Vector3) -> Vector3:
	var center: Vector3 = Vector3(clampf(player.x,-3.,3.) if absf(player.x)<9. else player.x,0,player.z)
	for k in 12:
		var aim := atan2(center.x-from.x,center.z-from.z)+randf_range(-.9,.9)*(1.+k*.18)
		var p := from+Vector3(sin(aim),0,cos(aim))*randf_range(1.9,3.3)
		if Ground.clear(p.x,p.z,.32) and Vector2(p.x-player.x,p.z-player.z).length()>3.:
			p.y = Ground.height(p.x,p.z)
			return p
	return Ground.nearest(from+Vector3(1.5,0,0),.3)

func _move_on(row: Dictionary) -> void:
	row.left = randi_range(3,7)
	var actor: Node3D = row.actor
	var center: Vector3 = row.base
	if actor.position.distance_to(player)>FAR:
		center = player
	for k in 10:
		var a := randf()*TAU
		var p := center+Vector3(cos(a),0,sin(a))*(randf_range(4.2,7.) if center==player else randf_range(1.4,3.6))
		if Ground.clear(p.x,p.z,.3) and Vector2(p.x-player.x,p.z-player.z).length()>1.6:
			if actor.go(Vector3(p.x,0,p.z),RAT_PACE*(1.7 if center==player else 1.)):
				row.state = "walk"
			return

# ---------------------------------------------------------------------------
# 고양이: 고등어는 동전을 주워 오고, 나머지는 사람 곁에서 쉰다
# ---------------------------------------------------------------------------
func _cat_pace() -> float:
	return CAT_PACE*(1.+.12*(GameState.helper_level("cat_base")-1))*(1.+GameState.fx("cat_speed"))

func _drop_coin(row: Dictionary) -> void:
	if not row.coin.is_empty():
		row.coin.claim = ""
		row.coin = {}

func _cat(row: Dictionary, delta: float) -> void:
	var actor: Node3D = row.actor
	if row.id!="cat_base":
		_lounge(row,delta)
		return
	match row.state:
		"fetch":
			var c: Dictionary = row.coin
			if c.is_empty() or swarm.coins.items.find(c)<0 or c.state!="rest":
				row.coin = {}
				row.state = "idle"
				row.t = .3
				actor.halt()
				return
			var gap := Vector2(actor.position.x-c.end.x,actor.position.z-c.end.z).length()
			if gap<.42 or not actor.moving():
				if gap>1.2:            # 길이 막힌 동전은 놓아준다
					c.claim = "길 없음"
					row.coin = {}
					row.state = "idle"
					return
				actor.halt()
				actor.play(&"Eat",1.7)
				row.state = "bite"
				row.t = 0.
		"bite":
			actor.look_at_point(row.coin.end if not row.coin.is_empty() else player,delta,12.)
			if row.t>=.17 and not row.coin.is_empty():
				var c: Dictionary = row.coin
				row.coin = {}
				var at: Vector3 = c.end
				var reach := .5+.16*GameState.helper_level("cat_base")
				swarm.coins.take(c,true)
				for other: Dictionary in swarm.coins.items.duplicate():
					if other.state=="rest" and other.end.distance_to(at)<reach:
						swarm.coins.take(other,true)
				fx.stars(at+Vector3.UP*.35,4,Color("#ffe16a"),.9)
				if actor.position.distance_to(player)<9.:
					Sfx.play_coin(1)
			if row.t>=.42:
				row.state = "idle"
				row.t = .5
		_:
			if row.t>=.5:
				var c: Dictionary = swarm.coins.pick_for(row.id,actor.position)
				if not c.is_empty():
					row.coin = c
					row.state = "fetch"
					if not actor.go(c.end,_cat_pace()):
						actor.leap(c.end,_cat_pace())
					return
			_lounge(row,delta)

func _lounge(row: Dictionary, delta: float) -> void:
	var actor: Node3D = row.actor
	if actor.moving():
		return
	row.replan -= delta
	if actor.position.distance_to(player)>FAR or row.replan<-14.:
		row.replan = randf_range(0.,8.)
		var a := randf()*TAU
		var p := Ground.nearest(player+Vector3(cos(a),0,sin(a))*randf_range(3.6,6.5),.3)
		if p.distance_to(player)>1.8 and actor.go(p,CAT_PACE*.8):
			return
	actor.rest(delta)

# ---------------------------------------------------------------------------
# 가까이서 쓰다듬기 (보상 없이 반응만)
# ---------------------------------------------------------------------------
func find(eye: Vector3, look: Vector3, feet: Vector3) -> Dictionary:
	var best := {}
	for id: String in rows:
		var actor: Node3D = rows[id].actor
		var gap := Vector2(actor.position.x-feet.x,actor.position.z-feet.z).length()
		if gap>2.3:
			continue
		var to: Vector3 = actor.position+Vector3.UP*actor.size*(.9 if actor.kind=="cat" else .5)-eye
		var miss: float = look.cross(to).length()/(actor.size*(1.05 if actor.kind=="cat" else .85))
		if look.dot(to)>0. and miss<1. and miss<best.get("miss",9.):
			best = {"miss":miss,"label":IncData.get_helper(id).name+" 쓰다듬기","act":_pet.bind(id)}
	return best

func _pet(id: String) -> void:
	var row: Dictionary = rows[id]
	var actor: Node3D = row.actor
	fx.hearts(actor.head_top(),4)
	actor.hop(.1)
	if actor.kind=="cat":
		Sfx.play_purr()
	else:
		Sfx.play_squeak(1.15)
	Sfx.play_heart()
