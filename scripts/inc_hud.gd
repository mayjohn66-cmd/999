extends CanvasLayer
class_name IncHUD

## ============================================================================
## 구구단 v4.2 초슬림 UI 컨트롤러
## - 공원 낮: 미니 알약 2개 + 연쇄 리본 + 하단 먹이 블록만 (3D 시야 85% 개방!)
## - 저녁 마켓: 진짜 세로 스마트폰 1대 (택배 주문 / 동물 팔기 2탭)
## - 복도 & 3D 자취방: UI 밀도 0% (1줄 할 일 + 중앙 점 + 오브젝트별 초미니 팝업!)
## ============================================================================

signal throw_requested
signal shake_requested(amount: float)
signal room_popup_closed
const UISkin = preload("res://scripts/ui_skin.gd")
var _font: Font
var _root: Control

# === 타이틀 & 시네마틱 오버레이 ===
var _title_layer: Control
var _title_continue_btn: Button
var _cinematic_fade: ColorRect
var _cinematic_sub_lbl: Label
var _phone_sms_panel: PanelContainer
var _intro_prompt_panel: PanelContainer

# === 공원 낮 (초슬림 미니 알약 + 하단 먹이 블록) ===
var _park_hud: Control
var _army_lbl: Label
var _army_bar: ProgressBar
var _day_warn_lbl: Label
var _money_lbl: Label
var _bag_hbox: HBoxContainer
var _kraft_note: KraftNote
var _gear_btn: Button
var _coin_floats: Control
var _equip_popover: PanelContainer
var _equip_pop_box: VBoxContainer
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0

# 클로버핏식 순차 연쇄 폭발 리본 & 숫자 롤링
var _cascade_box: HBoxContainer
var _cascade_queue: Array[Dictionary] = []
var _cascade_step_timer: float = 0.0
var _cascade_clear_timer: float = 0.0
var _cascade_combo_idx: int = 0
var _displayed_army: float = 0.0
var _army_flash_timer: float = 0.0

# === 복도 & 3D 자취방 미니 HUD ===
var _room_hud: Control
var _room_task_lbl: Label
var _room_dot: PanelContainer
var _room_prompt_panel: PanelContainer
var _room_prompt_lbl: Label
var _room_entered: bool = false
var _room_parcels_in: bool = false

# 3D 자취방 오브젝트별 초미니 단일 팝업
var _room_parcel_popup: PanelContainer
var _rp_unbox_all_btn: Button
var _rp_parcel_box: VBoxContainer
var _rp_equip_box: VBoxContainer

var _room_bag_popup: PanelContainer
var _rb_cap_lbl: Label
var _rb_slots_box: VBoxContainer
var _rb_pantry_box: HBoxContainer
var _rb_basic_box: HBoxContainer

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
var _market_panel: PanelContainer
var _market_money_lbl: Label
var _market_parcel_lbl: Label
var _market_reroll_btn: Button
var _market_tab_buy: Button
var _market_tab_sell: Button
var _market_buy_scroll: ScrollContainer
var _market_sell_scroll: ScrollContainer
var _market_equip_box: VBoxContainer
var _market_bait_box: VBoxContainer
var _market_sell_box: VBoxContainer
var _market_done_btn: Button
var _market_tab: String = "buy"

# === 시위 / 이벤트 / 엔딩 / 설정 ===
var _protest_panel: PanelContainer
var _protest_title_lbl: Label
var _protest_body_lbl: Label
var _protest_btn: Button

var _event_panel: PanelContainer
var _event_title_lbl: Label
var _event_desc_lbl: Label
var _event_btn_a: Button
var _event_btn_b: Button

var _end_panel: PanelContainer
var _end_title_lbl: Label
var _end_body_lbl: Label

var _settings_panel: PanelContainer
var _mute_btn: Button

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
	_kraft_note = KraftNote.new()
	_kraft_note.position = Vector2(8, 4)
	_kraft_note.visible = false
	_kraft_note.stamped.connect(func(): shake_requested.emit(0.18))
	_root.add_child(_kraft_note)
	_build_title_and_intro_overlays()
	_setup_market_motion()

	GameState.state_changed.connect(_refresh_all)
	GameState.phase_changed.connect(_on_phase_changed)
	GameState.title_pickup_started.connect(_refresh_all)
	GameState.title_dismissed.connect(_refresh_all)
	GameState.intro_throw_completed.connect(_on_intro_throw_completed)
	GameState.bait_throw_resolved.connect(_on_bait_throw_resolved)
	GameState.morning_cat_gift.connect(_on_morning_cat_gift)
	GameState.money_changed.connect(_on_money_changed)

	_refresh_all()

func is_modal_blocking() -> bool:
	if market_input_locked() or _settings_panel.visible or _equip_popover.visible:
		return true
	if _room_parcel_popup.visible or _room_bag_popup.visible or _room_rack_popup.visible or _room_board_popup.visible:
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
		_show_toast("문 옆에 택배를 내려놓고 문을 닫았다! 택배 뜯고 가방 싸서 침대에서 자자.", 3.2, Color("#ffd166"))
	_refresh_room_hud()

func show_room_flavor_line(text: String) -> void:
	_show_toast(text, 3.0, Color("#e2e8f0"))

func set_room_interact_prompt(text: String) -> void:
	if _room_prompt_panel == null:
		return
	var show_it: bool = (text != "") and GameState.phase == GameState.Phase.HOME_PREP and not is_modal_blocking()
	_room_prompt_panel.visible = show_it
	if show_it:
		_room_prompt_lbl.text = text

func open_room_popup(kind: String) -> void:
	close_room_popups(false)
	match kind:
		"parcel":
			_room_parcel_popup.visible = true
			_refresh_room_parcel_popup()
		"bag":
			_room_bag_popup.visible = true
			_refresh_room_bag_popup()
		"rack":
			_room_rack_popup.visible = true
			_refresh_room_rack_popup()
		"board":
			_room_board_popup.visible = true
			_refresh_board_popup()
	_refresh_room_hud()

func close_room_popups(emit_sig: bool = true) -> void:
	_room_parcel_popup.visible = false
	_room_bag_popup.visible = false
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

func _input(_event: InputEvent) -> void:
	if market_input_locked():
		get_viewport().set_input_as_handled()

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

	# 누적 군단 카운터 롤링 상승
	var real_army: float = GameState.get_total_army()
	if absf(real_army - _displayed_army) > 0.05:
		if real_army < _displayed_army:
			_displayed_army = real_army
		else:
			_displayed_army = lerpf(_displayed_army, real_army, clampf(delta * 9.0, 0.0, 1.0))
			if absf(real_army - _displayed_army) < 0.8:
				_displayed_army = real_army
			_army_flash_timer = 0.25
		if _park_hud.visible:
			var target: float = float(GameState.get_deadline_def()["target"])
			_army_lbl.text = "군단   %s / %s" % [IncData.fmt_num(_displayed_army), IncData.fmt_target(target)]
			_army_bar.value = clampf((_displayed_army / maxf(1.0, target)) * 100.0, 0.0, 100.0)
	if _army_flash_timer > 0.0:
		_army_flash_timer = maxf(0.0, _army_flash_timer - delta)
		_army_lbl.add_theme_color_override("font_color", Color("#087c60") if _army_flash_timer > 0.05 else UISkin.INK)

## ============================================================================
## 타이틀 / 시네마틱 API
## ============================================================================
func set_cinematic_fade(alpha: float) -> void:
	if _cinematic_fade != null:
		_cinematic_fade.color = Color(0.04, 0.04, 0.06, clampf(alpha, 0.0, 1.0))
		_cinematic_fade.visible = alpha > 0.005

func set_cinematic_subtitle(text: String) -> void:
	if _cinematic_sub_lbl != null:
		_cinematic_sub_lbl.text = text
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
	_phone.visible = _market_panel.visible or _phone_sms_panel.visible
	_phase_backdrop.visible = _phone.visible
	_phase_backdrop.material = _phone.focus if _phone.visible else null
	if _phone_sms_panel.visible:
		_pocket(1.0-p)

func _show_toast(msg: String, duration: float = 2.6, col: Color = Color("#ffd166")) -> void:
	_toast_lbl.text = msg
	_toast_lbl.add_theme_color_override("font_color", col.darkened(0.55))
	_toast_panel.visible = true
	_toast_timer = duration

func _on_intro_throw_completed() -> void:
	_show_toast("첫 비둘기 합류! 아래 먹이 블록을 클릭해 바로 뿌려보세요!", 3.2, Color("#80ed99"))
	_refresh_all()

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
	var pill := PanelContainer.new()
	# Keep the newest results between the two corner stickers.
	while _cascade_box.get_child_count() >= 2:
		var oldest := _cascade_box.get_child(0)
		_cascade_box.remove_child(oldest)
		oldest.queue_free()
	var tier := int(IncData.get_creature(str(ev.get("creature_id", ""))).get("tier", 0))
	var bg := Color("#ffb719") if tier == 4 else (UISkin.BUTTER if tier == 3 else (UISkin.PINK if is_dbl else UISkin.CREAM))
	pill.add_theme_stylebox_override("panel", UISkin.box(bg, 14, 8, 4, Color("#995300") if tier == 4 else UISkin.INK))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var headline := _lbl(str(ev.get("headline", "")), 16 if is_dbl else 14, UISkin.INK, HORIZONTAL_ALIGNMENT_CENTER)
	headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	headline.custom_minimum_size.x = 278
	pill.add_child(headline)
	_cascade_box.add_child(pill)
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

func _on_morning_cat_gift(summary_lines: Array, total_added: float) -> void:
	_show_toast("아침 고양이의 보은! (+%s마리) — %s" % [IncData.fmt_num(total_added), " / ".join(summary_lines)], 4.0, Color("#ffbe0b"))
	shake_requested.emit(0.22)

func _on_phase_changed(_p: int) -> void:
	_cascade_queue.clear()
	_clear_children(_cascade_box)
	close_room_popups(false)
	_refresh_all()

## ============================================================================
## UI 빌더 헬퍼
## ============================================================================


## 가방 칸(1~3칸)을 먹이 이미지 그대로 차지하는 시각 타일 버튼 빌더!
func _make_food_grid_tile(bait_id: String, show_remove_x: bool, is_used: bool, is_selected: bool, min_h: int = 78) -> Button:
	var bdef: Dictionary = IncData.get_bait(bait_id)
	var sz: int = int(bdef["size"])
	var bg_col: Color = Color(0.12, 0.14, 0.20, 0.50) if is_used else FoodArt.get_bg_color(bait_id)
	bg_col = bg_col.lerp(UISkin.CREAM, 0.80)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, min_h)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_stretch_ratio = float(sz)
	btn.disabled = is_used
	UISkin.button(btn, UISkin.BUTTER if is_selected else bg_col, 4)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)

	var tr := TextureRect.new()
	tr.texture = FoodArt.get_texture(bait_id)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(44 * sz, min_h - 30)
	tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.modulate = Color(0.55, 0.58, 0.65, 0.45) if is_used else Color.WHITE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(tr)

	var tag: String = " ✓" if is_used else (" ✕" if show_remove_x else "")
	var nl := _lbl("%s (%d칸)%s" % [str(bdef["name"]), sz, tag], 12, Color("#8b95a8") if is_used else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(nl)
	return btn

## 남은 빈 가방 칸(1칸 점선 감성 프레임) 빌더
func _make_empty_slot_box(min_h: int = 78) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(0, min_h)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = 1.0
	p.add_theme_stylebox_override("panel", UISkin.box(UISkin.KRAFT, 9, 4, 0, Color("#a6815b"), 0))
	UISkin.decoration(p, "slot")
	p.add_child(_lbl("빈 칸", 12, Color("#64748b"), HORIZONTAL_ALIGNMENT_CENTER))
	return p

## 팔레트/마켓용 썸네일 포함 먹이 선택 버튼 빌더
func _make_food_pick_btn(bait_id: String, disabled_flag: bool) -> Button:
	var bdef: Dictionary = IncData.get_bait(bait_id)
	var sz: int = int(bdef["size"])
	var bg_col: Color = FoodArt.get_bg_color(bait_id)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(142, 46)
	btn.disabled = disabled_flag
	UISkin.button(btn, UISkin.CREAM, 6)

	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hb)

	var icon_box := PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(46, 32)
	icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_box.add_theme_stylebox_override("panel", UISkin.box(bg_col, 6, 2, 0, UISkin.INK, 1))
	var tr := TextureRect.new()
	tr.texture = FoodArt.get_texture(bait_id)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_box.add_child(tr)
	hb.add_child(icon_box)

	var nl := _lbl("%s\n[%d칸]" % [str(bdef["name"]), sz], 12, Color("#6b7488") if disabled_flag else Color.WHITE)
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(nl)
	return btn

func _lbl(text: String, size: int = 17, col: Color = Color.WHITE, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UISkin.INK if col.get_luminance() > 0.45 else col.darkened(0.28))
	return l

func _btn(text: String, bg: Color, _text_col: Color = Color.WHITE, fsize: int = 16, min_sz: Vector2 = Vector2(0, 36), in_phone := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_sz
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", fsize)
	var surface := bg
	if bg.get_luminance() < 0.45:
		surface = UISkin.PINK if bg.r > bg.g * 1.3 else (UISkin.MINT if bg.g > bg.b else UISkin.CREAM)
	if not in_phone:
		UISkin.button(b, surface)
	return b

func _clear_children(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()

## ============================================================================
## 1. 공원 낮 — 초슬림 미니 알약 2개 + 하단 먹이 블록 (3D 시야 85% 개방!)
## ============================================================================
func _build_park_hud() -> void:
	_park_hud = Control.new()
	_park_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_park_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_park_hud)

	# 좌상단 미니 알약 1개 (군단/목표 + 슬림 게이지 + Day·경찰 점)
	var left_pill := PanelContainer.new()
	left_pill.offset_left = 18
	left_pill.offset_top = 16
	left_pill.custom_minimum_size = Vector2(265, 0)
	left_pill.add_theme_stylebox_override("panel", UISkin.box(UISkin.CREAM, 14, 10))
	left_pill.visible = false  # ADR-026: replaced by the kraft note (kept for old bindings)
	_park_hud.add_child(left_pill)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	left_pill.add_child(lv)
	_army_lbl = _lbl("0 / 30", 20, Color("#ffd166"))
	lv.add_child(_army_lbl)
	_army_bar = ProgressBar.new()
	_army_bar.custom_minimum_size = Vector2(235, 9)
	_army_bar.show_percentage = false
	_army_bar.add_theme_stylebox_override("background", UISkin.box(UISkin.INK, 5, 0, 0, UISkin.INK, 1))
	_army_bar.add_theme_stylebox_override("fill", UISkin.box(UISkin.MINT, 5, 0, 0, UISkin.INK, 1))
	lv.add_child(_army_bar)
	_day_warn_lbl = _lbl("1차 Day 1/3  ·  ○○○", 13, Color("#dce5f2"))
	lv.add_child(_day_warn_lbl)

	# 우상단 미니 알약 1개 (보유금 + 장비 팝오버 버튼 + 설정 버튼)
	var right_pill := PanelContainer.new()
	right_pill.anchor_left = 1.0
	right_pill.anchor_right = 1.0
	right_pill.offset_left = -258
	right_pill.offset_right = -18
	right_pill.offset_top = 16
	right_pill.add_theme_stylebox_override("panel", UISkin.box(UISkin.BUTTER, 16, 8))
	right_pill.visible = false  # ADR-027: no money HUD in the park
	_park_hud.add_child(right_pill)

	# The only top-right element: a tiny hand-drawn settings sticker (ESC does the same).
	_gear_btn = Button.new()
	_gear_btn.text = "설정"
	_gear_btn.anchor_left = 1.0
	_gear_btn.anchor_right = 1.0
	_gear_btn.offset_left = -70
	_gear_btn.offset_right = -18
	_gear_btn.offset_top = 16
	_gear_btn.offset_bottom = 48
	_gear_btn.add_theme_font_override("font", _font)
	_gear_btn.add_theme_font_size_override("font_size", 13)
	UISkin.button(_gear_btn, UISkin.CREAM, 3)
	_gear_btn.modulate.a = 0.82
	_gear_btn.pressed.connect(func(): _settings_panel.visible = not _settings_panel.visible)
	_park_hud.add_child(_gear_btn)

	# Crow coins: floating "+₩1,500" in hand-written digits instead of a money HUD.
	_coin_floats = Control.new()
	_coin_floats.set_anchors_preset(Control.PRESET_FULL_RECT)
	_coin_floats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_park_hud.add_child(_coin_floats)
	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", 8)
	right_pill.add_child(rh)
	_money_lbl = _lbl("₩1,500", 19, Color("#80ed99"))
	_money_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh.add_child(_money_lbl)
	var eq_btn := _btn("장비", Color("#2a3a58"), Color.WHITE, 16, Vector2(40, 34))
	eq_btn.pressed.connect(func():
		_equip_popover.visible = not _equip_popover.visible
		if _equip_popover.visible:
			_refresh_equip_popover()
	)
	rh.add_child(eq_btn)
	var set_btn := _btn("설정", Color("#343a4f"), Color.WHITE, 16, Vector2(40, 34))
	set_btn.pressed.connect(func(): _settings_panel.visible = not _settings_panel.visible)
	rh.add_child(set_btn)

	# [] 누를 때만 우상단에 쓱 펼쳐지는 장비 팝오버!
	_equip_popover = PanelContainer.new()
	_equip_popover.anchor_left = 1.0
	_equip_popover.anchor_right = 1.0
	_equip_popover.offset_left = -310
	_equip_popover.offset_right = -18
	_equip_popover.offset_top = 74
	_equip_popover.visible = false
	_equip_popover.add_theme_stylebox_override("panel", UISkin.box(UISkin.CREAM, 14, 10))
	_root.add_child(_equip_popover)
	_equip_pop_box = VBoxContainer.new()
	_equip_pop_box.add_theme_constant_override("separation", 6)
	_equip_popover.add_child(_equip_pop_box)

	# 클로버핏 순차 연쇄 폭발 리본 (투척 시에만 잠깐 뜸)
	_cascade_box = HBoxContainer.new()
	_cascade_box.anchor_left = 0.5
	_cascade_box.anchor_right = 0.5
	_cascade_box.offset_left = -318
	_cascade_box.offset_right = 318
	_cascade_box.offset_top = 20
	_cascade_box.offset_bottom = 66
	_cascade_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_cascade_box.add_theme_constant_override("separation", 8)
	_cascade_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_park_hud.add_child(_cascade_box)

	# 하단 초슬림 먹이 이미지 가방 트레이 (1~3칸 이미지 그대로 점유 · 클릭 = 즉시 투척!)
	var bag_tray := PanelContainer.new()
	bag_tray.anchor_left = 0.5
	bag_tray.anchor_right = 0.5
	bag_tray.anchor_top = 1.0
	bag_tray.anchor_bottom = 1.0
	bag_tray.offset_left = -350
	bag_tray.offset_right = 350
	bag_tray.offset_top = -102
	bag_tray.offset_bottom = -14
	bag_tray.add_theme_stylebox_override("panel", UISkin.box(UISkin.CREAM, 14, 10))
	bag_tray.visible = false  # ADR-026: baits live on the 3D bench now
	_park_hud.add_child(bag_tray)
	_bag_hbox = HBoxContainer.new()
	_bag_hbox.add_theme_constant_override("separation", 6)
	bag_tray.add_child(_bag_hbox)

	# 공용 알림 토스트 (아침 고양이 보은 / 안내)
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -360
	_toast_panel.offset_right = 360
	_toast_panel.offset_top = 74
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", UISkin.box(UISkin.CREAM, 14, 10))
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

	# 좌상단 1줄 할 일 체크 알약
	var task_pill := PanelContainer.new()
	task_pill.offset_left = 18
	task_pill.offset_top = 16
	task_pill.add_theme_stylebox_override("panel", UISkin.box(UISkin.NOTE, 3, 13, 4, Color("#2b2118")))
	_room_hud.add_child(task_pill)
	_room_task_lbl = _lbl("302호 문 앞 택배를 확인하고 들고 들어가자!", 15, Color("#ffd166"))
	task_pill.add_child(_room_task_lbl)
	task_pill.rotation_degrees = -2
	UISkin.decoration(task_pill, "pin")

	# 우상단 초미니 조작 힌트
	var hint_pill := PanelContainer.new()
	hint_pill.anchor_left = 1.0
	hint_pill.anchor_right = 1.0
	hint_pill.offset_left = -355
	hint_pill.offset_right = -18
	hint_pill.offset_top = 16
	hint_pill.add_theme_stylebox_override("panel", UISkin.box(UISkin.CREAM, 14, 10))
	_room_hud.add_child(hint_pill)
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
	_room_prompt_panel.add_theme_stylebox_override("panel", UISkin.box(UISkin.CREAM, 14, 10))
	_room_hud.add_child(_room_prompt_panel)
	_room_prompt_lbl = _lbl("", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_room_prompt_panel.add_child(_room_prompt_lbl)

	# --- ① 책상 택배 언박싱 단일 팝업 ---
	_room_parcel_popup = _make_room_popup_shell(560, 440, Color("#d4a373"))
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	_room_parcel_popup.add_child(pv)
	_room_parcel_popup.add_theme_stylebox_override("panel", UISkin.box(UISkin.CARTON, 8, 18, 5, Color("#2b2118")))
	UISkin.decoration(_room_parcel_popup, "tape")
	var ph := HBoxContainer.new()
	pv.add_child(ph)
	var pt := _lbl("문 옆 택배 언박싱", 20, Color("#ffd166"))
	pt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(pt)
	_rp_unbox_all_btn = _btn("모두 뜯기!", Color("#b07240"), Color.WHITE, 14, Vector2(112, 32))
	_rp_unbox_all_btn.pressed.connect(func(): GameState.unbox_all_parcels())
	ph.add_child(_rp_unbox_all_btn)
	var px := _btn("✕ 닫기", Color("#495057"), Color.WHITE, 14, Vector2(76, 32))
	px.pressed.connect(func(): close_room_popups())
	ph.add_child(px)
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

	# --- ② 책상 내일 먹이 가방 싸기 단일 팝업 (이미지 칸 점유 그리드!) ---
	_room_bag_popup = _make_room_popup_shell(740, 466, Color("#f4b942"))
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 10)
	_room_bag_popup.add_child(bv)
	_room_bag_popup.add_theme_stylebox_override("panel", UISkin.box(UISkin.KRAFT, 8, 18, 5, Color("#2b2118")))
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 8)
	bv.add_child(bh)
	_rb_cap_lbl = _lbl("내일 먹이 가방 (0 / 5칸)", 19, Color("#ffd166"))
	_rb_cap_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(_rb_cap_lbl)
	var b_y := _btn("어제 그대로", Color("#3a5a8c"), Color.WHITE, 13, Vector2(126, 32))
	b_y.pressed.connect(func(): GameState.refill_yesterday_bag())
	bh.add_child(b_y)
	var b_a := _btn("자동 채우기", Color("#2a9d8f"), Color.WHITE, 13, Vector2(116, 32))
	b_a.pressed.connect(func(): GameState.auto_fill_empty_bag_slots())
	bh.add_child(b_a)
	var bx := _btn("✕ 닫기", Color("#495057"), Color.WHITE, 14, Vector2(74, 32))
	bx.pressed.connect(func(): close_room_popups())
	bh.add_child(bx)

	# 물리적 가방 칸 프레임 (클릭한 먹이 이미지가 1~3칸을 그대로 점유!)
	var grid_frame := PanelContainer.new()
	grid_frame.add_theme_stylebox_override("panel", UISkin.box(UISkin.KRAFT, 8, 8, 0, Color("#2b2118")))
	bv.add_child(grid_frame)
	_rb_slots_box = VBoxContainer.new()
	_rb_slots_box.add_theme_constant_override("separation", 6)
	grid_frame.add_child(_rb_slots_box)

	bv.add_child(_lbl("창고 먹이 (클릭하면 위 가방 칸에 이미지가 쏙 들어갑니다!)", 13, Color("#a8dadc")))
	var pan_sc := ScrollContainer.new()
	pan_sc.custom_minimum_size = Vector2(0, 56)
	pan_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bv.add_child(pan_sc)
	_rb_pantry_box = HBoxContainer.new()
	_rb_pantry_box.add_theme_constant_override("separation", 8)
	pan_sc.add_child(_rb_pantry_box)

	bv.add_child(_lbl("비상 보급:", 13, Color("#ced4da")))
	_rb_basic_box = HBoxContainer.new()
	_rb_basic_box.add_theme_constant_override("separation", 8)
	bv.add_child(_rb_basic_box)

	# --- ③ 옷걸이 착용 장비 4부위 단일 팝업 ---
	_room_rack_popup = _make_room_popup_shell(460, 340, Color("#4cc9f0"))
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	_room_rack_popup.add_child(rv)
	var rh2 := HBoxContainer.new()
	rv.add_child(rh2)
	var rt := _lbl("옷걸이 — 현재 착용 장비 4부위", 19, Color("#90e0ef"))
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh2.add_child(rt)
	var rx := _btn("✕ 닫기", Color("#495057"), Color.WHITE, 14, Vector2(74, 32))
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
	_room_board_popup.add_theme_stylebox_override("panel", UISkin.box(UISkin.PAPER, 8, 18, 5, UISkin.NAVY))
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
	var bdx := _btn("✕ 닫기", Color("#495057"), Color.WHITE, 14, Vector2(76, 36))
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

func _make_room_popup_shell(w: int, h: int, border_col: Color) -> PanelContainer:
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
	p.add_theme_stylebox_override("panel", UISkin.box(UISkin.CREAM, 14, 16))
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
	_market_panel = PanelContainer.new()
	_market_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_market_panel.hide()
	var display := UISkin.box(Color.WHITE, 0, 14, 0, UISkin.INK, 0)
	display.content_margin_top = 13
	display.content_margin_bottom = 29
	_market_panel.add_theme_stylebox_override("panel", display)
	_phone.app.add_child(_market_panel)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 8)
	_market_panel.add_child(mv)

	# 스마트폰 상단 상태바 (실제 폰 감성!)
	var st_h := HBoxContainer.new()
	mv.add_child(st_h)
	var st_l := _lbl("     19:42", 15, Color("#94a3b8"))
	st_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_h.add_child(st_l)
	st_h.custom_minimum_size.y = 20
	st_h.draw.connect(_phone.draw_status.bind(st_h))

	var m_top := HBoxContainer.new()
	m_top.add_theme_constant_override("separation", 6)
	mv.add_child(m_top)
	var m_t := _lbl("구구마켓", 22, UISkin.INK)
	m_t.custom_minimum_size.x = 96
	m_top.add_child(m_t)
	_market_money_lbl = _lbl("₩0", 14, Color("#80ed99"))
	UISkin.badge(_market_money_lbl, Color("#fff4e6"))
	_market_money_lbl.clip_text = true
	_market_money_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_market_money_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m_top.add_child(_market_money_lbl)
	_market_parcel_lbl = _lbl("0", 15, Color("#ffd166"))
	m_top.add_child(_market_parcel_lbl)

	# 2탭 전환 바 ([택배 주문] / [동물 팔기] + 새로고침)
	var tab_h := HBoxContainer.new()
	tab_h.add_theme_constant_override("separation", 6)
	mv.add_child(tab_h)
	_market_tab_buy = _btn("택배 주문", Color("#ff8811"), Color.WHITE, 14, Vector2(0, 36), true)
	_market_tab_buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_market_tab_buy.pressed.connect(func(): _market_tab = "buy"; _refresh_market())
	tab_h.add_child(_market_tab_buy)
	_market_tab_sell = _btn("동물 팔기", Color("#263047"), Color.WHITE, 14, Vector2(0, 36), true)
	_market_tab_sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_market_tab_sell.pressed.connect(func(): _market_tab = "sell"; _refresh_market())
	tab_h.add_child(_market_tab_sell)
	_market_reroll_btn = _btn("갱신", Color("#2b3a55"), Color.WHITE, 14, Vector2(72, 36), true)
	_market_reroll_btn.pressed.connect(func(): GameState.reroll_market())
	tab_h.add_child(_market_reroll_btn)

	# 탭 1: 택배 주문 스크롤
	_market_buy_scroll = ScrollContainer.new()
	_market_buy_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mv.add_child(_market_buy_scroll)
	var buy_v := VBoxContainer.new()
	buy_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_v.add_theme_constant_override("separation", 12)
	_market_buy_scroll.add_child(buy_v)
	var equipment := _lbl("중고 장비    ·    문 앞 택배 배송", 15)
	UISkin.badge(equipment, Color("#fff4e6"))
	buy_v.add_child(equipment)
	_market_equip_box = VBoxContainer.new()
	_market_equip_box.add_theme_constant_override("separation", 6)
	buy_v.add_child(_market_equip_box)
	var food := _lbl("먹이    ·    크기 1~3칸", 15)
	UISkin.badge(food, Color("#fff4e6"))
	buy_v.add_child(food)
	_market_bait_box = VBoxContainer.new()
	_market_bait_box.add_theme_constant_override("separation", 6)
	buy_v.add_child(_market_bait_box)

	# 탭 2: 보유 동물 판매 스크롤
	_market_sell_scroll = ScrollContainer.new()
	_market_sell_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_market_sell_scroll.visible = false
	mv.add_child(_market_sell_scroll)
	_market_sell_box = VBoxContainer.new()
	_market_sell_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_market_sell_box.add_theme_constant_override("separation", 8)
	_market_sell_scroll.add_child(_market_sell_box)

	_market_done_btn = _btn("302호 복도로 복귀하기", Color("#2a9d8f"), Color.WHITE, 17, Vector2(0, 44), true)
	_market_done_btn.pressed.connect(func(): GameState.finish_phone_market())
	_market_done_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mv.add_child(_market_done_btn)

	# --- 구청 시위 결과 모달 ---
	_protest_panel = _make_room_popup_shell(640, 380, Color("#ffd166"))
	var prv := VBoxContainer.new()
	prv.add_theme_constant_override("separation", 14)
	_protest_panel.add_child(prv)
	_protest_panel.add_theme_stylebox_override("panel", UISkin.box(UISkin.PAPER, 8, 18, 5, UISkin.NAVY))
	_warning = Control.new()
	_root.add_child(_warning)
	UISkin.decoration(_warning, "warning")
	_protest_title_lbl = _lbl("구포구청 시위 결과", 26, Color("#ffd166"), HORIZONTAL_ALIGNMENT_CENTER)
	prv.add_child(_protest_title_lbl)
	_protest_body_lbl = _lbl("", 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_protest_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_protest_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prv.add_child(_protest_body_lbl)
	_protest_btn = _btn("자취방 복도로 복귀", Color("#2a9d8f"), Color.WHITE, 18, Vector2(0, 48))
	_protest_btn.pressed.connect(func(): GameState.continue_after_protest())
	prv.add_child(_protest_btn)

	# --- 귀갓길 이벤트 모달 ---
	_event_panel = _make_room_popup_shell(600, 330, Color("#80ed99"))
	var evv := VBoxContainer.new()
	evv.add_theme_constant_override("separation", 12)
	_event_panel.add_child(evv)
	_event_title_lbl = _lbl("귀갓길 이벤트", 23, Color("#80ed99"), HORIZONTAL_ALIGNMENT_CENTER)
	evv.add_child(_event_title_lbl)
	_event_desc_lbl = _lbl("", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_event_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	evv.add_child(_event_desc_lbl)
	_event_btn_a = _btn("선택 A", Color("#2a9d8f"), Color.WHITE, 16, Vector2(0, 44))
	_event_btn_a.pressed.connect(func(): _show_toast(GameState.choose_event_option(true), 3.4, Color("#80ed99")))
	evv.add_child(_event_btn_a)
	_event_btn_b = _btn("선택 B", Color("#457b9d"), Color.WHITE, 16, Vector2(0, 44))
	_event_btn_b.pressed.connect(func(): _show_toast(GameState.choose_event_option(false), 3.4, Color("#ffd166")))
	evv.add_child(_event_btn_b)

	# --- / 엔딩 모달 ---
	_end_panel = _make_room_popup_shell(660, 360, Color("#ff595e"))
	var endv := VBoxContainer.new()
	endv.add_theme_constant_override("separation", 14)
	_end_panel.add_child(endv)
	_end_title_lbl = _lbl("", 26, Color("#ff595e"), HORIZONTAL_ALIGNMENT_CENTER)
	endv.add_child(_end_title_lbl)
	_end_body_lbl = _lbl("", 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_end_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	endv.add_child(_end_body_lbl)
	var end_h := HBoxContainer.new()
	end_h.add_theme_constant_override("separation", 10)
	endv.add_child(end_h)
	var end_meta := _btn("민원 도장 영구 업그레이드", Color("#6a2c70"), Color("#ffd166"), 17, Vector2(0, 48))
	end_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end_meta.pressed.connect(func(): _board_mode = "meta"; open_room_popup("board"))
	end_h.add_child(end_meta)
	var end_retry := _btn("더 강해져서 다시 도전!", Color("#e76f51"), Color.WHITE, 17, Vector2(0, 48))
	end_retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end_retry.pressed.connect(func(): GameState.restart_full_run())
	end_h.add_child(end_retry)

func _build_settings_modal() -> void:
	_settings_panel = _make_room_popup_shell(360, 275, Color("#90e0ef"))
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(sv)
	sv.add_child(_lbl("게임 메뉴", 21, Color("#ffd166"), HORIZONTAL_ALIGNMENT_CENTER))
	_mute_btn = _btn("효과음 & BGM: 켜짐", Color("#2a9d8f"), Color.WHITE, 16, Vector2(0, 40))
	_mute_btn.pressed.connect(func():
		var m: bool = Sfx.toggle_mute()
		_mute_btn.text = "효과음 & BGM: 꺼짐" if m else "효과음 & BGM: 켜짐"
	)
	sv.add_child(_mute_btn)
	var b_meta := _btn("영구 업그레이드 · 30종 도감", Color("#6a2c70"), Color("#ffd166"), 15, Vector2(0, 40))
	b_meta.pressed.connect(func():
		_settings_panel.visible = false
		open_room_popup("board")
	)
	sv.add_child(b_meta)
	var sc := _btn("닫기", Color("#495057"), Color.WHITE, 15, Vector2(0, 38))
	sc.pressed.connect(func(): close_room_popups())
	sv.add_child(sc)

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
	ph_v.add_theme_constant_override("separation", 14)
	_phone_sms_panel.add_child(ph_v)
	var status := Control.new()
	status.custom_minimum_size.y = 46
	status.draw.connect(_phone.draw_status.bind(status))
	ph_v.add_child(status)
	ph_v.add_child(_lbl("14:02", 68, UISkin.INK, HORIZONTAL_ALIGNMENT_CENTER))
	ph_v.add_child(_lbl("새 메시지  1건", 16, UISkin.NAVY, HORIZONTAL_ALIGNMENT_CENTER))
	var notification := PanelContainer.new()
	notification.add_theme_stylebox_override("panel", UISkin.box(Color.WHITE, 20, 18, 0, UISkin.INK, 0))
	ph_v.add_child(notification)
	var message := VBoxContainer.new()
	message.add_theme_constant_override("separation", 12)
	notification.add_child(message)
	message.add_child(_lbl("채용팀     ·     방금 전", 16, UISkin.NAVY))
	message.add_child(_lbl("서류 전형 결과 안내", 24))
	var sms_txt := _lbl("귀하의 역량은 우수하나 아쉽게도 이번 채용에 모시지 못하게 되었습니다.", 18)
	sms_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_child(sms_txt)
	var count := _lbl("47연속 서류 탈락", 22, UISkin.SEAL, HORIZONTAL_ALIGNMENT_CENTER)
	UISkin.badge(count, UISkin.PINK, Color("#a72134"))
	ph_v.add_child(count)

	_cinematic_sub_lbl = _lbl("", 24, Color("#ffd166"), HORIZONTAL_ALIGNMENT_CENTER)
	_cinematic_sub_lbl.anchor_left = 0.5
	_cinematic_sub_lbl.anchor_right = 0.5
	_cinematic_sub_lbl.anchor_top = 1.0
	_cinematic_sub_lbl.anchor_bottom = 1.0
	_cinematic_sub_lbl.offset_left = -360
	_cinematic_sub_lbl.offset_right = 360
	_cinematic_sub_lbl.offset_top = -95
	_cinematic_sub_lbl.offset_bottom = -40
	_cinematic_sub_lbl.visible = false
	UISkin.badge(_cinematic_sub_lbl, UISkin.INK, UISkin.BUTTER)
	_root.add_child(_cinematic_sub_lbl)

	_intro_prompt_panel = PanelContainer.new()
	_intro_prompt_panel.anchor_left = 0.5
	_intro_prompt_panel.anchor_right = 0.5
	_intro_prompt_panel.anchor_top = 1.0
	_intro_prompt_panel.anchor_bottom = 1.0
	_intro_prompt_panel.offset_left = -310
	_intro_prompt_panel.offset_right = 310
	_intro_prompt_panel.offset_top = -100
	_intro_prompt_panel.offset_bottom = -32
	_intro_prompt_panel.visible = false
	_intro_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_prompt_panel.add_theme_stylebox_override("panel", UISkin.box(UISkin.CREAM, 14, 10))
	_root.add_child(_intro_prompt_panel)
	_intro_prompt_panel.add_child(_lbl("외로운 비둘기가 쳐다보고 있다… 클릭해서 빵을 던져주자!", 18, Color("#ffd166"), HORIZONTAL_ALIGNMENT_CENTER))

	_title_layer = Control.new()
	_title_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title_layer)

	var logo_box := PanelContainer.new()
	logo_box.offset_left = 36
	logo_box.offset_top = 60
	logo_box.rotation_degrees = -6
	logo_box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_title_layer.add_child(logo_box)
	var lv := VBoxContainer.new()
	logo_box.add_child(lv)
	var logo := _lbl("구구단", 108)
	logo.add_theme_font_override("font", UISkin.TITLE)
	logo.add_theme_color_override("font_color", UISkin.BUTTER)
	logo.add_theme_color_override("font_outline_color", UISkin.INK)
	logo.add_theme_constant_override("outline_size", 16)
	logo.add_theme_color_override("font_shadow_color", UISkin.INK)
	logo.add_theme_constant_override("shadow_offset_y", 9)
	lv.add_child(logo)
	var stamp := _lbl(" 1억 마리! ", 32, Color.WHITE)
	UISkin.badge(stamp, UISkin.SEAL, Color.WHITE)
	stamp.position = Vector2(209, 91)
	stamp.rotation_degrees = 10
	logo.add_child(stamp)

	var menu_box := PanelContainer.new()
	menu_box.anchor_left = 1.0
	menu_box.anchor_right = 1.0
	menu_box.anchor_top = 1.0
	menu_box.anchor_bottom = 1.0
	menu_box.offset_left = -280
	menu_box.offset_right = -36
	menu_box.offset_top = -256
	menu_box.offset_bottom = -34
	menu_box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_title_layer.add_child(menu_box)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	menu_box.add_child(mv)

	var b_start := _btn("시작하기", Color("#2a9d8f"), Color.WHITE, 19, Vector2(0, 44))
	b_start.pressed.connect(func(): GameState.start_new_game_from_title())
	mv.add_child(b_start)

	_title_continue_btn = _btn("이어하기", Color("#457b9d"), Color.WHITE, 18, Vector2(0, 42))
	_title_continue_btn.pressed.connect(func(): GameState.continue_game_from_title())
	mv.add_child(_title_continue_btn)

	var b_set := _btn("설정", Color("#3a4258"), Color.WHITE, 17, Vector2(0, 40))
	b_set.pressed.connect(func(): _settings_panel.visible = true)
	mv.add_child(b_set)

	var b_quit := _btn("종료", Color("#7f3943"), Color.WHITE, 17, Vector2(0, 40))
	b_quit.pressed.connect(func(): get_tree().quit())
	mv.add_child(b_quit)
	UISkin.button(b_start, UISkin.BUTTER)
	UISkin.button(_title_continue_btn, UISkin.MINT)
	UISkin.button(b_quit, UISkin.PINK)

## ============================================================================
## 전체 UI 동기화
## ============================================================================
func _refresh_all() -> void:
	_title_layer.visible = GameState.title_active and not GameState.title_transitioning
	_title_continue_btn.disabled = not GameState.has_saved_run

	var in_game: bool = not GameState.title_active and not GameState.title_transitioning
	_intro_prompt_panel.visible = in_game and GameState.intro_throw_pending
	_park_hud.visible = in_game and not GameState.intro_throw_pending and GameState.phase == GameState.Phase.PARK_DAY
	_room_hud.visible = in_game and GameState.phase == GameState.Phase.HOME_PREP

	var p: int = GameState.phase
	var was_market := _market_panel.visible
	_market_panel.visible = in_game and p == GameState.Phase.PHONE_MARKET
	_phone.visible = _market_panel.visible or _phone_sms_panel.visible
	_phase_backdrop.material = _phone.focus if _phone.visible else null
	if was_market != _market_panel.visible:
		_market_visibility_changed()
	_protest_panel.visible = in_game and p == GameState.Phase.PROTEST
	_warning.visible = _protest_panel.visible and not GameState.last_protest_result.get("success", false)
	if _warning.visible:
		_align_warning.call_deferred()
	_event_panel.visible = in_game and p == GameState.Phase.EVENT
	_end_panel.visible = in_game and (p == GameState.Phase.GAME_OVER or p == GameState.Phase.VICTORY)
	_phase_backdrop.visible = _phone.visible or _protest_panel.visible or _event_panel.visible or _end_panel.visible

	var note_on: bool = _park_hud.visible or _market_panel.visible
	if note_on and not _kraft_note.visible:
		_kraft_note.snap(GameState.get_park_hud_model())
	_kraft_note.visible = note_on
	if _park_hud.visible:
		_refresh_park_hud()
	elif note_on:
		_kraft_note.refresh(GameState.get_park_hud_model())
	if _equip_popover.visible:
		_refresh_equip_popover()
	if _room_hud.visible:
		_refresh_room_hud()
	if _room_parcel_popup.visible:
		_refresh_room_parcel_popup()
	if _room_bag_popup.visible:
		_refresh_room_bag_popup()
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
	var dd: Dictionary = GameState.get_deadline_def()
	var target: float = float(dd["target"])
	var army: float = GameState.get_total_army()
	if absf(army - _displayed_army) < 1.0 or _displayed_army <= 0.0:
		_displayed_army = army
	_army_lbl.text = "군단   %s / %s" % [IncData.fmt_num(_displayed_army), IncData.fmt_target(target)]
	_army_bar.max_value = 100.0
	_army_bar.value = clampf((_displayed_army / maxf(1.0, target)) * 100.0, 0.0, 100.0)

	var max_w: int = GameState.get_max_police_warnings()
	var dots: String = ""
	for i in range(max_w):
		dots += "●" if i < GameState.police_warnings else "○"
	var d_tag: String = " D-Day!" if GameState.day_in_cycle >= 3 else ""
	_day_warn_lbl.text = "%d차 Day %d/3%s  ·  %s" % [int(dd["num"]), GameState.day_in_cycle, d_tag, dots]
	_day_warn_lbl.add_theme_color_override("font_color", Color("#c32727") if GameState.day_in_cycle >= 3 else UISkin.INK)
	_money_lbl.text = "%s" % IncData.fmt_won(GameState.money)

	_kraft_note.refresh(GameState.get_park_hud_model())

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
	var p_cnt: int = GameState.get_home_parcel_count()
	if not _room_entered:
		if p_cnt > 0:
			_room_task_lbl.text = "302호 복도 — 문 앞 택배 %d개를 확인하고 들고 들어가자!" % p_cnt
		else:
			_room_task_lbl.text = "302호 복도 — 현관문을 열고 자취방으로 들어가자!"
	else:
		var t_p: String = "택배✓" if p_cnt == 0 else "택배(%d)" % p_cnt
		var t_b: String = "가방✓(%d/%d)" % [GameState.get_bag_used_slots(), GameState.get_bag_capacity()] if not GameState.bag_baits.is_empty() else "가방(비어있음)"
		_room_task_lbl.text = "자취방 할 일:  %s  →  %s  →  침대 잠들기" % [t_p, t_b]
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
		card.add_theme_stylebox_override("panel", UISkin.box(UISkin.CREAM, 14, 10))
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

func _refresh_room_bag_popup() -> void:
	var used_s: int = GameState.get_bag_used_slots()
	var cap_s: int = GameState.get_bag_capacity()
	_rb_cap_lbl.text = "내일 먹이 가방 (%d / %d칸)%s" % [used_s, cap_s, "  1칸 먹이 불가!" if GameState.is_size1_banned() else ""]

	# 물리적 가방 칸 그리드 (ADR-011): 1줄 5칸 × 최대 2줄. 로직은 1차원 합계라
	# 줄 끝에 걸친 먹이는 두 조각으로 나눠 이어 그린다 (어느 조각을 눌러도 같은 먹이가 빠짐).
	_clear_children(_rb_slots_box)
	const ROW_W: int = 5
	var row_h: int = 84 if cap_s <= ROW_W else 62
	var rows: Array[HBoxContainer] = []
	for _ri in range(int(ceil(float(cap_s) / float(ROW_W)))):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_rb_slots_box.add_child(row)
		rows.append(row)
	var cursor: int = 0
	for i in range(GameState.bag_baits.size()):
		var bid: String = GameState.bag_baits[i]
		var i_cap: int = i
		var left: int = int(IncData.get_bait(bid)["size"])
		while left > 0:
			var r_idx: int = mini(cursor / ROW_W, rows.size() - 1)
			var seg: int = mini(left, ROW_W - (cursor % ROW_W))
			var tile: Button = _make_food_grid_tile(bid, true, false, false, row_h)
			tile.size_flags_stretch_ratio = float(seg)
			tile.pressed.connect(func(): GameState.unpack_bag_bait(i_cap))
			rows[r_idx].add_child(tile)
			cursor += seg
			left -= seg
	var remain_s: int = maxi(0, cap_s - used_s)
	for _r in range(remain_s):
		rows[mini(cursor / ROW_W, rows.size() - 1)].add_child(_make_empty_slot_box(row_h))
		cursor += 1
	# 마지막 줄이 5칸보다 짧으면 투명 스페이서로 칸 폭을 맞춤
	var tail: int = cursor % ROW_W
	if tail != 0 and rows.size() > 1:
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.size_flags_stretch_ratio = float(ROW_W - tail)
		rows[rows.size() - 1].add_child(sp)

	_clear_children(_rb_pantry_box)
	if GameState.pantry_baits.is_empty():
		_rb_pantry_box.add_child(_lbl("(보유 중인 특화 먹이 없음 — 구구마켓 택배나 쥐가 물어온 먹이가 여기 모입니다)", 13, Color("#768096")))
	else:
		for i in range(mini(10, GameState.pantry_baits.size())):
			var bid: String = GameState.pantry_baits[i]
			var sz: int = int(IncData.get_bait(bid)["size"])
			var i_cap: int = i
			var dis: bool = (used_s + sz > cap_s) or (sz == 1 and GameState.is_size1_banned())
			var pb: Button = _make_food_pick_btn(bid, dis)
			pb.pressed.connect(func(): GameState.pack_pantry_bait(i_cap))
			_rb_pantry_box.add_child(pb)

	# ADR-011: 공짜 먹이 무한 보급 삭제 → 가방·창고가 완전히 비었을 때만 비상 식빵 3개
	_clear_children(_rb_basic_box)
	if GameState.can_claim_emergency_rations():
		var em := _btn("비상 식빵 %d개 받기 (가방·창고가 텅 비었을 때만!)" % GameState.EMERGENCY_RATION_COUNT, Color("#9c6644"), Color.WHITE, 14, Vector2(0, 40))
		em.pressed.connect(func(): GameState.claim_emergency_rations())
		_rb_basic_box.add_child(em)
	else:
		_rb_basic_box.add_child(_lbl("먹이는 구구마켓 택배 · 쥐 보따리로만 들어옵니다 (가방·창고가 완전히 비면 비상 식빵 지급)", 12, Color("#768096")))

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
			card.add_theme_stylebox_override("panel", UISkin.box(Color.WHITE, 6, 10, 2, UISkin.NAVY, 2))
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
			card.add_theme_stylebox_override("panel", UISkin.box(UISkin.BUTTER if tier == 4 and seen else Color.WHITE, 6, 8, 2, bcol, 2))
			var v := VBoxContainer.new()
			card.add_child(v)
			var fi: String = str(IncData.FAMILY_META[str(c["family"])]["name"])
			if seen:
				v.add_child(_lbl("%s [%s]" % [str(c["name"]), IncData.TIER_NAMES[tier]], 14, bcol))
				var dl := _lbl(str(c["desc"]), 12, Color("#dce3ee"))
				dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				v.add_child(dl)
				v.add_child(_lbl("%s · 보유 %s · %s" % [fi, IncData.fmt_num(float(GameState.army_counts.get(cid, 0.0))), IncData.fmt_won(int(c["sell_price"]))], 11, Color("#80ed99")))
			else:
				v.add_child(_lbl("??? [%s]" % IncData.TIER_NAMES[tier], 14, Color("#6c758d")))
				v.add_child(_lbl("%s 계열 먹이로 발견!" % fi, 12, Color("#565e73")))
			_board_codex_grid.add_child(card)

func _app_button(b: Button, kind: String) -> void:
	var tab := kind in ["active", "tab"]
	var primary := kind in ["deadline", "done"]
	var orange := Color("#ff6f0f")
	var bg := Color.WHITE if tab else Color("#f4f5f7")
	if primary:
		bg = orange if kind == "done" else Color("#cc3933")
	elif kind == "price":
		bg = Color("#fff1e5")
	var ink := Color("#b34800") if kind in ["active","price"] else UISkin.INK
	if primary:
		ink = Color.WHITE
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var fill := bg
		if state == "disabled":
			fill = Color("#f1f2f4")
		elif state != "normal":
			fill = bg.darkened(0.05 if state == "hover" else 0.12)
		var style := UISkin.box(fill, 0 if tab else 11, 4, 0, orange if kind == "active" else Color("#eceef1"), 0)
		if tab:
			style.border_width_bottom = 3
		b.add_theme_stylebox_override(state, style)
		var key := "font_color" if state == "normal" else "font_" + state + "_color"
		b.add_theme_color_override(key, Color("#777d85") if state == "disabled" else ink)

func _refresh_market() -> void:
	_market_done_btn.disabled = GameState.market_exit_pending
	_market_money_lbl.text = "%s" % IncData.fmt_won(GameState.money)
	if GameState.last_dividend > 0:
		_market_money_lbl.text += "\n배당 +%s" % IncData.fmt_won(GameState.last_dividend)
	_market_parcel_lbl.text = "%d" % GameState.get_home_parcel_count()
	var rc: int = GameState.get_market_reroll_cost()
	_market_reroll_btn.text = "새로고침" if rc == 0 else "갱신 ₩1k"
	_market_reroll_btn.disabled = GameState.money < rc

	var on_buy: bool = (_market_tab == "buy")
	_market_buy_scroll.visible = on_buy
	_market_sell_scroll.visible = not on_buy
	_app_button(_market_tab_buy, "active" if on_buy else "tab")
	_app_button(_market_tab_sell, "tab" if on_buy else "active")
	_app_button(_market_reroll_btn, "quiet")

	if GameState.day_in_cycle >= 3:
		_market_done_btn.text = "바로 %s 출격!! (%s/%s)" % [
			str(GameState.get_deadline_def()["title"]),
			IncData.fmt_num(GameState.get_total_army()),
			IncData.fmt_target(float(GameState.get_deadline_def()["target"])),
		]
		_app_button(_market_done_btn, "deadline")
	else:
		_market_done_btn.text = "302호 복도로 복귀 (문 앞 택배 %d개)" % GameState.get_home_parcel_count()
		_app_button(_market_done_btn, "done")

	if on_buy:
		_clear_children(_market_equip_box)
		for i in range(GameState.market_equips.size()):
			var eid: String = GameState.market_equips[i]
			if eid == "":
				_market_equip_box.add_child(_lbl("주문 완료! (302호 문 앞 배송 중)", 13, Color("#80ed99")))
				continue
			var edef: Dictionary = IncData.get_equip(eid)
			var price: int = int(edef["price"])
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			var info := _lbl("%s\n%s" % [str(edef["name"]), str(edef["desc"])], 12, Color.WHITE)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(info)
			var i_cap: int = i
			var ob := _btn("주문 %s" % IncData.fmt_won(price), UISkin.ORANGE, Color.WHITE, 12, Vector2(86, 42), true)
			ob.disabled = GameState.money < price
			ob.pressed.connect(func(): GameState.order_market_equip(i_cap))
			_app_button(ob, "price")
			row.add_child(ob)
			_market_equip_box.add_child(row)

		_clear_children(_market_bait_box)
		for i in range(GameState.market_baits.size()):
			var bid: String = GameState.market_baits[i]
			if bid == "":
				_market_bait_box.add_child(_lbl("주문 완료! (302호 문 앞 배송 중)", 13, Color("#80ed99")))
				continue
			var bdef: Dictionary = IncData.get_bait(bid)
			var price: int = int(bdef["price"])
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var thumb := PanelContainer.new()
			thumb.custom_minimum_size = Vector2(54, 34)
			thumb.add_theme_stylebox_override("panel", UISkin.box(FoodArt.get_bg_color(bid).lerp(UISkin.CREAM, 0.78), 6, 2, 0, UISkin.INK, 1))
			var tr := TextureRect.new()
			tr.texture = FoodArt.get_texture(bid)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			thumb.add_child(tr)
			row.add_child(thumb)
			var info := _lbl("%s [%d칸]" % [str(bdef["name"]), int(bdef["size"])], 13, Color("#fff3d6"))
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(info)
			var i_cap: int = i
			var ob := _btn("주문 %s" % IncData.fmt_won(price), UISkin.ORANGE, Color.WHITE, 12, Vector2(86, 34), true)
			ob.disabled = GameState.money < price
			ob.pressed.connect(func(): GameState.order_market_bait(i_cap))
			_app_button(ob, "price")
			row.add_child(ob)
			_market_bait_box.add_child(row)
	else:
		_clear_children(_market_sell_box)
		var any_a: bool = false
		# ADR-016: 구구마켓 1일 판매글 3건 제한 (1팔기·절반 모두 거래 1건)
		var sales_left: int = GameState.get_market_sales_left()
		var quota := _lbl("구구마켓 1일 판매글 제한 (남은 횟수: %d/%d)" % [sales_left, GameState.MARKET_SALES_PER_DAY], 14,
			UISkin.ORANGE if sales_left > 0 else Color("#a12020"))
		_market_sell_box.add_child(quota)
		for c in IncData.CREATURES:
			var cid: String = str(c["id"])
			var cnt: float = float(GameState.army_counts.get(cid, 0.0))
			if cnt < 1.0:
				continue
			any_a = true
			var up: int = GameState.get_creature_sell_unit_price(cid)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 5)
			# ADR-014: 변종·희귀·영웅·유일은 1마리 팔 때마다 같은 계열 기본 군단이 5/10/15/20% 함께 떠난다
			var tier_c: int = clampi(int(c["tier"]), 0, IncData.TIER_COLORS.size() - 1)
			var dep_txt: String = ""
			if tier_c >= 1:
				dep_txt = "  1마리당 같은 계열 기본 군단 -%d%% (지금 1마리 팔면 -%s)" % [int(GameState.SELL_DEPART_RATE[tier_c] * 100.0), IncData.fmt_num(GameState.preview_sell_departure(cid, 1.0))]
			if tier_c == GameState.UNIQUE_TIER:
				dep_txt += "\n  팔면 이번 런 영구 상실 & 상시 오라 즉시 소멸!"
			var nl := _lbl("%s ×%s\n%s/마리%s" % [str(c["name"]), IncData.fmt_num(cnt), IncData.fmt_won(up), dep_txt], 13, IncData.TIER_COLORS[tier_c])
			nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if tier_c == 4:
				UISkin.badge(nl, UISkin.NOTE, Color("#a12020"))
			row.add_child(nl)
			var cid_cap: String = cid
			var b1 := _btn("1팔기", UISkin.ORANGE, Color.WHITE, 12, Vector2(60, 34), true)
			b1.pressed.connect(func(): GameState.sell_creature_on_market(cid_cap, 1.0))
			b1.disabled = sales_left <= 0
			_app_button(b1, "price")
			row.add_child(b1)
			if cnt >= 4.0:
				var half_n: float = floor(cnt * 0.5)
				var bh := _btn("절반", Color("#b45309"), Color.WHITE, 12, Vector2(56, 34), true)
				bh.pressed.connect(func(): GameState.sell_creature_on_market(cid_cap, half_n))
				bh.disabled = sales_left <= 0
				_app_button(bh, "quiet")
				row.add_child(bh)
			_market_sell_box.add_child(row)
		if not any_a:
			_market_sell_box.add_child(_lbl("보유 중인 동물이 없습니다.", 14, Color("#8b95a8")))


func _refresh_protest() -> void:
	var r: Dictionary = GameState.last_protest_result
	var success: bool = bool(r.get("success", false))
	var target: float = float(r.get("target", 30.0))
	var army: float = float(r.get("army", 0.0))
	var warns: int = int(r.get("warnings", 0))
	var max_w: int = int(r.get("max_warnings", GameState.get_max_police_warnings()))
	if success:
		_protest_title_lbl.text = "%s 돌파 성공!!" % str(r.get("title", "시위"))
		_protest_title_lbl.add_theme_color_override("font_color", Color("#087c60"))
		_protest_body_lbl.text = "%s\n\n출격 군단: %s 마리 (목표 %s 돌파!)\n성금 +%s  |  민원 도장 +%d개!" % [
			str(r.get("quote", "")), IncData.fmt_num(army), IncData.fmt_target(target), IncData.fmt_won(int(r.get("reward", 0))), int(r.get("stamp_gain", 0))
		]
		_protest_btn.text = "의기양양하게 302호로 복귀!"
	else:
		_protest_title_lbl.text = "시위 실패 — 경찰 신고 경고 (%d / %d)!" % [warns, max_w]
		_protest_title_lbl.add_theme_color_override("font_color", Color("#ff595e"))
		var cop_line: String = "\"청년, 비둘기 몰고 구청 앞에 서 있으면 안 돼요… 일단 돌아가세요!\"" if warns < max_w - 1 else (
			"\"또 당신이야?! 마지막 경고입니다! 다음엔 진짜 연행입니다!!\"" if warns == max_w - 1 else
			"\"경고 %d회 누적!! 구포경찰서로 동행하시죠!\"" % max_w
		)
		_protest_body_lbl.text = "%s\n\n출격 군단: %s / 목표 %s (부족!)" % [cop_line, IncData.fmt_num(army), IncData.fmt_num(target)]
		_protest_btn.text = "302호 복귀해 재도전 준비" if warns < max_w else "경찰서로 연행되기…"

func _refresh_event() -> void:
	var ev: Dictionary = GameState.current_event
	_event_title_lbl.text = "%s" % [str(ev.get("title", "돌발 이벤트"))]
	_event_desc_lbl.text = str(ev.get("desc", ""))
	_event_btn_a.text = str(ev.get("opt_a_label", "선택 A"))
	_event_btn_b.text = str(ev.get("opt_b_label", "선택 B"))
	_event_btn_a.disabled = (str(ev.get("id", "")) == "rider_bag" and GameState.money < 2500)

func _refresh_end_screen() -> void:
	if GameState.phase == GameState.Phase.VICTORY:
		_end_title_lbl.text = "999,999,999마리 달성!! 《구구구청(區)》 취임!!"
		_end_title_lbl.add_theme_color_override("font_color", UISkin.NAVY)
		_end_body_lbl.text = "구포구 하늘을 뒤덮은 %s 마리 군단과 함께 구포구청을 점령했습니다!!\n— 쉬었음 청년의 비둘기 999,999,999마리 한 달 구청 정복기, 완결 —\n\n소요일: %d일  |  도감: %d/30  |  도장: %d개 (+%d)" % [
			IncData.fmt_num(GameState.get_total_army()), GameState.total_day, GameState.discovered.size(), GameState.stamps, GameState.run_earned_stamps
		]
	else:
		_end_title_lbl.text = "경찰 신고 누적 — 구구단 해산!"
		_end_title_lbl.add_theme_color_override("font_color", Color("#ff595e"))
		_end_body_lbl.text = "%s에서 경찰 경고가 누적되어 연행되었습니다…\n\n최종 군단: %s 마리  |  생존: %d일  |  도감: %d/30\n보유 도장: %d개 (+%d · 영구 강화 후 더 강하게 재도전!)" % [
			str(GameState.get_deadline_def()["title"]), IncData.fmt_num(GameState.get_total_army()), GameState.total_day, GameState.discovered.size(), GameState.stamps, GameState.run_earned_stamps
		]

var _warning: Control
var _veil: ColorRect
var _motion: Tween
var market_walk := 0.0

func _align_warning() -> void:
	_warning.position = _protest_panel.position
	_warning.size = _protest_panel.size

func _upgrade(mid: String) -> void:
	if not GameState.buy_meta_upgrade(mid):
		return
	var stamp := _lbl("승인", 32, UISkin.SEAL, HORIZONTAL_ALIGNMENT_CENTER)
	stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stamp.size = Vector2(106, 106)
	stamp.pivot_offset = stamp.size / 2
	stamp.position = _root.size / 2 - stamp.pivot_offset
	stamp.rotation_degrees = -14
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.add_theme_color_override("font_color", UISkin.SEAL)
	stamp.add_theme_stylebox_override("normal", UISkin.box(UISkin.PAPER, 53, 0, 0, UISkin.SEAL, 6))
	_root.add_child(stamp)
	stamp.scale = Vector2.ONE * 2.4
	var slam := stamp.create_tween()
	slam.tween_property(stamp, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slam.tween_callback(Sfx.play_ui_click)
	slam.tween_property(stamp, "modulate:a", 0.0, 0.25).set_delay(0.35)
	slam.tween_callback(stamp.queue_free)

func _setup_market_motion() -> void:
	_warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_protest_panel.resized.connect(_align_warning)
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
	if DisplayServer.get_name() == "headless":
		return
	_new_motion()
	if _market_panel.visible:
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
	Sfx.play_pocket()
	_motion.tween_method(_pocket, 0.0, 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_motion.tween_property(self, "market_walk", 1.0, 0.65)
	_motion.parallel().tween_callback(Sfx.play_step).set_delay(0.24)
	_motion.parallel().tween_callback(Sfx.play_step.bind(0.89)).set_delay(0.48)
	_motion.parallel().tween_property(_veil, "color:a", 1.0, 0.38).set_delay(0.27)
	_motion.tween_callback(GameState.notify_market_exit_finished)
