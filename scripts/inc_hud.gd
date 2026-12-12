extends CanvasLayer
class_name IncHUD

## ============================================================================
## 📱 구구단 v4.0 UI 컨트롤러
## - 투명 타이틀 (좌상단 로고 + 우하단 4메뉴) & 47연속 서류 탈락 폰 연출
## - ☀️ 공원 낮 (노-조준 1~3칸 가방 바) → 📱 폰 중고마켓 (동물 판매·택배 주문)
## - 🏠 자취방 밤 (📦 택배 언박싱 · 🎒 장착 or 버리기 · 🍽️ 내일 가방 싸기)
## - 🏛️ 마감날 구청 시위 · 🚨 경찰 3경고 · 🎲 귀갓길 이벤트 · 📖 18종 생물 도감
## ============================================================================

signal throw_requested
signal shake_requested(amount: float)

var _font: Font
var _root: Control

# === 타이틀 & 시네마틱 오버레이 ===
var _title_layer: Control
var _title_continue_btn: Button
var _cinematic_fade: ColorRect
var _cinematic_sub_lbl: Label
var _phone_sms_panel: PanelContainer
var _intro_prompt_panel: PanelContainer

# === 공원 낮 HUD ===
var _park_hud: Control
var _army_lbl: Label
var _army_bar: ProgressBar
var _day_lbl: Label
var _warn_lbl: Label
var _money_lbl: Label
var _codex_btn: Button
var _meta_top_btn: Button
var _equip_strip: VBoxContainer
var _bag_hbox: HBoxContainer
var _bag_info_lbl: Label
var _throw_cta_btn: Button
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0

# === 🔥 클로버핏식 좌→우 연쇄 폭발 리본 & 숫자 롤링 카운터 ===
var _cascade_box: HBoxContainer
var _cascade_queue: Array[Dictionary] = []
var _cascade_step_timer: float = 0.0
var _cascade_clear_timer: float = 0.0
var _cascade_combo_idx: int = 0
var _displayed_army: float = 0.0
var _army_flash_timer: float = 0.0

# === 페이즈 모달 컨테이너 ===
var _phase_backdrop: ColorRect
var _market_panel: PanelContainer
var _market_money_lbl: Label
var _market_parcel_lbl: Label
var _market_reroll_btn: Button
var _market_sell_box: VBoxContainer
var _market_equip_box: VBoxContainer
var _market_bait_box: VBoxContainer
var _market_done_btn: Button

var _home_panel: PanelContainer
var _home_unbox_all_btn: Button
var _home_parcel_box: VBoxContainer
var _home_unbox_eq_box: VBoxContainer
var _home_equipped_box: VBoxContainer
var _home_bag_cap_lbl: Label
var _home_bag_slots_box: HBoxContainer
var _home_pantry_box: HBoxContainer
var _home_basic_box: HBoxContainer
var _home_sleep_btn: Button
var _home_hint_lbl: Label
var _home_meta_btn: Button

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

var _codex_panel: PanelContainer
var _codex_grid: GridContainer
var _meta_panel: PanelContainer
var _meta_stamps_lbl: Label
var _meta_grid: GridContainer
var _settings_panel: PanelContainer
var _mute_btn: Button

func _ready() -> void:
	layer = 10
	_font = ToonFactory.get_kr_font()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_park_hud()
	_build_phase_modals()
	_build_codex_and_settings()
	_build_title_and_intro_overlays()

	GameState.state_changed.connect(_refresh_all)
	GameState.phase_changed.connect(_on_phase_changed)
	GameState.title_pickup_started.connect(_refresh_all)
	GameState.title_dismissed.connect(_refresh_all)
	GameState.intro_throw_completed.connect(_on_intro_throw_completed)
	GameState.bait_throw_resolved.connect(_on_bait_throw_resolved)
	GameState.morning_cat_gift.connect(_on_morning_cat_gift)

	_refresh_all()

func is_modal_blocking() -> bool:
	if _codex_panel.visible or _meta_panel.visible or _settings_panel.visible:
		return true
	return GameState.phase != GameState.Phase.PARK_DAY

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false

	# 🔥 클로버핏식 순차 연쇄 폭발 리본 (0.20초 간격 띠링! 띠링! 띠리리링!!)
	if not _cascade_queue.is_empty():
		_cascade_step_timer -= delta
		if _cascade_step_timer <= 0.0:
			var ev: Dictionary = _cascade_queue.pop_front()
			_spawn_cascade_pill(ev)
			_cascade_step_timer = 0.20
			_cascade_clear_timer = 2.6
	elif _cascade_clear_timer > 0.0:
		_cascade_clear_timer -= delta
		if _cascade_clear_timer <= 0.0:
			_clear_children(_cascade_box)

	# 📈 누적 군단 카운터 부드럽게 롤링 상승!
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
			_army_lbl.text = "🕊️ 누적 군단: %s / %s 마리" % [IncData.fmt_num(_displayed_army), IncData.fmt_num(target)]
			_army_bar.value = clampf((_displayed_army / maxf(1.0, target)) * 100.0, 0.0, 100.0)
	if _army_flash_timer > 0.0:
		_army_flash_timer = maxf(0.0, _army_flash_timer - delta)
		_army_lbl.add_theme_color_override("font_color", Color("#80ed99") if _army_flash_timer > 0.05 else Color("#ffd166"))

## ============================================================================
## 🎬 타이틀 / 시네마틱 호환 API (main.gd에서 호출)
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
	_phone_sms_panel.visible = p > 0.01
	if p > 0.01:
		var vp_h: float = get_viewport().get_visible_rect().size.y
		_phone_sms_panel.position.y = lerpf(vp_h + 40.0, vp_h * 0.28, p)
		_phone_sms_panel.modulate.a = p

func _show_toast(msg: String, duration: float = 2.6, col: Color = Color("#ffd166")) -> void:
	_toast_lbl.text = msg
	_toast_lbl.add_theme_color_override("font_color", col)
	_toast_panel.visible = true
	_toast_timer = duration

func _on_intro_throw_completed() -> void:
	_show_toast("🕊️ 첫 비둘기 합류! 가방의 먹이를 클릭하거나 잔디를 클릭해 뿌려보세요!", 3.6, Color("#80ed99"))
	_refresh_all()

func _on_bait_throw_resolved(_bait_def: Dictionary, events: Array) -> void:
	_clear_children(_cascade_box)
	_cascade_queue.clear()
	_cascade_combo_idx = 0
	for ev in events:
		_cascade_queue.append(ev)
	_cascade_step_timer = 0.02
	_cascade_clear_timer = 3.0

func _spawn_cascade_pill(ev: Dictionary) -> void:
	_cascade_combo_idx += 1
	var is_dbl: bool = bool(ev.get("is_double", false))
	var headline: String = str(ev.get("headline", ""))
	var pill := PanelContainer.new()
	var bg: Color = Color("#5a189a") if is_dbl else Color(0.09, 0.12, 0.20, 0.92)
	var bd: Color = Color("#ff70e0") if is_dbl else Color("#ffd166")
	pill.add_theme_stylebox_override("panel", _make_box(bg, bd, 14, 9, 3 if is_dbl else 2))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := _lbl(headline, 18 if is_dbl else 15, Color("#ffd166") if is_dbl else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	pill.add_child(lbl)
	_cascade_box.add_child(pill)

	if is_dbl:
		Sfx.play_jackpot()
		shake_requested.emit(0.30)
	else:
		Sfx.play_absorb(mini(8, _cascade_combo_idx))
		shake_requested.emit(0.07)

func _on_morning_cat_gift(summary_lines: Array, total_added: float) -> void:
	var msg: String = "🌅 아침 고양이의 보은! (+%s마리)\n%s" % [IncData.fmt_num(total_added), " / ".join(summary_lines)]
	_show_toast(msg, 4.2, Color("#ffbe0b"))
	shake_requested.emit(0.22)

func _on_phase_changed(_p: int) -> void:
	_refresh_all()

## ============================================================================
## 🏗️ UI 빌더 헬퍼
## ============================================================================
func _make_box(bg: Color, border: Color, radius: int = 12, pad: int = 12, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

func _lbl(text: String, size: int = 18, col: Color = Color.WHITE, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("#11131a"))
	l.add_theme_constant_override("outline_size", 4)
	return l

func _btn(text: String, bg: Color, text_col: Color = Color.WHITE, fsize: int = 17, min_sz: Vector2 = Vector2(0, 38)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_sz
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", fsize)
	b.add_theme_color_override("font_color", text_col)
	b.add_theme_color_override("font_hover_color", text_col)
	b.add_theme_color_override("font_pressed_color", text_col)
	b.add_theme_color_override("font_disabled_color", Color("#8a919e"))
	b.add_theme_stylebox_override("normal", _make_box(bg, bg.lightened(0.28), 10, 8, 2))
	b.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.14), Color("#ffffff"), 10, 8, 2))
	b.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.15), Color("#ffd166"), 10, 8, 2))
	b.add_theme_stylebox_override("disabled", _make_box(Color("#2d313d"), Color("#434857"), 10, 8, 2))
	return b

func _clear_children(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()

## ============================================================================
## 1. ☀️ 공원 낮 HUD 빌드
## ============================================================================
func _build_park_hud() -> void:
	_park_hud = Control.new()
	_park_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_park_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_park_hud)

	# 상단 통합 바
	var top_bar := PanelContainer.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.offset_left = 14
	top_bar.offset_right = -14
	top_bar.offset_top = 12
	top_bar.offset_bottom = 86
	top_bar.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.10, 0.16, 0.84), Color("#ffd166"), 14, 10, 2))
	_park_hud.add_child(top_bar)

	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 18)
	top_bar.add_child(top_h)

	# 좌: 군단 수 + 시위 목표 게이지
	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(left_v)
	_army_lbl = _lbl("🕊️ 누적 군단: 0 / 30 마리", 20, Color("#ffd166"))
	left_v.add_child(_army_lbl)
	_army_bar = ProgressBar.new()
	_army_bar.custom_minimum_size = Vector2(260, 14)
	_army_bar.show_percentage = false
	_army_bar.add_theme_stylebox_override("background", _make_box(Color("#1d2333"), Color("#3e4a66"), 6, 0, 1))
	_army_bar.add_theme_stylebox_override("fill", _make_box(Color("#38d9a9"), Color("#80ed99"), 6, 0, 0))
	left_v.add_child(_army_bar)

	# 중: 시위 차수 · 일차 · 경찰 신고 경고
	var mid_v := VBoxContainer.new()
	mid_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(mid_v)
	_day_lbl = _lbl("🏛️ 1차 마포구청 시위 · Day 1/3", 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	mid_v.add_child(_day_lbl)
	_warn_lbl = _lbl("🚨 경찰 신고 경고: 0 / 3", 15, Color("#90e0ef"), HORIZONTAL_ALIGNMENT_CENTER)
	mid_v.add_child(_warn_lbl)

	# 우: 보유금 + 도감 + 설정
	var right_h := HBoxContainer.new()
	right_h.add_theme_constant_override("separation", 10)
	top_h.add_child(right_h)
	_money_lbl = _lbl("💰 ₩1,500", 22, Color("#80ed99"))
	right_h.add_child(_money_lbl)
	_meta_top_btn = _btn("🌳 도장 0", Color("#6a2c70"), Color("#ffd166"), 15, Vector2(106, 38))
	_meta_top_btn.pressed.connect(func(): _open_meta_tree())
	right_h.add_child(_meta_top_btn)
	_codex_btn = _btn("📖 도감 0/18", Color("#2f3e63"), Color.WHITE, 15, Vector2(118, 38))
	_codex_btn.pressed.connect(func(): _open_codex())
	right_h.add_child(_codex_btn)
	var set_btn := _btn("⚙️", Color("#343a4f"), Color.WHITE, 16, Vector2(44, 38))
	set_btn.pressed.connect(func(): _settings_panel.visible = not _settings_panel.visible)
	right_h.add_child(set_btn)

	# 좌측 착용 장비 요약
	var eq_panel := PanelContainer.new()
	eq_panel.offset_left = 14
	eq_panel.offset_top = 98
	eq_panel.custom_minimum_size = Vector2(210, 0)
	eq_panel.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.10, 0.16, 0.74), Color("#4cc9f0"), 12, 10, 1))
	_park_hud.add_child(eq_panel)
	_equip_strip = VBoxContainer.new()
	_equip_strip.add_theme_constant_override("separation", 4)
	eq_panel.add_child(_equip_strip)

	# 🔥 클로버핏식 순차 연쇄 폭발 리본 (상단 중앙)
	_cascade_box = HBoxContainer.new()
	_cascade_box.anchor_left = 0.5
	_cascade_box.anchor_right = 0.5
	_cascade_box.offset_left = -480
	_cascade_box.offset_right = 480
	_cascade_box.offset_top = 96
	_cascade_box.offset_bottom = 148
	_cascade_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_cascade_box.add_theme_constant_override("separation", 8)
	_cascade_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_park_hud.add_child(_cascade_box)

	# 중앙 상단 효과 알림 토스트 (아침 고양이 보은 / 인트로 안내)
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -380
	_toast_panel.offset_right = 380
	_toast_panel.offset_top = 154
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.09, 0.14, 0.90), Color("#ffd166"), 12, 10, 2))
	_park_hud.add_child(_toast_panel)
	_toast_lbl = _lbl("", 17, Color("#ffd166"), HORIZONTAL_ALIGNMENT_CENTER)
	_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_panel.add_child(_toast_lbl)

	# 하단 먹이 가방(1~3칸) & 노-조준 간편 투척 바!
	var bot_panel := PanelContainer.new()
	bot_panel.anchor_left = 0.5
	bot_panel.anchor_right = 0.5
	bot_panel.anchor_top = 1.0
	bot_panel.anchor_bottom = 1.0
	bot_panel.offset_left = -460
	bot_panel.offset_right = 460
	bot_panel.offset_top = -142
	bot_panel.offset_bottom = -14
	bot_panel.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.10, 0.16, 0.88), Color("#f4b942"), 16, 12, 2))
	_park_hud.add_child(bot_panel)

	var bot_v := VBoxContainer.new()
	bot_v.add_theme_constant_override("separation", 8)
	bot_panel.add_child(bot_v)

	var hdr_h := HBoxContainer.new()
	bot_v.add_child(hdr_h)
	_bag_info_lbl = _lbl("🎒 오늘의 먹이 가방 (남은 먹이: 5개) — 먹이를 고르고 아무 곳이나 클릭해 뿌리세요!", 16, Color("#ffd166"))
	_bag_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_h.add_child(_bag_info_lbl)
	_throw_cta_btn = _btn("🖐️ 지금 먹이 뿌리기! (Space)", Color("#e76f51"), Color.WHITE, 16, Vector2(220, 36))
	_throw_cta_btn.pressed.connect(func(): throw_requested.emit())
	hdr_h.add_child(_throw_cta_btn)

	_bag_hbox = HBoxContainer.new()
	_bag_hbox.add_theme_constant_override("separation", 8)
	_bag_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_v.add_child(_bag_hbox)

## ============================================================================
## 2. 📱 폰 중고마켓 / 🏠 자취방 정비 / 🏛️ 시위 / 🎲 이벤트 / 엔딩 모달
## ============================================================================
func _build_phase_modals() -> void:
	_phase_backdrop = ColorRect.new()
	_phase_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_phase_backdrop.color = Color(0.04, 0.05, 0.09, 0.56)
	_phase_backdrop.visible = false
	_root.add_child(_phase_backdrop)

	# --- 📱 A. 스마트폰 중고마켓 모달 ---
	_market_panel = PanelContainer.new()
	_market_panel.anchor_left = 0.5
	_market_panel.anchor_right = 0.5
	_market_panel.anchor_top = 0.5
	_market_panel.anchor_bottom = 0.5
	_market_panel.offset_left = -490
	_market_panel.offset_right = 490
	_market_panel.offset_top = -315
	_market_panel.offset_bottom = 315
	_market_panel.visible = false
	_market_panel.add_theme_stylebox_override("panel", _make_box(Color("#121724"), Color("#ff8811"), 24, 18, 4))
	_root.add_child(_market_panel)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	_market_panel.add_child(mv)

	var m_top := HBoxContainer.new()
	m_top.add_theme_constant_override("separation", 14)
	mv.add_child(m_top)
	var m_title := _lbl("📱 구구마켓 — 마포구 직거래 & 즉시 택배 주문", 22, Color("#ff9f1c"))
	m_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_top.add_child(m_title)
	_market_money_lbl = _lbl("💰 ₩0", 22, Color("#80ed99"))
	m_top.add_child(_market_money_lbl)
	_market_parcel_lbl = _lbl("📦 대기 택배: 0개", 16, Color("#ffd166"))
	m_top.add_child(_market_parcel_lbl)
	_market_reroll_btn = _btn("🔄 새로고침 (₩1,000)", Color("#2b3a55"), Color.WHITE, 14, Vector2(170, 36))
	_market_reroll_btn.pressed.connect(func(): GameState.reroll_market())
	m_top.add_child(_market_reroll_btn)

	var m_cols := HBoxContainer.new()
	m_cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_cols.add_theme_constant_override("separation", 14)
	mv.add_child(m_cols)

	# 좌: 내 누적 동물 판매
	var sell_card := PanelContainer.new()
	sell_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_card.add_theme_stylebox_override("panel", _make_box(Color("#1a2033"), Color("#3e4c6b"), 14, 10, 2))
	m_cols.add_child(sell_card)
	var sell_v := VBoxContainer.new()
	sell_v.add_theme_constant_override("separation", 6)
	sell_card.add_child(sell_v)
	sell_v.add_child(_lbl("🐾 내 군단 동물 팔기 (시위 머릿수 vs 자금!)", 16, Color("#ffd166")))
	var sell_scroll := ScrollContainer.new()
	sell_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sell_v.add_child(sell_scroll)
	_market_sell_box = VBoxContainer.new()
	_market_sell_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_market_sell_box.add_theme_constant_override("separation", 6)
	sell_scroll.add_child(_market_sell_box)

	# 우: 장비 & 먹이 택배 주문
	var buy_card := PanelContainer.new()
	buy_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_card.size_flags_stretch_ratio = 1.2
	buy_card.add_theme_stylebox_override("panel", _make_box(Color("#1a2033"), Color("#ff8811"), 14, 10, 2))
	m_cols.add_child(buy_card)
	var buy_scroll := ScrollContainer.new()
	buy_card.add_child(buy_scroll)
	var buy_v := VBoxContainer.new()
	buy_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_v.add_theme_constant_override("separation", 8)
	buy_scroll.add_child(buy_v)
	buy_v.add_child(_lbl("📦 중고 장비 택배 주문 (집에서 언박싱 · 장착 or 버리기)", 15, Color("#4cc9f0")))
	_market_equip_box = VBoxContainer.new()
	_market_equip_box.add_theme_constant_override("separation", 6)
	buy_v.add_child(_market_equip_box)
	buy_v.add_child(_lbl("🍽️ 먹이 택배 주문 (크기 1~3칸 = 차지 칸수 & 투척량)", 15, Color("#f4b942")))
	_market_bait_box = VBoxContainer.new()
	_market_bait_box.add_theme_constant_override("separation", 6)
	buy_v.add_child(_market_bait_box)

	_market_done_btn = _btn("🏠 집으로 복귀 (택배 뜯고 정비하기)", Color("#2a9d8f"), Color.WHITE, 19, Vector2(0, 48))
	_market_done_btn.pressed.connect(func(): GameState.finish_phone_market())
	mv.add_child(_market_done_btn)

	# --- 🏠 B. 자취방 복귀 — 📦 택배 언박싱 & 🎒 장비 정비 & 🍽️ 내일 가방 싸기 ---
	_home_panel = PanelContainer.new()
	_home_panel.anchor_left = 0.5
	_home_panel.anchor_right = 0.5
	_home_panel.anchor_top = 0.5
	_home_panel.anchor_bottom = 0.5
	_home_panel.offset_left = -520
	_home_panel.offset_right = 520
	_home_panel.offset_top = -315
	_home_panel.offset_bottom = 315
	_home_panel.visible = false
	_home_panel.add_theme_stylebox_override("panel", _make_box(Color(0.09, 0.10, 0.16, 0.90), Color("#e9c46a"), 18, 16, 3))
	_root.add_child(_home_panel)

	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 10)
	_home_panel.add_child(hv)
	var h_hdr := HBoxContainer.new()
	h_hdr.add_theme_constant_override("separation", 10)
	hv.add_child(h_hdr)
	var h_title := _lbl("🏠 김구구의 마포구 자취방 — 📦 택배 언박싱 & 내일 출격 정비", 21, Color("#ffd166"))
	h_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_hdr.add_child(h_title)
	_home_meta_btn = _btn("🌳 영구 업그레이드 (도장 0)", Color("#6a2c70"), Color("#ffd166"), 15, Vector2(210, 36))
	_home_meta_btn.pressed.connect(func(): _open_meta_tree())
	h_hdr.add_child(_home_meta_btn)

	var h_top := HBoxContainer.new()
	h_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h_top.add_theme_constant_override("separation", 12)
	hv.add_child(h_top)

	# 좌: 도착한 택배 상자 & 언박싱된 장비(장착 or 버리기)
	var p_card := PanelContainer.new()
	p_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_card.add_theme_stylebox_override("panel", _make_box(Color("#181d2c"), Color("#d4a373"), 12, 10, 2))
	h_top.add_child(p_card)
	var p_scroll := ScrollContainer.new()
	p_card.add_child(p_scroll)
	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 8)
	p_scroll.add_child(pv)
	var p_hdr := HBoxContainer.new()
	pv.add_child(p_hdr)
	var p_lbl := _lbl("📦 도착한 택배 & 쥐 보따리", 16, Color("#f4a261"))
	p_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_hdr.add_child(p_lbl)
	_home_unbox_all_btn = _btn("⚡ 모두 뜯기!", Color("#b07240"), Color.WHITE, 13, Vector2(110, 30))
	_home_unbox_all_btn.pressed.connect(func(): GameState.unbox_all_parcels())
	p_hdr.add_child(_home_unbox_all_btn)
	_home_parcel_box = VBoxContainer.new()
	_home_parcel_box.add_theme_constant_override("separation", 6)
	pv.add_child(_home_parcel_box)
	pv.add_child(_lbl("🎒 뜯은 장비 — 「장착 or 버리기」 (환급/합성 없음!)", 16, Color("#4cc9f0")))
	_home_unbox_eq_box = VBoxContainer.new()
	_home_unbox_eq_box.add_theme_constant_override("separation", 6)
	pv.add_child(_home_unbox_eq_box)

	# 우: 현재 착용 장비 4부위
	var e_card := PanelContainer.new()
	e_card.custom_minimum_size = Vector2(360, 0)
	e_card.add_theme_stylebox_override("panel", _make_box(Color("#181d2c"), Color("#4cc9f0"), 12, 10, 2))
	h_top.add_child(e_card)
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 6)
	e_card.add_child(ev)
	ev.add_child(_lbl("🧥 현재 착용 중인 장비 (4부위)", 16, Color("#90e0ef")))
	_home_equipped_box = VBoxContainer.new()
	_home_equipped_box.add_theme_constant_override("separation", 5)
	ev.add_child(_home_equipped_box)

	# 하단: 내일 먹이 가방 싸기! (원클릭 어제 그대로 / 빈 칸 자동 채우기 지원!)
	var bag_card := PanelContainer.new()
	bag_card.add_theme_stylebox_override("panel", _make_box(Color("#181d2c"), Color("#f4b942"), 12, 10, 2))
	hv.add_child(bag_card)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	bag_card.add_child(bv)
	var bag_hdr := HBoxContainer.new()
	bag_hdr.add_theme_constant_override("separation", 8)
	bv.add_child(bag_hdr)
	_home_bag_cap_lbl = _lbl("🍽️ 내일 먹이 가방 (0 / 5칸)", 16, Color("#ffd166"))
	_home_bag_cap_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_hdr.add_child(_home_bag_cap_lbl)
	var b_yest := _btn("🔄 어제 가방 그대로", Color("#3a5a8c"), Color.WHITE, 13, Vector2(148, 30))
	b_yest.pressed.connect(func(): GameState.refill_yesterday_bag())
	bag_hdr.add_child(b_yest)
	var b_auto := _btn("⚡ 빈 칸 자동 채우기", Color("#2a9d8f"), Color.WHITE, 13, Vector2(148, 30))
	b_auto.pressed.connect(func(): GameState.auto_fill_empty_bag_slots())
	bag_hdr.add_child(b_auto)
	_home_bag_slots_box = HBoxContainer.new()
	_home_bag_slots_box.add_theme_constant_override("separation", 6)
	bv.add_child(_home_bag_slots_box)
	bv.add_child(_lbl("📦 보유 중인 먹이 (택배/쥐 보급):", 14, Color("#a8dadc")))
	_home_pantry_box = HBoxContainer.new()
	_home_pantry_box.add_theme_constant_override("separation", 6)
	bv.add_child(_home_pantry_box)
	bv.add_child(_lbl("🍞 공짜 기본 1칸 먹이 채우기:", 14, Color("#ced4da")))
	_home_basic_box = HBoxContainer.new()
	_home_basic_box.add_theme_constant_override("separation", 8)
	bv.add_child(_home_basic_box)

	var sleep_h := HBoxContainer.new()
	sleep_h.add_theme_constant_override("separation", 12)
	hv.add_child(sleep_h)
	_home_hint_lbl = _lbl("", 15, Color("#ff8585"))
	_home_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sleep_h.add_child(_home_hint_lbl)
	_home_sleep_btn = _btn("🛏️ 잠들기 → 다음 날 공원 벤치로!", Color("#2a9d8f"), Color.WHITE, 19, Vector2(320, 48))
	_home_sleep_btn.pressed.connect(func(): GameState.sleep_and_start_next_day())
	sleep_h.add_child(_home_sleep_btn)

	# --- 🏛️ C. 마감날 구청 시위 결과 모달 ---
	_protest_panel = PanelContainer.new()
	_protest_panel.anchor_left = 0.5
	_protest_panel.anchor_right = 0.5
	_protest_panel.anchor_top = 0.5
	_protest_panel.anchor_bottom = 0.5
	_protest_panel.offset_left = -360
	_protest_panel.offset_right = 360
	_protest_panel.offset_top = -200
	_protest_panel.offset_bottom = 200
	_protest_panel.visible = false
	_protest_panel.add_theme_stylebox_override("panel", _make_box(Color("#141926"), Color("#ffd166"), 18, 22, 3))
	_root.add_child(_protest_panel)
	var prv := VBoxContainer.new()
	prv.add_theme_constant_override("separation", 14)
	_protest_panel.add_child(prv)
	_protest_title_lbl = _lbl("🏛️ 마포구청 시위 결과", 28, Color("#ffd166"), HORIZONTAL_ALIGNMENT_CENTER)
	prv.add_child(_protest_title_lbl)
	_protest_body_lbl = _lbl("", 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_protest_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_protest_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prv.add_child(_protest_body_lbl)
	_protest_btn = _btn("🏠 자취방으로 복귀하기", Color("#2a9d8f"), Color.WHITE, 19, Vector2(0, 50))
	_protest_btn.pressed.connect(func(): GameState.continue_after_protest())
	prv.add_child(_protest_btn)

	# --- 🎲 D. 귀갓길 돌발 이벤트 모달 ---
	_event_panel = PanelContainer.new()
	_event_panel.anchor_left = 0.5
	_event_panel.anchor_right = 0.5
	_event_panel.anchor_top = 0.5
	_event_panel.anchor_bottom = 0.5
	_event_panel.offset_left = -340
	_event_panel.offset_right = 340
	_event_panel.offset_top = -175
	_event_panel.offset_bottom = 175
	_event_panel.visible = false
	_event_panel.add_theme_stylebox_override("panel", _make_box(Color("#151c2e"), Color("#80ed99"), 18, 20, 3))
	_root.add_child(_event_panel)
	var evv := VBoxContainer.new()
	evv.add_theme_constant_override("separation", 12)
	_event_panel.add_child(evv)
	_event_title_lbl = _lbl("🎲 귀갓길 돌발 이벤트!", 24, Color("#80ed99"), HORIZONTAL_ALIGNMENT_CENTER)
	evv.add_child(_event_title_lbl)
	_event_desc_lbl = _lbl("", 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_event_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	evv.add_child(_event_desc_lbl)
	_event_btn_a = _btn("선택 A", Color("#2a9d8f"), Color.WHITE, 17, Vector2(0, 46))
	_event_btn_a.pressed.connect(func(): _show_toast(GameState.choose_event_option(true), 3.4, Color("#80ed99")))
	evv.add_child(_event_btn_a)
	_event_btn_b = _btn("선택 B", Color("#457b9d"), Color.WHITE, 17, Vector2(0, 46))
	_event_btn_b.pressed.connect(func(): _show_toast(GameState.choose_event_option(false), 3.4, Color("#ffd166")))
	evv.add_child(_event_btn_b)

	# --- 🚓 / 🏆 E. 게임 오버 & 1억 마리 엔딩 모달 ---
	_end_panel = PanelContainer.new()
	_end_panel.anchor_left = 0.5
	_end_panel.anchor_right = 0.5
	_end_panel.anchor_top = 0.5
	_end_panel.anchor_bottom = 0.5
	_end_panel.offset_left = -360
	_end_panel.offset_right = 360
	_end_panel.offset_top = -195
	_end_panel.offset_bottom = 195
	_end_panel.visible = false
	_end_panel.add_theme_stylebox_override("panel", _make_box(Color("#18131d"), Color("#ff595e"), 20, 22, 3))
	_root.add_child(_end_panel)
	var endv := VBoxContainer.new()
	endv.add_theme_constant_override("separation", 14)
	_end_panel.add_child(endv)
	_end_title_lbl = _lbl("", 28, Color("#ff595e"), HORIZONTAL_ALIGNMENT_CENTER)
	endv.add_child(_end_title_lbl)
	_end_body_lbl = _lbl("", 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_end_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	endv.add_child(_end_body_lbl)
	var end_btns := HBoxContainer.new()
	end_btns.add_theme_constant_override("separation", 12)
	endv.add_child(end_btns)
	var meta_end_btn := _btn("🌳 민원 도장 영구 업그레이드!", Color("#6a2c70"), Color("#ffd166"), 18, Vector2(0, 50))
	meta_end_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_end_btn.pressed.connect(func(): _open_meta_tree())
	end_btns.add_child(meta_end_btn)
	var retry_btn := _btn("🔄 더 강해져서 다시 도전!", Color("#e76f51"), Color.WHITE, 18, Vector2(0, 50))
	retry_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	retry_btn.pressed.connect(func(): GameState.restart_full_run())
	end_btns.add_child(retry_btn)

## ============================================================================
## 3. 📖 18종 도심 생물 도감 & ⚙️ 설정 모달
## ============================================================================
func _build_codex_and_settings() -> void:
	_codex_panel = PanelContainer.new()
	_codex_panel.anchor_left = 0.5
	_codex_panel.anchor_right = 0.5
	_codex_panel.anchor_top = 0.5
	_codex_panel.anchor_bottom = 0.5
	_codex_panel.offset_left = -460
	_codex_panel.offset_right = 460
	_codex_panel.offset_top = -280
	_codex_panel.offset_bottom = 280
	_codex_panel.visible = false
	_codex_panel.add_theme_stylebox_override("panel", _make_box(Color("#121726"), Color("#4cc9f0"), 18, 16, 3))
	_root.add_child(_codex_panel)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	_codex_panel.add_child(cv)
	var ch := HBoxContainer.new()
	cv.add_child(ch)
	var ct := _lbl("📖 도심 생물 18종 도감 (빵 · 과자 · 사료)", 21, Color("#ffd166"))
	ct.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch.add_child(ct)
	var cx := _btn("✕ 닫기", Color("#495057"), Color.WHITE, 15, Vector2(88, 34))
	cx.pressed.connect(func(): _codex_panel.visible = false)
	ch.add_child(cx)
	var c_scroll := ScrollContainer.new()
	c_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cv.add_child(c_scroll)
	_codex_grid = GridContainer.new()
	_codex_grid.columns = 3
	_codex_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_grid.add_theme_constant_override("h_separation", 8)
	_codex_grid.add_theme_constant_override("v_separation", 8)
	c_scroll.add_child(_codex_grid)

	# 🌳 영구 인크리멘탈 업그레이드 (민원 도장) 모달
	_meta_panel = PanelContainer.new()
	_meta_panel.anchor_left = 0.5
	_meta_panel.anchor_right = 0.5
	_meta_panel.anchor_top = 0.5
	_meta_panel.anchor_bottom = 0.5
	_meta_panel.offset_left = -430
	_meta_panel.offset_right = 430
	_meta_panel.offset_top = -255
	_meta_panel.offset_bottom = 255
	_meta_panel.visible = false
	_meta_panel.add_theme_stylebox_override("panel", _make_box(Color("#141224"), Color("#c77dff"), 18, 16, 3))
	_root.add_child(_meta_panel)
	var mtv := VBoxContainer.new()
	mtv.add_theme_constant_override("separation", 10)
	_meta_panel.add_child(mtv)
	var mth := HBoxContainer.new()
	mtv.add_child(mth)
	var mtt := _lbl("🌳 영구 인크리멘탈 업그레이드 (다음 판에도 영구 유지!)", 20, Color("#ffd166"))
	mtt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mth.add_child(mtt)
	_meta_stamps_lbl = _lbl("🏛️ 민원 도장: 0개", 19, Color("#80ed99"))
	mth.add_child(_meta_stamps_lbl)
	var mtx := _btn("✕ 닫기", Color("#495057"), Color.WHITE, 15, Vector2(84, 34))
	mtx.pressed.connect(func(): _meta_panel.visible = false)
	mth.add_child(mtx)
	_meta_grid = GridContainer.new()
	_meta_grid.columns = 2
	_meta_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meta_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_meta_grid.add_theme_constant_override("h_separation", 10)
	_meta_grid.add_theme_constant_override("v_separation", 10)
	mtv.add_child(_meta_grid)

	# 설정 모달
	_settings_panel = PanelContainer.new()
	_settings_panel.anchor_left = 0.5
	_settings_panel.anchor_right = 0.5
	_settings_panel.anchor_top = 0.5
	_settings_panel.anchor_bottom = 0.5
	_settings_panel.offset_left = -190
	_settings_panel.offset_right = 190
	_settings_panel.offset_top = -120
	_settings_panel.offset_bottom = 120
	_settings_panel.visible = false
	_settings_panel.add_theme_stylebox_override("panel", _make_box(Color("#151a28"), Color("#90e0ef"), 16, 18, 2))
	_root.add_child(_settings_panel)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	_settings_panel.add_child(sv)
	sv.add_child(_lbl("⚙️ 게임 설정", 22, Color("#ffd166"), HORIZONTAL_ALIGNMENT_CENTER))
	_mute_btn = _btn("🔊 효과음 & BGM: 켜짐", Color("#2a9d8f"), Color.WHITE, 17, Vector2(0, 44))
	_mute_btn.pressed.connect(func():
		var m: bool = Sfx.toggle_mute()
		_mute_btn.text = "🔇 효과음 & BGM: 꺼짐" if m else "🔊 효과음 & BGM: 켜짐"
	)
	sv.add_child(_mute_btn)
	var s_close := _btn("닫기", Color("#495057"), Color.WHITE, 16, Vector2(0, 40))
	s_close.pressed.connect(func(): _settings_panel.visible = false)
	sv.add_child(s_close)

func _open_codex() -> void:
	_clear_children(_codex_grid)
	for c in IncData.CREATURES:
		var cid: String = str(c["id"])
		var seen: bool = GameState.discovered.has(cid)
		var tier: int = int(c["tier"])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bcol: Color = IncData.TIER_COLORS[tier] if seen else Color("#343a4d")
		card.add_theme_stylebox_override("panel", _make_box(Color("#1a2033"), bcol, 10, 8, 2))
		var v := VBoxContainer.new()
		card.add_child(v)
		var fam_icon: String = str(IncData.FAMILY_META[str(c["family"])]["icon"])
		if seen:
			v.add_child(_lbl("%s %s [%s]" % [str(c["icon"]), str(c["name"]), IncData.TIER_NAMES[tier]], 15, bcol))
			var dl := _lbl(str(c["desc"]), 13, Color("#dce3ee"))
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(dl)
			v.add_child(_lbl("%s · 보유: %s마리 · 마켓가 %s" % [fam_icon, IncData.fmt_num(float(GameState.army_counts.get(cid, 0.0))), IncData.fmt_won(int(c["sell_price"]))], 12, Color("#80ed99")))
		else:
			v.add_child(_lbl("❓ ??? [%s]" % IncData.TIER_NAMES[tier], 15, Color("#6c758d")))
			v.add_child(_lbl("%s 계열 먹이를 던져 발견해 보세요!" % fam_icon, 13, Color("#565e73")))
		_codex_grid.add_child(card)
	_codex_panel.visible = true

func _open_meta_tree() -> void:
	_refresh_meta_tree()
	_meta_panel.visible = true

func _refresh_meta_tree() -> void:
	_meta_stamps_lbl.text = "🏛️ 민원 도장: %d개" % GameState.stamps
	_clear_children(_meta_grid)
	for m in IncData.META_UPGRADES:
		var mid: String = str(m["id"])
		var lv: int = GameState.get_meta_lv(mid)
		var max_lv: int = int(m["max_lv"])
		var cost: int = GameState.get_meta_cost(mid)
		var maxed: bool = lv >= max_lv

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bd: Color = Color("#80ed99") if maxed else Color("#c77dff")
		card.add_theme_stylebox_override("panel", _make_box(Color("#1e1a33"), bd, 12, 10, 2))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		card.add_child(v)
		v.add_child(_lbl("%s %s  (Lv.%d / %d)" % [str(m["icon"]), str(m["name"]), lv, max_lv], 16, Color("#ffd166")))
		var dl := _lbl(str(m["desc"]), 13, Color("#e4e9f5"))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(dl)
		var mid_cap: String = mid
		var ub := _btn("✅ MAX 달성!" if maxed else "⬆️ 업그레이드 (🏛️ 도장 %d개)" % cost, Color("#2a9d8f") if not maxed else Color("#2d313d"), Color.WHITE, 14, Vector2(0, 36))
		ub.disabled = maxed or GameState.stamps < cost
		ub.pressed.connect(func():
			GameState.buy_meta_upgrade(mid_cap)
			_refresh_meta_tree()
		)
		v.add_child(ub)
		_meta_grid.add_child(card)

## ============================================================================
## 4. 🎬 타이틀 화면 (좌상단 로고 + 우하단 4메뉴) & 47연속 탈락 문자
## ============================================================================
func _build_title_and_intro_overlays() -> void:
	# 암전 페이드
	_cinematic_fade = ColorRect.new()
	_cinematic_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinematic_fade.color = Color(0, 0, 0, 0)
	_cinematic_fade.visible = false
	_cinematic_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_cinematic_fade)

	# 47연속 탈락 문자 스마트폰 팝업
	_phone_sms_panel = PanelContainer.new()
	_phone_sms_panel.anchor_left = 0.5
	_phone_sms_panel.anchor_right = 0.5
	_phone_sms_panel.offset_left = -165
	_phone_sms_panel.offset_right = 165
	_phone_sms_panel.custom_minimum_size = Vector2(330, 260)
	_phone_sms_panel.visible = false
	_phone_sms_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_sms_panel.add_theme_stylebox_override("panel", _make_box(Color("#10141f"), Color("#ff595e"), 24, 18, 4))
	_root.add_child(_phone_sms_panel)
	var ph_v := VBoxContainer.new()
	ph_v.add_theme_constant_override("separation", 10)
	_phone_sms_panel.add_child(ph_v)
	ph_v.add_child(_lbl("📱 [채용팀 알림] 14:02", 15, Color("#9aa5b8"), HORIZONTAL_ALIGNMENT_CENTER))
	ph_v.add_child(_lbl("❌ 47연속 서류 탈락", 24, Color("#ff595e"), HORIZONTAL_ALIGNMENT_CENTER))
	var sms_txt := _lbl("\"귀하의 역량은 우수하나 아쉽게도\n이번 채용에 모시지 못하게 되었습니다.\"", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	sms_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ph_v.add_child(sms_txt)

	# 시네마틱 자막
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
	_root.add_child(_cinematic_sub_lbl)

	# 첫 빵 인터랙티브 안내
	_intro_prompt_panel = PanelContainer.new()
	_intro_prompt_panel.anchor_left = 0.5
	_intro_prompt_panel.anchor_right = 0.5
	_intro_prompt_panel.anchor_top = 1.0
	_intro_prompt_panel.anchor_bottom = 1.0
	_intro_prompt_panel.offset_left = -330
	_intro_prompt_panel.offset_right = 330
	_intro_prompt_panel.offset_top = -120
	_intro_prompt_panel.offset_bottom = -42
	_intro_prompt_panel.visible = false
	_intro_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_prompt_panel.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.10, 0.16, 0.88), Color("#ffd166"), 16, 14, 2))
	_root.add_child(_intro_prompt_panel)
	_intro_prompt_panel.add_child(_lbl("🍞 외로운 비둘기가 쳐다보고 있다… 아무 곳이나 클릭해 빵을 던져주자!", 19, Color("#ffd166"), HORIZONTAL_ALIGNMENT_CENTER))

	# 타이틀 오버레이 (좌상단 로고 + 우하단 4메뉴)
	_title_layer = Control.new()
	_title_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title_layer)

	var logo_box := PanelContainer.new()
	logo_box.offset_left = 36
	logo_box.offset_top = 34
	logo_box.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.10, 0.16, 0.72), Color("#ffd166"), 16, 16, 2))
	_title_layer.add_child(logo_box)
	var lv := VBoxContainer.new()
	logo_box.add_child(lv)
	lv.add_child(_lbl("🕊️ 구구단", 48, Color("#ffd166")))
	lv.add_child(_lbl("쉬었음 청년의 비둘기 1억 마리 구청 시위 정복기", 17, Color("#e8eef7")))

	var menu_box := PanelContainer.new()
	menu_box.anchor_left = 1.0
	menu_box.anchor_right = 1.0
	menu_box.anchor_top = 1.0
	menu_box.anchor_bottom = 1.0
	menu_box.offset_left = -280
	menu_box.offset_right = -36
	menu_box.offset_top = -256
	menu_box.offset_bottom = -34
	menu_box.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.10, 0.16, 0.80), Color("#4cc9f0"), 16, 14, 2))
	_title_layer.add_child(menu_box)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	menu_box.add_child(mv)

	var b_start := _btn("▶ 시작하기", Color("#2a9d8f"), Color.WHITE, 19, Vector2(0, 44))
	b_start.pressed.connect(func(): GameState.start_new_game_from_title())
	mv.add_child(b_start)

	_title_continue_btn = _btn("📱 이어하기", Color("#457b9d"), Color.WHITE, 18, Vector2(0, 42))
	_title_continue_btn.pressed.connect(func(): GameState.continue_game_from_title())
	mv.add_child(_title_continue_btn)

	var b_set := _btn("⚙️ 설정", Color("#3a4258"), Color.WHITE, 17, Vector2(0, 40))
	b_set.pressed.connect(func(): _settings_panel.visible = true)
	mv.add_child(b_set)

	var b_quit := _btn("🚪 종료", Color("#7f3943"), Color.WHITE, 17, Vector2(0, 40))
	b_quit.pressed.connect(func(): get_tree().quit())
	mv.add_child(b_quit)

## ============================================================================
## 🔄 전체 UI 동기화
## ============================================================================
func _refresh_all() -> void:
	_title_layer.visible = GameState.title_active and not GameState.title_transitioning
	_title_continue_btn.disabled = not GameState.has_saved_run

	var in_game: bool = not GameState.title_active and not GameState.title_transitioning
	_intro_prompt_panel.visible = in_game and GameState.intro_throw_pending
	_park_hud.visible = in_game and not GameState.intro_throw_pending and GameState.phase == GameState.Phase.PARK_DAY

	var p: int = GameState.phase
	_market_panel.visible = in_game and p == GameState.Phase.PHONE_MARKET
	_home_panel.visible = in_game and p == GameState.Phase.HOME_PREP
	_protest_panel.visible = in_game and p == GameState.Phase.PROTEST
	_event_panel.visible = in_game and p == GameState.Phase.EVENT
	_end_panel.visible = in_game and (p == GameState.Phase.GAME_OVER or p == GameState.Phase.VICTORY)
	_phase_backdrop.visible = _market_panel.visible or _protest_panel.visible or _event_panel.visible or _end_panel.visible

	if _park_hud.visible:
		_refresh_park_hud()
	elif _market_panel.visible:
		_refresh_market()
	elif _home_panel.visible:
		_refresh_home_prep()
	elif _protest_panel.visible:
		_refresh_protest()
	elif _event_panel.visible:
		_refresh_event()
	elif _end_panel.visible:
		_refresh_end_screen()
	if _meta_panel.visible:
		_refresh_meta_tree()

func _refresh_park_hud() -> void:
	var dd: Dictionary = GameState.get_deadline_def()
	var target: float = float(dd["target"])
	var army: float = GameState.get_total_army()
	if absf(army - _displayed_army) < 1.0 or _displayed_army <= 0.0:
		_displayed_army = army
	_army_lbl.text = "🕊️ 누적 군단: %s / %s 마리" % [IncData.fmt_num(_displayed_army), IncData.fmt_num(target)]
	_army_bar.max_value = 100.0
	_army_bar.value = clampf((_displayed_army / maxf(1.0, target)) * 100.0, 0.0, 100.0)

	var d_tag: String = " 🔥 마감날(시위 D-Day!)" if GameState.day_in_cycle >= 3 else ""
	var max_w: int = GameState.get_max_police_warnings()
	_day_lbl.text = "🏛️ %s · Day %d/3%s" % [str(dd["title"]), GameState.day_in_cycle, d_tag]
	_day_lbl.add_theme_color_override("font_color", Color("#ff8585") if GameState.day_in_cycle >= 3 else Color.WHITE)
	_warn_lbl.text = "🚨 경찰 신고 경고: %d / %d  (%d회 시 연행 패배)" % [GameState.police_warnings, max_w, max_w]
	_warn_lbl.add_theme_color_override("font_color", Color("#ff595e") if GameState.police_warnings >= max_w - 1 else Color("#90e0ef"))
	_money_lbl.text = "💰 %s" % IncData.fmt_won(GameState.money)
	_meta_top_btn.text = "🌳 도장 %d" % GameState.stamps
	_codex_btn.text = "📖 도감 %d/18" % GameState.discovered.size()

	# 좌측 착용 장비 요약
	_clear_children(_equip_strip)
	_equip_strip.add_child(_lbl("🎒 착용 장비 (가방 %d칸)" % GameState.get_bag_capacity(), 14, Color("#4cc9f0")))
	for slot_key in ["hat", "top", "bag", "acc1", "acc2"]:
		var eid: String = str(GameState.equipped.get(slot_key, ""))
		var label_prefix: String = str(IncData.SLOT_NAMES["acc" if slot_key.begins_with("acc") else slot_key])
		if eid == "":
			_equip_strip.add_child(_lbl("%s: (비어있음)" % label_prefix, 13, Color("#768096")))
		else:
			var edef: Dictionary = IncData.get_equip(eid)
			_equip_strip.add_child(_lbl("%s %s" % [str(edef["icon"]), str(edef["name"])], 13, Color("#ffd166")))

	# 하단 먹이 가방(1~3칸) 카드들
	var left_cnt: int = GameState.get_remaining_baits_count()
	_bag_info_lbl.text = "🎒 오늘의 가방 (%d/%d칸 · 남은 먹이 %d개) — 다 뿌리면 자동으로 스마트폰 마켓 오픈!" % [GameState.get_bag_used_slots(), GameState.get_bag_capacity(), left_cnt]
	_throw_cta_btn.disabled = left_cnt <= 0 or GameState.throw_in_flight

	_clear_children(_bag_hbox)
	for i in range(GameState.bag_baits.size()):
		var bid: String = GameState.bag_baits[i]
		var bdef: Dictionary = IncData.get_bait(bid)
		var sz: int = int(bdef["size"])
		var used: bool = (i < GameState.thrown_mask.size() and GameState.thrown_mask[i])
		var sel: bool = (not used and i == GameState.selected_bag_idx)
		var bg: Color = Color("#242938") if used else (Color("#e76f51") if sel else Color("#283655"))
		var b_text: String = "%s %s\n[%d칸]%s" % [str(bdef["icon"]), str(bdef["name"]), sz, " ✓" if used else (" ▶" if sel else "")]
		var card_btn := _btn(b_text, bg, Color.WHITE, 14, Vector2(96 + sz * 32, 62))
		card_btn.disabled = used
		var idx_cap: int = i
		card_btn.pressed.connect(func():
			if idx_cap == GameState.selected_bag_idx:
				throw_requested.emit()
			else:
				GameState.select_bag_bait(idx_cap)
		)
		_bag_hbox.add_child(card_btn)

func _refresh_market() -> void:
	_market_money_lbl.text = "💰 %s" % IncData.fmt_won(GameState.money)
	_market_parcel_lbl.text = "📦 대기 택배: %d개" % GameState.pending_parcels.size()
	var rc: int = GameState.get_market_reroll_cost()
	_market_reroll_btn.text = "🔄 새로고침 (무료!)" if rc == 0 else "🔄 새로고침 (%s)" % IncData.fmt_won(rc)
	_market_reroll_btn.disabled = GameState.money < rc

	if GameState.day_in_cycle >= 3:
		_market_done_btn.text = "🏛️ 집에 안 가고 바로 %s 출격!! (현재 %s / %s)" % [
			str(GameState.get_deadline_def()["title"]),
			IncData.fmt_num(GameState.get_total_army()),
			IncData.fmt_num(float(GameState.get_deadline_def()["target"])),
		]
		_market_done_btn.add_theme_stylebox_override("normal", _make_box(Color("#c92a2a"), Color("#ffd166"), 12, 10, 3))
	else:
		_market_done_btn.text = "🏠 집으로 복귀 (택배 %d개 뜯고 정비하기)" % GameState.pending_parcels.size()
		_market_done_btn.add_theme_stylebox_override("normal", _make_box(Color("#2a9d8f"), Color("#80ed99"), 12, 10, 2))

	# 좌: 보유 동물 판매 리스트
	_clear_children(_market_sell_box)
	var any_animal: bool = false
	for c in IncData.CREATURES:
		var cid: String = str(c["id"])
		var cnt: float = float(GameState.army_counts.get(cid, 0.0))
		if cnt < 1.0:
			continue
		any_animal = true
		var unit_p: int = GameState.get_creature_sell_unit_price(cid)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var name_l := _lbl("%s %s ×%s (%s/마리)" % [str(c["icon"]), str(c["name"]), IncData.fmt_num(cnt), IncData.fmt_won(unit_p)], 14, IncData.TIER_COLORS[int(c["tier"])])
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_l)
		var cid_cap: String = cid
		var b1 := _btn("1마리 팔기", Color("#d97706"), Color.WHITE, 13, Vector2(92, 30))
		b1.pressed.connect(func(): GameState.sell_creature_on_market(cid_cap, 1.0))
		row.add_child(b1)
		if cnt >= 4.0:
			var half_n: float = floor(cnt * 0.5)
			var bh := _btn("절반(%s)" % IncData.fmt_num(half_n), Color("#b45309"), Color.WHITE, 13, Vector2(92, 30))
			bh.pressed.connect(func(): GameState.sell_creature_on_market(cid_cap, half_n))
			row.add_child(bh)
		_market_sell_box.add_child(row)
	if not any_animal:
		_market_sell_box.add_child(_lbl("보유 중인 동물이 아직 없습니다.", 14, Color("#8b95a8")))

	# 우 상단: 중고 장비 택배 주문
	_clear_children(_market_equip_box)
	for i in range(GameState.market_equips.size()):
		var eid: String = GameState.market_equips[i]
		if eid == "":
			_market_equip_box.add_child(_lbl("📦 주문 완료! (집 문 앞으로 배송 중)", 14, Color("#80ed99")))
			continue
		var edef: Dictionary = IncData.get_equip(eid)
		var price: int = int(edef["price"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var info := _lbl("%s %s [%s]\n%s" % [str(edef["icon"]), str(edef["name"]), str(IncData.SLOT_NAMES[str(edef["slot"])]), str(edef["desc"])], 13, Color.WHITE)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info)
		var i_cap: int = i
		var ob := _btn("📦 주문\n%s" % IncData.fmt_won(price), Color("#2563eb"), Color.WHITE, 13, Vector2(98, 46))
		ob.disabled = GameState.money < price
		ob.pressed.connect(func(): GameState.order_market_equip(i_cap))
		row.add_child(ob)
		_market_equip_box.add_child(row)

	# 우 하단: 먹이 택배 주문
	_clear_children(_market_bait_box)
	for i in range(GameState.market_baits.size()):
		var bid: String = GameState.market_baits[i]
		if bid == "":
			_market_bait_box.add_child(_lbl("📦 주문 완료! (집 문 앞으로 배송 중)", 14, Color("#80ed99")))
			continue
		var bdef: Dictionary = IncData.get_bait(bid)
		var price: int = int(bdef["price"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var info := _lbl("%s %s [%d칸] — %s" % [str(bdef["icon"]), str(bdef["name"]), int(bdef["size"]), str(bdef["desc"])], 13, Color("#fff3d6"))
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info)
		var i_cap: int = i
		var ob := _btn("📦 %s" % IncData.fmt_won(price), Color("#d97706"), Color.WHITE, 13, Vector2(98, 36))
		ob.disabled = GameState.money < price
		ob.pressed.connect(func(): GameState.order_market_bait(i_cap))
		row.add_child(ob)
		_market_bait_box.add_child(row)

func _refresh_home_prep() -> void:
	_home_meta_btn.text = "🌳 영구 업그레이드 (도장 %d)" % GameState.stamps
	_home_unbox_all_btn.visible = GameState.pending_parcels.size() > 0 and GameState.active_rat_choice.is_empty()
	# 1) 도착한 택배 상자 & 쥐 보따리 언박싱
	_clear_children(_home_parcel_box)
	if not GameState.active_rat_choice.is_empty():
		_home_parcel_box.add_child(_lbl("📦 당근 무료나눔 박스! 쥐가 물어온 먹이 2개 중 1개 고르기:", 14, Color("#ffd166")))
		var ch_h := HBoxContainer.new()
		ch_h.add_theme_constant_override("separation", 8)
		for ci in range(GameState.active_rat_choice.size()):
			var bdef: Dictionary = IncData.get_bait(GameState.active_rat_choice[ci])
			var c_cap: int = ci
			var cb := _btn("%s %s (%d칸) 챙기기" % [str(bdef["icon"]), str(bdef["name"]), int(bdef["size"])], Color("#2a9d8f"), Color.WHITE, 14, Vector2(0, 38))
			cb.pressed.connect(func(): GameState.pick_rat_choice(c_cap))
			ch_h.add_child(cb)
		_home_parcel_box.add_child(ch_h)
	elif GameState.pending_parcels.is_empty():
		_home_parcel_box.add_child(_lbl("도착한 미개봉 택배가 없습니다.", 14, Color("#7c8599")))
	else:
		for i in range(GameState.pending_parcels.size()):
			var p: Dictionary = GameState.pending_parcels[i]
			var i_cap: int = i
			var pb := _btn("📦 [%s] 뜯어서 확인하기! — %s" % [str(p["source"]), str(p["label"])], Color("#b07240"), Color.WHITE, 14, Vector2(0, 40))
			pb.pressed.connect(func(): GameState.unbox_parcel(i_cap))
			_home_parcel_box.add_child(pb)

	# 2) 뜯은 장비 — 장착 or 버리기!
	_clear_children(_home_unbox_eq_box)
	if GameState.unboxed_equips.is_empty():
		_home_unbox_eq_box.add_child(_lbl("결정할 새 장비가 없습니다.", 14, Color("#7c8599")))
	else:
		for i in range(GameState.unboxed_equips.size()):
			var eid: String = GameState.unboxed_equips[i]
			var edef: Dictionary = IncData.get_equip(eid)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			var lbl := _lbl("%s %s [%s]\n%s" % [str(edef["icon"]), str(edef["name"]), str(IncData.SLOT_NAMES[str(edef["slot"])]), str(edef["desc"])], 13, Color("#ffd166"))
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(lbl)
			var i_cap: int = i
			var b_eq := _btn("✅ 장착", Color("#2a9d8f"), Color.WHITE, 14, Vector2(76, 40))
			b_eq.pressed.connect(func(): GameState.equip_unboxed(i_cap, 1))
			row.add_child(b_eq)
			var b_del := _btn("🗑️ 버리기", Color("#9b2226"), Color.WHITE, 14, Vector2(82, 40))
			b_del.pressed.connect(func(): GameState.discard_unboxed(i_cap))
			row.add_child(b_del)
			_home_unbox_eq_box.add_child(row)

	# 3) 현재 착용 장비 4부위 표시
	_clear_children(_home_equipped_box)
	for slot_key in ["hat", "top", "bag", "acc1", "acc2"]:
		var eid: String = str(GameState.equipped.get(slot_key, ""))
		var s_name: String = str(IncData.SLOT_NAMES["acc" if slot_key.begins_with("acc") else slot_key])
		if eid == "":
			_home_equipped_box.add_child(_lbl("%s: (비어있음)" % s_name, 14, Color("#768096")))
		else:
			var edef: Dictionary = IncData.get_equip(eid)
			var el := _lbl("%s %s — %s" % [str(edef["icon"]), str(edef["name"]), str(edef["desc"])], 13, Color("#e8eef7"))
			el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_home_equipped_box.add_child(el)

	# 4) 내일 먹이 가방 싸기
	var used_s: int = GameState.get_bag_used_slots()
	var cap_s: int = GameState.get_bag_capacity()
	var ban_txt: String = "  ⚠️ [코스트코 장바구니: 1칸 먹이 불가!]" if GameState.is_size1_banned() else ""
	_home_bag_cap_lbl.text = "🍽️ 내일 먹이 가방 (%d / %d칸)%s — 가방 아이템 클릭 시 빼기" % [used_s, cap_s, ban_txt]

	_clear_children(_home_bag_slots_box)
	if GameState.bag_baits.is_empty():
		_home_bag_slots_box.add_child(_lbl("(가방이 비어있습니다 — 아래 먹이를 클릭해 채워주세요!)", 14, Color("#ff8585")))
	else:
		for i in range(GameState.bag_baits.size()):
			var bdef: Dictionary = IncData.get_bait(GameState.bag_baits[i])
			var sz: int = int(bdef["size"])
			var i_cap: int = i
			var bb := _btn("%s %s [%d칸] ✕" % [str(bdef["icon"]), str(bdef["name"]), sz], Color("#3b5284"), Color.WHITE, 13, Vector2(95 + sz * 26, 38))
			bb.pressed.connect(func(): GameState.unpack_bag_bait(i_cap))
			_home_bag_slots_box.add_child(bb)

	_clear_children(_home_pantry_box)
	if GameState.pantry_baits.is_empty():
		_home_pantry_box.add_child(_lbl("(보관 중인 특화 먹이 없음)", 13, Color("#768096")))
	else:
		for i in range(mini(8, GameState.pantry_baits.size())):
			var bdef: Dictionary = IncData.get_bait(GameState.pantry_baits[i])
			var sz: int = int(bdef["size"])
			var i_cap: int = i
			var pb := _btn("+ %s %s [%d칸]" % [str(bdef["icon"]), str(bdef["name"]), sz], Color("#d97706"), Color.WHITE, 13, Vector2(0, 34))
			pb.disabled = (used_s + sz > cap_s) or (sz == 1 and GameState.is_size1_banned())
			pb.pressed.connect(func(): GameState.pack_pantry_bait(i_cap))
			_home_pantry_box.add_child(pb)

	_clear_children(_home_basic_box)
	if GameState.is_size1_banned():
		var em_b := _btn("+ 🥐 비상 소금빵 [2칸] (코스트코 가방 전용)", Color("#b45309"), Color.WHITE, 13, Vector2(0, 34))
		em_b.disabled = (used_s + 2 > cap_s)
		em_b.pressed.connect(func(): GameState.pack_free_basic_bait("bread_salt"))
		_home_basic_box.add_child(em_b)
	else:
		for bid in ["bread_white", "snack_shrimp", "feed_kibble"]:
			var bdef: Dictionary = IncData.get_bait(bid)
			var b_cap: String = bid
			var fb := _btn("+ %s %s [1칸]" % [str(bdef["icon"]), str(bdef["name"])], Color("#2d6a4f"), Color.WHITE, 13, Vector2(0, 34))
			fb.disabled = (used_s + 1 > cap_s)
			fb.pressed.connect(func(): GameState.pack_free_basic_bait(b_cap))
			_home_basic_box.add_child(fb)

	var can_go: bool = GameState.can_sleep_and_go_park()
	_home_sleep_btn.disabled = not can_go
	if not GameState.pending_parcels.is_empty() or not GameState.active_rat_choice.is_empty():
		_home_hint_lbl.text = "📦 먼저 도착한 택배/보따리를 모두 뜯어주세요!"
	elif not GameState.unboxed_equips.is_empty():
		_home_hint_lbl.text = "🎒 뜯은 장비를 「장착 or 버리기」 결정해 주세요!"
	elif GameState.bag_baits.is_empty():
		_home_hint_lbl.text = "🍽️ 내일 공원에 가져갈 먹이를 최소 1개 이상 넣어주세요!"
	else:
		_home_hint_lbl.text = "✅ 준비 완료! 푹 자고 내일 공원 벤치로 출격하자!"
		_home_hint_lbl.add_theme_color_override("font_color", Color("#80ed99"))

func _refresh_protest() -> void:
	var r: Dictionary = GameState.last_protest_result
	var success: bool = bool(r.get("success", false))
	var target: float = float(r.get("target", 30.0))
	var army: float = float(r.get("army", 0.0))
	var warns: int = int(r.get("warnings", 0))
	var max_w: int = int(r.get("max_warnings", GameState.get_max_police_warnings()))
	var s_gain: int = int(r.get("stamp_gain", 0))
	if success:
		_protest_title_lbl.text = "🎉 %s 돌파 성공!!" % str(r.get("title", "시위"))
		_protest_title_lbl.add_theme_color_override("font_color", Color("#80ed99"))
		_protest_body_lbl.text = "%s\n\n🕊️ 출격 군단: %s 마리  (목표 %s 마리 돌파!)\n💰 시위 성금: +%s  |  🏛️ 민원 도장: +%d개!\n\n집으로 돌아가 장비와 먹이를 정비하고 다음 차수를 준비하자!" % [
			str(r.get("quote", "")), IncData.fmt_num(army), IncData.fmt_num(target), IncData.fmt_won(int(r.get("reward", 0))), s_gain
		]
		_protest_btn.text = "🏠 의기양양하게 집으로 복귀!"
	else:
		_protest_title_lbl.text = "🚨 시위 실패 — 경찰 신고 경고 (%d / %d)!" % [warns, max_w]
		_protest_title_lbl.add_theme_color_override("font_color", Color("#ff595e"))
		var cop_line: String = "👮 \"청년, 비둘기 몰고 구청 앞에 서 있으면 안 돼요… 일단 돌아가세요!\"" if warns < max_w - 1 else (
			"👮 \"또 당신이야?! 다음엔 진짜 수갑 찹니다!! 마지막 경고입니다!\"" if warns == max_w - 1 else
			"🚓 \"경고 %d회 누적!! 마포경찰서로 동행하시죠!\"" % max_w
		)
		_protest_body_lbl.text = "%s\n\n🕊️ 출격 군단: %s 마리  /  목표 %s 마리 (부족!)\n%s" % [
			cop_line, IncData.fmt_num(army), IncData.fmt_num(target),
			"집으로 돌아가 재정비한 뒤 현재 차수 1일차부터 다시 도전하자!" if warns < max_w else "경찰 신고 누적으로 이번 도전이 종료됩니다…"
		]
		_protest_btn.text = "😮‍💨 집으로 복귀해 재도전 준비" if warns < max_w else "🚓 경찰서로 연행되기…"

func _refresh_event() -> void:
	var ev: Dictionary = GameState.current_event
	_event_title_lbl.text = "%s %s" % [str(ev.get("icon", "🎲")), str(ev.get("title", "돌발 이벤트"))]
	_event_desc_lbl.text = str(ev.get("desc", ""))
	_event_btn_a.text = str(ev.get("opt_a_label", "선택 A"))
	_event_btn_b.text = str(ev.get("opt_b_label", "선택 B"))
	var need_cash: bool = (str(ev.get("id", "")) == "rider_bag" and GameState.money < 2500)
	_event_btn_a.disabled = need_cash

func _refresh_end_screen() -> void:
	if GameState.phase == GameState.Phase.VICTORY:
		_end_title_lbl.text = "🏆 1억 마리 달성!! 《구구구청(區)》 취임!!"
		_end_title_lbl.add_theme_color_override("font_color", Color("#ffd166"))
		_end_body_lbl.text = "마포구 하늘을 뒤덮은 %s 마리 도심 생물 군단과 함께\n47연속 서류 탈락 쉬었음 청년 김구구가 마포구청을 정복했습니다!!\n\n📅 총 소요일: %d일  |  📖 도감: %d/18종\n🏛️ 보유 민원 도장: %d개 (이번 판 +%d개!)" % [
			IncData.fmt_num(GameState.get_total_army()), GameState.total_day, GameState.discovered.size(), GameState.stamps, GameState.run_earned_stamps
		]
	else:
		_end_title_lbl.text = "🚓 경찰 신고 누적 — 구구단 해산!"
		_end_title_lbl.add_theme_color_override("font_color", Color("#ff595e"))
		_end_body_lbl.text = "아쉽게도 %s에서 경찰 경고가 누적되어 연행되었습니다…\n\n🕊️ 최종 군단: %s 마리  |  📅 생존: %d일  |  📖 도감: %d/18종\n🏛️ 보유 민원 도장: %d개 (이번 판 +%d개! 영구 업그레이드로 더 강하게 시작하세요!)" % [
			str(GameState.get_deadline_def()["title"]),
			IncData.fmt_num(GameState.get_total_army()), GameState.total_day, GameState.discovered.size(), GameState.stamps, GameState.run_earned_stamps
		]
