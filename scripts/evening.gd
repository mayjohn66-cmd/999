extends Node3D
## 하루의 끝 (v7.4 · ADR-051). 저녁까지 남은 시간이 0이 되면 이 순서로 이어진다:
##   시장님 쫓아내기 1.5초 → 4컷 정산 → (때가 되면) 이웃의 스킬 고르기 → 구구마켓 → [광장 나가기] → 다음 날 아침
## 쫓아내기는 광장에서 벌어지고(카메라만 빌린다), 그 뒤로는 아침까지 광장이 멈춰 있다.
## 명세: docs/animation_spec.md §5.D

enum {NONE, CHASE, PAGE, TALK, MARKET, LEAVE}

const Mayor = preload("res://scripts/mayor_actor.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const Player = preload("res://scripts/plaza_player.gd")
const Comic = preload("res://scripts/ui/comic.gd")
const DayPage = preload("res://scripts/ui/day_page.gd")
const Stinger = preload("res://scripts/ui/stinger.gd")

const CAUGHT := .30               # 호루라기를 불고 "거기 서!!"
const CATCH := 1.15               # 코앞까지 달려왔다. 여기서부터 밀려난다
const LENGTH := 1.50
const DOOR := Vector3(0,.16,-20.2)
const RUN := Vector2(6.8,1.18)    # 달려오기 시작하는 거리와 멈추는 거리
const BACK := 2.6                 # 밀려나는 거리
const PUNCH := 26.0               # 밀려나는 동안 벌어지는 화각
const WARN := 5.0                 # 이만큼 남으면 시장님을 미리 불러 둔다 (나타나는 순간 멈칫하지 않게)

var phase := NONE
var page := DayPage.new()
var stinger := Stinger.new()
var _m: Node3D                    # main.gd
var _mayor: Mayor
var _book := {}
var _t := 0.0
var _way := Vector3.FORWARD       # 사람이 시장님을 바라보는 쪽
var _from := Basis.IDENTITY       # 쫓아내기가 시작될 때 보고 있던 쪽
var _clock := false               # 셔터가 열리는 동안은 새 하루가 흐르지 않는다
var _ink := Control.new()         # "거기 서!!"와 하얘지는 화면
var _hid: Node3D                  # 잠시 감춘, 광장에 서 있던 시장님

func setup(main: Node3D) -> void:
	_m = main
	_ink.name = "ChaseInk"
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ink.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ink.draw.connect(_draw_ink)
	_ink.hide()
	_m.hud.lay(_ink)
	_m.hud.lay(page)
	page.done.connect(_after_page)
	_m.hud.talk.closed.connect(func() -> void:
		if phase==TALK:
			_to_market())
	_m.hud.left_market.connect(_leave)
	stinger.layer = 20
	add_child(stinger)
	stinger.covered.connect(_morning)
	stinger.finished.connect(func() -> void: _clock = false)

## 저녁의 장면이 이어지는 중인지
func on() -> bool:
	return phase!=NONE

## 마우스로 누를 것이 있는 장면인지
func open() -> bool:
	return phase in [PAGE,TALK,MARKET]

## 장면 때문에 하루의 시계를 붙잡고 있는지
func holds() -> bool:
	return _clock

func _exit_tree() -> void:
	_sleep(false)

## 정산지가 화면을 다 덮은 동안은 광장을 그리지 않는다.
func _sleep(asleep: bool) -> void:
	if is_inside_tree() or not asleep:
		var view := _m.get_viewport() if _m and _m.is_inside_tree() else null
		if view:
			view.disable_3d = asleep

## 타이틀로 돌아가거나 저장을 새로 읽었다.
func clear() -> void:
	phase = NONE
	_clock = false
	_ink.hide()
	page.close()
	_dismiss()
	_sleep(false)
	_m.hud.evening = false
	_m.hud.cinematic = false

## ---------------------------------------------------------------------------
## 시장님 쫓아내기
## ---------------------------------------------------------------------------
## 하루가 끝났다. result는 오늘의 장부 (GameState.end_day)
func start(result: Dictionary) -> void:
	_book = result
	phase = CHASE
	_t = 0.
	_m.hud.cinematic = true
	_from = _m.camera.global_basis
	_way = _clear_way(_m.player.at)
	_call()
	_mayor.hide()
	if _m.looks.mayor and _m.looks.mayor.visible:
		_hid = _m.looks.mayor
		_hid.hide()
	_m.looks.hush()
	_ink.show()
	Sfx.play_whistle(1.45)
	Sfx.cue("whistle_call",-15.,1.52)
	_m._sync_mouse()

## 시장님을 미리 데려다 놓는다.
func _call() -> void:
	if _mayor:
		return
	_mayor = Mayor.new()
	_m.add_child(_mayor)
	_mayor.setup("mayor",DOOR,PI)
	_mayor.armed = false
	_mayor.proud = 0.
	_mayor.hide()

func _dismiss() -> void:
	if _mayor:
		_mayor.queue_free()
		_mayor = null
	if is_instance_valid(_hid):
		_hid.show()
	_hid = null

## 시장님이 곧장 달려올 수 있는 쪽. 건물 현관 쪽부터 좌우로 조금씩 돌려 본다.
func _clear_way(at: Vector3) -> Vector3:
	var home := Vector3(DOOR.x-at.x,0,DOOR.z-at.z)
	home = home.normalized() if home.length()>.5 else Vector3.FORWARD
	for turn: float in [0.,.3,-.3,.6,-.6,.95,-.95,1.3,-1.3,1.7,-1.7,2.2,-2.2,2.7,-2.7,PI]:
		var way := home.rotated(Vector3.UP,turn)
		if Ground.straight(at,at+way*RUN.x,.26):
			return way
	return home

func _chase(delta: float) -> void:
	_t += minf(delta,1./20.)
	var feet: Vector3 = _m.player.at
	var run := clampf((_t-CAUGHT)/(CATCH-CAUGHT),0.,1.)
	if _t>=CAUGHT:
		if not _mayor.visible:
			_mayor.position = _spot(feet,RUN.x)
			_mayor._last_at = _mayor.position
			_mayor.yaw = atan2(_way.x,_way.z)
			_mayor.show()
			_mayor.startle()
			_m.swarm.flock.launch()
			Sfx.play_scene("rant",-5.,1.05)
			_m.fx.puffs(_mayor.position+Vector3.UP*.1,7)
		var to := _spot(feet,lerpf(RUN.x,RUN.y,pow(run,1.15)))
		_mayor.position = to
		_mayor.gaze_at = _m.camera.global_position
		_mayor.shout = move_toward(_mayor.shout,1.,delta*9.)
		_mayor.shoo = smoothstep(.15,.45,run)
	_mayor.advance(delta)
	if _t>=CAUGHT and _t-delta<CAUGHT+.42 and _t>=CAUGHT+.42:       # 달리는 머리가 반짝
		_m.fx.stars(_mayor.crown(),5,Color("#fffbe0"),.8)
	if _t>=CATCH and _t-delta<CATCH:
		_m.shake(.55)
		Sfx.play_scene("thud",-2.,.9)
		Sfx.cue("stinger_whoosh",-7.,.9)
	_ink.queue_redraw()
	if _t>=LENGTH:
		_to_page()

func _spot(feet: Vector3, far: float) -> Vector3:
	var p := feet+_way*far
	p.y = maxf(feet.y-.25,Ground.height(p.x,p.z)) if Ground.open(p.x,p.z) else feet.y
	return p

## 쫓아내는 동안 카메라를 빌린다. main이 사람의 눈에 맞춘 다음에 부른다.
func look(camera: Camera3D, delta: float) -> void:
	if phase!=CHASE:
		return
	var turned := smoothstep(0.,1.,clampf(_t/(CAUGHT+.12),0.,1.))
	var shove := clampf((_t-CATCH)/(LENGTH-CATCH),0.,1.)
	shove = 1.-pow(1.-shove,2.)
	var eye := camera.global_position
	var aim := (_mayor.position if _mayor.visible else _spot(_m.player.at,RUN.x))+Vector3.UP*lerpf(1.10,1.34,smoothstep(CAUGHT,CATCH,_t))
	var want := Basis.looking_at(aim-eye,Vector3.UP)
	camera.global_basis = Basis(_from.get_rotation_quaternion().slerp(want.get_rotation_quaternion(),turned))
	camera.global_position = eye-_way*BACK*shove+Vector3.UP*.35*shove
	camera.rotate_object_local(Vector3.BACK,.10*shove)
	camera.fov = lerpf(camera.fov,Player.FOV-9.,smoothstep(CAUGHT,CATCH,_t))+PUNCH*shove
	if shove<=0. and _t>CAUGHT:                # 쿵쾅거리며 달려오는 만큼 떨린다
		camera.position += Vector3(sin(_t*71.),cos(_t*59.),0.)*.012*smoothstep(CAUGHT,CATCH,_t)

func _draw_ink() -> void:
	var full := _ink.size
	if _mayor and _mayor.visible and _t<LENGTH-.1:
		var eye: Camera3D = _m.camera
		var head := _mayor.crown()+Vector3.UP*.16+eye.global_basis.x*.24
		if not eye.is_position_behind(head):
			_angry(eye.unproject_position(head),clampf(34.*3.4/maxf(.8,eye.global_position.distance_to(head)),10.,58.))
	var in_ := clampf((_t-.06)/.16,0.,1.)
	if in_>0.:
		var shiver := Vector2(sin(_t*83.),cos(_t*71.))*2.5*(1.-smoothstep(.3,.6,_t))
		var sign_ := Comic.sticker("fweet" if _t<CAUGHT+.18 else "stop")
		var pop := Comic.back(clampf((_t-(0. if _t<CAUGHT+.18 else CAUGHT+.18))/.14,0.,1.))
		var box := Comic.inside(sign_,Vector2(full.x*.5+388.,148.),maxf(1.,236.*pop))
		_ink.draw_texture_rect(sign_,box,false)
		Comic.cry(_ink,"거기 서!!",Vector2(full.x*.5-34.,128.)+shiver,104,-.07,Color.WHITE,lerpf(.4,1.,Comic.back(in_)))
	var white := smoothstep(CATCH+.10,LENGTH-.02,_t)
	if white>0.:
		_ink.draw_rect(Rect2(Vector2.ZERO,full),Color(1,1,1,white))

## 머리 위의 화난 표시: 가운데를 등지고 휘는 굵은 붉은 줄 넷
func _angry(at: Vector2, r: float) -> void:
	r *= 1.+.14*sin(_t*26.)
	for pass_: Array in [[Comic.BLACK,r*.44],[Color("#ff3b30"),r*.24]]:
		for k in 4:
			var out := Vector2.from_angle(PI*.25+PI*.5*k-.12)
			var side := out.orthogonal()
			var line := PackedVector2Array()
			for i in 7:
				var u := i/6.*2.-1.
				line.append(at+out*r*(.34+.50*u*u)+side*r*.62*u)
			_ink.draw_polyline(line,pass_[0],pass_[1],true)
			for end: Vector2 in [line[0],line[6]]:
				_ink.draw_circle(end,pass_[1]*.5,pass_[0],true,-1,true)

## ---------------------------------------------------------------------------
## 정산 → 스킬 고르기 → 구구마켓 → 아침
## ---------------------------------------------------------------------------
func _to_page() -> void:
	phase = PAGE
	page.open(_book)
	_ink.hide()
	_dismiss()
	_m.rest_plaza()
	_sleep(true)
	_rest()

## 폰이 없는 저녁의 장면: 광장이 멈춘다.
func _rest() -> void:
	_m.hud.evening = true
	_m.hud.cinematic = true
	_m.hud.still()
	_m._sync_mouse()

func _after_page() -> void:
	if phase!=PAGE:
		return
	var due := GameState.mod_due()
	if due!="":
		phase = TALK
		_sleep(false)
		page.close()
		_m.hud.talk.open(due)
		_rest()
	else:
		_to_market()

func _to_market() -> void:
	phase = MARKET
	_sleep(false)
	page.close()
	_rest()
	_m.hud.open_phone()
	_m._sync_mouse()

## 저장해 둔 판을 이어서 한다: 오늘 아침의 구구마켓부터 연다.
func resume() -> void:
	_to_market()

func _leave() -> void:
	if phase!=MARKET:
		return
	phase = LEAVE
	stinger.play("DAY %d"%GameState.day,"CENTRAL PLAZA",.12)

## 셔터가 다 덮였다: 광장을 비우고 새 아침을 연다.
func _morning() -> void:
	if phase!=LEAVE:
		return
	phase = NONE
	_m.hud.put_phone_away()
	_m.hud.evening = false
	_m.hud.cinematic = false
	_m.hud.still()
	_m.open_plaza()
	_clock = true
	GameState.start_day()
	_m.hud.snap()
	_m._sync_mouse()

## main이 매 프레임 부른다.
func advance(delta: float) -> void:
	match phase:
		NONE:
			if GameState.day_on and GameState.day_left<WARN and not _mayor and not GameState.won():
				_call()
		CHASE:
			_chase(delta)
		PAGE:
			if not _m.hud.menu_open():
				page.advance(delta)

## Space · Enter로 넘긴다. Esc는 메뉴
func press(event: InputEventKey) -> void:
	match event.keycode:
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			if phase==PAGE and not _m.hud.menu_open():
				page.press()
		KEY_ESCAPE:
			if open():
				_m.hud.toggle_menu()
				_m._sync_mouse()
