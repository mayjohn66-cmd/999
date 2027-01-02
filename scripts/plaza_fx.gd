extends Node3D
## 광장의 작은 효과들: 휘파람 음표와 소리 고리, 하트, 나뭇잎, 반짝임, 먼지, 느낌표.
## 그림 하나로 모아 그려서 많이 나와도 화면 그리기 두 번이면 된다.

enum {NOTE, NOTES, HEART, LEAF, STAR, PUFF, BANG, FEATHER}
const MOST := 320
const RINGS := 12
const PRICES := 6                 # 한꺼번에 뜨는 "+₩" 글씨
const RING_COLORS := ["#ff7f9e","#ffb35c","#ffdf52","#5fd6a0","#4fb4ff","#a58bff"]
const NOTE_COLORS := ["#ffd23f","#ff8fa3","#7ee0c0","#8fc7ff","#ffffff"]

var _items: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _sprites: MultiMesh
var _circles: MultiMesh
var _prices: Array[Label3D] = []
var _next_price := 0

func _ready() -> void:
	var quad := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/fx_sprite.gdshader")
	mat.set_shader_parameter("sheet",preload("res://assets/ui/fx_sheet.png"))
	mat.render_priority = 3
	quad.material = mat
	_sprites = _batch(quad,MOST)
	var disc := QuadMesh.new()
	disc.size = Vector2(2,2)
	disc.orientation = PlaneMesh.FACE_Y
	var ring := ShaderMaterial.new()
	ring.shader = preload("res://scripts/fx_ring.gdshader")
	ring.render_priority = 2
	disc.material = ring
	_circles = _batch(disc,RINGS)
	for i in PRICES:
		var words := Label3D.new()
		words.font = preload("res://assets/fonts/BlackHanSans-Regular.ttf")
		words.font_size = 56
		words.outline_size = 18
		words.modulate = Color("#ffe16a")
		words.outline_modulate = Color("#1a1a20")
		words.pixel_size = .0042
		words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		words.render_priority = 4
		words.outline_render_priority = 3
		words.hide()
		add_child(words)
		_prices.append(words)

func _batch(mesh: Mesh, capacity: int) -> MultiMesh:
	var node := MultiMeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.use_custom_data = true
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = capacity
	node.multimesh.visible_instance_count = 0
	node.multimesh.custom_aabb = AABB(Vector3(-60,-5,-60),Vector3(120,60,120))
	add_child(node)
	return node.multimesh

## 하나를 띄운다. more: delay 늦게, drag 느려짐, fall 떨어짐(m/s²), spin 도는 빠르기, sway 좌우로 흔들림
func spawn(cell: int, at: Vector3, move: Vector3, life: float, size: float, color := Color.WHITE, more := {}) -> void:
	if _items.size()>=MOST-20:
		return
	var item := {"cell":cell,"at":at,"move":move,"life":life,"size":size,"color":color,"t":0.,
		"drag":0.,"fall":0.,"spin":0.,"sway":0.,"turn":randf_range(-.25,.25),"seed":randf()*TAU}
	item.merge(more,true)
	item.t = -float(more.get("delay",0.))
	_items.append(item)

func ring(at: Vector3, reach: float, seconds: float, color: Color, delay := 0.) -> void:
	if _rings.size()<RINGS:
		_rings.append({"at":at,"reach":reach,"life":seconds,"color":color,"t":-delay})

## 휘이이익~ ♪ : 입 앞에서 음표가 흩어지고, 발밑에서 무지갯빛 소리 고리가 들리는 데까지(reach) 차례로 퍼진다.
func whistle(eye: Vector3, forward: Vector3, feet: Vector3, reach: float) -> void:
	var flat := Vector3(forward.x,0,forward.z).normalized()
	var right := flat.cross(Vector3.UP)
	for i in 8:
		var a := (i/7.-.5)*1.9+randf_range(-.12,.12)
		var dir := flat.rotated(Vector3.UP,-a)
		spawn(NOTE if i%2 else NOTES,eye+flat*.95+right*a*.38+Vector3.DOWN*.30,dir*randf_range(1.9,3.4)+Vector3.UP*randf_range(.5,1.3),
			randf_range(1.1,1.6),randf_range(.17,.25),Color(NOTE_COLORS[i%NOTE_COLORS.size()]),{"delay":i*.055,"drag":.9,"sway":.35})
	reach = minf(reach,46.)
	var seconds := 1.2*pow(reach/13.,.45)
	for i in RING_COLORS.size():
		ring(feet+Vector3.UP*(.05+.004*i),reach*1.15,seconds,Color(RING_COLORS[i]),i*.09)

## tall: 하트를 피우는 동물의 키(m). 작은 동물에게서는 작은 하트가 난다.
func hearts(at: Vector3, count := 6, tall := 1.) -> void:
	var big := clampf(.4+tall,.6,1.)
	for i in count:
		spawn(HEART,at+Vector3(randf_range(-.22,.22),randf_range(0,.15),randf_range(-.22,.22))*big,
			Vector3(randf_range(-.35,.35),randf_range(.7,1.25),randf_range(-.35,.35))*big,randf_range(.9,1.35),randf_range(.13,.21)*big,
			Color("#ff5a76") if i%3 else Color("#ffa0b4"),{"delay":i*.07,"drag":.8,"sway":.25})

## 분수대에서 물이 참방 튄다
func splash(at: Vector3, count := 8) -> void:
	for i in count:
		var a := TAU*i/count+randf_range(-.3,.3)
		spawn(PUFF,at,Vector3(cos(a)*.9,randf_range(1.6,2.8),sin(a)*.9),randf_range(.45,.65),randf_range(.07,.13),Color("#d4f3fb") if i%2 else Color.WHITE,{"fall":7.5,"drag":.6})

## 동물이 찾아낸 돈이 그 자리에 잠깐 뜬다.
func price(at: Vector3, value: int) -> void:
	var words := _prices[_next_price]
	_next_price = (_next_price+1)%PRICES
	words.text = "+"+(IncData.fmt_won(value) if value<10_000_000 else IncData.fmt_won_short(value))
	words.position = at
	words.set_meta("t",0.)
	words.show()

func leaves(at: Vector3, count := 9, color := Color("#7cc242")) -> void:
	for i in count:
		spawn(LEAF,at+Vector3(randf_range(-.5,.5),randf_range(0,.4),randf_range(-.5,.5)),
			Vector3(randf_range(-1.5,1.5),randf_range(1.2,2.8),randf_range(-1.5,1.5)),randf_range(.8,1.3),randf_range(.12,.2),
			color.lightened(randf_range(0,.25)),{"fall":4.6,"drag":1.4,"spin":randf_range(-6,6)})

## 흔든 나무에서 잎이 팔랑팔랑 떨어진다
func shower(at: Vector3, count := 16, color := Color("#7cc242"), wind := Vector3.ZERO) -> void:
	for i in count:
		var a := TAU*i/count+randf_range(-.3,.3)
		var far := randf_range(.5,1.5)
		var offset := Vector3(cos(a)*far,randf_range(-.5,.5),sin(a)*far)
		var drift := Vector3(cos(a)*.4,randf_range(-.2,.6),sin(a)*.4)
		spawn(LEAF,at+offset,drift+wind*(.55+far*.48),
			randf_range(1.3,2.1),randf_range(.12,.20),color.lightened(randf_range(0,.28)),
			{"delay":randf_range(0.,.28),"fall":1.9,"drag":1.5,"spin":randf_range(-5,5),"sway":.9})

func feathers(at: Vector3, count := 6) -> void:
	for i in count:
		spawn(FEATHER,at+Vector3(randf_range(-.4,.4),randf_range(0,.4),randf_range(-.4,.4)),
			Vector3(randf_range(-1.2,1.2),randf_range(1.,2.4),randf_range(-1.2,1.2)),randf_range(1.2,2.1),randf_range(.14,.22),
			Color("#cdd6e4") if i%2 else Color.WHITE,{"fall":1.7,"drag":1.9,"spin":randf_range(-2.4,2.4),"sway":.6})

func puffs(at: Vector3, count := 5, color := Color("#efe6d4")) -> void:
	for i in count:
		var a := TAU*i/count+randf_range(-.4,.4)
		spawn(PUFF,at,Vector3(cos(a)*1.3,randf_range(.3,.8),sin(a)*1.3),randf_range(.4,.65),randf_range(.25,.42),color,{"drag":3.})

func stars(at: Vector3, count := 6, color := Color("#ffe16a"), spread := 1.6) -> void:
	for i in count:
		var a := TAU*i/count+randf_range(-.3,.3)
		spawn(STAR,at,Vector3(cos(a)*spread,randf_range(.6,2.),sin(a)*spread),randf_range(.45,.75),randf_range(.13,.24),color,{"drag":3.2,"spin":2.})

func bang(at: Vector3) -> void:
	spawn(BANG,at,Vector3(0,.35,0),.75,.34,Color("#ffd23f"),{"drag":2.,"turn":0.})

## 모두 치운다. 저녁에는 광장이 멈춰 새로 그리지 않으므로, 그려 둔 것까지 여기서 지운다.
func clear() -> void:
	_items.clear()
	_rings.clear()
	for words in _prices:
		words.hide()
	if _sprites:
		_sprites.visible_instance_count = 0
		_circles.visible_instance_count = 0

func _process(delta: float) -> void:
	if GameState.paused:
		return
	var used := 0
	for i in range(_items.size()-1,-1,-1):
		var c := _items[i]
		c.t += delta
		if c.t<0.:
			continue
		var u: float = c.t/c.life
		if u>=1.:
			_items.remove_at(i)
			continue
		c.move *= exp(-delta*float(c.drag))
		c.move.y -= float(c.fall)*delta
		c.at += c.move*delta
		c.turn += float(c.spin)*delta
		var at: Vector3 = c.at
		if c.sway>0.:
			at.x += sin(c.t*4.4+c.seed)*c.sway*.22
			at.z += cos(c.t*3.9+c.seed)*c.sway*.22
		var size: float = c.size*(1.+.18*sin(PI*minf(1.,u*5.)))*smoothstep(0.,.12,u)
		if c.cell==STAR or c.cell==PUFF:
			size *= 1.-.55*u if c.cell==STAR else .6+.7*u
		_sprites.set_instance_transform(used,Transform3D(Basis.IDENTITY,at))
		_sprites.set_instance_color(used,c.color)
		_sprites.set_instance_custom_data(used,Color(size,c.turn+(.18*sin(c.t*5.+c.seed) if c.cell<=NOTES else 0.),
			1.-smoothstep(.66,1.,u),c.cell))
		used += 1
	for words in _prices:
		if words.visible:
			var t: float = words.get_meta("t")+delta
			words.set_meta("t",t)
			words.position.y += delta*.55*maxf(0.,1.-t)
			words.scale = Vector3.ONE*(1.+.35*sin(PI*clampf(t/.22,0.,1.)))
			words.modulate.a = 1.-smoothstep(.95,1.35,t)
			words.outline_modulate.a = words.modulate.a
			words.visible = t<1.35
	_sprites.visible_instance_count = used
	used = 0
	for i in range(_rings.size()-1,-1,-1):
		var c := _rings[i]
		c.t += delta
		if c.t<0.:
			continue
		var u: float = c.t/c.life
		if u>=1.:
			_rings.remove_at(i)
			continue
		var r: float = lerpf(.6,c.reach,1.-pow(1.-u,1.7))
		_circles.set_instance_transform(used,Transform3D(Basis.IDENTITY.scaled(Vector3(r,1,r)),c.at))
		_circles.set_instance_color(used,c.color)
		_circles.set_instance_custom_data(used,Color(u,.85*(1.-smoothstep(.45,1.,u)),clampf(.30/r,.022,.2),0))
		used += 1
	_circles.visible_instance_count = used
