extends Control
class_name SettingsPanel
## 설정 · 일시정지(Esc) 창 (v7.16). 기획이 준 사선 만화 프레임(ui_settings_frame.png) 안에 꼭 쓰는 것만 둔다:
## 배경음 · 효과음 · 마우스 빠르기 · 화면 모드 · 화면에 보이는 새, 그리고 [계속하기] [타이틀로].
## 창 크기는 창 모서리를 끌어 바꾸면 그대로 기억한다.

signal close_requested
signal title_requested

const Comic = preload("res://scripts/ui/comic.gd")
const Ink = preload("res://scripts/ui/ink_ui.gd")
const Display = preload("res://scripts/ui/display_settings.gd")
const FRAME: Texture2D = preload("res://assets/ui/ui_settings_frame.png")
const GRABBER: Texture2D = preload("res://assets/ui/ui_settings_slider_grabber.png")
const K := 1.16                   # 프레임 그림 → 화면
const BAND := Vector2(375,77)     # 남색 제목 띠의 가운데와 기울기 (그림의 픽셀)
const TILT := -.0626
const LEFT := [Vector2(59,134),Vector2(23,421)]          # 크림색 바탕의 왼쪽 선과 오른쪽 선
const RIGHT := [Vector2(676,95),Vector2(625,421)]
const TOP := 160.0                # 첫 줄의 가운데 높이와 줄 사이
const STEP := 41.0
const FOOT := 384.0               # 단추 줄

var segs := {}                    # 설정 → 단추들
var sliders := {}                 # 설정 → HSlider
var values := {}                  # 설정 → 오른쪽의 %
var close_button: Button
var title_button: Button
var _sheet := Control.new()
var _resized := Timer.new()

func _init() -> void:
	name = "Settings"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP              # 창 뒤의 광장은 눌리지 않는다
	hide()
	_sheet.name = "Sheet"
	_sheet.mouse_filter = MOUSE_FILTER_IGNORE
	_sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sheet.size = FRAME.get_size()*K
	_sheet.position = (Comic.SCREEN-_sheet.size)*.5
	_sheet.pivot_offset = _sheet.size*.5
	_sheet.draw.connect(_draw_sheet)
	add_child(_sheet)
	_slider("bgm_vol",0,"배경음")
	_slider("sfx_vol",1,"효과음")
	_slider("look_speed",2,"마우스 빠르기")
	_segments("window_mode",3,"화면 모드",["창 모드","전체 화면"])
	_segments("swarm_density",4,"화면에 보이는 새",["적게","보통","많이"])
	close_button = _button("계속하기",Ink.YELLOW,21)
	close_button.pressed.connect(func() -> void: close_requested.emit())
	close_button.draw.connect(_draw_key)
	title_button = _button("타이틀로",Comic.WHITE,18)
	title_button.pressed.connect(func() -> void: title_requested.emit())
	_resized.one_shot = true
	_resized.wait_time = .5
	_resized.timeout.connect(Display.remember)
	add_child(_resized)

func _ready() -> void:
	get_window().size_changed.connect(func() -> void: _resized.start())
	GameState.settings_changed.connect(func(key: String, _v: Variant) -> void:
		sync(key)
		if key=="window_mode":
			Display.apply())
	visibility_changed.connect(_on_shown)
	_on_shown()

func _on_shown() -> void:
	for key: String in segs.keys()+sliders.keys():
		sync(key)
	title_button.visible = not GameState.title_active
	close_button.text = "닫기" if GameState.title_active else "계속하기"
	var wide := _edge(RIGHT,FOOT)-_edge(LEFT,FOOT)-72.
	var left := _edge(LEFT,FOOT)+36.
	var main := wide if GameState.title_active else wide*.60
	close_button.position = Vector2(left,FOOT-22.)*K
	close_button.size = Vector2(main,46.)*K
	title_button.position = Vector2(left+main+14.,FOOT-22.)*K
	title_button.size = Vector2(wide-main-14.,46.)*K
	_sheet.queue_redraw()
	if visible:
		_sheet.scale = Vector2.ONE*.93
		create_tween().tween_property(_sheet,"scale",Vector2.ONE,.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## 그 높이에서 바탕의 왼쪽이나 오른쪽 끝 (그림의 픽셀)
static func _edge(line: Array, y: float) -> float:
	return remap(y,line[0].y,line[1].y,line[0].x,line[1].x)

func _row(i: int) -> Vector3:                          # [왼쪽, 오른쪽, 가운데 높이]
	var y := TOP+STEP*i
	return Vector3(_edge(LEFT,y)+34.,_edge(RIGHT,y)-34.,y)

func _label(words: String, i: int) -> void:
	var row := _row(i)
	var text := Ink.label(words,18,Comic.BLACK)
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.position = Vector2(row.x,row.z-18.)*K
	text.size = Vector2(190.,36.)*K
	_sheet.add_child(text)

func _slider(key: String, i: int, words: String) -> void:
	_label(words,i)
	var row := _row(i)
	var bar := HSlider.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.step = 1
	for what: Array in [["slider",Comic.NAVY],["grabber_area",Ink.YELLOW],["grabber_area_highlight",Ink.YELLOW]]:
		bar.add_theme_stylebox_override(what[0],Comic.Slab.make(what[1],Comic.BLACK,Vector2(0,8),Vector2(3,3) if what[0]=="slider" else Vector2.ZERO,Vector2.ZERO,5.,3.))
	bar.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	for what in ["grabber","grabber_highlight"]:
		bar.add_theme_icon_override(what,GRABBER)
	bar.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	bar.position = Vector2(row.x+176.,row.z-15.)*K
	bar.size = Vector2(row.y-row.x-176.-58.,30.)*K
	_sheet.add_child(bar)
	var much := Ink.label("",17,Comic.BLACK)
	much.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	much.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	much.position = Vector2(row.y-54.,row.z-18.)*K
	much.size = Vector2(54.,36.)*K
	_sheet.add_child(much)
	bar.value_changed.connect(func(v: float) -> void:
		much.text = "%d%%"%int(v)
		GameState.set_setting(key,int(v)))
	sliders[key] = bar
	values[key] = much

func _segments(key: String, i: int, words: String, names: Array) -> void:
	_label(words,i)
	var row := _row(i)
	var full := row.y-row.x-176.
	var one := (full-8.*(names.size()-1))/names.size()
	var list: Array[Button] = []
	for k in names.size():
		var b := Button.new()
		b.text = names[k]
		b.toggle_mode = true
		Comic.button(b,Comic.WHITE,Comic.BLACK,16,Vector2(8,4),Comic.BLACK,7.)
		for what in ["pressed","hover_pressed"]:          # 고른 것은 노랑으로 눌려 있다
			b.add_theme_stylebox_override(what,Comic.Slab.make(Ink.YELLOW,Comic.BLACK,Vector2(8,4),Vector2(3,3),Vector2.ZERO,7.,3.))
		b.add_theme_stylebox_override("normal",Comic.Slab.make(Comic.WHITE,Comic.BLACK,Vector2(8,4),Vector2.ZERO,Vector2.ZERO,7.,2.5))
		b.add_theme_stylebox_override("hover",Comic.Slab.make(Color("#fff1b8"),Comic.BLACK,Vector2(8,4),Vector2.ZERO,Vector2.ZERO,7.,2.5))
		b.position = Vector2(row.x+176.+(one+8.)*k,row.z-15.)*K
		b.size = Vector2(one,30.)*K
		b.pressed.connect(func() -> void:
			GameState.set_setting(key,k)
			sync(key)
			Sfx.play_ui_click())
		_sheet.add_child(b)
		list.append(b)
	segs[key] = list

func _button(words: String, tone: Color, px: int) -> Button:
	var b := Button.new()
	b.text = words
	Comic.button(b,tone,Comic.BLACK,px,Vector2(18,8),Comic.BLACK,10.)
	_sheet.add_child(b)
	return b

## [계속하기] 글 옆의 글쇠 이름표
func _draw_key() -> void:
	var push := Vector2(4,4) if close_button.button_pressed else Vector2(-2,-2) if close_button.is_hovered() else Vector2.ZERO
	var x := (close_button.size.x+Comic.wide(Ink.BOLD,close_button.text,21))*.5+12.
	var key := Rect2(Vector2(x,close_button.size.y*.5-10.)+push,Vector2(36,20))
	close_button.draw_rect(key,Comic.BLACK)
	Comic.write(close_button,Ink.BOLD,"ESC",key.get_center().x-Comic.wide(Ink.BOLD,"ESC",12)*.5,key.get_center().y,12,Color.WHITE)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(0,0,0,.45))

func _draw_sheet() -> void:
	_sheet.draw_texture_rect(FRAME,Rect2(Vector2.ZERO,_sheet.size),false)
	var words := "설정" if GameState.title_active else "일시정지"
	_sheet.draw_set_transform(BAND*K,TILT)
	Comic.shout(_sheet,Ink.BOLD,words,Vector2(-Comic.wide(Ink.BOLD,words,29)*.5,0.),29,Ink.YELLOW,7,Vector2(3,3))
	_sheet.draw_set_transform(Vector2.ZERO)

func sync(key: String) -> void:
	if segs.has(key):
		var on := int(GameState.get_setting(key))
		for i in segs[key].size():
			segs[key][i].set_pressed_no_signal(i==on)
	elif sliders.has(key):
		var v := int(GameState.get_setting(key))
		sliders[key].set_value_no_signal(v)
		values[key].text = "%d%%"%v
