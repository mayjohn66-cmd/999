extends SceneTree
# 기획이 그려 준 그림(assets/ui/icons)이 없는 동물과 산타 스킨의 사진을 굽는다. 화면이 있어야 한다 (--headless 불가):
# godot --path . -s res://tools/bake_creature_photos.gd [-- 이름 …]     이름을 주면 그 사진만 굽는다
# 모델 파일을 바꿔 넣은 뒤 굽지 않아도 게임이 새로 찍어 쓴다. 구워 두면 첫 화면부터 바로 보인다.

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	var photo: GDScript = load("res://scripts/ui/model_photo.gd")
	var data: GDScript = load("res://scripts/inc_data.gd")
	var cast: GDScript = load("res://scripts/companion_cast.gd")
	var studio: Node = load("res://scripts/ui/photo_studio.gd").new()
	root.add_child(studio)
	var dir: String = photo.CREATURE_DIR
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var only := OS.get_cmdline_user_args()
	var ids: Array[String] = ["santa"]
	var sources: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir+"sources.json")) if not only.is_empty() else {}
	var toon: GDScript = load("res://scripts/toon_factory.gd")
	for row in data.tiers():
		if photo.drawn(row.id):
			continue
		ids.append(row.id)
		var breed: String = toon.breed(row.index)
		if breed!="":
			_note(sources,row.id,toon.FLOCK_DIR+breed+".res",only)
	for def in data.companions():
		if photo.drawn(def.id):
			continue
		ids.append(def.id)
		while not cast.ready(def.id):
			await process_frame
		_note(sources,def.id,cast.source(def.id),only)
	for id in ids:
		if not only.is_empty() and not id in only:
			continue
		var image: Image = await studio.take(id)
		print("BAKED ",id," ",error_string(image.save_png(dir+id+".png")) if image else "실패")
	var f := FileAccess.open(dir+"sources.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(sources,"\t")+"\n")
	f.close()
	quit()

## 어느 모델을 찍었는지 적어 둔다.
func _note(sources: Dictionary, id: String, from: String, only: PackedStringArray) -> void:
	if only.is_empty() or id in only:
		sources[id] = {"from":from,"md5":FileAccess.get_md5(from),"bytes":FileAccess.open(from,FileAccess.READ).get_length()}
