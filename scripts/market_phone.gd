extends TextureRect

signal clicked_outside     # 폰 바깥을 누르거나 오른쪽 단추를 눌렀다

# Model units are display pixels. Orthographic projection keeps text crisp and
# makes the inverse projected screen transform exact, including during tilt.
const DISPLAY := Vector2i(350, 626)
var app := SubViewport.new()
var stage := SubViewport.new()
var grip := Node3D.new()
var glass := ShaderMaterial.new()
var focus := ShaderMaterial.new()
var pocket := 0.0
var clock := 0.0
var screen_transform := Transform2D.IDENTITY
var touch := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage.size = Vector2i(1280,720)
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.gui_disable_input = true
	add_child(stage)
	app.size = DISPLAY
	app.disable_3d = true
	stage.add_child(app)
	texture = stage.get_texture()
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 720
	camera.position.z = 1000
	stage.add_child(camera)
	stage.add_child(grip)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30,-38,0)
	key.light_color = Color("#ffe5c9")
	key.light_energy = 0.95
	stage.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(18,54,0)
	fill.light_color = Color("#c9dbff")
	fill.light_energy = 0.48
	stage.add_child(fill)
	var blur := Shader.new()
	blur.code = """
shader_type canvas_item;
uniform sampler2D park : hint_screen_texture, filter_linear_mipmap;
uniform float amount;
void fragment(){
	vec3 bg = textureLod(park, SCREEN_UV, amount * 2.45).rgb;
	float vignette = dot(SCREEN_UV-0.5,SCREEN_UV-0.5);
	COLOR = vec4(bg * (1.0 - amount * (0.18+0.54*vignette)) * vec3(1.0,0.93,0.89),1.);
}"""
	focus.shader = blur
	_build_hand()
	_build_phone()
	visibility_changed.connect(_power)
	_power()

func _power() -> void:
	var enabled := is_visible_in_tree()
	set_process(enabled)
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
	app.render_target_update_mode = stage.render_target_update_mode
	# 안쪽 화면은 뷰포트가 따로라 폰이 숨은 것을 모른다. 넣어 둔 동안은 아무 일도 하지 않게 재운다.
	app.process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
	if enabled:
		clock = 0
		touch = 0
		_pose()

func _part(mesh: Mesh, pos: Vector3, col: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.88
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	part.material_override = mat
	part.mesh = mesh
	part.position = pos
	grip.add_child(part)
	return part

func _joint(a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var capsule := CapsuleMesh.new()
	capsule.radial_segments = 16
	capsule.rings = 6
	capsule.height = a.distance_to(b) + 2*radius
	capsule.radius = radius
	var node := _part(capsule, (a+b)/2, color)
	node.quaternion = Quaternion(Vector3.UP, (b-a).normalized())

const Fingers = preload("res://scripts/finger_rig.gd")
var fingers: Array[Fingers] = []
var hands: Array[Node3D] = []
var _tap_side := 0

func _build_hand() -> void:
	for side in [1, -1]:
		var rig := Fingers.new(side)
		fingers.append(rig)
		var arm := rig.model
		var pivot := Node3D.new()
		grip.add_child(pivot)
		pivot.add_child(arm)
		hands.append(pivot)
		var anchor := Vector3(-0.24, 0, 0.145) if side == 1 else Vector3(0.215, 0, 0.175)
		arm.position = -anchor

func _hold(t: float) -> void:
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var release := smoothstep(0.0, 0.37, t) if i == 1 else 0.0
		var hand := hands[i]
		# Keep the right hand fixed on the rail. The other hand enters from below.
		var press := sin(PI*touch) if i == _tap_side else 0.0
		fingers[i].hold_phone(release, press, 0.12*sin(clock*2.2+i))
		# The two scanned hands have different thumb lengths. Seat each pad
		# on the glass, then rotate the wrist to wrap the fingers behind it.
		var seat := Vector3(254, -154, -49) if i == 0 else Vector3(-255, -166, -32)
		hand.position = seat + Vector3(-300, -370, 40)*release
		var roll := Basis(Vector3.BACK, deg_to_rad(-side*49))
		var pitch := Basis(Vector3.RIGHT, deg_to_rad(-18 + release*18))
		var yaw := Basis(Vector3.UP, deg_to_rad(-side*67))
		var twist := Basis(Vector3.BACK, deg_to_rad(-side*26))
		hand.basis = (roll * pitch * yaw * twist).scaled(Vector3.ONE*1220)
	glass.set_shader_parameter("support", 1.0 - smoothstep(0.0, 0.05, t))

# Extruded rounded rectangle with a UV-mapped front face.
func _slab(w: float, h: float, radius: float, z: float, depth: float, color: Color) -> MeshInstance3D:
	var edge: Array[Vector3] = []
	for quadrant in 4:
		var a := quadrant * PI/2
		var center := Vector2.from_angle(a + PI/4).sign() * (Vector2(w,h)/2 - Vector2.ONE*radius)
		for i in 13:
			var pt := center + Vector2.from_angle(a + i*PI/24)*radius
			edge.append(Vector3(pt.x,pt.y,0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in edge.size():
		var a := edge[i]
		var b := edge[(i+1)%edge.size()]
		var d := Vector3.BACK * depth
		var vertices := [Vector3.ZERO,b,a]
		if depth > 0:
			vertices.append_array([a,b,b-d, a,b-d,a-d])
		for v: Vector3 in vertices:
			st.set_uv(Vector2(0.5+v.x/w,0.5-v.y/h))
			st.add_vertex(v)
	st.generate_normals()
	return _part(st.commit(),Vector3(0,0,z),color)

func _build_phone() -> void:
	_slab(383,659,49,-6,32,Color("#35445b"))
	_slab(381,657,48,-4,5,Color("#a2b2c3"))
	_slab(377,653,46,-1,5,Color("#10121a"))
	for y in [162,91,-12]:
		var key := BoxMesh.new()
		key.size = Vector3(9,54 if y != -12 else 76,14)
		_part(key,Vector3(-193 if y != -12 else 193,y,-20),Color("#69788f"))
	var screen := _slab(DISPLAY.x, DISPLAY.y, 34, 0, 0, Color.WHITE)
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded;
uniform sampler2D app_tex : source_color, filter_linear;
uniform float light;
uniform float angle;
uniform float support;
void fragment(){
	vec3 c = texture(app_tex,UV).rgb;
	float d = UV.x + UV.y*1.35 + angle;
	float shine = (1.0-smoothstep(0.0,0.08,abs(d-0.47)))*0.10 + (1.0-smoothstep(0.1,0.72,d))*0.08;
	// Soft contact at the two thumb pads, in display pixels.
	vec2 px = UV * vec2(350.,626.);
	float left = support * (1. - smoothstep(15.,46.,distance(px,vec2(-9.,430.))));
	float right = 1. - smoothstep(15.,46.,distance(px,vec2(359.,423.)));
	c *= 1. - 0.32 * (left + right);
	ALBEDO = mix(vec3(0.014,0.019,0.034),c,light) + shine;
}"""
	glass.shader = shader
	glass.set_shader_parameter("app_tex",app.get_texture())
	screen.material_override = glass
	_slab(94,25,12,1,1,Color("#080910")).position.y = 289
	_slab(102,5,2,1,1,Color("#101119")).position.y = -301
	_slab(58,4,2,1,1,Color("#526078")).position.y = 319
	_joint(Vector3(33,289,2),Vector3(33,289.1,2),7,Color("#243248"))
	_joint(Vector3(34,291,8),Vector3(34,291.1,8),2,Color("#8bb9de"))

func draw_status(bar: Control) -> void:
	var ink := Color("#24242c")
	var x := bar.size.x - 34
	bar.draw_string(preload("res://assets/fonts/Pretendard-Bold.otf"), Vector2(x-56,15), "5G  14%", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
	for i in 4:
		bar.draw_rect(Rect2(x-76+i*4, 13-i*2, 3, i*2+3), ink)
	bar.draw_rect(Rect2(x, 6, 19, 10), ink, false, 1.5)
	bar.draw_rect(Rect2(x+20, 9, 2, 4), ink)
	bar.draw_rect(Rect2(x+2, 8, 3, 6), Color("#d83129"))

func _process(delta: float) -> void:
	clock += delta
	touch = move_toward(touch,0,delta*6)
	_pose()

func _pose() -> void:
	var t := maxf(pocket, pocket*0.16)
	_hold(t)
	grip.position = Vector3(395*t, -830*t + sin(clock*2.2)*1.8 - touch*2,0)
	grip.rotation_degrees = Vector3(-4+28*t+touch, -7-34*t+sin(clock*1.6), 2.0-21*t+0.23*sin(clock*1.9))
	grip.scale = Vector3.ONE * (1.0 - 0.19*t)
	focus.set_shader_parameter("amount", 1.0-smoothstep(0.02,0.9,t))
	glass.set_shader_parameter("light", 1.0-smoothstep(0.04,0.32,t))
	glass.set_shader_parameter("angle", grip.rotation.y*1.7)
	var b := grip.basis
	var axis_x := Vector2(b.x.x,-b.x.y)
	var axis_y := Vector2(-b.y.x,b.y.y)
	var center := Vector2(640+grip.position.x,360-grip.position.y)
	screen_transform = Transform2D(axis_x,axis_y,center-axis_x*DISPLAY.x/2-axis_y*DISPLAY.y/2)
	screen_transform = screen_transform.scaled(size / Vector2(stage.size))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		var at: Vector2 = screen_transform.affine_inverse() * event.position
		if event.button_index == MOUSE_BUTTON_RIGHT or not Rect2(-24,-24,DISPLAY.x+48,DISPLAY.y+48).has_point(at):
			accept_event()
			clicked_outside.emit()
			return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_tap_side = 0 if (screen_transform.affine_inverse() * event.position).x >= DISPLAY.x*0.5 else 1
		touch = 1
	app.push_input(event.xformed_by(screen_transform.affine_inverse()), true)
	accept_event()
