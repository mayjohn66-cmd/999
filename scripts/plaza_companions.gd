extends Node3D
## 광장에 사는 동물 동료 28종 (v5.6 · ADR-046). 한 종에 한 마리. 조건을 채우면 찾아와 인사하고 그대로 눌러산다.
## 쥐와 햄스터는 먹이를 진짜로 던지고, 고양이와 개는 동전을 진짜로 물어 온다.
## 휘파람을 불면 귀를 세우고 달려와 키 순서로 모여 앉는다. 10억 마리에는 들어가지 않는다.
## 어떤 모델을 쓰는지는 companion_cast.gd가 정한다. 여기서는 어디에 살고 무엇을 하는지만 정한다.

const Cast = preload("res://scripts/companion_cast.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const PrepBait = preload("res://scripts/bait_prep_visual.gd")
const Bait = preload("res://scripts/bait_visual.gd")
const NOWHERE := Vector3(0,-99,0)
const FAR := 13.0                 # 사람이 이보다 멀어지면 일하는 동료가 근처로 자리를 옮긴다
const DOOR := 1.3                 # 여럿이 한꺼번에 오면 이만큼씩 띄워 들어온다
const PEEK := 1.05                # 수풀에서 얼굴만 내밀고 두리번거리는 시간

## at 사는 자리 · roam 돌아다니는 둘레(없으면 그 자리) · pace 걷는 빠르기 · by 오는 길(fly 날아서, walk 걸어서, bush 수풀에서)
## call 울음과 높이 · perch 높은 데 앉아 보는 쪽 · solid 길을 막고 앉아 보는 쪽
const LIVES := {
	"sparrow": {"at":Vector3(1.9,0,3.2),"roam":2.0,"pace":2.2,"by":"fly","call":["chirp",1.1]},
	"crow": {"at":Vector3(4.4,0,1.2),"roam":1.5,"pace":1.7,"by":"fly","call":["caw",1.]},
	"seagull": {"at":Vector3(2.6,0,-1.6),"roam":1.8,"pace":1.7,"by":"fly","call":["gull",1.]},
	"chick": {"at":Vector3(-2.7,0,8.2),"roam":1.3,"pace":2.0,"by":"walk","call":["chirp",1.45]},
	"chicken": {"at":Vector3(-3.8,0,8.6),"roam":1.6,"pace":2.4,"by":"walk","call":["cluck",1.]},
	"bushtit": {"at":Vector3(2.6,0,9.4),"roam":1.2,"pace":2.2,"by":"fly","call":["chirp",1.3]},
	"white_duck": {"at":Vector3(3.4,0,-7.4),"roam":1.6,"pace":1.7,"by":"fly","call":["quack",1.1]},
	"mallard_duck": {"at":Vector3(2.4,0,-5.6),"roam":1.6,"pace":1.7,"by":"fly","call":["quack",.94]},
	"magpie": {"at":Vector3(-3.2,0,-5.2),"roam":2.0,"pace":2.0,"by":"fly","call":["caw",1.4]},
	"horned_owl": {"at":Vector3(5.93,3.745,-.45),"perch":.55,"pace":1.6,"by":"fly","call":["hoot",.9]},
	"earless_owl": {"at":Vector3(-5.93,3.745,-.45),"perch":-.55,"pace":1.6,"by":"fly","call":["hoot",1.15]},
	"parrot": {"at":Vector3(5.70,2.03,3.62),"perch":1.75,"pace":1.8,"by":"fly","call":["whistle",1.45]},      # 휘파람을 따라 분다
	"penguin": {"at":Vector3(3.4,0,11.0),"roam":1.3,"pace":1.3,"by":"walk","call":["honk",1.]},
	"rat": {"at":Vector3(-4.4,0,4.4),"pace":3.1,"by":"bush","call":["squeak",1.]},
	"hamster": {"at":Vector3(-4.3,0,1.4),"pace":2.7,"by":"bush","call":["squeak",1.2]},
	"chipmunk": {"at":Vector3(-4.4,0,-2.6),"roam":1.9,"pace":3.0,"by":"bush","call":["squeak",1.3]},
	"korean_squirrel": {"at":Vector3(-4.6,0,-7.6),"roam":2.0,"pace":3.2,"by":"bush","call":["squeak",1.1]},
	"hedgehog": {"at":Vector3(4.3,0,-3.4),"roam":.9,"pace":1.1,"by":"bush","call":["squeak",.8]},
	"elephant_shrew": {"at":Vector3(-2.4,0,-8.8),"roam":2.2,"pace":3.2,"by":"bush","call":["squeak",1.45]},
	"cat": {"at":Vector3(4.3,0,6.4),"pace":3.5,"by":"bush","call":["meow",1.]},
	"dog": {"at":Vector3(-3.0,0,5.8),"pace":3.7,"by":"bush","call":["bark",1.]},
	"rabbit": {"at":Vector3(.6,0,-8.4),"roam":2.2,"pace":2.5,"by":"bush","call":[]},
	"raccoon": {"at":Vector3(4.5,0,-9.2),"roam":1.6,"pace":1.9,"by":"bush","call":["squeak",.7]},
	"raccoon_dog": {"at":Vector3(-4.4,0,-12.6),"roam":1.6,"pace":1.8,"by":"bush","call":["bark",1.25]},
	"otter": {"at":Vector3(2.2,0,-11.4),"roam":1.9,"pace":2.3,"by":"bush","call":["squeak",.9]},
	"fox": {"at":Vector3(-2.2,0,-13.2),"roam":2.1,"pace":2.4,"by":"bush","call":["bark",1.5]},
	"red_panda": {"at":Vector3(4.2,0,-12.6),"roam":1.4,"pace":1.6,"by":"bush","call":["squeak",.75]},
	"capybara": {"at":Vector3(-1.5,0,-1.9),"pace":1.5,"by":"walk","call":[],"solid":2.5},
}

var swarm: SwarmSim
var fx: Node3D
var strays: Node3D                # 수풀 자리를 함께 쓰고, 밖에 나와 있는 길쥐·길고양이를 넘겨받는다
var player := NOWHERE
var eye := Vector3.ZERO
var facing := Vector3.FORWARD
var rows := {}                    # 이름 → {actor, state, t, wait, ...}
var adopting := false             # 쓰다듬던 아이가 그대로 동료가 되는 중
var _follow := 0.0
var _late: Array[String] = []     # 들어올 차례를 기다리는 동료
var _homing: Array[String] = []   # 이어하기: 모델이 준비되는 대로 제자리에 앉힐 동료
var _door := 0.0
var _peek_at := 0.0

func setup(sim: SwarmSim, effects: Node3D) -> void:
	swarm = sim
	fx = effects
	GameState.companion_unlocked.connect(_on_unlocked)
	GameState.worker_grew.connect(_on_grew)

## 저장해 둔 동료를 제자리에 앉힌다.
func settle() -> void:
	for id: String in rows:
		rows[id].actor.queue_free()
	rows.clear()
	_late.clear()
	_homing.clear()
	_follow = 0.
	for id: String in GameState.companions:
		if Cast.ready(id):
			_put_home(id)
		else:
			_homing.append(id)

func _put_home(id: String) -> void:
	var life: Dictionary = LIVES[id]
	var at := _home(id)
	var yaw: float = life.perch if life.has("perch") else life.solid if life.has("solid") else atan2(at.x,at.z-2.)
	_sit(_add(id,at,yaw))

func _home(id: String) -> Vector3:
	return LIVES[id].at if LIVES[id].has("perch") else Ground.nearest(LIVES[id].at,.25)

func _add(id: String, at: Vector3, yaw := 0.) -> Dictionary:
	return _enlist(Cast.add(self,id,at,yaw))

func _enlist(actor: Node3D) -> Dictionary:
	var id: String = actor.who
	var worker := IncData.get_worker(id)
	var row := {"actor":actor,"id":id,"state":"stay","t":0.,"wait":randf_range(.8,3.),"play":randf_range(4.,12.),"home":_home(id),
		"job":"" if worker.is_empty() else "fetch" if worker.food=="" else "throw","base":actor.position,"replan":0.,"slot":Vector2(0,2.),
		"reply":-1.,"left":randi_range(3,6),"target":Vector3.ZERO,"again":0.,"coin":{},"swing":-1.,"held":null,"ctx":{},"bush":{}}
	if LIVES[id].has("perch"):
		swarm.flock.vacate(LIVES[id].at,.5)
	if row.job=="throw":
		var held := MeshInstance3D.new()
		held.visible = false
		held.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		actor.add_child(held)
		row.held = held
	rows[id] = row
	return row

# ---------------------------------------------------------------------------
# 처음 오는 날
# ---------------------------------------------------------------------------
func _on_unlocked(id: String) -> void:
	if GameState.title_active or adopting or rows.has(id):
		return
	# 마침 수풀에서 나와 있던 그 아이라면 그대로 눌러앉는다.
	var friend: Node3D = strays.hand_over(id) if strays else null
	if friend:
		adopt(friend)
	else:
		_late.append(id)

## 쓰다듬어 정이 든 길고양이·길쥐가 그 자리에서 동료가 된다.
func adopt(actor: Node3D) -> void:
	actor.reparent(self)
	_greet(_enlist(actor))

func _on_grew(id: String, _level: int) -> void:
	if rows.has(id):
		rows[id].actor.hop()
		fx.stars(rows[id].actor.top(),8)

## 기다리는 동료를 한 마리씩 들여보낸다. 넣은 모델은 뒤에서 읽어 두었다가 준비되면 들어온다.
func _open_door(delta: float) -> void:
	_door -= delta
	if not _homing.is_empty() and Cast.ready(_homing[0]):
		_put_home(_homing.pop_front())
	if not _late.is_empty() and _door<=0. and Cast.ready(_late[0]):
		_door = DOOR
		_enter(_late.pop_front())
	_peek_at -= delta
	if _peek_at<=0.:                  # 곧 올 동료의 모델을 미리 읽는다
		_peek_at = .5
		for def in IncData.companions():
			if not GameState.has_companion(def.id) and GameState.companion_progress(def.id)>=def.need*.5 and not Cast.ready(def.id):
				break

func _enter(id: String) -> void:
	var life: Dictionary = LIVES[id]
	var place := _bush() if life.by=="bush" else {}
	if life.by=="fly":
		var way := facing.rotated(Vector3.UP,randf_range(-.75,.75))*15.
		var row := _add(id,Vector3(player.x+way.x,8.5,player.z+way.z))
		row.state = "fly"
		if life.has("perch"):
			row.actor.fly(life.at,3.2,.8)
		else:
			row.actor.fly(_meet(row),2.3,1.2)
		Sfx.play_wingbeats()
	elif place.is_empty():
		var from := NOWHERE
		for k in 12:                  # 눈에 보이는 옆쪽에서 걸어 들어온다
			var way := facing.rotated(Vector3.UP,(.75 if k%2 else -.75)+randf_range(-.3,.3))
			from = Ground.nearest(player+way*randf_range(8.,11.),.3)
			if from.distance_to(player)>5.:
				break
		var row := _add(id,from)
		row.state = "come"
		if "rolling" in row.actor:
			row.actor.rolling = id=="bushtit"
		row.actor.go(_meet(row),life.pace*1.5)
	else:
		var row := _add(id,place.hide,atan2(-place.out.x,-place.out.z))
		row.state = "peek"
		row.bush = place
		row.actor.perk = 1.
		fx.leaves(place.at+Vector3.UP*.3,9)
		Sfx.play_rummage()

## 사람이 보고 있는 쪽의 가까운 수풀
func _bush() -> Dictionary:
	var best := {}
	var score := INF
	for place: Dictionary in strays.places if strays else []:
		var to: Vector3 = place.at-player
		var d := Vector2(to.x,to.z).length()
		if place.bush and d>3.4 and d<18.:
			var s: float = absf(d-7.)*.35+randf()+3.*(1.-facing.dot(Vector3(to.x,0,to.z).normalized()))+strays.blind(player,place)
			if s<score:
				score = s
				best = place
	return best

## 인사하러 오는 자리: 온몸이 화면에 들어오게 앞쪽 3m, 먹이 든 손에 가리지 않게 왼쪽. 잇달아 오면 옆으로 벌려 선다.
func _meet(row: Dictionary) -> Vector3:
	var side: float = [.45,1.35,.9][int(GameState.companions.get(row.id,0))%3]
	return Ground.nearest(player+facing*3.1+Vector3(facing.z,0,-facing.x)*side,.3)

func _greet(row: Dictionary) -> void:
	row.state = "greet"
	row.t = 0.
	var actor: Node3D = row.actor
	if "rolling" in actor:
		actor.rolling = false
	actor.halt()
	actor.perk = 1.
	actor.hop(.34)
	actor.perform()
	fx.hearts(actor.top(),7,actor.tall)
	fx.stars(actor.top(),8)
	_call(row,true)

func _call(row: Dictionary, loud := false) -> void:
	var call: Array = LIVES[row.id].call
	var far: float = row.actor.position.distance_to(player)
	if not call.is_empty() and (loud or far<10.):
		Sfx.play_call(call[0],(2. if loud else 6.+far*.8)+(6. if call[0]=="whistle" else 0.),call[1])

# ---------------------------------------------------------------------------
# 모두 함께
# ---------------------------------------------------------------------------
## 축하할 일: 저마다 폴짝 뛰거나 재롱을 부린다.
func cheer() -> void:
	for id: String in rows:
		var row: Dictionary = rows[id]
		if row.state in ["stay","follow","home"]:
			row.actor.hop(randf_range(.2,.36))
			if row.job=="":
				row.actor.perform()

## 휘파람: 귀를 쫑긋 세우고 우르르 달려온다. 가로등과 자판기 위의 새도 내려온다. 푹 앉은 카피바라만 그대로다.
func rally(seconds := 6.) -> void:
	_follow = maxf(_follow,seconds)
	var near: Array = []
	for id: String in rows:
		var row: Dictionary = rows[id]
		if row.state in ["peek","come","fly","greet"]:
			continue
		row.actor.perk = 1.
		if LIVES[id].has("solid"):
			row.actor.perform()
			continue
		if row.state!="follow":
			row.replan = randf_range(.05,.45)
		_lay_down(row)
		row.state = "follow"
		if not LIVES[id].call.is_empty():
			near.append(row)
	near.shuffle()
	for i in mini(3,near.size()):
		near[i].reply = .5+.38*i
	_line_up()

## 하던 일을 놓는다.
func _lay_down(row: Dictionary) -> void:
	if not row.coin.is_empty():
		row.coin.claim = ""
		row.coin = {}
	if row.held:
		row.held.hide()
		if row.state=="stand":
			row.actor.stand(false)

## 앞줄에는 작은 동물, 뒷줄에는 큰 동물이 앉도록 사람 앞에 부채꼴로 자리를 나눈다. 모두 한 화면에 들어온다.
func _line_up() -> void:
	var list: Array = rows.values().filter(func(row: Dictionary) -> bool: return row.state=="follow")
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.actor.tall<b.actor.tall)
	var yaw := atan2(-facing.x,-facing.z)
	var r := 2.7
	var i := 0
	while i<list.size():
		var first := i
		var wide := 0.
		var deep := 0.
		while i<list.size():
			var g: float = list[i].actor.girth*2.+.15
			if i>first and wide+g>1.6*r:
				break
			wide += g
			deep = maxf(deep,list[i].actor.girth)
			i += 1
		var at := -wide*.5
		for k in range(first,i):
			var g: float = list[k].actor.girth*2.+.15
			list[k].slot = Vector2(yaw+(at+g*.5)/r,r)
			at += g
		r += deep*2.+.26

func _slot(row: Dictionary) -> Vector3:
	var s: Vector2 = row.slot
	return Ground.nearest(player-Vector3(sin(s.x),0,cos(s.x))*s.y,.2)

## 가까우면 걷고, 새는 멀거나 높으면 난다.
func _head(row: Dictionary, to: Vector3, pace: float) -> void:
	var actor: Node3D = row.actor
	var d := actor.position.distance_to(to)
	if LIVES[row.id].by=="fly" and (d>6. or absf(actor.position.y-to.y)>1.):
		actor.fly(to,clampf(d/8.,.8,2.6),clampf(d*.14,.5,2.2))
		if actor.position.distance_to(player)<9.:
			Sfx.play_wingbeats()
	elif not actor.go(to,pace):
		actor.leap(to,pace)

func _process(delta: float) -> void:
	if GameState.title_active:
		Cast.warm()
		return
	if GameState.paused:
		return
	_follow -= delta
	_open_door(delta)
	for id: String in rows:
		var row: Dictionary = rows[id]
		var actor: Node3D = row.actor
		var life: Dictionary = LIVES[id]
		var gap := actor.position.distance_to(player)
		row.t += delta
		actor.keep_off = player if absf(actor.position.y-player.y)<1.2 else NOWHERE
		actor.gaze_at = eye if row.state in ["greet","follow"] or gap<(11. if life.has("perch") else 4.) and not life.has("solid") else NOWHERE
		match row.state:
			"peek":
				if row.t>PEEK:
					row.state = "come"
					row.t = 0.
					actor.leap(row.bush.stand,maxf(3.,life.pace))
					fx.leaves(row.bush.at+Vector3.UP*.3,7)
			"come":
				var out: bool = row.bush.is_empty() or not actor.moving() or Ground.open(actor.position.x,actor.position.z)
				var spot := _meet(row)
				if out and (gap<2.2 or actor.position.distance_to(spot)<.5) or row.t>14.:
					_greet(row)
				elif out and (not actor.moving() or fmod(row.t,.7)<delta):
					if not actor.go(spot,maxf(2.4,life.pace*1.5)):
						_greet(row)
			"fly":
				if not actor.moving():
					_greet(row)
			"greet":
				actor.face(player,delta)
				if row.t>2.2:
					actor.perk = 0.
					_part(row)
			"home":
				if not actor.moving():
					_sit(row)
			"follow":
				_tag_along(row,delta)
			_:
				match row.job:
					"throw": _throw(row,delta)
					"fetch": _fetch(row,delta)
					_: _live(row,delta,gap)
		_swing(row,delta)
		actor.advance(delta)
		if row.held != null and row.held.visible:
			row.held.position = actor.hand()
		if row.state=="peek":             # 수풀에서 쏙 올라온다
			actor.position = (row.bush.hide as Vector3).lerp(strays.peep(row.bush,actor.tall),smoothstep(0.,.35,row.t))

func _tag_along(row: Dictionary, delta: float) -> void:
	var actor: Node3D = row.actor
	row.replan -= delta
	if row.reply>0.:
		row.reply -= delta
		if row.reply<=0.:
			_call(row)
	if row.replan<=0. and not actor.flying():
		row.replan = randf_range(.35,.6)
		var to := _slot(row)
		var d := Vector2(actor.position.x-to.x,actor.position.z-to.z).length()
		if d>.6 or absf(actor.position.y-to.y)>1.:
			var pace: float = LIVES[row.id].pace
			if d>2.2:
				pace = maxf(pace*1.9,3.6)
				fx.puffs(actor.position+Vector3.UP*.05,2)
			_head(row,to,pace)
	if not actor.moving():
		actor.face(player,delta)
		actor.rest(delta)
	if _follow<=0. and not actor.flying():
		actor.perk = 0.
		_part(row)

## 헤어진다: 일하는 동료는 그 자리에서 다시 일하고, 나머지는 집으로 돌아간다.
func _part(row: Dictionary) -> void:
	row.t = 0.
	row.wait = randf_range(.5,1.5)
	if row.job!="":
		row.state = "stay"
		row.base = row.actor.position
	elif row.actor.position.distance_to(row.home)<.6:
		_sit(row)
	else:
		row.state = "home"
		_head(row,row.home,float(LIVES[row.id].pace)*.75)

## 자리를 잡고 눌러산다. 큰 동물은 바닥 지도에 막힌 자리로 적어 사람도 동전도 돌아가게 한다.
func _sit(row: Dictionary) -> void:
	row.state = "stay"
	if LIVES[row.id].has("solid"):
		var r: float = row.actor.girth*.94
		Ground.block_box(row.actor.position,Vector2(r,r),0.,r)

## 일이 없는 동료의 하루: 어슬렁거리고, 재롱을 부리고, 사람이 다가오면 쳐다본다.
func _live(row: Dictionary, delta: float, gap: float) -> void:
	var actor: Node3D = row.actor
	if actor.moving():
		return
	var life: Dictionary = LIVES[row.id]
	row.play -= delta
	if row.play<=0.:
		row.play = randf_range(9.,20.)
		actor.perform()
		_call(row)
	if life.has("perch") or life.has("solid"):
		var home: float = life.perch if life.has("perch") else life.solid
		actor.yaw = lerp_angle(actor.yaw,home,1.-exp(-delta*2.))
	elif gap<3.2:
		actor.face(player,delta,3.)
	actor.rest(delta)
	row.wait -= delta
	if actor is Cast.Model and actor._pose_rig and actor._pose_rig.action.name!="":
		return
	if row.wait<=0. and life.has("roam"):
		row.wait = randf_range(3.,9.)
		for k in 6:
			var a := randf()*TAU
			var p: Vector3 = row.home+Vector3(cos(a),0,sin(a))*life.roam*sqrt(randf())
			if Ground.clear(p.x,p.z,.3) and Vector2(p.x-player.x,p.z-player.z).length()>1.4:
				actor.go(p,life.pace*.42)
				break

# ---------------------------------------------------------------------------
# 쥐와 햄스터: 자리를 잡고 서서 먹이를 던지고, 몇 번 던지면 옆으로 옮긴다
# ---------------------------------------------------------------------------
func _throw(row: Dictionary, delta: float) -> void:
	var actor: Node3D = row.actor
	row.wait -= delta
	if row.state=="walk":
		if actor.moving():
			return
		row.state = "stay"
		row.base = actor.position
	if row.state=="stay":
		if row.wait<=.62:
			row.state = "stand"
			row.t = 0.
			actor.stand(true)
			_take_food(row)
		elif row.wait>.7 and (row.left<=0 or actor.position.distance_to(player)>FAR):
			_move_on(row)
		else:
			actor.rest(delta)
		return
	# 서 있는 동안: 먹이를 들고 있다가 몸을 젖혀 던진다.
	actor.face(row.target,delta,9.)
	if row.swing>=0.:
		return
	if not row.ctx.is_empty():
		if row.wait<=.16 and row.t>=.46:
			row.swing = 0.
	elif row.again>0.:                    # 주머니 속 치즈: 이어서 하나 더
		row.again -= delta
		if row.again<=0.:
			_take_food(row)
			row.wait = 0.
	elif GameState.worker_interval(row.id)<1.75 and row.left>0:
		_take_food(row)
	elif row.t>1.35:
		row.state = "stay"
		actor.stand(false)

func _swing(row: Dictionary, delta: float) -> void:
	if row.swing<0.:
		return
	var before: float = row.swing
	row.swing += delta/.42
	var u: float = row.swing
	var actor: Node3D = row.actor
	actor.swing(.30*sin(PI*clampf(u/.42,0.,1.))-.52*sin(PI*clampf((u-.36)/.64,0.,1.)) if u<1. else 0.)
	if before<.46 and u>=.46 and not row.ctx.is_empty():
		row.held.hide()
		swarm.launch_helper(row.ctx,row.held.global_position,row.target)
		row.ctx = {}
		row.left -= 1
		row.wait = GameState.worker_interval(row.id)
		row.again = .12 if GameState.worker_throws_twice() else 0.
		row.t = .62
		var far := actor.position.distance_to(player)
		if far<9.:
			Sfx.cue("rat_toss", -15. - far, Sfx.vary(), 85)
	if u>=1.:
		row.swing = -1.

## 앞발에 먹이를 들고 던질 곳을 고른다.
func _take_food(row: Dictionary) -> void:
	row.ctx = GameState.worker_throw(row.id)
	if row.ctx.is_empty():
		return
	row.target = _throw_spot(row.actor.position)
	var held: MeshInstance3D = row.held
	var food: Dictionary = row.ctx.bait_def
	if food.id=="snack_shrimp" or PrepBait.BREADS.has(food.id):
		PrepBait.apply(held,food.id,true)
	else:
		Bait.apply(held,food.id,true)
	var bounds := held.mesh.get_aabb().size
	var big := maxf(bounds.x,maxf(bounds.y,bounds.z))
	held.scale = Vector3.ONE*(row.actor.tall*(.80 if int(food.size)<3 else 1.1)/maxf(.01,big))
	held.position = row.actor.hand()
	held.rotation = Vector3(.3,.4,0)
	held.show()

## 사람 쪽으로 던지되, 비둘기가 발밑에 몰려 화면을 가리지 않게 조금 떨어뜨린다.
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
			if actor.go(Vector3(p.x,0,p.z),float(LIVES[row.id].pace)*(1.7 if center==player else 1.)):
				row.state = "walk"
			return

# ---------------------------------------------------------------------------
# 고양이와 개: 동전을 하나씩 물어 오고, 다 주우면 사람 곁에서 쉰다
# ---------------------------------------------------------------------------
func _fetch(row: Dictionary, delta: float) -> void:
	var actor: Node3D = row.actor
	match row.state:
		"fetch":
			var c: Dictionary = row.coin
			if c.is_empty() or swarm.coins.items.find(c)<0 or c.state!="rest":
				row.coin = {}
				row.state = "stay"
				row.t = .3
				actor.halt()
				return
			var gap := Vector2(actor.position.x-c.end.x,actor.position.z-c.end.z).length()
			if gap<actor.girth or not actor.moving():
				if gap>1.2:            # 길이 막힌 동전은 놓아준다
					c.claim = "길 없음"
					row.coin = {}
					row.state = "stay"
					return
				actor.halt()
				actor.munch()
				row.state = "bite"
				row.t = 0.
		"bite":
			actor.face(row.coin.end if not row.coin.is_empty() else player,delta,12.)
			if row.t>=.17 and not row.coin.is_empty():
				var c: Dictionary = row.coin
				row.coin = {}
				var at: Vector3 = c.end
				var reach := .5+.16*GameState.worker_level(row.id)
				swarm.coins.take(c,true)
				for other: Dictionary in swarm.coins.items.duplicate():
					if other.state=="rest" and other.end.distance_to(at)<reach:
						swarm.coins.take(other,true)
				fx.stars(at+Vector3.UP*.35,4,Color("#ffe16a"),.9)
				if actor.position.distance_to(player)<9.:
					if row.id == "cat":
						Sfx.cue("animal_cat_meow", -16., 1., 3200)
			if row.t>=.42:
				row.state = "stay"
				row.t = .5
		_:
			if row.t>=.5:
				var c: Dictionary = swarm.coins.pick_for(row.id,actor.position)
				if not c.is_empty():
					var pace := minf(9.5,float(LIVES[row.id].pace)*GameState.fetch_speed(row.id))
					row.coin = c
					row.state = "fetch"
					if not actor.go(c.end,pace):
						actor.leap(c.end,pace)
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
		if p.distance_to(player)>1.8 and actor.go(p,float(LIVES[row.id].pace)*.8):
			return
	actor.rest(delta)

# ---------------------------------------------------------------------------
# 다른 것들이 묻는 것
# ---------------------------------------------------------------------------
## 비둘기가 비켜 줄 자리
func room() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for id: String in rows:
		var p: Vector3 = rows[id].actor.position
		if p.y<1.2:                   # 인사하는 동료 앞은 넓게 비운다. 작은 동물이 새들에 가리지 않는다
			out.append(Vector4(p.x,p.y,p.z,rows[id].actor.girth*1.12+(.62 if rows[id].state=="greet" else .2)))
	return out

## 다른 동물과 겹치지 않게 비켜설 때 쓰는 [모델, 몸 반지름, 움직일 수 있는지]
func bodies() -> Array:
	var out := []
	for id: String in rows:
		var row: Dictionary = rows[id]
		if row.actor.position.y<1.2 and row.state!="peek":
			out.append([row.actor,row.actor.girth,not (LIVES[id].has("solid") and row.state=="stay")])
	return out

func find(from: Vector3, look: Vector3, feet: Vector3) -> Dictionary:
	var best := {}
	for id: String in rows:
		var row: Dictionary = rows[id]
		var actor: Node3D = row.actor
		if row.state in ["peek","come","fly"] or Vector2(actor.position.x-feet.x,actor.position.z-feet.z).length()>2.5:
			continue
		var to: Vector3 = actor.position+Vector3.UP*actor.tall*.55-from
		var miss: float = look.cross(to).length()/(actor.tall*.66+.12)
		if look.dot(to)>0. and miss<1. and miss<best.get("miss",9.):
			var high: bool = actor.position.y>feet.y+1.4          # 가로등 위에는 손이 닿지 않는다
			best = {"miss":miss*.85,"label":IncData.get_companion(id).name+("에게 인사하기" if high else " 쓰다듬기"),"act":pet.bind(id)}
	return best

## 가까이서 쓰다듬기 (보상 없이 반응만)
func pet(id: String) -> void:
	var row: Dictionary = rows[id]
	row.actor.perform()
	row.actor.hop(.2)
	row.play = randf_range(9.,20.)
	fx.hearts(row.actor.top(),5,row.actor.tall)
	Sfx.play_heart()
	if id=="cat":
		Sfx.play_purr()
	else:
		_call(row,true)
