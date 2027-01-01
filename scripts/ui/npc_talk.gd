extends Control
## 이웃이 불쑥 끼어들어 스킬 개조를 권하는 화면 (v6.9). 스킬을 배우거나 써 본 바로 뒤에 광장을 멈추고, 만화책 한 쪽이 탁 펼쳐진다.
## 왼쪽 큰 컷에서 이웃이 "두둥!!" 나타나 말풍선으로 한마디 하면, 오른쪽에 사선으로 나뉜 컷 셋이 차례로 찍힌다. 컷 하나가 스킬 하나다:
## 무슨 일이 벌어지는지는 그림으로, 자세한 것은 직각 나레이션 박스와 그 아래 요약 띠로 알려 준다.
## 컷을 누르거나 숫자 1 · 2 · 3으로 하나를 고른다 (화살표와 Enter도 된다). 고르기 전에는 닫히지 않는다.
## 던지느라 연달아 누르던 손이 엉뚱한 것을 고르지 않게, 나온 지 얼마 안 되었거나 방금까지 누르고 있었으면 듣지 않는다.
## 시안: docs/references/skill_mod_choice_spec.png. 컷 안의 그림은 skill_art.gd, 글은 skill_words.gd와 기획표(skill_mods.csv)에 있다.

const Ink = preload("res://scripts/ui/ink_ui.gd")
const Skill = preload("res://scripts/ui/skill_words.gd")
const Art = preload("res://scripts/ui/skill_art.gd")
const Veil = preload("res://scripts/ui/comic_veil.gdshader")
const CutPaint = preload("res://scripts/ui/comic_cut.gdshader")
const Clip = preload("res://scripts/ui/comic_clip.gdshader")
const Face = preload("res://scripts/ui/comic_face.gdshader")
const Balloon = preload("res://scripts/ui/comic_bubble.gdshader")

## 자리는 모두 1280×720 화면의 픽셀로 적는다 (창 크기가 바뀌어도 이 비율로 늘어난다)
const SCREEN := Vector2(1280,720)
const PAGE := Rect2(30,18,1212,674)
## 네 컷의 꼭짓점. 왼쪽 위부터 시계 방향으로
const MAIN := [Vector2(46,34),Vector2(421,34),Vector2(366,676),Vector2(46,676)]
const CUTS := [
	[Vector2(435,34),Vector2(1226,34),Vector2(1226,300),Vector2(409.3,334)],
	[Vector2(408,348),Vector2(834.3,330.3),Vector2(788.2,676),Vector2(380,676)],
	[Vector2(848.3,329.7),Vector2(1226,314),Vector2(1226,676),Vector2(802.2,676)],
]
const BOX := Vector2(370,160)      # 나레이션 박스
const BOXES := [Vector2(838,50),Vector2(400,504),Vector2(836,504)]
const HEAD := 32.0                 # 박스의 머리띠
const FOOT := 30.0                 # 박스의 요약 띠
const TALE := 18                   # 나레이션 글씨의 크기
const FACE_AT := Vector2(222,676)  # 초상화가 서 있는 자리 (아래 가운데)
const BUBBLE := Vector2(62,82)     # 말풍선의 왼쪽 위. 오른쪽 끝은 컷의 경계를 넘어간다
const BUBBLE_WIDE := 396.0         # 말 한 줄의 가장 긴 너비
const SAY := 22                    # 말의 글씨 크기
const SAY_LINE := 34.0

const SPEAK := 42.0                # 1초에 나오는 글자 수
const BREATH := 7                  # 문장과 문장 사이에 쉬는 만큼 (글자 수)
const HUSH := .62                  # 이웃이 다 나타나고 "두둥!!"이 찍힌 다음부터 말한다
const RISE := .24                  # 컷 하나가 찍히는 시간
const STEP := .15                  # 다음 컷이 따라 찍히는 틈
const GUARD := .9                  # 이만큼은 누르는 것을 듣지 않는다
const CALM := .4                   # 그동안 누른 것이 있으면 손이 멈춘 뒤 이만큼 더 기다린다
const STAY := 1.1                  # 고른 뒤의 한마디를 읽는 시간
const LEAVE := .26                 # 물러나는 시간. 광장은 그 뒤에 다시 움직인다
const REST := 20.0                 # 찾아올 이웃이 여럿이어도 다음 이웃은 이만큼 논 뒤에 온다. 고른 것을 먼저 써 보게
const SETTLE := 3.0                # 이어하기로 광장에 들어온 뒤 이만큼은 둘러보게 둔다

## 스킬을 배우거나 써 본 뒤 이웃이 끼어들기까지의 초. 폰을 보는 동안은 흐르지 않는다.
##   던지기: 모아 던지기를 처음 써 본 뒤 (톡톡 던지기만 하면 세 번 던진 뒤). "빵을 그렇게 던질 거면"
##   휘파람: 열 번째 휘파람을 분 뒤    살포기: 첫 살포기가 광장에 세워지는 것을 본 뒤    필살기: 처음 쏘기 전. "이왕 쏠 거면"
const CUE := {"throw":1.8,"whistle":1.2,"dispenser":2.6,"orbital":1.2}
const TRIES := 3
## 이웃마다 누가 끼어들었는지 적는 이름표
const CAST := {"baker":"빵집 사장님","police":"신입 순경","rider":"배달 라이더"}
## 묶음마다 큰 컷의 바탕 · 밝은 줄 · 짙은 망점, 나레이션 박스의 머리에 적는 말, 초상화의 크기 (말이 석 줄이면 말풍선에 가리지 않게 조금 작다), [첫 줄의 얼굴, 둘째 줄의 얼굴]
const SCENE := {
	"throw": {"tone":Color("#ffe047"),"pale":Color("#fff7bd"),"deep":Color("#f7b718"),"word":"비법","tall":500.,"faces":["npc_baker_neutral","npc_baker_smug"]},
	"whistle": {"tone":Color("#7fd4ff"),"pale":Color("#e2f6ff"),"deep":Color("#35a2ec"),"word":"요령","tall":470.,"faces":["npc_police_surprised","npc_police_smug"]},
	"dispenser": {"tone":Color("#7be6c0"),"pale":Color("#e2fff2"),"deep":Color("#2fb98a"),"word":"세팅","tall":500.,"faces":["npc_rider_goggles_wink","npc_rider_wink"]},
	"orbital": {"tone":Color("#c4a8ff"),"pale":Color("#efe6ff"),"deep":Color("#8f68ea"),"word":"굽기","tall":478.,"faces":["npc_baker_surprised","npc_baker_smug"]},
}
## 고르고 나면 이웃이 하는 말: 새 스킬을 어떻게 써 보는지 슬쩍 알려 준다. [얼굴, 말]
const REPLY := {
	"mod_throw_minigun": ["npc_baker_smug","좋았어! 이제 꾹 누르고만 있어 봐, 손이 안 보일걸?"],
	"mod_throw_megaloaf": ["npc_baker_smug","크하하! 끝까지 꾹 눌렀다 놓아 봐, 깜짝 놀랄걸?"],
	"mod_throw_firework": ["npc_baker_smug","끝까지 꾹 눌렀다 놓으면… 팡! 이게 예술이지!"],
	"mod_whistle_symphony": ["npc_police_neutral","좋습니다! 다음엔 길고 우아하게 부탁드려요!"],
	"mod_whistle_snap": ["npc_police_smug","짧고 굵게! 조금 참았다 불면 더 많이 올 거예요!"],
	"mod_whistle_coinrain": ["npc_police_surprised","네? 하늘에서 동전이요?! …못 본 걸로 할게요!"],
	"mod_disp_overclock": ["npc_rider_goggles_wink","풀가동 완료! 빵 안 떨어지게 자주 채워 주세요~"],
	"mod_disp_eco": ["npc_rider_goggles_wink","알뜰 모드 완료! 빵값이 확 줄 거예요~"],
	"mod_disp_idleking": ["npc_rider_goggles_wink","이제 팔짱 끼고 구경만 하셔도 돼요~"],
	"mod_orbital_heavy": ["npc_baker_smug","제일 무거운 놈으로 구워 둘게! Q 누르고 머리 조심해!"],
	"mod_orbital_aura": ["npc_baker_smug","겉은 바삭, 속은 번쩍! Q 누르면 오래오래 빛날 거야!"],
	"mod_orbital_triple": ["npc_baker_smug","하나로는 아쉽지! Q 누르면 셋이 연달아 간다!"],
}
const GOOD := Color("#0b7a45")
const BAD := Color("#c02222")
const PAINT := [Color.TRANSPARENT,Color("#b9f6cf"),Color("#ffcbcb")]       # 나레이션에 칠하는 색: 그냥 · 좋아지는 것 · 아쉬운 것
const BRUSH := [Ink.INK,Color("#0a5c36"),Color("#9a1c1c")]
const CREAM := Color("#fffdf4")
const SEAL := Color("#e0301e")

signal opened
signal closed

var cuts: Array[Control] = []     # 고르는 컷 셋
var veil: ColorRect
var page: Control
var group := ""                   # 지금 권하는 묶음
var _main: Control
var _face: TextureRect
var _strip: Control               # 큰 컷 위의 이름표와 아래의 안내 띠
var _bang: TextureRect            # "두둥!!"
var _bubble: ColorRect
var _words: Control
var _arts: Array[Control] = []
var _boxes: Array[Control] = []
var _marks: Array[Control] = []   # 컷 위에 얹는 "이걸로!" 꼬리표와 "골랐어요!" 도장
var _name := ""
var _ids: Array[String] = []
var _tales: Array = []            # 컷마다 줄을 나눈 나레이션. 줄 = [[글, 색, x, 너비], …]
var _says: Array[String] = []     # 지금 하는 말. 한 줄에 하나
var _faces: Array = []            # 줄마다 짓는 얼굴
var _line := -1                   # 지금 말하는 줄
var _typed := 0.0                 # 나온 글자 수
var _t := -1.0                    # 끼어든 지 몇 초. 음수면 아무도 없다
var _out := -1.0                  # 컷 셋이 찍히기 시작한 때. 음수면 아직 말하는 중이다
var _safe := GUARD                # 이때부터 고를 수 있다
var _picked := -1
var _gone := 0.0                  # 고르고 나서 지난 초
var _stay := 0.0                  # 고른 뒤의 한마디를 읽게 두는 초
var _leave := 0.0                 # 물러나는 중이면 0 → 1
var _hop := 0.0                   # 말을 꺼낼 때 톡 튀어 오른다
var _puff := 0.0                  # 새 말을 꺼낼 때 말풍선이 부푼다
var _quake := 0.0                 # 무언가 찍힐 때 판이 흔들린다
var _hot := -1                    # 마우스나 화살표가 가리키는 컷
var _lift: Array[float] = [0.,0.,0.]
var _pressed := -1
var _held := false
var _hits := 0                    # 지금까지 탁 소리를 낸 횟수: 판, "두둥!!", 컷 셋
var _due := ""                    # 다음에 찾아올 이웃이 권할 묶음
var _wait := 0.0                  # 그 이웃이 끼어들 때까지 남은 초
var _threw := 0                   # 그때까지 던진 횟수
var _look := 0.0                  # 찾아올 이웃이 있는지 다시 볼 때까지 남은 초
var _asked := -9                  # 마지막으로 본 프레임. 폰이나 축하로 끊겼다 이어지면 바로 다시 본다
var _rest := 0.0                  # 아무도 오지 않고 놀게 두는 초
var _art := {}                    # 그림 이름 → 그림. 쓰는 동안 들고 있어야 한다
var _fetch: Array[String] = []    # 기다리는 동안 한 장씩 미리 읽을 그림
var _paper := {}

func _ready() -> void:
	name = "NpcTalk"
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	veil = ColorRect.new()
	veil.name = "Veil"
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	veil.material = _shade(Veil)
	add_child(veil)
	page = _sheet(self,"Page",_draw_page)
	page.pivot_offset = PAGE.get_center()
	_main = _cut("Main",MAIN)
	_face = TextureRect.new()
	_face.name = "Face"
	_face.mouse_filter = MOUSE_FILTER_IGNORE
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face.material = _shade(Face)
	_main.add_child(_face)
	_strip = _sheet(_main,"Strip",_draw_strip)
	for i in 3:
		var cut := _cut("Cut%d"%(i+1),CUTS[i])
		var art := Art.new()
		art.name = "Art"
		art.mouse_filter = MOUSE_FILTER_IGNORE
		art.size = SCREEN
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.material = _shade(Clip)
		cut.add_child(art)
		var box := _sheet(cut,"Box",_draw_box.bind(i))
		box.position = BOXES[i]
		box.size = BOX
		cuts.append(cut)
		_arts.append(art)
		_boxes.append(box)
		_marks.append(_sheet(cut,"Mark",_draw_mark.bind(i)))
	_bubble = ColorRect.new()
	_bubble.name = "Bubble"
	_bubble.mouse_filter = MOUSE_FILTER_IGNORE
	_bubble.material = _shade(Balloon)
	page.add_child(_bubble)
	_words = _sheet(_bubble,"Words",_draw_words)
	_bang = TextureRect.new()
	_bang.name = "Bang"
	_bang.mouse_filter = MOUSE_FILTER_IGNORE
	_bang.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bang.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	page.add_child(_bang)
	var sheet_ := StyleBoxFlat.new()
	sheet_.bg_color = Color("#fffdf7")
	sheet_.border_color = Ink.INK
	sheet_.set_border_width_all(6)
	_paper = {"page":sheet_}
	hide()

## 직접 그리는 판. 크기를 화면만큼 준다: 크기가 0이면 원점이 화면 밖으로 조금만 나가도(흔들리거나 커질 때) 통째로 그려지지 않는다.
func _sheet(on: Control, what: String, paint: Callable) -> Control:
	var c := Control.new()
	c.name = what
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.size = SCREEN
	c.draw.connect(paint)
	on.add_child(c)
	return c

static func _shade(what: Shader) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = what
	return out

## 컷 하나: 사선으로 자른 바탕. 가운데를 축으로 커지고 기운다.
func _cut(what: String, points: Array) -> Control:
	var cut := Control.new()
	cut.name = what
	cut.mouse_filter = MOUSE_FILTER_IGNORE
	var room := Rect2(points[0],Vector2.ZERO)
	for p: Vector2 in points:
		room = room.expand(p)
	cut.size = SCREEN
	cut.pivot_offset = room.get_center()
	page.add_child(cut)
	room = room.grow(3.)
	var back := ColorRect.new()
	back.name = "Back"
	back.mouse_filter = MOUSE_FILTER_IGNORE
	back.position = room.position
	back.size = room.size
	back.material = _shade(CutPaint)
	cut.add_child(back)
	_tint(cut,"side",_sides(points,Transform2D.IDENTITY))
	_tint(cut,"area",Vector4(room.position.x,room.position.y,room.size.x,room.size.y))
	return cut

## 컷의 바탕을 칠하는 셈에 값을 건넨다
static func _tint(cut: Control, what: String, value: Variant) -> void:
	((cut.get_node("Back") as ColorRect).material as ShaderMaterial).set_shader_parameter(what,value)

## 네 변마다 안쪽을 보는 방향과 거리
static func _sides(points: Array, by: Transform2D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in points.size():
		var a := by*(points[i] as Vector2)
		var along := (by*(points[(i+1)%points.size()] as Vector2)-a).normalized()
		out.append(Vector3(-along.y,along.x,-along.y*a.x+along.x*a.y))
	return out

func _exit_tree() -> void:
	_hold(false)

## ---------------------------------------------------------------------------
## 끼어들기
## ---------------------------------------------------------------------------
## 광장을 멈추고 이웃과 이야기하는 중인지
func holding() -> bool:
	return _t>=0.

## 이제 고를 수 있는지
func ripe() -> bool:
	return _out>=0. and _t>=_safe and _picked<0

## 곧 이웃이 끼어든다. 그동안 다른 축하는 그 뒤로 미룬다.
func near() -> bool:
	return _due!="" and _rest<=0. and (_due!="throw" or GameState.count("charged")>0 or GameState.count("throws")>=_threw+TRIES)

## 찾아올 이웃이 있으면 알맞은 때에 끼어든다. 광장에서 노는 동안 매 프레임 부른다.
func start(delta: float) -> bool:
	var frame := Engine.get_process_frames()
	_look = 0. if frame-_asked>1 else _look-delta
	_asked = frame
	if _look<=0.:
		_look = .2
		var due := GameState.mod_due()
		if due!=_due:
			_due = due
			_wait = CUE.get(due,0.)
			_threw = GameState.count("throws")
			_fetch = _needs(due)
	if not near():
		return false
	if not _fetch.is_empty():
		_picture(_fetch.pop_back())
	_wait -= delta
	if _wait>0.:
		return false
	open(_due)
	return true

## 이 묶음을 권하는 데 쓰는 그림
func _needs(what: String) -> Array[String]:
	var out: Array[String] = []
	if what=="":
		return out
	for def in IncData.mods_in(what):
		for actor: String in Art.CUT[def.id].uses:
			if not "comic/"+actor in out:
				out.append("comic/"+actor)
		var reply := "face/"+String(REPLY[def.id][0])
		if not reply in out:
			out.append(reply)
	for face: String in SCENE[what].faces:
		if not "face/"+face in out:
			out.append("face/"+face)
	out.append("comic/word_dudung")
	return out

func _picture(what: String) -> Texture2D:
	if not _art.has(what):
		_art[what] = load("res://assets/portraits/%s.png"%what.trim_prefix("face/") if what.begins_with("face/") else "res://assets/ui/%s.png"%what)
	return _art[what]

func open(what: String) -> void:
	var list := IncData.mods_in(what)
	for id in _needs(what):
		_picture(id)
	_due = ""
	_fetch.clear()
	group = what
	_ids.clear()
	_tales.clear()
	for i in list.size():
		var id: String = list[i].id
		_ids.append(id)
		_tales.append(_lay(Ink.MEDIUM,TALE,_told(id),BOX.x-32.))
		_arts[i].id = id
		_arts[i].art = _art
		_arts[i].clock = 1.7+i*.6
		var look: Dictionary = Art.CUT[id]
		for key: String in ["tone","pale","deep"]:
			_tint(cuts[i],key,look[key])
		_tint(cuts[i],"focus",look.at)
		_tint(cuts[i],"open",look.open)
		_tint(cuts[i],"wind",(look.get("wind",Vector2.ZERO) as Vector2).normalized())
	for key: String in ["tone","pale","deep"]:
		_tint(_main,key,SCENE[what][key])
	_tint(_main,"focus",Vector2(236,400))
	_tint(_main,"open",140.)
	_name = CAST[list[0].npc]
	_face.size = Vector2.ONE*SCENE[what].tall
	_face.pivot_offset = Vector2(_face.size.x*.5,_face.size.y)
	_bang.texture = _picture("comic/word_dudung")
	_bang.size = Vector2(176,176.*_bang.texture.get_height()/_bang.texture.get_width())
	_bang.pivot_offset = _bang.size*.5
	_t = 0.
	_out = -1.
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
		page.move_child(cuts[i],1+i)
	_say(list[0].says,SCENE[what].faces,-HUSH*SPEAK)
	_hold(true)
	_pose()
	show()
	Sfx.cue("stinger_whoosh",-9.)
	opened.emit()

## 저장을 새로 읽거나 타이틀로 돌아갈 때
func clear() -> void:
	_t = -1.
	_out = -1.
	_picked = -1
	_due = ""
	_look = 0.
	_rest = SETTLE
	hide()
	_hold(false)
	_drop()

## 다 쓴 그림은 놓아준다
func _drop() -> void:
	_art = {}
	_bang.texture = null
	_face.texture = null
	for art in _arts:
		art.art = {}
		art.id = ""

func _hold(on: bool) -> void:
	if _held!=on:
		_held = on
		GameState.paused = on

## 낱말을 줄에 나눠 담는다. 줄마다 길이가 비슷하고, 문장이나 쉼표에서 줄이 바뀌는 쪽을 고른다. 못 담으면 빈 배열
static func fold(font: Font, px: int, text: String, wide: float, most := 3) -> PackedStringArray:
	var words := text.split(" ",false)
	var gap := _wide(font," ",px)
	var upto := PackedFloat32Array([0.])            # 첫 낱말부터 여기까지의 너비. 글꼴에 묻는 것은 낱말마다 한 번뿐이다
	for word in words:
		upto.append(upto[-1]+_wide(font,word,px)+gap)
	var best := []
	var least := INF
	for k in range(1,mini(most,words.size())+1):
		var at := range(k)+[words.size()]           # 줄마다 첫 낱말, 그리고 끝
		while true:
			var longest := 0.
			for i in k:
				longest = maxf(longest,upto[at[i+1]]-upto[at[i]]-gap)
			if longest<=wide:
				var cost := k*.22
				for i in k:
					cost += pow((longest-(upto[at[i+1]]-upto[at[i]]-gap))/wide,2.)
					if i+1<k:
						var last := words[at[i+1]-1][-1]
						cost -= .22 if last in "!?…—~" else .18 if last=="," else 0.
				if cost<least:
					least = cost
					best = at.duplicate()
			var j := k-1
			while j>0 and at[j]==words.size()-k+j:
				j -= 1
			if j<=0:
				break
			at[j] += 1
			for n in range(j+1,k):
				at[n] = at[n-1]+1
	var lines := PackedStringArray()
	for i in best.size()-1:
		lines.append(" ".join(words.slice(best[i],best[i+1])))
	return lines

## 칠한 글을 줄로 나눈다: 줄마다 [[글, 색, x, 너비], …]
static func _lay(font: Font, px: int, told: Array, wide: float) -> Array:
	var out := []
	var at := 0
	for line in fold(font,px,told[0],wide):
		var row := []
		var from := 0
		for i in line.length()+1:
			if i==line.length() or i>from and told[1][at+i]!=told[1][at+from]:
				var words: String = line.substr(from,i-from)
				row.append([words,told[1][at+from],_wide(font,line.substr(0,from),px),_wide(font,words,px)])
				from = i
		out.append(row)
		at += line.length()+1
	return out

func _say(words: String, faces: Array, from := 0.) -> void:
	_says.assign(fold(Ink.BOLD,SAY,"\"%s\""%words,BUBBLE_WIDE))
	_faces = faces
	_typed = from
	_line = -1
	_puff = 1.
	_speak(0.)

## 이 줄을 다 말하고 쉬는 만큼. 문장이 끝나는 줄에서만 쉰다
func _pause(k: int) -> int:
	return BREATH if k+1<_says.size() and _says[k][-1] in "!?…~" else 0

## 말이 끝나는 글자
func _end() -> int:
	var n := 0
	for k in _says.size():
		n += _says[k].length()+_pause(k)
	return n

func _speak(delta: float) -> void:
	var end := _end()
	if _typed>=end and _line==_says.size()-1:
		return
	_typed = minf(end,_typed+delta*SPEAK)
	var from := 0
	for k in _says.size():
		if k>_line and _typed>=from or _line<0:          # 둘째 줄을 꺼낼 때 얼굴이 바뀌고 톡 튀어 오른다
			if _line<0 or k<_faces.size():
				_face.texture = _picture("face/"+String(_faces[mini(k,_faces.size()-1)]))
				_hop = 1.
			_line = k
		from += _says[k].length()+_pause(k)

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
	_picked = i
	_hot = i
	_gone = 0.
	_stay = STAY
	_quake = 1.
	var reply: Array = REPLY[_ids[i]]
	_say(reply[1],[reply[0]],-6.)
	Sfx.cue("toast_stamp_pop",-4.)
	Sfx.cue("ui_buy_chime",-10.)
	return true

func _point(i: int) -> void:
	if _picked>=0 or i==_hot:
		return
	_hot = i
	if i>=0:
		page.move_child(cuts[i],3)                  # 가리키는 컷이 이웃한 컷 위로 올라온다
		if ripe():
			Sfx.cue("phone_tab_tap",-14.)

## 화살표
func step(way: int) -> void:
	if _out>=0. and not _ids.is_empty():
		_point(posmod((_hot if _hot>=0 else (-1 if way>0 else 0))+way,_ids.size()))

## Enter · Space: 말하는 중이면 끝까지 보여 주고, 가리키는 컷이 있으면 고른다.
func confirm() -> void:
	if ripe():
		choose(_hot)
	else:
		_nudge()

## 고를 때가 아닌데 눌렀다. 말하는 중이면 끝까지 보여 주고, 고른 뒤면 물러난다. 막 끼어든 참이면 던지던 손이므로 못 들은 척한다.
func _nudge() -> void:
	if _picked>=0:
		if _gone>.35:
			if _typed<_end():
				_typed = _end()
			else:
				_stay = 0.
	elif _out<0. and _t>=GUARD:
		_typed = _end()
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

## 같은 컷 안에서 눌렀다 떼야 고른다. 던지려고 누르고 있던 손을 떼는 것으로는 고르지 않는다.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _out>=0. and _picked<0:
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
	else:
		_nudge()

## ---------------------------------------------------------------------------
## 움직임
## ---------------------------------------------------------------------------
## 이웃이 와 있어 광장을 멈춰 둔 동안 true
func advance(delta: float) -> bool:
	if _t<0.:
		if not GameState.paused:
			_rest = maxf(0.,_rest-delta)
		return false
	_t += delta
	_hop = maxf(0.,_hop-delta/.24)
	_puff = maxf(0.,_puff-delta/.20)
	_quake = maxf(0.,_quake-delta/.22)
	_speak(delta)
	var said := _typed>=_end()
	if _picked>=0:
		_gone += delta
		if said:
			_stay -= delta
		if _stay<=0.:
			_leave += delta/LEAVE
			if _leave>=1.:
				_t = -1.
				_rest = REST
				hide()
				_hold(false)
				_drop()
				closed.emit()
				return false
	elif said and _out<0.:
		_out = _t+.06
		_safe = maxf(_safe,_out+RISE+STEP*(_ids.size()-1))
	# 탁, 두둥, 탁, 탁, 탁
	var marks := [.22,.46]
	if _out>=0.:
		for i in _ids.size():
			marks.append(_out+i*STEP+RISE*.55)
	while _hits<marks.size() and _t>=marks[_hits]:
		Sfx.cue("toast_stamp_pop",[-11.,-7.,-12.,-11.,-10.][_hits])
		_quake = [.5,1.,.5,.5,.6][_hits]
		_hits += 1
	for i in cuts.size():
		_lift[i] = lerpf(_lift[i],1. if i==_hot else 0.,1.-exp(-delta*18.))
		if _picked<0 or _picked==i:
			_arts[i].clock += delta*(.55+.45*_lift[i])
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if _hot>=0 and ripe() else CURSOR_ARROW
	_pose()
	return true

static func _back(u: float) -> float:
	var v := clampf(u,0.,1.)-1.
	return 1.+2.7*v*v*v+1.7*v*v

func _pose() -> void:
	var out := _leave*_leave
	var cloth := veil.material as ShaderMaterial
	cloth.set_shader_parameter("amount",smoothstep(0.,.16,_t)*(1.-out))
	cloth.set_shader_parameter("rush",maxf(1.-smoothstep(.02,.36,_t),sin(PI*_leave)*.5))
	cloth.set_shader_parameter("beat",floorf(_t*14.))
	# 판: 아래에서 비스듬히 날아들고, 물러날 때는 위로 빠진다
	var land := _back(_t/.26)
	var shake := Vector2(sin(_t*91.),cos(_t*77.))*5.*_quake*_quake
	var far := maxf(0.,1.-land)
	page.position = Vector2(-120.*far,far*780.-maxf(0.,land-1.)*170.-820.*out)+shake
	page.rotation = (1.-land)*.10-out*.09
	# 큰 컷과 이웃
	_tint(_main,"beat",floorf(_t*12.) if _t<.7 or _hop>0. else 9.+floorf((_t-.7)*2.5))
	var rise := _back((_t-.16)/.30)
	var hop := sin(PI*(1.-_hop)) if _hop>0. else 0.
	var over := maxf(0.,rise-1.)                              # 넘친 만큼은 위로 늘어난다. 그림의 아랫단이 드러나지 않게
	_face.position = Vector2(FACE_AT.x-_face.size.x*.5,FACE_AT.y-_face.size.y+(1.-minf(1.,rise))*430.+4.)
	_face.rotation = (1.-minf(1.,rise))*.14
	_face.scale = Vector2(1.+.03*hop-.4*over,(1.+.045*hop+.9*over)*(1.+.004*sin(_t*2.3)))
	(_face.material as ShaderMaterial).set_shader_parameter("side",_sides(MAIN,_main.get_global_transform()))
	# "두둥!!"
	var bang := clampf((_t-.36)/.12,0.,1.)
	_bang.visible = _t>.36
	_bang.position = Vector2(446,250)-_bang.size*.5
	_bang.rotation = -.14+.03*sin(floorf(_t*8.)*2.1)*(1. if _t<1.2 else .35)
	_bang.scale = Vector2.ONE*(lerpf(2.6,1.,bang*bang)+.12*sin(PI*clampf((_t-.48)/.16,0.,1.)))
	# 말풍선
	var pop := _back((_t-.52)/.18)*(1.+.05*sin(PI*_puff)*float(_picked>=0))
	_bubble.visible = _t>.52
	_blow()
	_bubble.scale = Vector2.ONE*maxf(.01,pop)
	# 고르는 컷 셋
	for i in cuts.size():
		var cut := cuts[i]
		var u := (_t-_out-i*STEP)/RISE if _out>=0. else -1.
		var here := u>0.
		var fall := clampf(u/.55,0.,1.)                       # 떨어져 박히고, 살짝 눌렸다 돌아온다
		var size_ := lerpf(1.7,1.,fall*fall)-.035*sin(PI*clampf((u-.55)/.45,0.,1.)) if here else 1.
		var dull := 0.
		if _picked==i:
			size_ += .03*sin(PI*minf(1.,_gone/.22))+.022
		elif _picked>=0:
			dull = minf(1.,_gone/.18)
			size_ -= .03*dull
		else:
			size_ += .022*_lift[i]
		cut.scale = Vector2.ONE*size_
		cut.rotation = (1.-fall)*[.10,-.12,.12][i] if here else 0.
		_tint(cut,"filled",1. if here else 0.)
		_tint(cut,"flash",clampf(1.-(u-.55)/.8,0.,1.)*.85*float(here and u>.45) if _picked<0 else maxf(0.,1.-_gone/.2)*.7*float(_picked==i))
		_tint(cut,"hot",_lift[i] if _picked<0 or _picked==i else 0.)
		_tint(cut,"dull",dull)
		_tint(cut,"beat",floorf(_arts[i].clock*8.))
		_tint(cut,"flow",_arts[i].clock)
		var art := _arts[i]
		art.visible = here
		_boxes[i].visible = here
		_marks[i].visible = here
		if here:
			var clip := art.material as ShaderMaterial
			clip.set_shader_parameter("side",_sides(CUTS[i],cut.get_global_transform()))
			clip.set_shader_parameter("dull",dull)
			_boxes[i].modulate = Color.WHITE.lerp(Color(.80,.79,.77),dull)
			art.queue_redraw()
			_marks[i].queue_redraw()
	_strip.queue_redraw()
	_words.queue_redraw()

## 지금 하는 말에 맞춰 말풍선을 불어 둔다
func _blow() -> void:
	var wide := 0.
	for line in _says:
		wide = maxf(wide,_wide(Ink.BOLD,line,SAY))
	var body := Vector2(maxf(414.,wide+54.),_says.size()*SAY_LINE+32.)
	const PAD := 14.
	const TAIL := 34.
	var room := body+Vector2(PAD*2.+10.,PAD*2.+TAIL)
	_bubble.size = room
	_bubble.position = BUBBLE-Vector2.ONE*PAD
	_bubble.pivot_offset = Vector2(150.,room.y)
	var skin := _bubble.material as ShaderMaterial
	skin.set_shader_parameter("area",room)
	skin.set_shader_parameter("box",Vector4(PAD,PAD,body.x,body.y))
	skin.set_shader_parameter("root_a",Vector2(112.,PAD+body.y-3.))
	skin.set_shader_parameter("root_b",Vector2(146.,PAD+body.y-3.))
	skin.set_shader_parameter("tip",Vector2(152.,PAD+body.y+27.))
	_words.position = Vector2(PAD+27.,PAD+16.)

# ---------------------------------------------------------------------------
# 그리기
# ---------------------------------------------------------------------------
static func _wide(font: Font, text: String, px: int) -> float:
	return font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

static func _fit(font: Font, text: String, px: int, wide: float) -> int:
	while px>10 and _wide(font,text,px)>wide:
		px -= 1
	return px

## x에서 시작해 y가 글씨 가운데에 오게 쓴다. 쓴 너비를 돌려준다.
static func _write(on: Control, font: Font, text: String, x: float, y: float, px: int, color: Color) -> float:
	on.draw_string(font,Vector2(x,y+(font.get_ascent(px)-font.get_descent(px))*.5),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
	return _wide(font,text,px)

func _draw_page() -> void:
	page.draw_rect(Rect2(PAGE.position+Vector2(11,11),PAGE.size),Color(Ink.INK,.92))
	page.draw_style_box(_paper.page,PAGE)

## 큰 컷: 왼쪽 위의 이름표와 맨 아래의 안내 띠
func _draw_strip() -> void:
	if _name=="":
		return
	var title := "★ %s 난입!!"%_name
	var wide := _wide(Ink.BOLD,title,18)
	_strip.draw_rect(Rect2(46,34,wide+34.,34),Ink.INK)
	_write(_strip,Ink.BOLD,title,63.,51.,18,Ink.YELLOW)
	var up := smoothstep(0.,.22,_t-_out) if _out>=0. else 0.
	if up<=0.:
		return
	# 띠의 오른쪽 끝은 컷의 사선을 따라 자른다
	var y := 676.-4.-54.*up
	var edge := func(at: float) -> float: return lerpf(MAIN[1].x,MAIN[2].x,(at-MAIN[1].y)/(MAIN[2].y-MAIN[1].y))-4.
	_strip.draw_colored_polygon(PackedVector2Array([Vector2(50,y-4.),Vector2(edge.call(y-4.),y-4.),Vector2(edge.call(672.),672.),Vector2(50,672)]),Ink.INK)
	_strip.draw_colored_polygon(PackedVector2Array([Vector2(50,y),Vector2(edge.call(y),y),Vector2(edge.call(672.),672.),Vector2(50,672)]),Color("#fff6d8"))
	if up<1.:
		return
	_write(_strip,Ink.BOLD,"▶ 원하는 만화 컷 클릭 또는 숫자키 [1 / 2 / 3]",62.,y+17.,_fit(Ink.BOLD,"▶ 원하는 만화 컷 클릭 또는 숫자키 [1 / 2 / 3]",16,292.),Ink.INK)
	_write(_strip,Ink.BOLD,"고른 뒤에는 바꿀 수 없어요",80.,y+38.,14,Color("#a34a12"))

func _draw_words() -> void:
	var from := 0
	for k in _says.size():
		var n := clampi(int(_typed)-from,0,_says[k].length())
		if n>0:
			_write(_words,Ink.BOLD,_says[k].substr(0,n),0.,k*SAY_LINE+SAY_LINE*.5,SAY,Ink.INK)
		from += _says[k].length()+_pause(k)

## 직각 나레이션 박스: 머리띠(이름과 글쇠) · 나레이션 · 요약 띠
func _draw_box(i: int) -> void:
	if i>=_ids.size():
		return
	var box := _boxes[i]
	var def := IncData.get_mod(_ids[i])
	box.draw_rect(Rect2(Vector2(8,8),BOX),Ink.INK)
	box.draw_rect(Rect2(Vector2.ZERO,BOX),Ink.INK)
	var foot := BOX.y-FOOT
	box.draw_rect(Rect2(3.5,HEAD,BOX.x-7.,foot-HEAD),CREAM)
	box.draw_rect(Rect2(3.5,foot,BOX.x-7.,FOOT-3.5),Color("#fff3cd"))
	# 머리띠
	var chip := "KEY %d"%(i+1)
	var wide := _wide(Ink.BOLD,chip,14)
	box.draw_rect(Rect2(BOX.x-wide-28.,6.,wide+18.,20.),Ink.YELLOW)
	_write(box,Ink.BOLD,chip,BOX.x-wide-19.,16.,14,Ink.INK)
	var title := "%s %s · %s"%[SCENE[group].word,"①②③"[i],def.name]
	_write(box,Ink.BOLD,title,15.,16.5,_fit(Ink.BOLD,title,18,BOX.x-wide-58.),Ink.YELLOW)
	# 나레이션
	const LINE := 28.
	var y: float = (HEAD+foot)*.5-(_tales[i].size()-1)*LINE*.5
	for row: Array in _tales[i]:
		for bit: Array in row:
			if bit[1]>0 and bit[3]>0.:
				box.draw_rect(Rect2(16.+bit[2]-2.,y-12.,bit[3]+4.,24.),PAINT[bit[1]])
		for bit: Array in row:
			_write(box,Ink.MEDIUM,bit[0],16.+bit[2],y,TALE,BRUSH[bit[1]])
		y += LINE
	# 점선과 요약 띠
	for x in range(6,int(BOX.x)-10,12):
		box.draw_rect(Rect2(x,foot-1.,7.,2.),Ink.INK)
	var good := "▲ "+String(def.up)
	var bad := "▼ "+String(def.down)
	var px := 15
	while px>12 and _wide(Ink.BOLD,good,px)+_wide(Ink.BOLD,bad,px)>BOX.x-24.-12.:
		px -= 1
	_write(box,Ink.BOLD,good,12.,foot+13.5,px,GOOD)
	_write(box,Ink.BOLD,bad,BOX.x-12.-_wide(Ink.BOLD,bad,px),foot+13.5,px,BAD)

## 컷 위에 얹는 것: 가리키면 "이걸로!", 고르면 "골랐어요!" 도장
func _draw_mark(i: int) -> void:
	var mark := _marks[i]
	if _picked<0:
		if _lift[i]<.02:
			return
		var words := "이걸로!"
		var wide := _wide(Ink.BOLD,words,17)
		mark.draw_set_transform(BOXES[i]+Vector2(-9.,-23.),-.045,Vector2.ONE*lerpf(.6,1.,_lift[i]))      # 나레이션 박스의 귀퉁이. 효과 글씨를 가리지 않는다
		mark.draw_rect(Rect2(4,4,wide+26.,29.),Color(Ink.INK,_lift[i]))
		mark.draw_rect(Rect2(0,0,wide+26.,29.),Color(Ink.INK,_lift[i]))
		mark.draw_rect(Rect2(3,3,wide+20.,23.),Color(SEAL,_lift[i]))
		_write(mark,Ink.BOLD,words,13.,14.,17,Color(1,1,1,_lift[i]))
	elif _picked==i:
		var words := "골랐어요!"
		var wide := _wide(Ink.BOLD,words,38)
		var at: Vector2 = [Vector2(650,190),Vector2(612,424),Vector2(1030,420)][i]
		mark.draw_set_transform(at,-.16,Vector2.ONE*lerpf(2.4,1.,_back(_gone/.16)))
		var plate := Rect2(-wide*.5-22.,-34.,wide+44.,68.)
		mark.draw_rect(plate,Color(1,1,1,.94))
		mark.draw_rect(plate.grow(-3.),SEAL,false,5.)
		mark.draw_rect(plate.grow(-9.),SEAL,false,1.6)
		_write(mark,Ink.BOLD,words,-wide*.5,-1.,38,SEAL)
	mark.draw_set_transform(Vector2.ZERO)

static func _told(id: String) -> Array:
	var def := IncData.get_mod(id)
	var tale: String = Skill.plain(def.down)+" — "+Skill.plain(def.up)
	var ink := PackedByteArray()
	ink.resize(tale.length())
	return [tale,ink]
