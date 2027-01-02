extends Node3D
## 광장에 뚫린 단면과 파면을 타는 보도블록. 충돌/길찾기는 원래 지면을 유지한다.

const Ground = preload("res://scripts/plaza_ground.gd")
const Rubble = preload("res://scripts/strike_rubble.gd")
const PIT := 1.32
const GRID := Vector2(.82,.66)   # tools/build_plaza.py의 paving()
const MASKS := [&"pit0", &"pit1", &"pit2"]
const SHUDDER := 1.12
static var _bowl: ArrayMesh
static var _board: ArrayMesh

var _floor: Node3D                 # park_props.gd
var _slot: StringName
var _bulk := 1.
var _pit: MeshInstance3D
var _boards: MultiMeshInstance3D
var _motion := ShaderMaterial.new()
var nearby: Array[Vector2] = []
var radius := 0.

static func warm() -> void:
	if _bowl:
		return
	_board = Rubble.block(true)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	# 고리마다 같은 꼭짓점을 공유한다. 가장자리 밑단은 구멍 밖의 원래 바닥 아래로 파묻힌다.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1203
	var rings: Array[PackedVector3Array] = []
	var count := 29
	for i in count:
		var a := TAU*(i+rng.randf_range(-.27,.27))/count
		var out := Vector3(cos(a),0.,sin(a))
		var ridge := rng.randf_range(.115,.39) if i%4 else .05
		var lip := out*rng.randf_range(1.36,1.51)
		rings.append(PackedVector3Array([
			Vector3.DOWN*.91,
			out*rng.randf_range(.53,.75)+Vector3.DOWN*rng.randf_range(.69,.83),
			out*rng.randf_range(1.0,1.14)+Vector3.DOWN*rng.randf_range(.44,.55),
			out*1.22+Vector3.DOWN*rng.randf_range(.11,.24),
			lip+Vector3.UP*(ridge-.071),
			lip+out*.032+Vector3.UP*ridge,
			out*rng.randf_range(1.61,1.95)+Vector3.DOWN*.024
		]))
	var strata := ["#422e2c","#634339","#896052","#af8067","#e1b491","#f3d7b8"]
	for i in count:
		var a := rings[i]
		var b := rings[(i+1)%count]
		var value := .69 if i%5==0 else rng.randf_range(.88,1.04)
		for j in strata.size():
			var col := Color(strata[j]).srgb_to_linear()
			if j==5 and i%4==0:
				col = Color("#cc9078").srgb_to_linear()
			st.set_color(col*Color(value,value,value))
			for v: Vector3 in [a[j],a[j+1],b[j+1]]:
				st.add_vertex(v)
			if j>0:
				st.set_color(col*Color(.88,.86,.83))
				for v: Vector3 in [a[j],b[j+1],b[j]]:
					st.add_vertex(v)
	st.generate_normals()
	_bowl = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/facet.gdshader")
	_bowl.surface_set_material(0,mat)

func prepare(at: Vector3, bulk: float, wave: RefCounted, shot: int) -> void:
	warm()
	_bulk = bulk
	_slot = MASKS[shot]
	# 조준 도중 취소해도 부모 없는 렌더링 노드가 남지 않도록 붙일 때만 만든다.
	_pit = MeshInstance3D.new()
	_pit.mesh = _bowl
	_pit.rotation.y = shot*1.7
	_pit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pit.hide()
	add_child(_pit)
	# xz는 실제 타일 중심. 위에 정원이나 주차장이 얹힌 곳에는 포장석을 그리지 않는다.
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = _board
	var reach := 6.25*clampf(bulk,.72,1.34)
	var origin := Vector2(at.x,at.z)
	var lo := Vector2i(((origin-Vector2.ONE*reach)/GRID).ceil())
	var hi := Vector2i(((origin+Vector2.ONE*reach)/GRID).floor())
	batch.instance_count = (hi.x-lo.x+1)*(hi.y-lo.y+1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 723+shot
	var n := 0
	for i in range(maxi(lo.x,-24),mini(hi.x,24)+1):
		for j in range(maxi(lo.y,-33),mini(hi.y,19)+1):
			var p := Vector2(i,j)*GRID
			var offset := p-origin
			var d := offset.length()
			if d>reach or d<1.43*bulk+.33 or _in_other_pit(p) or not Ground.open(p.x,p.y):
				continue
			var h := Ground.height(p.x,p.y)
			if absf(h-Ground.Layout.FLOOR)>.008:
				continue
			var band := (i+2)%5==0 or j%6==0
			var color := Color("#e1aa8f" if band else "#ecdbc3").srgb_to_linear()
			var dir := offset/d
			var delay: float = wave.arrival(d)+.035*d+rng.randf_range(.0,.048)
			var peak := lerpf(.98,.122,smoothstep(1.45*bulk,reach,d))*rng.randf_range(.54,1.13)
			batch.set_instance_transform(n,Transform3D(Basis.IDENTITY,Vector3(offset.x,h-at.y,offset.y)))
			batch.set_instance_color(n,color)
			batch.set_instance_custom_data(n,Color(dir.x,dir.y,delay,peak))
			n += 1
	batch.visible_instance_count = n
	batch.custom_aabb = AABB(Vector3(-reach-1.,-1.,-reach-1.),Vector3(2.*reach+2.,4.,2.*reach+2.))
	_motion.shader = preload("res://scripts/strike_boards.gdshader")
	_boards = MultiMeshInstance3D.new()
	_boards.multimesh = batch
	_boards.material_override = _motion
	_boards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_boards.hide()
	add_child(_boards)

func _in_other_pit(p: Vector2) -> bool:
	for center in nearby:
		if p.distance_to(center)<PIT*_bulk+.53:
			return true
	return false

func bind_floor(props: Node3D) -> void:
	_floor = props

func advance(age: float, breaking: float) -> void:
	_boards.visible = age<SHUDDER and _boards.multimesh.visible_instance_count>0
	if _boards.visible:
		_motion.set_shader_parameter("age",age)
	var opened := smoothstep(0.,.125,age)*(1.-smoothstep(1.07,1.68,breaking))
	var next := PIT*_bulk*opened if opened>.01 else 0.
	if radius==next:
		return
	radius = next
	_pit.visible = radius>0.
	if _pit.visible:
		var s := radius/PIT
		_pit.scale = Vector3(s,s*(1.+.43*sin(PI*opened)),s)
	if is_instance_valid(_floor):
		_floor.pierce(_slot,Vector4(global_position.x,global_position.z,global_position.y,radius))

func _exit_tree() -> void:
	if is_instance_valid(_floor):
		_floor.pierce(_slot,Vector4.ZERO)
	_floor = null
