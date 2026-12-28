extends Node3D
## 광장에 세우는 자동 살포기 4종 (ADR-049).
## 사면 정해진 자리에 쿵 내려앉고, GameState.dispenser_fired가 울릴 때마다 저마다의 방식으로 먹이를 뿌린다.
## 몇 마리가 모이고 얼마가 떨어지는지는 첫 조각이 바닥에 닿을 때 GameState.resolve_throw()가 정한다.
## 빵통에 든 먹이를 쓴다. 비면 축 처져 멈추고 "충전 필요 [E]"를 띄운다. 가까이 가서 E로 가방의 먹이를 붓거나,
## 맡은 동물(쥐 · 햄스터 · 다람쥐 · 청솔모)이 와 있으면 알아서 채워 준다. 그 동물은 손으로 몇 번 채워 줘야 찾아온다. 머리 위 막대가 남은 빵이다.
## 스킬 개조를 골랐으면 네 대가 모두 달라진다. 오버클럭: 덜덜 떨며 연기와 불꽃을 뿜는다. 알뜰 압축: 꾹 눌린 작은 빵이 나가고
## 떨어진 자리에서 새싹이 반짝인다. 완전 자동화: 머리 위의 초록 등이 깜빡이며 바쁘게 돈다.

signal landed(id: String)          # 새 살포기가 바닥에 닿았다

const Gear = preload("res://scripts/gear_models.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const Shadow = preload("res://scripts/soft_shadow.gd")
const NOWHERE := Vector3(0,-99,0)

## at 놓이는 자리 · front 앞이 보는 쪽 · block 발로 막는 (가로, 세로) 절반 · round 둥근 받침의 반지름
## crowd 한 번 뿌릴 때 달려오는 새. 사람이 먹이를 던지면 여기서 먹던 새도 그쪽으로 달려간다 (plaza_flock).
const SLOTS := {
	"auto_01_sprinkler": {"at":Vector3(-2.3,0,2.4),"front":Vector3(0,0,7.4),"block":Vector2(.28,.28),"round":.28,"shade":Vector2(.86,.86),"crowd":8},
	"auto_02_catapult": {"at":Vector3(4.0,0,-1.5),"front":Vector3(.6,0,-3.8),"block":Vector2(.45,.60),"round":0.,"shade":Vector2(1.3,1.6),"crowd":7},
	"auto_03_feeder_booth": {"at":Vector3(-3.0,0,-4.0),"front":Vector3(-.6,0,4.),"block":Vector2(.54,.54),"round":0.,"shade":Vector2(1.5,1.4),"crowd":6},
	"auto_04_bread_turret": {"at":Vector3(2.7,0,-4.6),"front":Vector3(0,0,7.4),"block":Vector2(.42,.42),"round":.42,"shade":Vector2(1.3,1.3),"crowd":4},
}
const FALL := .52                 # 하늘에서 떨어지는 시간
const DROP := 7.5                 # 떨어지기 시작하는 높이
const CLEAR := 1.9                # 사람이 이보다 가까이 서 있으면 비켜설 때까지 기다린다
const KEEP := 1.5                 # 먹이는 사람에게서 이만큼 떨어진 데 놓인다
const GROW := .016                # 한 단계에 커지는 몸집
const THROWN := -deg_to_rad(58.)  # 투석기 팔이 다 넘어간 각도
const CUP := Vector3(-.025,.52,.63)       # 투석기 바가지 (팔의 축에서)
const CHUTE := Vector3(0,.33,-.50)        # 배급기 서랍
const MUZZLE := Vector3(.15,.50,-.76)     # 포탑의 포구 (포탑의 축에서)
const CRUMB_COLORS := [Color("#e9a63c"),Color("#ffd98a")]
const HUNGRY := "충전 필요 [E]"
const FEED_REACH := 2.9           # 이만큼 가까이 가면 빵통을 채울 수 있다
const POUR := 1.15                # 부은 빵이 빵통에 다 들어가고 별이 튀기까지
const RELEASE := {"spin_4way":0.,"arc_lob":.15,"chute_pour":.08,"turret_360":0.}
const LONG := {"spin_4way":0.,"arc_lob":2.12,"chute_pour":.82,"turret_360":.42}      # 한 번 뿌리는 동작의 길이. 더 자주 뿌리면 그만큼 빨리 움직인다
const GAUGE := Vector2(.66,.13)   # 빵통 게이지의 크기(m)
const GAUGE_UP := .24             # 기계 머리에서 게이지까지
const LID := .66                  # 화면 한가운데에서 위쪽 끝까지의 이만큼까지만 쓴다. 그 위는 마릿수 막대와 피버 표시의 자리다
const SIGN := Vector4(0,.545,.135,.125)   # 배급기 앞면의 식빵 간판 (가운데와 절반 크기)
const SMOKE := [Color("#5f5a63"),Color("#8c8690"),Color("#b9b2b6")]
const LEAFY := Color("#6fd44f")
## 완전 자동화의 초록 등이 붙는 자리 (기계의 키에 견준 높이와 옆으로 비낀 만큼)
const LAMP_AT := {"auto_01_sprinkler":Vector3(0,.98,0),"auto_02_catapult":Vector3(.25,.785,-.15),"auto_03_feeder_booth":Vector3(.33,.95,-.20),"auto_04_bread_turret":Vector3(0,.93,0)}
const SCAN := .48                 # 포탑이 쉴 때 광장을 훑어 도는 빠르기(rad/s)

var swarm: SwarmSim
var fx: Node3D
var player := NOWHERE
var resting := false:             # 엔딩 장면 동안에는 쉰다. 머리 위의 말과 게이지도 감춘다
	set(on):
		resting = on
		GameState.machines_rest = on
		if on:
			for id: String in rows:
				rows[id].cry.hide()
				rows[id].gauge.hide()
var rows := {}                    # 이름 → {root, model, move, state, t, ...}
var _news: Array[String] = []     # 폰을 닫으면 놓거나 키울 살포기
var _gap := 0.

func setup(sim: SwarmSim, effects: Node3D) -> void:
	swarm = sim
	fx = effects
	GameState.dispenser_grew.connect(_on_grew)
	GameState.dispenser_fired.connect(_on_fired)
	GameState.mod_picked.connect(func(id: String) -> void:
		if IncData.get_mod(id).group=="dispenser":
			for row: Dictionary in rows.values():
				_jolt(row,.24)
				fx.stars(row.root.position+Vector3.UP*float(row.def.tall)*.9,8))

## 저장해 둔 살포기를 말없이 제자리에 놓는다. 바닥 지도를 처음으로 되돌린 다음에 부른다.
func settle() -> void:
	for id: String in rows:
		rows[id].root.queue_free()
	rows.clear()
	_news.clear()
	resting = false
	for id: String in GameState.dispensers:
		_stand(id)
		_block(id)

func _on_grew(id: String, _level: int) -> void:
	if not GameState.title_active and not _news.has(id):
		_news.append(id)

## 폰을 닫고 광장을 보고 있을 때 하나씩 보여 준다: 처음 산 것은 하늘에서 떨어지고, 키운 것은 폴짝 뛰며 커진다.
func welcome(delta: float) -> void:
	_gap -= delta
	if _news.is_empty() or _gap>0.:
		return
	var id := _news[0]
	if rows.has(id):
		_news.pop_front()
		_gap = .25
		_grow(rows[id])
	elif _far(SLOTS[id].at,player)>CLEAR:
		_news.pop_front()
		_gap = FALL+.4
		var row := _stand(id)
		row.state = "fall"
		row.t = 0.
		row.gauge.hide()                  # 빵통 막대는 내려앉은 뒤에 뜬다
		Sfx.cue("stinger_whoosh",-15.)

static func _far(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

static func size_at(level: int) -> float:
	return 1.+GROW*(level-1)

func _stand(id: String) -> Dictionary:
	var slot: Dictionary = SLOTS[id]
	var def := IncData.get_dispenser(id)
	var root := Node3D.new()
	root.name = id
	root.position = Vector3(slot.at.x,Ground.height(slot.at.x,slot.at.z),slot.at.z)
	var to: Vector3 = slot.front-slot.at
	root.rotation.y = atan2(-to.x,-to.z)          # 모델의 앞은 −Z
	root.scale = Vector3.ONE*size_at(GameState.dispenser_level(id))
	add_child(root)
	var model := Gear.make(def.model)
	root.add_child(model)
	var row := {"id":id,"def":def,"slot":slot,"root":root,"model":model,"move":model.find_child("Move",true,false),
		"shade":Shadow.add(root,slot.shade,Vector3.ZERO,.46),"state":"work","t":randf_range(.4,1.),"ctx":{},
		"turn":0.,"aim":0.,"jolt":0.,"beat":9.,"clock":randf()*9.,"spin":0.,"burst":2,"rest":Vector3.ZERO,"shapes":_shapes(model),"load":[],"food":"","meals":[],"tired":0.,
		"cry":_cry(root,def.tall),"gauge":_gauge(root,def.tall),"level":_level(id),"was":0.,"batch":1,"eyed":false,"pace":1.}
	if row.move!=null:
		row.rest = row.move.position
	match String(def.pattern):
		"arc_lob":
			_fill_cup(row)
		"chute_pour":
			_paint(row).set_shader_parameter("lamp",SIGN)
	rows[id] = row
	return row

func _paint(row: Dictionary) -> ShaderMaterial:
	return (row.model.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).material_override

## 빵통이 비었을 때 머리 위에 뜨는 말
func _cry(root: Node3D, tall: float) -> Label3D:
	var words := Label3D.new()
	words.text = HUNGRY
	words.font = preload("res://assets/fonts/BlackHanSans-Regular.ttf")
	words.font_size = 48
	words.outline_size = 16
	words.modulate = Color("#ffd23b")
	words.outline_modulate = Color("#1a1a20")
	words.pixel_size = .0042
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.position.y = tall+.34
	words.hide()
	root.add_child(words)
	return words

## 머리 위의 빵통 게이지: 남은 빵만큼 찬 막대
func _gauge(root: Node3D, tall: float) -> MeshInstance3D:
	var bar := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = GAUGE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/hopper_gauge.gdshader")
	paint.render_priority = 3
	quad.material = paint
	bar.mesh = quad
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.position.y = tall+GAUGE_UP
	root.add_child(bar)
	return bar

func _shapes(model: Node3D) -> Dictionary:
	var out := {}
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for i in part.get_blend_shape_count():
			out[String((part.mesh as ArrayMesh).get_blend_shape_name(i))] = [part,i]
	return out

func _bend(row: Dictionary, shape: String, amount: float) -> void:
	if row.shapes.has(shape):
		(row.shapes[shape][0] as MeshInstance3D).set_blend_shape_value(row.shapes[shape][1],amount)

func _block(id: String) -> void:
	var slot: Dictionary = SLOTS[id]
	Ground.block_box(slot.at,slot.block*size_at(int(IncData.get_dispenser(id).max)),rows[id].root.rotation.y,slot.round)

# ---------------------------------------------------------------------------
# 놓기와 키우기
# ---------------------------------------------------------------------------
func _land(row: Dictionary) -> void:
	var at: Vector3 = row.root.position
	row.state = "work"
	row.t = .9
	row.model.position = Vector3.ZERO
	row.shade.scale = Vector3.ONE
	_jolt(row,.36)
	_block(row.id)
	var reach: float = row.slot.block.length()+.35
	for c: Dictionary in swarm.coins.items:            # 깔릴 뻔한 동전은 옆으로 튀어 나온다
		if c.state=="rest" and _far(c.end,at)<reach:
			c.from = c.end
			c.end = Ground.nearest(at+Vector3(c.end.x-at.x,0,c.end.z-at.z).normalized()*(reach+.25),.22)
			c.state = "pop"
			c.t = 0.
	swarm.flock.startle(at,2.3)
	fx.puffs(at+Vector3.UP*.12,16)
	fx.puffs(at+Vector3.UP*.3,9,Color("#fff6e2"))
	fx.ring(at+Vector3.UP*.05,2.1,.55,Color("#fff1c9"))
	fx.stars(at+Vector3.UP*float(row.def.tall),12,Color("#ffe16a"),2.4)
	Sfx.play_stinger_stamp(true)
	landed.emit(row.id)

func _grow(row: Dictionary) -> void:
	var level := GameState.dispenser_level(row.id)
	create_tween().tween_property(row.root,"scale",Vector3.ONE*size_at(level),.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_jolt(row,.24)
	fx.stars(row.root.position+Vector3.UP*float(row.def.tall)*.8,10)
	fx.puffs(row.root.position+Vector3.UP*.1,6)
	if _far(player,row.root.position)<10.:
		Sfx.play_stinger_stamp()

func _jolt(row: Dictionary, amount: float) -> void:
	row.jolt = amount
	row.beat = 0.

# ---------------------------------------------------------------------------
# 빵통 채우기
# ---------------------------------------------------------------------------
## 서 있고 쉬지 않는 살포기인지
func at_work(id: String) -> bool:
	return not resting and rows.has(id) and rows[id].state=="work"

## 빵을 넣는 곳. 투석기는 바가지 아래 몸통, 나머지는 지붕의 깔때기.
func mouth(id: String) -> Vector3:
	var row: Dictionary = rows[id]
	return row.root.to_global(Vector3(0,float(row.def.tall)*(.62 if row.def.pattern=="arc_lob" else .92),0))

## 동물이 옆에 와서 설 자리: 먹이가 쏟아지는 앞쪽은 비켜서, 오는 쪽에서 가까운 데
func beside(id: String, from: Vector3, girth: float) -> Vector3:
	var row: Dictionary = rows[id]
	var r: float = row.slot.block.length()*size_at(GameState.dispenser_level(id))+girth+.14
	var best: Vector3 = row.root.position
	var near := INF
	for a: float in [PI*.5,PI*.72,PI,-PI*.72,-PI*.5]:
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP,row.root.rotation.y+a)
		var p: Vector3 = row.root.position+way*r
		if not Ground.clear(p.x,p.z,.12):
			continue
		p.y = Ground.height(p.x,p.z)
		if p.distance_to(from)<near:
			near = p.distance_to(from)
			best = p
	return best if near<INF else Ground.nearest(best,.2)

## 먹이 하나가 from에서 빵통으로 날아 들어간다. then은 닿는 순간 부른다.
func catch_food(id: String, bait: String, from: Vector3, delay := 0., then := Callable()) -> void:
	if not rows.has(id):
		return
	swarm.toss(bait,from,mouth(id),delay,.36,.42,.17)
	rows[id].meals.append([delay+.36,then])

## 빵통이 찬 정도 (0 ~ 1)
static func _level(id: String) -> float:
	return minf(1.,float(GameState.tank_of(id))/GameState.tank_size(id))

## 사람이 가까이에서 쳐다볼 때: 빈 자리가 있으면 E로 고른 먹이를 붓는다.
func find(eye: Vector3, look: Vector3, feet: Vector3) -> Dictionary:
	var best := {}
	for id: String in rows:
		var row: Dictionary = rows[id]
		row.eyed = false
		if row.state!="work" or not row.meals.is_empty() or GameState.tank_room(id)<maxi(1,GameState.tank_size(id)/10):
			continue
		var tall: float = row.def.tall
		var to: Vector3 = row.root.position+Vector3.UP*tall*.55-eye
		var miss: float = look.cross(to).length()/(tall*.5+.18)
		if _far(row.root.position,feet)>FEED_REACH or look.dot(to)<=0. or miss>1. or miss>=float(best.get("miss",INF)):
			continue
		row.eyed = true
		best = {"miss":miss,"label":"빵통 채우기" if GameState.stock_total()>0 else "넣을 먹이가 없어요","act":feed.bind(id),"key":"E"}
	return best

## 가방의 먹이를 들어가는 만큼 와르르 붓는다. 가방은 바로 줄고, 막대는 먹이가 들어가는 대로 차오른다.
func feed(id: String) -> void:
	if not rows.has(id) or not rows[id].meals.is_empty():
		return
	var row: Dictionary = rows[id]
	var bait := GameState.selected_bait
	row.was = row.level
	var n := GameState.fill_tank(id)
	if n==0:
		return
	var loaves := clampi(ceili(n/4.),3,9)
	row.batch = loaves
	for i in loaves:
		catch_food(id,bait,swarm.coins.pocket+Vector3(randf_range(-.12,.12),randf_range(-.04,.06),0),.055*i,_filled.bind(id) if i==loaves-1 else Callable())
	Sfx.play_rummage()

func _filled(id: String) -> void:
	var row: Dictionary = rows[id]
	_jolt(row,.20)
	fx.stars(mouth(id),7)
	if _far(player,row.root.position)<9.:
		Sfx.cue("phone_tab_tap",-12.,1.25)

func _eat(row: Dictionary, delta: float) -> void:
	for meal: Array in row.meals:
		meal[0] -= delta
	while not row.meals.is_empty() and row.meals[0][0]<=0.:
		var then: Callable = row.meals.pop_front()[1]
		_jolt(row,.10)
		fx.puffs(mouth(row.id),2,Color("#ffe9b8"))
		if then.is_valid():
			then.call()

# ---------------------------------------------------------------------------
# 뿌리기
# ---------------------------------------------------------------------------
func _on_fired(id: String, ctx: Dictionary) -> void:
	if not rows.has(id) or rows[id].state!="work":
		GameState.resolve_throw(ctx)               # 보여 줄 살포기가 없어도 빵값은 한다
		return
	var row: Dictionary = rows[id]
	if not row.ctx.is_empty():                 # 화면이 느려 아직 못 쏜 것이 있으면 먼저 내보낸다
		_release(row)
	ctx.crowd = row.slot.crowd
	row.ctx = ctx
	row.t = 0.
	row.pace = maxf(1.,LONG[row.def.pattern]/GameState.dispenser_every(id))
	if RELEASE[row.def.pattern]<=0.:
		_release(row)

func _release(row: Dictionary) -> void:
	var ctx: Dictionary = row.ctx
	row.ctx = {}
	var shots: Array[Dictionary] = []
	for i in int(ctx.pieces):
		shots.append(call("_"+row.def.pattern,row,i))
	if GameState.has_mod("mod_disp_eco"):              # 꾹 눌러 뭉친 작은 빵
		for i in shots.size():
			if shots[i].has("big"):
				shots[i].big *= .70
			if i%2==0:
				shots[i].boom = _sprout
	row.burst = 0
	swarm.spray(ctx,shots)
	var far := _far(player,row.root.position)
	if far<9.:
		var sound: Array = SOUND[row.def.pattern]
		Sfx.cue(sound[0],sound[1]-far*1.2,sound[2]*Sfx.vary(),200)

## 이미 있는 소리를 작게 빌려 쓴다. 살포기 소리가 나오면 여기만 바꾸면 된다.
const SOUND := {"spin_4way":["rat_toss",-22.,1.5],"arc_lob":["rat_toss",-15.,.72],"chute_pour":["rummage_bush",-21.,1.45],"turret_360":["rat_toss",-18.,1.15]}

## 떨어질 자리: 막힌 곳이면 가까운 빈자리, 사람 코앞이면 조금 물러난 자리
func _floor(p: Vector3) -> Vector3:
	var away := Vector3(p.x-player.x,0,p.z-player.z)
	if away.length()<KEEP:
		p = player+(away.normalized() if away.length()>.05 else Vector3.FORWARD)*KEEP
	return Ground.nearest(p,.12)+Vector3.UP*.045

## 스프링클러: 빙글빙글 도는 네 갈래 분사구에서 차례로 튀어 나간다.
func _spin_4way(row: Dictionary, i: int) -> Dictionary:
	var late := .045*i
	var a: float = row.turn+_whirl(0.)*late+PI*.25+PI*.5*i
	var dir: Vector3 = row.root.global_basis.orthonormalized()*Vector3(sin(a),0,cos(a))
	var at: Vector3 = row.root.position
	return {"from":at+(dir*.33+Vector3.UP*.29)*row.root.scale.x,"to":_floor(at+dir.rotated(Vector3.UP,.4)*randf_range(1.15,2.2)),
		"delay":late,"dur":.5,"arc":.55,"small":true}

## 투석기: 바가지에 담긴 것이 높이 포물선을 그린다.
func _arc_lob(row: Dictionary, i: int) -> Dictionary:
	var at: Vector3 = row.root.position
	var ahead: Vector3 = -row.root.global_basis.z.normalized()
	var to := at+ahead.rotated(Vector3.UP,randf_range(-.34,.34))*randf_range(2.5,3.9)
	return {"from":row.move.to_global(CUP)+Vector3(randf_range(-.05,.05),.03*(i%3),randf_range(-.05,.05)),"to":_floor(to),
		"delay":.025*i,"dur":randf_range(.86,.98),"arc":randf_range(1.75,2.2),"big":.19,"small":true}

## 배급기: 서랍이 덜컥 열리며 앞으로 와르르 쏟아진다.
func _chute_pour(row: Dictionary, i: int) -> Dictionary:
	var side := randf_range(-1.,1.)
	return {"from":row.root.to_global(CHUTE+Vector3(side*.16,randf_range(0.,.05),0)),
		"to":_floor(row.root.to_global(Vector3(side*.85,0,-randf_range(1.05,1.95)))),"delay":.05*i,"dur":.36,"arc":.26,"big":.18,"small":true}

## 포탑: 두 포신이 번갈아 펑, 펑. 쏘고 나면 다음 방향으로 돈다.
func _turret_360(row: Dictionary, i: int) -> Dictionary:
	var late := .15*(i%2)+.035*floori(i*.5)
	var from: Vector3 = row.move.to_global(MUZZLE*Vector3(-1. if i%2==0 else 1.,1.,1.))
	var ahead: Vector3 = -row.move.global_basis.z.normalized()
	var d := randf_range(1.9,4.2)
	if i<2:
		fx.spawn(fx.PUFF,from+ahead*.12,ahead*2.6+Vector3.UP*.2,.24,.34,Color("#fff3d2"),{"delay":late,"drag":6.})
		fx.spawn(fx.STAR,from+ahead*.06,ahead*.8,.12,.42,Color("#ffd75a"),{"delay":late,"spin":6.})
	return {"from":from,"to":_floor(from*Vector3(1,0,1)+ahead.rotated(Vector3.UP,randf_range(-.14,.14))*d),"delay":late,"dur":.30+.055*d,"arc":.12+.07*d,"big":.17,"small":true}

# ---------------------------------------------------------------------------
# 움직임
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if GameState.paused or resting:
		return
	for id: String in rows:
		_advance(rows[id],delta)

func _advance(row: Dictionary, delta: float) -> void:
	row.t += delta*row.pace
	row.beat += delta
	if row.state=="fall":
		var u := minf(1.,row.t/FALL)
		row.model.position.y = DROP*(1.-u*u)
		row.model.scale = Vector3(.92,1.14,.92)
		row.shade.scale = Vector3.ONE*lerpf(.35,1.,u)
		if u>=1.:
			_land(row)
		return
	if not row.ctx.is_empty() and row.t>=RELEASE[row.def.pattern]:
		_release(row)
	_eat(row,delta)
	var empty := GameState.tank_of(row.id)<=0
	row.tired = move_toward(row.tired,1. if empty and row.t>.8 else 0.,delta*2.5)
	row.clock += delta
	_show_level(row,empty,delta)
	var awake: float = 1.-row.tired                    # 빵이 떨어지면 떨림도, 훑어보기도, 불빛도 잦아든다
	var a: float = row.jolt*exp(-7.5*row.beat)*cos(23.*row.beat)+.05*row.tired
	match String(row.def.pattern):
		"spin_4way":                                   # 빵가루 병이 달달 떨며 돈다
			row.turn = fmod(row.turn+_whirl(row.t)*lerpf(.15,1.,awake)*delta,TAU)
			var shake: float = awake*(1.+2.2*exp(-3.*row.t))
			row.move.rotation = Vector3(.007*shake*sin(row.clock*53.),row.turn,.007*shake*sin(row.clock*61.+1.))
			row.move.position = row.rest+Vector3(0,.0035*shake*sin(row.clock*47.),0)
			if row.t<.62:
				_shower(row,delta)
		"arc_lob":                                     # 바가지를 까딱거리며 기다리다, 움츠렸다가 탕 튕기며 앞으로 숙는다
			_swing_arm(row)
			a += _squash(row.t)
			row.model.rotation = Vector3(-.13*_bump(row.t,.08,.16,.46)+.05*_bump(row.t,0.,.06,.11),0,.010*awake*sin(row.clock*1.7))
		"chute_pour":                                  # 식빵 간판이 은은하게 깜빡이고, 덜컹하며 서랍이 열린다
			_bend(row,"Open",smoothstep(0.,.09,row.t)*(1.-smoothstep(.62,.80,row.t)))
			row.model.rotation.z = .034*sin(44.*row.t)*exp(-6.*row.t)
			row.model.position.y = .035*absf(sin(24.*row.t))*exp(-7.*row.t)
			_paint(row).set_shader_parameter("glow",awake*(.05+.20*(.5+.5*sin(row.clock*2.4)))+.55*exp(-4.5*row.t)+row.tired*.14*float(sin(row.clock*21.)+sin(row.clock*7.3)>1.1))
		"turret_360":                                  # 천천히 돌며 광장을 훑다가, 쏠 때마다 뒤로 밀린다
			row.spin = move_toward(row.spin,SCAN*awake if row.t>.30 else 0.,delta*1.6)
			row.turn = fmod(row.turn+row.spin*delta,TAU)
			var back: float = _kick(row.t)+_kick(row.t-.15)
			var aim := Basis(Vector3.UP,row.turn)
			row.move.basis = aim*Basis(Vector3.RIGHT,.075*back)
			row.move.position = row.rest+aim*Vector3(0,.006*back,.055*back)
			_bend(row,"KickL",_kick(row.t))
			_bend(row,"KickR",_kick(row.t-.15))
			while row.burst<2 and row.t>=.15*row.burst:
				_burst(row,-1. if row.burst==0 else 1.)
				row.burst += 1
	if GameState.has_mod("mod_disp_overclock"):
		a += _overheat(row,awake,near(row),delta)
	elif GameState.has_mod("mod_disp_idleking"):
		_blink(row,awake)
	row.model.scale = Vector3(1.+a*.5,1.-a,1.+a*.5)

func near(row: Dictionary) -> bool:
	return _far(player,row.root.position)<18.

## 오버클럭 폭주 가동: 쉴 새 없이 덜덜거리고, 꼭대기에서 연기가 오르고 이따금 불꽃이 튄다. 빵이 떨어지면 잦아든다.
func _overheat(row: Dictionary, awake: float, seen: bool, delta: float) -> float:
	row.model.position.x = .009*awake*sin(row.clock*83.)
	row.model.position.z = .007*awake*sin(row.clock*97.+1.)
	row.smoke = float(row.get("smoke",0.))-delta
	row.spit = float(row.get("spit",.5))-delta
	if not seen or awake<.5:
		return 0.
	if row.smoke<=0.:
		row.smoke = randf_range(.13,.22)
		fx.spawn(fx.PUFF,mouth(row.id)+Vector3(randf_range(-.10,.10),.04,randf_range(-.10,.10)),Vector3(randf_range(-.12,.22),randf_range(.7,1.05),randf_range(-.12,.12)),
			randf_range(.9,1.35),randf_range(.22,.38),SMOKE[randi()%3],{"drag":.35,"sway":.35})
	if row.spit<=0.:
		row.spit = randf_range(.35,.85)
		for i in 4:
			var a := randf()*TAU
			fx.spawn(fx.STAR,mouth(row.id),Vector3(cos(a)*randf_range(.5,1.4),randf_range(1.,2.2),sin(a)*randf_range(.5,1.4)),randf_range(.35,.6),randf_range(.06,.11),
				Color("#ff9a2e") if i%2 else Color("#ffe27a"),{"fall":6.,"spin":6.})
	return .020*awake*sin(row.clock*61.)

## 알뜰 압축 배급: 빵이 떨어진 자리에서 새싹이 톡
func _sprout(at: Vector3) -> void:
	fx.spawn(fx.STAR,at+Vector3.UP*.22,Vector3(0,.6,0),.55,.34,LEAFY.lightened(.35),{"spin":3.})
	for way: float in [-1.,1.]:
		fx.spawn(fx.LEAF,at+Vector3(.06*way,.14,0),Vector3(way*randf_range(.35,.7),randf_range(1.5,2.1),randf_range(-.4,.4)),1.1,.30,LEAFY if way>0. else LEAFY.lightened(.2),{"fall":2.6,"drag":1.2,"spin":way*randf_range(2.,5.)})

## 방치형 완전 자동화: 머리 위의 초록 등
func _blink(row: Dictionary, awake: float) -> void:
	if not row.has("lamp"):
		row.lamp = _lamp(row)
	var on: bool = awake>.5 and fposmod(row.clock*1.5,1.)<.55
	(row.lamp[0] as StandardMaterial3D).albedo_color = Color("#4dff7c") if on else Color("#1f6b3a")
	(row.lamp[1] as MeshInstance3D).visible = on

func _lamp(row: Dictionary) -> Array:
	var spot: Vector3 = LAMP_AT[row.id]
	var node := Node3D.new()
	node.position = Vector3(spot.x,float(row.def.tall)*spot.y,spot.z)
	row.root.add_child(node)
	var parts := []
	for size: Array in [[.058,.05,Color("#2c2f38")],[.044,.0,Color("#4dff7c")],[.105,.0,Color(.30,1.,.49,.34)]]:
		var part := MeshInstance3D.new()
		if parts.is_empty():
			var base := CylinderMesh.new()
			base.top_radius = size[0]*.86
			base.bottom_radius = size[0]
			base.height = size[1]
			base.radial_segments = 14
			base.rings = 1
			part.mesh = base
		else:
			var ball := SphereMesh.new()
			ball.radius = size[0]
			ball.height = size[0]*2.
			ball.radial_segments = 14
			ball.rings = 7
			part.mesh = ball
			part.position.y = .045
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = size[2]
		if size[2].a<1.:
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		part.material_override = paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(part)
		parts.append(part)
	return [parts[1].material_override,parts[2]]

## 빵통 게이지. 비면 막대 대신 "충전 필요 [E]"가 까딱인다.
func _show_level(row: Dictionary, empty: bool, delta: float) -> void:
	var near := _far(player,row.root.position)
	var real := _level(row.id)
	if not row.meals.is_empty() and real>row.was:          # 던져 넣은 먹이가 들어가는 대로 차오른다
		real = lerpf(row.was,real,1.-minf(1.,float(row.meals.size())/row.batch))
	row.level = move_toward(row.level,real,delta*(2. if real>row.level else 4.))
	var over := _over(row) if near<5. else -INF
	row.cry.visible = empty and row.tired>.5 and row.meals.is_empty() and near<16. and not row.eyed and over<-.14      # 쳐다보면 조준점 아래의 [E] 안내가 대신한다
	if row.cry.visible:
		row.cry.position.y = float(row.def.tall)+.30+.03*sin(row.clock*3.4)
		row.cry.scale = Vector3.ONE*(1.+.05*absf(sin(row.clock*3.4)))
	row.gauge.visible = not row.cry.visible and near<16.
	if row.gauge.visible:
		var paint: ShaderMaterial = (row.gauge.mesh as QuadMesh).material
		paint.set_shader_parameter("part",row.level)
		paint.set_shader_parameter("show",1.-smoothstep(12.,16.,near))
		var tall: float = row.def.tall
		var down := clampf(over,0.,tall*.5)
		row.gauge.position.y = tall+GAUGE_UP-down
		paint.set_shader_parameter("front",minf(down*4.,.9))

## 키 큰 기계 앞에 바짝 서면 머리 위의 게이지가 화면 위쪽의 마릿수 막대와 겹친다. 겹치지 않으려면 얼마나 내려야 하는지 (0보다 작으면 그대로 둔다)
func _over(row: Dictionary) -> float:
	var camera := get_viewport().get_camera_3d()
	if camera==null:
		return -INF
	var tall: float = row.def.tall
	var at: Vector3 = camera.global_transform.affine_inverse()*row.root.to_global(Vector3.UP*(tall+GAUGE_UP))
	var up: Vector3 = camera.global_basis.inverse()*Vector3.UP
	var lid := tan(deg_to_rad(camera.fov*.5))*LID
	return (at.y+GAUGE.y*.5+lid*at.z)/maxf(.2,up.y+lid*up.z)/float(row.root.scale.y)

static func _bump(at: float, rise: float, top: float, down: float) -> float:
	return smoothstep(rise,top,at)*(1.-smoothstep(top,down,at))

## 투석기의 몸: 팔을 당기며 .85로 눌렸다가 쏘는 순간 1.15로 늘어나고 1로 돌아온다. (돌려주는 값만큼 납작해진다)
static func _squash(t: float) -> float:
	return .15*_bump(t,0.,.07,.12)-.15*_bump(t,.09,.17,.30)+.035*_bump(t,.26,.34,.46)

## 포탑의 한쪽 포구에서 빵가루가 부채처럼 터져 나온다.
func _burst(row: Dictionary, side: float) -> void:
	var from: Vector3 = row.move.to_global(MUZZLE*Vector3(side,1.,1.))
	var ahead: Vector3 = -row.move.global_basis.z.normalized()
	for i in 7:
		swarm.sprinkle(from,(ahead+Vector3(randf_range(-.42,.42),randf_range(-.1,.5),randf_range(-.42,.42)))*randf_range(1.8,3.4),
			CRUMB_COLORS[i%2],randf_range(.34,.5),randf_range(.7,1.1))

## 스프링클러가 도는 빠르기(rad/s): 뿌릴 때 확 돌고 스르르 느려진다.
static func _whirl(t: float) -> float:
	return 1.9+14.*exp(-2.5*t)

## 네 분사구에서 빵가루가 물줄기처럼 휘어 나간다.
func _shower(row: Dictionary, delta: float) -> void:
	row.spill = row.get("spill",0.)+delta*34.*(1.-row.t/.75)
	while row.spill>=1.:
		row.spill -= 1.
		for k in 4:
			var a: float = row.turn+PI*.25+PI*.5*k
			var dir: Vector3 = row.root.global_basis.orthonormalized()*Vector3(sin(a),0,cos(a))
			swarm.sprinkle(row.root.position+(dir*.34+Vector3.UP*.29)*row.root.scale.x,
				dir.rotated(Vector3.UP,randf_range(.1,.45))*randf_range(2.3,3.3)+Vector3.UP*randf_range(1.5,2.3),
				CRUMB_COLORS[randi()%2],randf_range(.46,.6),randf_range(.7,1.1))

static func _kick(t: float) -> float:
	return 0. if t<0. else t/.035 if t<.035 else exp(-(t-.035)*10.)

## 투석기의 팔: 뒤로 젖혔다가 탕 튕기고, 부르르 떨고, 드르륵 감아 내려 다시 담는다.
const COCK := .16                 # 더 젖히는 각도(rad)
const SNAP := .07                 # 다 젖혀서 튕기기 시작하는 때

func _swing_arm(row: Dictionary) -> void:
	var t: float = row.t
	var a := THROWN
	if t<SNAP:
		a = COCK*smoothstep(0.,SNAP,t)
	elif t<RELEASE.arc_lob+.015:
		var u: float = (t-SNAP)/(RELEASE.arc_lob+.015-SNAP)
		a = lerpf(COCK,THROWN,u*u)
	elif t<.60:
		a = THROWN*(1.+.13*exp(-(t-.165)*11.)*sin((t-.165)*34.))
	else:
		var notch := minf(1.,(t-.60)/1.30)*9.
		a = THROWN*(1.-minf(1.,(floorf(notch)+smoothstep(0.,.4,fmod(notch,1.)))/9.))
	if t>2.:
		a += .022*(1.-row.tired)*sin(row.clock*2.1)
	row.move.rotation.x = a
	var food := GameState.tank_food(row.id)
	var full: float = smoothstep(1.95,2.1,t)*float(food!="") if t>.60 else 1. if t<RELEASE.arc_lob else 0.
	if full>0. and t>.60 and row.food!=food:
		_fill_cup(row)
	for bit: MeshInstance3D in row.load:
		bit.visible = full>0.
		bit.scale = Vector3.ONE*float(bit.get_meta("size"))*full

## 바가지에 다음에 쏠 먹이를 담아 둔다.
func _fill_cup(row: Dictionary) -> void:
	var id := GameState.tank_food(row.id)
	row.food = id
	for bit: MeshInstance3D in row.load:
		bit.queue_free()
	row.load = []
	for i in 3:
		var bit := MeshInstance3D.new()
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		SwarmSim.dress_piece(bit,id if id!="" else IncData.START_BAIT)
		var box := bit.mesh.get_aabb()
		bit.set_meta("size",.125/maxf(.01,box.get_longest_axis_size()))
		bit.position = CUP+Vector3([-.045,.05,0.][i],[.015,.02,.055][i],[.03,.0,-.045][i])
		bit.rotation = Vector3(.5+i,i*2.1,.3*i)
		row.move.add_child(bit)
		row.load.append(bit)
