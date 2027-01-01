extends Control
## 오른쪽 아래: [TAB] 도감 · 오늘 종료 (v7 시안 in_game_hud_spec.png). 아직 보지 않은 새 동물이 있으면 빨간 점이 켜진다.

const Comic = preload("res://scripts/ui/comic.gd")
const Ink = preload("res://scripts/ui/ink_ui.gd")
const WORDS := "도감 · 오늘 종료"

var market: GuguMarket
var _news := false
var _left := 0.0

func _ready() -> void:
	name = "KeyHints"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)

func refresh() -> void:
	_news = market!=null and market.news("book")
	queue_redraw()

func _process(delta: float) -> void:
	_left -= delta
	if _left<=0.:
		_left = .8
		refresh()

func _draw() -> void:
	var w := Comic.wide(Ink.BOLD,WORDS,15)
	var box := Rect2(-24.-w-87.,-66.,w+87.,42.)
	Comic.panel(self,Comic.slab(box,9.),Comic.BLACK,Color.WHITE,3.,Vector2(5,5))
	var key := Rect2(box.position+Vector2(21.,12.),Vector2(35.,18.))
	draw_rect(key,Ink.ORANGE)
	Comic.write(self,Ink.BOLD,"TAB",key.get_center().x-Comic.wide(Ink.BOLD,"TAB",12)*.5,key.get_center().y,12,Color.WHITE)
	Comic.write(self,Ink.BOLD,WORDS,key.end.x+9.,box.get_center().y,15,Color.WHITE)
	if _news:
		draw_circle(Vector2(box.end.x-3.,box.position.y+2.),7.,Color.WHITE,true,-1,true)
		draw_circle(Vector2(box.end.x-3.,box.position.y+2.),5.3,Ink.RED,true,-1,true)
