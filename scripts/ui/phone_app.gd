extends Control
class_name GuguMarket
## 구구마켓 (v6.9 · ADR-046 ~ 049). 탭 다섯: 먹이 마트 / 장비 거래 / 구구도감 / 동네생활 / 내 스펙.
## 연회색 바탕에 흰 카드를 얹는다 (docs/references/phone_upgrade_ui_spec.png). 카드 한 장에는 이름, 효과 한 줄, 값만 적는다.
## 값 단추를 누르고 있으면 계속 산다. 먹이 마트 위에는 가방에 든 수와 한 번에 가득 담는 단추, 코끼리 땃쥐가 오면 자동 재주문 단추가 있다.
## 구구도감은 그림 칸을 눌러 본다. 아직 오지 않은 친구는 그림자와 ???로 두고, 오는 조건과 얼마나 찼는지를 보여 준다.
## MarketPhone.app(350×626) 안에 산다. 숫자는 모두 GameState에서 읽는다.

const UISkin = preload("res://scripts/ui_skin.gd")
const Skill = preload("res://scripts/ui/skill_words.gd")
const ORANGE := Color("#ff6f0f")
const INK := Color("#1e1e24")
const SUB := Color("#7b818b")
const LINE := Color("#eceef1")
const SOFT := Color("#f2f3f6")
const GREEN := Color("#12a150")
const RED := Color("#e03131")
const PAPER := Color("#f6f2ea")
const NAVY := Color("#0f172a")
const BACK := Color("#f3f5f8")
const SLOT := Color("#f4f6f9")
const TEAL := Color("#0d9488")
const MINT := Color("#dcf5ee")
const TABS := [
	{"id": "mart", "label": "먹이 마트", "icon": "mart", "chips": [["food", "먹이"]]},
	{"id": "home", "label": "장비 거래", "icon": "gear", "chips": [["hand", "손 도구"], ["auto", "자동 살포기"]]},
	{"id": "dex", "label": "구구도감", "icon": "book", "chips": [["friend", "동물 친구"], ["color", "비둘기 종류"], ["skin", "스킨"]]},
	{"id": "comm", "label": "동네생활", "icon": "comm", "chips": [["feed", "동네생활"]]},
	{"id": "upgrade", "label": "내 스펙", "icon": "my", "chips": [["stat", "스텟"], ["bait", "먹이"], ["whistle", "휘파람"], ["mod", "스킬 개조"]]},
]
## 내 스펙 카드에 적는 말: [무엇이 오르는지, 값 앞에 붙는 말, 값 뒤에 붙는 말]
const SPEC := {
	"player_move_speed": ["걷는 속도","","m/s"],
	"coin_pickup_radius": ["동전 줍는 거리","","m"],
	"rummage_coin_mult": ["뒤지기 동전","","배"],
	"rummage_cooldown_mult": ["다시 차는 시간","","초"],
	"extra_throw_pieces": ["더 날아가는 조각","+",""],
	"throw_cooldown_mult": ["던지는 속도","","배"],
	"pigeons_per_piece_bonus": ["더 오는 비둘기","+","마리"],
	"bait_bag_capacity_mult": ["가방","","개"],
	"charge_throw_max_pieces": ["꾹 누르면 먹이","+","개"],
	"whistle_radius": ["들리는 거리","","m"],
	"whistle_fever_mult": ["피버 비둘기","","배"],
	"whistle_fever_duration": ["피버 시간","","초"],
	"whistle_coin_mult": ["피버 동전","","배"],
	"whistle_cooldown_mult": ["다시 불 때까지","","초"],
}
const SHADOW := Color(.05, .05, .08, .42)     # 아직 오지 않은 친구의 그림자
## 사진이 어울리는 동네생활 글
const COMM_PHOTOS := {"chat_01": "ui_comm_photo_01_plaza", "chat_09": "ui_comm_photo_02_rooftop"}
const HOLD := .42                 # 이만큼 누르고 있으면 연달아 산다

var status_draw: Callable
var tab := "mart"
var chip := {"mart": "food", "home": "hand", "dex": "friend", "comm": "feed", "upgrade": "stat"}
var nav := {}                     # 탭 → Button
var chips := {}                   # 칩 → Button
var cards := {}                   # 카드 id → {root, name, text, button, badge, refresh}
var _title: Label
var _balance: Label
var _note: Label
var _bag: Control                 # 먹이 마트 위: 가방에 든 수와 자동 재주문
var _bag_card := {}
var _note_left := 0.0
var _chip_row: HBoxContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _held: Callable
var _held_for := 0.0
var _held_steps := 0
var pick := {"friend": "", "color": ""}       # 도감에서 고른 칸
var cells := {}                   # 도감 칸 → Button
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
	var bar := Control.new()
	bar.custom_minimum_size.y = 32
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void:
		bar.draw_string(FontScope.PHONE_BOLD,Vector2(26,22),Time.get_time_string_from_system().left(5),HORIZONTAL_ALIGNMENT_LEFT,-1,13,INK)
		if status_draw.is_valid():
			bar.draw_set_transform(Vector2(0,7))
			status_draw.call(bar))
	head_col.add_child(bar)

	# 왼쪽에는 탭 이름, 오른쪽에는 가진 돈
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation",7)
	head.custom_minimum_size.y = 42
	_title = _text("",20,NAVY,true)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(_title)
	_note = _text("",13,GREEN,true)
	head.add_child(_note)
	_balance = _text("₩0",15,Color("#ea580c"),true)
	var pill := UISkin.flat(Color("#fff4e6"),16,0,Color("#fed7aa"),1)
	pill.content_margin_left = 12
	pill.content_margin_right = 12
	pill.content_margin_top = 5
	pill.content_margin_bottom = 5
	_balance.add_theme_stylebox_override("normal",pill)
	_balance.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(_balance)
	head_col.add_child(_pad(head,20,2,14,4))

	_chip_row = HBoxContainer.new()
	_chip_row.add_theme_constant_override("separation",7)
	head_col.add_child(_pad(_chip_row,16,3,10,10))
	head_col.add_child(_line())

	_bag = _build_bag()
	_bag.hide()
	col.add_child(_bag)
	_about = _pad(_build_about(),14,11,14,11)
	_about.hide()
	var about_back := PanelContainer.new()
	about_back.mouse_filter = MOUSE_FILTER_IGNORE
	about_back.add_theme_stylebox_override("panel",UISkin.flat(Color.WHITE,0,0))
	about_back.add_child(_about)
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

	var foot := PanelContainer.new()
	foot.mouse_filter = MOUSE_FILTER_IGNORE
	foot.add_theme_stylebox_override("panel",UISkin.flat(Color.WHITE,0,0,LINE,0))
	(foot.get_theme_stylebox("panel") as StyleBoxFlat).border_width_top = 1
	col.add_child(foot)
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 68
	row.add_theme_constant_override("separation",0)
	foot.add_child(row)
	for t: Dictionary in TABS:
		row.add_child(_nav_button(t))
	FontScope.phone(self)
	GameState.state_changed.connect(_mark)
	GameState.stock_changed.connect(_mark)
	GameState.money_changed.connect(_on_money)
	GameState.companion_unlocked.connect(func(id: String) -> void: _fresh[id] = "friend")
	GameState.tier_unlocked.connect(func(index: int) -> void: _fresh[IncData.tiers()[index].id] = "color")

func _mark() -> void:
	_dirty = true

## 주머니에서 꺼낼 때마다 부른다. 마지막에 보던 탭을 그대로 연다.
func opened() -> void:
	_note_left = 0.
	_note.text = ""
	show_tab(tab,chip[tab],false)

## 주머니에 넣을 때 부른다. 펼쳐 놓았던 도감은 본 것으로 친다.
func put_away() -> void:
	_held = Callable()
	_looked()

func _process(delta: float) -> void:
	if not visible:
		return
	if _note_left>0.:
		_note_left -= delta
		if _note_left<=0.:
			_note.text = ""
	if _held.is_valid():
		_held_for += delta
		var due := HOLD+_held_steps*.11
		if _held_for>=due:
			_held_steps += 1
			if not _held.call(1 if _held_steps<8 else 5 if _held_steps<20 else 25):
				_held = Callable()
	if _dirty:
		_dirty = false
		refresh()

func _on_money(_balance_now: int, delta: int, _reason: String) -> void:
	_note.text = ("+" if delta>0 else "-")+IncData.fmt_won_short(absi(delta))
	_note.add_theme_color_override("font_color",GREEN if delta>0 else RED)
	_note_left = 1.6
	_dirty = true

## ---------------------------------------------------------------------------
## 탭
## ---------------------------------------------------------------------------
func _tab(id: String) -> Dictionary:
	for t: Dictionary in TABS:
		if t.id==id:
			return t
	return TABS[0]

## 도감에서 이 동물이나 비둘기를 바로 펼친다 (발견 알림이 떠 있을 때 Tab)
func look_up(id: String) -> void:
	var which := "friend" if IncData.get_companion(id).size()>0 else "color"
	pick[which] = id
	tab = "dex"
	chip.dex = which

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
	for c in _chip_row.get_children():
		_chip_row.remove_child(c)
		c.queue_free()
	chips.clear()
	for c: Array in _tab(id).chips:
		var b := Button.new()
		b.text = c[1]
		b.custom_minimum_size.y = 32
		b.pressed.connect(show_tab.bind(id,c[0]))
		chips[c[0]] = b
		_dot(b,PRESET_TOP_RIGHT,Vector2(-4,3))
		_chip_row.add_child(b)
	_chip_row.get_parent().visible = chips.size()>1
	for c: String in chips:
		var on: bool = c==chip[id]
		_paint(chips[c],NAVY if on else Color("#eef2f6"),Color.WHITE if on else Color("#64748b"),16,14,true)
		for state in ["normal","hover","pressed","hover_pressed","disabled"]:
			var box := chips[c].get_theme_stylebox(state) as StyleBoxFlat
			box.content_margin_left = 13
			box.content_margin_right = 13
	_fill()
	_scroll.scroll_vertical = 0
	refresh()
	if tab=="home" and chip.home=="hand":
		_scroll_to(GameState.equipped_tool_id)

## 이 카드가 맨 위에 오게 목록을 내린다. 카드의 자리는 다음 프레임에 정해진다.
func _scroll_to(id: String) -> void:
	await get_tree().process_frame
	if cards.has(id):
		_scroll.scroll_vertical = int(cards[id].root.position.y)

func _nav_button(t: Dictionary) -> Button:
	var b := Button.new()
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 68
	b.flat = true
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.offset_top = 5
	v.offset_bottom = -15
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation",1)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(v)
	var icon := UISkin.image("ui_nav_%s_off"%t.icon,Vector2(26,26))
	icon.name = "Icon"
	v.add_child(icon)
	var words := _text(t.label,11,SUB)
	words.name = "Label"
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(words)
	_dot(b,PRESET_CENTER_TOP,Vector2(15,11))
	b.pressed.connect(show_tab.bind(t.id,""))
	nav[t.id] = b
	return b

func _dot(on: Button, corner: LayoutPreset, at: Vector2) -> void:
	var dot := Control.new()
	dot.name = "Dot"
	dot.set_anchors_and_offsets_preset(corner)
	dot.position += at
	dot.mouse_filter = MOUSE_FILTER_IGNORE
	dot.draw.connect(func() -> void:
		dot.draw_circle(Vector2.ZERO,6.5,Color.WHITE,true,-1,true)
		dot.draw_circle(Vector2.ZERO,5.,RED,true,-1,true))
	on.add_child(dot)

## 지금 살 수 있는 것이나 새로 온 것이 있는지. 탭과 칩의 빨간 점이 함께 쓴다. which를 비우면 탭 전체를 본다.
func news(id: String, which := "") -> bool:
	match id:
		"mart":
			return GameState.stock_total()==0 and GameState.money>=GameState.bait_won(IncData.START_BAIT)
		"home":
			return which!="auto" and IncData.tools().any(func(t: Dictionary) -> bool:
					return not GameState.has_tool(t.id) and GameState.money>=t.price) \
				or which!="auto" and not GameState.ultimate_maxed() and GameState.money>=GameState.ultimate_price() \
				or which!="hand" and IncData.dispensers().any(func(d: Dictionary) -> bool:
					return not GameState.dispenser_maxed(d.id) and GameState.money>=GameState.dispenser_price(d.id))
		"dex":
			return _unseen(which)
		"upgrade":
			return IncData.upgrades().any(func(u: Dictionary) -> bool:
				return which in ["",u.group] and not GameState.upgrade_maxed(u.id) and not GameState.upgrade_shut(u.id) and GameState.money>=GameState.upgrade_price(u.id))
	return false

## 새로 온 친구나 비둘기가 도감에서 기다리는지
func _unseen(which := "") -> bool:
	return _fresh.keys().any(func(id: String) -> bool:
		return which in ["",_fresh[id]] and (GameState.has_companion(id) or _fresh[id]=="color" and GameState.pigeons>=_tier(id).at))

## 보던 도감을 떠난다. 거기 있던 새 표시는 본 것으로 친다.
func _looked() -> void:
	if tab!="dex" or cells.is_empty():
		return
	for id: String in _fresh.keys():
		if _fresh[id]==chip.dex:
			_fresh.erase(id)

static func _tier(id: String) -> Dictionary:
	for tier in IncData.tiers():
		if tier.id==id:
			return tier
	return {}

func refresh() -> void:
	if not is_inside_tree():
		return
	_title.text = _tab(tab).label
	_balance.text = IncData.fmt_won(GameState.money) if GameState.money<10_000_000_000 else IncData.fmt_won_short(GameState.money)
	for id: String in nav:
		var on := id==tab
		(nav[id].find_child("Icon",true,false) as TextureRect).texture = UISkin.tex("ui_nav_%s_%s"%[_tab(id).icon,"on" if on else "off"])
		(nav[id].find_child("Label",true,false) as Label).add_theme_color_override("font_color",INK if on else SUB)
		nav[id].get_node("Dot").visible = not on and news(id)
	for c: String in chips:
		chips[c].get_node("Dot").visible = c!=chip[tab] and news(tab,c)
	if _key()!=_filled:
		_fill()
	for id: String in cards:
		cards[id].refresh.call(cards[id])
	if tab=="mart":
		_show_bag()
	if tab=="dex":
		chips.friend.text = "동물 친구 %d/%d"%[GameState.companions.size(),IncData.companions().size()]
		chips.color.text = "비둘기 종류 %d/%d"%[IncData.top_tier(GameState.pigeons)+1,IncData.tiers().size()]
		_show_about()

## 목록에 들어갈 카드가 바뀌었는지 (새 먹이가 열렸을 때)
var _filled := ""
func _key() -> String:
	return "%s:%s:%d:%d"%[tab,chip[tab],GameState.stage,GameState.mods.size()]

func _fill() -> void:
	_filled = _key()
	_held = Callable()
	cards.clear()
	cells.clear()
	_about.visible = tab=="dex" and chip.dex!="skin"
	_about.get_parent().visible = _about.visible
	_bag.visible = tab=="mart"
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if tab!="dex" or chip.dex=="skin":
		_gap(5.)
	match tab:
		"mart": _fill_baits()
		"home" when chip.home=="hand": _fill_tools()
		"home": _fill_dispensers()
		"dex" when chip.dex=="skin": _fill_skins()
		"dex": _fill_book(chip.dex)
		"comm": _fill_comm()
		"upgrade" when chip.upgrade=="mod": _fill_mods()
		"upgrade": _fill_spec(chip.upgrade)
	_gap(7.)

func _gap(tall: float) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = tall
	space.mouse_filter = MOUSE_FILTER_PASS
	_list.add_child(space)

## ---------------------------------------------------------------------------
## 카드
## ---------------------------------------------------------------------------
## 흰 카드: 그림 / 이름 + 한 줄 / 값 단추. refresh(card)가 글과 단추를 새로 맞춘다.
func _card(id: String, art: Texture2D, title: String, refresh_card: Callable, act: Callable, repeat := false, slot := 58.) -> Dictionary:
	var sheet := _sheet()
	sheet.name = "Card_"+id
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation",10)
	sheet.add_child(row)
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(slot,slot)
	frame.size_flags_vertical = SIZE_SHRINK_CENTER
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel",UISkin.flat(SLOT,12,0))
	row.add_child(frame)
	var picture := TextureRect.new()
	picture.texture = art
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,3)
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(picture)
	var badge := _text("",12,Color.WHITE,true)
	badge.add_theme_stylebox_override("normal",UISkin.flat(INK,8,5))
	badge.hide()
	frame.add_child(badge)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation",3)
	row.add_child(words)
	var first := HBoxContainer.new()
	first.mouse_filter = MOUSE_FILTER_IGNORE
	first.add_theme_constant_override("separation",5)
	words.add_child(first)
	var name_label := _text(title,_fit(title,150.,16,13),INK,true)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	first.add_child(name_label)
	var line := _text("",13,SUB)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(line)
	var button := Button.new()
	button.custom_minimum_size = Vector2(74,46)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	row.add_child(button)
	var stack := VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.mouse_filter = MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation",-1)
	button.add_child(stack)
	var big := _text("",14,Color.WHITE,true)
	var small := _text("",11,Color.WHITE,true)
	for l: Label in [big,small]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(l)
	var card := {"id":id,"root":sheet.get_parent(),"photo":picture,"badge":badge,"frame":slot,"first":first,"name":name_label,"text":line,"words":words,
		"button":button,"big":big,"small":small,"refresh":refresh_card,"look":"","face":""}
	_wire(card,act,repeat)
	cards[id] = card
	_list.add_child(sheet.get_parent())
	return card

## 연회색 바탕 위의 흰 카드 한 장
func _sheet() -> PanelContainer:
	var sheet := PanelContainer.new()
	sheet.mouse_filter = MOUSE_FILTER_PASS
	var paper := UISkin.flat(Color.WHITE,15,11)
	paper.shadow_color = Color(.06,.09,.16,.07)
	paper.shadow_size = 3
	paper.shadow_offset = Vector2(0,1.5)
	sheet.add_theme_stylebox_override("panel",paper)
	_pad(sheet,12,5,12,5)
	return sheet

## 누르면 사고, repeat이면 누르고 있는 동안 점점 빨리 산다. act(n)은 n개를 샀는지 돌려준다.
func _wire(card: Dictionary, act: Callable, repeat: bool) -> void:
	var button: Button = card.button
	button.button_down.connect(func() -> void:
		if not act.call(1):
			Sfx.play_ui_click()
			return
		_pop(card)
		if repeat:
			_held = func(n: int) -> bool:
				var done: bool = act.call(n)
				if not done and n>1:
					done = act.call(1)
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

## 단추 모양: "buy" 살 수 있음, "poor" 돈이나 자리가 모자람, "done" 다 삼, "lock" 아직, "on" 켜짐. small은 아랫줄의 작은 글씨.
func _face(card: Dictionary, look: String, words: String, small := "") -> void:
	var b: Button = card.button
	card.face = words
	card.big.text = words
	card.big.add_theme_font_size_override("font_size",_fit(words,64.,14,11))
	card.small.text = small
	card.small.visible = small!=""
	b.disabled = look!="buy" and look!="on"
	if card.look==look:
		return
	card.look = look
	var bg: Color = {"buy":ORANGE,"poor":Color("#eceff3"),"done":MINT,"lock":Color("#eceff3"),"on":NAVY}[look]
	var fg: Color = {"buy":Color.WHITE,"poor":Color("#9aa1ac"),"done":TEAL,"lock":Color("#9aa1ac"),"on":Color.WHITE}[look]
	_paint(b,bg,fg,11,14,true)
	card.big.add_theme_color_override("font_color",fg)
	card.small.add_theme_color_override("font_color",fg)

func _badge(card: Dictionary, words: String) -> void:
	var l: Label = card.badge
	l.visible = words!=""
	if l.text!=words:
		l.text = words
		l.reset_size()
	l.position = Vector2.ONE*(float(card.get("frame",62.))+5.)-l.size

func _price(card: Dictionary, price: int, verb := "사기") -> void:
	_face(card,"buy" if GameState.money>=price else "poor",IncData.fmt_won_short(price),verb)

func _lock(card: Dictionary, stage: int) -> void:
	_hide(card,IncData.MILESTONES[stage-1].at)

## 비둘기가 이만큼 모이면 열리는 것
func _hide(card: Dictionary, at: int) -> void:
	card.photo.modulate = Color(0,0,0,.38)
	card.name.text = "아직 비밀"
	card.name.add_theme_color_override("font_color",SUB)
	card.text.text = UISkin.keep("비둘기 %s가 모이면 열려요"%IncData.fmt_birds(at))
	_face(card,"lock","잠김")

## ---------------------------------------------------------------------------
## 1. 먹이 마트
## ---------------------------------------------------------------------------
func _fill_baits() -> void:
	var open: Array[Dictionary] = []
	var locked: Array[Dictionary] = []
	for bait in IncData.BAITS:
		if GameState.bait_open(bait.id):
			open.push_front(bait)
		elif locked.size()<2:
			locked.append(bait)
	for bait in open:
		_card(bait.id,ModelPhoto.bait(bait.id),bait.name,_show_bait.bind(bait),
			func(n: int) -> bool: return GameState.buy_bait(bait.id,n*GameState.pack_of(bait.id))>0,true)
	for bait in locked:
		_card(bait.id,ModelPhoto.bait(bait.id),bait.name,_lock.bind(int(bait.stage)),func(_n: int) -> bool: return false)

## 단추에는 지금 정말로 담을 수 있는 수와 그 값을 적는다. 자리나 돈이 한 묶음에 모자라면 되는 만큼만 담는다.
func _show_bait(card: Dictionary, bait: Dictionary) -> void:
	var have := GameState.stock_of(bait.id)
	card.text.text = UISkin.keep(_who(bait))
	_badge(card,IncData.comma(have) if have>0 else "")
	var pack := GameState.pack_of(bait.id)
	var n := GameState.affordable(bait.id,pack)
	if n>0:
		_face(card,"buy",IncData.fmt_won_short(n*GameState.bait_won(bait.id)),"%s개 담기"%IncData.comma(n))
	elif GameState.buy_block(bait.id)=="bag":
		_face(card,"poor","가방 가득")
	else:
		_face(card,"poor",IncData.fmt_won_short(GameState.pack_price(bait.id)),"%s개 담기"%IncData.comma(pack))

## 지금 고른 먹이로 가방을 채운다. 아직 살 수 없는 먹이를 들고 있으면 식빵으로.
func _filler() -> String:
	return GameState.selected_bait if GameState.bait_open(GameState.selected_bait) else IncData.START_BAIT

## 마트 맨 위: 가방에 든 수 / 담을 수 있는 수. 가득 차면 에코백 키우는 곳으로 데려다준다.
func _build_bag() -> Control:
	var sheet := _sheet()
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation",9)
	sheet.add_child(row)
	var icon := UISkin.image("icons/ico_upg_bait_bag_bonus",Vector2(38,38))
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation",4)
	row.add_child(words)
	var count := _text("",15,INK,true)
	words.add_child(count)
	var gauge := _gauge(func() -> float: return _filled_part(GameState.stock_total(),GameState.bag_size()),func() -> Color: return ORANGE if _bag_card.full else TEAL)
	words.add_child(gauge)
	var fill := Button.new()
	fill.name = "Fill"
	fill.custom_minimum_size.y = 26
	fill.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_paint(fill,Color("#e6f6f3"),TEAL,9,12,true)
	fill.pressed.connect(func() -> void:
		if GameState.buy_bait(_filler(),GameState.bag_room())>0:
			Sfx.cue("ui_buy_chime",-16.,1.,95)
			_dirty = true)
	words.add_child(fill)
	var grow := Button.new()
	grow.text = "가득 찼어요  에코백 키우기"
	grow.custom_minimum_size.y = 26
	grow.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_paint(grow,Color("#fff1e4"),Color("#ea580c"),9,12,true)
	grow.pressed.connect(func() -> void:
		show_tab("upgrade","bait")
		_scroll_to(IncData.upgrade_for("bait_bag_capacity_mult").id))
	words.add_child(grow)
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.mouse_filter = MOUSE_FILTER_IGNORE
	side.add_theme_constant_override("separation",3)
	row.add_child(side)
	var label := _text("자동 재주문",11,SUB,true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(label)
	var toggle := Button.new()
	toggle.name = "AutoReorder"
	toggle.custom_minimum_size = Vector2(62,28)
	toggle.size_flags_horizontal = SIZE_SHRINK_CENTER
	toggle.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		toggle.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	toggle.draw.connect(func() -> void:
		var on: bool = GameState.auto_reorder
		toggle.draw_style_box(UISkin.flat(TEAL if on else Color("#c3c9d2"),14,0),Rect2(Vector2.ZERO,toggle.size))
		toggle.draw_circle(Vector2(toggle.size.x-14. if on else 14.,14.),11.,Color.WHITE,true,-1,true)
		toggle.draw_string(FontScope.PHONE_BOLD,Vector2(8. if on else 27.,18.),"ON" if on else "OFF",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE))
	toggle.pressed.connect(func() -> void:
		Sfx.play_ui_click()
		GameState.set_auto_reorder(not GameState.auto_reorder)
		toggle.queue_redraw())
	side.add_child(toggle)
	_bag_card = {"count":count,"gauge":gauge,"grow":grow,"side":side,"toggle":toggle,"fill":fill,"full":false}
	return sheet.get_parent()

func _show_bag() -> void:
	var have := GameState.stock_total()
	var most := GameState.bag_size()
	_bag_card.full = have>=most
	_bag_card.count.text = "가방 %s / %s개"%[IncData.comma(have),IncData.comma(most)]
	_bag_card.gauge.visible = not _bag_card.full
	_bag_card.gauge.queue_redraw()
	_bag_card.grow.visible = _bag_card.full
	var bait := _filler()
	var n := GameState.affordable(bait,GameState.bag_room())
	_bag_card.fill.visible = n>GameState.pack_of(bait)            # 한 묶음이면 아래 카드의 단추로 충분하다
	_bag_card.fill.text = "%s %s  %s"%[IncData.get_bait(bait).name,"가득 담기" if n==GameState.bag_room() else "%s개 담기"%IncData.comma(n),
		IncData.fmt_won_short(n*GameState.bait_won(bait))]
	_bag_card.side.visible = GameState.helps("auto_reorder_bait")
	_bag_card.toggle.queue_redraw()

## 먹이 하나로 오는 비둘기. 잠깐 켜지는 피버는 빼고 적는다.
static func _who(bait: Dictionary) -> String:
	return "하나에 비둘기 +%s"%IncData.fmt_birds(int(GameState.birds_for(bait,1.,GameState.hand_power())/GameState.fever_mult()))

## 3.0 → "3", 2.22 → "2.2"
static func _short(v: float) -> String:
	return ("%.1f"%v).trim_suffix(".0")

## 1.15 → "1.15", 1.60 → "1.6"
static func _ratio(v: float) -> String:
	return ("%.2f"%v).rstrip("0").trim_suffix(".")

## ---------------------------------------------------------------------------
## 2. 장비 거래
## ---------------------------------------------------------------------------
## 손 도구 일곱은 사면 바로 손에 든다. 예전 도구도 언제든 다시 들 수 있다. 맨 아래에는 Q로 부르는 필살기가 있다.
func _fill_tools() -> void:
	for tool in IncData.tools():
		_card(tool.id,ModelPhoto.gear(tool.id),tool.name,func(card: Dictionary) -> void:
			card.text.text = UISkin.keep(tool_words(tool))
			if GameState.equipped_tool_id==tool.id:
				_face(card,"done","사용 중")
			elif GameState.has_tool(tool.id):
				_face(card,"on","들기")
			else:
				_price(card,tool.price),
			func(_n: int) -> bool: return GameState.equip_tool(tool.id) or GameState.buy_tool(tool.id))
	var last := IncData.ultimate()
	var card := _card(last.id,ModelPhoto.gear(last.id),ULTIMATE,_show_ultimate,func(_n: int) -> bool: return GameState.buy_ultimate(),true)
	_add_steps(card)
	_add_gauge(card,func() -> float: return _filled_part(GameState.ultimate,IncData.ULTIMATE_MAX))

const ULTIMATE := "[Q] 궤도 바게트"

## 한 번에 쓰는 먹이, 빠르기, 먹이 하나의 힘. 빠르기와 힘은 맨손과 견주어 적는다.
static func tool_words(tool: Dictionary) -> String:
	if tool.id==IncData.START_TOOL:
		return "먹이를 1개씩 던져요\n처음부터 쓰던 손이에요"
	return "먹이 %d개씩 · %s배 빨리\n하나에 비둘기 %s배"%[tool.breads,_ratio(tool.rate),_short(tool.birds)]

## 필살기: 사기 전에는 무엇을 하는지, 산 뒤에는 키우면 무엇이 좋아지는지
func _show_ultimate(card: Dictionary) -> void:
	var level := GameState.ultimate
	var grows := level>0 and not GameState.ultimate_maxed()
	card.text.text = UISkin.keep("하늘에서 초대형 바게트가 떨어져요" if level==0 else "먹이 %d개로 비둘기 %s배"%[IncData.ultimate().breads,_short(GameState.ultimate_blow(level))])
	card.now.text = "%s초마다"%_short(GameState.ultimate_cooldown(level))
	card.next.visible = grows
	if grows:
		card.now.text = "%s초"%_short(GameState.ultimate_cooldown(level))
		card.next.text = "→ %s초마다"%_short(GameState.ultimate_cooldown(level+1))
	_badge(card,"Lv.%d"%level if level>0 else "")
	card.gauge.visible = level>0
	card.gauge.queue_redraw()
	if GameState.ultimate_maxed():
		_face(card,"done","완성")
	else:
		_price(card,GameState.ultimate_price(),"강화" if level>0 else "사기")

## 자동 살포기 넷은 사면 광장에 놓이고, 그다음부터는 한 단계씩 키운다.
func _fill_dispensers() -> void:
	for machine in IncData.dispensers():
		var card := _card(machine.id,ModelPhoto.gear(machine.id),machine.name,_show_dispenser.bind(machine),
			func(_n: int) -> bool: return GameState.buy_dispenser(machine.id),true)
		_add_steps(card)
		card.room = _text("",13,SUB)
		card.words.add_child(card.room)
		_add_gauge(card,func() -> float: return _filled_part(GameState.dispenser_level(machine.id),int(machine.max)))

## 한 번 뿌리면 오는 비둘기, 뿌리는 간격, 빵통에 들어가는 먹이. 키우면 간격과 빵통이 좋아진다.
func _show_dispenser(card: Dictionary, machine: Dictionary) -> void:
	var level := GameState.dispenser_level(machine.id)
	var grows := level>0 and not GameState.dispenser_maxed(machine.id)
	card.text.text = UISkin.keep("먹이 %d개로 +%s"%[GameState.dispenser_breads(machine.id),_dispenser_birds(machine)])
	card.now.text = "%s초%s"%[_short(GameState.dispenser_every(machine.id,level)),"" if grows else "마다 뿌려요"]
	card.next.visible = grows
	card.room.text = "빵통에 먹이 %s개"%IncData.comma(GameState.tank_size(machine.id,level))
	if grows:
		card.next.text = "→ %s초마다"%_ratio(GameState.dispenser_every(machine.id,level+1))
		card.now.text = "%s초"%_ratio(GameState.dispenser_every(machine.id,level))
		card.room.text = "빵통 %s → %s개"%[IncData.comma(GameState.tank_size(machine.id,level)),IncData.comma(GameState.tank_size(machine.id,level+1))]
	_badge(card,"Lv.%d"%level if level>0 else "")
	card.gauge.visible = level>0
	card.gauge.queue_redraw()
	if GameState.dispenser_maxed(machine.id):
		_face(card,"done","완성")
	else:
		_price(card,GameState.dispenser_price(machine.id),"강화" if level>0 else "사기")

## 살포기가 고른 먹이로 한 번 뿌리면 오는 비둘기. 잠깐 켜지는 피버는 빼고 적는다.
static func _dispenser_birds(machine: Dictionary) -> String:
	return IncData.fmt_birds(int(maxf(1.,GameState.birds_for(GameState.selected_def(),GameState.dispenser_breads(machine.id),GameState.dispenser_power(machine.id))/GameState.fever_mult())))

## ---------------------------------------------------------------------------
## 3. 구구도감: 동물 친구 28 · 비둘기 8종 · 스킨
## ---------------------------------------------------------------------------
func _fill_skins() -> void:
	for skin in IncData.SKINS:
		_card(skin.id,ModelPhoto.creature("santa"),skin.name,func(card: Dictionary) -> void:
			if not GameState.skin_open(skin.id):
				_hide(card,skin.at)
				return
			card.photo.modulate = Color.WHITE
			card.name.text = skin.name
			card.name.add_theme_color_override("font_color",INK)
			card.text.text = UISkin.keep(skin.text)
			_face(card,"on" if GameState.skin_on(skin.id) else "buy","벗기기" if GameState.skin_on(skin.id) else "씌우기"),
			func(_n: int) -> bool:
				GameState.set_skin(skin.id,not GameState.skin_on(skin.id))
				return true)

## 친구든 비둘기든 한 칸은 같은 꼴이다: 왔는지, 얼마나 찼는지, 오면 무엇이 좋은지
func _entry(which: String, id: String) -> Dictionary:
	if which=="friend":
		var def := IncData.get_companion(id)
		return {"name":def.name,"here":GameState.has_companion(id),"have":GameState.companion_progress(id),"need":def.need,"hint":def.hint,"gift":def.perk,"quip":def.quip}
	var tier := _tier(id)
	return {"name":tier.name,"here":GameState.pigeons>=tier.at,"have":GameState.pigeons,"need":tier.at,"hint":"비둘기 %s 달성"%IncData.fmt_birds(tier.at),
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
	_list.add_child(_pad(grid,12,12,12,14))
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

static func _filled_part(have: int, need: int) -> float:
	return clampf(float(have)/float(maxi(1,need)),0.,1.)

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

## 이 너비를 넘지 않는 가장 큰 글씨
static func _fit(words: String, wide: float, from := 12, least := 9) -> int:
	var px := from
	while px>least and FontScope.PHONE_BOLD.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>wide:
		px -= 1
	return px

func _draw_cell(b: Button, which: String, id: String, photo: Texture2D) -> void:
	var row := _entry(which,id)
	var box := UISkin.flat(Color.WHITE if row.here else Color("#e9ecf1"),12,0)
	if pick[which]==id:
		box.border_color = INK
		box.set_border_width_all(2)
	b.draw_style_box(box,Rect2(Vector2.ZERO,b.size))
	var side := minf(b.size.x-12.,b.size.y-28.)
	b.draw_texture_rect(photo,Rect2((b.size.x-side)*.5,4,side,side),false,Color.WHITE if row.here else SHADOW)
	var words: String = row.name if row.here else "???"
	var px := _fit(words,b.size.x-8.)
	b.draw_string(FontScope.PHONE_BOLD,Vector2(4,b.size.y-(10. if row.here else 14.)),words,HORIZONTAL_ALIGNMENT_CENTER,b.size.x-8.,px,INK if row.here else SUB)
	if not row.here:
		_draw_bar(b,Rect2(12,b.size.y-9.,b.size.x-24.,4),_filled_part(row.have,row.need),Color("#dcdfe4"))
	if _fresh.has(id):
		b.draw_circle(Vector2(b.size.x-9.,9.),6.,Color.WHITE,true,-1,true)
		b.draw_circle(Vector2(b.size.x-9.,9.),4.6,RED,true,-1,true)

static func _draw_bar(on: CanvasItem, at: Rect2, part: float, back := LINE, ink := ORANGE) -> void:
	on.draw_style_box(UISkin.flat(back,int(at.size.y*.5),0),at)
	if part>0.:
		on.draw_style_box(UISkin.flat(ink,int(at.size.y*.5),0),Rect2(at.position,Vector2(maxf(at.size.y,at.size.x*part),at.size.y)))

## 얇은 막대: 얼마나 키웠는지, 가방이 얼마나 찼는지
static func _gauge(part: Callable, ink: Callable) -> Control:
	var bar := Control.new()
	bar.custom_minimum_size.y = 8
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void: _draw_bar(bar,Rect2(0,2,bar.size.x,5),part.call(),Color("#e8ecf1"),ink.call()))
	return bar

func _add_gauge(card: Dictionary, part: Callable) -> void:
	card.gauge = _gauge(part,func() -> Color: return TEAL)
	card.words.add_child(card.gauge)

func _bar(part: Callable) -> Control:
	var bar := Control.new()
	bar.custom_minimum_size.y = 10
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void: _draw_bar(bar,Rect2(0,2,bar.size.x,8),part.call()))
	return bar

## 도감 위쪽에 붙어 있는 설명: 큰 그림, 이름, 해 주는 일(또는 오는 조건), 한마디(또는 얼마나 찼는지).
func _build_about() -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 96
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",13)
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(88,88)
	frame.size_flags_vertical = SIZE_SHRINK_CENTER
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel",UISkin.flat(SLOT,14,0))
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
	var bar := _bar(func() -> float: return _about_card.part)
	words.add_child(bar)
	_about_card = {"photo":photo,"name":title,"line":line,"tail":tail,"bar":bar,"part":0.}
	return row

func _show_about() -> void:
	if not _about.visible:
		return
	var id: String = pick[chip.dex]
	var row := _entry(chip.dex,id)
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
## 4. 동네생활
## ---------------------------------------------------------------------------
func _fill_comm() -> void:
	for post in GameState.community_feed():
		var v := VBoxContainer.new()
		v.mouse_filter = MOUSE_FILTER_PASS
		v.add_theme_constant_override("separation",6)
		var who := HBoxContainer.new()
		who.mouse_filter = MOUSE_FILTER_PASS
		who.add_theme_constant_override("separation",7)
		var author := _text(post.author,13,INK,true)
		who.add_child(author)
		var meta := _text(post.meta_text,12,SUB)
		meta.size_flags_horizontal = SIZE_EXPAND_FILL
		who.add_child(meta)
		v.add_child(who)
		var body := _text(UISkin.keep(post.text),15,INK)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_constant_override("line_spacing",4)
		v.add_child(body)
		if COMM_PHOTOS.has(post.id):
			var clip := Panel.new()
			clip.custom_minimum_size.y = 150
			clip.mouse_filter = MOUSE_FILTER_IGNORE
			clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
			clip.add_theme_stylebox_override("panel",UISkin.flat(PAPER,12,0))
			var picture := UISkin.image(COMM_PHOTOS[post.id],Vector2.ZERO,TextureRect.STRETCH_KEEP_ASPECT_COVERED)
			picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			clip.add_child(picture)
			v.add_child(clip)
		var like := Button.new()
		like.size_flags_horizontal = SIZE_SHRINK_BEGIN
		like.custom_minimum_size = Vector2(66,30)
		like.icon = UISkin.tex("ui_ico_heart_like")
		like.expand_icon = true
		like.add_theme_constant_override("icon_max_width",17)
		v.add_child(like)
		var sheet := _sheet()
		sheet.add_child(_pad(v,4,2,4,1))
		_list.add_child(sheet.get_parent())
		var likes: int = 3+absi(hash(post.id))%37
		var face := func() -> void:
			var on: bool = GameState.liked.has(post.id)
			like.text = str(likes+int(on))
			_paint(like,Color("#ffecec") if on else SOFT,RED if on else INK,9,13)
		face.call()
		like.pressed.connect(func() -> void:
			GameState.toggle_like(post.id)
			Sfx.play_ui_click()
			face.call())

## ---------------------------------------------------------------------------
## 5. 내 스펙: 이름과 단계, 무엇이 얼마에서 얼마로 오르는지, 값. 막대가 다 차면 끝이다.
## ---------------------------------------------------------------------------
func _fill_spec(group: String) -> void:
	for up in IncData.upgrades():
		if up.group!=group:
			continue
		var card := _card(up.id,_spec_art(up),up.name,_show_spec.bind(up),
			func(_n: int) -> bool: return GameState.buy_upgrade(up.id),true,46.)
		card.name.size_flags_horizontal = SIZE_FILL
		card.name.clip_text = false
		card.name.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		var level := _text("",11,TEAL,true)
		level.add_theme_stylebox_override("normal",UISkin.flat(MINT,7,0))
		var box := level.get_theme_stylebox("normal") as StyleBoxFlat
		box.content_margin_left = 5
		box.content_margin_right = 5
		box.content_margin_top = 1
		box.content_margin_bottom = 2
		level.size_flags_vertical = SIZE_SHRINK_CENTER
		card.first.add_child(level)
		card.level = level
		_add_gauge(card,func() -> float: return _filled_part(GameState.upgrade_level(up.id),int(up.max)))

## 강화 그림. 기획의 그림이 아직 없으면 먹이 그림으로 대신한다.
static func _spec_art(up: Dictionary) -> Texture2D:
	var file := "icons/ico_"+String(up.id).replace("_stat_","_")
	return UISkin.tex(file) if ResourceLoader.exists("res://assets/ui/%s.png"%file) else ModelPhoto.bait(IncData.START_BAIT)

## 카드에 "지금 → 다음" 줄을 붙인다.
func _add_steps(card: Dictionary) -> void:
	var steps := HBoxContainer.new()
	steps.mouse_filter = MOUSE_FILTER_IGNORE
	steps.add_theme_constant_override("separation",4)
	card.now = _text("",14,INK,true)
	card.next = _text("",14,GREEN,true)
	steps.add_child(card.now)
	steps.add_child(card.next)
	card.words.add_child(steps)

func _show_spec(card: Dictionary, up: Dictionary) -> void:
	var level := GameState.upgrade_level(up.id)
	card.level.text = "Lv.%d/%d"%[level,up.max]
	card.name.add_theme_font_size_override("font_size",_fit(up.name,156.-FontScope.PHONE_BOLD.get_string_size(card.level.text,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x-15.,16,13))
	var words := "%s %s"%[SPEC[up.stat][0],spec_value(up.stat,level)]
	if level<up.max:
		words = "%s %s%s → %s"%[SPEC[up.stat][0],SPEC[up.stat][1],_amount(up.stat,level),spec_value(up.stat,level+1)]
	if GameState.has_mod("mod_whistle_snap") and SNAPPED.has(up.stat):      # 피버가 없으므로 한 번 불 때 무엇이 느는지로 적는다
		words = "%s %s"%[SNAPPED[up.stat],_snapped(up.stat,level)]
		if level<up.max:
			words += " → %s"%_snapped(up.stat,level+1)
	var shut := GameState.upgrade_shut(up.id)
	if shut:
		words = "기관총 손목은 모으지 않아요"
	card.text.text = words
	card.text.add_theme_font_size_override("font_size",_fit(words,156.,13,11))
	card.gauge.queue_redraw()
	if level>=up.max:
		_face(card,"done","완성")
	elif shut:
		_face(card,"lock","안 써요")
	else:
		_price(card,GameState.upgrade_price(up.id),"강화")

## 즉발 기습 휘파람을 골랐을 때 한 번 불면 오는 비둘기와 떨어지는 동전 (잠깐 켜지는 폭주는 뺀다)
const SNAPPED := {"whistle_fever_mult": "한 번 불면", "whistle_fever_duration": "한 번 불면", "whistle_coin_mult": "한 번 불면"}
static func _snapped(stat: String, level: int) -> String:
	var mult: float = GameState.ability("whistle_fever_mult",level) if stat=="whistle_fever_mult" else GameState.ability("whistle_fever_mult")
	var seconds: float = GameState.ability("whistle_fever_duration",level) if stat=="whistle_fever_duration" else GameState.ability("whistle_fever_duration")
	var birds := GameState.snap_birds(mult,seconds)
	return IncData.fmt_won_short(GameState.snap_won(birds,GameState.ability(stat,level))) if stat=="whistle_coin_mult" else IncData.fmt_birds(birds)

## 스킬 개조: 이웃에게서 고른 것 넷. 아직 고르지 않은 자리는 누가 언제 찾아오는지 적는다.
func _fill_mods() -> void:
	var top := _sheet()
	top.name = "Card_mod_next"
	var words := _text(UISkin.keep(mod_news()),15,INK,true)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(words)
	_list.add_child(top.get_parent())
	for group in IncData.mod_groups():
		_mod_slot(group,GameState.mod_in(group))

func _mod_slot(group: String, id: String) -> void:
	var def := IncData.get_mod(id) if id!="" else IncData.mods_in(group)[0]
	var look: Array = Skill.LOOK[group]
	var sheet := _sheet()
	sheet.name = "Card_"+(id if id!="" else "mod_empty_"+group)
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation",11)
	sheet.add_child(row)
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(62,62)
	frame.size_flags_vertical = SIZE_SHRINK_BEGIN
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel",UISkin.flat(SLOT,12,0))
	row.add_child(frame)
	var picture := TextureRect.new()
	picture.texture = UISkin.tex(def.art) if id!="" else _head(def.npc)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,5)
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	picture.modulate = Color.WHITE if id!="" else SHADOW
	frame.add_child(picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation",4)
	row.add_child(words)
	var pill := _text(def.group_name,11,Color(look[2]),true)
	var paper := UISkin.flat(Color(look[0]),8,0)
	paper.content_margin_left = 7
	paper.content_margin_right = 7
	paper.content_margin_top = 2
	paper.content_margin_bottom = 3
	pill.add_theme_stylebox_override("normal",paper)
	pill.size_flags_horizontal = SIZE_SHRINK_BEGIN
	words.add_child(pill)
	if id=="":
		words.add_child(_text(def.npc_name+("이" if (def.npc_name.unicode_at(def.npc_name.length()-1)-0xac00)%28>0 else "가")+" 찾아와요",16,INK,true))
		var line := _text(UISkin.keep(mod_wait(group)),13,SUB)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(line)
		var steps := GameState.mod_steps(group)
		var gauge: Control = _bar(func() -> float: return _filled_part(GameState.mod_steps(group)[0],steps[1])) if steps[1]>1 else null
		if gauge!=null:
			words.add_child(gauge)
		var fresh := func(card: Dictionary) -> void:
			card.text.text = UISkin.keep(mod_wait(group))
			if card.gauge!=null:
				var now := GameState.mod_steps(group)
				card.gauge.visible = now[0]<now[1]
				card.gauge.queue_redraw()
		cards["mod_"+group] = {"id":"mod_"+group,"root":sheet.get_parent(),"text":line,"gauge":gauge,"refresh":fresh}
		fresh.call(cards["mod_"+group])
	else:
		words.add_child(_text(def.name,17,INK,true))
		var told := Skill.both(id)
		for i in 2:
			var line := HBoxContainer.new()
			line.mouse_filter = MOUSE_FILTER_IGNORE
			line.add_theme_constant_override("separation",6)
			var ink := Color("#0b7a4e") if i==0 else Color("#c22b2b")
			var mark := Control.new()
			mark.mouse_filter = MOUSE_FILTER_IGNORE
			mark.custom_minimum_size = Vector2(11,17)
			mark.draw.connect(func() -> void:
				var way := 1. if i==0 else -1.
				mark.draw_colored_polygon(PackedVector2Array([Vector2(5.5,10.-5.*way),Vector2(11.,10.+4.*way),Vector2(0.,10.+4.*way)]),ink))
			line.add_child(mark)
			var said := _text(UISkin.keep(told[i]),13,ink,true)
			said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			said.size_flags_horizontal = SIZE_EXPAND_FILL
			line.add_child(said)
			words.add_child(line)
	_list.add_child(sheet.get_parent())

static func mod_news() -> String:
	return "스킬 넷을 모두 바꿨어요!" if GameState.mods.size()>=IncData.mod_groups().size() else "스킬을 배워서 써 보면 이웃이 찾아와 더 재미있게 바꿔 줘요"

## 이 자리의 이웃이 언제 찾아오는지
static func mod_wait(group: String) -> String:
	var steps := GameState.mod_steps(group)
	if steps[0]>=steps[1]:
		return "광장에서 꾹 눌러 모아 던져 보세요!" if group=="throw" and GameState.count("charged")==0 else "휴대폰을 닫으면 곧 와요!"
	match group:
		"throw": return "“%s”를 배우면 와요"%IncData.get_upgrade(IncData.mods_in(group)[0].needs).name
		"whistle": return "휘파람을 %d번 불면 와요 (%d / %d)"%[steps[1],steps[0],steps[1]]
		"dispenser": return "자동 살포기를 처음 세우면 와요"
	return "필살기 궤도 바게트를 사면 와요"

## 이웃의 얼굴 (아직 오지 않아 그림자로 보인다)
static func _head(npc: String) -> Texture2D:
	var cut := AtlasTexture.new()
	cut.atlas = load("res://assets/portraits/npc_%s_neutral.png"%npc)
	cut.region = Rect2(116,18,280,280)
	return cut

static func _amount(stat: String, level: int) -> String:
	var v := GameState.ability(stat,level)
	if stat=="throw_cooldown_mult":
		v = 1./v                                  # 걸리는 시간이 줄어든 만큼 빨라진다
	return IncData.comma(int(v)) if v>=1000. else _ratio(v)

## 이 단계일 때의 능력을 읽기 좋게: "4.7m/s", "+3", "1.25배"
static func spec_value(stat: String, level: int) -> String:
	return SPEC[stat][1]+_amount(stat,level)+SPEC[stat][2]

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
