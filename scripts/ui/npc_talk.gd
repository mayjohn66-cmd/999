extends Control
## 이웃이 불쑥 끼어들어 스킬 개조를 권하는 화면 (v6.9). 스킬을 배우거나 써 본 바로 뒤에 광장을 멈추고, 만화 칸에서 이웃의 얼굴이 튀어나온다.
## 이웃이 한마디 하면 오른쪽에 셋이 나온다. 줄을 누르거나 숫자 1 · 2 · 3으로 하나를 고른다 (↑ ↓와 Enter도 된다). 고르기 전에는 닫히지 않는다.
## 던지느라 연달아 누르던 손이 엉뚱한 것을 고르지 않게, 나온 지 얼마 안 되었거나 방금까지 누르고 있었으면 듣지 않는다.
## 한 줄에는 셋만 적는다: 이름, 좋아지는 것, 아쉬운 것. 시안: docs/references/dialogue_ui_final_spec.png

const Ink = preload("res://scripts/ui/ink_ui.gd")
const Skill = preload("res://scripts/ui/skill_words.gd")
const CutIn = preload("res://scripts/ui/npc_cutin.gdshader")
const Sticker = preload("res://scripts/ui/npc_sticker.gdshader")
const BAR: Texture2D = preload("res://assets/ui/ui_dlg_bar_paper.png")

const BAR_SIZE := Vector2(1162,222)
const CORE := Rect2(9,9,1144,204)  # 대화창 그림에서 종이가 차지하는 자리 (그림자는 빼고)
const FACE := 540.0                # 초상화의 크기
const FACE_X := 250.0              # 얼굴의 가운데
const ROW := Vector2(748,104)
const ROW_AT := Vector2(498,130)
const GAP := 12.0
const EDGE := 440.0                # 만화 칸의 오른쪽 끝

const SPEAK := 42.0                # 1초에 나오는 글자 수
const BREATH := 7                  # 줄과 줄 사이에 쉬는 만큼 (글자 수)
const RISE := .30                  # 줄 하나가 밀려 들어오는 시간
const STEP := .07                  # 다음 줄이 따라 나오는 틈
const GUARD := .9                  # 이만큼은 누르는 것을 듣지 않는다
const CALM := .4                   # 그동안 누른 것이 있으면 손이 멈춘 뒤 이만큼 더 기다린다
const STAY := 1.1                  # 고른 뒤의 한마디를 읽는 시간
const LEAVE := .24                 # 물러나는 시간. 광장은 그 뒤에 다시 움직인다
const REST := 20.0                 # 찾아올 이웃이 여럿이어도 다음 이웃은 이만큼 논 뒤에 온다. 고른 것을 먼저 써 보게
const SETTLE := 3.0                # 이어하기로 광장에 들어온 뒤 이만큼은 둘러보게 둔다

## 스킬을 배우거나 써 본 뒤 이웃이 끼어들기까지의 초. 폰을 보는 동안은 흐르지 않는다.
##   던지기: 모아 던지기를 처음 써 본 뒤 (톡톡 던지기만 하면 세 번 던진 뒤). "빵을 그렇게 던질 거면"
##   휘파람: 열 번째 휘파람을 분 뒤    살포기: 첫 살포기가 광장에 세워지는 것을 본 뒤    필살기: 처음 쏘기 전. "이왕 쏠 거면"
const CUE := {"throw":1.8,"whistle":1.2,"dispenser":2.6,"orbital":1.2}
const TRIES := 3
## 이웃마다 만화 칸 · 이름표의 색, 소속, 명함 (ADR-034)
const CAST := {
	"baker": {"tone":Color("#f27e34"),"from":"모이동 골목빵집","card":"ui_bizcard_baker"},
	"police": {"tone":Color("#3b82f6"),"from":"구포지구대","card":"ui_bizcard_police"},
	"rider": {"tone":Color("#ffc220"),"from":"구구르트 구포지점 · 안전운전","card":"ui_bizcard_rider"},
}
## 묶음마다 [첫 줄의 얼굴, 둘째 줄의 얼굴]
const FACES := {
	"throw": ["npc_baker_neutral","npc_baker_smug"],
	"whistle": ["npc_police_surprised","npc_police_smug"],
	"dispenser": ["npc_rider_wink","npc_rider_goggles_wink"],
	"orbital": ["npc_baker_surprised","npc_baker_smug"],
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
const GOOD := Color("#46e3a4")
const BAD := Color("#ff8f86")
const GOOD_HOT := Color("#07603b")
const BAD_HOT := Color("#a31a12")

signal opened
signal closed

var rows: Array[Control] = []
var veil: ColorRect
var group := ""                   # 지금 권하는 묶음
var _face: TextureRect
var _card: TextureRect
var _bar: Control
var _tag: Control
var _head: Control
var _who := {}
var _name := ""
var _ids: Array[String] = []
var _says: Array[String] = []     # 지금 하는 말 (한두 줄)
var _faces: Array = []            # 줄마다 짓는 얼굴
var _line := -1                   # 지금 말하는 줄
var _typed := 0.0                 # 나온 글자 수
var _t := -1.0                    # 끼어든 지 몇 초. 음수면 아무도 없다
var _out := -1.0                  # 셋이 나오기 시작한 때. 음수면 아직 말하는 중이다
var _safe := GUARD                # 이때부터 고를 수 있다
var _picked := -1
var _gone := 0.0                  # 고르고 나서 지난 초
var _stay := 0.0                  # 고른 뒤의 한마디를 읽게 두는 초
var _leave := 0.0                 # 물러나는 중이면 0 → 1
var _hop := 0.0                   # 말을 꺼낼 때 톡 튀어 오른다
var _hot := -1                    # 마우스나 화살표가 가리키는 줄
var _lift: Array[float] = [0.,0.,0.]
var _pressed := -1
var _held := false
var _landed := false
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
	veil.name = "CutIn"
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var cloth := ShaderMaterial.new()
	cloth.shader = CutIn
	veil.material = cloth
	add_child(veil)
	_card = TextureRect.new()
	_card.name = "Card"
	_card.mouse_filter = MOUSE_FILTER_IGNORE
	_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card.size = Vector2(278,186)
	_card.rotation_degrees = -9.
	add_child(_card)
	_face = TextureRect.new()
	_face.name = "Face"
	_face.mouse_filter = MOUSE_FILTER_IGNORE
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face.size = Vector2.ONE*FACE
	_face.pivot_offset = Vector2(FACE*.5,FACE)
	var paper := ShaderMaterial.new()
	paper.shader = Sticker
	_face.material = paper
	add_child(_face)
	_bar = _sheet("Bar",_draw_bar)
	_bar.size = BAR_SIZE
	_tag = _sheet("Name",_draw_tag)
	_head = _sheet("Head",_draw_head)
	for i in 3:
		var row := _sheet("Row%d"%(i+1),_draw_row.bind(i))
		row.size = ROW
		row.pivot_offset = ROW*.5
		row.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		rows.append(row)
	_paper = {"normal":_choice(Ink.CHOICE_NORMAL),"hot":_choice(Ink.CHOICE_HOVER),"down":_choice(Ink.CHOICE_PRESSED),
		"tile":_flat(Color("#f6eeda"),7,3),"key":_flat(Color("#2e3546"),5,2),"key_hot":_flat(Ink.INK,5,2),"from":_flat(Color("#f6eeda"),4,2),
		"pill":_flat(Color.WHITE,15,0),"stamp":_flat(Color.TRANSPARENT,8,4)}
	_paper.stamp.border_color = Color("#d23a17")
	_paper.stamp.draw_center = false
	hide()

func _sheet(what: String, paint: Callable) -> Control:
	var c := Control.new()
	c.name = what
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(paint)
	add_child(c)
	return c

## 선택지 그림을 큰 줄에 맞춰 늘린다. 왼쪽 위의 테이프와 모서리는 늘어나지 않게 넉넉히 남긴다.
static func _choice(art: Texture2D) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = art
	box.texture_margin_left = 46
	box.texture_margin_right = 28
	box.texture_margin_top = 26
	box.texture_margin_bottom = 22
	return box

static func _flat(fill: Color, round: int, line: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(round)
	box.border_color = Ink.INK
	box.set_border_width_all(line)
	return box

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
	var list := IncData.mods_in(what)
	for def in list:
		out.append(def.art)
		var face := "face/"+String(REPLY[def.id][0])
		if not face in out:
			out.append(face)
	for face: String in FACES[what]:
		if not "face/"+face in out:
			out.append("face/"+face)
	out.append(Skill.LOOK[what][3])
	out.append(CAST[list[0].npc].card)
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
	for def in list:
		_ids.append(def.id)
	_who = CAST[list[0].npc]
	_name = list[0].npc_name
	_card.texture = _picture(_who.card)
	_paper.ribbon = Ink.sheet(_who.tone,0,4,3)
	_t = 0.
	_out = -1.
	_safe = GUARD
	_picked = -1
	_pressed = -1
	_gone = 0.
	_leave = 0.
	_hot = -1
	_landed = false
	_lift.fill(0.)
	_say(spoken(list[0].says),FACES[what],-14.)          # 얼굴이 다 튀어나온 다음부터 말한다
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
	_art.clear()

func _hold(on: bool) -> void:
	if _held!=on:
		_held = on
		GameState.paused = on

## 이웃의 말을 한두 줄로 나눈다. 문장이 끝나는 자리에서만 나누고, 두 줄의 길이가 가장 비슷한 자리를 고른다.
static func spoken(text: String) -> Array[String]:
	var parts: Array[String] = []
	var from := 0
	for i in text.length()-1:
		if text[i+1]==" " and text[i] in "!?…":
			parts.append(text.substr(from,i+1-from))
			from = i+2
	parts.append(text.substr(from))
	var best: Array[String] = [text]
	var least := INF
	for k in range(1,parts.size()):
		var pair: Array[String] = [" ".join(parts.slice(0,k))," ".join(parts.slice(k))]
		var wide := maxi(pair[0].length(),pair[1].length())
		if wide<least:
			least = wide
			best = pair
	return best

func _say(words: Array[String], faces: Array, from := 0.) -> void:
	_says.clear()
	for line in words:
		_says.append("\"%s\""%line)
	_faces = faces
	_typed = from
	_line = -1
	_speak(0.)

## 말이 끝나는 글자
func _end() -> int:
	var n := 0
	for line in _says:
		n += line.length()
	return n+BREATH*(_says.size()-1)

func _speak(delta: float) -> void:
	var end := _end()
	if _typed>=end and _line==_says.size()-1:
		return
	_typed = minf(end,_typed+delta*SPEAK)
	var from := 0
	for k in _says.size():
		if k>_line and _typed>=from or _line<0:          # 새 줄을 꺼낼 때마다 얼굴이 바뀌고 톡 튀어 오른다
			_line = k
			_face.texture = _picture("face/"+String(_faces[mini(k,_faces.size()-1)]))
			_hop = 1.
		from += _says[k].length()+BREATH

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
	var reply: Array = REPLY[_ids[i]]
	var words: Array[String] = [String(reply[1])]
	_say(words,[reply[0]],-6.)
	Sfx.cue("toast_stamp_pop",-4.)
	Sfx.cue("ui_buy_chime",-10.)
	return true

func _point(i: int) -> void:
	if _picked>=0 or i==_hot:
		return
	_hot = i
	if i>=0 and ripe():
		Sfx.cue("phone_tab_tap",-14.)

## ↑ ↓
func step(way: int) -> void:
	if _out>=0. and not _ids.is_empty():
		_point(posmod((_hot if _hot>=0 else (-1 if way>0 else 0))+way,_ids.size()))

## Enter · Space: 말하는 중이면 끝까지 보여 주고, 가리키는 줄이 있으면 고른다.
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

func _spot(i: int) -> Vector2:
	return ROW_AT+Vector2(0,i*(ROW.y+GAP))

## 이 자리에 있는 줄. 없으면 −1
func row_at(at: Vector2) -> int:
	for i in _ids.size():
		if Rect2(_spot(i),ROW).has_point(at):
			return i
	return -1

## 같은 줄 위에서 눌렀다 떼야 고른다. 던지려고 누르고 있던 손을 떼는 것으로는 고르지 않는다.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _out>=0. and _picked<0:
			_point(row_at(event.position))
		return
	if not (event is InputEventMouseButton) or event.button_index!=MOUSE_BUTTON_LEFT:
		return
	accept_event()
	var i := row_at(event.position)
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
	if not _landed and _t>.24:
		_landed = true
		Sfx.cue("toast_stamp_pop",-11.)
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
				_art.clear()
				closed.emit()
				return false
	elif said and _out<0.:
		_out = _t+.10
		_safe = maxf(_safe,_out+RISE+STEP*(_ids.size()-1))
	for i in rows.size():
		_lift[i] = lerpf(_lift[i],1. if i==_hot else 0.,1.-exp(-delta*20.))
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if _hot>=0 and ripe() else CURSOR_ARROW
	_pose()
	return true

static func _back(u: float) -> float:
	var v := clampf(u,0.,1.)-1.
	return 1.+2.7*v*v*v+1.7*v*v

func _pose() -> void:
	var out := _leave*_leave
	var bar_y := size.y-BAR_SIZE.y-6.
	var cloth := veil.material as ShaderMaterial
	cloth.set_shader_parameter("tone",_who.tone)
	cloth.set_shader_parameter("amount",smoothstep(0.,.16,_t)*(1.-out))
	cloth.set_shader_parameter("slash",_back(_t/.30)-1.25*out)
	cloth.set_shader_parameter("rush",maxf(1.-smoothstep(.05,.42,_t),sin(PI*_leave)*.5))
	cloth.set_shader_parameter("beat",floorf(_t*14.) if _t<.5 else 7.+floorf((_t-.5)*3.))
	cloth.set_shader_parameter("edge",EDGE)
	cloth.set_shader_parameter("area",size)
	var hop := sin(PI*(1.-_hop))*10. if _hop>0. else 0.
	var puff := 1.+.035*sin(PI*(1.-_hop)) if _hop>0. else 1.
	_face.position = Vector2(FACE_X-FACE*.5-(1.-_back((_t-.07)/.34))*560.-640.*out,bar_y+118.-FACE-hop)
	_face.rotation = -(1.-minf(1.,_back((_t-.07)/.34)))*.12
	_face.scale = Vector2(puff,puff*(1.+.004*sin(_t*2.3)))
	_bar.position = Vector2(roundf((size.x-BAR_SIZE.x)*.5),bar_y+(1.-_back((_t-.10)/.30))*250.+260.*out)
	_card.position = _bar.position+Vector2(-26.,-90.+(1.-_back((_t-.40)/.24))*120.)
	_card.visible = _t>.40
	var pop := _back((_t-.30)/.18)
	_tag.position = _bar.position+Vector2(39.,6.)
	_tag.scale = Vector2.ONE*maxf(.01,pop)
	_tag.visible = _t>.30
	_head.position = Vector2(ROW_AT.x+4.,76.)
	_head.modulate.a = 0. if _out<0. else smoothstep(0.,.2,_t-_out)*(1. if _picked<0 else clampf(1.-_gone/.2,0.,1.))
	for i in rows.size():
		var row := rows[i]
		var u := (_t-_out-i*STEP)/RISE
		row.visible = _out>=0. and u>0. and i<_ids.size()
		if not row.visible:
			continue
		row.position = _spot(i)+Vector2((1.-_back(u))*460.-5.*_lift[i],0.)
		row.modulate.a = smoothstep(0.,.35,u)
		row.scale = Vector2.ONE
		if _picked==i:
			row.scale = Vector2.ONE*(1.+.035*sin(PI*minf(1.,_gone/.22)))
			row.position.x += 860.*out
		elif _picked>=0:
			var v := minf(1.,_gone/.26)
			row.position.x += 520.*v*v
			row.modulate.a = 1.-v
		row.queue_redraw()
	for part: Control in [_bar,_tag,_head]:
		part.queue_redraw()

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

## 말의 글씨 크기: 가장 긴 줄이 대화창에 들어가게
func _body_px() -> int:
	var px := 28
	for line in _says:
		px = mini(px,_fit(Ink.MEDIUM,line,28,CORE.size.x-96.))
	return px

func _draw_bar() -> void:
	if _who.is_empty():
		return
	_bar.draw_texture(BAR,Vector2.ZERO)
	_bar.draw_rect(Rect2(CORE.position+Vector2(4,4),Vector2(CORE.size.x-8.,4)),_who.tone)
	var px := _body_px()
	var from := 0
	for k in _says.size():
		var n := clampi(int(_typed)-from,0,_says[k].length())
		if n>0:
			_write(_bar,Ink.MEDIUM,_says[k].substr(0,n),CORE.position.x+44.,CORE.position.y+78.+k*46.,px,Ink.OFFWHITE)
		from += _says[k].length()+BREATH
	# 어떻게 고르는지
	var show := _head.modulate.a
	if show>0. and _picked<0:
		var words := "누르거나 클릭해서 고르세요"
		var x := CORE.end.x-40.-_wide(Ink.BOLD,words,15)
		var y := CORE.end.y-36.
		_write(_bar,Ink.BOLD,words,x,y,15,Color(Ink.OFFWHITE,.82*show))
		for i in range(3,0,-1):
			x -= Ink.key_wide(str(i))+9.
			Ink.key(_bar,Vector2(x,y-12.),str(i),show)

func _draw_tag() -> void:
	if _who.is_empty():
		return
	var wide := _wide(Ink.BOLD,_name,25)
	_tag.draw_style_box(_paper.ribbon,Rect2(0,-22,wide+38.,44))
	_write(_tag,Ink.BOLD,_name,19.,-1.,25,Ink.INK if _who.tone.get_luminance()>.62 else Color.WHITE)
	var from := _wide(Ink.BOLD,_who.from,15)
	_tag.draw_rect(Rect2(wide+38.+14.,-10.,from+22.,27.),Ink.INK)
	_tag.draw_style_box(_paper.from,Rect2(wide+38.+12.,-12.,from+22.,27.))
	_write(_tag,Ink.BOLD,_who.from,wide+38.+23.,1.,15,Color("#2a2520"))

func _draw_head() -> void:
	if _ids.is_empty():
		return
	var def := IncData.get_mod(_ids[0])
	var look: Array = Skill.LOOK[group]
	var wide := _wide(Ink.BOLD,def.group_name,17)
	_paper.pill.bg_color = Color(look[0])
	_head.draw_style_box(_paper.pill,Rect2(0,0,wide+54.,32.))
	_head.draw_texture_rect(_art[look[3]],Rect2(12,5,22,22),false)
	_write(_head,Ink.BOLD,def.group_name,40.,16.,17,Color(look[2]))
	_write(_head,Ink.BOLD,"하나만 고를 수 있어요. 고른 뒤에는 바꿀 수 없어요",wide+70.,16.5,17,Ink.OFFWHITE)

func _draw_row(i: int) -> void:
	if i>=_ids.size():
		return
	var row := rows[i]
	var id := _ids[i]
	var hot := _picked==i or _hot==i
	var down := _pressed==i and _picked<0
	row.draw_style_box(_paper.down if down else _paper.hot if hot else _paper.normal,Rect2(-10.,-8.,ROW.x+21.,ROW.y+16.))
	var off := Vector2(5,5) if down else Vector2(0,-4) if hot else Vector2.ZERO      # 종이가 들리거나 눌린 만큼 글도 따라간다
	var mid := ROW.y*.5+off.y
	# 숫자 글쇠
	row.draw_style_box(_paper.key_hot if hot else _paper.key,Rect2(20.+off.x,mid-17.,34,34))
	_write(row,Ink.BOLD,str(i+1),37.+off.x-_wide(Ink.BOLD,str(i+1),19)*.5,mid-1.,19,Ink.YELLOW if hot else Ink.OFFWHITE)
	# 그림
	var tile := Rect2(70.+off.x,mid-39.,78,78)
	row.draw_style_box(_paper.tile,tile)
	var side := 62.*(1.+.08*_lift[i])
	var art: Texture2D = _art[IncData.get_mod(id).art]
	row.draw_texture_rect(art,Rect2(tile.get_center()-Vector2.ONE*side*.5+Vector2(0,sin(_t*4.)*1.5*_lift[i]),Vector2.ONE*side),false)
	# 이름과 두 가지
	var x := 168.+off.x
	_write(row,Ink.BOLD,IncData.get_mod(id).name,x,mid-28.,25,Ink.INK if hot else Ink.OFFWHITE)
	var told := Skill.both(id)
	_tell(row,told[0],x,mid+5.,true,GOOD_HOT if hot else GOOD)
	_tell(row,told[1],x,mid+31.,false,BAD_HOT if hot else BAD)
	if _picked==i:
		var stamp := lerpf(1.9,1.,_back(_gone/.16))
		row.draw_set_transform(Vector2(ROW.x-82.,17.),-.10,Vector2.ONE*stamp)        # 글이 긴 줄도 가리지 않게 이름 줄 높이에 찍는다
		var wide := _wide(Ink.BOLD,"골랐어요!",21)
		row.draw_style_box(_paper.stamp,Rect2(-wide*.5-12.,-20.,wide+24.,40.))
		_write(row,Ink.BOLD,"골랐어요!",-wide*.5,-1.,21,_paper.stamp.border_color)
		row.draw_set_transform(Vector2.ZERO)

## 세모와 글 한 줄
func _tell(row: Control, text: String, x: float, y: float, up: bool, ink: Color) -> void:
	var way := 1. if up else -1.
	row.draw_colored_polygon(PackedVector2Array([Vector2(x+7.,y-5.5*way),Vector2(x+14.,y+5.*way),Vector2(x,y+5.*way)]),ink)
	_write(row,Ink.BOLD,text,x+22.,y,_fit(Ink.BOLD,text,17,ROW.x-x-22.-18.),ink)
