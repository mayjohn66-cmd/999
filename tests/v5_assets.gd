extends SceneTree
## 자산 시험 (v5.5): 모델, 사진, 소리, 글자가 게임이 바라는 대로 있는지 본다.
##   HOME=$(mktemp -d) godot --headless --path . -s res://tests/v5_assets.gd
## 마지막 줄이 V5_ASSETS_OK면 통과. "사진이 낡았다"가 나오면 tools/bake_*_photos.gd를 다시 돌린다.

const HEAVY := 5000              # 이보다 삼각형이 많은 동물은 멀리서 볼 가벼운 모양(LOD)이 있어야 한다
const MOST := 100000             # 가까이에서 보는 모양 하나의 삼각형

var _checks := 0
var _fails := 0

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL: ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	_photos()
	_models()
	_ground()
	_words()
	_scripts()
	print("%d개 확인, %d개 실패" % [_checks, _fails])
	print("V5_ASSETS_OK" if _fails == 0 else "V5_ASSETS_FAIL")
	quit(0 if _fails == 0 else 1)

func _json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}

## 상점 사진은 모델을 찍어 둔 것이다. 모델이 바뀌면 다시 찍어야 한다.
func _photos() -> void:
	var photo: GDScript = load("res://scripts/ui/model_photo.gd")
	var clay: GDScript = load("res://scripts/clay_actor.gd")
	var baits := _json(photo.BAKED_DIR + "sources.json")
	for bait in IncData.BAITS:
		var model := "res://assets/models/baits/%s.glb" % bait.id
		_check(ResourceLoader.exists(photo.BAKED_DIR + bait.id + ".png"), bait.id + ": 사진 있음")
		_check(baits.get(bait.id, "") == FileAccess.get_md5(model), bait.id + ": 사진이 낡았다")
	var animals := _json(photo.CREATURE_DIR + "sources.json")
	for def in IncData.COLLECTORS:
		_check(ResourceLoader.exists(photo.CREATURE_DIR + def.id + ".png"), def.id + ": 사진 있음")
		if def.id != "santa":
			_check(animals.get(def.id, "") == FileAccess.get_md5(clay.FOLDER % def.id), def.id + ": 사진이 낡았다")
	for def in IncData.HELPERS:
		_check(ResourceLoader.exists(photo.CREATURE_DIR + def.id + ".png"), def.id + ": 사진 있음")
		_check(animals.get(def.id, "") == FileAccess.get_md5("res://assets/models/%s_rig.glb" % def.kind), def.id + ": 사진이 낡았다")

## [가까이에서 본 삼각형, 가장 가벼운 단계의 삼각형]
func _triangles(path: String) -> Array[int]:
	var node: Node = (load(path) as PackedScene).instantiate()
	var full := 0
	var least := 0
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var data := RenderingServer.mesh_get_surface(part.mesh.get_rid(), i)
			var wide := 2 if int(data.vertex_count) <= 65536 else 4
			var steps: Array = data.get("lods", [])
			full += int(data.index_count) / 3
			least += int(data.index_count) / 3 if steps.is_empty() else int(steps[-1].index_data.size()) / wide / 3
	node.free()
	return [full, least]

## 움직이는 모델이 너무 무거워지지 않게 지킨다.
func _models() -> void:
	var clay: GDScript = load("res://scripts/clay_actor.gd")
	var paths: Array[String] = [clay.LOOKS.mayor.file, "res://assets/models/park/billigeon_statue.glb"]
	for def in IncData.COLLECTORS:
		if def.id != "santa":
			paths.append(clay.FOLDER % def.id)
	for def in IncData.HELPERS:
		paths.append("res://assets/models/%s_rig.glb" % def.kind)
	for path in paths:
		var n := _triangles(path)
		_check(n[0] > 500 and n[0] < MOST, "%s 삼각형 %d" % [path.get_file(), n[0]])
		_check(n[0] < HEAVY or n[1] <= n[0] / 8, "%s: 멀리서 볼 가벼운 모양이 없다 (.import의 generate_lods)" % path.get_file())
	for piece in ["gupo_plaza", "plaza_looks", "plaza_bus", "gupo_props"]:
		var path := "res://assets/models/park/%s.glb" % piece
		_check(ResourceLoader.exists(path), piece + ": 모델 있음")
	print("광장 삼각형 ", _triangles("res://assets/models/park/gupo_plaza.glb")[0])

## 화면에 쓰는 글꼴에 없는 글자가 섞이면 네모로 보인다.
func _words() -> void:
	var font: Font = load("res://scripts/ui_skin.gd").BODY      # 기호는 이 스크립트가 다른 글꼴로 이어 준다
	var bad := {}
	for row: Dictionary in IncData.BAITS + IncData.HELPERS + IncData.UPGRADES + IncData.EQUIPMENTS + IncData.COLLECTORS + IncData.MILESTONES:
		for key: String in row:
			if row[key] is String:
				for c: String in row[key]:
					if c != " " and c != "\n" and c.unicode_at(0) > 127 and not font.has_char(c.unicode_at(0)):
						bad[c] = row.get("id", row.get("title", ""))
	_check(bad.is_empty(), "글꼴에 없는 글자 %s" % bad)
	var blank := []
	for row: Dictionary in IncData.BAITS + IncData.HELPERS + IncData.EQUIPMENTS + IncData.COLLECTORS:
		if String(row.get("name", "")) == "":
			blank.append(row.id)
	_check(blank.is_empty(), "이름 없는 것 %s" % [blank])

## 걷는 지도: 몇 군데의 높이로 지금 광장 모델과 맞는지 본다.
func _ground() -> void:
	var ground: GDScript = load("res://scripts/plaza_ground.gd")
	_check(ground.open(0., 7.4), "시작하는 자리에 설 수 있다")
	_check(absf(ground.height(18., -8.4) - 1.07) < .02, "잔디 스탠드 꼭대기 높이")
	_check(ground.open(18.05, -1.6), "정자 밑에 들어갈 수 있다")
	_check(not ground.open(0., -30.), "청사 안에는 들어가지 못한다")

## 모든 스크립트가 읽힌다.
func _scripts() -> void:
	var folders := ["res://scripts", "res://scripts/ui"]
	for folder: String in folders:
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				var script: Resource = load(folder + "/" + file)
				_check(script is GDScript and (script as GDScript).can_instantiate(), "읽히지 않는 스크립트: " + file)
