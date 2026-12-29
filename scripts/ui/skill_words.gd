extends RefCounted
## 스킬 개조 12종에 적는 말.
## - 휴대폰의 "내 스펙": both() = 좋아지는 것과 아쉬운 것. 기획표(skill_mods.csv)의 upside_ko · downside_ko와 뜻은 같고, 처음 보는 사람도 아는 말로만
##   적는다 (ADR-039). 숫자는 규칙(IncData)에서 가져오므로, 규칙을 고치면 글도 따라 바뀐다.
## - 이웃이 권하는 만화 컷(npc_talk): told() = 기획표의 나레이션(narration_ko)을 그대로 쓰고, 아쉬운 곳은 분홍, 좋아지는 곳은 초록으로 칠한다.

## 묶음마다 알약의 바탕 · 테두리 · 글씨와 그림
const LOOK := {
	"throw": ["#fff1e2","#fdba74","#b8430c","icons/ico_upg_bait_charge"],
	"whistle": ["#e0f2fe","#7dd3fc","#04639a","ui_hud_whistle"],
	"dispenser": ["#e9f9ee","#8ce0aa","#17683c","icons/ico_auto_kiosk"],
	"orbital": ["#fef3c7","#fcd34d","#a14a08","icons/ico_tool_orbital_btn"],
}

## 나레이션에서 초록으로 칠할 곳: 좋아지는 것. 기획표의 글에 그대로 들어 있는 말이어야 한다 (시험이 확인한다)
const SHINE := {
	"mod_throw_minigun": "투척 속도 ×2.2배 & 홀드 자동 연사",
	"mod_throw_megaloaf": "거대 1덩어리로 합쳐져 광역 폭발(×2.2)!",
	"mod_throw_firework": "2차 빵가루 폭죽",
	"mod_whistle_symphony": "피버와 팝아트 무지개가 2배 오래",
	"mod_whistle_snap": "쿨타임 -65% 초고속 회전",
	"mod_whistle_coinrain": "500원 황금 동전이 비처럼",
	"mod_disp_overclock": "배급 속도를 ×1.8배로 폭주",
	"mod_disp_eco": "×2.1배 효율",
	"mod_disp_idleking": "모든 자동 살포기와 일하는 동물들이 ×1.6배",
	"mod_orbital_heavy": "초대형 바게트(×2.5배)",
	"mod_orbital_aura": "15초간 광장에 꽂혀 황금 오오라",
	"mod_orbital_triple": "중형 바게트가 구름 위에서 세 번 연달아",
}

## 나레이션을 글자마다 칠한 색과 함께 돌려준다: [글, 색]. 색은 글자마다 하나씩, 1이면 좋아지는 것, 2면 아쉬운 것, 0이면 그냥
## 나레이션은 늘 "아쉬운 것— 좋아지는 것"의 차례라, 첫머리에서 줄표까지가 아쉬운 것이다.
static func told(id: String) -> Array:
	var tale: String = IncData.get_mod(id).get("tale","")
	var ink := PackedByteArray()
	ink.resize(tale.length())
	var dash := tale.find("—")+1
	if dash>0 and dash<tale.length() and tale[dash]=="!":
		dash += 1
	for i in dash:
		ink[i] = 2
	var shine: String = SHINE.get(id,"")
	var from := tale.find(shine) if shine!="" else -1
	for i in shine.length() if from>=0 else 0:
		ink[from+i] = 1
	return [tale,ink]

## [좋아지는 것, 아쉬운 것]
static func both(id: String) -> Array[String]:
	match id:
		"mod_throw_minigun": return ["던지는 속도 %s! 누르고만 있으면 계속 던져요"%_times(IncData.MINIGUN_SPEED),"꾹 눌러 모아 던지기를 못 해요"]
		"mod_throw_megaloaf": return ["끝까지 모아 던지면 거대한 빵 한 덩어리! 비둘기 %s"%_times(IncData.MEGALOAF_BIRDS),"톡톡 던질 때는 %s 느려져요"%_part(IncData.MEGALOAF_SINGLE-1.)]
		"mod_throw_firework": return ["끝까지 모아 던지면 빵이 폭죽처럼 한 번 더 터져요! 비둘기 %s"%_times(IncData.FIREWORK_BIRDS),"모으는 시간이 %s 길어져요"%_part(IncData.FIREWORK_CHARGE-1.)]
		"mod_orbital_heavy": return ["바게트도 충격도 %s! 비둘기도 %s 와요"%[_times(IncData.HEAVY_BIRDS),_times(IncData.HEAVY_BIRDS)],"다시 부르기까지 %s 오래 걸려요"%_times(IncData.HEAVY_COOLDOWN)]
		"mod_orbital_aura": return ["%d초 동안 꽂혀서 황금빛을 뿜어요! 그동안 비둘기 · 동전 %s"%[int(IncData.AURA_SECONDS),_times(IncData.AURA)],"떨어질 때 오는 비둘기가 %s 줄어요"%_part(1.-IncData.AURA_HIT)]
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
