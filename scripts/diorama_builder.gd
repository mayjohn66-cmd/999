extends RefCounted
class_name DioramaBuilder

## ============================================================================
## 1인칭 벤치 뷰 — 한울시 구포구청 신청사 & 앞마당 광장 디오라마 빌더 (ADR-018 · ADR-022)
## - 플레이어가 광장 벤치에 앉아 정면(-Z) 구포구청을 바라보는 구도
## - 시위 돌파 시 랜드마크가 눈앞에서 황금 구구단 버전으로 변신 (내부 ID는 옛 이름 유지)
## ============================================================================

static func build_plaza(parent: Node3D) -> Dictionary:
	## ADR-018 · ADR-022: 한울시 구포구청 신청사 & 앞마당 석재 광장 (원화 gupo_office_plaza_fpv.jpg)
	## 플레이어 벤치(Z≈+8.8)에서 -Z를 보면: 테라코타 줄눈 크림 석재 광장 → 정면 구포구청(수직 루버 타워 + 4단 옥상 테라스)
	## 좌측 일렬 화단·벤치·가로수 / 우측 곡선 계단식 잔디 스탠드(구포 버스킹 광장)·가로등 / 원경 한울시 스카이라인
	## 반복 소품은 assets/models/park/park_*.glb가 있으면 자동 교체 (없으면 절차적 지오메트리)
	var refs: Dictionary = {}
	var root := Node3D.new()
	root.name = "GupoPlazaDiorama"
	parent.add_child(root)

	var road_mat := ToonFactory.make_toon_mat(Color("#404245"), 0.0)
	var stone_mat := ToonFactory.make_toon_mat(Color("#706a5e"), 0.0)
	var stone_warm := ToonFactory.make_toon_mat(Color("#6b5b4d"), 0.0)
	var terra_mat := ToonFactory.make_toon_mat(Color("#603827"), 0.0)
	var curb_mat := ToonFactory.make_toon_mat(Color("#65615b"), 0.02)
	var grass_mat := ToonFactory.make_toon_mat(Color("#3e5b2c"), 0.0)
	var wood_mat := ToonFactory.make_toon_mat(Color("#b07240"), 0.03)
	var wood_dark := ToonFactory.make_toon_mat(Color("#7a4a24"), 0.03)

	# 1. 바닥: 도로 → 크림 석재 광장 + 테라코타 줄눈 격자 + 중앙 따뜻한 석재(비둘기 먹이 구역)
	_box(root, Vector3(150, 0.4, 130), road_mat, Vector3(0, -0.25, -16))
	_box(root, Vector3(46, 0.14, 42), stone_mat, Vector3(0, 0.01, -6))
	_box(root, Vector3(21.5, 0.15, 14.5), stone_warm, Vector3(0, 0.015, -3.0))
	for lx in [-16.5, -11.0, -5.5, 5.5, 11.0, 16.5]:
		_box(root, Vector3(0.32, 0.16, 40.0), terra_mat, Vector3(lx, 0.02, -6))
	for lz in [7.0, 1.0, -5.0, -11.0, -17.0]:
		_box(root, Vector3(44.0, 0.16, 0.32), terra_mat, Vector3(0, 0.021, lz))
	# 벤치 쪽에서 구청으로 모이는 V자 대각 줄눈 (원화의 원근 유도선)
	for side in [-1.0, 1.0]:
		_box(root, Vector3(0.5, 0.165, 24.0), terra_mat, Vector3(side * 8.0, 0.022, -2.0), Vector3(0, side * -16.0, 0))

	# 2. 플레이어 앞 1인칭 벤치 (타이틀 벤치 밑 로우 앵글 시야 확보 — 위치 유지)
	var bench_root := Node3D.new()
	bench_root.position = Vector3(0, 0, 8.8)
	root.add_child(bench_root)
	_box(bench_root, Vector3(7.6, 0.14, 0.78), wood_mat, Vector3(0, 0.64, 0.0))
	_box(bench_root, Vector3(7.6, 0.10, 0.22), wood_dark, Vector3(0, 0.50, 0.22))
	for bx in [-3.1, 3.1]:
		_box(bench_root, Vector3(0.24, 0.70, 0.65), wood_dark, Vector3(bx, 0.35, 0.0))
	var thermos_mat := ToonFactory.make_toon_mat(Color("#ff595e"), 0.025)
	_cyl(bench_root, 0.13, 0.13, 0.44, thermos_mat, Vector3(2.3, 0.90, -0.05))
	refs["bench_root"] = bench_root

	# 3. 랜드마크 1 — 구트럴파크 중앙 광장 원형 단상 (1차 시위 돌파 시 황금 비둘기 동상)
	var statue_spot := Node3D.new()
	statue_spot.name = "Landmark_plaza_statue"
	statue_spot.position = Vector3(0.0, 0.0, -13.6)
	root.add_child(statue_spot)
	_cyl(statue_spot, 2.0, 2.3, 0.5, curb_mat, Vector3(0, 0.25, 0))
	_cyl(statue_spot, 1.6, 1.6, 0.06, terra_mat, Vector3(0, 0.52, 0))
	_add_sign(statue_spot, "구트럴파크 중앙 광장", Vector3(0, 1.35, 0), Color("#ffffff"), 34)
	refs["plaza_statue"] = statue_spot

	# 4. 좌측: 일렬 석재 화단 + 가로수 + 광장 쪽을 보는 벤치 + 주차장
	for i in 5:
		var z: float = 4.0 - float(i) * 4.6
		var bed := _box(root, Vector3(3.2, 0.55, 3.8), curb_mat, Vector3(-14.2, 0.27, z))
		bed.name = "LeftPlanter%d" % i
		_box(root, Vector3(2.9, 0.08, 3.5), grass_mat, Vector3(-14.2, 0.58, z))
		_park_tree(root, Vector3(-14.2, 0.55, z))
		if i < 4:
			_park_bench(root, Vector3(-11.6, 0.0, z - 2.3), 90.0)
	for i in 3:
		_park_car(root, Vector3(-22.5, 0.0, 3.0 - float(i) * 4.2), [Color("#f1f1f1"), Color("#6c7a89"), Color("#c9d6df")][i])

	# 5. 우측: 곡선 계단식 잔디 스탠드 = 랜드마크 3 '구포 버스킹 광장' + 가로등
	var stand := Node3D.new()
	stand.name = "Landmark_hongdae_stage"
	stand.position = Vector3(21.5, 0.0, -4.0)
	root.add_child(stand)
	var riser_mat := ToonFactory.make_toon_mat(Color("#67625b"), 0.02)
	for step in 4:
		var r: float = 6.2 + float(step) * 1.45
		var h: float = 0.42 * float(step + 1)
		var segs: int = 14
		for s in segs:
			var a: float = deg_to_rad(118.0 + 124.0 * (float(s) + 0.5) / float(segs))
			var seg_len: float = r * deg_to_rad(124.0) / float(segs) + 0.08
			var pos := Vector3(cos(a) * r, h * 0.5, sin(a) * r)
			var rot := Vector3(0, -rad_to_deg(a) + 90.0, 0)
			_box(stand, Vector3(seg_len, h, 1.5), riser_mat, pos, rot)
			_box(stand, Vector3(seg_len, 0.06, 1.2), grass_mat, pos + Vector3(0, h * 0.5 + 0.03, 0) + Vector3(cos(a), 0, sin(a)) * 0.12, rot)
	_add_sign(stand, "구포 버스킹 광장", Vector3(-4.2, 3.4, 0), Color("#ffffff"), 40)
	refs["hongdae_stage"] = stand
	for i in 4:
		_park_bench(root, Vector3(12.4, 0.0, 3.2 - float(i) * 4.4), -90.0)
		_park_lamp(root, Vector3(11.2, 0.0, 5.4 - float(i) * 4.4))
	for tz in [4.5, -12.5]:
		_park_tree(root, Vector3(16.5, 0.0, tz))

	# 6. 랜드마크 2·4·5 — 광장 바깥 원경 점포 (모이동 소금빵집 · 은빛강 라면집 · 구포역 9번출구)
	var bakery := _build_building(root, "Landmark_yeonnam_bakery", Vector3(-21.0, 0.0, -13.5), Vector3(0, 24, 0),
		Vector3(7.0, 5.0, 6.0), Color("#f6d39c"), Color("#d65a31"), "모이동 소금빵집")
	_box(bakery, Vector3(6.4, 0.25, 1.8), ToonFactory.make_toon_mat(Color("#e63946"), 0.03), Vector3(0, 2.6, 3.5), Vector3(16, 0, 0))
	refs["yeonnam_bakery"] = bakery
	var ramen := _build_building(root, "Landmark_hanriver_ramen", Vector3(-27.0, 0.0, -24.0), Vector3(0, 18, 0),
		Vector3(7.6, 5.0, 6.2), Color("#e0fbfc"), Color("#2ec4b6"), "은빛강 라면집")
	_cyl(ramen, 1.1, 0.85, 1.7, ToonFactory.make_toon_mat(Color("#ff595e"), 0.04), Vector3(0, 6.0, 0))
	refs["hanriver_ramen"] = ramen
	var exit9 := Node3D.new()
	exit9.name = "HongdaeExit3"
	exit9.position = Vector3(27.0, 0.0, -22.0)
	exit9.rotation_degrees = Vector3(0, -20, 0)
	root.add_child(exit9)
	_box(exit9, Vector3(7.0, 3.2, 4.6), ToonFactory.make_toon_mat(Color("#4f696a"), 0.03), Vector3(0, 1.6, 0))
	_box(exit9, Vector3(7.6, 0.7, 5.2), ToonFactory.make_toon_mat(Color("#205333"), 0.04), Vector3(0, 3.5, 0))
	_add_sign(exit9, "구포역 9번 출구", Vector3(0, 4.8, 0), Color("#ffffff"), 46)
	refs["hongdae_exit"] = exit9

	# 7. 정면: 구포구청 신청사 (랜드마크 9 — 최종 결전)
	refs["mapo_office"] = _build_gupo_office(root, Vector3(0.0, 0.0, -24.0))

	# 8. 원경: 파스텔 한울시 스카이라인 + 산 능선 + 은빛강 아치교 + 모노레일
	var sky_cols: Array[Color] = [Color("#5f676f"), Color("#6d675e"), Color("#5b666a"), Color("#686b6f"), Color("#636c65")]
	var xs: Array[float] = [-62.0, -52.0, -43.0, -34.0, 34.0, 43.0, 52.0, 62.0, -24.0, 24.0]
	for i in xs.size():
		var h: float = 9.0 + float((i * 7) % 13) * 1.3
		var bmat := ToonFactory.make_toon_mat(sky_cols[i % sky_cols.size()], 0.03)
		var bz: float = -58.0 - float(i % 3) * 8.0
		_box(root, Vector3(7.5, h, 7.0), bmat, Vector3(xs[i], h * 0.5, bz))
		for wy in range(2, int(h) - 1, 3):
			_box(root, Vector3(5.6, 0.35, 0.1), ToonFactory.make_toon_mat(Color("#4a5560"), 0.0), Vector3(xs[i], float(wy), bz + 3.55))
	var hill_mat := ToonFactory.make_toon_mat(Color("#49574e"), 0.0)
	for hx in [-70.0, -30.0, 15.0, 60.0]:
		var hill := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 28.0
		sm.height = 22.0
		hill.mesh = sm
		hill.material_override = hill_mat
		hill.position = Vector3(hx, -4.0, -88.0)
		hill.scale = Vector3(1.4, 1.0, 0.6)
		root.add_child(hill)
	# 은빛강 아치교 (우측 원경)
	var bridge_mat := ToonFactory.make_toon_mat(Color("#737475"), 0.02)
	_box(root, Vector3(26.0, 0.8, 2.0), bridge_mat, Vector3(34.0, 6.0, -60.0))
	for k in 13:
		var t: float = float(k) / 12.0
		var ang: float = lerpf(0.0, PI, t)
		_box(root, Vector3(2.3, 0.5, 0.6), bridge_mat, Vector3(34.0 - cos(ang) * 11.0, 6.0 + sin(ang) * 6.0, -60.0), Vector3(0, 0, rad_to_deg(PI * 0.5 - ang)))
	# 모노레일 (좌측 원경)
	var mono_mat := ToonFactory.make_toon_mat(Color("#6e7174"), 0.02)
	_box(root, Vector3(40.0, 0.6, 1.0), mono_mat, Vector3(-38.0, 9.0, -34.0))
	for mx in [-54.0, -44.0, -34.0, -24.0]:
		_box(root, Vector3(0.7, 9.0, 0.7), mono_mat, Vector3(mx, 4.5, -34.0))
	_box(root, Vector3(9.0, 1.6, 1.6), ToonFactory.make_toon_mat(Color("#3a5f50"), 0.03), Vector3(-30.0, 10.0, -34.0))
	return refs

## 구포구청 신청사: 저층 포디움(옥상 테라스 1·2단) + 좌우 날개동 + 수직 루버 타워(3·4단 옥상) + 현관 캐노피 엠블럼
static func _build_gupo_office(root: Node3D, pos: Vector3) -> Node3D:
	var office := Node3D.new()
	office.name = "Landmark_mapo_office"
	office.position = pos
	root.add_child(office)
	var cream := ToonFactory.make_toon_mat(Color("#6e6c67"), 0.04)
	var beige := ToonFactory.make_toon_mat(Color("#685f52"), 0.04)
	var glass := ToonFactory.make_toon_mat(Color("#253a50"), 0.02)
	var glass_dark := ToonFactory.make_toon_mat(Color("#112335"), 0.02)
	var louver := ToonFactory.make_toon_mat(Color("#6a6d71"), 0.0)
	var rail := ToonFactory.make_toon_mat(Color("#50616c"), 0.0)
	var shrub := ToonFactory.make_toon_mat(Color("#284922"), 0.0)
	var plinth := ToonFactory.make_toon_mat(Color("#615d56"), 0.02)
	_box(office, Vector3(40.0, 0.5, 14.0), plinth, Vector3(0, 0.25, 0))
	# 1단: 저층 포디움 (가로 띠 창)
	_box(office, Vector3(26.0, 5.6, 10.0), cream, Vector3(0, 3.3, 0))
	for wy in [2.2, 4.4]:
		_box(office, Vector3(24.0, 1.2, 0.12), glass, Vector3(0, wy, 5.02))
	_box(office, Vector3(26.4, 0.9, 0.12), rail, Vector3(0, 6.55, 5.0))
	# 2단: 셋백 블록 + 유리 난간
	_box(office, Vector3(20.0, 2.6, 7.0), cream, Vector3(0, 7.4, -1.0))
	_box(office, Vector3(18.0, 1.0, 0.12), glass, Vector3(0, 7.5, 2.53))
	_box(office, Vector3(20.4, 0.8, 0.12), rail, Vector3(0, 9.1, 2.5))
	# 좌우 날개동 (원화의 베이지 박스동)
	for side in [-1.0, 1.0]:
		_box(office, Vector3(8.0, 8.6, 10.0), beige, Vector3(side * 17.0, 4.8, 0.5))
		_box(office, Vector3(3.2, 3.2, 0.12), glass_dark, Vector3(side * 17.0 + side * 1.4, 5.8, 5.52))
		_box(office, Vector3(8.4, 0.7, 0.12), rail, Vector3(side * 17.0, 9.45, 5.5))
	# 3·4단: 수직 루버 타워 + 중앙 유리 커튼월 + 태양광 패널
	var tower_h: float = 13.0
	_box(office, Vector3(15.0, tower_h, 7.0), glass, Vector3(0, 8.7 + tower_h * 0.5, -2.0))
	_box(office, Vector3(4.2, tower_h - 1.0, 0.14), glass_dark, Vector3(0, 8.7 + tower_h * 0.5, 1.55))
	var n_louver: int = 18
	for k in n_louver:
		var lx: float = -7.2 + 14.4 * float(k) / float(n_louver - 1)
		if absf(lx) < 2.3:
			continue
		_box(office, Vector3(0.22, tower_h, 0.42), louver, Vector3(lx, 8.7 + tower_h * 0.5, 1.6))
	_box(office, Vector3(15.6, 0.7, 7.6), louver, Vector3(0, 8.7 + tower_h + 0.35, -2.0))
	_box(office, Vector3(15.8, 0.8, 0.12), rail, Vector3(0, 8.7 + tower_h + 1.1, 1.75))
	var panel := ToonFactory.make_toon_mat(Color("#2f4d7a"), 0.0)
	for px in [-4.5, 0.0, 4.5]:
		_box(office, Vector3(3.6, 0.15, 2.4), panel, Vector3(px, 8.7 + tower_h + 1.0, -2.6), Vector3(-18, 0, 0))
	# 현관 캐노피 + 구포구 날개-태양 엠블럼 (park_emblem_crest.glb 있으면 교체)
	_box(office, Vector3(7.0, 0.35, 2.8), louver, Vector3(0, 3.4, 6.3))
	for cx in [-3.1, 3.1]:
		_cyl(office, 0.13, 0.13, 3.3, louver, Vector3(cx, 1.65, 7.4))
	_box(office, Vector3(4.2, 2.8, 0.1), glass_dark, Vector3(0, 1.6, 5.06))
	var crest: Node3D = ToonFactory.try_load_custom_glb("park/park_emblem_crest", 2.2, 0.0)
	if crest == null:
		crest = Node3D.new()
		var disk := _cyl(crest, 1.05, 1.05, 0.12, ToonFactory.make_toon_mat(Color("#ffffff"), 0.02), Vector3.ZERO)
		disk.rotation_degrees = Vector3(90, 0, 0)
		var sun := _cyl(crest, 0.5, 0.5, 0.14, ToonFactory.make_toon_mat(Color("#f39c35"), 0.0), Vector3(0, -0.1, 0.03))
		sun.rotation_degrees = Vector3(90, 0, 0)
		for side in [-1.0, 1.0]:
			_box(crest, Vector3(0.9, 0.22, 0.1), ToonFactory.make_toon_mat(Color("#3aa067"), 0.0), Vector3(side * 0.45, 0.25, 0.08), Vector3(0, 0, side * 28.0))
	crest.name = "EmblemCrest"
	crest.position = Vector3(0, 4.7, 5.12)
	office.add_child(crest)
	# 정면 관목 화단
	for sx in [-9.0, -5.5, 5.5, 9.0]:
		_box(office, Vector3(2.8, 0.5, 1.2), plinth, Vector3(sx, 0.75, 6.4))
		var b := _box(office, Vector3(2.4, 0.6, 0.9), shrub, Vector3(sx, 1.25, 6.4))
		b.name = "Shrub"
	var off_sign := _add_sign(office, "구포구청", Vector3(0, 8.7 + tower_h + 3.2, 0), Color("#ffffff"), 72)
	off_sign.name = "MainSign"
	return office

## ── park_*.glb 자동 교체 훅 (ADR-022): 파일이 있으면 그 모델, 없으면 절차적 소품 ──
static func _park_tree(parent: Node3D, pos: Vector3) -> void:
	var custom: Node3D = ToonFactory.try_load_custom_glb("park/park_tree_round", 5.2, 0.02)
	if custom != null:
		custom.position = pos
		parent.add_child(custom)
		return
	_build_tree(parent, pos)

static func _park_bench(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var b: Node3D = ToonFactory.try_load_custom_glb("park/park_bench", 0.9, 0.02)
	if b == null:
		b = Node3D.new()
		var wood := ToonFactory.make_toon_mat(Color("#a8683a"), 0.03)
		var metal := ToonFactory.make_toon_mat(Color("#3b3d44"), 0.02)
		_box(b, Vector3(1.9, 0.1, 0.55), wood, Vector3(0, 0.46, 0))
		_box(b, Vector3(1.9, 0.42, 0.08), wood, Vector3(0, 0.75, -0.26))
		for x in [-0.8, 0.8]:
			_box(b, Vector3(0.08, 0.46, 0.5), metal, Vector3(x, 0.23, 0))
	b.position = pos
	b.rotation_degrees = Vector3(0, yaw, 0)
	parent.add_child(b)

static func _park_lamp(parent: Node3D, pos: Vector3) -> void:
	var l: Node3D = ToonFactory.try_load_custom_glb("park/park_lamppost", 4.2, 0.02)
	if l == null:
		l = Node3D.new()
		var metal := ToonFactory.make_toon_mat(Color("#2e3138"), 0.02)
		_cyl(l, 0.07, 0.1, 4.0, metal, Vector3(0, 2.0, 0))
		_box(l, Vector3(0.6, 0.07, 0.07), metal, Vector3(0, 3.7, 0))
		_box(l, Vector3(0.32, 0.42, 0.32), ToonFactory.make_toon_mat(Color("#fff1c1"), 0.0), Vector3(0, 4.2, 0))
	l.position = pos
	parent.add_child(l)

static func _park_car(parent: Node3D, pos: Vector3, col: Color) -> void:
	var c: Node3D = ToonFactory.try_load_custom_glb("park/park_car_compact", 1.5, 0.02)
	if c == null:
		c = Node3D.new()
		_box(c, Vector3(1.8, 0.7, 3.8), ToonFactory.make_toon_mat(col, 0.03), Vector3(0, 0.6, 0))
		_box(c, Vector3(1.6, 0.6, 2.0), ToonFactory.make_toon_mat(Color("#9fc3dd"), 0.02), Vector3(0, 1.2, -0.2))
		for wx in [-0.85, 0.85]:
			for wz in [-1.2, 1.2]:
				var w := _cyl(c, 0.32, 0.32, 0.22, ToonFactory.make_toon_mat(Color("#1f2229"), 0.0), Vector3(wx, 0.32, wz))
				w.rotation_degrees = Vector3(0, 0, 90)
	c.position = pos
	parent.add_child(c)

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

static func build_fp_hand_rig() -> Dictionary:
	var rig := Node3D.new()
	rig.name = "FirstPersonHandRig"
	rig.position = Vector3(0.68, -0.52, -1.05)

	var fingers := _player_arm(1)
	var arm := fingers.model
	# Extend only the proximal sleeve in the throwing instance. The imported
	# hand, wrist weights, phone and parcel rigs stay untouched.
	for sleeve: MeshInstance3D in arm.find_children("*", "MeshInstance3D", true, false):
		var arrays := sleeve.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var v := vertices[i]
			var amount := smoothstep(.29,.54,v.x-v.z)
			vertices[i] += Vector3(.67,-.11,-.18)*amount
		arrays[Mesh.ARRAY_VERTEX] = vertices
		var extended := ArrayMesh.new()
		extended.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		extended.surface_set_material(0,sleeve.mesh.surface_get_material(0))
		sleeve.mesh = extended
	arm.basis = Basis(Vector3.BACK, -0.46) * Basis(Vector3.UP, -0.82)
	arm.position = -(arm.basis * Vector3(-0.25, 0, 0.14))
	rig.add_child(arm)

	var bait_mi := MeshInstance3D.new()
	bait_mi.name = "HeldBait"
	rig.add_child(bait_mi)

	return {"root": rig, "bait": bait_mi, "fingers": fingers}

## SB-01 v1.7: the left hand cradles the bread while the right hand pinches pieces off.
## Mirror of the right throwing arm (same sleeve extension, mirrored transform).
static func build_fp_left_hand_rig() -> Dictionary:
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
			vertices[i] += Vector3(-.67,-.11,-.18)*amount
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
			# 중앙 광장에 거대 황금 비둘기 동상 건립!
			_cyl(crown, 1.1, 1.4, 1.4, gold_mat, Vector3(0, 1.3, 0))
			var statue_bird := ToonFactory.build_bird_visual("king_chicken_pigeon", true, true)
			statue_bird.scale = Vector3.ONE * 1.9
			statue_bird.position = Vector3(0, 2.0, 0)
			statue_bird.rotation_degrees = Vector3(0, 180, 0)
			crown.add_child(statue_bird)
			_add_sign(crown, "구구단 황금 동상 & 무료 급식소", Vector3(0, 5.6, 0), Color("#ffd166"), 58)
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
			_add_sign(crown, "모이동 구구 소금빵 본점 (청년 반값!)", Vector3(0, 8.8, 0), Color("#ffd166"), 60)
		"hongdae_stage":
			var speaker_bird := ToonFactory.build_bird_visual("pigeon", true, true)
			speaker_bird.scale = Vector3.ONE * 1.8
			speaker_bird.position = Vector3(0, 5.8, 0)
			speaker_bird.rotation_degrees = Vector3(0, 180, 0)
			crown.add_child(speaker_bird)
			_add_sign(crown, "구포 구구 버스킹 광장 (월세 반값!)", Vector3(0, 9.2, 0), Color("#ffd166"), 60)
		"hanriver_ramen":
			_cyl(crown, 1.55, 1.25, 2.2, gold_mat, Vector3(0, 6.6, 0))
			_add_sign(crown, "은빛강 구구 무료 라면 보급소!", Vector3(0, 9.2, 0), Color("#ffd166"), 60)
		"hongdae_exit":
			var ex_bird := ToonFactory.build_bird_visual("pigeon", true, true)
			ex_bird.scale = Vector3.ONE * 1.5
			ex_bird.position = Vector3(0, 4.1, 0)
			ex_bird.rotation_degrees = Vector3(0, 180, 0)
			crown.add_child(ex_bird)
			_add_sign(crown, "구포역 구구 9번 출구!", Vector3(0, 6.8, 0), Color("#ffd166"), 58)
		"mapo_office":
			# 최종 엔딩: 구포구청 → 《구구구청》 (타워 옥상 황금 관 + 거대 구구황제 + 포디움 현수막 + 황금 엠블럼)
			_box(crown, Vector3(15.8, 1.4, 7.8), gold_mat, Vector3(0, 26.4, -2.0))
			var mega_bird := ToonFactory.build_bird_visual("king_chicken_pigeon", true, true)
			mega_bird.scale = Vector3.ONE * 3.4
			mega_bird.position = Vector3(0, 27.2, -1.5)
			mega_bird.rotation_degrees = Vector3(0, 180, 0)
			crown.add_child(mega_bird)
			_box(crown, Vector3(14.0, 2.0, 0.25), red_mat, Vector3(0, 6.9, 5.2))
			_cyl(crown, 1.2, 1.2, 0.14, gold_mat, Vector3(0, 4.7, 5.25)).rotation_degrees = Vector3(90, 0, 0)
			_add_sign(crown, "구구구청 (초대 구청장 김구구)", Vector3(0, 34.0, 0), Color("#ffd166"), 84)
			if refs.has("hongdae_exit"):
				var ex_node: Node3D = refs["hongdae_exit"]
				_add_sign(ex_node, "구구역 9번 출구!!", Vector3(0, 6.6, 0), Color("#ffd166"), 60)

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
## 김구구의 구포구 원룸 복도(302호) + 1인칭 탐험용 자취방 3D 디오라마 (Z = +80.0 영역)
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
	# ADR-028 rev. A: a real 3D laptop whose display is a live SubViewport (DeskLaptop).
	var laptop := DeskLaptop.new()
	laptop.name = "DeskLaptop"
	laptop.position = Vector3(1.05,1.03,-2.9)
	laptop.rotation_degrees.y = -7
	room.add_child(laptop)
	Props.shadow(laptop,Vector3(0,.004,0),Vector2(1.05,.74))
	var bag := Props.place(room,"food_bag",Vector3(2.62,1.03,-3.1),1.08,-18,Vector2(.86,.64))
	var chair := Props.place(room,"chair_jacket",Vector3(1.59,0,-1.66),1.77,142,Vector2(1.29,1.16))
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

	# ADR-028: tonight's ordered parcels wait as one real 3D box right of the laptop.
	var desk_box := Props.place(room,"parcel_box",Vector3(1.86,1.03,-2.62),.44,-24,Vector2(.5,.46))
	desk_box.visible = false
	var badge := Label3D.new()
	badge.font = preload("res://assets/fonts/BlackHanSans-Regular.ttf")
	badge.font_size = 64
	badge.pixel_size = .0034
	badge.outline_size = 28
	badge.modulate = Color.WHITE
	badge.outline_modulate = Color("#e03131")
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.no_depth_test = true
	badge.position = Vector3(.2,.66,.12)
	desk_box.add_child(badge)

	return {
		"root": room,
		"desk_box": desk_box,
		"desk_box_badge": badge,
		"desk_laptop": laptop,
		"desk_chair": chair,
		"desk_bag": bag,
		"desk_bed": bed,
		"desk_ramen": ramen_prop,
		"desk_calendar": cal_prop,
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

## 1인칭 양손에 들고 들어오는 3D 택배 상자 리깅 (카메라 자식 부착!)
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
