extends "res://scripts/plaza_animal.gd"
## 파일로 넣은 동물 모델 한 마리 (v5.6). 관절이 있는 참새·까마귀·갈매기도 같은 방식으로 움직인다.
## 파일에 동작이 들어 있으면 그 동작으로 걷고 쉬고 먹는다. 없으면 몸 전체를 통통 튕기고, 목을 구부려 두리번거린다.

## 동작 이름에 이 말이 들어 있으면 그 일에 쓴다 (대소문자는 상관없다). 나머지 동작은 재롱이 된다.
const CLIPS := {
	"walk": ["walk","걷"], "run": ["run","gallop","trot","뛰","달리"], "fly": ["flight","fly","flap","날"],
	"eat": ["eat","peck","bite","먹","쪼"], "stand": ["throw","stand","던지"], "idle": ["idle","breath","rest","쉬"],
}
const Santa = preload("res://scripts/santa.gd")
const SKIP := ["takeoff","landing","t-pose","tpose","reset","flapfast"]
const LINE := .0045               # 외곽선 굵기(m)
const BACK := .035                # 외곽선을 뒤로 물리는 거리(키에 대한 비율). 눈알 둘레와 접힌 자리에는 선이 생기지 않는다
const ART_MAX := 1024             # 그림 한 변. 이보다 크면 절반씩 줄여 쓴다

static var _kits := {}
static var _shaders := {}

var _model: MeshInstance3D        # 동작이 없는 모델
var _cap: Node3D                  # 동작이 없는 모델의 산타 모자 자리. 고개를 따라 돈다
var _crown := Vector4.ZERO
const Pose = preload("res://scripts/companion_pose.gd")
var _pose_rig: Pose
var _rig_fit: Transform3D
var _bird_flight: Pose.Wingbeats
var _player: AnimationPlayer
var _roles := {}                  # 하는 일 → 동작 이름
var _tricks: Array[String] = []
var _now := ""
var _cycle := 0.0                 # 걷는 동작 한 바퀴에 나아가는 거리(m). 모르면 0
var _front := .3
var _clock := 0.0
var _phase := 0.0
var _walk := 0.0
var _last_at := Vector3.ZERO
var _munch_t := -1.0
var _standing := false
var _lean := 0.0
var _swing := 0.0
var _turn := Vector2.ZERO         # 고개 (좌우, 위아래)
var _turn_to := Vector2.ZERO
var _wait := 2.0

## path는 넣은 파일의 길이거나 "rig:sparrow"처럼 원래 있던 새.
## turn_deg는 앞을 보게 돌리는 각도, tilt_deg는 누워 있는 모델을 세우는 각도.
func setup(path: String, at := Vector3.ZERO, facing := 0.0, height := .6, turn_deg := 0.0, tilt_deg := 0.0) -> void:
	id = path.get_file().get_basename()
	name = id
	tall = height
	body = Node3D.new()
	carrier.add_child(body)
	var box: AABB
	if path.begins_with("rig:"):
		box = _put_rig(path.substr(4))
	else:
		var kit := prepare(path,height,turn_deg,tilt_deg)
		box = kit.box
		if kit.has("mesh"):
			_model = MeshInstance3D.new()
			_model.mesh = kit.mesh
			body.add_child(_model)
			_crown = kit.crown
			_cap = Node3D.new()
			body.add_child(_cap)
			_cap.position = kit.pivot
			Santa.put(_cap,Vector3(_crown.x,_crown.y,_crown.z)-kit.pivot,_crown.w)
		else:
			_put_scene(kit,facing)
	_front = -box.position.z
	girth = clampf(maxf(box.size.x,box.size.z)*.42,.10,.62)
	Shadow.add(self,Vector2(clampf(box.size.x,.14,1.4),clampf(box.size.z,.14,1.6))*.95,Vector3(0,.012,box.get_center().z*.6),.44)
	_place(at,facing)
	_last_at = at
	_clock = randf()*9.
	_wait = randf_range(1.,4.)
	if _player:
		_play("idle")

## ---------------------------------------------------------------------------
## 동작이 있는 모델
## ---------------------------------------------------------------------------
func _put_rig(species: String) -> AABB:
	id = species
	var bird := ToonFactory.rigged_bird(species)
	bird.scale = Vector3.ONE*(tall/ToonFactory.BIRD_TALL)
	body.add_child(bird)
	_player = bird.get_meta("rig_player")
	_bird_flight = Pose.Wingbeats.new(species)
	_add_look(bird.find_children("*","Skeleton3D",true,false)[0])
	_cycle = float(ToonFactory.GAITS[species].x)*tall
	_sort_clips()
	return AABB(Vector3(-.27,0,-.62)*tall,Vector3(.54,1.,1.24)*tall)

func _put_scene(kit: Dictionary, facing: float) -> void:
	var holder := Node3D.new()
	holder.transform = kit.fit
	body.add_child(holder)
	var scene: Node = kit.scene.instantiate()
	holder.add_child(scene)
	for part: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		part.extra_cull_margin = tall
	var players := scene.find_children("*","AnimationPlayer",true,false)
	if not players.is_empty():
		_player = players[0]
		_sort_clips()
	# 산타 모자는 머리뼈(또는 머리 조각)에 붙어 함께 움직인다.
	var grip: Node = scene.get_node(kit.head.node)
	if grip is Skeleton3D and grip.find_bone("PlazaRoot")>=0:
		_pose_rig = Pose.new()
		_rig_fit = holder.transform
		_pose_rig.setup(grip,holder.basis,id,facing)
	if kit.head.bone!="":
		var on_bone := BoneAttachment3D.new()
		grip.add_child(on_bone)
		on_bone.bone_name = kit.head.bone
		grip = on_bone
	var cap := Node3D.new()
	cap.transform = kit.head.at
	grip.add_child(cap)
	Santa.put(cap,Vector3.ZERO,kit.crown.w)

func _sort_clips() -> void:
	for clip in _player.get_animation_list():
		var low := String(clip).to_lower()
		if SKIP.any(func(word: String) -> bool: return low.contains(word)):
			continue
		var job := ""
		for role: String in CLIPS:
			if job=="" and CLIPS[role].any(func(word: String) -> bool: return low.contains(word)):
				job = role
		if job!="" and not _roles.has(job):
			_roles[job] = clip
		elif job=="":
			_tricks.append(clip)
	if not _roles.has("idle") and _roles.is_empty() and _tricks.size()==1:
		_roles.idle = _tricks.pop_back()     # 이름 없는 동작 하나뿐이면 가만히 있을 때 쓴다
	if _bird_flight and _player.has_animation(&"Flight"):
		_roles.fly = &"Flight"
	for role: String in ["idle","walk","run","fly"]:
		if _roles.has(role):
			var motion := _player.get_animation(_roles[role])
			motion.loop_mode = Animation.LOOP_LINEAR
			if role in ["walk","run"]:
				_stay_in_place(motion)

## 앞으로 나아가며 걷는 동작이면 제자리걸음으로 바꾼다. 나아가는 것은 게임이 한다.
static func _stay_in_place(motion: Animation) -> void:
	for track in motion.get_track_count():
		if motion.track_get_type(track)!=Animation.TYPE_POSITION_3D or motion.track_get_key_count(track)<2:
			continue
		var last := motion.track_get_key_count(track)-1
		var from: Vector3 = motion.track_get_key_value(track,0)
		var drift: Vector3 = motion.track_get_key_value(track,last)-from
		if drift.length()<.02 or drift.length()<.2*from.length():
			continue
		for k in last+1:
			var at: Vector3 = motion.track_get_key_value(track,k)
			motion.track_set_key_value(track,k,at-drift*motion.track_get_key_time(track,k)/maxf(.01,motion.length))

func _play(role: String, speed := 1.) -> bool:
	return _play_clip(_roles.get(role,""),speed)

func _play_clip(clip: String, speed := 1.) -> bool:
	if clip=="":
		return false
	if _now!=clip or not _player.is_playing():
		_player.play(clip,.10)
		_now = clip
	_player.speed_scale = speed
	return true

## 걷고 날고 먹는 동작. 몸 전체를 움직이는 셈(_toy)이 맡아야 할 일이면 true.
func _act_out(speed: float) -> bool:
	if flying() or (launch_phase>=0. and _bird_flight):
		if _bird_flight:
			var span: float = _flight.long if flying() else launch_span
			var edge := minf(.29,span*.21)
			var elapsed: float = (_flight.t if flying() else launch_phase)*span
			if elapsed<edge and _player.has_animation(&"Takeoff"):
				return not _play_clip("Takeoff",_player.get_animation(&"Takeoff").length/edge)
			if span-elapsed<edge and _player.has_animation(&"Landing"):
				return not _play_clip("Landing",_player.get_animation(&"Landing").length/edge)
			# Sparrow has two beats in one loop, gull has a built-in glide.
			var beats := 2. if id=="sparrow" else 1.
			return not _play("fly",_bird_flight.rate*_player.get_animation(_roles.fly).length/beats)
		return not _play("fly",1.25)
	if speed>.15:
		var role := "run" if _roles.has("run") and (speed>tall*3.4 or not _roles.has("walk")) else "walk"
		if not _roles.has(role):
			_play("idle")
			return true
		var length := _player.get_animation(_roles[role]).length
		var stride := _cycle if _cycle>0. and role=="walk" else tall*(1.1 if role=="walk" else 2.2)
		_play(role,clampf(speed*length/stride,.6,3.2))
		return false
	if _munch_t>=0. and _roles.has("eat"):
		_play("eat")
		return false
	if _standing and _roles.has("stand"):
		_play("stand")
		return false
	# 재롱은 끝까지 하고 나서 쉰다
	if _now in ["","Takeoff","Landing"] or _now in [_roles.get("walk"),_roles.get("run"),_roles.get("fly"),_roles.get("stand")] or not _player.is_playing():
		_play("idle")
	return true

## ---------------------------------------------------------------------------
## 공통 행동
## ---------------------------------------------------------------------------
func rest(delta: float) -> void:
	if _look_layer and not _standing and _munch_t<0. and _now==_roles.get("idle"):
		super(delta)
	_wait -= delta
	if _wait>0. or act_t>=0.:
		return
	_wait = randf_range(3.5,8.)
	if _pose_rig:
		if not moving() and not _standing and _munch_t<0.:
			_pose_rig.action.idle(who)
	elif not _tricks.is_empty() and randf()<.75:
		_play_clip(_tricks.pick_random())
	elif randf()<.45:
		munch()
	elif randf()<.4:
		hop(.16)

func perform() -> void:
	super()
	if _pose_rig and not moving() and not _standing:
		_pose_rig.action.start(who)
	elif not moving() and not _tricks.is_empty():
		_play_clip(_tricks.pick_random())

func greet_player() -> void:
	if not _pose_rig or _standing:
		super()
		return
	var clip := "greet_wings" if _pose_rig.bird else "greet_paws" if _pose_rig.upright else "greet_bow"
	gesture(clip)

func gesture(clip: String) -> void:
	if _pose_rig and clip!="":
		_pose_rig.action._begin(clip)
	else:
		munch()

func munch() -> void:
	if _munch_t<0.:
		_munch_t = 0.

func stand(on: bool) -> void:
	_standing = on

func hand() -> Vector3:
	if _pose_rig and not _pose_rig.bird:
		var rig := _pose_rig.skeleton
		var left := rig.get_bone_global_pose(_pose_rig.bones.FrontLPaw).origin
		var right := rig.get_bone_global_pose(_pose_rig.bones.FrontRPaw).origin
		return body.transform * (_rig_fit * left.lerp(right,.5) + Vector3(0,.045,-.13)*tall)
	return Vector3(0,tall*.58,-_front-.03)

func advance(delta: float) -> void:
	_clock += delta
	act_long = 1.1
	super(delta)
	var moved := position-_last_at
	var speed := Vector2(moved.x,moved.z).length()/maxf(delta,.001)
	_last_at = position
	_walk = move_toward(_walk,0. if flying() else clampf(speed/.5,0.,1.),delta*7.)
	_phase += speed*delta/maxf(.55*tall,speed/4.6)*PI
	if _munch_t>=0.:
		_munch_t += delta/.55
		if _munch_t>=1.:
			_munch_t = -1.
	_lean = move_toward(_lean,1. if _standing else 0.,delta*6.)
	_glance(delta)
	if _pose_rig:
		_pose_rig.advance(self,delta,speed)
		return
	var toy := true
	if _player:
		toy = _act_out(speed)
	_toy(toy)

func _glance(delta: float) -> void:
	if gaze_at.y>-90.:
		var d := gaze_at-(position+Vector3.UP*tall*.8)
		_turn_to = Vector2(clampf(wrapf(atan2(-d.x,-d.z)-yaw,-PI,PI),-.9,.9),clampf(atan2(d.y,Vector2(d.x,d.z).length()),-.3,.45))
	elif fmod(_clock,2.3)<delta:
		_turn_to = Vector2(randf_range(-.7,.7),randf_range(-.12,.18)) if randf()<.6 else Vector2.ZERO
	_turn = _turn.lerp(_turn_to,1.-exp(-delta*9.))

## 몸 전체로 하는 연기. 동작이 없는 모델은 이것만으로 걷고, 쪼고, 난다.
func _toy(whole: bool) -> void:
	var w := _walk if whole else 0.
	var s := sin(_phase)
	var turn := Vector3(-.07*w,0,s*.10*w)
	var lift := absf(s)*tall*.13*w
	var squash := .09*w*(absf(s)-.5)
	if _player==null or whole and not _roles.has("idle"):
		squash += .012*sin(_clock*2.2)*(1.-w)
	if flying() and whole:
		turn = Vector3(.16,0,.10*sin(_clock*9.))
		lift = .05*tall*sin(_clock*13.)
		squash = .05*sin(_clock*26.)
	var nod := 0.
	if _munch_t>=0. and not _roles.has("eat"):
		nod = smoothstep(0.,.28,_munch_t)*(1.-smoothstep(.55,1.,_munch_t))
		turn.x -= .34*nod
	if act_t>=0. and _tricks.is_empty():
		var on := sin(PI*act_t)
		match hash(who)%3:
			0:                    # 폴짝 한 바퀴
				turn.y += TAU*smoothstep(0.,1.,act_t)
				lift += tall*.34*on
			1:                    # 갸우뚱갸우뚱
				turn.z += .26*sin(act_t*TAU*2.)*on
				squash += .06*sin(act_t*TAU*4.)*on
			2:                    # 통통
				lift += tall*.24*absf(sin(act_t*TAU))
				squash += .12*sin(act_t*TAU*2.)*on
	squash += .07*perk*(1.-w)             # 귀를 쫑긋하면 몸도 쭉 편다
	if not _standing or not _roles.has("stand"):
		turn.x += .13*_lean
	body.rotation = Vector3(turn.x+_swing,turn.y,turn.z)
	if _hop<=0.:
		body.position.y = lift
	else:
		body.position.y += lift
	body.scale = Vector3(1.-squash*.6,1.+squash,1.-squash*.6)
	if _model:
		var look := Vector4(_turn.x*(1.-.5*w),_turn.y*.7-.75*nod,-s*.05*w,0)
		_model.set_instance_shader_parameter("look",look)
		if Santa.enabled:                 # 셰이더가 구부린 고개를 모자도 따라간다
			_cap.basis = Basis(Vector3.UP,look.x)*Basis(Vector3.RIGHT,look.y)
			_cap.position.x = look.z*_crown.y

func swing(angle: float) -> void:
	_swing = angle

## ---------------------------------------------------------------------------
## 넣은 파일 손질: 한 번만 하고 기억해 둔다
## ---------------------------------------------------------------------------
## 동작이 없으면 mesh: 키와 방향까지 맞춘 한 덩어리. 있으면 scene과 fit. 둘 다 box, 면 수, 정수리(crown)를 갖는다.
static func prepare(path: String, height: float, turn_deg: float, tilt_deg := 0.) -> Dictionary:
	var key := _key(path,height,turn_deg,tilt_deg)
	if not _kits.has(key):
		_kits[key] = _make_kit(path,height,Basis(Vector3.UP,deg_to_rad(turn_deg))*Basis(Vector3.RIGHT,deg_to_rad(tilt_deg)))
	return _kits[key]

static func prepared(path: String, height: float, turn_deg: float, tilt_deg := 0.) -> bool:
	return _kits.has(_key(path,height,turn_deg,tilt_deg))

static func _key(path: String, height: float, turn_deg: float, tilt_deg: float) -> String:
	return "%s:%.3f:%.1f:%.1f"%[path,height,turn_deg,tilt_deg]

static func _make_kit(path: String, height: float, turned: Basis) -> Dictionary:
	var packed: PackedScene = load(path)
	var scene: Node = packed.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var moves := false
	for rig: Skeleton3D in scene.find_children("*","Skeleton3D",true,false):
		if rig.find_bone("PlazaRoot")>=0:
			moves = true
			break
	for player: AnimationPlayer in scene.find_children("*","AnimationPlayer",true,false):
		var clips := player.get_animation_list()
		if clips.is_empty():
			continue
		moves = true
		for clip in clips:
			if String(clip).to_lower().contains("idle"):
				player.play(clip)
				break
		if not player.is_playing():
			player.play(clips[0])
		player.advance(0.)
		player.pause()
		break
	var pieces: Array[Dictionary] = []
	for node: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		pieces.append(_piece(node,scene))
	var points := PackedVector3Array()
	for piece in pieces:
		for part: Array in piece.posed:
			points.append_array(part[Mesh.ARRAY_VERTEX])
	var fit := _fit(points,height,Transform3D(turned,Vector3.ZERO))
	var kit := {"box":_box(fit*points),"triangles":0}
	for piece in pieces:
		for part: Array in piece.posed:
			kit.triangles += part[Mesh.ARRAY_INDEX].size()/3
	kit.crown = _find_crown(pieces,fit,kit.box)
	if moves:
		kit.head = _find_head(scene,fit,kit.crown)
		for piece in pieces:
			var node: MeshInstance3D = piece.node
			node.mesh = _smooth_mesh(piece,Transform3D.IDENTITY,true,Vector2(LINE,height*BACK)/maxf(.0001,(fit.basis*(piece.at as Transform3D).basis).get_scale().y))
			node.material_override = null
			for s in node.get_surface_override_material_count():
				node.set_surface_override_material(s,null)
		# 손질한 메쉬가 든 장면으로 다시 묶는다. 원래 파일의 큰 그림들은 메모리에서 내려간다.
		kit.scene = PackedScene.new()
		kit.scene.pack(scene)
		kit.fit = fit
	else:
		var mesh := ArrayMesh.new()
		for piece in pieces:
			_smooth_mesh(piece,fit,false,Vector2(LINE,height*BACK),mesh)
		kit.pivot = _set_neck(mesh,kit.box,kit.crown)
		kit.mesh = mesh
	scene.free()
	return kit

## 메쉬 하나: 원래 배열과, 첫 자세로 세워 장면 기준으로 옮긴 배열
static func _piece(node: MeshInstance3D, scene: Node) -> Dictionary:
	var at := _spot(node,scene)
	var skinned := node.skin!=null and node.get_node_or_null(node.skeleton) is Skeleton3D
	var flat_run := skinned and DisplayServer.get_name()=="headless"     # 화면 없이 돌 때는 그래픽 카드 대신 직접 셈한다
	var posed: Mesh = node.bake_mesh_from_current_skeleton_pose() if skinned and not flat_run else node.mesh
	var out := {"node":node,"at":at,"posed":[],"mesh":node.mesh,"mats":[]}
	for s in node.mesh.get_surface_count():
		var arrays := posed.surface_get_arrays(s)
		if arrays[Mesh.ARRAY_INDEX]==null:
			arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(arrays[Mesh.ARRAY_VERTEX].size()))
		if flat_run:
			arrays[Mesh.ARRAY_VERTEX] = _bend_to_pose(node,arrays)
		arrays[Mesh.ARRAY_VERTEX] = at*(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var flat := at.basis.inverse().transposed()
		if arrays[Mesh.ARRAY_NORMAL]!=null:
			arrays[Mesh.ARRAY_NORMAL] = Transform3D(flat,Vector3.ZERO)*(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		out.posed.append(arrays)
		out.mats.append(node.get_active_material(s))
	return out

static func _bend_to_pose(node: MeshInstance3D, arrays: Array) -> PackedVector3Array:
	var skeleton: Skeleton3D = node.get_node(node.skeleton)
	var poses: Array[Transform3D] = []
	for i in node.skin.get_bind_count():
		var bone := node.skin.get_bind_bone(i)
		poses.append(skeleton.get_bone_global_pose(bone if bone>=0 else skeleton.find_bone(node.skin.get_bind_name(i)))*node.skin.get_bind_pose(i))
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var many := weights.size()/maxi(1,points.size())
	for i in points.size():
		var p := Vector3.ZERO
		for k in range(i*many,(i+1)*many):
			if weights[k]>0.:
				p += (poses[bones[k]]*points[i])*weights[k]
		points[i] = p
	return points

static func _box(points: PackedVector3Array) -> AABB:
	if points.is_empty():
		return AABB(Vector3(-.3,0,-.3),Vector3(.6,.6,.6))
	var out := AABB(points[0],Vector3.ZERO)
	for p in points:
		out = out.expand(p)
	return out

## 키를 맞추고, 발바닥 가운데를 바닥에 놓는다. 앞은 -Z (pigeon.glb, cat.glb와 같은 규칙). 아니면 turn_deg로 돌린다.
static func _fit(points: PackedVector3Array, height: float, spin: Transform3D) -> Transform3D:
	var turned := spin*points
	var box := _box(turned)
	var low := Vector2(INF,INF)
	var high := -low
	for p in turned:
		if p.y<box.position.y+box.size.y*.10:
			low = low.min(Vector2(p.x,p.z))
			high = high.max(Vector2(p.x,p.z))
	var feet := (low+high)*.5
	var scale_by := height/maxf(.0001,box.size.y)
	return Transform3D(Basis.from_scale(Vector3.ONE*scale_by),-Vector3(feet.x,box.position.y,feet.y)*scale_by)*spin

## 면이 각진 모델은 모서리마다 법선이 갈라져 외곽선이 끊긴다. 같은 자리의 법선을 평균 내 접선 칸에 적어 두고 외곽선만 그것을 쓴다.
static func _smooth(arrays: Array) -> PackedFloat32Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tool := SurfaceTool.new()
	tool.create_from_arrays(arrays)
	tool.deindex()
	tool.generate_normals()
	var corners: PackedVector3Array = tool.commit_to_arrays()[Mesh.ARRAY_NORMAL]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var out := PackedFloat32Array()
	out.resize(points.size()*4)
	for k in index.size():
		var i := index[k]*4
		var n := corners[k]
		out[i] = n.x
		out[i+1] = n.y
		out[i+2] = n.z
		out[i+3] = 1.
	return out

static func _smooth_mesh(piece: Dictionary, fit: Transform3D, skinned: bool, line: Vector2, into: ArrayMesh = null) -> ArrayMesh:
	var mesh := into if into else ArrayMesh.new()
	var source: Mesh = piece.mesh
	for s in source.get_surface_count():
		if source is ArrayMesh and (source as ArrayMesh).surface_get_primitive_type(s)!=Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays: Array = source.surface_get_arrays(s) if skinned else piece.posed[s]
		if arrays[Mesh.ARRAY_INDEX]==null:
			arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(arrays[Mesh.ARRAY_VERTEX].size()))
		if not skinned:
			arrays[Mesh.ARRAY_VERTEX] = fit*(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			if arrays[Mesh.ARRAY_NORMAL]!=null:
				arrays[Mesh.ARRAY_NORMAL] = Transform3D(fit.basis.orthonormalized(),Vector3.ZERO)*(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			arrays[Mesh.ARRAY_BONES] = null
			arrays[Mesh.ARRAY_WEIGHTS] = null
		if arrays[Mesh.ARRAY_NORMAL]==null:
			var tool := SurfaceTool.new()
			tool.create_from_arrays(arrays)
			tool.generate_normals()
			arrays = tool.commit_to_arrays()
		arrays[Mesh.ARRAY_TANGENT] = _smooth(arrays)
		for extra in [Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_CUSTOM2,Mesh.ARRAY_CUSTOM3]:
			arrays[extra] = null
		var grown := 1.
		if not skinned:
			grown = (fit.basis*(piece.at as Transform3D).basis).get_scale().y
		var flags := 0
		if skinned and source.surface_get_format(s)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS:
			flags = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],_levels(source,s,grown),flags)
		mesh.surface_set_material(mesh.get_surface_count()-1,_material(piece.mats[s],line,arrays[Mesh.ARRAY_COLOR]!=null))
	return mesh

## 불러올 때 만들어진, 멀리서 쓰는 간단한 모델도 그대로 가져온다.
static func _levels(source: Mesh, s: int, grown: float) -> Dictionary:
	var out := {}
	var surface := RenderingServer.mesh_get_surface(source.get_rid(),s)
	for level: Dictionary in surface.get("lods",[]):
		var raw: PackedByteArray = level.index_data
		var index := PackedInt32Array()
		if int(surface.vertex_count)<=65535:
			index.resize(raw.size()/2)
			for k in index.size():
				index[k] = raw.decode_u16(k*2)
		else:
			index = raw.to_int32_array()
		out[float(level.edge_length)*grown] = index
	return out

## 고개를 돌릴 자리. 얼굴이 찌그러지지 않게 머리는 통째로 돌고, 휘는 곳은 턱 아래와 머리 뒤다.
static func _set_neck(mesh: ArrayMesh, box: AABB, crown: Vector4) -> Vector3:
	var tall_box := box.size.y
	var long_box := box.size.z
	var pivot: Vector3
	var band: Vector4                 # 높이 두 곳, 앞쪽 거리 두 곳 사이에서 휜다
	if long_box>=tall_box*1.25:       # 네 발로 선 긴 동물
		pivot = Vector3(0,tall_box*.5,box.position.z+long_box*.36)
		band = Vector4(.22*tall_box,.52*tall_box,-pivot.z-.06*long_box,-pivot.z+.16*long_box)
	else:                             # 앉거나 선 동물, 꼬리를 세워 키가 커진 동물
		var chin := crown.y-clampf(crown.w*1.05,tall_box*.40,tall_box*.52)
		var low_head := crown.y<tall_box*.85          # 꼬리나 귀가 머리보다 높다. 몸은 머리 뒤에 있다
		pivot = Vector3(0,chin,crown.z+crown.w*.15)
		band = Vector4(chin-.10*tall_box,chin+.06*tall_box,-crown.z-crown.w*(.75 if low_head else 1.2),-crown.z-crown.w*(.2 if low_head else .55))
	for s in mesh.get_surface_count():
		var mat: ShaderMaterial = mesh.surface_get_material(s)
		for pass_now: ShaderMaterial in [mat,mat.next_pass]:
			pass_now.set_shader_parameter("pivot",pivot)
			pass_now.set_shader_parameter("band",band)
	return pivot

## 정수리(xyz)와 모자 너비(w). 몸을 가운데에서 세로로 자른 옆선을 앞에서 뒤로 훑어 처음 만나는 봉우리다.
## 귀는 가운데에 없고, 꼬리와 등은 뒤에 있으니 걸리지 않는다.
static func _find_crown(pieces: Array[Dictionary], fit: Transform3D, box: AABB) -> Vector4:
	const BINS := 48
	var tall_box := box.size.y
	var part_long := minf(box.size.z,maxf(tall_box*.52,box.size.z*.36))     # 머리가 있는 앞쪽만 본다
	var ridge := PackedFloat32Array()
	ridge.resize(BINS)
	ridge.fill(-1.)
	var clouds: Array[PackedVector3Array] = []
	var middle := 0.
	var seen := 0
	for piece in pieces:
		for part: Array in piece.posed:
			var points: PackedVector3Array = fit*(part[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			clouds.append(points)
			for p in points:
				if p.z<box.position.z+part_long and p.y>tall_box*.55:
					middle += p.x
					seen += 1
	middle /= maxi(1,seen)
	var k := 0
	for piece in pieces:
		for part: Array in piece.posed:
			var points := clouds[k]
			k += 1
			var index: PackedInt32Array = part[Mesh.ARRAY_INDEX]
			var few := index.size()<30000
			for i in range(0,index.size(),3 if few else 1):
				if not few:                     # 촘촘한 모델은 가운데 줄의 꼭짓점만으로 충분하다
					var p := points[index[i]]
					if absf(p.x-middle)<tall_box*.02:
						_raise(ridge,p,p,box.position.z,part_long)
					continue
				var cut: Array[Vector3] = []
				for e in 3:
					var a := points[index[i+e]]
					var b := points[index[i+(e+1)%3]]
					if (a.x<middle)!=(b.x<middle):
						cut.append(a.lerp(b,(middle-a.x)/(b.x-a.x)))
				if cut.size()==2:
					_raise(ridge,cut[0],cut[1],box.position.z,part_long)
	var best := -1
	for bin in BINS:
		if best>=0 and ridge[bin]>=0. and ridge[bin]<ridge[best]-tall_box*.08 and ridge[best]>tall_box*.5:
			break
		if ridge[bin]>0. and (best<0 or ridge[bin]>ridge[best]):
			best = bin
	if best<0:
		return Vector4(0,tall_box,0,tall_box*.36)
	var top := Vector3(middle,ridge[best],box.position.z+(best+.5)*part_long/BINS)
	var left := INF
	var right := -INF
	for points in clouds:
		for p in points:
			if absf(p.z-top.z)<tall_box*.16 and p.y<top.y-tall_box*.05 and p.y>top.y-tall_box*.17:
				left = minf(left,p.x)
				right = maxf(right,p.x)
	return Vector4(top.x,top.y-tall_box*.045,top.z,clampf((right-left)*.95,tall_box*.24,tall_box*.48))

static func _raise(ridge: PackedFloat32Array, a: Vector3, b: Vector3, front: float, long: float) -> void:
	var n := ridge.size()
	var from := int(floorf((minf(a.z,b.z)-front)/long*n))
	var to := int(floorf((maxf(a.z,b.z)-front)/long*n))
	for bin in range(maxi(0,from),mini(n-1,to)+1):
		var z := front+(bin+.5)*long/n
		var y := a.y if absf(b.z-a.z)<.0001 else lerpf(a.y,b.y,clampf((z-a.z)/(b.z-a.z),0.,1.))
		ridge[bin] = maxf(ridge[bin],y)

## 머리를 움직이는 뼈나 조각. 이름에 head가 없으면 정수리에 가장 가까운 뼈.
static func _find_head(scene: Node, fit: Transform3D, crown: Vector4) -> Dictionary:
	var top := Vector3(crown.x,crown.y,crown.z)
	var best := {"node":NodePath("."),"bone":"","at":fit.affine_inverse()*Transform3D(Basis.IDENTITY,top)}
	var near := INF
	for skeleton: Skeleton3D in scene.find_children("*","Skeleton3D",true,false):
		for b in skeleton.get_bone_count():
			var at: Transform3D = fit*_spot(skeleton,scene)*skeleton.get_bone_global_pose(b)
			var low := skeleton.get_bone_name(b).to_lower()
			var score := at.origin.distance_to(top)+(0. if low.contains("head") else 100.)
			if score<near and absf(at.basis.determinant())>1e-12:
				near = score
				best = {"node":scene.get_path_to(skeleton),"bone":skeleton.get_bone_name(b),"at":at.affine_inverse()*Transform3D(Basis.IDENTITY,top)}
	if near<INF:
		return best
	for part: Node3D in scene.find_children("*head*","Node3D",true,false)+scene.find_children("*Head*","Node3D",true,false):
		return {"node":scene.get_path_to(part),"bone":"","at":(fit*_spot(part,scene)).affine_inverse()*Transform3D(Basis.IDENTITY,top)}
	return best

## 장면 기준으로 본 자리
static func _spot(node: Node, scene: Node) -> Transform3D:
	var at := Transform3D.IDENTITY
	while node is Node3D:
		at = (node as Node3D).transform*at
		if node==scene:
			break
		node = node.get_parent()
	return at

const BEND := """
uniform vec3 pivot = vec3(0.);
uniform vec4 band = vec4(0., 1., -99., -98.);   // 고개로 볼 높이 두 곳, 앞쪽 거리 두 곳
instance uniform vec4 look = vec4(0.);          // 고개 좌우, 위아래, 몸이 옆으로 휘는 정도
vec3 swivel(vec3 v, float yaw, float pitch) {
	float s = sin(pitch), c = cos(pitch);
	v = vec3(v.x, c*v.y-s*v.z, s*v.y+c*v.z);
	s = sin(yaw); c = cos(yaw);
	return vec3(c*v.x+s*v.z, v.y, c*v.z-s*v.x);
}
void bend(inout vec3 at, inout vec3 normal, inout vec3 smooth_normal) {
	float w = smoothstep(band.x, band.y, at.y)*smoothstep(band.z, band.w, -at.z);
	at = pivot+swivel(at-pivot, look.x*w, look.y*w);
	normal = swivel(normal, look.x*w, look.y*w);
	smooth_normal = swivel(smooth_normal, look.x*w, look.y*w);
	at.x += look.z*at.y;
}
"""

## 파일의 그림과 색을 그대로 쓴다. 광장의 화면 보정을 거꾸로 셈해, 파일에서 보던 색이 게임에서도 그 색으로 보인다.
## (이 렌더러는 그림 색을 0~1 그대로 읽고 쓴다. 점에 칠한 색만 glTF 규격대로 선형이라 바꿔 준다)
static func _shader(both_sides: bool, cut: bool) -> Shader:
	var key := "%s%s"%[both_sides,cut]
	if not _shaders.has(key):
		var shader := Shader.new()
		shader.code = "shader_type spatial;\nrender_mode diffuse_lambert, specular_disabled%s;"%(", cull_disabled" if both_sides else "")+BEND+"""
uniform sampler2D art : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.);
uniform bool painted = false;
uniform vec3 uv_scale = vec3(1.);
uniform vec3 uv_offset = vec3(0.);
void vertex() {
	bend(VERTEX, NORMAL, TANGENT);
	UV = UV*uv_scale.xy+uv_offset.xy;
}
void fragment() {
	vec4 c = texture(art, UV)*tint;
	if (painted) {
		c *= vec4(pow(COLOR.rgb, vec3(1./2.2)), COLOR.a);
	}
	vec3 v = clamp(c.rgb, 0., 1.);
	ALBEDO = 1.08*(.56*v+.12*v*v*v*v);%s
}
"""%("\n	ALPHA = c.a;\n	ALPHA_SCISSOR_THRESHOLD = .5;" if cut else "")
		_shaders[key] = shader
	return _shaders[key]

static func _line_shader() -> Shader:
	if not _shaders.has("line"):
		var shader := Shader.new()
		shader.code = "shader_type spatial;\nrender_mode unshaded, cull_front, shadows_disabled;"+BEND+"""
uniform float width = .0075;
uniform float back = .02;
void vertex() {
	bend(VERTEX, NORMAL, TANGENT);
	VERTEX += normalize(TANGENT)*width;
	VERTEX += normalize(VERTEX-(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD, 1.)).xyz)*back;
}
void fragment() {
	ALBEDO = vec3(.013, .013, .018);
}
"""
		_shaders.line = shader
	return _shaders.line

## 넣어 준 동물 모델이 입는 셰이더. 시작 화면 뒤에서 미리 그려 둔다(first_draw.gd).
static func shaders() -> Array[Shader]:
	return [_shader(true,false),_line_shader()]

## 그림이 크면 작게 줄인 단계(밉맵)부터 쓴다. 광장의 작은 동물이라 차이는 보이지 않고 그래픽 메모리는 1/4만 쓴다.
## 줄인 단계가 없는 그림에는 만들어 준다. 없으면 멀리서 자글거린다.
static func _slim(art: Texture2D) -> Texture2D:
	if art==null:
		return art
	var image := art.get_image()
	if image==null or image.is_empty():
		return art
	if not image.has_mipmaps():
		# Keep GPU-compressed textures resident in their imported format.
		if image.is_compressed():
			return art
		image.generate_mipmaps()
		if maxi(art.get_width(),art.get_height())<=ART_MAX:
			return ImageTexture.create_from_image(image)
	var size := image.get_size()
	var level := 0
	while maxi(size.x,size.y)>ART_MAX and level<image.get_mipmap_count():
		size = (size/2).max(Vector2i.ONE)
		level += 1
	if level==0:
		return art
	var rest := image.get_data().slice(image.get_mipmap_offset(level))
	return ImageTexture.create_from_image(Image.create_from_data(size.x,size.y,true,image.get_format(),rest))

static func _material(from: Material, line: Vector2, colored: bool) -> ShaderMaterial:
	var base := from as BaseMaterial3D
	var mat := ShaderMaterial.new()
	mat.shader = _shader(base!=null and base.cull_mode==BaseMaterial3D.CULL_DISABLED,base!=null and base.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED)
	if base:
		mat.set_shader_parameter("art",_slim(base.albedo_texture))
		mat.set_shader_parameter("tint",base.albedo_color)
		mat.set_shader_parameter("painted",base.vertex_color_use_as_albedo or colored and base.albedo_texture==null)
		mat.set_shader_parameter("uv_scale",base.uv1_scale)
		mat.set_shader_parameter("uv_offset",base.uv1_offset)
	var edge := ShaderMaterial.new()
	edge.shader = _line_shader()
	edge.set_shader_parameter("width",line.x)
	edge.set_shader_parameter("back",line.y)
	mat.next_pass = edge
	return mat
