extends Control
## 모은 비둘기 / 1,000,000,000. 막대는 아홉 칸이고 한 칸이 한 단계다. 칸 끝의 숫자가 다음 목표.

const Ink = preload("res://scripts/ui/ink_ui.gd")
const WIDTH := 560.0
const BAR := Rect2(0,54,WIDTH,16)
const ART: Texture2D = preload("res://assets/ui/ui_hud_pigeon_count.png")
const ICON := 50.0

var _count: Label
var _goal: Label
var _shown := 0.0
var _total := 0
var _pop := 0.0
var _flash := 0.0
var _fever := 1.0
var _fever_left := 0.0
var _fever_full := 1.0
var _golden := false              # 피버와 대군은 지나가고 꽂힌 바게트의 황금빛만 남았다

func _ready() -> void:
	name = "Goal"
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	offset_left = -WIDTH*.5
	offset_right = WIDTH*.5
	offset_top = 8
	offset_bottom = 104
	_count = Ink.label("0",42,Color.WHITE,Ink.NUMBER)
	Ink.outline(_count,9,Color("#1A1A20"),3)
	add_child(_count)
	_goal = Ink.label("/ "+IncData.comma(IncData.GOAL),18,Color("#FFF4C4"))
	Ink.outline(_goal,6,Color("#1A1A20"))
	add_child(_goal)
	GameState.pigeons_changed.connect(_on_pigeons)
	GameState.fever_changed.connect(func(_mult: float, _seconds: float) -> void: _sync())
	GameState.rush_changed.connect(func(_seconds: float) -> void: _sync())
	GameState.aura_changed.connect(func(_seconds: float) -> void: _sync())
	GameState.milestone_reached.connect(func(_stage: int) -> void: _flash = 1.)
	snap()

func snap() -> void:
	_total = GameState.pigeons
	_shown = _total
	_fever_left = 0.
	_sync()
	_text()

func _on_pigeons(total: int, added: int) -> void:
	_total = total
	if added>0:
		_pop = 1.

## 휘파람 피버 · 비둘기 대군 · 황금빛 오오라 가운데 하나라도 남아 있으면 지금 몇 배인지와 남은 시간을 보여 준다.
func _sync() -> void:
	var short := maxf(GameState.fever_left,GameState.rush_left)
	var left := maxf(short,GameState.aura_left)
	if left>_fever_left+.05:           # 새로 켜졌거나 늘었으면 막대를 다시 가득 채운다. 하나만 먼저 끝났으면 이어서 준다
		_fever_full = left
	_fever = GameState.fever_mult()
	_fever_left = left
	_golden = short<=0.
	queue_redraw()                   # 끝났다는 소식이면 표시를 지운다

func _text() -> void:
	_count.text = IncData.comma(int(_shown))
	_count.reset_size()
	_goal.reset_size()
	var w := ICON+4.+_count.size.x+10.+_goal.size.x
	_count.position = Vector2((WIDTH-w)*.5+ICON+4.,0)
	_goal.position = Vector2(_count.position.x+_count.size.x+10.,_count.size.y-_goal.size.y-6.)
	_count.pivot_offset = Vector2(_count.size.x*.5,_count.size.y*.6)
	queue_redraw()

## 0 ~ 9. 한 칸 안에서는 배수로 찬다 (500에서 5,000까지가 한 칸).
static func progress(total: float) -> float:
	var from := 0.
	for i in IncData.MILESTONES.size():
		var to := float(IncData.MILESTONES[i].at)
		if total<to:
			return i+(total/to if i==0 else log(total/from)/log(to/from))
		from = to
	return 9.

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _shown!=_total:
		var gap := absf(_total-_shown)
		_shown = move_toward(_shown,_total,maxf(gap*(1.-exp(-delta*9.)),delta*12.))
		_text()
	if _pop>0.:
		_pop = maxf(0.,_pop-delta*4.5)
		_count.scale = Vector2.ONE*(1.+.13*sin(PI*_pop))
		queue_redraw()
	if _flash>0.:
		_flash = maxf(0.,_flash-delta*.8)
		queue_redraw()
	if _fever_left>0. and not GameState.paused:
		_fever_left = maxf(0.,_fever_left-delta)
		queue_redraw()

func _draw() -> void:
	var side := ICON*(1.+.12*sin(PI*_pop))
	Ink.icon(self,ART,Rect2(Vector2(_count.position.x-4.-ICON*.5,27.)-Vector2.ONE*side*.5,Vector2.ONE*side))
	var ink := Color("#18181E")
	var body := StyleBoxFlat.new()
	body.bg_color = ink
	body.set_corner_radius_all(10)
	draw_style_box(body,BAR.grow(3).grow_individual(0,0,0,3))
	body.bg_color = Color("#2b303c")
	body.set_corner_radius_all(7)
	draw_style_box(body,BAR)
	var at := progress(_shown)
	var fill := at/9.*WIDTH
	if fill>1.:
		body.bg_color = Color("#FFCE30").lerp(Color.WHITE,_flash*absf(sin(_flash*14.)))
		draw_style_box(body,Rect2(BAR.position,Vector2(maxf(14.,fill),BAR.size.y)))
		body.bg_color = Color(1,1,1,.35)
		body.set_corner_radius_all(3)
		draw_style_box(body,Rect2(BAR.position+Vector2(5,3),Vector2(maxf(4.,fill-10.),4)))
	for i in range(1,9):
		var x := i*WIDTH/9.
		draw_rect(Rect2(x-1,BAR.position.y,2,BAR.size.y),Color(ink,.55 if x>fill else .3))
	if at<9.:
		# 다음 목표: 칸 끝의 깃발
		var k := int(at)
		var x := (k+1)*WIDTH/9.-1.
		var y := BAR.end.y+5
		var words := IncData.fmt_num(IncData.MILESTONES[k].at)
		var w := Ink.BOLD.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		var left := clampf(x-w*.5,0.,WIDTH-w)
		draw_colored_polygon(PackedVector2Array([Vector2(x-6,y+5),Vector2(x+6,y+5),Vector2(x,y-3)]),Ink.YELLOW)
		draw_string_outline(Ink.BOLD,Vector2(left,y+20),words,HORIZONTAL_ALIGNMENT_LEFT,-1,15,6,ink)
		draw_string(Ink.BOLD,Vector2(left,y+20),words,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Ink.YELLOW)
	if _fever_left>0. and _fever>1.:
		var chip := Rect2(WIDTH*.5-74,BAR.end.y+13,148,27)
		body.bg_color = ink
		body.set_corner_radius_all(9)
		draw_style_box(body,chip)
		body.bg_color = Color("#f0a400") if _golden else Color("#ff5d3a")
		body.set_corner_radius_all(6)
		draw_style_box(body,Rect2(chip.position+Vector2(3,3),Vector2(maxf(8.,(chip.size.x-6)*_fever_left/_fever_full),chip.size.y-6)))
		var words := ("황금빛 ×%s" if _golden else "피버 ×%s") % (str(int(_fever)) if is_equal_approx(_fever,roundf(_fever)) else "%.1f"%_fever)
		draw_string_outline(Ink.BOLD,chip.position+Vector2(0,20),words,HORIZONTAL_ALIGNMENT_CENTER,chip.size.x,17,5,ink)
		draw_string(Ink.BOLD,chip.position+Vector2(0,20),words,HORIZONTAL_ALIGNMENT_CENTER,chip.size.x,17,Color.WHITE)
