extends Control
class_name GuguMarketApp
## ADR-019 · ADR-020 · ADR-027 evening phone app: 0.35s splash, [구구은행] push banner,
## 5 bottom tabs (장비 거래 · 동네생활 · 먹이 마트 · 동물 팔기 · 내 정보, ADR-039) and detail pages with
## four ways to close (right click, click outside the phone, ESC, back / auto after done).
## Lives inside MarketPhone.app (350×626). Every value comes from IMPL view models.

const UISkin = preload("res://scripts/ui_skin.gd")
const ORANGE := Color("#ff6f0f")
const INK := Color("#1e1e24")
const SUB := Color("#868b94")
const LINE := Color("#eceef1")
const SOFT := Color("#f2f3f6")
const GREEN := Color("#12a150")
const RED := Color("#e03131")
const BLUE := Color("#2563eb")
## 동네생활 태그 색 [글자/버튼, 옅은 바탕, 보상 카드 테두리]
const COMM_COLORS := {
	"share": [ORANGE, Color("#fff1e5"), Color("#f3d9bd")],
	"news": [BLUE, Color("#e8f0ff"), Color("#bcd2fb")],
	"chat": [Color("#4d5159"), SOFT, LINE],
}
## 사진이 어울리는 잡담 글 (CSV에는 사진 열이 없다)
const COMM_PHOTOS := {"chat_01": "ui_comm_photo_01_plaza", "chat_09": "ui_comm_photo_02_rooftop"}
const TABS := [
	{"id": "home", "label": "장비 거래", "icon": "home"},
	{"id": "comm", "label": "동네생활", "icon": "comm"},
	{"id": "mart", "label": "먹이 마트", "icon": "mart"},
	{"id": "sell", "label": "동물 팔기", "icon": "sell"},
	{"id": "my", "label": "내 정보", "icon": "my"},
]

var status_draw: Callable          # MarketPhone.draw_status
var tab := "home"
var detail_open := false
var detail_kind := ""
var nav_buttons: Dictionary = {}   # id -> Button
var pages: Dictionary = {}         # id -> Control (page root)
var lists: Dictionary = {}         # id -> VBoxContainer (rows)
var detail_action_btn: Button

var _banner: PanelContainer
var _bank_icon: TextureRect
var _bank_balance: Label
var _bank_note: Label
var _bank_tween: Tween
var _stack: Control
var _detail: VBoxContainer
var _detail_body: VBoxContainer
var _detail_scroll: ScrollContainer
var _detail_bar: HBoxContainer
var _nav: HBoxContainer
var _splash: Control
var _comm_category := "all"
var _comm_chips: HBoxContainer
var _home_reroll: Button
var _mart_reroll: Button
var _sell_bonus: Label
var _sell_quota: Label
var _sell_left: Label
var _my_count: Label
var _detail_ctx: Dictionary = {}
var _sell_preview_widgets: Dictionary = {}
var _popup: Control
var _rows_dirty := true
var _sell_badge: Label
var _badge_tween: Tween
var _nudge: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	bar.custom_minimum_size.y = 30
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func():
		bar.draw_string(FontScope.PHONE_BOLD, Vector2(26, 21), "19:42", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
		if status_draw.is_valid():
			bar.draw_set_transform(Vector2(0, 6))
			status_draw.call(bar)
	)
	v.add_child(bar)
	_build_banner(v)

	_stack = Control.new()
	_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stack.clip_contents = true
	v.add_child(_stack)
	_build_home()
	_build_comm()
	_build_mart()
	_build_sell()
	_build_my()
	_build_detail()

	var nav_line := ColorRect.new()
	nav_line.color = LINE
	nav_line.custom_minimum_size.y = 1
	v.add_child(nav_line)
	_nav = HBoxContainer.new()
	_nav.custom_minimum_size.y = 70
	_nav.add_theme_constant_override("separation", 0)
	v.add_child(_nav)
	for t in TABS:
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 70
		b.flat = true
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var bv := VBoxContainer.new()
		bv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bv.offset_top = 4
		bv.offset_bottom = -20
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		bv.add_theme_constant_override("separation", 1)
		bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bv)
		var ic := UISkin.image("ui_nav_%s_off" % t.icon, Vector2(26, 26))
		ic.name = "Icon"
		bv.add_child(ic)
		var lb := UISkin.text(t.label, 10, SUB)
		lb.name = "Label"
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bv.add_child(lb)
		var id: String = t.id
		b.pressed.connect(func(): set_tab(id))
		nav_buttons[id] = b
		if id == "sell":
			# [JUICE] 판매 유도: 빵값이 모자랄 때 동물팔기 탭에 맥박 뛰는 배지
			_sell_badge = UISkin.text("!", 11, Color.WHITE, true)
			_sell_badge.name = "SellBadge"
			_sell_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_sell_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_sell_badge.add_theme_stylebox_override("normal", UISkin.flat(RED, 9, 0))
			_sell_badge.anchor_left = 0.5
			_sell_badge.anchor_right = 0.5
			_sell_badge.offset_left = 6
			_sell_badge.offset_right = 24
			_sell_badge.offset_top = 4
			_sell_badge.offset_bottom = 22
			_sell_badge.pivot_offset = Vector2(9, 9)
			_sell_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_sell_badge.visible = false
			b.add_child(_sell_badge)
		_nav.add_child(b)
	# home indicator bar
	var home_bar := ColorRect.new()
	home_bar.color = INK
	home_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_bar.anchor_left = 0.5
	home_bar.anchor_right = 0.5
	home_bar.anchor_top = 1
	home_bar.anchor_bottom = 1
	home_bar.offset_left = -52
	home_bar.offset_right = 52
	home_bar.offset_top = -8
	home_bar.offset_bottom = -4
	add_child(home_bar)
	_build_splash()
	GameState.money_changed.connect(_on_money_changed)

## Called when the phone comes out of the pocket.
func opened() -> void:
	_close_popup()
	tab = "home"
	_comm_category = "all"
	close_detail(false)
	_rows_dirty = true
	refresh()
	_show_splash()

func refresh() -> void:
	if not is_inside_tree():
		return
	_nudge = GameState.get_market_sell_nudge()
	_refresh_sell_badge()
	_refresh_banner()
	for id in pages:
		(pages[id] as Control).visible = id == tab and not detail_open
	_detail.visible = detail_open
	_nav.visible = not detail_open
	for t in TABS:
		var b: Button = nav_buttons[t.id]
		var on: bool = t.id == tab
		(b.find_child("Icon", true, false) as TextureRect).texture = UISkin.tex("ui_nav_%s_%s" % [t.icon, "on" if on else "off"])
		(b.find_child("Label", true, false) as Label).add_theme_color_override("font_color", INK if on else SUB)
	match tab:
		"home": _refresh_home()
		"comm": _refresh_comm()
		"mart": _refresh_mart()
		"sell": _refresh_sell()
		"my": _refresh_my()
	if detail_open:
		_refresh_detail_bar()
		if detail_kind == "sell":
			_update_sell_preview(-1.0)

func set_tab(id: String) -> void:
	if detail_open:
		close_detail(false)
	tab = id
	Sfx.play_ui_click()
	refresh()
	var page: Control = pages[id]
	var sc := page.find_child("Scroll", true, false) as ScrollContainer
	if sc:
		sc.scroll_vertical = 0

func _input(event: InputEvent) -> void:
	# ① right click anywhere on the phone closes a detail page.
	if detail_open and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			go_back()
			get_viewport().set_input_as_handled()

## ESC · 우클릭 · 폰 바깥 클릭: 확인 팝업이 떠 있으면 팝업부터 닫는다.
func go_back() -> void:
	if popup_open():
		_close_popup()
	else:
		close_detail()

## ===================================================================== banner
func _build_banner(parent: Control) -> void:
	var m := MarginContainer.new()
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 10)
	m.add_theme_constant_override("margin_top", 2)
	m.add_theme_constant_override("margin_bottom", 4)
	parent.add_child(m)
	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", UISkin.flat(Color("#f4f7fb"), 12, 8, Color("#dde5f0"), 1))
	m.add_child(_banner)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	_banner.add_child(h)
	_bank_icon = UISkin.image("ui_ico_gugubank", Vector2(26, 26))
	h.add_child(_bank_icon)
	_bank_balance = UISkin.text("₩0", 17, INK, true)
	_bank_balance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bank_balance.clip_text = true
	h.add_child(_bank_balance)
	_bank_note = UISkin.text("구구은행", 11, SUB)
	_bank_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(_bank_note)

func _refresh_banner() -> void:
	var m: Dictionary = GameState.get_bank_banner_model()
	_bank_balance.text = IncData.fmt_won(int(m.balance))
	if _bank_tween == null or not _bank_tween.is_running():
		_bank_note.text = str(m.app_name)
		_bank_note.add_theme_color_override("font_color", SUB)
		_bank_icon.texture = UISkin.tex("ui_ico_gugubank")
		if bool(_nudge.get("active", false)):
			_bank_note.text = "빵값 %s 부족" % IncData.fmt_won(int(_nudge.shortfall))
			_bank_note.add_theme_color_override("font_color", RED)

func _on_money_changed(delta: int, _balance: int, _reason: String) -> void:
	if not is_visible_in_tree() or delta == 0:
		return
	var m: Dictionary = GameState.get_bank_banner_model()
	var dep := delta > 0
	_bank_balance.text = IncData.fmt_won(int(m.balance))
	_bank_note.text = str(m.last.get("text", ""))
	_bank_note.add_theme_color_override("font_color", GREEN if dep else RED)
	_bank_icon.texture = UISkin.tex("ui_ico_gugubank_green" if dep else "ui_ico_gugubank")
	var tint := Color("#e7f8ee") if dep else Color("#fdecec")
	var sb: StyleBoxFlat = _banner.get_theme_stylebox("panel").duplicate()
	_banner.add_theme_stylebox_override("panel", sb)
	if _bank_tween:
		_bank_tween.kill()
	_banner.pivot_offset = _banner.size * 0.5
	_bank_tween = create_tween()
	sb.bg_color = tint
	_banner.scale = Vector2(1.04, 1.04)
	_bank_tween.tween_property(_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bank_tween.tween_interval(1.6)
	_bank_tween.tween_property(sb, "bg_color", Color("#f4f7fb"), 0.5)
	_bank_tween.tween_callback(_refresh_banner)
	Sfx.play_bank_ding()

## ====================================================================== pages
func _page(id: String, title: String, right: Control = null) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 0)
	_stack.add_child(page)
	pages[id] = page
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 40
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_left", 14)
	hm.add_theme_constant_override("margin_right", 12)
	page.add_child(hm)
	hm.add_child(head)
	var t := UISkin.text(title, 17, INK, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(t)
	if right:
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(right)
	page.add_child(_line())
	var sc := _scroll()
	page.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	sc.add_child(list)
	lists[id] = list
	return page

func _scroll() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.name = "Scroll"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_drag_scroll(sc)
	return sc

## Click-drag scrolling like a real phone (mouse wheel works natively).
func _drag_scroll(sc: ScrollContainer) -> void:
	var state := {"down": false, "moved": 0.0}
	sc.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			sc.scroll_vertical -= int(e.relative.y)
	)
	sc.child_entered_tree.connect(func(_c): pass)
	sc.set_meta("drag", state)

func _line(h := 1, col := LINE) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.custom_minimum_size.y = h
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _chip(text: String, fg := SUB, bg := SOFT, size := 11) -> Label:
	var l := UISkin.text(text, size, fg)
	l.add_theme_stylebox_override("normal", UISkin.flat(bg, 6, 4))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

func _small_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	UISkin.app_button(b, SOFT, INK, 8, 11)
	b.custom_minimum_size = Vector2(0, 26)
	return b

func _photo(tex: Texture2D, side := 74.0, dim := false) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(side, side)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UISkin.flat(Color("#f3efe8"), 10, 0)
	p.add_theme_stylebox_override("panel", sb)
	p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var r := UISkin.image("", Vector2(side, side), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	r.texture = tex
	if dim:
		r.modulate = Color(0.75, 0.75, 0.75, 0.6)
	p.add_child(r)
	return p

## A full-width tappable row: [photo] title / meta / price.
func _row(photo: Control, lines: Array, on_tap: Callable, dim := false, corner_text := "") -> Button:
	var b := Button.new()
	b.flat = true
	b.custom_minimum_size.y = 98
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var hover := UISkin.flat(Color("#fafafa"), 0, 0)
	for st in ["normal", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", UISkin.flat(Color("#f2f2f2"), 0, 0))
	b.add_theme_stylebox_override("hover_pressed", UISkin.flat(Color("#f2f2f2"), 0, 0))
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 14
	h.offset_right = -14
	h.offset_top = 12
	h.offset_bottom = -12
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	photo.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(photo)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	for line in lines:
		var c: Control = line
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(c)
	if corner_text != "":
		var c := UISkin.text(corner_text, 10, SUB)
		c.anchor_left = 1
		c.anchor_right = 1
		c.anchor_top = 1
		c.anchor_bottom = 1
		c.offset_left = -80
		c.offset_right = -14
		c.offset_top = -24
		c.offset_bottom = -8
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(c)
	if dim:
		b.modulate = Color(1, 1, 1, 0.55)
	b.pressed.connect(on_tap)
	return b

func _hrow(items: Array, sep := 5) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for it in items:
		(it as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(it)
	return h

func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func _meta_minutes(seed_key: String) -> int:
	return 2 + abs(hash([seed_key, GameState.total_day])) % 40

## --- 1. 장비 거래 (중고 장비) ---
func _build_home() -> void:
	_home_reroll = _small_button("↻ ₩1k")
	_home_reroll.pressed.connect(func(): GameState.reroll_market())
	_page("home", "장비 거래", _home_reroll)

func _refresh_home() -> void:
	var m: Dictionary = GameState.get_market_shop_model()
	_home_reroll.text = "↻ " + str(m.reroll_text).trim_prefix("갱신 ")
	_home_reroll.disabled = not m.can_reroll
	var list: VBoxContainer = lists.home
	_clear(list)
	_add_nudge_card(list)
	if m.equips.is_empty():
		list.add_child(_empty("오늘 물건은 다 팔렸어요"))
	for e in m.equips:
		var title := UISkin.text(str(e.name), 15, INK)
		var meta := UISkin.text("%s · 끌올 %d분 전" % [str(e.seller).split(" ")[0], _meta_minutes(e.id)], 11, SUB)
		var price := UISkin.text("거래완료" if e.sold else str(e.price_text).trim_prefix("₩") + "원", 16, SUB if e.sold else (INK if e.affordable else RED), true)
		var tag := _chip(str(e.short_tag), ORANGE, Color("#fff1e5"), 10)
		var photo := _photo(ModelPhoto.equip(e.id), 74, e.sold)
		var ec: Dictionary = e
		list.add_child(_row(photo, [title, meta, price, _hrow([tag])], func(): open_detail("equip", ec), e.sold, "관심 %d" % (3 + abs(hash(e.id)) % 12)))
		list.add_child(_line())

## --- 2. 동네생활 (커뮤니티) ---
func _build_comm() -> void:
	var page := _page("comm", "동네생활")
	_comm_chips = HBoxContainer.new()
	_comm_chips.add_theme_constant_override("separation", 6)
	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_left", 12)
	cm.add_theme_constant_override("margin_top", 8)
	cm.add_theme_constant_override("margin_bottom", 8)
	cm.add_child(_comm_chips)
	page.add_child(cm)
	page.move_child(cm, 2)
	for c in IncData.COMMUNITY_CATEGORIES:
		var b := Button.new()
		b.text = str(c.label)
		b.custom_minimum_size.y = 26
		var cid: String = c.id
		b.pressed.connect(func():
			_comm_category = cid
			Sfx.play_ui_click()
			_refresh_comm()
		)
		b.set_meta("cat", cid)
		_comm_chips.add_child(b)

func _refresh_comm() -> void:
	for b in _comm_chips.get_children():
		var cat: String = b.get_meta("cat")
		var on: bool = cat == _comm_category
		var tint: Color = COMM_COLORS[cat][0] if cat in ["share", "news"] else INK
		UISkin.app_button(b, tint if on else Color.WHITE, Color.WHITE if on else tint, 13, 12)
		if not on:
			b.add_theme_stylebox_override("normal", UISkin.flat(Color.WHITE, 13, 8, Color("#d9dce1"), 1))
	var m: Dictionary = GameState.get_community_model(_comm_category)
	var list: VBoxContainer = lists.comm
	_clear(list)
	if m.posts.is_empty():
		list.add_child(_empty("아직 올라온 글이 없어요"))
	for p in m.posts:
		var col: Array = COMM_COLORS[p.category]
		var body := UISkin.text(str(p.text), 13, INK)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.max_lines_visible = 2
		body.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var top: Array = [_chip(str(p.tag), col[0], col[1], 10)]
		if p.reward_name != "":
			top.append(UISkin.text(str(p.reward_name), 12, col[0], true))
		if p.action == "mine" or p.action == "locked":
			top.append(_chip(str(p.action_text), GREEN if p.action == "mine" else SUB, Color("#e7f8ee") if p.action == "mine" else SOFT, 10))
		var meta := UISkin.text("%s · 공감 %d" % [p.meta_text, int(p.likes)], 11, SUB)
		var pc: Dictionary = p
		var tex := _comm_thumb(p)
		var row := _row(_photo(tex, 64), [_hrow(top), body, meta], func(): open_detail("comm", pc))
		if tex == null:
			(row.get_child(0) as Control).get_child(0).hide()   # 사진 없는 잡담은 글만
		row.custom_minimum_size.y = 104
		row.set_meta("post", str(p.id))
		list.add_child(row)
		list.add_child(_line())

func _comm_thumb(p: Dictionary) -> Texture2D:
	if p.reward_type == "bait":
		return ModelPhoto.bait(p.reward_id)
	if p.reward_type == "money":
		return UISkin.tex("ui_ico_gugubank_green")
	return UISkin.tex(COMM_PHOTOS.get(p.id, ""))

## ADR-038 글 상세: 작성자 → 글 → 보상 카드 1장. 신청 상태는 본문 배너 없이 하단 버튼과 팝업으로만.
func _detail_comm(p: Dictionary) -> void:
	var col: Array = COMM_COLORS[p.category]
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 10)
	var av := UISkin.text(str(p.author).substr(0, 1), 15, INK, true)
	av.custom_minimum_size = Vector2(38, 38)
	av.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av.add_theme_stylebox_override("normal", UISkin.flat(Color("#ffdcab") if p.category != "chat" else SOFT, 19, 0, INK, 2))
	who.add_child(av)
	var wv := VBoxContainer.new()
	wv.alignment = BoxContainer.ALIGNMENT_CENTER
	wv.add_theme_constant_override("separation", 0)
	wv.add_child(UISkin.text(str(p.author), 14, INK, true))
	wv.add_child(UISkin.text(str(p.meta_text), 11, SUB))
	who.add_child(wv)
	_detail_body.add_child(_pad(who, 14, 10))
	_detail_body.add_child(_line())
	var note: String = {"share": " · 100% 확정", "news": " · 확률 이벤트"}.get(p.category, "")
	_detail_body.add_child(_pad(_hrow([_chip(str(p.tag) + note, col[0], col[1], 11)]), 14, 10))
	var body := UISkin.text(str(p.text), 14, INK)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_constant_override("line_spacing", 5)
	_detail_body.add_child(_pad(body, 14, 2))
	if COMM_PHOTOS.has(p.id):
		var ph := _photo(_comm_thumb(p), 0)
		ph.custom_minimum_size = Vector2(0, 180)
		(ph.get_child(0) as Control).custom_minimum_size = Vector2(0, 180)
		_detail_body.add_child(_pad(ph, 14, 12))
	if p.reward_name != "":
		_detail_body.add_child(_pad(_reward_card(p, col), 14, 16))
	# 보조 = 작고 옅은 공감, 1순위 = 남은 폭을 다 쓰는 신청 버튼
	var like := Button.new()
	like.name = "Like"
	like.custom_minimum_size = Vector2(82, 46)
	var pid: String = p.id
	like.pressed.connect(func():
		GameState.toggle_community_like(pid)
		Sfx.play_ui_click()
		_refresh_detail_bar()
	)
	_detail_bar.add_child(like)
	detail_action_btn = null
	if p.action == "":
		return
	detail_action_btn = Button.new()
	detail_action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_action_btn.custom_minimum_size.y = 46
	UISkin.app_button(detail_action_btn, col[0], Color.WHITE, 12, 16)
	detail_action_btn.add_theme_font_override("font", UISkin.TITLE)
	detail_action_btn.pressed.connect(func():
		if GameState.claim_community_post(pid):
			_show_claim_popup(p)
	)
	_detail_bar.add_child(detail_action_btn)

func _reward_card(p: Dictionary, col: Array) -> Control:
	var card := PanelContainer.new()
	card.name = "RewardCard"
	card.add_theme_stylebox_override("panel", UISkin.flat(Color("#fffaf2") if p.category == "share" else Color("#f6f9ff"), 12, 12, col[2], 2))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	h.add_child(_photo(_comm_thumb(p), 64))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	h.add_child(v)
	var badge: String = "%d%% 당첨" % p.chance if p.category == "news" else "%d칸" % p.reward_size
	v.add_child(_hrow([UISkin.text(str(p.reward_name), 16, INK, true), _chip(badge, INK, Color("#ffd648"), 11)], 8))
	if p.reward_note != "":
		v.add_child(UISkin.text(("%d칸 · " % p.reward_size if p.category == "news" else "") + str(p.reward_note), 11, SUB))
	v.add_child(UISkin.text("자취방 복귀 시 창고로 자동 수령!" if p.category == "share" else "결과는 자취방 복귀 시 문자로!", 12, GREEN if p.category == "share" else BLUE, true))
	return card

func popup_open() -> bool:
	return _popup != null

func _close_popup() -> void:
	if _popup:
		_popup.queue_free()
		_popup = null

## 신청 확인 팝업 (폰 화면 중앙, 하루에 한 번씩만 뜬다)
func _show_claim_popup(p: Dictionary) -> void:
	_close_popup()
	var share: bool = p.category == "share"
	var col: Color = COMM_COLORS[p.category][0]
	_popup = Control.new()
	_popup.name = "ClaimPopup"
	_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_popup)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup.add_child(center)
	var box := PanelContainer.new()
	box.custom_minimum_size.x = 286
	box.add_theme_stylebox_override("panel", UISkin.flat(Color.WHITE, 16, 18, INK, 3))
	center.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	box.add_child(v)
	var check := Control.new()
	check.custom_minimum_size = Vector2(46, 46)
	check.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	check.draw.connect(func():
		check.draw_circle(Vector2(23, 23), 22, Color(col, 0.12), true, -1, true)
		check.draw_arc(Vector2(23, 23), 21, 0, TAU, 48, col, 2.5, true)
		check.draw_polyline(PackedVector2Array([Vector2(14, 24), Vector2(21, 31), Vector2(33, 17)]), col, 4.0, true)
	)
	v.add_child(check)
	for line in [["나눔 신청 완료!" if share else "이벤트 응모 완료!", 18, INK, true],
			["%s · %s" % [p.author, p.reward_name], 12, SUB, false],
			["자취방 복귀 시 창고로\n자동 수령됩니다." if share else "당첨 결과는 자취방 복귀 시\n문자로 도착합니다.", 13, col, true]]:
		var l := UISkin.text(line[0], line[1], line[2], line[3])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
	var ok := Button.new()
	ok.name = "Ok"
	ok.text = "확인"
	ok.custom_minimum_size.y = 44
	UISkin.app_button(ok, col, Color.WHITE, 12, 16)
	ok.add_theme_font_override("font", UISkin.TITLE)
	ok.pressed.connect(func():
		Sfx.play_ui_click()
		_close_popup()
	)
	v.add_child(ok)
	Sfx.play_stamp()
	box.scale = Vector2.ONE * 0.86
	box.resized.connect(func(): box.pivot_offset = box.size * 0.5)
	box.create_tween().tween_property(box, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## --- 3. 먹이 마트 ---
func _build_mart() -> void:
	_mart_reroll = _small_button("↻ ₩1k")
	_mart_reroll.pressed.connect(func(): GameState.reroll_market())
	_page("mart", "먹이 마트", _mart_reroll)

func _refresh_mart() -> void:
	var m: Dictionary = GameState.get_market_shop_model()
	_mart_reroll.text = "↻ " + str(m.reroll_text).trim_prefix("갱신 ")
	_mart_reroll.disabled = not m.can_reroll
	var list: VBoxContainer = lists.mart
	_clear(list)
	_add_nudge_card(list)
	if m.baits.is_empty():
		list.add_child(_empty("오늘 물건은 다 팔렸어요"))
	for b in m.baits:
		var title := UISkin.text(str(b.name), 15, INK)
		var dots := _dots_row("가방 %d칸" % int(b.size), int(b.size), 3)
		var price := UISkin.text("거래완료" if b.sold else str(b.price_text).trim_prefix("₩") + "원", 16, SUB if b.sold else (INK if b.affordable else RED), true)
		var bc: Dictionary = b
		var lines: Array = [title, dots, price]
		var pb: Dictionary = _nudge.get("per_bait", {})
		if not b.sold and not b.affordable and pb.has(str(b.id)):
			lines.append(UISkin.text("%s %d마리 팔면 살 수 있어요" % [str(_nudge.name), int(pb[str(b.id)])], 11, GREEN))
		list.add_child(_row(_photo(ModelPhoto.bait(b.id), 74, b.sold), lines, func(): open_detail("bait", bc), b.sold))
		list.add_child(_line())

func _dots_row(label: String, filled: int, total: int, col := ORANGE) -> HBoxContainer:
	var l := UISkin.text(label, 11, SUB)
	var d := UISkin.text("●".repeat(filled) + "○".repeat(maxi(0, total - filled)), 10, col)
	return _hrow([l, d])

## --- 4. 동물 팔기 ---
func _build_sell() -> void:
	_sell_bonus = UISkin.text("", 11, GREEN)
	var page := _page("sell", "동물 팔기", _sell_bonus)
	var qm := MarginContainer.new()
	for s in ["left", "right"]:
		qm.add_theme_constant_override("margin_" + s, 12)
	qm.add_theme_constant_override("margin_top", 8)
	qm.add_theme_constant_override("margin_bottom", 4)
	var qp := PanelContainer.new()
	qp.add_theme_stylebox_override("panel", UISkin.flat(Color("#fff8ec"), 8, 8, Color("#ffe2b8"), 1))
	qm.add_child(qp)
	var qh := HBoxContainer.new()
	qp.add_child(qh)
	_sell_quota = UISkin.text("", 12, INK)
	_sell_quota.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qh.add_child(_sell_quota)
	_sell_left = UISkin.text("", 12, ORANGE)
	qh.add_child(_sell_left)
	page.add_child(qm)
	page.move_child(qm, 2)

func _refresh_sell() -> void:
	var m: Dictionary = GameState.get_market_sell_model()
	_sell_bonus.text = "  ".join(m.bonus_chips)
	var dots := ""
	for d in m.dots:
		dots += "●" if d else "○"
	_sell_quota.text = "오늘 판매 " + dots
	_sell_left.text = "남은 %d/%d건" % [int(m.sales_left), int(m.sales_max)]
	var list: VBoxContainer = lists.sell
	_clear(list)
	if m.rows.is_empty():
		list.add_child(_empty("아직 팔 친구가 없어요"))
	elif int(m.sales_left) == 0:
		list.add_child(_empty("오늘 판매글은 다 올렸어요 (내일 3건)"))
	var rows: Array = (m.rows as Array).duplicate()
	var rec: String = str(_nudge.get("cid", ""))
	# [JUICE] 이탈 없는 기본종을 맨 위로 (추천 종이 가장 위)
	rows.sort_custom(func(a, b):
		var ka: int = (0 if str(a.cid) == rec else 1) if float(a.depart_one) <= 0.0 and int(a.tier) == 0 else 2
		var kb: int = (0 if str(b.cid) == rec else 1) if float(b.depart_one) <= 0.0 and int(b.tier) == 0 else 2
		return ka < kb)
	for r in rows:
		var name_l := UISkin.text(str(r.name), 15, INK)
		var owned := UISkin.text("×" + str(r.owned_text), 12, SUB)
		var items: Array = [name_l, owned]
		if str(r.depart_chip) != "":
			items.append(_chip(str(r.depart_chip), RED, Color("#ffecec"), 10))
		elif int(r.tier) == 0 and float(r.depart_one) <= 0.0:
			items.append(_chip("추천" if str(r.cid) == rec else "이탈 없음", Color.WHITE if str(r.cid) == rec else GREEN, ORANGE if str(r.cid) == rec else Color("#e7f8ee"), 10))
		var dep := UISkin.text(str(r.depart_one_text), 11, SUB)
		var price := UISkin.text(str(r.unit_price_text).trim_prefix("₩") + "원", 16, INK, true)
		var photo := VBoxContainer.new()
		photo.add_theme_constant_override("separation", -14)
		photo.add_child(_photo(ModelPhoto.creature(r.cid), 74))
		var badge := _chip(str(r.tier_label), INK, r.tier_color, 10)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		photo.add_child(badge)
		var rc: Dictionary = r
		list.add_child(_row(photo, [_hrow(items), dep, price], func(): open_detail("sell", rc), not r.can_sell))
		list.add_child(_line())

## --- 5. 내 정보 ---
func _build_my() -> void:
	_page("my", "내 정보")

func _refresh_my() -> void:
	var m: Dictionary = GameState.get_my_gugu_model()
	var list: VBoxContainer = lists.my
	_clear(list)
	var prof := HBoxContainer.new()
	prof.add_theme_constant_override("separation", 12)
	prof.add_child(UISkin.image("ui_ico_profile_kimgugu", Vector2(58, 58)))
	var pv := VBoxContainer.new()
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	var parts: PackedStringArray = str(m.profile_text).split(" · ")
	pv.add_child(UISkin.text(parts[0], 17, INK, true))
	pv.add_child(UISkin.text(parts[1] if parts.size() > 1 else "", 11, SUB))
	prof.add_child(pv)
	list.add_child(_pad(prof, 14, 12))
	list.add_child(_line(8, SOFT))
	var worn := 0
	for e in m.equips:
		worn += 0 if e.empty else 1
	var head := HBoxContainer.new()
	var ht := UISkin.text("착용 중인 장비", 14, INK, true)
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(ht)
	head.add_child(UISkin.text("%d / %d" % [worn, m.equips.size()], 12, SUB))
	list.add_child(_pad(head, 14, 10))
	for e in m.equips:
		var ph := _photo(ModelPhoto.equip(e.equip_id) if not e.empty else null, 44, e.empty)
		var tag := _chip(str(e.slot_label), ORANGE if not e.empty else SUB, Color("#fff1e5") if not e.empty else SOFT, 10)
		var nm := UISkin.text(str(e.name), 14, SUB if e.empty else INK)
		var ds := UISkin.text("장비 거래에서 구매" if e.empty else str(e.desc), 11, SUB)
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var ec: Dictionary = e
		var row := _row(ph, [_hrow([tag, nm]), ds], func(): open_detail("my", ec), false)
		row.custom_minimum_size.y = 70
		list.add_child(row)
		list.add_child(_line())
	if m.has_uniques:
		list.add_child(_line(8, SOFT))
		var uh := HBoxContainer.new()
		var ut := UISkin.text("합류한 특별한 동물", 14, INK, true)
		ut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		uh.add_child(ut)
		uh.add_child(UISkin.text("%d / 6" % m.uniques.size(), 12, SUB))
		list.add_child(_pad(uh, 14, 10))
		for u in m.uniques:
			var uv := VBoxContainer.new()
			uv.add_child(UISkin.text(str(u.name), 14, INK))
			var al := UISkin.text(str(u.aura), 11, Color("#b7791f"))
			al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			uv.add_child(al)
			var uhb := HBoxContainer.new()
			uhb.add_theme_constant_override("separation", 10)
			var up := _photo(ModelPhoto.creature(u.id), 44)
			up.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			uhb.add_child(up)
			uv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			uhb.add_child(uv)
			list.add_child(_pad(uhb, 14, 6))

func _pad(c: Control, x := 14, y := 10) -> MarginContainer:
	var m := MarginContainer.new()
	for s in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, x)
	for s in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, y)
	m.add_child(c)
	return m

func _empty(text: String) -> Control:
	var l := UISkin.text(text, 13, SUB)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return _pad(l, 14, 40)

## ===================================================================== detail
func _build_detail() -> void:
	_detail = VBoxContainer.new()
	_detail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_detail.add_theme_constant_override("separation", 0)
	_detail.visible = false
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_stack.add_child(bg)
	bg.visible = false
	_detail.set_meta("bg", bg)
	_stack.add_child(_detail)
	_detail_scroll = _scroll()
	_detail.add_child(_detail_scroll)
	_detail_body = VBoxContainer.new()
	_detail_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_body.add_theme_constant_override("separation", 0)
	_detail_scroll.add_child(_detail_body)
	_detail.add_child(_line())
	var bm := MarginContainer.new()
	for s in ["left", "right"]:
		bm.add_theme_constant_override("margin_" + s, 14)
	bm.add_theme_constant_override("margin_top", 10)
	bm.add_theme_constant_override("margin_bottom", 18)
	_detail.add_child(bm)
	_detail_bar = HBoxContainer.new()
	_detail_bar.add_theme_constant_override("separation", 10)
	bm.add_child(_detail_bar)

func open_detail(kind: String, ctx: Dictionary) -> void:
	detail_open = true
	detail_kind = kind
	_detail_ctx = ctx
	(_detail.get_meta("bg") as Control).visible = true
	_clear(_detail_body)
	_clear(_detail_bar)
	_sell_preview_widgets.clear()
	var title: String = {"equip": "장비 거래", "bait": "먹이 마트", "sell": "동물 팔기", "my": "내 정보"}.get(kind, str(ctx.get("tag", "")))
	var right: String = {"equip": str(ctx.get("slot_label", "")), "bait": "내일 가방용"}.get(kind, "")
	if kind == "comm":
		right = {"share": "하루 1건 확정", "news": "하루 1건 응모"}.get(str(ctx.category), "")
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 32
	var back := Button.new()
	back.name = "Back"
	back.text = "‹  " + title
	UISkin.app_button(back, Color.WHITE, INK, 8, 17)
	back.add_theme_font_override("font", UISkin.TITLE)
	back.pressed.connect(func(): close_detail())
	head.add_child(back)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var rl := UISkin.text(right, 11, SUB)
	rl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(rl)
	_detail_body.add_child(_pad(head, 8, 4))
	_detail_body.add_child(_line())
	match kind:
		"equip": _detail_equip(ctx)
		"bait": _detail_bait(ctx)
		"sell": _detail_sell(ctx)
		"my": _detail_my(ctx)
		"comm": _detail_comm(ctx)
	_detail_scroll.scroll_vertical = 0
	Sfx.play_ui_click()
	refresh()

func close_detail(play := true) -> void:
	if not detail_open:
		return
	detail_open = false
	detail_kind = ""
	(_detail.get_meta("bg") as Control).visible = false
	if play:
		Sfx.play_ui_click()
	refresh()

func _hero(tex: Texture2D, badge: String, badge_col := ORANGE) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(0, 150)
	var bg := ColorRect.new()
	bg.color = Color("#f3efe8")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(bg)
	var img := UISkin.image("", Vector2.ZERO)
	img.texture = tex
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img.offset_top = 8
	img.offset_bottom = -8
	box.add_child(img)
	if badge != "":
		var b := _chip(badge, Color.WHITE, badge_col, 10)
		b.position = Vector2(12, 10)
		box.add_child(b)
	return box

func _effect_box(title: String, body: String, tint := Color("#fff6ef"), edge := Color("#ffd5b8"), title_col := ORANGE) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.flat(tint, 10, 10, edge, 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	v.add_child(UISkin.text(title, 11, title_col))
	var b := UISkin.text(body, 13, INK, true)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	return _pad(p, 14, 6)

func _para(text: String, size := 12, col := Color("#4d5159")) -> Control:
	var l := UISkin.text(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return _pad(l, 14, 6)

func _bottom_buy(price_text: String, sub: String, action_text: String, enabled: bool, action: Callable) -> void:
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 0)
	pv.add_child(UISkin.text(price_text, 18, INK, true))
	pv.add_child(UISkin.text(sub, 10, SUB))
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_bar.add_child(pv)
	detail_action_btn = Button.new()
	detail_action_btn.text = action_text
	detail_action_btn.custom_minimum_size = Vector2(104, 44)
	UISkin.app_button(detail_action_btn, ORANGE, Color.WHITE, 10, 15)
	detail_action_btn.disabled = not enabled
	detail_action_btn.pressed.connect(action)
	_detail_bar.add_child(detail_action_btn)

func _refresh_detail_bar() -> void:
	if detail_kind == "comm":
		var p := _find(GameState.get_community_model().posts, "id", _detail_ctx.id)
		var like := _detail_bar.get_node("Like") as Button
		like.text = "공감 %d" % int(p.likes)
		UISkin.app_button(like, SOFT, RED if p.liked else SUB, 12, 13)
		if p.action != "":
			detail_action_btn.text = str(p.action_text)
			detail_action_btn.disabled = p.action != "open"
		return
	# Re-evaluate the action button after money / stock changes.
	if detail_action_btn == null or not is_instance_valid(detail_action_btn):
		return
	match detail_kind:
		"equip":
			var e := _find(GameState.get_market_shop_model().equips, "slot_idx", _detail_ctx.slot_idx)
			detail_action_btn.disabled = e.is_empty() or not e.can_buy
		"bait":
			var b := _find(GameState.get_market_shop_model().baits, "slot_idx", _detail_ctx.slot_idx)
			detail_action_btn.disabled = b.is_empty() or not b.can_buy

func _find(arr: Array, key: String, val) -> Dictionary:
	for a in arr:
		if a.get(key) == val:
			return a
	return {}

func _detail_equip(e: Dictionary) -> void:
	_detail_body.add_child(_hero(ModelPhoto.equip(e.id), "거래완료" if e.sold else "문 앞 비대면 택배", SUB if e.sold else ORANGE))
	var seller := HBoxContainer.new()
	seller.add_theme_constant_override("separation", 8)
	var av := _chip(str(e.seller).substr(0, 1), ORANGE, Color("#fff1e5"), 13)
	seller.add_child(av)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 0)
	sv.add_child(UISkin.text(str(e.seller), 13, INK))
	sv.add_child(UISkin.text("구포동 · 끌올 %d분 전" % _meta_minutes(e.id), 10, SUB))
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seller.add_child(sv)
	seller.add_child(UISkin.text("%.1f°C" % float(e.manner_temp), 13, Color("#1971c2")))
	_detail_body.add_child(_pad(seller, 14, 10))
	_detail_body.add_child(_line())
	_detail_body.add_child(_pad(UISkin.text(str(e.name), 19, INK, true), 14, 8))
	_detail_body.add_child(_effect_box("장착 효과", str(e.desc)))
	var cur: Array = e.equipped_same_slot
	var cur_txt := "지금 같은 부위: 비어 있음" if cur.is_empty() else "지금 착용 중: " + ", ".join(cur.map(func(c): return str(c.name))) + " (교체 시 기존 폐기)"
	_detail_body.add_child(_para(cur_txt, 11, SUB))
	_detail_body.add_child(_para(str(e.market_flavor) + " 구매하시면 302호 문 앞 택배로 바로 보내드려요~", 12))
	var idx: int = e.slot_idx
	_bottom_buy(str(e.price_text).trim_prefix("₩") + "원", "배송비 무료", "거래완료" if e.sold else "구매하기", e.can_buy, func():
		if GameState.order_market_equip(idx):
			close_detail(false)
	)

func _detail_bait(b: Dictionary) -> void:
	_detail_body.add_child(_hero(ModelPhoto.bait(b.id), "거래완료" if b.sold else "즉시 창고 보관", SUB if b.sold else INK))
	_detail_body.add_child(_pad(UISkin.text(str(b.name), 19, INK, true), 14, 8))
	_detail_body.add_child(_para("%s · %s" % [str(b.seller), str(b.short_tag)], 11, SUB))
	var row := HBoxContainer.new()
	var rl := UISkin.text("가방 차지 칸수", 12, Color("#4d5159"))
	rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(rl)
	row.add_child(UISkin.text("%d칸 %s" % [int(b.size), "●".repeat(int(b.size))], 12, ORANGE))
	var rp := PanelContainer.new()
	rp.add_theme_stylebox_override("panel", UISkin.flat(Color("#f8f9fa"), 8, 10, LINE, 1))
	rp.add_child(row)
	_detail_body.add_child(_pad(rp, 14, 6))
	_detail_body.add_child(_effect_box("먹이 효과", str(b.desc)))
	_detail_body.add_child(_para("구매한 먹이는 302호 책상 위 에코백에 담아 내일 공원에 챙겨갈 수 있어요. (현재 보유: %d개)" % int(b.pantry_count), 12))
	var idx: int = b.slot_idx
	_bottom_buy(str(b.price_text).trim_prefix("₩") + "원", "바로 보관됨", "거래완료" if b.sold else "구매하기", b.can_buy, func():
		if GameState.order_market_bait(idx):
			close_detail(false)
	)

func _detail_my(e: Dictionary) -> void:
	_detail_body.add_child(_hero(ModelPhoto.equip(e.equip_id) if not e.empty else null, ("%s 비어 있음" if e.empty else "착용 중 (%s)") % str(e.slot_label), SUB if e.empty else Color("#1971c2")))
	_detail_body.add_child(_pad(UISkin.text(str(e.name), 19, INK, true), 14, 8))
	if not e.empty:
		_detail_body.add_child(_effect_box("지금 받는 효과", str(e.desc), Color("#eef5ff"), Color("#c5dcf8"), Color("#1971c2")))
	else:
		_detail_body.add_child(_para("아직 이 부위엔 아무것도 없어요. 장비 거래에서 동네 중고 장비를 찾아보세요.", 12))
	var info := Button.new()
	info.text = "구매한 장비는 302호 택배 개봉 시 바로 착용"
	info.disabled = true
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.custom_minimum_size.y = 44
	info.clip_text = true
	UISkin.app_button(info, SOFT, SUB, 10, 13)
	_detail_bar.add_child(info)
	detail_action_btn = null

## ADR-039: ① 수량 ② 받는 금액 ③ 큰 판매 버튼. 이탈 경고는 변종 · 특별한 동물일 때만 한 줄.
func _detail_sell(r: Dictionary) -> void:
	var card := HBoxContainer.new()
	card.add_theme_constant_override("separation", 12)
	card.add_child(_photo(ModelPhoto.creature(r.cid), 72))
	var cv := VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_child(UISkin.text(str(r.name), 18, INK, true))
	cv.add_child(UISkin.text("보유 %s마리" % str(r.owned_text), 13, SUB))
	card.add_child(cv)
	_detail_body.add_child(_pad(card, 14, 14))

	var qty := PanelContainer.new()
	qty.add_theme_stylebox_override("panel", UISkin.flat(Color("#f4f5f9"), 12, 8, Color("#dfe2e8"), 2))
	var qh := HBoxContainer.new()
	qh.add_theme_constant_override("separation", 6)
	qty.add_child(qh)
	var minus := _step_button("-", -1)
	qh.add_child(minus)
	var edit := LineEdit.new()
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.custom_minimum_size = Vector2(60, 44)
	edit.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	edit.context_menu_enabled = false
	edit.select_all_on_focus = true
	edit.add_theme_font_override("font", UISkin.TITLE)
	edit.add_theme_font_size_override("font_size", 20)
	edit.add_theme_color_override("font_color", INK)
	edit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	edit.add_theme_stylebox_override("focus", UISkin.flat(Color.WHITE, 8, 4, ORANGE, 2))
	qh.add_child(edit)
	var unit := UISkin.text("마리", 15, INK, true)
	unit.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	unit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unit.size_flags_vertical = Control.SIZE_FILL
	qh.add_child(unit)
	qh.add_child(_step_button("+", 1))
	var all := Button.new()
	all.name = "All"
	all.text = "전체"
	all.custom_minimum_size = Vector2(54, 44)
	UISkin.app_button(all, Color("#ffe9d9"), ORANGE, 10, 14)
	all.pressed.connect(func():
		Sfx.play_ui_click()
		set_sell_count(INF)
	)
	qh.add_child(all)
	_detail_body.add_child(_pad(qty, 14, 4))

	var pay := PanelContainer.new()
	pay.add_theme_stylebox_override("panel", UISkin.flat(Color("#fff9ec"), 12, 14, Color("#ffd648"), 2))
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 2)
	pay.add_child(pv)
	pv.add_child(UISkin.text("받는 금액", 12, SUB))
	var ph := HBoxContainer.new()
	pv.add_child(ph)
	var money_l := UISkin.text("", 27, ORANGE, true)
	money_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(money_l)
	var m: Dictionary = GameState.get_market_sell_model()
	var left := UISkin.text("남은 판매 %d/%d" % [int(m.sales_left), int(m.sales_max)], 12, SUB)
	left.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	left.size_flags_vertical = Control.SIZE_FILL
	ph.add_child(left)
	_detail_body.add_child(_pad(pay, 14, 10))
	var warn := UISkin.text("", 11, RED)
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.visible = r.is_unique or int(r.tier) > 0
	_detail_body.add_child(_pad(warn, 16, 0))

	detail_action_btn = Button.new()
	detail_action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_action_btn.custom_minimum_size.y = 58
	UISkin.app_button(detail_action_btn, ORANGE, Color.WHITE, 14, 19)
	detail_action_btn.add_theme_font_override("font", UISkin.TITLE)
	detail_action_btn.clip_text = true
	_detail_bar.add_child(detail_action_btn)
	_sell_preview_widgets = {"cid": r.cid, "count": 1.0, "edit": edit, "money": money_l, "warn": warn, "unique": r.is_unique}
	edit.text_submitted.connect(func(t):
		set_sell_count(float(t.to_int()))
		edit.release_focus()
	)
	edit.focus_exited.connect(func(): set_sell_count(float(edit.text.to_int())))
	var cid: String = r.cid
	detail_action_btn.pressed.connect(func():
		var p: Dictionary = GameState.get_sell_preview(cid, sell_count())
		if p.can_sell and GameState.sell_creature_on_market(cid, p.count):
			close_detail(false)
	)
	_update_sell_preview(float(r.get("preset", 1.0)))

## 수량 [-] [+]: 한 번 = 1마리, 누르고 있으면 점점 빨라진다 (수만 마리도 금방).
func _step_button(text: String, dir: int) -> Button:
	var b := Button.new()
	b.name = "Minus" if dir < 0 else "Plus"
	b.text = text
	b.custom_minimum_size = Vector2(44, 44)
	UISkin.app_button(b, Color.WHITE, INK, 10, 22)
	var hold := Timer.new()
	b.add_child(hold)
	var run := {"n": 0}
	hold.timeout.connect(func():
		run.n += 1
		hold.start(0.06)
		set_sell_count(sell_count() + dir * maxf(1.0, floor(pow(1.16, run.n))))
	)
	b.button_down.connect(func():
		run.n = 0
		Sfx.play_ui_click()
		set_sell_count(sell_count() + dir)
		hold.start(0.35)
	)
	b.button_up.connect(hold.stop)
	return b

func sell_count() -> float:
	return float(_sell_preview_widgets.get("count", 1.0))

func set_sell_count(n: float) -> void:
	_update_sell_preview(maxf(1.0, n))

func _update_sell_preview(value: float) -> void:
	var w := _sell_preview_widgets
	if w.is_empty():
		return
	var p: Dictionary = GameState.get_sell_preview(w.cid, w.count if value < 0.0 else value)
	w.count = float(p.count)
	(w.edit as LineEdit).text = str(int(p.count))
	(w.money as Label).text = "+" + IncData.fmt_won(int(p.money))
	(w.warn as Label).text = "특별한 동물을 팔면 이번 도전 동안 다시 못 만나고 특별 효과도 사라져요." if w.unique \
		else "팔면 다른 친구 %s마리가 실망해서 떠나요." % IncData.fmt_num(float(p.departed))
	detail_action_btn.text = "%s마리 팔기 (+%s)" % [IncData.fmt_num(float(p.count)), IncData.fmt_won(int(p.money))]
	detail_action_btn.disabled = not p.can_sell

## ===================================================================== splash
func _build_splash() -> void:
	_splash = Control.new()
	_splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_splash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_splash.visible = false
	add_child(_splash)
	var bg := ColorRect.new()
	bg.color = Color("#fffaf6")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_splash.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_splash.add_child(v)
	var icon := UISkin.image("ui_ico_gugumarket_splash", Vector2(96, 96))
	icon.name = "Icon"
	v.add_child(icon)
	var t := UISkin.text("구구마켓", 30, INK, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var s := UISkin.text("한울시 구포구 동네 직거래", 12, SUB)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)

func _show_splash() -> void:
	_splash.visible = true
	_splash.modulate.a = 1.0
	var icon: Control = _splash.find_child("Icon", true, false)
	icon.pivot_offset = Vector2(48, 48)
	icon.scale = Vector2.ONE * 0.7
	var tw := _splash.create_tween()
	tw.tween_property(icon, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.2)
	tw.tween_property(_splash, "modulate:a", 0.0, 0.14)
	tw.tween_callback(func(): _splash.visible = false)

## ================================================================ [JUICE] 판매 유도
func _add_nudge_card(list: VBoxContainer) -> void:
	if not bool(_nudge.get("active", false)):
		return
	var card := PanelContainer.new()
	card.name = "SellNudge"
	card.add_theme_stylebox_override("panel", UISkin.flat(Color("#fff4e8"), 12, 12, Color("#ffcf9f"), 1))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	h.add_child(_photo(ModelPhoto.creature(str(_nudge.cid)), 48))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 1)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var head := UISkin.text("내일 빵값이 %s 모자라요" % IncData.fmt_won(int(_nudge.shortfall)), 13, INK, true)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(head)
	var sub := UISkin.text("%s %s마리만 팔면 돼요" % [str(_nudge.name), IncData.fmt_num(float(_nudge.count))], 11, GREEN)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sub)
	v.add_child(_hrow([_chip("이탈 없음", GREEN, Color("#e7f8ee"), 10)]))
	var go := Button.new()
	go.name = "GoSell"
	go.text = "팔러 가기 ▶"
	go.custom_minimum_size = Vector2(0, 34)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UISkin.app_button(go, ORANGE, Color.WHITE, 10, 12)
	go.pressed.connect(func(): go_sell_suggested())
	h.add_child(go)
	list.add_child(_pad(card, 12, 10))

## 추천 종 판매 상세를 '필요 마리수'가 미리 채워진 상태로 연다
func go_sell_suggested() -> void:
	if not bool(_nudge.get("active", false)):
		return
	var cid: String = str(_nudge.cid)
	var cnt: float = float(_nudge.count)
	set_tab("sell")
	for r in GameState.get_market_sell_model().rows:
		if str(r.cid) == cid:
			var rc: Dictionary = (r as Dictionary).duplicate()
			rc["preset"] = cnt
			open_detail("sell", rc)
			return

func _refresh_sell_badge() -> void:
	if _sell_badge == null:
		return
	var on: bool = bool(_nudge.get("active", false)) and tab != "sell"
	if on == _sell_badge.visible:
		return
	_sell_badge.visible = on
	if _badge_tween:
		_badge_tween.kill()
		_badge_tween = null
	_sell_badge.scale = Vector2.ONE
	if on:
		_badge_tween = create_tween().set_loops()
		_badge_tween.tween_property(_sell_badge, "scale", Vector2(1.25, 1.25), 0.35).set_trans(Tween.TRANS_SINE)
		_badge_tween.tween_property(_sell_badge, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_SINE)
		_badge_tween.tween_interval(0.8)
