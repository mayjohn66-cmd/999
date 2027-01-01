extends Node3D
## 광장에 사는 동물 한 마리의 공통 몸놀림 (v5.6): 길 찾아 걷기, 날아와 앉기, 폴짝 뛰기, 사람 피하기.
## 몸은 셋 가운데 하나다: 파일로 넣은 모델과 새(model_actor) · 털(critter_actor) · 점토(clay_actor).
## 어떤 몸을 쓸지는 companion_cast.gd가, 무엇을 할지는 plaza_companions.gd와 plaza_strays.gd가 정한다.

const Ground = preload("res://scripts/plaza_ground.gd")
const Shadow = preload("res://scripts/soft_shadow.gd")

var id := ""                      # 몸의 이름
var who := ""                     # 동물의 이름 (IncData.companions의 id나 이웃)
var body: Node3D
# 경로와 바닥 그림자는 그대로 두고, 동물과 손에 든 물건만 함께 들어 올린다.
var carrier := Node3D.new()
var launch_id := 0
var launch_phase := -1.
var launch_span := 0.
var _shadow: MeshInstance3D
var _shadow_at := Vector3.ZERO
var tall := 1.0                   # 광장에서의 키(m)
var girth := .3                   # 다른 동물과 겹치지 않을 반지름(m)
var yaw := 0.0
var perk := 0.0                   # 귀 쫑긋 0~1
var gaze_at := Vector3(0,-99,0)   # 이곳을 쳐다본다. y가 -90보다 낮으면 딴 데를 본다
var keep_off := Vector3(0,-99,0)  # 사람이 선 자리. 발밑으로 파고들지 않는다
var act_t := -1.0                 # 재롱 진행 0~1, 쉬는 중이면 -1
var act_long := 1.2
var _turning := 10.0              # 걸을 때 몸을 돌리는 빠르기
var _path := PackedVector3Array()
var _pace := 1.0
var _flight := {}
var _hop := 0.0
var _hop_t := 0.0

# Add a small head reaction over the older animation clips without
# writing over their tracks or accumulating rotations between frames.
class LookAround extends SkeletonModifier3D:
	var bone: int
	var turn := Vector3.ZERO

	func _process_modification() -> void:
		if turn.is_zero_approx():
			return
		var rig := get_skeleton()
		rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone)*Quaternion.from_euler(turn))

var _look_layer: LookAround
var _gesture := preload("res://scripts/companion_action.gd").new()
var _look_wait := randf_range(1.6,3.3)
var _resting := false

func _init() -> void:
	carrier.name = "Carrier"
	add_child(carrier)

func _add_look(rig: Skeleton3D) -> void:
	var skull := rig.find_bone("Head")
	if skull>=0:
		_look_layer = LookAround.new()
		_look_layer.bone = skull
		rig.add_child(_look_layer)

func _place(at: Vector3, facing: float) -> void:
	_shadow = get_node_or_null("SoftShadow")
	if _shadow:
		_shadow_at = _shadow.position
	position = at
	yaw = facing
	rotation.y = yaw

func moving() -> bool:
	return not _path.is_empty() or not _flight.is_empty()

func flying() -> bool:
	return not _flight.is_empty()

## 머리 위 한 뼘
func top() -> Vector3:
	return transform*(carrier.transform*(Vector3.UP*(tall+.12)))

## 바람을 맞으면 먼저 뒤로 기울고, 정점을 지나며 발을 앞으로 내밀어 착지한다.
func ride_wave(away: Vector3, elapsed: float, height: float, strength: float, glide := false) -> void:
	var u := clampf(elapsed/launch_span,0.,1.)
	launch_phase = u if u<1. else -1.
	var local := basis.inverse()*away
	var lift := 4.*u*(1.-u)
	var drift := local*((1.58 if glide else .74)*strength*lift*(1.32-.64*u))
	var tilt := strength*lift*(.78-1.21*u)
	var pivot := Vector3.UP*tall*.44
	var turn := Basis(Vector3.UP.cross(local).normalized(),tilt)
	carrier.transform = Transform3D(turn,drift+Vector3.UP*height+pivot-turn*pivot)
	if _shadow:
		_shadow.position = _shadow_at+drift
		_shadow.scale = Vector3.ONE*(1.-.35*smoothstep(0.,2.4,height))

func ground_wave(source: int) -> void:
	if launch_id!=source:
		return
	launch_id = 0
	launch_phase = -1.
	launch_span = 0.
	carrier.transform = Transform3D.IDENTITY
	if _shadow:
		_shadow.position = _shadow_at
		_shadow.scale = Vector3.ONE

## 길을 찾아 간다. 갈 수 없으면 false.
func go(to: Vector3, pace: float) -> bool:
	_pace = pace
	_path = Ground.path(position,to)
	return not _path.is_empty()

## 화단 턱처럼 길이 없는 곳도 곧장 간다.
func leap(to: Vector3, pace: float) -> void:
	_pace = pace
	_path = PackedVector3Array([to])

func halt() -> void:
	_path = PackedVector3Array()

## 날아서 내려앉는다.
func fly(to: Vector3, seconds: float, arc := 1.6) -> void:
	halt()
	_flight = {"from":position,"to":to,"t":0.,"long":seconds,"arc":arc}

## 폴짝. high는 제 키의 몇 배까지 뛰는지.
func hop(high := .26) -> void:
	_hop = maxf(_hop,high*tall)
	_hop_t = 0.

func face(p: Vector3, delta: float, speed := 7.) -> void:
	var d := p-position
	if Vector2(d.x,d.z).length()>.05:
		yaw = lerp_angle(yaw,atan2(-d.x,-d.z),1.-exp(-delta*speed))

## 저마다의 재롱
func greet_player() -> void:
	perform()

func perform() -> void:
	if act_t<0.:
		act_t = 0.

## 일할 때의 몸짓 하나 (companion_action.gd의 이름). 그런 몸짓이 없는 몸은 고개를 숙여 쫀다.
func gesture(_clip: String) -> void:
	munch()

## 할 일이 없을 때 한 프레임. 저마다 딴짓을 한다.
func rest(delta: float) -> void:
	if not _look_layer or moving() or act_t>=0.:
		return
	_resting = true
	_look_wait -= delta
	if _look_wait<=0.:
		_gesture.idle(who)
		_look_wait = randf_range(4.,7.)

## 바닥에 있는 것을 덥석 문다.
func munch() -> void:
	pass

## 먹이를 던지려고 두 발로 선다. 다시 앉을 때는 false.
func stand(_on: bool) -> void:
	pass

## 먹이를 던질 때 몸을 젖혔다 숙인다.
func swing(angle: float) -> void:
	body.rotation.x = angle

## 던질 먹이를 드는 자리 (몸 기준)
func hand() -> Vector3:
	return Vector3(0,tall*.62,-girth-.06)

func advance(delta: float) -> void:
	_travel(delta)
	rotation.y = yaw
	if _look_layer:
		_gesture.advance(delta,not _resting or moving() or act_t>=0. or _hop>0.,false)
		_look_layer.turn = _gesture.head*.72
		_resting = false

func _travel(delta: float) -> void:
	if act_t>=0.:
		act_t += delta/act_long
		if act_t>=1.:
			act_t = -1.
	if not _flight.is_empty():
		var f := _flight
		f.t += delta/f.long
		var u: float = minf(1.,f.t)
		var before := position
		position = f.from.lerp(f.to,u*u*(3.-2.*u))+Vector3.UP*float(f.arc)*4.*u*(1.-u)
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
			position.x = to.x
			position.z = to.z
			_path.remove_at(0)
		else:
			position += way.normalized()*step
			yaw = lerp_angle(yaw,atan2(-way.x,-way.z),1.-exp(-delta*_turning))
	var off := Vector3(position.x-keep_off.x,0,position.z-keep_off.z)
	var room := girth+.38
	if keep_off.y>-90. and off.length()<room and off.length()>.01:
		var pushed := position+off.normalized()*(room-off.length())*minf(1.,delta*9.)
		if Ground.open(pushed.x,pushed.z):
			position = pushed
	var floor_y := Ground.height(position.x,position.z)
	if absf(position.y-floor_y)<.8 and Ground.open(position.x,position.z):     # 가로등에 앉은 새는 그대로 둔다
		position.y = lerpf(position.y,floor_y,1.-exp(-delta*13.))
	if _hop>0.:
		_hop_t += delta/.35
		body.position.y = _hop*4.*_hop_t*(1.-_hop_t) if _hop_t<1. else 0.
		if _hop_t>=1.:
			_hop = 0.
