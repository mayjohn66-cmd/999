extends Control
## 화면 한가운데의 조준점 ( · ) (v6.4). 먹이를 겨누는 눈을 떼지 않고 두 손가락의 일을 다 알 수 있다.
##   왼쪽 반원 = 왼쪽 단추: 누르고 있으면 주황이 아래에서 위로 차오르고, 한 번에 나갈 먹이 수가 ×N으로 붙는다. "꾹 눌러 와르르"를 배워야 보인다.
##   오른쪽 반원 = 오른쪽 단추: 피버 동안 무지개가 위에서부터 줄고 → 하늘색이 아래에서 차오르고 → 다 차면 통! 튄 뒤 옅은 흰색으로 남는다.
## 아직인데 휘파람을 불면 오른쪽 반원이 붉게 흔들리고, 남은 초가 옆에 잠깐 뜬다.

const Ink = preload("res://scripts/ui/ink_ui.gd")
## 기획 규격은 1080p에서 점 5 · 반원 지름 48 · 두께 4 · 위아래 틈 24도. 이 화면(720p)에서는 2/3이다.
const DOT := 1.7
const R := 16.0
const WIDE := 2.7
const GAP := 24.0
const HALF := PI-deg_to_rad(GAP)          # 반원 하나가 도는 각
const EDGE := 1.3                         # 밝은 바닥에서도 보이게 두르는 짙은 테

## 본관 뒤에 뜨는 무지개(rainbow.gdshader)와 같은 색. 아래에서 위로.
const RAINBOW: Array[Color] = [Color(.40,.76,1.),Color(.70,.62,1.),Color(.56,.92,.68),Color(1.,.92,.45),Color(1.,.70,.42),Color(1.,.50,.62)]
const CHARGE: Array[Color] = [Color("#ff8a1c"),Color("#ffb21f"),Color("#ffe14d")]
const REST: Array[Color] = [Color("#46b9ff")]
const ANGRY: Array[Color] = [Color("#ff6a55")]
const READY: Array[Color] = [Color(1,1,1,.86)]
const GOLD := Color("#ffd23f")
const LEFT := -1.
const RIGHT := 1.

var fever := 0.0                  # 피버가 남은 만큼 (1 → 0)
var charge := 1.0                 # 숨이 돌아온 만큼 (0 → 1). 1이면 불 수 있다
var windup := 0.0                 # 왼쪽 단추를 누른 만큼 (0 → 1). 1이면 더 실을 수 없다
var breads := 0                   # 지금 놓으면 나갈 먹이 수. 0이면 누르고 있지 않다
var near := false                 # 손댈 수 있는 것을 보고 있다
var _learned := false             # 왼쪽 반원이 있다
var _span := 1.0                  # 차오르기 시작할 때 남아 있던 초
var _pop := 0.0
var _shake := 0.0
var _tap := 0.0                   # ×N이 하나 늘 때 톡
var _full := 0.0                  # 다 찬 순간의 반짝
var _let := 0.0                   # 놓은 순간
var _glow := 0.0
var _still := false               # 다 그려서 더 바뀔 것이 없다

func _ready() -> void:
	name = "Crosshair"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_CENTER)
	GameState.whistle_ready.connect(func() -> void: _pop = 1.)
	snap()

func snap() -> void:
	_pop = 0.
	_shake = 0.
	_tap = 0.
	_full = 0.
	_let = 0.
	windup = 0.
	breads = 0
	_span = maxf(.1,GameState.whistle_cooldown_remaining)
	_still = false
	_read()
	queue_redraw()

## 아직 숨이 차서 휘파람을 불 수 없다.
func busy() -> void:
	_shake = 1.

## 왼쪽 단추를 누르고 있는 동안: 차오른 만큼과 지금 놓으면 나갈 먹이 수. n이 0이면 놓았다.
func wind(part: float, n: int) -> void:
	if n==0 and breads>0:
		_let = 1.
	elif n>breads and breads>0:
		_tap = 1.
	if part>=1. and windup<1. and n>0:
		_full = 1.
	windup = part
	breads = n

func aim_at(something: bool) -> void:
	if near!=something:
		near = something
		_still = false

func _read() -> void:
	var left := GameState.whistle_cooldown_remaining
	fever = clampf(GameState.fever_left/maxf(.1,GameState.ability("whistle_fever_duration")),0.,1.)
	if fever>0.:
		_span = maxf(.1,left)       # 피버가 끝나는 순간에 0부터 차오른다
	charge = 1. if left<=0. else 0. if fever>0. else clampf(1.-left/_span,0.,1.)
	var learned := GameState.throw_most()>GameState.throw_least()
	if learned!=_learned:
		_learned = learned
		_still = false

func _process(delta: float) -> void:
	if not is_visible_in_tree() or GameState.paused:
		return
	_read()
	var rest := fever<=0. and charge>=1. and breads==0 and _pop<=0. and _shake<=0. and _let<=0.
	if rest and _still:
		return
	_still = rest
	_glow += delta
	_pop = maxf(0.,_pop-delta*2.2)
	_shake = maxf(0.,_shake-delta*1.1)
	_tap = maxf(0.,_tap-delta*7.)
	_full = maxf(0.,_full-delta*3.)
	_let = maxf(0.,_let-delta*5.)
	queue_redraw()

## 한쪽 반원을 아래에서부터 from ~ to만큼 그린다 (0 맨 아래 ~ 1 맨 위). 색은 높이를 따라 바뀐다.
func _arc(at: Vector2, side: float, r: float, from: float, to: float, tints: Array[Color], wide := WIDE, edge := .62) -> void:
	if to-from<.004:
		return
	var n := maxi(2,ceili(26.*(to-from)))
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in n+1:
		var u := lerpf(from,to,float(i)/n)
		var a := PI*.5-side*(deg_to_rad(GAP*.5)+HALF*u)
		points.append(at+Vector2(cos(a),sin(a))*r)
		var k := u*(tints.size()-1)
		colors.append(tints[int(k)].lerp(tints[mini(int(k)+1,tints.size()-1)],fposmod(k,1.)))
	if edge>0.:
		var ink := Color(Ink.INK,edge)
		draw_polyline(points,ink,wide+EDGE*2.,true)
		for end: Vector2 in [points[0],points[n]]:
			draw_circle(end,wide*.5+EDGE,ink,true,-1,true)
	draw_polyline_colors(points,colors,wide,true)
	draw_circle(points[0],wide*.5,colors[0],true,-1,true)
	draw_circle(points[n],wide*.5,colors[n],true,-1,true)

func _track(at: Vector2, side: float) -> void:
	var gray: Array[Color] = [Color(.10,.11,.14,.42)]
	_arc(at,side,R,0.,1.,gray,WIDE,0.)

func _words(at: Vector2, words: String, px: int, tint: Color, to_left := false) -> void:
	if to_left:
		at.x -= Ink.NUMBER.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_string_outline(Ink.NUMBER,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,7,Color(Ink.INK,tint.a))
	draw_string(Ink.NUMBER,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func _draw() -> void:
	_draw_left()
	_draw_right()
	# 가운데 점: 던지려고 누르고 있거나 피버 때, 손댈 것이 있을 때는 금빛
	var hot := breads>0 or fever>0.
	var r := DOT+(1.5 if near else .5*_full)
	draw_circle(Vector2.ZERO,r+1.6,Color("#8a4a00") if hot or near else Color(Ink.INK,.78),true,-1,true)
	draw_circle(Vector2.ZERO,r,Color("#ffe37a") if hot or near else Color.WHITE,true,-1,true)

func _draw_left() -> void:
	if not _learned:
		return
	var jolt := sin(_glow*70.)*.5 if windup>=1. and breads>0 else 0.
	var at := Vector2(-2.6*_let+jolt,0.)
	_track(at,LEFT)
	if breads>0:
		_arc(at,LEFT,R+.8*_tap,0.,maxf(.02,windup),CHARGE,WIDE+1.1*_full)
		if _full>0.:
			var flash: Array[Color] = [Color(GOLD,_full*.9)]
			_arc(at,LEFT,R+9.*(1.-_full),0.,1.,flash,1.+2.4*_full,0.)
		var px := 17+roundi(4.*_tap)+(2 if windup>=1. else 0)
		_words(at+Vector2(-R-7.,6.+px*.03),"×%d"%breads,px,Color("#ffe27a") if windup>=1. else Color("#ffc53d"),true)

func _draw_right() -> void:
	var at := Vector2(5.*sin(_shake*40.)*smoothstep(.62,1.,_shake),0.)
	var angry := smoothstep(.55,.8,_shake) if charge<1. else 0.
	if charge>=1.:
		_arc(at,RIGHT,R,0.,1.,READY,WIDE,.34)       # 불 수 있다
	else:
		_track(at,RIGHT)
		if angry>0.:
			var red: Array[Color] = [Color(ANGRY[0],.75*angry)]
			_arc(at,RIGHT,R,0.,1.,red,WIDE,0.)
	if fever>0.:
		_arc(at,RIGHT,R,0.,fever,RAINBOW,WIDE+.5)
	elif charge<1. and angry<.5:
		_arc(at,RIGHT,R,0.,charge,REST)
	if _pop>0.:
		# 통! 금빛 반원이 밖으로 튀어 나간다
		var a := smoothstep(0.,.5,_pop)
		var gold: Array[Color] = [Color(GOLD,a)]
		_arc(at,RIGHT,R+3.*sin(PI*_pop),0.,1.,gold,WIDE+1.2*_pop,.6*a)
		var far := R+13.*(1.-_pop*_pop)
		for k in 6:                                   # 점선으로 퍼지는 바깥 반원
			_arc(at,RIGHT,far,(k+.12)/6.,(k+.76)/6.,gold,1.+1.4*_pop,0.)
	if _shake>0. and charge<1.:
		_words(at+Vector2(R+8.,7.),"%d초"%ceili(GameState.whistle_cooldown_remaining),19,Color(1.,.80,.74,smoothstep(0.,.25,_shake)))
