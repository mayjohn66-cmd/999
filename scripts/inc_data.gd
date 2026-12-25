extends RefCounted
class_name IncData

## ============================================================================
## 빌리전 v5.5 데이터 (ADR-042 · ADR-043 · ADR-044)
## 광장 한 곳에서 새 10억 마리를 모은다. 숫자를 바꾸려면 이 파일만 고치면 된다.
## 진행 속도 확인: godot --headless --path . -s res://tools/balance_sim.gd
## ============================================================================

const GOAL := 1_000_000_000

const SPECIES_IDS: Array[String] = ["pigeon", "sparrow", "crow", "seagull"]
const SPECIES := {
	"pigeon": {"name": "비둘기", "color": Color("#9ec1de")},
	"sparrow": {"name": "참새", "color": Color("#c88a55")},
	"crow": {"name": "까마귀", "color": Color("#4a5163")},
	"seagull": {"name": "갈매기", "color": Color("#f1f5f9")},
}
const FAMILY_NAMES := {"bread": "빵", "snack": "과자", "feed": "별미"}

## ----------------------------------------------------------------------------
## 1. 먹이 18종
##    price = 한 묶음 값, clicks = 한 묶음으로 던지는 횟수 (size의 배수)
##    birds / coin = 한 번 던질 때 오는 새와 떨어지는 동전 (배율 전)
##    mix = 비둘기 : 참새 : 까마귀 : 갈매기, stage = 마일스톤 몇 개를 지나면 열리는지
## ----------------------------------------------------------------------------
const BAITS: Array[Dictionary] = [
	{"id": "bread_white", "family": "bread", "size": 1, "stage": 0, "price": 400, "clicks": 10, "birds": 5, "coin": 100, "mix": [7, 3, 0, 0],
		"name": "식빵", "unit": "봉지", "color": Color("#f3dfb5"), "flavor": "공원 하면 역시 식빵이죠."},
	{"id": "bread_morning", "family": "bread", "size": 1, "stage": 1, "price": 600, "clicks": 10, "birds": 6, "coin": 150, "mix": [3, 7, 0, 0],
		"name": "모닝빵", "unit": "봉지", "color": Color("#ffe7a8"), "flavor": "동글동글해서 참새가 먼저 찾아요."},
	{"id": "bread_salt", "family": "bread", "size": 2, "stage": 1, "price": 1500, "clicks": 10, "birds": 8, "coin": 300, "mix": [9, 1, 0, 0],
		"name": "소금빵", "unit": "봉지", "color": Color("#f4b942"), "flavor": "버터 냄새에 비둘기가 줄을 서요."},
	{"id": "bread_soboro", "family": "bread", "size": 2, "stage": 2, "price": 1500, "clicks": 10, "birds": 9, "coin": 310, "mix": [2, 8, 0, 0],
		"name": "소보로빵", "unit": "봉지", "color": Color("#c7813a"), "flavor": "부스러기를 털면 참새가 우르르."},
	{"id": "snack_shrimp", "family": "snack", "size": 1, "stage": 2, "price": 900, "clicks": 10, "birds": 9, "coin": 220, "mix": [1, 1, 2, 6],
		"name": "새우깡", "unit": "상자", "color": Color("#f7a072"), "flavor": "강변 갈매기가 여기까지 날아와요."},
	{"id": "bread_croissant", "family": "bread", "size": 1, "stage": 3, "price": 900, "clicks": 10, "birds": 11, "coin": 260, "mix": [6, 4, 0, 0],
		"name": "크루아상", "unit": "봉지", "color": Color("#e0a04c"), "flavor": "결이 바삭해서 부스러기가 많아요."},
	{"id": "bread_garlic", "family": "bread", "size": 1, "stage": 3, "price": 1000, "clicks": 10, "birds": 12, "coin": 280, "mix": [7, 1, 2, 0],
		"name": "마늘빵", "unit": "봉지", "color": Color("#d9b04a"), "flavor": "냄새가 멀리 가서 까마귀도 와요."},
	{"id": "snack_chips", "family": "snack", "size": 2, "stage": 3, "price": 2800, "clicks": 10, "birds": 15, "coin": 560, "mix": [1, 1, 5, 3],
		"name": "감자칩", "unit": "상자", "color": Color("#ffe066"), "flavor": "바스락 소리에 까마귀가 돌아봐요."},
	{"id": "bread_redbean", "family": "bread", "size": 2, "stage": 4, "price": 1700, "clicks": 10, "birds": 16, "coin": 430, "mix": [6, 2, 2, 0],
		"name": "단팥빵", "unit": "봉지", "color": Color("#8a4b32"), "flavor": "팥이 꽉 차서 배부르게 먹고 가요."},
	{"id": "bread_twist", "family": "bread", "size": 2, "stage": 4, "price": 1800, "clicks": 10, "birds": 17, "coin": 450, "mix": [4, 5, 0, 1],
		"name": "꽈배기", "unit": "봉지", "color": Color("#dfa865"), "flavor": "설탕 가루까지 싹싹 주워 먹어요."},
	{"id": "feed_cheese", "family": "feed", "size": 2, "stage": 4, "price": 2800, "clicks": 10, "birds": 18, "coin": 640, "mix": [2, 1, 6, 1],
		"name": "치즈", "unit": "상자", "color": Color("#ffd166"), "flavor": "까마귀가 반짝이는 걸 물고 와요."},
	{"id": "feed_kibble", "family": "feed", "size": 1, "stage": 5, "price": 900, "clicks": 10, "birds": 13, "coin": 300, "mix": [2, 1, 6, 1],
		"name": "길냥이 사료", "unit": "봉지", "color": Color("#b07d62"), "flavor": "한 움큼에 까마귀가 모여들어요."},
	{"id": "bread_baguette", "family": "bread", "size": 3, "stage": 5, "price": 4200, "clicks": 12, "birds": 24, "coin": 850, "mix": [8, 2, 0, 0],
		"name": "바게트", "unit": "묶음", "color": Color("#d9822b"), "flavor": "뚝뚝 꺾어서 세 번 던져요."},
	{"id": "bread_castella", "family": "bread", "size": 3, "stage": 5, "price": 4400, "clicks": 12, "birds": 27, "coin": 900, "mix": [5, 5, 0, 0],
		"name": "카스테라", "unit": "상자", "color": Color("#f6d365"), "flavor": "폭신해서 다 같이 나눠 먹어요."},
	{"id": "snack_popcorn", "family": "snack", "size": 3, "stage": 5, "price": 6200, "clicks": 12, "birds": 30, "coin": 1150, "mix": [1, 3, 1, 5],
		"name": "강냉이", "unit": "자루", "color": Color("#fff3b0"), "flavor": "한 자루면 광장이 하얗게 돼요."},
	{"id": "bread_pizza", "family": "bread", "size": 3, "stage": 6, "price": 4600, "clicks": 12, "birds": 34, "coin": 1050, "mix": [3, 2, 2, 3],
		"name": "피자빵", "unit": "상자", "color": Color("#e76f51"), "flavor": "네 종류 새가 다 좋아해요."},
	{"id": "feed_tuna", "family": "feed", "size": 3, "stage": 6, "price": 6500, "clicks": 12, "birds": 36, "coin": 1350, "mix": [1, 0, 3, 6],
		"name": "참치캔", "unit": "상자", "color": Color("#4ea8de"), "flavor": "뚜껑 따는 소리에 갈매기 떼가 떠요."},
	{"id": "bread_loaf", "family": "bread", "size": 3, "stage": 7, "price": 4800, "clicks": 12, "birds": 46, "coin": 1500, "mix": [6, 3, 1, 0],
		"name": "대왕 통식빵", "unit": "상자", "color": Color("#f0c987"), "flavor": "한 덩이가 주먹만 해요."},
]
const START_BAIT := "bread_white"
const START_STOCK := 10

## ----------------------------------------------------------------------------
## 2. 마일스톤 9단계: 입소문 배율 · 광장 변화 · 새 먹이와 도우미
##    배율은 부지런한 플레이 약 50분, 느긋한 플레이 약 80분에 10억 마리가 되도록 맞췄다.
## ----------------------------------------------------------------------------
const MILESTONES: Array[Dictionary] = [
	{"at": 50, "hype": 3.0, "look": "sign", "title": "비둘기 맛집 간판이 섰어요",
		"news": "새들 사이에 빵 맛집 소문이 났습니다."},
	{"at": 500, "hype": 5.0, "look": "banner", "title": "구청에 축하 현수막이 걸렸어요",
		"news": "구청 직원: \"저기... 새 500마리랑 뭐 하시는 거예요?\""},
	{"at": 5_000, "hype": 9.0, "look": "statue", "title": "비둘기 동상이 섰어요",
		"news": "경비실: \"정문 앞이 안 보입니다!\""},
	{"at": 50_000, "hype": 15.0, "look": "bunting", "title": "광장에 축제 깃발이 걸렸어요",
		"news": "구포 뉴스: \"광장 바닥이 새로 덮였습니다.\""},
	{"at": 500_000, "hype": 30.0, "look": "sky", "title": "하늘에 커다란 풍선이 떴어요",
		"news": "재난문자: \"[한울시] 구포구 상공 새 떼 주의\""},
	{"at": 5_000_000, "hype": 70.0, "look": "crest", "title": "구청 휘장이 비둘기로 바뀌었어요",
		"news": "민원실장: \"민원 창구가 새 소리로 안 들립니다!\""},
	{"at": 50_000_000, "hype": 250.0, "look": "gold", "title": "비둘기 동상이 황금이 됐어요",
		"news": "한울시청: \"시 전체가 날갯짓 소리로 울립니다!\""},
	{"at": 250_000_000, "hype": 900.0, "look": "mayor", "title": "구청장이 발코니로 뛰어나왔어요",
		"news": "구청장: \"제발 말로 합시다, 말로!\""},
	{"at": GOAL, "hype": 1_000_000.0, "look": "surrender", "title": "구청장이 항복했어요",
		"news": "구포구청이 새들의 것이 됐습니다."},
]

## ----------------------------------------------------------------------------
## 3. 도우미: 쥐는 먹이를 던지고 고양이는 동전을 줍는다 (10억 마리에는 들어가지 않는다)
##    쥐가 던지는 먹이는 공짜다. 값은 한 단계 오를 때마다 HELPER_GROW배.
## ----------------------------------------------------------------------------
const HELPER_GROW := 1.75
const RAT_SHARE := .5            # 쥐가 한 번 던지면 사람이 던진 것의 절반만큼 온다
const RAT_LEVEL := .20           # 단계마다 새와 동전 +20%
const HELPERS: Array[Dictionary] = [
	{"id": "rat_base", "kind": "rat", "stage": 1, "price": 1200, "every": 3.0, "baits": ["bread_white"],
		"name": "골목 시궁쥐", "job": "3초마다 식빵을 던져요", "color": Color("#8d99ae")},
	{"id": "cat_base", "kind": "cat", "stage": 2, "price": 2500,
		"name": "고등어 길냥이", "job": "떨어진 동전을 주워 와요", "color": Color("#adb5bd")},
	{"id": "rat_hamster", "kind": "rat", "stage": 3, "price": 8000, "every": 2.0, "baits": ["bread_soboro", "snack_shrimp"],
		"name": "골든햄스터", "job": "2초마다 소보로와 과자를 던져요", "color": Color("#f4a261")},
	{"id": "cat_cheese", "kind": "cat", "stage": 3, "price": 15000,
		"name": "치즈태비 뚱냥이", "job": "모든 새가 25% 더 와요", "color": Color("#f4a261")},
	{"id": "rat_shrew", "kind": "rat", "stage": 4, "price": 50000, "every": 4.0, "baits": ["feed_cheese", "snack_chips"],
		"name": "뾰족코 땃쥐", "job": "4초마다 치즈와 감자칩을 던져요", "color": Color("#6c584c")},
	{"id": "cat_raccoon", "kind": "cat", "stage": 4, "price": 120000,
		"name": "은빛강 너구리", "job": "동전 값이 2배가 돼요", "color": Color("#6b705c")},
	{"id": "rat_chef", "kind": "rat", "stage": 5, "price": 400000, "every": 5.0, "baits": ["bread_baguette", "bread_croissant"],
		"name": "요리사 쥐", "job": "5초마다 바게트와 크루아상을 던져요", "color": Color("#fefae0")},
	{"id": "cat_calico", "kind": "cat", "stage": 5, "price": 900000,
		"name": "대장 삼색냥", "job": "1분마다 새가 3배로 몰려와요", "color": Color("#e76f51")},
]
const CALICO_EVERY := 60.0
const CALICO_SECONDS := 10.0
const CALICO_MULT := 3.0

## ----------------------------------------------------------------------------
## 4. 투척 강화
## ----------------------------------------------------------------------------
const UPGRADES: Array[Dictionary] = [
	{"id": "magnet", "price": 600, "grow": 3.0, "max": 6, "name": "동전 자석", "text": "동전 줍는 거리 +0.8m"},
	{"id": "handful", "price": 1000, "grow": 4.2, "max": 5, "name": "한 움큼 크게", "text": "한 번에 새와 동전 +25%"},
	{"id": "coin", "price": 1500, "grow": 2.4, "max": 15, "name": "반짝 동전", "text": "동전 값 +15%"},
	{"id": "speed", "price": 1600, "grow": 4.5, "max": 5, "name": "빠른 손", "text": "던지는 속도 +12%"},
]
const PICK_RADIUS := 1.35        # 처음 줍는 거리(m)
const PICK_STEP := .8

## ----------------------------------------------------------------------------
## 5. 장비 20종: 사면 버리지 않고 계속 쌓이는 보너스
## ----------------------------------------------------------------------------
const SLOTS: Array[Dictionary] = [
	{"id": "hat", "name": "모자"}, {"id": "top", "name": "상의"}, {"id": "bag", "name": "가방"}, {"id": "acc", "name": "소지품"},
]
const EQUIPMENTS: Array[Dictionary] = [
	{"id": "hat_shades", "slot": "hat", "price": 4000, "name": "반짝이 선글라스", "text": "까마귀 +20%", "fx": {"crow": .2}},
	{"id": "hat_chick", "slot": "hat", "price": 4200, "name": "노란 병아리 비니", "text": "참새 +10%", "fx": {"sparrow": .1}},
	{"id": "hat_baker", "slot": "hat", "price": 4500, "name": "빵집 알바 모자", "text": "비둘기 +10%", "fx": {"pigeon": .1}},
	{"id": "hat_captain", "slot": "hat", "price": 4800, "name": "은빛강 선장 모자", "text": "갈매기 +20%", "fx": {"seagull": .2}},
	{"id": "hat_catband", "slot": "hat", "price": 5200, "name": "고양이 귀 머리띠", "text": "쭈쭈쭈를 30% 자주", "fx": {"call": .3}},
	{"id": "top_hoodie", "slot": "top", "price": 3800, "name": "늘어난 회색 후드티", "text": "빵 던지면 새 +5%", "fx": {"bread": .05}},
	{"id": "top_vest", "slot": "top", "price": 4400, "name": "편의점 알바 조끼", "text": "과자 동전 +30%", "fx": {"snack_coin": .3}},
	{"id": "top_apron", "slot": "top", "price": 4600, "name": "빵집 앞치마", "text": "빵 던지면 새 +8%", "fx": {"bread": .08}},
	{"id": "top_padding", "slot": "top", "price": 5000, "name": "동네 캣대디 패딩", "text": "길고양이 선물 2배", "fx": {"gift": 1.0}},
	{"id": "top_tank", "slot": "top", "price": 6800, "name": "헬스장 민소매", "text": "큰 먹이 새 +25%", "fx": {"big": .25}},
	{"id": "bag_plastic", "slot": "bag", "price": 3500, "name": "편의점 비닐봉지", "text": "먹이 살 때 덤 10%", "fx": {"extra": .1}},
	{"id": "bag_carrot", "slot": "bag", "price": 5600, "name": "무료나눔 박스", "text": "쥐가 부르는 새 +20%", "fx": {"rat": .2}},
	{"id": "bag_lunch", "slot": "bag", "price": 5800, "name": "보온 도시락 가방", "text": "쥐가 10% 빨리 던짐", "fx": {"rat_speed": .1}},
	{"id": "bag_backpack", "slot": "bag", "price": 6200, "name": "낡은 대학생 백팩", "text": "먹이 살 때 덤 20%", "fx": {"extra": .2}},
	{"id": "bag_costco", "slot": "bag", "price": 8500, "name": "창고마트 장바구니", "text": "먹이 값 10% 할인", "fx": {"discount": .1}},
	{"id": "acc_coin", "slot": "acc", "price": 3600, "name": "행운의 500원", "text": "뒤져서 나온 동전 2배", "fx": {"rummage": 1.0}},
	{"id": "acc_phone", "slot": "acc", "price": 4500, "name": "중고 구구폰", "text": "동전 값 +10%", "fx": {"coin": .1}},
	{"id": "acc_cheese", "slot": "acc", "price": 4800, "name": "주머니 속 치즈", "text": "쥐가 가끔 두 번 던짐", "fx": {"rat_double": .2}},
	{"id": "acc_bell", "slot": "acc", "price": 5500, "name": "고양이 방울", "text": "고양이가 25% 빨라짐", "fx": {"cat_speed": .25}},
	{"id": "acc_clip", "slot": "acc", "price": 6200, "name": "식빵 클립", "text": "가끔 먹이가 안 줄어듦", "fx": {"free": .2}},
]

## ----------------------------------------------------------------------------
## 6. 수집 도감: 조건을 채우면 반드시 찾아와 광장에 산다
## ----------------------------------------------------------------------------
const COLLECTORS: Array[Dictionary] = [
	{"id": "hen", "name": "시장 탈출 토종닭", "need": 100, "hint": "빵을 100번 던지면 와요",
		"bonus": "비둘기가 1.5배로 와요", "color": Color("#d62828")},
	{"id": "bushtit", "name": "찹쌀떡 뱁새", "need": 1000, "hint": "참새가 1,000마리 모이면 와요",
		"bonus": "참새가 1.5배로 와요", "color": Color("#f8edeb")},
	{"id": "duck", "name": "은빛강 청둥오리", "need": 50, "hint": "과자를 50번 던지면 와요",
		"bonus": "갈매기가 1.5배로 와요", "color": Color("#2d6a4f")},
	{"id": "owl", "name": "천연기념물 소쩍새", "need": 50_000, "hint": "참새가 5만 마리 모이면 와요",
		"bonus": "던질 때마다 참새 떼가 따라와요", "color": Color("#9c6644")},
	{"id": "eagle", "name": "금융섬 월가 독수리", "need": 100_000, "hint": "번 돈이 모두 ₩100,000이 되면 와요",
		"bonus": "가끔 황금 지폐를 떨어뜨려요", "color": Color("#ffd60a")},
	{"id": "capybara", "name": "유자 올린 카피바라", "need": 3, "hint": "쥐 도우미 3종을 데려오면 와요",
		"bonus": "쥐들이 2배 빨리 던져요", "color": Color("#b08968")},
	{"id": "penguin", "name": "수족관 탈출 펭귄", "need": 5_000, "hint": "갈매기 5,000마리와 참치캔이 있으면 와요",
		"bonus": "새가 친구를 더 자주 데려와요", "color": Color("#33415c")},
	{"id": "lucky", "name": "구포 황금 복고양이", "need": 1000, "hint": "고양이 도우미 3종, 동전 1,000개를 주우면 와요",
		"bonus": "새와 동전이 모두 2배", "color": Color("#ffce3a")},
	{"id": "santa", "name": "산타 비둘기", "need": 100_000, "hint": "비둘기가 10만 마리 모이면 와요", "hidden": true,
		"bonus": "산타 모자 스킨을 쓸 수 있어요", "color": Color("#e42431")},
]
const SKINS: Array[Dictionary] = [
	{"id": "santa", "name": "산타 모자", "text": "광장의 모든 동물이 산타 모자를 써요", "from": "santa"},
]
const CHAIN_BASE := .05          # 새가 친구를 데려와 두 배로 올 확률
const CHAIN_PENGUIN := .15
const OWL_SPARROWS := .25        # 던진 양의 25%만큼 참새가 더 온다
const EAGLE_CHANCE := .08
const EAGLE_BILLS := 5.0

## ----------------------------------------------------------------------------
## 7. 캣콜링 · 뒤지기
## ----------------------------------------------------------------------------
const CALL_COOLDOWN := 9.0
const STRAY_FEVER := 2.0
const STRAY_FEVER_SECONDS := 8.0
const RUMMAGE_COOLDOWN := 18.0

## ----------------------------------------------------------------------------
## 조회
## ----------------------------------------------------------------------------
static func _find(rows: Array, id: String) -> Dictionary:
	for row: Dictionary in rows:
		if row.id == id:
			return row
	return {}

static func get_bait(id: String) -> Dictionary:
	var found := _find(BAITS, id)
	return found if not found.is_empty() else BAITS[0]

static func get_helper(id: String) -> Dictionary:
	return _find(HELPERS, id)

static func get_upgrade(id: String) -> Dictionary:
	return _find(UPGRADES, id)

static func get_equip(id: String) -> Dictionary:
	return _find(EQUIPMENTS, id)

static func get_collector(id: String) -> Dictionary:
	return _find(COLLECTORS, id)

static func get_skin(id: String) -> Dictionary:
	return _find(SKINS, id)

## 먹이 카드에 적는 "주로 오는 새": 비중이 큰 순서로 최대 두 종
static func main_birds(bait: Dictionary) -> String:
	var order := [0, 1, 2, 3]
	order.sort_custom(func(a: int, b: int) -> bool: return bait.mix[a] > bait.mix[b] or (bait.mix[a] == bait.mix[b] and a < b))
	var names: Array[String] = []
	for i: int in order:
		if names.size() < 2 and bait.mix[i] >= (3 if names.is_empty() else 4 if bait.mix[order[0]] >= 7 else 3):
			names.append(SPECIES[SPECIES_IDS[i]].name)
	return "·".join(names)

## 이 단계에서 새로 열리는 먹이와 도우미 이름
static func unlocks(stage: int) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in BAITS + HELPERS:
		if row.stage == stage and stage > 0:
			out.append(row.name)
	return out

## ----------------------------------------------------------------------------
## 숫자 표기: 반올림하지 않고 버린다 (9,999마리가 1만으로 보이지 않게)
## ----------------------------------------------------------------------------
const UNITS := [[10_000_000_000_000_000, "경"], [1_000_000_000_000, "조"], [100_000_000, "억"], [10_000, "만"]]

static func fmt_num(v: float) -> String:
	var n := int(maxf(0.0, floorf(v + .0001)))
	for unit: Array in UNITS:
		if n >= unit[0]:
			var whole: int = n / int(unit[0])
			if whole >= 100:
				return comma(whole) + unit[1]
			var tenth: int = n / (int(unit[0]) / 10) % 10
			return "%d%s" % [whole, unit[1]] if tenth == 0 else "%d.%d%s" % [whole, tenth, unit[1]]
	return comma(n)

## "5,000마리", "50만 마리"
static func fmt_birds(v: float) -> String:
	var number := fmt_num(v)
	return number+("마리" if number[number.length()-1].is_valid_int() else " 마리")

static func fmt_won(amount: int) -> String:
	return "₩" + comma(maxi(0, amount))

## 큰 돈은 버튼에 들어가게 줄인다: ₩1,234,567 → ₩123.4만
static func fmt_won_short(amount: int) -> String:
	return "₩" + (comma(amount) if amount < 1_000_000 else fmt_num(amount))

static func comma(n: int) -> String:
	var s := str(n)
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return s

## ----------------------------------------------------------------------------
## 동네생활 글: 읽기 전용 (원본 docs/data/community_posts.csv)
## ----------------------------------------------------------------------------
const COMMUNITY_CSV := "res://assets/data/community_posts.csv"
static var _posts: Array[Dictionary] = []

static func community_posts() -> Array[Dictionary]:
	if _posts.is_empty():
		_posts = _read_csv(COMMUNITY_CSV)
	return _posts

## 첫 줄은 열 이름, 값은 모두 문자열. UTF-8 BOM은 첫 열 이름에서 뗀다.
static func _read_csv(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("CSV를 열 수 없음: " + path)
		return out
	var head := f.get_csv_line()
	head[0] = head[0].trim_prefix("\ufeff")
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line.size() < head.size():
			continue
		var row := {}
		for i in head.size():
			row[head[i]] = line[i]
		out.append(row)
	return out
