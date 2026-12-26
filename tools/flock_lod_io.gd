extends SceneTree
## tools/build_flock_lod.py가 부른다.
##   dump 폴더 종…   게임이 쓰는 가까운 새(ToonFactory.flock_mesh)의 점과 그림을 그대로 적는다
##   save 폴더 종…   줄인 새를 assets/models/flock/<종>.res 한 파일에 단계마다 한 면(surface)으로 담는다

const CUSTOM := [Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_CUSTOM2]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	for species in args.slice(2):
		if args[0]=="dump":
			_dump(args[1],species)
		else:
			_save(args[1],species)
	print("FLOCK_IO_OK")
	quit()

func _dump(folder: String, species: String) -> void:
	var toon: GDScript = load("res://scripts/toon_factory.gd")
	var data: Dictionary = toon.flock_mesh(species)
	var a: Array = (data.mesh as ArrayMesh).surface_get_arrays(0)
	for i in a[Mesh.ARRAY_TEX_UV].size():
		if a[Mesh.ARRAY_TEX_UV][i].x<-1.5:       # 그림이 없는 깃: UV2.y에 접힌 색을 편다
			a[Mesh.ARRAY_COLOR][i] = toon.unfold_color(a[Mesh.ARRAY_TEX_UV2][i].y)
	var file := FileAccess.open(folder.path_join(species+".bin"),FileAccess.WRITE)
	file.store_32(a[Mesh.ARRAY_VERTEX].size())
	file.store_32(a[Mesh.ARRAY_INDEX].size())
	for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]+CUSTOM:
		file.store_buffer(a[slot].to_byte_array())
	for wing: Vector2 in a[Mesh.ARRAY_TEX_UV2]:
		file.store_float(wing.x)
	file.close()
	var picture: Image = data.albedo_tex.get_image()
	if picture.is_compressed():
		picture.decompress()
	picture.clear_mipmaps()
	picture.save_png(folder.path_join(species+".png"))

func _save(folder: String, species: String) -> void:
	var file := FileAccess.open(folder.path_join(species+"_lod.bin"),FileAccess.READ)
	var mesh := ArrayMesh.new()
	for level in file.get_32():
		var points := file.get_32()
		var corners := file.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _vectors(file,points)
		a[Mesh.ARRAY_NORMAL] = _vectors(file,points)
		var uv := PackedVector2Array()
		var flat := file.get_buffer(points*8).to_float32_array()
		for i in points:
			uv.append(Vector2(flat[i*2],flat[i*2+1]))
		a[Mesh.ARRAY_TEX_UV] = uv
		for slot in CUSTOM:
			a[slot] = file.get_buffer(points*12).to_float32_array()
		var wing := PackedVector2Array()
		for w in file.get_buffer(points*4).to_float32_array():
			wing.append(Vector2(w,0))
		a[Mesh.ARRAY_TEX_UV2] = wing
		a[Mesh.ARRAY_INDEX] = file.get_buffer(corners*4).to_int32_array()
		var white := PackedColorArray()
		white.resize(points)
		white.fill(Color.WHITE)
		a[Mesh.ARRAY_COLOR] = white
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},FORMAT)
	mesh.resource_name = species
	assert(ResourceSaver.save(mesh,"res://assets/models/flock/%s.res"%species,ResourceSaver.FLAG_COMPRESS)==OK)

const FORMAT := (Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)|(Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)|(Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)

func _vectors(file: FileAccess, points: int) -> PackedVector3Array:
	var flat := file.get_buffer(points*12).to_float32_array()
	var out := PackedVector3Array()
	for i in points:
		out.append(Vector3(flat[i*3],flat[i*3+1],flat[i*3+2]))
	return out
