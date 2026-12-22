extends PanelContainer
class_name ResultCard
## ADR-039 (피크엔드): 시위 결과 · 게임 오버 · 엔딩 공용. 다크 먹지 프레임 + 큰 제목 띠 +
## 굵은 숫자 3칸 + 유쾌한 한 줄 + 큰 노란 버튼 1개 (보조 버튼은 작고 어둡게).

const UISkin = preload("res://scripts/ui_skin.gd")
const InkUI = preload("res://scripts/ui/ink_ui.gd")
const BLUE := Color("#5BC0FF")

var headline: Label
var cells: Array[Dictionary] = []   # {title, value, unit} (Label)
var line: Label
var cta: Button
var extra: Button
var seal: Label
var _band: PanelContainer

func _init() -> void:
	add_theme_stylebox_override("panel", InkUI.sheet(InkUI.SHEET, 20, 7, 5))
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -340
	offset_right = 340
	offset_top = -210
	offset_bottom = 210
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	_band = PanelContainer.new()
	v.add_child(_band)
	headline = InkUI.label("", 28, Color.WHITE)
	headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_band.add_child(headline)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	for i in 3:
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_stretch_ratio = 1.0
		p.custom_minimum_size = Vector2(0, 122)
		p.add_theme_stylebox_override("panel", UISkin.flat(Color("#262C3B"), 8, 12, InkUI.INK, 3))
		row.add_child(p)
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 2)
		p.add_child(c)
		var t := InkUI.label("", 15, Color("#A9B0C0"), InkUI.MEDIUM)
		var n := InkUI.label("", 42, InkUI.YELLOW, InkUI.NUMBER)
		n.clip_text = true
		n.size_flags_vertical = Control.SIZE_EXPAND_FILL
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var u := InkUI.label("", 15, InkUI.OFFWHITE, InkUI.MEDIUM)
		for l in [t, n, u]:
			c.add_child(l)
		cells.append({"title": t, "value": n, "unit": u})
	line = InkUI.label("", 21, InkUI.OFFWHITE, InkUI.MEDIUM)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(line)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	v.add_child(foot)
	extra = Button.new()
	extra.custom_minimum_size = Vector2(170, 64)
	InkUI.dark_button(extra, 16, 10)
	extra.visible = false
	foot.add_child(extra)
	cta = Button.new()
	cta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cta.custom_minimum_size.y = 64
	InkUI.dark_button(cta, 24, 10)
	cta.add_theme_stylebox_override("normal", InkUI.sheet(InkUI.YELLOW, 10, 4))
	cta.add_theme_stylebox_override("hover", InkUI.sheet(InkUI.YELLOW.lightened(.25), 10, 5, 3, -2))
	for k in ["font_color", "font_focus_color"]:
		cta.add_theme_color_override(k, InkUI.INK)
	foot.add_child(cta)
	# 도장은 제목 띠 오른쪽 위에 걸쳐 찍힌다 (컨테이너 배치 밖)
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	seal = UISkin.seal(88, "승인", -11.0)
	seal.visible = false
	layer.add_child(seal)

## stats: [[제목, 값, 단위, 색] ×3]
func fill(title: String, band: Color, stats: Array, words: String, button: String, stamp := "") -> void:
	headline.text = title
	var box := UISkin.flat(band, 6, 10, InkUI.INK, 3)
	_band.add_theme_stylebox_override("panel", box)
	headline.add_theme_color_override("font_color", InkUI.INK if band.get_luminance() > .45 else Color.WHITE)
	for i in 3:
		var c: Dictionary = cells[i]
		c.title.text = stats[i][0]
		c.value.text = stats[i][1]
		c.unit.text = stats[i][2]
		c.value.add_theme_color_override("font_color", stats[i][3])
		# 9자리 군단도 칸 안에 들어가게 글자 크기를 줄인다
		var px := 42
		while px > 20 and InkUI.NUMBER.get_string_size(stats[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 176:
			px -= 2
		c.value.add_theme_font_size_override("font_size", px)
	line.text = words
	cta.text = button
	seal.text = stamp
	seal.visible = stamp != ""
	seal.position = Vector2(560, -52)
