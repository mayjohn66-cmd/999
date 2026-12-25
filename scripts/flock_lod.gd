extends RefCounted

# A single vertex-coloured surface for distant pigeons. Silhouette, teal collar,
# slate flights and two wing bars follow the close-up pigeon2 rig. UV.x stores
# the feather extension weight, so folded wings can stretch during flight.
static var _cache: ArrayMesh
static var _sky: ArrayMesh

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, weight := Vector3.ZERO) -> void:
	var normal := (b-a).cross(c-a).normalized()
	st.set_normal(normal)
	st.set_color(color)
	st.set_uv(Vector2(weight.x,0))
	st.add_vertex(a)
	st.set_uv(Vector2(weight.y,0))
	st.add_vertex(b)
	st.set_uv(Vector2(weight.z,0))
	st.add_vertex(c)

static func _shape(st: SurfaceTool, rings: Array, colors: Array, n: int, offsets: Array = []) -> void:
	for j in rings.size()-1:
		var bottom: Vector4 = rings[j]
		var top: Vector4 = rings[j+1]
		for k in n:
			var x := TAU*k/n
			var y := TAU*(k+1)/n
			var a := Vector3(bottom.z*cos(x),bottom.y,bottom.x+bottom.w*sin(x))
			var b := Vector3(bottom.z*cos(y),bottom.y,bottom.x+bottom.w*sin(y))
			var c := Vector3(top.z*cos(y),top.y,top.x+top.w*sin(y))
			var d := Vector3(top.z*cos(x),top.y,top.x+top.w*sin(x))
			if not offsets.is_empty():
				a.x += offsets[j]
				b.x += offsets[j]
				c.x += offsets[j+1]
				d.x += offsets[j+1]
			var col: Color = colors[j]
			if a!=b:
				_tri(st,a,c,b,col)
			if c!=d:
				_tri(st,a,d,c,col)

static func ground() -> ArrayMesh:
	if _cache:
		return _cache
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Rings are (z, y, half width, half length).
	_shape(st,[Vector4(.05,.12,0,0),Vector4(.035,.22,.205,.30),
		Vector4(.045,.43,.269,.40),Vector4(-.06,.58,.206,.295),
		Vector4(-.16,.63,.18,.177),Vector4(-.17,.708,.17,.16),
		Vector4(-.19,.875,.155,.15),Vector4(-.18,.959,.095,.10),Vector4(-.18,.991,0,0)],
		[Color("#546484"),Color("#90a7c4"),Color("#a8bed6"),Color("#687f9b"),Color("#62c8b2"),Color("#637fa6"),Color("#7994b1"),Color("#90a8c6")],8)
	_tri(st,Vector3(-.07,.772,-.32),Vector3(.07,.772,-.32),Vector3(0,.744,-.471),Color("#fa9a26"))
	for s in [-1,1]:
		# The far mesh keeps the protruding eyes and orange beak of pigeon2
		# even when the entire flock switches to the lightweight material.
		var eye := Vector3(.114*s,.835,-.303)
		var side := Vector3(.74*s,0,.67)
		var normal := Vector3(.67*s,0,-.74)
		var iris := eye+normal*.026+Vector3(0,.009,-.005)
		for i in 7:
			var t := i*TAU/7
			var u := (i+1)*TAU/7
			var p := side*cos(t)+Vector3.UP*sin(t)
			var q := side*cos(u)+Vector3.UP*sin(u)
			_tri(st,eye+p*.064,eye+q*.064,eye+normal*.024,Color.WHITE)
			_tri(st,iris+p*.029,iris+q*.029,iris+normal*.009,Color("#191e28"))
		var tip := Vector3(0,.731,-.468)
		var cheek := Vector3(.065*s,.745,-.308)
		_tri(st,Vector3(0,.80,-.318),tip,cheek,Color("#ffad3f"))
		_tri(st,Vector3(0,.698,-.306),tip,cheek,Color("#e67a25"))
		var cere := Color("#f6ecdb")
		var brow := Vector3(0,.813,-.316)
		var ridge := Vector3(.026*s,.816,-.34)
		var edge := Vector3(.044*s,.774,-.328)
		var front := Vector3(0,.777,-.38)
		_tri(st,brow,ridge,front,cere)
		_tri(st,ridge,edge,front,cere)
		_tri(st,brow,edge,ridge,cere)
		var ankle := Vector3(.108*s,0,-.02)
		_tri(st,ankle,ankle+Vector3(.04,.22,0),ankle+Vector3(-.04,.22,0),Color("#c55a4c"))
		_tri(st,ankle,ankle+Vector3(0,.22,.032),ankle+Vector3(0,.22,-.039),Color("#d3645c"))
		for toe in [-1,0,1]:
			_tri(st,ankle+Vector3(0,.043,.03),ankle+Vector3(.05*toe+.031,0,-.109),ankle+Vector3(.05*toe-.031,0,-.109),Color("#eb7865"))
		_tri(st,Vector3(.17*s,.38,.19),Vector3(.145*s,.352,.534),Vector3(-.08*s,.39,.39),Color("#435774"))
		var a := Vector3(.154*s,.562,-.145)
		var b := Vector3(.247*s,.322,-.11)
		var c := Vector3(.289*s,.428,.17)
		var d := Vector3(.225*s,.543,.153)
		var e := Vector3(.164*s,.361,.442)
		_tri(st,a,b,c,Color("#819abc"),Vector3(0,.25,.36))
		_tri(st,a,c,d,Color("#9fbad2"),Vector3(0,.36,.23))
		_tri(st,b,c,e,Color("#3b4e6c"),Vector3(.25,.36,1))
		_tri(st,d,c,e,Color("#526986"),Vector3(.23,.36,1))
		_tri(st,d,a,e,Color("#718bad"),Vector3(.23,0,1))
	_santa(st,Vector3(0,.928,-.18),1.,6)
	_cache = st.commit()
	return _cache

static func sky() -> ArrayMesh:
	if _sky:
		return _sky
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1,1]:
		_tri(st,Vector3(0,0,-.29),Vector3(.84*s,.04,.12),Vector3(0,-.14,.20),Color("#253952"),Vector3(0,1,0))
	_tri(st,Vector3(-.14,-.06,.37),Vector3(0,0,-.40),Vector3(.14,-.06,.37),Color("#364b61"))
	_santa(st,Vector3(0,.08,-.278),.63,4)
	_sky = st.commit()
	return _sky


# Add a soft contact footprint as another surface in the ground batch. Keep the
# cached input meshes intact so the perches and visitors can share their geometry.
static func contact_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/ground_contact.gdshader")
	return mat

static func footprint() -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2(.80,1.02)
	return plane

static func grounded(source: Mesh, body: Material, contact: Material) -> ArrayMesh:
	var result := source.duplicate() as ArrayMesh
	for i in result.get_surface_count():
		result.surface_set_material(i,body)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,footprint().get_mesh_arrays())
	result.surface_set_material(result.get_surface_count()-1,contact)
	return result

static func attach_contact(actor: Node3D) -> void:
	var disc := MeshInstance3D.new()
	disc.mesh = footprint()
	disc.material_override = contact_material()
	disc.name = "GroundContact"
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.add_child(disc)

# Share the same silhouette across batches. Negative UV.x identifies the trim in
# the textured flock; Wing weight stays zero so wings never pull the hat apart.
static func _santa(st: SurfaceTool, center: Vector3, size: float, sides: int) -> void:
	var snow := Color("#fff5df")
	var scarlet := Color("#e42431")
	var parts := [
		[[Vector4(0,-.03,0,0),Vector4(0,-.03,.18,.17),Vector4(.005,.05,.185,.175),
			Vector4(.02,.19,.118,.11),Vector4(.04,.265,.068,.066),Vector4(.04,.21,0,0)],
			[snow,snow,scarlet,scarlet,scarlet], [0.,0.,0.,-.034,-.115,-.215]],
		[[Vector4(.04,.126,0,0),Vector4(.04,.193,.066,.063),Vector4(.04,.258,0,0)],
			[snow,snow],[-.21,-.21,-.21]],
		[[Vector4(-.224,-.372,0,0),Vector4(-.22,-.342,.079,.05),Vector4(-.204,-.274,.131,.082),
			Vector4(-.166,-.197,.145,.061),Vector4(-.15,-.181,0,0)],
			[snow,snow,snow,snow],[0.,0.,0.,0.,0.]]
	]
	for part in parts:
		var rings: Array = []
		var offsets: Array = []
		for j in part[0].size():
			var ring: Vector4 = part[0][j] * size
			rings.append(ring+Vector4(center.z,center.y,0,0))
			offsets.append(center.x+size*part[2][j])
		_shape(st,rings,part[1],sides,offsets)

static func dress_detail(mesh: ArrayMesh) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_santa(st,Vector3(0,.928,-.21),1.,9)
	var arrays := st.commit_to_arrays()
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices := PackedInt32Array()
	for i in colors.size():
		uv[i] = Vector2(-3 if colors[i].g<.5 else -4,0)
		indices.append(i+2-2*(i%3))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = null
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
