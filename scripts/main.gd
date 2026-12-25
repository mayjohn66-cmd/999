extends Node3D
## 구포구청 앞 광장, 장면 하나 (v5.5 · ADR-042).
## 타이틀 → 47번째 불합격 문자 → 광장을 걸어 다니며 먹이 주기. 날짜도 화면 전환도 없다.
## 여기서는 카메라와 입력만 나눠 준다. 규칙은 GameState, 새와 먹이는 SwarmSim, 화면은 PlazaHud.

const TITLE_EYE := Vector3(0,2.85,11.75)
const SMS_SECONDS := 5.2
const THOUGHT := "…47번째 탈락이네. 에라 모르겠다, 비둘기나 먹이자. 10억 마리 모으면 시장도 항복하겠지."

const Player = preload("res://scripts/plaza_player.gd")

var camera: Camera3D
var player := Player.new()
var hands := preload("res://scripts/hands.gd").new()
var swarm := SwarmSim.new()
var hud := PlazaHud.new()
var landmarks := {}
var bot := false                  # 시험용: 실제 키보드와 마우스를 읽지 않는다
var bot_way := Vector2.ZERO
var bot_run := false

var _title := preload("res://scripts/title_plaza.gd").new()
var _intro := 0.0
var _stowing := false
var _glide := 0.0
var _glide_from := Transform3D.IDENTITY
var _glide_fov := 46.0
var _holding := false             # 왼쪽 단추를 누르고 있음
var _wanted := 0.0                # 조금 일찍 누른 클릭을 잠깐 기억한다
var _shake := 0.0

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
	add_child(hands)
	hands.setup(camera,swarm)
	add_child(_title)
	_title.setup(camera,hands.prep)
	hud.name = "PlazaHud"
	add_child(hud)
	player.stepped.connect(func(run: bool) -> void: Sfx.play_step(1.12 if run else 1.))
	hud.phone_toggled.connect(func(_open: bool) -> void: _sync_mouse())
	GameState.title_pickup_started.connect(_on_title_pickup)
	GameState.title_dismissed.connect(_on_title_dismissed)
	GameState.title_requested.connect(func() -> void: get_tree().reload_current_scene.call_deferred())
	hands.hide_all()
	if not GameState.title_active:
		_on_title_dismissed()

func _setup_environment() -> void:
	var paint := ProceduralSkyMaterial.new()
	paint.sky_top_color = Color("#48a9e6")
	paint.sky_horizon_color = Color("#d8f3ff")
	paint.ground_bottom_color = Color("#6ba368")
	paint.ground_horizon_color = Color("#b7e4c7")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = paint
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff6e8")
	env.ambient_light_energy = .50
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff5df")
	sun.light_energy = .96
	sun.rotation_degrees = Vector3(-42,-28,0)
	sun.shadow_enabled = true
	add_child(sun)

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
	Sfx.set_sms_focus(false)
	_title.cancel()
	_title.knees.hide()
	hands.reset()
	hands.rig.rotation = Vector3.ZERO
	player.reset()
	_glide = 1.
	_glide_from = camera.transform
	_glide_fov = camera.fov
	swarm.clear()
	swarm.flock.settle(Vector3(0,0,1.2))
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
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if can_act() or hud.cinematic else Input.MOUSE_MODE_VISIBLE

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
				press()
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
			press()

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

## ============================================================================
## 매 프레임
## ============================================================================
func _process(delta: float) -> void:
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
	var act := can_act()
	var way := Vector2.ZERO
	var fast := false
	if act:
		way = bot_way if bot else Player.wish()
		fast = bot_run if bot else Input.is_physical_key_pressed(KEY_SHIFT)
	player.advance(delta,way,fast)
	player.pose(camera,delta)
	if _glide>0.:
		_glide = maxf(0.,_glide-delta/.8)
		var u := 1.-smoothstep(0.,1.,_glide)
		camera.transform = _glide_from.interpolate_with(camera.transform,u)
		camera.fov = lerpf(_glide_fov,Player.FOV,u)
	if _shake>0.:
		_shake = maxf(0.,_shake-delta*1.6)
		camera.position += Vector3(randf_range(-1,1),randf_range(-1,1),0)*_shake*.12
	swarm.flock.player = player.at
	swarm.flock.player_speed = player.speed()
	swarm.coins.player = player.at
	swarm.coins.pocket = camera.to_global(Vector3(0,-.34,-.62))
	if act:
		_throw_if_ready(delta)
	hands.hidden = hud.blocking() or hud.cinematic
	hands.look = player.turning
	hands.step = player.sway()
	hands.advance(delta)
