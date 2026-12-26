extends SceneTree
# 동료 28종, 비둘기 8종, 산타 스킨의 사진을 굽는다. 화면이 있어야 한다 (--headless 불가):
# godot --path . -s res://tools/bake_creature_photos.gd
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
	var ids: Array[String] = ["santa"]
	for row in data.tiers():
		ids.append(row.id)
	var sources := {}
	for def in data.companions():
		ids.append(def.id)
		while not cast.ready(def.id):
			await process_frame
		var from: String = cast.source(def.id)
		sources[def.id] = {"from":from,"md5":FileAccess.get_md5(from),"bytes":FileAccess.open(from,FileAccess.READ).get_length()}
	for id in ids:
		var image: Image = await studio.take(id)
		print("BAKED ",id," ",error_string(image.save_png(dir+id+".png")) if image else "실패")
	var f := FileAccess.open(dir+"sources.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(sources,"\t")+"\n")
	f.close()
	quit()
