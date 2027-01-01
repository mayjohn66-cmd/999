extends "res://scripts/plaza_animal.gd"
## 털을 입힌 쥐와 고양이 (critter.gd). 이웃 셋의 몸이고, 아직 모델이 없는 포유류의 임시 몸이다.

## 크기 1인 모델의 키, 달리기 한 바퀴에 나아가는 거리, 몸 반지름 (m)
const MODEL := {"rat": {"high":.625,"stride":1.01,"girth":.59}, "cat": {"high":2.0,"stride":2.04,"girth":.84}}

var kind := "rat"
var size := 1.0
var _perk_now := 0.0
var _ears := {}
var _skeleton: Skeleton3D
var _player: AnimationPlayer
var _nap := 0.0
var _nap_at := 0
var _standing := false
var _dance: Node3D
var _tail: TailFollow
var _last_yaw: float

# Apply inertia after the authored tracks. SkeletonModifier3D restores the
# sampled pose after skinning, so no extra bend builds up during a pause.
class TailFollow extends SkeletonModifier3D:
	var axis := Vector3.UP
	var joints := PackedInt32Array()
	var lag := PackedFloat32Array()

	func track(rig: Skeleton3D, cat: bool) -> void:
		axis = Vector3.BACK if cat else Vector3.UP
		for i in 4:
			var bone := rig.find_bone("Tail%d" % i)
			if bone>=0:
				joints.append(bone)
				lag.append(0.)
		rig.add_child(self)

	func turn(speed: float, delta: float) -> void:
		var k := 1.-exp(-delta*12.)
		for i in joints.size():
			lag[i] = lerpf(lag[i],speed,k)
			speed = lag[i]

	func _process_modification() -> void:
		var rig := get_skeleton()
		for i in joints.size():
			var bone := joints[i]
			var bend := Quaternion(axis,-lag[i]*.018)
			rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone)*bend)


func setup(creature: String, at := Vector3.ZERO, facing := 0.0, height := .42) -> void:
	id = creature
	name = creature
	kind = creature.get_slice("_",0)
	tall = height
	size = height/float(MODEL[kind].high)
	girth = size*float(MODEL[kind].girth)
	_turning = 13.
	body = ToonFactory.build_variant_creature_visual(creature)
	body.scale = Vector3.ONE*size
	if who in ["cat_base","cat_calico"]:
		_dance = Node3D.new()
		carrier.add_child(_dance)
		_dance.add_child(body)
		_gesture.idle_left = 0
	else:
		carrier.add_child(body)
	_player = body.get_meta("mammal")
	_skeleton = body.find_children("*","Skeleton3D",true,false)[0]
	for bone in ["EarL","EarR"]:
		var i := _skeleton.find_bone(bone)
		_ears[i] = _skeleton.get_bone_pose_scale(i)
	var length: float = ToonFactory.MODEL_LENGTH[kind]*size
	Shadow.add(self,Vector2(length*.72,length*1.02),Vector3(0,.012,0),.42)
	_place(at,facing)
	_last_yaw = facing
	_tail = TailFollow.new()
	_tail.track(_skeleton,kind=="cat")
	_add_look(_skeleton)
	_nap = randf_range(1.,4.)
	_nap_at = randi()%4

func play(clip: StringName, speed := 1.) -> void:
	ToonFactory.mammal_motion(body,clip)
	_player.speed_scale = speed

## 가만히 있다가 가끔 기지개를 켜고 털을 고른다.
func rest(delta: float) -> void:
	if not _player.is_playing():
		play(&"Idle")
	if _player.current_animation!=&"Idle":
		return
	if _dance or _nap>1.95 or _gesture.name!="":
		super(delta)
	if _dance and _gesture.name!="":
		return
	_nap -= delta
	if _nap<=0.:
		_fidget()

func _fidget() -> void:
	var clips: Array = [&"Loaf",&"Groom",&"Stretch",&"Shake"] if kind=="cat" else [&"Groom",&"Stand",&"Shake",&"Stretch"]
	play(clips[_nap_at%clips.size()])
	_nap_at += 1
	_nap = randf_range(2.6,5.5)

func perform() -> void:
	super()
	if not moving() and not _standing:
		_fidget()

func munch() -> void:
	play(&"Eat",1.7)

func stand(on: bool) -> void:
	_standing = on
	play(&"Stand",1.65) if on else play(&"Idle")

func hand() -> Vector3:
	return Vector3(0,tall*1.28,-tall*.74)

func advance(delta: float) -> void:
	_perk_now = move_toward(_perk_now,perk,delta*7.)
	for i: int in _ears:
		var k := _perk_now*(1.+.05*sin(Time.get_ticks_msec()*.02))
		_skeleton.set_bone_pose_scale(i,_ears[i]*Vector3(1.+.10*k,1.+.62*k,1.))
	var walked := not _path.is_empty()
	super(delta)
	if _dance:
		_dance.rotation = _gesture.root_turn
		_dance.position = _gesture.root_lift*tall
	_tail.turn(clampf(angle_difference(_last_yaw,yaw)/maxf(delta,.001),-6.,6.),delta)
	_last_yaw = yaw
	if not _path.is_empty():
		play(&"Run",clampf(_pace/(float(MODEL[kind].stride)*size/_player.get_animation(&"Run").length)*.8,.8,1.9))
	elif walked:
		play(&"Idle")
	elif _standing and _player.current_animation==&"Stand" and _player.current_animation_position>2.9:
		_player.seek(1.05,true)          # 먹이를 든 채로 계속 서 있는다
