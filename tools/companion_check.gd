extends Node3D
## 모델 확인 창. 넣어 둔 동물 모델을 비둘기 옆에 세워 보고, 방향과 크기를 맞춰 저장한다.
## 키는 기획 표(animal_companions.csv의 world_height_m)에서 오고, 여기서는 거기에 곱할 배율만 저장한다.
## check_models.bat을 두 번 누르면 새로 넣은 파일을 읽은 뒤 이 창이 뜬다.
## 저장하는 곳: assets/data/companion_models.csv (게임이 읽는 표)

const Cast = preload("res://scripts/companion_cast.gd")
const Model = preload("res://scripts/model_actor.gd")
const Santa = preload("res://scripts/santa.gd")
const JOBS := {"idle":"쉬기","walk":"걷기","run":"뛰기","fly":"날기","eat":"먹기","stand":"던지기"}
const HEAVY := 30000              # 이보다 촘촘하면 줄이라고 알려 준다
var PIGEON: float = IncData.tiers()[0].tall

var actor: Node3D
var now := ""                     # 보고 있는 동물
var dirty := false
var _row := {}
var _view := Vector2(.42,.26)     # 보는 쪽 (좌우, 위아래)
var _far := 2.4
var _strolling := false
var _cam := Camera3D.new()
var _stage := Node3D.new()
var _list := VBoxContainer.new()
var _rows := {}
var _title := _words(30)
var _about := _words(17,Color("#5b5247"))
var _size := _words(20)
var _moves := HFlowContainer.new()
var _save := _button("저장하기",func() -> void: save(),24)
var _told := _words(17,Color("#2f7d4f"))

func _ready() -> void:
	get_window().title = "동물 모델 확인"
	GameState.save_enabled = false
	_world()
	_panels()
	var first := ""
	for def in IncData.companions():
		if first=="" and Cast.file(def.id)!="":
			first = def.id
	show_animal(first if first!="" else "chick")

func _world() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#cfe3ea")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#fff6e8")
	env.environment.ambient_light_energy = .7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff5df")
	sun.light_energy = 1.3
	sun.rotation_degrees = Vector3(-42,152,0)      # 앞(-Z)에서 비춘다
	add_child(sun)
	var ground := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 2.6
	disc.bottom_radius = 2.6
	disc.height = .02
	disc.radial_segments = 72
	ground.mesh = disc
	ground.position.y = -.011
	ground.material_override = _flat(Color("#e9dcc6"))
	add_child(ground)
	# 얼굴이 이 화살표 쪽을 보아야 한다.
	var arrow := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector2 in [Vector2(-.04,-.56),Vector2(.04,-.56),Vector2(.04,-.72),Vector2(-.04,-.56),Vector2(.04,-.72),Vector2(-.04,-.72),Vector2(-.1,-.72),Vector2(.1,-.72),Vector2(0,-.87)]:
		st.add_vertex(Vector3(p.x,.004,p.y))
	arrow.mesh = st.commit()
	var red := _flat(Color("#d2553f"))
	red.cull_mode = BaseMaterial3D.CULL_DISABLED
	arrow.material_override = red
	add_child(arrow)
	_sign("얼굴이 보는 쪽",Vector3(.45,.02,-.76))
	var pigeon := ToonFactory.pigeon(0)
	pigeon.scale = Vector3.ONE*(PIGEON/ToonFactory.BIRD_TALL)
	pigeon.position = Vector3(.8,0,.05)
	add_child(pigeon)
	_sign("비둘기",Vector3(.8,.02,-.3))
	add_child(_stage)
	_cam.fov = 40
	add_child(_cam)
	_look()

func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat

func _sign(words: String, at: Vector3) -> void:
	var sign := Label3D.new()
	sign.text = words
	sign.font_size = 40
	sign.pixel_size = .0017
	sign.modulate = Color("#3c342b")
	sign.outline_modulate = Color.WHITE
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = at
	add_child(sign)

func _look() -> void:
	var aim := Vector3(.2,.27,-.15)
	_cam.look_at_from_position(aim+Vector3(-sin(_view.x)*cos(_view.y),sin(_view.y),-cos(_view.x)*cos(_view.y))*_far,aim,Vector3.UP)

# ---------------------------------------------------------------------------
# 화면
# ---------------------------------------------------------------------------
static func _words(size: int, color := Color("#2b2620")) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

static func _box(color: Color, round := 12) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(round)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 7
	box.content_margin_bottom = 7
	return box

func _button(words: String, on_press: Callable, size := 18) -> Button:
	var button := Button.new()
	button.text = words
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size",size)
	for state in ["normal","hover","pressed","disabled"]:
		button.add_theme_stylebox_override(state,_box({"normal":Color("#e8dfd0"),"hover":Color("#ded2be"),"pressed":Color("#cdbfa7"),"disabled":Color("#efeae1")}[state]))
	for state in ["font_color","font_hover_color","font_pressed_color"]:
		button.add_theme_color_override(state,Color("#2b2620"))
	button.add_theme_color_override("font_disabled_color",Color("#a89f92"))
	button.pressed.connect(on_press)
	return button

func _panel(side: int, wide: float) -> VBoxContainer:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	var back := _box(Color("#fbf7ef"),0)
	back.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel",back)
	panel.set_anchors_preset(side)
	panel.anchor_bottom = 1.
	panel.offset_left = 0. if side==Control.PRESET_TOP_LEFT else -wide
	panel.offset_right = wide if side==Control.PRESET_TOP_LEFT else 0.
	layer.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	panel.add_child(column)
	return column

func _panels() -> void:
	var left := _panel(Control.PRESET_TOP_LEFT,250)
	var head := _words(24)
	head.text = "동물 모델"
	left.add_child(head)
	var count := _words(16,Color("#5b5247"))
	count.text = "내 모델 %d / %d"%[IncData.companions().filter(func(def: Dictionary) -> bool: return Cast.file(def.id)!="").size(),IncData.companions().size()]
	left.add_child(count)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	for def in IncData.companions():
		var own: bool = Cast.file(def.id)!=""
		var row := _button("%s%s"%[def.name,"  (내 모델)" if own else ""],show_animal.bind(def.id),17)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_list.add_child(row)
		_rows[def.id] = row
	if not Cast.strangers.is_empty():
		var odd := _words(15,Color("#b23a2a"))
		odd.text = "이름을 알아볼 수 없는 파일\n"+"\n".join(Cast.strangers)
		left.add_child(odd)

	var right := _panel(Control.PRESET_TOP_RIGHT,300)
	right.add_child(_title)
	right.add_child(_about)
	right.add_child(HSeparator.new())
	right.add_child(_pair(_button("왼쪽으로 돌리기",turn.bind(-45.)),_button("오른쪽으로 돌리기",turn.bind(45.))))
	right.add_child(_pair(_button("앞으로 기울이기",tilt.bind(-90.)),_button("뒤로 기울이기",tilt.bind(90.))))
	right.add_child(_pair(_button("작게",grow.bind(1./1.05)),_button("크게",grow.bind(1.05))))
	right.add_child(_size)
	right.add_child(HSeparator.new())
	_moves.add_theme_constant_override("h_separation",6)
	_moves.add_theme_constant_override("v_separation",6)
	right.add_child(_moves)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(space)
	right.add_child(_told)
	_save.add_theme_stylebox_override("normal",_box(Color("#ffcf4a")))
	_save.add_theme_stylebox_override("hover",_box(Color("#ffd968")))
	_save.custom_minimum_size.y = 56
	right.add_child(_save)

func _pair(a: Button, b: Button) -> HBoxContainer:
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation",8)
	for button in [a,b]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size",16)
		pair.add_child(button)
	return pair

# ---------------------------------------------------------------------------
# 동물
# ---------------------------------------------------------------------------
func show_animal(id: String) -> void:
	for key: String in _rows:
		_rows[key].add_theme_stylebox_override("normal",_box(Color("#ffe39a") if key==id else Color("#fbf7ef")))
	now = id
	_row = Cast._row(id)
	_strolling = false
	_put()

func _put() -> void:
	if actor:
		actor.free()
	actor = Cast.add(_stage,now,Vector3.ZERO,0.)
	var own := Cast.file(now)
	var def := IncData.get_companion(now)
	_title.text = def.name
	var stays: bool = now in ["sparrow","crow","seagull"]       # 떼와 함께 게임에 있던 새 모델
	_about.text = ("게임에 원래 있던 모델이에요.\n바꾸려면 %s.glb 파일을 넣으세요." if stays else "아직 임시 모델이에요.\n%s.glb 파일을 폴더에 넣어 주세요.")%now
	if own!="":
		var kit := Model.prepare(own,_row.tall,_row.turn,_row.tilt)
		_about.text = "%s\n면 %s개%s"%[own.get_file(),IncData.comma(kit.triangles),"\n너무 촘촘해요. 3만 개 아래로 줄여 주세요." if kit.triangles>HEAVY else ""]
	_size.text = "키 %dcm (기획 %dcm)\n비둘기는 %dcm"%[roundi(_row.tall*100.),roundi(def.tall*100.),roundi(PIGEON*100.)]
	for child in _moves.get_children():
		child.free()
	_moves.add_child(_button("산타 모자",func() -> void: Santa.set_enabled(get_tree(),not Santa.enabled),15))
	_moves.add_child(_button("걸어 보기",func() -> void: _strolling = not _strolling,15))
	_moves.add_child(_button("재롱 보기",func() -> void: actor.perform(),15))
	if own!="":
		var names: Array = []
		if actor._player:
			names = actor._roles.keys().map(func(role: String) -> String: return JOBS[role])
			if not actor._tricks.is_empty():
				names.append("재롱 %d가지"%actor._tricks.size())
		var said := _words(16,Color("#5b5247"))
		said.custom_minimum_size.x = 268
		said.text = "파일에 든 동작: "+", ".join(PackedStringArray(names)) if not names.is_empty() else "파일에 동작이 없어요.\n게임이 통통 튀며 걷게 해 줘요."
		_moves.add_child(said)
	_save.disabled = not dirty
	for part in _save.get_parent().find_children("*","HBoxContainer",false,false):
		part.visible = own!=""
	_size.visible = own!=""

func turn(degrees: float) -> void:
	_row.turn = fposmod(_row.turn+degrees,360.)
	_changed()

func tilt(degrees: float) -> void:
	_row.tilt = fposmod(_row.tilt+degrees,360.)
	_changed()

func grow(times: float) -> void:
	Cast.resize(now,snappedf(_row.size*times,.01))
	_changed()

func _changed() -> void:
	dirty = true
	_told.text = ""
	_put()

func save() -> void:
	var file := FileAccess.open(Cast.SHEET,FileAccess.WRITE)
	if file==null:
		_told.text = "저장하지 못했어요. 표 파일이 다른 프로그램에서 열려 있는지 확인해 주세요."
		return
	file.store_string("id,name_ko,size_mult,turn_deg,tilt_deg\n")
	for def in IncData.companions():
		var row := Cast._row(def.id)
		file.store_string("%s,%s,%.2f,%d,%d\n"%[def.id,def.name,row.size,roundi(row.turn),roundi(row.tilt)])
	file.close()
	dirty = false
	_save.disabled = true
	_told.text = "저장했어요. 게임을 켜면 그대로 나와요."

func _process(delta: float) -> void:
	if actor==null:
		return
	if _strolling and not actor.moving():
		var angle := randf()*TAU
		actor.leap(Vector3(cos(angle),0,sin(angle))*randf_range(.3,.9)+Vector3(-.35,0,0),.9)
	elif not _strolling and not actor.moving():
		if actor.position.length()>.05:
			actor.leap(Vector3.ZERO,.9)
		else:
			actor.position = Vector3.ZERO
			actor.yaw = lerp_angle(actor.yaw,0.,minf(1.,delta*6.))
	actor.gaze_at = actor.position+Vector3(-sin(actor.yaw),actor.tall*.8,-cos(actor.yaw))     # 방향을 헷갈리지 않게 앞만 본다
	actor.advance(delta)
	actor.position.y = 0.

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		_view = Vector2(_view.x+event.relative.x*.008,clampf(_view.y+event.relative.y*.006,-.05,1.4))
		_look()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_far = clampf(_far*(.92 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.08),1.,8.)
		_look()
