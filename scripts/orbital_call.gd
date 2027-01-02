extends Node3D
## 필살기 "궤도 바게트" (v6.9 · Q)의 1인칭: 손에 든 것을 잠깐 내리고, 호출기를 꺼내 덮개를 딸깍 열고, 빨간 단추를 쾅 누른다.
## 꺼내기 → 시선 고정 → 안전 가드 → 주먹 → 상공으로 상승. 궤도와 착탄은 같은 시계를 쓴다.

signal shaken(amount: float)
signal struck(strike: Node3D)

const Gear = preload("res://scripts/gear_models.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const Strike = preload("res://scripts/bread_strike.gd")
const Hands = preload("res://scripts/tool_hands.gd")
const RELAY_FROM := 4
const SIZE := .70
const AT := Vector3(-.067,-.190,-1.04)     # 열린 가드를 받치고 내려찍을 때
const TURN := Vector3(33,-7,-5)
const LOWER := .14
const OUT := Vector2(.08,.47)              # 왼손이 먼저 꺼낸다
const LOOK := Vector2(.14,.63)             # 조금 뒤따라 고개를 숙이고 스위치를 본다
const LID := 1.04                          # 잠깐 기다린 뒤 가드가 열리기 시작한다
const OPEN := LID+.23
const LIFT := Vector2(1.18,1.62)
const SLAM := Vector2(1.72,1.84)           # 예비 동작 끝 → 주먹이 버튼에 닿는 순간
const BOTTOM := SLAM.y+.045                # 버튼이 소켓 바닥에 닿는다
const HAND_OFF := 2.055                    # 주먹이 떨어지면 접촉 그림자도 걷힌다
const FIRE := 2.10                         # 반동이 보인 뒤 위성에 신호를 보낸다
const AWAY := Vector2(FIRE+.06,FIRE+.30)
const BACK := Vector2(FIRE+.24,FIRE+.46)
const FREE := FIRE+.36
const LID_SHUT := 71.
const LID_OPEN := -24.
const CAP_TOP := .187                      # tools/pack_gear.py의 버튼 높이와 Press 이동량
const TRAVEL := .065
const HAMMER := Vector3(-.018,-.146,-.124) # 쥔 손의 새끼손가락 쪽 접촉점 (손 리그 좌표)
const NEAR := 7.                  # 과녁까지의 거리
const FAR := 12.5
const SAFE := 5.6                 # 사람에게서 이보다 가까이에는 떨어뜨리지 않는다
const SIGHT := .42                # 과녁이 이 각도(라디안) 밖에 잡히면 고개를 돌려 준다
const TURN_FAST := 2.4            # 고개를 돌려 주는 가장 빠른 속도(라디안/초)
const TURN_OWN := .5              # 직접 이만큼 빠르게 둘러보면 손을 뗀다
const VOLLEY := .45               # 3연타 융단: 다음 바게트의 과녁이 켜지기까지
const APART := 3.2                # 그 바게트들 사이의 거리 (이보다 가깝게는 떨어지지 않는다)
const SPREAD := .40               # 가운데 것에서 왼쪽 · 오른쪽으로 벌어지는 각도(라디안)
const SIGHTS: Array[float] = [.5,1.,1.63,3.17,3.82,5.1]    # 상승, 앞뒤 추진, 충전, 발사, 재진입: 위성 장면의 물건이 빠짐없이 나오는 순간

var hidden := false:              # 폰이나 메뉴가 화면을 덮었다
	set(value):
		hidden = value
		cut.obscured = value
var broadcast := false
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
var _cap: ShaderMaterial
var _right: Node3D
var _left: Node3D
var _right_fingers: DioramaBuilder.Fingers
var _left_fingers: DioramaBuilder.Fingers
var _lid := 0.
var _lag := Vector2.ZERO
var _swing := 0.                  # 과녁 쪽으로 마저 돌릴 고개(라디안)
var _turn := 0.

var cut := preload("res://scripts/orbit_cut.gd").new()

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
	var button: MeshInstance3D = _model.get_node("Button")
	_cap = button.material_override.duplicate()
	button.material_override = _cap
	_hold.add_child(_model)
	for node: Node3D in [_hold,_right,_left]:
		node.hide()
		camera.add_child(node)
	SwarmSim.dress_piece(cut.projectile,"bread_baguette",false)
	cut.relay.goal_width = preload("res://scripts/ui/goal_bar.gd").WIDTH
	_camera.add_child(cut)
	Strike.warm()
	GameState.ultimate_started.connect(_begin)

func _begin(ctx: Dictionary) -> void:
	clear()
	# begin_ultimate가 성공한 횟수. 이어하기에서도 같은 회차의 연출을 유지한다.
	broadcast = GameState.count("ultimates")>=RELAY_FROM
	# 손에 남은 동작이 끝나기를 기다려도 착탄 전에 예비 정산이 일어나지 않게 한다.
	ctx.late = maxf(ctx.late,FIRE+Strike.HIT+1.)
	for next: Dictionary in ctx.get("more",[]):
		next.late = maxf(next.late,ctx.late+VOLLEY*next.shot)
	_ctx = ctx
	_t = 0.
	_waited = 0.

## 장면을 바꿀 때: 떨어지던 것도 모두 치운다.
func clear() -> void:
	cut.stop()
	broadcast = false
	_t = -1.
	_ctx = {}
	_lid = 0.
	_lag = Vector2.ZERO
	for one in strikes:
		one.queue_free()
	strikes.clear()
	_queue.clear()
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

## 호출기를 보는 동안만 광장 안내와 조준점을 걷어 낸다.
func focus() -> float:
	return smoothstep(0.,.16,_t)*(1.-smoothstep(FIRE+.08,AWAY.y,_t))

## 하늘을 올려다본다: 빛기둥이 서면 시선이 스르르 들리고 화각이 넓어진다. 떨어지는 순간 쿵 흔들리고, 꽂힌 바게트를 꼭대기까지 본 다음
## 천천히 돌아온다. [들린 각도(라디안), 넓어진 화각(도)]
func gaze() -> Vector2:
	if _t>=0. and _t<AWAY.y:
		var nod := smoothstep(LOOK.x,LOOK.y,_t)*(1.-smoothstep(FIRE+.06,AWAY.y,_t))
		var hit := maxf(0.,_t-SLAM.y)
		var shock := sin(41.*hit)*exp(-13.*hit)
		var dip := clampf(_camera.rotation.x+.55,0.,1.50)
		return Vector2(-dip*nod-deg_to_rad(2.5*shock),-5.*nod+3.*shock)
	# 중계 중에는 광장에서 계속 조준할 수 있게 한다. 호출기만 내려다보고 시선을 돌려준다.
	if broadcast or not is_instance_valid(strike):
		return Vector2.ZERO
	var t: float = strike.t
	var after: float = t-Strike.HIT
	# 윗껍질이 갈라지고 아래로 무너지는 흐름에 맞춰 시선을 풀어 준다.
	var settle := smoothstep(Strike.STUCK+.14,Strike.STUCK+Strike.BREAK_FRONT+.27,after)
	var up: float = smoothstep(.10,Strike.AIM,t)*(1.-settle)
	var tip := 4.5*smoothstep(.32,1.12,after)*(1.-settle)
	var follow := smoothstep(Strike.AIM-.46,Strike.AIM+.16,t)*(1.-smoothstep(Strike.AIM+.24,Strike.CONTACT-.10,t))
	var thump := 0.
	for one in strikes:
		var age: float = one.t-Strike.HIT
		var tap: float = 0. if age<0. else exp(-6.5*age)*sin(age*21.)*lerpf(1.,one.bulk,.6)
		if absf(tap)>absf(thump):
			thump = tap
	# 충돌의 첫 반동 뒤, 압력파가 눈앞에 닿았을 때만 두 번째로 짧게 밀린다.
	var gust: float = strike.recoil
	return Vector2(deg_to_rad(6.5*up+tip+8.*follow-3.2*thump+2.45*gust),
		6.5*up+7.*maxf(0.,thump)+8.*gust)

func advance(delta: float, aim: Vector3) -> void:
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
	_pose(delta)
	if before<OUT.x and _t>=OUT.x:
		Sfx.cue("stinger_whoosh",-15.,1.26)
	if before<LID and _t>=LID:
		Sfx.cue("orbit_latch",-4.,1.28)
	if before<OPEN and _t>=OPEN:
		Sfx.cue("orbit_latch",-6.,.78)
	if before<SLAM.x and _t>=SLAM.x:
		Sfx.cue("stinger_whoosh",-10.,1.85)
	if before<SLAM.y and _t>=SLAM.y:
		Sfx.cue("orbit_slam",-1.)
		shaken.emit(.34)
	if before<FIRE and _t>=FIRE:
		_call_down(aim)
	if _t>=BACK.y+.05:
		_t = -1.

func _call_down(aim: Vector3) -> void:
	# 고개를 숙인 연출이 원래의 조준 거리까지 짧게 만들지 않도록 한다.
	var at := _target(aim)
	cut.play(at,broadcast)
	var away := at-_camera.global_position
	var side := Vector2(aim.x,aim.z).angle_to(Vector2(away.x,away.z))
	_turn = 0.
	_swing = -signf(side)*(absf(side)-SIGHT*.35) if not broadcast and absf(side)>SIGHT else 0.
	_drop(_ctx,at)
	var taken: Array[Vector3] = [at]
	for ctx: Dictionary in _ctx.get("more",[]):
		taken.append(_beside(taken))
		_queue.append([VOLLEY*(taken.size()-1),ctx,taken[-1]])

## 시작 화면 뒤에서 위성 장면을 몇 순간만 그려 본다(first_draw.gd). 안 그러면 셰이더를 만드느라 첫 Q가 여러 번 멈칫한다.
func rehearse() -> void:
	cut.play()
	for t: float in SIGHTS:
		cut.advance(t)
		await get_tree().process_frame
	cut.stop()

func _drop(ctx: Dictionary, at: Vector3) -> void:
	var away := at-_camera.global_position
	away.y = 0.
	ctx.at = at
	var one: Node3D = Strike.call_down(self,_fx,_swarm,ctx,at,away.normalized(),broadcast)
	# 다음 발의 타일이 앞서 파인 자리를 덮지 않게 세 발이 서로의 자리를 기억한다.
	for other: Node3D in strikes:
		other.crater.nearby.append(Vector2(at.x,at.z))
		one.crater.nearby.append(Vector2(other.position.x,other.position.z))
	if strikes.is_empty():
		one.orbit_advanced.connect(cut.advance)
	strikes.append(one)
	one.tree_exiting.connect(func() -> void: strikes.erase(one))
	one.struck.connect(func() -> void:
		shaken.emit(one.bulk*(.30 if broadcast else .76))
		struck.emit(one))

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
func _target(aim: Vector3) -> Vector3:
	var eye := _camera.global_position
	var want := _swarm.landing(1.,Vector2(NEAR,FAR),aim)
	var way := Vector3(aim.x,0,aim.z).normalized()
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

static func _turned(degrees: Vector3) -> Basis:
	return Basis.from_euler(degrees*PI/180.)

func _cap_height() -> float:
	return SIZE*(CAP_TOP-TRAVEL*smoothstep(SLAM.y,BOTTOM,_t))

func _pose(delta: float) -> void:
	var shown := _t>=OUT.x and _t<AWAY.y and not hidden
	_hold.visible = shown
	_left.visible = shown
	_right.visible = shown and _t>=LIFT.x
	if not shown:
		return
	_lag = _lag.lerp(look,1.-exp(-9.*delta))
	var off := look-_lag
	var draw := smoothstep(OUT.x,OUT.y,_t)
	var nod := smoothstep(LOOK.x,LOOK.y,_t)
	var ready := smoothstep(LID-.04,OPEN+.08,_t)
	var away := smoothstep(AWAY.x,AWAY.y,_t)
	var latch := maxf(0.,_t-OPEN)
	var bounce := .11*sin(28.*latch)*exp(-13.*latch)
	_lid = smoothstep(LID,OPEN,_t)+bounce
	_model.get_node("Move").rotation.x = deg_to_rad(lerpf(LID_SHUT,LID_OPEN,_lid))
	var press := smoothstep(SLAM.y,BOTTOM,_t)
	Gear.morph(_model,"Press",press)
	var contact := smoothstep(SLAM.x+.052,SLAM.y,_t)*(1.-smoothstep(BOTTOM+.07,HAND_OFF,_t))
	_cap.set_shader_parameter("contact",contact)
	# 왼손으로 가슴 앞까지 들어 올려 살짝 돌려 본 뒤, 가드가 튀어 오르면 낮춰 받친다.
	var inspect := nod*(1.-ready)
	var at := AT+Vector3(.032,.095,.025)*inspect
	var turn := TURN+Vector3(20.,5.,8.)*inspect
	var arc := sin(PI*draw)
	at += Vector3(-.26,-.87,.18)*(1.-draw)+Vector3(-.072,.07,-.036)*arc
	turn += Vector3(-19.,-17.,-23.)*(1.-draw)
	var shift := (Vector3(-off.x*.08,off.y*.07,0)+step)*(1.-.81*nod)
	var recoil := maxf(0.,_t-BOTTOM)
	var give := press*(1.-.82*smoothstep(.055,.215,recoil))+.30*sin(42.*recoil)*exp(-13.*recoil)
	turn += Vector3(-5.,1.,-3.5)*give+Vector3(-11.,0,2.)*bounce
	at += Vector3(-.013,-.078,-.031)*give+Vector3(0,.035,0)*bounce+Vector3(-.15,-.90,.12)*away
	_hold.transform = Transform3D(_turned(turn),at+shift)
	_left_fingers.hold_bread(.32+.33*press)
	_left.transform = _hold.transform*Transform3D(_turned(Vector3(-72,0,34)),Vector3(-.36,-.12,.05)*SIZE)
	if _right.visible:
		_hammer()

func _hammer() -> void:
	var lift := smoothstep(LIFT.x,LIFT.y,_t)
	var cock := smoothstep(LIFT.x+.14,LIFT.y+.04,_t)
	var down := pow(clampf((_t-SLAM.x)/(SLAM.y-SLAM.x),0.,1.),2.2)
	var pull := smoothstep(BOTTOM+.076,FIRE+.037,_t)
	var closed := smoothstep(.06,.70,lift)
	Hands._fist(_right_fingers,.58+.52*closed)
	_right_fingers.pose(0,Vector3(22,29,20)*closed,-4.*closed)
	# 주먹을 올린 다음 손목이 잠시 멈춘다. 내려찍은 직후에는 버튼과 손날이 함께 움직인다.
	var wrist := _right_fingers.flick_wrist(Vector3(12.,-4.,-9.)*cock*(1.-down)+Vector3(-6,3,6)*sin(PI*pull))
	var rest := Vector3(.74,-.63,.08)
	var high := Vector3(.237,.270,.058)
	var arc := Vector3(.073,.091,-.05)*sin(PI*lift)
	var wind := smoothstep(LIFT.y,SLAM.x,_t)
	var place := (rest.lerp(high,lift)+arc+Vector3(.017,.025,.022)*wind)*(1.-down)
	place += Vector3(.32,.045,.096)*pull+Vector3(0,.102,0)*sin(PI*pull)
	var turn := Vector3(-24,19,9)+Vector3(-4,-6,-7)*cock*(1.-down)
	var facing := _hold.basis*_turned(turn)
	var contact := _hold.transform*(Vector3.UP*_cap_height())
	_right.transform = Transform3D(facing,contact+place-facing*(wrist*HAMMER))
