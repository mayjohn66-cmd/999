extends Control
class_name GuguMarket
## 구구마켓 (v5.5 · ADR-043 D절). 탭 넷: 먹이 마트 / 도우미 / 장비·스킨 / 도감·동네.
## 카드 한 장에는 이름, 효과 한 줄, 값만 적는다. 값 단추를 누르고 있으면 계속 산다.
## MarketPhone.app(350×626) 안에 산다. 숫자는 모두 GameState에서 읽는다.

const UISkin = preload("res://scripts/ui_skin.gd")
const ORANGE := Color("#ff6f0f")
const INK := Color("#1e1e24")
const SUB := Color("#7b818b")
const LINE := Color("#eceef1")
const SOFT := Color("#f2f3f6")
const GREEN := Color("#12a150")
const RED := Color("#e03131")
const PAPER := Color("#f6f2ea")
const TABS := [
	{"id": "mart", "label": "먹이 마트", "chips": [["bait", "먹이"], ["power", "던지기 강화"]]},
	{"id": "helper", "label": "도우미", "chips": [["rat", "먹이 던지는 쥐"], ["cat", "동전 줍는 고양이"]]},
	{"id": "gear", "label": "장비·스킨", "chips": [["hat", "모자"], ["top", "옷"], ["bag", "가방"], ["acc", "소지품"], ["skin", "스킨"]]},
	{"id": "book", "label": "도감·동네", "chips": [["book", "수집 도감"], ["comm", "동네생활"]]},
]
## 사진이 어울리는 동네생활 글
const COMM_PHOTOS := {"chat_01": "ui_comm_photo_01_plaza", "chat_09": "ui_comm_photo_02_rooftop"}
const HOLD := .42                 # 이만큼 누르고 있으면 연달아 산다

var status_draw: Callable
var tab := "mart"
var chip := {"mart": "bait", "helper": "rat", "gear": "hat", "book": "book"}
var nav := {}                     # 탭 → Button
var chips := {}                   # 칩 → Button
var cards := {}                   # 카드 id → {root, name, text, button, badge, refresh}
var _balance: Label
var _note: Label
var _note_left := 0.0
var _chip_row: HBoxContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _held: Callable
var _held_for := 0.0
var _held_steps := 0
var _seen := {}                   # 도감에서 본 동물
var _dirty := true

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	col.add_theme_constant_override("separation",0)
	add_child(col)

	var bar := Control.new()
	bar.custom_minimum_size.y = 32
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void:
		bar.draw_string(FontScope.PHONE_BOLD,Vector2(26,22),Time.get_time_string_from_system().left(5),HORIZONTAL_ALIGNMENT_LEFT,-1,13,INK)
		if status_draw.is_valid():
			bar.draw_set_transform(Vector2(0,7))
			status_draw.call(bar))
	col.add_child(bar)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation",8)
	head.custom_minimum_size.y = 46
	head.add_child(UISkin.image("ui_ico_gugubank",Vector2(28,28)))
	_balance = _text("₩0",21,INK,true)
	_balance.size_flags_horizontal = SIZE_EXPAND_FILL
	_balance.clip_text = true
	head.add_child(_balance)
	_note = _text("",13,GREEN,true)
	head.add_child(_note)
	col.add_child(_pad(head,16,2,16,4))

	_chip_row = HBoxContainer.new()
	_chip_row.add_theme_constant_override("separation",6)
	col.add_child(_pad(_chip_row,14,2,10,9))
	col.add_child(_line())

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

	col.add_child(_line())
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 68
	row.add_theme_constant_override("separation",0)
	col.add_child(row)
	for t: Dictionary in TABS:
		row.add_child(_nav_button(t))
	FontScope.phone(self)
	GameState.state_changed.connect(_mark)
	GameState.stock_changed.connect(_mark)
	GameState.money_changed.connect(_on_money)
	visibility_changed.connect(func() -> void:
		_held = Callable()
		_dirty = true)

func _mark() -> void:
	_dirty = true

## 주머니에서 꺼낼 때마다 부른다. 마지막에 보던 탭을 그대로 연다.
func opened() -> void:
	_note_left = 0.
	_note.text = ""
	show_tab(tab,chip[tab],false)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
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

func show_tab(id: String, which := "", click := true) -> void:
	if click:
		Sfx.play_ui_click()
	tab = id
	if which!="":
		chip[id] = which
	for c in _chip_row.get_children():
		_chip_row.remove_child(c)
		c.queue_free()
	chips.clear()
	for c: Array in _tab(id).chips:
		if c[0]=="skin" and not _any_skin():
			continue
		var b := Button.new()
		b.text = c[1]
		b.custom_minimum_size.y = 31
		b.pressed.connect(show_tab.bind(id,c[0]))
		chips[c[0]] = b
		_chip_row.add_child(b)
	if not chips.has(chip[id]):
		chip[id] = _tab(id).chips[0][0]
	for c: String in chips:
		var on: bool = c==chip[id]
		_paint(chips[c],INK if on else SOFT,Color.WHITE if on else INK,15,13)
	_fill()
	_scroll.scroll_vertical = 0
	refresh()

func _any_skin() -> bool:
	return IncData.SKINS.any(func(s: Dictionary) -> bool: return GameState.skin_open(s.id))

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
	var icon := UISkin.image("ui_nav_%s_off"%t.id,Vector2(26,26))
	icon.name = "Icon"
	v.add_child(icon)
	var words := _text(t.label,11,SUB)
	words.name = "Label"
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(words)
	var dot := Control.new()
	dot.name = "Dot"
	dot.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	dot.position += Vector2(15,11)
	dot.mouse_filter = MOUSE_FILTER_IGNORE
	dot.draw.connect(func() -> void:
		dot.draw_circle(Vector2.ZERO,6.5,Color.WHITE,true,-1,true)
		dot.draw_circle(Vector2.ZERO,5.,RED,true,-1,true))
	b.add_child(dot)
	b.pressed.connect(show_tab.bind(t.id,""))
	nav[t.id] = b
	return b

## 새로 살 수 있는 것이 있으면 탭에 빨간 점을 찍는다.
static func news(id: String) -> bool:
	match id:
		"mart":
			return GameState.stock_total()==0 and GameState.money>=GameState.bait_price(IncData.START_BAIT)
		"helper":
			return IncData.HELPERS.any(func(h: Dictionary) -> bool:
				return GameState.helper_level(h.id)==0 and GameState.helper_open(h.id) and GameState.money>=GameState.helper_price(h.id))
		"gear":
			return IncData.EQUIPMENTS.any(func(e: Dictionary) -> bool:
				return not GameState.has_equip(e.id) and GameState.money>=int(e.price))
	return false

func _unseen() -> bool:
	return IncData.COLLECTORS.any(func(c: Dictionary) -> bool: return GameState.has_collector(c.id) and not _seen.has(c.id))

func refresh() -> void:
	if not is_inside_tree():
		return
	_balance.text = IncData.fmt_won(GameState.money) if GameState.money<100_000_000_000 else IncData.fmt_won_short(GameState.money)
	for id: String in nav:
		var on := id==tab
		(nav[id].find_child("Icon",true,false) as TextureRect).texture = UISkin.tex("ui_nav_%s_%s"%[id,"on" if on else "off"])
		(nav[id].find_child("Label",true,false) as Label).add_theme_color_override("font_color",INK if on else SUB)
		nav[id].get_node("Dot").visible = not on and (_unseen() if id=="book" else news(id))
	if _key()!=_filled:
		_fill()
	for id: String in cards:
		cards[id].refresh.call(cards[id])

## 목록에 들어갈 카드가 바뀌었는지 (새 먹이가 열렸거나 스킨을 얻었을 때)
var _filled := ""
func _key() -> String:
	return "%s:%s:%d:%d"%[tab,chip[tab],GameState.stage,GameState.collectors.size()]

func _fill() -> void:
	_filled = _key()
	_held = Callable()
	cards.clear()
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	match chip[tab]:
		"bait": _fill_baits()
		"power": _fill_power()
		"rat", "cat": _fill_helpers(chip[tab])
		"hat", "top", "bag", "acc": _fill_gear(chip[tab])
		"skin": _fill_skins()
		"book": _fill_book()
		"comm": _fill_comm()

## ---------------------------------------------------------------------------
## 카드
## ---------------------------------------------------------------------------
## 사진 / 이름 + 한 줄 / 값 단추. refresh(card)가 글과 단추를 새로 맞춘다.
func _card(id: String, art: Texture2D, title: String, refresh_card: Callable, act: Callable, repeat := false) -> Dictionary:
	var box := MarginContainer.new()
	box.name = "Card_"+id
	box.mouse_filter = MOUSE_FILTER_PASS
	for side in ["left","right"]:
		box.add_theme_constant_override("margin_"+side,14)
	for side in ["top","bottom"]:
		box.add_theme_constant_override("margin_"+side,10)
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation",11)
	box.add_child(row)
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(62,62)
	frame.size_flags_vertical = SIZE_SHRINK_CENTER
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel",UISkin.flat(PAPER,12,0))
	row.add_child(frame)
	var picture := TextureRect.new()
	picture.texture = art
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
	var name_label := _text(title,16,INK,true)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(name_label)
	var line := _text("",13,SUB)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(line)
	var button := Button.new()
	button.custom_minimum_size = Vector2(88,40)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	row.add_child(button)
	var card := {"id":id,"root":box,"photo":picture,"badge":badge,"name":name_label,"text":line,"words":words,"button":button,"refresh":refresh_card,"look":""}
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
	cards[id] = card
	_list.add_child(box)
	_list.add_child(_line())
	return card

func _pop(card: Dictionary) -> void:
	Sfx.play_bank_ding()
	var picture: TextureRect = card.photo
	picture.pivot_offset = picture.size*.5
	var tween := picture.create_tween()
	picture.scale = Vector2.ONE*1.16
	tween.tween_property(picture,"scale",Vector2.ONE,.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_dirty = true

## 단추 모양: "buy" 살 수 있음, "poor" 돈이 모자람, "done" 다 삼, "lock" 아직
func _face(card: Dictionary, look: String, words: String) -> void:
	var b: Button = card.button
	b.text = words
	b.disabled = look!="buy" and look!="on"
	if card.look==look:
		return
	card.look = look
	var bg: Color = {"buy":ORANGE,"poor":SOFT,"done":Color("#e7f8ee"),"lock":SOFT,"on":INK}[look]
	var fg: Color = {"buy":Color.WHITE,"poor":Color("#a4a9b1"),"done":GREEN,"lock":Color("#a4a9b1"),"on":Color.WHITE}[look]
	_paint(b,bg,fg,11,15,look!="lock")

func _badge(card: Dictionary, words: String) -> void:
	var l: Label = card.badge
	l.visible = words!=""
	if l.text!=words:
		l.text = words
		l.reset_size()
	l.position = Vector2(62.-l.size.x+5.,62.-l.size.y+5.)

func _price(card: Dictionary, price: int) -> void:
	_face(card,"buy" if GameState.money>=price else "poor",IncData.fmt_won_short(price))

func _lock(card: Dictionary, stage: int) -> void:
	card.photo.modulate = Color(0,0,0,.38)
	card.name.text = "아직 비밀"
	card.name.add_theme_color_override("font_color",SUB)
	card.text.text = UISkin.keep("새 %s마리가 모이면 열려요"%IncData.fmt_num(IncData.MILESTONES[stage-1].at))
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
		_card(bait.id,ModelPhoto.bait(bait.id),bait.name,func(card: Dictionary) -> void:
			var n := GameState.stock_of(bait.id)
			card.text.text = UISkin.keep("%s\n%d번 던져요"%[_who(bait),GameState.bait_clicks(bait.id)])
			_badge(card,IncData.comma(n) if n>0 else "")
			_price(card,GameState.bait_price(bait.id)),
			func(n: int) -> bool: return GameState.buy_bait(bait.id,n),true)
	for bait in locked:
		_card(bait.id,ModelPhoto.bait(bait.id),bait.name,_lock.bind(int(bait.stage)),func(_n: int) -> bool: return false)

## "비둘기·참새 +15마리"
static func _who(bait: Dictionary) -> String:
	var birds := float(bait.birds)*GameState.bird_mult()*(1.+.25*GameState.upgrade_level("handful"))
	return "%s +%s마리"%[IncData.main_birds(bait),IncData.fmt_num(birds)]

func _fill_power() -> void:
	for up in IncData.UPGRADES:
		_card(up.id,_glyph(up.id),up.name,func(card: Dictionary) -> void:
			var level := GameState.upgrade_level(up.id)
			card.text.text = UISkin.keep(up.text)
			_badge(card,"%d단계"%level if level>0 else "")
			if GameState.upgrade_maxed(up.id):
				_face(card,"done","완성")
			else:
				_price(card,GameState.upgrade_price(up.id)),
			func(_n: int) -> bool: return GameState.buy_upgrade(up.id),true)

## ---------------------------------------------------------------------------
## 2. 도우미
## ---------------------------------------------------------------------------
func _fill_helpers(kind: String) -> void:
	var hidden := 0
	for helper in IncData.HELPERS:
		if helper.kind!=kind:
			continue
		var art := ModelPhoto.creature(helper.id)
		if not GameState.helper_open(helper.id):
			hidden += 1
			if hidden<=1:
				_card(helper.id,art,helper.name,_lock.bind(int(helper.stage)),func(_n: int) -> bool: return false)
			continue
		_card(helper.id,art,helper.name,func(card: Dictionary) -> void:
			var level := GameState.helper_level(helper.id)
			card.text.text = UISkin.keep(helper.job if level==0 or kind=="cat" and helper.id!="cat_base" else _grow(helper.id,level))
			_badge(card,"%d단계"%level if level>0 else "")
			card.photo.modulate = Color.WHITE if level>0 else Color(1,1,1,.8)
			_price(card,GameState.helper_price(helper.id)),
			func(_n: int) -> bool: return GameState.buy_helper(helper.id),true)

static func _grow(id: String, level: int) -> String:
	if id=="cat_base":
		return "단계가 오르면 더 빨리 주워 와요"
	var now := 1.+IncData.RAT_LEVEL*(level-1)
	return "부르는 새 %d%% → %d%%"%[roundi(now*100),roundi((now+IncData.RAT_LEVEL)*100)]

## ---------------------------------------------------------------------------
## 3. 장비 · 스킨
## ---------------------------------------------------------------------------
func _fill_gear(slot: String) -> void:
	for equip in IncData.EQUIPMENTS:
		if equip.slot!=slot:
			continue
		_card(equip.id,ModelPhoto.equip(equip.id),equip.name,func(card: Dictionary) -> void:
			card.text.text = UISkin.keep(equip.text)
			if GameState.has_equip(equip.id):
				_face(card,"done","착용 중")
			else:
				_price(card,int(equip.price)),
			func(_n: int) -> bool: return GameState.buy_equip(equip.id))

func _fill_skins() -> void:
	for skin in IncData.SKINS:
		if not GameState.skin_open(skin.id):
			continue
		_card(skin.id,ModelPhoto.creature("pigeon_santa"),skin.name,func(card: Dictionary) -> void:
			card.text.text = UISkin.keep(skin.text)
			_face(card,"on" if GameState.skin_on(skin.id) else "buy","벗기기" if GameState.skin_on(skin.id) else "씌우기"),
			func(_n: int) -> bool:
				GameState.set_skin(skin.id,not GameState.skin_on(skin.id))
				return true)

## ---------------------------------------------------------------------------
## 4. 수집 도감 · 동네생활
## ---------------------------------------------------------------------------
const COLLECTOR_MODEL := {"hen":"pigeon_hen","bushtit":"sparrow_bushtit","duck":"seagull_duck","owl":"sparrow_owl",
	"eagle":"crow_eagle","capybara":"rat_capybara","penguin":"seagull_penguin","lucky":"cat_lucky","santa":"pigeon_santa"}

func _fill_book() -> void:
	var found := GameState.collectors.size()
	var top := _text("%d / %d"%[found,IncData.COLLECTORS.size()],15,INK,true)
	var words := _text("모은 친구",15,INK)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	var head := HBoxContainer.new()
	head.mouse_filter = MOUSE_FILTER_PASS
	head.add_child(words)
	head.add_child(top)
	_list.add_child(_pad(head,16,10,16,8))
	_list.add_child(_line())
	for def in IncData.COLLECTORS:
		var card := _card(def.id,ModelPhoto.creature(COLLECTOR_MODEL[def.id]),def.name,Callable(),func(_n: int) -> bool: return false)
		card.button.hide()
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(0,10)
		bar.mouse_filter = MOUSE_FILTER_IGNORE
		bar.draw.connect(func() -> void:
			var u := clampf(float(GameState.collector_progress(def.id))/float(def.need),0.,1.)
			var w := bar.size.x
			bar.draw_style_box(UISkin.flat(LINE,4,0),Rect2(0,2,w,8))
			if u>0.:
				bar.draw_style_box(UISkin.flat(ORANGE,4,0),Rect2(0,2,maxf(8.,w*u),8)))
		card.words.add_child(bar)
		card.refresh = func(c: Dictionary) -> void:
			var here := GameState.has_collector(def.id)
			c.photo.modulate = Color.WHITE if here else Color(.05,.05,.08,.42)
			c.name.text = def.name if here else "???"
			c.name.add_theme_color_override("font_color",INK if here else SUB)
			c.text.text = UISkin.keep(def.bonus if here else "아직 소문만 돌아요" if def.get("hidden",false) else def.hint)
			c.text.add_theme_color_override("font_color",GREEN if here else SUB)
			bar.visible = not here and not def.get("hidden",false)
			bar.queue_redraw()
			if here:
				_seen[def.id] = true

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
		_list.add_child(_pad(v,16,13,16,12))
		_list.add_child(_line())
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

## 던지기 강화 그림: 자석 · 움켜쥔 손 · 반짝 동전 · 번개
static func _glyph(id: String) -> Texture2D:
	return UISkin.tex("ui_power_"+id)
