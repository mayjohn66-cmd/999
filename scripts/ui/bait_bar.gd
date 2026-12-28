extends Control
## 남은 먹이. 숫자 키나 휠로 고른다. 옆에는 가방에 든 것과 담을 수 있는 수.
## 얼마 안 남으면 가방 숫자가 붉어지고, 비면 다시 채우는 방법을 한 줄로 알려 준다.

const Ink = preload("res://scripts/ui/ink_ui.gd")
const SLOT := 66.0
const BIG := 82.0
const GAP := 8.0
const MOST := 9
const LOW := 5                    # 이만큼 남으면 곧 떨어진다고 알려 준다
const BAG: Texture2D = preload("res://assets/ui/icons/ico_upg_bait_bag_bonus.png")

var _name: Label
var _empty: Label
var _bump := 0.0
var _last := ""
var _hop := 0.0
var _icons := {}

func _ready() -> void:
	name = "Baits"
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	offset_left = -400
	offset_right = 400
	offset_top = -124
	offset_bottom = -10
	_name = Ink.label("",17,Ink.OFFWHITE)
	Ink.outline(_name,7,Color("#1A1A20"))
	add_child(_name)
	_empty = Ink.label("",19,Ink.INK)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var box := Ink.sheet(Ink.YELLOW,0,4,3)
	box.content_margin_left = 22
	box.content_margin_right = 22
	box.content_margin_top = 11
	box.content_margin_bottom = 12
	_empty.add_theme_stylebox_override("normal",box)
	_empty.hide()
	add_child(_empty)
	GameState.stock_changed.connect(refresh)
	GameState.money_changed.connect(func(_b: int, _d: int, _r: String) -> void:
		if GameState.stock_total()==0:
			refresh())
	GameState.bait_throw_started.connect(func(_ctx: Dictionary) -> void: _bump = 1.)
	GameState.upgrade_changed.connect(func(_id: String, _level: int) -> void: queue_redraw())
	refresh()

func _photo(id: String) -> Texture2D:
	if not _icons.has(id):
		_icons[id] = ModelPhoto.bait(id)
	return _icons[id]

## 많이 가졌으면 고른 것 둘레의 아홉 가지만 보인다.
func window() -> Array[String]:
	var list := GameState.stock_list()
	if list.size()<=MOST:
		return list
	var at := clampi(list.find(GameState.selected_bait)-MOST/2,0,list.size()-MOST)
	return list.slice(at,at+MOST)

## 먹이가 곧 떨어지는지. 알아서 다시 주문해 주는 동안에는 걱정할 것이 없다.
static func low() -> bool:
	return GameState.stock_total()<=LOW and not (GameState.auto_reorder and GameState.helps("auto_reorder_bait"))

func refresh() -> void:
	var none := GameState.stock_total()==0
	_empty.visible = none
	_name.visible = not none
	if none:
		var cheap := GameState.bait_price(IncData.START_BAIT)
		_empty.text = "먹이가 떨어졌어요.  Tab을 눌러 구구마켓에서 사요" if GameState.money>=cheap else "먹이가 떨어졌어요.  벤치 밑이나 쓰레기통을 뒤져 봐요"
		_empty.reset_size()
		_empty.position = Vector2((size.x-_empty.size.x)*.5,size.y-_empty.size.y-10.)
	elif GameState.selected_bait!=_last:
		_last = GameState.selected_bait
		_hop = 1.
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _bump>0. or _hop>0.:
		_bump = maxf(0.,_bump-delta*5.)
		_hop = maxf(0.,_hop-delta*5.)
		queue_redraw()

func _draw() -> void:
	var list := window()
	if list.is_empty():
		return
	var all := GameState.stock_list()
	var total := (list.size()-1)*(SLOT+GAP)+BIG
	var x := (size.x-total)*.5
	var ink := Color("#14161d")
	for id in list:
		var on := id==GameState.selected_bait
		var side := BIG+4.*sin(PI*_hop) if on else SLOT
		var box := Rect2(x,size.y-side-6.,side,side)
		var body := StyleBoxFlat.new()
		body.bg_color = ink
		body.set_corner_radius_all(13)
		draw_style_box(body,box.grow(3.).grow_individual(0,0,0,3))
		body.bg_color = Color("#f3efe8") if on else Color("#cfcbc6")
		body.border_color = Ink.YELLOW if on else Color("#4a4f5c")
		body.set_border_width_all(4 if on else 2)
		body.set_corner_radius_all(10)
		draw_style_box(body,box)
		var art := _photo(id)
		if art:
			var s := (side-12.)*(1.-(.12*sin(PI*_bump) if on else 0.))
			draw_texture_rect(art,Rect2(box.get_center()-Vector2.ONE*s*.5,Vector2.ONE*s),false,Color.WHITE if on else Color(.86,.86,.86))
		var n := IncData.comma(GameState.stock_of(id))
		var px := 22 if on else 17
		var w := Ink.NUMBER.get_string_size(n,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		var at := Vector2(box.end.x-w-6.,box.end.y-6.)
		draw_string_outline(Ink.NUMBER,at,n,HORIZONTAL_ALIGNMENT_LEFT,-1,px,8,ink)
		draw_string(Ink.NUMBER,at,n,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color.WHITE)
		var key := all.find(id)+1
		if key<=9:
			var cap := box.position+Vector2(5,17)
			draw_string_outline(Ink.BOLD,cap,str(key),HORIZONTAL_ALIGNMENT_LEFT,-1,14,5,ink)
			draw_string(Ink.BOLD,cap,str(key),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color(1,1,1,.85))
		if on:
			_name.text = str(GameState.selected_def().name)+("  곧 떨어져요" if low() else "")
			_name.add_theme_color_override("font_color",Color("#ffb09a") if low() else Ink.OFFWHITE)
			_name.reset_size()
			_name.position = Vector2(box.get_center().x-_name.size.x*.5,box.position.y-_name.size.y-6.)
		x += (BIG if on else SLOT)+GAP
	_draw_bag(Vector2(x+4.,size.y-36.))

## 가방 그림과 "40 / 50". 가득 차면 주황, 얼마 안 남으면 붉은 글씨
func _draw_bag(at: Vector2) -> void:
	var have := GameState.stock_total()
	var most := GameState.bag_size()
	var full := have>=most
	Ink.icon(self,BAG,Rect2(at-Vector2(0,21),Vector2.ONE*42.),2.)
	var words := IncData.comma(have)
	var color := Color("#ffb03b") if full else Color("#ff8f78") if low() else Color.WHITE
	var ink := Color("#14161d")
	at += Vector2(46,8)
	draw_string_outline(Ink.NUMBER,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,22,8,ink)
	draw_string(Ink.NUMBER,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,22,color)
	at.x += Ink.NUMBER.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+5.
	words = "/ "+IncData.comma(most)
	draw_string_outline(Ink.NUMBER,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,16,7,ink)
	draw_string(Ink.NUMBER,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#ffb03b") if full else Color("#e3e5ea"))
