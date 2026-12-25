extends Node3D

## ============================================================================
## 메인 씬 컨트롤러 (v4.2)
## - 벤치 밑 로우 앵글 타이틀 → 삼선 슬리퍼 착석 → 47연속 탈락 문자 → 첫 빵 던지기
## - 공원 벤치 노-조준 투척 ↔ 세로 스마트폰 구구마켓
## - 302호 복도 문 앞 택배 확인·들고 입장 → 1인칭 WASD 3D 자취방 탐험!
## ============================================================================

const CAM_BASE_POS: Vector3 = Vector3(0.0, 2.85, 11.75)
const CAM_BASE_LOOK: Vector3 = Vector3(0.0, 1.35, -10.5)
const HALLWAY_SPAWN_POS: Vector3 = Vector3(0.36, 1.073, 88.54)
const ROOM_ENTRY_POS: Vector3 = Vector3(0.0, 1.68, 81.6)
const SMS_INTRO_DURATION := 5.2
# ADR-025 · ADR-028 rev. A desk seat: DESK_OVERVIEW = seated full-3D view of the desk
# (laptop · parcel box · food bag · ramen · lamp · calendar) with the mint bed on the left.
# Eye of the player sitting on the desk chair (chair seat ≈ desk front edge + 0.5).
const DESK_CAM_POS: Vector3 = Vector3(0.42, 1.78, 78.92)
const DESK_CAM_LOOK: Vector3 = Vector3(0.24, 1.0, 76.95)
const DESK_HEAD_YAW := 0.62     # mouse at the left/right edge turns the head (~35°): bed on the left
const DESK_FOV := 70.0
const DESK_ZOOM_TIME := 0.25
const Bedtime := preload("res://scripts/bedtime.gd")
var _bedtime: Bedtime

var _camera: Camera3D
var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _sky_mat: ProceduralSkyMaterial
var _landmark_refs: Dictionary = {}
var _home_refs: Dictionary = {}
var _stinger: StingerTransition
var _swarm: SwarmSim
var _hud: IncHUD
var _bench_baits: BenchBaits

# 1인칭 오른손 먹이 투척 & 양손 택배 상자 리깅
var _hand_rig: Node3D
var _fingers: DioramaBuilder.Fingers
var _held_bait: MeshInstance3D
const PrepBait = preload("res://scripts/bait_prep_visual.gd")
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
var _plan: Array = []          # 감자칩·강냉이 클릭 단계
var _click := 0                # 현재 클릭 번호
var _click_on := false         # 이번 클릭 동작이 재생 중
var _click_idle := 0.0
var _splits := 0
var _left_part := "Held"       # 왼손이 지금 쥔 파츠
var _right_extra: Array[MeshInstance3D] = []   # 1칸 3연속 꼬집기에서 모이는 조각
var _tear_crumbs: Array[Dictionary] = []
var _tear_crumb_mesh: SphereMesh
const TEAR_L_REST := Vector3(-.33, -.31, -.91)
const TEAR_L_ROT := Vector3(-6.0, 6.0, 12.0)
const TEAR_R_ROT := Vector3(72.0, -62.0, -8.0)
const TEAR_R_HOVER := Vector3(0.17, 0.035, 0.02)
const TEAR_L_GAP := 0.14
## SB-02 ① 봉지 과자 _pack(): 왼손 봉지 파지 · 오른손 절취선 뜯기 → 한 움큼 → 휙!
const PACK_L_POS := Vector3(0.0, 0.15, -0.01)
const PACK_L_ROT := Vector3(4.0, -8.0, -6.0)
# First-person arm scale. Local X runs from the base to the opening.
const PACK_UNIT := .021
const PACK_T := {"pinch": .14, "tear": .30, "dip": .40, "grab": .46, "rel": .52, "end": .58}
## SB-02 v2.0 과자 2종: 개봉 파츠(Prep) · 클릭마다 방출 순간 왼손에 남는 파츠 · 왼손 파지 자세
## (칸수 = 클릭 수: 감자칩 캔 2 · 강냉이 3, 개봉은 첫 클릭에 한 번)
const PACKS := {
	"snack_chips": {"open": "Lid", "after": ["Half", "Half"], "cm": Vector3(23,7.5,7.5), "pos": Vector3(.078,.054,.048), "rot": Vector3(5,-14,66)},
	"snack_popcorn": {"open": "Strip", "after": ["TwoThird", "Third", "Third"], "cm": Vector3(55,18,18), "pos": Vector3(.082,.158,.028), "rot": Vector3(38,6,-17)},
}

# 외로운 비둘기 1마리 & 벤치 밑 삼선 슬리퍼 양발
# THREAD-021 (juice-local): 구포구청 광장 1인칭 타이틀 → 47연속 불합격 문자 → Day 1
var _title := preload("res://scripts/title_plaza.gd").new()
var _prep := preload("res://scripts/bait_prep.gd").new()
var _eating := preload("res://tests/bread_eating.gd").new()
var _next_crumb := 0
var _slice_targets: Array[Vector3] = []
var _intro_time := 0.0
var _stowing := false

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
	_camera.add_child(_bench_baits)

	_swarm = SwarmSim.new()
	_swarm.name = "SwarmSim"
	add_child(_swarm)
	add_child(preload("res://scripts/npc_standee.gd").new())
	add_child(_title)
	_title.setup(_camera,_prep)

	_hud = IncHUD.new()
	_hud.name = "IncHUD"
	add_child(_hud)
	_hud.shake_requested.connect(_add_camera_shake)
	_hud.room_popup_closed.connect(_on_room_popup_closed)
	_hud.desk_badge_pressed.connect(func(id: String):
		if _desk_seated and _sleep_t < 0.0 and not _hud.is_modal_blocking():
			_desk_click(id))
	_hud.desk_sleep_requested.connect(_request_desk_sleep)
	_hud.desk_back_requested.connect(func(): _set_desk_zoom(false))
	_desk_laptop = _home_refs.desk_laptop
	_desk_laptop.mount(_hud.laptop_os())

	GameState.landmark_transformed.connect(_on_landmark_transformed)
	GameState.state_changed.connect(_sync_visuals)
	GameState.phase_changed.connect(_on_phase_changed)
	GameState.title_pickup_started.connect(_on_title_pickup_started)
	GameState.title_dismissed.connect(_on_title_dismissed)
	_stinger = StingerTransition.new()
	add_child(_stinger)
	GameState.title_requested.connect(func(): get_tree().reload_current_scene.call_deferred())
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
	_prep.setup(_camera,rig_dict)
	add_child(_eating)

	_parcel_rig = DioramaBuilder.build_fp_parcel_rig()
	_camera.add_child(_parcel_rig)

func _on_title_pickup_started() -> void:
	_title.cancel()
	_intro_time = 0
	_stowing = false
	if GameState.title_opening_sms:
		Sfx.set_sms_focus(true)
	else:
		GameState.finish_title_transition.call_deferred()

func _on_title_dismissed() -> void:
	Sfx.set_sms_focus(false)
	_camera.fov = 60
	_hand_rig.rotation = Vector3.ZERO
	_hand_rig.position = _hand_base_pos
	_title.cancel()
	_title.knees.hide()
	_prep.clear()
	_hud.set_cinematic_subtitle("")
	_hud.set_rejection_phone(0)
	_sync_visuals()

func _enter_hallway_mode() -> void:
	_leave_desk()
	_fp_pos = HALLWAY_SPAWN_POS
	_fp_yaw = 0.285
	_fp_pitch = -0.018
	# Set the hallway camera under the market fade. A modal can block
	# movement (and its camera update) while the curtain is still visible.
	_camera.position = _fp_pos
	_camera.rotation = Vector3(_fp_pitch,_fp_yaw,0)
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
	if _bedtime:
		_bedtime.queue_free()
		_bedtime = null
	_desk_seated = false
	_sleep_t = -1.0
	_desk_zoom = 0.0
	_desk_zoom_to = 0.0
	_set_desk_hover("")
	if _desk_laptop:
		_desk_laptop.set_powered(false)
	_hud.show_desk(false)

## LAPTOP_FOCUS ⇄ DESK_OVERVIEW (0.25s).
func _set_desk_zoom(on: bool) -> void:
	if not _desk_seated or _sleep_t >= 0.0:
		return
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
		"bag": text = "302호 가방 싸기 (현재 %d / %d칸)" % [GameState.get_bag_used_slots(), GameState.get_bag_capacity()]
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
		"bag":
			Sfx.play_ui_click()
			_set_desk_hover("")
			_hud.open_bag_modal()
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
	if not GameState.has_home_parcels() and GameState.can_pack_more_baits():
		_hud.ask_bag_before_sleep(_sleep_anyway.bind(_start_bedtime))
		return
	if not GameState.can_sleep_and_go_park():
		var lm: Dictionary = GameState.get_laptop_model()
		var why: String = "먼저 책상 옆 택배 상자를 열어 주세요!" if int(lm.parcel_badge) > 0 or int(lm.unboxed_waiting) > 0 or lm.has_rat_choice else ("내일 가방을 먼저 챙겨 주세요!" if str(lm.sleep_note) == "" else str(lm.sleep_note))
		_hud.desk_notify(why)
		Sfx.play_ui_click()
		return
	_start_bedtime()

## Also reached with an empty bag, which cannot sleep until something is packed.
func _sleep_anyway(go: Callable) -> void:
	if GameState.bag_baits.is_empty():
		GameState.refill_yesterday_bag()
	if GameState.can_sleep_and_go_park():
		go.call()

func _start_bedtime() -> void:
	if _sleep_t >= 0.0 or not GameState.can_sleep_and_go_park():
		return
	_sleep_t = 0.0
	_desk_zoom_to = 0.0
	_hud.set_desk_focus(false)
	_set_desk_hover("")
	_bedtime = Bedtime.new()
	_bedtime.setup(_camera,_home_refs)
	_hud.hide_desk_controls()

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
		_place_desk_badges(vp_size)
		_sleep_t += delta
		_bedtime.sample(_camera,_sleep_t,_sleep_t-delta)
		_hud.set_cinematic_fade(smoothstep(6.83,Bedtime.DURATION,_sleep_t))
		if _sleep_t >= Bedtime.DURATION:
			_leave_desk()
			GameState.sleep_and_start_next_day()
			if _stinger.covering():
				_hud.set_cinematic_fade(0.0)   # 암전 화면을 스팅어가 이어받는다
				return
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
	if _seat_blend >= 1.0 and not _stinger.covering():
		_hud.show_home_sms()
	_place_desk_badges(vp_size)

## ADR-039: 3D 물건 윗면 중앙 → 화면 좌표. 화면 밖이거나 할 일이 없으면 숨긴다.
func _place_desk_badges(vp_size: Vector2) -> void:
	for id in ["box", "bag", "bed"]:
		var n := _desk_node(id)
		var at := Vector2.INF
		if n and n.is_visible_in_tree() and _sleep_t < 0.0 and _seat_blend >= 1.0 and (id != "box" or GameState.has_home_parcels()):
			var box := _desk_aabb(id, n)
			# 가방은 빵이 꽂혀 화면 위로 넘치므로 입구 높이에 붙인다
			var top := box.get_center() + Vector3(0, box.size.y * (0.22 if id == "bag" else 0.5), 0)
			if id == "bed":   # 고개를 돌렸을 때 먼저 보이는 베개 위
				top = Vector3(box.end.x - 0.7, box.position.y + box.size.y * 0.75, box.position.z + 0.7)
			if not _camera.is_position_behind(top):
				var p := _camera.unproject_position(top)
				# 침대는 머리맡만 화면 왼쪽에 걸쳐도 배지를 가장자리에 붙여 보여 준다 (THREAD-029: 한 시야)
				var reach := Rect2(Vector2.ZERO, vp_size)
				if id == "bed":
					reach = reach.grow_side(SIDE_LEFT, vp_size.x * 0.35)
				if reach.has_point(p):
					at = p.clamp(Vector2(84 if id == "bed" else 70, 60), vp_size - Vector2(70, 20))
		_hud.place_desk_badge(id, at)

## ADR-028 rev. A desk input: 3D objects are clicked directly; while zoomed in, mouse
## events go onto the laptop display (SubViewport) and right-click / ESC / a click
## outside the display zoom back out.
func _desk_input(event: InputEvent) -> void:
	if _sleep_t >= 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _hud.is_modal_blocking():
			_hud.close_room_popups()
		elif _desk_zoom_to > 0.5:
			_set_desk_zoom(false)
		else:
			_hud.toggle_settings()
		return
	if _hud.is_modal_blocking():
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

func _uses_prep(food: Dictionary) -> bool:
	return food.family == "bread" or food.id == "snack_shrimp"

func _show_food(food: Dictionary) -> void:
	if _uses_prep(food):
		PrepBait.apply(_held_bait,food.id)
		var flat: bool = food.id in ["bread_white","snack_shrimp"]
		_held_bait.rotation_degrees = Vector3(27 if flat else 10,-15,-6)
		_held_bait.position = Vector3(0,.045 if flat else .07,.01)
		_held_bait.scale = Vector3.ONE * 1.12
		if food.id=="snack_shrimp":
			_held_bait.scale = Vector3(2.42,2.42,1.60)
			_held_bait.position = Vector3(-.136,.076,-.015)
			_held_bait.rotation_degrees = Vector3(13,-9,-6)
		if food.family == "bread":
			_held_bait.transform = _prep.loaf_pose(food.id,int(food.size))
		return
	Bait.apply(_held_bait,food.id)
	var flat: bool = food.id in ["snack_chips","feed_cheese"]
	_held_bait.rotation_degrees = Vector3(27 if flat else 10,-15,-6)
	_held_bait.position = Vector3(0,.045 if flat else .07,.01)
	_held_bait.scale = Vector3.ONE * 1.12
	if _is_pack(food) and _left_bait != null:
		# SB-02 ①: 밀봉 봉지(Held)는 왼손이 세워 쥐고, 앞면(+Z)이 카메라를 본다
		Bait.apply_part(_left_bait,food.id,"Held")
		_left_part = "Held"
		_left_bait.visible = true
		_left_bait.rotation_degrees = PACKS[food.id].rot
		# Keep the sealed scale and grip through all subsequent fill states.
		var bounds := _left_bait.mesh.get_aabb()
		_left_bait.scale = PACKS[food.id].cm * PACK_UNIT / bounds.size
		var anchor := bounds.get_center()
		if food.id == "snack_popcorn":
			anchor.x -= bounds.size.x * .30
		_left_bait.position = PACKS[food.id].pos - _left_bait.basis * anchor

func _sync_visuals() -> void:
	if _held_bait != null:
		if _throw.is_empty():
			_show_food(GameState.get_selected_bait_def())
			_held_bait.visible = GameState.get_remaining_baits_count()>0 and not _waiting_for_bread()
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
	_eating.reset(_prep)
	_prep.clear()
	_throw = {}
	_feed_follow = 0.0
	_camera.fov = 60.0
	_home_refs.root.visible = new_phase == GameState.Phase.HOME_PREP
	# The plaza's 260 m ground plane runs under room 302 at y=0 and covered its stairs and wood floor.
	# The title still shows the plaza when a saved run resumes at home.
	get_node("MapoVistaDiorama").visible = GameState.title_active or new_phase != GameState.Phase.HOME_PREP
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
	else:
		for lm_id in GameState.transformed_landmarks:
			DioramaBuilder.pigeonify_landmark(_landmark_refs,str(lm_id))
	_sync_visuals()
	_apply_sky_for_current_state()

func _apply_sky_for_current_state() -> void:
	if _sky_mat == null:
		return
	var evening := GameState.phase in [GameState.Phase.PHONE_MARKET, GameState.Phase.EVENT]
	var props := get_node_or_null("MapoVistaDiorama/Plaza/ParkProps")
	if props:
		props.set_light(Color("#ffb795") if evening else Color.WHITE)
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
	_hud.march_playing = true
	_protest_zoom = 0.0
	if not _stinger.instant:      # 출격 장면의 첫 동작이 전환 판에 가려지지 않게 한다
		await get_tree().create_timer(StingerTransition.RALLY_OPEN - 0.05).timeout
		if not _hud.march_playing or GameState.phase != GameState.Phase.PROTEST:
			return
	_add_camera_shake(0.30)
	_swarm.play_protest_march()

func _add_camera_shake(amount: float) -> void:
	_cam_shake = maxf(_cam_shake, amount)

func _input(event: InputEvent) -> void:
	if _hud and _hud.march_playing:
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
		var skip: bool = event is InputEventKey and event.pressed and event.keycode in [KEY_SPACE,KEY_ESCAPE]
		if click or skip:
			get_viewport().set_input_as_handled()
			_finish_march()
		return
	if GameState.title_transitioning:
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
		var skip: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE
		if (click or skip) and GameState.title_opening_sms and not _stowing:
			get_viewport().set_input_as_handled()
			if _intro_time<1.4:
				GameState.finish_title_transition()
			else:
				_intro_time = 4.2
		return

func _unhandled_input(event: InputEvent) -> void:
	if _hud and _hud.market_input_locked():
		return
	if GameState.title_transitioning:
		return
	if GameState.title_active:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not _hud.is_modal_blocking():
			_title.toss(2.0*event.position.x/get_viewport().get_visible_rect().size.x-1.0)
		return

	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and GameState.phase==GameState.Phase.PARK_DAY and not _hud.is_modal_blocking():
		if event.keycode>=KEY_F1 and event.keycode<=KEY_F5:
			_swarm.flock.preview(event.keycode-KEY_F1+1)
			return
		if event.keycode==KEY_F6:
			_swarm.play_protest_march()
			return
		if event.keycode==KEY_F7:
			_swarm.flock.preview(0)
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
					Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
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
			if not GameState.has_home_parcels() and GameState.can_pack_more_baits():
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
				_hud.ask_bag_before_sleep(_sleep_anyway.bind(GameState.sleep_and_start_next_day))
			elif GameState.can_sleep_and_go_park():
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

func _attempt_park_throw() -> void:
	if _next_pack_click():
		return
	if _bench_baits.busy() or (not _throw.is_empty() and _uses_prep(_throw.bait_def)):
		return
	GameState.begin_park_throw(true)

func _start_swing(ctx: Dictionary) -> void:
	if _swarm.has_held():
		_swarm.release_held(_left_bait.global_position)
	_throw = ctx
	_plan = []
	if _uses_prep(ctx.bait_def):
		_left_rig.hide()
		for extra in _right_extra:
			extra.hide()
		_eating.reset(_prep)
		_prep.clear()
		_prep.portion = ctx.get("portion",0)
		_elapsed = -PrepBait.prep_duration(ctx.bait_def.id,_prep.portion)
		_released = false
		_next_crumb = 0
		_prep.with_clip = ctx.get("clip",false)
		_unlocked = false
		_reloaded = false
		_show_food(ctx.bait_def)
		_held_bait.visible = _prep.portion==0
		return
	elif _is_pack(ctx.bait_def):
		# SB-02 v2.0: 과자도 1칸 = 1클릭 · 2칸 = 2클릭 · 3칸 = 3클릭
		for i in int(ctx.bait_def.size):
			_plan.append({"mode":"pack"})
		_click = 0
		_begin_click()
	_elapsed = 0.0
	_released = false
	_unlocked = false
	_reloaded = false
	_splits = 0
	_show_food(ctx.bait_def)
	_held_bait.visible = not _is_pack(ctx.bait_def)

func _pack_clicks_left() -> int:
	if _throw.is_empty() or _plan.is_empty():
		return 0
	return _plan.size() - 1 - _click

func _begin_click() -> void:
	_elapsed = 0.0
	_released = false
	_splits = 0
	_click_on = true
	_click_idle = 0.0
	_reloaded = false

## 찢김 순간: 왼손이 쥔 파츠를 그 자리 그대로(팝 0%) 오른손으로 넘긴다
func _hand_over(id: String, part: String, node: MeshInstance3D) -> void:
	Bait.apply_part(node, id, part)
	node.visible = true
	node.transform = _hand_rig.global_transform.affine_inverse() * _left_bait.global_transform

func _right_nodes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = [_held_bait]
	out.append_array(_right_extra)
	return out

func _animate_slice_sweep(delta: float, base: Vector3, rot: Vector3) -> void:
	var u := minf(_elapsed/PrepBait.SLICE_SWING,1)
	var recovery := clampf((_elapsed-PrepBait.SLICE_SWING)/.22,0,1)
	_hand_rig.visible = not _hud.is_modal_blocking()
	var kick := clampf((_elapsed-PrepBait.SLICE_HIT)/.18,0,1)
	_camera.rotate_object_local(Vector3.RIGHT,deg_to_rad(-1.35*sin(PI*kick)*(1-kick)*1.7))
	_camera.rotate_object_local(Vector3.BACK,deg_to_rad(.85*sin(TAU*u)))

	var count := PrepBait.SLICE_COUNT + int(_prep.with_clip)
	while _next_crumb < count:
		var at := PrepBait.SLICE_FIRST + _next_crumb*PrepBait.SLICE_STEP
		if _next_crumb == PrepBait.SLICE_COUNT:
			at = PrepBait.SLICE_BONUS
		if _elapsed < at:
			break
		if _next_crumb == 0:
			_released = true
			Sfx.play_slice_sweep(PrepBait.SLICE_BONUS - PrepBait.SLICE_FIRST)
			_slice_targets = _swarm.slice_targets(_throw)
		var origin := _prep.drop_slice_piece(_next_crumb,at)
		# SwarmSim runs after us and will add this frame's delta.
		_swarm.launch_slice_crumb(_throw,_next_crumb,origin,_slice_targets,_elapsed-at-delta)
		_next_crumb += 1
		if _next_crumb == count:
			_prep.clear(false)
	_prep.sweep_slice(u,recovery,base,rot,true)
	_unlock_swing(int(_throw.bait_def.size)-1)
	if recovery >= 1:
		# The sweep clears the loose crumbs. Keep the torn section and its grip.
		if not _reloaded:
			_eating.begin(_prep,_throw.bait_def.id,_throw.get("portion",0))
			_reloaded = true
		_hand_rig.hide()
		var age := _elapsed-PrepBait.SLICE_SWING-.22
		_eating.sample(_prep,_camera,age)
		_prep.stage.visible = not _hud.is_modal_blocking()
		if age >= 3.09:
			_eating.reset(_prep)
			_throw = {}
			_sync_visuals()

func _unlock_swing(k: int) -> void:
	if not _unlocked and _elapsed >= PrepBait.LOCK[k]:
		_unlocked = true
		if _throw.has("throw_id"):
			GameState.unlock_park_throw(_throw.throw_id)

func _waiting_for_bread() -> bool:
	var idx := GameState.selected_bag_idx
	return GameState._is_bait_throwable(idx) and GameState.bread_used(idx)>0

func _is_pack(food: Dictionary) -> bool:
	var id := str(food.get("id",""))
	return PACKS.has(id) and Bait.has_part(id, "Open") and Bait.has_part(id, str(PACKS[id].open))

## 왼손 봉지(left bait) 로컬 좌표 → 카메라 로컬
func _left_bait_point(p: Vector3) -> Vector3:
	return (_hand_rig.get_parent() as Node3D).to_local(_left_bait.to_global(p))

## SB-02 v2.0 과자 2종 (감자칩 캔 2클릭 · 강냉이 3클릭)
## 첫 클릭: 개봉(Held→Open + Strip/Lid 퇴장) → 한 움큼 → 부채꼴 휙!  (방출 순간 왼손 파츠가 줄어든다)
## 다음 클릭: 개봉 없이 입구로 손끝 → 한 움큼 → 휙!  마지막 클릭은 탈탈 털어 휙 뒤 빈 용기 퇴장.
func _animate_pack(delta: float, food: Dictionary, k: int) -> void:
	var active := not _throw.is_empty()
	var id: String = food.id
	var spec: Dictionary = PACKS[id]
	var plan_on := not _plan.is_empty()
	var running := active and (not plan_on or _click_on)
	var opening := not plan_on or _click == 0
	var final := not plan_on or _click >= _plan.size() - 1
	var e := 0.0
	var previous := _elapsed
	if running:
		_elapsed += delta
		# 이미 열린 용기: 개봉 구간을 건너뛰고 입구로 바로 손을 뻗는다
		var skip: float = 0.0 if opening else PACK_T.tear - .07
		previous += skip
		e = _elapsed + skip
	elif active:
		_click_idle += delta
	_hand_lag = _hand_lag.lerp(_look_offset,1.0-exp(-9.0*delta))
	var offset := _look_offset - _hand_lag
	var sway := Vector3(-offset.x*.06, sin(_time*2.0)*.008 + offset.y*.05, 0)
	var T: Dictionary = PACK_T
	# --- 왼손: 파지 → 뜯길 때 반동 4° → 앞으로 기울여 입구를 연다 → 빈 용기 내리기 ---
	var bag := id == "snack_popcorn"
	var lpos := (Vector3(-.48,-.335,-.98) if bag else TEAR_L_REST) + sway
	var lrot := TEAR_L_ROT + Vector3(0,0,-_look_offset.x*3)
	if bag:
		lrot = Vector3(-38,0,11) + Vector3(0,0,-_look_offset.x*3)
	var tear := clampf((e-T.pinch)/(T.tear-T.pinch),0,1) if running and opening else 0.0
	var te := 1.0-pow(1.0-tear,3)
	lrot.z -= 4.0*sin(PI*tear)
	lpos.x -= .012*te
	var tilt := smoothstep(T.tear, T.dip, e) if running else 0.0
	var tilt_back := 1.0 - smoothstep(T.end, T.end + .2, e) if running and not final else 1.0
	if bag:
		lrot.z += 13.0*tilt*tilt_back
	else:
		lrot.x += 15.0*tilt*tilt_back
	lpos += Vector3(.02,.03,-.02)*tilt*tilt_back
	if running and final and plan_on and _plan.size() > 1:
		# 마지막 클릭: 한 번 더 깊게 기울여 오른손 위로 탈탈 (감자칩 45° · 강냉이 뒤집기)
		var shake := smoothstep(T.tear - .07, T.dip, e) * (1.0 - smoothstep(T.grab, T.rel, e))
		lrot.z -= (45.0 if id == "snack_chips" else 30.0) * shake
		lrot.z += sin(e * 42.0) * 5.0 * shake
		lpos.y += .015 * absf(sin(e * 42.0)) * shake
	elif running and not opening:
		# 강냉이 2클릭: 남은 봉지를 한 뼘 앞으로 밀어 잡는다
		lpos += Vector3(.02, 0, -.03) * tilt * tilt_back
	_left_rig.position = lpos
	_left_rig.rotation_degrees = lrot
	# --- 오른손: 개봉 파츠 꼬집기 → 찌익/뻥 → 입구로 쏙 → 쥐고 휙 ---
	var corner: Vector3
	var mouth: Vector3
	var inside: Vector3
	# 가로 용기(+X 끝이 입구): 뚜껑/매듭 중심을 집고, 입구 → 안쪽으로 손끝을 넣는다
	var open_c := Bait.part_center(id, str(spec.open))
	corner = _left_bait_point(open_c)
	# The corn bag shortens from the opening, the left end stays supported.
	var lip := open_c
	if bag:
		lip = Vector3(_left_bait.mesh.get_aabb().end.x-.008,0,0)
	mouth = _left_bait_point(lip)
	inside = mouth - _left_rig.basis * _left_bait.basis.x.normalized() * .085
	var hover := corner + Vector3(.27,-.41,.025)
	if bag:
		hover = _left_bait_point(lip + Vector3(-.074,.013,.041))
	var target := hover
	var rrot := TEAR_R_ROT + Vector3(0,0,-_look_offset.x*3)
	var ropen := .75
	var lifted := mouth + (Vector3(.10,.09,.025) if bag else Vector3(.03,.08,.0))
	if running:
		var torn_to := corner + Vector3(.15,.07,-.02)
		if opening:
			var reach := smoothstep(0, T.pinch, e)
			target = hover.lerp(corner, reach)
			ropen = lerpf(.75, .0, smoothstep(.5,1.0,reach))
			target = target.lerp(torn_to, te)
			rrot.z += 22.0*te
		var from := torn_to if opening else hover
		# 입구로: 뜯은 띠/뚜껑을 놓고(ropen↑) 손끝을 용기 안으로
		var to_mouth := smoothstep(T.tear, T.tear + .05, e)
		var dip := smoothstep(T.tear + .04, T.dip, e)
		var up := smoothstep(T.dip, T.grab, e)
		if to_mouth > 0:
			target = from.lerp(mouth + Vector3(.0,.04,.0), to_mouth)
			ropen = lerpf(ropen, .7, to_mouth*(1.0-dip))
			if opening:
				rrot.z -= 22.0*to_mouth
		if dip > 0:
			target = target.lerp(inside, dip*(1.0-up))
			ropen = lerpf(ropen, .0, dip)
		if up > 0:
			target = inside.lerp(lifted, up)
			rrot.x -= 26.0*up
		# 손목 스냅 부채꼴
		var snap := clampf((e-T.grab)/(T.end-T.grab),0,1)
		if snap > 0:
			var se := 1.0-pow(1.0-snap,3)
			target = lifted.lerp(lifted + Vector3(-.03,.11,-.28), se)
			rrot.x += lerpf(-26.0, 40.0, se)
			rrot.z -= 16.0*se
			ropen = smoothstep(.45,.75,snap)
		var back := smoothstep(T.end, T.end + .2, e)
		if back > 0:
			target = target.lerp(hover, back)
			rrot = rrot.lerp(TEAR_R_ROT, back)
			ropen = lerpf(ropen, .75, back)
	# 장전: 마지막 클릭 뒤 빈 용기를 아래로 쓱 → 다음 먹이
	var reload_t := clampf((e-T.end-.04)/.26,0,1) if running and final else 0.0
	if reload_t > 0:
		var last := bool(_throw.get("is_last",false))
		var dip2 := sin(PI*reload_t) if not last else smoothstep(0,1,reload_t)
		var drop := Vector3(0,-(.65 if last else .32)*dip2,.05*dip2)
		_left_rig.position += drop
		target += drop*.4
		if reload_t >= .5 and not _reloaded:
			_reloaded = true
			_show_food(GameState.get_selected_bait_def())
	# Wrap around the cylinder or pinch the softer bag below its seam.
	var press := sin(PI*tear)*2.0 + tilt*tilt_back
	var can := not bag
	_left_fingers.pose(0,Vector3(3,6,4) + Vector3.ONE*press, -3 if can else 2)
	for digit in range(1,5):
		var curl := float(([0,2,4,6] if can else [-9,-8,-6,-3])[digit-1]) + press
		_left_fingers.pose(digit,Vector3(curl,1.25*curl,.65*curl),(digit-2.5)*1.5)
	var brace := 1.0 - smoothstep(0 if opening else T.tear-.07,T.pinch if opening else T.tear+.05,e) + smoothstep(T.end,T.end+.2,e)
	rrot = rrot.lerp(Vector3(15,-25,-26) if bag else Vector3(12,-10,-8),brace)
	ropen = lerpf(ropen,1.0,brace)
	_fingers.pinch(ropen,1.0-.94*brace)
	_hand_rig.rotation_degrees = rrot
	var pinch_local := _hand_rig.to_local(_fingers.pinch_point())
	_hand_rig.position = target - _hand_rig.basis*pinch_local
	# --- 개봉!: Open 스왑 + 띠/뚜껑은 오른손이 받아 들고 가다 날려 보낸다 ---
	var strip: MeshInstance3D = _right_extra[0] if not _right_extra.is_empty() else null
	var open_part := str(spec.open)
	if running and opening and _splits == 0 and tear >= .25:
		_splits = 1
		_left_part = "Open"
		Bait.apply_part(_left_bait, id, "Open")
		if strip != null:
			_hand_over(id, open_part, strip)
			strip.transform = _hand_rig.global_transform.affine_inverse() * _left_bait.global_transform
		if bag:
			Sfx.play_bag_open(true)
		else:
			Sfx.play_chip_lid()
		_spawn_tear_crumbs(id, corner, food.color)
	if running and opening and _splits == 1 and e >= T.tear + .02 and strip != null and strip.visible:
		# 다 뜯은 띠 / 딴 뚜껑: 손에서 놓여 우측 밖으로 포물선을 그리며 사라짐
		_splits = 2
		var fly := MeshInstance3D.new()
		Bait.apply_part(fly, id, open_part)
		_camera.add_child(fly)
		fly.global_transform = strip.global_transform
		strip.visible = false
		var lid := open_part == "Lid"
		_tear_crumbs.append({"node":fly,"vel":Vector3(1.1,.75 if lid else .45,.05),"life":.3 if lid else .24,"spin":11.0 if lid else 7.0})
	if running and bag and previous < T.dip and e >= T.dip:
		Sfx.play_bag_reach(1.32)
	# 한 움큼: 손끝에 과자 1개가 보이다가 방출 순간 사라진다
	var grab_node: MeshInstance3D = _right_extra[1] if _right_extra.size() > 1 else null
	if grab_node != null:
		var showing: bool = running and e >= T.dip and not _released
		if showing and not grab_node.visible:
			Bait.apply_part(grab_node, id, "Bite")
			grab_node.transform = Transform3D(Basis.from_euler(Vector3(0, .4, .9)), pinch_local - Bait.part_center(id, "Bite"))
		grab_node.visible = showing
	# --- 방출 ---
	var release_now := false
	if running and not _released and e >= T.rel:
		release_now = true
		_released = true
		Sfx.play_scatter(food.family, k)
		var origin := _hand_rig.to_global(pinch_local)
		if _throw.get("intro",false):
			_swarm.launch_intro_throw(origin)
		elif _plan.size() <= 1:
			_swarm.launch_bait_throw(_throw, origin)
		elif _click == 0:
			_swarm.launch_bait_throw(_throw, origin, true)
		elif final:
			_swarm.release_held(origin)   # 마지막 한 움큼 + 장비 덤 조각까지
		else:
			_swarm.release_next(origin)
		# 방출 프레임에 왼손 잔여량이 줄어든다 (Open → Half / TwoThird → Third)
		var after: Array = spec.after
		var left_after := str(after[mini(_click, after.size() - 1)])
		if left_after != _left_part and Bait.has_part(id, left_after):
			_left_part = left_after
			Bait.apply_part(_left_bait, id, left_after)
		var o_local := _camera.to_local(origin)
		_spawn_tear_crumbs(id, o_local, food.color)
		_spawn_tear_crumbs(id, o_local, food.color)
	if running:
		var kick := clampf((e-T.rel)/.18,0,1)
		_camera.rotate_object_local(Vector3.RIGHT,deg_to_rad(-Bait.PUNCH[k]*sin(PI*kick)*(1-kick)*1.3))
		if not _unlocked and _released and e >= T.rel + (Bait.LOCK[k] - T.rel) * (1.0 if opening else .0):
			_unlocked = true
			if _throw.has("throw_id"):
				GameState.unlock_park_throw(_throw.throw_id)
	var show := not _hud.is_modal_blocking() and (active or GameState.get_remaining_baits_count()>0)
	_hand_rig.visible = show
	_left_rig.visible = show
	_held_bait.visible = false
	if not running and strip != null:
		strip.visible = false
	if not active:
		_splits = 0
		if _left_part != "Held":
			_left_part = "Held"
			Bait.apply_part(_left_bait, id, "Held")
	_left_bait.visible = _left_part != "" and not (_reloaded and (bool(_throw.get("is_last",false)) or GameState.get_remaining_baits_count()<=0))
	if running and not final and e >= T.end + .22 and not release_now:
		_click_on = false   # 다음 클릭까지 남은 용기를 쥔 채 대기
	if active and running and final and reload_t >= 1 and not release_now:
		_throw = {}
		_plan = []
		_click_on = false
		_splits = 0
		_sync_visuals()
	# 하루 마지막 먹이: 정산이 끝났는데 용기에 남아 있으면 손이 알아서 마저 뿌린다
	if active and not _click_on and _pack_clicks_left() > 0 and GameState.day_finish_pending and _click_idle > .6:
		_next_pack_click()

func _next_pack_click() -> bool:
	if _pack_clicks_left() <= 0:
		return false
	if _click_on:
		var k := int(_throw.bait_def.size) - 1
		if not _released or _elapsed < Bait.LOCK[k]:
			return true   # 아직 이번 토막을 던지는 중: 입력만 삼킨다
	_click += 1
	_begin_click()
	return true

func _reset_pack_hold() -> void:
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
	if family == "bread" and food.id in PrepBait.LONG_LOAVES:
		base += Vector3(-.205,.083,.125)
	var rot := Vector3(size_pitch,0,-_look_offset.x*4)
	var opened := 0.0
	var release_now := false
	if active:
		var previous := _elapsed
		_elapsed += delta
		if food.id=="snack_shrimp":
			_hand_rig.visible = not _hud.is_modal_blocking()
			_prep.snack(base,rot,_elapsed)
			if previous < -.91 and _elapsed >= -.91:
				Sfx.play_bag_open()
			if previous < -.49 and _elapsed >= -.49:
				Sfx.play_bag_reach(1.16)
			if not _released and _elapsed >= _prep.SNACK_RELEASE:
				_released = true
				Sfx.play_scatter(family,k)
				_swarm.launch_bait_throw(_throw,_prep.bits.global_position)
			_unlock_swing(k)
			for at in [.84,1.75]:
				if previous < at and _elapsed >= at:
					Sfx.play_bag_reach(1.08 if at < 1.0 else .98)
			for at in [1.21,2.13]:
				if previous < at and _elapsed >= at:
					Sfx.play_snack_crunch(at > 2.0)
			if _elapsed >= _prep.SNACK_END:
				_prep.clear()
				_throw = {}
				_sync_visuals()
			return
		if family == "bread" and previous < 0:
			_hand_rig.visible = not _hud.is_modal_blocking()
			_prep.animate(food,base,rot,minf(1,1+_elapsed/PrepBait.prep_duration(food.id,_prep.portion)))
			if _elapsed < 0:
				_feed_follow = maxf(0,_feed_follow-delta)
				return
		if food.family == "bread":
			_animate_slice_sweep(delta,base,rot)
			return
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
	_hand_rig.visible = not _hud.is_modal_blocking() and (not _throw.is_empty() or GameState.intro_throw_pending or GameState.get_remaining_baits_count()>0) and not (_throw.is_empty() and _waiting_for_bread())
	if family == "bread":
		if food.id in PrepBait.LONG_LOAVES:
			_prep.hold_long_loaf(food.id)
		else:
			_fingers.hold_bread(.68,food.id)
		return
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

func _finish_march() -> void:
	_hud.march_playing = false
	_hud._refresh_all()

func _update_sms_intro(delta: float) -> void:
	var prev := _intro_time
	_intro_time += delta
	var t := _intro_time
	if prev < .89 and t >= .89:
		Sfx.play_pocket()
	if prev < .7 and t >= .7:
		Sfx.play_sms_alert()
	if t < .72:
		_title.hands(smoothstep(.06,.58,t))
	else:
		_title.knees.hide()
		_prep.stage.hide()
		_hand_rig.hide()
	if t >= 4.2 and not _stowing:
		_stowing = true
		Sfx.play_pocket()
	var phone := smoothstep(.89,1.40,t)*(1-smoothstep(4.2,4.77,t))
	_hud.set_rejection_phone(phone)
	_hud.set_cinematic_subtitle("…47번째 탈락이네. 에라 모르겠다, 구청 앞 비둘기나 먹여서 구청장이나 해야지." if t>=1.65 and t<4.2 else "")
	var enter := smoothstep(4.25,SMS_INTRO_DURATION,t)
	_camera.fov = lerpf(46,60,enter)
	_camera.look_at((CAM_BASE_POS+Vector3.FORWARD*22.25).lerp(CAM_BASE_LOOK,enter),Vector3.UP)
	if t>=4.74:
		_hand_rig.show()
		_held_bait.show()
		_fingers.hold_bread(.68)
		_hand_rig.rotation = Vector3.ZERO
		_hand_rig.position = _hand_base_pos-Vector3.UP*.68*(1-smoothstep(4.74,5.2,t))
	if t>=SMS_INTRO_DURATION:
		GameState.finish_title_transition()

func _process(delta: float) -> void:
	# Every frame, whatever food or phase comes next: they used to freeze in front of the camera
	# when the hand moved on (chips → feed, market) before their .42s were up.
	_update_tear_crumbs(delta)
	if _hud.march_playing and (GameState.phase!=GameState.Phase.PROTEST or _swarm.flock.march>=_swarm.flock.MARCH_LENGTH):
		_finish_march()
	if _swarm.flock.march>=0:
		_protest_zoom = smoothstep(.0,1.95,_swarm.flock.march)
	_time += delta

	# === A. 구포구청 광장 1인칭 타이틀 → 불합격 문자 인트로 (juice-local) ===
	if GameState.title_active:
		_camera.position = CAM_BASE_POS
		_camera.fov = 46
		_camera.look_at(CAM_BASE_POS+Vector3.FORWARD,Vector3.UP)
		if GameState.title_transitioning:
			if GameState.title_opening_sms:
				_update_sms_intro(delta)
		else:
			_left_rig.visible = false
			_title.advance(delta)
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

	if _protest_zoom > 0.0 and _swarm.flock.march<0:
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
		var free := _throw.is_empty() and not _hud.is_modal_blocking() and not GameState.throw_input_locked and _hud.visible
		var glance := _bench_baits.inspect_bag(delta, m_pos, free)
		_camera.rotate_object_local(Vector3.RIGHT, -0.85 * glance)
		_hand_rig.position.y -= .82 * smoothstep(0, .53, glance)
		if _left_rig.visible:
			_left_rig.position.y -= .82 * smoothstep(0, .53, glance)
	else:
		_reset_pack_hold()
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
		_fp_pos.x = clampf(_fp_pos.x, -3.55, 2.4)
		_fp_pos.z = clampf(_fp_pos.z, 78.25, 83.10)
		if _fp_pos.z < 82.05:      # 행거 · 빨래바구니 · 냉장고 앞
			_fp_pos.x = minf(_fp_pos.x, 1.3)
		if _fp_pos.z < 79.05 and _fp_pos.x > -.16:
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
			_hud.set_room_interact_prompt("[클릭 / E] 302호 가방 싸기 (현재 %d / %d칸)" % [GameState.get_bag_used_slots(), GameState.get_bag_capacity()])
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
