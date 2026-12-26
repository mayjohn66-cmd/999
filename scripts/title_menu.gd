extends Control

const UISkin = preload("res://scripts/ui_skin.gd")
const InkUI = preload("res://scripts/ui/ink_ui.gd")
## ADR-036: 정식 타이틀 Billigeon (Billion + Pigeon). 화면에는 로고 그림 + 빨간 도장만.
## 로고는 기획의 원본(docs/ui_assets)을 tools/build_title_logo.py가 다듬은 것이다.
const Logo = preload("res://assets/ui/ui_title_logo.png")
const LOGO_WIDTH := 520.
const STAMP := "1,000,000,000!"

signal settings_requested
var wordmark := Control.new()
var continue_button: Button
var _save_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	wordmark.name = "Wordmark"
	wordmark.mouse_filter = MOUSE_FILTER_IGNORE
	wordmark.position = Vector2(20,14)
	add_child(wordmark)
	var logo := TextureRect.new()
	logo.name = "Logo"
	logo.mouse_filter = MOUSE_FILTER_IGNORE
	logo.texture = Logo
	logo.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # 작게 그려도 점무늬가 뭉개지지 않는다
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.size = Vector2(LOGO_WIDTH,LOGO_WIDTH*Logo.get_height()/Logo.get_width())
	wordmark.add_child(logo)
	var number := _text(wordmark,STAMP,22,Color.WHITE,UISkin.TITLE)
	number.name = "Stamp"
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.add_theme_stylebox_override("normal",UISkin.paper(Color("#e03131"),6,5,Color("#1e1e24"),3))
	number.size = Vector2(212,44)
	number.position = Vector2(LOGO_WIDTH-number.size.x-8,logo.size.y-34)   # 기울어진 글자 아래의 빈자리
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

## 저장된 판의 새 수만 읽는다. 불러오는 일은 [이어하기]를 눌렀을 때만 한다.
func _save_caption() -> String:
	var data := GameState.read_save()
	return "저장 기록 없음" if data.is_empty() else IncData.fmt_birds(int(str(data.get("pigeons","0"))))

func _text(parent: Control, words: String, px: int, ink: Color, font: Font) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.text = words
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",ink)
	parent.add_child(label)
	return label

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
