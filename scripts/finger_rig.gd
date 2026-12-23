extends RefCounted

# One controller per arm. Flexion is about the local X axis of each phalanx.
enum Finger { THUMB, INDEX, MIDDLE, RING, LITTLE }
const NAMES := ["Thumb", "Index", "Middle", "Ring", "Little"]
const RIGHT := preload("res://assets/models/first_person/right_clean.glb")
const LEFT := preload("res://assets/models/first_person/left_clean.glb")

var _wrist: int
var _wrist_rest: Transform3D
var _right: bool
var model: Node3D
var skeleton: Skeleton3D
var _bones: Array[int] = []
var _rest: Array[Quaternion] = []

func _init(side: int) -> void:
	_right = side == 1
	model = (RIGHT if _right else LEFT).instantiate()
	# A consistent first-person palette for bread, the phone and parcels.
	for surface: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var palette: StandardMaterial3D = surface.get_active_material(0)
		var fabric := ShaderMaterial.new()
		fabric.shader = preload("res://scripts/first_person_sleeve.gdshader")
		fabric.set_shader_parameter("palette",palette.albedo_texture)
		surface.material_override = fabric
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Always in front of the lens. Never let the bounds of the skinned mesh cull a hand.
		surface.extra_cull_margin = 16384.0
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	_wrist = skeleton.find_bone("Wrist")
	_wrist_rest = skeleton.get_bone_global_rest(_wrist)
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

# Rotate about the skinned wrist, in hand-rig axes. Return the identical
# pivot transform for loose crumbs, which are outside the skeleton.
func flick_wrist(degrees: Vector3) -> Transform3D:
	var pivot := model.transform*_wrist_rest
	var rotation := Basis.from_euler(degrees*PI/180.0)
	var local := pivot.basis.inverse()*rotation*pivot.basis
	var rest := skeleton.get_bone_rest(_wrist).basis
	skeleton.set_bone_pose_rotation(_wrist,(rest*local).get_rotation_quaternion())
	return Transform3D(rotation,pivot.origin-rotation*pivot.origin)

func reset() -> void:
	for k in _bones.size():
		skeleton.set_bone_pose_rotation(_bones[k], _rest[k])

func hold_phone(release: float, press: float, sway: float) -> void:
	# Clamp the rear fingers independently of the tapping thumb.
	var index := Vector3(6, 6, 3) if _right else Vector3(7, 6, 3)
	var middle := Vector3(19, 13, 4) if _right else Vector3(9, 7, 4)
	var ring := Vector3(32, 21, 5) if _right else Vector3(10, 8, 4)
	var little := Vector3(42, 27, 6) if _right else Vector3(15, 10, 5)
	pose(Finger.THUMB, Vector3(-2, 2, 2) + Vector3(2, 3, 3)*press - Vector3(10, 10, 7)*release, press*4)
	pose(Finger.INDEX, index + Vector3.ONE*sway - Vector3(10, 16, 13)*release, (2.0 if _right else 6.0)*(1.0-release))
	pose(Finger.MIDDLE, middle - Vector3(11, 17, 11)*release, (-2.0 if _right else 2.0)*(1.0-release))
	pose(Finger.RING, ring - Vector3(12, 16, 10)*release)
	pose(Finger.LITTLE, little - Vector3(12, 15, 9)*release)

func thumb_pad() -> Vector3:
	var distal := skeleton.get_bone_global_pose(_bones[2]).origin
	var tip_pos := skeleton.get_bone_global_pose(skeleton.find_bone("Thumb_Tip")).origin
	return model.transform * distal.lerp(tip_pos,.6)

func hold_food(open: float, size_index := 0) -> void:
	pose(Finger.THUMB, Vector3(2, 5, 3) - Vector3(2, 3, 2)*size_index - Vector3(12, 14, 12)*open)
	for i in range(1, 5):
		var amount := smoothstep(0.04*(i-1), 0.84+0.04*(i-1), open)
		pose(i as Finger, Vector3(3, 5, 3) - Vector3(1, 2, 2)*size_index - Vector3(15, 22, 15)*amount, (i-2.5)*3*amount)

func hold_bread(amount: float, bread_id := "") -> void:
	pose(Finger.THUMB, Vector3(2,5,3)+Vector3(4,4,3)*amount)
	if _right and bread_id != "" and bread_id != "bread_white":
		# Support rounded crusts from behind. The curled horn needs extra clearance.
		var horn := bread_id == "bread_croissant"
		pose(Finger.INDEX, Vector3(-14,-19,-10) if horn else Vector3.ZERO,3*amount)
		pose(Finger.MIDDLE, Vector3(-11,-15,-8) if horn else Vector3(-2,-3,-1))
		pose(Finger.RING, Vector3(-4,-6,-3) if horn else Vector3(4,5,3))
	elif _right:
		pose(Finger.INDEX, Vector3(3,5,3)+Vector3(6,8,4)*amount,3*amount)
		pose(Finger.MIDDLE, Vector3(3,5,3)+Vector3(10,11,5)*amount)
		pose(Finger.RING, Vector3(3,5,3)+Vector3(14,14,7)*amount)
	else:
		# The left mesh starts with a tighter curl. Keep fingertips behind the crust.
		pose(Finger.INDEX,Vector3(-6,-9,-4)*amount)
		pose(Finger.MIDDLE,Vector3(-3,-6,-3)*amount)
		pose(Finger.RING, Vector3(3,5,3)+Vector3(14,14,7)*amount)
	pose(Finger.LITTLE, Vector3(3,5,3)+Vector3(18,16,9)*amount,-4*amount)

func gather_bread(pinch: float, amount: float, spread := 0.0, support := 0.0) -> void:
	pose(Finger.THUMB,(Vector3(-5,-7,-3)+Vector3(11,14,9)*pinch).lerp(Vector3(5,8,5),support),-3*support)
	pose(Finger.INDEX,(Vector3(-6,-9,-5)+Vector3(16,21,10)*pinch).lerp(Vector3(9,12,6),support).lerp(Vector3(-6,-9,-4),spread),3*support)
	pose(Finger.MIDDLE,(Vector3(3,5,3)+Vector3(11,14,8)*amount).lerp(Vector3(-5,-8,-3),spread))
	pose(Finger.RING,(Vector3(3,5,3)+Vector3(20,23,10)*amount).lerp(Vector3(-5,-8,-3),spread))
	pose(Finger.LITTLE,(Vector3(3,5,3)+Vector3(22,24,12)*amount).lerp(Vector3(-5,-8,-3),spread))

# Start in the same curl used to collect the last crumbs, then extend the
# index finger first and let the ring and little fingers trail the sweep.
func scatter_bread(open: float, relax: float) -> void:
	var rest := Vector3(3,5,3)
	pose(Finger.THUMB,Vector3(3,3,4).lerp(Vector3(-8,-8,-5),open).lerp(Vector3(2,5,3),relax))
	const CURL := [Vector3(6,7,2),Vector3(14,19,11),Vector3(23,28,13),Vector3(25,29,15)]
	for j in 4:
		var bend := smoothstep(j*.065,.68+j*.09,open)
		var pose_angles: Vector3 = CURL[j].lerp(Vector3(-15,-19,-13),bend)
		pose((j+1) as Finger,pose_angles.lerp(rest,relax),(j-1.5)*4*bend*(1-relax))

func hold_box() -> void:
	pose(Finger.THUMB, Vector3(-6, 4, 4))
	pose(Finger.INDEX, Vector3(-5, -8, 2))
	pose(Finger.MIDDLE, Vector3(-4, -7, 3))
	pose(Finger.RING, Vector3(-3, -4, 4))
	pose(Finger.LITTLE, Vector3(-1, -2, 5))

## Fingertip in world space: distal joint pushed past its knuckle by one phalanx.
func tip(finger: Finger) -> Vector3:
	var k := int(finger)*3
	var mid := skeleton.get_bone_global_pose(_bones[k + 1]).origin
	var end := skeleton.get_bone_global_pose(_bones[k + 2]).origin
	return skeleton.global_transform * (end + (end - mid)*0.9)

## Thumb/index meeting point (SB-01 v1.7 overgrip pinch).
func pinch_point() -> Vector3:
	return (tip(Finger.THUMB) + tip(Finger.INDEX))*0.5

## Overgrip pinch: thumb and index close from `open`=1 (spread) to 0 (pinched),
## the rear three fingers stay loosely curled out of the way.
func pinch(open: float, curl := 1.0) -> void:
	pose(Finger.THUMB, Vector3(-4, 8, 10) - Vector3(16, 14, 12)*open, -6*open)
	pose(Finger.INDEX, Vector3(22, 26, 14) - Vector3(26, 30, 16)*open, 4*open)
	for i in range(2, 5):
		pose(i as Finger, Vector3(30, 38, 22)*curl + Vector3(6, 6, 4)*(i - 2) - Vector3(10, 12, 8)*open, (i - 2.5)*2*open)
