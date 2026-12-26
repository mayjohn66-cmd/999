extends RefCounted
## A gesture is sampled in the same forward-facing space as CompanionPose.
## Keep its local clock separate from the gameplay reaction timer.
const SETS := {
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
# Only free idle slots count towards a gag. Greetings and work never queue one.
const GAGS := {
	"dog":"groove", "fox":"double_take", "cat":"oiia", "red_panda":"drum",
	"raccoon":"drum", "rabbit":"double_take", "rat":"double_take",
	"elephant_shrew":"double_take", "hamster":"drum", "chipmunk":"drum",
	"korean_squirrel":"double_take", "capybara":"groove",
	"horned_owl":"stare", "earless_owl":"stare", "penguin":"shuffle",
	"chick":"strut", "chicken":"strut", "white_duck":"shuffle",
	"mallard_duck":"shuffle", "bushtit":"strut", "magpie":"stare",
	"sparrow":"double_take", "parrot":"groove", "crow":"double_take",
	"seagull":"groove", "otter":"groove", "raccoon_dog":"double_take",
	"hedgehog":"double_take", "cat_base":"oiia", "cat_calico":"maxwell",
	"rat_chef":"groove",
}
const CAT_LOOPS := {
	"cat":["oiia","maxwell","pop_cat","drum"],
	"cat_base":["oiia","maxwell","groove"],
	"cat_calico":["maxwell","oiia","double_take"],
}
var cat_index := 0
var root_turn := Vector3.ZERO
var root_lift := Vector3.ZERO
var jaw := 0.
var idle_left := randi_range(1,3)
var left_lift := 0.
var right_lift := 0.
var neck := Vector3.ZERO
var focus := 0.
const SECONDS := {"oiia":2.55,"maxwell":2.55,"pop_cat":2.55,"groove":2.4,"double_take":1.95,"drum":2.15,"stare":2.25,
	"shuffle":2.4,"strut":2.05,"bow":1.65,"shake":1.15,"stretch":2.5,"wash":2.1,"sniff":1.75,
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

func idle(animal: String) -> void:
	if name!="":
		return
	if idle_left>0 or not GAGS.has(animal):
		idle_left -= 1
		start(animal)
		return
	idle_left = randi_range(3,5)
	if CAT_LOOPS.has(animal):
		var clips: Array = CAT_LOOPS[animal]
		_begin(clips[cat_index%clips.size()])
		cat_index += 1
	else:
		_begin(GAGS[animal])

func start(animal: String) -> void:
	if name!="":
		return
	var cycle: Array = SETS.get(animal,["listen","sniff"])
	_begin(cycle[index%cycle.size()])
	index += 1

func _begin(clip: String) -> void:
	name = clip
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
	# Faster accents than the ordinary gestures, with a clean ease out.
	var hit := smoothstep(0.,.1,t)*(1.-smoothstep(.86,1.,t))*blend
	match name:
		"oiia":
			# Whole revolutions separated by dead stops. On interruption
			# return through the nearest facing, never unwind all the turns.
			var turns := smoothstep(.065,.235,t)+2.*smoothstep(.32,.59,t)+smoothstep(.69,.855,t)
			if blend==1.:
				root_turn.y = wrapf(TAU*turns,-PI,PI)
			else:
				root_turn.y = move_toward(root_turn.y,0.,delta*24.)
			var wind := sin(PI*turns)
			root_lift.y = .062*wind*wind*hit
			chest.x = -.12*hit
			head.x = .22*hit
			focus = hit
		"maxwell":
			# Rock about the belly, lifting the lower paws clear of the floor.
			var rock := sin(4.*wave)*hit
			root_turn = Vector3(0,.46*rock,.24*rock)
			root_lift = Vector3(.155*rock,.112*absf(rock),0)
			head = Vector3(.17*cos(8.*wave)*hit,-.16*rock,-.08*rock)
			focus = hit
		"pop_cat":
			for beat: float in [.08,.25,.49,.60,.76]:
				var age := t-beat
				var hold := .115 if beat>.7 else .061
				if age>=0. and age<hold+.032:
					jaw = smoothstep(0.,.021,age)*(1.-smoothstep(hold,hold+.032,age))*blend
					break
				jaw = 0.
			head.x = .29*jaw
			neck.y = .043*jaw
			chest.x = .065*jaw
			focus = hit
		"groove": # Nod on the beat, shoulders following half a beat behind.
			var sway := sin(3.*wave)
			head = Vector3(.32*cos(6.*wave),.22*sway,.35*sway)*hit
			chest.z = -.12*sin(3.*wave-.55)*hit
			shift = Vector3(.055*sway,.025*cos(6.*wave-.6),0)*hit
			ear = .18*sin(6.*wave-.6)*hit
			tail = .10*hit
		"double_take": # Look away, snap back, hold, then lean closer.
			var snap := smoothstep(.26,.34,t)
			var zoom := smoothstep(.52,.61,t)
			head = Vector3(.18*snap-.26*zoom,side*(.8-1.13*snap),side*(.16-.49*snap+.23*zoom))*hit
			neck = Vector3(0,.032*snap,-.074*zoom)*hit
			shift = Vector3(0,.052*snap,-.053*zoom)*hit
			ear = -.33*snap*hit
			focus = hit
		"drum": # Alternating taps, a rest, then both paws together.
			var tap := sin(4.*wave)
			var combo := 1.-smoothstep(.57,.65,t)
			var finish := smoothstep(.66,.73,t)*(1.-smoothstep(.75,.81,t))
			var height := .113 if upright else .157
			left_lift = height*hit*(maxf(tap,0.)*combo+finish)
			right_lift = height*hit*(maxf(-tap,0.)*combo+finish)
			reach.z = -.067*hit
			head.x = (-.24+.14*absf(tap)*combo+.26*finish)*hit
			chest.z = -.085*tap*combo*hit
			shift.y = -.033*hit
		"stare":
			var snap := smoothstep(.2,.29,t)
			var tilt := smoothstep(.54,.61,t)
			head = Vector3(-.08,side*1.07*(1.-snap),side*.56*tilt)*hit
			neck = Vector3(0,.035,-.068)*snap*hit
			focus = hit
		"strut":
			var thrust := tanh(3.*sin(4.*wave))
			neck = Vector3(0,.027*cos(4.*wave),-.077*thrust)*hit
			head = Vector3(.21*thrust,.35*sin(2.*wave),0)*hit
			chest.x = .13*thrust*hit
			wing = (.28+.19*thrust)*hit
		"shuffle":
			var rock := sin(3.*wave)
			shift = Vector3(.072*rock,.033*absf(rock),0)*hit
			chest.z = -.22*rock*hit
			head.z = .39*sin(3.*wave-.47)*hit
			wing = (.63+.29*cos(6.*wave))*hit
			left_lift = .084*maxf(rock,0.)*hit
			right_lift = .084*maxf(-rock,0.)*hit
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
			root_turn = Vector3.ZERO
			root_lift = Vector3.ZERO
			jaw = 0.
			left_lift = 0.
			right_lift = 0.
			neck = Vector3.ZERO
			focus = 0.
			head = Vector3.ZERO
			chest = Vector3.ZERO
			shift = Vector3.ZERO
			reach = Vector3.ZERO
			paw = 0.
			wing = 0.
			ear = 0.
			tail = 0.
