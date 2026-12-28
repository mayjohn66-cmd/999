extends Control
## 오른쪽 아래에 잠깐 뜨는 한 줄 소식: 동물의 선물, 자동 재주문. 조작을 막지 않고 1.5초 뒤 사라진다.
## 잇달아 오면 위로 쌓이고, 셋이 넘으면 오래된 것부터 물러난다.

const Ink = preload("res://scripts/ui/ink_ui.gd")
const SECONDS := 1.5
const MOST := 3
const TALL := 50.0

var _rows: Array[Dictionary] = []

func _ready() -> void:
	name = "SideNote"
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	offset_left = -420
	offset_right = -22
	offset_top = -260
	offset_bottom = -64

func add(art: Texture2D, words: String, more := "") -> void:
	if _rows.size()>=MOST:
		_rows.pop_front()
	_rows.append({"art":art,"words":words,"more":more,"t":0.,"y":0.})
	queue_redraw()

func clear() -> void:
	_rows.clear()
	queue_redraw()

func texts() -> Array:
	return _rows.map(func(row: Dictionary) -> String: return (row.words+" "+row.more).strip_edges())

func _process(delta: float) -> void:
	if _rows.is_empty() or not is_visible_in_tree() or GameState.paused:
		return
	for i in range(_rows.size()-1,-1,-1):
		var row := _rows[i]
		row.t += delta
		var step := _rows.size()-1-i
		row.y = lerpf(row.y,step*(TALL+8.),1.-exp(-delta*14.)) if row.t>delta else step*(TALL+8.)
		if row.t>SECONDS+.45:
			_rows.remove_at(i)
	queue_redraw()

func _draw() -> void:
	for row in _rows:
		var show := smoothstep(0.,.18,row.t)*(1.-smoothstep(SECONDS+.15,SECONDS+.45,row.t))
		var a: float = Ink.BOLD.get_string_size(row.words,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		var b: float = Ink.BOLD.get_string_size(row.more,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+10. if row.more!="" else 0.
		var wide := a+b+TALL+26.
		var box := Rect2(size.x-wide+36.*(1.-show),size.y-TALL-row.y,wide,TALL)
		draw_rect(Rect2(box.position+Vector2(0,3),box.size),Color(Ink.INK,show))
		draw_rect(box,Color(Ink.INK,show))
		draw_rect(box.grow(-3.),Color(Ink.SHEET,.96*show))
		if row.art:
			var side := TALL-8.
			draw_texture_rect(row.art,Rect2(box.position+Vector2(7.,4.),Vector2.ONE*side),false,Color(1,1,1,show))
		var at := box.position+Vector2(TALL+8.,TALL*.5+6.)
		draw_string(Ink.BOLD,at,row.words,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color(Ink.OFFWHITE,show))
		if row.more!="":
			draw_string(Ink.BOLD,at+Vector2(a+10.,0),row.more,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color(Ink.YELLOW,show))
