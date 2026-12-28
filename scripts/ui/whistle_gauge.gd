extends Control
## 조준점 둘레의 휘파람 게이지 (v6.3). 먹이를 겨누는 눈을 떼지 않고 알 수 있다.
##   피버 중: 무지개 링이 줄어든다 → 숨을 고르는 동안: 노란 링이 시계 방향으로 차오른다 → 다 차면 통! 튀고 옅은 링만 남는다.
## 아직인데 누르면 링이 붉게 흔들리고, 남은 초가 옆에 잠깐 뜬다.

const Ink = preload("res://scripts/ui/ink_ui.gd")
const R := 25.0
const WIDE := 3.6
const TOP := -PI*.5
## 구청 뒤에 뜨는 무지개(rainbow.gdshader)와 같은 색. 한 바퀴를 돌아 처음 색으로 이어진다.
const RAINBOW: Array[Color] = [Color(1.,.54,.63),Color(1.,.74,.47),Color(1.,.94,.52),Color(.56,.92,.68),Color(.50,.79,1.),Color(.74,.64,1.)]

var fever := 0.0                  # 피버가 남은 만큼 (1 → 0)
var charge := 1.0                 # 숨이 돌아온 만큼 (0 → 1). 1이면 불 수 있다
var _span := 1.0                  # 차오르기 시작할 때 남아 있던 초
var _pop := 0.0
var _shake := 0.0
var _still := false               # 다 그려서 더 바뀔 것이 없다

func _ready() -> void:
	name = "Whistle"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_CENTER)
	GameState.whistle_ready.connect(func() -> void: _pop = 1.)
	snap()

func snap() -> void:
	_pop = 0.
	_shake = 0.
	_span = maxf(.1,GameState.whistle_cooldown_remaining)
	_still = false
	_read()
	queue_redraw()

func busy() -> void:
	_shake = 1.

func _read() -> void:
	var left := GameState.whistle_cooldown_remaining
	fever = clampf(GameState.fever_left/maxf(.1,GameState.ability("whistle_fever_duration")),0.,1.)
	if fever>0.:
		_span = maxf(.1,left)       # 피버가 끝나는 순간에 0부터 차오른다
	charge = 1. if left<=0. else 0. if fever>0. else clampf(1.-left/_span,0.,1.)

func _process(delta: float) -> void:
	if not is_visible_in_tree() or GameState.paused:
		return
	_read()
	var rest := fever<=0. and charge>=1. and _pop<=0. and _shake<=0.
	if rest and _still:
		return
	_still = rest
	_pop = maxf(0.,_pop-delta*2.2)
	_shake = maxf(0.,_shake-delta*1.1)
	queue_redraw()

## 위에서 시계 방향으로 part만큼 도는 호. 밝은 바닥에서도 보이게 짙은 테를 두른다.
func _ring(at: Vector2, r: float, part: float, tints: Array[Color]) -> void:
	var n := maxi(2,ceili(64.*part))
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in n+1:
		var u := part*i/n
		points.append(at+Vector2.from_angle(TOP+TAU*u)*r)
		var k := u*tints.size()
		colors.append(tints[int(k)%tints.size()].lerp(tints[(int(k)+1)%tints.size()],fposmod(k,1.)))
	draw_polyline(points,Color(Ink.INK,.72),WIDE+3.4,true)
	draw_polyline_colors(points,colors,WIDE,true)

func _draw() -> void:
	var at := Vector2(5.*sin(_shake*40.)*smoothstep(.62,1.,_shake),0)
	var r := R+3.2*sin(PI*_pop)*_pop
	if charge>=1.:
		# 불 수 있다: 옅은 링
		draw_arc(at,r,0,TAU,64,Color(Ink.INK,.20),4.6,true)
		draw_arc(at,r,0,TAU,64,Color(1.,.95,.74,.50),2.,true)
	else:
		draw_arc(at,r,0,TAU,64,Color(Ink.INK,.34),WIDE+3.4,true)
	if fever>0.:
		_ring(at,r,fever,RAINBOW)
	elif charge<1.:
		var angry := smoothstep(.55,.8,_shake)
		var tint := Ink.YELLOW.lerp(Color("#ff6a55"),angry)
		if angry>0.:
			draw_arc(at,r,0,TAU,64,Color(tint,.55*angry),WIDE,true)
		if charge>.004:
			_ring(at,r,charge,[tint])
	if _pop>0.:
		# 통!
		var far := R+22.*(1.-_pop*_pop)
		for ring: Array in [[far,1.+4.5*_pop,.85],[r,WIDE+.8,1.]]:
			var a: float = ring[2]*smoothstep(0.,.55,_pop)
			draw_arc(at,ring[0],0,TAU,64,Color(Ink.INK,.62*a),ring[1]+3.2,true)
			draw_arc(at,ring[0],0,TAU,64,Color(Ink.YELLOW,a),ring[1],true)
	if _shake>0. and charge<1.:
		var words := "%d초"%ceili(GameState.whistle_cooldown_remaining)
		var a := smoothstep(0.,.25,_shake)
		var p := at+Vector2(R+12.,8.)
		draw_string_outline(Ink.NUMBER,p,words,HORIZONTAL_ALIGNMENT_LEFT,-1,23,8,Color(Ink.INK,a))
		draw_string(Ink.NUMBER,p,words,HORIZONTAL_ALIGNMENT_LEFT,-1,23,Color(1.,.80,.74,a))
