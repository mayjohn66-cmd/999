extends Control
## 새 동물 발견 (v6.3 · 젤다 방식, 모습은 v6.4 시안). 처음 온 동물이나 비둘기를 화면 한가운데에 크게 보여 주고, 그동안 광장은 멈춘다.
## 잘못 눌러 놓치지 않게 0.5초 동안은 닫히지 않는다. 그 뒤로 클릭 · Space · Enter로 닫고, 가만히 두면 3초 뒤에 저절로 닫힌다.
## 여럿이 한꺼번에 와도 한 장씩 이어서 나온다. 카드에는 셋만 적는다: 이름, 한마디, 하는 일. Tab을 누르면 그 동물의 도감이 열린다.
## 시안: docs/references/hud_discovery_crosshair_spec.png

const NAME: Font = preload("res://assets/fonts/Paperlogy-9Black.ttf")
const TEXT: Font = preload("res://assets/fonts/Pretendard-Medium.otf")
const HEAD: Font = preload("res://assets/fonts/Pretendard-Bold.otf")
const Veil = preload("res://scripts/ui/discovery_veil.gdshader")

const K := 1.5                    # 시안을 화면(1280 × 720)에 옮기는 배율. 아래 자리는 모두 시안의 좌표다
const CARD := Vector2(390,355)
const NAME_WIDE := 330.0*K
const TEXT_WIDE := 346.0*K
const DOES_WIDE := 290.0*K
const PX := {"name":36,"quip":20,"does":20}
const POP := .28                  # 카드가 튀어나온다
const FROM := .72                 # 이 크기에서 커진다
const STAMP := .34                # 도장이 쾅 찍힌다
const GUARD := .5
const STAY := 3.0
const LEAVE := .16
const INK := Color("#1b2233")
const GOLD := Color("#f59e0b")
const SEAL := Vector2(29,8)       # 도장의 가운데

## 하는 일을 짧은 말로. 기획표(animal_companions.csv)의 qol_type마다 하나. {n}은 몇 초마다 하는지
const DOES := {
	"gift_equipped_bait": "{n}초마다 지금 쓰는 먹이를 선물해요",
	"gift_random_unlocked_bait": "{n}초마다 먹이 한 봉지를 선물해요",
	"gift_highest_bait": "{n}초마다 제일 좋은 먹이를 선물해요",
	"gift_coin_30pct": "{n}초마다 동전을 물어다 줘요",
	"gift_coin_100pct": "{n}초마다 동전을 듬뿍 선물해요",
	"collection_friend": "휘파람을 불면 함께 모여요",
	"instant_coin_drop": "새가 먹자마자 동전이 떨어져요",
	"whistle_echo": "휘파람을 공짜로 한 번 더 불어 줘요",
	"auto_rummage_trash": "{n}초마다 쓰레기통에서 동전을 찾아요",
	"auto_rummage_bench": "{n}초마다 벤치 밑에서 동전을 찾아요",
	"auto_rummage_vending": "{n}초마다 자판기에서 동전을 찾아요",
	"auto_rummage_bush": "{n}초마다 수풀에서 동전을 찾아요",
	"auto_rummage_fountain": "{n}초마다 분수대에서 동전을 건져요",
	"auto_rummage_stop": "{n}초마다 정류장에서 동전을 찾아요",
	"refill_sprinkler": "스프링클러에 빵을 채워 줘요",
	"refill_catapult": "식빵 투석기에 빵을 채워 줘요",
	"refill_kiosk": "무인 배급기에 빵을 채워 줘요",
	"refill_turret": "빵 포탑에 빵을 채워 줘요",
	"dispenser_capacity": "살포기에 빵이 더 많이 들어가요",
	"auto_reorder_bait": "먹이가 떨어지면 대신 주문해 줘요",
	"deliver_coin_mid": "멀리 떨어진 동전을 물어다 줘요",
	"deliver_coin_far": "광장 끝의 동전까지 물어다 줘요",
	"coin_gather_pile": "흩어진 동전을 한곳에 모아 줘요",
	"helper_harmony": "도우미들이 더 자주 일해요",
}
## 하는 일 앞의 작은 그림. 없는 것은 선물 상자를 그린다.
const SIGN := {
	"collection_friend": "ui_hud_whistle", "whistle_echo": "ui_hud_whistle", "instant_coin_drop": "ui_hud_coin",
	"auto_rummage_trash": "ui_hud_rummage", "auto_rummage_bench": "ui_hud_rummage", "auto_rummage_vending": "ui_hud_rummage",
	"auto_rummage_bush": "ui_hud_rummage", "auto_rummage_fountain": "ui_hud_coin", "auto_rummage_stop": "ui_hud_rummage",
	"refill_sprinkler": "icons/ico_auto_sprinkler", "refill_catapult": "icons/ico_auto_catapult", "refill_kiosk": "icons/ico_auto_kiosk", "refill_turret": "icons/ico_auto_turret",
	"dispenser_capacity": "icons/ico_upg_bait_charge", "auto_reorder_bait": "icons/ico_upg_bait_bag_bonus",
	"deliver_coin_mid": "ui_hud_coin", "deliver_coin_far": "ui_hud_coin", "coin_gather_pile": "ui_hud_coin", "helper_harmony": "icons/ico_upg_rummage_cd",
}

var row := {}                     # 지금 떠 있는 손님 {id, name, quip, does, sign, title, rare, photo, icon}
var card: Control
var veil: ColorRect
var _queue: Array[Dictionary] = []
var _t := -1.0                    # 카드가 나온 지 몇 초. 음수면 없다
var _gone := 0.0                  # 물러나는 중이면 남은 초. 광장은 이미 다시 움직인다
var _dim := 0.0
var _held := false                # 광장을 이 팝업이 멈춰 두었다
var _boxes: Dictionary = {}       # 이름 → StyleBoxFlat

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
	card.size = CARD*K
	card.pivot_offset = card.size*.5
	card.draw.connect(_draw_card)
	add_child(card)
	_boxes = {
		"halo": _box(Color(GOLD,.26),30.,Color.TRANSPARENT,0.),
		"card": _box(Color("#fffdf6"),18.*K,GOLD,4.*K),
		"title": _box(Color("#fef3c7"),11.*K,Color("#fcd34d"),1.2*K),
		"photo": _box(Color.TRANSPARENT,12.*K,Color("#fcdf86"),2.*K),
		"does": _box(Color("#effdf4"),8.*K,Color("#86e0a8"),1.2*K),
		"seal": _box(Color("#ef4444"),8.*K,Color.WHITE,3.*K),
	}
	_boxes.halo.set_expand_margin_all(8.*K)
	_boxes.halo.shadow_color = Color(.03,.03,.06,.34)
	_boxes.halo.shadow_size = 26
	_boxes.halo.shadow_offset = Vector2(0,12)
	_boxes.seal.shadow_color = Color(.25,.04,.04,.34)
	_boxes.seal.shadow_size = 8
	_boxes.seal.shadow_offset = Vector2(0,5)
	hide()

static func _box(fill: Color, round: float, line: Color, thick: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(int(round))
	box.corner_detail = 12
	box.border_color = line
	box.set_border_width_all(int(thick))
	box.draw_center = fill.a>0.
	return box

func _exit_tree() -> void:
	_hold(false)

## 처음 온 동료(companions)나 처음 온 종류의 비둘기(tiers)를 줄에 세운다.
func add(id: String) -> void:
	var tiers := IncData.tiers()
	for tier in tiers:
		if tier.id==id:
			_queue.append({"id":id,"name":tier.name,"quip":tier.quip,"rare":tier.rare,"title":"희귀 비둘기 발견" if tier.rare else "새 비둘기 발견",
				"does":"비둘기 종류 %d / %d"%[int(tier.index)+1,tiers.size()],"sign":"ui_hud_pigeon_count"})
			return
	var def := IncData.get_companion(id)
	_queue.append({"id":id,"name":def.name,"quip":def.quip,"rare":def.rare,"title":"희귀 동료 합류" if def.rare else "새 동료 합류",
		"does":does(def),"sign":SIGN.get(def.kind,"")})

static func does(def: Dictionary) -> String:
	return String(DOES[def.kind]).format({"n":roundi(GameState.helper_interval(def.id))})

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
	row.icon = load("res://assets/ui/%s.png"%row.sign) if row.sign!="" else null     # 그리는 동안 들고 있어야 한다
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
	card.position = ((size-card.size)*.5+Vector2(0,4)).round()
	if _t>=0.:
		var u := clampf(_t/POP,0.,1.)-1.
		var into := 1.+2.7*u*u*u+1.7*u*u                       # BackOut: 살짝 지나쳤다가 돌아온다
		var hit := clampf((_t-STAMP)/.22,0.,1.)                # 도장이 찍히면 카드가 눌렸다 돌아온다
		card.scale = Vector2.ONE*(lerpf(FROM,1.,into)-(.026*(1.-hit)*cos(hit*9.) if _t>=STAMP else 0.))
		card.modulate.a = smoothstep(0.,.09,_t)
	else:
		card.scale = Vector2.ONE*lerpf(.9,1.,_gone/LEAVE)
		card.modulate.a = _gone/LEAVE
	card.queue_redraw()
	var cloth := veil.material as ShaderMaterial
	cloth.set_shader_parameter("amount",_dim)
	cloth.set_shader_parameter("rare",1. if row.rare else 0.)
	cloth.set_shader_parameter("spin",maxf(_t,0.)*.16)
	cloth.set_shader_parameter("area",size)

# ---------------------------------------------------------------------------
# 카드. 자리는 모두 시안의 좌표이고 K배로 그린다.
# ---------------------------------------------------------------------------
static func _wide(font: Font, words: String, px: int) -> float:
	return font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

## 칸을 넘지 않는 가장 큰 글씨
static func _fit(font: Font, words: String, px: int, wide: float) -> int:
	while px>10 and _wide(font,words,px)>wide:
		px -= 1
	return px

## x에서 시작해 y가 글씨 가운데에 오게 쓴다. (화면 좌표)
func _write(font: Font, words: String, x: float, y: float, px: int, color: Color) -> void:
	card.draw_string(font,Vector2(x,y+(font.get_ascent(px)-font.get_descent(px))*.5),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _middle(font: Font, words: String, y: float, px: int, color: Color) -> void:
	_write(font,words,(card.size.x-_wide(font,words,px))*.5,y,px,color)

func _draw_card() -> void:
	if row.is_empty():
		return
	var mid := card.size.x*.5
	card.draw_style_box(_boxes.halo,Rect2(Vector2.ZERO,card.size))
	card.draw_style_box(_boxes.card,Rect2(Vector2.ZERO,card.size))
	# 누가 왔는지
	var wide := _wide(HEAD,row.title,17)+(22. if row.rare else 0.)
	card.draw_style_box(_boxes.title,Rect2(mid-wide*.5-15.,35.*K-17.,wide+30.,34.))
	if row.rare:
		_star(Vector2(mid-wide*.5+7.,35.*K),8.5,5,Color("#d97706"),Color.TRANSPARENT)
	_write(HEAD,row.title,mid-wide*.5+(22. if row.rare else 0.),35.*K,17,Color("#a8480a"))
	# 사진
	var frame := Rect2(Vector2(118,53)*K,Vector2.ONE*154.*K)
	_sky(frame,12.*K)
	card.draw_style_box(_boxes.photo,frame)
	var photo: Texture2D = row.photo
	if photo:
		var u := smoothstep(.06,.34,_t) if _t>=0. else 1.
		var side := 142.*K*lerpf(.78,1.,u)
		var box := Rect2(frame.get_center()-Vector2.ONE*side*.5,Vector2.ONE*side)
		for k in 3:
			card.draw_texture_rect(photo,Rect2(box.position+Vector2(0,3.+2.5*k),box.size),false,Color(.25,.20,.05,.05*u))
		card.draw_texture_rect(photo,box,false,Color(1,1,1,u))
	# 이름 · 한마디 · 하는 일
	_middle(NAME,row.name,233.*K,_fit(NAME,row.name,PX.name,NAME_WIDE),INK)
	var quip := quoted(row.quip)
	_middle(TEXT,quip,260.*K,_fit(TEXT,quip,PX.quip,TEXT_WIDE),Color("#64748b"))
	card.draw_style_box(_boxes.does,Rect2(Vector2(26,278)*K,Vector2(338,33)*K))
	var px := _fit(HEAD,row.does,PX.does,DOES_WIDE)
	var x := mid-(_wide(HEAD,row.does,px)+36.)*.5
	_sign(Vector2(x+14.,294.5*K))
	_write(HEAD,row.does,x+36.,294.5*K,px,Color("#15603a"))
	var left := ceili(clampf(STAY-_t,1.,STAY)) if _t>=0. else 1
	_middle(TEXT,"클릭 · Space로 계속 (%d초 후 자동 닫힘)"%left,331.*K,16,Color("#8492a8"))
	_seal()
	if row.rare:                       # 희귀한 손님은 사진 둘레에서 별이 반짝인다.
		for star: Array in [[96.,84.,0.,11.],[296.,74.,.35,13.],[306.,176.,.7,9.],[84.,168.,1.05,10.]]:
			var blink := sin(clampf(fposmod(_t-star[2],1.4)/.6,0.,1.)*PI)
			if blink>.02:
				_star(Vector2(star[0],star[1])*K,float(star[3])*blink)

static func quoted(words: String) -> String:
	return "“%s”"%words

## 왼쪽 위의 빨간 NEW! 도장. 크게 떨어져 쾅 찍힌다.
func _seal() -> void:
	var fall := clampf((_t-STAMP+.13)/.13,0.,1.) if _t>=0. else 1.
	if fall<=0.:
		return
	var at := SEAL*K
	var half := Vector2(42,20)*K
	card.draw_set_transform(at,deg_to_rad(-12.),Vector2.ONE*lerpf(2.3,1.,fall*fall))
	_boxes.seal.bg_color = Color("#ef4444",fall)
	_boxes.seal.border_color = Color(1,1,1,fall)
	card.draw_style_box(_boxes.seal,Rect2(-half,half*2.))
	var px := 30
	var wide := _wide(NAME,"NEW!",px)
	card.draw_string(NAME,Vector2(-wide*.5,(NAME.get_ascent(px)-NAME.get_descent(px))*.5),"NEW!",HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(1,1,1,fall))
	card.draw_set_transform(Vector2.ZERO)
	if _t>=STAMP and _t<STAMP+.45:     # 쾅! 튀는 별
		var u := (_t-STAMP)/.45
		for k in 9:
			var a := TAU*k/9.+.3
			_star(at+Vector2(cos(a)*1.35,sin(a))*lerpf(46.,104.,1.-pow(1.-u,3.)),lerpf(10.,0.,u))

## 사진의 바탕: 왼쪽 위의 하늘색에서 오른쪽 아래의 크림색으로
func _sky(box: Rect2, round: float) -> void:
	var points := PackedVector2Array()
	var tones := PackedColorArray()
	for k in 4:
		var corner := box.get_center()+(box.size*.5-Vector2.ONE*round)*Vector2(1 if k in [0,3] else -1,1 if k<2 else -1)
		for i in 9:
			var p := corner+Vector2.from_angle(PI*.5*k+PI*.5*i/8.)*round
			points.append(p)
			var u := (p-box.position)/box.size
			tones.append(Color("#d3eafb").lerp(Color("#fff6da"),clampf(u.x*.30+u.y*.70,0.,1.)))
	card.draw_polygon(points,tones)

func _sign(at: Vector2) -> void:
	if row.icon:
		card.draw_texture_rect(row.icon,Rect2(at-Vector2.ONE*14.,Vector2.ONE*28.),false)
		return
	# 선물 상자
	card.draw_rect(Rect2(at+Vector2(-10,-2),Vector2(20,13)),Color("#e5484d"))
	card.draw_rect(Rect2(at+Vector2(-12,-6.5),Vector2(24,6)),Color("#f26a6e"))
	card.draw_rect(Rect2(at+Vector2(-2.5,-6.5),Vector2(5,17.5)),Color("#ffd34d"))
	for side: float in [-1.,1.]:
		card.draw_colored_polygon(PackedVector2Array([at+Vector2(0,-6.5),at+Vector2(side*3.,-13.),at+Vector2(side*9.,-11.5),at+Vector2(side*7.,-6.5)]),Color("#ffc21f"))

func _star(at: Vector2, r: float, tips := 4, fill := Color("#fff3b0"), line := Color("#c98a12")) -> void:
	if r<.3:
		return
	var points := PackedVector2Array()
	for i in tips*2:
		points.append(at+Vector2.from_angle(TAU*i/(tips*2.)-PI*.5)*(r if i%2==0 else r*(.30 if tips==4 else .45)))
	card.draw_colored_polygon(points,fill)
	points.append(points[0])
	card.draw_polyline(points,line if line.a>0. else fill,1.2,true)
