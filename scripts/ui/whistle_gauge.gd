extends Control
## 왼쪽 아래 휘파람. 다시 불 수 있을 때까지 그림이 어두워지고, 남은 초가 가운데에 뜬다.
## 숨이 다 돌아오면 톡 튀며 노란 테가 켜진다. 아직인데 누르면 고개를 젓는다.

const Ink = preload("res://scripts/ui/ink_ui.gd")
const ART: Texture2D = preload("res://assets/ui/ui_hud_whistle.png")
const R := 39.0
const MIDDLE := Vector2(66,62)

var _full := 1.0
var _pop := 0.0
var _shake := 0.0
var _drawn := -1.0

func _ready() -> void:
	name = "Whistle"
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	offset_left = 6
	offset_right = 140
	offset_top = -152
	offset_bottom = -10
	GameState.whistle_ready.connect(func() -> void: _pop = 1.)

func snap() -> void:
	_pop = 0.
	_shake = 0.
	_drawn = -1.

func busy() -> void:
	_shake = 1.

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var left := GameState.whistle_cooldown_remaining
	_full = maxf(GameState.ability("whistle_cooldown_mult"),left)
	if left!=_drawn or _pop>0. or _shake>0.:
		_drawn = left
		_pop = maxf(0.,_pop-delta*2.6)
		_shake = maxf(0.,_shake-delta*3.2)
		queue_redraw()

func _draw() -> void:
	var left := GameState.whistle_cooldown_remaining
	var ready := left<=0.
	var at := MIDDLE+Vector2(7.*sin(_shake*26.)*_shake,0)
	var r := R*(1.+.16*sin(PI*_pop))
	draw_circle(at+Vector2(0,4),r+4.,Ink.INK,true,-1,true)
	draw_circle(at,r+4.,Ink.INK,true,-1,true)
	draw_circle(at,r,Color("#fff3d6") if ready else Color("#c9ccd4"),true,-1,true)
	var side := r*1.52
	draw_texture_rect(ART,Rect2(at-Vector2.ONE*side*.5,Vector2.ONE*side),false,Color.WHITE if ready else Color(.80,.80,.84))
	if ready:
		draw_arc(at,r-1.5,0,TAU,48,Ink.YELLOW,4.5,true)
		if _pop>0.:
			draw_arc(at,r+4.+24.*(1.-_pop),0,TAU,48,Color(Ink.YELLOW,_pop),5.*_pop+1.,true)
	else:
		# 남은 만큼 시계 방향으로 그늘이 걷힌다
		var part := clampf(left/_full,0.,1.)
		var fan := PackedVector2Array([at])
		var steps := maxi(3,ceili(40.*part))
		for i in steps+1:
			var a := -PI*.5+TAU*(1.-part)+TAU*part*i/steps
			fan.append(at+Vector2(cos(a),sin(a))*r)
		if part>.004:
			draw_colored_polygon(fan,Color(.08,.09,.13,.62))
		var words := str(ceili(left))
		var w := Ink.NUMBER.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,34).x
		var p := at+Vector2(-w*.5,12)
		draw_string_outline(Ink.NUMBER,p,words,HORIZONTAL_ALIGNMENT_LEFT,-1,34,10,Ink.INK)
		draw_string(Ink.NUMBER,p,words,HORIZONTAL_ALIGNMENT_LEFT,-1,34,Color("#ffb3a7") if _shake>0. else Color.WHITE)
	var y := MIDDLE.y+R+34.
	var cap := Rect2(MIDDLE.x-31.,y-18.,62.,24.)
	draw_rect(Rect2(cap.position+Vector2(0,3),cap.size).grow(2.),Ink.INK)
	draw_rect(cap.grow(2.),Ink.INK)
	draw_rect(cap,Ink.OFFWHITE if ready else Color("#b9bcc4"))
	draw_string(Ink.BOLD,cap.position+Vector2(0,17),"우클릭",HORIZONTAL_ALIGNMENT_CENTER,cap.size.x,14,Ink.INK)
