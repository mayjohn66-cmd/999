extends CanvasLayer
class_name IncHUD

## ============================================================================
## 🎛️ 1인칭 로그라이트 클로버핏 HUD + 보스 방해 배너 + 🌳 영구 메타 스킬트리 + 📖 42종 도감
## ============================================================================

signal protest_march_requested()
signal shake_requested(amount: float)

var _root: Control
var _hud_layer: Control
var _title_overlay: ColorRect
var _settings_overlay: ColorRect
var _settings_mute_btn: Button
var _settings_fs_btn: Button
var _cinematic_fade: ColorRect
var _cinematic_sub_card: PanelContainer
var _cinematic_sub_lbl: Label
var _phone_sms_card: PanelContainer
var _cut_portrait_rect: TextureRect
var _fever_border: Panel

# 상단 좌측 (단계별 순차 공개!)
var _pigeon_lbl: Label
var _feather_lbl: Label
var _stamp_lbl: Label
var _fever_row: HBoxContainer
var _fever_bar: ProgressBar
var _fever_lbl: Label
var _equip_section: VBoxContainer
var _equip_slot_row: HBoxContainer
var _equip_slot_cards: Dictionary = {}
var _synergy_row: HBoxContainer

# 상단 중앙 (8구역 진행 + 구청장 보스 방해 규칙 배너!)
var _round_title_lbl: Label
var _round_day_lbl: Label
var _round_bar: ProgressBar
var _round_prog_lbl: Label
var _early_protest_btn: Button
var _boss_rule_lbl: Label

# 상단 우측
var _codex_btn: Button
var _meta_btn: Button
var _mute_btn: Button
var _news_bar: PanelContainer
var _news_lbl: Label
var _guide_pill_card: PanelContainer
var _guide_pill_lbl: Label

# 하단 중앙 (남은 빵 + 클로버핏 연쇄 정산 리본)
var _bread_icons_lbl: Label
var _throws_hint_lbl: Label
var _combo_pill_lbl: Label
var _cascade_box: PanelContainer
var _cascade_chips_row: HBoxContainer
var _cascade_total_lbl: Label

# 연쇄 정산 재생기
var _cascade_active: bool = false
var _cascade_steps: Array = []
var _cascade_idx: int = 0
var _cascade_timer: float = 0.0
var _cascade_final_pigeons: float = 0.0
var _cascade_final_feathers: float = 0.0
var _cascade_hold_timer: float = 0.0

# 🌙 저녁 상점 모달
var _shop_overlay: ColorRect
var _shop_summary_lbl: Label
var _shop_reroll_btn: Button
var _shop_acc_unlock_btn: Button
var _shop_equip_box: VBoxContainer
var _shop_upg_box: VBoxContainer
var _shop_next_day_btn: Button

# 🪧 마포구청 D-Day 시위 결산 모달
var _protest_overlay: ColorRect
var _protest_title_lbl: Label
var _protest_body_lbl: Label
var _protest_stats_lbl: Label
var _protest_action_btn: Button
var _protest_result_lbl: Label
var _protest_close_btn: Button
var _last_protest_won: bool = true

# 🌳 영구 메타 스킬트리 & 런 결산 허브 모달
var _meta_overlay: ColorRect
var _meta_header_lbl: Label
var _meta_summary_lbl: Label
var _meta_grid: GridContainer
var _meta_start_btn: Button
var _meta_close_btn: Button

# 📖 42종 장비 도감 모달
var _codex_overlay: ColorRect
var _codex_header_lbl: Label
var _codex_grid: GridContainer

# 🎁 무료 3택1 장비 상자 모달
var _loot_overlay: ColorRect
var _loot_cards_row: HBoxContainer
var _pending_loot_choices: Array = []

# 🎬 코믹 컷신 대화창
var _cutscene_overlay: ColorRect
var _cut_speaker_lbl: Label
var _cut_text_lbl: Label
var _cut_lines: Array = []
var _cut_idx: int = 0
var _pending_cutscene_id: String = ""

var _toast_lbl: Label
var _toast_timer: float = 0.0

func _ready() -> void:
	layer = 10
	_build_ui()
	_connect_signals()
	_refresh_all()

func is_modal_blocking() -> bool:
	return (
		(_title_overlay != null and _title_overlay.visible)
		or (_settings_overlay != null and _settings_overlay.visible)
		or _shop_overlay.visible
		or _protest_overlay.visible
		or _meta_overlay.visible
		or _codex_overlay.visible
		or _loot_overlay.visible
		or _cutscene_overlay.visible
	)

func _connect_signals() -> void:
	GameState.state_changed.connect(_refresh_all)
	GameState.equipment_changed.connect(_rebuild_equip_strip)
	GameState.phase_changed.connect(_on_phase_changed)
	GameState.fever_changed.connect(_on_fever_changed)
	GameState.news_changed.connect(_on_news_changed)
	GameState.cutscene_requested.connect(_open_cutscene)
	GameState.loot_box_offered.connect(_open_loot_box)
	GameState.throw_cascade_ready.connect(_start_cascade_playback)
	GameState.protest_resolved.connect(_on_protest_resolved)
	GameState.meta_changed.connect(_refresh_meta_modal)
	GameState.feature_unlocked.connect(_on_feature_unlocked)
	GameState.title_pickup_started.connect(_on_title_pickup_started)
	GameState.title_dismissed.connect(_on_title_dismissed)
	GameState.intro_throw_completed.connect(_on_intro_throw_completed)

func _on_intro_throw_completed() -> void:
	_sync_progressive_visibility()
	show_toast("🧑 \"어...? 빵 한 조각에 비둘기가 우르르?! ...1억 마리 모으면 마포구청 접수 각인데?!\"")

func _on_feature_unlocked(_key: String, toast_msg: String) -> void:
	_sync_progressive_visibility()
	if toast_msg != "":
		show_toast(toast_msg)

func _on_title_pickup_started() -> void:
	if _title_overlay != null:
		_title_overlay.visible = false
	_sync_progressive_visibility()

func _on_title_dismissed() -> void:
	if _title_overlay != null:
		_title_overlay.visible = false
	_sync_progressive_visibility()
	if not _cutscene_overlay.visible:
		_on_phase_changed(GameState.phase)

## ============================================================================
## UI 레이아웃 구성
## ============================================================================
func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = ToonFactory.get_kr_font()
	_root.theme = th
	add_child(_root)

	# 0. 피버 타임 황금 외곽선 + 인게임 HUD 컨테이너 (타이틀/컷신 중 깔끔히 숨김!)
	_hud_layer = Control.new()
	_hud_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud_layer)

	_fever_border = Panel.new()
	_fever_border.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fever_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fever_border.visible = false
	var fb_sb := StyleBoxFlat.new()
	fb_sb.bg_color = Color(0, 0, 0, 0)
	fb_sb.border_color = Color("#ffbe0b")
	fb_sb.set_border_width_all(8)
	_fever_border.add_theme_stylebox_override("panel", fb_sb)
	_hud_layer.add_child(_fever_border)

	# 1. 상단 좌측: 자원 + 민원 도장 + 피버 + 장착 장비 스트립 (단계별 순차 공개!)
	var tl_panel := _make_card(Color(0.08, 0.10, 0.15, 0.85), Color("#4cc9f0"))
	tl_panel.position = Vector2(12, 12)
	tl_panel.custom_minimum_size = Vector2(210, 10)
	_hud_layer.add_child(tl_panel)

	var tl_vb := VBoxContainer.new()
	tl_vb.add_theme_constant_override("separation", 4)
	tl_panel.add_child(tl_vb)

	var res_hb := HBoxContainer.new()
	res_hb.add_theme_constant_override("separation", 12)
	tl_vb.add_child(res_hb)
	_pigeon_lbl = _make_lbl("🕊️ 5", 20, Color("#ffd166"))
	_feather_lbl = _make_lbl("🪶 30", 16, Color("#80ed99"))
	_stamp_lbl = _make_lbl("🏛️ 0도장", 14, Color("#c77dff"))
	res_hb.add_child(_pigeon_lbl)
	res_hb.add_child(_feather_lbl)
	res_hb.add_child(_stamp_lbl)

	_fever_row = HBoxContainer.new()
	_fever_row.add_theme_constant_override("separation", 8)
	tl_vb.add_child(_fever_row)
	_fever_lbl = _make_lbl("🔥 피버 0%", 12, Color("#ff8fa3"))
	_fever_lbl.custom_minimum_size = Vector2(106, 0)
	_fever_row.add_child(_fever_lbl)
	_fever_bar = ProgressBar.new()
	_fever_bar.max_value = 100.0
	_fever_bar.show_percentage = false
	_fever_bar.custom_minimum_size = Vector2(215, 13)
	_style_bar(_fever_bar, Color("#ff595e"))
	_fever_row.add_child(_fever_bar)

	_equip_section = VBoxContainer.new()
	_equip_section.add_theme_constant_override("separation", 4)
	tl_vb.add_child(_equip_section)
	_equip_section.add_child(_make_lbl("🎒 장착 장비 (좌→우 순차 발동 · 클릭 시 버리기)", 11, Color("#b8c4d9")))
	_equip_slot_row = HBoxContainer.new()
	_equip_slot_row.add_theme_constant_override("separation", 5)
	_equip_section.add_child(_equip_slot_row)
	_synergy_row = HBoxContainer.new()
	_synergy_row.add_theme_constant_override("separation", 6)
	_equip_section.add_child(_synergy_row)

	# 2. 상단 중앙: 8구역 진행 헤더 + 🏛️ 구청장 보스 방해 규칙 배너!
	var tc_panel := _make_card(Color(0.08, 0.10, 0.15, 0.88), Color("#ffd166"))
	tc_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tc_panel.offset_left = -235
	tc_panel.offset_right = 235
	tc_panel.offset_top = 12
	_hud_layer.add_child(tc_panel)

	var tc_vb := VBoxContainer.new()
	tc_vb.add_theme_constant_override("separation", 4)
	tc_panel.add_child(tc_vb)

	var tc_top := HBoxContainer.new()
	tc_vb.add_child(tc_top)
	_round_title_lbl = _make_lbl("#1런 · 1구역 연트럴파크", 14, Color("#ffd166"))
	_round_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_round_day_lbl = _make_lbl("📅 1/3일 (D-2)", 14, Color("#4cc9f0"))
	tc_top.add_child(_round_title_lbl)
	tc_top.add_child(_round_day_lbl)

	_round_bar = ProgressBar.new()
	_round_bar.max_value = 100.0
	_round_bar.show_percentage = false
	_round_bar.custom_minimum_size = Vector2(430, 15)
	_style_bar(_round_bar, Color("#2ec4b6"))
	tc_vb.add_child(_round_bar)

	var tc_bot := HBoxContainer.new()
	tc_vb.add_child(tc_bot)
	_round_prog_lbl = _make_lbl("목표: 5 / 150 마리", 12, Color("#e9eef7"))
	_round_prog_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tc_bot.add_child(_round_prog_lbl)

	_early_protest_btn = _make_btn("🪧 목표 달성! 지금 시위 출격!", Color("#2ec4b6"))
	_early_protest_btn.visible = false
	_early_protest_btn.pressed.connect(_open_protest_modal)
	tc_bot.add_child(_early_protest_btn)

	_boss_rule_lbl = _make_lbl("📋 계도 기간 (방해 없음)", 12, Color("#ff8fa3"))
	_boss_rule_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tc_vb.add_child(_boss_rule_lbl)

	# 3. 상단 우측: 📖 도감 / 🌳 메타트리 / 🔊 소리
	var tr_hb := HBoxContainer.new()
	tr_hb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_hb.offset_left = -335
	tr_hb.offset_right = -12
	tr_hb.offset_top = 12
	tr_hb.alignment = BoxContainer.ALIGNMENT_END
	tr_hb.add_theme_constant_override("separation", 6)
	_hud_layer.add_child(tr_hb)

	_codex_btn = _make_btn("📖 도감 0/42", Color("#7b2cbf"))
	_codex_btn.pressed.connect(_open_codex_modal)
	tr_hb.add_child(_codex_btn)

	_meta_btn = _make_btn("🌳 메타트리", Color("#2a9d8f"))
	_meta_btn.pressed.connect(func() -> void:
		_open_meta_modal(false)
	)
	tr_hb.add_child(_meta_btn)

	_mute_btn = _make_btn("🔊 소리", Color("#3a506b"))
	_mute_btn.pressed.connect(_on_toggle_mute)
	tr_hb.add_child(_mute_btn)

	# 4. 하단 중앙: 클로버핏 연쇄 정산 리본 + 초반 1줄 가이드 + 남은 빵 바
	var bc_vb := VBoxContainer.new()
	bc_vb.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bc_vb.offset_left = -380
	bc_vb.offset_right = 380
	bc_vb.offset_top = -220
	bc_vb.offset_bottom = -34
	bc_vb.alignment = BoxContainer.ALIGNMENT_END
	bc_vb.add_theme_constant_override("separation", 8)
	bc_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(bc_vb)

	_guide_pill_card = _make_card(Color(0.08, 0.14, 0.22, 0.92), Color("#4cc9f0"))
	bc_vb.add_child(_guide_pill_card)
	_guide_pill_lbl = _make_lbl("👆 잔디밭의 [🍗 닭둘기]나 [🦅 까치]를 클릭해서 첫 빵을 던져보세요!", 14, Color("#80ed99"))
	_guide_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_guide_pill_card.add_child(_guide_pill_lbl)

	_cascade_box = _make_card(Color(0.06, 0.08, 0.14, 0.94), Color("#ffd166"))
	_cascade_box.visible = false
	bc_vb.add_child(_cascade_box)

	var cas_vb := VBoxContainer.new()
	cas_vb.add_theme_constant_override("separation", 4)
	_cascade_box.add_child(cas_vb)
	_cascade_chips_row = HBoxContainer.new()
	_cascade_chips_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cascade_chips_row.add_theme_constant_override("separation", 6)
	cas_vb.add_child(_cascade_chips_row)
	_cascade_total_lbl = _make_lbl("+0 마리 합류!!", 21, Color("#ffd166"))
	_cascade_total_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cas_vb.add_child(_cascade_total_lbl)

	var throw_panel := _make_card(Color(0.08, 0.10, 0.15, 0.86), Color("#f4a261"))
	bc_vb.add_child(throw_panel)
	var th_hb := HBoxContainer.new()
	th_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	th_hb.add_theme_constant_override("separation", 12)
	throw_panel.add_child(th_hb)

	_bread_icons_lbl = _make_lbl("🥐 🥐 🥐 🥐 🥐", 22, Color("#ffd166"))
	_throws_hint_lbl = _make_lbl("남은 빵 5/5 · 명당 클릭 투척!", 14, Color("#ffffff"))
	_combo_pill_lbl = _make_lbl("⚡ 0콤보", 13, Color("#c77dff"))
	th_hb.add_child(_bread_icons_lbl)
	th_hb.add_child(_throws_hint_lbl)
	th_hb.add_child(_combo_pill_lbl)

	# 5. 최하단 슬림 뉴스 속보 바
	_news_bar = PanelContainer.new()
	_news_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_news_bar.offset_top = -28
	var n_sb := StyleBoxFlat.new()
	n_sb.bg_color = Color(0.05, 0.06, 0.10, 0.88)
	_news_bar.add_theme_stylebox_override("panel", n_sb)
	_hud_layer.add_child(_news_bar)
	_news_lbl = _make_lbl("📰 [속보] 쉬었음 청년 김구구, 마포구 8구역 1억 비둘기 시위 선언!", 13, Color("#ffd166"))
	_news_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_news_bar.add_child(_news_lbl)

	# 6. 토스트 알림
	_toast_lbl = _make_lbl("", 17, Color("#ffd166"))
	_toast_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_lbl.offset_left = -310
	_toast_lbl.offset_right = 310
	_toast_lbl.offset_top = 132
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.visible = false
	_root.add_child(_toast_lbl)

	# 7. 모달 7종 + 관찰 카메라 타이틀 오버레이!
	_build_evening_shop_modal()
	_build_protest_modal()
	_build_meta_modal()
	_build_codex_modal()
	_build_loot_modal()
	_build_cutscene_modal()
	_build_title_overlay()
	_build_settings_modal()

	# 시네마틱 주머니 페이드 오버레이 + 1인칭 자막 카드
	_cinematic_fade = ColorRect.new()
	_cinematic_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinematic_fade.color = Color(0.03, 0.03, 0.05, 0.0)
	_cinematic_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinematic_fade.visible = false
	_root.add_child(_cinematic_fade)

	_cinematic_sub_card = _make_card(Color(0.06, 0.08, 0.12, 0.88), Color("#ffd166"))
	_cinematic_sub_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_cinematic_sub_card.offset_left = -260
	_cinematic_sub_card.offset_right = 260
	_cinematic_sub_card.offset_top = -96
	_cinematic_sub_card.offset_bottom = -42
	_cinematic_sub_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinematic_sub_card.visible = false
	_root.add_child(_cinematic_sub_card)
	_cinematic_sub_lbl = _make_lbl("", 17, Color("#ffffff"))
	_cinematic_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cinematic_sub_card.add_child(_cinematic_sub_lbl)

	# 📱 47연속 서류 탈락 문자 스마트폰 화면 (오프닝 한탄 연출용!)
	_build_rejection_phone_ui()

	_rebuild_equip_strip()
	_sync_progressive_visibility()

func _build_rejection_phone_ui() -> void:
	_phone_sms_card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#161922")
	sb.border_color = Color("#3d4455")
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(26)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 18
	_phone_sms_card.add_theme_stylebox_override("panel", sb)
	_phone_sms_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_phone_sms_card.offset_left = -175
	_phone_sms_card.offset_right = 175
	_phone_sms_card.offset_top = 60
	_phone_sms_card.offset_bottom = 420
	_phone_sms_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_sms_card.visible = false
	_root.add_child(_phone_sms_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_phone_sms_card.add_child(vb)

	# 상단 상태바
	var status_lbl := _make_lbl("오후 2:14          📶 LTE   🔋 14%", 12, Color("#9aa5b8"))
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(status_lbl)

	# 문자 알림 박스
	var msg_card := _make_card(Color("#242938"), Color("#ff595e"))
	vb.add_child(msg_card)
	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 6)
	msg_card.add_child(mvb)

	mvb.add_child(_make_lbl("📩 (주)마포테크 채용팀  ·  방금 전", 13, Color("#ff8fa3")))
	mvb.add_child(_make_lbl("[서류전형 결과 안내]", 16, Color("#ffd166")))
	var body := _make_lbl("안녕하세요, 김구구님.\n귀하의 뛰어난 역량에도 불구하고\n아쉽게도 이번 채용에서는\n함께하기 어렵게 되었습니다...", 13, Color("#e9eef7"))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mvb.add_child(body)

	var fail_pill := _make_card(Color(0.32, 0.08, 0.12, 0.95), Color("#ff595e"))
	vb.add_child(fail_pill)
	var fp_lbl := _make_lbl("❌ 누적 서류 탈락: 47회 연속", 14, Color("#ff8fa3"))
	fp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fail_pill.add_child(fp_lbl)

func set_rejection_phone(progress: float) -> void:
	if _phone_sms_card == null:
		return
	var p: float = clampf(progress, 0.0, 1.0)
	_phone_sms_card.visible = p > 0.01
	# 아래(화면 밖)에서 화면 하단 중앙으로 부드럽게 올라오는 슬라이드!
	var top_y: float = lerpf(80.0, -455.0, p)
	_phone_sms_card.offset_top = top_y
	_phone_sms_card.offset_bottom = top_y + 340.0

func set_cinematic_fade(alpha: float) -> void:
	if _cinematic_fade == null:
		return
	var a: float = clampf(alpha, 0.0, 1.0)
	_cinematic_fade.visible = a > 0.005
	_cinematic_fade.color = Color(0.03, 0.03, 0.05, a)

func set_cinematic_subtitle(txt: String) -> void:
	if _cinematic_sub_card == null:
		return
	_cinematic_sub_card.visible = txt != ""
	_cinematic_sub_lbl.text = txt

## ============================================================================
## 🎬 공원 바닥 관찰 카메라(떨어진 스마트폰) 타이틀 오버레이!
## - 좌상단 REC + 타이틀 로고 / 우측 하단 4종 메뉴 (시작하기·이어하기·설정·종료)!
## - 중앙 마포구청 스카이라인과 비둘기 통행 구역은 100% 개방!
## ============================================================================
func _build_title_overlay() -> void:
	_title_overlay = ColorRect.new()
	_title_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	_title_overlay.visible = GameState.title_active
	_root.add_child(_title_overlay)

	# 좌상단: 깔끔한 타이틀 로고 (떨어진 빵 시점의 전경과 비둘기 통행 구역 100% 개방!)
	var tl_vb := VBoxContainer.new()
	tl_vb.position = Vector2(24, 22)
	tl_vb.add_theme_constant_override("separation", 8)
	_title_overlay.add_child(tl_vb)

	var title_box := _make_card(Color(0.06, 0.08, 0.14, 0.76), Color("#ffd166"))
	tl_vb.add_child(title_box)

	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 4)
	title_box.add_child(tvb)

	var big_title := _make_lbl("🕊️ 구구단", 42, Color("#ffd166"))
	tvb.add_child(big_title)
	var sub_title := _make_lbl("쉬었음 청년의 비둘기 1억 마리 구청 시위 정복기", 14, Color("#ffffff"))
	tvb.add_child(sub_title)

	# 우측 하단: 클래식 4버튼 세로 메뉴 (시작하기 / 이어하기 / 설정 / 종료)
	var menu_card := _make_card(Color(0.06, 0.08, 0.14, 0.84), Color("#4cc9f0"))
	menu_card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	menu_card.offset_left = -280
	menu_card.offset_right = -26
	menu_card.offset_top = -262
	menu_card.offset_bottom = -26
	_title_overlay.add_child(menu_card)

	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 9)
	menu_card.add_child(mvb)

	var btn_start := _make_btn("▶  시작하기 (새 게임)", Color("#2ec4b6"))
	btn_start.add_theme_font_size_override("font_size", 16)
	btn_start.custom_minimum_size = Vector2(230, 46)
	btn_start.pressed.connect(func() -> void:
		_title_overlay.visible = false
		if GameState.has_saved_progress:
			GameState.reset_all_save(true)
		else:
			GameState.begin_title_pickup(true)
		_sync_progressive_visibility()
	)
	mvb.add_child(btn_start)

	var cont_txt: String = "📱  이어하기"
	if GameState.has_saved_progress:
		cont_txt = "📱  이어하기 (#%d런 · %d구역)" % [GameState.run_number, GameState.current_stage + 1]
	var btn_cont := _make_btn(cont_txt, Color("#3a86ff"))
	btn_cont.add_theme_font_size_override("font_size", 15)
	btn_cont.custom_minimum_size = Vector2(230, 44)
	btn_cont.disabled = not GameState.has_saved_progress
	btn_cont.pressed.connect(func() -> void:
		GameState.begin_title_pickup()
	)
	mvb.add_child(btn_cont)

	var btn_settings := _make_btn("⚙️  설정", Color("#4a5568"))
	btn_settings.add_theme_font_size_override("font_size", 15)
	btn_settings.custom_minimum_size = Vector2(230, 42)
	btn_settings.pressed.connect(_open_settings_modal)
	mvb.add_child(btn_settings)

	var btn_quit := _make_btn("🚪  종료", Color("#9b2226"))
	btn_quit.add_theme_font_size_override("font_size", 15)
	btn_quit.custom_minimum_size = Vector2(230, 42)
	btn_quit.pressed.connect(func() -> void:
		Sfx.play_ui_click()
		get_tree().quit()
	)
	mvb.add_child(btn_quit)

## ============================================================================
## ⚙️ 설정 모달 (소리 / 화면 모드 / 세이브 초기화)
## ============================================================================
func _build_settings_modal() -> void:
	_settings_overlay = ColorRect.new()
	_settings_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.color = Color(0.03, 0.04, 0.08, 0.72)
	_settings_overlay.visible = false
	_root.add_child(_settings_overlay)

	var card := _make_card(Color(0.08, 0.10, 0.17, 0.98), Color("#4cc9f0"))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -240
	card.offset_right = 240
	card.offset_top = -170
	card.offset_bottom = 170
	_settings_overlay.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var head := _make_lbl("⚙️ 게임 설정", 22, Color("#ffd166"))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(head)

	_settings_mute_btn = _make_btn("🔊 소리: 켜짐 (BGM + 효과음)", Color("#2a9d8f"))
	_settings_mute_btn.custom_minimum_size = Vector2(0, 44)
	_settings_mute_btn.pressed.connect(func() -> void:
		_on_toggle_mute()
		_refresh_settings_buttons()
	)
	vb.add_child(_settings_mute_btn)

	_settings_fs_btn = _make_btn("🖥️ 화면 모드: 창 모드", Color("#3a86ff"))
	_settings_fs_btn.custom_minimum_size = Vector2(0, 44)
	_settings_fs_btn.pressed.connect(func() -> void:
		Sfx.play_ui_click()
		var cur_mode: int = DisplayServer.window_get_mode()
		if cur_mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_refresh_settings_buttons()
	)
	vb.add_child(_settings_fs_btn)

	var wipe_b := _make_btn("🗑️ 저장 데이터 전체 초기화", Color("#9b2226"))
	wipe_b.custom_minimum_size = Vector2(0, 42)
	wipe_b.pressed.connect(func() -> void:
		_settings_overlay.visible = false
		_title_overlay.visible = false
		GameState.reset_all_save(true)
		show_toast("🗑️ 저장 데이터를 초기화하고 새로 시작합니다!")
	)
	vb.add_child(wipe_b)

	var close_b := _make_btn("✖ 닫기", Color("#495057"))
	close_b.custom_minimum_size = Vector2(0, 42)
	close_b.pressed.connect(func() -> void:
		Sfx.play_ui_click()
		_settings_overlay.visible = false
	)
	vb.add_child(close_b)

func _open_settings_modal() -> void:
	Sfx.play_ui_click()
	_refresh_settings_buttons()
	_settings_overlay.visible = true

func _refresh_settings_buttons() -> void:
	if _settings_mute_btn != null:
		_settings_mute_btn.text = "🔇 소리: 꺼짐 (음소거)" if Sfx.muted else "🔊 소리: 켜짐 (BGM + 효과음)"
	if _settings_fs_btn != null:
		var is_fs: bool = (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
		_settings_fs_btn.text = "🖥️ 화면 모드: 전체 화면" if is_fs else "🖥️ 화면 모드: 창 모드"

## ============================================================================
## 🌙 저녁 당근마켓 상점 & 빵 진화 모달
## ============================================================================
func _build_evening_shop_modal() -> void:
	_shop_overlay = ColorRect.new()
	_shop_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shop_overlay.color = Color(0.04, 0.04, 0.10, 0.74)
	_shop_overlay.visible = false
	_root.add_child(_shop_overlay)

	var card := _make_card(Color(0.09, 0.11, 0.18, 0.97), Color("#ffd166"))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -490
	card.offset_right = 490
	card.offset_top = -305
	card.offset_bottom = 305
	_shop_overlay.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	_shop_summary_lbl = _make_lbl("🌙 저녁 당근마켓 & 빵 강화 상점", 20, Color("#ffd166"))
	_shop_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_shop_summary_lbl)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	vb.add_child(cols)

	# 좌측: 당근마켓 장비 (스크롤 지원 — 3~5칸)
	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 7)
	cols.add_child(left_vb)

	var eq_head := HBoxContainer.new()
	eq_head.add_theme_constant_override("separation", 6)
	left_vb.add_child(eq_head)
	var eq_t := _make_lbl("📱 당근마켓 장비 42종 풀 (즉시 장착 · 환급 불가!)", 14, Color("#4cc9f0"))
	eq_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eq_head.add_child(eq_t)

	_shop_reroll_btn = _make_btn("🎲 리롤", Color("#f4a261"))
	_shop_reroll_btn.pressed.connect(func() -> void:
		if not GameState.roll_shop_offers(true):
			show_toast("🪶 깃털이 부족합니다!")
		else:
			_refresh_shop_modal()
	)
	eq_head.add_child(_shop_reroll_btn)

	_shop_acc_unlock_btn = _make_btn("💍 소지품 +1칸", Color("#9b5de5"))
	_shop_acc_unlock_btn.pressed.connect(func() -> void:
		if not GameState.buy_acc_slot():
			show_toast("🪶 깃털이 부족하거나 최대치입니다!")
		else:
			_refresh_shop_modal()
	)
	left_vb.add_child(_shop_acc_unlock_btn)

	var eq_scroll := ScrollContainer.new()
	eq_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_child(eq_scroll)

	_shop_equip_box = VBoxContainer.new()
	_shop_equip_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_equip_box.add_theme_constant_override("separation", 7)
	eq_scroll.add_child(_shop_equip_box)

	# 우측: 빵 진화 + 업그레이드
	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 7)
	cols.add_child(right_vb)
	right_vb.add_child(_make_lbl("🥐 빵 7단계 진화 & 구구단 강화", 14, Color("#80ed99")))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_child(scroll)

	_shop_upg_box = VBoxContainer.new()
	_shop_upg_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_upg_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_shop_upg_box)

	_shop_next_day_btn = _make_btn("☀️ 다음 날로 출발!", Color("#2ec4b6"))
	_shop_next_day_btn.custom_minimum_size = Vector2(0, 44)
	_shop_next_day_btn.pressed.connect(func() -> void:
		_shop_overlay.visible = false
		GameState.start_next_day()
	)
	vb.add_child(_shop_next_day_btn)

func _refresh_shop_modal() -> void:
	var pm: float = GameState.get_price_multiplier()
	var price_note: String = ""
	if GameState.get_boss_rule() == "inflation":
		price_note = "  [💸 홍대 물가폭등 +35%!]"
	_shop_summary_lbl.text = "🌙 %d일차 종료! 오늘 +%s마리 · 보유 깃털: %s🪶%s" % [
		GameState.current_day,
		IncData.format_korean(GameState.day_pigeons_gained),
		IncData.format_korean(GameState.feathers),
		price_note,
	]
	_shop_reroll_btn.text = "🎲 리롤 (%s🪶)" % IncData.format_korean(GameState.get_reroll_cost())
	var acc_c: float = GameState.get_next_acc_unlock_cost()
	if acc_c < 0.0:
		_shop_acc_unlock_btn.visible = false
	else:
		_shop_acc_unlock_btn.visible = true
		_shop_acc_unlock_btn.text = "💍 소지품 슬롯 확장 (%d→%d칸) · %s🪶" % [
			GameState.acc_slots_unlocked, GameState.acc_slots_unlocked + 1, IncData.format_korean(acc_c)
		]
		_shop_acc_unlock_btn.disabled = GameState.feathers < acc_c

	for c in _shop_equip_box.get_children():
		c.queue_free()
	for i in range(GameState.shop_offers.size()):
		var iid: String = GameState.shop_offers[i]
		if iid == "":
			var sold := _make_card(Color(0.14, 0.16, 0.22, 0.65), Color("#495057"))
			sold.add_child(_make_lbl("✅ 장착 완료! (리롤로 새 매물 찾기)", 12, Color("#adb5bd")))
			_shop_equip_box.add_child(sold)
			continue
		var item: Dictionary = IncData.get_equip_item(iid)
		var slot_meta: Dictionary = IncData.EQUIP_SLOT_META[str(item["slot"])]
		var is_cursed: bool = bool(item.get("cursed", false))
		var is_new: bool = not GameState.discovered_items.has(iid)
		var border_col: Color = Color("#c77dff") if is_cursed else (Color("#ffd166") if str(item["rarity"]) == "전설" else slot_meta["color"])
		var bg_col: Color = Color(0.18, 0.09, 0.22, 0.96) if is_cursed else Color(0.13, 0.16, 0.24, 0.95)
		var card := _make_card(bg_col, border_col)
		_shop_equip_box.add_child(card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		card.add_child(hb)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info_vb)

		var tag_names: Array[String] = []
		var tags: Array = item["tags"]
		for t in tags:
			tag_names.append(str(IncData.SYNERGY_TAGS[str(t)]["name"]))
		var new_badge: String = " 🆕도감+5🏛️" if is_new else ""
		var title_s: String = "%s %s [%s · %s]%s" % [str(item["icon"]), str(item["name"]), str(slot_meta["short"]), str(item["rarity"]), new_badge]
		info_vb.add_child(_make_lbl(title_s, 13, Color("#ffd166") if is_new else Color("#ffffff")))
		info_vb.add_child(_make_lbl(str(item["desc"]), 11, Color("#f8d7da") if is_cursed else Color("#ffd166")))
		info_vb.add_child(_make_lbl("시너지: " + "  ".join(tag_names), 11, Color("#80ed99")))

		var cost: float = round(float(item["cost"]) * pm)
		var buy_b := _make_btn("장착\n%s🪶" % IncData.format_korean(cost), Color("#9b5de5") if is_cursed else Color("#2ec4b6"))
		buy_b.disabled = GameState.feathers < cost
		var idx_copy: int = i
		buy_b.pressed.connect(func() -> void:
			if GameState.buy_shop_equip(idx_copy):
				_refresh_shop_modal()
		)
		hb.add_child(buy_b)

	for c in _shop_upg_box.get_children():
		c.queue_free()

	var next_t: int = GameState.bread_tier + 1
	if next_t < IncData.BREAD_TIERS.size():
		var td: Dictionary = IncData.BREAD_TIERS[next_t]
		var b_card := _make_card(Color(0.18, 0.14, 0.10, 0.95), Color("#ffd166"))
		_shop_upg_box.add_child(b_card)
		var bhb := HBoxContainer.new()
		b_card.add_child(bhb)
		var bvb := VBoxContainer.new()
		bvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bvb.add_child(_make_lbl("🥖 빵 진화 → %s" % str(td["name"]), 13, Color("#ffd166")))
		bvb.add_child(_make_lbl("기본 합류 %s마리 · 깃털 ×%.1f!" % [IncData.format_korean(float(td["base_pigeons"])), float(td["feather_mult"])], 11, Color("#ffffff")))
		bhb.add_child(bvb)
		var bc: float = round(float(td["cost"]) * pm)
		var bb := _make_btn("진화\n%s🪶" % IncData.format_korean(bc), Color("#f4a261"))
		bb.disabled = GameState.feathers < bc
		bb.pressed.connect(func() -> void:
			if GameState.buy_bread_tier():
				_refresh_shop_modal()
		)
		bhb.add_child(bb)

	for upg in IncData.SHOP_UPGRADES:
		var uid: String = str(upg["id"])
		var lv: int = int(GameState.upgrade_levels.get(uid, 0))
		var max_lv: int = int(upg["max_level"])
		var u_card := _make_card(Color(0.12, 0.15, 0.22, 0.95), Color("#4cc9f0"))
		_shop_upg_box.add_child(u_card)
		var uhb := HBoxContainer.new()
		u_card.add_child(uhb)
		var uvb := VBoxContainer.new()
		uvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		uvb.add_child(_make_lbl("%s %s (Lv.%d/%d)" % [str(upg["icon"]), str(upg["name"]), lv, max_lv], 13, Color("#ffffff")))
		uvb.add_child(_make_lbl(str(upg["desc"]), 11, Color("#b8c4d9")))
		uhb.add_child(uvb)

		var u_btn: Button
		if lv >= max_lv:
			u_btn = _make_btn("MAX", Color("#495057"))
			u_btn.disabled = true
		else:
			var uc: float = IncData.get_upgrade_cost(upg, lv, pm)
			u_btn = _make_btn("강화\n%s🪶" % IncData.format_korean(uc), Color("#3a86ff"))
			u_btn.disabled = GameState.feathers < uc
			u_btn.pressed.connect(func() -> void:
				if GameState.buy_upgrade(uid):
					_refresh_shop_modal()
			)
		uhb.add_child(u_btn)

	var left_days: int = maxi(0, GameState.get_max_days() - GameState.current_day)
	_shop_next_day_btn.text = "☀️ %d일차 아침으로! (D-Day까지 %d일 · 빵 %d개 장전!)" % [
		GameState.current_day + 1, left_days, GameState.get_max_throws_per_day()
	]

## ============================================================================
## 🪧 D-Day 마포구청 시위 결산 모달
## ============================================================================
func _build_protest_modal() -> void:
	_protest_overlay = ColorRect.new()
	_protest_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_protest_overlay.color = Color(0.05, 0.04, 0.08, 0.78)
	_protest_overlay.visible = false
	_root.add_child(_protest_overlay)

	var card := _make_card(Color(0.10, 0.11, 0.18, 0.97), Color("#ff595e"))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -350
	card.offset_right = 350
	card.offset_top = -220
	card.offset_bottom = 220
	_protest_overlay.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	_protest_title_lbl = _make_lbl("🪧 D-Day 마포구청 시위 결전!", 21, Color("#ffd166"))
	_protest_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_protest_title_lbl)

	_protest_body_lbl = _make_lbl("", 14, Color("#ffffff"))
	_protest_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_protest_body_lbl)

	_protest_stats_lbl = _make_lbl("", 17, Color("#4cc9f0"))
	_protest_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_protest_stats_lbl)

	_protest_result_lbl = _make_lbl("", 14, Color("#80ed99"))
	_protest_result_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_protest_result_lbl.visible = false
	vb.add_child(_protest_result_lbl)

	_protest_action_btn = _make_btn("🪧 비둘기 대군 마포구청 돌격!!", Color("#ff595e"))
	_protest_action_btn.custom_minimum_size = Vector2(0, 48)
	_protest_action_btn.pressed.connect(func() -> void:
		protest_march_requested.emit()
		GameState.execute_protest_showdown()
	)
	vb.add_child(_protest_action_btn)

	_protest_close_btn = _make_btn("계속하기", Color("#2ec4b6"))
	_protest_close_btn.custom_minimum_size = Vector2(0, 44)
	_protest_close_btn.visible = false
	_protest_close_btn.pressed.connect(func() -> void:
		_protest_overlay.visible = false
		if not _last_protest_won or GameState.phase == GameState.Phase.META_HUB:
			_open_meta_modal(true)
		elif _pending_cutscene_id != "":
			var cid: String = _pending_cutscene_id
			_pending_cutscene_id = ""
			_show_cutscene_now(cid)
		elif not _pending_loot_choices.is_empty():
			_show_loot_overlay()
	)
	vb.add_child(_protest_close_btn)

func _open_protest_modal() -> void:
	var sd: Dictionary = GameState.get_stage_def()
	var target: float = GameState.get_stage_target()
	_protest_title_lbl.text = "🪧 %s" % str(sd["title"])
	_protest_body_lbl.text = "【공약】 %s\n【구청 방해】 %s\n\n%s" % [str(sd["demand"]), str(sd["boss_name"]), str(sd["mayor_pre"])]
	var ok_txt: String = "✅ 목표 달성! 구역 접수 가능!" if GameState.pigeons >= target else "💀 머릿수 부족! (패배 시 런 종료 → 🏛️ 민원 도장 정산!)"
	_protest_stats_lbl.text = "내 비둘기: %s 마리  /  목표: %s 마리\n%s" % [
		IncData.format_korean(GameState.pigeons), IncData.format_korean(target), ok_txt
	]
	_protest_result_lbl.visible = false
	_protest_action_btn.visible = true
	_protest_close_btn.visible = false
	_protest_overlay.visible = true

func _on_protest_resolved(won: bool, stage_idx: int, gained_feathers: float, run_summary: Dictionary) -> void:
	var sd: Dictionary = GameState.get_stage_def(stage_idx)
	_last_protest_won = won
	_protest_action_btn.visible = false
	_protest_result_lbl.visible = true
	_protest_close_btn.visible = true
	if won:
		_protest_result_lbl.add_theme_color_override("font_color", Color("#80ed99"))
		_protest_result_lbl.text = "🎉 %d구역 시위 대성공!! (+%s 🪶 · 🏛️ +%d 도장)\n%s\n\n🏛️ [%s] 변신 완료!" % [
			stage_idx + 1, IncData.format_korean(gained_feathers), int(sd["stamp_reward"]), str(sd["mayor_win"]), str(sd["landmark_name"])
		]
		_protest_close_btn.text = "🎁 무료 보급 상자 열고 다음 구역으로!"
	else:
		_protest_result_lbl.add_theme_color_override("font_color", Color("#ff9f1c"))
		var stamps_got: int = int(run_summary.get("stamps_earned", 10))
		_protest_result_lbl.text = "💀 시위 강제 해산 — #%d 런 종료!\n%s\n\n🏛️ 획득한 민원 도장: +%d개 (보유: %d개)\n영구 스킬트리에서 강해져서 다음 런에 다시 도전하세요!" % [
			GameState.run_number, str(sd["mayor_fail"]), stamps_got, GameState.stamps
		]
		_protest_close_btn.text = "🌳 영구 메타 스킬트리로 이동!"

## ============================================================================
## 🌳 「쉬었음 청년의 집념」 영구 메타 스킬트리 & 런 결산 허브 모달!
## ============================================================================
func _build_meta_modal() -> void:
	_meta_overlay = ColorRect.new()
	_meta_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_meta_overlay.color = Color(0.03, 0.04, 0.09, 0.86)
	_meta_overlay.visible = false
	_root.add_child(_meta_overlay)

	var card := _make_card(Color(0.08, 0.10, 0.17, 0.98), Color("#c77dff"))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -510
	card.offset_right = 510
	card.offset_top = -315
	card.offset_bottom = 315
	_meta_overlay.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	_meta_header_lbl = _make_lbl("🌳 쉬었음 청년의 집념 — 영구 메타 스킬트리", 21, Color("#ffd166"))
	_meta_header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_meta_header_lbl)

	_meta_summary_lbl = _make_lbl("", 13, Color("#b8c4d9"))
	_meta_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_meta_summary_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	_meta_grid = GridContainer.new()
	_meta_grid.columns = 2
	_meta_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meta_grid.add_theme_constant_override("h_separation", 10)
	_meta_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_meta_grid)

	var bot_hb := HBoxContainer.new()
	bot_hb.add_theme_constant_override("separation", 10)
	vb.add_child(bot_hb)

	_meta_start_btn = _make_btn("🚀 다음 회차 새 런 출격!!", Color("#2ec4b6"))
	_meta_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meta_start_btn.custom_minimum_size = Vector2(0, 44)
	_meta_start_btn.pressed.connect(func() -> void:
		_meta_overlay.visible = false
		GameState.start_new_run()
		show_toast("🚀 #%d회차 새 런 시작!! 영구 스킬 적용 완료!" % GameState.run_number)
	)
	bot_hb.add_child(_meta_start_btn)

	_meta_close_btn = _make_btn("닫기 (현재 런 계속)", Color("#3a506b"))
	_meta_close_btn.custom_minimum_size = Vector2(180, 44)
	_meta_close_btn.pressed.connect(func() -> void:
		_meta_overlay.visible = false
	)
	bot_hb.add_child(_meta_close_btn)

	var wipe_btn := _make_btn("🗑️ 전체 초기화", Color("#9b2226"))
	wipe_btn.custom_minimum_size = Vector2(130, 44)
	wipe_btn.pressed.connect(func() -> void:
		_meta_overlay.visible = false
		GameState.reset_all_save()
		show_toast("🗑️ 모든 영구 기록과 도감이 초기화되었습니다!")
	)
	bot_hb.add_child(wipe_btn)

func _open_meta_modal(run_ended: bool) -> void:
	_meta_close_btn.visible = not run_ended and GameState.phase != GameState.Phase.META_HUB
	_refresh_meta_modal()
	_meta_overlay.visible = true

func _refresh_meta_modal() -> void:
	if _meta_grid == null:
		return
	_meta_header_lbl.text = "🌳 쉬었음 청년의 집념 (보유 민원 도장: 🏛️ %d개)" % GameState.stamps
	_meta_summary_lbl.text = "현재 #%d회차 런  ·  최고 돌파: %d/8구역  ·  최고 비둘기: %s  ·  도감: %d/%d종  ·  1억 우승: %d회" % [
		GameState.run_number, GameState.best_stage_cleared, IncData.format_korean(GameState.best_pigeons),
		GameState.discovered_items.size(), IncData.EQUIP_ITEMS.size(), GameState.total_victories,
	]
	_meta_start_btn.text = "🚀 #%d회차 새 런 출격!! (1구역부터 메타 스킬 적용!)" % (GameState.run_number + 1)

	for c in _meta_grid.get_children():
		c.queue_free()
	for sk in IncData.META_SKILLS:
		var sid: String = str(sk["id"])
		var lv: int = GameState.get_meta_lv(sid)
		var max_lv: int = int(sk["max_lv"])
		var card := _make_card(Color(0.13, 0.16, 0.25, 0.95), Color("#c77dff") if lv > 0 else Color("#495057"))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_meta_grid.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		card.add_child(hb)

		var ivb := VBoxContainer.new()
		ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ivb.add_child(_make_lbl("%s %s (Lv.%d/%d)" % [str(sk["icon"]), str(sk["name"]), lv, max_lv], 13, Color("#ffd166") if lv >= max_lv else Color("#ffffff")))
		var dl := _make_lbl(str(sk["desc"]), 11, Color("#b8c4d9"))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ivb.add_child(dl)
		hb.add_child(ivb)

		var btn: Button
		if lv >= max_lv:
			btn = _make_btn("MAX", Color("#495057"))
			btn.disabled = true
		else:
			var cost: int = IncData.get_meta_skill_cost(sk, lv)
			btn = _make_btn("해금\n🏛️%d" % cost, Color("#9b5de5"))
			btn.disabled = GameState.stamps < cost
			btn.pressed.connect(func() -> void:
				GameState.buy_meta_skill(sid)
			)
		hb.add_child(btn)

## ============================================================================
## 📖 42종 장비 도감 모달
## ============================================================================
func _build_codex_modal() -> void:
	_codex_overlay = ColorRect.new()
	_codex_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_codex_overlay.color = Color(0.03, 0.04, 0.08, 0.84)
	_codex_overlay.visible = false
	_root.add_child(_codex_overlay)

	var card := _make_card(Color(0.08, 0.10, 0.17, 0.98), Color("#ffd166"))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -500
	card.offset_right = 500
	card.offset_top = -310
	card.offset_bottom = 310
	_codex_overlay.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)
	_codex_header_lbl = _make_lbl("📖 마포구 당근마켓 장비 도감 (0 / 42종)", 19, Color("#ffd166"))
	_codex_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_codex_header_lbl)

	var close_b := _make_btn("✖ 닫기", Color("#ff595e"))
	close_b.pressed.connect(func() -> void:
		_codex_overlay.visible = false
	)
	head.add_child(close_b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	_codex_grid = GridContainer.new()
	_codex_grid.columns = 3
	_codex_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_grid.add_theme_constant_override("h_separation", 8)
	_codex_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_codex_grid)

func _open_codex_modal() -> void:
	Sfx.play_ui_click()
	_codex_header_lbl.text = "📖 당근마켓 장비 도감 (%d / %d종 발견 · 신규 발견 시 🏛️ +5 민원 도장!)" % [
		GameState.discovered_items.size(), IncData.EQUIP_ITEMS.size()
	]
	for c in _codex_grid.get_children():
		c.queue_free()
	for item in IncData.EQUIP_ITEMS:
		var iid: String = str(item["id"])
		var found: bool = GameState.discovered_items.has(iid)
		var slot_meta: Dictionary = IncData.EQUIP_SLOT_META[str(item["slot"])]
		var is_cursed: bool = bool(item.get("cursed", false))
		var b_col: Color = Color("#495057")
		if found:
			b_col = Color("#c77dff") if is_cursed else slot_meta["color"]
		var box := _make_card(Color(0.13, 0.16, 0.24, 0.95) if found else Color(0.08, 0.09, 0.13, 0.8), b_col)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_codex_grid.add_child(box)

		var cvb := VBoxContainer.new()
		box.add_child(cvb)
		if found:
			cvb.add_child(_make_lbl("%s %s" % [str(item["icon"]), str(item["name"])], 12, Color("#ffffff")))
			cvb.add_child(_make_lbl("[%s · %s]" % [str(slot_meta["short"]), str(item["rarity"])], 10, b_col))
			var d := _make_lbl(str(item["desc"]), 10, Color("#ffd166"))
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cvb.add_child(d)
		else:
			cvb.add_child(_make_lbl("❓ ??? (미발견)", 12, Color("#6c757d")))
			cvb.add_child(_make_lbl("[%s · %s]" % [str(slot_meta["short"]), str(item["rarity"])], 10, Color("#495057")))
	_codex_overlay.visible = true

## ============================================================================
## 🎁 무료 3택1 장비 상자 & 🎬 컷신
## ============================================================================
func _build_loot_modal() -> void:
	_loot_overlay = ColorRect.new()
	_loot_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loot_overlay.color = Color(0.04, 0.05, 0.10, 0.78)
	_loot_overlay.visible = false
	_root.add_child(_loot_overlay)

	var card := _make_card(Color(0.10, 0.12, 0.20, 0.97), Color("#ffd166"))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -420
	card.offset_right = 420
	card.offset_top = -200
	card.offset_bottom = 200
	_loot_overlay.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var title := _make_lbl("🎁 구구단 무료 보급 상자! (1개 장착 or 모두 버리기)", 19, Color("#ffd166"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	_loot_cards_row = HBoxContainer.new()
	_loot_cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_loot_cards_row.add_theme_constant_override("separation", 10)
	vb.add_child(_loot_cards_row)

	var discard_all := _make_btn("🗑️ 모두 버리기 (환급 없음)", Color("#6c757d"))
	discard_all.pressed.connect(func() -> void:
		Sfx.play_ui_click()
		_pending_loot_choices.clear()
		_loot_overlay.visible = false
	)
	vb.add_child(discard_all)

func _open_loot_box(choices: Array) -> void:
	_pending_loot_choices = choices.duplicate()
	if _protest_overlay.visible or _cutscene_overlay.visible or _meta_overlay.visible:
		return
	_show_loot_overlay()

func _show_loot_overlay() -> void:
	if _pending_loot_choices.is_empty():
		return
	for c in _loot_cards_row.get_children():
		c.queue_free()
	for raw_id in _pending_loot_choices:
		var iid: String = str(raw_id)
		var item: Dictionary = IncData.get_equip_item(iid)
		if item.is_empty():
			continue
		var slot_meta: Dictionary = IncData.EQUIP_SLOT_META[str(item["slot"])]
		var is_cursed: bool = bool(item.get("cursed", false))
		var b_col: Color = Color("#c77dff") if is_cursed else slot_meta["color"]
		var box := _make_card(Color(0.18, 0.09, 0.22, 0.96) if is_cursed else Color(0.14, 0.17, 0.26, 0.95), b_col)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_loot_cards_row.add_child(box)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 6)
		box.add_child(cvb)
		var new_s: String = " 🆕" if not GameState.discovered_items.has(iid) else ""
		cvb.add_child(_make_lbl("%s %s%s" % [str(item["icon"]), str(item["name"]), new_s], 14, Color("#ffffff")))
		cvb.add_child(_make_lbl("[%s · %s]" % [str(slot_meta["label"]), str(item["rarity"])], 11, b_col))
		var d_lbl := _make_lbl(str(item["desc"]), 12, Color("#ffd166"))
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cvb.add_child(d_lbl)

		var tag_s: Array[String] = []
		var tags: Array = item["tags"]
		for t in tags:
			tag_s.append(str(IncData.SYNERGY_TAGS[str(t)]["name"]))
		cvb.add_child(_make_lbl(" ".join(tag_s), 11, Color("#80ed99")))

		var pick_btn := _make_btn("🎒 즉시 장착!", Color("#9b5de5") if is_cursed else Color("#2ec4b6"))
		pick_btn.pressed.connect(func() -> void:
			GameState.equip_item(iid)
			_pending_loot_choices.clear()
			_loot_overlay.visible = false
			show_toast("🎒 [%s] 장착 완료!" % str(item["name"]))
		)
		cvb.add_child(pick_btn)
	_loot_overlay.visible = true

func _build_cutscene_modal() -> void:
	_cutscene_overlay = ColorRect.new()
	_cutscene_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cutscene_overlay.color = Color(0.02, 0.03, 0.06, 0.62)
	_cutscene_overlay.visible = false
	_root.add_child(_cutscene_overlay)

	var card := _make_card(Color(0.08, 0.10, 0.16, 0.96), Color("#4cc9f0"))
	card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	card.offset_left = -430
	card.offset_right = 430
	card.offset_top = -224
	card.offset_bottom = -38
	_cutscene_overlay.add_child(card)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	card.add_child(hb)

	# 🧑 김구구 & 어깨 비둘기 2D 확정 초상화 (assets/portraits/gugu_portrait.png)
	var p_frame := _make_card(Color(0.96, 0.94, 0.88, 1.0), Color("#ffd166"))
	p_frame.custom_minimum_size = Vector2(148, 148)
	hb.add_child(p_frame)
	_cut_portrait_rect = TextureRect.new()
	_cut_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cut_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cut_portrait_rect.custom_minimum_size = Vector2(132, 132)
	if ResourceLoader.exists("res://assets/portraits/gugu_portrait.png"):
		_cut_portrait_rect.texture = load("res://assets/portraits/gugu_portrait.png") as Texture2D
	p_frame.add_child(_cut_portrait_rect)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	hb.add_child(vb)
	_cut_speaker_lbl = _make_lbl("", 18, Color("#ffd166"))
	vb.add_child(_cut_speaker_lbl)
	_cut_text_lbl = _make_lbl("", 15, Color("#ffffff"))
	_cut_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cut_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_cut_text_lbl)
	var next_btn := _make_btn("다음 ▶ (Space / 클릭)", Color("#3a86ff"))
	next_btn.pressed.connect(_advance_cutscene)
	vb.add_child(next_btn)

func _open_cutscene(cutscene_id: String) -> void:
	if not IncData.STORY_CUTSCENES.has(cutscene_id):
		return
	if _protest_overlay.visible:
		_pending_cutscene_id = cutscene_id
		return
	_show_cutscene_now(cutscene_id)

func _show_cutscene_now(cutscene_id: String) -> void:
	if not IncData.STORY_CUTSCENES.has(cutscene_id):
		return
	_cut_lines = IncData.STORY_CUTSCENES[cutscene_id]
	_cut_idx = 0
	_render_cutscene_line()
	_cutscene_overlay.visible = true
	_sync_progressive_visibility()

func _render_cutscene_line() -> void:
	if _cut_idx >= _cut_lines.size():
		_cutscene_overlay.visible = false
		_sync_progressive_visibility()
		if not _pending_loot_choices.is_empty() and not _protest_overlay.visible:
			_show_loot_overlay()
		return
	var line: Dictionary = _cut_lines[_cut_idx]
	_cut_speaker_lbl.text = str(line["speaker"])
	_cut_speaker_lbl.add_theme_color_override("font_color", Color(str(line["color"])))
	_cut_text_lbl.text = str(line["text"])

func _advance_cutscene() -> void:
	Sfx.play_ui_click()
	_cut_idx += 1
	_render_cutscene_line()

func _input(event: InputEvent) -> void:
	if _cutscene_overlay.visible:
		if event is InputEventKey:
			var ke: InputEventKey = event
			if ke.pressed and not ke.echo and (ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER):
				_advance_cutscene()
				get_viewport().set_input_as_handled()
	elif _cascade_active:
		if event is InputEventKey:
			var ke: InputEventKey = event
			if ke.pressed and not ke.echo and ke.keycode == KEY_SPACE:
				_fast_forward_cascade()
				get_viewport().set_input_as_handled()

## ============================================================================
## ⚡ 클로버핏 순차 장비 발동 재생기
## ============================================================================
func _start_cascade_playback(result: Dictionary) -> void:
	_cascade_steps = result["steps"]
	_cascade_final_pigeons = float(result["pigeons_gained"])
	_cascade_final_feathers = float(result["feathers_gained"])
	_cascade_idx = 0
	_cascade_timer = 0.02
	_cascade_hold_timer = 0.0
	_cascade_active = true
	for c in _cascade_chips_row.get_children():
		c.queue_free()
	_cascade_total_lbl.text = "🕊️ 정산 시작..."
	_cascade_box.visible = true

func _fast_forward_cascade() -> void:
	while _cascade_idx < _cascade_steps.size():
		_play_cascade_step(_cascade_idx)
		_cascade_idx += 1
	_cascade_hold_timer = 0.30

func _play_cascade_step(idx: int) -> void:
	var step: Dictionary = _cascade_steps[idx]
	var slot_key: String = str(step["slot_key"])
	var icon: String = str(step["icon"])
	var label: String = str(step["label"])
	var mult_text: String = str(step["mult_text"])
	var running: float = float(step["running_total"])
	var col := Color(str(step["color"]))
	var is_jp: bool = bool(step["jackpot"])

	if is_jp:
		Sfx.play_jackpot()
		shake_requested.emit(0.24)
	else:
		Sfx.play_absorb(idx + 1)
		shake_requested.emit(0.07)

	_pop_equip_slot(slot_key)
	if _cascade_chips_row.get_child_count() >= 5:
		_cascade_chips_row.get_child(0).queue_free()
	var chip := _make_card(Color(0.14, 0.17, 0.26, 0.96), col)
	chip.add_child(_make_lbl("%s %s %s" % [icon, label, mult_text], 12, col))
	_cascade_chips_row.add_child(chip)
	_cascade_total_lbl.text = "🕊️ +%s 마리 합류 중..." % IncData.format_korean(running)
	_cascade_total_lbl.add_theme_color_override("font_color", col)

func _pop_equip_slot(slot_key: String) -> void:
	if not _equip_slot_cards.has(slot_key):
		return
	var card: PanelContainer = _equip_slot_cards[slot_key]
	if not is_instance_valid(card):
		return
	card.pivot_offset = card.size * 0.5
	var tw: Tween = create_tween()
	tw.tween_property(card, "scale", Vector2(1.26, 1.26), 0.08).set_trans(Tween.TRANS_BACK)
	tw.tween_property(card, "scale", Vector2.ONE, 0.15)

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_lbl.visible = false

	if _cascade_active:
		if _cascade_idx < _cascade_steps.size():
			_cascade_timer -= delta
			if _cascade_timer <= 0.0:
				_play_cascade_step(_cascade_idx)
				_cascade_idx += 1
				_cascade_timer = 0.23
				if _cascade_idx >= _cascade_steps.size():
					_cascade_total_lbl.text = "🎉 최종 +%s 마리 합류!!  (+%s 🪶)" % [
						IncData.format_korean(_cascade_final_pigeons),
						IncData.format_korean(_cascade_final_feathers),
					]
					_cascade_total_lbl.add_theme_color_override("font_color", Color("#ffd166"))
					_cascade_hold_timer = 0.85
		else:
			_cascade_hold_timer -= delta
			if _cascade_hold_timer <= 0.0:
				_cascade_active = false
				_cascade_box.visible = false
				GameState.finish_throw_cascade()

## ============================================================================
## 장비 스트립 & HUD 갱신
## ============================================================================
func _rebuild_equip_strip() -> void:
	for c in _equip_slot_row.get_children():
		c.queue_free()
	_equip_slot_cards.clear()

	var slots: Array[Dictionary] = [
		{"key": "hat", "meta": "hat", "id": GameState.equipped_hat},
		{"key": "top", "meta": "top", "id": GameState.equipped_top},
		{"key": "wings", "meta": "wings", "id": GameState.equipped_wings},
	]
	for i in range(GameState.acc_slots_unlocked):
		var aid: String = GameState.equipped_accs[i] if i < GameState.equipped_accs.size() else ""
		slots.append({"key": "acc_%d" % i, "meta": "acc", "id": aid})

	for s in slots:
		var sk: String = str(s["key"])
		var m_key: String = str(s["meta"])
		var iid: String = str(s["id"])
		var meta: Dictionary = IncData.EQUIP_SLOT_META[m_key]
		var item: Dictionary = IncData.get_equip_item(iid) if iid != "" else {}
		var is_cursed: bool = bool(item.get("cursed", false))
		var border_col: Color = Color("#c77dff") if is_cursed else (meta["color"] if iid != "" else Color("#495057"))
		var card := _make_card(Color(0.18, 0.09, 0.22, 0.94) if is_cursed else Color(0.12, 0.15, 0.22, 0.94), border_col)
		card.custom_minimum_size = Vector2(54, 50)
		_equip_slot_row.add_child(card)
		_equip_slot_cards[sk] = card

		var btn := Button.new()
		btn.flat = true
		if iid == "":
			btn.text = str(meta["short"]) + "\n(빔)"
		else:
			btn.text = "%s\n%s" % [str(item["icon"]), str(meta["short"])]
			btn.tooltip_text = "%s\n%s\n(클릭 시 버리기 — 환급 없음)" % [str(item["name"]), str(item["desc"])]
			btn.pressed.connect(func() -> void:
				GameState.discard_equipped_slot(sk)
				show_toast("🗑️ [%s] 장비를 버렸습니다." % str(item["name"]))
			)
		btn.add_theme_font_size_override("font_size", 11)
		card.add_child(btn)

	for c in _synergy_row.get_children():
		c.queue_free()
	var syn: Dictionary = GameState.get_synergy_counts()
	for tag_k in IncData.SYNERGY_TAGS.keys():
		var cnt: int = int(syn.get(tag_k, 0))
		if cnt <= 0:
			continue
		var t_def: Dictionary = IncData.SYNERGY_TAGS[tag_k]
		var col: Color = t_def["color"] if cnt >= 2 else Color("#7d8597")
		_synergy_row.add_child(_make_lbl("%s %d" % [str(t_def["name"]), cnt], 11, col))

func _on_phase_changed(new_phase: int) -> void:
	_refresh_all()
	if GameState.title_active:
		return
	if new_phase == GameState.Phase.EVENING_SHOP:
		_refresh_shop_modal()
		_shop_overlay.visible = true
	elif new_phase == GameState.Phase.PROTEST_READY:
		_open_protest_modal()
	elif new_phase == GameState.Phase.META_HUB and not _protest_overlay.visible:
		_open_meta_modal(true)

func _on_fever_changed(active: bool, progress: float) -> void:
	_fever_border.visible = active
	_fever_bar.value = progress * 100.0
	if active:
		_fever_lbl.text = "🔥 피버 ON! (%d빵)" % GameState.fever_throws_left
		_fever_lbl.add_theme_color_override("font_color", Color("#ffd166"))
	else:
		_fever_lbl.text = "🔥 피버 %d%%" % int(round(progress * 100.0))
		_fever_lbl.add_theme_color_override("font_color", Color("#ff8fa3"))

func _on_news_changed(headline: String) -> void:
	_news_lbl.text = headline

func _on_toggle_mute() -> void:
	var muted: bool = Sfx.toggle_mute()
	_mute_btn.text = "🔇 꺼짐" if muted else "🔊 소리"

func _refresh_all() -> void:
	_pigeon_lbl.text = "🕊️ %s" % IncData.format_korean(GameState.pigeons)
	_feather_lbl.text = "🪶 %s" % IncData.format_korean(GameState.feathers)
	_stamp_lbl.text = "🏛️ %d도장" % GameState.stamps
	_codex_btn.text = "📖 도감 %d/%d" % [GameState.discovered_items.size(), IncData.EQUIP_ITEMS.size()]

	var sd: Dictionary = GameState.get_stage_def()
	var target: float = GameState.get_stage_target()
	var pct: float = clampf((GameState.pigeons / maxf(1.0, target)) * 100.0, 0.0, 100.0)
	_round_title_lbl.text = "#%d런 · %s" % [GameState.run_number, str(sd["title"])] if not GameState.endless_mode else "👑 구구구(區) 무한 신기록"
	var d_left: int = maxi(0, GameState.get_max_days() - GameState.current_day)
	_round_day_lbl.text = "📅 %d/%d일 (%s)" % [GameState.current_day, GameState.get_max_days(), "D-Day!" if d_left == 0 else ("D-%d" % d_left)]
	_round_bar.value = pct
	_round_prog_lbl.text = "목표: %s / %s 마리 (%.0f%%)" % [IncData.format_korean(GameState.pigeons), IncData.format_korean(target), pct]
	_early_protest_btn.visible = GameState.can_protest_now() and not _protest_overlay.visible

	var wind_note: String = ""
	if absf(GameState.current_wind_x) > 0.1:
		var arrow: String = "→" if GameState.current_wind_x > 0.0 else "←"
		wind_note = "  |  💨 강풍 %s%.1fm" % [arrow, absf(GameState.current_wind_x)]
	_boss_rule_lbl.text = "%s — %s%s" % [str(sd["boss_name"]), str(sd["boss_desc"]), wind_note]

	var max_t: int = GameState.get_max_throws_per_day()
	var icons: String = ""
	for i in range(max_t):
		icons += ("🥐 " if i < GameState.throws_left else "▫️ ")
	_bread_icons_lbl.text = icons.strip_edges()

	var tier: Dictionary = IncData.BREAD_TIERS[clampi(GameState.bread_tier, 0, IncData.BREAD_TIERS.size() - 1)]
	if GameState.phase == GameState.Phase.RESOLVING:
		_throws_hint_lbl.text = "⚡ 정산 중! (Space로 빠르게 넘기기)"
	elif GameState.is_unlocked("scooter"):
		_throws_hint_lbl.text = "%s (%d/%d회) · 명당·🛵오토바이 클릭!" % [str(tier["short"]), GameState.throws_left, max_t]
	else:
		_throws_hint_lbl.text = "%s (%d/%d회) · 잔디밭 명당을 클릭하세요!" % [str(tier["short"]), GameState.throws_left, max_t]
	_combo_pill_lbl.text = "⚡ %d연속 콤보" % GameState.hotspot_streak

	_on_fever_changed(GameState.fever_active, GameState.get_fever_progress())
	_sync_progressive_visibility()
	if _shop_overlay.visible:
		_refresh_shop_modal()

func _sync_progressive_visibility() -> void:
	if _hud_layer == null:
		return
	# 타이틀 화면 또는 컷신 중에는 HUD를 전부 숨김!
	var hide_all: bool = GameState.title_active or _cutscene_overlay.visible
	_hud_layer.visible = not hide_all
	if hide_all:
		return

	# 🍞 인터랙티브 첫 빵 대기 중: 모든 HUD를 숨기고 오직 "비둘기에게 빵 던지기" 1줄 프롬프트만 깔끔하게 노출!
	if GameState.intro_throw_pending:
		for child in _hud_layer.get_children():
			if child is Control:
				(child as Control).visible = false
		set_cinematic_subtitle("🍞 클릭해서 눈앞의 비둘기에게 남은 폐기 식빵을 던져보세요!")
		return
	else:
		for child in _hud_layer.get_children():
			if child is Control and child != _fever_border:
				(child as Control).visible = true
		set_cinematic_subtitle("")

	var u_fever: bool = GameState.is_unlocked("fever")
	var u_equip: bool = GameState.is_unlocked("equip")
	var u_boss: bool = GameState.is_unlocked("boss_rule")
	var u_meta: bool = GameState.is_unlocked("meta")

	_fever_row.visible = u_fever
	_combo_pill_lbl.visible = u_fever
	_news_bar.visible = u_fever
	_equip_section.visible = u_equip
	_codex_btn.visible = u_equip
	_boss_rule_lbl.visible = u_boss
	_stamp_lbl.visible = u_meta
	_meta_btn.visible = u_meta

	# 1회차 초반 1일차에만 짧고 명확한 1줄 가이드 표시 (익숙해지면 자동 숨김!)
	if GameState.run_number == 1 and GameState.current_stage == 0 and GameState.current_day == 1 and GameState.phase == GameState.Phase.THROWING:
		_guide_pill_card.visible = true
		if not u_fever:
			_guide_pill_lbl.text = "👆 Step 1. 잔디밭의 [🍗 닭둘기]나 [🦅 까치]를 클릭해 첫 빵을 던져보세요!"
		elif GameState.throws_left > 1:
			_guide_pill_lbl.text = "🔥 Step 2. 좋아요! 남은 빵 %d개도 명당을 노려 피버를 채워보세요!" % GameState.throws_left
		else:
			_guide_pill_lbl.text = "🌙 Step 3. 마지막 1빵을 던지면 첫 저녁 상점이 열립니다!"
	else:
		_guide_pill_card.visible = false

func show_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	_toast_timer = 2.4

func _make_card(bg: Color, border: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	pc.add_theme_stylebox_override("panel", sb)
	return pc

func _make_lbl(txt: String, fsize: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	return l

func _make_btn(txt: String, col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", 12)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	b.add_theme_stylebox_override("normal", sb)
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = col.lightened(0.15)
	b.add_theme_stylebox_override("hover", sb_h)
	var sb_d := sb.duplicate() as StyleBoxFlat
	sb_d.bg_color = Color("#3d4452")
	b.add_theme_stylebox_override("disabled", sb_d)
	return b

func _style_bar(bar: ProgressBar, fill_col: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.16, 0.18, 0.24, 0.95)
	bg.set_corner_radius_all(6)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
