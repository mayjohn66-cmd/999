extends "res://scripts/ui/comic_page.gd"
## 10억 마리를 모은 뒤의 결과 (v7.7): 왼쪽 칸은 항복한 광장이 그대로 보이는 창이고, 오른쪽에 네 컷이 끼어든다.
## ① 최고 1일 기록  ② 걸린 일수  ③ 함께 사는 동물  ④ 번 돈과 뿌린 먹이, 그리고 첫 화면으로 가는 단추
## 시안: docs/references/ending_result_spec.png

const Goal = preload("res://scripts/ui/goal_bar.gd")
const EMPEROR: Texture2D = preload("res://assets/ui/icons/ico_pigeon_emperor.png")
const WATCH: Texture2D = preload("res://assets/ui/icons/ico_upg_rummage_cd.png")
const CAPYBARA: Texture2D = preload("res://assets/ui/icons/ico_animal_capybara.png")
const COIN: Texture2D = preload("res://assets/ui/ui_hud_coin.png")
const BREAD: Texture2D = preload("res://assets/ui/icons/ico_upg_bait_pieces.png")
const CUTS := [
	{"art":"blue","shape":[Vector2(844,19),Vector2(1420,19),Vector2(1420,227),Vector2(829,250)],"from":Vector2(1.,-.35)},
	{"art":"slate","shape":[Vector2(827,262),Vector2(1114,251),Vector2(1089,513),Vector2(810,523)],"from":Vector2(-.2,1.)},
	{"art":"orange","shape":[Vector2(1119,246),Vector2(1420,239),Vector2(1420,516),Vector2(1091,504)],"from":Vector2(1.,.15)},
	{"art":"navy","shape":[Vector2(809,540),Vector2(1420,524),Vector2(1420,790),Vector2(778,790)],"from":Vector2(.4,1.)},
]
const WINDOW := [Vector2(20,19),Vector2(836,19),Vector2(801,545),Vector2(770,790),Vector2(20,790)]
const OPEN := .30                 # 온 화면의 광장이 왼쪽 칸으로 오므라드는 시간
const CLEAR := Rect2(28,26,290,256)
const BUTTON := Rect2(822,693,568,69)
const SHEET := [Vector2(-60,-60),Vector2(1500,-60),Vector2(1500,870),Vector2(-60,870)]

func _ready() -> void:
	super()
	name = "ResultPage"
	lead = OPEN
	build(CUTS,CLEAR.get_center(),"타이틀로",BUTTON,24)

## 광장이 보이는 창. u가 0이면 온 화면이고 1이면 왼쪽 칸이다.
static func window(u: float) -> PackedVector2Array:
	var wide := [Vector2(-40,-40),Vector2(1480,-40),Vector2(1490,545),Vector2(1480,850),Vector2(-40,850)]
	var out := PackedVector2Array()
	for i in WINDOW.size():
		out.append((wide[i] as Vector2).lerp(WINDOW[i],u)*K)
	return out

## 창이 왼쪽 칸에 얼마나 다 들어왔는지 (0 ~ 1). 카메라도 같은 만큼 옮겨 간다.
func framed() -> float:
	var u := clampf(_t/OPEN,0.,1.)
	return 1.-pow(1.-u,3.)

func advance(delta: float) -> void:
	var moving := _t>=0. and _t<OPEN
	super(delta)
	if moving:
		queue_redraw()

## 하얀 만화지. 창 자리만 비워 둔다.
func _draw() -> void:
	var hole := window(framed())
	var page := _shape(SHEET)
	# 창의 다섯 모서리와 종이의 네 모서리를 잇는 조각들: 위 · 오른쪽 · 아래 · 왼쪽
	for piece: Array in [[page[0],page[1],hole[1],hole[0]],[page[1],page[2],hole[3],hole[2],hole[1]],[page[2],page[3],hole[4],hole[3]],[page[3],page[0],hole[0],hole[4]]]:
		draw_colored_polygon(PackedVector2Array(piece),Color.WHITE)
	# 먹선은 창 안쪽으로 두른다
	var inner := _inset(hole,5.5)
	for i in hole.size():
		var j := (i+1)%hole.size()
		draw_colored_polygon(PackedVector2Array([hole[i],hole[j],inner[j],inner[i]]),Comic.BLACK)
	for ring: PackedVector2Array in [hole,inner]:
		ring.append(ring[0])
		draw_polyline(ring,Comic.BLACK,1.,true)

## 꼭짓점 수를 그대로 두고 안쪽으로 by만큼 줄인 모양
static func _inset(points: PackedVector2Array, by: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := points.size()
	for i in n:
		var one := (points[i]-points[i-1 if i>0 else n-1]).normalized().orthogonal()*-1.
		var two := (points[(i+1)%n]-points[i]).normalized().orthogonal()*-1.
		var way := (one+two).normalized()
		out.append(points[i]+way*by/way.dot(one))
	return out

func _landed(i: int) -> void:
	if i==3:
		Sfx.play_coin_drop()
	if i==CUTS.size():
		Sfx.play_stinger_stamp(true)

## 도장처럼 찍히는 "CLEAR!"
func _draw_title() -> void:
	var art := Comic.sticker("clear")
	_tag.draw_texture_rect(art,Rect2(CLEAR.position*K,CLEAR.size*K),false)

func _fill(on: Control, i: int, u: float) -> void:
	match i:
		0: _draw_best(on,u)
		1: _draw_days(on,u)
		2: _draw_friends(on,u)
		3: _draw_total(on,u)

## 하루에 모은 가장 많은 비둘기와 가장 빨랐던 순간
func _draw_best(on: Control, u: float) -> void:
	Comic.tag(on,_box(Vector2(866,44),Vector2(989,77)),"최고 1일 기록",14,Ink.YELLOW,Comic.BLACK,Comic.BLACK,2.5,Vector2(4,4))
	Comic.stamp(on,EMPEROR,Comic.inside(EMPEROR,Vector2(1334,106)*K,172.*K),Vector2(9,7))
	var best: int = maxi(GameState.best,IncData.GOAL)
	var full := "%d억+"%(best/100_000_000)
	var words := full if u>=1. else IncData.fmt_num(int(lerpf(0.,best,u)))
	var w := _count(on,words,full,Vector2(866,132),80,300.,GOLD,u,15,Vector2(5,6))
	if u>=1.:
		Comic.shout(on,Ink.BOLD,"마리",Vector2(866.*K+w+18.,144.*K),33,Color.WHITE,9,Vector2(4,4))
	var fast := "최고 속도 "+Goal.rate_text(GameState.top_rate)
	var chip := Rect2(Vector2(865,193)*K,Vector2(Comic.wide(Ink.BOLD,fast,15)+46.,27))
	_chip(on,chip)
	Goal.bolt(on,chip.position+Vector2(19,13.5),9.5)
	Comic.write(on,Ink.BOLD,fast,chip.position.x+34.,chip.get_center().y,15,Comic.BLACK)

static func _chip(on: Control, box: Rect2) -> void:
	on.draw_rect(Rect2(box.position+Vector2(4,4),box.size),Comic.BLACK)
	on.draw_rect(box,Comic.BLACK)
	on.draw_rect(box.grow(-2.5),Comic.WHITE)

## 며칠이 걸렸는지, 실제로 논 시간은 얼마인지
func _draw_days(on: Control, u: float) -> void:
	Comic.tag(on,_box(Vector2(838,277),Vector2(931,309)),"걸린 일수",14,Ink.YELLOW,Comic.BLACK,Comic.BLACK,2.5,Vector2(4,4))
	Comic.stamp(on,WATCH,Comic.inside(WATCH,Vector2(1041,366)*K,104.*K),Vector2(6,5))
	var days: int = days_taken(book)
	_count(on,"%d일"%roundi(lerpf(0.,days,u)),"%d일"%days,Vector2(832,428),80,150.,Color.WHITE,u,15,Vector2(5,6))
	var words := play_time(GameState.play_seconds)
	var chip := Rect2(Vector2(829,471)*K,Vector2(Comic.wide(Ink.BOLD,words,15)+24.,27))
	_chip(on,chip)
	Comic.write(on,Ink.BOLD,words,chip.position.x+12.,chip.get_center().y,15,Comic.BLACK)

## 결과 장면을 보다가 껐다면 그날의 장부가 없다. 저장된 날짜는 이미 다음 날이다.
static func days_taken(row: Dictionary) -> int:
	return row.get("day",maxi(1,GameState.day-1))

static func play_time(seconds: float) -> String:
	var minutes := maxi(1,int(seconds/60.))
	return "%d시간 %d분"%[minutes/60,minutes%60] if minutes>=60 else "%d분"%minutes

func _draw_friends(on: Control, u: float) -> void:
	Comic.tag(on,_box(Vector2(1132,262),Vector2(1263,295)),"함께 사는 동물",14,Ink.YELLOW,Comic.BLACK,Comic.BLACK,2.5,Vector2(4,4))
	Comic.stamp(on,CAPYBARA,Comic.inside(CAPYBARA,Vector2(1346,363)*K,122.*K),Vector2(7,5))
	var here := GameState.companions.size()
	var w := _count(on,str(roundi(lerpf(0.,here,u))),str(here),Vector2(1121,441),78,90.,Color.WHITE,u,15,Vector2(5,6))
	Comic.shout(on,Ink.NUMBER,"/ %d"%IncData.companions().size(),Vector2(1121.*K+w+10.,452.*K),32,GOLD,9,Vector2(4,4))

func _draw_total(on: Control, u: float) -> void:
	for row: Array in [[Rect2(822,558,280,77),COIN,"총 번 돈","₩ "+IncData.fmt_num(roundi(lerpf(0.,GameState.money_earned,u))),GOLD],
			[Rect2(1109,558,281,77),BREAD,"총 뿌린 먹이",IncData.comma(roundi(lerpf(0.,GameState.count("throws"),u)))+"회",Color.WHITE]]:
		var box := Rect2((row[0] as Rect2).position*K,(row[0] as Rect2).size*K)
		Comic.panel(on,Comic.slab(box,8.),Color("#26284c"),Color.WHITE,2.5,Vector2(4,4))
		on.draw_texture_rect(row[1],Comic.inside(row[1],box.position+Vector2(40.,box.size.y*.5),42.),false)
		Comic.write(on,Ink.MEDIUM,row[2],box.position.x+67.,box.position.y+21.,14,Color("#a9b0bf"))
		Comic.write(on,Ink.BOLD,row[3],box.position.x+67.,box.position.y+44.,Comic.fit(Ink.BOLD,row[3],25,box.size.x-82.),row[4])
