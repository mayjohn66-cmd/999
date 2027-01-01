extends RefCounted
## 화면 글씨의 공용 글꼴과 색. 모양(사선 패널 · 단추 · 이름표)은 comic.gd가 그린다.
## 스마트폰 구구마켓은 진짜 앱처럼 보이게 따로 Pretendard를 쓴다 (font_scope.gd).

const BOLD: Font = preload("res://assets/fonts/GyeonggiTitle-Bold.ttf")
const MEDIUM: Font = preload("res://assets/fonts/GyeonggiTitle-Medium.ttf")
const NUMBER: Font = preload("res://assets/fonts/BlackHanSans-Regular.ttf")

const SHEET := Color("#1C212D")
const INK := Color("#0E0E12")
const YELLOW := Color("#FFD648")
const ORANGE := Color("#FF6B1A")
const OFFWHITE := Color("#F9F6EC")
const GREEN := Color("#2ECC71")
const RED := Color("#EE443A")

static func label(text: String, px: int, color := OFFWHITE, font: Font = BOLD) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	return l

static func outline(l: Control, width: int, color := INK, shadow := 0) -> void:
	l.add_theme_color_override("font_outline_color", color)
	l.add_theme_constant_override("outline_size", width)
	if shadow > 0:
		l.add_theme_color_override("font_shadow_color", color)
		l.add_theme_constant_override("shadow_offset_x", shadow)
		l.add_theme_constant_override("shadow_offset_y", shadow)
		l.add_theme_constant_override("shadow_outline_size", width)
