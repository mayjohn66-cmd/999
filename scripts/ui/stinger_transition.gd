extends CanvasLayer
class_name StingerTransition
## ADR-041: 1초 팝-잉크 사선 스팅어 (기획서의 0.48초는 너무 빠르다는 [USER] 의견으로 늘렸다). 노랑 띠가 먼저, 다크 먹지 판이 뒤따라 좌하단 → 우상단으로
## 화면을 덮고, 목적지 스탬프가 톡 찍힌 뒤 같은 방향으로 빠져나간다.
##
## 게임 규칙은 기다리지 않는다: phase_changed가 온 순간 직전 화면을 한 장 찍어 그 위를 덮으므로,
## 새 화면은 판 뒤에서 이미 준비된다. 헤드리스(자동 테스트)에서는 아무것도 하지 않는다.

const InkUI = preload("res://scripts/ui/ink_ui.gd")
const LEAD := .10        # 노랑 띠가 앞서는 시간
const CLOSED := .34
const OPEN := .66
const LENGTH := 1.0
const TRAIL := .08       # 빠져나갈 때 노랑 띠가 뒤처지는 시간
const TILT := deg_to_rad(-12.)

var time := -1.          # 0 미만 = 쉬는 중
var instant := DisplayServer.get_name() == "headless"
var _page := Control.new()
var _before: Texture2D
var _words := ""
var _last_phase := -1
var _from_title := false

func _init() -> void:
	layer = 60
	visible = false
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.draw.connect(_paint)
	add_child(_page)

func _ready() -> void:
	set_process(false)
	_last_phase = GameState.phase
	_from_title = GameState.title_active
	GameState.phase_changed.connect(_phase)

static func label_for(phase: int) -> String:
	match phase:
		GameState.Phase.PARK_DAY: return "DAY %d · 구포구청 광장" % GameState.total_day
		GameState.Phase.PHONE_MARKET: return "구구마켓"
		GameState.Phase.HOME_PREP: return "302호 자취방"
		GameState.Phase.PROTEST: return "구포구청 시위 출격!"
	return ""        # 귀갓길 대화 · 결산 카드는 같은 자리에서 이어진다

func _phase(phase: int) -> void:
	if GameState.title_active:
		_from_title = true
		return
	var moved := phase != _last_phase or _from_title
	_last_phase = phase
	_from_title = false
	if moved and label_for(phase) != "":
		play(label_for(phase))

func play(words: String) -> void:
	if instant:
		return
	_words = words
	if time >= 0. and time < OPEN:
		return           # 이미 덮는 중이면 스탬프만 바꾼다
	var shot := get_viewport().get_texture().get_image()
	_before = ImageTexture.create_from_image(shot) if shot and not shot.is_empty() else null
	time = 0.
	visible = true
	set_process(true)
	_page.queue_redraw()
	Sfx.play_paper_swipe()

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
	_page.queue_redraw()

## 덮을 때: 살짝 출발해 미끄러지듯 멈춘다. (감속만 있으면 첫 프레임에 화면 절반이 덮인다)
static func _out(t: float) -> float:
	return smoothstep(0., 1., pow(clampf(t, 0., 1.), .8))

static func _in(t: float) -> float:
	return smoothstep(0., 1., pow(clampf(t, 0., 1.), 1.25))

static func _pop(t: float) -> float:
	return 1. - pow(1. - clampf(t, 0., 1.), 4.)

func _paint() -> void:
	var size := _page.size
	if _before and time < CLOSED:
		_page.draw_texture_rect(_before, Rect2(Vector2.ZERO, size), false)
	# 기울어진 좌표계: x = 진행 방향, y = 판의 길이 방향
	_page.draw_set_transform(Vector2.ZERO, TILT)
	var from := size.y * sin(TILT) - 90.
	var to := size.x * cos(TILT) + 90.
	var tall := size.y * cos(TILT) + size.x * absf(sin(TILT)) + 60.
	var sweep := CLOSED - LEAD
	var leave := LENGTH - OPEN - TRAIL
	var yellow := Vector2(lerpf(from, to, _in((time - OPEN - TRAIL) / leave)), lerpf(from, to, _out(time / sweep)))
	var dark := Vector2(lerpf(from, to, _in((time - OPEN) / leave)), lerpf(from, to, _out((time - LEAD) / sweep)))
	_sheet(yellow, tall, InkUI.YELLOW)
	if yellow.y > yellow.x:
		for col in 5:
			for edge in [yellow.x + 22. + col * 17., yellow.y - 22. - col * 17.]:
				for row in int(tall / 17.):
					_page.draw_circle(Vector2(edge, -20. + row * 17. + (col % 2) * 8.5), 5.2 - col * .85, Color("#E9A92A"))
	_sheet(dark, tall, InkUI.SHEET)
	var stamp := (time - CLOSED + .04) / .16
	if stamp <= 0.:
		return
	# 스탬프는 판에 붙어 함께 빠져나간다
	var away := Vector2.from_angle(TILT) * (dark.x - from)
	var pop := lerpf(1.22, 1., _pop(stamp))
	_page.draw_set_transform(size * .5 + away, deg_to_rad(-4.), Vector2.ONE * pop)
	var font := InkUI.BOLD
	var px := 46
	var wide := font.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var box := Rect2(-wide * .5 - 34, -46, wide + 68, 92)
	_page.draw_rect(Rect2(box.position + Vector2(8, 9), box.size), InkUI.INK)
	_page.draw_rect(box, InkUI.YELLOW)
	_page.draw_rect(box, InkUI.INK, false, 5.)
	_page.draw_string(font, Vector2(-wide * .5, 17), _words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, InkUI.INK)
	_page.draw_set_transform(Vector2.ZERO)

func _sheet(span: Vector2, tall: float, color: Color) -> void:
	if span.y <= span.x:
		return
	_page.draw_rect(Rect2(span.x - 4, -30, span.y - span.x + 8, tall), InkUI.INK)
	_page.draw_rect(Rect2(span.x, -30, span.y - span.x, tall), color)
