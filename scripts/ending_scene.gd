extends Node3D
## 10억 마리 엔딩. 새가 모두 날아오르고, 뛰쳐나온 구청장이 비둘기에 파묻혀 백기를 든다.
##   모임  숫자가 10억에 닿고 온 광장이 날아오른다      현관  구청장이 문을 박차고 뛰어나온다
##   호통  확성기로 외치는데 그늘이 진다                파묻힘  비둘기가 회오리치며 쏟아진다
##   정적  더미가 조용히 구구거린다 → 백기 → 항복        마무리  황금빛 광장과 기록 카드
## main이 매 프레임 advance()를 부른다. 그동안 카메라와 구청장은 이 장면이 맡는다.

signal over_now

const Pile = preload("res://scripts/pigeon_pile.gd")
const Card = preload("res://scripts/ui/ending_card.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const Shadow = preload("res://scripts/soft_shadow.gd")
const MAYOR := "구청장"
const SPOT := Vector3(.9,.16,-14.4)
## 문 안에서 계단을 내려와 광장까지 뛰는 길
const RUN := [Vector3(0,.46,-22.2),Vector3(0,.46,-20.7),Vector3(.15,.16,-19.2),SPOT]
const PACE := 3.9
const LIFT := .50                 # 항복할 때 더미 위로 가슴까지 솟는다
const FINAL := 22.4

var card := Card.new()
var pile := Pile.new()
var over := false                 # 사람에게 조작을 돌려주었다
var phase := ""
var _m: Node3D
var _mayor: Node3D
var _t := 0.0
var _cues: Array = []
var _next := 0
var _shot := {}
var _ran := -1.0
var _shade: MeshInstance3D
var _gloom := 0.0
var _lift := 0.0                  # 더미 속에서 구청장이 떠오른 높이
var _want := {"megaphone":0.,"shout":0.,"panic":0.,"surrender":0.,"tremble":0.}
var _after := 0.0
var _wing_wait := 0.0
var _motions: Array[Tween] = []

func start(main: Node3D) -> void:
	_m = main
	_m.hud.cinematic = true
	_m.hud.add_child(card)
	card.done.connect(leave)
	add_child(pile)
	pile.setup(SPOT)
	pile.landed.connect(_on_landed)
	if _m.looks.stage<8:
		_m.looks.reach(8)
	_m.looks.staged = true
	_m.looks.hush()
	_m.feeders.resting = true
	_m.hands.tools.resting = true
	_mayor = _m.looks.mayor
	_mayor.halt()
	_cues = [
		[0.,_gather],
		[1.5,_reached],
		[2.3,_take_off],
		[2.75,Sfx.play_wingbeats],[3.2,Sfx.play_wingbeats],[3.7,Sfx.play_wingbeats],
		[3.5,card.count_out],
		[4.9,_at_door],
		[5.15,_rattle],[5.5,_rattle],
		[5.85,_burst_out],
		[6.0,card.line.bind(MAYOR,"잠깐, 잠깐만요!")],
		[8.35,_speech],
		[8.95,_rant],
		[10.7,_look_up],
		[11.55,_first_bird],
		[12.35,_avalanche],
		[15.7,_silence],
		[16.3,Sfx.play_coo],[17.5,Sfx.play_coo],
		[16.9,_stir],[17.7,_stir],
		[18.4,_white_flag],
		[19.6,_surrender],
		[19.95,_stamp],
		[FINAL,_finale],
		[FINAL+.7,_proclaim],
		[FINAL+3.4,_record],
	]
	_cues.sort_custom(func(a: Array, b: Array) -> bool: return a[0]<b[0])

func skip() -> void:
	if phase=="final" or _t<1.:
		return
	Sfx.stop_finale_cues()
	Sfx.cue("stinger_whoosh", -9.)
	for motion in _motions:           # 건너뛰기 전의 움직임이 마무리 장면을 흔들지 않게
		motion.kill()
	card.count_clear()
	_t = FINAL
	while _next<_cues.size() and _cues[_next][0]<FINAL:
		_next += 1

func _motion() -> Tween:
	var motion := create_tween()
	_motions.append(motion)
	return motion

func final() -> bool:
	return card.finale

func advance(delta: float) -> void:
	if over:
		_after += delta
		_day(delta)
		pile.advance(delta)
		card.advance(delta)
		if _after>3.:
			card.queue_free()
			queue_free()
			over_now.emit()
		return
	_t += delta
	while _next<_cues.size() and _cues[_next][0]<=_t:
		_next += 1
		(_cues[_next-1][1] as Callable).call()
	for key: String in _want:
		_mayor.set(key,move_toward(_mayor.get(key),_want[key],delta*(9. if key in ["shout","surrender"] else 5.)))
	_run_out(delta)
	_mayor.advance(delta)
	if _lift!=0.:
		_mayor.position = SPOT+Vector3.UP*_lift
	pile.quake = move_toward(pile.quake,0.,delta*1.4)
	pile.advance(delta)
	if _shade:
		_shade.set_instance_shader_parameter("strength",_gloom)
	card.advance(delta)
	_film(delta)
	if phase=="rain":
		_wing_wait -= delta
		if _wing_wait<=0.:
			_wing_wait = .3
			Sfx.play_wingbeats()

# ---------------------------------------------------------------------------
# 카메라
# ---------------------------------------------------------------------------
## a에서 b로 옮겨 가는 한 컷: [자리, 바라보는 곳, 화각]
func _cut(id: String, a: Array, b: Array, seconds: float, ease := true) -> void:
	phase = id
	_shot = {"a":a,"b":b,"long":seconds,"t":0.,"ease":ease}

func _film(delta: float) -> void:
	if _shot.is_empty():
		return
	var cam: Camera3D = _m.camera
	_shot.t += delta
	var u := clampf(_shot.t/_shot.long,0.,1.)
	if _shot.ease:
		u = smoothstep(0.,1.,u)
	var a: Array = _shot.a
	var b: Array = _shot.b
	var at: Vector3 = (a[0] as Vector3).lerp(b[0],u)
	var to: Vector3 = (a[1] as Vector3).lerp(b[1],u)
	if phase=="door" and _ran>=0.:           # 뛰는 구청장을 뒷걸음질로 찍는다
		var chase := smoothstep(0.,.8,_ran)
		at.z = lerpf(at.z,_mayor.position.z+4.1,chase)
		to = to.lerp(_mayor.position+Vector3(0,.98,0),chase)
	var hand := Vector3(sin(_t*1.7),sin(_t*2.3+1.),0)*.012
	cam.position = at+hand
	cam.look_at(to+hand*.5,Vector3.UP)
	cam.fov = lerpf(a[2],b[2],u)

# ---------------------------------------------------------------------------
# 모임
# ---------------------------------------------------------------------------
func _gather() -> void:
	_m.swarm.flock.summon()           # 평소에는 안 그리던 새까지 온 광장을 채운다
	Sfx.stop_music(.4)
	Sfx.play_scene("roll",-6.)
	card.count(maxi(1,GameState.pigeons-IncData.GOAL/3),IncData.GOAL)
	_m.player.pose(_m.camera,0.)
	var cam: Camera3D = _m.camera
	var ahead: Vector3 = cam.position-cam.global_basis.z*8.
	_cut("gather",[cam.position,ahead,cam.fov],[Vector3(.3,2.5,4.6),Vector3(0,4.4,-10.),66.],3.0)

func _reached() -> void:
	Sfx.play_stinger_stamp(true)
	Sfx.play_fanfare(1.)
	_m.shake(.3)
	_m.swarm.flock.cheer()

func _take_off() -> void:
	_m.swarm.flock.launch(true)
	Sfx.play_shockwave()
	_m.shake(.5)
	for x: float in [-3.,0.,3.]:
		_m.fx.feathers(Vector3(x,1.2,-1.5),7)

# ---------------------------------------------------------------------------
# 현관
# ---------------------------------------------------------------------------
func _at_door() -> void:
	_hide_others(true)
	_m.swarm.flock.lift_ring(7.)
	Sfx.play_music("panic",false)
	_mayor.halt()
	_mayor.position = RUN[0]
	_mayor.yaw = PI
	_mayor.gaze_at = Vector3(0,-99,0)
	_mayor.hide()
	_m.looks.open_doors(0.)
	_cut("door",[Vector3(1.75,.95,-16.6),Vector3(-.1,1.35,-21.4),46.],[Vector3(1.75,.90,-12.4),Vector3(.2,1.2,-19.),50.],3.4,false)

func _rattle() -> void:
	Sfx.play_scene("thud",-9.,1.5)
	_m.shake(.12)
	var tween := _motion()
	tween.tween_method(_m.looks.open_doors,.07,0.,.18)

func _burst_out() -> void:
	Sfx.play_scene("thud",-2.)
	Sfx.play_boss_break()
	_m.shake(.5)
	_motion().tween_method(_m.looks.open_doors,0.,1.,.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_m.fx.puffs(Vector3(0,.7,-20.9),12)
	_m.fx.stars(Vector3(0,1.5,-20.8),8)
	_mayor.show()
	_ran = 0.
	_want.panic = .75

## 정해 둔 길을 달린다. 걸음은 옮겨 간 거리로 구청장이 알아서 맞춘다.
func _run_out(delta: float) -> void:
	if _ran<0. or phase!="door":
		return
	_ran += delta
	var left := _ran*PACE
	for k in RUN.size()-1:
		var a: Vector3 = RUN[k]
		var b: Vector3 = RUN[k+1]
		var long := a.distance_to(b)
		if left<long:
			_mayor.position = a.lerp(b,left/long)
			_mayor.yaw = lerp_angle(_mayor.yaw,atan2(a.x-b.x,a.z-b.z),1.-exp(-delta*10.))
			return
		left -= long
	_mayor.position = SPOT

# ---------------------------------------------------------------------------
# 호통
# ---------------------------------------------------------------------------
func _speech() -> void:
	card.line("","")
	_ran = -1.
	_mayor.position = SPOT
	_mayor.yaw = PI+.10
	_mayor.gaze_at = SPOT+Vector3(-.5,1.2,3.)
	_want.panic = .12
	_want.megaphone = 1.
	Sfx.play_scene("howl",-8.)
	_shade = Shadow.add(self,Vector2(7.,7.),SPOT+Vector3.UP*.01,0.)
	_cut("speech",[SPOT+Vector3(-1.05,.92,2.75),SPOT+Vector3(.04,1.02,0),44.],[SPOT+Vector3(-.80,1.02,2.35),SPOT+Vector3(.02,1.10,0),42.],3.2)

func _rant() -> void:
	_want.shout = 1.
	Sfx.play_scene("rant",-4.)
	card.line(MAYOR,"오늘부터 이 광장에서 새 모이는 금지예요! 당장—")
	_motion().tween_property(self,"_gloom",.62,2.4).set_delay(.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

func _look_up() -> void:
	_want.shout = 0.
	_want.megaphone = .0
	_want.panic = 1.
	Sfx.stop_music(.05)
	Sfx.play_scene("gasp",-6.)
	_mayor.gaze_at = SPOT+Vector3(-.2,9.,1.6)
	card.line(MAYOR,"…응? 왜 어두워졌죠?")
	_cut("speech",[SPOT+Vector3(-.80,1.02,2.35),SPOT+Vector3(.02,1.10,0),42.],[SPOT+Vector3(-.62,.98,3.25),SPOT+Vector3(0,1.42,0),45.],.9)
	_m.fx.feathers(SPOT+Vector3(-.1,2.3,.4),3)
	pile.crown_at = _crown
	pile.pour()

## 첫 새는 머리 위에 톡 앉는다.
func _first_bird() -> void:
	Sfx.play_scene("pop",-7.,1.25)
	_mayor.hop(.05)
	card.line("비둘기","구?")

# ---------------------------------------------------------------------------
# 파묻힘
# ---------------------------------------------------------------------------
func _avalanche() -> void:
	Sfx.cue("pigeon_swarm_roar", -9.)
	card.line("","")
	_want.tremble = 1.
	Sfx.play_shockwave()
	_m.shake(.35)
	_cut("rain",[SPOT+Vector3(3.5,.62,6.2),SPOT+Vector3(-.2,3.4,-.4),62.],[SPOT+Vector3(2.7,1.05,6.6),SPOT+Vector3(-.1,2.0,0),56.],3.2)

func _on_landed(count: int) -> void:
	if phase!="rain":
		return
	_m.shake(minf(.34,.05*count))
	if randf()<.30:
		Sfx.play_scene("thud",-13.,randf_range(1.1,1.7))
	if randf()<.42:
		_m.fx.feathers(SPOT+Vector3(randf_range(-1.6,1.6),randf_range(.6,1.9),randf_range(.4,1.4)),1)

# ---------------------------------------------------------------------------
# 정적 · 백기
# ---------------------------------------------------------------------------
func _silence() -> void:
	phase = "hush"
	_gloom = 0.
	_mayor.hide()
	card.line("비둘기","구구… 구구…")
	_cut("hush",[SPOT+Vector3(.55,1.35,6.0),SPOT+Vector3(0,1.15,0),46.],[SPOT+Vector3(.35,1.45,4.9),SPOT+Vector3(0,1.38,0),44.],3.4)

func _stir() -> void:
	pile.quake = 1.
	Sfx.play_rummage()
	_m.fx.feathers(SPOT+Vector3(randf_range(-.6,.6),1.8,.9),2)

func _white_flag() -> void:
	Sfx.cue("ending_surrender_fanfare", -11.)
	card.line("","")
	_mayor.show()
	_mayor.gaze_at = Vector3(0,-99,0)
	_mayor.yaw = PI-.08
	_mayor.megaphone = 0.
	_mayor.surrender = 1.
	_want.megaphone = 0.
	_want.surrender = 1.
	_want.tremble = .2
	pile.quake = 1.
	Sfx.play_scene("pop",-3.)
	_m.fx.stars(SPOT+Vector3(.25,2.6,.2),7,Color("#ffffff"),2.)
	_float(-.02)
	_mayor.pole = .0
	_motion().tween_property(_mayor,"pole",.60,.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_cut("hush",[SPOT+Vector3(.35,1.45,4.9),SPOT+Vector3(0,1.38,0),44.],[SPOT+Vector3(.35,1.62,4.3),SPOT+Vector3(.05,1.72,0),42.],.7)

func _rise(from: float, to: float, seconds: float) -> void:
	_motion().tween_method(_float,from,to,seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _float(height: float) -> void:
	_lift = height
	_mayor.position = SPOT+Vector3.UP*height

func _surrender() -> void:
	pile.open_top()
	pile.quake = .8
	Sfx.play_wingbeats()
	Sfx.play_citizen_yelp()
	_rise(-.02,LIFT,.34)
	_motion().tween_property(_mayor,"pole",0.,.25)
	_want.panic = 1.
	_want.shout = .8
	_mayor.gaze_at = SPOT+Vector3(.4,2.,5.)
	_m.fx.feathers(SPOT+Vector3(0,2.,.5),10)
	_m.fx.puffs(SPOT+Vector3(0,1.7,.6),8)
	card.line(MAYOR,"항복! 항복이에요!")
	_cut("yield",[SPOT+Vector3(.35,1.62,4.3),SPOT+Vector3(.05,1.72,0),42.],[SPOT+Vector3(.15,1.66,3.5),SPOT+Vector3(.36,1.62,0),42.],2.6)

func _stamp() -> void:
	card.stamp("항복!")
	Sfx.play_stamp()
	Sfx.play_stinger_stamp(true)
	Sfx.play_music("victory",false)
	_m.shake(.3)
	_m.confetti.burst(SPOT+Vector3(0,1.8,1.4),7.,5.)

## 구청장 정수리. 첫 새가 여기 앉아 있다.
func _crown() -> Vector3:
	return _mayor.position+Vector3.UP*(1.30*1.14)

# ---------------------------------------------------------------------------
# 마무리
# ---------------------------------------------------------------------------
func _finale() -> void:
	_hide_others(false)
	card.skippable = false
	card.stamp_out()
	card.line("","")
	if _shade:
		_shade.hide()
	_ran = -1.
	_gloom = 0.
	_mayor.show()
	_mayor.halt()
	_mayor.yaw = PI-.12
	_mayor.gaze_at = SPOT+Vector3(2.,2.,8.)
	for row: Array in [["megaphone",0.],["shout",0.],["panic",.62],["surrender",1.],["tremble",0.]]:
		_want[row[0]] = row[1]
		_mayor.set(row[0],row[1])
	_float(LIFT)
	_mayor.pole = 0.
	pile.crown_at = _crown
	pile.finish()
	_m.looks.open_doors(1.)
	_m.golden(1.)
	_m.swarm.flock.settle(Vector3(0,0,-6.))
	_m.swarm.flock.guests.assign([Vector4(SPOT.x,0,SPOT.z,2.4)])
	_m.looks.reach(IncData.MILESTONES.size())
	Sfx.play_music("victory",false)
	Sfx.play_scene("thud",-3.,.8)
	Sfx.play_fanfare(.94)
	_m.shake(.35)
	_m.confetti.burst(Vector3(1.,1.2,-9.5),9.,9.)
	_cut("final",[SPOT+Vector3(1.5,1.7,4.4),SPOT+Vector3(.4,3.0,-3.),56.],[Vector3(3.1,2.35,-1.2),Vector3(8.4,9.9,-31.),62.],4.4)
	GameState.note_ending()

func _proclaim() -> void:
	card.line(MAYOR,"오늘부터 여기는 구구구청이에요!")
	_want.shout = .7
	Sfx.play_scene("rant",-12.,1.12)

func _record() -> void:
	_want.shout = 0.
	card.line("","")
	card.open()
	Sfx.play_paper_swipe()
	_m.confetti.burst(Vector3(-2.,1.2,-9.5),8.,9.)
	_m._sync_mouse()

## "광장에 계속 있기": 더미가 푸드덕 흩어지고 다시 걸어 다닌다.
func leave() -> void:
	if over or not card.finale:
		return
	over = true
	card.close()
	Sfx.play_ui_click()
	_m.swarm.flock.release()
	pile.scatter()
	Sfx.play_wingbeats()
	Sfx.play_music("park")
	_m.fx.feathers(SPOT+Vector3(0,1.5,.4),10)
	_m.looks.open_doors(0.)
	_m.looks.walk_home()
	_m.end_finale()

func _day(_delta: float) -> void:
	_m.golden(1.-smoothstep(.1,2.4,_after))

## 동물 동료와 이웃, 떨어진 동전은 장면 뒤로 물러난다.
func _hide_others(gone: bool) -> void:
	for crowd: Node3D in [_m.friends,_m.strays,_m.swarm.coins]:
		crowd.visible = not gone
		crowd.process_mode = Node.PROCESS_MODE_DISABLED if gone else Node.PROCESS_MODE_INHERIT
	_m.feeders.resting = gone
	_m.hands.tools.resting = gone
	if gone:
		_m.swarm.tidy()
