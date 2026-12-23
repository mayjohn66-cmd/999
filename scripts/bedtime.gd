extends Node3D
## Room-local choreography. One clock drives the gaze, lid, fingers and bedding.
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
		_oval(foot,Vector3(.53,.205,.29),Vector3.ZERO,Color("#efe6d3"))
		_oval(foot,Vector3(.26,.37,.25),Vector3(.1,.12,0),Color("#efe6d3"))
		var pants := MeshInstance3D.new()
		pants.mesh = ImmediateMesh.new()
		var fabric:=StandardMaterial3D.new()
		fabric.cull_mode=BaseMaterial3D.CULL_DISABLED
		fabric.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		fabric.vertex_color_use_as_albedo=true
		pants.material_override=fabric
		foot.add_child(pants)
	# Flush ceiling light above the bed, visible during the upward tilt.
	_oval(self,Vector3(1.15,.13,1.15),Vector3(-1.84,4.33,-1.14),Color("#a68c6d"))
	_oval(self,Vector3(1.03,.16,1.03),Vector3(-1.84,4.28,-1.14),Color("#fff1c0"))
	add_child(quilt)
	quilt.mesh = ImmediateMesh.new()
	var cotton := StandardMaterial3D.new()
	cotton.vertex_color_use_as_albedo = true
	cotton.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cotton.cull_mode = BaseMaterial3D.CULL_DISABLED
	quilt.material_override = cotton

func _oval(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var obj := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radial_segments=14
	sphere.rings=8
	obj.mesh=sphere
	obj.scale=size
	obj.position=pos
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	obj.material_override=mat
	parent.add_child(obj)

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
		_cover(pull)

func _leg(i: int,t: float,eye: Vector3,yaw: float) -> void:
	var foot: Node3D=feet[i]
	foot.visible=t>3.72 and t<5.25
	if not foot.visible:
		return
	var slip: Node3D=slippers[i]
	var kick:=smoothstep(4.12,4.49,t-i*.17)
	var lift:=smoothstep(4.72,5.14,t-i*.05)
	foot.position=slip.position+Vector3(-.06,.089,0)+Vector3(-.33,.098,-.15)*kick
	foot.position.y+=.12*sin(PI*kick)
	foot.position+=Vector3(-.92,.94,.52)*lift
	foot.rotation.z=.16*kick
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
	var ankle:=foot.position+Vector3(.045,.12,0)
	var points:=[ankle,ankle.lerp(knee,.11),ankle.lerp(knee,.15),ankle.lerp(knee,.78),knee,knee.lerp(hip,.17),hip]
	var widths:=[.112,.117,.139,.171,.18,.185,.21]
	var pants: MeshInstance3D=foot.get_child(2)
	pants.transform=foot.transform.affine_inverse()
	var cloth: ImmediateMesh=pants.mesh
	cloth.clear_surfaces()
	var rings: Array[PackedVector3Array]=[]
	for j in points.size():
		var axis: Vector3=points[mini(j+1,6)]-points[maxi(j-1,0)]
		var across:=Vector3(-1,0,1).slide(axis.normalized()).normalized()
		var up:=across.cross(axis).normalized()
		var ring:=PackedVector3Array()
		for n in 17:
			var theta:=n*TAU/16
			ring.append(points[j]+(cos(theta)*across+sin(theta)*up)*widths[j])
		rings.append(ring)
	for j in 6:
		cloth.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for n in 17:
			for k in [j,j+1]:
				cloth.surface_set_color(Color("#515970")*(.91+.17*sin(n*TAU/16)+(.07 if k==4 else 0.)))
				cloth.surface_add_vertex(rings[k][n])
		cloth.surface_end()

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
	var edge:=_edge(.29*side,pull)
	hand=hand.lerp(view.affine_inverse()*(edge+Vector3(-side*.035,-.07,-.052)),grab)
	hand+=Vector3(.075*side,-.15,.03)*release
	var flat:=reach*(1.-leave)+press
	var curl:=grab*(1.-release)
	rig.flick_wrist(Vector3(-7.*flat,side*6.*curl,side*5.*flat))
	for digit in range(1,5):
		var bend:=lerpf(-4.,-14.,flat)+curl*16.+digit*1.2
		rig.pose(digit,Vector3(bend,bend*1.25,bend*.62),side*(digit-2.5)*3.)
	rig.pose(0,Vector3(-4,0,0).lerp(Vector3(6,8,5),curl))
	var angles:=Vector3(23.-flat*14.,-side*29.,-side*(14.-flat*7.+grab*4.))
	angles.x+=8.*grab
	var basis_hand:=Basis.from_euler(angles*PI/180.)*.88
	arm.transform=view*Transform3D(basis_hand,hand-basis_hand*rig.thumb_pad())

func _edge(x: float,p: float) -> Vector3:
	return Vector3(-3.02-x,1.205+.12*p+.105*sin(PI*p)-.14*x*x+.025*sin(13*x),-1.29-.78*p+.22*x*x)

func _cover(p: float) -> void:
	var mesh: ImmediateMesh=quilt.mesh
	mesh.clear_surfaces()
	for j in 9:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in 37:
			var x:=(i-18)*.06
			for k in [j,j+1]:
				var u:float=k/9.
				var v:=_edge(x,p)
				v.z+=u*(1.42+.78*p)
				v.y-=.27*u+.32*pow(absf(x),4)+.045*absf(sin(9*x+u*3))
				if k==0:
					v.y-=.48
					v.z-=.17+.08*cos(15*x)+.045*sin(32*x)
				elif k==1:
					v.z-=.16+.036*cos(15*x)
				elif k==2:
					v.z-=.24
					v.y+=.04
				var tint:=Color("#e2efde") if k==1 or k==2 else Color("#99ccbe")
				mesh.surface_set_color(tint*(.85+.085*cos(15*x+u*3)+.048*sin(33*x)-.08*u))
				mesh.surface_add_vertex(v)
		mesh.surface_end()
