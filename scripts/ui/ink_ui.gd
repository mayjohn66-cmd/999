extends RefCounted
## ADR-033~036 공통 UI 문법: 다크 먹지(#1C212D) + 굵은 먹선(#0E0E12) + 노랑 호버/마스킹테이프(#FFD648)
## + 경기천년제목. 타이틀 메뉴 · 공원 [장비][메뉴] · 오픈 타이포 HUD · 대화창이 모두 이 파일만 쓴다.
## (스마트폰 구구마켓 · 302호 노트북은 현실 기기 패러디라 Pretendard / NanumGothic 유지)

const Paper = preload("res://scripts/paper_style.gd")
const BOLD: Font = preload("res://assets/fonts/GyeonggiTitle-Bold.ttf")
const MEDIUM: Font = preload("res://assets/fonts/GyeonggiTitle-Medium.ttf")
const NUMBER: Font = preload("res://assets/fonts/BlackHanSans-Regular.ttf")

const SHEET := Color("#1C212D")
const TRAY := Color("#1A1E2A")
const INK := Color("#0E0E12")
const YELLOW := Color("#FFD648")
const ORANGE := Color("#FF6B1A")
const PILL := Color("#FFCE34")
const OFFWHITE := Color("#F9F6EC")
const GREEN := Color("#2ECC71")
const RED := Color("#EE443A")

const CHOICE_NORMAL: Texture2D = preload("res://assets/ui/ui_dlg_choice_normal.png")
const CHOICE_HOVER: Texture2D = preload("res://assets/ui/ui_dlg_choice_hover.png")
const CHOICE_PRESSED: Texture2D = preload("res://assets/ui/ui_dlg_choice_pressed.png")

## 단색 종이 + 단단한(블러 없는) 오프셋 그림자. dy 양수 = 눌려 내려감.
static func sheet(color: Color, pad := 8, shadow := 3, width := 3, dy := 0, ink := INK) -> StyleBox:
	var box := Paper.new(color, pad, shadow, ink, width, dy)
	box.fibers = false
	box.shadow.bg_color = ink
	box.paper.set_corner_radius_all(4)
	box.shadow.set_corner_radius_all(4)
	return box

static func label(text: String, px: int, color := OFFWHITE, font: Font = BOLD) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	return l

## 그림에 숫자와 같은 검은 테두리를 둘러, 어떤 배경 위에서도 또렷하게 보이게 한다.
static func icon(on: CanvasItem, art: Texture2D, box: Rect2, wide := 2.6) -> void:
	for k in 12:
		var a := TAU*k/12.
		on.draw_texture_rect(art,Rect2(box.position+Vector2(cos(a),sin(a))*wide,box.size),false,INK)
	on.draw_texture_rect(art,box,false)

## 글쇠 그림: 흰 종이에 검은 글씨. 차지한 너비를 돌려준다.
static func key(on: CanvasItem, at: Vector2, words: String, a := 1.) -> float:
	var cap := Rect2(at,Vector2(key_wide(words),24.))
	on.draw_rect(Rect2(cap.position+Vector2(0,3),cap.size).grow(2.),Color(INK,a))
	on.draw_rect(cap.grow(2.),Color(INK,a))
	on.draw_rect(cap,Color(OFFWHITE,a))
	on.draw_string(BOLD,cap.position+Vector2(8,17),words,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color(INK,a))
	return cap.size.x

static func key_wide(words: String) -> float:
	return BOLD.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+16.

static func outline(l: Control, width: int, color := INK, shadow := 0) -> void:
	l.add_theme_color_override("font_outline_color", color)
	l.add_theme_constant_override("outline_size", width)
	if shadow > 0:
		l.add_theme_color_override("font_shadow_color", color)
		l.add_theme_constant_override("shadow_offset_x", shadow)
		l.add_theme_constant_override("shadow_offset_y", shadow)
		l.add_theme_constant_override("shadow_outline_size", width)

## 대화창 우상단 [로그][자동][스킵] · 공원 [장비][메뉴] 공용 다크 버튼.
## 호버 = 노랑 종이 + 2px 들림, 클릭 = 그림자 안으로 꾹.
static func dark_button(b: Button, px := 16, pad := 10) -> void:
	b.add_theme_font_override("font", BOLD)
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_constant_override("outline_size", 0)
	b.add_theme_stylebox_override("normal", sheet(SHEET, pad, 3))
	b.add_theme_stylebox_override("hover", sheet(YELLOW, pad, 4, 3, -2))
	b.add_theme_stylebox_override("pressed", sheet(YELLOW.darkened(.1), pad, 0, 3, 3))
	b.add_theme_stylebox_override("hover_pressed", sheet(YELLOW.darkened(.1), pad, 0, 3, 3))
	b.add_theme_stylebox_override("disabled", sheet(SHEET.lightened(.12), pad, 3))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", OFFWHITE)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_hover_pressed_color", INK)
	b.add_theme_color_override("font_focus_color", OFFWHITE)
	b.add_theme_color_override("font_disabled_color", Color(OFFWHITE, .45))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

## ui_dlg_choice_{normal,hover,pressed}.png 3상태. 그림자·테이프가 그림 안에 있어서
## 상태마다 종이 코어 위치가 다르다 → 콘텐츠 여백을 상태별로 맞춘다.
static func _choice_box(tex: Texture2D, core: Rect2i, pad_left: int) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = tex
	box.texture_margin_left = 22
	box.texture_margin_right = 22
	box.texture_margin_top = 18
	box.texture_margin_bottom = 18
	var w := 560.0
	var h := 72.0
	# 코어가 그림 안에서 차지하는 비율만큼 여백을 둔다 (9-slice 가장자리 기준).
	box.content_margin_left = core.position.x + pad_left
	box.content_margin_right = w - core.end.x + 12
	box.content_margin_top = core.position.y
	box.content_margin_bottom = h - core.end.y
	return box

const CORE_NORMAL := Rect2i(10, 8, 539, 56)
const CORE_HOVER := Rect2i(10, 4, 539, 56)
const CORE_PRESSED := Rect2i(16, 14, 536, 54)

static func choice_button(b: Button, px := 20, pad_left := 18, always_hot := false) -> void:
	b.add_theme_font_override("font", BOLD)
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_constant_override("outline_size", 0)
	var normal := _choice_box(CHOICE_HOVER if always_hot else CHOICE_NORMAL, CORE_HOVER if always_hot else CORE_NORMAL, pad_left)
	var hover := _choice_box(CHOICE_HOVER, CORE_HOVER, pad_left)
	var pressed := _choice_box(CHOICE_PRESSED, CORE_PRESSED, pad_left)
	var disabled := _choice_box(CHOICE_NORMAL, CORE_NORMAL, pad_left)
	disabled.modulate_color = Color(1, 1, 1, .55)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var rest := INK if always_hot else OFFWHITE
	b.add_theme_color_override("font_color", rest)
	b.add_theme_color_override("font_focus_color", rest)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_hover_pressed_color", INK)
	b.add_theme_color_override("font_disabled_color", Color(OFFWHITE, .4))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

## 획득/비용 칩: 정중앙 정렬 + 좌우 14px 패딩으로 글자 길이만큼 자동 확장.
## 획득은 반드시 '+' 접두, 비용은 '-' (ADR-034 [USER] 지정). 접두가 없으면 붙인다.
static func reward_chip(text: String, color: Color, px := 14) -> Label:
	var t := text.strip_edges()
	if not (t.begins_with("+") or t.begins_with("-") or t.contains("+")):
		t = "+" + t
	var chip := label(t, px, color)
	chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var box := StyleBoxFlat.new()
	box.bg_color = Color(INK, .72)
	box.border_color = color
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	chip.add_theme_stylebox_override("normal", box)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return chip
