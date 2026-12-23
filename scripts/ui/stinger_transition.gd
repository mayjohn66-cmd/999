extends CanvasLayer
class_name StingerTransition
## ADR-041: 팝-잉크 스팅어 2종.
##  · 일반 이동(공원 · 302호): 사선 셔터 두 짝이 양옆에서 가운데로 철컥 맞물렸다가 다시 갈라진다.
##    시안 docs/references/stinger_transition_spec.png
##  · 시위 출격: 만화 폭발 모양 구멍이 엠블럼으로 조여들고, 다시 팡 터지듯 열린다.
##    시안 docs/references/stinger_rally_spec.png
## 가운데 연출은 같다: 1박 엠블럼 + 칩, 2박 위치 카드가 도장처럼 쾅.
##
## 게임 규칙은 기다리지 않는다: phase_changed가 온 순간 직전 화면을 한 장 찍어 그 위를 덮으므로,
## 새 화면은 판 뒤에서 이미 준비된다. 헤드리스(자동 테스트)에서는 아무것도 하지 않는다.

const InkUI = preload("res://scripts/ui/ink_ui.gd")
const FONT: Font = preload("res://assets/fonts/Paperlogy-9Black.ttf")
const EMBLEM: Texture2D = preload("res://assets/ui/ui_stinger_emblem.png")
const TEXT := Color("#101218")

const CORAL := Color("#E8544E")

const OPEN := .56        # 일반 이동이 열리기 시작하는 시각
const RALLY_OPEN := .66  # 시위 출격이 열리기 시작하는 시각
## closed 다 덮임 · beat_1 엠블럼+칩 · beat_2 위치 카드 · leave 가운데 요소 퇴장 · slam 카드 크기(떨어질 때, 눌릴 때) · shake 착지 진동(px)
const MOVE := {"closed": .20, "open": OPEN, "length": .78, "beat_1": .18, "beat_2": .30, "leave": .52, "slam": [1.38, .96], "shake": 2.}
const RALLY := {"closed": .22, "open": RALLY_OPEN, "length": .90, "beat_1": .20, "beat_2": .32, "leave": .62, "slam": [1.45, .94], "shake": 4.}
const BEAT_2_PLAIN := .26   # 날짜 칩이 없을 때의 2박
const LAND := .11        # 위치 카드가 내려꽂히는 시간

const LEAN := .136       # 판 가장자리 기울기 (시안: 720px 높이에 98px)
const SIDE := 116.       # 다 덮였을 때 양옆에 남는 색 띠의 폭 (화면 중간 높이)
const TEETH := 14        # 폭발 구멍의 뾰족한 끝 수
const RIM := 54.         # 폭발 구멍 둘레의 코랄 테

var time := -1.          # 0 미만 = 쉬는 중
var instant := DisplayServer.get_name() == "headless"
var _words := ""
var _day := ""
var _before: Texture2D
var _last_phase := -1
var _from_title := false
var _landed := false
var _met := false
var _rally := false
var _t := MOVE

var _back := Control.new()       # 직전 화면
var _left := Control.new()       # 셔터 왼짝 · 오른짝, 폭발 구멍이 난 판. 저마다 자기 모양으로 그림을 자른다
var _right := Control.new()
var _iris := Control.new()
var _rim := Control.new()        # 폭발 구멍 둘레의 코랄 테 (판 아래에 깔린다)
var _center := Control.new()
var _emblem := Control.new()
var _chip := PanelContainer.new()
var _chip_text := Label.new()
var _tally := PanelContainer.new()    # 시위: 출격 군단 / 목표
var _tally_text := Label.new()
var _card := PanelContainer.new()
var _place := Label.new()
var _lettering := TextureRect.new()
var _english := Label.new()

func _init() -> void:
	layer = 60
	visible = false
	_full(_back)
	_back.draw.connect(_paint_back)
	add_child(_back)
	_full(_rim)
	_rim.draw.connect(_paint_rim)
	add_child(_rim)
	for page: Control in [_left, _right, _iris]:
		_full(page)
		page.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		add_child(page)
		var art := Control.new()
		_full(art)
		art.draw.connect(_paint_art.bind(art))
		page.add_child(art)
	_left.draw.connect(_paint_half.bind(_left, -1.))
	_right.draw.connect(_paint_half.bind(_right, 1.))
	_iris.draw.connect(_paint_iris)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center.set_anchors_preset(Control.PRESET_CENTER)
	add_child(_center)
	_emblem.draw.connect(_paint_emblem)
	_center.add_child(_emblem)
	_chip_text.add_theme_font_size_override("font_size", 34)
	_plate(_chip, Color("#FFF8EA"), Vector2(186, 52))
	_chip.add_child(_chip_text)
	_tally_text.add_theme_font_size_override("font_size", 23)
	_plate(_tally, Color("#FFF8EA"), Vector2(384, 56))
	_tally.add_child(_tally_text)
	_plate(_card, InkUI.YELLOW, Vector2(552, 126))
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 2)
	_card.add_child(lines)
	_place.add_theme_font_size_override("font_size", 58)
	_place.add_theme_constant_override("line_spacing", 0)
	_lettering.custom_minimum_size = Vector2(0, 68)
	_lettering.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lettering.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var wide := FontVariation.new()
	wide.base_font = FONT
	wide.spacing_glyph = 4
	_english.add_theme_font_size_override("font_size", 20)
	for label: Label in [_chip_text, _tally_text, _place, _english]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", wide if label == _english else FONT)
		label.add_theme_color_override("font_color", Color("#302A1A") if label == _english else TEXT)
	for row: Control in [_place, _lettering, _english]:
		lines.add_child(row)

static func _full(page: Control) -> void:
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _plate(plate: PanelContainer, color: Color, least: Vector2) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = InkUI.INK
	box.set_border_width_all(5)
	box.set_corner_radius_all(11)
	box.shadow_color = InkUI.INK
	box.shadow_size = 1
	box.shadow_offset = Vector2(7, 9)
	box.content_margin_left = 26
	box.content_margin_right = 26
	plate.add_theme_stylebox_override("panel", box)
	plate.custom_minimum_size = least
	plate.rotation = deg_to_rad(-3.)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center.add_child(plate)

func _ready() -> void:
	set_process(false)
	_last_phase = GameState.phase
	_from_title = GameState.title_active
	GameState.phase_changed.connect(_phase)

## 목적지: [윗칩(날짜 · 마감), 위치, 영문, 레터링 그림 이름]. 빈 배열이면 전환 없음.
static func stop_for(phase: int) -> Array:
	match phase:
		GameState.Phase.PARK_DAY: return ["DAY %d" % GameState.total_day, "구포구청 광장", "GUPO PLAZA", "park"]
		GameState.Phase.HOME_PREP: return ["", "302호 자취방", "ROOM 302", "home"]
		GameState.Phase.PROTEST: return ["%d차 마감 · D-DAY" % int(GameState.get_deadline_def().num), "구포구청 시위 출격!", "CITY HALL RALLY", "rally"]
	return []        # 마켓은 폰을 꺼내 드는 동작이 곧 전환이고, 귀갓길 대화 · 결산 카드는 같은 자리에서 이어진다

func _phase(phase: int) -> void:
	if GameState.title_active:
		_from_title = true
		return
	var moved := phase != _last_phase or _from_title
	_last_phase = phase
	_from_title = false
	var stop := stop_for(phase)
	if moved and not stop.is_empty():
		play(stop)

func play(stop: Array) -> void:
	if instant:
		return
	if covering() and _rally == (stop[3] == "rally"):
		_fill(stop)      # 이미 덮는 중이면 목적지만 바꾼다
		return
	_fill(stop)
	var shot := get_viewport().get_texture().get_image()
	_before = ImageTexture.create_from_image(shot) if shot and not shot.is_empty() else null
	time = 0.
	_landed = false
	_met = false
	visible = true
	set_process(true)
	_pose()
	Sfx.play_paper_swipe()

func _fill(stop: Array) -> void:
	_rally = stop[3] == "rally"
	_t = RALLY if _rally else MOVE
	_day = stop[0]
	_words = stop[1]
	_chip_text.text = _day
	_chip.visible = _day != ""
	_place.text = _words
	_english.text = stop[2]
	_english.add_theme_color_override("font_color", Color("#8A1A20") if _rally else Color("#302A1A"))
	_chip_text.add_theme_font_size_override("font_size", 30 if _rally else 34)
	_chip_text.add_theme_color_override("font_color", Color("#FFF8EA") if _rally else TEXT)
	(_chip.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = CORAL if _rally else Color("#FFF8EA")
	_chip.custom_minimum_size.x = 302. if _rally else 186.
	_card.custom_minimum_size.x = 634. if _rally else 552.
	_tally.visible = _rally
	if _rally:
		var goal := float(GameState.last_protest_result.get("target", GameState.get_deadline_def().target))
		var army := float(GameState.last_protest_result.get("army", GameState.get_total_army()))
		_tally_text.text = "출격 군단 %s  /  목표 %s마리" % [IncData.fmt_target(army), IncData.fmt_target(goal)]
	_left.visible = not _rally
	_right.visible = not _rally
	_iris.visible = _rally
	_rim.visible = _rally
	for page: Control in [_left, _right, _iris]:
		page.queue_redraw()
		(page.get_child(0) as Control).queue_redraw()
	_emblem.queue_redraw()
	# 전용 레터링 그림이 들어오면 글자 대신 그 그림을 쓴다
	var art := "res://assets/ui/ui_stinger_loc_%s.png" % stop[3]
	_lettering.texture = load(art) if ResourceLoader.exists(art) else null
	_lettering.visible = _lettering.texture != null
	_place.visible = not _lettering.visible

func covering() -> bool:
	return time >= 0. and time < _t.open

func _input(event: InputEvent) -> void:
	if covering() and (event is InputEventKey or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	# 화면을 바꾸느라 한 프레임이 길어져도 덮는 동작이 건너뛰지 않게 한다
	time += minf(delta / maxf(Engine.time_scale, .01), 1. / 30.)
	if time >= _t.length:
		time = -1.
		visible = false
		_before = null
		set_process(false)
		return
	_pose()

func _beat_2() -> float:
	return _t.beat_2 if _day != "" else BEAT_2_PLAIN

## 0→1을 a에서 b로, 중간에 살짝 지나쳤다(over) 돌아온다. turn = 지나치는 시점(0~1).
static func _overshoot(t: float, a: float, over: float, b: float, turn: float) -> float:
	if t < turn:
		return lerpf(a, over, 1. - pow(1. - clampf(t / turn, 0., 1.), 2.))
	return lerpf(over, b, smoothstep(turn, 1., t))

func _pose() -> void:
	_back.queue_redraw()
	if _rally:
		_iris.queue_redraw()
		_rim.queue_redraw()
	else:
		var apart := _apart()
		_left.position.x = -apart
		_right.position.x = apart
	if time >= _t.closed and not _met:
		_met = true
		Sfx.play_shutter(_rally)
	var gone := clampf((time - _t.leave) / .06, 0., 1.)
	_center.visible = time >= _t.beat_1 and gone < 1.
	_center.scale = Vector2.ONE * lerpf(1., .82, gone)
	_center.modulate.a = 1. - gone
	var near := 0. if _day != "" else 34.      # 날짜 칩이 없으면 그 자리를 좁힌다
	_emblem.position = _heart()
	_emblem.scale = Vector2.ONE * _overshoot((time - _t.beat_1) / .14, .70, 1.08, 1., .6)
	var chip := clampf((time - _t.beat_1) / .10, 0., 1.)
	chip = 1. - (1. - chip) * (1. - chip)
	_settle(_chip, Vector2(0, lerpf(-14., 0., chip) - (5. if _rally else 0.)), lerpf(.85, 1., chip))
	# 2박: 화면 앞에서 떨어져 도장처럼 쾅 (갈수록 빨라져 부딪힌다)
	var fall := time - _beat_2()
	_card.visible = fall >= 0.
	var slam := lerpf(_t.slam[0], _t.slam[1], pow(clampf(fall / LAND, 0., 1.), 2.))
	if fall > LAND:
		slam = lerpf(_t.slam[1], 1., smoothstep(0., .05, fall - LAND))
	_settle(_card, Vector2(0, (136. if _rally else 140.) - near), slam)
	_tally.visible = _rally and fall >= 0.
	_settle(_tally, Vector2(0, 247), _overshoot(fall / .16, .70, 1.08, 1., .65))
	var hit := fall - LAND
	if hit >= 0. and not _landed:
		_landed = true
		Sfx.play_stinger_stamp(_rally)
	offset = Vector2.ZERO
	if hit >= 0. and hit < .034:
		offset = Vector2(1, 1) * _t.shake if hit < .017 else Vector2(-1, -.5) * _t.shake

## 엠블럼 자리 (화면 가운데 기준). 폭발 구멍도 여기로 조여든다.
func _heart() -> Vector2:
	return Vector2(0, -160. if _rally else (-152. if _day != "" else -118.))

func _settle(plate: PanelContainer, at: Vector2, zoom: float) -> void:
	plate.size = plate.get_combined_minimum_size()
	plate.pivot_offset = plate.size * .5
	plate.position = at - plate.size * .5
	plate.scale = Vector2.ONE * zoom

## 덮을 때: 살짝 출발해 미끄러지듯 멈춘다. (감속만 있으면 첫 프레임에 화면 절반이 덮여 너무 급해 보인다)
static func _ease_in(t: float) -> float:
	return smoothstep(0., 1., pow(clampf(t, 0., 1.), .8))

static func _ease_out(t: float) -> float:
	return smoothstep(0., 1., pow(clampf(t, 0., 1.), 1.25))

## 1 = 다 열림, 0 = 다 덮임
func _gap() -> float:
	if time > _t.open:
		return _ease_out((time - _t.open) / (_t.length - _t.open - .01))
	return 1. - _ease_in(time / _t.closed)

func _apart() -> float:
	return _gap() * (_back.size.x * .5 + LEAN * _back.size.y * .5 + 20.)

func _paint_back() -> void:
	if _before and time < _t.closed:
		_back.draw_texture_rect(_before, Rect2(Vector2.ZERO, _back.size), false)

## "/" 모양 판: 화면 중간 높이의 x 범위로 만든다.
func _slab(left: float, right: float) -> PackedVector2Array:
	var size := _back.size
	var top := LEAN * (size.y * .5 + 8.)
	return [Vector2(left + top, -8), Vector2(right + top, -8), Vector2(right - top, size.y + 8), Vector2(left - top, size.y + 8)]

func _paint_half(page: Control, side: float) -> void:
	var middle := _back.size.x * .5
	var outer := middle + side * (middle + 200.)
	page.draw_colored_polygon(_slab(minf(outer, middle - 1.), maxf(outer, middle + 1.)), Color("#1A1E29"))

## 다 덮였을 때의 정지 화면 한 장. 셔터 두 짝과 폭발 판이 각자 자기 모양만큼 보여 준다. (움직일 때 다시 그리지 않는다)
func _paint_art(art: Control) -> void:
	var size := _back.size
	var heart := size * .5 + _heart()
	if _rally:         # 엠블럼 뒤 집중선
		for i in 24:
			var a := TAU * i / 24.
			var wide := deg_to_rad(2.6 if i % 2 else 2.0)
			art.draw_colored_polygon([heart, heart + Vector2.from_angle(a - wide) * size.x, heart + Vector2.from_angle(a + wide) * size.x],
				Color(InkUI.YELLOW, .08) if i % 2 else Color(CORAL, .13))
	_paint_mark(art)
	for side: float in [-1., 1.]:
		var edge := size.x * .5 + side * (size.x * .5 - SIDE)
		var outer := edge + side * 400.
		art.draw_colored_polygon(_slab(minf(edge, outer), maxf(edge, outer)), InkUI.INK)
		edge += side * 5.
		art.draw_colored_polygon(_slab(minf(edge, outer), maxf(edge, outer)), CORAL if _rally else InkUI.YELLOW)
		for row in int(size.y / 14.) + 2:          # 다크 판에 가까울수록 큰 망점
			var y := row * 14.
			for col in 6:
				var x := edge + side * (9. + col * 13. + (row % 2) * 6.5)
				art.draw_circle(Vector2(x + LEAN * (size.y * .5 - y), y), 6. - col * .95, Color("#B5302F") if _rally else Color("#E39A1E"))
	if not _rally:     # 맞닿는 모서리의 먹선: 다 맞물리면 두 줄이 겹쳐 가는 이음매로 남는다
		var x := size.x * .5
		var top := LEAN * (size.y * .5 + 8.)
		art.draw_line(Vector2(x + top, -8), Vector2(x - top, size.y + 8), InkUI.INK, 6.)

func _paint_mark(art: Control) -> void:
	var size := _back.size
	art.draw_set_transform(size * .5, deg_to_rad(-12.))
	var font := InkUI.NUMBER
	var words := ["PROTEST", "D-DAY"] if _rally else ["BILLIGEON", "999"]
	var word := font.get_string_size(words[0] + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x
	var step := word + font.get_string_size(words[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x + 96.
	var rows := int(size.x / 110.) / 2 + 1
	for row in range(-rows, rows + 1):
		for col in range(-2, 3):
			var at := Vector2(col * step + posmod(row, 3) * step / 3. - 150., row * 88.)
			art.draw_string(font, at, words[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 60, Color(1, 1, 1, .07))
			art.draw_string(font, at + Vector2(word, 0), words[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 60, Color(CORAL, .17) if _rally else Color(InkUI.YELLOW, .10))
	art.draw_set_transform(Vector2.ZERO)

## 폭발 모양 구멍이 난 판. hole = 구멍의 안쪽(오목한 곳) 반지름.
func _paint_burst(page: Control, hole: float, color: Color) -> void:
	var heart := _back.size * .5 + _heart()
	var far := _back.size.length() * 2.
	hole = maxf(hole, 0.)
	var turn := time * .5
	for i in TEETH * 2:
		var quad := PackedVector2Array()
		for k: int in [i, i + 1]:
			# 끝마다 길이가 조금씩 다른 만화 폭발
			var reach := 1. if k % 2 else 1.34 + .16 * sin(float(k % (TEETH * 2)) * 2.4)
			quad.append(Vector2.from_angle(TAU * k / (TEETH * 2.) + turn) * hole * reach)
		var a := heart + Vector2.from_angle(TAU * i / (TEETH * 2.) + turn) * far
		var b := heart + Vector2.from_angle(TAU * (i + 1) / (TEETH * 2.) + turn) * far
		page.draw_primitive([heart + quad[0], a, b], [color, color, color], [])
		page.draw_primitive([heart + quad[0], b, heart + quad[1]], [color, color, color], [])

func _hole() -> float:
	var corner := Vector2(_back.size.x * .5, _back.size.y * .5 - _heart().y).length()
	return _gap() * (corner + RIM + 30.)

func _paint_iris() -> void:
	_paint_burst(_iris, _hole(), Color("#161821"))

func _paint_rim() -> void:
	var hole := _hole()
	if hole <= 0.:
		return
	_paint_burst(_rim, hole - RIM, InkUI.INK)
	_paint_burst(_rim, hole - RIM + 6., CORAL)
	_paint_burst(_rim, hole - 7., InkUI.INK)

func _paint_emblem() -> void:
	var ring := 109. if _rally else 100.
	_emblem.draw_circle(Vector2(5, 8), ring, InkUI.INK)
	_emblem.draw_circle(Vector2.ZERO, ring, InkUI.INK)
	if _rally:
		_emblem.draw_circle(Vector2.ZERO, 106., CORAL)
		_emblem.draw_circle(Vector2.ZERO, 100., InkUI.INK)
	_emblem.draw_set_transform(Vector2.ZERO, deg_to_rad(5.))
	_emblem.draw_texture_rect(EMBLEM, Rect2(-98, -98, 196, 196), false)
	_emblem.draw_set_transform(Vector2.ZERO)
