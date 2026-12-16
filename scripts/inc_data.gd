extends RefCounted
class_name IncData

## ============================================================================
## 🕊️ 구구단 v4.3 마스터 데이터 (ADR-014: 5등급 30종 · 🌟유일 6대장 영구 오라 · 등급별 판매 이탈 5/10/15/20%)
## ============================================================================

const FAMILY_META: Dictionary = {
	"bread": {"name": "빵 계열", "icon": "🍞", "color": Color("#f4b942"), "creatures": ["pigeon", "sparrow"]},
	"snack": {"name": "과자 계열", "icon": "🍘", "color": Color("#ff9f1c"), "creatures": ["crow", "seagull"]},
	"feed":  {"name": "사료 계열", "icon": "🥫", "color": Color("#e07a5f"), "creatures": ["rat", "cat"]},
}

const SLOT_NAMES: Dictionary = {
	"hat": "🎩 모자",
	"top": "🧥 상의",
	"bag": "🎒 가방",
	"acc": "💍 소지품",
}

const TIER_NAMES: Array[String] = ["일반", "변종", "희귀", "영웅", "🌟유일"]
## ADR-024 이모지 없는 표시용 (종이 UI · 배지 텍스트)
const TIER_LABELS: Array[String] = ["일반", "변종", "희귀", "영웅", "유일"]
const SLOT_LABELS: Dictionary = {"hat": "모자", "top": "상의", "bag": "가방", "acc": "소지품"}
const TIER_COLORS: Array[Color] = [Color("#dce5f2"), Color("#7ee081"), Color("#4cc9f0"), Color("#c77dff"), Color("#ffd60a")]

## ============================================================================
## 1. 🍽️ 먹이 9종 (3계열 × 크기 1~3칸 = 차지 칸수 & 동시 투척량)
## ============================================================================
const BAITS: Array[Dictionary] = [
	# --- 🍞 빵 계열 (비둘기 · 참새) ---
	{
		"id": "bread_white", "family": "bread", "size": 1, "price": 800,
		"icon": "🍞", "name": "식빵", "color": Color("#f3dfb5"),
		"short_tag": "비둘기·참새", "seller": "모이동 동네마트", "manner_temp": 38.0,
		"market_flavor": "가장 무난한 공원 국룰 식빵. 가방 1칸 차지.",
		"desc": "1칸 · 기본 빵. 비둘기·참새가 고르게 찾아온다.",
	},
	{
		"id": "bread_salt", "family": "bread", "size": 2, "price": 2600,
		"icon": "🥐", "name": "소금빵", "color": Color("#f4b942"),
		"short_tag": "비둘기 +1 호출", "seller": "모이동 소금빵집", "manner_temp": 41.5,
		"market_flavor": "버터 향 맡고 비둘기가 친구 한 마리 더 데려옵니다!",
		"desc": "2칸(2개치) · 비둘기가 몰려오고 친구를 1마리 더 부른다!",
	},
	{
		"id": "bread_baguette", "family": "bread", "size": 3, "price": 5800,
		"icon": "🥖", "name": "긴 바게트", "color": Color("#d9822b"),
		"short_tag": "빵 고등급 UP", "seller": "모이동 베이커리", "manner_temp": 40.2,
		"market_flavor": "3조각 투척! 메카비둘기·구구황제 노릴 때 강추.",
		"desc": "3칸(3개치) · 3조각 투척! 닭둘기·메카비둘기·참새 대장떼 확률 UP!",
	},
	# --- 🍘 과자 계열 (까마귀 · 갈매기) ---
	{
		"id": "snack_shrimp", "family": "snack", "size": 1, "price": 900,
		"icon": "🦐", "name": "새우깡", "color": Color("#f7a072"),
		"short_tag": "까마귀·갈매기", "seller": "은빛강 매점", "manner_temp": 38.5,
		"market_flavor": "은빛강 갈매기·까마귀 최애 국민 과자.",
		"desc": "1칸 · 은빛강 국룰 과자. 까마귀·갈매기가 고르게 찾아온다.",
	},
	{
		"id": "snack_chips", "family": "snack", "size": 2, "price": 2800,
		"icon": "✨", "name": "감자칩 봉지", "color": Color("#ffe066"),
		"short_tag": "까마귀 동전 ×2", "seller": "구포동 편의점", "manner_temp": 37.6,
		"market_flavor": "바스락 소리에 까마귀가 동전을 두 배로 물어옵니다!",
		"desc": "2칸(2개치) · 까마귀가 몰려오고 동전을 2배로 물어온다!",
	},
	{
		"id": "snack_popcorn", "family": "snack", "size": 3, "price": 6200,
		"icon": "🍿", "name": "대용량 팝콘통", "color": Color("#fff3b0"),
		"short_tag": "갈매기 연쇄↑", "seller": "구포역 영화관", "manner_temp": 39.0,
		"market_flavor": "3조각 폭격! 편대장 갈매기·탈출 펭귄 저격용.",
		"desc": "3칸(3개치) · 갈매기가 몰려오고 추가 호출·편대 갈매기 확률 UP!",
	},
	# --- 🥫 사료 계열 (쥐 · 고양이) ---
	{
		"id": "feed_kibble", "family": "feed", "size": 1, "price": 900,
		"icon": "🥫", "name": "길냥이 사료", "color": Color("#b07d62"),
		"short_tag": "쥐·고양이", "seller": "구포동 동물병원", "manner_temp": 40.8,
		"market_flavor": "가성비 좋은 1칸 기본 사료. 쥐와 고양이가 고르게 옴.",
		"desc": "1칸 · 무난한 건사료. 쥐·고양이가 고르게 찾아온다.",
	},
	{
		"id": "feed_cheese", "family": "feed", "size": 2, "price": 2800,
		"icon": "🧀", "name": "치즈 덩어리", "color": Color("#ffd166"),
		"short_tag": "쥐 대형먹이↑", "seller": "모이동 마트", "manner_temp": 38.3,
		"market_flavor": "쥐·햄스터·땃쥐가 공짜 대형 먹이를 물어옵니다!",
		"desc": "2칸(2개치) · 쥐가 몰려오고 더 큰 먹이(2~3칸)를 물어온다!",
	},
	{
		"id": "feed_tuna", "family": "feed", "size": 3, "price": 6500,
		"icon": "🐟", "name": "대용량 참치캔", "color": Color("#4ea8de"),
		"short_tag": "고양이 고등급↑", "seller": "은빛동 수산시장", "manner_temp": 41.0,
		"market_flavor": "뚜껑 따면 너구리·삼색냥·황금 복고양이까지 총출동!",
		"desc": "3칸(3개치) · 고양이가 몰려오고 치즈태비·삼색냥 출현율 UP!",
	},
]

## ============================================================================
## 2. 🐾 도심 생물 30종 (6계열 × 5등급: 일반 / 변종 / 희귀 ×2 / 영웅 ×3 / 🌟유일 · ADR-014)
## ============================================================================
## tier 0 일반 · 1 변종 · 2 희귀(이번 투척 +100%) · 3 영웅(이번 투척 +200%) · 4 🌟유일(런당 1마리, 보유 중 영구 오라)
const CREATURES: Array[Dictionary] = [
	# --- 🕊️ 비둘기계 ---
	{
		"id": "pigeon_base", "base": "pigeon", "family": "bread", "tier": 0,
		"icon": "🕊️", "name": "집비둘기", "sell_price": 400, "scale": 1.0,
		"color": Color("#9ec1de"), "desc": "빵을 먹으면 비둘기 +1마리를 부른다. (총 +2×입소문)",
	},
	{
		"id": "pigeon_chicken", "base": "pigeon", "family": "bread", "tier": 1,
		"icon": "🍗", "name": "닭둘기", "sell_price": 700, "scale": 1.38,
		"color": Color("#e9c46a"), "desc": "덩치값(+2) + 호출(+2)! (총 +4×입소문)",
	},
	{
		"id": "pigeon_hen", "base": "pigeon", "family": "bread", "tier": 2,
		"icon": "🐔", "name": "시장 탈출 토종닭", "sell_price": 1400, "scale": 1.42,
		"color": Color("#d62828"), "desc": "+3×입소문 + 이번 투척 비둘기계 ×2!",
	},
	{
		"id": "pigeon_mecha", "base": "pigeon", "family": "bread", "tier": 3,
		"icon": "🤖", "name": "메카비둘기", "sell_price": 2600, "scale": 1.25,
		"color": Color("#4cc9f0"), "desc": "전파 송출! +4×입소문 + 이번 투척 비둘기계 ×3!!",
	},
	{
		"id": "pigeon_emperor", "base": "pigeon", "family": "bread", "tier": 4,
		"icon": "👑", "name": "구포 구구황제", "sell_price": 12000, "scale": 1.45,
		"color": Color("#ffd60a"), "desc": "🌟유일! 즉시 +10×입소문 + 보유 시 모든 비둘기계 추가분 상시 +50%!",
	},
	# --- 🐦 참새계 ---
	{
		"id": "sparrow_base", "base": "sparrow", "family": "bread", "tier": 0,
		"icon": "🐦", "name": "동네 참새", "sell_price": 350, "scale": 0.72,
		"color": Color("#c88a55"), "desc": "작아서 2마리가 함께 온다. (×입소문)",
	},
	{
		"id": "sparrow_chick", "base": "sparrow", "family": "bread", "tier": 1,
		"icon": "🐤", "name": "문방구 병아리", "sell_price": 600, "scale": 0.80,
		"color": Color("#ffd166"), "desc": "귀여워서 4마리가 우르르 함께 온다! (×입소문)",
	},
	{
		"id": "sparrow_bushtit", "base": "sparrow", "family": "bread", "tier": 2,
		"icon": "🍡", "name": "찹쌀떡 뱁새", "sell_price": 1300, "scale": 0.70,
		"color": Color("#f8edeb"), "desc": "+4×입소문 + 이번 투척 참새계 ×2!",
	},
	{
		"id": "sparrow_parrot", "base": "sparrow", "family": "bread", "tier": 3,
		"icon": "🦜", "name": "탈출 모란앵무", "sell_price": 2500, "scale": 0.95,
		"color": Color("#80ed99"), "desc": "+5×입소문 + 이번 투척 참새계 ×3!!",
	},
	{
		"id": "sparrow_owl", "base": "sparrow", "family": "bread", "tier": 4,
		"icon": "🦉", "name": "천연기념물 소쩍새", "sell_price": 12000, "scale": 1.10,
		"color": Color("#ffd60a"), "desc": "🌟유일! 즉시 +10×입소문 + 보유 시 참새계 투척마다 +3×입소문 상시 합류!",
	},
	# --- 🐦‍⬛ 까마귀계 ---
	{
		"id": "crow_base", "base": "crow", "family": "snack", "tier": 0,
		"icon": "🐦‍⬛", "name": "큰부리까마귀", "sell_price": 500, "scale": 1.05,
		"color": Color("#3a3f4b"), "desc": "과자를 먹으면 반짝이는 동전(₩1,800)을 물어온다.",
	},
	{
		"id": "crow_magpie", "base": "crow", "family": "snack", "tier": 1,
		"icon": "🐦", "name": "모이동 까치", "sell_price": 800, "scale": 1.10,
		"color": Color("#e5e5e5"), "desc": "길조! 은화(₩3,600)를 물어다 준다!",
	},
	{
		"id": "crow_kestrel", "base": "crow", "family": "snack", "tier": 2,
		"icon": "🦅", "name": "은빛강 황조롱이", "sell_price": 1600, "scale": 1.12,
		"color": Color("#bc6c25"), "desc": "반짝이 보물(₩6,500)을 물어다 준다!",
	},
	{
		"id": "crow_chaebol", "base": "crow", "family": "snack", "tier": 3,
		"icon": "💎", "name": "재벌 까마귀", "sell_price": 3000, "scale": 1.25,
		"color": Color("#ffd700"), "desc": "강남에서 지폐 뭉치(₩15,000)를 툭 떨어뜨리고 간다!!",
	},
	{
		"id": "crow_eagle", "base": "crow", "family": "snack", "tier": 4,
		"icon": "🦅", "name": "금융섬 월가 독수리", "sell_price": 12000, "scale": 1.45,
		"color": Color("#ffd60a"), "desc": "🌟유일! 즉시 ₩12,000 + 보유 시 매일 저녁 배당금 +₩3,000 자동 상납!",
	},
	# --- 🌊 갈매기계 ---
	{
		"id": "seagull_base", "base": "seagull", "family": "snack", "tier": 0,
		"icon": "🌊", "name": "은빛강 갈매기", "sell_price": 450, "scale": 1.12,
		"color": Color("#f1f5f9"), "desc": "28% 확률로 갈매기 +2마리를 부른다. (×입소문)",
	},
	{
		"id": "seagull_duck", "base": "seagull", "family": "snack", "tier": 1,
		"icon": "🦆", "name": "은빛강 청둥오리", "sell_price": 750, "scale": 1.15,
		"color": Color("#2d6a4f"), "desc": "50% 확률로 갈매기계 +4마리를 부른다! (×입소문)",
	},
	{
		"id": "seagull_gang", "base": "seagull", "family": "snack", "tier": 2,
		"icon": "🕶️", "name": "깡패 갈매기", "sell_price": 1500, "scale": 1.28,
		"color": Color("#90e0ef"), "desc": "+3×입소문 + 이번 투척 갈매기계 ×2!",
	},
	{
		"id": "seagull_squad", "base": "seagull", "family": "snack", "tier": 3,
		"icon": "✈️", "name": "편대장 갈매기", "sell_price": 2800, "scale": 1.35,
		"color": Color("#00bbf9"), "desc": "+4×입소문 + 이번 투척 갈매기계 ×3 + 35% 1연쇄(+200%)!!",
	},
	{
		"id": "seagull_penguin", "base": "seagull", "family": "snack", "tier": 4,
		"icon": "🐧", "name": "아쿠아리움 탈출 펭귄", "sell_price": 12000, "scale": 1.45,
		"color": Color("#ffd60a"), "desc": "🌟유일! 즉시 +10×입소문 + 보유 시 갈매기계 호출·연쇄 확률 상시 +20%!",
	},
	# --- 🐭 쥐계 ---
	{
		"id": "rat_base", "base": "rat", "family": "feed", "tier": 0,
		"icon": "🐭", "name": "골목 시궁쥐", "sell_price": 400, "scale": 1.0,
		"color": Color("#8d99ae"), "desc": "어디서 주운 1칸 먹이를 하나 물어다 준다.",
	},
	{
		"id": "rat_hamster", "base": "rat", "family": "feed", "tier": 1,
		"icon": "🐹", "name": "탈출 골든햄스터", "sell_price": 700, "scale": 1.05,
		"color": Color("#f4a261"), "desc": "1~2칸 먹이를 물어다 준다! (2칸 60%)",
	},
	{
		"id": "rat_shrew", "base": "rat", "family": "feed", "tier": 2,
		"icon": "🦔", "name": "뾰족코 땃쥐", "sell_price": 1400, "scale": 0.95,
		"color": Color("#6c584c"), "desc": "2칸 특화 먹이를 확정으로 물어다 준다!",
	},
	{
		"id": "rat_chef", "base": "rat", "family": "feed", "tier": 3,
		"icon": "👨‍🍳", "name": "요리사 쥐", "sell_price": 2400, "scale": 1.20,
		"color": Color("#fefae0"), "desc": "3칸 대형 먹이(바게트·팝콘·참치캔)를 확정으로 물어다 준다!!",
	},
	{
		"id": "rat_capybara", "base": "rat", "family": "feed", "tier": 4,
		"icon": "🦫", "name": "유자 올린 카피바라", "sell_price": 12000, "scale": 1.50,
		"color": Color("#ffd60a"), "desc": "🌟유일! 즉시 3칸 먹이 + 보유 시 매일 밤 3칸 대형 먹이 1개 공짜 택배!",
	},
	# --- 🐱 고양이계 ---
	{
		"id": "cat_base", "base": "cat", "family": "feed", "tier": 0,
		"icon": "🐱", "name": "고등어 길냥이", "sell_price": 600, "scale": 1.0,
		"color": Color("#adb5bd"), "desc": "보답으로 다음 날 아침 비둘기 +3×입소문을 물고 온다.",
	},
	{
		"id": "cat_cheese", "base": "cat", "family": "feed", "tier": 1,
		"icon": "🍊", "name": "치즈태비 뚱냥이", "sell_price": 900, "scale": 1.25,
		"color": Color("#f4a261"), "desc": "다음 날 아침 비둘기 +7×입소문을 한가득 물고 온다!",
	},
	{
		"id": "cat_raccoon", "base": "cat", "family": "feed", "tier": 2,
		"icon": "🦝", "name": "은빛강 야생 너구리", "sell_price": 1800, "scale": 1.20,
		"color": Color("#6b705c"), "desc": "다음 날 아침 비둘기 +14×입소문을 몰고 온다!",
	},
	{
		"id": "cat_calico", "base": "cat", "family": "feed", "tier": 3,
		"icon": "🦁", "name": "동네 대장 삼색냥", "sell_price": 3200, "scale": 1.32,
		"color": Color("#e76f51"), "desc": "다음 날 아침 어제 공원 증가분만큼 한 번 더(+100%)!! (하루 1회 · 최소 +12×입소문)",
	},
	{
		"id": "cat_lucky", "base": "cat", "family": "feed", "tier": 4,
		"icon": "⛩️", "name": "구포구 황금 복고양이", "sell_price": 12000, "scale": 1.45,
		"color": Color("#ffd60a"), "desc": "🌟유일! 즉시 +10×입소문 + 보유 시 매일 아침 어제 증가분 +50% 상시 보은!",
	},
]

## (ADR-014) v4.2 이전 세이브의 생물 ID → v4.3 ID (등급이 바뀐 종을 같은 등급의 새 종으로 옮김)
const LEGACY_CREATURE_IDS: Dictionary = {
	"sparrow_chubby": "sparrow_chick",
	"sparrow_king": "sparrow_parrot",
	"crow_gem": "crow_magpie",
	"seagull_gang": "seagull_duck",
	"rat_fat": "rat_hamster",
}

## ============================================================================
## 3. 🎒 장비 20종 (4부위 × 5종 · 심플 1줄 효과 · 엄격한 장착 or 버리기)
## ============================================================================
const EQUIPMENTS: Array[Dictionary] = [
	# --- 🎩 모자 (5종) ---
	{
		"id": "hat_baker", "slot": "hat", "price": 4500, "bag_bonus": 0, "no_size1": false,
		"icon": "🧢", "name": "빵집 알바 모자",
		"short_tag": "비둘기 +1↑", "seller": "모이동 제빵사", "manner_temp": 38.2,
		"market_flavor": "알바 그만두고 급처해요. 빵 냄새 좀 배어있음.",
		"desc": "비둘기계가 친구를 1마리 더 부른다! (+비둘기계 고등급 확률↑)",
	},
	{
		"id": "hat_chick", "slot": "hat", "price": 4200, "bag_bonus": 0, "no_size1": false,
		"icon": "🐣", "name": "노란 병아리 비니",
		"short_tag": "참새 +1↑", "seller": "구포동 뜨개장인", "manner_temp": 39.1,
		"market_flavor": "쓰고 나가면 참새들이 자꾸 따라와요. 네고 가능.",
		"desc": "참새계가 1마리씩 더 몰려온다! (+참새계 고등급 확률↑)",
	},
	{
		"id": "hat_shades", "slot": "hat", "price": 4000, "bag_bonus": 0, "no_size1": false,
		"icon": "🕶️", "name": "반짝이 선글라스",
		"short_tag": "까마귀 +₩1.2k", "seller": "은빛동 버스커", "manner_temp": 36.8,
		"market_flavor": "너무 반짝여서 까마귀가 훔쳐가려 함. 직거래만.",
		"desc": "까마귀가 동전을 물어올 때 +₩1,200 추가!",
	},
	{
		"id": "hat_captain", "slot": "hat", "price": 4800, "bag_bonus": 0, "no_size1": false,
		"icon": "⚓", "name": "은빛강 선장 모자",
		"short_tag": "갈매기 +1·연쇄↑", "seller": "은빛동 유람선장", "manner_temp": 40.5,
		"market_flavor": "오리배 10년 경력. 갈매기들 기강 잡기 딱 좋음.",
		"desc": "갈매기계 호출 성공 시 +1마리 추가 & 편대 연쇄 확률 UP! (+갈매기계 고등급 확률↑)",
	},
	{
		"id": "hat_catband", "slot": "hat", "price": 5200, "bag_bonus": 0, "no_size1": false,
		"icon": "🐱", "name": "고양이 귀 헤어밴드",
		"short_tag": "보은 +3↑", "seller": "구포동 캣맘", "manner_temp": 41.2,
		"market_flavor": "이거 쓰면 동네 냥이들이 아는 척해요. 깨끗함.",
		"desc": "고양이계 보은 비둘기 +3마리 추가! (+고양이계 고등급 확률↑)",
	},
	# --- 🧥 상의 (5종) ---
	{
		"id": "top_hoodie", "slot": "top", "price": 3800, "bag_bonus": 0, "no_size1": false,
		"icon": "👕", "name": "늘어난 회색 후드티",
		"short_tag": "1칸 참새 +1", "seller": "구포동 301호", "manner_temp": 36.5,
		"market_flavor": "목 좀 늘어났는데 공원 마실용으론 최고입니다.",
		"desc": "1칸 먹이를 던질 때마다 참새 1마리가 덤으로 따라온다!",
	},
	{
		"id": "top_apron", "slot": "top", "price": 4600, "bag_bonus": 0, "no_size1": false,
		"icon": "🥼", "name": "빵집 앞치마",
		"short_tag": "빵 비둘기 +2", "seller": "모이동 빵집사장", "manner_temp": 38.9,
		"market_flavor": "주머니에 빵가루 기본 내장. 세탁 안 하고 드림.",
		"desc": "빵 계열을 던지면 부스러기가 남아 비둘기 +2마리 추가!",
	},
	{
		"id": "top_vest", "slot": "top", "price": 4400, "bag_bonus": 0, "no_size1": false,
		"icon": "🧥", "name": "편의점 알바 조끼",
		"short_tag": "과자 +₩1.5k", "seller": "구포역 야간알바", "manner_temp": 37.1,
		"market_flavor": "동전 굴러다니는 주머니 맛집. 쿨거래 시 500원 깎음.",
		"desc": "과자 계열을 던지면 50% 확률로 ₩1,500 동전을 줍는다!",
	},
	{
		"id": "top_padding", "slot": "top", "price": 5000, "bag_bonus": 0, "no_size1": false,
		"icon": "🦺", "name": "동네 캣대디 패딩",
		"short_tag": "사료 고양이↑", "seller": "은빛동 집사", "manner_temp": 42.0,
		"market_flavor": "사료 냄새가 살짝 나서 길냥이들이 반겨줍니다.",
		"desc": "사료 계열을 던지면 고양이 등장 확률이 크게 오른다!",
	},
	{
		"id": "top_tank", "slot": "top", "price": 6800, "bag_bonus": 0, "no_size1": false,
		"icon": "🏋️", "name": "헬스장 민소매",
		"short_tag": "3칸 +1조각", "seller": "구포동 헬창", "manner_temp": 37.4,
		"market_flavor": "3대 500 투척 가능. 큰 빵 던질 때 어깨 안 낌.",
		"desc": "3칸 대형 먹이를 던지면 1개치를 더 뿌린다! (3→4개치)",
	},
	# --- 🎒 가방 (5종) ---
	{
		"id": "bag_plastic", "slot": "bag", "price": 3500, "bag_bonus": 1, "no_size1": false,
		"icon": "🛍️", "name": "편의점 비닐봉지(대)",
		"short_tag": "가방 +1칸", "seller": "모이동 자취생", "manner_temp": 36.5,
		"market_flavor": "100원 주고 산 건데 튼튼해서 프리미엄 붙였습니다.",
		"desc": "먹이 가방 +1칸 확장!",
	},
	{
		"id": "bag_backpack", "slot": "bag", "price": 6200, "bag_bonus": 2, "no_size1": false,
		"icon": "🎒", "name": "낡은 대학생 백팩",
		"short_tag": "가방 +2칸", "seller": "구포대 복학생", "manner_temp": 37.9,
		"market_flavor": "전공책 빼면 빵이 엄청 들어가요. 지퍼 멀쩡함.",
		"desc": "먹이 가방 +2칸 확장!",
	},
	{
		"id": "bag_costco", "slot": "bag", "price": 8500, "bag_bonus": 3, "no_size1": true,
		"icon": "🛒", "name": "창고마트 장바구니",
		"short_tag": "가방 +3칸·1칸×", "seller": "은빛동 대량구매러", "manner_temp": 38.6,
		"market_flavor": "엄청 큰데 작은 식빵 넣으면 바닥에서 못 찾음.",
		"desc": "먹이 가방 +3칸!! 대신 1칸 소형 먹이는 넣을 수 없다!",
	},
	{
		"id": "bag_carrot", "slot": "bag", "price": 5600, "bag_bonus": 1, "no_size1": false,
		"icon": "📦", "name": "구구 무료나눔 박스",
		"short_tag": "가방+1·쥐선택", "seller": "구포동 나눔천사", "manner_temp": 43.1,
		"market_flavor": "쥐들이 먹이 물어올 때 골라 담기 좋은 명품 박스.",
		"desc": "먹이 가방 +1칸 + 쥐가 물어오는 먹이를 2개 중 골라 챙긴다!",
	},
	{
		"id": "bag_lunch", "slot": "bag", "price": 5800, "bag_bonus": 0, "no_size1": false,
		"icon": "🧊", "name": "보온 도시락 가방",
		"short_tag": "2칸↑ 다음날 +4", "seller": "모이동 직장인", "manner_temp": 38.0,
		"market_flavor": "따뜻한 냄새가 오래가서 다음 날 아침에도 새가 옴.",
		"desc": "2칸 이상 먹이를 던지면 다음 날 아침 비둘기 +4마리가 더 온다!",
	},
	# --- 💍 소지품 (5종) ---
	{
		"id": "acc_bell", "slot": "acc", "price": 5500, "bag_bonus": 0, "no_size1": false,
		"icon": "🔔", "name": "고양이 방울 목걸이",
		"short_tag": "보은 35% ×2", "seller": "구포동 냥집사", "manner_temp": 39.4,
		"market_flavor": "딸랑거리면 다음 날 길냥이가 비둘기 두 배로 데려옴.",
		"desc": "다음 날 고양이 보은이 터질 때 35% 확률로 2배로 물고 온다!",
	},
	{
		"id": "acc_coin", "slot": "acc", "price": 3600, "bag_bonus": 0, "no_size1": false,
		"icon": "🪙", "name": "행운의 500원 동전",
		"short_tag": "첫 갱신 무료", "seller": "구포역 앞", "manner_temp": 36.9,
		"market_flavor": "자판기 밑에서 주운 행운의 동전. 시세 보기 좋음.",
		"desc": "스마트폰 중고마켓 첫 번째 새로고침이 매일 무료!",
	},
	{
		"id": "acc_cheese", "slot": "acc", "price": 4800, "bag_bonus": 0, "no_size1": false,
		"icon": "🧀", "name": "주머니 속 묵은 치즈",
		"short_tag": "첫 투척 쥐 확정", "seller": "모이동 치즈덕후", "manner_temp": 35.8,
		"market_flavor": "유통기한은 살짝 지났는데 쥐들이 미쳐 날뜁니다.",
		"desc": "매일 첫 투척에 쥐 1마리가 무조건 함께 튀어나온다!",
	},
	{
		"id": "acc_phone", "slot": "acc", "price": 4500, "bag_bonus": 0, "no_size1": false,
		"icon": "📱", "name": "중고 구구폰",
		"short_tag": "동물 판매 +50%", "seller": "구포동 폰팔이", "manner_temp": 37.2,
		"market_flavor": "액정 미세 기스 있음. 이걸로 올리면 비싸게 팔림!",
		"desc": "중고마켓에 동물을 팔 때 판매 금액 +50% 추가!",
	},
	{
		"id": "acc_clip", "slot": "acc", "price": 6200, "bag_bonus": 0, "no_size1": false,
		"icon": "🍞", "name": "식빵 클립",
		"short_tag": "막타 +1회", "seller": "모이동 빵집알바", "manner_temp": 37.8,
		"market_flavor": "식빵 다 먹고 클립만 남아서 급처. 네고 사절.",
		"desc": "하루 마지막 먹이를 던질 때 1개치를 공짜로 한 번 더 뿌린다!",
	},
]

## ============================================================================
## 4. 🏛️ 단일 구역(구포구) 총 9차 연속 마감 목표 (ADR-017 개정 · 3일마다 구청 시위 · 기본 27일 + 재도전 · 군단 누적!)
## ============================================================================
const DEADLINES: Array[Dictionary] = [
	{
		"num": 1, "target": 19.0, "reward": 3000, "hype": 1, "landmark": "plaza_statue",
		"title": "1차 구포구청 시위", "quote": "구청 직원: \"저기... 비둘기 19마리랑 뭐 하시는 거예요?\"",
		"sky_top": Color("#48a9e6"), "sky_hor": Color("#d8f3ff"),
	},
	{
		"num": 2, "target": 99.0, "reward": 5000, "hype": 3, "landmark": "yeonnam_bakery",
		"title": "2차 구포구청 시위", "quote": "경비실: \"어제보다 늘었네? 정문 바리케이드 쳐!!\"",
		"sky_top": Color("#4399dd"), "sky_hor": Color("#cbeeff"),
	},
	{
		"num": 3, "target": 999.0, "reward": 7500, "hype": 20, "landmark": "hongdae_stage",
		"title": "3차 구포구청 시위", "quote": "민원실장: \"민원 창구가 새 소리로 안 들립니다!!\"",
		"sky_top": Color("#3b8ad4"), "sky_hor": Color("#c4e4ff"),
	},
	{
		"num": 4, "target": 9999.0, "reward": 9500, "hype": 150, "landmark": "hanriver_ramen",
		"title": "4차 구포구청 시위", "quote": "뉴스 속보: \"구포구 하늘이 까맣습니다! 9,999마리 집결!\"",
		"sky_top": Color("#5578c7"), "sky_hor": Color("#f5d7b3"),
	},
	{
		"num": 5, "target": 99999.0, "reward": 14000, "hype": 1200, "landmark": "hongdae_exit",
		"title": "5차 구포구청 시위 (보름)", "quote": "구청장: \"옥상 헬기가 못 뜹니다!! 비둘기 99,999마리?!\"",
		"sky_top": Color("#5d6ab8"), "sky_hor": Color("#f4c29f"),
	},
	{
		"num": 6, "target": 999999.0, "reward": 20000, "hype": 8000, "landmark": "",
		"title": "6차 구포구청 시위", "quote": "재난문자: \"[한울시] 구포구 일대 999,999마리 조류 집회 주의\"",
		"sky_top": Color("#635aa8"), "sky_hor": Color("#ffaa85"),
	},
	{
		"num": 7, "target": 9999999.0, "reward": 30000, "hype": 60000, "landmark": "",
		"title": "7차 구포구청 시위", "quote": "구청장: \"제발 협상합시다!! 월세 조례 써드릴게!!\"",
		"sky_top": Color("#564592"), "sky_hor": Color("#ff8c6b"),
	},
	{
		"num": 8, "target": 99999999.0, "reward": 45000, "hype": 450000, "landmark": "",
		"title": "8차 구포구청 시위 — 결전 전야", "quote": "한울시청: \"한울시 전체가 비둘기 날갯짓 소리로 진동합니다!\"",
		"sky_top": Color("#4d3c88"), "sky_hor": Color("#ff9a6a"),
	},
	{
		"num": 9, "target": 999999999.0, "reward": 999999, "hype": 3200000, "landmark": "mapo_office",
		"title": "9차 최종 결전 — 999,999,999마리!", "quote": "🏆 초대 《구구구청장》 김구구 취임!! (월세 면제 조례 제정!)",
		"sky_top": Color("#3c2f74"), "sky_hor": Color("#ffd166"),
	},
]

## ============================================================================
## 5. 🎲 귀갓길 돌발 이벤트 (먹이 가방 영구 +1칸 등)
## ============================================================================
const EVENTS: Array[Dictionary] = [
	{
		"id": "grandma_basket", "icon": "🧺", "title": "할머니의 장바구니 나눔",
		"desc": "집으로 돌아가는 골목에서 동네 할머니가 튼튼한 장바구니를 건네주신다!\n\"학생, 빵봉투가 찢어지겠네. 이거 써!\"",
		"opt_a_label": "🧺 \"감사합니다!\" (먹이 가방 영구 +1칸!)",
		"opt_b_label": "🥐 \"빵만 주셔도...\" (소금빵 2개 택배 받기)",
	},
	{
		"id": "rider_bag", "icon": "🛵", "title": "배달 기사님의 여분 보온백",
		"desc": "편의점 앞에서 쉬던 배달 기사님이 남는 보온백을 싸게 넘겨준다고 한다.",
		"opt_a_label": "🛵 ₩2,500 주고 사기 (먹이 가방 영구 +1칸!)",
		"opt_b_label": "📦 거절하고 무료 중고 장비 택배 1개 줍기",
	},
	{
		"id": "cat_meeting", "icon": "🐱", "title": "골목 길냥이 대집회 목격",
		"desc": "자취방 앞 골목에 동네 대장 삼색냥과 길냥이들이 둥글게 모여 회의 중이다!",
		"opt_a_label": "🐟 참치 나눠주기 (내일 아침 삼색냥 2배 보은 확정!)",
		"opt_b_label": "💰 조용히 지나가기 (바닥에서 ₩3,500 줍기)",
	},
]

## ============================================================================
## 6. 🌳 영구 인크리멘탈 업그레이드 (🏛️ 민원 도장 — 다음 판이 확실히 세지는 6노드!)
## ============================================================================
const META_UPGRADES: Array[Dictionary] = [
	{
		"id": "meta_bag", "icon": "🎒", "name": "기본 가방 확장", "max_lv": 3, "base_cost": 3, "cost_step": 3,
		"desc": "레벨당 영구 기본 가방 용량 +1칸! (최대 +3칸)",
	},
	{
		"id": "meta_cash", "icon": "💵", "name": "취업준비 시드머니", "max_lv": 5, "base_cost": 2, "cost_step": 2,
		"desc": "레벨당 시작 자금 +₩1,500 추가!",
	},
	{
		"id": "meta_rare", "icon": "✨", "name": "희귀 변종 자석", "max_lv": 5, "base_cost": 2, "cost_step": 2,
		"desc": "레벨당 고등급 출현 확률 UP! (희귀 +1.5% · 영웅 +2.5% · 🌟유일 +0.12%)",
	},
	{
		"id": "meta_gold", "icon": "🐦‍⬛", "name": "반짝이 시세 조작", "max_lv": 5, "base_cost": 2, "cost_step": 2,
		"desc": "레벨당 까마귀 동전 & 중고마켓 동물 판매가 +20%!",
	},
	{
		"id": "meta_start_army", "icon": "🕊️", "name": "단골 비둘기 소집", "max_lv": 5, "base_cost": 2, "cost_step": 3,
		"desc": "시작부터 단골 비둘기 합류! (3 → 6 → 10 → 14 → 18마리)",
	},
	{
		"id": "meta_police", "icon": "🚓", "name": "동네 순경 인맥", "max_lv": 2, "base_cost": 4, "cost_step": 5,
		"desc": "레벨당 경찰 신고 허용 한도 +1회! (기본 3회 → 최대 5회)",
	},
]

static func get_meta_def(mid: String) -> Dictionary:
	for m in META_UPGRADES:
		if str(m["id"]) == mid:
			return m
	return {}

## ============================================================================
## 조회 & 포맷 유틸
## ============================================================================
static func get_bait(bait_id: String) -> Dictionary:
	for b in BAITS:
		if str(b["id"]) == bait_id:
			return b
	return BAITS[0]

static func get_creature(cid: String) -> Dictionary:
	for c in CREATURES:
		if str(c["id"]) == cid:
			return c
	return CREATURES[0]

static func get_equip(eid: String) -> Dictionary:
	for e in EQUIPMENTS:
		if str(e["id"]) == eid:
			return e
	return {}

static func fmt_num(v: float) -> String:
	# ADR-017: 반올림 금지(버림) — 999,999,999가 "10.00억", 99,999가 "10.0만"으로 보이지 않게
	var n: float = maxf(0.0, floor(v + 0.0001))
	if n >= 100000000.0:
		var eok: float = n / 100000000.0
		return "%.2f억" % (floor(eok * 100.0) / 100.0) if eok < 10.0 else "%.1f억" % (floor(eok * 10.0) / 10.0)
	if n >= 10000.0:
		var man: float = n / 10000.0
		return "%.1f만" % (floor(man * 10.0) / 10.0) if man < 100.0 else "%d만" % int(floor(man))
	return _add_commas(int(n))

## ADR-017: 시위 목표 머릿수는 "9가 줄줄이" 보이도록 축약 없이 콤마 전체 표기 (999,999,999)
static func fmt_target(v: float) -> String:
	return _add_commas(int(maxf(0.0, floor(v + 0.0001))))

static func fmt_won(amount: int) -> String:
	return "₩%s" % _add_commas(maxi(0, amount))

static func _add_commas(n: int) -> String:
	var s: String = str(n)
	var out: String = ""
	var cnt: int = 0
	for i in range(s.length() - 1, -1, -1):
		if cnt > 0 and cnt % 3 == 0:
			out = "," + out
		out = s[i] + out
		cnt += 1
	return out

## ============================================================================
## 💬 ADR-027 구구마켓 `동네생활` 주민 커뮤니티 글 (ui_layout_spec.md v3.4 기준표)
## stage: 0 초반(1~3차) · 1 중반(4~6차) · 2 후반(7~9차)
## cat: news 구포구속보 · question 우리동네질문 · sighting 목격담 · life 일상(전체 칩에만)
## photo: 대표 글 현장 제보 사진 키 (plaza=ui_comm_photo_01_plaza · rooftop=ui_comm_photo_02_rooftop · sky=추후 군집 스냅샷)
## ============================================================================
const COMMUNITY_CATEGORIES: Array[Dictionary] = [
	{"id": "all", "label": "전체"}, {"id": "news", "label": "구포구속보"},
	{"id": "question", "label": "우리동네질문"}, {"id": "sighting", "label": "목격담"},
]
const COMMUNITY_POSTS: Array[Dictionary] = [
	{"id": "c01", "stage": 0, "dong": "구포동", "tag": "구포동 질문", "cat": "question", "photo": "plaza",
		"text": "구청 앞 벤치에서 회색 후드 입은 청년이 식빵 찢어주던데 원래 저기 비둘기 많나요?"},
	{"id": "c02", "stage": 0, "dong": "모이동", "tag": "모이동 일상", "cat": "life", "photo": "",
		"text": "소금빵집 앞에 비둘기 한 20마리 줄 서 있는데 이거 오픈런 맞나요ㅋㅋ"},
	{"id": "c03", "stage": 0, "dong": "구포동", "tag": "구포동 목격", "cat": "sighting", "photo": "",
		"text": "아까 참새들이 우르르 모여들더니 벤치 옆에서 빵 부스러기 순삭하고 갔어요"},
	{"id": "c04", "stage": 0, "dong": "모이동", "tag": "모이동 꿀팁", "cat": "life", "photo": "",
		"text": "소금빵집 사장님이 그러는데 치즈 덩어리 뿌리면 쥐들이 공짜로 큰 먹이 물어온대요ㅋㅋ"},
	{"id": "c05", "stage": 1, "dong": "구포동", "tag": "구포동 속보", "cat": "news", "photo": "rooftop",
		"text": "지금 구포구청 2층 테라스 난간에 비둘기가 200마리 일렬로 앉아서 민원인 쳐다봄;; 무서워서 등본 못 떼겠어요"},
	{"id": "c06", "stage": 1, "dong": "은빛동", "tag": "은빛동 목격", "cat": "sighting", "photo": "",
		"text": "방금 길가에서 황금 모자 쓴 까마귀가 500원짜리 물고 구청 쪽으로 날아갔는데 제가 헛것 본 건가요?"},
	{"id": "c07", "stage": 1, "dong": "구포동", "tag": "구포동 분실", "cat": "sighting", "photo": "",
		"text": "우리집 골든햄스터가 치즈 냄새 맡고 구청 광장으로 탈출했습니다... 보신 분 제보 부탁해요"},
	{"id": "c08", "stage": 1, "dong": "모이동", "tag": "모이동 꿀팁", "cat": "question", "photo": "",
		"text": "길냥이한테 참치캔 까주면 다음 날 아침에 고맙다고 비둘기를 데려온다는데 진짜인가요?"},
	{"id": "c09", "stage": 1, "dong": "은빛동", "tag": "은빛동 속보", "cat": "news", "photo": "",
		"text": "아쿠아리움에서 펭귄 한 마리가 탈출해서 구포구청 쪽으로 뒤뚱뒤뚱 걸어갔답니다"},
	{"id": "c10", "stage": 2, "dong": "구포동", "tag": "구청 익명", "cat": "life", "photo": "",
		"text": "회색 후드 입은 청년분 제발 구청 앞에서 빵 그만 뿌려주세요 구청장님 출근을 못 합니다..."},
	{"id": "c11", "stage": 2, "dong": "구포동", "tag": "구포동 긴급", "cat": "news", "photo": "sky",
		"text": "구청 옥상 태양광 패널이 안 보입니다 전부 비둘기예요 하늘이 까매요!!"},
	{"id": "c12", "stage": 2, "dong": "한울시", "tag": "한울시 속보", "cat": "news", "photo": "",
		"text": "재난문자 받으신 분? 구포구 상공에 조류 수천만 마리 소용돌이 떴다고 비행기 우회한대요"},
	{"id": "c13", "stage": 2, "dong": "구포동", "tag": "구포동 일상", "cat": "life", "photo": "",
		"text": "이제 구포구청 정문 앞에서 구구 소리 내면 비둘기들이 길 터줍니다. 저도 입단할까 봐요"},
	{"id": "c14", "stage": 2, "dong": "모이동", "tag": "모이동 꿀팁", "cat": "life", "photo": "",
		"text": "유일 등급 대장 동물은 절대 중고마켓에 팔지 마세요! 한 번 팔면 평생 다시 안 온대요!"},
]
