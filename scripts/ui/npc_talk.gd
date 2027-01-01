extends Control
## 저녁 정산이 끝나면 이웃이 찾아와 스킬 개조 셋 가운데 하나를 권한다 (v6.9 → v7 · ADR-050).
## 하얀 만화지 위: 왼쪽 컷에는 이웃이 "두둥!!" 서 있고, 오른쪽에는 스킬 셋이 사선으로 선 세로 컷에 들어 있다.
## 컷을 가리키면 그 컷만 물들고, 아래 말풍선에서 이웃이 그 스킬을 한마디로 설명한다. 좋아지는 것은 초록, 아쉬운 것은 분홍 형광펜.
## 컷이나 [이걸로 간다!]를 누르거나 숫자 1 · 2 · 3으로 고른다 (화살표와 Enter도 된다). 고르기 전에는 닫히지 않는다.
## 시안: docs/references/skill_mod_choice_spec.png. 컷 안의 3D는 skill_art.gd, 이웃은 npc_figure.gd, 글은 기획표(skill_mods.csv)에 있다.

const Ink = preload("res://scripts/ui/ink_ui.gd")
const Comic = preload("res://scripts/ui/comic.gd")
const Skill = preload("res://scripts/ui/skill_words.gd")
const Art = preload("res://scripts/ui/skill_art.gd")
const Figure = preload("res://scripts/ui/npc_figure.gd")
const Studio = preload("res://scripts/ui/photo_studio.gd")
const Outline = preload("res://scripts/ui/comic_ink.gdshader")
const Veil = preload("res://scripts/ui/discovery_veil.gdshader")

## 자리는 모두 1280×720 화면의 픽셀이고, 시안(1440×810)에서 잰 것이다
const PAGE := Rect2(36,22,1208,676)
## 컷의 바깥 꼭짓점. 왼쪽 위부터 시계 방향
const MAIN := [Vector2(55,42),Vector2(348.5,42),Vector2(320,498),Vector2(55,507.5)]
const CUTS := [
	[Vector2(357.5,42),Vector2(641.5,42),Vector2(613.5,485.5),Vector2(329,496.5)],
	[Vector2(650.5,42),Vector2(942.5,42),Vector2(914.5,475.5),Vector2(622,487)],
	[Vector2(951,42),Vector2(1232,42),Vector2(1232,464),Vector2(922.5,475.5)],
]
## 말풍선의 테두리. 꼬리 끝(TAIL)과 그 양옆 밑동만 뾰족하게 둔다
const BUBBLE := [Vector2(813,685),Vector2(322,684),Vector2(132,679.5),Vector2(98,671),Vector2(82,661),Vector2(70,649),Vector2(62,635),Vector2(58.5,623),Vector2(57,588),Vector2(65,563),Vector2(79,546.5),
	Vector2(88,541),Vector2(121,529),Vector2(157,525.7),Vector2(178,482),Vector2(220.5,522),Vector2(331,517),Vector2(579,512.3),Vector2(975,512.3),Vector2(1152,517.7),Vector2(1181,522),Vector2(1203,532),
	Vector2(1217,546),Vector2(1226.5,567),Vector2(1229,584),Vector2(1229,610),Vector2(1224,633),Vector2(1218,645),Vector2(1205,660),Vector2(1191,669),Vector2(1172,676),Vector2(1137,681.5)]
const TAIL := 14
const SAY := Vector2(125,584)      # 말의 왼쪽 끝과 가운데 높이
const SAY_WIDE := 880.0
const MARKS := Vector2(125,620)    # 형광펜 줄
const GO := Rect2(1036,569,164,72)
const GREEN := Color("#34d399")
const PINK := Color("#fb7185")
const ORANGE := Color("#ff6b35")

const RISE := .17                  # 컷 하나가 찍히는 시간
const FIRST := .30                 # 첫 컷이 찍히는 때
const STEP := .12                  # 다음 컷이 따라 찍히는 틈
const GUARD := .9                  # 이만큼은 누르는 것을 듣지 않는다. 연달아 누르던 손이 엉뚱한 것을 고르지 않게
const CALM := .3                   # 그동안 누른 것이 있으면 손이 멈춘 뒤 이만큼 더 기다린다
const STAY := 1.7                  # 고른 뒤의 한마디를 읽는 시간
const LEAVE := .24
const SPEAK := 46.0                # 1초에 나오는 글자 수

## 고르고 나면 이웃이 하는 말: 새 스킬을 어떻게 써 보는지 슬쩍 알려 준다.
const REPLY := {
	"mod_throw_minigun": "좋았어! 이제 꾹 누르고만 있어 봐, 손이 안 보일걸?",
	"mod_throw_megaloaf": "크하하! 끝까지 꾹 눌렀다 놓아 봐, 깜짝 놀랄걸?",
	"mod_throw_firework": "끝까지 꾹 눌렀다 놓으면… 팡! 이게 예술이지!",
	"mod_whistle_symphony": "좋습니다! 다음엔 길고 우아하게 부탁드려요!",
	"mod_whistle_snap": "짧고 굵게! 조금 참았다 불면 더 많이 올 거예요!",
	"mod_whistle_coinrain": "네? 하늘에서 동전이요?! …못 본 걸로 할게요!",
	"mod_disp_overclock": "풀가동 완료! 켜고 조금만 기다리시면 쏟아집니다~",
	"mod_disp_eco": "알뜰 모드 완료! 빵 하나에 두 배로 모일 거예요~",
	"mod_disp_idleking": "이제 켜 두고 팔짱만 끼고 계셔도 돼요~",
	"mod_orbital_heavy": "제일 무거운 놈으로 구워 둘게! Q 누르고 머리 조심해!",
	"mod_orbital_aura": "겉은 바삭, 속은 번쩍! Q 누르면 오래오래 빛날 거야!",
	"mod_orbital_triple": "하나로는 아쉽지! Q 누르면 셋이 연달아 간다!",
}

signal opened
signal closed

var cuts: Array[Control] = []     # 고르는 컷 셋 (skill_art.gd)
var veil: ColorRect
var page: Control
var button: Button                # [이걸로 간다!]
var group := ""                   # 지금 권하는 묶음
var figure: Figure
var _main: Control
var _booth: SubViewport
var _paper: Control
var _bubble: Control
var _bang: Control                # "두둥!!"
var _who := ""
var _name := ""
var _ids: Array[String] = []
var _hello := ""                  # 들어서며 하는 말
var _line := ""                   # 지금 하는 말
var _typed := 0.0
var _t := -1.0                    # 찾아온 지 몇 초. 음수면 아무도 없다
var _safe := GUARD                # 이때부터 고를 수 있다
var _picked := -1
var _gone := 0.0
var _leave := 0.0                 # 물러나는 중이면 0 → 1
var _hot := -1                    # 가리키는 컷. 마우스가 컷을 벗어나도 남는다
var _lift: Array[float] = [0.,0.,0.]
var _pressed := -1
var _held := false
var _hits := 0
var _quake := 0.0
var _puff := 0.0                  # 말이 바뀔 때 말풍선이 살짝 부푼다
static var _round := PackedVector2Array()

func _ready() -> void:
	name = "NpcTalk"
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	veil = ColorRect.new()
	veil.name = "Veil"
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var cloth := ShaderMaterial.new()
	cloth.shader = Veil
	cloth.set_shader_parameter("dark",.72)
	veil.material = cloth
	add_child(veil)
	page = _sheet(self,"Page",Callable())
	page.pivot_offset = PAGE.get_center()
	_paper = _sheet(page,"Paper",_draw_paper)
	_main = _sheet(page,"Main",_draw_main)
	_main.pivot_offset = Vector2(195,275)
	var ink := ShaderMaterial.new()
	ink.shader = Outline
	var body := _sheet(_main,"Body",_draw_body)
	body.material = ink
	_sheet(_main,"Rim",_draw_rim)
	for i in 3:
		var cut := Art.new()
		cut.name = "Cut%d"%(i+1)
		page.add_child(cut)
		cut.make(CUTS[i],i+1)
		cuts.append(cut)
	_bubble = _sheet(page,"Bubble",_draw_bubble)
	_bubble.pivot_offset = Vector2(178,520)
	button = Button.new()
	button.name = "Go"
	button.position = GO.position
	button.size = GO.size
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for what: Array in [["normal","#111111"],["hover","#2c2c33"],["pressed","#000000"],["hover_pressed","#000000"],["disabled","#111111"]]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(what[1])
		button.add_theme_stylebox_override(what[0],box)
	button.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	button.pressed.connect(func() -> void: choose(_hot))
	button.draw.connect(_draw_button)
	_bubble.add_child(button)
	_bang = _sheet(page,"Bang",func() -> void: Comic.cry(_bang,"두둥!!",Vector2(305,97),44,.15))
	_bang.pivot_offset = Vector2(305,97)
	hide()

## 직접 그리는 판. 크기를 화면만큼 준다: 크기가 0이면 원점이 화면 밖으로 조금만 나가도(흔들리거나 커질 때) 통째로 그려지지 않는다.
func _sheet(on: Control, what: String, paint: Callable) -> Control:
	var c := Control.new()
	c.name = what
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.size = Comic.SCREEN
	if paint.is_valid():
		c.draw.connect(paint)
	on.add_child(c)
	return c

func _exit_tree() -> void:
	_hold(false)

## ---------------------------------------------------------------------------
## 찾아오기
## ---------------------------------------------------------------------------
func holding() -> bool:
	return _t>=0.

## 이제 고를 수 있는지
func ripe() -> bool:
	return _t>=_safe and _picked<0

## 시작 화면 뒤에서 무대를 하나씩 손톱만 하게 그려 본다. 셰이더는 처음 그리는 순간에 만들어지고 그동안 화면이 멈추는데,
## 작은 무대는 햇빛이 광장과 달라 셰이더가 따로 만들어진다. 새 동물 배너도 같은 무대를 쓴다.
static func rehearse(on: Node) -> void:
	for id: String in Art.LOOK:
		var cut := Art.new()
		cut.position.x = 4000.                   # 화면 밖
		on.add_child(cut)
		cut.make([Vector2.ZERO,Vector2(8,0),Vector2(8,12),Vector2(0,12)],1)
		cut.open(id)
		await on.get_tree().process_frame
		cut.queue_free()
	var stage := Studio.booth(Vector2i(16,24))
	on.add_child(stage)
	stage.add_child(Figure.new("baker").root)
	Studio.aim(stage,Studio.pose(stage,"sparrow").get_meta("tall"))
	await on.get_tree().process_frame
	stage.queue_free()

func open(what: String) -> void:
	var list := IncData.mods_in(what)
	group = what
	_ids.clear()
	for i in list.size():
		_ids.append(list[i].id)
		cuts[i].open(list[i].id)
	_who = list[0].npc
	_name = list[0].npc_name
	_hello = list[0].says
	_stage()
	_t = 0.
	_safe = GUARD
	_picked = -1
	_pressed = -1
	_gone = 0.
	_leave = 0.
	_quake = 0.
	_hot = -1
	_hits = 0
	_lift.fill(0.)
	for i in 3:
		page.move_child(cuts[i],2+i)
	_say(_hello)
	_hold(true)
	_pose()
	show()
	for sheet: Control in [_paper,_main,_main.get_node("Rim"),_bubble,_bang]:
		sheet.queue_redraw()
	Sfx.cue("stinger_whoosh",-9.)
	opened.emit()

## 이웃이 서는 작은 무대
func _stage() -> void:
	_booth = Studio.booth(Vector2i(587,931),Color.BLACK)
	_booth.name = "NpcStage"
	add_child(_booth)
	figure = Figure.new(_who)
	_booth.add_child(figure.root)
	var eye: Camera3D = _booth.get_node("Eye")
	eye.projection = Camera3D.PROJECTION_PERSPECTIVE
	if figure.person:                          # 살짝 올려다보는 상반신. 얼굴은 컷의 오른쪽에 온다
		eye.fov = 30.
		var t := figure.tall
		eye.look_at_from_position(Vector3(-.24,t*.73,t*.86),Vector3(-.10,t*.795,0),Vector3.UP)
	else:
		eye.fov = 40.
		eye.look_at_from_position(Vector3(-.06,.10,1.75),Vector3(-.06,.02,0),Vector3.UP)

## 저장을 새로 읽거나 타이틀로 돌아갈 때
func clear() -> void:
	_t = -1.
	_picked = -1
	hide()
	_hold(false)
	_drop()

## 다 쓴 무대는 치운다.
func _drop() -> void:
	if _booth:
		_booth.queue_free()
	_booth = null
	figure = null
	for cut in cuts:
		cut.shut()

func _hold(on: bool) -> void:
	if _held!=on:
		_held = on
		GameState.paused = on

func _say(words: String) -> void:
	if words==_line and _typed>0.:
		return
	_line = words
	_typed = 0.
	_puff = 1.
	_bubble.queue_redraw()

## ---------------------------------------------------------------------------
## 고르기
## ---------------------------------------------------------------------------
## 누르거나 숫자 글쇠를 눌러 고른다. 아직 이르면 못 들은 척하고 조금 더 기다린다.
func choose(i: int) -> bool:
	if not holding() or i<0 or i>=_ids.size() or _picked>=0:
		return false
	if not ripe():
		_safe = maxf(_safe,_t+CALM)
		return false
	if not GameState.pick_mod(_ids[i]):
		return false
	_point(i,true)
	_picked = i
	_gone = 0.
	_quake = 1.
	cuts[i].burst = 1.
	_say(REPLY[_ids[i]])
	if figure:
		figure.hello()
	Sfx.cue("toast_stamp_pop",-4.)
	Sfx.cue("ui_buy_chime",-10.)
	return true

func _point(i: int, quiet := false) -> void:
	if _picked>=0 or i==_hot or i<0:
		return
	_hot = i
	page.move_child(cuts[i],4)                      # 가리키는 컷의 노란 테가 이웃한 컷 위로 올라온다
	_say(IncData.get_mod(_ids[i]).hover)
	_typed = INF                                    # 가리킬 때마다 바로 읽히게 한꺼번에 나온다
	_bubble.queue_redraw()
	button.queue_redraw()
	if ripe() and not quiet:
		Sfx.cue("phone_tab_tap",-14.)

## 화살표
func step(way: int) -> void:
	if _t>=FIRST and not _ids.is_empty():
		_point(posmod((_hot if _hot>=0 else (-1 if way>0 else 0))+way,_ids.size()))

## Enter · Space: 가리키는 컷이 있으면 고른다.
func confirm() -> void:
	if ripe():
		choose(_hot)
	else:
		_nudge()

## 고를 때가 아닌데 눌렀다. 고른 뒤면 물러나고, 막 찾아온 참이면 누르던 손이므로 못 들은 척한다.
func _nudge() -> void:
	if _picked>=0:
		if _gone>.35:
			if _typed<_line.length():
				_typed = INF
				_bubble.queue_redraw()
			else:
				_gone = maxf(_gone,STAY)
	_safe = maxf(_safe,_t+CALM)

## 컷의 한가운데
func middle(i: int) -> Vector2:
	var sum := Vector2.ZERO
	for p: Vector2 in CUTS[i]:
		sum += p
	return sum/CUTS[i].size()

## 이 자리에 있는 컷. 없으면 −1
func cut_at(at: Vector2) -> int:
	for i in _ids.size():
		if Geometry2D.is_point_in_polygon(at,PackedVector2Array(CUTS[i])):
			return i
	return -1

## 같은 컷 안에서 눌렀다 떼야 고른다. 누르고 있던 손을 떼는 것으로는 고르지 않는다.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _t>=FIRST:
			_point(cut_at(event.position))
		return
	if not (event is InputEventMouseButton) or event.button_index!=MOUSE_BUTTON_LEFT:
		return
	accept_event()
	var i := cut_at(event.position)
	if not event.pressed:
		if _pressed>=0 and _pressed==i:
			choose(i)
		_pressed = -1
	elif ripe():
		_pressed = i
		_point(i)
	else:
		_nudge()

## ---------------------------------------------------------------------------
## 움직임
## ---------------------------------------------------------------------------
## 이웃이 와 있는 동안 true
func advance(delta: float) -> bool:
	if _t<0.:
		return false
	delta = minf(delta,1./20.)
	_t += delta
	_quake = maxf(0.,_quake-delta/.22)
	_puff = maxf(0.,_puff-delta/.16)
	if _typed<_line.length() and _t>=.45:
		_typed += delta*SPEAK
		_bubble.queue_redraw()
	if _picked>=0:
		_gone += delta
		if _gone>=STAY:
			_leave += delta/LEAVE
			if _leave>=1.:
				_t = -1.
				hide()
				_hold(false)
				_drop()
				closed.emit()
				return false
	# 탁, 탁, 탁, 두둥
	var marks := [.16,FIRST+RISE*.6,FIRST+STEP+RISE*.6,FIRST+STEP*2.+RISE*.6,FIRST+STEP*3.+.08]
	while _hits<marks.size() and _t>=marks[_hits]:
		Sfx.cue("toast_stamp_pop",[-11.,-12.,-11.,-10.,-7.][_hits])
		_quake = [.5,.4,.4,.5,1.][_hits]
		_hits += 1
	for i in cuts.size():
		_lift[i] = lerpf(_lift[i],1. if i==_hot else 0.,1.-exp(-delta*18.))
		if _lift[i]<.004 and i!=_hot:
			_lift[i] = 0.
		cuts[i].hot = _lift[i]
		cuts[i].play(delta)
	if figure:
		figure.advance(delta)
		(_main.get_node("Body") as Control).queue_redraw()
	button.visible = _hot>=0 and _picked<0
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if ripe() and cut_at(get_local_mouse_position())>=0 else CURSOR_ARROW
	_pose()
	return true

func _pose() -> void:
	var out := _leave*_leave
	(veil.material as ShaderMaterial).set_shader_parameter("amount",smoothstep(0.,.16,_t)*(1.-out))
	# 판: 아래에서 비스듬히 날아들고, 물러날 때는 위로 빠진다
	var land := Comic.back(_t/.22)
	var far := maxf(0.,1.-land)
	var shake := Vector2(sin(_t*91.),cos(_t*77.))*4.*_quake*_quake
	page.position = Vector2(-120.*far,far*780.-maxf(0.,land-1.)*150.-820.*out)+shake
	page.rotation = (1.-land)*.08-out*.07
	_main.scale = Vector2.ONE*(1.+.02*maxf(0.,Comic.back((_t-.14)/.2)-1.))
	for i in cuts.size():
		var u := clampf((_t-FIRST-STEP*i)/RISE,0.,1.)
		cuts[i].visible = u>0.
		cuts[i].scale = Vector2.ONE*(lerpf(1.35,1.,Comic.back(u))+.014*_lift[i]+(.05*sin(PI*minf(1.,_gone/.22)) if _picked==i else 0.))
		cuts[i].modulate = Color(1,1,1,smoothstep(0.,.4,u)) if _picked<0 or _picked==i else Color.WHITE.lerp(Color(.72,.74,.78),minf(1.,_gone/.18))
	var bang := clampf((_t-FIRST-STEP*3.)/.10,0.,1.)
	_bang.visible = bang>0.
	_bang.scale = Vector2.ONE*lerpf(2.4,1.,bang*bang)
	_bang.rotation = .02*sin(floorf(_t*8.)*2.1)*(1. if _t<1.4 else .4)
	var pop := Comic.back((_t-.34)/.16)
	_bubble.visible = _t>.34
	_bubble.scale = Vector2.ONE*maxf(.01,pop)*(1.+.008*sin(PI*_puff))

# ---------------------------------------------------------------------------
# 그리기
# ---------------------------------------------------------------------------
func _draw_paper() -> void:
	_paper.draw_rect(Rect2(PAGE.position+Vector2(9,10),PAGE.size),Color(0,0,0,.55))
	_paper.draw_rect(PAGE,Comic.BLACK)
	_paper.draw_rect(PAGE.grow(-4.),Color.WHITE)

func _inner() -> PackedVector2Array:
	return Comic.grown(PackedVector2Array(MAIN),-3.5)

## 이웃의 컷: 노을빛 도시
func _draw_main() -> void:
	var shape := PackedVector2Array(MAIN)
	Comic.fill(_main,shape,Comic.BLACK)
	var inner := _inner()
	_main.draw_polygon(inner,PackedColorArray([Color("#f59e56"),Color("#f59e56"),Color("#e0814a"),Color("#e0814a")]))
	var town := PackedVector2Array([Vector2(50,212.5),Vector2(104.5,212.5),Vector2(104.5,257),Vector2(144,257),Vector2(144,182),Vector2(252,182),Vector2(252,300),Vector2(296,300),Vector2(296,214),Vector2(380,214),Vector2(380,520),Vector2(50,520)])
	for piece in Geometry2D.intersect_polygons(town,inner):
		var tint := PackedColorArray()
		for p in piece:
			tint.append(Color("#cf6843").lerp(Color("#c6583b"),clampf((p.y-182.)/320.,0.,1.)))
		_main.draw_polygon(piece,tint)
	for lamp in [Rect2(74.5,230.5,12.5,19.5),Rect2(160,199,14,23)]:
		_main.draw_rect(lamp,Color("#e1995e"))

func _draw_body() -> void:
	if _booth==null:
		return
	var body := _main.get_node("Body") as Control
	(body.material as ShaderMaterial).set_shader_parameter("wide",4.5 if figure.person else 7.)
	var inner := _inner()
	var uv := PackedVector2Array()
	for p in inner:
		uv.append((p-Vector2(55,42))/Vector2(293.5,465.5))
	body.draw_colored_polygon(inner,Color.WHITE,uv,_booth.get_texture())

func _draw_rim() -> void:
	var rim := _main.get_node("Rim") as Control
	var ring := Comic.grown(PackedVector2Array(MAIN),-1.75)
	ring.append(ring[0])
	ring.append(ring[1])
	rim.draw_polyline(ring,Comic.BLACK,3.5,true)
	var box := Rect2(55,42,Comic.wide(Ink.BOLD,_name,17)+28.,32)
	rim.draw_rect(box,Comic.BLACK)
	rim.draw_rect(box.grow(-3.),ORANGE)
	Comic.write(rim,Ink.BOLD,_name,box.position.x+14.,box.get_center().y,17,Color.WHITE)

## 꼬리만 뾰족하고 나머지는 둥근 말풍선: 꼬리 밑동에서 밑동까지의 모서리를 네 번 깎는다
static func _balloon() -> PackedVector2Array:
	if _round.is_empty():
		var body := PackedVector2Array()
		for i in BUBBLE.size()-1:
			body.append(BUBBLE[(TAIL+1+i)%BUBBLE.size()])
		for pass_ in 4:
			var next := PackedVector2Array([body[0]])
			for i in body.size()-1:
				next.append(body[i].lerp(body[i+1],.25 if i>0 else .0))
				next.append(body[i].lerp(body[i+1],.75 if i<body.size()-2 else 1.))
			body = next
		_round = body
		_round.append(BUBBLE[TAIL])
	return _round

func _draw_bubble() -> void:
	var line := _balloon()
	Comic.fill(_bubble,line,Color.WHITE)
	var ring := line.duplicate()
	ring.append(line[0])
	_bubble.draw_polyline(ring,Comic.BLACK,4.,true)
	if _ids.is_empty():
		return
	var words := "\"%s\""%_line
	var px := Comic.fit(Ink.BOLD,words,27,SAY_WIDE)
	Comic.write(_bubble,Ink.BOLD,words.substr(0,mini(words.length(),int(minf(_typed,999.))+1)),SAY.x,SAY.y,px,Comic.BLACK)
	if _picked>=0:
		return
	if _hot<0:
		Comic.write(_bubble,Ink.BOLD,"마음에 드는 컷을 누르세요",MARKS.x,MARKS.y,17,Color("#64748b"))
		return
	var def := IncData.get_mod(_ids[_hot])
	var x := MARKS.x
	for side: Array in [[def.up,GREEN,Color("#064e3b")],[def.down,PINK,Color.WHITE]]:
		for bit: Array in Skill.parts(side[0]):
			var text: String = bit[0]
			if not bit[1]:
				x += Comic.write(_bubble,Ink.BOLD,text,x,MARKS.y,17,Comic.BLACK)
				continue
			var box := Rect2(x+1.,MARKS.y-14.,Comic.wide(Ink.BOLD,text,17)+20.,28.)
			_bubble.draw_rect(box,Comic.BLACK)
			_bubble.draw_rect(box.grow(-2.),side[1])
			Comic.write(_bubble,Ink.BOLD,text,box.position.x+10.,MARKS.y,17,side[2])
			x = box.end.x+5.
		x += 9.

func _draw_button() -> void:
	var text := "이걸로 간다!"
	var mid := GO.size.x*.5
	Comic.write(button,Ink.BOLD,text,mid-Comic.wide(Ink.BOLD,text,21)*.5,28.,21,Color("#ffe14d"))
	var small := "클릭 / KEY %d"%(_hot+1)
	Comic.write(button,Ink.BOLD,small,mid-Comic.wide(Ink.BOLD,small,13)*.5,52.,13,Color.WHITE)
