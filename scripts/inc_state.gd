extends Node

## ============================================================================
## 구구단 v4.3 게임 상태 엔진 (Autoload: GameState) — ADR-014 5등급 30종 · 유일 6대장
## - 단일 구역(구포구) 총 9차 연속 시위 마감 (ADR-017: 19 → 999,999,999마리 · 기본 27일 · 군단 누적!)
## - 하루 3페이즈: 공원 먹이 투척(자동 종료) → 폰 중고마켓(판매·택배주문) → 자취방(택배 언박싱·정비)
## - 마감날(3일차): 집에 안 가고 바로 구청 시위! 실패 시 경찰 신고 경고(3회 패배), 성공/실패 후 집 복귀
## ============================================================================

const SAVE_PATH := "user://gugudan_v4_save.json"
## 기기 설정(런 세이브와 분리 — 새 게임/패배해도 유지)
const SETTINGS_PATH := "user://gugudan_settings.cfg"
const SWARM_DENSITY_SCALE: Array[float] = [0.5, 0.75, 1.0]   # ADR-021 군집 밀도: 낮음 / 보통 / 높음
const SWARM_DENSITY_NAMES: Array[String] = ["낮음", "보통", "높음"]
const SETTING_DEFAULTS: Dictionary = {"swarm_density": 1,   # THREAD-011 확정: 기본 보통(75%)
	# ADR-035 설정 v3: 화면 모드(0 창 / 1 전체) · 해상도(0 720p / 1 900p / 2 1080p) · 볼륨 0~100
	"window_mode": 0, "resolution": 0, "master_vol": 85, "bgm_vol": 70, "sfx_vol": 90}
const SETTING_RANGES: Dictionary = {"window_mode": [0, 1], "resolution": [0, 2],
	"master_vol": [0, 100], "bgm_vol": [0, 100], "sfx_vol": [0, 100]}

enum Phase {
	PARK_DAY,
	PHONE_MARKET,
	PROTEST,
	EVENT,
	HOME_PREP,
	GAME_OVER,
	VICTORY,
}

signal state_changed
signal phase_changed(new_phase: int)
signal fever_changed(active: bool, progress: float)
signal title_pickup_started
signal title_dismissed
signal intro_throw_completed
signal bait_throw_resolved(bait_def: Dictionary, events: Array)
signal morning_cat_gift(summary_lines: Array, total_added: float)
signal landmark_transformed(landmark_id: String, landmark_name: String)
signal protest_resolved(success: bool, warnings: int, target: float, army: float)

# === [IMPL ↔ JUICE] 시그널 계약 (ADR-008 · ADR-009 · ADR-011) ===
## 투척 시작: ctx = {bait_def, pieces, is_first, is_last, throw_id}
signal bait_throw_started(ctx: Dictionary)
## 마지막 먹이 정산 완료. JUICE는 연출이 끝나면 notify_throw_sequence_finished()를 호출 (미호출 시 페일세이프 전환)
signal day_auto_finish_ready
## 302호 문 클릭 → 5단계 입실 연출 시작 (택배 0개면 줍기·내려놓기 스킵)
## ADR-025: 복도 컷신은 home_use_hallway_cutscene == true인 밤(1일차·경찰 훈방)만. 평소 밤은 책상 직행이라 발신 안 함
signal home_entry_started(has_parcels: bool)
## 가방 칸 점유 변화: slot_start = bag_baits 순서대로 칸 크기를 누적한 시작 칸 (0부터)
signal bag_item_added(bait_id: String, slot_start: int, size: int)
signal bag_item_removed(bait_id: String, slot_start: int, size: int)
## reason: "full" | "size1_banned" | "invalid"
signal bag_pack_rejected(bait_id: String, reason: String)
## 어제 그대로 / 자동 채우기 / 비상 식빵처럼 한꺼번에 바뀔 때 1회
signal bag_bulk_changed
## (ADR-014) 유일 보유 목록이 바뀔 때(소환·판매·새 런·로드) 1회. ids = get_active_unique_ids()
signal uniques_changed(ids: Array)
## 기기 설정 변경 (key, value) — 예: "swarm_density" → 0/1/2
signal settings_changed(key: String, value: Variant)
## ADR-027 [구구은행] 푸시 배너: 돈이 움직일 때마다 (delta 음수=출금, 양수=입금). reason은 MONEY_REASONS 키
signal money_changed(delta: int, balance: int, reason: String)
## (ADR-015) 마켓 하단 CTA 클릭 → 폰 집어넣기·걷기·페이드 시작. next_phase = Phase.HOME_PREP | Phase.PROTEST
## JUICE는 연출이 끝나면 notify_market_exit_finished()를 호출 (미호출 시 2.5s 페일세이프, 헤드리스 0s)
signal market_exit_started(next_phase: int)

const BAG_CAPACITY_MAX: int = 10          # ADR-011: 가방 최대 10칸 (UI 1줄 5칸 × 2줄)
const EMERGENCY_RATION_ID: String = "bread_white"
const EMERGENCY_RATION_COUNT: int = 1     # ADR-038: 매일 무료나눔이 기본 보급. 가방·창고가 모두 0개일 때만 식빵 1개
const START_MONEY: int = 2000             # ADR-014: 시작 자금 ₩2,000 (+ 시드머니 Lv당 ₩1,500)
## ADR-014 등급 굴림 (상위부터 순차: tier 4 → 3 → 2 → 1). 인덱스 = tier
const TIER_P_BASE: Array[float] = [0.0, 0.16, 0.05, 0.015, 0.0015]   # ADR-016: 유일 0.15%
const TIER_P_PER_DEADLINE: Array[float] = [0.0, 0.025, 0.020, 0.015, 0.0010]
const TIER_P_PER_META: Array[float] = [0.0, 0.0, 0.010, 0.010, 0.0006]   # ADR-031 하향
const TIER_P_BAIT2: Array[float] = [0.0, 0.10, 0.06, 0.03, 0.0015]
const TIER_P_BAIT3: Array[float] = [0.0, 0.18, 0.14, 0.10, 0.0045]
const TIER_P_HAT: Array[float] = [0.0, 0.0, 0.04, 0.06, 0.0020]
const TIER_P_CAP: Array[float] = [1.0, 0.38, 0.28, 0.20, 0.012]      # ADR-016: 유일 상한 1.2%
## ADR-014 판매 이탈: 1마리 판매당 같은 계열 기본 군단 이탈률 / 최소 이탈(×입소문 여부)
const SELL_DEPART_RATE: Array[float] = [0.0, 0.05, 0.10, 0.15, 0.20]
const SELL_DEPART_MIN: Array[float] = [0.0, 1.0, 2.0, 4.0, 0.0]
const SELL_DEPART_MIN_HYPE: Array[bool] = [false, false, true, true, false]
## ADR-014 투척 끝 증폭: tier 2 희귀 +100%, tier 3 영웅 +200% (합연산)
const TIER_BOOST_PCT: Dictionary = {2: 100, 3: 200}
const UNIQUE_TIER: int = 4
const MARKET_SALES_PER_DAY: int = 3      # ADR-016: 구구마켓 1일 동물 판매 최대 3건 (1마리·절반 모두 거래 1건)
const EMPEROR_AURA_PCT: int = 50          # 구구황제: 비둘기계 추가분 +50%
const OWL_AURA_PER_THROW: float = 3.0     # 소쩍새: 참새계 투척마다 +3×입소문
const EAGLE_ARRIVAL_WON: int = 12000      # 독수리: 즉시 ₩12,000
const EAGLE_DIVIDEND_WON: int = 3000      # 독수리: 매일 저녁 ₩3,000
const PENGUIN_AURA_P: float = 0.20        # 펭귄: 갈매기계 호출·연쇄 확률 +20%
const LUCKY_CAT_AURA: float = 0.5         # 복고양이: 매일 아침 어제 증가분 +50%
const START_ARMY_TABLE: Array[float] = [0.0, 1.0, 2.0, 3.0, 4.0, 5.0]  # ADR-013 → ADR-031 하향: 단골 비둘기 소집

## 페일세이프 (ADR-008). 헤드리스(테스트/시뮬)에서는 0 = 다음 프레임 즉시 처리
var resolve_failsafe_sec: float = 3.0
var day_finish_failsafe_sec: float = 4.0
var market_exit_failsafe_sec: float = 2.5
var title_transition_failsafe_sec: float = 8.0   # (ADR-023) SMS 오프닝 회신이 없어도 Day 1 진입
var market_exit_pending: bool = false         # (ADR-015) 퇴장 연출 중 → 마켓 입력 잠금
var _market_exit_serial: int = 0
var _throw_serial: int = 0
var _pending_throws: Dictionary = {}
# Only landed portions are persisted. A swing already started reserves its
# portion for input, even when the previous flight hasn't landed yet.
var _bread_used: Dictionary = {}

func bread_used(idx: int) -> int:
	var used := int(_bread_used.get(str(idx),0))
	for pending in _pending_throws.values():
		if pending.bag_idx == idx and pending.get("portions",1)>1:
			used += 1
	return used
var throw_input_locked := false
var day_finish_pending: bool = false
var home_input_locked: bool = false
## (ADR-025) 이번 밤 302호 진입 방식: true = 복도 문 앞 택배 들기 입실 컷신(특별 연출), false = 바로 책상 착석
## 1일차 첫 귀가 · 시위 실패(경찰 경고) 훈방 귀가만 true. 세이브하지 않음(로드하면 책상에서 재개)
var home_use_hallway_cutscene: bool = false
var home_hallway_reason: String = ""   # "first_day" / "police_warning" / ""
var pending_morning_report: Dictionary = {}   # {lines: Array[String], total_added: float}
var _throw_boosts: Dictionary = {}           # 이번 투척 증폭 예약: base_species -> 누적 % (희귀 +100 · 영웅 +200, 합연산)
var _throw_boost_src: Dictionary = {}        # base_species -> 폭발을 일으킨 마지막 희귀·영웅 creature_id
var summoned_uniques: Dictionary = {}        # (ADR-014) 이번 런에 소환한 유일: base_species -> creature_id (판매해도 유지 = 재등장 금지)
var last_dividend: int = 0                   # 오늘 저녁 받은 배당금 (마켓 HUD 표시용)
var last_unique_day: int = -1                # (ADR-016) 마지막 유일 소환일(total_day) → 시위 1주기(3일)당 최대 1마리
var market_sales_today: int = 0              # (ADR-016) 오늘 저녁 동물 판매 거래 수
var park_gain_today: float = 0.0             # 오늘 공원 투척으로 늘어난 총 머릿수
var yesterday_gain: float = 0.0              # 삼색냥 아침 보은 기준 (어제 공원 증가분)
var last_sale: Dictionary = {}               # {creature_id, sold, money, departed} — 판매 피드백용
var debug_force_creatures: Array[String] = []  # 테스트·연출 미리보기용: 비어 있지 않으면 등장 생물을 앞에서부터 강제
var save_enabled: bool = true                  # 밸런스 시뮬레이션(tools/balance_sim.gd)에서만 끔

# === 타이틀 / 오프닝 흐름 ===
var title_active: bool = true
var title_transitioning: bool = false
var intro_throw_pending: bool = false   # (ADR-023) 폐지됨 — 세이브·JUICE 참조 호환용으로만 유지, 항상 false
var title_opening_sms: bool = false     # (ADR-023) true = 시작하기(47연속 불합격 SMS) / false = 이어하기(SMS 스킵)
var _title_serial: int = 0
var has_saved_run: bool = false

# === 현재 런 핵심 상태 ===
var phase: int = Phase.PARK_DAY
var deadline_idx: int = 0        # 0..8 (1차 ~ 9차 최종 999,999,999마리)
var day_in_cycle: int = 1        # 1..3 (3일차 = 마감날!)
var total_day: int = 1
var police_warnings: int = 0     # 0..3 (3회 누적 시 연행 패배!)
var money: int = START_MONEY     # ₩ 보유 자금
## ADR-027 구구은행 입출금 내역 (최근 20건, 저장 안 함 — 배너 연출용)
var bank_log: Array[Dictionary] = []
const MONEY_REASONS: Dictionary = {
	"vest_coin": "알바 조끼 동전", "crow_coin": "까마귀 동전", "eagle": "월가 독수리 강림", "dividend": "독수리 배당금",
	"reroll": "새로고침", "sell": "동물 판매", "equip": "장비 구매", "bait": "먹이 구매",
	"protest": "시위 보상", "community": "동네소식 당첨", "event_buy": "보온백 구매", "event_found": "길에서 주움",
}

# === 도심 생물 30종 군단 누적 ===
var army_counts: Dictionary = {} # creature_id -> float
var discovered: Dictionary = {}  # 영구 30종 도감 (creature_id -> true)
var transformed_landmarks: Dictionary = {}

# === 먹이 가방 (1~3칸 크기 시스템) & 자취방 창고 ===
var base_bag_capacity: int = 5
var event_bag_bonus: int = 0
var bag_baits: Array[String] = []        # 오늘 공원에 들고 온 먹이 ID 목록
var last_bag_template: Array[String] = [] # 어제 쌌던 가방 조합 (원클릭 불러오기용!)
var thrown_mask: Array[bool] = []        # 각 먹이 투척 완료 여부
var selected_bag_idx: int = 0            # 현재 손에 든 먹이 인덱스
var throw_in_flight: bool = false
var day_first_throw_done: bool = false
var pantry_baits: Array[String] = []     # 자취방에 보관 중인 먹이들

# === 장비 4부위 (소지품 2칸, 엄격한 장착 or 버리기) ===
var equipped: Dictionary = {
	"hat": "",
	"top": "",
	"bag": "",
	"acc1": "",
	"acc2": "",
}

# === 스마트폰 중고마켓 & 택배 언박싱 ===
var market_equips: Array[String] = []
var market_baits: Array[String] = []
## (ADR-019) 오늘 산 칸 기록 {"equip:0": id, "bait:2": id} — 목록에 회색 `거래완료`로 남기기 위함. 새로고침/새 날에 초기화
var market_sold: Dictionary = {}
var market_rerolls_today: int = 0
var pending_parcels: Array[Dictionary] = []  # {kind, id, label, source, choices?}
var unboxed_equips: Array[String] = []       # 언박싱 완료 → 장착 or 버리기 대기
var active_rat_choice: Array[String] = []    # 구구 무료나눔 박스 2택1 대기

# === 고양이 다음 날 보은 & 보온 도시락 잔향 ===
var pending_cat_gifts: Array[Dictionary] = [] # {tier: 0|1|2, name: String}
var pending_lunchbox_bonus: int = 0

# === 돌발 이벤트 & 시위 결과 & 영구 인크리멘탈 메타 ===
var current_event: Dictionary = {}
var last_protest_result: Dictionary = {}
var stamps: int = 0                      # 민원 도장 (영구 메타 재화!)
var meta_levels: Dictionary = {}         # meta_id -> int
var run_earned_stamps: int = 0
var total_runs: int = 0
var best_army_ever: float = 0.0

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		resolve_failsafe_sec = 0.0
		day_finish_failsafe_sec = 0.0
		market_exit_failsafe_sec = 0.0
		title_transition_failsafe_sec = 0.0
	_load_settings()
	_init_empty_army()
	has_saved_run = FileAccess.file_exists(SAVE_PATH)
	if has_saved_run:
		_load_meta_and_check_save()
	else:
		_setup_fresh_run(false)

## ============================================================================
## 기기 설정 (ADR-021 군집 밀도 등) — ConfigFile, 런 세이브와 별개
## ============================================================================
var settings: Dictionary = SETTING_DEFAULTS.duplicate()
var settings_save_enabled: bool = true

func _load_settings() -> void:
	settings = SETTING_DEFAULTS.duplicate()
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		return
	for k in cf.get_section_keys("settings") if cf.has_section("settings") else []:
		settings[k] = cf.get_value("settings", k)
	settings["swarm_density"] = clampi(int(settings.get("swarm_density", 2)), 0, SWARM_DENSITY_SCALE.size() - 1)
	for k in SETTING_RANGES:
		settings[k] = clampi(int(settings.get(k, SETTING_DEFAULTS[k])), SETTING_RANGES[k][0], SETTING_RANGES[k][1])

func get_setting(key: String, default_value: Variant = null) -> Variant:
	return settings.get(key, SETTING_DEFAULTS.get(key, default_value))

func set_setting(key: String, value: Variant) -> void:
	if key == "swarm_density":
		value = clampi(int(value), 0, SWARM_DENSITY_SCALE.size() - 1)
	elif SETTING_RANGES.has(key):
		value = clampi(int(value), SETTING_RANGES[key][0], SETTING_RANGES[key][1])
	if settings.get(key) == value:
		return
	settings[key] = value
	if settings_save_enabled:
		var cf := ConfigFile.new()
		for k in settings:
			cf.set_value("settings", k, settings[k])
		cf.save(SETTINGS_PATH)
	settings_changed.emit(key, value)

## ADR-021: MultiMesh 레이어 상한 × 이 값 = 밀도 적용 상한 (낮음 0.5 / 보통 0.75 / 높음 1.0)
func get_swarm_density_scale() -> float:
	return SWARM_DENSITY_SCALE[clampi(int(get_setting("swarm_density", 2)), 0, SWARM_DENSITY_SCALE.size() - 1)]

func _init_empty_army() -> void:
	army_counts.clear()
	for c in IncData.CREATURES:
		army_counts[str(c["id"])] = 0.0

func _setup_fresh_run(clear_intro: bool) -> void:
	phase = Phase.PARK_DAY
	deadline_idx = 0
	day_in_cycle = 1
	total_day = 1
	police_warnings = 0
	money = START_MONEY + get_meta_lv("meta_cash") * 600   # ADR-031
	bank_log.clear()
	run_earned_stamps = 0
	_init_empty_army()
	var start_lv: int = get_meta_lv("meta_start_army")
	if start_lv > 0:
		add_creature("pigeon_base", START_ARMY_TABLE[clampi(start_lv, 0, START_ARMY_TABLE.size() - 1)])
	transformed_landmarks.clear()
	event_bag_bonus = 0
	equipped = {"hat": "", "top": "", "bag": "", "acc1": "", "acc2": ""}
	pantry_baits.clear()
	pending_parcels.clear()
	unboxed_equips.clear()
	active_rat_choice.clear()
	pending_cat_gifts.clear()
	pending_lunchbox_bonus = 0
	park_gain_today = 0.0
	yesterday_gain = 0.0
	last_sale = {}
	last_dividend = 0
	last_unique_day = -1
	market_sales_today = 0
	pending_free_bait = ""
	pending_share_id = ""
	pending_news_event_id = ""
	home_sms.clear()
	sms_log.clear()
	_community_army_day = -1
	market_exit_pending = false
	summoned_uniques.clear()
	current_event = {}
	last_protest_result = {}
	uniques_changed.emit(get_active_unique_ids())
	# 1일차 시작 가방 (기본 용량에 맞춰 빵·과자·사료 균형 세팅!)
	bag_baits = ["bread_white", "bread_white", "snack_shrimp", "snack_shrimp", "feed_kibble"]
	while get_bag_used_slots() < get_bag_capacity():
		bag_baits.append("bread_white")
	last_bag_template = bag_baits.duplicate()
	_reset_day_throw_flags()
	intro_throw_pending = false   # ADR-023: 인트로 빵 단계 폐지 → 새 런은 바로 Day 1 (clear_intro 인자는 호환용)
	total_runs += 1
	state_changed.emit()

func _reset_day_throw_flags() -> void:
	_bread_used.clear()
	thrown_mask.clear()
	for _i in range(bag_baits.size()):
		thrown_mask.append(false)
	selected_bag_idx = 0
	throw_in_flight = false
	day_first_throw_done = false
	_pending_throws.clear()
	throw_input_locked = false
	day_finish_pending = false

## ============================================================================
## 타이틀 & 오프닝 제어
## ============================================================================
func start_new_game_from_title() -> void:
	_setup_fresh_run(true)
	_begin_title_transition(true)

func continue_game_from_title() -> void:
	if FileAccess.file_exists(SAVE_PATH) and load_game():
		intro_throw_pending = false
		_begin_title_transition(false)
	else:
		start_new_game_from_title()

## ADR-023: title_pickup_started → (JUICE: 새 게임이면 SMS 오프닝, 이어하기면 바로) → finish_title_transition()
## 회신이 없어도 title_transition_failsafe_sec(8.0s · headless 0s) 뒤 Day 1로 진입
func _begin_title_transition(sms: bool) -> void:
	title_opening_sms = sms
	title_transitioning = true
	_title_serial += 1
	title_pickup_started.emit()
	state_changed.emit()
	_arm_failsafe(title_transition_failsafe_sec, _on_title_transition_failsafe.bind(_title_serial))

func _on_title_transition_failsafe(serial: int) -> void:
	if serial == _title_serial and title_transitioning:
		finish_title_transition()

func finish_title_transition() -> void:
	# 클릭 스킵 · 연출 회신 · 페일세이프가 겹쳐도 1회만 처리
	if not title_active and not title_transitioning:
		return
	title_transitioning = false
	title_active = false
	title_opening_sms = false
	title_dismissed.emit()
	phase_changed.emit(phase)
	# ADR-023: 새 런 첫 저장 = Day 1 진입 시점 (오프닝 도중 종료 → 이어하기가 이전 판을 불러오는 구멍 방지)
	save_game()
	state_changed.emit()

## 게임 메뉴 [타이틀 화면으로] · [게임 종료]. 타이틀의 "새 판" 상태가 저장을 덮지 않도록 플레이 중에만 저장한다.
func save_before_leaving() -> void:
	if not title_active and not title_transitioning:
		save_game()

## 저장 후 처음 켰을 때와 같은 상태로 되돌린다. 씬은 main이 title_requested를 받아 다시 연다.
signal title_requested
func return_to_title() -> void:
	if title_active or title_transitioning:
		return
	save_before_leaving()
	title_active = true
	_setup_fresh_run(false)
	if save_enabled:
		_load_meta_and_check_save()
	phase_changed.emit(phase)   # 배경음도 처음 화면으로
	title_requested.emit()

func _sfx(fn: String, args: Array = []) -> void:
	if not is_inside_tree():
		return
	var sfx: Node = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method(fn):
		sfx.callv(fn, args)

## ADR-023: 인트로 빵 단계 폐지 — 호환용 안전 no-op (보상 +2마리 폐지 · 대기 중일 때만 플래그 해제 & 연출 종료 시그널)
func complete_intro_throw() -> void:
	if not intro_throw_pending:
		return
	intro_throw_pending = false
	intro_throw_completed.emit()
	state_changed.emit()

func restart_full_run() -> void:
	_setup_fresh_run(true)
	title_active = false
	title_transitioning = false
	phase_changed.emit(phase)
	save_game()
	state_changed.emit()

## ============================================================================
## 핵심 조회 함수
## ============================================================================
func get_deadline_def() -> Dictionary:
	var idx: int = clampi(deadline_idx, 0, IncData.DEADLINES.size() - 1)
	return IncData.DEADLINES[idx]

func get_total_army() -> float:
	var sum: float = 0.0
	for k in army_counts.keys():
		sum += float(army_counts[k])
	return sum

func get_species_count(base_species: String) -> float:
	var sum: float = 0.0
	for c in IncData.CREATURES:
		if str(c["base"]) == base_species:
			sum += float(army_counts.get(str(c["id"]), 0.0))
	return sum

func add_creature(cid: String, amount: float) -> void:
	if amount <= 0.0:
		return
	var cur: float = float(army_counts.get(cid, 0.0))
	army_counts[cid] = cur + amount
	discovered[cid] = true
	var tot: float = get_total_army()
	if tot > best_army_ever:
		best_army_ever = tot

func has_equip(eid: String) -> bool:
	for k in equipped.keys():
		if str(equipped[k]) == eid:
			return true
	return false

func get_bag_capacity() -> int:
	var cap: int = base_bag_capacity + get_meta_lv("meta_bag") + event_bag_bonus
	var bag_id: String = str(equipped.get("bag", ""))
	if bag_id != "":
		var def: Dictionary = IncData.get_equip(bag_id)
		cap += int(def.get("bag_bonus", 0))
	return clampi(cap, 3, BAG_CAPACITY_MAX)

func get_max_police_warnings() -> int:
	return 3   # ADR-031: 동네 순경 인맥 폐지 → 경고 한도 3회 고정

## 돈 변동은 전부 여기로 (ADR-027 구구은행 배너 신호 + 내역)
func _money_delta(delta: int, reason: String) -> void:
	if delta == 0:
		return
	money = maxi(0, money + delta)
	bank_log.append({"delta": delta, "balance": money, "reason": reason, "label": str(MONEY_REASONS.get(reason, "")), "day": total_day})
	while bank_log.size() > 20:
		bank_log.remove_at(0)
	money_changed.emit(delta, money, reason)

func get_meta_lv(mid: String) -> int:
	# ADR-031: 상한이 내려간 메타(가방 3→2)는 새 상한으로 자르고, 폐지된 메타(순경 인맥)는 0
	var mdef: Dictionary = IncData.get_meta_def(mid)
	if mdef.is_empty():
		return 0
	return mini(int(meta_levels.get(mid, 0)), int(mdef["max_lv"]))

## ADR-031 세이브 이관: 폐지·상한 하향된 메타 레벨에 쓴 도장을 돌려준다 (예전 비용표 기준)
const RETIRED_META_REFUND: Dictionary = {
	"meta_police": [4, 9],     # 예전 Lv.1 4개 · Lv.2 누적 9개 → 전액 환급
	"meta_bag": [0, 0, 0, 9],  # 예전 Lv.3(9개) → 새 상한 Lv.2 초과분 환급
}
func _migrate_meta_levels() -> void:
	for mid in RETIRED_META_REFUND:
		var lv: int = int(meta_levels.get(mid, 0))
		var keep: int = get_meta_lv(mid)
		if lv <= keep:
			continue
		var table: Array = RETIRED_META_REFUND[mid]
		var refund: int = 0
		if mid == "meta_police":
			refund = int(table[mini(lv, table.size()) - 1])
		else:
			for l in range(keep + 1, lv + 1):
				refund += int(table[mini(l, table.size() - 1)])
		stamps += refund
		if keep <= 0:
			meta_levels.erase(mid)
		else:
			meta_levels[mid] = keep

func get_meta_cost(mid: String) -> int:
	var mdef: Dictionary = IncData.get_meta_def(mid)
	if mdef.is_empty():
		return 999
	return int(mdef["base_cost"]) + get_meta_lv(mid) * int(mdef["cost_step"])

func buy_meta_upgrade(mid: String) -> bool:
	var mdef: Dictionary = IncData.get_meta_def(mid)
	if mdef.is_empty():
		return false
	var lv: int = get_meta_lv(mid)
	if lv >= int(mdef["max_lv"]):
		return false
	var cost: int = get_meta_cost(mid)
	if stamps < cost:
		return false
	stamps -= cost
	meta_levels[mid] = lv + 1
	_sfx("play_jackpot")
	save_game()
	state_changed.emit()
	return true

func is_size1_banned() -> bool:
	var bag_id: String = str(equipped.get("bag", ""))
	if bag_id == "":
		return false
	var def: Dictionary = IncData.get_equip(bag_id)
	if not bool(def.get("no_size1", false)):
		return false
	# ADR-011: 창고·가방에 2~3칸 먹이가 하나도 없으면 그날은 1칸 금지 자동 해제 (소프트락 방지)
	return _has_big_bait_in_stock()

func _has_big_bait_in_stock() -> bool:
	for bid in pantry_baits:
		if int(IncData.get_bait(bid)["size"]) >= 2:
			return true
	for bid in bag_baits:
		if int(IncData.get_bait(bid)["size"]) >= 2:
			return true
	return false

## bag_baits[idx]가 차지하는 시작 칸 (0부터, 1차원 누적)
func get_bag_slot_start(idx: int) -> int:
	var s: int = 0
	for i in range(mini(idx, bag_baits.size())):
		s += int(IncData.get_bait(bag_baits[i])["size"])
	return s

func get_bag_used_slots() -> int:
	var used: int = 0
	for bid in bag_baits:
		used += int(IncData.get_bait(bid)["size"])
	return used

func get_remaining_baits_count() -> int:
	var left: int = 0
	for i in range(bag_baits.size()):
		if i < thrown_mask.size() and not thrown_mask[i]:
			left += 1
	return left

func get_selected_bait_def() -> Dictionary:
	if bag_baits.is_empty():
		return IncData.BAITS[0]
	var idx: int = _ensure_valid_selected_idx()
	if idx < 0:
		return IncData.BAITS[0]
	return IncData.get_bait(bag_baits[idx])

## 공원에서 아직 던질 수 있는 먹이인지. 302호에서 가방을 싸는 동안에는 thrown_mask가 비어 있으므로
## (bag_baits만 늘어남) 범위 밖 인덱스는 '던질 수 없음'으로 본다 — get_remaining_baits_count()와 같은 규칙
func _is_bait_throwable(i: int) -> bool:
	return i >= 0 and i < bag_baits.size() and i < thrown_mask.size() and not thrown_mask[i]

func _ensure_valid_selected_idx() -> int:
	if _is_bait_throwable(selected_bag_idx):
		return selected_bag_idx
	# ADR-026 벤치 먹이 봉투: 고른 종류를 다 쓸 때까지 같은 종류부터, 다 쓰면 다음 종류로
	if selected_bag_idx >= 0 and selected_bag_idx < bag_baits.size():
		var same: String = bag_baits[selected_bag_idx]
		for i in range(bag_baits.size()):
			if bag_baits[i] == same and _is_bait_throwable(i):
				selected_bag_idx = i
				return i
	for i in range(bag_baits.size()):
		if _is_bait_throwable(i):
			selected_bag_idx = i
			return i
	return -1

func select_bag_bait(idx: int) -> void:
	if _is_bait_throwable(idx):
		selected_bag_idx = idx
		state_changed.emit()

## ============================================================================
## 페이즈 1: 공원 벤치 — 노-조준 간편 투척 & 식사 후 효과 정산!
## ============================================================================
# Simulation callers can still settle a whole bag item in one operation.
func begin_park_throw(by_portion := false) -> Dictionary:
	# ADR-023: 타이틀·오프닝(SMS) 중 심심풀이 빵은 순수 연출 — 실제 가방 투척은 절대 소모되지 않게 차단
	if phase != Phase.PARK_DAY or throw_input_locked or intro_throw_pending or title_active or title_transitioning:
		return {}
	var idx: int = _ensure_valid_selected_idx()
	if idx < 0:
		return {}

	var bait_id: String = bag_baits[idx]
	var bait_def: Dictionary = IncData.get_bait(bait_id)
	var is_first: bool = not day_first_throw_done
	var portion := bread_used(idx)
	var divided: bool = bait_def.family == "bread" and (by_portion or portion>0)
	var portions := int(bait_def.size) if divided else 1
	var finished := portion+1 == portions
	var is_last := finished and get_remaining_baits_count() == 1

	thrown_mask[idx] = finished
	throw_in_flight = true
	throw_input_locked = true
	day_first_throw_done = true
	_ensure_valid_selected_idx()

	# 크기 = 투척 조각 수! (헬스장 민소매 3→4, 식빵 클립 마지막 투척 +1)
	var pieces := 1 if divided else int(bait_def.size)
	var tank := finished and int(bait_def.size)==3 and has_equip("top_tank")
	var clip := is_last and has_equip("acc_clip")
	if tank:
		pieces += 1
	if clip:
		pieces += 1

	_throw_serial += 1
	var ctx: Dictionary = {
		"bait_def": bait_def,
		"pieces": pieces,
		"is_first": is_first,
		"is_last": is_last,
		"throw_id": _throw_serial,
		"bag_idx": idx,
		"portion": portion,
		"portions": portions,
		"tank": tank,
		"clip": clip,
	}
	_pending_throws[_throw_serial] = ctx
	state_changed.emit()
	bait_throw_started.emit(ctx)
	# ADR-008: JUICE가 착지 시 resolve_park_throw(ctx)를 부르지 못해도 3.0s 뒤 IMPL이 자체 정산
	_arm_failsafe(resolve_failsafe_sec, _on_resolve_failsafe.bind(ctx.throw_id))
	return ctx

## time_scale(히트스톱/슬로모션)의 영향을 받지 않는 페일세이프 타이머. sec <= 0이면 다음 프레임 즉시.
func _arm_failsafe(sec: float, cb: Callable) -> void:
	if sec <= 0.0 or not is_inside_tree():
		cb.call_deferred()
		return
	get_tree().create_timer(sec, true, false, true).timeout.connect(cb)

# Re-arm input independently of the previous flight. Stale callbacks cannot
# unlock a newer swing, and non-animated callers still unlock at settlement.
func unlock_park_throw(throw_id: int) -> void:
	if throw_id == _throw_serial and throw_input_locked:
		throw_input_locked = false
		state_changed.emit()

func _on_resolve_failsafe(throw_id: int) -> void:
	if _pending_throws.has(throw_id):
		resolve_park_throw(_pending_throws[throw_id])

func resolve_park_throw(throw_ctx: Dictionary) -> void:
	var id := int(throw_ctx.get("throw_id",-1))
	if not _pending_throws.has(id):
		return
	throw_ctx = _pending_throws[id]
	_pending_throws.erase(id)
	if throw_ctx.portions>1:
		var key := str(throw_ctx.bag_idx)
		_bread_used[key] = int(_bread_used.get(key,0))+1
	throw_in_flight = not _pending_throws.is_empty()
	if id == _throw_serial:
		throw_input_locked = false
	var bait_def: Dictionary = throw_ctx["bait_def"]
	var pieces: int = int(throw_ctx["pieces"])
	var is_first: bool = bool(throw_ctx["is_first"])
	var family: String = str(bait_def["family"])
	var bait_id: String = str(bait_def["id"])
	var bait_size: int = int(bait_def["size"])

	var events: Array[Dictionary] = []
	var hype: float = get_hype_mult()
	var army_before: float = get_total_army()
	var species_before: Dictionary = {}
	for sp in ["pigeon", "sparrow", "seagull"]:
		species_before[sp] = get_species_count(sp)
	_throw_boosts.clear()
	_throw_boost_src.clear()

	# 조각마다 해당 계열 생물이 달려와 먹고 효과 발동!
	var sparrow_came: bool = false
	for p in range(pieces):
		var cid: String = _roll_creature_for_bait(bait_def)
		var was_new: bool = not discovered.has(cid)
		var ev: Dictionary = _apply_creature_effect(cid, bait_id)
		events.append(_finish_event(ev, "creature", cid, p, was_new))
		if str(IncData.get_creature(cid)["base"]) == "sparrow":
			sparrow_came = true

	# === 장비 추가 트리거 (먹이 계열 / 크기) — 각각 독립 스텝 (kind = "equip") ===
	# ADR-032: 빵 계열 +1 · 1칸 먹이 +2 (1칸 과자·사료는 기존처럼 +1)
	var hoodie_n: float = get_hoodie_bonus(family, bait_size)
	if hoodie_n > 0.0:
		var was_new_sp: bool = not discovered.has("sparrow_base")
		add_creature("sparrow_base", hoodie_n * hype)
		events.append(_finish_event({
			"creature_id": "sparrow_base", "headline": "후드티 · 참새 +%s" % IncData.fmt_num(hoodie_n * hype),
			"added": hoodie_n * hype, "money": 0, "bait_found": "", "is_double": false,
		}, "equip", "top_hoodie", -1, was_new_sp))
	if family == "bread" and throw_ctx.portion==0 and has_equip("top_apron"):
		var was_new_pg: bool = not discovered.has("pigeon_base")
		add_creature("pigeon_base", 1.0 * hype)
		events.append(_finish_event({
			"creature_id": "pigeon_base", "headline": "앞치마 · 비둘기 +%s" % IncData.fmt_num(1.0 * hype),
			"added": 1.0 * hype, "money": 0, "bait_found": "", "is_double": false,
		}, "equip", "top_apron", -1, was_new_pg))
	if family == "snack" and has_equip("top_vest") and randf() < 0.50:
		_money_delta(1500, "vest_coin")
		events.append(_finish_event({
			"creature_id": "crow_base", "headline": "알바 조끼 · +₩1,500",
			"added": 0.0, "money": 1500, "bait_found": "", "is_double": false,
		}, "equip", "top_vest", -1, false))
	if bait_size >= 2 and throw_ctx.portion==0 and has_equip("bag_lunch"):
		pending_lunchbox_bonus += int(4.0 * hype)
	if is_first and has_equip("acc_cheese"):
		var was_new_rat: bool = not discovered.has("rat_base")
		var rat_ev: Dictionary = _apply_creature_effect("rat_base", bait_id)
		rat_ev["headline"] = "묵은 치즈 · " + str(rat_ev["headline"])
		events.append(_finish_event(rat_ev, "bonus", "acc_cheese", -1, was_new_rat))

	# === 소쩍새 오라 (ADR-014): 참새계가 온 투척마다 +3×입소문 (증폭 전에 합류 → ×2/×3 대상) ===
	if sparrow_came and has_active_unique("sparrow"):
		var owl_add: float = OWL_AURA_PER_THROW * hype
		add_creature("sparrow_base", owl_add)
		events.append(_finish_event({
			"creature_id": "sparrow_owl", "headline": "소쩍새 효과 · 참새 +%s" % IncData.fmt_num(owl_add),
			"added": owl_add, "money": 0, "bait_found": "", "is_double": false,
		}, "bonus", "sparrow_owl", -1, false))

	# === 투척 끝 증폭 스텝 (ADR-014): 이번 투척에서 늘어난 해당 계열 추가분 × (1 + 합연산 %) ===
	# 희귀 1마리당 +100%, 영웅 1마리당 +200% (편대장 1연쇄 +200%). 누적 군단 전체가 아니라 '이번 투척 증가분'에만 적용.
	for sp in ["pigeon", "sparrow", "seagull"]:
		var pct: int = int(_throw_boosts.get(sp, 0))
		if pct <= 0:
			continue
		var gain: float = maxf(0.0, get_species_count(sp) - float(species_before[sp]))
		var extra: float = floor(gain * float(pct) / 100.0)
		if extra <= 0.0:
			continue
		var base_id: String = sp + "_base"
		add_creature(base_id, extra)
		var src: String = str(_throw_boost_src.get(sp, base_id))
		var src_def: Dictionary = IncData.get_creature(src)
		events.append(_finish_event({
			"creature_id": src,
			"headline": "%s ×%s · +%s" % [_species_name(sp), _fmt_mult(1.0 + float(pct) / 100.0), IncData.fmt_num(extra)],
			"added": extra, "money": 0, "bait_found": "", "is_double": true,
		}, "creature", src, -1, false))
	_throw_boosts.clear()

	# === 구구황제 오라 (ADR-014): 이번 투척 비둘기계 추가분(증폭 포함) +50% ===
	if has_active_unique("pigeon"):
		var pg_gain: float = maxf(0.0, get_species_count("pigeon") - float(species_before["pigeon"]))
		var emp_add: float = floor(pg_gain * float(EMPEROR_AURA_PCT) / 100.0)
		if emp_add > 0.0:
			add_creature("pigeon_base", emp_add)
			events.append(_finish_event({
				"creature_id": "pigeon_emperor", "headline": "구구황제 효과 · 비둘기 +%s" % IncData.fmt_num(emp_add),
				"added": emp_add, "money": 0, "bait_found": "", "is_double": false,
			}, "bonus", "pigeon_emperor", -1, false))
	_throw_boost_src.clear()
	park_gain_today += maxf(0.0, get_total_army() - army_before)

	bait_throw_resolved.emit(bait_def, events)

	# ADR-008: 마지막 먹이면 바로 마켓으로 넘기지 않고 연출 종료 회신(또는 4.0s 페일세이프)을 기다림
	if not throw_in_flight and get_remaining_baits_count() == 0:
		day_finish_pending = true
		day_auto_finish_ready.emit()
		_arm_failsafe(day_finish_failsafe_sec, notify_throw_sequence_finished)

	save_game()
	state_changed.emit()

func _fmt_mult(m: float) -> String:
	return str(int(m)) if is_equal_approx(m, floor(m)) else "%.1f" % m

## ============================================================================
## 유일 6대장 (ADR-014): 런당 계열별 1마리 · 보유 중(army_counts ≥ 1) 영구 오라 · 팔면 영구 상실
## ============================================================================
func _unique_id_of(base_species: String) -> String:
	return _species_tier_to_id(base_species, UNIQUE_TIER)

func has_active_unique(base_species: String) -> bool:
	return float(army_counts.get(_unique_id_of(base_species), 0.0)) >= 1.0

## JUICE: 공원에 상주시킬 보유 중 유일 creature_id 목록 (CREATURES 순서)
func get_active_unique_ids() -> Array[String]:
	var out: Array[String] = []
	for c in IncData.CREATURES:
		if int(c["tier"]) == UNIQUE_TIER and float(army_counts.get(str(c["id"]), 0.0)) >= 1.0:
			out.append(str(c["id"]))
	return out

## 현재 시위 주기(Day 1~3)의 첫날 total_day. 재도전 주기도 Day 1부터 새 주기
func get_cycle_start_day() -> int:
	return total_day - day_in_cycle + 1

## ADR-016: 이번 주기에 아직 유일이 나오지 않았으면 true
func is_unique_cycle_open() -> bool:
	return last_unique_day < get_cycle_start_day()

func is_unique_summoned(base_species: String) -> bool:
	return summoned_uniques.has(base_species)

func get_summoned_unique_count() -> int:
	return summoned_uniques.size()

func _species_name(sp: String) -> String:
	match sp:
		"pigeon": return "비둘기"
		"sparrow": return "참새"
		"seagull": return "갈매기"
	return sp

## events 항목 확장 스키마 (ADR-008): kind / source_id / tier / piece_idx / army_after / is_new_discovery
func _finish_event(ev: Dictionary, kind: String, source_id: String, piece_idx: int, was_new: bool) -> Dictionary:
	var cid: String = str(ev.get("creature_id", ""))
	ev["kind"] = kind
	ev["source_id"] = source_id
	ev["tier"] = int(IncData.get_creature(cid)["tier"]) if kind != "equip" else 0
	ev["piece_idx"] = piece_idx
	ev["army_after"] = get_total_army()
	ev["is_new_discovery"] = was_new and discovered.has(cid)
	return ev

## JUICE: 마지막 생물 식사·연쇄 리본 연출이 끝나면 호출 → 마켓 전환
func notify_throw_sequence_finished() -> void:
	if not day_finish_pending or phase != Phase.PARK_DAY or throw_in_flight:
		return
	day_finish_pending = false
	_enter_phone_market()

## (호환용) 예전 호출부. 대기 중이면 회신으로 처리, 아니면 남은 먹이 0개일 때만 전환
func check_auto_finish_day() -> bool:
	if phase != Phase.PARK_DAY or throw_in_flight:
		return false
	if day_finish_pending:
		notify_throw_sequence_finished()
		return true
	if get_remaining_baits_count() == 0:
		_enter_phone_market()
		return true
	return false

func _roll_creature_for_bait(bait_def: Dictionary) -> String:
	if not debug_force_creatures.is_empty():
		return debug_force_creatures.pop_front()
	var family: String = str(bait_def["family"])
	var bait_id: String = str(bait_def["id"])
	var size: int = int(bait_def["size"])

	# 1) 계열 내 2종 중 어느 생물이 올지 결정
	var base_species: String = "pigeon"
	match family:
		"bread":
			var pigeon_w: float = 0.52
			if bait_id == "bread_salt":
				pigeon_w = 0.78
			elif bait_id == "bread_soboro":
				pigeon_w = 0.22
			base_species = "pigeon" if randf() < pigeon_w else "sparrow"
		"snack":
			var crow_w: float = 0.50
			if bait_id == "snack_chips":
				crow_w = 0.80
			elif bait_id == "snack_popcorn":
				crow_w = 0.22
			base_species = "crow" if randf() < crow_w else "seagull"
		"feed":
			var rat_w: float = 0.50
			if bait_id == "feed_cheese":
				rat_w = 0.78
			elif bait_id == "feed_tuna":
				rat_w = 0.20
			if has_equip("top_padding"):
				rat_w = maxf(0.12, rat_w - 0.25)
			base_species = "rat" if randf() < rat_w else "cat"

	# 2) 등급 판정 (ADR-014): 상위부터 순차 굴림 tier 4 → 3 → 2 → 1, 모두 빗나가면 tier 0
	var tier: int = roll_tier_for(base_species, size)
	if tier == UNIQUE_TIER and (is_unique_summoned(base_species) or not is_unique_cycle_open()):
		tier = 3  # 이번 런에 이미 소환한 계열 유일(보유·판매 무관) 또는 이번 3일 주기에 유일이 이미 나옴 → 영웅으로 치환
	return _species_tier_to_id(base_species, tier)

## 늘어난 회색 후드티 (ADR-032): 빵 1칸 +2 · 빵 2~3칸 +1 · 빵 외 1칸 +1
func get_hoodie_bonus(family: String, bait_size: int) -> float:
	if not has_equip("top_hoodie"):
		return 0.0
	if family == "bread":
		return 2.0 if bait_size == 1 else 1.0
	return 1.0 if bait_size == 1 else 0.0

## 계열 전용 모자 (+고등급 확률). 까마귀(선글라스)·쥐는 해당 없음
func _has_family_hat(base_species: String) -> bool:
	match base_species:
		"pigeon": return has_equip("hat_baker")
		"sparrow": return has_equip("hat_chick")
		"seagull": return has_equip("hat_captain")
		"cat": return has_equip("hat_catband")
	return false

## tier(1~4) 단독 출현 확률 (각 상한 적용 후). 시뮬레이션·툴팁·테스트용으로 공개
func get_tier_probability(tier: int, base_species: String, bait_size: int) -> float:
	if tier <= 0 or tier >= TIER_P_BASE.size():
		return 0.0
	var p: float = TIER_P_BASE[tier] + float(deadline_idx) * TIER_P_PER_DEADLINE[tier] \
		+ float(get_meta_lv("meta_rare")) * TIER_P_PER_META[tier]
	if bait_size == 2:
		p += TIER_P_BAIT2[tier]
	elif bait_size >= 3:
		p += TIER_P_BAIT3[tier]
	if _has_family_hat(base_species):
		p += TIER_P_HAT[tier]
	return clampf(p, 0.0, TIER_P_CAP[tier])

func roll_tier_for(base_species: String, bait_size: int) -> int:
	for tier in [4, 3, 2, 1]:
		if randf() < get_tier_probability(tier, base_species, bait_size):
			return tier
	return 0

func _species_tier_to_id(base_species: String, tier: int) -> String:
	for c in IncData.CREATURES:
		if str(c["base"]) == base_species and int(c["tier"]) == tier:
			return str(c["id"])
	return "pigeon_base"

## 구포구 입소문 (ADR-013): 현재 차수의 추가분 기본 단위. 돈·시작 단골 비둘기에는 미적용
func get_hype_mult() -> float:
	return float(get_deadline_def().get("hype", 1))

## 변종·희귀 판매용 특수 개체는 등장 1회당 +1마리만, 나머지(입소문으로 불어난 무리)는 기본종 군단으로
func _add_special_and_base(special_id: String, base_id: String, total: float) -> void:
	add_creature(special_id, 1.0)
	add_creature(base_id, maxf(0.0, total - 1.0))

func _add_boost(base_species: String, pct: int, src_cid: String) -> void:
	_throw_boosts[base_species] = int(_throw_boosts.get(base_species, 0)) + pct
	_throw_boost_src[base_species] = src_cid

## 유일 도착 처리: 런 소환 기록 + 판매용 1마리 (나머지 추가분은 기본 군단으로)
func _arrive_unique(cid: String, base_species: String, total_add: float) -> void:
	summoned_uniques[base_species] = cid
	last_unique_day = total_day
	_add_special_and_base(cid, base_species + "_base", maxf(1.0, total_add))
	uniques_changed.emit(get_active_unique_ids())

func _apply_creature_effect(cid: String, bait_id: String) -> Dictionary:
	var cdef: Dictionary = IncData.get_creature(cid)
	var base: String = str(cdef["base"])
	var tier: int = int(cdef["tier"])
	var cname: String = str(cdef["name"])
	var hype: float = get_hype_mult()

	var added: float = 0.0
	var earned: int = 0
	var bait_found: String = ""
	var headline: String = ""

	match base:
		"pigeon":
			var call_bonus: float = (1.0 if bait_id == "bread_salt" else 0.0) + (1.0 if has_equip("hat_baker") else 0.0)
			match tier:
				0:
					added = (1.0 + 1.0 + call_bonus) * hype
					add_creature("pigeon_base", added)
					headline = "%s +%s" % [cname, IncData.fmt_num(added)]
				1:
					added = (2.0 + 2.0 + call_bonus) * hype
					_add_special_and_base(cid, "pigeon_base", added)
					headline = "%s +%s" % [cname, IncData.fmt_num(added)]
				2:
					# 토종닭: +3×입소문, 이번 투척 비둘기계 ×2(+100%)는 투척 끝 증폭 스텝에서 정산
					added = 3.0 * hype
					_add_special_and_base(cid, "pigeon_base", added)
					_add_boost("pigeon", TIER_BOOST_PCT[2], cid)
					headline = "%s +%s" % [cname, IncData.fmt_num(added)]
				3:
					added = 4.0 * hype
					_add_special_and_base(cid, "pigeon_base", added)
					_add_boost("pigeon", TIER_BOOST_PCT[3], cid)
					headline = "%s +%s" % [cname, IncData.fmt_num(added)]
				_:
					added = 10.0 * hype
					_arrive_unique(cid, "pigeon", added)
					headline = "%s +%s" % [cname, IncData.fmt_num(added)]

		"sparrow":
			var extra_sp: float = (1.0 if bait_id == "bread_soboro" else 0.0) + (1.0 if has_equip("hat_chick") else 0.0)
			match tier:
				0:
					added = (2.0 + extra_sp) * hype
					add_creature("sparrow_base", added)
					headline = "%s +%s" % [cname, IncData.fmt_num(added)]
				1:
					added = (4.0 + extra_sp) * hype
					_add_special_and_base(cid, "sparrow_base", added)
					headline = "%s +%s" % [cname, IncData.fmt_num(added)]
				2:
					added = 4.0 * hype
					_add_special_and_base(cid, "sparrow_base", added)
					_add_boost("sparrow", TIER_BOOST_PCT[2], cid)
					headline = "%s +%s" % [cname, IncData.fmt_num(added)]
				3:
					added = 5.0 * hype
					_add_special_and_base(cid, "sparrow_base", added)
					_add_boost("sparrow", TIER_BOOST_PCT[3], cid)
					headline = "%s +%s" % [cname, IncData.fmt_num(added)]
				_:
					added = 10.0 * hype
					_arrive_unique(cid, "sparrow", added)
					headline = "%s +%s" % [cname, IncData.fmt_num(added)]

		"crow":
			if tier == UNIQUE_TIER:
				# 월가 독수리: 즉시 ₩12,000 (시세 조작·감자칩 배수 없음) + 매일 저녁 배당금
				_arrive_unique(cid, "crow", 1.0)
				added = 1.0
				earned = EAGLE_ARRIVAL_WON
				_money_delta(earned, "eagle")
				headline = "%s +%s" % [cname, IncData.fmt_won(earned)]
			else:
				add_creature(cid, 1.0)
				added = 1.0
				var coin_table: Array[int] = [1800, 3600, 6500, 15000]
				var base_coin: int = coin_table[clampi(tier, 0, 3)]
				if bait_id == "snack_chips":
					base_coin *= 2
				if has_equip("hat_shades"):
					base_coin += 1200
				var gold_mult: float = 1.0 + float(get_meta_lv("meta_gold")) * 0.10
				earned = int(round(float(base_coin) * gold_mult))
				_money_delta(earned, "crow_coin")
				headline = "%s +%s" % [cname, IncData.fmt_won(earned)]

		"seagull":
			var penguin_p: float = PENGUIN_AURA_P if has_active_unique("seagull") else 0.0
			match tier:
				0, 1:
					add_creature(cid, 1.0)
					added = 1.0
					var proc_p: float = (0.28 if tier == 0 else 0.50) + penguin_p
					if bait_id == "snack_popcorn":
						proc_p += 0.22
					if has_equip("hat_captain"):
						proc_p += 0.14
					if randf() < proc_p:
						var bonus_g: float = ((2.0 if tier == 0 else 4.0) + (1.0 if has_equip("hat_captain") else 0.0)) * hype
						add_creature("seagull_base", bonus_g)
						added += bonus_g
						headline = "%s +%s" % [cname, IncData.fmt_num(added)]
					else:
						headline = "%s +1" % [cname]
				2:
					added = 3.0 * hype
					_add_special_and_base(cid, "seagull_base", added)
					_add_boost("seagull", TIER_BOOST_PCT[2], cid)
					headline = "%s +%s" % [cname, IncData.fmt_num(added)]
				3:
					# 편대장: +4×입소문 + 이번 투척 ×3(+200%) + 35% 1연쇄(+200%, 선장 모자 +8%, 펭귄 +20%)
					added = 4.0 * hype
					_add_special_and_base(cid, "seagull_base", added)
					var pct: int = TIER_BOOST_PCT[3]
					var chain_p: float = 0.35 + (0.08 if has_equip("hat_captain") else 0.0) + penguin_p
					var chained: bool = randf() < chain_p
					if chained:
						pct += TIER_BOOST_PCT[3]
					_add_boost("seagull", pct, cid)
					headline = "%s +%s" % [cname, IncData.fmt_num(added)]
				_:
					added = 10.0 * hype
					_arrive_unique(cid, "seagull", added)
					headline = "%s +%s" % [cname, IncData.fmt_num(added)]

		"rat":
			added = 1.0
			var target_size: int = 1
			match tier:
				0: target_size = 1
				1: target_size = 2 if randf() < 0.60 else 1
				2: target_size = 2
				_: target_size = 3
			if bait_id == "feed_cheese" and target_size < 3:
				target_size += 1
			if tier == UNIQUE_TIER:
				_arrive_unique(cid, "rat", 1.0)
			else:
				add_creature(cid, 1.0)
			var chosen_a: String = _pick_random_bait_of_size(target_size)
			if has_equip("bag_carrot"):
				var chosen_b: String = _pick_random_bait_of_size(target_size)
				pending_parcels.append({
					"kind": "rat_choice", "id": chosen_a, "choices": [chosen_a, chosen_b],
					"source": "쥐 먹이 보따리 (2택1!)", "label": "쥐가 물어온 먹이 2종 중 택1!",
				})
				bait_found = chosen_a
				headline = "%s · 먹이 2택1" % [cname]
			else:
				var bdef: Dictionary = IncData.get_bait(chosen_a)
				pending_parcels.append({
					"kind": "bait", "id": chosen_a,
					"source": "쥐 먹이 보따리",
					"label": "%s (%d칸)" % [str(bdef["name"]), int(bdef["size"])],
				})
				bait_found = chosen_a
				headline = "%s · %s +1" % [cname, str(bdef["name"])]

		"cat":
			if tier == UNIQUE_TIER:
				added = 10.0 * hype
				_arrive_unique(cid, "cat", added)
				headline = "%s +%s" % [cname, IncData.fmt_num(added)]
			else:
				add_creature(cid, 1.0)
				added = 1.0
				pending_cat_gifts.append({"tier": tier, "name": cname})
				headline = "%s · 내일 아침 보은" % [cname]

	return {
		"creature_id": cid, "headline": headline,
		"added": added, "money": earned, "bait_found": bait_found, "is_double": false,
	}

func _pick_random_bait_of_size(sz: int) -> String:
	var pool: Array[String] = []
	for b in IncData.BAITS:
		if int(b["size"]) == sz:
			pool.append(str(b["id"]))
	if pool.is_empty():
		return "bread_white"
	return pool[randi() % pool.size()]

## ============================================================================
## 페이즈 2: 스마트폰 중고마켓 (누적 동물 판매 & 택배 주문!)
## ============================================================================
func _enter_phone_market() -> void:
	phase = Phase.PHONE_MARKET
	market_exit_pending = false
	market_rerolls_today = 0
	market_sales_today = 0
	# 월가 독수리 (ADR-014): 보유 중이면 매일 저녁 배당금 자동 상납
	last_dividend = EAGLE_DIVIDEND_WON if has_active_unique("crow") else 0
	if last_dividend > 0:
		_money_delta(last_dividend, "dividend")
	_roll_market_stock()
	_community_army_day = -1
	phase_changed.emit(phase)
	save_game()
	state_changed.emit()

func _roll_market_stock() -> void:
	market_equips.clear()
	market_baits.clear()
	market_sold.clear()

	# 장비 3종 (현재 미착용 장비 우선!)
	var eq_pool: Array[String] = []
	for e in IncData.EQUIPMENTS:
		var eid: String = str(e["id"])
		if not has_equip(eid):
			eq_pool.append(eid)
	eq_pool.shuffle()
	for i in range(mini(3, eq_pool.size())):
		market_equips.append(eq_pool[i])

	# 먹이 4종 (2~3칸 특화 먹이 위주로 3개 + 1칸 1개)
	var special_pool: Array[String] = ["bread_salt", "bread_soboro", "bread_baguette", "snack_chips", "snack_popcorn", "feed_cheese", "feed_tuna"]
	var basic_pool: Array[String] = ["bread_white", "snack_shrimp", "feed_kibble"]
	special_pool.shuffle()
	basic_pool.shuffle()
	market_baits.append(basic_pool[0])
	for i in range(3):
		market_baits.append(special_pool[i])

func get_market_reroll_cost() -> int:
	if market_rerolls_today == 0 and has_equip("acc_coin"):
		return 0
	return 1000

func reroll_market() -> bool:
	if market_exit_pending:
		return false
	var cost: int = get_market_reroll_cost()
	if money < cost:
		return false
	_money_delta(-cost, "reroll")
	market_rerolls_today += 1
	_roll_market_stock()
	_sfx("play_ui_click")
	state_changed.emit()
	return true

func get_creature_sell_unit_price(cid: String) -> int:
	var cdef: Dictionary = IncData.get_creature(cid)
	var base_p: float = float(cdef["sell_price"])
	if has_equip("acc_phone"):
		base_p *= 1.5
	base_p *= (1.0 + float(get_meta_lv("meta_gold")) * 0.10)
	return int(round(base_p))

func get_market_sales_left() -> int:
	return maxi(0, MARKET_SALES_PER_DAY - market_sales_today)

func sell_creature_on_market(cid: String, count_to_sell: float) -> bool:
	if market_exit_pending or get_market_sales_left() <= 0:
		return false
	var cur: float = float(army_counts.get(cid, 0.0))
	var sell_n: float = minf(cur, floor(count_to_sell))
	if sell_n < 1.0:
		return false
	var cdef: Dictionary = IncData.get_creature(cid)
	var tier: int = clampi(int(cdef["tier"]), 0, SELL_DEPART_RATE.size() - 1)
	var base_id: String = str(cdef["base"]) + "_base"
	# ADR-014: 1마리 판매마다 같은 계열 기본 군단이 등급별 비율로 이탈 (최소 이탈 하한, 보유량 이내)
	var departed: float = preview_sell_departure(cid, sell_n)
	army_counts[cid] = cur - sell_n
	army_counts[base_id] = maxf(0.0, float(army_counts.get(base_id, 0.0)) - departed)
	var gain: int = _sell_gain(cid, sell_n)
	_money_delta(gain, "sell")
	market_sales_today += 1
	last_sale = {"creature_id": cid, "sold": sell_n, "money": gain, "departed": departed, "unique_lost": tier == UNIQUE_TIER}
	if tier == UNIQUE_TIER:
		uniques_changed.emit(get_active_unique_ids())  # 영구 오라 즉시 소멸 (summoned_uniques는 유지 → 재등장 금지)
	_sfx("play_absorb", [3])
	save_game()
	state_changed.emit()
	return true

func _sell_gain(cid: String, sell_n: float) -> int:
	return int(minf(999999.0, sell_n * float(get_creature_sell_unit_price(cid))))

## ADR-020 판매 수량 바텀시트용 미리보기 (슬라이더/직접입력 값 그대로 넣으면 됨 · 실제 판매와 같은 계산)
## 반환: count(클램핑된 판매 수) · max(보유수) · half · unit_price · money · departed · army_now · army_after
##       target · is_unique · can_sell · reason("" / "exit_pending" / "no_sales_left" / "none_owned" / "zero")
func get_sell_preview(cid: String, count_to_sell: float) -> Dictionary:
	var owned: float = floor(float(army_counts.get(cid, 0.0)))
	var n: float = clampf(floor(count_to_sell), 0.0, owned)
	var cdef: Dictionary = IncData.get_creature(cid)
	var departed: float = preview_sell_departure(cid, n)
	var army_now: float = get_total_army()
	var reason: String = ""
	if market_exit_pending:
		reason = "exit_pending"
	elif get_market_sales_left() <= 0:
		reason = "no_sales_left"
	elif owned < 1.0:
		reason = "none_owned"
	elif n < 1.0:
		reason = "zero"
	return {
		"count": n,
		"max": owned,
		"half": maxf(1.0, floor(owned / 2.0)) if owned >= 1.0 else 0.0,
		"unit_price": get_creature_sell_unit_price(cid),
		"money": _sell_gain(cid, n),
		"departed": departed,
		"army_now": army_now,
		"army_after": maxf(0.0, army_now - n - departed),
		"target": float(get_deadline_def()["target"]),
		"is_unique": int(cdef["tier"]) == UNIQUE_TIER and str(cdef["id"]) == cid,
		"can_sell": reason == "",
		"reason": reason,
	}

## 1마리 판매당 이탈 수: floor(기본 군단 × 등급 이탈률), 최소 하한(희귀 2×입소문 · 영웅 4×입소문 · 변종 1), 보유량 이내
func _sell_departure_once(tier: int, base_n: float) -> float:
	var rate: float = SELL_DEPART_RATE[tier]
	if rate <= 0.0 or base_n <= 0.0:
		return 0.0
	var min_leave: float = SELL_DEPART_MIN[tier] * (get_hype_mult() if SELL_DEPART_MIN_HYPE[tier] else 1.0)
	return minf(base_n, maxf(floor(base_n * rate), min_leave))

## 판매 시 함께 떠날 기본 군단 수 미리보기 (UI 표시용 · 판매 정산도 같은 계산을 씀)
func preview_sell_departure(cid: String, count_to_sell: float) -> float:
	var cdef: Dictionary = IncData.get_creature(cid)
	var tier: int = clampi(int(cdef["tier"]), 0, SELL_DEPART_RATE.size() - 1)
	if SELL_DEPART_RATE[tier] <= 0.0:
		return 0.0
	var base_n: float = float(army_counts.get(str(cdef["base"]) + "_base", 0.0))
	var departed: float = 0.0
	# ADR-020: 직접입력으로 보유수보다 큰 값이 와도 실제 판매처럼 보유수로 클램핑
	var n: float = minf(floor(count_to_sell), float(army_counts.get(cid, 0.0)))
	for _i in range(int(clampf(n, 0.0, 100000.0))):
		var leave: float = _sell_departure_once(tier, base_n)
		if leave <= 0.0:
			break
		base_n -= leave
		departed += leave
	return departed

func order_market_equip(slot_idx: int) -> bool:
	if market_exit_pending:
		return false
	if slot_idx < 0 or slot_idx >= market_equips.size():
		return false
	var eid: String = market_equips[slot_idx]
	if eid == "":
		return false
	var edef: Dictionary = IncData.get_equip(eid)
	var price: int = int(edef["price"])
	if money < price:
		return false
	_money_delta(-price, "equip")
	market_sold["equip:%d" % slot_idx] = eid
	market_equips[slot_idx] = ""
	pending_parcels.append({
		"kind": "equip", "id": eid, "source": "중고마켓 택배",
		"label": "%s (%s)" % [str(edef["name"]), str(IncData.SLOT_NAMES[str(edef["slot"])])],
	})
	_sfx("play_jackpot")
	save_game()
	state_changed.emit()
	return true

func order_market_bait(slot_idx: int) -> bool:
	if market_exit_pending:
		return false
	if slot_idx < 0 or slot_idx >= market_baits.size():
		return false
	var bid: String = market_baits[slot_idx]
	if bid == "":
		return false
	var bdef: Dictionary = IncData.get_bait(bid)
	var price: int = int(bdef["price"])
	if money < price:
		return false
	_money_delta(-price, "bait")
	market_sold["bait:%d" % slot_idx] = bid
	market_baits[slot_idx] = ""
	pending_parcels.append({
		"kind": "bait", "id": bid, "source": "중고마켓 택배",
		"label": "%s (%d칸)" % [str(bdef["name"]), int(bdef["size"])],
	})
	_sfx("play_bread_pop")
	save_game()
	state_changed.emit()
	return true

## 마켓 다음 단계: 3일차 마감날에는 집에 안 가고 바로 구포구청 시위, 그 외에는 302호 복도
func get_market_next_phase() -> int:
	return Phase.PROTEST if day_in_cycle >= 3 else Phase.HOME_PREP

## 마켓 하단 CTA (ADR-015): 즉시 전환하지 않고 입력을 잠근 뒤 market_exit_started 발신.
## 구독자가 없으면(헤드리스 시뮬·테스트, 연출 미연결) 예전처럼 즉시 전환.
func finish_phone_market() -> void:
	if phase != Phase.PHONE_MARKET or market_exit_pending:
		return
	if market_exit_started.get_connections().is_empty():
		_do_market_exit()
		return
	market_exit_pending = true
	_market_exit_serial += 1
	market_exit_started.emit(get_market_next_phase())
	state_changed.emit()
	_arm_failsafe(market_exit_failsafe_sec, _on_market_exit_failsafe.bind(_market_exit_serial))

## JUICE: 폰 집어넣기 + 2~3걸음 + 암전 페이드 아웃이 끝나면 호출 → 복도/시위 전환 (중복 호출 무시)
func notify_market_exit_finished() -> void:
	if not market_exit_pending or phase != Phase.PHONE_MARKET:
		return
	_do_market_exit()

func _on_market_exit_failsafe(serial: int) -> void:
	if serial == _market_exit_serial:
		notify_market_exit_finished()

func _do_market_exit() -> void:
	market_exit_pending = false
	if get_market_next_phase() == Phase.PROTEST:
		_start_protest_showdown()
	else:
		_enter_home_prep()

## ============================================================================
## 마감날(3일차) 구포구청 시위 & 경찰 신고 3경고 시스템!
## ============================================================================
func _start_protest_showdown() -> void:
	phase = Phase.PROTEST
	var ddef: Dictionary = get_deadline_def()
	var target: float = float(ddef["target"])
	var army: float = get_total_army()
	var success: bool = army >= target

	if success:
		var reward: int = int(ddef["reward"])
		_money_delta(reward, "protest")
		var stamp_gain: int = 1 + int(deadline_idx / 2)
		stamps += stamp_gain
		run_earned_stamps += stamp_gain
		var lm: String = str(ddef["landmark"])
		if lm != "":
			transformed_landmarks[lm] = true
			landmark_transformed.emit(lm, str(ddef["title"]))
		_sfx("play_boss_break")
	else:
		police_warnings += 1
		_sfx("play_citizen_yelp")

	last_protest_result = {
		"success": success,
		"deadline_num": int(ddef["num"]),
		"title": str(ddef["title"]),
		"quote": str(ddef["quote"]),
		"target": target,
		"army": army,
		"reward": int(ddef["reward"]) if success else 0,
		"stamp_gain": (1 + int(deadline_idx / 2)) if success else 0,
		"warnings": police_warnings,
		"max_warnings": get_max_police_warnings(),
	}

	protest_resolved.emit(success, police_warnings, target, army)
	phase_changed.emit(phase)
	save_game()
	state_changed.emit()

func continue_after_protest() -> void:
	var success: bool = bool(last_protest_result.get("success", false))
	if success:
		deadline_idx += 1
		day_in_cycle = 1
		if deadline_idx >= IncData.DEADLINES.size():
			stamps += 10
			run_earned_stamps += 10
			phase = Phase.VICTORY
			phase_changed.emit(phase)
			save_game()
			state_changed.emit()
			return
		# 시위 성공 귀갓길에는 돌발 이벤트(가방 +1칸 기회 등) 발생 후 집으로 복귀!
		_trigger_return_home_event()
	else:
		if police_warnings >= get_max_police_warnings():
			# 패배해도 다음 판이 세지도록 참여 민원 도장 정산!
			var cons_stamps: int = maxi(1, int(floor(log(maxf(10.0, get_total_army())) / log(10.0))))
			stamps += cons_stamps
			run_earned_stamps += cons_stamps
			phase = Phase.GAME_OVER
			phase_changed.emit(phase)
			save_game()
			state_changed.emit()
			return
		# 경고 훈방! 해당 차수 1일차부터 재도전하기 위해 자취방으로 복귀! (ADR-025: 복도 특별 연출)
		day_in_cycle = 1
		_enter_home_prep("police_warning")

func _trigger_return_home_event() -> void:
	var idx: int = (deadline_idx - 1) % IncData.EVENTS.size()
	current_event = IncData.EVENTS[idx]
	phase = Phase.EVENT
	phase_changed.emit(phase)
	state_changed.emit()

func choose_event_option(opt_a: bool) -> String:
	var eid: String = str(current_event.get("id", ""))
	var msg: String = ""
	match eid:
		"grandma_basket":
			if opt_a:
				event_bag_bonus += 1
				msg = "할머니 장바구니 획득! 먹이 가방 영구 +1칸! (현재 %d칸)" % get_bag_capacity()
			else:
				pending_parcels.append({"kind": "bait", "id": "bread_salt", "source": "할머니 나눔", "label": "소금빵 (2칸)"})
				pending_parcels.append({"kind": "bait", "id": "bread_salt", "source": "할머니 나눔", "label": "소금빵 (2칸)"})
				msg = "소금빵 2개를 챙겨 집으로 돌아왔다!"
		"rider_bag":
			if opt_a and money >= 2500:
				_money_delta(-2500, "event_buy")
				event_bag_bonus += 1
				msg = "보온백 구매! 먹이 가방 영구 +1칸! (현재 %d칸)" % get_bag_capacity()
			else:
				var pool: Array[String] = []
				for e in IncData.EQUIPMENTS:
					if not has_equip(str(e["id"])):
						pool.append(str(e["id"]))
				var pick: String = pool[randi() % pool.size()] if not pool.is_empty() else "hat_baker"
				var edef: Dictionary = IncData.get_equip(pick)
				pending_parcels.append({"kind": "equip", "id": pick, "source": "길가 무료 택배", "label": "%s" % [str(edef["name"])]})
				msg = "공짜 중고 장비 택배 1개를 주워 집으로 가져왔다!"
		"cat_meeting":
			if opt_a:
				pending_cat_gifts.append({"tier": 3, "name": "동네 대장 삼색냥"})
				msg = "삼색냥이 고개를 끄덕였다! 내일 아침 2배 대보은 확정!!"
			else:
				_money_delta(3500, "event_found")
				msg = "골목길에서 ₩3,500을 주웠다!"
	_sfx("play_jackpot")
	current_event = {}
	_enter_home_prep()
	return msg

## ============================================================================
## UI 뷰모델 (화면이 그대로 그리기만 하면 되는 값 묶음 · ADR-024 이모지 없는 문구)
## JUICE는 state_changed마다 이 함수들을 불러 라벨·버튼에 꽂기만 하면 된다. 규칙 계산은 전부 여기서.
## 사용법: docs/collab/UI_BUILD_GUIDE.md
## ============================================================================

## 공원 낮 HUD: 좌상단 마분지 피켓 · 우상단 도장/포스트잇 · 하단 골판지 트레이
func get_park_hud_model() -> Dictionary:
	var dd: Dictionary = get_deadline_def()
	var target: float = float(dd["target"])
	var army: float = get_total_army()
	var days_left: int = maxi(0, 3 - day_in_cycle)
	var tray: Array = []
	for i in range(bag_baits.size()):
		var bd: Dictionary = IncData.get_bait(bag_baits[i])
		var used: bool = i < thrown_mask.size() and thrown_mask[i]
		tray.append({
			"idx": i, "bait_id": bag_baits[i], "name": str(bd.get("name", "")), "size": int(bd.get("size", 1)),
			"slot_start": get_bag_slot_start(i), "used": used, "selected": (not used and i == selected_bag_idx),
		})
	var remaining: int = get_remaining_baits_count()
	return {
		"army": army, "army_text": IncData.fmt_num(army),
		"target": target, "target_text": IncData.fmt_target(target),
		"progress": clampf(army / maxf(1.0, target), 0.0, 1.0),
		"deadline_num": deadline_idx + 1, "deadline_total": IncData.DEADLINES.size(),
		"day_in_cycle": day_in_cycle, "days_left": days_left,
		"stamp_text": "%d차 %s" % [deadline_idx + 1, "D-DAY" if days_left == 0 else "D-%d" % days_left],
		"warnings": police_warnings, "max_warnings": get_max_police_warnings(),
		"money": money, "money_text": IncData.fmt_won(money),
		"tray": tray, "bag_used_slots": get_bag_used_slots(), "bag_capacity": get_bag_capacity(),
		"remaining": remaining,
		"goal_reached": army >= target,   # ADR-026 '달성!' 도장 (판매로 떨어지면 false → 도장 흐림)
		"bench": get_bench_bait_model(),
		"can_throw": phase == Phase.PARK_DAY and remaining > 0 and not throw_input_locked and not title_active and not title_transitioning,
	}

func _size_dots(size: int) -> String:
	return "■".repeat(clampi(size, 0, 3)) + "□".repeat(3 - clampi(size, 0, 3))

## 구구마켓 동네 장터 탭: 헤더(갱신) · 장비 3행 · 먹이 2×2 · 하단 CTA
func get_market_shop_model() -> Dictionary:
	var locked: bool = market_exit_pending
	var equips: Array = []
	for i in range(market_equips.size()):
		var eid: String = market_equips[i]
		var sold: bool = eid == ""
		if sold:
			eid = str(market_sold.get("equip:%d" % i, ""))
		if eid == "":
			continue
		var e: Dictionary = IncData.get_equip(eid)
		var slot: String = str(e.get("slot", ""))
		var cur: Array = []
		for k in (["acc1", "acc2"] if slot == "acc" else [slot]):
			var cid: String = str(equipped.get(k, ""))
			if cid != "":
				cur.append({"id": cid, "name": str(IncData.get_equip(cid).get("name", ""))})
		var price: int = int(e.get("price", 0))
		equips.append({
			"slot_idx": i, "id": eid, "name": str(e.get("name", "")), "slot": slot, "slot_label": str(IncData.SLOT_LABELS.get(slot, "")),
			"short_tag": str(e.get("short_tag", "")), "seller": str(e.get("seller", "")), "manner_temp": float(e.get("manner_temp", 36.5)),
			"market_flavor": str(e.get("market_flavor", "")), "desc": str(e.get("desc", "")),
			"price": price, "price_text": IncData.fmt_won(price), "sold": sold, "affordable": money >= price,
			"can_buy": not sold and not locked and money >= price, "equipped_same_slot": cur,
		})
	var baits: Array = []
	for i in range(market_baits.size()):
		var bid: String = market_baits[i]
		var sold_b: bool = bid == ""
		if sold_b:
			bid = str(market_sold.get("bait:%d" % i, ""))
		if bid == "":
			continue
		var b: Dictionary = IncData.get_bait(bid)
		var bprice: int = int(b.get("price", 0))
		baits.append({
			"slot_idx": i, "id": bid, "name": str(b.get("name", "")), "size": int(b.get("size", 1)), "size_dots": _size_dots(int(b.get("size", 1))),
			"family": str(b.get("family", "")), "short_tag": str(b.get("short_tag", "")), "seller": str(b.get("seller", "")),
			"manner_temp": float(b.get("manner_temp", 36.5)), "market_flavor": str(b.get("market_flavor", "")), "desc": str(b.get("desc", "")),
			"price": bprice, "price_text": IncData.fmt_won(bprice), "sold": sold_b, "affordable": money >= bprice,
			"can_buy": not sold_b and not locked and money >= bprice, "pantry_count": pantry_baits.count(bid) + bag_baits.count(bid),
		})
	var rc: int = get_market_reroll_cost()
	return {
		"reroll_cost": rc, "reroll_text": "갱신 무료" if rc == 0 else "갱신 ₩%dk" % int(rc / 1000),
		"can_reroll": not locked and money >= rc,
		"equips": equips, "baits": baits, "cta": get_market_cta_model(),
	}

## 마켓 하단 CTA (두 탭 공통)
func get_market_cta_model() -> Dictionary:
	var nxt: int = get_market_next_phase()
	var parcels: int = pending_parcels.size()
	# ADR-027: 폰 바깥 우하단 포스트잇 버튼 (text 큰 글씨 + sub_text 작은 글씨)
	var is_protest: bool = nxt == Phase.PROTEST
	var text: String = "구포구청 시위 출격! ▶" if is_protest else "집으로 복귀 ▶"
	var sub: String = "" if is_protest else ("302호 문 앞 택배 %d개" % parcels if parcels > 0 else "")
	return {"text": text, "sub_text": sub, "next_phase": nxt, "is_protest": is_protest, "parcel_count": parcels, "enabled": not market_exit_pending}

## [JUICE] 판매 유도 넛지: "내일 가방 빵값이 ₩X 모자라요 → 이탈 없는 기본종 N마리만 팔면 돼요"
## budget = 아직 안 산 마트 먹이(큰 것부터)로 내일 가방 빈칸(창고·택배 반영)을 채우는 값.
## 반환: active · shortfall · budget · need_slots · cid · name · count · money · share(군단 대비 비율) · per_bait(먹이별 필요 마리수)
func get_market_sell_nudge() -> Dictionary:
	var off := {"active": false, "shortfall": 0, "budget": 0, "need_slots": 0, "cid": "", "name": "", "count": 0.0, "money": 0, "share": 0.0, "per_bait": {}}
	if market_exit_pending or phase != Phase.PHONE_MARKET:
		return off
	var have: int = 0
	for bid in pantry_baits:
		have += int(IncData.get_bait(bid)["size"])
	for p in pending_parcels:
		if str(p.get("kind", "")) == "bait":
			have += int(IncData.get_bait(str(p["id"]))["size"])
	var need: int = maxi(0, get_bag_capacity() - have)
	var listed: Array = []
	for i in range(market_baits.size()):
		if str(market_baits[i]) != "":
			listed.append(IncData.get_bait(str(market_baits[i])))
	listed.sort_custom(func(a, b): return int(a["size"]) > int(b["size"]))
	var budget: int = 0
	var slots: int = 0
	for b in listed:
		if slots >= need:
			break
		budget += int(b["price"])
		slots += int(b["size"])
	# 이탈 없는(tier 0) 기본종 중 가장 많이 가진 종을 추천
	var best: String = ""
	var best_n: float = 0.0
	for c in IncData.CREATURES:
		var cid: String = str(c["id"])
		if int(c["tier"]) != 0 or preview_sell_departure(cid, 1.0) > 0.0:
			continue
		var n: float = floor(float(army_counts.get(cid, 0.0)))
		if n > best_n:
			best = cid
			best_n = n
	off["budget"] = budget
	off["need_slots"] = need
	if best == "" or get_market_sales_left() <= 0:
		return off
	var unit: int = maxi(1, get_creature_sell_unit_price(best))
	var per_bait: Dictionary = {}
	for b in listed:
		var gap: int = int(b["price"]) - money
		if gap > 0 and ceil(float(gap) / unit) <= best_n:
			per_bait[str(b["id"])] = int(ceil(float(gap) / unit))
	var short: int = budget - money
	if short <= 0:
		off["per_bait"] = per_bait
		off["cid"] = best
		off["name"] = str(IncData.get_creature(best)["name"])
		return off
	var cnt: float = minf(best_n, ceil(float(short) / unit))
	return {
		"active": true, "shortfall": short, "budget": budget, "need_slots": need, "cid": best,
		"name": str(IncData.get_creature(best)["name"]), "count": cnt, "money": int(cnt) * unit,
		"share": cnt / maxf(1.0, get_total_army()), "per_bait": per_bait,
	}

## 구구마켓 동물 팔기 탭: 도트 한도 바 · 보너스 칩 · 행 목록 (상세 수량은 get_sell_preview)
func get_market_sell_model() -> Dictionary:
	var left: int = get_market_sales_left()
	var dots: Array = []
	for i in range(MARKET_SALES_PER_DAY):
		dots.append(i < market_sales_today)
	var chips: Array = []
	if has_equip("acc_phone"):
		chips.append("구구폰 +50%")
	var gold_lv: int = get_meta_lv("meta_gold")
	if gold_lv > 0:
		chips.append("시세 +%d%%" % (gold_lv * 10))
	var rows: Array = []
	for c in IncData.CREATURES:
		var cid: String = str(c["id"])
		var owned: float = floor(float(army_counts.get(cid, 0.0)))
		if owned < 1.0:
			continue
		var tier: int = clampi(int(c["tier"]), 0, SELL_DEPART_RATE.size() - 1)
		var is_u: bool = tier == UNIQUE_TIER
		var dep1: float = preview_sell_departure(cid, 1.0)
		var up: int = get_creature_sell_unit_price(cid)
		rows.append({
			"cid": cid, "name": str(c["name"]), "tier": tier, "tier_label": IncData.TIER_LABELS[tier], "tier_color": IncData.TIER_COLORS[tier],
			"owned": owned, "owned_text": IncData.fmt_num(owned), "unit_price": up, "unit_price_text": IncData.fmt_won(up),
			"depart_chip": "효과 사라짐" if is_u else ("-%d%%" % int(round(SELL_DEPART_RATE[tier] * 100.0)) if tier > 0 else ""),
			"depart_one": dep1, "depart_one_text": "이탈 없음" if dep1 <= 0.0 else "1마리 이탈 -%s" % IncData.fmt_num(dep1),
			"is_unique": is_u, "can_sell": left > 0 and not market_exit_pending,
		})
	return {
		"sales_used": market_sales_today, "sales_max": MARKET_SALES_PER_DAY, "sales_left": left, "dots": dots,
		"quota_text": "오늘 판매 %d/%d" % [market_sales_today, MARKET_SALES_PER_DAY], "bonus_chips": chips, "rows": rows,
		"cta": get_market_cta_model(),
	}

## 302호 노트북 올인원 (ADR-025): 탭 배지 · 내일 출격 버튼 상태 · 1줄 안내
func get_laptop_model() -> Dictionary:
	var parcels: int = get_home_parcel_count()
	# sleep_and_start_next_day()와 같은 규칙: 시위 직후 밤은 Day 1 유지, 그 외 +1
	var tomorrow_dic: int = day_in_cycle if not last_protest_result.is_empty() else mini(3, day_in_cycle + 1)
	var notes: Array = []
	if parcels > 0:
		notes.append("뜯지 않은 택배가 %d개 있어요" % parcels)
	if bag_baits.is_empty():
		notes.append("가방이 비어 있어요" if not can_claim_emergency_rations() else "가방·창고가 비어서 비상 식빵 %d개를 받아요" % EMERGENCY_RATION_COUNT)
	elif get_bag_used_slots() < get_bag_capacity():
		notes.append("가방에 빈 칸이 %d칸 있어요" % (get_bag_capacity() - get_bag_used_slots()))
	return {
		"parcel_badge": parcels, "has_rat_choice": not active_rat_choice.is_empty(), "unboxed_waiting": unboxed_equips.size(),
		"bag_used_slots": get_bag_used_slots(), "bag_capacity": get_bag_capacity(), "bag_count": bag_baits.size(),
		"pantry_count": pantry_baits.size(), "can_refill_yesterday": not last_bag_template.is_empty(),
		"discovered": discovered.size(), "species_total": IncData.CREATURES.size(), "stamps": stamps,
		"hallway": home_use_hallway_cutscene, "hallway_reason": home_hallway_reason,
		"sleep_enabled": not home_input_locked, "sleep_ready": can_sleep_and_go_park(), "sleep_note": notes[0] if not notes.is_empty() else "",
		"tabs": LAPTOP_TABS, "default_tab": "wiki",
		"parcel_box_visible": parcels > 0 or not unboxed_equips.is_empty(),
		"postit_lines": ["%d차 마감 %s" % [deadline_idx + 1, "D-DAY" if day_in_cycle >= 3 else "D-%d" % (3 - day_in_cycle)],
			"현재 %s마리" % IncData.fmt_num(get_total_army()), "목표 %s마리" % IncData.fmt_target(float(get_deadline_def()["target"]))],
		"notes": notes, "tomorrow_text": "%d일차 · %d차 시위 %s" % [total_day + 1, deadline_idx + 1, "D-DAY" if tomorrow_dic >= 3 else "D-%d" % (3 - tomorrow_dic)],
	}

## 이모지·이모지 변형 문자 제거 (ADR-024 데이터 desc를 UI용으로 쓸 때)
static func _clean_text(s: String) -> String:
	var out: String = ""
	for ch in s:
		var u: int = ch.unicode_at(0)
		if u >= 0x1F000 or (u >= 0x2600 and u <= 0x27BF) or u == 0xFE0F or u == 0x200D:
			continue
		out += ch
	return out.strip_edges().replace("  ", " ")

## ADR-027 [구구은행] 상단 배너: 잔액 + 마지막 입출금
func get_bank_banner_model() -> Dictionary:
	var last: Dictionary = {}
	if not bank_log.is_empty():
		var e: Dictionary = bank_log[bank_log.size() - 1]
		var d: int = int(e["delta"])
		last = {
			"delta": d, "is_deposit": d > 0, "reason": e["reason"], "label": e["label"],
			"text": ("입금 +%s" if d > 0 else "출금 -%s") % IncData.fmt_won(absi(d)),
		}
	return {"app_name": "구구은행", "balance": money, "balance_text": "잔액 %s" % IncData.fmt_won(money), "last": last}

## ADR-026 벤치 먹이 봉투: 남은 먹이를 종류별 1개 대표로 묶음 (가방 순서대로)
func get_bench_bait_model() -> Dictionary:
	var groups: Array = []
	var index_of: Dictionary = {}
	var sel_idx: int = selected_bag_idx if _is_bait_throwable(selected_bag_idx) else -1
	var sel_id: String = bag_baits[sel_idx] if sel_idx >= 0 else ""
	for i in range(bag_baits.size()):
		if not _is_bait_throwable(i):
			continue
		var bid: String = bag_baits[i]
		if not index_of.has(bid):
			var bd: Dictionary = IncData.get_bait(bid)
			index_of[bid] = groups.size()
			groups.append({"bait_id": bid, "name": str(bd.get("name", "")), "size": int(bd.get("size", 1)),
				"count": 0, "count_text": "", "selected": bid == sel_id, "first_idx": i})
		groups[index_of[bid]]["count"] += 1
	for g in groups:
		g["count_text"] = "×%d" % int(g["count"])
		var used := bread_used(g.first_idx)
		if used>0:
			g["portion"] = used
			g["count_text"] = "%d/%d" % [int(g.size)-used,g.size]
			if g.count>1:
				g["count_text"] += " +%d" % (g.count-1)
	return {"groups": groups, "selected_bait_id": sel_id, "remaining": get_remaining_baits_count()}

## 벤치에서 먹이 종류 클릭 → 그 종류의 남은 첫 먹이 선택. 없으면 false
func select_bench_bait(bait_id: String) -> bool:
	for i in range(bag_baits.size()):
		if bag_baits[i] == bait_id and _is_bait_throwable(i):
			selected_bag_idx = i
			state_changed.emit()
			return true
	return false

## ADR-038 동네생활: 무료나눔 3건(빵·과자·사료 각 1) + 동네소식 3건 + 동네잡담 4건.
## 잡담은 군단 수(min_army)로 풀리고, 최근 풀린 글이 하루 2건까지 먼저 올라온다.
## 같은 날은 항상 같은 목록. 무료나눔과 동네소식은 각각 하루 1건만 신청할 수 있고 결과는 302호에서 문자로 온다.
const COMMUNITY_NEWS_PER_DAY: int = 3
const COMMUNITY_CHAT_PER_DAY: int = 4
const COMMUNITY_FRESH_CHATS: int = 2     # 잡담 4건 중 '최근 해금 4종'에서 뽑는 수
var _community_army: float = 0.0         # 그날 마켓을 연 시점의 군단 수: 새를 팔아도 피드가 바뀌지 않는다
var _community_army_day: int = -1
var pending_free_bait: String = ""       # 오늘 신청한 나눔 먹이 → 302호 복귀 시 창고 입고
var pending_share_id: String = ""
var pending_news_event_id: String = ""   # 오늘 응모한 소식 → 302호 복귀 시 확률 판정
var home_sms: Array[Dictionary] = []     # 아직 안 읽은 302호 문자 {kind, sender, text, chip, won}
var _community_liked: Dictionary = {}
var _community_like_day: int = -1

func _todays_community_posts() -> Array:
	if _community_army_day != total_day:
		_community_army_day = total_day
		_community_army = get_total_army()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([total_day, total_runs, "gugu_community"])
	var pools: Dictionary = {}
	for p in IncData.community_posts():
		if float(p.get("min_army", "0")) > _community_army:
			continue
		var key: String = str(p["group"]) if str(p["category"]) == "share" else str(p["category"])
		if not pools.has(key):
			pools[key] = []
		pools[key].append(p)
	var picked: Array = []
	for want in [["bread", 1], ["snack", 1], ["feed", 1], ["news", COMMUNITY_NEWS_PER_DAY]]:
		var pool: Array = pools.get(want[0], [])
		_shuffle(pool, rng)
		picked.append_array(pool.slice(0, want[1]))
	var chats: Array = pools.get("chat", [])
	var fresh: Array = chats.filter(func(p): return float(p["min_army"]) > 0.0)
	fresh.sort_custom(func(a, b): return float(a["min_army"]) > float(b["min_army"]))
	fresh = fresh.slice(0, COMMUNITY_FRESH_CHATS * 2)
	_shuffle(fresh, rng)
	fresh = fresh.slice(0, COMMUNITY_FRESH_CHATS)
	var rest: Array = chats.filter(func(p): return not fresh.has(p))
	_shuffle(rest, rng)
	picked.append_array(fresh)
	picked.append_array(rest.slice(0, COMMUNITY_CHAT_PER_DAY - fresh.size()))
	return picked

## '전체' 탭: 같은 종류가 3건 이상 붙지 않게 섞는다. 같은 날은 항상 같은 순서.
func _mix_feed(posts: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([total_day, total_runs, "gugu_feed_order"])
	var out: Array = posts.duplicate()
	for _try in 40:
		_shuffle(out, rng)
		var clumped := false
		for i in range(2, out.size()):
			if out[i]["category"] == out[i - 1]["category"] and out[i]["category"] == out[i - 2]["category"]:
				clumped = true
				break
		if not clumped:
			break
	return out

func get_community_model(category: String = "all") -> Dictionary:
	if _community_like_day != total_day:
		_community_liked.clear()
		_community_like_day = total_day
	var posts: Array = []
	var today: Array = _todays_community_posts()
	for p in _mix_feed(today) if category == "all" else today:
		if category == "all" or category == str(p["category"]):
			posts.append(_community_row(p))
	return {"categories": IncData.COMMUNITY_CATEGORIES, "category": category, "posts": posts}

## action: open(신청 가능) · mine(내가 신청함) · locked(오늘 마감) · ""(잡담)
func _community_row(p: Dictionary) -> Dictionary:
	var id: String = str(p["id"])
	var cat: String = str(p["category"])
	var liked: bool = _community_liked.has(id)
	var heat: float = 1.0 + float(deadline_idx) * float(deadline_idx) * 0.9
	var likes: int = int(round(float(2 + absi(hash([id, total_day])) % 8) * heat)) + (1 if liked else 0)
	var used: String = pending_share_id if cat == "share" else (pending_news_event_id if cat == "news" else "")
	var action: String = "" if cat == "chat" else ("open" if used == "" else ("mine" if used == id else "locked"))
	var text: String = ""
	match action:
		"open": text = str(p["action_label"])
		"mine": text = "신청 완료" if cat == "share" else "응모 완료"
		"locked": text = "오늘 나눔 마감" if cat == "share" else "오늘 응모 마감"
	var row: Dictionary = {
		"id": id, "category": cat, "group": str(p["group"]), "tag": str(p["tag"]), "author": str(p["author"]), "text": str(p["text"]),
		"meta_text": str(p["meta_text"]), "likes": likes, "liked": liked, "action": action, "action_text": text,
		"chance": int(p["chance_pct"]), "reward_type": str(p["reward_type"]), "reward_id": str(p["reward_id"]), "reward_qty": int(p["reward_qty"]),
		"reward_name": "", "reward_size": 0, "reward_note": "",
	}
	if row.reward_type == "bait":
		var bd: Dictionary = IncData.get_bait(row.reward_id)
		row.reward_name = "%s x%d" % [str(bd["name"]), row.reward_qty]
		row.reward_size = int(bd["size"])
		row.reward_note = str(bd["short_tag"])
	elif row.reward_type == "money":
		row.reward_name = "사례금 %s" % IncData.fmt_won(row.reward_qty)
	return row

## 무료나눔 신청 · 동네소식 응모. 하루 1건씩, 오늘 올라온 글만. 결과는 마켓에서 알려 주지 않는다.
func claim_community_post(post_id: String) -> bool:
	if phase != Phase.PHONE_MARKET or market_exit_pending:
		return false
	for p in _todays_community_posts():
		if str(p["id"]) != post_id:
			continue
		if _community_row(p)["action"] != "open":
			return false
		if str(p["category"]) == "share":
			pending_share_id = post_id
			pending_free_bait = str(p["reward_id"])
		else:
			pending_news_event_id = post_id
		save_game()
		state_changed.emit()
		return true
	return false

## 302호 복귀: 나눔 먹이는 창고로, 동네소식은 여기서 확률 판정. 둘 다 문자로 남긴다.
func _deliver_community_rewards() -> void:
	if pending_free_bait != "":
		var share: Dictionary = IncData.get_community_post(pending_share_id)
		var qty: int = maxi(1, int(share.get("reward_qty", "1")))
		var bname: String = str(IncData.get_bait(pending_free_bait)["name"])
		for _i in qty:
			pantry_baits.append(pending_free_bait)
		home_sms.append({"kind": "share", "day": total_day, "sender": "구구마켓 무료나눔", "won": true,
			"text": "신청하신 [%s x%d], 302호 문 앞에 도착해서 자취방 창고에 넣어 두었어요!" % [bname, qty],
			"chip": "창고 자동 입고: %s +%d" % [bname, qty]})
	var news: Dictionary = IncData.get_community_post(pending_news_event_id)
	pending_free_bait = ""
	pending_share_id = ""
	pending_news_event_id = ""
	if news.is_empty():
		return
	var won: bool = randf() * 100.0 < float(news["chance_pct"])
	var n: int = int(news["reward_qty"])
	var chip: String = ""
	if won and str(news["reward_type"]) == "money":
		_money_delta(n, "community")
		chip = "당첨 보상: %s 입금 완료!" % IncData.fmt_won(n)
	elif won:
		for _i in n:
			pantry_baits.append(str(news["reward_id"]))
		chip = "당첨 보상: %s +%d 자동 입고!" % [str(IncData.get_bait(str(news["reward_id"]))["name"]), n]
	home_sms.append({"kind": "news", "day": total_day, "sender": str(news["author"]), "won": won,
		"text": str(news["success_text" if won else "fail_text"]), "chip": chip})

## 읽은 문자는 수신함에 남는다 (최근 SMS_LOG_MAX건). 같은 발신자끼리 한 대화로 묶고 새 문자가 위로 온다.
const SMS_LOG_MAX: int = 24
var sms_log: Array[Dictionary] = []

func _archive_home_sms() -> void:
	sms_log.append_array(home_sms)
	home_sms.clear()
	while sms_log.size() > SMS_LOG_MAX:
		sms_log.remove_at(0)

func get_sms_threads() -> Array:
	var threads: Dictionary = {}
	for unread in [true, false]:
		var list: Array = home_sms if unread else sms_log
		for i in range(list.size() - 1, -1, -1):
			var m: Dictionary = list[i]
			var who: String = str(m["sender"])
			if not threads.has(who):
				threads[who] = {"sender": who, "unread": false, "messages": []}
			var ago: int = maxi(0, total_day - int(m.get("day", total_day)))
			var row: Dictionary = m.duplicate()
			row["when"] = "방금 전" if ago == 0 else ("어제" if ago == 1 else "%d일 전" % ago)
			threads[who].messages.append(row)
			threads[who].unread = threads[who].unread or unread
	return threads.values()

func read_home_sms() -> void:
	_archive_home_sms()
	save_game()
	state_changed.emit()

func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t

## ♡ 공감하기 (+1 토글, 그날만 유지 · 저장 안 함 · 게임 효과 없음). 반환: 공감 상태
func toggle_community_like(post_id: String) -> bool:
	if _community_like_day != total_day:
		_community_liked.clear()
		_community_like_day = total_day
	if _community_liked.has(post_id):
		_community_liked.erase(post_id)
		return false
	_community_liked[post_id] = true
	return true

## 장비 1줄 (나의 구구 · 택배 비교 공용)
func _equip_row(slot_key: String, eid: String) -> Dictionary:
	var ed: Dictionary = IncData.get_equip(eid) if eid != "" else {}
	var slot: String = "acc" if slot_key.begins_with("acc") else slot_key
	var label: String = str(IncData.SLOT_LABELS.get(slot, slot))
	if slot_key == "acc1" or slot_key == "acc2":
		label += " %s" % slot_key.substr(3)
	return {
		"slot_key": slot_key, "slot_label": label, "equip_id": eid, "empty": ed.is_empty(),
		"name": str(ed.get("name", "비어 있음")), "short_tag": str(ed.get("short_tag", "")),
		"desc": _clean_text(str(ed.get("desc", ""))),
	}

## ADR-027 나의 구구: 프로필 1줄 + 착용 장비(모자·상의·가방·소지품 2칸) + 합류한 유일 오라
func get_my_gugu_model() -> Dictionary:
	var rows: Array = []
	for k in ["hat", "top", "bag", "acc1", "acc2"]:
		rows.append(_equip_row(k, str(equipped.get(k, ""))))
	var uniques: Array = []
	for cid in get_active_unique_ids():
		var c: Dictionary = IncData.get_creature(cid)
		uniques.append({"id": cid, "name": str(c.get("name", "")), "aura": _clean_text(str(c.get("desc", ""))).trim_prefix("유일!").strip_edges()})
	return {"profile_text": "김구구 · 한울시 구포구 302호", "equips": rows, "uniques": uniques, "has_uniques": not uniques.is_empty()}

## ADR-028 책상 위 3D 택배상자: 안 뜯은 상자 수 + 다음에 뜯을 것
func get_parcel_box_model() -> Dictionary:
	var items: Array = []
	for i in range(pending_parcels.size()):
		var p: Dictionary = pending_parcels[i]
		items.append({"idx": i, "kind": str(p.get("kind", "")), "id": str(p.get("id", "")), "label": _clean_text(str(p.get("label", ""))), "source": _clean_text(str(p.get("source", "")))})
	return {"visible": not pending_parcels.is_empty() or not unboxed_equips.is_empty(), "badge": pending_parcels.size(),
		"items": items, "unboxed_waiting": unboxed_equips.size()}

## 운송장 팝업: 뜯은 장비(unboxed_equips[idx]) vs 지금 착용 중 비교
## 버튼: [사용하기 (교체 장착 · 기존 폐기)] → equip_unboxed(idx, acc_slot) / [버리기] → discard_unboxed(idx)
## 소지품은 2칸: 빈 칸이 있으면 거기, 둘 다 차 있으면 replace_choices 중 하나를 골라 acc_slot(1/2)로 넘김
func get_unboxed_compare_model(idx: int) -> Dictionary:
	if idx < 0 or idx >= unboxed_equips.size():
		return {}
	var eid: String = unboxed_equips[idx]
	var ed: Dictionary = IncData.get_equip(eid)
	var slot: String = str(ed.get("slot", ""))
	var current: Array = []
	var needs_choice: bool = false
	if slot == "acc":
		var a1: String = str(equipped["acc1"])
		var a2: String = str(equipped["acc2"])
		if a1 != "" and a2 != "":
			needs_choice = true
			current = [_equip_row("acc1", a1), _equip_row("acc2", a2)]
		else:
			current = [_equip_row("acc1" if a1 == "" else "acc2", "")]
	else:
		current = [_equip_row(slot, str(equipped.get(slot, "")))]
	var replaces: bool = not current[0]["empty"]
	var new_row: Dictionary = _equip_row("acc1" if slot == "acc" else slot, eid)
	new_row["slot_label"] = str(IncData.SLOT_LABELS.get(slot, slot))
	return {
		"idx": idx, "new": new_row, "current": current, "needs_acc_choice": needs_choice,
		"use_text": "사용하기 (교체 장착 · 기존 폐기)" if replaces else "사용하기 (장착)",
		"discard_text": "버리기 (안 씀)",
		"warn_text": "기존 %s은(는) 사라져요" % str(current[0]["name"]) if replaces and not needs_choice else ("바꿀 소지품을 골라 주세요" if needs_choice else ""),
	}

## GG 브라우저 2탭 (ADR-037: 가방 싸기는 책상 위 에코백 모달로 분리)
const LAPTOP_TABS: Array[Dictionary] = [
	{"id": "wiki", "title": "구포 생물위키", "url": "gugu.wiki/w/한울시_구포구_생물도감"},
	{"id": "minwon", "title": "구포 민원24", "url": "minwon24.gupo.hanul.go.kr/apply"},
]

## 구포 생물위키: 30종 5열 카드 + 등급 필터 (tier -1 = 전체, 4 = 유일 6대장)
func get_wiki_model(tier_filter: int = -1) -> Dictionary:
	var cards: Array = []
	var found_by_tier: Array = [0, 0, 0, 0, 0]
	var total_by_tier: Array = [0, 0, 0, 0, 0]
	for c in IncData.CREATURES:
		var t: int = int(c["tier"])
		var cid: String = str(c["id"])
		var found: bool = discovered.has(cid)
		total_by_tier[t] += 1
		if found:
			found_by_tier[t] += 1
		if tier_filter >= 0 and t != tier_filter:
			continue
		cards.append({
			"id": cid, "tier": t, "tier_label": IncData.TIER_LABELS[t], "family": str(c["family"]), "base": str(c["base"]),
			"discovered": found, "name": str(c["name"]) if found else "???",
			"desc": _clean_text(str(c["desc"])) if found else "아직 못 만난 생물이에요",
			"sell_price_text": IncData.fmt_won(int(c["sell_price"])) if found else "",
		})
	var filters: Array = [{"tier": -1, "label": "전체", "found": discovered.size(), "total": IncData.CREATURES.size()}]
	for t in range(5):
		filters.append({"tier": t, "label": "유일 6대장" if t == 4 else IncData.TIER_LABELS[t], "found": found_by_tier[t], "total": total_by_tier[t]})
	return {"cards": cards, "filters": filters, "tier_filter": tier_filter, "columns": 5,
		"progress_text": "%d / %d종" % [discovered.size(), IncData.CREATURES.size()]}

## 구포 민원24: 도장으로 영구 업그레이드 (MAX면 '구포구청 승인완료' 도장)
func get_minwon_model() -> Dictionary:
	var rows: Array = []
	for m in IncData.META_UPGRADES:
		var mid: String = str(m["id"])
		var lv: int = get_meta_lv(mid)
		var mx: int = int(m["max_lv"])
		var cost: int = get_meta_cost(mid)
		rows.append({
			"id": mid, "name": str(m["name"]), "desc": _clean_text(str(m["desc"])), "lv": lv, "max_lv": mx,
			"lv_text": "Lv.%d / %d" % [lv, mx], "is_max": lv >= mx, "cost": cost,
			"cost_text": "" if lv >= mx else "도장 %d개" % cost, "can_apply": lv < mx and stamps >= cost,
		})
	return {"stamps": stamps, "stamps_text": "보유 도장 %d개" % stamps, "rows": rows}

## ============================================================================
## 페이즈 3: 자취방 복귀 — 택배 언박싱 & 장비 정비 & 내일 가방 싸기
## ============================================================================
func _enter_home_prep(hallway_reason: String = "") -> void:
	phase = Phase.HOME_PREP
	home_input_locked = false
	# ADR-025: 평소 밤은 바로 책상 착석, 1일차 첫 귀가·경찰 훈방 귀가만 복도 입실 컷신
	if hallway_reason == "" and total_day == 1:
		hallway_reason = "first_day"
	home_hallway_reason = hallway_reason
	home_use_hallway_cutscene = hallway_reason != ""
	# 전날 공원에서 다 뿌린 가방은 비우고 내일 가방을 새로 싼다!
	bag_baits.clear()
	_bread_used.clear()
	thrown_mask.clear()
	_archive_home_sms()
	_deliver_community_rewards()   # ADR-038
	# 유자 카피바라 (ADR-014): 보유 중이면 매일 밤 3칸 대형 먹이 1개 공짜 택배
	if has_active_unique("rat"):
		var cap_bait: String = _pick_random_bait_of_size(3)
		var cap_def: Dictionary = IncData.get_bait(cap_bait)
		pending_parcels.append({
			"kind": "bait", "id": cap_bait, "source": "카피바라 야간 택배",
			"label": "%s (%d칸)" % [str(cap_def["name"]), int(cap_def["size"])],
		})
	phase_changed.emit(phase)
	save_game()
	state_changed.emit()

func unbox_parcel(idx: int) -> Dictionary:
	if idx < 0 or idx >= pending_parcels.size():
		return {}
	var p: Dictionary = pending_parcels[idx]
	pending_parcels.remove_at(idx)
	var kind: String = str(p["kind"])
	_sfx("play_bread_pop")
	if kind == "equip":
		unboxed_equips.append(str(p["id"]))
	elif kind == "bait":
		pantry_baits.append(str(p["id"]))
	elif kind == "rat_choice":
		var ch: Array = p.get("choices", [])
		active_rat_choice.clear()
		for item in ch:
			active_rat_choice.append(str(item))
	save_game()
	state_changed.emit()
	return p

func pick_rat_choice(choice_idx: int) -> void:
	if choice_idx >= 0 and choice_idx < active_rat_choice.size():
		pantry_baits.append(active_rat_choice[choice_idx])
		_sfx("play_absorb", [2])
	active_rat_choice.clear()
	save_game()
	state_changed.emit()

## 엄격한 「장착 or 버리기」 (환급/합성 없음!)
func equip_unboxed(idx: int, acc_slot_num: int = 1) -> void:
	if idx < 0 or idx >= unboxed_equips.size():
		return
	var eid: String = unboxed_equips[idx]
	var edef: Dictionary = IncData.get_equip(eid)
	if edef.is_empty():
		return
	var slot: String = str(edef["slot"])
	if slot == "acc":
		var key: String = "acc1" if acc_slot_num == 1 else "acc2"
		if str(equipped["acc1"]) == "":
			key = "acc1"
		elif str(equipped["acc2"]) == "":
			key = "acc2"
		equipped[key] = eid
	else:
		equipped[slot] = eid
	unboxed_equips.remove_at(idx)
	# 만약 창고마트 장바구니를 장착했으면 가방 안의 1칸 먹이는 창고로 되돌림
	if is_size1_banned():
		for i in range(bag_baits.size() - 1, -1, -1):
			if int(IncData.get_bait(bag_baits[i])["size"]) == 1:
				pantry_baits.append(bag_baits[i])
				bag_baits.remove_at(i)
	# 가방 용량이 줄었으면 초과 먹이 창고로 반환
	while get_bag_used_slots() > get_bag_capacity() and not bag_baits.is_empty():
		pantry_baits.append(bag_baits.pop_back())
	_sfx("play_jackpot")
	save_game()
	state_changed.emit()

func discard_unboxed(idx: int) -> void:
	if idx < 0 or idx >= unboxed_equips.size():
		return
	unboxed_equips.remove_at(idx)
	_sfx("play_ui_click")
	save_game()
	state_changed.emit()

func pack_pantry_bait(pantry_idx: int) -> bool:
	if pantry_idx < 0 or pantry_idx >= pantry_baits.size():
		bag_pack_rejected.emit("", "invalid")
		return false
	var bid: String = pantry_baits[pantry_idx]
	var sz: int = int(IncData.get_bait(bid)["size"])
	if sz == 1 and is_size1_banned():
		bag_pack_rejected.emit(bid, "size1_banned")
		return false
	if get_bag_used_slots() + sz > get_bag_capacity():
		bag_pack_rejected.emit(bid, "full")
		return false
	var slot_start: int = get_bag_used_slots()
	pantry_baits.remove_at(pantry_idx)
	bag_baits.append(bid)
	_sfx("play_ui_click")
	bag_item_added.emit(bid, slot_start, sz)
	state_changed.emit()
	return true

## ADR-011: 공짜 먹이는 가방·창고가 완전히 비었을 때만 (소프트락 방지 비상 식빵 · ADR-038에서 1개로 축소)
func can_claim_emergency_rations() -> bool:
	return bag_baits.is_empty() and pantry_baits.is_empty()

func claim_emergency_rations() -> bool:
	if not can_claim_emergency_rations():
		return false
	var cap: int = get_bag_capacity()
	for _i in range(EMERGENCY_RATION_COUNT):
		if get_bag_used_slots() + 1 > cap:
			break
		bag_baits.append(EMERGENCY_RATION_ID)
	_sfx("play_ui_click")
	bag_bulk_changed.emit()
	state_changed.emit()
	return true

func unpack_bag_bait(bag_idx: int) -> void:
	if bag_idx < 0 or bag_idx >= bag_baits.size():
		return
	var bid: String = bag_baits[bag_idx]
	var slot_start: int = get_bag_slot_start(bag_idx)
	bag_baits.remove_at(bag_idx)
	# 무료 무한 보급이 없어졌으므로 꺼낸 먹이는 크기와 상관없이 전부 창고로 되돌린다
	pantry_baits.append(bid)
	_sfx("play_ui_click")
	bag_item_removed.emit(bid, slot_start, int(IncData.get_bait(bid)["size"]))
	state_changed.emit()

## 취침 전 확인 팝업용: 창고에 지금 가방에 들어갈 먹이가 남아 있나
func can_pack_more_baits() -> bool:
	var free: int = get_bag_capacity() - get_bag_used_slots()
	var ban1: bool = is_size1_banned()
	for bid in pantry_baits:
		var sz: int = int(IncData.get_bait(bid)["size"])
		if sz <= free and not (sz == 1 and ban1):
			return true
	return false

func can_sleep_and_go_park() -> bool:
	if home_input_locked:
		return false
	if not pending_parcels.is_empty() or not unboxed_equips.is_empty() or not active_rat_choice.is_empty():
		return false
	# 가방이 비어도 창고까지 완전히 비었다면 잠들 때 비상 식빵이 지급되므로 통과
	return not bag_baits.is_empty() or can_claim_emergency_rations()

func unbox_all_parcels() -> void:
	while not pending_parcels.is_empty():
		var first: Dictionary = pending_parcels[0]
		unbox_parcel(0)
		# 2택1 보따리가 나오면 사용자가 고를 수 있게 잠시 멈춤!
		if str(first.get("kind", "")) == "rat_choice":
			break

## 어제 그대로: 창고에 있는 먹이로만 어제 조합을 재현 (무료 생성 없음) → 남은 칸은 자동 채우기
func refill_yesterday_bag() -> void:
	for bid in bag_baits:
		pantry_baits.append(bid)
	bag_baits.clear()

	var cap: int = get_bag_capacity()
	var ban1: bool = is_size1_banned()
	for bid in last_bag_template:
		var sz: int = int(IncData.get_bait(bid)["size"])
		if sz == 1 and ban1:
			continue
		if get_bag_used_slots() + sz > cap:
			continue
		var p_idx: int = pantry_baits.find(bid)
		if p_idx >= 0:
			pantry_baits.remove_at(p_idx)
			bag_baits.append(bid)
	_auto_fill_from_pantry()
	_sfx("play_ui_click")
	bag_bulk_changed.emit()
	state_changed.emit()

## 빈 칸 자동 채우기: 창고 먹이를 큰 것(3→2→1칸)부터 적재. 가방·창고 모두 비었으면 비상 식빵.
func auto_fill_empty_bag_slots() -> void:
	_auto_fill_from_pantry()
	if can_claim_emergency_rations():
		claim_emergency_rations()
		return
	_sfx("play_ui_click")
	bag_bulk_changed.emit()
	state_changed.emit()

func _auto_fill_from_pantry() -> void:
	var cap: int = get_bag_capacity()
	for target_sz in [3, 2, 1]:
		# 큰 먹이를 넣으면서 1칸 금지 여부가 바뀔 수 있으므로 매 크기마다 다시 판정
		if target_sz == 1 and is_size1_banned():
			continue
		var i: int = 0
		while i < pantry_baits.size():
			var bid: String = pantry_baits[i]
			var sz: int = int(IncData.get_bait(bid)["size"])
			if sz == target_sz and get_bag_used_slots() + sz <= cap:
				pantry_baits.remove_at(i)
				bag_baits.append(bid)
			else:
				i += 1

## ============================================================================
## 302호 복도 택배 단일 API & 입실 연출 입력 잠금 (ADR-009)
## ============================================================================
## 문 앞(또는 문 옆)에 남은 택배 수: 주문 택배 + 쥐 2택1 보따리 + 언박싱 후 장착 대기 장비
func get_home_parcel_count() -> int:
	return pending_parcels.size() + (1 if not active_rat_choice.is_empty() else 0) + unboxed_equips.size()

func has_home_parcels() -> bool:
	return get_home_parcel_count() > 0

## 문 클릭 시 호출: 입력을 잠그고 home_entry_started 발신. 연출이 끝나면 set_home_input_locked(false)
func begin_home_entry() -> bool:
	var has_p: bool = has_home_parcels()
	home_input_locked = true
	home_entry_started.emit(has_p)
	return has_p

func set_home_input_locked(locked: bool) -> void:
	home_input_locked = locked

func sleep_and_start_next_day() -> void:
	if home_input_locked:
		return
	# 가방·창고가 완전히 비었으면 비상 식빵 1개 지급 (소프트락 방지 · ADR-038)
	if bag_baits.is_empty():
		claim_emergency_rations()
	if bag_baits.is_empty():
		return
	last_bag_template = bag_baits.duplicate()

	# 마감날 시위 후 집에서 자고 일어나면 이미 day_in_cycle=1로 세팅되어 있으므로, 일반 1~2일차만 +1!
	if last_protest_result.is_empty():
		day_in_cycle = mini(3, day_in_cycle + 1)
	else:
		last_protest_result.clear()
	total_day += 1

	# 삼색냥 기준: 마지막 공원 날의 증가분 (마켓 판매·시위·아침 보은은 포함하지 않음)
	yesterday_gain = park_gain_today
	park_gain_today = 0.0
	_reset_day_throw_flags()
	phase = Phase.PARK_DAY
	phase_changed.emit(phase)

	# 어제 먹인 고양이들의 아침 보은 & 보온 도시락 가방 정산!
	_resolve_morning_gifts()
	save_game()
	state_changed.emit()

func _resolve_morning_gifts() -> void:
	var lucky_on: bool = has_active_unique("cat")
	if pending_cat_gifts.is_empty() and pending_lunchbox_bonus <= 0 and not lucky_on:
		return
	var lines: Array[String] = []
	var total_added: float = 0.0
	var cat_extra: float = 3.0 if has_equip("hat_catband") else 0.0
	var bell_on: bool = has_equip("acc_bell")
	var calico_double_used: bool = false
	var hype: float = get_hype_mult()
	var base_table: Array[float] = [3.0, 7.0, 14.0]  # 고등어·치즈태비·너구리 (×입소문)

	for g in pending_cat_gifts:
		var tier: int = clampi(int(g["tier"]), 0, 3)
		# ADR-010: 삼색냥 대보은은 하루 최대 1회. 초과분은 한 등급 아래(너구리 +14×입소문)로 정산
		var capped_calico: bool = (tier == 3 and calico_double_used)
		if capped_calico:
			tier = 2
		var gname: String = str(g["name"])
		var mult: float = 2.0 if (bell_on and randf() < 0.35) else 1.0
		var bell_tag: String = " (방울 ×2)" if mult > 1.5 else ""
		if tier == 3:
			# 삼색냥: 어제 공원 증가분을 한 번 더(+100%), 최소 +12×입소문. 방울 35% 발동 시 +200%.
			calico_double_used = true
			var add_n: float = floor(maxf(yesterday_gain, 12.0 * hype) * mult)
			add_creature("pigeon_base", add_n)
			total_added += add_n
			lines.append("%s 대보은 · 비둘기 +%s%s" % [gname, IncData.fmt_num(add_n), bell_tag])
		else:
			var add_n: float = (base_table[tier] + cat_extra) * hype * mult
			add_creature("pigeon_base", add_n)
			total_added += add_n
			lines.append("%s 보은 · 비둘기 +%s%s" % [gname, IncData.fmt_num(add_n), bell_tag])

	# 황금 복고양이 (ADR-014): 보유 중이면 매일 아침 어제 증가분 +50% (삼색냥과 독립 합산)
	if lucky_on:
		var lucky_n: float = floor(yesterday_gain * LUCKY_CAT_AURA)
		if lucky_n > 0.0:
			add_creature("pigeon_base", lucky_n)
			total_added += lucky_n
			lines.append("황금 복고양이 효과 · 비둘기 +%s" % IncData.fmt_num(lucky_n))

	if pending_lunchbox_bonus > 0:
		add_creature("pigeon_base", float(pending_lunchbox_bonus))
		total_added += float(pending_lunchbox_bonus)
		lines.append("보온 도시락 · 비둘기 +%d" % pending_lunchbox_bonus)

	pending_cat_gifts.clear()
	pending_lunchbox_bonus = 0
	if total_added > 0.0:
		# ADR-008: 암전 페이드 중에 지나가지 않도록 보관 → JUICE가 아침 카메라 준비 후 consume_morning_report()
		pending_morning_report = {"lines": lines, "total_added": total_added}
		_sfx("play_jackpot")
		# (호환) 기존 구독자용 즉시 발신은 유지. JUICE가 consume 방식으로 옮기면 제거 예정
		morning_cat_gift.emit(lines, total_added)

## 아침 보은 결과를 1회 꺼내 감 (없으면 빈 Dictionary). {lines: Array[String], total_added: float}
func consume_morning_report() -> Dictionary:
	var r: Dictionary = pending_morning_report
	pending_morning_report = {}
	return r

## ============================================================================
## 세이브 / 로드 (JSON)
## ============================================================================
# A flight has no reward yet. A save during overlapping throws must only
# consume the slots that have already settled.
func _settled_mask() -> Array[bool]:
	var settled := thrown_mask.duplicate()
	for ctx in _pending_throws.values():
		settled[ctx.bag_idx] = false
	return settled

func save_game() -> void:
	if not save_enabled:
		return
	var data: Dictionary = {
		"phase": phase,
		"deadline_idx": deadline_idx,
		"day_in_cycle": day_in_cycle,
		"total_day": total_day,
		"police_warnings": police_warnings,
		"money": money,
		"army_counts": army_counts,
		"discovered": discovered,
		"transformed_landmarks": transformed_landmarks,
		"event_bag_bonus": event_bag_bonus,
		"bag_baits": bag_baits,
		"last_bag_template": last_bag_template,
		"thrown_mask": _settled_mask(),
		"bread_used": _bread_used,
		"selected_bag_idx": selected_bag_idx,
		"pantry_baits": pantry_baits,
		"equipped": equipped,
		"market_equips": market_equips,
		"market_baits": market_baits,
		"market_rerolls_today": market_rerolls_today,
		"market_sold": market_sold,
		"pending_parcels": pending_parcels,
		"unboxed_equips": unboxed_equips,
		"active_rat_choice": active_rat_choice,
		"pending_cat_gifts": pending_cat_gifts,
		"pending_lunchbox_bonus": pending_lunchbox_bonus,
		"last_protest_result": last_protest_result,
		"park_gain_today": park_gain_today,
		"yesterday_gain": yesterday_gain,
		"summoned_uniques": summoned_uniques,
		"last_dividend": last_dividend,
		"last_unique_day": last_unique_day,
		"market_sales_today": market_sales_today,
		"pending_free_bait": pending_free_bait,
		"pending_share_id": pending_share_id,
		"pending_news_event_id": pending_news_event_id,
		"home_sms": home_sms,
		"sms_log": sms_log,
		"community_army": _community_army,
		"data_version": 43,
		"stamps": stamps,
		"meta_levels": meta_levels,
		"run_earned_stamps": run_earned_stamps,
		"total_runs": total_runs,
		"best_army_ever": best_army_ever,
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()
		has_saved_run = true

func _load_meta_and_check_save() -> void:
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		has_saved_run = false
		_setup_fresh_run(false)
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		has_saved_run = false
		_setup_fresh_run(false)
		return
	var d: Dictionary = parsed
	discovered = _migrate_discovered(d.get("discovered", {}), int(d.get("data_version", 0)) < 43)
	stamps = int(d.get("stamps", 0))
	meta_levels = d.get("meta_levels", {})
	_migrate_meta_levels()
	total_runs = int(d.get("total_runs", 0))
	best_army_ever = float(d.get("best_army_ever", 0.0))
	has_saved_run = (int(d.get("phase", Phase.PARK_DAY)) != Phase.GAME_OVER)

## v4.2(18종) 세이브 호환: 등급이 바뀐 종 ID를 같은 등급의 v4.3 종으로 옮김
func _migrate_creature_id(cid: String, legacy: bool) -> String:
	if legacy and IncData.LEGACY_CREATURE_IDS.has(cid):
		return str(IncData.LEGACY_CREATURE_IDS[cid])
	return cid

func _migrate_discovered(src: Variant, legacy: bool) -> Dictionary:
	var out: Dictionary = {}
	if src is Dictionary:
		for k in src.keys():
			out[_migrate_creature_id(str(k), legacy)] = true
	return out

func load_game() -> bool:
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed
	phase = int(d.get("phase", Phase.PARK_DAY))
	var saved_phase: int = phase
	if phase == Phase.PROTEST or phase == Phase.EVENT:
		phase = Phase.HOME_PREP
	var lpr: Variant = d.get("last_protest_result", {})
	last_protest_result = lpr if lpr is Dictionary else {}
	deadline_idx = int(d.get("deadline_idx", 0))
	day_in_cycle = int(d.get("day_in_cycle", 1))
	total_day = int(d.get("total_day", 1))
	police_warnings = int(d.get("police_warnings", 0))
	money = int(d.get("money", START_MONEY))
	bank_log.clear()
	_init_empty_army()
	var legacy: bool = int(d.get("data_version", 0)) < 43
	var saved_army: Dictionary = d.get("army_counts", {})
	for k in saved_army.keys():
		var key: String = _migrate_creature_id(str(k), legacy)
		army_counts[key] = float(army_counts.get(key, 0.0)) + float(saved_army[k])
	discovered = _migrate_discovered(d.get("discovered", {}), legacy)
	transformed_landmarks = d.get("transformed_landmarks", {})
	event_bag_bonus = int(d.get("event_bag_bonus", 0))

	bag_baits.clear()
	for b in d.get("bag_baits", []):
		bag_baits.append(str(b))
	last_bag_template.clear()
	for lb in d.get("last_bag_template", []):
		last_bag_template.append(str(lb))
	if last_bag_template.is_empty():
		last_bag_template = bag_baits.duplicate()
	_bread_used.clear()
	thrown_mask.clear()
	for m in d.get("thrown_mask", []):
		thrown_mask.append(bool(m))
	while thrown_mask.size() < bag_baits.size():
		thrown_mask.append(false)
	for i in bag_baits.size():
		var food := IncData.get_bait(bag_baits[i])
		if not thrown_mask[i] and food.family=="bread":
			var used := clampi(int(d.get("bread_used",{}).get(str(i),0)),0,int(food.size)-1)
			if used>0:
				_bread_used[str(i)] = used
	selected_bag_idx = int(d.get("selected_bag_idx",0))
	day_first_throw_done = thrown_mask.has(true) or not _bread_used.is_empty()
	pantry_baits.clear()
	for pb in d.get("pantry_baits", []):
		pantry_baits.append(str(pb))
	equipped = d.get("equipped", {"hat": "", "top": "", "bag": "", "acc1": "", "acc2": ""})
	market_equips.clear()
	for me in d.get("market_equips", []):
		market_equips.append(str(me))
	market_baits.clear()
	for mb in d.get("market_baits", []):
		market_baits.append(str(mb))
	market_rerolls_today = int(d.get("market_rerolls_today", 0))
	var ms = d.get("market_sold", {})
	market_sold = ms if ms is Dictionary else {}
	pending_parcels.clear()
	for pp in d.get("pending_parcels", []):
		if pp is Dictionary:
			pending_parcels.append(pp)
	unboxed_equips.clear()
	for ue in d.get("unboxed_equips", []):
		unboxed_equips.append(str(ue))
	active_rat_choice.clear()
	for rc in d.get("active_rat_choice", []):
		active_rat_choice.append(str(rc))
	pending_cat_gifts.clear()
	for cg in d.get("pending_cat_gifts", []):
		if cg is Dictionary:
			pending_cat_gifts.append(cg)
	pending_lunchbox_bonus = int(d.get("pending_lunchbox_bonus", 0))
	park_gain_today = float(d.get("park_gain_today", 0.0))
	yesterday_gain = float(d.get("yesterday_gain", 0.0))
	summoned_uniques.clear()
	var su: Variant = d.get("summoned_uniques", {})
	if su is Dictionary:
		for sk in su.keys():
			summoned_uniques[str(sk)] = str(su[sk])
	last_dividend = int(d.get("last_dividend", 0))
	last_unique_day = int(d.get("last_unique_day", -1))
	market_sales_today = int(d.get("market_sales_today", 0))
	pending_free_bait = str(d.get("pending_free_bait", ""))
	pending_share_id = str(d.get("pending_share_id", ""))
	pending_news_event_id = str(d.get("pending_news_event_id", ""))
	home_sms.clear()
	sms_log.clear()
	for old in d.get("sms_log", []):
		if old is Dictionary:
			sms_log.append(old)
	_community_army_day = -1
	if phase == Phase.PHONE_MARKET and d.has("community_army"):
		_community_army_day = total_day
		_community_army = float(d["community_army"])
	for sms in d.get("home_sms", []):
		if sms is Dictionary:
			home_sms.append(sms)
	if legacy:
		# v4.2 세이브: 등급이 한 칸 올라간 삼색냥 아침 보은 예약을 새 등급으로 보정
		for cg in pending_cat_gifts:
			if int(cg.get("tier", 0)) == 2:
				cg["tier"] = 3
	stamps = int(d.get("stamps", 0))
	meta_levels = d.get("meta_levels", {})
	_migrate_meta_levels()
	run_earned_stamps = int(d.get("run_earned_stamps", 0))
	total_runs = int(d.get("total_runs", 1))
	best_army_ever = float(d.get("best_army_ever", 0.0))
	_ensure_valid_selected_idx()
	throw_in_flight = false
	_pending_throws.clear()
	throw_input_locked = false
	day_finish_pending = false
	market_exit_pending = false   # ADR-015: 퇴장 연출 중 저장됐어도 마켓 화면에서 다시 CTA를 누르면 됨
	# ADR-009: HOME_PREP 로드 시 입력 잠금 해제 · ADR-025: 연출 상태는 저장하지 않으므로 로드하면 책상 착석에서 재개
	home_input_locked = false
	home_use_hallway_cutscene = false
	home_hallway_reason = ""
	if phase == Phase.PHONE_MARKET and market_equips.is_empty():
		_roll_market_stock()
	uniques_changed.emit(get_active_unique_ids())
	# 시위 결과 화면에서 저장된 경우: 결과(성금·경고)는 이미 반영됐으므로 다음 단계로 진행만 한다.
	# (예전엔 HOME_PREP로 떨어져 같은 차수 시위를 다시 치르며 성금이 중복 지급됐음)
	if saved_phase == Phase.PROTEST and not last_protest_result.is_empty():
		phase = Phase.PROTEST
		continue_after_protest()
		if phase == Phase.EVENT:
			# 이벤트 내용은 다시 뽑지 않고 건너뛰어 바로 집으로
			current_event = {}
			_enter_home_prep()
	elif saved_phase == Phase.EVENT:
		_deliver_community_rewards()   # 귀갓길 이벤트를 건너뛰고 집에서 재개해도 신청한 나눔은 도착한다
	# 공원에서 먹이를 다 던진 직후 저장된 경우: 마켓 전환 대기 상태로 복원 (페일세이프 포함)
	if phase == Phase.PARK_DAY and not bag_baits.is_empty() and get_remaining_baits_count() == 0:
		day_finish_pending = true
		_arm_failsafe(day_finish_failsafe_sec, notify_throw_sequence_finished)
	return true
