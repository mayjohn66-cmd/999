extends "res://scripts/ui/comic_page.gd"
## 저녁의 정산 (v7.4 · ADR-051): 하얀 만화지에 네 컷이 끼어들고, 숫자가 차르르 올라간다.
## ① 오늘 모은 비둘기  ② 오늘 수익  ③ 평균 유입 속도  ④ 1일 최고 기록이 10억까지 얼마나 왔는지, 그리고 구구마켓으로 가는 단추
## 시안: docs/references/day_settlement_spec.png

const Goal = preload("res://scripts/ui/goal_bar.gd")
const PIGEON: Texture2D = preload("res://assets/ui/icons/ico_pigeon_street.png")
const COIN: Texture2D = preload("res://assets/ui/ui_hud_coin.png")
const COO: Texture2D = preload("res://assets/ui/sfx_comic/ui_sfx_coo.png")
const CHING: Texture2D = preload("res://assets/ui/sfx_comic/ui_sfx_ching.png")
const WHOOSH: Texture2D = preload("res://assets/ui/sfx_comic/ui_sfx_whoosh.png")
const CUTS := [
	{"art":"blue","shape":[Vector2(20,19),Vector2(814,19),Vector2(772,420),Vector2(20,388)],"from":Vector2(-1.,-.25)},
	{"art":"orange","shape":[Vector2(832,19),Vector2(1420,19),Vector2(1420,420),Vector2(784,446)],"from":Vector2(1.,-.35)},
	{"art":"slate","shape":[Vector2(20,402),Vector2(600,440),Vector2(549,790),Vector2(20,790)],"from":Vector2(-1.,.35)},
	{"art":"navy","shape":[Vector2(617,460),Vector2(1420,430),Vector2(1420,790),Vector2(561,790)],"from":Vector2(1.,.30)},
]
const TITLE := Vector2(721,42)
const BAR := Rect2(654,555,718,20)
const BUTTON := Rect2(652,675,726,75)
const PALE := Color("#fff08a")

var _food: Texture2D

func _ready() -> void:
	super()
	name = "DayPage"
	build(CUTS,TITLE,"구구마켓에서 내일 정비하기",BUTTON)
	for what in ["normal","hover","pressed","hover_pressed","disabled"]:
		(button.get_theme_stylebox(what) as StyleBox).content_margin_right += 44.
	button.draw.connect(func() -> void:          # 글 옆의 까만 화살표 칸
		var push := Vector2(4,4) if button.button_pressed else Vector2(-2,-2) if button.is_hovered() else Vector2.ZERO
		var x := (button.size.x-44.+Comic.wide(Ink.BOLD,button.text,23))*.5+14.
		var box := Rect2(Vector2(x,button.size.y*.5-15.)+push,Vector2(42,30))
		button.draw_rect(box,Comic.BLACK)
		Comic.write(button,Ink.BOLD,"→",box.get_center().x-Comic.wide(Ink.BOLD,"→",18)*.5,box.get_center().y,18,GOLD))

func open(result: Dictionary) -> void:
	_food = ModelPhoto.bait(GameState.selected_bait)
	super(result)

func _landed(i: int) -> void:
	if i==2 and book.won>0:
		Sfx.play_coin_drop()
	if i==CUTS.size() and book.record:
		Sfx.cue("toast_rare_fanfare",-15.)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color.WHITE)

func _draw_title() -> void:
	var words := "DAY %d · 오늘 광장 정산!!"%int(book.get("day",1))
	var px := 27
	_tag.draw_set_transform(TITLE*K,-.035)
	var box := Rect2(-maxf(185.,Comic.wide(Ink.BOLD,words,px)*.5+36.),-33.,0.,66.)
	box.size.x = -box.position.x*2.
	_tag.draw_rect(Rect2(box.position+Vector2(5,7),box.size),Color(Comic.BLACK,.9))
	_tag.draw_rect(box.grow(2.),Comic.BLACK)
	_tag.draw_rect(box,Color.WHITE)
	_tag.draw_rect(box.grow(-4.),Comic.BLACK)
	Comic.write(_tag,Ink.BOLD,words,-Comic.wide(Ink.BOLD,words,px)*.5,0.,px,GOLD)
	_tag.draw_set_transform(Vector2.ZERO)

func _fill(on: Control, i: int, u: float) -> void:
	match i:
		0: _draw_birds(on,u)
		1: _draw_won(on,u)
		2: _draw_rate(on,u)
		3: _draw_record(on,u)

## 효과음 스티커. 컷이 찍히자마자 그 위에 쾅 붙는다. 자리는 시안에 효과 글씨가 있는 곳이다.
func _noise(on: Control, i: int, art: Texture2D, middle: Vector2, side: float) -> void:
	var hit := clampf((_t-_comes(i)-SLAM*.7)/.15,0.,1.)
	if hit<=0.:
		return
	on.draw_set_transform(middle*K,0.,Vector2.ONE*lerpf(1.8,1.,Comic.back(hit)))
	on.draw_texture_rect(art,Comic.inside(art,Vector2.ZERO,side),false)
	on.draw_set_transform(Vector2.ZERO)

func _draw_birds(on: Control, u: float) -> void:
	Comic.tag(on,_box(Vector2(46,44),Vector2(214,88)),"오늘 모은 비둘기",15,Ink.YELLOW)
	Comic.stamp(on,PIGEON,Comic.inside(PIGEON,Vector2(624,203)*K,236.*K),Vector2(10,8))
	_noise(on,0,COO,Vector2(372,146),186.)
	_count(on,IncData.comma(int(lerpf(0.,book.birds,u)))+"마리",IncData.comma(book.birds)+"마리",Vector2(60,307),76,452.,Color.WHITE,u,15,Vector2(6,6))

func _draw_won(on: Control, u: float) -> void:
	Comic.tag(on,_box(Vector2(858,104),Vector2(970,147)),"오늘 수익",15,Ink.YELLOW)
	Comic.stamp(on,COIN,Comic.inside(COIN,Vector2(1280,170)*K,216.*K),Vector2(9,8))
	_noise(on,1,CHING,Vector2(1060,211),172.)
	_count(on,"+₩ "+IncData.comma(int(lerpf(0.,book.won,u))),"+₩ "+IncData.comma(book.won),Vector2(846,357),66,540.,PALE,u)
	if book.get("gift",0)>0 and u>=1.:
		Comic.write(on,Ink.BOLD,"갈매기가 물어 온 %s 포함"%IncData.fmt_won_short(book.gift),850.*K,304.*K,14,Color.WHITE,6)

func _draw_rate(on: Control, u: float) -> void:
	Comic.tag(on,_box(Vector2(46,442),Vector2(198,485)),"평균 유입 속도",15,Ink.YELLOW)
	if _food:
		Comic.stamp(on,_food,Comic.inside(_food,Vector2(446,580)*K,208.*K),Vector2(8,8))
	_noise(on,2,WHOOSH,Vector2(228,563),176.)
	var words := rate_text(lerpf(0.,book.rate,u)) if u<1. else rate_text(book.rate)
	var px := Comic.fit(Ink.NUMBER,rate_text(book.rate),66,330.*K)
	var w := Comic.shout(on,Ink.NUMBER,words,Vector2(58,703)*K,px,Comic.SKY,14,Vector2(5,5))
	Comic.shout(on,Ink.BOLD,"마리/초",Vector2(58.*K+w+14.,713.*K),30,Color.WHITE,9,Vector2(3,4))

static func rate_text(value: float) -> String:
	return "%.1f"%value if value<10. else IncData.comma(roundi(value)) if value<1_000_000. else IncData.fmt_num(roundi(value))

func _draw_record(on: Control, u: float) -> void:
	on.draw_rect(Rect2(Vector2(658,501)*K,Vector2(133,36)*K),Comic.BLACK)
	var chip := _box(Vector2(652,495),Vector2(787,532))
	on.draw_rect(chip,Comic.BLACK)
	on.draw_rect(chip.grow(-2.5),Comic.SKY)
	Comic.write(on,Ink.BOLD,"1일 최고 기록",chip.get_center().x-Comic.wide(Ink.BOLD,"1일 최고 기록",14)*.5,chip.get_center().y,14,Comic.BLACK)
	var pop := clampf((_t-_comes(3)-SLAM-COUNT*.55)/.16,0.,1.)
	if book.record and pop>0.:
		on.draw_set_transform(Vector2(865,512)*K,-.05,Vector2.ONE*lerpf(1.9,1.,Comic.back(pop)))
		Comic.tag(on,Rect2(-60,-16,120,32),"NEW RECORD!!",13,Color("#ef4444"),Color.WHITE,Comic.BLACK,2.5,Vector2(3,3))
		on.draw_set_transform(Vector2.ZERO)
	var top: int = maxi(book.birds,book.before)
	var shown := int(lerpf(book.before,top,u))
	var tail := Comic.wide(Ink.BOLD," / 10억",18)
	var px := Comic.fit(Ink.NUMBER,IncData.comma(top),36,330.*K)
	var x := 1374.*K-tail
	Comic.shout(on,Ink.NUMBER,IncData.comma(shown),Vector2(x-Comic.wide(Ink.NUMBER,IncData.comma(shown),px),516.*K),px,Color.WHITE,8,Vector2(3,3))
	Comic.write(on,Ink.BOLD," / 10억",x,521.*K,18,Color("#d5d9ea"),6)
	# 막대: 어제까지의 최고(파랑) 위로 오늘 자란 만큼(노랑)
	var bar := Rect2(BAR.position*K,BAR.size*K)
	Comic.fill(on,Comic.moved(Comic.slab(bar.grow(4.),5.),Vector2(4,5)),Comic.BLACK)
	Comic.fill(on,Comic.slab(bar.grow(4.),5.),Color.WHITE)
	Comic.band(on,bar,5.,0.,1.,Color("#0b0f22"))
	var old := Goal.progress(book.before)/9.
	var now := Goal.progress(lerpf(book.before,top,u) if top<1000 else exp(lerpf(log(maxf(1.,book.before)),log(top),u)))/9.
	Comic.band(on,bar,5.,0.,now,Ink.YELLOW)
	Comic.band(on,bar,5.,0.,old,Color("#3ab6fb"),Color("#16b3cf"))
	if now>old and old>0.:
		Comic.band(on,bar,5.,maxf(0.,old-.003),old+.002,Color.WHITE)
	# 설명 한 줄. 오른쪽에 맞춘다
	var words := caption(book)
	var size_now := 14
	var full := 0.
	for row: Array in words:
		full += Comic.wide(Ink.BOLD,row[0],size_now)
	var at := 1374.*K-full
	for row: Array in words:
		at += Comic.write(on,Ink.BOLD,row[0],at,597.*K,size_now,GOLD if row[1] else Color("#eef0fa"),4)

## 막대 아래의 한 줄: [글, 노랗게 쓸지]
static func caption(row: Dictionary) -> Array:
	const TAIL := "  (하루 10억 마리 달성 시 시장 항복!)"
	if row.before<=0:
		return [["첫날 기록! 내일은 더 많이 모아 봐요",true],[TAIL,false]]
	if not row.record:
		return [["최고 기록까지 %s마리 모자랐어요"%IncData.comma(maxi(1,row.before-row.birds+1)),true],[TAIL,false]]
	return [["어제까지 최고 %s마리 → "%IncData.comma(row.before),false],["오늘 %s 성장!"%growth(row.birds,row.before),true],[TAIL,false]]

## 얼마나 자랐는지: 열 배까지는 퍼센트로, 그 위로는 몇 배로
static func growth(now: int, before: int) -> String:
	var times := float(now)/maxf(1.,before)
	return "+%d%%"%maxi(1,roundi((times-1.)*100.)) if times<10. else "%s배"%IncData.comma(roundi(times))
