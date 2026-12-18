extends Node3D

# A title-only throw never enters SwarmSim or the gameplay reward queue.
const PrepFinger = preload("res://scripts/finger_rig.gd")
const Bait = preload("res://scripts/bait_visual.gd")
const Prep = preload("res://scripts/bait_prep.gd")
const TEAR := .068
const PINCH: Vector3 = Prep.PINCHES[0]
const RELEASE := .29
const LAND := .81
const PECK := 1.57
const LIFT := 2.18
const END := 3.40

var bird: Node3D
var bread := MeshInstance3D.new()
var crumb_shadow: MeshInstance3D
var shadow := MeshInstance3D.new()
var knees := Node3D.new()
var elapsed := -1.0
var origin := Vector3.ZERO
var release_basis := Basis.IDENTITY
var target := Vector3.ZERO
var approach := Vector3.ZERO
var side := -1.0
var running := false
var _camera: Camera3D
var prep: Prep
var breath := 0.0

func setup(camera: Camera3D, rig: Prep) -> void:
	_camera = camera
	prep = rig
	bird = ToonFactory.build_variant_creature_visual("pigeon_base")
	add_child(bird)
	# Keep the torn face and crust continuous across the hand-off.
	Bait.apply_part(bread,"bread_white",Prep.PINCH_PARTS[0])
	add_child(bread)
	var disc := CylinderMesh.new()
	disc.height = .004
	disc.top_radius = .48
	disc.bottom_radius = .48
	shadow.mesh = disc
	var contact := StandardMaterial3D.new()
	contact.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	contact.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	contact.albedo_color = Color("#55322e55")
	shadow.material_override = contact
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	crumb_shadow = shadow.duplicate()
	add_child(crumb_shadow)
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
	bread.hide()
	bird.hide()
	shadow.hide()
	crumb_shadow.hide()

func toss(x: float) -> void:
	if elapsed >= 0:
		return
	side = -side
	target = Vector3(clampf(x*4.2,-3.1,3.1),.195,.28)
	running = side<0
	approach = ToonFactory.outside_view(_camera,side,.16 if running else 3.65,2.85 if running else 1.4)
	bird.position = approach
	elapsed = 0

# One measured corner of the gameplay slice. Both meshes share its local
# coordinates until the pull. Shoot the detached piece about its pinch point.
func hands(lower: float, sample_time := -INF) -> void:
	var t := elapsed if sample_time == -INF else sample_time
	var stretch := sin(PI*smoothstep(0.,.17,t))
	var pull := smoothstep(TEAR,.19,t)
	var flick := smoothstep(.18,.38,t)
	var open := smoothstep(RELEASE-.034,RELEASE+.084,t)
	var reset := smoothstep(.48,1.05,t)
	var drop := smoothstep(.34,.74,t)*(1.-smoothstep(LIFT+.14,END-.18,t))
	var sway := sin(breath*1.8)*.004
	var cut := Vector3(-.052,-.37+sway-.79*lower,-1.45)
	var frame := Basis(Vector3.BACK,.095+.055*stretch)*Basis(Vector3.RIGHT,-.27)
	prep.stage.show()
	prep.held.hide()
	prep.right.show()
	knees.show()
	knees.position.y = -.35*lower

	# Relax both hands below the camera while the pigeon feeds. A fresh
	# slice comes back with the hands only after it has taken off.
	var torn := t>=TEAR and t<LIFT
	Bait.apply_part(prep.half,"bread_white","Torn" if torn else "Held")
	prep.half.position = cut+Vector3(-.023,-.012,0)*stretch+Vector3(-.046,-.56,0)*drop
	prep.half.basis = frame
	prep.half.show()
	prep.left.position = prep.half.transform*Vector3(-.153,-.004,.027)
	prep.left.rotation_degrees = Vector3(-24,14,13+4*stretch)
	prep.off_grip.hold_bread(1)
	prep.off_grip.pose(PrepFinger.Finger.RING,Vector3(-12,-14,-9))
	prep.off_grip.pose(PrepFinger.Finger.LITTLE,Vector3(-11,-14,-7))

	var tip := cut+frame*PINCH
	tip += (Vector3(.13,-.062,.078)*pull+Vector3(.037,.179,-.31)*flick)*(1.-reset)
	tip.y -= .61*reset*(1.-smoothstep(LIFT+.14,END-.18,t))
	tip.y -= .36*sin(PI*reset)
	var twist := Basis(Vector3.BACK,-.26*pull)*Basis(Vector3.RIGHT,.98*flick)
	prep.other.basis = frame*twist
	prep.other.position = tip-prep.other.basis*PINCH
	prep.other.visible = torn and t<RELEASE
	if prep.other.visible:
		Bait.apply_part(prep.other,"bread_white",Prep.PINCH_PARTS[0])
	prep.right.position = tip+Vector3(.085,-.019,.009)
	prep.right.rotation_degrees = Vector3(-18,10,-19)+Vector3(31,-17,14)*open*(1.-reset)
	prep.grip.gather_bread(1.-open*(1.-reset),.20)

func advance(delta: float) -> void:
	breath += delta
	var prev := elapsed
	if elapsed >= 0:
		elapsed += delta
		if running and prev >= .49 and prev < PECK:
			elapsed -= .45*delta
	var t := elapsed
	if t>=TEAR and prev<TEAR:
		Sfx.play_bread_pop()
	if t>=RELEASE and prev<RELEASE:
		# Sample the exact release, even at low frame rates.
		hands(0.,RELEASE)
		origin = prep.other.global_transform*PINCH
		release_basis = prep.other.global_basis
		Sfx.play_scatter("bread",0)
	hands(0.)
	if t < RELEASE:
		return
	var u := clampf((t-RELEASE)/(LAND-RELEASE),0,1)
	bread.visible = t<PECK+.40
	var center := origin.lerp(target,u)+Vector3.UP*4.1*u*(1-u)
	var spin := Basis.from_euler(Vector3(u*TAU,u*TAU,0))
	var land := Basis(Vector3.UP,.4)*Basis(Vector3.RIGHT,-PI*.5)
	var size := lerpf(1,2.75,u)*(1-.46*smoothstep(PECK+.10,PECK+.18,t))
	bread.basis = (spin*release_basis.slerp(land,smoothstep(.08,1.,u))).scaled(Vector3.ONE*size)
	bread.position = center-bread.basis*PINCH
	crumb_shadow.visible = u>.35 and bread.visible
	crumb_shadow.position = Vector3(center.x,.172,center.z)
	crumb_shadow.scale = Vector3(.49,1,.34)*smoothstep(.35,.94,u)*(size/2.75)
	if t>=LAND:
		if prev<LAND:
			Sfx.play_bait_land("bread",0)
		bread.position.y += .12*sin(PI*smoothstep(LAND,LAND+.18,t))
	if t<.49:
		return
	bird.show()
	var facing := atan2(side*.48,-.29)
	var stop := target+Vector3(sin(facing)*.93,.16-target.y,cos(facing)*.93)
	if t < PECK:
		ToonFactory.approach_bird(bird,approach,stop,facing,(t-.49)/(PECK-.49),running)
	else:
		bird.rotation.y = facing
		if prev<PECK:
			Sfx.play_coo()
		if t<LIFT:
			bird.position = stop
			ToonFactory.feed_bird(bird,t-PECK)
		else:
			if prev<LIFT:
				Sfx.play_wingbeats()
			var fly := (t-LIFT)/(END-LIFT)
			bird.position = stop+Vector3(-side*15*fly*fly,8*fly*smoothstep(0,.25,fly),2.4*fly)
			bird.rotation.y = lerp_angle(facing,side*PI*.5,smoothstep(0,.28,fly))
			ToonFactory.depart_bird(bird,t-LIFT)
	shadow.visible = bird.position.y<2.5
	shadow.position = Vector3(bird.position.x,.174,bird.position.z)
	shadow.scale = Vector3(1,.7,.62)*(1-smoothstep(.2,2.5,bird.position.y))
	if t>=END:
		cancel()
