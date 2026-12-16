extends Control
class_name ParcelModal
## ADR-028: clicking the 3D parcel box on the desk opens a corrugated waybill popup.
## Bait parcels go straight to the pantry; equipment shows current vs new and the
## roguelite choice [사용하기 (교체 장착 · 기존 폐기)] / [버리기 (안 씀)].

signal closed

const UISkin = preload("res://scripts/ui_skin.gd")
const INK := Color("#2a1f14")
const ORANGE := Color("#ff6f0f")
const FRAME := Vector2(950, 549) * 0.84

var _dim: ColorRect
var _frame: TextureRect
var _title: Label
var _left: Label
var _waybill: Label
var _body: VBoxContainer
var _total := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_dim = ColorRect.new()
	_dim.color = Color(0.05, 0.04, 0.03, 0.55)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			close()
	)
	add_child(_dim)
	_frame = UISkin.image("ui_parcel_modal_frame", FRAME, TextureRect.STRETCH_SCALE)
	_frame.size = FRAME
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_frame.anchor_left = 0.5
	_frame.anchor_top = 0.5
	_frame.anchor_right = 0.5
	_frame.anchor_bottom = 0.5
	_frame.offset_left = -FRAME.x * 0.5
	_frame.offset_right = FRAME.x * 0.5
	_frame.offset_top = -FRAME.y * 0.5
	_frame.offset_bottom = FRAME.y * 0.5
	_frame.pivot_offset = FRAME * 0.5
	add_child(_frame)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 62
	v.offset_right = -62
	v.offset_top = 40
	v.offset_bottom = -34
	v.add_theme_constant_override("separation", 10)
	_frame.add_child(v)
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 62
	_title = UISkin.text("302호 택배 개봉", 21, INK, true)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_left = UISkin.text("", 12, Color("#ffd43b"), true)
	_left.add_theme_stylebox_override("normal", UISkin.flat(Color("#2a1f14"), 4, 6))
	_left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_left)
	v.add_child(head)
	_waybill = UISkin.text("", 12, Color("#5c4a33"))
	_waybill.add_theme_stylebox_override("normal", UISkin.flat(Color("#fbf3e4"), 2, 8, Color("#a98b62"), 1))
	v.add_child(_waybill)
	_body = VBoxContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	v.add_child(_body)
	GameState.state_changed.connect(func():
		if visible:
			refresh()
	)

func open() -> void:
	var m: Dictionary = GameState.get_parcel_box_model()
	if not m.visible and GameState.active_rat_choice.is_empty():
		return
	_total = int(m.badge) + int(m.unboxed_waiting)
	visible = true
	refresh()
	_frame.scale = Vector2.ONE * 0.86
	_frame.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_frame, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_frame, "modulate:a", 1.0, 0.12)
	Sfx.play_box_open()

func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()

func _clear() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()

func refresh() -> void:
	_clear()
	var m: Dictionary = GameState.get_parcel_box_model()
	var remaining: int = int(m.badge) + int(m.unboxed_waiting)
	_total = maxi(_total, remaining)
	_left.text = " 남은 상자 %d / %d " % [remaining, maxi(1, _total)]
	if not GameState.active_rat_choice.is_empty():
		_title.text = "302호 택배 개봉 — 구구 무료나눔 박스"
		_waybill.text = "운송장: 한울시 구포구 302호 (김구구 귀하)        발송인: 동네 쥐 (무료나눔)"
		_body.add_child(_note("쥐가 물어온 먹이 2개 중 하나만 골라 창고에 넣을 수 있어요."))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		for i in GameState.active_rat_choice.size():
			var bid: String = GameState.active_rat_choice[i]
			var bd: Dictionary = IncData.get_bait(bid)
			var b := _choice_card(ModelPhoto.bait(bid), str(bd.name), "%d칸 · %s" % [int(bd.size), str(bd.get("short_tag", ""))])
			var ic := i
			b.pressed.connect(func(): GameState.pick_rat_choice(ic))
			h.add_child(b)
		_body.add_child(h)
		return
	if int(m.unboxed_waiting) > 0:
		_compare(GameState.get_unboxed_compare_model(0))
		return
	if int(m.badge) > 0:
		var it: Dictionary = m.items[0]
		_title.text = "302호 택배 개봉"
		_waybill.text = "운송장: 한울시 구포구 302호 (김구구 귀하)        발송인: %s" % str(it.source)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		var ph := UISkin.image("ui_ico_parcel_done", Vector2(120, 120))
		h.add_child(ph)
		var tv := VBoxContainer.new()
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UISkin.text(str(it.label), 20, INK, true))
		tv.add_child(UISkin.text("장비면 착용 비교 팝업, 먹이면 자취방 창고로 바로 들어가요.", 12, Color("#5c4a33")))
		h.add_child(tv)
		_body.add_child(h)
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_body.add_child(sp)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var open_b := _action("상자 뜯기 (찌익)", ORANGE, Color.WHITE)
		open_b.pressed.connect(func():
			Sfx.play_paper_tear()
			GameState.unbox_parcel(0)
		)
		row.add_child(open_b)
		if int(m.badge) > 1:
			var all_b := _action("한 번에 다 뜯기", Color("#f1e3c8"), INK)
			all_b.pressed.connect(func():
				Sfx.play_paper_tear()
				GameState.unbox_all_parcels()
			)
			row.add_child(all_b)
		_body.add_child(row)
		return
	close()

func _compare(c: Dictionary) -> void:
	_title.text = "302호 택배 개봉 — %s 슬롯 비교" % str(c.new.slot_label)
	var ed: Dictionary = IncData.get_equip(str(c.new.equip_id))
	_waybill.text = "운송장: 한울시 구포구 302호 (김구구 귀하)        발송인: %s" % str(ed.get("seller", "구구마켓"))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cur_box := VBoxContainer.new()
	cur_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cur_box.add_theme_constant_override("separation", 6)
	for cur in c.current:
		cur_box.add_child(_equip_card("현재 착용 중 (%s)" % str(cur.slot_label), cur, false))
	h.add_child(cur_box)
	var arrow := UISkin.text("→", 30, Color("#c92a2a"), true)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(arrow)
	var new_card := _equip_card("방금 뜯은 새 장비 (%s)" % str(c.new.slot_label), c.new, true)
	new_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(new_card)
	_body.add_child(h)
	if str(c.get("warn_text", "")) != "":
		var w := UISkin.text("※ " + str(c.warn_text), 12, Color("#c92a2a"))
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.add_theme_stylebox_override("normal", UISkin.flat(Color("#fff0ee"), 2, 8, Color("#e8a39b"), 1))
		_body.add_child(w)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var idx: int = c.idx
	if c.needs_acc_choice:
		for n in [1, 2]:
			var b := _action("소지품 %d 교체 장착" % n, ORANGE, Color.WHITE)
			var nn: int = n
			b.pressed.connect(func():
				GameState.equip_unboxed(idx, nn)
				Sfx.play_stamp()
			)
			row.add_child(b)
	else:
		var use := _action(str(c.use_text), ORANGE, Color.WHITE)
		use.pressed.connect(func():
			GameState.equip_unboxed(idx, 1)
			Sfx.play_stamp()
		)
		row.add_child(use)
	var dis := _action(str(c.discard_text), Color("#f1e3c8"), INK)
	dis.pressed.connect(func():
		GameState.discard_unboxed(idx)
		Sfx.play_ui_click()
	)
	row.add_child(dis)
	_body.add_child(row)

func _equip_card(caption: String, row: Dictionary, is_new: bool) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.flat(Color("#fffaf0") if is_new else Color("#f4ecdf"), 2, 10, ORANGE if is_new else Color("#8b7355"), 3 if is_new else 2))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	v.add_child(UISkin.text(caption, 11, Color("#c2410c") if is_new else Color("#6b5640")))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var ph := UISkin.image("", Vector2(52, 52))
	ph.texture = ModelPhoto.equip(str(row.equip_id)) if not row.empty else null
	h.add_child(ph)
	h.add_child(UISkin.text(str(row.name), 18, INK, true))
	v.add_child(h)
	var d := UISkin.text("" if row.empty else str(row.desc), 12, Color("#4a3b2a"))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(d)
	return p

func _choice_card(tex: Texture2D, name: String, sub: String) -> Button:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 150
	b.add_theme_stylebox_override("normal", UISkin.flat(Color("#fffaf0"), 4, 8, Color("#8b7355"), 2))
	b.add_theme_stylebox_override("hover", UISkin.flat(Color("#fff3e0"), 4, 8, ORANGE, 3))
	b.add_theme_stylebox_override("pressed", UISkin.flat(Color("#ffe8cc"), 4, 8, ORANGE, 3))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var ph := UISkin.image("", Vector2(0, 80))
	ph.texture = tex
	v.add_child(ph)
	var n := UISkin.text(name, 16, INK, true)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var s := UISkin.text(sub, 11, Color("#6b5640"))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	return b

func _action(text: String, bg: Color, fg: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 46
	UISkin.app_button(b, bg, fg, 3, 16)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
		sb.border_color = INK
		sb.set_border_width_all(2)
		b.add_theme_stylebox_override(st, sb)
	return b

func _note(text: String) -> Label:
	var l := UISkin.text(text, 13, Color("#5c4a33"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
