extends TextureRect
## 플레이어가 보던 광장을 한 번 더 촬영한다. 원본 카메라는 움직이지 않는다.
const Sequence = preload("res://scripts/orbit_sequence.gd")
const CLEAR := Sequence.SWAP+.29
const HEIGHT := 82.

var feed := SubViewport.new()
var ground := Node3D.new()
var eye := Camera3D.new()
var clouds: Array[CPUParticles2D] = []
var _start := Transform3D.IDENTITY
var _fov := 0.

func _ready() -> void:
	expand_mode = EXPAND_IGNORE_SIZE
	clip_contents = true
	material = ShaderMaterial.new()
	material.shader = preload("res://scripts/orbit_ascent.gdshader")
	feed.name = "GroundViewport"
	feed.gui_disable_input = true
	feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(feed)
	ground.name = "GroundWorld"
	feed.add_child(ground)
	eye.name = "LiftCamera"
	ground.add_child(eye)
	eye.current = true
	texture = feed.get_texture()
	_make_clouds()
	stop()

func _make_clouds() -> void:
	var puff := GradientTexture2D.new()
	puff.width = 128
	puff.height = 128
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(.5,.5)
	puff.fill_to = Vector2(.5,0.)
	puff.gradient = Gradient.new()
	puff.gradient.offsets = PackedFloat32Array([0.,.43,.73,1.])
	puff.gradient.colors = PackedColorArray([Color.WHITE,Color(.98,1.,1.,.86),Color(.83,.94,1.,.33),Color(.77,.92,1.,0.)])
	for i in 2:
		var band := CPUParticles2D.new()
		band.name = "CloudBank%d"%i
		band.texture = puff
		band.emitting = false
		band.local_coords = true
		band.amount = 25 if i==0 else 16
		band.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		band.emission_rect_extents = Vector2(420.,44.)
		band.lifetime = 2.
		band.preprocess = 1.95
		band.gravity = Vector2.ZERO
		band.scale_amount_min = .48
		band.scale_amount_max = 1.24
		add_child(band)
		clouds.append(band)

func begin(camera: Camera3D) -> void:
	_start = camera.global_transform
	_fov = camera.fov
	feed.msaa_3d = camera.get_viewport().msaa_3d
	eye.near = camera.near
	eye.far = camera.far
	eye.cull_mask = camera.cull_mask
	for band in clouds:
		band.speed_scale = 1.
		band.restart()
		band.emitting = true

func suspend() -> void:
	feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for band in clouds:
		band.speed_scale = 0.

func stop() -> void:
	hide()
	ground.hide()
	feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for band in clouds:
		band.speed_scale = 1.
		band.emitting = false

func sample(t: float, motion: Sequence) -> void:
	if t>=CLEAR:
		if visible:
			stop()
		return
	show()
	ground.visible = not motion.space
	feed.render_target_update_mode = SubViewport.UPDATE_DISABLED if motion.space else SubViewport.UPDATE_ALWAYS
	var crossing := t-Sequence.SWAP
	material.set_shader_parameter("crossing",crossing)
	# 멀리 있는 층을 먼저, 가까운 입자는 더 빠르고 크게 렌즈 앞을 통과시킨다.
	for i in clouds.size():
		var band := clouds[i]
		band.speed_scale = 1.
		var u := clampf((crossing+.15-.045*i)/(.32-.07*i),0.,1.)
		band.visible = u>0. and u<1.
		band.position = size*Vector2(.5,lerpf(-.26,1.32,u))
		band.scale = Vector2.ONE*size.y/360.*lerpf(.76,1.65,u)
		band.modulate.a = sin(PI*u)*.78*smoothstep(.034,.078,absf(crossing))
	# 누를 때 눈높이를 먼저 낮추고, 화각을 벌리면서 지붕 너머로 시선을 든다.
	var up := smoothstep(Sequence.DIP,Sequence.DIP+.18,t)
	var angle := _start.basis.get_euler()
	angle.x = lerpf(angle.x-.056*motion.dip,-.14,up)-.19*smoothstep(-.36,-.22,crossing)+.95*smoothstep(-.22,.02,crossing)
	angle.z = lerpf(angle.z,-.024,motion.dip)+.15*motion.widen
	var lift := HEIGHT*motion.height-.14*motion.dip
	eye.global_transform = Transform3D(Basis.from_euler(angle),_start.origin+Vector3.UP*lift)
	eye.fov = lerpf(_fov-9.*motion.dip,Sequence.WIDE,motion.widen)
