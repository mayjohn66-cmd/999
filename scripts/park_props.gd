extends Node3D

## Static GLBs face +Z. Bake their nested transforms once, then instance the
## mesh parts. Embedded cameras, lights and animation players stay out of play.
const Layout = preload("res://scripts/plaza_layout.gd")
const DefaultModels = preload("res://assets/models/park/gupo_props.glb")

const CAR_COLOURS := [Color.WHITE,Color("#a5c7dd"),Color("#f7cfc4"),Color("#f3d98a"),Color("#b4dccb")]
const CONTACT := {
	"bench": Vector2(2.9,1.54), "car_compact": Vector2(2.20,3.28),
	"lamppost": Vector2(.84,.72), "tree_round": Vector2(1.61,1.64),
	"bush_cluster": Vector2(1.44,1.39), "trash_bin": Vector2(.91,.86), "vending": Vector2(1.5,1.24), "statue_pigeon": Vector2(2.58,2.58)
}

var _paint: ShaderMaterial
var _leaves := ShaderMaterial.new()
var _painted: Array[ShaderMaterial] = []
var _statue: Array
var _crest: Array[MultiMeshInstance3D] = []
var _gold: Material
var sources := {}
var _touchable := {}               # 종류 → [[MultiMesh, 부품 위치]]
var _parts := {}                   # 종류 → 부품 메쉬
var _poses := {}                   # 종류 → 놓인 자리
var _shaking: Array[Dictionary] = []

func build(paint: ShaderMaterial, directory := Layout.PARK) -> void:
	_paint = paint
	_leaves.shader = preload("res://scripts/plaza_tree.gdshader")
	_painted.append(_leaves)
	# Keep the ink of the original wings on the victory medallion. The
	# double-sided faces must share a palette even with mirrored normals.
	var medal := Shader.new()
	medal.code = """
shader_type spatial;
render_mode cull_disabled, unshaded;
void fragment() {
	float light = dot(COLOR.rgb,vec3(.30,.55,.15));
	vec3 autumn = mix(vec3(.49,.24,.08),vec3(1.,.77,.19),smoothstep(.02,.39,light));
	autumn = mix(autumn,vec3(1.,.94,.61),smoothstep(.56,.98,light));
	ALBEDO = OUTPUT_IS_SRGB ? autumn : pow(autumn,vec3(2.2));
}
"""
	_gold = ShaderMaterial.new()
	_gold.shader = medal
	var defaults := DefaultModels.instantiate()
	var points := Layout.placements()
	for id: String in Layout.ITEMS:
		var path := directory+"park_"+id+".glb"
		var parts: Array = []
		if ResourceLoader.exists(path,"PackedScene"):
			parts = _import(load(path),Layout.ITEMS[id])
		if parts.is_empty():
			var mesh: MeshInstance3D = defaults.get_node(NodePath(id))
			parts = [[mesh.mesh,mesh.transform,[]]]
			sources[id] = "fallback"
		else:
			sources[id] = path
		_parts[id] = parts
		if id=="statue_pigeon":
			_statue = parts
		else:
			_place(self,id,parts,points[id])
	defaults.free()

func _collect(node: Node, parent: Transform3D, parts: Array) -> void:
	var tr := parent
	if node is Node3D:
		if not node.visible:
			return
		tr *= node.transform
	if node is MeshInstance3D and node.mesh and node.mesh.get_surface_count()>0:
		var materials := []
		for i in node.mesh.get_surface_count():
			materials.append(node.get_active_material(i))
		parts.append([node.mesh,tr,materials])
	for child in node.get_children():
		_collect(child,tr,parts)

func _import(scene: PackedScene, height: float) -> Array:
	if not scene or not scene.can_instantiate():
		return []
	var source := scene.instantiate()
	var parts := []
	_collect(source,Transform3D.IDENTITY,parts)
	source.free()
	if parts.is_empty():
		return []
	var bounds: AABB = parts[0][1]*parts[0][0].get_aabb()
	for part in parts:
		bounds = bounds.merge(part[1]*part[0].get_aabb())
	if not bounds.is_finite() or bounds.size.y < .0001:
		return []
	var pivot := bounds.get_center()
	pivot.y = bounds.position.y
	var ratio := height/bounds.size.y
	var normalize := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*ratio),-pivot*ratio)
	for part in parts:
		part[1] = normalize*part[1]
	return parts

func set_light(tint: Color) -> void:
	_paint.set_shader_parameter("tint",tint)
	for mat in _painted:
		mat.set_shader_parameter("tint",tint)

func _albedo(id: String, material: BaseMaterial3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/plaza_prop.gdshader")
	mat.set_shader_parameter("paint",material.albedo_texture)
	mat.set_shader_parameter("foliage",id in ["tree_round","bush_cluster"])
	mat.set_shader_parameter("vehicle",id=="car_compact")
	mat.set_shader_parameter("tree",id=="tree_round")
	mat.set_shader_parameter("wood",id=="bench")
	mat.set_shader_parameter("bin",id=="trash_bin")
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
		var mesh: Mesh = part[0]
		var generated: bool = part[2].is_empty()
		if not generated and mesh is ArrayMesh:
			# Override only our private copy. Never recolour the imported resource.
			mesh = mesh.duplicate()
			for i in part[2].size():
				var mat: Material = part[2][i]
				if mat is BaseMaterial3D and mat.resource_name=="GupoPaint" and id!="statue_pigeon":
					mat = _albedo(id,mat)
				elif mat is BaseMaterial3D and not mat.albedo_texture and (mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_COLOR):
					mat = _leaves if id=="tree_round" else _paint
				elif batch.use_colors and mat is BaseMaterial3D:
					mat = mat.duplicate()
					mat.vertex_color_use_as_albedo = true
				mesh.surface_set_material(i,mat)
		batch.mesh = mesh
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
		if generated:
			model.material_override = _paint
		root.add_child(model)
		if id=="emblem_crest":
			_crest.append(model)
	if CONTACT.has(id):
		var shade := _ground_contacts(root,id,placements)
		if key!=id:                # 움직이는 것은 그늘도 함께 움직인다
			_touchable[key].append([shade,Transform3D(Basis.IDENTITY,Vector3.UP*.009)])

## 길 위를 움직이는 같은 소품 여러 개. 돌려받은 [[MultiMesh, 부품 위치]]로 매 프레임 자리를 옮긴다.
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
	batch.mesh = plane
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i].translated(Vector3.UP*.009))
	var patch := MultiMeshInstance3D.new()
	patch.multimesh = batch
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(patch)
	return batch

## 건드린 소품이 잠깐 덜컹거린다.
func nudge(id: String, index: int, amount := 1.) -> void:
	if _touchable.has(id):
		_shaking.append({"id":id,"index":index,"t":0.,"amount":amount})
		set_process(true)

func _ready() -> void:
	set_process(false)

func _process(delta: float) -> void:
	for i in range(_shaking.size()-1,-1,-1):
		var s := _shaking[i]
		s.t += delta
		var left := maxf(0.,1.-s.t/.55)
		var tilt: float = sin(s.t*38.)*.055*left*left*s.amount
		var pose: Transform3D = _poses[s.id][s.index]
		var squash: float = 1.+.05*sin(s.t*30.)*left*left*s.amount
		var moved := pose*Transform3D(Basis(Vector3.FORWARD,tilt)*Basis(Vector3.RIGHT,tilt*.6)*Basis.IDENTITY.scaled(Vector3(1./squash,squash,1./squash)),Vector3.ZERO)
		for part: Array in _touchable[s.id]:
			(part[0] as MultiMesh).set_instance_transform(s.index,(moved if left>0. else pose)*part[1])
		if left<=0.:
			_shaking.remove_at(i)
	if _shaking.is_empty():
		set_process(false)

func monument(parent: Node3D) -> void:
	_place(parent,"statue_pigeon",_statue,[[Vector3(0,Layout.FLOOR,0),0]])

func crown(active: bool) -> void:
	for model in _crest:
		model.material_override = _gold if active else (_paint if sources.emblem_crest=="fallback" else null)
