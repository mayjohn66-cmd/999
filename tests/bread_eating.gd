extends Node
# Shared by gameplay and the bread viewer.
var approach_basis := Basis(Vector3.RIGHT,1.62)*Basis(Vector3.UP,.46)
const Bait = preload("res://scripts/bait_prep_visual.gd")
var shapes = preload("res://tests/bread_bites.scn").instantiate()
var snd = AudioStreamPlayer.new()
const BreadGrip = preload("res://scripts/bread_grip.gd")
var bread_id: String
var piece: MeshInstance3D
var bread: Transform3D
var grip: Transform3D
var b: AABB
var mouth: Vector3
var second_edge: Vector3
var original: Mesh
var bitten: Mesh
var depth: float
var pitch: float
var clearance: float
var curl: float
var played := 0

func _ready():
	add_child(shapes)
	shapes.hide()
	add_child(snd)
	snd.stream=crunch()

func reset(p):
	snd.stop()
	snd.stream_paused=false
	played=0
	p.off_grip.flick_wrist(Vector3.ZERO)
	p.stage.hide()

func begin(p,id,portion: int):
	bread_id=id
	var slots=Bait.bread_slots(id)
	var part=Bait.portion_part(slots,portion)
	piece=p.half if portion==0 else (p.middle if part=="Mid" else p.other)
	original=Bait.tear_mesh(id,part,3)
	var shape=shapes.get_node(NodePath(id+"_"+part))
	bitten=shape.mesh
	for i in bitten.get_surface_count():
		bitten.surface_set_material(i,original.surface_get_material(i))
	mouth=shape.get_meta("rim")
	second_edge=shape.get_meta("second")
	b=original.get_aabb()
	bread=piece.transform
	var hand=p.left.transform*p.support_wrist
	grip=hand.affine_inverse()*bread
	depth=maxf(0,b.size.z*bread.basis.z.length()-.075)
	# A thick end piece can extend past the bite point toward the lens.
	var approach=approach_basis
	clearance=0.
	var scaled_approach=approach.scaled_local(bread.basis.get_scale())
	for v in original.get_faces():
		clearance=maxf(clearance,(scaled_approach*(v-second_edge)).z)
	curl=clampf(1-depth*3,.20,1)
	pitch=1.14 if id in ["bread_croissant","bread_baguette","bread_garlic"] else .94

func sample(p,camera,u):
	p.stage.show()
	p.left.show()
	piece.visible=u<2.69
	piece.mesh=bitten if u>=1.01 else original
	var rise=smoothstep(.04,.57,u)
	# Keep the elbow bent between bites. Ease out along a short arc,
	# then turn the next edge in before bringing it back to the lips.
	var draw=smoothstep(.58,1.01,u)
	var pause=smoothstep(1.12,1.64,u)
	var retreat=pause*(1.0-smoothstep(1.90,2.41,u))
	var near=draw-.32*retreat
	var look=smoothstep(0,.51,u)-smoothstep(2.60,3.09,u)
	var recoil=0.0
	for hit in [1.01,2.41]:
		var a=clampf((u-hit)/.235,0,1)
		recoil+=sin(TAU*a)*(1-a)
	var hits=int(u>=1.01)+int(u>=2.41)
	if hits>played:
		played=hits
		snd.pitch_scale=pitch*(1.06 if hits==1 else .91)
		if not Sfx.muted:
			snd.play()
	var inspect=Vector3(-.081,-.123,-.66-depth*.35)
	var center=Vector3(-.4,-.86,-.64).lerp(inspect,rise)

	center.y+=.009*sin(u*6)*look+.009*recoil
	var tilt=Basis(Vector3.BACK,-.15*rise+.12*pause-.18*near)
	tilt*=Basis(Vector3.RIGHT,.16*rise-.28*near)
	tilt*=Basis(Vector3.UP,.11*sin(u*5))

	# Keep the sleeve low while the wrist turns the held slice toward the mouth.
	var flex=smoothstep(.49,.95,u)-.26*smoothstep(1.17,1.69,u)*(1.0-smoothstep(1.85,2.36,u))
	var effort=smoothstep(.01,.41,u)*(1-smoothstep(2.53,2.95,u))
	var rest_bend=Vector3(3,-3,-22)*effort
	var bend=rest_bend+Vector3(38,9,-6)*flex

	var wrist=p.off_grip.flick_wrist(bend)

	# Aim the bitten rim, not the bread's centre, at the mouth below the lens.
	var held=Transform3D(tilt*bread.basis,Vector3.ZERO)
	var edge=mouth.lerp(second_edge,smoothstep(1.25,2.21,u))
	var approach=approach_basis
	var orient=held.basis.orthonormalized().slerp(approach,flex).scaled_local(bread.basis.get_scale())
	var goal=Vector3(0,-.20-depth*.42,-maxf(.128+depth*.31,clearance+.155))
	var pos=center.lerp(goal-orient*(edge-b.get_center()),draw)
	pos+=Vector3(-.065,.032,-.158)*retreat
	pos.y+=.018*sin(PI*retreat)+.006*recoil*draw
	pos.y-=.012*sin(PI*near)+.48*smoothstep(2.42,2.69,u)
	held=Transform3D(orient,pos-orient*b.get_center())
	p.left.transform=held*(wrist*grip).affine_inverse()
	piece.transform=p.left.transform*wrist*grip
	BreadGrip.fingers(p.off_grip,bread_id,1.,0.,flex*curl,1-smoothstep(2.51,2.74,u))
	camera.rotate_object_local(Vector3.RIGHT,deg_to_rad(-4*look-2.3*near-1.65*recoil))

func crunch():
	var rng=RandomNumberGenerator.new()
	rng.seed=802
	var wav=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=44100
	var samples=PackedByteArray()
	samples.resize(36000)
	var low=0.
	for i in 18000:
		var t=i/44100.
		var env=0.
		for hit in [0.,.021,.06,.099,.123,.182,.221,.28]:
			if t>=hit:
				env+=exp(-85.*(t-hit))*.52*exp(-6.*hit)
		var x=rng.randf_range(-1,1)
		low=lerpf(low,x,.26)
		samples.encode_s16(2*i,int(28000*(low*.85+.15*x)*env))
	wav.data=samples
	return wav
