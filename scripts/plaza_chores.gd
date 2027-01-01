extends RefCounted
## 동물 동료가 대신 해 주는 일 다섯 가지 (v6.0 순수 도우미). 배수는 올려 주지 않고, 귀찮은 일을 눈앞에서 진짜로 한다.
##   search  맡은 곳으로 가서 뒤지고 동전을 찾는다              (까마귀 · 까치 · 라쿤 · 너구리 · 수달 · 여우)
##   refill  사람에게서 빵을 받아 맡은 살포기의 빵통에 넣는다   (시궁쥐 · 햄스터 · 다람쥐 · 청솔모)
##   gift    사람 앞으로 와서 먹이나 동전을 준다                (참새 · 갈매기 · 뱁새 · 토끼 · 펭귄)
##   fetch   바닥의 동전을 몇 개씩 머리에 이고 와서 건네준다    (고양이 · 황구)
##   gather  흩어진 동전을 광장 한가운데에 가지런히 모아 둔다   (래서판다)
## 몇 초마다 하는지와 무엇이 나오는지는 GameState가 정한다. 휘파람을 불면 하던 일을 놓고 달려온다.

const Ground = preload("res://scripts/plaza_ground.gd")
const Money = preload("res://scripts/coin_mesh.gd")
const DIG := 1.7                  # 뒤지는 시간
const REACH := 22.0               # 이보다 먼 곳은 뒤지러 가지 않는다
const PILE := Vector3(0,0,.6)     # 래서판다가 동전을 모아 두는 광장 한가운데
const PILE_MOST := 19
const GATHER_EVERY := 24.0
const GATHER_FROM := 4            # 이만큼 흩어져 있으면 모으러 나선다
const CARRY := {"cat":5,"dog":8,"red_panda":8}
const HURRY := {"cat":1.35,"dog":1.75,"red_panda":1.5}
## 뒤질 때의 몸짓 (companion_action.gd에 있는 동작). 없는 동물은 부리로 쫀다.
const SNIFF := {"raccoon":"wash","raccoon_dog":"trail","otter":"polish","fox":"trail"}

var crew: Node3D                  # plaza_companions.gd
var places := {}                  # 뒤질 곳의 종류 → 자리들
var _pile := 0

func setup(friends: Node3D) -> void:
	crew = friends

func learn(spots: Array[Dictionary]) -> void:
	places.clear()
	for spot in spots:
		if absf(spot.at.x)<15.:
			if not places.has(spot.kind):
				places[spot.kind] = []
			places[spot.kind].append(spot)

static func job_of(id: String) -> String:
	var kind: String = IncData.get_companion(id).kind
	if IncData.SEARCHES.has(kind):
		return "search"
	if IncData.machine_of(id)!="":
		return "refill"
	if kind.begins_with("gift_"):
		return "gift"
	if kind.begins_with("deliver_"):
		return "fetch"
	return "gather" if kind=="coin_gather_pile" else ""

## 처음 와서 첫 일을 하기까지. 온 보람이 바로 보이게 짧게 둔다.
static func first_wait(job: String) -> float:
	return {"search":randf_range(2.,4.),"gift":randf_range(5.,8.),"refill":1.5,"fetch":.5,"gather":2.}.get(job,0.)

## 할 일이 있는지 보고 나선다. 쉬고 있거나 집으로 돌아가는 동료만 부른다.
func seek(row: Dictionary, delta: float) -> void:
	if row.job=="":
		return
	row.due -= delta
	if row.due>0. or row.actor.flying():
		return
	var task := {}
	match String(row.job):
		"search": task = _find_place(row)
		"refill":
			var id := IncData.machine_of(row.id)
			if GameState.errand_ready(id) and crew.feeders and crew.feeders.at_work(id):
				task = {"machine":id,"step":"ask"}
		"gift": task = {"step":"go"}
		"fetch":
			var c := _next_coin(row)
			if not c.is_empty():
				task = {"coin":c,"step":"go"}
		"gather":
			row.due = 2.
			if crew.swarm.coins.scattered(GameState.pick_radius()+.6)>=GATHER_FROM:
				var c := _next_coin(row)
				if not c.is_empty():
					row.due = GATHER_EVERY/GameState.helper_pace()
					task = {"coin":c,"step":"go"}
	if task.is_empty():
		return
	task.t = 0.
	row.task = task
	row.state = "work"
	if row.job in ["search","gift"]:
		row.due = maxf(row.due,-1.)+GameState.helper_interval(row.id)
	_set_out(row)

## 휘파람 소리에 하던 일을 놓는다. 이고 있던 동전은 사람에게 와서 준다.
func drop(row: Dictionary) -> void:
	if row.state!="work":
		return
	var task: Dictionary = row.task
	if task.has("coin") and not task.coin.is_empty() and task.coin.state=="rest":
		task.coin.claim = ""
	if task.has("machine"):
		GameState.cancel_errand(task.machine)
		row.actor.swing(0.)
	row.held.hide()
	row.actor.stand(false)
	row.task = {}
	row.due = minf(row.due,randf_range(1.,2.5))

func _done(row: Dictionary) -> void:
	row.held.hide()
	row.task = {}
	crew.part(row)

func _pace(row: Dictionary) -> float:
	return minf(9.5,float(crew.LIVES[row.id].pace)*float(HURRY.get(row.id,1.25)))

func _set_out(row: Dictionary) -> void:
	var task: Dictionary = row.task
	match String(row.job):
		"search": crew.head(row,task.stand,_pace(row))
		"fetch","gather": _run_to(row,task.coin.end)
		"refill": row.replan = 0.
		"gift": _show_gift(row)

func _run_to(row: Dictionary, to: Vector3) -> void:
	if not row.actor.go(to,_pace(row)):
		row.actor.leap(to,_pace(row))

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

## ---------------------------------------------------------------------------
## 한 프레임
## ---------------------------------------------------------------------------
func work(row: Dictionary, delta: float) -> void:
	row.due -= delta if row.job in ["search","gift"] else 0.
	row.task.t += delta
	match String(row.job):
		"search": _search(row,delta)
		"refill": _refill(row,delta)
		"gift": _gift(row,delta)
		_: _fetch(row,delta)

# --- 뒤지기 -------------------------------------------------------------------
func _find_place(row: Dictionary) -> Dictionary:
	var best := {}
	var score := INF
	for kind: String in IncData.SEARCHES[IncData.get_companion(row.id).kind]:
		for spot: Dictionary in places.get(kind,[]):
			var d := _flat(spot.at,row.actor.position)
			var s := d+randf()*6.+(30. if is_same(spot,row.last) else 0.)      # 가까운 데부터, 같은 곳만 뒤지지는 않는다
			if d<REACH and s<score:
				score = s
				best = spot
	if best.is_empty():
		return {}
	row.last = best
	return {"spot":best,"stand":_beside(row,best),"step":"go"}

## 뒤질 때 설 자리. 분수대는 둘레 어디든, 나머지는 앞쪽.
func _beside(row: Dictionary, spot: Dictionary) -> Vector3:
	if spot.kind!="fountain":
		return Ground.nearest(spot.stand,.12)
	var out := Vector3(row.actor.position.x-spot.at.x,0,row.actor.position.z-spot.at.z).normalized().rotated(Vector3.UP,randf_range(-.7,.7))
	return Ground.nearest(spot.at+out*(1.70+row.actor.girth*.4),.12)

func _search(row: Dictionary, delta: float) -> void:
	var task: Dictionary = row.task
	var actor: Node3D = row.actor
	var spot: Dictionary = task.spot
	if task.step=="go":
		if actor.moving() and task.t<16.:
			return
		task.step = "dig"
		task.t = 0.
		actor.halt()
		actor.gesture(SNIFF.get(row.id,""))
		return
	actor.face(spot.aim,delta,9.)
	var before: float = task.t-delta
	for beat: float in [.18,.72,1.18]:
		if before<beat and task.t>=beat:
			if not SNIFF.has(row.id):
				actor.munch()
			crew.spots.rustle(spot,.3 if beat<.5 else .18)
			if beat<.5 and _flat(actor.position,crew.player)<9.:
				Sfx.cue("rummage_bush",-20.,1.05 if spot.kind=="bush_cluster" else 1.4,160)
	if before<DIG*.86 and task.t>=DIG*.86:
		var value := GameState.helper_find()
		var at := actor.position.lerp(spot.aim,.35)+Vector3.UP*.12
		at.y = maxf(actor.position.y+.2,minf(at.y,actor.position.y+.75))
		crew.found(value,at)
		actor.hop(.3)
	if task.t>=DIG+.35:
		_done(row)

# --- 빵통 채우기 --------------------------------------------------------------
func _refill(row: Dictionary, delta: float) -> void:
	var task: Dictionary = row.task
	var actor: Node3D = row.actor
	if not crew.feeders.at_work(task.machine):
		GameState.cancel_errand(task.machine)
		_done(row)
		return
	match String(task.step):
		"ask":                         # 사람에게 달려가 빵을 받는다. 가방의 수가 그만큼 준다
			row.replan -= delta
			if _flat(actor.position,crew.player)<1.7+actor.girth or task.t>12.:
				actor.halt()
				if GameState.pack_errand(task.machine)==0:         # 그사이 빵이 떨어졌거나 손으로 다 채웠다
					_done(row)
					row.due = 1.5
					return
				actor.hop(.24)
				crew.hold(row,GameState.errand_food(task.machine))
				task.step = "pick"
				task.t = 0.
			elif row.replan<=0.:
				row.replan = .4
				_run_to(row,crew.meet(row,1.4))
		"pick":
			actor.face(crew.player,delta,9.)
			if task.t>.4:
				task.step = "go"
				task.t = 0.
				task.stand = crew.feeders.beside(task.machine,actor.position,actor.girth)
				_run_to(row,task.stand)
		"go":
			if not actor.moving() or task.t>12.:
				actor.halt()
				actor.stand(true)
				task.step = "load"
				task.t = 0.
				task.n = 0
		"load":                        # 세 번에 나눠 던져 넣는다
			actor.face(crew.feeders.mouth(task.machine),delta,9.)
			var u := fmod(task.t,.46)/.46
			actor.swing(.26*sin(PI*clampf(u/.4,0.,1.))-.46*sin(PI*clampf((u-.34)/.66,0.,1.)))
			row.held.visible = task.n<3
			if task.t>=.46*task.n+.20 and task.n<3:
				task.n += 1
				var food := GameState.errand_food(task.machine)
				if food!="":
					crew.feeders.catch_food(task.machine,food,actor.carrier.to_global(actor.hand()),0.,_deliver.bind(task.machine) if task.n==3 else Callable())
			if task.t>=1.75:
				actor.swing(0.)
				actor.stand(false)
				actor.hop(.2)
				_done(row)

func _deliver(id: String) -> void:
	GameState.deliver_errand(id)
	crew.feeders._filled(id)

# --- 선물 ---------------------------------------------------------------------
func _show_gift(row: Dictionary) -> void:
	if IncData.get_companion(row.id).kind.begins_with("gift_coin"):
		row.held.mesh = Money.mesh("coin500")
		row.held.scale = Vector3.ONE*clampf(row.actor.tall*1.3,.5,.9)
		row.held.rotation = Vector3.ZERO
		row.held.show()
	else:
		crew.hold(row,GameState.selected_bait)
	row.replan = 0.

func _gift(row: Dictionary, delta: float) -> void:
	var task: Dictionary = row.task
	var actor: Node3D = row.actor
	var gap := _flat(actor.position,crew.player)
	match String(task.step):
		"go":
			row.replan -= delta
			if gap<2.5 and actor.position.y<crew.player.y+.6 or task.t>14.:
				if not actor.flying():
					actor.halt()
					task.step = "give"
					task.t = 0.
					actor.hop(.3)
			elif row.replan<=0. and not actor.flying():
				row.replan = .6
				var to: Vector3 = crew.meet(row,2.1)
				if _flat(actor.position,to)>.35:
					crew.head(row,to,maxf(_pace(row),3.2 if gap>5. else 0.))
				else:
					task.t = 99.
		"give":
			actor.face(crew.player,delta,10.)
			if task.t-delta<.42 and task.t>=.42:
				row.held.hide()
				crew.give(row)
			if task.t>1.5:
				_done(row)

# --- 동전 나르기 --------------------------------------------------------------
func _next_coin(row: Dictionary) -> Dictionary:
	var coins: Node3D = crew.swarm.coins
	var near := GameState.pick_radius()+.4
	match String(row.id):
		"cat": return coins.pick_for("cat",row.actor.position,near,IncData.DELIVER_MID)
		"dog":                         # 먼 것부터, 없으면 가까운 것도
			var c: Dictionary = coins.pick_for("dog",row.actor.position,IncData.DELIVER_MID)
			return c if not c.is_empty() else coins.pick_for("dog",row.actor.position,near)
	return coins.pick_for(row.id,row.actor.position,near,INF,false)

func _fetch(row: Dictionary, delta: float) -> void:
	var task: Dictionary = row.task
	var actor: Node3D = row.actor
	match String(task.step):
		"go":
			var c: Dictionary = task.coin
			if c.is_empty() or c.state!="rest" or crew.swarm.coins.items.find(c)<0:
				_look_for_more(row)        # 그사이 사람이 주웠다
				return
			var gap := _flat(actor.position,c.end)
			if gap>=actor.girth and actor.moving() and task.t<14.:
				return
			if gap>1.2:                    # 길이 막힌 동전은 놓아준다
				c.claim = "길 없음"
				_look_for_more(row)
				return
			actor.halt()
			actor.munch()
			task.step = "bite"
			task.t = 0.
		"bite":
			actor.face(task.coin.end,delta,12.)
			if task.t-delta<.15 and task.t>=.15:
				_lift(row,task.coin)
				for other: Dictionary in crew.swarm.coins.items:
					if other.state=="rest" and other.claim=="" and _flat(other.end,task.coin.end)<.75 and row.bag.size()<int(CARRY[row.id]):
						_lift(row,other)
			if task.t>=.36:
				_look_for_more(row)
		"bring":
			row.replan -= delta
			if row.job=="gather":
				if not actor.moving() or _flat(actor.position,PILE)<.9 or task.t>14.:
					_tidy_up(row)
				return
			if _flat(actor.position,crew.player)<1.9+actor.girth or task.t>14.:
				deliver(row)
				task.step = "rest"
				task.t = 0.
				actor.halt()
			elif row.replan<=0.:
				row.replan = .35
				_run_to(row,crew.meet(row,1.6))
		"rest":
			actor.face(crew.player,delta,9.)
			if task.t>.7:
				_done(row)
				row.due = .4

func _lift(row: Dictionary, c: Dictionary) -> void:
	c.claim = row.id
	crew.swarm.coins.carry(c,row.actor,row.bag.size())
	row.bag.append(c)

func _look_for_more(row: Dictionary) -> void:
	var task: Dictionary = row.task
	var c := _next_coin(row) if row.bag.size()<int(CARRY[row.id]) else {}
	if not c.is_empty() and (row.bag.is_empty() or _flat(c.end,row.actor.position)<(9. if row.job=="gather" else 5.)):
		task.coin = c
		task.step = "go"
		task.t = 0.
		_run_to(row,c.end)
		return
	if not c.is_empty():
		c.claim = ""
	task.coin = {}
	if row.bag.is_empty():
		_done(row)
		return
	task.step = "bring"
	task.t = 0.
	row.replan = 0.
	if row.job=="gather":
		_run_to(row,Ground.nearest(PILE+Vector3(.2,0,.85),.2))

## 이고 온 동전을 사람에게 건넨다.
func deliver(row: Dictionary) -> void:
	if row.bag.is_empty():
		return
	crew.swarm.coins.hand_in(row.bag)
	row.bag = []
	row.actor.hop(.22)
	crew.fx.hearts(row.actor.top(),2,row.actor.tall)
	if row.id=="cat" and _flat(row.actor.position,crew.player)<9.:
		Sfx.cue("animal_cat_meow",-16.,1.,3200)

## 동전을 한가운데에 동그랗게 내려놓는다: 가운데 하나, 둘레에 여섯, 그 둘레에 열둘.
func _tidy_up(row: Dictionary) -> void:
	for i in row.bag.size():
		var k := _pile%PILE_MOST
		_pile += 1
		var ring := 0 if k==0 else 1 if k<7 else 2
		var a := 0. if k==0 else TAU*((k-1)/6. if ring==1 else (k-7)/12.)
		crew.swarm.coins.put_down(row.bag[i],Ground.nearest(PILE+Vector3(cos(a),0,sin(a))*.36*ring,.05),.09*i)
	row.bag = []
	row.actor.halt()
	row.actor.perform()
	crew.fx.stars(Ground.nearest(PILE,.05)+Vector3.UP*.5,8,Color("#ffe16a"),1.4)
	_done(row)

## 모아 둔 동전이 있는지. 비둘기가 그 위에 올라서지 않게 비워 둔다.
func pile_room() -> Array[Vector4]:
	for c: Dictionary in crew.swarm.coins.items:
		if c.has("tidy") and _flat(c.end,PILE)<1.2:
			return [Vector4(PILE.x,Ground.height(PILE.x,PILE.z),PILE.z,.95)]
	return []
