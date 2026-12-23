extends PanelContainer
class_name SettingsPanel
## ADR-035 설정 / 게임 메뉴 v3 (docs/references/settings_ui_spec.png)
## 다크 먹지 프레임(ui_settings_frame.png) + 세그먼트 토글(seg_on/off) + 노란 팝-잉크 볼륨 슬라이더.
##  화면·성능: 화면 모드(창/전체) · 해상도(3단) · 군집 밀도(3단)
##  사운드: 전체 / 배경음 / 효과음 0~100% (0% = 음소거)
##  하단: 영구 업그레이드 · 30종 도감 / 닫기(게임으로 돌아가기) / 타이틀 화면으로 · 게임 종료 (작게)

signal board_requested
signal close_requested
signal title_requested
signal quit_requested

const Ink = preload("res://scripts/ui/ink_ui.gd")
const Display = preload("res://scripts/ui/display_settings.gd")
const FRAME: Texture2D = preload("res://assets/ui/ui_settings_frame.png")
const SEG_ON: Texture2D = preload("res://assets/ui/ui_settings_seg_on.png")
const SEG_OFF: Texture2D = preload("res://assets/ui/ui_settings_seg_off.png")
const GRABBER: Texture2D = preload("res://assets/ui/ui_settings_slider_grabber.png")
const SIZE := Vector2(632, 642)

const SEGMENTS := {
	"window_mode": ["창모드", "전체화면"],
	"resolution": ["1280×720", "1600×900", "1920×1080"],
	"swarm_density": [],   # 이름은 GameState에서 (낮음 40% · 보통 75% · 높음 100%)
}
const VOLUMES := [["master_vol", "전체 음량"], ["bgm_vol", "배경음 (BGM)"], ["sfx_vol", "효과음 (SFX)"]]

var segs := {}            # key -> Array[Button]
var sliders := {}         # key -> HSlider
var values := {}          # key -> Label
var close_button: Button
var board_button: Button
var title_button: Button
var quit_button: Button

func _init() -> void:
	anchor_left = .5
	anchor_right = .5
	anchor_top = .5
	anchor_bottom = .5
	offset_left = -SIZE.x * .5
	offset_right = SIZE.x * .5
	offset_top = -SIZE.y * .5 + 6
	offset_bottom = SIZE.y * .5 + 6
	visible = false
	var frame := StyleBoxTexture.new()
	frame.texture = FRAME
	frame.content_margin_left = 44
	frame.content_margin_right = 44
	frame.content_margin_top = 52
	frame.content_margin_bottom = 34
	add_theme_stylebox_override("panel", frame)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	add_child(col)

	col.add_child(_section("화면 · 성능"))
	col.add_child(_seg_row("window_mode", "화면 모드", SEGMENTS.window_mode))
	col.add_child(_seg_row("resolution", "해상도", SEGMENTS.resolution))
	var dens: Array[String] = []
	for i in GameState.SWARM_DENSITY_NAMES.size():
		dens.append("%s %d%%" % [GameState.SWARM_DENSITY_NAMES[i], roundi(GameState.SWARM_DENSITY_SCALE[i] * 100)])
	col.add_child(_seg_row("swarm_density", "군집 밀도", dens))
	col.add_child(_section("사운드"))
	for v in VOLUMES:
		col.add_child(_slider_row(v[0], v[1]))
	col.add_child(_rule())

	board_button = Button.new()
	board_button.text = "영구 업그레이드 · 30종 도감"
	board_button.custom_minimum_size = Vector2(0, 56)
	Ink.choice_button(board_button, 18, 0)
	board_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	board_button.pressed.connect(func(): board_requested.emit())
	col.add_child(board_button)
	close_button = Button.new()
	close_button.text = "닫기  (게임으로 돌아가기)"
	close_button.custom_minimum_size = Vector2(0, 56)
	Ink.choice_button(close_button, 18, 0, true)
	close_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_button.pressed.connect(func(): close_requested.emit())
	col.add_child(close_button)
	# 잘못 누르지 않도록 낮고 어둡게. 둘 다 누르는 즉시 자동 저장한다.
	var leave := HBoxContainer.new()
	leave.add_theme_constant_override("separation", 12)
	col.add_child(leave)
	title_button = _quiet_button("타이틀 화면으로", Color(Ink.OFFWHITE, .72))
	title_button.pressed.connect(func(): title_requested.emit())
	leave.add_child(title_button)
	quit_button = _quiet_button("게임 종료", Color("#f0958c"))
	quit_button.pressed.connect(func(): quit_requested.emit())
	leave.add_child(quit_button)

	# 좌상단 노랑 제목 탭 · 우상단 ESC X
	var tab := Ink.label("게임 메뉴 · 설정", 19, Ink.INK)
	var tab_box := Ink.sheet(Ink.YELLOW, 0, 4, 3)
	tab_box.content_margin_left = 18
	tab_box.content_margin_right = 18
	tab_box.content_margin_top = 8
	tab_box.content_margin_bottom = 10
	tab.add_theme_stylebox_override("normal", tab_box)
	tab.position = Vector2(26, -26)
	add_child(tab)
	var esc := Button.new()
	esc.text = "ESC  X"
	Ink.dark_button(esc, 14, 8)
	esc.position = Vector2(SIZE.x - 120, 26)
	esc.pressed.connect(func(): close_requested.emit())
	add_child(esc)
	# PanelContainer가 자식을 꽉 채우지 않도록 오버레이 두 개는 직접 배치한다.
	sort_children.connect(func():
		tab.size = tab.get_minimum_size()
		tab.position = Vector2(26, -26)
		esc.size = esc.get_minimum_size()
		esc.position = Vector2(SIZE.x - esc.size.x - 34, 24)
	)

	GameState.settings_changed.connect(func(key: String, _v: Variant):
		sync(key)
		if key in ["window_mode", "resolution"]:
			Display.apply()
	)
	visibility_changed.connect(func():
		if visible:
			title_button.visible = not GameState.title_active
			for k in segs.keys() + sliders.keys():
				sync(k)
	)
	for k in segs.keys() + sliders.keys():
		sync(k)

func _quiet_button(text: String, ink: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 38
	Ink.dark_button(b, 15, 5)
	b.add_theme_stylebox_override("normal", Ink.sheet(Color("#262c3a"), 5, 0, 2))
	b.add_theme_color_override("font_color", ink)
	b.add_theme_color_override("font_focus_color", ink)
	return b

func _section(text: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.add_child(Ink.label(text, 13, Color("#FFCE34")))
	box.add_child(_rule())
	return box

func _rule() -> Control:
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, .1)
	line.custom_minimum_size = Vector2(0, 1)
	return line

func _row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := Ink.label(title, 17, Ink.OFFWHITE)
	l.custom_minimum_size = Vector2(150, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	return row

func _seg_style(tex: Texture2D) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tex
	s.texture_margin_left = 8
	s.texture_margin_right = 8
	s.texture_margin_top = 8
	s.texture_margin_bottom = 8
	s.content_margin_left = 10
	s.content_margin_right = 10
	return s

func _seg_row(key: String, title: String, names: Array) -> Control:
	var row := _row(title)
	var buttons: Array[Button] = []
	var width := 160.0 if names.size() == 2 else 110.0
	for i in names.size():
		var b := Button.new()
		b.text = str(names[i])
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(width, 40)
		b.add_theme_font_override("font", Ink.BOLD)
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_stylebox_override("normal", _seg_style(SEG_OFF))
		b.add_theme_stylebox_override("hover", _seg_style(SEG_OFF))
		b.add_theme_stylebox_override("pressed", _seg_style(SEG_ON))
		b.add_theme_stylebox_override("hover_pressed", _seg_style(SEG_ON))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.add_theme_color_override("font_color", Ink.OFFWHITE)
		b.add_theme_color_override("font_hover_color", Ink.YELLOW)
		b.add_theme_color_override("font_pressed_color", Ink.INK)
		b.add_theme_color_override("font_hover_pressed_color", Ink.INK)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var index := i
		b.pressed.connect(func():
			GameState.set_setting(key, index)
			sync(key)
			Sfx.play_ui_click()
		)
		row.add_child(b)
		buttons.append(b)
	segs[key] = buttons
	return row

func _slider_row(key: String, title: String) -> Control:
	var row := _row(title)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 1
	s.custom_minimum_size = Vector2(290, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.add_theme_icon_override("grabber", GRABBER)
	s.add_theme_icon_override("grabber_highlight", GRABBER)
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#242A38")
	track.border_color = Ink.INK
	track.set_border_width_all(2)
	track.set_corner_radius_all(6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#FFD440")
	fill.border_color = Ink.INK
	fill.set_border_width_all(2)
	fill.set_corner_radius_all(6)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	s.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	row.add_child(s)
	var pct := Ink.label("", 16, Color("#FFD440"))
	pct.custom_minimum_size = Vector2(52, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(pct)
	s.value_changed.connect(func(v: float):
		pct.text = "%d%%" % int(v)
		if int(GameState.get_setting(key)) != int(v):
			GameState.set_setting(key, int(v))
	)
	sliders[key] = s
	values[key] = pct
	return row

func sync(key: String) -> void:
	if segs.has(key):
		var on := int(GameState.get_setting(key))
		var buttons: Array = segs[key]
		for i in buttons.size():
			buttons[i].set_pressed_no_signal(i == on)
	elif sliders.has(key):
		var v := int(GameState.get_setting(key))
		sliders[key].set_value_no_signal(v)
		values[key].text = "%d%%" % v
