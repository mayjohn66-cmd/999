extends RefCounted
class_name DioramaBuilder

## ============================================================================
## 🌳 1인칭 공원 벤치 뷰 — 구트럴파크 & 구포구청 광장 디오라마 빌더
## - 플레이어가 공원 벤치(Z=+11.8)에 앉아 정면(-Z)을 바라볼 때,
##   중앙 보행 광장과 청사를 정면으로 바라보는 구도.
## - 각 시위 승리 시 랜드마크가 눈앞에서 구구단 황금 버전으로 실시간 변신!
## ============================================================================

const ParkProps = preload("res://scripts/park_props.gd")

static func build_plaza(parent: Node3D) -> Dictionary:
	## ADR-018 · ADR-022: 한울시 구포구청 신청사 & 앞마당 석재 광장 (원화 gupo_office_plaza_fpv.jpg)
	## 플레이어 벤치(Z≈+8.8)에서 -Z를 보면: 테라코타 줄눈 크림 석재 광장 → 정면 구포구청(수직 루버 타워 + 4단 옥상 테라스)
	## 좌측 일렬 화단·벤치·가로수 / 우측 데크 정원·가로등 / 원경 산과 구름
	## 반복 소품은 assets/models/park/park_*.glb가 있으면 자동 교체 (없으면 절차적 지오메트리)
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
	for mesh: MeshInstance3D in plaza.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = paint
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plaza.set_meta("paint",paint)
	plaza.name = "Plaza"
	var props := ParkProps.new()
	props.name = "ParkProps"
	plaza.add_child(props)
	props.build(paint)
	plaza.add_child(preload("res://scripts/plaza_skyline.gd").new().build(paint))
	var statue_spot := Node3D.new()
	statue_spot.name = "Landmark_plaza_statue"
	statue_spot.position = Vector3(-5.62,0,-18.75)
	root.add_child(statue_spot)
	refs["plaza_statue"] = statue_spot

	# 랜드마크 5 (정면 정중앙 수평선 — 🏛️ 웅장한 구포구청 본청 빌딩!)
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

## 시위 승리 시 랜드마크를 구구단 황금 버전으로 눈앞에서 변신!
static func reset_landmarks(refs: Dictionary) -> void:
	for k in refs.keys():
		var node: Node3D = refs[k]
		if node == null:
			continue
		if k=="mapo_office":
			node.get_node("../Plaza/ParkProps").crown(false)
		if node.has_node("PigeonifiedCrown"):
			var old := node.get_node("PigeonifiedCrown")
			node.remove_child(old)
			old.queue_free()

static func pigeonify_landmark(refs: Dictionary, landmark_id: String) -> void:
	if not refs.has(landmark_id):
		return
	var node: Node3D = refs[landmark_id]
	if node == null or node.has_node("PigeonifiedCrown"):
		return

	var gold_mat := ToonFactory.make_toon_mat(Color("#ffd166"), 0.05)
	var red_mat := ToonFactory.make_toon_mat(Color("#e63946"), 0.04)

	var crown := Node3D.new()
	crown.name = "PigeonifiedCrown"
	node.add_child(crown)

	match landmark_id:
		"plaza_statue":
			node.get_node("../Plaza/ParkProps").monument(crown)
			_add_sign(crown,"구구단 황금 동상 & 무료 급식소",Vector3(0,1.14,1.06),Color("#ffe083"),17,true)
		"mapo_office":
			# 🏛️ 최종 엔딩: 구포구청 → 《구구구청(區)》!
			_box(crown, Vector3(4.7, .56, 2.5), gold_mat, Vector3(0, 16.23, -6.85))
			var mega_bird := ToonFactory.build_bird_visual("king_chicken_pigeon", true, true)
			mega_bird.scale = Vector3.ONE * 3.4
			mega_bird.position = Vector3(0, 16.51, -6.85)
			mega_bird.rotation_degrees = Vector3(0, 180, 0)
			crown.add_child(mega_bird)
			# 붉은 구구단 대형 현수막
			_box(crown, Vector3(12.5, 2.2, 0.18), red_mat, Vector3(0, 10.6, -2.64))
			var banner := Label3D.new()
			banner.text = "구구단   구청 점령!"
			banner.font = preload("res://assets/fonts/Jua-Regular.ttf")
			banner.font_size = 96
			banner.pixel_size = .014
			banner.modulate = Color("#ffe295")
			banner.outline_size = 6
			banner.position = Vector3(0,10.60,-2.53)
			crown.add_child(banner)
			node.get_node("../Plaza/ParkProps").crown(true)
			_add_sign(crown,"한울시 구구구청",Vector3(0,6.32,-1.84),Color("#ffe083"),56)

static func _build_tree(parent: Node3D, pos: Vector3) -> void:
	var trunk_mat := ToonFactory.make_toon_mat(Color("#5a3a24"), 0.03)
	var leaf_mat := ToonFactory.make_toon_mat(Color("#375925"), 0.04)
	_cyl(parent, 0.32, 0.42, 2.6, trunk_mat, pos + Vector3(0, 1.3, 0))
	var s := SphereMesh.new()
	s.radius = 1.85
	s.height = 3.2
	s.radial_segments = 10
	s.rings = 7
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = leaf_mat
	mi.position = pos + Vector3(0, 3.6, 0)
	parent.add_child(mi)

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

static func _cyl(parent: Node3D, top_r: float, bot_r: float, h: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

static func _add_sign(parent: Node3D, text: String, pos: Vector3, col: Color, fsize: int, freestanding := false) -> void:
	var board := Node3D.new()
	board.name = "Signboard"
	board.position = pos
	parent.add_child(board)
	var label := Label3D.new()
	label.name = "Name"
	label.font = preload("res://assets/fonts/Jua-Regular.ttf")
	label.text = text
	label.font_size = 64
	label.pixel_size = .013*fsize/64.0
	label.outline_size = 0
	label.modulate = col
	label.position.z = .071
	var w := label.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x*label.pixel_size+.48
	var h := fsize*.018
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#233f50")
	_box(board,Vector3(w,h,.12),mat,Vector3.ZERO)
	if freestanding:
		for side in [-1,1]:
			_box(board,Vector3(.075,1,.075),mat,Vector3(side*(w/2-.18),-.50,0))
	board.add_child(label)
