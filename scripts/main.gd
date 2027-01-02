extends Node3D
## 중앙 광장, 장면 하나 (v7.4 · ADR-051).
## 타이틀 → 47번째 불합격 문자 → 광장의 하루(제한 시간 동안 먹이 주기) → 저녁의 정산과 구구마켓 → 다음 날 아침 → …
## 여기서는 카메라와 입력만 나눠 준다. 규칙은 GameState, 비둘기와 먹이는 SwarmSim, 동물 동료는 friends, 화면은 PlazaHud, 저녁은 evening.

const TITLE_EYE := Vector3(0,2.85,11.75)
const SMS_SECONDS := 5.2
const THOUGHT := "…47번째 탈락이네. 에라 모르겠다, 비둘기나 먹이자. 10억 마리 모으면 시장도 항복하겠지."

const PULSE := .35                  # 휘파람을 불면 화각이 살짝 벌어졌다 돌아오는 시간
const PULSE_DEG := 2.5
const WINDUP_DEG := 2.6             # 꾹 눌러 모으는 동안 화각이 이만큼 좁아졌다가 놓는 순간 확 풀린다

const Player = preload("res://scripts/plaza_player.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const Santa = preload("res://scripts/santa.gd")
const Ending = preload("res://scripts/ending_scene.gd")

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
var orbital := preload("res://scripts/orbital_call.gd").new()      # Q: 하늘에서 떨어지는 초대형 바게트
var mods := preload("res://scripts/plaza_mods.gd").new()           # 스킬 개조를 골라 달라진 휘파람과 손목
var street := preload("res://scripts/plaza_street.gd").new()
var sky := preload("res://scripts/plaza_sky.gd").new()          # 날씨, 피버의 색과 무지개
var confetti := preload("res://scripts/confetti.gd").new()
var hud := PlazaHud.new()
var evening := preload("res://scripts/evening.gd").new()        # 시장님 쫓아내기 → 정산 → 구구마켓
var landmarks := {}
var ending: Node3D                # 10억 마리 장면이 진행 중이면 그 장면
var bot := false                  # 시험용: 실제 키보드와 마우스를 읽지 않는다
var bot_way := Vector2.ZERO
var bot_run := false

var _title := preload("res://scripts/title_plaza.gd").new()
var _intro := 0.0
var _stowing := false
var _glide := 0.0
var _glide_from := Transform3D.IDENTITY
var _glide_fov := 46.0
var _holding := false             # 왼쪽 단추나 Space를 누르고 있음
var _fingers := {}                # 던지려고 누르고 있는 단추들. 마지막 하나를 놓아야 던진다
var _held := -1.0                 # 먹이를 모으며 꾹 누른 시간. 음수면 모으는 중이 아니다
var _down := 0.                   # 손이 바쁠 때부터 누르고 있은 시간
var _zoom := 0.0                  # 모으느라 좁아진 화각 (0 ~ 1)
var _wanted := 0.0                # 조금 일찍 누른 클릭을 잠깐 기억한다
var _shake := 0.0
var _book := {}                   # 마지막으로 끝난 날의 장부
var _party := {}                  # 단계 축하 중: 곧 나타날 단계와 남은 시간
var _aim := {}                    # 지금 조준한 것: {label, act}. key가 있으면 그 글쇠로만 만진다
var _pulse := 0.0                  # 휘파람 화각이 남은 만큼 (1 → 0)
var _kick := 0.0                   # 지금 더해 둔 화각
var _hint_left := 0.0
var _clock := 0.0                  # 광장의 시계. 깃발, 나무, 분수, 비둘기의 버릇이 이걸 보고 움직인다 (셰이더의 plaza_time)

func _ready() -> void:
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
	sky.fx = fx
	sky.confetti = confetti
	sky.eye = camera
	sky.props = landmarks.mapo_office.get_node("../Plaza/ParkProps")
	sky.clear = GameState.title_active
	add_child(sky)
	add_child(looks)
	looks.setup(landmarks.mapo_office.get_node("../Plaza"),fx)
	add_child(street)
	street.setup(landmarks.mapo_office.get_node("../Plaza"))
	add_child(feeders)
	feeders.setup(swarm,fx)
	feeders.landed.connect(func(id: String) -> void:
		shake(.3)
		hud.celebrate("새 살포기: "+IncData.get_dispenser(id).name,"아침마다 앞에서 E를 누르면 켜져요"))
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
	hands.pile.fx = fx
	hands.pile.shaken = shake
	add_child(orbital)
	orbital.setup(camera,swarm,fx,hands)
	orbital.shaken.connect(shake)
	orbital.struck.connect(_on_struck)
	add_child(mods)
	mods.setup(camera,swarm,fx)
	mods.shaken.connect(shake)
	mods.swooped.connect(func() -> void:
		if not orbital.falling():
			hud.boom("우르르르!!",70))
	# 저녁에 산 것은 다음 날 아침 광장에서 알려 준다
	GameState.tool_bought.connect(func(id: String) -> void:
		hud.celebrate("새 손 도구: "+IncData.get_tool(id).name,hands.tools.TIPS[id]))
	GameState.ultimate_grew.connect(func(level: int) -> void:
		if level==1:
			hud.celebrate("필살기: 궤도 바게트","Q를 누르면 하늘에서 초대형 바게트가 떨어져요"))
	add_child(_title)
	_title.setup(camera,hands.prep)
	hud.name = "PlazaHud"
	add_child(hud)
	player.stepped.connect(func(run: bool) -> void: Sfx.play_plaza_step(run))
	hud.phone_toggled.connect(func(open: bool) -> void:
		_drop()
		hands.hidden = open                       # 폰을 든 손이 따로 있다
		hands.advance(0.)
		_sync_mouse())
	add_child(evening)
	evening.setup(self)
	GameState.day_ended.connect(_on_day_ended)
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
	sky.clear = false
	Sfx.set_sms_focus(false)
	_title.cancel()
	_title.knees.hide()
	hands.rig.rotation = Vector3.ZERO
	_party = {}
	_book = {}
	evening.clear()
	looks.settle()
	var from := camera.transform
	var fov := camera.fov
	_reset_plaza(false)
	Santa.set_enabled(get_tree(),GameState.skin_on("santa"))
	# 처음이면 곧장 광장의 첫 아침으로, 이어하기면 오늘 아침의 구구마켓부터. 10억을 모은 저녁에 나갔으면 항복 장면부터 본다
	if GameState.stage>=IncData.MILESTONES.size() and not GameState.ending_seen:
		pass
	elif GameState.day==1 and GameState.money_earned==0:
		_glide = 1.
		_glide_from = from
		_glide_fov = fov
		GameState.start_day()
	else:
		evening.resume()
	_sync_mouse()

## 광장을 아침의 모습으로: 비둘기도 동전도 없고, 사람은 입구에 서 있다.
## loud면 저녁에 산 살포기가 하늘에서 쿵 떨어진다. 아니면 이미 놓여 있다.
func _reset_plaza(loud: bool) -> void:
	_glide = 0.
	_party = {}
	_shake = 0.
	_pulse = 0.
	_kick = 0.
	_zoom = 0.
	hands.reset()
	feeders.settle(loud)
	player.reset()
	player.pose(camera,1.)
	swarm.clear()
	fx.clear()
	confetti.clear()
	orbital.clear()
	spots.reset()
	strays.reset()
	swarm.flock.settle(Vector3(0,0,1.2))
	friends.player = player.at
	friends.settle()

## 새 아침 (evening이 셔터 뒤에서 부른다)
func open_plaza() -> void:
	_reset_plaza(true)
	sky.snap()                        # 어젯밤의 갠 하늘이 아니라 새 아침의 하늘로

## 정산지가 화면을 덮었다: 시장님이 쫓아낸 광장을 비운다.
func rest_plaza() -> void:
	GameState.clear_plaza()
	_reset_plaza(false)

## 하루가 끝났다. 10억 마리를 모은 날은 쫓아내는 대신 항복 장면이 시작된다.
func _on_day_ended(result: Dictionary) -> void:
	_drop()
	_book = result
	if not result.goal:
		orbital.clear()
		evening.start(result)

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
	return GameState.in_play() and GameState.day_on and not hud.blocking() and not hud.cinematic

func _sync_mouse() -> void:
	if DisplayServer.get_name()=="headless" or bot:
		return
	var buttons: bool = hud.menu_open() or evening.open() or (ending!=null and not ending.over and ending.final())     # 눌러야 할 단추가 떠 있다
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if not buttons and (can_act() or hud.toast.holding() or hud.cinematic) else Input.MOUSE_MODE_VISIBLE

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_drop()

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
				ending.press()
			else:
				ending.skip()
		return
	if hud.talk.holding() and not hud.menu_open():
		_choose(event)
		return
	if evening.on():
		if event is InputEventKey and event.pressed and not event.echo:
			get_viewport().set_input_as_handled()
			evening.press(event)
		return
	if hud.toast.holding():
		_meet(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_drop()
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

## 이웃과 이야기하는 동안: 숫자 1 · 2 · 3, 또는 ↑ ↓와 Enter. 말하는 중이면 Enter와 Space가 말을 끝까지 보여 준다.
## 마우스는 그 화면이 직접 듣는다. 다른 글쇠는 듣지 않는다.
func _choose(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	if event.echo:
		return
	var key: int = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
	if key>=KEY_1 and key<=KEY_3:
		hud.talk.choose(key-KEY_1)
	elif key>=KEY_KP_1 and key<=KEY_KP_3:
		hud.talk.choose(key-KEY_KP_1)
	elif key in [KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT]:
		hud.talk.step(1 if key in [KEY_DOWN,KEY_RIGHT] else -1)
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		hud.talk.confirm()

## 새 손님을 소개하는 동안: 클릭 · Space · Enter로 닫고, Tab으로 그 동물의 도감을 연다. 다른 단추는 듣지 않는다.
## 떼는 것은 그대로 흘려보내, 던지려고 누르고 있던 손이 눌린 채로 남지 않게 한다.
func _meet(event: InputEvent) -> void:
	if not (event is InputEventMouseButton or event is InputEventKey) or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			hud.toast.close()
	elif not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE:
				hud.toast.close()
			KEY_TAB:
				if hud.toast.ripe():
					hud.open_phone()
					_sync_mouse()

func _unhandled_input(event: InputEvent) -> void:
	if GameState.title_transitioning:
		return
	if GameState.title_active:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not hud.menu_open():
			_title.toss(2.*event.position.x/get_viewport().get_visible_rect().size.x-1.)
		return
	var finger := "mouse" if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT \
		else "space" if event is InputEventKey and event.physical_keycode==KEY_SPACE else ""
	if finger!="" and not event.pressed and _fingers.erase(finger) and _fingers.is_empty():
		release()
	if not can_act():
		return
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		player.turn(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
			_sync_mouse()
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_fingers[finger] = true
				click()
			MOUSE_BUTTON_RIGHT:
				whistle()
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		if key==KEY_SPACE:
			_fingers[finger] = true
			click()
		elif key==KEY_E:
			touch()
		elif key==KEY_Q:
			ultimate()

func press() -> void:
	_holding = true
	_wanted = .45
	_down = 0.

## 단추를 놓았다. 모으고 있었으면 모은 만큼 와르르 던진다. 송풍기는 누르는 동안 이미 뿜었다.
func release() -> void:
	_holding = false
	if _held<0.:
		return
	var n := int(GameState.charged(_held)+.0001)
	_held = -1.
	hud.cross.wind(0.,0)
	if GameState.streams() or not can_act() or GameState.begin_throw(n).is_empty():
		hands.unwind()

## 모으던 것을 그만둔다: 폰이나 메뉴를 열었거나 다른 창으로 갔다. 먹이는 줄지 않는다.
func _drop() -> void:
	_fingers.clear()
	_holding = false
	_wanted = 0.
	if _held>=0.:
		_held = -1.
		hud.cross.wind(0.,0)
		hands.unwind()

## 왼쪽 단추. 처음에는 누르고 있으면 이어서 던진다. "꾹 눌러 와르르"를 배우면 누르는 동안 모았다가 놓을 때 한꺼번에 던지고,
## 송풍기는 누르는 동안 쉬지 않고 뿜으며 점점 세진다. 손이 바쁠 때 누른 것은 잠깐 기억했다가 손이 비면 듣는다.
func _throw(delta: float) -> void:
	_wanted -= delta
	var ready: bool = hands.can_click() and GameState.can_throw() and not orbital.busy()
	var least := GameState.throw_least()
	if not (_holding and GameState.throw_most()>least):
		if _held>=0.:                          # 바람이 잦아들었다
			_held = -1.
			hud.cross.wind(0.,0)
			hands.unwind()
		if (_holding or _wanted>0.) and ready:
			_wanted = 0.
			GameState.begin_throw()
		return
	if _held<0. and not ready:
		_down += delta
		return
	_wanted = 0.
	if _held<0.:                               # 던지고 나서 바로 다시 누르고 있었으면 톡 누른 것인지 볼 것 없이 곧장 모은다
		_held = minf(_down,IncData.CHARGE_AFTER)
	_down = 0.
	_held += delta
	var now := GameState.charged(_held)
	var top := GameState.throw_most()
	var part := clampf((now-least)/(top-least),0.,1.) if top>least else 1.
	hud.cross.wind(part,int(now+.0001))
	if GameState.streams():
		if ready:
			GameState.begin_throw(int(now+.0001))
	else:
		hands.wind(maxi(0,int(now+.0001)-least),part)

func shake(amount: float) -> void:
	_shake = maxf(_shake,amount)

func _rock(delta: float) -> void:
	if _shake>0.:
		_shake = maxf(0.,_shake-delta*1.6)
		camera.position += Vector3(randf_range(-1,1),randf_range(-1,1),0)*_shake*.12

## 조준한 것이 있으면 그것부터 만지고, 없으면 먹이를 던진다.
## 살포기는 E로만 켠다. 곁에 서서 먹이를 던지던 손이 엉뚱한 것을 누르지 않게 한다.
func click() -> void:
	if not _aim.is_empty() and not _aim.has("key"):
		(_aim.act as Callable).call()
		return
	press()

## E: 조준한 것을 만진다. 뒤지기 · 쓰다듬기 · 살포기 켜기
func touch() -> void:
	if not _aim.is_empty():
		(_aim.act as Callable).call()

## Q: 하늘에서 초대형 바게트를 부른다. 아직 쉬는 중이면 먹이 바 옆의 칸이 흔들린다.
func ultimate() -> void:
	if GameState.ultimate==0:
		return
	if not GameState.can_ultimate():
		hud.baits.busy()
		return
	_drop()
	GameState.begin_ultimate()

## 콰과광! 바게트가 꽂혔다: 화면이 번쩍하고 광장의 모든 것이 들썩인다.
func _on_struck(strike: Node3D) -> void:
	if not orbital.broadcast:
		hud.boom("콰앙!!",roundi(92.*lerpf(1.,strike.bulk,.6)))
	var wave: RefCounted = strike.wave
	wave.sweep(spots.props,fx,swarm.flock)
	looks.quake(wave)
	feeders.quake(wave)
	swarm.flock.loft(wave)
	for row: Dictionary in friends.rows.values():
		wave.toss(row.actor)
	if strays.actor:
		wave.toss(strays.actor)

## 휘이이익~ ♪ 비둘기와 동물 동료가 모두 모여들고 피버가 터진다. 아직 숨이 차면 조준점의 오른쪽 반원만 붉게 흔들린다.
func whistle() -> void:
	if not GameState.do_whistle():
		hud.cross.busy()
		return
	Sfx.play_whistle(randf_range(.97,1.05))
	hud.say("휘이이익~")
	_pulse = 1.
	fx.whistle(camera.global_position,player.look(),player.at,GameState.whistle_radius())
	sky.celebrate(player.at,player.facing())
	_gather()

## 앵무새가 휘파람을 한 번 더 따라 분다. 피버는 규칙이 이미 다시 켰다.
func _on_echo() -> void:
	var from := friends.echo()
	Sfx.play_whistle(1.32)
	fx.whistle(from,(player.at-from).normalized(),Vector3(from.x,player.at.y,from.z),GameState.whistle_radius())
	_gather()

func _gather() -> void:
	swarm.flock.rally(6.,GameState.whistle_radius())
	friends.facing = player.facing()
	friends.rally()
	strays.hear()

## 처음 온 동물과 처음 온 종류의 비둘기는 광장을 멈추고 화면 가운데에 소개한다.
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
	hud.close_phone()
	camera.fov -= _kick
	_pulse = 0.
	_kick = 0.
	_party = {}
	_drop()
	orbital.clear()
	GameState.end_day()                 # 마지막 날의 장부를 적는다 (_on_day_ended)
	ending = Ending.new()
	ending.book = _book
	add_child(ending)
	ending.start(self)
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
	list.append_array(orbital.bodies())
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
	if not can_act() or orbital.busy():
		return ""
	if GameState.count("throws")==0:
		return "왼쪽 클릭으로 먹이를 던져 보세요"
	if GameState.count("picked")==0 and not swarm.coins.items.is_empty():
		return "떨어진 동전에 다가가면 주워요   (WASD 걷기)"
	if GameState.count("throws")>=5 and GameState.count("whistles")==0:
		return "오른쪽 클릭으로 휘파람을 불면 비둘기가 모여요"
	if GameState.count("ultimates")==0 and GameState.can_ultimate():
		return "Q를 누르면 하늘에서 초대형 바게트가 떨어져요"
	if GameState.dispensers.keys().any(func(id: String) -> bool: return not GameState.machine_on(id) and GameState.hand_switched(id)==0):
		return "꺼진 살포기 앞에서 E를 누르면 켜져요"
	if GameState.count("charged")==0 and GameState.can_charge():
		return "왼쪽 단추를 꾹 눌렀다 놓으면 한꺼번에 많이 던져요"
	if GameState.count("pets")==0 and GameState.can_whistle() and strays.peeking_near():
		return "수풀에서 누가 보고 있어요. 휘파람을 불어 보세요"
	return ""

## ============================================================================
## 매 프레임
## ============================================================================
func _exit_tree() -> void:
	Sfx.plaza_ambience(false)

## 화면이나 손을 빌린 장면이 이어지는 중인지. 그동안은 하루가 흐르지 않는다.
## 궤도 바게트는 호출기를 쥔 때부터 바닥에 꽂힐 때까지다. 작은 창으로 중계할 때는 그동안에도 놀 수 있어 하루가 그대로 흐른다.
func _borrowed() -> bool:
	if evening.holds() or _glide>0. or orbital.busy():
		return true
	return not orbital.broadcast and orbital.falling() \
		and (orbital.strikes.is_empty() or not orbital._queue.is_empty() or orbital.strikes.any(func(one: Node3D) -> bool: return not one._hit))

func _process(delta: float) -> void:
	Sfx.plaza_ambience(GameState.in_play() and (not GameState.paused or hud.toast.holding() or hud.talk.holding()) and ending == null)
	if not GameState.paused:
		_clock = fposmod(_clock+delta,3600.)
		RenderingServer.global_shader_parameter_set("plaza_time",_clock)
		sky.advance(delta)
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
	GameState.clock_held = _borrowed()
	evening.advance(delta)
	if GameState.paused:
		return
	if ending==null and GameState.stage>=IncData.MILESTONES.size() and not GameState.ending_seen and _glide<=0. and not orbital.falling():
		_finale()
	if ending:
		ending.advance(delta)
		_rock(delta)
		looks.player = player.at
		hands.hidden = true
		hands.advance(delta)
		return
	hud.hold_celebrations = orbital.busy() or is_instance_valid(orbital.strike)
	hud.call_focus = orbital.focus()
	var act := can_act()
	var way := Vector2.ZERO
	var fast := false
	if act:
		way = bot_way if bot else Player.wish()
		fast = bot_run if bot else Input.is_physical_key_pressed(KEY_SHIFT)
	player.advance(delta,way,fast)
	orbital.guide(player,delta)
	camera.fov -= _kick
	player.pose(camera,delta)
	var gaze: Vector2 = orbital.gaze()
	camera.rotate_object_local(Vector3.RIGHT,gaze.x)
	if _glide>0.:
		_glide = maxf(0.,_glide-delta/.8)
		var u := 1.-smoothstep(0.,1.,_glide)
		camera.transform = _glide_from.interpolate_with(camera.transform,u)
		camera.fov = lerpf(_glide_fov,Player.FOV,u)
	_pulse = maxf(0.,_pulse-delta/PULSE)
	var pull := clampf(GameState.charged(_held)/maxf(1.,GameState.throw_most()),0.,1.) if _held>0. and not GameState.streams() else 0.
	_zoom = lerpf(_zoom,pull*pull,1.-exp(-(5. if pull>0. else 16.)*delta))
	_kick = PULSE_DEG*_pulse*_pulse-WINDUP_DEG*_zoom+gaze.y
	camera.fov += _kick
	evening.look(camera,delta)
	_rock(delta)
	_mingle(delta)
	for crowd: Node3D in [spots,friends,strays,looks,feeders]:
		crowd.player = player.at
	strays.facing = player.facing()
	friends.facing = player.facing()
	friends.eye = camera.position
	swarm.flock.guests.assign(friends.room()+strays.room()+swarm.room())
	for loaf: Array in orbital.bodies():
		swarm.flock.guests.append(Vector4(loaf[0].position.x,loaf[0].position.y,loaf[0].position.z,loaf[1]))
	swarm.flock.player = player.at
	swarm.flock.player_speed = player.speed()
	swarm.coins.player = player.at
	swarm.coins.pocket = camera.to_global(Vector3(0,-.34,-.62))
	swarm.coins.eye = camera.global_position
	if not act and (_holding or _held>=0.):
		_drop()
	if act:
		_throw(delta)
		feeders.welcome(delta)
		var last := IncData.MILESTONES.size()-1
		if _party.is_empty() and not hud.hold_celebrations and GameState.stage>looks.stage and looks.stage<last:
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
	hands.stowed = orbital.stow()
	hands.advance(delta)
	orbital.hidden = hands.hidden
	orbital.look = player.turning
	orbital.step = player.sway()
	orbital.advance(delta,player.look())
