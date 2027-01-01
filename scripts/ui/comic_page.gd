extends Control
## 하얀 만화지에 컷이 1 → 2 → 3 → 4로 탁탁 끼어들고 숫자가 차르르 올라가는 화면의 바탕.
## 저녁 정산(day_page.gd)과 엔딩 결과(result_page.gd)가 이어받는다. 자리는 모두 시안의 좌표(1440×810)로 적고 K를 곱해 화면에 옮긴다.

signal done                       # 마지막 컷의 단추를 눌렀다

const Comic = preload("res://scripts/ui/comic.gd")
const Ink = preload("res://scripts/ui/ink_ui.gd")
const K := 1280./1440.
const FIRST := .04                # 첫 컷이 끼어드는 때
const STEP := .12                 # 다음 컷까지
const SLAM := .17                 # 컷 하나가 끼어드는 시간
const COUNT := .75                # 숫자가 올라가는 시간
const GUARD := .55                # 연달아 누르던 손이 그냥 넘기지 않게
const GOLD := Color("#ffe34d")

var book := {}                    # 보여 줄 장부 (GameState.end_day)
var lead := 0.0                   # 첫 컷이 끼어들기 전에 더 기다리는 시간
var button: Button                # 마지막 컷의 단추
var _layout: Array = []           # 컷마다 {"art": 컷 그림, "shape": 네 꼭짓점, "from": 끼어드는 쪽}
var _cuts: Array[Control] = []
var _tag: Control                 # 컷이 다 들어온 뒤에 찍히는 제목
var _t := -1.0                    # 펼친 지 몇 초. 음수면 접혀 있다
var _hits := 0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

## 컷 넷과 제목, 마지막 컷에 놓일 단추를 만든다. title_at은 제목의 한가운데
func build(layout: Array, title_at: Vector2, words: String, place: Rect2, px := 23) -> void:
	_layout = layout
	for i in layout.size():
		var middle := Vector2.ZERO
		for p: Vector2 in layout[i].shape:
			middle += p*K/4.
		_cuts.append(_sheet("Cut%d"%(i+1),middle,_draw_cut.bind(i)))
	_tag = _sheet("Title",title_at*K,_draw_title)
	button = Button.new()
	button.name = "Go"
	button.text = words
	Comic.button(button,GOLD,Comic.BLACK,px,Vector2(60,12),Comic.BLACK,11.)
	button.position = place.position*K
	button.size = place.size*K
	button.pressed.connect(func() -> void:
		if _t>=lead+GUARD:
			_finish())
	_cuts[-1].add_child(button)

func _sheet(what: String, middle: Vector2, paint: Callable) -> Control:
	var sheet := Control.new()
	sheet.name = what
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	sheet.size = Comic.SCREEN
	sheet.pivot_offset = middle
	sheet.draw.connect(paint)
	add_child(sheet)
	return sheet

func open(result: Dictionary) -> void:
	book = result
	_t = 0.
	_hits = 0
	show()
	for cut in _cuts:
		cut.queue_redraw()
	_tag.queue_redraw()
	queue_redraw()
	_pose()

func close() -> void:
	_t = -1.
	hide()

func on() -> bool:
	return _t>=0.

## 컷 i가 끼어들기 시작하는 때. 마지막 번호는 제목이다.
func _comes(i: int) -> float:
	return lead+FIRST+STEP*i

## 모두 찍히고 숫자도 다 올라갔다.
func settled() -> bool:
	return _t>=_comes(_cuts.size())+COUNT+.1

## Space나 Enter: 아직 올라가는 중이면 끝까지 보여 주고, 다 보았으면 단추를 누른 것과 같다.
func press() -> void:
	if _t<lead+GUARD:
		return
	if settled():
		_finish()
	else:
		_t = _comes(_cuts.size())+COUNT+.1
		for cut in _cuts:
			cut.queue_redraw()

func _finish() -> void:
	Sfx.play_ui_click()
	done.emit()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not settled():
		press()

func advance(delta: float) -> void:
	if _t<0.:
		return
	var was := settled()
	_t += minf(delta,1./20.)
	while _hits<=_cuts.size() and _t>=_comes(_hits)+SLAM*.6:       # 컷 넷과 제목이 찍히는 소리
		Sfx.cue("toast_stamp_pop",[-13.,-12.,-12.,-10.,-7.][_hits])
		_landed(_hits)
		_hits += 1
	if not was:
		for cut in _cuts:
			cut.queue_redraw()
	_pose()

func _pose() -> void:
	for i in _cuts.size():
		var u := clampf((_t-_comes(i))/SLAM,0.,1.)
		var cut := _cuts[i]
		cut.visible = u>0.
		cut.position = (_layout[i].from as Vector2)*150.*(1.-Comic.back(u))
		cut.scale = Vector2.ONE*lerpf(1.12,1.,Comic.back(u))
		cut.modulate.a = smoothstep(0.,.5,u)
	var v := clampf((_t-_comes(_cuts.size()))/.15,0.,1.)
	_tag.visible = v>0.
	_tag.scale = Vector2.ONE*lerpf(1.5,1.,Comic.back(v))
	_tag.modulate.a = smoothstep(0.,.5,v)

## 컷 i의 숫자가 얼마나 올라갔는지 (0 ~ 1)
func _rolled(i: int) -> float:
	return 1.-pow(1.-clampf((_t-_comes(i)-SLAM*.5)/COUNT,0.,1.),3.)

## 숫자가 오르는 동안 살짝 커졌다가 제자리로
static func _swell(u: float) -> float:
	return 1.+.10*sin(PI*clampf(u,0.,1.))

static func _box(a: Vector2, b: Vector2) -> Rect2:
	return Rect2(a*K,(b-a)*K)

static func _shape(points: Array) -> PackedVector2Array:
	return Transform2D.IDENTITY.scaled(Vector2.ONE*K)*PackedVector2Array(points)

## 커졌다 돌아오는 큰 숫자. at은 왼쪽 가운데, room은 들어갈 너비. 줄인 글씨 크기로 쓴 너비를 돌려준다.
func _count(on: Control, text: String, longest: String, at: Vector2, px: int, room: float, color: Color, u: float, edge := 14, drop := Vector2(5,6)) -> float:
	px = Comic.fit(Ink.NUMBER,longest,px,room*K)
	on.draw_set_transform(at*K,0.,Vector2.ONE*_swell(u))
	Comic.shout(on,Ink.NUMBER,text,Vector2.ZERO,px,color,edge,drop)
	on.draw_set_transform(Vector2.ZERO)
	return Comic.wide(Ink.NUMBER,longest,px)

func _draw_cut(i: int) -> void:
	if book.is_empty():
		return
	Comic.cut(_cuts[i],_shape(_layout[i].shape),_layout[i].art)
	_fill(_cuts[i],i,_rolled(i))

# 이어받는 화면이 채운다 -----------------------------------------------------
## 컷 i의 내용. u는 숫자가 올라간 만큼 (0 ~ 1)
func _fill(_on: Control, _i: int, _u: float) -> void:
	pass

func _draw_title() -> void:
	pass

## 컷 i가 막 찍혔다 (마지막 번호는 제목)
func _landed(_i: int) -> void:
	pass
