extends Node3D
## 필살기 "궤도 바게트" (v6.8 · Q)의 1인칭: 손에 든 것을 잠깐 내리고, 호출기를 꺼내 덮개를 딸깍 열고, 빨간 단추를 쾅 누른다.
## 0.6초에 광장의 과녁이 켜지고, 2.4초에 바게트가 꽂히고, 4.5초에 부스러진다 (bread_strike.gd). 손은 1초 만에 돌아와 그사이에도 먹이를 던질 수 있다.

signal shaken(amount: float)
signal struck(strike: Node3D)

const Gear = preload("res://scripts/gear_models.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const Strike = preload("res://scripts/bread_strike.gd")
const Hands = preload("res://scripts/tool_hands.gd")
const SIZE := .70
const AT := Vector3(-.03,-.315,-.95)
const TURN := Vector3(36,0,0)
const LOWER := .12                # 들고 있던 것이 화면 아래로 내려가는 시간
const OUT := Vector2(.05,.28)     # 호출기가 쑥 올라온다
const LID := .27                  # 덮개가 열리기 시작하는 때
const LIFT := Vector2(.28,.45)    # 주먹을 치켜든다
const SLAM := Vector2(.475,.53)   # 내려친다
const FIRE := .60                 # 과녁이 켜진다
const AWAY := Vector2(.68,.92)    # 호출기를 도로 넣는다
const BACK := Vector2(.84,1.06)   # 들고 있던 것이 돌아온다
const FREE := .95                 # 이때부터 다시 던질 수 있다
const LID_SHUT := 71.             # 덮개의 각도(도). 0이면 받은 모델이 서 있던 각도다
const LID_OPEN := -24.
const NEAR := 7.                  # 과녁까지의 거리
const FAR := 12.5
const SAFE := 5.6                 # 사람에게서 이보다 가까이에는 떨어뜨리지 않는다
const SIGHT := .42                # 과녁이 이 각도(라디안) 밖에 잡히면 고개를 돌려 준다
const TURN_FAST := 2.4            # 고개를 돌려 주는 가장 빠른 속도(라디안/초)
const TURN_OWN := .5              # 직접 이만큼 빠르게 둘러보면 손을 뗀다
const VOLLEY := .45               # 3연타 융단: 다음 바게트의 과녁이 켜지기까지
const APART := 3.2                # 그 바게트들 사이의 거리 (이보다 가깝게는 떨어지지 않는다)
const SPREAD := .40               # 가운데 것에서 왼쪽 · 오른쪽으로 벌어지는 각도(라디안)

var hidden := false               # 폰이나 메뉴가 화면을 덮었다
var look := Vector2.ZERO
var step := Vector3.ZERO
var strikes: Array[Node3D] = []   # 광장에 떨어지고 있거나 꽂혀 있는 바게트 (3연타 융단이면 셋)
var strike: Node3D:               # 그 가운데 가장 먼저 부른 것
	get:
		return strikes[0] if not strikes.is_empty() else null
var _ctx := {}
var _queue: Array[Array] = []     # 뒤이어 떨어질 것: [남은 초, ctx, 자리]
var _t := -1.                     # 단추를 누르려고 손을 내린 때부터 흐른 시간. 음수면 쉬는 중
var _waited := 0.
var _camera: Camera3D
var _swarm: SwarmSim
var _fx: Node3D
var _hands: Node
var _hold := Node3D.new()
var _model: Node3D
var _right: Node3D
var _left: Node3D
var _right_fingers: DioramaBuilder.Fingers
var _left_fingers: DioramaBuilder.Fingers
var _lid := 0.
var _lid_v := 0.
var _lag := Vector2.ZERO
var _swing := 0.                  # 과녁 쪽으로 마저 돌릴 고개(라디안)
var _turn := 0.
var _signal := MeshInstance3D.new()          # 단추에서 하늘로 쏘아 올리는 신호
var _signal_paint := ShaderMaterial.new()

func setup(camera: Camera3D, swarm: SwarmSim, fx: Node3D, hands: Node) -> void:
	_camera = camera
	_swarm = swarm
	_fx = fx
	_hands = hands
	var right := DioramaBuilder.build_fp_hand_rig()
	var left := DioramaBuilder.build_fp_left_hand_rig()
	_right = right.root
	_left = left.root
	_right_fingers = right.fingers
	_left_fingers = left.fingers
	right.bait.hide()
	left.bait.hide()
	_model = Gear.make(IncData.ultimate().model,true)
	_model.scale = Vector3.ONE*SIZE
	_hold.add_child(_model)
	for node: Node3D in [_hold,_right,_left]:
		node.hide()
		camera.add_child(node)
	var line := CylinderMesh.new()
	line.top_radius = .05
	line.bottom_radius = .018
	line.height = 40.
	line.radial_segments = 10
	line.rings = 1
	line.cap_top = false
	line.cap_bottom = false
	_signal.mesh = line
	_signal_paint.shader = preload("res://scripts/bread_beam.gdshader")
	_signal.material_override = _signal_paint
	_signal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_signal.hide()
	add_child(_signal)
	Strike.warm()
	GameState.ultimate_started.connect(_begin)

func _begin(ctx: Dictionary) -> void:
	clear()
	_ctx = ctx
	_t = 0.
	_waited = 0.

## 장면을 바꿀 때: 떨어지던 것도 모두 치운다.
func clear() -> void:
	_t = -1.
	_ctx = {}
	_lid = 0.
	_lid_v = 0.
	for one in strikes:
		one.queue_free()
	strikes.clear()
	_queue.clear()
	_signal.hide()
	for node: Node3D in [_hold,_right,_left]:
		node.hide()

## 손이 호출기를 쥐고 있어 먹이를 던질 수 없다.
func busy() -> bool:
	return _t>=0. and _t<FREE

## 단추를 누른 때부터 바게트가 떨어져 땅이 다 울릴 때까지. 엔딩은 이것이 끝나기를 기다린다.
func falling() -> bool:
	return _t>=0. and _t<FIRE or not _queue.is_empty() or strikes.any(func(one: Node3D) -> bool: return one.t<Strike.HIT+1.1)

## 들고 있던 것을 얼마나 내려야 하는지 (0 그대로 ~ 1 화면 밖)
func stow() -> float:
	if _t<0.:
		return 0.
	return smoothstep(0.,LOWER,_t)*(1.-smoothstep(BACK.x,BACK.y,_t))

## 하늘을 올려다본다: 빛기둥이 서면 시선이 스르르 들리고 화각이 넓어진다. 떨어지는 순간 쿵 흔들리고, 꽂힌 바게트를 꼭대기까지 본 다음
## 천천히 돌아온다. [들린 각도(라디안), 넓어진 화각(도)]
func gaze() -> Vector2:
	var up := 0.
	var thump := 0.
	for one in strikes:
		var after: float = one.t-Strike.HIT
		up = maxf(up,smoothstep(.10,Strike.AIM,one.t)*(1.-smoothstep(.45,Strike.STUCK+.1,after))*lerpf(1.,one.bulk,.8))
		var hit: float = 0. if after<0. else exp(-6.5*after)*sin(after*21.)*lerpf(1.,one.bulk,.6)
		if absf(hit)>absf(thump):
			thump = hit
	return Vector2(deg_to_rad(6.5*up-3.2*thump),6.5*up+7.*maxf(0.,thump))

func advance(delta: float) -> void:
	for row in _queue:
		row[0] -= delta
	while not _queue.is_empty() and _queue[0][0]<=0.:
		var next: Array = _queue.pop_front()
		_drop(next[1],next[2])
	if _t<0.:
		return
	if _t==0. and not _hands.can_stow() and _waited<.6:      # 이미 휘두르기 시작한 먹이는 마저 날려 보낸다
		_waited += delta
		return
	var before := _t
	_t += delta
	if before<LID and _t>=LID:
		Sfx.cue("phone_tab_tap",-6.,1.7)
	if before<SLAM.y and _t>=SLAM.y:
		_press()
	if before<FIRE and _t>=FIRE:
		_call_down()
	if _t>=LID and _t<AWAY.y:
		_swing_lid(delta)
	_pose(delta)
	if _t>=BACK.y+.05:
		_t = -1.
		_signal.hide()

func _press() -> void:
	Sfx.play_stinger_stamp(true)
	shaken.emit(.24)
	var at := _hold.global_transform*(Vector3(0,.16,0)*SIZE)
	var up := _camera.global_basis
	for i in 14:
		var a := i*2.4
		_swarm.sprinkle(at,up*Vector3(cos(a)*.9,randf_range(.5,1.4),sin(a)*.5),Color("#ffd257") if i%2 else Color("#fff3c4"),randf_range(.25,.42),.55)

func _call_down() -> void:
	var at := _target()
	var away := at-_camera.global_position
	var front := -_camera.global_basis.z
	var side := Vector2(front.x,front.z).angle_to(Vector2(away.x,away.z))
	_turn = 0.
	_swing = -signf(side)*(absf(side)-SIGHT*.35) if absf(side)>SIGHT else 0.
	_drop(_ctx,at)
	var taken: Array[Vector3] = [at]
	for ctx: Dictionary in _ctx.get("more",[]):
		taken.append(_beside(taken))
		_queue.append([VOLLEY*(taken.size()-1),ctx,taken[-1]])

func _drop(ctx: Dictionary, at: Vector3) -> void:
	var away := at-_camera.global_position
	away.y = 0.
	ctx.at = at
	var one: Node3D = Strike.call_down(self,_fx,_swarm,ctx,at,away.normalized())
	strikes.append(one)
	one.tree_exiting.connect(func() -> void: strikes.erase(one))
	one.struck.connect(func() -> void:
		shaken.emit(one.bulk)
		struck.emit(one))
	Sfx.cue("stinger_whoosh",-5.,.45+.14*float(ctx.get("shot",0)))

## 3연타 융단: 첫 자리의 왼쪽과 오른쪽으로 벌려, 셋이 서로 가리지 않고 한 화면에 나란히 꽂히는 빈 바닥. 옆이 막혔으면 앞뒤로 비킨다.
func _beside(taken: Array[Vector3]) -> Vector3:
	var eye := _camera.global_position
	var ray := Vector3(taken[0].x-eye.x,0,taken[0].z-eye.z)
	var far := ray.length()
	var best := taken[0]
	var least := INF
	for i in 19:
		var turn := .08*(i-9)
		var way := ray.normalized().rotated(Vector3.UP,turn)
		for k in 9:
			var d := far+1.1*(k-3)
			var p := Vector3(eye.x,0,eye.z)+way*d
			var cost := 5.*absf(absf(turn)-SPREAD)+.3*absf(d-far)
			if cost>=least or d<SAFE or not Ground.clear(p.x,p.z,.8):
				continue
			var gap := INF
			for q in taken:
				gap = minf(gap,Vector2(p.x-q.x,p.z-q.z).length())
				if absf(way.signed_angle_to(Vector3(q.x-eye.x,0,q.z-eye.z),Vector3.UP))<SPREAD*.5:
					cost += 2.5                                              # 앞이나 뒤에 겹쳐 보인다
			if gap<APART:
				continue
			cost += 0. if Ground.straight(eye,p,.05) else 1.8
			if cost<least:
				least = cost
				best = p
	return Vector3(best.x,Ground.height(best.x,best.z),best.z)

## 떨어질 자리: 보는 쪽에서 가깝고, 바게트가 꽂힐 만큼 넓게 비었고, 벽에 가리지 않는 곳. 앞이 막혔으면 조금씩 옆으로 돌아본다.
func _target() -> Vector3:
	var eye := _camera.global_position
	var want := _swarm.landing(1.,Vector2(NEAR,FAR))
	var way := -_camera.global_basis.z
	way = Vector3(way.x,0,way.z).normalized()
	var far := clampf(Vector2(want.x-eye.x,want.z-eye.z).length(),NEAR,FAR)
	var best := Vector3(0,0,-1.) if Vector2(eye.x,eye.z+1.).length()>SAFE else Vector3(0,0,-9.)
	var least := INF
	for i in 33:
		var turn := .2*ceilf(i*.5)*(1. if i%2==1 else -1.)
		if absf(turn)*6.>=least:
			break
		var ray := way.rotated(Vector3.UP,turn)
		for k in 18:
			var d := lerpf(SAFE,FAR+6.,k/17.)
			var p := eye+ray*d
			var cost := absf(turn)*6.+absf(d-far)*.4
			if cost>=least or not Ground.clear(p.x,p.z,1.):
				continue
			cost += (0. if Ground.clear(p.x,p.z,1.7) else 1.2)+(0. if Ground.straight(eye,p,.05) else 1.8)
			if cost<least:
				least = cost
				best = p
	return Vector3(best.x,Ground.height(best.x,best.z),best.z)

## 과녁이 화면 밖에 잡혔으면 고개를 스르르 돌려 준다 (직접 둘러보면 바로 손을 뗀다). 떨어지는 바게트 밑에 서 있으면 밀려난다.
func guide(player: RefCounted, delta: float) -> void:
	if strikes.is_empty():
		return
	if _swing!=0.:
		_turn = minf(1.,_turn+delta/.18)
		var part: float = signf(_swing)*minf(absf(_swing),minf(TURN_FAST,.25+absf(_swing)*4.5)*_turn*delta)
		player.yaw = wrapf(player.yaw+part,-PI,PI)
		_swing = 0. if player.turning.length()>TURN_OWN or absf(_swing-part)<.002 else _swing-part
	for one in strikes:
		var r: float = one.girth()+.45
		var off := Vector3(player.at.x-one.position.x,0,player.at.z-one.position.z)
		if r<.5 or off.length()>=r:
			continue
		var out: Vector3 = off.normalized() if off.length()>.05 else -player.facing()
		var to: Vector3 = one.position+out*r
		player.at = Ground.push_out(player.at.move_toward(Vector3(to.x,player.at.y,to.z),9.*delta),player.RADIUS)

## 새와 동물이 비켜설 자리: [바게트, 둘레, 비켜 주는지]
func bodies() -> Array:
	return strikes.filter(func(one: Node3D) -> bool: return one.girth()>.1).map(func(one: Node3D) -> Array: return [one,one.girth(),false])

func _swing_lid(delta: float) -> void:
	var steps := ceili(delta/.006)
	var dt := delta/maxi(1,steps)
	for i in steps:
		_lid_v += ((1.-_lid)*2600.-_lid_v*52.)*dt
		_lid += _lid_v*dt

static func _turned(degrees: Vector3) -> Basis:
	return Basis.from_euler(degrees*PI/180.)

static func _spring(u: float) -> float:
	u = clampf(u,0.,1.)-1.
	return 1.+u*u*(2.6*u+1.6)

func _pose(delta: float) -> void:
	var shown := _t>=OUT.x and _t<AWAY.y and not hidden
	for node: Node3D in [_hold,_right,_left]:
		node.visible = shown
	var beam := smoothstep(SLAM.y,SLAM.y+.05,_t)*(1.-smoothstep(SLAM.y+.12,SLAM.y+.34,_t))
	_signal.visible = beam>.01 and not hidden
	if not shown and not _signal.visible:
		return
	_lag = _lag.lerp(look,1.-exp(-9.*delta))
	var off := look-_lag
	var up := _spring((_t-OUT.x)/(OUT.y-OUT.x))-pow(smoothstep(AWAY.x,AWAY.y,_t),1.4)
	var press := smoothstep(SLAM.x+.02,SLAM.y,_t)*(1.-smoothstep(.70,.84,_t))
	var jolt := 0. if _t<SLAM.y else sin((_t-SLAM.y)*46.)*exp(-(_t-SLAM.y)*10.)
	var tick := clampf(_lid-1.,0.,.4)
	_model.get_node("Move").rotation.x = deg_to_rad(lerpf(LID_SHUT,LID_OPEN,_lid))
	Gear.morph(_model,"Press",press)
	var shift := Vector3(-off.x*.08,off.y*.07,0)+step+Vector3(0,-.82,.12)*(1.-up)
	_hold.transform = Transform3D(_turned(TURN+Vector3(5.*jolt-14.*tick,0,0)),AT+shift+Vector3(0,-.045*press+.018*jolt+.05*tick,0))
	_left_fingers.hold_bread(.2)
	_left.transform = _hold.transform*Transform3D(_turned(Vector3(-72,0,34)),Vector3(-.36,-.12,.05)*SIZE)
	# 주먹: 옆에서 기다리다 머리 위까지 치켜들고, 단추를 쾅
	Hands._fist(_right_fingers,1.1)
	var lift := smoothstep(LIFT.x,LIFT.y,_t)
	var down := pow(clampf((_t-SLAM.x)/(SLAM.y-SLAM.x),0.,1.),2.)
	var leave := smoothstep(.70,.88,_t)
	var over := _hold.transform*(Vector3(0,.19-.09*press,0)*SIZE)+Vector3(-.02,.155,.05)
	var rest := Vector3(.34,-.05,.10)
	var high := Vector3(.10,.33,.10)
	var place := rest.lerp(high,lift).lerp(Vector3.ZERO,down).lerp(rest,leave)
	_right.transform = Transform3D(_turned(Vector3(-6,-16,-10)+Vector3(26,4,-14)*lift*(1.-down)),over+place)
	if _signal.visible:
		var root := _hold.global_transform*(Vector3(0,.13,0)*SIZE)
		_signal.global_transform = Transform3D(Basis.IDENTITY,root+Vector3.UP*20.)
		_signal_paint.set_shader_parameter("power",beam)
