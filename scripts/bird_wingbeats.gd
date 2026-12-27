extends RefCounted
## 게임 연출용 날갯짓. 비둘기 무리는 ToonFactory의 군집 셰이더에서 따로 처리한다.
## 종별 [유형, 초당 박자, 회전 폭, 한 묶음의 박자 수, 쉬는 시간, 몸의 반동].
## 원본 Flight 클립이 있으면 회전 폭과 활공 구간은 그 클립을 따른다.
const STYLES := {
	"sparrow":      ["burst", 8.4, .0, 0, .0, .0],
	"crow":         ["deep", 3.25, .0, 0, .0, .0],
	"seagull":      ["glide", 1.3, .0, 0, .0, .0],
	"bushtit":      ["burst", 8.9, .36, 4, .14, .014],
	"magpie":       ["bound", 4.6, .48, 3, .23, .024],
	"white_duck":   ["steady", 5.1, .39, 0, .0, .014],
	"mallard_duck": ["steady", 5.9, .42, 0, .0, .015],
	"horned_owl":   ["glide", 2.65, .51, 2, .64, .016],
	"earless_owl":  ["glide", 3.05, .46, 2, .52, .015],
	"parrot":       ["burst", 6.5, .43, 5, .12, .019],
	"chick":        ["flutter", 8.2, .12, 0, .0, .0],
	"chicken":      ["flutter", 5.4, .26, 0, .0, .0],
	"penguin":      ["flipper", 2.4, .29, 0, .0, .0],
}
var style: String
var rate: float
var span: float
var strokes: int
var pause: float
var bounce: float
var phase := 0.
var flight_seconds := 0.
var drive := 1.
var wing := 0.
var rise := 0.
var pitch := 0.
var sweep := 0.
var feet := 0.

func _init(id: String) -> void:
	var spec: Array = STYLES.get(id,STYLES.magpie)
	style = spec[0]
	rate = spec[1]
	span = spec[2]
	strokes = spec[3]
	pause = spec[4]
	bounce = spec[5]

func sample(progress: float, seconds: float, air: float) -> void:
	# Keep the phase continuous while moving from takeoff to cruise to braking.
	var launch := 1.-smoothstep(.02,.23,progress)
	var brake := smoothstep(.78,.97,progress)
	var cruise := (1.-launch)*(1.-brake)
	if seconds>0.:
		flight_seconds = seconds
	var elapsed := progress*flight_seconds
	var cycle := elapsed*rate
	drive = 1.
	if strokes>0:
		var group := float(strokes)+pause*rate
		var u := fmod(cycle,group)
		var coast := smoothstep(strokes-.32,strokes+.1,u)*(1.-smoothstep(group-.35,group,u))*cruise
		drive -= coast
		# A short bound folds the wings. An owl holds them open.
		cycle = floorf(cycle/group)*strokes+minf(u,strokes)
		if brake>0.:
			cycle += maxf(0.,elapsed-.78*flight_seconds)*rate*.65
	phase = TAU*cycle
	var stroke := sin(phase+.20*sin(phase))
	var folded := .17 if style=="burst" else .47 if style=="bound" else .81
	var baseline := .64+.095*brake
	wing = air*lerpf(folded,baseline+span*stroke*(1.+.12*launch),drive)
	rise = air*bounce*drive*sin(phase-.85)
	pitch = air*(.11*launch-.09*cruise+.24*brake)
	sweep = air*(.13*cos(phase)*drive-.17*brake)
	feet = air*(1.-brake)

func ruffle(t: float) -> float:
	var envelope := smoothstep(0.,.19,t)*(1.-smoothstep(.72,1.,t))
	var beat := sin(TAU*t*rate*.78)
	if style=="flipper":
		return envelope*(.58+.31*beat)
	if style=="flutter":
		return envelope*(.36+span*beat)
	return envelope*(.55+span*.76*beat)
