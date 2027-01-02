extends Control
class_name GuguMarket
## 구구마켓 (v7.5 · ADR-051). 탭 넷: 빵 / 장비 / 도감 / 스펙.
## 사고 키우는 것은 하루가 끝난 저녁에만 한다. 낮에 꺼내면 도감만 보인다 ([TAB] 도감 · 오늘 종료).
## 연회색 바탕의 흰 카드 한 장에 그림, 이름, 효과 한 줄, 단추. 단추에는 값 한 줄이나 장착 / 장착 중만 적는다.
## 시안: docs/references/phone_upgrade_ui_spec.png (376×684로 그린 화면을 MarketPhone.app 350×626에 옮겼다). 숫자는 모두 GameState에서 읽는다.

const UISkin = preload("res://scripts/ui_skin.gd")
const Skill = preload("res://scripts/ui/skill_words.gd")
const Advice = preload("res://scripts/advice.gd")
const ORANGE := Color("#ff6f0f")
const BLACK := Color("#111111")
const YELLOW := Color("#ffe138")
const INK := Color("#0f172a")
const SUB := Color("#64748b")
const DIM := Color("#94a3b8")
const LINE := Color("#e2e8f0")
const SOFT := Color("#f1f5f9")
const BACK := Color("#f4f6f8")
const SLOT := Color("#f8fafc")
const CREAM := Color("#fffbf5")
const CYAN := Color("#06b6d4")
const GREEN := Color("#0b8f52")
const RED := Color("#dc2f2f")
const TABS := [
	{"id": "bread", "label": "빵", "chips": [["bread", "빵"]]},
	{"id": "gear", "label": "장비", "chips": [["hand", "손 도구"], ["auto", "자동 살포기"]]},
	{"id": "book", "label": "도감", "chips": [["friend", "동물 친구"], ["color", "비둘기"], ["skin", "스킨"]]},
	{"id": "spec", "label": "스펙", "chips": [["stat", "스텟"], ["bait", "먹이"], ["whistle", "휘파람"]]},
]
## 스펙 카드의 효과 한 줄: [무엇이 오르는지, 한 단계에 오르는 만큼을 적는 꼴]
const SPEC := {
	"day_duration_sec": ["제한시간","초"],
	"player_move_speed": ["이동 속도"," m/s"],
	"coin_pickup_radius": ["획득 반경","m"],
	"rummage_coin_mult": ["뒤지기 동전","%"],
	"rummage_double_chance": ["뒤지기 두 배 행운","%"],
	"extra_throw_pieces": ["한 번에 조각","개"],
	"throw_cooldown_mult": ["던지는 시간","%"],
	"pigeons_per_piece_bonus": ["조각당 비둘기","마리"],
	"charge_throw_max_pieces": ["꾹 누르면 빵","개"],
	"charge_time_mult": ["모으는 시간","%"],
	"whistle_radius": ["들리는 거리","m"],
	"whistle_fever_mult": ["피버 비둘기","%"],
	"whistle_fever_duration": ["피버 시간","초"],
	"whistle_coin_mult": ["피버 동전","%"],
	"whistle_cooldown_mult": ["다시 불 때까지","%"],
}
const SHADOW := Color(.05, .05, .08, .42)     # 아직 오지 않은 친구의 그림자
const ROOM := 150.0               # 카드에서 글이 쓰는 너비
const FADED := .52                # 돈이 모자란 카드
const HOLD := .42                 # 이만큼 누르고 있으면 연달아 산다
const ULTIMATE := "[Q] 궤도 바게트"

var evening := false              # 하루가 끝났다: 네 탭을 모두 쓰고 물건을 살 수 있다
var tab := "bread"
var chip := {"bread": "bread", "gear": "hand", "book": "friend", "spec": "stat"}
var nav := {}                     # 탭 → Button
var chips := {}                   # 칩 → Button
var cards := {}                   # 카드 id → {root, name, text, chip, button, refresh}
var pick := {"friend": "", "color": ""}       # 도감에서 고른 칸
var cells := {}                   # 도감 칸 → Button
var _shop := "bread"              # 저녁에 마지막으로 보던 탭
var _title: Label
var _balance: Label
var _status: Control
var _chip_row: HBoxContainer
var _foot: Control
var _tip: Button                  # 코끼리 땃쥐의 추천
var _tip_row := {}
var _tip_art: Texture2D           # 그리는 동안만 들고 있으면 화면에 나오기 전에 지워져 하얀 네모가 된다
var _list: VBoxContainer
var _scroll: ScrollContainer
var _held: Callable
var _held_for := 0.0
var _held_steps := 0
var _fresh := {}                  # 새로 와서 아직 도감에서 보지 않은 것 → 어느 도감
var _about: MarginContainer       # 고른 칸의 설명
var _about_card := {}
var _dirty := true

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = BACK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	col.add_theme_constant_override("separation",0)
	add_child(col)

	var top := PanelContainer.new()
	top.mouse_filter = MOUSE_FILTER_IGNORE
	top.add_theme_stylebox_override("panel",UISkin.flat(Color.WHITE,0,0))
	col.add_child(top)
	var head_col := VBoxContainer.new()
	head_col.mouse_filter = MOUSE_FILTER_IGNORE
	head_col.add_theme_constant_override("separation",0)
	top.add_child(head_col)
	_status = Control.new()
	_status.name = "Status"
	_status.custom_minimum_size.y = 37
	_status.mouse_filter = MOUSE_FILTER_IGNORE
	_status.draw.connect(_draw_status)
	head_col.add_child(_status)

	# 왼쪽에는 탭 이름, 오른쪽에는 가진 돈
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 36
	_title = _text("",21,INK,true)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(_title)
	_balance = _text("₩ 0",14,Color("#ea580c"),true)
	var pill := UISkin.flat(Color("#fff7ed"),16,0,Color("#fed7aa"),2)
	pill.content_margin_left = 13
	pill.content_margin_right = 13
	pill.content_margin_top = 6
	pill.content_margin_bottom = 7
	_balance.add_theme_stylebox_override("normal",pill)
	_balance.size_flags_vertical = SIZE_SHRINK_CENTER
	_balance.resized.connect(func() -> void: _balance.pivot_offset = _balance.size*.5)
	head.add_child(_balance)
	head_col.add_child(_pad(head,20,2,18,11))
	head_col.add_child(_line())
	_chip_row = HBoxContainer.new()
	_chip_row.add_theme_constant_override("separation",7)
	var chip_col := VBoxContainer.new()
	chip_col.mouse_filter = MOUSE_FILTER_IGNORE
	chip_col.add_theme_constant_override("separation",0)
	chip_col.add_child(_pad(_chip_row,16,10,16,11))
	chip_col.add_child(_line())
	head_col.add_child(chip_col)

	_tip = _build_tip()
	col.add_child(_pad(_tip,15,10,15,0))
	_about = _pad(_build_about(),16,12,16,12)
	var about_back := PanelContainer.new()
	about_back.mouse_filter = MOUSE_FILTER_IGNORE
	about_back.add_theme_stylebox_override("panel",UISkin.flat(Color.WHITE,0,0,LINE,0))
	(about_back.get_theme_stylebox("panel") as StyleBoxFlat).border_width_bottom = 1
	about_back.add_child(_about)
	about_back.hide()
	col.add_child(about_back)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseMotion and e.button_mask&MOUSE_BUTTON_MASK_LEFT:
			_scroll.scroll_vertical -= int(e.relative.y))
	col.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.mouse_filter = MOUSE_FILTER_PASS
	_list.add_theme_constant_override("separation",0)
	_scroll.add_child(_list)

	_foot = PanelContainer.new()
	_foot.mouse_filter = MOUSE_FILTER_IGNORE
	_foot.add_theme_stylebox_override("panel",UISkin.flat(Color.WHITE,0,0,LINE,0))
	(_foot.get_theme_stylebox("panel") as StyleBoxFlat).border_width_top = 1
	col.add_child(_foot)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",0)
	_foot.add_child(_pad(row,12,0,12,0))
	for t: Dictionary in TABS:
		row.add_child(_nav_button(t))
	FontScope.phone(self)
	GameState.state_changed.connect(_mark)
	GameState.money_changed.connect(_on_money)
	GameState.companion_unlocked.connect(func(id: String) -> void: _fresh[id] = "friend")
	GameState.tier_unlocked.connect(func(index: int) -> void: _fresh[IncData.tiers()[index].id] = "color")

## 통신사 · 며칠째인지 · 배터리
func _draw_status() -> void:
	var y := 23.
	_status.draw_string(FontScope.PHONE_REGULAR,Vector2(21,y),"구구 5G",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#334155"))
	_status.draw_string(FontScope.PHONE_REGULAR,Vector2(_status.size.x-121.,y),"100%",HORIZONTAL_ALIGNMENT_RIGHT,100,12,Color("#334155"))
	var words := "DAY %d"%GameState.day
	var w := FontScope.PHONE_BOLD.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
	_status.draw_style_box(UISkin.flat(BLACK,9,0),Rect2((_status.size.x-w)*.5-10.,9.,w+20.,19.))
	_status.draw_string(FontScope.PHONE_BOLD,Vector2((_status.size.x-w)*.5,y-.5),words,HORIZONTAL_ALIGNMENT_LEFT,-1,11,YELLOW)

func _mark() -> void:
	_dirty = true

## 주머니에서 꺼낼 때마다 부른다. 저녁에는 마지막에 보던 탭을, 낮에는 도감을 연다.
func opened() -> void:
	show_tab(_shop if evening else "book","",false)

## 주머니에 넣을 때 부른다. 펼쳐 놓았던 도감은 본 것으로 친다.
func put_away() -> void:
	_held = Callable()
	_looked()

func _process(delta: float) -> void:
	if not visible:
		return
	if _held.is_valid():
		_held_for += delta
		var due := HOLD+_held_steps*.11
		if _held_for>=due:
			_held_steps += 1
			if not _held.call():
				_held = Callable()
	if _dirty:
		_dirty = false
		refresh()

func _on_money(_balance_now: int, delta: int, _reason: String) -> void:
	_dirty = true
	if is_visible_in_tree() and delta<0:
		_balance.scale = Vector2.ONE*.93
		_balance.create_tween().tween_property(_balance,"scale",Vector2.ONE,.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## ---------------------------------------------------------------------------
## 탭
## ---------------------------------------------------------------------------
func _tab(id: String) -> Dictionary:
	for t: Dictionary in TABS:
		if t.id==id:
			return t
	return TABS[0]

## 도감에서 이 동물이나 비둘기를 바로 펼친다 (새 손님 소개를 보다가 Tab)
func look_up(id: String) -> void:
	var which := "friend" if IncData.get_companion(id).size()>0 else "color"
	pick[which] = id
	chip.book = which

func show_tab(id: String, which := "", click := true) -> void:
	if click:
		Sfx.cue("phone_tab_tap", -13.)
	if id!=tab or which!="" and which!=chip[id]:
		_looked()
	if which!="":
		chip[id] = which
	elif id!=tab and not news(id,chip[id]):
		# 빨간 점을 보고 들어왔는데 보던 칸에 소식이 없으면, 소식이 있는 칸을 펼친다
		for c: Array in _tab(id).chips:
			if news(id,c[0]):
				chip[id] = c[0]
				break
	tab = id
	if evening:
		_shop = id
	for c in _chip_row.get_children():
		_chip_row.remove_child(c)
		c.queue_free()
	chips.clear()
	for c: Array in _tab(id).chips:
		var b := Button.new()
		b.text = c[1]
		b.custom_minimum_size.y = 27
		b.pressed.connect(show_tab.bind(id,c[0]))
		chips[c[0]] = b
		_dot(b,Vector2(-3,3))
		_chip_row.add_child(b)
	_chip_row.get_parent().get_parent().visible = chips.size()>1
	for c: String in chips:
		var on: bool = c==chip[id]
		_paint(chips[c],BLACK if on else SOFT,Color.WHITE if on else SUB,14,12,true)
		for state in ["normal","hover","pressed","hover_pressed","disabled"]:
			var box := chips[c].get_theme_stylebox(state) as StyleBoxFlat
			box.content_margin_left = 14
			box.content_margin_right = 14
			box.content_margin_top = 4
			box.content_margin_bottom = 5
	_fill()
	_scroll.scroll_vertical = 0
	refresh()
	if tab=="bread":
		_scroll_to(GameState.selected_bait)
	elif tab=="gear" and chip.gear=="hand":
		_scroll_to(GameState.equipped_tool_id)

## 이 카드가 맨 위에 오게 목록을 내린다. 카드의 자리는 다음 프레임에 정해진다.
func _scroll_to(id: String) -> void:
	await get_tree().process_frame
	if cards.has(id):
		_scroll.scroll_vertical = int(cards[id].root.position.y)-9

func _nav_button(t: Dictionary) -> Button:
	var b := Button.new()
	b.text = t.label
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 50
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.add_theme_font_override("font",FontScope.PHONE_BOLD)
	b.add_theme_font_size_override("font_size",13)
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_dot(b,Vector2(-26,17))
	b.pressed.connect(show_tab.bind(t.id,""))
	nav[t.id] = b
	return b

func _dot(on: Button, at: Vector2) -> void:
	var dot := Control.new()
	dot.name = "Dot"
	dot.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	dot.position += at
	dot.mouse_filter = MOUSE_FILTER_IGNORE
	dot.draw.connect(func() -> void:
		dot.draw_circle(Vector2.ZERO,5.,Color.WHITE,true,-1,true)
		dot.draw_circle(Vector2.ZERO,3.8,RED,true,-1,true))
	on.add_child(dot)

## 도감에 새로 온 친구나 비둘기가 기다리는지. 탭과 칩의 빨간 점이 함께 쓴다. which를 비우면 탭 전체를 본다.
func news(id: String, which := "") -> bool:
	return id=="book" and _fresh.keys().any(func(one: String) -> bool:
		return which in ["",_fresh[one]] and (GameState.has_companion(one) or _fresh[one]=="color" and GameState.best>=_tier(one).at))

## 보던 도감을 떠난다. 거기 있던 새 표시는 본 것으로 친다.
func _looked() -> void:
	if tab!="book" or cells.is_empty():
		return
	for id: String in _fresh.keys():
		if _fresh[id]==chip.book:
			_fresh.erase(id)

static func _tier(id: String) -> Dictionary:
	for tier in IncData.tiers():
		if tier.id==id:
			return tier
	return {}

func refresh() -> void:
	if not is_inside_tree():
		return
	_status.queue_redraw()
	_foot.visible = evening
	_title.text = _tab(tab).label
	_balance.text = "₩ "+(IncData.comma(GameState.money) if GameState.money<10_000_000_000 else IncData.fmt_num(GameState.money))
	for id: String in nav:
		var on := id==tab
		for what in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
			nav[id].add_theme_color_override(what,ORANGE if on else DIM if what=="font_color" else SUB)
		nav[id].get_node("Dot").visible = not on and news(id)
	for c: String in chips:
		chips[c].get_node("Dot").visible = c!=chip[tab] and news(tab,c)
	_show_tip()
	if _key()!=_filled:
		_fill()
	for id: String in cards:
		cards[id].refresh.call(cards[id])
	if tab=="book":
		chips.friend.text = "동물 친구 %d/%d"%[GameState.companions.size(),IncData.companions().size()]
		chips.color.text = "비둘기 %d/%d"%[IncData.top_tier(GameState.best)+1,IncData.tiers().size()]
		_show_about()

## 목록에 들어갈 카드가 바뀌었는지 (스킬을 새로 골랐을 때)
var _filled := ""
func _key() -> String:
	return "%s:%s:%d"%[tab,chip[tab],GameState.mods.size()]

func _fill() -> void:
	_filled = _key()
	_held = Callable()
	cards.clear()
	cells.clear()
	_about.get_parent().visible = tab=="book" and chip.book!="skin"
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if tab!="book" or chip.book=="skin":
		_gap(9.)
	match tab:
		"bread": _fill_baits()
		"gear" when chip.gear=="hand": _fill_tools()
		"gear": _fill_dispensers()
		"book" when chip.book=="skin": _fill_skins()
		"book": _fill_book(chip.book)
		"spec": _fill_spec(chip.spec)
	_gap(9.)

func _gap(tall: float) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = tall
	space.mouse_filter = MOUSE_FILTER_PASS
	_list.add_child(space)

## ---------------------------------------------------------------------------
## 코끼리 땃쥐의 추천: 누르면 그 카드로 데려간다
## ---------------------------------------------------------------------------
func _build_tip() -> Button:
	var b := Button.new()
	b.name = "Advice"
	b.custom_minimum_size.y = 40
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new() if state=="focus" else UISkin.flat(BLACK if state=="normal" else Color("#2a2a2e"),13,0))
	b.draw.connect(func() -> void:
		if _tip_row.is_empty():
			return
		b.draw_texture_rect(_tip_art,Rect2(9,3,34,34),false)
		b.draw_string(FontScope.PHONE_BOLD,Vector2(51,25),"추천",HORIZONTAL_ALIGNMENT_LEFT,-1,12,YELLOW)
		var words: String = _tip_row.name
		b.draw_string(FontScope.PHONE_BOLD,Vector2(81,25),words,HORIZONTAL_ALIGNMENT_LEFT,-1,_fit(words,b.size.x-118.,14,11),Color.WHITE)
		b.draw_string(FontScope.PHONE_BOLD,Vector2(b.size.x-29.,25),"→",HORIZONTAL_ALIGNMENT_LEFT,-1,15,YELLOW))
	b.pressed.connect(func() -> void:
		var id: String = _tip_row.id
		show_tab(_tip_row.tab,_tip_row.chip)
		_scroll_to(id))
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return b

func _show_tip() -> void:
	_tip_row = Advice.best() if evening and GameState.helps("morning_quick_prep") else {}
	_tip.get_parent().visible = not _tip_row.is_empty() and tab!="book"
	if _tip_art==null and not _tip_row.is_empty():
		_tip_art = ModelPhoto.creature(IncData.companion_for("morning_quick_prep").id)
	_tip.queue_redraw()

## ---------------------------------------------------------------------------
## 카드
## ---------------------------------------------------------------------------
## 흰 카드: 그림 / 이름과 작은 칩 + 효과 한 줄 / 단추. refresh(card)가 글과 단추를 새로 맞춘다.
func _card(id: String, art: Texture2D, title: String, refresh_card: Callable, act: Callable, repeat := false) -> Dictionary:
	var sheet := _sheet()
	sheet.name = "Card_"+id
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation",11)
	sheet.add_child(row)
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(45,45)
	frame.size_flags_vertical = SIZE_SHRINK_CENTER
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel",UISkin.flat(SLOT,11,0))
	row.add_child(frame)
	var picture := TextureRect.new()
	picture.texture = art
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,2)
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation",3)
	row.add_child(words)
	var first := HBoxContainer.new()
	first.mouse_filter = MOUSE_FILTER_IGNORE
	first.add_theme_constant_override("separation",6)
	words.add_child(first)
	var name_label := _text(title,15,INK,true)
	first.add_child(name_label)
	var mark := _text("",11,Color("#b45309"),true)
	mark.size_flags_vertical = SIZE_SHRINK_CENTER
	mark.hide()
	first.add_child(mark)
	var line := _text("",13,SUB)
	words.add_child(line)
	var button := Button.new()
	button.custom_minimum_size = Vector2(75,35)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	row.add_child(button)
	var card := {"id":id,"root":sheet.get_parent(),"sheet":sheet,"photo":picture,"name":name_label,"title":title,"chip":mark,"text":line,"words":words,
		"button":button,"refresh":refresh_card,"look":"","face":"","hot":false,"lit":null,"gauge":null}
	sheet.mouse_entered.connect(func() -> void:
		card.hot = true
		_light(card))
	sheet.mouse_exited.connect(func() -> void:
		card.hot = false
		_light(card))
	_wire(card,act,repeat)
	cards[id] = card
	_list.add_child(sheet.get_parent())
	return card

## 연회색 바탕 위의 흰 카드 한 장
func _sheet() -> PanelContainer:
	var sheet := PanelContainer.new()
	sheet.mouse_filter = MOUSE_FILTER_PASS
	sheet.add_theme_stylebox_override("panel",_paper(false))
	_pad(sheet,15,5,15,6)
	return sheet

static func _paper(lit: bool) -> StyleBoxFlat:
	var paper := UISkin.flat(CREAM if lit else Color.WHITE,16,13,ORANGE if lit else LINE,2 if lit else 1)
	paper.shadow_color = Color(.06,.09,.16,.05)
	paper.shadow_size = 3
	paper.shadow_offset = Vector2(0,1.5)
	return paper

## 이름 옆의 작은 칩. T2는 노랑, 1/10은 파랑. 이름과 칩이 한 줄에 들어가게 이름을 줄인다.
func _chip(card: Dictionary, words: String, blue := false) -> void:
	var mark: Label = card.chip
	mark.text = words
	mark.visible = words!=""
	if words!="" and not mark.has_theme_stylebox_override("normal"):
		var box := UISkin.flat(Color("#e0f2fe") if blue else Color("#fef3c7"),5,0)
		box.content_margin_left = 6
		box.content_margin_right = 6
		box.content_margin_top = 1
		box.content_margin_bottom = 2
		mark.add_theme_stylebox_override("normal",box)
		mark.add_theme_color_override("font_color",Color("#0284c7") if blue else Color("#b45309"))
	var room := ROOM-(FontScope.PHONE_BOLD.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x+18. if words!="" else 0.)
	card.name.add_theme_font_size_override("font_size",_fit(card.title,room,15,11))

func _say(card: Dictionary, words: String) -> void:
	card.text.text = words
	card.text.add_theme_font_size_override("font_size",_fit(words,ROOM,13,10,FontScope.PHONE_REGULAR))

## 누르면 사고, repeat이면 누르고 있는 동안 점점 빨리 산다. act()는 샀는지 돌려준다.
func _wire(card: Dictionary, act: Callable, repeat: bool) -> void:
	var button: Button = card.button
	button.button_down.connect(func() -> void:
		if not act.call():
			Sfx.play_ui_click()
			return
		_pop(card)
		if repeat:
			_held = func() -> bool:
				var done: bool = act.call()
				if done:
					_pop(card)
				return done
			_held_for = 0.
			_held_steps = 0)
	button.button_up.connect(func() -> void: _held = Callable())

func _pop(card: Dictionary) -> void:
	Sfx.cue("ui_buy_chime", -16., 1., 95)
	var picture: TextureRect = card.photo
	picture.pivot_offset = picture.size*.5
	var tween := picture.create_tween()
	picture.scale = Vector2.ONE*1.16
	tween.tween_property(picture,"scale",Vector2.ONE,.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_dirty = true

## 단추 모양: "buy" 살 수 있음, "poor" 돈이 모자람, "wear" 장착, "on" 장착 중, "done" 끝까지 키움
func _face(card: Dictionary, look: String, words: String) -> void:
	var b: Button = card.button
	card.face = words
	b.text = words
	b.add_theme_font_size_override("font_size",_fit(words,64.,13,10))
	b.disabled = not look in ["buy","wear"]
	if card.look!=look:
		card.look = look
		var bg: Color = {"buy":ORANGE,"poor":Color("#cbd5e1"),"wear":SOFT,"on":BLACK,"done":Color("#e0f2fe")}[look]
		var fg: Color = {"buy":Color.WHITE,"poor":SUB,"wear":Color("#334155"),"on":YELLOW,"done":Color("#0284c7")}[look]
		_paint(b,bg,fg,10,13,true)
		for state in ["normal","hover","pressed","hover_pressed","disabled"]:
			var box := b.get_theme_stylebox(state) as StyleBoxFlat
			box.set_content_margin_all(4)
			if look=="wear":
				box.border_color = Color("#cbd5e1")
				box.set_border_width_all(1)
		card.sheet.modulate.a = FADED if look=="poor" else 1.
	_light(card)

## 장착 중인 것과 마우스를 댄 것, 코끼리 땃쥐가 권하는 것은 주황 테를 두른다.
func _light(card: Dictionary) -> void:
	var lit: bool = card.look=="on" or card.hot and card.look in ["buy","wear"] or not _tip_row.is_empty() and _tip_row.id==card.id
	if card.lit==lit:
		return
	card.lit = lit
	card.sheet.add_theme_stylebox_override("panel",_paper(lit))
	if card.gauge!=null:
		card.gauge.queue_redraw()

func _price(card: Dictionary, price: int) -> void:
	_face(card,"buy" if GameState.money>=price else "poor",IncData.fmt_won_short(price))

static func _filled_part(have: int, need: int) -> float:
	return clampf(float(have)/float(maxi(1,need)),0.,1.)

## 이 너비를 넘지 않는 가장 큰 글씨
static func _fit(words: String, wide: float, from := 12, least := 9, font: Font = FontScope.PHONE_BOLD) -> int:
	var px := from
	while px>least and font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>wide:
		px -= 1
	return px

static func _draw_bar(on: CanvasItem, at: Rect2, part: float, back := LINE, ink := ORANGE) -> void:
	on.draw_style_box(UISkin.flat(back,int(at.size.y*.5),0),at)
	if part>0.:
		on.draw_style_box(UISkin.flat(ink,int(at.size.y*.5),0),Rect2(at.position,Vector2(maxf(at.size.y,at.size.x*part),at.size.y)))

## 글 아래의 얇은 막대: 끝까지 얼마나 키웠는지
func _add_gauge(card: Dictionary, part: Callable) -> void:
	var bar := Control.new()
	bar.custom_minimum_size.y = 6
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void: _draw_bar(bar,Rect2(0,1,minf(104.,bar.size.x),5),part.call(),LINE,ORANGE if card.lit else CYAN))
	card.gauge = bar
	card.words.add_child(bar)

## ---------------------------------------------------------------------------
## 1. 빵: 한 번 사면 끝없이 던진다
## ---------------------------------------------------------------------------
func _fill_baits() -> void:
	for bait in IncData.BAITS:
		_card(bait.id,ModelPhoto.bait(bait.id),bait.name,_show_bait.bind(bait),
			func() -> bool: return GameState.equip_bait(bait.id) or GameState.buy_bait(bait.id))

func _show_bait(card: Dictionary, bait: Dictionary) -> void:
	_chip(card,"T%d"%bait.tier)
	_say(card,"조각당 비둘기 "+IncData.fmt_birds(GameState.bait_birds(bait)))
	if GameState.selected_bait==bait.id:
		_face(card,"on","장착 중")
	elif GameState.has_bait(bait.id):
		_face(card,"wear","장착")
	else:
		_price(card,GameState.bait_price(bait.id))

## ---------------------------------------------------------------------------
## 2. 장비
## ---------------------------------------------------------------------------
## 손 도구 일곱은 사면 바로 손에 든다. 예전 도구도 언제든 다시 들 수 있다. 맨 아래에는 Q로 부르는 필살기가 있다.
func _fill_tools() -> void:
	for tool in IncData.tools():
		_card(tool.id,ModelPhoto.gear(tool.id),tool.name,func(card: Dictionary) -> void:
			_chip(card,"")
			_say(card,tool_words(tool))
			if GameState.equipped_tool_id==tool.id:
				_face(card,"on","장착 중")
			elif GameState.has_tool(tool.id):
				_face(card,"wear","장착")
			else:
				_price(card,tool.price),
			func() -> bool: return GameState.equip_tool(tool.id) or GameState.buy_tool(tool.id))
	var last := IncData.ultimate()
	var card := _card(last.id,ModelPhoto.gear(last.id),ULTIMATE,_show_ultimate,func() -> bool: return GameState.buy_ultimate(),true)
	_add_gauge(card,func() -> float: return _filled_part(GameState.ultimate,IncData.ULTIMATE_MAX))
	_mod_card("orbital")

## 한 번에 던지는 빵과 비둘기가 몇 배로 오는지
static func tool_words(tool: Dictionary) -> String:
	if tool.id==IncData.START_TOOL:
		return "빵을 한 개씩 던져요"
	return "빵 %d개씩 · 비둘기 %s배"%[tool.breads,_short(tool.birds)]

## 필살기: 사기 전에는 무엇을 하는지, 산 뒤에는 몇 초마다 얼마나 오는지
func _show_ultimate(card: Dictionary) -> void:
	var level := GameState.ultimate
	_chip(card,"%d/%d"%[level,IncData.ULTIMATE_MAX],true)
	_say(card,"초대형 바게트가 떨어져요" if level==0 else "%s초마다 비둘기 %s"%[_short(GameState.ultimate_cooldown(level)),
		IncData.fmt_birds(GameState.bait_birds(GameState.selected_def())*IncData.ultimate().breads*GameState.ultimate_power(level))])
	card.gauge.queue_redraw()
	if GameState.ultimate_maxed():
		_face(card,"done","MAX")
	else:
		_price(card,GameState.ultimate_price())

## 자동 살포기 넷은 사면 광장에 놓이고, 그다음부터는 한 단계씩 키운다.
func _fill_dispensers() -> void:
	for machine in IncData.dispensers():
		var card := _card(machine.id,ModelPhoto.gear(machine.id),machine.name,_show_dispenser.bind(machine),
			func() -> bool: return GameState.buy_dispenser(machine.id),true)
		_add_gauge(card,func() -> float: return _filled_part(GameState.dispenser_level(machine.id),int(machine.max)))
	_mod_card("dispenser")

## 몇 초마다 비둘기가 얼마나 오는지. 키우면 더 자주 뿌린다.
func _show_dispenser(card: Dictionary, machine: Dictionary) -> void:
	var level := GameState.dispenser_level(machine.id)
	_chip(card,"%d/%d"%[level,machine.max],true)
	_say(card,"%s초마다 비둘기 %s"%[_short(GameState.dispenser_every(machine.id,level)),
		IncData.fmt_birds(maxf(1.,GameState.bait_birds(GameState.selected_def())*machine.breads*GameState.dispenser_power(machine.id)))])
	card.gauge.queue_redraw()
	if GameState.dispenser_maxed(machine.id):
		_face(card,"done","MAX")
	else:
		_price(card,GameState.dispenser_price(machine.id))

## 이웃에게서 고른 스킬. 그 스킬이 달라지게 하는 것들 아래에 붙인다: 던지기는 먹이, 휘파람은 휘파람, 살포기와 바게트는 장비
func _mod_card(group: String) -> void:
	var id := GameState.mod_in(group)
	if id=="":
		return
	var def := IncData.get_mod(id)
	var card := _card(id,UISkin.tex(def.art),def.name,func(card: Dictionary) -> void: _chip(card,def.npc_name),func() -> bool: return false)
	card.button.hide()
	card.look = "told"
	card.chip.add_theme_stylebox_override("normal",card.chip.get_theme_stylebox("normal"))
	card.text.text = Skill.plain(def.up)
	card.text.add_theme_color_override("font_color",GREEN)
	card.text.add_theme_font_override("font",FontScope.PHONE_BOLD)
	var down := _text(Skill.plain(def.down),13,RED,true)
	card.words.add_child(down)

## ---------------------------------------------------------------------------
## 3. 도감: 동물 친구 28 · 비둘기 8종 · 스킨. 그림 칸을 눌러 본다. 아직 오지 않은 친구는 그림자와 ???로 두고, 오는 조건과 얼마나 찼는지를 보여 준다.
## ---------------------------------------------------------------------------
func _fill_skins() -> void:
	for skin in IncData.SKINS:
		_card(skin.id,ModelPhoto.creature("santa"),skin.name,func(card: Dictionary) -> void:
			_chip(card,"")
			var open := GameState.skin_open(skin.id)
			card.photo.modulate = Color.WHITE if open else SHADOW
			_say(card,skin.text if open else "하루에 비둘기 %s"%IncData.fmt_birds(skin.at))
			if open:
				_face(card,"on" if GameState.skin_on(skin.id) else "wear","장착 중" if GameState.skin_on(skin.id) else "장착")
				card.button.disabled = false
			else:
				_face(card,"poor","???"),
			func() -> bool:
				if not GameState.skin_open(skin.id):
					return false
				GameState.set_skin(skin.id,not GameState.skin_on(skin.id))
				return true)

## 친구든 비둘기든 한 칸은 같은 꼴이다: 왔는지, 얼마나 찼는지, 오면 무엇이 좋은지
func _entry(which: String, id: String) -> Dictionary:
	if which=="friend":
		var def := IncData.get_companion(id)
		return {"name":def.name,"here":GameState.has_companion(id),"have":GameState.companion_progress(id),"need":def.need,"hint":def.hint,"gift":def.perk,"quip":def.quip}
	var tier := _tier(id)
	return {"name":tier.name,"here":GameState.best>=tier.at,"have":GameState.best,"need":tier.at,"hint":"하루에 비둘기 %s"%IncData.fmt_birds(tier.at),
		"gift":"한 마리가 비둘기 %s 몫"%IncData.fmt_birds(tier.worth),"quip":tier.quip}

func _fill_book(which: String) -> void:
	var ids: Array = (IncData.companions() if which=="friend" else IncData.tiers()).map(func(row: Dictionary) -> String: return row.id)
	_grid(which,ids)
	# 새로 온 친구 → 보던 칸 → 곧 올 친구 차례로 펼쳐 둔다
	var fresh := _fresh.keys().filter(func(id: String) -> bool: return id in ids and _entry(which,id).here)
	if not fresh.is_empty() and not _fresh.has(pick[which]):
		pick[which] = fresh[-1]
	elif not pick[which] in ids:
		pick[which] = _nearest(which,ids)

func _grid(which: String, ids: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = 4 if which=="friend" else 3
	grid.mouse_filter = MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",7)
	_list.add_child(_pad(grid,13,12,13,14))
	for id: String in ids:
		var b := Button.new()
		b.custom_minimum_size = Vector2(76,92) if which=="friend" else Vector2(104,112)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.mouse_filter = MOUSE_FILTER_PASS
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state in ["normal","hover","pressed","hover_pressed","focus"]:
			b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		b.draw.connect(_draw_cell.bind(b,which,id,ModelPhoto.creature(id)))
		var at := [0]
		b.button_down.connect(func() -> void: at[0] = _scroll.scroll_vertical)
		b.pressed.connect(func() -> void:
			if absi(_scroll.scroll_vertical-int(at[0]))<8:        # 끌어서 넘긴 것은 고른 것이 아니다
				Sfx.play_ui_click()
				pick[which] = id
				_fresh.erase(id)
				_dirty = true)
		cells[id] = b
		grid.add_child(b)

## 가장 많이 찬, 아직 오지 않은 칸. 다 왔으면 마지막 칸.
func _nearest(which: String, ids: Array) -> String:
	var best: String = ids[-1]
	var most := -1.
	for id: String in ids:
		var row := _entry(which,id)
		if not row.here and _filled_part(row.have,row.need)>most:
			most = _filled_part(row.have,row.need)
			best = id
	return best

func _draw_cell(b: Button, which: String, id: String, photo: Texture2D) -> void:
	var row := _entry(which,id)
	var on: bool = pick[which]==id
	b.draw_style_box(UISkin.flat(CREAM if on and row.here else Color.WHITE if row.here else Color("#e9edf2"),13,0,ORANGE if on else LINE,2 if on else 1),Rect2(Vector2.ZERO,b.size))
	var side := minf(b.size.x-12.,b.size.y-28.)
	b.draw_texture_rect(photo,Rect2((b.size.x-side)*.5,4,side,side),false,Color.WHITE if row.here else SHADOW)
	var words: String = row.name if row.here else "???"
	var px := _fit(words,b.size.x-8.)
	b.draw_string(FontScope.PHONE_BOLD,Vector2(4,b.size.y-(10. if row.here else 14.)),words,HORIZONTAL_ALIGNMENT_CENTER,b.size.x-8.,px,INK if row.here else SUB)
	if not row.here:
		_draw_bar(b,Rect2(12,b.size.y-9.,b.size.x-24.,4),_filled_part(row.have,row.need),Color("#d3dae3"),CYAN)
	if _fresh.has(id):
		b.draw_circle(Vector2(b.size.x-9.,9.),6.,Color.WHITE,true,-1,true)
		b.draw_circle(Vector2(b.size.x-9.,9.),4.6,RED,true,-1,true)

## 도감 위쪽에 붙어 있는 설명: 큰 그림, 이름, 해 주는 일(또는 오는 조건), 한마디(또는 얼마나 찼는지).
func _build_about() -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 94
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",13)
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(88,88)
	frame.size_flags_vertical = SIZE_SHRINK_CENTER
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel",UISkin.flat(SLOT,14,0,LINE,1))
	row.add_child(frame)
	var photo := TextureRect.new()
	photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,4)
	photo.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(photo)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation",4)
	row.add_child(words)
	var title := _text("",18,INK,true)
	var line := _text("",14,INK,true)
	var tail := _text("",13,SUB)
	for l: Label in [title,line,tail]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(l)
	var bar := Control.new()
	bar.custom_minimum_size.y = 9
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void: _draw_bar(bar,Rect2(0,2,bar.size.x,7),_about_card.part,LINE,CYAN))
	words.add_child(bar)
	_about_card = {"photo":photo,"name":title,"line":line,"tail":tail,"bar":bar,"part":0.}
	return row

func _show_about() -> void:
	if not _about.is_visible_in_tree():
		return
	var id: String = pick[chip.book]
	var row := _entry(chip.book,id)
	_about_card.photo.texture = ModelPhoto.creature(id)
	_about_card.photo.modulate = Color.WHITE if row.here else SHADOW
	_about_card.name.text = row.name if row.here else "???"
	_about_card.name.add_theme_color_override("font_color",INK if row.here else SUB)
	_about_card.line.text = UISkin.keep(row.gift if row.here else row.hint)
	_about_card.line.add_theme_color_override("font_color",GREEN if row.here else INK)
	_about_card.tail.text = UISkin.keep(row.quip) if row.here else "%s / %s"%[IncData.fmt_num(row.have),IncData.fmt_num(row.need)]
	_about_card.part = _filled_part(row.have,row.need)
	_about_card.bar.visible = not row.here
	_about_card.bar.queue_redraw()
	for cell: Button in cells.values():
		cell.queue_redraw()

## ---------------------------------------------------------------------------
## 4. 스펙: 이름과 단계, 한 단계에 무엇이 얼마나 오르는지, 값. 막대가 다 차면 끝이다.
## ---------------------------------------------------------------------------
func _fill_spec(group: String) -> void:
	var rows := IncData.upgrades().filter(func(up: Dictionary) -> bool: return up.group==group)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.stat=="day_duration_sec" and b.stat!="day_duration_sec")      # 시안처럼 산책이 맨 위
	for up: Dictionary in rows:
		var card := _card(up.id,_spec_art(up),up.name,_show_spec.bind(up),func() -> bool: return GameState.buy_upgrade(up.id),true)
		_add_gauge(card,func() -> float: return _filled_part(GameState.upgrade_level(up.id),int(up.max)))
	if group in ["bait","whistle"]:
		_mod_card("throw" if group=="bait" else "whistle")

## 강화 그림. 기획의 그림이 아직 없으면 먹이 그림으로 대신한다.
static func _spec_art(up: Dictionary) -> Texture2D:
	var file := "icons/ico_"+("upg_" if up.id.begins_with("upg_") else "")+String(up.id).trim_prefix("upg_").trim_prefix("stat_")
	return UISkin.tex(file) if ResourceLoader.exists("res://assets/ui/%s.png"%file) else ModelPhoto.bait(IncData.START_BAIT)

func _show_spec(card: Dictionary, up: Dictionary) -> void:
	var level := GameState.upgrade_level(up.id)
	_chip(card,"%d/%d"%[level,up.max],true)
	var shut := GameState.upgrade_shut(up.id)
	_say(card,"기관총 손목은 모으지 않아요" if shut else snapped_words(up.stat,level) if GameState.has_mod("mod_whistle_snap") and up.stat in SNAPPED else spec_words(up))
	card.gauge.queue_redraw()
	if level>=up.max:
		_face(card,"done","MAX")
	elif shut:
		_face(card,"poor","안 써요")
	else:
		_price(card,GameState.upgrade_price(up.id))

## "이동 속도 +0.5 m/s". 하루의 길이만은 지금 몇 초인지도 함께 적는다.
static func spec_words(up: Dictionary) -> String:
	var unit: String = SPEC[up.stat][1]
	var step: float = up.step*(100. if unit=="%" else 1.)
	var words := "%s %s%s%s"%[SPEC[up.stat][0],"+" if step>0. else "-",_short(absf(step)),unit]
	return words+" (%s초)"%_short(GameState.ability(up.stat)) if up.stat=="day_duration_sec" else words

## 즉발 기습 휘파람을 골랐으면 피버가 없으므로, 한 번 불 때 오는 비둘기와 떨어지는 동전이 얼마나 느는지 적는다 (잠깐 켜지는 폭주는 뺀다).
const SNAPPED := ["whistle_fever_mult","whistle_fever_duration","whistle_coin_mult"]
static func snapped_words(stat: String, level: int) -> String:
	var now := _snapped(stat,level)
	return "한 번 불면 "+(now if level>=IncData.upgrade_for(stat).max else "%s → %s"%[now.trim_suffix("마리"),_snapped(stat,level+1)])

static func _snapped(stat: String, level: int) -> String:
	var mult: float = GameState.ability("whistle_fever_mult",level if stat=="whistle_fever_mult" else -1)
	var seconds: float = GameState.ability("whistle_fever_duration",level if stat=="whistle_fever_duration" else -1)
	var birds := GameState.snap_birds(mult,seconds)
	return IncData.fmt_won_short(GameState.snap_won(birds,GameState.ability(stat,level))) if stat=="whistle_coin_mult" else IncData.fmt_num(birds)+"마리"

## 3.0 → "3", 2.22 → "2.2"
static func _short(v: float) -> String:
	return ("%.1f"%v).trim_suffix(".0")

## ---------------------------------------------------------------------------
## 조각
## ---------------------------------------------------------------------------
static func _text(words: String, px: int, color := INK, bold := false) -> Label:
	var l := UISkin.text(words,px,color,bold)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l

static func _paint(b: Button, bg: Color, fg: Color, radius: int, px: int, bold := false) -> void:
	UISkin.app_button(b,bg,fg,radius,px)
	b.add_theme_font_override("font",FontScope.PHONE_BOLD if bold else FontScope.PHONE_REGULAR)
	b.add_theme_stylebox_override("disabled",UISkin.flat(bg,radius,8))
	b.add_theme_color_override("font_disabled_color",fg)

static func _line() -> ColorRect:
	var r := ColorRect.new()
	r.color = LINE
	r.custom_minimum_size.y = 1
	r.mouse_filter = MOUSE_FILTER_IGNORE
	return r

static func _pad(child: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.mouse_filter = MOUSE_FILTER_PASS
	m.add_theme_constant_override("margin_left",left)
	m.add_theme_constant_override("margin_top",top)
	m.add_theme_constant_override("margin_right",right)
	m.add_theme_constant_override("margin_bottom",bottom)
	m.add_child(child)
	return m
