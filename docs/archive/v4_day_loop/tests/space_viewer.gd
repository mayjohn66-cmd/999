extends Node3D

# Standalone inspection scene. Use the game builders without mounting the
# gameplay controller, HUD, player hands or throw input.
const VIEWS := [
	["광장",Vector3(0,2.85,11.75),Vector3(0,2.85,-13),46.0],
	["조감도",Vector3(38,41,55),Vector3(0,2,-7),40.0],
	["쉼터",Vector3(18.05,1.66,2.55),Vector3(18.05,1.47,-2.8),53.0],
	["데크 정원",Vector3(3,10,15),Vector3(13.6,.6,4),58.0],
	["주차장",Vector3(-8.65,1.7,2.3),Vector3(-13.5,1,-4),53.0],
	["복도",Vector3(.36,1.15,88.54),Vector3(-.68,1.08,83.8),67.0],
	["자취방",Vector3(.15,1.7,82.65),Vector3(-.12,1.13,77.65),74.0],
]
const FONT := preload("res://assets/fonts/Jua-Regular.ttf")
const INK := Color("182f38")
const MINT := Color("98e3ca")
var camera := Camera3D.new()
var park := Node3D.new()
var home := Node3D.new()
var ui := CanvasLayer.new()
var buttons: Array[Button] = []
var selected := 0
var looking := false
var loading_home := true

func _ready() -> void:
	GameState.save_enabled = false
	GameState.settings_save_enabled = false
	Sfx.muted = true
	Sfx._bgm_player.stop()
	get_window().title = "구구단  |  공간 뷰어"
	add_child(park)
	add_child(home)
	DioramaBuilder.build_plaza(park)
	add_child(camera)
	camera.near = .035
	camera.far = 180
	camera.current = true
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("48a9e6")
	sky_material.sky_horizon_color = Color("d8f3ff")
	sky_material.ground_bottom_color = Color("6ba368")
	sky_material.ground_horizon_color = Color("b7e4c7")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_material
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff6e8")
	env.ambient_light_energy = .5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff5df")
	sun.light_energy = .96
	sun.rotation_degrees = Vector3(-42,-28,0)
	add_child(sun)
	_toolbar()
	jump(0)

func _panel(color: Color, pad: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(8)
	style.set_content_margin_all(7)
	style.content_margin_left = pad
	style.content_margin_right = pad
	return style

func _toolbar() -> void:
	add_child(ui)
	var shell := PanelContainer.new()
	ui.add_child(shell)
	shell.add_theme_stylebox_override("panel",_panel(Color("102b36ee"),9))
	shell.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	shell.grow_horizontal = Control.GROW_DIRECTION_BOTH
	shell.position.y = 17
	var bar := HBoxContainer.new()
	shell.add_child(bar)
	bar.add_theme_constant_override("separation",5)
	for i in VIEWS.size():
		var b := Button.new()
		b.text = "%d  %s" % [i+1,VIEWS[i][0]]
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.add_theme_font_override("font",FONT)
		b.add_theme_font_size_override("font_size",18)
		for state in ["normal","hover","pressed","hover_pressed"]:
			var active: bool = state.contains("pressed")
			var fill := MINT if active else (Color("355463") if state=="hover" else Color.TRANSPARENT)
			b.add_theme_stylebox_override(state,_panel(fill,15))
			b.add_theme_color_override("font_"+state+"_color",INK if active else Color.WHITE)
		b.pressed.connect(jump.bind(i))
		bar.add_child(b)
		buttons.append(b)
	var help := Label.new()
	ui.add_child(help)
	help.text = "우클릭 드래그  시점    ·    WASD  이동    ·    Q / E  하강 / 상승    ·    Shift  가속    ·    휠  줌    ·    R  원위치    ·    H  안내 숨기기    ·    Esc  종료"
	help.add_theme_font_override("font",FONT)
	help.add_theme_font_size_override("font_size",16)
	help.add_theme_stylebox_override("normal",_panel(Color("102b36e5"),16))
	help.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help.offset_top -= 18
	help.offset_bottom -= 18

func jump(index: int) -> void:
	selected = index
	park.visible = index<5
	home.visible = not park.visible
	if home.visible and loading_home:
		DioramaBuilder.build_home_room(home)
		loading_home = false
	var view: Array = VIEWS[index]
	camera.position = view[1]
	camera.look_at(view[2])
	camera.fov = view[3]
	for i in buttons.size():
		buttons[i].set_pressed_no_signal(i==index)

func _look(enabled: bool) -> void:
	looking = enabled
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if enabled else Input.MOUSE_MODE_VISIBLE

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and looking:
		_look(false)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_RIGHT: _look(event.pressed)
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					camera.fov = clampf(camera.fov+(-3 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 3),18,95)
	elif event is InputEventMouseMotion and looking:
		var rot := camera.rotation
		var sensitivity := .0023*camera.fov/60
		rot.y -= event.relative.x*sensitivity
		rot.x = clampf(rot.x-event.relative.y*sensitivity,-1.555,1.555)
		camera.rotation = rot
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode>=KEY_1 and event.keycode<KEY_1+VIEWS.size():
			jump(event.keycode-KEY_1)
		match event.keycode:
			KEY_R: jump(selected)
			KEY_H: ui.visible = not ui.visible
			KEY_ESCAPE:
				_look(false)
				get_tree().quit()

func _axis(positive: Key, negative: Key) -> float:
	return float(Input.is_physical_key_pressed(positive))-float(Input.is_physical_key_pressed(negative))

func _process(delta: float) -> void:
	if not get_window().has_focus():
		return
	var move := camera.basis.x*_axis(KEY_D,KEY_A)-camera.basis.z*_axis(KEY_W,KEY_S)
	move += Vector3.UP*_axis(KEY_E,KEY_Q)
	var speed := 1.65 if home.visible else 5.2
	if Input.is_key_pressed(KEY_SHIFT):
		speed *= 3.0
	camera.position += move.normalized()*speed*minf(delta,.06)

