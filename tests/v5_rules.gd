extends SceneTree
## v6.6 규칙 시험 (ADR-042 · 043 · 044 · 046 ~ 049)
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
	_test_hand_fed()
	_test_helpers()
	_test_gifts()
	_test_spec()
	_test_bag()
	_test_reorder()
	_test_tools()
	_test_charge()
	_test_quick()
	_test_dispensers()
	_test_tanks()
	_test_errands()
	_test_ultimate()
	_test_whistle()
	_test_neighbors()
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
	_check(IncData.tools().size() == 7 and IncData.tools().all(func(t: Dictionary) -> bool: return not String(t.mode).begins_with("ultimate")), "손 도구 7단계")
	_check(IncData.ultimate().id == "tool_08_orbital" and IncData.ultimate().breads == 100 and IncData.TOOL_COIN_COUNT.size() == 8, "궤도 바게트는 따로 부르는 필살기")
	_check(IncData.dispensers().size() == 4, "자동 살포기 4종")
	_check(IncData.MILESTONES.size() == 9 and IncData.MILESTONES[8].at == 1_000_000_000, "마일스톤 9개, 끝은 10억")
	var last := 0
	for m in IncData.MILESTONES:
		_check(m.at > last, "마일스톤은 커진다")
		last = m.at
	for bait in IncData.BAITS:
		_check(bait.won > 0 and bait.pack >= 20 and bait.birds > 0 and bait.quick > 0 and bait.size > 0, bait.id + ": 빈칸 없음")
		_check(bait.birds >= bait.quick, bait.id + ": 맨손으로 나눠 던져도 한 번에 한 마리는 온다")
		_check(ResourceLoader.exists("res://assets/models/baits/%s.glb" % bait.id) or not _bait_file(bait.id).is_empty(), bait.id + ": 모델 있음")
	var ids := {}
	for row: Dictionary in IncData.BAITS + IncData.upgrades() + IncData.tools() + [IncData.ultimate()] + IncData.dispensers() + IncData.companions():
		_check(not ids.has(row.id), "id 겹침 없음: " + row.id)
		ids[row.id] = true
	# 옛 규칙은 상태에 남아 있지 않다
	for gone in ["phase", "day", "warnings", "deadline_index", "army", "days_left", "game_over", "birds", "helpers", "collectors", "equips", "levels", "hearts"]:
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
		_check(def.by in ["pigeons_total", "hopper_filled"] or GS.PROGRESS.has(def.by), def.id + ": 아는 조건 " + def.by)
		_check(def.need > 0 and (def.value > 0.0) == (def.kind != "collection_friend") and def.name != "" and def.hint != "" and def.perk != "" and def.quip != "", def.id + ": 빈칸 없음")
	_check(groups == {"rummage_auto": 6, "dispenser_support": 5, "gift_bringer": 5, "coin_delivery": 3, "utility_qol": 4, "plaza_friend": 5}, "동료 28종 (뒤지기 6, 살포기 5, 선물 5, 배달 3, 편의 4, 친구 5) %s" % groups)
	_check(IncData.get_companion("chicken").hint == "비둘기 5,000마리 달성", "큰 수에 쉼표")
	for machine in IncData.dispensers():      # 살포기를 맡는 넷: 그 살포기를 사서 빵통을 손으로 몇 번 채워 줘야 온다
		var def := IncData.get_companion(machine.helper)
		_check(IncData.machine_of(def.id) == machine.id and def.by == "hopper_filled" and def.need >= 4 * machine.tank and def.need <= 8 * machine.tank, "%s: 빵통 %.1f번 분량" % [def.name, float(def.need) / machine.tank])
		var where: String = def.hint.get_slice("에 먹이", 0)       # "무인 배급기"처럼 짧게 부른 이름
		_check(def.hint == "%s에 먹이 %s개 채우기" % [where, IncData.comma(def.need)] and machine.name.ends_with(where.split(" ")[-1]), "%s: %s" % [def.name, def.hint])
	var seller := {}                  # 한 가지 일은 한 마리만 맡는다 (모으는 친구 다섯은 빼고)
	for def in IncData.companions():
		if def.kind != "collection_friend":
			_check(not seller.has(def.kind) and IncData.companion_for(def.kind).id == def.id, def.id + ": 혼자 맡은 일 " + def.kind)
			seller[def.kind] = true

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
	_check(GS.stock_of("bread_white") == 10 and GS.money == 0 and GS.pigeons == 0, "처음에는 식빵 10개")
	var ctx: Dictionary = GS.begin_throw()
	_check(GS.stock_of("bread_white") == 9 and GS.throw_locked, "던지면 하나 줄고 손이 잠긴다")
	_check(GS.begin_throw().is_empty(), "던지는 동안 또 던질 수 없다")
	var got := {}
	GS.throw_resolved.connect(func(_c: Dictionary, r: Dictionary) -> void: got["r"] = r, CONNECT_ONE_SHOT)
	var result: Dictionary = GS.resolve_throw(ctx)
	_check(result.birds == 4 and GS.pigeons == 4 and got.get("r") == result, "식빵 하나에 비둘기 4마리")
	_check(_sum(result.coins) == 4 * IncData.WON_PER_BIRD and GS.money == 0 and GS.ground_value == 40, "돈은 바닥에 떨어진다 (한 마리에 ₩10)")
	_check(not GS.throw_locked, "정산하면 손이 풀린다")
	_check(GS.resolve_throw(ctx).is_empty() and GS.pigeons == result.birds, "두 번 정산되지 않는다")
	GS.collect(40)
	_check(GS.money == 40 and GS.ground_value == 0 and GS.count("picked") == 1, "주우면 돈이 된다")
	for i in 9:
		_throw()
	_check(GS.stock_total() == 0 and not GS.can_throw() and GS.begin_throw().is_empty(), "먹이가 없으면 던질 수 없다")
	_check(GS.count("throws") == 10, "던진 횟수")
	# 돈과 먹이가 모두 0이어도 뒤지면 다시 시작한다
	GS.money = 0
	var found := 0
	var tries := 0
	while GS.money < GS.pack_price("bread_white"):
		found = GS.rummage()
		tries += 1
		_check(found >= 100 and found <= 500, "뒤지면 ₩100~500")
	_check(tries <= 2 and GS.buy_bait("bread_white") == 20 and GS.can_throw(), "식빵을 다시 산다")
	# 손이 먼저 풀리고 비둘기는 나중에 먹는다: 두 번 날아가는 중에도 각각 한 번씩 정산
	_fresh()
	var a: Dictionary = GS.begin_throw()
	GS.unlock_throw(a.throw_id)
	var b: Dictionary = GS.begin_throw()
	_check(not b.is_empty() and a.throw_id != b.throw_id, "날아가는 중에 다음 것을 던진다")
	GS.resolve_throw(a)
	_check(GS.throw_locked, "앞의 정산이 뒤의 손을 풀지 않는다")
	GS.resolve_throw(b)
	_check(GS.pigeons == 8, "둘 다 정산")

func _test_late_throw() -> void:
	_fresh()
	GS.throw_failsafe_sec = 5.
	_check(not GS.begin_throw().is_empty(), "던진다")
	GS.advance(4.9)
	_check(GS.pigeons == 0, "제때까지는 연출을 기다린다")
	GS.paused = true
	GS.advance(60.)
	_check(GS.pigeons == 0 and GS._pending.size() == 1, "광장이 멈춘 동안은 세지 않는다")
	GS.paused = false
	GS.advance(.2)
	_check(GS.pigeons == 4 and not GS.throw_locked and GS._pending.is_empty(), "연출이 멈춰도 저절로 정산")
	var ate: int = GS.pigeons
	GS.advance(20.)
	_check(GS.pigeons == ate, "한 번만 정산한다")
	GS.throw_failsafe_sec = 1e9

func _test_shop() -> void:
	_fresh()
	GS.money = 100_000
	_check(GS.buy_bait("bread_morning") == 0 and GS.buy_block("bread_morning") == "stage" and GS.money == 100_000, "잠긴 먹이는 못 산다")
	GS.stage = 5
	GS.stock = {"bread_white": 3}
	_check(GS.buy_bait("bread_baguette", 40) == 40 and GS.stock_of("bread_baguette") == 40, "먹이는 하나씩 센다")
	_check(GS.money == 100_000 - 40 * int(IncData.get_bait("bread_baguette").won), "값이 빠진다")
	_check(GS.pack_price("bread_baguette") == 100 * GS.bait_won("bread_baguette"), "한 묶음의 값 = 하나의 값 × 든 수")
	_check(GS.select_bait("bread_baguette") and GS.selected_bait == "bread_baguette", "먹이 고르기")
	var seen: Array = []
	for i in 6:
		var ctx: Dictionary = GS.begin_throw()
		seen.append([ctx.portion, ctx.portions])
		GS.resolve_throw(ctx)
	_check(seen == [[0, 3], [1, 3], [2, 3], [0, 3], [1, 3], [2, 3]], "바게트 하나를 세 번에 나눠 던진다 " + str(seen))
	# 가방에 한두 개만 남았으면 남은 만큼만 손에 든다: 마지막에 던지는 것은 늘 끝 조각이다
	GS.stock["bread_baguette"] = 2
	_check(GS.portion_of("bread_baguette") == 1, "둘 남으면 이미 한 조각 뜯은 빵")
	_throw()
	_check(GS.portion_of("bread_baguette") == 2 and _throw().birds > 0 and GS.stock_of("bread_baguette") == 0, "마지막은 끝 조각")
	_check(GS.selected_bait == "bread_white", "다 쓰면 남은 먹이로 넘어간다")
	GS.stock = {"bread_white": 3, "bread_baguette": 9, "bread_garlic": 2}
	GS.select_step(1)
	_check(GS.selected_bait == "bread_garlic", "바퀴로 다음 먹이")
	for i in 2:
		_throw()
	_check(GS.selected_bait == "bread_baguette", "다 쓰면 남은 것 가운데 가장 좋은 먹이를 든다")
	# 늦게 열리는 먹이일수록 비싸고, 하나에 더 많은 비둘기가 온다
	for i in range(1, IncData.BAITS.size()):
		var now: Dictionary = IncData.BAITS[i]
		var before: Dictionary = IncData.BAITS[i-1]
		_check(now.birds >= before.birds and now.stage >= before.stage and now.won >= before.won and now.pack >= before.pack, "%s: 앞의 먹이보다 좋고 비싸다" % now.name)
	# 비싼 먹이를 사서 손해 보는 일이 없다: 어떤 먹이든 맨손으로 던져도 값보다 많이 번다
	for bait in IncData.BAITS:
		_check(bait.birds * IncData.WON_PER_BIRD > bait.won, "%s: 맨손으로 던져도 남는다" % bait.name)
	# 새 단계의 가장 좋은 먹이 한 묶음은 그 단계에 처음 왔을 때의 가방에도 들어간다
	for bait in IncData.BAITS:
		_check(bait.pack * bait.won <= 120_000 and bait.pack <= 1000, "%s: 한 묶음 %d개 ₩%d" % [bait.name, bait.pack, bait.pack * bait.won])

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
		var machine := IncData.machine_of(def.id)
		match def.by:
			"pigeons_total": GS.add_pigeons(def.need - 1)
			"hopper_filled":
				GS.dispensers = {machine: 1}
				GS.stock = {"bread_white": 1}
				GS.counts["fed_" + machine] = def.need - 1
			_: GS.counts[GS.PROGRESS[def.by]] = def.need - 1
		GS._check_companions()
		_check(not GS.has_companion(def.id) and GS.companion_progress(def.id) == def.need - 1, def.id + ": 하나 모자라면 오지 않는다")
		match def.by:
			"pigeons_total": GS.add_pigeons(1)
			"throws_total": _throw()
			"coins_picked": GS.collect(100)
			"whistle_count": GS.do_whistle()
			"rummage_count": GS.rummage()
			"hopper_filled": GS.fill_tank(machine)
			_: _check(false, "모르는 조건 " + def.by)
		_check(GS.has_companion(def.id) and order.count(def.id) == 1, def.id + ": 조건을 채우면 온다")
		GS.add_pigeons(1)
		_check(order.count(def.id) == 1, def.id + "는 한 번만 온다")
	_fresh()
	order.clear()
	GS.collect(100, false)
	_check(GS.count("picked") == 0 and GS.money == 100, "동료가 물어 온 동전은 손수 주운 수가 아니다")
	GS.add_pigeons(2_000_000)
	var due := IncData.companions().filter(func(def: Dictionary) -> bool: return def.by == "pigeons_total" and def.need <= 2_000_000).size()
	_check(GS.companions.size() == due and due == 10, "비둘기 200만: 마릿수로 오는 10종 (%d)" % GS.companions.size())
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

## 살포기를 맡는 넷: 비둘기가 아무리 많아도 자기 살포기를 사서 손으로 채워 주기 전에는 오지 않는다. 채우면 그 살포기의 동물만 온다.
func _test_hand_fed() -> void:
	var crew: Array = IncData.dispensers().map(func(def: Dictionary) -> String: return def.helper)
	var order: Array = []
	var poured := [0, 0]                    # 부은 수, 부은 횟수
	var on_visit := func(id: String) -> void: order.append(id)
	var on_fed := func(_id: String, n: int) -> void:
		poured[0] += n
		poured[1] += 1
	GS.companion_unlocked.connect(on_visit)
	GS.tank_fed.connect(on_fed)
	_fresh()
	GS.add_pigeons(2_900_000)            # 고슴도치(300만)가 오면 빵통이 커지므로 그 앞까지만
	GS.counts = {"throws": 9000, "picked": 9000, "whistles": 900, "rummages": 900}
	GS.stock = {"bread_white": 9000}
	GS._check_companions()
	_check(GS.companions.size() == 16 and not crew.any(GS.has_companion), "살포기가 없으면 넷은 오지 않는다 (%d종)" % GS.companions.size())
	_check(GS.fill_tank("auto_01_sprinkler") == 0 and GS.hand_fed("auto_01_sprinkler") == 0 and GS.companion_progress("rat") == 0, "없는 살포기에 넣은 셈 치지 않는다")
	for machine in IncData.dispensers():
		var friend := IncData.get_companion(machine.helper)
		var one: int = GS.tank_size(machine.id, 1)
		GS.dispensers[machine.id] = 1
		GS.selected_bait = "bread_white"
		order.clear()
		poured[0] = 0
		poured[1] = 0
		# 조금 비었을 때마다 눌러도 들어간 만큼만 센다
		GS.stock = {"bread_white": one - 1}
		_check(GS.fill_tank(machine.id) == one - 1 and GS.hand_fed(machine.id) == one - 1, machine.name + ": 넣은 만큼만 센다")
		GS.stock = {"bread_white": 9000}
		_check(GS.fill_tank(machine.id) == 1 and GS.fill_tank(machine.id) == 0 and GS.hand_fed(machine.id) == one and poured == [one, 2], machine.name + ": 가득 차면 눌러도 늘지 않는다")
		while not GS.has_companion(friend.id) and poured[1] < 20:
			GS.tanks.erase(machine.id)          # 다 뿌렸다
			GS.fill_tank(machine.id)
		_check(order == [friend.id] and poured[0] == friend.need and poured[1] == friend.need / one + 1, "%s: 손으로 %d개를 채우면 %s 온다 %s" % [machine.name, poured[0], friend.name, order])
		# 동물이 채운 것은 손으로 채운 것이 아니다
		GS.tanks.erase(machine.id)
		GS.pack_errand(machine.id)
		GS.deliver_errand(machine.id)
		_check(GS.tank_of(machine.id) == one and GS.hand_fed(machine.id) == friend.need and poured[0] == friend.need, machine.name + ": 동물이 채운 것은 세지 않는다")
	# 채우다 만 것도 저장된다
	_fresh()
	GS.dispensers = {"auto_02_catapult": 1}
	GS.stock = {"bread_white": 35}
	GS.fill_tank("auto_02_catapult")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(GS.to_save()))
	_fresh()
	_check(GS.hand_fed("auto_02_catapult") == 0, "새 게임은 처음부터 센다")
	GS.from_save(kept)
	_check(GS.hand_fed("auto_02_catapult") == 35 and GS.companion_progress("hamster") == 35 and not GS.has_companion("hamster"), "저장하면 이어서 센다 (%d)" % GS.hand_fed("auto_02_catapult"))
	# 끝까지 키운 스프링클러는 빵통이 커서 한 번에 찬다
	_fresh()
	GS.dispensers = {"auto_01_sprinkler": 10}
	GS.stock = {"bread_white": 500}
	_check(GS.fill_tank("auto_01_sprinkler") >= 100 and GS.has_companion("rat"), "빵통이 크면 더 적게 채워도 온다")
	# 예전 규칙으로 이미 만난 동물은 살포기가 없어도 그대로 있다
	_fresh()
	order.clear()
	GS.from_save({"version": 8, "pigeons": "400000", "money": "0", "earned": "9000000", "stage": 4, "stock": {"bread_white": 30}, "selected": "bread_white",
		"companions": {"rat": 1, "hamster": 2, "chipmunk": 3, "korean_squirrel": 4}, "upgrades": {}, "tools": [], "equipped_tool_id": "tool_01_hand", "dispensers": {}, "tanks": {}, "skins": {}, "liked": [], "counts": {}, "ground": "0"})
	_check(crew.all(GS.has_companion) and order.is_empty(), "이미 만난 동물은 떠나지 않는다")
	GS.companion_unlocked.disconnect(on_visit)
	GS.tank_fed.disconnect(on_fed)

## 지금 값들: 먹이 하나에 오는 비둘기와 동전, 내 스펙, 도구, 살포기, 필살기, 휘파람 피버
func _worth() -> Dictionary:
	GS.counts = {}                    # 잴 때마다 던지고 불므로, 그 횟수로 동료가 오지 않게 한다
	GS.stock = {"bread_white": 9}
	GS.throw_locked = false
	GS.whistle_cooldown_remaining = 0.0
	GS.fever_left = 0.0
	var bread := IncData.get_bait("bread_white")
	var most: int = GS.throw_most()
	var full: float = GS.charged(1e6)
	var hand: Dictionary = GS.begin_throw()
	GS._pending.clear()
	GS.throw_locked = false
	var out := {"birds": GS.birds_for(bread, 1.0), "coins": GS.coins_for(bread, 1.0), "find": GS.find_unit(), "walk": GS.ability("player_move_speed"),
		"reach": GS.pick_radius(), "wait": GS.ability("rummage_cooldown_mult"), "pace": GS.throw_speed(), "bag": float(GS.bag_size()),
		"radius": GS.whistle_radius(), "breath": GS.ability("whistle_cooldown_mult"), "price": float(GS.pack_price("bread_baguette")),
		"hand": float(hand.power), "hand_pieces": float(hand.pieces), "most": float(most), "full": full, "ultimate": GS.ultimate_power(1),
		"machine": GS.dispenser_every("auto_01_sprinkler", 1), "tank": float(GS.tank_size("auto_01_sprinkler", 1))}
	GS.do_whistle()
	out.fever = GS.fever_mult()
	out.fever_time = GS.fever_left
	out.fever_coins = GS.coins_for(bread, 1.0) / out.coins
	GS.fever_left = 0.0
	GS._echo_wait = 0.0
	return out

## 동료 28종은 비둘기도 동전도 늘리지 않는다. 저마다 적힌 일 하나만 대신 한다 (v6.0).
func _test_helpers() -> void:
	_fresh()
	GS.stage = 5
	var plain := _worth()
	for def in IncData.companions():
		_fresh()
		GS.stage = 5
		_check(def.kind == "collection_friend" or not GS.helps(def.kind), def.id + ": 오기 전에는 아무도 그 일을 하지 않는다")
		GS._join(def.id)
		_check(def.kind == "collection_friend" or GS.helps(def.kind), def.id + ": 오면 그 일을 한다")
		var now := _worth()
		for key: String in plain:
			var want: float = plain[key] * (1.5 if def.kind == "dispenser_capacity" and key == "tank" else 1.0)      # 고슴도치의 일은 빵통을 키우는 것
			_check(is_equal_approx(now[key], want), "%s: %s는 %.3f (나온 값 %.3f)" % [def.id, key, want, now[key]])
	# 몇 초마다 일하는지는 표 그대로고, 카피바라가 오면 모두 25% 짧아진다
	for def in IncData.companions():
		if IncData.SEARCHES.has(def.kind) or String(def.kind).begins_with("gift_"):
			_fresh()
			GS._join(def.id)
			_check(is_equal_approx(GS.helper_interval(def.id), def.value) and def.value >= 8.0, "%s: %.0f초마다" % [def.id, def.value])
			GS._join("capybara")
			_check(is_equal_approx(GS.helper_interval(def.id), def.value * .75), "%s: 카피바라가 오면 %.2f초마다" % [def.id, GS.helper_interval(def.id)])
	# 뒤지는 여섯은 맡은 곳이 따로 있고, 채우는 넷은 맡은 살포기가 따로 있다
	var places := []
	for kind: String in IncData.SEARCHES:
		_check(not IncData.companion_for(kind).is_empty(), kind + ": 맡은 동물이 있다")
		places.append_array(IncData.SEARCHES[kind])
	_check(places.size() == 7 and places.all(func(p: String) -> bool: return places.count(p) == 1), "뒤지는 곳 일곱을 여섯이 나눠 맡는다")
	for machine in IncData.dispensers():
		_check(not IncData.get_companion(machine.helper).is_empty() and IncData.machine_of(machine.helper) == machine.id, machine.name + ": 채워 주는 동물이 따로 있다")
	_check(IncData.machine_of("sparrow") == "", "참새는 살포기를 맡지 않는다")
	# 동물이 찾은 동전은 사람이 뒤진 것보다 적고, 도구와 눈썰미를 따라 함께 커진다
	_fresh()
	GS._rng.seed = 7
	var mine := 0
	var theirs := 0
	for i in 2000:
		mine += GS.rummage()
		theirs += GS.helper_find()
		GS.counts = {}
		GS.companions = {}
	_check(absf(theirs / float(mine) - IncData.HELPER_FIND) < .012, "동물이 찾은 동전은 내 것의 %.0f%% (%.3f)" % [IncData.HELPER_FIND * 100, theirs / float(mine)])

## 선물 다섯: 먹이는 가방이 가득 차도 받고, 동전은 바닥에 놓인다
func _test_gifts() -> void:
	_fresh()
	GS.stage = 5
	GS.stock = {"bread_white": 50}
	var got: Dictionary = GS.helper_gift("sparrow")
	_check(got == {"bait": "bread_white", "n": 3} and GS.stock_of("bread_white") == 53 and GS.bag_room() == 0, "참새: 지금 든 먹이를 조금 (가방이 가득 차도)")
	GS.tools = {"tool_06_bazooka": true}
	GS.equip_tool("tool_06_bazooka")
	_check(GS.helper_gift("sparrow").n == 10, "참새: 바주카를 들었으면 한 번 쏠 만큼")
	var kinds := {}
	for i in 200:
		got = GS.helper_gift("seagull")
		_check(GS.bait_open(got.bait) and got.n == GS.pack_of(got.bait) and IncData.get_bait(got.bait).family != "feed", "갈매기: 열린 빵이나 과자 한 묶음")
		kinds[got.bait] = true
	_check(kinds.size() == IncData.BAITS.filter(func(b: Dictionary) -> bool: return b.stage <= 5 and b.family != "feed").size(), "갈매기: 골고루 물어 온다 (%d가지)" % kinds.size())
	got = GS.helper_gift("rabbit")
	_check(got.bait == GS.best_bait().id and got.n == GS.pack_of(got.bait) and GS.bait_open(got.bait), "토끼: 열린 것 가운데 가장 좋은 먹이 한 묶음")
	for pair: Array in [["bushtit", .3], ["penguin", 1.0]]:
		for bait in IncData.BAITS:
			GS.stock = {bait.id: 5}
			GS.selected_bait = bait.id
			var ground: int = GS.ground_value
			got = GS.helper_gift(pair[0])
			_check(absf(_sum(got.coins) - GS.pack_price(bait.id) * pair[1]) <= 5.0 and GS.ground_value - ground == _sum(got.coins), "%s: %s 한 묶음 값의 %d%% (%s)" % [pair[0], bait.name, pair[1] * 100, got.coins])
	GS.stock = {}
	GS.selected_bait = "bread_white"
	got = GS.helper_gift("rabbit")
	_check(GS.selected_bait == got.bait and GS.can_throw(), "먹이가 하나도 없을 때 받은 선물은 바로 손에 든다")

## 내 스펙 열넷을 하나씩 키우며, 적힌 능력만 적힌 만큼 오르는지 본다 (ADR-047).
func _test_spec() -> void:
	var groups := {}
	for def in IncData.upgrades():
		groups[def.group_name] = int(groups.get(def.group_name, 0)) + 1
		_check(def.max > 0 and def.price > 0 and def.grow > 1.0 and def.step != 0.0 and def.text != "" and def.quip != "", def.id + ": 빈칸 없음")
	_check(groups == {"스텟": 4, "먹이": 5, "휘파람": 5}, "내 스펙 14종 (스텟 4, 먹이 5, 휘파람 5)")
	# 능력 → 단계마다 달라지는 값. 표의 숫자가 바뀌면 여기서 알려 준다.
	var changes := {
		"player_move_speed": func(n: int) -> Dictionary: return {"walk": 4.2 + .5 * n},
		"coin_pickup_radius": func(n: int) -> Dictionary: return {"reach": 1.35 + .6 * n},
		"rummage_coin_mult": func(n: int) -> Dictionary: return {"find": 100.0 * (1.0 + .35 * n)},
		"rummage_cooldown_mult": func(n: int) -> Dictionary: return {"wait": 18.0 * (1.0 - .1 * n)},
		"extra_throw_pieces": func(n: int) -> Dictionary: return {"hand_pieces": 1.0 + n, "hand": 1.0 + IncData.PIECE * n, "ultimate": 250.0 * (1.0 + IncData.PIECE * n)},
		"throw_cooldown_mult": func(n: int) -> Dictionary: return {"pace": 1.0 / (1.0 - .07 * n)},
		"pigeons_per_piece_bonus": func(n: int) -> Dictionary: return {"birds": 4.0 + n, "coins": 10.0 * (4.0 + n)},
		"bait_bag_capacity_mult": func(n: int) -> Dictionary: return {"bag": 25_000.0 if n == 10 else floorf(50.0 * pow(1.8, n))},
		"charge_throw_max_pieces": func(n: int) -> Dictionary: return {"most": maxf(1.0, 3.0 * n), "full": clampf(3.0 * n, 1.0, 9.0)},
		"whistle_radius": func(n: int) -> Dictionary: return {"radius": 13.0 + 3.5 * n},
		"whistle_fever_mult": func(n: int) -> Dictionary: return {"fever": 1.5 + .18 * n},
		"whistle_fever_duration": func(n: int) -> Dictionary: return {"fever_time": 5.0 + 1.5 * n},
		"whistle_coin_mult": func(n: int) -> Dictionary: return {"fever_coins": 1.0 + .18 * n},
		"whistle_cooldown_mult": func(n: int) -> Dictionary: return {"breath": 15.0 * (1.0 - .1 * n)},
	}
	for def in IncData.upgrades():
		_check(changes.has(def.stat), def.id + ": 아는 능력 " + def.stat)
		_fresh()
		var plain := _worth()
		var first: Dictionary = changes[def.stat].call(0)
		for key: String in first:
			_check(is_equal_approx(plain[key], first[key]), "%s: 처음에는 %s (%s)" % [def.name, first[key], plain[key]])
		GS.money = 1_000_000_000
		var spent := 0
		for level in range(1, def.max + 1):
			var price: int = GS.upgrade_price(def.id)
			_check(absf(price / (def.price * pow(def.grow, level - 1)) - 1.0) < .051, "%s %d단계 값 %d" % [def.name, level, price])
			var next: float = GS.ability(def.stat, level)
			_check(GS.buy_upgrade(def.id) and GS.upgrade_level(def.id) == level and is_equal_approx(GS.ability(def.stat), next), "%s: 미리 본 값 그대로 %d단계" % [def.name, level])
			spent += price
			var now := _worth()
			var want: Dictionary = plain.duplicate()
			want.merge(changes[def.stat].call(level), true)
			for key: String in now:
				_check(is_equal_approx(now[key], want[key]), "%s %d단계: %s는 %.3f (나온 값 %.3f)" % [def.name, level, key, want[key], now[key]])
		_check(GS.upgrade_maxed(def.id) and not GS.buy_upgrade(def.id) and GS.money == 1_000_000_000 - spent, def.name + ": 끝까지 키우면 더 사지 않는다")
	# 뒤지기: 다 키우면 평균 3.8배
	_fresh()
	GS.upgrades = {"upg_stat_rummage_luck": 8}
	var found := 0
	for i in 2000:
		found += GS.rummage()
		GS.counts = {}
		GS.companions = {}
	_check(absf(found / 2000.0 / 300.0 - 3.8) < .15, "눈썰미: 뒤져 나온 돈이 3.8배 (×%.2f)" % [found / 2000.0 / 300.0])
	# 황금 음표: 휘파람 피버일 때 떨어진 동전만 비싸진다
	_fresh()
	GS.upgrades = {"upg_whistle_coin_drop": 8}
	GS.stock = {"bread_white": 100}
	GS.tools = {"tool_02_basket": true}
	GS.equip_tool("tool_02_basket")
	_check(_sum(_throw().coins) == 160, "피버가 아니면 그대로")
	GS.do_whistle()
	_check(_sum(_throw().coins) == 380, "휘파람 피버면 2.44배 (10원 단위)")
	# 다 키운 휘파람: 숨은 6초면 돌아오고 피버는 14초라, 계속 불면 끊이지 않는다
	_fresh()
	for def in IncData.upgrades():
		GS.upgrades[def.id] = def.max
	_check(GS.do_whistle() and is_equal_approx(GS.fever_mult(), 2.94) and is_equal_approx(GS.fever_left, 14.0) and is_equal_approx(GS.whistle_cooldown_remaining, 6.0), "다 키운 휘파람: 2.94배로 14초, 6초 뒤에 다시")

## 가방 (v6.1): 담을 수 있는 만큼만 사고, 에코백을 키우면 넓어진다. 한 묶음이 다 들어가지 않으면 되는 만큼만 산다 (v6.5).
func _test_bag() -> void:
	_fresh()
	GS.money = 1_000_000_000
	_check(GS.bag_size() == 50 and GS.bag_room() == 40, "처음 가방은 50칸")
	_check(GS.affordable("bread_white", 20) == 20 and GS.affordable("bread_white", 999) == 40, "담을 수 있는 만큼")
	_check(GS.buy_bait("bread_white", 999) == 40 and GS.stock_total() == 50 and GS.money == 1_000_000_000 - 400, "자리만큼만 담고 그만큼만 낸다")
	_check(GS.buy_bait("bread_white") == 0 and GS.buy_block("bread_white") == "bag", "가득 차면 못 산다")
	GS.stage = 5
	_check(GS.buy_block("bread_baguette") == "bag" and GS.affordable("bread_baguette", 1) == 0, "다른 먹이도 못 담는다")
	var sizes := []
	while not GS.upgrade_maxed("upg_bait_bag_bonus"):
		GS.buy_upgrade("upg_bait_bag_bonus")
		sizes.append(GS.bag_size())
	_check(sizes == [90, 162, 291, 524, 944, 1700, 3061, 5509, 9917, 25_000], "에코백 열 단계: %s" % [sizes])
	_check(GS.bag_room() == 24_950 and GS.buy_bait("bread_baguette", 24_950) == 24_950 and GS.bag_room() == 0, "넓어진 만큼 더 담는다")
	GS.stock = {"bread_white": 25_003}
	_check(GS.bag_room() == 0 and GS.buy_block("bread_white") == "bag", "선물로 넘친 가방에는 더 담지 못한다")
	_fresh()
	_check(GS.buy_block("bread_white") == "money" and GS.buy_block("bread_morning") == "stage", "돈이 없을 때와 아직 열리지 않았을 때")
	GS.money = 57
	_check(GS.buy_block("bread_white") == "" and GS.buy_bait("bread_white") == 5 and GS.money == 7 and GS.count("buys") == 1, "돈이 모자라면 되는 만큼만")

## 자동 재주문 (v6.6): 코끼리 땃쥐가 온 뒤, 고른 먹이가 한 번 던질 만큼도 남지 않으면 같은 것으로 가방을 절반까지 채운다.
func _test_reorder() -> void:
	var orders: Array = []
	var on_order := func(id: String, n: int) -> void: orders.append([id, n])
	GS.bait_reordered.connect(on_order)
	_fresh()
	GS.money = 10_000
	GS.stock = {"bread_white": 1}
	_throw()
	_check(orders.is_empty() and GS.stock_total() == 0, "땃쥐가 오기 전에는 주문하지 않는다")
	_fresh()
	GS._join("elephant_shrew")
	GS.money = 1000
	GS.stock = {"bread_white": 1}
	var ctx: Dictionary = GS.begin_throw()
	_check(orders == [["bread_white", 25]] and GS.stock_of("bread_white") == 25 and GS.money == 750, "마지막 하나를 던지는 순간 가방의 절반이 찬다")
	GS.resolve_throw(ctx)
	_check(GS.stock_of("bread_white") == 25 and GS.can_throw(), "손이 비지 않는다")
	# 큰 도구는 한 번 쏠 만큼이 모자라면 미리 주문한다
	orders.clear()
	GS.tools = {"tool_06_bazooka": true}
	GS.equip_tool("tool_06_bazooka")
	GS.stock = {"bread_white": 19}
	_throw()
	_check(orders == [["bread_white", 25]] and GS.stock_total() == 34, "바주카 한 발(10개)이 안 되면 주문한다")
	GS.equip_tool("tool_01_hand")
	# 돈이 모자라면 되는 만큼 사고, 하나도 못 사면 기다리다가 돈이 모이면 산다
	orders.clear()
	GS.money = 7
	GS.stock = {"bread_white": 1}
	_throw()
	_check(orders.is_empty() and GS.stock_total() == 0 and GS.money == 7, "돈이 모자라면 기다린다")
	GS.collect(20)
	_check(orders == [["bread_white", 2]] and GS.money == 7 and GS.stock_total() == 2, "동전을 주우면 바로 주문한다")
	# 끄면 주문하지 않고, 다시 켜면 빈 가방을 바로 채운다
	orders.clear()
	GS.money = 5000
	GS.set_auto_reorder(false)
	GS.stock = {"bread_white": 1}
	_throw()
	GS.collect(100)
	_check(orders.is_empty() and GS.stock_total() == 0, "꺼 두면 주문하지 않는다")
	GS.set_auto_reorder(true)
	_check(orders.size() == 1 and GS.stock_total() == 25, "다시 켜면 바로 채운다")
	# 다른 먹이로 가방이 거의 차 있으면 가진 먹이로 넘어간다
	orders.clear()
	GS.stage = 1
	GS.stock = {"bread_white": 1, "bread_morning": 45}
	GS.select_bait("bread_white")
	_throw()
	_check(orders.is_empty() and GS.selected_bait == "bread_morning", "자리가 없으면 사지 않고 남은 먹이를 든다")
	GS.stock = {"bread_white": 1, "bread_morning": 5}
	GS.select_bait("bread_white")
	_throw()
	_check(orders.size() == 1 and GS.selected_bait == "bread_white" and GS.stock_of("bread_white") == 25, "자리와 돈이 있으면 던지던 것을 이어서 던진다")
	GS.bait_reordered.disconnect(on_order)

## 손 도구 7단계 (ADR-048 · v6.5): 사면 바로 들고, 한 번에 표에 적힌 수만큼 먹이를 쓰며, 먹이 하나마다 표의 배율만큼 온다.
func _test_tools() -> void:
	_fresh()
	var held: Array = []
	var on_tool := func(id: String) -> void: held.append(id)
	GS.tool_changed.connect(on_tool)
	var tools := IncData.tools()
	_check(GS.equipped_tool_id == "tool_01_hand" and GS.has_tool("tool_01_hand") and GS.tools.is_empty() and tools[0].price == 0, "맨손으로 시작한다")
	_check(not GS.buy_tool("tool_01_hand") and not GS.equip_tool("tool_01_hand"), "맨손은 살 일이 없다")
	_check(tools.map(func(t: Dictionary) -> int: return t.breads) == [1, 3, 2, 4, 1, 10, 25], "도구마다 한 번에 쓰는 먹이")
	for i in range(1, tools.size()):
		var tool: Dictionary = tools[i]
		_check(tool.tier == i + 1 and tool.price > tools[i-1].price and tool.birds > tools[i-1].birds, tool.name + ": 앞의 도구보다 비싸고 좋다")
		_check(ResourceLoader.exists("res://assets/models/gear/%s.glb" % tool.model) and tool.name != "" and tool.text != "", tool.name + ": 모델과 글이 있다")
		GS.money = tool.price - 1
		_check(not GS.buy_tool(tool.id) and not GS.equip_tool(tool.id) and not GS.has_tool(tool.id), tool.name + ": 돈이 모자라면 못 산다")
		GS.money = tool.price
		_check(GS.buy_tool(tool.id) and GS.money == 0 and GS.equipped_tool_id == tool.id and held == [tool.id], tool.name + ": 사면 바로 든다")
		GS.money = tool.price
		_check(not GS.buy_tool(tool.id) and GS.money == tool.price, tool.name + ": 한 번만 산다")
		held.clear()
		GS.stage = 0
		_check(is_equal_approx(GS.throw_speed(), tool.rate) and is_equal_approx(GS.find_unit(), 100.0 * tool.birds * tool.breads), tool.name + ": 빠르기와 뒤져서 나오는 동전")
		GS.pigeons = 0
		GS._carry = 0.0
		GS.stock = {"bread_white": 50}
		var ctx: Dictionary = GS.begin_throw()
		_check(ctx.pieces == tool.pieces and ctx.tool.id == tool.id and ctx.used == tool.breads and GS.stock_of("bread_white") == 50 - tool.breads, "%s: 한 번에 먹이 %d개" % [tool.name, tool.breads])
		var result: Dictionary = GS.resolve_throw(ctx)
		var birds: float = 4.0 * tool.breads * tool.birds
		_check(result.birds == int(birds + .000001), "%s: 식빵으로 비둘기 %d마리 (%d)" % [tool.name, int(birds), result.birds])
		_check(_sum(result.coins) == roundi(birds * IncData.WON_PER_BIRD / 10.0) * 10 and result.coins.size() <= IncData.TOOL_COIN_COUNT[i], "%s: 동전 %s" % [tool.name, result.coins])
		# 먹이가 모자라면 남은 것을 모두 던지고, 그만큼만 온다
		GS._carry = 0.0
		var few: int = maxi(1, tool.breads / 2)
		GS.stock = {"bread_white": few}
		ctx = GS.begin_throw()
		_check(ctx.used == few and ctx.is_last and GS.stock_total() == 0 and GS.resolve_throw(ctx).birds == int(4.0 * few * tool.birds + .000001), "%s: %d개만 남아도 그만큼 던진다" % [tool.name, few])
		GS.companions = {}
		GS.counts = {}
	_check(GS.tools.size() == 6 and IncData.get_tool("tool_08_orbital").is_empty() and not GS.equip_tool("tool_08_orbital"), "살 수 있는 도구는 여섯. 필살기는 손에 들지 않는다")
	held.clear()
	_check(GS.equip_tool("tool_01_hand") and not GS.equip_tool("tool_01_hand") and GS.equip_tool("tool_04_racket") and held == ["tool_01_hand", "tool_04_racket"], "산 도구는 언제든 바꿔 든다")
	# 한 손에 와르르: 다섯 조각이 더 날아가면 비둘기도 동전도 그만큼 더 온다
	GS.stock = {"bread_white": 50}
	GS.money = 1_000_000
	for i in 5:
		GS.buy_upgrade("upg_bait_pieces")
	_check(is_equal_approx(GS.hand_power(), 3.8 * (1.0 + 5 * IncData.PIECE)) and _sum(_throw().coins) == 850, "다섯 조각 더: ×%.2f" % GS.hand_power())
	GS.tool_changed.disconnect(on_tool)

## 꾹 눌러 던지기 (v6.4): 배우면 누르고 있는 동안 먹이가 하나씩 모이고, 놓으면 모은 만큼 한꺼번에 던진다.
func _test_charge() -> void:
	_fresh()
	GS.stock = {"bread_white": 50}
	_check(not GS.can_charge() and GS.throw_least() == 1 and GS.throw_most() == 1 and is_equal_approx(GS.charged(99.0), 1.0), "배우기 전에는 모이지 않는다")
	_check(GS.begin_throw(15).used == 1, "배우기 전에는 하나씩만")
	for tool in IncData.tools():
		for level in [1, 3, 5]:
			_fresh()
			GS.stock = {"bread_white": 50}
			GS.upgrades = {"upg_bait_charge": level}
			GS.tools = {tool.id: true}
			GS.equip_tool(tool.id)
			if GS.streams():
				_check(tool.id == "tool_05_blower" and not GS.can_charge() and GS.throw_most() == IncData.BLOWER_MOST + level, "송풍기는 모으지 않고 누르는 동안 바람이 세진다")
				_check(is_equal_approx(GS.charged(0.0), 1.0) and is_equal_approx(GS.charged(IncData.BLOWER_SPIN), 2.0) and is_equal_approx(GS.charged(99.0), 1.0 + level), "송풍기: 한 번에 1개에서 %d개까지" % [1 + level])
				continue
			var most: int = tool.breads - 1 + 3 * level
			_check(GS.can_charge() and GS.throw_least() == tool.breads and GS.throw_most() == most, "%s Lv.%d: 한 번에 %d개까지" % [tool.name, level, most])
			var full: float = IncData.CHARGE_PART * GS.throw_seconds() * (most - tool.breads) / tool.breads
			var tap: float = IncData.CHARGE_AFTER
			_check(is_equal_approx(GS.charged(0.0), tool.breads) and is_equal_approx(GS.charged(tap), tool.breads) and is_equal_approx(GS.charged(tap + full * .5), (tool.breads + most) * .5), "%s Lv.%d: 톡 누르면 평소만큼, 꾹 누르면 고르게 모인다" % [tool.name, level])
			_check(is_equal_approx(GS.charged(tap + full), most) and is_equal_approx(GS.charged(99.0), most) and full < 9.0, "%s Lv.%d: %.1f초면 다 모이고 더 넘치지 않는다" % [tool.name, level, full])
			# 모아 던지면 여러 번 나눠 던지는 것보다 빠르다
			_check((GS.throw_seconds() + full) / most < GS.throw_seconds() / tool.breads or most == tool.breads, "%s Lv.%d: 모아 던지는 쪽이 빠르다" % [tool.name, level])
			GS._carry = 0.0
			var ctx: Dictionary = GS.begin_throw(most)
			_check(ctx.used == most and GS.stock_of("bread_white") == 50 - most and is_equal_approx(ctx.share, most), "%s Lv.%d: 모은 만큼 쓴다" % [tool.name, level])
			var got: Dictionary = GS.resolve_throw(ctx)
			_check(got.birds == int(4.0 * most * tool.birds + .000001) and GS.count("throws") == 1, "%s Lv.%d: 모은 만큼 온다" % [tool.name, level])
			_check(got.coins.size() == clampi(_sum(got.coins) / 100, 1, IncData.TOOL_COIN_COUNT[tool.tier - 1] + mini(most - tool.breads, IncData.CHARGE_COINS)), "%s Lv.%d: 동전도 더 잘게 나뉜다 (%d개)" % [tool.name, level, got.coins.size()])
			GS.stock = {"bread_white": 50}
			_check(GS.begin_throw(1).used == tool.breads, "%s Lv.%d: 살짝 누르면 평소만큼" % [tool.name, level])
	_fresh()
	GS.upgrades = {"upg_bait_charge": 5}
	GS.stock = {"bread_white": 4}
	_check(is_equal_approx(GS.charged(99.0), 4.0) and GS.begin_throw(15).used == 4 and GS.stock_total() == 0, "가진 것보다 많이 모이지 않는다")

## 맨손으로 빨리 던지는 과자와 사료: 한 줌(먹이 하나)을 여러 번에 나눠 던져도 모두 합치면 한 줌만큼 온다.
func _test_quick() -> void:
	for bait in IncData.BAITS:
		_fresh()
		GS.stage = 7
		GS.stock = {bait.id: 4}
		GS.selected_bait = bait.id
		var won := 0
		for i in int(bait.quick) * 2:
			_check(GS.stock_of(bait.id) == 4 - i / int(bait.quick), "%s: %d번째" % [bait.name, i + 1])
			won += _sum(_throw().coins)
		var full: float = bait.birds * 2.0
		_check(GS.stock_of(bait.id) == 2 and GS.pigeons == int(full), "%s: 두 줌에 비둘기 %d마리" % [bait.name, GS.pigeons])
		_check(absf(won / (full * IncData.WON_PER_BIRD) - 1.0) < (.35 if bait.quick > 1 else .001), "%s: 두 줌에 동전 %d (10원보다 잘게는 나누지 않는다)" % [bait.name, won])
	# 도구에 넣어 쏘면 도구가 쓰는 만큼 쓴다. 던지던 줌은 이어진다.
	_fresh()
	GS.stage = 5
	GS.stock = {"snack_popcorn": 6}
	GS.selected_bait = "snack_popcorn"
	_throw()
	GS.tools = {"tool_03_slingshot": true}
	GS.equip_tool("tool_03_slingshot")
	_throw()
	_check(GS.stock_of("snack_popcorn") == 4, "새총으로 쏘면 한 번에 둘")
	# 한 줌을 던지다 말고 꾹 눌러 던지면, 이미 던진 조각만큼은 빼고 센다
	GS.equip_tool("tool_01_hand")
	GS.upgrades = {"upg_bait_charge": 1}
	var ctx: Dictionary = GS.begin_throw(3)
	_check(ctx.used == 3 and is_equal_approx(ctx.share, 3.0 - 1.0 / 6.0) and GS.stock_of("snack_popcorn") == 1, "꾹 눌러 세 줌: 던지다 만 줌은 남은 만큼만")
	GS.resolve_throw(ctx)
	_check(is_equal_approx(GS.begin_throw().share, 1.0 / 6.0) and GS.stock_of("snack_popcorn") == 1, "다음은 새 줌부터")

## 자동 살포기 4종 (ADR-049 · v6.5): 사면 광장에 서고, 빵통에 빵을 채워 줘야 돈다. 키우면 빨라지고 빵통이 커진다.
func _test_dispensers() -> void:
	_fresh()
	var fired: Array = []
	var grew: Array = []
	var on_fire := func(id: String, ctx: Dictionary) -> void: fired.append([id, ctx])
	var on_grow := func(id: String, level: int) -> void: grew.append([id, level])
	GS.dispenser_fired.connect(on_fire)
	GS.dispenser_grew.connect(on_grow)
	GS.advance(10.0)
	_check(fired.is_empty() and GS.fill_tank("auto_01_sprinkler") == 0 and GS.stock_total() == 10, "사기 전에는 아무 일도 없다")
	var last := {"price": 0, "birds": 0.0, "tank": 0}
	for machine in IncData.dispensers():
		_check(machine.price > last.price and machine.birds > last.birds and machine.tank > last.tank and machine.max == 10 and machine.tall > .3, machine.name + ": 앞의 것보다 비싸고 좋다")
		_check(ResourceLoader.exists("res://assets/models/gear/%s.glb" % machine.model) and machine.text.length() > 30 and machine.fast < machine.slow, machine.name + ": 모델과 글이 있다 (%s)" % machine.text)
		last = machine
		_fresh()
		fired.clear()
		grew.clear()
		GS.money = machine.price - 1
		_check(not GS.buy_dispenser(machine.id) and GS.dispenser_level(machine.id) == 0, machine.name + ": 돈이 모자라면 못 산다")
		GS.money = machine.price
		_check(GS.buy_dispenser(machine.id) and GS.money == 0 and grew == [[machine.id, 1]], machine.name + ": 사면 1단계로 선다")
		GS.advance(60.0)
		_check(fired.is_empty() and GS.tank_of(machine.id) == 0 and GS.tank_low(machine.id), machine.name + ": 빵통이 비어 있으면 돌지 않는다")
		GS.stock = {"bread_white": 1000}
		_check(GS.fill_tank(machine.id) == machine.tank and GS.stock_of("bread_white") == 1000 - machine.tank and GS.tank_room(machine.id) == 0, "%s: 손으로 채우면 가방의 먹이 %d개가 들어간다" % [machine.name, machine.tank])
		_check(GS.fill_tank(machine.id) == 0 and GS.stock_of("bread_white") == 1000 - machine.tank, machine.name + ": 가득 차면 더 들어가지 않는다")
		GS.advance(IncData.TANK_START - .01)
		_check(fired.is_empty(), machine.name + ": 때가 되기 전에는 뿌리지 않는다")
		GS.advance(.02)
		_check(fired.size() == 1 and fired[0][0] == machine.id and fired[0][1].pieces == machine.pieces and GS.tank_of(machine.id) == machine.tank - machine.breads, "%s: 한 번에 먹이 %d개" % [machine.name, machine.breads])
		GS.paused = true
		GS.advance(60.0)
		_check(fired.size() == 1, machine.name + ": 메뉴에서는 쉰다")
		GS.paused = false
		GS.advance(machine.slow - .03)
		_check(fired.size() == 1, machine.name + ": 아직")
		GS.advance(.04)
		_check(fired.size() == 2, "%s: %.1f초마다" % [machine.name, machine.slow])
		# 던진 횟수는 건드리지 않고, 동전은 하나로 떨어진다
		GS._carry = 0.0
		var birds: float = 4.0 * machine.breads * machine.birds
		var result: Dictionary = GS.resolve_throw(fired[0][1])
		_check(result.birds == int(birds + .000001) and GS.count("throws") == 0, "%s: 비둘기 %d마리" % [machine.name, result.birds])
		_check(result.coins.size() == 1 and absf(result.coins[0] - birds * IncData.WON_PER_BIRD) <= 5.0, "%s: 동전은 하나 (%s)" % [machine.name, result.coins])
		var step: float = pow(machine.fast / machine.slow, 1.0 / 9.0)
		for level in range(2, machine.max + 1):
			var price: int = GS.dispenser_price(machine.id)
			_check(absf(price / (machine.price * pow(machine.grow, level - 1)) - 1.0) < .051, "%s %d단계 값 %d" % [machine.name, level, price])
			var next := [GS.dispenser_every(machine.id, level), GS.tank_size(machine.id, level)]
			_check(is_equal_approx(next[0] / GS.dispenser_every(machine.id), step) and next[1] == GS.tank_size(machine.id) + machine.tank_grow, "%s %d단계: 빨라지고 빵통이 커진다" % [machine.name, level])
			GS.money = price
			_check(GS.buy_dispenser(machine.id) and GS.money == 0 and next == [GS.dispenser_every(machine.id), GS.tank_size(machine.id)], "%s %d단계: 미리 본 값 그대로" % [machine.name, level])
		GS.money = 1_000_000_000_000
		_check(GS.dispenser_maxed(machine.id) and not GS.buy_dispenser(machine.id) and is_equal_approx(GS.dispenser_every(machine.id), machine.fast), "%s: 10단계가 끝 (%.1f초마다)" % [machine.name, machine.fast])
		# 끝 단계에서는 한 프레임이 길어도 밀린 만큼 다 뿌린다
		GS.stock = {"bread_white": 100_000}
		GS.tanks = {}
		GS.fill_tank(machine.id)
		fired.clear()
		for i in 20:
			GS.advance(.5)
		_check(absf(fired.size() - 10.0 / machine.fast) <= 1.5, "%s: 10초에 %d번" % [machine.name, fired.size()])
	# 넷이 함께 돌아도 저마다 제 박자를 지킨다
	_fresh()
	GS.stock = {"bread_white": 100_000}
	for machine in IncData.dispensers():
		GS.dispensers[machine.id] = 1
		GS.fill_tank(machine.id)
	fired.clear()
	for i in 400:
		GS.advance(.05)
	for machine in IncData.dispensers():
		var times := fired.filter(func(f: Array) -> bool: return f[0] == machine.id).size()
		_check(absf(times - 20.0 / machine.slow) <= 1.0, "%s: 20초에 %d번" % [machine.name, times])
	GS.dispenser_fired.disconnect(on_fire)
	GS.dispenser_grew.disconnect(on_grow)

## 빵통 (v6.5): 넣은 차례로 나오고, 다 쓰면 멈춘다. 채워 주면 다시 돈다. 고슴도치가 오면 1.5배로 담는다.
func _test_tanks() -> void:
	var fired: Array = []
	var on_fire := func(_id: String, ctx: Dictionary) -> void: fired.append([ctx.bait_def.id, ctx.used])
	var told: Array = []
	var on_tank := func(id: String) -> void: told.append([id, GS.tank_of(id)])
	GS.dispenser_fired.connect(on_fire)
	GS.tank_changed.connect(on_tank)
	for machine in IncData.dispensers():
		_fresh()
		fired.clear()
		told.clear()
		GS.dispensers = {machine.id: 1}
		GS.stock = {"bread_white": 5000}
		GS.fill_tank(machine.id)
		var full: int = GS.tank_size(machine.id)
		_check(full == machine.tank and told == [[machine.id, full]] and not GS.tank_low(machine.id), "%s: 가득 (%d개)" % [machine.name, full])
		while GS.tank_of(machine.id) > full / 2:
			GS.advance(.05)
		_check(GS.tank_low(machine.id) and told.size() == 1, machine.name + ": 반이 남으면 채울 때다")
		for i in 2400:
			GS.advance(.05)
		_check(fired.size() == full / machine.breads and GS.tank_of(machine.id) == 0 and told[-1] == [machine.id, 0] and told.size() == 2, "%s: %d번 뿌리고 멈춘다" % [machine.name, fired.size()])
		GS.fill_tank(machine.id)
		GS.advance(IncData.TANK_START + .01)
		_check(GS.tank_of(machine.id) == full - machine.breads and told[-1] == [machine.id, full], machine.name + ": 채우면 다시 돈다")
		GS._join("hedgehog")
		_check(GS.tank_size(machine.id) == int(full * 1.5) and GS.fill_tank(machine.id) == int(full * 1.5) - full + machine.breads, machine.name + ": 고슴도치가 오면 1.5배로 담는다")
	# 먹이가 섞여도 먼저 넣은 것부터 나오고, 끝에 모자란 만큼은 그만큼만 뿌린다
	_fresh()
	GS.stage = 5
	GS.dispensers = {"auto_03_feeder_booth": 1}
	GS.stock = {"bread_white": 12, "bread_baguette": 9}
	fired.clear()
	_check(GS.fill_tank("auto_03_feeder_booth") == 12 and GS.selected_bait == "bread_baguette" and GS.fill_tank("auto_03_feeder_booth") == 9, "가방에 있는 만큼만 들어간다")
	_check(GS.tank_of("auto_03_feeder_booth") == 21 and GS.stock_total() == 0 and GS.fill_tank("auto_03_feeder_booth") == 0, "빈 가방으로는 채우지 못한다")
	GS.advance(60.0)
	_check(fired == [["bread_white", 8], ["bread_white", 4], ["bread_baguette", 8], ["bread_baguette", 1]], "넣은 차례대로 나온다 %s" % [fired])
	_check(not GS.tank_low("auto_02_catapult") and GS.fill_tank("auto_02_catapult") == 0, "세우지 않은 살포기는 채울 일이 없다")
	GS.dispenser_fired.disconnect(on_fire)
	GS.tank_changed.disconnect(on_tank)

## 담당 동물의 심부름 (v6.5): 가방에서 빵을 챙겨 빵통에 붓는다. 손에 든 먹이는 절반까지만 가져간다.
func _test_errands() -> void:
	_fresh()
	GS.stage = 5
	GS.dispensers = {"auto_02_catapult": 1}      # 빵통 40개
	GS.stock = {"bread_white": 6, "bread_garlic": 10, "bread_baguette": 40}
	GS.select_bait("bread_baguette")
	_check(GS.errand_ready("auto_02_catapult") and not GS.errand_ready("auto_01_sprinkler"), "빵통이 비었으면 채우러 온다")
	_check(GS.pack_errand("auto_02_catapult") == 36 and GS.stock == {"bread_baguette": 20}, "안 쓰는 먹이를 먼저, 고른 먹이는 절반까지 (%s)" % [GS.stock])
	_check(not GS.errand_ready("auto_02_catapult") and GS.tank_of("auto_02_catapult") == 0, "가는 동안에는 또 부르지 않는다")
	_check(int(GS.to_save().stock.bread_garlic) == 10 and int(GS.to_save().stock.bread_baguette) == 40, "가는 길에 꺼도 빵을 잃지 않는다")
	GS.deliver_errand("auto_02_catapult")
	_check(GS.tank_of("auto_02_catapult") == 36 and GS.tanks["auto_02_catapult"] == [["bread_white", 6], ["bread_garlic", 10], ["bread_baguette", 20]], "빵통에 붓는다")
	GS.deliver_errand("auto_02_catapult")
	_check(GS.tank_of("auto_02_catapult") == 36, "두 번 붓지 않는다")
	# 휘파람에 불려 가면 들고 있던 빵은 가방으로 돌아온다
	GS.tanks = {}
	GS.stock = {"bread_baguette": 44}
	GS.pack_errand("auto_02_catapult")
	GS.cancel_errand("auto_02_catapult")
	_check(GS.stock == {"bread_baguette": 44} and GS.errand_ready("auto_02_catapult"), "그만두면 빵은 그대로다")
	# 조금씩 가져가며 쉴 새 없이 오가지 않는다: 다섯 번 뿌릴 만큼(20개)은 되어야 나선다
	GS.stock = {"bread_baguette": 38}
	_check(not GS.errand_ready("auto_02_catapult"), "절반이 다섯 번 뿌릴 만큼이 안 되면 기다린다")
	GS.stock = {"bread_baguette": 38, "bread_white": 1}
	_check(GS.errand_ready("auto_02_catapult"), "안 쓰는 먹이까지 더해 그만큼이 되면 나선다")
	# 하나만 남은 먹이는 가져가지 않는다: 던질 것이 없어지지 않게
	GS.stock = {"bread_baguette": 1}
	_check(not GS.errand_ready("auto_02_catapult") and GS.pack_errand("auto_02_catapult") == 0 and GS.stock_total() == 1, "마지막 하나는 내 것")
	GS.stock = {}
	_check(not GS.errand_ready("auto_02_catapult"), "빈 가방에서는 가져갈 것이 없다")
	# 땃쥐가 있으면 모자란 빵을 주문해서 가져간다
	GS._join("elephant_shrew")
	GS.upgrades = {"upg_bait_bag_bonus": 5}
	GS.money = 1_000_000
	GS.stock = {"bread_baguette": 30}
	_check(GS.errand_ready("auto_02_catapult") and GS.pack_errand("auto_02_catapult") == 40 and GS.stock_of("bread_baguette") == 30 + 472 - 40, "땃쥐가 있으면 주문해서 채운다 (%s)" % [GS.stock])
	GS.deliver_errand("auto_02_catapult")
	_check(GS.tank_room("auto_02_catapult") == 0 and not GS.errand_ready("auto_02_catapult"), "가득 차면 쉰다")

## 필살기 (v6.6): 사면 언제든 쓰고, 고른 먹이 100개를 뭉쳐 떨어뜨린다. 손에 든 도구와 따로 논다.
func _test_ultimate() -> void:
	var seen: Array = []
	var on_ready := func() -> void: seen.append("ready")
	var on_rush := func(sec: float) -> void: seen.append(sec)
	GS.ultimate_ready.connect(on_ready)
	GS.rush_changed.connect(on_rush)
	_fresh()
	GS.stock = {"bread_white": 1000}
	_check(not GS.can_ultimate() and GS.begin_ultimate().is_empty() and GS.stock_total() == 1000, "사기 전에는 쓸 수 없다")
	GS.money = 3_500_000_000 - 1
	_check(not GS.buy_ultimate(), "돈이 모자라면 못 산다")
	var price := 3.5e9
	var waits := [90.0, 78.75, 67.5, 56.25, 45.0]
	for level in range(1, 6):
		_check(absf(GS.ultimate_price() / price - 1.0) < .051, "필살기 %d단계 값 %d" % [level, GS.ultimate_price()])
		GS.money = GS.ultimate_price()
		_check(GS.buy_ultimate() and GS.money == 0 and GS.ultimate == level, "%d단계" % level)
		_check(is_equal_approx(GS.ultimate_cooldown(), waits[level-1]) and is_equal_approx(GS.ultimate_power(), 250.0 * (1.0 + .5 * (level - 1))), "%d단계: %.2f초마다 ×%.0f" % [level, GS.ultimate_cooldown(), GS.ultimate_power()])
		price *= 2.5
	GS.money = 1_000_000_000_000
	_check(GS.ultimate_maxed() and not GS.buy_ultimate(), "5단계가 끝")
	# 쓰면 먹이 100개가 나가고, 손은 그대로 던질 수 있다
	_fresh()
	GS.ultimate = 1
	GS.stock = {"bread_white": 350}
	GS.tools = {"tool_02_basket": true}
	GS.equip_tool("tool_02_basket")
	var ctx: Dictionary = GS.begin_ultimate()
	_check(ctx.used == 100 and GS.stock_total() == 250 and is_equal_approx(GS.ultimate_left, 90.0) and GS.count("throws") == 0, "먹이 100개를 쓰고 90초를 기다린다")
	_check(not GS.can_ultimate() and GS.begin_ultimate().is_empty(), "다시 찰 때까지 못 쓴다")
	_check(GS.can_throw() and GS.begin_throw().used == 3 and GS.equipped_tool_id == "tool_02_basket", "날아오는 동안에도 도구로 던진다")
	_check(int(GS.to_save().stock.bread_white) == 350, "날아오는 중에 꺼도 먹이를 잃지 않는다")
	GS._pending.erase(ctx.throw_id + 1)
	GS.throw_locked = false
	GS._carry = 0.0
	var result: Dictionary = GS.resolve_throw(ctx)
	_check(result.birds == int(4.0 * 100 * 250 * 1.5 * IncData.RUSH) and result.coins.size() == 20, "떨어지면 비둘기 대군이 몰려온다 (%d마리, 동전 %d개)" % [result.birds, result.coins.size()])
	_check(is_equal_approx(GS.fever_left, 5.0) and GS.can_whistle() and GS.count("whistles") == 0 and seen == [IncData.RUSH_SECONDS], "휘파람을 쓰지 않고 피버가 켜진다")
	GS.advance(5.1)
	_check(is_equal_approx(GS.fever_mult(), IncData.RUSH), "휘파람 피버가 끝나도 대군은 조금 더 온다")
	GS.advance(5.0)
	_check(is_equal_approx(GS.fever_mult(), 1.0) and seen == [IncData.RUSH_SECONDS, 0.0], "%.0f초 뒤에는 원래대로" % IncData.RUSH_SECONDS)
	GS.paused = true
	GS.advance(500.0)
	_check(not GS.can_ultimate(), "메뉴에서는 차지 않는다")
	GS.paused = false
	GS.advance(80.0)
	_check(GS.can_ultimate() and seen == [IncData.RUSH_SECONDS, 0.0, "ready"], "90초 뒤에 다시 쓴다")
	# 먹이가 모자라면 있는 만큼, 하나도 없으면 쓰지 않는다
	GS.stock = {"bread_white": 30}
	ctx = GS.begin_ultimate()
	_check(ctx.used == 30 and is_equal_approx(ctx.share, 30.0) and GS.stock_total() == 0, "30개만 있으면 30개만큼")
	GS.throw_failsafe_sec = 5.0
	ctx.late = 5.0
	var before: int = GS.pigeons
	GS.advance(5.1)
	_check(GS.pigeons > before and GS._pending.is_empty(), "연출이 멈춰도 저절로 떨어진다")
	GS.throw_failsafe_sec = 1e9
	GS.ultimate_left = 0.0
	_check(not GS.can_ultimate(), "빈 가방으로는 쓸 수 없다")
	GS.ultimate_ready.disconnect(on_ready)
	GS.rush_changed.disconnect(on_rush)

## 휘파람 (v5.9): 15초에 한 번, 불 때마다 5초 피버. 숨이 차면 불 수 없고 센 횟수도 그대로다.
func _test_whistle() -> void:
	var seen := []
	var on_ready := func() -> void: seen.append("ready")
	var on_echo := func() -> void: seen.append("echo")
	GS.whistle_ready.connect(on_ready)
	GS.whistle_echoed.connect(on_echo)
	_fresh()
	_check(GS.can_whistle() and GS.do_whistle() and is_equal_approx(GS.fever_mult(), 1.5) and is_equal_approx(GS.fever_left, 5.0), "휘파람: 1.5배로 5초")
	_check(not GS.can_whistle() and not GS.do_whistle() and GS.count("whistles") == 1 and is_equal_approx(GS.whistle_cooldown_remaining, 15.0), "숨을 고르는 동안에는 불 수 없다")
	GS.advance(5.1)
	_check(is_equal_approx(GS.fever_mult(), 1.0) and not GS.can_whistle(), "피버가 끝나도 아직 숨이 차다")
	GS.advance(9.8)
	_check(not GS.do_whistle() and seen.is_empty(), "15초가 되기 전")
	GS.advance(.2)
	_check(seen == ["ready"] and GS.can_whistle() and GS.do_whistle(), "15초 뒤에는 다시 분다")
	GS.paused = true
	GS.advance(60.0)
	_check(not GS.can_whistle(), "메뉴에서는 숨도 돌지 않는다")
	GS.paused = false
	# 앵무새: 3초 뒤에 한 번 더 따라 부른다. 숨은 그대로 돌고 센 횟수도 늘지 않는다.
	_fresh()
	seen.clear()
	GS._join("parrot")
	GS.do_whistle()
	GS.advance(2.9)
	_check(seen.is_empty() and is_equal_approx(GS.fever_left, 2.1), "아직 따라 부르지 않았다")
	GS.advance(.2)
	_check(seen == ["echo"] and absf(GS.fever_left - 4.9) < .11 and GS.count("whistles") == 1 and is_equal_approx(GS.whistle_cooldown_remaining, 11.9), "앵무새가 따라 부르면 피버가 새로 찬다")
	GS.advance(5.1)
	_check(is_equal_approx(GS.fever_mult(), 1.0) and seen == ["echo"], "한 번만 따라 부른다")
	GS.whistle_ready.disconnect(on_ready)
	GS.whistle_echoed.disconnect(on_echo)

## 이웃 셋: 휘파람 소리에 얼굴을 내밀고, 쓰다듬으면 동전을 놓고 간다. 동료가 되지는 않는다.
func _test_neighbors() -> void:
	_fresh()
	var seen := {}
	for i in 60:
		seen[GS.next_stray()] = true
	_check(seen.size() == 3 and seen.has("rat_chef") and seen.has("cat_base") and seen.has("cat_calico"), "이웃 셋이 번갈아 놀러 온다")
	var got: Array = GS.pet_stray()
	_check(_sum(got) == 300 and got.size() <= 5 and GS.ground_value == 300 and GS.count("pets") == 1, "쓰다듬으면 뒤지기 세 번쯤의 동전 (%s)" % [got])
	_check(GS.companions.is_empty() and is_equal_approx(GS.fever_mult(), 1.0), "동료가 되거나 피버를 켜지는 않는다")
	GS.tools = {"tool_05_blower": true}
	GS.equip_tool("tool_05_blower")
	_check(_sum(GS.pet_stray()) == roundi(3.0 * GS.find_unit() / 100.0) * 100 and GS.find_unit() > 600.0, "좋은 도구를 들면 선물도 커진다")

func _test_save() -> void:
	_fresh()
	GS.add_pigeons(9_007_199_254_740_993)
	GS.companions = {"sparrow": 1, "rat": 2, "cat": 3}
	GS.money = 9_007_199_254_740_995
	GS.money_earned = 9_007_199_254_740_997
	GS.stock = {"bread_white": 3, "bread_loaf": 5}
	GS.selected_bait = "bread_loaf"
	GS.upgrades = {"upg_bait_power": 2}
	GS.set_auto_reorder(false)
	GS.tools = {"tool_02_basket": true, "tool_05_blower": true}
	GS.equipped_tool_id = "tool_02_basket"
	GS.dispensers = {"auto_01_sprinkler": 3, "auto_04_bread_turret": 1}
	GS.tanks = {"auto_01_sprinkler": [["bread_white", 7], ["bread_loaf", 4]]}
	GS.ultimate = 2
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
	_check(GS.stock_of("bread_loaf") == 5 and GS.selected_bait == "bread_loaf", "먹이와 고른 먹이")
	_check(GS.upgrade_level("upg_bait_power") == 2 and GS.skin_on("santa") and not GS.auto_reorder, "강화 · 스킨 · 자동 재주문")
	_check(GS.can_whistle() and GS.can_ultimate() and GS.ultimate == 2, "다시 켜면 숨도 필살기도 차 있다")
	_check(GS.tank_of("auto_01_sprinkler") == 11 and GS.tanks["auto_01_sprinkler"][1] == ["bread_loaf", 4] and GS.tank_of("auto_04_bread_turret") == 0, "빵통에 든 빵은 그대로다")
	_check(GS.tools.size() == 2 and GS.equipped_tool_id == "tool_02_basket" and is_equal_approx(GS.throw_speed(), IncData.get_tool("tool_02_basket").rate) and GS.dispensers == {"auto_01_sprinkler": 3, "auto_04_bread_turret": 1}, "도구와 살포기")
	var fired := [0]
	var on_fire := func(_id: String, _ctx: Dictionary) -> void: fired[0] += 1
	GS.dispenser_fired.connect(on_fire)
	GS.advance(.05)
	_check(fired[0] == 0, "자리를 비운 동안 밀린 살포는 없다")
	GS.dispenser_fired.disconnect(on_fire)
	var here := IncData.companions().filter(func(def: Dictionary) -> bool: return def.by == "pigeons_total" or def.id in ["cat", "rat"])
	_check(GS.companions.size() == here.size(), "이미 조건을 채운 동료는 알리지 않고 와 있다 (%d)" % GS.companions.size())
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
	_check(GS.money == 500 + 419_192 + 17_460 + 12_000_000, "도우미를 키우고 없어진 강화와 장비를 사는 데 쓴 돈은 돌려준다 (%d)" % GS.money)
	_check(GS.upgrades == {"upg_stat_coin_magnet": 4, "upg_bait_pieces": 5, "upg_bait_rate": 2}, "키우던 자석 · 한 움큼 · 빠른 손은 같은 능력으로 이어진다")
	_check(["cat", "rat", "rabbit", "chick", "white_duck"].all(GS.has_companion) and not ["hamster", "chipmunk", "raccoon", "dog", "mallard_duck"].any(GS.has_companion), "키우던 도우미와 조건을 채운 동료가 와 있다")
	_check(GS.skin_on("santa") and GS.tools.is_empty() and GS.equipped_tool_id == "tool_01_hand" and GS.stock_of("bread_garlic") == 7, "스킨 · 맨손 · 먹이")
	_check(noisy[0] == 0, "불러오면서 알림이 쏟아지지 않는다")
	_check(int(GS.to_save().version) == GS.SAVE_VERSION, "다시 저장하면 새 형식")

	# v5.8 저장: 키우던 동료 넷은 그냥 동료로 남고, 거기에 쓴 돈을 돌려준다. 새 가방보다 많던 먹이는 그대로 둔다.
	old = {"version": 6, "pigeons": "3000", "money": "1000", "earned": "90000", "stage": 2, "stock": {"bread_white": 120}, "selected": "bread_white",
		"companions": {"rat": 1, "sparrow": 2, "dog": 3, "cat": 4}, "levels": {"rat": 3, "dog": 2, "cat": 1}, "upgrades": {"upg_bait_power": 3, "upg_whistle_fever": 99},
		"tools": ["tool_02_basket"], "equipped_tool_id": "tool_02_basket", "dispensers": {"auto_01_sprinkler": 2}, "skins": {}, "liked": [], "counts": {"throws": "90"}, "ground": "40"}
	f = FileAccess.open(GS.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	_check(GS.load_game() and GS.pigeons == 3000 and GS.money == 1000 + 4800 + 3000, "키우던 동료에 쓴 돈은 돌려준다 (%d)" % GS.money)
	_check(GS.stock_total() == 120 and GS.bag_room() == 0 and GS.upgrade_level("upg_bait_power") == 3 and GS.upgrade_level("upg_whistle_fever") == 8, "먹이와 강화는 그대로 (끝 단계까지만)")
	_check(GS.has_companion("dog") and GS.has_companion("crow") and GS.has_companion("chick") and not GS.has_companion("chicken") and GS.auto_reorder, "동료는 그대로고, 새 표에서 조건을 채운 친구가 더 와 있다")
	_check(GS.equipped_tool_id == "tool_02_basket" and GS.dispenser_level("auto_01_sprinkler") == 2 and noisy[0] == 0, "도구와 살포기")

	# v6.3 저장: 궤도 호출기를 손에 들고 있었으면 필살기 1단계가 되고, 손에는 그다음으로 좋은 도구를 든다. 살포기는 빵통이 찬 채로 이어진다.
	old = {"version": 7, "pigeons": "700000000", "money": "1000", "earned": "9000000000", "stage": 8, "stock": {"bread_loaf": 900}, "selected": "bread_loaf",
		"companions": {"rat": 1, "hedgehog": 2}, "upgrades": {"upg_bait_power": 10}, "tools": ["tool_02_basket", "tool_06_bazooka", "tool_08_orbital"], "equipped_tool_id": "tool_08_orbital",
		"dispensers": {"auto_01_sprinkler": 10, "auto_03_feeder_booth": 2}, "skins": {}, "liked": [], "counts": {}, "ground": "0", "auto_reorder": true}
	f = FileAccess.open(GS.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	_check(GS.load_game() and GS.ultimate == 1 and GS.equipped_tool_id == "tool_06_bazooka" and GS.tools.size() == 2, "궤도 호출기는 필살기로 바뀐다 (%s, %s)" % [GS.equipped_tool_id, GS.tools])
	_check(GS.tank_room("auto_01_sprinkler") == 0 and GS.tank_room("auto_03_feeder_booth") == 0 and GS.stock_of("bread_loaf") == 900, "돌고 있던 살포기는 빵통이 찬 채로 이어진다")
	_check(GS.can_ultimate() and GS.begin_throw().used == 10, "바로 이어서 던지고 필살기를 쓴다")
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
