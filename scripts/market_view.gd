extends Panel

# Coordinates are in the phone's fixed 350 x 626 SubViewport.
const UISkin = preload("res://scripts/ui_skin.gd")
const Art = preload("res://scripts/market_art.gd")
const INK = UISkin.INK
const ORANGE = UISkin.ORANGE
const LINE = Color("#e1e5ea")
const GREY = Color("#596779")
const PAPER = Color("#f6f8fa")
const PEACH = Color("#fff0df")
const RED = Color("#c62735")
const GREEN = Color("#087955")
const CENTER = HORIZONTAL_ALIGNMENT_CENTER
const RIGHT = HORIZONTAL_ALIGNMENT_RIGHT
const SHEET_TOP = 94

var first_open := true
var status: Control
var reroll: Button
var buy_tab: Button
var sell_tab: Button
var done: Button
var feed: Control
var selling := false
var overlay: ColorRect
var sheet: Panel
var confirm: Button
var quantity: LineEdit
var slider: HSlider
var proceeds: Label
var departures: Label
var army: Label
var animal_id := ""
var selected := 1
var sale_scroll := 0
var dragging := false
var listings := {}
var stock_revision := -1

func _place(parent: Control, node: Control, rect: Rect2) -> void:
	parent.add_child(node)
	node.size = rect.size
	node.position = rect.position

func _panel(parent: Control, rect: Rect2, bg: Color, edge := LINE, radius := 10, weight := 1) -> Panel:
	var box := Panel.new()
	box.add_theme_stylebox_override("panel",UISkin.box(bg,radius,0,0,edge,weight))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent,box,rect)
	return box

func _text(parent: Control, rect: Rect2, value: String, px := 14, ink := INK, align := HORIZONTAL_ALIGNMENT_LEFT, wrap := false) -> Label:
	var label := Label.new()
	value = UISkin.plain(value)
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = align
	label.add_theme_font_override("font",UISkin.BODY)
	label.clip_text = true
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		while px > 10 and UISkin.BODY.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > rect.size.x:
			px -= 1
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",ink)
	_place(parent,label,rect)
	return label

func _chip(parent: Control, rect: Rect2, value: String, color := PEACH, ink := INK, px := 12) -> Label:
	var chip := _panel(parent,rect,color,color,6,0)
	return _text(chip,Rect2(2,0,rect.size.x-4,rect.size.y),value,px,ink,CENTER)

func _button(parent: Control, rect: Rect2, value: String, action: Callable, kind := "primary", px := 14) -> Button:
	var b := Button.new()
	b.text = value
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",UISkin.BODY)
	b.add_theme_font_size_override("font_size",px)
	_style(b,kind)
	b.pressed.connect(action)
	_place(parent,b,rect)
	return b

func _style(b: Button, kind: String) -> void:
	var bg: Color = {"flat":Color.TRANSPARENT,"active":Color.WHITE,"quiet":PAPER,"light":Color.WHITE,"danger":RED,"warn":Color("#fff0f0")}.get(kind,ORANGE)
	var fg: Color = {"flat":GREY,"active":INK,"quiet":INK,"light":Color("#b34100"),"warn":RED}.get(kind,Color.WHITE)
	var border: Color = {"light":ORANGE,"warn":RED,"quiet":LINE}.get(kind,INK)
	var flat := kind in ["flat","active"]
	for mode: String in ["normal","hover","pressed","disabled"]:
		var fill := bg
		if mode == "disabled":
			fill = Color("#edf0f3") if not flat else Color.TRANSPARENT
		elif mode != "normal":
			fill = Color("#ff821c18") if flat else bg.darkened(.06 if mode=="hover" else .16)
		var style := UISkin.box(fill,0 if flat else 9,0,0,LINE if mode=="disabled" else border,0 if flat else 2)
		if kind == "active":
			style.border_color = ORANGE
			style.border_width_bottom = 3
		b.add_theme_stylebox_override(mode,style)
		b.add_theme_color_override("font_color" if mode=="normal" else "font_"+mode+"_color",GREY if mode=="disabled" else fg)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_theme_stylebox_override("panel",UISkin.box(Color.WHITE,0,0,0,INK,0))
	status = _text(self,Rect2(18,12,312,20),"   19:42",14)
	_text(self,Rect2(16,36,180,32),"구구마켓",23)
	reroll = _button(self,Rect2(238,37,97,29),"",GameState.reroll_market,"quiet",13)
	buy_tab = _button(self,Rect2(13,72,162,36),"동네 장터",_tab.bind(false),"active",16)
	sell_tab = _button(self,Rect2(175,72,162,36),"동물 팔기",_tab.bind(true),"flat",16)
	feed = Control.new()
	_place(self,feed,Rect2(13,111,324,440))
	done = _button(self,Rect2(13,558,324,43),"",GameState.finish_phone_market,"primary",17)

func reset() -> void:
	close_sheet()
	first_open = true
	selling = false
	sale_scroll = 0
	listings.clear()

func _tab(sell: bool) -> void:
	selling = sell
	refresh()

func refresh() -> void:
	first_open = false
	var cost := GameState.get_market_reroll_cost()
	reroll.text = "↻ 갱신 무료" if cost==0 else "↻ 갱신 ₩1k"
	reroll.disabled = GameState.money < cost or GameState.market_exit_pending
	if stock_revision != GameState.market_rerolls_today:
		listings.clear()
		stock_revision = GameState.market_rerolls_today
	_style(buy_tab,"flat" if selling else "active")
	_style(sell_tab,"active" if selling else "flat")
	var deadline := GameState.day_in_cycle == 3
	done.text = "구포구청 시위 출격" if deadline else "302호 복도로 복귀 (택배 %d개)" % GameState.get_home_parcel_count()
	_style(done,"danger" if deadline else "primary")
	done.disabled = GameState.market_exit_pending
	for child in feed.get_children():
		if child is ScrollContainer:
			sale_scroll = child.scroll_vertical
		feed.remove_child(child)
		child.queue_free()
	if selling:
		_animals()
	else:
		_text(feed,Rect2(3,0,200,26),"중고 장비  ·  문 앞 직배송",14)
		_text(feed,Rect2(204,0,116,26),"상품을 눌러 상세 보기",12,Color("#b64800"),RIGHT)
		for i in GameState.market_equips.size():
			_listing(i,false,Rect2(0,27+68*i,324,65))
		_text(feed,Rect2(3,231,168,26),"동네 마트 먹이",14)
		_text(feed,Rect2(174,231,146,26),"■ = 가방 칸 수",12,GREY,RIGHT)
		for i in GameState.market_baits.size():
			_listing(i,true,Rect2(166*(i%2),258+92*floori(i/2.0),158,86))

func _meta(item: Dictionary) -> String:
	var id: String = item.id
	var seed_id := (id+"-%s" % GameState.total_day).hash()
	var area: String = ["모이동","구포동","은빛동"][seed_id%3]
	var seller: String = item.seller
	if seller.get_slice(" ",0).ends_with("동"):
		area = seller.get_slice(" ",0)
	return "%s · 끌올 %d분 전 · ♡ %d" % [area,1+seed_id%53,1+(seed_id>>8)%31]

func _art(parent: Control, rect: Rect2, item: Dictionary) -> void:
	var pic := TextureRect.new()
	pic.texture = Art.texture(item)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent,pic,rect)

func _thumbnail(parent: Control, item: Dictionary, animal := false) -> void:
	var box := _panel(parent,Rect2(7,9,44,44),PAPER if animal else PEACH,INK,9,2)
	_art(box,Rect2(3,0,38,32),item)
	var tag: String = IncData.TIER_NAMES[item.tier] if animal else IncData.SLOT_NAMES[item.slot].get_slice(" ",1)
	_chip(box,Rect2(2,29,40,16),tag,IncData.TIER_COLORS[item.tier] if animal else INK,INK if animal else Color.WHITE,11)

func _listing(i: int, food: bool, rect: Rect2) -> void:
	var stock := GameState.market_baits if food else GameState.market_equips
	var key := ("food" if food else "gear")+str(i)
	var sold := stock[i].is_empty()
	if not sold:
		listings[key] = stock[i]
	var card := _panel(feed,rect,PAPER if food or sold else Color.WHITE)
	card.name = key
	if not listings.has(key):
		_text(card,Rect2(Vector2.ZERO,rect.size),"완료" if food else "거래완료",15,GREY,CENTER)
		return
	var item := IncData.get_bait(listings[key]) if food else IncData.get_equip(listings[key])
	var price := IncData.fmt_target(item.price)+"원"
	if food:
		_art(card,Rect2(5,3,78,31),item)
		for j in 3:
			_panel(card,Rect2(112+13*j,12,10,10),ORANGE if j<item.size else LINE,INK if j<item.size else LINE,3,1)
		_text(card,Rect2(10,33,138,21),item.name,15)
		_text(card,Rect2(10,54,88,26),price,14)
	else:
		_thumbnail(card,item)
		var name_w := minf(118,ceilf(UISkin.BODY.get_string_size(item.name,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)+3)
		_text(card,Rect2(59,3,name_w,22),item.name,15)
		_chip(card,Rect2(62+name_w,6,minf(194-name_w,UISkin.BODY.get_string_size(item.short_tag,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+9),17),item.short_tag,PEACH,Color("#aa4200"))
		_text(card,Rect2(59,24,199,17),_meta(item),12,GREY)
		_text(card,Rect2(59,40,193,22),price,16)
	if sold:
		card.modulate = Color("#b5b8bf")
		_text(card,Rect2(99,54,54,24) if food else Rect2(252,17,68,31),"완료" if food else "거래완료",14,GREY,CENTER)
		return
	_button(card,Rect2(Vector2.ZERO,rect.size),"",_detail.bind(item,i,food),"flat").name = "Details"
	var quick := _button(card,Rect2(100,53,51,26) if food else Rect2(262,16,54,33),"담기" if food else "구매",_order.bind(item,i,food),"light" if food else "primary")
	quick.name = "Quick"
	quick.disabled = GameState.money < item.price

func _order(item: Dictionary, i: int, food: bool) -> void:
	var stock := GameState.market_baits if food else GameState.market_equips
	if i >= stock.size() or stock[i] != item.id:
		return
	var ok := GameState.order_market_bait(i) if food else GameState.order_market_equip(i)
	if ok:
		close_sheet()

func _open(title: String) -> void:
	close_sheet()
	overlay = ColorRect.new()
	overlay.color = Color("#12172996")
	_place(self,overlay,Rect2(0,0,350,626))
	sheet = _panel(overlay,Rect2(0,626,350,535),Color.WHITE,INK,20,2)
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_text(sheet,Rect2(16,8,282,34),title,18)
	_button(sheet,Rect2(304,10,30,29),"×",close_sheet,"quiet",22).name = "Close"
	_panel(sheet,Rect2(1,47,348,1),LINE,LINE,0,0)
	sheet.create_tween().tween_property(sheet,"position:y",SHEET_TOP,.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func close_sheet() -> void:
	if not overlay:
		return
	get_viewport().gui_release_focus()
	overlay.hide()
	overlay.queue_free()
	overlay = null
	dragging = false
	quantity = null
	slider = null
	animal_id = ""

# The 3D phone projects mouse input, but keyboard focus lives in its SubViewport.
func handle_input(event: InputEvent, screen: Transform2D) -> bool:
	if not overlay:
		return false
	if event is InputEventMouseButton and event.pressed:
		var point: Vector2 = screen.affine_inverse()*event.position
		if event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and not sheet.get_rect().has_point(point)):
			close_sheet()
			return true
	if event is InputEventKey:
		if quantity and quantity.has_focus() and event.unicode >= 32 and not event.ctrl_pressed and not event.meta_pressed and (event.unicode < 48 or event.unicode > 57):
			return true
		if event.pressed and event.keycode == KEY_ESCAPE:
			close_sheet()
		else:
			get_viewport().push_input(event,true)
		return true
	return false

func _compare(item: Dictionary, food: bool) -> String:
	if food:
		var names := PackedStringArray()
		for species in IncData.FAMILY_META[item.family].creatures:
			names.append(IncData.get_creature(species+"_base").name)
		return "등장  %s\n창고에 %d개 보유" % [" · ".join(names), GameState.pantry_baits.count(item.id)]
	var gear := PackedStringArray()
	for slot in (["acc1","acc2"] if item.slot=="acc" else [item.slot]):
		var eid: String = GameState.equipped[slot]
		gear.append("비어 있음" if eid=="" else IncData.get_equip(eid).name)
	return "현재 착용  %s\n302호에서 택배를 열어 장착할 수 있어요." % " · ".join(gear)

func _detail(item: Dictionary, i: int, food: bool) -> void:
	_open("동네 마트 상품" if food else "구구마켓 판매글")
	var hero := _panel(sheet,Rect2(14,57,322,119),PEACH,INK,13,2)
	_art(hero,Rect2(62,13,198,97),item)
	var tag: String = "%s · %d칸" % [IncData.FAMILY_META[item.family].name,item.size] if food else IncData.SLOT_NAMES[item.slot]
	_chip(hero,Rect2(9,9,83 if food else 64,21),tag,INK,Color.WHITE)
	_chip(hero,Rect2(254,9,58,21),"마트 배송" if food else "상태 A급",UISkin.MINT)
	_chip(sheet,Rect2(16,188,33,33),item.seller.left(1),UISkin.BUTTER,INK,18)
	_text(sheet,Rect2(56,183,180,22),item.seller,16)
	_text(sheet,Rect2(56,204,192,19),_meta(item),12,GREY)
	_text(sheet,Rect2(246,184,85,22),"%.1f℃" % item.manner_temp,16,Color("#bc4800"),RIGHT)
	_panel(sheet,Rect2(264,210,66,5),LINE,LINE,3,0)
	_panel(sheet,Rect2(264,210,clampf(item.manner_temp/50.0,0,1)*66,5),ORANGE,ORANGE,3,0)
	_text(sheet,Rect2(17,228,312,30),item.name+"   ·   "+item.short_tag,19)
	var effect := _panel(sheet,Rect2(14,263,322,78),UISkin.CREAM,INK,10,2)
	_text(effect,Rect2(10,5,296,21),"먹이 효과" if food else "장비 효과",14,Color("#a04000"))
	_text(effect,Rect2(10,24,300,49),item.desc,14,INK,HORIZONTAL_ALIGNMENT_LEFT,true)
	_panel(sheet,Rect2(14,350,322,53),PAPER)
	_text(sheet,Rect2(24,352,302,49),_compare(item,food),14,GREY,HORIZONTAL_ALIGNMENT_LEFT,true)
	_text(sheet,Rect2(19,406,312,54),"“%s”" % item.market_flavor,14,INK,HORIZONTAL_ALIGNMENT_LEFT,true)
	_panel(sheet,Rect2(2,463,346,1),LINE,LINE,0,0)
	_text(sheet,Rect2(17,468,202,24),"판매가   "+IncData.fmt_target(item.price)+"원",19)
	_text(sheet,Rect2(40,491,187,19),"302호 문 앞 무료배송",13,GREEN)
	confirm = _button(sheet,Rect2(220,470,114,41),"담기" if food else "주문하기",_order.bind(item,i,food),"primary",16)
	if GameState.money < item.price:
		confirm.disabled = true
		confirm.text = "잔액 부족"

func _animals() -> void:
	var left := GameState.get_market_sales_left()
	var quota := _panel(feed,Rect2(0,5,324,38),UISkin.CREAM,INK,11,2)
	_text(quota,Rect2(10,0,70,38),"오늘 판매",15)
	for j in GameState.MARKET_SALES_PER_DAY:
		_panel(quota,Rect2(82+17*j,13,12,12),ORANGE if j<left else LINE,INK,6,2)
	_text(quota,Rect2(139,0,48,38),"%d/%d" % [left,GameState.MARKET_SALES_PER_DAY],15,RED)
	if GameState.has_equip("acc_phone"):
		_chip(quota,Rect2(210,8,103,22),"구구폰 +50%",Color("#d8fae9"),GREEN,13)
	else:
		_text(quota,Rect2(206,0,106,38),"남은 거래",13,GREY,RIGHT)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place(feed,scroll,Rect2(0,50,324,389))
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",6)
	scroll.add_child(list)
	for c in IncData.CREATURES:
		if GameState.army_counts.get(c.id,0)<1:
			continue
		var p := GameState.get_sell_preview(c.id,1)
		var row := _panel(list,Rect2(),Color("#fff7d9") if p.is_unique else Color.WHITE,ORANGE if p.is_unique else LINE)
		row.name = c.id
		row.custom_minimum_size.y = 63
		_thumbnail(row,c,true)
		_text(row,Rect2(58,5,101,24),c.name,15)
		_chip(row,Rect2(160,8,48,18),"×"+IncData.fmt_num(p.max),PAPER)
		if c.tier>0:
			_chip(row,Rect2(210,8,44,18),"오라소멸" if p.is_unique else "-%d%%" % roundi(100*GameState.SELL_DEPART_RATE[c.tier]),Color("#ffe6e6"),RED,11)
		_text(row,Rect2(58,30,80,24),IncData.fmt_target(p.unit_price)+"원",15)
		_text(row,Rect2(137,30,117,24),"이탈 없음" if p.departed==0 else "1마리 이탈 -"+IncData.fmt_num(p.departed),12,GREY)
		var action := _sell.bind(c)
		var body := _button(row,Rect2(0,0,256,63),"",action,"flat")
		var sell := _button(row,Rect2(257,15,47,33),"팔기",action,"warn" if p.is_unique else "primary")
		sell.name = "Sell"
		body.disabled = not p.can_sell
		sell.disabled = not p.can_sell
	if list.get_child_count()==0:
		list.add_child(_empty_notice())
	scroll.set_deferred("scroll_vertical",sale_scroll)

func _empty_notice() -> Label:
	var empty := Label.new()
	empty.text = "보유 중인 동물이 없습니다."
	empty.add_theme_font_override("font",UISkin.BODY)
	empty.add_theme_color_override("font_color",GREY)
	empty.horizontal_alignment = CENTER
	empty.custom_minimum_size.y = 120
	return empty

func _sell(c: Dictionary) -> void:
	var p := GameState.get_sell_preview(c.id,1)
	if not p.can_sell:
		return
	_open("판매 수량 조절   ·   남은 %d/%d건" % [GameState.get_market_sales_left(),GameState.MARKET_SALES_PER_DAY])
	animal_id = c.id
	var info := _panel(sheet,Rect2(14,59,322,74),Color("#fff4ee") if p.is_unique else PAPER,INK,12,2)
	_thumbnail(info,c,true)
	_text(info,Rect2(63,7,249,27),c.name,18)
	var bonus := "  (구구폰 +50%)" if GameState.has_equip("acc_phone") else ""
	_text(info,Rect2(63,33,248,30),"보유 %s마리 · 단가 %s원%s" % [IncData.fmt_target(p.max),IncData.fmt_target(p.unit_price),bonus],14,GREY)
	var controls := _panel(sheet,Rect2(14,144,322,115),PAPER,INK,12,2)
	if p.is_unique:
		controls.add_theme_stylebox_override("panel",UISkin.box(Color("#fff1f1"),12,0,0,RED,2))
		_text(controls,Rect2(12,10,298,32),"주의 · 유일 개체 1마리 영구 판매",18,RED,CENTER)
		_text(controls,Rect2(16,43,290,60),"판매 즉시 상시 오라가 사라집니다.\n이번 런에서는 다시 만날 수 없습니다.",15,RED,CENTER,true)
	else:
		_quantity_controls(controls,p)
	var totals := _panel(sheet,Rect2(14,270,322,115),UISkin.CREAM,INK,12,2)
	_text(totals,Rect2(12,6,146,28),"예상 판매 수익",16)
	proceeds = _text(totals,Rect2(157,6,153,28),"",18,GREEN,RIGHT)
	_text(totals,Rect2(12,35,146,28),"계열 동반 이탈",15)
	departures = _text(totals,Rect2(157,35,153,28),"",16,RED,RIGHT)
	_panel(totals,Rect2(12,67,298,1),Color("#ebd6ad"),LINE,0,0)
	_text(totals,Rect2(12,73,108,32),"판매 후 예상 군단",13,GREY)
	army = _text(totals,Rect2(121,73,189,32),"",13,INK,RIGHT)
	var rate := roundi(GameState.SELL_DEPART_RATE[c.tier]*100)
	var note := "기본 개체는 함께 떠나는 동물이 없어요." if rate==0 else "한 마리당 같은 계열 기본 군단의 %d%%가 함께 떠나요." % rate
	_text(sheet,Rect2(16,391,318,40),note,14,RED if rate else GREY,CENTER,true)
	_text(sheet,Rect2(12,434,326,22),"우클릭 · 바깥 클릭 · ESC로 취소",13,GREY,CENTER)
	confirm = _button(sheet,Rect2(14,466,322,43),"",_commit_sale,"danger" if p.is_unique else "primary",17)
	_update_preview(1)

func _quantity_controls(parent: Control,p: Dictionary) -> void:
	var maximum := int(p.max)
	var half := int(p.half)
	_text(parent,Rect2(12,10,117,31),"판매 수량  ·  직접 입력",13)
	quantity = LineEdit.new()
	quantity.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	quantity.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	quantity.focus_entered.connect(quantity.select_all,CONNECT_DEFERRED)
	quantity.max_length = 16
	quantity.editable = maximum>1
	quantity.add_theme_font_override("font",UISkin.BODY)
	quantity.add_theme_font_size_override("font_size",15)
	quantity.add_theme_color_override("font_color",INK)
	quantity.add_theme_color_override("font_uneditable_color",INK)
	quantity.add_theme_color_override("caret_color",INK)
	for state in ["normal","read_only","focus"]:
		quantity.add_theme_stylebox_override(state,UISkin.box(Color.WHITE,8,5,0,ORANGE,2))
	_place(parent,quantity,Rect2(128,9,103,32))
	_text(parent,Rect2(235,10,79,31),"/ %s마리" % IncData.fmt_num(maximum),13,GREY)
	slider = HSlider.new()
	slider.min_value = 1
	slider.max_value = maximum
	slider.step = 1
	slider.editable = maximum>1
	slider.scrollable = false
	slider.add_theme_stylebox_override("slider",UISkin.box(Color("#e8edf1"),6,5,0,INK,2))
	for key in ["grabber_area","grabber_area_highlight"]:
		slider.add_theme_stylebox_override(key,UISkin.box(ORANGE,6,5,0,INK,2))
	var image := Image.create_empty(26,26,false,Image.FORMAT_RGBA8)
	for x in 26:
		for y in 26:
			var r := Vector2(x-12.5,y-12.5).length()
			if r < 13:
				image.set_pixel(x,y,ORANGE if r<5 else (Color.WHITE if r<10 else INK))
	var knob := ImageTexture.create_from_image(image)
	for key in ["grabber","grabber_highlight","grabber_disabled"]:
		slider.add_theme_icon_override(key,knob)
	_place(parent,slider,Rect2(10,46,302,34))
	slider.drag_started.connect(func(): dragging = true)
	slider.drag_ended.connect(func(_changed): dragging = false)
	slider.value_changed.connect(func(value: float):
		var snap := dragging and absf(value-half) <= maximum*.013 and value>1 and value<maximum
		_update_preview(half if snap else int(value))
	)
	quantity.text_changed.connect(_typed)
	quantity.focus_exited.connect(func():
		if quantity and quantity.text.is_empty():
			_update_preview(1)
	)
	for mark in [[1,"1"],[half,"절반 (%s)" % IncData.fmt_num(half)],[maximum,"최대 (%s)" % IncData.fmt_num(maximum)]]:
		var idx := 0 if mark[1]=="1" else (1 if mark[1].begins_with("절반") else 2)
		var tick := _button(parent,Rect2(10+idx*101,80,100,27),mark[1],_update_preview.bind(mark[0]),"flat",13)
		tick.alignment = [HORIZONTAL_ALIGNMENT_LEFT,CENTER,RIGHT][idx]
		tick.disabled = maximum==1

func _typed(value: String) -> void:
	var digits := ""
	for ch in value:
		if ch >= "0" and ch <= "9":
			digits += ch
	var caret := quantity.caret_column
	_update_preview(clampi(digits.to_int(),1,int(slider.max_value)))
	if digits.is_empty():
		quantity.text = ""
		confirm.disabled = true
	quantity.caret_column = mini(caret,quantity.text.length())

func _update_preview(count: int) -> void:
	var p := GameState.get_sell_preview(animal_id,count)
	selected = int(p.count)
	if quantity:
		quantity.text = str(selected)
		slider.set_value_no_signal(selected)
	proceeds.text = "+"+IncData.fmt_won(p.money)
	departures.text = "−%s마리" % IncData.fmt_num(p.departed) if p.departed>0 else "없음"
	army.text = "%s → %s / %s" % [IncData.fmt_num(p.army_now),IncData.fmt_num(p.army_after),IncData.fmt_target(p.target)]
	var action := "영구 판매하기" if p.is_unique else "%s마리 판매하기" % IncData.fmt_target(selected)
	confirm.text = action+"  ("+proceeds.text+")"
	var px := 17
	while px>12 and UISkin.BODY.get_string_size(confirm.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>304:
		px -= 1
	confirm.add_theme_font_size_override("font_size",px)
	confirm.disabled = not p.can_sell

func _commit_sale() -> void:
	if animal_id.is_empty() or confirm.disabled:
		return
	if GameState.sell_creature_on_market(animal_id,selected):
		close_sheet()
