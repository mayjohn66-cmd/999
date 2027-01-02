extends RefCounted
## 셰이더는 물건을 처음 그리는 순간에 만들어지고 그동안 화면이 멈춘다. 첫 투척, 첫 손님, 첫 피버, 첫 Q에서 멈칫하지 않도록
## 시작 화면(boot.gd) 뒤에서 한 번씩 그려 둔다. 눈에 보이는 광장은 boot.gd의 _unveil이 먼저 나눠 그린다.
## 광장에 이미 있는 것은 숨어 있어도 저절로 찾아낸다. 나중에야 만드는 것만 아래에 적는다 (scripts/ 아래의 셰이더 이름).
const LATER: Array[String] = ["bread_beam","strike_target","strike_fire","strike_wave","strike_wake","strike_glint",
	"strike_ink","strike_warning","strike_paving","facet","bread_glow","aura_wheat","aura_light",    # 궤도 바게트
	"mayor","clay","clay_eye","flag_cloth","cloth_print","fur","fur_line","swarm_ceiling"]           # 시장님, 축하 장식, 이웃, 엔딩
const LATER_MANY: Array[String] = ["facet","aura_sparks","strike_boards","bunting"]                  # 여러 개를 한 번에 그리는 것
const LATER_FLAT: Array[String] = ["strike_flash","strike_pressure"]                                 # 화면에 덧씌우는 것
const Actor = preload("res://scripts/model_actor.gd")
const Feathers = preload("res://scripts/flight_feathers.gd")
const Talk = preload("res://scripts/ui/npc_talk.gd")
const CRUMBS = preload("res://assets/models/baits/long/orbit_crumbs.scn")

const BATCH := 6           # 한 프레임에 찍는 점. 막대와 문구가 계속 움직이게 나눈다
const ROW := 24

var _dots: Array[Node] = []
var _known := {}

static func run(game: Node, page: Control) -> void:
	var tour: RefCounted = new()
	tour._things(game)
	tour._screens(game)
	await tour._draw(game,page)
	await game.orbital.rehearse()
	await Talk.rehearse(page)

func _things(game: Node) -> void:
	for path in LATER:
		_dot(_paint(path),false)
	for path in LATER_MANY:
		_dot(_paint(path),true)
	for shader: Shader in Actor.shaders():             # 찾아오는 동물과 펼친 날개
		var coat := ShaderMaterial.new()
		coat.shader = shader
		_dot(coat,false)
	_dot(Feathers.coat(),false)
	for thing: GeometryInstance3D in game.find_children("*","GeometryInstance3D",true,false):
		if thing.get_viewport()==game.get_viewport():  # 작은 무대는 햇빛이 달라 셰이더가 따로 만들어진다
			_dress(thing,[thing is MultiMeshInstance3D])
	for bait in IncData.BAITS:                         # 손에 들고 던지는 먹이
		for piece in [true,false]:
			var bit := MeshInstance3D.new()
			SwarmSim.dress_piece(bit,bait.id,piece)
			_dress(bit,[false,true])
			bit.free()
	_dot(ToonFactory.make_toon_mat(Color.WHITE,.004),true)    # 빵가루
	var loaf := CRUMBS.instantiate()                   # 부서지는 바게트의 속살
	for chunk: MeshInstance3D in loaf.find_children("*","MeshInstance3D"):
		_dress(chunk,[false])
	loaf.free()

func _paint(path: String) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://scripts/%s.gdshader"%path)
	return paint

func _dress(thing: GeometryInstance3D, ways: Array) -> void:
	var paints: Array = [thing.material_overlay,thing.material_override]
	var mesh: Mesh = thing.multimesh.mesh if thing is MultiMeshInstance3D and thing.multimesh else thing.get("mesh")
	for i in (mesh.get_surface_count() if mesh else 0):
		paints.append(thing.get_active_material(i) if thing is MeshInstance3D else mesh.surface_get_material(i))
	for paint: Material in paints:
		for many: bool in ways:
			_dot(paint,many)

func _first(paint: Material, way: int) -> bool:
	if paint==null or (paint is ShaderMaterial and paint.shader==null):
		return false
	var key := [_look(paint),way]
	if _known.has(key):
		return false
	_known[key] = true
	return true

## 이것이 같은 재질은 같은 셰이더를 쓴다. 표준 재질은 켜고 끈 것만 셰이더를 바꾸고, 색과 그림은 상관없다.
func _look(paint: Material) -> Array:
	var look := []
	if paint is ShaderMaterial:
		look.append(paint.shader)
	else:
		for one: Dictionary in paint.get_property_list():
			if one.type==TYPE_BOOL or one.type==TYPE_INT:
				look.append(paint.get(one.name))
	if paint.next_pass:
		look.append(_look(paint.next_pass))
	return look

func _dot(paint: Material, many: bool) -> void:
	if not _first(paint,int(many)):
		return
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE*.003
	mesh.material = paint
	var bit: GeometryInstance3D
	if many:
		bit = MultiMeshInstance3D.new()
		bit.multimesh = MultiMesh.new()
		bit.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		bit.multimesh.use_colors = true
		bit.multimesh.use_custom_data = true
		bit.multimesh.mesh = mesh
		bit.multimesh.instance_count = 1
		bit.multimesh.set_instance_transform(0,Transform3D.IDENTITY)
	else:
		bit = MeshInstance3D.new()
		bit.mesh = mesh
	var at := _dots.size()
	bit.position = Vector3((at%ROW-ROW*.5)*.01,(at/ROW-4)*.01,-.4)
	_dots.append(bit)

func _screens(game: Node) -> void:
	var paints: Array = LATER_FLAT.map(_paint)
	for item: CanvasItem in game.find_children("*","CanvasItem",true,false):
		paints.append(item.material)
	for paint: Material in paints:
		if _first(paint,2):
			var bit := ColorRect.new()
			bit.color = Color(1,1,1,0)
			bit.size = Vector2.ONE*2.
			bit.show_behind_parent = true              # 시작 화면의 그림 뒤
			bit.material = paint
			_dots.append(bit)

func _draw(game: Node, page: Control) -> void:
	var camera := game.get_viewport().get_camera_3d()
	for i in _dots.size():
		(page if _dots[i] is Control else camera).add_child(_dots[i])
		if i%BATCH==BATCH-1:
			await game.get_tree().process_frame
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	for bit in _dots:
		bit.queue_free()
