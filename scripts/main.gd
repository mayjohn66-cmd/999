extends Node3D
## 구포구청 앞 광장, 장면 하나 (v6.2 · ADR-042).
## 타이틀 → 47번째 불합격 문자 → 광장을 걸어 다니며 먹이 주기. 날짜도 화면 전환도 없다.
## 여기서는 카메라와 입력만 나눠 준다. 규칙은 GameState, 비둘기와 먹이는 SwarmSim, 동물 동료는 friends, 화면은 PlazaHud.

const TITLE_EYE := Vector3(0,2.85,11.75)
const SMS_SECONDS := 5.2
const THOUGHT := "…47번째 탈락이네. 에라 모르겠다, 비둘기나 먹이자. 10억 마리 모으면 시장도 항복하겠지."

const PULSE := .35                  # 휘파람을 불면 화각이 살짝 벌어졌다 돌아오는 시간
const PULSE_DEG := 2.5

const Player = preload("res://scripts/plaza_player.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const Santa = preload("res://scripts/santa.gd")
const Ending = preload("res://scripts/ending_scene.gd")
## [낮, 황금빛] 하늘 위, 지평선, 땅 지평선, 둘레 빛, 햇빛, 광장 칠
const LIGHTS := [["#48a9e6","#ff9a70"],["#d8f3ff","#fff2c0"],["#b7e4c7","#ffe6b4"],["#fff6e8","#fff2dc"],["#fff5df","#ffe4b8"],["#ffffff","#fff3dc"]]

var camera: Camera3D
var player := Player.new()
var hands := preload("res://scripts/hands.gd").new()
var swarm := SwarmSim.new()
var fx := preload("res://scripts/plaza_fx.gd").new()
var spots := preload("res://scripts/plaza_spots.gd").new()
var friends := preload("res://scripts/plaza_companions.gd").new()
var strays := preload("res://scripts/plaza_strays.gd").new()
var looks := preload("res://scripts/plaza_looks.gd").new()
var feeders := preload("res://scripts/plaza_feeders.gd").new()
var street := preload("res://scripts/plaza_street.gd").new()
var confetti := preload("res://scripts/confetti.gd").new()
var hud := PlazaHud.new()
var landmarks := {}
var ending: Node3D                # 10억 마리 장면이 진행 중이면 그 장면
var bot := false                  # 시험용: 실제 키보드와 마우스를 읽지 않는다
var bot_way := Vector2.ZERO
var bot_run := false

var _title := preload("res://scripts/title_plaza.gd").new()
var _sky := ProceduralSkyMaterial.new()
var _env := Environment.new()
var _sun := DirectionalLight3D.new()
var _gold := 0.0
var _intro := 0.0
var _stowing := false
var _glide := 0.0
var _glide_from := Transform3D.IDENTITY
var _glide_fov := 46.0
var _holding := false             # 왼쪽 단추를 누르고 있음
var _wanted := 0.0                # 조금 일찍 누른 클릭을 잠깐 기억한다
var _shake := 0.0
var _party := {}                  # 단계 축하 중: 곧 나타날 단계와 남은 시간
var _aim := {}                    # 지금 조준한 것: {label, act}
var _pulse := 0.0                  # 휘파람 화각이 남은 만큼 (1 → 0)
var _kick := 0.0                   # 지금 더해 둔 화각
var _hint_left := 0.0

func _ready() -> void:
	_setup_environment()
	landmarks = DioramaBuilder.build_plaza(self)
	camera = Camera3D.new()
	camera.near = .06
	camera.far = 220.
	camera.fov = 46.
	camera.position = TITLE_EYE
	add_child(camera)
	swarm.name = "SwarmSim"
	add_child(swarm)
	add_child(fx)
	add_child(spots)
	spots.setup(landmarks.mapo_office.get_node("../Plaza/ParkProps"),swarm,fx)
	add_child(confetti)
	add_child(looks)
	looks.setup(landmarks.mapo_office.get_node("../Plaza"),fx)
	looks.flock = swarm.flock
	add_child(street)
	street.setup(landmarks.mapo_office.get_node("../Plaza"))
	add_child(feeders)
	feeders.setup(swarm,fx)
	feeders.landed.connect(func(id: String) -> void:
		shake(.3)
		hud.celebrate("새 살포기: "+IncData.get_dispenser(id).name,"가만히 두면 저절로 먹이를 뿌려요"))
	add_child(friends)
	friends.spots = spots
	friends.feeders = feeders
	friends.setup(swarm,fx)
	friends.gifted.connect(hud.gift)
	add_child(strays)
	strays.setup(swarm,fx,friends,spots.spots)
	add_child(hands)
	hands.setup(camera,swarm)
	hands.tools.fx = fx
	hands.tools.shaken.connect(shake)
	GameState.tool_bought.connect(func(id: String) -> void:
		hud.celebrate("새 손 도구: "+IncData.get_tool(id).name,hands.tools.TIPS[id]))
	add_child(_title)
	_title.setup(camera,hands.prep)
	hud.name = "PlazaHud"
	add_child(hud)
	player.stepped.connect(func(run: bool) -> void: Sfx.play_plaza_step(run))
	hud.phone_toggled.connect(func(_open: bool) -> void: _sync_mouse())
	GameState.title_pickup_started.connect(_on_title_pickup)
	GameState.title_dismissed.connect(_on_title_dismissed)
	GameState.skin_changed.connect(func(_id: String, on: bool) -> void: Santa.set_enabled(get_tree(),on))
	GameState.companion_unlocked.connect(_on_companion)
	GameState.tier_unlocked.connect(_on_tier)
	GameState.skin_unlocked.connect(_on_skin)
	GameState.whistle_echoed.connect(_on_echo)
	GameState.title_requested.connect(func() -> void: get_tree().reload_current_scene.call_deferred())
	hands.hide_all()
	if GameState.title_active:
		_process(0.)       # 첫 화면은 _process보다 먼저 그려진다. 식빵 든 손을 미리 제자리에 놓는다
	else:
		_on_title_dismissed()

func _setup_environment() -> void:
	_sky.sky_top_color = Color(LIGHTS[0][0])
	_sky.sky_horizon_color = Color(LIGHTS[1][0])
	_sky.ground_bottom_color = Color("#6ba368")
	_sky.ground_horizon_color = Color(LIGHTS[2][0])
	_env.background_mode = Environment.BG_SKY
	_env.sky = Sky.new()
	_env.sky.sky_material = _sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(LIGHTS[3][0])
	_env.ambient_light_energy = .70
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)
	# 바닥과 건물은 빛을 받지 않고(그늘은 색에 굽거나 soft_shadow로 깐다) 햇빛은 동물과 동전만 비춘다.
	# 그림자를 켜면 같은 동물을 여러 번 더 그리고 밝은 털이 하얗게 날아가므로 켜지 않는다.
	_sun.light_color = Color(LIGHTS[4][0])
	_sun.light_energy = 1.3
	_sun.rotation_degrees = Vector3(-42,-28,0)
	add_child(_sun)

## 광장을 황금빛으로 물들인다. 0 낮, 1 엔딩의 노을
func golden(amount: float) -> void:
	if is_equal_approx(amount,_gold):
		return
	_gold = amount
	var c: Array[Color] = []
	for row: Array in LIGHTS:
		c.append(Color(row[0]).lerp(Color(row[1]),amount))
	_sky.sky_top_color = c[0]
	_sky.sky_horizon_color = c[1]
	_sky.ground_horizon_color = c[2]
	_sky.sky_curve = lerpf(.15,.60,amount)
	_env.ambient_light_color = c[3]
	_sun.light_color = c[4]
	landmarks.mapo_office.get_node("../Plaza/ParkProps").set_light(c[5])

## ============================================================================
## 타이틀 · 문자 인트로
## ============================================================================
func _on_title_pickup() -> void:
	_title.cancel()
	_intro = 0.
	_stowing = false
	if GameState.title_opening_sms:
		Sfx.set_sms_focus(true)
	else:
		GameState.finish_title_transition.call_deferred()

func _on_title_dismissed() -> void:
	Sfx.cue("stinger_whoosh", -9.)
	golden(0.)
	Sfx.set_sms_focus(false)
	_title.cancel()
	_title.knees.hide()
	hands.reset()
	hands.rig.rotation = Vector3.ZERO
	_party = {}
	looks.settle()
	feeders.settle()
	player.reset()
	_glide = 1.
	_glide_from = camera.transform
	_glide_fov = camera.fov
	swarm.clear()
	fx.clear()
	spots.reset()
	strays.reset()
	swarm.flock.settle(Vector3(0,0,1.2))
	friends.player = player.at
	friends.settle()
	Santa.set_enabled(get_tree(),GameState.skin_on("santa"))
	if GameState.ground_value>0:
		swarm.coins.restore(GameState.ground_value,player.at+Vector3(0,0,-3.4))
	_sync_mouse()

func _update_intro(delta: float) -> void:
	var before := _intro
	_intro += delta
	var t := _intro
	if before<.89 and t>=.89:
		Sfx.play_pocket()
	if before<.7 and t>=.7:
		Sfx.play_sms_alert()
	if t<.72:
		_title.hands(smoothstep(.06,.58,t))
	else:
		_title.knees.hide()
		hands.hide_all()
	if t>=4.2 and not _stowing:
		_stowing = true
		Sfx.play_pocket()
	hud.rejection(smoothstep(.89,1.40,t)*(1.-smoothstep(4.2,4.77,t)))
	hud.subtitle(THOUGHT if t>=1.65 and t<4.2 else "")
	if t>=SMS_SECONDS-.35:
		GameState.finish_title_transition()

## ============================================================================
## 입력
## ============================================================================
func can_act() -> bool:
	return GameState.in_play() and not hud.blocking() and not hud.cinematic

func _sync_mouse() -> void:
	if DisplayServer.get_name()=="headless" or bot:
		return
	var card: bool = ending!=null and not ending.over and ending.final()     # 마지막 카드의 단추를 눌러야 한다
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if can_act() or (hud.cinematic and not card) else Input.MOUSE_MODE_VISIBLE

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_holding = false
		_wanted = 0.

func _input(event: InputEvent) -> void:
	if GameState.title_transitioning:
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
		var skip: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE,KEY_ESCAPE]
		if (click or skip) and GameState.title_opening_sms and not _stowing:
			get_viewport().set_input_as_handled()
			if _intro<1.4:
				GameState.finish_title_transition()
			else:
				_intro = 4.2
		return
	if GameState.title_active:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE and hud.menu_open():
			get_viewport().set_input_as_handled()
			hud.close_menu()
		return
	if ending and not ending.over:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE,KEY_ESCAPE,KEY_ENTER]:
			get_viewport().set_input_as_handled()
			if ending.final():
				ending.leave()
			else:
				ending.skip()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				if hud.phone_open:
					hud.close_phone()
				else:
					hud.toggle_menu()
				_sync_mouse()
			KEY_TAB:
				get_viewport().set_input_as_handled()
				if hud.phone_open:
					hud.close_phone()
				elif can_act():
					hud.open_phone()
				_sync_mouse()

func _unhandled_input(event: InputEvent) -> void:
	if GameState.title_transitioning:
		return
	if GameState.title_active:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not hud.menu_open():
			_title.toss(2.*event.position.x/get_viewport().get_visible_rect().size.x-1.)
		return
	if event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		_holding = false
	if not can_act():
		return
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		player.turn(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
			_sync_mouse()
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				click()
			MOUSE_BUTTON_RIGHT:
				whistle()
			MOUSE_BUTTON_WHEEL_UP:
				GameState.select_step(-1)
			MOUSE_BUTTON_WHEEL_DOWN:
				GameState.select_step(1)
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		if key>=KEY_1 and key<=KEY_9:
			var list := GameState.stock_list()
			if key-KEY_1<list.size():
				GameState.select_bait(list[key-KEY_1])
		elif key==KEY_SPACE:
			click()

func press() -> void:
	_holding = true
	_wanted = .45

func _throw_if_ready(delta: float) -> void:
	_wanted -= delta
	if (_holding or _wanted>0.) and hands.can_click() and GameState.can_throw():
		_wanted = 0.
		GameState.begin_throw()

func shake(amount: float) -> void:
	_shake = maxf(_shake,amount)

func _rock(delta: float) -> void:
	if _shake>0.:
		_shake = maxf(0.,_shake-delta*1.6)
		camera.position += Vector3(randf_range(-1,1),randf_range(-1,1),0)*_shake*.12

## 조준한 것이 있으면 그것부터 만지고, 없으면 먹이를 던진다.
func click() -> void:
	if not _aim.is_empty():
		(_aim.act as Callable).call()
		return
	press()

## 휘이이익~ ♪ 비둘기와 동물 동료가 모두 모여들고 피버가 터진다. 아직 숨이 차면 휘파람 그림만 고개를 젓는다.
func whistle() -> void:
	if not GameState.do_whistle():
		hud.whistle.busy()
		return
	Sfx.play_whistle(randf_range(.97,1.05))
	hud.say("휘이이익~")
	_pulse = 1.
	fx.whistle(camera.global_position,player.look(),player.at,GameState.whistle_radius(),true)
	_gather()

## 앵무새가 휘파람을 한 번 더 따라 분다. 피버는 규칙이 이미 다시 켰다.
func _on_echo() -> void:
	var from := friends.echo()
	Sfx.play_whistle(1.32)
	fx.whistle(from,(player.at-from).normalized(),Vector3(from.x,player.at.y,from.z),GameState.whistle_radius(),true)
	_gather()

func _gather() -> void:
	swarm.flock.rally(6.,GameState.whistle_radius())
	friends.facing = player.facing()
	friends.rally()
	strays.hear()

## 처음 온 동물과 처음 온 종류의 비둘기는 오른쪽 위 폴라로이드로 알린다.
func _on_companion(id: String) -> void:
	if not GameState.title_active:
		hud.discover(id)

func _on_tier(index: int) -> void:
	if not GameState.title_active:
		hud.discover(IncData.tiers()[index].id)

func _on_skin(id: String) -> void:
	if not GameState.title_active:
		var skin := IncData.get_skin(id)
		hud.celebrate("새 스킨: "+skin.name,"구구도감에서 씌워 보세요")

## 마릿수가 새 단계에 닿았다: 광장에 새것이 생기고 모두 신이 난다.
## 폰을 보고 있었다면 닫을 때까지 기다린다. 마지막 단계는 엔딩 장면이 맡는다.
## 카드가 먼저 나오고, 카드가 물러나면 새것이 짠 하고 나타난다.
func _celebrate(stage: int) -> void:
	_party = {"stage":stage,"t":PlazaHud.CARD_SECONDS-.25}
	hud.milestone(stage)
	Sfx.play_fanfare(1.)
	Sfx.play_stinger_stamp(true)
	confetti.burst(player.at+player.facing()*4.2+Vector3.UP*.4)
	swarm.flock.cheer()
	friends.cheer()
	shake(.22)

## 10억 마리: 폰을 보고 있었어도 접고 바로 시작한다.
func _finale() -> void:
	Sfx.cue("stinger_whoosh", -9.)
	hud.close_phone()
	camera.fov -= _kick
	_pulse = 0.
	_kick = 0.
	_party = {}
	_holding = false
	_wanted = 0.
	ending = Ending.new()
	add_child(ending)
	ending.over_now.connect(func() -> void: ending = null)
	ending.start(self)
	_sync_mouse()

## 엔딩을 다 보고 광장으로 돌아온다. 카메라가 사람의 눈으로 미끄러져 돌아간다.
func end_finale() -> void:
	hud.cinematic = false
	hud.goal.snap()
	player.reset()
	_glide = 1.
	_glide_from = camera.transform
	_glide_fov = camera.fov
	_sync_mouse()

## 지금 보고 있는 것 가운데 가장 가운데에 있는 것
func _look_around() -> void:
	_aim = {}
	if can_act() and _glide<=0.:
		for from: Node3D in [strays,friends,feeders,spots,looks]:
			var seen: Dictionary = from.find(camera.global_position,player.look(),player.at)
			if not seen.is_empty() and seen.miss<_aim.get("miss",9.):
				_aim = seen
	hud.aim(_aim.get("label",""),_aim.get("lens",false))

## 동물끼리 뚫고 지나가지 않게, 겹치면 살짝 비켜서게 한다.
func _mingle(delta: float) -> void:
	var list: Array = friends.bodies()
	if strays.actor and strays.state in ["come","wait","love"]:
		list.append([strays.actor,strays.actor.girth,strays.state!="love"])
	for i in list.size():
		var a: Node3D = list[i][0]
		for k in range(i+1,list.size()):
			var b: Node3D = list[k][0]
			var d := Vector2(b.position.x-a.position.x,b.position.z-a.position.z)
			var over: float = list[i][1]+list[k][1]-d.length()
			if over<=0. or d.is_zero_approx():
				continue
			var push := d.normalized()*over*minf(.5,delta*5.)
			for row: Array in [[list[i],-push],[list[k],push]]:
				var p: Vector3 = row[0][0].position+Vector3(row[1].x,0,row[1].y)
				if row[0][2] and Ground.clear(p.x,p.z,.15):
					row[0][0].position = p

## 처음 해 보는 조작을 때맞춰 한 줄로 알려 준다.
func _next_hint() -> String:
	if not can_act():
		return ""
	if GameState.stock_total()==0:
		return ""                    # 먹이 바가 직접 알려 준다
	if GameState.count("throws")==0:
		return "왼쪽 클릭으로 먹이를 던져 보세요"
	if GameState.count("picked")==0 and not swarm.coins.items.is_empty():
		return "떨어진 동전에 다가가면 주워요   (WASD 걷기)"
	if GameState.count("throws")>=5 and GameState.count("whistles")==0:
		return "오른쪽 클릭으로 휘파람을 불면 비둘기가 모여요"
	if GameState.count("pets")==0 and GameState.can_whistle() and strays.peeking_near():
		return "수풀에서 누가 보고 있어요. 휘파람을 불어 보세요"
	return ""

## ============================================================================
## 매 프레임
## ============================================================================
func _exit_tree() -> void:
	Sfx.plaza_ambience(false)

func _process(delta: float) -> void:
	Sfx.plaza_ambience(GameState.in_play() and not GameState.paused and ending == null)
	if GameState.title_active:
		camera.position = TITLE_EYE
		camera.fov = 46.
		camera.look_at(TITLE_EYE+Vector3.FORWARD,Vector3.UP)
		if GameState.title_transitioning:
			if GameState.title_opening_sms:
				_update_intro(delta)
		else:
			hands.left_rig.hide()
			_title.advance(delta)
		return
	if GameState.paused:
		return
	if ending==null and GameState.stage>=IncData.MILESTONES.size() and not GameState.ending_seen and _glide<=0.:
		_finale()
	if ending:
		ending.advance(delta)
		if ending and not ending.over:
			_rock(delta)
			looks.player = player.at
			hands.hidden = true
			hands.advance(delta)
			return
	var act := can_act()
	var way := Vector2.ZERO
	var fast := false
	if act:
		way = bot_way if bot else Player.wish()
		fast = bot_run if bot else Input.is_physical_key_pressed(KEY_SHIFT)
	player.advance(delta,way,fast)
	camera.fov -= _kick
	player.pose(camera,delta)
	if _glide>0.:
		_glide = maxf(0.,_glide-delta/.8)
		var u := 1.-smoothstep(0.,1.,_glide)
		camera.transform = _glide_from.interpolate_with(camera.transform,u)
		camera.fov = lerpf(_glide_fov,Player.FOV,u)
	_pulse = maxf(0.,_pulse-delta/PULSE)
	_kick = PULSE_DEG*_pulse*_pulse
	camera.fov += _kick
	_rock(delta)
	_mingle(delta)
	for crowd: Node3D in [spots,friends,strays,looks,feeders]:
		crowd.player = player.at
	strays.facing = player.facing()
	friends.facing = player.facing()
	friends.eye = camera.position
	swarm.flock.guests.assign(friends.room()+strays.room()+swarm.room())
	swarm.flock.player = player.at
	swarm.flock.player_speed = player.speed()
	swarm.coins.player = player.at
	swarm.coins.pocket = camera.to_global(Vector3(0,-.34,-.62))
	swarm.coins.eye = camera.global_position
	if act:
		_throw_if_ready(delta)
		feeders.welcome(delta)
		var last := IncData.MILESTONES.size()-1
		if _party.is_empty() and GameState.stage>looks.stage and looks.stage<last:
			_celebrate(mini(GameState.stage,last))
		elif not _party.is_empty():
			_party.t -= delta
			if _party.t<=0.:
				looks.reach(_party.stage)
				Sfx.play_heart()
				Sfx.play_stinger_stamp()
				_party = {}
	_look_around()
	_hint_left -= delta
	if _hint_left<=0.:
		_hint_left = .4
		hud.guide(_next_hint())
	hands.hidden = hud.blocking() or hud.cinematic
	hands.look = player.turning
	hands.step = player.sway()
	hands.advance(delta)
