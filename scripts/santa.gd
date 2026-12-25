extends RefCounted

const HAT := preload("res://assets/models/props/prop_santa_hat.glb")
const BEARD := preload("res://assets/models/props/prop_santa_beard.glb")

# Crown pivot and width, muzzle pivot and width in Head space (-Z forward).
const FIT := {
	"pigeon": [Vector3(0,.216,.008),.48, Vector3(0,.091,-.091),.315],
	"sparrow": [Vector3(0,.251,.005),.54, Vector3(0,.113,-.107),.37],
	"crow": [Vector3(0,.228,.012),.50, Vector3(0,.093,-.118),.35],
	"seagull": [Vector3(0,.238,.018),.49, Vector3(0,.112,-.111),.34],
	"rat": [Vector3(-.02,.275,-.10),.57, Vector3(-.03,.04,-.29),.39],
	"cat": [Vector3(-.015,.201,-.10),.48, Vector3(-.024,.048,-.20),.37],
	"boss": [Vector3(0,1.285,-.32),.81, Vector3(0,1.085,-.515),.55],
}

static var _curls: ArrayMesh

# Fill out the thin angular bottom of the prop without covering its curled moustache.
static func _beard_curls() -> ArrayMesh:
	if _curls:
		return _curls
	var tuft := SphereMesh.new()
	tuft.radial_segments = 10
	tuft.rings = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in [Vector4(0,-.6,-.33,.33),Vector4(-.25,-.451,-.29,.241),
			Vector4(.25,-.451,-.29,.241),Vector4(-.14,-.583,-.4,.22),
			Vector4(.14,-.583,-.4,.22),Vector4(0,-.49,-.46,.222)]:
		var shape := Basis.from_scale(Vector3(2,2.14,1.45)*part.w)
		st.append_from(tuft,0,Transform3D(shape,Vector3(part.x,part.y,part.z)))
	_curls = st.commit()
	return _curls

static var _wool: StandardMaterial3D

static func wear(parent: Node3D, species: String) -> void:
	var fit: Array = FIT[species]
	var hat: Node3D = HAT.instantiate()
	hat.name = "SantaHat"
	parent.add_child(hat)
	hat.scale = Vector3.ONE * float(fit[1])
	hat.position = fit[0] - Vector3.RIGHT * .104 * float(fit[1])
	var beard: Node3D = BEARD.instantiate()
	beard.name = "SantaBeard"
	parent.add_child(beard)
	beard.scale = Vector3(1,.79,.61) * float(fit[3])
	beard.position = fit[2] + Vector3(0,.009,-.014)
	if not _wool:
		_wool = StandardMaterial3D.new()
		_wool.albedo_color = Color("#e9e5df")
		_wool.roughness = 1.
		_wool.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_wool.cull_mode = BaseMaterial3D.CULL_DISABLED
	var original := beard.get_child(0) as MeshInstance3D
	original.material_override = _wool
	original.scale = Vector3(.92,.69,.96)
	var curls := MeshInstance3D.new()
	curls.mesh = _beard_curls()
	curls.material_override = _wool
	beard.add_child(curls)

static func attach(skeleton: Skeleton3D, species: String) -> void:
	var socket := BoneAttachment3D.new()
	socket.name = "Santa"
	skeleton.add_child(socket)
	socket.bone_name = "Head"
	# ModelPhoto measures bounds before the character enters the tree.
	socket.transform = skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
	wear(socket,species)
