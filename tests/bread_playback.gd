extends Node

var duration: float
var elapsed := 0.0
var speed := 1.0
var paused := false
var hint := Label.new()

func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	layer.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.position.y = 18
	hint.add_theme_font_override("font", preload("res://assets/fonts/Jua-Regular.ttf"))
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_constant_override("outline_size", 6)
	hint.add_theme_color_override("font_outline_color", Color("30251e"))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	update_hint()

func update_hint() -> void:
	var bread := "크루아상" if get_parent().name == "CroissantPreview" else "바게트"
	var state := "일시정지" if paused else ("1배속" if speed == 1.0 else "0.5배속")
	hint.text = "%s  ·  %s     클릭  다시 보기     Space  정지/재생     S  속도     Tab  빵 전환     Esc  종료" % [bread,state]

func _process(delta: float) -> void:
	if paused:
		return
	elapsed = fmod(elapsed + delta * speed, duration)
	get_parent().pose(elapsed)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		elapsed = 0.0
		paused = false
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE: paused = not paused
			KEY_S: speed = 0.5 if speed == 1.0 else 1.0
			KEY_TAB:
				var next := "baguette" if get_parent().name == "CroissantPreview" else "croissant"
				get_tree().change_scene_to_file.call_deferred("res://tests/%s_preview.tscn" % next)
			KEY_ESCAPE: get_tree().quit()
			_: return
	else:
		return
	update_hint()
	get_viewport().set_input_as_handled()
