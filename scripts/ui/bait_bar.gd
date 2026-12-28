extends Control
## 남은 먹이. 숫자 키나 휠로 고른다. 오른쪽에는 가방에 든 것과 담을 수 있는 수, 왼쪽에는 필살기 [Q] 궤도 바게트의 대기 칸 (사면 나타난다).
## 얼마 안 남으면 가방 숫자가 붉어지고, 비면 다시 채우는 방법을 한 줄로 알려 준다.

const Ink = preload("res://scripts/ui/ink_ui.gd")
const SLOT := 66.0
const BIG := 82.0
const GAP := 8.0
const MOST := 9
const LOW := 5                    # 이만큼(많이 쓰는 도구는 두 번 던질 만큼) 남으면 곧 떨어진다고 알려 준다
const CALL := 62.0                # 필살기 칸의 크기
const BAG: Texture2D = preload("res://assets/ui/icons/ico_upg_bait_bag_bonus.png")

var _name: Label
var _empty: Label
var _bump := 0.0
var _last := ""
var _hop := 0.0
var _icons := {}
var _name_q: Label
var _ready_pop := 0.0             # 필살기가 다 찼다: 통!
var _nope := 0.0                  # 아직 못 쓴다: 도리도리
var _clock := 0.0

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
	_name_q = Ink.label("궤도 바게트",15,Ink.OFFWHITE)
	Ink.outline(_name_q,6,Color("#1A1A20"))
	_name_q.hide()
	add_child(_name_q)
	GameState.ultimate_ready.connect(func() -> void:
		_ready_pop = 1.
		Sfx.cue("rummage_coin_find",-14.,1.3))
	GameState.ultimate_grew.connect(func(_level: int) -> void:
		_ready_pop = 1.
		queue_redraw())
	GameState.stock_changed.connect(refresh)
	GameState.money_changed.connect(func(_b: int, _d: int, _r: String) -> void:
		if GameState.stock_total()==0:
			refresh())
	GameState.bait_throw_started.connect(func(_ctx: Dictionary) -> void: _bump = 1.)
	GameState.upgrade_changed.connect(func(_id: String, _level: int) -> void: queue_redraw())
	refresh()

## Q를 눌렀지만 아직 쉬는 중이거나 던질 먹이가 없다.
func busy() -> void:
	_nope = 1.
	Sfx.cue("phone_tab_tap",-12.,.7,200)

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
	return GameState.stock_total()<=maxi(LOW,GameState.throw_least()*2) and not (GameState.auto_reorder and GameState.helps("auto_reorder_bait"))

func refresh() -> void:
	var none := GameState.stock_total()==0
	_empty.visible = none
	_name.visible = not none
	if none:
		var cheap := GameState.bait_won(IncData.START_BAIT)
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
	if GameState.ultimate>0:
		_clock = fposmod(_clock+delta,60.)
		_ready_pop = maxf(0.,_ready_pop-delta*2.2)
		_nope = maxf(0.,_nope-delta*2.6)
		queue_redraw()
	if _bump>0. or _hop>0.:
		_bump = maxf(0.,_bump-delta*5.)
		_hop = maxf(0.,_hop-delta*5.)
		queue_redraw()

func _draw() -> void:
	var list := window()
	var left := size.x*.5-((list.size()-1)*(SLOT+GAP)+BIG)*.5 if not list.is_empty() else size.x*.5-_empty.size.x*.5
	_name_q.visible = GameState.ultimate>0
	if _name_q.visible:
		_draw_call(Rect2(left-26.-CALL,size.y-CALL-6.,CALL,CALL))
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

## 필살기 칸: 쉬는 동안에는 어둡게 덮인 부채꼴이 시계 방향으로 걷히고 남은 초를 적는다. 다 차면 금빛 테두리가 숨을 쉰다.
func _draw_call(box: Rect2) -> void:
	var left := GameState.ultimate_left
	var ready := left<=0.
	var ink := Color("#14161d")
	box.position.x += sin(_nope*28.)*5.*_nope
	box = box.grow(5.*sin(PI*_ready_pop)*_ready_pop)
	var breath := .5+.5*sin(_clock*3.6)
	var body := StyleBoxFlat.new()
	if ready:
		body.bg_color = Color("#ffc52e",.22+.22*breath)
		body.set_corner_radius_all(19)
		draw_style_box(body,box.grow(6.+2.*breath))
	body.bg_color = ink
	body.set_corner_radius_all(14)
	draw_style_box(body,box.grow(3.).grow_individual(0,0,0,3))
	body.bg_color = Color("#fff3d0") if ready else Color("#cfc7b8")
	body.border_color = Ink.YELLOW if ready else Color("#5c6170")
	body.set_border_width_all(4)
	body.set_corner_radius_all(11)
	draw_style_box(body,box)
	var art: Texture2D = _photo_of_call()
	var side := box.size.x-12.
	draw_texture_rect(art,Rect2(box.get_center()-Vector2.ONE*side*.5,Vector2.ONE*side),false,Color.WHITE if ready else Color(.72,.72,.74))
	if not ready:
		var part := clampf(left/GameState.ultimate_cooldown(),0.,1.)
		_draw_shutter(box.grow(-3.),part)
		var words := str(ceili(left))
		var w := Ink.NUMBER.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x
		var at := Vector2(box.get_center().x-w*.5,box.get_center().y+10.)
		var red := Color.WHITE.lerp(Color("#ff8f78"),minf(1.,_nope*2.))
		draw_string_outline(Ink.NUMBER,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,25,9,ink)
		draw_string(Ink.NUMBER,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,25,red)
	# 왼쪽 위의 글쇠
	var cap := Rect2(box.position+Vector2(-9.,-9.),Vector2(24.,24.))
	body.bg_color = ink
	body.set_border_width_all(0)
	body.set_corner_radius_all(7)
	draw_style_box(body,cap.grow(2.5))
	body.bg_color = Ink.YELLOW if ready else Color("#e9e6df")
	body.set_corner_radius_all(5)
	draw_style_box(body,cap)
	draw_string(Ink.BOLD,cap.position+Vector2(0.,18.),"Q",HORIZONTAL_ALIGNMENT_CENTER,cap.size.x,17,Ink.INK)
	_name_q.add_theme_color_override("font_color",Ink.YELLOW if ready else Ink.OFFWHITE)
	_name_q.reset_size()
	_name_q.position = Vector2(box.get_center().x-_name_q.size.x*.5,box.position.y-_name_q.size.y-8.)

func _photo_of_call() -> Texture2D:
	var id: String = IncData.ultimate().id
	if not _icons.has(id):
		_icons[id] = ModelPhoto.gear(id)
	return _icons[id]

## 네모 안에서 위쪽부터 시계 방향으로 걷히는 어두운 부채꼴. part만큼 남았다.
func _draw_shutter(box: Rect2, part: float) -> void:
	var c := box.get_center()
	var half := box.size*.5
	var points := PackedVector2Array([c])
	var from := (1.-part)*TAU
	var steps := maxi(2,ceili(part*40.))
	for i in steps+1:
		var a := lerpf(from,TAU,float(i)/steps)
		var way := Vector2(sin(a),-cos(a))
		var k := minf(half.x/maxf(.0001,absf(way.x)),half.y/maxf(.0001,absf(way.y)))
		points.append(c+way*minf(k,half.x*1.30))
	draw_colored_polygon(points,Color(.07,.08,.12,.66))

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
