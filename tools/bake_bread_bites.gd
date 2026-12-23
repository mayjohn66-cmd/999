extends "res://tools/bake_bread_tears.gd"

# Keep each portion in loaf coordinates. Materials are restored by the viewer.
func _initialize():
	var out := "res://tests/bread_bites.scn"
	if not OS.get_cmdline_user_args().is_empty():
		out = OS.get_cmdline_user_args()[0]
	var holder := Node3D.new()
	holder.name = "Bites"
	var only_long := OS.get_environment("LONG_ONLY")=="1"
	if only_long:
		var previous := (load("res://tests/bread_bites.scn") as PackedScene).instantiate()
		for piece in previous.get_children():
			if ("bread_"+str(piece.name).get_slice("_",1)) not in Bait.LONG_LOAVES:
				piece.owner = null
				piece.reparent(holder,false)
				piece.owner = holder
		previous.free()
	for id in Bait.BREADS:
		if only_long and id not in Bait.LONG_LOAVES:
			continue
		var slots := Bait.bread_slots(id)
		for portion in slots:
			var part := Bait.portion_part(slots,portion)
			var src := Bait.tear_mesh(id,part,3)
			var b := src.get_aabb()
			var rim := b.position+b.size*Vector3(.57,.975,.5)
			var radius := .068
			if id!="bread_white":
				# Find the real upper crust even for curved and twisted pieces.
				var best := INF
				var goal := Vector3(.57,1.24,.86 if id in ["bread_morning","bread_castella","bread_loaf","bread_baguette"] else .67)
				for v in src.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					var q: Vector3 = (v-b.position)/b.size
					var d := q.distance_squared_to(goal)
					if d<best:
						best = d
						rim = v
				var zoom := Bait.loaf_scale(id,Bait.part_mesh(id,"Held").get_aabb().size).x
				radius = minf(.092/zoom,minf(b.size.y*.44,b.size.x*.48))
			var result := cut(refine(src) if id=="bread_white" else src,b,rim,radius)
			assert(result.size()==2)
			var node := MeshInstance3D.new()
			node.name = id+"_"+part
			node.mesh = result[0]
			node.set_meta("rim",rim)
			node.set_meta("second",rim-Vector3.UP*radius*.88)
			holder.add_child(node)
			node.owner = holder
			print(node.name," ",(rim-b.position)/b.size," ",radius)
	var scene := PackedScene.new()
	var err := scene.pack(holder)
	assert(err==OK)
	err = ResourceSaver.save(scene,out,ResourceSaver.FLAG_COMPRESS)
	assert(err==OK)
	holder.free()
	quit()

func refine(src):
	var result=ArrayMesh.new()
	for surface in src.get_surface_count():
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var arr=src.surface_get_arrays(surface)
		var ix=arr[Mesh.ARRAY_INDEX]
		var pos=arr[Mesh.ARRAY_VERTEX]
		var col=arr[Mesh.ARRAY_COLOR]
		for i in range(0,ix.size(),3):
			var a=ix[i]
			var b=ix[i+1]
			var c=ix[i+2]
			split_tri(st,pos[a],pos[b],pos[c],col[a],col[b],col[c],4)
		st.index()
		st.commit(result)
	return result

func split_tri(st,a,b,c,x,y,z,n):
	if n>0 and maxf(a.y,maxf(b.y,c.y))>.065 and maxf(a.distance_to(b),maxf(a.distance_to(c),b.distance_to(c)))>.014:
		var d=(a+b)*.5
		var e=(b+c)*.5
		var f=(a+c)*.5
		var u=x.lerp(y,.5)
		var v=y.lerp(z,.5)
		var w=x.lerp(z,.5)
		split_tri(st,a,d,f,x,u,w,n-1)
		split_tri(st,d,b,e,u,y,v,n-1)
		split_tri(st,f,e,c,w,v,z,n-1)
		split_tri(st,d,e,f,u,v,w,n-1)
	else:
		st.set_color(x)
		st.add_vertex(a)
		st.set_color(y)
		st.add_vertex(b)
		st.set_color(z)
		st.add_vertex(c)

func cap(builders: Array, bounds: AABB):
	if not colored:
		super.cap(builders,bounds)
		return
	# Bridge the bite edge through the thickness rather than filling its concavity.
	var mid=bounds.get_center().z
	for i in range(0,edges.size(),2):
		var a=edges[i]
		var b=edges[i+1]
		var c=Vector3(a.x,a.y,mid)
		var d=Vector3(b.x,b.y,mid)
		for k in 2:
			for q in [a,b,c,c,b,d]:
				vertex(builders[k],q,Color(.98,.81,.53))

