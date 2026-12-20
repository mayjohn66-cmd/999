extends Node3D

## ============================================================================
## 메인 씬 컨트롤러 (v4.2)
## - 벤치 밑 로우 앵글 타이틀 → 삼선 슬리퍼 착석 → 47연속 탈락 문자 → 첫 빵 던지기
## - 공원 벤치 노-조준 투척 ↔ 세로 스마트폰 구구마켓
## - 302호 복도 문 앞 택배 확인·들고 입장 → 1인칭 WASD 3D 자취방 탐험!
## ============================================================================

const CAM_BASE_POS: Vector3 = Vector3(0.0, 2.85, 11.75)
const CAM_BASE_LOOK: Vector3 = Vector3(0.0, 1.35, -10.5)
const UNDER_BENCH_CAM_POS: Vector3 = Vector3(-1.75, 0.25, 9.05)
const UNDER_BENCH_CAM_LOOK: Vector3 = Vector3(0.45, 0.56, 1.5)
const HALLWAY_SPAWN_POS: Vector3 = Vector3(0.36, 1.073, 88.54)
const ROOM_ENTRY_POS: Vector3 = Vector3(0.0, 1.68, 81.6)
const SMS_INTRO_DURATION: float = 4.25
# ADR-025 · ADR-028 rev. A desk seat: DESK_OVERVIEW = seated full-3D view of the desk
# (laptop · parcel box · food bag · ramen · lamp · calendar) with the mint bed on the left.
# Eye of the player sitting on the desk chair (chair seat ≈ desk front edge + 0.5).
const DESK_CAM_POS: Vector3 = Vector3(1.28, 1.7, 78.32)
const DESK_CAM_LOOK: Vector3 = Vector3(1.3, 1.05, 76.95)
const DESK_HEAD_YAW := 0.62     # mouse at the left/right edge turns the head (~35°): bed on the left
const DESK_FOV := 70.0
const DESK_ZOOM_TIME := 0.25
const BED_CAM_POS: Vector3 = Vector3(-2.3, 0.95, 79.0)
const BED_CAM_LOOK: Vector3 = Vector3(-2.6, 2.6, 78.2)

var _camera: Camera3D
var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _sky_mat: ProceduralSkyMaterial
var _landmark_refs: Dictionary = {}
var _home_refs: Dictionary = {}
var _swarm: SwarmSim
var _hud: IncHUD
var _bench_baits: BenchBaits

# 1인칭 오른손 먹이 투척 & 양손 택배 상자 리깅
var _hand_rig: Node3D
var _fingers: DioramaBuilder.Fingers
var _held_bait: MeshInstance3D
const Bait = preload("res://scripts/bait_visual.gd")
var _throw: Dictionary = {}
var _elapsed := 0.0
var _released := false
var _unlocked := false
var _reloaded := false
var _feed_follow := 0.0
var _hand_lag := Vector2.ZERO
var _parcel_rig: Node3D
var _hand_base_pos: Vector3 = Vector3(0.56, -0.255, -1.05)
# SB-01 v1.7 빵 2박자: 왼손 받침 + 오른손 오버그립 꼬집기 → 오른손 휙 → 0.14s 뒤 왼손 휙
var _left_rig: Node3D
var _left_fingers: DioramaBuilder.Fingers
var _left_bait: MeshInstance3D
var _left_released := false
var _plan: Array = []          # 빵 클릭 단계 (_bread_plan)
var _click := 0                # 현재 클릭 번호
var _click_on := false         # 이번 클릭 동작이 재생 중
var _click_idle := 0.0
var _splits := 0
var _left_part := "Held"       # 왼손이 지금 쥔 파츠
var _right_extra: Array[MeshInstance3D] = []   # 1칸 3연속 꼬집기에서 모이는 조각
var _tear_crumbs: Array[Dictionary] = []
var _tear_crumb_mesh: SphereMesh
const TEAR_L_REST := Vector3(-0.2, -0.5, -1.06)
const TEAR_L_ROT := Vector3(-6.0, 6.0, 12.0)
const TEAR_R_ROT := Vector3(72.0, -62.0, -8.0)
const TEAR_R_HOVER := Vector3(0.17, 0.035, 0.02)
const TEAR_L_GAP := 0.14
## SB-02 ① 봉지 과자 _pack(): 왼손 봉지 파지 · 오른손 절취선 뜯기 → 한 움큼 → 휙!
const PACK_L_POS := Vector3(0.0, 0.15, -0.01)
const PACK_L_ROT := Vector3(4.0, -8.0, -6.0)
const PACK_SCALE := 1.15
const PACK_T := {"pinch": .14, "tear": .30, "dip": .40, "grab": .46, "rel": .52, "end": .58}

# 외로운 비둘기 1마리 & 벤치 밑 삼선 슬리퍼 양발
var _lone_pigeon: Node3D = null
var _lone_dir: float = 1.0
var _walk_distance := 0.0
var _lone_pause: float = 0.0
var _lone_action := 0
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

# 1인칭 복도 & 3D 자취방 탐험 상태
var _fp_pos: Vector3 = HALLWAY_SPAWN_POS
var _fp_yaw: float = 0.0
var _fp_pitch: float = -0.05
var _fp_bob_t: float = 0.0
var _home_entered_room: bool = false
var _home_carrying_parcel: bool = false
var _home_parcels_on_desk: bool = false
var _home_door_open: float = 0.0
var _home_entry_t: float = -1.0
var _home_entry_start: Vector3 = HALLWAY_SPAWN_POS
var _home_entry_has_parcels: bool = false
var _home_entry_picked_sfx: bool = false
var _home_entry_dropped_sfx: bool = false
var _home_entry_closed_sfx: bool = false
var _focused_target_id: String = ""
var _desk_seated := false
var _seat_blend := 1.0
var _seat_from: Transform3D
var _sleep_t := -1.0
var _desk_laptop: DeskLaptop
var _desk_zoom := 0.0          # 0 = DESK_OVERVIEW, 1 = LAPTOP_FOCUS
var _desk_zoom_to := 0.0
var _desk_hover := ""
var _desk_aabbs: Dictionary = {}
var _desk_scales: Dictionary = {}

var _cam_shake: float = 0.0
var _protest_zoom: float = 0.0
var _look_offset: Vector2 = Vector2.ZERO
var _time: float = 0.0

func _ready() -> void:
	_setup_environment()
	_landmark_refs = DioramaBuilder.build_plaza(self)
	_home_refs = DioramaBuilder.build_home_room(self)
	_setup_camera_and_hand()
	_bench_baits = BenchBaits.new()
	_bench_baits.name = "BenchBaits"
	add_child(_bench_baits)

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
	_hud.room_popup_closed.connect(_on_room_popup_closed)
	_hud.desk_sleep_requested.connect(_request_desk_sleep)
	_hud.desk_back_requested.connect(func(): _set_desk_zoom(false))
	_desk_laptop = _home_refs.desk_laptop
	_desk_laptop.mount(_hud.laptop_os())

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
	_camera.fov = 60.0
	_camera.near = 0.08
	_camera.far = 160.0
	_camera.position = CAM_BASE_POS
	add_child(_camera)
	_camera.look_at(CAM_BASE_LOOK, Vector3.UP)

	var rig_dict: Dictionary = DioramaBuilder.build_fp_hand_rig()
	_hand_rig = rig_dict["root"]
	_fingers = rig_dict["fingers"]
	_held_bait = rig_dict["bait"]
	GameState.bait_throw_started.connect(_start_swing)
	_camera.add_child(_hand_rig)
	var left_dict: Dictionary = DioramaBuilder.build_fp_left_hand_rig()
	_left_rig = left_dict["root"]
	_left_fingers = left_dict["fingers"]
	_left_bait = left_dict["bait"]
	_left_rig.visible = false
	_camera.add_child(_left_rig)
	for i in 2:
		var extra_mi := MeshInstance3D.new()
		extra_mi.visible = false
		_hand_rig.add_child(extra_mi)
		_right_extra.append(extra_mi)

	_parcel_rig = DioramaBuilder.build_fp_parcel_rig()
	_camera.add_child(_parcel_rig)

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

func _enter_hallway_mode() -> void:
	_leave_desk()
	_fp_pos = HALLWAY_SPAWN_POS
	_fp_yaw = 0.285
	_fp_pitch = -0.018
	_camera.fov = 65.0
	_home_entered_room = false
	_home_carrying_parcel = false
	_home_parcels_on_desk = false
	_home_door_open = 0.0
	_home_entry_t = -1.0
	_focused_target_id = ""
	_hud.set_room_state(false, false)
	_hud.set_room_interact_prompt("")
	if not DisplayServer.get_name().contains("headless"):
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_sync_visuals()

## ADR-025: sit at the desk. Hallway nights blend in from the entry pose.
func _enter_desk_seat(instant := false) -> void:
	_desk_seated = true
	_sleep_t = -1.0
	_home_entered_room = true
	_home_entry_t = -1.0
	_seat_from = _camera.global_transform
	_seat_blend = 1.0 if instant else 0.0
	_focused_target_id = ""
	_hud.set_room_interact_prompt("")
	if not DisplayServer.get_name().contains("headless"):
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_desk_zoom = 0.0
	_desk_zoom_to = 0.0
	_set_desk_hover("")
	_desk_laptop.open_lid()
	_desk_laptop.set_powered(true)
	_hud.show_desk(true)
	_hud.set_desk_focus(false)
	_sync_visuals()

func _leave_desk() -> void:
	_desk_seated = false
	_sleep_t = -1.0
	_desk_zoom = 0.0
	_desk_zoom_to = 0.0
	_set_desk_hover("")
	if _desk_laptop:
		_desk_laptop.set_powered(false)
	_hud.show_desk(false)

## LAPTOP_FOCUS ⇄ DESK_OVERVIEW (0.25s). Optional tab opens on the laptop first.
func _set_desk_zoom(on: bool, tab := "") -> void:
	if not _desk_seated or _sleep_t >= 0.0:
		return
	if tab != "":
		_hud.laptop_os().tab = tab
		_hud.laptop_os().refresh()
	if on == (_desk_zoom_to > 0.5):
		return
	_desk_zoom_to = 1.0 if on else 0.0
	_set_desk_hover("")
	_hud.set_desk_focus(on)
	Sfx.play_ui_click()

const DESK_PICKS := ["laptop", "box", "bag", "bed", "ramen", "calendar"]

func _desk_node(id: String) -> Node3D:
	match id:
		"laptop": return _desk_laptop
		"box": return _home_refs.get("desk_box", null)
		"bag": return _home_refs.get("desk_bag", null)
		"bed": return _home_refs.get("desk_bed", null)
		"ramen": return _home_refs.get("desk_ramen", null)
		"calendar": return _home_refs.get("desk_calendar", null)
	return null

func _desk_aabb(id: String, n: Node3D) -> AABB:
	if id != "box" and _desk_aabbs.has(id):
		return _desk_aabbs[id]
	var a := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		if mi.mesh is PlaneMesh or (mi.mesh is QuadMesh and mi.get_parent() == n and mi.name.begins_with("@")):
			continue   # contact shadows
		var b: AABB = mi.global_transform * mi.get_aabb()
		a = b if first else a.merge(b)
		first = false
	if id != "box":
		_desk_aabbs[id] = a
	return a

func _desk_pick_at(pos: Vector2) -> String:
	var from := _camera.project_ray_origin(pos)
	var dir := _camera.project_ray_normal(pos)
	var best := ""
	var best_d := INF
	for id in DESK_PICKS:
		var n := _desk_node(id)
		if n == null or not n.is_visible_in_tree():
			continue
		var hit: Variant = _desk_aabb(id, n).intersects_ray(from, dir)
		if hit == null:
			continue
		var d: float = from.distance_to(hit)
		if id == "bed":
			d += 0.6   # desk items in front win over the big bed box
		if d < best_d:
			best_d = d
			best = id
	return best

func _set_desk_hover(id: String) -> void:
	_desk_hover = id
	var text := ""
	match id:
		"laptop": text = "노트북 화면 보기"
		"bag": text = "먹이 가방 — 노트북에서 내일 가방 싸기"
		"box":
			var pm: Dictionary = GameState.get_parcel_box_model()
			text = "택배 상자 뜯기 (%d개)" % (int(pm.badge) + int(pm.unboxed_waiting) + (1 if not GameState.active_rat_choice.is_empty() else 0))
		"bed": text = "침대에 누워 잠들기 — 내일 출격!" if GameState.can_sleep_and_go_park() else "잠들기 (먼저 택배·가방 정비를 끝내세요)"
		"ramen": text = "다 먹은 컵라면 용기"
		"calendar": text = "벽면 월세 달력"
	_hud.set_desk_hint(text)

func _desk_click(id: String) -> void:
	match id:
		"laptop": _set_desk_zoom(true)
		"bag": _set_desk_zoom(true, "bag")
		"box":
			Sfx.play_box_open()
			_set_desk_hover("")
			_hud.open_parcel_modal()
		"bed": _request_desk_sleep()
		"ramen":
			Sfx.play_ui_click()
			_hud.show_room_flavor_line("어제 먹다 남긴 컵라면 용기... 국물 한 방울까지 완벽히 비웠다.")
		"calendar":
			Sfx.play_ui_click()
			_hud.show_room_flavor_line("월세 마감 D-5… 빨리 비둘기 999,999,999마리 모아서 구포구청 점령해야 하는데…")

func _request_desk_sleep() -> void:
	if _sleep_t >= 0.0 or GameState.phase != GameState.Phase.HOME_PREP:
		return
	if not GameState.can_sleep_and_go_park():
		var lm: Dictionary = GameState.get_laptop_model()
		var why: String = "먼저 책상 옆 택배 상자를 열어 주세요!" if int(lm.parcel_badge) > 0 or int(lm.unboxed_waiting) > 0 or lm.has_rat_choice else ("내일 가방을 먼저 챙겨 주세요!" if str(lm.sleep_note) == "" else str(lm.sleep_note))
		_hud.desk_notify(why)
		Sfx.play_ui_click()
		return
	_sleep_t = 0.0
	_seat_from = _camera.global_transform
	_desk_zoom_to = 0.0
	_hud.set_desk_focus(false)
	_set_desk_hover("")
	_desk_laptop.close_lid()

func _update_desk_seat(delta: float) -> void:
	var vp_size := get_viewport().get_visible_rect().size
	var m := get_viewport().get_mouse_position()
	var nx := clampf(m.x / maxf(1.0, vp_size.x) * 2.0 - 1.0, -1.0, 1.0)
	var ny := clampf(m.y / maxf(1.0, vp_size.y) * 2.0 - 1.0, -1.0, 1.0)
	var calm := 1.0 - smoothstep(0.0, 1.0, _desk_zoom)
	_look_offset = _look_offset.lerp(Vector2(nx, ny) * calm, clampf(delta * 2.4, 0.0, 1.0))
	# seated head: small parallax in the middle, turns toward the edges (bed on the left)
	var turn := signf(_look_offset.x) * (absf(_look_offset.x) * 0.12 + smoothstep(0.5, 1.0, absf(_look_offset.x)) * DESK_HEAD_YAW)
	var seat := Transform3D.IDENTITY.translated(DESK_CAM_POS).looking_at(DESK_CAM_LOOK, Vector3.UP)
	seat.basis = Basis(Vector3.UP, -turn) * seat.basis
	seat.basis = seat.basis * Basis(Vector3.RIGHT, -_look_offset.y * 0.06)
	# hover lift on desk objects
	for id in DESK_PICKS:
		var n := _desk_node(id)
		if n == null or id == "bed":
			continue
		if not _desk_scales.has(id):
			_desk_scales[id] = n.scale
		var target: Vector3 = _desk_scales[id] * (1.07 if id == _desk_hover else 1.0)
		n.scale = n.scale.lerp(target, clampf(delta * 14.0, 0.0, 1.0))
	if _sleep_t >= 0.0:
		_sleep_t += delta
		# 0.00-0.35 lid closes · 0.35-0.95 turn and fall onto the bed · 0.95-1.2 fade
		var p := smoothstep(0.35, 0.95, _sleep_t)
		var bed := Transform3D.IDENTITY.translated(BED_CAM_POS).looking_at(BED_CAM_LOOK, Vector3.UP)
		var drop := sin(p * PI) * 0.18
		var xf := _seat_from.interpolate_with(bed, p)
		xf.origin.y += drop
		_camera.global_transform = xf
		_camera.fov = lerpf(_camera.fov, 60.0, clampf(delta * 4.0, 0.0, 1.0))
		_hud.set_cinematic_fade(smoothstep(0.92, 1.2, _sleep_t))
		if _sleep_t >= 0.5 and _sleep_t - delta < 0.5:
			Sfx.play_pocket()
		if _sleep_t >= 1.2:
			_leave_desk()
			GameState.sleep_and_start_next_day()
			var tw := create_tween()
			tw.tween_interval(0.15)
			tw.tween_method(_hud.set_cinematic_fade, 1.0, 0.0, 0.45)
		return
	_desk_zoom = move_toward(_desk_zoom, _desk_zoom_to, delta / DESK_ZOOM_TIME)
	var z := smoothstep(0.0, 1.0, _desk_zoom)
	var view := seat
	if z > 0.0:
		view = seat.interpolate_with(_desk_laptop.focus_transform(DESK_FOV, vp_size.x / maxf(1.0, vp_size.y)), z)
	if _seat_blend < 1.0:
		_seat_blend = minf(1.0, _seat_blend + delta / 0.6)
		_camera.global_transform = _seat_from.interpolate_with(view, smoothstep(0.0, 1.0, _seat_blend))
	else:
		_camera.global_transform = view
	_camera.fov = lerpf(_camera.fov, DESK_FOV, clampf(delta * 6.0, 0.0, 1.0))

## ADR-028 rev. A desk input: 3D objects are clicked directly; while zoomed in, mouse
## events go onto the laptop display (SubViewport) and right-click / ESC / a click
## outside the display zoom back out.
func _desk_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _hud.is_modal_blocking():
			_hud.close_room_popups()
		elif _desk_zoom_to > 0.5:
			_set_desk_zoom(false)
		else:
			_hud.toggle_settings()
		return
	if _sleep_t >= 0.0 or _hud.is_modal_blocking():
		return
	if _desk_zoom_to > 0.5:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_set_desk_zoom(false)
			return
		if _desk_zoom < 0.98:
			return
		if event is InputEventMouse:
			if _desk_laptop.forward(event, _camera):
				return
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_set_desk_zoom(false)
			return
		_desk_laptop.forward(event, _camera)
		return
	if event is InputEventMouseMotion:
		var id := _desk_pick_at(event.position)
		if id != _desk_hover:
			_set_desk_hover(id)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := _desk_pick_at(event.position)
		if id != "":
			_desk_click(id)

func _on_room_popup_closed() -> void:
	if _desk_seated:
		_sync_visuals()
		return
	if GameState.phase == GameState.Phase.HOME_PREP and not GameState.title_active and not _hud.is_modal_blocking():
		if not DisplayServer.get_name().contains("headless"):
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_sync_visuals()

func _show_food(food: Dictionary) -> void:
	Bait.apply(_held_bait,food.id)
	var flat: bool = food.id in ["bread_white","snack_chips","snack_shrimp","feed_cheese"]
	_held_bait.rotation_degrees = Vector3(27 if flat else 10,-15,-6)
	_held_bait.position = Vector3(0,.045 if flat else .07,.01)
	_held_bait.scale = Vector3.ONE * 1.12
	if _is_pack(food) and _left_bait != null:
		# SB-02 ①: 밀봉 봉지(Held)는 왼손이 세워 쥐고, 앞면(+Z)이 카메라를 본다
		Bait.apply_part(_left_bait,food.id,"Held")
		_left_part = "Held"
		_left_bait.visible = true
		_left_bait.rotation_degrees = PACK_L_ROT
		_left_bait.position = PACK_L_POS
		_left_bait.scale = Vector3.ONE * PACK_SCALE
	elif food.family == "bread" and _left_bait != null:
		# 통빵(Held)은 왼손이 감싸 받친다. 찢기 축 +X(Right/Chunk 쪽)가 오른손을 향한다
		Bait.apply_part(_left_bait,food.id,"Held")
		_left_part = "Held"
		_left_bait.visible = true
		_left_bait.rotation_degrees = Vector3(8,14,-4)
		_left_bait.position = Vector3(.01,.06,.0)
		_left_bait.scale = Vector3.ONE * 1.25

func _sync_visuals() -> void:
	if _held_bait != null:
		if _throw.is_empty():
			_show_food(IncData.BAITS[0] if GameState.intro_throw_pending else GameState.get_selected_bait_def())
			_held_bait.visible = not _intro_throw_in_flight and (GameState.intro_throw_pending or GameState.get_remaining_baits_count()>0)
		_hand_rig.visible = GameState.phase == GameState.Phase.PARK_DAY and not GameState.title_active and not _hud.is_modal_blocking()
		if _left_rig != null and not _hand_rig.visible:
			_left_rig.visible = false

	if _parcel_rig != null:
		_parcel_rig.visible = (GameState.phase == GameState.Phase.HOME_PREP and _home_carrying_parcel)

	if _home_refs.has("desk_chair"):
		# we sit on it: the chair (and its jacket) would fill the seated view
		(_home_refs["desk_chair"] as Node3D).visible = not _desk_seated
	if _home_refs.has("desk_box"):
		var pm: Dictionary = GameState.get_parcel_box_model()
		var box: Node3D = _home_refs["desk_box"]
		box.visible = _desk_seated and (pm.visible or not GameState.active_rat_choice.is_empty())
		var n: int = int(pm.badge) + int(pm.unboxed_waiting) + (1 if not GameState.active_rat_choice.is_empty() else 0)
		(_home_refs["desk_box_badge"] as Label3D).text = str(n)
	# 복도 문 앞 택배 vs 방 안 책상 위 택배 3D 동기화!
	var p_cnt: int = GameState.get_home_parcel_count()
	if _home_refs.has("hall_parcels"):
		var hp_nodes: Array = _home_refs["hall_parcels"]
		var show_in_hall: bool = (not _home_entered_room and not _home_carrying_parcel)
		for i in range(hp_nodes.size()):
			var pn: Node3D = hp_nodes[i]
			if pn != null:
				pn.visible = show_in_hall and (i < p_cnt)
	if _home_refs.has("desk_parcels"):
		var dp_nodes: Array = _home_refs["desk_parcels"]
		for i in range(dp_nodes.size()):
			var dn: Node3D = dp_nodes[i]
			if dn != null:
				dn.visible = _home_parcels_on_desk and (i < p_cnt)

func _on_phase_changed(new_phase: int) -> void:
	_throw = {}
	_feed_follow = 0.0
	_camera.fov = 60.0
	_home_refs.root.visible = new_phase == GameState.Phase.HOME_PREP
	if new_phase == GameState.Phase.HOME_PREP:
		_swarm.clear_park_fx()
		if not GameState.title_active:
			if GameState.home_use_hallway_cutscene:
				_enter_hallway_mode()
			else:
				_enter_desk_seat(true)
	else:
		_leave_desk()
		if not DisplayServer.get_name().contains("headless"):
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_hud.set_room_interact_prompt("")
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
			_sky_mat.sky_top_color = Color("#0f152b")
			_sky_mat.sky_horizon_color = Color("#1d2847")
			_sun.light_color = Color("#8fa8d6")
			_sun.light_energy = 0.18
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
	if _hud and _hud.market_input_locked():
		return
	if GameState.title_transitioning:
		if (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) or (event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_SPACE):
			GameState.finish_title_transition()
		return

	if GameState.title_active:
		return

	# === 복도 & 3D 자취방 1인칭 시점 회전 + [클릭 / E] 상호작용! ===
	if GameState.phase == GameState.Phase.HOME_PREP and _desk_seated:
		_desk_input(event)
		return
	if GameState.phase == GameState.Phase.HOME_PREP:
		if _hud.is_modal_blocking():
			if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
				_hud.close_room_popups()
			return

		if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			var mm: InputEventMouseMotion = event
			_fp_yaw -= mm.relative.x * 0.0028
			_fp_pitch = clampf(_fp_pitch - mm.relative.y * 0.0026, -1.05, 0.95)
			return

		if event is InputEventKey:
			var ke: InputEventKey = event
			if ke.pressed and not ke.echo:
				if ke.keycode == KEY_ESCAPE:
					if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
						Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
					else:
						_hud.toggle_settings()
					return
				if ke.keycode == KEY_E or ke.keycode == KEY_SPACE:
					_trigger_home_interaction()
					return

		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
					Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
					if _focused_target_id != "":
						_trigger_home_interaction()
				else:
					_trigger_home_interaction()
				return
		return

	# === 공원 낮 노-조준 간편 투척! ===
	# UI v2.4: 공원에서도 ESC = 게임 메뉴(설정 · 영구 업그레이드 · 도감) 토글 / 팝업 열려 있으면 닫기
	if GameState.phase == GameState.Phase.PARK_DAY and event is InputEventKey:
		var ek: InputEventKey = event
		if ek.pressed and not ek.echo and ek.keycode == KEY_ESCAPE:
			if _hud.is_modal_blocking():
				_hud.close_room_popups()
			else:
				_hud.toggle_settings()
			return

	if _hud.is_modal_blocking():
		return

	var trigger_throw: bool = false
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			trigger_throw = true
			# ADR-026: clicking a bench bait swaps the selected bait instead of throwing.
			if GameState.phase == GameState.Phase.PARK_DAY and not GameState.intro_throw_pending and _bench_baits.try_click(_camera, mb.position):
				return
	elif event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo and ke.keycode == KEY_SPACE:
			trigger_throw = true

	if trigger_throw and GameState.phase == GameState.Phase.PARK_DAY:
		if GameState.intro_throw_pending:
			_attempt_intro_bread_throw()
		else:
			_attempt_park_throw()

func _trigger_home_interaction() -> void:
	if _home_entry_t >= 0.0 or _focused_target_id == "":
		return
	match _focused_target_id:
		"hall_door":
			# 문을 누르면: 택배 집어듦 → 문 열고 입장 → 문 근처에 내려놓기 → 문 닫기까지 자동 연출!
			# ADR-009: 택배 판정은 GameState 단일 API (쥐 2택1 포함) + 입실 연출 동안 입력 잠금
			_home_entry_has_parcels = GameState.begin_home_entry()
			_home_carrying_parcel = false
			_home_entry_picked_sfx = false
			_home_entry_dropped_sfx = false
			_home_entry_closed_sfx = false
			_home_entry_start = _fp_pos
			_home_entry_t = 0.0
			_hud.set_room_interact_prompt("")
			_sync_visuals()
		"room_parcel":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			_hud.open_room_popup("parcel")
		"room_bag":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			_hud.open_room_popup("bag")
		"room_rack":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			_hud.open_room_popup("rack")
		"room_bed":
			if GameState.can_sleep_and_go_park():
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
				Sfx.play_ui_click()
				GameState.sleep_and_start_next_day()
			else:
				_hud.notify_room_sleep_blocked()
		"prop_ramen":
			Sfx.play_ui_click()
			_hud.show_room_flavor_line("어제 먹다 남긴 컵라면 용기... 국물 한 방울까지 완벽히 비웠다.")
		"prop_laptop":
			Sfx.play_ui_click()
			_hud.show_room_flavor_line("[채용포털] 서류 불합격 47건… 오늘은 새로고침 안 하는 게 정신건강에 좋다.")
		"prop_calendar":
			Sfx.play_ui_click()
			_hud.show_room_flavor_line("월세 마감 D-5… 빨리 비둘기 999,999,999마리 모아서 구포구청 점령해야 하는데…")
		"prop_trash":
			Sfx.play_ui_click()
			_hud.show_room_flavor_line("구겨진 자기소개서가 수북하다. '귀사의 무궁한 발전을 기원합니다…'")

func _attempt_intro_bread_throw() -> void:
	if _intro_throw_in_flight:
		return
	_intro_throw_in_flight = true
	_start_swing({"bait_def": IncData.BAITS[0], "is_last": false, "intro": true})

func _attempt_park_throw() -> void:
	# 칸수만큼 클릭: 왼손에 토막이 남아 있으면 새 빵을 꺼내지 않고 다음 토막을 뜯는다
	if _next_bread_click():
		return
	if GameState.intro_throw_pending:
		_attempt_intro_bread_throw()
		return
	GameState.begin_park_throw()

func _start_swing(ctx: Dictionary) -> void:
	if _swarm.has_held():
		_swarm.release_held(_left_bait.global_position)
	_left_released = false
	_throw = ctx
	_plan = []
	if ctx.bait_def.family == "bread":
		_plan = _bread_plan(ctx.bait_def, int(ctx.get("pieces",1)))
		_click = 0
		_begin_click()
	_elapsed = 0.0
	_released = false
	_unlocked = false
	_reloaded = false
	_splits = 0
	_show_food(ctx.bait_def)
	# 빵은 왼손이 통빵을 들고 오른손은 찢는 순간에만 조각을 쥔다 (봉지 과자도 왼손이 봉지를 든다)
	_held_bait.visible = ctx.bait_def.family != "bread" and not _is_pack(ctx.bait_def)

## ADR-029 · SB-01 §1.1 빵 클릭 분할 — 1칸=1클릭 · 2칸=2클릭 · 3칸=3클릭.
## 클릭 단계(step): mode = series(1칸 3연속 꼬집기) · tear(반/토막 찢기) · take(왼손 잔여 통째로 집기)
## left = 찢은 뒤 왼손에 남는 파츠, right = 오른손이 쥐는 파츠, pinch = series의 Pinch1~3.
func _bread_plan(food: Dictionary, pieces: int) -> Array:
	var size := int(food.size)
	var steps: Array = []
	if size <= 1:
		steps.append({"mode":"series","left":"Remainder","right":"Pinch3","pinch":["Pinch1","Pinch2","Pinch3"],"after":["Torn","TornTwice","Remainder"]})
	elif size == 2:
		steps.append({"mode":"tear","left":"Left","right":"Right"})
	else:
		steps.append({"mode":"tear","left":"TwoThird","right":"Chunk"})
		steps.append({"mode":"tear","left":"Third","right":"Mid"})
	# 헬스장 민소매·식빵 클립의 덤 조각: 왼손 파츠는 그대로, 오른손이 Bite를 뜯는다
	while steps.size() < pieces - 1:
		steps.append({"mode":"tear","left":steps[-1].left,"right":"Bite"})
	if steps.size() < pieces:
		steps.append({"mode":"take","left":"","right":steps[-1].left})
	elif pieces <= 1:
		steps[0]["left_flick"] = true   # 1칸: 왼손 Remainder도 0.14s 뒤 휙!
	return steps.slice(0, maxi(pieces, 1))

func _bread_step() -> Dictionary:
	return _plan[_click] if _click < _plan.size() else {}

func _bread_clicks_left() -> int:
	if _throw.is_empty() or _plan.is_empty():
		return 0
	return _plan.size() - 1 - _click

func _begin_click() -> void:
	_elapsed = 0.0
	_released = false
	_left_released = false
	_splits = 0
	_click_on = true
	_click_idle = 0.0
	_reloaded = false

## 왼손 파츠 위의 한 점(파츠 중심 윗면)을 카메라 로컬 좌표로
func _left_point(id: String, part: String, up := .02) -> Vector3:
	var c := Bait.part_center(id, part if part != "" else "Held")
	return _left_rig.transform * (_left_bait.transform * c) + Vector3(0, up, 0)

## 찢김 순간: 왼손이 쥔 파츠를 그 자리 그대로(팝 0%) 오른손으로 넘긴다
func _hand_over(id: String, part: String, node: MeshInstance3D) -> void:
	Bait.apply_part(node, id, part)
	node.visible = true
	node.transform = _hand_rig.global_transform.affine_inverse() * _left_bait.global_transform

func _right_nodes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = [_held_bait]
	out.append_array(_right_extra)
	return out

func _animate_tear(delta: float, food: Dictionary, k: int, extra := Vector3.ZERO) -> void:
	var active := not _throw.is_empty() and not _plan.is_empty()
	var step := _bread_step() if active else {}
	var running := active and _click_on
	var sc := 1.0 + .15*k
	var mode: String = step.get("mode","tear")
	var t_reach := (.04 if mode == "series" else .05)*sc
	var t_grab := (.18 if mode == "series" else (.06 if mode == "take" else .07))*sc
	var t0 := t_reach
	var t1 := t0 + t_grab
	var t2 := t1 + .03
	var t3 := t2 + .05*sc
	var t_snap := .085*sc
	var t_rel := t3 + .6*t_snap
	var t4 := t3 + t_snap
	var left_flick := bool(step.get("left_flick", false))
	var t_lrel := t_rel + TEAR_L_GAP
	var final := active and _click >= _plan.size() - 1
	var t_end := (t_lrel if left_flick else t_rel) + .1
	var e := 0.0
	if running:
		_elapsed += delta
		e = _elapsed
	elif active:
		_click_idle += delta
	_hand_lag = _hand_lag.lerp(_look_offset,1.0-exp(-9.0*delta))
	var offset := _look_offset - _hand_lag
	var sway := Vector3(-offset.x*.06, sin(_time*2.0)*.008 + offset.y*.05 - k*.012, 0) + extra
	# --- 왼손: 빵을 감싸 받친다 ---
	var lpos := TEAR_L_REST + sway
	var lrot := TEAR_L_ROT + Vector3(0,0,-_look_offset.x*3)
	var lopen := 0.0
	var pull := clampf((e-t0)/t_grab,0,1) if running else 0.0
	var pe := 1.0-pow(1.0-pull,3)
	if mode != "take":
		lrot.z -= 11.0*sin(PI*pull)
		lpos.x -= .018*pe
	if running and left_flick:
		var lw := smoothstep(t_lrel-.1,t_lrel-.02,e)*(1.0-smoothstep(t_lrel-.02,t_lrel,e))
		var ls := smoothstep(t_lrel-.035,t_lrel+.06,e)
		var lback := smoothstep(t_lrel+.06,t_end+.2,e)
		lpos += Vector3(.0,-.025,.04)*lw + Vector3(.06,.1,-.2)*ls*(1.0-lback)
		lrot += Vector3(-14,0,0)*lw + Vector3(34,-8,-10)*ls*(1.0-lback)
		lopen = smoothstep(t_lrel-.02,t_lrel+.03,e)*(1.0-lback)
	if running and final and mode == "take":
		# 마지막 토막을 넘겨준 왼손은 살짝 펴진다
		lopen = .45*smoothstep(t0+.3*t_grab, t1, e)
	_left_rig.position = lpos
	_left_rig.rotation_degrees = lrot
	# --- 오른손: 손등 위(오버그립) 엄지·검지 꼬집기 ---
	var id: String = food.id
	var next_part: String = step.get("right","Right") if active else ("Pinch1" if int(food.size) <= 1 else ("Right" if int(food.size) == 2 else "Chunk"))
	if mode == "series" and active:
		next_part = step.pinch[mini(_splits,2)]
	var grab := _left_point(id, next_part, .03) + Vector3(.012,0,0)
	var hover := grab + TEAR_R_HOVER - Vector3(.02,.028,0)
	var target := hover
	var rrot := TEAR_R_ROT + Vector3(0,0,-_look_offset.x*3)
	var ropen := .75
	if running:
		var reach := 1.0-pow(1.0-clampf(e/t_reach,0,1),2)
		target = hover.lerp(grab,reach)
		ropen = lerpf(.75,.0,smoothstep(.45,1.0,reach))
		var pulled := grab + Vector3(.1,.045,.025)
		if mode == "series":
			# 톡톡톡: 꼬집어 당겼다가 다음 자리로 돌아오기 ×3
			var sub := pull*3.0
			var j := mini(int(sub),2)
			var u := sub - j if pull < 1.0 else 1.0
			var tug := sin(PI*clampf(u/.8,0,1)) if j < 2 else 1.0-pow(1.0-u,3)
			var tug_to := grab + Vector3(.06,.035,.02)*(1.0 + j*.25)
			target = target.lerp(tug_to, tug if e >= t0 else 0.0)
			ropen = lerpf(ropen, .35, (1.0-tug)*float(j<2 and e>=t0)) if e >= t0 else ropen
			pulled = tug_to if pull >= 1.0 else pulled
			rrot.z += 14.0*tug
			if pull >= 1.0:
				target = tug_to
		else:
			target = target.lerp(pulled,pe)
			rrot.z += (10.0 if mode == "take" else 26.0)*pe
		var wind := smoothstep(t2,t3,e)
		var snap := clampf((e-t3)/t_snap,0,1)
		var se := 1.0-pow(1.0-snap,3)
		var base_pull := target if mode == "series" else pulled
		var wound := base_pull + Vector3(.025,.055,.07)
		var flung := base_pull + Vector3(-.03,.1,-.26)
		if snap <= 0:
			target = target.lerp(wound,wind)
			rrot.x -= 28.0*wind
		else:
			target = wound.lerp(flung,se)
			rrot.x += lerpf(-28.0,38.0,se)
			rrot.z -= 14.0*se
			ropen = smoothstep(.5,.75,snap)
		var back := smoothstep(t4,t_end+.22,e)
		if back > 0:
			target = target.lerp(hover,back)
			rrot = rrot.lerp(TEAR_R_ROT,back)
			ropen = lerpf(ropen,.75,back)
	# 장전(마지막 클릭 뒤): 양손이 화면 아래로 내려갔다가 새 빵을 들고 올라온다
	var reload_t := clampf((e-t_end)/.26,0,1) if running and final else 0.0
	if reload_t > 0:
		var last := bool(_throw.get("is_last",false))
		var dip := sin(PI*reload_t) if not last else smoothstep(0,1,reload_t)
		var drop := Vector3(0,-(.65 if last else .3)*dip,.05*dip)
		_left_rig.position += drop
		target += drop
		if reload_t >= .5 and not _reloaded:
			_reloaded = true
			_left_part = "Held"
			_show_food(GameState.get_selected_bait_def())
	_left_fingers.hold_food(lopen,mini(k,1))
	_fingers.pinch(ropen)
	_hand_rig.rotation_degrees = rrot
	var pinch_local := _hand_rig.to_local(_fingers.pinch_point())
	_hand_rig.position = target - _hand_rig.basis*pinch_local
	# --- 찢김 순간: 왼손 파츠 스왑 + 오른손이 그 자리 그대로 받아 쥔다 (증발 0) ---
	if running:
		var marks: Array = [.2,.53,.86] if mode == "series" else ([.3] if mode == "take" else [.35])
		while _splits < marks.size() and pull >= marks[_splits]:
			var right_part: String = step.pinch[_splits] if mode == "series" else str(step.right)
			var node: MeshInstance3D = _right_nodes()[mini(_splits,2)]
			_hand_over(id, right_part, node)
			_left_part = str(step.after[_splits]) if mode == "series" else str(step.left)
			if _left_part != "":
				Bait.apply_part(_left_bait, id, _left_part)
			if mode != "take":
				Sfx.play_bread_tear()
				_spawn_tear_crumbs(id, grab + Vector3(.015,.0,0), food.color)
			_splits += 1
	# --- 방출 ---
	var release_now := false
	if running and not _released and e >= t_rel:
		release_now = true
		_released = true
		Sfx.play_scatter("bread",k)
		var origin := _held_bait.global_transform * Bait.part_center(id, "Bite")
		for n in _right_nodes():
			if n.visible:
				origin = n.global_transform * Bait.part_center(id, str(step.right))
				break
		if _click == 0:
			if _throw.get("intro",false):
				_swarm.launch_intro_throw(origin,true)
			else:
				_swarm.launch_bait_throw(_throw,origin,true)
		else:
			_swarm.release_next(origin)
	if running and left_flick and _released and not _left_released and e >= t_lrel:
		_left_released = true
		Sfx.play_scatter("bread",maxi(k-1,0))
		_swarm.release_next(_left_bait.global_transform * Bait.part_center(id, _left_part))
		_left_part = ""
	if running:
		var kick := clampf((e-t_rel)/.18,0,1)
		var rise := smoothstep(t2,t3,e)*(1.0-smoothstep(t3,t4,e))
		_camera.rotate_object_local(Vector3.RIGHT,deg_to_rad(.8*rise-Bait.PUNCH[k]*sin(PI*kick)*(1-kick)*1.3))
		if _click == 0 and not _unlocked and _released and e >= Bait.LOCK[k]:
			_unlocked = true
			if _throw.has("throw_id"):
				GameState.unlock_park_throw(_throw.throw_id)
	_update_tear_crumbs(delta)
	var show := not _hud.is_modal_blocking() and (active or GameState.intro_throw_pending or GameState.get_remaining_baits_count()>0)
	_hand_rig.visible = show
	_left_rig.visible = show
	if _released or not running:
		for n in _right_nodes():
			n.visible = false
	if not running and _left_part == "Held":
		Bait.apply_part(_left_bait, id, "Held")
	_left_bait.visible = _left_part != "" and not (_reloaded and (bool(_throw.get("is_last",false)) or GameState.get_remaining_baits_count()<=0))
	if running and not final and e >= t_end + .22 and not release_now:
		_click_on = false   # 다음 클릭까지 왼손 잔여 토막을 쥔 채 대기
	if running and final and reload_t >= 1 and not release_now:
		_throw = {}
		_plan = []
		_click_on = false
		_sync_visuals()
	# 하루 마지막 먹이: 정산이 끝났는데 손에 토막이 남아 있으면 손이 알아서 마저 뿌린다
	if active and not _click_on and _bread_clicks_left() > 0 and GameState.day_finish_pending and _click_idle > .6:
		_next_bread_click()

func _is_pack(food: Dictionary) -> bool:
	return str(food.get("id","")) == "snack_shrimp" and Bait.has_part(str(food.id), "Open")

## 왼손 봉지(left bait) 로컬 좌표 → 카메라 로컬
func _left_bait_point(p: Vector3) -> Vector3:
	return (_hand_rig.get_parent() as Node3D).to_local(_left_bait.to_global(p))

## SB-02 ① snack_shrimp: 1클릭에 개봉(Held→Open+Strip) → 한 움큼 쥐기 → 부채꼴 휙!
func _animate_pack(delta: float, food: Dictionary, k: int) -> void:
	var active := not _throw.is_empty()
	var id: String = food.id
	var e := 0.0
	if active:
		_elapsed += delta
		e = _elapsed
	_hand_lag = _hand_lag.lerp(_look_offset,1.0-exp(-9.0*delta))
	var offset := _look_offset - _hand_lag
	var sway := Vector3(-offset.x*.06, sin(_time*2.0)*.008 + offset.y*.05, 0)
	var T: Dictionary = PACK_T
	# --- 왼손: 봉지 파지 → 뜯길 때 반동 4° → 15° 앞으로 기울여 입구를 연다 → 빈 봉지 내리기 ---
	var lpos := TEAR_L_REST + sway
	var lrot := TEAR_L_ROT + Vector3(0,0,-_look_offset.x*3)
	var tear := clampf((e-T.pinch)/(T.tear-T.pinch),0,1) if active else 0.0
	var te := 1.0-pow(1.0-tear,3)
	lrot.z -= 4.0*sin(PI*tear)
	lpos.x -= .012*te
	var tilt := smoothstep(T.tear, T.dip, e) if active else 0.0
	lrot.x += 15.0*tilt
	lpos += Vector3(.02,.03,-.02)*tilt
	_left_rig.position = lpos
	_left_rig.rotation_degrees = lrot
	# --- 오른손: 절취선 모서리 꼬집기 → 우상단으로 찌익 → 입구로 쏙 → 쥐고 휙 ---
	var top_y := .1075
	var corner := _left_bait_point(Vector3(.07, top_y - .012, .0))
	var hover := corner + Vector3(.05,.04,.0)
	var mouth := _left_bait_point(Vector3(.0, top_y - .02, .0))
	var inside := _left_bait_point(Vector3(.0, top_y - .075, .0))
	var target := hover
	var rrot := TEAR_R_ROT + Vector3(0,0,-_look_offset.x*3)
	var ropen := .75
	if active:
		var reach := smoothstep(0, T.pinch, e)
		target = hover.lerp(corner, reach)
		ropen = lerpf(.75, .0, smoothstep(.5,1.0,reach))
		var torn_to := corner + Vector3(.15,.07,-.02)
		target = target.lerp(torn_to, te)
		rrot.z += 22.0*te
		# 입구로: 뜯은 띠를 놓고(ropen↑) 손끝을 봉지 안으로
		var to_mouth := smoothstep(T.tear, T.tear + .05, e)
		var dip := smoothstep(T.tear + .04, T.dip, e)
		var up := smoothstep(T.dip, T.grab, e)
		if to_mouth > 0:
			target = torn_to.lerp(mouth + Vector3(.0,.04,.0), to_mouth)
			ropen = lerpf(ropen, .7, to_mouth*(1.0-dip))
			rrot.z -= 22.0*to_mouth
		if dip > 0:
			target = target.lerp(inside, dip*(1.0-up))
			ropen = lerpf(ropen, .0, dip)
		if up > 0:
			var lifted := mouth + Vector3(.03,.08,.0)
			target = inside.lerp(lifted, up)
			rrot.x -= 26.0*up
		# 손목 스냅 부채꼴
		var snap := clampf((e-T.grab)/(T.end-T.grab),0,1)
		if snap > 0:
			var se := 1.0-pow(1.0-snap,3)
			var lifted2 := mouth + Vector3(.03,.08,.0)
			target = lifted2.lerp(lifted2 + Vector3(-.03,.11,-.28), se)
			rrot.x += lerpf(-26.0, 40.0, se)
			rrot.z -= 16.0*se
			ropen = smoothstep(.45,.75,snap)
		var back := smoothstep(T.end, T.end + .2, e)
		if back > 0:
			target = target.lerp(hover, back)
			rrot = rrot.lerp(TEAR_R_ROT, back)
			ropen = lerpf(ropen, .75, back)
	# 장전: 빈 봉지를 아래로 쓱 → 다음 먹이
	var reload_t := clampf((e-T.end-.04)/.26,0,1) if active else 0.0
	if reload_t > 0:
		var last := bool(_throw.get("is_last",false))
		var dip2 := sin(PI*reload_t) if not last else smoothstep(0,1,reload_t)
		var drop := Vector3(0,-(.65 if last else .32)*dip2,.05*dip2)
		_left_rig.position += drop
		target += drop*.4
		if reload_t >= .5 and not _reloaded:
			_reloaded = true
			_show_food(GameState.get_selected_bait_def())
	_left_fingers.hold_food(.0, 1)
	_fingers.pinch(ropen)
	_hand_rig.rotation_degrees = rrot
	var pinch_local := _hand_rig.to_local(_fingers.pinch_point())
	_hand_rig.position = target - _hand_rig.basis*pinch_local
	# --- 찌익!: 봉지 Open 스왑 + 띠(Strip)는 오른손이 받아 들고 가다 날려 보낸다 ---
	var strip: MeshInstance3D = _right_extra[0] if not _right_extra.is_empty() else null
	if active and _splits == 0 and tear >= .25:
		_splits = 1
		_left_part = "Open"
		Bait.apply_part(_left_bait, id, "Open")
		if strip != null:
			_hand_over(id, "Strip", strip)
			strip.transform = _hand_rig.global_transform.affine_inverse() * _left_bait.global_transform
		Sfx.play_bread_tear()
		_spawn_tear_crumbs(id, corner, food.color)
	if active and _splits == 1 and e >= T.tear + .02 and strip != null and strip.visible:
		# 다 뜯은 띠: 손에서 놓여 우상단으로 날아가며 사라짐
		_splits = 2
		var fly := MeshInstance3D.new()
		Bait.apply_part(fly, id, "Strip")
		_camera.add_child(fly)
		fly.global_transform = strip.global_transform
		strip.visible = false
		_tear_crumbs.append({"node":fly,"vel":Vector3(.9,.45,.05),"life":.24,"spin":7.0})
	# 한 움큼: 손끝에 새우깡 1개가 보이다가 방출 순간 사라진다
	var grab_node: MeshInstance3D = _right_extra[1] if _right_extra.size() > 1 else null
	if grab_node != null:
		var showing: bool = active and e >= T.dip and not _released
		if showing and not grab_node.visible:
			Bait.apply_part(grab_node, id, "Bite")
			grab_node.transform = Transform3D(Basis.from_euler(Vector3(0, .4, .9)), pinch_local - Bait.part_center(id, "Bite"))
		grab_node.visible = showing
	# --- 방출 ---
	var release_now := false
	if active and not _released and e >= T.rel:
		release_now = true
		_released = true
		Sfx.play_scatter(food.family, k)
		var origin := _hand_rig.to_global(pinch_local)
		if _throw.get("intro",false):
			_swarm.launch_intro_throw(origin)
		else:
			_swarm.launch_bait_throw(_throw, origin)
		var o_local := _camera.to_local(origin)
		_spawn_tear_crumbs(id, o_local, food.color)
		_spawn_tear_crumbs(id, o_local, food.color)
	if active:
		var kick := clampf((e-T.rel)/.18,0,1)
		_camera.rotate_object_local(Vector3.RIGHT,deg_to_rad(-Bait.PUNCH[k]*sin(PI*kick)*(1-kick)*1.3))
		if not _unlocked and _released and e >= Bait.LOCK[k]:
			_unlocked = true
			if _throw.has("throw_id"):
				GameState.unlock_park_throw(_throw.throw_id)
	_update_tear_crumbs(delta)
	var show := not _hud.is_modal_blocking() and (active or GameState.get_remaining_baits_count()>0)
	_hand_rig.visible = show
	_left_rig.visible = show
	_held_bait.visible = false
	if not active and strip != null:
		strip.visible = false
	if not active:
		_splits = 0
		if _left_part != "Held":
			_left_part = "Held"
			Bait.apply_part(_left_bait, id, "Held")
	_left_bait.visible = _left_part != "" and not (_reloaded and (bool(_throw.get("is_last",false)) or GameState.get_remaining_baits_count()<=0))
	if active and reload_t >= 1 and not release_now:
		_throw = {}
		_splits = 0
		_sync_visuals()

func _next_bread_click() -> bool:
	if _bread_clicks_left() <= 0:
		return false
	if _click_on:
		var k := int(_throw.bait_def.size) - 1
		if not _released or _elapsed < Bait.LOCK[k]:
			return true   # 아직 이번 토막을 던지는 중: 입력만 삼킨다
	_click += 1
	_begin_click()
	return true

func _reset_bread_hold() -> void:
	if _throw.is_empty() or _plan.is_empty():
		return
	_throw = {}
	_plan = []
	_click_on = false
	_left_part = "Held"
	for n in _right_nodes():
		n.visible = false

func _spawn_tear_crumbs(id: String, at: Vector3, col: Color) -> void:
	for i in 4:
		var mi := MeshInstance3D.new()
		if not Bait.apply_part(mi, id, Bait.random_crumb(id)):
			mi.mesh = SphereMesh.new()
			(mi.mesh as SphereMesh).radius = .0045
			(mi.mesh as SphereMesh).height = .009
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = col.lightened(.3)
			mi.material_override = mat
		else:
			mi.scale = Vector3.ONE*randf_range(.35,.6)
		mi.position = at
		mi.rotation = Vector3(randf()*TAU, randf()*TAU, 0)
		_camera.add_child(mi)
		_tear_crumbs.append({"node":mi,"vel":Vector3(randf_range(-.25,.3),randf_range(.1,.4),randf_range(-.15,.1)),"life":.42,"spin":randf_range(-9,9)})

func _update_tear_crumbs(delta: float) -> void:
	for i in range(_tear_crumbs.size()-1,-1,-1):
		var c: Dictionary = _tear_crumbs[i]
		c.life -= delta
		c.vel.y -= 2.6*delta
		c.node.position += c.vel*delta
		c.node.rotation.x += c.get("spin",0.0)*delta
		if c.life <= 0:
			c.node.queue_free()
			_tear_crumbs.remove_at(i)

func _hide_hands() -> void:
	_hand_rig.visible = false
	if _left_rig != null:
		_left_rig.visible = false

func _animate_throw(delta: float) -> void:
	var active := not _throw.is_empty()
	var food: Dictionary = _throw.bait_def if active else GameState.get_selected_bait_def()
	var family: String = food.family
	var k := int(food.size) - 1
	if family == "bread":
		_animate_tear(delta, food, k)
		return
	if _is_pack(food):
		_animate_pack(delta, food, k)
		return
	_left_rig.visible = false
	var wind: float = Bait.WIND[k]
	var swing: float = Bait.SWING[k]
	var size_pitch := -8.0 if k == 2 else 0.0
	var bob := sin(_time*(1.6 if k == 2 else 2.2))*.01
	_hand_lag = _hand_lag.lerp(_look_offset,1.0-exp(-9.0*delta))
	var offset := _look_offset - _hand_lag
	var base := _hand_base_pos + Vector3(-offset.x*.08,bob-k*.02+offset.y*.07,0)
	var rot := Vector3(size_pitch,0,-_look_offset.x*4)
	var opened := 0.0
	var release_now := false
	if active:
		_elapsed += delta
		var pull := 1.0-pow(1.0-minf(1.0,_elapsed/wind),2)
		var u := clampf((_elapsed-wind)/swing,0,1)
		var sweep := smoothstep(0,1,u)
		var end := wind+swing
		var reload_t := clampf((_elapsed-end)/.22,0,1)
		var last := bool(_throw.is_last)
		var heavy := bool(_throw.get("tank",false))
		var snap := smoothstep(.28,.82,u)
		var reach := Vector3(-.20,.16,-.38)
		if family == "snack":
			reach = Vector3(-.33,.20,-.32)
		elif family == "feed":
			reach = Vector3(-.13,.065,-.24)
		var motion := Vector3(.07,-.09,.11)*pull*(1-sweep) + reach*sweep
		motion.y -= sin(PI*u)*.048
		var angle := Vector3(-22-5*k-(5 if heavy else 0),0,-10)*pull*(1-snap)
		angle += Vector3(36+6*k,16,-8)*snap
		if family == "snack":
			angle.z += 32*snap
		elif family == "feed":
			angle.x -= 22*snap
		if food.id == "bread_baguette":
			angle.z += sin(PI*4*pull)*6*(1.0-sweep)
		if _throw.get("clip",false):
			angle.z += 17*sin(PI*clampf((_elapsed-end+.035)/.12,0,1))
		opened = smoothstep(.30,.67,u)
		if reload_t > 0:
			var dip := smoothstep(.05,.52,reload_t)
			var back := clampf((reload_t-.5)*2,0,1)
			var return_t := 1.0+2.7*pow(back-1,3)+1.7*pow(back-1,2)
			motion *= (1.0+.08*sin(PI*minf(1,reload_t*5)))*(1-dip)
			angle *= 1-dip
			if last:
				angle.z += 12*sin(reload_t*TAU)
				motion.y -= .65*dip
			else:
				motion.y -= .27*dip*(1-return_t)
				opened *= 1-smoothstep(.35,.68,reload_t)
		base += motion
		rot += angle
		var since := _elapsed-wind-.55*swing
		if not _released and since >= 0:
			release_now = true
			_released = true
			Sfx.play_scatter(family,k)
			if family == "feed":
				_feed_follow = maxf(_feed_follow,.74) if _feed_follow>0.42 else 1.0
		var kick := clampf(since/.18,0,1)
		_camera.rotate_object_local(Vector3.RIGHT,deg_to_rad(1.2*pull*(1-sweep)-Bait.PUNCH[k]*sin(PI*kick)*(1-kick)*1.7))
		_camera.rotate_object_local(Vector3.BACK,deg_to_rad(.8*pull*(1-sweep)))
		if not _unlocked and _elapsed >= Bait.LOCK[k]:
			_unlocked = true
			if _throw.has("throw_id"):
				GameState.unlock_park_throw(_throw.throw_id)
		if reload_t >= 1 and not release_now:
			_throw = {}
			_sync_visuals()
	if _feed_follow > 0:
		_feed_follow = maxf(0,_feed_follow-delta)
		var follow := smoothstep(0,.26,1-_feed_follow)*smoothstep(0,.42,_feed_follow)
		_camera.rotate_object_local(Vector3.RIGHT,deg_to_rad(-12*follow))
	_hand_rig.position = base
	_hand_rig.rotation_degrees = rot
	_hand_rig.visible = not _hud.is_modal_blocking() and (not _throw.is_empty() or GameState.intro_throw_pending or GameState.get_remaining_baits_count()>0)
	var pouring: bool = food.id in ["snack_popcorn","feed_kibble","feed_tuna"]
	_fingers.hold_food(opened*(.23 if pouring else 1.0),k)
	if not _throw.is_empty():
		if pouring and not _reloaded:
			_held_bait.rotation_degrees.x = 10-106*smoothstep(wind,wind+swing,_elapsed)
		if release_now:
			var origin := _held_bait.to_global(Vector3(0,.065,-.035))
			if _throw.get("intro",false):
				_swarm.launch_intro_throw(origin)
			else:
				_swarm.launch_bait_throw(_throw,origin)
		if _released:
			if _elapsed < wind+swing+.105:
				_held_bait.visible = pouring and _elapsed < wind+swing+.08
			elif not _reloaded:
				_reloaded = true
				_show_food(GameState.get_selected_bait_def())
				_held_bait.visible = not _throw.is_last and GameState.get_remaining_baits_count()>0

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
			_hide_hands()
		return

	# === B. 302호 복도 → 3D 자취방 1인칭 자유 이동 & 상호작용 ===
	if GameState.phase == GameState.Phase.HOME_PREP:
		_hide_hands()
		_update_home_first_person(delta)
		return

	# === C. 공원 벤치 / 세로 스마트폰 마켓 / 구포구청 시위 1인칭 시점 ===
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
		var t := _hud.market_walk
		var rise := smoothstep(0.0, 0.35, t)
		var stride := clampf((t - 0.2) / 0.8, 0, 1)
		var bob := sin(stride * TAU * 2.0) * 0.055
		cam_pos += Vector3(sin(stride * TAU) * 0.052, rise * 0.52 + bob, -stride * 1.35)
		cam_look.y += -1.6 + rise * 1.9 + bob
	else:
		cam_look.x += _look_offset.x * 1.8 * (1.0 - zoom_t)
		cam_look.y -= _look_offset.y * 0.8 * (1.0 - zoom_t)

	if _cam_shake > 0.0:
		_cam_shake = maxf(0.0, _cam_shake - delta * 1.6)
		cam_pos += Vector3(randf_range(-1.0, 1.0) * _cam_shake * 0.30, randf_range(-1.0, 1.0) * _cam_shake * 0.30, 0.0)

	_camera.position = cam_pos
	_camera.look_at(cam_look, Vector3.UP)

	if GameState.phase == GameState.Phase.PARK_DAY:
		_animate_throw(delta)
	else:
		_reset_bread_hold()
		_hide_hands()

func _hall_eye_height(z: float) -> float:
	return 1.68 - maxf(0.0, z - 86.24) * (0.095 / 0.36)

func _update_home_first_person(delta: float) -> void:
	var door_hinge: Node3D = _home_refs.get("door_hinge", null)

	# 1) 5단계 1인칭 입실 연출 (2.45초):
	#    ① 문 앞 택배 집어들기 (0.00~0.35s) → ② 문 열고 방 안 입장 (0.35~1.05s)
	#    → ③ 문 근처 바닥에 택배 내려놓기 (1.05~1.58s) → ④ 뒤돌아 문 닫기 (1.58~2.15s)
	#    → ⑤ 방 안 정면 보며 자유 조종 개시! (2.15~2.45s)
	if _home_entry_t >= 0.0:
		_home_entry_t += delta
		var t: float = _home_entry_t
		_camera.fov = lerpf(65.0, 60.0, smoothstep(0.0, 0.65, t))
		var inside_spot := Vector3(0.18, 1.68, 82.05)

		if t < 0.35:
			var p: float = smoothstep(0.0, 1.0, t / 0.35)
			_fp_pos = _home_entry_start.lerp(Vector3(0.0, 1.68, 85.76), p)
			_fp_pos.y = _hall_eye_height(_fp_pos.z)
			_fp_yaw = lerp_angle(_fp_yaw, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			var glance := sin(p * PI)
			_fp_pitch = lerpf(_fp_pitch, -0.08 - (0.51*glance if _home_entry_has_parcels else 0.0), minf(1.0, delta*22))
			if _home_entry_has_parcels:
				_fp_yaw = lerp_angle(_fp_yaw, -0.72*glance, minf(1.0, delta*14))
			if _home_entry_has_parcels and t >= 0.22 and not _home_entry_picked_sfx:
				_home_entry_picked_sfx = true
				_home_carrying_parcel = true
				Sfx.play_bread_pop()
				_sync_visuals()
		elif t < 1.05:
			var p: float = smoothstep(0.0, 1.0, (t - 0.35) / 0.70)
			_home_door_open = smoothstep(0.0, 0.44, p)
			_fp_pos = Vector3(0.0, 1.68, 85.76).lerp(inside_spot, smoothstep(0.30, 1.0, p))
			_fp_pos.y = 1.68 + absf(sin(p * PI * 3.0)) * 0.05
			_fp_yaw = lerp_angle(_fp_yaw, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			_fp_pitch = lerpf(_fp_pitch, -0.08, clampf(delta * 6.0, 0.0, 1.0))
		elif t < 1.58:
			var p: float = smoothstep(0.0, 1.0, (t - 1.05) / 0.53)
			_home_door_open = 1.0
			_fp_pos = inside_spot
			if _home_entry_has_parcels:
				# 문 안쪽 오른쪽 바닥(+X, +Z)을 보며 택배 툭! 내려놓기!
				_fp_yaw = lerpf(0.0, -2.28, p)
				_fp_pitch = lerpf(-0.08, -0.54, sin(p * PI))
				if _parcel_rig != null and _parcel_rig.visible:
					_parcel_rig.position = Vector3(0.0, lerpf(-0.44, -0.68, p), -0.82)
				if t >= 1.38 and not _home_entry_dropped_sfx:
					_home_entry_dropped_sfx = true
					_home_carrying_parcel = false
					_home_parcels_on_desk = true
					Sfx.play_bread_pop()
					_sync_visuals()
			else:
				_fp_yaw = lerpf(0.0, -PI, p)
				_fp_pitch = -0.06
		elif t < 2.15:
			var p: float = smoothstep(0.0, 1.0, (t - 1.58) / 0.57)
			_fp_pos = inside_spot
			var start_yaw: float = -2.28 if _home_entry_has_parcels else -PI
			_fp_yaw = lerpf(start_yaw, -PI, minf(1.0, p * 1.5))
			_fp_pitch = lerpf(_fp_pitch, -0.05, clampf(delta * 8.0, 0.0, 1.0))
			# 뒤돌아서 302호 현관문 스르륵 → 쾅! 닫기!
			_home_door_open = 1.0 - smoothstep(0.0, 1.0, p)
			if t >= 2.06 and not _home_entry_closed_sfx:
				_home_entry_closed_sfx = true
				Sfx.play_ui_click()
				_add_camera_shake(0.12)
		elif t < 2.45:
			var p: float = smoothstep(0.0, 1.0, (t - 2.15) / 0.30)
			_home_door_open = 0.0
			_fp_pos = inside_spot
			_fp_yaw = lerpf(-PI, -TAU, p)
			_fp_pitch = lerpf(_fp_pitch, -0.06, clampf(delta * 10.0, 0.0, 1.0))
		else:
			_home_entry_t = -1.0
			_home_door_open = 0.0
			_fp_pos = inside_spot
			_fp_yaw = 0.0
			_fp_pitch = -0.06
			_home_entered_room = true
			GameState.set_home_input_locked(false)
			if _parcel_rig != null:
				_parcel_rig.position = Vector3(0.0, -0.44, -0.82)
			_hud.set_room_state(true, false)
			_enter_desk_seat()

		if door_hinge != null:
			door_hinge.rotation_degrees.y = 91.0 * _home_door_open
		_cam_shake = maxf(0.0, _cam_shake - delta * 2.5)
		var shk := Vector3(randf_range(-1, 1) * _cam_shake * 0.08, randf_range(-1, 1) * _cam_shake * 0.08, 0.0)
		_camera.position = _fp_pos + shk
		_camera.rotation = Vector3(_fp_pitch, _fp_yaw, 0.0)
		return

	if _desk_seated:
		_update_desk_seat(delta)
		return

	# 문 서서히 닫힘 (방 안에 들어온 뒤)
	if _home_entered_room and _home_door_open > 0.0:
		_home_door_open = maxf(0.0, _home_door_open - delta * 2.2)
		if door_hinge != null:
			door_hinge.rotation_degrees.y = 91.0 * _home_door_open

	# 2) 팝업 열려 있으면 이동 정지
	if _hud.is_modal_blocking():
		_hud.set_room_interact_prompt("")
		return

	# 3) WASD / 화살표 1인칭 이동!
	var in_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		in_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		in_vec.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		in_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		in_vec.x += 1.0

	var move_spd: float = 3.6
	if in_vec.length_squared() > 0.01:
		in_vec = in_vec.normalized()
		var fwd := Vector3(-sin(_fp_yaw), 0.0, -cos(_fp_yaw))
		var right := Vector3(cos(_fp_yaw), 0.0, -sin(_fp_yaw))
		var wish: Vector3 = (fwd * (-in_vec.y) + right * in_vec.x) * move_spd * delta
		_fp_pos += wish
		_fp_bob_t += delta * 9.5
	else:
		_fp_bob_t = lerpf(_fp_bob_t, 0.0, clampf(delta * 5.0, 0.0, 1.0))

	# 복도 vs 자취방 내부 이동 경계 클램프
	if not _home_entered_room:
		# The rail encloses the open stairwell on the left. Slide along its corner.
		_fp_pos.z = clampf(_fp_pos.z, 84.74, 88.84)
		_fp_pos.x = clampf(_fp_pos.x, -2.14, 1.29)
		if _fp_pos.x < -0.14 and _fp_pos.z > 85.90:
			if -0.14 - _fp_pos.x < _fp_pos.z - 85.90:
				_fp_pos.x = -0.14
			else:
				_fp_pos.z = 85.90
		if GameState.has_home_parcels() and _fp_pos.z < 85.59:
			_fp_pos.x = minf(_fp_pos.x, 0.63)
		# Smooth the eye path over 36 cm treads with 9.5 cm risers.
		_fp_pos.y = _hall_eye_height(_fp_pos.z)
		# Keep the camera outside the cart and the room furniture.
		if _fp_pos.z > 85.24:
			_fp_pos.x = maxf(-1.36,_fp_pos.x)
	else:
		_fp_pos.x = clampf(_fp_pos.x, -3.55, 3.55)
		_fp_pos.z = clampf(_fp_pos.z, 78.25, 83.10)
		if _fp_pos.z < 81.48:
			_fp_pos.x = minf(_fp_pos.x,2.48)
		if _fp_pos.z < 79.05 and _fp_pos.x > .69:
			_fp_pos.z = 79.05
		if _fp_pos.x < -1.69 and _fp_pos.z < 80.75:
			_fp_pos.x = maxf(_fp_pos.x, -1.69)

	var bob_y: float = absf(sin(_fp_bob_t)) * 0.045 if in_vec.length_squared() > 0.01 else 0.0
	_camera.position = _fp_pos + Vector3.UP * bob_y
	_camera.rotation = Vector3(_fp_pitch, _fp_yaw, 0.0)

	# 4) 바라보는 3D 상호작용 오브젝트 감지 (복도 문 앞 택배 / 방 안 5대 가구)
	_update_home_focus_target()

func _update_home_focus_target() -> void:
	var targets: Dictionary = _home_refs.get("targets", {})
	var cam_p: Vector3 = _camera.position
	var cam_fwd: Vector3 = -_camera.global_transform.basis.z.normalized()

	var candidates: Array[String] = []
	if not _home_entered_room:
		candidates = ["hall_door"]
	else:
		candidates = ["room_parcel", "room_bag", "room_rack", "room_bed", "prop_ramen", "prop_laptop", "prop_calendar", "prop_trash"]

	var best_id: String = ""
	var best_score: float = -1.0
	for cid in candidates:
		if not targets.has(cid):
			continue
		if cid == "room_parcel":
			var p_cnt: int = GameState.get_home_parcel_count()
			if p_cnt <= 0:
				continue
		var tp: Vector3 = targets[cid]
		var to_t: Vector3 = tp - cam_p
		var dist: float = to_t.length()
		var max_d: float = 5.2 if cid == "hall_door" else 4.2
		if cid == "prop_calendar":
			max_d = 4.8
		if dist > max_d:
			continue
		var dot_v: float = cam_fwd.dot(to_t.normalized())
		if dot_v < 0.72:
			continue
		var score: float = dot_v * 2.0 - dist * 0.012
		if score > best_score:
			best_score = score
			best_id = cid

	_focused_target_id = best_id
	if best_id == "":
		_hud.set_room_interact_prompt("")
		return

	var p_total: int = GameState.get_home_parcel_count()
	match best_id:
		"hall_door":
			if p_total > 0:
				_hud.set_room_interact_prompt("[클릭 / E] 문 앞 택배 %d개 들고 302호 들어가기!" % p_total)
			else:
				_hud.set_room_interact_prompt("[클릭 / E] 302호 문 열고 자취방 들어가기")
		"room_parcel":
			_hud.set_room_interact_prompt("[클릭 / E] 문 옆 택배 뜯기! (남은 %d개)" % p_total)
		"room_bag":
			_hud.set_room_interact_prompt("[클릭 / E] 내일 먹이 가방 싸기 (%d / %d칸)" % [GameState.get_bag_used_slots(), GameState.get_bag_capacity()])
		"room_rack":
			_hud.set_room_interact_prompt("[클릭 / E] 옷걸이 — 현재 착용 장비 4부위 확인")
		"room_bed":
			if GameState.can_sleep_and_go_park():
				_hud.set_room_interact_prompt("[클릭 / E] 침대에 누워 잠들기 (내일 공원으로!)")
			else:
				_hud.set_room_interact_prompt("[클릭 / E] 잠들기 (먼저 택배·가방 정비를 끝내세요!)")
		"prop_ramen":
			_hud.set_room_interact_prompt("[클릭 / E] 다 먹은 컵라면 용기 보기")
		"prop_laptop":
			_hud.set_room_interact_prompt("[클릭 / E] 낡은 노트북 화면 보기")
		"prop_calendar":
			_hud.set_room_interact_prompt("[클릭 / E] 벽면 월세 달력 보기")
		"prop_trash":
			_hud.set_room_interact_prompt("[클릭 / E] 휴지통 들여다보기")

func _update_lone_pigeon(delta: float) -> void:
	if GameState.intro_throw_pending and not GameState.title_active:
		var to_player: Vector3 = CAM_BASE_POS - _lone_pigeon.position
		var yaw: float = atan2(-to_player.x, -to_player.z)
		_lone_pigeon.rotation.y = lerp_angle(_lone_pigeon.rotation.y, yaw, clampf(delta * 5.0, 0.0, 1.0))
		ToonFactory.sample_rigged_bird(_lone_pigeon, &"Look", fposmod(_time, 1.35))
		return

	var walk_yaw := -PI * 0.5 if _lone_dir > 0.0 else PI * 0.5
	_lone_pigeon.rotation.y = rotate_toward(_lone_pigeon.rotation.y, walk_yaw, delta * 4.0)
	if _lone_pause > 0.0:
		_lone_pause -= delta
		var t := 1.6 - _lone_pause
		if t < 0.0:
			ToonFactory.sample_rigged_bird(_lone_pigeon, &"Idle", t + 0.8)
		else:
			match _lone_action:
				0: ToonFactory.feed_bird(_lone_pigeon, t)
				1: ToonFactory.sample_rigged_bird(_lone_pigeon, &"Look", t)
				2: ToonFactory.sample_rigged_bird(_lone_pigeon, &"Preen", t)
				3: ToonFactory.sample_rigged_bird(_lone_pigeon, &"Shake", t)
	else:
		var travel := 1.45 * delta
		_walk_distance += travel
		_lone_pigeon.position.x += _lone_dir * travel
		ToonFactory.pose_bird(_lone_pigeon, _walk_distance, 1.0)
		if absf(_lone_pigeon.position.x) > 6.5:
			_lone_dir = -_lone_dir
			_lone_pigeon.position.x = clampf(_lone_pigeon.position.x, -6.4, 6.4)
			_lone_pause = 2.4
			_lone_action = (_lone_action + 1) % 4

func _update_sms_punch_intro(delta: float) -> void:
	_intro_time += delta
	var t: float = _intro_time

	if t < 1.30:
		var walk_t: float = clampf((t - 0.18) / 1.12, 0.0, 1.0)
		var p: float = walk_t
		_legs_root.visible = (t >= 0.15)
		_legs_root.position = Vector3(lerpf(2.85, 0.15, p), 0.088, lerpf(7.55, 7.85, p))
		_legs_root.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		# Five alternating landings. Keep the supporting sole fixed in world space.
		var cycle := minf(walk_t * 5.0, 4.99999)
		var step := floori(cycle)
		var u := cycle - step
		var arc := sin(PI * u)
		for foot in 2:
			var leg := _leg_l if foot == 0 else _leg_r
			var moving := step % 2 == foot
			var start := clampf((step - 1.5) / 4.0, 0, 1)
			var end := clampf((step + 0.5) / 4.0, 0, 1)
			var progress := lerpf(start, end, smoothstep(0, 1, u)) if moving else clampf((step - 0.5) / 4.0, 0, 1)
			var lift := arc if moving else 0.0
			leg.position = Vector3((foot*2-1)*0.20 + (p-progress)*0.30, lift*0.095, (p-progress)*2.70)
			leg.rotation.x = -sin(TAU*u)*0.14 if moving else 0.0
		if step != _intro_walk_step and u >= 0.88:
			_intro_walk_step = step
			Sfx.play_step(0.94 if step % 2 else 1.0)
		_legs_hip.position = Vector3(0.0, 0.82 + arc*0.035, 0.04)
		_camera.position = UNDER_BENCH_CAM_POS
		_camera.look_at(UNDER_BENCH_CAM_LOOK.lerp(_legs_root.position + Vector3(0.0, 0.25, 0.0), p), Vector3.UP)
		_hud.set_cinematic_fade(0.0)
		_hud.set_rejection_phone(0.0)
		_hud.set_cinematic_subtitle("")
		_hide_hands()

	elif t < 2.05:
		var turn_p: float = smoothstep(0.0, 1.0, clampf((t - 1.30) / 0.35, 0.0, 1.0))
		var sit_p: float = smoothstep(0.0, 1.0, clampf((t - 1.55) / 0.45, 0.0, 1.0))
		_legs_root.visible = true
		_legs_root.rotation_degrees = Vector3(0.0, lerpf(90.0, 0.0, turn_p), 0.0)
		_legs_root.position = Vector3(0.15, 0.088, lerpf(7.85, 8.22, sit_p))
		_leg_l.position = Vector3(-0.21, 0.0, lerpf(0.0, -0.06, sit_p))
		_leg_r.position = Vector3(0.21, 0.0, lerpf(0.0, 0.04, sit_p))
		_leg_l.rotation_degrees = Vector3(lerpf(0.0, -1.0, sit_p), lerpf(0.0, 8.0, sit_p), 0.0)
		_leg_r.rotation_degrees = Vector3(lerpf(0.0, -0.5, sit_p), lerpf(0.0, -10.0, sit_p), 0.0)
		_legs_hip.position = Vector3(0.0, lerpf(0.82, 0.66, sit_p), lerpf(0.04, 0.42, sit_p))
		if sit_p > 0.55 and not _intro_sit_sfx:
			_intro_sit_sfx = true
			Sfx.play_bread_pop()
			_add_camera_shake(0.14)
		_cam_shake = maxf(0.0, _cam_shake - delta * 2.5)
		_camera.position = UNDER_BENCH_CAM_POS + Vector3(0.0, randf_range(-1.0, 1.0) * _cam_shake * 0.06, 0.0)
		_camera.look_at(UNDER_BENCH_CAM_LOOK.lerp(_legs_root.position + Vector3(0.0, 0.25, 0.0), 0.45), Vector3.UP)
		_hud.set_cinematic_fade(0.0)
		_hud.set_cinematic_subtitle("\"휴—\"" if sit_p > 0.65 else "")
		_hide_hands()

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
		_hide_hands()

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
		_hud.set_cinematic_subtitle("\"하아... 또 서류 탈락... (47연속)\"" if sub_t >= 0.28 else "")
		_hide_hands()

	elif t < SMS_INTRO_DURATION:
		if not _intro_drop_sfx:
			_intro_drop_sfx = true
			Sfx.play_bread_pop()
		var p: float = smoothstep(0.0, 1.0, (t - 3.80) / (SMS_INTRO_DURATION - 3.80))
		_hud.set_rejection_phone(1.0 - smoothstep(0.0, 0.60, p))
		var reach := smoothstep(0.54, 1.0, p)
		_hud.set_cinematic_subtitle("")
		_camera.position = CAM_BASE_POS + Vector3(0.0, lerpf(-0.08, 0.0, p), 0.0)
		_camera.look_at(CAM_BASE_LOOK + Vector3(0.0, lerpf(-2.4, 0.0, p), 0.0), Vector3.UP)
		_animate_tear(0.0, IncData.BAITS[0], 0, Vector3(0.0, lerpf(-0.52, 0.0, reach), lerpf(0.18, 0.0, reach)))
		_hand_rig.visible = reach > 0.0
		_left_rig.visible = reach > 0.0

	else:
		_hud.set_cinematic_fade(0.0)
		_hud.set_rejection_phone(0.0)
		_hud.set_cinematic_subtitle("")
		GameState.finish_title_transition()
