extends Node3D
## 광장을 돌아다니는 쥐나 고양이 한 마리 (v5.5). 길을 찾아 걷고, 쉬고, 귀를 쫑긋 세운다.
## 무엇을 할지는 부르는 쪽(plaza_helpers, plaza_strays)이 정한다.

const Ground = preload("res://scripts/plaza_ground.gd")
const Shadow = preload("res://scripts/soft_shadow.gd")
const PIGEON_SCALE := preload("res://scripts/plaza_layout.gd").PIGEON_SCALE
## 달리기 동작 한 바퀴에 나아가는 거리(m)
const STRIDE := {"rat": .46, "cat": .92}

var id := ""
var kind := "rat"
var body: Node3D
var size := 1.0
var yaw := 0.0
var perk := 0.0                   # 귀 쫑긋 0~1
var keep_off := Vector3(0,-99,0)  # 사람이 선 자리. 발밑으로 파고들지 않는다
var _path := PackedVector3Array()
var _pace := 3.0
var _perk_now := 0.0
var _ears := {}
var _skeleton: Skeleton3D
var _player: AnimationPlayer
var _nap := 0.0
var _nap_at := 0
var _hop := 0.0

func setup(creature: String, at: Vector3, facing := 0.0) -> void:
	id = creature
	name = creature
	kind = creature.get_slice("_",0)
	size = ToonFactory.world_scale(creature,PIGEON_SCALE)
	body = ToonFactory.build_variant_creature_visual(creature)
	body.scale = Vector3.ONE*size
	add_child(body)
	_player = body.get_meta("mammal")
	_skeleton = body.find_children("*","Skeleton3D",true,false)[0]
	for bone in ["EarL","EarR"]:
		var i := _skeleton.find_bone(bone)
		_ears[i] = _skeleton.get_bone_pose_scale(i)
	var length: float = ToonFactory.MODEL_LENGTH[kind]*size
	Shadow.add(self,Vector2(length*.72,length*1.02),Vector3(0,.012,0),.42)
	position = at
	yaw = facing
	rotation.y = yaw
	_nap = randf_range(1.,4.)
	_nap_at = randi()%4

func moving() -> bool:
	return not _path.is_empty()

func head_top() -> Vector3:
	return position+Vector3.UP*(size*(1.95 if kind=="cat" else 1.0)+.10)

## 길을 찾아 간다. 갈 수 없으면 false.
func go(to: Vector3, pace: float) -> bool:
	_pace = pace
	_path = Ground.path(position,to)
	return moving()

## 화단 턱처럼 길이 없는 곳도 곧장 간다.
func leap(to: Vector3, pace: float) -> void:
	_pace = pace
	_path = PackedVector3Array([to])

func halt() -> void:
	_path = PackedVector3Array()

func look_at_point(p: Vector3, delta: float, quick := 7.) -> void:
	var d := p-position
	if Vector2(d.x,d.z).length()>.05:
		yaw = lerp_angle(yaw,atan2(-d.x,-d.z),1.-exp(-delta*quick))

func play(clip: StringName, speed := 1.) -> void:
	ToonFactory.mammal_motion(body,clip)
	_player.speed_scale = speed

func clip() -> StringName:
	return _player.current_animation

func clip_time() -> float:
	return _player.current_animation_position if _player.is_playing() else 0.

func hop(height := .16) -> void:
	_hop = maxf(_hop,height)
	set_meta("hop_t",0.)

## 할 일이 없을 때: 가만히 있다가 가끔 기지개를 켜고 털을 고른다.
func rest(delta: float) -> void:
	if not _player.is_playing():
		play(&"Idle")
	if _player.current_animation!=&"Idle":
		return
	_nap -= delta
	if _nap<=0.:
		var clips: Array = [&"Loaf",&"Groom",&"Stretch",&"Shake"] if kind=="cat" else [&"Groom",&"Stand",&"Shake",&"Stretch"]
		play(clips[_nap_at%clips.size()])
		_nap_at += 1
		_nap = randf_range(2.6,5.5)

func advance(delta: float) -> void:
	_perk_now = move_toward(_perk_now,perk,delta*7.)
	for i: int in _ears:
		var k := _perk_now*(1.+.05*sin(Time.get_ticks_msec()*.02))
		_skeleton.set_bone_pose_scale(i,_ears[i]*Vector3(1.+.10*k,1.+.62*k,1.))
	if moving():
		var to := _path[0]
		var way := Vector3(to.x-position.x,0,to.z-position.z)
		var step := _pace*delta
		if way.length()<=maxf(step,.06):
			position.x = to.x
			position.z = to.z
			_path.remove_at(0)
			if _path.is_empty():
				play(&"Idle")
		else:
			position += way.normalized()*step
			yaw = lerp_angle(yaw,atan2(-way.x,-way.z),1.-exp(-delta*13.))
			play(&"Run",clampf(_pace/(STRIDE[kind]/_player.get_animation(&"Run").length)*.8,.8,1.9))
	var off := Vector3(position.x-keep_off.x,0,position.z-keep_off.z)
	var room := .62 if kind=="rat" else .85
	if off.length()<room and off.length()>.01:
		var pushed := position+off.normalized()*(room-off.length())*minf(1.,delta*9.)
		if Ground.open(pushed.x,pushed.z):
			position = pushed
	var floor_y := Ground.height(position.x,position.z)
	if Ground.open(position.x,position.z):
		position.y = lerpf(position.y,floor_y,1.-exp(-delta*14.))
	if _hop>0.:
		var t: float = get_meta("hop_t")+delta/.34
		set_meta("hop_t",t)
		body.position.y = _hop*4.*t*(1.-t) if t<1. else 0.
		if t>=1.:
			_hop = 0.
	rotation.y = yaw
