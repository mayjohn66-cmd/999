extends CanvasLayer
## 사선 셔터 전환 (ADR-041 v12). 두 짝이 양옆에서 가운데로 철컥 맞물려 화면을 덮고,
## 엠블럼과 장소 이름이 도장처럼 찍힌 뒤 다시 갈라진다. 시안: docs/references/stinger_transition_spec.png
## 다 덮인 순간 covered를 보낸다. 부른 쪽은 그때 뒤의 화면을 바꾸면 된다.
signal covered
signal finished

const InkUI = preload("res://scripts/ui/ink_ui.gd")
const FONT: Font = preload("res://assets/fonts/Paperlogy-9Black.ttf")
const EMBLEM: Texture2D = preload("res://assets/ui/ui_stinger_emblem.png")
const TEXT := Color("#101218")

const BEAT_1 := .18      # 엠블럼이 톡
const CLOSED := .20      # 다 덮인다
const BEAT_2 := .26      # 장소 이름이 떨어지기 시작한다
const LAND := .11        # 떨어져 찍힐 때까지
const LEAVE := .52       # 가운데 그림이 물러난다
const OPEN := .56        # 갈라지기 시작한다
const LENGTH := .78

const LEAN := .136       # 판 가장자리 기울기 (시안: 720px 높이에 98px)
const SIDE := 116.       # 다 덮였을 때 양옆에 남는 노랑 띠의 폭 (화면 중간 높이)

var time := -1.          # 0 미만 = 쉬는 중
var _hold := 0.                  # 글씨를 더 오래 보여 줄 시간
var _shut := false
var _landed := false
var _size := Vector2.ZERO
var _left := Control.new()       # 셔터 왼짝 · 오른짝. 저마다 자기 모양으로 그림을 자른다
var _right := Control.new()
var _center := Control.new()
var _emblem := Control.new()
var _card := PanelContainer.new()
var _place := Label.new()
var _english := Label.new()

func _init() -> void:
	visible = false
	set_process(false)
	for half: Control in [_left,_right]:
		_full(half)
		half.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		add_child(half)
		var art := Control.new()
		_full(art)
		art.draw.connect(_paint_art.bind(art))
		half.add_child(art)
	_left.draw.connect(_paint_half.bind(_left,-1.))
	_right.draw.connect(_paint_half.bind(_right,1.))
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center.set_anchors_preset(Control.PRESET_CENTER)
	add_child(_center)
	_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_emblem.draw.connect(_paint_emblem)
	_center.add_child(_emblem)
	var plate := StyleBoxFlat.new()
	plate.bg_color = InkUI.YELLOW
	plate.border_color = InkUI.INK
	plate.set_border_width_all(5)
	plate.set_corner_radius_all(11)
	plate.shadow_color = InkUI.INK
	plate.shadow_size = 1
	plate.shadow_offset = Vector2(7,9)
	plate.content_margin_left = 26
	plate.content_margin_right = 26
	_card.add_theme_stylebox_override("panel",plate)
	_card.custom_minimum_size = Vector2(552,126)
	_card.rotation = deg_to_rad(-3.)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center.add_child(_card)
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation",2)
	_card.add_child(lines)
	var wide := FontVariation.new()
	wide.base_font = FONT
	wide.spacing_glyph = 4
	for row: Array in [[_place,FONT,58,TEXT],[_english,wide,20,Color("#302A1A")]]:
		var label: Label = row[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font",row[1])
		label.add_theme_font_size_override("font_size",row[2])
		label.add_theme_color_override("font_color",row[3])
		lines.add_child(label)

static func _full(page: Control) -> void:
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE

## hold: 다 덮은 채로 글씨를 더 보여 줄 초
func play(place: String, english: String, hold := 0.) -> void:
	_place.text = place
	_english.text = english
	_hold = hold
	_size = get_viewport().get_visible_rect().size
	time = 0.
	_shut = false
	_landed = false
	visible = true
	set_process(true)
	_pose()
	Sfx.cue("stinger_whoosh",-9.)        # "탁" 하는 자리가 0.2초라 맞물리는 순간과 겹친다

func _process(delta: float) -> void:
	# 뒤의 화면을 바꾸느라 한 프레임이 길어져도 동작이 건너뛰지 않게 한다
	var step := minf(delta,1./30.)
	if _hold>0. and time>=LEAVE-.02:
		_hold -= step
		return
	time += step
	if time>=LENGTH:
		time = -1.
		visible = false
		set_process(false)
		finished.emit()
		return
	_pose()
	if time>=CLOSED and not _shut:
		_shut = true
		covered.emit()

func _pose() -> void:
	var apart := _apart()
	_left.position.x = -apart
	_right.position.x = apart
	var gone := clampf((time-LEAVE)/.06,0.,1.)
	_center.visible = time>=BEAT_1 and gone<1.
	_center.scale = Vector2.ONE*lerpf(1.,.82,gone)
	_center.modulate.a = 1.-gone
	_emblem.position = Vector2(0,-118)
	_emblem.scale = Vector2.ONE*_overshoot((time-BEAT_1)/.14,.70,1.08,1.,.6)
	# 2박: 화면 앞에서 떨어져 도장처럼 쾅 (갈수록 빨라져 부딪힌다)
	var fall := time-BEAT_2
	var slam := lerpf(1.38,.96,pow(clampf(fall/LAND,0.,1.),2.))
	if fall>LAND:
		slam = lerpf(.96,1.,smoothstep(0.,.05,fall-LAND))
	_card.visible = fall>=0.
	_card.size = _card.get_combined_minimum_size()
	_card.pivot_offset = _card.size*.5
	_card.position = Vector2(0,106)-_card.size*.5
	_card.scale = Vector2.ONE*slam
	var hit := fall-LAND
	if hit>=0. and not _landed:
		_landed = true
		Sfx.play_stinger_stamp()
	offset = Vector2.ZERO
	if hit>=0. and hit<.034:
		offset = Vector2(2,2) if hit<.017 else Vector2(-2,-1)

## 0→1을 a에서 b로, 중간에 살짝 지나쳤다(over) 돌아온다. turn = 지나치는 시점(0~1).
static func _overshoot(t: float, a: float, over: float, b: float, turn: float) -> float:
	if t<turn:
		return lerpf(a,over,1.-pow(1.-clampf(t/turn,0.,1.),2.))
	return lerpf(over,b,smoothstep(turn,1.,t))

## 다시 갈라지기 시작했거나 다 끝났다.
func opening() -> bool:
	return time<0. or time>=OPEN

## 두 짝이 가운데에서 벌어진 거리. 덮을 때는 살짝 출발해 미끄러지듯 멈춘다.
func _apart() -> float:
	var gap := 1.-smoothstep(0.,1.,pow(clampf(time/CLOSED,0.,1.),.8))
	if time>OPEN:
		gap = smoothstep(0.,1.,pow(clampf((time-OPEN)/(LENGTH-OPEN-.01),0.,1.),1.25))
	return gap*(_size.x*.5+LEAN*_size.y*.5+20.)

## "/" 모양 판: 화면 중간 높이의 x 범위로 만든다.
func _slab(left: float, right: float) -> PackedVector2Array:
	var top := LEAN*(_size.y*.5+8.)
	return [Vector2(left+top,-8),Vector2(right+top,-8),Vector2(right-top,_size.y+8),Vector2(left-top,_size.y+8)]

func _paint_half(half: Control, side: float) -> void:
	var middle := _size.x*.5
	var outer := middle+side*(middle+200.)
	half.draw_colored_polygon(_slab(minf(outer,middle-1.),maxf(outer,middle+1.)),Color("#1A1E29"))

## 다 덮였을 때의 정지 화면 한 장. 두 짝이 각자 자기 모양만큼 보여 준다. (움직일 때 다시 그리지 않는다)
func _paint_art(art: Control) -> void:
	_paint_mark(art)
	for side: float in [-1.,1.]:
		var edge := _size.x*.5+side*(_size.x*.5-SIDE)
		var outer := edge+side*400.
		art.draw_colored_polygon(_slab(minf(edge,outer),maxf(edge,outer)),InkUI.INK)
		edge += side*5.
		art.draw_colored_polygon(_slab(minf(edge,outer),maxf(edge,outer)),InkUI.YELLOW)
		_paint_dots(art,edge,side)
	# 맞닿는 모서리의 먹선: 다 맞물리면 두 줄이 겹쳐 가는 이음매로 남는다
	var top := LEAN*(_size.y*.5+8.)
	art.draw_line(Vector2(_size.x*.5+top,-8),Vector2(_size.x*.5-top,_size.y+8),InkUI.INK,6.)

## 다크 판에 가까울수록 큰 망점. 하나씩 그리면 셔터가 도는 동안 그리기가 천 번을 넘어서, 한 그물로 모아 한 번에 그린다.
func _paint_dots(art: Control, edge: float, side: float) -> void:
	const ROUND := 24
	var points := PackedVector2Array()
	var index := PackedInt32Array()
	for row in int(_size.y/14.)+2:
		var y := row*14.
		for col in 6:
			var x := edge+side*(9.+col*13.+(row%2)*6.5)
			var at := Vector2(x+LEAN*(_size.y*.5-y),y)
			var first := points.size()
			for k in ROUND:
				points.append(at+Vector2.from_angle(TAU*k/ROUND)*(6.-col*.95))
			for k in range(1,ROUND-1):
				index.append_array([first,first+k,first+k+1])
	RenderingServer.canvas_item_add_triangle_array(art.get_canvas_item(),index,points,[Color("#E39A1E")])

func _paint_mark(art: Control) -> void:
	art.draw_set_transform(_size*.5,deg_to_rad(-12.))
	var font := InkUI.NUMBER
	var word := font.get_string_size("BILLIGEON ",HORIZONTAL_ALIGNMENT_LEFT,-1,60).x
	var step := word+font.get_string_size("999",HORIZONTAL_ALIGNMENT_LEFT,-1,60).x+96.
	var rows := int(_size.x/220.)+1
	for row in range(-rows,rows+1):
		for col in range(-2,3):
			var at := Vector2(col*step+posmod(row,3)*step/3.-150.,row*88.)
			art.draw_string(font,at,"BILLIGEON",HORIZONTAL_ALIGNMENT_LEFT,-1,60,Color(1,1,1,.07))
			art.draw_string(font,at+Vector2(word,0),"999",HORIZONTAL_ALIGNMENT_LEFT,-1,60,Color(InkUI.YELLOW,.10))
	art.draw_set_transform(Vector2.ZERO)

func _paint_emblem() -> void:
	_emblem.draw_circle(Vector2(5,8),100.,InkUI.INK)
	_emblem.draw_circle(Vector2.ZERO,100.,InkUI.INK)
	_emblem.draw_set_transform(Vector2.ZERO,deg_to_rad(5.))
	_emblem.draw_texture_rect(EMBLEM,Rect2(-98,-98,196,196),false)
	_emblem.draw_set_transform(Vector2.ZERO)
