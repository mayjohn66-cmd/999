extends Node3D

# A title-only throw never enters SwarmSim or the gameplay reward queue.
const Bait = preload("res://scripts/bait_prep_visual.gd")
const Prep = preload("res://scripts/bait_prep.gd")
const Swarm = preload("res://scripts/swarm_sim.gd")
const SLICE := {"id":"bread_white", "size":1}
# The title already shows the slice held between both hands.
const HOLD := .12
const VIEW_OFFSET := Vector3(.06,-.275,-.78)
const FLIGHT := .52
const FAN := .21                  # 조각이 부채꼴로 흩어지는 너비
const CREW := [4,2,6,0,8]         # 달려오는 비둘기마다 노리는 조각. 첫 새는 가운데 조각
const LATE := .12                 # 다음 새가 뒤따라오는 시간(초)
const LEAN := [0.,.5,-.35,.75,-.15]     # 새마다 조각 앞에 서는 각도의 차이
var sweep_at := (1.0-HOLD)*Bait.prep_duration(SLICE.id)
var approach_at := sweep_at + .20
var peck_at := approach_at + 1.08
var lift_at := peck_at + .61
var end_at := lift_at + 1.22
var pieces: Array[MeshInstance3D] = []
var origins: Array[Vector3] = []
var released := 0

var birds: Array[Node3D] = []
var shadows: Array[MeshInstance3D] = []
var crumb_shadow: MeshInstance3D
var knees := Node3D.new()
var elapsed := -1.0
var target := Vector3.ZERO
var approach := Vector3.ZERO
var side := -1.0
var running := false
var _camera: Camera3D
var prep: Prep
var breath := 0.0
var size: float = IncData.tiers()[0].tall/ToonFactory.BIRD_TALL

func setup(camera: Camera3D, rig: Prep) -> void:
	_camera = camera
	prep = rig
	for k in CREW.size():
		var bird := ToonFactory.pigeon()
		bird.scale *= size*(1.+.05*sin(k*2.4))
		bird.set_meta("stride_scale",size*2.2)     # 달릴 때는 보폭이 길다
		add_child(bird)
		birds.append(bird)
	for i in Bait.SLICE_COUNT:
		var piece := MeshInstance3D.new()
		piece.set_meta("size",Bait.apply_crumb(piece,SLICE.id,Bait.DROP_ORDER[i]))
		pieces.append(piece)
		origins.append(Vector3.ZERO)
		add_child(piece)
	var disc := CylinderMesh.new()
	disc.height = .004
	disc.top_radius = .48
	disc.bottom_radius = .48
	crumb_shadow = MeshInstance3D.new()
	crumb_shadow.mesh = disc
	var contact := StandardMaterial3D.new()
	contact.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	contact.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	contact.albedo_color = Color("#55322e55")
	crumb_shadow.material_override = contact
	crumb_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crumb_shadow)
	for k in CREW.size():
		var shadow: MeshInstance3D = crumb_shadow.duplicate()
		add_child(shadow)
		shadows.append(shadow)
	camera.add_child(knees)
	var legs := DioramaBuilder.build_hero_legs_rig()
	knees.add_child(legs.root)
	legs.hip.hide()
	legs.leg_l.position.x = -.455
	legs.leg_r.position.x = .455
	legs.root.position = Vector3(0,-1.135,-1.42)
	# The same trouser fabric on both mirrored meshes in camera space.
	var pants := StandardMaterial3D.new()
	pants.albedo_color = Color("#283040")
	pants.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	pants.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	for leg: MeshInstance3D in legs.root.find_children("*","MeshInstance3D",true,false):
		leg.material_override = pants
		leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	knees.hide()
	cancel()

func cancel() -> void:
	elapsed = -1
	released = 0
	prep.clear()
	prep.stage.position = Vector3.ZERO
	for piece in pieces:
		piece.hide()
	for k in birds.size():
		birds[k].hide()
		shadows[k].hide()
	crumb_shadow.hide()

func toss(x: float) -> void:
	if elapsed >= 0:
		return
	side = -side
	target = Vector3(clampf(x*3.,-.9,.9),.195,2.0)      # 두 무릎 사이
	running = side<0
	approach = ToonFactory.outside_view(_camera,side,.16 if running else 3.65,2.85 if running else 1.4)
	elapsed = 0

func hands(lower: float) -> void:
	knees.show()
	knees.position.y = -.35*lower
	prep.right.show()
	var offset := VIEW_OFFSET + Vector3.UP*(sin(breath*1.8)*.004-.79*lower)
	if elapsed < sweep_at:
		var t := HOLD + maxf(0,elapsed)/Bait.prep_duration(SLICE.id)
		prep.with_clip = false
		prep.animate(SLICE,Vector3.ZERO,Vector3.ZERO,t)
		prep.stage.position = offset
		prep.right.position += offset
		return

	# Carry the same nine pieces from the palm into a purely visual fan.
	var age := elapsed-sweep_at
	if released == 0:
		prep.animate(SLICE,Vector3.ZERO,Vector3.ZERO,1.0)
	while released < Bait.SLICE_COUNT:
		var at := Bait.SLICE_FIRST + released*Bait.SLICE_STEP
		if age < at:
			break
		if released == 0:
			Sfx.play_slice_sweep(Bait.SLICE_BONUS-Bait.SLICE_FIRST)
		origins[released] = prep.drop_slice_piece(released,at) + _camera.global_basis*offset
		released += 1
	var recovery := clampf((age-Bait.SLICE_SWING)/.22,0,1)
	prep.sweep_slice(minf(1,age/Bait.SLICE_SWING),recovery,Vector3.ZERO,Vector3.ZERO,true)
	prep.right.position += offset
	if recovery >= 1:
		prep.right.hide()
	if elapsed >= lift_at:
		var rise := smoothstep(lift_at+.12,end_at-.12,elapsed)
		prep.right.show()
		prep.torn_count = 0
		prep.animate(SLICE,Vector3.ZERO,Vector3.ZERO,HOLD)
		offset.y -= .80*(1-rise)
		prep.stage.position = offset
		prep.right.position += offset

func advance(delta: float) -> void:
	breath += delta
	var prev := elapsed
	if elapsed >= 0:
		elapsed += delta
		if running and prev >= approach_at and prev < peck_at:
			elapsed -= .45*delta
	var t := elapsed
	hands(0.)
	if released == 0:
		return
	var land := sweep_at+Bait.SLICE_HIT+FLIGHT
	if prev < land and t >= land:
		Sfx.play_bait_land("bread",0)
	for i in released:
		var age := t-sweep_at-Bait.SLICE_FIRST-i*Bait.SLICE_STEP
		var u := clampf(age/FLIGHT,0,1)
		var piece := pieces[i]
		var center := i == Bait.SLICE_MIDDLE
		var eater := CREW.find(i)
		var bite := peck_at+LATE*eater
		var fade := smoothstep(bite+.10,bite+.40,t) if eater>=0 else smoothstep(lift_at,end_at-.4,t)
		piece.visible = fade < 1
		if not piece.visible:
			if center:
				crumb_shadow.hide()
			continue
		piece.position = origins[i].lerp(target+Swarm.SLICE_FAN[i]*FAN,u)
		piece.position.y += (4.1+.7*sin(i*2.4))*u*(1-u)
		piece.rotation = Vector3(u*TAU,i*1.3+u*TAU,i*.33)
		piece.scale = Vector3.ONE*float(piece.get_meta("size"))*lerpf(1.0,5.0 if center else 4.0,u)*(1-fade)
		if center:
			piece.position.y += .12*sin(PI*smoothstep(land,land+.18,t))
			crumb_shadow.visible = u>.35 and piece.visible
			crumb_shadow.position = Vector3(piece.position.x,.172,piece.position.z)
			crumb_shadow.scale = Vector3(.35,1,.28)*smoothstep(.35,.94,u)*(1-fade)
	if prev<peck_at and t>=peck_at:
		Sfx.play_coo()
	if prev<lift_at and t>=lift_at:
		Sfx.play_wingbeats()
	for k in birds.size():
		_visit(k,t-LATE*k)
	if t>=end_at+LATE*birds.size():
		cancel()

## 새 한 마리가 와서, 제 조각을 쪼고, 날아간다.
func _visit(k: int, t: float) -> void:
	if t<approach_at:
		return
	var bird := birds[k]
	var shadow := shadows[k]
	bird.show()
	var facing: float = (side if k%2==0 else -side)*(2.11+LEAN[k])
	var reach := .93*bird.scale.x
	var stop: Vector3 = target+Swarm.SLICE_FAN[CREW[k]]*FAN+Vector3(sin(facing)*reach,.16-target.y,cos(facing)*reach)
	if t<peck_at:
		var from := approach+Vector3(side*.35*k,0,-.3*k)
		ToonFactory.approach_bird(bird,from,stop,facing,(t-approach_at)/(peck_at-approach_at),running)
	elif t<lift_at:
		bird.rotation.y = facing
		bird.position = stop
		ToonFactory.feed_bird(bird,t-peck_at)
	else:
		var fly := minf(1.,(t-lift_at)/(end_at-lift_at))
		bird.position = stop+Vector3(-side*15*fly*fly,8*fly*smoothstep(0,.25,fly),2.4*fly)
		bird.rotation.y = lerp_angle(facing,side*PI*.5,smoothstep(0,.28,fly))
		ToonFactory.depart_bird(bird,t-lift_at)
	shadow.visible = bird.position.y<2.5
	shadow.position = Vector3(bird.position.x,.174,bird.position.z)
	shadow.scale = Vector3(1,.7,.62)*size*(1-smoothstep(.2,2.5,bird.position.y))

