extends RefCounted
class_name IncData

## ============================================================================
## 🕊️ 구구단: 쉬었음 청년의 비둘기 1억 마리 구청 시위 정복기 — 정통 로그라이트 에디션
## - 런당 15~20분 × 5~6회 반복(영구 메타 스킬트리 & 42종 장비 도감) = 1.5~2시간 분량!
## - 마포구 8개 구역 원정 + 구청장 보스 방해 규칙 + 배달 오토바이/단속반/한강 강풍 기믹!
## ============================================================================

const GOAL_PIGEONS: float = 100_000_000.0
const DAYS_PER_STAGE: int = 3
const BASE_THROWS_PER_DAY: int = 5
const BASE_REROLL_COST: float = 22.0

## 1. 🥐 빵 등급 7단계 (런 도중 깃털로 진화 — 실패 시 리셋, 메타 스킬로 비용·배율 보정!)
const BREAD_TIERS: Array[Dictionary] = [
	{"name": "편의점 유통기한 임박 식빵", "short": "폐기 식빵", "base_pigeons": 6.0, "feather_mult": 1.0, "cost": 0.0, "color": Color("#f3dfb5"), "size": 0.34},
	{"name": "연남동 갓 구운 소금빵", "short": "소금빵", "base_pigeons": 20.0, "feather_mult": 1.5, "cost": 85.0, "color": Color("#f4b942"), "size": 0.40},
	{"name": "홍대 마늘 바게트 폭탄", "short": "마늘 바게트", "base_pigeons": 72.0, "feather_mult": 2.4, "cost": 460.0, "color": Color("#e09f3e"), "size": 0.46},
	{"name": "상수동 수제 앙버터 치아바타", "short": "앙버터 빵", "base_pigeons": 290.0, "feather_mult": 4.0, "cost": 2600.0, "color": Color("#d97724"), "size": 0.52},
	{"name": "망원시장 대왕 고로케 박스", "short": "대왕 고로케", "base_pigeons": 1400.0, "feather_mult": 7.0, "cost": 16000.0, "color": Color("#e76f51"), "size": 0.58},
	{"name": "24K 황금 버터 크루아상", "short": "황금 크루아상", "base_pigeons": 7800.0, "feather_mult": 12.5, "cost": 110000.0, "color": Color("#ffd166"), "size": 0.65},
	{"name": "전설의 마포 황금 빵산", "short": "황금 빵산", "base_pigeons": 48000.0, "feather_mult": 22.0, "cost": 850000.0, "color": Color("#ffbe0b"), "size": 0.76},
]

## 2. 🌙 저녁 상점 영구(런 내) 업그레이드 5종
const SHOP_UPGRADES: Array[Dictionary] = [
	{"id": "mitosis", "icon": "🍞", "name": "빵 부스러기 세포분열", "desc": "빵 1개당 기본 비둘기 합류량 ×1.55 (복리)", "base_cost": 40.0, "cost_scale": 2.15, "max_level": 18},
	{"id": "multi_throw", "icon": "💥", "name": "손목 스냅 산탄 투척", "desc": "빵 1회 투척 시 잔디밭 산탄 빵 +1개", "base_cost": 75.0, "cost_scale": 2.75, "max_level": 8},
	{"id": "gugudan_hype", "icon": "📣", "name": "구구단 당근·SNS 입소문", "desc": "모든 투척 최종 비둘기 획득량 ×1.85 (복리)", "base_cost": 210.0, "cost_scale": 3.35, "max_level": 12},
	{"id": "hotspot_luck", "icon": "🎯", "name": "명당 비둘기 집결지 확장", "desc": "특수 명당 출현 수 증가 & 명당 배율 +22%", "base_cost": 95.0, "cost_scale": 2.4, "max_level": 8},
	{"id": "fever_boost", "icon": "🔥", "name": "홍대 피버 앰프 증폭", "desc": "피버 배율 +0.9× 증가 (기본 ×2.8)", "base_cost": 130.0, "cost_scale": 2.5, "max_level": 8},
]

## 3. 🎯 1인칭 잔디밭 명당 6종 + 🛵 돌발 스킬샷(배달 오토바이!)
const HOTSPOT_TYPES: Array[Dictionary] = [
	{"id": "fat_pigeon", "name": "닭둘기 패거리", "icon": "🍗", "species": "chicken_pigeon", "mult": 1.9, "feather_mult": 1.25, "radius": 2.4, "color": Color("#ff9f1c"), "min_stage": 0, "weight": 34, "basic": true},
	{"id": "magpie", "name": "연남동 까치 떼", "icon": "🦅", "species": "magpie", "mult": 2.3, "feather_mult": 1.9, "radius": 2.15, "color": Color("#3a86ff"), "min_stage": 0, "weight": 26, "basic": true},
	{"id": "citizen", "name": "소금빵 든 시민", "icon": "🚶", "species": "citizen", "mult": 2.2, "feather_mult": 1.45, "radius": 2.3, "color": Color("#2ec4b6"), "min_stage": 0, "weight": 24, "basic": false},
	{"id": "seagull", "name": "한강 갈매기 원정대", "icon": "🌊", "species": "seagull", "mult": 3.2, "feather_mult": 2.1, "radius": 2.2, "color": Color("#4cc9f0"), "min_stage": 1, "weight": 20, "basic": false},
	{"id": "cat_boss", "name": "연남동 치즈 냥이", "icon": "🐱", "species": "cat", "mult": 3.8, "feather_mult": 2.8, "radius": 2.35, "color": Color("#ff595e"), "min_stage": 2, "weight": 15, "basic": false},
	{"id": "golden_rat", "name": "황금 치즈 쥐", "icon": "🐭", "species": "rat", "mult": 4.8, "feather_mult": 3.8, "radius": 2.0, "color": Color("#ffd166"), "min_stage": 0, "weight": 11, "basic": false},
]

const DELIVERY_SCOOTER_DEF: Dictionary = {
	"id": "delivery_scooter",
	"name": "치킨 배달 오토바이",
	"icon": "🛵",
	"mult": 6.0,
	"feather_mult": 4.5,
	"color": Color("#ff595e"),
}

## 4. 🏛️ 마포구 8개 구역 로그라이트 시위 스테이지 + 구청장 보스 방해 규칙!
## boss_rule 키: "none", "ultrasound", "inflation", "rain", "inspector", "wind", "ban_basic", "final_boss"
const PROTEST_STAGES: Array[Dictionary] = [
	{
		"stage": 1,
		"district": "연트럴파크 벤치",
		"title": "1구역 · 연트럴파크 무료 식빵 배치!",
		"demand": "공원에 비둘기 전용 무료 식빵 급식소를 설치하라!",
		"target_pigeons": 150.0,
		"reward_feathers": 85.0,
		"stamp_reward": 12,
		"landmark_id": "plaza_statue",
		"landmark_name": "🗽 구구단 중앙 황금 동상",
		"boss_rule": "none",
		"boss_name": "📋 계도 기간 (방해 없음)",
		"boss_desc": "아직 구청이 방심 중! 명당 조준과 장비 시너지 감각을 익히자!",
		"sky_top": Color("#48a9e6"),
		"sky_hor": Color("#d8f3ff"),
		"mayor_pre": "마포구청장: \"겨우 벤치에 앉아 식빵 뜯는 백수가 3일 만에 150마리를 모은다고? 웃기고 있네!\"",
		"mayor_win": "마포구청장: \"헉! 벌써 150마리가 몰려왔어?! 무료 식빵 급식소 바로 승인한다!\"",
		"mayor_fail": "마포구청장: \"하하! 150마리도 못 모았군! 시위 강제 해산!! 민원 도장이나 챙겨서 다시 도전하게!\"",
	},
	{
		"stage": 2,
		"district": "연남동 소금빵 골목",
		"title": "2구역 · 연남동 소금빵 청년 반값!",
		"demand": "쉬었음 청년 & 비둘기에게 연남동 소금빵 50% 할인하라!",
		"target_pigeons": 1200.0,
		"reward_feathers": 260.0,
		"stamp_reward": 20,
		"landmark_id": "yeonnam_bakery",
		"landmark_name": "🥐 구구 소금빵 본점",
		"boss_rule": "ultrasound",
		"boss_name": "🔊 비둘기 퇴치 초음파",
		"boss_desc": "하루 첫 2번 투척은 초음파 간섭으로 배율 ×0.5! 후반 빵에 화력을 몰아라!",
		"sky_top": Color("#5aa9e6"),
		"sky_hor": Color("#ffe5b4"),
		"mayor_pre": "마포구청장: \"연남동 골목에 비둘기 퇴치 초음파를 틀어놨지! 1,200마리? 어림도 없다!\"",
		"mayor_win": "마포구청장: \"초음파를 뚫고 1,200마리가 소금빵집을 점령했어?! 항복!! 소금빵 반값 선언!!\"",
		"mayor_fail": "마포구청장: \"초음파 맛이 어때? 영구 스킬트리에서 집념을 키우고 다시 와라!\"",
	},
	{
		"stage": 3,
		"district": "홍대입구역 3번 출구",
		"title": "3구역 · 홍대 버스킹 비둘기 구역 지정!",
		"demand": "홍대입구 3번 출구 앞을 구구단 공식 버스킹 성지로 선포하라!",
		"target_pigeons": 9500.0,
		"reward_feathers": 950.0,
		"stamp_reward": 32,
		"landmark_id": "hongdae_exit",
		"landmark_name": "🚇 홍대 구구입구역 3번 출구",
		"boss_rule": "inflation",
		"boss_name": "💸 홍대 임대료·물가 폭등",
		"boss_desc": "저녁 상점 장비·리롤·업그레이드 비용 +35% 상승! 황금 쥐·배달 오토바이를 노려라!",
		"sky_top": Color("#4361ee"),
		"sky_hor": Color("#f7c6ff"),
		"mayor_pre": "마포구청장: \"홍대 물가가 얼만데! 당근마켓 장비값도 다 올랐다! 9,500마리 모아올 수 있겠나?\"",
		"mayor_win": "마포구청장: \"3번 출구 에스컬레이터가 비둘기 9,500마리로 막혔어!! 알았다, 구구단 버스킹 구역 인정!!\"",
		"mayor_fail": "마포구청장: \"물가 폭등 앞에 무릎 꿇었군! 황금 시너지와 메타 스킬을 챙겨서 재도전해라!\"",
	},
	{
		"stage": 4,
		"district": "상수동 카페거리",
		"title": "4구역 · 마포구 반지하 월세 50% 인하!",
		"demand": "청년 주거권 보장! 마포구 월세 절반 깎고 옥상 둥지 허용하라!",
		"target_pigeons": 85000.0,
		"reward_feathers": 3600.0,
		"stamp_reward": 48,
		"landmark_id": "hongdae_stage",
		"landmark_name": "🎸 상수·홍대 반값 월세 광장",
		"boss_rule": "rain",
		"boss_name": "🌧️ 상수동 갑작스런 소나기",
		"boss_desc": "명당을 빗맞추면 빵이 빗물에 눅눅해져 ×0.35! 명당·오토바이 정조준 필수!",
		"sky_top": Color("#4a5769"),
		"sky_hor": Color("#9db4c0"),
		"mayor_pre": "마포구청장: \"소나기까지 퍼붓는데 8.5만 마리? 빗물에 젖은 식빵은 비둘기도 안 먹어!!\"",
		"mayor_win": "마포구청장: \"비 맞으며 8.5만 마리가 떼창을 해?! 반값 월세 조례 긴급 통과!!\"",
		"mayor_fail": "마포구청장: \"빵이 다 젖어버렸구먼! 명당 자석이나 우산 장비를 찾아보게!\"",
	},
	{
		"stage": 5,
		"district": "합정역 사거리 광장",
		"title": "5구역 · 지하철 출퇴근 비둘기 무임승차!",
		"demand": "2·6호선 합정역 구구단 비둘기 전용 무임승차 게이트 신설하라!",
		"target_pigeons": 750000.0,
		"reward_feathers": 16000.0,
		"stamp_reward": 70,
		"landmark_id": "plaza_statue",
		"landmark_name": "🗽 구구단 중앙 황금 동상",
		"boss_rule": "inspector",
		"boss_name": "👮 마포구청 단속반 순찰!",
		"boss_desc": "잔디밭을 순찰하는 단속 공무원(붉은 구역) 근처에 던지면 빵 압수(×0.2)! 피해서 던져라!",
		"sky_top": Color("#3a86ff"),
		"sky_hor": Color("#caf0f8"),
		"mayor_pre": "마포구청장: \"이제 단속반을 직접 풀었다! 걸리면 빵 압수다! 75만 마리는 꿈도 꾸지 마!\"",
		"mayor_win": "마포구청장: \"단속반까지 비둘기 75만 마리한테 포위됐어!! 항복!! 무임승차 통과!!\"",
		"mayor_fail": "마포구청장: \"단속반에 빵 뺏겼지? 타이밍 보고 피해서 던지라고!\"",
	},
	{
		"stage": 6,
		"district": "망원 한강공원",
		"title": "6구역 · 한강 즉석라면 24시간 무료!",
		"demand": "망원 한강공원 즉석라면 무제한 무료 개방! (면발은 비둘기와 반반)",
		"target_pigeons": 6500000.0,
		"reward_feathers": 75000.0,
		"stamp_reward": 95,
		"landmark_id": "hanriver_ramen",
		"landmark_name": "🍜 망원 구구 무료 라면 보급소",
		"boss_rule": "wind",
		"boss_name": "💨 한강 칼바람 강풍!",
		"boss_desc": "빵이 날아갈 때 바람 방향(화살표)으로 휘어진다! 바람 반대편을 노려 리드샷하라!",
		"sky_top": Color("#0077b6"),
		"sky_hor": Color("#90e0ef"),
		"mayor_pre": "마포구청장: \"한강 강풍에 빵이 다 날아갈 텐데 650만 마리를 어떻게 모아!\"",
		"mayor_win": "마포구청장: \"강풍을 타고 650만 마리가 라면 기계 앞으로 착륙했어!! 한강 라면 24시간 무료 개방!!\"",
		"mayor_fail": "마포구청장: \"한강 바람에 조준이 빗나갔군! 메타 스킬 '한강 방풍 패딩'을 찍고 다시 와라!\"",
	},
	{
		"stage": 7,
		"district": "마포대교 북단 대행진",
		"title": "7구역 · 마포대교 비둘기 전용 차선 개통!",
		"demand": "마포대교 1차선을 구구단 대행진 전용 활주로로 개방하라!",
		"target_pigeons": 32000000.0,
		"reward_feathers": 360000.0,
		"stamp_reward": 135,
		"landmark_id": "yeonnam_bakery",
		"landmark_name": "🥐 구구 소금빵 본점",
		"boss_rule": "ban_basic",
		"boss_name": "🚫 닭둘기·까치 통행금지 + 단속반",
		"boss_desc": "일반 명당 금지(고배율 갈매기·냥이·황금 쥐만 출현!) + 단속반 순찰! 초고배율 승부!",
		"sky_top": Color("#ff7b00"),
		"sky_hor": Color("#ffd166"),
		"mayor_pre": "마포구청장: \"이제 마포구청 코앞이다! 통행금지와 단속반을 뚫고 3,200만 마리를 모아보시지!\"",
		"mayor_win": "마포구청장: \"마포대교가 3,200만 마리 비둘기 융단으로 덮였어!! 이제 본청만 남았다...!!\"",
		"mayor_fail": "마포구청장: \"3,200만 마리 문턱은 쉽지 않지! 전설·저주 장비 풀을 열어 미친 시너지를 짜보게!\"",
	},
	{
		"stage": 8,
		"district": "마포구청 본청 최종 결전",
		"title": "8구역 최종 결전 · 마포구 → 《구구구(區)》!",
		"demand": "1억 마리 비둘기 총궐기! 마포구청 접수 & 쉬었음 청년 초대 구청장 취임!",
		"target_pigeons": 100000000.0,
		"reward_feathers": 1500000.0,
		"stamp_reward": 300,
		"landmark_id": "mapo_office",
		"landmark_name": "🏛️ 구구구청 본청 & 구구입구역",
		"boss_rule": "final_boss",
		"boss_name": "🏛️ 구청장 총동원령 (초음파+강풍+단속반)",
		"boss_desc": "첫 빵 ×0.5 + 한강 강풍 + 단속반 순찰 총출동! 풀빌드 시너지로 1억 마리를 돌파하라!!",
		"sky_top": Color("#3c096c"),
		"sky_hor": Color("#ff6d00"),
		"mayor_pre": "마포구청장: \"최후의 대결이다 김구구! 모든 방해 공작을 총동원했다! 진짜 1억 마리를 넘기면 구청장 명패를 넘겨주지!!\"",
		"mayor_win": "마포구청장: \"1억 마리... 실화냐... 오늘부로 마포구는 《구구구(區)》다! 김구구 초대 구청장님, 취임을 축하합니다!!\"",
		"mayor_fail": "마포구청장: \"아깝군 김구구! 민원 도장으로 최종 메타 스킬을 마스터해서 1억 마리에 다시 도전하라!!\"",
	},
]

## 5. 🌳 영구 메타 스킬트리 ("쉬었음 청년의 집념" — 민원 도장 🏛️으로 영구 해금!)
const META_SKILLS: Array[Dictionary] = [
	{"id": "meta_pigeon_mult", "icon": "🕊️", "name": "구구단 전설의 입소문", "desc": "모든 런 비둘기 획득량 영구 ×1.35 (복리!)", "base_cost": 15, "cost_scale": 1.85, "max_lv": 8},
	{"id": "meta_start_feathers", "icon": "🪶", "name": "비상금 당근 적금", "desc": "매 런 시작 깃털 +40🪶 & 깃털 획득 +20%", "base_cost": 12, "cost_scale": 1.75, "max_lv": 6},
	{"id": "meta_extra_throw", "icon": "🥐", "name": "편의점 야간 알바 인맥", "desc": "하루 기본 빵 투척 횟수 +1회 영구 증가!", "base_cost": 45, "cost_scale": 2.6, "max_lv": 2},
	{"id": "meta_shop_slot", "icon": "📱", "name": "당근마켓 프리미엄 알림", "desc": "저녁 상점 장비 매물 칸 +1 (3→5칸!)", "base_cost": 28, "cost_scale": 2.4, "max_lv": 2},
	{"id": "meta_start_acc", "icon": "💍", "name": "중고 에코백 주머니", "desc": "런 시작 시 소지품 슬롯 +1칸 개방 상태로 시작!", "base_cost": 35, "cost_scale": 2.5, "max_lv": 2},
	{"id": "meta_legend_pool", "icon": "👑", "name": "홍대 숨은 명품 루트", "desc": "전설·저주(💀) 희귀 장비 상점 출현 확률 대폭 상승!", "base_cost": 22, "cost_scale": 2.0, "max_lv": 4},
	{"id": "meta_scooter_freq", "icon": "🛵", "name": "배달앱 치킨 할인 쿠폰", "desc": "치킨 배달 오토바이 출현 빈도 & 배율(+1.5×) 증가!", "base_cost": 18, "cost_scale": 1.9, "max_lv": 4},
	{"id": "meta_wind_resist", "icon": "🧥", "name": "한강 방풍 패딩", "desc": "한강 강풍 빵 휘어짐 35% 감소 (3레벨 시 완전 면역!)", "base_cost": 20, "cost_scale": 1.8, "max_lv": 3},
	{"id": "meta_boss_shield", "icon": "🛡️", "name": "민원실 단골 뻔뻔함", "desc": "초음파·소나기·단속반 페널티 완화 (+25% 회복)", "base_cost": 24, "cost_scale": 2.0, "max_lv": 3},
	{"id": "meta_reroll_disc", "icon": "🎲", "name": "당근 쿨거래 네고 스킬", "desc": "상점 리롤·장비 가격 영구 -10% 할인!", "base_cost": 18, "cost_scale": 1.85, "max_lv": 4},
	{"id": "meta_fever_start", "icon": "🔥", "name": "홍대 클럽 에너지 드링크", "desc": "피버 충전 속도 +25% & 피버 기본 배율 +0.6×", "base_cost": 22, "cost_scale": 1.95, "max_lv": 4},
	{"id": "meta_stamp_gain", "icon": "🏛️", "name": "시위 백서 출간", "desc": "런 종료 시 획득하는 🏛️ 민원 도장 +30% 증가!", "base_cost": 20, "cost_scale": 1.9, "max_lv": 4},
]

## 6. 🎒 장비 슬롯 & 5대 시너지 태그
const EQUIP_SLOT_META: Dictionary = {
	"hat": {"label": "🎩 모자", "short": "모자", "color": Color("#ffd166")},
	"top": {"label": "🧥 상의", "short": "상의", "color": Color("#ff6b6b")},
	"wings": {"label": "🎒 등·가방", "short": "가방", "color": Color("#4cc9f0")},
	"acc": {"label": "💍 소지품", "short": "소지품", "color": Color("#c77dff")},
}

const ACC_UNLOCK_COSTS: Array[float] = [0.0, 240.0, 2800.0]

const SYNERGY_TAGS: Dictionary = {
	"bread": {"name": "🥐 빵집 단골", "color": Color("#f4a261"), "mult2": 1.75, "mult3": 3.5},
	"spot": {"name": "🎯 명당 헌터", "color": Color("#4cc9f0"), "mult2": 2.1, "mult3": 4.4},
	"fever": {"name": "🔥 홍대 피버", "color": Color("#ff595e"), "mult2": 2.2, "mult3": 4.8},
	"combo": {"name": "⚡ 연쇄 콤보", "color": Color("#9b5de5"), "mult2": 0.42, "mult3": 1.0},
	"gold": {"name": "💰 황금 거위", "color": Color("#ffd166"), "mult2": 2.0, "mult3": 4.0},
}

## 7. 🛍️ 당근마켓 중고 장비 42종! (일반/고급/희귀/전설 + 💀 저주 리스크-리턴 8종!)
## 모든 장비는 도감에 영구 기록되며, 엄격한 「장착 or 버리기」 규칙을 따름!
const EQUIP_ITEMS: Array[Dictionary] = [
	# ===================== 🎩 모자 (10종) =====================
	{"id": "saltbread_beret", "slot": "hat", "rarity": "고급", "cursed": false, "icon": "🥐", "name": "연남동 소금빵 베레모", "cost": 65.0, "tags": ["bread", "spot"], "desc": "매 투척 ×1.85 · 명당 명중 시 추가 ×1.5!"},
	{"id": "newspaper_hat", "slot": "hat", "rarity": "일반", "cursed": false, "icon": "📰", "name": "접어 만든 구인신문 모자", "cost": 45.0, "tags": ["bread"], "desc": "매 투척 ×1.55 · 깃털 +25%!"},
	{"id": "beanie_hongdae", "slot": "hat", "rarity": "고급", "cursed": false, "icon": "🧶", "name": "홍대 인디 비니", "cost": 90.0, "tags": ["combo", "fever"], "desc": "2연속 이상 명당 콤보 시 ×2.2!"},
	{"id": "hongdae_shades", "slot": "hat", "rarity": "희귀", "cursed": false, "icon": "🕶️", "name": "홍대 힙스터 선글라스", "cost": 195.0, "tags": ["fever", "combo"], "desc": "매 투척 32% 즉시 피버 발동! 피버 중 ×2.1!"},
	{"id": "baker_toque", "slot": "hat", "rarity": "희귀", "cursed": false, "icon": "👨‍🍳", "name": "연남 파티시에 모자", "cost": 240.0, "tags": ["bread", "gold"], "desc": "현재 빵 등급 1단계당 ×1.45 곱연산!"},
	{"id": "protest_headband", "slot": "hat", "rarity": "희귀", "cursed": false, "icon": "🚩", "name": "결사투쟁 붉은 머리띠", "cost": 260.0, "tags": ["fever", "spot"], "desc": "3일차(D-Day) 모든 투척 ×3.2 대폭발!!"},
	{"id": "delivery_helmet", "slot": "hat", "rarity": "희귀", "cursed": false, "icon": "⛑️", "name": "중고 배달 라이더 헬멧", "cost": 280.0, "tags": ["spot", "gold"], "desc": "명당 ×1.9 · 배달 오토바이 적중 시 ×4.0 추가!!"},
	{"id": "bottlecap_crown", "slot": "hat", "rarity": "전설", "cursed": false, "icon": "👑", "name": "금도금 병뚜껑 왕관", "cost": 1150.0, "tags": ["gold", "fever"], "desc": "장착 장비 1개당 ×1.38 복리 곱연산!"},
	{"id": "cursed_buldak_cap", "slot": "hat", "rarity": "저주", "cursed": true, "icon": "🌶️", "name": "💀 불닭 챌린지 모자", "cost": 320.0, "tags": ["spot", "fever"], "desc": "명당 명중 시 ×4.6 폭딜!! 대신 빗맞추면 ×0.25!"},
	{"id": "cursed_mayor_plate", "slot": "hat", "rarity": "저주", "cursed": true, "icon": "🏛️", "name": "💀 구청장 몰래 훔친 명패", "cost": 980.0, "tags": ["gold", "combo"], "desc": "매 투척 ×4.8!! 대신 잔디밭에 단속반이 항상 순찰함!"},

	# ===================== 🧥 상의 (10종) =====================
	{"id": "gray_hoodie", "slot": "top", "rarity": "일반", "cursed": false, "icon": "🧥", "name": "삼선 츄리닝 후드집업", "cost": 50.0, "tags": ["combo"], "desc": "매 투척 ×1.5 · 피버 충전 +25%!"},
	{"id": "gugudan_vest", "slot": "top", "rarity": "고급", "cursed": false, "icon": "🛡️", "name": "구구단 패딩 조끼", "cost": 80.0, "tags": ["combo", "bread"], "desc": "매 투척 ×1.4 · 하루 마지막 빵 투척 시 ×3.8!!"},
	{"id": "bakery_apron", "slot": "top", "rarity": "희귀", "cursed": false, "icon": "🦺", "name": "빵집 알바 앞치마", "cost": 215.0, "tags": ["bread", "fever"], "desc": "피버 충전 +65% · 피버 중 투척 ×2.5!"},
	{"id": "windbreaker_han", "slot": "top", "rarity": "희귀", "cursed": false, "icon": "🌬️", "name": "한강 러닝 바람막이", "cost": 230.0, "tags": ["spot", "combo"], "desc": "강풍·소나기 방해 완전 면역! + 매 투척 ×2.0!"},
	{"id": "pigeon_feather_coat", "slot": "top", "rarity": "희귀", "cursed": false, "icon": "🪶", "name": "비둘기 깃털 롱패딩", "cost": 310.0, "tags": ["gold", "bread"], "desc": "깃털 획득량 ×2.4 · 보유 깃털 1,000 이상 시 ×2.6!"},
	{"id": "protest_vest", "slot": "top", "rarity": "희귀", "cursed": false, "icon": "📢", "name": "구구단 행동대장 조끼", "cost": 340.0, "tags": ["fever", "combo"], "desc": "현재 스테이지 번호만큼 배율 증가 (×(1+0.45×구역))!"},
	{"id": "chicken_coat", "slot": "top", "rarity": "전설", "cursed": false, "icon": "🍗", "name": "황금 치킨 튀김옷", "cost": 1250.0, "tags": ["gold", "spot"], "desc": "명당 ×2.6 · 황금 쥐/고양이/오토바이 적중 시 추가 ×2.5!"},
	{"id": "tuxedo_mayor", "slot": "top", "rarity": "전설", "cursed": false, "icon": "🤵", "name": "취임식 중고 턱시도", "cost": 1450.0, "tags": ["gold", "fever"], "desc": "매 투척 ×2.8 · 피버 중에는 ×5.2!!"},
	{"id": "cursed_late_slipper", "slot": "top", "rarity": "저주", "cursed": true, "icon": "⏰", "name": "💀 마감 1분 전 잠옷", "cost": 360.0, "tags": ["combo", "fever"], "desc": "평소 빵 ×0.65 · 대신 하루 마지막 빵 ×9.5 원펀치!!"},
	{"id": "cursed_glass_hoodie", "slot": "top", "rarity": "저주", "cursed": true, "icon": "💎", "name": "💀 유리멘탈 스팽글 재킷", "cost": 890.0, "tags": ["gold", "spot"], "desc": "명당 3연속 이상 콤보 시 ×6.2!! 대신 콤보 끊기면 ×0.3!"},

	# ===================== 🎒 등·가방 (10종) =====================
	{"id": "convenience_bag", "slot": "wings", "rarity": "일반", "cursed": false, "icon": "🛍️", "name": "편의점 1+1 비닐봉투", "cost": 55.0, "tags": ["bread"], "desc": "1회 투척당 산탄 빵 +1개 추가 & ×1.35!"},
	{"id": "rocket_backpack", "slot": "wings", "rarity": "희귀", "cursed": false, "icon": "📦", "name": "로켓 배송 백팩", "cost": 270.0, "tags": ["bread", "combo"], "desc": "하루 빵 투척 횟수 +1회 추가! & 매 투척 ×1.5!"},
	{"id": "firework_pack", "slot": "wings", "rarity": "희귀", "cursed": false, "icon": "🧨", "name": "연트럴 폭죽 가방", "cost": 250.0, "tags": ["spot", "fever"], "desc": "명당 명중 시 연쇄 폭죽 ×2.5 & 피버 +30%!"},
	{"id": "ramen_cooler", "slot": "wings", "rarity": "고급", "cursed": false, "icon": "🍜", "name": "망원 라면 보온백", "cost": 145.0, "tags": ["bread", "gold"], "desc": "매 투척 ×1.75 · 2일차·3일차엔 ×2.3!"},
	{"id": "umbrella_broken", "slot": "wings", "rarity": "고급", "cursed": false, "icon": "☂️", "name": "편의점 5천원 비닐우산", "cost": 160.0, "tags": ["spot", "bread"], "desc": "소나기·초음파 디버프 면역! & 명당 ×1.9!"},
	{"id": "pigeon_carrier", "slot": "wings", "rarity": "희귀", "cursed": false, "icon": "🕊️", "name": "이동식 비둘기 둥지 배낭", "cost": 380.0, "tags": ["combo", "spot"], "desc": "매 투척마다 오늘 누적 투척 수만큼 ×(1+0.45×회차)!"},
	{"id": "busking_guitar", "slot": "wings", "rarity": "전설", "cursed": false, "icon": "🎸", "name": "홍대 버스킹 통기타", "cost": 1400.0, "tags": ["combo", "fever"], "desc": "연속 명당 콤보 1회당 ×1.62 복리 폭증!!"},
	{"id": "golden_wings", "slot": "wings", "rarity": "전설", "cursed": false, "icon": "🪽", "name": "구구단 황금 날개 망토", "cost": 1650.0, "tags": ["gold", "fever"], "desc": "매 투척 ×3.4 · 25% 확률로 하루 남은 빵 +1 리필!!"},
	{"id": "cursed_hole_bag", "slot": "wings", "rarity": "저주", "cursed": true, "icon": "🕳️", "name": "💀 구멍 뚫린 식빵 봉투", "cost": 390.0, "tags": ["bread", "gold"], "desc": "하루 빵 투척 -1회! 대신 던지는 모든 빵이 ×3.9!!"},
	{"id": "cursed_heavy_brick", "slot": "wings", "rarity": "저주", "cursed": true, "icon": "🧱", "name": "💀 시위용 벽돌 배낭", "cost": 820.0, "tags": ["fever", "bread"], "desc": "피버 충전 불가! 대신 평상시 모든 투척 ×4.3!!"},

	# ===================== 💍 소지품 (12종 — 최대 3칸 장착!) =====================
	{"id": "lucky_coin", "slot": "acc", "rarity": "고급", "cursed": false, "icon": "🪙", "name": "500원 행운 동전", "cost": 85.0, "tags": ["gold"], "desc": "매 투척 32% 확률 ×4.2 황금 잭팟! (깃털 ×1.5)"},
	{"id": "iced_americano", "slot": "acc", "rarity": "고급", "cursed": false, "icon": "🥤", "name": "얼죽아 벤티 아메리카노", "cost": 95.0, "tags": ["fever", "spot"], "desc": "하루 첫 번째 & 마지막 투척 모두 ×2.6!!"},
	{"id": "used_megaphone", "slot": "acc", "rarity": "희귀", "cursed": false, "icon": "📢", "name": "중고 구청 시위 확성기", "cost": 225.0, "tags": ["bread", "combo"], "desc": "1회 투척당 빵 산탄 +2개 추가 & 매 투척 ×1.45!"},
	{"id": "gold_magnet", "slot": "acc", "rarity": "희귀", "cursed": false, "icon": "🧲", "name": "금목걸이 자석", "cost": 245.0, "tags": ["spot", "gold"], "desc": "명당 판정 범위 ×1.65 확장 & 명당 명중 시 ×2.0!"},
	{"id": "subway_card", "slot": "acc", "rarity": "일반", "cursed": false, "icon": "💳", "name": "잔액 1,250원 교통카드", "cost": 60.0, "tags": ["gold", "combo"], "desc": "매 투척 ×1.45 · 깃털 획득 +40%!"},
	{"id": "pigeon_whistle", "slot": "acc", "rarity": "고급", "cursed": false, "icon": "📯", "name": "연트럴 비둘기 호루라기", "cost": 150.0, "tags": ["spot", "bread"], "desc": "명당 명중 시 ×2.1 · 황금 쥐 출현 확률 UP!"},
	{"id": "bluetooth_mic", "slot": "acc", "rarity": "희귀", "cursed": false, "icon": "🎤", "name": "노래방 블루투스 마이크", "cost": 290.0, "tags": ["fever", "combo"], "desc": "피버 중 모든 투척 ×2.6 & 피버 종료 시 25% 즉시 재충전!"},
	{"id": "salt_shaker", "slot": "acc", "rarity": "고급", "cursed": false, "icon": "🧂", "name": "연남동 핑크 소금통", "cost": 175.0, "tags": ["bread", "fever"], "desc": "빵 산탄 1개당 ×1.28 곱연산! (산탄 빌드 핵심!)"},
	{"id": "gold_stamp_charm", "slot": "acc", "rarity": "전설", "cursed": false, "icon": "🏵️", "name": "황금 민원 도장 부적", "cost": 1200.0, "tags": ["gold", "spot"], "desc": "활성 시너지(2세트↑) 1종당 ×2.1 복리 곱연산!!"},
	{"id": "energy_bar", "slot": "acc", "rarity": "전설", "cursed": false, "icon": "⚡", "name": "초고카페인 에너지젤", "cost": 1300.0, "tags": ["fever", "bread"], "desc": "매 투척 40% 확률로 즉시 피버 ON + ×2.8!"},
	{"id": "cursed_loan_badge", "slot": "acc", "rarity": "저주", "cursed": true, "icon": "💸", "name": "💀 사채업자 비둘기 뱃지", "cost": 260.0, "tags": ["gold", "combo"], "desc": "매 투척 ×3.7!! 대신 매일 저녁 보유 깃털 25% 압수!"},
	{"id": "cursed_gamble_die", "slot": "acc", "rarity": "저주", "cursed": true, "icon": "🎲", "name": "💀 야바위 찌그러진 주사위", "cost": 310.0, "tags": ["gold", "fever"], "desc": "50% 확률 ×6.8 초대박!! / 50% 확률 ×0.35 꽝!"},
]

## 8. 🎬 스토리 컷신 & 뉴스 속보
const STORY_CUTSCENES: Dictionary = {
	"intro": [
		{"speaker": "🧑 쉬었음 청년 김구구 (27세)", "color": "#4cc9f0", "text": "\"취업 47연속 탈락... 오늘도 연트럴파크 벤치에서 폐기 식빵 5조각을 꺼냈다.\""},
		{"speaker": "🕊️ 단짝 비둘기 (어깨 위)", "color": "#ffd166", "text": "\"구구! (형, 마포구 8개 구역을 3일씩 뚫고 1억 마리를 모으면 구청장 명패를 뺏을 수 있어!)\""},
		{"speaker": "🧑 쉬었음 청년 김구구", "color": "#ff9f1c", "text": "\"실패해도 『🏛️ 민원 도장』으로 영구 스킬트리 찍고 다시 오면 된다! 일단 1구역 150마리부터 간다!!\""},
	],
	"ending": [
		{"speaker": "🎉 1억 마리 마포구 완전 정복!!", "color": "#ffd166", "text": "8개 구역의 모든 구청 방해 공작을 뚫고 100,000,000마리 비둘기가 마포구청 하늘을 덮었다!"},
		{"speaker": "🏛️ 전(前) 마포구청장", "color": "#4cc9f0", "text": "\"완벽한 패배다... 오늘부로 마포구는 《구구구(區)》로 개명하고 김구구를 초대 구청장으로 임명한다!!\""},
		{"speaker": "🧑 초대 구구구청장 김구구", "color": "#ff9f1c", "text": "\"내 취직처는 내가 만들었다!! 민원 도장으로 42종 장비 도감 100% 완성 & 무한 신기록도 도전해 보자!\""},
	],
}

const NEWS_MILESTONES: Array[Dictionary] = [
	{"pigeons": 0.0, "text": "📰 [속보] 쉬었음 청년 김구구, 연트럴파크 벤치에서 마포구 8구역 1억 비둘기 시위 선언!"},
	{"pigeons": 150.0, "text": "📰 [속보] 1구역 연트럴파크 접수! 마포구청장, 연남동에 비둘기 퇴치 초음파 긴급 배치!"},
	{"pigeons": 1200.0, "text": "📰 [속보] 2구역 소금빵 골목 함락! 홍대 물가 폭등에도 구구단 세력 급팽창!"},
	{"pigeons": 9500.0, "text": "📰 [화제] 배달 오토바이 치킨 상자까지 노리는 신종 비둘기 전술에 상수동 발칵!"},
	{"pigeons": 85000.0, "text": "📰 [긴급] 마포구청 단속반 합정역 긴급 투입! '빵 던지는 청년을 막아라!'"},
	{"pigeons": 750000.0, "text": "📰 [긴급] 75만 마리 대군 망원 한강공원 상륙! 강풍 속 즉석라면 쟁탈전 돌입!"},
	{"pigeons": 6500000.0, "text": "📰 [초비상] 마포대교 1차선 비둘기 650만 마리 완전 점거! 통행금지령 무력화!"},
	{"pigeons": 32000000.0, "text": "📰 [최종결전] 3,200만 마리 마포구청 본청 집결! 구청장 총동원령 발동!"},
	{"pigeons": 100000000.0, "text": "📰 [역사적 순간] 1억 마리 달성!! 마포구 → 《구구구(區)》 개명 & 김구구 초대 구청장 취임!!"},
]

static func get_equip_item(item_id: String) -> Dictionary:
	for item in EQUIP_ITEMS:
		if str(item["id"]) == item_id:
			return item
	return {}

static func get_meta_skill(skill_id: String) -> Dictionary:
	for s in META_SKILLS:
		if str(s["id"]) == skill_id:
			return s
	return {}

static func get_meta_skill_cost(skill: Dictionary, lv: int) -> int:
	return int(round(float(skill["base_cost"]) * pow(float(skill["cost_scale"]), float(lv))))

static func get_upgrade_cost(upg: Dictionary, level: int, mult: float = 1.0) -> float:
	var base_c: float = float(upg["base_cost"])
	var scale_c: float = float(upg["cost_scale"])
	return floor(base_c * pow(scale_c, float(level)) * mult)

static func format_korean(val: float) -> String:
	var v: float = maxf(0.0, val)
	if v >= 100_000_000.0:
		return "%.2f억" % (v / 100_000_000.0)
	if v >= 10_000.0:
		if v >= 1_000_000.0:
			return "%.1f만" % (v / 10_000.0)
		return "%.2f만" % (v / 10_000.0)
	if v >= 1000.0:
		var n: int = int(round(v))
		var s: String = str(n)
		var out: String = ""
		var cnt: int = 0
		for i in range(s.length() - 1, -1, -1):
			if cnt > 0 and cnt % 3 == 0:
				out = "," + out
			out = s[i] + out
			cnt += 1
		return out
	return str(int(round(v)))
