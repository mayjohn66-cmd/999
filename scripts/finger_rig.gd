extends RefCounted

# One controller per arm. Flexion is about the local X axis of each phalanx.
enum Finger { THUMB, INDEX, MIDDLE, RING, LITTLE }
const NAMES := ["Thumb", "Index", "Middle", "Ring", "Little"]
const RIGHT := preload("res://assets/models/first_person/right_clean.glb")
const LEFT := preload("res://assets/models/first_person/left_clean.glb")

var model: Node3D
var skeleton: Skeleton3D
var _bones: Array[int] = []
var _rest: Array[Quaternion] = []

func _init(side: int) -> void:
	model = (RIGHT if side == 1 else LEFT).instantiate()
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for digit in NAMES:
		for joint in range(1, 4):
			var index := skeleton.find_bone("%s_%d" % [digit, joint])
			assert(index >= 0)
			_bones.append(index)
			_rest.append(skeleton.get_bone_rest(index).basis.get_rotation_quaternion())

# Joint numbers run 1 (palm) to 3 (tip). Angles are relative to the imported grip.
func set_joint(finger: Finger, joint: int, flex_deg: float, spread_deg := 0.0) -> void:
	assert(joint >= 1 and joint <= 3)
	var k := int(finger)*3 + joint - 1
	var bend := Quaternion(Vector3.RIGHT, deg_to_rad(flex_deg))
	var spread := Quaternion(Vector3.BACK, deg_to_rad(spread_deg))
	skeleton.set_bone_pose_rotation(_bones[k], _rest[k] * spread * bend)

func pose(finger: Finger, angles: Vector3, spread := 0.0) -> void:
	set_joint(finger, 1, angles.x, spread)
	set_joint(finger, 2, angles.y)
	set_joint(finger, 3, angles.z)

func reset() -> void:
	for k in _bones.size():
		skeleton.set_bone_pose_rotation(_bones[k], _rest[k])

func hold_phone(release: float, press: float, sway: float) -> void:
	pose(Finger.THUMB, Vector3(-2, 2, 2) + Vector3(6, 9, 7)*press - Vector3(10, 10, 7)*release, press*4)
	pose(Finger.INDEX, Vector3(2, 4, 3)*(1.0+sway) - Vector3(10, 16, 13)*release)
	pose(Finger.MIDDLE, Vector3(3, 5, 4) - Vector3(11, 17, 11)*release)
	pose(Finger.RING, Vector3(4, 6, 4) - Vector3(12, 16, 10)*release)
	pose(Finger.LITTLE, Vector3(5, 7, 5) - Vector3(12, 15, 9)*release)

func hold_food(open: float) -> void:
	pose(Finger.THUMB, Vector3(2, 5, 3) - Vector3(12, 14, 12)*open)
	for i in range(1, 5):
		var amount := smoothstep(0.04*(i-1), 0.84+0.04*(i-1), open)
		pose(i as Finger, Vector3(3, 5, 3) - Vector3(15, 22, 15)*amount, (i-2.5)*3*amount)

func hold_box() -> void:
	pose(Finger.THUMB, Vector3(-6, 4, 4))
	pose(Finger.INDEX, Vector3(-5, -8, 2))
	pose(Finger.MIDDLE, Vector3(-4, -7, 3))
	pose(Finger.RING, Vector3(-3, -4, 4))
	pose(Finger.LITTLE, Vector3(-1, -2, 5))
