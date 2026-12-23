extends CanvasLayer
class_name IncHUD

## ============================================================================
## 구구단 v4.2 초슬림 UI 컨트롤러
## - 공원 낮: 미니 알약 2개 + 연쇄 리본 + 하단 먹이 블록만 (3D 시야 85% 개방!)
## - 저녁 마켓: 진짜 세로 스마트폰 1대 (택배 주문 / 동물 팔기 2탭)
## - 복도 & 3D 자취방: UI 밀도 0% (물건 위 미니 배지 + 중앙 점 + 오브젝트별 초미니 팝업!)
## ============================================================================

signal shake_requested(amount: float)
signal room_popup_closed
signal desk_sleep_requested
signal desk_back_requested
const InkUI = preload("res://scripts/ui/ink_ui.gd")
const ArrivalPill = preload("res://scripts/ui/arrival_pill.gd")
const DialogueCast = preload("res://scripts/ui/dialogue_cast.gd")
const DisplaySettings = preload("res://scripts/ui/display_settings.gd")
const UISkin = preload("res://scripts/ui_skin.gd")
var _font: Font
var _root: Control

# === 타이틀 & 시네마틱 오버레이 ===
const TitleMenu = preload("res://scripts/title_menu.gd")
var _title_layer: TitleMenu
var _title_continue_btn: Button
var _cinematic_fade: ColorRect
var _cinematic_sub_lbl: Label
var _phone_sms_panel: PanelContainer
var _opening_sms := false

# === 공원 낮 (초슬림 미니 알약 + 하단 먹이 블록) ===
var _park_hud: Control
var _verdict: Label
var _counter: OpenCounter  # ADR-033 오픈 타이포 (구 KraftNote 수첩 대체)
var _gear_btn: Button
var _coin_floats: Control
var _equip_popover: PanelContainer
var _equip_pop_box: VBoxContainer
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0

# 클로버핏식 순차 연쇄 폭발 리본 & 숫자 롤링
var _cascade_box: VBoxContainer
var _cascade_queue: Array[Dictionary] = []
var _cascade_step_timer: float = 0.0
var _cascade_clear_timer: float = 0.0
var _cascade_combo_idx: int = 0

# === 복도 & 3D 자취방 미니 HUD ===
var _room_hud: Control
var _room_dot: PanelContainer
var _room_prompt_panel: PanelContainer
var _room_prompt_lbl: Label
var _room_entered: bool = false
var _room_parcels_in: bool = false

# 3D 자취방 오브젝트별 초미니 단일 팝업
var _laptop: LaptopOS
var _desk_layer: Control
var _desk_sleep_btn: Button
var _desk_sleep_sub: Label
var _desk_back_btn: Button
var _desk_hint: Label
var _desk_focus := false
signal desk_badge_pressed(id: String)
var _desk_badges: Dictionary = {}   # id -> Button (3D 물건 바로 위 미니 배지)
var _home_sms: HomeSms
var _bag_check: BagCheck
var _menu_btn: Button          # 구구마켓 · 자취방 우상단 [메뉴] (공원은 _park_hud 안에 있음)
var _sms_tween: Tween
var _parcel_modal: ParcelModal
var _bag_modal: BagModal
var _room_parcel_popup: PanelContainer
var _rp_unbox_all_btn: Button
var _rp_parcel_box: VBoxContainer
var _rp_equip_box: VBoxContainer

var _room_rack_popup: PanelContainer
var _rr_box: VBoxContainer

var _room_board_popup: PanelContainer
var _board_tab_meta: Button
var _board_tab_codex: Button
var _board_stamps_lbl: Label
var _board_meta_scroll: ScrollContainer
var _board_meta_grid: GridContainer
var _board_codex_scroll: ScrollContainer
var _board_codex_grid: GridContainer
var _board_mode: String = "meta"

# === 세로 스마트폰 구구마켓 (450×630) ===
var _phase_backdrop: ColorRect
var _phone := preload("res://scripts/market_phone.gd").new()
var _market_panel: Control
var _market_app: GuguMarketApp
# Aliases into the 5-tab app (kept for juice tests / older bindings).
var _market_tab_buy: Button
var _market_tab_sell: Button
var _market_buy_scroll: Control
var _market_sell_scroll: Control
var _market_equip_box: VBoxContainer
var _market_bait_box: VBoxContainer
var _market_sell_box: VBoxContainer
var _market_done_btn: Button
var _market_done_title: Label
var _market_done_sub: Label

# === 시위 / 이벤트 / 엔딩 / 설정 ===
var _protest_panel: ResultCard

var _event_panel: PanelContainer
var _dialogue: DialogueBox
var _event_shown := ""

var _end_panel: ResultCard

var _settings_panel: SettingsPanel
var _density_segs: Array = []   # 설정 v3 군집 밀도 세그먼트 (낮음 · 보통 · 높음)
var march_playing := false

func density_label(_index: int) -> void:
	_settings_panel.sync("swarm_density")


func _ready() -> void:
	layer = 10
	_font = UISkin.BODY
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_park_hud()
	_build_room_hud_and_popups()
	_build_phone_market_and_modals()
	_build_settings_modal()
	_laptop = LaptopOS.new()
	_laptop.visible = false
	_root.add_child(_laptop)   # main mounts it into the 3D laptop's SubViewport (DeskLaptop)
	_build_desk_layer()
	_parcel_modal = ParcelModal.new()
	_parcel_modal.closed.connect(func(): room_popup_closed.emit())
	_root.add_child(_parcel_modal)
	_bag_check = BagCheck.new()
	_root.add_child(_bag_check)
	_bag_modal = BagModal.new()
	_bag_modal.closed.connect(func(): room_popup_closed.emit())
	_root.add_child(_bag_modal)
	_counter = OpenCounter.new()
	_counter.position = Vector2(24, 18)
	_counter.visible = false
	_counter.stamped.connect(func(): shake_requested.emit(0.18))
	_root.add_child(_counter)
	_build_title_and_intro_overlays()
	_setup_market_motion()

	GameState.state_changed.connect(_refresh_all)
	GameState.phase_changed.connect(_on_phase_changed)
	GameState.title_pickup_started.connect(_exit_title)
	GameState.title_dismissed.connect(_enter_game)
	GameState.bait_throw_resolved.connect(_on_bait_throw_resolved)
	GameState.morning_cat_gift.connect(_on_morning_cat_gift)
	GameState.money_changed.connect(_on_money_changed)

	_refresh_all()

func is_modal_blocking() -> bool:
	if market_input_locked() or _settings_panel.visible or _equip_popover.visible:
		return true
	if _parcel_modal.visible or _bag_modal.visible or _home_sms.visible or _bag_check.visible:
		return true
	if _room_parcel_popup.visible or _room_rack_popup.visible or _room_board_popup.visible:
		return true
	if GameState.phase == GameState.Phase.HOME_PREP or GameState.phase == GameState.Phase.PARK_DAY:
		return false
	return true

func toggle_settings() -> void:
	_settings_panel.visible = not _settings_panel.visible
	if not _settings_panel.visible:
		room_popup_closed.emit()

func set_room_state(entered: bool, parcels_in: bool) -> void:
	_room_entered = entered
	_room_parcels_in = parcels_in
	if entered and parcels_in:
		_show_toast("택배를 방에 들여놨다!", 3.2, Color("#ffd166"))
	_refresh_room_hud()

func show_room_flavor_line(text: String) -> void:
	_show_toast(text, 3.0, Color("#e2e8f0"))

func set_room_interact_prompt(text: String) -> void:
	if _room_prompt_panel == null:
		return
	var show_it: bool = (text != "") and GameState.phase == GameState.Phase.HOME_PREP and not is_modal_blocking()
	_room_prompt_panel.visible = show_it
	if show_it:
		_room_prompt_lbl.text = UISkin.plain(text)

func open_room_popup(kind: String) -> void:
	close_room_popups(false)
	match kind:
		"parcel":
			_room_parcel_popup.visible = true
			_refresh_room_parcel_popup()
		"bag":
			_bag_modal.open()
		"rack":
			_room_rack_popup.visible = true
			_refresh_room_rack_popup()
		"board":
			_room_board_popup.visible = true
			_refresh_board_popup()
	_refresh_room_hud()

## ADR-025 · ADR-028 rev. A: desk seat on/off. Nothing covers the 3D room: only the
## small "내일 출격 ▶" post-it (bottom-right), a hover hint and, while zoomed into the
## laptop, a "← 책상으로" button (top-right).
func show_desk(on: bool) -> void:
	if on and not _laptop.visible:
		_laptop.visible = true
		_laptop.opened()
		_desk_focus = false
	elif not on:
		_laptop.visible = false
		_parcel_modal.visible = false
		_bag_modal.visible = false
		_desk_focus = false
	_refresh_all()

func laptop_os() -> LaptopOS:
	return _laptop

func set_desk_focus(on: bool) -> void:
	_desk_focus = on
	if on:
		set_desk_hint("")
	_refresh_desk_layer()

func set_desk_hint(text: String) -> void:
	_desk_hint.text = text
	_desk_hint.visible = text != "" and _laptop.visible and not _desk_focus and not is_modal_blocking()

func desk_notify(text: String) -> void:
	_show_toast(text, 2.6, Color("#ff8585"))

func close_desk_lid() -> void:
	_laptop.close_lid()

func _build_desk_layer() -> void:
	_menu_btn = Button.new()
	_menu_btn.text = "메뉴"
	InkUI.dark_button(_menu_btn, 17, 8)
	_root.add_child(_menu_btn)
	_menu_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_menu_btn.offset_right = -24
	_menu_btn.offset_left = -100
	_menu_btn.offset_top = 22
	_menu_btn.offset_bottom = 62
	_menu_btn.hide()
	_menu_btn.pressed.connect(toggle_settings)
	_desk_layer = Control.new()
	_desk_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_desk_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk_layer.visible = false
	_root.add_child(_desk_layer)
	# bottom-right post-it: 내일 출격 ▶ (also: click the 3D bed)
	_desk_sleep_btn = Button.new()
	_desk_sleep_btn.anchor_left = 1.0
	_desk_sleep_btn.anchor_right = 1.0
	_desk_sleep_btn.anchor_top = 1.0
	_desk_sleep_btn.anchor_bottom = 1.0
	_desk_sleep_btn.offset_left = -262
	_desk_sleep_btn.offset_right = -22
	_desk_sleep_btn.offset_top = -134
	_desk_sleep_btn.offset_bottom = -22
	_desk_sleep_btn.pivot_offset = Vector2(120, 56)
	_desk_sleep_btn.rotation_degrees = -1.5
	UISkin.png_button(_desk_sleep_btn, "ui_postit_button_yellow", 22)
	_desk_sleep_btn.pressed.connect(func(): desk_sleep_requested.emit())
	var dv := VBoxContainer.new()
	dv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dv.offset_top = 20
	dv.alignment = BoxContainer.ALIGNMENT_CENTER
	dv.add_theme_constant_override("separation", 0)
	dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk_sleep_btn.add_child(dv)
	var t := UISkin.text("내일 출격 ▶", 23, Color("#c92a2a"), true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_child(t)
	_desk_sleep_sub = UISkin.text("노트북 덮고 취침", 13, Color("#5c4a33"))
	_desk_sleep_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desk_sleep_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_child(_desk_sleep_sub)
	_desk_layer.add_child(_desk_sleep_btn)
	# top-right: ← 책상으로 (only while zoomed into the laptop)
	_desk_back_btn = Button.new()
	_desk_back_btn.anchor_left = 1.0
	_desk_back_btn.anchor_right = 1.0
	_desk_back_btn.offset_left = -256
	_desk_back_btn.offset_right = -114
	_desk_back_btn.offset_top = 22
	_desk_back_btn.offset_bottom = 62
	_desk_back_btn.text = "← 책상으로"
	UISkin.app_button(_desk_back_btn, Color(0.08, 0.09, 0.12, 0.82), Color.WHITE, 19, 16)
	_desk_back_btn.pressed.connect(func(): desk_back_requested.emit())
	_desk_layer.add_child(_desk_back_btn)
	# hover hint (bottom-centre)
	_desk_hint = UISkin.text("", 17, Color.WHITE)
	_desk_hint.anchor_left = 0.5
	_desk_hint.anchor_right = 0.5
	_desk_hint.anchor_top = 1.0
	_desk_hint.anchor_bottom = 1.0
	_desk_hint.offset_left = -260
	_desk_hint.offset_right = 260
	_desk_hint.offset_top = -64
	_desk_hint.offset_bottom = -28
	_desk_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desk_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_desk_hint.add_theme_stylebox_override("normal", UISkin.flat(Color(0.06, 0.07, 0.1, 0.72), 16, 8))
	_desk_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk_hint.visible = false
	_desk_layer.add_child(_desk_hint)
	# ADR-039: 긴 할 일 줄 대신 3D 물건 바로 위의 배지. 누르면 그 물건을 누른 것과 같다.
	for spec in [["box", InkUI.ORANGE, Color.WHITE], ["bag", InkUI.YELLOW, InkUI.INK], ["bed", InkUI.OFFWHITE, InkUI.INK]]:
		var b := Button.new()
		var id: String = spec[0]
		b.name = "Badge_" + id
		b.visible = false
		InkUI.dark_button(b, 18, 7)
		b.add_theme_stylebox_override("normal", InkUI.sheet(spec[1], 7, 3))
		for k in ["font_color", "font_focus_color"]:
			b.add_theme_color_override(k, spec[2])
		b.pressed.connect(func(): desk_badge_pressed.emit(id))
		_desk_layer.add_child(b)
		_desk_badges[id] = b

func hide_desk_controls() -> void:
	_desk_layer.hide()
	_menu_btn.hide()

func _refresh_desk_layer() -> void:
	if _desk_layer == null:
		return
	var on: bool = _laptop.visible and GameState.phase == GameState.Phase.HOME_PREP
	_desk_layer.visible = on
	if not on:
		return
	var m: Dictionary = GameState.get_laptop_model()
	_desk_sleep_btn.visible = not _desk_focus and not _home_sms.visible
	_desk_sleep_btn.modulate = Color.WHITE if m.sleep_enabled else Color(1, 1, 1, 0.62)
	_desk_back_btn.visible = _desk_focus
	if _desk_focus or is_modal_blocking():
		_desk_hint.visible = false

## main이 매 프레임 3D 물건 윗면의 화면 좌표를 넘긴다. pos == INF 는 숨김.
func place_desk_badge(id: String, pos: Vector2) -> void:
	var b: Button = _desk_badges[id]
	b.visible = pos != Vector2.INF and not _desk_focus and not is_modal_blocking()
	if not b.visible:
		return
	match id:
		"box": b.text = "! %d개" % GameState.get_home_parcel_count()
		"bag": b.text = "%d / %d칸" % [GameState.get_bag_used_slots(), GameState.get_bag_capacity()]
		"bed": b.text = "내일 출격"
	b.reset_size()
	var bob := sin(Time.get_ticks_msec() * 0.004 + b.get_index()) * 2.5
	b.position = (pos - Vector2(b.size.x * 0.5, b.size.y + 10.0 - bob)).round()

## ADR-038: 책상에 앉은 뒤 안 읽은 문자가 있으면 폰을 꺼내 보여 준다.
func show_home_sms() -> void:
	if GameState.home_sms.is_empty() or _home_sms.visible or GameState.phase != GameState.Phase.HOME_PREP:
		return
	_home_sms.open()
	Sfx.play_sms_alert()
	_refresh_all()
	if _sms_tween:
		_sms_tween.kill()
	_pocket(1.0)
	_sms_tween = create_tween()
	_sms_tween.tween_method(_pocket, 1.0, 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func close_home_sms(pack_bag := false) -> void:
	if not _home_sms.visible or GameState.home_sms.is_empty():
		return
	GameState.read_home_sms()
	Sfx.play_ui_click()
	if _sms_tween:
		_sms_tween.kill()
	_sms_tween = create_tween()
	_sms_tween.tween_method(_pocket, 0.0, 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_sms_tween.tween_callback(func():
		_home_sms.hide()
		_refresh_all()
		if pack_bag:
			open_bag_modal()
	)

func open_parcel_modal() -> void:
	_parcel_modal.open()

## ADR-039: 창고에 더 챙길 먹이가 있으면 자기 전에 한 번 물어본다. go = [그냥 출발]을 눌렀을 때 할 일.
func ask_bag_before_sleep(go: Callable) -> void:
	for sig: Signal in [_bag_check.open_bag, _bag_check.go_anyway]:
		for c in sig.get_connections():
			sig.disconnect(c.callable)
	_bag_check.open_bag.connect(open_bag_modal)
	_bag_check.go_anyway.connect(go)
	_bag_check.ask()

## ADR-037: the canvas eco-bag on the desk.
func open_bag_modal() -> void:
	_bag_modal.open()

func close_room_popups(emit_sig: bool = true) -> void:
	_parcel_modal.visible = false
	_bag_modal.visible = false
	_bag_check.visible = false
	_room_parcel_popup.visible = false
	_room_rack_popup.visible = false
	_room_board_popup.visible = false
	_equip_popover.visible = false
	_settings_panel.visible = false
	if emit_sig:
		room_popup_closed.emit()

func notify_room_sleep_blocked() -> void:
	if not GameState.pending_parcels.is_empty() or not GameState.active_rat_choice.is_empty():
		_show_toast("먼저 문 옆에 내려놓은 택배를 모두 뜯어주세요!", 2.5, Color("#ff8585"))
	elif not GameState.unboxed_equips.is_empty():
		_show_toast("뜯은 장비를 「장착 or 버리기」 결정해 주세요!", 2.5, Color("#ff8585"))
	else:
		_show_toast("먼저 책상에서 내일 먹이 가방을 채워주세요!", 2.5, Color("#ff8585"))

## ADR-039: ESC는 어디서든 "맨 위 창 닫기", 닫을 창이 없으면 게임 메뉴.
## 공원 · 자취방의 나머지 ESC(노트북 확대 해제 등)는 main이 처리한다.
func _escape() -> bool:
	if march_playing or GameState.title_transitioning or market_input_locked():
		return false
	if _settings_panel.visible or _room_board_popup.visible or _equip_popover.visible:
		close_room_popups()
		return true
	if _home_sms.visible:
		if not _home_sms.go_back():
			close_home_sms()
		return true
	if _market_panel.visible and _market_app.detail_open:
		_market_app.go_back()
		return true
	if not GameState.title_active and GameState.phase in [GameState.Phase.PARK_DAY, GameState.Phase.HOME_PREP]:
		return false
	toggle_settings()
	return true

func _input(_event: InputEvent) -> void:
	if _event is InputEventKey and _event.pressed and not _event.echo and _event.keycode == KEY_ESCAPE and _escape():
		get_viewport().set_input_as_handled()
		return
	if _settings_panel.visible or _room_board_popup.visible:
		return
	if _home_sms.visible:
		var outside: bool = _event is InputEventMouseButton and _event.pressed and not Rect2(Vector2.ZERO, Vector2(_phone.DISPLAY)).has_point(_phone.screen_transform.affine_inverse() * _event.position)
		if outside:
			close_home_sms()
			get_viewport().set_input_as_handled()
			return
	# ADR-020/027 detail page close: ② click outside the phone (③ ESC is in _escape).
	if _market_panel.visible and _market_app.detail_open and not market_input_locked():
		if _event is InputEventMouseButton and _event.pressed and _event.button_index == MOUSE_BUTTON_LEFT:
			var local: Vector2 = _phone.screen_transform.affine_inverse() * _event.position
			var over_done: bool = [_market_done_btn, _menu_btn].any(func(b): return b.visible and b.get_global_rect().has_point(_event.position))
			if not Rect2(Vector2.ZERO, Vector2(_phone.DISPLAY)).has_point(local) and not over_done:
				_market_app.go_back()
				get_viewport().set_input_as_handled()
				return
	if market_input_locked():
		get_viewport().set_input_as_handled()
		return

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false

	# 클로버핏식 순차 연쇄 폭발 리본 (0.20초 간격)
	if not _cascade_queue.is_empty():
		_cascade_step_timer -= delta
		if _cascade_step_timer <= 0.0:
			var ev: Dictionary = _cascade_queue.pop_front()
			_spawn_cascade_pill(ev)
			_cascade_step_timer = 0.20
			_cascade_clear_timer = 2.4
	elif _cascade_clear_timer > 0.0:
		_cascade_clear_timer -= delta
		if _cascade_clear_timer <= 0.0:
			_clear_children(_cascade_box)

## ============================================================================
## 타이틀 / 시네마틱 API
## ============================================================================
func set_cinematic_fade(alpha: float) -> void:
	if _cinematic_fade != null:
		_cinematic_fade.color = Color(0.04, 0.04, 0.06, clampf(alpha, 0.0, 1.0))
		_cinematic_fade.visible = alpha > 0.005

func set_cinematic_subtitle(text: String) -> void:
	if _cinematic_sub_lbl != null:
		_cinematic_sub_lbl.text = UISkin.plain(text)
		_cinematic_sub_lbl.visible = text != ""

func set_rejection_phone(progress: float) -> void:
	if _phone_sms_panel == null:
		return
	var p: float = clampf(progress, 0.0, 1.0)
	if p <= 0.01 and not _phone_sms_panel.visible:
		return
	_phone_sms_panel.visible = p > 0.01
	# Let the existing intro skip handler receive clicks while reading the SMS.
	_phone.mouse_filter = Control.MOUSE_FILTER_IGNORE if _phone_sms_panel.visible else Control.MOUSE_FILTER_STOP
	_phase_backdrop.mouse_filter = _phone.mouse_filter
	_phone.visible = _market_panel.visible or _phone_sms_panel.visible or _home_sms.visible
	_phase_backdrop.visible = _phone.visible
	_phase_backdrop.material = _phone.focus if _phone.visible else null
	if _phone_sms_panel.visible:
		_pocket(1.0-p)

func _show_toast(msg: String, duration: float = 2.6, col: Color = Color("#ffd166")) -> void:
	_toast_lbl.text = UISkin.plain(msg)
	_toast_lbl.add_theme_color_override("font_color", col.darkened(0.55))
	_toast_panel.visible = true
	_toast_timer = duration

func _exit_title() -> void:
	_opening_sms = GameState.title_opening_sms
	if not _opening_sms:
		_title_layer.hide()
		return
	for button in _title_layer.find_children("*","Button",true,false):
		button.disabled = true
	var tween := create_tween().set_parallel()
	for node in _title_layer.get_children():
		var first := node.get_index()==0
		tween.tween_property(node,"position:y",node.position.y+(-48 if first else 48),.23).set_delay(0 if first else .08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tween.tween_property(node,"modulate:a",0.,.19).set_delay(.05 if first else .12)
	tween.chain().tween_callback(_title_layer.hide)

func _enter_game() -> void:
	_refresh_all()
	if _opening_sms:
		_opening_sms = false

func _on_bait_throw_resolved(_bait_def: Dictionary, events: Array) -> void:
	if _cascade_queue.is_empty():
		_clear_children(_cascade_box)
		_cascade_combo_idx = 0
		_cascade_step_timer = 0.02
	for ev in events:
		_cascade_queue.append(ev)
	_cascade_clear_timer = 2.8 + .20*_cascade_queue.size()

func _spawn_cascade_pill(ev: Dictionary) -> void:
	_cascade_combo_idx += 1
	var is_dbl: bool = bool(ev.get("is_double", false))
	# Keep the newest results between the two corner stickers.
	while _cascade_box.get_child_count() >= 2:
		var oldest := _cascade_box.get_child(0)
		_cascade_box.remove_child(oldest)
		oldest.queue_free()
	var pill := ArrivalPill.build(ev)
	_cascade_box.add_child(pill)
	pill.pivot_offset = pill.get_combined_minimum_size() * 0.5
	pill.scale = Vector2.ONE * 0.65
	pill.create_tween().tween_property(pill, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_dbl:
		Sfx.play_jackpot()
		shake_requested.emit(0.30)
	else:
		Sfx.play_absorb(mini(8, _cascade_combo_idx))
		shake_requested.emit(0.07)

## ADR-027: crow coins pop as hand-written "+₩1,500" over the plaza (no money HUD).
func _on_money_changed(delta: int, _balance: int, reason: String) -> void:
	if not _park_hud.visible or delta == 0 or reason == "":
		return
	var tag := HandDigits.new()
	tag.glyph_h = 34
	tag.ink = Color("#1f8a4c") if delta > 0 else Color("#c92a2a")
	tag.text = ("+" if delta > 0 else "-") + IncData.fmt_won(absi(delta))
	var vp := get_viewport().get_visible_rect().size
	tag.position = Vector2(vp.x * randf_range(0.42, 0.58) - tag.custom_minimum_size.x * 0.5, vp.y * randf_range(0.30, 0.38))
	tag.reveal = 0.0
	_coin_floats.add_child(tag)
	var tw := tag.create_tween()
	tw.tween_property(tag, "reveal", 1.0, 0.22)
	tw.parallel().tween_property(tag, "position:y", tag.position.y - 70, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(tag, "modulate:a", 0.0, 0.4).set_delay(0.9)
	tw.tween_callback(tag.queue_free)
	Sfx.play_bank_ding()

func _on_morning_cat_gift(summary_lines: Array, _total_added: float) -> void:
	_show_toast(" / ".join(summary_lines), 4.0, Color("#ffbe0b"))
	shake_requested.emit(0.22)

func _on_phase_changed(_p: int) -> void:
	_cascade_queue.clear()
	_clear_children(_cascade_box)
	close_room_popups(false)
	_refresh_all()

## ============================================================================
## UI 빌더 헬퍼
## ============================================================================


func _lbl(text: String, size: int = 17, col: Color = Color.WHITE, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = UISkin.plain(text)
	l.horizontal_alignment = align
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UISkin.INK if col.get_luminance() > 0.45 else col.darkened(0.28))
	return l

func _btn(text: String, bg: Color, _text_col: Color = Color.WHITE, fsize: int = 16, min_sz: Vector2 = Vector2(0, 36), in_phone := false) -> Button:
	var b := Button.new()
	b.text = UISkin.plain(text)
	b.custom_minimum_size = min_sz
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", fsize)
	var surface := bg
	if bg==Color("#2a9d8f"):
		surface = UISkin.YELLOW
	elif bg.get_luminance()<.45:
		surface = Color("#f6d5bc") if bg.r>bg.g*1.3 else (UISkin.NOTE if bg.g>bg.b else UISkin.KRAFT)
	if not in_phone:
		UISkin.button(b, surface)
	return b

func _clear_children(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

## ============================================================================
## 1. 공원 낮 — 초슬림 미니 알약 2개 + 하단 먹이 블록 (3D 시야 85% 개방!)
## ============================================================================
func _build_park_hud() -> void:
	_park_hud = Control.new()
	_park_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_park_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_park_hud)

	_coin_floats = Control.new()
	_coin_floats.set_anchors_preset(Control.PRESET_FULL_RECT)
	_coin_floats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_park_hud.add_child(_coin_floats)
	# ADR-035: 대화창 우상단 [로그][자동][스킵]과 같은 다크 먹지 버튼 (호버 노랑 · 클릭 꾹)
	var gear := Button.new()
	gear.text = "장비"
	var menu := Button.new()
	menu.text = "메뉴"
	for item: Button in [gear,menu]:
		InkUI.dark_button(item,17,8)
		_park_hud.add_child(item)
		item.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		item.offset_right = -110 if item==gear else -24
		item.offset_left = item.offset_right-76
		item.offset_top = 22
		item.offset_bottom = 62
	_gear_btn = gear
	gear.pressed.connect(func():
		_equip_popover.visible = not _equip_popover.visible
		if _equip_popover.visible:
			_refresh_equip_popover()
	)
	menu.pressed.connect(func():
		_equip_popover.hide()
		toggle_settings()
	)

	# [] 누를 때만 우상단에 쓱 펼쳐지는 장비 팝오버!
	_equip_popover = PanelContainer.new()
	_equip_popover.anchor_left = 1.0
	_equip_popover.anchor_right = 1.0
	_equip_popover.offset_left = -310
	_equip_popover.offset_right = -18
	_equip_popover.offset_top = 145
	_equip_popover.visible = false
	_equip_popover.add_theme_stylebox_override("panel", UISkin.paper(UISkin.CREAM, 10))
	_root.add_child(_equip_popover)
	_equip_pop_box = VBoxContainer.new()
	_equip_pop_box.add_theme_constant_override("separation", 6)
	_equip_popover.add_child(_equip_pop_box)

	# 클로버핏 순차 연쇄 폭발 리본 (투척 시에만 잠깐 뜸)
	_cascade_box = VBoxContainer.new()
	_cascade_box.anchor_left = 0.5
	_cascade_box.anchor_right = 0.5
	_cascade_box.offset_left = -205
	_cascade_box.offset_right = 181
	_cascade_box.offset_top = 16
	_cascade_box.offset_bottom = 180
	_cascade_box.add_theme_constant_override("separation", 6)
	_cascade_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_park_hud.add_child(_cascade_box)

	# 공용 알림 토스트 (아침 고양이 보은 / 안내)
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -360
	_toast_panel.offset_right = 360
	_toast_panel.offset_top = 182
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", UISkin.paper(UISkin.CREAM, 10))
	_root.add_child(_toast_panel)
	_toast_lbl = _lbl("", 16, Color("#ffd166"), HORIZONTAL_ALIGNMENT_CENTER)
	_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_panel.add_child(_toast_lbl)

## ============================================================================
## 2. 복도 & 3D 자취방 미니 HUD + 4개 3D 오브젝트 단일 팝업
## ============================================================================
func _build_room_hud_and_popups() -> void:
	_room_hud = Control.new()
	_room_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_room_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room_hud.visible = false
	_root.add_child(_room_hud)

	# 우상단 초미니 조작 힌트
	var hint_pill := PanelContainer.new()
	hint_pill.anchor_left = 1.0
	hint_pill.anchor_right = 1.0
	hint_pill.offset_left = -355
	hint_pill.offset_right = -18
	hint_pill.offset_top = 16
	hint_pill.add_theme_stylebox_override("panel", UISkin.paper(UISkin.CREAM, 10))
	_room_hud.add_child(hint_pill)
	UISkin.tape(hint_pill,.54,65,4,16)
	UISkin.tilt(hint_pill,.9)
	hint_pill.add_child(_lbl("WASD 이동 · 마우스 시점 · [클릭/E] 상호작용 · [ESC] 커서", 13, Color("#cbd5e1"), HORIZONTAL_ALIGNMENT_CENTER))

	# 중앙 미니 점 크로스헤어
	_room_dot = PanelContainer.new()
	_room_dot.anchor_left = 0.5
	_room_dot.anchor_right = 0.5
	_room_dot.anchor_top = 0.5
	_room_dot.anchor_bottom = 0.5
	_room_dot.offset_left = -4
	_room_dot.offset_right = 4
	_room_dot.offset_top = -4
	_room_dot.offset_bottom = 4
	_room_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room_dot.add_theme_stylebox_override("panel", UISkin.box(Color.WHITE, 4, 0, 0, UISkin.INK, 1))
	_room_hud.add_child(_room_dot)

	# 상호작용 대상 프롬프트 (크로스헤어 바로 아래)
	_room_prompt_panel = PanelContainer.new()
	_room_prompt_panel.anchor_left = 0.5
	_room_prompt_panel.anchor_right = 0.5
	_room_prompt_panel.anchor_top = 0.5
	_room_prompt_panel.anchor_bottom = 0.5
	_room_prompt_panel.offset_left = -240
	_room_prompt_panel.offset_right = 240
	_room_prompt_panel.offset_top = 24
	_room_prompt_panel.offset_bottom = 68
	_room_prompt_panel.visible = false
	_room_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room_prompt_panel.add_theme_stylebox_override("panel", UISkin.paper(UISkin.CREAM, 10))
	_room_hud.add_child(_room_prompt_panel)
	_room_prompt_lbl = _lbl("", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_room_prompt_panel.add_child(_room_prompt_lbl)

	# --- ① 책상 택배 언박싱 단일 팝업 ---
	_room_parcel_popup = _make_room_popup_shell(560, 440, Color("#d4a373"))
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	_room_parcel_popup.add_child(pv)
	_room_parcel_popup.add_theme_stylebox_override("panel", UISkin.paper(UISkin.CARTON, 18, 5, Color("#2b2118")))
	UISkin.decoration(_room_parcel_popup, "tape")
	var ph := HBoxContainer.new()
	pv.add_child(ph)
	var pt := _lbl("문 옆 택배 언박싱", 20, Color("#ffd166"))
	pt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(pt)
	_rp_unbox_all_btn = _btn("모두 뜯기!", Color("#b07240"), Color.WHITE, 14, Vector2(112, 32))
	_rp_unbox_all_btn.pressed.connect(func(): GameState.unbox_all_parcels())
	ph.add_child(_rp_unbox_all_btn)
	var px := _btn("닫기", Color("#495057"), Color.WHITE, 14, Vector2(76, 32))
	px.pressed.connect(func(): close_room_popups())
	ph.add_child(px)
	var receiver := _lbl("받는 분   김구구                 한울시 구포구  ·  302호",16,UISkin.NAVY)
	UISkin.badge(receiver,UISkin.CREAM,UISkin.NAVY)
	pv.add_child(receiver)
	UISkin.decoration(_room_parcel_popup,"carton")
	var p_sc := ScrollContainer.new()
	p_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(p_sc)
	var p_in := VBoxContainer.new()
	p_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_in.add_theme_constant_override("separation", 8)
	p_sc.add_child(p_in)
	_rp_parcel_box = VBoxContainer.new()
	_rp_parcel_box.add_theme_constant_override("separation", 6)
	p_in.add_child(_rp_parcel_box)
	_rp_equip_box = VBoxContainer.new()
	_rp_equip_box.add_theme_constant_override("separation", 8)
	p_in.add_child(_rp_equip_box)

	# --- ③ 옷걸이 착용 장비 4부위 단일 팝업 ---
	_room_rack_popup = _make_room_popup_shell(460, 340, Color("#4cc9f0"))
	UISkin.decoration(_room_rack_popup,"pin")
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	_room_rack_popup.add_child(rv)
	var rh2 := HBoxContainer.new()
	rv.add_child(rh2)
	var rt := _lbl("옷걸이 — 현재 착용 장비 4부위", 19, Color("#90e0ef"))
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh2.add_child(rt)
	var rx := _btn("닫기", Color("#495057"), Color.WHITE, 14, Vector2(74, 32))
	rx.pressed.connect(func(): close_room_popups())
	rh2.add_child(rx)
	_rr_box = VBoxContainer.new()
	_rr_box.add_theme_constant_override("separation", 8)
	rv.add_child(_rr_box)

	# --- ④ 벽면 시위 작전판 (영구 업그레이드 / 30종 도감 2탭!) ---
	_room_board_popup = _make_room_popup_shell(860, 520, Color("#c77dff"))
	var bdv := VBoxContainer.new()
	bdv.add_theme_constant_override("separation", 10)
	_room_board_popup.add_child(bdv)
	UISkin.tape(_room_board_popup,.24,88,-5,17)
	UISkin.tape(_room_board_popup,.86,91,4,17)
	_room_board_popup.add_theme_stylebox_override("panel", UISkin.paper(UISkin.PAPER, 18, 5, UISkin.NAVY))
	var bdh := HBoxContainer.new()
	bdh.add_theme_constant_override("separation", 8)
	bdv.add_child(bdh)
	_board_tab_meta = _btn("영구 업그레이드", Color("#6a2c70"), Color("#ffd166"), 15, Vector2(170, 36))
	_board_tab_meta.pressed.connect(func(): _board_mode = "meta"; _refresh_board_popup())
	bdh.add_child(_board_tab_meta)
	_board_tab_codex = _btn("30종 생물 도감", Color("#2a3a58"), Color.WHITE, 15, Vector2(170, 36))
	_board_tab_codex.pressed.connect(func(): _board_mode = "codex"; _refresh_board_popup())
	bdh.add_child(_board_tab_codex)
	_board_stamps_lbl = _lbl("민원 도장: 0개", 18, Color("#80ed99"), HORIZONTAL_ALIGNMENT_RIGHT)
	UISkin.badge(_board_stamps_lbl, UISkin.NAVY, Color.WHITE)
	_board_stamps_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bdh.add_child(_board_stamps_lbl)
	var bdx := _btn("닫기", Color("#495057"), Color.WHITE, 14, Vector2(76, 36))
	bdx.pressed.connect(func(): close_room_popups())
	bdh.add_child(bdx)

	_board_meta_scroll = ScrollContainer.new()
	_board_meta_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bdv.add_child(_board_meta_scroll)
	_board_meta_grid = GridContainer.new()
	_board_meta_grid.columns = 2
	_board_meta_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_meta_grid.add_theme_constant_override("h_separation", 10)
	_board_meta_grid.add_theme_constant_override("v_separation", 10)
	_board_meta_scroll.add_child(_board_meta_grid)

	_board_codex_scroll = ScrollContainer.new()
	_board_codex_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_codex_scroll.visible = false
	bdv.add_child(_board_codex_scroll)
	_board_codex_grid = GridContainer.new()
	_board_codex_grid.columns = 5   # ADR-014: 1줄 = 1계열 (일반·변종·희귀·영웅·유일)
	_board_codex_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_codex_grid.add_theme_constant_override("h_separation", 8)
	_board_codex_grid.add_theme_constant_override("v_separation", 8)
	_board_codex_scroll.add_child(_board_codex_grid)

func _make_room_popup_shell(w: int, h: int, _border_col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.5
	p.anchor_bottom = 0.5
	p.offset_left = -w * 0.5
	p.offset_right = w * 0.5
	p.offset_top = -h * 0.5
	p.offset_bottom = h * 0.5
	p.visible = false
	p.add_theme_stylebox_override("panel", UISkin.paper(UISkin.CREAM, 16))
	_root.add_child(p)
	return p

## ============================================================================
## 3. 세로 스마트폰 구구마켓 (450×630) & 시위 · 이벤트 · 엔딩 모달
## ============================================================================
func _build_phone_market_and_modals() -> void:
	_phase_backdrop = ColorRect.new()
	_phase_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_phase_backdrop.color = Color(0.04, 0.05, 0.09, 0.42)
	_phase_backdrop.visible = false
	_root.add_child(_phase_backdrop)

	_phone.hide()
	_root.add_child(_phone)
	_market_app = GuguMarketApp.new()
	_market_app.status_draw = _phone.draw_status
	_market_app.hide()
	_phone.app.add_child(_market_app)
	_home_sms = HomeSms.new()
	_home_sms.status_draw = _phone.draw_status
	_home_sms.done.connect(close_home_sms)
	_phone.app.add_child(_home_sms)
	FontScope.phone(_phone.app)   # v3.8: phone screen = Pretendard
	_market_panel = _market_app
	_market_tab_buy = _market_app.nav_buttons["mart"]
	_market_tab_sell = _market_app.nav_buttons["sell"]
	_market_buy_scroll = _market_app.pages["mart"]
	_market_sell_scroll = _market_app.pages["sell"]
	_market_equip_box = _market_app.lists["home"]
	_market_bait_box = _market_app.lists["mart"]
	_market_sell_box = _market_app.lists["sell"]

	# ADR-027: the game-progress button lives OUTSIDE the phone, bottom-right post-it.
	_market_done_btn = Button.new()
	_market_done_btn.anchor_left = 1.0
	_market_done_btn.anchor_right = 1.0
	_market_done_btn.anchor_top = 1.0
	_market_done_btn.anchor_bottom = 1.0
	_market_done_btn.offset_left = -312
	_market_done_btn.offset_right = -24
	_market_done_btn.offset_top = -158
	_market_done_btn.offset_bottom = -24
	_market_done_btn.pivot_offset = Vector2(144, 67)
	_market_done_btn.rotation_degrees = -1.5
	UISkin.png_button(_market_done_btn, "ui_postit_button_yellow", 24)
	_market_done_btn.visible = false
	_market_done_btn.pressed.connect(func(): GameState.finish_phone_market())
	var dv := VBoxContainer.new()
	dv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dv.offset_top = 22
	dv.alignment = BoxContainer.ALIGNMENT_CENTER
	dv.add_theme_constant_override("separation", 0)
	dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_market_done_btn.add_child(dv)
	_market_done_title = UISkin.text("집으로 복귀 ▶", 25, Color("#2a1f14"), true)
	_market_done_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_market_done_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_child(_market_done_title)
	_market_done_sub = UISkin.text("", 14, Color("#5c4a33"))
	_market_done_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_market_done_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_child(_market_done_sub)
	_root.add_child(_market_done_btn)

	# --- 구청 시위 결과 (ADR-039 3칸 성과 카드) ---
	_protest_panel = ResultCard.new()
	_root.add_child(_protest_panel)
	_verdict = _protest_panel.seal
	_protest_panel.cta.pressed.connect(func(): GameState.continue_after_protest())

	# --- 귀갓길 이벤트: ADR-034 2인 티키타카 대화창 (구 모달 대체) ---
	_event_panel = PanelContainer.new()
	_event_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_event_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_event_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_panel.visible = false
	_root.add_child(_event_panel)
	_dialogue = DialogueBox.new()
	_event_panel.add_child(_dialogue)
	_dialogue.choice_made.connect(func(i: int):
		_event_shown = ""
		_show_toast(GameState.choose_event_option(i == 0), 3.4, Color("#80ed99") if i == 0 else Color("#ffd166"))
	)

	# --- / 엔딩 모달 ---
	_end_panel = ResultCard.new()
	_root.add_child(_end_panel)
	_end_panel.extra.visible = true
	_end_panel.extra.pressed.connect(func(): _board_mode = "meta"; open_room_popup("board"))
	_end_panel.cta.pressed.connect(func(): GameState.restart_full_run())

func _build_settings_modal() -> void:
	# ADR-035 설정 v3: 다크 먹지 프레임 · 화면 모드/해상도/군집 밀도 세그먼트 · 3단 볼륨 슬라이더
	_settings_panel = SettingsPanel.new()
	_root.add_child(_settings_panel)
	_density_segs = _settings_panel.segs["swarm_density"]
	_settings_panel.board_requested.connect(func():
		_settings_panel.visible = false
		open_room_popup("board")
	)
	_settings_panel.close_requested.connect(func(): close_room_popups())
	_settings_panel.title_requested.connect(GameState.return_to_title)
	_settings_panel.quit_requested.connect(func():
		GameState.save_before_leaving()
		get_tree().quit()
	)
	DisplaySettings.apply()

## ============================================================================
## 4. 타이틀 화면 (좌상단 로고 + 우하단 4메뉴) & 47연속 탈락 문자
## ============================================================================
func _build_title_and_intro_overlays() -> void:
	_cinematic_fade = ColorRect.new()
	_cinematic_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinematic_fade.color = Color(0, 0, 0, 0)
	_cinematic_fade.visible = false
	_cinematic_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_cinematic_fade)

	_phone_sms_panel = PanelContainer.new()
	_phone_sms_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_phone_sms_panel.hide()
	_phone_sms_panel.add_theme_stylebox_override("panel", UISkin.box(Color("#dfe9f6"), 0, 16, 0, UISkin.INK, 0))
	_phone.app.add_child(_phone_sms_panel)
	var ph_v := VBoxContainer.new()
	ph_v.add_theme_constant_override("separation", 10)
	_phone_sms_panel.add_child(ph_v)
	var status := _lbl("   14:02",14)
	status.custom_minimum_size.y = 24
	status.draw.connect(_phone.draw_status.bind(status))
	ph_v.add_child(status)
	ph_v.add_child(_lbl("‹    메시지",23,UISkin.NAVY))
	for old in ["구포물산    ·    이번 전형에서는 아쉽게도…","은빛상사    ·    서류 심사 결과 불합격…"]:
		var row := _lbl(old,14,UISkin.NAVY)
		UISkin.badge(row,Color("#f5f8fd"),Color("#53657b"),true)
		ph_v.add_child(row)
	ph_v.add_child(_lbl("오늘  오후 2:02   ·   방금",14,UISkin.NAVY,HORIZONTAL_ALIGNMENT_CENTER))
	var notification := PanelContainer.new()
	notification.add_theme_stylebox_override("panel", UISkin.box(Color.WHITE, 20, 16, 0, UISkin.INK, 0))
	ph_v.add_child(notification)
	var message := VBoxContainer.new()
	message.add_theme_constant_override("separation", 10)
	notification.add_child(message)
	message.add_child(_lbl("[한울테크 인사팀]",17,UISkin.NAVY))
	message.add_child(_lbl("서류 전형 결과 안내",22))
	var sms_txt := _lbl("귀하의 뛰어난 역량에도 불구하고\n아쉽게도 이번 채용에는\n함께하지 못하게 되었습니다.", 17)
	sms_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_child(sms_txt)
	var count := _lbl("47연속 서류 탈락", 21, UISkin.SEAL, HORIZONTAL_ALIGNMENT_CENTER)
	UISkin.badge(count, UISkin.PINK, Color("#a72134"),true)
	ph_v.add_child(count)

	_cinematic_sub_lbl = _lbl("", 20, Color("#ffd166"), HORIZONTAL_ALIGNMENT_CENTER)
	_cinematic_sub_lbl.anchor_left = 0.5
	_cinematic_sub_lbl.anchor_right = 0.5
	_cinematic_sub_lbl.anchor_top = 1.0
	_cinematic_sub_lbl.anchor_bottom = 1.0
	_cinematic_sub_lbl.offset_left = -360
	_cinematic_sub_lbl.offset_right = 360
	_cinematic_sub_lbl.offset_top = -56
	_cinematic_sub_lbl.offset_bottom = -10
	_cinematic_sub_lbl.visible = false
	UISkin.badge(_cinematic_sub_lbl, UISkin.INK, UISkin.BUTTER)
	_root.add_child(_cinematic_sub_lbl)

	_title_layer = TitleMenu.new()
	_root.add_child(_title_layer)
	_title_continue_btn = _title_layer.continue_button
	_title_layer.settings_requested.connect(toggle_settings)
	var shade := ColorRect.new()
	shade.color = Color("#281e165c")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.hide()
	_root.add_child(shade)
	for popup in [_settings_panel,_room_board_popup,_room_parcel_popup,_room_rack_popup]:
		popup.visibility_changed.connect(func():
			shade.visible = _settings_panel.visible or _room_board_popup.visible or _room_parcel_popup.visible or _room_rack_popup.visible
		)
		popup.move_to_front()
	_settings_panel.move_to_front()

func _refresh_all() -> void:
	if not GameState.title_transitioning:
		_title_layer.visible = GameState.title_active
	_title_continue_btn.disabled = GameState.title_transitioning or not GameState.has_saved_run

	var in_game: bool = not GameState.title_active and not GameState.title_transitioning
	_park_hud.visible = in_game and GameState.phase == GameState.Phase.PARK_DAY
	_room_hud.visible = in_game and GameState.phase == GameState.Phase.HOME_PREP and not _laptop.visible
	if _laptop.visible and GameState.phase != GameState.Phase.HOME_PREP:
		_laptop.visible = false
		_parcel_modal.visible = false
		_bag_modal.visible = false
	if _laptop.visible:
		_laptop.refresh()
	if _home_sms.visible and GameState.phase != GameState.Phase.HOME_PREP:
		_home_sms.hide()
	_refresh_desk_layer()

	var p: int = GameState.phase
	var was_market := _market_panel.visible
	_market_panel.visible = in_game and p == GameState.Phase.PHONE_MARKET
	_phone.visible = _market_panel.visible or _phone_sms_panel.visible or _home_sms.visible
	_phase_backdrop.material = _phone.focus if _phone.visible else null
	if was_market != _market_panel.visible:
		_market_visibility_changed()
	_protest_panel.visible = in_game and p == GameState.Phase.PROTEST and not march_playing
	_menu_btn.visible = _market_panel.visible or (in_game and p == GameState.Phase.HOME_PREP)
	_event_panel.visible = in_game and p == GameState.Phase.EVENT
	if not _event_panel.visible:
		_event_shown = ""
	_end_panel.visible = in_game and (p == GameState.Phase.GAME_OVER or p == GameState.Phase.VICTORY)
	_phase_backdrop.visible = _phone.visible or _protest_panel.visible or _end_panel.visible

	var note_on: bool = _park_hud.visible or _market_panel.visible
	if note_on and not _counter.visible:
		_counter.snap(GameState.get_park_hud_model())
	_counter.visible = note_on
	if _park_hud.visible:
		_refresh_park_hud()
	elif note_on:
		_counter.refresh(GameState.get_park_hud_model())
	if _equip_popover.visible:
		_refresh_equip_popover()
	if _room_hud.visible:
		_refresh_room_hud()
	if _room_parcel_popup.visible:
		_refresh_room_parcel_popup()
	if _room_rack_popup.visible:
		_refresh_room_rack_popup()
	if _room_board_popup.visible:
		_refresh_board_popup()
	if _market_panel.visible:
		_refresh_market()
	if _protest_panel.visible:
		_refresh_protest()
	if _event_panel.visible:
		_refresh_event()
	if _end_panel.visible:
		_refresh_end_screen()

func _refresh_park_hud() -> void:
	# 먹이 칸은 3D 벤치 바(BenchBaits)가 그린다 (ADR-026)
	_counter.refresh(GameState.get_park_hud_model())

func _refresh_equip_popover() -> void:
	_clear_children(_equip_pop_box)
	_equip_pop_box.add_child(_lbl("착용 장비 (가방 %d칸 · 도장 %d)" % [GameState.get_bag_capacity(), GameState.stamps], 14, Color("#4cc9f0")))
	for slot_key in ["hat", "top", "bag", "acc1", "acc2"]:
		var eid: String = str(GameState.equipped.get(slot_key, ""))
		var sn: String = str(IncData.SLOT_NAMES["acc" if slot_key.begins_with("acc") else slot_key])
		if eid == "":
			_equip_pop_box.add_child(_lbl("%s: (비어있음)" % sn, 13, Color("#768096")))
		else:
			var edef: Dictionary = IncData.get_equip(eid)
			var l := _lbl("%s — %s" % [str(edef["name"]), str(edef["desc"])], 12, Color("#ffd166"))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_equip_pop_box.add_child(l)
	var b_board := _btn("도감 (%d/%d) · 도장 (%d)" % [GameState.discovered.size(), IncData.CREATURES.size(), GameState.stamps], Color("#6a2c70"), Color("#ffd166"), 13, Vector2(0, 32))
	b_board.pressed.connect(func():
		_equip_popover.visible = false
		open_room_popup("board")
	)
	_equip_pop_box.add_child(b_board)

func _refresh_room_hud() -> void:
	_room_dot.visible = not is_modal_blocking()

func _refresh_room_parcel_popup() -> void:
	_rp_unbox_all_btn.visible = GameState.pending_parcels.size() > 0 and GameState.active_rat_choice.is_empty()
	_clear_children(_rp_parcel_box)
	if not GameState.active_rat_choice.is_empty():
		_rp_parcel_box.add_child(_lbl("구구 무료나눔 박스! 쥐가 물어온 먹이 2개 중 택1:", 14, Color("#ffd166")))
		var ch_h := HBoxContainer.new()
		ch_h.add_theme_constant_override("separation", 8)
		for ci in range(GameState.active_rat_choice.size()):
			var bdef: Dictionary = IncData.get_bait(GameState.active_rat_choice[ci])
			var c_cap: int = ci
			var cb := _btn("%s (%d칸)" % [str(bdef["name"]), int(bdef["size"])], Color("#2a9d8f"), Color.WHITE, 14, Vector2(0, 38))
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cb.pressed.connect(func(): GameState.pick_rat_choice(c_cap))
			ch_h.add_child(cb)
		_rp_parcel_box.add_child(ch_h)
	elif GameState.pending_parcels.is_empty():
		if GameState.unboxed_equips.is_empty():
			_rp_parcel_box.add_child(_lbl("모든 택배를 다 뜯었습니다! 이제 책상 가방을 싸고 침대에서 자세요.", 15, Color("#80ed99")))
	else:
		for i in range(GameState.pending_parcels.size()):
			var p: Dictionary = GameState.pending_parcels[i]
			var i_cap: int = i
			var pb := _btn("[%s] 뜯기! — %s" % [str(p["source"]), str(p["label"])], Color("#b07240"), Color.WHITE, 14, Vector2(0, 40))
			pb.pressed.connect(func(): GameState.unbox_parcel(i_cap))
			_rp_parcel_box.add_child(pb)

	_clear_children(_rp_equip_box)
	for i in range(GameState.unboxed_equips.size()):
		var eid: String = GameState.unboxed_equips[i]
		var edef: Dictionary = IncData.get_equip(eid)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UISkin.paper(UISkin.CREAM, 10))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		card.add_child(v)
		v.add_child(_lbl("%s [%s]" % [str(edef["name"]), str(IncData.SLOT_NAMES[str(edef["slot"])])], 16, Color("#ffd166")))
		var dl := _lbl(str(edef["desc"]), 14, Color.WHITE)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(dl)
		# 현재 같은 부위에 착용 중인 장비 바로 비교 표시!
		var slot_s: String = str(edef["slot"])
		var cur_key: String = "acc1" if slot_s == "acc" else slot_s
		var cur_eid: String = str(GameState.equipped.get(cur_key, ""))
		var cur_txt: String = "현재 착용: (비어있음)"
		if cur_eid != "":
			var cur_def: Dictionary = IncData.get_equip(cur_eid)
			cur_txt = "현재 교체 대상: %s" % [str(cur_def["name"])]
		v.add_child(_lbl(cur_txt, 12, Color("#94a3b8")))
		var bh := HBoxContainer.new()
		bh.add_theme_constant_override("separation", 8)
		v.add_child(bh)
		var i_cap: int = i
		var b_eq := _btn("장착하기", Color("#2a9d8f"), Color.WHITE, 14, Vector2(0, 38))
		b_eq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_eq.pressed.connect(func(): GameState.equip_unboxed(i_cap, 1))
		bh.add_child(b_eq)
		var b_del := _btn("버리기", Color("#9b2226"), Color.WHITE, 14, Vector2(0, 38))
		b_del.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_del.pressed.connect(func(): GameState.discard_unboxed(i_cap))
		bh.add_child(b_del)
		_rp_equip_box.add_child(card)

func _refresh_room_rack_popup() -> void:
	_clear_children(_rr_box)
	for slot_key in ["hat", "top", "bag", "acc1", "acc2"]:
		var eid: String = str(GameState.equipped.get(slot_key, ""))
		var sn: String = str(IncData.SLOT_NAMES["acc" if slot_key.begins_with("acc") else slot_key])
		if eid == "":
			_rr_box.add_child(_lbl("%s: (비어있음)" % sn, 15, Color("#768096")))
		else:
			var edef: Dictionary = IncData.get_equip(eid)
			var l := _lbl("%s  %s\n   ↳ %s" % [sn, str(edef["name"]), str(edef["desc"])], 14, Color("#ffd166"))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_rr_box.add_child(l)

func _refresh_board_popup() -> void:
	_board_stamps_lbl.text = "민원 도장: %d개" % GameState.stamps
	var is_meta: bool = (_board_mode == "meta")
	_board_meta_scroll.visible = is_meta
	_board_codex_scroll.visible = not is_meta
	UISkin.button(_board_tab_meta, UISkin.BUTTER if is_meta else UISkin.CREAM)
	UISkin.button(_board_tab_codex, UISkin.BUTTER if not is_meta else UISkin.CREAM)

	if is_meta:
		_clear_children(_board_meta_grid)
		for m in IncData.META_UPGRADES:
			var mid: String = str(m["id"])
			var lv: int = GameState.get_meta_lv(mid)
			var max_lv: int = int(m["max_lv"])
			var cost: int = GameState.get_meta_cost(mid)
			var maxed: bool = lv >= max_lv
			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.add_theme_stylebox_override("panel", UISkin.paper(Color.WHITE, 10, 2, UISkin.NAVY, 2))
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 6)
			card.add_child(v)
			v.add_child(_lbl("%s  (Lv.%d/%d)" % [str(m["name"]), lv, max_lv], 15, Color("#ffd166")))
			var dl := _lbl(str(m["desc"]), 13, Color("#e4e9f5"))
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(dl)
			var mid_cap: String = mid
			var ub := _btn("MAX" if maxed else "강화 (도장 %d개)" % cost, Color("#2a9d8f") if not maxed else Color("#2d313d"), Color.WHITE, 13, Vector2(0, 34))
			ub.disabled = maxed or GameState.stamps < cost
			ub.pressed.connect(_upgrade.bind(mid_cap))
			v.add_child(ub)
			_board_meta_grid.add_child(card)
	else:
		_clear_children(_board_codex_grid)
		for c in IncData.CREATURES:
			var cid: String = str(c["id"])
			var seen: bool = GameState.discovered.has(cid)
			var tier: int = int(c["tier"])
			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var bcol: Color = IncData.TIER_COLORS[tier] if seen else Color("#343a4d")
			card.add_theme_stylebox_override("panel", UISkin.paper(UISkin.BUTTER if tier == 4 and seen else Color.WHITE, 8, 2, bcol, 2))
			var v := VBoxContainer.new()
			card.add_child(v)
			var fi: String = str(IncData.FAMILY_META[str(c["family"])]["name"])
			if seen:
				var art := TextureRect.new()
				art.texture = preload("res://scripts/market_art.gd").texture(c)
				art.custom_minimum_size.y = 52
				art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				art.mouse_filter = Control.MOUSE_FILTER_IGNORE
				v.add_child(art)
				var name_label := _lbl("%s [%s]" % [str(c["name"]), IncData.TIER_NAMES[tier]],14,bcol,HORIZONTAL_ALIGNMENT_CENTER)
				name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				v.add_child(name_label)
				var dl := _lbl(str(c["desc"]), 13, Color("#dce3ee"))
				dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				v.add_child(dl)
				v.add_child(_lbl("%s · 보유 %s · %s" % [fi, IncData.fmt_num(float(GameState.army_counts.get(cid, 0.0))), IncData.fmt_won(int(c["sell_price"]))], 11, Color("#80ed99")))
			else:
				v.add_child(_lbl("??? [%s]" % IncData.TIER_NAMES[tier], 14, Color("#6c758d")))
				v.add_child(_lbl("%s 계열 먹이로 발견!" % fi, 12, Color("#565e73")))
			_board_codex_grid.add_child(card)

func _refresh_market() -> void:
	var cta: Dictionary = GameState.get_market_cta_model()
	_market_done_btn.disabled = not cta.enabled
	_market_done_title.text = str(cta.text)
	_market_done_title.add_theme_color_override("font_color", Color("#c92a2a") if cta.is_protest else Color("#2a1f14"))
	_market_done_sub.text = str(cta.sub_text)
	_market_done_sub.visible = str(cta.sub_text) != ""
	_market_app.refresh()

func _refresh_protest() -> void:
	var r: Dictionary = GameState.last_protest_result
	var success: bool = bool(r.get("success", false))
	var target: float = float(r.get("target", 30.0))
	var army: float = float(r.get("army", 0.0))
	var warns: int = int(r.get("warnings", 0))
	var max_w: int = int(r.get("max_warnings", GameState.get_max_police_warnings()))
	if success:
		_protest_panel.fill("%s 성공!" % UISkin.plain(str(r.get("title", "시위"))), InkUI.YELLOW, [
			["출격 군단", IncData.fmt_num(army), "마리 (목표 %s)" % IncData.fmt_num(target), InkUI.YELLOW],
			["받은 성금", IncData.fmt_won(int(r.get("reward", 0))), "통장 입금", ResultCard.BLUE],
			["획득 도장", "+%d" % int(r.get("stamp_gain", 0)), "영구 강화", InkUI.GREEN],
		], UISkin.plain(str(r.get("quote", ""))),
			"구구구청장 취임식으로!" if GameState.deadline_idx+1>=IncData.DEADLINES.size() else "의기양양하게 302호로 복귀!", "승인")
		return
	var cop_line: String = "\"청년, 비둘기 몰고 구청 앞에 서 있으면 안 돼요… 일단 돌아가세요!\"" if warns < max_w - 1 else (
		"\"또 당신이야?! 마지막 경고입니다! 다음엔 진짜 연행입니다!!\"" if warns == max_w - 1 else
		"\"경고 %d회 누적!! 구포경찰서로 동행하시죠!\"" % max_w
	)
	_protest_panel.fill("시위 실패! 경찰 아저씨가 왔다", InkUI.RED, [
		["출격 군단", IncData.fmt_num(army), "마리", InkUI.YELLOW],
		["모자란 수", IncData.fmt_num(maxf(1.0, target - army)), "마리 (목표 %s)" % IncData.fmt_num(target), ResultCard.BLUE],
		["경찰 경고", "%d / %d" % [warns, max_w], "%d번 받으면 연행" % max_w, InkUI.RED],
	], cop_line, "302호 복귀해 재도전 준비" if warns < max_w else "경찰서로 연행되기…", "경고")

func _refresh_event() -> void:
	var ev: Dictionary = GameState.current_event
	var id := str(ev.get("id", ""))
	if id == _event_shown:
		return
	_event_shown = id
	var script: Dictionary = DialogueCast.script_for(ev).duplicate(true)
	for c: Dictionary in script.get("choices", []):
		if GameState.money < int(c.get("need_money", 0)):
			c.disabled = true
	_dialogue.play(script)

func _refresh_end_screen() -> void:
	var won: bool = GameState.phase == GameState.Phase.VICTORY
	_end_panel.extra.text = "도장 쓰러 가기 (%d개)" % GameState.stamps
	_end_panel.fill("구구구청 취임! BILLIGEON 완결" if won else "구포경찰서 연행 엔딩!", InkUI.YELLOW if won else InkUI.RED, [
		["최종 군단", IncData.fmt_target(GameState.get_total_army()), "마리", InkUI.YELLOW],
		["걸린 일수" if won else "생존 일수", str(GameState.total_day), "일차", ResultCard.BLUE],
		["획득 도장", "+%d" % GameState.run_earned_stamps, "영구 강화", InkUI.GREEN],
	], "비둘기 군단과 함께 구포구청을 점령했습니다!\n오늘부터 구청장실 간식은 식빵입니다." if won else
		"\"경찰서에서 컵라면 먹고 나왔습니다.\n도장으로 강해져서 다시 구청 가자!\"",
		"도장으로 강해져서 다시 도전!", "승인" if won else "")

var _veil: ColorRect
var _motion: Tween
var market_walk := 0.0

func _upgrade(mid: String) -> void:
	if not GameState.buy_meta_upgrade(mid):
		return
	var stamp := UISkin.seal(106,"승인",-14)
	stamp.position = _root.size / 2 - stamp.pivot_offset
	_root.add_child(stamp)
	stamp.scale = Vector2.ONE * 2.4
	var slam := stamp.create_tween()
	slam.tween_property(stamp, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slam.tween_callback(Sfx.play_ui_click)
	slam.tween_property(stamp, "modulate:a", 0.0, 0.25).set_delay(0.35)
	slam.tween_callback(stamp.queue_free)

func _setup_market_motion() -> void:
	_veil = ColorRect.new()
	_veil.color = Color.TRANSPARENT
	_veil.hide()
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_veil)
	if DisplayServer.get_name() != "headless":
		GameState.market_exit_started.connect(_market_exit)

func market_input_locked() -> bool:
	return _veil != null and _veil.visible

func _new_motion() -> void:
	if _motion:
		_motion.kill()
	get_viewport().gui_release_focus()
	_veil.show()
	_motion = create_tween().set_ignore_time_scale(true)

func _pocket(t: float) -> void:
	_phone.pocket = t
	_phone._pose()

func _market_visibility_changed() -> void:
	market_walk = 0
	_market_done_btn.visible = _market_panel.visible
	if _market_panel.visible:
		_market_app.opened()
		_refresh_market()
	if DisplayServer.get_name() == "headless":
		return
	_new_motion()
	if _market_panel.visible:
		_market_done_btn.modulate.a = 0.0
		_market_done_btn.offset_top = -98
		_market_done_btn.offset_bottom = 36
		# Separate tween: the input veil must still lift with the phone (0.45s).
		var slide := create_tween().set_parallel()
		slide.tween_property(_market_done_btn, "modulate:a", 1.0, 0.25).set_delay(0.2)
		slide.tween_property(_market_done_btn, "offset_top", -158.0, 0.3).set_delay(0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		slide.tween_property(_market_done_btn, "offset_bottom", -24.0, 0.3).set_delay(0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_veil.color = Color(0, 0, 0, 0)
		_pocket(1.0)
		_motion.tween_method(_pocket, 1.0, 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_motion.parallel().tween_callback(Sfx.play_ui_click).set_delay(0.16)
	else:
		_motion.tween_property(_veil, "color:a", 0.0, 0.30)
	_motion.tween_callback(_veil.hide)

func _market_exit(_next_phase: int) -> void:
	_new_motion()
	_market_done_btn.disabled = true
	_market_app.close_detail(false)
	var slide := create_tween()
	slide.tween_property(_market_done_btn, "modulate:a", 0.0, 0.25)
	Sfx.play_pocket()
	_motion.tween_method(_pocket, 0.0, 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_motion.tween_property(self, "market_walk", 1.0, 0.65)
	_motion.parallel().tween_callback(Sfx.play_step).set_delay(0.24)
	_motion.parallel().tween_callback(Sfx.play_step.bind(0.89)).set_delay(0.48)
	_motion.parallel().tween_property(_veil, "color:a", 1.0, 0.38).set_delay(0.27)
	_motion.tween_callback(GameState.notify_market_exit_finished)
