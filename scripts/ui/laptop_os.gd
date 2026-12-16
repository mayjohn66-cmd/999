extends Control
class_name LaptopOS
## ADR-025 · ADR-028: room 302 desk seat. A Windows-10-style desktop on the laptop with
## the GG browser (3 tabs: 내일 가방 싸기 · 구포 생물위키 · 구포 민원24), a paper post-it on
## the bezel and the "내일 출격 ▶" post-it button outside the laptop (bottom-right).

signal sleep_requested
signal flavor(text: String)

const UISkin = preload("res://scripts/ui_skin.gd")
const INK := Color("#1e1e24")
const SUB := Color("#6b7280")
const LINE := Color("#e5e7eb")
const ORANGE := Color("#ff6f0f")
const NAVY := Color("#1c3f8f")
const SCREEN := Rect2(46, 30, 904, 548)    # display area inside the bezel (1280×720 layout)
const ROW_W := 5

var tab := "bag"
var wiki_filter := -1
var _screen: Control
var _browser: PanelContainer
var _tab_bar: HBoxContainer
var _url: Label
var _content: Control
var _pages: Dictionary = {}
var _postit_lines: Array[Label] = []
var _sleep_btn: Button
var _sleep_sub: Label
var _clock: Label
var _toast: Label
var _toast_tw: Tween
var _lid := 1.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Bezel + hinge.
	var bezel := Panel.new()
	bezel.position = SCREEN.position - Vector2(16, 16)
	bezel.size = SCREEN.size + Vector2(32, 34)
	bezel.add_theme_stylebox_override("panel", UISkin.flat(Color("#17191f"), 20, 0, Color("#3a3f4b"), 2))
	bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bezel)
	var hinge := Panel.new()
	hinge.position = Vector2(SCREEN.position.x - 40, SCREEN.end.y + 18)
	hinge.size = Vector2(SCREEN.size.x + 80, 16)
	hinge.add_theme_stylebox_override("panel", UISkin.flat(Color("#9aa1ad"), 8, 0, Color("#5b616d"), 2))
	hinge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hinge)

	_screen = Control.new()
	_screen.position = SCREEN.position
	_screen.size = SCREEN.size
	_screen.clip_contents = true
	add_child(_screen)
	var wall := UISkin.image("ui_win10_wallpaper_gugu", SCREEN.size, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	wall.size = SCREEN.size
	_screen.add_child(wall)
	_build_desktop_icons()
	_build_taskbar()
	_build_browser()
	_build_postit()
	_build_sleep_button()

	_toast = UISkin.text("", 14, Color.WHITE)
	_toast.add_theme_stylebox_override("normal", UISkin.flat(Color(0.1, 0.12, 0.16, 0.92), 8, 10))
	_toast.position = Vector2(SCREEN.size.x - 330, SCREEN.size.y - 100)
	_toast.custom_minimum_size = Vector2(310, 0)
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.visible = false
	_screen.add_child(_toast)

func opened() -> void:
	tab = "bag"
	wiki_filter = -1
	_lid = 1.0
	_screen.modulate = Color.WHITE
	scale = Vector2.ONE
	refresh()

func notify(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	if _toast_tw:
		_toast_tw.kill()
	_toast_tw = create_tween()
	_toast_tw.tween_interval(2.6)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.4)
	_toast_tw.tween_callback(func(): _toast.visible = false)

## Lid close (0.35s) for the sleep sequence.
func close_lid() -> void:
	var tw := create_tween()
	tw.tween_property(_screen, "modulate", Color(0, 0, 0, 1), 0.12)
	pivot_offset = Vector2(SCREEN.get_center().x, SCREEN.end.y + 20)
	tw.tween_property(self, "scale", Vector2(1.0, 0.04), 0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(Sfx.play_laptop_close)

func refresh() -> void:
	if not is_inside_tree():
		return
	var m: Dictionary = GameState.get_laptop_model()
	for i in _postit_lines.size():
		_postit_lines[i].text = str(m.postit_lines[i]) if i < m.postit_lines.size() else ""
	_sleep_btn.disabled = not m.sleep_enabled
	_sleep_sub.text = "노트북 덮고 취침"
	_clock.text = "오후 9:15\n2026-04-%02d" % clampi(GameState.total_day, 1, 30)
	for b in _tab_bar.get_children():
		if b.has_meta("tab"):
			var on: bool = b.get_meta("tab") == tab
			b.add_theme_stylebox_override("normal", UISkin.flat(Color.WHITE if on else Color("#dfe3e8"), 8, 8))
			b.add_theme_stylebox_override("hover", UISkin.flat(Color.WHITE if on else Color("#eceff3"), 8, 8))
	for t in GameState.LAPTOP_TABS:
		if t.id == tab:
			_url.text = str(t.url)
	for id in _pages:
		(_pages[id] as Control).visible = id == tab
	match tab:
		"bag": _refresh_bag()
		"wiki": _refresh_wiki()
		"minwon": _refresh_minwon()

## ================================================================= desktop
func _build_desktop_icons() -> void:
	var col := VBoxContainer.new()
	col.position = Vector2(10, 12)
	col.add_theme_constant_override("separation", 10)
	_screen.add_child(col)
	for d in [["ui_ico_recycle_bin", "휴지통", "휴지통이 꽉 찼다. 전부 불합격 통지서다."],
			["ui_ico_gg_browser", "GG", ""],
			["ui_ico_resume_doc", "자소서_최종\n.doc", "자소서_최종_진짜최종_47.doc … 열어볼 용기가 없다."],
			["ui_ico_folder_yellow", "불합격\n캡처모음", "불합격 캡처모음 (47) — 언젠가 전시회를 열어야겠다."]]:
		var b := Button.new()
		b.flat = true
		b.custom_minimum_size = Vector2(70, 72)
		for st in ["normal", "focus", "pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.add_theme_stylebox_override("hover", UISkin.flat(Color(1, 1, 1, 0.16), 4, 0))
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var ic := UISkin.image(d[0], Vector2(38, 38))
		v.add_child(ic)
		var l := UISkin.text(d[1], 10, Color.WHITE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("shadow_offset_y", 1)
		v.add_child(l)
		var line: String = d[2]
		b.pressed.connect(func():
			Sfx.play_ui_click()
			if line == "":
				_browser.visible = true
			else:
				notify(line)
				flavor.emit(line)
		)
		col.add_child(b)

func _build_taskbar() -> void:
	var bar := PanelContainer.new()
	bar.position = Vector2(0, SCREEN.size.y - 38)
	bar.size = Vector2(SCREEN.size.x, 38)
	bar.add_theme_stylebox_override("panel", UISkin.flat(Color(0.07, 0.1, 0.16, 0.93), 0, 0))
	_screen.add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	bar.add_child(h)
	h.add_child(_pad_x(UISkin.image("ui_ico_pigeon_start", Vector2(26, 26)), 8))
	var search := UISkin.text("  검색하려면 여기에 입력", 11, Color("#6b7280"))
	search.custom_minimum_size = Vector2(220, 28)
	search.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	search.add_theme_stylebox_override("normal", UISkin.flat(Color("#f3f4f6"), 2, 4))
	search.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(search)
	h.add_child(UISkin.image("ui_ico_folder_yellow", Vector2(26, 26)))
	var gg := UISkin.image("ui_ico_gg_browser", Vector2(26, 26))
	h.add_child(gg)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	var tray := UISkin.text("^    한    ((·))    ♪", 11, Color("#e5e7eb"))
	tray.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(tray)
	_clock = UISkin.text("", 10, Color("#f3f4f6"))
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_clock)
	h.add_child(_pad_x(UISkin.text("▭", 13, Color("#e5e7eb")), 10))

func _pad_x(c: Control, x: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", x)
	m.add_theme_constant_override("margin_right", x)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m.add_child(c)
	return m

## ================================================================= browser
func _build_browser() -> void:
	_browser = PanelContainer.new()
	_browser.position = Vector2(92, 10)
	_browser.size = Vector2(SCREEN.size.x - 104, SCREEN.size.y - 58)
	_browser.add_theme_stylebox_override("panel", UISkin.flat(Color("#dfe3e8"), 8, 0, Color("#9ca3af"), 1))
	_screen.add_child(_browser)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_browser.add_child(v)
	# tab strip
	_tab_bar = HBoxContainer.new()
	_tab_bar.add_theme_constant_override("separation", 2)
	v.add_child(_pad_all(_tab_bar, 6, 5, 6, 0))
	var fav := {"bag": Color("#ff6f0f"), "wiki": Color("#12a150"), "minwon": NAVY}
	for t in GameState.LAPTOP_TABS:
		var b := Button.new()
		b.text = "  ■ %s   ×" % str(t.title)
		b.custom_minimum_size = Vector2(170, 30)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", UISkin.BODY)
		b.add_theme_font_size_override("font_size", 12)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(k, INK)
		b.add_theme_stylebox_override("pressed", UISkin.flat(Color.WHITE, 8, 8))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.set_meta("tab", t.id)
		var dot := ColorRect.new()
		dot.color = fav[t.id]
		dot.size = Vector2(12, 12)
		dot.position = Vector2(10, 9)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(dot)
		var id: String = t.id
		b.pressed.connect(func():
			tab = id
			Sfx.play_ui_click()
			refresh()
		)
		_tab_bar.add_child(b)
	_tab_bar.add_child(UISkin.text("  +", 15, SUB))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_bar.add_child(sp)
	_tab_bar.add_child(UISkin.text("—     ▢     ✕  ", 12, Color("#4b5563")))
	# address bar
	var addr := PanelContainer.new()
	addr.add_theme_stylebox_override("panel", UISkin.flat(Color.WHITE, 0, 6))
	v.add_child(addr)
	var ah := HBoxContainer.new()
	ah.add_theme_constant_override("separation", 12)
	addr.add_child(ah)
	ah.add_child(UISkin.text("  ←   →   ↻", 13, Color("#4b5563")))
	var url_box := PanelContainer.new()
	url_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	url_box.add_theme_stylebox_override("panel", UISkin.flat(Color("#f1f3f4"), 14, 5))
	ah.add_child(url_box)
	_url = UISkin.text("", 12, INK)
	url_box.add_child(_url)
	ah.add_child(UISkin.text("☆", 13, SUB))
	ah.add_child(UISkin.image("ui_ico_gg_browser", Vector2(18, 18)))
	ah.add_child(UISkin.text("⋮  ", 13, SUB))
	# bookmarks
	var bm := PanelContainer.new()
	bm.add_theme_stylebox_override("panel", UISkin.flat(Color.WHITE, 0, 4))
	v.add_child(bm)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 14)
	bm.add_child(bh)
	for s in [["  ■ 내일 가방", ORANGE], ["■ 구포 생물위키", Color("#12a150")], ["■ 구포구청 민원24", NAVY], ["■ 구인구직 (안봄)", Color("#3b82f6")]]:
		bh.add_child(UISkin.text(s[0], 10, s[1]))
	v.add_child(_hline())
	_content = PanelContainer.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_stylebox_override("panel", UISkin.flat(Color.WHITE, 0, 0))
	v.add_child(_content)
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(holder)
	for id in ["bag", "wiki", "minwon"]:
		var page := MarginContainer.new()
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for s in ["left", "right", "top", "bottom"]:
			page.add_theme_constant_override("margin_" + s, 12)
		holder.add_child(page)
		_pages[id] = page

func _pad_all(c: Control, l: int, t: int, r: int, b: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	m.add_child(c)
	return m

func _hline(col := LINE) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.custom_minimum_size.y = 1
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func _btn(text: String, bg: Color, fg := Color.WHITE, size := 12, min_size := Vector2(0, 28)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	UISkin.app_button(b, bg, fg, 6, size)
	return b

func _scroll() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	return sc

## --- tab 1: 내일 가방 싸기 ---
func _refresh_bag() -> void:
	var page: Control = _pages.bag
	_clear(page)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	page.add_child(cols)
	# left: kraft bag grid
	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.25
	left.add_theme_stylebox_override("panel", UISkin.flat(Color("#f7ecd9"), 10, 10, Color("#d8b98c"), 2))
	cols.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	var used: int = GameState.get_bag_used_slots()
	var cap: int = GameState.get_bag_capacity()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	var title := UISkin.text("내일 챙길 가방 ", 15, INK, true)
	head.add_child(title)
	head.add_child(UISkin.text("%d / %d칸" % [used, cap], 15, ORANGE, true))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var lm: Dictionary = GameState.get_laptop_model()
	var b1 := _btn("어제 그대로", Color("#fff1e5"), ORANGE, 11)
	b1.disabled = not lm.can_refill_yesterday
	b1.pressed.connect(func(): GameState.refill_yesterday_bag())
	head.add_child(b1)
	var b2 := _btn("자동 채우기", Color("#f3f4f6"), INK, 11)
	b2.pressed.connect(func(): GameState.auto_fill_empty_bag_slots())
	head.add_child(b2)
	var b3 := _btn("비우기", Color("#f3f4f6"), INK, 11)
	b3.disabled = GameState.bag_baits.is_empty()
	b3.pressed.connect(func():
		while not GameState.bag_baits.is_empty():
			GameState.unpack_bag_bait(GameState.bag_baits.size() - 1)
	)
	head.add_child(b3)
	lv.add_child(head)

	# 5×2 grid; baits occupy their size in cells (1-D sum, wraps at 5).
	var grid := VBoxContainer.new()
	grid.add_theme_constant_override("separation", 6)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(grid)
	var rows: Array[HBoxContainer] = []
	for r in 2:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_child(row)
		rows.append(row)
	var cursor := 0
	for i in GameState.bag_baits.size():
		var bid: String = GameState.bag_baits[i]
		var left_n := int(IncData.get_bait(bid).size)
		var i_cap := i
		var first := true
		while left_n > 0 and cursor < 10:
			var seg := mini(left_n, ROW_W - cursor % ROW_W)
			rows[cursor / ROW_W].add_child(_bag_tile(bid, seg, first, func(): GameState.unpack_bag_bait(i_cap)))
			first = false
			cursor += seg
			left_n -= seg
	while cursor < 10:
		var empty := cursor < cap
		rows[cursor / ROW_W].add_child(_slot_tile("빈 칸" if empty else "확장 필요", empty))
		cursor += 1
	var foot := HBoxContainer.new()
	var fl := UISkin.text("담긴 먹이 클릭 시 즉시 빠짐", 11, SUB)
	fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(fl)
	var bag_eq: String = str(GameState.equipped.get("bag", ""))
	foot.add_child(UISkin.text(("%s (+%d칸)" % [str(IncData.get_equip(bag_eq).get("name", "")), int(IncData.get_equip(bag_eq).get("bag_bonus", 0))]) if bag_eq != "" else "기본 가방", 11, SUB))
	lv.add_child(foot)
	if str(lm.sleep_note) != "":
		lv.add_child(UISkin.text("※ " + str(lm.sleep_note), 11, Color("#c2410c")))

	# right: pantry
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)
	var rh := HBoxContainer.new()
	var rt := UISkin.text("자취방 먹이 창고", 15, INK, true)
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh.add_child(rt)
	rh.add_child(UISkin.text("클릭해 담기", 11, SUB))
	right.add_child(rh)
	var sc := _scroll()
	right.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	sc.add_child(list)
	var groups: Dictionary = {}
	var order: Array = []
	for i in GameState.pantry_baits.size():
		var bid: String = GameState.pantry_baits[i]
		if not groups.has(bid):
			groups[bid] = {"first": i, "count": 0}
			order.append(bid)
		groups[bid].count += 1
	if order.is_empty():
		var e := UISkin.text("창고가 비었어요. 구구마켓 동네마트에서 먹이를 사 오세요.", 12, SUB)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(e)
	for bid in order:
		var bd: Dictionary = IncData.get_bait(bid)
		var sz := int(bd.size)
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UISkin.flat(Color("#f9fafb"), 8, 6, LINE, 1))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		row.add_child(h)
		var ph := UISkin.image("", Vector2(40, 40))
		ph.texture = ModelPhoto.bait(bid)
		h.add_child(ph)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nh := HBoxContainer.new()
		nh.add_child(UISkin.text(str(bd.name), 13, INK))
		nh.add_child(UISkin.text(" ×%d" % int(groups[bid].count), 13, ORANGE))
		tv.add_child(nh)
		tv.add_child(UISkin.text("%d칸 %s · %s" % [sz, "●".repeat(sz), str(bd.get("short_tag", ""))], 10, SUB))
		h.add_child(tv)
		var put := _btn("담기", INK, Color.WHITE, 12, Vector2(48, 28))
		put.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		put.disabled = used + sz > cap or (sz == 1 and GameState.is_size1_banned())
		var idx: int = groups[bid].first
		put.pressed.connect(func(): GameState.pack_pantry_bait(idx))
		h.add_child(put)
		list.add_child(row)
	if GameState.can_claim_emergency_rations():
		var em := _btn("비상 식빵 %d개 받기 (가방·창고가 텅 비었을 때만)" % GameState.EMERGENCY_RATION_COUNT, Color("#9c6644"), Color.WHITE, 12, Vector2(0, 34))
		em.pressed.connect(func(): GameState.claim_emergency_rations())
		right.add_child(em)

func _bag_tile(bid: String, cells: int, show_label: bool, on_tap: Callable) -> Button:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = float(cells)
	b.custom_minimum_size = Vector2(0, 92)
	var base := UISkin.flat(Color.WHITE, 8, 4, INK, 2)
	b.add_theme_stylebox_override("normal", base)
	b.add_theme_stylebox_override("hover", UISkin.flat(Color("#fff7ed"), 8, 4, ORANGE, 2))
	b.add_theme_stylebox_override("pressed", UISkin.flat(Color("#ffedd5"), 8, 4, ORANGE, 2))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var ph := UISkin.image("", Vector2(0, 54))
	ph.texture = ModelPhoto.bait(bid)
	v.add_child(ph)
	var l := UISkin.text(str(IncData.get_bait(bid).name) if show_label else "", 11, INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var sz := UISkin.text("%d칸" % int(IncData.get_bait(bid).size) if show_label else "", 9, ORANGE)
	sz.position = Vector2(6, 3)
	b.add_child(sz)
	b.pressed.connect(on_tap)
	return b

func _slot_tile(text: String, open: bool) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, 92)
	p.add_theme_stylebox_override("panel", UISkin.flat(Color("#fbf6ee") if open else Color("#e7e2da"), 8, 4))
	if open:
		UISkin.decoration(p, "slot")
	var l := UISkin.text(text, 11, Color("#a8a29e") if open else Color("#8b8680"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p

## --- tab 2: 구포 생물위키 ---
func _refresh_wiki() -> void:
	var page: Control = _pages.wiki
	_clear(page)
	var m: Dictionary = GameState.get_wiki_model(wiki_filter)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	page.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(UISkin.text("한울시 구포구 생물도감", 17, INK, true))
	var badge := UISkin.text("구포 생물위키", 10, Color("#12a150"))
	badge.add_theme_stylebox_override("normal", UISkin.flat(Color("#e7f8ee"), 4, 4))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(badge)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(UISkin.text("발견 " + str(m.progress_text), 13, Color("#c2410c"), true))
	v.add_child(head)
	var fh := HBoxContainer.new()
	fh.add_theme_constant_override("separation", 6)
	for f in m.filters:
		var on: bool = int(f.tier) == wiki_filter
		var fb := _btn("%s (%d)" % [str(f.label), int(f.total)] if int(f.tier) == -1 else str(f.label), INK if on else Color("#f3f4f6"), Color.WHITE if on else INK, 11)
		var t: int = f.tier
		fb.pressed.connect(func():
			wiki_filter = t
			Sfx.play_ui_click()
			_refresh_wiki()
		)
		fh.add_child(fb)
	var fsp := Control.new()
	fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fh.add_child(fsp)
	fh.add_child(UISkin.text("카드를 클릭하면 상세 생태 확인", 10, SUB))
	v.add_child(fh)
	var sc := _scroll()
	v.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = int(m.columns)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(grid)
	var tier_bg := [Color("#9ca3af"), Color("#16a34a"), Color("#2563eb"), Color("#9333ea"), Color("#f59e0b")]
	for c in m.cards:
		var card := Button.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 118)
		var uniq: bool = int(c.tier) == 4 and c.discovered
		card.add_theme_stylebox_override("normal", UISkin.flat(Color("#fffbeb") if uniq else (Color.WHITE if c.discovered else Color("#f3f4f6")), 8, 6, Color("#f59e0b") if uniq else LINE, 2 if uniq else 1))
		card.add_theme_stylebox_override("hover", UISkin.flat(Color("#fff7ed"), 8, 6, ORANGE, 2))
		card.add_theme_stylebox_override("pressed", UISkin.flat(Color("#fff7ed"), 8, 6, ORANGE, 2))
		card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var cv := VBoxContainer.new()
		cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cv.offset_top = 6
		cv.offset_bottom = -6
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 2)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(cv)
		var tb := UISkin.text(str(c.tier_label), 9, Color.WHITE)
		tb.add_theme_stylebox_override("normal", UISkin.flat(tier_bg[int(c.tier)], 4, 3))
		tb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(tb)
		if c.discovered:
			var ph := UISkin.image("", Vector2(0, 52))
			ph.texture = ModelPhoto.creature(c.id)
			cv.add_child(ph)
		else:
			var q := UISkin.text("???", 18, Color("#c4c7cc"), true)
			q.custom_minimum_size.y = 52
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cv.add_child(q)
		var nl := UISkin.text(str(c.name), 12, INK if c.discovered else SUB)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(nl)
		var owned: float = float(GameState.army_counts.get(c.id, 0.0))
		var sub := "미발견" if not c.discovered else ("오라 발동 중" if uniq and owned >= 1.0 else "보유 ×%s" % IncData.fmt_num(owned))
		var sl := UISkin.text(sub, 10, Color("#b45309") if uniq else SUB)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(sl)
		var desc: String = "%s — %s" % [str(c.name), str(c.desc)]
		card.pressed.connect(func(): notify(desc))
		grid.add_child(card)

## --- tab 3: 구포 민원24 ---
func _refresh_minwon() -> void:
	var page: Control = _pages.minwon
	_clear(page)
	var m: Dictionary = GameState.get_minwon_model()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	page.add_child(v)
	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", UISkin.flat(NAVY, 6, 12))
	var bh := HBoxContainer.new()
	banner.add_child(bh)
	var bv := VBoxContainer.new()
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.add_child(UISkin.text("한울시 구포구청 민원24 — 생활환경 개선 신청", 16, Color.WHITE, true))
	bv.add_child(UISkin.text("민원 도장으로 승인된 조례는 다음 회차(런)에도 영구 유지됩니다.", 11, Color("#c7d2fe")))
	bh.add_child(bv)
	var st := UISkin.text(str(m.stamps_text), 13, NAVY, true)
	st.add_theme_stylebox_override("normal", UISkin.flat(Color("#fde68a"), 6, 6, Color("#f59e0b"), 2))
	st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(st)
	v.add_child(banner)
	var sc := _scroll()
	v.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(grid)
	for r in m.rows:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size.y = 104
		card.add_theme_stylebox_override("panel", UISkin.flat(Color("#f8fafc") if not r.is_max else Color("#fefce8"), 6, 10, LINE, 1))
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)
		var th := HBoxContainer.new()
		var tn := UISkin.text(str(r.name), 14, INK, true)
		tn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		th.add_child(tn)
		th.add_child(UISkin.text("MAX" if r.is_max else str(r.lv_text), 11, Color("#dc2626") if r.is_max else SUB))
		cv.add_child(th)
		var d := UISkin.text(str(r.desc), 11, Color("#4b5563"))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(d)
		var fh := HBoxContainer.new()
		var cost := UISkin.text("조례 시행 중" if r.is_max else str(r.cost_text), 11, SUB if r.is_max else Color("#dc2626"))
		cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fh.add_child(cost)
		var stamp_img := UISkin.image("ui_stamp_approved_red", Vector2(66, 66), TextureRect.STRETCH_SCALE)
		if r.is_max:
			stamp_img.rotation_degrees = -12
			stamp_img.position = Vector2(-74, -40)
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(1, 1)
			holder.add_child(stamp_img)
			fh.add_child(holder)
		else:
			var ap := _btn("민원 신청", NAVY, Color.WHITE, 12, Vector2(78, 28))
			ap.disabled = not r.can_apply
			var mid: String = r.id
			ap.pressed.connect(func(): _apply_minwon(mid))
			fh.add_child(ap)
		cv.add_child(fh)
		grid.add_child(card)

func _apply_minwon(mid: String) -> void:
	var was_max := false
	if not GameState.buy_meta_upgrade(mid):
		return
	Sfx.play_stamp()
	for r in GameState.get_minwon_model().rows:
		if r.id == mid:
			was_max = r.is_max
	notify("민원이 접수되었습니다. " + ("구포구청 승인완료! 조례가 시행됩니다." if was_max else "담당 공무원이 검토 중입니다…"))
	refresh()

## ============================================================ outside paper
func _build_postit() -> void:
	var p := UISkin.image("ui_postit_bezel", Vector2(176, 177), TextureRect.STRETCH_SCALE)
	p.size = Vector2(176, 177)
	p.position = Vector2(SCREEN.end.x - 96, SCREEN.position.y - 34)
	p.pivot_offset = p.size * 0.5
	p.rotation_degrees = 4
	add_child(p)
	var v := VBoxContainer.new()
	v.position = Vector2(22, 46)
	v.size = Vector2(140, 110)
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	for i in 3:
		var l := UISkin.text("", 16 if i == 0 else 15, Color("#2b2f3a"))
		v.add_child(l)
		_postit_lines.append(l)

func _build_sleep_button() -> void:
	_sleep_btn = Button.new()
	_sleep_btn.anchor_left = 1.0
	_sleep_btn.anchor_right = 1.0
	_sleep_btn.anchor_top = 1.0
	_sleep_btn.anchor_bottom = 1.0
	_sleep_btn.offset_left = -300
	_sleep_btn.offset_right = -24
	_sleep_btn.offset_top = -152
	_sleep_btn.offset_bottom = -24
	_sleep_btn.pivot_offset = Vector2(138, 64)
	_sleep_btn.rotation_degrees = -1.5
	UISkin.png_button(_sleep_btn, "ui_postit_button_yellow", 24)
	_sleep_btn.pressed.connect(func(): sleep_requested.emit())
	var dv := VBoxContainer.new()
	dv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dv.offset_top = 22
	dv.alignment = BoxContainer.ALIGNMENT_CENTER
	dv.add_theme_constant_override("separation", 0)
	dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sleep_btn.add_child(dv)
	var t := UISkin.text("내일 출격 ▶", 25, Color("#c92a2a"), true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_child(t)
	_sleep_sub = UISkin.text("", 14, Color("#5c4a33"))
	_sleep_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sleep_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_child(_sleep_sub)
	add_child(_sleep_btn)
