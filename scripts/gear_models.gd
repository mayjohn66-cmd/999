extends RefCounted
## 손 도구 7종과 자동 살포기 4종의 모델 (ADR-048 · ADR-049).
## 손 도구는 받은 모델을 tools/pack_gear.py로 바로 세워 싼 것이고, 살포기는 광장 소품과 결을 맞춰 tools/build_gear.py로 빚은 저폴리다.
## 앞은 −Z, 손 도구의 원점은 쥐는 자리, 살포기의 원점은 바닥 한가운데.
## 손 도구의 움직이는 부분은 "Move" 노드나 모프이고, 살포기는 이름 붙은 부품이다. 살포기의 부품은 함께 움직이는 것끼리 묶어 그린다 (low_poly.gd).

const LowPoly = preload("res://scripts/low_poly.gd")

const DIR := "res://assets/models/gear/"
## 처음 꺼낼 때 화면이 멈칫하지 않게 스크립트와 함께 읽어 둔다.
const MODELS := {
	"tool_basket": preload("res://assets/models/gear/tool_basket.glb"),
	"tool_slingshot": preload("res://assets/models/gear/tool_slingshot.glb"),
	"tool_racket": preload("res://assets/models/gear/tool_racket.glb"),
	"tool_blower": preload("res://assets/models/gear/tool_blower.glb"),
	"tool_bazooka": preload("res://assets/models/gear/tool_bazooka.glb"),
	"tool_drone_remote": preload("res://assets/models/gear/tool_drone_remote.glb"),
	"tool_orbital_btn": preload("res://assets/models/gear/tool_orbital_btn.glb"),
	"prop_auto_sprinkler": preload("res://assets/models/gear/prop_auto_sprinkler.glb"),
	"prop_auto_catapult": preload("res://assets/models/gear/prop_auto_catapult.glb"),
	"prop_auto_kiosk": preload("res://assets/models/gear/prop_auto_kiosk.glb"),
	"prop_auto_turret": preload("res://assets/models/gear/prop_auto_turret.glb"),
}
const PAINT := preload("res://scripts/gear.gdshader")
const FACET := preload("res://scripts/facet.gdshader")
const CLEAR := preload("res://scripts/glass.gdshader")
## 살포기에서 움직이는 부품. 도는 것은 Move 하나이고, 나머지는 미끄러진다: 끝까지 밀렸을 때 옮겨지는 만큼
const SLIDES := {"Drawer":Vector3(0,0,-.10),"MuzzleLeft":Vector3(0,0,.13),"MuzzleRight":Vector3(0,0,.13)}

static var _paints := {}               # 파일 이름 → 재질
static var _lumps := {}                # 살포기 → 묶어 둔 덩어리

static func path(model: String) -> String:
	return DIR+model+".glb"

## 모델 하나를 새로 꺼낸다. in_hand면 1인칭 손과 같은 빛을 받고, indoors면 광장의 하늘빛을 받지 않는다.
static func make(model: String, in_hand := false, indoors := false) -> Node3D:
	if model.begins_with("prop_auto_"):
		return _machine(model,indoors)
	var node: Node3D = (MODELS[model] as PackedScene).instantiate()
	var base_key := "%s:%s:%s"%[model,in_hand,indoors]
	for part: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		if part.name=="Glass":                    # 투명한 창은 덮개에 붙어 함께 여닫힌다
			if not _paints.has("glass"):
				_paints.glass = ShaderMaterial.new()
				_paints.glass.shader = CLEAR
			part.material_override = _paints.glass
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.remove_child(part)
			part.owner = null
			part.position = Vector3.ZERO
			node.get_node("Move").add_child(part)
			continue
		var keycap := model=="tool_orbital_btn" and part.name=="Button"
		var key := base_key+"/cap" if keycap else base_key
		if not _paints.has(key):
			var mat := ShaderMaterial.new()
			mat.shader = PAINT
			mat.set_shader_parameter("paint",(part.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
			mat.set_shader_parameter("in_hand",in_hand)
			mat.set_shader_parameter("keycap",keycap)
			_paints[key] = mat
		part.material_override = _paints[key]
	return node

static func _machine(model: String, indoors: bool) -> Node3D:
	var root := Node3D.new()
	root.name = model
	var nodes: Array[Node3D] = []
	for lump: Dictionary in _weld(model):
		var node := MeshInstance3D.new()
		node.name = lump.name
		node.position = lump.at
		node.set_meta("rest",lump.at)
		(root if lump.up<0 else nodes[lump.up]).add_child(node)
		nodes.append(node)
		for skin: Dictionary in lump.skins:
			var part := node
			if skin.kind!="paint":                    # 비치는 창이나 그림이 붙은 부품을 갈아 끼웠을 때
				part = MeshInstance3D.new()
				node.add_child(part)
			part.mesh = skin.mesh
			part.material_override = _wear(model,skin,indoors)
	return root

## 살포기 하나의 부품들을 묶는다. 처음 한 번만 한다.
static func _weld(model: String) -> Array[Dictionary]:
	if not _lumps.has(model):
		var source: Node = (MODELS[model] as PackedScene).instantiate()
		_lumps[model] = LowPoly.weld(source,Vector3.ZERO,["Move"]+SLIDES.keys())
		source.free()
	return _lumps[model]

## 살포기를 살 때 화면이 멈칫하지 않게 미리 묶어 둔다.
static func warm() -> void:
	for model: String in MODELS:
		if model.begins_with("prop_auto_"):
			_weld(model)

static func _wear(model: String, skin: Dictionary, indoors: bool) -> ShaderMaterial:
	var key := "%s:%s:%s"%[model,indoors,skin.kind if skin.art==null else str(skin.art.get_instance_id())]
	if not _paints.has(key):
		var mat := ShaderMaterial.new()
		match String(skin.kind):
			"paint":
				mat.shader = FACET
				mat.set_shader_parameter("indoors",indoors)
			"art":
				mat.shader = PAINT
				mat.set_shader_parameter("paint",skin.art.albedo_texture)
			_:
				mat.shader = CLEAR
		_paints[key] = mat
	return _paints[key]

## 살포기의 미끄러지는 부품을 민다 (서랍 열기 "Drawer", 포구 밀림 "MuzzleLeft" · "MuzzleRight"). 그 부품이 없는 모델이면 아무 일도 없다.
static func slide(model: Node3D, part: String, amount: float) -> void:
	var node := model.find_child(part,true,false) as Node3D
	if node:
		node.position = node.get_meta("rest")+SLIDES[part]*amount

## 손 도구의 모프(고무줄 당기기 "Pull", 단추 누르기 "Press")를 움직인다.
static func morph(node: Node3D, shape: String, amount: float) -> void:
	for part: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		var at := part.find_blend_shape_by_name(shape)
		if at>=0:
			part.set_blend_shape_value(at,amount)

## 스마트폰의 상품 사진: 가장 알아보기 쉬운 쪽을 카메라(+Z)로 돌려 세운다. 맨손은 1인칭 손 그대로다.
static func photo_model(id: String) -> Node3D:
	var row := IncData.ultimate() if id==IncData.ultimate().id else IncData.get_tool(id)
	if row.is_empty():
		row = IncData.get_dispenser(id)
	var holder := Node3D.new()
	var model: Node3D = _open_hand() if id==IncData.START_TOOL else make(row.model,false,true)
	holder.add_child(model)
	model.basis = Basis.from_euler(PHOTO_TURN[id]*PI/180.,EULER_ORDER_ZXY)
	return holder

## 도(°). y만큼 돌려세우고, x만큼 카메라 쪽으로 숙이고, z만큼 화면에서 기울인다.
const PHOTO_TURN := {
	"tool_01_hand": Vector3(56.1,-142.2,-32.8),
	"tool_02_basket": Vector3(38,0,-8), "tool_03_slingshot": Vector3(14,215,10), "tool_04_racket": Vector3(0,16,-38),
	"tool_05_blower": Vector3(16,118,-8), "tool_06_bazooka": Vector3(14,125,-8), "tool_07_drone": Vector3(12,-16,-8),
	"tool_08_orbital": Vector3(30,-32,0),
	"auto_01_sprinkler": Vector3(20,28,0), "auto_02_catapult": Vector3(20,132,0), "auto_03_feeder_booth": Vector3(16,148,0),
	"auto_04_bread_turret": Vector3(16,140,0),
}

## 사진에 담을 점들. 손은 손목까지만 세고, 소매는 사진 밖으로 이어지게 둔다.
static func outline(holder: Node3D) -> PackedVector3Array:
	var hand := holder.get_child(0).has_meta("hand")
	var out := PackedVector3Array()
	for part: MeshInstance3D in holder.find_children("*","MeshInstance3D",true,false):
		if part.mesh==null:
			continue
		var to := Transform3D.IDENTITY
		var up: Node = part
		while up!=holder:
			if up is Node3D:
				to = (up as Node3D).transform*to
			up = up.get_parent()
		for s in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(s)
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if hand else PackedVector2Array()
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for i in points.size():
				if not hand or uv[i].y>.5:          # 손 그림에서 소매는 위쪽 절반, 살은 아래쪽 절반
					out.append(to*points[i])
	return out

static func _open_hand() -> Node3D:
	var rig := DioramaBuilder.build_fp_hand_rig(1,0.)
	var fingers: DioramaBuilder.Fingers = rig.fingers
	fingers.hold_food(1.,.09)
	rig.root.position = Vector3.ZERO
	rig.root.set_meta("hand",true)
	return rig.root
