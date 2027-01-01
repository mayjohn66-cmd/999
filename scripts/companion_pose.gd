extends RefCounted
## Pose the packed companions in their shared, one-metre, -Z forward space.
## The GLB stores the skin and rest hierarchy. Each actor owns its pose and tail history.

var action := preload("res://scripts/companion_action.gd").new()
var mouth: Node3D
var skeleton: Skeleton3D
var axes: Basis
var bones := {}
var rest := {}
var bird: bool
var upright: bool
var low_tail: bool
var species: String
var tail_axes: Array[Vector3] = []
var lag: Array[float] = []
var last_yaw: float
var step := 0.
var wag := 0.
const Wingbeats = preload("res://scripts/bird_wingbeats.gd")
const Feathers = preload("res://scripts/flight_feathers.gd")
var feathers: Feathers
var wings: Wingbeats
var air := 0.
var pace := 0.
var alert := 0.

func setup(rig: Skeleton3D, fit: Basis, animal: String, facing: float) -> void:
	skeleton = rig
	axes = fit.orthonormalized()
	species = animal
	if species=="cat":
		_build_mouth()
	wag = randf()*TAU
	last_yaw = facing
	for i in rig.get_bone_count():
		var key := String(rig.get_bone_name(i))
		bones[key] = i
		rest[key] = axes * rig.get_bone_rest(i).origin
	bird = bones.has("WingL")
	if bird:
		wings = Wingbeats.new(species)
		if Feathers.PLUMAGE.has(species):
			feathers = Feathers.new(skeleton,axes,species)
	upright = species in ["otter","hamster","chipmunk","korean_squirrel"]
	low_tail = species in ["otter","rat","elephant_shrew"]
	while bones.has("Tail%d" % lag.size()):
		var i := lag.size()
		var segment: Vector3 = rest.get("Tail%d" % (i+1),rest["Tail%d" % i])
		# A vertical tip needs roll, a trailing tip needs yaw. Keep low tails horizontal.
		var axis := Vector3.UP if low_tail else segment.cross(Vector3.RIGHT).normalized()
		tail_axes.append(axis if axis.length_squared()>.5 else Vector3.UP)
		lag.append(0.)

# Pop Cat face fitted to the cheese cat's muzzle, in the rig's metre space.
func _build_mouth() -> void:
	var socket := BoneAttachment3D.new()
	skeleton.add_child(socket)
	socket.bone_name = "Head"
	var muzzle := Node3D.new()
	socket.add_child(muzzle)
	muzzle.basis = axes.inverse()
	mouth = Node3D.new()
	muzzle.add_child(mouth)
	mouth.position = Vector3(-.061,-.017,-.337)
	mouth.rotation.x = -.38
	mouth.visible = false
	_lip(Vector3(0,-.085,.078),Vector3(.128,.108,.115),"ffdfad")
	_lip(Vector3(0,-.079,.012),Vector3(.115,.095,.052),"652e26")
	_lip(Vector3(0,-.077,.005),Vector3(.104,.083,.05),"281621")
	_lip(Vector3(0,-.129,-.031),Vector3(.065,.026,.014),"f17b86")

func _lip(at: Vector3, radii: Vector3, tint: String) -> void:
	var part := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radial_segments = 16
	shape.rings = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shape.material = mat
	part.mesh = shape
	part.scale = radii*2.
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mouth.add_child(part)

func pose(key: String, angles: Vector3, offset := Vector3.ZERO) -> void:
	var i: int = bones[key]
	var local := axes.inverse()*Basis.from_euler(angles)*axes
	skeleton.set_bone_pose_rotation(i, local.get_rotation_quaternion())
	skeleton.set_bone_pose_position(i, axes.inverse()*(rest[key]+offset))

func advance(actor: Node3D, delta: float, speed: float) -> void:
	var time: float = actor._clock
	var move: float = actor._walk
	var look: Vector2 = actor._turn
	var lean: float = actor._lean
	var yaw: float = actor.yaw
	var spin := clampf(angle_difference(last_yaw,yaw)/maxf(delta,.001),-6.,6.)
	last_yaw = yaw
	var was_airborne := air>0.
	var launched: bool = actor.launch_phase>=0.
	air = move_toward(air,1. if actor.flying() or launched else 0.,delta*7.)
	move *= 1.-air
	alert = lerpf(alert,actor.perk,1.-exp(-delta*8.))
	pace = lerpf(pace,clampf(speed/actor.tall,0.,6.)*(1.-air),1.-exp(-delta*12.))
	var run := smoothstep(1.6,4.,pace)
	var stride := (.44 if bird or upright else .68)+.34*run
	step = fmod(step+TAU*delta*minf(4.6,pace/stride),TAU)
	if bird and actor.flying():
		wings.sample(actor._flight.t,actor._flight.long,air)
	elif bird and launched:
		wings.sample(actor.launch_phase,actor.launch_span,air)
	elif bird and was_airborne:
		wings.sample(1.,0.,air)
	if feathers:
		feathers.flap(air,wings.wing*1.58-.84*air,-.37*air*cos(wings.phase)*wings.drive,wings.sweep)
	var munch: float = actor._munch_t
	var dip := smoothstep(0.,.32,munch)*(1.-smoothstep(.57,1.,munch))
	action.advance(delta,launched or actor.moving() or speed>.12 or actor._standing or munch>=0. or actor._hop>0.,upright)
	pose("PlazaRoot",action.root_turn,action.root_lift)
	if species=="cat":
		mouth.visible = action.jaw>.04
		if mouth.visible:
			mouth.scale = Vector3(.53+.47*action.jaw,action.jaw,.6+.4*action.jaw)
	var breath := sin(time*2.65)*.008*(1.-move)
	var bob := .022*move*pow(cos(step),2)+(wings.rise if bird else 0.)+breath
	var roll := .045*move*sin(step) - .014*spin*move
	var pitch: float = -.14*dip+.21*lean+(wings.pitch if bird else 0.)+actor._swing*.68
	var shift := Vector3(.012*move*sin(step),bob-.032*dip+.024*lean, .04*lean)
	shift += action.shift
	var chest := Vector3(pitch,0,roll)+action.chest
	pose("Spine",chest,shift)
	var glance := look.x*(.45 if not bird else .76)*(1.-.65*move)
	var focus := maxf(action.focus,clampf(action.head.length()*1.6,0.,1.))
	var neck_offset := action.neck
	if action.name=="lock_on":
		var pivot: Vector3 = rest.Head
		neck_offset += Basis.from_euler(action.chest).inverse()*(pivot-action.shift)-pivot
	pose("Head",Vector3(look.y*.73*(1.-action.focus)-.49*dip-.048*move*sin(2.*step)-pitch*.42,
			glance*(1.-focus),-.65*roll)+action.head,Vector3(0,-.036*dip-bob*.36,-.037*dip)+neck_offset)
	for side: String in ["L","R"]:
		var sign_x := -1. if side=="L" else 1.
		if bones.has("Ear"+side):
			var twitch := pow(maxf(0.,cos(time*2.1+sign_x)),34.)
			pose("Ear"+side,Vector3(.09*move*sin(step*2.-.35)-.13*alert,0,sign_x*(.17*twitch+action.ear)))
		if bird:
			var beat := wings.wing*.23 if feathers else wings.wing
			if action.name=="ruffle":
				beat += wings.ruffle(action.time/action.SECONDS.ruffle)*action.blend*(1.-air)
			elif action.name not in ["preen","flipper_wave"] or sign_x==action.side:
				beat += action.wing*(.34 if species=="chick" and action.name=="double_hop" else 1.)
			pose("Wing"+side,Vector3(-.15*air,sign_x*(.12*beat+wings.sweep),sign_x*beat),
				Vector3.ZERO if species=="penguin" else Vector3(sign_x*.035*beat,.018*beat,0))
		_limb("Front"+side,sign_x,false,move,run,chest,shift,lean,actor._swing)
		if not bird:
			_limb("Rear"+side,sign_x,true,move,run,chest,shift,lean,actor._swing)
	_tail(delta,spin,move,action.tail,chest,shift)


func _limb(key: String, side: float, rear: bool, move: float, run: float,
		chest: Vector3, shift: Vector3, lean: float, swing: float) -> void:
	# Opposite fore and hind feet carry the weight together. The wrist
	# counter-rotates so the sole stays level through the planted half-cycle.
	if species=="otter" and not rear and action.name=="polish":
		_rub_paw(key,side)
		return
	var cycle := step+(PI if side>0. else 0.)+(PI if rear else 0.)
	var raised := maxf(0.,cos(cycle))*move
	var travel := sin(cycle)*move
	var arm := upright and not rear
	var grab := lean if not rear else 0.
	var target := Vector3(0,raised*(.058+.041*run),-travel*(.096+.041*run))
	if bird:
		target *= .74
		target += Vector3(0,.08,.08)*wings.feet
	elif air>0.:
		# 앞발과 뒷발을 서로 모아 접고 착지할 때 다시 편다.
		target += Vector3(side*.018,.105,.068 if not rear else -.072)*air
	elif arm:
		target *= .4
	if grab>0.:
		target = target.lerp(Vector3(-side*.048,.105 if arm else .245,-.11+.16*swing),grab)
	var angle := .33*travel+.47*grab+.18*air
	if not rear and (upright or action.name not in ["wash","offer_paw","stalk"] or action.side==side):
		target += Vector3(-side*action.reach.x,action.reach.y,action.reach.z)
		angle += action.paw
		var lift := action.left_lift if side<0. else action.right_lift
		target.y += lift
		angle += 2.2*lift
	var foot: Vector3 = rest[key+"Paw"]
	var shoulder: Vector3 = rest[key]
	var hinge := Basis(Vector3.RIGHT, angle)
	var counter := Basis.from_euler(chest).inverse()
	var local := counter*(shoulder+foot+target-shift)-hinge*foot-shoulder
	pose(key,Vector3(angle,0,0),local)
	pose(key+"Paw",Vector3(-angle+.21*raised-.34*grab,0,0))

# Anchor at the shoulders. Both paws meet on the chest centreline before
# sliding in opposite directions; the wrists stay aligned with the palms.
func _rub_paw(key: String, side: float) -> void:
	var t := action.time/float(action.SECONDS.polish)
	var hold := smoothstep(0.,.22,t)*(1.-smoothstep(.78,1.,t))*action.blend
	var slide := sin(TAU*4.*t)*smoothstep(.21,.31,t)*(1.-smoothstep(.69,.78,t))
	var shoulder: Vector3 = rest[key]
	var wrist: Vector3 = rest[key+"Paw"]
	var goal := Vector3(.15+side*.044,.377+side*.022*slide,-.319)
	var target := wrist.lerp(goal-rest.Spine-shoulder,hold)
	var arm := Basis(Quaternion(wrist.normalized(),target.normalized()))
	var palm := Basis.from_euler(Vector3(.28,0,-side*.17)*hold)
	pose(key,arm.get_euler(),target-arm*wrist)
	pose(key+"Paw",(arm.inverse()*palm).get_euler())

func _tail(delta: float, spin: float, move: float, extra_wag: float, chest: Vector3, shift: Vector3) -> void:
	if lag.is_empty():
		return
	var dog := species=="dog"
	var rate := (8.2 if dog else 2.8)+move*2.+alert*3.
	wag = fmod(wag+delta*rate,TAU)
	var strength := (.15 if dog else .087)+.028*move+extra_wag+.04*alert
	if low_tail:
		strength *= .48
	if bird:
		strength *= .64
	# Low-pass angular velocity down the chain. Never integrate frame angles
	# into bone poses, so stopping and crossing +/-PI cannot accumulate twist.
	var previous := spin
	for i in lag.size():
		lag[i] = lerpf(lag[i],previous,1.-exp(-delta*(15. if dog else 10.)))
		previous = lag[i]
		var w := sin(wag-.58*i)+.24*sin(2.*wag-.74*i)
		var bend := strength*w-clampf(lag[i]*.018,-.09,.09)
		var key := "Tail%d" % i
		var rot := Basis(tail_axes[i],bend)
		var offset := Vector3.ZERO
		if i==0 and low_tail:
			var back := Basis.from_euler(chest).inverse()
			offset = back*(rest[key]-shift)-rest[key]
			rot = back*rot
		elif bird:
			rot = Basis(Vector3.RIGHT,.07*sin(wag-.5*i))*rot
		pose(key,rot.get_euler(),offset)
