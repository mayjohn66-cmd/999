extends SceneTree
## godot --headless --script res://tools/bake_orbit_crumbs.gd
## 긴 바게트를 다시 구웠을 때 실행한다. 같은 표면 삼각형을 나눠 칼집과 UV를 보존한다.
const LOAF = preload("res://assets/models/baits/long/bread_baguette.scn")
const OUT := "res://assets/models/baits/long/orbit_crumbs.scn"

var pos: PackedVector3Array
var uv: PackedVector2Array
var weld := PackedInt32Array()
var inside := StandardMaterial3D.new()

func _initialize() -> void:
	var original := LOAF.instantiate()
	var data: Array = original.get_node("Held").mesh.surface_get_arrays(0)
	pos = data[Mesh.ARRAY_VERTEX]
	uv = data[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	# 봉합선과 양 끝의 UV가 갈린 정점은 경계를 찾는 동안만 합친다.
	var ids := {}
	for p in pos:
		var key := Vector3i((p*1000000.).round())
		if not ids.has(key):
			ids[key] = ids.size()
		weld.append(ids[key])
	var seeds := PackedVector2Array()
	var groups := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 317
	for row in 11:
		for sector in 4:
			var u := (row+rng.randf_range(.28,.72))/11.
			var v := (sector+.5*(row%2)+rng.randf_range(.17,.83))/4.
			seeds.append(Vector2(u,fposmod(v,1.)))
			groups.append([])
	for i in range(0,indices.size(),3):
		var center := (uv[indices[i]]+uv[indices[i+1]]+uv[indices[i+2]])/3.
		var nearest := 0
		var best := INF
		for k in seeds.size():
			var delta := (center-seeds[k]).abs()
			delta.y = .51*minf(delta.y,1.-delta.y)
			if delta.length_squared()<best:
				best = delta.length_squared()
				nearest = k
		for j in 3:
			groups[nearest].append(indices[i+j])
	inside.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inside.vertex_color_use_as_albedo = true
	inside.vertex_color_is_srgb = true
	inside.cull_mode = BaseMaterial3D.CULL_DISABLED
	var root_node := Node3D.new()
	root_node.name = "BrokenLoaf"
	for group in groups:
		var piece := MeshInstance3D.new()
		piece.mesh = _chunk(group)
		piece.name = "Chunk%d"%root_node.get_child_count()
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_node.add_child(piece)
		piece.owner = root_node
	var scene := PackedScene.new()
	var err := scene.pack(root_node)
	if err==OK:
		err = ResourceSaver.save(scene,OUT,ResourceSaver.FLAG_COMPRESS)
	print("orbital loaf: %d triangles, %d chunks, %s"%[indices.size()/3,groups.size(),error_string(err)])
	original.free()
	root_node.free()
	quit(err)

func _chunk(group: Array) -> ArrayMesh:
	var edges := {}
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in group.size():
		var a: int = group[i]
		var b: int = group[i-2 if i%3==2 else i+1]
		skin.set_uv(uv[a])
		skin.add_vertex(pos[a])
		# 서로 마주 보는 두 변은 조각 내부에 있으므로 단면을 만들지 않는다.
		if not edges.erase(Vector2i(weld[b],weld[a])):
			edges[Vector2i(weld[a],weld[b])] = Vector2i(a,b)
	skin.index()
	var mesh := skin.commit()
	var crumb := SurfaceTool.new()
	crumb.begin(Mesh.PRIMITIVE_TRIANGLES)
	for edge: Vector2i in edges.values():
		var a := pos[edge.x]
		var b := pos[edge.y]
		var c := Vector3(b.x,0,0)
		var d := Vector3(a.x,0,0)
		# 껍질 경계를 중심선까지 메우고, 가장자리만 살짝 짙게 굽는다.
		for v: Vector3 in [a,b,c] if c==d else [a,b,c,a,c,d]:
			var rim := minf(1.,Vector2(v.y,v.z).length()/.05)
			var shade := .95+.05*sin(v.x*860.+v.z*337.)
			crumb.set_color(Color("fff4d7").lerp(Color("efb966"),rim)*shade)
			crumb.add_vertex(v)
	crumb.index()
	crumb.commit(mesh)
	mesh.surface_set_material(1,inside)
	return mesh
