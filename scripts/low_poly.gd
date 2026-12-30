extends RefCounted
## 부품으로 나뉜 저폴리 모델을 게임이 그릴 덩어리로 묶는다.
## 파일 속에는 부품마다 마디가, 색마다 재질이 따로 있어서 블렌더에서 하나씩 고치거나 갈아 끼울 수 있다 (assets/models/park/README.md).
## 그대로 그리면 물건 하나를 수십 번에 나눠 그리게 되므로, 불러올 때 함께 움직이는 부품끼리 한 메쉬로 합치고 재질의 색을 점에 옮겨 적는다.
##   색    재질의 색 × (있으면) 점의 색
##   그늘  보통 재질은 면이 해를 보는 만큼 밝아진다. 빛을 안 받는(unlit) 재질은 제 색 그대로다 (스티커, 그늘까지 칠해 둔 벤치와 나무)
##   따로  비치는 재질은 유리("glass", 이름이 water로 시작하면 "water"), 그림이 붙은 재질은 그 재질째("art")
## 반사, 거칠기, 발광 같은 나머지 재질 값은 읽지 않는다.

const SUN := Vector3(-.42,.80,.43)
const LEAST := -.35               # 해를 등진 면이 어두워지는 끝

## 움직이는 부품 movers는 제 자리를 축으로 한 덩어리가 되고, 거기에 딸리지 않은 나머지는 모두 "Body"가 된다.
## 블렌더에서 돌리거나 뒤집거나 키워 놓은 부품도 모양에 녹여 넣으므로 움직이는 쪽은 늘 물건의 앞뒤 그대로다. 겹친 이름 뒤에 붙는 .001은 떼고 읽는다.
## sun을 주면 그늘을 점에 구워 넣는다. 주지 않으면(Vector3.ZERO) 도는 물건이다: 그늘은 셰이더가 주고, 점의 색 a에 그늘을 받을지만 적는다 (facet.gdshader).
## 돌려주는 것: [{name, up: 딸린 덩어리의 번호(없으면 -1), at: 거기서 잰 축의 자리, skins: [{mesh, kind, art}]}]
static func weld(scene: Node, sun := Vector3.ZERO, movers: Array = []) -> Array[Dictionary]:
	var lumps: Array[Dictionary] = [{"name":"Body","up":-1,"at":Vector3.ZERO,"heaps":{}}]
	_walk(scene,Transform3D.IDENTITY,0,lumps,sun,movers)
	for lump in lumps:
		lump.skins = []
		for kind: Variant in lump.heaps:
			var heap: Dictionary = lump.heaps[kind]
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = heap.at
			arrays[Mesh.ARRAY_COLOR] = heap.tint
			arrays[Mesh.ARRAY_INDEX] = heap.ids
			if sun==Vector3.ZERO:
				arrays[Mesh.ARRAY_NORMAL] = heap.up
			if not kind is String or kind=="water":
				arrays[Mesh.ARRAY_TEX_UV] = heap.uv
			lump.skins.append({"mesh":_shape(arrays,sun!=Vector3.ZERO),"kind":kind if kind is String else "art","art":null if kind is String else kind})
		lump.erase("heaps")
	return lumps

## 제자리에 서 있는 물건은 멀어질수록 면을 줄여 그릴 모양까지 만들어 둔다. 나무 67그루와 덤불 59개를 한꺼번에 그리기 때문이다.
static func _shape(arrays: Array, still: bool) -> ArrayMesh:
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if still:
		maker.generate_lods(25.,60.,[])
	return maker.get_mesh()

static func _walk(node: Node, to: Transform3D, lump: int, lumps: Array[Dictionary], sun: Vector3, movers: Array) -> void:
	if node is Node3D:
		if not node.visible:
			return
		to *= node.transform
		var called := String(node.name).rstrip("0123456789").trim_suffix("_")
		if called in movers:
			lumps.append({"name":called,"up":lump,"at":to.origin,"heaps":{}})
			lump = lumps.size()-1
			to.origin = Vector3.ZERO
	if node is MeshInstance3D and node.mesh:
		for i in node.mesh.get_surface_count():
			if node.mesh is ArrayMesh and node.mesh.surface_get_primitive_type(i)==Mesh.PRIMITIVE_TRIANGLES:
				_pour(node.mesh.surface_get_arrays(i),node.get_active_material(i) as BaseMaterial3D,to,lumps[lump].heaps,sun)
	for child in node.get_children():
		_walk(child,to,lump,lumps,sun,movers)

## 한 가지 색의 면들을 알맞은 더미에 붓는다.
static func _pour(arrays: Array, paint: BaseMaterial3D, to: Transform3D, heaps: Dictionary, sun: Vector3) -> void:
	var kind: Variant = "paint"
	if paint:
		if paint.albedo_texture:
			kind = paint
		elif paint.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED and paint.albedo_color.a<.99:
			kind = "water" if paint.resource_name.begins_with("water") else "glass"
	if not heaps.has(kind):
		heaps[kind] = {"at":PackedVector3Array(),"up":PackedVector3Array(),"tint":PackedColorArray(),"uv":PackedVector2Array(),"ids":PackedInt32Array()}
	var heap: Dictionary = heaps[kind]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var many := points.size()
	var first: int = heap.at.size()
	heap.at.append_array(to*points)
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(many))
	var flip := to.basis.determinant()<0.          # 거울처럼 뒤집어 놓은 부품은 면을 도는 차례도 뒤집힌다
	if flip:
		ids.reverse()
	for i in ids.size():
		ids[i] += first
	heap.ids.append_array(ids)
	var up: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] else _slopes(points,arrays[Mesh.ARRAY_INDEX])
	up = Transform3D(to.basis.inverse().transposed(),Vector3.ZERO)*up
	heap.up.append_array(up)
	if not kind is String or kind=="water":
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] else PackedVector2Array()
		uv.resize(many)
		heap.uv.append_array(uv)
	heap.tint.append_array(_tints(paint,arrays[Mesh.ARRAY_COLOR],up,many,sun,kind))

## 점마다 적을 색. 광장의 셰이더가 되돌리도록 2.2 제곱으로 적는다.
static func _tints(paint: BaseMaterial3D, own: Variant, up: PackedVector3Array, many: int, sun: Vector3, kind: Variant) -> PackedColorArray:
	var tints := PackedColorArray()
	var base := paint.albedo_color if paint else Color.WHITE
	var lit: bool = kind is String and kind=="paint" and (paint==null or paint.shading_mode!=BaseMaterial3D.SHADING_MODE_UNSHADED)
	if own:
		if not lit and base==Color.WHITE:
			if sun!=Vector3.ZERO:
				return own
		tints = own
	else:
		tints.resize(many)
		tints.fill(Color.WHITE)
	if not kind is String or kind!="paint":
		return tints
	var seen := Vector3.INF
	var shade := Color.WHITE
	for i in many:
		if up[i]!=seen:                              # 면이 바뀔 때만 다시 센다
			seen = up[i]
			var k := .80+.30*maxf(LEAST,seen.normalized().dot(sun)) if lit and sun!=Vector3.ZERO else 1.
			shade = Color(pow(minf(1.,base.r*k),2.2),pow(minf(1.,base.g*k),2.2),pow(minf(1.,base.b*k),2.2),1. if lit else 0.)
		tints[i] = shade*tints[i] if own else shade
	return tints

## 법선이 없는 파일이면 면마다 셈한다.
static func _slopes(points: PackedVector3Array, ids: Variant) -> PackedVector3Array:
	var up := PackedVector3Array()
	up.resize(points.size())
	var order: PackedInt32Array = ids if ids else PackedInt32Array(range(points.size()))
	for i in range(0,order.size()-2,3):
		var n := (points[order[i+2]]-points[order[i]]).cross(points[order[i+1]]-points[order[i]]).normalized()
		for k in 3:
			up[order[i+k]] = n
	return up
