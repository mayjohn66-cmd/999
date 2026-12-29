extends Node3D
## 꾹 눌러 와르르 (v6.4): 왼쪽 단추를 누르고 있는 동안 품에 쌓이는 먹이 더미. 카메라에 붙어 있다.
## 도구가 한 번에 쓰는 만큼을 넘는 먹이가 가방에서 하나씩 톡톡 튀어 올라 쌓이고, 놓으면 모두 와르르 날아간다.
## 몇 개를 모았는지는 GameState.charged()가 정한다. 여기서는 보이는 것만 만든다.

const Ground = preload("res://scripts/plaza_ground.gd")
const MOST := 14                  # 다섯 단계를 다 배우면 열네 개까지 더 모은다
const BIG := .165                 # 쌓인 먹이의 크기(m)
const FLY := .24                  # 날아갈 때의 크기
const HOP := .20                  # 튀어 올라 자리를 잡는 시간
const WIDE := .118
const TALL := .082
## 도구마다 더미가 놓이는 자리(카메라에서 본 자리)와 떨어지는 넓이(m)
const PLACE := {
	"": [Vector3(-.10,-.485,-.93),1.5], "tool_02_basket": [Vector3(.13,-.40,-1.06),1.9], "tool_03_slingshot": [Vector3(.14,-.49,-.95),1.0],
	"tool_04_racket": [Vector3(-.10,-.49,-.95),1.8], "tool_05_blower": [Vector3(-.16,-.49,-.95),1.4], "tool_06_bazooka": [Vector3(-.12,-.49,-.95),1.5],
	"tool_07_drone": [Vector3(0,-.42,-1.10),2.1],
}

var swarm: SwarmSim
var fx: Node3D
var shaken: Callable              # 화면을 흔드는 곳에 알린다
var tool := ""
var hidden := false
var sway := Vector3.ZERO          # 손과 함께 흔들리는 만큼
var palm := Vector3.ZERO          # 맨손: 손바닥이 있는 자리 (카메라에서 본 자리)
var carry := 0.                   # 맨손: 빵을 다 뜯고 나면 더미를 손바닥에 탑처럼 옮겨 얹는다 (0 아래쪽 ~ 1 손바닥)
var _loaves: Array[MeshInstance3D] = []
var _home: Array[Vector3] = []
var _tower: Array[Vector3] = []
var _born: Array[float] = []
var _n := 0
var _food := ""
var _size := 1.
var _bread := false
var _scales: Array[float] = []
var _clock := 0.
var _strain := 0.                 # 모은 정도 (0 ~ 1). 무거워질수록 부들부들 떤다
var _bump := 0.
var _falls: Array[Dictionary] = []       # 던지지 않고 도로 가방으로 떨어지는 것

func _init() -> void:
	name = "ChargePile"
	# 아래 줄부터 가운데에서 바깥으로 쌓는다.
	for row in [5,4,3,2]:
		var y := int(row)
		var spots := range(y)
		spots.sort_custom(func(a: int, b: int) -> bool: return absf(a-(y-1)*.5+.1)<absf(b-(y-1)*.5+.1))
		for k: int in spots:
			_home.append(Vector3((k-(y-1)*.5)*WIDE,(5-y)*TALL-.012*absf(k-(y-1)*.5),.026*((k+y)%2)))
	var floor := 0
	for row in [3,3,3,2,2,1]:
		for k in int(row):
			_tower.append(Vector3((k-(row-1)*.5)*.094+.014*sin(floor*2.1),floor*.068,.030*((k+floor)%2)-.015))
		floor += 1

func _ready() -> void:
	for i in MOST:
		var loaf := MeshInstance3D.new()
		loaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		loaf.visible = false
		add_child(loaf)
		_loaves.append(loaf)
		_born.append(0.)

## 지금까지 더 모은 수. 늘면 하나씩 튀어 오르고, 0이 되면 남은 것은 도로 가방으로 떨어진다.
func hold(n: int, part: float, food: String) -> void:
	n = clampi(n,0,MOST)
	_strain = part if n>0 else 0.
	if n>0 and food!=_food:
		_food = food
		_bread = SwarmSim.PrepBait.BREADS.has(food)
		_scales.clear()
		for i in MOST:
			if _bread:
				_scales.append(SwarmSim.PrepBait.apply_crumb(_loaves[i],food,i))
			else:
				SwarmSim.dress_thrown(_loaves[i],food)
		if not _bread:
			_size = SwarmSim.thrown_scale(_loaves[0].mesh.get_aabb(),BIG)
	while _n<n:
		_born[_n] = _clock
		_n += 1
		_bump = 1.
		Sfx.cue("phone_tab_tap",-19.,.9+.06*_n,45)
	while _n>n:
		_n -= 1
		_falls.append({"at":_loaves[_n].position,"turn":_loaves[_n].basis,"v":Vector3(randf_range(-.4,.4),randf_range(.1,.7),.1),"t":0.,"loaf":_n})

## 와르르: 쌓인 먹이가 모두 at 둘레로 날아간다. 셈은 함께 던지는 첫 먹이가 한다.
func fling(ctx: Dictionary, at: Vector3, wait := 0.) -> void:
	if _n==0:
		return
	var n := _n
	var wide: float = PLACE[tool][1]
	var far := at-global_position
	far.y = 0.
	var shots: Array[Dictionary] = []
	for i in n:
		var a := i*2.4+.9
		var to := Ground.nearest(at+Vector3(cos(a),0,sin(a))*wide*sqrt((i+.6)/MOST),.12)+Vector3.UP*.045
		var shot := {"from":_loaves[i].global_position,"to":to,"delay":wait+.012*i,"dur":.42+.028*far.length()+randf_range(-.03,.05),
			"arc":.75+.05*far.length()+randf_range(-.15,.35),"big":FLY,"cosmetic":true}
		if _bread:
			shot.erase("big")
			shot.crumb = true
			shot.kind = i%3
			shot.crumb_scale = _scales[i]
		if i==0:
			shot.boom = _thump.bind(n)
		shots.append(shot)
	var around: Array[Vector3] = [at]
	swarm.spray(ctx,shots,around)
	var way := far.normalized()
	for i in 6+n:
		swarm.sprinkle(global_transform*(_spot()+Vector3(randf_range(-.28,.28),randf_range(0,.25),0)),
			(way*randf_range(1.6,4.4)+Vector3.UP*randf_range(.8,2.6)+Vector3(randf_range(-1,1),0,randf_range(-1,1))*.9),
			Color("#ffd98a") if i%2 else Color("#e9a63c"),randf_range(.35,.6),randf_range(.7,1.2))
	if shaken.is_valid():
		shaken.call(.06+.012*n)
	_n = 0
	for loaf in _loaves:
		loaf.hide()

## 쏟아진 먹이가 바닥에 와르르 떨어지는 순간
func _thump(at: Vector3, n: int) -> void:
	fx.ring(at,1.2+.13*n,.46,Color("#fff1c9"))
	fx.puffs(at+Vector3.UP*.1,4+n/2)
	fx.stars(at+Vector3.UP*.25,3+n/3,Color("#ffe16a"),1.8)
	if shaken.is_valid():
		shaken.call(.05+.011*n)

## 아무 일 없던 것처럼 치운다.
func clear() -> void:
	_n = 0
	carry = 0.
	_strain = 0.
	_falls.clear()
	_bump = 0.
	for loaf in _loaves:
		loaf.hide()

func _spot() -> Vector3:
	return PLACE.get(tool,PLACE[""])[0]

# 손목을 계산한 프레임에 다시 맞춘다. 투척 시에는 첫 조각이 실제로 떠난 시각을 사용한다.
func attach_to_hand(at: Vector3, amount: float) -> void:
	palm = at
	carry = amount
	if _n>0 and tool=="":
		_stack()

func advance(delta: float) -> void:
	_clock += delta
	_bump = maxf(0.,_bump-delta*6.)
	if _n==0 and _falls.is_empty():
		return
	position = sway
	_stack()
	_fall(delta)

func _stack() -> void:
	var base := _spot()
	var shiver := .002*smoothstep(.35,1.,_strain)
	for i in _n:
		var loaf := _loaves[i]
		var t := _clock-_born[i]
		var u := clampf(t/HOP,0.,1.)
		var up := u-1.
		var rise := 1.+2.4*up*up*up+1.4*up*up                  # 조금 넘어갔다가 제자리로
		var home: Vector3 = base+_home[i]
		var tall := _home[i].y
		var stack := _tower[i]
		if _bread:
			# 뜯은 조각을 손바닥 중심부터 바깥으로, 일곱 조각마다 한 층씩 모은다.
			var angle := (i%7)*TAU/6.+floorf(i/7.)*.52
			var radius := .0 if i%7==0 else .031
			stack = Vector3(cos(angle)*radius,-.042+.024*floorf(i/7.),sin(angle)*radius)
			home = base+Vector3(_home[i].x*.38,.06+_home[i].y*.47,_home[i].z)
			tall = stack.y
		if tool=="" and carry>0.:
			var c := carry if _bread else smoothstep(0.,1.,clampf(carry*1.6-.6*i/MOST,0.,1.))
			home = home.lerp(palm-sway+stack,c)+Vector3.UP*.10*sin(PI*c)
			tall = lerpf(tall,stack.y*1.3,c)
		home.y += -.013*sin(PI*_bump)*(1.+tall*4.)
		var phase := _clock*24.-tall*3.
		home += Vector3(sin(phase),.7*sin(phase*1.3),0)*shiver*(1.+tall*4.)
		home.x += .012*sin(_clock*3.1)*tall*4.*_strain         # 높이 쌓일수록 기우뚱
		loaf.position = Vector3(home.x+.10*(1.-u)*signf(_home[i].x+.01),home.y-.42*(1.-rise),home.z+.05*(1.-u))
		_turn(loaf,i,(1.-u)*4.)
		loaf.visible = not hidden

func _fall(delta: float) -> void:
	for k in range(_falls.size()-1,-1,-1):
		var fall := _falls[k]
		fall.t += delta
		var loaf := _loaves[fall.loaf]
		if int(fall.loaf)<_n or fall.t>.35:                    # 그사이 새로 쌓였거나 다 떨어졌다
			if int(fall.loaf)>=_n:
				loaf.hide()
			_falls.remove_at(k)
			continue
		fall.v.y -= 6.5*delta
		fall.at += fall.v*delta
		var u := clampf(fall.t/.35,0.,1.)
		var tumble := Basis(Vector3.RIGHT,u*.83)*Basis(Vector3.BACK,sin(float(fall.loaf)*2.4+.7)*u)
		var prior: Basis = fall.turn
		var mid := loaf.mesh.get_aabb().get_center()
		loaf.basis = tumble*prior
		loaf.position = fall.at+prior*mid-loaf.basis*mid+Vector3(0,-.38,.12)*u*u
		loaf.visible = not hidden

func _turn(loaf: MeshInstance3D, i: int, spin: float) -> void:
	var basis := Basis.from_euler(Vector3(.30+.16*sin(i*2.),i*1.9,.22*cos(i*3.)+spin)).scaled(Vector3.ONE*_size)
	if _bread:
		basis = Basis.from_euler(Vector3(.6*i,i*1.9,.33*i+spin)).scaled(Vector3.ONE*_scales[i])
	loaf.basis = basis
	loaf.position -= basis*loaf.mesh.get_aabb().get_center()
