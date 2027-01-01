extends Control
## 왼쪽 위: 오늘 모은 비둘기 / 10억, 지금 몰려오는 빠르기, 오늘이 며칠째인지 (v7 시안 in_game_hud_spec.png)
## 막대는 두 겹이다. 비둘기가 늘면 노란 미리보기가 먼저 탁 뻗고(0.12초), 잠깐 뒤에 파란 막대와 숫자가 쫓아간다 (animation_spec §5.C).
## 막대 하나에 아홉 단계가 들어 있다. 한 단계 안에서는 배수로 찬다.

const Comic = preload("res://scripts/ui/comic.gd")
const Ink = preload("res://scripts/ui/ink_ui.gd")
const ART: Texture2D = preload("res://assets/ui/ui_hud_pigeon_count.png")
const BOX := Rect2(67,20,385,72)
const WIDTH := 1040.0             # 궤도 중계 화면(orbit_relay.gd)이 비켜설 너비. 위쪽 줄은 게이지 · 시계 · 돈으로 꽉 차 있어 그 아래로 내려간다
const BAR := Rect2(98,67,322,13)
const LEAN := 12.0
const TAG := Rect2(394,8,68,26)
const QUICK := .12                # 노란 미리보기가 뻗는 시간
const HOLD := .18                 # 파란 막대가 쫓아가기 전에 멈칫하는 시간
const CHASE := Vector2(.50,.85)   # 쫓아가는 시간: 조금 늘었을 때 ~ 많이 늘었을 때

var _total := 0
var _shown := 0.0                 # 숫자
var _ahead := 0.0                 # 노란 막대의 끝 (0 ~ 9)
var _ahead_from := 0.0
var _ahead_t := 1.0
var _behind := 0.0                # 파란 막대의 끝
var _from := Vector2.ZERO         # 쫓아가기 시작한 자리 [막대, 숫자]
var _chase := -1.0                # 쫓아가기 시작한 뒤로 지난 초. HOLD보다 작으면 아직 멈칫하는 중
var _span := .5
var _gain := 0                    # 방금 늘어난 수 (잇달아 늘면 더한다)
var _gain_left := 0.0
var _pop := 0.0
var _flash := 0.0                 # 새 단계에 닿은 순간
var _rate := 0.0
var _quick := 0.0                 # 빠르기 글자를 다시 쓸 때까지

func _ready() -> void:
	name = "Goal"
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size = Vector2(500,140)
	GameState.pigeons_changed.connect(_on_pigeons)
	GameState.milestone_reached.connect(func(_stage: int) -> void: _flash = 1.)
	GameState.day_started.connect(func(_day: int) -> void: snap())
	snap()

func snap() -> void:
	_total = GameState.pigeons
	_shown = _total
	_ahead = progress(_total)
	_ahead_from = _ahead
	_ahead_t = 1.
	_behind = _ahead
	_chase = -1.
	_gain_left = 0.
	_rate = GameState.rate
	queue_redraw()

func _on_pigeons(total: int, added: int) -> void:
	_total = total
	if added<=0:
		snap()
		return
	_gain = (_gain if _gain_left>.35 else 0)+added
	_gain_left = 1.1
	_pop = 1.
	_ahead_from = _ahead
	_ahead_t = 0.
	if _chase<0.:                      # 쫓아가는 중에 또 늘면 멈추지 않고 그대로 더 간다
		_chase = 0.
	else:
		_chase = minf(_chase,HOLD)
	_from = Vector2(_behind,_shown)
	_span = lerpf(CHASE.x,CHASE.y,clampf((progress(total)-_behind)/.9,0.,1.))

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
	var moving := false
	if _ahead_t<1.:
		_ahead_t = minf(1.,_ahead_t+delta/QUICK)
		_ahead = lerpf(_ahead_from,progress(_total),_ahead_t)
		moving = true
	if _chase>=0.:
		_chase += delta
		var u := clampf((_chase-HOLD)/_span,0.,1.)
		u = 1.-pow(1.-u,3.)
		_behind = lerpf(_from.x,progress(_total),u)
		_shown = lerpf(_from.y,_total,u)
		if _chase>=HOLD+_span:
			_chase = -1.
			_behind = progress(_total)
			_shown = _total
		moving = true
	for part: String in ["_pop","_flash","_gain_left"]:
		if get(part)>0.:
			set(part,maxf(0.,get(part)-delta*{"_pop":4.5,"_flash":.8,"_gain_left":1.}[part]))
			moving = true
	_quick -= delta
	if _quick<=0.:
		_quick = .2
		if absf(_rate-GameState.rate)>.05 or _rate>0. and GameState.rate<.05:
			_rate = GameState.rate if GameState.rate>=.05 else 0.
			moving = true
	if moving:
		queue_redraw()

static func rate_text(value: float) -> String:
	return ("%.1f"%value if value<10. and value>0. else IncData.fmt_num(roundi(value)) if value>=10000. else IncData.comma(roundi(value)))+" /초"

func _draw() -> void:
	Comic.panel(self,Comic.slab(BOX,LEAN),Comic.BLACK,Comic.BLACK,0.,Vector2(7,8),Comic.SHADE)
	# 숫자 / 10억
	var px := 27
	var words := IncData.comma(int(_shown))
	var grow := 1.+.10*sin(PI*_pop)
	draw_set_transform(Vector2(104,46),0.,Vector2.ONE*grow)
	var w := Comic.write(self,Ink.NUMBER,words,0.,0.,px,Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	var x := 104.+w*grow+6.
	x += Comic.write(self,Ink.BOLD,"/ 10억",x,51.,13,Color("#a9b0bf"))
	# 빠르기
	var fast := rate_text(_rate)
	var cw := Comic.wide(Ink.BOLD,fast,13)+38.
	var right := clampf(x+10.+cw,380.,424.)
	var chip := Rect2(right-cw,38.,cw,21.)
	Comic.fill(self,Comic.slab(chip,3.),Comic.SKY)
	bolt(self,chip.position+Vector2(15.,10.5),8.)
	Comic.write(self,Ink.BOLD,fast,chip.position.x+27.,chip.get_center().y,13,Comic.BLACK)
	# 두 겹 막대
	Comic.fill(self,Comic.slab(BAR.grow(2.5),5.),Color.WHITE)
	var rail := BAR
	Comic.band(self,rail,4.,0.,1.,Comic.NAVY)
	var full := _behind/9.
	var far := _ahead/9.
	if far>full+.0005:
		Comic.band(self,rail,4.,full,far,Ink.YELLOW)
		Comic.band(self,rail,4.,maxf(0.,full-.004),full+.003,Color.WHITE)
	var sky := Color("#3ab6fb").lerp(Color.WHITE,_flash*absf(sin(_flash*14.)))
	Comic.band(self,rail,4.,0.,full,sky,Color("#16b3cf").lerp(sky,_flash))
	# 비둘기는 왼쪽으로 삐져나온다
	draw_texture_rect(ART,Comic.inside(ART,Vector2(57,56),64.*(1.+.10*sin(PI*_pop))),false)
	# 며칠째
	Comic.panel(self,Comic.slab(TAG,5.),Ink.YELLOW,Comic.BLACK,3.,Vector2(3,3))
	var day := "DAY %d"%GameState.day
	Comic.write(self,Ink.BOLD,day,TAG.get_center().x-Comic.wide(Ink.BOLD,day,14)*.5,TAG.get_center().y,14,Comic.BLACK)
	# +N
	if _gain_left>0.:
		var up := 1.-clampf((1.1-_gain_left)/.25,0.,1.)
		var more := "+"+IncData.fmt_num(_gain)
		var at := clampf(BAR.position.x+(BAR.size.x-4.)*far-8.,BAR.position.x,BAR.end.x-60.)
		Comic.write(self,Ink.NUMBER,more,at,106.+8.*up*up,20,Color(Ink.YELLOW,smoothstep(0.,.3,_gain_left)),8)

## 번개: 1초에 몰려오는 비둘기
static func bolt(on: CanvasItem, at: Vector2, r: float) -> void:
	var shape := PackedVector2Array([Vector2(.25,-1.),Vector2(-.62,.14),Vector2(-.06,.14),Vector2(-.25,1.),Vector2(.62,-.20),Vector2(.06,-.20)])
	shape = Transform2D(0.,at)*(Transform2D.IDENTITY.scaled(Vector2.ONE*r)*shape)
	on.draw_colored_polygon(shape,Ink.YELLOW)
	shape.append(shape[0])
	on.draw_polyline(shape,Comic.BLACK,1.5,true)
