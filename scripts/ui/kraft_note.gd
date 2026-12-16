extends Control
class_name KraftNote
## ADR-026 top-left tear-off kraft note.
## 1) the old page rips off and flies away  2) the new number is pen-written left to right
## 3) a red "달성!" rubber stamp slams in when the army reaches the target.

signal stamped

const UISkin = preload("res://scripts/ui_skin.gd")
const PAD_SCALE := 0.5
const PAGE_POS := Vector2(25, 50)       # where the top page sits on the pad (scaled px)
const PAGE_SIZE := Vector2(288, 206)
const MAX_FLYING := 4

var _pad: TextureRect
var _page: Control
var _head: Label
var _army: HandDigits
var _target: HandDigits
var _unit: Label
var _stamp: TextureRect
var _flying: Array[Control] = []

var _shown_army := -1
var _target_value := -1
var _goal := false
var _last_write_ms := -100000
var _write_tween: Tween
var _stamp_tween: Tween

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(656, 544) * PAD_SCALE
	size = custom_minimum_size
	_pad = UISkin.image("ui_kraft_note_pad", custom_minimum_size, TextureRect.STRETCH_SCALE)
	_pad.size = custom_minimum_size
	add_child(_pad)

	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.position = PAGE_POS
	_page.size = PAGE_SIZE
	add_child(_page)
	_head = UISkin.text("", 15, Color("#6b5640"))
	_head.position = Vector2(12, 18)
	_page.add_child(_head)
	_army = HandDigits.new()
	_army.glyph_h = 54
	_army.max_width = 250
	_army.underline = true
	_army.position = Vector2(14, 52)
	_page.add_child(_army)
	_target = HandDigits.new()
	_target.glyph_h = 26
	_target.max_width = 170
	_target.ink = Color("#4a4a52")
	_target.position = Vector2(34, 138)
	_page.add_child(_target)
	_unit = UISkin.text("마리", 15, Color("#4a4a52"))
	_page.add_child(_unit)

	_stamp = UISkin.image("ui_stamp_clear_red", Vector2(118, 118), TextureRect.STRETCH_SCALE)
	_stamp.size = Vector2(118, 118)
	_stamp.pivot_offset = _stamp.size * 0.5
	_stamp.position = Vector2(196, 150)
	_stamp.rotation_degrees = -14
	_stamp.visible = false
	add_child(_stamp)

## Snap without animation (phase changes, loads).
func snap(model: Dictionary) -> void:
	_head.text = _head_text(model)
	_shown_army = int(floor(float(model.army) + 0.0001))
	_army.text = IncData.fmt_target(_shown_army)
	_army.reveal = 1.0
	_set_target(model)
	_goal = bool(model.goal_reached)
	_stamp.visible = _goal
	_stamp.scale = Vector2.ONE
	_stamp.modulate = Color.WHITE

func refresh(model: Dictionary) -> void:
	if _shown_army < 0:
		snap(model)
		return
	_head.text = _head_text(model)
	_set_target(model)
	var a := int(floor(float(model.army) + 0.0001))
	if a != _shown_army:
		_write(a)
	var goal := bool(model.goal_reached)
	if goal != _goal:
		_goal = goal
		if goal:
			_slam_stamp()
		else:
			_fade_stamp()

func _head_text(m: Dictionary) -> String:
	var dots := ""
	for i in int(m.max_warnings):
		dots += "●" if i < int(m.warnings) else "○"
	return "%d차 마감 %s   경고 %s" % [int(m.deadline_num), "D-DAY" if int(m.days_left) == 0 else "D-%d" % int(m.days_left), dots]

func _set_target(m: Dictionary) -> void:
	var t := int(float(m.target))
	if t == _target_value:
		return
	_target_value = t
	_target.text = "/ " + IncData.fmt_target(t)
	_unit.position = Vector2(_target.position.x + _target.custom_minimum_size.x + 6, _target.position.y + 8)

func _write(value: int) -> void:
	var now := Time.get_ticks_msec()
	var combo := now - _last_write_ms < 600
	_last_write_ms = now
	_tear_page()
	_shown_army = value
	_army.text = IncData.fmt_target(value)
	_army.reveal = 0.0
	if _write_tween:
		_write_tween.kill()
	_write_tween = create_tween()
	_write_tween.tween_interval(0.06)
	_write_tween.tween_property(_army, "reveal", 1.0, 0.14 if combo else maxf(0.18, 0.03 * _army.text.length()))
	if not combo:
		Sfx.play_pen()

func _tear_page() -> void:
	while _flying.size() >= MAX_FLYING:
		var old: Control = _flying.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var sheet := Control.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.size = PAGE_SIZE
	sheet.position = PAGE_POS
	sheet.pivot_offset = Vector2(PAGE_SIZE.x * 0.15, 0)
	var paper := UISkin.image("ui_kraft_note_page", PAGE_SIZE, TextureRect.STRETCH_SCALE)
	paper.size = PAGE_SIZE
	sheet.add_child(paper)
	var digits := HandDigits.new()
	digits.glyph_h = _army.glyph_h
	digits.max_width = _army.max_width
	digits.text = _army.text
	digits.reveal = _army.reveal
	digits.position = _army.position
	sheet.add_child(digits)
	add_child(sheet)
	move_child(sheet, _stamp.get_index())
	_flying.append(sheet)
	var dir := Vector2(randf_range(230, 320), randf_range(-170, -110))
	var tw := sheet.create_tween().set_parallel()
	tw.tween_property(sheet, "position", sheet.position + dir, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(sheet, "rotation", randf_range(0.35, 0.7), 0.42)
	tw.tween_property(sheet, "scale", Vector2(0.82, 0.7), 0.42)
	tw.tween_property(sheet, "modulate:a", 0.0, 0.2).set_delay(0.22)
	tw.chain().tween_callback(func():
		_flying.erase(sheet)
		sheet.queue_free()
	)
	Sfx.play_paper_tear()

func _slam_stamp() -> void:
	if _stamp_tween:
		_stamp_tween.kill()
	_stamp.visible = true
	_stamp.modulate = Color(1, 1, 1, 0)
	_stamp.scale = Vector2.ONE * 2.4
	_stamp_tween = create_tween()
	_stamp_tween.tween_property(_stamp, "modulate:a", 1.0, 0.08)
	_stamp_tween.parallel().tween_property(_stamp, "scale", Vector2.ONE * 0.92, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_stamp_tween.tween_callback(func():
		Sfx.play_stamp()
		stamped.emit()
		var shake := create_tween()
		for i in 4:
			shake.tween_property(self, "rotation_degrees", 1.2 * (1 if i % 2 == 0 else -1) * (1.0 - i * 0.25), 0.035)
		shake.tween_property(self, "rotation_degrees", 0.0, 0.04)
	)
	_stamp_tween.tween_property(_stamp, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _fade_stamp() -> void:
	if _stamp_tween:
		_stamp_tween.kill()
	_stamp_tween = create_tween()
	_stamp_tween.tween_property(_stamp, "modulate", Color(1, 1, 1, 0.0), 0.5)
	_stamp_tween.tween_callback(func(): _stamp.visible = false)
