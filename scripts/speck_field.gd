extends Node3D
## 부스러기처럼 작고 많은 것을 같은 모양끼리 묶어 한 번에 그린다 (v5.6).
## 능력을 다 키우고 사료를 이어 던지면 조각이 5백 개를 넘는다. 하나씩 노드로 두면 그리기 명령만 9백 번이 든다.
## 쓰는 쪽은 add()로 받은 조각의 자리·기울기·크기를 바꾸고, 다 바꾼 뒤 flush()를 한 번 부른다.

class Speck extends RefCounted:
	var position := Vector3.ZERO
	var rotation := Vector3.ZERO
	var size := 1.0
	var visible := true
	var look := ""                 # 모양의 이름
	var at := 0                    # 같은 모양끼리 모은 줄에서의 자리

var _sheets := {}                  # 모양의 이름 → {"batch": MultiMesh, "list": Array}

## dress(node)는 그 모양을 처음 쓸 때 한 번만 불려, 그물과 재질을 입힌다.
func add(look: String, dress: Callable, at: Vector3) -> Speck:
	if not _sheets.has(look):
		_sheets[look] = _sheet(dress)
	var list: Array = _sheets[look].list
	var speck := Speck.new()
	speck.look = look
	speck.at = list.size()
	speck.position = at
	list.append(speck)
	return speck

func _sheet(dress: Callable) -> Dictionary:
	var model := MeshInstance3D.new()
	dress.call(model)
	var mesh: Mesh = model.mesh.duplicate()
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i,model.get_active_material(i))
	model.free()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = 32
	batch.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-60,-5,-60),Vector3(120,30,120))
	add_child(node)
	return {"batch":batch,"list":[]}

## 그 모양을 감싸는 상자 (크기 1일 때)
func box(look: String) -> AABB:
	return (_sheets[look].batch as MultiMesh).mesh.get_aabb()

func drop(speck: Speck) -> void:
	var list: Array = _sheets[speck.look].list
	var last: Speck = list.pop_back()
	if last!=speck:
		list[speck.at] = last
		last.at = speck.at

func count() -> int:
	var sum := 0
	for sheet: Dictionary in _sheets.values():
		sum += sheet.list.size()
	return sum

func flush() -> void:
	for sheet: Dictionary in _sheets.values():
		var list: Array = sheet.list
		var batch: MultiMesh = sheet.batch
		if list.size()>batch.instance_count:
			batch.instance_count = list.size()*2      # 자리를 늘리면 적어 둔 것이 지워지지만, 아래에서 모두 새로 적는다
		var n := 0
		for speck: Speck in list:
			if speck.visible:
				batch.set_instance_transform(n,Transform3D(Basis.from_euler(speck.rotation).scaled(Vector3.ONE*speck.size),speck.position))
				n += 1
		if batch.visible_instance_count!=n:
			batch.visible_instance_count = n
