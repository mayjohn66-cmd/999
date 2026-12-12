extends RefCounted
class_name ToonFactory

## ============================================================================
## C 스타일 로우폴리 3D + 굵은 검정 카툰 외곽선(Inverted-Hull) 빌더
## 외부 3D 모델 파일 없이도 귀엽고 찰진 카툰 도시 새와 소품을 즉시 생성합니다!
## ============================================================================

const OUTLINE_COLOR := Color("#1e1e24")
const CUSTOM_MODEL_DIR := "res://assets/models/"
static var _cached_kr_font: SystemFont = null
static var _mat_cache: Dictionary = {}
static var _outline_pass_cache: Dictionary = {}
static var _pigeon_flap_shader: Shader = null
static var _pigeon_outline_shader: Shader = null

## 🪽 900마리 60fps 대응 GPU 버텍스 보행(왼발·오른발 교차 스텝 + 뒤뚱거림 + 머리 까딱임 + 날개 파닥임) 셰이더!
static func create_pigeon_flap_material(albedo_tex: Texture2D, outline_grow: float = 0.015, use_instance_tint: bool = false) -> ShaderMaterial:
	if _pigeon_flap_shader == null:
		_pigeon_flap_shader = Shader.new()
		_pigeon_flap_shader.code = """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform sampler2D albedo_tex : source_color;
uniform float flap_speed = 11.0;
uniform float flap_amp = 0.12;
uniform float walk_speed = 9.5;
uniform float walk_amount = 1.0;
uniform float head_bob_amp = 0.065;
uniform float use_instance_tint = 0.0;

varying vec3 v_inst_color;

void vertex() {
	float phase = float(INSTANCE_ID) * 1.73205;
	float tf = TIME * flap_speed + phase;
	float tw = TIME * walk_speed + phase;

	// 1) 왼발 / 오른발 교차 걷기 스텝! (Y < 0.21 분홍 발·다리 영역 분리)
	float foot_mask = (1.0 - smoothstep(0.12, 0.21, VERTEX.y)) * smoothstep(0.015, 0.06, abs(VERTEX.x));
	float side = sign(VERTEX.x);
	float leg_phase = tw + (side > 0.0 ? 3.14159 : 0.0);
	float stride_z = sin(leg_phase) * 0.14 * walk_amount * foot_mask;
	float lift_y = max(0.0, cos(leg_phase)) * 0.085 * walk_amount * foot_mask;
	VERTEX.z += stride_z;
	VERTEX.y += lift_y;

	// 2) 걸을 때 몸통 뒤뚱뒤뚱 좌우 흔들림 + 가벼운 상하 바운스!
	float body_mask = smoothstep(0.18, 0.30, VERTEX.y);
	float waddle = sin(tw) * 0.075 * walk_amount * body_mask;
	float cw = cos(waddle);
	float sw = sin(waddle);
	vec2 rx = vec2(VERTEX.x * cw - (VERTEX.y - 0.22) * sw, VERTEX.x * sw + (VERTEX.y - 0.22) * cw + 0.22);
	VERTEX.x = mix(VERTEX.x, rx.x, body_mask);
	VERTEX.y = mix(VERTEX.y, rx.y, body_mask) + abs(sin(tw)) * 0.032 * walk_amount * body_mask;

	// 3) 좌우 날개 파닥파닥! (양옆 X 바깥쪽 + 몸통 중간 Y 영역)
	float wing_x = smoothstep(0.14, 0.34, abs(VERTEX.x));
	float wing_y = smoothstep(0.18, 0.34, VERTEX.y) * (1.0 - smoothstep(0.58, 0.76, VERTEX.y));
	float wing_mask = wing_x * wing_y;
	float flap = sin(tf) * flap_amp * wing_mask;
	VERTEX.y += flap;
	VERTEX.x += sign(VERTEX.x) * max(0.0, flap) * 0.45;

	// 4) 서울 비둘기 특유의 걸음 박자(2배) 머리 까딱까딱 워킹!
	float head_mask = smoothstep(0.64, 0.80, VERTEX.y);
	VERTEX.z -= sin(tw * 2.0) * head_bob_amp * max(0.25, walk_amount) * head_mask;

	v_inst_color = COLOR.rgb;
}

void fragment() {
	vec3 tex = texture(albedo_tex, UV).rgb;
	vec3 tint = mix(vec3(1.0), v_inst_color, use_instance_tint);
	ALBEDO = tex * tint;
	ROUGHNESS = 0.92;
}
"""
	if _pigeon_outline_shader == null:
		_pigeon_outline_shader = Shader.new()
		_pigeon_outline_shader.code = """
shader_type spatial;
render_mode cull_front, unshaded;

uniform float flap_speed = 11.0;
uniform float flap_amp = 0.12;
uniform float walk_speed = 9.5;
uniform float walk_amount = 1.0;
uniform float head_bob_amp = 0.065;
uniform float outline_grow = 0.015;

void vertex() {
	float phase = float(INSTANCE_ID) * 1.73205;
	float tf = TIME * flap_speed + phase;
	float tw = TIME * walk_speed + phase;

	float foot_mask = (1.0 - smoothstep(0.12, 0.21, VERTEX.y)) * smoothstep(0.015, 0.06, abs(VERTEX.x));
	float side = sign(VERTEX.x);
	float leg_phase = tw + (side > 0.0 ? 3.14159 : 0.0);
	VERTEX.z += sin(leg_phase) * 0.14 * walk_amount * foot_mask;
	VERTEX.y += max(0.0, cos(leg_phase)) * 0.085 * walk_amount * foot_mask;

	float body_mask = smoothstep(0.18, 0.30, VERTEX.y);
	float waddle = sin(tw) * 0.075 * walk_amount * body_mask;
	float cw = cos(waddle);
	float sw = sin(waddle);
	vec2 rx = vec2(VERTEX.x * cw - (VERTEX.y - 0.22) * sw, VERTEX.x * sw + (VERTEX.y - 0.22) * cw + 0.22);
	VERTEX.x = mix(VERTEX.x, rx.x, body_mask);
	VERTEX.y = mix(VERTEX.y, rx.y, body_mask) + abs(sin(tw)) * 0.032 * walk_amount * body_mask;

	float wing_x = smoothstep(0.14, 0.34, abs(VERTEX.x));
	float wing_y = smoothstep(0.18, 0.34, VERTEX.y) * (1.0 - smoothstep(0.58, 0.76, VERTEX.y));
	float wing_mask = wing_x * wing_y;
	float flap = sin(tf) * flap_amp * wing_mask;
	VERTEX.y += flap;
	VERTEX.x += sign(VERTEX.x) * max(0.0, flap) * 0.45;

	float head_mask = smoothstep(0.64, 0.80, VERTEX.y);
	VERTEX.z -= sin(tw * 2.0) * head_bob_amp * max(0.25, walk_amount) * head_mask;

	VERTEX += NORMAL * outline_grow;
}

void fragment() {
	ALBEDO = vec3(0.118, 0.118, 0.141);
}
"""

	var mat := ShaderMaterial.new()
	mat.shader = _pigeon_flap_shader
	if albedo_tex != null:
		mat.set_shader_parameter("albedo_tex", albedo_tex)
	mat.set_shader_parameter("use_instance_tint", 1.0 if use_instance_tint else 0.0)

	if outline_grow > 0.0:
		var out_mat := ShaderMaterial.new()
		out_mat.shader = _pigeon_outline_shader
		out_mat.set_shader_parameter("outline_grow", outline_grow)
		mat.next_pass = out_mat
	return mat

static func set_bird_anim_params(bird_root: Node3D, walk_amt: float, walk_spd: float, flap_amt: float, flap_spd: float) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(bird_root, meshes)
	for mi in meshes:
		var m: Material = mi.get_surface_override_material(0)
		if m is ShaderMaterial:
			var sm: ShaderMaterial = m as ShaderMaterial
			sm.set_shader_parameter("walk_amount", walk_amt)
			sm.set_shader_parameter("walk_speed", walk_spd)
			sm.set_shader_parameter("flap_amp", flap_amt)
			sm.set_shader_parameter("flap_speed", flap_spd)
			if sm.next_pass is ShaderMaterial:
				var om: ShaderMaterial = sm.next_pass as ShaderMaterial
				om.set_shader_parameter("walk_amount", walk_amt)
				om.set_shader_parameter("walk_speed", walk_spd)
				om.set_shader_parameter("flap_amp", flap_amt)
				om.set_shader_parameter("flap_speed", flap_spd)

## 🕊️ 커스텀 pigeon.glb에서 MultiMesh 군집용 Mesh + Albedo 텍스처 추출!
static func extract_custom_pigeon_mesh_data() -> Dictionary:
	var path: String = CUSTOM_MODEL_DIR + "pigeon.glb"
	if not ResourceLoader.exists(path):
		return {}
	var packed: Resource = load(path)
	if not (packed is PackedScene):
		return {}
	var inst: Node = (packed as PackedScene).instantiate()
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(inst, meshes)
	var result: Dictionary = {}
	for mi in meshes:
		if mi.mesh != null:
			var tex: Texture2D = null
			var orig: Material = mi.get_active_material(0)
			if orig is StandardMaterial3D:
				tex = (orig as StandardMaterial3D).albedo_texture
			result = {"mesh": mi.mesh, "albedo_tex": tex}
			break
	inst.free()
	return result

## 🎁 드롭인 커스텀 로우폴리 3D (.glb / .tscn) 자동 로더!
## res://assets/models/<model_name>.glb 를 넣으면 자동으로 키 정규화·지면 정렬·카툰 외곽선 적용!
static func try_load_custom_glb(model_name: String, target_height: float, outline_grow: float = 0.018, flip_z_front: bool = true) -> Node3D:
	var candidates: Array[String] = [
		CUSTOM_MODEL_DIR + model_name + ".tscn",
		CUSTOM_MODEL_DIR + model_name + ".glb",
		CUSTOM_MODEL_DIR + model_name + ".gltf",
	]
	for path in candidates:
		if ResourceLoader.exists(path):
			var packed: Resource = load(path)
			if packed is PackedScene:
				var inst: Node = (packed as PackedScene).instantiate()
				if inst is Node3D:
					var wrapper := Node3D.new()
					wrapper.name = "Custom_" + model_name
					var model_node: Node3D = inst as Node3D
					wrapper.add_child(model_node)
					_normalize_and_toonify_glb(model_node, target_height, outline_grow, flip_z_front)
					return wrapper
	return null

static func _normalize_and_toonify_glb(model_node: Node3D, target_height: float, outline_grow: float, flip_z_front: bool) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_node, meshes)
	if meshes.is_empty():
		return

	# 1) 결합 AABB 계산 → 자동 높이 정규화 & 중앙·지면(Y=0) 정렬 & glTF(+Z 앞)→Godot(-Z 앞) 180도 보정!
	var combined := AABB()
	var has_aabb: bool = false
	for mi in meshes:
		if mi.mesh == null:
			continue
		var local_box: AABB = mi.mesh.get_aabb()
		if not has_aabb:
			combined = local_box
			has_aabb = true
		else:
			combined = combined.merge(local_box)

	var scale_f: float = 1.0
	if has_aabb and combined.size.y > 0.001:
		scale_f = target_height / combined.size.y
		model_node.scale = Vector3.ONE * scale_f
		var center_x: float = combined.position.x + combined.size.x * 0.5
		var center_z: float = combined.position.z + combined.size.z * 0.5
		if flip_z_front:
			model_node.rotation_degrees.y = 180.0
			model_node.position = Vector3(center_x * scale_f, -combined.position.y * scale_f, center_z * scale_f)
		else:
			model_node.position = Vector3(-center_x * scale_f, -combined.position.y * scale_f, -center_z * scale_f)

	# 2) 월드 기준 일정한 굵기의 플랫 툰 + 카툰 외곽선 자동 부여!
	if outline_grow > 0.0:
		var local_grow: float = outline_grow / maxf(0.1, scale_f)
		var outline: StandardMaterial3D = _get_outline_pass(local_grow)
		for mi in meshes:
			var mesh_res: Mesh = mi.mesh
			if mesh_res == null:
				continue
			for s_idx in range(mesh_res.get_surface_count()):
				var orig: Material = mi.get_active_material(s_idx)
				if orig is StandardMaterial3D:
					var dup: StandardMaterial3D = (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
					dup.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
					dup.next_pass = outline
					mi.set_surface_override_material(s_idx, dup)
				elif orig == null:
					mi.set_surface_override_material(s_idx, make_toon_mat(Color("#cccccc"), outline_grow))

static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out)

static func _get_outline_pass(grow_amt: float) -> StandardMaterial3D:
	var key: String = "%.3f" % grow_amt
	if _outline_pass_cache.has(key):
		return _outline_pass_cache[key]
	var outline := StandardMaterial3D.new()
	outline.albedo_color = OUTLINE_COLOR
	outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline.cull_mode = BaseMaterial3D.CULL_FRONT
	outline.grow = true
	outline.grow_amount = grow_amt
	_outline_pass_cache[key] = outline
	return outline

static func get_kr_font() -> SystemFont:
	if _cached_kr_font == null:
		_cached_kr_font = SystemFont.new()
		_cached_kr_font.font_names = PackedStringArray(["Malgun Gothic", "NanumGothic", "Apple SD Gothic Neo", "Noto Sans KR", "sans-serif"])
	return _cached_kr_font

static func apply_kr_label3d(lbl: Label3D) -> void:
	lbl.font = get_kr_font()

## 모든 도시 생물 통합 빌더 (새 + 하수구 쥐 + 길고양이 + 부하용 붉은 조직 리본!)
static func build_creature_visual(species_id: String, is_boss: bool = false, is_ally: bool = false) -> Node3D:
	var v: Node3D
	if species_id == "rat":
		v = build_rat_visual()
	elif species_id == "cat":
		v = build_cat_visual()
	else:
		v = build_bird_visual(species_id, is_boss, false)

	# 굴복시켜 부하가 된 동물은 선글라스(구구단 조직원 인증!) 착용!
	if is_ally and not is_boss:
		var shade_mat := make_toon_mat(Color("#111317"), 0.01)
		var bar := BoxMesh.new()
		bar.size = Vector3(0.46, 0.13, 0.16)
		var y_pos := 1.21
		var z_pos := -0.52
		if species_id == "rat":
			bar.size = Vector3(0.32, 0.10, 0.12)
			y_pos = 0.42
			z_pos = -0.38
		elif species_id == "cat":
			bar.size = Vector3(0.68, 0.18, 0.18)
			y_pos = 1.32
			z_pos = -1.28
		_add_mesh(v, bar, shade_mat, Vector3(0.0, y_pos, z_pos))
	return v

## 🐾 구구단 v4.0 — 18종 도심 생물 변종(닭둘기·메카비둘기·재벌 까마귀·요리사 쥐·삼색냥 등) 3D 빌더!
static func build_variant_creature_visual(creature_id: String) -> Node3D:
	var cdef: Dictionary = IncData.get_creature(creature_id)
	var base_sp: String = str(cdef["base"])
	var tier: int = int(cdef["tier"])
	var sc: float = float(cdef["scale"])
	var v: Node3D
	if creature_id == "pigeon_chicken":
		v = build_bird_visual("chicken_pigeon", false, false)
	elif creature_id == "pigeon_mecha":
		v = build_bird_visual("mecha_pigeon", false, false)
		# 머리 위 빨간 안테나!
		var ant_rod := CylinderMesh.new()
		ant_rod.top_radius = 0.025
		ant_rod.bottom_radius = 0.025
		ant_rod.height = 0.42
		_add_mesh(v, ant_rod, make_toon_mat(Color("#adb5bd"), 0.01), Vector3(0, 1.56, -0.18))
		var ant_tip := SphereMesh.new()
		ant_tip.radius = 0.09
		ant_tip.height = 0.18
		_add_mesh(v, ant_tip, make_toon_mat(Color("#ff006e"), 0.015), Vector3(0, 1.80, -0.18))
	elif base_sp == "rat":
		v = build_rat_visual()
		if tier == 2:
			# 👨‍🍳 요리사 쥐 하얀 셰프 모자!
			var hat := CylinderMesh.new()
			hat.top_radius = 0.24
			hat.bottom_radius = 0.17
			hat.height = 0.34
			_add_mesh(v, hat, make_toon_mat(Color("#ffffff"), 0.02), Vector3(0, 0.72, -0.25))
	elif base_sp == "cat":
		v = build_cat_visual()
		if tier == 2:
			# 🦁 삼색냥 황금 왕관!
			var crown := CylinderMesh.new()
			crown.top_radius = 0.28
			crown.bottom_radius = 0.22
			crown.height = 0.22
			_add_mesh(v, crown, make_toon_mat(Color("#ffd166"), 0.02), Vector3(0, 1.72, -0.82))
	else:
		var use_gold: bool = (tier == 2 and base_sp == "sparrow")
		v = build_bird_visual(base_sp, false, use_gold)
		if tier >= 1 and base_sp == "seagull":
			# 🕶️ 깡패/편대 갈매기 선글라스!
			var shade := BoxMesh.new()
			shade.size = Vector3(0.46, 0.13, 0.16)
			_add_mesh(v, shade, make_toon_mat(Color("#111317"), 0.01), Vector3(0.0, 1.21, -0.52))
		elif tier == 2 and base_sp == "crow":
			# 🎩 재벌 까마귀 황금 실크햇!
			var top_hat := CylinderMesh.new()
			top_hat.top_radius = 0.20
			top_hat.bottom_radius = 0.22
			top_hat.height = 0.34
			_add_mesh(v, top_hat, make_toon_mat(Color("#ffd700"), 0.02), Vector3(0, 1.56, -0.18))
	v.scale = Vector3.ONE * sc
	return v

## 🧑 주인공: 쉬었음 청년 김구구 (오버핏 회색 후드티 + 츄리닝 + 삼선 슬리퍼 + 편의점 폐기 빵 봉투 + 어깨 위 단짝 비둘기!)
static func build_youth_hero_visual() -> Node3D:
	var custom: Node3D = try_load_custom_glb("hero_gugu", 2.25, 0.016, true)
	if custom != null:
		# 오른쪽 어깨 위 단짝 비둘기도 함께 얹어주기!
		var buddy: Node3D = build_bird_visual("pigeon", false, false)
		buddy.scale = Vector3.ONE * 0.34
		buddy.position = Vector3(0.42, 1.62, -0.02)
		custom.add_child(buddy)
		return custom
	var root := Node3D.new()
	var hoodie_mat := make_toon_mat(Color("#5c6b73"), 0.04)
	var pants_mat := make_toon_mat(Color("#2b2d42"), 0.035)
	var skin_mat := make_toon_mat(Color("#ffd6ba"), 0.03)
	var hair_mat := make_toon_mat(Color("#222228"), 0.035)
	var slipper_mat := make_toon_mat(Color("#ff9f1c"), 0.025)
	var bag_mat := make_toon_mat(Color("#f4a261"), 0.03)
	var eye_mat := make_toon_mat(Color("#111317"), 0.01)

	# 츄리닝 다리 & 주황 삼선 슬리퍼
	for lx in [-0.22, 0.22]:
		var leg := CylinderMesh.new()
		leg.top_radius = 0.14
		leg.bottom_radius = 0.13
		leg.height = 0.62
		_add_mesh(root, leg, pants_mat, Vector3(lx, 0.36, 0.0))
		var foot := BoxMesh.new()
		foot.size = Vector3(0.24, 0.12, 0.42)
		_add_mesh(root, foot, slipper_mat, Vector3(lx, 0.07, -0.06))

	# 오버핏 후드티 몸통 + 양팔
	var torso := BoxMesh.new()
	torso.size = Vector3(0.86, 0.88, 0.56)
	_add_mesh(root, torso, hoodie_mat, Vector3(0.0, 1.06, 0.0))
	for ax in [-0.54, 0.54]:
		var arm := CylinderMesh.new()
		arm.top_radius = 0.12
		arm.bottom_radius = 0.11
		arm.height = 0.68
		_add_mesh(root, arm, hoodie_mat, Vector3(ax, 1.02, -0.06), Vector3(16.0, 0.0, 0.0))

	# 왼손에 든 편의점 폐기 식빵 봉투!
	var bag := BoxMesh.new()
	bag.size = Vector3(0.36, 0.46, 0.26)
	_add_mesh(root, bag, bag_mat, Vector3(-0.60, 0.72, -0.22))

	# 얼굴 + 덥수룩 머리 + 피곤한 점 눈 2개
	var head := SphereMesh.new()
	head.radius = 0.38
	head.height = 0.76
	_add_mesh(root, head, skin_mat, Vector3(0.0, 1.82, -0.02))
	var hair := SphereMesh.new()
	hair.radius = 0.41
	hair.height = 0.50
	_add_mesh(root, hair, hair_mat, Vector3(0.0, 2.02, 0.04))
	for ex in [-0.14, 0.14]:
		var eye := SphereMesh.new()
		eye.radius = 0.055
		eye.height = 0.11
		_add_mesh(root, eye, eye_mat, Vector3(ex, 1.84, -0.36))

	# 오른쪽 어깨 위 단짝 비둘기!
	var buddy := build_bird_visual("pigeon", false, false)
	buddy.scale = Vector3.ONE * 0.34
	buddy.position = Vector3(0.42, 1.54, -0.02)
	root.add_child(buddy)
	return root

static func make_toon_mat(color: Color, outline_grow: float = 0.045) -> StandardMaterial3D:
	var key := "%s_%.3f" % [color.to_html(false), outline_grow]
	if _mat_cache.has(key):
		return _mat_cache[key]

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 0.9

	if outline_grow > 0.0:
		var outline := StandardMaterial3D.new()
		outline.albedo_color = OUTLINE_COLOR
		outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		outline.cull_mode = BaseMaterial3D.CULL_FRONT
		outline.grow = true
		outline.grow_amount = outline_grow
		mat.next_pass = outline
	_mat_cache[key] = mat
	return mat

static func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scale_v: Vector3 = Vector3.ONE, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

## 도시 새 & 이색 변종 3D 카툰 모델 생성기 (앞 방향: -Z)
static func build_bird_visual(species_id: String, is_boss: bool = false, is_golden: bool = false) -> Node3D:
	if not is_boss and not is_golden:
		# pigeon.glb는 Blender에서 이미 -Z 정면 & 1.0m로 정규화 완료! GPU 날개 파닥임 셰이더 적용!
		var flip_z: bool = (species_id != "pigeon")
		var custom: Node3D = try_load_custom_glb(species_id, 1.30, 0.016, flip_z)
		if custom != null:
			if species_id == "pigeon":
				var meshes: Array[MeshInstance3D] = []
				_collect_meshes(custom, meshes)
				for mi in meshes:
					var orig: Material = mi.get_active_material(0)
					var tex: Texture2D = (orig as StandardMaterial3D).albedo_texture if (orig is StandardMaterial3D) else null
					if tex != null:
						mi.set_surface_override_material(0, create_pigeon_flap_material(tex, 0.013, false))
			return custom
	var root := Node3D.new()
	root.name = "Visual"

	# 종별 색상 팔레트 설정
	var body_col := Color("#8ec0e4")
	var wing_col := Color("#6199c4")
	var neck_col := Color("#6ee0a8")
	var beak_col := Color("#ff9f1c")
	var feet_col := Color("#ff595e")
	var head_col := body_col
	var belly_scale := Vector3(1.0, 0.85, 1.2)
	var tail_len := 0.55

	match species_id:
		"sparrow":
			body_col = Color("#c88a55")
			wing_col = Color("#8f5932")
			neck_col = Color("#f6efe4")
			head_col = Color("#9b5d33")
			beak_col = Color("#4a3b32")
			belly_scale = Vector3(0.95, 0.95, 1.0)
		"turtle_dove":
			body_col = Color("#b88664")
			wing_col = Color("#8c5e3c")
			neck_col = Color("#2f2f38")
			head_col = Color("#c49777")
			beak_col = Color("#403a3a")
		"chicken_pigeon", "king_chicken_pigeon":
			body_col = Color("#a8b5c2")
			wing_col = Color("#7d8b99")
			neck_col = Color("#6ee0a8")
			beak_col = Color("#ff9f1c")
			belly_scale = Vector3(1.38, 1.25, 1.42) # 압도적 닭둘기 뚱뚱함!
			if species_id == "king_chicken_pigeon":
				body_col = Color("#ffd166")
				wing_col = Color("#f4a261")
				neck_col = Color("#e63946")
		"magpie":
			body_col = Color("#1f2229")
			wing_col = Color("#f8f9fa")
			neck_col = Color("#3a86ff")
			head_col = Color("#1f2229")
			beak_col = Color("#343a40")
			tail_len = 1.05 # 긴 까치 꼬리!
		"crow":
			body_col = Color("#24262e")
			wing_col = Color("#16181f")
			neck_col = Color("#353947")
			head_col = Color("#1d1f26")
			beak_col = Color("#495057")
			feet_col = Color("#343a40")
			belly_scale = Vector3(1.06, 0.92, 1.24)
		"mecha_pigeon":
			body_col = Color("#94d2bd")
			wing_col = Color("#4cc9f0")
			neck_col = Color("#ff006e")
			head_col = Color("#ced4da")
			beak_col = Color("#ffbe0b")
			feet_col = Color("#495057")
			belly_scale = Vector3(1.12, 0.96, 1.22)
		"seagull":
			body_col = Color("#f8f9fa")
			wing_col = Color("#adb5bd")
			neck_col = Color("#e9ecef")
			head_col = Color("#ffffff")
			beak_col = Color("#ffbe0b")
			feet_col = Color("#fb8500")
			belly_scale = Vector3(1.05, 0.85, 1.35)
		"thief_pigeon":
			body_col = Color("#7a8c9e")
			wing_col = Color("#546475")
			neck_col = Color("#2b2d42")
			head_col = Color("#2b2d42") # 검정 복면!
		"airforce_pigeon":
			body_col = Color("#8ec0e4")
			wing_col = Color("#4e84ad")
			neck_col = Color("#e63946") # 빨간 조종사 목도리!

	if is_golden:
		body_col = Color("#ffca3a")
		wing_col = Color("#f77f00")

	var body_mat := make_toon_mat(body_col, 0.042)
	var wing_mat := make_toon_mat(wing_col, 0.036)
	var neck_mat := make_toon_mat(neck_col, 0.025)
	var head_mat := make_toon_mat(head_col, 0.042)
	var beak_mat := make_toon_mat(beak_col, 0.03)
	var feet_mat := make_toon_mat(feet_col, 0.022)
	var white_mat := make_toon_mat(Color.WHITE, 0.02)
	var black_mat := make_toon_mat(OUTLINE_COLOR, 0.0)

	# 발 (2개)
	var foot_mesh := CylinderMesh.new()
	foot_mesh.top_radius = 0.06
	foot_mesh.bottom_radius = 0.09
	foot_mesh.height = 0.28
	_add_mesh(root, foot_mesh, feet_mat, Vector3(-0.18, 0.14, 0.0))
	_add_mesh(root, foot_mesh, feet_mat, Vector3(0.18, 0.14, 0.0))

	# 몸통
	var sphere := SphereMesh.new()
	sphere.radius = 0.45
	sphere.height = 0.9
	sphere.radial_segments = 14
	sphere.rings = 10
	_add_mesh(root, sphere, body_mat, Vector3(0.0, 0.56, 0.06), belly_scale)

	# 좌우 날개
	var wing_mesh := SphereMesh.new()
	wing_mesh.radius = 0.32
	wing_mesh.height = 0.64
	wing_mesh.radial_segments = 10
	wing_mesh.rings = 8
	var wing_l := _add_mesh(root, wing_mesh, wing_mat, Vector3(-0.42 * belly_scale.x, 0.56, 0.1), Vector3(0.38, 0.68, 1.15), Vector3(0, 0, 12))
	wing_l.name = "WingL"
	var wing_r := _add_mesh(root, wing_mesh, wing_mat, Vector3(0.42 * belly_scale.x, 0.56, 0.1), Vector3(0.38, 0.68, 1.15), Vector3(0, 0, -12))
	wing_r.name = "WingR"

	# 꼬리
	var tail_mesh := BoxMesh.new()
	tail_mesh.size = Vector3(0.36, 0.12, tail_len)
	_add_mesh(root, tail_mesh, wing_mat, Vector3(0.0, 0.52, 0.48 * belly_scale.z + tail_len * 0.3), Vector3.ONE, Vector3(18, 0, 0))

	# 목 털 / 목도리
	var neck_mesh := CylinderMesh.new()
	neck_mesh.top_radius = 0.24
	neck_mesh.bottom_radius = 0.28
	neck_mesh.height = 0.18
	_add_mesh(root, neck_mesh, neck_mat, Vector3(0.0, 0.88, -0.26))

	# 머리
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.29
	head_mesh.height = 0.58
	head_mesh.radial_segments = 12
	head_mesh.rings = 9
	_add_mesh(root, head_mesh, head_mat, Vector3(0.0, 1.12, -0.32))

	# 부리 (-Z 앞 방향)
	var beak_mesh := CylinderMesh.new()
	beak_mesh.top_radius = 0.01
	beak_mesh.bottom_radius = 0.11
	beak_mesh.height = 0.32
	_add_mesh(root, beak_mesh, beak_mat, Vector3(0.0, 1.09, -0.66), Vector3.ONE, Vector3(-90, 0, 0))

	# 초점 없는 광기 카툰 눈 (양쪽)
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.095
	eye_mesh.height = 0.19
	var pupil_mesh := SphereMesh.new()
	pupil_mesh.radius = 0.045
	pupil_mesh.height = 0.09
	_add_mesh(root, eye_mesh, white_mat, Vector3(-0.17, 1.19, -0.50))
	_add_mesh(root, eye_mesh, white_mat, Vector3(0.17, 1.19, -0.50))
	_add_mesh(root, pupil_mesh, black_mat, Vector3(-0.19, 1.20, -0.58))
	_add_mesh(root, pupil_mesh, black_mat, Vector3(0.19, 1.20, -0.58))

	# 특수 악세사리: 보스 페도라 / 대왕 닭둘기 왕관-페도라 / 공군 고글 / 도둑 보따리
	if is_boss or species_id == "king_chicken_pigeon":
		var hat_mat := make_toon_mat(Color("#3a3240"), 0.03)
		var band_mat := make_toon_mat(Color("#e63946"), 0.02)
		var brim := CylinderMesh.new()
		brim.top_radius = 0.42
		brim.bottom_radius = 0.44
		brim.height = 0.06
		_add_mesh(root, brim, hat_mat, Vector3(0.0, 1.38, -0.32), Vector3.ONE, Vector3(-6, 0, 0))
		var crown := CylinderMesh.new()
		crown.top_radius = 0.24
		crown.bottom_radius = 0.28
		crown.height = 0.26
		_add_mesh(root, crown, hat_mat, Vector3(0.0, 1.52, -0.31), Vector3.ONE, Vector3(-6, 0, 0))
		var band := CylinderMesh.new()
		band.top_radius = 0.285
		band.bottom_radius = 0.29
		band.height = 0.07
		_add_mesh(root, band, band_mat, Vector3(0.0, 1.43, -0.31), Vector3.ONE, Vector3(-6, 0, 0))
	elif species_id == "airforce_pigeon":
		var goggle_mat := make_toon_mat(Color("#ffd166"), 0.02)
		var strap := BoxMesh.new()
		strap.size = Vector3(0.46, 0.12, 0.16)
		_add_mesh(root, strap, goggle_mat, Vector3(0.0, 1.28, -0.45))
	elif species_id == "thief_pigeon":
		var bag_mat := make_toon_mat(Color("#e9c46a"), 0.03)
		var bag := SphereMesh.new()
		bag.radius = 0.24
		bag.height = 0.48
		_add_mesh(root, bag, bag_mat, Vector3(0.0, 0.84, 0.35))
	elif species_id == "chicken_pigeon":
		# 닭둘기 붉은 머리 깃털 포인트
		var comb_mat := make_toon_mat(Color("#e63946"), 0.025)
		var comb := SphereMesh.new()
		comb.radius = 0.11
		comb.height = 0.22
		_add_mesh(root, comb, comb_mat, Vector3(0.0, 1.41, -0.32), Vector3(0.6, 1.1, 1.4))

	return root

## 현실 비율 카툰 3D 시민 모델 (키 약 2.8m — 비둘기의 약 5배! 다리·신발·몸통·팔·머리·바게트!)
static func build_citizen_visual() -> Node3D:
	var custom: Node3D = try_load_custom_glb("citizen", 2.80, 0.025)
	if custom != null:
		return custom
	var root := Node3D.new()
	var shirt_colors := [Color("#ff6b6b"), Color("#4ea8de"), Color("#f4a261"), Color("#9b5de5"), Color("#2ec4b6"), Color("#e9c46a")]
	var pants_colors := [Color("#2b2d42"), Color("#3d5a80"), Color("#495057"), Color("#5c4742")]
	var shirt_mat := make_toon_mat(shirt_colors[randi() % shirt_colors.size()], 0.05)
	var pants_mat := make_toon_mat(pants_colors[randi() % pants_colors.size()], 0.045)
	var shoe_mat := make_toon_mat(Color("#1e1e24"), 0.025)
	var skin_mat := make_toon_mat(Color("#f7d5b5"), 0.045)
	var hair_mat := make_toon_mat(Color("#2b2d42"), 0.045)
	var bread_mat := make_toon_mat(Color("#f4b942"), 0.035)

	# 양쪽 긴 다리 + 신발 (비둘기가 발밑으로 쏙 지나가는 압도적 스케일감!)
	var leg := CylinderMesh.new()
	leg.top_radius = 0.16
	leg.bottom_radius = 0.14
	leg.height = 1.15
	_add_mesh(root, leg, pants_mat, Vector3(-0.22, 0.65, 0))
	_add_mesh(root, leg, pants_mat, Vector3(0.22, 0.65, 0))

	var shoe := BoxMesh.new()
	shoe.size = Vector3(0.26, 0.16, 0.44)
	_add_mesh(root, shoe, shoe_mat, Vector3(-0.22, 0.08, -0.08))
	_add_mesh(root, shoe, shoe_mat, Vector3(0.22, 0.08, -0.08))

	# 상체
	var torso := CapsuleMesh.new()
	torso.radius = 0.40
	torso.height = 1.25
	_add_mesh(root, torso, shirt_mat, Vector3(0, 1.68, 0))

	# 양팔
	var arm := CapsuleMesh.new()
	arm.radius = 0.12
	arm.height = 0.85
	_add_mesh(root, arm, shirt_mat, Vector3(-0.50, 1.62, 0), Vector3.ONE, Vector3(0, 0, 10))
	_add_mesh(root, arm, shirt_mat, Vector3(0.50, 1.62, -0.1), Vector3.ONE, Vector3(25, 0, -10))

	# 머리 + 머리카락 (키 ~2.85m)
	var head := SphereMesh.new()
	head.radius = 0.35
	head.height = 0.72
	_add_mesh(root, head, skin_mat, Vector3(0, 2.52, 0))

	var hair := SphereMesh.new()
	hair.radius = 0.37
	hair.height = 0.42
	_add_mesh(root, hair, hair_mat, Vector3(0, 2.72, 0.03))

	# 손에 든 커다란 바게트 빵
	var baguette := CapsuleMesh.new()
	baguette.radius = 0.13
	baguette.height = 0.78
	_add_mesh(root, baguette, bread_mat, Vector3(0.58, 1.48, -0.35), Vector3.ONE, Vector3(30, 0, -18))
	return root

## 돌발 이벤트: 하수구 쥐 모델 (치즈빵을 짊어짐!)
static func build_rat_visual() -> Node3D:
	var custom: Node3D = try_load_custom_glb("rat", 0.85, 0.02)
	if custom != null:
		return custom
	var root := Node3D.new()
	var body_mat := make_toon_mat(Color("#6c757d"), 0.035)
	var ear_mat := make_toon_mat(Color("#f4acb7"), 0.025)
	var cheese_mat := make_toon_mat(Color("#ffca3a"), 0.03)

	var body := SphereMesh.new()
	body.radius = 0.32
	body.height = 0.64
	_add_mesh(root, body, body_mat, Vector3(0, 0.28, 0), Vector3(0.85, 0.75, 1.35))

	var ear := SphereMesh.new()
	ear.radius = 0.14
	ear.height = 0.28
	_add_mesh(root, ear, ear_mat, Vector3(-0.2, 0.52, -0.22), Vector3(1, 1, 0.35))
	_add_mesh(root, ear, ear_mat, Vector3(0.2, 0.52, -0.22), Vector3(1, 1, 0.35))

	var cheese := BoxMesh.new()
	cheese.size = Vector3(0.38, 0.26, 0.38)
	_add_mesh(root, cheese, cheese_mat, Vector3(0, 0.64, 0.05), Vector3.ONE, Vector3(0, 22, 8))
	return root

## 돌발 이벤트: 뚱뚱한 길고양이 치즈태비 보스 모델
static func build_cat_visual() -> Node3D:
	var custom: Node3D = try_load_custom_glb("cat", 1.75, 0.025)
	if custom != null:
		return custom
	var root := Node3D.new()
	var body_mat := make_toon_mat(Color("#f4a261"), 0.05)
	var stripe_mat := make_toon_mat(Color("#d96b27"), 0.035)
	var white_mat := make_toon_mat(Color.WHITE, 0.02)
	var black_mat := make_toon_mat(OUTLINE_COLOR, 0.0)

	var body := SphereMesh.new()
	body.radius = 0.78
	body.height = 1.56
	_add_mesh(root, body, body_mat, Vector3(0, 0.75, 0.1), Vector3(1.15, 0.95, 1.35))

	var head := SphereMesh.new()
	head.radius = 0.52
	head.height = 1.04
	_add_mesh(root, head, body_mat, Vector3(0, 1.25, -0.78))

	# 뾰족한 고양이 귀
	var ear := CylinderMesh.new()
	ear.top_radius = 0.01
	ear.bottom_radius = 0.2
	ear.height = 0.36
	_add_mesh(root, ear, stripe_mat, Vector3(-0.32, 1.75, -0.75), Vector3.ONE, Vector3(0, 0, 15))
	_add_mesh(root, ear, stripe_mat, Vector3(0.32, 1.75, -0.75), Vector3.ONE, Vector3(0, 0, -15))

	# 눈
	var eye := SphereMesh.new()
	eye.radius = 0.12
	eye.height = 0.24
	var pupil := SphereMesh.new()
	pupil.radius = 0.06
	pupil.height = 0.12
	_add_mesh(root, eye, white_mat, Vector3(-0.22, 1.32, -1.24))
	_add_mesh(root, eye, white_mat, Vector3(0.22, 1.32, -1.24))
	_add_mesh(root, pupil, black_mat, Vector3(-0.22, 1.32, -1.34))
	_add_mesh(root, pupil, black_mat, Vector3(0.22, 1.32, -1.34))

	# 꼿꼿한 꼬리
	var tail := CapsuleMesh.new()
	tail.radius = 0.14
	tail.height = 1.15
	_add_mesh(root, tail, stripe_mat, Vector3(0, 1.25, 1.05), Vector3.ONE, Vector3(-25, 0, 0))
	return root
