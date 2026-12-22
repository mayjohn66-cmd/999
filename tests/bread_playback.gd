extends Node3D

# Exercise the same rig, release sampling and landing path used in the park.
const Bait = preload("res://scripts/bait_prep_visual.gd")
var main
var index := 0
var elapsed := 0.0
var speed := 1.0
var paused := false
var hint := Label.new()

func _ready() -> void:
	GameState.save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.title_active = false
	GameState.intro_throw_pending = false
	GameState.phase = GameState.Phase.PARK_DAY
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.set_process(false)
	main.set_process_input(false)
	main.set_process_unhandled_input(false)
	main._hud.hide()
	main._title.hide()
	main._bench_baits.hide()
	main._swarm.set_process(false)
	main._swarm.flock.preview(0)
	main._camera.position = Vector3(0,2.85,11.75)
	main._camera.fov = 60
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.layer = 100
	layer.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.position.y = 18
	hint.add_theme_font_override("font",preload("res://assets/fonts/Jua-Regular.ttf"))
	hint.add_theme_font_size_override("font_size",18)
	hint.add_theme_constant_override("outline_size",6)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	index = Bait.BREADS.keys().find("bread_croissant" if name=="CroissantPreview" else "bread_baguette")
	restart()

var portion := 0

func restart(next := 0) -> void:
	portion = next
	elapsed = 0.0
	if portion==0:
		main._swarm.clear_park_fx()
	var id: String = Bait.BREADS.keys()[index]
	var size := Bait.bread_slots(id)
	var food := {"family":"bread","size":size,"id":id,"color":Color("f3dfb5")}
	main._start_swing({"throw_id":-1,"bait_def":food,"pieces":1,"portion":portion,"portions":size,"is_last":true})
	update_hint()

func update_hint() -> void:
	hint.text = "%s   ·   %s     클릭  다음 토막 / 다시 보기    Space  정지/재생    S  속도    1~3  칸별 보기    Tab  빵 전환    Esc  종료" % [Bait.BREADS.values()[index]+" %d/%d" % [portion+1,Bait.bread_slots(Bait.BREADS.keys()[index])],"정지" if paused else str(speed)+"배속"]

func _process(delta: float) -> void:
	if paused:
		return
	var dt := delta*speed
	elapsed += dt
	main._camera.look_at(main.CAM_BASE_LOOK)
	if not main._throw.is_empty():
		main._animate_throw(dt)
	else:
		main._hand_rig.hide()
	main._swarm._process(dt)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if not main._throw.is_empty():
			return
		paused = false
		restart((portion+1)%Bait.bread_slots(Bait.BREADS.keys()[index]))
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				paused = not paused
				main._eating.snd.stream_paused=paused
			KEY_S: speed = .5 if speed==1 else 1.0
			KEY_1, KEY_2, KEY_3:
				index = event.keycode-KEY_1
				paused = false
				restart()
			KEY_TAB:
				index = (index+1)%Bait.BREADS.size()
				paused = false
				restart()
			KEY_ESCAPE: get_tree().quit()
			_: return
	else:
		return
	update_hint()
	get_viewport().set_input_as_handled()
