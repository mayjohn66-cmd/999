extends CanvasLayer
## 독립된 궤도 촬영 공간. 지상 카메라와 투척 판정은 건드리지 않는다.
# v7.15 상승 → 도킹과 전개 동시 진행 → 가속 충전과 즉시 발사
const Ascent = preload("res://scripts/orbit_ascent.gd")
const Sequence = preload("res://scripts/orbit_sequence.gd")
const ARRIVED := Sequence.ARRIVED
const PREPARE := Sequence.SWAP
const CHARGE := Sequence.CHARGE
const RELEASE := Sequence.RELEASE
const TURN_DELAY := .24            # 빵이 먼저 사라지고 포신 반동이 가라앉은 뒤 고개만 돌린다
const TURN_END := .77
const ENTRY := RELEASE+.89          # 대기층을 뚫는 소리와 함께 측면으로 컷
const WAIT := .17                 # 다음 카메라가 먼저 자리를 잡고 기다린다.
const PAN := .42
const TRACK_SPEED := 39.
const BOOST := ENTRY+.99
const RETURN := ENTRY+1.65
const LENGTH := RETURN+.05
const HALF_LOAF := 1.06
const LOAF_TURN := -.12
const Relay = preload("res://scripts/ui/orbit_relay.gd")
const INK := "182640"
const BLUE := "2959a2"
const WHITE := "edf4ff"
const GOLD := "ffaf34"
const LIGHT := "76edff"
const STEEL := "657e9d"
const AMBER := "d46b19"
const SHELL := "c6d7e9"

var return_at := Vector3.ZERO
var relay := Relay.new()
var ascent := Ascent.new()
var motion := Sequence.new()
var lines := ColorRect.new()
var reticle := preload("res://scripts/ui/orbit_reticle.gd").new()
var space := Node3D.new()
var earth := MeshInstance3D.new()
var projectile := MeshInstance3D.new()
var obscured := false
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
var _ground_camera: Camera3D
var _ground_mask := 0

func _ready() -> void:
	layer = 4
	hide()
	lines.name = "SpeedLines"
	lines.material = ShaderMaterial.new()
	lines.material.shader = preload("res://scripts/orbit_speed_lines.gdshader")
	reticle.name = "Reticle"
	reticle.hide()
	relay.name = "Relay"
	ascent.name = "Ascent"
	frame.name = "OrbitFrame"
	stage.name = "SpaceViewport"
	sky.name = "OrbitSky"
	radiance.name = "Radiance"
	flash.name = "Flash"
	sky.material = ShaderMaterial.new()
	sky.material.shader = preload("res://scripts/orbit_sky.gdshader")
	radiance.material = ShaderMaterial.new()
	radiance.material.shader = preload("res://scripts/orbit_light.gdshader")
	flash.material = ShaderMaterial.new()
	flash.material.shader = preload("res://scripts/orbit_transition.gdshader")
	add_child(relay)
	for item: Control in [sky,frame,radiance,ascent,lines,reticle,flash]:
		relay.picture.add_child(item)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	relay.picture.resized.connect(_fit)
	frame.stretch = true
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.msaa_3d = Viewport.MSAA_2X
	frame.add_child(stage)
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	space.name = "SpaceWorld"
	stage.add_child(space)
	camera.name = "OrbitCamera"
	bus.name = "Satellite"
	cannon.name = "Cannon"
	payload.name = "Payload"
	space.add_child(camera)
	space.add_child(bus)
	_planet()
	camera.current = true
	_fit()
	for sign_x in [-1,1]:
		var sun := DirectionalLight3D.new()
		space.add_child(sun)
		sun.rotation_degrees = Vector3(-42,sign_x*46,0)
		sun.light_color = Color("ffeacc") if sign_x<0 else Color("93c9ff")
		sun.light_energy = 1.12 if sign_x<0 else .56
	_build()
	stop()

func _planet() -> void:
	# 같은 공간에서 포탄과 시차를 만드는 작은 지구. 측면 재진입 쇼트에서는 대기권 셰이더로 바뀐다.
	var sphere := SphereMesh.new()
	sphere.radius = 369.
	sphere.height = sphere.radius*2.
	sphere.radial_segments = 96
	sphere.rings = 48
	earth.name = "MiniEarth"
	earth.mesh = sphere
	earth.position = Vector3(10.,-465.,-65.)
	earth.material_override = ShaderMaterial.new()
	earth.material_override.shader = preload("res://scripts/orbit_earth.gdshader")
	space.add_child(earth)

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
	for i in 72:
		motes.append(_drum(cannon,0.,.013,.095,LIGHT if i%3 else "ffdf77",true))
	cannon.add_child(payload)
	payload.add_child(projectile)
	var bounds := projectile.mesh.get_aabb()
	projectile.basis = Basis(Vector3.BACK,-PI*.5).scaled(Vector3(1.55,1.,1.55)*(HALF_LOAF*2.)/bounds.get_longest_axis_size())
	projectile.position = -(projectile.basis*bounds.get_center())
	payload.add_child(exhaust)
	for i in 22:
		var spark := _drum(exhaust,0.,.021,.18,LIGHT if i%3==0 else "ffdd62",true)
		sparks.append(spark)

func _fit() -> void:
	var bounds := relay.picture.size
	if bounds.y<=0.:
		return
	# 작은 창에서는 영상을 두 배로 그려 축소하고, 테두리와 표시등은 원래 해상도를 쓴다.
	var extra := bounds if relay.active else Vector2.ZERO
	frame.offset_right = extra.x
	frame.offset_bottom = extra.y
	frame.scale = Vector2.ONE*(.5 if relay.active else 1.)
	ascent.feed.size = Vector2i(bounds+extra)
	for overlay: Control in [sky,radiance,ascent,lines,flash]:
		overlay.material.set_shader_parameter("view_aspect",bounds.x/bounds.y)

## 전체 화면에서는 광장 메시도 그리지 않는다. 작은 중계창은 본 화면을 계속 보여 준다.
func _mask_ground(masked: bool) -> void:
	if masked:
		if not is_instance_valid(_ground_camera):
			_ground_camera = get_viewport().get_camera_3d()
			if _ground_camera:
				_ground_mask = _ground_camera.cull_mask
				_ground_camera.cull_mask = 0
	elif is_instance_valid(_ground_camera):
		_ground_camera.cull_mask = _ground_mask
		_ground_camera = null

func _exit_tree() -> void:
	_mask_ground(false)
	motion.stop()

func stop() -> void:
	_mask_ground(false)
	elapsed = -1.
	motion.stop()
	hide()
	lines.hide()
	reticle.hide()
	space.hide()
	ascent.stop()
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	relay.finish()

func play(at := Vector3.ZERO, small := false) -> void:
	if elapsed>=0.:
		stop()
	return_at = at
	elapsed = 0.
	relay.begin(small)
	_fit()
	ascent.begin(get_viewport().get_camera_3d())
	motion.start(self)
	show()
	_sample(0.)

## 지상과 같은 시계를 써서 발사음과 반동, 복귀가 한 프레임에 맞물린다.
func advance(seconds: float, paused := false) -> void:
	if elapsed<0.:
		return
	if not paused:
		elapsed = Sequence.sync_time(seconds)
	if elapsed>=(RETURN if relay.active else LENGTH):
		stop()
		return
	motion.advance(elapsed)
	visible = not paused and not (relay.active and obscured)
	if not visible:
		_mask_ground(false)
		if ascent.visible:
			ascent.suspend()
		stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if relay.active:
		relay.update_feed(elapsed,0.,RETURN)
	_sample(elapsed)

func _sample(t: float) -> void:
	# 도킹과 해치 전개를 겹치고, 충전 중에는 포구로 접근한다.
	var deploy := motion.hatch
	var aim := motion.hatch
	var charge := motion.charge
	var draw := smoothstep(.025,.88,charge)
	var fire := maxf(t-RELEASE,0.) if motion.fired else 0.
	var recoil := sin(fire*20.)*exp(-fire*8.)
	# 포신이 먼저 밀리고, 본체와 전지판으로 뒤늦게 충격이 전달된다.
	var lag := maxf(fire-.034,0.)
	var sway := sin(lag*14.)*exp(-lag*5.5)
	var level := smoothstep(0.,.93,deploy)
	var lowered := smoothstep(0.,.84,aim)
	bus.rotation = Vector3(0,-.24*(1.-level),.12*(1.-level))
	bus.position = Vector3(-.60*(1.-level),.69,0)
	cannon.rotation.z = -.16*(1.-lowered)
	cannon.position.y = -.44-.26*lowered+.15*draw
	# 반동을 적용하기 전의 발사축을 사용한다.
	var launch := bus.transform*cannon.transform
	bus.rotation.z += .033*sway
	bus.position.y += .43*sway
	cannon.position.y += .28*recoil
	_deploy(deploy,level,charge,fire,sway)
	_arm(aim,charge,draw,fire,recoil,launch)
	var rail := _fly(t,fire,draw,launch)
	var crane := .35*level+.52*lowered+.13*draw
	var close := .82*lowered+.18*draw
	var elapsed_entry := maxf(0.,t-ENTRY)
	var travel := _tracking_time(elapsed_entry)
	var pass_by := clampf(travel/_tracking_time(RETURN-ENTRY),0.,1.)
	var turn := 0.
	if t<ENTRY:
		_camera_path(crane,close,smoothstep(.08,.88,charge),fire)
		# 발사관 자리에서 위치·화각을 잠근 채, 지구 쪽으로 사라진 빵을 늦게 찾는다.
		turn = smoothstep(TURN_DELAY,TURN_END,fire)
		if turn>0.:
			var down := Basis.looking_at(payload.global_position-camera.global_position,Vector3.UP)
			camera.basis = camera.basis.slerp(down,turn)
	else:
		_entry_camera(elapsed_entry-travel,rail)
		sky.material.set_shader_parameter("rail",_uv(rail))
	earth.visible = t<ENTRY
	if earth.visible:
		# 궤도 하늘의 광륜은 지구 구체의 실제 접선과 맞춘다.
		var local := camera.to_local(earth.global_position)
		var radius: float = earth.mesh.radius
		sky.material.set_shader_parameter("globe",local.normalized())
		sky.material.set_shader_parameter("axes",camera.basis)
		sky.material.set_shader_parameter("limb",sqrt(1.-radius*radius/local.length_squared()))
		sky.material.set_shader_parameter("tangent",tan(deg_to_rad(camera.fov*.5)))
		sky.material.set_shader_parameter("approach",1.-motion.restore)
		earth.material_override.set_shader_parameter("clock",t-ARRIVED)
		earth.material_override.set_shader_parameter("dim",.37*charge+.23*turn)
	reticle.aim(_uv(payload.global_position),motion.popup,charge,motion.fired)
	_illuminate(t,deploy,crane,close,charge,pass_by)

func _deploy(deploy: float, level: float, charge: float, fire: float, sway: float) -> void:
	antenna.rotation.z = .54-.94*smoothstep(.08,.94,deploy)+.09*sway
	antenna.rotation.y = .85*level
	antenna.rotation.x = .18+.54*level
	lens.rotation = Vector3(PI*.5+.12*level,.39*(1.-level),0)
	iris.set_shader_parameter("focus",smoothstep(.49,.91,deploy))
	for i in jets.size():
		var start := .06 if i in [1,2] else .65
		var thrust := smoothstep(start,start+.06,deploy)*(1.-smoothstep(start+.12,start+.25,deploy))
		var jet := jets[i]
		jet.visible = thrust>.01
		if jet.visible:
			jet.scale.y = thrust*(1.14+.09*sin(deploy*139.))
			jet.position.y = .183+.5*jet.scale.y
	# 센서가 켜질 때와 충전할 때만 패널에 전류가 흐른다.
	var sweep := (deploy-.21)/.72 if charge<=0. else (charge-.07)/.66
	for panel in panels:
		panel.set_shader_parameter("sweep",sweep)
	for i in wings.size():
		var side := -1. if i==0 else 1.
		wings[i].rotation.x = -.74+.87*level-.17*sway
		for j in 3:
			var latch := .68+.105*j
			var u := smoothstep(.012+j*.114,latch,deploy)
			var hinge := hinges[i*3+j]
			var dt := maxf(0.,deploy-latch)
			var brake := (1.-smoothstep(.05,.11,dt))*sin(dt*32.)
			var kick := maxf(0.,fire-.048-.024*j)
			hinge.rotation.y = side*((1.-u)*(1.28 if j%2==0 else -2.54)+.034*brake)
			hinge.rotation.z = side*(.014*brake-.078*sin(kick*21.)*exp(-kick*7.))

func _arm(aim: float, charge: float, draw: float, fire: float, recoil: float, launch: Transform3D) -> void:
	var unfold := smoothstep(.04,.86,aim)
	breech.rotation.y = -.33*unfold+.10*draw+.12*recoil
	collar.rotation.y = 1.42*unfold+.74*draw-.38*recoil
	collar.position.y = -.12*unfold+.08*draw+.07*recoil
	for i in petals.size():
		var delay := .115*(i%3)
		var opened := smoothstep(.06+delay,.49+delay,aim)
		var dt := maxf(0.,aim-.49-delay)
		var brake := .055*sin(24.*dt)*(1.-smoothstep(.04,.17,dt))
		petals[i].rotation.x = -1.23*opened-brake+.14*draw-.19*recoil
	# 도킹이 끝나는 순간, 포구부터 아래로 한 단씩 통전한다.
	var focus := smoothstep(.53,.94,charge)
	for i in coils.size():
		var start := .02+.245*i
		var light_up := smoothstep(start,start+.185,charge)
		var power := smoothstep(start,start+.295,charge)*(1.-smoothstep(0.,.28,fire))
		var current := sin(PI*light_up)
		var surge := maxf(current,sin(PI*focus))
		var coil := coils[i]
		coil.scale = Vector3(1.+power*.105,1.+power*.23,1.+power*.105)
		coil.rotation.y = (.105+.23*power+.42*draw)*(1. if i!=1 else -1.)
		coil.material_override.set_shader_parameter("power",power)
		coil.material_override.set_shader_parameter("surge",surge)
		# 방출된 파면은 포신의 반동에 끌려가지 않고 발사 전의 축을 따라 퍼진다.
		var wave := clampf((fire-.010*i)/(.25-.022*i),0.,1.)
		var spread := wave*(2.-wave)
		var radius := .32+.58*light_up+.145*current-.245*focus+(5.15-.50*i)*spread
		var y := -1.25-.54*i+.13*(1.-light_up)+(.08+.047*i)*focus-.63*spread
		var ring := rings[i]
		ring.global_transform = launch*Transform3D(Basis.from_scale(Vector3(radius,1.,radius)),Vector3.UP*y)
		ring.visible = light_up>0. and wave<1.
		var mat := ring.material_override as ShaderMaterial
		mat.set_shader_parameter("wave",wave)
		mat.set_shader_parameter("surge",surge)
		mat.set_shader_parameter("phase",(.23 if i!=1 else -.23)*(light_up+.58*draw+.31*focus))
		mat.set_shader_parameter("fade",light_up*(.84+.16*charge)*(1.-smoothstep(.17,1.,wave)))
	# 입자는 충전 초반부터 흐르고, 마지막에 바깥 고리까지 포구로 빨려 들어간다.
	var phase := sqrt(charge)
	var pull := smoothstep(0.,.22,phase)*(1.-smoothstep(.955,1.,phase))
	for i in motes.size():
		var mote := motes[i]
		var power := pull*smoothstep(.004*i,.004*i+.18,phase)
		mote.visible = power>.01
		if not mote.visible:
			continue
		var u := fposmod(phase*1.25+charge*1.55+i*.381966,1.)
		if i%4==0:
			u = smoothstep(.45+.014*(i%17),1.,phase)
		var angle := i*2.4+phase*1.1+u*1.24
		var ray := Vector3(cos(angle),0,sin(angle))
		var spread := 1.58+.68*sin(i*3.7)
		var path := ray*spread+Vector3.DOWN*(1.14+.90*sin(i))
		mote.position = Vector3.DOWN*.85+path*(1.-u*u)
		var tangent := ray.cross(Vector3.UP)*spread*1.24*(1.-u*u)-2.*u*path
		mote.quaternion = Quaternion(Vector3.UP,tangent.normalized())
		mote.scale = Vector3(1.28,.68+u*(1.8+2.1*charge),1.28)*maxf(.001,power*sin(PI*u))
	var blast := (1.-smoothstep(0.,.14,fire)) if fire>0. else 0.
	pulse.light_energy = 1.35*pull+2.3*blast

# 카메라가 따라갈 기준 속도와 실제 빵의 가속을 분리한다.
func _fly(t: float, fire: float, draw: float, launch: Transform3D) -> Vector3:
	# 초속 100단위. 60fps에서 두세 프레임이면 발사관 앞을 완전히 벗어난다.
	var orbit_time := minf(fire,ENTRY-RELEASE)
	var flight := (100.+9.*orbit_time)*orbit_time+TRACK_SPEED*maxf(0.,t-ENTRY)
	var axis := Vector3.DOWN*(1.31-.22*draw+flight)
	var dt := maxf(0.,t-BOOST)
	var extra := Vector3.DOWN*(39.*dt*dt)
	payload.global_transform = launch*Transform3D(Basis(Vector3.UP,LOAF_TURN*draw),axis+extra)
	# 카메라가 돌아오기까지 프레임을 벗어난 채 같은 축을 따라 낙하한다.
	payload.visible = fire<.08 or fire>=TURN_DELAY
	exhaust.visible = fire>0. and fire<.08
	if exhaust.visible:
		for i in sparks.size():
			var u := fposmod(fire*2.45+i*.163,1.)
			var radius := .20+(.38+.38*sin(i*4.2))*u
			var spark := sparks[i]
			spark.position = Vector3(cos(i*2.4)*radius,.70+u*minf(3.4,flight+.35),sin(i*2.4)*radius)
			spark.scale = Vector3(.78,1.+u*3.3,.78)*maxf(.001,sin(u*PI))
	return launch*(axis+Vector3.DOWN*HALF_LOAF)

func _camera_path(crane: float, close: float, focus: float, fire: float) -> void:
	# TRANS_BACK은 1을 살짝 넘는다. 안착 거리는 그대로 튕기되 렌즈는 75도에서 멈춘다.
	var remaining := 1.-motion.dock
	var azimuth := .40-.22*crane+.20*remaining
	var elevation := .20-.34*crane-.56*remaining
	var aspect := float(stage.size.x)/maxf(1.,stage.size.y)
	var fit := lerpf(maxf(1.,1.5/aspect),maxf(1.,.90/aspect),close)
	var distance := (5.15-.65*close-.68*focus)*fit+11.*remaining
	var target := Vector3(-.35*(1.-crane),.18-.65*crane-.65*focus,0.)
	target.y -= .17*distance*maxf(0.,remaining)
	camera.fov = lerpf(Sequence.WIDE,Sequence.NORMAL,motion.restore)
	camera.position = target+Vector3.BACK.rotated(Vector3.RIGHT,-elevation).rotated(Vector3.UP,azimuth)*distance
	camera.look_at(target,Vector3.UP)
	camera.rotate_object_local(Vector3.BACK,.126*remaining)
	if fire>0. and fire<TURN_DELAY:
		# 매 프레임 원래 자세에서 오프셋을 더한다. 빵을 찾으러 돌기 전에는 잔진동도 끝난다.
		var impact := (1.-smoothstep(.015,.15,fire))*exp(-7.*fire)
		camera.translate_object_local(Vector3(.115*sin(127.*fire),-.23*sin(74.*fire),.24*sin(32.*fire))*impact)
		camera.rotate_object_local(Vector3.RIGHT,.061*sin(93.*fire)*impact)
		camera.rotate_object_local(Vector3.BACK,.077*sin(112.*fire)*impact)

# 추적 속도를 0에서 1까지 선형으로 올린 적분값. 배경도 같은 거리만큼 움직인다.
func _tracking_time(seconds: float) -> float:
	var moving := maxf(0.,seconds-WAIT)
	if moving<PAN:
		return moving*moving/(2.*PAN)
	return moving-PAN*.5

func _entry_camera(lag: float, rail: Vector3) -> void:
	var aspect := float(stage.size.x)/maxf(1.,stage.size.y)
	var distance := 13./minf(1.,aspect/1.12)
	var height := 2.*distance*tan(deg_to_rad(21.))
	var view := Basis(Vector3.BACK,deg_to_rad(-61.))
	# 초반에는 빵의 이동량을 상쇄한다. 추적이 붙으면 같은 속도로만 이동한다.
	var ahead := TRACK_SPEED*(WAIT+PAN*.5-lag)
	var anchor := rail+Vector3.DOWN*ahead
	camera.fov = 42.
	camera.transform = Transform3D(view,anchor+view*Vector3(-.052*minf(aspect,1.9)*height,.05*height,distance))

func _uv(point: Vector3) -> Vector2:
	return camera.unproject_position(point)/Vector2(stage.size)

func _illuminate(t: float, deploy: float, crane: float, close: float, charge: float, pass_by: float) -> void:
	var fire := t-RELEASE
	var power := smoothstep(.02,.92,charge)*(1.-smoothstep(0.,.15,fire))
	var entry := t>=ENTRY
	sky.material.set_shader_parameter("entry",entry)
	sky.material.set_shader_parameter("progress",pass_by)
	sky.material.set_shader_parameter("crane",crane)
	sky.material.set_shader_parameter("closeup",close)
	sky.material.set_shader_parameter("charge",power)
	var light := radiance.material as ShaderMaterial
	light.set_shader_parameter("deploy",deploy)
	light.set_shader_parameter("charge",charge)
	light.set_shader_parameter("fire",fire)
	light.set_shader_parameter("entry",entry)
	light.set_shader_parameter("reacquire",smoothstep(TURN_END-.13,TURN_END,fire) if not entry else 0.)
	# 재진입 때는 빵이 화면을 빠져나간 후에도 궤적을 잇도록 양 끝을 투영한다.
	if t<ARRIVED:
		light.set_shader_parameter("sensor",_uv(lens.to_global(Vector3.UP*.215)))
	if fire<=TURN_DELAY:
		light.set_shader_parameter("muzzle",_uv(cannon.to_global(Vector3.DOWN*.78)))
	if payload.visible:
		var tail := _uv(payload.to_global(Vector3.UP*HALF_LOAF))
		var nose := _uv(payload.to_global(Vector3.DOWN*HALF_LOAF))
		light.set_shader_parameter("tail",tail)
		light.set_shader_parameter("nose",nose)
		if entry:
			sky.material.set_shader_parameter("tail",tail)
			sky.material.set_shader_parameter("nose",nose)
	_transition(t)

func _ground_uv(point: Vector3) -> Vector2:
	var ground := get_viewport().get_camera_3d()
	if not ground or ground.is_position_behind(point):
		return Vector2(.5,.6)
	var uv := ground.unproject_position(point)/get_viewport().get_visible_rect().size
	return uv.clamp(Vector2.ZERO,Vector2.ONE)

# 구름 속에서 두 촬영 공간을 바꾼다. 재진입 빛만 실제 광장의 과녁으로 잇는다.
func _transition(t: float) -> void:
	ascent.sample(t,motion)
	var orbital := motion.space and t<RETURN
	_mask_ground(orbital and not relay.active)
	space.visible = orbital
	sky.visible = orbital
	frame.visible = orbital
	radiance.visible = orbital
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS if orbital else SubViewport.UPDATE_DISABLED
	var rush := smoothstep(Sequence.DIP,Sequence.SWAP-.16,t)*(1.-smoothstep(Sequence.SWAP,ARRIVED-.14,t))
	rush *= smoothstep(.024,.09,absf(t-Sequence.SWAP))
	lines.visible = rush>.001
	if lines.visible:
		lines.material.set_shader_parameter("clock",t)
		lines.material.set_shader_parameter("strength",rush)
	var strength := 0.
	var center := Vector2(.5,.5)
	var breach := false
	if t>=ENTRY and t<ENTRY+.041:
		# 측면으로 바뀐 뒤부터 진입하는 바게트의 코에만 섬광을 붙인다.
		breach = true
		strength = .76*(1.-smoothstep(ENTRY,ENTRY+.041,t))
		center = _uv(payload.to_global(Vector3.DOWN*HALF_LOAF))
	elif t>RETURN-.045 and not relay.active:
		strength = smoothstep(RETURN-.045,RETURN,t)*(1.-smoothstep(RETURN,LENGTH,t))
		# 빵이 먼저 사라진 뒤 꼬리가 화면을 빠져나간 가장자리에서 광장으로 잇는다.
		if orbital:
			var delta_uv := _uv(payload.to_global(Vector3.DOWN*HALF_LOAF))-Vector2(.5,.5)
			center += delta_uv*minf(1.,.45/maxf(.001,maxf(absf(delta_uv.x),absf(delta_uv.y))))
		else:
			center = _ground_uv(return_at)
	elif t>=RELEASE and t<RELEASE+.082:
		strength = .23*(1.-smoothstep(0.,.082,t-RELEASE))
		center = _uv(cannon.to_global(Vector3.DOWN*.78))
	flash.visible = strength>.001
	if flash.visible:
		flash.material.set_shader_parameter("breach",breach)
		flash.material.set_shader_parameter("center",center)
		flash.material.set_shader_parameter("strength",strength)
		flash.material.set_shader_parameter("ground_return",t>=RETURN)
