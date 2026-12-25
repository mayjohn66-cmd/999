extends Node3D
## 도감 동물 한 마리 (v5.5 · ADR-043). 점토 모델의 뼈를 직접 움직여 뒤뚱뒤뚱 걷고 저마다의 재롱을 부린다.
## 어디로 갈지는 plaza_guests.gd가 정한다.

const Ground = preload("res://scripts/plaza_ground.gd")
const Shadow = preload("res://scripts/soft_shadow.gd")
const Santa = preload("res://scripts/santa.gd")
const CLAY := preload("res://scripts/clay.gdshader")
const EYE := preload("res://scripts/clay_eye.gdshader")
const FOLDER := "res://assets/models/collectors/%s.glb"
## size 모델 1칸의 길이(m), eye 눈 반지름, step 한 걸음(m), lid 평소에 감긴 정도, act 재롱 길이(초)
const LOOKS := {
	"hen": {"size":.74,"eye":.066,"step":.30,"lid":0.,"act":1.5,"lid_color":"#e9a23b","call":"cluck"},
	"bushtit": {"size":.58,"eye":.062,"step":.16,"lid":0.,"act":1.1,"lid_color":"#fff4e6","call":""},
	"duck": {"size":.82,"eye":.062,"step":.26,"lid":0.,"act":1.3,"lid_color":"#1f8a55","call":"quack"},
	"owl": {"size":.60,"eye":.108,"step":.16,"lid":.12,"act":3.4,"lid_color":"#c9a57a","iris":"#ffc21f","iris_size":.84,"pupil":.50,"call":"hoot"},
	"eagle": {"size":1.0,"eye":0.,"step":.40,"lid":0.,"act":2.2,"lid_color":"#fffaf0","call":"screech"},
	"capybara": {"size":1.08,"eye":.050,"step":.42,"lid":.42,"act":2.6,"lid_color":"#a97a50","call":""},
	"penguin": {"size":1.0,"eye":.068,"step":.20,"lid":0.,"act":1.6,"lid_color":"#fffdf6","call":"honk"},
	"lucky": {"size":.98,"eye":.078,"step":.30,"lid":0.,"act":1.6,"lid_color":"#f7b81f","iris":"#6bbf3a","iris_size":.80,"pupil":.58,"call":""},
	"mayor": {"file":"res://assets/models/npcs/mayor_clay.glb","size":1.14,"eye":.074,"step":.44,"lid":.16,"act":1.5,"lid_color":"#eba98f",
		"iris":"#a01c34","iris_size":.74,"pupil":.44,"call":""},      # 엔딩의 구청장 (mayor_actor.gd)
}
static var _eye_mats := {}
static var _clay: ShaderMaterial
static var _fine: ShaderMaterial  # 수염, 글자, 안경테처럼 가는 것. 외곽선이 없다

var id := ""
var look := {}
var body: Node3D
var yaw := 0.0
var gaze_at := Vector3(0,-99,0)   # 이곳을 쳐다본다. y가 -90보다 낮으면 멍하니 딴 데를 본다
var rolling := false              # 뱁새는 굴러다닌다
var lid := -1.0                   # 눈꺼풀을 직접 정할 때 0~1
var act_t := -1.0                 # 재롱 진행 0~1, 쉬는 중이면 -1
var _skeleton: Skeleton3D
var _bone := {}
var _rest := {}
var _eyes: Array[Dictionary] = []
var _path := PackedVector3Array()
var _pace := 1.0
var _phase := 0.0
var _walk := 0.0
var _clock := 0.0
var _turn := Vector2.ZERO         # 고개 (좌우, 위아래)
var _turn_to := Vector2.ZERO
var _turn_wait := 0.0
var _blink := 0.0
var _last_at := Vector3.ZERO
var _last_move := Vector3.ZERO
var _spun := 0.0
var _flight := {}
var _hop := 0.0

static func exists(kind: String) -> bool:
	return LOOKS.has(kind)

static func _material() -> ShaderMaterial:
	if _clay==null:
		_clay = ShaderMaterial.new()
		_clay.shader = CLAY
		_clay.next_pass = ToonFactory._get_outline_pass(.008)
		_fine = ShaderMaterial.new()
		_fine.shader = CLAY
	return _clay

static func _eye_material(kind: String) -> ShaderMaterial:
	if not _eye_mats.has(kind):
		var row: Dictionary = LOOKS[kind]
		var mat := ShaderMaterial.new()
		mat.shader = EYE
		mat.set_shader_parameter("lid_color",Color(row.lid_color))
		if row.has("iris"):
			mat.set_shader_parameter("iris",Color(row.iris))
			mat.set_shader_parameter("iris_size",row.iris_size)
			mat.set_shader_parameter("pupil_size",row.pupil)
		mat.next_pass = ToonFactory._get_outline_pass(.10)
		_eye_mats[kind] = mat
	return _eye_mats[kind]

func setup(kind: String, at := Vector3.ZERO, facing := 0.0) -> void:
	id = kind
	name = kind.capitalize()
	look = LOOKS[kind]
	body = (load(look.get("file",FOLDER%kind)) as PackedScene).instantiate()
	body.scale = Vector3.ONE*look.size
	add_child(body)
	_skeleton = body.find_children("*","Skeleton3D",true,false)[0]
	for mesh: MeshInstance3D in _skeleton.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var clay := _material()
			mesh.set_surface_override_material(i,_fine if mesh.mesh.surface_get_material(i).resource_name=="Fine" else clay)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for i in _skeleton.get_bone_count():
		_bone[_skeleton.get_bone_name(i)] = i
		_rest[_skeleton.get_bone_name(i)] = _skeleton.get_bone_rest(i)
	if look.eye>0.:
		for side in ["L","R"]:
			var spot := BoneAttachment3D.new()
			_skeleton.add_child(spot)
			spot.bone_name = "Eye"+side
			spot.transform = _skeleton.get_bone_global_pose(_bone["Eye"+side])
			var ball := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 1.
			sphere.height = 2.
			sphere.radial_segments = 28
			sphere.rings = 14
			ball.mesh = sphere
			ball.scale = Vector3(1,1,.72)*look.eye
			ball.material_override = _eye_material(kind)
			ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spot.add_child(ball)
			# 두 눈동자가 조금 다른 데를 본다
			var home := Vector2(.10,.06) if side=="L" else Vector2(-.17,-.05)
			_eyes.append({"node":ball,"home":home,"at":home,"v":Vector2.ZERO})
			ball.set_instance_shader_parameter("look",Vector4(home.x,home.y,look.lid,0))
	var box: AABB = (_skeleton.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).mesh.get_aabb()
	if Santa.FIT.has(kind):
		Santa.attach(_skeleton,kind,"Yuzu" if kind=="capybara" else "Head")
	Shadow.add(self,Vector2(maxf(.5,box.size.x*.95),maxf(.55,box.size.z*.95))*float(look.size),
		Vector3(0,.012,box.get_center().z*float(look.size)*.6),.46)
	position = at
	yaw = facing
	rotation.y = yaw
	_last_at = at
	_clock = randf()*9.
	_blink = randf_range(1.,4.)

func height() -> float:
	return {"hen":1.12,"bushtit":.72,"duck":.95,"owl":1.0,"eagle":1.08,"capybara":.98,"penguin":1.0,"lucky":1.06}[id]*float(look.size)

func top() -> Vector3:
	return position+Vector3.UP*(height()+.12)

func moving() -> bool:
	return not _path.is_empty() or not _flight.is_empty()

func go(to: Vector3, pace: float) -> bool:
	_pace = pace
	_path = Ground.path(position,to)
	return not _path.is_empty()

func halt() -> void:
	_path = PackedVector3Array()

## 활공해서 내려앉는다.
func fly(to: Vector3, seconds: float, arc := 1.6) -> void:
	_path = PackedVector3Array()
	_flight = {"from":position,"to":to,"t":0.,"long":seconds,"arc":arc}

func hop(height_ := .18) -> void:
	_hop = height_
	set_meta("hop_t",0.)

func face(p: Vector3, delta: float, quick := 6.) -> void:
	var d := p-position
	if Vector2(d.x,d.z).length()>.05:
		yaw = lerp_angle(yaw,atan2(-d.x,-d.z),1.-exp(-delta*quick))

## 저마다의 재롱
func perform() -> void:
	if act_t<0.:
		act_t = 0.

func _pose(bone: String, turn: Vector3, shift := Vector3.ZERO, size := Vector3.ONE) -> void:
	if not _bone.has(bone):
		return
	var i: int = _bone[bone]
	var rest: Transform3D = _rest[bone]
	_skeleton.set_bone_pose_rotation(i,rest.basis.get_rotation_quaternion()*Quaternion.from_euler(turn))
	_skeleton.set_bone_pose_position(i,rest.origin+shift)
	_skeleton.set_bone_pose_scale(i,size)

func advance(delta: float) -> void:
	_clock += delta
	_travel(delta)
	var moved := position-_last_at
	var speed := Vector2(moved.x,moved.z).length()/maxf(delta,.001)
	var flying := not _flight.is_empty()
	_walk = move_toward(_walk,0. if flying else clampf(speed/.5,0.,1.),delta*6.)
	_phase += speed*delta/float(look.step)*PI
	if rolling:
		_spun -= speed*delta/(.36*float(look.size))
	elif _spun!=0.:
		_spun = move_toward(_spun,roundf(_spun/TAU)*TAU,delta*14.)
		if absf(_spun-roundf(_spun/TAU)*TAU)<.001:
			_spun = 0.
	if act_t>=0.:
		act_t += delta/float(look.act)
		if act_t>=1.:
			act_t = -1.
	_glance(delta)
	_shape(flying)
	_roll_eyes(delta,moved)
	_last_at = position
	rotation.y = yaw

func _travel(delta: float) -> void:
	if not _flight.is_empty():
		var f := _flight
		f.t += delta/f.long
		var u: float = minf(1.,f.t)
		var k := u*u*(3.-2.*u)
		var before := position
		position = f.from.lerp(f.to,k)+Vector3.UP*float(f.arc)*4.*u*(1.-u)
		var d := position-before
		if Vector2(d.x,d.z).length()>.004:
			yaw = lerp_angle(yaw,atan2(-d.x,-d.z),1.-exp(-delta*9.))
		if u>=1.:
			_flight = {}
		return
	if not _path.is_empty():
		var to := _path[0]
		var way := Vector3(to.x-position.x,0,to.z-position.z)
		var step := _pace*delta
		if way.length()<=maxf(step,.05):
			_path.remove_at(0)
		else:
			position += way.normalized()*step
			yaw = lerp_angle(yaw,atan2(-way.x,-way.z),1.-exp(-delta*8.))
	if Ground.open(position.x,position.z) and absf(position.y-Ground.height(position.x,position.z))<.8:
		position.y = lerpf(position.y,Ground.height(position.x,position.z),1.-exp(-delta*12.))
	if _hop>0.:
		var t: float = get_meta("hop_t")+delta/.36
		set_meta("hop_t",t)
		body.position.y = _hop*4.*t*(1.-t) if t<1. else 0.
		if t>=1.:
			_hop = 0.

## 고개: 사람을 보거나, 홱홱 딴 데를 본다.
func _glance(delta: float) -> void:
	_turn_wait -= delta
	if gaze_at.y>-90.:
		var d := gaze_at-(position+Vector3.UP*height()*.8)
		_turn_to = Vector2(clampf(wrapf(atan2(-d.x,-d.z)-yaw,-PI,PI),-1.15,1.15),clampf(atan2(d.y,Vector2(d.x,d.z).length()),-.5,.6))
	elif _turn_wait<=0.:
		_turn_wait = randf_range(.7,2.6) if id!="capybara" else randf_range(4.,8.)
		_turn_to = Vector2(randf_range(-.8,.8),randf_range(-.18,.25)) if randf()<.7 else Vector2.ZERO
	_turn = _turn.lerp(_turn_to,1.-exp(-delta*(2.2 if id=="capybara" else 11.)))

func _shape(flying: bool) -> void:
	var w := _walk
	var s := sin(_phase)
	var breath := .012*sin(_clock*2.1)
	var u := act_t
	var on := sin(PI*clampf(u,0.,1.)) if u>=0. else 0.
	var bob := absf(s)*.035*w
	var body_turn := Vector3(0,0,s*.11*w)
	var body_shift := Vector3(0,bob,0)
	var body_size := Vector3(1.-breath,1.+breath*1.5,1.-breath)
	var head := Vector3(_turn.y*.75,_turn.x,-_turn.x*.12)
	var head_shift := Vector3.ZERO
	var wing := .04*sin(_clock*1.7)
	var wing_l := Vector3(0,0,-wing)
	var wing_r := Vector3(0,0,wing)
	var tail := Vector3(0,.10*sin(_clock*3.1),0)
	var leg := s*.62*w
	match id:
		"hen":
			head_shift.z = -.055*sin(_phase*2.)*w
			if u>=0.:         # 꼬꼬댁 하며 날개를 푸드덕
				var flap := on*(.75+.55*sin(_clock*44.))
				wing_l.z = -flap*1.3
				wing_r.z = flap*1.3
				body_turn.x = .16*on
				head.x += .35*on
			elif w<.05:       # 가끔 바닥을 쫀다
				var peck := ToonFactory.peck_pulse(fposmod(_clock*.7,2.2))
				body_turn.x = -.42*peck
				head.x -= .55*peck
		"bushtit":
			if u>=0.:
				body_turn.x = -TAU*smoothstep(0.,1.,u)
				body_shift.y += .22*on
			else:
				body_shift.y += absf(sin(_clock*3.4))*.018*(1.-w)
			body_turn.x += _spun
			var puff := 1.+.05*sin(_clock*1.3)
			body_size *= Vector3(puff,2.-puff,puff)
		"duck":
			tail.y = .5*sin(_clock*17.)*maxf(on,maxf(0.,sin(_clock*.9)-.7)*3.)
			if u>=0.:
				head.x += .45*on
				wing_l.z = -.9*on*(.8+.2*sin(_clock*30.))
				wing_r.z = -wing_l.z
				head_shift.y = .03*on*signf(sin(_clock*18.))
		"owl":
			if u>=0.:         # 고개가 뒤로 한 바퀴 돌아갔다 온다
				head = Vector3(0,2.9*sin(TAU*u),0)
				body_size *= Vector3(1.+.08*on,1.-.03*on,1.+.08*on)
			else:
				head.z = .30*sin(floorf(_clock*.45)*2.3)
		"eagle":
			if u>=0.:         # 날개를 쫙 펴고 턱을 든다
				var spread := smoothstep(0.,.18,u)*(1.-smoothstep(.80,1.,u))
				wing_l = Vector3(0,.25*spread,-1.55*spread-.06*sin(_clock*16.)*spread)
				wing_r = Vector3(0,-.25*spread,1.55*spread+.06*sin(_clock*16.)*spread)
				head = Vector3(.42*spread,0,.10*sin(_clock*26.)*spread)
		"capybara":
			# 멍. 유자만 살짝 흔들린다.
			for side in ["L","R"]:
				var flick := maxf(0.,sin(_clock*1.1+(0. if side=="L" else 2.2))-.93)*14.
				_pose("Ear"+side,Vector3(-.5*flick,0,0))
			_pose("Yuzu",Vector3(.10*sin(_clock*2.)+.25*on*sin(_clock*15.),0,.09*sin(_clock*1.6)+.10*s*w))
			for k in 4:
				_pose(["LegFL","LegFR","LegRL","LegRR"][k],Vector3((s if k in [0,3] else -s)*.5*w,0,0))
			body_turn.z *= .45
			head.x += .22*on
		"penguin":
			body_turn.z = s*.22*w
			body_turn.y = s*.12*w
			var row := on*(.75+.65*sin(_clock*24.))
			wing_l.z = -(.16+.28*w)-row
			wing_r.z = (.16+.28*w)+row
			head.x += .30*on
			body_shift.y += .10*absf(sin(_clock*12.))*on
		"lucky":
			# 앞발을 까딱까딱
			var wave := sin(_clock*(7.5 if u>=0. else 3.4))
			wing_r = Vector3(-.42-.42*wave,0,.04)
			wing_l = Vector3(.03*sin(_clock*1.7),0,0)
			head.z += .10*sin(_clock*1.7)+.16*on*sin(_clock*15.)
			body_shift.y += .13*absf(sin(_clock*11.))*(on+w)
			leg = 0.
			tail = Vector3(0,0,.12*sin(_clock*2.3))
	if flying:
		var beat := sin(_clock*(15. if id=="eagle" else 24.))
		wing_l = Vector3(0,.2,-1.35-.55*beat)
		wing_r = Vector3(0,-.2,1.35+.55*beat)
		body_turn = Vector3(-.35,0,0)
		body_shift.y = .05*beat
		leg = .7
	_pose("Body",body_turn,body_shift,body_size)
	_pose("Head",head,head_shift)
	_pose("WingL",wing_l)
	_pose("WingR",wing_r)
	_pose("Tail",tail)
	_pose("LegL",Vector3(leg,0,0),Vector3(0,maxf(0.,s)*.05*w,0))
	_pose("LegR",Vector3(-leg if not flying else leg,0,0),Vector3(0,maxf(0.,-s)*.05*w,0))

## 눈동자는 몸이 움직이는 반대쪽으로 쏠렸다가 돌아온다. 가끔 깜빡인다.
func _roll_eyes(delta: float, moved: Vector3) -> void:
	if _eyes.is_empty():
		return
	var push := (moved-_last_move).rotated(Vector3.UP,-yaw)/maxf(delta,.001)
	_last_move = moved
	_blink -= delta
	if _blink<-.16:
		_blink = randf_range(2.,5.5) if id!="capybara" else randf_range(3.,7.)
	var shut := sin(PI*clampf(-_blink/.16,0.,1.)) if _blink<0. else 0.
	var closed := maxf(lid if lid>=0. else float(look.lid),shut)
	for eye in _eyes:
		var pull: Vector2 = eye.home-eye.at
		eye.v += (pull*90.-eye.v*7.+Vector2(push.x,-push.y)*26.)*minf(delta,.03)
		eye.at = (eye.at+eye.v*minf(delta,.03)).limit_length(.36)
		(eye.node as MeshInstance3D).set_instance_shader_parameter("look",Vector4(eye.at.x,eye.at.y,closed,0))
