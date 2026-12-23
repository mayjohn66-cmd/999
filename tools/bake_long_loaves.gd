extends "res://tools/bake_bread_tears.gd"
# Rebuild long loaves from intact crust panels, keeping the original UVs.
# Entries are turning points along the original mesh, measured from its centre.
const SEAMS := {
	"bread_baguette": [.245,-.215,.235,-.235],
	"bread_castella": [.21,-.19,.225,-.20],
	"bread_pizza": [.22,-.16,.19,-.14],
	"bread_loaf": [.19,-.18,.23,-.185],
}

func _initialize():
	var args := OS.get_cmdline_user_args()
	var out := "res://assets/models/baits/long" if args.is_empty() else args[0]
	DirAccess.make_dir_recursive_absolute(out)
	for id in SEAMS:
		var source = load("res://assets/models/baits/%s.glb" % id).instantiate()
		var mesh: Mesh = source.get_node("Held").mesh
		var loaf := assemble(align_crust(mesh,id),id)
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
		source.free()
		root_node.free()
	quit()

# The source models are posed for display. Level their axes before reflection.
const AXES := {
	"bread_baguette": Vector3(1,.035,0),
	"bread_castella": Vector3(1,.36,.15),
	"bread_pizza": Vector3(1,.41,0),
	"bread_loaf": Vector3(1,.30,.04),
}

func align_crust(mesh: Mesh,id: String) -> ArrayMesh:
	var rotation := Basis(Quaternion(AXES[id].normalized(),Vector3.RIGHT))
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = Transform3D(rotation,Vector3.ZERO) * arrays[Mesh.ARRAY_VERTEX]
	var bounds := AABB(vertices[0],Vector3.ZERO)
	for v in vertices:
		bounds = bounds.expand(v)
	var center := bounds.get_center()
	for i in vertices.size():
		vertices[i] -= center
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var aligned := ArrayMesh.new()
	aligned.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return aligned

func assemble(mesh: Mesh,id: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := mesh.get_aabb()
	var width := b.size.x
	var knots: Array = [-.5]+SEAMS[id]+[.5]
	var length := 0.0
	for k in range(1,knots.size()):
		length+=absf(knots[k]-knots[k-1])
	var cursor := -length*.5
	for k in range(1,knots.size()):
		var a: float=knots[k-1]
		var z: float=knots[k]
		var panel := mesh
		# Clip on the same planes from both sides so neighbouring edges coincide.
		if minf(a,z)>-.5:
			panel=cut(panel,b,Vector3(minf(a,z)*width,0,0),0,true)[1]
		if maxf(a,z)<.5:
			panel=cut(panel,b,Vector3(maxf(a,z)*width,0,0),0,true)[0]
		var arr:=panel.surface_get_arrays(0)
		var indices: PackedInt32Array=arr[Mesh.ARRAY_INDEX]
		var positions: PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var tex: PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
		for i in indices.size():
			var j := indices[i if z>a else indices.size()-1-i]
			var v:=positions[j]
			v.x=cursor*width+absf(v.x-a*width)
			var u:=v.x/(length*width)
			# A slight crown and twist break up repetition along the crust.
			var angle := (.055 if id=="bread_baguette" else .018)*sin(u*TAU*1.8)
			v=Basis(Vector3.RIGHT,angle)*v
			v.y+=b.size.y*.035*cos(TAU*u)
			st.set_uv(tex[j])
			st.add_vertex(v)
		cursor+=absf(z-a)
	st.index()
	return st.commit()
