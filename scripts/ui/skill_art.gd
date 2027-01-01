extends Control
## 스킬 고르기의 세로 컷 하나 (v7 · ADR-050): 납작한 만화 배경 위에 게임의 3D 모델을 극단적인 각도로 세우고, 효과 글씨를 얹는다.
## 고르지 않은 컷은 잿빛 슬레이트로 가라앉고, 가리킨 컷만 청록 · 코발트로 물들며 노란 테를 두른다. 2D 그림은 쓰지 않는다.
## 시안: docs/references/skill_mod_choice_spec.png. 자리는 모두 1280×720 화면의 픽셀이다.

const Comic = preload("res://scripts/ui/comic.gd")
const Ink = preload("res://scripts/ui/ink_ui.gd")
const Studio = preload("res://scripts/ui/photo_studio.gd")
const Props = preload("res://scripts/ui/skill_props.gd")
const Bait = preload("res://scripts/bait_visual.gd")
const Gear = preload("res://scripts/gear_models.gd")
const Coin = preload("res://scripts/coin_mesh.gd")
const Lod = preload("res://scripts/flock_lod.gd")
const Outline = preload("res://scripts/ui/comic_ink.gdshader")

## 컷마다 배경(줄무늬 streak · 별 star9 · star8 · 무지개 rainbow)과 효과 글씨
const LOOK := {
	"mod_throw_minigun": {"back":"streak","cry":"타다닥!"},
	"mod_throw_megaloaf": {"back":"star9","cry":"콰아앙!!"},
	"mod_throw_firework": {"back":"star8","cry":"파앙!!"},
	"mod_whistle_symphony": {"back":"rainbow","cry":"삐이익~"},
	"mod_whistle_snap": {"back":"star9","cry":"삑!!"},
	"mod_whistle_coinrain": {"back":"streak","cry":"짤랑!!"},
	"mod_disp_overclock": {"back":"streak","cry":"드르륵!"},
	"mod_disp_eco": {"back":"star9","cry":"우르르!!"},
	"mod_disp_idleking": {"back":"star8","cry":"척척!","low":44.},
	"mod_orbital_heavy": {"back":"streak","cry":"쿠우웅!!"},
	"mod_orbital_aura": {"back":"star9","cry":"번쩍!!"},
	"mod_orbital_triple": {"back":"streak","cry":"쾅쾅쾅!"},
}
const YELLOW := Color("#ffe14d")
const SLATE := [Color("#475569"),Color("#384559")]
const HILL := Color("#1e293b")
const FULL := [Color("#08b3da"),Color("#0ea5e9"),Color("#1d4ed8")]
const TOWN := Color("#1a56ad")
const RAINBOW := [Color("#ff5a5f"),Color("#ffa630"),Color("#ffe45c"),Color("#5fd68b"),Color("#7cc7ff")]
## 시안에서 잰 별 모양. 가운데에서 잰 픽셀이고, 뾰족한 끝과 오목한 곳이 번갈아 나온다
const STARS := {
	"star9": [Vector2(3,-142),Vector2(27,-80),Vector2(97,-107),Vector2(81,-40),Vector2(151,-26),Vector2(92,38),Vector2(133,88),Vector2(53,64),Vector2(39,129),
		Vector2(-4,80),Vector2(-58,128),Vector2(-65,61),Vector2(-141,80),Vector2(-93,20),Vector2(-141,-32),Vector2(-77,-44),Vector2(-96,-109),Vector2(-29,-74)],
	"star8": [Vector2(-1,-124),Vector2(23,-64),Vector2(82,-90),Vector2(62,-33),Vector2(132,-8),Vector2(69,27),Vector2(100,74),Vector2(36,66),Vector2(18,127),
		Vector2(-21,72),Vector2(-81,110),Vector2(-60,44),Vector2(-131,30),Vector2(-73,-8),Vector2(-104,-67),Vector2(-36,-47)],
}
const EDGE := 4.0                  # 먹 테두리
const STILL := 1./8.               # 가리키지 않은 컷은 만화처럼 뚝뚝 끊어 움직인다

var id := ""
var hot := 0.0                     # 0 잿빛 ~ 1 가리키는 중
var key := 1
var shape := PackedVector2Array()  # 먹 테두리까지 넣은 바깥 꼭짓점. 왼쪽 위부터 시계 방향
var burst := 0.0                   # 골랐을 때 1 → 0
var booth: SubViewport
var _room := Rect2()
var _back: Control
var _model: Control
var _front: Control
var _stage: Node3D
var _clock := 1.0
var _shown := -1.0                 # 마지막으로 그린 시각
var _move := Callable()

func make(points: Array, number: int) -> void:
	key = number
	shape = PackedVector2Array(points)
	_room = Rect2(points[0],Vector2.ZERO)
	for p: Vector2 in points:
		_room = _room.expand(p)
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Comic.SCREEN
	pivot_offset = _room.get_center()
	_back = _sheet("Back",_draw_back)
	_model = _sheet("Model",_draw_model)
	var ink := ShaderMaterial.new()
	ink.shader = Outline
	_model.material = ink
	_model.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_front = _sheet("Front",_draw_front)

func _sheet(what: String, paint: Callable) -> Control:
	var c := Control.new()
	c.name = what
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.size = Comic.SCREEN
	c.draw.connect(paint)
	add_child(c)
	return c

## 스킬 하나를 무대에 올린다.
func open(mod: String) -> void:
	shut()
	id = mod
	_clock = 1.+key*.37
	_shown = -1.
	booth = Studio.booth(Vector2i(_room.size*2.),Color.BLACK)
	booth.name = "Stage"
	booth.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(booth)
	var eye: Camera3D = booth.get_node("Eye")
	eye.projection = Camera3D.PROJECTION_PERSPECTIVE
	eye.fov = 60.
	eye.position = Vector3.ZERO
	_stage = Node3D.new()
	booth.add_child(_stage)
	_move = call("_"+mod.trim_prefix("mod_"))
	play(0.)

func shut() -> void:
	if booth:
		booth.queue_free()
	booth = null
	_stage = null
	_move = Callable()
	id = ""
	hot = 0.
	burst = 0.

## 가리키는 컷은 부드럽게, 나머지는 뚝뚝 끊어서 움직인다.
func play(delta: float) -> void:
	if booth==null:
		return
	_clock += delta*lerpf(.55,1.,hot)
	burst = maxf(0.,burst-delta/.3)
	if hot>.02 or _clock-_shown>=STILL or _shown<0.:
		_shown = _clock
		_move.call(_clock)
		booth.render_target_update_mode = SubViewport.UPDATE_ONCE
		for sheet: Control in [_back,_model,_front]:
			sheet.queue_redraw()

# ---------------------------------------------------------------------------
# 배경과 글씨
# ---------------------------------------------------------------------------
func _inner() -> PackedVector2Array:
	return Comic.grown(shape,-EDGE+.5)

## 컷 안의 자리 (0 ~ 1)
func _at(u: float, v: float) -> Vector2:
	return shape[0].lerp(shape[1],u).lerp(shape[3].lerp(shape[2],u),v)

func _lay(points: PackedVector2Array, color: Color) -> void:
	for piece in Geometry2D.intersect_polygons(points,_inner()):
		Comic.fill(_back,piece,color)

func _draw_back() -> void:
	if id=="":
		return
	if hot>.02:                                   # 가리킨 컷의 노란 테
		Comic.fill(_back,Comic.grown(shape,3.),Color(YELLOW,hot))
	Comic.fill(_back,shape,Comic.BLACK)
	_wash(_inner())
	# 지평선: 잿빛일 때는 산, 물들면 도시의 그림자
	var hill := [[0.,.80],[.25,.72],[.45,.765],[.72,.66],[1.,.69]] if key!=3 else [[0.,.80],[.24,.72],[.46,.755],[.76,.68],[1.,.715]]
	var land := PackedVector2Array()
	for p: Array in hill:
		land.append(_at(p[0],lerpf(p[1],.49,hot)))
	land.append_array([_at(1.02,1.02),_at(-.02,1.02)])
	_lay(land,HILL.lerp(TOWN,hot))
	var back: String = LOOK[id].back
	var mid := _at(.49,.47)
	if back=="streak" or back=="rainbow":
		var bands := [[.52,-.035,.11],[.77,.13,.20]]
		for i in bands.size():
			var b: Array = bands[i]
			if back=="rainbow":
				for k in RAINBOW.size():
					var a := lerpf(b[0],b[0]+b[2]*1.3,float(k)/RAINBOW.size())-.02
					var c := lerpf(b[0],b[0]+b[2]*1.3,float(k+1)/RAINBOW.size())-.02
					_lay(PackedVector2Array([_at(-.02,a+.08),_at(1.02,a-b[0]+b[1]+.06),_at(1.02,c-b[0]+b[1]+.06),_at(-.02,c+.08)]),
						Color("#64748b").lerp(Color("#94a3b8"),float(k%2)).lerp(RAINBOW[k],hot))
			else:
				_lay(PackedVector2Array([_at(-.02,b[0]),_at(1.02,b[1]),_at(1.02,b[1]+b[2]*.72),_at(-.02,b[0]+b[2])]),
					[Color("#788494"),Color("#6b7a92")][i].lerp([YELLOW,Color("#f4fbff")][i],hot))
	else:
		var beat := floorf(_clock*9.)
		var grow := 1.+.035*sin(beat*2.4)*hot+.18*burst
		var turn := .02*sin(beat*1.7)*hot
		_star(STARS[back],mid,grow,turn,Color("#cbd5e1").lerp(YELLOW,hot))
		_star(STARS[back],mid+Vector2(1,3),grow*.66,turn,Color("#f1f5f9").lerp(Color.WHITE,hot))

func _star(spikes: Array, mid: Vector2, grow: float, turn: float, color: Color) -> void:
	var points := Transform2D(turn,Vector2.ONE*grow,0.,mid)*PackedVector2Array(spikes)
	_lay(Comic.grown(points,3.),Comic.BLACK)
	_lay(points,color)

## 바탕: 위에서 아래로(잿빛) 또는 왼쪽 위에서 오른쪽 아래로(청록 → 코발트) 번지는 색
func _wash(points: PackedVector2Array) -> void:
	const N := 8
	var at := PackedVector2Array()
	var tint := PackedColorArray()
	var index := PackedInt32Array()
	for j in N+1:
		for i in N+1:
			var u := float(i)/N
			var v := float(j)/N
			at.append(points[0].lerp(points[1],u).lerp(points[3].lerp(points[2],u),v))
			var w := clampf(u*.34+v*.66,0.,1.)
			var full: Color = (FULL[0] as Color).lerp(FULL[1],w/.34) if w<.34 else (FULL[1] as Color).lerp(FULL[2],(w-.34)/.66)
			tint.append((SLATE[0] as Color).lerp(SLATE[1],v).lerp(full,hot))
	for j in N:
		for i in N:
			var k := j*(N+1)+i
			index.append_array([k,k+1,k+N+2,k,k+N+2,k+N+1])
	RenderingServer.canvas_item_add_triangle_array(_back.get_canvas_item(),index,at,tint)

func _draw_model() -> void:
	if booth==null:
		return
	(_model.material as ShaderMaterial).set_shader_parameter("hot",hot)
	(_model.material as ShaderMaterial).set_shader_parameter("wide",lerpf(5.,7.,hot))
	var inner := _inner()
	var uv := PackedVector2Array()
	for p in inner:
		uv.append((p-_room.position)/_room.size)
	_model.draw_colored_polygon(inner,Color.WHITE,uv,booth.get_texture())

const CRY_AT := [Vector2(443,392),Vector2(742,404),Vector2(1083,388)]
const CRY_TURN := [-.16,-.16,.13]

func _draw_front() -> void:
	if id=="":
		return
	# 먹 테두리를 다시 두른다: 모델의 먹선이 테두리를 먹지 않게
	var ring := Comic.grown(shape,-EDGE*.5)
	ring.append(ring[0])
	ring.append(ring[1])
	_front.draw_polyline(ring,Comic.BLACK,EDGE,true)
	if hot>.02:
		var line := Comic.grown(shape,-EDGE-1.)
		line.append(line[0])
		line.append(line[1])
		_front.draw_polyline(line,Color(YELLOW,hot),2.5,true)
	if LOOK[id].back=="star9":                    # 부르르 떠는 줄과 갈라진 바닥
		var tone := Color("#94a3b8").lerp(Color("#22d3ee"),hot)
		var mid := _at(.49,.47)
		for a: Array in [[Vector2(-26,-6),84.,PI*1.02,PI*1.50],[Vector2(16,16),88.,-.18,PI*.30]]:
			_front.draw_arc(mid+a[0],a[1],a[2],a[3],20,tone,5.,true)
		_front.draw_polyline(PackedVector2Array([mid+Vector2(-120,106),mid+Vector2(-64,90),mid+Vector2(-17,118),mid+Vector2(40,93),mid+Vector2(105,113)]),Comic.BLACK,3.5,true)
	# 이름표
	var title := "%d · %s"%[key,IncData.get_mod(id).name]
	var px := roundi(lerpf(15.,18.,hot))
	var at := shape[0]+Vector2(14.,8.)
	var box := Rect2(at,Vector2(Comic.wide(Ink.BOLD,title,px)+22.,lerpf(26.,32.,hot)))
	if hot>.5:
		_front.draw_rect(box.grow(2.),YELLOW)
	_front.draw_rect(box,HILL.lerp(Comic.BLACK,hot))
	Comic.write(_front,Ink.BOLD,title,box.position.x+11.,box.get_center().y,px,Color("#cbd5e1").lerp(YELLOW,hot))
	# 효과 글씨
	var beat := floorf(_clock*10.)
	var shiver := Vector2(sin(beat*2.3),cos(beat*1.9))*1.6*hot
	var low: float = LOOK[id].get("low",0.)       # 컷에 따라 글씨를 더 내려 모델의 얼굴을 비킨다
	Comic.cry(_front,LOOK[id].cry,CRY_AT[key-1]+Vector2(-low*.06,low)+shiver,48,CRY_TURN[key-1],Color("#e2e8f0").lerp(Color.WHITE,hot),lerpf(.90,1.16,hot)+.35*burst)

# ---------------------------------------------------------------------------
# 무대 도구. 카메라는 원점에서 -Z를 보고, 4m 앞에서 보이는 높이가 4.6m, 너비가 3.2m쯤이다.
# ---------------------------------------------------------------------------
## 모델을 가운데로 옮기고 가장 긴 변을 long으로 맞춘 손잡이. 손잡이를 옮기고 돌리면 된다.
func _hold(body: Node3D, long: float) -> Node3D:
	var pivot := Node3D.new()
	_stage.add_child(pivot)
	pivot.add_child(body)
	var box := AABB()
	for mesh: MeshInstance3D in ([body] if body is MeshInstance3D else [])+body.find_children("*","MeshInstance3D",true,false):
		var to := Transform3D.IDENTITY
		var up: Node = mesh
		while up!=pivot:
			to = (up as Node3D).transform*to
			up = up.get_parent()
		var one := to*mesh.get_aabb()
		box = one if box.size==Vector3.ZERO else box.merge(one)
	var k := long/maxf(.001,box.get_longest_axis_size())
	body.transform = Transform3D(Basis.from_scale(Vector3.ONE*k),-box.get_center()*k)*body.transform
	return pivot

func _bread(bait: String, long: float) -> Node3D:
	var node := MeshInstance3D.new()
	Bait.apply(node,bait)
	return _hold(node,long)

func _gear(what: String, long: float) -> Node3D:
	return _hold(Gear.photo_model(what),long)

func _prop(what: String, long: float) -> Node3D:
	return _hold(Props.node(what),long)

func _coin(kind: String, long: float) -> Node3D:
	var node := MeshInstance3D.new()
	node.mesh = Coin.mesh(kind)
	return _hold(node,long)

## 비둘기 한 마리. 부리는 -Z. 손잡이는 키의 절반 높이에 있다
func _bird(tier: int, tall: float) -> Node3D:
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.use_colors = true
	one.use_custom_data = true
	one.instance_count = 1
	one.mesh = Lod.bird(0,false,null,tier)
	one.set_instance_color(0,Lod.dress(tier,.5,.5))
	one.set_instance_transform(0,Transform3D(Basis.from_scale(Vector3.ONE*tall/1.3),Vector3.DOWN*tall*.5))
	var node := MultiMeshInstance3D.new()
	node.multimesh = one
	node.custom_aabb = AABB(Vector3.ONE*-3.,Vector3.ONE*6.)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(node)
	return node

## 날갯짓(0 ~ 1) · 숙임 · 날기
static func _pose(bird: Node3D, flap: float, peck: float, fly: float) -> void:
	(bird as MultiMeshInstance3D).multimesh.set_instance_custom_data(0,Color(fposmod(flap,1.),0.,peck,fly))

static func _deg(x: float, y: float, z: float) -> Basis:
	return Basis.from_euler(Vector3(x,y,z)*PI/180.)

static func _rand(n: float) -> float:
	return fposmod(sin(n*127.1+3.7)*43758.5453,1.)

# ---------------------------------------------------------------------------
# 던지기
# ---------------------------------------------------------------------------
## 식빵이 왼쪽 아래 먼 곳에서 오른쪽 위 코앞까지 줄지어 쏟아진다
func _throw_minigun() -> Callable:
	var loaves: Array[Node3D] = []
	for i in 8:
		loaves.append(_bread("bread_white",.92))
	return func(t: float) -> void:
		for i in loaves.size():
			var f := fposmod(t*.9+float(i)/loaves.size(),1.)
			var lane := Vector3(_rand(i*3.1)-.5,_rand(i*5.7)-.5,0)*.9
			loaves[i].position = Vector3(-2.5,-1.35,-6.6).lerp(Vector3(1.75,1.30,-2.3),f)+lane*(.35+.65*f)
			loaves[i].basis = _deg(70.+t*310.+i*80.,40.+i*70.,t*420.+i*47.)

## 집채만 한 압축빵 하나
func _throw_megaloaf() -> Callable:
	var loaf := _bread("bread_loaf",2.05)
	return func(t: float) -> void:
		var beat := absf(sin(t*6.5))
		loaf.position = Vector3(.02,.20+.03*beat,-3.3)
		loaf.basis = _deg(18.,-26.+3.*sin(t*2.1),8.)*Basis.from_scale(Vector3(1.+.05*beat,1.-.04*beat,1.+.05*beat))

## 한 점에서 사방으로 튀어나오는 빵
func _throw_firework() -> Callable:
	var bits: Array[Node3D] = []
	var kinds := ["bread_white","bread_croissant","bread_morning","bread_salt","bread_soboro"]
	for i in 10:
		bits.append(_bread(kinds[i%5],.62))
	var core := _bread("bread_croissant",1.35)
	return func(t: float) -> void:
		core.position = Vector3(0,.3,-3.6)
		core.basis = _deg(52.,t*34.,14.)
		for i in bits.size():
			var f := fposmod(t*.62+_rand(i)*.5+float(i%2)*.5,1.)
			var far := 1.-pow(1.-f,2.)
			var a := TAU*(i+.3)/bits.size()
			bits[i].position = Vector3(0,.26,-4.4)+Vector3(cos(a)*1.55,sin(a)*1.75,1.3)*lerpf(.35,1.,far)
			bits[i].basis = _deg(t*260.+i*50.,i*70.,t*200.+i*31.)*Basis.from_scale(Vector3.ONE*clampf((1.-f)*7.,.01,1.))

# ---------------------------------------------------------------------------
# 휘파람
# ---------------------------------------------------------------------------
func _whistle_symphony() -> Callable:
	var pipe := _prop("whistle",2.15)
	var notes: Array[Node3D] = []
	for i in 6:
		notes.append(_prop("note",.72))
	return func(t: float) -> void:
		pipe.position = Vector3(-.50,-.42+.03*sin(t*9.),-3.1)
		pipe.basis = _deg(-14.,128.,12.+2.*sin(t*7.))
		for i in notes.size():
			var f := fposmod(t*.30+float(i)/notes.size(),1.)
			notes[i].position = Vector3(lerpf(.05,1.55,f),lerpf(.1,1.75,f)+.16*sin(f*9.+i),lerpf(-5.6,-2.7,f))
			notes[i].basis = _deg(0.,-20.+18.*sin(t*2.+i),12.*sin(t*3.+i))*Basis.from_scale(Vector3.ONE*minf(1.,f*5.))

func _whistle_snap() -> Callable:
	var pipe := _prop("whistle",2.3)
	var birds: Array[Node3D] = []
	for i in 4:
		birds.append(_bird([0,1,2,4][i],.95))
	return func(t: float) -> void:
		var beat := floorf(t*14.)
		pipe.position = Vector3(.02+.02*sin(beat*3.1),.30+.02*cos(beat*2.3),-3.0)
		pipe.basis = _deg(26.,-38.,-10.+2.*sin(beat*1.7))
		for i in birds.size():
			var f := fposmod(t*.85+i*.25,1.)
			var way: float = [-1.,1.,-1.,1.][i]
			birds[i].position = Vector3(way*lerpf(.5,1.9,f),lerpf([.5,.6,-.7,-.6][i],[1.5,1.6,-1.15,-1.0][i],f),lerpf(-6.,-3.0,f))
			birds[i].basis = _deg(8.,180.+way*-34.,way*10.)
			_pose(birds[i],t*3.1+i*.3,0.,1.)

func _whistle_coinrain() -> Callable:
	var coins: Array[Node3D] = []
	for i in 16:
		coins.append(_coin("coin500",.62))
	return func(t: float) -> void:
		for i in coins.size():
			var f := fposmod(t*lerpf(.42,.62,_rand(i*3.))+_rand(i),1.)
			var z := lerpf(-7.,-2.3,_rand(i*7.7))
			var open_ := -z/4.
			coins[i].position = Vector3(lerpf(-1.55,1.55,fposmod(i*.618,1.))*open_,lerpf(2.7,-2.5,f)*open_,z)
			coins[i].basis = _deg(t*240.+i*55.,t*130.+i*80.,20.*sin(i))

# ---------------------------------------------------------------------------
# 자동 살포기
# ---------------------------------------------------------------------------
func _disp_overclock() -> Callable:
	var gun := _gear("auto_04_bread_turret",2.5)
	var shots: Array[Node3D] = []
	for i in 7:
		shots.append(_bread(["bread_white","bread_croissant"][i%2],.72))
	return func(t: float) -> void:
		var beat := floorf(t*18.)
		gun.position = Vector3(-.42+.03*sin(beat*3.1),-.42+.03*cos(beat*2.1),-3.5)
		gun.basis = _deg(-6.,24.,-5.)
		for i in shots.size():
			var f := fposmod(t*1.25+float(i)/shots.size(),1.)
			shots[i].position = Vector3(.15,.25,-3.3).lerp(Vector3(1.35,1.55,-1.9),f)+Vector3(0,.12*sin(i*2.),0)
			shots[i].basis = _deg(t*380.+i*60.,i*70.,t*300.)*Basis.from_scale(Vector3.ONE*minf(1.,f*4.))

func _disp_eco() -> Callable:
	var loaf := _bread("bread_white",1.05)
	var birds: Array[Node3D] = []
	for i in 7:
		birds.append(_bird([0,1,0,2,0,1,2][i],1.18))
	return func(t: float) -> void:
		loaf.position = Vector3(0,.95+.10*sin(t*3.),-3.6)
		loaf.basis = _deg(62.+8.*sin(t*2.1),26.*sin(t*1.5),8.)
		for i in birds.size():
			var a := lerpf(-1.25,1.25,i/6.)
			var back := 1.-absf(a)/1.25
			var hop := absf(sin(t*(3.1+.3*_rand(i))+i*1.7))
			birds[i].position = Vector3(sin(a)*1.35,-.62+.16*hop,-3.5-.9*back*float(i%2)+.35*absf(a))
			birds[i].basis = _deg(-20.,rad_to_deg(a)*.9+180.*float(absf(a)<.1),0.)
			_pose(birds[i],0.,0.,0.)

func _disp_idleking() -> Callable:
	var stands := [_gear("auto_01_sprinkler",1.25),_gear("auto_03_feeder_booth",1.75),_gear("auto_02_catapult",1.35)]
	var boss := _bird(4,2.1)
	var bits: Array[Node3D] = []
	for i in 6:
		bits.append(_bread("bread_white",.40))
	return func(t: float) -> void:
		for i in 3:
			(stands[i] as Node3D).position = [Vector3(-1.25,.42,-4.4),Vector3(.05,1.05,-5.0),Vector3(1.25,.42,-4.4)][i]+Vector3(0,.03*sin(t*9.+i*2.),0)
			(stands[i] as Node3D).basis = _deg(0.,[18.,0.,-18.][i],3.*sin(t*8.+i))
		boss.position = Vector3(0,-.38+.03*sin(t*2.4),-3.4)
		boss.basis = _deg(-16.,180.-22.,-4.)
		_pose(boss,0.,0.,0.)
		for i in bits.size():
			var f := fposmod(t*.7+i/6.,1.)
			var from: Vector3 = [Vector3(-1.2,1.0,-4.2),Vector3(0,1.6,-4.6),Vector3(1.2,1.0,-4.2)][i%3]
			bits[i].position = from+Vector3([-.5,.35,.5][i%3]*f,sin(f*PI)*.75,f*1.3)
			bits[i].basis = _deg(t*300.+i*70.,i*40.,t*200.)

# ---------------------------------------------------------------------------
# 궤도 바게트
# ---------------------------------------------------------------------------
## 머리 위에서 코앞으로 떨어지는 대왕 바게트
func _orbital_heavy() -> Callable:
	var loaf := _bread("bread_baguette",5.6)
	return func(t: float) -> void:
		var beat := floorf(t*18.)
		loaf.position = Vector3(.10+.03*sin(beat*2.7),.55+.04*cos(beat*3.3),-4.3)
		loaf.basis = Basis.looking_at(Vector3(-.42,-.72,.62),Vector3.UP)*_deg(0.,90.,0.)*Basis(Vector3.RIGHT,t*.8)

## 땅에 꽂혀 둘레에 황금 고리를 퍼뜨리는 바게트
func _orbital_aura() -> Callable:
	var loaf := _bread("bread_baguette",3.0)
	var rings: Array[Node3D] = []
	for i in 3:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = .90
		torus.outer_radius = 1.
		torus.rings = 24
		torus.ring_segments = 6
		ring.mesh = torus
		var gold := StandardMaterial3D.new()
		gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gold.albedo_color = Color("#ffd23f")
		ring.material_override = gold
		_stage.add_child(ring)
		rings.append(ring)
	var birds := [_bird(0,.95),_bird(2,.95)]
	return func(t: float) -> void:
		loaf.position = Vector3(0,.42+.02*sin(t*20.),-3.9)
		loaf.basis = _deg(-8.,0.,84.)
		for i in rings.size():
			var f := fposmod(t*.55+i/3.,1.)
			rings[i].position = Vector3(0,-.62,-3.9)
			rings[i].basis = _deg(16.,0.,0.)*Basis.from_scale(Vector3(lerpf(.35,1.9,f),1.-f*.6,lerpf(.35,1.9,f)))
		for i in 2:
			(birds[i] as Node3D).position = Vector3([-1.05,1.05][i],-.62+.22*absf(sin(t*4.+i)),-3.5)
			(birds[i] as Node3D).basis = _deg(-10.,180.+[-52.,52.][i],0.)
			_pose(birds[i],0.,0.,0.)

## 셋이 쾅, 쾅, 쾅 잇달아 꽂힌다. 하나가 빠지는 동안에도 둘은 늘 꽂혀 있다
func _orbital_triple() -> Callable:
	var loaves: Array[Node3D] = []
	for i in 3:
		loaves.append(_bread("bread_baguette",2.3))
	return func(t: float) -> void:
		for i in 3:
			var f := fposmod(t-.34*i,1.5)
			var hit := clampf(f/.12,0.,1.)
			var out := clampf((f-1.38)/.12,0.,1.)
			var jolt := maxf(0.,1.-absf(f-.13)/.16)
			loaves[i].position = Vector3([-.72,.02,.80][i],[-.30,.26,.84][i],[-3.3,-3.8,-4.3][i])+Vector3(1.1,3.6,0)*(1.-hit*hit)+Vector3(-.9,-3.6,0)*out*out+Vector3(0,.07*sin(f*70.)*jolt,0)
			loaves[i].basis = Basis(Vector3.BACK,1.16)*Basis(Vector3.RIGHT,i*1.3+.5)
