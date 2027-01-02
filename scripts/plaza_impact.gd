extends RefCounted
## 한 번의 바게트 착탄. 빵가루 벽과 소품이 같은 시계와 반경을 쓰고, 충돌체는 옮기지 않는다.

signal released(source: int)

const TRAVEL := 1.35
const START := 1.2
const EASE := 2.2
const GRAVITY := 12.8
const ANIMAL_GRAVITY := 20.
const REBOUND := .26              # 첫 착지 속도의 일부만 돌려준다
const BEND_TIME := 1.02
const MAX_BEND := 14.
## 낮게 휩쓸렸다가 날갯짓으로 버티는 동료. 발자리는 기존 행동이 그대로 사용한다.
const GLIDE := ["crow","magpie","bushtit","chicken","mallard_duck","white_duck","parrot"]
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
	var glide := false

var center: Vector3
var reach: float
var impulse := 1.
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

## 작은 동물일수록 더 높이 뜬다. 이미 날고 있는 새는 비행을 이어 간다.
func toss(actor: Node3D) -> void:
	if not is_instance_valid(actor) or not actor.is_visible_in_tree() or actor.flying():
		return
	var mass := smoothstep(.17,.64,actor.girth)
	var height := lerpf(3.30,1.88,mass)*impulse
	if actor.position.y>center.y+1.2:
		height *= .58
	_add(actor.global_position,height,"animal",-1,actor)

func _add(at: Vector3, height: float, id: String, index: int, mount: Node3D) -> void:
	var offset := at-center
	if absf(offset.y)>(4.4 if id=="animal" else 2.):          # 옥상 화단
		return
	offset.y = 0.
	var distance := offset.length()
	if distance>=reach:
		return
	var s := Response.new()
	if id=="animal" and mount.who in GLIDE:
		s.glide = true
		height *= .27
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
	s.flight = sqrt(8.*s.height/(ANIMAL_GRAVITY if id=="animal" else GRAVITY))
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
	if s.id=="animal":
		if is_instance_valid(s.mount):
			s.mount.ground_wave(get_instance_id())
	elif s.id=="":
		if is_instance_valid(s.mount) and s.mount.is_inside_tree():
			s.mount.position.y = height/maxf(.01,s.mount.get_parent_node_3d().global_basis.y.length())
	elif is_instance_valid(_props):
		_props.wave_pose(s.id,s.index,Basis(s.axis,angle),height)

## 한 마리는 한 번에 한 파도만 탄다. 착지 후 낮은 반동까지 같은 시계로 처리한다.
func _tossing(s: Response, t: float) -> bool:
	var actor := s.mount
	if not is_instance_valid(actor) or not actor.is_inside_tree():
		return false
	if not s.started:
		if actor.launch_id!=0 or actor.flying() or s.height<.04:
			return false
		s.started = true
		actor.launch_id = get_instance_id()
		actor.launch_span = s.flight
	var bounce := t-s.flight
	if not s.landed and bounce>=0.:
		s.landed = true
		if s.height>.7 and not actor.flying() and actor.position.y<center.y+.7:
			_fx.puffs(actor.global_position+Vector3.UP*.035,2)
	var duration := s.flight*.19
	if bounce>=duration:
		actor.ground_wave(get_instance_id())
		return false
	var height := .5*ANIMAL_GRAVITY*(t*(s.flight-t) if bounce<0. else bounce*(duration-bounce))
	# 도중에 휘파람을 불어 날아가기 시작하면 실제 고도만큼만 반동을 덜어 낸다.
	if actor.flying():
		height = maxf(0.,height-maxf(0.,actor.global_position.y-s.at.y))
	actor.ride_wave(s.axis.cross(Vector3.UP),t,height,s.strength,s.glide)
	return true

func advance(age: float) -> void:
	for i in range(_responses.size()-1,-1,-1):
		var s := _responses[i]
		var t := age-s.start
		if t<0.:
			continue
		if s.id=="animal":
			if not _tossing(s,t):
				_responses.remove_at(i)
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
	released.emit(get_instance_id())
	for s in _responses:
		if s.started:
			_pose(s,0.)
	_responses.clear()
