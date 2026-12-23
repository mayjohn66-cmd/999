extends SceneTree
# godot --headless -s res://tools/bake_bread_tears.gd
# Bake in loaf coordinates. Surface 0 and 1 inherit crust and crumb at runtime.
const Bait = preload("res://scripts/bait_prep_visual.gd")
var edges: Array[Vector3] = []

func _initialize():
	var out := OS.get_environment("TEAR_OUT")
	if out.is_empty():
		out = "res://assets/models/baits/tears"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	for id in Bait.BREADS:
		if OS.get_environment("LONG_ONLY")=="1" and id not in Bait.LONG_LOAVES:
			continue
		if OS.get_environment("TEAR_SINGLE_ONLY")=="1" and Bait.bread_slots(id)!=1:
			continue
		var slots := Bait.bread_slots(id)
		var root_node := Node3D.new()
		root_node.name = "Tears"
		for p in slots:
			var part := Bait.portion_part(slots,p)
			var original := Bait.part_mesh(id,part)
			var bounds := original.get_aabb()
			var zoom := Bait.loaf_scale(id,Bait.part_mesh(id,"Held").get_aabb().size).x
			var target := 0.0
			for j in 3:
				var crumb := MeshInstance3D.new()
				var scale := Bait.apply_crumb(crumb,id,j)
				target += volume(crumb.mesh)*pow(scale/zoom,3)
				crumb.free()
			var pieces: Array[Mesh] = []
			var rest := original
			for j in 3:
				var best: Array[ArrayMesh]
				var error := INF
				# A coarse seam may straddle a large triangle. Try nearby contact
				# points before accepting a pinch larger than the three crumbs.
				for shift in [0.0,.04,-.04,.08,-.08]:
					var center := pinch_center(rest,bounds,j,zoom,shift)
					var lo := .004/zoom
					var hi := .078/zoom
					var pair: Array[ArrayMesh]
					for iteration in 12:
						var radius := (lo+hi)*.5
						pair = cut(rest,bounds,center,radius)
						var amount := 0.0 if pair.is_empty() else volume(pair[1])
						if amount>0 and absf(amount-target)<error:
							error = absf(amount-target)
							best = pair
						if amount<target:
							lo = radius
						else:
							hi = radius
					if error<target*.02:
						break
				var pair := best
				assert(not pair.is_empty())
				assert(absf(volume(pair[1])/target-1.0)<.08)
				print(id," ",part,j," ratio=",snappedf(volume(pair[1])/target,.01)," size=",pair[1].get_aabb().size*zoom)
				pieces.append(pair[1])
				rest = pair[0]
			pieces.append(rest)
			for j in 4:
				var node := MeshInstance3D.new()
				node.name = part+str(j)
				node.mesh = pieces[j]
				assert(node.mesh.get_surface_count()>0)
				root_node.add_child(node)
				node.owner = root_node
		var scene := PackedScene.new()
		var result := scene.pack(root_node)
		assert(result==OK)
		result = ResourceSaver.save(scene,out+"/"+id+".scn",ResourceSaver.FLAG_COMPRESS)
		assert(result==OK)
		root_node.free()
		print("BAKED ",id)
	quit()

# Sum tetrahedra about a local interior point. Absolute volumes also
# work for the double-sided crumb meshes with mixed winding.
func volume(mesh: Mesh) -> float:
	var center := mesh.get_aabb().get_center()
	var total := 0.0
	var faces := mesh.get_faces()
	for i in range(0,faces.size(),3):
		total += absf((faces[i]-center).dot((faces[i+1]-center).cross(faces[i+2]-center)))
	return total/6.0

func pinch_center(mesh: Mesh, bounds: AABB, j: int, zoom: float, shift: float) -> Vector3:
	var goal := bounds.position+bounds.size*Vector3(1.08,[.81,.53,.24][j],.84)
	var nearest := Vector3.ZERO
	var best := INF
	var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for point in points:
		var d := point.distance_squared_to(goal)
		if d<best:
			best = d
			nearest = point
	return nearest+Vector3(.008,shift*.16,.006-shift*.26)/zoom

var colored := false
func vertex(st: SurfaceTool, v: Vector3, uv):
	if colored:
		st.set_color(uv)
	else:
		st.set_uv(uv)
	st.add_vertex(v)

func cut(mesh: Mesh, bounds: AABB, center: Vector3, radius: float, plane := false) -> Array[ArrayMesh]:
	var result: Array[ArrayMesh] = [ArrayMesh.new(),ArrayMesh.new()]
	edges.clear()
	colored = bool(mesh.surface_get_format(0)&Mesh.ARRAY_FORMAT_COLOR)
	for surface in 2:
		var builders := [SurfaceTool.new(),SurfaceTool.new()]
		for st in builders:
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if surface==1 and edges.is_empty():
			return []
		if surface==1 and mesh.get_surface_count()==1:
			cap(builders,bounds)
			for k in 2:
				builders[k].index()
				builders[k].commit(result[k])
			break
		var arrays := mesh.surface_get_arrays(surface)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs = arrays[Mesh.ARRAY_COLOR if colored else Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var distance := PackedFloat32Array()
		for v in positions:
			if plane:
				distance.append(v.x-center.x)
				continue
			var q := (v-bounds.position)/bounds.size
			var ragged := .07*sin(43*q.y+29*q.z)+.045*cos(72*q.z-38*q.y)
			distance.append(radius*(1+ragged)-v.distance_to(center))
		var used := [false,false]
		for i in range(0,indices.size(),3):
			var polygons := [[],[]]
			for j in 3:
				var a := indices[i+j]
				var b := indices[i+(j+1)%3]
				var side := int(distance[a]>0)
				polygons[side].append([positions[a],uvs[a]])
				if side!=int(distance[b]>0):
					# Canonical edge order keeps duplicated UV seams coincident.
					if side==1:
						var tmp := a
						a = b
						b = tmp
					var weight := distance[a]/(distance[a]-distance[b])
					var point := positions[a].lerp(positions[b],weight)
					var hit := [point,uvs[a].lerp(uvs[b],weight)]
					edges.append(point)
					polygons[0].append(hit)
					polygons[1].append(hit)
			for k in 2:
				var poly: Array = polygons[k]
				for n in range(1,poly.size()-1):
					used[k] = true
					for corner in [poly[0],poly[n],poly[n+1]]:
						vertex(builders[k],corner[0],corner[1])
		if surface==1:
			cap(builders,bounds)
		for k in 2:
			if surface==0 and not used[k]:
				return []
			builders[k].index()
			builders[k].commit(result[k])
	return result

func cap(builders: Array, bounds: AABB):
	assert(edges.size()>0 and edges.size()%2==0)
	var center := Vector3.ZERO
	for v in edges:
		center += v
	center /= edges.size()
	for i in range(0,edges.size(),2):
		var a := edges[i]
		var b := edges[i+1]
		var reverse := int((a-center).cross(b-center).x>0)
		for k in 2:
			for v: Vector3 in [center,a,b] if k==reverse else [center,b,a]:
				var q := (v-bounds.position)/bounds.size
				vertex(builders[k],v,Color(.92,.73,.44) if colored else Vector2(q.z,q.y))



