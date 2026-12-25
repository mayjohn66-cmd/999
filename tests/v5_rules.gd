extends SceneTree
## v5.5 규칙 시험 (ADR-042 ~ ADR-044)
##   HOME=$(mktemp -d) godot --headless --path . -s res://tests/v5_rules.gd
## 마지막 줄이 V5_RULES_OK면 통과.

var GS: Node
var _fails := 0
var _checks := 0

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL: ", label)

func _initialize() -> void:
	_run.call_deferred()

func _fresh() -> void:
	GS.reset_run()
	GS.title_active = false
	GS.title_transitioning = false

func _throw() -> Dictionary:
	return GS.resolve_throw(GS.begin_throw())

func _sum(list: Array) -> int:
	var n := 0
	for v: int in list:
		n += v
	return n

func _run() -> void:
	await process_frame
	GS = root.get_node("GameState")
	GS.set_process(false)
	GS.settings_save_enabled = false
	GS._rng.seed = 7
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.SAVE_PATH))
	_test_tables()
	_test_numbers()
	_test_throw()
	await _test_late_throw()
	_test_shop()
	_test_milestones()
	_test_helpers()
	_test_bonuses()
	_test_collectors()
	_test_strays()
	_test_save()
	await _test_title()
	_test_settings()
	_test_community()
	print("%d개 확인, %d개 실패" % [_checks, _fails])
	print("V5_RULES_OK" if _fails == 0 else "V5_RULES_FAIL")
	quit(0 if _fails == 0 else 1)

func _test_tables() -> void:
	_check(IncData.BAITS.size() == 18, "먹이 18종")
	_check(IncData.EQUIPMENTS.size() == 20, "장비 20종")
	_check(IncData.MILESTONES.size() == 9 and IncData.MILESTONES[8].at == 1_000_000_000, "마일스톤 9개, 끝은 10억")
	_check(IncData.COLLECTORS.size() == 9, "도감 9종")
	var last := 0
	for m in IncData.MILESTONES:
		_check(m.at > last, "마일스톤은 커진다")
		last = m.at
	for bait in IncData.BAITS:
		_check(int(bait.clicks) % int(bait.size) == 0, bait.id + ": 남는 조각 없음")
		_check(_sum(bait.mix) == 10, bait.id + ": 새 비율 합 10")
		_check(ResourceLoader.exists("res://assets/models/baits/%s.glb" % bait.id) or not _bait_file(bait.id).is_empty(), bait.id + ": 모델 있음")
		_check(not IncData.main_birds(bait).is_empty(), bait.id + ": 주로 오는 새")
	var ids := {}
	for row: Dictionary in IncData.BAITS + IncData.HELPERS + IncData.UPGRADES + IncData.EQUIPMENTS + IncData.COLLECTORS:
		_check(not ids.has(row.id), "id 겹침 없음: " + row.id)
		ids[row.id] = true
	# 옛 규칙은 상태에 남아 있지 않다
	for gone in ["phase", "day", "warnings", "deadline_index", "army", "days_left", "game_over"]:
		_check(not gone in GS, "없앤 규칙: " + gone)

func _bait_file(id: String) -> String:
	for f in DirAccess.get_files_at("res://assets/models/baits"):
		if f.contains(id.get_slice("_", 1)):
			return f
	return ""

func _test_numbers() -> void:
	for pair in [[0, "0"], [9999, "9,999"], [10000, "1만"], [12999, "1.2만"], [99999, "9.9만"], [1234567, "123만"],
			[99_999_999, "9,999만"], [100_000_000, "1억"], [250_000_000, "2.5억"], [999_999_999, "9.9억"], [1_000_000_000, "10억"],
			[3_000_000_000_000, "3조"], [12_345_678_900_000_000, "1.2경"]]:
		_check(IncData.fmt_num(pair[0]) == pair[1], "숫자 %d → %s (나온 값 %s)" % [pair[0], pair[1], IncData.fmt_num(pair[0])])
	_check(IncData.fmt_won(1234567) == "₩1,234,567", "원화 표기")
	_check(IncData.fmt_won_short(1234567) == "₩123만", "짧은 원화 표기")

func _test_throw() -> void:
	_fresh()
	_check(GS.stock_of("bread_white") == 10 and GS.money == 0 and GS.birds_total() == 0, "처음에는 식빵 10번")
	var ctx: Dictionary = GS.begin_throw()
	_check(GS.stock_of("bread_white") == 9 and GS.throw_locked, "던지면 하나 줄고 손이 잠긴다")
	_check(GS.begin_throw().is_empty(), "던지는 동안 또 던질 수 없다")
	var got := {}
	GS.throw_resolved.connect(func(_c: Dictionary, r: Dictionary) -> void: got["r"] = r, CONNECT_ONE_SHOT)
	var result: Dictionary = GS.resolve_throw(ctx)
	_check(result.birds >= 5 and GS.birds_total() == result.birds and got.get("r") == result, "새가 5마리 넘게 온다")
	_check(_sum(result.coins) == 100 and GS.money == 0 and GS.ground_value == 100, "돈은 바닥에 떨어진다")
	_check(not GS.throw_locked, "정산하면 손이 풀린다")
	_check(GS.resolve_throw(ctx).is_empty() and GS.birds_total() == result.birds, "두 번 정산되지 않는다")
	GS.collect(100)
	_check(GS.money == 100 and GS.ground_value == 0 and GS.count("coins") == 1, "주우면 돈이 된다")
	for i in 9:
		_throw()
	_check(GS.stock_total() == 0 and not GS.can_throw() and GS.begin_throw().is_empty(), "먹이가 없으면 던질 수 없다")
	_check(GS.count("throws") == 10 and GS.count("bread") == 10, "던진 횟수")
	# 돈과 먹이가 모두 0이어도 뒤지면 다시 시작한다
	GS.money = 0
	var found := 0
	var tries := 0
	while GS.money < 400:
		found = GS.rummage()
		tries += 1
		_check(found >= 100 and found <= 500, "뒤지면 ₩100~500")
	_check(tries <= 4 and GS.buy_bait("bread_white") and GS.can_throw(), "식빵을 다시 산다")
	# 손이 먼저 풀리고 새는 나중에 먹는다: 두 번 날아가는 중에도 각각 한 번씩 정산
	_fresh()
	var a: Dictionary = GS.begin_throw()
	GS.unlock_throw(a.throw_id)
	var b: Dictionary = GS.begin_throw()
	_check(not b.is_empty() and a.throw_id != b.throw_id, "날아가는 중에 다음 것을 던진다")
	GS.resolve_throw(a)
	_check(GS.throw_locked, "앞의 정산이 뒤의 손을 풀지 않는다")
	GS.resolve_throw(b)
	_check(GS.birds_total() >= 10, "둘 다 정산")

func _test_late_throw() -> void:
	_fresh()
	GS.throw_failsafe_sec = .05
	_check(not GS.begin_throw().is_empty(), "던진다")
	await create_timer(.12).timeout
	_check(GS.birds_total() >= 5 and not GS.throw_locked, "연출이 멈춰도 저절로 정산")
	GS.throw_failsafe_sec = 1e9

func _test_shop() -> void:
	_fresh()
	GS.money = 100_000
	_check(not GS.buy_bait("bread_morning") and GS.money == 100_000, "잠긴 먹이는 못 산다")
	GS.stage = 5
	_check(GS.buy_bait("bread_baguette", 2) and GS.stock_of("bread_baguette") == 24, "바게트 두 묶음 = 24번")
	_check(GS.money == 100_000 - 8400, "값이 빠진다")
	_check(GS.select_bait("bread_baguette") and GS.selected_bait == "bread_baguette", "먹이 고르기")
	var seen: Array = []
	for i in 6:
		var ctx: Dictionary = GS.begin_throw()
		seen.append([ctx.portion, ctx.portions])
		GS.resolve_throw(ctx)
	_check(seen == [[0, 3], [1, 3], [2, 3], [0, 3], [1, 3], [2, 3]], "바게트 하나를 세 번에 나눠 던진다 " + str(seen))
	GS.select_step(1)
	_check(GS.selected_bait == "bread_white", "바퀴로 다음 먹이")
	for i in 10:
		_throw()
	_check(GS.selected_bait == "bread_baguette", "다 쓰면 남은 먹이로 넘어간다")
	GS.equips["bag_costco"] = true
	_check(GS.bait_price("bread_white") == 360, "창고마트 장바구니: 10% 할인")
	GS.equips["bag_plastic"] = true
	_check(GS.bait_clicks("bread_white") == 11 and GS.bait_clicks("bread_baguette") == 15, "덤은 조각이 남지 않게 올린다")

func _test_milestones() -> void:
	_fresh()
	var stages: Array = []
	var goals := [0]
	var on_stage := func(n: int) -> void: stages.append(n)
	var on_goal := func() -> void: goals[0] += 1
	GS.milestone_reached.connect(on_stage)
	GS.goal_reached.connect(on_goal)
	_check(is_equal_approx(GS.hype(), 1.0), "처음 배율 1")
	GS.add_birds({"pigeon": 49})
	_check(GS.stage == 0, "49마리는 아직")
	GS.add_birds({"sparrow": 1})
	_check(GS.stage == 1 and is_equal_approx(GS.hype(), 3.0), "50마리에서 첫 마일스톤")
	GS.add_birds({"pigeon": 60_000})
	_check(stages == [1, 2, 3, 4], "여러 개를 한꺼번에 지나도 하나씩 알린다")
	GS.add_birds({"pigeon": 1_000_000_000})
	_check(GS.stage == 9 and goals[0] == 1 and not GS.ending_seen, "10억 마리에서 엔딩을 부른다")
	GS.note_ending()
	_check(GS.ending_seen, "엔딩은 끝까지 봐야 본 것으로 남는다")
	GS.add_birds({"crow": 5_000_000_000})
	_check(goals[0] == 1 and GS.birds_total() > 6_000_000_000, "무한 모드로 계속 는다")
	_check(is_equal_approx(GS.hype(), 1_000_000.0), "10억 뒤 배율")
	GS.milestone_reached.disconnect(on_stage)
	GS.goal_reached.disconnect(on_goal)

func _test_helpers() -> void:
	_fresh()
	GS.money = 10_000_000
	_check(not GS.helper_open("rat_base") and not GS.buy_helper("rat_base"), "쥐는 50마리부터")
	GS.stage = 5
	_check(GS.buy_helper("rat_base") and GS.helper_level("rat_base") == 1 and GS.money == 10_000_000 - 1200, "시궁쥐를 데려온다")
	_check(GS.helper_price("rat_base") == 2100, "다음 단계는 1.75배")
	var before: int = GS.stock_total()
	var ctx: Dictionary = GS.helper_throw("rat_base")
	var result: Dictionary = GS.resolve_throw(ctx)
	_check(result.birds >= 2 and GS.stock_total() == before and _sum(result.coins) == 50, "쥐는 공짜 먹이로 절반만큼 부른다")
	_check(GS.helper_throw("rat_chef").is_empty() and GS.helper_throw("cat_base").is_empty(), "없는 쥐와 고양이는 던지지 않는다")
	_check(is_equal_approx(GS.helper_interval("rat_base"), 3.0), "3초마다")
	GS.collectors["capybara"] = 1
	_check(is_equal_approx(GS.helper_interval("rat_base"), 1.5), "카피바라: 2배 빨리")
	GS.buy_helper("cat_calico")
	var fever := [0]
	var on_fever := func(m: float, _s: float) -> void: fever[0] = maxf(fever[0], m)
	GS.fever_changed.connect(on_fever)
	for i in 61:
		GS.advance(1.0)
	_check(is_equal_approx(fever[0], 3.0) and is_equal_approx(GS.fever_mult(), 3.0), "삼색냥: 1분마다 3배")
	for i in 12:
		GS.advance(1.0)
	_check(is_equal_approx(GS.fever_mult(), 1.0), "3배는 끝난다")
	GS.fever_changed.disconnect(on_fever)
	GS.paused = true
	var clock: float = GS.play_seconds
	GS.advance(5.0)
	_check(is_equal_approx(clock, GS.play_seconds), "메뉴에서는 시간이 멈춘다")

func _test_bonuses() -> void:
	_fresh()
	GS.money = 100_000_000
	var one: int = 0
	for i in 5:
		_check(GS.buy_upgrade("handful"), "한 움큼 크게 %d단계" % (i + 1))
	_check(not GS.buy_upgrade("handful"), "강화는 끝이 있다")
	one = _throw().birds
	_check(one >= 11, "5단계면 2.25배 (%d)" % one)
	_check(is_equal_approx(GS.pick_radius(), 1.35), "처음 줍는 거리")
	GS.buy_upgrade("magnet")
	_check(is_equal_approx(GS.pick_radius(), 2.15), "동전 자석")
	for def in IncData.EQUIPMENTS:
		_check(GS.buy_equip(def.id) and not GS.buy_equip(def.id), def.id + ": 한 번만 산다")
		for key: String in def.fx:
			_check(GS.fx(key) > 0.0, def.id + ": 보너스가 켜진다")
	_check(is_equal_approx(GS.species_mult("pigeon"), 1.1) and is_equal_approx(GS.species_mult("crow"), 1.2), "모자 보너스")
	_check(is_equal_approx(GS.fx("extra"), .3), "보너스는 쌓인다")
	_check(GS.call_cooldown() < 7.0, "머리띠: 쭈쭈쭈를 자주")

func _test_collectors() -> void:
	var order: Array = []
	var on_visit := func(id: String) -> void: order.append(id)
	GS.collector_arrived.connect(on_visit)
	_fresh()
	GS.stock["bread_white"] = 200
	for i in 99:
		_throw()
	_check(not GS.has_collector("hen"), "빵 99번은 아직")
	_throw()
	_check(GS.has_collector("hen") and is_equal_approx(GS.species_mult("pigeon"), 1.5), "빵 100번: 토종닭")
	_fresh()
	order.clear()
	GS.add_birds({"sparrow": 1000})
	_check(order == ["bushtit"], "참새 1,000: 뱁새")
	GS.add_birds({"sparrow": 49_000})
	_check(order == ["bushtit", "owl"], "참새 5만: 소쩍새")
	var owl: Dictionary = GS.resolve_throw(GS.begin_throw())
	_check(owl.by.sparrow > owl.by.pigeon, "소쩍새: 참새가 따라온다")
	GS.add_birds({"seagull": 5000})
	_check(not GS.has_collector("penguin") or GS.stage >= 6, "펭귄은 참치캔이 먼저")
	GS.add_birds({"crow": 5_000_000})
	_check(GS.has_collector("penguin") and is_equal_approx(GS.chain_chance(), .2), "펭귄")
	GS.add_birds({"pigeon": 100_000})
	_check(GS.has_collector("santa") and GS.skin_open("santa") and not GS.skin_on("santa"), "산타 비둘기: 스킨은 꺼진 채 열린다")
	GS.set_skin("santa", true)
	_check(GS.skin_on("santa"), "산타 모자 켜기")
	GS.collect(100_000)
	_check(GS.has_collector("eagle"), "번 돈 10만 원: 독수리")
	GS.money = 100_000_000
	for id in ["rat_base", "rat_hamster", "rat_shrew"]:
		_check(not GS.has_collector("capybara"), "쥐 셋 전에는 안 온다")
		GS.buy_helper(id)
	_check(GS.has_collector("capybara"), "쥐 셋: 카피바라")
	for id in ["cat_base", "cat_cheese", "cat_raccoon"]:
		GS.buy_helper(id)
	_check(not GS.has_collector("lucky"), "복고양이는 동전 1,000개도 있어야")
	var plain: float = GS.coin_mult()
	GS.collect(1000, 1000)
	_check(GS.has_collector("lucky") and is_equal_approx(GS.coin_mult(), plain * 2.0), "황금 복고양이: 2배")
	var uniq := {}
	for id: String in order:
		_check(not uniq.has(id), id + "는 한 번만 온다")
		uniq[id] = true
	GS.collector_arrived.disconnect(on_visit)

func _test_strays() -> void:
	_fresh()
	GS.stage = 1
	var def: Dictionary = GS.next_stray()
	_check(def.id == "rat_base", "처음 만나는 길동물은 시궁쥐")
	_check(GS.can_call(), "부를 수 있다")
	GS.note_call()
	_check(not GS.can_call(), "부른 뒤에는 잠깐 쉰다")
	GS.advance(10.0)
	_check(GS.can_call(), "다시 부를 수 있다")
	var need: int = GS.hearts_needed("rat_base")
	for i in need:
		var got: Dictionary = GS.pet_stray("rat_base")
		_check(_sum(got.coins) >= 100 and GS.fever_mult() >= 2.0, "선물과 짧은 피버")
		_check(got.joined == (i == need - 1), "정이 다 쌓이면 동료 %d/%d" % [i + 1, need])
	_check(GS.helper_level("rat_base") == 1, "돈 없이도 데려온다")

func _test_save() -> void:
	_fresh()
	GS.add_birds({"pigeon": 9_007_199_254_740_993, "sparrow": 7})
	GS.money = 9_007_199_254_740_995
	GS.money_earned = 9_007_199_254_740_997
	GS.stock = {"bread_white": 3, "bread_loaf": 5}
	GS.selected_bait = "bread_loaf"
	GS.helpers = {"rat_base": 4}
	GS.upgrades = {"coin": 2}
	GS.equips = {"hat_baker": true}
	GS.ground_value = 700
	GS.liked = {"a": true}
	GS.set_skin("santa", true)
	GS.save_enabled = true
	GS.save_game()
	_check(GS.has_saved_run and FileAccess.file_exists(GS.SAVE_PATH), "저장 파일")
	_check(not FileAccess.file_exists(GS.SAVE_PATH + ".tmp"), "임시 파일은 남지 않는다")
	GS.reset_run()
	_check(GS.load_game(), "불러오기")
	_check(int(GS.birds.pigeon) == 9_007_199_254_740_993 and GS.money == 9_007_199_254_740_995, "큰 수도 어긋나지 않는다")
	_check(GS.stock_of("bread_loaf") == 5 and GS.portion_of("bread_loaf") == 1 and GS.selected_bait == "bread_loaf", "먹이와 고른 먹이")
	_check(GS.helper_level("rat_base") == 4 and GS.upgrade_level("coin") == 2 and GS.has_equip("hat_baker") and GS.skin_on("santa"), "도우미 · 강화 · 장비 · 스킨")
	_check(GS.ground_value == 700 and GS.liked.has("a") and GS.stage == 9, "바닥 동전과 단계")
	_check(not GS.ending_seen, "엔딩을 못 보고 껐으면 다시 켰을 때 볼 수 있다")
	GS.note_ending()
	GS.reset_run()
	_check(GS.load_game() and GS.ending_seen, "본 엔딩은 다시 부르지 않는다")
	_fresh()
	GS.begin_throw()
	_check(GS.stock_of("bread_white") == 9 and int(GS.to_save().stock.bread_white) == 10, "날아가는 중에 꺼도 먹이를 잃지 않는다")
	var f := FileAccess.open(GS.SAVE_PATH, FileAccess.WRITE)
	f.store_string("{깨진 저장")
	f.close()
	_check(not GS.load_game(), "깨진 저장은 무시한다")
	GS.save_enabled = false

func _test_title() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.SAVE_PATH))
	GS.save_enabled = true
	GS.title_active = true
	GS.has_saved_run = false
	var seen: Array = []
	GS.title_pickup_started.connect(func() -> void: seen.append("pickup"), CONNECT_ONE_SHOT)
	GS.title_dismissed.connect(func() -> void: seen.append("play"), CONNECT_ONE_SHOT)
	_check(not GS.can_throw() and not GS.in_play(), "타이틀에서는 던지지 않는다")
	GS.start_new_game_from_title()
	_check(GS.title_opening_sms and GS.title_transitioning, "새 게임은 문자 장면부터")
	await process_frame
	await process_frame
	_check(seen == ["pickup", "play"] and GS.in_play() and GS.has_saved_run, "광장에서 시작하고 저장된다")
	GS.add_birds({"pigeon": 77})
	GS.return_to_title()
	_check(GS.title_active and GS.birds_total() == 0, "타이틀로")
	GS.continue_game_from_title()
	_check(not GS.title_opening_sms and GS.birds_total() == 77, "이어하기")
	await process_frame
	await process_frame
	_check(GS.in_play(), "이어하기로 시작")
	GS.save_enabled = false

func _test_settings() -> void:
	GS.set_setting("master_vol", 250)
	_check(GS.get_setting("master_vol") == 100, "설정 값은 범위 안")
	GS.set_setting("swarm_density", 0)
	_check(is_equal_approx(GS.get_swarm_density_scale(), .5), "새 떼 밀도")
	GS.reset_run()
	_check(GS.get_setting("swarm_density") == 0, "새 게임에도 설정은 남는다")

func _test_community() -> void:
	_fresh()
	var few: Array = GS.community_feed(999)
	GS.add_birds({"pigeon": 1_000_000})
	var many: Array = GS.community_feed(999)
	_check(few.size() > 5 and many.size() >= few.size(), "새가 늘면 글도 는다 (%d → %d)" % [few.size(), many.size()])
	_check(GS.toggle_like("x") and not GS.toggle_like("x"), "공감 켜고 끄기")
