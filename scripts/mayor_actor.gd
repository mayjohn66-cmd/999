extends "res://scripts/clay_actor.gd"
## 구포구청장 (v5.5 엔딩). 도도하게 나와 확성기로 소리치다가, 비둘기에 파묻혀 백기를 흔든다.
## 점토 모델은 tools/build_mayor.py가 빚는다. 정식 npc_mayor.glb가 오면 바꿔 끼울 자리다.

const SHOULDER := Vector3(.178,.790,0)
const ELBOW := Vector3(.272,.650,-.005)
const WRIST := Vector3(.336,.515,-.020)

var megaphone := 0.0      # 확성기 0 내림, 1 입에 댐
var shout := 0.0          # 입을 크게 벌린 정도
var panic := 0.0          # 0 도도함, 1 울상
var surrender := 0.0      # 백기를 든 정도
var tremble := 0.0
var pole := 0.0           # 깃대를 더 뽑아 올린 길이 (더미 위로 깃발만 나올 때)
var _flag: Node3D
var _cloth: ShaderMaterial
var _drops: Array[Dictionary] = []
var _eyes_mat: ShaderMaterial

func setup(_kind := "mayor", at := Vector3.ZERO, facing := 0.0) -> void:
	super("mayor",at,facing)
	_eyes_mat = _eye_material("mayor")
	var hand := BoneAttachment3D.new()
	_skeleton.add_child(hand)
	hand.bone_name = "HandR"
	_flag = Node3D.new()
	_flag.position = Vector3(.014,-.035,-.002)
	hand.add_child(_flag)
	var pole := CylinderMesh.new()
	pole.top_radius = .011
	pole.bottom_radius = .013
	pole.height = .74
	pole.radial_segments = 8
	ToonFactory._add_mesh(_flag,pole,ToonFactory.make_toon_mat(Color("#a8743f"),.006),Vector3(0,.27,0))
	var cloth := PlaneMesh.new()
	cloth.size = Vector2(.46,.32)
	cloth.subdivide_width = 14
	cloth.subdivide_depth = 6
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.center_offset = Vector3(.23,0,0)
	_cloth = ShaderMaterial.new()
	_cloth.shader = preload("res://scripts/flag_cloth.gdshader")
	var sheet := MeshInstance3D.new()
	sheet.mesh = cloth
	sheet.material_override = _cloth
	sheet.position = Vector3(.008,.46,0)
	_flag.add_child(sheet)
	_flag.hide()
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

## 발코니처럼 지도에 없는 곳을 곧장 걷는다.
func stroll(to: Vector3, pace := 1.1) -> void:
	_path = PackedVector3Array([to])
	_pace = pace

func height() -> float:
	return 1.44*float(look.size)

## 두 마디 팔로 손목을 target(몸 기준 자리)에 놓는다. 짧은 팔이라 모자라면 만화처럼 조금 늘어난다.
func _reach(side: String, target: Vector3, hint: Vector3, palm := Quaternion.IDENTITY) -> void:
	var m := Vector3(-1. if side=="L" else 1.,1,1)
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
	_skeleton.set_bone_pose_rotation(_bone["Arm"+side],q1)
	_skeleton.set_bone_pose_rotation(_bone["Fore"+side],q1.inverse()*q2)
	_skeleton.set_bone_pose_position(_bone["Fore"+side],q1.inverse()*(elbow-s))
	_skeleton.set_bone_pose_rotation(_bone["Hand"+side],q2.inverse()*palm)
	_skeleton.set_bone_pose_position(_bone["Hand"+side],q2.inverse()*(target-elbow))

func _shape(_flying: bool) -> void:
	var w := _walk
	var s := sin(_phase)
	var t := _clock
	var shake := tremble*sin(t*47.)*.012
	var breath := .010*sin(t*2.2)
	var up := surrender
	lid = lerpf(.30,0.,maxf(panic,shout*.6))
	_eyes_mat.set_shader_parameter("pupil_size",lerpf(.44,.24,panic))
	_pose("Body",Vector3(-.16*w+.05*panic*sin(t*9.)*(1.-w),s*.16*w,s*.06*w),Vector3(shake,absf(s)*.045*w,0),Vector3(1.-breath,1.+breath*1.6,1.-breath))
	_pose("Head",Vector3(_turn.y*.7+.10*megaphone*(1.-panic)-.05*panic,_turn.x,-_turn.x*.10+.05*sin(t*31.)*shout),Vector3(0,.006*sin(t*31.)*shout,0))
	_pose("Hair",Vector3(.10*s*w+.05*sin(t*2.6),0,.12*sin(_phase*.5)*w+.05*sin(t*31.)*shout))
	_pose("LegL",Vector3(s*.85*w,0,0),Vector3(0,maxf(0.,s)*.05*w,0))
	_pose("LegR",Vector3(-s*.85*w,0,0),Vector3(0,maxf(0.,-s)*.05*w,0))
	# 도도할 때는 눈썹 안쪽이 내려가고, 울상일 때는 올라간다
	var brow := lerpf(.30,-.46,panic)
	var lift := Vector3(0,lerpf(-.012,.004,panic),-.004)
	_pose("BrowL",Vector3(0,0,-brow),lift)
	_pose("BrowR",Vector3(0,0,brow),lift+Vector3(0,.010*(1.-panic)*(1.-shout),0))
	var open := .10+.13*panic+shout*(.85+.35*absf(sin(t*13.)))
	_pose("Mouth",Vector3(0,0,.16*(1.-panic)*(1.-shout)),Vector3(.010*(1.-panic)*(1.-shout),0,0),Vector3(lerpf(.72,1.05,maxf(panic,shout)),open,.8+.3*shout))
	# 왼손: 허리에 얹는다 → 허둥지둥 흔든다
	var flail := Vector3(-.36-.03*sin(t*19.),.98+.09*sin(t*17.),-.06)
	var hip := Vector3(-.205,.560,-.075)
	var swing := Vector3(-.255,.56,-.12*s)
	_reach("L",hip.lerp(swing,w*(1.-panic)).lerp(flail,maxf(panic*(1.-w*.4),0.)),Vector3(-1.,-.25,.35))
	# 오른손: 확성기를 입에 대거나, 백기를 높이 흔든다
	var rest := Vector3(.300,.560,-.075)
	var mouth := Vector3(.118,.862,-.300)
	var high := Vector3(.225+.085*sin(t*6.4),1.17,-.03)
	var at := rest.lerp(mouth,megaphone).lerp(high,up)
	var palm := Quaternion.from_euler(Vector3(lerpf(-.35,.05,megaphone),lerpf(0.,.16,megaphone),lerpf(.12,.05,megaphone)))
	_reach("R",at,Vector3(1.,-.55,.2),palm.slerp(Quaternion.from_euler(Vector3(0,0,-.42*sin(t*6.4+.5))),up))
	_pose("Mega",Vector3(0,0,.03*sin(t*60.)*shout),Vector3.ZERO,Vector3.ONE*maxf(.001,1.-smoothstep(.0,.1,up)))
	_flag.visible = up>.05
	_flag.position.y = -.035+pole
	_cloth.set_shader_parameter("time_now",t)
	_cloth.set_shader_parameter("sway",cos(t*6.4+.5))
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
			var out: float = row.side*(.27+.24*u)
			node.position = Vector3(out,1.22+.26*u-.42*u*u,-.06)*float(look.size)
			node.rotation.z = -row.side*(.9+.5*u)
			node.scale = Vector3.ONE*(1.-.35*u)*float(look.size)
