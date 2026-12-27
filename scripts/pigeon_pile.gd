extends Node3D
## 비둘기 더미 (10억 마리 엔딩). 하늘에서 회오리치며 쏟아져 한 사람을 덮고,
## 꼭대기가 열려 얼굴이 나오고, 마지막에 모두 날아 흩어진다.
## 새 한 마리의 자리는 여기서 셈하고 날갯짓과 고갯짓은 평소 새 떼와 같은 셰이더가 맡는다.

signal landed(count: int)

const Lod = preload("res://scripts/flock_lod.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
## 층마다 바닥에서의 높이와 반지름
const LAYERS := [[0.,1.58],[.21,1.54],[.42,1.45],[.63,1.33],[.84,1.17],[1.04,.98],[1.23,.77],[1.41,.54],[1.57,.29],[1.70,.0]]
const ELBOW := .27                # 한 층에서 옆 새와의 거리
const LID := 6                    # 이 층은 얼굴이 나올 때 둘레로 내려앉고, 더 위는 튀어 나간다
const FILL := 120                 # 바깥 새 사이로 보이는 안쪽 새
const CROWD := 180                # 둘레에 모여 선 새
const RAIN := 230                 # 더미 속으로 사라지는 새
const POUR := 2.35                # 첫 새부터 마지막 새까지
const FALL := 1.15
const GOLDEN := 2.39996323
const LULL := 1.05                # 첫 새가 머리에 앉고 나서 우르르 쏟아지기까지
const SHARE := [.20,.15,.12,.13,.11,.09,.11,.09]   # 여덟 종이 고루 쏟아진다
const CLOSE := 280                # 자세한 모델로 그리는 새
const LENS := Vector3(3.1,.85,6.4)    # 쏟아질 때 카메라가 선 자리 (ending_scene.gd의 _avalanche)
const BRUSH := 5.5                # 떨어지다가 카메라에 이만큼 가까이 지나가는 새는 자세한 모델로 그린다
const NOWHERE := Transform3D(Vector3(.0001,0,0),Vector3(0,.0001,0),Vector3(0,0,.0001),Vector3(0,-50,0))

enum K { PILE, CROWD, RAIN }

class Bird:
	var kind := 0
	var layer := 0
	var tier := 0
	var front := false            # 앞쪽에 내려앉는다
	var near := 0                 # 자세한 모델로 그린다
	var batch: MultiMesh
	var slot := 0
	var shade := 1.0
	var size := 1.0
	var seed := 0.0
	var home := Vector3.ZERO      # 내려앉을 자리
	var yaw := 0.0
	var tilt := 0.0
	var from := Vector3.ZERO
	var swirl := 0.0
	var due := 0.0                # 내려앉는 때
	var arc := 0.0                # 0보다 크면 회오리 대신 포물선으로 옮겨 간다
	var long := FALL
	var down := false
	var settled := 0.0            # 앉은 뒤 지난 시간
	var gone := false
	var inner := false

var quake := 0.0                  # 안에서 꿈틀대는 정도
var leaving := -1.0
var crown_at := Callable()        # 구청장 정수리의 자리를 알려 준다
var _birds: Array[Bird] = []
var _batches: Array[MultiMesh] = []   # 종마다 [뒤쪽 새, 앞쪽 새]
var _heart: MeshInstance3D        # 새 사이로 뒤가 비치지 않게 속을 채운다
var _clock := -1.0
var _crown: Bird
var _open := false
var _peak := 0.0                  # 머리 위의 첫 새가 더미 꼭대기로 떠밀려 올라간 정도

func setup(at: Vector3) -> void:
	position = at
	var rng := RandomNumberGenerator.new()
	rng.seed = 1_000_000_000
	var order := 0
	for k in LAYERS.size():
		var r: float = LAYERS[k][1]
		var n := maxi(1,int(TAU*r/ELBOW))
		for j in n:
			var a := TAU*(j+.5*(k%2)+rng.randf_range(-.16,.16))/n
			var out := Vector3(sin(a),0,cos(a))
			var b := Bird.new()
			b.kind = K.PILE
			b.layer = k
			b.home = out*r*rng.randf_range(.95,1.05)+Vector3.UP*(float(LAYERS[k][0])+rng.randf_range(-.03,.03))
			b.yaw = a+PI+rng.randf_range(-1.1,1.1) if r>0. else PI+.2
			b.tilt = .16+.04*k if r>0. else 0.
			b.due = LULL+POUR*pow(float(k)/LAYERS.size(),.8)+rng.randf_range(0.,.42)
			_deal(b,rng,out.z>-.45 or k>=LID)
			_birds.append(b)
			order += 1
	for j in FILL:
		var u := (j+.5)/FILL
		var a := GOLDEN*j
		var r := 1.30*sqrt(1.-u*u*.92)
		var b := Bird.new()
		b.kind = K.PILE
		b.home = Vector3(sin(a)*r,1.42*u,cos(a)*r)
		b.yaw = a+PI+rng.randf_range(-1.6,1.6)
		b.tilt = .3
		b.due = LULL+.15+POUR*pow(u,.8)*.9+rng.randf_range(0.,.3)
		b.inner = true
		_deal(b,rng,false)
		b.shade *= .62
		_birds.append(b)
	_crown = _birds[order-1]
	_crown.due = .0                   # 첫 새는 머리 위에 톡
	for j in CROWD:
		var a := rng.randf()*TAU
		var r := 1.85+pow(rng.randf(),1.5)*3.5
		var spot := Vector3(sin(a),0,cos(a))*r
		var world := at+spot
		if not Ground.open(world.x,world.z):
			continue
		var b := Bird.new()
		b.kind = K.CROWD
		b.home = spot+Vector3.UP*(Ground.height(world.x,world.z)-at.y)
		b.yaw = a+rng.randf_range(-.55,.55)
		b.due = LULL+rng.randf_range(.5,POUR+.5)
		_deal(b,rng,r<3.5 and spot.z>-.4)
		_birds.append(b)
	for j in RAIN:
		var b := Bird.new()
		b.kind = K.RAIN
		b.home = Vector3(rng.randf_range(-.5,.5),.4+.9*j/RAIN,rng.randf_range(-.5,.5))
		b.due = LULL+POUR*j/RAIN+rng.randf_range(0.,.3)
		_deal(b,rng,false)
		_birds.append(b)
	# 카메라 앞을 스쳐 지나는 새에게 먼저, 남는 몫은 앞쪽에 앉을 새에게 자세한 모델을 준다
	var close := 0
	for pass_by: bool in [true,false]:
		for b in _birds:
			if b.near==0 and close<CLOSE and (_brushes(b) if pass_by else b.front):
				b.near = 1
				close += 1
	var used := PackedInt32Array()
	used.resize(SHARE.size()*2)
	for b in _birds:
		b.slot = used[b.tier*2+b.near]
		used[b.tier*2+b.near] += 1
	var hat := GameState.skin_on("santa")
	var contact := Lod.contact_material(true)
	for k in used.size():
		_batches.append(_batch(Lod.bird(2-k%2,hat,contact,k/2),used[k]) if used[k]>0 else null)
	for b in _birds:
		b.batch = _batches[b.tier*2+b.near]
		b.batch.set_instance_transform(b.slot,NOWHERE)
	_heart = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.
	ball.height = 2.
	ball.radial_segments = 24
	ball.rings = 12
	_heart.mesh = ball
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color("#2c3850")
	_heart.material_override = dark
	_heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_heart)
	_heart.hide()
	hide()

func _batch(mesh: Mesh, capacity: int) -> MultiMesh:
	var node := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = capacity
	batch.custom_aabb = AABB(Vector3(-20,-2,-20),Vector3(40,34,40))
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return batch

func _deal(b: Bird, rng: RandomNumberGenerator, front: bool) -> void:
	var pick := rng.randf()
	while b.tier<SHARE.size()-1 and pick>SHARE[b.tier]:
		pick -= SHARE[b.tier]
		b.tier += 1
	if b.kind==K.PILE and not b.inner and b.layer==LAYERS.size()-1:
		b.tier = SHARE.size()-1              # 머리 위의 첫 새는 천사
	b.front = front
	b.seed = rng.randf()
	b.size = float(IncData.tiers()[b.tier].tall)*rng.randf_range(.96,1.06)
	var depth := lerpf(.72,1.04,clampf(b.home.y/1.5,0.,1.)) if b.kind==K.PILE else 1.
	b.shade = depth*rng.randf_range(.94,1.05)
	var a := rng.randf()*TAU
	b.from = Vector3(sin(a)*rng.randf_range(3.5,8.5),rng.randf_range(11.,15.5),cos(a)*rng.randf_range(2.5,6.)-2.5)
	b.swirl = rng.randf_range(1.6,3.4)
	b.long = FALL*rng.randf_range(.92,1.12)

## 쏟아지기 시작한다. 첫 새가 머리에 닿는 때가 0초.
func pour() -> void:
	_clock = -FALL
	show()

## 꼭대기의 새들이 튀어 나가 둘레에 앉는다.
func open_top() -> void:
	_open = true
	var k := 0
	for b in _birds:
		if b.inner and b.home.y>.80:       # 안쪽 새는 구청장이 솟은 만큼 내려앉는다
			_hop(b,Vector3(b.home.x,.62,b.home.z)*Vector3(1.1,1.,1.1),.1,.3)
			continue
		if b.kind!=K.PILE or b.layer<LID or b==_crown:
			continue
		if b.layer==LID:
			var out := Vector3(b.home.x,0,b.home.z).normalized()
			_hop(b,out*.66+Vector3.UP*.98,.35+.3*b.seed,.40+.15*b.seed)
			b.tilt = .25
			continue
		var a := TAU*k/18.+b.seed*.5
		var r := 2.0+1.5*b.seed
		_hop(b,Vector3(sin(a)*r,0.,cos(a)*r),1.1+b.seed*.9,.62+.3*b.seed)
		b.yaw = a+(b.seed-.5)
		b.tilt = 0.
		k += 1
	if _crown:
		_hop(_crown,_crown.home,1.5,1.05)

## 엔딩을 건너뛰었을 때도 다 내려앉고 꼭대기가 열린 모습이 되게 한다.
func finish() -> void:
	show()
	if _open:
		return
	_clock = maxf(_clock,LULL+POUR+2.)
	for b in _birds:
		b.down = true
		b.settled = 1.
		if b.kind==K.RAIN:
			b.gone = true
			b.batch.set_instance_transform(b.slot,NOWHERE)
	open_top()
	_clock += 2.

func _hop(b: Bird, to: Vector3, arc: float, seconds: float) -> void:
	b.from = _spot(b)
	b.home = to
	b.arc = arc
	b.long = seconds
	b.due = _clock+seconds
	b.down = false
	b.settled = 0.

## 모두 날아간다.
func scatter() -> void:
	leaving = 0.
	_heart.hide()
	for b in _birds:
		if b.kind!=K.RAIN:
			b.from = _spot(b)

func _spot(b: Bird) -> Vector3:
	if b==_crown and crown_at.is_valid():
		return (crown_at.call()-position).lerp(b.home,_peak)
	return b.home

func advance(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	if leaving>=0.:
		leaving += delta
		if leaving>2.6:
			hide()
			return
	var fresh := 0
	for b in _birds:
		if b.gone:
			continue
		if leaving>=0.:
			_leave(b)
		elif b.down:
			b.settled += delta
			_sit(b)
		else:
			var u := 1.-(b.due-_clock)/b.long
			if u<0.:
				continue
			if u>=1.:
				b.down = true
				fresh += 1
				if b.kind==K.RAIN:
					b.gone = true
					b.batch.set_instance_transform(b.slot,NOWHERE)
					continue
				_sit(b)
			elif b.arc>0.:
				_skip(b,u)
			else:
				_dive(b,u)
	if fresh>0:
		landed.emit(fresh)
	# 속은 바깥 층보다 조금 늦게 차오른다
	var fill := clampf((_clock-LULL-.35)/(POUR-.2),0.,1.)
	_heart.visible = fill>0. and leaving<0.
	_peak = move_toward(_peak,0. if _open else smoothstep(.45,.95,fill),delta*3.)
	if _heart.visible:
		var tall := lerpf(.10,1.56,fill) if not _open else .92
		_heart.scale = Vector3(lerpf(.6,1.16,fill),tall,lerpf(.6,1.16,fill))

func _put(b: Bird, at: Vector3, turn: Basis, size: Vector3, pose: Color, look := .5) -> void:
	b.batch.set_instance_transform(b.slot,Transform3D(turn*Basis.from_scale(size*b.size),at))
	b.batch.set_instance_custom_data(b.slot,pose)
	b.batch.set_instance_color(b.slot,Color(b.tier,b.shade,b.seed,look))

## 회오리를 그리며 떨어지는 길: [둘레 각, 중심에서의 거리, 높이]
func _fall(b: Bird, u: float) -> Vector3:
	var home := _spot(b)
	var a0 := atan2(b.from.x,b.from.z)
	var r0 := Vector2(b.from.x,b.from.z).length()
	var r1 := Vector2(home.x,home.z).length()
	var a1 := atan2(home.x,home.z)
	var far := pow(1.-u,1.4)
	return Vector3(a1+wrapf(a0-a1,-PI,PI)*far+b.swirl*far,lerpf(r1,r0,far),lerpf(b.from.y,home.y,pow(u,1.75)))

## 떨어지는 길에 카메라 앞을 스치는지
func _brushes(b: Bird) -> bool:
	for k in range(4,19):
		var way := _fall(b,k*.05)
		if Vector3(sin(way.x)*way.y,way.z,cos(way.x)*way.y).distance_squared_to(LENS)<BRUSH*BRUSH:
			return true
	return false

func _dive(b: Bird, u: float) -> void:
	var way := _fall(b,u)
	var a := way.x
	var at := Vector3(sin(a)*way.y,way.z,cos(a)*way.y)
	var nose := lerpf(.15,.95,smoothstep(.1,.6,u))*(1.-smoothstep(.86,1.,u))
	var yaw := lerp_angle(a+PI*.5,b.yaw,smoothstep(.80,1.,u))
	_put(b,at,Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-nose),Vector3.ONE*smoothstep(0.,.12,u),Color(fposmod(_clock*3.1+b.seed,1.),0.,0.,1.))

## 폴짝 날아 옆자리로 옮긴다.
func _skip(b: Bird, u: float) -> void:
	var at := b.from.lerp(_spot(b),smoothstep(0.,1.,u))+Vector3.UP*b.arc*4.*u*(1.-u)
	_put(b,at,Basis(Vector3.UP,b.yaw),Vector3.ONE,Color(fposmod(_clock*3.4+b.seed,1.),0.,0.,1.))

## 앉은 새: 쿵 하고 눌렸다 펴지고, 두리번거리다 가끔 쫀다.
func _sit(b: Bird) -> void:
	var t := b.settled
	var squash := 1.-.34*exp(-t*9.)*cos(t*26.)*float(t<.7)
	var out := Vector3(b.home.x,0,b.home.z).normalized()
	var at := _spot(b)
	var stir := quake*(.5+.5*sin(_clock*31.+b.seed*40.))*(.35+.65*clampf(b.home.y/1.4,0.,1.))
	if b.kind==K.PILE:
		at += Vector3.UP*(.010*sin(_clock*2.4+b.seed*TAU)+.10*stir)+out*.05*stir
	else:
		at.y += .045*absf(sin(_clock*9.+b.seed*TAU))*quake
	var beat := _clock*.42+b.seed*7.
	var look := .5+.30*sin(floorf(beat*1.7)*2.4+b.seed*9.)*smoothstep(0.,.22,fposmod(beat*1.7,1.))
	var peck := ToonFactory.peck_pulse(fposmod(beat*2.1,4.5)) if b.seed>.35 and b!=_crown else 0.
	var crouch := -.55*float(b.kind==K.PILE and b.layer<LAYERS.size()-2) if b!=_crown else -.35
	if b==_crown:
		look = .5+.24*sin(_clock*1.3)*float(t>1.)
	var lean := Basis(Vector3.UP.cross(out).normalized(),b.tilt) if b.tilt>0. and out.length()>.5 else Basis.IDENTITY
	_put(b,at,lean*Basis(Vector3.UP,b.yaw),Vector3(2.-squash,squash,2.-squash),Color(b.seed,crouch,peck,quake*.35*float(b.seed>.6)),clampf(look,0.,1.))

func _leave(b: Bird) -> void:
	if b.kind==K.RAIN:
		return
	var t := leaving-b.seed*.55
	if t<0.:
		_put(b,b.from,Basis(Vector3.UP,b.yaw),Vector3.ONE,Color(b.seed,0,0,0))
		return
	var out := Vector3(b.from.x,0,b.from.z).normalized() if Vector2(b.from.x,b.from.z).length()>.1 else Vector3(sin(b.seed*TAU),0,cos(b.seed*TAU))
	out = out.rotated(Vector3.UP,(b.seed-.5)*1.4)
	var at := b.from+out*(1.6*t+3.6*t*t)+Vector3.UP*(2.0*t+4.4*t*t)
	_put(b,at,Basis(Vector3.UP,atan2(-out.x,-out.z))*Basis(Vector3.RIGHT,.35),Vector3.ONE*(1.-smoothstep(1.25,1.95,t)),Color(fposmod(_clock*3.4+b.seed,1.),0,0,1))
