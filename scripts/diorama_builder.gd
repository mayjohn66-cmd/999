extends RefCounted
class_name DioramaBuilder

## ============================================================================
## 🌳 1인칭 공원 벤치 뷰 — 연트럴파크 & 마포구청 광장 디오라마 빌더
## - 플레이어가 공원 벤치(Z=+11.8)에 앉아 정면(-Z)을 바라볼 때,
##   앞쪽 잔디밭(빵 투척 명당)과 5개 마포구 랜드마크가 한눈에 들어오는 구도!
## - 각 시위 승리 시 랜드마크가 눈앞에서 구구단 황금 버전으로 실시간 변신!
## ============================================================================

static func build_plaza(parent: Node3D) -> Dictionary:
	var refs: Dictionary = {}
	var root := Node3D.new()
	root.name = "MapoVistaDiorama"
	parent.add_child(root)

	# 1. 바닥 대지 (마포구 전체 도로 + 햇살 가득 연트럴파크 잔디 광장)
	var asphalt_mat := ToonFactory.make_toon_mat(Color("#4a4e5a"), 0.0)
	var walk_mat := ToonFactory.make_toon_mat(Color("#efe4cc"), 0.0)
	var grass_mat := ToonFactory.make_toon_mat(Color("#76c858"), 0.0)
	var grass_dark := ToonFactory.make_toon_mat(Color("#5eb544"), 0.0)
	var stream_mat := ToonFactory.make_toon_mat(Color("#4cc9f0"), 0.0)
	var wood_mat := ToonFactory.make_toon_mat(Color("#b07240"), 0.03)
	var wood_dark := ToonFactory.make_toon_mat(Color("#7a4a24"), 0.03)

	_box(root, Vector3(130, 0.4, 110), asphalt_mat, Vector3(0, -0.25, -14))
	# 넓은 보행자 보도블록 광장
	_box(root, Vector3(36, 0.14, 34), walk_mat, Vector3(0, 0.01, -4))
	# 중앙 연트럴파크 잔디밭 (빵 던지기 메인 조준 캔버스: X -12..+12, Z +5..-11)
	_box(root, Vector3(24.5, 0.18, 17.5), grass_mat, Vector3(0, 0.05, -3.2))
	# 잔디밭 체커보드 포인트 줄무늬
	for gx in [-8.0, 0.0, 8.0]:
		_box(root, Vector3(3.8, 0.19, 16.8), grass_dark, Vector3(gx, 0.055, -3.2))
	# 연트럴파크 감성 실개천 (잔디 뒤쪽 가로지름)
	_box(root, Vector3(26.0, 0.12, 1.5), stream_mat, Vector3(0, 0.04, -11.4))
	# 실개천 위 나무 아치 다리
	_box(root, Vector3(4.2, 0.24, 2.4), wood_mat, Vector3(0, 0.18, -11.4))

	# 2. 플레이어 앞쪽 1인칭 공원 벤치 난간 & 돗자리 소품 (타이틀 벤치 밑 로우 앵글 시야 확보!)
	var bench_root := Node3D.new()
	bench_root.position = Vector3(0, 0, 8.8)
	root.add_child(bench_root)
	_box(bench_root, Vector3(7.6, 0.14, 0.78), wood_mat, Vector3(0, 0.64, 0.0))
	_box(bench_root, Vector3(7.6, 0.10, 0.22), wood_dark, Vector3(0, 0.50, 0.22))
	for bx in [-3.1, 3.1]:
		_box(bench_root, Vector3(0.24, 0.70, 0.65), wood_dark, Vector3(bx, 0.35, 0.0))
	# 벤치 위 김구구의 돗자리 & 낡은 텀블러 소품
	var thermos_mat := ToonFactory.make_toon_mat(Color("#ff595e"), 0.025)
	_cyl(bench_root, 0.13, 0.13, 0.44, thermos_mat, Vector3(-2.1, 0.90, -0.05))
	# 왼편 잔디 위 피크닉 돗자리
	var mat_col := ToonFactory.make_toon_mat(Color("#ffcad4"), 0.02)
	_box(root, Vector3(3.4, 0.04, 2.4), mat_col, Vector3(-7.6, 0.16, 2.2), Vector3(0, 14, 0))

	# 3. 랜드마크 1 (중앙 시위 광장 단상 — 1차 시위 승리 시 🗽 황금 비둘기 동상 건립!)
	var statue_spot := Node3D.new()
	statue_spot.name = "Landmark_plaza_statue"
	statue_spot.position = Vector3(0.0, 0.0, -13.8)
	root.add_child(statue_spot)
	var stone_mat := ToonFactory.make_toon_mat(Color("#d4d8e0"), 0.04)
	_cyl(statue_spot, 2.2, 2.5, 0.65, stone_mat, Vector3(0, 0.32, 0))
	_add_sign(statue_spot, "🕊️ 연트럴파크 중앙 광장", Vector3(0, 1.55, 0), Color("#ffffff"), 44)
	refs["plaza_statue"] = statue_spot

	# 4. 랜드마크 2 (왼쪽 중경 — 🥐 연남동 소금빵 베이커리!)
	var bakery := _build_building(
		root, "Landmark_yeonnam_bakery",
		Vector3(-15.2, 0.0, -8.5), Vector3(0, 26, 0),
		Vector3(7.4, 5.4, 6.2), Color("#f6d39c"), Color("#d65a31"),
		"🥐 연남동 소금빵집"
	)
	# 빵집 앞 노천 차양 & 대형 장식 소금빵
	var awning_mat := ToonFactory.make_toon_mat(Color("#e63946"), 0.03)
	_box(bakery, Vector3(6.6, 0.25, 1.8), awning_mat, Vector3(0, 2.7, 3.6), Vector3(16, 0, 0))
	refs["yeonnam_bakery"] = bakery

	# 5. 랜드마크 3 (오른쪽 중경 — 🎸 홍대 버스킹 무대!)
	var stage := Node3D.new()
	stage.name = "Landmark_hongdae_stage"
	stage.position = Vector3(15.2, 0.0, -8.5)
	stage.rotation_degrees = Vector3(0, -26, 0)
	root.add_child(stage)
	var stage_base := ToonFactory.make_toon_mat(Color("#3a3552"), 0.04)
	var neon_pink := ToonFactory.make_toon_mat(Color("#ff4d8d"), 0.035)
	var amp_mat := ToonFactory.make_toon_mat(Color("#1f2229"), 0.03)
	_box(stage, Vector3(7.8, 1.1, 5.4), stage_base, Vector3(0, 0.55, 0))
	_box(stage, Vector3(7.4, 4.4, 0.5), stage_base, Vector3(0, 3.2, -2.3))
	_box(stage, Vector3(7.8, 0.5, 5.4), neon_pink, Vector3(0, 5.5, 0))
	for sx in [-2.8, 2.8]:
		_box(stage, Vector3(1.1, 1.8, 1.0), amp_mat, Vector3(sx, 1.95, 1.2))
	_add_sign(stage, "🎸 홍대 버스킹 무대", Vector3(0, 6.6, 0), Color("#ff85b3"), 56)
	refs["hongdae_stage"] = stage

	# 6. 랜드마크 4 (왼쪽 원경 — 🍜 망원 한강 즉석라면 편의점!)
	var ramen := _build_building(
		root, "Landmark_hanriver_ramen",
		Vector3(-19.5, 0.0, -19.5), Vector3(0, 20, 0),
		Vector3(8.2, 5.2, 6.4), Color("#e0fbfc"), Color("#2ec4b6"),
		"🍜 망원 한강 라면집"
	)
	var cup_mat := ToonFactory.make_toon_mat(Color("#ff595e"), 0.04)
	_cyl(ramen, 1.2, 0.9, 1.8, cup_mat, Vector3(0, 6.2, 0))
	refs["hanriver_ramen"] = ramen

	# 7. 오른쪽 원경 — 🚇 홍대입구역 3번 출구 캐노피!
	var exit3 := Node3D.new()
	exit3.name = "HongdaeExit3"
	exit3.position = Vector3(16.5, 0.0, -19.5)
	exit3.rotation_degrees = Vector3(0, -18, 0)
	root.add_child(exit3)
	var line2_green := ToonFactory.make_toon_mat(Color("#2db400"), 0.04)
	var glass_mat := ToonFactory.make_toon_mat(Color("#a8dadc"), 0.03)
	_box(exit3, Vector3(7.4, 3.4, 4.8), glass_mat, Vector3(0, 1.7, 0))
	_box(exit3, Vector3(8.0, 0.75, 5.4), line2_green, Vector3(0, 3.65, 0))
	_add_sign(exit3, "🚇 홍대입구역 3번 출구", Vector3(0, 5.0, 0), Color("#80ed99"), 52)
	refs["hongdae_exit"] = exit3

	# 8. 랜드마크 5 (정면 정중앙 수평선 — 🏛️ 웅장한 마포구청 본청 빌딩!)
	var office := Node3D.new()
	office.name = "Landmark_mapo_office"
	office.position = Vector3(0.0, 0.0, -25.8)
	root.add_child(office)
	var off_wall := ToonFactory.make_toon_mat(Color("#eef2f7"), 0.05)
	var off_roof := ToonFactory.make_toon_mat(Color("#2b4570"), 0.05)
	var win_mat := ToonFactory.make_toon_mat(Color("#72a6e3"), 0.02)
	var pillar_mat := ToonFactory.make_toon_mat(Color("#ffffff"), 0.03)
	# 계단 기단 + 본관 + 좌우 날개동
	_box(office, Vector3(22.0, 0.9, 10.5), stone_mat, Vector3(0, 0.45, 0))
	_box(office, Vector3(14.0, 11.2, 8.0), off_wall, Vector3(0, 6.4, 0))
	_box(office, Vector3(5.6, 7.6, 7.0), off_wall, Vector3(-9.2, 4.6, 0.3))
	_box(office, Vector3(5.6, 7.6, 7.0), off_wall, Vector3(9.2, 4.6, 0.3))
	_box(office, Vector3(15.0, 1.1, 8.8), off_roof, Vector3(0, 12.3, 0))
	# 정면 기둥 4개 & 창문 열
	for px in [-4.5, -1.5, 1.5, 4.5]:
		_cyl(office, 0.38, 0.42, 4.2, pillar_mat, Vector3(px, 3.0, 4.2))
	for wy in [6.2, 8.4, 10.4]:
		for wx in [-4.8, -2.4, 0.0, 2.4, 4.8]:
			_box(office, Vector3(1.5, 1.1, 0.2), win_mat, Vector3(wx, wy, 4.08))
	var off_sign := _add_sign(office, "🏛️ 마포구청 본청", Vector3(0, 14.3, 0), Color("#ffffff"), 72)
	off_sign.name = "MainSign"
	refs["mapo_office"] = office

	# 9. 주변 도심 실루엣 & 연트럴파크 가로수 + 가로등
	var tree_positions: Array[Vector3] = [
		Vector3(-12.8, 0, 2.5), Vector3(-13.2, 0, -2.5),
		Vector3(12.8, 0, 2.5), Vector3(13.2, 0, -2.5),
		Vector3(-9.2, 0, -14.2), Vector3(9.2, 0, -14.2),
		Vector3(-25.0, 0, -12.0), Vector3(25.0, 0, -12.0),
	]
	for tp in tree_positions:
		_build_tree(root, tp)

	var bg_colors: Array[Color] = [Color("#cfd8e3"), Color("#e2d4c8"), Color("#c9d6df"), Color("#ded6ce")]
	var bg_coords: Array[Vector3] = [
		Vector3(-32, 0, -28), Vector3(-24, 0, -34), Vector3(-13, 0, -37),
		Vector3(13, 0, -37), Vector3(24, 0, -34), Vector3(32, 0, -28),
	]
	for i in range(bg_coords.size()):
		var h: float = 12.0 + float((i * 7) % 11)
		var b_mat := ToonFactory.make_toon_mat(bg_colors[i % bg_colors.size()], 0.04)
		_box(root, Vector3(8.5, h, 7.5), b_mat, Vector3(bg_coords[i].x, h * 0.5, bg_coords[i].z))

	return refs

## 1인칭 오른쪽 손 & 빵 투척 리깅 (카메라 자식으로 부착!)
# First-person models share a fixed exposure so the plaza sun cannot bleach the sleeves.
const Fingers = preload("res://scripts/finger_rig.gd")

static func _player_arm(side: int) -> Fingers:
	var rig := Fingers.new(side)
	var arm := rig.model
	for mesh: MeshInstance3D in arm.find_children("*", "MeshInstance3D"):
		var material: StandardMaterial3D = mesh.get_active_material(0).duplicate()
		material.albedo_color = Color("#9398a5")
		material.metallic = 0.0
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return rig

# Ring sections form the crust, the bevel and the lighter cut surface.
static func bread_slice() -> ArrayMesh:
	var contour := [
		Vector2(-68, -34), Vector2(-76, -46), Vector2(-75, -58), Vector2(-63, -72),
		Vector2(-39, -81), Vector2(0, -85), Vector2(39, -81), Vector2(63, -72),
		Vector2(75, -58), Vector2(76, -46), Vector2(68, -34), Vector2(68, 55),
		Vector2(64, 66), Vector2(53, 70), Vector2(-53, 70), Vector2(-64, 66), Vector2(-68, 55)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [Vector2(0.94,-26), Vector2(1,-20), Vector2(1,20), Vector2(0.94,26), Vector2(0.81,26), Vector2(0.80,27)]
	var tones := ["#793715","#a7561e","#c77c31","#db9249","#a95719","#ffebc4"]
	var n := contour.size()
	for r in rings.size():
		for k in n:
			var point: Vector2 = contour[k]*rings[r].x
			st.set_color(Color(tones[r]))
			st.add_vertex(Vector3(point.x,rings[r].y,point.y)*0.001)
			if r > 0:
				var a := (r-1)*n+k
				var b := (r-1)*n+(k+1)%n
				for index in [a,b,b+n,a,b+n,a+n]:
					st.add_index(index)
	var top := (rings.size()-1)*n
	for k in range(1,n-1):
		for index in [0,k+1,k,top,top+k,top+k+1]:
			st.add_index(index)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	return st.commit()

static func build_fp_hand_rig() -> Dictionary:
	var rig := Node3D.new()
	rig.name = "FirstPersonHandRig"
	rig.position = Vector3(0.68, -0.52, -1.05)

	var fingers := _player_arm(1)
	var arm := fingers.model
	arm.basis = Basis(Vector3.BACK, -0.46) * Basis(Vector3.UP, -0.82)
	arm.position = -(arm.basis * Vector3(-0.25, 0, 0.14))
	rig.add_child(arm)

	# 손에 들고 있는 빵 (등급에 따라 색과 크기 동적 변경!)
	var bread_mesh := BoxMesh.new()
	bread_mesh.size = Vector3(0.16, 0.095, 0.16)
	var bread_mi := MeshInstance3D.new()
	bread_mi.name = "HeldBread"
	bread_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bread_mi.mesh = bread_mesh
	bread_mi.material_override = ToonFactory.make_toon_mat(Color("#f3dfb5"), 0.015)
	bread_mi.position = Vector3(0, 0.045, 0.01)
	bread_mi.rotation_degrees = Vector3(8, 22, -6)
	rig.add_child(bread_mi)

	return {"root": rig, "bread": bread_mi, "fingers": fingers}

## 🩴 벤치 밑 오프닝 연출용: 김구구의 츄리닝 양다리 + 흰 양말 + 주황 삼선 슬리퍼 (좌/우 독립 보행 관절!)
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

## 🏛️ 시위 승리 시 랜드마크를 구구단 황금 버전으로 눈앞에서 변신!
static func reset_landmarks(refs: Dictionary) -> void:
	for k in refs.keys():
		var node: Node3D = refs[k]
		if node != null and node.has_node("PigeonifiedCrown"):
			node.get_node("PigeonifiedCrown").queue_free()

static func build_delivery_scooter_visual() -> Node3D:
	var custom: Node3D = ToonFactory.try_load_custom_glb("scooter", 2.0, 0.025)
	if custom != null:
		return custom
	var root := Node3D.new()
	var body_mat := ToonFactory.make_toon_mat(Color("#e63946"), 0.03)
	var wheel_mat := ToonFactory.make_toon_mat(Color("#1f2229"), 0.02)
	var box_mat := ToonFactory.make_toon_mat(Color("#ffd166"), 0.035)
	var helmet_mat := ToonFactory.make_toon_mat(Color("#ffffff"), 0.03)

	_box(root, Vector3(1.5, 0.45, 0.65), body_mat, Vector3(0, 0.55, 0))
	_cyl(root, 0.30, 0.30, 0.25, wheel_mat, Vector3(-0.55, 0.30, 0))
	_cyl(root, 0.30, 0.30, 0.25, wheel_mat, Vector3(0.55, 0.30, 0))
	# 뒤쪽 노란 치킨 배달통!
	_box(root, Vector3(0.75, 0.72, 0.72), box_mat, Vector3(-0.52, 1.15, 0))
	# 라이더 몸통 & 헬멧
	_box(root, Vector3(0.45, 0.75, 0.52), ToonFactory.make_toon_mat(Color("#2b2d42"), 0.025), Vector3(0.18, 1.15, 0))
	var h := SphereMesh.new()
	h.radius = 0.26
	h.height = 0.52
	var hmi := MeshInstance3D.new()
	hmi.mesh = h
	hmi.material_override = helmet_mat
	hmi.position = Vector3(0.22, 1.72, 0)
	root.add_child(hmi)
	return root

static func build_inspector_visual() -> Node3D:
	var custom: Node3D = ToonFactory.try_load_custom_glb("inspector", 2.55, 0.025)
	if custom != null:
		return custom
	var root := Node3D.new()
	var vest_mat := ToonFactory.make_toon_mat(Color("#1d3557"), 0.04)
	var stripe_mat := ToonFactory.make_toon_mat(Color("#a8ff60"), 0.02)
	var cap_mat := ToonFactory.make_toon_mat(Color("#e63946"), 0.03)
	var skin_mat := ToonFactory.make_toon_mat(Color("#ffd6ba"), 0.03)

	_box(root, Vector3(0.78, 1.05, 0.52), vest_mat, Vector3(0, 1.25, 0))
	_box(root, Vector3(0.82, 0.16, 0.55), stripe_mat, Vector3(0, 1.15, 0))
	for lx in [-0.20, 0.20]:
		_cyl(root, 0.13, 0.12, 0.75, ToonFactory.make_toon_mat(Color("#2b2d42"), 0.02), Vector3(lx, 0.38, 0))
	var head := SphereMesh.new()
	head.radius = 0.34
	head.height = 0.68
	var hmi := MeshInstance3D.new()
	hmi.mesh = head
	hmi.material_override = skin_mat
	hmi.position = Vector3(0, 2.08, 0)
	root.add_child(hmi)
	_cyl(root, 0.36, 0.42, 0.24, cap_mat, Vector3(0, 2.42, 0))
	return root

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
			# 중앙 광장에 🗽 거대 황금 비둘기 동상 건립!
			_cyl(crown, 1.1, 1.4, 1.4, gold_mat, Vector3(0, 1.3, 0))
			var statue_bird := ToonFactory.build_bird_visual("king_chicken_pigeon", true, true)
			statue_bird.scale = Vector3.ONE * 1.9
			statue_bird.position = Vector3(0, 2.0, 0)
			statue_bird.rotation_degrees = Vector3(0, 180, 0)
			crown.add_child(statue_bird)
			_add_sign(crown, "🗽 구구단 황금 동상 & 무료 급식소", Vector3(0, 5.6, 0), Color("#ffd166"), 58)
		"yeonnam_bakery":
			var giant_bread := SphereMesh.new()
			giant_bread.radius = 1.6
			giant_bread.height = 1.8
			var mi := MeshInstance3D.new()
			mi.mesh = giant_bread
			mi.material_override = gold_mat
			mi.position = Vector3(0, 6.8, 0)
			mi.scale = Vector3(1.5, 0.85, 1.0)
			crown.add_child(mi)
			_add_sign(crown, "🥐 구구 소금빵 본점 (청년 반값!)", Vector3(0, 8.8, 0), Color("#ffd166"), 60)
		"hongdae_stage":
			var speaker_bird := ToonFactory.build_bird_visual("pigeon", true, true)
			speaker_bird.scale = Vector3.ONE * 1.8
			speaker_bird.position = Vector3(0, 5.8, 0)
			speaker_bird.rotation_degrees = Vector3(0, 180, 0)
			crown.add_child(speaker_bird)
			_add_sign(crown, "🎸 홍대 구구 버스킹 광장 (월세 반값!)", Vector3(0, 9.2, 0), Color("#ffd166"), 60)
		"hanriver_ramen":
			_cyl(crown, 1.55, 1.25, 2.2, gold_mat, Vector3(0, 6.6, 0))
			_add_sign(crown, "🍜 망원 구구 무료 라면 보급소!", Vector3(0, 9.2, 0), Color("#ffd166"), 60)
		"hongdae_exit":
			var ex_bird := ToonFactory.build_bird_visual("pigeon", true, true)
			ex_bird.scale = Vector3.ONE * 1.5
			ex_bird.position = Vector3(0, 4.1, 0)
			ex_bird.rotation_degrees = Vector3(0, 180, 0)
			crown.add_child(ex_bird)
			_add_sign(crown, "🚇 홍대 구구입구역 3번 출구!", Vector3(0, 6.8, 0), Color("#ffd166"), 58)
		"mapo_office":
			# 🏛️ 최종 엔딩: 마포구청 → 《구구구청(區)》 & 홍대입구역 → 《구구입구역》!
			_box(crown, Vector3(15.4, 1.4, 9.2), gold_mat, Vector3(0, 12.6, 0))
			var mega_bird := ToonFactory.build_bird_visual("king_chicken_pigeon", true, true)
			mega_bird.scale = Vector3.ONE * 3.4
			mega_bird.position = Vector3(0, 13.4, 0.5)
			mega_bird.rotation_degrees = Vector3(0, 180, 0)
			crown.add_child(mega_bird)
			# 붉은 구구단 대형 현수막
			_box(crown, Vector3(11.6, 2.2, 0.25), red_mat, Vector3(0, 10.6, 4.35))
			_add_sign(crown, "🏛️ 구구구청 (초대 구청장 김구구)", Vector3(0, 19.8, 0), Color("#ffd166"), 84)
			if refs.has("hongdae_exit"):
				var ex_node: Node3D = refs["hongdae_exit"]
				_add_sign(ex_node, "🚇 구구입구역 9번 출구!!", Vector3(0, 6.6, 0), Color("#ffd166"), 60)

static func _build_building(parent: Node3D, node_name: String, pos: Vector3, rot_deg: Vector3, size: Vector3, wall_col: Color, roof_col: Color, sign_text: String) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	n.rotation_degrees = rot_deg
	parent.add_child(n)

	var wall_mat := ToonFactory.make_toon_mat(wall_col, 0.04)
	var roof_mat := ToonFactory.make_toon_mat(roof_col, 0.04)
	var win_mat := ToonFactory.make_toon_mat(Color("#fff3b0"), 0.02)

	_box(n, size, wall_mat, Vector3(0, size.y * 0.5, 0))
	_box(n, Vector3(size.x + 0.6, 0.65, size.z + 0.6), roof_mat, Vector3(0, size.y + 0.3, 0))
	for wx in [-size.x * 0.26, size.x * 0.26]:
		_box(n, Vector3(1.5, 1.4, 0.2), win_mat, Vector3(wx, size.y * 0.55, size.z * 0.5 + 0.06))
	_add_sign(n, sign_text, Vector3(0, size.y + 1.85, 0), Color("#ffffff"), 54)
	return n

static func _build_tree(parent: Node3D, pos: Vector3) -> void:
	var trunk_mat := ToonFactory.make_toon_mat(Color("#7f5539"), 0.03)
	var leaf_mat := ToonFactory.make_toon_mat(Color("#4ea84f"), 0.04)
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

static func _add_sign(parent: Node3D, text: String, pos: Vector3, col: Color, fsize: int) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = fsize
	lbl.outline_size = 12
	lbl.modulate = col
	lbl.pixel_size = 0.015
	ToonFactory.apply_kr_label3d(lbl)
	parent.add_child(lbl)
	return lbl

## ============================================================================
## 🏠 김구구의 마포구 원룸 복도(302호) + 1인칭 탐험용 자취방 3D 디오라마 (Z = +80.0 영역)
## - 복도(Z_local +4.0..+9.2)에서 시작 → 302호 문 앞 택배 확인 & 집어들고 문 열어 방 입장!
## - 방 안(Z_local -3.6..+3.6): 책상 택배 · 먹이 가방 · 벽 시위 작전판 · 옷걸이 · 침대!
## ============================================================================
const Props = preload("res://scripts/home_prop.gd")

static func build_home_room(parent: Node3D) -> Dictionary:
	var room := Node3D.new()
	room.name = "HomeStudioRoom"
	room.position = Vector3(0,0,80)
	parent.add_child(room)
	var desk_mat := ToonFactory.make_toon_mat(Color("#81512e"), 0.012)

	# Interior only. The door, corridor and gameplay props remain independent.
	var shell := preload("res://assets/models/room_302.glb").instantiate()
	shell.name = "Room302"
	room.add_child(shell)
	# glTF stores linear COLOR_0. Compatibility expects sRGB for unlit output.
	var wall_shader := Shader.new()
	wall_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex() {
	if (OUTPUT_IS_SRGB) COLOR.rgb = pow(COLOR.rgb, vec3(1.0/2.2));
}
void fragment() { ALBEDO = COLOR.rgb; }
"""
	var surface := ShaderMaterial.new()
	surface.shader = wall_shader
	for child in shell.get_children():
		if child is MeshInstance3D and child.name != "Glass":
			child.material_override = surface

	var wall_mat := ToonFactory.make_toon_mat(Color("#efe9dc"), 0.0)
	# 문틀 좌·우·상단 벽 (출입구 개방: X -0.70..+0.70, Y 0..2.35)
	_box(room, Vector3(3.75, 3.8, 0.28), wall_mat, Vector3(-2.58, 1.85, 3.8))
	_box(room, Vector3(3.75, 3.8, 0.28), wall_mat, Vector3(2.58, 1.85, 3.8))
	_box(room, Vector3(1.50, 1.45, 0.28), wall_mat, Vector3(0.0, 3.05, 3.8))

	# Exterior landing. Door302 shares the landing coordinates until reparented.
	var landing := preload("res://assets/models/hall_302.glb").instantiate()
	landing.name = "Landing302"
	room.add_child(landing)
	for child in landing.get_children():
		if child is MeshInstance3D:
			child.material_override = surface
	var door_hinge := Node3D.new()
	door_hinge.name = "Door302Hinge"
	door_hinge.position = Vector3(0.68, 0.0, 3.8)
	room.add_child(door_hinge)
	var door := landing.get_node("Door302") as Node3D
	landing.remove_child(door)
	door_hinge.add_child(door)
	door.position -= door_hinge.position

	Props.place(room,"hallway_cart",Vector3(-1.97,0,5.65),1.14,23,Vector2(1.08,.7))

	# Identical 46 cm stacks before and after carrying. Visibility follows GameState.
	var hall_parcels: Array[Node3D] = []
	var desk_parcels: Array[Node3D] = []
	for i in 5:
		var row := 1 if i == 2 or i == 3 else 0
		var layer := 2 if i == 4 else i % 2
		var shade := Vector2(.84,.78) if layer == 0 else Vector2.ZERO
		for inside in [true,false]:
			var pos := Vector3(1.16,layer*.448,4.47+row*.65)
			if inside:
				pos = Vector3(1.14+row*.69,layer*.448,2.87)
			var parcel := Props.place(room,"parcel_box",pos,.888,-12.0+layer*8.0,shade)
			parcel.visible = false
			if inside:
				desk_parcels.append(parcel)
			else:
				hall_parcels.append(parcel)

	# Desk and lamp, with a clear aisle between the chair and bed.
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#ffd59e")
	lamp.light_energy = .66
	lamp.omni_range = 2.2
	lamp.position = Vector3(-.19,1.57,-2.79)
	room.add_child(lamp)
	_box(room,Vector3(3.35,.12,1.2),desk_mat,Vector3(1.15,.97,-2.98))
	_box(room,Vector3(3.16,.16,.09),desk_mat,Vector3(1.15,.84,-2.53))
	for lx in [-.37,2.67]:
		for lz in [-3.43,-2.54]:
			_box(room,Vector3(.106,.91,.106),desk_mat,Vector3(lx,.455,lz))
			Props.shadow(room,Vector3(lx,0,lz),Vector2(.37,.35))
	Props.shadow(room,Vector3(1.16,0,-2.93),Vector2(4.12,2.01))
	Props.place(room,"desk_lamp",Vector3(-.125,1.03,-3.18),1.03,106,Vector2(.52,.51))
	var laptop := Props.place(room,"laptop",Vector3(1.05,1.03,-2.94),1.28,-7,Vector2(1.13,1.01))
	var bag := Props.place(room,"food_bag",Vector3(2.16,1.03,-3.02),1.22,-18,Vector2(.97,.72))
	Props.place(room,"chair_jacket",Vector3(1.59,0,-1.66),1.77,142,Vector2(1.29,1.16))
	Props.place(room,"water_ramen_pack",Vector3(3.48,0,-3.06),1.24,-7,Vector2(1.68,1.22))
	var bin := Props.place(room,"trash_bin",Vector3(-1.105,0,-2.97),1.09,-12,Vector2(.94,.88))
	var bed := Props.place(room,"bed",Vector3(-3.04,0,-1.48),4.16,0,Vector2(2.99,4.32))
	var rack := Props.place(room,"hanger",Vector3(3.37,0,-1.08),2.66,71,Vector2(2.56,1.44))
	Props.place(room,"laundry_basket",Vector3(3.16,0,.45),1.37,-20,Vector2(1.42,1.32))
	var mat_edge := ToonFactory.make_toon_mat(Color("#966644"),.004)
	var weave := ToonFactory.make_toon_mat(Color("#b89768"),0)
	_box(room,Vector3(.91,.018,.96),mat_edge,Vector3(-1.31,.009,.03))
	_box(room,Vector3(.87,.007,.92),weave,Vector3(-1.31,.021,.03))
	for side in [-1,1]:
		Props.place(room,"slippers_mat",Vector3(-1.31,.025,.03+side*.207),.82,-78+side*8,Vector2(.37,.78))

	var ramen_prop := Node3D.new()
	ramen_prop.position = Vector3(.32,1.03,-2.71)
	_cyl(ramen_prop,.154,.112,.272,ToonFactory.make_toon_mat(Color("#b23b2b"),.007),Vector3(0,.136,0))
	_cyl(ramen_prop,.162,.162,.022,ToonFactory.make_toon_mat(Color("#ffdd86"),.004),Vector3(0,.28,0))
	_cyl(ramen_prop,.145,.138,.049,ToonFactory.make_toon_mat(Color("#f5c879"),0),Vector3(0,.16,0))
	for side in [-1,1]:
		_box(ramen_prop,Vector3(.37,.014,.014),ToonFactory.make_toon_mat(Color("#ba844a"),.002),Vector3(.025,.294,side*.021),Vector3(0,22,0))
	room.add_child(ramen_prop)
	Props.shadow(ramen_prop,Vector3.ZERO,Vector2(.45,.42))

	# 3) 책상 위 벽면: 월세 마감 빨간 동그라미 달력
	var cal_prop := Node3D.new()
	cal_prop.position = Vector3(1.94, 2.55, -3.68)
	var paper := ToonFactory.make_toon_mat(Color("#d6bfa0"),.006)
	var ink := ToonFactory.make_toon_mat(Color("#503524"),0)
	_box(cal_prop,Vector3(.86,.77,.027),paper,Vector3.ZERO)
	for i in 12:
		_box(cal_prop,Vector3(.014,.063,.04),ink,Vector3(-.37+.067*i,.37,.011))
	for week in 5:
		var row := Label3D.new()
		row.text = ""
		for day in 7:
			var date := week*7+day+1
			if date <= 30:
				row.text += "%02d   " % date
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.font_size = 24
		row.pixel_size = .0021
		row.outline_size = 0
		row.modulate = Color("#553d35")
		row.position = Vector3(-.368,.155-.099*week,.024)
		cal_prop.add_child(row)
	var red := ToonFactory.make_toon_mat(Color("#b73b31"),0)
	_box(cal_prop,Vector3(.64,.028,.008),red,Vector3(0,.27,.022))
	_box(cal_prop,Vector3(.077,.016,.008),red,Vector3(-.231,-.291,.023))
	_box(cal_prop,Vector3(.2,.19,.013),ToonFactory.make_toon_mat(Color("#ffc34c"),.003),Vector3(.67,.047,.01),Vector3(0,0,7))
	_box(cal_prop,Vector3(.18,.153,.013),ToonFactory.make_toon_mat(Color("#e68c78"),.003),Vector3(.64,-.19,.01),Vector3(0,0,-8))
	room.add_child(cal_prop)

	return {
		"root": room,
		"door_hinge": door_hinge,
		"hall_parcels": hall_parcels,
		"desk_parcels": desk_parcels,
		"targets": {
			"hall_door": Vector3(0.0, 1.0, 84.35),
			"room_parcel": Vector3(1.14, 0.42, 82.87),
			"room_bag": (room.position + bag.position) + Vector3.UP*.49,
			"room_rack": (room.position + rack.position) + Vector3.UP*1.37,
			"room_bed": (room.position + bed.position) + Vector3.UP*.75,
			"prop_ramen": (room.position + ramen_prop.position) + Vector3.UP*.15,
			"prop_laptop": (room.position + laptop.position) + Vector3.UP*.28,
			"prop_calendar": room.position + cal_prop.position,
			"prop_trash": (room.position + bin.position) + Vector3.UP*.44,
		},
	}

## 📦 1인칭 양손에 들고 들어오는 3D 택배 상자 리깅 (카메라 자식 부착!)
static func build_fp_parcel_rig() -> Node3D:
	var rig := Node3D.new()
	rig.name = "HeldParcelRig"
	rig.position = Vector3(0.0, -0.44, -0.82)
	Props.place(rig,"parcel_box",Vector3(0,-.157,0),.637,0)
	for side in [-1, 1]:
		var fingers := _player_arm(side)
		fingers.hold_box()
		var arm := fingers.model
		var anchor := Vector3(-0.24, 0, 0.145) if side == 1 else Vector3(0.215, 0, 0.175)
		arm.basis = Basis(Vector3.BACK, -side*0.42) * Basis(Vector3.UP, -side*0.93)
		arm.position = Vector3(0.26*side, 0.055, 0.15) - arm.basis * anchor
		rig.add_child(arm)
	rig.visible = false
	return rig
