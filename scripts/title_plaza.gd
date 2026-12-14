extends Node3D

# A title-only throw never enters SwarmSim or the gameplay reward queue.
const Bait = preload("res://scripts/bait_visual.gd")
const RELEASE := .29
const LAND := .81
const PECK := 1.57
const LIFT := 2.18
const END := 3.40

var bird: Node3D
var bread := MeshInstance3D.new()
var shadow := MeshInstance3D.new()
var knees := Node3D.new()
var elapsed := -1.0
var origin := Vector3.ZERO
var release_basis := Basis.IDENTITY
var target := Vector3.ZERO
var approach := Vector3.ZERO
var side := 1.0
const Prep = preload("res://scripts/bait_prep.gd")
var prep: Prep
var breath := 0.0

func setup(camera: Camera3D, rig: Prep) -> void:
	prep = rig
	bird = ToonFactory.build_bird_visual("pigeon")
	add_child(bird)
	bird.scale = Vector3.ONE*.91
	# Keep the torn face and crust continuous across the hand-off.
	Bait.apply_part(bread,"bread_salt","Right")
	for mesh: MeshInstance3D in bird.find_children("*","MeshInstance3D",true,false):
		for surface in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(surface) as StandardMaterial3D
			if mat:
				mat.albedo_color = Color("#a3adbf")
				mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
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
	camera.add_child(knees)
	for sign_x in [-1,1]:
		var leg := MeshInstance3D.new()
		var mesh := CapsuleMesh.new()
		mesh.radius = .088
		mesh.height = .58
		leg.mesh = mesh
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = Color("#2e3852")
		leg.material_override = cloth
		leg.position = Vector3(sign_x*.205,-.414,-.55)
		leg.rotation_degrees = Vector3(-66,sign_x*7,0)
		leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		knees.add_child(leg)
	knees.hide()
	cancel()

func cancel() -> void:
	elapsed = -1
	bread.hide()
	bird.hide()
	shadow.hide()

func toss(x: float) -> void:
	if elapsed >= 0:
		return
	side = -side
	target = Vector3(clampf(x*4.2,-3.1,3.1),.255,.28)
	approach = Vector3(side*7.4,3.25,-6.3)
	elapsed = 0

func hands(lower: float) -> void:
	var t := elapsed
	var wind := smoothstep(0,.14,t)
	var flick := smoothstep(.14,RELEASE+.09,t)
	var release := smoothstep(.24,.37,t)
	var reset := smoothstep(.47,.94,t)
	var sway := sin(breath*1.8)*.004
	prep.stage.show()
	prep.held.hide()
	prep.right.show()
	knees.show()
	knees.position.y = -.35*lower
	for s in [-1,1]:
		var hand: Node3D = prep.right if s>0 else prep.left
		var item: MeshInstance3D = prep.other if s>0 else prep.half
		var twist := Basis(Vector3.UP,s*.49)*Basis(Vector3.BACK,-s*.18)
		var cut := Vector3(s*.023,-.335+sway-.69*lower,-1.09)
		var rot := Vector3(-38,18,-5) if s<0 else Vector3(-22,12,-5)
		if s>0:
			cut += (Vector3(.08,-.052,.09)*wind+Vector3(.03,.23,-.29)*flick)*(1-reset)
			cut.y -= .49*sin(PI*reset)
			rot += Vector3(31,-17,14)*release*(1-reset)
		else:
			cut += Vector3(-.04,-.079,0)*wind*(1-reset)
		hand.position = cut+twist*Vector3(s*.114,.002,.015)
		hand.basis = twist*Basis.from_euler(rot*PI/180)
		Bait.apply_part(item,"bread_salt","Left" if s<0 else "Right")
		item.basis = twist.scaled(Vector3.ONE*1.19)
		item.position = cut-item.basis*Vector3(.003,0,0)
		item.visible = s<0 or t<RELEASE or reset>.53
	prep.grip.hold_bread(1-release*(1-reset))
	prep.off_grip.hold_bread(1)

func advance(delta: float) -> void:
	breath += delta
	var prev := elapsed
	if elapsed >= 0:
		elapsed += delta
	hands(.16*smoothstep(.34,.75,elapsed)*(1-smoothstep(LIFT,LIFT+.62,elapsed)))
	var t := elapsed
	if t < RELEASE:
		return
	if prev < RELEASE:
		origin = prep.other.global_position
		release_basis = prep.other.global_basis
		Sfx.play_scatter("bread",0)
	var u := clampf((t-RELEASE)/(LAND-RELEASE),0,1)
	bread.visible = t<PECK+.40
	bread.position = origin.lerp(target,u)+Vector3.UP*4.1*u*(1-u)
	var turn := Basis.from_euler(Vector3(u*TAU,u*TAU,u*PI))
	var size := lerpf(1,2.25,u)*(1-.46*smoothstep(PECK+.10,PECK+.18,t))
	bread.basis = (turn*release_basis).scaled(Vector3.ONE*size)
	if t>=LAND:
		if prev<LAND:
			Sfx.play_bait_land("bread",0)
		bread.position.y += .12*sin(PI*smoothstep(LAND,LAND+.18,t))
	if t<.49:
		return
	bird.show()
	var stop := target+Vector3(side*.82,-.095,-.495)
	var facing := atan2(side*.48,-.29)
	var grounded := 1.30
	if t < grounded:
		var f := clampf((t-.49)/(grounded-.49),0,1)
		bird.position = approach.lerp(stop+Vector3(side*.67,0,-.42),1-pow(1-f,1.45))
		bird.position.y = .16+3.09*(1-smoothstep(0,1,f))
		bird.rotation.y = facing
		ToonFactory.sample_rigged_bird(bird,&"FlapFast",fmod(f*1.45,.39))
	elif t < PECK:
		var f := (t-grounded)/(PECK-grounded)
		bird.position = stop+Vector3(side*.67,0,-.42)*(1-f)
		ToonFactory.pose_bird(bird,.79*f,1)
	else:
		if prev<PECK:
			Sfx.play_coo()
		if t<LIFT:
			bird.position = stop
			ToonFactory.feed_bird(bird,t-PECK)
		else:
			if prev<LIFT:
				Sfx.play_wingbeats()
			var fly := (t-LIFT)/(END-LIFT)
			bird.position = stop+Vector3(-side*15*fly*fly,8*fly,2.4*fly)
			bird.rotation.y = lerp_angle(facing,side*PI*.5,smoothstep(0,.28,fly))
			ToonFactory.sample_rigged_bird(bird,&"FlapFast",.105+fmod((t-LIFT)*.96,.275))
	shadow.visible = bird.position.y<2.5
	shadow.position = Vector3(bird.position.x,.174,bird.position.z)
	shadow.scale = Vector3(1,.7,.62)*(1-smoothstep(.2,2.5,bird.position.y))
	if t>=END:
		cancel()
