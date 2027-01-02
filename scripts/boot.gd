extends CanvasLayer
## 게임을 켜면 맨 먼저 뜨는 장면. 엔진의 시작 화면(project.godot의 boot_splash)과 같은 그림을 이어받아
## 막대와 문구를 얹고, 본 게임을 불러온 다음 셔터 전환으로 타이틀을 보여 준다.
## 시안: docs/references/boot_loading_spec.png
const Display = preload("res://scripts/ui/display_settings.gd")
const Stinger = preload("res://scripts/ui/stinger.gd")
const Talk = preload("res://scripts/ui/npc_talk.gd")
const NUMBER: Font = preload("res://assets/fonts/Paperlogy-9Black.ttf")
const BOLD: Font = preload("res://assets/fonts/Pretendard-Bold.otf")
const MEDIUM: Font = preload("res://assets/fonts/Pretendard-Medium.otf")

const GAME := "res://scenes/main.tscn"
const WORDS_CSV := "res://assets/data/loading_tips.csv"    # 원본 docs/data/loading_tips.csv

## 본 게임이 쓰는 무거운 파일. 하나씩 불러오고 그때마다 화면을 다시 그려야 막대가 실제만큼 움직인다.
## 여기에 없는 파일은 마지막에 GAME과 함께 불러오므로, 빠뜨려도 막대가 조금 덜 고를 뿐이다.
## 엔진의 load_threaded_request는 일부러 쓰지 않는다. 스크립트가 딸려 부르는 파일은 진행률에 세지 않고,
## 다 불러온 직후에 창을 닫으면 엔진(4.7.1)이 죽는다.
const PARTS: Array[String] = [
	"res://assets/models/pigeon2_rig.glb",
	"res://assets/models/flock/pigeon.res",
	"res://assets/models/flock/pigeon.png",
	"res://assets/models/flock/pigeon_fantail.res",
	"res://assets/models/flock/pigeon_fantail.png",
	"res://assets/models/flock/pigeon_bread.res",
	"res://assets/models/flock/pigeon_bread.png",
	"res://assets/models/flock/pigeon_crowned.res",
	"res://assets/models/flock/pigeon_crowned.png",
	"res://assets/models/flock/pigeon_hiphop.res",
	"res://assets/models/flock/pigeon_hiphop.png",
	"res://assets/models/flock/pigeon_jacobin.res",
	"res://assets/models/flock/pigeon_jacobin.png",
	"res://assets/models/flock/pigeon_emperor.res",
	"res://assets/models/flock/pigeon_emperor.png",
	"res://assets/models/flock/pigeon_angel.res",
	"res://assets/models/flock/pigeon_angel.png",
	"res://assets/models/sparrow2_rig.glb",
	"res://assets/models/crow2_rig.glb",
	"res://assets/models/seagull2_rig.glb",
	"res://assets/models/rat_rig.glb",
	"res://assets/models/cat_rig.glb",
	"res://assets/models/props/prop_santa_hat.glb",
	"res://assets/models/gear/tool_basket.glb",
	"res://assets/models/gear/tool_slingshot.glb",
	"res://assets/models/gear/tool_racket.glb",
	"res://assets/models/gear/tool_blower.glb",
	"res://assets/models/gear/tool_bazooka.glb",
	"res://assets/models/gear/tool_drone_remote.glb",
	"res://assets/models/gear/tool_orbital_btn.glb",
	"res://assets/models/gear/prop_auto_sprinkler.glb",
	"res://assets/models/gear/prop_auto_catapult.glb",
	"res://assets/models/gear/prop_auto_kiosk.glb",
	"res://assets/models/gear/prop_auto_turret.glb",
	"res://assets/models/park/park_vending.glb",
	"res://assets/models/park/park_trash_bin.glb",
	"res://assets/models/park/park_mailbox.glb",
	"res://assets/models/park/park_nopigeon_sign.glb",
	"res://assets/models/park/park_fountain.glb",
	"res://assets/models/park/park_bus_stop.glb",
	"res://assets/models/baits/snack_shrimp.glb",
	"res://assets/models/baits/snack_popcorn.glb",
	"res://assets/models/baits/snack_chips.glb",
	"res://scripts/ui_skin.gd",
	"res://scripts/toon_factory.gd",
	"res://scripts/diorama_builder.gd",
	"res://scripts/plaza_player.gd",
	"res://scripts/ending_scene.gd",
	"res://scripts/hands.gd",
	"res://scripts/plaza_fx.gd",
	"res://scripts/plaza_spots.gd",
	"res://scripts/plaza_companions.gd",
	"res://scripts/plaza_strays.gd",
	"res://scripts/plaza_looks.gd",
	"res://scripts/plaza_street.gd",
	"res://scripts/plaza_feeders.gd",
	"res://scripts/title_plaza.gd",
	"res://scripts/ui/plaza_hud.gd",
]
## 처음부터 광장에 나와 있지 않은 것의 셰이더. 첫 필살기나 첫 피버에서 멈칫하지 않게 카메라 앞에 깨알만 하게 한 번 그려 둔다.
const LATER: Array[String] = ["bread_beam","strike_target","strike_fire","strike_wave","strike_wake","strike_glint",
	"bread_glow","aura_wheat","aura_light","gear","glass","rainbow",
	"orbit_earth","orbit_cells","orbit_jet","orbit_lens","orbit_coil","orbit_ring"]
const LATER_MANY: Array[String] = ["coin","fx_sprite","fx_ring","aura_sparks","strike_boards"]    # 여러 개를 한 번에 그리는 것
const LATER_FLAT: Array[String] = ["ui/discovery_veil","ui/comic_ink","orbit_ascent","orbit_speed_lines"]    # 화면에 덧씌우는 것
const LOADED := .72        # 파일을 다 불러왔을 때의 막대
const BUILT := .78         # 광장을 세웠을 때의 막대
const UNVEIL_STEPS := 14   # 광장을 처음 그리는 일을 나누는 프레임
const FILL_SPEED := 1.6    # 막대가 1초에 차오를 수 있는 양
const FULL_HOLD := .25     # 100%를 보여 주는 시간
const WORD_SECONDS := 1.5  # 문구가 바뀌는 간격
const SETTLE := 6          # 창을 바꾼 뒤 새 크기로 그려질 때까지 기다리는 프레임

const INK := Color("#2e231d")
const BAR := Rect2(367,531,546,29)

@onready var page: TextureRect = $Page
var _bar := Control.new()
var _percent: Label
var _status: Label
var _tip: Label
var _pen := StyleBoxFlat.new()
var _goal := 0.
var _shown := 0.
var _statuses: Array[String] = []
var _word_left := WORD_SECONDS

func _ready() -> void:
	_pen.corner_detail = 16
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_paint_bar)
	page.add_child(_bar)
	_percent = _line(NUMBER,19,INK,Rect2(BAR.end.x+14,BAR.position.y,100,BAR.size.y))
	_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_percent.text = "0%"
	_status = _line(BOLD,20,INK,Rect2(0,576,1280,29))
	_tip = _line(MEDIUM,15,Color("#7a6455"),Rect2(0,607,1280,24))
	_pick_words()
	_run()

func _run() -> void:
	Display.apply()                    # 저장해 둔 창 크기와 전체화면
	for i in SETTLE:
		await get_tree().process_frame
	# 다 불러올 때까지 붙들고 있어야 본 게임이 다시 읽지 않는다
	var held: Array[Resource] = []
	for i in PARTS.size():
		held.append(load(PARTS[i]))
		_goal = LOADED*(i+1)/(PARTS.size()+2.)
		await get_tree().process_frame
	var scene: PackedScene = load(GAME)
	_goal = LOADED
	await get_tree().process_frame
	var game := scene.instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	get_tree().root.move_child(self,-1)    # 입력을 가장 먼저 받아 막는다
	_goal = BUILT
	await _unveil(game)
	_goal = 1.
	while _shown<1.:
		await get_tree().process_frame
	await get_tree().create_timer(FULL_HOLD).timeout
	var stinger := Stinger.new()
	stinger.layer = layer+1
	add_child(stinger)
	stinger.covered.connect(page.queue_free)
	stinger.finished.connect(queue_free)
	stinger.play("중앙 광장","CENTRAL PLAZA")

## 셰이더는 물건을 처음 그리는 순간에 만들어지고 그동안 화면이 멈춘다. 가림막 뒤에서 몇 개씩 나눠 그려 둔다.
## visible은 게임이 쓰는 값이라 건드리지 않고, 카메라가 보는 층만 비웠다가 돌려놓는다.
func _unveil(game: Node) -> void:
	var things: Array[Node] = game.find_children("*","GeometryInstance3D",true,false).filter(
		func(n: Node) -> bool: return n.get_viewport()==get_viewport())
	var layers := {}
	for thing: GeometryInstance3D in things:
		layers[thing] = thing.layers
		thing.layers = 0
	for i in UNVEIL_STEPS:
		await get_tree().process_frame
		_goal = lerpf(BUILT,1.,(i+1.)/(UNVEIL_STEPS+1.))
		for thing: Variant in things.slice(things.size()*i/UNVEIL_STEPS,things.size()*(i+1)/UNVEIL_STEPS):
			if is_instance_valid(thing):
				thing.layers = layers[thing]
	var later := _samples()
	get_viewport().get_camera_3d().add_child(later)
	for path in LATER_FLAT:            # 값을 주지 않으면 밑에 있는 화면을 그대로 그리거나 비쳐 보여서 보이지 않는다
		var dot := ColorRect.new()
		dot.color = Color(1,1,1,0)
		dot.size = Vector2.ONE*2.
		dot.material = ShaderMaterial.new()
		dot.material.shader = load("res://scripts/%s.gdshader"%path)
		page.add_child(dot)
	await get_tree().process_frame
	await get_tree().process_frame
	later.queue_free()
	await Talk.rehearse(page)

func _samples() -> Node3D:
	var box := Node3D.new()
	for i in LATER.size()+LATER_MANY.size():
		var many := i>=LATER.size()
		var dot := QuadMesh.new()
		dot.size = Vector2.ONE*.003
		var paint := ShaderMaterial.new()
		paint.shader = load("res://scripts/%s.gdshader"%(LATER_MANY[i-LATER.size()] if many else LATER[i]))
		dot.material = paint
		var bit: GeometryInstance3D
		if many:
			bit = MultiMeshInstance3D.new()
			bit.multimesh = MultiMesh.new()
			bit.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			bit.multimesh.use_colors = true
			bit.multimesh.use_custom_data = true
			bit.multimesh.mesh = dot
			bit.multimesh.instance_count = 1
			bit.multimesh.set_instance_transform(0,Transform3D.IDENTITY)
		else:
			bit = MeshInstance3D.new()
			bit.mesh = dot
		bit.position = Vector3((i-5)*.01,0,-.4)
		box.add_child(bit)
	return box

## 불러오는 동안에는 아무것도 눌리지 않는다.
func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not is_instance_valid(page):
		return
	if _shown<_goal:
		_shown = minf(_goal,_shown+minf(delta,.1)*FILL_SPEED)
		_percent.text = "%d%%"%floori(_shown*100.)
		_bar.queue_redraw()
	_word_left -= delta
	if _word_left<=0. and _shown<1.:
		_word_left = WORD_SECONDS
		_next_status()

## 도움말 한 줄은 끝까지 두고, 짧은 문구는 불러오는 동안 바꿔 가며 보여 준다.
func _pick_words() -> void:
	var tips: Array[String] = []
	for row in IncData._read_csv(WORDS_CSV):
		(tips if row.kind=="tip" else _statuses).append(row.text_ko)
	_statuses.shuffle()
	_next_status()
	_tip.text = tips.pick_random()

func _next_status() -> void:
	_status.text = _statuses.pop_front()
	_statuses.append(_status.text)

func _line(font: Font, px: int, color: Color, box: Rect2) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = box.position
	label.size = box.size
	page.add_child(label)
	return label

func _paint_bar() -> void:
	_pill(Rect2(BAR.position+Vector2(4,4),BAR.size),INK)
	_pill(BAR,INK)
	_pill(BAR.grow(-3),Color("#ede2cc"))
	var full := BAR.grow(-4)
	if _shown<=0.:
		return
	var fill := Rect2(full.position,Vector2(maxf(full.size.y,full.size.x*_shown),full.size.y))
	_pill(fill,Color("#f4b83e"))
	_pill(Rect2(fill.position+Vector2(5,3),Vector2(fill.size.x-10,7)),Color("#ffd876"))

func _pill(box: Rect2, color: Color) -> void:
	_pen.bg_color = color
	_pen.set_corner_radius_all(ceili(box.size.y*.5))
	_bar.draw_style_box(_pen,box)
