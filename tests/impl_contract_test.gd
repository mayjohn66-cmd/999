extends SceneTree

## [IMPL] 시그널 계약 & 규칙 회귀 테스트 (ADR-008 ~ ADR-011)
## 실행: HOME=$(mktemp -d) godot --headless --path . -s res://tests/impl_contract_test.gd
## 결과: 마지막 줄 IMPL_CONTRACT_OK 또는 IMPL_CONTRACT_FAIL (실패 항목은 FAIL: 로 출력)

var _fails: int = 0
var _checks: int = 0
var GS: Node

func _check(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FAIL: ", label)

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func _fresh_park_day(bag: Array) -> void:
	GS._setup_fresh_run(true)
	GS.title_active = false
	GS.intro_throw_pending = false
	GS.bag_baits.clear()
	for b in bag:
		GS.bag_baits.append(str(b))
	GS._reset_day_throw_flags()
	GS.phase = GS.Phase.PARK_DAY

func _run() -> void:
	await _frames(2)
	GS = root.get_node("GameState")
	seed(12345)
	await _test_throw_contract()
	await _test_day_finish()
	_test_home_parcels()
	_test_bag_rules()
	_test_calico_cap()
	_test_save_load()
	_test_protest_reload()
	_test_adr013()
	print("checks=%d fails=%d" % [_checks, _fails])
	print("IMPL_CONTRACT_OK" if _fails == 0 else "IMPL_CONTRACT_FAIL")
	quit(0 if _fails == 0 else 1)

# --- ADR-008: 투척 시작 / 1회 정산 / 페일세이프 / events 스키마 ---
func _test_throw_contract() -> void:
	_fresh_park_day(["bread_white", "bread_baguette", "snack_shrimp"])
	var started: Array = []
	var resolved: Array = []
	var on_start := func(ctx): started.append(ctx)
	var on_res := func(_d, evs): resolved.append(evs)
	GS.bait_throw_started.connect(on_start)
	GS.bait_throw_resolved.connect(on_res)

	var ctx: Dictionary = GS.begin_park_throw()
	_check(started.size() == 1, "bait_throw_started 1회 발신")
	_check(ctx.has("throw_id") and ctx.has("pieces") and ctx.has("is_last"), "ctx에 throw_id/pieces/is_last 포함")
	GS.resolve_park_throw(ctx)
	GS.resolve_park_throw(ctx)
	await _frames(2)  # 헤드리스 페일세이프(0s)도 지나가게
	_check(resolved.size() == 1, "같은 투척은 연출 호출 + 페일세이프가 겹쳐도 1회만 정산 (got %d)" % resolved.size())

	# 연출이 resolve를 안 불러도 페일세이프가 정산
	GS.begin_park_throw()
	await _frames(2)
	_check(resolved.size() == 2, "resolve 미호출 시 페일세이프 정산")
	_check(not GS.throw_in_flight, "페일세이프 후 throw_in_flight 해제")

	var keys: Array = ["creature_id", "headline", "added", "money", "bait_found", "is_double",
		"kind", "source_id", "tier", "piece_idx", "army_after", "is_new_discovery"]
	var ok_schema: bool = true
	for evs in resolved:
		for ev in evs:
			for k in keys:
				if not (ev as Dictionary).has(k):
					ok_schema = false
	_check(ok_schema, "events 확장 스키마 키 전부 존재")
	var last_evs: Array = resolved[resolved.size() - 1]
	var piece_ok: bool = true
	for i in range(last_evs.size()):
		var ev: Dictionary = last_evs[i]
		if str(ev["kind"]) == "creature" and int(ev["piece_idx"]) != i:
			piece_ok = false
	_check(piece_ok, "creature 이벤트 piece_idx = 조각 순번")
	_check(is_equal_approx(float(last_evs[last_evs.size() - 1]["army_after"]), GS.get_total_army()), "마지막 이벤트 army_after = 현재 군단")

	GS.bait_throw_started.disconnect(on_start)
	GS.bait_throw_resolved.disconnect(on_res)

# --- ADR-008: 마지막 먹이 → day_auto_finish_ready → 회신/페일세이프로 마켓 ---
func _test_day_finish() -> void:
	_fresh_park_day(["bread_white"])
	var ready_cnt: Array = [0]
	var on_ready := func(): ready_cnt[0] += 1
	GS.day_auto_finish_ready.connect(on_ready)
	GS.day_finish_failsafe_sec = 99.0  # 회신 경로 검증용으로 페일세이프를 멀리
	var ctx: Dictionary = GS.begin_park_throw()
	GS.resolve_park_throw(ctx)
	_check(ready_cnt[0] == 1, "마지막 먹이 정산 시 day_auto_finish_ready 발신")
	_check(GS.phase == GS.Phase.PARK_DAY, "회신 전에는 공원 유지 (연출 안 끊김)")
	GS.notify_throw_sequence_finished()
	_check(GS.phase == GS.Phase.PHONE_MARKET, "notify_throw_sequence_finished → 마켓 전환")

	_fresh_park_day(["bread_white"])
	GS.day_finish_failsafe_sec = 0.0
	ctx = GS.begin_park_throw()
	GS.resolve_park_throw(ctx)
	await _frames(2)
	_check(GS.phase == GS.Phase.PHONE_MARKET, "회신 없으면 페일세이프로 마켓 전환")
	GS.day_auto_finish_ready.disconnect(on_ready)

# --- ADR-009: 택배 단일 API & 입력 잠금 ---
func _test_home_parcels() -> void:
	GS._setup_fresh_run(true)
	GS.phase = GS.Phase.HOME_PREP
	GS.bag_baits.clear()
	GS.active_rat_choice.clear()
	GS.active_rat_choice.append("bread_salt")
	GS.active_rat_choice.append("snack_chips")
	_check(GS.get_home_parcel_count() == 1 and GS.has_home_parcels(), "쥐 2택1만 남아도 택배 있음으로 판정")
	var got: Array = []
	var on_entry := func(hp): got.append(hp)
	GS.home_entry_started.connect(on_entry)
	var hp: bool = GS.begin_home_entry()
	_check(hp and got.size() == 1 and bool(got[0]), "begin_home_entry → home_entry_started(true)")
	_check(not GS.can_sleep_and_go_park(), "입실 연출 중엔 잠들기 불가")
	GS.set_home_input_locked(false)
	GS.active_rat_choice.clear()
	_check(GS.get_home_parcel_count() == 0, "택배 0개")
	GS.home_entry_started.disconnect(on_entry)

# --- ADR-011: 가방 10칸 상한 / 코스트코 / 비상 식빵 / 가방 시그널 ---
func _test_bag_rules() -> void:
	GS._setup_fresh_run(true)
	GS.phase = GS.Phase.HOME_PREP
	GS.bag_baits.clear()
	GS.pantry_baits.clear()
	GS.event_bag_bonus = 5
	GS.equipped["bag"] = "bag_costco"
	_check(GS.get_bag_capacity() == GS.BAG_CAPACITY_MAX, "가방 용량 최대 10칸 상한 (got %d)" % GS.get_bag_capacity())

	# 코스트코: 창고·가방에 2~3칸 먹이가 없으면 1칸 금지 해제
	GS.pantry_baits.append("bread_white")
	_check(not GS.is_size1_banned(), "코스트코 + 큰 먹이 0개 → 1칸 금지 해제")
	GS.pantry_baits.append("bread_salt")
	_check(GS.is_size1_banned(), "코스트코 + 큰 먹이 있음 → 1칸 금지")

	var rejected: Array = []
	var added: Array = []
	var removed: Array = []
	var on_rej := func(b, r): rejected.append([b, r])
	var on_add := func(b, s, z): added.append([b, s, z])
	var on_rem := func(b, s, z): removed.append([b, s, z])
	GS.bag_pack_rejected.connect(on_rej)
	GS.bag_item_added.connect(on_add)
	GS.bag_item_removed.connect(on_rem)
	_check(not GS.pack_pantry_bait(0), "금지 상태에서 1칸 적재 실패")
	_check(rejected.size() == 1 and str(rejected[0][1]) == "size1_banned", "rejected reason = size1_banned")
	_check(GS.pack_pantry_bait(1), "소금빵(2칸) 적재 성공")
	_check(added.size() == 1 and int(added[0][1]) == 0 and int(added[0][2]) == 2, "bag_item_added(slot_start=0, size=2)")

	GS.equipped["bag"] = ""
	GS.event_bag_bonus = 0
	GS.pantry_baits.clear()
	GS.bag_baits.clear()
	for b in ["bread_baguette", "bread_salt"]:
		GS.pantry_baits.append(b)
	GS.pack_pantry_bait(0)
	GS.pack_pantry_bait(0)
	GS.pantry_baits.append("snack_popcorn")
	_check(not GS.pack_pantry_bait(0), "5칸 가방 꽉 참 → 실패")
	_check(str(rejected[rejected.size() - 1][1]) == "full", "rejected reason = full")
	GS.unpack_bag_bait(1)
	_check(removed.size() == 1 and int(removed[0][1]) == 3 and int(removed[0][2]) == 2, "bag_item_removed(slot_start=3, size=2)")
	_check(GS.pantry_baits.has("bread_salt"), "꺼낸 먹이는 창고로 복귀")

	# 비상 식빵: 가방·창고 둘 다 비었을 때만
	GS.bag_baits.clear()
	_check(not GS.can_claim_emergency_rations(), "창고에 먹이가 있으면 비상 식빵 불가")
	GS.auto_fill_empty_bag_slots()
	var free_cnt: int = GS.bag_baits.count("bread_white") + GS.bag_baits.count("snack_shrimp") + GS.bag_baits.count("feed_kibble")
	_check(free_cnt == 0, "자동 채우기는 공짜 1칸 먹이를 만들지 않음")
	GS.bag_baits.clear()
	GS.pantry_baits.clear()
	_check(GS.can_claim_emergency_rations(), "가방·창고 모두 비면 비상 식빵 가능")
	_check(GS.can_sleep_and_go_park(), "완전 빈 상태에서도 잠들기 가능 (잠들 때 비상 식빵)")
	GS.claim_emergency_rations()
	_check(GS.bag_baits.size() == GS.EMERGENCY_RATION_COUNT and GS.bag_baits.count("bread_white") == GS.EMERGENCY_RATION_COUNT, "비상 식빵 3개")
	GS.bag_pack_rejected.disconnect(on_rej)
	GS.bag_item_added.disconnect(on_add)
	GS.bag_item_removed.disconnect(on_rem)

# --- ADR-010: 삼색냥 2배 보은 하루 1회 ---
func _test_calico_cap() -> void:
	GS._setup_fresh_run(true)
	GS._init_empty_army()
	GS.add_creature("pigeon_base", 100.0)
	GS.yesterday_gain = 100.0
	for _i in range(3):
		GS.pending_cat_gifts.append({"tier": 2, "name": "동네 대장 삼색냥", "icon": "🦁"})
	GS._resolve_morning_gifts()
	# ADR-013: 대보은 1회(어제 증가분 100 → +100) + 나머지 2마리는 +8씩 = 216
	_check(is_equal_approx(GS.get_total_army(), 216.0), "삼색냥 3마리 → 어제 증가분 대보은 1회 + 8×2 (got %s)" % GS.get_total_army())
	var rep: Dictionary = GS.consume_morning_report()
	_check(is_equal_approx(float(rep.get("total_added", 0.0)), 116.0), "consume_morning_report total_added")
	_check(GS.consume_morning_report().is_empty(), "morning report는 1회만 꺼내짐")

# --- 세이브: 쥐 2택1 보존 & 로드 시 잠금 해제 ---
func _test_save_load() -> void:
	GS._setup_fresh_run(true)
	GS.phase = GS.Phase.HOME_PREP
	GS.active_rat_choice.clear()
	GS.active_rat_choice.append("feed_cheese")
	GS.active_rat_choice.append("bread_salt")
	GS.home_input_locked = true
	GS.save_game()
	GS.active_rat_choice.clear()
	_check(GS.load_game(), "load_game 성공")
	_check(GS.active_rat_choice.size() == 2, "쥐 2택1 보따리 세이브/로드 보존")
	_check(not GS.home_input_locked, "로드 시 입실 입력 잠금 해제")

# --- 시위 결과 화면에서 저장 → 로드: 같은 차수 재시위·성금 중복 지급 없음 ---
func _test_protest_reload() -> void:
	GS._setup_fresh_run(true)
	GS._init_empty_army()
	GS.add_creature("pigeon_base", 50.0)
	GS.day_in_cycle = 3
	GS.phase = GS.Phase.PHONE_MARKET
	GS.finish_phone_market()   # 1차(30) 돌파 → PROTEST 상태로 저장됨
	_check(GS.phase == GS.Phase.PROTEST, "3일차 마켓 종료 → 시위")
	var money_after: int = GS.money
	_check(GS.load_game(), "시위 화면 세이브 로드")
	_check(GS.deadline_idx == 1, "로드 후 다음 차수로 진행 (got %d)" % GS.deadline_idx)
	_check(GS.money == money_after, "성금 중복 지급 없음")
	_check(GS.phase == GS.Phase.HOME_PREP, "로드 후 집(복도)에서 재개")
	GS.bag_baits.clear()
	GS.pantry_baits.clear()
	GS.sleep_and_start_next_day()
	_check(GS.day_in_cycle == 1, "시위 후 첫날은 Day 1 (got %d)" % GS.day_in_cycle)

# --- ADR-013: 입소문 / 희귀 ×3 (이번 투척 추가분) / 판매 이탈 / 단골 비둘기 ---
func _test_adr013() -> void:
	GS._setup_fresh_run(true)
	GS._init_empty_army()
	GS.deadline_idx = 2   # 3차: 입소문 ×20
	_check(is_equal_approx(GS.get_hype_mult(), 20.0), "3차 입소문 ×20")
	var ev: Dictionary = GS._apply_creature_effect("pigeon_base", "bread_white")
	_check(is_equal_approx(float(ev["added"]), 40.0), "일반 비둘기 (1+1)×20 = 40 (got %s)" % ev["added"])
	GS._init_empty_army()
	GS._throw_boosts.clear()
	GS._apply_creature_effect("pigeon_mecha", "bread_white")
	_check(is_equal_approx(float(GS.army_counts["pigeon_mecha"]), 1.0), "메카비둘기 판매용 개체는 등장 1회당 1마리")
	_check(is_equal_approx(GS.get_species_count("pigeon"), 80.0), "메카비둘기 기본 +4×20 = 80 (got %s)" % GS.get_species_count("pigeon"))

	# 투척: 일반 비둘기 + 메카비둘기 + 일반 비둘기 (바게트 3조각) → 이번 투척 비둘기 추가분 ×3
	_fresh_park_day(["bread_baguette", "bread_white"])
	GS._init_empty_army()
	GS.add_creature("pigeon_base", 10000.0)   # 기존 군단은 폭발 대상이 아님 (누적 ×2 폐지)
	GS.deadline_idx = 0
	GS.debug_force_creatures.assign(["pigeon_base", "pigeon_mecha", "pigeon_base"])
	var got: Array = []
	var on_res := func(_d, evs): got.append(evs)
	GS.bait_throw_resolved.connect(on_res)
	var ctx: Dictionary = GS.begin_park_throw()
	GS.resolve_park_throw(ctx)
	GS.bait_throw_resolved.disconnect(on_res)
	# 추가분: 2 + 4 + 2 = 8 → 폭발 +16 → 이번 투척 총 24, 군단 10,024
	_check(is_equal_approx(GS.get_total_army(), 10024.0), "희귀 ×3은 이번 투척 추가분에만 (기대 10,024, got %s)" % GS.get_total_army())
	var evs: Array = got[0]
	var last: Dictionary = evs[evs.size() - 1]
	_check(bool(last["is_double"]) and is_equal_approx(float(last["added"]), 16.0), "폭발 스텝은 마지막 · is_double=true · +16")
	_check(is_equal_approx(GS.park_gain_today, 24.0), "오늘 공원 증가분 24 (got %s)" % GS.park_gain_today)

	# 희귀 2마리 → +400% 합연산 (곱연산 아님)
	_fresh_park_day(["bread_baguette", "bread_white"])
	GS._init_empty_army()
	GS.debug_force_creatures.assign(["pigeon_mecha", "pigeon_mecha", "pigeon_base"])
	ctx = GS.begin_park_throw()
	GS.resolve_park_throw(ctx)
	# 추가분 4 + 4 + 2 = 10 → 폭발 +40 → 50
	_check(is_equal_approx(GS.get_species_count("pigeon"), 50.0), "희귀 2마리 = +200%%×2 합연산 (기대 50, got %s)" % GS.get_species_count("pigeon"))

	# 판매 이탈
	GS._setup_fresh_run(true)
	GS._init_empty_army()
	GS.add_creature("pigeon_base", 1000.0)
	GS.add_creature("pigeon_mecha", 2.0)
	GS.add_creature("pigeon_chicken", 1.0)
	var m0: int = GS.money
	_check(is_equal_approx(GS.preview_sell_departure("pigeon_mecha", 1.0), 150.0), "희귀 1마리 이탈 미리보기 150")
	GS.sell_creature_on_market("pigeon_mecha", 1.0)
	_check(is_equal_approx(float(GS.army_counts["pigeon_base"]), 850.0), "희귀 판매 → 기본 군단 15%% 이탈 (got %s)" % GS.army_counts["pigeon_base"])
	_check(GS.money - m0 == 3600, "메카비둘기 판매가 ₩3,600 (got %d)" % (GS.money - m0))
	GS.sell_creature_on_market("pigeon_chicken", 1.0)
	_check(is_equal_approx(float(GS.army_counts["pigeon_base"]), 808.0), "변종 판매 → 5%% 이탈 floor (850→808, got %s)" % GS.army_counts["pigeon_base"])
	GS.sell_creature_on_market("pigeon_base", 100.0)
	_check(is_equal_approx(float(GS.army_counts["pigeon_base"]), 708.0), "기본종 판매는 이탈 없음")

	# 단골 비둘기 Lv.3 = 10마리 (입소문 미적용)
	GS.meta_levels = {"meta_start_army": 3}
	GS._setup_fresh_run(true)
	_check(is_equal_approx(GS.get_total_army(), 10.0), "단골 비둘기 Lv.3 = 10마리 (got %s)" % GS.get_total_army())
	GS.meta_levels = {}
