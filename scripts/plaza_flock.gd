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
var march := -1.0
var _wave := -1.0
var _center := Vector3.ZERO
var _accumulator := .0
var _size := Layout.PIGEON_SCALE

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

# ADR-032 개체별 마이크로 상태: 산책 · 멍때리기 · 깃털 고르기 · 졸기 · 두리번 · 다툼(→도망) · 소그룹 홉.
# 상태는 CPU, 자세는 셰이더(INSTANCE_CUSTOM.y 음수 = 웅크림, COLOR.a = 고개 좌우 0.5 정면). 추가 드로우콜 0.
enum B { WANDER, IDLE, PREEN, NAP, LOOK, SQUABBLE, FLEE, HOP }
const B_WEIGHTS := [[B.WANDER,40.0],[B.IDLE,16.0],[B.PREEN,7.0],[B.NAP,3.5],[B.LOOK,11.0],[B.SQUABBLE,12.0],[B.HOP,9.0]]
var _bst := PackedByteArray()
var _bt := PackedFloat32Array()
var _bdur := PackedFloat32Array()
var _off := PackedVector3Array()
var _hop_from := PackedVector3Array()
var _mate := PackedInt32Array()
var _look := PackedFloat32Array()
var _look_to := PackedFloat32Array()
var _look_sent := PackedFloat32Array()
var _crouch := PackedFloat32Array()
var _calm := true
var _cam := Vector3(0,2,9)
var _brng := RandomNumberGenerator.new()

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
	GameState.settings_changed.connect(func(key: String, _value: Variant):
		if key=="swarm_density":
			sync()
	)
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
	for arr in [_bst,_bt,_bdur,_off,_hop_from,_mate,_look,_look_to,_look_sent,_crouch]:
		arr.resize(MAX_GROUND)
	_brng.seed = 2032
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
		_bt[i] = rng.randf_range(.2,4.)
		ground.multimesh.set_instance_color(i,_tint(i))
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
	_targets = Vector3i((Vector3(next)*GameState.get_swarm_density_scale()).round())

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
		ground.multimesh.set_instance_color(i,_tint(i))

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
		_bst[i] = B.IDLE
		_off[i] = Vector3.ZERO
		_look[i] = 0
		_look_to[i] = 0
		_crouch[i] = 0
		ground.multimesh.set_instance_color(i,_tint(i))
		_food[i] = dest
		_focus[i] = _center
		_delay[i] = .1
	for i in range(start.y,next.y):
		var perch := _seats[i]
		var yaw := atan2(perch.x,perch.z-11.75)
		var basis := Basis(Vector3.UP,yaw).scaled(Vector3.ONE*.49)
		roof.multimesh.set_instance_color(i,Color.WHITE)
		roof.multimesh.set_instance_transform(i,Transform3D(basis,perch))
		var birth := _time-5. if instant else _time+_seed[i]*1.6
		roof.multimesh.set_instance_custom_data(i,Color(0,0,0,birth))
	for i in range(start.z,next.z):
		var scale_f := .32+_seed[i]*.25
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

## Current size of a ground pigeon. Visitors and residents are sized from it.
func bird_scale() -> float:
	return _size

func _bird_size() -> float:
	return lerpf(Layout.PIGEON_SCALE,.47,smoothstep(60,550,count.x))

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
	var idle_ok := _wave<0 and march<0
	if idle_ok:
		_tick_behaviours(dt)
	else:
		_calm = false
	var roam := 1.-smoothstep(40,360,count.x)
	_spacing.solve(positions,count.x,maxf(Grid.GAP+.027,_size*.65))
	for i in count.x:
		var p := positions[i]
		var previous := p
		var v := _velocity[i]
		var seed_value := _seed[i]
		var fly := 0.0
		var peck := 0.0
		var crouch_to := 0.0
		var hold_yaw := false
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
			var st := _bst[i] if idle_ok else B.IDLE
			if rush:
				goal = _food[i]
			else:
				goal += _off[i]*roam
			goal.x = clampf(goal.x,-5.12,5.12)
			goal.z = clampf(goal.z,-17.5,4.45)
			var d := goal-p
			var speed := 5.8 if rush else (3.4 if st==B.FLEE else 1.25)
			if st==B.HOP and not rush:
				var wait := _bt[i]-_bdur[i]
				if wait>0:
					v = v.lerp(Vector3.ZERO,minf(1.,dt*8.))
					p += v*dt
				else:
					var k := clampf(1.-_bt[i]/maxf(.01,_bdur[i]),0,1)
					var nxt := _home[i]+_group[_group_id[i]]+_hop_from[i].lerp(_off[i],smoothstep(0.,1.,k))*roam
					# 간격 보정(_spacing)을 덮어쓰지 않도록 위치를 직접 옮기지 않고 속도로 따라간다.
					var flat := nxt-p
					flat.y = 0
					v = (flat*12.).limit_length(4.5)
					p += v*dt
					p.y = Layout.FLOOR+sin(PI*k)*.5*_size*roam
					fly = sin(PI*k)
			else:
				var desired := (d*(3.8 if rush or st==B.FLEE else 1.1)).limit_length(speed)
				v = v.lerp(desired,minf(1.,dt*(8. if rush or st==B.FLEE else 4.)))
				p += v*dt
			if rush and d.length_squared()<.38:
				peck = ToonFactory.peck_pulse(fposmod(_wave+seed_value,.72))
			elif not rush and idle_ok:
				var pose := _idle_pose(i,seed_value)
				peck = pose.x
				crouch_to = pose.y
				if pose.z>=0:
					fly = maxf(fly,pose.z)
				hold_yaw = st in [B.SQUABBLE,B.LOOK] and Vector2(v.x,v.z).length()<.2
		var flat := Vector2(v.x,v.z)
		var pace := flat.length()
		if hold_yaw:
			_yaw[i] = _face_yaw(i,p)
		elif rush_facing(i,p):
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
		if not idle_ok:
			_look_to[i] = 0
		_crouch[i] = move_toward(_crouch[i],crouch_to,dt*2.)
		_look[i] = move_toward(_look[i],_look_to[i],dt*(9. if _bst[i]==B.LOOK else 2.5))
		if absf(_look[i]-_look_sent[i])>.008:
			_look_sent[i] = _look[i]
			batch.set_instance_color(i,_tint(i))
		batch.set_instance_custom_data(i,Color(_cycle[i],walking if _crouch[i]<.02 else -_crouch[i],peck,fly))
		batch.set_instance_transform(i,Transform3D(basis,p))
		_velocity[i] = v
		positions[i] = p

func rush_facing(i: int, p: Vector3) -> bool:
	return _wave>=_delay[i] and (_wave-_delay[i]<.30 or p.distance_squared_to(_food[i])<.22)


# ---------------------------------------------------------------------------
# ADR-032 군집 6종 행동
# ---------------------------------------------------------------------------
func _tint(i: int) -> Color:
	var base := ToonFactory.PIGEON_TINT if _detailed else Color.WHITE
	return Color(base,clampf(.5+.5*_look[i],0,1))

func _tick_behaviours(dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		_cam = camera.global_position
	if not _calm:
		# 먹이 소동이 끝나면 다 같이 제자리로 — 각자 다른 박자로 다시 고른다.
		_calm = true
		for i in count.x:
			_set_state(i,B.IDLE,_brng.randf_range(.2,2.2),Vector3.ZERO)
	for i in count.x:
		if _arrival[i]!=ARRIVED:
			continue
		_bt[i] -= dt
		var st := _bst[i]
		if _bt[i]>0:
			continue
		if st==B.SQUABBLE:
			var j := _mate[i]
			if _brng.randf()<.5 and j>=0 and j<count.x:
				var away := (positions[i]-positions[j]).slide(Vector3.UP).normalized()
				if away.is_zero_approx():
					away = Vector3.RIGHT
				_set_state(i,B.FLEE,.55,_clamp_off(_off[i]+away*1.6))
				continue
		_pick_state(i)

func _pick_state(i: int) -> void:
	var r := _brng.randf()*98.5
	var st: int = B.WANDER
	for w in B_WEIGHTS:
		r -= float(w[1])
		if r<=0:
			st = int(w[0])
			break
	match st:
		B.WANDER:
			var ang := _brng.randf()*TAU
			_set_state(i,B.WANDER,_brng.randf_range(2.,5.),_clamp_off(_off[i]+Vector3(cos(ang),0,sin(ang))*_brng.randf_range(.5,1.4)))
		B.PREEN:
			_set_state(i,B.PREEN,_brng.randf_range(2.,4.),_off[i])
			_look_to[i] = .85 if _brng.randf()<.5 else -.85
		B.SQUABBLE:
			var j := _nearest_free(i,_size*3.2)
			if j<0:
				_set_state(i,B.IDLE,_brng.randf_range(.6,1.4),_off[i])
				return
			var dur := _brng.randf_range(.5,.7)
			_set_state(i,B.SQUABBLE,dur,_off[i])
			_set_state(j,B.SQUABBLE,dur+.6,_off[j])
			_mate[i] = j
			_mate[j] = i
		B.HOP:
			var ang := _brng.randf()*TAU
			var shift := Vector3(cos(ang),0,sin(ang))*_brng.randf_range(1.,1.6)
			_start_hop(i,shift,0.)
			# 근처 2~4마리가 0.1~0.2초 시차로 같이 옮겨 앉는다.
			var followers := 0
			var want := _brng.randi_range(2,4)
			for k in 24:
				var j := _brng.randi()%maxi(1,count.x)
				if j==i or not (_bst[j] in [B.WANDER,B.IDLE,B.LOOK]) or _arrival[j]!=ARRIVED:
					continue
				if positions[j].distance_to(positions[i])>_size*4.:
					continue
				followers += 1
				_start_hop(j,shift+Vector3(_brng.randf_range(-.3,.3),0,_brng.randf_range(-.3,.3)),.1*followers+_brng.randf()*.1)
				if followers>=want:
					break
		_:
			_set_state(i,st,{B.IDLE:_brng.randf_range(.8,2.6),B.NAP:_brng.randf_range(3.,6.),B.LOOK:_brng.randf_range(1.4,2.8)}[st],_off[i])
			if st==B.LOOK:
				_mate[i] = -2 if _brng.randf()<.35 else -1 # -2 = 카메라를 빤히

func _set_state(i: int, st: int, dur: float, off: Vector3) -> void:
	_bst[i] = st
	_bt[i] = dur
	_bdur[i] = dur
	_off[i] = off
	_mate[i] = -1
	if st!=B.PREEN:
		_look_to[i] = 0

func _start_hop(i: int, shift: Vector3, delay: float) -> void:
	_bst[i] = B.HOP
	_bdur[i] = .55
	_bt[i] = .55+delay
	_hop_from[i] = _off[i]
	_off[i] = _clamp_off(_off[i]+shift)
	_yaw[i] = atan2(-shift.x,-shift.z)
	_look_to[i] = 0

func _clamp_off(o: Vector3) -> Vector3:
	o.y = 0
	return o.limit_length(1.8)

func _nearest_free(i: int, radius: float) -> int:
	var best := -1
	var best_d := radius
	for k in 32:
		var j := _brng.randi()%maxi(1,count.x)
		if j==i or not (_bst[j] in [B.WANDER,B.IDLE]) or _arrival[j]!=ARRIVED:
			continue
		var d := positions[j].distance_to(positions[i])
		if d<best_d:
			best_d = d
			best = j
	return best

# 상태별 자세: x = 쪼기, y = 웅크림 목표, z = 날갯짓(-1 = 그대로)
func _idle_pose(i: int, seed_value: float) -> Vector3:
	var ph := seed_value*TAU
	match _bst[i]:
		B.IDLE:
			return Vector3(ToonFactory.peck_pulse(fposmod(_time*.8+ph,1.3)),0,-1)
		B.PREEN:
			_look_to[i] = signf(_look_to[i] if _look_to[i]!=0 else 1.)*(.82+.08*sin(_time*7.+ph))
			return Vector3(.25+.2*sin(_time*11.+ph),.25,-1)
		B.NAP:
			_look_to[i] = .35
			return Vector3(.18+.06*sin(_time*1.6+ph),1,-1)
		B.LOOK:
			# 홱-홱-: 0.35~0.6초마다 왼쪽/정면/오른쪽으로 고개를 꺾는다.
			var slot := floori((_time+ph)/(.35+.25*seed_value))
			var q := posmod(slot+i,4)
			_look_to[i] = 0. if q&1 else (-.32 if q==0 else .32)
			return Vector3.ZERO
		B.SQUABBLE:
			return Vector3(0,0,.35+.35*sin(_time*34.+ph))
	return Vector3(0,0,-1)

func _face_yaw(i: int, p: Vector3) -> float:
	var to := Vector3.ZERO
	if _bst[i]==B.SQUABBLE and _mate[i]>=0:
		to = positions[_mate[i]]-p
	elif _bst[i]==B.LOOK and _mate[i]==-2:
		to = _cam-p
	if to.length_squared()<.0001:
		return _yaw[i]
	return lerp_angle(_yaw[i],atan2(-to.x,-to.z),.25)
