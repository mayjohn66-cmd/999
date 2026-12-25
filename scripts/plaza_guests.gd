extends Node3D
## 도감 동물의 방문 (v5.5 · ADR-043). 조건을 채우면 반드시 찾아와 인사하고, 그 뒤로 광장에 눌러산다.
## 쓰다듬으면 재롱을 부리고, 휘파람을 불면 걸을 수 있는 동물은 곁으로 온다.

signal arrived(id: String)

const Actor = preload("res://scripts/clay_actor.gd")
const SantaActor = preload("res://scripts/santa_actor.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
## at 눌러사는 자리, from 들어오는 쪽, roam 돌아다니는 둘레, room 새들이 비켜 줄 둘레, solid 길을 막는 반지름
const HOMES := {
	"hen": {"at":Vector3(-3.7,0,8.3),"from":Vector3(-12.6,0,6.2),"roam":2.3,"room":.62,"pace":3.6,"face":-1.9},
	"bushtit": {"at":Vector3(2.5,0,9.5),"from":Vector3(8.4,0,10.8),"roam":1.2,"room":.55,"pace":2.7,"face":.3},
	"duck": {"at":Vector3(3.6,0,-6.6),"from":Vector3(6.2,0,11.4),"roam":2.0,"room":.70,"pace":2.5,"face":.6},
	"penguin": {"at":Vector3(3.2,0,11.0),"from":Vector3(-3.6,0,11.6),"roam":1.6,"room":.75,"pace":1.5,"face":.35},
	"capybara": {"at":Vector3(-1.5,0,-1.9),"from":Vector3(-1.2,0,-17.),"roam":0.,"room":1.15,"pace":1.6,"face":2.5,"solid":.58},
	"owl": {"at":Vector3(5.93,3.745,-.45),"fly":Vector3(9.,9.5,-14.),"room":0.,"face":.55},
	"eagle": {"at":Vector3(5.70,2.03,3.62),"fly":Vector3(-10.,12.,-20.),"room":0.,"face":1.75},
	"lucky": {"at":Vector3(-4.75,0,6.35),"from":Vector3(-4.6,0,-12.),"roam":0.,"room":.9,"pace":2.2,"face":-1.9,"solid":.44},
	"santa": {"at":Vector3(0,5.09,-21.78),"fly":Vector3(24.,15.,-26.),"room":0.,"face":PI},
}

var swarm: SwarmSim
var fx: Node3D
var player := Vector3(0,-99,0)
var eye := Vector3.ZERO
var facing := Vector3.FORWARD
var rows := {}                    # 이름 → {actor, state, t, wait, home}
var _follow := 0.0

func setup(sim: SwarmSim, effects: Node3D) -> void:
	swarm = sim
	fx = effects
	GameState.collector_arrived.connect(_on_arrived)

func settle() -> void:
	for id: String in rows:
		rows[id].actor.queue_free()
	rows.clear()
	_follow = 0.
	for def in IncData.COLLECTORS:
		if GameState.has_collector(def.id):
			var row := _add(def.id,_home(def.id))
			row.actor.yaw = HOMES[def.id].face
			_sit(def.id)

func _home(id: String) -> Vector3:
	var place: Dictionary = HOMES[id]
	return place.at if place.has("fly") else Ground.nearest(place.at,.25)

func _add(id: String, at: Vector3) -> Dictionary:
	var actor: Node3D = SantaActor.new() if id=="santa" else Actor.new()
	add_child(actor)
	actor.setup(id,at,0.)
	if HOMES[id].has("fly"):
		swarm.flock.vacate(HOMES[id].at,1.0 if id=="santa" else .5)
	rows[id] = {"actor":actor,"state":"stay","t":0.,"wait":randf_range(3.,8.),"play":randf_range(4.,10.),"home":_home(id)}
	return rows[id]

func _on_arrived(id: String) -> void:
	if GameState.title_active or rows.has(id):
		return
	var place: Dictionary = HOMES[id]
	if place.has("fly"):
		var row := _add(id,place.fly)
		row.state = "fly"
		row.actor.fly(place.at,3.4,.8)
		Sfx.play_wingbeats()
		return
	var from := Ground.nearest(place.from,.3)
	if from.distance_to(player)<5.:
		from = Ground.nearest(player-(from-player).normalized()*8.,.3)
	var row := _add(id,from)
	row.state = "come"
	row.actor.rolling = id=="bushtit"
	if not row.actor.go(_before(2.1),place.pace):
		row.state = "greet"

## 사람 앞 r미터
func _before(r: float) -> Vector3:
	return Ground.nearest(player+facing*r,.3)

func _call(row: Dictionary, loud := false) -> void:
	var kind: String = row.actor.look.call
	var far: float = row.actor.position.distance_to(player)
	if kind!="" and (loud or far<10.):
		Sfx.play_call(kind,0. if loud else 5.+far)

## 축하할 일: 저마다 재롱을 부린다.
func cheer() -> void:
	for id: String in rows:
		if rows[id].state in ["stay","follow"]:
			rows[id].actor.hop(.2)
			rows[id].actor.perform()

func rally(seconds := 6.) -> void:
	_follow = maxf(_follow,seconds)
	for id: String in rows:
		var row: Dictionary = rows[id]
		if row.state in ["come","fly","greet"]:
			continue
		row.actor.hop(.14)
		if HOMES[id].get("roam",0.)>0.:
			row.state = "follow"
			row.wait = randf_range(0.,.4)
		else:
			row.actor.perform()

func _process(delta: float) -> void:
	if GameState.paused or GameState.title_active:
		return
	_follow -= delta
	var n := 0
	for id: String in rows:
		var row: Dictionary = rows[id]
		var actor: Node3D = row.actor
		var place: Dictionary = HOMES[id]
		row.t += delta
		n += 1
		var gap := actor.position.distance_to(player)
		actor.gaze_at = eye if row.state in ["greet","follow"] or gap<4.2 and id!="capybara" or gap<11. and place.has("fly") else Vector3(0,-99,0)
		match row.state:
			"come":
				if not actor.moving() or gap<2.3:
					actor.halt()
					_greet(id)
				elif row.t>.8 and fmod(row.t,1.)<delta:
					actor.go(_before(2.1),place.pace*(1.35 if gap>7. else 1.))
			"fly":
				if not actor.moving():
					_greet(id)
			"greet":
				actor.face(player,delta)
				if row.t>2.6:
					actor.rolling = false
					if place.has("fly"):
						row.state = "stay"
					else:
						row.state = "walk"
						actor.go(row.home,place.pace*.6)
			"walk":
				if not actor.moving():
					_sit(id)
			"follow":
				row.wait -= delta
				if row.wait<=0. and gap>2.7:
					row.wait = .5
					actor.go(Ground.nearest(player+facing.rotated(Vector3.UP,-1.1+.75*(n%4))*2.3,.3),place.pace*1.2)
				if _follow<=0.:
					row.state = "walk"
					actor.go(row.home,place.pace*.6)
			"stay":
				_stay(id,row,delta,gap)
		actor.advance(delta)

func _greet(id: String) -> void:
	var row: Dictionary = rows[id]
	row.state = "greet"
	row.t = 0.
	row.actor.rolling = false
	row.actor.hop(.24)
	row.actor.perform()
	fx.hearts(row.actor.top(),7)
	fx.stars(row.actor.top(),8)
	_call(row,true)
	arrived.emit(id)

func _stay(id: String, row: Dictionary, delta: float, gap: float) -> void:
	var actor: Node3D = row.actor
	var place: Dictionary = HOMES[id]
	row.play -= delta
	if row.play<=0. and not actor.moving():
		row.play = randf_range(8.,17.)
		actor.perform()
		_call(row)
	if not actor.moving():
		if gap<3.4 and id!="capybara":
			actor.face(player,delta,3.)
		elif place.roam<=0. if place.has("roam") else true:
			actor.yaw = lerp_angle(actor.yaw,place.face,1.-exp(-delta*2.))
	if place.get("roam",0.)<=0.:
		return
	row.wait -= delta
	if row.wait<=0.:
		row.wait = randf_range(3.,9.)
		for k in 6:
			var a := randf()*TAU
			var p: Vector3 = row.home+Vector3(cos(a),0,sin(a))*place.roam*sqrt(randf())
			if Ground.clear(p.x,p.z,.3) and Vector2(p.x-player.x,p.z-player.z).length()>1.4:
				actor.go(p,place.pace*.32)
				break

## 새들이 비켜 줄 자리
func room() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for id: String in rows:
		if HOMES[id].room>0.:
			var p: Vector3 = rows[id].actor.position
			out.append(Vector4(p.x,p.y,p.z,HOMES[id].room))
	return out

## 눌러앉은 큰 동물은 바닥 지도에 막힌 자리로 적는다. 사람도 도우미도 동전도 돌아간다.
func _sit(id: String) -> void:
	rows[id].state = "stay"
	if HOMES[id].has("solid"):
		var r: float = HOMES[id].solid
		Ground.block_box(rows[id].actor.position,Vector2(r,r),0.,r)

## 다른 동물과 겹치지 않게 비켜설 때 쓰는 [모델, 몸 반지름, 움직일 수 있는지]
func bodies() -> Array:
	var out := []
	for id: String in rows:
		if HOMES[id].room>0.:
			out.append([rows[id].actor,HOMES[id].room*.56,not HOMES[id].has("solid") or rows[id].state!="stay"])
	return out

func find(_eye: Vector3, look: Vector3, feet: Vector3) -> Dictionary:
	var best := {}
	for id: String in rows:
		var row: Dictionary = rows[id]
		var actor: Node3D = row.actor
		if row.state in ["come","fly"] or Vector2(actor.position.x-feet.x,actor.position.z-feet.z).length()>2.7:
			continue
		var to: Vector3 = actor.position+Vector3.UP*actor.height()*.55-_eye
		var miss: float = look.cross(to).length()/(actor.height()*.72+.08)
		if look.dot(to)>0. and miss<1. and miss<best.get("miss",9.):
			best = {"miss":miss*.8,"label":IncData.get_collector(id).name+" 쓰다듬기","act":pet.bind(id)}
	return best

func pet(id: String) -> void:
	var row: Dictionary = rows[id]
	row.actor.perform()
	row.actor.hop(.12)
	row.play = randf_range(8.,17.)
	fx.hearts(row.actor.top(),5)
	Sfx.play_heart()
	_call(row,true)
