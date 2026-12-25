extends Control
class_name DialogueBox
## ADR-034 이벤트·2인 티키타카 대화창.
## 쌓는 순서: 포트레이트(좌/우) → 명함(대화창 뒤, 좌측 바깥 모서리 빼꼼) → 플로팅 다크 먹지 대화창
##           → 시그니처 컬러선 · 이름표 리본 · 소속 태그 · 본문 · ▼ NEXT → 선택지 → 우상단 [로그][자동][스킵 >>]
## 클릭: 타자 중이면 즉시 완성, 아니면 다음 대사. 마지막 대사 뒤에 선택지(A/B)가 뜬다.

signal choice_made(index: int)

const Ink = preload("res://scripts/ui/ink_ui.gd")
const Cast = preload("res://scripts/ui/dialogue_cast.gd")
const UISkin = preload("res://scripts/ui_skin.gd")
const BAR_TEX: Texture2D = preload("res://assets/ui/ui_dlg_bar_paper.png")
const BAR_SIZE := Vector2(1162, 222)
const CORE := Rect2(9, 9, 1144, 204)        # 그림 안 종이 코어 (그림자 제외)
const PORTRAIT := Vector2(450, 450)
const TYPE_SPEED := 42.0                    # 글자/초
const SWAP := .18

var lines: Array = []
var choices: Array = []
var cast_slots := {"left": "", "right": ""}
var index := -1
var auto := false
var _typing := false
var _shown := 0.0
var _auto_wait := 0.0
var _log: Array[String] = []

var _portraits := {}
var _card: TextureRect
var _card_id := ""
var _bar: TextureRect
var _accent: ColorRect
var _name: Label
var _aff: Label
var _body: Label
var _next: Label
var _choice_box: VBoxContainer
var _choice_buttons: Array[Button] = []
var _auto_btn: Button
var _log_panel: PanelContainer
var _log_lbl: Label
var _next_t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	for side in ["left", "right"]:
		var p := TextureRect.new()
		p.name = "Portrait_" + side
		p.mouse_filter = MOUSE_FILTER_IGNORE
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p.size = PORTRAIT
		p.pivot_offset = Vector2(PORTRAIT.x * .5, PORTRAIT.y)
		p.flip_h = side == "right"
		p.visible = false
		add_child(p)
		_portraits[side] = p

	_card = TextureRect.new()
	_card.mouse_filter = MOUSE_FILTER_IGNORE
	_card.rotation_degrees = -9
	_card.visible = false
	add_child(_card)

	_bar = TextureRect.new()
	_bar.texture = BAR_TEX
	_bar.mouse_filter = MOUSE_FILTER_IGNORE
	_bar.size = BAR_SIZE
	add_child(_bar)
	_accent = ColorRect.new()
	_accent.mouse_filter = MOUSE_FILTER_IGNORE
	_accent.position = CORE.position + Vector2(4, 4)
	_accent.size = Vector2(CORE.size.x - 8, 4)
	_bar.add_child(_accent)

	_body = Ink.label("", 24, Ink.OFFWHITE, Ink.MEDIUM)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.position = CORE.position + Vector2(42, 52)
	_body.size = Vector2(CORE.size.x - 220, 120)
	_body.add_theme_constant_override("line_spacing", 8)
	_bar.add_child(_body)

	_next = Ink.label("▼ NEXT", 14, Ink.INK)
	_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_next.size = Vector2(76, 28)
	_next.position = CORE.end - Vector2(112, 52)
	_bar.add_child(_next)

	_name = Ink.label("", 25, Ink.INK)
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_name)
	_aff = Ink.label("", 14, Color("#2A2520"))
	_aff.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_aff.add_theme_stylebox_override("normal", _tag_box(Color("#F6EEDA"), 8, 2))
	add_child(_aff)

	_choice_box = VBoxContainer.new()
	_choice_box.add_theme_constant_override("separation", 12)
	_choice_box.visible = false
	add_child(_choice_box)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 10)
	controls.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	controls.offset_left = -330
	controls.offset_right = -24
	controls.offset_top = 22
	controls.offset_bottom = 60
	controls.alignment = BoxContainer.ALIGNMENT_END
	add_child(controls)
	var log_btn := _control_button("로그", controls)
	_auto_btn = _control_button("자동", controls)
	_auto_btn.toggle_mode = true
	var skip_btn := _control_button("스킵 >>", controls)
	log_btn.pressed.connect(func():
		_log_panel.visible = not _log_panel.visible
		_refresh_log()
	)
	_auto_btn.toggled.connect(func(on: bool):
		auto = on
		_auto_wait = .6
	)
	skip_btn.pressed.connect(skip)

	_log_panel = PanelContainer.new()
	_log_panel.add_theme_stylebox_override("panel", Ink.sheet(Ink.SHEET, 18, 4, 3))
	_log_panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	_log_panel.offset_left = -360
	_log_panel.offset_right = 360
	_log_panel.offset_top = -250
	_log_panel.offset_bottom = 140
	_log_panel.visible = false
	add_child(_log_panel)
	_log_lbl = Ink.label("", 18, Ink.OFFWHITE, Ink.MEDIUM)
	_log_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_log_lbl.clip_text = true
	_log_panel.add_child(_log_lbl)

	resized.connect(_layout)
	_layout()

func _control_button(text: String, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(76 if text.length() < 4 else 96, 38)
	Ink.dark_button(b, 15, 6)
	parent.add_child(b)
	return b

func _tag_box(color: Color, pad: int, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = Ink.INK
	box.set_border_width_all(width)
	box.set_corner_radius_all(3)
	box.content_margin_left = pad
	box.content_margin_right = pad
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	box.shadow_color = Ink.INK
	box.shadow_size = 1
	box.shadow_offset = Vector2(2, 2)
	return box

func _layout() -> void:
	var vp := size
	_bar.position = Vector2(round((vp.x - BAR_SIZE.x) * .5), vp.y - BAR_SIZE.y - 6)
	var floor_y := _bar.position.y + 120
	_portraits.left.position = Vector2(vp.x * .5 - 560, floor_y - PORTRAIT.y)
	_portraits.right.position = Vector2(vp.x * .5 + 560 - PORTRAIT.x, floor_y - PORTRAIT.y)
	_card.position = _bar.position + Vector2(-26, -86)
	_place_name()
	var w := 540.0
	_choice_box.size = Vector2(w, 0)
	_choice_box.position = Vector2((vp.x - w) * .5, _bar.position.y - 30 - _choice_box.get_combined_minimum_size().y)

func _place_name() -> void:
	_name.size = _name.get_minimum_size()
	_name.position = _bar.position + Vector2(CORE.position.x + 30, -_name.size.y * .5 + 6)
	_aff.size = _aff.get_minimum_size()
	_aff.position = Vector2(_name.position.x + _name.size.x + 10, _name.position.y + (_name.size.y - _aff.size.y) * .5 + 4)

## script = {cast: {left, right}, lines: [{speaker, side?, expr?, text}], choices: [{text, chips, disabled}]}
func play(script: Dictionary) -> void:
	lines = script.get("lines", [])
	choices = script.get("choices", [])
	cast_slots = {"left": "", "right": ""}
	var cast: Dictionary = script.get("cast", {})
	for side in ["left", "right"]:
		cast_slots[side] = str(cast.get(side, ""))
	# 대사에 side가 적혀 있으면 그 자리, 아니면 비어 있는 자리에 앉힌다 (포트레이트가 있는 인물만).
	for line in lines:
		var who := str(line.get("speaker", ""))
		if Cast.speaker(who).get("portrait", "") == "" or who in cast_slots.values():
			continue
		var side := str(line.get("side", "left" if cast_slots.left == "" else "right"))
		if cast_slots[side] == "":
			cast_slots[side] = who
	_log.clear()
	_log_panel.visible = false
	_card_id = ""
	_card.visible = false
	_build_choices()
	_choice_box.visible = false
	for side in ["left", "right"]:
		var p: TextureRect = _portraits[side]
		p.visible = cast_slots[side] != ""
		p.modulate = Color(.55, .55, .55)
		p.scale = Vector2.ONE * .96
	index = -1
	advance()

func advance() -> void:
	if _typing:
		_finish_line()
		return
	if index >= lines.size() - 1:
		return
	index += 1
	_show_line(lines[index])

func skip() -> void:
	if lines.is_empty():
		return
	while index < lines.size() - 1:
		index += 1
		_log_line(lines[index])
	_show_line(lines[index], false)
	_finish_line()

func current_speaker() -> String:
	return str(lines[index].get("speaker", "")) if index >= 0 and index < lines.size() else ""

func is_waiting_choice() -> bool:
	return _choice_box.visible

func _show_line(line: Dictionary, log_it := true) -> void:
	var who := str(line.get("speaker", ""))
	var info := Cast.speaker(who)
	var color: Color = info.color
	if log_it:
		_log_line(line)
	_accent.color = color
	_name.text = str(info.name)
	_name.add_theme_stylebox_override("normal", _ribbon(color))
	_name.add_theme_color_override("font_color", Ink.INK if color.get_luminance() > .45 else Color.WHITE)
	_aff.text = str(info.aff)
	_aff.visible = _aff.text != ""
	_place_name()
	_next.add_theme_stylebox_override("normal", _tag_box(color, 6, 2))
	_body.text = UISkin.plain(str(line.get("text", "")))
	_body.visible_characters = 0
	_shown = 0.0
	_typing = true
	_next.visible = false
	_choice_box.visible = false
	_swap_card(str(info.get("card", "")))
	# 발화자 밝게 + 1.04 + 8px 톡, 청자 0.55 딤 + 0.96. 주인공 독백이면 양쪽 모두 청자.
	for side in ["left", "right"]:
		var p: TextureRect = _portraits[side]
		if not p.visible:
			continue
		var speaking: bool = cast_slots[side] == who
		if speaking:
			p.texture = _portrait_tex(info, str(line.get("expr", "neutral")))
		elif p.texture == null:
			p.texture = _portrait_tex(Cast.speaker(cast_slots[side]), "neutral")
		var tw := p.create_tween().set_parallel()
		tw.tween_property(p, "modulate", Color.WHITE if speaking else Color(.55, .55, .55), SWAP)
		tw.tween_property(p, "scale", Vector2.ONE * (1.04 if speaking else .96), SWAP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if speaking:
			var base_y: float = p.position.y
			var hop := p.create_tween()
			hop.tween_property(p, "position:y", base_y - 8, .08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			hop.tween_property(p, "position:y", base_y, .12).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func _portrait_tex(info: Dictionary, expr: String) -> Texture2D:
	var base := str(info.get("portrait", ""))
	if base == "":
		return null
	for name in ["%s_%s" % [base, expr], "%s_neutral" % base]:
		var path := "res://assets/portraits/%s.png" % name
		if ResourceLoader.exists(path):
			return load(path)
	return null

## 화자 전환 시 대화창 뒤 명함을 0.16초에 갈아 끼운다. 독백/명함 없는 인물이면 숨김.
func _swap_card(card: String) -> void:
	if card == _card_id:
		return
	_card_id = card
	var tw := _card.create_tween()
	if _card.visible:
		tw.tween_property(_card, "position:y", _bar.position.y - 40, .08)
		tw.parallel().tween_property(_card, "modulate:a", 0.0, .08)
	tw.tween_callback(func():
		var path := "res://assets/ui/%s.png" % card
		_card.visible = card != "" and ResourceLoader.exists(path)
		if _card.visible:
			_card.texture = load(path)
			_card.size = _card.texture.get_size()
	)
	if card != "":
		_card.position.y = _bar.position.y - 40
		tw.tween_property(_card, "position:y", _bar.position.y - 86, .08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_card, "modulate:a", 1.0, .08)

func _ribbon(color: Color) -> StyleBox:
	var box := Ink.sheet(color, 0, 4, 3)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 4
	box.content_margin_bottom = 6
	return box

func _finish_line() -> void:
	_typing = false
	_body.visible_characters = -1
	_auto_wait = 1.4 + _body.text.length() * .025
	var last := index >= lines.size() - 1
	_next.visible = not last or choices.is_empty()
	if last and not choices.is_empty():
		_choice_box.visible = true
		_layout()
		for i in _choice_buttons.size():
			var b := _choice_buttons[i]
			b.modulate.a = 0
			b.create_tween().tween_property(b, "modulate:a", 1.0, .14).set_delay(.05 * i)

func _process(delta: float) -> void:
	if not visible:
		return
	if _typing:
		_shown += delta * TYPE_SPEED
		_body.visible_characters = int(_shown)
		if _shown >= _body.get_total_character_count():
			_finish_line()
	elif auto and not _choice_box.visible:
		_auto_wait -= delta
		if _auto_wait <= 0:
			advance()
	_next_t += delta
	_next.position.y = CORE.end.y - 52 + absf(sin(_next_t * 4.0)) * -3.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _log_panel.visible:
			_log_panel.visible = false
		else:
			advance()
		accept_event()

func _log_line(line: Dictionary) -> void:
	_log.append("%s  %s" % [str(Cast.speaker(str(line.get("speaker", ""))).name), UISkin.plain(str(line.get("text", "")))])

func _refresh_log() -> void:
	_log_lbl.text = "\n\n".join(_log)

func _build_choices() -> void:
	for b in _choice_buttons:
		b.queue_free()
	_choice_buttons.clear()
	for i in choices.size():
		var c: Dictionary = choices[i]
		var b := Button.new()
		b.text = "      " + str(c.get("text", ""))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(540, 62)
		b.clip_text = true
		Ink.choice_button(b, 20, 20)
		b.disabled = bool(c.get("disabled", false))
		_choice_box.add_child(b)
		_choice_buttons.append(b)
		var key := Ink.label(char(65 + i), 16, Ink.OFFWHITE)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key.add_theme_stylebox_override("normal", _tag_box(Color("#2E3546"), 0, 2))
		key.size = Vector2(30, 30)
		b.add_child(key)
		var chips := HBoxContainer.new()
		chips.mouse_filter = MOUSE_FILTER_IGNORE
		chips.add_theme_constant_override("separation", 6)
		chips.alignment = BoxContainer.ALIGNMENT_END
		b.add_child(chips)
		for chip in c.get("chips", []):
			chips.add_child(Ink.reward_chip(str(chip[0]), Cast.chip_color(chip[1])))
		var place := func():
			var down := b.get_draw_mode() == BaseButton.DRAW_PRESSED
			var off := Vector2(4, 5) if down else (Vector2(0, -2) if b.is_hovered() else Vector2.ZERO)
			key.position = Vector2(24, (b.size.y - 30) * .5 + 1) + off
			chips.size = chips.get_combined_minimum_size()
			chips.position = Vector2(b.size.x - chips.size.x - 28, (b.size.y - chips.size.y) * .5 + 1) + off
		b.resized.connect(place)
		b.draw.connect(place)
		b.pressed.connect(func():
			if _choice_box.visible:
				choice_made.emit(i)
		)
