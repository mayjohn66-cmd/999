extends Control
## 오른쪽 아래 조작 안내: 휘파람과 구구마켓. 휘파람은 손에 익으면 사라지고, 한참 잊고 있으면 다시 나온다.
## 살 수 있는 것이나 새로 온 친구가 있으면 마켓 옆에 빨간 점이 켜진다.

const Ink = preload("res://scripts/ui/ink_ui.gd")
## [보여 줄 글쇠, 하는 일, 세는 이름, 이만큼 써 보면 감춘다]
const ROWS := [["우클릭","휘파람","whistles",4],["Tab","구구마켓","",0]]
const FORGOT := 60.0             # 불 수 있는데 이만큼(초) 불지 않으면 다시 알려 준다

var market: GuguMarket
var _news := false
var _left := 0.0
var _quiet := 0.0
var _rows: Array = []

func _ready() -> void:
	name = "KeyHints"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh()

func refresh() -> void:
	_rows = ROWS.filter(func(row: Array) -> bool: return row[2]=="" or GameState.count(row[2])<row[3] or _quiet>FORGOT)
	_news = market!=null and GuguMarket.TABS.any(func(t: Dictionary) -> bool: return market.news(t.id))
	queue_redraw()

func _process(delta: float) -> void:
	_left -= delta
	if not GameState.paused:
		_quiet = _quiet+delta if GameState.can_whistle() else 0.
	if _left<=0.:
		_left = .8
		refresh()

func _draw() -> void:
	var y := size.y-26.
	for k in range(_rows.size()-1,-1,-1):
		var row: Array = _rows[k]
		var words: String = row[1]
		var tw := Ink.BOLD.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
		var x := size.x-26.-tw
		draw_string_outline(Ink.BOLD,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_LEFT,-1,17,7,Color(Ink.INK,.85))
		draw_string(Ink.BOLD,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Ink.OFFWHITE)
		Ink.key(self,Vector2(x-Ink.key_wide(row[0])-9.,y-18.),row[0])
		if row[2]=="" and _news:
			draw_circle(Vector2(x+tw+3.,y-15.),6.5,Color.WHITE,true,-1,true)
			draw_circle(Vector2(x+tw+3.,y-15.),5.,Ink.RED,true,-1,true)
		y -= 34.
