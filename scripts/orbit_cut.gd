extends CanvasLayer
## 독립된 궤도 촬영 공간. 지상 카메라와 투척 판정은 건드리지 않는다.
const RELEASE := .93
const LENGTH := 1.43
var stage := SubViewport.new()
var frame := SubViewportContainer.new()
var sky := ColorRect.new()
var flash := ColorRect.new()
var camera := Camera3D.new()
var bus := Node3D.new()
var cannon := Node3D.new()
var payload := Node3D.new()
var exhaust := Node3D.new()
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
	var dish := _drum(bus,1.57,.6,.23,WHITE)
	dish.mesh.bottom_radius = .16
	_drum(bus,1.81,.04,.36,GOLD)
	_drum(bus,2.,.10,.12,LIGHT,true)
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
		for k in 3:
			var x: float = side*(.58+k*1.18)
			_box(panel,Vector3(x,0,0),Vector3(1.145,1.62,.12),INK)
			_box(panel,Vector3(x,0,.07),Vector3(1.10,1.56,.032),"93cdee")
			for i in 3:
				for j in 4:
					_box(panel,Vector3(x+.36*(i-1),.38*(j-1.5),.1),Vector3(.34,.356,.025),BLUE if (i+j+k)%3 else "203c81")
			for edge in [-1,1]:
				_box(panel,Vector3(x,edge*.81,0),Vector3(1.17,.05,.16),GOLD)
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
	if elapsed>=RELEASE and elapsed-delta<RELEASE:
		Sfx.cue("stinger_whoosh",-3.,1.45)
	_sample(elapsed)

func _sample(t: float) -> void:
	var focus := smoothstep(.02,.83,t)
	var fire := maxf(t-RELEASE,0.)
	var follow := smoothstep(0.,.47,fire)
	var recoil := sin(fire*23.)*exp(-fire*10.)
	bus.rotation.z = lerpf(.21,-.045,focus)
	bus.rotation.y = lerpf(-.24,.15,focus)
	bus.position.y = .75+.3*recoil
	for i in wings.size():
		wings[i].rotation.x = -.28+.37*focus
	for i in petals.size():
		petals[i].rotation.x = -.93*smoothstep(.38,.83,t)+.12*recoil
	for i in coils.size():
		var power := smoothstep(.28+i*.14,.5+i*.14,t)*(1.-smoothstep(.94,1.28,t))
		coils[i].scale = Vector3(1.+power*.12,1.+power*1.1,1.+power*.12)
	payload.position.y = -1.22+.34*focus-38.*fire*fire
	payload.rotation.y = fire*6.
	exhaust.visible = fire>0.
	if exhaust.visible:
		for i in sparks.size():
			var u := fposmod(fire*3.1+i*.163,1.)
			var radius := .16+.7*u
			var spark := sparks[i]
			spark.position = Vector3(cos(i*2.4)*radius,.52+u*2.4,sin(i*2.4)*radius)
			spark.scale = Vector3(.9,1.+u*3.,.9)*sin(u*PI)
	var drop := 35.*fire*fire
	var target := Vector3(0,-.16-drop,0)
	camera.position = Vector3(2.7-2.*focus,-1.4+1.6*focus-drop,10.2-3.65*focus+follow*1.8)
	camera.look_at(target)
	camera.fov = 36.+4.*follow
	sky.material.set_shader_parameter("clock",t)
	flash.color = Color(1.,.94,.73,maxf(1.-smoothstep(0.,.12,t),maxf(.86*(1.-smoothstep(0.,.13,absf(t-RELEASE))),smoothstep(1.32,LENGTH,t))))
