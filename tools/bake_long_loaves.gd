extends "res://tools/bake_bread_tears.gd"
# Bake one continuous loaf, then cut the same crust for each grip.
const LENGTH := .901504
const SIDES := 28
const ROWS := 112

func _initialize():
	var args := OS.get_cmdline_user_args()
	var out := "res://assets/models/baits/long" if args.is_empty() else args[0]
	DirAccess.make_dir_recursive_absolute(out)
	for id in Bait.LONG_LOAVES:
		var loaf := assemble()
		var x := loaf.get_aabb().size.x/6
		var first := cut(loaf,loaf.get_aabb(),Vector3(x,0,0),0,true)
		var second := cut(first[0],loaf.get_aabb(),Vector3(-x,0,0),0,true)
		var parts := {"Held":loaf,"TwoThird":first[0],"Third":second[0],"Mid":second[1],"Chunk":first[1]}
		var root_node := Node3D.new()
		root_node.name = "LongLoaf"
		for key in parts:
			var node := MeshInstance3D.new()
			node.mesh=parts[key]
			node.name=key
			root_node.add_child(node)
			node.owner=root_node
		var scene := PackedScene.new()
		var err := scene.pack(root_node)
		assert(err==OK)
		err=ResourceSaver.save(scene,out+"/"+id+".scn",ResourceSaver.FLAG_COMPRESS)
		assert(err==OK)
		print(id," ",loaf.get_aabb()," triangles ",loaf.get_faces().size()/3)

		root_node.free()
	quit()

# Local +Z is the scored face. UV.x follows the loaf and UV.y wraps at the back.
func assemble() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ROWS+1:
		var u := float(i)/ROWS
		var end := maxf(0.,1.-minf(u,1.-u)/.094)
		var taper := sqrt(maxf(0.,1.-end*end))
		for j in SIDES+1:
			var v := float(j)/SIDES
			var angle := TAU*(v-.5)
			var lateral := sin(angle)
			var top := cos(angle)
			var x := (u-.5)*LENGTH
			# Six diagonal scores, each with a recessed centre and a raised lip.
			var along := (u-.5)*7.-lateral*.27
			var depth := absf(fposmod(along,1.)-.5)
			var mask := smoothstep(.44,.95,top)*(1.-smoothstep(2.73,3.,absf(along)))
			var ridge := smoothstep(.04,.17,depth)*(1.-smoothstep(.17,.31,depth))
			var relief := mask*(.065*ridge-.12*(1.-smoothstep(.0,.15,depth)))
			var radius := .052*taper*(1.-.036*pow(absf(2.*u-1.),4.)+.009*sin(19.*u+angle*3.)+relief)
			var y := radius*lateral
			var z := radius*maxf(-.88,top)+.002*taper*sin(PI*u)
			st.set_uv(Vector2(u,v))
			st.add_vertex(Vector3(x,y,z))
	for i in ROWS:
		for j in SIDES:
			var p := i*(SIDES+1)+j
			var q := p+SIDES+1
			if i>0:
				for n in [p,p+1,q]:
					st.add_index(n)
			if i<ROWS-1:
				for n in [q,p+1,q+1]:
					st.add_index(n)
	st.generate_normals()
	return st.commit()
