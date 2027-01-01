extends Control
## 한가운데 위: 저녁까지 남은 시간 (v7 시안 in_game_hud_spec.png). 마지막 10초는 붉게 뛴다.
## 그 아래에는 피버 · 비둘기 대군 · 황금빛이 켜져 있는 동안 몇 배인지와 남은 시간이 붙는다.

const Comic = preload("res://scripts/ui/comic.gd")
const Ink = preload("res://scripts/ui/ink_ui.gd")
const BOX := Rect2(-74,20,148,63)
const BAR := Rect2(-46,65,88,6)
const CHIP := Rect2(-72,96,144,27)
const HURRY := 10.0
const RED := Color("#ff4a3a")

var _left := -1.0
var _full := 1.0
var _fever := 1.0
var _fever_left := 0.0
var _fever_full := 1.0
var _golden := false              # 피버와 대군은 지나가고 꽂힌 바게트의 황금빛만 남았다

func _ready() -> void:
	name = "DayClock"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	GameState.fever_changed.connect(func(_mult: float, _seconds: float) -> void: _sync())
	GameState.rush_changed.connect(func(_seconds: float) -> void: _sync())
	GameState.aura_changed.connect(func(_seconds: float) -> void: _sync())
	snap()

func snap() -> void:
	_fever_left = 0.
	_left = -1.
	_sync()

## 하나라도 남아 있으면 지금 몇 배인지와 남은 시간을 보여 준다.
func _sync() -> void:
	var short := maxf(GameState.fever_left,GameState.rush_left)
	var left := maxf(short,GameState.aura_left)
	if left>_fever_left+.05:           # 새로 켜졌거나 늘었으면 막대를 다시 가득 채운다. 하나만 먼저 끝났으면 이어서 준다
		_fever_full = left
	_fever = GameState.fever_mult()
	_fever_left = left
	_golden = short<=0.
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _fever_left>0. and not GameState.paused and not GameState.clock_held:
		_fever_left = maxf(0.,_fever_left-delta)
		queue_redraw()
	if _left!=GameState.day_left:
		_left = GameState.day_left
		_full = maxf(1.,GameState.day_seconds)
		queue_redraw()

static func clock(seconds: float) -> String:
	var n := ceili(seconds-.001)
	return "%02d:%02d"%[n/60,n%60]

func _draw() -> void:
	var late := _left>0. and _left<=HURRY
	var beat := pow(1.-fposmod(-_left,1.),2.) if late else 0.       # 1초에 한 번 쿵
	draw_set_transform(Vector2(0.,52.*(-.09*beat)),0.,Vector2.ONE*(1.+.09*beat))
	var tone := Comic.BLACK.lerp(Color("#7a0d0d"),.85*beat)
	Comic.panel(self,Comic.slab(BOX,11.),tone,Color.WHITE if not late else Color.WHITE.lerp(RED,.35+.65*beat),4.)
	var words := clock(maxf(0.,_left))
	var color := RED.lerp(Color.WHITE,.5*beat) if late else Ink.YELLOW
	Comic.write(self,Ink.NUMBER,words,-Comic.wide(Ink.NUMBER,words,35)*.5,46.,35,color)
	Comic.band(self,BAR,3.,0.,1.,Color("#39455f"))
	Comic.band(self,BAR,3.,0.,_left/_full,color)
	draw_set_transform(Vector2.ZERO)
	if _fever_left>0. and _fever>1.:
		Comic.panel(self,Comic.slab(CHIP,6.),Comic.NAVY,Comic.BLACK,3.,Vector2(3,3))
		Comic.band(self,CHIP.grow(-3.),5.,0.,_fever_left/_fever_full,Color("#f0a400") if _golden else Color("#ff5d3a"))
		var say := ("황금빛 ×%s" if _golden else "피버 ×%s") % ("%.2f"%_fever).rstrip("0").trim_suffix(".")      # 1.25, 1.5, 3
		Comic.write(self,Ink.BOLD,say,-Comic.wide(Ink.BOLD,say,17)*.5,CHIP.get_center().y,17,Color.WHITE,6)
