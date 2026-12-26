extends RefCounted
## 쥐와 고양이 모델에 입히는 털. 모델은 두 개지만 털색과 몸집, 소품으로 서로 다른 동물이 된다.
## 이웃 셋(요리사 쥐, 고등어, 삼색이)의 모습이고, 아직 모델이 없는 포유류의 임시 모습이다 (companion_cast.gd).
## 뼈 크기만 바꾸므로 달리기·먹기·그루밍 동작은 그대로 쓴다.

const FUR := preload("res://scripts/fur.gdshader")
const LINE := preload("res://scripts/fur_line.gdshader")
## [줄무늬, 바탕, 배, 무늬 a, 무늬 b, 무늬 종류]
const COATS := {
	"rat_base": ["#5f6470","#8b8f9a","#c9c6c4","","",0],
	"rat_hamster": ["#c9702c","#ea9a47","#fff3df","#a9561f","",3],
	"rat_shrew": ["#3b2e2a","#5f4a40","#a48f80","","",0],
	"rat_chef": ["#a59683","#d9ccb8","#fbf5e9","","",0],
	"rat_chipmunk": ["#4a2c1c","#b8743a","#f3dfc0","#5a3622","",3],
	"rat_squirrel": ["#26262b","#4c4c55","#d9d6d2","","",0],
	"rat_hedgehog": ["#4a3a30","#8a7058","#f0ddc2","","",0],
	"cat_base": ["#434852","#98a0ab","#f4f3f0","","",0],
	"cat_cheese": ["#c96a22","#f0a04a","#fff4e2","","",0],
	"cat_raccoon": ["#2b2724","#857a6b","#d9cfbf","","#1f1b1a",2],
	"cat_calico": ["#e9e3da","#fbf7f0","#ffffff","#e2812f","#2e2a2d",1],
	"cat_dog": ["#c98a45","#dba45c","#f7e6c8","","",0],
	"cat_rabbit": ["#e6e2de","#f7f5f2","#ffffff","","",0],
	"cat_raccoondog": ["#3a2a20","#a07c58","#e2c9a4","","#241a16",2],
	"cat_otter": ["#4d3527","#7a5740","#dcc3a5","","",0],
	"cat_fox": ["#c4501c","#e0702c","#fff3e4","","",0],
	"cat_redpanda": ["#5a2214","#b5482a","#f3dcc4","","#2b1712",2],
}
const RANGE := {"rat": Vector4(.47,.60,.69,.77), "cat": Vector4(.60,.69,.75,.84)}
## 뼈 크기 (가로, 세로, 앞뒤). 몸통을 키우면 머리와 다리도 같이 커져서 거꾸로 되돌린다.
const SHAPES := {
	"rat_hamster": {"Spine": Vector3(1.24,1.10,.94), "EarL": Vector3.ONE*.66, "EarR": Vector3.ONE*.66, "Tail0": Vector3.ONE*.06},
	"rat_shrew": {"Spine": Vector3(.86,.88,1.12), "EarL": Vector3.ONE*.5, "EarR": Vector3.ONE*.5, "Tail0": Vector3.ONE*.8},
	"rat_chef": {"Spine": Vector3(1.10,1.06,1.02)},
	"cat_cheese": {"Spine": Vector3(1.42,1.16,1.03), "Tail0": Vector3(.8,.9,.9)},
	"cat_raccoon": {"Spine": Vector3(1.20,1.0,1.0), "Tail0": Vector3(1.7,.92,1.55), "EarL": Vector3.ONE*.78, "EarR": Vector3.ONE*.78},
	"cat_calico": {"Spine": Vector3(1.12,1.06,1.03)},
	"rat_chipmunk": {"Spine": Vector3(1.05,1.0,.96), "EarL": Vector3.ONE*.7, "EarR": Vector3.ONE*.7, "Tail0": Vector3(2.4,2.4,1.)},
	"rat_squirrel": {"EarL": Vector3(.7,1.25,.7), "EarR": Vector3(.7,1.25,.7), "Tail0": Vector3(3.2,3.2,1.1)},
	"rat_hedgehog": {"Spine": Vector3(1.34,1.16,.90), "EarL": Vector3.ONE*.55, "EarR": Vector3.ONE*.55, "Tail0": Vector3.ONE*.06},
	"cat_dog": {"Spine": Vector3(1.10,1.04,1.02), "EarL": Vector3(1.1,.8,1.), "EarR": Vector3(1.1,.8,1.), "Tail0": Vector3(1.15,1.,1.15)},
	"cat_rabbit": {"Spine": Vector3(1.16,1.08,.94), "EarL": Vector3(.8,2.5,.8), "EarR": Vector3(.8,2.5,.8), "Tail0": Vector3(1.5,.16,1.5)},
	"cat_raccoondog": {"Spine": Vector3(1.26,1.02,1.0), "Tail0": Vector3(1.6,.70,1.5), "EarL": Vector3.ONE*.7, "EarR": Vector3.ONE*.7},
	"cat_otter": {"Spine": Vector3(1.0,.92,1.08), "Tail0": Vector3(1.8,.8,1.2), "EarL": Vector3.ONE*.42, "EarR": Vector3.ONE*.42},
	"cat_fox": {"Spine": Vector3(.94,.96,1.0), "Tail0": Vector3(2.3,1.05,2.0), "EarL": Vector3(1.05,1.35,1.), "EarR": Vector3(1.05,1.35,1.)},
	"cat_redpanda": {"Spine": Vector3(1.22,1.02,1.0), "Tail0": Vector3(1.9,1.02,1.7), "EarL": Vector3(1.1,.95,1.), "EarR": Vector3(1.1,.95,1.)},
}

static var _meshes := {}
static var _skins := {}

## 뼈가 움직여도 무늬가 따라가도록 처음 자리를 정점에 적어 둔다.
static func _with_rest(species: String, mesh: Mesh) -> ArrayMesh:
	if not _meshes.has(species):
		var arrays := mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var rest := PackedFloat32Array()
		rest.resize(points.size()*3)
		for i in points.size():
			rest[i*3] = points[i].x
			rest[i*3+1] = points[i].y
			rest[i*3+2] = points[i].z
		arrays[Mesh.ARRAY_CUSTOM0] = rest
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},
			Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		out.custom_aabb = mesh.get_aabb()
		_meshes[species] = out
	return _meshes[species]

static func _skin(id: String, art: Texture2D) -> ShaderMaterial:
	if not _skins.has(id):
		var coat: Array = COATS[id]
		var mat := ShaderMaterial.new()
		mat.shader = FUR
		mat.set_shader_parameter("art",art)
		for i in 5:
			if coat[i]!="":
				mat.set_shader_parameter(["stripe","base","belly","patch_a","patch_b"][i],Color(coat[i]))
		mat.set_shader_parameter("mark",coat[5])
		mat.set_shader_parameter("range",RANGE[id.get_slice("_",0)])
		var line := ShaderMaterial.new()
		line.shader = LINE
		line.set_shader_parameter("stub_tail",id in ["rat_hamster","rat_hedgehog"])
		mat.next_pass = line
		_skins[id] = mat
	return _skins[id]

static func dress(actor: Node3D, id: String) -> void:
	if not COATS.has(id):
		return
	var species := id.get_slice("_",0)
	var skeleton: Skeleton3D = actor.find_children("*","Skeleton3D",true,false)[0]
	for body: MeshInstance3D in skeleton.find_children("*","MeshInstance3D",false,false):
		var from := body.get_active_material(0) as BaseMaterial3D
		var art := from.albedo_texture if from else null
		body.mesh = _with_rest(species,body.mesh)
		body.material_override = _skin(id,art)
	var shape: Dictionary = SHAPES.get(id,{})
	for bone: String in shape:
		skeleton.set_bone_pose_scale(skeleton.find_bone(bone),shape[bone])
	if shape.has("Spine"):
		var undo: Vector3 = Vector3.ONE/(shape.Spine as Vector3)
		for bone in ["Head","FrontL","FrontR","RearL","RearR"]:
			skeleton.set_bone_pose_scale(skeleton.find_bone(bone),undo*(1.06 if bone=="Head" else 1.))
	match id:
		"rat_shrew":
			_snout(actor)
		"rat_chef":
			_chef(actor)
		"cat_calico":
			_scarf(skeleton,"cat","#d5342f")
		"cat_cheese":
			_bell(skeleton,"cat","#2f8f6b")

static func _clay(color: String) -> StandardMaterial3D:
	return ToonFactory.make_toon_mat(Color(color),.008)

static func _ball(parent: Node3D, r: float, color: String, at: Vector3, size := Vector3.ONE) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = r
	ball.height = r*2
	ball.radial_segments = 20
	ball.rings = 10
	return ToonFactory._add_mesh(parent,ball,_clay(color),at,size)

## 땃쥐: 길고 뾰족한 코와 분홍 코끝, 수염
static func _snout(actor: Node3D) -> void:
	var head: Node3D = actor.get_meta("skull")
	var cone := CylinderMesh.new()
	cone.top_radius = .022
	cone.bottom_radius = .15
	cone.height = .25
	cone.radial_segments = 18
	ToonFactory._add_mesh(head,cone,_clay("#6b5447"),Vector3(-.035,.045,-.47),Vector3(1,1,.86),Vector3(-94,0,0))
	_ball(head,.036,"#e88f8c",Vector3(-.035,.055,-.60))
	for side in [-1,1]:
		for k in 2:
			var hair := CylinderMesh.new()
			hair.top_radius = .002
			hair.bottom_radius = .005
			hair.height = .26
			hair.radial_segments = 5
			ToonFactory._add_mesh(head,hair,ToonFactory.make_toon_mat(Color("#e8ded2"),0.),
				Vector3(-.035+side*.16,.05-.03*k,-.48),Vector3.ONE,Vector3(0,side*(16-9*k),-side*(82+13*k)))

## 요리사 쥐: 하얀 요리 모자와 빨간 목수건
static func _chef(actor: Node3D) -> void:
	var head: Node3D = actor.get_meta("skull")
	var hat := Node3D.new()
	hat.position = Vector3(-.03,.36,-.20)
	hat.rotation_degrees = Vector3(-10,0,7)
	head.add_child(hat)
	var band := CylinderMesh.new()
	band.top_radius = .185
	band.bottom_radius = .175
	band.height = .17
	band.radial_segments = 24
	ToonFactory._add_mesh(hat,band,_clay("#ffffff"),Vector3(0,.05,0))
	for i in 5:
		var a := TAU*i/5.
		_ball(hat,.135,"#ffffff",Vector3(cos(a)*.125,.215,sin(a)*.125))
	_ball(hat,.16,"#ffffff",Vector3(0,.28,0))
	# 쥐는 목이 없어서 목에 두르지 않고 턱 밑에 나비 모양으로 맨다.
	var skeleton: Skeleton3D = actor.find_children("*","Skeleton3D",true,false)[0]
	var tie := _pin(skeleton,"Head",Vector3(-.035,.335,-.452))
	var wing := PrismMesh.new()
	wing.size = Vector3(.15,.13,.05)
	for side in [-1,1]:
		ToonFactory._add_mesh(tie,wing,_clay("#d5342f"),Vector3(side*.075,0,.012),Vector3.ONE,Vector3(0,side*-16,side*90))
	_ball(tie,.036,"#b3241f",Vector3(0,0,-.012),Vector3(.9,1.1,.8))

static func _socket(skeleton: Skeleton3D, bone: String) -> BoneAttachment3D:
	var node := BoneAttachment3D.new()
	skeleton.add_child(node)
	node.bone_name = bone
	node.transform = skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	return node

## 처음 자세의 한 점에 소품을 단다.
static func _pin(skeleton: Skeleton3D, bone: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse()*at
	_socket(skeleton,bone).add_child(node)
	return node

## 목둘레. 목을 비스듬히 자른 단면에 맞춘 고리라서 몸에 파묻히거나 뜨지 않는다.
const NECK := {
	"cat": {"at": Vector3(-.043,.473,-.292), "tilt": -50., "half": Vector2(.205,.200)},
}

static func _collar(skeleton: Skeleton3D, species: String, color: String, thick: float) -> Node3D:
	var neck: Dictionary = NECK[species]
	var spot := _socket(skeleton,"Head")
	var node := Node3D.new()
	node.position = neck.at-skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin
	node.rotation_degrees.x = neck.tilt
	spot.add_child(node)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.-thick/.2
	ring.outer_radius = 1.+thick/.2
	ring.rings = 30
	ring.ring_segments = 10
	ToonFactory._add_mesh(node,ring,ToonFactory.make_toon_mat(Color(color),.03),Vector3.ZERO,Vector3(neck.half.x,.2,neck.half.y))
	return node

## 목수건: 고리와 가슴 앞의 세모 천, 매듭
static func _scarf(skeleton: Skeleton3D, species: String, color: String) -> void:
	var node := _collar(skeleton,species,color,.036)
	var half: Vector2 = NECK[species].half
	var flap := PrismMesh.new()
	flap.size = Vector3(half.x*1.25,half.x*.95,.03)
	# 고리의 앞쪽은 로컬 -Z. 거기서 가슴을 따라 아래로 늘어뜨린다.
	ToonFactory._add_mesh(node,flap,_clay(color),Vector3(0,-half.x*.30,-half.y-.045),Vector3.ONE,Vector3(-NECK[species].tilt-20.,0,180))
	_ball(node,.045,color,Vector3(0,.01,-half.y-.03),Vector3(1.2,.9,.8))

static func _bell(skeleton: Skeleton3D, species: String, color: String) -> void:
	var node := _collar(skeleton,species,color,.022)
	_ball(node,.05,"#f5b92e",Vector3(0,-.045,-NECK[species].half.y-.035))
