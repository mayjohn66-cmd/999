extends Control
## 오른쪽 위: 가진 돈 (v7 시안 in_game_hud_spec.png). 줍거나 쓰면 아래에 얼마인지 잠깐 뜬다. 잇달아 주우면 한 줄로 합친다.

const Comic = preload("res://scripts/ui/comic.gd")
const Ink = preload("res://scripts/ui/ink_ui.gd")
const ART: Texture2D = preload("res://assets/ui/ui_hud_coin.png")
const TOP := 24.0
const TALL := 53.0
const PX := 25

var _shown := 0.0
var _sum := 0
var _left := 0.0
var _pop := 0.0

func _ready() -> void:
	name = "Money"
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	offset_left = -400
	offset_right = -22
	offset_bottom = 130
	GameState.money_changed.connect(_on_money)
	snap()

func snap() -> void:
	_shown = GameState.money
	_left = 0.
	queue_redraw()

func _on_money(_balance: int, delta: int, _reason: String) -> void:
	if _left<=0. or signi(delta)!=signi(_sum):
		_sum = 0
	_sum += delta
	_left = 1.35
	_pop = 1.

static func text(value: int) -> String:
	return IncData.comma(value) if value<10_000_000_000 else IncData.fmt_won_short(value).trim_prefix("₩")

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var goal := float(GameState.money)
	if _shown!=goal:
		_shown = move_toward(_shown,goal,maxf(absf(goal-_shown)*(1.-exp(-delta*12.)),delta*400.))
		queue_redraw()
	if _pop>0. or _left>0.:
		_pop = maxf(0.,_pop-delta*5.)
		_left = maxf(0.,_left-delta)
		queue_redraw()

func _draw() -> void:
	var words := text(int(_shown))
	var won := Comic.wide(Ink.NUMBER,"₩",PX)+4.
	var w := won+Comic.wide(Ink.NUMBER,words,PX)
	var box := Rect2(size.x-w-70.,TOP,w+70.,TALL)
	Comic.panel(self,Comic.slab(box,10.),Comic.WHITE,Comic.BLACK,4.,Vector2(5,6))
	var x := box.end.x-27.-w
	var y := box.get_center().y
	Comic.write(self,Ink.NUMBER,"₩",x,y,PX,Color("#f0641e"))
	Comic.write(self,Ink.NUMBER,words,x+won,y,PX,Comic.BLACK)
	draw_texture_rect(ART,Comic.inside(ART,Vector2(box.position.x+2.,y),60.*(1.+.16*sin(PI*_pop))),false)
	if _left>0.:
		var more := ("+₩" if _sum>0 else "-₩")+text(absi(_sum))
		Comic.write(self,Ink.NUMBER,more,box.end.x-22.-Comic.wide(Ink.NUMBER,more,21),100.-6.*smoothstep(1.35,1.2,_left),21,
			Color(Ink.YELLOW if _sum>0 else Color("#ffb3a7"),smoothstep(0.,.35,_left)),8)
