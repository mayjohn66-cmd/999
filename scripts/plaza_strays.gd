extends Node3D
## 캣콜링 "쭈쭈쭈~" (v5.5 · ADR-044). 수풀이나 벤치 옆에서 길고양이·길쥐가 얼굴을 내민다.
## 부르면 귀를 쫑긋 세우고 쪼르르 달려온다. 쓰다듬으면 동전 선물과 짧은 피버, 정이 다 들면 동료가 된다.

signal petted(id: String, gift: Dictionary)

const Actor = preload("res://scripts/critter_actor.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const PEEK_EVERY := Vector2(13.,24.)
const HEARING := 17.0

var swarm: SwarmSim
var fx: Node3D
var helpers: Node3D
var player := Vector3(0,-99,0)
var facing := Vector3.FORWARD
var places: Array[Dictionary] = []      # {at 얼굴을 내미는 자리, hide 숨는 자리, stand 발이 닿는 바닥, bush}
var actor: Node3D
var state := "away"                     # away · peek · hear · come · wait · love · leave
var _t := 0.0
var _next := 7.0
var _place := {}
var _replan := 0.0
var _call_wait := 0.0

func setup(sim: SwarmSim, effects: Node3D, crew: Node3D, spots: Array[Dictionary]) -> void:
	swarm = sim
	fx = effects
	helpers = crew
	for spot in spots:
		if not spot.kind in ["bush_cluster","bench"]:
			continue
		var out := Vector3(spot.stand.x-spot.at.x,0,spot.stand.z-spot.at.z).normalized()
		var bush: bool = spot.kind=="bush_cluster"
		var at: Vector3 = spot.at+out*(.62 if bush else .1)
		if not bush:       # 벤치는 옆으로 얼굴을 내민다
			at = spot.at+out.cross(Vector3.UP)*1.25
		places.append({"at":at,"hide":spot.at-out*.15+Vector3.DOWN*.75 if bush else spot.at-out*1.1,"stand":spot.stand,
			"out":out,"bush":bush,"low":not bush})

## 새들이 비켜 줄 자리. 사람 앞에 와 앉으면 넉넉히 비운다.
func room() -> Array[Vector4]:
	var out: Array[Vector4] = []
	if actor and state in ["come","wait","love"]:
		out.append(Vector4(actor.position.x,actor.position.y,actor.position.z,.6 if state=="come" else 1.05))
	return out

func reset() -> void:
	_send_away()
	_next = randf_range(6.,10.)

func _send_away() -> void:
	if actor:
		actor.queue_free()
		actor = null
	fx.gauge = {}
	state = "away"
	_t = 0.
	_next = randf_range(PEEK_EVERY.x,PEEK_EVERY.y)

## 사람이 볼 수 있는 가까운 수풀에서 나온다.
func _peek(quick: bool) -> bool:
	var def := GameState.next_stray()
	var best := {}
	var score := INF
	for p in places:
		if def.kind=="cat" and p.low:
			continue
		var to: Vector3 = p.at-player
		var d := Vector2(to.x,to.z).length()
		if d<3.4 or d>(HEARING if quick else 14.):
			continue
		var s := absf(d-7.)*.35+randf()*2.+2.6*(1.-facing.dot(Vector3(to.x,0,to.z).normalized()))
		if s<score:
			score = s
			best = p
	if best.is_empty():
		return false
	_place = best
	actor = Actor.new()
	add_child(actor)
	actor.setup(def.id,best.hide,atan2(-best.out.x,-best.out.z))
	state = "peek"
	_t = 0.
	if best.bush:
		fx.leaves(best.at+Vector3.UP*.3,5)
	Sfx.play_rummage()
	return true

## "쭈쭈쭈~". 부를 동물이 없으면 가까운 수풀에서 하나가 고개를 내민다.
func call_out() -> bool:
	if state=="wait":
		pet()
		return true
	if not GameState.can_call():
		return false
	GameState.note_call()
	Sfx.play_kiss_call()
	if state=="away" or state=="leave" and actor.position.distance_to(player)>HEARING:
		if actor:
			actor.queue_free()
			actor = null
		if not _peek(true):
			state = "away"
			return true
	if state in ["peek","leave"]:
		state = "hear"
		_t = -.45 if _t<.4 else -.15
	return true

func _front(r: float) -> Vector3:
	return Ground.nearest(player+facing*r,.2)

func _process(delta: float) -> void:
	if GameState.paused or GameState.title_active or helpers==null:
		return
	if actor==null:
		_next -= delta
		if _next<=0.:
			_next = 4.
			_peek(false)
		return
	_t += delta
	actor.keep_off = player
	var gap := actor.position.distance_to(player)
	match state:
		"peek":
			# 수풀에서 쏙 나왔다가, 부르지 않으면 도로 들어간다.
			var out := smoothstep(0.,.35,_t)*(1.-smoothstep(12.5,13.1,_t))
			_pop(out)
			if fmod(_t,3.1)<delta and _t>1.:
				actor.hop(.05)
			actor.perk = 1. if fmod(_t,3.1)<.7 else 0.
			if _t>13.2:
				_send_away()
				return
		"hear":
			_pop(1.)
			actor.perk = 1.
			actor.look_at_point(player,delta)
			if _t-delta<0. and _t>=0.:
				fx.bang(actor.head_top()+Vector3.UP*.12)
				actor.hop(.14)
				if actor.kind=="cat":
					Sfx.play_meow(1.12,minf(6.,gap*.5))
				else:
					Sfx.play_squeak(1.05,minf(6.,gap*.5))
			if _t>.62:
				state = "come"
				_replan = 0.
				actor.leap(_place.stand,3.6)
		"come":
			_replan -= delta
			if not actor.moving() or _replan<=0. and Ground.open(actor.position.x,actor.position.z):
				_replan = .4
				if gap>1.75:
					actor.go(_front(1.35),clampf(gap*.9,3.4,6.2))
			if gap<=1.8 or _t>9.:
				actor.halt()
				state = "wait"
				_t = 0.
				actor.hop(.1)
				_show_hearts()
		"wait":
			actor.perk = .8
			actor.look_at_point(player,delta)
			actor.rest(delta)
			if gap>3.4 and not actor.moving() and _t<13.:
				actor.go(_front(1.35),clampf(gap*.9,3.,5.5))
			_place_hearts()
			if _t>14.:
				_leave()
		"love":
			actor.look_at_point(player,delta)
			_place_hearts()
			if _t>1.5:
				_leave()
		"leave":
			actor.perk = 0.
			if not actor.moving():
				if _t<.2 or Vector2(actor.position.x-_place.stand.x,actor.position.z-_place.stand.z).length()>.4 and _t<8.:
					if not actor.go(_place.stand,4.2):
						_t = 9.
				else:
					actor.position = actor.position.lerp(_place.hide,1.-exp(-delta*6.))
					if _t>9. or actor.position.distance_to(_place.hide)<.2:
						_send_away()
						return
	actor.advance(delta)
	if state in ["peek","hear"] and not actor.moving():
		_pop(1. if state=="hear" else smoothstep(0.,.35,_t)*(1.-smoothstep(12.5,13.1,_t)))

func _pop(out: float) -> void:
	actor.position = (_place.hide as Vector3).lerp(_place.at,out)

func _leave() -> void:
	fx.gauge = {}
	state = "leave"
	_t = 0.

func _show_hearts() -> void:
	if GameState.helper_level(actor.id)>0:
		return
	var need := GameState.hearts_needed(actor.id)
	fx.gauge = {"at":Vector3.ZERO,"have":mini(need,int(GameState.hearts.get(actor.id,0))),"need":need}
	_place_hearts()

func _place_hearts() -> void:
	if not fx.gauge.is_empty():
		fx.gauge.at = actor.position+Vector3.UP*(actor.head_top().y-actor.position.y+.26)

func pet() -> void:
	if state!="wait":
		return
	state = "love"
	_t = 0.
	helpers.adopting = true          # 동료가 되는 순간 새 아이를 또 부르지 않게
	var gift := GameState.pet_stray(actor.id)
	helpers.adopting = false
	fx.hearts(actor.head_top()+Vector3.DOWN*.15,9)
	Sfx.play_heart()
	if actor.kind=="cat":
		Sfx.play_purr()
	else:
		Sfx.play_squeak(1.2)
	actor.hop(.2)
	for i in gift.coins.size():
		swarm.coins.drop(gift.coins[i],actor.position+Vector3.UP*.1,.25+.1*i)
	petted.emit(actor.id,gift)
	if gift.joined:
		fx.gauge = {}
		var friend := actor
		actor = null
		state = "away"
		_next = randf_range(20.,32.)
		friend.perk = 0.
		helpers.adopt(friend)
	else:
		_show_hearts()

func find(eye: Vector3, look: Vector3, feet: Vector3) -> Dictionary:
	if actor==null or not state in ["wait","peek"]:
		return {}
	var gap := Vector2(actor.position.x-feet.x,actor.position.z-feet.z).length()
	var to: Vector3 = actor.position+Vector3.UP*actor.size*(.9 if actor.kind=="cat" else .5)-eye
	var miss: float = look.cross(to).length()/(actor.size*1.35+.02*gap)
	if look.dot(to)<=0. or miss>1.:
		return {}
	if state=="wait" and gap<3.:
		return {"miss":miss*.2,"label":IncData.get_helper(actor.id).name+" 쓰다듬기","act":pet}
	if state=="peek" and gap<HEARING:
		return {"miss":miss*.5,"label":"쭈쭈쭈~ 부르기","act":call_out}
	return {}

## 가까이에서 얼굴을 내밀고 있는지 (처음 하는 사람에게 부르는 법을 알려 줄 때)
func peeking_near() -> bool:
	return actor!=null and state=="peek" and _t>.4 and actor.position.distance_to(player)<12.
