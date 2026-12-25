extends RefCounted

## 산타 모자는 스킨이다(v5.5). 모든 모델이 숨긴 채 갖고 있다가 스킨을 켜면 한꺼번에 쓴다.
const HAT := preload("res://assets/models/props/prop_santa_hat.glb")
const GROUP := &"santa_hat"
static var enabled := false

static func set_enabled(tree: SceneTree, on: bool) -> void:
	enabled = on
	tree.call_group(GROUP,&"set_visible",on)

# Head-local brim center (xyz) and hat width (w). The imported brim is
# offset toward +X and slopes up on that side.
const FIT := {
	"pigeon": Vector4(0,.225,.004,.47),
	"sparrow": Vector4(0,.239,.022,.55),
	"crow": Vector4(0,.243,.012,.49),
	"seagull": Vector4(0,.242,.011,.48),
	"rat": Vector4(-.02,.275,-.10,.57),
	"cat": Vector4(-.015,.201,-.10,.48),
	"boss": Vector4(0,1.285,-.32,.81),
}

static func wear(parent: Node3D, species: String) -> void:
	var fit: Vector4 = FIT[species]
	var hat: Node3D = HAT.instantiate()
	hat.name = "SantaHat"
	hat.visible = enabled
	hat.add_to_group(GROUP)
	parent.add_child(hat)
	hat.scale = Vector3.ONE * fit.w
	var brim := Vector3(.104,0,0)
	if species not in ["rat","cat"]:
		hat.rotation.z = -.115
		brim = Vector3(.15,.079,-.012)
	hat.position = Vector3(fit.x,fit.y,fit.z) - hat.basis * brim

static func attach(skeleton: Skeleton3D, species: String) -> void:
	var socket := BoneAttachment3D.new()
	socket.name = "Santa"
	skeleton.add_child(socket)
	socket.bone_name = "Head"
	# ModelPhoto measures bounds before the character enters the tree.
	socket.transform = skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
	wear(socket,species)
