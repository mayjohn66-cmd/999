extends Control
## 오른쪽 아래 조작 안내 (v5.5). 몇 번 써 본 조작은 사라지고, 구구마켓만 늘 남는다.
## 살 수 있는 것이나 새로 온 친구가 있으면 마켓 옆에 빨간 점이 켜진다.

const Ink = preload("res://scripts/ui/ink_ui.gd")
## [보여 줄 글쇠, 하는 일, 세는 이름, 이만큼 써 보면 감춘다]
const ROWS := [["C","쭈쭈쭈","calls",3],["우클릭","휘파람","whistles",3],["Tab","구구마켓","",0]]

var market: GuguMarket
var _news := false
var _left := 0.0
var _rows: Array = []

func _ready() -> void:
	name = "KeyHints"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh()

func refresh() -> void:
	_rows = ROWS.filter(func(row: Array) -> bool: return row[2]=="" or GameState.count(row[2])<row[3])
	_news = market!=null and GuguMarket.TABS.any(func(t: Dictionary) -> bool: return market.news(t.id))
	queue_redraw()

func _process(delta: float) -> void:
	_left -= delta
	if _left<=0.:
		_left = .8
		refresh()

func _draw() -> void:
	var y := size.y-26.
	for k in range(_rows.size()-1,-1,-1):
		var row: Array = _rows[k]
		var words: String = row[1]
		var tw := Ink.BOLD.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
		var kw := Ink.BOLD.get_string_size(row[0],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+16.
		var x := size.x-26.-tw
		draw_string_outline(Ink.BOLD,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_LEFT,-1,17,7,Color(Ink.INK,.85))
		draw_string(Ink.BOLD,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Ink.OFFWHITE)
		var cap := Rect2(x-kw-9.,y-18.,kw,24.)
		draw_rect(Rect2(cap.position+Vector2(0,3),cap.size).grow(2.),Ink.INK)
		draw_rect(cap.grow(2.),Ink.INK)
		draw_rect(cap,Ink.OFFWHITE)
		draw_string(Ink.BOLD,cap.position+Vector2(8,17),row[0],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Ink.INK)
		if row[2]=="" and _news:
			draw_circle(Vector2(x+tw+3.,y-15.),6.5,Color.WHITE,true,-1,true)
			draw_circle(Vector2(x+tw+3.,y-15.),5.,Ink.RED,true,-1,true)
		y -= 34.
