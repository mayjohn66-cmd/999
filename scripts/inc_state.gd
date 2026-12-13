extends Node

## ============================================================================
## 🕊️ 구구단 v4.0 게임 상태 엔진 (Autoload: GameState)
## - 단일 구역(마포구) 8차 연속 시위 마감 (30 → 1억 마리 · 군단 누적!)
## - 하루 3페이즈: ☀️ 공원 먹이 투척(자동 종료) → 📱 폰 중고마켓(판매·택배주문) → 🏠 자취방(택배 언박싱·정비)
## - 마감날(3일차): 집에 안 가고 바로 🏛️ 구청 시위! 실패 시 🚨 경찰 신고 경고(3회 패배), 성공/실패 후 집 복귀
## ============================================================================

const SAVE_PATH := "user://gugudan_v4_save.json"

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
signal home_entry_started(has_parcels: bool)
## 가방 칸 점유 변화: slot_start = bag_baits 순서대로 칸 크기를 누적한 시작 칸 (0부터)
signal bag_item_added(bait_id: String, slot_start: int, size: int)
signal bag_item_removed(bait_id: String, slot_start: int, size: int)
## reason: "full" | "size1_banned" | "invalid"
signal bag_pack_rejected(bait_id: String, reason: String)
## 어제 그대로 / 자동 채우기 / 비상 식빵처럼 한꺼번에 바뀔 때 1회
signal bag_bulk_changed

const BAG_CAPACITY_MAX: int = 10          # ADR-011: 가방 최대 10칸 (UI 1줄 5칸 × 2줄)
const EMERGENCY_RATION_ID: String = "bread_white"
const EMERGENCY_RATION_COUNT: int = 3     # ADR-011: 가방·창고 완전히 비었을 때만 비상 식빵 3개
const RARE_P_MAX: float = 0.28            # ADR-013: 희귀 출현 상한
const SELL_DEPART_RATE: Array[float] = [0.0, 0.05, 0.15]  # ADR-013: 변종/희귀 1마리 판매 시 기본 군단 동반 이탈
const START_ARMY_TABLE: Array[float] = [0.0, 3.0, 6.0, 10.0, 14.0, 18.0]  # ADR-013: 단골 비둘기 소집

## 페일세이프 (ADR-008). 헤드리스(테스트/시뮬)에서는 0 = 다음 프레임 즉시 처리
var resolve_failsafe_sec: float = 3.0
var day_finish_failsafe_sec: float = 4.0
var _throw_serial: int = 0
var _pending_throw_ctx: Dictionary = {}
var day_finish_pending: bool = false
var home_input_locked: bool = false
var pending_morning_report: Dictionary = {}   # {lines: Array[String], total_added: float}
var _throw_boosts: Dictionary = {}           # 이번 투척 희귀 ×3 폭발 예약: base_species -> +200% 횟수
var _throw_boost_src: Dictionary = {}        # base_species -> 폭발을 일으킨 희귀 creature_id
var park_gain_today: float = 0.0             # 오늘 공원 투척으로 늘어난 총 머릿수
var yesterday_gain: float = 0.0              # 삼색냥 아침 보은 기준 (어제 공원 증가분)
var last_sale: Dictionary = {}               # {creature_id, sold, money, departed} — 판매 피드백용
var debug_force_creatures: Array[String] = []  # 테스트·연출 미리보기용: 비어 있지 않으면 등장 생물을 앞에서부터 강제
var save_enabled: bool = true                  # 밸런스 시뮬레이션(tools/balance_sim.gd)에서만 끔

# === 타이틀 / 오프닝 흐름 ===
var title_active: bool = true
var title_transitioning: bool = false
var intro_throw_pending: bool = true
var has_saved_run: bool = false

# === 현재 런 핵심 상태 ===
var phase: int = Phase.PARK_DAY
var deadline_idx: int = 0        # 0..7 (1차 ~ 8차 최종 1억 마리)
var day_in_cycle: int = 1        # 1..3 (3일차 = 마감날!)
var total_day: int = 1
var police_warnings: int = 0     # 0..3 (3회 누적 시 연행 패배!)
var money: int = 1500            # ₩ 보유 자금

# === 도심 생물 18종 군단 누적 ===
var army_counts: Dictionary = {} # creature_id -> float
var discovered: Dictionary = {}  # 영구 18종 도감 (creature_id -> true)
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
var market_rerolls_today: int = 0
var pending_parcels: Array[Dictionary] = []  # {kind, id, label, source, choices?}
var unboxed_equips: Array[String] = []       # 언박싱 완료 → 장착 or 버리기 대기
var active_rat_choice: Array[String] = []    # 당근 무료나눔 박스 2택1 대기

# === 고양이 다음 날 보은 & 보온 도시락 잔향 ===
var pending_cat_gifts: Array[Dictionary] = [] # {tier: 0|1|2, name: String, icon: String}
var pending_lunchbox_bonus: int = 0

# === 돌발 이벤트 & 시위 결과 & 🌳 영구 인크리멘탈 메타 ===
var current_event: Dictionary = {}
var last_protest_result: Dictionary = {}
var stamps: int = 0                      # 🏛️ 민원 도장 (영구 메타 재화!)
var meta_levels: Dictionary = {}         # meta_id -> int
var run_earned_stamps: int = 0
var total_runs: int = 0
var best_army_ever: float = 0.0

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		resolve_failsafe_sec = 0.0
		day_finish_failsafe_sec = 0.0
	_init_empty_army()
	has_saved_run = FileAccess.file_exists(SAVE_PATH)
	if has_saved_run:
		_load_meta_and_check_save()
	else:
		_setup_fresh_run(false)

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
	money = 1500 + get_meta_lv("meta_cash") * 1500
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
	current_event = {}
	last_protest_result = {}
	# 1일차 시작 가방 (기본 용량에 맞춰 빵·과자·사료 균형 세팅!)
	bag_baits = ["bread_white", "bread_white", "snack_shrimp", "snack_shrimp", "feed_kibble"]
	while get_bag_used_slots() < get_bag_capacity():
		bag_baits.append("bread_white")
	last_bag_template = bag_baits.duplicate()
	_reset_day_throw_flags()
	intro_throw_pending = not clear_intro
	total_runs += 1
	state_changed.emit()

func _reset_day_throw_flags() -> void:
	thrown_mask.clear()
	for _i in range(bag_baits.size()):
		thrown_mask.append(false)
	selected_bag_idx = 0
	throw_in_flight = false
	day_first_throw_done = false
	_pending_throw_ctx = {}
	day_finish_pending = false

## ============================================================================
## 🎬 타이틀 & 오프닝 제어
## ============================================================================
func start_new_game_from_title() -> void:
	_setup_fresh_run(false)
	title_transitioning = true
	title_pickup_started.emit()
	state_changed.emit()

func continue_game_from_title() -> void:
	if FileAccess.file_exists(SAVE_PATH) and load_game():
		intro_throw_pending = false
		title_transitioning = true
		title_pickup_started.emit()
		state_changed.emit()
	else:
		start_new_game_from_title()

func finish_title_transition() -> void:
	title_transitioning = false
	title_active = false
	title_dismissed.emit()
	phase_changed.emit(phase)
	state_changed.emit()

func _sfx(fn: String, args: Array = []) -> void:
	if not is_inside_tree():
		return
	var sfx: Node = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method(fn):
		sfx.callv(fn, args)

func complete_intro_throw() -> void:
	intro_throw_pending = false
	add_creature("pigeon_base", 2.0)
	_sfx("play_absorb", [2])
	intro_throw_completed.emit()
	save_game()
	state_changed.emit()

func restart_full_run() -> void:
	_setup_fresh_run(true)
	title_active = false
	title_transitioning = false
	phase_changed.emit(phase)
	save_game()
	state_changed.emit()

## ============================================================================
## 📊 핵심 조회 함수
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
	return 3 + get_meta_lv("meta_police")

func get_meta_lv(mid: String) -> int:
	return int(meta_levels.get(mid, 0))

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

func _ensure_valid_selected_idx() -> int:
	if selected_bag_idx >= 0 and selected_bag_idx < bag_baits.size() and not thrown_mask[selected_bag_idx]:
		return selected_bag_idx
	for i in range(bag_baits.size()):
		if not thrown_mask[i]:
			selected_bag_idx = i
			return i
	return -1

func select_bag_bait(idx: int) -> void:
	if idx >= 0 and idx < bag_baits.size() and not thrown_mask[idx]:
		selected_bag_idx = idx
		state_changed.emit()

## ============================================================================
## ☀️ 페이즈 1: 공원 벤치 — 노-조준 간편 투척 & 식사 후 효과 정산!
## ============================================================================
func begin_park_throw() -> Dictionary:
	if phase != Phase.PARK_DAY or throw_in_flight or intro_throw_pending:
		return {}
	var idx: int = _ensure_valid_selected_idx()
	if idx < 0:
		return {}

	var bait_id: String = bag_baits[idx]
	var bait_def: Dictionary = IncData.get_bait(bait_id)
	var is_first: bool = not day_first_throw_done
	var is_last: bool = (get_remaining_baits_count() == 1)

	thrown_mask[idx] = true
	throw_in_flight = true
	day_first_throw_done = true
	_ensure_valid_selected_idx()

	# 크기 = 투척 조각 수! (헬스장 민소매 3→4, 식빵 클립 마지막 투척 +1)
	var pieces: int = int(bait_def["size"])
	if pieces == 3 and has_equip("top_tank"):
		pieces += 1
	if is_last and has_equip("acc_clip"):
		pieces += 1

	state_changed.emit()
	_throw_serial += 1
	var ctx: Dictionary = {
		"bait_def": bait_def,
		"pieces": pieces,
		"is_first": is_first,
		"is_last": is_last,
		"throw_id": _throw_serial,
	}
	_pending_throw_ctx = ctx
	bait_throw_started.emit(ctx)
	# ADR-008: JUICE가 착지 시 resolve_park_throw(ctx)를 부르지 못해도 3.0s 뒤 IMPL이 자체 정산
	_arm_failsafe(resolve_failsafe_sec, _on_resolve_failsafe.bind(_throw_serial))
	return ctx

## time_scale(히트스톱/슬로모션)의 영향을 받지 않는 페일세이프 타이머. sec <= 0이면 다음 프레임 즉시.
func _arm_failsafe(sec: float, cb: Callable) -> void:
	if sec <= 0.0 or not is_inside_tree():
		cb.call_deferred()
		return
	get_tree().create_timer(sec, true, false, true).timeout.connect(cb)

func _on_resolve_failsafe(throw_id: int) -> void:
	if throw_in_flight and int(_pending_throw_ctx.get("throw_id", -1)) == throw_id:
		resolve_park_throw(_pending_throw_ctx)

func resolve_park_throw(throw_ctx: Dictionary) -> void:
	# 같은 투척을 연출 착지와 페일세이프가 두 번 정산하지 않도록 throw_id로 1회만 허용
	if not throw_in_flight or int(throw_ctx.get("throw_id", -1)) != int(_pending_throw_ctx.get("throw_id", -2)):
		return
	throw_in_flight = false
	_pending_throw_ctx = {}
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
	for p in range(pieces):
		var cid: String = _roll_creature_for_bait(bait_def)
		var was_new: bool = not discovered.has(cid)
		var ev: Dictionary = _apply_creature_effect(cid, bait_id)
		events.append(_finish_event(ev, "creature", cid, p, was_new))

	# === 장비 추가 트리거 (먹이 계열 / 크기) — 각각 독립 스텝 (kind = "equip") ===
	if bait_size == 1 and has_equip("top_hoodie"):
		var was_new_sp: bool = not discovered.has("sparrow_base")
		add_creature("sparrow_base", 1.0 * hype)
		events.append(_finish_event({
			"creature_id": "sparrow_base", "headline": "👕 후드티 덤! 참새 +%s마리" % IncData.fmt_num(1.0 * hype),
			"added": 1.0 * hype, "money": 0, "bait_found": "", "is_double": false,
		}, "equip", "top_hoodie", -1, was_new_sp))
	if family == "bread" and has_equip("top_apron"):
		var was_new_pg: bool = not discovered.has("pigeon_base")
		add_creature("pigeon_base", 2.0 * hype)
		events.append(_finish_event({
			"creature_id": "pigeon_base", "headline": "🥼 앞치마 부스러기! 비둘기 +%s마리" % IncData.fmt_num(2.0 * hype),
			"added": 2.0 * hype, "money": 0, "bait_found": "", "is_double": false,
		}, "equip", "top_apron", -1, was_new_pg))
	if family == "snack" and has_equip("top_vest") and randf() < 0.50:
		money += 1500
		events.append(_finish_event({
			"creature_id": "crow_base", "headline": "🧥 알바 조끼! 바닥 동전 +₩1,500",
			"added": 0.0, "money": 1500, "bait_found": "", "is_double": false,
		}, "equip", "top_vest", -1, false))
	if bait_size >= 2 and has_equip("bag_lunch"):
		pending_lunchbox_bonus += int(4.0 * hype)
	if is_first and has_equip("acc_cheese"):
		var was_new_rat: bool = not discovered.has("rat_base")
		var rat_ev: Dictionary = _apply_creature_effect("rat_base", bait_id)
		rat_ev["headline"] = "🧀 묵은 치즈! " + str(rat_ev["headline"])
		events.append(_finish_event(rat_ev, "bonus", "acc_cheese", -1, was_new_rat))

	# === ✨ 희귀 폭발 스텝 (ADR-013): 이번 투척에서 늘어난 해당 종 추가분 ×3 ===
	# 희귀 1회당 +200%를 합연산 (2마리면 +400%). 누적 군단 전체가 아니라 '이번 투척 증가분'에만 적용.
	for sp in ["pigeon", "sparrow", "seagull"]:
		var boosts: int = int(_throw_boosts.get(sp, 0))
		if boosts <= 0:
			continue
		var gain: float = maxf(0.0, get_species_count(sp) - float(species_before[sp]))
		var extra: float = floor(gain * 2.0 * float(boosts))
		if extra <= 0.0:
			continue
		var base_id: String = sp + "_base"
		add_creature(base_id, extra)
		var src: String = str(_throw_boost_src.get(sp, base_id))
		var src_def: Dictionary = IncData.get_creature(src)
		events.append(_finish_event({
			"creature_id": src,
			"headline": "%s 이번 투척 %s ×%d 폭발!! +%s마리!" % [str(src_def["icon"]), _species_name(sp), 1 + 2 * boosts, IncData.fmt_num(extra)],
			"added": extra, "money": 0, "bait_found": "", "is_double": true,
		}, "creature", src, -1, false))
	_throw_boosts.clear()
	_throw_boost_src.clear()
	park_gain_today += maxf(0.0, get_total_army() - army_before)

	bait_throw_resolved.emit(bait_def, events)

	# ADR-008: 마지막 먹이면 바로 마켓으로 넘기지 않고 연출 종료 회신(또는 4.0s 페일세이프)을 기다림
	if get_remaining_baits_count() == 0:
		day_finish_pending = true
		day_auto_finish_ready.emit()
		_arm_failsafe(day_finish_failsafe_sec, notify_throw_sequence_finished)

	save_game()
	state_changed.emit()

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

## JUICE: 마지막 생물 식사·연쇄 리본 연출이 끝나면 호출 → 📱 마켓 전환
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

	# 2) 일반(0) / 변종(1) / 희귀 2배 눈덩이(2) 등급 판정!
	# 초반 1~2차는 기본·변종 중심, 3차 이후 + 3칸 대형 먹이 + 모자 장비 + 영구 메타로 희귀 확률 상승!
	var rare_p: float = 0.02 + float(deadline_idx) * 0.020 + float(get_meta_lv("meta_rare")) * 0.03
	var uncommon_p: float = 0.16 + float(deadline_idx) * 0.03
	if size == 2:
		uncommon_p += 0.12
		rare_p += 0.04
	elif size == 3:
		uncommon_p += 0.22
		rare_p += 0.14
	if base_species == "pigeon" and has_equip("hat_baker"):
		rare_p += 0.08
	elif base_species == "sparrow" and has_equip("hat_chick"):
		rare_p += 0.08
	elif base_species == "seagull" and has_equip("hat_captain"):
		rare_p += 0.08
	elif base_species == "cat" and has_equip("hat_catband"):
		rare_p += 0.09

	rare_p = clampf(rare_p, 0.02, RARE_P_MAX)
	uncommon_p = clampf(uncommon_p, 0.15, 0.46)

	var roll: float = randf()
	var tier: int = 0
	if roll < rare_p:
		tier = 2
	elif roll < rare_p + uncommon_p:
		tier = 1

	return _species_tier_to_id(base_species, tier)

func _species_tier_to_id(base_species: String, tier: int) -> String:
	for c in IncData.CREATURES:
		if str(c["base"]) == base_species and int(c["tier"]) == tier:
			return str(c["id"])
	return "pigeon_base"

## 📢 마포구 입소문 (ADR-013): 현재 차수의 추가분 기본 단위. 돈·시작 단골 비둘기에는 미적용
func get_hype_mult() -> float:
	return float(get_deadline_def().get("hype", 1))

## 변종·희귀 판매용 특수 개체는 등장 1회당 +1마리만, 나머지(입소문으로 불어난 무리)는 기본종 군단으로
func _add_special_and_base(special_id: String, base_id: String, total: float) -> void:
	add_creature(special_id, 1.0)
	add_creature(base_id, maxf(0.0, total - 1.0))

func _apply_creature_effect(cid: String, bait_id: String) -> Dictionary:
	var cdef: Dictionary = IncData.get_creature(cid)
	var base: String = str(cdef["base"])
	var tier: int = int(cdef["tier"])
	var icon: String = str(cdef["icon"])
	var cname: String = str(cdef["name"])
	var hype: float = get_hype_mult()

	var added: float = 0.0
	var earned: int = 0
	var bait_found: String = ""
	var headline: String = ""

	match base:
		"pigeon":
			var call_bonus: float = (1.0 if bait_id == "bread_salt" else 0.0) + (1.0 if has_equip("hat_baker") else 0.0)
			if tier == 0:
				added = (1.0 + 1.0 + call_bonus) * hype
				add_creature("pigeon_base", added)
				headline = "%s 비둘기 +%s (친구 호출!)" % [icon, IncData.fmt_num(added)]
			elif tier == 1:
				added = (2.0 + 2.0 + call_bonus) * hype
				_add_special_and_base("pigeon_chicken", "pigeon_base", added)
				headline = "%s 닭둘기! +%s마리 합류!" % [icon, IncData.fmt_num(added)]
			else:
				# 🤖 메카비둘기: 기본 +4×입소문, 이번 투척 비둘기 추가분 ×3은 투척 끝에 별도 폭발 스텝으로 정산
				added = 4.0 * hype
				_add_special_and_base("pigeon_mecha", "pigeon_base", added)
				_throw_boosts["pigeon"] = int(_throw_boosts.get("pigeon", 0)) + 1
				_throw_boost_src["pigeon"] = cid
				headline = "🤖 메카비둘기 전파 수신! +%s (곧 이번 투척 비둘기 ×3!)" % IncData.fmt_num(added)

		"sparrow":
			var extra_sp: float = 1.0 if has_equip("hat_chick") else 0.0
			if tier == 0:
				added = (2.0 + extra_sp) * hype
				add_creature("sparrow_base", added)
				headline = "%s 참새 +%s마리 함께 도착!" % [icon, IncData.fmt_num(added)]
			elif tier == 1:
				added = (4.0 + extra_sp) * hype
				_add_special_and_base("sparrow_chubby", "sparrow_base", added)
				headline = "%s 통통 아기참새 +%s마리 우르르!" % [icon, IncData.fmt_num(added)]
			else:
				added = 5.0 * hype
				_add_special_and_base("sparrow_king", "sparrow_base", added)
				_throw_boosts["sparrow"] = int(_throw_boosts.get("sparrow", 0)) + 1
				_throw_boost_src["sparrow"] = cid
				headline = "👑 참새 대장떼 등장! +%s (곧 이번 투척 참새 ×3!)" % IncData.fmt_num(added)

		"crow":
			add_creature(cid, 1.0)
			added = 1.0
			var base_coin: int = 1800 if tier == 0 else (4800 if tier == 1 else 15000)
			if bait_id == "snack_chips":
				base_coin *= 2
			if has_equip("hat_shades"):
				base_coin += 1200
			var gold_mult: float = 1.0 + float(get_meta_lv("meta_gold")) * 0.20
			earned = int(round(float(base_coin) * gold_mult))
			money += earned
			headline = "%s %s! +%s 물어옴!" % [icon, cname, IncData.fmt_won(earned)]

		"seagull":
			add_creature(cid, 1.0)
			added = 1.0
			if tier == 2:
				# ✈️ 편대 갈매기: 기본 +4×입소문 + 이번 투척 갈매기 ×3 (+35% 확률 1회 추가 연쇄 +200%)
				var base_g: float = 4.0 * hype
				add_creature("seagull_base", base_g)
				added += base_g
				var boosts: int = 1
				var chain_p: float = 0.35 + (0.08 if has_equip("hat_captain") else 0.0)
				var chained: bool = randf() < chain_p
				if chained:
					boosts += 1
				_throw_boosts["seagull"] = int(_throw_boosts.get("seagull", 0)) + boosts
				_throw_boost_src["seagull"] = cid
				headline = "✈️ 편대 갈매기%s! +%s (곧 이번 투척 갈매기 ×%d!)" % [" 2연쇄" if chained else "", IncData.fmt_num(added), 1 + 2 * boosts]
			else:
				var proc_p: float = 0.28 if tier == 0 else 0.50
				if bait_id == "snack_popcorn":
					proc_p += 0.22
				if has_equip("hat_captain"):
					proc_p += 0.14
				if randf() < proc_p:
					var bonus_g: float = ((2.0 if tier == 0 else 4.0) + (1.0 if has_equip("hat_captain") else 0.0)) * hype
					add_creature("seagull_base", bonus_g)
					added += bonus_g
					headline = "%s 갈매기 로또! +%s마리 추가 호출!" % [icon, IncData.fmt_num(added)]
				else:
					headline = "%s %s +1마리 합류" % [icon, cname]

		"rat":
			add_creature(cid, 1.0)
			added = 1.0
			var target_size: int = 1 if tier == 0 else (2 if tier == 1 else 3)
			if bait_id == "feed_cheese" and target_size < 3:
				target_size += 1
			var chosen_a: String = _pick_random_bait_of_size(target_size)
			if has_equip("bag_carrot"):
				var chosen_b: String = _pick_random_bait_of_size(target_size)
				pending_parcels.append({
					"kind": "rat_choice", "id": chosen_a, "choices": [chosen_a, chosen_b],
					"source": "🐭 쥐 먹이 보따리 (2택1!)", "label": "쥐가 물어온 먹이 2종 중 택1!",
				})
				bait_found = chosen_a
				headline = "%s %s! 먹이 보따리(2택1) 물어옴!" % [icon, cname]
			else:
				var bdef: Dictionary = IncData.get_bait(chosen_a)
				pending_parcels.append({
					"kind": "bait", "id": chosen_a,
					"source": "🐭 쥐 먹이 보따리",
					"label": "%s %s (%d칸)" % [str(bdef["icon"]), str(bdef["name"]), int(bdef["size"])],
				})
				bait_found = chosen_a
				headline = "%s %s! %s %s 물어옴!" % [icon, cname, str(bdef["icon"]), str(bdef["name"])]

		"cat":
			add_creature(cid, 1.0)
			added = 1.0
			pending_cat_gifts.append({"tier": tier, "name": cname, "icon": icon})
			var tag: String = "어제 증가분 대보은" if tier == 2 else ("대량 보은" if tier == 1 else "비둘기 보은")
			headline = "%s %s! 내일 아침 %s 예약!" % [icon, cname, tag]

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
## 📱 페이즈 2: 스마트폰 중고마켓 (누적 동물 판매 & 택배 주문!)
## ============================================================================
func _enter_phone_market() -> void:
	phase = Phase.PHONE_MARKET
	market_rerolls_today = 0
	_roll_market_stock()
	phase_changed.emit(phase)
	save_game()
	state_changed.emit()

func _roll_market_stock() -> void:
	market_equips.clear()
	market_baits.clear()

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
	var special_pool: Array[String] = ["bread_salt", "bread_baguette", "snack_chips", "snack_popcorn", "feed_cheese", "feed_tuna"]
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
	var cost: int = get_market_reroll_cost()
	if money < cost:
		return false
	money -= cost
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
	base_p *= (1.0 + float(get_meta_lv("meta_gold")) * 0.20)
	return int(round(base_p))

func sell_creature_on_market(cid: String, count_to_sell: float) -> bool:
	var cur: float = float(army_counts.get(cid, 0.0))
	var sell_n: float = minf(cur, floor(count_to_sell))
	if sell_n < 1.0:
		return false
	army_counts[cid] = cur - sell_n
	var unit_p: int = get_creature_sell_unit_price(cid)
	var gain: int = int(minf(999999.0, sell_n * float(unit_p)))
	money += gain
	# ADR-013: 변종 1마리당 해당 종 기본 군단 5%, 희귀 1마리당 15% 동반 이탈 (마리마다 floor로 순차 적용)
	var departed: float = 0.0
	var cdef: Dictionary = IncData.get_creature(cid)
	var rate: float = SELL_DEPART_RATE[clampi(int(cdef["tier"]), 0, 2)]
	if rate > 0.0:
		var base_id: String = str(cdef["base"]) + "_base"
		var base_n: float = float(army_counts.get(base_id, 0.0))
		for _i in range(int(minf(sell_n, 100000.0))):
			var leave: float = floor(base_n * rate)
			if leave <= 0.0:
				break
			base_n -= leave
			departed += leave
		army_counts[base_id] = base_n
	last_sale = {"creature_id": cid, "sold": sell_n, "money": gain, "departed": departed}
	_sfx("play_absorb", [3])
	save_game()
	state_changed.emit()
	return true

## 판매 시 함께 떠날 기본 군단 수 미리보기 (UI 표시용)
func preview_sell_departure(cid: String, count_to_sell: float) -> float:
	var cdef: Dictionary = IncData.get_creature(cid)
	var rate: float = SELL_DEPART_RATE[clampi(int(cdef["tier"]), 0, 2)]
	if rate <= 0.0:
		return 0.0
	var base_n: float = float(army_counts.get(str(cdef["base"]) + "_base", 0.0))
	var departed: float = 0.0
	for _i in range(int(minf(floor(count_to_sell), 100000.0))):
		var leave: float = floor(base_n * rate)
		if leave <= 0.0:
			break
		base_n -= leave
		departed += leave
	return departed

func order_market_equip(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= market_equips.size():
		return false
	var eid: String = market_equips[slot_idx]
	if eid == "":
		return false
	var edef: Dictionary = IncData.get_equip(eid)
	var price: int = int(edef["price"])
	if money < price:
		return false
	money -= price
	market_equips[slot_idx] = ""
	pending_parcels.append({
		"kind": "equip", "id": eid, "source": "📦 중고마켓 택배",
		"label": "%s %s (%s)" % [str(edef["icon"]), str(edef["name"]), str(IncData.SLOT_NAMES[str(edef["slot"])])],
	})
	_sfx("play_jackpot")
	save_game()
	state_changed.emit()
	return true

func order_market_bait(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= market_baits.size():
		return false
	var bid: String = market_baits[slot_idx]
	if bid == "":
		return false
	var bdef: Dictionary = IncData.get_bait(bid)
	var price: int = int(bdef["price"])
	if money < price:
		return false
	money -= price
	market_baits[slot_idx] = ""
	pending_parcels.append({
		"kind": "bait", "id": bid, "source": "📦 중고마켓 택배",
		"label": "%s %s (%d칸)" % [str(bdef["icon"]), str(bdef["name"]), int(bdef["size"])],
	})
	_sfx("play_bread_pop")
	save_game()
	state_changed.emit()
	return true

func finish_phone_market() -> void:
	# 3일차 마감날에는 집에 안 가고 바로 마포구청 시위 돌입!!
	if day_in_cycle >= 3:
		_start_protest_showdown()
	else:
		_enter_home_prep()

## ============================================================================
## 🏛️ 마감날(3일차) 마포구청 시위 & 경찰 신고 3경고 시스템!
## ============================================================================
func _start_protest_showdown() -> void:
	phase = Phase.PROTEST
	var ddef: Dictionary = get_deadline_def()
	var target: float = float(ddef["target"])
	var army: float = get_total_army()
	var success: bool = army >= target

	if success:
		var reward: int = int(ddef["reward"])
		money += reward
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
		# 경고 훈방! 해당 차수 1일차부터 재도전하기 위해 자취방으로 복귀!
		day_in_cycle = 1
		_enter_home_prep()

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
				msg = "🧺 할머니 장바구니 획득! 먹이 가방 영구 +1칸! (현재 %d칸)" % get_bag_capacity()
			else:
				pending_parcels.append({"kind": "bait", "id": "bread_salt", "source": "🧺 할머니 나눔", "label": "🥐 소금빵 (2칸)"})
				pending_parcels.append({"kind": "bait", "id": "bread_salt", "source": "🧺 할머니 나눔", "label": "🥐 소금빵 (2칸)"})
				msg = "🥐 소금빵 2개를 챙겨 집으로 돌아왔다!"
		"rider_bag":
			if opt_a and money >= 2500:
				money -= 2500
				event_bag_bonus += 1
				msg = "🛵 보온백 구매! 먹이 가방 영구 +1칸! (현재 %d칸)" % get_bag_capacity()
			else:
				var pool: Array[String] = []
				for e in IncData.EQUIPMENTS:
					if not has_equip(str(e["id"])):
						pool.append(str(e["id"]))
				var pick: String = pool[randi() % pool.size()] if not pool.is_empty() else "hat_baker"
				var edef: Dictionary = IncData.get_equip(pick)
				pending_parcels.append({"kind": "equip", "id": pick, "source": "📦 길가 무료 택배", "label": "%s %s" % [str(edef["icon"]), str(edef["name"])]})
				msg = "📦 공짜 중고 장비 택배 1개를 주워 집으로 가져왔다!"
		"cat_meeting":
			if opt_a:
				pending_cat_gifts.append({"tier": 2, "name": "동네 대장 삼색냥", "icon": "🦁"})
				msg = "🦁 삼색냥이 고개를 끄덕였다! 내일 아침 2배 대보은 확정!!"
			else:
				money += 3500
				msg = "💰 골목길에서 ₩3,500을 주웠다!"
	_sfx("play_jackpot")
	current_event = {}
	_enter_home_prep()
	return msg

## ============================================================================
## 🏠 페이즈 3: 자취방 복귀 — 📦 택배 언박싱 & 🎒 장비 정비 & 🍽️ 내일 가방 싸기
## ============================================================================
func _enter_home_prep() -> void:
	phase = Phase.HOME_PREP
	home_input_locked = false
	# 전날 공원에서 다 뿌린 가방은 비우고 내일 가방을 새로 싼다!
	bag_baits.clear()
	thrown_mask.clear()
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
	# 만약 코스트코 장바구니를 장착했으면 가방 안의 1칸 먹이는 창고로 되돌림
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

## ADR-011: 공짜 먹이는 가방·창고가 완전히 비었을 때만 (소프트락 방지 비상 식빵 3개)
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

## 🔄 어제 그대로: 창고에 있는 먹이로만 어제 조합을 재현 (무료 생성 없음) → 남은 칸은 자동 채우기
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

## ⚡ 빈 칸 자동 채우기: 창고 먹이를 큰 것(3→2→1칸)부터 적재. 가방·창고 모두 비었으면 비상 식빵.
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
## 🚪 302호 복도 택배 단일 API & 입실 연출 입력 잠금 (ADR-009)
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
	# 가방·창고가 완전히 비었으면 비상 식빵 3개 지급 (소프트락 방지 · ADR-011)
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

	# 🐱 어제 먹인 고양이들의 아침 보은 & 보온 도시락 가방 정산!
	_resolve_morning_gifts()
	save_game()
	state_changed.emit()

func _resolve_morning_gifts() -> void:
	if pending_cat_gifts.is_empty() and pending_lunchbox_bonus <= 0:
		return
	var lines: Array[String] = []
	var total_added: float = 0.0
	var cat_extra: float = 3.0 if has_equip("hat_catband") else 0.0
	var bell_on: bool = has_equip("acc_bell")
	var calico_double_used: bool = false
	var hype: float = get_hype_mult()

	for g in pending_cat_gifts:
		var tier: int = int(g["tier"])
		# ADR-010: 삼색냥 대보은은 하루 최대 1회. 초과분은 치즈태비 수준(+8×입소문)으로 정산
		var capped_calico: bool = (tier == 2 and calico_double_used)
		if capped_calico:
			tier = 1
		var icon: String = str(g["icon"])
		var gname: String = str(g["name"])
		var mult: float = 2.0 if (bell_on and randf() < 0.35) else 1.0
		var bell_tag: String = " 🔔방울 2배!!" if mult > 1.5 else ""
		if tier == 2:
			# 🦁 삼색냥 (ADR-013): 어제 공원 증가분을 한 번 더(+100%), 최소 +12×입소문.
			# 방울 목걸이 35% 발동 시 +200%. 누적 군단 전체가 아니라 '어제 증가분' 기준.
			calico_double_used = true
			var add_n: float = floor(maxf(yesterday_gain, 12.0 * hype) * mult)
			add_creature("pigeon_base", add_n)
			total_added += add_n
			lines.append("%s %s 대보은!! 어제만큼 한 번 더! 비둘기 +%s마리%s" % [icon, gname, IncData.fmt_num(add_n), bell_tag])
		else:
			var base_n: float = ((3.0 if tier == 0 else 8.0) + cat_extra) * hype
			var add_n: float = base_n * mult
			add_creature("pigeon_base", add_n)
			total_added += add_n
			var cap_tag: String = " (오늘 대보은은 이미 받음)" if capped_calico else ""
			lines.append("%s %s 보은! 비둘기 +%s마리%s%s" % [icon, gname, IncData.fmt_num(add_n), bell_tag, cap_tag])

	if pending_lunchbox_bonus > 0:
		add_creature("pigeon_base", float(pending_lunchbox_bonus))
		total_added += float(pending_lunchbox_bonus)
		lines.append("🧊 보온 도시락 잔향! 비둘기 +%d마리 추가!" % pending_lunchbox_bonus)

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
## 💾 세이브 / 로드 (JSON)
## ============================================================================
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
		"thrown_mask": thrown_mask,
		"pantry_baits": pantry_baits,
		"equipped": equipped,
		"market_equips": market_equips,
		"market_baits": market_baits,
		"market_rerolls_today": market_rerolls_today,
		"pending_parcels": pending_parcels,
		"unboxed_equips": unboxed_equips,
		"active_rat_choice": active_rat_choice,
		"pending_cat_gifts": pending_cat_gifts,
		"pending_lunchbox_bonus": pending_lunchbox_bonus,
		"last_protest_result": last_protest_result,
		"park_gain_today": park_gain_today,
		"yesterday_gain": yesterday_gain,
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
	discovered = d.get("discovered", {})
	stamps = int(d.get("stamps", 0))
	meta_levels = d.get("meta_levels", {})
	total_runs = int(d.get("total_runs", 0))
	best_army_ever = float(d.get("best_army_ever", 0.0))
	has_saved_run = (int(d.get("phase", Phase.PARK_DAY)) != Phase.GAME_OVER)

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
	money = int(d.get("money", 1500))
	_init_empty_army()
	var saved_army: Dictionary = d.get("army_counts", {})
	for k in saved_army.keys():
		army_counts[str(k)] = float(saved_army[k])
	discovered = d.get("discovered", {})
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
	thrown_mask.clear()
	for m in d.get("thrown_mask", []):
		thrown_mask.append(bool(m))
	while thrown_mask.size() < bag_baits.size():
		thrown_mask.append(false)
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
	stamps = int(d.get("stamps", 0))
	meta_levels = d.get("meta_levels", {})
	run_earned_stamps = int(d.get("run_earned_stamps", 0))
	total_runs = int(d.get("total_runs", 1))
	best_army_ever = float(d.get("best_army_ever", 0.0))
	_ensure_valid_selected_idx()
	throw_in_flight = false
	_pending_throw_ctx = {}
	day_finish_pending = false
	# ADR-009: HOME_PREP 로드 시 입력 잠금 해제 (연출 상태는 저장하지 않으므로 항상 302호 복도에서 재시작)
	home_input_locked = false
	if phase == Phase.PHONE_MARKET and market_equips.is_empty():
		_roll_market_stock()
	# 시위 결과 화면에서 저장된 경우: 결과(성금·경고)는 이미 반영됐으므로 다음 단계로 진행만 한다.
	# (예전엔 HOME_PREP로 떨어져 같은 차수 시위를 다시 치르며 성금이 중복 지급됐음)
	if saved_phase == Phase.PROTEST and not last_protest_result.is_empty():
		phase = Phase.PROTEST
		continue_after_protest()
		if phase == Phase.EVENT:
			# 이벤트 내용은 다시 뽑지 않고 건너뛰어 바로 집으로
			current_event = {}
			_enter_home_prep()
	# 공원에서 먹이를 다 던진 직후 저장된 경우: 마켓 전환 대기 상태로 복원 (페일세이프 포함)
	if phase == Phase.PARK_DAY and not bag_baits.is_empty() and get_remaining_baits_count() == 0:
		day_finish_pending = true
		_arm_failsafe(day_finish_failsafe_sec, notify_throw_sequence_finished)
	return true
