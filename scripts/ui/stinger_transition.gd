extends CanvasLayer
class_name StingerTransition
## ADR-041 v12: 팝-잉크 사선 스팅어. 노랑 판이 먼저, 다크 먹지 판이 뒤따라 화면을 덮고
## 1박에 왕관 비둘기 엠블럼 + [DAY N], 2박에 위치 카드가 도장처럼 쾅 찍힌 뒤 오른쪽 위로 빠져나간다.
## 시안: docs/references/stinger_transition_spec.png
##
## 게임 규칙은 기다리지 않는다: phase_changed가 온 순간 직전 화면을 한 장 찍어 그 위를 덮으므로,
## 새 화면은 판 뒤에서 이미 준비된다. 헤드리스(자동 테스트)에서는 아무것도 하지 않는다.

const InkUI = preload("res://scripts/ui/ink_ui.gd")
const FONT: Font = preload("res://assets/fonts/Paperlogy-9Black.ttf")
const EMBLEM: Texture2D = preload("res://assets/ui/ui_stinger_emblem.png")
const TEXT := Color("#101218")

const LEAD := .06        # 노랑 판이 앞서는 시간
const CLOSED := .20      # 다 덮임
const OPEN := .56        # 열리기 시작
const LENGTH := .78
const BEAT_1 := .18      # 엠블럼 + DAY N
const BEAT_2 := .30      # 위치 카드 (날짜가 있을 때)
const BEAT_2_PLAIN := .26
const LEAVE := .52       # 가운데 3요소가 먼저 사라진다
const LAND := .11        # 위치 카드가 내려꽂히는 시간

const LEAN := .136       # 판 가장자리 기울기 (시안: 720px 높이에 98px)
const SIDE := 116.       # 다 덮였을 때 양옆에 남는 노랑 폭 (화면 중간 높이)

var time := -1.          # 0 미만 = 쉬는 중
var instant := DisplayServer.get_name() == "headless"
var _words := ""
var _day := ""
var _before: Texture2D
var _last_phase := -1
var _from_title := false
var _landed := false

var _back := Control.new()       # 직전 화면 + 노랑 판
var _dark := Control.new()       # 다크 판 (워터마크를 자기 모양으로 자른다)
var _mark := Control.new()
var _center := Control.new()
var _emblem := Control.new()
var _chip := PanelContainer.new()
var _chip_text := Label.new()
var _card := PanelContainer.new()
var _place := Label.new()
var _lettering := TextureRect.new()
var _english := Label.new()

func _init() -> void:
	layer = 60
	visible = false
	for page: Control in [_back, _dark]:
		_full(page)
		add_child(page)
	_dark.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_full(_mark)
	_dark.add_child(_mark)
	_back.draw.connect(_paint_back)
	_dark.draw.connect(_paint_dark)
	_mark.draw.connect(_paint_mark)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center.set_anchors_preset(Control.PRESET_CENTER)
	add_child(_center)
	_emblem.draw.connect(_paint_emblem)
	_center.add_child(_emblem)
	_chip_text.add_theme_font_size_override("font_size", 34)
	_plate(_chip, Color("#FFF8EA"), Vector2(186, 52))
	_chip.add_child(_chip_text)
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
	for label: Label in [_chip_text, _place, _english]:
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

## 목적지: [날짜 칩, 위치, 영문, 레터링 그림 이름]. 빈 배열이면 전환 없음.
static func stop_for(phase: int) -> Array:
	match phase:
		GameState.Phase.PARK_DAY: return ["DAY %d" % GameState.total_day, "구포구청 광장", "GUPO PLAZA", "park"]
		GameState.Phase.PHONE_MARKET: return ["", "구구마켓", "GUGU MARKET", "market"]
		GameState.Phase.HOME_PREP: return ["", "302호 자취방", "ROOM 302", "home"]
		GameState.Phase.PROTEST: return ["", "구포구청 시위 출격!", "CITY HALL RALLY", "rally"]
	return []        # 귀갓길 대화 · 결산 카드는 같은 자리에서 이어진다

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
	_fill(stop)
	if covering():
		return           # 이미 덮는 중이면 목적지만 바꾼다
	var shot := get_viewport().get_texture().get_image()
	_before = ImageTexture.create_from_image(shot) if shot and not shot.is_empty() else null
	time = 0.
	_landed = false
	visible = true
	set_process(true)
	_pose()
	Sfx.play_paper_swipe()

func _fill(stop: Array) -> void:
	_day = stop[0]
	_words = stop[1]
	_chip_text.text = _day
	_chip.visible = _day != ""
	_place.text = _words
	_english.text = stop[2]
	# 전용 레터링 그림이 들어오면 글자 대신 그 그림을 쓴다
	var art := "res://assets/ui/ui_stinger_loc_%s.png" % stop[3]
	_lettering.texture = load(art) if ResourceLoader.exists(art) else null
	_lettering.visible = _lettering.texture != null
	_place.visible = not _lettering.visible

func covering() -> bool:
	return time >= 0. and time < OPEN

func _input(event: InputEvent) -> void:
	if covering() and (event is InputEventKey or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	# 화면을 바꾸느라 한 프레임이 길어져도 덮는 동작이 건너뛰지 않게 한다
	time += minf(delta / maxf(Engine.time_scale, .01), 1. / 30.)
	if time >= LENGTH:
		time = -1.
		visible = false
		_before = null
		set_process(false)
		return
	_pose()

func _beat_2() -> float:
	return BEAT_2 if _day != "" else BEAT_2_PLAIN

## 0→1을 a에서 b로, 중간에 살짝 지나쳤다(over) 돌아온다. turn = 지나치는 시점(0~1).
static func _overshoot(t: float, a: float, over: float, b: float, turn: float) -> float:
	if t < turn:
		return lerpf(a, over, 1. - pow(1. - clampf(t / turn, 0., 1.), 2.))
	return lerpf(over, b, smoothstep(turn, 1., t))

func _pose() -> void:
	for page: Control in [_back, _dark, _mark]:
		page.queue_redraw()
	var gone := clampf((time - LEAVE) / .06, 0., 1.)
	_center.visible = time >= BEAT_1 and gone < 1.
	_center.scale = Vector2.ONE * lerpf(1., .82, gone)
	_center.modulate.a = 1. - gone
	var near := 0. if _day != "" else 34.      # 날짜 칩이 없으면 그 자리를 좁힌다
	_emblem.position = Vector2(0, -152 + near)
	_emblem.scale = Vector2.ONE * _overshoot((time - BEAT_1) / .14, .70, 1.08, 1., .6)
	var chip := clampf((time - BEAT_1) / .10, 0., 1.)
	chip = 1. - (1. - chip) * (1. - chip)
	_settle(_chip, Vector2(0, lerpf(-14., 0., chip)), lerpf(.85, 1., chip))
	# 2박: 화면 앞에서 떨어져 도장처럼 쾅 (갈수록 빨라져 부딪힌다)
	var fall := time - _beat_2()
	_card.visible = fall >= 0.
	var slam := lerpf(1.38, .96, pow(clampf(fall / LAND, 0., 1.), 2.))
	if fall > LAND:
		slam = lerpf(.96, 1., smoothstep(0., .05, fall - LAND))
	_settle(_card, Vector2(0, 140 - near), slam)
	var hit := fall - LAND
	if hit >= 0. and not _landed:
		_landed = true
		Sfx.play_stinger_stamp()
	offset = Vector2.ZERO
	if hit >= 0. and hit < .034:
		offset = Vector2(2, 2) if hit < .017 else Vector2(-2, -1)

func _settle(plate: PanelContainer, at: Vector2, zoom: float) -> void:
	plate.size = plate.get_combined_minimum_size()
	plate.pivot_offset = plate.size * .5
	plate.position = at - plate.size * .5
	plate.scale = Vector2.ONE * zoom

## 덮을 때: 살짝 출발해 미끄러지듯 멈춘다. (감속만 있으면 첫 프레임에 화면 절반이 덮인다)
static func _ease_in(t: float) -> float:
	return smoothstep(0., 1., pow(clampf(t, 0., 1.), .8))

static func _ease_out(t: float) -> float:
	return smoothstep(0., 1., pow(clampf(t, 0., 1.), 1.25))

## 화면 중간 높이의 x 범위로 "/" 모양 판을 만든다.
func _slab(left: float, right: float) -> PackedVector2Array:
	var size := _back.size
	var top := LEAN * (size.y * .5 + 8.)
	return [Vector2(left + top, -8), Vector2(right + top, -8), Vector2(right - top, size.y + 8), Vector2(left - top, size.y + 8)]

## 다크 판의 왼쪽·오른쪽 끝. 폭은 그대로 두고 왼쪽 밖 → 제자리 → 오른쪽 밖으로 민다.
func _dark_span() -> Vector2:
	var width := _back.size.x - SIDE * 2.
	var off := LEAN * _back.size.y * .5 + 20.
	var left := lerpf(-width - off, SIDE, _ease_in((time - LEAD) / (CLOSED - LEAD)))
	if time > OPEN:
		left = lerpf(SIDE, _back.size.x + off, _ease_out((time - OPEN) / (LENGTH - OPEN - .03)))
	return Vector2(left, left + width)

func _paint_back() -> void:
	var size := _back.size
	if _before and time < CLOSED:
		_back.draw_texture_rect(_before, Rect2(Vector2.ZERO, size), false)
	var off := LEAN * size.y * .5 + 20.
	var front := lerpf(-off, size.x + off, _ease_in(time / (CLOSED - LEAD)))
	var rear := -off - 20.
	if time > OPEN:
		rear = lerpf(-off, size.x + off, _ease_out((time - OPEN - .02) / (LENGTH - OPEN - .02)))
	if front <= rear:
		return
	_back.draw_colored_polygon(_slab(rear - 6., front + 6.), InkUI.INK)
	_back.draw_colored_polygon(_slab(rear, front), InkUI.YELLOW)
	# 다크 판 양옆의 망점: 판에 가까울수록 크다
	var dark := _dark_span()
	for row in int(size.y / 14.) + 2:
		var y := row * 14.
		var slide := LEAN * (size.y * .5 - y)
		for col in 6:
			for x: float in [dark.x - 14. - col * 13., dark.y + 14. + col * 13.]:
				x += (row % 2) * 6.5
				if x > rear + 8. and x < front - 8.:
					_back.draw_circle(Vector2(x + slide, y), 6. - col * .95, Color("#E39A1E"))

func _paint_dark() -> void:
	var dark := _dark_span()
	_dark.draw_colored_polygon(_slab(dark.x - 5., dark.y + 5.), InkUI.INK)
	_dark.draw_colored_polygon(_slab(dark.x, dark.y), Color("#1A1D28"))

func _paint_mark() -> void:
	var size := _mark.size
	var dark := _dark_span()
	_mark.draw_set_transform(Vector2((dark.x + dark.y) * .5, size.y * .5), deg_to_rad(-12.))
	var font := InkUI.NUMBER
	var word := font.get_string_size("BILLIGEON ", HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x
	var step := word + font.get_string_size("999", HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x + 96.
	var rows := int(size.x / 110.) / 2 + 1
	for row in range(-rows, rows + 1):
		for col in range(-2, 3):
			var at := Vector2(col * step + posmod(row, 3) * step / 3. - 150., row * 88.)
			_mark.draw_string(font, at, "BILLIGEON", HORIZONTAL_ALIGNMENT_LEFT, -1, 60, Color(1, 1, 1, .07))
			_mark.draw_string(font, at + Vector2(word, 0), "999", HORIZONTAL_ALIGNMENT_LEFT, -1, 60, Color(InkUI.YELLOW, .10))
	_mark.draw_set_transform(Vector2.ZERO)

func _paint_emblem() -> void:
	var tilt := deg_to_rad(5.)
	_emblem.draw_circle(Vector2(5, 8), 100., InkUI.INK)
	_emblem.draw_circle(Vector2.ZERO, 100., InkUI.INK)
	_emblem.draw_set_transform(Vector2.ZERO, tilt)
	_emblem.draw_texture_rect(EMBLEM, Rect2(-98, -98, 196, 196), false)
	_emblem.draw_set_transform(Vector2.ZERO)
