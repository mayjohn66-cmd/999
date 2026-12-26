extends Control
## 엔딩 화면 글씨: 위아래 검은 띠, 굴러가는 마릿수, 아래 띠의 대사, "항복!" 도장, 마지막 기록 카드.
## 카드에는 걸린 시간, 던진 먹이, 찾아온 동물 셋만 보여 준다.

signal done

const Ink = preload("res://scripts/ui/ink_ui.gd")
const UISkin = preload("res://scripts/ui_skin.gd")
const BAR := 82.0
const ROLL := 1.5
const ROW_TOP := 150.0          # 기록 첫 줄
const ROW_STEP := 51.0

var bars := 0.0
var closing := false
var finale := false
var skippable := true
var _from := 0.0
var _to := 0.0
var _roll := -1.0
var _roll_out := -1.0
var _who := ""
var _line := ""
var _line_t := 0.0
var _stamp := ""
var _stamp_t := -1.0
var _stamp_out := -1.0
var _t := 0.0
var _panel: Control
var _panel_t := -1.0
var _ribbon := "구청이 항복했어요!"

func _ready() -> void:
	name = "EndingCard"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func count(from: int, to: int) -> void:
	_from = from
	_to = to
	_roll = 0.

func count_out() -> void:
	_roll_out = 0.

func count_clear() -> void:
	_roll = -1.

static func _commas(value: int) -> String:
	var digits := str(value)
	var out := ""
	for i in digits.length():
		if i>0 and (digits.length()-i)%3==0:
			out += ","
		out += digits[i]
	return out

## 아래 띠에 대사 한 줄. 빈 글이면 지운다.
func line(who: String, words: String) -> void:
	_who = who
	_line = words
	_line_t = 0.

func stamp(words: String) -> void:
	_stamp = words
	_stamp_t = 0.
	_stamp_out = -1.

func stamp_out() -> void:
	if _stamp_t>=0.:
		_stamp_out = 0.

static func duration(seconds: float) -> String:
	var minutes := maxi(1,int(seconds/60.))
	return "%d시간 %d분"%[minutes/60,minutes%60] if minutes>=60 else "%d분"%minutes

## 마지막 카드
func open() -> void:
	finale = true
	line("","")
	_panel = Control.new()
	_panel.name = "Record"
	_panel.size = Vector2(404,424)
	_panel.pivot_offset = _panel.size*.5
	_panel.draw.connect(_draw_panel)
	add_child(_panel)
	var lead := Ink.label("구포구청은 오늘부터 구구구청",20,Color("#5a3b10"),Ink.MEDIUM)
	lead.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lead.position = Vector2(34,110)
	lead.size = Vector2(336,30)
	_panel.add_child(lead)
	var rows := [["걸린 시간",duration(GameState.play_seconds)],["던진 먹이",IncData.fmt_num(GameState.count("throws"))+"번"],
		["함께 사는 동물","%d / %d"%[GameState.companions.size(),IncData.companions().size()]]]
	for k in rows.size():
		var line_box := HBoxContainer.new()
		line_box.position = Vector2(34,ROW_TOP+ROW_STEP*k)
		line_box.size = Vector2(336,ROW_STEP-6.)
		var name_label := Ink.label(rows[k][0],19,Color("#6b4a1c"),Ink.MEDIUM)
		name_label.size_flags_horizontal = SIZE_EXPAND_FILL
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line_box.add_child(name_label)
		var value := Ink.label(rows[k][1],27,Ink.INK,Ink.NUMBER)
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line_box.add_child(value)
		_panel.add_child(line_box)
	var go := Button.new()
	go.name = "Stay"
	go.text = "광장에 계속 있기"
	go.add_theme_font_override("font",Ink.BOLD)
	go.add_theme_font_size_override("font_size",26)
	UISkin.button(go,Ink.YELLOW,12,Ink.INK,Ink.INK,3)
	go.position = Vector2(34,318)
	go.size = Vector2(336,62)
	go.pressed.connect(done.emit)
	_panel.add_child(go)
	_panel_t = 0.
	_place_panel()

func close() -> void:
	closing = true
	_panel_t = minf(_panel_t,.55)

func advance(delta: float) -> void:
	_t += delta
	bars = move_toward(bars,0. if finale or closing else 1.,delta*2.4)
	if _roll>=0.:
		_roll += delta
	if _roll_out>=0.:
		_roll_out += delta
	_line_t += delta
	if _stamp_t>=0.:
		_stamp_t += delta
	if _stamp_out>=0.:
		_stamp_out += delta
	if _panel_t>=0.:
		_panel_t += -delta*1.6 if closing else delta
		_place_panel()
		if closing and _panel_t<=0.:
			_panel.hide()
	queue_redraw()

func _place_panel() -> void:
	var u := clampf(_panel_t/.55,0.,1.)
	var back := 1.+2.2*pow(u-1.,3.)+1.2*pow(u-1.,2.)
	_panel.position = Vector2(size.x-_panel.size.x*_scale()-58.+(1.-back)*560.,(size.y-_panel.size.y)*.5+6.)
	_panel.rotation = .012+.10*(1.-u)
	_panel.queue_redraw()

func _scale() -> float:
	return 1.

func _middle(font: Font, words: String, at: Vector2, px: int, color: Color, edge := 0) -> void:
	var w := font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var p := at-Vector2(w*.5,0)
	if edge>0:
		draw_string_outline(font,p+Vector2(0,px*.07),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,edge,Ink.INK)
		draw_string_outline(font,p,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,edge,Ink.INK)
	draw_string(font,p,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw() -> void:
	var tall := BAR*smoothstep(0.,1.,bars)
	if tall>.5:
		draw_rect(Rect2(0,0,size.x,tall),Color("#0b0c11"))
		draw_rect(Rect2(0,size.y-tall,size.x,tall),Color("#0b0c11"))
	if _roll>=0.:
		_draw_count()
	if _line!="" and bars>.6:
		_draw_line()
	if _t>1. and skippable and bars>.9:
		var a := smoothstep(1.,1.6,_t)*.72
		var words := "건너뛰기"
		var w := Ink.MEDIUM.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		var x := size.x-w-26.
		draw_string(Ink.MEDIUM,Vector2(x,size.y-30.),words,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color(1,1,1,a))
		var key := Rect2(x-66.,size.y-49.,56,27)
		draw_rect(key,Color(1,1,1,a),false,1.6)
		_middle(Ink.MEDIUM,"Space",Vector2(key.get_center().x,size.y-30.),14,Color(1,1,1,a))
	if _stamp_t>=0.:
		_draw_stamp()

## 모은 비둘기: 숫자가 10억까지 굴러가다 쾅 하고 멎는다.
func _draw_count() -> void:
	var u := clampf(_roll/ROLL,0.,1.)
	var value := lerpf(_from,_to,1.-pow(1.-u,2.6))
	var hit := maxf(0.,_roll-ROLL)
	var pop := 1.+.42*exp(-hit*9.)*cos(hit*20.) if u>=1. else .82+.10*u
	var fade := smoothstep(0.,.18,_roll)*(1. if _roll_out<0. else 1.-smoothstep(0.,.3,_roll_out))
	var c := Vector2(size.x*.5,size.y*.42)
	draw_set_transform(c,-.012 if u>=1. else 0.,Vector2.ONE*pop)
	modulate.a = 1.
	var px := 104
	var words := _commas(int(value if u<1. else _to))
	var tone := Color("#fff6da").lerp(Ink.YELLOW,float(u>=1.))
	if fade>=.99:
		_middle(Ink.BOLD,"광장에 모인 비둘기",Vector2(0,-88),30,Color("#fff6da"),12)
		_middle(Ink.NUMBER,words,Vector2(0,26),px,tone,24)
	else:
		draw_string(Ink.NUMBER,Vector2(-Ink.NUMBER.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5,26),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(tone,fade))
	if u>=1. and fade>=.99:
		_middle(Ink.BOLD,"드디어 10억 마리!",Vector2(0,92),40,Color.WHITE,14)
	draw_set_transform(Vector2.ZERO)

func _draw_line() -> void:
	var a := smoothstep(0.,.10,_line_t)
	var px := 27
	var name_w := Ink.BOLD.get_string_size(_who,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+22. if _who!="" else 0.
	var w := Ink.BOLD.get_string_size(_line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var x := (size.x-w-name_w-(14. if _who!="" else 0.))*.5
	var y := size.y-BAR*.5
	if _who!="":
		var tag := Rect2(x,y-17.,name_w,33.)
		draw_rect(tag,Color(Ink.YELLOW,a))
		draw_string(Ink.BOLD,Vector2(x+11.,y+7.),_who,HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color(Ink.INK,a))
		x += name_w+14.
	draw_string(Ink.BOLD,Vector2(x,y+10.),_line,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(1,1,1,a))

## 붉은 도장이 쾅
func _draw_stamp() -> void:
	var u := clampf(_stamp_t/.14,0.,1.)
	var gone := 0. if _stamp_out<0. else smoothstep(0.,.25,_stamp_out)
	if gone>=1.:
		return
	var grow := lerpf(2.6,1.,u*u)+.05*exp(-maxf(0.,_stamp_t-.14)*12.)*sin(_stamp_t*60.)
	var px := 118
	var w := Ink.BOLD.get_string_size(_stamp,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var red := Color("#e02d24",u*(1.-gone))
	draw_set_transform(Vector2(size.x*.755,size.y*.33),-.17,Vector2.ONE*grow)
	var box := Rect2(-w*.5-34,-92,w+68,164)
	draw_rect(box.grow(7),Color(1,.98,.92,.90*u*(1.-gone)))
	draw_rect(box,red,false,11.)
	draw_rect(box.grow(-14),red,false,3.5)
	draw_string(Ink.BOLD,Vector2(-w*.5,32),_stamp,HORIZONTAL_ALIGNMENT_LEFT,-1,px,red)
	draw_set_transform(Vector2.ZERO)

func _draw_panel() -> void:
	var p := _panel
	var sheet := Rect2(8,38,p.size.x-16,p.size.y-46)
	p.draw_rect(Rect2(sheet.position+Vector2(7,8),sheet.size),Ink.INK)
	p.draw_rect(sheet,Ink.INK)
	p.draw_rect(sheet.grow(-4),Color("#fff3cf"))
	var px := 38
	var w := Ink.NUMBER.get_string_size(_ribbon,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+54.
	var ribbon := Rect2((p.size.x-w)*.5,12,w,66)
	for s: float in [-1.,1.]:
		var x := ribbon.position.x if s<0. else ribbon.end.x
		p.draw_colored_polygon(PackedVector2Array([Vector2(x-s*10,26),Vector2(x+s*24,26),Vector2(x+s*12,56),Vector2(x+s*24,88),Vector2(x-s*10,88)]),Ink.INK)
		p.draw_colored_polygon(PackedVector2Array([Vector2(x-s*8,30),Vector2(x+s*17,30),Vector2(x+s*6,56),Vector2(x+s*17,84),Vector2(x-s*8,84)]),Color("#a92a24"))
	p.draw_rect(ribbon.grow(3),Ink.INK)
	p.draw_rect(ribbon,Color("#e8433a"))
	p.draw_rect(Rect2(ribbon.position+Vector2(0,5),Vector2(ribbon.size.x,3)),Color(1,1,1,.28))
	var at := Vector2(ribbon.position.x+27,58)
	p.draw_string_outline(Ink.NUMBER,at+Vector2(0,3),_ribbon,HORIZONTAL_ALIGNMENT_LEFT,-1,px,9,Color("#5c100c"))
	p.draw_string(Ink.NUMBER,at,_ribbon,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("#fff6da"))
	for k in 3:
		var y := ROW_TOP+ROW_STEP*(k+1)-3.      # 줄 아래
		p.draw_dashed_line(Vector2(34,y),Vector2(p.size.x-34,y),Color("#caa35c"),1.5,5.)
