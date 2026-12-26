extends Node3D
## 바닥의 돈 (v5.6). 비둘기가 먹은 자리에서 톡 튀어 올라 빙글 돌고,
## 사람이 가까이 가면 챠링! 하며 빨려 온다. 고양이와 개도 여기서 하나씩 물어 간다.

signal picked(value: int, by_friend: bool, at: Vector3)

const Ground = preload("res://scripts/plaza_ground.gd")
const Money = preload("res://scripts/coin_mesh.gd")
const MOST := 90              # 이보다 많으면 가까운 것끼리 합친다
const HOVER := .21
const COMBO := .95

var player := Vector3(0,-99,0)        # 사람이 선 자리
var pocket := Vector3.ZERO            # 빨려 들어갈 곳 (카메라 아래)
var eye := Vector3.ZERO               # 카메라 자리: 코앞을 지나는 동전은 화면을 가리지 않게 줄인다
var items: Array[Dictionary] = []
var _batches := {}
var _stars: MultiMesh
var _shades: MultiMesh
var _combo := 0
var _combo_left := 0.0
var _time := 0.0

func _ready() -> void:
	for kind: String in Money.LOOK:
		_batches[kind] = _batch(Money.mesh(kind),MOST+30)
	_stars = _batch(Money.star(),MOST+30)
	var disc := QuadMesh.new()
	disc.size = Vector2(.34,.24)
	disc.orientation = PlaneMesh.FACE_Y
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(.16,.12,.2,.34)
	var blur := GradientTexture2D.new()
	blur.gradient = Gradient.new()
	blur.gradient.set_color(0,Color.WHITE)
	blur.gradient.set_color(1,Color(1,1,1,0))
	blur.fill = GradientTexture2D.FILL_RADIAL
	blur.fill_from = Vector2(.5,.5)
	blur.fill_to = Vector2(1,.5)
	blur.width = 32
	blur.height = 32
	mat.albedo_texture = blur
	disc.material = mat
	_shades = _batch(disc,MOST+30)

func _batch(mesh: Mesh, capacity: int) -> MultiMesh:
	var node := MultiMeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = capacity
	node.multimesh.visible_instance_count = 0
	node.multimesh.custom_aabb = AABB(Vector3(-40,-2,-40),Vector3(80,20,80))
	add_child(node)
	return node.multimesh

func drop(value: int, at: Vector3, delay := 0.0, gold := false, end := Vector3.INF) -> void:
	if value<=0:
		return
	if end==Vector3.INF:
		var a := randf()*TAU
		end = Ground.nearest(at+Vector3(cos(a),0,sin(a))*randf_range(.12,.42),.22)
	items.append({"value":value,"kind":"gold_bill" if gold else Money.kind_of(value),"from":Vector3(at.x,end.y+.06,at.z),
		"end":end,"p":at,"t":-delay,"seed":randf(),"state":"pop","claim":"","count":1})

## 그 자리에서 가장 가까운 동전까지의 거리
func gap(p: Vector3) -> float:
	var least := INF
	for c in items:
		least = minf(least,Vector2(c.end.x-p.x,c.end.z-p.z).length())
	return least

## 뒤져서 나온 돈: 이미 지갑에 들어갔고, 보이는 동전만 툭 튀어나와 손으로 들어온다.
func gift(value: int, at: Vector3) -> void:
	var n := clampi(value/150,1,3)
	for i in n:
		items.append({"value":value/n,"kind":Money.kind_of(value/n),"from":at,"end":at,"p":at,"t":-.07*i,"seed":randf(),
			"state":"gift","claim":"뒤지기","count":0})

## 저장할 때 바닥에 있던 돈을 다시 뿌린다.
func restore(value: int, around: Vector3) -> void:
	clear()
	var pile := GameState.split_coins(value,8)
	for i in pile.size():
		var a := i*2.4
		drop(pile[i],Ground.nearest(around+Vector3(cos(a),0,sin(a)-.6)*(1.4+.35*i)),.3+.08*i)

func clear() -> void:
	items.clear()

## 가장 오래 놓여 있던 것을 가장 가까운 동전에 합친다.
func _merge() -> void:
	for i in items.size():
		var c := items[i]
		if c.state!="rest" or c.claim!="":
			continue
		var best := -1
		var most := INF
		for j in items.size():
			if j!=i and items[j].state=="rest" and items[j].kind!="gold_bill":
				var d: float = c.end.distance_squared_to(items[j].end)
				if d<most:
					most = d
					best = j
		if best>=0:
			items[best].value += c.value
			items[best].count += c.count
			items[best].kind = Money.kind_of(items[best].value)
			items.remove_at(i)
		return

## 고양이나 개가 집으러 갈 동전. 다른 동료가 맡은 것은 건너뛴다.
func pick_for(who: String, from: Vector3) -> Dictionary:
	var best := {}
	var most := INF
	for c in items:
		if c.state=="rest" and c.claim in ["",who]:
			var d: float = c.end.distance_squared_to(from)
			if d<most:
				most = d
				best = c
	if not best.is_empty():
		best.claim = who
	return best

func take(c: Dictionary, by_friend: bool) -> void:
	var at := items.find(c)
	if at<0:
		return
	items.remove_at(at)
	_ring(by_friend)
	GameState.collect(c.value,not by_friend)
	picked.emit(c.value,by_friend,c.p)

## 카메라에 가까울수록 작게 그려, 화면에서 보이는 크기가 더 커지지 않게 한다.
func slim(p: Vector3) -> float:
	return clampf(p.distance_to(eye)/1.6,.1,1.)

func _ring(by_friend: bool) -> void:
	_combo = _combo+1 if _combo_left>0. else 1
	_combo_left = COMBO
	if not by_friend:
		Sfx.play_coin(_combo)

func _process(delta: float) -> void:
	if GameState.paused or GameState.title_active:
		return
	_time += delta
	_combo_left -= delta
	for k in clampi(items.size()-MOST,0,6):
		_merge()
	var reach := GameState.pick_radius()
	var used := {}
	for kind: String in _batches:
		used[kind] = 0
	var stars := 0
	var shades := 0
	for i in range(items.size()-1,-1,-1):
		var c := items[i]
		c.t += delta
		var t: float = c.t
		if t<0.:
			continue
		var end: Vector3 = c.end
		var p := end
		var size := 1.
		var spin: float = t*2.6+c.seed*TAU
		match c.state:
			"pop":
				# 위로 톡, 두 번 통통, 그리고 살짝 떠서 돈다.
				if t-delta<=0.:
					Sfx.play_coin_drop()
				var u := clampf(t/.5,0.,1.)
				p = c.from.lerp(end,smoothstep(0.,1.,u))
				if t<.5:
					p.y += 3.7*u*(1.-u)
				elif t<.76:
					var b := (t-.5)/.26
					p.y += 1.1*b*(1.-b)
				p.y = maxf(p.y,end.y)+HOVER*smoothstep(.62,1.,t)+.07*(1.-smoothstep(.62,1.,t))
				size = smoothstep(0.,.12,t)
				spin = t*13.+c.seed*TAU
				if t>=1.:
					c.state = "rest"
					c.t = 0.
			"rest":
				p.y += HOVER+.03*sin(t*2.4+c.seed*6.)
			"gift":
				var u := clampf(t/.52,0.,1.)
				var hop := clampf(eye.y-.35-end.y,.2,1.1)      # 눈앞까지 솟지 않는다
				p = end+Vector3(.25*sin(c.seed*TAU),hop,.25*cos(c.seed*TAU))*sin(PI*.5*minf(1.,u*1.7))
				p = p.lerp(pocket,smoothstep(.45,1.,u))
				size = smoothstep(0.,.15,u)*(1.-.4*smoothstep(.6,1.,u))
				spin = t*16.
				if u>=1.:
					items.remove_at(i)
					_ring(false)
					continue
			"pull":
				var u := clampf(t/c.pull,0.,1.)
				p = (c.from as Vector3).lerp(pocket,u*u)
				p.y += .5*u*(1.-u)
				size = 1.-.45*u*u
				spin = t*22.
				if u>=1.:
					c.p = p
					take(c,false)
					continue
		c.p = p
		if c.state in ["pop","rest"] and t>.34:
			var near := Vector2(p.x-player.x,p.z-player.z).length()
			if near<reach and absf(end.y-player.y)<2.2:
				c.state = "pull"
				c.from = p
				c.t = 0.
				c.pull = .2+.034*near        # 멀리서 오는 동전은 날아오는 것이 보이게
		if c.state in ["pull","gift"]:
			size *= slim(p)
		var batch: MultiMesh = _batches[c.kind]
		var at: int = used[c.kind]
		if at<batch.instance_count:
			batch.set_instance_transform(at,Transform3D(Basis(Vector3.UP,spin).scaled(Vector3.ONE*size*1.25),p))
			used[c.kind] = at+1
		if c.state in ["pull","gift"] or shades>=_shades.instance_count:
			continue
		_shades.set_instance_transform(shades,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*clampf(1.3-(p.y-end.y),.35,1.)),end+Vector3.UP*.012))
		shades += 1
		var blink := fposmod(_time*.62+c.seed*7.,1.)
		if blink<.24 and stars<_stars.instance_count:
			var s := sin(PI*blink/.24)
			_stars.set_instance_transform(stars,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s*(1.25 if c.kind!="gold_bill" else 2.)),
				p+Vector3(.1*cos(c.seed*30.),.14,.1*sin(c.seed*30.))))
			stars += 1
	for kind: String in _batches:
		_batches[kind].visible_instance_count = used[kind]
	_stars.visible_instance_count = stars
	_shades.visible_instance_count = shades
