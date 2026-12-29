extends CanvasLayer
## 독립된 궤도 촬영 공간. 지상 카메라와 투척 판정은 건드리지 않는다.
const RELEASE := 3.10
const CHASE := RELEASE+.105
const LENGTH := 4.40
const UPLINK := .058
const RETURN := LENGTH-.092
const HALF_LOAF := 1.06
const LOAF_TURN := -.12
const WAVE_START := 1.66
const WAVE_STEP := .19
const INK := "182640"
const BLUE := "2959a2"
const WHITE := "edf4ff"
const GOLD := "ffaf34"
const LIGHT := "76edff"
const STEEL := "657e9d"
const AMBER := "d46b19"
const SHELL := "c6d7e9"

var uplink_at := Vector3.ZERO
var return_at := Vector3.ZERO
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
var jets: Array[MeshInstance3D] = []
var jet_paint := ShaderMaterial.new()
var hinges: Array[Node3D] = []
var rings: Array[MeshInstance3D] = []
var pulse := OmniLight3D.new()
var sparks: Array[Node3D] = []
var coils: Array[MeshInstance3D] = []
var petals: Array[Node3D] = []
var wings: Array[Node3D] = []
var lens := Node3D.new()
var iris := ShaderMaterial.new()
var panels: Array[ShaderMaterial] = []
var breech := Node3D.new()
var collar := Node3D.new()
var paints := {}
var elapsed := -1.

func _ready() -> void:
	layer = 4
	hide()
	sky.material = ShaderMaterial.new()
	sky.material.shader = preload("res://scripts/orbit_sky.gdshader")
	radiance.material = ShaderMaterial.new()
	radiance.material.shader = preload("res://scripts/orbit_light.gdshader")
	flash.material = ShaderMaterial.new()
	flash.material.shader = preload("res://scripts/orbit_transition.gdshader")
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

# 펼쳐진 전지가 바깥에서 안쪽으로 점등되고 센서의 조리개가 닫힌다.
func _sensor() -> void:
	bus.add_child(lens)
	lens.position = Vector3(0,.305,.918)
	_drum(lens,.03,.38,.14,INK)
	_drum(lens,.105,.32,.085,GOLD)
	_drum(lens,.153,.27,.06,"10213d")
	_drum(lens,.189,.225,.035,"1376a3")
	var glass := QuadMesh.new()
	glass.size = Vector2.ONE*.435
	iris.shader = preload("res://scripts/orbit_lens.gdshader")
	var optic := _part(lens,glass,Vector3.UP*.21,INK)
	optic.rotation.x = -PI*.5
	optic.material_override = iris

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
	_sensor()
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
		_thrusters(side)

func _thrusters(side: int) -> void:
	# 몸통이 기울 때 위아래로 짝을 이뤄 자세를 잡는 가스 노즐.
	var mount := Node3D.new()
	bus.add_child(mount)
	mount.position = Vector3(.91*side,.30,.57)
	_box(mount,Vector3.ZERO,Vector3(.21,.81,.23),INK)
	_box(mount,Vector3.FORWARD*.012,Vector3(.23,.48,.29),STEEL)
	_box(mount,Vector3.BACK*.14,Vector3(.135,.27,.025),WHITE)
	for direction in [1,-1]:
		var nozzle := Node3D.new()
		mount.add_child(nozzle)
		nozzle.position.y = direction*.40
		nozzle.rotation.z = 0. if direction>0 else PI
		_drum(nozzle,.03,.082,.12,GOLD)
		_drum(nozzle,.122,.106,.10,INK)
		_drum(nozzle,.176,.079,.012,LIGHT,true)
		var plume := CylinderMesh.new()
		plume.radial_segments = 10
		plume.rings = 1
		plume.bottom_radius = .073
		plume.top_radius = .22
		plume.height = 1.
		plume.cap_bottom = false
		plume.cap_top = false
		var jet := _part(nozzle,plume,Vector3.ZERO,LIGHT,true)
		jet.material_override = jet_paint
		jets.append(jet)

func _panel(leaf: Node3D, side: int, segment: int) -> void:
	var cell_paint := ShaderMaterial.new()
	cell_paint.shader = preload("res://scripts/orbit_cells.gdshader")
	cell_paint.set_shader_parameter("wing",Vector2(side,segment))
	panels.append(cell_paint)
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
	jet_paint.shader = preload("res://scripts/orbit_jet.gdshader")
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
			_panel(leaf,side,k)
	bus.add_child(cannon)
	cannon.position.y = -.44
	_drum(cannon,-.23,.65,.55,INK)
	_drum(cannon,-.12,.70,.075,AMBER)
	for j in 3:
		var coil := _drum(cannon,-.22-j*.15,.67,.042,LIGHT,true)
		coil.material_override = ShaderMaterial.new()
		coil.material_override.shader = preload("res://scripts/orbit_coil.gdshader")
		coils.append(coil)
	# 발사구 밑면의 가동식 회전판과 여섯 개의 방열판
	cannon.add_child(collar)
	_drum(collar,-.53,.45,.095,STEEL)
	_drum(collar,-.582,.39,.045,INK)
	_drum(collar,-.61,.285,.034,LIGHT,true)
	for j in 12:
		var tooth := _box(collar,Vector3(0,-.59,.357).rotated(Vector3.UP,j*TAU/12.),Vector3(.082,.05,.095),GOLD if j%2==0 else WHITE)
		tooth.rotation.y = j*TAU/12.
	cannon.add_child(breech)
	for j in 6:
		var hinge := Node3D.new()
		breech.add_child(hinge)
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
	bread.basis = Basis(Vector3.BACK,-PI*.5).scaled(Vector3(1.55,1.,1.55)*(HALF_LOAF*2.)/bounds.get_longest_axis_size())
	bread.position = -(bread.basis*bounds.get_center())
	payload.add_child(exhaust)
	for i in 22:
		var spark := _drum(exhaust,0.,.021,.18,LIGHT if i%3==0 else "ffdd62",true)
		sparks.append(spark)

func stop() -> void:
	elapsed = -1.
	hide()
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED

func play(button := Vector3.ZERO, at := Vector3.ZERO) -> void:
	uplink_at = button
	return_at = at
	elapsed = 0.
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	show()
	_sample(0.)

## 지상과 같은 시계를 써서 발사음과 반동, 복귀가 한 프레임에 맞물린다.
func advance(seconds: float) -> void:
	if elapsed<0.:
		return
	visible = not GameState.paused
	if not visible:
		return
	elapsed = seconds
	if elapsed>=LENGTH:
		stop()
		return
	_sample(elapsed)

func _sample(t: float) -> void:
	var fire := maxf(t-RELEASE,0.)
	var recoil := sin(fire*20.)*exp(-fire*8.)
	# 포신이 먼저 밀리고, 본체와 전지판으로 뒤늦게 충격이 전달된다.
	var lag := maxf(fire-.034,0.)
	var sway := sin(lag*14.)*exp(-lag*5.5)
	var deploy := smoothstep(.10,1.30,t)
	var aim := smoothstep(.82,2.20,t)
	var draw := smoothstep(2.15,2.84,t)
	# 발사 시점 이후 이 기준 자세는 고정한다. 반동은 발사대에만 적용한다.
	bus.rotation = Vector3(0,-.24*(1.-deploy),.12*(1.-deploy))
	bus.position = Vector3(-.60*(1.-deploy),.69,0)
	cannon.rotation.z = -.16*(1.-aim)
	cannon.position.y = -.44-.18*aim+.095*draw
	var launch := bus.transform*cannon.transform
	bus.rotation.z += .033*sway
	bus.position.y += .43*sway
	cannon.position.y += .28*recoil
	_deploy(t,deploy,sway)
	_arm(t,fire,draw,recoil)
	_fly(fire,_travel(fire),draw,launch)
	var close := smoothstep(1.03,2.78,t)
	var fall := smoothstep(CHASE,LENGTH,t)
	_camera_path(t,close,fall)
	_illuminate(t,fire,close,fall)

func _deploy(t: float, deploy: float, recoil: float) -> void:
	antenna.rotation.z = .54-.94*smoothstep(.24,1.32,t)+.09*recoil
	antenna.rotation.y = .85*deploy
	antenna.rotation.x = .18+.54*deploy
	lens.rotation = Vector3(PI*.5+.12*deploy,.39*(1.-deploy),0)
	iris.set_shader_parameter("focus",smoothstep(.60,1.28,t))
	# 처음에는 회전, 다음에는 반대쪽으로 제동. 점화 후에는 힘을 빠르게 뺀다.
	for i in jets.size():
		var start := .22 if i in [1,2] else .89
		var thrust := smoothstep(start,start+.078,t)*(1.-smoothstep(start+.16,start+.34,t))
		var jet := jets[i]
		jet.visible = thrust>.01
		if jet.visible:
			jet.scale.y = thrust*(1.14+.09*sin(t*93.))
			jet.position.y = .183+.5*jet.scale.y
	# 첫 전류는 센서를 깨우고, 두 번째는 가속 링이 잠길 때 포신에 모인다.
	var sweep := (t-.44)/.87 if t<WAVE_START else (t-WAVE_START)/.94
	for panel in panels:
		panel.set_shader_parameter("sweep",sweep)
	for i in wings.size():
		var side := -1. if i==0 else 1.
		wings[i].rotation.x = -.74+.87*deploy-.17*recoil
		for j in 3:
			var latch := .925+.175*j
			var u := smoothstep(.11+j*.145,latch,t)
			var hinge := hinges[i*3+j]
			var dt := maxf(0.,t-latch)
			var kick := maxf(0.,t-RELEASE-.048-.024*j)
			hinge.rotation.y = side*((1.-u)*(.98 if j%2==0 else -1.93)+.045*sin(dt*22.)*exp(-dt*9.))
			hinge.rotation.z = side*(.031*sin(dt*19.)*exp(-dt*9.)-.078*sin(kick*21.)*exp(-kick*7.))

func _arm(t: float, fire: float, draw: float, recoil: float) -> void:
	var unfold := smoothstep(1.23,2.13,t)
	breech.rotation.y = -.33*unfold+.10*draw+.12*recoil
	collar.rotation.y = 1.42*unfold+.74*draw-.38*recoil
	collar.position.y = -.12*unfold+.08*draw+.07*recoil
	for i in petals.size():
		var delay := .138*(i%3)
		var opened := smoothstep(1.21+delay,1.79+delay,t)
		var spring := maxf(0.,t-1.79-delay)
		petals[i].rotation.x = -1.23*opened-.085*sin(23.*spring)*exp(-spring*9.)+.14*draw-.19*recoil
	var charge := smoothstep(1.68,2.55,t)*(1.-smoothstep(2.81,2.94,t))
	for i in coils.size():
		var power := smoothstep(1.45+i*.27,1.88+i*.27,t)*(1.-smoothstep(0.,.28,fire))
		var current := 1.-smoothstep(.012,.142,absf(t-2.54-i*.14))
		var coil := coils[i]
		coil.scale = Vector3(1.+power*.105,1.+power*.23,1.+power*.105)
		coil.rotation.y = (.105+.23*power+.42*draw)*(1. if i!=1 else -1.)
		coil.material_override.set_shader_parameter("power",power)
		coil.material_override.set_shader_parameter("surge",current)
		# 바깥 링부터 뽑아 서로 추월하지 않게 한다. 방전은 포구 가까운 쪽부터.
		var order := rings.size()-1-i
		var travel := smoothstep(WAVE_START+order*WAVE_STEP,2.45+order*.08,t)
		var burst := clampf((fire-i*.04)/.30,0.,1.)
		var radius := .42+.53*sin(PI*travel)+.43*travel-.19*draw+2.85*burst+.067*current
		var ring := rings[i]
		ring.position.y = -.65-(.60+i*.54)*travel-.47*burst+.07*draw
		ring.scale = Vector3(radius,1.,radius)
		ring.visible = travel>.01 and burst<1.
		ring.material_override.set_shader_parameter("surge",maxf(current,sin(PI*burst)))
		ring.material_override.set_shader_parameter("phase",(.27 if i!=1 else -.27)*(travel+draw*.73))
		ring.material_override.set_shader_parameter("fade",smoothstep(0.,.24,travel)*(1.-burst))
	for i in motes.size():
		var mote := motes[i]
		mote.visible = charge>.01
		if not mote.visible:
			continue
		var u := fposmod(t*1.35+i*.317,1.)
		# 마지막 입자들은 한꺼번에 포구로 빨려 들어가며 닫힌다.
		if i%2==0:
			u = smoothstep(2.02+.044*(i%9),2.87+.012*(i%4),t)
		var a := i*2.4+t*1.1+u*1.36
		var ray := Vector3(cos(a),0,sin(a))
		var spread := (2.15 if i%2==0 else 1.25)+.47*sin(i*3.7)
		var path := ray*spread+Vector3.DOWN*(1.12+.64*sin(i))
		mote.position = Vector3.DOWN*.85+path*(1.-u*u)
		var tangent := ray.cross(Vector3.UP)*spread*1.36*(1.-u*u)-2.*u*path
		mote.quaternion = Quaternion(Vector3.UP,tangent.normalized())
		mote.scale = Vector3(1.05,.62+u*2.85,1.05)*maxf(.001,charge*sin(PI*u))
	pulse.light_energy = 1.35*charge+2.3*(1.-smoothstep(0.,.13,absf(t-RELEASE)))

func _fly(fire: float, flight: float, draw: float, launch: Transform3D) -> void:
	var axis := Vector3.DOWN*(1.31-.22*draw+flight)
	payload.global_transform = launch*Transform3D(Basis(Vector3.UP,LOAF_TURN*draw),axis)
	exhaust.visible = fire>0.
	if exhaust.visible:
		for i in sparks.size():
			var u := fposmod(fire*2.45+i*.163,1.)
			var radius := .20+(.38+.38*sin(i*4.2))*u
			var spark := sparks[i]
			spark.position = Vector3(cos(i*2.4)*radius,.70+u*minf(3.4,flight+.35),sin(i*2.4)*radius)
			spark.scale = Vector3(.78,1.+u*3.3,.78)*maxf(.001,sin(u*PI))

# 카메라도 같은 궤도를 사용하되, 발사체가 먼저 빠져나간 뒤 가속을 시작한다.
func _travel(seconds: float, ramp := 0.) -> float:
	# 카메라만 출발 속도를 일정 시간에 걸쳐 올린다. 위치에 이징을 곱하면 도중에 빵을 추월한다.
	var run := seconds
	if ramp>0.:
		var u := minf(seconds,ramp)
		run -= u*(1.-.5*u/ramp)
	return 4.2*run+7.*seconds*seconds

func _camera_path(t: float, close: float, fall: float) -> void:
	# 처음엔 접힌 날개를 다 담고, 잠금이 끝날 때까지 한 호를 그리며 포구 아래로 내려간다.
	var crane := smoothstep(.08,2.78,t)
	var azimuth := lerpf(.24,.045,crane)
	var elevation := lerpf(.19,-.50,crane)+.85*fall
	var distance := lerpf(12.8,8.58,close)+.72*fall
	var aspect := float(stage.size.x)/maxf(1.,stage.size.y)
	var framing := lerpf(maxf(1.,1.58/aspect),maxf(1.,.86/aspect),close)
	var track := maxf(0.,t-CHASE)
	var target := Vector3(-.42*(1.-crane),lerpf(.23,-.90,crane),0.)
	# 수직축만 추적한다. 처음 몇 프레임은 서서히 속도를 붙여 발사 반동에 끌려가지 않는다.
	target.y -= _travel(track,.05)
	# 좁은 화면에서도 높이와 궤도를 유지하고 세로 화각만 넓힌다.
	camera.fov = 2.*rad_to_deg(atan(tan(deg_to_rad(17.5+4.5*fall))*framing))
	camera.position = target+Vector3.BACK.rotated(Vector3.RIGHT,-elevation).rotated(Vector3.UP,azimuth)*distance
	camera.look_at(target,Vector3.UP)

func _uv(point: Vector3) -> Vector2:
	return camera.unproject_position(point)/Vector2(stage.size)

func _illuminate(t: float, fire: float, close: float, fall: float) -> void:
	sky.material.set_shader_parameter("clock",t)
	sky.material.set_shader_parameter("fall",fall)
	sky.material.set_shader_parameter("closeup",close)
	var light := radiance.material as ShaderMaterial
	light.set_shader_parameter("clock",t)
	light.set_shader_parameter("charge",smoothstep(1.52,2.85,t)*(1.-smoothstep(0.,.14,fire)))
	light.set_shader_parameter("fire",t-RELEASE)
	# 추적 카메라 뒤로 사라진 발사대는 투영하지 않는다.
	if t<1.55:
		light.set_shader_parameter("sensor",_uv(lens.to_global(Vector3.UP*.215)))
	if fire<.35:
		light.set_shader_parameter("muzzle",_uv(cannon.to_global(Vector3.DOWN*.78)))
	light.set_shader_parameter("tail",_uv(payload.to_global(Vector3.UP*HALF_LOAF)))
	light.set_shader_parameter("nose",_uv(payload.to_global(Vector3.DOWN*HALF_LOAF)))
	_transition(t)

func _ground_uv(point: Vector3) -> Vector2:
	var ground := get_viewport().get_camera_3d()
	if not ground or ground.is_position_behind(point):
		return Vector2(.5,.6)
	var uv := ground.unproject_position(point)/get_viewport().get_visible_rect().size
	return uv.clamp(Vector2.ZERO,Vector2.ONE)

# 단추에서 올라온 신호가 위성을 비추고, 재진입 빛이 실제 광장의 과녁 기둥으로 좁혀진다.
func _transition(t: float) -> void:
	var space := t>=UPLINK and t<RETURN
	sky.visible = space
	frame.visible = space
	radiance.visible = space
	var strength := 0.
	var center := Vector2(.5,.5)
	if t<UPLINK+.12:
		strength = smoothstep(0.,UPLINK,t)*(1.-smoothstep(UPLINK,UPLINK+.12,t))
		center = _uv(lens.global_position) if space else _ground_uv(uplink_at)
	elif t>RETURN-.104:
		strength = smoothstep(RETURN-.104,RETURN,t)*(1.-smoothstep(RETURN,LENGTH,t))
		center = _uv(payload.to_global(Vector3.DOWN*HALF_LOAF)) if space else _ground_uv(return_at)
	elif absf(t-RELEASE)<.082:
		strength = .16*(1.-smoothstep(0.,.082,absf(t-RELEASE)))
		center = _uv(cannon.to_global(Vector3.DOWN*.78))
	flash.visible = strength>.001
	if flash.visible:
		flash.material.set_shader_parameter("center",center)
		flash.material.set_shader_parameter("strength",strength)
		flash.material.set_shader_parameter("signal_beam",not space)
