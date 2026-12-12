extends Node3D

## ============================================================================
## 🎬 메인 씬 컨트롤러 — 벤치 심리스 타이틀 → 1.5초 서류탈락 문자 펀치 → 첫 빵 인터랙티브 개시!
## ============================================================================

const CAM_BASE_POS: Vector3 = Vector3(0.0, 2.85, 11.75)
const CAM_BASE_LOOK: Vector3 = Vector3(0.0, 1.35, -10.5)
# 타이틀: 공원 벤치 밑 로우 앵글 고정 카메라 (나무 벤치 아래에서 잔디밭과 발밑을 올려다봄!)
const UNDER_BENCH_CAM_POS: Vector3 = Vector3(-1.75, 0.25, 9.05)
const UNDER_BENCH_CAM_LOOK: Vector3 = Vector3(0.45, 0.56, 1.5)
const SMS_INTRO_DURATION: float = 4.25

var _camera: Camera3D
var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _sky_mat: ProceduralSkyMaterial
var _landmark_refs: Dictionary = {}
var _swarm: SwarmSim
var _hud: IncHUD

# 1인칭 오른손 빵 투척 리깅
var _hand_rig: Node3D
var _held_bread: MeshInstance3D
var _hand_swing: float = 0.0
var _hand_base_pos: Vector3 = Vector3(0.68, -0.52, -1.05)

# === 🕊️ 타이틀 & 첫 빵 인터랙티브용 외로운 비둘기 1마리 + 🩴 벤치 밑 삼선 슬리퍼 양발 ===
var _lone_pigeon: Node3D = null
var _lone_dir: float = 1.0
var _lone_pause: float = 0.0
var _intro_throw_in_flight: bool = false

var _legs_root: Node3D = null
var _leg_l: Node3D = null
var _leg_r: Node3D = null
var _legs_hip: Node3D = null

# 벤치 밑 착석 → 페이드 → 탈락 문자 전환 타이머
var _intro_time: float = 0.0
var _intro_walk_step: int = -1
var _intro_sit_sfx: bool = false
var _intro_sms_sfx: bool = false
var _intro_sigh_sfx: bool = false
var _intro_drop_sfx: bool = false

# 카메라 연출
var _cam_shake: float = 0.0
var _protest_zoom: float = 0.0
var _look_offset: Vector2 = Vector2.ZERO
var _aim_world_pos: Vector3 = Vector3(0.0, 0.16, -2.5)
var _aim_valid: bool = false
var _time: float = 0.0

func _ready() -> void:
	_setup_environment()
	_landmark_refs = DioramaBuilder.build_plaza(self)
	_setup_camera_and_hand()

	_swarm = SwarmSim.new()
	_swarm.name = "SwarmSim"
	add_child(_swarm)
	_swarm.bread_impacted.connect(_on_bread_impacted)
	_swarm.set_hotspots_visible(not GameState.title_active and not GameState.intro_throw_pending)

	_setup_lone_pigeon()

	_hud = IncHUD.new()
	_hud.name = "IncHUD"
	add_child(_hud)
	_hud.protest_march_requested.connect(_on_protest_march_requested)
	_hud.shake_requested.connect(_add_camera_shake)

	for lm_id in GameState.transformed_landmarks.keys():
		DioramaBuilder.pigeonify_landmark(_landmark_refs, str(lm_id))

	GameState.landmark_transformed.connect(_on_landmark_transformed)
	GameState.stage_changed.connect(_on_stage_changed)
	GameState.state_changed.connect(_sync_held_bread_visual)
	GameState.phase_changed.connect(_on_phase_changed)
	GameState.title_pickup_started.connect(_on_title_pickup_started)
	GameState.title_dismissed.connect(_on_title_dismissed)
	GameState.intro_throw_completed.connect(_on_intro_throw_completed)
	_sync_held_bread_visual()
	_on_stage_changed(GameState.current_stage)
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
	env.ambient_light_energy = 0.48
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
	if GameState.intro_throw_pending:
		if _lone_pigeon != null:
			_lone_pigeon.visible = true
			_lone_pigeon.position = Vector3(0.0, 0.16, -2.2)
		_swarm.set_hotspots_visible(false)
	else:
		if _lone_pigeon != null:
			_lone_pigeon.visible = false
		_swarm.set_hotspots_visible(true)
	_sync_held_bread_visual()

func _on_intro_throw_completed() -> void:
	_intro_throw_in_flight = false
	if _lone_pigeon != null:
		_lone_pigeon.visible = false
	_add_camera_shake(0.24)
	_sync_held_bread_visual()

func _sync_held_bread_visual() -> void:
	if _held_bread == null:
		return
	var tier: Dictionary = IncData.BREAD_TIERS[clampi(GameState.bread_tier, 0, IncData.BREAD_TIERS.size() - 1)]
	var col: Color = tier["color"]
	_held_bread.material_override = ToonFactory.make_toon_mat(col, 0.015)
	var sc: float = 0.9 + float(GameState.bread_tier) * 0.14
	_held_bread.scale = Vector3.ONE * sc
	var show_hand: bool = not GameState.title_active and not GameState.title_transitioning and not _hud.is_modal_blocking()
	_hand_rig.visible = show_hand
	_held_bread.visible = show_hand and (GameState.intro_throw_pending or (GameState.phase == GameState.Phase.THROWING and GameState.throws_left > 0))

func _on_stage_changed(_stage_idx: int) -> void:
	if GameState.transformed_landmarks.is_empty():
		DioramaBuilder.reset_landmarks(_landmark_refs)
	_apply_sky_for_current_state()

func _on_phase_changed(_new_phase: int) -> void:
	_sync_held_bread_visual()
	_apply_sky_for_current_state()

func _apply_sky_for_current_state() -> void:
	if _sky_mat == null:
		return
	if GameState.phase == GameState.Phase.EVENING_SHOP or GameState.phase == GameState.Phase.META_HUB:
		_sky_mat.sky_top_color = Color("#5b4b8a")
		_sky_mat.sky_horizon_color = Color("#ff9e64")
		_sun.light_color = Color("#ffbd7a")
		_sun.light_energy = 1.0
	else:
		var sd: Dictionary = GameState.get_stage_def()
		_sky_mat.sky_top_color = sd["sky_top"]
		_sky_mat.sky_horizon_color = sd["sky_hor"]
		_sun.light_color = Color("#d8e2ec") if GameState.is_rain_active() else Color("#fff5df")
		_sun.light_energy = 0.78 if GameState.is_rain_active() else 0.96

func _on_landmark_transformed(landmark_id: String, _landmark_name: String) -> void:
	DioramaBuilder.pigeonify_landmark(_landmark_refs, landmark_id)
	_add_camera_shake(0.35)

func _on_protest_march_requested() -> void:
	_protest_zoom = 1.0
	_add_camera_shake(0.28)
	_swarm.play_protest_march()

func _add_camera_shake(amount: float) -> void:
	_cam_shake = maxf(_cam_shake, amount)

func _unhandled_input(event: InputEvent) -> void:
	# 1.5초 탈락 문자 연출 중 클릭/Space로 즉시 스킵 가능!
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

	if trigger_throw:
		if GameState.intro_throw_pending:
			_attempt_intro_bread_throw()
		elif GameState.phase == GameState.Phase.THROWING:
			_attempt_bread_throw()

func _attempt_intro_bread_throw() -> void:
	if _intro_throw_in_flight:
		return
	_intro_throw_in_flight = true
	_hand_swing = 1.0
	var start_pos: Vector3 = _hand_rig.global_position
	var dst: Vector3 = _aim_world_pos if _aim_valid else Vector3(0.0, 0.16, -2.2)
	_swarm.launch_bread_throw(dst, start_pos)

func _attempt_bread_throw() -> void:
	if not GameState.begin_throw():
		return
	_hand_swing = 1.0
	_sync_held_bread_visual()
	var start_pos: Vector3 = _hand_rig.global_position
	var dst: Vector3 = _aim_world_pos if _aim_valid else Vector3(randf_range(-4.0, 4.0), 0.16, randf_range(-5.0, 1.0))
	_swarm.launch_bread_throw(dst, start_pos)

func _on_bread_impacted(_world_pos: Vector3, hit_hotspot: Dictionary, caught_by_inspector: bool) -> void:
	# 🍞 인터랙티브 첫 빵 착지! 비둘기 떼가 우르르 몰려들며 본 게임 & HUD가 자연스럽게 개시됨!
	if GameState.intro_throw_pending:
		GameState.complete_intro_throw()
		return
	_add_camera_shake(0.30 if caught_by_inspector else (0.24 if not hit_hotspot.is_empty() else 0.10))
	GameState.resolve_throw_impact(hit_hotspot, caught_by_inspector)

func _process(delta: float) -> void:
	_time += delta

	# 외로운 비둘기 1마리 업데이트 (타이틀 & 첫 빵 대기 중)
	if _lone_pigeon != null and _lone_pigeon.visible:
		_update_lone_pigeon(delta)

	# === A. 타이틀 벤치 밑 로우 앵글 고정 카메라 & 발 걸어와 착석 → 페이드 → 탈락 문자! ===
	if GameState.title_active:
		if GameState.title_transitioning:
			_update_sms_punch_intro(delta)
		else:
			# 타이틀 화면: 공원 벤치 밑에 놓인 고정 카메라가 잔디밭과 비둘기를 비춤!
			_camera.position = UNDER_BENCH_CAM_POS
			var idle_look: Vector3 = UNDER_BENCH_CAM_LOOK + Vector3(sin(_time * 0.22) * 0.25, cos(_time * 0.18) * 0.06, 0.0)
			_camera.look_at(idle_look, Vector3.UP)
			_hand_rig.visible = false
		_swarm.update_aim_reticle(Vector3.ZERO, false)
		return

	# === B. 인게임 1인칭 공원 벤치 시점 ===
	var vp: Viewport = get_viewport()
	var vp_size: Vector2 = vp.get_visible_rect().size
	var m_pos: Vector2 = vp.get_mouse_position()
	if vp_size.x > 1.0 and vp_size.y > 1.0:
		var nx: float = clampf((m_pos.x / vp_size.x) * 2.0 - 1.0, -1.0, 1.0)
		var ny: float = clampf((m_pos.y / vp_size.y) * 2.0 - 1.0, -1.0, 1.0)
		_look_offset = _look_offset.lerp(Vector2(nx, ny), clampf(delta * 6.0, 0.0, 1.0))

	if _protest_zoom > 0.0:
		_protest_zoom = maxf(0.0, _protest_zoom - delta * 0.35)

	var zoom_t: float = smoothstep(0.0, 1.0, _protest_zoom)
	var cam_pos: Vector3 = CAM_BASE_POS.lerp(Vector3(0.0, 4.2, 2.0), zoom_t * 0.65)
	var cam_look: Vector3 = CAM_BASE_LOOK.lerp(Vector3(0.0, 5.5, -25.0), zoom_t)
	cam_look.x += _look_offset.x * 2.6 * (1.0 - zoom_t)
	cam_look.y -= _look_offset.y * 1.1 * (1.0 - zoom_t)

	if _cam_shake > 0.0:
		_cam_shake = maxf(0.0, _cam_shake - delta * 1.5)
		cam_pos += Vector3(
			randf_range(-1.0, 1.0) * _cam_shake * 0.35,
			randf_range(-1.0, 1.0) * _cam_shake * 0.35,
			0.0
		)

	_camera.position = cam_pos
	_camera.look_at(cam_look, Vector3.UP)

	# 1인칭 오른손 호흡 & 투척 스윙
	if _hand_swing > 0.0:
		_hand_swing = maxf(0.0, _hand_swing - delta * 3.8)
	var swing_arc: float = sin(_hand_swing * PI)
	var idle_bob: float = sin(_time * 2.6) * 0.025
	_hand_rig.position = _hand_base_pos + Vector3(-swing_arc * 0.22, idle_bob + swing_arc * 0.26, -swing_arc * 0.42)
	_hand_rig.rotation_degrees = Vector3(-swing_arc * 48.0, swing_arc * 18.0, -_look_offset.x * 5.0)

	# 바닥 조준 레이캐스트
	var can_aim: bool = (GameState.intro_throw_pending and not _intro_throw_in_flight) or ((GameState.phase == GameState.Phase.THROWING) and not _hud.is_modal_blocking())
	_hand_rig.visible = not _hud.is_modal_blocking()
	if can_aim:
		var ray_origin: Vector3 = _camera.project_ray_origin(m_pos)
		var ray_dir: Vector3 = _camera.project_ray_normal(m_pos)
		var lawn_plane := Plane(Vector3.UP, 0.16)
		var hit: Variant = lawn_plane.intersects_ray(ray_origin, ray_dir)
		if hit != null:
			var hp: Vector3 = hit
			if hp.z < 6.5 and hp.z > -16.0 and absf(hp.x) < 16.0:
				_aim_world_pos = hp
				_aim_valid = true
				_swarm.update_aim_reticle(hp, true)
			else:
				_aim_valid = false
				_swarm.update_aim_reticle(Vector3.ZERO, false)
		else:
			_aim_valid = false
			_swarm.update_aim_reticle(Vector3.ZERO, false)
	else:
		_swarm.update_aim_reticle(Vector3.ZERO, false)

func _update_lone_pigeon(delta: float) -> void:
	if GameState.intro_throw_pending and not GameState.title_active:
		# 첫 빵 던지기 대기 중: 벤치 바로 앞(0, 0.16, -2.2)에서 플레이어를 멍하니 쳐다보며 기다림!
		var to_player: Vector3 = CAM_BASE_POS - _lone_pigeon.position
		var yaw: float = atan2(-to_player.x, -to_player.z)
		_lone_pigeon.rotation.y = lerp_angle(_lone_pigeon.rotation.y, yaw, clampf(delta * 5.0, 0.0, 1.0))
		_lone_pigeon.rotation_degrees.z = sin(_time * 3.8) * 6.0
		ToonFactory.set_bird_anim_params(_lone_pigeon, 0.0, 6.0, 0.05, 8.0)
		return

	# 타이틀 화면에서는 잔디밭 앞쪽을 느긋하게 1마리만 산책!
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

## 🩴→🪑→⬛→📱 오프닝 시네마틱:
## 1) 벤치 밑 카메라 앞으로 주황 삼선 슬리퍼 두 발이 터벅터벅 걸어옴 (0.00~1.30s)
## 2) 벤치 앞에서 돌아서서 털썩! 앉으며 발을 편안히 내려놓음 (1.30~2.05s)
## 3) 부드러운 암전 페이드 아웃 → 페이드 인 = 벤치에 앉은 1인칭 시점 전환! (2.05~2.75s)
## 4) 1인칭 벤치에서 [❌ 47연속 서류 탈락 문자] 확인 + 한숨 → 폰 내리고 빵 든 오른손 등장! (2.75~4.25s)
func _update_sms_punch_intro(delta: float) -> void:
	_intro_time += delta
	var t: float = _intro_time

	if t < 1.30:
		# 1단계 (0.00~1.30s): 잠시 후 오른쪽에서 주황 삼선 슬리퍼 발이 터벅터벅 벤치 앞으로 걸어옴!
		var walk_t: float = clampf((t - 0.18) / 1.12, 0.0, 1.0)
		var p: float = smoothstep(0.0, 1.0, walk_t)
		_legs_root.visible = (t >= 0.15)
		_legs_root.position = Vector3(lerpf(2.85, 0.15, p), 0.10, lerpf(7.55, 7.85, p))
		_legs_root.rotation_degrees = Vector3(0.0, 90.0, 0.0)

		# 좌/우 발 교차 걷기 애니메이션!
		var phase: float = walk_t * 3.5 * PI
		var step_i: int = int(floor(walk_t * 4.0))
		if t >= 0.20 and step_i != _intro_walk_step and step_i < 4:
			_intro_walk_step = step_i
			Sfx.play_ui_click()
		_leg_l.position = Vector3(-0.21, maxf(0.0, sin(phase)) * 0.11, cos(phase) * 0.16)
		_leg_r.position = Vector3(0.21, maxf(0.0, -sin(phase)) * 0.11, -cos(phase) * 0.16)
		_leg_l.rotation_degrees = Vector3(sin(phase) * 12.0, 0.0, 0.0)
		_leg_r.rotation_degrees = Vector3(-sin(phase) * 12.0, 0.0, 0.0)
		_legs_hip.position = Vector3(0.0, 0.82 + absf(sin(phase)) * 0.04, 0.04)

		_camera.position = UNDER_BENCH_CAM_POS
		_camera.look_at(UNDER_BENCH_CAM_LOOK.lerp(_legs_root.position + Vector3(0.0, 0.25, 0.0), p * 0.45), Vector3.UP)
		_hud.set_cinematic_fade(0.0)
		_hud.set_rejection_phone(0.0)
		_hud.set_cinematic_subtitle("")
		_hand_rig.visible = false

	elif t < 2.05:
		# 2단계 (1.30~2.05s): 벤치 앞에서 휙 돌아서서(90° → 0° 앞을 봄) 벤치에 털썩 앉기!!
		var p: float = smoothstep(0.0, 1.0, (t - 1.30) / 0.75)
		var turn_p: float = smoothstep(0.0, 1.0, clampf((t - 1.30) / 0.35, 0.0, 1.0))
		var sit_p: float = smoothstep(0.0, 1.0, clampf((t - 1.55) / 0.45, 0.0, 1.0))

		_legs_root.visible = true
		_legs_root.rotation_degrees = Vector3(0.0, lerpf(90.0, 0.0, turn_p), 0.0)
		_legs_root.position = Vector3(0.15, 0.10, lerpf(7.85, 8.22, sit_p))

		# 앉으면서 두 발이 벤치 앞 바닥에 편안히 놓이고, 엉덩이가 벤치 시트(Y=0.68)로 내려앉음!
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
		var shake_v := Vector3(0.0, randf_range(-1.0, 1.0) * _cam_shake * 0.06, 0.0)
		_camera.position = UNDER_BENCH_CAM_POS + shake_v
		_camera.look_at(UNDER_BENCH_CAM_LOOK.lerp(_legs_root.position + Vector3(0.0, 0.25, 0.0), 0.45), Vector3.UP)
		_hud.set_cinematic_fade(0.0)
		_hud.set_cinematic_subtitle("🧑 \"휴—\"" if sit_p > 0.65 else "")
		_hand_rig.visible = false

	elif t < 2.75:
		# 3단계 (2.05~2.75s): 부드러운 암전 페이드 아웃 → 벤치에 앉은 1인칭 시점으로 페이드 인!
		var p: float = (t - 2.05) / 0.70
		if p < 0.5:
			var fade_in_dark: float = smoothstep(0.0, 1.0, p * 2.0)
			_hud.set_cinematic_fade(fade_in_dark)
			_camera.position = UNDER_BENCH_CAM_POS
			_camera.look_at(UNDER_BENCH_CAM_LOOK.lerp(_legs_root.position + Vector3(0.0, 0.25, 0.0), 0.45), Vector3.UP)
		else:
			# 정중앙 암전 순간에 1인칭 벤치 시점으로 깔끔하게 컷 전환!
			_legs_root.visible = false
			if _lone_pigeon != null and GameState.intro_throw_pending:
				_lone_pigeon.position = Vector3(0.0, 0.16, -2.2)
			var fade_out_dark: float = 1.0 - smoothstep(0.0, 1.0, (p - 0.5) * 2.0)
			_hud.set_cinematic_fade(fade_out_dark)
			_camera.position = CAM_BASE_POS
			_camera.look_at(CAM_BASE_LOOK, Vector3.UP)
			# 이어하기라면 탈락 문자 생략하고 페이드 인 직후 바로 게임 복귀!
			if not GameState.intro_throw_pending and p >= 0.96:
				_hud.set_cinematic_fade(0.0)
				GameState.finish_title_transition()
				return
		_hud.set_cinematic_subtitle("")
		_hand_rig.visible = false

	elif t < 3.80:
		# 4단계 (2.75~3.80s): 벤치에 앉은 1인칭 시점에서 [❌ 47연속 서류 탈락 문자] 확인 + 한숨!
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
		# 5단계 (3.80~4.25s): 폰 내리고 빵 든 1인칭 오른손 등장 → 외로운 비둘기에게 첫 빵 던지기!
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
