extends Control
class_name HomeSms
## ADR-039 2차: 302호 문자함 = 아이폰 '메시지' 앱 (docs/references/sms_inbox_spec.png)
## 1화면 수신함(발신자별 대화) → 2화면 말풍선. 마켓에서 신청한 결과가 자취방에 들어온 직후 도착한다.
## MarketPhone.app(350×626) 안에 산다. 내용은 GameState.get_sms_threads(), 닫기는 done 신호로 IncHUD가 처리.

signal done(pack_bag: bool)

const UISkin = preload("res://scripts/ui_skin.gd")
const BLUE := Color("#0a7aff")
const INK := Color("#111114")
const SUB := Color("#8a8a8e")
const LINE := Color("#e2e2e6")
const BUBBLE := Color("#e9e9eb")
const GREEN := Color("#12a150")
const AVATARS := {
	"구포 베이커리": ["빵", Color("#e8a14e")], "구구마켓 무료나눔": ["구", Color("#ff7f3e")],
	"구포구청 공보과": ["청", Color("#6b8bc0")], "구포시장 번영회": ["시", Color("#4fa677")],
}
const PALETTE := [Color("#a78e6f"), Color("#4fa677"), Color("#6b8bc0"), Color("#b07cc6"), Color("#d9777f")]

var status_draw: Callable          # MarketPhone.draw_status
var ok_btn: Button
var back_btn: Button
var rows: VBoxContainer
var thread := ""                   # 열려 있는 대화의 발신자, "" = 수신함
var _seen := {}
var _inbox: Control
var _chat: Control
var _chat_head: VBoxContainer
var _bubbles: VBoxContainer
var _chat_scroll: ScrollContainer
var _tween: Tween

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 0)
	add_child(v)
	var bar := Control.new()
	bar.custom_minimum_size.y = 34
	bar.draw.connect(func():
		bar.draw_string(FontScope.PHONE_BOLD, Vector2(26, 21), "21:20", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
		if status_draw.is_valid():
			bar.draw_set_transform(Vector2(0, 6))
			status_draw.call(bar)
	)
	v.add_child(bar)

	_inbox = VBoxContainer.new()
	_inbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inbox.add_theme_constant_override("separation", 0)
	v.add_child(_inbox)
	_inbox.add_child(_pad(UISkin.text("편집", 13, BLUE), 16, 4))
	_inbox.add_child(_pad(UISkin.text("메시지", 26, INK, true), 16, 2))
	var sc := _scroll()
	_inbox.add_child(sc)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 0)
	sc.add_child(rows)
	_inbox.add_child(_pad(_field("검색", Color("#f0f0f5"), 10, Color.TRANSPARENT), 12, 6))

	_chat = VBoxContainer.new()
	_chat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat.add_theme_constant_override("separation", 0)
	v.add_child(_chat)
	var head := PanelContainer.new()
	head.custom_minimum_size.y = 72
	head.add_theme_stylebox_override("panel", UISkin.flat(Color("#f7f7fa"), 0, 6))
	_chat.add_child(head)
	_chat_head = VBoxContainer.new()
	_chat_head.alignment = BoxContainer.ALIGNMENT_CENTER
	_chat_head.add_theme_constant_override("separation", 3)
	head.add_child(_chat_head)
	back_btn = Button.new()
	back_btn.text = "‹ 메시지"
	back_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UISkin.app_button(back_btn, Color("#f7f7fa"), BLUE, 6, 14)
	back_btn.pressed.connect(func():
		Sfx.play_ui_click()
		show_inbox()
	)
	head.add_child(back_btn)
	_chat.add_child(_rule())
	_chat_scroll = _scroll()
	_chat.add_child(_chat_scroll)
	_bubbles = VBoxContainer.new()
	_bubbles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bubbles.add_theme_constant_override("separation", 8)
	var bubble_pad := _pad(_bubbles, 16, 12)
	bubble_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_scroll.add_child(bubble_pad)
	_chat.add_child(_pad(_field("발신 전용 번호입니다", Color.WHITE, 17, Color("#d1d1d6")), 12, 6))

	ok_btn = Button.new()
	ok_btn.text = "확인하고 가방 싸기"
	ok_btn.custom_minimum_size.y = 46
	UISkin.app_button(ok_btn, INK, Color("#ffd648"), 14, 16)
	ok_btn.add_theme_font_override("font", UISkin.TITLE)
	ok_btn.pressed.connect(func(): done.emit(true))
	var bp := _pad(ok_btn, 12, 6)
	bp.add_theme_constant_override("margin_bottom", 22)
	v.add_child(bp)
	hide()

func open() -> void:
	show()
	_seen.clear()
	show_inbox()

func show_inbox() -> void:
	thread = ""
	_chat.hide()
	_inbox.show()
	_clear(rows)
	for t in GameState.get_sms_threads():
		rows.add_child(_row(t))

## ESC: 대화가 열려 있으면 수신함으로. 닫을 게 없으면 false.
func go_back() -> bool:
	if thread == "":
		return false
	show_inbox()
	return true

func open_thread(sender: String) -> void:
	for t in GameState.get_sms_threads():
		if t.sender != sender:
			continue
		thread = sender
		_seen[sender] = true
		_inbox.hide()
		_chat.show()
		_clear(_chat_head)
		var av := _avatar(sender, 34)
		av.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_chat_head.add_child(av)
		var who := UISkin.text(sender, 12, INK, true)
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_chat_head.add_child(who)
		_clear(_bubbles)
		var last := ""
		var fresh: Control
		var messages: Array = t.messages.duplicate()
		messages.reverse()   # 말풍선은 오래된 것이 위
		for m in messages:
			if str(m.when) != last:
				last = str(m.when)
				var when := UISkin.text("오늘 오후 9:20" if last == "방금 전" else last + " 오후 9:20", 11, SUB)
				when.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				_bubbles.add_child(when)
			fresh = _bubble(m)
			_bubbles.add_child(fresh)
		if _tween:
			_tween.kill()
		_tween = create_tween()
		fresh.modulate.a = 0.0
		_tween.tween_property(fresh, "modulate:a", 1.0, 0.16)
		_tween.tween_callback(func(): _chat_scroll.scroll_vertical = 100000)
		return

func _row(t: Dictionary) -> Button:
	var m: Dictionary = t.messages[0]
	var b := Button.new()
	b.custom_minimum_size.y = 72
	b.set_meta("sender", t.sender)
	for st in ["normal", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", UISkin.flat(Color("#f2f7ff"), 12, 0, BLUE, 2))
	for st in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, UISkin.flat(Color("#dcebff"), 12, 0, BLUE, 2))
	b.pressed.connect(func():
		Sfx.play_ui_click()
		open_thread(t.sender)
	)
	var unread: bool = t.unread and not _seen.has(t.sender)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 5
	h.offset_right = -12
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 5)
	b.add_child(h)
	var dot := Panel.new()
	dot.name = "Unread"
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.custom_minimum_size = Vector2(9, 9)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", UISkin.flat(BLUE if unread else Color.TRANSPARENT, 5, 0))
	h.add_child(dot)
	var av := _avatar(t.sender, 42)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(av)
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(gap)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 1)
	h.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var who := UISkin.text(t.sender, 14, INK, true)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.clip_text = true
	top.add_child(who)
	top.add_child(UISkin.text(str(m.when) + "  ›", 11, SUB))
	v.add_child(top)
	var text := UISkin.text("[Web발신] " + str(m.text), 12, Color("#6c6c70"))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.max_lines_visible = 2
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.custom_minimum_size.y = 32
	v.add_child(text)
	b.draw.connect(func(): b.draw_line(Vector2(70, b.size.y - .5), Vector2(b.size.x, b.size.y - .5), LINE, 1.0))
	return b

func _bubble(m: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var skin := UISkin.flat(BUBBLE, 17, 12)
	var t := UISkin.text("[Web발신]\n" + str(m.text), 14, INK)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 252
	t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	t.add_theme_constant_override("line_spacing", 4)
	t.add_theme_stylebox_override("normal", skin)
	t.draw.connect(func():   # 왼쪽 아래 말꼬리
		var y := t.size.y
		t.draw_colored_polygon(PackedVector2Array([Vector2(1, y - 17), Vector2(14, y - 3), Vector2(4, y), Vector2(-7, y + 1), Vector2(-1, y - 5)]), BUBBLE)
	)
	v.add_child(t)
	if str(m.chip) != "":
		var chip := UISkin.text(("✓ " if FontScope.PHONE_BOLD.has_char("✓".unicode_at(0)) else "") + str(m.chip), 13, GREEN, true)
		chip.name = "Reward"
		chip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		chip.custom_minimum_size.x = 252
		chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		chip.add_theme_stylebox_override("normal", UISkin.flat(Color("#e7f8ee"), 11, 10, GREEN, 2))
		v.add_child(chip)
	return v

func _avatar(sender: String, px: int) -> Label:
	var look: Array = AVATARS.get(sender, [sender.substr(0, 1), PALETTE[absi(hash(sender)) % PALETTE.size()]])
	var l := UISkin.text(look[0], px * 2 / 5, Color.WHITE, true)
	l.custom_minimum_size = Vector2(px, px)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_stylebox_override("normal", UISkin.flat(look[1], px / 2, 0))
	return l

func _field(words: String, bg: Color, radius: int, edge: Color) -> Label:
	var l := UISkin.text(words, 12, SUB)
	l.custom_minimum_size.y = 32
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var s := UISkin.flat(bg, radius, 4, edge, 1)
	s.content_margin_left = 14
	l.add_theme_stylebox_override("normal", s)
	return l

func _rule() -> ColorRect:
	var line := ColorRect.new()
	line.color = LINE
	line.custom_minimum_size.y = 1
	return line

func _scroll() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	return sc

func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func _pad(c: Control, x: int, y: int) -> MarginContainer:
	var m := MarginContainer.new()
	for s in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, x)
	for s in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, y)
	m.add_child(c)
	return m
