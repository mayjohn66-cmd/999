extends CanvasLayer
## 독립된 궤도 촬영 공간. 지상 카메라와 투척 판정은 건드리지 않는다.
const RELEASE := 1.62
const LENGTH := 2.48
var stage := SubViewport.new()
var frame := SubViewportContainer.new()
var sky := ColorRect.new()
var radiance := ColorRect.new()
var motes: Array[MeshInstance3D] = []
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
	radiance.material = ShaderMaterial.new()
	radiance.material.shader = preload("res://scripts/orbit_light.gdshader")
	for item: Control in [sky,frame,radiance,flash]:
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
		sun.light_energy = 1.12 if sign_x<0 else .56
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
			paint.emission = Color(tint)*.19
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

const STEEL := "657e9d"
const AMBER := "d46b19"
const SHELL := "c6d7e9"
var cell_paint := ShaderMaterial.new()

# 높이와 반지름으로 지정한 단면을 회전시켜 단차와 접시 안쪽까지 만든다.
func _profile(parent: Node3D, rows: Array, tint: String) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows.size()-1:
		for j in 16:
			var a := TAU*j/16.
			var b := TAU*(j+1)/16.
			var points: Array[Vector3] = []
			for row: Vector2 in [rows[i],rows[i+1]]:
				for theta: float in [a,b]:
					points.append(Vector3(row.y*sin(theta),row.x,row.y*cos(theta)))
			for k in [0,2,1,1,2,3]:
				surface.add_vertex(points[k])
	surface.generate_normals()
	_part(parent,surface.commit(),Vector3.ZERO,tint)

func _dish() -> void:
	_drum(bus,1.12,.29,.19,INK)
	_drum(bus,1.22,.23,.08,GOLD)
	_drum(bus,1.33,.10,.20,STEEL)
	bus.add_child(antenna)
	antenna.position.y = 1.40
	_profile(antenna,[Vector2(-.06,.12),Vector2(.02,.34),Vector2(.20,.65),Vector2(.25,.65),
		Vector2(.11,.32),Vector2(.085,.07)],WHITE)
	_profile(antenna,[Vector2(.18,.636),Vector2(.20,.675),Vector2(.25,.675),Vector2(.26,.63)],INK)
	_drum(antenna,.05,.145,.17,BLUE)
	for j in 3:
		var brace := Node3D.new()
		antenna.add_child(brace)
		brace.rotation.y = TAU*j/3.
		_box(brace,Vector3(0,.36,.24),Vector3(.026,.027,.52),STEEL).rotation.x = .59
	_drum(antenna,.51,.106,.14,GOLD)
	_drum(antenna,.605,.073,.055,LIGHT,true)

func _hull() -> void:
	_drum(bus,.26,.90,1.32,INK)
	_profile(bus,[Vector2(-.48,.68),Vector2(-.29,.99),Vector2(-.15,.99),Vector2(-.11,.9)],SHELL)
	_profile(bus,[Vector2(.72,.90),Vector2(.78,.99),Vector2(.90,.99),Vector2(1.075,.69),Vector2(1.08,.20)],WHITE)
	for y in [-.14,.74]:
		_drum(bus,y,.975,.056,GOLD)
	_drum(bus,-.41,.805,.09,INK)
	_drum(bus,-.46,.75,.045,AMBER)
	# 회전하는 발사부와 고정된 본체 사이의 구면 관절
	var socket := SphereMesh.new()
	socket.radius = .55
	socket.height = .88
	socket.radial_segments = 16
	socket.rings = 7
	_part(bus,socket,Vector3(0,-.445,0),STEEL)
	for j in 8:
		var bay := Node3D.new()
		bus.add_child(bay)
		bay.rotation.y = TAU*j/8.
		_box(bay,Vector3(0,.30,.866),Vector3(.68,.75,.117),WHITE if j%2==0 else SHELL)
		if j%2:
			_box(bay,Vector3(0,.30,.938),Vector3(.48,.54,.06),INK)
			for i in 4:
				_box(bay,Vector3(0,.14+i*.107,.98),Vector3(.40,.042,.055),STEEL)
			_box(bay,Vector3(0,.625,.94),Vector3(.28,.05,.04),GOLD)
	# 정면 광학 센서와 양쪽 상태등
	var scope := Node3D.new()
	bus.add_child(scope)
	scope.position = Vector3(0,.305,.918)
	scope.rotation.x = PI*.5
	_drum(scope,.03,.38,.14,INK)
	_drum(scope,.105,.32,.085,GOLD)
	_drum(scope,.153,.265,.06,"10213d")
	_drum(scope,.188,.211,.031,"1376a3")
	_drum(scope,.211,.15,.028,LIGHT,true)
	_drum(scope,.233,.071,.021,"ffffff",true).position += Vector3(-.055,0,-.052)
	for side in [-1,1]:
		_box(bus,Vector3(side*.45,.31,.883),Vector3(.09,.54,.09),INK)
		for i in 3:
			_box(bus,Vector3(side*.45,.17+i*.135,.932),Vector3(.055,.073,.02),GOLD if i==2 else LIGHT)
		var axle := Node3D.new()
		bus.add_child(axle)
		axle.position.y = .24
		axle.rotation.z = -side*PI*.5
		_drum(axle,1.07,.155,.35,STEEL)
		_drum(axle,.995,.24,.14,INK)
		_drum(axle,1.1,.192,.075,GOLD)
		_drum(axle,1.2,.123,.12,INK)
		var mast := Node3D.new()
		bus.add_child(mast)
		mast.position = Vector3(side*.64,1.,-.25)
		mast.rotation.z = -side*.24
		_drum(mast,.08,.084,.19,INK)
		_drum(mast,.31,.024,.36,STEEL)
		_drum(mast,.51,.047,.08,"ff6739",true)

func _panel(leaf: Node3D, side: int) -> void:
	var x := side*.58
	_box(leaf,Vector3(x,0,0),Vector3(1.145,1.62,.098),INK)
	for edge in [-1,1]:
		var cells := QuadMesh.new()
		cells.size = Vector2(1.04,1.48)
		var panel := _part(leaf,cells,Vector3(x,0,edge*.054),INK)
		panel.material_override = cell_paint
		_box(leaf,Vector3(x,edge*.793,0),Vector3(1.13,.046,.132),GOLD)
		_box(leaf,Vector3(x+edge*.546,0,0),Vector3(.035,1.54,.117),STEEL)
		_drum(leaf,edge*.50,.065,.30,INK)
		_drum(leaf,edge*.50,.069,.14,GOLD)

func _clamp(petal: Node3D) -> void:
	_box(petal,Vector3(0,-.44,0),Vector3(.235,.87,.16),INK)
	_box(petal,Vector3(0,-.44,.08),Vector3(.295,.60,.12),SHELL)
	_box(petal,Vector3(0,-.43,.148),Vector3(.16,.40,.035),BLUE)
	_box(petal,Vector3(0,-.43,.17),Vector3(.057,.30,.019),LIGHT)
	_box(petal,Vector3(0,-.46,-.09),Vector3(.142,.57,.048),STEEL)
	_box(petal,Vector3(0,-.46,-.12),Vector3(.061,.43,.015),LIGHT)
	_box(petal,Vector3(0,-.82,.028),Vector3(.25,.15,.21),GOLD)
	_box(petal,Vector3(0,-.938,-.005),Vector3(.21,.10,.15),INK)
	_box(petal,Vector3(0,-.94,.076),Vector3(.134,.043,.022),LIGHT)
	var joint := _drum(petal,0.,.14,.335,STEEL)
	joint.rotation.z = PI*.5
	for side in [-1,1]:
		var bolt := _drum(petal,0.,.082,.04,GOLD)
		bolt.rotation.z = PI*.5
		bolt.position.x = side*.176

func _build() -> void:
	cell_paint.shader = preload("res://scripts/orbit_cells.gdshader")
	_hull()
	_dish()
	for side in [-1,1]:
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
			_panel(leaf,side)
	bus.add_child(cannon)
	cannon.position.y = -.44
	_drum(cannon,-.23,.65,.55,INK)
	_drum(cannon,-.12,.70,.075,AMBER)
	for j in 3:
		coils.append(_drum(cannon,-.22-j*.15,.67,.032,LIGHT,true))
	for j in 6:
		var hinge := Node3D.new()
		cannon.add_child(hinge)
		hinge.rotation.y = TAU*j/6.
		var petal := Node3D.new()
		hinge.add_child(petal)
		petal.position = Vector3(0,-.46,.48)
		petals.append(petal)
		_clamp(petal)
	# 가속 링 세 개가 포신을 따라 전개되고 격발 때 차례로 퍼진다.
	cannon.add_child(pulse)
	pulse.position.y = -1.6
	pulse.light_color = Color("74eaff")
	pulse.omni_range = 3.5
	for i in 3:
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE*1.83
		var ring := _part(cannon,plane,Vector3.ZERO,LIGHT,true)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scripts/orbit_ring.gdshader")
		mat.set_shader_parameter("tint",Color(LIGHT if i!=1 else "ffcb38"))
		ring.material_override = mat
		rings.append(ring)
	for i in 36:
		motes.append(_drum(cannon,0.,.013,.095,LIGHT if i%3 else "ffdf77",true))
	cannon.add_child(payload)
	var bread := MeshInstance3D.new()
	payload.add_child(bread)
	SwarmSim.dress_piece(bread,"bread_baguette",false)
	var bounds := bread.mesh.get_aabb()
	bread.basis = Basis(Vector3.BACK,-PI*.5).scaled(Vector3(1.55,1.,1.55)*2.12/bounds.get_longest_axis_size())
	bread.position = -(bread.basis*bounds.get_center())
	payload.add_child(exhaust)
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
	antenna.rotation.x = .25+.38*deploy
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
		coils[i].scale = Vector3(1.+power*.12,1.+power*.32,1.+power*.12)
		var travel := smoothstep(.82+i*.16,1.26+i*.10,t)
		var burst := clampf((fire-i*.043)/.31,0.,1.)
		var radius := .43+.42*sin(PI*travel)+.28*travel+2.8*burst
		var ring := rings[i]
		ring.position.y = -.52-(.74+i*.5)*travel-.49*burst
		ring.scale = Vector3(radius,1.,radius)
		ring.visible = travel>.01 and burst<1.
		ring.material_override.set_shader_parameter("phase",(.55 if i!=1 else -.55)*(t+.6*wind))
		ring.material_override.set_shader_parameter("fade",smoothstep(0.,.24,travel)*(1.-burst))
	var charge := smoothstep(.81,1.55,t)*(1.-smoothstep(0.,.14,fire))
	for i in motes.size():
		var mote := motes[i]
		var u := fposmod(t*1.62+i*.618,1.)
		var a := i*2.4+t*2.
		var outward := Vector3(cos(a),0,sin(a))
		var path := outward*(.88+.54*sin(i*3.7))+Vector3.DOWN*1.12
		mote.visible = charge>.01
		mote.position = Vector3.DOWN*.68+path*(1.-u*u)
		mote.quaternion = Quaternion(Vector3.UP,path.normalized())
		mote.scale = Vector3(1.,.5+u*1.8,1.)*maxf(.001,charge*sin(PI*u))
	pulse.light_energy = .87*wind*(1.-smoothstep(.0,.32,fire))
	# 발사 뒤에는 위성의 반동과 분리해 탄체의 궤적을 따라간다.
	var distance := 4.*fire+19.*fire*fire
	payload.position.y = -1.28+.29*wind-distance
	payload.rotation.y = -.22*lock+fire*1.1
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
	var target := Vector3(-.35*(1.-deploy)-.63*track,.045-.68*lock-drop,0)
	var angle := .63*(1.-deploy)-.21*lock+.52*track
	var dolly := 12.4-1.1*deploy-4.92*lock+1.9*track
	camera.position = Vector3(sin(angle)*dolly,1.62-2.23*deploy-1.38*lock-drop+2.8*track,cos(angle)*dolly)
	camera.look_at(target)
	camera.rotate_object_local(Vector3.BACK,.065*(1.-deploy)-.11*track+.022*recoil)
	camera.fov = 35.+5.*recoil+6.*track
	sky.material.set_shader_parameter("clock",t)
	var viewport_size := Vector2(stage.size)
	var light := radiance.material as ShaderMaterial
	light.set_shader_parameter("clock",t)
	light.set_shader_parameter("charge",charge)
	light.set_shader_parameter("fire",t-RELEASE)
	light.set_shader_parameter("muzzle",camera.unproject_position(cannon.to_global(Vector3.DOWN*.78))/viewport_size)
	light.set_shader_parameter("tail",camera.unproject_position(payload.to_global(Vector3.UP*1.03))/viewport_size)
	light.set_shader_parameter("nose",camera.unproject_position(payload.to_global(Vector3.DOWN*1.03))/viewport_size)
	var flare := .18*(1.-smoothstep(0.,.095,absf(t-RELEASE)))
	flash.color = Color(1.,.95,.81,maxf(1.-smoothstep(0.,.12,t),maxf(flare,smoothstep(LENGTH-.12,LENGTH,t))))
