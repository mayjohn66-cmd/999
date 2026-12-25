extends Control
class_name ResultCard
## ADR-041: 시위 성공 · 실패 · 게임 오버 · 엔딩 공용 사선 스플릿 결산 카드.
## 왼쪽 = 사선 팝-잉크 판(노랑 / 실패 코랄)에 대형 마릿수, 오른쪽 = 다크 먹지에 핵심 수치 2개 ·
## 규모 비유 한 줄 · 종족 비율 바 · 버튼.

const UISkin = preload("res://scripts/ui_skin.gd")
const InkUI = preload("res://scripts/ui/ink_ui.gd")
const CORAL := Color("#E8544E")
const CREAM := Color("#FBF3DC")
const FACE := Vector2(940, 408)
const SPLIT := Vector2(410, 312)          # 사선의 위 · 아래 x
const NUMBER_ROOM := 236.
const BAR := Rect2(446, 178, 458, 20)
const KINDS := [["비둘기", Color("#FFD648")], ["참새", Color("#FF7A1A")], ["까마귀·갈매기", Color("#45C4F9")], ["고양이·쥐·유일", Color("#4FD79A")]]
const JOKES := [
	[100., "동네 편의점 앞을 점령할 정도예요"],
	[500., "구포구청 화단 3개를 꽉 채울 규모예요"],
	[3000., "구포구청 주차장 14개를 비둘기로 꽉 채울 규모예요"],
	[50000., "구포구 상공 위성지도가 회색으로 변하고 있어요"],
	[INF, "구청장님 혈압이 측정 불가 수준까지 올랐어요"],
]

var pill: Label
var number: Label
var caption: Label
var note: Label
var joke: Label
var stats: Array[Dictionary] = []   # {title, value} (Label)
var legend: Array[Label] = []
var cta: Button
var extra: Button
var shares: Array[float] = [0., 0., 0., 0.]
var _color := InkUI.YELLOW
var _echo: Label                    # 숫자 뒤 크림색 오프셋
var _tilted := Control.new()
var _unit: Label

func _init() -> void:
	anchor_left = .5
	anchor_right = .5
	anchor_top = .5
	anchor_bottom = .5
	offset_left = -FACE.x * .5
	offset_right = FACE.x * .5
	offset_top = -FACE.y * .5
	offset_bottom = FACE.y * .5
	pivot_offset = FACE * .5
	visible = false
	pill = _text("", 17, InkUI.YELLOW, Vector2(20, 18))
	pill.add_theme_stylebox_override("normal", InkUI.sheet(InkUI.SHEET, 9, 4))
	_tilted.position = Vector2(38, 238)
	_tilted.rotation_degrees = -5
	_tilted.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tilted)
	_echo = InkUI.label("", 84, CREAM, InkUI.NUMBER)
	number = InkUI.label("", 84, InkUI.INK, InkUI.NUMBER)
	_unit = InkUI.label("마리", 27, InkUI.INK)
	for l in [_echo, number, _unit]:
		_tilted.add_child(l)
	caption = _text("", 17, InkUI.INK, Vector2(32, 290))
	note = _text("", 15, InkUI.INK, Vector2(32, 316), InkUI.MEDIUM)
	for i in 2:
		var x := 446. + i * 230.
		stats.append({
			"title": _text("", 15, Color("#A9B0C0"), Vector2(x, 54), InkUI.MEDIUM),
			"value": _text("", 34, InkUI.OFFWHITE, Vector2(x, 76)),
		})
	joke = _text("", 17, InkUI.OFFWHITE, Vector2(446, 136))
	for i in 4:
		legend.append(_text("", 16, InkUI.OFFWHITE, Vector2(466 + (i % 2) * 230, 212 + (i / 2) * 31)))
	extra = _button(Rect2(446, 328, 166, 52), 17)
	InkUI.dark_button(extra, 17, 10)
	extra.add_theme_stylebox_override("normal", InkUI.sheet(Color("#2B3142"), 10, 4))
	cta = _button(Rect2(626, 328, 282, 52), 19)
	InkUI.dark_button(cta, 19, 10)
	cta.add_theme_stylebox_override("normal", InkUI.sheet(InkUI.YELLOW, 10, 4))
	cta.add_theme_stylebox_override("hover", InkUI.sheet(InkUI.YELLOW.lightened(.25), 10, 5, 3, -2))
	for k in ["font_color", "font_focus_color"]:
		cta.add_theme_color_override(k, InkUI.INK)
	visibility_changed.connect(_enter)

func _text(words: String, px: int, color: Color, at: Vector2, font: Font = InkUI.BOLD) -> Label:
	var l := InkUI.label(words, px, color, font)
	l.position = at
	add_child(l)
	return l

func _button(rect: Rect2, _px: int) -> Button:
	var b := Button.new()
	b.position = rect.position
	b.size = rect.size
	add_child(b)
	return b

static func joke_for(army: float) -> String:
	for j in JOKES:
		if army < j[0]:
			return j[1]
	return JOKES[-1][1]

## 군단 → [비둘기, 참새, 까마귀·갈매기, 고양이·쥐·유일]
static func count_kinds(army_counts: Dictionary) -> Array[float]:
	var out: Array[float] = [0., 0., 0., 0.]
	for c in IncData.CREATURES:
		var slot: int = {"pigeon": 0, "sparrow": 1, "crow": 2, "seagull": 2}.get(c.base, 3)
		if int(c.tier) >= 4:
			slot = 3
		out[slot] += float(army_counts.get(c.id, 0.))
	return out

## 2,623처럼 전부 적고, 칸을 넘으면 글자를 줄인다.
func fill(good: bool, status: String, army: float, left_note: String, pair: Array, button: String, stamps: int) -> void:
	_color = InkUI.YELLOW if good else CORAL
	pill.text = status
	pill.reset_size()
	pill.add_theme_color_override("font_color", InkUI.YELLOW if good else Color("#FF9A8F"))
	var words: String = IncData.fmt_target(army)
	var px := 84
	while px > 30 and InkUI.NUMBER.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > NUMBER_ROOM:
		px -= 2
	for l in [_echo, number]:
		l.text = words
		l.add_theme_font_size_override("font_size", px)
		l.reset_size()
		l.position = Vector2(0, -px * 1.12)
	_echo.position += Vector2(5, 5)
	_unit.reset_size()
	_unit.position = Vector2(InkUI.NUMBER.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 14, -px * .22 - 33)
	caption.text = "최종 동원 비둘기 군단"
	note.text = left_note
	for i in 2:
		stats[i].title.text = pair[i][0]
		stats[i].value.text = pair[i][1]
		stats[i].value.add_theme_color_override("font_color", pair[i][2])
	joke.text = joke_for(army)
	shares = count_kinds(GameState.army_counts)
	for i in 4:
		legend[i].text = "%s %s마리" % [KINDS[i][0], IncData.fmt_num(shares[i])]
	cta.text = button
	var c_px := 19
	while c_px > 13 and InkUI.BOLD.get_string_size(button, HORIZONTAL_ALIGNMENT_LEFT, -1, c_px).x > 254:
		c_px -= 1
	cta.add_theme_font_size_override("font_size", c_px)
	extra.text = "도장 쓰러 가기" + (" (%d)" % stamps if stamps > 0 else "")
	queue_redraw()

## 톡 튀어나오고, 숫자가 한 박자 늦게 찍힌다.
func _enter() -> void:
	if not visible or not is_inside_tree():
		return
	scale = Vector2.ONE * .94
	_tilted.scale = Vector2.ONE * 1.3
	_tilted.modulate.a = 0.
	var t := create_tween().set_parallel()
	t.tween_property(self, "scale", Vector2.ONE, .16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_tilted, "modulate:a", 1., .06).set_delay(.12)
	t.tween_property(_tilted, "scale", Vector2.ONE, .16).set_delay(.12).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)

func _draw() -> void:
	var all := Rect2(Vector2.ZERO, FACE)
	var plate := UISkin.flat(InkUI.INK, 12)
	draw_style_box(plate, Rect2(all.position + Vector2(9, 10), all.size))
	plate = UISkin.flat(InkUI.SHEET, 12)
	draw_style_box(plate, all)
	# 왼쪽 사선 판 (둥근 모서리 두 개 포함)
	var edge := PackedVector2Array([Vector2(SPLIT.x, 0), Vector2(SPLIT.y, FACE.y)])
	for corner in [[Vector2(12, FACE.y - 12), PI * .5], [Vector2(12, 12), PI]]:
		for i in 5:
			edge.append(corner[0] + Vector2.from_angle(corner[1] + i * PI / 8.) * 12.)
	draw_colored_polygon(edge, _color)
	for row in 4:
		for col in 21:
			var at := Vector2(20 + col * 14.3, FACE.y - 58 + row * 14.)
			if at.x < lerpf(SPLIT.x, SPLIT.y, at.y / FACE.y) - 14:
				draw_circle(at, 2.2 + row * .5, _color.darkened(.17))
	draw_line(Vector2(SPLIT.x, 0), Vector2(SPLIT.y, FACE.y), InkUI.INK, 5., true)
	# 종족 비율: 기운 조각들. 0보다 크면 아주 적어도 보이게 한다.
	var total: float = shares.reduce(func(a, b): return a + b, 0.)
	var shown := range(4).filter(func(i): return shares[i] > 0.)
	draw_colored_polygon(_slanted(BAR.position.x - 3, BAR.end.x + 3, 3), InkUI.INK)
	var room := BAR.size.x - 4. * maxi(0, shown.size() - 1) - 12. * shown.size()
	var x := BAR.position.x
	for i in shown:
		var w: float = 12. + room * shares[i] / total
		draw_colored_polygon(_slanted(x, x + w, 0), KINDS[i][1])
		x += w + 4.
	for i in 4:
		var dot := legend[i].position + Vector2(-13, 11)
		draw_circle(dot, 7., InkUI.INK)
		draw_circle(dot, 5., KINDS[i][1])
	var frame := UISkin.flat(Color.TRANSPARENT, 12, 0, InkUI.INK, 5)
	frame.draw_center = false
	draw_style_box(frame, all)
	# 우상단 마스킹테이프
	draw_set_transform(Vector2(FACE.x - 34, 8), deg_to_rad(13))
	draw_rect(Rect2(-48, -14, 96, 28), Color("#E3D9BC"))
	for s in [-1, 1]:
		draw_line(Vector2(s * 48, -14), Vector2(s * 48, 14), Color("#C9BD9B"), 2.)
	draw_set_transform(Vector2.ZERO)

func _slanted(x0: float, x1: float, grow: float) -> PackedVector2Array:
	var top := BAR.position.y - grow
	var low := BAR.end.y + grow
	return PackedVector2Array([Vector2(x0 + 5, top), Vector2(x1 + 5, top), Vector2(x1, low), Vector2(x0, low)])
