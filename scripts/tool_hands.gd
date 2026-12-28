extends Node3D
## 1인칭으로 쥔 손 도구 7종 (ADR-048). 맨손으로 뜯어 던지는 동작은 hands.gd에 그대로 있고,
## 도구를 쥐면 여기서 두 손과 도구를 움직이고 도구마다 다른 모양으로 먹이를 쏜다.
## 몇 마리가 모이고 얼마가 떨어지는지, 다음에 언제 쏠 수 있는지는 GameState의 숫자를 따른다.

signal shaken(amount: float)

const Gear = preload("res://scripts/gear_models.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const Drone = preload("res://scripts/bread_drone.gd")
const Strike = preload("res://scripts/bread_strike.gd")
const BEAT := 2.4                 # 맨손으로 빵 한 조각을 뜯어 던지는 데 걸리는 시간. 도구의 빠르기로 나눈다
const LOAF := .22                 # 쏘는 빵의 긴 쪽(m). 도구의 big을 곱한다
const RAISE := .32                # 도구를 꺼내 드는 시간

## size 모델 배율 · at 카메라에서 본 자리 · turn 기울기(도) · fire 방아쇠를 당기고 먹이가 나가기까지(초) · reach 먹이가 닿는 거리(가까이, 멀리)
## long 한 번 쏘고 다시 채우는 동작의 길이. 도구가 빨라져 다음 차례가 더 일찍 오면 그만큼 빨리 돌린다 · punch 쏠 때 화면이 숙는(−는 들리는) 각도
## loaves 손과 도구에 얹어 보여 주는 먹이의 수와 크기
const HOLD := {
	"tool_02_basket": {"size":.76,"at":Vector3(.13,-.46,-1.02),"turn":Vector3(32,-5,-4),"long":1.42,"punch":2.2,"fire":.18,"reach":Vector2(2.4,5.4),"loaves":[9,.17]},
	"tool_03_slingshot": {"size":.54,"at":Vector3(-.13,-.40,-1.08),"turn":Vector3(-4,-6,7),"long":1.28,"punch":1.3,"fire":.13,"reach":Vector2(3.,9.),"loaves":[1,.13]},
	"tool_04_racket": {"size":.80,"at":Vector3(.50,-.40,-.98),"turn":Vector3(-8,-24,-15),"long":.98,"punch":2.6,"fire":.18,"reach":Vector2(2.7,7.),"loaves":[1,.19]},
	"tool_05_blower": {"size":.80,"at":Vector3(.36,-.25,-.98),"turn":Vector3(3,16,0),"long":0.05,"punch":0.35,"fire":.03,"reach":Vector2(2.7,6.8),"loaves":[0,0.]},
	"tool_06_bazooka": {"size":.72,"at":Vector3(.42,-.44,-.90),"turn":Vector3(3,8,0),"long":.62,"punch":-5.2,"fire":.06,"reach":Vector2(3.6,7.4),"loaves":[1,.27]},
	"tool_07_drone": {"size":.60,"at":Vector3(0,-.36,-.88),"turn":Vector3(-34,0,0),"long":0.32,"punch":0.0,"fire":.09,"reach":Vector2(3.,6.8),"loaves":[0,0.]},
	"tool_08_orbital": {"size":.64,"at":Vector3(-.05,-.38,-.96),"turn":Vector3(32,0,0),"long":1.05,"punch":1.4,"fire":.60,"reach":Vector2(4.4,8.),"loaves":[0,0.]},
}
## 손바닥 안에서 막대가 지나는 자리와 방향 (손 뼈대에서 잰 값, 왼손 · 오른손). Y가 엄지 쪽이다.
const PALM := [
	[Vector3(-.045,-.02,.03),Vector3(-.26,.96,.08)],
	[Vector3(.045,-.03,-.06),Vector3(.44,.9,.08)],
]
const FIST := Vector3(30,40,30)
## 이미 있는 소리를 빌려 쓴다 [이름, dB, 높낮이]. 도구마다 제 소리가 나오면 여기만 바꾸면 된다.
const SOUND := {
	"fan_shotgun": ["rummage_bush",-9.,1.25], "sniper_bounce": ["rat_toss",-6.,1.5], "smash_burst": ["toast_stamp_pop",-9.,1.3],
	"hold_minigun": ["rat_toss",-13.,1.3], "giant_cannon": ["stinger_whoosh",-9.,1.5], "drone_rain": ["phone_tab_tap",-8.,1.2],
	"orbital_baguette": ["phone_tab_tap",-5.,.8],
}
## 새로 샀을 때 광장에서 보여 주는 한 줄
const TIPS := {
	"tool_02_basket": "한 번에 부채꼴로 와르르 뿌려요", "tool_03_slingshot": "보는 곳에 콕! 통통 튀며 떨어져요",
	"tool_04_racket": "앞으로 산산조각 내서 퍼뜨려요", "tool_05_blower": "왼쪽 클릭을 꾹 누르고 있으면 계속 뿜어요",
	"tool_06_bazooka": "커다란 먹이를 펑! 멀리 쏴요", "tool_07_drone": "보는 곳 위에서 먹이가 소나기처럼 쏟아져요",
	"tool_08_orbital": "보는 곳에 초대형 바게트가 떨어져요",
}

var camera: Camera3D
var swarm: SwarmSim
var fx: Node3D
var rig: Node3D
var fingers: DioramaBuilder.Fingers
var left_rig: Node3D
var left_fingers: DioramaBuilder.Fingers

var id := ""                      # 지금 쥔 도구 (맨손이면 비어 있다)
var hold: Node3D                  # 도구를 쥔 자리. 카메라의 자식
var model: Node3D
var ctx := {}                     # 아직 쏘지 않은 먹이
var t := 99.                      # 방아쇠를 당긴 뒤 흐른 시간
var stocked := true               # 먹이가 남아 있다
var hidden := false               # 폰이나 메뉴가 화면을 덮었다
var resting := false              # 엔딩 장면 동안에는 드론도 자리를 비운다
var look := Vector2.ZERO          # 시선이 도는 빠르기
var step := Vector3.ZERO          # 걸을 때 흔들리는 만큼
var _since := 99.                 # 방아쇠를 당긴 뒤 실제로 흐른 시간
var _beat := 1.                   # 다음에 쏠 수 있기까지
var _pace := 1.                   # 동작을 빨리 돌리는 배율
var _lock := -1
var _up := 0.                     # 0 화면 아래 ~ 1 다 꺼내 듦
var _lag := Vector2.ZERO
var _stream: Array[Dictionary] = []      # 송풍기: 뒤따라 나갈 조각
var _drone: Node3D
var _loaves: Array[MeshInstance3D] = []
var _lamps: Array[Node3D] = []           # 조종기 안테나의 불빛
var _food := ""
var _clock := 0.
var _lid := 0.                    # 호출기의 덮개. 0 닫힘 ~ 1 열림
var _lid_v := 0.
var _lid_up := false
var _shove := 0.                  # 송풍기: 뿜는 힘에 밀려난 만큼
var _wisp := 0.                   # 대포: 포구에서 연기가 한 번 더 피어오를 때까지

func setup(eye: Camera3D, sim: SwarmSim, right: Dictionary, left: Dictionary) -> void:
	camera = eye
	swarm = sim
	rig = right.root
	fingers = right.fingers
	left_rig = left.root
	left_fingers = left.fingers
	hold = Node3D.new()
	hold.name = "HandTool"
	camera.add_child(hold)

## 도구를 바꿔 쥔다. 맨손이면 빈 이름.
func take(tool_id: String) -> void:
	if _lock>=0:
		GameState.unlock_throw(_lock)
		_lock = -1
	if model!=null:
		model.queue_free()
		model = null
	for loaf in _loaves:
		loaf.queue_free()
	_loaves.clear()
	fingers.flick_wrist(Vector3.ZERO)
	left_fingers.flick_wrist(Vector3.ZERO)
	_food = ""
	id = tool_id if HOLD.has(tool_id) else ""
	ctx = {}
	t = 99.
	_since = 99.
	_up = 0.
	_lid = 0.
	_lid_v = 0.
	_lid_up = false
	_stream.clear()
	hold.visible = id!=""
	if _drone!=null and id!="tool_07_drone":
		_drone.leave()
	if id=="":
		return
	model = Gear.make(IncData.get_tool(id).model,true)
	model.scale = Vector3.ONE*float(HOLD[id].size)
	hold.add_child(model)
	_lamps.clear()
	if id=="tool_07_drone":
		for tip in ANTENNAS:
			_lamps.append(_lamp(tip))
	for i in int(HOLD[id].loaves[0]):
		var loaf := MeshInstance3D.new()
		loaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		camera.add_child(loaf)
		_loaves.append(loaf)
	load_food(GameState.selected_def())

## 조종기 안테나 끝에서 깜빡이는 작은 불빛
const ANTENNAS := [Vector3(-.179,.566,-.012),Vector3(.236,.551,-.027)]
const LAMPS := [Color("#35e06a"),Color("#ffb300")]        # 기다릴 때, 드론을 부를 때

func _lamp(at: Vector3) -> Node3D:
	var lamp := Node3D.new()
	lamp.position = at
	for size: Array in [[.042,1.],[.095,.42]]:
		var ball := SphereMesh.new()
		ball.radius = size[0]
		ball.height = size[0]*2.
		ball.radial_segments = 12
		ball.rings = 6
		var glow := MeshInstance3D.new()
		glow.mesh = ball
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = Color(LAMPS[0],size[1])
		if size[1]<1.:
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.material_override = paint
		lamp.add_child(glow)
	model.add_child(lamp)
	return lamp

## 지금 고른 먹이를 바구니·주머니·포신에 담는다.
func load_food(food: Dictionary) -> void:
	if _food==food.id:
		return
	_food = food.id
	for loaf in _loaves:
		SwarmSim.dress_thrown(loaf,food.id)
		var box := loaf.mesh.get_aabb()
		loaf.set_meta("size",SwarmSim.thrown_scale(box,HOLD[id].loaves[1]))
		loaf.set_meta("long",box.size.x>2.2*maxf(box.size.y,box.size.z))      # 바게트처럼 길쭉하면 포신을 따라 눕힌다
		loaf.set_meta("mid",box.get_center())
	if _drone!=null and id=="tool_07_drone":
		_drone.load_food(food.id)

# ---------------------------------------------------------------------------
# 쏘기
# ---------------------------------------------------------------------------
## 다음 먹이를 쏠 수 있다
func ready_to_fire() -> bool:
	return _since>=_beat and _up>.8

func fire(shot: Dictionary) -> void:
	if not ctx.is_empty():
		_shoot()
	load_food(shot.bait_def)
	ctx = shot
	_lock = shot.throw_id
	var late := _since-_beat                # 이어 쏠 때 늦은 만큼은 다음 차례에서 뺀다. 화면이 느려도 빠르기는 같다
	_since = late if late<.06 else 0.
	_beat = BEAT/GameState.throw_speed()
	_pace = maxf(1.,float(HOLD[id].long)/_beat)
	t = _since*_pace
	GameState.throw_locked = true

func hide_all() -> void:
	if id!="":
		for node: Node3D in [hold,rig,left_rig]:
			node.hide()
		for loaf in _loaves:
			loaf.hide()

func advance(delta: float) -> void:
	_clock += delta
	_up = minf(1.,_up+delta/RAISE)
	_since += delta
	t = _since*_pace if _since<9. else 99.
	stocked = GameState.stock_total()>0 or not ctx.is_empty()
	if ctx.is_empty():
		load_food(GameState.selected_def())
	match id:
		"tool_05_blower":
			_shove = lerpf(_shove,float(_since<maxf(_beat*1.3,.12)),1.-exp(-13.*delta))
		"tool_06_bazooka":
			_wisp -= delta
			if t>.12 and t<.85 and _wisp<=0.:
				_wisp = .06
				fx.spawn(fx.PUFF,_out(Vector3(-.004,.455,-.60)),Vector3(randf_range(-.10,.10),.50,randf_range(-.10,.10)),.60,.17,Color("#fff4de"),{"drag":1.2})
		"tool_08_orbital":
			_swing_lid(delta)
	pose(t)
	_sway(delta)
	hold.visible = not hidden
	if hidden:
		hide_all()
	if not ctx.is_empty() and t>=float(HOLD[id].fire):
		_shoot()
	for late: Dictionary in _stream:
		late.wait -= delta
		if late.wait<=0.:
			_blow(late.ctx)
	_stream = _stream.filter(func(late: Dictionary) -> bool: return late.wait>0.)
	if _lock>=0 and _since>=_beat:
		GameState.unlock_throw(_lock)
		_lock = -1
	var after: float = _since-float(HOLD[id].fire)/_pace
	if after>0. and after<.30:
		var u := after/.30
		camera.rotate_object_local(Vector3.RIGHT,-deg_to_rad(float(HOLD[id].punch))*sin(PI*sqrt(u))*(1.-u))
	if id=="tool_07_drone":
		if _drone==null:
			_drone = Drone.new()
			add_child(_drone)
			_drone.load_food(_food)
		if resting:
			_drone.leave()
		else:
			_drone.come(_aim())
		_drone.fill(stocked)

## 걷고 둘러볼 때 손이 살짝 늦게 따라오고, 꺼내 들 때 아래에서 올라온다.
func _sway(delta: float) -> void:
	_lag = _lag.lerp(look,1.-exp(-9.*delta))
	var off := look-_lag
	var low := pow(1.-_up,2.)
	var shift := Vector3(-off.x*.08,sin(_clock*2.2)*.008+off.y*.07-.80*low-(0. if stocked else .07),.10*low)+step
	for node: Node3D in [hold,rig,left_rig]:
		node.position += shift
	for loaf in _loaves:
		loaf.position += shift

## 드론은 도구를 내려놓아도 날아서 떠난다. 손이 가려져 있어도 광장은 움직이므로 따로 돌린다.
func _process(delta: float) -> void:
	if _drone!=null and not GameState.paused:
		_drone.follow(_aim() if id=="tool_07_drone" else Vector3.ZERO,delta)

func _aim() -> Vector3:
	return swarm.landing(1.,HOLD[id].reach)

func _shoot() -> void:
	var shot := ctx
	ctx = {}
	var mode: String = shot.tool.mode
	var sound: Array = SOUND[mode]
	Sfx.cue(sound[0],sound[1],sound[2]*Sfx.vary(),40)
	call("_"+mode,shot)

func _out(at: Vector3) -> Vector3:
	return model.to_global(at)

func _floor(p: Vector3) -> Vector3:
	return Ground.nearest(p,.12)+Vector3.UP*.045

## 눈에서 at까지의 평평한 방향과 거리
func _toward(at: Vector3) -> Array:
	var way := at-camera.global_position
	way.y = 0.
	return [way.normalized(),way.length()]

func _dust(from: Vector3, way: Vector3, count: int, speed: float, spread: float) -> void:
	for i in count:
		var side := Vector3(randf_range(-1,1),randf_range(-.5,1.1),randf_range(-1,1))*spread
		swarm.sprinkle(from,(way+side)*speed*randf_range(.55,1.15),CRUMBS[i%2],randf_range(.35,.6),randf_range(.7,1.2))

const CRUMBS := [Color("#e9a63c"),Color("#ffd98a")]

## 바구니: 부채꼴로 와르르
func _fan_shotgun(shot: Dictionary) -> void:
	var at := _aim()
	var way := _toward(at)
	var from := hold.global_transform*Vector3(0,.05,-.22)
	var n: int = shot.pieces
	var shots: Array[Dictionary] = []
	for i in n:
		var a := (float(i)/maxi(1,n-1)-.5)*1.15
		var d: float = way[1]*randf_range(.88,1.08)*(1.-.06*(i%2))
		shots.append({"from":from+camera.global_basis.x*a*.42,"to":_floor(camera.global_position+(way[0] as Vector3).rotated(Vector3.UP,-a)*d),
			"delay":.018*absi(i*2-n+1),"dur":.36+.030*d,"arc":.55+.05*d,"big":LOAF*float(shot.tool.big)})
	for i in 9:
		var a := (i/8.-.5)*1.35+randf_range(-.06,.06)
		shots.append({"from":from+camera.global_basis.x*a*.42,"to":_floor(camera.global_position+(way[0] as Vector3).rotated(Vector3.UP,-a)*way[1]*randf_range(.72,1.22)),
			"delay":randf_range(0.,.07),"dur":.46*randf_range(.9,1.2),"arc":randf_range(.5,1.),"cosmetic":true,"crumb":true})
	swarm.spray(shot,shots)
	_dust(from,(way[0] as Vector3)+Vector3.UP*.45,16,4.6,.5)

## 새총: 보는 곳에 곧게 꽂히고, 통통 튀어 나간다.
func _sniper_bounce(shot: Dictionary) -> void:
	var at := _floor(_aim())
	var way := _toward(at)
	var from := _out(Vector3(0,.70,.02))
	var big := LOAF*float(shot.tool.big)
	var last := at
	var when: float = .10+.026*way[1]
	var shots: Array[Dictionary] = [{"from":from,"to":at,"delay":0.,"dur":when,"arc":.06+.03*way[1],"big":big,"boom":_tick.bind(1.),"along":_streak}]
	for i in range(1,int(shot.pieces)):
		var hop := (way[0] as Vector3).rotated(Vector3.UP,randf_range(-.55,.55))*1.3*pow(.86,i-1)
		var next := _floor(last+hop)
		var dur := .27*pow(.94,i-1)
		shots.append({"from":last,"to":next,"delay":when,"dur":dur,"arc":.46*pow(.8,i-1),"big":big,"boom":_tick.bind(.7),"along":_streak})
		when += dur
		last = next
	swarm.spray(shot,shots)
	_dust(from,(way[0] as Vector3)+Vector3.UP*.1,5,5.,.25)

func _streak(at: Vector3) -> void:
	swarm.sprinkle(at,Vector3.ZERO,CRUMBS[1],.26,1.1)

func _tick(at: Vector3, power: float) -> void:
	fx.ring(at,.75*power,.28,Color("#fff1c9"))
	fx.stars(at+Vector3.UP*.12,3,Color("#ffe16a"),1.3*power)

## 라켓: 눈앞에서 산산조각 나 앞으로 퍼진다.
func _smash_burst(shot: Dictionary) -> void:
	var at := _aim()
	var way := _toward(at)
	var from := camera.global_transform*Vector3(.07,.10,-1.24)
	var n: int = shot.pieces
	var shots: Array[Dictionary] = []
	for i in n:
		var a := (float(i)/maxi(1,n-1)-.5)*.86+randf_range(-.05,.05)
		var d: float = way[1]*[1.,.80,1.12,.74,.94][i%5]*randf_range(.95,1.05)
		shots.append({"from":from,"to":_floor(camera.global_position+(way[0] as Vector3).rotated(Vector3.UP,-a)*d),
			"delay":0.,"dur":.22+.030*d,"arc":.18+.05*d*randf_range(.6,1.3),"big":LOAF*float(shot.tool.big)*.82})
	for i in 12:
		var a := randf_range(-.5,.5)
		shots.append({"from":from,"to":_floor(camera.global_position+(way[0] as Vector3).rotated(Vector3.UP,a)*way[1]*randf_range(.55,1.35)),
			"delay":0.,"dur":randf_range(.30,.5),"arc":randf_range(.2,.8),"cosmetic":true,"crumb":true})
	swarm.spray(shot,shots)
	_dust(from,(way[0] as Vector3)+Vector3.UP*.15,22,6.,.55)
	fx.spawn(fx.STAR,from,Vector3.ZERO,.14,.55,Color("#fff3c4"),{"spin":9.})
	fx.stars(from,6,Color("#ffe16a"),2.6)

## 송풍기: 첫 조각이 정산하고, 나머지는 다음 차례까지 고르게 이어서 나간다. 아무리 빨라져도 STREAM초에 한 조각이다.
const STREAM := .06

func _hold_minigun(shot: Dictionary) -> void:
	var n: int = shot.pieces
	var to := _spread()
	var points: Array[Vector3] = [to]
	for i in range(1,mini(n,6)):
		points.append(_spread())
	var first: Array[Dictionary] = [_puff(shot,to)]
	swarm.spray(shot,first,points)
	var more := clampi(n*3,1,maxi(1,roundi(_beat/STREAM)))
	for i in range(1,more):
		_stream.append({"ctx":shot,"wait":_beat*i/more})

func _blow(shot: Dictionary) -> void:
	var row := _puff(shot,_spread())
	row.cosmetic = true
	var one: Array[Dictionary] = [row]
	var there: Array[Vector3] = [row.to]
	swarm.spray(shot,one,there)

func _spread() -> Vector3:
	var at := _aim()
	var way := _toward(at)
	return _floor(camera.global_position+(way[0] as Vector3).rotated(Vector3.UP,randf_range(-.19,.19))*maxf(1.8,way[1]+randf_range(-1.,.9)))

func _puff(shot: Dictionary, to: Vector3) -> Dictionary:
	var from := _out(Vector3(-.004,-.227,-.92))
	var way := _toward(to)
	fx.spawn(fx.PUFF,from,(way[0] as Vector3)*4.2,.22,.24,Color("#fff6e2"),{"drag":4.})
	_dust(from,(way[0] as Vector3)+Vector3.UP*.12,3,7.,.16)
	return {"from":from,"to":to,"delay":0.,"dur":.18+.032*way[1],"arc":.08+.035*way[1],"big":LOAF*float(shot.tool.big)*.8}

## 대포: 2.5배 거대빵이 날아가 충격파를 낸다.
func _giant_cannon(shot: Dictionary) -> void:
	var at := _floor(_aim())
	var way := _toward(at)
	var from := _out(Vector3(-.004,.455,-.66))
	var big := LOAF*float(shot.tool.big)*1.2
	var shots: Array[Dictionary] = []
	for i in int(shot.pieces):
		var to := at if i==0 else _floor(at+Vector3(cos(i*2.4),0,sin(i*2.4))*(.75+.12*i))
		shots.append({"from":from,"to":to,"delay":.05*i,"dur":.40+.038*way[1],"arc":.40+.10*way[1],"big":big if i==0 else big*.55,
			"along":_smoke,"boom":_blast if i==0 else _tick.bind(1.)})
	var around: Array[Vector3] = []
	for i in 6:
		around.append(_floor(at+Vector3(cos(i*2.4),0,sin(i*2.4))*(big*.5+.12*(i%3))))
	swarm.spray(shot,shots,around)
	fx.spawn(fx.STAR,from,Vector3.ZERO,.13,.95,Color("#ffe16a"),{"spin":7.})
	for i in 9:
		var side := camera.global_basis*Vector3(randf_range(-1,1),randf_range(-1,1),0)
		fx.spawn(fx.PUFF,from,(way[0] as Vector3)*randf_range(1.5,4.5)+side*1.5,randf_range(.35,.6),randf_range(.3,.6),Color("#fff3d2"),{"drag":4.})
	_dust(from,(way[0] as Vector3)+Vector3.UP*.2,12,6.,.4)
	shaken.emit(.12)

func _smoke(at: Vector3) -> void:
	fx.spawn(fx.PUFF,at,Vector3(0,.35,0),.45,.30,Color("#fff1d6"),{"drag":2.})

func _blast(at: Vector3) -> void:
	fx.ring(at,2.4,.50,Color("#fff1c9"))
	fx.ring(at+Vector3.UP*.01,1.5,.36,Color("#ffd257"),.05)
	fx.puffs(at+Vector3.UP*.12,12)
	fx.stars(at+Vector3.UP*.3,7,Color("#ffe16a"),2.4)
	_dust(at+Vector3.UP*.1,Vector3.UP*.8,20,3.6,.8)
	swarm.flock.startle(at,1.5,14)
	shaken.emit(.22)
	Sfx.play_stinger_stamp()

## 드론: 보는 곳 위에서 빵이 소나기처럼 쏟아진다.
func _drone_rain(shot: Dictionary) -> void:
	var at := _aim()
	var n: int = shot.pieces
	var shots: Array[Dictionary] = []
	var from: Vector3 = _drone.hatch() if _drone!=null else at+Vector3.UP*3.
	if from.distance_to(at)>6.5:
		from = at+Vector3.UP*2.9
	for i in n:
		var r := 1.75*sqrt((i+.35)/n)
		var to := _floor(at+Vector3(cos(i*2.4),0,sin(i*2.4))*r)
		shots.append({"from":from+Vector3(randf_range(-.12,.12),0,randf_range(-.12,.12)),"to":to,"delay":.034*i,"dur":randf_range(.44,.54),
			"arc":.18,"big":LOAF*float(shot.tool.big)*.85})
	swarm.spray(shot,shots)
	if _drone!=null:
		_drone.pour()
	_dust(from,Vector3.DOWN*.3,14,1.6,.9)

## 위성: 황금빛 기둥이 내려오고 초대형 바게트가 꽂힌다. 터져 나온 빵에 새가 모인다.
func _orbital_baguette(shot: Dictionary) -> void:
	var at := _aim()
	var n: int = shot.pieces
	var shots: Array[Dictionary] = []
	for i in maxi(9,n):
		var a := i*2.4+.4
		var to := _floor(at+Vector3(cos(a),0,sin(a))*lerpf(1.1,2.6,fmod(i*.37,1.)))
		var row := {"from":at+Vector3.UP*.35,"to":to,"delay":Strike.HIT,"dur":randf_range(.48,.62),"arc":randf_range(1.1,1.9),"big":LOAF*1.2,"small":i>0}
		if i>=n:
			row.cosmetic = true
		shots.append(row)
	var points: Array[Vector3] = []
	for i in 6:
		points.append(shots[i].to)
	swarm.spray(shot,shots,points)
	var way := _toward(at)
	Strike.call_down(self,fx,at,atan2(-way[0].z,way[0].x)+randf_range(-.5,.5),_struck)

func _struck(at: Vector3) -> void:
	_dust(at+Vector3.UP*.2,Vector3.UP*.9,26,5.,.9)
	swarm.flock.startle(at,2.6,26)
	shaken.emit(.5)
	Sfx.play_stinger_stamp(true)

# ---------------------------------------------------------------------------
# 쥔 모습
# ---------------------------------------------------------------------------
## rise에서 오르기 시작해 top에서 다 오르고 down에서 다 내려온다.
static func _bump(at: float, rise: float, top: float, down: float) -> float:
	return smoothstep(rise,top,at)*(1.-smoothstep(top,down,at))

static func _turned(degrees: Vector3) -> Basis:
	return Basis.from_euler(degrees*PI/180.)

## 줄마다 [초, 자리, 기울기]. 사이는 부드럽게 잇는다.
static func _keys(at: float, rows: Array) -> Transform3D:
	var n := rows.size()-1
	for i in n:
		if at<float(rows[i+1][0]) or i==n-1:
			var u := smoothstep(0.,1.,clampf((at-rows[i][0])/(rows[i+1][0]-rows[i][0]),0.,1.))
			var a := Transform3D(_turned(rows[i][2]),rows[i][1])
			return a.interpolate_with(Transform3D(_turned(rows[i+1][2]),rows[i+1][1]),u)
	return Transform3D.IDENTITY

## 도구의 at(모델에서 잰 자리)에 있는 막대를 쥔다. up은 엄지가 향하는 쪽, roll은 막대를 축으로 팔이 돌아간 만큼(도).
## wrist만큼 손목을 꺾으면 막대는 그대로 있고 팔이 그 반대로 돌아간다.
func _grip(side: int, at: Vector3, up: Vector3, roll := 0., wrist := Vector3.ZERO) -> void:
	var y := up.normalized()
	var z := Vector3.BACK-y*y.z
	if z.length()<.2:
		z = Vector3.UP-y*y.y
	z = z.normalized()
	var bar := Transform3D(Basis(y.cross(z),y,z)*Basis(Vector3.UP,deg_to_rad(roll)),at*model.scale.x)
	var axis: Vector3 = PALM[side][1].normalized()
	var front := (Vector3.BACK-axis*axis.z).normalized()
	var palm := (fingers if side==1 else left_fingers).flick_wrist(wrist)*Transform3D(Basis(axis.cross(front),axis,front),PALM[side][0])
	(rig if side==1 else left_rig).transform = hold.transform*bar*palm.affine_inverse()

## 도구의 at에 엄지와 나머지 손가락 사이를 댄다. turn은 도구에서 본 손의 기울기(도).
func _touch(side: int, at: Vector3, turn: Vector3) -> void:
	(rig if side==1 else left_rig).transform = hold.transform*Transform3D(_turned(turn),at*model.scale.x)

static func _fist(hand: DioramaBuilder.Fingers, close := 1.) -> void:
	hand.pose(0,Vector3(10,14,10)*close)
	for i in range(1,5):
		hand.pose(i,FIST*close)

## 먹이 하나를 카메라에서 본 자리에 놓는다.
func _lay(i: int, at: Vector3, turn: Basis, size := 1.) -> void:
	var loaf := _loaves[i]
	loaf.visible = size>.02 and stocked
	if loaf.visible:
		var basis := turn.scaled(Vector3.ONE*float(loaf.get_meta("size"))*size)
		loaf.transform = Transform3D(basis,at-basis*(loaf.get_meta("mid") as Vector3))

func pose(at: float) -> void:
	var how: Dictionary = HOLD[id]
	t = at
	hold.transform = Transform3D(_turned(how.turn),how.at)
	left_rig.visible = false
	rig.visible = true
	match id:
		"tool_02_basket": _basket()
		"tool_03_slingshot": _slingshot()
		"tool_04_racket": _racket()
		"tool_05_blower": _blower()
		"tool_06_bazooka": _bazooka()
		"tool_07_drone": _remote()
		"tool_08_orbital": _button()

## 쉬는 동안 1, 쏘는 동안 0. 숨 쉬듯 흔들리는 몸짓은 쉴 때만 나온다.
func _calm() -> float:
	return smoothstep(.55,1.2,_since)

## 바구니: 움츠렸다가 두 손으로 확 끼얹고, 손목을 채어 되돌린다. 빈 바구니에 빵이 후두둑 다시 담긴다.
## 쉴 때는 살랑살랑 흔들다가 이따금 툭 까불러 빵을 고른다.
func _basket() -> void:
	var how: Dictionary = HOLD[id]
	var wind := _bump(t,0.,.10,.17)
	var fling := _bump(t,.10,.22,.50)
	var snap := 0. if t<.44 else sin((t-.44)*25.)*exp(-(t-.44)*8.)
	var calm := _calm()
	var beat := fposmod(_clock,4.4)
	var toss := _bump(beat,.0,.10,.30)*calm
	hold.transform = Transform3D(_turned(how.turn+Vector3(13.*wind-84.*fling+4.*snap+1.4*calm*sin(_clock*1.9)-4.*toss,0,2.4*calm*sin(_clock*1.35))),
		how.at+Vector3(.010*calm*sin(_clock*1.35),-.07*wind+.20*fling-.028*snap+.035*toss,.09*wind-.20*fling))
	left_rig.visible = true
	_fist(fingers)
	_fist(left_fingers)
	_grip(1,Vector3(.54,0,0),Vector3.FORWARD,55.)
	_grip(0,Vector3(-.53,-.01,-.05),Vector3.FORWARD,-55.)
	for i in _loaves.size():
		var a := i*2.4
		var r := .30*sqrt((i+.5)/_loaves.size())
		var at := Vector3(cos(a)*r,-.20+.10*float(i>5),sin(a)*r)*model.scale.x
		var back := clampf((t-.60-.055*i)/.20,0.,1.)
		var size := 1. if t<float(how.fire) else float(back>0.)
		var hop := calm*maxf(0.,sin(PI*clampf((beat-.05-.012*i)/.34,0.,1.)))*(.05+.022*(i%3))
		var turn := _turned(Vector3(20*sin(i*2.)+hop*260.,i*67,18*cos(i*3.)+calm*3.*sin(_clock*1.35-.5)))
		_lay(i,hold.transform*at+Vector3.UP*((.55*(1.-back)*(1.-back) if t>.3 else 0.)+hop),hold.transform.basis*turn,size)

## 새총: 고무줄을 쭉 당겼다가 놓는다. 오른손이 내려가 새 먹이를 집어 와 다시 건다.
func _slingshot() -> void:
	var how: Dictionary = HOLD[id]
	var pull := lerpf(.12+.03*_calm()*sin(_clock*1.8),1.,1.-pow(1.-clampf(t/.10,0.,1.),3.))
	if t>float(how.fire):
		var after: float = t-how.fire
		pull = .02+.55*cos(after*44.)*exp(-after*8.)
		pull = lerpf(pull,.12,smoothstep(1.16,1.30,t))
	Gear.morph(model,"Pull",pull)
	var kick: float = _bump(t,how.fire,how.fire+.04,how.fire+.28)
	var bob: float = 0. if t<float(how.fire) else sin((t-how.fire)*36.)*exp(-(t-how.fire)*8.)          # 팅, 하고 틀이 위아래로 떤다
	hold.transform = Transform3D(_turned(how.turn+Vector3(-7.*kick+3.*pull+3.5*bob,0,2.*kick+1.2*_calm()*sin(_clock*1.2))),
		how.at+Vector3(.02*pull,.015*kick-.05*pull+.020*bob,-.05*kick-.15*pull))
	left_rig.visible = true
	_fist(left_fingers)
	_grip(0,Vector3(.005,-.03,0),Vector3.UP,18.)
	var pouch := hold.transform*(Vector3(-.02,.141,.70).lerp(Vector3(-.013,.651,1.03),pull)*model.scale.x)
	var away := smoothstep(how.fire,.34,t)*(1.-smoothstep(.86,1.16,t))
	var open := smoothstep(how.fire,how.fire+.05,t)*(1.-smoothstep(.55,.75,t))
	fingers.pinch(open,.75)
	rig.basis = _turned(Vector3(18,-22,-34)+Vector3(-10,0,-14)*away)
	var goal := pouch+Vector3(.05,.0,.03)*open
	if t>float(how.fire):
		goal = (hold.transform*(Vector3(-.013,.651,1.03)*model.scale.x)).lerp(pouch,smoothstep(.55,1.1,t))+Vector3(.05,.0,.03)*open
	goal += Vector3(.16,-.62,.10)*away
	rig.position += goal-rig.transform*(rig.global_transform.affine_inverse()*fingers.pinch_point())
	var held := t<float(how.fire) or t>.62
	var spot := pouch if t<float(how.fire) or t>1.16 else goal
	_lay(0,spot+hold.basis*Vector3(0,.02,-.03),hold.basis*_turned(Vector3(-40,20,0)),1. if held else 0.)

## 라켓: 왼손이 먹이를 톡 띄우면 오른손이 스매시로 부순다.
func _racket() -> void:
	var how: Dictionary = HOLD[id]
	var calm := _calm()
	var ready: Vector3 = how.turn+Vector3(2.*sin(_clock*2.3),0,3.*sin(_clock*1.15))*calm           # 발끝으로 리듬을 타며 기다린다
	hold.transform = _keys(t,[[0.,how.at,ready],[.08,Vector3(.62,-.24,-.80),Vector3(16,-46,-50)],[.18,Vector3(.22,-.37,-1.00),Vector3(-24,4,8)],
		[.29,Vector3(-.10,-.66,-.92),Vector3(-40,20,44)],[.45,Vector3(.10,-1.02,-.88),Vector3(-34,4,14)],[.90,how.at,ready]])
	hold.position.y += .012*calm*absf(sin(_clock*2.3))
	_fist(fingers)
	_grip(1,Vector3.ZERO,Vector3.UP,-12.*_bump(t,.08,.24,.54),Vector3(0,0,46.*_bump(t,.08,.24,.74)))
	left_rig.visible = true
	var toss := _bump(t,.0,.08,.28)
	var dip := _bump(t,.30,.60,.96)
	left_rig.transform = Transform3D(_turned(Vector3(-8,8,16)+Vector3(-14,0,-10)*toss),Vector3(-.44,-.40,-.98)+Vector3(.03,.13,-.03)*toss+Vector3(-.05,-.55,.06)*dip)
	left_fingers.hold_bread(.55*(1.-toss)+.1*dip)
	var rest := left_rig.transform*Vector3(.01,.035,.0)
	var u := clampf((t-.04)/.14,0.,1.)
	var hit := Vector3(.07,.10,-1.24)
	var flying := t<float(how.fire)
	_lay(0,rest.lerp(hit,u)+Vector3.UP*.20*u*(1.-u) if flying else rest,_turned(Vector3(20-200*u*float(flying),30,10)),1. if flying or t>.56 else 0.)

## 송풍기: 누르고 있는 동안 노즐이 부르르 떨고, 뿜는 힘에 밀려 뒤로 물러난 채로 버틴다.
func _blower() -> void:
	var how: Dictionary = HOLD[id]
	var push := exp(-5.*maxf(0.,t-.02)) if t<3. else 0.
	var buzz := Vector3(sin(_clock*91.),sin(_clock*113.+1.),sin(_clock*77.+2.))*push
	var calm := _calm()
	hold.transform = Transform3D(_turned(how.turn+Vector3(3.2*_shove,0,0)+buzz*1.35+Vector3(1.1*sin(_clock*1.2),.5*sin(_clock*.8),0)*calm),
		how.at+Vector3(.006,.014,.060)*_shove+buzz*.0055+Vector3(0,.007*calm*sin(_clock*1.2-.5),0))
	_fist(fingers)
	fingers.pose(0,Vector3(26,38,28),-10.)
	_grip(1,Vector3(0,.0,-.03),Vector3(0,.12,-1),50.)

## 대포: 펑, 하고 크게 밀려나 버티다가 .45초에 묵직하게 제자리로 떨어진다. 그사이 포구에 다음 빵이 쑥 올라온다.
## 쉴 때는 어깨에 얹은 채 숨을 쉰다.
func _bazooka() -> void:
	var how: Dictionary = HOLD[id]
	var after: float = t-how.fire
	var kick := 0. if after<0. else minf(1.,after/.035)*(1.-smoothstep(.10,.45,after))
	var thud := 0. if after<.43 else sin((after-.43)*23.)*exp(-(after-.43)*8.5)
	var breath := sin(_clock*1.55)*_calm()
	hold.transform = Transform3D(_turned(how.turn+Vector3(17.*kick-4.*thud+.9*breath,0,-4.*kick)),how.at+Vector3(.02*kick,.05*kick-.026*thud+.010*breath,.22*kick+.012*thud))
	_fist(fingers)
	fingers.pose(1,FIST*(.55+.35*_bump(t,0.,.05,.30)))
	_grip(1,Vector3(0,-.03,.02),Vector3(0,1,.18),-42.)
	var load := smoothstep(.26,.45,after)
	var pop := load+.25*sin(PI*load)
	var ready := t<float(how.fire)
	_lay(0,hold.transform*(Vector3(-.004,.455,-.30 if not ready else -.62).lerp(Vector3(-.004,.455,-.62),pop if not ready else 1.)*model.scale.x),
		hold.basis*_turned(Vector3(0,90,0) if _loaves[0].get_meta("long") else Vector3(90,0,20)),1. if ready or after>.26 else 0.)

## 드론 조종기: 두 엄지로 막대를 밀고, 단추를 누를 때마다 까딱한다.
func _remote() -> void:
	var how: Dictionary = HOLD[id]
	var tap := _bump(t,0.,.05,.26)
	hold.transform = Transform3D(_turned(how.turn+Vector3(-5.*tap,2.*sin(_clock*1.7),0)),how.at+Vector3(0,-.012,.01)*tap)
	# 안테나 끝의 불빛: 평소에는 초록이 천천히, 부를 때는 노랑이 다다닥 깜빡인다
	var call := t<.62
	for i in _lamps.size():
		var on: bool = fposmod(_clock*8.+i*.5,1.)<.5 if call else fposmod(_clock*.8+i*.5,1.)<.22
		_lamps[i].visible = on
		for glow: MeshInstance3D in _lamps[i].get_children():
			var paint: StandardMaterial3D = glow.material_override
			paint.albedo_color = Color(LAMPS[int(call)],paint.albedo_color.a)
	left_rig.visible = true
	for hand: DioramaBuilder.Fingers in [fingers,left_fingers]:
		var right := hand==fingers
		hand.pose(0,Vector3(-2,4,6)+Vector3(7,14,12)*(tap if right else .22*sin(_clock*2.3)))
		for i in range(1,5):
			hand.pose(i,Vector3(12,18,12))
	_touch(1,Vector3(.36,.02,.04),Vector3(0,0,-42))
	_touch(0,Vector3(-.36,.02,.04),Vector3(0,0,42))

## 호출 단추: 투명 덮개를 닫아 두었다가 쏠 때 딸깍 열고 손바닥으로 쾅 누른다. 이어 누르는 동안에는 열어 두고, 쉬면 닫힌다.
func _button() -> void:
	var how: Dictionary = HOLD[id]
	var press := smoothstep(.48,.60,t)*(1.-smoothstep(.72,1.05,t))
	var lift := smoothstep(.13,.38,t)*(1.-smoothstep(.48,.60,t))
	model.get_node("Move").rotation.x = deg_to_rad(lerpf(LID_SHUT,LID_OPEN,_lid))
	Gear.morph(model,"Press",press)
	var jolt := 0. if t<.60 else sin((t-.60)*46.)*exp(-(t-.60)*12.)
	var tick := maxf(0.,_lid-1.)                       # 덮개가 끝까지 젖혀지며 손까지 툭 전해진다
	var raise := _bump(t,0.,.31,.95)
	hold.transform = Transform3D(_turned(how.turn+Vector3(-6.*raise+3.*jolt-14.*tick,0,0)),how.at+Vector3(0,.092*raise-.03*press+.012*jolt+.05*tick,.07*raise))
	left_rig.visible = true
	left_fingers.hold_bread(.2)
	_touch(0,Vector3(-.36,-.12,.05),Vector3(-72,0,34))
	_fist(fingers,1.1)
	var over := hold.transform*(Vector3(0,.19-.09*press,0)*model.scale.x)
	rig.transform = Transform3D(_turned(Vector3(-6,-16,-10)-Vector3(0,0,10)*lift),
		over+Vector3(-.02,.155,.05)+Vector3(.33,-.03,.07)*(1.-press)*(1.-lift)+Vector3(.16,.095,-.03)*lift)

## 덮개의 각도(도). 0이면 받은 모델이 서 있던 각도다.
const LID_SHUT := 71.
const LID_OPEN := -24.
const LID_WAIT := 1.6                    # 마지막으로 누르고 이만큼 쉬면 닫는다

## 열 때는 용수철처럼 튀어 오르고, 닫힐 때는 제 무게로 떨어져 한 번 튄다.
func _swing_lid(delta: float) -> void:
	var open := (_lid_up or t>=.13) and _since<LID_WAIT
	if open!=_lid_up:
		_lid_up = open
		Sfx.cue("phone_tab_tap",-8. if open else -13.,1.7 if open else 1.35,60)
	var steps := ceili(delta/.006)
	var dt := delta/maxi(1,steps)
	for i in steps:
		if open:
			_lid_v += ((1.-_lid)*2600.-_lid_v*52.)*dt
		else:
			_lid_v -= (18.+30.*(1.-_lid))*dt
		_lid += _lid_v*dt
		if _lid<0.:
			_lid = 0.
			_lid_v = -_lid_v*.26 if _lid_v<-1.2 else 0.
