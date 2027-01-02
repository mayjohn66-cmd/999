extends "res://scripts/clay_actor.gd"
## 시장님: 머리가 벗어진 성난 할아버지. 저녁마다 뛰쳐나와 사람을 쫓아내고, 발코니에서 확성기로 애원하다가, 엔딩에서 비둘기에 파묻혀 백기를 흔든다.
## 몸은 기획이 준 mayor_bald.glb에 tools/rig_mayor.py가 관절을 넣은 것이고, 눈동자와 입은 mayor.gdshader가 그린다.

const Model = preload("res://scripts/model_actor.gd")
const ART := preload("res://assets/models/npcs/mayor_bald.png")
const FACE := preload("res://scripts/mayor.gdshader")
const CLOTH := preload("res://scripts/flag_cloth.gdshader")
# 오른쪽 관절의 자리 (tools/rig_mayor.py와 같은 값). 왼쪽은 뒤집어 쓴다
const COLLAR := Vector3(.060,1.120,.060)
const SHOULDER := Vector3(.205,1.105,.070)
const ELBOW := Vector3(.335,.922,.078)
const WRIST := Vector3(.462,.770,.030)
const PALM := Vector3(.063,-.092,-.030)      # 손목에서 손바닥 한가운데까지
const NECK := Vector3(0,1.235,.020)
const LIPS := Vector3(0,.030,-.225)          # 목에서 입술 앞까지
const PIPE := Vector3(0,.095,.093)           # 확성기를 쥔 손에서 입 대는 곳까지
const BEHIND := Vector3(.070,.900,.325)      # 뒷짐 진 손목
# 발목에서 본 신발 바닥: 뒤꿈치 양쪽, 볼 양쪽, 앞코
const SOLE := [Vector3(-.060,-.105,.085),Vector3(.065,-.105,.085),Vector3(-.050,-.105,-.150),Vector3(.090,-.105,-.150),Vector3(.020,-.090,-.205)]
const CROWN := Vector3(0,.405,-.035)         # 목에서 정수리까지

var megaphone := 0.0      # 확성기 0 내림, 1 입에 댐
var shout := 0.0          # 입을 크게 벌린 정도
var panic := 0.0          # 0 성난 얼굴, 1 울상
var surrender := 0.0      # 백기를 든 정도
var tremble := 0.0
var glad := 0.0           # 항복한 뒤의 누그러진 얼굴
var proud := 0.0          # 뒷짐을 지고 가슴을 편 정도
var shoo := 0.0           # 성난 얼굴 그대로 두 팔을 크게 휘저어 쫓아내는 정도
var struggle := 0.0       # 파묻혀 버둥거리는 정도: 몸이 좌우로 22도씩 흔들린다
var armed := true         # 확성기를 들었다
var limp := 0.0           # 백기를 힘없이 젓는 정도
var sprout := 0.0         # 백기를 든 손을 더 뻗어 올린 길이 (더미 위로 손이 나온다)
var flag_size := 1.0
var _flag: Node3D
var _horn: Node3D
var _cloth: ShaderMaterial
var _face: ShaderMaterial
var _drops: Array[Dictionary] = []
var _wink := 2.0
var _cough := 9.0         # 헛기침을 시작한 지 몇 초
var _start := 9.0         # 화들짝 놀란 지 몇 초
var _wave := 0.0          # 백기를 젓는 박자

const ROLL := .384        # 22도
const ROLL_BEAT := 21.    # 1초에 세 번 남짓
const COUGH := 1.05

func setup(_kind := "mayor", at := Vector3.ZERO, facing := 0.0, _height := 0., _wash := "", _trim_none := {}) -> void:
	super("mayor",at,facing,LOOKS.mayor.high)
	_face = ShaderMaterial.new()
	_face.shader = FACE
	_face.set_shader_parameter("art",ART)
	var line := ShaderMaterial.new()
	line.shader = Model._line_shader()
	line.set_shader_parameter("width",.0062)
	line.set_shader_parameter("back",.016)
	_face.next_pass = line
	for mesh: MeshInstance3D in _skeleton.find_children("*","MeshInstance3D",true,false):
		mesh.set_surface_override_material(0,_face)
	var hand := BoneAttachment3D.new()
	_skeleton.add_child(hand)
	hand.bone_name = "HandR"
	# 쥔 주먹의 틀: 손을 앞으로 뻗으면(x축으로 90도) 틀의 위아래가 몸의 위아래와 같아진다
	var grip := Node3D.new()
	grip.transform = Transform3D(Basis(Vector3.RIGHT,-PI*.5),PALM)
	hand.add_child(grip)
	_flag = Node3D.new()
	grip.add_child(_flag)
	var stick := CylinderMesh.new()
	stick.top_radius = .011
	stick.bottom_radius = .013
	stick.height = .74
	stick.radial_segments = 8
	ToonFactory._add_mesh(_flag,stick,ToonFactory.make_toon_mat(Color("#a8743f"),.006),Vector3(0,.27,0))
	var plane := PlaneMesh.new()
	plane.size = Vector2(.46,.32)
	plane.subdivide_width = 14
	plane.subdivide_depth = 6
	plane.orientation = PlaneMesh.FACE_Z
	plane.center_offset = Vector3(.23,0,0)
	_cloth = ShaderMaterial.new()
	_cloth.shader = CLOTH
	var sheet := MeshInstance3D.new()
	sheet.mesh = plane
	sheet.material_override = _cloth
	sheet.position = Vector3(.008,.46,0)
	_flag.add_child(sheet)
	_flag.hide()
	_horn = _build_horn()
	grip.add_child(_horn)
	var blue := StandardMaterial3D.new()
	blue.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blue.albedo_color = Color("#6cc7f2")
	blue.next_pass = ToonFactory._get_outline_pass(.004)
	for i in 5:
		var drop := SphereMesh.new()
		drop.radius = .022
		drop.height = .070
		drop.radial_segments = 10
		drop.rings = 6
		var node := MeshInstance3D.new()
		node.mesh = drop
		node.material_override = blue
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		add_child(node)
		_drops.append({"node":node,"t":float(i)*.2,"side":-1. if i%2==0 else 1.})

## 확성기: 주먹 위에 얹힌 몸통, 앞으로 벌어지는 나팔, 뒤쪽 입 대는 곳
func _build_horn() -> Node3D:
	var root := Node3D.new()
	var white := ToonFactory.make_toon_mat(Color("#f4f1ea"),.005)
	var red := ToonFactory.make_toon_mat(Color("#d8392f"),.005)
	var dark := ToonFactory.make_toon_mat(Color("#3a3f4c"),.004)
	var grip := BoxMesh.new()
	grip.size = Vector3(.030,.125,.040)
	ToonFactory._add_mesh(root,grip,dark,Vector3(0,.005,0))
	var pipe := func(front: float, back: float, long: float, mat: Material, z: float, capped := true) -> void:
		var tube := CylinderMesh.new()
		tube.top_radius = front
		tube.bottom_radius = back
		tube.height = long
		tube.radial_segments = 20
		tube.rings = 1
		tube.cap_top = capped
		var node := ToonFactory._add_mesh(root,tube,mat,Vector3(0,.095,z))
		node.rotation.x = -PI*.5
	pipe.call(.040,.040,.125,white,.005)
	pipe.call(.034,.046,.026,dark,.080)
	pipe.call(.092,.038,.200,white,-.155)
	pipe.call(.102,.092,.024,red,-.265)
	pipe.call(.084,.084,.004,dark,-.2775)
	pipe.call(.046,.046,.004,ToonFactory.make_toon_mat(Color("#1f222b"),0.),-.2795)
	return root

## 발코니처럼 지도에 없는 곳을 곧장 걷는다.
func stroll(to: Vector3, pace := 1.1) -> void:
	_path = PackedVector3Array([to])
	_pace = pace

## 정수리. 첫 새가 여기 앉는다.
func crown() -> Vector3:
	return _skeleton.global_transform*(_skeleton.get_bone_global_pose(_bone.Head)*CROWN)

## 크흠! 주먹을 입에 대고 두 번 헛기침한다.
func clear_throat() -> void:
	_cough = 0.

## 화들짝: 몸이 위로 죽 늘어났다가 움츠러든다.
func startle() -> void:
	_start = 0.

func advance(delta: float) -> void:
	_cough += delta
	_start += delta
	_wave += delta*lerpf(6.4,2.5,limp)
	super(delta)
	body.rotation.z = struggle*ROLL*sin(_clock*ROLL_BEAT)

## 놀란 뒤 t초의 키: 1.26배까지 늘었다가 .88로 눌리고 제 키로 돌아온다.
static func spring(t: float) -> float:
	const KEYS := [[0.,1.],[.07,1.26],[.18,1.21],[.31,.88],[.44,1.05],[.58,1.]]
	for k in KEYS.size()-1:
		if t<KEYS[k+1][0]:
			return lerpf(KEYS[k][1],KEYS[k+1][1],smoothstep(KEYS[k][0],KEYS[k+1][0],t))
	return 1.

## 두 마디 팔로 손목을 target(가슴 기준 자리)에 놓는다. 모자라면 만화처럼 조금 늘어난다.
## hint는 팔꿈치가 향할 쪽, palm은 손이 도는 각도, fist는 손가락을 오므린 정도.
func _reach(side: String, target: Vector3, hint: Vector3, palm: Quaternion, fist: float) -> void:
	var sign_x := -1. if side=="L" else 1.
	var m := Vector3(sign_x,1,1)
	# 팔을 들면 어깨도 따라 올라간다
	var shrug := Quaternion(Vector3.BACK,sign_x*.50*smoothstep(-.10,.32,target.y-SHOULDER.y))
	_skeleton.set_bone_pose_rotation(_bone["Clav"+side],shrug)
	var back := shrug.inverse()
	target = COLLAR*m+back*(target-COLLAR*m)
	hint = back*hint
	palm = back*palm
	var s := SHOULDER*m
	var up := ELBOW*m-s
	var fore := WRIST*m-ELBOW*m
	var to := target-s
	var d := maxf(.08,to.length())
	var stretch := maxf(1.,d/((up.length()+fore.length())*.985))
	var a := up.length()*stretch
	var b := fore.length()*stretch
	var way := to/d
	var bend := hint-way*hint.dot(way)
	bend = bend.normalized() if bend.length()>.001 else Vector3.DOWN
	var c := clampf((a*a+d*d-b*b)/(2.*a*d),-1.,1.)
	var elbow := s+way*a*c+bend*a*sqrt(maxf(0.,1.-c*c))
	var q1 := Quaternion(up.normalized(),(elbow-s).normalized())
	var q2 := Quaternion(fore.normalized(),(target-elbow).normalized())
	# 손목이 비틀리지 않게 아래팔이 손의 돌림을 반쯤 나눠 갖는다
	var rel := q2.inverse()*palm
	var axis := fore.normalized()
	var spin := Vector3(rel.x,rel.y,rel.z).dot(axis)
	if spin*spin+rel.w*rel.w>.0001:
		q2 = q2*Quaternion.IDENTITY.slerp(Quaternion(axis.x*spin,axis.y*spin,axis.z*spin,rel.w).normalized(),.55)
	_skeleton.set_bone_pose_rotation(_bone["Arm"+side],q1)
	_skeleton.set_bone_pose_rotation(_bone["Fore"+side],q1.inverse()*q2)
	_skeleton.set_bone_pose_position(_bone["Fore"+side],q1.inverse()*(elbow-s))
	_skeleton.set_bone_pose_rotation(_bone["Hand"+side],q2.inverse()*palm)
	_skeleton.set_bone_pose_position(_bone["Hand"+side],q2.inverse()*(target-elbow))
	_pose("Grip"+side,Vector3(0,0,-sign_x*lerpf(-.12,1.30,fist)))
	_pose("Tip"+side,Vector3(0,0,-sign_x*lerpf(-.10,1.45,fist)))
	_pose("Thumb"+side,Vector3(-.15*fist,0,sign_x*lerpf(-.10,.55,fist)))

func _shape(_in_air: bool) -> void:
	var w := _walk
	var s := sin(_phase)
	var c := cos(_phase)
	var t := _clock
	var up := surrender
	var fear := maxf(panic,tremble*.6)
	var shake := tremble*sin(t*47.)*.018
	var tall_now := spring(_start)
	var stretch := Vector3(1./sqrt(tall_now),tall_now,1./sqrt(tall_now))
	var ahem := smoothstep(.0,.31,_cough)*(1.-smoothstep(COUGH-.32,COUGH,_cough))
	var hack := maxf(exp(-absf(_cough-.38)*16.),exp(-absf(_cough-.64)*16.))*ahem      # 콜록, 콜록
	var breath := .008*sin(t*2.2)
	# 다리: 앞으로 뻗을 때 무릎을 접고, 딛는 발의 신발 바닥이 땅에 닿게 몸을 내린다
	var hips := [s*.62*w,-s*.62*w]
	var knees := [maxf(0.,c)*1.15*w,maxf(0.,-c)*1.15*w]
	var twist := Vector3(0,-s*.13*w,s*.03*w)
	_pose("Body",twist,Vector3.ZERO,stretch)
	var low := 9.
	for k in 2:
		var side: String = ["L","R"][k]
		_pose("Leg"+side,Vector3(hips[k],0,0))
		_pose("Shin"+side,Vector3(-knees[k],0,0))
		_pose("Foot"+side,Vector3(knees[k]*.45-hips[k]*.35,0,0))
		var foot := _skeleton.get_bone_global_pose(_bone["Foot"+side])
		for at: Vector3 in SOLE:
			low = minf(low,(foot*(at*Vector3(-1. if k==0 else 1.,1,1))).y)
	_pose("Body",twist,Vector3(shake,-low+.025*absf(c)*w,0),stretch)
	var sob := panic*sin(t*9.)*(1.-w)
	# 뒷짐: 걸을 때도 몸을 숙이지 않고 가슴과 턱을 내민다
	_pose("Chest",Vector3(lerpf(-.17*w,.10,proud)-.05*megaphone*(1.-panic)+.04*sob+.05*panic*(1.-w)-.10*hack,s*lerpf(.24,.09,proud)*w,s*.05*w+.015*sin(t*31.)*shout),Vector3.ZERO,
		Vector3(1.-breath,1.+breath*1.6,1.-breath)*Vector3(1.+.03*proud,1.,1.+.05*proud))
	var nod := Vector3(_turn.y*.75+.06*megaphone*(1.-panic)-.03*panic+lerpf(.10*w,.05,proud)+.03*sin(t*31.)*shout-.20*hack-.05*ahem,_turn.x*.85-s*.10*w*(1.-proud),-_turn.x*.10+.04*sin(t*27.)*shout+.05*sob)
	_pose("Head",nod,Vector3(0,.006*sin(t*31.)*shout,0))
	# 얼굴: 성나면 눈썹 안쪽이 내려가고, 울상이면 올라간다
	var brow := lerpf(lerpf(-.10*shout,.42,glad),.86,panic)
	var lift := Vector3(0,lerpf(lerpf(-.004*shout,.010,glad),.017,panic)+.004*sin(t*31.)*shout,-.004*panic)
	_pose("BrowL",Vector3(0,0,brow),lift)
	_pose("BrowR",Vector3(0,0,-brow),lift)
	var open := clampf(shout*(.72+.28*absf(sin(t*13.)))+.10*panic*(1.-shout)*maxf(0.,sin(t*5.)),0.,1.)
	_pose("Jaw",Vector3(-.20*open-.02*panic*sin(t*23.),0,0),Vector3(0,-.006*open,-.016*open))
	_wink -= get_process_delta_time() if is_inside_tree() else 0.
	if _wink<-.15:
		_wink = randf_range(1.6,4.2)
	_face.set_shader_parameter("lid",sin(PI*clampf(-_wink/.15,0.,1.)) if _wink<0. else 0.)
	_face.set_shader_parameter("mouth",open)
	_face.set_shader_parameter("wobble",panic*(1.-smoothstep(.03,.30,open)))
	_face.set_shader_parameter("smile",glad)
	_face.set_shader_parameter("beat",t)
	_face.set_shader_parameter("raise",smoothstep(.05,.6,brow))
	_face.set_shader_parameter("to_head",Projection(_skeleton.get_bone_global_rest(_bone.Head)*_skeleton.get_bone_global_pose(_bone.Head).affine_inverse()))
	_face.set_shader_parameter("pupil",lerpf(.0125,.0080,fear)-.0012*shout)
	var ahead := (_turn_to-_turn)*.022
	_face.set_shader_parameter("gaze",Vector2(clampf(-ahead.x-_turn.x*.006,-.016,.016),clampf(ahead.y+_turn.y*.010,-.012,.012))+Vector2(sin(t*41.),cos(t*37.))*.0016*fear)
	# 왼손: 허리춤에서 주먹을 쥔다 → 호통칠 때 삿대질 → 허둥지둥 흔든다
	var ease_l := Quaternion.from_euler(Vector3(.75,0,.10))
	var hip := Vector3(-.330,.790,-.020)
	var swing := Vector3(-.335,.850+.03*absf(s),-.03-.20*s)
	var fist := Vector3(-.330,1.210+.045*sin(t*21.),-.215)
	var flail := Vector3(-.415-.035*sin(t*19.),1.310+.085*sin(t*17.),-.115)
	var rage := megaphone*shout*(1.-panic)
	# 뒷짐을 먼저 풀고 양옆으로 손을 빼낸 뒤 어깨 높이까지 들어 올린다.
	var flinch := panic*(1.-w*.25)*smoothstep(.045,.235,_start)
	var release_arc := .14*sin(PI*proud)*panic
	var left := hip.lerp(swing,w).lerp(BEHIND*Vector3(-1,1,1),proud).lerp(fist,rage).lerp(flail,flinch)
	left.x -= release_arc
	var turn_l := ease_l.slerp(Quaternion.from_euler(Vector3(1.35,0,0)),w).slerp(Quaternion.from_euler(Vector3(-.5,0,-1.5)),proud)
	turn_l = turn_l.slerp(Quaternion.from_euler(Vector3(2.75,.15,.10)),rage).slerp(Quaternion.from_euler(Vector3(2.80,-.35,-.25-.35*sin(t*19.+.6))),flinch)
	var sweep := t*17.
	left = left.lerp(Vector3(-.42-.12*sin(sweep),1.27+.25*sin(sweep+.5),-.30-.12*cos(sweep)),shoo)
	turn_l = turn_l.slerp(Quaternion.from_euler(Vector3(2.70,-.35,-.25-.55*sin(sweep+.6))),shoo)
	_reach("L",left,Vector3(-1.,-.30-.4*rage,lerpf(.45,.10,proud)),turn_l,lerpf(lerpf(.75,.25,glad),0.,maxf(panic,shoo)))
	# 오른손: 확성기를 입에 대거나, 헛기침하는 입을 가리거나, 허둥대거나, 백기를 높이 흔든다
	var rest := Vector3(.350,.790,-.020).lerp(Vector3(.335,.850+.03*absf(s),-.03+.20*s),w)
	# 확성기는 고개가 향한 쪽을 가리키고, 얼굴이 보이게 살짝 아래로 숙인다
	var face := Quaternion.from_euler(nod)
	var aim := face*Quaternion.from_euler(Vector3(-.16+.9*minf(0.,_turn.y)+.02*sin(t*60.)*shout,-.05,0))
	var hold := aim*Quaternion(Vector3.RIGHT,PI*.5)
	var mouth := NECK+face*LIPS-aim*PIPE-hold*PALM
	# 백기는 더미 위로 손을 뻗을 때(sprout) 몸 한가운데로 올라오고, 힘없이 저을수록 크게 기운다
	var out := clampf(sprout/.4,0.,1.)
	var high := Vector3(lerpf(.385,.05,out)+.055*sin(_wave),1.365+sprout,lerpf(-.085,.0,out))
	var turn_r := Quaternion.from_euler(Vector3(.35,0,-.05)).slerp(Quaternion.from_euler(Vector3(1.35,0,0)),w)
	turn_r = turn_r.slerp(Quaternion.from_euler(Vector3(-.5,0,1.5)),proud)
	var wild := flinch*float(not armed)
	var cover := Quaternion.from_euler(Vector3(1.9,0,.95))
	turn_r = turn_r.slerp(Quaternion.from_euler(Vector3(2.80,.35,.25+.35*sin(t*18.1+2.1))),wild)
	turn_r = turn_r.slerp(face*cover,ahem)
	turn_r = turn_r.slerp(hold,megaphone)
	turn_r = turn_r.slerp(Quaternion(Vector3.BACK,-lerpf(.42,.52,limp)*sin(_wave+.5))*Quaternion(Vector3.RIGHT,1.35),up)
	var hand := rest.lerp(BEHIND,proud).lerp(Vector3(.415+.035*sin(t*18.1+1.),1.310+.085*sin(t*16.2+1.9),-.115),wild)
	hand.x += release_arc
	hand = hand.lerp(Vector3(.42+.12*sin(sweep+1.9),1.27+.25*sin(sweep+2.4),-.30-.12*cos(sweep+1.9)),shoo)
	turn_r = turn_r.slerp(Quaternion.from_euler(Vector3(2.70,.35,.25+.55*sin(sweep+2.5))),shoo)
	# 손목이 등에서 입까지 몸통을 관통하지 않도록 오른쪽 허리를 돌아간다.
	var cover_at := NECK+face*(LIPS+Vector3(.02,-.045+.02*hack,-.055))-face*cover*PALM
	hand = hand.lerp(cover_at,ahem)+Vector3(.27,-.13,0.)*sin(PI*ahem)*proud
	_reach("R",hand.lerp(mouth,megaphone).lerp(high,up),Vector3(1.,-.55-.3*megaphone,lerpf(.35-.3*megaphone,.10,proud)),turn_r,lerpf(1.,0.,maxf(wild,shoo)*(1.-up)*(1.-megaphone)))
	_horn.scale = Vector3.ONE*maxf(.001,1.-smoothstep(.0,.1,up))
	_horn.visible = armed and up<.1
	_flag.visible = up>.05
	_flag.scale = Vector3.ONE*flag_size
	_cloth.set_shader_parameter("time_now",t)
	_cloth.set_shader_parameter("sway",cos(_wave+.5))
	_cloth.set_shader_parameter("limp",limp)
	_sweat()

func _sweat() -> void:
	for row in _drops:
		var node: MeshInstance3D = row.node
		row.t += get_process_delta_time()*1.35 if is_inside_tree() else 0.
		if row.t>=1.:
			row.t = 0.
		var on: bool = panic>.35
		node.visible = on and row.t<.8
		if on:
			var u: float = row.t/.8
			var out: float = row.side*(.235+.22*u)
			node.position = Vector3(out,1.545+.24*u-.40*u*u,-.05)*size
			node.rotation.z = -row.side*(.9+.5*u)
			node.scale = Vector3.ONE*(1.-.35*u)*size
