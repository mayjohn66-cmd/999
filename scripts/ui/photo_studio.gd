extends Node
## 동물 사진관 (v5.6). 동료와 비둘기 8종을 광장과 같은 햇빛 아래 세워 한 장씩 찍는다.
## 미리 구운 사진(tools/bake_creature_photos.gd)과, 모델 파일을 바꿔 넣었을 때 게임에서 바로 찍는 사진이 같은 코드를 쓴다.

const Cast = preload("res://scripts/companion_cast.gd")
const Santa = preload("res://scripts/santa.gd")
const SIZE := 512
const OUT := 192

var _jobs: Array = []             # [이름, 사진을 담을 ImageTexture]
var _busy := false

## 한 장 부탁한다. 찍히면 그 그림이 저절로 바뀐다.
func order(id: String, into: ImageTexture) -> void:
	_jobs.append([id,into])

func _process(_delta: float) -> void:
	if _busy or _jobs.is_empty() or Cast.STAND_INS.has(_jobs[0][0]) and not Cast.ready(_jobs[0][0]):
		return
	_busy = true
	var job: Array = _jobs.pop_front()
	var image := await take(job[0])
	if image:
		(job[1] as ImageTexture).set_image(image)
	_busy = false

func take(id: String) -> Image:
	if DisplayServer.get_name()=="headless":
		return null                       # 화면 없이 돌 때는 찍을 수 없다
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE,SIZE)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#f3efe8")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#fff6e8")
	env.environment.ambient_light_energy = .76
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff5df")
	sun.light_energy = 1.4
	sun.rotation_degrees = Vector3(-42,-28,0)
	vp.add_child(sun)
	var model := _pose(vp,id)
	var tall: float = model.get_meta("tall")
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh is QuadMesh or mesh.mesh is PlaneMesh:
			mesh.hide()                   # 바닥 그늘은 찍지 않는다
	for hat: Node3D in model.find_children("SantaHat","Node3D",true,false):
		hat.visible = id=="santa"
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = tall*2.7
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(.12,.24,1.).normalized()*6.+Vector3.UP*tall*.5,Vector3.UP*tall*.5,Vector3.UP)
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	vp.queue_free()
	return _trim(image)

func _pose(parent: Node, id: String) -> Node3D:
	if Cast.STAND_INS.has(id):
		var actor: Node3D = Cast.add(parent,id,Vector3.ZERO,deg_to_rad(180.+28.))
		if "_blink" in actor:             # 눈을 감은 순간이 찍히지 않게
			actor._blink = 9.
			actor._turn_wait = 99.
		if "_clock" in actor:
			actor._clock = 1.2
		actor.rest(0.)
		actor.advance(.001)
		actor.set_meta("tall",actor.tall)
		return actor
	var holder := Node3D.new()
	parent.add_child(holder)
	var tier := 0
	for row in IncData.tiers():
		if row.id==id:
			tier = row.index
	var bird := ToonFactory.pigeon(tier)
	if bird.has_meta("puppet"):           # 모자는 벗고, 흐르는 빛과 버릇은 멈춘다
		(bird.get_child(0) as MeshInstance3D).mesh = ToonFactory.flock_mesh(ToonFactory.breed(tier)).mesh
		var coat: ShaderMaterial = bird.get_meta("puppet")
		coat.set_shader_parameter("flow",0.)
		while coat:
			coat.set_shader_parameter("habit",0)
			coat = coat.next_pass as ShaderMaterial
	holder.add_child(bird)
	holder.rotation.y = deg_to_rad(180.+28.)
	holder.set_meta("tall",1.30)
	return holder

## 빈 가장자리를 잘라 그림이 칸에 꽉 차게 한다.
static func _trim(image: Image) -> Image:
	if image==null or image.is_empty():
		return null
	image.convert(Image.FORMAT_RGBA8)
	var used := image.get_used_rect()
	if used.size.x<4 or used.size.y<4:
		return null
	var side := int(maxi(used.size.x,used.size.y)*1.06)
	var square := Image.create(side,side,false,Image.FORMAT_RGBA8)
	square.blit_rect(image,used,Vector2i((side-used.size.x)/2,(side-used.size.y)/2))
	square.resize(OUT,OUT,Image.INTERPOLATE_LANCZOS)
	return square
