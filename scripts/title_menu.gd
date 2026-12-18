extends Control

const UISkin = preload("res://scripts/ui_skin.gd")
const GAME_TITLE := "구구단"
const SUBTITLE := "쉬었음 청년의 한 달 구포구청 정복기"

signal settings_requested
var continue_button: Button
var hint: Label
var _save_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var mark := Control.new()
	mark.name = "Wordmark"
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.position = Vector2(39,20)
	mark.size = Vector2(542,166)
	add_child(mark)
	var logo := _text(mark,GAME_TITLE,106,Color.WHITE,UISkin.TITLE)
	while logo.get_theme_font_size("font_size")>44 and logo.get_minimum_size().x>365:
		logo.add_theme_font_size_override("font_size",logo.get_theme_font_size("font_size")-2)
	_outline(logo,12,8)
	var number := _text(mark,"999,999,999!",22,Color.WHITE,UISkin.TITLE)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.add_theme_stylebox_override("normal",UISkin.paper(Color("#e03131"),6,5,Color("#bf2222"),1))
	number.size = Vector2(179,43)
	number.position = Vector2(logo.get_minimum_size().x+19,25)
	UISkin.tilt(number,-7.)
	var subtitle := _text(mark,SUBTITLE,24,Color.WHITE,UISkin.BODY)
	subtitle.position = Vector2(3,116)
	_outline(subtitle,4,3)

	var stack := Control.new()
	stack.name = "Tickets"
	stack.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(stack)
	stack.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	stack.position -= Vector2(348,367)
	stack.size = Vector2(310,334)
	var start := _ticket(stack,"시작하기",0,87,-1.45,Color("#ffe066"),true)
	continue_button = _ticket(stack,"이어하기",101,68,1.27,Color("#faf1dc"))
	_save_label = _text(continue_button,"",16,Color("#615441"),UISkin.BODY)
	_save_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_save_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_save_label.position = Vector2(146,1)
	_save_label.size = Vector2(135,65)
	var config := _ticket(stack,"설정",183,65,-.8,Color("#f8eccf"))
	var quit := _ticket(stack,"나가기",262,65,1.07,Color("#eadcc3"))
	start.pressed.connect(GameState.start_new_game_from_title)
	continue_button.pressed.connect(GameState.continue_game_from_title)
	config.pressed.connect(func(): settings_requested.emit())
	quit.pressed.connect(func(): get_tree().quit())
	hint = _text(self,"광장 클릭  ·  심심풀이 빵 던지기",19,Color.WHITE,UISkin.BODY)
	hint.name = "ThrowHint"
	hint.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	hint.offset_left = 32
	hint.offset_right = 337
	hint.offset_top = -76
	hint.offset_bottom = -31
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_stylebox_override("normal",UISkin.box(Color("#241b17c9"),0,5,0,Color.TRANSPARENT,0))
	_save_label.text = _save_caption()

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

func _ticket(stack: Control, words: String, y: float, height: float, angle: float, color: Color, start := false) -> Button:
	var button := Button.new()
	button.text = words
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size = Vector2(310,height)
	button.position = Vector2(0,y)
	button.add_theme_font_override("font",UISkin.TITLE if start else UISkin.BODY)
	button.add_theme_font_size_override("font_size",34 if start else 28)
	button.add_theme_constant_override("outline_size",0)
	UISkin.button(button,color,9,UISkin.SEAL if start else UISkin.PEN)
	for key in ["normal","hover","pressed","hover_pressed","disabled"]:
		button.get_theme_stylebox(key).content_margin_left = 75 if start else 26
	stack.add_child(button)
	UISkin.tilt(button,angle)
	if start:
		button.draw.connect(func():
			var down := button.get_draw_mode()==BaseButton.DRAW_PRESSED
			var cy := height*.5+(3. if down else (-2. if button.is_hovered() else 0.))
			button.draw_colored_polygon(PackedVector2Array([Vector2(32,cy-17),Vector2(32,cy+17),Vector2(60,cy)]),UISkin.SEAL)
		)
		UISkin.tape(button,.83,68,7,20)
	return button
