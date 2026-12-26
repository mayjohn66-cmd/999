extends RefCounted

## 산타 모자는 스킨이다(v5.5). 모든 모델이 숨긴 채 갖고 있다가 스킨을 켜면 한꺼번에 쓴다.
## 원래 있던 모델은 아래 표대로, 파일로 넣은 모델은 model_actor.gd가 찾아낸 정수리에 쓴다.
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
	# 점토 모델 (clay_actor.gd). 카피바라는 머리에 얹은 유자가 쓴다.
	"hen": Vector4(0,.365,-.115,.44),
	"bushtit": Vector4(0,.225,-.085,.60),
	"duck": Vector4(0,.345,-.085,.44),
	"owl": Vector4(0,.265,0,.50),
	"penguin": Vector4(0,.25,0,.58),
	"capybara": Vector4(0,.125,0,.29),
}

static func wear(parent: Node3D, species: String) -> void:
	var fit: Vector4 = FIT[species]
	put(parent,Vector3(fit.x,fit.y,fit.z),fit.w,species in ["rat","cat"])

## parent 기준 at 자리에 너비 wide인 모자를 얹는다. flat이면 챙을 기울이지 않는다.
static func put(parent: Node3D, at: Vector3, wide: float, flat := false) -> void:
	var hat: Node3D = HAT.instantiate()
	hat.name = "SantaHat"
	hat.visible = enabled
	hat.add_to_group(GROUP)
	parent.add_child(hat)
	hat.scale = Vector3.ONE*wide
	var brim := Vector3(.104,0,0)
	if not flat:
		hat.rotation.z = -.115
		brim = Vector3(.15,.079,-.012)
	hat.position = at-hat.basis*brim

static func attach(skeleton: Skeleton3D, species: String, bone := "Head") -> void:
	var socket := BoneAttachment3D.new()
	socket.name = "Santa"
	skeleton.add_child(socket)
	socket.bone_name = bone
	# ModelPhoto measures bounds before the character enters the tree.
	socket.transform = skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	wear(socket,species)
