extends RefCounted
## Pose the packed companions in their shared, one-metre, -Z forward space.
## The GLB stores the skin and rest hierarchy. Each actor owns its pose and tail history.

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
var flap := 0.
var air := 0.
var pace := 0.
var alert := 0.

func setup(rig: Skeleton3D, fit: Basis, animal: String, facing: float) -> void:
	skeleton = rig
	axes = fit.orthonormalized()
	species = animal
	wag = randf()*TAU
	flap = randf()*TAU
	last_yaw = facing
	for i in rig.get_bone_count():
		var key := String(rig.get_bone_name(i))
		bones[key] = i
		rest[key] = axes * rig.get_bone_rest(i).origin
	bird = bones.has("WingL")
	upright = species in ["hamster","chipmunk","korean_squirrel"]
	low_tail = species in ["rat","elephant_shrew"]
	while bones.has("Tail%d" % lag.size()):
		var i := lag.size()
		var segment: Vector3 = rest.get("Tail%d" % (i+1),rest["Tail%d" % i])
		# A vertical tip needs roll, a trailing tip needs yaw. Keep low tails horizontal.
		var axis := Vector3.UP if low_tail else segment.cross(Vector3.RIGHT).normalized()
		tail_axes.append(axis if axis.length_squared()>.5 else Vector3.UP)
		lag.append(0.)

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
	air = move_toward(air,1. if actor.flying() else 0.,delta*6.)
	alert = lerpf(alert,actor.perk,1.-exp(-delta*8.))
	pace = lerpf(pace,clampf(speed/actor.tall,0.,6.)*(1.-air),1.-exp(-delta*12.))
	var run := smoothstep(1.6,4.,pace)
	var stride := (.44 if bird or upright else .68)+.34*run
	step = fmod(step+TAU*delta*minf(4.6,pace/stride),TAU)
	flap = fmod(flap+delta*TAU*(4.2 if actor.tall>.7 else 5.8),TAU)
	var munch: float = actor._munch_t
	var dip := smoothstep(0.,.32,munch)*(1.-smoothstep(.57,1.,munch))
	var trick := sin(PI*maxf(0.,actor.act_t))
	var breath := sin(time*2.65)*.008*(1.-move)
	var bob := .022*move*pow(cos(step),2)+.022*air*sin(flap)+breath
	var roll := .045*move*sin(step) - .014*spin*move
	var pitch: float = -.14*dip+.21*lean+.055*air+actor._swing*.68
	var shift := Vector3(.012*move*sin(step),bob-.032*dip+.024*lean, .04*lean)
	var chest := Vector3(pitch,0,roll)
	pose("Spine",chest,shift)
	var glance := look.x*(.45 if not bird else .76)*(1.-.65*move)
	var tilt := .26*trick*sin(2.*PI*actor.act_t)
	pose("Head",Vector3(look.y*.73-.49*dip-.048*move*sin(2.*step)-pitch*.42,
			glance,tilt-.65*roll),Vector3(0,-.036*dip-bob*.36,-.037*dip))
	for side: String in ["L","R"]:
		var sign_x := -1. if side=="L" else 1.
		if bones.has("Ear"+side):
			var twitch := pow(maxf(0.,cos(time*2.1+sign_x)),34.)
			pose("Ear"+side,Vector3(.09*move*sin(step*2.-.35)-.13*alert,0,sign_x*(.17*twitch+.09*trick)))
		if bird:
			var beat := air*(.62+.48*sin(flap))+.28*trick
			pose("Wing"+side,Vector3(-.15*air,sign_x*.12*beat,sign_x*beat),
				Vector3(sign_x*.08*beat,.055*beat,0))
		_limb("Front"+side,sign_x,false,move,run,chest,shift,lean,actor._swing)
		if not bird:
			_limb("Rear"+side,sign_x,true,move,run,chest,shift,lean,actor._swing)
	_tail(delta,spin,move,trick,chest,shift)


func _limb(key: String, side: float, rear: bool, move: float, run: float,
		chest: Vector3, shift: Vector3, lean: float, swing: float) -> void:
	# Opposite fore and hind feet carry the weight together. The wrist
	# counter-rotates so the sole stays level through the planted half-cycle.
	var cycle := step+(PI if side>0. else 0.)+(PI if rear else 0.)
	var raised := maxf(0.,cos(cycle))*move
	var travel := sin(cycle)*move
	var arm := upright and not rear
	var grab := lean if not rear else 0.
	var target := Vector3(0,raised*(.058+.041*run),-travel*(.096+.041*run))
	if bird:
		target *= .74
		target += Vector3(0,.08,.08)*air
	elif arm:
		target *= .4
	if grab>0.:
		target = target.lerp(Vector3(-side*.048,.105 if arm else .245,-.11+.16*swing),grab)
	var angle := .33*travel+.47*grab+.18*air
	var foot: Vector3 = rest[key+"Paw"]
	var shoulder: Vector3 = rest[key]
	var hinge := Basis(Vector3.RIGHT, angle)
	var counter := Basis.from_euler(chest).inverse()
	var local := counter*(shoulder+foot+target-shift)-hinge*foot-shoulder
	pose(key,Vector3(angle,0,0),local)
	pose(key+"Paw",Vector3(-angle+.21*raised-.34*grab,0,0))

func _tail(delta: float, spin: float, move: float, trick: float, chest: Vector3, shift: Vector3) -> void:
	if lag.is_empty():
		return
	var dog := species=="dog"
	var rate := (8.2 if dog else 2.8)+move*2.+alert*3.
	wag = fmod(wag+delta*rate,TAU)
	var strength := (.15 if dog else .087)+.028*move+.044*trick+.04*alert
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
