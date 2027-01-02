extends Node
## 동물 사진관 (v5.6). 동료와 비둘기 8종을 광장과 같은 햇빛 아래 세워 한 장씩 찍는다.
## 미리 구운 사진(tools/bake_creature_photos.gd)과, 모델 파일을 바꿔 넣었을 때 게임에서 바로 찍는 사진이 같은 코드를 쓴다.
## 만화 화면 속에 살아 있는 3D를 세울 때도(새 동물 배너 · 스킬 고르기) 같은 무대(booth)를 쓴다.

const Cast = preload("res://scripts/companion_cast.gd")
const Santa = preload("res://scripts/santa.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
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
	var vp := booth(Vector2i(SIZE,SIZE))
	add_child(vp)
	var model := pose(vp,id)
	aim(vp,model.get_meta("tall"))
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	vp.queue_free()
	return _trim(image)

## 바탕이 비치는 작은 무대: 광장과 같은 햇빛과 카메라(Eye)
static func booth(size: Vector2i, back := Color("#f3efe8")) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = back            # 비어 있는 자리의 색. 투명하지만 모델의 가장자리에는 이 색이 섞인다
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#fff6e8")
	env.environment.ambient_light_energy = .76
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color("#fff5df")
	sun.light_energy = 1.4
	sun.rotation_degrees = Vector3(-42,-28,0)
	vp.add_child(sun)
	var eye := Camera3D.new()
	eye.name = "Eye"
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(eye)
	return vp

## 키가 tall인 동물이 넉넉히 들어오게 카메라를 놓는다.
static func aim(vp: SubViewport, tall: float) -> void:
	var eye: Camera3D = vp.get_node("Eye")
	eye.size = tall*2.7
	eye.h_offset = 0.
	eye.v_offset = 0.
	eye.look_at_from_position(Vector3(.12,.24,1.).normalized()*6.+Vector3.UP*tall*.5,Vector3.UP*tall*.5,Vector3.UP)

## 찍힌 그림에서 빈 가장자리를 재어, 모델이 무대에 꽉 차게 카메라를 당긴다. 아무것도 안 찍혔으면 false
static func close_up(vp: SubViewport, room := 1.14) -> bool:
	var image := vp.get_texture().get_image()
	if image==null or image.is_empty():
		return false
	var used := image.get_used_rect()
	if used.size.x<4 or used.size.y<4:
		return false
	var eye: Camera3D = vp.get_node("Eye")
	var dot := eye.size/image.get_height()             # 한 픽셀의 크기(m)
	var mid := Vector2(used.get_center())-Vector2(image.get_size())*.5
	eye.h_offset += mid.x*dot
	eye.v_offset -= mid.y*dot
	eye.size = maxf(used.size.y,used.size.x*float(image.get_height())/image.get_width())*dot*room
	return true

## 동물 하나를 비스듬히 세운다. 바닥 그늘은 빼고, 모자는 산타 스킨을 찍을 때만 쓴다. 키는 메타 "tall"에 적는다.
## turn이 양수면 화면 오른쪽을, 음수면 왼쪽을 본다.
static func pose(parent: Node, id: String, turn := 28.) -> Node3D:
	var model := _stand(parent,id,deg_to_rad(180.+turn))
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh is QuadMesh or mesh.mesh is PlaneMesh:
			mesh.hide()
	for hat: Node3D in model.find_children("SantaHat","Node3D",true,false):
		hat.visible = id=="santa"
	return model

## 무대 위에서 숨 쉬고 두리번거리게 한다. 동물은 광장의 바닥 높이를 따르므로, 그 바닥에 올려놓고 움직인 다음 무대의 바닥으로 내린다.
static func live(model: Node3D, delta: float) -> void:
	if model.has_method("rest"):
		var ground := Ground.height(model.position.x,model.position.z)
		model.position.y += ground
		model.rest(delta)
		model.advance(delta)
		model.position.y -= ground

static func _stand(parent: Node, id: String, facing: float) -> Node3D:
	if Cast.STAND_INS.has(id):
		var actor: Node3D = Cast.add(parent,id,Vector3.ZERO,facing)
		if "_blink" in actor:             # 눈을 감은 순간이 찍히지 않게
			actor._blink = 9.
			actor._turn_wait = 99.
		if "_clock" in actor:
			actor._clock = 1.2
		live(actor,.001)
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
	holder.rotation.y = facing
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
