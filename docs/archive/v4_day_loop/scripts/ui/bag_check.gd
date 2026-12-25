extends Control
class_name BagCheck
## ADR-039: 취침 전 "가방에 더 챙길 먹이가 있어요" 확인 팝업. 실수만 막고 강제로 막지는 않는다.

signal open_bag
signal go_anyway

const InkUI = preload("res://scripts/ui/ink_ui.gd")
var bag_button := Button.new()
var go_button := Button.new()
var _sheet := PanelContainer.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.04, 0.06, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_sheet.add_theme_stylebox_override("panel", InkUI.sheet(InkUI.SHEET, 26, 6))
	center.add_child(_sheet)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_sheet.add_child(v)
	for line in [["가방에 더 챙길 먹이가 있어요!", 24, InkUI.YELLOW], ["에코백을 먼저 확인하고 출발할까요?", 18, InkUI.OFFWHITE]]:
		var l := InkUI.label(line[0], line[1], line[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	v.add_child(gap)
	bag_button.text = "에코백 열기"
	bag_button.custom_minimum_size = Vector2(440, 62)
	InkUI.choice_button(bag_button, 22, 0, true)
	bag_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	bag_button.pressed.connect(func(): _close(open_bag))
	v.add_child(bag_button)
	go_button.custom_minimum_size = Vector2(440, 40)
	InkUI.dark_button(go_button, 16, 6)
	go_button.add_theme_color_override("font_color", Color(InkUI.OFFWHITE, .75))
	go_button.pressed.connect(func(): _close(go_anyway))
	v.add_child(go_button)

## 빈 가방으로는 공원에 나갈 수 없어서, 그때는 이전 조합을 담아 출발한다고 버튼에 적는다.
func ask() -> void:
	go_button.text = "그냥 출발" if not GameState.bag_baits.is_empty() else "이전 조합 담고 출발"
	show()
	Sfx.play_ui_click()
	_sheet.pivot_offset = _sheet.size * .5
	_sheet.scale = Vector2.ONE * .88
	create_tween().tween_property(_sheet, "scale", Vector2.ONE, .18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _close(then: Signal) -> void:
	Sfx.play_ui_click()
	hide()
	then.emit()
