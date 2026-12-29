extends CanvasLayer
## 독립된 궤도 촬영 공간. 지상 카메라와 투척 판정은 건드리지 않는다.
const RELEASE := 1.62
const LENGTH := 2.48
var stage := SubViewport.new()
var frame := SubViewportContainer.new()
var sky := ColorRect.new()
var flash := ColorRect.new()
var camera := Camera3D.new()
var bus := Node3D.new()
var cannon := Node3D.new()
var payload := Node3D.new()
var exhaust := Node3D.new()
var antenna := Node3D.new()
var hinges: Array[Node3D] = []
var rings: Array[MeshInstance3D] = []
var pulse := OmniLight3D.new()
var sparks: Array[Node3D] = []
var coils: Array[Node3D] = []
var petals: Array[Node3D] = []
var wings: Array[Node3D] = []
var paints := {}
var elapsed := -1.
const INK := "182640"
const BLUE := "2959a2"
const WHITE := "edf4ff"
const GOLD := "ffaf34"
const LIGHT := "76edff"

func _ready() -> void:
	layer = 4
	hide()
	sky.material = ShaderMaterial.new()
	sky.material.shader = preload("res://scripts/orbit_sky.gdshader")
	for item: Control in [sky,frame,flash]:
		add_child(item)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.stretch = true
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.msaa_3d = Viewport.MSAA_2X
	frame.add_child(stage)
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	stage.add_child(camera)
	stage.add_child(bus)
	camera.current = true
	for sign_x in [-1,1]:
		var sun := DirectionalLight3D.new()
		stage.add_child(sun)
		sun.rotation_degrees = Vector3(-42,sign_x*46,0)
		sun.light_color = Color("ffeacc") if sign_x<0 else Color("93c9ff")
		sun.light_energy = 1.45 if sign_x<0 else .77
	_build()

func _part(parent: Node3D, mesh: Mesh, at: Vector3, tint: String, glow := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	var key := tint+str(glow)
	if not paints.has(key):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(tint)
		paint.roughness = .63
		if glow:
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		else:
			paint.emission_enabled = true
			paint.emission = Color(tint)*.26
		paints[key] = paint
	node.material_override = paints[key]
	parent.add_child(node)
	return node

func _box(parent: Node3D, at: Vector3, size: Vector3, tint: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(parent,mesh,at,tint)

func _drum(parent: Node3D, y: float, r: float, h: float, tint: String, glow := false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 1
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = h
	return _part(parent,mesh,Vector3.UP*y,tint,glow)

func _build() -> void:
	_drum(bus,.25,.84,1.28,WHITE)
	for y in [-.39,.89]:
		_drum(bus,y,.89,.16,INK)
		_drum(bus,y+.015,.90,.058,GOLD)
	_drum(bus,1.06,.55,.25,BLUE)
	_drum(bus,1.35,.06,.5,INK)
	bus.add_child(antenna)
	antenna.position.y = 1.45
	var dish := _drum(antenna,.12,.6,.23,WHITE)
	dish.mesh.bottom_radius = .16
	_drum(antenna,.36,.04,.36,GOLD)
	_drum(antenna,.55,.10,.12,LIGHT,true)
	for j in 12:
		var mount := Node3D.new()
		bus.add_child(mount)
		mount.rotation.y = TAU*(j+.5)/12.
		_box(mount,Vector3(0,.22,.82),Vector3(.32,.84,.08),BLUE if j%3 else INK)
		_box(mount,Vector3(0,.33,.87),Vector3(.22,.29,.06),GOLD)
	for side in [-1,1]:
		_box(bus,Vector3(side*.99,.24,0),Vector3(.58,.18,.18),GOLD)
		var panel := Node3D.new()
		bus.add_child(panel)
		panel.position = Vector3(side*1.22,.24,0)
		wings.append(panel)
		var arm := panel
		for k in 3:
			var leaf := Node3D.new()
			arm.add_child(leaf)
			leaf.position.x = .0 if k==0 else side*1.18
			hinges.append(leaf)
			arm = leaf
			var x: float = side*.58
			_box(leaf,Vector3(x,0,0),Vector3(1.145,1.62,.12),INK)
			_box(leaf,Vector3(x,0,.07),Vector3(1.10,1.56,.032),"93cdee")
			for i in 3:
				for j in 4:
					_box(leaf,Vector3(x+.36*(i-1),.38*(j-1.5),.1),Vector3(.34,.356,.025),BLUE if (i+j+k)%3 else "203c81")
			for edge in [-1,1]:
				_box(leaf,Vector3(x,edge*.81,0),Vector3(1.17,.05,.16),GOLD)
	bus.add_child(cannon)
	cannon.position.y = -.44
	_drum(cannon,-.21,.65,.42,INK)
	for j in 3:
		coils.append(_drum(cannon,-.22-j*.15,.67,.056,LIGHT,true))
	for j in 6:
		var hinge := Node3D.new()
		cannon.add_child(hinge)
		hinge.rotation.y = TAU*j/6.
		var petal := Node3D.new()
		hinge.add_child(petal)
		petal.position = Vector3(0,-.46,.48)
		petals.append(petal)
		_box(petal,Vector3(0,-.51,0),Vector3(.22,1.04,.14),WHITE)
		_box(petal,Vector3(0,-.86,.08),Vector3(.23,.19,.04),GOLD)
	# 가속 링 세 개가 포신을 따라 전개되고 격발 때 차례로 퍼진다.
	cannon.add_child(pulse)
	pulse.position.y = -1.6
	pulse.light_color = Color("74eaff")
	pulse.omni_range = 3.5
	for i in 3:
		var ring := TorusMesh.new()
		ring.inner_radius = .61
		ring.outer_radius = .66
		ring.rings = 32
		ring.ring_segments = 6
		rings.append(_part(cannon,ring,Vector3.ZERO,LIGHT if i!=1 else "ffda62",true))
	cannon.add_child(payload)
	var bread := MeshInstance3D.new()
	payload.add_child(bread)
	SwarmSim.dress_piece(bread,"bread_baguette",false)
	var bounds := bread.mesh.get_aabb()
	bread.basis = Basis(Vector3.BACK,-PI*.5).scaled(Vector3(1.7,1.,1.7)*2.12/bounds.get_longest_axis_size())
	bread.position = -(bread.basis*bounds.get_center())
	payload.add_child(exhaust)
	var plume := _drum(exhaust,1.91,.15,1.86,"ff9a24",true)
	plume.mesh.top_radius = .02
	_drum(exhaust,1.22,.17,.44,"fff4a8",true).mesh.top_radius = .07
	for i in 22:
		var spark := _drum(exhaust,0.,.021,.18,LIGHT if i%3==0 else "ffdd62",true)
		sparks.append(spark)

func stop() -> void:
	elapsed = -1.
	hide()
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED

func play() -> void:
	elapsed = 0.
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	show()
	_sample(0.)

func _process(delta: float) -> void:
	if elapsed<0.:
		return
	visible = not GameState.paused
	if not visible:
		return
	elapsed += delta
	if elapsed>=LENGTH:
		stop()
		return
	for snap in [.55,.93,1.12,1.31]:
		if elapsed>=snap and elapsed-delta<snap:
			Sfx.cue("phone_tab_tap",-14.,.68+snap*.55,70)
	if elapsed>=RELEASE and elapsed-delta<RELEASE:
		Sfx.cue("stinger_whoosh",-3.,1.45)
	_sample(elapsed)

func _sample(t: float) -> void:
	var deploy := smoothstep(.0,.73,t)
	var lock := smoothstep(.51,1.33,t)
	var wind := smoothstep(1.1,1.49,t)
	var fire := maxf(t-RELEASE,0.)
	var recoil := sin(fire*19.)*exp(-fire*7.)
	# 궤도 진입 → 패널 전개 → 포신을 지상 쪽으로 정렬하고 잠시 고정.
	bus.rotation.z = lerpf(.42,-.065,deploy)+.04*recoil
	bus.rotation.y = lerpf(-.47,.13,deploy)
	bus.position = Vector3(-1.22*(1.-deploy),.69+.38*recoil,.0)
	antenna.rotation.z = .48-.84*smoothstep(.19,.81,t)
	antenna.rotation.y = .8*deploy
	for i in wings.size():
		var side := -1. if i==0 else 1.
		wings[i].rotation.x = -.69+.85*deploy-.18*recoil
		for j in 3:
			var u := smoothstep(.04+j*.095,.46+j*.10,t)
			var vibration := sin((t-.48)*23.-.45*j)*exp(-maxf(.0,t-.48)*7.)*u
			hinges[i*3+j].rotation.y = side*((1.-u)*(.94 if j%2==0 else -1.84)+.055*vibration)
			hinges[i*3+j].rotation.z = side*(.04*vibration-.1*recoil)
	cannon.rotation.z = -.38*(1.-lock)
	cannon.position.y = -.44-.14*lock+.12*recoil
	for i in petals.size():
		var delay := .065*(i%2)
		petals[i].rotation.x = -1.11*smoothstep(.64+delay,1.09+delay,t)+.14*recoil
	for i in coils.size():
		var power := smoothstep(.76+i*.16,.97+i*.16,t)*(1.-smoothstep(RELEASE,RELEASE+.27,t))
		coils[i].scale = Vector3(1.+power*.12,1.+power*.55,1.+power*.12)
		var travel := smoothstep(.82+i*.16,1.26+i*.10,t)
		var burst := clampf((fire-i*.043)/.31,0.,1.)
		var radius := .43+.42*sin(PI*travel)+.28*travel+2.8*burst
		var ring := rings[i]
		ring.position.y = -.52-(.74+i*.5)*travel-.49*burst
		ring.scale = Vector3(radius,1.,radius)
		ring.visible = travel>.01 and burst<1.
	pulse.light_energy = 2.7*wind*(1.-smoothstep(.0,.32,fire))
	# 발사 뒤에는 위성의 반동과 분리해 탄체의 궤적을 따라간다.
	var distance := 4.*fire+19.*fire*fire
	payload.position.y = -1.28+.29*wind-distance
	payload.rotation.y = -.48*lock+fire*7.
	exhaust.visible = fire>0.
	if exhaust.visible:
		payload.global_position = Vector3(-.094-.86*fire,-.87-distance,0.)
		exhaust.scale = Vector3(1.,1.+.05*sin(fire*63.),1.)
		for i in sparks.size():
			var u := fposmod(fire*2.6+i*.163,1.)
			var radius := .16+.75*u
			var spark := sparks[i]
			spark.position = Vector3(cos(i*2.4)*radius,.52+u*2.6,sin(i*2.4)*radius)
			spark.scale = Vector3(.9,1.+u*3.,.9)*sin(u*PI)
	var track := smoothstep(.07,.49,fire)
	var drop := distance*(.82+.18*track)
	var target := Vector3(-.35*(1.-deploy)-.63*track,-.09-.57*lock-drop,0)
	var angle := .63*(1.-deploy)-.21*lock+.52*track
	var dolly := 12.4-1.65*deploy-4.7*lock+1.9*track
	camera.position = Vector3(sin(angle)*dolly,1.62-2.23*deploy-1.38*lock-drop+2.8*track,cos(angle)*dolly)
	camera.look_at(target)
	camera.rotate_object_local(Vector3.BACK,.065*(1.-deploy)-.11*track+.022*recoil)
	camera.fov = 35.+5.*recoil+6.*track
	sky.material.set_shader_parameter("clock",t)
	var flare := .65*(1.-smoothstep(0.,.095,absf(t-RELEASE)))
	flash.color = Color(1.,.95,.81,maxf(1.-smoothstep(0.,.12,t),maxf(flare,smoothstep(LENGTH-.12,LENGTH,t))))
