extends RefCounted
class_name IncData

## ============================================================================
## 빌리전 v7 데이터 (ADR-042 · 044 · 046 · 047 · 048 · 049 · 051)
## 하루가 한 판이다. 정해진 시간 안에 비둘기를 모으고, 저녁에 번 돈으로 더 좋은 것을 산다. 하루에 10억 마리를 모으면 끝난다.
## 숫자를 바꾸려면 이 파일과 assets/data의 CSV만 고치면 된다.
## 비둘기 8종, 동물 동료 28종, 내 스펙 15종, 손 도구 7종과 필살기, 자동 살포기 4종, 스킬 개조 12종의 원본은 docs/data/*.csv다 (assets/data에 있는 것은 그 사본).
## 진행 속도 확인: godot --headless --path . -s res://tools/balance_sim.gd
## ============================================================================

const GOAL := 1_000_000_000

## ----------------------------------------------------------------------------
## 0. 하루 (ADR-051)
## ----------------------------------------------------------------------------
const DAY := 45.0                # 하루(초). "여유로운 산책" 한 단계마다 7.5초씩 길어진다
const LEFTOVER := .5             # 하루가 끝날 때 바닥에 남은 동전은 이만큼만 챙긴다 *
const MORNING_WAIT := .5         # 아침에는 휘파람과 궤도 바게트가 쿨타임의 이만큼을 남기고 시작한다 (첫날은 휘파람이 바로 된다) *
const RATE_SPAN := 3.0           # "1초에 몇 마리"는 지난 이만큼(초)을 고르게 편 값이다 *

## ----------------------------------------------------------------------------
## 1. 먹이 18종
##    price = 한 번 내면 끝없이 던진다. birds = 하나에 오는 비둘기 (도구의 배율 전), tier = 폰과 광장에 적히는 등급
##    기획 시안의 네 등급(식빵 1 · 소보로빵 4 · 크루아상 18 · 바게트 85마리)을 기둥으로 세우고, 나머지는 그 사이를 고르게 채운다.
##    won = 맨손으로 던진 하나에서 떨어지는 동전. 좋은 먹이와 도구일수록 비둘기가 훨씬 많이 오고 동전도 늘지만, 한 마리 몫은 준다.
##          도구가 비둘기를 n배로 부르면 동전은 n^COIN_POWER배다. 동전이 비둘기와 똑같이 불어나면 며칠 만에 다 살 수 있게 된다.
##    quick = 맨손으로 하나를 몇 번에 나눠 던지는지. 과자와 사료는 빵보다 몇 배 빨리 던지므로 한 줌을 다 던져야 빵 하나와 같다.
##            던질 때마다 적어도 한 마리는 오게 birds보다 크지 않아야 한다.
## ----------------------------------------------------------------------------
const COIN_POWER := .42          # *
const BAITS: Array[Dictionary] = [
	{"id": "bread_white", "family": "bread", "size": 1, "tier": 1, "price": 0, "birds": 1, "won": 50, "quick": 1, "name": "식빵", "color": Color("#f3dfb5")},
	{"id": "bread_morning", "family": "bread", "size": 1, "tier": 1, "price": 600, "birds": 2, "won": 60, "quick": 1, "name": "모닝빵", "color": Color("#ffe7a8")},
	{"id": "bread_salt", "family": "bread", "size": 2, "tier": 1, "price": 1500, "birds": 3, "won": 70, "quick": 1, "name": "소금빵", "color": Color("#f4b942")},
	{"id": "bread_soboro", "family": "bread", "size": 2, "tier": 2, "price": 3000, "birds": 4, "won": 75, "quick": 1, "name": "소보로빵", "color": Color("#c7813a")},
	{"id": "snack_shrimp", "family": "snack", "size": 1, "tier": 2, "price": 4500, "birds": 6, "won": 85, "quick": 1, "name": "새우깡", "color": Color("#f7a072")},
	{"id": "bread_garlic", "family": "bread", "size": 1, "tier": 2, "price": 6500, "birds": 9, "won": 95, "quick": 1, "name": "마늘빵", "color": Color("#d9b04a")},
	{"id": "bread_redbean", "family": "bread", "size": 2, "tier": 2, "price": 9000, "birds": 13, "won": 105, "quick": 1, "name": "단팥빵", "color": Color("#8a4b32")},
	{"id": "bread_croissant", "family": "bread", "size": 1, "tier": 3, "price": 12_000, "birds": 18, "won": 115, "quick": 1, "name": "크루아상", "color": Color("#e0a04c")},
	{"id": "bread_twist", "family": "bread", "size": 2, "tier": 3, "price": 20_000, "birds": 26, "won": 125, "quick": 1, "name": "꽈배기", "color": Color("#dfa865")},
	{"id": "snack_chips", "family": "snack", "size": 2, "tier": 3, "price": 34_000, "birds": 36, "won": 135, "quick": 6, "name": "감자칩", "color": Color("#ffe066")},
	{"id": "feed_cheese", "family": "feed", "size": 2, "tier": 3, "price": 55_000, "birds": 55, "won": 145, "quick": 7, "name": "치즈", "color": Color("#ffd166")},
	{"id": "bread_baguette", "family": "bread", "size": 3, "tier": 4, "price": 85_000, "birds": 85, "won": 160, "quick": 1, "name": "바게트", "color": Color("#d9822b")},
	{"id": "feed_kibble", "family": "feed", "size": 1, "tier": 4, "price": 300_000, "birds": 110, "won": 230, "quick": 7, "name": "길냥이 사료", "color": Color("#b07d62")},
	{"id": "bread_castella", "family": "bread", "size": 3, "tier": 4, "price": 1_200_000, "birds": 150, "won": 360, "quick": 1, "name": "카스테라", "color": Color("#f6d365")},
	{"id": "snack_popcorn", "family": "snack", "size": 3, "tier": 4, "price": 5_000_000, "birds": 200, "won": 600, "quick": 6, "name": "강냉이", "color": Color("#fff3b0")},
	{"id": "bread_pizza", "family": "bread", "size": 3, "tier": 5, "price": 18_000_000, "birds": 270, "won": 1200, "quick": 1, "name": "피자빵", "color": Color("#e76f51")},
	{"id": "feed_tuna", "family": "feed", "size": 3, "tier": 5, "price": 60_000_000, "birds": 360, "won": 2600, "quick": 6, "name": "참치캔", "color": Color("#4ea8de")},
	{"id": "bread_loaf", "family": "bread", "size": 3, "tier": 5, "price": 250_000_000, "birds": 480, "won": 6000, "quick": 1, "name": "대왕 통식빵", "color": Color("#f0c987")},
]
const START_BAIT := "bread_white"

## ----------------------------------------------------------------------------
## 2. 마일스톤 9단계: 하루에 이만큼을 처음 모으면 광장이 달라진다. 한 번 달라진 것은 다음 날에도 남는다
## ----------------------------------------------------------------------------
const MILESTONES: Array[Dictionary] = [
	{"at": 50, "look": "sign", "title": "비둘기 맛집 간판이 섰어요",
		"news": "비둘기들 사이에 빵 맛집 소문이 났습니다."},
	{"at": 500, "look": "banner", "title": "본관에 축하 현수막이 걸렸어요",
		"news": "광장 직원: \"저기... 비둘기 500마리랑 뭐 하시는 거예요?\""},
	{"at": 5_000, "look": "lobby", "title": "비둘기가 본관에 출근했어요",
		"news": "경비실: \"정문 앞이 안 보입니다!\""},
	{"at": 50_000, "look": "bunting", "title": "광장에 축제 깃발이 걸렸어요",
		"news": "도심 뉴스: \"광장 바닥이 새로 덮였습니다.\""},
	{"at": 500_000, "look": "sky", "title": "하늘에 커다란 풍선이 떴어요",
		"news": "재난문자: \"[한울시] 중앙 광장 상공 비둘기 떼 주의\""},
	{"at": 5_000_000, "look": "crest", "title": "본관 휘장이 비둘기로 바뀌었어요",
		"news": "민원실장: \"민원 창구가 구구 소리로 안 들립니다!\""},
	{"at": 50_000_000, "look": "lobby", "title": "비둘기가 본관 로비를 차지했어요",
		"news": "시민 제보: \"시 전체가 날갯짓 소리로 울립니다!\""},
	{"at": 250_000_000, "look": "mayor", "title": "시장님이 발코니로 뛰어나왔어요",
		"news": "시장님: \"제발 말로 합시다, 말로!\""},
	{"at": GOAL, "look": "surrender", "title": "시장님이 항복했어요!",
		"news": "이 광장은 오늘부터 비둘기 세상!"},
]

## ----------------------------------------------------------------------------
## 3. 내 스펙: 플레이어가 키우는 능력 15종 (ADR-047 · 051). 표는 docs/data/player_upgrades.csv의 사본이다.
##    여기 있는 것은 하나도 키우지 않았을 때의 값이고, 셈은 모두 GameState.ability()가 한다.
## ----------------------------------------------------------------------------
const UPGRADES_CSV := "res://assets/data/player_upgrades.csv"
const WALK := 4.2                # 걷는 속도와 달리는 속도(m/s)
const RUN := 7.0
const PICK_RADIUS := 1.35        # 동전을 줍는 거리(m)
const PIECE := .08               # 먹이 한 조각이 더 날아가면 비둘기 +8%
static var _upgrades: Array[Dictionary] = []

## 표 순서대로 열다섯 줄: group은 화면의 갈래, stat은 오르는 능력, step은 한 단계에 오르는 만큼
static func upgrades() -> Array[Dictionary]:
	if _upgrades.is_empty():
		for row in _read_csv(UPGRADES_CSV):
			_upgrades.append({"id": row.upgrade_id, "group": row.category, "group_name": row.category_ko, "name": row.name_ko,
				"stat": row.stat_key, "max": int(row.max_level), "price": int(row.base_cost), "grow": float(row.cost_mult),
				"step": float(row.per_level_val), "text": row.unit_desc_ko, "quip": row.flavor_ko})
	return _upgrades

## 이 능력을 키우는 강화
static func upgrade_for(stat: String) -> Dictionary:
	return _book("stat", upgrades(), "stat").get(stat, {})

## ----------------------------------------------------------------------------
## 4. 손 도구 7단계와 필살기(ADR-048), 자동 살포기 4종(ADR-049). 표는 docs/data의 사본이고, 표에 없는 셈만 여기에 둔다.
##    비둘기 = 던진 먹이의 수 × 먹이 하나에 오는 비둘기 × 표의 배율(pigeon_mult). 먹이는 떨어지지 않는다 (ADR-051).
## ----------------------------------------------------------------------------
const TOOLS_CSV := "res://assets/data/spreader_tools.csv"
const DISPENSERS_CSV := "res://assets/data/auto_dispensers.csv"
const START_TOOL := "tool_01_hand"
const THROW_SECONDS := 2.4       # 맨손으로 한 번 던지는 데 걸리는 시간. 도구와 손목 스냅의 빠르기로 나눈다
## 한 번 쏘면 동전이 많아야 몇 개로 나뉘어 떨어지는지. 송풍기는 쉴 새 없이 쏘므로 하나씩, 바주카부터는 분수처럼 솟는다. 끝은 필살기.
const TOOL_COIN_COUNT := [3, 3, 3, 3, 1, 8, 6, 20]
## 꾹 눌러 던지기: 도구가 한 번에 쓰는 만큼을 더 모으는 데 한 번 던지는 시간의 이만큼이 든다. 여러 번 던지는 것보다 훨씬 빠르다.
const CHARGE_PART := .25
const CHARGE_AFTER := .15        # 톡 누른 것과 꾹 누르는 것을 가르는 시간(초)
const CHARGE_COINS := 8          # 모아 던지면 더 모은 먹이만큼 동전도 더 잘게 나뉘어 와르르 떨어진다. 많아야 이만큼 더
const BLOWER_MOST := 1           # 송풍기는 꾹 누르고 있으면 바람이 세져 한 번에 이만큼까지 쏜다. 꾹 눌러 와르르 한 단계마다 하나 더
const BLOWER_SPIN := .5          # 하나 더 세지는 데 걸리는 시간(초)
## 필살기: 표에는 글로만 있는 값 (기획 v6.6). 위력이 단계마다 얼마나 커지는지는 표에 없어 여기서 정한다.
const ULTIMATE_MAX := 5
const ULTIMATE_GROW := 2.5       # 다음 단계의 값
const ULTIMATE_COOLDOWN := 90.0
const ULTIMATE_FASTER := 11.25   # 한 단계마다 줄어드는 시간
const ULTIMATE_POWER := .5       # 한 단계마다 처음 위력의 절반씩 더 세진다
const RUSH := 2.0                # 바게트가 떨어지고 나서 비둘기 대군 폭주: 비둘기와 동전이 이만큼
const RUSH_SECONDS := 10.0
## 살포기가 한 번에 내놓는 먹이의 수 (1 ~ 4단계 기계). 표의 pieces_per_cycle은 눈에 보이는 조각 수다.
## 먹이를 쓰지 않게 되면서 표의 소모량이 0이 되어, 소모하던 때의 양을 여기 적어 둔다 *
const MACHINE_LOAVES := [8, 10, 20, 50]
const WARM_UP := 4.0             # 스위치를 켜고 첫 먹이가 나오기까지 (초). 고슴도치가 오면 없어진다 *
static var _tools: Array[Dictionary] = []
static var _ultimate := {}
static var _dispensers: Array[Dictionary] = []

static func _read_tools() -> void:
	for row in _read_csv(TOOLS_CSV):
		var tool := {"id": row.tool_id, "tier": int(row.tier), "name": String(row.name_ko).trim_suffix(" (필살기)"), "price": int(row.cost), "mode": row.fire_mode,
			"breads": int(row.bait_cost_per_shot), "pieces": int(row.pieces_per_shot), "rate": float(row.fire_rate_mult), "birds": float(row.pigeon_mult),
			"big": float(row.visual_scale_mult), "text": row.desc_ko, "model": row.model_ref.trim_suffix(".glb")}
		if String(tool.mode).begins_with("ultimate"):
			_ultimate = tool
		else:
			_tools.append(tool)

## 차례대로 일곱 줄: mode 쏘는 방식, breads 한 번에 던지는 먹이, pieces 눈에 보이는 조각, rate 쏘는 빠르기, birds 먹이 하나마다 곱하는 배율, big 조각의 크기
static func tools() -> Array[Dictionary]:
	if _tools.is_empty():
		_read_tools()
	return _tools

## 궤도 바게트: 손에 들지 않고 Q로 부른다
static func ultimate() -> Dictionary:
	if _ultimate.is_empty():
		_read_tools()
	return _ultimate

## 네 줄: slow와 fast 첫 단계와 끝 단계에 몇 초마다 뿌리는지, breads 한 번에 내놓는 먹이, pieces 눈에 보이는 조각,
## birds 먹이 하나마다 곱하는 배율, pattern 뿌리는 방식, tall 광장에서의 키(m), helper 아침마다 켜 주는 동물
static func dispensers() -> Array[Dictionary]:
	if _dispensers.is_empty():
		for row in _read_csv(DISPENSERS_CSV):
			_dispensers.append({"id": row.dispenser_id, "tier": int(row.tier), "name": row.name_ko, "price": int(row.base_cost),
				"grow": float(row.cost_mult), "max": int(row.max_level), "slow": float(row.interval_lv1_sec), "fast": float(row.interval_lv10_sec),
				"breads": MACHINE_LOAVES[int(row.tier) - 1], "pieces": int(row.pieces_per_cycle),
				"birds": float(row.pigeon_mult), "pattern": row.pattern, "tall": float(row.world_height_m), "helper": row.refill_animal_id, "text": row.desc_ko,
				"model": row.model_ref.trim_suffix(".glb")})
	return _dispensers

## 이 동물이 아침마다 켜 주는 살포기 ("" = 없음)
static func machine_of(animal: String) -> String:
	for row in dispensers():
		if row.helper == animal:
			return row.id
	return ""

const SKINS: Array[Dictionary] = [
	{"id": "santa", "name": "산타 모자", "at": 100_000, "text": "광장의 모든 동물이 산타 모자를 써요"},
]

## ----------------------------------------------------------------------------
## 5. 비둘기 8종과 동물 동료 28종 (docs/data의 CSV 사본을 읽는다. 표의 숫자는 코드에 다시 적지 않는다)
## ----------------------------------------------------------------------------
const TIERS_CSV := "res://assets/data/pigeon_tiers.csv"
const COMPANIONS_CSV := "res://assets/data/animal_companions.csv"
static var _tiers: Array[Dictionary] = []
static var _companions: Array[Dictionary] = []

## 차례대로 여덟 줄: worth 한 마리가 대표하는 수, at 처음 오는 때, tall 광장에서의 키(m).
## 전용 모델(표의 model_ref)이 들어오기 전까지는 같은 비둘기를 color로 칠해 구별한다.
static func tiers() -> Array[Dictionary]:
	if _tiers.is_empty():
		for row in _read_csv(TIERS_CSV):
			_tiers.append({"id": row.tier_id, "index": int(row.tier_index), "name": row.name_ko,
				"worth": int(row.represents_count), "at": int(row.unlock_pigeons_total), "tall": float(row.world_height_m),
				"color": Color(row.albedo_hex), "fx": row.shader_fx, "rare": row.rarity == "rare", "quip": row.toast_quip_ko,
				"model": String(row.model_ref).trim_suffix(".glb")})
	return _tiers

## 오늘 비둘기가 이만큼일 때 나와 있는 가장 높은 종류
static func top_tier(pigeons: int) -> int:
	var best := 0
	for tier in tiers():
		if pigeons >= tier.at:
			best = tier.index
	return best

## 동료: tall 광장에서의 키(m), by와 need가 오는 조건, kind와 value가 대신 해 주는 일, hint와 perk는 화면에 적는 글.
## 동료는 비둘기나 동전의 배수를 올리지 않는다. 종마다 한 마리씩 살며 귀찮은 일을 대신 한다 (v6.0).
static func companions() -> Array[Dictionary]:
	if _companions.is_empty():
		for row in _read_csv(COMPANIONS_CSV):
			_companions.append({"id": row.id, "name": row.name_ko, "group": row.category, "rare": row.rarity == "rare", "tall": float(row.world_height_m),
				"by": row.unlock_condition_type, "need": int(row.unlock_condition_val), "hint": _commas(row.unlock_desc_ko),
				"kind": row.qol_type, "value": float(row.qol_value), "perk": row.qol_desc_ko, "quip": row.toast_quip_ko})
	return _companions

static func get_companion(id: String) -> Dictionary:
	return _book("companion", companions()).get(id, {})

## 이 일을 맡은 동료 (매 프레임 물어도 되게 한 번만 찾아 둔다)
static var _by_kind := {}
static func companion_for(kind: String) -> Dictionary:
	if _by_kind.is_empty():
		for def in companions():
			_by_kind[def.kind] = def
	return _by_kind.get(kind, {})

## "비둘기 25000마리 달성" → "비둘기 25,000마리 달성"
static func _commas(words: String) -> String:
	var digits := RegEx.create_from_string("\\d{4,}").search_all(words)
	digits.reverse()
	for hit in digits:
		words = words.left(hit.get_start()) + comma(int(hit.get_string())) + words.substr(hit.get_end())
	return words

## ----------------------------------------------------------------------------
## 6. 동료가 대신 해 주는 일. 몇 초마다 하는지는 animal_companions.csv에 있다.
## ----------------------------------------------------------------------------
## 뒤지는 곳이 정해진 여섯: 일 → 광장의 뒤질 곳
const SEARCHES := {"auto_rummage_trash": ["trash_bin"], "auto_rummage_bench": ["bench"], "auto_rummage_vending": ["vending"],
	"auto_rummage_bush": ["bush_cluster"], "auto_rummage_fountain": ["fountain"], "auto_rummage_stop": ["bus_stop", "mailbox"]}
const SEARCH_EVERY := 12.0       # 뒤지는 동물이 다음 곳으로 가기까지. 표에 몇 초인지 적혀 있지 않은 까마귀가 쓴다 *
const FIND := 100.0              # 뒤져서 나오는 동전의 단위. 한 번에 1 ~ 5배(처음에는 ₩100 ~ 500)가 나온다
const FIND_POWER := .7           # 손으로 던져 버는 돈이 n배가 되면 뒤져서 나오는 동전은 n^이만큼 배 *
const SET_THROWS := 10.0         # 뱁새와 펭귄이 물어 오는 "먹이 1세트 값": 지금 이만큼 던질 때 떨어지는 동전 *
const EVENING_GIFT := .15        # 갈매기가 저녁 정산에 보태는 동전: 오늘 광장에 있던 동안 쉬지 않고 던졌을 때 떨어질 동전의 이만큼 *
const DELIVER_MID := 12.0        # 고양이는 내 자석 밖에서 이만큼(m)까지, 황구는 그보다 먼 동전을 물어 온다

## ----------------------------------------------------------------------------
## 7. 휘파람 · 뒤지기
## ----------------------------------------------------------------------------
const WHISTLE_RADIUS := 13.0     # 이 안에 있는 비둘기가 모여든다(m)
const WHISTLE_COOLDOWN := 15.0   # 한 번 불고 나서 다시 불 수 있을 때까지
const WHISTLE_FEVER := 1.5       # 휘파람 피버: 먹으러 오는 비둘기의 배율
const WHISTLE_FEVER_SECONDS := 5.0
## 휘파람 소리에 수풀에서 얼굴을 내미는 이웃 셋. 쓰다듬으면 동전을 준다.
const NEIGHBORS := {"rat_chef": "요리사 쥐", "cat_base": "고등어 길냥이", "cat_calico": "삼색 길냥이"}

## ----------------------------------------------------------------------------
## 8. 스킬 개조 12종 (v6.9). 글은 docs/data/skill_mods.csv의 사본을 읽고, 글에 적힌 숫자는 여기에 둔다.
##    묶음(던지기 · 휘파람 · 살포기 · 필살기)마다 셋 가운데 하나만 고른다. 그 스킬을 배우거나 써 보면 이웃이 찾아와 셋을 권한다.
##    셈은 모두 GameState가 한다. 뒤에 *가 붙은 것은 기획에 숫자가 없어 여기서 정한 값이다.
## ----------------------------------------------------------------------------
const MODS_CSV := "res://assets/data/skill_mods.csv"
const MINIGUN_SPEED := 2.2       # 기관총 손목: 던지는 빠르기
const MEGALOAF_BIRDS := 2.2      # 거대 압축빵: 끝까지 모아 던지면 비둘기가 이만큼
const MEGALOAF_SINGLE := 1.35    # … 톡 던질 때 걸리는 시간
const FIREWORK_BIRDS := 2.0      # 산탄 폭죽: 끝까지 모아 던지면 비둘기가 이만큼 *
const FIREWORK_CHARGE := 1.25    # … 모으는 데 걸리는 시간
const HEAVY_BIRDS := 2.5         # 헤비 운석: 비둘기와 크기
const HEAVY_COOLDOWN := 2.0
const AURA_HIT := .7             # 잔향 오오라: 떨어지는 순간의 비둘기
const AURA_SECONDS := 15.0
const AURA := 1.5                # … 꽂혀 있는 동안 비둘기와 동전이 이만큼 *
const TRIPLE_COOLDOWN := .65     # 3연타 폭격
const TRIPLE_REACH := .65        # … 한 발의 충격파
const TRIPLE_BIRDS := .4         # … 한 발에 오는 비둘기 *
const SYMPHONY_FEVER := 2.0      # 장기전 교향곡
const SYMPHONY_COOLDOWN := 1.5
const SNAP_COOLDOWN := .35       # 즉발 기습
const SNAP_PART := .16           # … 피버였다면 더 왔을 비둘기의 이만큼이 한꺼번에 온다 *
const SNAP_WAIT := 6.0           # … 다시 불 수 있게 된 뒤 이만큼(초) 더 참았다 불면 *
const SNAP_WAITED := 2.5         # … 이만큼 더 많이 온다. 처음에는 천천히, 참을수록 빨리 는다 *
const SNAP_ECHO := .35          # … 앵무새의 메아리로 오는 비둘기는 이만큼 *
const RAIN_FEVER := .5           # 황금 동전 비: 피버로 더 오는 비둘기
const RAIN_EVERY := .4           # … 금화가 두 닢씩 떨어지는 간격(초) *
const RAIN_PART := .3            # … 비로 내리는 돈은 그동안 손으로 던져 버는 돈의 이만큼 *
const OVERCLOCK_SPEED := 1.8     # 오버클럭 폭주 가동
const OVERCLOCK_WARM := 3.0      # … 켜지는 데 이만큼(초) 더 걸린다
const ECO_BIRDS := 2.1           # 알뜰 압축
const ECO_SPEED := .7
const IDLE_SPEED := 1.6          # 방치형 자동화: 살포기와 일하는 동물
const IDLE_HAND := .9            # … 손으로 던진 먹이의 비둘기
static var _mods: Array[Dictionary] = []

## 표 순서대로 열두 줄: group은 묶음(하나만 고를 수 있다), needs는 먼저 있어야 하는 것, up과 down은 장점과 제약([ ] 안이 힘주어 칠할 말),
## says는 셋을 권하러 온 이웃의 말, hover는 이 스킬을 들여다볼 때 하는 말
static func mods() -> Array[Dictionary]:
	if _mods.is_empty():
		for row in _read_csv(MODS_CSV):
			_mods.append({"id": row.mod_id, "group": row.skill_group, "group_name": row.skill_group_ko, "name": row.name_ko, "needs": row.unlock_req,
				"npc": row.npc_id, "npc_name": row.npc_name_ko, "says": row.npc_intro_ko, "hover": row.npc_hover_ko,
				"up": row.line_up_ko, "down": row.line_down_ko, "only": row.exclusive_group,
				"art": ("icons/" if row.icon_ref.begins_with("ico_") else "") + row.icon_ref.trim_suffix(".png")})
	return _mods

## 네 묶음을 표 순서대로. 한꺼번에 여럿이 찾아올 때도 이 차례로 온다.
static func mod_groups() -> Array[String]:
	var out: Array[String] = []
	for def in mods():
		if not def.group in out:
			out.append(def.group)
	return out

## 이 묶음의 셋
static func mods_in(group: String) -> Array[Dictionary]:
	return mods().filter(func(def: Dictionary) -> bool: return def.group == group)

static func get_mod(id: String) -> Dictionary:
	return _book("mod", mods()).get(id, {})

## ----------------------------------------------------------------------------
## 조회
## ----------------------------------------------------------------------------
## 표마다 {id: 줄}. 매 프레임 여러 번 찾으므로 그때마다 표를 훑지 않게 한 번만 만들어 둔다.
static var _books := {}
static func _book(table: String, rows: Array, key := "id") -> Dictionary:
	if not _books.has(table):
		var book := {}
		for row: Dictionary in rows:
			book[row[key]] = row
		_books[table] = book
	return _books[table]

static func _find(rows: Array, id: String) -> Dictionary:
	for row: Dictionary in rows:
		if row.id == id:
			return row
	return {}

static func get_bait(id: String) -> Dictionary:
	return _book("bait", BAITS).get(id, BAITS[0])

static func get_upgrade(id: String) -> Dictionary:
	return _book("upgrade", upgrades()).get(id, {})

static func get_tool(id: String) -> Dictionary:
	return _book("tool", tools()).get(id, {})

static func get_dispenser(id: String) -> Dictionary:
	return _book("dispenser", dispensers()).get(id, {})

static func get_skin(id: String) -> Dictionary:
	return _book("skin", SKINS).get(id, {})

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

## 첫 줄은 열 이름, 값은 모두 문자열. UTF-8 BOM은 첫 열 이름에서 뗀다.
static func _read_csv(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("CSV를 열 수 없음: " + path)
		return out
	var head := f.get_csv_line()
	head[0] = head[0].trim_prefix("\ufeff")
	var text := head.find("desc_ko")
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line.size() < head.size():
			continue
		while line.size() > head.size() and text >= 0:      # 설명 속 쉼표를 따옴표로 감싸지 않은 줄
			line[text] += "," + line[text + 1]
			line.remove_at(text + 1)
		var row := {}
		for i in head.size():
			row[head[i]] = line[i]
		out.append(row)
	return out
