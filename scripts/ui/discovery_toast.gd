extends Control
## 새 동물 발견 (v7.1 · 사선 만화 배너). 처음 온 동물이나 비둘기가 화면을 가로지르는 배너를 뚫고 튀어나온다. 그동안 광장은 멈춘다.
## 잘못 눌러 놓치지 않게 0.5초 동안은 닫히지 않는다. 그 뒤로 클릭 · Space · Enter로 닫고, 가만히 두면 3초 뒤에 저절로 닫힌다.
## 여럿이 한꺼번에 와도 한 장씩 이어서 나온다. 글은 이름과 한마디뿐이다. 하는 일은 도감에 있고, Tab을 누르면 그 동물의 도감이 열린다.
## 시안: docs/references/discovery_toast_spec.png · 틀 그림: ui_discovery_toast_frame.png (보통) · ui_discovery_toast_rare_frame.png (희귀)

const Ink = preload("res://scripts/ui/ink_ui.gd")
const Comic = preload("res://scripts/ui/comic.gd")
const Studio = preload("res://scripts/ui/photo_studio.gd")
const Cast = preload("res://scripts/companion_cast.gd")
const Veil = preload("res://scripts/ui/discovery_veil.gdshader")
const FRAME: Texture2D = preload("res://assets/ui/ui_discovery_toast_frame.png")
const RARE: Texture2D = preload("res://assets/ui/ui_discovery_toast_rare_frame.png")

const BAND := Rect2(13,117,1254,485)             # 배너 그림이 놓이는 자리 (1280 × 720 화면)
const ANIMAL := Vector2(350,372)                 # 동물의 한가운데
const TALL := 318.0                              # 동물이 차지하는 한 변. 배너보다 커서 위로 튀어나온다
const BURST := Vector2(346,392)
const NEW_AT := Vector2(176,222)                 # NEW! 도장의 가운데
const NEW_WIDE := 216.0
const NAME_BOX := Rect2(524,292,0,58)            # 이름표. 너비는 이름에 맞춘다
const QUIP_BOX := Rect2(528,366,0,60)            # 한마디. 너비는 글에 맞춘다
const QUIP_WIDE := 566.0                         # 한마디가 쓸 수 있는 너비
const HINT_BOX := Rect2(892,514,300,34)
const PX := {"name":38,"chip":18,"quip":25,"hint":16}
const SHARP := Vector2i(560,560)                 # 동물을 그리는 무대의 크기
## 동물 뒤에서 터지는 별 (시안의 모양. 반너비가 1)
const SPIKES := [Vector2(-1.,-.17),Vector2(-.49,-.25),Vector2(-.57,-.65),Vector2(-.20,-.43),Vector2(.02,-.64),Vector2(.32,-.51),Vector2(.65,-.62),Vector2(.50,-.225),Vector2(1.,-.10),
	Vector2(.61,.144),Vector2(.86,.60),Vector2(.38,.48),Vector2(.25,.80),Vector2(-.02,.56),Vector2(-.40,.80),Vector2(-.41,.42),Vector2(-.95,.55),Vector2(-.585,.153)]
const YELLOW := Color("#ffe14a")

const SLIDE := .22                # 배너가 왼쪽에서 밀고 들어온다
const LEAP := .12                 # 동물이 튀어나오기 시작한다
const LEAP_FOR := .26
const WORDS := .20                # 이름표와 한마디가 차례로 들어온다
const STAMP := .36                # NEW! 도장이 쾅 찍힌다
const GUARD := .5
const STAY := 3.0
const LEAVE := .16

var row := {}                     # 지금 떠 있는 손님 {id, name, quip, chip, rare, photo}
var card: Control
var veil: ColorRect
var booth: SubViewport            # 동물이 서 있는 작은 무대. 아직 모델을 읽는 중이면 그림(photo)으로 대신한다
var _animal: Node3D
var _near := 0                    # 카메라를 당겨 모델을 무대에 꽉 채웠으면 2
var _queue: Array[Dictionary] = []
var _t := -1.0                    # 배너가 나온 지 몇 초. 음수면 없다
var _gone := 0.0                  # 물러나는 중이면 남은 초. 광장은 이미 다시 움직인다
var _dim := 0.0
var _held := false                # 광장을 이 배너가 멈춰 두었다

func _ready() -> void:
	name = "DiscoveryToast"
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
	card = Control.new()
	card.name = "Card"
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	card.size = Comic.SCREEN
	card.draw.connect(_draw_card)
	add_child(card)
	hide()

func _exit_tree() -> void:
	_hold(false)

## 처음 온 동료(companions)나 처음 온 종류의 비둘기(tiers)를 줄에 세운다.
func add(id: String) -> void:
	for tier in IncData.tiers():
		if tier.id==id:
			_queue.append({"id":id,"name":tier.name,"quip":tier.quip,"rare":tier.rare,"chip":"★ 희귀 비둘기" if tier.rare else "새 비둘기 발견"})
			return
	var def := IncData.get_companion(id)
	_queue.append({"id":id,"name":def.name,"quip":def.quip,"rare":def.rare,"chip":"★ 희귀 동료" if def.rare else "새 동료 합류"})

func waiting() -> int:
	return _queue.size()

## 광장을 멈추고 손님을 소개하는 중인지
func holding() -> bool:
	return _t>=0.

## 이제 닫아도 되는지
func ripe() -> bool:
	return _t>=GUARD

## 다음 배너를 꺼내고 광장을 멈춘다. 기다리는 것이 없으면 false.
func start() -> bool:
	if _queue.is_empty():
		return false
	row = _queue.pop_front()
	row.photo = ModelPhoto.creature(row.id)
	_t = 0.
	_gone = 0.
	_set_stage()
	_hold(true)
	show()
	_pose()
	Sfx.cue("stinger_whoosh",-10.,1.15)
	if row.rare:
		Sfx.cue("toast_rare_fanfare",-9.)
	return true

## 클릭 · Space · Enter. 막 나온 참이면 못 들은 척한다.
func close() -> void:
	if ripe():
		_next()

func _next() -> void:
	if start():
		return
	_t = -1.
	_gone = LEAVE
	_hold(false)

## 더 큰 축하(단계 카드)에 자리를 내준다. 막 나온 참이면 나중에 다시 보여 준다.
func step_aside() -> void:
	if _t>=0. and _t<1.6:
		_queue.push_front(row)
	dismiss()

func dismiss() -> void:
	_t = -1.
	_gone = 0.
	_dim = 0.
	hide()
	_clear_stage()
	_hold(false)

func clear() -> void:
	_queue.clear()
	dismiss()

func _hold(on: bool) -> void:
	if _held!=on:
		_held = on
		GameState.paused = on

## 떠서 광장을 멈춰 둔 동안 true
func advance(delta: float) -> bool:
	if _gone>0.:
		_gone -= delta
		_dim = maxf(0.,_gone/LEAVE)
		if _gone<=0.:
			hide()
			_clear_stage()
		else:
			_pose()
		return false
	if _t<0.:
		return false
	var before := _t
	_t += delta
	_dim = minf(1.,_dim+delta/.14)
	if before<STAMP and _t>=STAMP:
		Sfx.cue("toast_stamp_pop",-6.)
	_act(delta)
	if _t>=STAY:
		_next()
	_pose()
	return _t>=0.

func _pose() -> void:
	card.modulate.a = smoothstep(0.,.07,_t) if _t>=0. else _gone/LEAVE
	card.queue_redraw()
	(veil.material as ShaderMaterial).set_shader_parameter("amount",_dim)

# ---------------------------------------------------------------------------
# 살아 있는 3D 동물
# ---------------------------------------------------------------------------
func _set_stage() -> void:
	_clear_stage()
	if DisplayServer.get_name()=="headless" or Cast.STAND_INS.has(row.id) and not Cast.ready(row.id):
		return
	booth = Studio.booth(SHARP)
	booth.name = "Stage"
	add_child(booth)
	_animal = Studio.pose(booth,row.id,-28.)
	Studio.aim(booth,_animal.get_meta("tall"))
	_near = 0

func _clear_stage() -> void:
	if booth:
		booth.queue_free()
	booth = null
	_animal = null
	_near = 0

## 숨 쉬고 두리번거린다. 첫 그림이 찍히면 카메라를 모델에 바짝 당긴다.
func _act(delta: float) -> void:
	if booth==null:
		return
	if _near==0 and _t>=.05:
		_near = 1 if Studio.close_up(booth) else 0
	elif _near==1:
		_near = 2
	Studio.live(_animal,delta)

# ---------------------------------------------------------------------------
# 그리기. 자리는 모두 1280 × 720 화면의 좌표다.
# ---------------------------------------------------------------------------
func _draw_card() -> void:
	if row.is_empty():
		return
	var out := 1.-_gone/LEAVE if _t<0. else 0.                                   # 물러날 때는 오른쪽으로 빠져나간다
	var slide := (pow(1.-clampf(_t/SLIDE,0.,1.),3.)*-900. if _t>=0. else 0.)+out*out*520.
	var lift := slide*-.075                                                       # 배너의 기울기를 따라 미끄러진다
	card.draw_set_transform(Vector2(slide,lift))
	card.draw_texture_rect(RARE if row.rare else FRAME,BAND,false)
	var leap := clampf((_t-LEAP)/LEAP_FOR,0.,1.) if _t>=0. else 1.
	if leap>0.:
		var size := Comic.back(leap)
		card.draw_set_transform(Vector2(slide,lift)+BURST,0.,Vector2.ONE*size)
		_burst()
		card.draw_set_transform(Vector2(slide,lift)+ANIMAL+Vector2(0,(1.-size)*120.),0.,Vector2.ONE*lerpf(.55,1.,size))
		var art: Texture2D = booth.get_texture() if booth and _near==2 else row.photo
		if art:
			Comic.stamp(card,art,Comic.inside(art,Vector2.ZERO,TALL),Vector2(12,10))
	_words(slide,lift)
	_new(slide,lift)
	card.draw_set_transform(Vector2.ZERO)

func _burst() -> void:
	var wide := 236. if row.rare else 206.
	var star := PackedVector2Array()
	for p: Vector2 in SPIKES:
		star.append(p*wide)
	Comic.panel(card,star,YELLOW if row.rare else Comic.WHITE,Comic.BLACK,5.,Vector2.ZERO)
	if row.rare:
		Comic.panel(card,Transform2D(0.,Vector2.ONE*.64,0.,Vector2(4,-2))*star,Comic.WHITE,Comic.BLACK,5.,Vector2.ZERO)

func _in(after: float) -> float:
	return pow(1.-clampf((_t-WORDS-after)/.16,0.,1.),2.)*700. if _t>=0. else 0.

func _words(slide: float, lift: float) -> void:
	# 이름표 · 어떤 손님인지
	card.draw_set_transform(Vector2(slide+_in(0.),lift))
	var px := Comic.fit(Ink.BOLD,row.name,PX.name,360.)
	var wide := Comic.wide(Ink.BOLD,row.name,px)
	var box := Rect2(NAME_BOX.position,Vector2(wide+58.,NAME_BOX.size.y))
	Comic.fill(card,Comic.slab(box,10.),Comic.BLACK)
	Comic.write(card,Ink.BOLD,row.name,box.position.x+30.,box.get_center().y,px,Color.WHITE)
	var chip := Comic.wide(Ink.BOLD,row.chip,PX.chip)
	var at := Rect2(box.end.x+10.,box.get_center().y-18.,chip+40.,36.)
	Comic.panel(card,Comic.slab(at,7.),YELLOW if row.rare else Color.WHITE,Comic.BLACK,3.,Vector2.ZERO)
	Comic.write(card,Ink.BOLD,row.chip,at.get_center().x-chip*.5,at.get_center().y,PX.chip,Comic.BLACK)
	# 한마디
	card.draw_set_transform(Vector2(slide+_in(.07),lift))
	var quip := quoted(row.quip)
	px = Comic.fit(Ink.BOLD,quip,PX.quip,QUIP_WIDE)
	box = Rect2(QUIP_BOX.position,Vector2(Comic.wide(Ink.BOLD,quip,px)+48.,QUIP_BOX.size.y))
	Comic.tag(card,box,quip,px,Color.WHITE,Comic.BLACK,Comic.BLACK,4.,Vector2(6,6))
	# 닫는 법
	card.draw_set_transform(Vector2(slide+_in(.14),lift))
	card.draw_rect(HINT_BOX,Color.WHITE)
	card.draw_rect(HINT_BOX.grow(-2.),Comic.BLACK)
	var words := "클릭 · SPACE (%d초 후 자동 닫힘)"%(ceili(clampf(STAY-_t,1.,STAY)) if _t>=0. else 1)
	Comic.write(card,Ink.BOLD,words,HINT_BOX.get_center().x-Comic.wide(Ink.BOLD,words,PX.hint)*.5,HINT_BOX.get_center().y,PX.hint,Color.WHITE)

static func quoted(words: String) -> String:
	return "\"%s\""%words

## 왼쪽 위의 NEW! 도장. 크게 떨어져 쾅 찍힌다.
func _new(slide: float, lift: float) -> void:
	var fall := clampf((_t-STAMP+.13)/.13,0.,1.) if _t>=0. else 1.
	if fall<=0.:
		return
	var art := Comic.sticker("new")
	var hit := clampf((_t-STAMP)/.18,0.,1.) if _t>=0. else 1.
	card.draw_set_transform(Vector2(slide,lift)+NEW_AT,deg_to_rad(-5.),Vector2.ONE*(lerpf(2.1,1.,fall*fall)+.10*sin(hit*PI)*(1.-hit)))
	card.draw_texture_rect(art,Comic.inside(art,Vector2.ZERO,NEW_WIDE),false,Color(1,1,1,fall))
