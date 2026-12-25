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
	_test_adr014()
	await _test_market_exit()
	_test_adr016()
	_test_bag_rules()
	_test_calico_cap()
	_test_save_load()
	_test_protest_reload()
	_test_adr013()
	_test_adr017()
	_test_adr018()
	_test_adr019_020()
	_test_adr023_title_guard()
	await _test_adr023_opening()
	_test_settings()
	_test_adr025_home_entry()
	_test_ui_view_models()
	_test_flock_separation()
	_test_adr026_028()
	_test_no_emoji_data()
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

# --- ADR-011: 가방 10칸 상한 / 창고마트 / 비상 식빵 / 가방 시그널 ---
func _test_bag_rules() -> void:
	GS._setup_fresh_run(true)
	GS.phase = GS.Phase.HOME_PREP
	GS.bag_baits.clear()
	GS.pantry_baits.clear()
	GS.event_bag_bonus = 5
	GS.equipped["bag"] = "bag_costco"
	_check(GS.get_bag_capacity() == GS.BAG_CAPACITY_MAX, "가방 용량 최대 10칸 상한 (got %d)" % GS.get_bag_capacity())

	# 창고마트: 창고·가방에 2~3칸 먹이가 없으면 1칸 금지 해제
	GS.pantry_baits.append("bread_white")
	_check(not GS.is_size1_banned(), "창고마트 + 큰 먹이 0개 → 1칸 금지 해제")
	GS.pantry_baits.append("bread_salt")
	_check(GS.is_size1_banned(), "창고마트 + 큰 먹이 있음 → 1칸 금지")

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
	_check(GS.bag_baits.size() == GS.EMERGENCY_RATION_COUNT and GS.bag_baits.count("bread_white") == GS.EMERGENCY_RATION_COUNT, "비상 식빵 1개")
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
		GS.pending_cat_gifts.append({"tier": 3, "name": "동네 대장 삼색냥"})
	GS._resolve_morning_gifts()
	# ADR-014: 대보은 1회(어제 증가분 100 → +100) + 나머지 2마리는 한 등급 아래 너구리 +14씩 = 228
	_check(is_equal_approx(GS.get_total_army(), 228.0), "삼색냥 3마리 → 어제 증가분 대보은 1회 + 14×2 (got %s)" % GS.get_total_army())
	var rep: Dictionary = GS.consume_morning_report()
	_check(is_equal_approx(float(rep.get("total_added", 0.0)), 128.0), "consume_morning_report total_added")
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
	GS.deadline_idx = 2   # 3차: 입소문 ×22
	_check(is_equal_approx(GS.get_hype_mult(), 22.0), "3차 입소문 ×22")
	var ev: Dictionary = GS._apply_creature_effect("pigeon_base", "bread_white")
	_check(is_equal_approx(float(ev["added"]), 44.0), "일반 비둘기 (1+1)×22 = 44 (got %s)" % ev["added"])
	GS._init_empty_army()
	GS._throw_boosts.clear()
	GS._apply_creature_effect("pigeon_mecha", "bread_white")
	_check(is_equal_approx(float(GS.army_counts["pigeon_mecha"]), 1.0), "메카비둘기 판매용 개체는 등장 1회당 1마리")
	_check(is_equal_approx(GS.get_species_count("pigeon"), 88.0), "메카비둘기 기본 +4×22 = 88 (got %s)" % GS.get_species_count("pigeon"))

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
	_check(is_equal_approx(GS.preview_sell_departure("pigeon_mecha", 1.0), 150.0), "영웅 1마리 이탈 미리보기 150")
	GS.sell_creature_on_market("pigeon_mecha", 1.0)
	_check(is_equal_approx(float(GS.army_counts["pigeon_base"]), 850.0), "영웅 판매 → 기본 군단 15%% 이탈 (got %s)" % GS.army_counts["pigeon_base"])
	_check(GS.money - m0 == 2600, "메카비둘기 판매가 ₩2,600 (got %d)" % (GS.money - m0))
	GS.sell_creature_on_market("pigeon_chicken", 1.0)
	_check(is_equal_approx(float(GS.army_counts["pigeon_base"]), 808.0), "변종 판매 → 5%% 이탈 floor (850→808, got %s)" % GS.army_counts["pigeon_base"])
	GS.sell_creature_on_market("pigeon_base", 100.0)
	_check(is_equal_approx(float(GS.army_counts["pigeon_base"]), 708.0), "기본종 판매는 이탈 없음")

	# ADR-031: 예전 세이브의 상한 초과 메타는 새 상한으로 잘림
	GS.meta_levels = {"meta_bag": 3, "meta_police": 2}
	_check(GS.get_meta_lv("meta_bag") == 2 and GS.get_meta_lv("meta_police") == 0 and GS.get_max_police_warnings() == 3, "메타 상한 하향 클램프 · 순경 인맥 폐지 → 경고 3회")
	var st0: int = GS.stamps
	GS._migrate_meta_levels()
	_check(GS.stamps - st0 == 9 + 9 and not GS.meta_levels.has("meta_police") and int(GS.meta_levels["meta_bag"]) == 2, "폐지·초과 메타 도장 환급 (got +%d)" % (GS.stamps - st0))
	GS.stamps = st0
	# 단골 비둘기 Lv.3 = 3마리 (입소문 미적용 · ADR-031)
	GS.meta_levels = {"meta_start_army": 3}
	GS._setup_fresh_run(true)
	_check(is_equal_approx(GS.get_total_army(), 3.0), "단골 비둘기 Lv.3 = 3마리 (got %s)" % GS.get_total_army())
	GS.meta_levels = {}

func _throw_forced(bag: Array, forced: Array, deadline: int = 0) -> Array:
	_fresh_park_day(bag)
	GS._init_empty_army()
	GS.deadline_idx = deadline
	GS.debug_force_creatures.assign(forced)
	var got: Array = []
	var on_res := func(_d, evs): got.append(evs)
	GS.bait_throw_resolved.connect(on_res)
	var ctx: Dictionary = GS.begin_park_throw()
	GS.resolve_park_throw(ctx)
	GS.bait_throw_resolved.disconnect(on_res)
	return got[0] if not got.is_empty() else []

# --- ADR-014: 5등급 30종 · 유일 6대장 · 6~8차 입소문 · 시작 자금 · 등급별 판매 이탈 ---
func _test_adr014() -> void:
	# 데이터
	_check(IncData.CREATURES.size() == 30, "도심 생물 30종 (got %d)" % IncData.CREATURES.size())
	var ids: Dictionary = {}
	var per: Dictionary = {}
	for c in IncData.CREATURES:
		ids[str(c["id"])] = true
		var k: String = "%s_%d" % [str(c["base"]), int(c["tier"])]
		per[k] = int(per.get(k, 0)) + 1
	_check(ids.size() == 30, "생물 ID 중복 없음")
	var grid_ok: bool = true
	for sp in ["pigeon", "sparrow", "crow", "seagull", "rat", "cat"]:
		for tr in range(5):
			if int(per.get("%s_%d" % [sp, tr], 0)) != 1:
				grid_ok = false
	_check(grid_ok, "6계열 × 5등급 각 1종")
	_check(IncData.TIER_NAMES.size() == 5 and IncData.TIER_COLORS.size() == 5, "등급 이름·색 5개")
	_check(int(IncData.DEADLINES[5]["hype"]) == 4000 and int(IncData.DEADLINES[6]["hype"]) == 30000 and int(IncData.DEADLINES[7]["hype"]) == 280000, "6~8차 입소문 ×4,000/×30,000/×280,000")
	GS.meta_levels = {}
	GS._setup_fresh_run(true)
	_check(GS.money == 2000, "시작 자금 ₩2,000 (got %d)" % GS.money)
	_check(GS.get_active_unique_ids().is_empty() and GS.summoned_uniques.is_empty(), "새 런: 유일 없음")

	# 등급 확률 (기본값 · 상한)
	GS.deadline_idx = 0
	_check(is_equal_approx(GS.get_tier_probability(4, "pigeon", 1), 0.0015), "유일 기본 0.15%")
	_check(is_equal_approx(GS.get_tier_probability(3, "pigeon", 1), 0.015), "영웅 기본 1.5%")
	_check(is_equal_approx(GS.get_tier_probability(2, "pigeon", 1), 0.05), "희귀 기본 5%")
	_check(is_equal_approx(GS.get_tier_probability(1, "pigeon", 1), 0.16), "변종 기본 16%")
	_check(is_equal_approx(GS.get_tier_probability(3, "pigeon", 3), 0.115), "영웅 3칸 +10% = 11.5%")
	GS.deadline_idx = 7
	GS.meta_levels = {"meta_rare": 5}
	GS.equipped["hat"] = "hat_baker"
	_check(is_equal_approx(GS.get_tier_probability(4, "pigeon", 3), 0.012), "유일 상한 1.2%")
	_check(is_equal_approx(GS.get_tier_probability(3, "pigeon", 3), 0.20), "영웅 상한 20%")
	_check(is_equal_approx(GS.get_tier_probability(2, "pigeon", 3), 0.28), "희귀 상한 28%")
	_check(is_equal_approx(GS.get_tier_probability(1, "pigeon", 3), 0.38), "변종 상한 38%")
	_check(GS.get_tier_probability(4, "crow", 3) < GS.get_tier_probability(4, "pigeon", 3) + 0.0001, "모자 보너스는 계열 전용")
	# 중복 소환 금지: 이미 소환한 계열 유일은 영웅으로 치환
	GS.summoned_uniques = {"pigeon": "pigeon_emperor", "sparrow": "sparrow_owl"}
	var dup: int = 0
	var t3: int = 0
	var bait3: Dictionary = IncData.get_bait("bread_baguette")
	for _i in range(4000):
		var cid: String = GS._roll_creature_for_bait(bait3)
		var tr: int = int(IncData.get_creature(cid)["tier"])
		if tr == 4:
			dup += 1
		elif tr == 3:
			t3 += 1
	_check(dup == 0 and t3 > 0, "소환 완료 계열 유일 재등장 없음 → 영웅 치환 (dup=%d, hero=%d)" % [dup, t3])
	GS.meta_levels = {}

	# 희귀 ×2 (+100%) / 희귀+영웅 합연산 (+300%)
	_throw_forced(["bread_baguette", "bread_white"], ["pigeon_base", "pigeon_hen", "pigeon_base"])
	_check(is_equal_approx(GS.get_species_count("pigeon"), 14.0), "토종닭: 추가분 2+3+2=7 → ×2 = 14 (got %s)" % GS.get_species_count("pigeon"))
	var evs: Array = _throw_forced(["bread_baguette", "bread_white"], ["pigeon_hen", "pigeon_mecha", "pigeon_base"])
	_check(is_equal_approx(GS.get_species_count("pigeon"), 36.0), "희귀+영웅: 9 × (1+1+2) = 36 (got %s)" % GS.get_species_count("pigeon"))
	_check(bool(evs[evs.size() - 1]["is_double"]), "증폭 스텝 is_double=true · 마지막")

	# 구구황제: 즉시 +10×입소문 · 투척 비둘기 추가분 +50% · uniques_changed · tier 4 이벤트
	var seen: Array = []
	var on_u := func(a): seen.append(a)
	GS.uniques_changed.connect(on_u)
	evs = _throw_forced(["bread_baguette", "bread_white"], ["pigeon_emperor", "pigeon_base", "pigeon_base"])
	GS.uniques_changed.disconnect(on_u)
	_check(is_equal_approx(GS.get_species_count("pigeon"), 21.0), "구구황제: 10+2+2=14 → 오라 +50%% = 21 (got %s)" % GS.get_species_count("pigeon"))
	_check(int(evs[0]["tier"]) == 4, "유일 등장 이벤트 tier==4")
	_check((GS.get_active_unique_ids().size() == 1 and GS.get_active_unique_ids()[0] == "pigeon_emperor"), "get_active_unique_ids = [pigeon_emperor]")
	_check(not seen.is_empty() and (seen[seen.size() - 1] as Array).has("pigeon_emperor"), "uniques_changed 발신")
	_check(GS.is_unique_summoned("pigeon"), "런 소환 기록")

	# 소쩍새: 참새계 투척마다 +3×입소문 (증폭 전 합류)
	_fresh_park_day(["bread_white"])
	GS._init_empty_army()
	GS.add_creature("sparrow_owl", 1.0)
	GS.debug_force_creatures.assign(["sparrow_base"])
	var c1: Dictionary = GS.begin_park_throw()
	GS.resolve_park_throw(c1)
	_check(is_equal_approx(GS.get_species_count("sparrow"), 1.0 + 2.0 + 3.0), "소쩍새 오라: 참새 2 + 3 (got %s)" % GS.get_species_count("sparrow"))

	# 독수리: 즉시 ₩12,000 · 저녁 배당금 ₩3,000
	GS._setup_fresh_run(true)
	GS._init_empty_army()
	var m0: int = GS.money
	GS._apply_creature_effect("crow_eagle", "snack_shrimp")
	_check(GS.money - m0 == 12000, "독수리 즉시 ₩12,000 (got %d)" % (GS.money - m0))
	m0 = GS.money
	GS._enter_phone_market()
	_check(GS.money - m0 == 3000 and GS.last_dividend == 3000, "독수리 저녁 배당금 ₩3,000")

	# 카피바라: 즉시 3칸 먹이 · 매일 밤 3칸 택배
	GS.pending_parcels.clear()
	GS._apply_creature_effect("rat_capybara", "feed_kibble")
	_check(GS.pending_parcels.size() == 1 and int(IncData.get_bait(str(GS.pending_parcels[0]["id"]))["size"]) == 3, "카피바라 즉시 3칸 먹이")
	GS._enter_home_prep()
	_check(GS.pending_parcels.size() == 2 and int(IncData.get_bait(str(GS.pending_parcels[1]["id"]))["size"]) == 3, "카피바라 야간 3칸 택배")

	# 복고양이: 매일 아침 어제 증가분 +50% (삼색냥과 독립)
	GS._init_empty_army()
	GS.add_creature("cat_lucky", 1.0)
	GS.yesterday_gain = 100.0
	GS.pending_cat_gifts.clear()
	GS.pending_lunchbox_bonus = 0
	GS._resolve_morning_gifts()
	_check(is_equal_approx(GS.get_species_count("pigeon"), 50.0), "복고양이 아침 +50 (got %s)" % GS.get_species_count("pigeon"))
	GS.pending_cat_gifts.append({"tier": 3, "name": "동네 대장 삼색냥"})
	GS._resolve_morning_gifts()
	_check(is_equal_approx(GS.get_species_count("pigeon"), 200.0), "삼색냥 +100 + 복고양이 +50 독립 합산 (got %s)" % GS.get_species_count("pigeon"))

	# 판매 이탈: 등급별 비율 + 최소 하한 (×입소문), 유일 판매 = 영구 상실
	GS._setup_fresh_run(true)
	GS._init_empty_army()
	GS.deadline_idx = 2   # ×22
	GS.add_creature("pigeon_base", 100.0)
	GS.add_creature("pigeon_hen", 1.0)
	_check(is_equal_approx(GS.preview_sell_departure("pigeon_hen", 1.0), 44.0), "희귀 판매 최소 2×입소문=44 (10%=10보다 큼)")
	GS.sell_creature_on_market("pigeon_hen", 1.0)
	_check(is_equal_approx(float(GS.army_counts["pigeon_base"]), 56.0), "희귀 판매 후 56")
	GS.add_creature("pigeon_mecha", 1.0)
	_check(is_equal_approx(GS.preview_sell_departure("pigeon_mecha", 1.0), 56.0), "영웅 최소 4×입소문=88 → 보유량 56 이내")
	GS._init_empty_army()
	GS.add_creature("pigeon_base", 10.0)
	GS.add_creature("pigeon_chicken", 1.0)
	_check(is_equal_approx(GS.preview_sell_departure("pigeon_chicken", 1.0), 1.0), "변종 최소 1마리 (5%=0.5)")
	GS._init_empty_army()
	GS.deadline_idx = 0
	GS.add_creature("pigeon_base", 1000.0)
	GS.summoned_uniques["pigeon"] = "pigeon_emperor"
	GS.add_creature("pigeon_emperor", 1.0)
	m0 = GS.money
	GS.sell_creature_on_market("pigeon_emperor", 1.0)
	_check(GS.money - m0 == 12000, "유일 판매가 ₩12,000")
	_check(is_equal_approx(float(GS.army_counts["pigeon_base"]), 800.0), "유일 판매 20% 이탈")
	_check(GS.get_active_unique_ids().is_empty() and GS.is_unique_summoned("pigeon"), "유일 판매 → 오라 소멸 · 재등장 금지 유지")
	_check(bool(GS.last_sale.get("unique_lost", false)), "last_sale.unique_lost")

	# 세이브/로드: 유일 소환 기록 보존 + v4.2 세이브 ID 이관
	GS.add_creature("cat_lucky", 1.0)
	GS.summoned_uniques["cat"] = "cat_lucky"
	GS.phase = GS.Phase.HOME_PREP
	GS.save_game()
	GS.summoned_uniques.clear()
	_check(GS.load_game() and GS.summoned_uniques.size() == 2 and GS.get_active_unique_ids().size() == 1 and GS.get_active_unique_ids()[0] == "cat_lucky", "유일 소환 기록 세이브/로드")
	var legacy: Dictionary = {"phase": GS.Phase.HOME_PREP, "army_counts": {"sparrow_king": 2.0, "seagull_gang": 3.0, "pigeon_mecha": 1.0},
		"discovered": {"crow_gem": true}, "pending_cat_gifts": [{"tier": 2, "name": "동네 대장 삼색냥"}]}
	var f := FileAccess.open(GS.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(legacy))
	f.close()
	_check(GS.load_game(), "v4.2 세이브 로드")
	_check(is_equal_approx(float(GS.army_counts["sparrow_parrot"]), 2.0) and is_equal_approx(float(GS.army_counts["seagull_duck"]), 3.0) and is_equal_approx(float(GS.army_counts["seagull_gang"]), 0.0), "v4.2 ID 이관 (참새 대장떼→모란앵무, 깡패(변종)→청둥오리)")
	_check(GS.discovered.has("crow_magpie") and int(GS.pending_cat_gifts[0]["tier"]) == 3, "도감·삼색냥 예약 이관")
	GS.equipped["hat"] = ""

# --- ADR-015: 마켓 퇴장 (폰 집어넣기·걷기) → market_exit_started → 회신/2.5s 페일세이프 ---
func _market_day(day: int) -> void:
	GS._setup_fresh_run(true)
	GS._init_empty_army()
	GS.add_creature("pigeon_base", 50.0)
	GS.day_in_cycle = day
	GS._enter_phone_market()

func _test_market_exit() -> void:
	var got: Array = []
	var on_exit := func(np): got.append(np)
	# 구독자 없음 → 예전처럼 즉시 전환 (시뮬·헤드리스 호환)
	_market_day(1)
	GS.finish_phone_market()
	_check(GS.phase == GS.Phase.HOME_PREP, "구독자 없으면 즉시 복도 전환")

	GS.market_exit_started.connect(on_exit)
	GS.market_exit_failsafe_sec = 99.0
	_market_day(1)
	GS.add_creature("pigeon_chicken", 1.0)
	GS.finish_phone_market()
	_check(got.size() == 1 and int(got[0]) == GS.Phase.HOME_PREP, "market_exit_started(HOME_PREP) 발신")
	_check(GS.phase == GS.Phase.PHONE_MARKET and GS.market_exit_pending, "회신 전에는 마켓 유지 + 입력 잠금")
	_check(not GS.sell_creature_on_market("pigeon_chicken", 1.0) and not GS.reroll_market(), "퇴장 중 판매·새로고침 거부")
	GS.finish_phone_market()
	_check(got.size() == 1, "CTA 중복 클릭 무시")
	GS.notify_market_exit_finished()
	_check(GS.phase == GS.Phase.HOME_PREP and not GS.market_exit_pending, "notify_market_exit_finished → 복도 전환")
	GS.notify_market_exit_finished()
	_check(GS.phase == GS.Phase.HOME_PREP, "중복 회신 무시")

	_market_day(3)
	GS.finish_phone_market()
	_check(int(got[got.size() - 1]) == GS.Phase.PROTEST, "3일차 → market_exit_started(PROTEST)")
	GS.notify_market_exit_finished()
	_check(GS.phase == GS.Phase.PROTEST, "회신 → 시위 전환")

	_market_day(2)
	GS.market_exit_failsafe_sec = 0.0
	GS.finish_phone_market()
	await _frames(2)
	_check(GS.phase == GS.Phase.HOME_PREP, "회신 없으면 페일세이프로 전환")
	GS.market_exit_started.disconnect(on_exit)

# --- ADR-016: 유일 확률 하향 · 3일 주기당 1마리 · 1일 판매 3건 · 판매가 하향 ---
func _test_adr016() -> void:
	GS.meta_levels = {}
	GS._setup_fresh_run(true)
	GS.deadline_idx = 3
	_check(is_equal_approx(GS.get_tier_probability(4, "crow", 2), 0.0015 + 0.003 + 0.0015), "유일 0.15% + 차수×0.10% + 2칸 0.15%")
	GS.meta_levels = {"meta_rare": 2}
	GS.equipped["hat"] = "hat_catband"
	_check(is_equal_approx(GS.get_tier_probability(4, "cat", 3), 0.012), "유일 상한 1.2% (0.15+0.3+0.24+0.45+0.2)")
	GS.equipped["hat"] = ""
	GS.meta_levels = {}
	_check(int(IncData.get_creature("cat_calico")["sell_price"]) == 3200 and int(IncData.get_creature("sparrow_chick")["sell_price"]) == 600 and int(IncData.get_creature("crow_kestrel")["sell_price"]) == 1600, "판매가 하향 (삼색냥 3,200 · 병아리 600 · 황조롱이 1,600)")
	_check(int(IncData.get_creature("pigeon_emperor")["sell_price"]) == 12000 and int(IncData.get_creature("pigeon_base")["sell_price"]) == 400, "유일·일반 판매가 유지")

	# 주기 상한: Day 2에 유일 → 같은 주기 Day 3까지 닫힘, 다음 주기 Day 1에 열림
	GS._setup_fresh_run(true)
	GS.total_day = 5
	GS.day_in_cycle = 2
	_check(GS.is_unique_cycle_open(), "주기 시작 시 유일 가능")
	GS._apply_creature_effect("pigeon_emperor", "bread_white")
	_check(not GS.is_unique_cycle_open(), "같은 날 유일 이후 주기 닫힘")
	GS.total_day = 6
	GS.day_in_cycle = 3
	_check(not GS.is_unique_cycle_open(), "같은 주기 Day 3도 닫힘")
	var bait3: Dictionary = IncData.get_bait("feed_tuna")
	GS.deadline_idx = 7
	GS.meta_levels = {"meta_rare": 5}
	var leaked: int = 0
	for _i in range(4000):
		if int(IncData.get_creature(GS._roll_creature_for_bait(bait3))["tier"]) == 4:
			leaked += 1
	_check(leaked == 0, "주기 닫힘 → 다른 계열 유일도 영웅으로 치환 (got %d)" % leaked)
	GS.total_day = 7
	GS.day_in_cycle = 1
	_check(GS.is_unique_cycle_open(), "다음 주기(재도전 포함) Day 1에 다시 열림")
	var opened: int = 0
	for _i in range(4000):
		if int(IncData.get_creature(GS._roll_creature_for_bait(bait3))["tier"]) == 4:
			opened += 1
	_check(opened > 0, "주기 열림 → 유일 등장 가능 (got %d)" % opened)
	GS.meta_levels = {}
	GS.phase = GS.Phase.HOME_PREP
	GS.save_game()
	GS.last_unique_day = -1
	_check(GS.load_game() and GS.last_unique_day == 5, "주기 기록 세이브/로드")

	# 1일 판매 3건
	GS._setup_fresh_run(true)
	GS._init_empty_army()
	GS.add_creature("pigeon_base", 100.0)
	GS._enter_phone_market()
	_check(GS.get_market_sales_left() == 3, "마켓 진입 시 판매 3건")
	var ok_n: int = 0
	for _i in range(4):
		if GS.sell_creature_on_market("pigeon_base", 10.0):
			ok_n += 1
	_check(ok_n == 3 and GS.get_market_sales_left() == 0, "4번째 판매 거부 (성공 %d)" % ok_n)
	_check(is_equal_approx(float(GS.army_counts["pigeon_base"]), 70.0), "절반·여러 마리 판매도 거래 1건")
	GS._enter_phone_market()
	_check(GS.get_market_sales_left() == 3, "다음 날 저녁 판매 횟수 리셋")

# --- ADR-017(개정): 총 9차 시위 · 최종 999,999,999마리 · 표기 버림 ---
func _test_adr017() -> void:
	var D: Array[Dictionary] = IncData.DEADLINES
	_check(D.size() == 9, "시위 총 9차 (got %d)" % D.size())
	var tg: Array = [19, 99, 999, 9999, 99999, 999999, 9999999, 99999999, 999999999]
	var hy: Array = [1, 4, 22, 88, 600, 4000, 30000, 280000, 2400000]
	var rw: Array = [3000, 5000, 7500, 9500, 14000, 20000, 30000, 45000, 999999]
	var st: Array = [1, 1, 2, 2, 3, 3, 4, 4, 5]
	var ok_t := true
	var ok_h := true
	var ok_r := true
	var ok_s := true
	for i in range(mini(D.size(), 9)):
		ok_t = ok_t and int(D[i]["target"]) == tg[i]
		ok_h = ok_h and int(D[i]["hype"]) == hy[i]
		ok_r = ok_r and int(D[i]["reward"]) == rw[i]
		ok_s = ok_s and (1 + int(i / 2)) == st[i]
		_check(int(D[i]["num"]) == i + 1, "%d차 num" % (i + 1))
	_check(ok_t, "목표 19 → 999,999,999 (9가 9개)")
	_check(ok_h, "입소문 ×1 → ×2,400,000")
	_check(ok_r, "성금 ₩3,000 → ₩999,999")
	_check(ok_s, "도장 1,1,2,2,3,3,4,4,5 (+10 엔딩)")
	_check(str(D[8]["landmark"]) == "mapo_office" and str(D[7]["landmark"]) == "", "구청 랜드마크는 9차(최종)")
	_check(IncData.fmt_num(999999999.0) == "9.99억", "999,999,999 → 9.99억 (got %s)" % IncData.fmt_num(999999999.0))
	_check(IncData.fmt_num(99999999.0) == "9999만", "99,999,999 → 9999만")
	_check(IncData.fmt_num(99999.0) == "9.9만", "99,999 → 9.9만")
	_check(IncData.fmt_num(999999.0) == "99.9만", "999,999 → 99.9만")
	_check(IncData.fmt_num(9999999.0) == "999만", "9,999,999 → 999만")
	_check(IncData.fmt_num(999.0) == "999" and IncData.fmt_num(19.0) == "19", "1만 미만 그대로")
	_check(IncData.fmt_target(999999999.0) == "999,999,999", "목표 콤마 전체 표기")
	# 9차(최종) 돌파 → 엔딩 (+5 +10 도장)
	GS._setup_fresh_run(true)
	GS._init_empty_army()
	GS.deadline_idx = 8
	GS.add_creature("pigeon_base", 1000000000.0)
	var s0: int = GS.stamps
	GS.day_in_cycle = 3
	GS.phase = GS.Phase.PHONE_MARKET
	GS.finish_phone_market()
	_check(GS.phase == GS.Phase.PROTEST and bool(GS.last_protest_result.get("success", false)), "9차 돌파 성공")
	GS.continue_after_protest()
	_check(GS.phase == GS.Phase.VICTORY, "9차 돌파 → 엔딩")
	_check(GS.stamps - s0 == 15, "9차 도장 +15 (got %d)" % (GS.stamps - s0))
	# 8차 돌파는 엔딩 아님
	GS._setup_fresh_run(true)
	GS._init_empty_army()
	GS.deadline_idx = 7
	GS.add_creature("pigeon_base", 100000000.0)
	GS.day_in_cycle = 3
	GS.phase = GS.Phase.PHONE_MARKET
	GS.finish_phone_market()
	GS.continue_after_protest()
	_check(GS.phase != GS.Phase.VICTORY and GS.deadline_idx == 8, "8차 돌파 → 9차 최종전 진행")
	# 최종전 실패 → 경찰 경고 재도전 유지 (ADR-017 개정)
	GS._setup_fresh_run(true)
	GS._init_empty_army()
	GS.deadline_idx = 8
	GS.add_creature("pigeon_base", 1000.0)
	GS.day_in_cycle = 3
	GS.phase = GS.Phase.PHONE_MARKET
	GS.finish_phone_market()
	GS.continue_after_protest()
	_check(GS.phase == GS.Phase.HOME_PREP and GS.deadline_idx == 8 and GS.police_warnings == 1, "최종전 실패 → 경고 1회 · 같은 차수 재도전")

# --- ADR-018: 한울시 구포구 가상 지명·상표 (IMPL 표시 문자열에 실존 지명 없음, 내부 ID 유지) ---
func _test_adr018() -> void:
	var banned: Array = ["서울", "마포", "연트럴", "연남", "홍대", "망원", "한강", "여의도", "코스트코", "당근"]
	for path in ["res://scripts/inc_data.gd", "res://scripts/inc_state.gd", "res://scripts/inc_hud.gd"]:
		var src: String = FileAccess.get_file_as_string(path)
		var hits: Array = []
		for w in banned:
			if src.contains(w):
				hits.append(w)
		_check(hits.is_empty(), "%s 실존 지명·상표 없음 %s" % [path.get_file(), str(hits)])
	_check(IncData.get_creature("pigeon_emperor")["name"] == "구포 구구황제", "유일 이름 치환 · ID 유지")
	_check(IncData.get_creature("cat_lucky")["name"] == "구포구 황금 복고양이", "복고양이 이름 치환 · ID 유지")
	_check(GS.has_method("is_size1_banned"), "창고마트 장바구니 규칙 유지")

# --- ADR-019: 마켓 데이터 키 · ADR-020: 판매 수량 바텀시트 미리보기 ---
func _test_adr019_020() -> void:
	var miss: Array = []
	for list in [IncData.BAITS, IncData.EQUIPMENTS]:
		for d in list:
			for k in ["short_tag", "seller", "manner_temp", "market_flavor"]:
				if not d.has(k):
					miss.append("%s.%s" % [d["id"], k])
			if d.has("short_tag") and str(d["short_tag"]).length() > 10:
				miss.append("%s 칩 너무 김" % d["id"])
	_check(miss.is_empty(), "먹이 10 + 장비 20 마켓 키 4종 %s" % str(miss))
	_check(IncData.BAITS.size() == 10 and IncData.EQUIPMENTS.size() == 20, "먹이 10 · 장비 20")
	# ADR-032: 소보로빵(참새 78% · 조각당 참새 +1) + 후드티 상향
	var sob: Dictionary = IncData.get_bait("bread_soboro")
	_check(sob.get("family", "") == "bread" and int(sob.get("size", 0)) == 2 and int(sob.get("price", 0)) == 1500, "소보로빵 2칸 ₩1,500")
	var eq_top: String = str(GS.equipped.get("top", ""))
	GS.equipped["top"] = "top_hoodie"
	var hb: Array = [GS.get_hoodie_bonus("bread", 1), GS.get_hoodie_bonus("bread", 2), GS.get_hoodie_bonus("bread", 3), GS.get_hoodie_bonus("snack", 1), GS.get_hoodie_bonus("feed", 2)]
	GS.equipped["top"] = eq_top
	_check(hb == [2.0, 1.0, 1.0, 1.0, 0.0], "후드티 빵1칸 +2 · 빵 +1 · 1칸 +1 (got %s)" % str(hb))
	_check(str(IncData.get_equip("acc_phone")["short_tag"]) == "동물 판매 +50%", "중고 구구폰 칩")
	# THREAD-010 A안 축약 6건
	var a_plan: Dictionary = {"top_vest": "과자 +₩1.5k", "snack_popcorn": "갈매기 연쇄↑", "feed_cheese": "쥐 대형먹이↑", "feed_tuna": "고양이 고등급↑"}
	var a_ok := true
	for k in a_plan:
		var d: Dictionary = IncData.get_equip(k) if k == "top_vest" else IncData.get_bait(k)
		a_ok = a_ok and str(d.get("short_tag", "")) == a_plan[k]
	for e in IncData.EQUIPMENTS:
		if e.name == "구구 무료나눔 박스":
			a_ok = a_ok and e.short_tag == "가방+1·쥐선택"
		if e.name == "행운의 500원 동전":
			a_ok = a_ok and e.short_tag == "첫 갱신 무료"
	_check(a_ok, "THREAD-010 A안 short_tag 6건 축약")
	_check(is_equal_approx(float(IncData.get_equip("hat_baker")["manner_temp"]), 38.2), "매너온도 숫자")
	# 판매 미리보기
	GS._setup_fresh_run(true)
	GS._init_empty_army()
	GS.deadline_idx = 0
	GS.phase = GS.Phase.PHONE_MARKET
	GS.add_creature("pigeon_base", 100.0)
	GS.add_creature("pigeon_chicken", 10.0)
	var pv: Dictionary = GS.get_sell_preview("pigeon_chicken", 999.0)
	_check(pv.count == 10.0 and pv.max == 10.0 and pv.half == 5.0, "직접입력 999 → 보유 10으로 클램핑")
	_check(is_equal_approx(GS.preview_sell_departure("pigeon_chicken", 999.0), GS.preview_sell_departure("pigeon_chicken", 10.0)), "이탈 미리보기도 보유수 클램핑")
	_check(pv.can_sell and pv.reason == "", "판매 가능")
	var money0: int = GS.money
	var army0: float = GS.get_total_army()
	var pv3: Dictionary = GS.get_sell_preview("pigeon_chicken", 3.7)
	_check(pv3.count == 3.0, "소수 입력 버림 (3.7 → 3)")
	GS.sell_creature_on_market("pigeon_chicken", 3.7)
	_check(GS.money - money0 == int(pv3.money), "미리보기 수익 = 실제 수익")
	_check(is_equal_approx(GS.get_total_army(), pv3.army_after) and is_equal_approx(army0 - GS.get_total_army(), 3.0 + pv3.departed), "미리보기 예상 군단 = 실제")
	var pz: Dictionary = GS.get_sell_preview("pigeon_chicken", 0.0)
	_check(not pz.can_sell and pz.reason == "zero", "0마리 → 판매 불가")
	_check(GS.get_sell_preview("pigeon_hen", 1.0).reason == "none_owned" and not GS.sell_creature_on_market("pigeon_hen", 1.0), "미보유 → 판매 불가")
	_check(not GS.sell_creature_on_market("pigeon_chicken", -5.0), "음수 → 판매 불가")
	_check(not GS.sell_creature_on_market("no_such_id", 1.0), "없는 ID → 판매 불가")
	GS.market_sales_today = GS.MARKET_SALES_PER_DAY
	_check(GS.get_sell_preview("pigeon_chicken", 1.0).reason == "no_sales_left", "1일 3건 소진 → no_sales_left")
	GS.market_sales_today = 0
	GS.add_creature("pigeon_emperor", 1.0)
	var pu: Dictionary = GS.get_sell_preview("pigeon_emperor", 5.0)
	_check(pu.is_unique and pu.count == 1.0 and pu.max == 1.0, "유일 1마리 고정")

# --- ADR-023: 타이틀/오프닝 중 실제 투척 차단 (심심풀이 빵은 연출 전용) ---
func _test_adr023_title_guard() -> void:
	_fresh_park_day(["bread_white", "bread_white"])
	GS.title_active = true
	_check(GS.begin_park_throw().is_empty() and GS.get_remaining_baits_count() == 2, "타이틀 중 투척 차단 · 가방 소모 0")
	GS.title_active = false
	GS.title_transitioning = true
	_check(GS.begin_park_throw().is_empty() and GS.get_remaining_baits_count() == 2, "오프닝(SMS) 중 투척 차단")
	GS.title_transitioning = false
	_check(not GS.begin_park_throw().is_empty(), "본 게임 Day 1 투척 정상")

# --- ADR-023 확정(A안 + 가): 인트로 빵 단계·+2마리 폐지, SMS 오프닝 구분, 페일세이프, 첫 저장 ---
func _test_adr023_opening() -> void:
	var saved_sec: float = GS.title_transition_failsafe_sec
	GS.meta_levels = {}
	GS.title_active = true
	GS.title_transitioning = false
	var pickups: Array = [0]
	var dismissed: Array = [0]
	var c1 := func(): pickups[0] += 1
	var c2 := func(): dismissed[0] += 1
	GS.title_pickup_started.connect(c1)
	GS.title_dismissed.connect(c2)
	GS.title_transition_failsafe_sec = 0.5   # 연출이 회신하는 경로 먼저
	if FileAccess.file_exists(GS.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.SAVE_PATH))
	GS.start_new_game_from_title()
	_check(pickups[0] == 1 and GS.title_transitioning and GS.title_opening_sms, "시작하기 → title_pickup_started · SMS 오프닝")
	_check(not GS.intro_throw_pending and GS.phase == GS.Phase.PARK_DAY and GS.day_in_cycle == 1 and GS.total_day == 1, "인트로 빵 단계 없음 · 바로 Day 1")
	_check(GS.get_total_army() == 0.0, "숨은 +2마리 폐지 (메타 Lv.0 군단 0)")
	_check(not FileAccess.file_exists(GS.SAVE_PATH), "오프닝 중엔 아직 저장 안 함")
	_check(GS.begin_park_throw().is_empty(), "오프닝 중 투척 차단")
	GS.finish_title_transition()
	_check(not GS.title_active and not GS.title_transitioning and not GS.title_opening_sms and dismissed[0] == 1, "회신 → Day 1 진입")
	_check(FileAccess.file_exists(GS.SAVE_PATH), "Day 1 진입 시 첫 저장")
	GS.finish_title_transition()
	await _frames(40)   # 0.5s 페일세이프가 늦게 와도 중복 처리 없음
	_check(dismissed[0] == 1, "회신 + 페일세이프 중복 1회만")
	var army0: float = GS.get_total_army()
	GS.complete_intro_throw()
	_check(GS.get_total_army() == army0, "complete_intro_throw = 안전 no-op (+2 없음)")
	# 이어하기 → SMS 스킵 · 회신 없으면 페일세이프로 진입
	GS.title_active = true
	GS.title_transition_failsafe_sec = 0.0
	GS.continue_game_from_title()
	_check(GS.title_transitioning and not GS.title_opening_sms and pickups[0] == 2, "이어하기 → SMS 스킵")
	await _frames(3)
	_check(not GS.title_active and not GS.title_transitioning and dismissed[0] == 2, "회신 없음 → 페일세이프로 Day 1")
	GS.title_pickup_started.disconnect(c1)
	GS.title_dismissed.disconnect(c2)
	GS.title_transition_failsafe_sec = saved_sec

# --- 기기 설정 (ADR-021 군집 밀도) — 런 세이브와 분리 ---
func _test_settings() -> void:
	if FileAccess.file_exists(GS.SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.SETTINGS_PATH))
	GS._load_settings()
	_check(int(GS.get_setting("swarm_density")) == 1 and is_equal_approx(GS.get_swarm_density_scale(), 0.75), "기본 밀도 보통(75%) — THREAD-011 확정")
	var got: Array = []
	var cb := func(k, v): got.append([k, v])
	GS.settings_changed.connect(cb)
	GS.set_setting("swarm_density", 0)
	_check(is_equal_approx(GS.get_swarm_density_scale(), 0.5) and got.size() == 1 and got[0][1] == 0, "낮음 50% + settings_changed")
	GS.set_setting("swarm_density", 0)
	_check(got.size() == 1, "같은 값은 신호 없음")
	GS.set_setting("swarm_density", 9)
	_check(int(GS.get_setting("swarm_density")) == 2, "범위 밖 값 클램핑")
	GS.set_setting("swarm_density", 0)
	GS._setup_fresh_run(true)
	GS.settings = {}
	GS._load_settings()
	_check(int(GS.get_setting("swarm_density")) == 0 and is_equal_approx(GS.get_swarm_density_scale(), 0.5), "재시작·새 런 후에도 설정 유지(낮음 50%)")
	GS.settings_changed.disconnect(cb)
	GS.set_setting("swarm_density", 1)

# --- ADR-025: 302호 진입 방식 — 평소 밤 책상 직행, 1일차 첫 귀가·경찰 훈방만 복도 컷신 ---
func _test_adr025_home_entry() -> void:
	GS.meta_levels = {}
	# 1일차 첫 귀가 → 복도
	GS._setup_fresh_run(true)
	GS.title_active = false
	GS.phase = GS.Phase.PHONE_MARKET
	GS.finish_phone_market()
	await_ok(GS.phase == GS.Phase.HOME_PREP)
	_check(GS.home_use_hallway_cutscene and GS.home_hallway_reason == "first_day", "1일차 첫 귀가 → 복도 컷신")
	# 평소 밤(2일차) → 책상 직행
	GS.bag_baits.clear()
	GS.pantry_baits.clear()
	GS.sleep_and_start_next_day()
	GS.phase = GS.Phase.PHONE_MARKET
	GS.finish_phone_market()
	_check(GS.phase == GS.Phase.HOME_PREP and GS.total_day == 2 and not GS.home_use_hallway_cutscene and GS.home_hallway_reason == "", "2일차 평소 밤 → 책상 직행")
	# 시위 성공 → 귀갓길 이벤트 → 평소 밤
	GS._setup_fresh_run(true)
	GS._init_empty_army()
	GS.total_day = 3
	GS.add_creature("pigeon_base", 50.0)
	GS.day_in_cycle = 3
	GS.phase = GS.Phase.PHONE_MARKET
	GS.finish_phone_market()
	GS.continue_after_protest()
	if GS.phase == GS.Phase.EVENT:
		GS.choose_event_option(false)
	_check(GS.phase == GS.Phase.HOME_PREP and not GS.home_use_hallway_cutscene, "시위 성공 귀가 → 책상 직행")
	# 시위 실패(경고 훈방) → 복도
	GS._setup_fresh_run(true)
	GS._init_empty_army()
	GS.total_day = 3
	GS.day_in_cycle = 3
	GS.phase = GS.Phase.PHONE_MARKET
	GS.finish_phone_market()
	GS.continue_after_protest()
	_check(GS.phase == GS.Phase.HOME_PREP and GS.home_use_hallway_cutscene and GS.home_hallway_reason == "police_warning", "경찰 경고 훈방 귀가 → 복도 컷신")
	# 로드하면 책상에서 재개 (연출 상태 미저장)
	_check(GS.load_game() and GS.phase == GS.Phase.HOME_PREP and not GS.home_use_hallway_cutscene, "HOME_PREP 로드 → 책상 착석 재개")

func await_ok(cond: bool) -> void:
	_check(cond, "1일차 마켓 종료 → 302호")

# --- UI 뷰모델 (UI_BUILD_GUIDE.md) — 화면이 그대로 그릴 값 · 이모지 없음 ---
func _has_emoji(v) -> bool:
	if v is String:
		for ch in v:
			var u: int = ch.unicode_at(0)
			if u >= 0x1F000 or (u >= 0x2600 and u <= 0x27BF):
				return true
		return false
	if v is Dictionary:
		for k in v:
			if _has_emoji(v[k]):
				return true
	if v is Array:
		for x in v:
			if _has_emoji(x):
				return true
	return false

func _test_ui_view_models() -> void:
	GS.meta_levels = {}
	_fresh_park_day(["bread_white", "bread_salt", "feed_tuna"])
	GS.deadline_idx = 3
	GS.day_in_cycle = 2
	GS.add_creature("pigeon_base", 5000.0)
	var hud: Dictionary = GS.get_park_hud_model()
	_check(hud.stamp_text == "4차 D-1" and hud.target_text == "9,999" and hud.army_text == "5,000", "공원 HUD 도장·목표·군단 문구 (%s)" % hud.stamp_text)
	_check(is_equal_approx(hud.progress, 5000.0 / 9999.0) and hud.tray.size() == 3 and hud.tray[1].size == 2 and hud.tray[1].slot_start == 1, "게이지·트레이 칸")
	_check(hud.can_throw and hud.tray[0].selected, "투척 가능 · 첫 먹이 선택")
	GS.title_active = true
	_check(not GS.get_park_hud_model().can_throw, "타이틀 중 투척 불가 표시")
	GS.title_active = false
	GS.day_in_cycle = 3
	_check(GS.get_park_hud_model().stamp_text == "4차 D-DAY", "마감날 D-DAY")
	# 마켓 장터
	GS.phase = GS.Phase.PHONE_MARKET
	GS.day_in_cycle = 1
	GS.money = 100000
	GS._roll_market_stock()
	var shop: Dictionary = GS.get_market_shop_model()
	_check(shop.equips.size() == 3 and shop.baits.size() == 4 and shop.reroll_text == "갱신 ₩1k", "장터 장비 3 · 먹이 4 · 갱신 문구")
	var e0: Dictionary = shop.equips[0]
	_check(e0.short_tag != "" and e0.seller != "" and e0.slot_label != "" and e0.can_buy, "장비 행 데이터")
	_check(shop.baits[0].size_dots.length() == 3, "먹이 도형 칸수 점")
	GS.order_market_equip(0)
	var shop2: Dictionary = GS.get_market_shop_model()
	_check(shop2.equips.size() == 3 and shop2.equips[0].sold and not shop2.equips[0].can_buy and shop2.equips[0].id == e0.id, "구매 후 행 유지 + 거래완료")
	_check(shop2.cta.text == "집으로 복귀 ▶" and shop2.cta.sub_text == "302호 문 앞 택배 1개" and not shop2.cta.is_protest, "CTA 택배 수 (ADR-027)")
	GS.save_game()
	GS.load_game()
	_check(GS.get_market_shop_model().equips[0].sold, "거래완료 표시 세이브 유지")
	GS.reroll_market()
	_check(GS.market_sold.is_empty() and not GS.get_market_shop_model().equips[0].sold, "새로고침 → 거래완료 초기화")
	GS.day_in_cycle = 3
	_check(GS.get_market_cta_model().is_protest and GS.get_market_cta_model().text == "구포구청 시위 출격! ▶", "마감날 CTA = 시위")
	GS.day_in_cycle = 1
	# 동물 팔기
	GS._init_empty_army()
	GS.add_creature("pigeon_base", 1000.0)
	GS.add_creature("pigeon_chicken", 4.0)
	GS.add_creature("pigeon_emperor", 1.0)
	GS.market_sales_today = 1
	GS.equipped["acc1"] = "acc_phone"
	var sell: Dictionary = GS.get_market_sell_model()
	_check(sell.dots == [true, false, false] and sell.quota_text == "오늘 판매 1/3" and sell.bonus_chips.has("구구폰 +50%"), "판매 도트·보너스 칩")
	var rows: Dictionary = {}
	for r in sell.rows:
		rows[r.cid] = r
	_check(rows.size() == 3 and rows["pigeon_base"].depart_chip == "" and rows["pigeon_base"].depart_one_text == "이탈 없음", "기본종 행: 이탈 없음")
	_check(rows["pigeon_chicken"].depart_chip == "-5%" and rows["pigeon_chicken"].depart_one_text.begins_with("1마리 이탈 -"), "변종 행: -5%")
	_check(rows["pigeon_emperor"].is_unique and rows["pigeon_emperor"].depart_chip == "효과 사라짐" and rows["pigeon_emperor"].tier_label == "유일", "유일 행: 효과 사라짐")
	GS.equipped["acc1"] = ""
	# 노트북
	GS.phase = GS.Phase.HOME_PREP
	GS.deadline_idx = 0
	GS.total_day = 1
	GS.day_in_cycle = 1
	GS.last_protest_result = {}
	GS.pending_parcels.clear()
	GS.pending_parcels.append({"kind": "bait", "id": "bread_salt", "source": "x", "label": "x"})
	GS.bag_baits.clear()
	var lap: Dictionary = GS.get_laptop_model()
	_check(lap.parcel_badge == 1 and lap.sleep_note == "뜯지 않은 택배가 1개 있어요" and lap.tomorrow_text == "2일차 · 1차 시위 D-1", "노트북 배지·안내·내일 (%s)" % lap.tomorrow_text)
	GS.last_protest_result = {"success": false}
	_check(GS.get_laptop_model().tomorrow_text.ends_with("D-2"), "시위 직후 밤 → 내일 Day 1 (D-2)")
	GS.last_protest_result = {}
	GS.pending_parcels.clear()
	_check(not _has_emoji(GS.get_park_hud_model()) and not _has_emoji(GS.get_market_shop_model()) and not _has_emoji(GS.get_market_sell_model()) and not _has_emoji(GS.get_laptop_model()), "뷰모델 문구 이모지 없음 (ADR-024)")


## ADR-021 겹침 방지 도우미 (FlockSeparation): 자리 배정은 겹치지 않고, 밀어내기는 y를 안 건드리며 간격을 벌린다
func _test_flock_separation() -> void:
	var area := Rect2(-14.0, -16.0, 28.0, 24.0)
	# 1) 해바라기 자리: 600자리 최소 간격 ≥ MIN_DIST
	var slots := PackedVector3Array()
	for i in 600:
		slots.append(FlockSeparation.spiral_slot(i))
	var sep := FlockSeparation.new(area)
	_check(sep.min_pair_distance(slots, slots.size()) >= FlockSeparation.MIN_DIST, "나선 자리 600개 서로 안 겹침")
	_check(absf(slots[599].length() - 5.84) < 0.2, "600마리 무리 반경 ≈5.8m")
	# 2) 뭉친 200마리(반경 1m)를 밀어내기만으로 펴기: 간격 증가 · y 보존 · 결정적
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pos := PackedVector3Array()
	for i in 200:
		pos.append(Vector3(rng.randf_range(-1.0, 1.0), 0.25 + 0.001 * i, rng.randf_range(-1.0, 1.0)))
	pos.append(pos[0])   # 완전히 같은 자리도 하나
	var copy := pos.duplicate()
	var before := sep.min_pair_distance(pos, pos.size())
	sep.budget = 0
	for f in 200:
		sep.solve(pos, pos.size(), f)
	var after := sep.min_pair_distance(pos, pos.size())
	_check(before < 0.001 and after > 0.30, "뭉친 무리 펴짐 (%.3f → %.3f m)" % [before, after])
	var y_ok := true
	for i in pos.size():
		if not is_equal_approx(pos[i].y, copy[i].y):
			y_ok = false
	_check(y_ok, "밀어내기는 높이(y)를 안 건드림")
	var sep2 := FlockSeparation.new(area)
	sep2.budget = 0
	for f in 200:
		sep2.solve(copy, copy.size(), f)
	_check(copy == pos, "같은 입력 → 같은 결과 (결정적)")
	# 3) 예산: 한 프레임에 budget마리만 움직임
	var p3 := PackedVector3Array()
	for i in 50:
		p3.append(Vector3(0.01 * i, 0.0, 0.0))
	var snap := p3.duplicate()
	var sep3 := FlockSeparation.new(area)
	sep3.budget = 10
	sep3.solve(p3, p3.size(), 0)
	var moved := 0
	for i in p3.size():
		if p3[i] != snap[i]:
			moved += 1
	_check(moved > 0 and moved <= 10, "budget=10 → 최대 10마리만 처리 (%d)" % moved)
	_check(sep3.solve(p3, 1, 1) == 0, "1마리 이하는 아무것도 안 함")


## ADR-026~028: 구구은행 배너 · 벤치 먹이 봉투 · 동네생활 · 나의 구구 · 택배 비교 · 노트북 3탭 · 생물위키 · 민원24
func _test_adr026_028() -> void:
	GS.meta_levels = {}
	_fresh_park_day(["bread_white", "feed_tuna", "bread_white", "bread_salt", "feed_tuna"])
	# 구구은행: 신호 + 내역 + 배너 문구
	var got: Array = []
	var cb := func(d, b, r): got.append([d, b, r])
	GS.money_changed.connect(cb)
	GS.money = 10000
	GS._money_delta(-5800, "bait")
	GS._money_delta(7800, "sell")
	GS._money_delta(0, "sell")
	GS.money_changed.disconnect(cb)
	_check(got.size() == 2 and got[0] == [-5800, 4200, "bait"] and got[1][1] == 12000, "money_changed 신호 (0원은 무시)")
	var bank: Dictionary = GS.get_bank_banner_model()
	_check(bank.balance_text == "잔액 ₩12,000" and bank.last.text == "입금 +₩7,800" and bank.last.is_deposit and bank.last.label == "동물 판매", "구구은행 배너: 입금")
	GS._money_delta(-99999, "equip")
	_check(GS.money == 0 and GS.get_bank_banner_model().last.text.begins_with("출금 -"), "잔액은 0 밑으로 안 감 · 출금 문구")
	# 벤치 먹이 봉투: 종류별 묶음
	var bench: Dictionary = GS.get_bench_bait_model()
	_check(bench.groups.size() == 3 and bench.groups[0].bait_id == "bread_white" and bench.groups[0].count == 2 and bench.groups[0].count_text == "×2" and bench.groups[1].count == 2, "벤치: 종류별 묶음 ×N")
	_check(GS.select_bench_bait("feed_tuna") and GS.selected_bag_idx == 1 and GS.get_bench_bait_model().selected_bait_id == "feed_tuna", "벤치 클릭 → 그 종류 선택")
	_check(not GS.select_bench_bait("cheese_block"), "없는 종류는 선택 안 됨")
	# 같은 종류 먼저 소진: 1번 참치를 던진 것으로 표시 → 다음 선택은 4번 참치
	GS.thrown_mask[1] = true
	_check(GS._ensure_valid_selected_idx() == 4, "고른 종류를 다 쓸 때까지 같은 종류 먼저")
	GS.thrown_mask[4] = true
	_check(GS._ensure_valid_selected_idx() == 0, "다 쓰면 다음 종류로")
	_check(GS.get_bench_bait_model().groups.size() == 2, "다 쓴 종류는 봉투에서 빠짐")
	# 공원 HUD 달성 도장
	GS._init_empty_army()
	GS.add_creature("pigeon_base", 18.0)
	_check(not GS.get_park_hud_model().goal_reached, "목표 미달 → 도장 없음")
	GS.add_creature("pigeon_base", 1.0)
	_check(GS.get_park_hud_model().goal_reached and GS.get_park_hud_model().has("bench"), "목표 19 도달 → 달성 도장")
	# 동네생활 (ADR-038)
	_test_community()
	# 나의 구구
	GS.equipped["hat"] = "hat_baker"
	GS.equipped["acc1"] = "acc_phone"
	GS.add_creature("pigeon_emperor", 1.0)
	var my: Dictionary = GS.get_my_gugu_model()
	_check(my.profile_text == "김구구 · 한울시 구포구 302호" and my.equips.size() == 5 and my.equips[1].empty and my.equips[3].slot_label == "소지품 1", "나의 구구: 프로필 · 장비 5칸")
	_check(my.has_uniques and my.uniques[0].id == "pigeon_emperor" and my.uniques[0].aura != "" and not my.uniques[0].aura.begins_with("유일"), "합류한 유일 오라")
	# 택배 비교
	GS.phase = GS.Phase.HOME_PREP
	GS.unboxed_equips.clear()
	GS.unboxed_equips.append("hat_chick")
	GS.unboxed_equips.append("acc_bell")
	var cmp: Dictionary = GS.get_unboxed_compare_model(0)
	_check(cmp.new.equip_id == "hat_chick" and cmp.current[0].equip_id == "hat_baker" and cmp.use_text == "사용하기 (교체 장착 · 기존 폐기)" and cmp.warn_text != "", "택배 비교: 모자 교체 경고")
	var cmp2: Dictionary = GS.get_unboxed_compare_model(1)
	_check(not cmp2.needs_acc_choice and cmp2.current[0].slot_key == "acc2" and cmp2.current[0].empty and cmp2.use_text == "사용하기 (장착)", "소지품 빈 칸 있으면 고를 필요 없음")
	GS.equipped["acc2"] = "acc_coin"
	_check(GS.get_unboxed_compare_model(1).needs_acc_choice and GS.get_unboxed_compare_model(1).current.size() == 2, "소지품 2칸 다 차면 바꿀 칸 선택")
	_check(GS.get_unboxed_compare_model(5).is_empty(), "잘못된 번호는 빈 모델")
	GS.pending_parcels.clear()
	GS.pending_parcels.append({"kind": "bait", "id": "bread_salt", "source": "동네마트", "label": "x"})
	var box: Dictionary = GS.get_parcel_box_model()
	_check(box.visible and box.badge == 1 and box.unboxed_waiting == 2, "책상 택배상자 배지")
	# 노트북 3탭 · 포스트잇
	GS.deadline_idx = 0
	GS.day_in_cycle = 2
	var lap: Dictionary = GS.get_laptop_model()
	_check(lap.tabs.size() == 2 and lap.default_tab == "wiki" and lap.tabs[1].id == "minwon" and lap.parcel_box_visible, "노트북 GG 2탭")
	_check(lap.postit_lines[0] == "1차 마감 D-1" and lap.postit_lines[2] == "목표 19마리", "베젤 포스트잇 (%s)" % str(lap.postit_lines))
	# 생물위키
	GS.discovered = {"pigeon_base": true, "pigeon_emperor": true}
	var wk: Dictionary = GS.get_wiki_model()
	_check(wk.cards.size() == 30 and wk.columns == 5 and wk.progress_text == "2 / 30종" and wk.filters.size() == 6 and wk.filters[5].label == "유일 6대장", "생물위키 30종 · 필터 6개")
	var wu: Dictionary = GS.get_wiki_model(4)
	_check(wu.cards.size() == 6 and wu.filters[5].found == 1, "유일 6대장 필터")
	var hidden_ok: bool = true
	for c in wk.cards:
		if not c.discovered and (c.name != "???" or c.sell_price_text != ""):
			hidden_ok = false
	_check(hidden_ok, "못 만난 생물은 이름 숨김")
	# 민원24
	GS.stamps = 4
	var mw: Dictionary = GS.get_minwon_model()
	_check(mw.rows.size() == IncData.META_UPGRADES.size() and mw.rows[0].cost_text == "도장 4개" and mw.rows[0].can_apply and mw.stamps_text == "보유 도장 4개", "민원24 행")
	_check(IncData.get_meta_def("meta_police").is_empty() and mw.rows.size() == 5, "민원24 5종 (순경 인맥 폐지)")
	GS.meta_levels = {"meta_bag": 2}
	var bagrow: Dictionary = GS.get_minwon_model().rows.filter(func(r): return r.id == "meta_bag")[0]
	_check(bagrow.is_max and bagrow.cost_text == "" and not bagrow.can_apply, "MAX → 승인완료")
	GS.meta_levels = {}
	_check(not _has_emoji([GS.get_bank_banner_model(), GS.get_bench_bait_model(), GS.get_community_model(), GS.get_my_gugu_model(), GS.get_parcel_box_model(), GS.get_unboxed_compare_model(0), GS.get_wiki_model(), GS.get_minwon_model(), GS.get_laptop_model()]), "새 뷰모델 이모지 없음")
	GS.unboxed_equips.clear()
	GS.pending_parcels.clear()
	GS.equipped = {"hat": "", "top": "", "bag": "", "acc1": "", "acc2": ""}


## ADR-038: CSV 50행 · 하루 목록 고정 · 무료나눔/동네소식 각 1건 잠금 · 302호에서 입고/판정/문자 · 저장
func _test_community() -> void:
	var posts: Array = IncData.community_posts()
	_check(posts.size() == 50 and posts[0].has("id") and posts[0].id == "share_bread_01", "CSV 50행 (BOM 제거)")
	_check(FileAccess.get_md5(IncData.COMMUNITY_CSV) == FileAccess.get_md5("res://docs/data/community_posts.csv"), "assets/data CSV = docs/data 원본 (다르면 원본을 복사)")
	var data_ok: bool = true
	for p in posts:
		if p.reward_type == "bait":
			data_ok = data_ok and str(IncData.get_bait(p.reward_id).get("id", "")) == p.reward_id
		data_ok = data_ok and ((p.category == "chat") == (p.action_label == ""))
	_check(data_ok, "보상 먹이 ID · 버튼 문구")
	_check(["snack_chips", "snack_popcorn", "feed_tuna"].map(func(id): return IncData.get_bait(id).name) == ["감자칩 통", "롱 강냉이", "참치캔 묶음"], "보상 3종 표시명 통일 (THREAD-026)")
	# 광장 동물 크기: 모두 몸길이 표 하나에서 나온다
	for c in IncData.CREATURES:
		_check(ToonFactory.BODY_CM.has(c.id), "광장 크기 표에 있음 (%s)" % c.id)
	_check(is_equal_approx(ToonFactory.world_scale("pigeon_base", .5), .5), "비둘기 크기 = 무리 크기")
	_check(ToonFactory.world_scale("sparrow_owl", .5) < .5 and ToonFactory.world_scale("pigeon_emperor", .5) < .75, "희귀 새도 실제 크기 비율")
	var photos: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/bait_photos/sources.json"))
	for b in IncData.BAITS:
		_check(photos.get(b.id, "") == FileAccess.get_md5("res://assets/models/baits/%s.glb" % b.id) and ModelPhoto.bait(b.id) is CompressedTexture2D,
			"먹이 사진 최신 (%s) — 모델을 바꾸면 tools/bake_bait_photos.gd 실행" % b.id)
	GS.phase = GS.Phase.PHONE_MARKET
	GS.market_exit_pending = false
	GS.pantry_baits.clear()
	GS.home_sms.clear()
	var news_sizes: Dictionary = {}
	var shape_ok: bool = true
	for day in range(2, 40):
		GS.total_day = day
		var groups: Array = GS.get_community_model("share").posts.map(func(p): return p.group)
		shape_ok = shape_ok and groups == ["bread", "snack", "feed"]
		news_sizes[GS.get_community_model("news").posts.size()] = true
	_check(shape_ok, "매일 무료나눔 빵·과자·사료 1건씩")
	_check(news_sizes.keys() == [3], "동네소식 매일 3건 (ADR-039)")
	_test_community_feed()
	GS.total_day = 2
	var cm: Dictionary = GS.get_community_model()
	_check(cm.categories.map(func(c): return c.id) == ["all", "share", "news", "chat"] and GS.get_community_model().posts == cm.posts, "칩 4종 · 같은 날 같은 목록")
	var share: Array = GS.get_community_model("share").posts
	_check(GS.claim_community_post(share[1].id) and GS.pending_free_bait == "snack_shrimp", "무료나눔 신청")
	_check(not GS.claim_community_post(share[0].id) and not GS.claim_community_post(share[1].id), "하루 1건")
	share = GS.get_community_model("share").posts
	_check(share.map(func(p): return p.action_text) == ["오늘 나눔 마감", "신청 완료", "오늘 나눔 마감"], "신청 완료 · 나머지 마감")
	_check(GS.pantry_baits.is_empty(), "마켓에서는 아직 받지 않음")
	var news: Array = GS.get_community_model("news").posts
	_check(GS.claim_community_post(news[0].id) and GS.pending_news_event_id == news[0].id and not GS.claim_community_post(news[1].id), "동네소식 하루 1건")
	_check(GS.get_community_model("news").posts[1].action_text == "오늘 응모 마감", "나머지 소식 마감")
	_check(not GS.claim_community_post("chat_01") and not GS.claim_community_post("nope"), "잡담·없는 글은 신청 불가")
	# 확률 판정: 당첨률이 CSV와 맞고, 당첨=입고/입금 · 꽝=문자만
	GS.pending_free_bait = ""
	for id in ["news_01", "news_02"]:
		var wins: int = 0
		var pay_ok: bool = true
		for _i in 1500:
			GS.pantry_baits.clear()
			GS.home_sms.clear()
			var before: int = GS.money
			GS.pending_news_event_id = id
			GS._deliver_community_rewards()
			var sms: Dictionary = GS.home_sms[0]
			var got: bool = GS.pantry_baits == ["bread_salt"] if id == "news_01" else GS.money == before + 1000
			wins += int(sms.won)
			pay_ok = pay_ok and got == sms.won and GS.pending_news_event_id == "" and (sms.chip != "") == sms.won
		_check(pay_ok and absf(wins / 1500.0 - 0.5) < 0.06, "%s 당첨 보상 · 당첨률 %.2f" % [id, wins / 1500.0])
	# 302호 복귀: 신청 1건 → 창고 +1 · 문자, 한 번만
	GS.pantry_baits.clear()
	GS.pending_share_id = share[1].id
	GS.pending_free_bait = "snack_shrimp"
	GS._enter_home_prep()
	_check(GS.pantry_baits == ["snack_shrimp"] and GS.home_sms.size() == 1 and GS.home_sms[0].chip == "창고 자동 입고: 새우깡 +1", "302호: 창고 입고 · 문자")
	GS._deliver_community_rewards()
	_check(GS.pantry_baits.size() == 1 and GS.pending_free_bait == "", "중복 입고 없음")
	# 저장 → 불러오기: 안 읽은 문자와 신청 상태 유지
	var was_saving: bool = GS.save_enabled
	GS.save_enabled = true
	GS.pending_news_event_id = "news_03"
	GS.save_game()
	GS.home_sms.clear()
	GS.pending_news_event_id = ""
	_check(GS.load_game() and GS.home_sms.size() == 1 and GS.pending_news_event_id == "news_03", "문자 · 응모 저장/복원")
	GS.save_enabled = was_saving
	GS.read_home_sms()
	_check(GS.home_sms.is_empty(), "문자 읽음")
	_test_sms_and_bag()
	GS.pending_news_event_id = ""
	# 공감
	var row: Dictionary = GS.get_community_model().posts[0]
	_check(GS.toggle_community_like(row.id) and GS.get_community_model().posts[0].likes == row.likes + 1, "공감 +1")
	_check(not GS.toggle_community_like(row.id) and GS.get_community_model().posts[0].likes == row.likes, "공감 취소")
	GS.pantry_baits.clear()

## 동네생활 피드: 자연스러운 섞임 · 군집 규모별 잡담 · 판매해도 그날 목록은 그대로
func _test_community_feed() -> void:
	var army_was: Dictionary = GS.army_counts.duplicate()
	var need: Dictionary = {}
	for p in IncData.community_posts():
		need[p.id] = int(p.get("min_army", 0))
	var mixed: bool = true
	var gated: bool = true
	var orders: Dictionary = {}
	var big_seen: bool = false
	for army in [0, 60, 100000000]:
		GS.army_counts.clear()
		GS.army_counts["pigeon_base"] = army
		for day in range(2, 40):
			GS.total_day = day
			GS._community_army_day = 0
			var posts: Array = GS.get_community_model().posts
			var cats: Array = posts.map(func(p): return p.category)
			orders["".join(cats)] = true
			mixed = mixed and cats.count("share") == 3 and cats.count("news") == 3 and cats.count("chat") == 4
			for i in range(2, cats.size()):
				mixed = mixed and not (cats[i] == cats[i - 1] and cats[i] == cats[i - 2])
			for p in posts:
				gated = gated and need[p.id] <= army
				big_seen = big_seen or need[p.id] >= 1000
	_check(mixed and orders.size() > 20, "전체 탭 3·3·4건, 같은 종류 3연속 없음 (순서 %d가지)" % orders.size())
	_check(gated and big_seen, "잡담은 군집 규모에 맞는 글만")
	GS.total_day = 12
	GS._community_army_day = 0
	var ids: Array = GS.get_community_model().posts.map(func(p): return p.id)
	GS.army_counts["pigeon_base"] = 1
	_check(GS.get_community_model().posts.map(func(p): return p.id) == ids, "마켓에서 팔아도 그날 목록 유지")
	GS.army_counts = army_was
	GS._community_army_day = 0

## 문자함 보관 · 발신자별 대화 · 잠들기 전 가방 확인 · 타이틀로 나가기
func _test_sms_and_bag() -> void:
	GS.home_sms.clear()
	GS.sms_log.clear()
	GS.total_day = 5
	GS.home_sms.append({"kind": "news", "sender": "구포 베이커리", "won": false, "text": "a", "chip": "", "day": 5})
	_check(GS.get_sms_threads().size() == 1 and GS.get_sms_threads()[0].unread, "새 문자 = 안 읽음 대화")
	GS.read_home_sms()
	GS.total_day = 7
	GS.home_sms.append({"kind": "news", "sender": "구포 베이커리", "won": true, "text": "b", "chip": "c", "day": 7})
	var t: Array = GS.get_sms_threads()
	_check(t.size() == 1 and t[0].messages.size() == 2 and t[0].messages.map(func(m): return m.when) == ["방금 전", "2일 전"], "같은 발신자는 한 대화 · 최신순")
	for i in 40:
		GS.home_sms.append({"kind": "news", "sender": "x%d" % i, "won": false, "text": "a", "chip": "", "day": 7})
	GS.read_home_sms()
	_check(GS.home_sms.is_empty() and GS.sms_log.size() == 24, "지난 문자 24통까지 보관")
	var was_saving: bool = GS.save_enabled
	GS.save_enabled = true
	GS.save_game()
	GS.sms_log.clear()
	_check(GS.load_game() and GS.sms_log.size() == 24, "지난 문자 저장/복원")
	GS.save_enabled = was_saving
	GS.sms_log.clear()
	var cap_was: int = GS.base_bag_capacity
	GS.base_bag_capacity = 5
	GS.bag_baits.clear()
	GS.pantry_baits.clear()
	_check(not GS.can_pack_more_baits(), "창고가 비면 묻지 않음")
	GS.pantry_baits.append("bread_baguette")
	_check(GS.can_pack_more_baits(), "담을 먹이가 있으면 묻는다")
	GS.bag_baits.assign(["bread_white", "bread_white", "bread_white"])
	_check(not GS.can_pack_more_baits(), "남은 칸보다 큰 먹이뿐이면 묻지 않음")
	GS.base_bag_capacity = cap_was
	GS.bag_baits.clear()
	GS.pantry_baits.clear()

## ADR-024 · THREAD-014 확정: IncData 원본 데이터(문구·icon)까지 OS 컬러 이모지 0개
func _test_no_emoji_data() -> void:
	_check(not _has_emoji([IncData.CREATURES, IncData.BAITS, IncData.EQUIPMENTS, IncData.EVENTS, IncData.DEADLINES, IncData.META_UPGRADES, IncData.FAMILY_META, IncData.SLOT_NAMES, IncData.community_posts()]), "IncData 데이터 이모지 없음")
	var has_icon: bool = false
	for arr in [IncData.CREATURES, IncData.BAITS, IncData.EQUIPMENTS, IncData.EVENTS, IncData.META_UPGRADES]:
		for d in arr:
			if d.has("icon"):
				has_icon = true
	_check(not has_icon, "icon 필드 제거")
	# 투척 결과 문구 · 택배 라벨도 이모지 없음
	_fresh_park_day(["bread_white", "snack_shrimp", "feed_tuna", "bread_salt"])
	var heads: Array = []
	var cb := func(_bd, evs): heads.append(evs)
	GS.bait_throw_resolved.connect(cb)
	for _i in 4:
		var ctx: Dictionary = GS.begin_park_throw()
		if ctx.is_empty():
			break
		GS.resolve_park_throw(ctx)
	GS.bait_throw_resolved.disconnect(cb)
	_check(heads.size() == 4 and not _has_emoji(heads), "투척 이벤트 문구 이모지 없음 (%d회)" % heads.size())
	_check(not _has_emoji(GS.pending_parcels) and not _has_emoji(GS.pending_cat_gifts), "택배·고양이 보은 라벨 이모지 없음")
