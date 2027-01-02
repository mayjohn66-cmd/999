extends SceneTree
## 자산 시험 (v5.6): 모델, 사진, 소리, 글자가 게임이 바라는 대로 있는지 본다.
##   HOME=$(mktemp -d) godot --headless --path . -s res://tests/v5_assets.gd
## 마지막 줄이 V5_ASSETS_OK면 통과. "사진이 낡았다"가 나오면 tools/bake_*_photos.gd를 다시 돌린다.

const HEAVY := 5000              # 이보다 삼각형이 많은 동물은 멀리서 볼 가벼운 모양(LOD)이 있어야 한다
const MOST := 100000             # 가까이에서 보는 모양 하나의 삼각형

const Cast = preload("res://scripts/companion_cast.gd")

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
	_companions()
	_fitting()
	await _statures()
	_models()
	await _mayor()
	_lean_models()
	_flock_models()
	_gear()
	_props()
	_swap()
	_ground()
	_words()
	_splash()
	_scripts()
	_pictures()
	_shaders()
	print("%d개 확인, %d개 실패" % [_checks, _fails])
	print("V5_ASSETS_OK" if _fails == 0 else "V5_ASSETS_FAIL")
	quit(0 if _fails == 0 else 1)

func _json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}

## 상점 사진은 모델을 찍어 둔 것이다. 모델이 바뀌면 다시 찍어야 한다.
func _photos() -> void:
	var photo: GDScript = load("res://scripts/ui/model_photo.gd")
	var baits := _json(photo.BAKED_DIR + "sources.json")
	for bait in IncData.BAITS:
		var model := "res://assets/models/baits/%s.glb" % bait.id
		_check(ResourceLoader.exists(photo.BAKED_DIR + bait.id + ".png"), bait.id + ": 사진 있음")
		_check(baits.get(bait.id, "") == FileAccess.get_md5(model), bait.id + ": 사진이 낡았다")
	# 동물: 기획이 그려 준 그림이 먼저고, 그림이 없는 동물과 산타 스킨만 모델을 찍은 사진을 쓴다.
	var animals := _json(photo.CREATURE_DIR + "sources.json")
	var ids := ["santa"]
	for tier in IncData.tiers():
		_check(photo.drawn(tier.id) != null, tier.id + ": 그림 있음")
	for def in IncData.companions():
		if photo.drawn(def.id):
			continue
		ids.append(def.id)
		_check(animals.get(def.id, {}).get("md5", "") == FileAccess.get_md5(Cast.source(def.id)), def.id + ": 사진이 낡았다")
		_check(photo._up_to_date(def.id), def.id + ": 구운 사진을 그대로 쓴다")
	_check(ids == ["santa", "sparrow", "crow", "seagull"], "그림이 없어서 사진을 쓰는 동물: %s" % [ids])
	for id: String in ids:
		_check(ResourceLoader.exists(photo.CREATURE_DIR + id + ".png"), id + ": 사진 있음")
	for file in ResourceLoader.list_directory(photo.CREATURE_DIR):
		_check(not file.ends_with(".png") or file.get_basename() in ids, "쓰지 않는 사진: " + file)
	_drawings(photo)

## 기획이 그려 준 그림: 원본(docs/ui_assets)과 같은 파일이고, 작게 그려도 깨끗하게 밉맵을 갖고, 쓰지 않는 그림이 없다.
func _drawings(photo: GDScript) -> void:
	var used := {}
	for def in IncData.companions():
		used["ico_animal_" + def.id] = true
	for tier in IncData.tiers():
		used["ico_pigeon_" + String(tier.id).get_slice("_", 2)] = true
	for tool in IncData.tools():
		used["ico_" + tool.model] = true
	var last := IncData.ultimate()
	used["ico_" + last.model] = true
	_check(photo.drawn(last.id) != null, last.name + ": 그림 있음")
	for tool in IncData.tools():
		_check(photo.drawn(tool.id) != null or tool.id == "tool_01_hand", tool.name + ": 그림 있음")
	for machine in IncData.dispensers():
		used["ico_" + String(machine.model).trim_prefix("prop_")] = true
		_check(photo.drawn(machine.id) != null, machine.name + ": 그림 있음")
	for up in IncData.upgrades():
		var file := "ico_" + String(up.id).replace("_stat_", "_")
		used[file] = true
		_check(ResourceLoader.exists("res://assets/ui/icons/" + file + ".png"), up.name + ": 그림 있음")
	var files: Array = Array(ResourceLoader.list_directory("res://assets/ui/icons/")).filter(func(f: String) -> bool: return f.ends_with(".png")).map(func(f: String) -> String: return "icons/" + f)
	_check(files.size() == 59, "그림 59장 (%d)" % files.size())
	for name: String in files + ["ui_hud_pigeon_count.png", "ui_hud_coin.png", "ui_hud_whistle.png", "ui_hud_rummage.png"]:
		_check(not name.begins_with("icons/") or used.has(name.get_file().get_basename()), "쓰지 않는 그림: " + name)
		_check(FileAccess.get_md5("res://assets/ui/" + name) == FileAccess.get_md5("res://docs/ui_assets/" + name), name + ": 기획 원본과 같다")
		var texture: Texture2D = load("res://assets/ui/" + name)
		var image := texture.get_image()
		_check(image.has_mipmaps() and image.detect_alpha() != Image.ALPHA_NONE and texture.get_width() <= 192, name + ": 밉맵과 투명 바탕, 알맞은 크기")

## 동물 모델을 넣는 자리: 표와 임시 모델이 28종을 빠짐없이 덮는다.
func _companions() -> void:
	var sheet := {}
	for row in IncData._read_csv(Cast.SHEET):
		sheet[row.id] = row
	var lives: Dictionary = load("res://scripts/plaza_companions.gd").LIVES
	for def in IncData.companions():
		_check(sheet.has(def.id) and Cast.STAND_INS.has(def.id) and lives.has(def.id), def.id + ": 표, 임시 모델, 사는 자리가 있다")
		_check(sheet[def.id].name_ko == def.name, "%s: 이름이 같다 (%s)" % [def.id, sheet[def.id].name_ko])
		_check(def.tall >= .2 and def.tall <= 1., "%s: 기획 표의 키 %.2fm" % [def.id, def.tall])
		_check(float(sheet[def.id].size_mult) >= .5 and float(sheet[def.id].size_mult) <= 2., "%s: 키에 곱하는 배율 %s" % [def.id, sheet[def.id].size_mult])
	_check(sheet.size() == IncData.companions().size() and lives.size() == sheet.size(), "28종 (%d, %d)" % [sheet.size(), lives.size()])
	_check(Cast.strangers.is_empty(), "이름을 알아볼 수 없는 모델 파일 %s (tools/companion_check.gd)" % [Cast.strangers])
	var guide := FileAccess.get_file_as_string(Cast.FOLDER + "README.txt")
	for id: String in sheet:
		_check(guide.contains("%s.glb" % id) and guide.contains(sheet[id].name_ko), id + ": 안내 글에 이름이 있다")
	# 넣은 모델은 읽을 수 있어야 하고, 너무 무겁지 않아야 한다
	for def in IncData.companions():
		if Cast.file(def.id) != "":
			var row: Dictionary = Cast._row(def.id)
			var kit: Dictionary = load("res://scripts/model_actor.gd").prepare(Cast.file(def.id), row.tall, row.turn, row.tilt)
			_check(kit.triangles > 50 and kit.triangles < MOST, "%s: 넣은 모델의 면 %d" % [def.id, kit.triangles])
			_check(absf(kit.crown.x) < row.tall * .14 and kit.crown.z < kit.box.get_center().z, "%s: 얼굴이 앞을 본다 (정수리 %s)" % [def.id, kit.crown])
	# 기획 폴더에 온 모델은 모두 게임에 들어와 있어야 한다
	var packed := _json(Cast.FOLDER + "packed.json")
	var flock := _json(ToonFactory.FLOCK_DIR + "sources.json")
	var breeds := IncData.tiers().slice(1).map(func(tier: Dictionary) -> String: return tier.model)
	for file in DirAccess.get_files_at(DELIVERED):
		if file.get_basename() in breeds:
			_check(flock.get(file.get_basename(), "") == _flock_stamp(file.get_basename()), file + ": 새 모델이 왔다. python3 tools/build_flock_lod.py 를 돌린다")
		elif file.get_extension() == "glb":
			var id := file.get_basename()
			_check(sheet.has(id), "기획 폴더의 모델 이름을 알아본다: " + file)
			var own: bool = Cast.file(id) != "" and FileAccess.get_md5(Cast.file(id)) != packed.get(id, {}).get("packed", "")
			_check(own or packed.get(id, {}).get("source", "") == FileAccess.get_md5(DELIVERED + file), file + ": 새 모델이 왔다. python3 tools/pack_companions.py 를 돌린다")

const DELIVERED := "res://docs/models/creatures/"

## 떼의 모델을 구운 파일의 도장 (tools/build_flock_lod.py의 stamp와 같은 셈). 품종은 길비둘기의 날개를 빌려서 둘 다 본다.
func _flock_stamp(id: String) -> String:
	var home := HashingContext.new()
	home.start(HashingContext.HASH_MD5)
	home.update(FileAccess.get_file_as_bytes("res://assets/models/pigeon2_rig.glb"))
	var first := home.finish()
	if id == "pigeon":
		return first.hex_encode()
	var both := HashingContext.new()
	both.start(HashingContext.HASH_MD5)
	both.update(FileAccess.get_file_as_bytes(DELIVERED + id + ".glb"))
	both.update(first)
	return both.finish().hex_encode()

## 넣은 파일의 방향, 세우기, 키, 정수리: 있던 모델을 넣은 것처럼 손질해 본다.
func _fitting() -> void:
	var actor: GDScript = load("res://scripts/model_actor.gd")
	for file: String in ["pigeon.glb", "collectors/hen.glb", "collectors/owl.glb", "collectors/capybara.glb", "rat_rig.glb"]:
		var plain: Dictionary = actor.prepare("res://assets/models/" + file, .8, 0.)
		var box: AABB = plain.box
		_check(absf(box.size.y - .8) < .02 and absf(box.position.y) < .02, "%s: 키를 맞추고 바닥에 선다 %s" % [file, box])
		var crown: Vector4 = plain.crown
		_check(crown.y > .8 * .55 and crown.y <= .8 and crown.z < box.get_center().z + .06 and absf(crown.x) < .12 and crown.w > .15 and crown.w < .42, "%s: 정수리를 찾는다 %s" % [file, crown])
		var back: Dictionary = actor.prepare("res://assets/models/" + file, .8, 180.)
		_check(absf(back.box.size.z - box.size.z) < .02 and absf(back.box.position.z + box.end.z) < .12, file + ": 반대로 돌린다")
		var lying: Dictionary = actor.prepare("res://assets/models/" + file, .8, 0., 90.)
		_check(absf(lying.box.size.y - .8) < .02 and absf(lying.box.size.z / .8 - box.size.y / box.size.z) < .04, "%s: 눕힌 모델을 세운다 %s" % [file, lying.box.size])
	_check(actor.prepare("res://assets/models/rat_rig.glb", .8, 0.).has("scene") and actor.prepare("res://assets/models/pigeon.glb", .8, 0.).has("mesh"), "동작이 있는 모델과 없는 모델을 가른다")

## 자세를 잡은 모델의 발끝에서 정수리까지. 뼈대가 있으면 꼭짓점을 뼈대대로 옮겨서 잰다.
func _height(who: Node3D) -> float:
	var low := INF
	var high := -INF
	for part: MeshInstance3D in who.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or part.mesh is PrimitiveMesh or not part.is_visible_in_tree():
			continue                     # 바닥 그늘과 벗어 둔 산타 모자
		var skeleton := part.get_node_or_null(part.skeleton) as Skeleton3D
		if part.skin == null or skeleton == null:
			var box := part.global_transform * part.get_aabb()
			low = minf(low, box.position.y)
			high = maxf(high, box.end.y)
			continue
		var bones: Array[Transform3D] = []
		for i in part.skin.get_bind_count():
			var bone := part.skin.get_bind_bone(i)
			bone = skeleton.find_bone(part.skin.get_bind_name(i)) if bone < 0 else bone
			bones.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone) * part.skin.get_bind_pose(i))
		for s in part.mesh.get_surface_count():
			var a := part.mesh.surface_get_arrays(s)
			var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			for i in points.size():
				var y := 0.
				for k in weights.size() / points.size():
					var at: int = i * (weights.size() / points.size()) + k
					if weights[at] > 0.:
						y += weights[at] * (bones[a[Mesh.ARRAY_BONES][at]] * points[i]).y
				low = minf(low, y)
				high = maxf(high, y)
	return high - low

## 광장의 동물은 기획 표에 적힌 키(m)대로 선다. 모델이 바뀌어도 게임이 아는 크기와 어긋나면 안 된다.
func _statures() -> void:
	var lod: GDScript = load("res://scripts/flock_lod.gd")
	for tier in IncData.tiers():
		_check(tier.index == 0 or ToonFactory.breed(tier.index) == tier.model, "%s: 전용 모델이 있다" % tier.name)
		for level: int in lod.LEVELS:
			var box: AABB = lod.bird(level, false, null, tier.index).get_aabb()
			_check(absf(box.end.y - 1.) < (.035 if level < 3 else .06) and absf(box.position.y) < .02, "%s 모델 %d: 배율 1에서 키가 1m다 %s" % [tier.name, level, box])
			_check(absf(box.get_center().x) < .05, "%s 모델 %d: 좌우 한가운데에 선다 %s" % [tier.name, level, box])
		var bird: Node3D = ToonFactory.pigeon(tier.index)
		root.add_child(bird)
		await process_frame
		_check(absf(_height(bird) - ToonFactory.BIRD_TALL) < .02, "%s: 혼자 움직이는 새의 키 %.3f (ToonFactory.BIRD_TALL %.2f)" % [tier.name, _height(bird), ToonFactory.BIRD_TALL])
		# 관절이 있든 없든 같은 이름의 동작을 그대로 부릴 수 있어야 한다
		for clip: StringName in [&"Idle", &"Walk", &"Peck", &"Flap", &"Takeoff", &"Flight", &"Landing"]:
			ToonFactory.sample_rigged_bird(bird, clip, .1)
		ToonFactory.pose_bird(bird, .3, 1.)
		ToonFactory.feed_bird(bird, .1)
		_check(ToonFactory.strike(tier.index) > .3 and ToonFactory.strike(tier.index) < .8, "%s: 부리가 닿는 거리 %.2f" % [tier.name, ToonFactory.strike(tier.index)])
		bird.free()
	var wrong := []
	for def in IncData.companions():
		var actor: Node3D = Cast.add(root, def.id)
		await process_frame
		var want: float = def.tall * Cast._row(def.id).size
		if absf(_height(actor) / want - 1.) > .03:
			wrong.append("%s %.2f (표 %.2f)" % [def.id, _height(actor), want])
		actor.free()
	_check(wrong.is_empty(), "동료 28종이 표의 키대로 선다 %s" % [wrong])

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
	var paths: Array[String] = []
	for id: String in Cast.STAND_INS:
		var own: String = Cast.source(id)
		if Cast.file(id) == "" and not own.ends_with("2_rig.glb") and not own in paths:      # 새는 flock_lod가 따로 줄인다
			paths.append(own)
	for path in paths:
		var n := _triangles(path)
		_check(n[0] > 500 and n[0] < MOST, "%s 삼각형 %d" % [path.get_file(), n[0]])
		_check(n[0] < HEAVY or n[1] <= n[0] / 8, "%s: 멀리서 볼 가벼운 모양이 없다 (.import의 generate_lods)" % path.get_file())
	for piece in ["gupo_plaza", "plaza_looks", "plaza_bus", "gupo_props"]:
		var path := "res://assets/models/park/%s.glb" % piece
		_check(ResourceLoader.exists(path), piece + ": 모델 있음")
	print("광장 삼각형 ", _triangles("res://assets/models/park/gupo_plaza.glb")[0])

## 시장님: 납품 파일에 tools/rig_mayor.py가 관절과 표정 자리를 넣은 것. 눈동자와 입은 셰이더가 그린다.
func _mayor() -> void:
	var path: String = load("res://scripts/clay_actor.gd").LOOKS.mayor.file
	var file := FileAccess.open(path, FileAccess.READ)
	file.seek(12)
	var long := file.get_32()
	file.seek(20)
	var doc: Dictionary = JSON.parse_string(file.get_buffer(long).get_string_from_utf8())
	_check(doc.asset.get("extras", {}).get("source", "") == FileAccess.get_md5("res://docs/models/characters/mayor_bald.glb"),
		"시장님: 새 모델이 왔다. python3 tools/rig_mayor.py 를 돌린다")
	var mayor: Node3D = load("res://scripts/mayor_actor.gd").new()
	root.add_child(mayor)
	mayor.setup()
	var rig: Skeleton3D = mayor._skeleton
	var skin: MeshInstance3D = rig.find_children("*", "MeshInstance3D", true, false)[0]
	var a := skin.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	_check(index.size() / 3 > 5900 and index.size() / 3 <= 5994, "시장님 삼각형 %d" % (index.size() / 3))
	var loose := 0
	for i in points.size():
		if absf(weights[i * 4] + weights[i * 4 + 1] + weights[i * 4 + 2] + weights[i * 4 + 3] - 1.) > .01:
			loose += 1
	_check(loose == 0, "시장님: 관절을 덜 따르는 점 %d개" % loose)
	# 그려져 있던 눈동자와 다문 입은 지웠다 (안 지우면 셰이더가 그린 것과 겹쳐 두 벌로 보인다)
	var art: Image = (mayor.ART as Texture2D).get_image()
	art.decompress()
	for spot: Array in [[Vector2(.0761, 1.4098), .80], [Vector2(-.0779, 1.4098), .80], [Vector2(0, 1.2880), .45], [Vector2(.035, 1.2845), .45], [Vector2(-.035, 1.2845), .45]]:
		var tone := _face_tone(a, art, spot[0])
		_check(tone.a > 0. and tone.v > spot[1] and tone.get_luminance() > spot[1], "시장님 얼굴 %s에 그려진 것이 남았다 %s" % [spot[0], tone])
	# 달릴 때: 딛는 발이 땅에 닿는다
	var joint := func(k: int) -> int:         # 그물에 적힌 번호는 스킨의 차례다
		return rig.find_bone(skin.skin.get_bind_name(k)) if skin.skin.get_bind_name(k) != &"" else skin.skin.get_bind_bone(k)
	var shoes: Array[int] = []
	for i in points.size():
		if weights[i * 4] > .9 and rig.get_bone_name(joint.call(bones[i * 4])).begins_with("Foot"):
			shoes.append(i)
	_check(shoes.size() > 200, "시장님 신발의 점 %d개" % shoes.size())
	var lowest := 9.
	var highest := -9.
	for i in 90:
		mayor.position.z -= 3.9 / 60.
		mayor.advance(1. / 60.)
		if i < 30 or i % 3 > 0:
			continue
		var low := 9.
		for v in shoes:
			var b: int = joint.call(bones[v * 4])
			low = minf(low, (rig.get_bone_global_pose(b) * rig.get_bone_global_rest(b).affine_inverse() * points[v]).y)
		lowest = minf(lowest, low)
		highest = maxf(highest, low)
	_check(lowest > -.02 and highest < .05, "시장님이 달릴 때 발이 땅에 닿는다 (%.3f ~ %.3f)" % [lowest, highest])
	# 확성기는 어디를 보든 입에 붙어 있다
	mayor.megaphone = 1.
	for look: Vector3 in [Vector3(0, 1.4, -4), Vector3(0, -3.4, -8), Vector3(-3, 1.4, -3), Vector3(3, 2.4, -3)]:
		mayor.gaze_at = mayor.position + look
		for i in 60:
			mayor.advance(1. / 60.)
		await process_frame                # 손에 든 것은 한 프레임 뒤에 손을 따라간다
		var lips: Vector3 = rig.get_bone_global_pose(rig.find_bone("Head")) * mayor.LIPS
		var pipe: Vector3 = rig.global_transform.affine_inverse() * (mayor._horn.global_transform * mayor.PIPE)
		_check(lips.distance_to(pipe) < .02 and mayor._horn.visible, "확성기가 입에서 %.3fm 떨어졌다 (보는 곳 %s)" % [lips.distance_to(pipe), look])
	mayor.megaphone = 0.
	mayor.surrender = 1.
	for i in 60:
		mayor.advance(1. / 60.)
	await process_frame
	var ground: float = mayor.position.y
	_check(mayor._flag.visible and not mayor._horn.visible and mayor._flag.global_position.y - ground > 1.25, "백기를 머리 옆까지 든다 (%.2f)" % (mayor._flag.global_position.y - ground))
	_check(absf(mayor.crown().y - ground - 1.64) < .04, "첫 새가 앉을 정수리 %.2f" % (mayor.crown().y - ground))
	mayor.free()

## 얼굴의 자리(UV2, m)를 앞에서 본 색. 덮는 면이 없으면 알파가 0이다.
func _face_tone(a: Array, art: Image, at: Vector2) -> Color:
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var tone := Color(0, 0, 0, 0)
	var front := 9.
	for t in range(0, index.size(), 3):
		var p := [points[index[t]], points[index[t + 1]], points[index[t + 2]]]
		if p[0].y < 1.2 or p[0].z > -.1:
			continue
		var ab := Vector2(p[1].x - p[0].x, p[1].y - p[0].y)
		var ac := Vector2(p[2].x - p[0].x, p[2].y - p[0].y)
		var d := ab.cross(ac)
		if absf(d) < 1e-9:
			continue
		var r := at - Vector2(p[0].x, p[0].y)
		var u := r.cross(ac) / d
		var v := ab.cross(r) / d
		if u < 0. or v < 0. or u + v > 1.:
			continue
		var z: float = p[0].z * (1. - u - v) + p[1].z * u + p[2].z * v
		if z < front:
			front = z
			var uv := uvs[index[t]] * (1. - u - v) + uvs[index[t + 1]] * u + uvs[index[t + 2]] * v
			tone = art.get_pixelv(Vector2i(uv * Vector2(art.get_size())))
	return tone

## 게임을 켤 때 불러오는 모델은 그림이 가벼워야 한다. 큰 그림이 든 모델은 assets/models/lean_import.gd로 들인다
## (.import의 import_script/path). 2048 그림을 그대로 들이면 모델 하나가 48~64MB를 쓴다. 광장에 선 저폴리 물건에는 그림이 아예 없다.
func _lean_models() -> void:
	for path: String in load("res://scripts/boot.gd").PARTS:
		if path.get_extension() != "glb":
			continue
		var pictures := {}
		var one: Node = (load(path) as PackedScene).instantiate()
		for part: MeshInstance3D in one.find_children("*", "MeshInstance3D", true, false):
			for i in part.mesh.get_surface_count():
				var mat := part.mesh.surface_get_material(i) as BaseMaterial3D
				for slot in BaseMaterial3D.TEXTURE_MAX if mat else 0:
					var art := mat.get_texture(slot)
					if art:
						pictures[art] = art.get_image().get_data_size() / 1048576.
		one.free()
		var weight: float = pictures.values().reduce(func(a: float, b: float) -> float: return a + b, 0.)
		if path.contains("/park/") or path.contains("prop_auto_"):
			_check(pictures.is_empty(), "%s: 저폴리인데 그림이 %.1fMB 들었다" % [path.get_file(), weight])
		else:
			_check(weight > 1. and weight < 4., "%s: 그림이 1~4MB여야 하는데 %.1fMB다" % [path.get_file(), weight])

## 새를 한쪽에서 본 작은 그림(36 x 36). 한 칸은 네 자리의 평균이라 화면에서 멀리 볼 때처럼 잔무늬가 섞인다.
## 새가 없는 칸은 알파가 0이다. pose 0은 선 자세, 1~3은 나는 자세.
const TINY := 36
const FINE := TINY * 2

func _glimpse(data: Dictionary, pose: int, view: Basis) -> PackedColorArray:
	var a: Array = (data.mesh as ArrayMesh).surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var tones: PackedColorArray = a[Mesh.ARRAY_COLOR]
	for i in tones.size():
		if uvs[i].x < -1.5:              # 그림이 없는 깃은 색을 UV2.y에 접어 둔다
			tones[i] = ToonFactory.unfold_color(a[Mesh.ARRAY_TEX_UV2][i].y)
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var moves: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0+pose-1] if pose > 0 else PackedFloat32Array()
	var picture: Image = data.albedo_tex.get_image()
	if picture.is_compressed():
		picture.decompress()
	var side := picture.get_width()
	var flat := PackedVector3Array()
	for i in points.size():
		var p := points[i]
		if pose > 0:
			p += Vector3(moves[i*3], moves[i*3+1], moves[i*3+2])
		flat.append(view * (p - Vector3(0, .55, 0)) * FINE / 2.3 + Vector3(FINE, FINE, 0) * .5)
	var out := PackedColorArray()
	out.resize(FINE * FINE)
	out.fill(Color(0, 0, 0, 0))
	var depth := PackedFloat32Array()
	depth.resize(FINE * FINE)
	depth.fill(-INF)
	for t in range(0, index.size(), 3):
		var p := flat[index[t]]
		var u := flat[index[t+1]] - p
		var v := flat[index[t+2]] - p
		var det := u.x * v.y - u.y * v.x
		if det > -1e-9:
			continue                     # 뒤를 보는 면
		var low := p.min(p + u).min(p + v)
		var high := p.max(p + u).max(p + v)
		for y in range(maxi(0, floori(low.y)), mini(FINE, ceili(high.y))):
			for x in range(maxi(0, floori(low.x)), mini(FINE, ceili(high.x))):
				var dx := x + .5 - p.x
				var dy := y + .5 - p.y
				var j := (dx * v.y - dy * v.x) / det
				var k := (u.x * dy - u.y * dx) / det
				if j < 0. or k < 0. or j + k > 1.:
					continue
				var z := p.z + u.z * j + v.z * k
				if z <= depth[y * FINE + x]:
					continue
				depth[y * FINE + x] = z
				var tone := tones[index[t]] * (1. - j - k) + tones[index[t+1]] * j + tones[index[t+2]] * k
				var at := uvs[index[t]] * (1. - j - k) + uvs[index[t+1]] * j + uvs[index[t+2]] * k
				if at.x > -1.5:
					tone *= picture.get_pixel(int(fposmod(at.x, 1.) * side) % side, int(fposmod(at.y, 1.) * side) % side)
				out[y * FINE + x] = Color(tone.r, tone.g, tone.b, 1.)
	var small := PackedColorArray()
	for y in range(0, FINE, 2):
		for x in range(0, FINE, 2):
			var sum := Color(0, 0, 0, 0)
			for k in [y * FINE + x, y * FINE + x + 1, (y + 1) * FINE + x, (y + 1) * FINE + x + 1]:
				sum += out[k]
			small.append(Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a, 1.) if sum.a >= 2. else Color(0, 0, 0, 0))
	return small

## 멀리 있는 새는 가까운 새에서 면만 줄인 모델이다. 윤곽과 색이 같아야 멀어질 때 다른 새로 바뀌어 보이지 않는다.
## 단계마다 [가장 많은 면, 원래 모델과 겹치는 윤곽, 색의 차]
const FLOCK := [[], [900, .94, .04], [340, .87, .05], [160, .82, .07], [120, .77, .08]]
const BREEDS := [[], [1250, .90, .06], [500, .84, .065], [240, .77, .085], [160, .75, .085]]     # 볏, 왕관, 고리, 빌린 날개가 있어 면이 더 많고 무늬가 잘다

func _flock_models() -> void:
	var toon: GDScript = load("res://scripts/toon_factory.gd")
	var made := _json(toon.FLOCK_DIR + "sources.json")
	var views := {"옆": Basis(Vector3.UP, PI * .5), "앞": Basis(Vector3.UP, PI * .9), "뒤 위": Basis(Vector3.RIGHT, .5) * Basis(Vector3.UP, .4)}
	_check(FLOCK.size() == load("res://scripts/flock_lod.gd").LEVELS, "단계의 수")
	for tier in IncData.tiers():
		var species: String = tier.model
		var limits: Array = FLOCK if tier.index == 0 else BREEDS
		_check(made.get(species, "") == _flock_stamp(species), species + ": 먼 모델이 낡았다 (tools/build_flock_lod.py)")
		var least := PackedFloat32Array([1, 1, 1, 1, 1])
		var worst := PackedFloat32Array([0, 0, 0, 0, 0])
		for name: String in views:
			for pose in [0, 3]:
				var near := _glimpse(toon.flock_mesh(species), pose, views[name])
				for level in range(1, FLOCK.size()):
					var far := _glimpse(toon.flock_mesh(species, false, level), pose, views[name])
					var both := 0
					var any := 0
					var off := 0.
					for i in near.size():
						any += int(near[i].a + far[i].a > 0.)
						if near[i].a * far[i].a > 0.:
							both += 1
							off += (absf(near[i].r - far[i].r) + absf(near[i].g - far[i].g) + absf(near[i].b - far[i].b)) / 3.
					least[level] = minf(least[level], float(both) / any)
					worst[level] = maxf(worst[level], off / both)
		var rows := []
		for level in FLOCK.size():
			var a: Array = toon.flock_mesh(species, false, level).mesh.surface_get_arrays(0)
			var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var spread: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM2]
			var tip := 0
			var crown := 0
			for i in points.size():
				if absf(points[i].x + spread[i*3]) > absf(points[tip].x + spread[tip*3]):
					tip = i
				if points[i].y > points[crown].y:
					crown = i
			if tier.index == 0:
				_check(a[Mesh.ARRAY_TEX_UV2][tip].x > .9 and a[Mesh.ARRAY_TEX_UV2][crown].x < .1, "%s 모델 %d: 고개를 돌릴 때 날개는 돌지 않는다" % [species, level])
				continue
			var joint: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM3]
			crown = -1
			var beak := 0
			var toe := -1
			for i in points.size():
				if joint[i*4+2] > .99 and (crown < 0 or points[i].y > points[crown].y):
					crown = i
				if points[i].z < points[beak].z and points[i].y > .45 and absf(points[i].x) < .1:
					beak = i
				if joint[i*4] > .9 and (toe < 0 or points[i].y < points[toe].y):
					toe = i
			_check(joint[tip*4+3] < .1 and joint[tip*4+2] < .1, "%s 모델 %d: 고개를 돌릴 때 날개는 돌지 않는다" % [species, level])
			_check(joint[beak*4+3] > .9 and joint[crown*4+3] > .9 and points[toe].y < .03 and joint[toe*4+3] < .01, "%s 모델 %d: 머리는 돌고 발은 그 자리다" % [species, level])
		for level in range(1, FLOCK.size()):
			var faces: int = toon.flock_mesh(species, false, level).mesh.surface_get_array_index_len(0) / 3
			rows.append("%d면 %.2f %.3f" % [faces, least[level], worst[level]])
			_check(faces <= limits[level][0], "%s 모델 %d의 면 %d" % [species, level, faces])
			_check(least[level] >= limits[level][1], "%s 모델 %d의 윤곽이 원래와 다르다 (%.2f)" % [species, level, least[level]])
			_check(worst[level] <= limits[level][2], "%s 모델 %d의 색이 원래와 다르다 (%.3f)" % [species, level, worst[level]])
			_check(toon.flock_mesh(species, true, level).mesh.get_surface_count() == 1, "%s 모델 %d에 산타 모자를 얹는다" % [species, level])
		print("%s 먼 모델 (면, 겹치는 윤곽, 색의 차): %s" % [species, " / ".join(rows)])

## 손 도구와 자동 살포기: 받은 모델이 바뀌면 다시 싸야 하고, 움직일 부분이 들어 있어야 한다.
const MOVES := {"prop_auto_sprinkler": ["Move"], "prop_auto_catapult": ["Move"], "prop_auto_turret": ["Move", "MuzzleLeft", "MuzzleRight"], "prop_auto_kiosk": ["Drawer"],
	"tool_slingshot": ["Pull"], "tool_orbital_btn": ["Button", "Press", "Move", "Glass"]}

## 버튼은 비틀리거나 납작해지지 않고 소켓 안으로 곧게 내려간다.
func _check_switch(cap: MeshInstance3D) -> void:
	var call: GDScript = load("res://scripts/orbital_call.gd")
	var mesh := cap.mesh as ArrayMesh
	var base: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var down: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[cap.find_blend_shape_by_name("Press")][Mesh.ARRAY_VERTEX]
	var corners := {}
	var straight := true
	for i in base.size():
		var point := base[i]
		if is_equal_approx(point.y,call.CAP_TOP) and Vector2(point.x,point.z).length()>.01:
			corners[point] = true
		var travel := down[i]-point if mesh.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_NORMALIZED else down[i]
		straight = straight and travel.is_equal_approx(Vector3.DOWN*call.TRAVEL)
	_check(corners.size()==12,"빨간 단추의 윗면은 평평한 12각형이다")
	_check(straight,"버튼의 모든 점이 주먹과 같은 거리만큼 수직으로 이동한다")

func _gear() -> void:
	var gear: GDScript = load("res://scripts/gear_models.gd")
	var packed := _json(gear.DIR + "packed.json")
	var tools := IncData.tools().slice(1) + [IncData.ultimate()]
	_check(packed.size() == tools.size(), "손 도구 모델 %d개" % packed.size())
	for row: Dictionary in tools:
		_check(packed.get(row.model, "") == FileAccess.get_md5("res://docs/models/tools/%s.glb" % row.model), row.name + ": 새 모델이 왔다. python3 tools/pack_gear.py 를 돌린다")
		var node: Node3D = gear.make(row.model, true)
		var made := _measure(node)
		for part: MeshInstance3D in made.meshes:
			if row.model == "tool_orbital_btn" and part.name == "Button":
				_check_switch(part)
			if part.name == "Glass":      # 투명 덮개는 그림이 없다
				_check(part.get_parent().name == "Move" and part.material_override.shader == gear.CLEAR, row.name + ": 투명 창이 덮개와 함께 열린다")
				continue
			var art: Image = part.material_override.get_shader_parameter("paint").get_image()
			_check(art.get_size() == Vector2i(1024, 1024) and art.is_compressed() and art.has_mipmaps(), row.name + ": 그림을 압축해 들였다")
		_check(made.faces > 3000 and made.faces < 7000, "%s: 면 %d" % [row.name, made.faces])
		_check(made.box.get_longest_axis_size() > .7 and made.box.get_longest_axis_size() < 1.4 and made.box.grow(.02).has_point(Vector3.ZERO), "%s: 쥐는 자리가 도구 안에 있다 %s" % [row.name, made.box])
		_moves(gear, row, made)
		node.free()

func _moves(gear: GDScript, row: Dictionary, made: Dictionary) -> void:
	for move: String in MOVES.get(row.model, []):
		_check(made.names.has(move), "%s: 움직이는 부분 %s (%s)" % [row.name, move, made.names])
	_check(gear.PHOTO_TURN.has(row.id), row.name + ": 상품 사진의 각도")

## 모델의 메시, 부품과 모프의 이름, 면의 수, 바닥 한가운데에서 잰 상자
func _measure(node: Node3D) -> Dictionary:
	var out := {"meshes": [], "names": [], "faces": 0, "box": AABB()}
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var box := _pose(node, part) * part.get_aabb()
		out.box = box if out.meshes.is_empty() else out.box.merge(box)
		out.meshes.append(part)
		out.names.append(String(part.name))
		out.faces += part.mesh.surface_get_array_index_len(0) / 3
		for i in part.mesh.get_blend_shape_count():
			out.names.append(String(part.mesh.get_blend_shape_name(i)))
	return out

## 모델 안에서 부품이 놓인 자리
func _pose(node: Node3D, part: Node3D) -> Transform3D:
	var to := Transform3D.IDENTITY
	while part != node:
		to = part.transform * to
		part = part.get_parent()
	return to

## 광장에 선 물건은 벤치나 가로등처럼 그림 없이 각진 면에 한 색씩 칠한 저폴리다. 받은 모델을 그대로 넣으면 그림이 흐릿해서 겉돈다.
func _low_poly(name: String, made: Dictionary, least: int, most: int) -> void:
	_check(made.faces > least and made.faces < most, "%s: 면 %d" % [name, made.faces])
	for part: MeshInstance3D in made.meshes:
		var paint := part.mesh.surface_get_material(0) as BaseMaterial3D
		_check(part.mesh.get_surface_count() == 1 and (paint == null or paint.albedo_texture == null), "%s %s: 그림이 없다" % [name, part.name])
		var arrays := part.mesh.surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var tones := {}
		for c in colors:
			tones[c.to_rgba32()] = true
		_check(tones.size() > 1 or part.name in ["Glass", "Water"], "%s %s: 점마다 색이 있다 (%d가지)" % [name, part.name, tones.size()])

## 부품으로 나뉜 파일을 게임이 묶은 것. _measure와 같은 꼴이다.
func _welded(name: String, path: String, sun: Vector3, movers := []) -> Dictionary:
	var scene: Node3D = load(path).instantiate()
	var parts := _measure(scene)
	var names := {}
	var faces := 0
	for part: MeshInstance3D in parts.meshes:
		names[String(part.name)] = true
		for i in part.mesh.get_surface_count():
			faces += part.mesh.surface_get_array_index_len(i) / 3
	_check(names.size() > 4, "%s: 부품 %d개로 나뉘어 있다" % [name, names.size()])
	var node := Node3D.new()
	for lump: Dictionary in load("res://scripts/low_poly.gd").weld(scene, sun, movers):
		for skin: Dictionary in lump.skins:
			var part := MeshInstance3D.new()
			part.name = lump.name if skin.kind == "paint" else String(skin.kind).capitalize()
			part.mesh = skin.mesh
			node.add_child(part)
			if sun != Vector3.ZERO and skin.kind == "paint" and faces > 300:
				_check(not RenderingServer.mesh_get_surface(skin.mesh.get_rid(), 0).get("lods", []).is_empty(), name + ": 멀리서 줄여 그릴 모양이 있다")
	scene.free()
	var out := _measure(node)
	_check(out.faces == faces, "%s: 부품의 면이 빠짐없이 묶인다 %d / %d" % [name, out.faces, faces])
	out.node = node
	return out

## 광장 소품과 자동 살포기
func _props() -> void:
	var seen := _json("res://tools/facet_seen.json")
	_check(seen.size() == 10, "생김새를 따른 원본 %d개" % seen.size())
	for name: String in seen:
		_check(seen[name] == FileAccess.get_md5("res://docs/models/props/%s.glb" % name),
			name + ": 새 모델이 왔다. 생김새를 보고 tools/%s 를 고쳐 돌린다" % ("build_gear.py" if name.begins_with("prop_auto") else "build_props.py"))
	var layout: GDScript = load("res://scripts/plaza_layout.gd")
	var sun: Vector3 = load("res://scripts/low_poly.gd").SUN
	var placed: Dictionary = layout.placements()
	for id: String in layout.ITEMS:
		_check(not placed.get(id, []).is_empty(), id + ": 광장에 자리가 있다")
		var made := _welded(id, "res://assets/models/park/park_%s.glb" % id, sun)
		_low_poly(id, made, 300, 5000 if id == "car_compact" else 3200)
		_check(made.names == {"bus_stop": ["Body", "Glass"], "fountain": ["Body", "Water"]}.get(id, ["Body"]), "%s: 유리와 물낯이 따로 있다 %s" % [id, made.names])
		if id in ["vending", "trash_bin", "mailbox", "nopigeon_sign", "fountain", "bus_stop", "bus_sign"]:
			_check(absf(made.box.size.y - layout.ITEMS[id]) < .005 and absf(made.box.position.y) < .005, "%s: 배치표의 높이 %.3fm" % [id, made.box.size.y])
			_check(absf(made.box.get_center().x) < .01 and absf(made.box.get_center().z) < .01, "%s: 한가운데 %s" % [id, made.box.get_center()])
		made.node.free()
	var bus := _welded("마을버스", "res://assets/models/park/plaza_bus.glb", sun)
	_low_poly("마을버스", bus, 300, 2000)
	bus.node.free()
	var gear: GDScript = load("res://scripts/gear_models.gd")
	var feeders: GDScript = load("res://scripts/plaza_feeders.gd")
	for row: Dictionary in IncData.dispensers():
		var file := _welded(row.name, gear.path(row.model), Vector3.ZERO, ["Move"] + gear.SLIDES.keys())
		file.node.free()
		var node: Node3D = gear.make(row.model)
		var made := _measure(node)
		_low_poly(row.name, made, 800, 3000)
		_moves(gear, row, made)
		_check(made.meshes.size() == 1 + MOVES[row.model].size(), "%s: 함께 움직이는 것끼리 묶여 있다 %s" % [row.name, made.names])
		_check(absf(made.box.size.y - row.tall) < .02 and absf(made.box.position.y) < .01, "%s: 표의 키대로 바닥에 선다 %.2fm" % [row.name, made.box.size.y])
		# 빵이 나오는 자리가 모델에 있다: 투석기의 바가지, 포탑의 두 포구, 배급기의 서랍
		var move: MeshInstance3D = node.find_child("Move", true, false)
		match String(row.pattern):
			"spin_4way":
				_check(move.position.is_equal_approx(Vector3(0, .2, 0)), row.name + ": 가운데 기둥을 축으로 돈다")
			"arc_lob":
				_check(_near(move, feeders.CUP) < .16 and move.get_aabb().has_point(feeders.CUP), "%s: 빵이 바가지에 담긴다 (%.2f)" % [row.name, _near(move, feeders.CUP)])
			"chute_pour":
				var drawer: MeshInstance3D = node.find_child("Drawer", true, false)
				gear.slide(node, "Drawer", 1.)
				var gap := _near(drawer, feeders.CHUTE - drawer.position)
				_check(gap < .16, "%s: 열린 서랍에서 쏟아진다 (%.2f)" % [row.name, gap])
				gear.slide(node, "Drawer", 0.)
				_check(drawer.position == drawer.get_meta("rest"), row.name + ": 서랍이 제자리로 돌아온다")
			"turret_360":
				for k in 2:
					var at: Vector3 = feeders.MUZZLE * Vector3([-1., 1.][k], 1, 1)
					var tip: MeshInstance3D = node.find_child(["MuzzleLeft", "MuzzleRight"][k], true, false)
					_check(tip.get_parent() == move, row.name + ": 포구가 포신을 따라 돈다")
					_check(_near(tip, at - tip.position) < .16 and absf(tip.position.z + tip.get_aabb().position.z - at.z) < .05, "%s: 포구에서 나간다 (%.2f)" % [row.name, _near(tip, at - tip.position)])
		node.free()
	# 하늘의 구름: 가로세로 1인 조각이 빈틈없이 이어지고, 맑은 날에 감추는 면(Rest)은 그때 어차피 보이지 않는 면이다
	var sheet: Node3D = load("res://assets/models/park/sky_clouds.glb").instantiate()
	var area := 0.
	var thick := {}
	for part: MeshInstance3D in sheet.find_children("*", "MeshInstance3D", true, false):
		var arrays := part.mesh.surface_get_arrays(0)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, ids.size(), 3):
			area += (at[ids[i + 1]] - at[ids[i]]).cross(at[ids[i + 2]] - at[ids[i]]).length() / 2.
		for uv: Vector2 in arrays[Mesh.ARRAY_TEX_UV]:
			thick[String(part.name)] = maxf(thick.get(String(part.name), 0.), uv.x)
	var fair: float = load("res://scripts/plaza_sky.gd").FAIR
	_check(absf(area - 1.) < .001 and thick.size() == 2 and thick.Fair > .99 and thick.Rest <= 1. - fair, "하늘의 구름: 넓이 %.4f, 두께 %s" % [area, thick])
	sheet.free()
	# 살포기는 하늘빛을 온 화면이 함께 쓰는 값으로 받는다. 그 이름이 프로젝트 설정에서 빠지면 하얗게 뜬다
	for file in DirAccess.get_files_at("res://scripts"):
		if file.ends_with(".gdshader"):
			for line in FileAccess.get_file_as_string("res://scripts/" + file).split("\n"):
				if line.begins_with("global uniform"):
					var name := line.get_slice(" ", 3).strip_edges().trim_suffix(";")
					_check(ProjectSettings.has_setting("shader_globals/" + name), "%s: project.godot에 %s가 있다" % [file, name])

## 부품 하나를 고치거나 새로 만들어 갈아 끼워도 게임이 그대로 읽는다. 블렌더에서 내보낸 파일은 부품마다 이런 메쉬와 재질이 된다.
func _swap() -> void:
	var low: GDScript = load("res://scripts/low_poly.gd")
	var scene: Node3D = load("res://assets/models/park/park_mailbox.glb").instantiate()
	# 색 하나를 칠한 새 상자. 크게 키우고 거울처럼 뒤집어 놓아도 윗면은 그대로 윗면이다
	var door: MeshInstance3D = scene.find_child("Door", true, false)
	var pale := StandardMaterial3D.new()
	pale.albedo_color = Color("#2040c0")
	door.mesh = _brick(pale)
	door.scale = Vector3(-3, 3, 3)
	var skins: Array = low.weld(scene, low.SUN)[0].skins
	_check(skins.size() == 1 and skins[0].kind == "paint", "새 부품도 한 덩어리로 묶인다")
	var top := _tint(skins[0].mesh, door, Vector3(0, .5, 0))
	var bright: float = .80 + .30 * low.SUN.y
	var due := Color(pow(pale.albedo_color.r * bright, 2.2), pow(pale.albedo_color.g * bright, 2.2), pow(pale.albedo_color.b * bright, 2.2))
	_check(absf(top.r - due.r) < .01 and absf(top.g - due.g) < .01 and absf(top.b - due.b) < .01, "새 부품의 윗면이 해를 받는다 %s / %s" % [top, due])
	# 비치는 재질, 물, 그림이 붙은 재질은 저마다 따로 그린다
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(1, 1, 1, .3)
	var water: StandardMaterial3D = glass.duplicate()
	water.resource_name = "water.001"
	var solid: StandardMaterial3D = glass.duplicate()      # 비치게 두었지만 다 칠한 재질
	solid.albedo_color.a = 1.
	var art := StandardMaterial3D.new()
	art.albedo_texture = PlaceholderTexture2D.new()
	for row: Array in [[glass, "glass"], [water, "water"], [solid, "paint"], [art, "art"]]:
		door.mesh = _brick(row[0])
		skins = low.weld(scene, low.SUN)[0].skins
		var kinds := skins.map(func(skin: Dictionary) -> String: return skin.kind)
		_check(row[1] in kinds and kinds.size() == (1 if row[1] == "paint" else 2), "%s 재질의 부품 %s" % [row[1], kinds])
		if row[1] == "art":
			_check(skins.back().art == art, "그림이 붙은 재질을 그대로 돌려준다")
	scene.free()
	# 움직이는 부품은 이름으로 찾는다. 블렌더가 .001을 붙이거나 돌려 놓았어도 제 방향으로 움직인다
	scene = load("res://assets/models/gear/prop_auto_kiosk.glb").instantiate()
	var drawer: Node3D = scene.find_child("Drawer", true, false)
	drawer.name = "Drawer_001"
	drawer.basis = Basis(Vector3.UP, 1.) * Basis.from_scale(Vector3(-2, 2, 2))
	var lumps: Array = low.weld(scene, Vector3.ZERO, ["Drawer"])
	_check(lumps.size() == 2 and lumps[1].name == "Drawer" and lumps[1].up == 0 and (lumps[1].at as Vector3).is_equal_approx(drawer.position), "이름이 겹친 서랍도 찾아낸다")
	drawer.free()
	_check(low.weld(scene, Vector3.ZERO, ["Drawer"]).size() == 1, "움직이는 부품을 지운 모델도 읽는다")
	scene.free()

## 가로세로 높이 1인 상자
func _brick(paint: Material) -> ArrayMesh:
	var box := BoxMesh.new()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
	mesh.surface_set_material(0, paint)
	return mesh

## 묶은 메쉬에서 부품의 그 자리를 덮는 윗면의 색
func _tint(mesh: Mesh, part: Node3D, at: Vector3) -> Color:
	var spot := _pose(part.owner, part) * at
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, ids.size(), 3):
		var three := [points[ids[i]], points[ids[i + 1]], points[ids[i + 2]]]
		if Geometry3D.ray_intersects_triangle(spot + Vector3(.01, .01, .02), Vector3.DOWN, three[0], three[1], three[2]) != null \
				and absf(three[0].y - spot.y) < .001 and absf(three[1].y - spot.y) < .001 and absf(three[2].y - spot.y) < .001:
			_check((three[2] - three[0]).cross(three[1] - three[0]).y > 0., "뒤집어 놓은 부품도 면이 바깥을 본다")
			return (arrays[Mesh.ARRAY_COLOR] as PackedColorArray)[ids[i]]
	return Color(0, 0, 0, 0)

## 그 자리에서 가장 가까운 점까지의 거리
func _near(part: MeshInstance3D, at: Vector3) -> float:
	var best := INF
	for p: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		best = minf(best, p.distance_to(at))
	return best

## 화면에 쓰는 글꼴에 없는 글자가 섞이면 네모로 보인다.
func _words() -> void:
	var font: Font = load("res://scripts/ui_skin.gd").BODY      # 기호는 이 스크립트가 다른 글꼴로 이어 준다
	var bad := {}
	for row: Dictionary in IncData.BAITS + IncData.companions() + IncData.tiers() + IncData.upgrades() + IncData.tools() + [IncData.ultimate()] + IncData.dispensers() + IncData.SKINS + IncData.MILESTONES:
		for key: String in row:
			if row[key] is String:
				for c: String in row[key]:
					if c != " " and c != "\n" and c.unicode_at(0) > 127 and not font.has_char(c.unicode_at(0)):
						bad[c] = row.get("id", row.get("title", ""))
	_check(bad.is_empty(), "글꼴에 없는 글자 %s" % bad)
	var blank := []
	for row: Dictionary in IncData.BAITS + IncData.companions() + IncData.tiers() + IncData.tools() + [IncData.ultimate()] + IncData.dispensers():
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

## 게임을 켤 때의 화면: 엔진이 먼저 그리고 첫 장면이 이어받으므로 그림이 같아야 하고, 가장자리는 바탕색이어야 한다.
func _splash() -> void:
	var path: String = ProjectSettings.get_setting("application/boot_splash/image")
	var paper: Color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	var boot: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	_check(boot.get_node("Page").texture.resource_path == path, "시작 화면과 첫 장면의 그림이 같다: " + path)
	var picture: Image = (load(path) as Texture2D).get_image()
	var size := picture.get_size()
	_check(size.x * 9 == size.y * 16 and picture.detect_alpha() == Image.ALPHA_NONE, "시작 화면은 16:9이고 비치는 곳이 없다 %s" % size)
	for at: Vector2i in [Vector2i.ZERO, Vector2i(size.x / 2, 0), Vector2i(0, size.y / 2), size - Vector2i.ONE]:
		_check(picture.get_pixelv(at).to_html(false) == paper.to_html(false), "시작 화면의 가장자리 %s는 바탕색이다" % at)
	for part: String in boot.PARTS + [boot.GAME]:
		_check(ResourceLoader.exists(part), "시작할 때 불러올 파일이 있다: " + part)
	var icon: Texture2D = load(ProjectSettings.get_setting("application/config/icon"))
	_check(icon.get_size() == Vector2(512, 512) and icon.get_image().detect_alpha() == Image.ALPHA_BLEND, "앱 아이콘은 바탕이 비치는 512 그림이다")
	var words := {"status": 0, "tip": 0}
	for row: Dictionary in IncData._read_csv(boot.WORDS_CSV):
		words[row.kind] += 1
		var font: Font = boot.MEDIUM if row.kind == "tip" else boot.BOLD
		var width := font.get_string_size(row.text_ko, HORIZONTAL_ALIGNMENT_LEFT, -1, 15 if row.kind == "tip" else 20).x
		_check(row.text_ko != "" and width < 900., "%s: 한 줄에 들어간다" % row.tip_id)
		for c: String in row.text_ko:
			_check(font.has_char(c.unicode_at(0)), "%s: 글꼴에 있는 글자 %s" % [row.tip_id, c])
	_check(words.status >= 2 and words.tip >= 1, "불러오기 문구 %s" % words)
	boot.free()

## 모든 스크립트가 읽힌다.
func _scripts() -> void:
	var folders := ["res://scripts", "res://scripts/ui", "res://tools"]
	for folder: String in folders:
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				var script: Resource = load(folder + "/" + file)
				_check(script is GDScript and (script as GDScript).can_instantiate(), "읽히지 않는 스크립트: " + file)

## 그리는 함수 안에서만 들고 있던 그림은 화면에 나오기 전에 지워져 하얀 네모가 된다.
## 화면을 그리지 않는 시험에서는 보이지 않으므로 코드에서 찾는다. 그림은 변수나 Comic._art가 쥐고 있어야 한다.
func _pictures() -> void:
	var loose := RegEx.create_from_string("(?m)^\\t+var (\\w+)[^=\\n]*= *(?:ModelPhoto\\.|load\\()")
	for folder: String in ["res://scripts", "res://scripts/ui"]:
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				for body in FileAccess.get_file_as_string(folder + "/" + file).split("func "):
					for found in loose.search_all(body):
						_check(not body.contains("draw_texture_rect(%s," % found.get_string(1)), "%s: 그리는 동안만 들고 있는 그림 %s" % [file, found.get_string(1)])

## 광장이 멈추면(메뉴, 발견 카드) 셰이더로 움직이는 것도 멈춰야 한다. 그래서 TIME 대신 main.gd가 돌리는 plaza_time을 쓴다.
## 하늘만 예외다. 구름이 아주 천천히 흐르고, 하늘빛을 다시 굽는 때가 TIME에 걸려 있다.
func _shaders() -> void:
	_check(ProjectSettings.has_setting("shader_globals/plaza_time"), "광장 시계 plaza_time이 프로젝트에 있다")
	var clock := RegEx.create_from_string("\\bTIME\\b")
	for folder: String in ["res://scripts", "res://scripts/ui"]:
		for file in DirAccess.get_files_at(folder):
			if (file.ends_with(".gdshader") or file.ends_with(".gd")) and file != "plaza_sky.gdshader":
				_check(clock.search(FileAccess.get_file_as_string(folder + "/" + file)) == null, "TIME 대신 plaza_time을 쓴다: " + file)
