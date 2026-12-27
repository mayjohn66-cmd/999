extends SceneTree
## v5.8 규칙 시험 (ADR-042 · 043 · 044 · 046 ~ 049)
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
	_test_tiers()
	_test_companions()
	_test_perks()
	_test_spec()
	_test_workers()
	_test_tools()
	_test_dispensers()
	_test_whistle()
	_test_strays()
	_test_save()
	_test_old_save()
	await _test_title()
	_test_settings()
	_test_community()
	print("%d개 확인, %d개 실패" % [_checks, _fails])
	print("V5_RULES_OK" if _fails == 0 else "V5_RULES_FAIL")
	quit(0 if _fails == 0 else 1)

func _test_tables() -> void:
	_check(IncData.BAITS.size() == 18, "먹이 18종")
	_check(IncData.tools().size() == 8 and IncData.TOOL_COINS.size() == 8 and IncData.TOOL_COIN_COUNT.size() == 8, "손 도구 8단계")
	_check(IncData.dispensers().size() == 4, "자동 살포기 4종")
	_check(IncData.MILESTONES.size() == 9 and IncData.MILESTONES[8].at == 1_000_000_000, "마일스톤 9개, 끝은 10억")
	var last := 0
	for m in IncData.MILESTONES:
		_check(m.at > last, "마일스톤은 커진다")
		last = m.at
	for bait in IncData.BAITS:
		_check(int(bait.clicks) % int(bait.size) == 0, bait.id + ": 남는 조각 없음")
		_check(ResourceLoader.exists("res://assets/models/baits/%s.glb" % bait.id) or not _bait_file(bait.id).is_empty(), bait.id + ": 모델 있음")
	var ids := {}
	for row: Dictionary in IncData.BAITS + IncData.upgrades() + IncData.tools() + IncData.dispensers() + IncData.companions():
		_check(not ids.has(row.id), "id 겹침 없음: " + row.id)
		ids[row.id] = true
	# 옛 규칙은 상태에 남아 있지 않다
	for gone in ["phase", "day", "warnings", "deadline_index", "army", "days_left", "game_over", "birds", "helpers", "collectors", "equips"]:
		_check(not gone in GS, "없앤 규칙: " + gone)

	# 게임이 읽는 표는 기획 원본의 사본이다
	for name in ["pigeon_tiers", "animal_companions", "player_upgrades", "spreader_tools", "auto_dispensers", "community_posts", "loading_tips"]:
		_check(FileAccess.get_file_as_string("res://assets/data/%s.csv" % name) == FileAccess.get_file_as_string("res://docs/data/%s.csv" % name), name + ".csv가 기획 원본과 같다")
	var tiers := IncData.tiers()
	_check(tiers.size() == 8 and tiers[0].at == 0 and tiers[7].worth == 10_000_000, "비둘기 8종")
	for i in 8:
		_check(tiers[i].index == i and tiers[i].worth == int(pow(10, i)), "%d번 비둘기는 %d마리를 대표한다" % [i, pow(10, i)])
		_check(i == 0 or tiers[i].tall > tiers[i-1].tall, "%s: 앞의 비둘기보다 크다 (%.2fm)" % [tiers[i].name, tiers[i].tall])
		_check(tiers[i].fx in ["matte", "matte_tint", "soft_gloss", "metallic_gold", "rainbow_cycle"], tiers[i].name + ": 아는 재질")
	var groups := {}
	for def in IncData.companions():
		groups[def.group] = int(groups.get(def.group, 0)) + 1
		_check(def.by == "pigeons_total" or GS.PROGRESS.has(def.by), def.id + ": 아는 조건 " + def.by)
		_check(def.need > 0 and def.value > 0.0 and def.name != "" and def.hint != "" and def.perk != "" and def.quip != "", def.id + ": 빈칸 없음")
	_check(groups == {"bird_synergy": 13, "rodent_auto": 6, "mammal_harvest": 9}, "동료 28종 (새 13, 쥐 6, 젖먹이 9)")
	_check(IncData.get_companion("raccoon_dog").hint == "비둘기 15,000마리 달성", "큰 수에 쉼표")
	for def in IncData.WORKERS:
		_check(not IncData.get_companion(def.id).is_empty(), def.id + ": 일하는 동료도 28종 안에 있다")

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
	_check(GS.stock_of("bread_white") == 10 and GS.money == 0 and GS.pigeons == 0, "처음에는 식빵 10번")
	var ctx: Dictionary = GS.begin_throw()
	_check(GS.stock_of("bread_white") == 9 and GS.throw_locked, "던지면 하나 줄고 손이 잠긴다")
	_check(GS.begin_throw().is_empty(), "던지는 동안 또 던질 수 없다")
	var got := {}
	GS.throw_resolved.connect(func(_c: Dictionary, r: Dictionary) -> void: got["r"] = r, CONNECT_ONE_SHOT)
	var result: Dictionary = GS.resolve_throw(ctx)
	_check(result.birds >= 5 and GS.pigeons == result.birds and got.get("r") == result, "비둘기가 5마리 넘게 온다")
	_check(_sum(result.coins) == 100 and GS.money == 0 and GS.ground_value == 100, "돈은 바닥에 떨어진다")
	_check(not GS.throw_locked, "정산하면 손이 풀린다")
	_check(GS.resolve_throw(ctx).is_empty() and GS.pigeons == result.birds, "두 번 정산되지 않는다")
	GS.collect(100)
	_check(GS.money == 100 and GS.ground_value == 0 and GS.count("picked") == 1, "주우면 돈이 된다")
	for i in 9:
		_throw()
	_check(GS.stock_total() == 0 and not GS.can_throw() and GS.begin_throw().is_empty(), "먹이가 없으면 던질 수 없다")
	_check(GS.count("throws") == 10, "던진 횟수")
	# 돈과 먹이가 모두 0이어도 뒤지면 다시 시작한다
	GS.money = 0
	var found := 0
	var tries := 0
	while GS.money < 400:
		found = GS.rummage()
		tries += 1
		_check(found >= 100 and found <= 500, "뒤지면 ₩100~500")
	_check(tries <= 4 and GS.buy_bait("bread_white") and GS.can_throw(), "식빵을 다시 산다")
	# 손이 먼저 풀리고 비둘기는 나중에 먹는다: 두 번 날아가는 중에도 각각 한 번씩 정산
	_fresh()
	var a: Dictionary = GS.begin_throw()
	GS.unlock_throw(a.throw_id)
	var b: Dictionary = GS.begin_throw()
	_check(not b.is_empty() and a.throw_id != b.throw_id, "날아가는 중에 다음 것을 던진다")
	GS.resolve_throw(a)
	_check(GS.throw_locked, "앞의 정산이 뒤의 손을 풀지 않는다")
	GS.resolve_throw(b)
	_check(GS.pigeons >= 10, "둘 다 정산")

func _test_late_throw() -> void:
	_fresh()
	GS.throw_failsafe_sec = .05
	_check(not GS.begin_throw().is_empty(), "던진다")
	await create_timer(.12).timeout
	_check(GS.pigeons >= 5 and not GS.throw_locked, "연출이 멈춰도 저절로 정산")
	GS.throw_failsafe_sec = 1e9

func _test_shop() -> void:
	_fresh()
	GS.money = 100_000
	_check(not GS.buy_bait("bread_morning") and GS.money == 100_000, "잠긴 먹이는 못 산다")
	GS.stage = 5
	_check(GS.buy_bait("bread_baguette", 2) and GS.stock_of("bread_baguette") == 24, "바게트 두 묶음 = 24번")
	_check(GS.money == 100_000 - 2400, "값이 빠진다")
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
	# 늦게 열리는 먹이일수록 비싸고, 한 번에 더 많은 비둘기와 동전을 준다
	for family in ["bread", "snack"]:
		var row: Array = IncData.BAITS.filter(func(b: Dictionary) -> bool: return b.family == family)
		for i in range(1, row.size()):
			_check(row[i].birds >= row[i-1].birds and row[i].coin >= row[i-1].coin and float(row[i].price) / row[i].clicks >= float(row[i-1].price) / row[i-1].clicks * .8, "%s: 앞의 먹이보다 좋다" % row[i].name)

func _test_milestones() -> void:
	_fresh()
	var stages: Array = []
	var goals := [0]
	var on_stage := func(n: int) -> void: stages.append(n)
	var on_goal := func() -> void: goals[0] += 1
	GS.milestone_reached.connect(on_stage)
	GS.goal_reached.connect(on_goal)
	GS.add_pigeons(49)
	_check(GS.stage == 0, "49마리는 아직")
	GS.add_pigeons(1)
	_check(GS.stage == 1, "50마리에서 첫 마일스톤")
	GS.add_pigeons(60_000)
	_check(stages == [1, 2, 3, 4], "여러 개를 한꺼번에 지나도 하나씩 알린다")
	GS.add_pigeons(1_000_000_000)
	_check(GS.stage == 9 and goals[0] == 1 and not GS.ending_seen, "10억 마리에서 엔딩을 부른다")
	GS.note_ending()
	_check(GS.ending_seen, "엔딩은 끝까지 봐야 본 것으로 남는다")
	GS.add_pigeons(5_000_000_000)
	_check(goals[0] == 1 and GS.pigeons > 6_000_000_000, "무한 모드로 계속 는다")
	GS.milestone_reached.disconnect(on_stage)
	GS.goal_reached.disconnect(on_goal)

func _test_tiers() -> void:
	_fresh()
	var got: Array = []
	var on_tier := func(i: int) -> void: got.append(i)
	GS.tier_unlocked.connect(on_tier)
	_check(IncData.top_tier(0) == 0 and IncData.top_tier(49) == 0 and IncData.top_tier(50) == 1 and IncData.top_tier(2_000_000_000) == 7, "마릿수와 가장 높은 색")
	GS.add_pigeons(49)
	_check(got.is_empty(), "49마리까지는 회색뿐")
	GS.add_pigeons(1)
	_check(got == [1], "50마리: 순백")
	GS.add_pigeons(1)
	_check(got == [1], "같은 색은 한 번만 알린다")
	GS.add_pigeons(5_000)
	_check(got == [1, 2, 3], "한꺼번에 늘어도 색마다 알린다")
	GS.add_pigeons(50_000_000)
	_check(got == [1, 2, 3, 4, 5, 6, 7], "5,000만: 무지개까지")
	GS.tier_unlocked.disconnect(on_tier)

func _test_companions() -> void:
	var order: Array = []
	var on_visit := func(id: String) -> void: order.append(id)
	GS.companion_unlocked.connect(on_visit)
	# 28종이 저마다 자기 조건에서, 한 번씩만 온다
	for def in IncData.companions():
		_fresh()
		order.clear()
		if def.by == "pigeons_total":
			GS.add_pigeons(def.need - 1)
		else:
			GS.counts[GS.PROGRESS[def.by]] = def.need - 1
			GS._check_companions()
		_check(not GS.has_companion(def.id) and GS.companion_progress(def.id) == def.need - 1, def.id + ": 하나 모자라면 오지 않는다")
		match def.by:
			"pigeons_total": GS.add_pigeons(1)
			"throws_total": _throw()
			"coins_picked": GS.collect(100)
			"whistle_count": GS.do_whistle()
			"rummage_count": GS.rummage()
		_check(GS.has_companion(def.id) and order.count(def.id) == 1, def.id + ": 조건을 채우면 온다")
		GS.add_pigeons(1)
		_check(order.count(def.id) == 1, def.id + "는 한 번만 온다")
	_fresh()
	order.clear()
	GS.collect(100, false)
	_check(GS.count("picked") == 0 and GS.money == 100, "동료가 물어 온 동전은 손수 주운 수가 아니다")
	GS.add_pigeons(2_000_000)
	_check(GS.companions.size() == 21, "비둘기 200만: 마릿수로 오는 21종 (%d)" % GS.companions.size())
	var gate := [0]
	var on_skin := func(_id: String) -> void: gate[0] += 1
	GS.companion_unlocked.disconnect(on_visit)
	_fresh()
	GS.skin_unlocked.connect(on_skin)
	GS.add_pigeons(99_999)
	_check(not GS.skin_open("santa") and gate[0] == 0, "산타 모자는 10만부터")
	GS.set_skin("santa", true)
	_check(not GS.skin_on("santa"), "잠긴 스킨은 못 쓴다")
	GS.add_pigeons(1)
	_check(GS.skin_open("santa") and gate[0] == 1 and not GS.skin_on("santa"), "꺼진 채로 열린다")
	GS.set_skin("santa", true)
	_check(GS.skin_on("santa"), "산타 모자 켜기")
	GS.skin_unlocked.disconnect(on_skin)

## 동료를 하나씩 데려다 놓고, 적힌 보너스만큼 정말 달라지는지 본다.
func _test_perks() -> void:
	for def in IncData.companions():
		_fresh()
		GS.stage = 5
		var level := {"rat": 1, "hamster": 1}
		GS.levels = level.duplicate()
		var before := _worth()
		GS._join(def.id)
		GS.levels.merge(level)
		var after := _worth()
		var want := {}
		match def.kind:
			"pigeon_gain_mult", "pigeons_per_piece_mult", "all_gain_mult": want = {"birds": def.value}
			"coin_value_mult", "all_coin_mult": want = {"coins": def.value, "rummage": def.value}
			"all_global_mult": want = {"birds": def.value, "coins": def.value, "rummage": def.value}
			"rummage_bonus_mult": want = {"rummage": def.value}
			"coin_drop_speed": want = {"drop": def.value}
			"whistle_fever_mult": want = {"fever": def.value}
			"whistle_radius_mult": want = {"radius": def.value}
			"harvest_speed_mult": want = {"fetch": def.value}
			"auto_throw_speed_mult": want = {"every": 1.0 / def.value}
			"auto_throw_pigeon_mult": want = {"auto_power": def.value}
			"bait_cost_discount": want = {"price": 1.0 - def.value}
			"tier_boost_chance": want = {"lucky": 1.0}
			"extra_bait_piece":
				want = {"hand": 1.0 + IncData.PIECE * def.value, "hand_pieces": 1.0 + def.value}
				if def.id == "hedgehog":
					var more: float = 1.0 + IncData.PIECE * def.value
					want.merge({"auto_power": more, "auto_pieces": 1.0 + def.value, "machine": more, "machine_pieces": 1.0 + def.value / 4.0})
			"auto_throw_interval", "auto_harvest_coin": pass
			_: _check(false, "%s: 효과가 없는 보너스 %s" % [def.id, def.kind])
		for key: String in before:
			var ratio: float = after[key] / before[key] if before[key] > 0.0 else 1.0 + after[key] - before[key]
			var expect: float = 1.0 + def.value if key == "lucky" and want.has(key) else want.get(key, 1.0)
			_check(is_equal_approx(ratio, expect), "%s: %s가 ×%.3f (나온 값 ×%.3f)" % [def.id, key, expect, ratio])
	# 다 모이면 곱해진다
	_fresh()
	for def in IncData.companions():
		GS._join(def.id)
	_check(absf(GS.bird_mult() - 51.4956) < .001, "비둘기 배율을 모두 곱하면 ×51.5 (%.4f)" % GS.bird_mult())
	_check(absf(GS.coin_mult() - 31.185) < .001, "동전 배율을 모두 곱하면 ×31.2 (%.4f)" % GS.coin_mult())
	# 부엉이: 열에 하나 반은 두 배로 온다
	_fresh()
	GS._join("horned_owl")
	GS.stock["bread_white"] = 5000
	var lucky := 0
	var birds := 0
	for i in 4000:
		var r: Dictionary = _throw()
		lucky += int(r.lucky)
		birds += int(r.birds)
		GS.pigeons = 0
		GS.stage = 0
		GS.counts = {}
		GS.companions = {"horned_owl": 1}
		GS._perks = {}
	_check(absf(lucky / 4000.0 - .15) < .025 and absf(birds / 20000.0 - 1.15) < .03, "부엉이: 15%% 확률로 두 배 (%.3f, ×%.3f)" % [lucky / 4000.0, birds / 20000.0])

## 내 스펙 열둘을 하나씩 키우며, 적힌 능력만 적힌 만큼 오르는지 본다 (ADR-047).
func _test_spec() -> void:
	var groups := {}
	for def in IncData.upgrades():
		groups[def.group_name] = int(groups.get(def.group_name, 0)) + 1
		_check(def.max > 0 and def.price > 0 and def.grow > 1.0 and def.step != 0.0 and def.text != "" and def.quip != "", def.id + ": 빈칸 없음")
	_check(groups == {"스텟": 4, "먹이": 4, "휘파람": 4}, "내 스펙 12종 (세 갈래에 넷씩)")
	# 능력 → [달라지는 값, 처음 값, 한 단계에 오르는 값]. 표의 숫자가 바뀌면 여기서 알려 준다.
	var changes := {
		"player_move_speed": ["walk", 4.2, .5], "coin_pickup_radius": ["reach", 1.35, .6],
		"rummage_coin_mult": ["rummage", 1.0, .4], "rummage_cooldown_mult": ["wait", 18.0, -1.8],
		"extra_throw_pieces": ["hand_pieces", 1.0, 1.0], "throw_cooldown_mult": ["pace", 1.0, -.08],
		"pigeons_per_piece_bonus": ["meal", 5.0, 1.0], "bait_stack_bonus": ["clicks", 10.0, 5.0],
		"whistle_radius": ["radius", 13.0, 3.5], "whistle_fever_mult": ["fever", 1.5, .25],
		"whistle_fever_duration": ["fever_time", 8.0, 1.5], "whistle_coin_mult": ["party", 1.0, .25],
	}
	for def in IncData.upgrades():
		_check(changes.has(def.stat), def.id + ": 아는 능력 " + def.stat)
		_fresh()
		GS.levels = {"rat": 1}
		var plain := _worth()
		var row: Array = changes[def.stat]
		_check(is_equal_approx(plain[row[0]], row[1]), "%s: 처음에는 %s (%s)" % [def.name, row[1], plain[row[0]]])
		GS.money = 1_000_000_000
		var spent := 0
		for level in range(1, def.max + 1):
			var price: int = GS.upgrade_price(def.id)
			_check(absf(price / (def.price * pow(def.grow, level - 1)) - 1.0) < .051, "%s %d단계 값 %d" % [def.name, level, price])
			var next: float = GS.ability(def.stat, level)
			_check(GS.buy_upgrade(def.id) and GS.upgrade_level(def.id) == level and is_equal_approx(GS.ability(def.stat), next), "%s: 미리 본 값 그대로 %d단계" % [def.name, level])
			spent += price
			var now := _worth()
			for key: String in now:
				var expect: float = plain[key]
				if key == row[0]:
					expect = row[1] + row[2] * level if def.stat != "throw_cooldown_mult" else 1.0 / (1.0 + row[2] * level)
				elif key == "hand" and def.stat == "extra_throw_pieces":
					expect = 1.0 + IncData.PIECE * level
				_check(is_equal_approx(now[key], expect), "%s %d단계: %s는 %.3f (나온 값 %.3f)" % [def.name, level, key, expect, now[key]])
		_check(GS.upgrade_maxed(def.id) and not GS.buy_upgrade(def.id) and GS.money == 1_000_000_000 - spent, def.name + ": 끝까지 키우면 더 사지 않는다")
	# 뒤지기: 다 키우면 평균 4.2배
	_fresh()
	GS.upgrades = {"upg_stat_rummage_luck": 8}
	var found := 0
	for i in 2000:
		found += GS.rummage()
		GS.counts = {}
		GS.companions = {}
		GS._perks = {}
	_check(absf(found / 2000.0 / 300.0 - 4.2) < .15, "눈썰미: 뒤져 나온 돈이 4.2배 (×%.2f)" % [found / 2000.0 / 300.0])
	# 황금 음표: 휘파람 피버일 때 떨어진 동전만 비싸진다
	_fresh()
	GS.upgrades = {"upg_whistle_coin_drop": 8}
	_check(_sum(_throw().coins) == 100, "피버가 아니면 그대로")
	GS.start_fever("stray", 2.0, 8.0)
	_check(_sum(_throw().coins) == 100, "길고양이 피버도 그대로")
	GS.do_whistle()
	_check(_sum(_throw().coins) == 300, "휘파람 피버면 3배")
	# 대용량 에코백: 큰 빵도 남는 조각이 없다
	for level in 9:
		GS.upgrades = {"upg_bait_bag_bonus": level}
		for bait in IncData.BAITS:
			var clicks: int = GS.bait_clicks(bait.id)
			_check(clicks % int(bait.size) == 0 and clicks >= int(bait.clicks) + 5 * level and clicks < int(bait.clicks) + 5 * level + int(bait.size), "%s 덤 %d단계: %d번" % [bait.name, level, clicks])
	# 다 키워도 휘파람 피버 사이에는 쉬는 때가 있다
	_fresh()
	for def in IncData.upgrades():
		GS.upgrades[def.id] = def.max
	GS._join("parrot")
	_check(GS.do_whistle() and is_equal_approx(GS.fever_mult(), 5.6) and is_equal_approx(GS.fever_seconds(), 17.0), "다 키운 휘파람: 5.6배로 17초")
	GS.advance(17.1)
	_check(is_equal_approx(GS.fever_mult(), 1.0) and not GS.do_whistle(), "끝나면 잠시 쉰다")
	GS.advance(IncData.WHISTLE_REST)
	_check(GS.do_whistle(), "쉬고 나면 다시 터진다")

## 보너스가 걸리는 자리마다 지금 값을 잰다.
func _worth() -> Dictionary:
	GS.counts = {}                    # 잴 때마다 던지고 불므로, 그 횟수로 동료가 오지 않게 한다
	GS.stock["bread_white"] = 9
	GS.throw_locked = false
	var hand: Dictionary = GS.begin_throw()
	GS._pending.clear()
	GS.throw_locked = false
	var auto: Dictionary = GS.worker_throw("rat")
	var machine: Dictionary = GS.dispenser_throw("auto_01_sprinkler", 1)
	GS.whistle_wait = 0.0
	GS._fevers = {}
	GS.do_whistle()
	var fever: float = GS.fever_mult()
	GS._fevers = {}
	return {"birds": GS.bird_mult(), "coins": GS.coin_mult(), "rummage": GS.coin_mult() * GS.perk("rummage_bonus_mult") * GS.ability("rummage_coin_mult"),
		"meal": GS.birds_for(IncData.get_bait("bread_white"), 1.0) / GS.bird_mult(), "walk": GS.ability("player_move_speed"), "reach": GS.pick_radius(),
		"wait": GS.ability("rummage_cooldown_mult"), "pace": GS.throw_speed(), "clicks": float(GS.bait_clicks("bread_white")),
		"fever_time": GS.ability("whistle_fever_duration"), "party": GS.ability("whistle_coin_mult"),
		"drop": GS.perk("coin_drop_speed"), "fever": fever, "radius": GS.whistle_radius(), "fetch": GS.fetch_speed("cat"),
		"every": GS.worker_interval("rat"), "auto_power": float(auto.power), "price": float(GS.bait_price("bread_baguette")),
		"lucky": GS.perk_sum("tier_boost_chance"), "hand": float(hand.power), "hand_pieces": float(hand.pieces),
		"auto_pieces": float(auto.pieces), "machine": float(machine.power), "machine_pieces": float(machine.pieces)}

func _test_workers() -> void:
	_fresh()
	GS.money = 10_000_000
	_check(GS.worker_throw("rat").is_empty() and not GS.grow_worker("rat"), "아직 안 온 쥐는 던지지도, 크지도 않는다")
	GS.add_pigeons(100)
	_check(GS.worker_level("rat") == 1, "비둘기 100: 시궁쥐가 1단계로 온다")
	_check(GS.worker_price("rat") == 1500 and GS.grow_worker("rat") and GS.worker_level("rat") == 2 and GS.money == 10_000_000 - 1500, "동전으로 키운다")
	_check(GS.worker_price("rat") == 3300, "다음 단계는 2.2배 (%d)" % GS.worker_price("rat"))
	var bag: int = GS.stock_total()
	var throws: int = GS.count("throws")
	var ctx: Dictionary = GS.worker_throw("rat")
	_check(ctx.bait_def.id == "bread_salt", "그때 살 수 있는 가장 좋은 빵을 던진다")
	GS.collect(0, false)
	var ground: int = GS.ground_value
	var result: Dictionary = GS.resolve_throw(ctx)
	_check(result.birds >= 1 and GS.stock_total() == bag and GS.count("throws") == throws, "쥐의 먹이는 공짜고 던진 횟수에 넣지 않는다")
	_check(_sum(result.coins) == GS.ground_value - ground and _sum(result.coins) % 10 == 0, "동전은 10원 단위")
	_check(is_equal_approx(GS.worker_interval("rat"), 3.0), "3초마다")
	GS.stage = 3
	GS._join("hamster")
	_check(is_equal_approx(GS.worker_interval("hamster"), 2.0) and GS.worker_throw("hamster").bait_def.id == "snack_chips", "햄스터는 2초마다 과자")
	GS._join("cat")
	_check(GS.worker_throw("cat").is_empty() and is_equal_approx(GS.fetch_speed("cat"), 1.0), "고양이는 던지지 않는다")
	for i in IncData.FETCH_MAX - 1:
		_check(GS.grow_worker("cat"), "고양이 %d단계" % (i + 2))
	_check(GS.worker_maxed("cat") and not GS.grow_worker("cat") and not GS.worker_maxed("rat"), "동전 심부름은 6단계가 끝")
	_check(is_equal_approx(GS.fetch_speed("cat"), 1.6), "6단계면 1.6배 빠르다")
	GS.paused = true
	var clock: float = GS.play_seconds
	GS.advance(5.0)
	_check(is_equal_approx(clock, GS.play_seconds), "메뉴에서는 시간이 멈춘다")

## 손 도구 8단계 (ADR-048): 사면 바로 들고, 표에 적힌 만큼 많은 비둘기가 온다.
func _test_tools() -> void:
	_fresh()
	var held: Array = []
	var on_tool := func(id: String) -> void: held.append(id)
	GS.tool_changed.connect(on_tool)
	var tools := IncData.tools()
	_check(GS.equipped_tool_id == "tool_01_hand" and GS.has_tool("tool_01_hand") and GS.tools.is_empty() and tools[0].price == 0, "맨손으로 시작한다")
	_check(not GS.buy_tool("tool_01_hand") and not GS.equip_tool("tool_01_hand"), "맨손은 살 일이 없다")
	GS.stock = {"bread_white": 1000}
	for i in range(1, tools.size()):
		var tool: Dictionary = tools[i]
		_check(tool.tier == i + 1 and tool.price > tools[i-1].price and tool.birds > tools[i-1].birds and IncData.TOOL_COINS[i] >= IncData.TOOL_COINS[i-1], tool.name + ": 앞의 도구보다 비싸고 좋다")
		_check(ResourceLoader.exists("res://assets/models/gear/%s.glb" % tool.model) and tool.name != "" and tool.text != "", tool.name + ": 모델과 글이 있다")
		GS.money = tool.price - 1
		_check(not GS.buy_tool(tool.id) and not GS.equip_tool(tool.id) and not GS.has_tool(tool.id), tool.name + ": 돈이 모자라면 못 산다")
		GS.money = tool.price
		_check(GS.buy_tool(tool.id) and GS.money == 0 and GS.equipped_tool_id == tool.id and held == [tool.id], tool.name + ": 사면 바로 든다")
		GS.money = tool.price
		_check(not GS.buy_tool(tool.id) and GS.money == tool.price, tool.name + ": 한 번만 산다")
		held.clear()
		_check(is_equal_approx(GS.throw_speed(), tool.rate) and is_equal_approx(GS.hand_coins() * GS.throw_speed(), IncData.TOOL_COINS[i]), tool.name + ": 빠르기와 1초에 떨어지는 동전")
		GS.pigeons = 0
		GS.stage = 0
		GS._carry = 0.0
		var left: int = GS.stock_of("bread_white")
		var ctx: Dictionary = GS.begin_throw()
		_check(ctx.pieces == tool.pieces and ctx.tool.id == tool.id and GS.stock_of("bread_white") == left - 1, "%s: 조각은 %d개지만 먹이는 하나만 쓴다" % [tool.name, tool.pieces])
		var result: Dictionary = GS.resolve_throw(ctx)
		_check(result.birds == int(5 * tool.birds), "%s: 식빵 하나에 비둘기 %d마리 (%d)" % [tool.name, int(5 * tool.birds), result.birds])
		_check(_sum(result.coins) == maxi(1, roundi(10.0 * GS.hand_coins())) * 10 and result.coins.size() <= IncData.TOOL_COIN_COUNT[i], "%s: 동전 %s" % [tool.name, result.coins])
		GS.companions = {}
		GS._perks = {}
		GS.counts = {}
	_check(GS.tools.size() == 7, "살 수 있는 도구는 일곱")
	held.clear()
	_check(GS.equip_tool("tool_01_hand") and not GS.equip_tool("tool_01_hand") and GS.equip_tool("tool_04_racket") and held == ["tool_01_hand", "tool_04_racket"], "산 도구는 언제든 바꿔 든다")
	# 한 손에 와르르: 다섯 조각이 더 날아가면 비둘기가 더 온다. 동전은 그대로다.
	GS.equip_tool("tool_01_hand")
	GS.money = 1_000_000
	var plain: float = GS.hand_power()
	for i in 5:
		GS.buy_upgrade("upg_bait_pieces")
	_check(is_equal_approx(GS.hand_power() / plain, 1.0 + 5 * IncData.PIECE) and is_equal_approx(GS.hand_coins(), 1.0), "다섯 조각 더: 비둘기만 ×%.2f" % (GS.hand_power() / plain))
	GS.tool_changed.disconnect(on_tool)

## 자동 살포기 4종 (ADR-049): 사면 광장에 서고, 저절로 뿌린다. 자리를 비운 동안 벌어 두지는 않는다.
func _test_dispensers() -> void:
	_fresh()
	var fired: Array = []
	var grew: Array = []
	var on_fire := func(id: String, pieces: int) -> void: fired.append([id, pieces])
	var on_grow := func(id: String, level: int) -> void: grew.append([id, level])
	GS.dispenser_fired.connect(on_fire)
	GS.dispenser_grew.connect(on_grow)
	GS.advance(10.0)
	_check(fired.is_empty() and GS.dispenser_throw("auto_01_sprinkler").is_empty(), "사기 전에는 아무 일도 없다")
	var last := {"price": 0, "birds": 0.0}
	for machine in IncData.dispensers():
		_check(machine.price > last.price and machine.birds > last.birds and machine.max == 10 and machine.tall > .3, machine.name + ": 앞의 것보다 비싸고 좋다")
		_check(ResourceLoader.exists("res://assets/models/gear/%s.glb" % machine.model) and machine.text != "", machine.name + ": 모델과 글이 있다")
		last = machine
		_fresh()
		fired.clear()
		grew.clear()
		GS.money = machine.price - 1
		_check(not GS.buy_dispenser(machine.id) and GS.dispenser_level(machine.id) == 0, machine.name + ": 돈이 모자라면 못 산다")
		GS.money = machine.price
		_check(GS.buy_dispenser(machine.id) and GS.money == 0 and grew == [[machine.id, 1]], machine.name + ": 사면 1단계로 선다")
		GS.advance(machine.every - .01)
		_check(fired.is_empty(), machine.name + ": 때가 되기 전에는 뿌리지 않는다")
		GS.advance(.02)
		_check(fired == [[machine.id, machine.pieces]], "%s: %.1f초마다 %d조각" % [machine.name, machine.every, machine.pieces])
		GS.paused = true
		GS.advance(60.0)
		_check(fired.size() == 1, machine.name + ": 메뉴에서는 쉰다")
		GS.paused = false
		# 먹이는 공짜고, 던진 횟수에 넣지 않는다
		var bag: int = GS.stock_total()
		GS._carry = 0.0
		var ctx: Dictionary = GS.dispenser_throw(machine.id)
		var result: Dictionary = GS.resolve_throw(ctx)
		_check(result.birds == int(5 * IncData.DISPENSER_SHARE * machine.birds + .000001) and result.birds > 0 and GS.stock_total() == bag and GS.count("throws") == 0, "%s: 비둘기 %d마리" % [machine.name, result.birds])
		_check(result.coins.size() == 1 and result.coins[0] >= 10 and result.coins[0] <= 100, "%s: 동전은 하나 (%s)" % [machine.name, result.coins])
		var first: float = ctx.power
		for level in range(2, machine.max + 1):
			var price: int = GS.dispenser_price(machine.id)
			_check(absf(price / (machine.price * pow(machine.grow, level - 1)) - 1.0) < .051, "%s %d단계 값 %d" % [machine.name, level, price])
			var next: float = GS.dispenser_throw(machine.id, level).power
			GS.money = price
			_check(GS.buy_dispenser(machine.id) and GS.money == 0 and is_equal_approx(GS.dispenser_throw(machine.id).power, next) and is_equal_approx(next / first, 1.0 + IncData.DISPENSER_LEVEL * (level - 1)), "%s %d단계: 미리 본 값 그대로" % [machine.name, level])
		GS.money = 1_000_000_000_000
		_check(GS.dispenser_maxed(machine.id) and not GS.buy_dispenser(machine.id), machine.name + ": 10단계가 끝")
	# 넷이 함께 돌아도 저마다 제 박자를 지킨다
	_fresh()
	for machine in IncData.dispensers():
		GS.dispensers[machine.id] = 1
	fired.clear()
	for i in 600:
		GS.advance(.05)
	for machine in IncData.dispensers():
		var times := fired.filter(func(f: Array) -> bool: return f[0] == machine.id).size()
		_check(absf(times - 30.0 / machine.every) <= 1.0, "%s: 30초에 %d번" % [machine.name, times])
	GS.dispenser_fired.disconnect(on_fire)
	GS.dispenser_grew.disconnect(on_grow)

func _test_whistle() -> void:
	_fresh()
	_check(GS.do_whistle() and is_equal_approx(GS.fever_mult(), 1.5) and is_equal_approx(GS.fever_seconds(), 8.0), "휘파람: 1.5배로 8초")
	_check(not GS.do_whistle() and GS.count("whistles") == 2, "곧바로 다시 불면 피버는 없지만 불 수는 있다")
	GS.advance(8.1)
	_check(is_equal_approx(GS.fever_mult(), 1.0) and not GS.do_whistle(), "피버가 끝나도 잠시 쉰다")
	GS.advance(12.0)
	_check(GS.do_whistle(), "20초 뒤에는 다시 피버")
	GS.start_fever("stray", 2.0, 8.0)
	_check(is_equal_approx(GS.fever_mult(), 2.0), "겹치면 큰 쪽")

func _test_strays() -> void:
	_fresh()
	var seen := {}
	for i in 60:
		seen[GS.next_stray()] = true
	_check(seen.keys().size() == 2 and seen.has("rat") and seen.has("cat"), "처음에는 시궁쥐와 치즈 고양이가 얼굴을 내민다")
	_check(GS.can_call(), "부를 수 있다")
	GS.note_call()
	_check(not GS.can_call(), "부른 뒤에는 잠깐 쉰다")
	GS.advance(10.0)
	_check(GS.can_call(), "다시 부를 수 있다")
	var came: Array = []
	var on_visit := func(id: String) -> void: came.append(id)
	GS.companion_unlocked.connect(on_visit)
	for i in IncData.STRAY_HEARTS:
		var got: Dictionary = GS.pet_stray("rat")
		_check(_sum(got.coins) >= 100 and GS.fever_mult() >= 2.0, "선물과 짧은 피버")
		_check(got.joined == (i == IncData.STRAY_HEARTS - 1), "정이 다 쌓이면 동료 %d/%d" % [i + 1, IncData.STRAY_HEARTS])
	_check(GS.worker_level("rat") == 1 and came == ["rat"], "조건보다 먼저 데려온다")
	GS.add_pigeons(100)
	_check(came.count("rat") == 1, "조건을 채워도 또 오지 않는다")
	GS._join("cat")
	seen.clear()
	for i in 60:
		seen[GS.next_stray()] = true
	_check(seen.size() == 3 and not seen.has("cat"), "둘 다 동료면 이웃이 놀러 온다")
	_check(not GS.pet_stray("cat_calico").joined and GS.companions.size() == came.size() + 1, "이웃은 선물만 준다")
	GS.companion_unlocked.disconnect(on_visit)

func _test_save() -> void:
	_fresh()
	GS.add_pigeons(9_007_199_254_740_993)
	GS.companions = {"sparrow": 1, "rat": 2, "cat": 3}
	GS.money = 9_007_199_254_740_995
	GS.money_earned = 9_007_199_254_740_997
	GS.stock = {"bread_white": 3, "bread_loaf": 5}
	GS.selected_bait = "bread_loaf"
	GS.levels = {"rat": 4}
	GS.upgrades = {"upg_bait_power": 2}
	GS.tools = {"tool_02_basket": true, "tool_05_blower": true}
	GS.equipped_tool_id = "tool_02_basket"
	GS.dispensers = {"auto_01_sprinkler": 3, "auto_04_bread_turret": 1}
	GS.ground_value = 700
	GS.liked = {"a": true}
	GS.set_skin("santa", true)
	GS.save_enabled = true
	GS.save_game()
	_check(GS.has_saved_run and FileAccess.file_exists(GS.SAVE_PATH), "저장 파일")
	_check(not FileAccess.file_exists(GS.SAVE_PATH + ".tmp"), "임시 파일은 남지 않는다")
	GS.reset_run()
	_check(GS.load_game(), "불러오기")
	_check(GS.pigeons == 9_007_199_254_740_993 and GS.money == 9_007_199_254_740_995, "큰 수도 어긋나지 않는다")
	_check(GS.stock_of("bread_loaf") == 5 and GS.portion_of("bread_loaf") == 1 and GS.selected_bait == "bread_loaf", "먹이와 고른 먹이")
	_check(GS.worker_level("rat") == 4 and GS.worker_level("cat") == 1 and GS.upgrade_level("upg_bait_power") == 2 and GS.skin_on("santa"), "키운 단계 · 강화 · 스킨")
	_check(GS.tools.size() == 2 and GS.equipped_tool_id == "tool_02_basket" and GS.throw_speed() > 1.1 and GS.dispensers == {"auto_01_sprinkler": 3, "auto_04_bread_turret": 1}, "도구와 살포기")
	var fired := [0]
	var on_fire := func(_id: String, _n: int) -> void: fired[0] += 1
	GS.dispenser_fired.connect(on_fire)
	GS.advance(.05)
	_check(fired[0] == 0, "자리를 비운 동안 밀린 살포는 없다")
	GS.dispenser_fired.disconnect(on_fire)
	_check(GS.companions.size() == 22, "이미 조건을 채운 동료는 알리지 않고 와 있다 (%d)" % GS.companions.size())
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

## v5.5 저장(새 네 종, 도우미 여덟)을 잇는다.
func _test_old_save() -> void:
	var old := {"version": 5, "birds": {"pigeon": "70000", "sparrow": "20000", "crow": "9000", "seagull": "1000"}, "money": "500", "earned": "900000",
		"stage": 4, "stock": {"bread_garlic": 7}, "selected": "bread_garlic", "helpers": {"rat_base": 5, "cat_base": 3, "rat_shrew": 1, "cat_raccoon": 2},
		"hearts": {"cat_calico": 1}, "upgrades": {"coin": 3, "magnet": 4, "handful": 5, "speed": 2}, "equips": ["hat_baker"], "collectors": {"hen": 1, "santa": 2}, "skins": {"santa": true},
		"counts": {"throws": "200", "bread": "180", "coins": "950", "whistles": "4", "rummages": "11"}, "liked": [], "ground": "0"}
	var f := FileAccess.open(GS.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	var noisy := [0]
	var on_any := func(_id: Variant) -> void: noisy[0] += 1
	GS.companion_unlocked.connect(on_any)
	GS.tier_unlocked.connect(on_any)
	_check(GS.load_game(), "예전 저장을 불러온다")
	_check(GS.pigeons == 100_000 and GS.stage == 4, "새 네 종은 모두 비둘기가 된다")
	_check(GS.worker_level("rat") == 5 and GS.worker_level("cat") == 3, "키우던 쥐와 고양이는 그대로")
	_check(GS.money == 500 + 50_000 + 120_000 + 210_000 + 17_460 + 12_000_000, "없어진 도우미와 강화, 장비에 쓴 돈은 돌려준다 (%d)" % GS.money)
	_check(GS.upgrades == {"upg_stat_coin_magnet": 4, "upg_bait_pieces": 5, "upg_bait_rate": 2}, "키우던 자석 · 한 움큼 · 빠른 손은 같은 능력으로 이어진다")
	_check(GS.has_companion("cat") and GS.has_companion("chipmunk") and GS.has_companion("raccoon") and GS.has_companion("earless_owl") and not GS.has_companion("dog"), "조건을 채운 동료가 와 있다")
	_check(GS.skin_on("santa") and GS.tools.is_empty() and GS.equipped_tool_id == "tool_01_hand" and GS.stock_of("bread_garlic") == 7, "스킨 · 맨손 · 먹이")
	_check(noisy[0] == 0, "불러오면서 알림이 쏟아지지 않는다")
	_check(int(GS.to_save().version) == 6, "다시 저장하면 새 형식")
	GS.companion_unlocked.disconnect(on_any)
	GS.tier_unlocked.disconnect(on_any)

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
	GS.add_pigeons(77)
	GS.return_to_title()
	_check(GS.title_active and GS.pigeons == 0, "타이틀로")
	GS.continue_game_from_title()
	_check(not GS.title_opening_sms and GS.pigeons == 77, "이어하기")
	await process_frame
	await process_frame
	_check(GS.in_play(), "이어하기로 시작")
	GS.save_enabled = false

func _test_settings() -> void:
	GS.set_setting("master_vol", 250)
	_check(GS.get_setting("master_vol") == 100, "설정 값은 범위 안")
	GS.set_setting("swarm_density", 0)
	_check(is_equal_approx(GS.get_swarm_density_scale(), .5), "비둘기 떼 밀도")
	GS.reset_run()
	_check(GS.get_setting("swarm_density") == 0, "새 게임에도 설정은 남는다")

func _test_community() -> void:
	_fresh()
	var few: Array = GS.community_feed(999)
	GS.add_pigeons(1_000_000)
	var many: Array = GS.community_feed(999)
	_check(few.size() > 5 and many.size() >= few.size(), "비둘기가 늘면 글도 는다 (%d → %d)" % [few.size(), many.size()])
	_check(GS.toggle_like("x") and not GS.toggle_like("x"), "공감 켜고 끄기")
