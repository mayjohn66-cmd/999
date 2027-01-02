extends RefCounted
## Folded companion meshes have no extended flight feathers. Add a pair of
## articulated fans to the spine only while airborne. Dimensions in body heights.
const PLUMAGE := {
	"bushtit":[.77,.35,"d8d9df","7e8492","474555"],
	"parrot":[.98,.42,"e53d23","239865","20469a"],
	"magpie":[1.04,.42,"171c28","e1e7ed","1b3347"],
	"white_duck":[1.04,.48,"fff9f0","e8e7e4","bcc4cc"],
	"mallard_duck":[1.1,.46,"89796c","354c91","393e45"],
	"horned_owl":[1.19,.59,"946039","ba8855","69452e"],
	"earless_owl":[1.16,.57,"977e69","c6a889","695342"],
}
var arms: Array[Node3D] = []
var tips: Array[Node3D] = []
var socket: BoneAttachment3D
var length: float

func _init(rig: Skeleton3D, axes: Basis, species: String) -> void:
	var spec: Array = PLUMAGE[species]
	length = spec[0]
	socket = BoneAttachment3D.new()
	rig.add_child(socket)
	socket.bone_name = "Spine"
	socket.hide()
	var pivot := Node3D.new()
	socket.add_child(pivot)
	pivot.basis = axes.inverse()
	var inner := _fan(spec,false)
	var outer := _fan(spec,true)
	for side in [-1.,1.]:
		var mirror := Node3D.new()
		pivot.add_child(mirror)
		mirror.scale.x = side
		var arm := MeshInstance3D.new()
		arm.mesh = inner
		mirror.add_child(arm)
		arm.position = Vector3(.135,.115,-.05)
		arms.append(arm)
		var tip := MeshInstance3D.new()
		tip.mesh = outer
		arm.add_child(tip)
		tip.position = Vector3(length*.364,.01,.035)
		tips.append(tip)

func flap(air: float, angle: float, lag: float, sweep: float) -> void:
	socket.visible = air>.015
	if not socket.visible:
		return
	for i in 2:
		arms[i].rotation = Vector3(-.33,-sweep,angle)
		arms[i].scale = Vector3(maxf(.01,air),air,air)
		tips[i].rotation = Vector3(-.10,-.10-.5*sweep,lag)

static func _fan(spec: Array, outer: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var span: float = spec[0]
	var width: float = spec[1]
	# Tapered, overlapping quills. Each has a raised central ridge and underside.
	for i in 8:
		var t := float(i)/7.
		var base := Vector3(0,.015*t,(t-.40)*width*.63)
		var reach := .61-.24*t*t if outer else .54-.10*t*t
		var end := Vector3(span*reach,.042-.063*t,(t-.36)*width+.04)
		var shade := Color(spec[4] if outer else spec[3] if i>=5 else spec[2])
		var w := Vector3(0,0,width*.143)
		var ridge := base.lerp(end,.52)
		var rim := [base-w,ridge-w,end-w*.48,end+Vector3(.033,0,0),end+w*.48,ridge+w,base+w]
		for face in [-1.,1.]:
			for j in rim.size():
				var a: Vector3 = rim[j]
				var b: Vector3 = rim[(j+1)%rim.size()]
				st.set_color(shade.lightened(.04*(i%2)))
				st.add_vertex(ridge+Vector3(0,face*.032,0))
				st.add_vertex(a if face>0 else b)
				st.add_vertex(b if face>0 else a)
	st.generate_normals()
	st.set_material(coat())
	return st.commit()

static func coat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
