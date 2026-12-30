extends Node3D
## 마릿수에 따라 달라지는 광장 (마일스톤 아홉 개). 한 번 생긴 것은 계속 남고, 저장을 불러와도 그대로다.
##  1 입간판   2 구청 현수막   3 비둘기 동상   4 축제 깃발   5 애드벌룬   6 비둘기 휘장
##  7 황금 동상   8 발코니의 구청장   9 구구구청 (항복한 뒤)
## 구청 로비는 3단계부터 비둘기가 하나씩 자리를 차지한다.

const Parts = preload("res://assets/models/park/plaza_looks.glb")
const StatueModel = preload("res://assets/models/park/billigeon_statue.glb")
const Prints = preload("res://scripts/plaza_prints.gd")
const Mayor = preload("res://scripts/mayor_actor.gd")
const Shadow = preload("res://scripts/soft_shadow.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const Layout = preload("res://scripts/plaza_layout.gd")
const Lod = preload("res://scripts/flock_lod.gd")
const FONT = preload("res://assets/fonts/Jua-Regular.ttf")

const SIGN := Vector3(-4.4,.16,-.7)
const STATUE := Vector3(-3.3,.16,-12.4)
const TAIL := Vector3(-.1,0,-.95) # 커진 황금 동상은 꼬리가 받침 뒤로 나온다. 그 밑도 막아 눈에 닿지 않게 한다
const BANNER := Vector3(2.58,14.05,-28.02)
const BANNER_SIZE := Vector2(3.5,4.75)
const TERRACE := Vector3(5.0,4.6,-22.40)
const STEPS := Vector3(-2.7,.16,-17.6)
const BODY := .5                  # 항복한 구청장 둘레를 막는 반지름. 얼굴이 사람 눈높이라 더 다가서면 머릿속이 보인다
const ROOF := Vector3(0,15.95,-31.3)
const NAME_AT := Vector3(0,4.6,-22.2)
const LANTERN := 3.62
const FLAG_COLORS := ["#ef5b4c","#ffd047","#3fa7d6","#fff4dd","#59b86b"]
## 줄이 걸린 두 끝과 늘어진 정도(m)
const STRINGS := [
	[Vector3(-5.93,LANTERN,-.45),Vector3(5.93,LANTERN,-.45),.34],
	[Vector3(-5.93,LANTERN,-.45),Vector3(-7.21,LANTERN,-7.995),.34],
	[Vector3(5.93,LANTERN,-.45),Vector3(7.21,LANTERN,-7.995),.34],
	[Vector3(-7.21,LANTERN,-7.995),Vector3(-6.48,LANTERN,-11.825),.20],
	[Vector3(7.21,LANTERN,-7.995),Vector3(6.48,LANTERN,-11.825),.20],
	[Vector3(-6.48,LANTERN,-11.825),Vector3(-6.25,LANTERN,-18.9),.32],
	[Vector3(6.48,LANTERN,-11.825),Vector3(6.25,LANTERN,-18.9),.32],
	[Vector3(-6.25,LANTERN,-18.9),Vector3(-9.6,5.06,-21.7),.12],
	[Vector3(6.25,LANTERN,-18.9),Vector3(9.6,5.06,-21.7),.12],
]
## 로비의 비둘기: [자리, 얼굴이 향하는 쪽(도, 0이 문 쪽), 나타나는 단계]
const CLERKS := [
	[Vector3(.14,1.105,-24.24),6.,3],[Vector3(1.88,.77,-22.62),-62.,4],[Vector3(-.98,1.105,-24.24),14.,5],
	[Vector3(-.40,.49,-22.72),-20.,6],[Vector3(1.88,.77,-23.74),-48.,7],[Vector3(.78,.47,-23.30),24.,8],[Vector3(-1.72,1.305,-22.86),30.,9]]
const PLEAS := ["제발 말로 합시다, 말로!","민원 전화가 안 멈춰요!","밥은 딴 데서 줍시다, 네?","여기 새 좀 어떻게 해 봐요!"]
const THANKS := ["새가 최고입니다!","오늘부터 구구구청이에요.","제 책상에도 둥지를 틀었어요.","빵값은 구청에서 냅니다… 농담이고요."]

var stage := 0
var made := {}                    # 이름 → 놓인 것
var player := Vector3.ZERO
var fx: Node3D
var flock: Node3D                 # 동상을 두드리면 둘레의 새가 폴짝 뛴다
var mayor: Node3D
var staged := false               # 엔딩이 구청장을 직접 움직이는 중
var _planted := false             # 구청장이 제자리에 서서 그 둘레를 지도에 막아 두었다
var doors: Array[Node3D] = []     # 구청 현관문 두 짝
var _mesh := {}
var _paint: ShaderMaterial
var _pane: ShaderMaterial
var _statue_mats: Array[ShaderMaterial] = []
var _balloons: Array[Dictionary] = []
var _flags: MultiMesh
var _bubble: Label3D
var _bubble_left := 0.0
var _plea_wait := 6.0
var _plea := 0
var _stroll_wait := 4.0
var _glint := 2.0
var _air := 0.0                    # 풍선이 흔들리는 시계. 광장이 멈추면 같이 멈춘다
var clerks := 0                   # 로비에 앉은 비둘기 수
var _staff: Array[MultiMesh] = []
var _duty: Array[Dictionary] = []

func setup(plaza: Node3D, effects: Node3D) -> void:
	fx = effects
	_paint = plaza.get_meta("paint")
	var source := Parts.instantiate()
	for node: MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
		_mesh[String(node.name)] = node.mesh
	source.free()
	_name_sign()
	_entrance()

## 저장을 불러왔거나 새로 시작할 때: 지금 단계까지의 것을 말없이 놓아 둔다.
func settle() -> void:
	for id: String in made:
		made[id].queue_free()
	made.clear()
	_balloons.clear()
	_statue_mats.clear()
	_flags = null
	mayor = null
	_planted = false
	_bubble = null
	_plea_wait = 6.
	Ground.reset()
	stage = GameState.stage if GameState.ending_seen else mini(GameState.stage,IncData.MILESTONES.size()-1)
	for n in range(1,stage+1):
		_make(n,false)
	if stage>=2 and stage<9:
		_banner(false,stage)
	_clerks()

## 새 단계에 닿았다: 새로 생긴 것이 톡 튀어나온다.
func reach(n: int) -> void:
	for k in range(stage+1,n+1):
		stage = k
		_make(k,true)
	_clerks()

func _make(n: int, fresh: bool) -> void:
	match String(IncData.MILESTONES[n-1].look):
		"sign":
			_sign(fresh)
		"banner":
			if fresh:
				_banner(true,n)
		"statue":
			_statue(fresh)
		"bunting":
			_bunting(fresh)
		"sky":
			_sky(fresh)
		"crest":
			_crest(fresh)
		"gold":
			_gild(fresh)
		"mayor":
			_mayor_out(fresh)
		"surrender":
			_takeover(fresh)
	if fresh and n>2 and n<9:
		_banner(true,n)

# ---------------------------------------------------------------------------
# 놓기 도구
# ---------------------------------------------------------------------------
func _root(id: String, at: Vector3, yaw := 0.) -> Node3D:
	var node := Node3D.new()
	node.name = id
	node.position = at
	node.rotation.y = yaw
	add_child(node)
	made[id] = node
	return node

func _piece(parent: Node3D, id: String, at := Vector3.ZERO, turn := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _mesh[id]
	node.material_override = _paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	node.rotation = turn
	node.scale = size
	parent.add_child(node)
	return node

func _sheet(parent: Node3D, what: String, size: Vector2, px: Vector2i, lines: PackedStringArray, at: Vector3, light := 1.) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/print_sheet.gdshader")
	mat.set_shader_parameter("light",light)
	Prints.wear(mat,self,what,px,lines)
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	parent.add_child(node)
	return node

## 위에서 늘어뜨린 천
func _cloth(parent: Node3D, what: String, size: Vector2, px: Vector2i, lines: PackedStringArray, at: Vector3, sway: float) -> MeshInstance3D:
	var plane := QuadMesh.new()
	plane.size = size
	plane.subdivide_width = 3
	plane.subdivide_depth = 22
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/cloth_print.gdshader")
	mat.set_shader_parameter("tall",size.y)
	mat.set_shader_parameter("sway",sway)
	Prints.wear(mat,self,what,px,lines)
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-size.x,-size.y*1.1,-1.),Vector3(size.x*2.,size.y*1.2,2.))
	node.position = at
	parent.add_child(node)
	return node

func _pop(node: Node3D, from := .01, seconds := .7) -> void:
	var size := node.scale
	node.scale = size*from
	create_tween().tween_property(node,"scale",size,seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _sparkle(at: Vector3, count := 10, spread := 2.4) -> void:
	fx.stars(at,count,Color("#ffe16a"),spread)

# ---------------------------------------------------------------------------
# 단계마다 생기는 것
# ---------------------------------------------------------------------------
## 늘 있는 구청 이름 간판
func _name_sign() -> void:
	var sign_root := Node3D.new()
	sign_root.name = "NameSign"
	sign_root.position = NAME_AT
	add_child(sign_root)
	_piece(sign_root,"NameSign")
	var spread := FontVariation.new()
	spread.base_font = FONT
	var words := TextMesh.new()
	words.font_size = 100
	words.pixel_size = .0118
	words.depth = .07
	words.curve_step = 2.
	spread.spacing_glyph = int(roundf(1.58/words.pixel_size-FONT.get_string_size("구",HORIZONTAL_ALIGNMENT_LEFT,-1,100).x))
	words.font = spread
	words.text = "구포구청"
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/block_letters.gdshader")
	words.material = mat
	var node := MeshInstance3D.new()
	node.name = "Letters"
	node.mesh = words
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = Vector3(0,2.19,.095)
	sign_root.add_child(node)

## 늘 있는 구청 현관: 유리 여닫이문, 발판, 화분. 유리 너머로 로비가 보이고, 문은 엔딩에서만 열린다.
func _entrance() -> void:
	var root := Node3D.new()
	root.name = "Entrance"
	root.position = Vector3(0,.50,-21.40)
	add_child(root)
	for side in [-1.,1.]:
		_glass(root,Vector2(.44,1.60),Vector3(1.35*side,.79,-.07))
		var leaf := _piece(root,"DoorLeaf",Vector3(1.07*side,0,.02),Vector3(0,0. if side<0. else PI,0))
		leaf.set_meta("shut",leaf.rotation.y)
		leaf.set_meta("side",side)
		doors.append(leaf)
		_glass(leaf,Vector2(.90,1.40),Vector3(.53,.84,0))
		_piece(root,"Topiary",Vector3(2.35*side,-.06,.62))
	_piece(root,"DoorMat",Vector3(0,-.055,.62))

func _glass(parent: Node3D, size: Vector2, at: Vector3) -> void:
	if _pane==null:
		_pane = ShaderMaterial.new()
		_pane.shader = preload("res://scripts/entrance_glass.gdshader")
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	node.mesh = quad
	node.material_override = _pane
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	parent.add_child(node)

## 로비에 앉은 비둘기를 지금 단계에 맞춘다.
func _clerks() -> void:
	if _staff.is_empty():
		var contact := Lod.contact_material(true)
		for i in CLERKS.size():          # 자리마다 다른 종이 앉는다
			var seat := MultiMesh.new()
			seat.transform_format = MultiMesh.TRANSFORM_3D
			seat.use_colors = true
			seat.use_custom_data = true
			seat.mesh = Lod.bird(1,false,contact,i)
			seat.instance_count = 1
			var node := MultiMeshInstance3D.new()
			node.name = "Clerk%d" % i
			node.multimesh = seat
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			var turn := Basis(Vector3.UP,PI+deg_to_rad(CLERKS[i][1])).scaled(Vector3.ONE*.56)
			seat.set_instance_transform(0,Transform3D(turn,CLERKS[i][0]))
			seat.set_instance_color(0,Lod.dress(i,fposmod(i*.37,1.)))
			seat.set_instance_custom_data(0,Color(0,0,0,0))
			_staff.append(seat)
			_duty.append({"look":0.,"to":0.,"peck":0.,"wait":.4*i})
	clerks = 0
	for i in CLERKS.size():
		var here := stage>=int(CLERKS[i][2])
		get_node("Clerk%d" % i).visible = here
		clerks += int(here)

## 가까이 있을 때만 두리번거리고 서류를 쪼아 본다.
func _work(delta: float) -> void:
	for i in clerks:
		var bird := _duty[i]
		bird.wait -= delta
		if bird.wait<=0.:
			bird.wait = randf_range(.7,2.6)
			bird.to = randf_range(-.42,.42) if randf()<.7 else 0.
			bird.peck = 1. if randf()<.3 else 0.
		bird.look = move_toward(bird.look,bird.to,delta*2.4)
		bird.peck = maxf(0.,bird.peck-delta*1.5)
		_staff[i].set_instance_color(0,Lod.dress(i,fposmod(i*.37,1.),.5+.5*bird.look))
		_staff[i].set_instance_custom_data(0,Color(0,0,sin(PI*bird.peck)*.42,0))

## 0 닫힘, 1 활짝
func open_doors(amount: float) -> void:
	for leaf in doors:
		leaf.rotation.y = float(leaf.get_meta("shut"))+float(leaf.get_meta("side"))*1.95*amount

## 장식의 등장 동작은 바깥쪽에서, 땅이 울릴 때의 반동은 안쪽에서 맡는다.
func _mount(root: Node3D) -> Node3D:
	var mount := Node3D.new()
	mount.name = "Mount"
	root.add_child(mount)
	return mount

func quake(wave: RefCounted) -> void:
	if made.has("sign"):
		wave.lift(made.sign.get_node("Mount"),.46)
	if made.has("statue"):
		wave.lift(made.statue.get_node("Mount"),.105)

func _sign(fresh: bool) -> void:
	var root := _root("sign",SIGN,atan2(-SIGN.x,7.4-SIGN.z))
	root.scale = Vector3.ONE*1.12
	var sign_body := _mount(root)
	for side in [0.,PI]:
		var hinge := Node3D.new()
		hinge.position.y = 1.40
		hinge.rotation.y = side
		sign_body.add_child(hinge)
		var board := _piece(hinge,"SignBoard",Vector3.ZERO,Vector3(-.21,0,0))
		_sheet(board,"sign",Vector2(.94,1.14),Vector2i(560,680),PackedStringArray(["비둘기","맛집"]),Vector3(0,-.645,.012),.97 if side==0. else .86)
	_piece(sign_body,"Hinge",Vector3(0,1.40,0))
	Shadow.add(root,Vector2(1.5,1.2),Vector3.ZERO,.42)
	Ground.block_box(SIGN,Vector2(.55,.55),0.,.55)
	if fresh:
		_pop(root)
		fx.puffs(SIGN+Vector3.UP*.2,8)
		_sparkle(SIGN+Vector3.UP*1.2)

## 구청 유리벽에 거는 세로 현수막. 단계가 오르면 말아 올렸다가 새 숫자로 다시 펼친다.
func _banner(fresh: bool, n: int) -> void:
	var words := PackedStringArray([IncData.fmt_num(IncData.MILESTONES[n-1].at)])
	var old: Node3D = made.get("banner")
	var root := old
	if root==null:
		root = _root("banner",BANNER)
		_piece(root,"Rod",Vector3(0,.02,0),Vector3.ZERO,Vector3(BANNER_SIZE.x+.24,1.6,1.6))
		for x in [-1.4,1.4]:
			_piece(root,"Rod",Vector3(x,.02,-.30),Vector3(0,PI*.5,0),Vector3(.62,1.,1.))
	for sheet in root.get_children():
		if sheet.has_meta("cloth"):
			_roll(sheet,1.,0.,.35,true)
	var cloth := _cloth(root,"banner",BANNER_SIZE,Vector2i(660,896),words,Vector3.ZERO,.10)
	cloth.set_meta("cloth",true)
	if fresh:
		_roll(cloth,0.,1.,1.1,false,.4 if old else 0.)
		if n==2:
			_sparkle(BANNER+Vector3(0,-2.,1.),14,4.)

func _roll(sheet: MeshInstance3D, from: float, to: float, seconds: float, drop: bool, delay := 0.) -> void:
	var mat: ShaderMaterial = sheet.material_override
	mat.set_shader_parameter("roll",from)
	var tween := create_tween()
	tween.tween_property(mat,"shader_parameter/roll",to,seconds).set_delay(delay).set_trans(Tween.TRANS_BOUNCE if to>from else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if drop:
		tween.tween_callback(sheet.queue_free)

func _statue_body(parent: Node3D, gold: float) -> Node3D:
	var model: Node3D = StatueModel.instantiate()
	parent.add_child(model)
	for node: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in node.mesh.get_surface_count():
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://scripts/statue.gdshader")
			mat.set_shader_parameter("gold",gold)
			mat.set_shader_parameter("trim",node.mesh.surface_get_material(i).resource_name=="Fine")
			mat.next_pass = ToonFactory._get_outline_pass(.010) if i==0 else null
			node.set_surface_override_material(i,mat)
			_statue_mats.append(mat)
	return model

func _statue(fresh: bool) -> void:
	var root := _root("statue",STATUE,.22)
	var mount := _mount(root)
	_piece(mount,"Plinth")
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = 1.03
	body.rotation.y = PI
	body.scale = Vector3.ONE*1.9
	mount.add_child(body)
	_statue_body(body,0.)
	var plaque := Label3D.new()
	plaque.name = "Plaque"
	plaque.font = FONT
	plaque.font_size = 72
	plaque.outline_size = 0
	plaque.modulate = Color("#5a3b10")
	_engrave(plaque,"5,000마리\n기념")
	plaque.line_spacing = -14.
	plaque.position = Vector3(0,.60,.594)
	mount.add_child(plaque)
	Shadow.add(root,Vector2(3.,3.),Vector3.ZERO,.46)
	Ground.block_box(STATUE,Vector2(1.,1.),0.,1.)
	if fresh:
		_pop(root,.05,.9)
		fx.puffs(STATUE+Vector3.UP*.3,14)
		_sparkle(STATUE+Vector3.UP*2.4,12,3.)

## 글이 길어도 동판(60 × 28cm) 안에 여백을 두고 들어간다.
func _engrave(plaque: Label3D, text: String) -> void:
	plaque.text = text
	var wide := FONT.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,-1,plaque.font_size).x
	plaque.pixel_size = minf(.00175,.50/wide)

func _gild(fresh: bool) -> void:
	var root: Node3D = made.statue.get_node("Mount")
	var body: Node3D = root.get_node("Body")
	_engrave(root.get_node("Plaque"),"5,000만 마리\n기념")
	Ground.block_box(STATUE+TAIL,Vector2(.55,.55),0.,.55)
	if not fresh:
		body.scale = Vector3.ONE*2.85
		for mat in _statue_mats:
			mat.set_shader_parameter("gold",1.)
		return
	var tween := create_tween()
	tween.tween_property(body,"scale",Vector3(2.2,1.5,2.2),.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		for mat in _statue_mats:
			mat.set_shader_parameter("gold",1.)
		fx.puffs(STATUE+Vector3.UP*1.2,16,Color("#ffe9a8"))
		for y in [1.5,2.6,3.6]:
			_sparkle(STATUE+Vector3.UP*y,12,3.4))
	tween.tween_property(body,"scale",Vector3.ONE*2.85,.8).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## 가로등 사이의 삼각 깃발
func _bunting(fresh: bool) -> void:
	var root := _root("bunting",Vector3.ZERO)
	var rope := SurfaceTool.new()
	rope.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spots: Array[Transform3D] = []
	for row: Array in STRINGS:
		var a: Vector3 = row[0]
		var b: Vector3 = row[1]
		var sag: float = row[2]
		var length := a.distance_to(b)
		var steps := maxi(6,int(length/.8))
		var last := a
		for i in range(1,steps+1):
			var next := _hang(a,b,sag,float(i)/steps)
			var out := (next-last).cross(Vector3.UP).normalized()*.013
			for w: Vector3 in [out,Vector3.UP*.013]:
				for v: Vector3 in [last-w,last+w,next+w,last-w,next+w,next-w]:
					rope.set_color(Color("#59616b").srgb_to_linear())
					rope.add_vertex(v)
			last = next
		var n := int(length/.46)
		for i in n:
			var u := (i+.5)/n
			var at := _hang(a,b,sag,u)
			var along := (_hang(a,b,sag,minf(1.,u+.02))-_hang(a,b,sag,maxf(0.,u-.02))).normalized()
			spots.append(Transform3D(Basis(along,Vector3.UP,along.cross(Vector3.UP).normalized()),at))
	var line := MeshInstance3D.new()
	line.mesh = rope.commit()
	line.material_override = _paint
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(line)
	var flag := SurfaceTool.new()
	flag.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3(-.17,0,0),Vector3(.17,0,0),Vector3(.085,-.20,0),Vector3(-.17,0,0),Vector3(.085,-.20,0),Vector3(-.085,-.20,0),
			Vector3(-.085,-.20,0),Vector3(.085,-.20,0),Vector3(0,-.40,0)]:
		flag.add_vertex(v)
	_flags = MultiMesh.new()
	_flags.transform_format = MultiMesh.TRANSFORM_3D
	_flags.use_colors = true
	_flags.use_custom_data = true
	_flags.mesh = flag.commit()
	_flags.instance_count = spots.size()
	for i in spots.size():
		_flags.set_instance_transform(i,spots[i])
		_flags.set_instance_color(i,Color(FLAG_COLORS[i%FLAG_COLORS.size()]))
		_flags.set_instance_custom_data(i,Color(fposmod(i*.618,1.),0,0,0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = _flags
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/bunting.gdshader")
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	if fresh:
		_flags.visible_instance_count = 0
		create_tween().tween_property(_flags,"visible_instance_count",spots.size(),1.7)
		for row: Array in STRINGS:
			_sparkle(row[0],4,1.)

static func _hang(a: Vector3, b: Vector3, sag: float, u: float) -> Vector3:
	return a.lerp(b,u)+Vector3.DOWN*sag*4.*u*(1.-u)

## 구청 양옆 하늘의 애드벌룬
func _sky(fresh: bool) -> void:
	var root := _root("sky",Vector3.ZERO)
	for i in 2:
		var side := -1. if i==0 else 1.
		var foot := Vector3(side*15.4,7.6,-26.2)
		var node := Node3D.new()
		node.position = foot
		root.add_child(node)
		var ball := _piece(node,"BalloonA" if i==0 else "BalloonB",Vector3(0,9.6,0),Vector3(0,.35*side,0),Vector3.ONE*1.75)
		_piece(node,"Rod",Vector3(0,3.6,0),Vector3(0,0,PI*.5),Vector3(7.2,.32,.32))
		_piece(node,"Rod",Vector3(0,7.0,.10),Vector3.ZERO,Vector3(1.3,1.,1.))
		_cloth(node,"streamer",Vector2(1.15,5.9),Vector2i(200,1026),
			PackedStringArray([["새들의도시","#d8332f"],["비둘기세상","#1f6fb5"]][i]),Vector3(0,6.98,.10),.16)
		_balloons.append({"node":node,"ball":ball,"foot":foot,"seed":i*2.3})
		if fresh:
			node.position.y = foot.y-9.
			create_tween().tween_property(node,"position:y",foot.y,2.6).set_delay(.3*i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## 해 뜨는 휘장이 왕관 쓴 비둘기로 바뀌고, 간판의 "포" 자리에 "구" 판자가 덧대어진다.
func _crest(fresh: bool) -> void:
	var root := _root("crest",Vector3(0,3.43,-21.24))
	var badge := _sheet(root,"crest",Vector2(2.02,2.02),Vector2i(512,512),PackedStringArray(),Vector3.ZERO)
	var patch := _root("patch",NAME_AT+Vector3(-.79,2.17,.14))
	patch.rotation.z = -.075
	var board := _sheet(patch,"patch",Vector2(1.52,1.52),Vector2i(400,400),PackedStringArray(["구"]),Vector3.ZERO)
	board.position.z = .02
	if fresh:
		badge.scale = Vector3.ONE*.01
		var spin := create_tween().set_parallel()
		spin.tween_property(badge,"scale",Vector3.ONE,.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		spin.tween_property(badge,"rotation:z",0.,.8).from(-PI*2.).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		_sparkle(root.position+Vector3(0,0,.6),14,3.4)
		patch.scale = Vector3.ONE*2.4
		patch.hide()
		var nail := create_tween()
		nail.tween_interval(.9)
		nail.tween_callback(patch.show)
		nail.tween_property(patch,"scale",Vector3.ONE,.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		nail.tween_callback(func() -> void:
			Sfx.play_stamp()
			fx.puffs(patch.position+Vector3(0,0,.4),9))

# ---------------------------------------------------------------------------
# 구청장
# ---------------------------------------------------------------------------
func _mayor_out(fresh: bool) -> void:
	mayor = Mayor.new()
	mayor.name = "Mayor"
	add_child(mayor)
	made["mayor"] = mayor
	mayor.setup("mayor",TERRACE,PI)
	mayor.panic = .35
	mayor.gaze_at = Vector3(0,.5,2.)
	_bubble = Label3D.new()
	_bubble.font = FONT
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.no_depth_test = true
	_bubble.fixed_size = true
	_bubble.font_size = 60
	_bubble.pixel_size = .00066
	_bubble.modulate = Color("#22283a")
	_bubble.outline_modulate = Color("#fffaf0")
	_bubble.outline_size = 34
	_bubble.render_priority = 4
	_bubble.outline_render_priority = 3
	_bubble.hide()
	mayor.add_child(_bubble)
	_bubble.position.y = mayor.tall+.55
	_plea_wait = 1.2 if fresh else 5.
	if fresh:
		mayor.position = TERRACE+Vector3(0,0,-3.4)
		mayor.fly(TERRACE,.75,.9)

func say(words: String, seconds := 3.2) -> void:
	if _bubble==null:
		return
	_bubble.text = words
	_bubble.show()
	_bubble_left = seconds
	_bubble.scale = Vector3.ONE*.4
	create_tween().tween_property(_bubble,"scale",Vector3.ONE,.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## 10억 마리 뒤: 옥상에는 황금 대왕 비둘기, 현수막은 붉은 점령기, 구청장은 광장에서 백기를 흔든다.
func _takeover(fresh: bool) -> void:
	var root := _root("king",ROOF)
	var body := Node3D.new()
	body.rotation.y = PI
	body.scale = Vector3.ONE*5.4
	root.add_child(body)
	_statue_body(body,1.)
	if not made.has("banner"):             # 엔딩을 본 저장을 불러왔다
		_banner(false,IncData.MILESTONES.size()-1)
	var banner: Node3D = made.banner
	for sheet in banner.get_children():
		if sheet.has_meta("cloth"):
			sheet.queue_free()
	var cloth := _cloth(banner,"takeover",BANNER_SIZE,Vector2i(660,896),PackedStringArray(["구구구청"]),Vector3.ZERO,.10)
	cloth.set_meta("cloth",true)
	for x in [-8.9,8.9]:
		var pole := Node3D.new()
		pole.position = Vector3(x,4.6,-22.3)
		root.add_child(pole)
		pole.position -= ROOF
		_piece(pole,"Pole")
		var flag := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(.46,.32)
		plane.subdivide_width = 14
		plane.subdivide_depth = 6
		plane.orientation = PlaneMesh.FACE_Z
		plane.center_offset = Vector3(.23,0,0)
		flag.mesh = plane
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scripts/flag_cloth.gdshader")
		mat.set_shader_parameter("flying",true)
		flag.material_override = mat
		flag.scale = Vector3.ONE*4.4
		flag.position = Vector3(.04,3.8,0)
		pole.add_child(flag)
	if not staged:
		settle_mayor()
	if fresh:
		_pop(root,.05,.9)
		_sparkle(ROOF+Vector3(0,3.,2.),16,6.)

## 말풍선을 치운다.
func hush() -> void:
	_bubble_left = 0.
	if _bubble:
		_bubble.hide()

## 엔딩이 끝나면 더미에서 내려와 계단 옆 제자리로 걸어간다.
func walk_home() -> void:
	staged = false
	mayor.megaphone = 0.
	mayor.shout = 0.
	mayor.tremble = 0.
	mayor.surrender = 1.
	var ease := create_tween().set_parallel()
	for row: Array in [["panic",0.],["glad",1.],["limp",0.],["sprout",0.],["flag_size",1.]]:
		ease.tween_property(mayor,row[0],row[1],.9)
	mayor.stroll(Ground.nearest(STEPS,.3),1.9)

## 항복한 구청장은 계단 옆에 서 있다.
func settle_mayor() -> void:
	if mayor==null:
		return
	mayor.halt()
	mayor.position = Ground.nearest(STEPS,.3)
	mayor.yaw = PI-.35
	mayor.megaphone = 0.
	mayor.shout = 0.
	mayor.panic = 0.
	mayor.glad = 1.
	mayor.surrender = 1.
	mayor.gaze_at = Vector3(0,-99,0)

func find(eye: Vector3, look: Vector3, feet: Vector3) -> Dictionary:
	if made.has("statue") and Vector2(feet.x-STATUE.x,feet.z-STATUE.z).length()<2.9:
		var body := STATUE+Vector3.UP*(1.9 if stage<7 else 2.3)-eye
		var miss := look.cross(body).length()/(.62 if stage<7 else .85)
		if look.dot(body)>0. and miss<1.:
			return {"label":"동상 쓰다듬기","act":_pat,"miss":miss}
	if stage<9 or mayor==null:
		return {}
	var to := mayor.position+Vector3.UP*.95-eye
	if to.length()>3.4 or look.dot(to.normalized())<.90:
		return {}
	return {"label":"구청장과 인사하기","act":_greet,"miss":look.angle_to(to)}

## 동상을 쓰다듬으면 데엥~ 울리고, 둘레의 새들이 좋아한다.
func _pat() -> void:
	var body: Node3D = made.statue.get_node("Mount/Body")
	var size := Vector3.ONE*(1.9 if stage<7 else 2.85)
	body.scale = size*Vector3(1.07,.90,1.07)
	var tween := body.create_tween()
	tween.tween_property(body,"scale",size,.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	Sfx.play_scene("bell",-6.,1. if stage<7 else 1.12)
	fx.hearts(STATUE+Vector3.UP*(2.7 if stage<7 else 3.6),4)
	_sparkle(STATUE+Vector3.UP*(2. if stage<7 else 2.6),8,2.2)
	flock.cheer(STATUE,5.)

func _greet() -> void:
	mayor.hop(.14)
	fx.hearts(mayor.position+Vector3.UP*1.7,5)
	say(THANKS[_plea%THANKS.size()])
	_plea += 1

# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if GameState.paused or GameState.title_active:
		return
	if player.z<-3. and clerks>0:
		_work(delta)
	_air += delta                      # 광장이 멈췄다가 풀려도 풍선이 튀지 않게 제 시계로 흔든다
	var t := _air
	for row in _balloons:
		var node: Node3D = row.node
		node.rotation = Vector3(.035*sin(t*.7+row.seed),0,.045*sin(t*.53+row.seed*1.7))
		row.ball.position.y = 9.6+.12*sin(t*1.1+row.seed)
	if stage>=7:
		_glint -= delta
		if _glint<=0. and player.distance_to(STATUE)<16.:
			_glint = randf_range(.5,1.4)
			fx.spawn(fx.STAR,STATUE+Vector3(randf_range(-.9,.9),randf_range(1.6,3.9),randf_range(.3,.9)),Vector3(0,.12,0),.8,randf_range(.16,.30),Color("#fff2b0"),{"spin":1.4})
	if _bubble_left>0.:
		_bubble_left -= delta
		if _bubble_left<=0.:
			_bubble.hide()
	if mayor!=null and not staged:
		if stage==8:
			_plead(delta)
		elif not mayor.moving():
			mayor.yaw = lerp_angle(mayor.yaw,PI-.35,1.-exp(-delta*5.))
			if not _planted and Vector2(player.x-mayor.position.x,player.z-mayor.position.z).length()>BODY*2.:
				_planted = true
				Ground.block_box(mayor.position,Vector2(BODY,BODY),0.,BODY)
		mayor.advance(delta)

## 발코니에서 이리저리 서성이다 확성기로 애원한다.
func _plead(delta: float) -> void:
	_plea_wait -= delta
	var shouting := _bubble_left>.2
	mayor.megaphone = move_toward(mayor.megaphone,1. if shouting else 0.,delta*4.)
	mayor.shout = move_toward(mayor.shout,1. if _bubble_left>.7 else 0.,delta*7.)
	mayor.gaze_at = Vector3(player.x*.4,.5,player.z)
	_stroll_wait -= delta
	if not mayor.moving():
		mayor.yaw = lerp_angle(mayor.yaw,PI,1.-exp(-delta*6.))
		if not shouting and _stroll_wait<=0. and _plea_wait>3.:
			_stroll_wait = randf_range(3.,6.)
			mayor.stroll(TERRACE+Vector3(randf_range(-1.2,1.8),0,0))
	if _plea_wait<=0. and not mayor.moving():
		_plea_wait = randf_range(15.,24.)
		say(PLEAS[_plea%PLEAS.size()],3.4)
		_plea += 1
