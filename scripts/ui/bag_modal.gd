extends Control
class_name BagModal
## ADR-037: clicking the 3D canvas eco-bag on the desk opens this sewn canvas popup, the twin
## of ParcelModal. All packing rules stay in GameState; this only draws them.

signal closed

const UISkin = preload("res://scripts/ui_skin.gd")
const InkUI = preload("res://scripts/ui/ink_ui.gd")
const INK := Color("#1c1814")
const SUB := Color("#6b5a47")
const ORANGE := Color("#ff6b1a")
const YELLOW := Color("#ffd648")
const PAPER := Color("#fdf6ea")
const CARD := Color("#fffdf6")
const THREAD := Color("#a08d72")
const FRAME := Vector2(900, 580)      # ui_bag_frame.png: body 860×520 at (10, 46)
const ROW_W := 5
const CELL := Vector2(73, 115)
const PITCH := Vector2(81, 126)

## Dashed sewing line just inside a control's edge.
class Stitch extends Control:
	var color := THREAD
	var inset := 6.0
	func _init(c := THREAD, i := 6.0) -> void:
		color = c
		inset = i
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size).grow(-inset)
		var p := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			draw_dashed_line(p[i], p[(i + 1) % 4], color, 1.5, 6.0)

var _frame: TextureRect
var _count: Label
var _wearing: Label
var _hint: Label
var _yesterday: Button
var _auto: Button
var _empty: Button
var _slots: Control
var _foot: Label
var _pantry: VBoxContainer
var _new_slot := -1     # start cell of the bait packed by the last click: its card pops in

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.03, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close()
	)
	add_child(dim)
	_frame = UISkin.image("ui_bag_frame", FRAME, TextureRect.STRETCH_SCALE)
	_frame.set_anchors_preset(Control.PRESET_CENTER)
	_frame.offset_left = -FRAME.x * 0.5
	_frame.offset_right = FRAME.x * 0.5
	_frame.offset_top = -FRAME.y * 0.5
	_frame.offset_bottom = FRAME.y * 0.5
	_frame.pivot_offset = FRAME * 0.5
	add_child(_frame)
	# The picture is larger than the bag: only its body swallows clicks.
	var body := Control.new()
	_place(_frame, body, Rect2(10, 46, 860, 520))
	body.mouse_filter = Control.MOUSE_FILTER_STOP

	# header
	var title := InkUI.label("302호 가방 싸기", 22, INK)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_frame, title, Rect2(36, 56, 380, 44))
	_count = InkUI.label("", 13, Color.WHITE)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count.add_theme_stylebox_override("normal", UISkin.flat(INK, 6, 4))
	_place(_frame, _count, Rect2(646, 62, 108, 32))
	var esc := _button("ESC X", PAPER, INK, 12, 0)
	esc.pressed.connect(func():
		Sfx.play_ui_click()
		close()
	)
	_place(_frame, esc, Rect2(766, 62, 82, 32))

	# info strip
	var strip := Panel.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", UISkin.flat(PAPER, 5, 0, Color("#8c7a60"), 2))
	_place(_frame, strip, Rect2(35, 122, 812, 29))
	_wearing = InkUI.label("", 12, INK)
	_wearing.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(strip, _wearing, Rect2(12, 0, 330, 29))
	_hint = InkUI.label("", 12, SUB, InkUI.MEDIUM)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(strip, _hint, Rect2(342, 0, 458, 29))

	# left: slot tray
	var tray := _sheet(Rect2(35, 163, 434, 380))
	tray.add_child(Stitch.new())
	_yesterday = _button("어제 그대로", CARD, INK, 13)
	_yesterday.pressed.connect(func(): GameState.refill_yesterday_bag())
	_place(tray, _yesterday, Rect2(18, 18, 124, 34))
	_auto = _button("자동 채우기", YELLOW, INK, 13)
	_auto.pressed.connect(func(): GameState.auto_fill_empty_bag_slots())
	_place(tray, _auto, Rect2(154, 18, 124, 34))
	_empty = _button("비우기", Color("#f6dfda"), INK, 13)
	_empty.pressed.connect(func():
		while not GameState.bag_baits.is_empty():
			GameState.unpack_bag_bait(GameState.bag_baits.size() - 1)
	)
	_place(tray, _empty, Rect2(290, 18, 98, 34))
	_slots = Control.new()
	_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(tray, _slots, Rect2(18, 68, 397, 241))
	_foot = InkUI.label("", 12, SUB, InkUI.MEDIUM)
	_foot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(tray, _foot, Rect2(18, 320, 397, 44))

	# right: pantry
	var store := _sheet(Rect2(487, 163, 360, 380))
	_place(store, InkUI.label("자취방 먹이 창고", 16, INK), Rect2(18, 13, 200, 24))
	var tap := InkUI.label("클릭해 담기", 12, ORANGE)
	tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(store, tap, Rect2(222, 15, 120, 20))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place(store, scroll, Rect2(12, 46, 340, 324))
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 6)
	pad.add_theme_constant_override("margin_bottom", 4)
	scroll.add_child(pad)
	_pantry = VBoxContainer.new()
	_pantry.add_theme_constant_override("separation", 8)
	pad.add_child(_pantry)

	GameState.bag_item_added.connect(func(_id, slot, _size): _new_slot = slot)
	GameState.state_changed.connect(func():
		if visible:
			refresh()
		_new_slot = -1
	)

func open() -> void:
	visible = true
	refresh()
	_frame.scale = Vector2.ONE * 0.86
	_frame.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_frame, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_frame, "modulate:a", 1.0, 0.12)

func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()

func refresh() -> void:
	var used: int = GameState.get_bag_used_slots()
	var cap: int = GameState.get_bag_capacity()
	var banned: bool = GameState.is_size1_banned()
	_count.text = "가방 %d / %d칸" % [used, cap]
	var worn: String = str(GameState.equipped.get("bag", ""))
	_wearing.text = "착용 가방: %s (%d칸)" % [str(IncData.get_equip(worn).name) if worn != "" else "기본 광목 에코백", cap]
	_hint.text = "이 가방에는 1칸 먹이를 넣을 수 없어요." if banned else "담은 먹이는 내일 공원 하단 %d칸 핫바에 그대로 들어갑니다." % cap
	_hint.add_theme_color_override("font_color", Color("#c92a2a") if banned else SUB)
	var model: Dictionary = GameState.get_laptop_model()
	_yesterday.disabled = not model.can_refill_yesterday
	_empty.disabled = GameState.bag_baits.is_empty()
	_foot.text = "담긴 먹이 클릭 시 창고로 즉시 빠집니다"
	if str(model.sleep_note) != "":
		_foot.text += "\n※ " + str(model.sleep_note)
	_refresh_slots(cap)
	_refresh_pantry(used, cap, banned)

## 1-D slots wrapped at five; a bait that crosses the row end is drawn as two linked cards.
func _refresh_slots(cap: int) -> void:
	_clear(_slots)
	var cursor := 0
	for i in GameState.bag_baits.size():
		var id: String = GameState.bag_baits[i]
		var left := int(IncData.get_bait(id).size)
		var fresh := cursor == _new_slot
		var first := true
		while left > 0:
			var seg := mini(left, ROW_W - cursor % ROW_W)
			var card := _bait_card(id, seg, first)
			card.pressed.connect(func(): GameState.unpack_bag_bait(i))
			_place(_slots, card, _cells(cursor, seg))
			if fresh:
				card.pivot_offset = card.size * 0.5
				card.scale = Vector2.ONE * 0.8
				card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			first = false
			cursor += seg
			left -= seg
	while cursor < GameState.BAG_CAPACITY_MAX:
		var open_slot := cursor < cap
		var pocket := InkUI.label("빈 칸" if open_slot else "확장 필요", 11, SUB if open_slot else Color("#93836d"), InkUI.MEDIUM)
		pocket.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pocket.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pocket.add_theme_stylebox_override("normal", UISkin.flat(Color("#e3d9c4") if open_slot else Color("#d3c8b3"), 8, 0, Color("#8c7a60") if open_slot else THREAD, 2))
		if open_slot:
			pocket.add_child(Stitch.new(THREAD, 5))
		_place(_slots, pocket, _cells(cursor, 1))
		cursor += 1

func _cells(at: int, span: int) -> Rect2:
	return Rect2(Vector2(at % ROW_W, at / ROW_W) * PITCH, Vector2(CELL.x + PITCH.x * (span - 1), CELL.y))

func _bait_card(id: String, span: int, first: bool) -> Button:
	var bait: Dictionary = IncData.get_bait(id)
	var b := Button.new()
	b.tooltip_text = "%s · 클릭하면 창고로" % str(bait.name)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, _solid(CARD if st == "normal" else Color("#ffefdd"), 0 if st.ends_with("pressed") else 3, ORANGE, 3))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_place(b, _photo(id), Rect2(5, 5, _cells(0, span).size.x - 10, 76))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	_place(b, row, Rect2(2, 84, _cells(0, span).size.x - 4, 24))
	if not first:
		row.add_child(InkUI.label("이어짐", 11, SUB, InkUI.MEDIUM))
	elif span > 1:
		row.add_child(InkUI.label(str(bait.name), 13, INK))
		row.add_child(_size_badge(int(bait.size)))
	else:
		var n := InkUI.label(str(bait.name), 12 if str(bait.name).length() < 5 else 10, INK)
		row.add_child(n)
		var badge := _size_badge(int(bait.size))
		_place(b, badge, Rect2(5, 5, 28, 18))
	return b

func _refresh_pantry(used: int, cap: int, banned: bool) -> void:
	_clear(_pantry)
	var first_at: Dictionary = {}
	for i in GameState.pantry_baits.size():
		if not first_at.has(GameState.pantry_baits[i]):
			first_at[GameState.pantry_baits[i]] = i
	for id: String in first_at:
		var bait: Dictionary = IncData.get_bait(id)
		var size_n := int(bait.size)
		var card := Panel.new()
		card.custom_minimum_size = Vector2(0, 72)
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.add_theme_stylebox_override("panel", _solid(CARD, 3, INK, 2))
		_pantry.add_child(card)
		var thumb := Panel.new()
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.add_theme_stylebox_override("panel", UISkin.flat(Color("#f3efe8"), 6, 0, INK, 2))
		_place(card, thumb, Rect2(8, 9, 53, 53))
		_place(thumb, _photo(id), Rect2(3, 3, 47, 47))
		var head := HBoxContainer.new()
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_theme_constant_override("separation", 10)
		_place(card, head, Rect2(70, 10, 180, 22))
		head.add_child(InkUI.label(str(bait.name), 14, INK))
		head.add_child(InkUI.label("x%d" % GameState.pantry_baits.count(id), 14, ORANGE))
		_place(card, _size_badge(size_n), Rect2(70, 38, 32, 20))
		var tag := InkUI.label(str(bait.get("short_tag", "")), 12, SUB, InkUI.MEDIUM)
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.clip_text = true
		_place(card, tag, Rect2(109, 38, 140, 20))
		var put := _button("+ 담기", ORANGE, Color.WHITE, 13)
		put.anchor_left = 1.0
		put.anchor_right = 1.0
		put.offset_left = -76
		put.offset_right = -10
		put.offset_top = 18
		put.offset_bottom = 52
		put.disabled = used + size_n > cap or (size_n == 1 and banned)
		if put.disabled:
			put.tooltip_text = "빈 칸이 부족해요" if used + size_n > cap else "이 가방에는 1칸 먹이를 넣을 수 없어요"
		var at: int = first_at[id]
		put.pressed.connect(func(): GameState.pack_pantry_bait(at))
		card.add_child(put)
	if not first_at.is_empty():
		return
	var note := InkUI.label("창고가 비었어요.\n구구마켓 동네마트에서 먹이를 사 오세요.", 13, SUB, InkUI.MEDIUM)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.custom_minimum_size.y = 120
	_pantry.add_child(note)
	if GameState.can_claim_emergency_rations():
		var help := _button("비상 식빵 %d개 받기" % GameState.EMERGENCY_RATION_COUNT, ORANGE, Color.WHITE, 14)
		help.custom_minimum_size.y = 42
		help.pressed.connect(func(): GameState.claim_emergency_rations())
		_pantry.add_child(help)

## ---------------------------------------------------------------- pieces
func _place(host: Control, c: Control, r: Rect2) -> void:
	host.add_child(c)
	c.position = r.position
	c.size = r.size

func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func _sheet(r: Rect2) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UISkin.flat(PAPER, 10, 0, INK, 3))
	_place(_frame, p, r)
	return p

## Rounded card with a hard offset shadow. Depth 0 = pressed into its shadow.
func _solid(bg: Color, depth: int, edge: Color, width: int) -> StyleBox:
	var s := InkUI.sheet(bg, 4, depth, width, 0 if depth > 0 else 3, edge)
	s.shadow.bg_color = INK
	s.paper.set_corner_radius_all(7)
	s.shadow.set_corner_radius_all(7)
	return s

func _button(text: String, bg: Color, fg: Color, px: int, depth := 3) -> Button:
	var b := Button.new()
	b.text = text
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", InkUI.BOLD)
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_stylebox_override("normal", _solid(bg, depth, INK, 2) if depth > 0 else UISkin.flat(bg, 7, 4, INK, 2))
	b.add_theme_stylebox_override("hover", _solid(bg.lightened(.14), 4, INK, 2))
	for st in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, _solid(bg.darkened(.08), 0, INK, 2))
	b.add_theme_stylebox_override("disabled", UISkin.flat(Color("#ddd3c1"), 7, 4, THREAD, 2))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, fg)
	b.add_theme_color_override("font_disabled_color", Color("#93836d"))
	return b

func _size_badge(n: int) -> Label:
	var l := InkUI.label("%d칸" % n, 10, INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var s := UISkin.flat(YELLOW, 4, 2, INK, 1)
	s.content_margin_left = 5
	s.content_margin_right = 5
	l.add_theme_stylebox_override("normal", s)
	return l

## ModelPhoto shots have an off-white backdrop and wide margins. Zoom in and divide the
## backdrop out, so only the food is left on the card.
static var _cutout_mat: ShaderMaterial
static func _photo(id: String) -> TextureRect:
	if _cutout_mat == null:
		_cutout_mat = ShaderMaterial.new()
		_cutout_mat.shader = Shader.new()
		_cutout_mat.shader.code = """
shader_type canvas_item;
render_mode blend_mul;
void fragment() {
	vec3 back = texture(TEXTURE,vec2(.01)).rgb;
	vec3 food = texture(TEXTURE,(UV-.5)/1.24+.5).rgb;
	COLOR = vec4(min(food/max(back,vec3(.01)),vec3(1.)),1.);
}
"""
	var r := UISkin.image("")
	r.texture = ModelPhoto.bait(id)
	r.material = _cutout_mat
	return r
