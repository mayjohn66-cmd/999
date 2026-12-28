extends Control
## 새 동물 발견 (v6.3 · 젤다 방식). 처음 온 동물이나 비둘기를 화면 한가운데에 크게 보여 주고, 그동안 광장은 멈춘다.
## 잘못 눌러 놓치지 않게 0.5초 동안은 닫히지 않는다. 그 뒤로 클릭 · Space · Enter로 닫고, 가만히 두면 3초 뒤에 저절로 닫힌다.
## 여럿이 한꺼번에 와도 한 장씩 이어서 나온다. 카드에는 셋만 적는다: 이름, 한마디, 하는 일.

const Ink = preload("res://scripts/ui/ink_ui.gd")
const FRAME: Texture2D = preload("res://assets/ui/ui_discovery_toast_frame.png")
const FRAME_RARE: Texture2D = preload("res://assets/ui/ui_discovery_toast_rare_frame.png")
const NAME: Font = preload("res://assets/fonts/Paperlogy-9Black.ttf")
const TEXT: Font = preload("res://assets/fonts/Pretendard-Medium.otf")
const HEAD: Font = preload("res://assets/fonts/Pretendard-Bold.otf")

const ART := Vector2(840,240)     # 카드 그림의 크기. 아래 자리는 모두 이 그림의 좌표다
const WIDE := 780.0
const K := WIDE/ART.x
const LEFT := 240.0               # 글이 시작하는 자리
const NAME_WIDE := 400.0*K        # 이름은 도장을 피한다
const TEXT_WIDE := 556.0*K
const POP := .28                  # 카드가 튀어나온다
const STAMP := .34                # 도장이 쾅 찍힌다
const GUARD := .5
const STAY := 3.0
const LEAVE := .16
const INK := Color("#2b211d")

## 하는 일을 짧은 말로. 기획표(animal_companions.csv)의 qol_type마다 하나
const DOES := {
	"gift_equipped_bait": "가끔 지금 쓰는 먹이를 선물해요",
	"gift_random_unlocked_bait": "가끔 먹이를 한 봉지 선물해요",
	"gift_highest_bait": "가끔 제일 좋은 먹이를 선물해요",
	"gift_coin_30pct": "가끔 동전을 물어다 줘요",
	"gift_coin_100pct": "가끔 동전을 듬뿍 선물해요",
	"collection_friend": "휘파람을 불면 함께 모여요",
	"instant_coin_drop": "새가 먹자마자 동전이 떨어져요",
	"whistle_echo": "휘파람을 공짜로 한 번 더 불어 줘요",
	"auto_rummage_trash": "쓰레기통을 뒤져 동전을 찾아요",
	"auto_rummage_bench": "벤치 밑을 뒤져 동전을 찾아요",
	"auto_rummage_vending": "자판기를 뒤져 동전을 찾아요",
	"auto_rummage_bush": "수풀을 뒤져 동전을 찾아요",
	"auto_rummage_fountain": "분수대에서 동전을 건져요",
	"auto_rummage_stop": "정류장과 우체통에서 동전을 찾아요",
	"refill_sprinkler": "스프링클러에 빵을 채워 줘요",
	"refill_catapult": "식빵 투석기에 빵을 채워 줘요",
	"refill_kiosk": "무인 배급기에 빵을 채워 줘요",
	"refill_turret": "빵 포탑에 빵을 채워 줘요",
	"dispenser_capacity": "살포기에 빵이 두 배로 들어가요",
	"auto_reorder_bait": "먹이가 떨어지면 대신 주문해 줘요",
	"deliver_coin_mid": "멀리 떨어진 동전을 물어다 줘요",
	"deliver_coin_far": "광장 끝의 동전까지 물어다 줘요",
	"coin_gather_pile": "흩어진 동전을 한곳에 모아 줘요",
	"helper_harmony": "도우미들이 더 자주 일해요",
}

var row := {}                     # 지금 떠 있는 손님 {id, name, quip, does, count, rare, photo}
var card: Control
var _queue: Array[Dictionary] = []
var _t := -1.0                    # 카드가 나온 지 몇 초. 음수면 없다
var _gone := 0.0                  # 물러나는 중이면 남은 초. 광장은 이미 다시 움직인다
var _dim := 0.0
var _held := false                # 광장을 이 팝업이 멈춰 두었다
var _seal := PackedVector2Array() # 도장의 테두리 (그림 좌표)
var _under: Array = []            # 도장이 찍히기 전에 그 자리를 덮을 종이 [조각, 색]
var _dots := PackedVector2Array()

func _ready() -> void:
	name = "DiscoveryToast"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	card = Control.new()
	card.name = "Card"
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	card.size = ART*K
	card.pivot_offset = card.size*.5
	card.draw.connect(_draw_card)
	add_child(card)
	_cut_seal()
	hide()

func _exit_tree() -> void:
	_hold(false)

## 처음 온 동료(companions)나 처음 온 종류의 비둘기(tiers)를 줄에 세운다.
func add(id: String) -> void:
	var tiers := IncData.tiers()
	for tier in tiers:
		if tier.id==id:
			_queue.append({"id":id,"name":tier.name,"quip":tier.quip,"rare":tier.rare,"does":"비둘기 종류 %d / %d"%[int(tier.index)+1,tiers.size()],"count":""})
			return
	var def := IncData.get_companion(id)
	_queue.append({"id":id,"name":def.name,"quip":def.quip,"rare":def.rare,"does":DOES[def.kind],
		"count":" (%d / %d)"%[int(GameState.companions.get(id,GameState.companions.size())),IncData.companions().size()]})

func waiting() -> int:
	return _queue.size()

## 광장을 멈추고 손님을 소개하는 중인지
func holding() -> bool:
	return _t>=0.

## 이제 닫아도 되는지
func ripe() -> bool:
	return _t>=GUARD

## 다음 장을 꺼내고 광장을 멈춘다. 기다리는 것이 없으면 false.
func start() -> bool:
	if _queue.is_empty():
		return false
	row = _queue.pop_front()
	row.photo = ModelPhoto.creature(row.id)
	_t = 0.
	_gone = 0.
	_hold(true)
	show()
	_pose()
	if row.rare:
		Sfx.cue("toast_rare_fanfare", -9.)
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
		else:
			_pose()
		return false
	if _t<0.:
		return false
	var before := _t
	_t += delta
	_dim = minf(1.,_dim+delta/.18)
	if before<STAMP and _t>=STAMP:
		Sfx.cue("toast_stamp_pop", -6.)
	if _t>=STAY:
		_next()
	_pose()
	return _t>=0.

func _pose() -> void:
	card.position = (size-card.size)*.5+Vector2(0,-14)
	if _t>=0.:
		var u := clampf(_t/POP,0.,1.)-1.
		var into := 1.+2.7*u*u*u+1.7*u*u                       # BackOut: 살짝 지나쳤다가 돌아온다
		var hit := clampf((_t-STAMP)/.22,0.,1.)                # 도장이 찍히면 카드가 눌렸다 돌아온다
		card.scale = Vector2.ONE*(lerpf(.45,1.,into)-(.026*(1.-hit)*cos(hit*9.) if _t>=STAMP else 0.))
		card.modulate.a = smoothstep(0.,.09,_t)
	else:
		card.scale = Vector2.ONE*lerpf(.9,1.,_gone/LEAVE)
		card.modulate.a = _gone/LEAVE
	card.queue_redraw()
	queue_redraw()

# ---------------------------------------------------------------------------
# 뒤: 어두운 막, 빛살, 누를 것
# ---------------------------------------------------------------------------
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(.05,.06,.10,.46*_dim))
	if row.is_empty():
		return
	var c := size*.5+Vector2(0,-14)
	var glow := Color("#ffd24a") if row.rare else Color("#fff1c4")
	var strong := _dim*(.46 if row.rare else .24)
	var spin := maxf(_t,0.)*.16
	for k in 14:
		var a := TAU*k/14.+spin
		var half := TAU/14.*(.27 if k%2==0 else .17)
		draw_polygon(PackedVector2Array([c,c+Vector2.from_angle(a-half)*560.,c+Vector2.from_angle(a+half)*560.]),
			PackedColorArray([Color(glow,strong),Color(glow,0.),Color(glow,0.)]))
	var a := smoothstep(GUARD-.12,GUARD+.12,_t)*card.modulate.a
	if a>.01:
		var keys := [["클릭","다음 친구 보기" if waiting()>0 else "계속하기"],["Tab","구구도감에서 보기"+row.count]]
		var wide := 0.
		for key: Array in keys:
			wide += Ink.key_wide(key[0])+9.+_wide(Ink.BOLD,key[1],17)
		var at := Vector2(c.x-(wide+30.)*.5,c.y+card.size.y*.5+34.)
		for key: Array in keys:
			at.x += Ink.key(self,at,key[0],a)+9.
			draw_string_outline(Ink.BOLD,at+Vector2(0,18),key[1],HORIZONTAL_ALIGNMENT_LEFT,-1,17,7,Color(Ink.INK,.85*a))
			draw_string(Ink.BOLD,at+Vector2(0,18),key[1],HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color(Ink.OFFWHITE,a))
			at.x += _wide(Ink.BOLD,key[1],17)+30.

# ---------------------------------------------------------------------------
# 카드
# ---------------------------------------------------------------------------
static func _wide(font: Font, words: String, px: int) -> float:
	return font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

## 칸을 넘지 않는 가장 큰 글씨
static func _fit(font: Font, words: String, px: int, wide: float) -> int:
	while px>10 and _wide(font,words,px)>wide:
		px -= 1
	return px

## 그림 좌표의 y가 글씨 가운데에 오게 쓴다.
func _write(font: Font, words: String, x: float, y: float, px: int, color: Color) -> void:
	card.draw_string(font,Vector2(x*K,y*K+(font.get_ascent(px)-font.get_descent(px))*.5),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw_card() -> void:
	if row.is_empty():
		return
	var art: Texture2D = FRAME_RARE if row.rare else FRAME
	var paper := Color("#fff4d6") if row.rare else Color("#fff8ea")
	# 그림의 점무늬는 반투명이라, 종이를 받쳐 두지 않으면 뒤가 점마다 비친다.
	card.draw_rect(Rect2(Vector2(230,64)*K,Vector2(570,142)*K),paper)
	card.draw_texture_rect(art,Rect2(Vector2.ZERO,card.size),false)
	var fall := clampf((_t-STAMP+.13)/.13,0.,1.) if _t>=0. else 1.
	if fall<1.:
		_blank(paper)
	# 폴라로이드 안의 사진
	var photo: Texture2D = row.photo
	if photo:
		var u := smoothstep(.06,.34,_t) if _t>=0. else 1.
		var side := 146.*K*lerpf(.7,1.,u)
		card.draw_set_transform(Vector2(128.5,113)*K,deg_to_rad(-3.4))
		card.draw_texture_rect(photo,Rect2(Vector2.ONE*side*-.5,Vector2.ONE*side),false,Color(1,1,1,u))
		card.draw_set_transform(Vector2.ZERO)
	_write(HEAD,"SPECIAL VISITOR · 희귀 방문!" if row.rare else "NEW VISITOR · 광장 신규 방문",LEFT+(18. if row.rare else 0.),43.,18,INK)
	_write(NAME,row.name,LEFT,98.,_fit(NAME,row.name,38,NAME_WIDE),INK)
	_write(TEXT,row.quip,LEFT,143.,_fit(TEXT,row.quip,20,TEXT_WIDE),Color("#5b4d44"))
	var px := _fit(HEAD,row.does,18,TEXT_WIDE-28.)
	var pill := StyleBoxFlat.new()
	pill.bg_color = INK
	pill.set_corner_radius_all(15)
	card.draw_style_box(pill,Rect2(LEFT*K,184.*K-15.,_wide(HEAD,row.does,px)+28.,30.))
	_write(HEAD,row.does,LEFT+14./K,184.,px,Color("#ffe08a"))
	if fall>0. and fall<1.:            # 도장이 떨어진다
		var middle := Vector2(729.5,65.3)
		var from := Transform2D(0.,Vector2.ONE*K*lerpf(2.3,1.,fall*fall),0.,middle*K)*Transform2D(0.,-middle)
		card.draw_set_transform_matrix(from)
		var uvs := PackedVector2Array()
		for p in _seal:
			uvs.append(p/ART)
		card.draw_polygon(_seal,PackedColorArray([Color(1,1,1,fall)]),uvs,art)
		card.draw_set_transform(Vector2.ZERO)
	if _t>=STAMP and _t<STAMP+.45:     # 쾅! 튀는 별
		var u := (_t-STAMP)/.45
		for k in 9:
			var a := TAU*k/9.+.3
			_star((Vector2(729.5,65.3)+Vector2(cos(a)*1.35,sin(a))*lerpf(52.,118.,1.-pow(1.-u,3.)))*K,lerpf(9.,0.,u))
	if row.rare:                       # 희귀한 손님은 별이 반짝인다. 글씨가 오지 않는 자리에만 둔다.
		for star: Array in [[240.,42.,0.,13.],[792.,196.,.35,13.],[640.,150.,.7,9.],[36.,200.,1.05,10.]]:
			var blink := sin(clampf(fposmod(_t-star[2],1.4)/.6,0.,1.)*PI)
			if blink>.02:
				_star(Vector2(star[0],star[1])*K,float(star[3])*blink)

func _star(at: Vector2, r: float) -> void:
	if r<.3:
		return
	var points := PackedVector2Array()
	for i in 8:
		points.append(at+Vector2.from_angle(TAU*i/8.)*(r if i%2==0 else r*.30))
	card.draw_colored_polygon(points,Color("#fff3b0"))
	points.append(points[0])
	card.draw_polyline(points,Color("#c98a12"),1.2,true)

## 그림에 찍혀 있는 도장의 테두리를 따고, 그 밑에 있을 종이를 만들어 둔다. (둥근 네모를 10도 기울인 모양)
func _cut_seal() -> void:
	var half := Vector2(76.4,32.4)
	var turn := Transform2D(deg_to_rad(-10.),Vector2(729.5,65.3))
	for k in 4:
		var s := Vector2(1 if k<2 else -1,1 if k in [0,3] else -1)     # 오른쪽 아래부터 시계 반대 방향
		for i in 6:
			var a := deg_to_rad(90.-90.*k-18.*i)
			_seal.append(turn*(s*(half-Vector2.ONE*13.)+Vector2.from_angle(a)*13.))
	for band: Array in [[0.,63.,"head"],[63.,66.,"line"],[66.,140.,"paper"]]:
		var box := PackedVector2Array([Vector2(600,band[0]),Vector2(840,band[0]),Vector2(840,band[1]),Vector2(600,band[1])])
		for piece in Geometry2D.intersect_polygons(_seal,box):
			_under.append([piece,band[2]])
	for x in range(658,806,24):
		for y in [84,108]:
			if Geometry2D.is_point_in_polygon(Vector2(x,y),_seal):
				_dots.append(Vector2(x,y))

func _blank(paper: Color) -> void:
	var tones := {"head":Color("#f4b83e") if row.rare else Color("#f6e2bc"),"line":Color("#2e231d"),"paper":paper}
	card.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*K)
	for part: Array in _under:
		card.draw_colored_polygon(part[0],tones[part[1]])
	for dot in _dots:
		card.draw_circle(dot,2.4,Color("#e1b96e",.5) if row.rare else Color("#d4c3a5",.5),true,-1,true)
	card.draw_set_transform(Vector2.ZERO)
