extends SceneTree
# 도감 동물 9종과 도우미 8종의 사진을 굽는다. 화면이 있어야 한다 (--headless 불가):
# godot --path . -s res://tools/bake_creature_photos.gd

const SIZE := 512
const OUT := 192

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	var photo: GDScript = load("res://scripts/ui/model_photo.gd")
	var data: GDScript = load("res://scripts/inc_data.gd")
	var critter: GDScript = load("res://scripts/critter_actor.gd")
	var clay: GDScript = load("res://scripts/clay_actor.gd")
	var santa: GDScript = load("res://scripts/santa_actor.gd")
	var dir: String = photo.CREATURE_DIR
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var shots := {}
	var sources := {}
	for def in data.COLLECTORS:
		var actor: Node3D = santa.new() if def.id=="santa" else clay.new()
		shots[def.id] = _studio(actor,1. if def.id=="santa" else 1.31)     # 점토와 털은 광장 햇빛에 맞춰 어둡게 칠해 두었다
		actor.setup(def.id)
		actor._clock = 1.2
		actor._turn_wait = 99.
		actor._blink = 9.
		actor.advance(0.)
		actor.rotation.y = deg_to_rad(180.+24.)
		if def.id!="santa":
			sources[def.id] = FileAccess.get_md5(clay.FOLDER%def.id)
	for def in data.HELPERS:
		var actor: Node3D = critter.new()
		shots[def.id] = _studio(actor,1.25)
		actor.setup(def.id,Vector3.ZERO)
		actor.play(&"Idle")
		actor.advance(0.)
		actor.rotation.y = deg_to_rad(180.+32.)
		sources[def.id] = FileAccess.get_md5("res://assets/models/%s_rig.glb"%def.kind)
	for i in 4:
		await process_frame
	for id: String in shots:
		_frame(shots[id])
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	for id: String in shots:
		# 빈 가장자리를 잘라 그림이 칸에 꽉 차게 한다.
		var image: Image = (shots[id] as SubViewport).get_texture().get_image()
		var used := image.get_used_rect()
		var side := int(maxi(used.size.x,used.size.y)*1.06)
		var square := Image.create(side,side,false,Image.FORMAT_RGBA8)
		image.convert(Image.FORMAT_RGBA8)
		square.blit_rect(image,used,Vector2i((side-used.size.x)/2,(side-used.size.y)/2))
		square.resize(OUT,OUT,Image.INTERPOLATE_LANCZOS)
		print("BAKED ",id," ",used.size," ",error_string(square.save_png(dir+id+".png")))
	var f := FileAccess.open(dir+"sources.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(sources,"\t")+"\n")
	f.close()
	quit()

func _studio(actor: Node3D, light := 1.) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE,SIZE)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#f3efe8")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#fff6e8")
	env.environment.ambient_light_energy = .55*light
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_energy = .96*light
	sun.rotation_degrees = Vector3(-40,-32,0)
	vp.add_child(sun)
	vp.add_child(actor)
	var cam := Camera3D.new()
	cam.name = "Cam"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	return vp

## 그림자는 빼고 몸에 딱 맞춰 찍는다.
func _frame(vp: SubViewport) -> void:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in vp.find_children("*","MeshInstance3D",true,false):
		if mesh.get_script()!=null or mesh.mesh is QuadMesh or mesh.mesh is PlaneMesh:
			mesh.hide()
			continue
		if not mesh.is_visible_in_tree():
			continue
		var b := mesh.global_transform*mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var cam: Camera3D = vp.get_node("Cam")
	var mid := box.get_center()
	cam.look_at_from_position(mid+Vector3(.12,.20,1.).normalized()*6.,mid,Vector3.UP)
	cam.size = maxf(box.size.y,maxf(box.size.x,box.size.z))*1.35
