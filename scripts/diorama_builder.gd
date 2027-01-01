extends RefCounted
class_name DioramaBuilder

## 구포구청 앞 광장과 1인칭 손·다리를 조립한다.
## 광장 GLB는 tools/build_plaza.py가 굽고, 되풀이되는 소품은 park_props.gd, 먼 도시는 plaza_skyline.gd가 놓는다.

const ParkProps = preload("res://scripts/park_props.gd")

static func build_plaza(parent: Node3D) -> Dictionary:
	## ADR-018 · ADR-022: 한울시 구포구청 신청사와 앞마당 석재 광장 (원화 gupo_office_plaza_fpv.jpg)
	## 반복 소품은 assets/models/park/park_*.glb가 있으면 그것을, 없으면 gupo_props.glb를 쓴다.
	var refs: Dictionary = {}
	var root := Node3D.new()
	root.name = "MapoVistaDiorama"
	parent.add_child(root)

	# Continuous title / park set. The baked colours include the plaza's
	# soft daylight; keep the actor and landmark nodes independent.
	var plaza := preload("res://assets/models/park/gupo_plaza.glb").instantiate()
	root.add_child(plaza)
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 tint : source_color = vec3(1.0);
void fragment() {
	ALBEDO = (OUTPUT_IS_SRGB ? pow(COLOR.rgb,vec3(1.0/2.2)) : COLOR.rgb) * tint;
}
"""
	var paint := ShaderMaterial.new()
	paint.shader = shader
	var props := ParkProps.new()
	# 포장석 아래 받침면도 함께 뚫되, 하늘과 별도 소품에는 구멍을 내지 않는다.
	for mesh: MeshInstance3D in plaza.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = props.paving
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plaza.set_meta("paint",paint)
	plaza.name = "Plaza"
	props.name = "ParkProps"
	plaza.add_child(props)
	props.build(paint)
	plaza.add_child(preload("res://scripts/plaza_skyline.gd").new().build(paint))
	var office := Node3D.new()
	office.name = "Landmark_mapo_office"
	office.position = Vector3(0.0, 0.0, -25.8)
	root.add_child(office)
	refs["mapo_office"] = office
	return refs

## 1인칭 오른쪽 손 & 빵 투척 리깅 (카메라 자식으로 부착!)
# First-person models share a fixed exposure so the plaza sun cannot bleach the sleeves.
const Fingers = preload("res://scripts/finger_rig.gd")

static func _player_arm(side: int) -> Fingers:
	return Fingers.new(side)

static func build_fp_hand_rig(side := 1, sleeve_length := 1.0) -> Dictionary:
	var rig := Node3D.new()
	rig.name = "FirstPersonHandRig"
	rig.position = Vector3(0.68, -0.52, -1.05)

	var fingers := _player_arm(side)
	var arm := fingers.model
	# Extend only the proximal sleeve in the throwing instance. The imported
	# hand, wrist weights, phone and parcel rigs stay untouched.
	for sleeve: MeshInstance3D in arm.find_children("*", "MeshInstance3D", true, false):
		var arrays := sleeve.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var v := vertices[i]
			var amount := smoothstep(.29,.54,side*v.x-v.z)
			vertices[i] += Vector3(side*.67,-.11,-.18)*amount*sleeve_length
		arrays[Mesh.ARRAY_VERTEX] = vertices
		var extended := ArrayMesh.new()
		extended.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		extended.surface_set_material(0,sleeve.mesh.surface_get_material(0))
		sleeve.mesh = extended
	arm.basis = Basis(Vector3.BACK, -0.46*side) * Basis(Vector3.UP, -0.82*side)
	var grip := Vector3(-.25,0,.14) if side == 1 else Vector3(.215,0,.175)
	arm.position = -(arm.basis * grip)
	rig.add_child(arm)

	var bait_mi := MeshInstance3D.new()
	bait_mi.name = "HeldBait"
	rig.add_child(bait_mi)

	return {"root": rig, "bait": bait_mi, "fingers": fingers}

## SB-01 v1.7: the left hand cradles the bread while the right hand pinches pieces off.
## Mirror of the right throwing arm (same sleeve extension, mirrored transform).
static func build_fp_left_hand_rig(sleeve_length := 1.0) -> Dictionary:
	var rig := Node3D.new()
	rig.name = "FirstPersonLeftHandRig"
	var fingers := _player_arm(0)
	var arm := fingers.model
	for sleeve: MeshInstance3D in arm.find_children("*", "MeshInstance3D", true, false):
		var arrays := sleeve.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var v := vertices[i]
			var amount := smoothstep(.29,.54,-v.x-v.z)
			vertices[i] += Vector3(-.67,-.11,-.18)*amount*sleeve_length
		arrays[Mesh.ARRAY_VERTEX] = vertices
		var extended := ArrayMesh.new()
		extended.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		extended.surface_set_material(0,sleeve.mesh.surface_get_material(0))
		sleeve.mesh = extended
	arm.basis = Basis(Vector3.BACK, 0.46) * Basis(Vector3.UP, 0.82)
	arm.position = -(arm.basis * Vector3(0.25, 0, 0.14))
	rig.add_child(arm)
	var bait_mi := MeshInstance3D.new()
	bait_mi.name = "HeldBaitLeft"
	rig.add_child(bait_mi)
	return {"root": rig, "bait": bait_mi, "fingers": fingers}

## 벤치 밑 오프닝 연출용: 김구구의 츄리닝 양다리 + 흰 양말 + 주황 삼선 슬리퍼 (좌/우 독립 보행 관절!)
static func build_hero_legs_rig() -> Dictionary:
	var root := Node3D.new()
	root.name = "HeroSlipperLegsRig"

	var pants_mat := ToonFactory.make_toon_mat(Color("#2b2d42"), 0.025)
	var legs: Array[Node3D] = []
	for side_x in [-0.21, 0.21]:
		var leg := Node3D.new()
		leg.position.x = side_x
		root.add_child(leg)
		var model: Node3D = preload("res://assets/models/first_person/leg_clean.glb").instantiate()
		model.basis = (Basis(Vector3.RIGHT, 0.086) * Basis(Vector3.UP, deg_to_rad(132))).scaled(Vector3(0.86 * signf(side_x),0.86,0.86))
		model.position = Vector3(0.034 * signf(side_x), 0.347, -0.13)
		leg.add_child(model)
		legs.append(leg)

	# 엉덩이/허벅지 실루엣 (벤치에 털썩 앉을 때 위쪽만 자연스럽게 보임)
	var hip := Node3D.new()
	hip.position = Vector3(0.0, 0.82, 0.04)
	_box(hip, Vector3(0.64, 0.28, 0.36), pants_mat, Vector3.ZERO)
	root.add_child(hip)

	return {"root": root, "leg_l": legs[0], "leg_r": legs[1], "hip": hip}

static func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi
