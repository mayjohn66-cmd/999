extends Control
class_name LaptopOS
## ADR-025 · ADR-028 rev. A: the screen of the real 3D laptop in room 302 (rendered by
## DeskLaptop's SubViewport). Windows-10-style desktop + GG browser with 2 tabs:
## 구포 생물위키 · 구포 민원24 (ADR-037: 가방 싸기는 책상 위 에코백 모달 BagModal). The bezel post-it lives on the 3D lid and
## the "내일 출격 ▶" post-it button is a small HUD button (IncHUD).

signal flavor(text: String)

const UISkin = preload("res://scripts/ui_skin.gd")
const INK := Color("#1e1e24")
const SUB := Color("#374151")
const LINE := Color("#9ca3af")
const ORANGE := Color("#ff6f0f")
const NAVY := Color("#1c3f8f")
const SCREEN := Rect2(46, 30, 904, 548)    # display area inside the bezel (1280×720 layout)

var tab := "wiki"
var wiki_filter := -1
var _screen: Control
var _browser: PanelContainer
var _tab_bar: HBoxContainer
var _url: Label
var _content: Control
var _pages: Dictionary = {}
var _clock: Label
var _toast: Label
var _toast_tw: Tween
var _lid := 1.0

func _ready() -> void:
	# ADR-028 rev. A: this Control *is* the screen. It lives in the SubViewport of the
	# real 3D laptop (DeskLaptop); no 2D bezel/hinge is drawn over the room.
	position = Vector2.ZERO
	size = SCREEN.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen = Control.new()
	_screen.position = Vector2.ZERO
	_screen.size = SCREEN.size
	_screen.clip_contents = true
	add_child(_screen)
	var wall := UISkin.image("ui_win10_wallpaper_gugu", SCREEN.size, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	wall.size = SCREEN.size
	_screen.add_child(wall)
	_build_desktop_icons()
	_build_taskbar()
	_build_browser()
	FontScope.laptop(self)   # v3.8: laptop screen = NanumGothic

	_toast = UISkin.text("", 14, Color.WHITE)
	_toast.add_theme_stylebox_override("normal", UISkin.flat(Color(0.1, 0.12, 0.16, 0.92), 8, 10))
	_toast.position = Vector2(SCREEN.size.x - 330, SCREEN.size.y - 100)
	_toast.custom_minimum_size = Vector2(310, 0)
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.visible = false
	_screen.add_child(_toast)

func opened() -> void:
	tab = "wiki"
	wiki_filter = -1
	_lid = 1.0
	_screen.modulate = Color.WHITE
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

## Screen powers off for the sleep sequence (the 3D lid itself is DeskLaptop's).
func close_lid() -> void:
	var tw := create_tween()
	tw.tween_property(_screen, "modulate", Color(0, 0, 0, 1), 0.12)

func refresh() -> void:
	if not is_inside_tree():
		return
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
		var l := UISkin.text(d[1], 13, Color.WHITE)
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
	var search := UISkin.text("  검색하려면 여기에 입력", 13, Color("#6b7280"))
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
	var tray := UISkin.text("^    한    ((·))    ♪", 13, Color("#e5e7eb"))
	tray.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(tray)
	_clock = UISkin.text("", 13, Color("#f3f4f6"))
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
	var fav := {"wiki": Color("#12a150"), "minwon": NAVY}
	for t in GameState.LAPTOP_TABS:
		var b := Button.new()
		b.text = "  ■ %s   ×" % str(t.title)
		b.custom_minimum_size = Vector2(170, 30)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", UISkin.BODY)
		b.add_theme_font_size_override("font_size", 13)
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
	_tab_bar.add_child(UISkin.text("—     ▢     ✕  ", 13, SUB))
	# address bar
	var addr := PanelContainer.new()
	addr.add_theme_stylebox_override("panel", UISkin.flat(Color.WHITE, 0, 6))
	v.add_child(addr)
	var ah := HBoxContainer.new()
	ah.add_theme_constant_override("separation", 12)
	addr.add_child(ah)
	ah.add_child(UISkin.text("  ←   →   ↻", 13, SUB))
	var url_box := PanelContainer.new()
	url_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	url_box.add_theme_stylebox_override("panel", UISkin.flat(Color("#f1f3f4"), 14, 5))
	ah.add_child(url_box)
	_url = UISkin.text("", 13, INK)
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
	for s in [["  ■ 구포 생물위키", Color("#12a150")], ["■ 구포구청 민원24", NAVY], ["■ 구인구직 (안봄)", Color("#3b82f6")]]:
		bh.add_child(UISkin.text(s[0], 13, s[1]))
	v.add_child(_hline())
	_content = PanelContainer.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_stylebox_override("panel", UISkin.flat(Color.WHITE, 0, 0))
	v.add_child(_content)
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(holder)
	for id in ["wiki", "minwon"]:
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
	b.add_theme_stylebox_override("disabled", UISkin.flat(Color("#e5e7eb"), 6, 6, LINE, 2))
	b.add_theme_color_override("font_disabled_color", SUB)
	return b

func _scroll() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	return sc

## --- tab 1: 구포 생물위키 ---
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
	var badge := UISkin.text("구포 생물위키", 13, Color("#12a150"))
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
		var fb := _btn("%s (%d)" % [str(f.label), int(f.total)] if int(f.tier) == -1 else str(f.label), INK if on else Color("#f3f4f6"), Color.WHITE if on else INK, 13)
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
	fh.add_child(UISkin.text("카드를 클릭하면 상세 생태 확인", 13, SUB))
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
		card.custom_minimum_size = Vector2(0, 128)
		var uniq: bool = int(c.tier) == 4 and c.discovered
		card.add_theme_stylebox_override("normal", UISkin.flat(Color("#fffbeb") if uniq else (Color.WHITE if c.discovered else Color("#f3f4f6")), 8, 6, Color("#f59e0b") if uniq else LINE, 2))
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
		var tb := UISkin.text(str(c.tier_label), 13, Color.WHITE)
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
		var nl := UISkin.text(str(c.name), 13, INK if c.discovered else SUB)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(nl)
		var owned: float = float(GameState.army_counts.get(c.id, 0.0))
		var sub := "미발견" if not c.discovered else ("특별 효과 발동 중" if uniq and owned >= 1.0 else "보유 ×%s" % IncData.fmt_num(owned))
		var sl := UISkin.text(sub, 13, Color("#b45309") if uniq else SUB)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(sl)
		var desc: String = "%s — %s" % [str(c.name), str(c.desc)]
		card.pressed.connect(func(): notify(desc))
		grid.add_child(card)

## --- tab 2: 구포 민원24 ---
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
	bv.add_child(UISkin.text("민원 도장으로 승인된 조례는 다음 도전에도 계속 유지됩니다.", 13, Color("#c7d2fe")))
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
		card.add_theme_stylebox_override("panel", UISkin.flat(Color("#f8fafc") if not r.is_max else Color("#fefce8"), 6, 10, LINE, 2))
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)
		var th := HBoxContainer.new()
		var tn := UISkin.text(str(r.name), 14, INK, true)
		tn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		th.add_child(tn)
		th.add_child(UISkin.text("MAX" if r.is_max else str(r.lv_text), 13, Color("#dc2626") if r.is_max else SUB))
		cv.add_child(th)
		var d := UISkin.text(str(r.desc), 13, SUB)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(d)
		var fh := HBoxContainer.new()
		var cost := UISkin.text("조례 시행 중" if r.is_max else str(r.cost_text), 13, SUB if r.is_max else Color("#dc2626"))
		cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fh.add_child(cost)
		if r.is_max:
			var stamp_img := UISkin.image("ui_stamp_approved_red", Vector2(66, 66), TextureRect.STRETCH_SCALE)
			stamp_img.rotation_degrees = -12
			stamp_img.position = Vector2(-74, -40)
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(1, 1)
			holder.add_child(stamp_img)
			fh.add_child(holder)
		else:
			var ap := _btn("민원 신청", NAVY, Color.WHITE, 14, Vector2(92, 32))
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
