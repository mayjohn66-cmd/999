extends Control
## 스킬 개조 하나를 만화 컷 하나로 그린다. 12종마다 무슨 일이 벌어지는지 글을 읽지 않아도 보이게 한다.
## 배우는 assets/ui/comic의 그림이다: 게임 모델과 아이콘에 먹선을 두른 것 (만드는 법: tools/comic).
## 자리는 1280×720 화면의 픽셀로 적는다. 컷 1은 넓은 가로 컷, 컷 2 · 3은 그 아래 두 컷이고, 저마다 나레이션 박스가 가리는 곳은 비워 둔다.

## 컷의 바탕: 바탕색 · 밝은 줄 · 짙은 망점, 줄이 모이는 자리와 둘레에 비워 두는 만큼, 바람(있으면 집중선 대신 한쪽으로 흐른다), 나오는 배우들
const CUT := {
	"mod_throw_minigun": {"tone":Color("#ff7849"),"pale":Color("#ffdccb"),"deep":Color("#e4531f"),"at":Vector2(650,200),"open":190.,"wind":Vector2(.997,-.075),
		"uses":["arm","toast_a","toast_b","toast_c","bird0_up","bird0_mid","bird2_mid","bird2_up","burst_small","word_tadadak"]},
	"mod_throw_megaloaf": {"tone":Color("#ffcb2e"),"pale":Color("#fff3b8"),"deep":Color("#f29c12"),"at":Vector2(612,424),"open":112.,
		"uses":["burst_white","loaf","bird0_low","bird2_up","bird1_down","puff","word_kwaang"]},
	"mod_throw_firework": {"tone":Color("#38bdf8"),"pale":Color("#d8f3ff"),"deep":Color("#1583d4"),"at":Vector2(1030,420),"open":120.,
		"uses":["burst_fire","toast_a","croissant","morning","salt","soboro","toast_b","bird0_up","bird1_mid","word_peong"]},
	"mod_whistle_symphony": {"tone":Color("#ff7fb0"),"pale":Color("#ffe0ec"),"deep":Color("#ea4483"),"at":Vector2(560,215),"open":190.,"wind":Vector2(.998,.06),
		"uses":["whistle","note_one","note_two","bird1_mid","bird7_mid","spark","word_ppiik"]},
	"mod_whistle_snap": {"tone":Color("#ffd23f"),"pale":Color("#fff6c9"),"deep":Color("#f2a213"),"at":Vector2(604,430),"open":96.,
		"uses":["whistle","bolt","bird0_mid","bird2_mid","bird4_mid","bird1_mid","burst_white","word_ppik"]},
	"mod_whistle_coinrain": {"tone":Color("#8b6cf6"),"pale":Color("#ded4ff"),"deep":Color("#5f3fd6"),"at":Vector2(1030,560),"open":190.,"wind":Vector2(-.26,.966),
		"uses":["coin","note_one","note_two","bird0_up","bird2_up","spark","word_jjallang"]},
	"mod_disp_overclock": {"tone":Color("#ff5b45"),"pale":Color("#ffd2c2"),"deep":Color("#d72c22"),"at":Vector2(600,205),"open":170.,"wind":Vector2(.999,.03),
		"uses":["turret","burst_fire","burst_small","puff","toast_a","toast_b","toast_c","croissant","bird0_up","bird2_mid","word_buang"]},
	"mod_disp_eco": {"tone":Color("#58cf83"),"pale":Color("#dcffe4"),"deep":Color("#259a55"),"at":Vector2(612,438),"open":104.,
		"uses":["burst_white","toast_c","bird0_stand","bird0_peck","bird2_stand","spark","word_ureureu"]},
	"mod_disp_idleking": {"tone":Color("#ffc93c"),"pale":Color("#fff4c4"),"deep":Color("#f09a16"),"at":Vector2(1030,440),"open":130.,
		"uses":["bird4_stand","sprinkler","kiosk","catapult","cat","rat","toast_a","croissant","spark","word_cheok"]},
	"mod_orbital_heavy": {"tone":Color("#6b56ee"),"pale":Color("#cfc6ff"),"deep":Color("#4330bb"),"at":Vector2(820,270),"open":170.,"wind":Vector2(.80,.60),
		"uses":["hall","baguette","burst_fire","burst_white","puff","bird0_low","bird2_up","word_kugung"]},
	"mod_orbital_aura": {"tone":Color("#ff6a9b"),"pale":Color("#ffe88a"),"deep":Color("#e23a74"),"at":Vector2(612,430),"open":70.,
		"uses":["baguette","puff","spark","coin","bird0_stand","bird2_stand","bird0_up","burst_white","word_beonjjeok"]},
	"mod_orbital_triple": {"tone":Color("#4cc4fb"),"pale":Color("#e0f6ff"),"deep":Color("#1c8fd8"),"at":Vector2(1030,300),"open":170.,"wind":Vector2(-.42,.907),
		"uses":["baguette","cloud","burst_small","word_kwang"]},
}
const RAINBOW: Array[Color] = [Color("#ff5a5f"),Color("#ffa630"),Color("#ffe45c"),Color("#5fd68b"),Color("#4aa8ff")]
const INK := Color("#0e0e12")
const GOLD := Color("#ffd648")

var id := ""
var clock := 0.0                  # 그림이 움직이는 시계. 가리키는 컷은 빨리 간다
var art := {}                     # 그림 이름 → 그림 (npc_talk가 미리 읽어 둔 것)

func _draw() -> void:
	if CUT.has(id):
		call("_"+id.trim_prefix("mod_"))
		draw_set_transform(Vector2.ZERO)

## 그림 하나를 가운데 자리 · 너비 · 기울기(도)로 놓는다
func _put(what: String, at: Vector2, wide: float, turn := 0., flip := false, tint := Color.WHITE) -> void:
	var tex: Texture2D = art["comic/"+what]
	var size := Vector2(wide,wide*tex.get_height()/tex.get_width())
	draw_set_transform(at,deg_to_rad(turn),Vector2(-1. if flip else 1.,1.))
	draw_texture_rect(tex,Rect2(-size*.5,size),false,tint)

## 0 ~ 1. 자리와 순서마다 늘 같은 값
static func _rand(n: float) -> float:
	return fposmod(sin(n*127.1+3.7)*43758.5453,1.)

## 만화처럼 뚝뚝 끊기는 떨림
func _shake(k: float, much: float, fps := 12.) -> Vector2:
	var n := floorf(clock*fps)
	return Vector2(_rand(n+k*17.)-.5,_rand(n*1.7+k*31.)-.5)*2.*much

## 천천히 오르내리기
func _bob(k: float, much: float, rate := 3.2) -> float:
	return sin(clock*rate+k*1.9)*much

## 폴짝 뛰기: 0(바닥) ~ 1
func _hop(k: float, rate := 1.5) -> float:
	return absf(sin((clock*rate+_rand(k))*PI))

## 날갯짓하는 새. frames를 번갈아 보여 준다
func _bird(frames: Array, k: float, at: Vector2, wide: float, turn := 0., flip := false) -> void:
	_put(frames[int(clock*7.+k*1.3)%frames.size()],at+Vector2(0,_bob(k,3.,5.)),wide,turn,flip)

# ---------------------------------------------------------------------------
# 던지기
# ---------------------------------------------------------------------------
func _throw_minigun() -> void:
	# 손끝에서 빵이 부챗살처럼 쏟아져 나간다
	for k in 24:
		var lane := k*3%4
		var f := fposmod(clock*.9+k/24.,1.)
		var x := lerpf(664.,1290.,f)
		var y := lerpf(212.,[128.,206.,238.,272.][lane],minf(1.,f*2.6))-sin(f*PI)*6.
		_put(["toast_a","toast_c","toast_b"][k%3],Vector2(x,y),lerpf(40.,76.,minf(1.,f*2.4)),f*520.+k*70.)
	_bird(["bird0_up","bird0_mid"],0.,Vector2(1164,266),108.,-8.,true)
	_bird(["bird2_mid","bird2_up"],1.,Vector2(962,276),104.,-10.,true)
	# 하도 빨라서 여럿으로 보이는 손목
	var beat := int(floorf(clock*16.))
	var fan := [-34.,-17.,16.,31.]
	for k in fan.size():
		_arm(fan[k]+_shake(k,3.,16.).x,.30+.12*float((beat+k)%2))
	_arm([-6.,5.,-1.][beat%3],1.)
	_put("burst_small",Vector2(667,214)+_shake(9.,3.,16.),70.,beat*41.)
	_put("word_tadadak",Vector2(660,96)+_shake(5.,1.6),262.,-5.)

## 팔꿈치를 축으로 돌린 팔
func _arm(turn: float, a: float) -> void:
	var tex: Texture2D = art["comic/arm"]
	var wide := 262.
	draw_set_transform(Vector2(452,318),deg_to_rad(turn))
	draw_texture_rect(tex,Rect2(-26.,-142.,wide,wide*tex.get_height()/tex.get_width()),false,Color(1,1,1,a))

func _throw_megaloaf() -> void:
	var beat := _shake(1.,1.,10.).x
	_put("burst_white",Vector2(612,430),346.+10.*beat,2.*beat)
	_bird(["bird0_low"],0.,Vector2(448,424)+Vector2(-_hop(1.)*6.,0),84.,-24.)
	_bird(["bird1_down"],1.,Vector2(781,392)+Vector2(_hop(2.)*6.,0),84.,20.,true)
	_bird(["bird2_up"],2.,Vector2(470,494),76.,-10.)
	_put("loaf",Vector2(606,425)+_shake(3.,1.4),206.*(1.+.03*sin(clock*9.)),-7.)
	_put("puff",Vector2(516,500),82.)
	_put("puff",Vector2(690,506),70.,0.,true)
	_put("word_kwaang",Vector2(740,462)+_shake(5.,1.6),142.,-7.)

func _throw_firework() -> void:
	var c := Vector2(1030,418)
	var kinds := ["toast_a","croissant","morning","salt","toast_b","soboro","croissant","morning","salt","toast_a"]
	for k in kinds.size():
		var a := TAU*(k+.35)/kinds.size()
		var f := fposmod(clock*.55+_rand(k)*.35,1.)
		var r := lerpf(.42,1.12,1.-pow(1.-f,2.2))
		var to := c+Vector2(cos(a)*168.,sin(a)*98.)*r
		var from := c+Vector2(cos(a)*62.,sin(a)*40.)
		draw_set_transform(Vector2.ZERO)
		draw_line(from,to,INK,4.5,true)
		draw_line(from,to,Color("#fff3b0"),1.6,true)
		_put(kinds[k],to,lerpf(34.,50.,f),f*300.+k*50.)
	_bird(["bird0_up"],0.,Vector2(866,484),80.,6.)
	_bird(["bird1_mid"],1.,Vector2(1190,480),84.,-8.,true)
	_put("burst_fire",c,206.+_shake(2.,7.,10.).x,_shake(4.,4.,10.).y)
	_put("word_peong",c+_shake(5.,1.6),112.,-7.)

# ---------------------------------------------------------------------------
# 휘파람
# ---------------------------------------------------------------------------
## 무지개 오선이 물결치는 자리. x가 가면 y가 어디인지
func _staff(x: float) -> float:
	var u := clampf((x-600.)/640.,0.,1.)
	return lerpf(214.,170.,smoothstep(586.,700.,x))+92.*smoothstep(.12,.55,u)+sin(u*8.-clock*4.2)*lerpf(0.,20.,minf(1.,u*2.5))

func _whistle_symphony() -> void:
	draw_set_transform(Vector2.ZERO)
	const GAP := 11.
	var lines: Array[PackedVector2Array] = []
	for k in RAINBOW.size():
		var pts := PackedVector2Array()
		for i in 48:
			var x := 572.+i*14.
			pts.append(Vector2(x,_staff(x)+(k-2.)*GAP*lerpf(.5,1.,minf(1.,i/12.))))
		lines.append(pts)
	for pts in lines:
		draw_polyline(pts,INK,17.,true)
	for k in lines.size():
		draw_polyline(lines[k],RAINBOW[k],9.,true)
	for k in 6:
		var f := fposmod(clock*.16+k/6.,1.)
		var x := lerpf(640.,1250.,f)
		_put(["note_two","note_one"][k%2],Vector2(x,_staff(x)-26.+_bob(k,5.,6.)),[64.,44.][k%2]*lerpf(.7,1.1,minf(1.,f*3.)),_bob(k,12.,4.),false,RAINBOW[(k*2+1)%5].lerp(Color.WHITE,.25))
	_bird(["bird7_mid"],1.,Vector2(1010,_staff(1010.)-6.),106.,-6.)
	_bird(["bird1_mid"],2.,Vector2(1164,_staff(1164.)+4.),96.,5.)
	_put("whistle",Vector2(576,240)+_shake(3.,1.2),190.,-14.+_bob(0.,2.,8.),true)
	_put("spark",Vector2(770,132),32.*(.6+.4*_hop(3.)),0.,false,Color.WHITE)
	_put("word_ppiik",Vector2(664,100)+_shake(5.,1.4),330.,-4.)

func _whistle_snap() -> void:
	# 사방에서 와락 몰려든다
	for row: Array in [[-1,.0,384.,"bird0_mid"],[-1,.33,482.,"bird2_mid"],[-1,.66,436.,"bird4_mid"],[1,.15,362.,"bird0_mid"],[1,.48,484.,"bird1_mid"],[1,.81,452.,"bird2_mid"]]:
		var f := fposmod(clock*.8+row[1],1.)
		var x := 604.+float(row[0])*lerpf(260.,132.,1.-pow(1.-f,2.))
		_put(row[3],Vector2(x,lerpf(row[2],436.,f*.25)),lerpf(70.,98.,f),float(row[0])*-6.+_shake(row[1]*9.,3.).x,row[0]>0)
	_put("burst_white",Vector2(590,430),236.+_shake(1.,6.,10.).x)
	_put("bolt",Vector2(494,386)+_shake(6.,2.),42.,18.)
	_put("bolt",Vector2(664,478)+_shake(7.,2.),36.,14.,true)
	_put("whistle",Vector2(578,436)+_shake(3.,2.2),150.,4.+_shake(4.,3.).x)
	_put("word_ppik",Vector2(712,406)+_shake(5.,2.),136.,-8.)

func _whistle_coinrain() -> void:
	_rain(0,17)
	_bird(["bird0_up"],0.,Vector2(1040,466),122.,-4.)
	_bird(["bird2_up"],1.,Vector2(1168,482),94.,8.,true)
	_rain(17,30)
	_put("spark",Vector2(972,430),28.*(.5+.5*_hop(1.)),0.,false,Color("#fff6b0"))
	_put("spark",Vector2(1112,372),34.*(.5+.5*_hop(2.)),0.,false,Color("#fff6b0"))
	_put("word_jjallang",Vector2(938,372)+Vector2(0,_bob(4.,3.)),176.,-7.)

## 동전 넷에 음표 하나꼴로 비스듬히 쏟아진다
func _rain(from: int, to: int) -> void:
	for k in range(from,to):
		var f := fposmod(clock*.46*lerpf(.8,1.3,_rand(k*3.1))+_rand(k),1.)
		var at := Vector2(lerpf(846.,1284.,fposmod(k*.618,1.))-f*58.,lerpf(296.,532.,f))
		if k%5==3:
			_put(["note_one","note_two"][k/5%2],at,[34.,46.][k/5%2],_bob(k,16.,5.),false,GOLD)
		else:
			_coin(at,lerpf(34.,52.,_rand(k*7.)),maxf(.22,absf(cos(clock*5.+k*1.7))),_rand(k)*24.-12.)

func _coin(at: Vector2, wide: float, spin: float, turn: float) -> void:
	draw_set_transform(at,deg_to_rad(turn),Vector2(spin,1.))
	draw_texture_rect(art["comic/coin"],Rect2(-wide*.5,-wide*.5,wide,wide),false)

# ---------------------------------------------------------------------------
# 자동 살포기
# ---------------------------------------------------------------------------
func _disp_overclock() -> void:
	for k in 18:
		var f := fposmod(clock*1.1+k/18.,1.)
		var x := lerpf(700.,1300.,f)
		var y := lerpf(206.,[150.,236.,286.,262.][k%4],minf(1.,f*3.))
		_put(["toast_a","croissant","toast_c","toast_b"][(k*3)%4],Vector2(x,y),lerpf(36.,72.,minf(1.,f*2.4)),f*600.+k*80.)
	_bird(["bird2_mid","bird0_up"],0.,Vector2(1166,262),98.,-10.,true)
	_put("burst_fire",Vector2(566,214)+_shake(1.,3.),312.+_shake(2.,10.).x,-4.)
	for k in 4:
		var f := fposmod(clock*.8+k*.25,1.)
		_put("puff",Vector2(lerpf(520.,424.,f),lerpf(276.,176.,f)),lerpf(34.,96.,f),k*70.,false,Color(1,1,1,1.-f*f))
	_put("turret",Vector2(588,214)+_shake(3.,3.2,16.),214.,_shake(4.,2.,16.).x,true)
	_put("burst_small",Vector2(704,206)+_shake(6.,3.,16.),86.+_shake(7.,12.,16.).x,floorf(clock*16.)*37.)
	_put("word_buang",Vector2(672,92)+_shake(5.,2.),300.,-4.)

func _disp_eco() -> void:
	var c := Vector2(612,436)
	_put("burst_white",c+Vector2(0,-4),226.+_bob(0.,5.,6.))
	# 뒷줄
	for k in 5:
		_put(["bird0_stand","bird2_stand","bird0_stand","bird2_stand","bird0_stand"][k],Vector2(432.+k*88.,410.-_hop(k)*12.-absf(k-2.)*3.),66.,0.,k>2)
	_put("toast_c",c+Vector2(0,2.+_bob(1.,3.)),92.,-8.+_bob(2.,4.))
	_put("spark",c+Vector2(-62,-34),30.*(.5+.5*_hop(5.)),0.,false,Color("#fff6b0"))
	_put("spark",c+Vector2(64,-18),24.*(.5+.5*_hop(8.)),0.,false,Color("#fff6b0"))
	# 앞줄: 빵 하나를 둘러싸고 와글와글
	for k in 6:
		var x := 424.+k*74.+(18. if k>2 else 0.)
		var near := k in [2,3]
		_put("bird0_peck" if near else ["bird0_stand","bird2_stand"][k%2],Vector2(x,482.-_hop(k+7.)*(4. if near else 14.)),104. if near else 84.,0.,k>2)
	_put("word_ureureu",Vector2(716,372)+_shake(5.,1.6),168.,-6.)

func _disp_idleking() -> void:
	_put("sprinkler",Vector2(884,424)+_shake(1.,1.2),92.,_bob(1.,3.,7.))
	_put("kiosk",Vector2(1176,404)+_shake(2.,1.),94.)
	_put("catapult",Vector2(1104,440)+_shake(3.,1.),96.,_bob(3.,3.,7.),true)
	# 기계가 알아서 빵을 뿌린다
	for k in 7:
		var f := fposmod(clock*.6+k/7.,1.)
		var from: Vector2 = [Vector2(884,372),Vector2(1090,396),Vector2(1160,420)][k%3]
		var to := from+Vector2([-1.,-.4,-1.2,.9][k%4]*70.,20.)
		_put(["toast_a","croissant"][k%2],from.lerp(to,f)+Vector2(0,-sin(f*PI)*62.),32.,f*400.)
	_put("cat",Vector2(944,474)+Vector2(_bob(4.,5.),-_hop(4.,2.)*6.),80.,_bob(5.,3.,7.))
	_put("rat",Vector2(1136,488)+Vector2(_bob(6.,5.),-_hop(6.,2.4)*5.),70.,0.,false)
	# 팔짱 끼고 구경만 하는 사장
	_put("bird4_stand",Vector2(1036,446+_bob(0.,2.,2.4)),176.,_bob(1.,1.6,2.4))
	_put("spark",Vector2(1112,408),26.*(.4+.6*_hop(1.,.8)),0.,false,Color.WHITE)
	_put("word_cheok",Vector2(930,362)+_shake(5.,1.4),158.,-5.)

# ---------------------------------------------------------------------------
# 궤도 바게트
# ---------------------------------------------------------------------------
func _orbital_heavy() -> void:
	_put("hall",Vector2(978,280)+_shake(1.,2.6,16.),330.,_shake(2.,.8,16.).x)
	_put("puff",Vector2(842,316),104.)
	_put("puff",Vector2(1118,304),92.,0.,true)
	_bird(["bird0_low"],0.,Vector2(1178,256),86.,14.,true)
	_bird(["bird2_up"],1.,Vector2(884,240),62.,-16.)
	var drop := Vector2(.80,.60)*_bob(0.,5.,14.)
	_put("burst_fire",Vector2(500,48)+drop,250.,37.)
	_put("burst_fire",Vector2(574,104)+drop+_shake(4.,3.),230.,37.+_shake(5.,4.).x)
	_put("burst_white",Vector2(812,276)+_shake(3.,2.),176.,10.)
	_put("baguette",Vector2(660,164)+drop,440.,35.)
	_put("word_kugung",Vector2(648,290)+_shake(6.,2.,16.),204.,-4.)

func _orbital_aura() -> void:
	# 바게트에서 물결처럼 번지는 황금 고리
	for k in 3:
		var f := fposmod(clock*.45+k/3.,1.)
		draw_set_transform(Vector2(612,474),0.,Vector2(1.,.34))
		draw_arc(Vector2.ZERO,lerpf(50.,262.,f),0.,TAU,64,Color(1.,.93,.45,1.-f*f),lerpf(20.,7.,f),true)
	_bird(["bird0_stand"],0.,Vector2(458,470-_hop(1.)*8.),84.)
	_bird(["bird2_stand"],1.,Vector2(772,466-_hop(2.)*8.),86.,0.,true)
	_bird(["bird0_up"],2.,Vector2(526,478-_hop(3.)*10.),70.)
	_put("burst_white",Vector2(612,404),196.+_bob(1.,8.,5.),clock*14.,false,Color("#fff1a0"))
	_put("baguette",Vector2(612,418),252.,-83.+_bob(0.,.8,9.))
	_put("puff",Vector2(576,506),92.)
	_put("puff",Vector2(652,508),84.,0.,true)
	for k in 6:
		var f := fposmod(clock*.5+_rand(k),1.)
		var x := 612.+(_rand(k*5.)-.5)*330.
		if k%3==0:
			_coin(Vector2(x,lerpf(500.,350.,f)),30.,maxf(.2,absf(cos(clock*5.+k))),0.)
		else:
			_put("spark",Vector2(x,lerpf(500.,346.,f)),34.*sin(f*PI),0.,false,Color("#fffbd0"))
	_put("word_beonjjeok",Vector2(728,380)+_shake(5.,1.4),144.,-7.)

func _orbital_triple() -> void:
	const WAY := Vector2(-.42,.907)
	for k in 3:
		var foot := Vector2(884.+k*132.,492.)
		var f := fposmod(clock*.7-k*.22,1.)                 # 떨어져서 터지고, 다음 것이 이어진다
		var fall := minf(1.,f/.40)
		var gone := smoothstep(.78,.96,f)
		var at := foot-WAY*(lerpf(168.,62.,fall*fall)-gone*170.)          # 박힌 뒤에는 나레이션 박스 뒤로 가라앉는다
		_put("baguette",at+(_shake(k,2.) if fall>=1. else Vector2.ZERO),196.,115.)
		if fall>=1. and gone<.98:
			var puff := clampf((f-.40)/.10,0.,1.)*(1.-gone)
			_put("burst_small",foot+Vector2(-2,-8),lerpf(30.,132.,puff),k*50.)
			_put("word_kwang",foot+Vector2(20,-44)+_shake(k+4.,1.6),lerpf(16.,92.,puff),-8.)
	for k in 3:
		_put("cloud",Vector2([896.,1050.,1200.][k]+_bob(k,5.,1.3),[348.,334.,344.][k]),[150.,178.,150.][k],0.,k==1)
