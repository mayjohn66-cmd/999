extends Control
## 엔딩 화면 글씨: 위아래 검은 띠, 만화 말풍선, 붉은 도장, 그리고 마지막 기록과 단추 둘.
## 기록은 걸린 시간, 던진 먹이, 함께 사는 동물 셋만 보여 준다.

signal stay                       # [무한 모드 계속하기]
signal go_title                   # [타이틀로]

const Ink = preload("res://scripts/ui/ink_ui.gd")
const UISkin = preload("res://scripts/ui_skin.gd")
const BAR := 62.0
const PAPER := Color("#FFFAF0")
const RED := Color("#E02D24")
const COLUMN := .742              # 도장과 단추가 서는 줄 (화면 너비의 몇 배)
const WIDE := 432.0               # 기록과 단추의 너비
const STAMP_AT := .285            # 도장의 높이 (화면 높이의 몇 배)
const TILT := -.105

var bars := 0.0
var closing := false
var finale := false               # 단추가 나왔다
var skippable := true
var _words := ""                  # 말풍선
var _px := 36
var _at := Callable()             # 말하는 이의 자리(세계 좌표)를 알려 준다
var _said := 0.0
var _hush := -1.0                 # 말풍선이 사라지기 시작한 지 몇 초
var _stamp := PackedStringArray()
var _stamp_t := -1.0
var _t := 0.0
var _panel: Control
var _panel_t := -1.0
var _bubble := StyleBoxFlat.new()

func _ready() -> void:
	name = "EndingCard"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_bubble.set_corner_radius_all(26)
	_bubble.corner_detail = 10

## 말풍선 하나. at이 알려 주는 자리 위에 떠서 따라다닌다.
func say(words: String, at: Callable, px := 36) -> void:
	_words = words
	_at = at
	_px = px
	_said = 0.
	_hush = -1.

func hush() -> void:
	if _words!="" and _hush<0.:
		_hush = 0.

func stamp(lines: PackedStringArray) -> void:
	_stamp = lines
	_stamp_t = 0.

static func duration(seconds: float) -> String:
	var minutes := maxi(1,int(seconds/60.))
	return "%d시간 %d분"%[minutes/60,minutes%60] if minutes>=60 else "%d분"%minutes

## 마지막: 도장 아래로 기록과 단추가 올라온다.
func open() -> void:
	finale = true
	hush()
	_panel = Control.new()
	_panel.name = "Record"
	_panel.size = Vector2(WIDE,236)
	_panel.draw.connect(_draw_record)
	add_child(_panel)
	var rows := [["걸린 시간",duration(GameState.play_seconds)],["던진 먹이",IncData.fmt_num(GameState.count("throws"))+"번"],
		["함께 사는 동물","%d / %d"%[GameState.companions.size(),IncData.companions().size()]]]
	for k in rows.size():
		var cell := Rect2(WIDE/3.*k,12,WIDE/3.,60)
		for part: Array in [[rows[k][0],15,Color("#6b4a1c"),Ink.MEDIUM,0.,20.],[rows[k][1],24,Ink.INK,Ink.NUMBER,24.,34.]]:
			var text := Ink.label(part[0],part[1],part[2],part[3])
			text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			text.position = cell.position+Vector2(0,part[4])
			text.size = Vector2(cell.size.x,part[5])
			_panel.add_child(text)
	for row: Array in [["Stay","무한 모드 계속하기",27,Ink.YELLOW,Rect2(0,98,WIDE,66),stay],["Title","타이틀로",20,PAPER,Rect2(WIDE*.25,184,WIDE*.5,46),go_title]]:
		var button := Button.new()
		button.name = row[0]
		button.text = row[1]
		button.add_theme_font_override("font",Ink.BOLD)
		button.add_theme_font_size_override("font_size",row[2])
		UISkin.button(button,row[3],10,Ink.INK,Ink.INK,3)
		button.position = row[4].position
		button.size = row[4].size
		button.pressed.connect((row[5] as Signal).emit)
		_panel.add_child(button)
	_panel_t = 0.
	_place_panel()

func close() -> void:
	closing = true
	_panel_t = minf(_panel_t,.5)

func advance(delta: float) -> void:
	_t += delta
	bars = move_toward(bars,0. if finale or closing else 1.,delta*3.)
	_said += delta
	if _hush>=0.:
		_hush += delta
		if _hush>.14:
			_words = ""
			_hush = -1.
	if _stamp_t>=0.:
		_stamp_t += delta
	if _panel_t>=0.:
		_panel_t += -delta*1.8 if closing else delta
		_place_panel()
		if closing and _panel_t<=0.:
			_panel.hide()
	queue_redraw()

func _place_panel() -> void:
	var u := clampf(_panel_t/.5,0.,1.)
	var back := 1.+2.2*pow(u-1.,3.)+1.2*pow(u-1.,2.)
	_panel.position = Vector2(size.x*COLUMN-WIDE*.5,size.y*.575+(1.-back)*360.)
	_panel.modulate.a = smoothstep(0.,.4,u)

func _middle(font: Font, words: String, at: Vector2, px: int, color: Color) -> void:
	draw_string(font,at-Vector2(font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5,0),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw() -> void:
	var tall := BAR*smoothstep(0.,1.,bars)
	if tall>.5:
		draw_rect(Rect2(0,0,size.x,tall),Color("#0b0c11"))
		draw_rect(Rect2(0,size.y-tall,size.x,tall),Color("#0b0c11"))
	if _words!="":
		_draw_bubble()
	if _t>1. and skippable and bars>.9:
		var a := smoothstep(1.,1.6,_t)*.72
		var words := "건너뛰기"
		var x := size.x-Ink.MEDIUM.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x-26.
		var y := size.y-BAR*.5
		draw_string(Ink.MEDIUM,Vector2(x,y+6.),words,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color(1,1,1,a))
		var key := Rect2(x-66.,y-13.5,56,27)
		draw_rect(key,Color(1,1,1,a),false,1.6)
		_middle(Ink.MEDIUM,"Space",Vector2(key.get_center().x,y+5.5),14,Color(1,1,1,a))
	if _stamp_t>=0.:
		_draw_stamp()

## 말풍선: 말하는 이의 머리 위. 화면 위 띠를 넘지 않는다.
func _draw_bubble() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera==null or not _at.is_valid():
		return
	var tip := camera.unproject_position(_at.call())
	var words := Ink.BOLD.get_string_size(_words,HORIZONTAL_ALIGNMENT_LEFT,-1,_px)
	var box := Vector2(words.x+_px*1.7,_px*2.15)
	var lift := _px*.95
	var top := maxf(tall_bar()+12.,tip.y-lift-box.y)
	tip.y = maxf(tip.y,top+box.y+_px*.45)
	var x := clampf(tip.x+box.x*.10,box.x*.5+30.,size.x-box.x*.5-30.)
	var u := clampf(_said/.24,0.,1.)
	var grow := lerpf(.35,1.,1.+2.4*pow(u-1.,3.)+1.4*pow(u-1.,2.))
	if _hush>=0.:
		grow *= 1.-smoothstep(0.,.14,_hush)
	draw_set_transform(tip,.012*sin(_t*2.1),Vector2.ONE*maxf(.001,grow))
	var sheet := Rect2(Vector2(x-box.x*.5,top)-tip,box)
	var root := clampf(0.,sheet.position.x+60.,sheet.end.x-60.)
	var base := sheet.end.y-3.
	var tail := PackedVector2Array([Vector2(root-_px*.62,base),Vector2(root+_px*.38,base),Vector2.ZERO])
	for pass_by: Array in [[Vector2(5,7),4.,Color(Ink.INK,.35)],[Vector2.ZERO,4.,Ink.INK],[Vector2.ZERO,0.,PAPER]]:
		_bubble.bg_color = pass_by[2]
		draw_style_box(_bubble,Rect2(sheet.position+pass_by[0],sheet.size).grow(pass_by[1]))
		var thick: float = pass_by[1]
		var spike := PackedVector2Array([tail[0]+Vector2(-thick*1.2,0),tail[1]+Vector2(thick*1.2,0),tail[2]+Vector2(0,thick*2.4)])
		if thick==0.:
			spike[2] = Vector2(0,-2.)
		draw_colored_polygon(PackedVector2Array([spike[0]+pass_by[0],spike[1]+pass_by[0],spike[2]+pass_by[0]]),pass_by[2])
	draw_string(Ink.BOLD,Vector2(sheet.get_center().x-words.x*.5,sheet.get_center().y+_px*.36),_words,HORIZONTAL_ALIGNMENT_LEFT,-1,_px,Ink.INK)
	draw_set_transform(Vector2.ZERO)

func tall_bar() -> float:
	return BAR*smoothstep(0.,1.,bars)

## 붉은 도장이 쾅
func _draw_stamp() -> void:
	var u := clampf(_stamp_t/.14,0.,1.)
	var gone := 0.
	if closing:
		gone = 1.-clampf(_panel_t/.5,0.,1.)
	if gone>=1.:
		return
	var grow := lerpf(2.6,1.,u*u)+.05*exp(-maxf(0.,_stamp_t-.14)*12.)*sin(_stamp_t*60.)
	var red := Color(RED,u*(1.-gone))
	var paper := Color(1,.985,.94,.94*u*(1.-gone))
	var sizes := [66,104]
	var wide := 0.
	for k in _stamp.size():
		wide = maxf(wide,Ink.BOLD.get_string_size(_stamp[k],HORIZONTAL_ALIGNMENT_LEFT,-1,sizes[k]).x)
	draw_set_transform(Vector2(size.x*COLUMN,size.y*STAMP_AT),TILT,Vector2.ONE*grow)
	var box := Rect2(-wide*.5-40,-122,wide+80,244)
	draw_rect(Rect2(box.position+Vector2(6,9),box.size).grow(8),Color(Ink.INK,.30*u*(1.-gone)))
	draw_rect(box.grow(8),paper)
	draw_rect(box,red,false,11.)
	draw_rect(box.grow(-14),red,false,3.5)
	_middle(Ink.BOLD,_stamp[0],Vector2(0,-28),sizes[0],red)
	if _stamp.size()>1:
		_middle(Ink.BOLD,_stamp[1],Vector2(0,80),sizes[1],red)
	draw_set_transform(Vector2.ZERO)

## 기록 한 줄: 크림색 종이띠에 세 칸
func _draw_record() -> void:
	var strip := Rect2(0,4,WIDE,72)
	_panel.draw_rect(Rect2(strip.position+Vector2(4,5),strip.size).grow(3),Color(Ink.INK,.45))
	_panel.draw_rect(strip.grow(3),Ink.INK)
	_panel.draw_rect(strip,Color("#fff3cf"))
	for k: int in [1,2]:
		var x := WIDE/3.*k
		_panel.draw_dashed_line(Vector2(x,16),Vector2(x,66),Color("#caa35c"),1.5,5.)
