extends RefCounted
## 한 번의 바게트 착탄. 빵가루 벽과 소품이 같은 시계와 반경을 쓰고, 충돌체는 옮기지 않는다.

const TRAVEL := 1.35
const START := 1.2
const EASE := 2.2
const GRAVITY := 12.8
const REBOUND := .26              # 첫 착지 속도의 일부만 돌려준다
const BEND_TIME := 1.02
const MAX_BEND := 14.
# 가장 가까운 곳에서 들리는 높이(m). 화단과 정류장, 주차된 차는 작게 반응한다.
const LIFT := {
	"trash_bin":.53, "bench":.39, "mailbox":.36, "nopigeon_sign":.42,
	"vending":.22, "car_compact":.19, "bus_stop":.12, "bus_sign":.24,
	"lamppost":.18, "bush_cluster":.14, "fountain":.075,
}

class Response:
	var id: String
	var index: int
	var mount: Node3D
	var at: Vector3
	var axis: Vector3
	var start: float
	var strength: float
	var height: float
	var flight: float
	var started := false
	var landed := false

var center: Vector3
var reach: float
var _props: Node3D
var _fx: Node3D
var _flock: Node3D
var _responses: Array[Response] = []

func radius(progress: float) -> float:
	return lerpf(START,reach,1.-pow(1.-progress,EASE))

# 소품, 나무, 카메라의 반동이 모두 같은 파면에서 시작된다.
func arrival(distance: float) -> float:
	var fraction := clampf((distance-START)/(reach-START),0.,1.)
	return TRAVEL*(1.-pow(1.-fraction,1./EASE))

func sweep(props: Node3D, fx: Node3D, flock: Node3D) -> void:
	_props = props
	_fx = fx
	_flock = flock
	props.add_to_wave(self)

func add_prop(id: String, index: int, at: Vector3) -> void:
	if id in LIFT or id=="tree_round":
		_add(at,LIFT.get(id,0.),id,index,null)

## 입간판과 자동 살포기는 별도의 받침만 움직여 기존 애니메이션을 유지한다.
func lift(mount: Node3D, height: float) -> void:
	if is_instance_valid(mount) and mount.is_inside_tree():
		_add(mount.global_position,height,"",-1,mount)

func _add(at: Vector3, height: float, id: String, index: int, mount: Node3D) -> void:
	var offset := at-center
	if absf(offset.y)>2.:          # 옥상 화단
		return
	offset.y = 0.
	var distance := offset.length()
	if distance>=reach:
		return
	var s := Response.new()
	s.at = at
	s.id = id
	s.index = index
	s.mount = mount
	s.axis = Vector3.UP.cross(offset).normalized() if distance>.001 else Vector3.RIGHT
	# radius의 역함수로 도달 시각을 미리 구한다. 한 프레임에 여러 물체를 지나도 순서를 유지한다.
	var fraction := clampf((distance-START)/(reach-START),0.,1.)
	s.start = arrival(distance)
	s.strength = (1.-.65*fraction)*(1.-smoothstep(.78,1.,fraction))
	s.height = height*s.strength
	s.flight = sqrt(8.*s.height/GRAVITY)
	_responses.append(s)

func _arrive(s: Response) -> void:
	match s.id:
		"tree_round":
			var out := s.axis.cross(Vector3.UP)
			var wind := (out*6.4+Vector3.UP*1.7)*s.strength
			_fx.shower(s.at+Vector3.UP*2.1+out*.36*s.strength,ceili(8.*s.strength),Color("#8abb37"),wind)
			_flock.shoo(s.at+Vector3.UP*3.7,.85)
		"lamppost": _flock.shoo(s.at+Vector3.UP*3.6,.55)
		"nopigeon_sign": _flock.shoo(s.at+Vector3.UP*1.452,.4)
		"fountain": _fx.splash(s.at+Vector3.UP*.5,ceili(14.*s.strength))

func _pose(s: Response, height: float, angle := 0.) -> void:
	if s.id=="":
		if is_instance_valid(s.mount) and s.mount.is_inside_tree():
			s.mount.position.y = height/maxf(.01,s.mount.get_parent_node_3d().global_basis.y.length())
	elif is_instance_valid(_props):
		_props.wave_pose(s.id,s.index,Basis(s.axis,angle),height)

func advance(age: float) -> void:
	for i in range(_responses.size()-1,-1,-1):
		var s := _responses[i]
		var t := age-s.start
		if t<0.:
			continue
		if not s.started:
			s.started = true
			_arrive(s)
		if s.id=="tree_round" and t<BEND_TIME:
			# 빠르게 밀렸다가 한 번 반대편으로 넘어가고, 잔떨림이 가라앉는다.
			var bend := smoothstep(0.,.155,t)-1.20*smoothstep(.155,.56,t)
			bend += .24*smoothstep(.56,.81,t)-.04*smoothstep(.81,BEND_TIME,t)
			_pose(s,0.,deg_to_rad(MAX_BEND)*s.strength*bend)
		elif t<s.flight:
			var height := .5*GRAVITY*t*(s.flight-t)
			# 가벼운 쪽부터 들린 뒤, 발이 닿기 전에 수평을 되찾는다.
			var roll := .21*height*(1.-t/s.flight) if s.height>.20 else 0.
			_pose(s,height,roll)
		else:
			if not s.landed and s.height>.23:
				_fx.puffs(s.at+Vector3.UP*.05,2)
				s.landed = true
			var bounce := t-s.flight
			if bounce<s.flight*REBOUND:
				_pose(s,.5*GRAVITY*bounce*(s.flight*REBOUND-bounce))
			else:
				_pose(s,0.)
				_responses.remove_at(i)

func clear() -> void:
	for s in _responses:
		if s.started:
			_pose(s,0.)
	_responses.clear()
