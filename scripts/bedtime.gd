extends Node3D
## Room-local choreography. One clock drives the gaze, lid, fingers and bedding.
const Cloth = preload("res://scripts/sleep_cloth.gd")
const DURATION := 7.4
const CLOSE := .89
const STEPS := [1.96,2.4,2.84,3.26]
var arms := []
var laptop: DeskLaptop
var start: Transform3D
var start_fov: float
var quilt := MeshInstance3D.new()
var slippers: Array
var feet := []

func setup(cam: Camera3D, refs: Dictionary) -> void:
	refs.root.add_child(self)
	start = global_transform.affine_inverse()*cam.global_transform
	start_fov = cam.fov
	laptop = refs.desk_laptop
	slippers = refs.slippers
	for side in [-1,1]:
		var arm := DioramaBuilder.build_fp_hand_rig(1,2.1) if side==1 else DioramaBuilder.build_fp_left_hand_rig(2.1)
		add_child(arm.root)
		arms.append(arm)
		var foot := Node3D.new()
		add_child(foot)
		feet.append(foot)
		var sock:=MeshInstance3D.new()
		foot.add_child(sock)
		Cloth.prepare(sock)
		Cloth.sock(sock.mesh,side)
		var pants:=MeshInstance3D.new()
		Cloth.prepare(pants)
		foot.add_child(pants)
	_ceiling_light()
	add_child(quilt)
	Cloth.prepare(quilt,true)

func _ceiling_light() -> void:
	# Trim, recessed lip and frosted diffuser.
	var profile := [
		[.56,4.355,"#735741"], [.57,4.32,"#987351"], [.558,4.28,"#c19c71"],
		[.525,4.269,"#e4c698"], [.50,4.28,"#796045"], [.488,4.27,"#d3ab79"],
		[.471,4.251,"#f6dfad"], [.42,4.232,"#fff0c1"], [.27,4.21,"#fff7d6"],
		[0.,4.204,"#fffce8"]
	]
	var lamp:=MeshInstance3D.new()
	var mesh:=ImmediateMesh.new()
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	lamp.mesh=mesh
	lamp.material_override=mat
	lamp.position=Vector3(-1.84,0,-1.14)
	add_child(lamp)
	for j in profile.size()-1:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for n in 33:
			var a:=n*TAU/32.
			for k in [j,j+1]:
				var r:float=profile[k][0]
				mesh.surface_set_color(Color(profile[k][2]))
				mesh.surface_add_vertex(Vector3(r*cos(a),profile[k][1],r*sin(a)))
		mesh.surface_end()

func sample(cam: Camera3D, t: float, previous: float) -> void:
	var shut := smoothstep(.39,CLOSE,t)
	laptop.set_lid_progress(shut)
	if laptop.os and previous < .43 and t >= .43:
		laptop.os.close_lid()
	if previous < CLOSE and t >= CLOSE:
		Sfx.play_laptop_close()
	for step in STEPS:
		if previous < step and t >= step:
			Sfx.play_step(.88)
	for rustle in [3.86,5.33,6.18]:
		if previous < rustle and t >= rustle:
			Sfx.play_pocket()
	var rise:=smoothstep(1.04,1.86,t)
	var turn:=smoothstep(1.22,2.33,t)
	var walk:=smoothstep(1.68,3.48,t)
	var gait:=(t-1.96)*PI/.44
	var weight:=sin(PI*walk)
	var sit:=smoothstep(3.49,4.14,t)
	var pivot:=smoothstep(3.49,4.46,t)
	var fall:=smoothstep(4.65,5.4,t)
	var settle:=smoothstep(5.31,6.15,t)
	var pull:=smoothstep(5.98,6.73,t)
	var sink:=sin(PI*smoothstep(5.28,5.69,t))
	var pos:=Vector3(1.18,1.7,-1.68)+Vector3(-.08,-.11,-.072)*shut
	pos+=Vector3(-.36,.63,.25)*rise+Vector3(0,-.08,0)*sin(PI*rise)
	pos=pos.lerp(Vector3(-1.08,2.14,-.24),walk)
	pos+=weight*Vector3(.035*sin(gait),-.035*cos(2*gait),.052*sin(gait))
	pos=pos.lerp(Vector3(-2.15,1.825,-.74),sit)
	pos=pos.lerp(Vector3(-3.02,1.39,-2.58),fall)
	pos.y+=.13*sin(PI*fall)-.075*sink
	var yaw:=7.+76.*turn-10.*sin(PI*walk)+9.*walk+141.*pivot-51.*fall
	var pitch:=-25.-10.*shut+6.*rise-23.*walk-18.*sit-1.*pivot
	pitch=lerpf(pitch,78.,smoothstep(4.66,5.35,t))
	pitch=lerpf(pitch,9.,settle)-7.*pull+2.*sink
	var roll:=-3.*sin(PI*turn)+weight*sin(gait)*1.2-4.*sin(PI*pivot)+6.*sin(PI*fall)
	var view:=Transform3D(Basis.from_euler(Vector3(pitch,yaw,roll)*PI/180.),pos)
	view=start.interpolate_with(view,smoothstep(0,.46,t))
	cam.global_transform=global_transform*view
	cam.fov=lerpf(start_fov,71.,rise)-9.*settle
	for i in 2:
		_leg(i,t,pos,yaw)
		_arm(i,t,view,weight*sin(gait),fall,pull)
	quilt.visible=t>5.22
	if quilt.visible:
		Cloth.duvet(quilt.mesh,pull,_grasp(t))

func _grasp(t: float) -> float:
	return smoothstep(5.87,6.1,t)*(1.-smoothstep(6.67,7.12,t))

func _leg(i: int,t: float,eye: Vector3,yaw: float) -> void:
	var foot: Node3D=feet[i]
	foot.visible=t>3.72 and t<5.25
	if not foot.visible:
		return
	var slip: Node3D=slippers[i]
	var kick:=smoothstep(4.12,4.49,t-i*.17)
	var lift:=smoothstep(4.76,5.14,t-i*.05)
	var free:=smoothstep(.74,1.,kick)
	foot.position=slip.position+slip.basis*Vector3(0,.115*free,-.01-.46*kick)
	foot.position.y+=.075*sin(PI*free)
	foot.position+=Vector3(-.92,.94,.52)*lift
	foot.scale=Vector3(1.,lerpf(.84,1.,free),lerpf(.89,1.,free))
	foot.rotation.y=slip.rotation.y-PI*.5
	foot.rotation.z=.27*free+.2*lift
	# Both legs bend through a continuous set of rings, from cuff to lap.
	var side:=i*2-1
	var sit:=smoothstep(3.72,4.16,t)
	var knee:=Vector3(-2.02,.946,-.534)+Vector3(-.129,0,.183)*side
	var hip:=Vector3(-2.68,.975,-1.18)+Vector3(-.13,0,.15)*side
	knee.y+=.035*kick
	knee+=Vector3(-.34,.37,.42)*lift
	var facing:=Basis(Vector3.UP,deg_to_rad(yaw))
	# Keep the lap below the camera as the body turns onto the mattress.
	hip=(eye+facing*Vector3(.17*side,-.91,.66)).lerp(hip,sit)
	knee=(eye+facing*Vector3(.18*side,-.99,.52)).lerp(knee,sit)
	foot.position=(eye+facing*Vector3(.2*side,-1.75,1.15)).lerp(foot.position,sit)
	var ankle:=foot.transform*Vector3(-.176,.265,0)
	var pants: MeshInstance3D=foot.get_child(1)
	pants.transform=foot.transform.affine_inverse()
	Cloth.joggers(pants.mesh,ankle,knee,hip,side)

func _arm(i: int,t: float,view: Transform3D,sway: float,fall: float,pull: float) -> void:
	var side:=float(i*2-1)
	var arm: Node3D=arms[i].root
	var rig=arms[i].fingers
	var reach:=smoothstep(.02,.4,t)
	var leave:=smoothstep(1.18,1.84,t)
	var press:=smoothstep(3.12,3.56,t)*(1.-smoothstep(3.55,3.75,t))
	var grab:=smoothstep(5.49,6.07,t)
	var release:=smoothstep(6.65,7.18,t)
	var rest:=Vector3(.49*side,-.57+side*sway*.055,-.85+side*sway*.085)
	rest+=Vector3(.16*side,.23,-.035)*sin(PI*fall)
	var desk:=Vector3(.58 if i==0 else 1.68,1.08,-2.46)
	if i==1:
		var rim:=laptop.transform*laptop.lid.transform*Vector3(.255,DeskLaptop.LID_H,.0)
		desk=(rim+Vector3(.018,.012,.02)).lerp(desk,smoothstep(.91,1.14,t))
	var hand:=Vector3(.53*side,-1.15,-.68).lerp(view.affine_inverse()*desk,reach)
	hand=hand.lerp(rest,leave)
	hand=hand.lerp(view.affine_inverse()*Vector3(-2.14,1.06,-.58-.53*side),press)
	hand=hand.lerp(Vector3(.47*side,-.29,-.61),smoothstep(3.72,4.02,t)*(1.-smoothstep(4.35,4.8,t)))
	var edge:=Cloth.edge(.29*side,pull,_grasp(t))
	hand=hand.lerp(view.affine_inverse()*(edge+Vector3(-side*.035,-.028,-.065)),grab)
	hand+=Vector3(.075*side,-.15,.03)*release
	var flat:=reach*(1.-leave)+press
	var curl:=grab*(1.-release)
	rig.flick_wrist(Vector3(-7.*flat,side*6.*curl,side*5.*flat))
	for digit in range(1,5):
		var bend:=lerpf(-4.,-14.,flat)+curl*(10. if digit>1 else 14.)+digit*1.2
		rig.pose(digit,Vector3(bend,bend*1.25,bend*.62),side*(digit-2.5)*3.)
	rig.pose(0,Vector3(-4,0,0).lerp(Vector3(6,8,5),curl))
	var angles:=Vector3(23.-flat*14.,-side*29.,-side*(14.-flat*7.+grab*4.))
	angles.x+=8.*grab
	var basis_hand:=Basis.from_euler(angles*PI/180.)*.88
	arm.transform=view*Transform3D(basis_hand,hand-basis_hand*rig.thumb_pad())
