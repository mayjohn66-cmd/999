extends Node3D
class_name SwarmSim

## ============================================================================
## 🕊️ 1인칭 비둘기 군집(900마리) + 잔디밭 명당 + 🛵 배달 오토바이 + 👮 단속반 + 💨 한강 강풍
## ============================================================================

signal bread_impacted(world_pos: Vector3, hit_hotspot: Dictionary, caught_by_inspector: bool)

const MAX_PIGEONS: int = 900
const LAWN_X_MIN: float = -10.4
const LAWN_X_MAX: float = 10.4
const LAWN_Z_MIN: float = -9.6
const LAWN_Z_MAX: float = 3.8

var _mm_body: MultiMeshInstance3D
var _mm_head: MultiMeshInstance3D
var _mm_beak: MultiMeshInstance3D
var _mm_custom: MultiMeshInstance3D = null
var _custom_flap_mat: ShaderMaterial = null
var _use_custom_flock: bool = false

var _pos: PackedVector3Array = PackedVector3Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _phase: PackedFloat32Array = PackedFloat32Array()
var _scale_f: PackedFloat32Array = PackedFloat32Array()
var _active_count: int = 12

var _attract_point: Vector3 = Vector3(0, 0.2, -2.5)
var _attract_timer: float = 0.0
var _protest_march_timer: float = 0.0
var _time: float = 0.0

var _flying_breads: Array[Dictionary] = []
var _bread_crumbs: Array[Dictionary] = []
var _crumb_parent: Node3D
var _hotspot_parent: Node3D
var _hotspots: Array[Dictionary] = []

# === 🛵 돌발 스킬샷: 치킨 배달 오토바이 ===
var _scooter_node: Node3D
var _scooter_active: bool = false
var _scooter_dir: float = 1.0
var _scooter_cooldown: float = 5.5
var _scooter_z: float = -4.2

# === 👮 구청장 보스 방해: 마포구청 단속반 순찰 ===
var _inspector_node: Node3D
var _inspector_ring: MeshInstance3D
var _inspector_active: bool = false
var _inspector_phase: float = 0.0

# === 3D 조준 레티클 ===
var _reticle_root: Node3D
var _reticle_ring: MeshInstance3D
var _reticle_label: Label3D
var _reticle_mat_normal: StandardMaterial3D
var _reticle_mat_hit: StandardMaterial3D
var _reticle_mat_danger: StandardMaterial3D

func _ready() -> void:
	_crumb_parent = Node3D.new()
	_crumb_parent.name = "BreadEffects"
	add_child(_crumb_parent)

	_hotspot_parent = Node3D.new()
	_hotspot_parent.name = "LawnHotspots"
	add_child(_hotspot_parent)

	_init_multimesh_flock()
	_init_aim_reticle()
	_init_environmental_actors()
	respawn_day_hotspots()

	GameState.day_started.connect(_on_day_started)
	GameState.stage_changed.connect(_on_stage_changed)
	GameState.equipment_changed.connect(_sync_inspector_state)
	GameState.state_changed.connect(_sync_flock_size)
	GameState.feature_unlocked.connect(_on_feature_unlocked)
	GameState.intro_throw_completed.connect(_on_intro_throw_completed)
	_sync_flock_size()
	_sync_inspector_state()

func _on_intro_throw_completed() -> void:
	set_hotspots_visible(true)
	respawn_day_hotspots()
	_sync_flock_size()

func _init_multimesh_flock() -> void:
	_pos.resize(MAX_PIGEONS)
	_vel.resize(MAX_PIGEONS)
	_phase.resize(MAX_PIGEONS)
	_scale_f.resize(MAX_PIGEONS)

	# 🕊️ 커스텀 pigeon.glb가 있으면 900마리 군집 전체를 실제 로우폴리 카툰 비둘기 + GPU 파닥임 셰이더로 구동!
	var custom_data: Dictionary = ToonFactory.extract_custom_pigeon_mesh_data()
	if not custom_data.is_empty():
		var c_mesh: Mesh = custom_data["mesh"]
		var c_tex: Texture2D = custom_data["albedo_tex"]
		_custom_flap_mat = ToonFactory.create_pigeon_flap_material(c_tex, 0.016, true)
		_mm_custom = _create_mm(c_mesh, _custom_flap_mat, true)
		_use_custom_flock = true

		var tints: Array[Color] = [
			Color("#ffffff"), Color("#f2f6ff"), Color("#eef2f7"),
			Color("#e4ecf5"), Color("#fff8e8"), Color("#ffd97d"),
		]
		for i in range(MAX_PIGEONS):
			_pos[i] = Vector3(randf_range(LAWN_X_MIN, LAWN_X_MAX), 0.16, randf_range(LAWN_Z_MIN, LAWN_Z_MAX))
			_vel[i] = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
			_phase[i] = randf() * TAU
			_scale_f[i] = randf_range(0.68, 0.96)
			var c: Color = tints[5] if (i % 23 == 0) else tints[i % 5]
			_mm_custom.multimesh.set_instance_color(i, c)
		return

	var body_mesh := SphereMesh.new()
	body_mesh.radius = 0.24
	body_mesh.height = 0.44
	body_mesh.radial_segments = 8
	body_mesh.rings = 6

	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.14
	head_mesh.height = 0.28
	head_mesh.radial_segments = 8
	head_mesh.rings = 5

	var beak_mesh := CylinderMesh.new()
	beak_mesh.top_radius = 0.005
	beak_mesh.bottom_radius = 0.055
	beak_mesh.height = 0.16

	var body_mat := ToonFactory.make_toon_mat(Color.WHITE, 0.02).duplicate() as StandardMaterial3D
	body_mat.vertex_color_use_as_albedo = true
	var head_mat := ToonFactory.make_toon_mat(Color.WHITE, 0.015).duplicate() as StandardMaterial3D
	head_mat.vertex_color_use_as_albedo = true
	var beak_mat := ToonFactory.make_toon_mat(Color("#ff9f1c"), 0.01)

	_mm_body = _create_mm(body_mesh, body_mat, true)
	_mm_head = _create_mm(head_mesh, head_mat, true)
	_mm_beak = _create_mm(beak_mesh, beak_mat, false)

	var palette: Array[Color] = [
		Color("#8ec0e4"), Color("#9fb7c9"), Color("#7da5c4"),
		Color("#b0bec5"), Color("#c7d3dd"), Color("#ffd166"),
	]
	for i in range(MAX_PIGEONS):
		_pos[i] = Vector3(randf_range(LAWN_X_MIN, LAWN_X_MAX), 0.22, randf_range(LAWN_Z_MIN, LAWN_Z_MAX))
		_vel[i] = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
		_phase[i] = randf() * TAU
		_scale_f[i] = randf_range(0.85, 1.22)
		var c: Color = palette[5] if (i % 19 == 0) else palette[i % 5]
		_mm_body.multimesh.set_instance_color(i, c)
		_mm_head.multimesh.set_instance_color(i, c.lightened(0.08))

func _create_mm(mesh: Mesh, mat: Material, use_col: bool) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_col
	mm.mesh = mesh
	mm.instance_count = MAX_PIGEONS
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)
	return mmi

func _init_aim_reticle() -> void:
	_reticle_root = Node3D.new()
	add_child(_reticle_root)

	_reticle_mat_normal = StandardMaterial3D.new()
	_reticle_mat_normal.albedo_color = Color(1.0, 0.96, 0.72, 0.85)
	_reticle_mat_normal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reticle_mat_normal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_reticle_mat_hit = StandardMaterial3D.new()
	_reticle_mat_hit.albedo_color = Color(1.0, 0.82, 0.18, 0.96)
	_reticle_mat_hit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reticle_mat_hit.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_reticle_mat_danger = StandardMaterial3D.new()
	_reticle_mat_danger.albedo_color = Color(1.0, 0.25, 0.30, 0.96)
	_reticle_mat_danger.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reticle_mat_danger.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var torus := TorusMesh.new()
	torus.inner_radius = 1.05
	torus.outer_radius = 1.30
	torus.rings = 24
	torus.ring_segments = 8
	_reticle_ring = MeshInstance3D.new()
	_reticle_ring.mesh = torus
	_reticle_ring.material_override = _reticle_mat_normal
	_reticle_ring.position = Vector3(0, 0.24, 0)
	_reticle_root.add_child(_reticle_ring)

	_reticle_label = Label3D.new()
	_reticle_label.text = "🥐 클릭 투척!"
	_reticle_label.position = Vector3(0, 1.4, 0)
	_reticle_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_reticle_label.font_size = 44
	_reticle_label.outline_size = 12
	_reticle_label.pixel_size = 0.014
	ToonFactory.apply_kr_label3d(_reticle_label)
	_reticle_root.add_child(_reticle_label)

func _init_environmental_actors() -> void:
	# 🛵 배달 오토바이
	_scooter_node = DioramaBuilder.build_delivery_scooter_visual()
	_scooter_node.visible = false
	add_child(_scooter_node)
	var sc_lbl := Label3D.new()
	sc_lbl.text = "🛵 치킨 배달! (×6.0!!)"
	sc_lbl.position = Vector3(0, 2.55, 0)
	sc_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sc_lbl.font_size = 48
	sc_lbl.outline_size = 12
	sc_lbl.modulate = Color("#ffd166")
	sc_lbl.pixel_size = 0.014
	ToonFactory.apply_kr_label3d(sc_lbl)
	_scooter_node.add_child(sc_lbl)

	# 👮 마포구청 단속 공무원
	_inspector_node = DioramaBuilder.build_inspector_visual()
	_inspector_node.visible = false
	add_child(_inspector_node)

	var danger_mat := StandardMaterial3D.new()
	danger_mat.albedo_color = Color(1.0, 0.2, 0.25, 0.85)
	danger_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	danger_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var d_ring := TorusMesh.new()
	d_ring.inner_radius = 2.35
	d_ring.outer_radius = 2.65
	_inspector_ring = MeshInstance3D.new()
	_inspector_ring.mesh = d_ring
	_inspector_ring.material_override = danger_mat
	_inspector_ring.position = Vector3(0, 0.14, 0)
	_inspector_node.add_child(_inspector_ring)

	var in_lbl := Label3D.new()
	in_lbl.text = "👮 구청 단속반! (피하세요!)"
	in_lbl.position = Vector3(0, 3.05, 0)
	in_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	in_lbl.font_size = 46
	in_lbl.outline_size = 12
	in_lbl.modulate = Color("#ff595e")
	in_lbl.pixel_size = 0.014
	ToonFactory.apply_kr_label3d(in_lbl)
	_inspector_node.add_child(in_lbl)

func _sync_inspector_state() -> void:
	_inspector_active = GameState.is_inspector_active()
	if _inspector_node != null:
		_inspector_node.visible = _inspector_active

func _sync_flock_size() -> void:
	var p: float = maxf(1.0, GameState.pigeons)
	var log_v: float = log(p) / log(10.0)
	_active_count = clampi(int(round(10.0 + pow(log_v, 1.85) * 19.0)), 8, MAX_PIGEONS)

func _on_day_started(_day: int, _max_days: int) -> void:
	respawn_day_hotspots()
	_sync_inspector_state()

func _on_stage_changed(_stage_idx: int) -> void:
	respawn_day_hotspots()
	_sync_inspector_state()

func _on_feature_unlocked(key: String, _msg: String) -> void:
	if key == "fever":
		# 첫 빵 투척 직후 세 번째 명당(소금빵 시민)을 자연스럽게 추가!
		var used: Array[Vector3] = []
		for h in _hotspots:
			used.append(h["base_pos"])
		_spawn_hotspot_node(IncData.HOTSPOT_TYPES[2], _find_free_lawn_pos(used))

## ============================================================================
## 🎯 잔디밭 명당 스폰 & 판정
## ============================================================================
func set_hotspots_visible(flag: bool) -> void:
	if _hotspot_parent != null:
		_hotspot_parent.visible = flag

func respawn_day_hotspots() -> void:
	for h in _hotspots:
		var n: Node3D = h["node"]
		if is_instance_valid(n):
			n.queue_free()
	_hotspots.clear()

	# 1회차 1일차 첫 투척 전에는 딱 2개 핵심 명당(닭둘기·까치)만 깔끔하게 배치!
	if not GameState.is_unlocked("fever") and GameState.current_stage == 0 and GameState.current_day == 1:
		_spawn_hotspot_node(IncData.HOTSPOT_TYPES[0], Vector3(-3.0, 0.16, -2.6))
		_spawn_hotspot_node(IncData.HOTSPOT_TYPES[1], Vector3(3.4, 0.16, -4.2))
		return

	var count: int = GameState.get_hotspot_spawn_count()
	var used_positions: Array[Vector3] = []
	for i in range(count):
		var def: Dictionary = _pick_weighted_hotspot(i == 0 and not GameState.is_basic_banned())
		var pos: Vector3 = _find_free_lawn_pos(used_positions)
		used_positions.append(pos)
		_spawn_hotspot_node(def, pos)

func _pick_weighted_hotspot(guarantee_basic: bool) -> Dictionary:
	var ban_basic: bool = GameState.is_basic_banned()
	var whistle_on: bool = GameState.has_equip("pigeon_whistle")
	var allow_rat: bool = GameState.is_unlocked("scooter")
	var pool: Array[Dictionary] = []
	var total_w: int = 0
	for h in IncData.HOTSPOT_TYPES:
		if int(h["min_stage"]) > GameState.current_stage:
			continue
		if ban_basic and bool(h.get("basic", false)):
			continue
		if (guarantee_basic or not allow_rat) and str(h["id"]) == "golden_rat":
			continue
		var w: int = int(h["weight"])
		if whistle_on and str(h["id"]) == "golden_rat":
			w *= 2
		pool.append({"def": h, "w": w})
		total_w += w
	if pool.is_empty():
		return IncData.HOTSPOT_TYPES[2]
	var roll: int = randi() % maxi(1, total_w)
	var acc: int = 0
	for entry in pool:
		acc += int(entry["w"])
		if roll < acc:
			return entry["def"]
	return pool[0]["def"]

func _find_free_lawn_pos(existing: Array[Vector3]) -> Vector3:
	for _try in range(25):
		var cand := Vector3(randf_range(-9.5, 9.5), 0.16, randf_range(-8.4, 2.8))
		var ok: bool = true
		for e in existing:
			if cand.distance_to(e) < 3.8:
				ok = false
				break
		if ok:
			return cand
	return Vector3(randf_range(-8.5, 8.5), 0.16, randf_range(-7.5, 2.2))

func _spawn_hotspot_node(def: Dictionary, pos: Vector3) -> void:
	var node := Node3D.new()
	node.position = pos
	_hotspot_parent.add_child(node)

	var species: String = str(def["species"])
	var visual: Node3D
	if species == "citizen":
		visual = ToonFactory.build_citizen_visual()
		visual.scale = Vector3.ONE * 0.78
	elif species == "rat":
		visual = ToonFactory.build_rat_visual()
		visual.scale = Vector3.ONE * 1.45
	elif species == "cat":
		visual = ToonFactory.build_cat_visual()
		visual.scale = Vector3.ONE * 0.95
	else:
		visual = ToonFactory.build_bird_visual(species, false, false)
		visual.scale = Vector3.ONE * 1.25
	visual.rotation_degrees = Vector3(0, randf_range(-40, 40), 0)
	node.add_child(visual)

	var col: Color = def["color"]
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(col.r, col.g, col.b, 0.78)
	r_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	r_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var r_mesh := TorusMesh.new()
	var rad: float = float(def["radius"]) * 0.72
	r_mesh.inner_radius = rad - 0.18
	r_mesh.outer_radius = rad
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = r_mesh
	ring_mi.material_override = r_mat
	ring_mi.position = Vector3(0, 0.08, 0)
	node.add_child(ring_mi)

	var spot_lv: int = int(GameState.upgrade_levels.get("hotspot_luck", 0))
	var eff_mult: float = float(def["mult"]) * (1.0 + float(spot_lv) * 0.22)
	var lbl := Label3D.new()
	lbl.text = "%s %s\n×%.1f" % [str(def["icon"]), str(def["name"]), eff_mult]
	lbl.position = Vector3(0, 2.55 if species == "citizen" else 2.1, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 42
	lbl.outline_size = 11
	lbl.modulate = col.lightened(0.25)
	lbl.pixel_size = 0.013
	ToonFactory.apply_kr_label3d(lbl)
	node.add_child(lbl)

	_hotspots.append({
		"def": def, "node": node, "visual": visual, "ring": ring_mi,
		"base_pos": pos, "bob_offset": randf() * TAU,
	})

func is_near_inspector(world_pos: Vector3) -> bool:
	if not _inspector_active or _inspector_node == null:
		return false
	var d: float = Vector2(world_pos.x - _inspector_node.position.x, world_pos.z - _inspector_node.position.z).length()
	return d <= 2.65

func is_near_scooter(world_pos: Vector3) -> bool:
	if not _scooter_active or _scooter_node == null:
		return false
	var d: float = Vector2(world_pos.x - _scooter_node.position.x, world_pos.z - _scooter_node.position.z).length()
	return d <= 2.75

func get_hovered_hotspot(world_pos: Vector3) -> Dictionary:
	var r_mult: float = GameState.get_hotspot_radius_mult()
	var best: Dictionary = {}
	var best_d: float = 999.0
	for h in _hotspots:
		var n: Node3D = h["node"]
		if not is_instance_valid(n):
			continue
		var def: Dictionary = h["def"]
		var hit_r: float = float(def["radius"]) * r_mult
		var d: float = Vector2(world_pos.x - n.position.x, world_pos.z - n.position.z).length()
		if d <= hit_r and d < best_d:
			best_d = d
			best = h
	return best

func update_aim_reticle(world_pos: Vector3, visible_flag: bool) -> void:
	_reticle_root.visible = visible_flag
	if not visible_flag:
		return
	var clamped := Vector3(
		clampf(world_pos.x, LAWN_X_MIN, LAWN_X_MAX),
		0.16,
		clampf(world_pos.z, LAWN_Z_MIN, LAWN_Z_MAX)
	)
	_reticle_root.position = clamped
	# 바람 영향 미리보기 좌표
	var land_preview := Vector3(clampf(clamped.x + GameState.current_wind_x, LAWN_X_MIN, LAWN_X_MAX), 0.16, clamped.z)
	var r_scale: float = GameState.get_hotspot_radius_mult()

	if is_near_inspector(land_preview):
		_reticle_ring.material_override = _reticle_mat_danger
		_reticle_ring.scale = Vector3.ONE * 1.25
		_reticle_label.text = "⚠️ 단속반 위험! (압수 주의!)"
		_reticle_label.modulate = Color("#ff595e")
		return

	if is_near_scooter(land_preview):
		_reticle_ring.material_override = _reticle_mat_hit
		_reticle_ring.scale = Vector3.ONE * 1.4
		_reticle_label.text = "🛵 치킨 오토바이 락온!! (×6.0!)"
		_reticle_label.modulate = Color("#ffd166")
		return

	var hovered: Dictionary = get_hovered_hotspot(land_preview)
	if not hovered.is_empty():
		var def: Dictionary = hovered["def"]
		_reticle_ring.material_override = _reticle_mat_hit
		_reticle_ring.scale = Vector3.ONE * (1.28 * r_scale)
		_reticle_label.text = "🎯 %s 명중! (×%.1f)" % [str(def["name"]), float(def["mult"])]
		_reticle_label.modulate = Color("#ffd166")
	else:
		_reticle_ring.material_override = _reticle_mat_normal
		_reticle_ring.scale = Vector3.ONE * (0.95 * r_scale)
		if absf(GameState.current_wind_x) > 0.1:
			var arrow: String = "→" if GameState.current_wind_x > 0.0 else "←"
			_reticle_label.text = "💨 강풍 %s%.1fm 주의!" % [arrow, absf(GameState.current_wind_x)]
			_reticle_label.modulate = Color("#90e0ef")
		else:
			_reticle_label.text = "🥐 클릭 투척"
			_reticle_label.modulate = Color("#ffffff")

## ============================================================================
## 🥐 1인칭 빵 포물선 투척 (한강 강풍 커브 포함!)
## ============================================================================
func launch_bread_throw(target_pos: Vector3, start_pos: Vector3) -> void:
	var wind_x: float = GameState.current_wind_x
	var clamped := Vector3(
		clampf(target_pos.x + wind_x, LAWN_X_MIN, LAWN_X_MAX),
		0.22,
		clampf(target_pos.z, LAWN_Z_MIN, LAWN_Z_MAX)
	)
	var tier: Dictionary = IncData.BREAD_TIERS[clampi(GameState.bread_tier, 0, IncData.BREAD_TIERS.size() - 1)]
	var bread_col: Color = tier["color"]
	var b_size: float = float(tier["size"])
	var bread_cnt: int = mini(7, GameState.get_bread_count_per_throw())
	var b_mat := ToonFactory.make_toon_mat(bread_col, 0.025)

	for i in range(bread_cnt):
		var spread := Vector3.ZERO if i == 0 else Vector3(randf_range(-1.6, 1.6), 0.0, randf_range(-1.4, 1.4))
		var dst := clamped + spread
		dst.x = clampf(dst.x, LAWN_X_MIN, LAWN_X_MAX)
		dst.z = clampf(dst.z, LAWN_Z_MIN, LAWN_Z_MAX)

		var bm := BoxMesh.new()
		bm.size = Vector3(b_size, b_size * 0.55, b_size)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = b_mat
		mi.position = start_pos
		_crumb_parent.add_child(mi)

		_flying_breads.append({
			"node": mi, "start": start_pos, "end": dst, "t": 0.0,
			"dur": 0.34 + float(i) * 0.04, "arc_h": 3.4 + randf_range(0.2, 0.9),
			"is_primary": (i == 0),
		})

func play_protest_march() -> void:
	_protest_march_timer = 3.0
	_attract_point = Vector3(0.0, 1.5, -23.0)
	_attract_timer = 3.0
	Sfx.play_charge()

func _spawn_impact_burst(pos: Vector3, col: Color, count: int) -> void:
	var mat := ToonFactory.make_toon_mat(col, 0.01)
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	for _i in range(count):
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = mat
		mi.position = pos + Vector3(0, 0.3, 0)
		_crumb_parent.add_child(mi)
		_bread_crumbs.append({
			"node": mi,
			"vel": Vector3(randf_range(-4.5, 4.5), randf_range(3.0, 6.8), randf_range(-4.5, 4.5)),
			"life": 0.65,
		})

## ============================================================================
## 60fps 업데이트 (배달 오토바이 + 단속반 순찰 + 비행 빵 + 900마리 비둘기)
## ============================================================================
func _process(delta: float) -> void:
	_time += delta

	# 1. 🛵 배달 오토바이 돌발 등장 & 질주! (2일차 해금 이후 & 타이틀 종료 후에만!)
	if _scooter_active:
		_scooter_node.position.x += _scooter_dir * 6.2 * delta
		_scooter_node.position.y = 0.14 + absf(sin(_time * 18.0)) * 0.06
		if absf(_scooter_node.position.x) > 15.8:
			_scooter_active = false
			_scooter_node.visible = false
	elif not GameState.title_active and GameState.is_unlocked("scooter") and GameState.phase == GameState.Phase.THROWING:
		_scooter_cooldown -= delta
		if _scooter_cooldown <= 0.0:
			var meta_lv: int = GameState.get_meta_lv("meta_scooter_freq")
			_scooter_cooldown = maxf(4.5, randf_range(9.0, 13.5) - float(meta_lv) * 1.4)
			_scooter_active = true
			_scooter_dir = 1.0 if randf() < 0.5 else -1.0
			_scooter_z = randf_range(-6.8, -0.5)
			_scooter_node.position = Vector3(-14.8 * _scooter_dir, 0.14, _scooter_z)
			_scooter_node.rotation_degrees = Vector3(0, 0 if _scooter_dir > 0.0 else 180, 0)
			_scooter_node.visible = true
			Sfx.play_coo()

	# 2. 👮 마포구청 단속반 순찰!
	if _inspector_active and _inspector_node != null:
		_inspector_phase += delta * 1.15
		var ix: float = sin(_inspector_phase) * 7.8
		var iz: float = -3.2 + cos(_inspector_phase * 0.7) * 3.4
		_inspector_node.position = Vector3(ix, 0.14, iz)
		_inspector_node.rotation_degrees.y = rad_to_deg(atan2(cos(_inspector_phase), -sin(_inspector_phase * 0.7)))
		_inspector_ring.scale = Vector3.ONE * (1.0 + sin(_time * 7.0) * 0.06)

	# 3. 비행 중인 빵
	for i in range(_flying_breads.size() - 1, -1, -1):
		var fb: Dictionary = _flying_breads[i]
		var t: float = float(fb["t"]) + delta / float(fb["dur"])
		fb["t"] = t
		var node: MeshInstance3D = fb["node"]
		var s: Vector3 = fb["start"]
		var e: Vector3 = fb["end"]
		var arc_h: float = float(fb["arc_h"])
		if t >= 1.0:
			if is_instance_valid(node):
				node.queue_free()
			_flying_breads.remove_at(i)
			_on_bread_landed(e, bool(fb["is_primary"]))
		else:
			var p: Vector3 = s.lerp(e, t)
			p.y += sin(t * PI) * arc_h
			if is_instance_valid(node):
				node.position = p
				node.rotation_degrees += Vector3(420.0 * delta, 280.0 * delta, 180.0 * delta)

	# 4. 파편 파티클
	for i in range(_bread_crumbs.size() - 1, -1, -1):
		var c: Dictionary = _bread_crumbs[i]
		var life: float = float(c["life"]) - delta
		c["life"] = life
		var node: MeshInstance3D = c["node"]
		if life <= 0.0:
			if is_instance_valid(node):
				node.queue_free()
			_bread_crumbs.remove_at(i)
		elif is_instance_valid(node):
			var v: Vector3 = c["vel"]
			v.y -= 13.5 * delta
			c["vel"] = v
			node.position += v * delta
			node.scale = Vector3.ONE * clampf(life * 1.6, 0.05, 1.0)

	# 5. 명당 애니메이션
	for h in _hotspots:
		var n: Node3D = h["node"]
		var vis: Node3D = h["visual"]
		var ring: MeshInstance3D = h["ring"]
		if not is_instance_valid(n):
			continue
		var bo: float = float(h["bob_offset"])
		var base_p: Vector3 = h["base_pos"]
		var sid: String = str(h["def"]["id"])
		if sid == "golden_rat" or sid == "citizen":
			var spd: float = 1.4 if sid == "golden_rat" else 0.7
			n.position.x = clampf(base_p.x + sin(_time * spd + bo) * 1.8, -9.8, 9.8)
			n.position.z = clampf(base_p.z + cos(_time * spd * 0.8 + bo) * 0.9, -8.8, 3.0)
		vis.position.y = absf(sin(_time * 4.2 + bo)) * 0.22
		ring.scale = Vector3.ONE * (1.0 + sin(_time * 5.0 + bo) * 0.07)

	# 6. 900마리 비둘기 군집
	if _attract_timer > 0.0:
		_attract_timer = maxf(0.0, _attract_timer - delta)
	if _protest_march_timer > 0.0:
		_protest_march_timer = maxf(0.0, _protest_march_timer - delta)
	_update_flock(delta)

func _on_bread_landed(pos: Vector3, is_primary: bool) -> void:
	Sfx.play_bread_pop()
	_spawn_impact_burst(pos, Color("#ffd166"), 10 if is_primary else 5)
	if not is_primary:
		return

	_attract_point = pos
	_attract_timer = 2.6
	Sfx.play_coo()

	# 1) 단속반 압수 최우선 판정!
	if is_near_inspector(pos):
		Sfx.play_citizen_yelp()
		_spawn_impact_burst(pos, Color("#ff595e"), 18)
		bread_impacted.emit(pos, {}, true)
		return

	# 2) 🛵 치킨 배달 오토바이 명중 판정!
	if is_near_scooter(pos):
		Sfx.play_jackpot()
		_spawn_impact_burst(pos, Color("#ffd166"), 24)
		_scooter_active = false
		_scooter_node.visible = false
		bread_impacted.emit(pos, IncData.DELIVERY_SCOOTER_DEF, false)
		return

	# 3) 일반 잔디밭 명당 판정
	var hit_entry: Dictionary = get_hovered_hotspot(pos)
	var hit_def: Dictionary = {}
	if not hit_entry.is_empty():
		hit_def = hit_entry["def"]
		var hit_id: String = str(hit_def["id"])
		if hit_id == "citizen":
			Sfx.play_citizen_yelp()
		elif hit_id == "golden_rat":
			Sfx.play_jackpot()
		else:
			Sfx.play_absorb(2)
		_spawn_impact_burst(pos, hit_def["color"], 16)

		var old_node: Node3D = hit_entry["node"]
		if is_instance_valid(old_node):
			old_node.queue_free()
		_hotspots.erase(hit_entry)
		var used: Array[Vector3] = []
		for h in _hotspots:
			used.append(h["base_pos"])
		_spawn_hotspot_node(_pick_weighted_hotspot(false), _find_free_lawn_pos(used))

	bread_impacted.emit(pos, hit_def, false)

func _update_flock(delta: float) -> void:
	var show_flock: bool = not GameState.title_active and not GameState.intro_throw_pending
	if _use_custom_flock:
		_mm_custom.visible = show_flock
	else:
		_mm_body.visible = show_flock
		_mm_head.visible = show_flock
		_mm_beak.visible = show_flock
	if not show_flock:
		return

	var zero_xform := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0))
	var marching: bool = _protest_march_timer > 0.0

	# 🪽 상황에 따라 900마리 GPU 보행 스텝 & 날갯짓 강도 실시간 조절!
	if _use_custom_flock and _custom_flap_mat != null:
		var spd: float = 24.0 if marching else (18.5 if _attract_timer > 0.0 else 9.0)
		var amp: float = 0.34 if marching else (0.22 if _attract_timer > 0.0 else 0.06)
		var w_amt: float = 0.0 if marching else (1.35 if _attract_timer > 0.0 else 0.95)
		var w_spd: float = 14.0 if _attract_timer > 0.0 else 9.2
		_custom_flap_mat.set_shader_parameter("flap_speed", spd)
		_custom_flap_mat.set_shader_parameter("flap_amp", amp)
		_custom_flap_mat.set_shader_parameter("walk_amount", w_amt)
		_custom_flap_mat.set_shader_parameter("walk_speed", w_spd)
		var out_p: Material = _custom_flap_mat.next_pass
		if out_p is ShaderMaterial:
			var om: ShaderMaterial = out_p as ShaderMaterial
			om.set_shader_parameter("flap_speed", spd)
			om.set_shader_parameter("flap_amp", amp)
			om.set_shader_parameter("walk_amount", w_amt)
			om.set_shader_parameter("walk_speed", w_spd)

	for i in range(MAX_PIGEONS):
		if i >= _active_count:
			if _use_custom_flock:
				_mm_custom.multimesh.set_instance_transform(i, zero_xform)
			else:
				_mm_body.multimesh.set_instance_transform(i, zero_xform)
				_mm_head.multimesh.set_instance_transform(i, zero_xform)
				_mm_beak.multimesh.set_instance_transform(i, zero_xform)
			continue

		var p: Vector3 = _pos[i]
		var v: Vector3 = _vel[i]
		var ph: float = _phase[i]
		var sc: float = _scale_f[i]

		var target: Vector3
		if marching:
			var angle: float = ph + _time * 1.2
			target = Vector3(cos(angle) * 7.5, 1.5 + sin(angle * 2.0) * 1.8, -22.5 + sin(angle) * 3.0)
		elif _attract_timer > 0.0:
			var ring_r: float = 0.6 + fmod(ph * 1.7, 3.2)
			target = _attract_point + Vector3(cos(ph * 3.0) * ring_r, 0.16, sin(ph * 3.0) * ring_r)
		else:
			target = Vector3(sin(_time * 0.45 + ph) * 9.2, 0.16, -3.0 + cos(_time * 0.38 + ph * 1.3) * 5.6)

		var dir: Vector3 = target - p
		var dist: float = dir.length()
		var speed: float = 12.5 if marching else (8.8 if _attract_timer > 0.0 else 2.6)
		if dist > 0.25:
			v = v.lerp(dir.normalized() * speed, clampf(delta * 4.5, 0.0, 1.0))
		else:
			v = v.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))

		p += v * delta
		if not marching:
			p.x = clampf(p.x, LAWN_X_MIN - 2.0, LAWN_X_MAX + 2.0)
			p.z = clampf(p.z, LAWN_Z_MIN - 4.0, LAWN_Z_MAX + 1.2)
			if _use_custom_flock:
				# 실제 3D 비둘기는 발이 땅에 닿아 교차 보행하므로 빵 돌진 시에만 살짝 통통!
				var hop_h: float = 0.12 if _attract_timer > 0.0 else 0.0
				p.y = 0.15 + absf(sin(_time * 10.5 + ph)) * hop_h
			else:
				p.y = 0.22 + absf(sin(_time * (10.5 if _attract_timer > 0.0 else 5.8) + ph)) * 0.20
		else:
			p.y = maxf(0.4, p.y + sin(_time * 14.0 + ph) * 0.14)

		_pos[i] = p
		_vel[i] = v

		if _use_custom_flock:
			# aligned pigeon.glb는 -Z가 부리 정면이므로 atan2(-v.x, -v.z)!
			var yaw_c: float = atan2(-v.x, -v.z) if v.length_squared() > 0.04 else ph
			var hop_tilt: float = sin(_time * 10.0 + ph) * (0.14 if _attract_timer > 0.0 else 0.06)
			var b_c: Basis = Basis(Vector3.UP, yaw_c) * Basis(Vector3.RIGHT, hop_tilt)
			b_c = b_c.scaled(Vector3.ONE * sc)
			_mm_custom.multimesh.set_instance_transform(i, Transform3D(b_c, p))
		else:
			var yaw: float = atan2(v.x, v.z) if v.length_squared() > 0.04 else ph
			var basis: Basis = Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc)
			var fwd: Vector3 = basis.z.normalized()

			_mm_body.multimesh.set_instance_transform(i, Transform3D(basis, p))
			_mm_head.multimesh.set_instance_transform(i, Transform3D(basis, p + Vector3(0, 0.22 * sc, 0) + fwd * (0.18 * sc)))
			var beak_basis: Basis = basis * Basis(Vector3.RIGHT, PI * 0.5)
			_mm_beak.multimesh.set_instance_transform(i, Transform3D(beak_basis, p + Vector3(0, 0.20 * sc, 0) + fwd * (0.33 * sc)))
