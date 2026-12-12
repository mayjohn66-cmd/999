extends Node3D

## ============================================================================
## 🎬 메인 씬 컨트롤러 (v4.0)
## - 벤치 밑 로우 앵글 타이틀 → 삼선 슬리퍼 착석 → 페이드 → 47연속 탈락 문자 → 첫 빵 던지기
## - ☀️ 공원 벤치 노-조준 투척 ↔ 📱 노을 스마트폰 마켓 ↔ 🏠 자취방 3D 책상 택배 언박싱 ↔ 🏛️ 구청 시위!
## ============================================================================

const CAM_BASE_POS: Vector3 = Vector3(0.0, 2.85, 11.75)
const CAM_BASE_LOOK: Vector3 = Vector3(0.0, 1.35, -10.5)
const UNDER_BENCH_CAM_POS: Vector3 = Vector3(-1.75, 0.25, 9.05)
const UNDER_BENCH_CAM_LOOK: Vector3 = Vector3(0.45, 0.56, 1.5)
const HOME_CAM_POS: Vector3 = Vector3(0.0, 2.25, 80.55)
const HOME_CAM_LOOK: Vector3 = Vector3(0.0, 1.45, 76.2)
const SMS_INTRO_DURATION: float = 4.25

var _camera: Camera3D
var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _sky_mat: ProceduralSkyMaterial
var _landmark_refs: Dictionary = {}
var _home_refs: Dictionary = {}
var _swarm: SwarmSim
var _hud: IncHUD

# 1인칭 오른손 먹이 투척 리깅
var _hand_rig: Node3D
var _held_bread: MeshInstance3D
var _hand_swing: float = 0.0
var _hand_base_pos: Vector3 = Vector3(0.68, -0.52, -1.05)

# 외로운 비둘기 1마리 & 벤치 밑 삼선 슬리퍼 양발
var _lone_pigeon: Node3D = null
var _lone_dir: float = 1.0
var _lone_pause: float = 0.0
var _intro_throw_in_flight: bool = false

var _legs_root: Node3D = null
var _leg_l: Node3D = null
var _leg_r: Node3D = null
var _legs_hip: Node3D = null

var _intro_time: float = 0.0
var _intro_walk_step: int = -1
var _intro_sit_sfx: bool = false
var _intro_sms_sfx: bool = false
var _intro_sigh_sfx: bool = false
var _intro_drop_sfx: bool = false

var _cam_shake: float = 0.0
var _protest_zoom: float = 0.0
var _look_offset: Vector2 = Vector2.ZERO
var _time: float = 0.0

func _ready() -> void:
	_setup_environment()
	_landmark_refs = DioramaBuilder.build_plaza(self)
	_home_refs = DioramaBuilder.build_home_room(self)
	_setup_camera_and_hand()

	_swarm = SwarmSim.new()
	_swarm.name = "SwarmSim"
	add_child(_swarm)
	_swarm.intro_bread_landed.connect(_on_intro_bread_landed)

	_setup_lone_pigeon()

	_hud = IncHUD.new()
	_hud.name = "IncHUD"
	add_child(_hud)
	_hud.throw_requested.connect(_attempt_park_throw)
	_hud.shake_requested.connect(_add_camera_shake)

	for lm_id in GameState.transformed_landmarks.keys():
		DioramaBuilder.pigeonify_landmark(_landmark_refs, str(lm_id))

	GameState.landmark_transformed.connect(_on_landmark_transformed)
	GameState.state_changed.connect(_sync_visuals)
	GameState.phase_changed.connect(_on_phase_changed)
	GameState.title_pickup_started.connect(_on_title_pickup_started)
	GameState.title_dismissed.connect(_on_title_dismissed)
	GameState.intro_throw_completed.connect(_on_intro_throw_completed)
	GameState.protest_resolved.connect(_on_protest_resolved)

	_sync_visuals()
	_on_phase_changed(GameState.phase)

func _setup_environment() -> void:
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color("#48a9e6")
	_sky_mat.sky_horizon_color = Color("#d8f3ff")
	_sky_mat.ground_bottom_color = Color("#6ba368")
	_sky_mat.ground_horizon_color = Color("#b7e4c7")

	var sky := Sky.new()
	sky.sky_material = _sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff6e8")
	env.ambient_light_energy = 0.50
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	_world_env = WorldEnvironment.new()
	_world_env.environment = env
	add_child(_world_env)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color("#fff5df")
	_sun.light_energy = 0.96
	_sun.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	_sun.shadow_enabled = true
	add_child(_sun)

func _setup_camera_and_hand() -> void:
	_camera = Camera3D.new()
	_camera.fov = 56.0
	_camera.near = 0.1
	_camera.far = 160.0
	_camera.position = CAM_BASE_POS
	add_child(_camera)
	_camera.look_at(CAM_BASE_LOOK, Vector3.UP)

	var rig_dict: Dictionary = DioramaBuilder.build_fp_hand_rig()
	_hand_rig = rig_dict["root"]
	_held_bread = rig_dict["bread"]
	_camera.add_child(_hand_rig)

func _setup_lone_pigeon() -> void:
	_lone_pigeon = ToonFactory.build_bird_visual("pigeon", false, false)
	_lone_pigeon.name = "LoneIntroPigeon"
	_lone_pigeon.scale = Vector3.ONE * 1.05
	_lone_pigeon.position = Vector3(-1.5, 0.16, 1.2)
	_lone_pigeon.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	add_child(_lone_pigeon)

	var legs_dict: Dictionary = DioramaBuilder.build_hero_legs_rig()
	_legs_root = legs_dict["root"]
	_leg_l = legs_dict["leg_l"]
	_leg_r = legs_dict["leg_r"]
	_legs_hip = legs_dict["hip"]
	_legs_root.visible = false
	add_child(_legs_root)

func _on_title_pickup_started() -> void:
	_intro_time = 0.0
	_intro_walk_step = -1
	_intro_sit_sfx = false
	_intro_sms_sfx = false
	_intro_sigh_sfx = false
	_intro_drop_sfx = false
	_intro_throw_in_flight = false
	if _legs_root != null:
		_legs_root.visible = true
		_legs_root.position = Vector3(2.8, 0.10, 7.65)
		_legs_root.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	if _lone_pigeon != null:
		_lone_pigeon.visible = GameState.intro_throw_pending

func _on_title_dismissed() -> void:
	_hud.set_cinematic_fade(0.0)
	_hud.set_cinematic_subtitle("")
	_hud.set_rejection_phone(0.0)
	if _legs_root != null:
		_legs_root.visible = false
	if _lone_pigeon != null:
		_lone_pigeon.visible = GameState.intro_throw_pending
		if GameState.intro_throw_pending:
			_lone_pigeon.position = Vector3(0.0, 0.16, -2.2)
	_sync_visuals()

func _on_intro_bread_landed() -> void:
	if GameState.intro_throw_pending:
		GameState.complete_intro_throw()

func _on_intro_throw_completed() -> void:
	_intro_throw_in_flight = false
	if _lone_pigeon != null:
		_lone_pigeon.visible = false
	_add_camera_shake(0.24)
	_sync_visuals()

func _sync_visuals() -> void:
	if _held_bread != null:
		var bait_def: Dictionary = GameState.get_selected_bait_def()
		var col: Color = bait_def["color"]
		var sz: int = int(bait_def["size"])
		_held_bread.material_override = ToonFactory.make_toon_mat(col, 0.015)
		_held_bread.scale = Vector3(0.85 + float(sz) * 0.25, 0.85 + float(sz) * 0.12, 0.85 + float(sz) * 0.25)
		var show_hand: bool = (
			not GameState.title_active
			and not GameState.title_transitioning
			and GameState.phase == GameState.Phase.PARK_DAY
			and not _hud.is_modal_blocking()
		)
		_hand_rig.visible = show_hand
		_held_bread.visible = show_hand and (GameState.intro_throw_pending or GameState.get_remaining_baits_count() > 0)

	# 🏠 자취방 3D 책상 위 택배 상자 개수 동기화!
	if _home_refs.has("parcels"):
		var parcel_nodes: Array = _home_refs["parcels"]
		var p_cnt: int = GameState.pending_parcels.size()
		for i in range(parcel_nodes.size()):
			var pn: Node3D = parcel_nodes[i]
			if pn != null:
				pn.visible = (i < p_cnt)

func _on_phase_changed(new_phase: int) -> void:
	if new_phase == GameState.Phase.HOME_PREP:
		_swarm.clear_park_fx()
	if GameState.transformed_landmarks.is_empty():
		DioramaBuilder.reset_landmarks(_landmark_refs)
	_sync_visuals()
	_apply_sky_for_current_state()

func _apply_sky_for_current_state() -> void:
	if _sky_mat == null:
		return
	match GameState.phase:
		GameState.Phase.PHONE_MARKET, GameState.Phase.EVENT:
			_sky_mat.sky_top_color = Color("#5b4b8a")
			_sky_mat.sky_horizon_color = Color("#ff9e64")
			_sun.light_color = Color("#ffbd7a")
			_sun.light_energy = 0.95
		GameState.Phase.HOME_PREP:
			_sky_mat.sky_top_color = Color("#121933")
			_sky_mat.sky_horizon_color = Color("#283559")
			_sun.light_color = Color("#8fa8d6")
			_sun.light_energy = 0.25
		_:
			var dd: Dictionary = GameState.get_deadline_def()
			_sky_mat.sky_top_color = dd["sky_top"]
			_sky_mat.sky_horizon_color = dd["sky_hor"]
			_sun.light_color = Color("#fff5df")
			_sun.light_energy = 0.96

func _on_landmark_transformed(landmark_id: String, _landmark_name: String) -> void:
	DioramaBuilder.pigeonify_landmark(_landmark_refs, landmark_id)
	_add_camera_shake(0.35)

func _on_protest_resolved(_success: bool, _warnings: int, _target: float, _army: float) -> void:
	_protest_zoom = 1.0
	_add_camera_shake(0.30)
	_swarm.play_protest_march()

func _add_camera_shake(amount: float) -> void:
	_cam_shake = maxf(_cam_shake, amount)

func _unhandled_input(event: InputEvent) -> void:
	if GameState.title_transitioning:
		if (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) or (event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_SPACE):
			GameState.finish_title_transition()
		return

	if GameState.title_active or _hud.is_modal_blocking():
		return

	var trigger_throw: bool = false
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			trigger_throw = true
	elif event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo and ke.keycode == KEY_SPACE:
			trigger_throw = true

	if trigger_throw and GameState.phase == GameState.Phase.PARK_DAY:
		if GameState.intro_throw_pending:
			_attempt_intro_bread_throw()
		else:
			_attempt_park_throw()

func _attempt_intro_bread_throw() -> void:
	if _intro_throw_in_flight:
		return
	_intro_throw_in_flight = true
	_hand_swing = 1.0
	_swarm.launch_intro_throw(_hand_rig.global_position)

func _attempt_park_throw() -> void:
	if GameState.intro_throw_pending:
		_attempt_intro_bread_throw()
		return
	var ctx: Dictionary = GameState.begin_park_throw()
	if ctx.is_empty():
		return
	_hand_swing = 1.0
	_sync_visuals()
	_swarm.launch_bait_throw(ctx, _hand_rig.global_position)

func _process(delta: float) -> void:
	_time += delta

	if _lone_pigeon != null and _lone_pigeon.visible:
		_update_lone_pigeon(delta)

	# === A. 타이틀 & 삼선 슬리퍼 착석 → 탈락 문자 인트로 ===
	if GameState.title_active:
		if GameState.title_transitioning:
			_update_sms_punch_intro(delta)
		else:
			_camera.position = UNDER_BENCH_CAM_POS
			var idle_look: Vector3 = UNDER_BENCH_CAM_LOOK + Vector3(sin(_time * 0.22) * 0.25, cos(_time * 0.18) * 0.06, 0.0)
			_camera.look_at(idle_look, Vector3.UP)
			_hand_rig.visible = false
		return

	# === B. 자취방(밤) 1인칭 책상 시점 ===
	if GameState.phase == GameState.Phase.HOME_PREP:
		_hand_rig.visible = false
		var home_look: Vector3 = HOME_CAM_LOOK + Vector3(sin(_time * 0.35) * 0.08, cos(_time * 0.28) * 0.04, 0.0)
		_camera.position = HOME_CAM_POS
		_camera.look_at(home_look, Vector3.UP)
		return

	# === C. 공원 벤치 / 스마트폰 마켓 / 마포구청 시위 1인칭 시점 ===
	var vp: Viewport = get_viewport()
	var vp_size: Vector2 = vp.get_visible_rect().size
	var m_pos: Vector2 = vp.get_mouse_position()
	if vp_size.x > 1.0 and vp_size.y > 1.0:
		var nx: float = clampf((m_pos.x / vp_size.x) * 2.0 - 1.0, -1.0, 1.0)
		var ny: float = clampf((m_pos.y / vp_size.y) * 2.0 - 1.0, -1.0, 1.0)
		_look_offset = _look_offset.lerp(Vector2(nx, ny), clampf(delta * 5.0, 0.0, 1.0))

	if _protest_zoom > 0.0 and GameState.phase != GameState.Phase.PROTEST:
		_protest_zoom = maxf(0.0, _protest_zoom - delta * 0.45)

	var zoom_t: float = smoothstep(0.0, 1.0, _protest_zoom)
	var cam_pos: Vector3 = CAM_BASE_POS.lerp(Vector3(0.0, 4.4, 1.8), zoom_t * 0.65)
	var cam_look: Vector3 = CAM_BASE_LOOK.lerp(Vector3(0.0, 5.5, -25.0), zoom_t)
	if GameState.phase == GameState.Phase.PHONE_MARKET:
		cam_look.y -= 1.8
	else:
		cam_look.x += _look_offset.x * 1.8 * (1.0 - zoom_t)
		cam_look.y -= _look_offset.y * 0.8 * (1.0 - zoom_t)

	if _cam_shake > 0.0:
		_cam_shake = maxf(0.0, _cam_shake - delta * 1.6)
		cam_pos += Vector3(randf_range(-1.0, 1.0) * _cam_shake * 0.30, randf_range(-1.0, 1.0) * _cam_shake * 0.30, 0.0)

	_camera.position = cam_pos
	_camera.look_at(cam_look, Vector3.UP)

	# 1인칭 오른손 호흡 & 투척 스윙
	if _hand_swing > 0.0:
		_hand_swing = maxf(0.0, _hand_swing - delta * 3.8)
	var swing_arc: float = sin(_hand_swing * PI)
	var idle_bob: float = sin(_time * 2.6) * 0.025
	_hand_rig.position = _hand_base_pos + Vector3(-swing_arc * 0.22, idle_bob + swing_arc * 0.26, -swing_arc * 0.42)
	_hand_rig.rotation_degrees = Vector3(-swing_arc * 48.0, swing_arc * 18.0, -_look_offset.x * 4.0)
	_hand_rig.visible = (GameState.phase == GameState.Phase.PARK_DAY) and not _hud.is_modal_blocking()

func _update_lone_pigeon(delta: float) -> void:
	if GameState.intro_throw_pending and not GameState.title_active:
		var to_player: Vector3 = CAM_BASE_POS - _lone_pigeon.position
		var yaw: float = atan2(-to_player.x, -to_player.z)
		_lone_pigeon.rotation.y = lerp_angle(_lone_pigeon.rotation.y, yaw, clampf(delta * 5.0, 0.0, 1.0))
		_lone_pigeon.rotation_degrees.z = sin(_time * 3.8) * 6.0
		ToonFactory.set_bird_anim_params(_lone_pigeon, 0.0, 6.0, 0.05, 8.0)
		return

	if _lone_pause > 0.0:
		_lone_pause -= delta
		ToonFactory.set_bird_anim_params(_lone_pigeon, 0.0, 6.0, 0.04, 7.0)
		_lone_pigeon.rotation_degrees.z = sin(_time * 4.0) * 6.0
	else:
		ToonFactory.set_bird_anim_params(_lone_pigeon, 1.0, 8.5, 0.06, 9.0)
		_lone_pigeon.position.x += _lone_dir * 1.45 * delta
		_lone_pigeon.rotation_degrees.z = 0.0
		var walk_yaw: float = -PI * 0.5 if _lone_dir > 0.0 else PI * 0.5
		_lone_pigeon.rotation.y = lerp_angle(_lone_pigeon.rotation.y, walk_yaw, clampf(delta * 6.0, 0.0, 1.0))
		if absf(_lone_pigeon.position.x) > 6.5:
			_lone_dir = -_lone_dir
			_lone_pigeon.position.x = clampf(_lone_pigeon.position.x, -6.4, 6.4)
			_lone_pause = randf_range(1.4, 2.8)

func _update_sms_punch_intro(delta: float) -> void:
	_intro_time += delta
	var t: float = _intro_time

	if t < 1.30:
		var walk_t: float = clampf((t - 0.18) / 1.12, 0.0, 1.0)
		var p: float = smoothstep(0.0, 1.0, walk_t)
		_legs_root.visible = (t >= 0.15)
		_legs_root.position = Vector3(lerpf(2.85, 0.15, p), 0.10, lerpf(7.55, 7.85, p))
		_legs_root.rotation_degrees = Vector3(0.0, 90.0, 0.0)

		var phase_w: float = walk_t * 3.5 * PI
		var step_i: int = int(floor(walk_t * 4.0))
		if t >= 0.20 and step_i != _intro_walk_step and step_i < 4:
			_intro_walk_step = step_i
			Sfx.play_ui_click()
		_leg_l.position = Vector3(-0.21, maxf(0.0, sin(phase_w)) * 0.11, cos(phase_w) * 0.16)
		_leg_r.position = Vector3(0.21, maxf(0.0, -sin(phase_w)) * 0.11, -cos(phase_w) * 0.16)
		_leg_l.rotation_degrees = Vector3(sin(phase_w) * 12.0, 0.0, 0.0)
		_leg_r.rotation_degrees = Vector3(-sin(phase_w) * 12.0, 0.0, 0.0)
		_legs_hip.position = Vector3(0.0, 0.82 + absf(sin(phase_w)) * 0.04, 0.04)

		_camera.position = UNDER_BENCH_CAM_POS
		_camera.look_at(UNDER_BENCH_CAM_LOOK.lerp(_legs_root.position + Vector3(0.0, 0.25, 0.0), p * 0.45), Vector3.UP)
		_hud.set_cinematic_fade(0.0)
		_hud.set_rejection_phone(0.0)
		_hud.set_cinematic_subtitle("")
		_hand_rig.visible = false

	elif t < 2.05:
		var turn_p: float = smoothstep(0.0, 1.0, clampf((t - 1.30) / 0.35, 0.0, 1.0))
		var sit_p: float = smoothstep(0.0, 1.0, clampf((t - 1.55) / 0.45, 0.0, 1.0))
		_legs_root.visible = true
		_legs_root.rotation_degrees = Vector3(0.0, lerpf(90.0, 0.0, turn_p), 0.0)
		_legs_root.position = Vector3(0.15, 0.10, lerpf(7.85, 8.22, sit_p))
		_leg_l.position = Vector3(-0.21, 0.0, lerpf(0.0, -0.06, sit_p))
		_leg_r.position = Vector3(0.21, 0.0, lerpf(0.0, 0.04, sit_p))
		_leg_l.rotation_degrees = Vector3(lerpf(0.0, -14.0, sit_p), lerpf(0.0, 8.0, sit_p), 0.0)
		_leg_r.rotation_degrees = Vector3(lerpf(0.0, -8.0, sit_p), lerpf(0.0, -10.0, sit_p), 0.0)
		_legs_hip.position = Vector3(0.0, lerpf(0.82, 0.66, sit_p), lerpf(0.04, 0.42, sit_p))

		if sit_p > 0.55 and not _intro_sit_sfx:
			_intro_sit_sfx = true
			Sfx.play_bread_pop()
			_add_camera_shake(0.14)
		_cam_shake = maxf(0.0, _cam_shake - delta * 2.5)
		_camera.position = UNDER_BENCH_CAM_POS + Vector3(0.0, randf_range(-1.0, 1.0) * _cam_shake * 0.06, 0.0)
		_camera.look_at(UNDER_BENCH_CAM_LOOK.lerp(_legs_root.position + Vector3(0.0, 0.25, 0.0), 0.45), Vector3.UP)
		_hud.set_cinematic_fade(0.0)
		_hud.set_cinematic_subtitle("🧑 \"휴—\"" if sit_p > 0.65 else "")
		_hand_rig.visible = false

	elif t < 2.75:
		var p: float = (t - 2.05) / 0.70
		if p < 0.5:
			_hud.set_cinematic_fade(smoothstep(0.0, 1.0, p * 2.0))
			_camera.position = UNDER_BENCH_CAM_POS
			_camera.look_at(UNDER_BENCH_CAM_LOOK.lerp(_legs_root.position + Vector3(0.0, 0.25, 0.0), 0.45), Vector3.UP)
		else:
			_legs_root.visible = false
			if _lone_pigeon != null and GameState.intro_throw_pending:
				_lone_pigeon.position = Vector3(0.0, 0.16, -2.2)
			_hud.set_cinematic_fade(1.0 - smoothstep(0.0, 1.0, (p - 0.5) * 2.0))
			_camera.position = CAM_BASE_POS
			_camera.look_at(CAM_BASE_LOOK, Vector3.UP)
			if not GameState.intro_throw_pending and p >= 0.96:
				_hud.set_cinematic_fade(0.0)
				GameState.finish_title_transition()
				return
		_hud.set_cinematic_subtitle("")
		_hand_rig.visible = false

	elif t < 3.80:
		_hud.set_cinematic_fade(0.0)
		_legs_root.visible = false
		if not _intro_sms_sfx:
			_intro_sms_sfx = true
			Sfx.play_ui_click()
		var sub_t: float = t - 2.75
		var pop_p: float = smoothstep(0.0, 1.0, clampf(sub_t / 0.22, 0.0, 1.0))
		_hud.set_rejection_phone(pop_p)
		_camera.position = CAM_BASE_POS + Vector3(0.0, lerpf(0.0, -0.08, pop_p), 0.0)
		_camera.look_at(CAM_BASE_LOOK + Vector3(0.0, lerpf(0.0, -2.4, pop_p), 0.0), Vector3.UP)
		if sub_t >= 0.48 and not _intro_sigh_sfx:
			_intro_sigh_sfx = true
			Sfx.play_citizen_yelp()
		_hud.set_cinematic_subtitle("😮‍💨 \"하아... 또 서류 탈락... (47연속)\"" if sub_t >= 0.28 else "")
		_hand_rig.visible = false

	elif t < SMS_INTRO_DURATION:
		if not _intro_drop_sfx:
			_intro_drop_sfx = true
			Sfx.play_bread_pop()
		var p: float = smoothstep(0.0, 1.0, (t - 3.80) / (SMS_INTRO_DURATION - 3.80))
		_hud.set_rejection_phone(1.0 - p)
		_hud.set_cinematic_subtitle("")
		_camera.position = CAM_BASE_POS + Vector3(0.0, lerpf(-0.08, 0.0, p), 0.0)
		_camera.look_at(CAM_BASE_LOOK + Vector3(0.0, lerpf(-2.4, 0.0, p), 0.0), Vector3.UP)
		_hand_rig.visible = true
		_held_bread.visible = true
		_hand_rig.position = _hand_base_pos + Vector3(0.0, lerpf(-0.42, 0.0, p), lerpf(0.18, 0.0, p))
		_hand_rig.rotation_degrees = Vector3(lerpf(22.0, 0.0, p), 0.0, 0.0)

	else:
		_hud.set_cinematic_fade(0.0)
		_hud.set_rejection_phone(0.0)
		_hud.set_cinematic_subtitle("")
		GameState.finish_title_transition()
