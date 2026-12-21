extends Control

const UISkin = preload("res://scripts/ui_skin.gd")
const InkUI = preload("res://scripts/ui/ink_ui.gd")
## ADR-036: 정식 타이틀 Billigeon (Billion + Pigeon). 화면에는 영문 워드마크 + 빨간 도장만.
const GAME_TITLE := "BILLIGEON"
const STAMP := "999,999,999!"

signal settings_requested
var continue_button: Button
var _save_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var mark := Control.new()
	mark.name = "Wordmark"
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.position = Vector2(34,10)
	mark.size = Vector2(640,120)
	add_child(mark)
	var logo := _text(mark,GAME_TITLE,96,Color.WHITE,UISkin.TITLE)
	while logo.get_theme_font_size("font_size")>44 and logo.get_minimum_size().x>440:
		logo.add_theme_font_size_override("font_size",logo.get_theme_font_size("font_size")-2)
	_outline(logo,12,8)
	var number := _text(mark,STAMP,22,Color.WHITE,UISkin.TITLE)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.add_theme_stylebox_override("normal",UISkin.paper(Color("#e03131"),6,5,Color("#1e1e24"),3))
	number.size = Vector2(188,44)
	number.position = Vector2(logo.get_minimum_size().x-28,logo.get_minimum_size().y*.5+4)
	UISkin.tilt(number,-7.)

	# ADR-035: 대화창 선택지 3상태 PNG 그대로 · 경기천년제목 Bold.
	var stack := VBoxContainer.new()
	stack.name = "Tickets"
	stack.mouse_filter = MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation",12)
	add_child(stack)
	stack.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	stack.offset_left = -356
	stack.offset_right = -24
	stack.offset_top = -372
	stack.offset_bottom = -32
	var start := _ticket(stack,"시작하기",78,true)
	continue_button = _ticket(stack,"이어하기",64)
	_save_label = _text(continue_button,"",15,InkUI.YELLOW,InkUI.BOLD)
	_save_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var chip := StyleBoxFlat.new()
	chip.bg_color = Color(InkUI.INK,.35)
	chip.border_color = InkUI.YELLOW
	chip.set_border_width_all(2)
	chip.set_corner_radius_all(3)
	chip.content_margin_left = 12
	chip.content_margin_right = 12
	_save_label.add_theme_stylebox_override("normal",chip)
	continue_button.resized.connect(_place_save_chip)
	var config := _ticket(stack,"설정",64)
	var quit := _ticket(stack,"나가기",64)
	start.pressed.connect(GameState.start_new_game_from_title)
	continue_button.pressed.connect(GameState.continue_game_from_title)
	config.pressed.connect(func(): settings_requested.emit())
	quit.pressed.connect(func(): get_tree().quit())
	_save_label.text = _save_caption()
	_save_label.visible = _save_label.text != ""
	_place_save_chip.call_deferred()

func _place_save_chip() -> void:
	var s := _save_label.get_minimum_size()
	s.y = 30
	_save_label.size = s
	_save_label.position = Vector2(continue_button.size.x-s.x-30,(continue_button.size.y-s.y)*.5-1)

func _save_caption() -> String:
	if not GameState.has_saved_run:
		return "저장 기록 없음"
	# The live day resets to 1 on the title screen. Read only the display
	# value here; loading the run must remain an explicit Continue action.
	if GameState.save_enabled and FileAccess.file_exists(GameState.SAVE_PATH):
		var data = JSON.parse_string(FileAccess.get_file_as_string(GameState.SAVE_PATH))
		if data is Dictionary and data.has("total_day"):
			return "DAY %d"%maxi(1,int(data.total_day))
	return ""

func _text(parent: Control, words: String, px: int, ink: Color, font: Font) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.text = words
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",ink)
	parent.add_child(label)
	return label

func _outline(label: Label, width: int, shade: int) -> void:
	label.add_theme_color_override("font_outline_color",UISkin.INK)
	label.add_theme_constant_override("outline_size",width)
	label.add_theme_color_override("font_shadow_color",UISkin.INK)
	label.add_theme_constant_override("shadow_offset_x",shade/2)
	label.add_theme_constant_override("shadow_offset_y",shade)
	label.add_theme_constant_override("shadow_outline_size",width-1)

func _ticket(stack: Control, words: String, height: float, start := false) -> Button:
	var button := Button.new()
	button.text = ("    " if start else "") + words
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0,height)
	InkUI.choice_button(button,30 if start else 22,24,start)
	stack.add_child(button)
	if start:
		button.draw.connect(func():
			var down := button.get_draw_mode()==BaseButton.DRAW_PRESSED
			var cy := height*.5+(4. if down else -2.)
			var x := 34.+(4. if down else 0.)
			button.draw_colored_polygon(PackedVector2Array([Vector2(x,cy-12),Vector2(x,cy+12),Vector2(x+20,cy)]),UISkin.SEAL)
		)
	return button
