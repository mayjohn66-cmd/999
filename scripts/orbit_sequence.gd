extends RefCounted
## 발사 시점은 이 구간들의 합으로 정한다. 본편과 예제 모두 같은 타임라인을 이용한다.
const DIP := .15
const RISE := .60
const SWAP := DIP+RISE
const DOCK := .70
const ARRIVED := SWAP+DOCK
const OPEN := 1.20
const READY := ARRIVED+OPEN
const AIM_HOLD := .32
const CHARGE := READY+AIM_HOLD
const BUILD := 1.36
const CHARGED := CHARGE+BUILD
const SNAP := .26
const RELEASE := CHARGED+SNAP
const WIDE := 130.
const NORMAL := 75.

var dip := 0.
var height := 0.
var widen := 0.
var dock := 0.
var restore := 0.
var hatch := 0.
var popup := 0.
var charge := 0.
var space := false
var fired := false
var _track: Tween
var _clock := 0.

func start(owner: Node) -> void:
	stop()
	dip = 0.
	height = 0.
	widen = 0.
	dock = 0.
	restore = 0.
	hatch = 0.
	popup = 0.
	charge = 0.
	space = false
	fired = false
	_clock = 0.
	# 자동 재생을 끄고 advance()에서 게임 시계의 차이만큼만 진행한다.
	_track = owner.create_tween()
	_track.pause()
	_track.tween_property(self,"dip",1.,DIP).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_track.chain().tween_property(self,"height",1.,RISE).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_track.parallel().tween_property(self,"widen",1.,RISE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_track.chain().tween_callback(_swap)
	_track.chain().tween_property(self,"dock",1.,DOCK).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_track.parallel().tween_property(self,"restore",1.,DOCK).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_track.chain().tween_property(self,"hatch",1.,OPEN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_track.parallel().tween_property(self,"popup",1.,.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_track.chain().tween_interval(AIM_HOLD)
	_track.chain().tween_property(self,"charge",1.,BUILD).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_track.chain().tween_interval(SNAP)
	_track.chain().tween_callback(_launch)

func _swap() -> void:
	space = true

func _launch() -> void:
	fired = true

## 1/60초를 누적하면 2초가 1.999999999...로 남을 수 있다.
## 경계에서만 오차를 없애고, 가변 프레임의 나머지 시간은 버리지 않는다.
static func sync_time(seconds: float) -> float:
	var tick := roundf(seconds*100.)/100.
	return tick if absf(seconds-tick)<1e-8 else seconds

func advance(seconds: float) -> void:
	# step의 시간이 정확히 소진된 경우에도 길이가 0인 뒤쪽 콜백까지 처리한다.
	var cursor := seconds+1e-8
	if fired or not _track or cursor<=_clock or seconds<=0.:
		return
	_track.custom_step(cursor-_clock)
	_clock = cursor

func stop() -> void:
	if _track:
		_track.kill()
		_track = null
