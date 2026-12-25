extends Control
class_name OpenCounter
## ADR-033 B안: 공원 낮 좌상단 오픈 타이포 HUD (KraftNote 수첩 대체 · 배경 박스 0).
##  ① 노란 알약(마감 D-n) + 경고 도트 3개
##  ② 순백 + 4px 잉크 외곽선 대형 군단 숫자 (카운트업 롤링 + 1.0→1.24→1.0 팝) + "/ 19 마리"
##  ③ 210×14 슬림 게이지 → 목표 돌파 시 초록 점멸 + "★ 달성!" 도장 쾅
## 알약 · 목표 라벨은 ADR-035에 따라 경기천년제목 Bold, 큰 숫자만 BlackHanSans.

signal stamped

const Ink = preload("res://scripts/ui/ink_ui.gd")
const GAUGE := Vector2(210, 14)
const NUMBER_PX := 48
const MAX_NUMBER_W := 330.0

var _pill: Label
var _dots: Array[Panel] = []
var _army: Label
var _target: Label
var _track: Panel
var _fill: Panel
var _fill_box: StyleBoxFlat
var _stamp: Label

var _shown_army := -1
var _rolled := 0.0
var _target_value := -1
var _warnings := -1
var _goal := false
var _ratio := 0.0
var _roll_tween: Tween
var _pop_tween: Tween
var _stamp_tween: Tween
var _flash_tween: Tween

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(420, 120)
	custom_minimum_size = size

	_pill = Ink.label("", 14, Color("#1C1A18"))
	_pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var pill_box := Ink.sheet(Ink.PILL, 0, 2, 2, 0, Color("#1C1A18"))
	pill_box.content_margin_left = 12
	pill_box.content_margin_right = 12
	pill_box.content_margin_top = 3
	pill_box.content_margin_bottom = 3
	pill_box.paper.set_corner_radius_all(4)
	pill_box.shadow.set_corner_radius_all(4)
	_pill.add_theme_stylebox_override("normal", pill_box)
	_pill.position = Vector2.ZERO
	add_child(_pill)

	for i in 3:
		var dot := Panel.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.size = Vector2(14, 14)
		add_child(dot)
		_dots.append(dot)

	_army = Ink.label("0", NUMBER_PX, Color.WHITE, Ink.NUMBER)
	Ink.outline(_army, 8, Color("#1A1A20"), 3)
	_army.position = Vector2(-2, 22)
	_army.pivot_offset = Vector2(0, 40)
	add_child(_army)

	_target = Ink.label("", 17, Color("#FFF4C4"))
	Ink.outline(_target, 6, Color("#1A1A20"))
	add_child(_target)

	_track = Panel.new()
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.size = GAUGE
	_track.position = Vector2(0, 80)
	var track_box := Ink.sheet(Color("#22262E"), 0, 3, 2, 0, Color("#18181E"))
	track_box.paper.set_corner_radius_all(7)
	track_box.shadow.set_corner_radius_all(7)
	_track.add_theme_stylebox_override("panel", track_box)
	add_child(_track)
	_fill = Panel.new()
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill.position = Vector2(3, 3)
	_fill.size = Vector2(0, GAUGE.y - 6)
	_fill_box = StyleBoxFlat.new()
	_fill_box.bg_color = Color("#FFCE30")
	_fill_box.set_corner_radius_all(4)
	_fill.add_theme_stylebox_override("panel", _fill_box)
	_track.add_child(_fill)

	# "★ 달성!" — 별은 글리프 대신 직접 그린다 (UI 텍스트 기호 금지 규칙)
	_stamp = Ink.label("달성!", 15, Color.WHITE)
	_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var stamp_box := Ink.sheet(Color("#E03131"), 0, 2, 2, 0, Color("#7A1010"))
	stamp_box.content_margin_left = 31
	stamp_box.content_margin_right = 9
	stamp_box.content_margin_top = 2
	stamp_box.content_margin_bottom = 2
	_stamp.add_theme_stylebox_override("normal", stamp_box)
	_stamp.draw.connect(func():
		var c := Vector2(15, _stamp.size.y * .5)
		var pts := PackedVector2Array()
		for k in 10:
			var r := 7.0 if k % 2 == 0 else 3.0
			var a := -PI * .5 + k * PI / 5
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		_stamp.draw_colored_polygon(pts, Color("#FFE680"))
	)
	_stamp.position = Vector2(GAUGE.x + 12, 72)
	_stamp.rotation_degrees = -8
	_stamp.visible = false
	add_child(_stamp)

## 애니메이션 없이 바로 맞춤 (페이즈 전환 · 로드).
func snap(model: Dictionary) -> void:
	_apply_head(model)
	_set_target(model)
	_shown_army = _army_of(model)
	_set_rolled(_shown_army)
	_goal = bool(model.goal_reached)
	_set_ratio(model, true)
	_stamp.visible = _goal
	_stamp.scale = Vector2.ONE
	_stamp.modulate = Color.WHITE
	_fill_box.bg_color = Ink.GREEN if _goal else Color("#FFCE30")

func refresh(model: Dictionary) -> void:
	if _shown_army < 0:
		snap(model)
		return
	_apply_head(model)
	_set_target(model)
	var a := _army_of(model)
	if a != _shown_army:
		_roll(a)
	_set_ratio(model, false)
	var goal := bool(model.goal_reached)
	if goal != _goal:
		_goal = goal
		if goal:
			_slam_stamp()
		else:
			_fade_stamp()

func pill_text() -> String:
	return _pill.text

func _army_of(m: Dictionary) -> int:
	return int(floor(float(m.army) + 0.0001))

func _apply_head(m: Dictionary) -> void:
	_pill.text = "%d차 마감 %s" % [int(m.deadline_num), "D-DAY" if int(m.days_left) == 0 else "D-%d" % int(m.days_left)]
	var w := int(m.warnings)
	var x := _pill.get_minimum_size().x + 12
	for i in _dots.size():
		var dot := _dots[i]
		dot.visible = i < int(m.max_warnings)
		dot.position = Vector2(x + i * 20, 5)
		if w != _warnings:
			var box := StyleBoxFlat.new()
			box.bg_color = Ink.RED if i < w else Color("#FFFDF5")
			box.border_color = Color("#1C1A18")
			box.set_border_width_all(2)
			box.set_corner_radius_all(7)
			dot.add_theme_stylebox_override("panel", box)
	_warnings = w

func _set_target(m: Dictionary) -> void:
	var t := int(float(m.target))
	if t == _target_value:
		return
	_target_value = t
	_target.text = "/ %s 마리" % IncData.fmt_target(t)
	_place_target()

## 9자리(999,999,999)까지 늘어나도 숫자가 왼쪽 영역을 넘지 않게 글자 크기를 줄인다.
func _set_rolled(v: float) -> void:
	_rolled = v
	_army.text = IncData.fmt_target(int(round(v)))
	var px := NUMBER_PX
	_army.add_theme_font_size_override("font_size", px)
	while px > 26 and _army.get_minimum_size().x > MAX_NUMBER_W:
		px -= 2
		_army.add_theme_font_size_override("font_size", px)
	_army.position.y = 22 + (NUMBER_PX - px) * .55
	_place_target()

func _place_target() -> void:
	var n := _army.get_minimum_size()
	_target.position = Vector2(_army.position.x + n.x + 6, _army.position.y + n.y - _target.get_minimum_size().y - 9)

func _set_ratio(m: Dictionary, instant: bool) -> void:
	var t := maxf(1.0, float(m.target))
	_ratio = clampf(float(m.army) / t, 0.0, 1.0)
	var w := (GAUGE.x - 6) * _ratio
	if instant or not is_inside_tree():
		_fill.size.x = w
	else:
		create_tween().tween_property(_fill, "size:x", w, .35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _roll(value: int) -> void:
	var from := _rolled
	_shown_army = value
	if _roll_tween:
		_roll_tween.kill()
	_roll_tween = create_tween()
	_roll_tween.tween_method(_set_rolled, from, float(value), clampf(.12 + absf(value - from) * .02, .12, .55))
	if _pop_tween:
		_pop_tween.kill()
	_army.pivot_offset = _army.get_minimum_size() * Vector2(.5, .6)
	_pop_tween = create_tween()
	_pop_tween.tween_property(_army, "scale", Vector2.ONE * 1.24, .08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pop_tween.tween_property(_army, "scale", Vector2.ONE, .18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play_pen()

func _slam_stamp() -> void:
	if _stamp_tween:
		_stamp_tween.kill()
	_stamp.visible = true
	_stamp.pivot_offset = _stamp.get_minimum_size() * .5
	_stamp.modulate = Color(1, 1, 1, 0)
	_stamp.scale = Vector2.ONE * 2.0
	_stamp_tween = create_tween()
	_stamp_tween.tween_property(_stamp, "modulate:a", 1.0, .06)
	_stamp_tween.parallel().tween_property(_stamp, "scale", Vector2.ONE * .94, .18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_stamp_tween.tween_callback(func():
		Sfx.play_stamp()
		stamped.emit()
	)
	_stamp_tween.tween_property(_stamp, "scale", Vector2.ONE, .12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 게이지: 초록/황금 3번 번쩍 → 초록 유지
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween()
	for i in 3:
		_flash_tween.tween_property(_fill_box, "bg_color", Color("#FFE680"), .07)
		_flash_tween.tween_property(_fill_box, "bg_color", Ink.GREEN, .09)

func _fade_stamp() -> void:
	if _stamp_tween:
		_stamp_tween.kill()
	_fill_box.bg_color = Color("#FFCE30")
	_stamp_tween = create_tween()
	_stamp_tween.tween_property(_stamp, "modulate:a", 0.0, .4)
	_stamp_tween.tween_callback(func(): _stamp.visible = false)
