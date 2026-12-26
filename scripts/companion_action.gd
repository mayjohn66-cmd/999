extends RefCounted
## A gesture is sampled in the same forward-facing space as CompanionPose.
## Keep its local clock separate from the gameplay reaction timer.
const SETS := {
	"sparrow":["listen","peck"], "crow":["listen","watch"],
	"seagull":["watch","listen"], "parrot":["listen","preen"],
	"dog":["bow","shake","sniff"],
	"fox":["sniff","bow","listen"],
	"cat":["stretch","wash","listen"],
	"red_panda":["wash","stretch","sniff"],
	"raccoon":["wash","sniff","shake"],
	"rabbit":["listen","wash","sniff"],
	"rat":["wash","sniff","listen"],
	"elephant_shrew":["sniff","listen","wash"],
	"hamster":["nibble","wash","listen"],
	"chipmunk":["wash","listen","nibble"],
	"korean_squirrel":["nibble","listen","wash"],
	"capybara":["doze","sniff","shake"],
	"horned_owl":["watch","preen","ruffle"],
	"earless_owl":["watch","ruffle","preen"],
	"penguin":["waddle","ruffle","preen"],
	"chick":["peck","ruffle","listen"],
	"chicken":["ruffle","peck","preen"],
	"white_duck":["preen","ruffle","peck"],
	"mallard_duck":["ruffle","preen","peck"],
	"bushtit":["peck","preen","ruffle"],
	"magpie":["preen","peck","listen"],
}
const SECONDS := {"bow":1.65,"shake":1.15,"stretch":2.5,"wash":2.1,"sniff":1.75,
	"listen":1.9,"nibble":1.8,"doze":3.4,"watch":2.45,"preen":2.2,"ruffle":1.35,
	"waddle":1.75,"peck":1.45}
var name := ""
var index := 0
var time := 0.
var blend := 0.
var side := -1.
var head := Vector3.ZERO
var chest := Vector3.ZERO
var shift := Vector3.ZERO
var reach := Vector3.ZERO
var paw := 0.
var wing := 0.
var ear := 0.
var tail := 0.

func start(animal: String) -> void:
	if name!="":
		return
	var cycle: Array = SETS.get(animal,["listen","sniff"])
	name = cycle[index%cycle.size()]
	index += 1
	side = -side
	time = 0.
	blend = 1.

func advance(delta: float, interrupt: bool, upright: bool) -> void:
	if name=="":
		return
	time += delta
	var t := minf(time/float(SECONDS[name]),1.)
	if interrupt or blend<1.:
		blend = move_toward(blend,0.,delta*7.)
	var k := smoothstep(0.,.22,t)*(1.-smoothstep(.74,1.,t))*blend
	var wave := TAU*t
	var scrub := .5+.5*sin(wave*4.)
	if t>=1. or blend<=0.:
		name = ""
		k = 0.
	match name:
		"stretch","bow":
			var bow := name=="bow"
			var press := k*(.82+.18*sin(wave*2.)) if bow else k
			chest.x = -.34*press
			shift = Vector3(0,-.069,.045)*press
			reach.z = -.13*press
			head.x = (.51 if bow else .16)*press
			tail = (.13 if bow else .03)*k
		"shake":
			head = Vector3(-.12,.45*sin(wave*5.),.25*cos(wave*5.))*k
			chest.z = .12*sin(wave*5.-1.)*k
			ear = .32*sin(wave*5.-1.6)*k
		"wash","nibble":
			var both := upright or name=="nibble"
			var lift := .11 if both else .225
			reach = Vector3(.051,lift+.04*scrub,-.073)*k
			paw = (.45+.23*scrub)*k
			head = Vector3(-.53+.15*scrub,0 if both else -.29*side,.13*side)*k
			chest.x = -.11*k
			shift.x = 0. if both else -.037*side*k
		"sniff","peck":
			var peck := name=="peck"
			var down := pow(.5-.5*cos(wave*3.),2.) if peck else .78+.12*sin(wave*5.)
			chest.x = (-.45 if peck else -.29)*down*k
			shift.y = -.058*down*k
			head = Vector3(-.61*down,.4*sin(wave)*side,0)*k
		"listen","watch":
			var scan := smoothstep(.14,.29,t)-1.85*smoothstep(.47,.64,t)
			head = Vector3(.14,scan*side*(1.36 if name=="watch" else .66),-.24*scan*side)*k
			ear = -.24*k
			shift.y = .025*k
		"doze":
			head = Vector3(-.45+.085*sin(wave*2.),.16*side,.18*side)*k
			shift.y = -.066*k
		"preen":
			head = Vector3(-.47+.19*sin(wave*3.),-1.04*side,.23*side)*k
			wing = (.27+.13*scrub)*k
			chest.z = -.1*side*k
		"ruffle":
			wing = (.55+.37*sin(wave*4.))*k
			shift.y = .032*scrub*k
			head.x = .21*k
			tail = .09*k
		"waddle":
			chest.z = .21*sin(wave*2.)*k
			shift.x = -.07*sin(wave*2.)*k
			head.z = -.29*sin(wave*2.-.55)*k
			wing = .56*k
		_:
			head = Vector3.ZERO
			chest = Vector3.ZERO
			shift = Vector3.ZERO
			reach = Vector3.ZERO
			paw = 0.
			wing = 0.
			ear = 0.
			tail = 0.
