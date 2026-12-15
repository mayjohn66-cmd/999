extends Node3D

## ADR-021 visual population only. All randomness is local to the display,
## so changing density or entering preview cannot change the next reward.
const Layout = preload("res://scripts/plaza_layout.gd")
const Lod = preload("res://scripts/flock_lod.gd")
const Grid = preload("res://scripts/flock_spacing.gd")
const MaterialShader = preload("res://scripts/flock.gdshader")
const MAX_GROUND := 1200
const MAX_PERCH := 600
const MAX_SKY := 800
const GROUP_SIZE := 20
const SIZES := [Vector3i(80,0,15),Vector3i(300,100,100),Vector3i(600,260,300),
	Vector3i(900,460,600),Vector3i(MAX_GROUND,MAX_PERCH,MAX_SKY)]
const SETTINGS := "user://flock.cfg"
const DENSITY := [.5,.75,1.0]
const MARCH_LENGTH := 3.6
const FLY := 0
const RUN := 1
const ARRIVED := 2

var ground: MultiMeshInstance3D
var roof: MultiMeshInstance3D
var sky: MultiMeshInstance3D
var _materials: Array[ShaderMaterial] = []
var _contact := Lod.contact_material()
var _simple_mesh: Mesh
var _detail_mesh: Mesh
var _detailed := false
var _seats := Layout.perches()
var _spacing := Grid.new(MAX_GROUND)
var _time := 0.0
var _preview := 0
var _targets := Vector3i.ZERO
var count := Vector3i.ZERO
var density := 2
var march := -1.0
var _wave := -1.0
var _center := Vector3.ZERO
var _accumulator := .0
var _size := 1.22

var positions := PackedVector3Array()
var _from := PackedVector3Array()
var _home := PackedVector3Array()
var _food := PackedVector3Array()
var _focus := PackedVector3Array()
var _delay := PackedFloat32Array()
var _velocity := PackedVector3Array()
var _seed := PackedFloat32Array()
var _cycle := PackedFloat32Array()
var _yaw := PackedFloat32Array()
var _arrival := PackedByteArray()
var _start := PackedFloat32Array()
var _group := PackedVector3Array()
var _group_id := PackedInt32Array()

static func population(deadline: int, army: float) -> Vector3i:
	var stage := clampi(floori(deadline*.5),0,4)
	var lo := Vector3i(10,0,0) if stage==0 else Vector3i(SIZES[stage-1])
	var hi: Vector3i = SIZES[stage]
	if stage>0:
		lo.y += 1
		lo.z = [0,30,150,350,600][stage]
	var log_count := log(maxf(1,army+1))/log(10.)
	var progress := clampf((log_count-2*stage)/(1. if stage==4 else 2.),0,1)
	return Vector3i(Vector3(lo).lerp(Vector3(hi),progress).round())

func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS)==OK:
		density = clampi(int(config.get_value("display","density",2)),0,2)
	var data := ToonFactory.extract_custom_pigeon_mesh_data()
	var detail := ToonFactory.create_pigeon_flap_material(data.albedo_tex,.009,true)
	_detail_mesh = Lod.grounded(data.mesh,detail,_contact)
	ground = _layer("Ground",MAX_GROUND,Lod.ground())
	_simple_mesh = Lod.grounded(Lod.ground(),_materials[0],_contact)
	ground.multimesh.mesh = _simple_mesh
	ground.material_override = null
	roof = _layer("Perches",MAX_PERCH,Lod.ground())
	sky = _layer("Sky",MAX_SKY,Lod.sky())
	for arr in [positions,_from,_home,_food,_focus,_velocity,_delay,_seed,_cycle,_yaw,_arrival,_start,_group_id]:
		arr.resize(MAX_GROUND)
	_group.resize(MAX_GROUND/GROUP_SIZE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 947
	# Populate progressively finer cells so sparse populations do not begin
	# shoulder-to-shoulder. Keep running lanes in the front third of the plaza.
	var lanes := [[],[]]
	for rank in 4:
		for j in MAX_GROUND:
			var slot := (j*367+37)%MAX_GROUND
			var row := floori(slot/24.)
			var col := slot%24
			var level := 3
			if row%2==col%2:
				level = 2 if row%2 else (0 if (row%4==0 and col%4==0) else 1)
			if level==rank:
				var running := row<17 or (row==17 and col%2==0)
				lanes[RUN if running else FLY].append(slot)
	var cursor := [0,0]
	for i in MAX_GROUND:
		_seed[i] = rng.randf()
		var lane := RUN if (i*7)%20>=13 else FLY
		var slot: int = lanes[lane][cursor[lane]]
		cursor[lane] += 1
		var row := floori(slot/24.)
		var col := slot%24
		var drift := sin(row*.4)*.067+(_seed[i]-.5)*.021
		_home[i] = Vector3((col-11.5)*.429+drift,Layout.FLOOR,4.01-row*.43+sin(col*.64)*.065)
		_group_id[i] = floori(row/5.)*6+floori(col/4.)
		_cycle[i] = rng.randf()
		ground.multimesh.set_instance_color(i,Color.WHITE)
	GameState.state_changed.connect(sync)
	GameState.phase_changed.connect(_phase)
	sync()
	_phase(GameState.phase)

func _layer(id: String, capacity: int, mesh: Mesh) -> MultiMeshInstance3D:
	var instance := MultiMeshInstance3D.new()
	instance.name = id
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = capacity
	batch.visible_instance_count = 0
	batch.custom_aabb = AABB(Vector3(-58,-2,-70),Vector3(116,56,83))
	var mat := ShaderMaterial.new()
	mat.shader = MaterialShader
	mat.set_shader_parameter("layer",_materials.size())
	_materials.append(mat)
	instance.material_override = mat
	instance.multimesh = batch
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance

func _phase(phase: int) -> void:
	if phase!=GameState.Phase.PROTEST:
		march = -1.
	if phase!=GameState.Phase.PARK_DAY:
		_wave = -1.
		_preview = 0
	var night := phase in [GameState.Phase.PHONE_MARKET,GameState.Phase.EVENT]
	for mat in _materials:
		mat.set_shader_parameter("light_tint",Color("#ffbf96") if night else Color.WHITE)
	sync()

func sync() -> void:
	var next := population(GameState.deadline_idx,GameState.get_total_army())
	if _preview>0:
		next = SIZES[_preview-1]
	_targets = Vector3i((Vector3(next)*float(DENSITY[density])).round())

func set_density(value: int, persist := true) -> void:
	density = clampi(value,0,2)
	if persist:
		var config := ConfigFile.new()
		config.set_value("display","density",density)
		var err := config.save(SETTINGS)
		if err!=OK:
			push_warning("Could not save flock density: "+error_string(err))
	sync()

func preview(stage: int) -> void:
	if not OS.is_debug_build():
		return
	_preview = clampi(stage,0,5)
	march = -1
	_wave = -1
	sync()
	_resize(_targets,true)

func launch() -> void:
	march = 0
	_wave = -1
	Sfx.play_charge()

func _detail_mode(use_detail: bool) -> void:
	if _detailed==use_detail:
		return
	_detailed = use_detail
	ground.multimesh.mesh = _detail_mesh if use_detail else _simple_mesh
	for i in count.x:
		ground.multimesh.set_instance_color(i,ToonFactory.PIGEON_TINT if use_detail else Color.WHITE)

func _resize(next: Vector3i, instant := false) -> void:
	var camera := get_viewport().get_camera_3d()
	var start := Vector3i.ZERO if instant else count
	for i in range(start.x,next.x):
		var dest := _home[i]
		var kind := FLY if (i*7)%20<13 else RUN
		var side := -1.0 if i%2==0 else 1.0
		var height := 10.0+6*_seed[i] if kind==FLY else Layout.FLOOR
		var z := 3.25+2.1*_seed[i] if kind==FLY else 2.1+2.25*_seed[i]
		var origin := ToonFactory.outside_view(camera,side,height,z)
		if kind==FLY:
			origin.x = side*maxf(12.5,absf(origin.x))
		elif next.x>80:
			# Do not funnel hundreds of birds through the same corner.
			# Enter under the camera in staggered, parallel lanes.
			origin = dest + Vector3(0,0,15.8)
		elif side>0:
			origin.z = 6.7
		_from[i] = origin
		positions[i] = dest if instant else origin
		ground.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,positions[i]))
		_velocity[i] = Vector3.ZERO
		_start[i] = _time+(.4+.23*sin(dest.x) if kind==RUN and next.x>80 else fmod((i-start.x)*.183,1.9))
		_arrival[i] = ARRIVED if instant else kind
		_yaw[i] = PI+(_seed[i]-.5)*1.8
		ground.multimesh.set_instance_color(i,ToonFactory.PIGEON_TINT if _detailed else Color.WHITE)
		_food[i] = dest
		_focus[i] = _center
		_delay[i] = .1
	for i in range(start.y,next.y):
		var perch := _seats[i]
		var yaw := atan2(perch.x,perch.z-11.75)
		var basis := Basis(Vector3.UP,yaw).scaled(Vector3.ONE*.62)
		roof.multimesh.set_instance_color(i,Color.WHITE)
		roof.multimesh.set_instance_transform(i,Transform3D(basis,perch))
		var birth := _time-5. if instant else _time+_seed[i]*1.6
		roof.multimesh.set_instance_custom_data(i,Color(0,0,0,birth))
	for i in range(start.z,next.z):
		var scale_f := .38+_seed[i]*.34
		sky.multimesh.set_instance_color(i,Color.WHITE)
		sky.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale_f),Vector3.ZERO))
		var birth := _time-5. if instant else _time+_seed[i]*1.4
		sky.multimesh.set_instance_custom_data(i,Color(_seed[i]*2.-1.,sin(i*1.736),0,birth))
	count = next
	ground.multimesh.visible_instance_count = next.x
	roof.multimesh.visible_instance_count = next.y
	sky.multimesh.visible_instance_count = next.z
	_detail_mode(count.x<=80 and march<0)
	if instant:
		_spacing.clear()
		_size = _bird_size()
		_simulate(.001)

func _bird_size() -> float:
	return lerpf(1.24,.56,smoothstep(60,550,count.x))

func attract(point: Vector3, pieces: Array) -> void:
	_center = Vector3(point.x,Layout.FLOOR,minf(4.3,point.z))
	_wave = 0.
	# The ring must use less of each cell as density rises, including when
	# several separate bread pieces share a patch of paving.
	var contraction := lerpf(.51,.95,smoothstep(5,585,count.x))
	contraction *= lerpf(.29,1.,smoothstep(10,72,count.x))
	var ring := _size*lerpf(.92,.245,smoothstep(20,570,count.x))
	for i in count.x:
		var source := positions[i] if _arrival[i]==ARRIVED else _home[i]
		var dist := source.distance_to(_center)
		_delay[i] = lerpf(.05,.35,clampf(dist/17.0,0,1))
		var food := _center
		# Choose the nearest actual crumb. At high density preserve radial
		# order, so the advancing wave doesn't pass through the inner rings.
		var origin := _home[i]
		for piece: Vector3 in pieces:
			if origin.distance_squared_to(piece)<origin.distance_squared_to(food):
				food = piece
		food.y = Layout.FLOOR
		var radial := origin-food
		_focus[i] = food
		var radius := sqrt(radial.length_squared()*contraction*contraction+ring*ring)
		_food[i] = food+radial.normalized()*radius

func _process(delta: float) -> void:
	visible = not GameState.title_active and GameState.phase!=GameState.Phase.HOME_PREP
	if not visible:
		return
	_time += delta
	if count!=_targets:
		_resize(_targets)
	if march>=0:
		march += delta
		if march>MARCH_LENGTH and GameState.phase!=GameState.Phase.PROTEST:
			march = -1
		_detail_mode(count.x<=80 and march<0)
	for mat in _materials:
		mat.set_shader_parameter("clock",_time)
		mat.set_shader_parameter("march",march)
	_contact.set_shader_parameter("march",march)
	if march>=.56:
		return
	if _wave>=0:
		_wave += delta
		if _wave>2.85:
			_wave = -1
	_accumulator += delta
	if _accumulator+1e-6 >= 1./60.:
		_simulate(minf(.05,_accumulator))
		_accumulator = 0.

func _simulate(dt: float) -> void:
	_size = move_toward(_size,_bird_size(),dt*.48)
	var loose := 1.-smoothstep(20,420,count.x)
	for g in _group.size():
		var phase := _time*.74 + g*2.4
		_group[g] = Vector3(sin(phase),0,cos(phase*.83))*lerpf(.024,1.1,loose)
	var batch := ground.multimesh
	_spacing.solve(positions,count.x,maxf(Grid.GAP+.027,_size*.65))
	for i in count.x:
		var p := positions[i]
		var previous := p
		var v := _velocity[i]
		var seed_value := _seed[i]
		var fly := 0.0
		var peck := 0.0
		if _arrival[i]!=ARRIVED:
			var age := _time-_start[i]
			var origin := _from[i]
			var dest := _home[i]
			if _arrival[i]==FLY:
				var f := clampf(age/(1.56+.55*seed_value),0,1)
				var k := 1.-(1.-f)*(1.-f)
				p = origin.lerp(dest,k)
				p.y = lerpf(origin.y,dest.y,smoothstep(0.,1.,f))
				fly = 1.-smoothstep(.83,1.,f)
				if f>=1.:
					_arrival[i] = ARRIVED
			else:
				var corner := Vector3(signf(origin.x)*4.58,Layout.FLOOR,origin.z-.53)
				var dist := origin.distance_to(corner)
				var travel := maxf(0.,age)*(6.85+1.7*seed_value)
				if origin.z>8.:
					p = origin.move_toward(dest,7.*maxf(0.,age))
				else:
					p = origin.move_toward(corner,travel) if travel<dist else corner.move_toward(dest,travel-dist)
				if p.is_equal_approx(dest):
					_arrival[i] = ARRIVED
			v = (p-previous)/dt
			if _arrival[i]==ARRIVED:
				v = Vector3.ZERO
		else:
			var goal := _home[i]+_group[_group_id[i]]
			goal += Vector3(.105*sin(_time*1.28+goal.z*.54),0,.103*cos(_time*1.61+goal.x*.61))
			var rush := _wave>=_delay[i]
			if rush:
				goal = _food[i]
			goal.x = clampf(goal.x,-5.12,5.12)
			goal.z = clampf(goal.z,-17.5,4.45)
			var d := goal-p
			var speed := 5.8 if rush else 1.25
			var desired := (d*(3.8 if rush else 1.1)).limit_length(speed)
			v = v.lerp(desired,minf(1.,dt*(8. if rush else 4.)))
			if rush and d.length_squared()<.38:
				peck = ToonFactory.peck_pulse(fposmod(_wave+seed_value,.72))
			p += v*dt
		var flat := Vector2(v.x,v.z)
		var pace := flat.length()
		if rush_facing(i,p):
			_yaw[i] = lerp_angle(_yaw[i],atan2(p.x-_focus[i].x,p.z-_focus[i].z),minf(1.,dt*11.))
		elif pace>.07:
			_yaw[i] = lerp_angle(_yaw[i],atan2(-v.x,-v.z),minf(1.,dt*13.))
		elif _wave>=_delay[i]:
			_yaw[i] = lerp_angle(_yaw[i],atan2(p.x-_focus[i].x,p.z-_focus[i].z),minf(1.,dt*10.))
		var sc := _size*(.92+.08*seed_value)
		_cycle[i] = fposmod(_cycle[i]+minf(5.7,pace/(sc*.61))*dt,1.)
		var walking := smoothstep(.04,.38,pace)*(1.-fly)
		if _detailed and fly>0.:
			fly *= .55+.45*sin(_time*24+seed_value*6.)
		var basis := Basis(Vector3.UP,_yaw[i]).scaled(Vector3.ONE*sc)
		batch.set_instance_custom_data(i,Color(_cycle[i],walking,peck,fly))
		batch.set_instance_transform(i,Transform3D(basis,p))
		_velocity[i] = v
		positions[i] = p

func rush_facing(i: int, p: Vector3) -> bool:
	return _wave>=_delay[i] and (_wave-_delay[i]<.30 or p.distance_squared_to(_food[i])<.22)
