extends Control
## 가진 돈. 줍거나 쓰면 옆에 얼마인지 잠깐 뜬다. 잇달아 주우면 한 줄로 합친다.

const Ink = preload("res://scripts/ui/ink_ui.gd")
const COIN := 17.0

var _text: Label
var _change: Label
var _shown := 0.0
var _sum := 0
var _left := 0.0
var _pop := 0.0

func _ready() -> void:
	name = "Money"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	offset_left = -330
	offset_right = -24
	offset_top = 12
	offset_bottom = 96
	_text = Ink.label("",33,Color.WHITE,Ink.NUMBER)
	Ink.outline(_text,9,Color("#1A1A20"),3)
	add_child(_text)
	_change = Ink.label("",20,Ink.YELLOW)
	Ink.outline(_change,7,Color("#1A1A20"))
	add_child(_change)
	GameState.money_changed.connect(_on_money)
	snap()

func snap() -> void:
	_shown = GameState.money
	_left = 0.
	_change.hide()
	_fit()

func _on_money(_balance: int, delta: int, _reason: String) -> void:
	if _left<=0. or signi(delta)!=signi(_sum):
		_sum = 0
	_sum += delta
	_left = 1.35
	_pop = 1.
	_change.text = ("+" if _sum>0 else "-")+_won(absi(_sum))
	_change.add_theme_color_override("font_color",Ink.YELLOW if _sum>0 else Color("#ffb3a7"))
	_change.show()

static func _won(value: int) -> String:
	return IncData.fmt_won(value) if value<10_000_000_000 else IncData.fmt_won_short(value)

func _fit() -> void:
	_text.text = _won(int(_shown))
	_text.reset_size()
	_text.position = Vector2(size.x-_text.size.x,0)
	_text.pivot_offset = Vector2(_text.size.x,_text.size.y*.5)
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var goal := float(GameState.money)
	if _shown!=goal:
		_shown = move_toward(_shown,goal,maxf(absf(goal-_shown)*(1.-exp(-delta*12.)),delta*400.))
		_fit()
	if _pop>0.:
		_pop = maxf(0.,_pop-delta*5.)
		_text.scale = Vector2.ONE*(1.+.1*sin(PI*_pop))
		queue_redraw()
	if _left>0.:
		_left -= delta
		_change.reset_size()
		_change.position = Vector2(size.x-_change.size.x,42.-6.*smoothstep(1.35,1.2,_left))
		_change.modulate.a = smoothstep(0.,.35,_left)
		if _left<=0.:
			_change.hide()

func _draw() -> void:
	var c := Vector2(_text.position.x-COIN-9.,_text.size.y*.5+1.)
	var r := COIN*(1.+.16*sin(PI*_pop))
	draw_circle(c+Vector2(0,2),r+3.,Color("#1A1A20"))
	draw_circle(c,r,Color("#f7b733"))
	draw_circle(c,r*.78,Color("#ffd95e"))
	var s := r*.42
	var ink := Color("#8a5200")
	draw_polyline(PackedVector2Array([c+Vector2(-1,-.8)*s,c+Vector2(-.5,.85)*s,c+Vector2(0,-.5)*s,c+Vector2(.5,.85)*s,c+Vector2(1,-.8)*s]),ink,2.4,true)
	for y: float in [-.25,.18]:
		draw_line(c+Vector2(-1.2,y)*s,c+Vector2(1.2,y)*s,ink,1.7,true)
