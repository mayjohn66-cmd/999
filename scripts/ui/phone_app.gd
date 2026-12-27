extends Control
class_name GuguMarket
## 구구마켓 (v5.8 · ADR-046 ~ 049). 탭 다섯: 먹이 마트 / 장비 거래 / 구구도감 / 동네생활 / 내 스펙.
## 카드 한 장에는 이름, 효과 한 줄, 값만 적는다. 값 단추를 누르고 있으면 계속 산다.
## 구구도감은 그림 칸을 눌러 본다. 아직 오지 않은 친구는 그림자와 ???로 두고, 오는 조건과 얼마나 찼는지를 보여 준다.
## 일하는 동료 넷은 도감의 자기 카드에서 키운다. 장비 거래에는 손 도구 여덟과 자동 살포기 넷이 있다.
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
	{"id": "mart", "label": "먹이 마트", "icon": "mart", "chips": [["food", "먹이"]]},
	{"id": "home", "label": "장비 거래", "icon": "gear", "chips": [["hand", "손 도구"], ["auto", "자동 살포기"]]},
	{"id": "dex", "label": "구구도감", "icon": "book", "chips": [["friend", "동물 친구"], ["color", "비둘기 종류"], ["skin", "스킨"]]},
	{"id": "comm", "label": "동네생활", "icon": "comm", "chips": [["feed", "동네생활"]]},
	{"id": "upgrade", "label": "내 스펙", "icon": "my", "chips": [["stat", "스텟"], ["bait", "먹이"], ["whistle", "휘파람"]]},
]
## 내 스펙 카드에 적는 말: 무엇이 오르는지, 값을 읽는 법
const SPEC := {
	"player_move_speed": ["걷는 속도", "초속 %sm"],
	"coin_pickup_radius": ["동전을 줍는 거리", "%sm"],
	"rummage_coin_mult": ["뒤져서 나오는 동전", "%s배"],
	"rummage_cooldown_mult": ["뒤진 곳이 다시 차는 시간", "%s초"],
	"extra_throw_pieces": ["던질 때 더 날아가는 먹이", "+%s조각"],
	"throw_cooldown_mult": ["먹이를 던지는 속도", "%s배"],
	"pigeons_per_piece_bonus": ["던질 때 더 오는 비둘기", "+%s마리"],
	"bait_stack_bonus": ["먹이를 사면 얹어 주는 덤", "%s개"],
	"whistle_radius": ["휘파람이 들리는 거리", "%sm"],
	"whistle_fever_mult": ["휘파람 불면 오는 비둘기", "%s배"],
	"whistle_fever_duration": ["휘파람 효과가 가는 시간", "%s초"],
	"whistle_coin_mult": ["휘파람 부는 동안 동전", "%s배"],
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
var _balance: Label
var _note: Label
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

	_about = _pad(_build_about(),14,11,14,11)
	_about.hide()
	col.add_child(_about)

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
	if id!=tab and id=="dex" and not _unseen(chip.dex):
		for worker in IncData.WORKERS:
			if can_grow(worker.id):
				pick.friend = worker.id
				break
	tab = id
	for c in _chip_row.get_children():
		_chip_row.remove_child(c)
		c.queue_free()
	chips.clear()
	for c: Array in _tab(id).chips:
		var b := Button.new()
		b.text = c[1]
		b.custom_minimum_size.y = 31
		b.pressed.connect(show_tab.bind(id,c[0]))
		chips[c[0]] = b
		_dot(b,PRESET_TOP_RIGHT,Vector2(-4,3))
		_chip_row.add_child(b)
	_chip_row.get_parent().visible = chips.size()>1
	for c: String in chips:
		var on: bool = c==chip[id]
		_paint(chips[c],INK if on else SOFT,Color.WHITE if on else INK,15,13)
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
			return GameState.stock_total()==0 and GameState.money>=GameState.bait_price(IncData.START_BAIT)
		"home":
			return which!="auto" and IncData.tools().any(func(t: Dictionary) -> bool:
					return not GameState.has_tool(t.id) and GameState.money>=t.price) \
				or which!="hand" and IncData.dispensers().any(func(d: Dictionary) -> bool:
					return not GameState.dispenser_maxed(d.id) and GameState.money>=GameState.dispenser_price(d.id))
		"dex":
			return _unseen(which) or which in ["","friend"] and IncData.WORKERS.any(func(w: Dictionary) -> bool: return can_grow(w.id))
		"upgrade":
			return IncData.upgrades().any(func(u: Dictionary) -> bool:
				return which in ["",u.group] and not GameState.upgrade_maxed(u.id) and GameState.money>=GameState.upgrade_price(u.id))
	return false

## 지금 돈으로 키울 수 있는 일꾼인지
static func can_grow(id: String) -> bool:
	return GameState.worker_level(id)>0 and not GameState.worker_maxed(id) and GameState.money>=GameState.worker_price(id)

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
	_balance.text = IncData.fmt_won(GameState.money) if GameState.money<100_000_000_000 else IncData.fmt_won_short(GameState.money)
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
	if tab=="dex":
		chips.friend.text = "동물 친구 %d/%d"%[GameState.companions.size(),IncData.companions().size()]
		chips.color.text = "비둘기 종류 %d/%d"%[IncData.top_tier(GameState.pigeons)+1,IncData.tiers().size()]
		_show_about()

## 목록에 들어갈 카드가 바뀌었는지 (새 먹이가 열렸을 때)
var _filled := ""
func _key() -> String:
	return "%s:%s:%d"%[tab,chip[tab],GameState.stage]

func _fill() -> void:
	_filled = _key()
	_held = Callable()
	cards.clear()
	cells.clear()
	_about.visible = tab=="dex" and chip.dex!="skin"
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	match tab:
		"mart": _fill_baits()
		"home" when chip.home=="hand": _fill_tools()
		"home": _fill_dispensers()
		"dex" when chip.dex=="skin": _fill_skins()
		"dex": _fill_book(chip.dex)
		"comm": _fill_comm()
		"upgrade": _fill_spec(chip.upgrade)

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
	_wire(card,act,repeat)
	cards[id] = card
	_list.add_child(box)
	_list.add_child(_line())
	return card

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
	l.position = Vector2.ONE*(float(card.get("frame",62.))+5.)-l.size

func _price(card: Dictionary, price: int) -> void:
	_face(card,"buy" if GameState.money>=price else "poor",IncData.fmt_won_short(price))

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
		_card(bait.id,ModelPhoto.bait(bait.id),bait.name,func(card: Dictionary) -> void:
			var n := GameState.stock_of(bait.id)
			card.text.text = UISkin.keep("%s\n%d번 던져요"%[_who(bait),GameState.bait_clicks(bait.id)])
			_badge(card,IncData.comma(n) if n>0 else "")
			_price(card,GameState.bait_price(bait.id)),
			func(n: int) -> bool: return GameState.buy_bait(bait.id,n),true)
	for bait in locked:
		_card(bait.id,ModelPhoto.bait(bait.id),bait.name,_lock.bind(int(bait.stage)),func(_n: int) -> bool: return false)

## 한 번 던지면 오는 비둘기. 잠깐 켜지는 피버는 빼고 적는다.
static func _who(bait: Dictionary) -> String:
	return "비둘기 +%s"%IncData.fmt_birds(int(GameState.birds_for(bait,1.,GameState.hand_power())/GameState.fever_mult()))

## 3.0 → "3", 2.22 → "2.2"
static func _short(v: float) -> String:
	return ("%.1f"%v).trim_suffix(".0")

## 1.15 → "1.15", 1.60 → "1.6"
static func _ratio(v: float) -> String:
	return ("%.2f"%v).rstrip("0").trim_suffix(".")

## ---------------------------------------------------------------------------
## 2. 장비 거래
## ---------------------------------------------------------------------------
## 손 도구 여덟은 사면 바로 손에 든다. 예전 도구도 언제든 다시 들 수 있다.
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

## 맨손과 견주어 적는다: "비둘기 4.5배\n1.6배 빨리 던져요"
static func tool_words(tool: Dictionary) -> String:
	if tool.id==IncData.START_TOOL:
		return "처음부터 쓰던 손이에요"
	return "한 번에 비둘기 %s배\n%s배 빨리 던져요"%[_short(tool.birds),_ratio(tool.rate)]

## 자동 살포기 넷은 사면 광장에 놓이고, 그다음부터는 한 단계씩 키운다.
func _fill_dispensers() -> void:
	for machine in IncData.dispensers():
		var card := _card(machine.id,ModelPhoto.gear(machine.id),machine.name,_show_dispenser.bind(machine),
			func(_n: int) -> bool: return GameState.buy_dispenser(machine.id),true)
		_add_steps(card)

func _show_dispenser(card: Dictionary, machine: Dictionary) -> void:
	var level := GameState.dispenser_level(machine.id)
	card.text.text = UISkin.keep(("%s초마다 오는 비둘기" if level>0 else "광장에 놓으면 %s초마다 오는 비둘기")%_short(machine.every))
	card.now.text = "+"+_dispenser_birds(machine.id,maxi(level,1))
	card.next.visible = level>0 and not GameState.dispenser_maxed(machine.id)
	if card.next.visible:
		card.now.text = card.now.text.trim_suffix("마리").strip_edges()
		card.next.text = "→ +"+_dispenser_birds(machine.id,level+1)
	_badge(card,"%d단계"%level if level>0 else "")
	if GameState.dispenser_maxed(machine.id):
		_face(card,"done","완성")
	else:
		_price(card,GameState.dispenser_price(machine.id))

## 살포기가 한 번 뿌리면 오는 비둘기. 잠깐 켜지는 피버는 빼고 적는다.
static func _dispenser_birds(id: String, level: int) -> String:
	var ctx := GameState.dispenser_throw(id,level)
	return IncData.fmt_birds(int(maxf(1.,GameState.birds_for(ctx.bait_def,ctx.share,ctx.power)/GameState.fever_mult())))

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
	if which=="friend":
		var workers: Array = IncData.WORKERS.map(func(row: Dictionary) -> String: return row.id)
		_heading("일하는 동료","눌러서 키워요")
		_grid(which,workers)
		_heading("광장 친구")
		_grid(which,ids.filter(func(id: String) -> bool: return not id in workers))
	else:
		_grid(which,ids)
	# 새로 온 친구 → 보던 칸 → 곧 올 친구 차례로 펼쳐 둔다
	var fresh := _fresh.keys().filter(func(id: String) -> bool: return id in ids and _entry(which,id).here)
	if not fresh.is_empty() and not _fresh.has(pick[which]):
		pick[which] = fresh[-1]
	elif not pick[which] in ids:
		pick[which] = _nearest(which,ids)

func _heading(words: String, more := "") -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",7)
	row.add_child(_text(words,14,INK,true))
	row.add_child(_text(more,12,SUB))
	_list.add_child(_pad(row,14,12,14,0))

func _grid(which: String, ids: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = 4 if which=="friend" else 3
	grid.mouse_filter = MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",7)
	_list.add_child(_pad(grid,12,9 if which=="friend" else 12,12,4 if which=="friend" else 14))
	for id: String in ids:
		var b := Button.new()
		b.custom_minimum_size = Vector2(76,92) if which=="friend" else Vector2(104,112)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.mouse_filter = MOUSE_FILTER_PASS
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

## 도감 칸의 너비를 넘지 않는 가장 큰 글씨
static func _fit(words: String, wide: float) -> int:
	var px := 12
	while px>9 and FontScope.PHONE_BOLD.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>wide:
		px -= 1
	return px

func _draw_cell(b: Button, which: String, id: String, photo: Texture2D) -> void:
	var row := _entry(which,id)
	var box := UISkin.flat(PAPER if row.here else SOFT,12,0)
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
	elif can_grow(id):
		# 지금 키울 수 있는 일꾼: 위로 향한 화살표
		var at := Vector2(b.size.x-12.,12.)
		b.draw_circle(at,9.,Color.WHITE,true,-1,true)
		b.draw_circle(at,7.6,ORANGE,true,-1,true)
		b.draw_polyline([at+Vector2(-3.4,1.6),at+Vector2(0,-2.),at+Vector2(3.4,1.6)],Color.WHITE,2.2,true)
	if GameState.worker_level(id)>0:
		var level := "%d단계"%GameState.worker_level(id)
		var wide := FontScope.PHONE_BOLD.get_string_size(level,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x+9.
		b.draw_style_box(UISkin.flat(INK,7,0),Rect2(5,5,wide,15))
		b.draw_string(FontScope.PHONE_BOLD,Vector2(5,16),level,HORIZONTAL_ALIGNMENT_CENTER,wide,10,Color.WHITE)

static func _draw_bar(on: CanvasItem, at: Rect2, part: float, back := LINE) -> void:
	on.draw_style_box(UISkin.flat(back,int(at.size.y*.5),0),at)
	if part>0.:
		on.draw_style_box(UISkin.flat(ORANGE,int(at.size.y*.5),0),Rect2(at.position,Vector2(maxf(at.size.y,at.size.x*part),at.size.y)))

func _bar(part: Callable) -> Control:
	var bar := Control.new()
	bar.custom_minimum_size.y = 10
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void: _draw_bar(bar,Rect2(0,2,bar.size.x,8),part.call()))
	return bar

## 도감 위쪽에 붙어 있는 설명: 큰 사진, 이름, 좋은 점(또는 오는 조건), 한마디(또는 얼마나 찼는지).
## 와 있는 일꾼이면 한마디 대신 키우기 단추가 놓인다.
func _build_about() -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 96
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",13)
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(88,88)
	frame.size_flags_vertical = SIZE_SHRINK_CENTER
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel",UISkin.flat(PAPER,14,0))
	row.add_child(frame)
	var photo := TextureRect.new()
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,4)
	photo.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(photo)
	var badge := _text("",12,Color.WHITE,true)
	badge.add_theme_stylebox_override("normal",UISkin.flat(INK,8,5))
	badge.hide()
	frame.add_child(badge)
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
	var button := Button.new()
	button.custom_minimum_size.y = 38
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	words.add_child(button)
	_about_card = {"photo":photo,"badge":badge,"frame":88.,"name":title,"line":line,"tail":tail,"bar":bar,"part":0.,"button":button,"look":""}
	_wire(_about_card,func(_n: int) -> bool: return GameState.grow_worker(pick.friend),true)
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
	var works: bool = chip.dex=="friend" and GameState.worker_level(id)>0
	_about_card.tail.visible = not works
	_about_card.button.visible = works
	_badge(_about_card,"%d단계"%GameState.worker_level(id) if works else "")
	if works:
		_show_work(id)
	for cell: Button in cells.values():
		cell.queue_redraw()

## 일꾼의 카드: 지금 하는 일과, 다음 단계의 값
func _show_work(id: String) -> void:
	var ctx := GameState.worker_throw(id)
	if not ctx.is_empty():
		var birds := maxf(1.,GameState.birds_for(ctx.bait_def,ctx.share,ctx.power)/GameState.fever_mult())
		_about_card.line.text = UISkin.keep("%s초마다 비둘기 +%s"%[_short(GameState.worker_interval(id)),IncData.fmt_birds(int(birds))])
	if GameState.worker_maxed(id):
		_face(_about_card,"done","다 컸어요")
		return
	var words := "%d%% %s"%[roundi((IncData.THROW_LEVEL if not ctx.is_empty() else IncData.FETCH_LEVEL)*100),"더 데려오게" if not ctx.is_empty() else "더 빠르게"]
	var price := GameState.worker_price(id)
	_face(_about_card,"buy" if GameState.money>=price else "poor","%s  %s"%[words,IncData.fmt_won_short(price)])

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
## 5. 내 스펙: 갈래마다 능력 넷. 무엇이 오르는지, 지금 → 다음, 값. 칸이 다 차면 끝이다.
## ---------------------------------------------------------------------------
func _fill_spec(group: String) -> void:
	for up in IncData.upgrades():
		if up.group!=group:
			continue
		var card := _card(up.id,UISkin.tex("ui_spec_"+up.stat),up.name,_show_spec.bind(up),
			func(_n: int) -> bool: return GameState.buy_upgrade(up.id),true)
		_add_steps(card)
		var pips := Control.new()
		pips.custom_minimum_size.y = 7
		pips.mouse_filter = MOUSE_FILTER_IGNORE
		pips.draw.connect(_draw_pips.bind(pips,up))
		card.words.add_child(pips)
		card.pips = pips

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
	card.text.text = UISkin.keep(SPEC[up.stat][0])
	card.now.text = spec_value(up.stat,level)
	card.next.visible = level<up.max
	card.next.text = "→ "+spec_value(up.stat,level+1).trim_prefix("초속 ")
	card.pips.queue_redraw()
	if level>=up.max:
		_face(card,"done","완성")
	else:
		_price(card,GameState.upgrade_price(up.id))

## 이 단계일 때의 능력을 읽기 좋게: "초속 4.7m", "+3조각", "1.25배"
static func spec_value(stat: String, level: int) -> String:
	var v := GameState.ability(stat,level)
	match stat:
		"throw_cooldown_mult":
			v = 1./v                              # 걸리는 시간이 줄어든 만큼 빨라진다
	return SPEC[stat][1]%_ratio(v)

## 단계만큼 칸이 찬다
func _draw_pips(on: Control, up: Dictionary) -> void:
	var n: int = up.max
	var w := (on.size.x-3.*(n-1))/n
	for i in n:
		on.draw_style_box(UISkin.flat(ORANGE if i<GameState.upgrade_level(up.id) else Color("#dfe2e7"),2,0),Rect2(i*(w+3.),2.,w,5.))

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
