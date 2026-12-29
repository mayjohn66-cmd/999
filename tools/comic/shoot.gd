extends SceneTree
## 만화 컷의 배우를 게임 모델 그대로 찍는다: 나는 비둘기 여덟 종, 빵, 주인공의 팔, 구청 건물.
## 먹선을 두르는 일은 ink.py가 한다. 모델이 바뀌면 둘을 차례로 다시 돌린다.
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/comic/shoot.gd -- 사진을 담을 폴더 [birds breads hand hall]

const BREADS := ["bread_white","bread_loaf","bread_baguette","bread_croissant","bread_morning","bread_salt","bread_soboro"]
## [이름, 날갯짓, 숙임, 날기, 보는 쪽(도), 높이(도), 화면에 담는 키]
const POSES := [["up",.25,0.,1.,32.,14.,2.2],["mid",0.,0.,1.,32.,14.,2.2],["down",.75,0.,1.,32.,14.,2.2],["low",.25,0.,1.,28.,-24.,2.2],["stand",0.,0.,0.,30.,10.,1.45],["peck",0.,1.,0.,35.,14.,1.45]]
## [이름, 보는 쪽, 높이]
const ANGLES := [["a",35.,28.],["b",-30.,50.],["side",0.,8.],["top",0.,89.]]

var folder := ""                  # GameState가 뜬 뒤에야 읽을 수 있는 것들이 있어, 아래 셋은 돌기 시작한 뒤에 읽는다
var Lod: GDScript
var Bait: GDScript
var Builder: GDScript
var stage: SubViewport
var cam: Camera3D

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var what := args.slice(1) if args.size()>1 else PackedStringArray(["birds","breads","hand","hall"])
	await process_frame
	Lod = load("res://scripts/flock_lod.gd")
	Bait = load("res://scripts/bait_visual.gd")
	Builder = load("res://scripts/diorama_builder.gd")
	for part in what:
		_build(Vector2i(1400,900) if part=="hall" else Vector2i(640,640))
		await call("_"+part)
		stage.queue_free()
		await process_frame
	print("SHOOT_OK ",what)
	quit()

func _build(size: Vector2i) -> void:
	stage = SubViewport.new()
	stage.size = size
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#f3efe8")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#fff6e8")
	env.environment.ambient_light_energy = .76
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff5df")
	sun.light_energy = 1.4
	sun.rotation_degrees = Vector3(-42,-28,0)
	stage.add_child(sun)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 300.
	stage.add_child(cam)

func _aim(at: Vector3, yaw: float, pitch: float, far: float, tall: float) -> void:
	var a := deg_to_rad(yaw)
	var h := deg_to_rad(pitch)
	cam.size = tall
	cam.look_at_from_position(at+Vector3(sin(a)*cos(h),sin(h),cos(a)*cos(h))*far,at,Vector3.UP if pitch<80. else Vector3.FORWARD)

func _snap(file: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	stage.get_texture().get_image().save_png(folder.path_join(file+".png"))

## 비둘기의 부리는 -Z를 본다.
func _birds() -> void:
	for tier in load("res://scripts/inc_data.gd").tiers().size():
		var mesh: ArrayMesh = Lod.bird(0,false,null,tier)
		var skin := mesh.surface_get_material(0) as ShaderMaterial
		while skin:
			skin.set_shader_parameter("layer",0)
			skin.set_shader_parameter("march",-1.)
			skin.set_shader_parameter("clock",3.)
			skin = skin.next_pass as ShaderMaterial
		var one := MultiMesh.new()
		one.transform_format = MultiMesh.TRANSFORM_3D
		one.use_colors = true
		one.use_custom_data = true
		one.instance_count = 1
		one.mesh = mesh
		var node := MultiMeshInstance3D.new()
		node.multimesh = one
		node.custom_aabb = AABB(Vector3(-3,-3,-3),Vector3(6,6,6))
		stage.add_child(node)
		one.set_instance_color(0,Lod.dress(tier,.5,.5))
		one.set_instance_transform(0,Transform3D.IDENTITY)
		for pose: Array in POSES:
			one.set_instance_custom_data(0,Color(pose[1],0.,pose[2],pose[3]))
			_aim(Vector3(0,.5,0),180.-pose[4],pose[5],6.,pose[6])
			await _snap("bird%d_%s"%[tier,pose[0]])
		node.queue_free()

func _breads() -> void:
	for id: String in BREADS:
		var node := MeshInstance3D.new()
		stage.add_child(node)
		Bait.apply(node,id)
		if id=="bread_baguette":
			node.scale.x = 1.5            # 필살기의 바게트처럼 길게
		var box := node.transform*node.mesh.get_aabb()
		var far := box.size.length()
		for angle: Array in ANGLES:
			_aim(box.get_center(),angle[1],angle[2],far*3.,far*1.05)
			await _snap("%s_%s"%[id,angle[0]])
		node.queue_free()

## 주인공의 오른팔. 손끝이 오른쪽 위로 뻗는다.
func _hand() -> void:
	var arm: Dictionary = Builder.build_fp_hand_rig()
	stage.add_child(arm.root)
	arm.bait.hide()
	await process_frame
	for angle: Array in [["a",120.,45.],["b",180.,10.],["c",120.,10.],["d",150.,28.]]:
		_aim(Vector3(1.24,-.82,-.88),angle[1],angle[2],6.,2.1)
		await _snap("hand_%s"%angle[0])

## 광장에 선 건물은 장면이 재질을 입히므로 게임 장면에서 꺼내 온다.
func _hall() -> void:
	root.get_node("GameState").save_enabled = false
	root.get_node("GameState").settings_save_enabled = false
	var plaza: Node = load("res://scenes/main.tscn").instantiate()
	plaza.set("bot",true)
	root.add_child(plaza)
	for i in 6:
		await process_frame
	for part: String in ["Office","Lobby"]:
		var from: MeshInstance3D = plaza.find_child(part,true,false)
		var twin := MeshInstance3D.new()
		twin.mesh = from.mesh
		twin.material_override = from.get_active_material(0)
		stage.add_child(twin)
		twin.global_transform = from.global_transform
	_aim(Vector3(0,9,-27),-20.,-6.,80.,26.5)
	await _snap("hall")
	plaza.queue_free()
