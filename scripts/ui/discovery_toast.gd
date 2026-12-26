extends Control
## 새 동물 발견 알림 (v5.6 · 폴라로이드 도장). 오른쪽에서 미끄러져 들어와 3.5초 머물고 도로 나간다.
## 여럿이 한꺼번에 와도 한 장씩 차례로 나온다. 마우스를 받지 않아 먹이 주기도 걷기도 그대로다.

const FRAME: Texture2D = preload("res://assets/ui/ui_discovery_toast_frame.png")
const FRAME_RARE: Texture2D = preload("res://assets/ui/ui_discovery_toast_rare_frame.png")
const NAME: Font = preload("res://assets/fonts/Paperlogy-9Black.ttf")
const TEXT: Font = preload("res://assets/fonts/Pretendard-Medium.otf")
const HEAD: Font = preload("res://assets/fonts/Pretendard-Bold.otf")
const WIDE := 460.0
const K := WIDE/840.0             # 그림(840×240)을 화면 크기로 줄이는 비율
const MARGIN := Vector2(24,103)   # 오른쪽 여백, 가진 돈 아래로 내려온 높이
const SLIDE_IN := .28
const STAY := 3.5
const SLIDE_OUT := .25
const GAP := .15
const INK := Color("#2b211d")

var row := {}                     # 지금 떠 있는 알림
var _queue: Array[Dictionary] = []
var _t := -1.0

func _ready() -> void:
	name = "DiscoveryToast"
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(WIDE,240.*K)
	hide()

## 처음 온 동료(companions)나 처음 온 종류의 비둘기(tiers)를 줄에 세운다.
func add(id: String) -> void:
	var tiers := IncData.tiers()
	for tier in tiers:
		if tier.id==id:
			_queue.append({"id":id,"name":tier.name,"quip":tier.quip,"rare":tier.rare,"pill":"비둘기 종류 %d / %d"%[int(tier.index)+1,tiers.size()]})
			return
	var def := IncData.get_companion(id)
	_queue.append({"id":id,"name":def.name,"quip":def.quip,"rare":def.rare,
		"pill":"도감 %d / %d"%[int(GameState.companions.get(id,GameState.companions.size())),IncData.companions().size()]})

func waiting() -> int:
	return _queue.size()

## 다음 장을 꺼낸다. 기다리는 것이 없으면 false.
func start() -> bool:
	if _queue.is_empty():
		return false
	row = _queue.pop_front()
	row.photo = ModelPhoto.creature(row.id)
	_t = 0.
	show()
	_slide()
	if row.rare:
		Sfx.cue("toast_rare_fanfare", -9.)
	return true

## 더 큰 축하(단계 카드)에 자리를 내준다. 막 나온 참이면 나중에 다시 보여 준다.
func step_aside() -> void:
	if _t>=0. and _t<1.6:
		_queue.push_front(row)
	dismiss()

func dismiss() -> void:
	_t = -1.
	hide()

func clear() -> void:
	_queue.clear()
	dismiss()

## 떠 있는 동안 true
func advance(delta: float) -> bool:
	if _t<0.:
		return false
	var before := _t
	_t += delta
	if before<SLIDE_IN and _t>=SLIDE_IN:
		Sfx.cue("toast_stamp_pop", -7.)
	if _t>=SLIDE_IN+STAY+SLIDE_OUT+GAP:
		_t = -1.
		hide()
		return false
	_slide()
	return true

func _slide() -> void:
	var full := get_parent_area_size().x
	var home := full-MARGIN.x-818.*K
	var u := clampf(_t/SLIDE_IN,0.,1.)-1.
	var into := 1.+2.7*u*u*u+1.7*u*u                       # BackOut: 살짝 지나쳤다가 돌아온다
	var out := clampf((_t-SLIDE_IN-STAY)/SLIDE_OUT,0.,1.)
	position = Vector2(lerpf(full+16.,home,into)+(full+16.-home)*out*out,MARGIN.y-20.*K)
	queue_redraw()

static func _wide(font: Font, words: String, px: int) -> float:
	return font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

## 칸을 넘지 않는 가장 큰 글씨
static func _fit(font: Font, words: String, px: int, wide: float) -> int:
	while px>10 and _wide(font,words,px)>wide:
		px -= 1
	return px

## 그림 좌표(840×240)의 y가 글씨 가운데에 오게 쓴다.
func _write(font: Font, words: String, x: float, y: float, px: int, color: Color) -> void:
	draw_string(font,Vector2(x*K,y*K+(font.get_ascent(px)-font.get_descent(px))*.5),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw() -> void:
	if row.is_empty():
		return
	# 그림의 점무늬는 반투명이라, 종이를 받쳐 두지 않으면 뒤의 광장이 점마다 비친다.
	draw_rect(Rect2(Vector2(230,64)*K,Vector2(570,142)*K),Color("#fff3d8") if row.rare else Color("#fff7ea"))
	draw_texture_rect(FRAME_RARE if row.rare else FRAME,Rect2(Vector2.ZERO,size),false)
	# 폴라로이드 안의 사진: 들어오는 동안 서서히 떠오른다
	var photo: Texture2D = row.photo
	if photo:
		draw_set_transform(Vector2(139,120)*K,deg_to_rad(-3.5))
		draw_texture_rect(photo,Rect2(-37,-37,74,74),false,Color(1,1,1,smoothstep(.08,.45,_t)))
		draw_set_transform(Vector2.ZERO)
	_write(HEAD,"SPECIAL VISITOR · 희귀 방문!" if row.rare else "NEW VISITOR · 광장 신규 방문",268. if row.rare else 254.,45.,13,INK)
	_write(NAME,row.name,254.,101.,_fit(NAME,row.name,26,218.),INK)
	_write(TEXT,row.quip,254.,147.,_fit(TEXT,row.quip,15,300.),Color("#5b4d44"))
	var pw := _wide(HEAD,row.pill,12)+20.
	var pill := StyleBoxFlat.new()
	pill.bg_color = INK
	pill.set_corner_radius_all(8)
	draw_style_box(pill,Rect2(254.*K,172.*K,pw,20))
	_write(HEAD,row.pill,254.+10./K,190.5,12,Color("#fff6e8"))
	_write(TEXT,"[Tab] 구구도감에서 보기",254.+(pw+10.)/K,190.5,13,Color("#8a7a6e"))
	if row.rare:                  # 희귀한 손님은 별이 반짝인다. 글씨가 오지 않는 자리에만 둔다.
		for star: Array in [[240.,42.,0.,8.],[792.,196.,.35,8.],[704.,113.,.7,6.],[46.,196.,1.05,6.]]:
			var blink := sin(clampf(fposmod(_t-star[2],1.4)/.6,0.,1.)*PI)
			if blink>.02:
				_star(Vector2(star[0],star[1])*K,float(star[3])*blink)

func _star(at: Vector2, r: float) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at+Vector2.from_angle(TAU*i/8.)*(r if i%2==0 else r*.30))
	draw_colored_polygon(points,Color("#fff3b0"))
	points.append(points[0])
	draw_polyline(points,Color("#c98a12"),1.,true)
