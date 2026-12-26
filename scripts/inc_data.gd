extends RefCounted
class_name IncData

## ============================================================================
## 빌리전 v5.6 데이터 (ADR-042 · 043 · 044 · 046 · 047)
## 광장 한 곳에서 비둘기 10억 마리를 모은다. 숫자를 바꾸려면 이 파일과 assets/data의 CSV만 고치면 된다.
## 8색 비둘기, 동물 동료 28종, 내 스펙 12종의 원본은 docs/data/*.csv다 (assets/data에 있는 것은 그 사본).
## 진행 속도 확인: godot --headless --path . -s res://tools/balance_sim.gd
## ============================================================================

const GOAL := 1_000_000_000

## ----------------------------------------------------------------------------
## 1. 먹이 18종
##    price = 한 묶음 값, clicks = 한 묶음으로 던지는 횟수 (size의 배수)
##    birds / coin = 한 번 던질 때 오는 비둘기와 떨어지는 동전 (배율 전)
##    stage = 마일스톤 몇 개를 지나면 열리는지
## ----------------------------------------------------------------------------
const BAITS: Array[Dictionary] = [
	{"id": "bread_white", "family": "bread", "size": 1, "stage": 0, "price": 400, "clicks": 10, "birds": 5, "coin": 100,
		"name": "식빵", "unit": "봉지", "color": Color("#f3dfb5")},
	{"id": "bread_morning", "family": "bread", "size": 1, "stage": 1, "price": 600, "clicks": 10, "birds": 6, "coin": 150,
		"name": "모닝빵", "unit": "봉지", "color": Color("#ffe7a8")},
	{"id": "bread_salt", "family": "bread", "size": 2, "stage": 1, "price": 1500, "clicks": 10, "birds": 7, "coin": 300,
		"name": "소금빵", "unit": "봉지", "color": Color("#f4b942")},
	{"id": "bread_soboro", "family": "bread", "size": 2, "stage": 2, "price": 1500, "clicks": 10, "birds": 8, "coin": 310,
		"name": "소보로빵", "unit": "봉지", "color": Color("#c7813a")},
	{"id": "snack_shrimp", "family": "snack", "size": 1, "stage": 2, "price": 900, "clicks": 10, "birds": 8, "coin": 220,
		"name": "새우깡", "unit": "상자", "color": Color("#f7a072")},
	{"id": "bread_croissant", "family": "bread", "size": 1, "stage": 3, "price": 900, "clicks": 10, "birds": 9, "coin": 200,
		"name": "크루아상", "unit": "봉지", "color": Color("#e0a04c")},
	{"id": "bread_garlic", "family": "bread", "size": 1, "stage": 3, "price": 1000, "clicks": 10, "birds": 10, "coin": 210,
		"name": "마늘빵", "unit": "봉지", "color": Color("#d9b04a")},
	{"id": "snack_chips", "family": "snack", "size": 2, "stage": 3, "price": 2800, "clicks": 10, "birds": 11, "coin": 420,
		"name": "감자칩", "unit": "상자", "color": Color("#ffe066")},
	{"id": "bread_redbean", "family": "bread", "size": 2, "stage": 4, "price": 1700, "clicks": 10, "birds": 11, "coin": 300,
		"name": "단팥빵", "unit": "봉지", "color": Color("#8a4b32")},
	{"id": "bread_twist", "family": "bread", "size": 2, "stage": 4, "price": 1800, "clicks": 10, "birds": 12, "coin": 320,
		"name": "꽈배기", "unit": "봉지", "color": Color("#dfa865")},
	{"id": "feed_cheese", "family": "feed", "size": 2, "stage": 4, "price": 2800, "clicks": 10, "birds": 12, "coin": 450,
		"name": "치즈", "unit": "상자", "color": Color("#ffd166")},
	{"id": "feed_kibble", "family": "feed", "size": 1, "stage": 5, "price": 900, "clicks": 10, "birds": 10, "coin": 220,
		"name": "길냥이 사료", "unit": "봉지", "color": Color("#b07d62")},
	{"id": "bread_baguette", "family": "bread", "size": 3, "stage": 5, "price": 4200, "clicks": 12, "birds": 13, "coin": 480,
		"name": "바게트", "unit": "묶음", "color": Color("#d9822b")},
	{"id": "bread_castella", "family": "bread", "size": 3, "stage": 5, "price": 4400, "clicks": 12, "birds": 14, "coin": 510,
		"name": "카스테라", "unit": "상자", "color": Color("#f6d365")},
	{"id": "snack_popcorn", "family": "snack", "size": 3, "stage": 5, "price": 6200, "clicks": 12, "birds": 15, "coin": 640,
		"name": "강냉이", "unit": "자루", "color": Color("#fff3b0")},
	{"id": "bread_pizza", "family": "bread", "size": 3, "stage": 6, "price": 4600, "clicks": 12, "birds": 16, "coin": 560,
		"name": "피자빵", "unit": "상자", "color": Color("#e76f51")},
	{"id": "feed_tuna", "family": "feed", "size": 3, "stage": 6, "price": 6500, "clicks": 12, "birds": 17, "coin": 700,
		"name": "참치캔", "unit": "상자", "color": Color("#4ea8de")},
	{"id": "bread_loaf", "family": "bread", "size": 3, "stage": 7, "price": 4800, "clicks": 12, "birds": 21, "coin": 800,
		"name": "대왕 통식빵", "unit": "상자", "color": Color("#f0c987")},
]
const START_BAIT := "bread_white"
const START_STOCK := 10

## ----------------------------------------------------------------------------
## 2. 마일스톤 9단계: 입소문 배율 · 광장 변화 · 새 먹이
##    입소문은 먹이의 마릿수에 곱한다. 동료와 강화가 다 갖춰진 뒤로는 더 빨라질 것이 없어서, 입소문이 없으면
##    500만 마리까지 23분인데 2억 5천만 마리까지는 두 시간이 걸린다. 그래서 뒤로 갈수록 입소문을 크게 두어
##    부지런하면 약 50분, 느긋하면 약 80분에 10억 마리가 되게 맞췄다.
## ----------------------------------------------------------------------------
const MILESTONES: Array[Dictionary] = [
	{"at": 50, "hype": 1.1, "look": "sign", "title": "비둘기 맛집 간판이 섰어요",
		"news": "비둘기들 사이에 빵 맛집 소문이 났습니다."},
	{"at": 500, "hype": 1.2, "look": "banner", "title": "구청에 축하 현수막이 걸렸어요",
		"news": "구청 직원: \"저기... 비둘기 500마리랑 뭐 하시는 거예요?\""},
	{"at": 5_000, "hype": 1.3, "look": "statue", "title": "비둘기 동상이 섰어요",
		"news": "경비실: \"정문 앞이 안 보입니다!\""},
	{"at": 50_000, "hype": 1.35, "look": "bunting", "title": "광장에 축제 깃발이 걸렸어요",
		"news": "구포 뉴스: \"광장 바닥이 새로 덮였습니다.\""},
	{"at": 500_000, "hype": 1.4, "look": "sky", "title": "하늘에 커다란 풍선이 떴어요",
		"news": "재난문자: \"[한울시] 구포구 상공 비둘기 떼 주의\""},
	{"at": 5_000_000, "hype": 2.8, "look": "crest", "title": "구청 휘장이 비둘기로 바뀌었어요",
		"news": "민원실장: \"민원 창구가 구구 소리로 안 들립니다!\""},
	{"at": 50_000_000, "hype": 10.0, "look": "gold", "title": "비둘기 동상이 황금이 됐어요",
		"news": "한울시청: \"시 전체가 날갯짓 소리로 울립니다!\""},
	{"at": 250_000_000, "hype": 33.0, "look": "mayor", "title": "구청장이 발코니로 뛰어나왔어요",
		"news": "구청장: \"제발 말로 합시다, 말로!\""},
	{"at": GOAL, "hype": 5_000.0, "look": "surrender", "title": "구청장이 항복했어요",
		"news": "구포구청이 비둘기들의 것이 됐습니다."},
]

## ----------------------------------------------------------------------------
## 3. 일하는 동료 넷: 쥐와 햄스터는 먹이를 던지고, 고양이와 강아지는 동전을 줍는다
##    언제 오는지와 몇 초마다 던지는지는 animal_companions.csv에 있다. 오면 1단계이고, 그다음부터 동전으로 키운다.
##    던지는 먹이는 공짜다. 그 계열에서 지금 살 수 있는 가장 좋은 것을 던진다.
## ----------------------------------------------------------------------------
const WORKERS: Array[Dictionary] = [
	{"id": "rat", "price": 1500, "food": "bread"},
	{"id": "hamster", "price": 4000, "food": "snack"},
	{"id": "cat", "price": 2500, "food": ""},
	{"id": "dog", "price": 3000, "food": ""},
]
const WORKER_GROW := 2.2         # 한 단계 오를 때마다 다음 값이 오르는 배율
const THROW_SHARE := .25         # 갓 온 동료가 한 번 던지면 사람이 던진 것의 1/4만큼 온다
const THROW_LEVEL := .10         # 단계마다 비둘기와 동전 +10%
const FETCH_LEVEL := .12         # 단계마다 동전 심부름 +12% 빠르게
const FETCH_MAX := 6             # 동전 줍는 동료는 여기까지 (더 빠르면 눈에 안 보인다)

## ----------------------------------------------------------------------------
## 4. 내 스펙: 플레이어가 키우는 능력 12종 (ADR-047). 표는 docs/data/player_upgrades.csv의 사본이다.
##    여기 있는 것은 하나도 키우지 않았을 때의 값이고, 셈은 모두 GameState.ability()가 한다.
## ----------------------------------------------------------------------------
const UPGRADES_CSV := "res://assets/data/player_upgrades.csv"
const WALK := 4.2                # 걷는 속도와 달리는 속도(m/s)
const RUN := 7.0
const PICK_RADIUS := 1.35        # 동전을 줍는 거리(m)
const PIECE := .20               # 먹이 한 조각이 더 날아가면 비둘기와 동전 +20% (처음의 한 줌을 다섯 조각으로 친다)
static var _upgrades: Array[Dictionary] = []

## 표 순서대로 열두 줄: group은 화면의 갈래, stat은 오르는 능력, step은 한 단계에 오르는 만큼
static func upgrades() -> Array[Dictionary]:
	if _upgrades.is_empty():
		for row in _read_csv(UPGRADES_CSV):
			_upgrades.append({"id": row.upgrade_id, "group": row.category, "group_name": row.category_ko, "name": row.name_ko,
				"stat": row.stat_key, "max": int(row.max_level), "price": int(row.base_cost), "grow": float(row.cost_mult),
				"step": float(row.per_level_val), "text": row.unit_desc_ko, "quip": row.flavor_ko})
	return _upgrades

## 이 능력을 키우는 강화
static func upgrade_for(stat: String) -> Dictionary:
	for row in upgrades():
		if row.stat == stat:
			return row
	return {}

## ----------------------------------------------------------------------------
## 5. 장비 20종: 사면 버리지 않고 계속 쌓이는 보너스. 값은 다음 것마다 1.5배라 끝까지 하나씩 노릴 것이 남는다
## ----------------------------------------------------------------------------
const SLOTS: Array[Dictionary] = [
	{"id": "hat", "name": "모자"}, {"id": "top", "name": "상의"}, {"id": "bag", "name": "가방"}, {"id": "acc", "name": "소지품"},
]
const EQUIPMENTS: Array[Dictionary] = [
	{"id": "hat_chick", "slot": "hat", "price": 11_000, "name": "노란 병아리 비니", "text": "작은 먹이 비둘기 +15%", "fx": {"small": .15}},
	{"id": "hat_captain", "slot": "hat", "price": 49_000, "name": "은빛강 선장 모자", "text": "과자 던지면 비둘기 +20%", "fx": {"snack": .2}},
	{"id": "hat_catband", "slot": "hat", "price": 220_000, "name": "고양이 귀 머리띠", "text": "쭈쭈쭈를 30% 자주", "fx": {"call": .3}},
	{"id": "hat_shades", "slot": "hat", "price": 1_600_000, "name": "반짝이 선글라스", "text": "피버가 4초 더 길어요", "fx": {"fever_time": 4.0}},
	{"id": "hat_baker", "slot": "hat", "price": 12_000_000, "name": "빵집 알바 모자", "text": "비둘기 +10%", "fx": {"pigeon": .1}},
	{"id": "top_hoodie", "slot": "top", "price": 6500, "name": "늘어난 회색 후드티", "text": "빵 던지면 비둘기 +5%", "fx": {"bread": .05}},
	{"id": "top_vest", "slot": "top", "price": 30_000, "name": "편의점 알바 조끼", "text": "과자 동전 +30%", "fx": {"snack_coin": .3}},
	{"id": "top_apron", "slot": "top", "price": 360_000, "name": "빵집 앞치마", "text": "빵 던지면 비둘기 +8%", "fx": {"bread": .08}},
	{"id": "top_padding", "slot": "top", "price": 4_500_000, "name": "동네 캣대디 패딩", "text": "길고양이 선물 2배", "fx": {"gift": 1.0}},
	{"id": "top_tank", "slot": "top", "price": 54_000_000, "name": "헬스장 민소매", "text": "큰 먹이 비둘기 +25%", "fx": {"big": .25}},
	{"id": "bag_plastic", "slot": "bag", "price": 4000, "name": "편의점 비닐봉지", "text": "먹이 살 때 덤 10%", "fx": {"extra": .1}},
	{"id": "bag_carrot", "slot": "bag", "price": 130_000, "name": "무료나눔 박스", "text": "쥐와 햄스터 먹이 +20%", "fx": {"rat": .2}},
	{"id": "bag_backpack", "slot": "bag", "price": 980_000, "name": "낡은 대학생 백팩", "text": "먹이 살 때 덤 20%", "fx": {"extra": .2}},
	{"id": "bag_lunch", "slot": "bag", "price": 7_400_000, "name": "보온 도시락 가방", "text": "쥐와 햄스터가 10% 빨리 던짐", "fx": {"rat_speed": .1}},
	{"id": "bag_costco", "slot": "bag", "price": 20_000_000, "name": "창고마트 장바구니", "text": "먹이 값 10% 할인", "fx": {"discount": .1}},
	{"id": "acc_coin", "slot": "acc", "price": 18_000, "name": "행운의 500원", "text": "뒤져서 나온 동전 2배", "fx": {"rummage": 1.0}},
	{"id": "acc_phone", "slot": "acc", "price": 80_000, "name": "중고 구구폰", "text": "동전 값 +10%", "fx": {"coin": .1}},
	{"id": "acc_bell", "slot": "acc", "price": 600_000, "name": "고양이 방울", "text": "동전 줍는 동료 25% 빠르게", "fx": {"cat_speed": .25}},
	{"id": "acc_cheese", "slot": "acc", "price": 2_700_000, "name": "주머니 속 치즈", "text": "쥐와 햄스터가 가끔 두 번 던짐", "fx": {"rat_double": .2}},
	{"id": "acc_clip", "slot": "acc", "price": 33_000_000, "name": "식빵 클립", "text": "가끔 먹이가 안 줄어듦", "fx": {"free": .2}},
]
const SKINS: Array[Dictionary] = [
	{"id": "santa", "name": "산타 모자", "at": 100_000, "text": "광장의 모든 동물이 산타 모자를 써요"},
]

## ----------------------------------------------------------------------------
## 6. 8색 비둘기와 동물 동료 28종 (docs/data의 CSV 사본을 읽는다. 표의 숫자는 코드에 다시 적지 않는다)
## ----------------------------------------------------------------------------
const TIERS_CSV := "res://assets/data/pigeon_tiers.csv"
const COMPANIONS_CSV := "res://assets/data/animal_companions.csv"
static var _tiers: Array[Dictionary] = []
static var _companions: Array[Dictionary] = []

## 색 순서대로 여덟 줄: worth 한 마리가 대표하는 수, at 처음 오는 때
static func tiers() -> Array[Dictionary]:
	if _tiers.is_empty():
		for row in _read_csv(TIERS_CSV):
			_tiers.append({"id": row.tier_id, "index": int(row.tier_index), "name": row.name_ko,
				"worth": int(row.represents_count), "at": int(row.unlock_pigeons_total), "color": Color(row.albedo_hex),
				"fx": row.shader_fx, "scale": float(row.scale_mult), "rare": row.rarity == "rare", "quip": row.toast_quip_ko})
	return _tiers

## 비둘기가 이만큼일 때 나와 있는 가장 높은 색
static func top_tier(pigeons: int) -> int:
	var best := 0
	for tier in tiers():
		if pigeons >= tier.at:
			best = tier.index
	return best

## 동료: by와 need가 오는 조건, kind와 value가 늘 받는 보너스, hint와 perk는 화면에 적는 글
static func companions() -> Array[Dictionary]:
	if _companions.is_empty():
		for row in _read_csv(COMPANIONS_CSV):
			_companions.append({"id": row.id, "name": row.name_ko, "group": row.category, "rare": row.rarity == "rare",
				"by": row.unlock_condition_type, "need": int(row.unlock_condition_val), "hint": _commas(row.unlock_desc_ko),
				"kind": row.passive_type, "value": float(row.passive_value), "perk": row.passive_desc_ko, "quip": row.toast_quip_ko})
	return _companions

static func get_companion(id: String) -> Dictionary:
	return _find(companions(), id)

static func get_worker(id: String) -> Dictionary:
	return _find(WORKERS, id)

## "비둘기 25000마리 달성" → "비둘기 25,000마리 달성"
static func _commas(words: String) -> String:
	var digits := RegEx.create_from_string("\\d{4,}").search_all(words)
	digits.reverse()
	for hit in digits:
		words = words.left(hit.get_start()) + comma(int(hit.get_string())) + words.substr(hit.get_end())
	return words

## ----------------------------------------------------------------------------
## 7. 휘파람 · 캣콜링 · 뒤지기
## ----------------------------------------------------------------------------
const WHISTLE_RADIUS := 13.0     # 이 안에 있는 비둘기가 모여든다(m). 황구가 넓혀 준다
const WHISTLE_FEVER := 1.5       # 휘파람 피버. 앵무새가 키워 준다
const WHISTLE_FEVER_SECONDS := 8.0
const WHISTLE_REST := 12.0       # 피버가 끝나고 다시 터질 때까지. 아무리 키워도 잔치와 쉼이 번갈아 온다
const CALL_COOLDOWN := 9.0
const STRAY_FEVER := 2.0
const STRAY_FEVER_SECONDS := 8.0
const STRAY_HEARTS := 3          # 이만큼 쓰다듬으면 조건을 채우지 않아도 동료가 된다
const RUMMAGE_COOLDOWN := 18.0
## 수풀에서 얼굴을 내미는 아이들. 쥐와 고양이가 동료가 된 뒤에는 이웃 셋이 놀러 온다 (선물만 준다).
const STRAYS := ["rat", "cat"]
const NEIGHBORS := {"rat_chef": "요리사 쥐", "cat_base": "고등어 길냥이", "cat_calico": "삼색 길냥이"}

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

static func get_upgrade(id: String) -> Dictionary:
	return _find(upgrades(), id)

static func get_equip(id: String) -> Dictionary:
	return _find(EQUIPMENTS, id)

static func get_skin(id: String) -> Dictionary:
	return _find(SKINS, id)

## 이 단계에서 새로 열리는 먹이 이름
static func unlocks(stage: int) -> Array[String]:
	var out: Array[String] = []
	for bait in BAITS:
		if bait.stage == stage and stage > 0:
			out.append(bait.name)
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
