extends SceneTree
# Bakes the shop and bag thumbnails of every bait. Needs a display (not --headless):
# godot --path . -s res://tools/bake_bait_photos.gd

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	var photo: GDScript = load("res://scripts/ui/model_photo.gd")
	var data: GDScript = load("res://scripts/inc_data.gd")
	var dir: String = photo.BAKED_DIR
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var shots := {}
	var sources := {}
	for b in data.BAITS:
		shots[b.id] = photo._photo("bait", b.id)
		sources[b.id] = FileAccess.get_md5("res://assets/models/baits/%s.glb" % b.id)
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	for id in shots:
		var err: Error = shots[id].get_image().save_png(dir + id + ".png")
		print("BAKED ", id, " ", error_string(err))
	var f := FileAccess.open(dir + "sources.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(sources, "\t") + "\n")
	f.close()
	quit()
