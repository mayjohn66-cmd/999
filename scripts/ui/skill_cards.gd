extends Control
## 스킬 개조 카드 (v6.8). 비둘기가 1천 · 1만 · 10만 · 100만 · 1천만 · 1억 마리를 넘을 때마다 광장을 멈추고 카드 셋을 내민다.
## 카드를 누르거나 숫자 1 · 2 · 3으로 하나를 고른다 (← →와 Enter도 된다). 고르기 전에는 닫히지 않는다.
## 던지느라 연달아 누르던 손이 엉뚱한 카드를 고르지 않게, 나온 지 얼마 안 되었거나 방금까지 누르고 있었으면 듣지 않는다.
## 카드에는 셋만 적는다: 이름과 한마디, 좋아지는 것, 아쉬운 것. 시안: docs/references/skill_mod_choice_spec.png

const NAME: Font = preload("res://assets/fonts/Paperlogy-9Black.ttf")
const TEXT: Font = preload("res://assets/fonts/Pretendard-Medium.otf")
const HEAD: Font = preload("res://assets/fonts/Pretendard-Bold.otf")
const Veil = preload("res://scripts/ui/discovery_veil.gdshader")

const CARD := Vector2(346,416)
const GAP := 22.0
const TOP := 182.0
const PAD := 25.0
const INK := Color("#131a2a")
const NAVY := Color("#1e293b")
const ORANGE := Color("#ff6f0f")
const GOLD := Color("#f59e0b")
const RISE := .42                 # 카드 한 장이 솟아오르는 시간
const STEP := .09                 # 다음 장이 따라 나오는 틈
const GUARD := .9                 # 이만큼은 누르는 것을 듣지 않는다
const CALM := .4                  # 그동안 누른 것이 있으면 손이 멈춘 뒤 이만큼 더 기다린다
const LEAVE := .5                 # 고른 카드가 빛나고 물러나는 시간. 광장은 그 뒤에 다시 움직인다
const REST := 20.0                # 기회가 여럿 밀려 있어도 다음 카드는 이만큼 논 뒤에 내민다. 고른 것을 먼저 써 보게
const SETTLE := 3.0               # 이어하기로 광장에 들어온 뒤 이만큼은 둘러보게 둔다
## 묶음마다 알약의 바탕 · 테두리 · 글씨와 그림
const LOOK := {
	"throw": ["#fff1e2","#fdba74","#b8430c","icons/ico_upg_bait_charge"],
	"orbital": ["#fef3c7","#fcd34d","#a14a08","icons/ico_tool_orbital_btn"],
	"whistle": ["#e0f2fe","#7dd3fc","#04639a","ui_hud_whistle"],
	"dispenser": ["#e9f9ee","#8ce0aa","#17683c","icons/ico_auto_kiosk"],
}

signal opened
signal closed

var cards: Array[Control] = []
var veil: ColorRect
var _ids: Array[String] = []
var _t := -1.0                    # 카드가 나온 지 몇 초. 음수면 없다
var _safe := GUARD                # 이때부터 고를 수 있다
var _dim := 0.0
var _picked := -1
var _gone := 0.0                  # 고르고 나서 물러나는 중이면 남은 초
var _hot := -1                    # 마우스나 화살표가 가리키는 카드
var _lift: Array[float] = []
var _pressed := -1
var _held := false
var _look := 0.0                  # 내밀 카드가 있는지 다시 볼 때까지 남은 초
var _rest := 0.0                  # 카드를 내밀지 않고 놀게 두는 초
var _head: Control
var _snow: Array = []             # 뒤에서 떨어지는 색종이
var _boxes := {}
var _art := {}

func _ready() -> void:
	name = "SkillCards"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	veil = ColorRect.new()
	veil.name = "Veil"
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var cloth := ShaderMaterial.new()
	cloth.shader = Veil
	veil.material = cloth
	add_child(veil)
	_head = Control.new()
	_head.name = "Head"
	_head.mouse_filter = MOUSE_FILTER_IGNORE
	_head.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_head.draw.connect(_draw_head)
	add_child(_head)
	for i in IncData.MOD_CARDS:
		var card := Control.new()
		card.name = "Card%d"%(i+1)
		card.size = CARD
		card.pivot_offset = CARD*.5
		card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		card.draw.connect(_draw_card.bind(i))
		card.mouse_entered.connect(func() -> void: _point(i))
		card.mouse_exited.connect(func() -> void:
			if _hot==i:
				_point(-1))
		card.gui_input.connect(_on_card.bind(i))
		add_child(card)
		cards.append(card)
		_lift.append(0.)
	_boxes = {
		"card": _box(Color("#fffef9"),22.,Color("#dbe3ee"),4.),
		"hot": _box(Color("#fffef9"),22.,GOLD,4.),
		"halo": _box(Color(GOLD,.42),27.,Color.TRANSPARENT,0.),
		"tile": _box(Color("#eff3fa"),20.,Color.TRANSPARENT,0.),
		"pill": _box(Color.WHITE,14.,Color.WHITE,1.),
		"good": _box(Color("#ebfcf4"),12.,Color("#6fdcab"),1.),
		"bad": _box(Color("#fff1f1"),12.,Color("#f9a8a8"),1.),
		"key": _box(NAVY,12.,Color.TRANSPARENT,0.),
		"when": _box(Color("#fdc91c"),14.,Color.TRANSPARENT,0.),
		"foot": _box(Color(.055,.082,.133,.90),17.,Color("#33415599"),1.),
	}
	_boxes.card.shadow_color = Color(.02,.03,.07,.38)
	_boxes.card.shadow_size = 18
	_boxes.card.shadow_offset = Vector2(0,10)
	hide()

static func _box(fill: Color, round: float, line: Color, thick: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(int(round))
	box.corner_detail = 12
	box.border_color = line
	box.set_border_width_all(int(thick))
	return box

func _exit_tree() -> void:
	_hold(false)

## ---------------------------------------------------------------------------
## 카드에 적는 말: 좋아지는 것과 아쉬운 것. 숫자는 규칙(IncData)에서 가져온다.
## 기획표(skill_mods.csv)의 upside_ko · downside_ko와 뜻은 같고, 처음 보는 사람도 아는 말로만 적는다 (ADR-039).
## ---------------------------------------------------------------------------
static func words(id: String) -> Array[String]:
	match id:
		"mod_throw_minigun": return ["던지는 속도 %s! 누르고만 있으면 계속 던져요"%_times(IncData.MINIGUN_SPEED),"꾹 눌러 모아 던지기를 못 해요"]
		"mod_throw_megaloaf": return ["끝까지 모아 던지면 거대한 빵 한 덩어리! 비둘기 %s"%_times(IncData.MEGALOAF_BIRDS),"톡톡 던질 때는 %s 느려져요"%_part(IncData.MEGALOAF_SINGLE-1.)]
		"mod_throw_firework": return ["끝까지 모아 던지면 빵이 폭죽처럼 한 번 더 터져요! 비둘기 %s"%_times(IncData.FIREWORK_BIRDS),"모으는 시간이 %s 길어져요"%_part(IncData.FIREWORK_CHARGE-1.)]
		"mod_orbital_heavy": return ["바게트도 충격도 %s! 비둘기도 %s 와요"%[_times(IncData.HEAVY_BIRDS),_times(IncData.HEAVY_BIRDS)],"다시 부르기까지 %s 오래 걸려요"%_times(IncData.HEAVY_COOLDOWN)]
		"mod_orbital_aura": return ["바게트가 %d초 동안 꽂혀 황금빛을 뿜어요. 그동안 비둘기 · 동전 %s"%[int(IncData.AURA_SECONDS),_times(IncData.AURA)],"떨어질 때 오는 비둘기가 %s 줄어요"%_part(1.-IncData.AURA_HIT)]
		"mod_orbital_triple": return ["바게트 셋이 연달아 떨어져요! %s 더 빨리 다시 불러요"%_part(1.-IncData.TRIPLE_COOLDOWN),"한 발의 충격이 %s 작아져요"%_part(1.-IncData.TRIPLE_REACH)]
		"mod_whistle_symphony": return ["피버와 무지개가 %s 오래가요"%_times(IncData.SYMPHONY_FEVER),"다시 불기까지 %s 더 기다려요"%_part(IncData.SYMPHONY_COOLDOWN-1.)]
		"mod_whistle_snap": return ["불자마자 비둘기가 와르르! 쉬는 시간이 %s 줄어요"%_part(1.-IncData.SNAP_COOLDOWN),"피버가 없어져요"]
		"mod_whistle_coinrain": return ["피버 동안 하늘에서 황금 동전이 비처럼 쏟아져요","피버에 더 오는 비둘기가 절반으로 줄어요"]
		"mod_disp_overclock": return ["모든 살포기가 %s 빨라져요"%_times(IncData.OVERCLOCK_SPEED),"빵을 %s 먹어 치워요"%_times(IncData.OVERCLOCK_BREADS)]
		"mod_disp_eco": return ["살포기의 빵 하나에 비둘기가 %s 와요"%_times(IncData.ECO_BIRDS),"살포기가 %s 느려져요"%_part(1.-IncData.ECO_SPEED)]
		"mod_disp_idleking": return ["살포기와 일하는 동물이 모두 %s 빨라져요"%_times(IncData.IDLE_SPEED),"내가 던진 빵에는 비둘기가 %s 덜 와요"%_part(1.-IncData.IDLE_HAND)]
	return ["",""]

static func _times(v: float) -> String:
	return "%s배"%(String.num(v,1).trim_suffix(".0"))

static func _part(v: float) -> String:
	return "%d%%"%roundi(v*100.)

## ---------------------------------------------------------------------------
## 내밀기 · 고르기
## ---------------------------------------------------------------------------
## 광장을 멈추고 카드를 고르게 하는 중인지
func holding() -> bool:
	return _t>=0.

## 이제 고를 수 있는지
func ripe() -> bool:
	return _t>=_safe and _picked<0

## 남은 기회가 있으면 카드를 내밀고 광장을 멈춘다. 매 프레임 물어도 되게 가끔만 들여다본다.
func start(delta := 1.) -> bool:
	_look -= delta
	if _look>0. or _rest>0.:
		return false
	_look = .5
	if GameState.mod_chances()<1:
		return false
	_ids = GameState.offer_mods().duplicate()
	if _ids.is_empty():
		return false
	_art = {}
	for id in _ids:
		var def := IncData.get_mod(id)
		_art[id] = load("res://assets/ui/%s.png"%def.art)            # 그리는 동안 들고 있어야 한다
		_art[def.group] = load("res://assets/ui/%s.png"%LOOK[def.group][3])
	_t = 0.
	_safe = GUARD
	_picked = -1
	_pressed = -1
	_gone = 0.
	_hot = -1
	_lift.fill(0.)
	_scatter()
	_hold(true)
	show()
	_pose()
	Sfx.cue("toast_rare_fanfare",-9.)
	opened.emit()
	return true

## 저장을 새로 읽거나 타이틀로 돌아갈 때
func clear() -> void:
	_t = -1.
	_gone = 0.
	_dim = 0.
	_look = 0.
	_rest = SETTLE
	hide()
	_hold(false)

func _hold(on: bool) -> void:
	if _held!=on:
		_held = on
		GameState.paused = on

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
	_gone = LEAVE
	Sfx.cue("toast_stamp_pop",-4.)
	Sfx.cue("ui_buy_chime",-10.)
	return true

func _point(i: int) -> void:
	if _picked>=0 or i==_hot:
		return
	_hot = i
	if i>=0 and ripe():
		Sfx.cue("phone_tab_tap",-14.)

## ← → Enter
func step(way: int) -> void:
	if not _ids.is_empty():
		_point(posmod((_hot if _hot>=0 else (-1 if way>0 else 0))+way,_ids.size()))

func confirm() -> void:
	choose(_hot)

## 같은 카드 위에서 눌렀다 떼야 고른다. 던지려고 누르고 있던 손을 떼는 것으로는 고르지 않는다.
func _on_card(event: InputEvent, i: int) -> void:
	if not (event is InputEventMouseButton) or event.button_index!=MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		if ripe():
			_pressed = i
		else:
			_safe = maxf(_safe,_t+CALM)
	elif _pressed==i and Rect2(Vector2.ZERO,CARD).has_point(event.position):
		choose(i)
	if not event.pressed:
		_pressed = -1

## 카드가 떠서 광장을 멈춰 둔 동안 true
func advance(delta: float) -> bool:
	if _t<0.:
		if not GameState.paused:
			_rest = maxf(0.,_rest-delta)
		return false
	_t += delta
	if _picked>=0:
		_gone -= delta
		_dim = clampf(_gone/.22,0.,1.)
		if _gone<=0.:
			_t = -1.
			_rest = REST
			hide()
			_hold(false)
			closed.emit()
			return false
	else:
		_dim = minf(1.,_dim+delta/.18)
	for i in cards.size():
		_lift[i] = lerpf(_lift[i],1. if i==_hot else 0.,1.-exp(-delta*18.))
	_pose()
	return true

static func _back(u: float) -> float:
	var v := clampf(u,0.,1.)-1.
	return 1.+2.7*v*v*v+1.7*v*v

func _pose() -> void:
	var n := _ids.size()
	var wide := n*CARD.x+(n-1)*GAP
	for i in cards.size():
		var card := cards[i]
		card.visible = i<n
		if i>=n:
			continue
		var u := (_t-i*STEP)/RISE
		var into := _back(u)
		var home := Vector2((size.x-wide)*.5+i*(CARD.x+GAP),TOP-10.*_lift[i])
		card.position = (home+Vector2(0,(1.-into)*190.)).round() if u<1. else home
		card.rotation = (1.-minf(1.,into))*(i-(n-1)*.5)*.07
		card.scale = Vector2.ONE*(1.+.012*_lift[i]-(.02 if _pressed==i else 0.))
		card.modulate.a = smoothstep(0.,.45,u)
		if _picked>=0:
			var out := 1.-_gone/LEAVE
			if i==_picked:                      # 고른 카드는 툭 커졌다가 빛 속으로 사라진다
				card.scale = Vector2.ONE*(1.+.07*sin(minf(1.,out/.45)*PI)+.10*smoothstep(.55,1.,out))
				card.modulate.a = 1.-smoothstep(.62,1.,out)
			else:
				card.position.y += 150.*out*out
				card.modulate.a = 1.-smoothstep(0.,.5,out)
		card.queue_redraw()
	_head.queue_redraw()
	var cloth := veil.material as ShaderMaterial
	cloth.set_shader_parameter("amount",_dim)
	cloth.set_shader_parameter("rare",0.)
	cloth.set_shader_parameter("dark",.70)
	cloth.set_shader_parameter("spin",0.)
	cloth.set_shader_parameter("area",size)

## 뒤에서 떨어지는 색종이. 광장이 멈춰 있어도 축하하는 자리라는 것이 보인다.
func _scatter() -> void:
	_snow.clear()
	var tones := ["#ff8a3d","#ffd23f","#4cc38a","#4aa3ff","#f26aa0","#ffffff"]
	for i in 54:
		_snow.append([Vector2(randf(),randf()*1.2-1.1),randf_range(60.,150.),randf_range(0.,TAU),randf_range(-4.,4.),Vector2(randf_range(5.,9.),randf_range(8.,14.)),Color(tones[i%tones.size()])])

# ---------------------------------------------------------------------------
# 그리기
# ---------------------------------------------------------------------------
static func _wide(font: Font, text: String, px: int) -> float:
	return font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

static func _fit(font: Font, text: String, px: int, wide: float) -> int:
	while px>10 and _wide(font,text,px)>wide:
		px -= 1
	return px

## x에서 시작해 y가 글씨 가운데에 오게 쓴다.
static func _write(on: Control, font: Font, text: String, x: float, y: float, px: int, color: Color) -> void:
	on.draw_string(font,Vector2(x,y+(font.get_ascent(px)-font.get_descent(px))*.5),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

static func _middle(on: Control, font: Font, text: String, x: float, y: float, px: int, color: Color) -> void:
	_write(on,font,text,x-_wide(font,text,px)*.5,y,px,color)

## 칸 너비에 맞춰 낱말 단위로 줄을 나눈다. 마지막 줄에 낱말 하나만 남지 않게, 줄 수가 같은 한 칸을 좁혀 고르게 나눈다.
static func lines(font: Font, text: String, px: int, wide: float) -> Array[String]:
	var out := _wrap(font,text,px,wide)
	while out.size()>1 and wide>60.:
		wide -= 8.
		var tight := _wrap(font,text,px,wide)
		if tight.size()>out.size():
			break
		out = tight
	return out

static func _wrap(font: Font, text: String, px: int, wide: float) -> Array[String]:
	var out: Array[String] = []
	var line := ""
	for word in text.split(" "):
		var next := word if line=="" else line+" "+word
		if line!="" and _wide(font,next,px)>wide:
			out.append(line)
			line = word
		else:
			line = next
	out.append(line)
	return out

func _draw_head() -> void:
	var show := smoothstep(.02,.24,_t)*(1. if _picked<0 else clampf(_gone/LEAVE*2.-1.,0.,1.))
	if show<=0.:
		return
	for bit: Array in _snow:
		var at := Vector2(bit[0].x*size.x+sin(_t*1.7+bit[2])*16.,bit[0].y*size.y+bit[1]*_t)
		if at.y>-20. and at.y<size.y+20.:
			_head.draw_set_transform(at,bit[2]+bit[3]*_t,Vector2(1.,.35+.65*absf(cos(_t*3.+bit[2]))))
			_head.draw_rect(Rect2(-bit[4]*.5,bit[4]),Color(bit[5],.72*show))
	_head.draw_set_transform(Vector2(0,(1.-show)*-14.))
	var mid := size.x*.5
	var when := title()
	var wide := _wide(HEAD,when,16)+24.
	_boxes.when.bg_color = Color("#fdc91c",show)
	_head.draw_style_box(_boxes.when,Rect2(mid-wide*.5-16.,64.,wide+32.,29.))
	_star(_head,Vector2(mid-wide*.5+7.,78.),8.5,Color("#4a3206",show))
	_write(_head,HEAD,when,mid-wide*.5+23.,78.5,16,Color("#4a3206",show))
	_middle(_head,NAME,"스킬 개조 카드를 한 장 고르세요!",mid,124.,33,Color(0,0,0,.42*show))
	_middle(_head,NAME,"스킬 개조 카드를 한 장 고르세요!",mid,121.,33,Color(1,1,1,show))
	_middle(_head,HEAD,"좋은 점과 아쉬운 점을 보고 골라요. 한 번 고르면 바꿀 수 없어요",mid,153.,16,Color("#efe8dc",show))
	var foot := "숫자 1 · 2 · 3 또는 클릭   ·   고른 카드는 휴대폰 “내 스펙”에서 다시 볼 수 있어요"
	var low := _wide(HEAD,foot,15)+44.
	_boxes.foot.bg_color.a = .90*show
	_boxes.foot.border_color.a = .6*show
	_head.draw_style_box(_boxes.foot,Rect2(mid-low*.5,TOP+CARD.y+22.,low,35.))
	_middle(_head,HEAD,foot,mid,TOP+CARD.y+40.,15,Color("#e8edf5",show))
	_head.draw_set_transform(Vector2.ZERO)

## 왜 지금 카드가 나왔는지. 고를 것이 없어 미뤄 두었던 카드면 방금 지난 마릿수가 아니다.
func title() -> String:
	var turn := GameState.mods.size()-(1 if _picked>=0 else 0)
	var passed := IncData.MOD_MARKS.filter(func(at: int) -> bool: return GameState.pigeons>=at).size()
	return "비둘기 %s 돌파!"%IncData.fmt_birds(IncData.MOD_MARKS[turn]) if passed==turn+1 else "아직 고르지 않은 카드가 있어요!"

static func _star(on: Control, at: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at+Vector2.from_angle(TAU*i/10.-PI*.5)*(r if i%2==0 else r*.45))
	on.draw_colored_polygon(points,color)

func _draw_card(i: int) -> void:
	if i>=_ids.size():
		return
	draw_mod(cards[i],_ids[i],i)

func draw_mod(card: Control, id: String, i: int) -> void:
	var def := IncData.get_mod(id)
	var hot := _lift[i]
	var mid := CARD.x*.5
	if hot>.02:
		_boxes.halo.bg_color.a = .42*hot
		card.draw_style_box(_boxes.halo,Rect2(Vector2.ZERO,CARD).grow(6.*hot))
	card.draw_style_box(_boxes.hot if hot>.5 else _boxes.card,Rect2(Vector2.ZERO,CARD))
	if hot>.5:
		card.draw_style_box(_boxes.hot,Rect2(Vector2.ZERO,CARD))
	# 어느 스킬을 바꾸는지
	var look: Array = LOOK[def.group]
	var tag: String = def.group_name
	var wide := _wide(HEAD,tag,14)+23.
	_boxes.pill.bg_color = Color(look[0])
	_boxes.pill.border_color = Color(look[1])
	card.draw_style_box(_boxes.pill,Rect2(mid-wide*.5-13.,24.,wide+26.,27.))
	card.draw_texture_rect(_art[def.group],Rect2(mid-wide*.5-3.,28.,19.,19.),false)
	_write(card,HEAD,tag,mid-wide*.5+22.,37.5,14,Color(look[2]))
	# 그림
	var tile := Rect2(mid-54.,63.,108.,108.)
	card.draw_style_box(_boxes.tile,tile)
	var side := 88.*(1.+.07*hot)
	var spot := tile.get_center()+Vector2(0,sin(_t*3.4)*2.*hot)
	card.draw_texture_rect(_art[id],Rect2(spot-Vector2.ONE*side*.5+Vector2(0,5),Vector2.ONE*side),false,Color(.10,.13,.24,.16))
	card.draw_texture_rect(_art[id],Rect2(spot-Vector2.ONE*side*.5,Vector2.ONE*side),false)
	# 이름과 한마디
	var room := CARD.x-PAD*2.
	_middle(card,NAME,def.name,mid,197.,_fit(NAME,def.name,25,room),INK)
	var quip := "“%s”"%def.quip
	_middle(card,TEXT,quip,mid,223.,_fit(TEXT,quip,14,room),Color("#64748b"))
	# 좋아지는 것과 아쉬운 것
	var told := words(id)
	var y := 240.
	y = _tell(card,_boxes.good,told[0],y,true)+7.
	y = _tell(card,_boxes.bad,told[1],y,false)
	# 고르기
	var pick := Rect2(PAD,CARD.y-24.-41.,room,41.)
	_boxes.key.bg_color = NAVY.lerp(ORANGE,smoothstep(.2,.8,hot))
	card.draw_style_box(_boxes.key,pick)
	var on := "골랐어요!" if _picked==i else "이 카드 고르기 (%d)"%(i+1)
	_middle(card,HEAD,on,pick.get_center().x,pick.get_center().y,16,Color.WHITE if _t>=_safe or _picked>=0 else Color(1,1,1,.55))

## 세모와 글이 든 칸. 다음 칸이 시작할 y를 돌려준다.
func _tell(card: Control, box: StyleBoxFlat, text: String, y: float, up: bool) -> float:
	var room := CARD.x-PAD*2.
	var rows := lines(HEAD,text,15,room-46.)
	var tall := 15.+rows.size()*19.5
	card.draw_style_box(box,Rect2(PAD,y,room,tall))
	var ink := Color("#0b6b45") if up else Color("#a51d1d")
	var at := Vector2(PAD+18.,y+7.5+9.75)
	var way := 1. if up else -1.
	var tri := PackedVector2Array([at+Vector2(0,-5.*way),at+Vector2(6.,4.5*way),at+Vector2(-6.,4.5*way),at+Vector2(0,-5.*way)])
	card.draw_polyline(tri,ink,1.6,true)
	card.draw_colored_polygon(tri.slice(0,3),ink)
	for k in rows.size():
		_write(card,HEAD,rows[k],PAD+33.,y+7.5+19.5*k+9.75,15,ink)
	return y+tall
