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
	_flock_models()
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

## 새를 한쪽에서 본 작은 그림(36 x 36). 새가 없는 칸은 알파가 0이다. pose 0은 선 자세, 1~3은 나는 자세.
const TINY := 36

func _glimpse(data: Dictionary, pose: int, view: Basis) -> PackedColorArray:
	var a: Array = (data.mesh as ArrayMesh).surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var tones: PackedColorArray = a[Mesh.ARRAY_COLOR]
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
		flat.append(view * (p - Vector3(0, .55, 0)) * TINY / 2.3 + Vector3(TINY, TINY, 0) * .5)
	var out := PackedColorArray()
	out.resize(TINY * TINY)
	out.fill(Color(0, 0, 0, 0))
	var depth := PackedFloat32Array()
	depth.resize(TINY * TINY)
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
		for y in range(maxi(0, floori(low.y)), mini(TINY, ceili(high.y))):
			for x in range(maxi(0, floori(low.x)), mini(TINY, ceili(high.x))):
				var dx := x + .5 - p.x
				var dy := y + .5 - p.y
				var j := (dx * v.y - dy * v.x) / det
				var k := (u.x * dy - u.y * dx) / det
				if j < 0. or k < 0. or j + k > 1.:
					continue
				var z := p.z + u.z * j + v.z * k
				if z <= depth[y * TINY + x]:
					continue
				depth[y * TINY + x] = z
				var tone := tones[index[t]] * (1. - j - k) + tones[index[t+1]] * j + tones[index[t+2]] * k
				var at := uvs[index[t]] * (1. - j - k) + uvs[index[t+1]] * j + uvs[index[t+2]] * k
				if at.x > -1.5:
					tone *= picture.get_pixel(int(fposmod(at.x, 1.) * side) % side, int(fposmod(at.y, 1.) * side) % side)
				out[y * TINY + x] = Color(tone.r, tone.g, tone.b, 1.)
	return out

## 멀리 있는 새는 가까운 새에서 면만 줄인 모델이다. 윤곽과 색이 같아야 멀어질 때 다른 새로 바뀌어 보이지 않는다.
## 단계마다 [가장 많은 면, 원래 모델과 겹치는 윤곽, 색의 차]
const FLOCK := [[], [900, .94, .04], [340, .87, .05], [160, .82, .07], [120, .77, .08]]

func _flock_models() -> void:
	var toon: GDScript = load("res://scripts/toon_factory.gd")
	var made := _json(toon.FLOCK_DIR + "sources.json")
	var views := {"옆": Basis(Vector3.UP, PI * .5), "앞": Basis(Vector3.UP, PI * .9), "뒤 위": Basis(Vector3.RIGHT, .5) * Basis(Vector3.UP, .4)}
	_check(FLOCK.size() == load("res://scripts/flock_lod.gd").LEVELS, "단계의 수")
	for species: String in IncData.SPECIES_IDS:
		_check(made.get(species, "") == FileAccess.get_md5("res://assets/models/%s2_rig.glb" % species), species + ": 먼 모델이 낡았다 (tools/build_flock_lod.py)")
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
			_check(a[Mesh.ARRAY_TEX_UV2][tip].x > .9 and a[Mesh.ARRAY_TEX_UV2][crown].x < .1, "%s 모델 %d: 고개를 돌릴 때 날개는 돌지 않는다" % [species, level])
		for level in range(1, FLOCK.size()):
			var faces: int = toon.flock_mesh(species, false, level).mesh.surface_get_array_index_len(0) / 3
			rows.append("%d면 %.2f %.3f" % [faces, least[level], worst[level]])
			_check(faces <= FLOCK[level][0], "%s 모델 %d의 면 %d" % [species, level, faces])
			_check(least[level] >= FLOCK[level][1], "%s 모델 %d의 윤곽이 원래와 다르다 (%.2f)" % [species, level, least[level]])
			_check(worst[level] <= FLOCK[level][2], "%s 모델 %d의 색이 원래와 다르다 (%.3f)" % [species, level, worst[level]])
			_check(toon.flock_mesh(species, true, level).mesh.get_surface_count() == 1, "%s 모델 %d에 산타 모자를 얹는다" % [species, level])
		print("%s 먼 모델 (면, 겹치는 윤곽, 색의 차): %s" % [species, " / ".join(rows)])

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
