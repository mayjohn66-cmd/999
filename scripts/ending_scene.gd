extends Node3D
## 10억 마리 엔딩 (docs/animation_spec.md 4장). 사선 셔터가 "10억 마리!"를 찍고, 열리는 순간부터 13초가 흐른다.
##   0~3초   enter  시장님이 뒷짐을 지고 광장 한가운데로 걸어 나와, 둘러보며 헛기침한다
##   3~6초   shock  온 광장이 날아오른다. 화들짝 물러선 시장님 위로 하늘이 비둘기로 덮인다
##   6~10초  bury   여덟 종이 와르르 쏟아져 버둥대는 시장님을 파묻는다
##   10~13초 yield  더미 꼭대기로 백기가 쑥 올라온다 → 맑은 하늘과 무지개, 도장
##   그 뒤    final  광장이 만화지의 왼쪽 칸으로 오므라들고 결과 네 컷이 끼어든다 (ui/result_page.gd)
## main이 매 프레임 advance()를 부른다. 그동안 카메라와 시장님은 이 장면이 맡는다.

const Pile = preload("res://scripts/pigeon_pile.gd")
const Card = preload("res://scripts/ui/ending_card.gd")
const Page = preload("res://scripts/ui/result_page.gd")
const Stinger = preload("res://scripts/ui/stinger.gd")
const SPOT := Vector3(0,.16,-8.5)         # 광장 한가운데. 여기서 파묻힌다
const WALK := 2.75                         # 걸어 들어오는 거리(m)
const WALK_LONG := 2.05
const BACK := .55                          # 화들짝 물러서는 거리(m)
const HOLD := .74                          # 셔터가 "10억 마리!"를 더 보여 주는 시간
const SHOCK := 3.
const BURY := 6.
const YIELD := 10.
const STAMP := 11.5
const FINAL := 12.4
## 걸으며 둘러보는 고개: [초, 왼쪽(-)과 오른쪽(+)]
# 헛기침 두 번이 끝날 때까지 고개를 주먹 쪽에 둔 뒤 광장을 훑는다.
const LOOK := [[0.,0.],[.38,-.76],[.56,-.76],[.88,-.26],[1.16,-.26],[1.65,.78],[1.79,.78],[2.24,-.36],[2.40,-.36],[2.84,0.]]
## 카메라: [자리, 바라보는 곳, 화각]. SPOT에서 잰다
const MEDIUM := [Vector3(-.34,1.24,3.45),Vector3(-.02,1.26,.4),36.]
const JOLT := [Vector3(-.34,1.18,3.75),Vector3(-.02,1.36,.3),47.]   # 화들짝 늘어난 머리까지 담게 확 물러난다
const WIDE := [Vector3(-.9,.52,8.6),Vector3(.1,4.9,-1.),66.]
const HEAP := [Vector3(-1.9,1.0,5.9),Vector3(.05,1.25,0),44.]
const TOP := [Vector3(.45,1.95,3.3),Vector3(.02,2.12,0),41.]
const POSTER := [Vector3(1.15,1.15,4.0),Vector3(2.1,2.6,-3.),60.]
const PLACARD := [Vector3(0,1.6,8.5),Vector3(0,1.6,-1.5),55.]       # 결과 페이지의 왼쪽 칸: 본관과 새 더미를 정면에서
const SEAT := Vector2(.286,.79)            # 그때 정면이 화면에서 놓이는 자리 (왼쪽 칸의 가운데). 카메라를 돌리지 않고 렌즈만 민다
const CEILING := 9.                       # 하늘을 덮은 떼의 높이(m)

var book := {}                    # 마지막 날의 장부 (GameState.end_day)
var card := Card.new()
var page := Page.new()
var pile := Pile.new()
var over := false                 # 첫 화면으로 돌아가는 중
var phase := "cover"
var _m: Node3D
var _mayor: Node3D
var _shutter := Stinger.new()
var _staged := false              # 셔터 뒤에서 무대를 다 차렸다
var _rolling := false             # 셔터가 열렸다
var _t := 0.0
var _cues: Array = []
var _next := 0
var _shot := {}
var _want := {"shout":0.,"panic":0.,"tremble":0.,"proud":1.,"struggle":0.}
var _wing_wait := 0.0
var _foot := 0
var _motions: Array[Tween] = []
var _stamped := false
var _ceiling := MeshInstance3D.new()      # 하늘을 덮은 떼 (모형으로 나는 새들의 뒤를 채운다)
var _crowd := ShaderMaterial.new()
var _cover := 0.0

func start(main: Node3D) -> void:
	_m = main
	_m.hud.cinematic = true
	_m.sky.still = true
	_m.swarm.flock.summon()           # 평소에는 안 그리던 새까지 온 광장을 채운다
	Sfx.stop_music(.4)
	_cues = [
		[.45,_ahem],
		[1.45,_ask],
		[2.55,_shut_up],
		[2.70,_darken],
		[SHOCK,_burst],
		[SHOCK+.72,_reveal],
		[SHOCK+1.35,_wings],
		[BURY-1.10,pile.pour],
		[SHOCK+2.1,_wings],
		[BURY-.15,_close_in],
		[BURY+.05,_first_bird],
		[BURY+.60,_avalanche],
		[BURY+2.7,_sink],
		[BURY+3.45,_hush],
		[BURY+3.7,_stir],
		[YIELD,_top],
		[YIELD+.25,_white_flag],
		[YIELD+.45,_fanfare],
		[YIELD+.95,_pull_back],
		[STAMP,_stamp],
		[FINAL,_finale],
	]
	add_child(_shutter)
	_shutter.layer = 40
	_shutter.covered.connect(_set_stage)
	_shutter.play("10억 마리!","1,000,000,000 PIGEONS",HOLD)

## 셔터가 다 덮은 동안: 시장님과 새를 제자리에 두고 카메라를 옮긴다.
func _set_stage() -> void:
	_staged = true
	_m.hud.add_child(card)
	_m.hud.add_child(page)
	page.done.connect(to_title)
	add_child(pile)
	pile.setup(SPOT)
	pile.landed.connect(_on_landed)
	pile.crown_at = _crown
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE*120.
	_crowd.shader = preload("res://scripts/swarm_ceiling.gdshader")
	_crowd.render_priority = -10
	_ceiling.mesh = sheet
	_ceiling.material_override = _crowd
	_ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ceiling.position = SPOT+Vector3.UP*CEILING
	add_child(_ceiling)
	if _m.looks.stage<8:
		_m.looks.reach(8)
	_m.looks.staged = true
	_m.looks.hush()
	_m.looks.open_doors(1.)
	_hide_others()
	_m.swarm.flock.settle(SPOT+Vector3(0,0,.5))
	_mayor = _m.looks.mayor
	_mayor.halt()
	_mayor.show()
	_mayor.armed = false
	_mayor.megaphone = 0.
	_mayor.surrender = 0.
	for key: String in _want:
		_mayor.set(key,_want[key])
	_mayor.position = SPOT+Vector3(0,0,BACK-WALK)
	_mayor._last_at = _mayor.position
	_foot = int(_mayor._phase/PI)
	_cut("enter",_from(MEDIUM,Vector3(-.14,.02,.55)),MEDIUM,2.4)
	_act()
	_film(0.)

func skip() -> void:
	if phase in ["cover","final"] or _t<1.:
		return
	Sfx.stop_finale_cues()
	Sfx.cue("stinger_whoosh", -9.)
	for motion in _motions:           # 건너뛰기 전의 움직임이 마무리 장면을 흔들지 않게
		motion.kill()
	_t = FINAL
	_next = _cues.size()
	_mayor.position = SPOT
	for key: String in _want:
		_want[key] = 0.
		_mayor.set(key,0.)
	_clear_up(0.)
	pile.finish()
	_raise_flag(true)
	_cut("yield",POSTER,POSTER,1.)
	_win()
	_finale()

func _motion() -> Tween:
	var motion := create_tween()
	_motions.append(motion)
	return motion

## 결과 페이지가 펼쳐졌다.
func final() -> bool:
	return page.on()

## Space · Enter · Esc: 결과를 끝까지 보여 주고, 다 보았으면 첫 화면으로
func press() -> void:
	page.press()

func advance(delta: float) -> void:
	if over:
		return
	if not _rolling:
		_rolling = _staged and _shutter.opening()
		if not _rolling:
			if _staged:
				_film(0.)         # 덮인 동안에도 흔들림이 카메라에 쌓이지 않게
			return
	_t += delta
	while _next<_cues.size() and _cues[_next][0]<=_t:
		_next += 1
		(_cues[_next-1][1] as Callable).call()
	for key: String in _want:
		_mayor.set(key,move_toward(_mayor.get(key),_want[key],delta*(9. if key=="shout" else 6.)))
	_act()
	_mayor.advance(delta)
	_place()
	pile.quake = move_toward(pile.quake,0.,delta*1.4)
	pile.advance(delta)
	card.advance(delta)
	page.advance(delta)
	card.visible = page.framed()<1.
	if _ceiling.visible:
		_crowd.set_shader_parameter("clock",_t)
		_crowd.set_shader_parameter("amount",_cover)
	_film(delta)

## 시장님이 서 있을 자리와 바라볼 곳
func _act() -> void:
	if phase!="enter":
		return
	var side := _track(LOOK,_t)
	_mayor.yaw = PI+.22*side
	_mayor.gaze_at = _mayor.position+Vector3(0,_mayor.tall*.8+.2,0)+Vector3(0,0,4.).rotated(Vector3.UP,side)
	_place()
	var foot := int(_mayor._phase/PI)
	if foot!=_foot:
		_foot = foot
		Sfx.cue("step_plaza",-13.,.82)

func _place() -> void:
	match phase:
		"enter":
			# 마지막 한 걸음에서 속도를 0으로 줄이되 도착 위치와 시각은 유지한다.
			const BRAKE := .36
			var left := clampf(WALK_LONG-_t,0.,WALK_LONG)
			var remaining := left-BRAKE*.5 if left>BRAKE else left*left/(2.*BRAKE)
			_mayor.position = SPOT+Vector3(0,0,BACK-WALK*remaining/(WALK_LONG-BRAKE*.5))
			_m.swarm.flock.guests.assign([Vector4(_mayor.position.x,.16,_mayor.position.z,.55),
				Vector4(SPOT.x+MEDIUM[0].x,.16,SPOT.z+MEDIUM[0].z,.7)])
		"shock":
			var u := clampf((_t-SHOCK)/.28,0.,1.)
			_mayor.position = SPOT+Vector3(0,0,BACK*(1.-u)*(1.-u))
		_:
			_mayor.position = SPOT

static func _track(keys: Array, at: float) -> float:
	for k in keys.size()-1:
		if at<keys[k+1][0]:
			return lerpf(keys[k][1],keys[k+1][1],smoothstep(keys[k][0],keys[k+1][0],at))
	return keys[-1][1]

# ---------------------------------------------------------------------------
# 카메라
# ---------------------------------------------------------------------------
static func _from(a: Array, shift: Vector3, wider := 0.) -> Array:
	return [a[0]+shift,a[1],a[2]+wider]

## a에서 b로 옮겨 가는 한 컷
func _cut(id: String, a: Array, b: Array, seconds: float, ease := true) -> void:
	phase = id
	_shot = {"a":a,"b":b,"long":seconds,"t":0.,"ease":ease}

## 지금 자리에서 b로 이어 옮겨 간다.
func _glide(id: String, b: Array, seconds: float, ease := true) -> void:
	_cut(id,_now(),b,seconds,ease)

func _now() -> Array:
	var u := clampf(_shot.t/_shot.long,0.,1.)
	if _shot.ease:
		u = smoothstep(0.,1.,u)
	return [(_shot.a[0] as Vector3).lerp(_shot.b[0],u),(_shot.a[1] as Vector3).lerp(_shot.b[1],u),lerpf(_shot.a[2],_shot.b[2],u)]

func _film(delta: float) -> void:
	var cam: Camera3D = _m.camera
	_shot.t += delta
	var now := _now()
	var hand := Vector3(sin(_t*1.7),sin(_t*2.3+1.),0)*.010
	cam.position = SPOT+now[0]+hand
	cam.look_at(SPOT+now[1]+hand*.5,Vector3.UP)
	cam.fov = now[2]
	if page.on():
		_slide(cam,page.framed())

## 렌즈만 옆으로 밀어 정면을 왼쪽 칸 가운데에 놓는다. 본관의 세로줄이 기울지 않는다.
func _slide(cam: Camera3D, u: float) -> void:
	var half := cam.near*tan(deg_to_rad(cam.fov*.5))
	var wide := get_viewport().get_visible_rect().size
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.size = half*2.
	cam.frustum_offset = Vector2((.5-SEAT.x)*wide.x/wide.y,SEAT.y-.5)*half*2.*u

# ---------------------------------------------------------------------------
# 0~3초  당당한 등장
# ---------------------------------------------------------------------------
func _ahem() -> void:
	_mayor.clear_throat()

func _ask() -> void:
	card.say("아니, 중앙 광장이 왜 이래?!",_head)
	_want.shout = .75
	Sfx.play_scene("rant",-7.,1.04)

func _shut_up() -> void:
	_want.shout = 0.

## 시장님의 머리 위. 말풍선이 가리킨다.
func _head() -> Vector3:
	return _mayor.crown()+Vector3.UP*.07

func _crown() -> Vector3:
	return _mayor.crown()

## 어디선가 그늘이 진다.
func _darken() -> void:
	_motion().tween_property(_m.sky,"gloom",1.,1.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# ---------------------------------------------------------------------------
# 3~6초  군단을 보고 경악
# ---------------------------------------------------------------------------
func _burst() -> void:
	_glide("shock",JOLT,.10)
	card.hush()
	_m.swarm.flock.guests.clear()
	_m.swarm.flock.launch(true,SPOT)
	_motion().tween_property(self,"_cover",1.,2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_mayor.startle()
	_mayor.hop(.10)
	_mayor.yaw = PI
	_mayor.gaze_at = SPOT+Vector3(.5,7.,3.2)
	_want.proud = 0.
	_want.panic = 1.
	_want.tremble = 1.
	Sfx.play_shockwave()
	Sfx.play_scene("gasp",-4.)
	Sfx.cue("wing_flap_flock",-2.)
	Sfx.play_music("panic",false)
	_m.shake(.45)
	_m.fx.bang(SPOT+Vector3(.46,1.70,.3))
	for x: float in [-1.6,0.,1.6]:
		_m.fx.feathers(SPOT+Vector3(x,.9,1.1),6)

func _wings() -> void:
	Sfx.cue("wing_flap_flock",0.,randf_range(.88,1.06))

## 멀찍이 물러나면 하늘이 온통 비둘기다.
func _reveal() -> void:
	_wings()
	Sfx.cue("pigeon_swarm_roar",-11.)
	_glide("shock",WIDE,1.35)

# ---------------------------------------------------------------------------
# 6~10초  비둘기 산에 파묻힘
# ---------------------------------------------------------------------------
func _close_in() -> void:
	_cut("bury",_from(HEAP,Vector3(.25,-.12,-.9)),HEAP,3.6)

## 첫 새는 벗어진 머리 위에 톡 앉는다. 시장님은 얼어붙는다.
func _first_bird() -> void:
	Sfx.play_scene("pop",-5.,1.25)
	_want.tremble = 0.
	_mayor.tremble = 0.
	card.say("구?",func() -> Vector3: return _mayor.crown()+Vector3.UP*.42,30)

func _avalanche() -> void:
	card.hush()
	_want.struggle = 1.
	_want.shout = .9
	Sfx.cue("pigeon_swarm_roar",-6.)
	Sfx.play_scene("howl",-10.,1.15)
	Sfx.play_shockwave()
	_m.shake(.35)

func _on_landed(count: int) -> void:
	if phase!="bury":
		return
	_m.shake(minf(.30,.045*count))
	if randf()<.30:
		Sfx.play_scene("thud",-13.,randf_range(1.1,1.7))
	if randf()<.62:
		_m.fx.feathers(SPOT+Vector3(randf_range(-1.6,1.6),randf_range(.5,2.0),randf_range(.4,1.4)),randi_range(1,3))

## 다 덮여 가면 버둥거림도 잦아든다.
func _sink() -> void:
	_want.struggle = .35
	_want.shout = 0.

func _hush() -> void:
	_want.struggle = 0.
	_mayor.hide()
	Sfx.stop_music(.05)
	Sfx.stop_finale_cues()
	Sfx.play_coo()

func _stir() -> void:
	pile.quake = 1.
	Sfx.play_rummage()
	_m.fx.feathers(SPOT+Vector3(randf_range(-.6,.6),1.8,.9),3)

# ---------------------------------------------------------------------------
# 10~13초  백기 항복
# ---------------------------------------------------------------------------
func _top() -> void:
	_cut("yield",_from(TOP,Vector3(0,-.04,.3)),TOP,1.4)
	_clear_up(1.1)

## 소용돌이가 걷히고 새들은 땅과 지붕에 내려앉는다.
func _clear_up(seconds: float) -> void:
	_ceiling.hide()
	_m.swarm.flock.settle(SPOT+Vector3(0,0,1.5))
	_m.swarm.flock.guests.assign([Vector4(SPOT.x,.16,SPOT.z,2.5)])
	if seconds>0.:
		_motion().tween_property(_m.sky,"gloom",0.,seconds).set_trans(Tween.TRANS_SINE)
	else:
		_m.sky.gloom = 0.

func _white_flag() -> void:
	pile.part()
	pile.quake = 1.
	Sfx.play_scene("pop",-3.)
	_m.fx.stars(SPOT+Vector3(.1,2.6,.2),7,Color("#ffffff"),1.8)
	_m.fx.feathers(SPOT+Vector3(0,2.05,.3),6)
	_raise_flag(false)

## 더미 속의 손이 백기를 쑥 내민다. 몸은 새들에 가려 보이지 않는다.
func _raise_flag(instant: bool) -> void:
	_mayor.show()
	_mayor.yaw = PI
	_mayor.gaze_at = Vector3(0,-99,0)
	_mayor.surrender = 1.
	_mayor.limp = 1.
	_mayor.flag_size = 1.55
	_mayor.sprout = .54
	if not instant:
		_mayor.sprout = -.85
		_motion().tween_property(_mayor,"sprout",.54,.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## 두 번째로 크게 울리는 자리가 1초 뒤라, 도장이 찍히는 순간과 맞물린다.
func _fanfare() -> void:
	Sfx.cue("ending_surrender_fanfare",-7.)

func _pull_back() -> void:
	_glide("yield",POSTER,1.35)

func _stamp() -> void:
	card.stamp(PackedStringArray(["광장 점령 완료!","클리어!"]))
	_win()

func _win() -> void:
	if _stamped:
		return
	_stamped = true
	card.skippable = false
	GameState.note_ending()           # 하늘에 무지개가 뜬다
	_m.looks.reach(IncData.MILESTONES.size())
	Sfx.play_stamp()
	Sfx.play_stinger_stamp(true)
	Sfx.play_music("victory",false)
	_m.shake(.35)
	_m.confetti.burst(SPOT+Vector3(-1.2,1.6,1.6),8.,6.)
	_m.confetti.burst(SPOT+Vector3(3.4,1.2,.6),8.,7.)

func _finale() -> void:
	card.close()
	page.open(book)
	_glide("final",PLACARD,Page.OPEN)
	Sfx.play_paper_swipe()
	_m._sync_mouse()

## [타이틀로]: 저장하고 첫 화면으로 간다.
func to_title() -> void:
	if over:
		return
	over = true
	Sfx.stop_finale_cues()
	Sfx.play_music("park")
	GameState.return_to_title()

## 동물 동료와 이웃, 떨어진 동전은 장면 뒤로 물러난다. 첫 화면으로 돌아가면 광장을 새로 차린다.
func _hide_others() -> void:
	for crowd: Node3D in [_m.friends,_m.strays,_m.swarm.coins]:
		crowd.hide()
		crowd.process_mode = Node.PROCESS_MODE_DISABLED
	_m.feeders.resting = true
	_m.hands.tools.resting = true
	_m.swarm.tidy()
