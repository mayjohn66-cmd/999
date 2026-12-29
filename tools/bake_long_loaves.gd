extends "res://tools/bake_bread_tears.gd"
# Bake one continuous loaf, then cut the same crust for each grip.
const LENGTH := .901504
const SIDES := 40
const ROWS := 224

func _initialize():
	var args := OS.get_cmdline_user_args()
	var out := "res://assets/models/baits/long" if args.is_empty() else args[0]
	DirAccess.make_dir_recursive_absolute(out)
	for id in Bait.LONG_LOAVES:
		var loaf := assemble(id)
		var x := loaf.get_aabb().size.x/6
		var first := cut(loaf,loaf.get_aabb(),Vector3(x,0,0),0,true)
		var second := cut(first[0],loaf.get_aabb(),Vector3(-x,0,0),0,true)
		var parts := {"Held":loaf,"TwoThird":first[0],"Third":second[0],"Mid":second[1],"Chunk":first[1]}
		loaf.set_meta("crust",finish)
		var root_node := Node3D.new()
		root_node.name = "LongLoaf"
		root_node.set_meta("crust",finish)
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

# Unwrap the imported loaf once at bake time. Each longitudinal slice cuts
# triangles into line segments; the outermost segment supplies radius and UV.
const W := 640
const H := 384
const TILE := .36
const TOTAL := 1.+3.*TILE
var finish: Image
var skin := Image.create_empty(W,H,false,Image.FORMAT_RGBAF)

func unwrap(mesh: Mesh, atlas: Image) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var span := mesh.get_aabb().size.x
	for i in verts.size():
		var p := verts[i]
		p.y -= p.x*.035
		p.x = (p.x/span+.5)*W-.5
		verts[i] = p
	for i in range(0,idx.size(),3):
		var tri := [idx[i],idx[i+1],idx[i+2]]
		tri.sort_custom(func(a,b): return verts[a].x<verts[b].x)
		var lo: int = tri[0]
		var hi: int = tri[2]
		var mid: int = tri[1]
		for x in range(maxi(0,ceili(verts[lo].x)),mini(W,ceili(verts[hi].x))):
			var end := lo if x<verts[mid].x else hi
			var t := inverse_lerp(verts[lo].x,verts[hi].x,x)
			var s := inverse_lerp(verts[end].x,verts[mid].x,x)
			var a := verts[lo].lerp(verts[hi],t)
			var b := verts[end].lerp(verts[mid],s)
			var ta := uv[lo].lerp(uv[hi],t)
			var tb := uv[end].lerp(uv[mid],s)
			var start := atan2(a.y,a.z)
			var arc := angle_difference(start,atan2(b.y,b.z))
			var first := (start/TAU+.5)*H
			var last := first+arc*H/TAU
			for j in range(ceili(minf(first,last)),ceili(maxf(first,last))):
				var y := posmod(j,H)
				var f := inverse_lerp(first,last,j)
				var q := a.lerp(b,f)
				var radius := Vector2(q.y,q.z).length()
				if radius>skin.get_pixel(x,y).a:
					var at := ta.lerp(tb,f)*Vector2(atlas.get_size())
					var c := atlas.get_pixel(clampi(int(at.x),0,atlas.get_width()-1),clampi(int(at.y),0,atlas.get_height()-1))
					c.a = radius
					skin.set_pixel(x,y,c)

# The end caps are off-axis. Continue the last valid crust sample instead of
# filling missing rays with a flat colour. Interpolate across the rear seam.
func fill_caps() -> void:
	for y in H:
		for direction in [-1,1]:
			var last := skin.get_pixel(W/2,y)
			for i in W/2+1:
				var x := clampi(W/2+i*direction,0,W-1)
				var c := skin.get_pixel(x,y)
				if c.a>.001:
					last = c
				else:
					skin.set_pixel(x,y,last)

func lookup(u: float, y: float) -> Color:
	var x := clampf(u*W-.5,0.,W-1.)
	var left := floori(x)
	var right := mini(left+1,W-1)
	var row := posmod(floori(y),H)
	var next := (row+1)%H
	var a := skin.get_pixel(left,row).lerp(skin.get_pixel(right,row),x-left)
	var b := skin.get_pixel(left,next).lerp(skin.get_pixel(right,next),x-left)
	return a.lerp(b,y-floorf(y))

# Match diagonal seams between scores. Blend both shape and texture across
# each join, keeping the two end caps and the direction of every slash.
func sample_skin(u: float, v: float) -> Color:
	var a := TAU*(v-.5)+.43+.072*sin(17.*u)+.047*cos(38.*u)
	var y := (a/TAU+.5)*H
	var x := u*TOTAL+.005*sin(4.*TAU*u)+.003*sin(7.*TAU*u)
	var seam := .68-.115*sin(a-.43)
	var n := clampi(floori((x-seam+.04)/TILE)+1,0,3)
	var local := x-n*TILE
	var c := lookup(local,y)
	if n>0 and local<seam-TILE+.04:
		var other := lookup(local+TILE,y)
		c = other.lerp(c,smoothstep(-.04,.04,local+TILE-seam))
	return c

func assemble(id: String) -> ArrayMesh:
	var original = Bait.MODELS[id].instantiate()
	var atlas := Image.new()
	atlas.load_jpg_from_buffer(FileAccess.get_file_as_bytes("res://assets/models/baits/%s_0.jpg"%id))
	unwrap(original.get_node("Held").mesh,atlas)
	original.free()
	fill_caps()
	var image := Image.create_empty(1536,H,false,Image.FORMAT_RGB8)
	for i in image.get_width():
		for j in H:
			var c := sample_skin((i+.5)/image.get_width(),(j+.5)/H)
			image.set_pixel(i,j,c)
	image.generate_mipmaps()
	finish = image
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ROWS+1:
		var u := float(i)/ROWS
		# Concentrate rings around the curved tips without changing loaf length.
		if u<.075 or u>.925:
			var tip := minf(u,1.-u)/.075
			var x := .075*tip*tip*(2.-tip)
			u = x if u<.5 else 1.-x
		var edge := minf(u,1.-u)
		var taper := sqrt(1.-pow(maxf(0.,1.-edge/.086),2.))
		for j in SIDES+1:
			var v := float(j)/SIDES
			var a := TAU*(v-.5)
			var raw := sample_skin(u,v).a
			var r := lerpf(.052*taper,raw,smoothstep(.032,.105,edge)*.62)
			r *= 1.+.011*cos(29.*u+2.*a)+.009*sin(13.*u-a)
			st.set_uv(Vector2(u,v))
			st.add_vertex(Vector3((u-.5)*LENGTH,r*sin(a),r*cos(a)))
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
