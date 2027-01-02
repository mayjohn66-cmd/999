extends Node3D

## 광장에 선 물건들. 파일은 앞이 +Z이고 부품과 색으로 나뉘어 있다. 불러올 때 한 덩어리로 묶어(low_poly.gd) 종류마다 한 번에 그린다.
const LowPoly = preload("res://scripts/low_poly.gd")
const Layout = preload("res://scripts/plaza_layout.gd")
const DefaultModels = preload("res://assets/models/park/gupo_props.glb")
const HOLED = preload("res://scripts/strike_paving.gdshader")

const CAR_COLOURS := [Color.WHITE,Color("#a5c7dd"),Color("#f7cfc4"),Color("#f3d98a"),Color("#b4dccb")]
const CONTACT := {
	"bench": Vector2(2.9,1.54), "car_compact": Vector2(2.20,3.28),
	"lamppost": Vector2(.84,.72), "tree_round": Vector2(1.61,1.64),
	"bush_cluster": Vector2(1.44,1.39), "trash_bin": Vector2(1.34,.94), "vending": Vector2(1.6,1.24),
	"fountain": Vector2(4.0,3.9), "mailbox": Vector2(.86,.80), "bus_stop": Vector2(3.9,2.5), "bus_sign": Vector2(.86,.82),
	"nopigeon_sign": Vector2(.66,.66)
}
## 한 자리에만 서고 옆모습이 잘 보이는 물건은 세우는 각도(plaza_layout.gd)에 맞춰 그늘을 준다. 나머지는 앞을 +Z로 둔 채로 준다.
const TURNED := {"vending":-90.,"fountain":-90.}

var _paint: ShaderMaterial
var paving := ShaderMaterial.new()   # 광장별로 분리한 세 발의 착탄 구멍
var _pits := {}                    # 뚫려 있는 구멍
var _leaves := ShaderMaterial.new()
var _painted: Array[ShaderMaterial] = []
var _touchable := {}               # 종류 → [[MultiMesh, 덩어리의 자리]]
var _parts := {}                   # 종류 → 덩어리 [[메쉬, 자리, 갈래, 재질]]
var _poses := {}                   # 종류 → 놓인 자리
var _contacts := {}                # 지면에 남는 그늘. 공중에 뜨면 옅어진다
var _water: Array[MeshInstance3D] = []
var _shaking: Array[Dictionary] = []

func build(paint: ShaderMaterial, directory := Layout.PARK) -> void:
	_paint = paint
	paving.shader = paint.shader
	_painted.append(paving)
	_leaves.shader = preload("res://scripts/plaza_tree.gdshader")
	_painted.append(_leaves)
	var defaults := DefaultModels.instantiate()
	var points := Layout.placements()
	for id: String in Layout.ITEMS:
		var path := directory+"park_"+id+".glb"
		var parts: Array = []
		if ResourceLoader.exists(path,"PackedScene"):
			parts = _import(load(path),Layout.ITEMS[id],LowPoly.SUN.rotated(Vector3.UP,-deg_to_rad(TURNED.get(id,0.))))
		if parts.is_empty():
			var mesh: MeshInstance3D = defaults.get_node(NodePath(id))
			parts = [[mesh.mesh,mesh.transform,"paint",null]]
		_parts[id] = parts
		_place(self,id,parts,points[id])
	for spot: Array in points.fountain:
		var water := preload("res://scripts/plaza_fountain.gd").new(paint)
		water.position = spot[0]
		_water.append(water)
		_painted.append_array(water.materials())
		add_child(water)
	defaults.free()

## 부품으로 나뉜 파일을 덩어리로 묶고, 바닥 한가운데에 맞춰 배치표의 키로 세운다 → [[메쉬, 자리, 갈래, 그림이 붙은 재질]]
func _import(scene: PackedScene, height: float, sun: Vector3) -> Array:
	if not scene or not scene.can_instantiate():
		return []
	var source := scene.instantiate()
	var skins: Array = LowPoly.weld(source,sun)[0].skins
	source.free()
	if skins.is_empty():
		return []
	var bounds: AABB = skins[0].mesh.get_aabb()
	for skin: Dictionary in skins:
		bounds = bounds.merge(skin.mesh.get_aabb())
	if not bounds.is_finite() or bounds.size.y < .0001:
		return []
	var pivot := bounds.get_center()
	pivot.y = bounds.position.y
	var ratio := height/bounds.size.y
	var normalize := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*ratio),-pivot*ratio)
	return skins.map(func(skin: Dictionary) -> Array: return [skin.mesh,normalize,skin.kind,skin.art])

## 착탄 구멍 하나를 뚫거나 메운다(반경 0): 중심 xz, 지면 높이, 반경.
## 구멍을 셈하는 바닥은 화면 한 장을 8% 늦추므로 하나라도 뚫려 있는 동안만 그 셰이더로 그린다.
func pierce(slot: StringName, pit: Vector4) -> void:
	paving.set_shader_parameter(slot,pit)
	if pit.w>0.:
		_pits[slot] = true
	else:
		_pits.erase(slot)
	var shader: Shader = _paint.shader if _pits.is_empty() else HOLED
	if paving.shader!=shader:
		paving.shader = shader

func set_light(tint: Color) -> void:
	RenderingServer.global_shader_parameter_set("plaza_tint",tint)       # 살포기(facet.gdshader)
	_paint.set_shader_parameter("tint",tint)
	for mat in _painted:
		mat.set_shader_parameter("tint",tint)

## 그림이 붙은 부품은 칠한 그대로 보인다.
func _albedo(id: String, material: BaseMaterial3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/plaza_prop.gdshader")
	mat.set_shader_parameter("paint",material.albedo_texture)
	mat.set_shader_parameter("vehicle",id=="car_compact")
	return _lit(mat)

## 정류장의 유리와 분수대의 물낯
func _clear(kind: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/fountain_pool.gdshader") if kind=="water" else preload("res://scripts/entrance_glass.gdshader")
	return _lit(mat)

## 덩어리에 입힐 재질. 갈래(kind)와 그림이 붙은 재질(art)은 low_poly.gd가 알려 준다.
func skin(id: String, kind: String, art: BaseMaterial3D) -> ShaderMaterial:
	match kind:
		"paint":
			return _leaves if id=="tree_round" else _paint
		"art":
			return _albedo(id,art)
	return _clear(kind)

## 하늘의 빛깔을 함께 받는다.
func _lit(mat: ShaderMaterial) -> ShaderMaterial:
	if _paint.get_shader_parameter("tint") is Color:
		mat.set_shader_parameter("tint",_paint.get_shader_parameter("tint"))
	_painted.append(mat)
	return mat

func _place(parent: Node3D, id: String, parts: Array, points: Array, key := "") -> void:
	if key=="":
		key = id
	var root := Node3D.new()
	root.name = key
	parent.add_child(root)
	var placements: Array[Transform3D] = []
	for p in points:
		placements.append(Transform3D(Basis(Vector3.UP,deg_to_rad(p[1])),p[0]))
	for part in parts:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = id=="car_compact"
		batch.instance_count = points.size()
		batch.mesh = part[0]
		for j in placements.size():
			batch.set_instance_transform(j,placements[j]*part[1])
			if batch.use_colors:
				batch.set_instance_color(j,CAR_COLOURS[j%CAR_COLOURS.size()].srgb_to_linear())
		var model := MultiMeshInstance3D.new()
		model.multimesh = batch
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not _touchable.has(key):
			_touchable[key] = []
			_poses[key] = placements
		_touchable[key].append([batch,part[1]])
		model.material_override = skin(id,part[2],part[3])
		root.add_child(model)
	if CONTACT.has(id):
		var shade := _ground_contacts(root,id,placements)
		if key!=id:                # 움직이는 것은 그늘도 함께 움직인다
			_touchable[key].append([shade,Transform3D(Basis.IDENTITY,Vector3.UP*.009)])
		else:
			_contacts[id] = shade

## 길 위를 움직이는 같은 소품 여러 개. 돌려받은 [[MultiMesh, 덩어리의 자리]]로 매 프레임 자리를 옮긴다.
func fleet(parent: Node3D, id: String, many: int, key: String) -> Array:
	var points: Array = []
	for i in many:
		points.append([Vector3(0,-9,0),0])
	_place(parent,id,_parts[id],points,key)
	return _touchable[key]

# Keep soft contact patches instanced. Local coordinates follow the seat
# feet and wheel tracks instead of darkening the whole bounding rectangle.
func _ground_contacts(root: Node3D, id: String, poses: Array[Transform3D]) -> MultiMesh:
	var plane := PlaneMesh.new()
	plane.size = CONTACT[id]
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/park_contact.gdshader")
	mat.set_shader_parameter("span",plane.size)
	mat.set_shader_parameter("feet",Vector2(.99,.33) if id=="bench" else (Vector2(.56,.8) if id=="car_compact" else Vector2.ZERO))
	plane.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = plane
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i].translated(Vector3.UP*.009))
	var patch := MultiMeshInstance3D.new()
	patch.multimesh = batch
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(patch)
	return batch

## 전체 배치 중 충격을 받는 소품만 넘긴다. 도로 위 차량과 건물의 장식은 제외한다.
func add_to_wave(wave: RefCounted) -> void:
	for id: String in _contacts:
		var poses: Array = _poses[id]
		for i in poses.size():
			wave.add_prop(id,i,poses[i].origin)

## 월드 축 기준으로 뿌리에서 기울인다. 매번 원본에서 출발해 여러 번 맞아도 자리가 어긋나지 않는다.
func wave_pose(id: String, index: int, rotation: Basis, height: float) -> void:
	var pose: Transform3D = _poses[id][index]
	pose.basis = rotation*pose.basis
	pose.origin.y += height
	_apply(id,index,pose)
	if id=="fountain":
		_water[index].position = pose.origin
	if id!="tree_round":
		_contacts[id].set_instance_custom_data(index,Color(height,0.,0.,1.))

func _apply(id: String, index: int, pose: Transform3D) -> void:
	for part: Array in _touchable[id]:
		(part[0] as MultiMesh).set_instance_transform(index,pose*part[1])

## 건드린 소품이 잠깐 덜컹거린다.
func nudge(id: String, index: int, amount := 1.) -> void:
	if _touchable.has(id):
		_shaking.append({"id":id,"index":index,"t":0.,"amount":amount})
		set_process(true)

func _ready() -> void:
	set_process(false)

func _process(delta: float) -> void:
	if GameState.paused:
		return
	for i in range(_shaking.size()-1,-1,-1):
		var s := _shaking[i]
		s.t += delta
		var left := maxf(0.,1.-s.t/.55)
		var tilt: float = sin(s.t*38.)*.055*left*left*s.amount
		var pose: Transform3D = _poses[s.id][s.index]
		var squash: float = 1.+.05*sin(s.t*30.)*left*left*s.amount
		var moved := pose*Transform3D(Basis(Vector3.FORWARD,tilt)*Basis(Vector3.RIGHT,tilt*.6)*Basis.IDENTITY.scaled(Vector3(1./squash,squash,1./squash)),Vector3.ZERO)
		_apply(s.id,s.index,moved if left>0. else pose)
		if left<=0.:
			_shaking.remove_at(i)
	if _shaking.is_empty():
		set_process(false)
