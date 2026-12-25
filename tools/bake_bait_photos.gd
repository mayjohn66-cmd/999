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
		photo.SIZE_NOW = Vector2i(512, 512)
		shots[b.id] = photo._photo("bait", b.id)
		sources[b.id] = FileAccess.get_md5("res://assets/models/baits/%s.glb" % b.id)
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	for id in shots:
		# 빈 가장자리를 잘라 그림이 칸에 꽉 차게 한다.
		var image: Image = shots[id].get_image()
		var used: Rect2i = image.get_used_rect()
		var side := int(maxi(used.size.x, used.size.y) * 1.06)
		var square := Image.create(side, side, false, Image.FORMAT_RGBA8)
		square.blit_rect(image, used, Vector2i((side - used.size.x) / 2, (side - used.size.y) / 2))
		square.resize(192, 192, Image.INTERPOLATE_LANCZOS)
		var err: Error = square.save_png(dir + id + ".png")
		print("BAKED ", id, " ", error_string(err))
	var f := FileAccess.open(dir + "sources.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(sources, "\t") + "\n")
	f.close()
	quit()
