extends Control
## 타이틀 화면의 겉모습 (v7.6 · docs/references/title_screen_spec.png): 만화 프레임 · 로고 · 사선 단추 · DEMO 이름표.
## 뒤의 3D 광장과 아무 데나 누르면 빵을 던지는 일은 main과 title_plaza.gd가 맡는다.
## 로고는 기획의 원본(docs/ui_assets)을 tools/build_title_logo.py가 다듬은 것이다.

signal settings_requested

const Comic = preload("res://scripts/ui/comic.gd")
const Ink = preload("res://scripts/ui/ink_ui.gd")
const Logo = preload("res://assets/ui/ui_title_logo.png")
const LOGO := Rect2(30,22,470,0)          # 높이는 그림의 비율대로
const K := 1280./1440.                    # 시안의 좌표 → 화면
const MARGIN := 9.0                       # 하얀 여백과 먹선 (시안의 크기)
const LINE := 6.0
const LEFT := 55.0                        # 단추들의 왼쪽과 맨 아랫단추의 바닥 (시안의 자리)
const FLOOR := 751.0
const GAP := 15.0
const SURE := 3.5                         # [새로 시작]을 다시 누르기를 기다리는 시간

var wordmark := Control.new()
var buttons: Array[Button] = []           # 위에서부터
var continue_button: Button               # 저장이 없으면 없다
var _fresh: Button                        # 저장이 있을 때의 [새로 시작]
var _asked := 0.0                         # 한 번 눌러 되묻는 중이면 남은 시간

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	wordmark.name = "Wordmark"
	wordmark.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(wordmark)
	var logo := TextureRect.new()
	logo.name = "Logo"
	logo.mouse_filter = MOUSE_FILTER_IGNORE
	logo.texture = Logo
	logo.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # 작게 그려도 점무늬가 뭉개지지 않는다
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.position = LOGO.position
	logo.size = Vector2(LOGO.size.x,LOGO.size.x*Logo.get_height()/Logo.get_width())
	wordmark.add_child(logo)
	var data := GameState.read_save()
	if data.is_empty():
		_add("게임 시작",GameState.start_new_game_from_title,true)
	else:
		continue_button = _add("이어하기",GameState.continue_game_from_title,true,_save_caption(data))
		_fresh = _add("새로 시작",_ask)
	_add("설정",func() -> void: settings_requested.emit())
	_add("종료",func() -> void: get_tree().quit())
	_line_up()

## 저장한 날. 불러오는 일은 [이어하기]를 눌렀을 때만 한다.
static func _save_caption(data: Dictionary) -> String:
	return "" if data.is_empty() else "DAY %d"%maxi(1,int(data.get("day",1)))

func _add(words: String, act: Callable, main := false, note := "") -> Button:
	var last := words=="종료"
	var button := Button.new()
	button.name = "Menu%d"%(buttons.size()+1)
	button.text = words
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	Comic.button(button,Ink.YELLOW if main else Color("#1e293b") if last else Comic.WHITE,Color.WHITE if last else Comic.BLACK,27 if main else 21,Vector2(32,10),Comic.BLACK,11.)
	button.size = Vector2(315 if main else 290,77 if main else 66)*K
	button.pressed.connect(act)
	if main:
		button.draw.connect(_draw_arrow.bind(button,note))
	add_child(button)
	buttons.append(button)
	return button

## 맨 아랫단추의 자리를 지키고 위로 쌓는다.
func _line_up() -> void:
	var y := FLOOR
	for i in range(buttons.size()-1,-1,-1):
		buttons[i].position = Vector2(LEFT*K,y*K-buttons[i].size.y)
		y -= buttons[i].size.y/K+GAP

## 첫 단추의 오른쪽 세모. 저장이 있으면 그 앞에 며칠째인지 적는다.
func _draw_arrow(button: Button, note: String) -> void:
	var push := Vector2(4,4) if button.button_pressed else Vector2(-2,-2) if button.is_hovered() else Vector2.ZERO
	var at := Vector2(button.size.x-44.,button.size.y*.5)+push
	button.draw_colored_polygon(PackedVector2Array([at+Vector2(-6,-8),at+Vector2(7,0),at+Vector2(-6,8)]),Comic.BLACK)
	if note!="":
		var w := Comic.wide(Ink.BOLD,note,14)+18.
		var chip := Rect2(at+Vector2(-20.-w,-13.),Vector2(w,26.))
		button.draw_rect(chip,Comic.BLACK)
		Comic.write(button,Ink.BOLD,note,chip.position.x+9.,chip.get_center().y,14,Ink.YELLOW)

## 새로 시작하면 저장이 지워지므로 한 번 되묻는다.
func _ask() -> void:
	if _asked>0.:
		_asked = 0.
		GameState.start_new_game_from_title()
		return
	_asked = SURE
	_fresh.text = "저장을 지우고 새로 시작?"
	_fresh.add_theme_font_size_override("font_size",17)

func _process(delta: float) -> void:
	if _asked>0.:
		_asked -= delta
		if _asked<=0.:
			_fresh.text = "새로 시작"
			_fresh.add_theme_font_size_override("font_size",21)

## 왼쪽의 옅은 그늘 → 하얀 여백과 굵은 먹선 → 오른쪽 아래의 이름표
func _draw() -> void:
	var full := size
	var shade := Color(0,0,0,.42)
	var far := 520.*K
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(far,0),Vector2(far,full.y),Vector2(0,full.y)]),
		PackedColorArray([shade,Color(shade,0),Color(shade,0),shade]))
	var outer := Rect2(Vector2.ZERO,full)
	var page := outer.grow(-MARGIN*K)
	var inner := page.grow(-LINE*K)
	_ring(outer,page,Color.WHITE)
	_ring(page,inner,Comic.BLACK)
	var words := "DEMO v0.9"
	var box := Rect2(Vector2(1306,752)*K,Vector2(105,35)*K)
	Comic.panel(self,Comic.slab(box,5.),Comic.BLACK,Color.WHITE,2.5,Vector2(3,3))
	Comic.write(self,Ink.BOLD,words,box.get_center().x-Comic.wide(Ink.BOLD,words,12)*.5,box.get_center().y,12,Color.WHITE)

func _ring(out: Rect2, hole: Rect2, tone: Color) -> void:
	draw_rect(Rect2(out.position,Vector2(out.size.x,hole.position.y-out.position.y)),tone)
	draw_rect(Rect2(Vector2(out.position.x,hole.end.y),Vector2(out.size.x,out.end.y-hole.end.y)),tone)
	draw_rect(Rect2(Vector2(out.position.x,hole.position.y),Vector2(hole.position.x-out.position.x,hole.size.y)),tone)
	draw_rect(Rect2(Vector2(hole.end.x,hole.position.y),Vector2(out.end.x-hole.end.x,hole.size.y)),tone)
