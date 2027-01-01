extends SceneTree
## v7 규칙 시험 (ADR-044 · 046 ~ 049 · 051): 하루 제한 시간제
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

## 새 판의 첫날 아침
func _fresh() -> void:
	GS.reset_run()
	GS.title_active = false
	GS.title_transitioning = false
	GS.start_day()

## 하루를 마치고 다음 날 아침을 연다. 마친 하루의 장부를 돌려준다.
func _next_day() -> Dictionary:
	var book: Dictionary = GS.end_day()
	GS.start_day()
	return book

func _throw(n := 0) -> Dictionary:
	return GS.resolve_throw(GS.begin_throw(n))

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
	GS.save_enabled = false
	_test_tables()
	_test_numbers()
	_test_day()
	_test_evening()
	_test_morning()
	_test_throw()
	_test_late_throw()
	_test_shop()
	_test_milestones()
	_test_tiers()
	_test_companions()
	_test_hand_switched()
	_test_helpers()
	_test_gifts()
	_test_rummage()
	_test_spec()
	_test_tools()
	_test_charge()
	_test_quick()
	_test_dispensers()
	_test_ultimate()
	_test_whistle()
	_test_neighbors()
	_test_mod_visits()
	_test_mod_throw()
	_test_mod_orbital()
	_test_mod_whistle()
	_test_mod_dispensers()
	_test_save()
	_test_old_save()
	await _test_title()
	_test_settings()
	print("%d개 확인, %d개 실패" % [_checks, _fails])
	print("V5_RULES_OK" if _fails == 0 else "V5_RULES_FAIL")
	quit(0 if _fails == 0 else 1)

func _test_tables() -> void:
	_check(IncData.BAITS.size() == 18, "먹이 18종")
	_check(IncData.tools().size() == 7 and IncData.tools().all(func(t: Dictionary) -> bool: return not String(t.mode).begins_with("ultimate")), "손 도구 7단계")
	_check(IncData.ultimate().id == "tool_08_orbital" and IncData.ultimate().breads == 100 and IncData.TOOL_COIN_COUNT.size() == 8, "궤도 바게트는 따로 부르는 필살기")
	_check(IncData.dispensers().size() == 4 and IncData.MACHINE_LOAVES.size() == 4, "자동 살포기 4종")
	_check(IncData.MILESTONES.size() == 9 and IncData.MILESTONES[8].at == 1_000_000_000, "마일스톤 9개, 끝은 하루 10억")
	var last := 0
	for m in IncData.MILESTONES:
		_check(m.at > last and m.title != "" and m.news != "", "마일스톤은 커지고 글이 있다: " + m.title)
		last = m.at
	for bait in IncData.BAITS:
		_check(bait.won > 0 and bait.birds > 0 and bait.quick > 0 and bait.size > 0 and bait.tier in [1, 2, 3, 4, 5] and (bait.price > 0) == (bait.id != IncData.START_BAIT), bait.id + ": 빈칸 없음")
		_check(bait.birds >= bait.quick, bait.id + ": 맨손으로 나눠 던져도 한 번에 한 마리는 온다")
		_check(ResourceLoader.exists("res://assets/models/baits/%s.glb" % bait.id) or not _bait_file(bait.id).is_empty(), bait.id + ": 모델 있음")
	var ids := {}
	for row: Dictionary in IncData.BAITS + IncData.upgrades() + IncData.tools() + [IncData.ultimate()] + IncData.dispensers() + IncData.companions() + IncData.mods():
		_check(not ids.has(row.id), "id 겹침 없음: " + row.id)
		ids[row.id] = true
	# 이름으로 찾기: 어느 표든 바로 그 줄이 나오고, 없는 이름이면 빈 줄이다 (먹이는 첫 먹이)
	for pair: Array in [[IncData.BAITS, IncData.get_bait], [IncData.SKINS, IncData.get_skin], [IncData.upgrades(), IncData.get_upgrade], [IncData.tools(), IncData.get_tool],
			[IncData.dispensers(), IncData.get_dispenser], [IncData.companions(), IncData.get_companion], [IncData.mods(), IncData.get_mod]]:
		var rows: Array = pair[0]
		_check(rows.all(func(row: Dictionary) -> bool: return pair[1].call(row.id) == row), "이름으로 찾기: %s부터 %d줄" % [rows[0].id, rows.size()])
		_check(pair[1].call("없는 이름") == (IncData.BAITS[0] if rows == IncData.BAITS else {}), "없는 이름으로 찾기: " + rows[0].id)
	_check(IncData.upgrades().all(func(row: Dictionary) -> bool: return IncData.upgrade_for(row.stat) == row) and IncData.upgrade_for("없는 능력").is_empty(), "능력으로 강화 찾기")
	# 옛 규칙은 상태에 남아 있지 않다: 먹이를 사서 쓰던 가방과 빵통, 자동 재주문, 동네생활
	for gone in ["phase", "warnings", "army", "days_left", "game_over", "birds", "helpers", "equips", "levels", "stock", "tanks", "auto_reorder", "liked"]:
		_check(not gone in GS, "없앤 규칙: " + gone)
	# 게임이 읽는 표는 기획 원본의 사본이다
	for name in ["pigeon_tiers", "animal_companions", "player_upgrades", "spreader_tools", "auto_dispensers", "skill_mods", "loading_tips"]:
		_check(FileAccess.get_file_as_string("res://assets/data/%s.csv" % name) == FileAccess.get_file_as_string("res://docs/data/%s.csv" % name), name + ".csv가 기획 원본과 같다")
	var tiers := IncData.tiers()
	_check(tiers.size() == 8 and tiers[0].at == 0 and tiers[7].worth == 10_000_000, "비둘기 8종")
	for i in 8:
		_check(tiers[i].index == i and tiers[i].worth == int(pow(10, i)), "%d번 비둘기는 %d마리를 대표한다" % [i, pow(10, i)])
		_check(i == 0 or tiers[i].tall > tiers[i-1].tall, "%s: 앞의 비둘기보다 크다 (%.2fm)" % [tiers[i].name, tiers[i].tall])
		_check(tiers[i].fx in ["matte", "matte_tint", "soft_gloss", "metallic_gold", "rainbow_cycle"], tiers[i].name + ": 아는 재질")
	var groups := {}
	var seller := {}                  # 한 가지 일은 한 마리만 맡는다 (모으는 친구 다섯은 빼고)
	for def in IncData.companions():
		groups[def.group] = int(groups.get(def.group, 0)) + 1
		_check(def.by in ["pigeons_total", "switched_on"] or GS.PROGRESS.has(def.by), def.id + ": 아는 조건 " + def.by)
		_check(def.need > 0 and (def.value > 0.0) == (def.kind != "collection_friend") and def.name != "" and def.hint != "" and def.perk != "" and def.quip != "", def.id + ": 빈칸 없음")
		if def.kind != "collection_friend":
			_check(not seller.has(def.kind) and IncData.companion_for(def.kind).id == def.id, def.id + ": 혼자 맡은 일 " + def.kind)
			seller[def.kind] = true
	_check(groups == {"rummage_auto": 6, "dispenser_support": 4, "gift_bringer": 5, "coin_delivery": 3, "utility_qol": 5, "plaza_friend": 5}, "동료 28종의 갈래 %s" % groups)
	_check(IncData.get_companion("chicken").hint == "비둘기 5,000마리 달성", "큰 수에 쉼표")
	for machine in IncData.dispensers():      # 살포기를 맡는 넷: 그 살포기를 손으로 몇 날 켜 줘야 온다
		var def := IncData.get_companion(machine.helper)
		var short: String = machine.name.trim_prefix("24시 ").trim_prefix("360° ")
		_check(IncData.machine_of(def.id) == machine.id and def.by == "switched_on" and def.need in [3, 4] and def.hint in ["%s를 손수 %d번 켜기" % [short, def.need], "%s을 손수 %d번 켜기" % [short, def.need]], "%s: %s" % [def.name, def.hint])
	_check(IncData.machine_of("sparrow") == "", "참새는 살포기를 맡지 않는다")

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
	_check(IncData.fmt_birds(5000) == "5,000마리" and IncData.fmt_birds(500_000) == "50만 마리" and IncData.fmt_birds(1_000_000_000) == "10억 마리", "마릿수 띄어쓰기")
	_check(IncData.fmt_won(1234567) == "₩1,234,567" and IncData.fmt_won_short(1234567) == "₩123만" and IncData.fmt_won_short(85_000) == "₩85,000", "원화 표기")

## 하루 (ADR-051): 0마리에서 시작해 제한 시간 동안 모으고, 시간이 다 되면 저절로 저녁이 온다
func _test_day() -> void:
	GS.reset_run()
	GS.title_active = false
	GS.title_transitioning = false
	var told: Array = []
	var on_morning := func(number: int) -> void: told.append(["아침", number, GS.pigeons, GS.day_on])
	var on_evening := func(book: Dictionary) -> void: told.append(["저녁", book.day, book.birds, GS.day_on])
	GS.day_started.connect(on_morning)
	GS.day_ended.connect(on_evening)
	_check(GS.day == 1 and not GS.day_on and not GS.can_throw() and not GS.can_whistle() and GS.begin_throw().is_empty() and GS.end_day().is_empty(), "광장이 열리기 전에는 아무것도 못 한다")
	GS.add_pigeons(5)
	GS.advance(100.0)
	_check(GS.pigeons == 0 and told.is_empty(), "광장이 닫혀 있으면 비둘기도 시간도 그대로다")
	GS.start_day()
	_check(told == [["아침", 1, 0, true]] and GS.day_left == 45.0 and GS.day_seconds == 45.0 and GS.can_throw() and GS.can_whistle(), "첫날 아침: 0마리, 45초")
	GS.start_day()
	_check(told.size() == 1, "열린 광장을 또 열 수 없다")
	GS.advance(5.0)
	GS.paused = true
	GS.advance(50.0)
	_check(is_equal_approx(GS.day_left, 40.0), "메뉴나 도감을 보는 동안은 시간이 멈춘다")
	GS.paused = false
	GS.clock_held = true                 # 궤도 바게트가 떨어지는 동안
	var ctx: Dictionary = GS.begin_throw()
	GS.advance(3.0)
	_check(is_equal_approx(GS.day_left, 40.0) and GS.day_on and not GS.resolve_throw(ctx).is_empty(), "화면을 덮는 장면 동안에도 시간이 멈추고, 던진 먹이는 그대로 센다")
	GS.clock_held = false
	GS.add_pigeons(99)
	GS.advance(39.9)
	_check(GS.day_on and GS.pigeons == 100, "아직 저녁이 아니다")
	GS.advance(.2)
	_check(told == [["아침", 1, 0, true], ["저녁", 1, 100, false]] and GS.day == 2 and GS.best == 100, "시간이 다 되면 저녁이 온다 %s" % [told])
	GS.advance(500.0)
	_check(told.size() == 2 and not GS.can_throw(), "저녁에는 정비만 한다")
	GS.start_day()
	_check(GS.pigeons == 0 and GS.best == 100 and GS.best_before == 100 and told.back() == ["아침", 2, 0, true], "다음 날도 0마리에서 시작하고, 최고 기록은 남는다")
	GS.add_pigeons(60)
	var book: Dictionary = GS.end_day()
	_check(book.birds == 60 and not book.record and book.before == 100 and GS.best == 100 and told.back() == ["저녁", 2, 60, false], "기록을 못 넘긴 날")
	GS.start_day()
	GS.add_pigeons(101)
	_check(GS.end_day().record and GS.best == 101, "한 마리라도 더 모으면 새 기록")
	# 여유로운 산책과 참새 · 토끼가 하루를 늘린다
	GS.upgrades = {"upg_day_time": 10}
	GS.companions = {}
	_check(GS.day_length() == 120.0, "끝까지 키우면 120초")
	GS._join("sparrow")
	_check(GS.day_length() == 122.0 and GS.bonus_time("sparrow") == 2.0 and GS.bonus_time("crow") == 0.0, "참새: +2초")
	GS._join("rabbit")
	GS.start_day()
	_check(GS.day_left == 127.0 and GS.day_seconds == 127.0, "토끼: +5초 더")
	GS.day_started.disconnect(on_morning)
	GS.day_ended.disconnect(on_evening)

## 저녁 장부: 날아가던 먹이도 오늘 몫이고, 바닥에 남은 동전은 절반만 챙긴다. 돈과 산 것은 모두 남는다
func _test_evening() -> void:
	_fresh()
	GS.advance(20.0)
	var ctx: Dictionary = GS.begin_throw()
	GS.collect(1000)
	GS.ground_value = 620
	var book: Dictionary = GS.end_day()
	_check(book.birds == 1 and GS.resolve_throw(ctx).is_empty(), "날아가던 먹이도 오늘 몫으로 센다")
	_check(book.day == 1 and is_equal_approx(book.seconds, 20.0) and is_equal_approx(book.rate, 1 / 20.0) and book.record and book.before == 0 and not book.goal, "장부의 나머지 %s" % [book])
	# 바닥의 620 + 방금 먹은 식빵의 50 = 670의 절반
	_check(book.won == 1000 + 340 and GS.money == 1340 and GS.ground_value == 0 and book.gift == 0, "남은 동전은 절반만 (%d)" % book.won)
	GS.collect(500)
	_check(GS.money == 1340, "저녁이 된 뒤에 닿은 동전은 이미 장부에 적혔다")
	_fresh()
	GS.dispensers = {"auto_01_sprinkler": 1}
	GS.switch_on("auto_01_sprinkler")
	GS.add_pigeons(10)
	GS.fever_left = 3.0
	GS.rush_left = 3.0
	GS.aura_left = 3.0
	GS.end_day()
	_check(GS.machines.is_empty() and GS.fever_mult() == 1.0 and GS.fever_left == 0.0 and GS.rush_left == 0.0 and GS.aura_left == 0.0 and GS.rate == 0.0, "피버도 살포기도 저녁이면 꺼진다")
	# 산 것은 다음 날에도 모두 남는다
	GS.dispensers = {}
	GS.money = 100_000_000
	_check(GS.buy_bait("bread_salt") and GS.buy_tool("tool_02_basket") and GS.buy_dispenser("auto_01_sprinkler") and GS.buy_upgrade("upg_bait_power") and GS.buy_ultimate(), "저녁에 정비한다")
	GS.start_day()
	GS.add_pigeons(30)
	var had: int = GS.money
	_next_day()
	_check(GS.day == 3 and GS.money == had and GS.has_bait("bread_salt") and GS.selected_bait == "bread_salt" and GS.equipped_tool_id == "tool_02_basket" and GS.dispenser_level("auto_01_sprinkler") == 1 \
		and GS.upgrade_level("upg_bait_power") == 1 and GS.ultimate == 1 and GS.has_companion("sparrow"), "돈 · 먹이 · 도구 · 살포기 · 스펙 · 동료는 그대로다")
	# 하루 만에 마치면 (오늘 종료) 아직 남은 시간은 세지 않는다
	_fresh()
	GS.advance(.2)
	_check(GS.end_day().seconds == 1.0, "켜자마자 끝내도 나누기가 어긋나지 않는다")
	# 엔딩을 부르는 날: 10억 마리를 채우면 시간이 더 흐르지 않고, 본 뒤로는 여느 날과 같다
	_fresh()
	GS.advance(10.0)
	GS.add_pigeons(1_000_000_000)
	_check(GS.won() and not GS.can_ultimate(), "10억 마리")
	GS.advance(500.0)
	_check(GS.day_on and is_equal_approx(GS.day_left, 35.0), "엔딩이 시작될 때까지 저녁이 오지 않는다")
	book = GS.end_day()
	_check(book.goal and book.birds == 1_000_000_000 and GS.day == 2, "마지막 날의 장부에는 10억이라고 적힌다")
	GS.note_ending()
	GS.start_day()
	GS.add_pigeons(2_000_000_000)
	_check(not GS.won() and GS.best == 2_000_000_000, "엔딩을 본 뒤에는 10억을 넘겨도 하루가 흐른다")
	GS.advance(GS.day_seconds)
	_check(not GS.day_on, "그리고 저녁이 온다")

## 아침: 휘파람과 필살기는 반쯤 찬 채로, 담당 동물이 있는 살포기는 켜진 채로 시작한다
func _test_morning() -> void:
	_fresh()
	_check(GS.can_whistle(), "첫날은 휘파람을 바로 분다")
	GS.ultimate = 1
	GS.dispensers = {"auto_01_sprinkler": 1, "auto_02_catapult": 1}
	_next_day()
	_check(is_equal_approx(GS.whistle_cooldown_remaining, 7.5) and is_equal_approx(GS.ultimate_left, 45.0), "둘째 날부터는 쿨타임의 절반을 기다린다")
	_check(GS.machines.is_empty(), "살포기는 아침마다 꺼져 있다")
	GS._join("rat")
	GS._join("elephant_shrew")
	var on: Array = []
	var on_switch := func(id: String, by_hand: bool) -> void: on.append([id, by_hand])
	GS.machine_switched.connect(on_switch)
	_next_day()
	GS.machine_switched.disconnect(on_switch)
	_check(GS.can_whistle() and GS.can_ultimate(), "코끼리 땃쥐가 있으면 첫 휘파람과 필살기가 바로 된다")
	_check(on == [["auto_01_sprinkler", false]] and GS.machine_on("auto_01_sprinkler") and not GS.machine_on("auto_02_catapult") and GS.hand_switched("auto_01_sprinkler") == 0, "시궁쥐는 자기 살포기만 켜 둔다 %s" % [on])

func _test_throw() -> void:
	_fresh()
	_check(GS.selected_bait == "bread_white" and GS.money == 0 and GS.pigeons == 0 and GS.baits == {"bread_white": true}, "처음에는 식빵뿐")
	var ctx: Dictionary = GS.begin_throw()
	_check(GS.throw_locked and GS.begin_throw().is_empty(), "던지는 동안 또 던질 수 없다")
	var got := {}
	GS.throw_resolved.connect(func(_c: Dictionary, r: Dictionary) -> void: got["r"] = r, CONNECT_ONE_SHOT)
	var result: Dictionary = GS.resolve_throw(ctx)
	_check(result.birds == 1 and GS.pigeons == 1 and got.get("r") == result, "식빵 하나에 비둘기 한 마리")
	_check(_sum(result.coins) == 50 and GS.money == 0 and GS.ground_value == 50, "돈은 바닥에 떨어진다 (식빵 하나에 ₩50)")
	_check(not GS.throw_locked and GS.resolve_throw(ctx).is_empty() and GS.pigeons == 1, "정산하면 손이 풀리고, 두 번 정산되지 않는다")
	GS.collect(50)
	_check(GS.money == 50 and GS.ground_value == 0 and GS.count("picked") == 1 and GS.day_won == 50, "주우면 돈이 된다")
	for i in 199:
		_throw()
	_check(GS.count("throws") == 200 and GS.pigeons == 200 and GS.can_throw(), "먹이는 떨어지지 않는다")
	# 손이 먼저 풀리고 비둘기는 나중에 먹는다: 두 번 날아가는 중에도 각각 한 번씩 정산
	_fresh()
	var a: Dictionary = GS.begin_throw()
	GS.unlock_throw(a.throw_id)
	var b: Dictionary = GS.begin_throw()
	_check(not b.is_empty() and a.throw_id != b.throw_id, "날아가는 중에 다음 것을 던진다")
	GS.resolve_throw(a)
	_check(GS.throw_locked, "앞의 정산이 뒤의 손을 풀지 않는다")
	GS.resolve_throw(b)
	_check(GS.pigeons == 2, "둘 다 정산")
	# 1초에 몇 마리: 꾸준히 몰려오면 그 빠르기에 다가가고, 그치면 잦아든다. 가장 빨랐던 것은 남는다
	_fresh()
	for i in 300:
		GS.add_pigeons(10)
		GS.advance(.1)
	_check(absf(GS.rate / 100.0 - 1.0) < .05 and GS.top_rate >= GS.rate, "0.1초에 10마리면 1초에 %.0f마리" % GS.rate)
	GS.advance(10.0)
	_check(GS.rate < 5.0 and GS.top_rate > 95.0, "그치면 잦아든다 (%.1f, 가장 빨랐을 때 %.0f)" % [GS.rate, GS.top_rate])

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
	_check(GS.pigeons == 1 and not GS.throw_locked and GS._pending.is_empty(), "연출이 멈춰도 저절로 정산")
	GS.advance(20.)
	_check(GS.pigeons == 1, "한 번만 정산한다")
	GS.throw_failsafe_sec = 1e9

## 먹이: 한 번 사면 끝없이 던진다. 비쌀수록 비둘기도 동전도 더 온다
func _test_shop() -> void:
	_fresh()
	var told: Array = []
	var on_bought := func(id: String) -> void: told.append("산 것 " + id)
	var on_held := func(id: String) -> void: told.append("든 것 " + id)
	GS.bait_bought.connect(on_bought)
	GS.bait_changed.connect(on_held)
	_check(not GS.buy_bait("bread_white") and GS.bait_price("bread_white") == 0, "식빵은 처음부터 내 것")
	GS.money = 599
	_check(not GS.buy_bait("bread_morning") and GS.money == 599 and not GS.has_bait("bread_morning") and not GS.equip_bait("bread_morning"), "돈이 모자라면 못 사고, 없는 것은 못 든다")
	GS.money = 700
	_check(GS.buy_bait("bread_morning") and GS.money == 100 and GS.selected_bait == "bread_morning" and told == ["든 것 bread_morning", "산 것 bread_morning"], "사면 바로 든다 %s" % [told])
	GS.money = 10_000
	_check(not GS.buy_bait("bread_morning") and GS.money == 10_000, "한 번만 산다")
	_check(GS.equip_bait("bread_white") and not GS.equip_bait("bread_white") and GS.selected_def().id == "bread_white" and GS.equip_bait("bread_morning"), "산 먹이는 언제든 바꿔 든다")
	GS.bait_bought.disconnect(on_bought)
	GS.bait_changed.disconnect(on_held)
	for i in range(1, IncData.BAITS.size()):
		var now: Dictionary = IncData.BAITS[i]
		var before: Dictionary = IncData.BAITS[i-1]
		_check(now.price > before.price and now.birds > before.birds and now.won > before.won and now.tier >= before.tier, "%s: 앞의 먹이보다 비싸고 좋다" % now.name)
	for bait in IncData.BAITS:
		GS.baits[bait.id] = true
		GS.equip_bait(bait.id)
		GS.pigeons = 0
		GS._carry = 0.0
		var won := 0
		for i in int(bait.quick):
			won += _sum(_throw().coins)
		_check(GS.pigeons == bait.birds and absf(won - bait.won) <= 5 * bait.quick, "%s 하나: 비둘기 %d마리, ₩%d" % [bait.name, GS.pigeons, won])
	# 큰 빵은 뜯어 던진다: 몇 번째 조각인지
	_fresh()
	GS.baits["bread_baguette"] = true
	GS.equip_bait("bread_baguette")
	var seen: Array = []
	for i in 6:
		var ctx: Dictionary = GS.begin_throw()
		seen.append([ctx.portion, ctx.portions])
		GS.resolve_throw(ctx)
	_check(seen == [[0, 3], [1, 3], [2, 3], [0, 3], [1, 3], [2, 3]], "바게트 하나를 세 번에 나눠 던진다 " + str(seen))
	GS.begin_throw()
	_check(GS.portion_of("bread_baguette") == 1, "한 조각 뜯은 빵")
	_next_day()
	_check(GS.portion_of("bread_baguette") == 0, "아침에는 새 빵")

## 마일스톤은 하루 최고 기록을 따라간다. 한 번 지난 것은 다음 날 다시 알리지 않는다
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
	_next_day()
	GS.add_pigeons(49)
	_check(GS.stage == 0 and GS.best == 49, "이틀에 나눠 모은 것은 더하지 않는다")
	GS.add_pigeons(1)
	_check(GS.stage == 1 and stages == [1], "하루에 50마리를 모으면 첫 마일스톤")
	_next_day()
	GS.add_pigeons(400)
	_check(stages == [1], "지난 마일스톤은 다음 날 다시 오지 않는다")
	GS.add_pigeons(60_000)
	_check(stages == [1, 2, 3, 4], "여러 개를 한꺼번에 지나도 하나씩 알린다")
	GS.add_pigeons(1_000_000_000)
	_check(GS.stage == 9 and goals[0] == 1 and not GS.ending_seen, "하루 10억 마리에서 엔딩을 부른다")
	GS.note_ending()
	_check(GS.ending_seen, "엔딩은 끝까지 봐야 본 것으로 남는다")
	_next_day()
	GS.add_pigeons(5_000_000_000)
	_check(goals[0] == 1 and GS.best == 5_000_000_000, "엔딩 뒤에도 기록은 계속 는다")
	GS.milestone_reached.disconnect(on_stage)
	GS.goal_reached.disconnect(on_goal)

func _test_tiers() -> void:
	_fresh()
	var got: Array = []
	var on_tier := func(i: int) -> void: got.append(i)
	GS.tier_unlocked.connect(on_tier)
	_check(IncData.top_tier(0) == 0 and IncData.top_tier(49) == 0 and IncData.top_tier(50) == 1 and IncData.top_tier(2_000_000_000) == 7, "마릿수와 가장 높은 종류")
	GS.add_pigeons(49)
	_check(got.is_empty(), "49마리까지는 길비둘기뿐")
	GS.add_pigeons(1)
	_check(got == [1], "50마리: 두 번째 비둘기")
	_next_day()
	GS.add_pigeons(60)
	_check(got == [1], "같은 종류는 한 번만 알린다")
	GS.add_pigeons(5_000)
	_check(got == [1, 2, 3], "한꺼번에 늘어도 종류마다 알린다")
	GS.add_pigeons(50_000_000)
	_check(got == [1, 2, 3, 4, 5, 6, 7], "5,000만: 마지막 비둘기까지")
	GS.tier_unlocked.disconnect(on_tier)

## 동료 28종: 저마다 자기 조건에서, 한 번씩만 온다. 마릿수로 오는 것은 하루 최고 기록을 본다
func _test_companions() -> void:
	var order: Array = []
	var on_visit := func(id: String) -> void: order.append(id)
	GS.companion_unlocked.connect(on_visit)
	for def in IncData.companions():
		_fresh()
		order.clear()
		var machine := IncData.machine_of(def.id)
		match def.by:
			"pigeons_total": GS.add_pigeons(def.need - 1)
			"switched_on":
				GS.dispensers = {machine: 1}
				GS.counts["on_" + machine] = def.need - 1
			_: GS.counts[GS.PROGRESS[def.by]] = def.need - 1
		GS._check_companions()
		_check(not GS.has_companion(def.id) and GS.companion_progress(def.id) == def.need - 1, def.id + ": 하나 모자라면 오지 않는다")
		match def.by:
			"pigeons_total": GS.add_pigeons(1)
			"throws_total": _throw()
			"coins_picked": GS.collect(100)
			"whistle_count": GS.do_whistle()
			"rummage_count": GS.rummage()
			"switched_on": GS.switch_on(machine)
			_: _check(false, "모르는 조건 " + def.by)
		_check(GS.has_companion(def.id) and order.count(def.id) == 1, def.id + ": 조건을 채우면 온다")
		_next_day()
		GS.add_pigeons(def.need + 1)
		_check(GS.has_companion(def.id) and order.count(def.id) == 1, def.id + ": 다음 날에도 있고, 다시 알리지 않는다")
	_fresh()
	order.clear()
	GS.collect(100, false)
	_check(GS.count("picked") == 0 and GS.money == 100, "동료가 물어 온 동전은 손수 주운 수가 아니다")
	GS.add_pigeons(2_000_000)
	var due := IncData.companions().filter(func(def: Dictionary) -> bool: return def.by == "pigeons_total" and def.need <= 2_000_000).size()
	_check(GS.companions.size() == due and due == 10, "하루 200만 마리: 마릿수로 오는 10종 (%d)" % GS.companions.size())
	GS.companion_unlocked.disconnect(on_visit)
	var gate := [0]
	var on_skin := func(_id: String) -> void: gate[0] += 1
	_fresh()
	GS.skin_unlocked.connect(on_skin)
	GS.add_pigeons(99_999)
	_check(not GS.skin_open("santa") and gate[0] == 0, "산타 모자는 10만부터")
	GS.set_skin("santa", true)
	_check(not GS.skin_on("santa"), "잠긴 스킨은 못 쓴다")
	GS.add_pigeons(1)
	_check(GS.skin_open("santa") and gate[0] == 1 and not GS.skin_on("santa"), "꺼진 채로 열린다")
	GS.set_skin("santa", true)
	_next_day()
	_check(GS.skin_on("santa"), "산타 모자 켜기")
	GS.skin_unlocked.disconnect(on_skin)

## 살포기를 맡는 넷: 비둘기가 아무리 많아도 자기 살포기를 사서 몇 날을 손으로 켜 주기 전에는 오지 않는다.
func _test_hand_switched() -> void:
	var crew: Array = IncData.dispensers().map(func(def: Dictionary) -> String: return def.helper)
	var order: Array = []
	var on_visit := func(id: String) -> void: order.append(id)
	GS.companion_unlocked.connect(on_visit)
	_fresh()
	GS.counts = {"throws": 9000, "picked": 9000, "whistles": 900, "rummages": 900}
	GS.add_pigeons(900_000_000)
	_check(GS.companions.size() == 24 and not crew.any(GS.has_companion), "살포기가 없으면 넷은 오지 않는다 (%d종)" % GS.companions.size())
	_check(not GS.switch_on("auto_01_sprinkler") and GS.companion_progress("rat") == 0, "없는 살포기는 켤 수 없다")
	for machine in IncData.dispensers():
		var friend := IncData.get_companion(machine.helper)
		_fresh()
		order.clear()
		GS.dispensers[machine.id] = 1
		for n in range(1, friend.need + 1):
			_check(not GS.machine_on(machine.id) and GS.switch_on(machine.id) and not GS.switch_on(machine.id) and GS.hand_switched(machine.id) == n, "%s: %d째 날, 하루에 한 번만 켠다" % [machine.name, n])
			_check(order == ([friend.id] if n == friend.need else []), "%s: %d번 켠 날 %s" % [machine.name, n, order])
			_next_day()
		_check(GS.machine_on(machine.id) and GS.hand_switched(machine.id) == friend.need, "%s: 다음 날부터는 %s 켜 둔다" % [machine.name, friend.name])
		_next_day()
		_check(GS.machine_on(machine.id) and GS.hand_switched(machine.id) == friend.need and order.size() == 1, machine.name + ": 동물이 켠 날은 세지 않는다")
	# 켠 날 수도 저장된다
	_fresh()
	GS.dispensers = {"auto_02_catapult": 1}
	GS.switch_on("auto_02_catapult")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(GS.to_save()))
	_fresh()
	_check(GS.hand_switched("auto_02_catapult") == 0, "새 게임은 처음부터 센다")
	GS.from_save(kept)
	_check(GS.hand_switched("auto_02_catapult") == 1 and GS.companion_progress("hamster") == 1 and not GS.has_companion("hamster"), "저장하면 이어서 센다")
	GS.companion_unlocked.disconnect(on_visit)

## 지금 값들: 먹이 하나에 오는 비둘기와 동전, 내 스펙, 도구, 살포기, 필살기, 휘파람 피버
func _worth() -> Dictionary:
	GS.counts = {}                    # 잴 때마다 던지고 불므로, 그 횟수로 동료가 오지 않게 한다
	GS.throw_locked = false
	GS.whistle_cooldown_remaining = 0.0
	GS.whistle_waited = 0.0
	GS.fever_left = 0.0
	var bread := IncData.get_bait("bread_white")
	var most: int = GS.throw_most()
	var full: float = GS.charged(1e6)
	var hand: Dictionary = GS.begin_throw()
	GS._pending.clear()
	GS.throw_locked = false
	var out := {"birds": GS.birds_for(bread, 1.0), "coins": GS.coins_for(bread, 1.0), "find": GS.ability("rummage_coin_mult"),
		"walk": GS.ability("player_move_speed"), "reach": GS.pick_radius(), "lucky": GS.ability("rummage_double_chance"), "pace": GS.throw_speed(), "day": GS.ability("day_duration_sec"),
		"radius": GS.whistle_radius(), "breath": GS.ability("whistle_cooldown_mult"), "hand": float(hand.power), "hand_pieces": float(hand.pieces), "most": float(most), "full": full,
		"ultimate": GS.ultimate_power(1), "gather": GS._charge_one() * GS.throw_speed(false), "machine": GS.dispenser_every("auto_01_sprinkler", 1), "warm": GS.warm_up()}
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
	var plain := _worth()
	for def in IncData.companions():
		_fresh()
		_check(def.kind == "collection_friend" or not GS.helps(def.kind), def.id + ": 오기 전에는 아무도 그 일을 하지 않는다")
		GS._join(def.id)
		_check(def.kind == "collection_friend" or GS.helps(def.kind), def.id + ": 오면 그 일을 한다")
		var now := _worth()
		for key: String in plain:
			var want: float = 0.0 if def.kind == "dispenser_warmup_skip" and key == "warm" else plain[key]      # 고슴도치의 일은 예열을 없애는 것
			_check(is_equal_approx(now[key], want), "%s: %s는 %.3f (나온 값 %.3f)" % [def.id, key, want, now[key]])
	# 몇 초마다 일하는지는 표 그대로고 (초가 없는 까마귀만 12초), 카피바라가 오면 모두 25% 짧아진다
	for def in IncData.companions():
		if IncData.SEARCHES.has(def.kind) or def.kind in ["gift_coin_30pct", "gift_coin_100pct"]:
			_fresh()
			GS._join(def.id)
			var every: float = def.value if def.value > 1.0 else 12.0
			_check(is_equal_approx(GS.helper_interval(def.id), every) and every >= 8.0 and (every == 12.0) == (def.id == "crow"), "%s: %.0f초마다" % [def.id, every])
			GS._join("capybara")
			_check(is_equal_approx(GS.helper_interval(def.id), every * .75), "%s: 카피바라가 오면 %.2f초마다" % [def.id, GS.helper_interval(def.id)])
	# 뒤지는 여섯은 맡은 곳이 따로 있고, 켜 주는 넷은 맡은 살포기가 따로 있다
	var places := []
	for kind: String in IncData.SEARCHES:
		_check(not IncData.companion_for(kind).is_empty(), kind + ": 맡은 동물이 있다")
		places.append_array(IncData.SEARCHES[kind])
	_check(places.size() == 7 and places.all(func(p: String) -> bool: return places.count(p) == 1), "뒤지는 곳 일곱을 여섯이 나눠 맡는다")
	for machine in IncData.dispensers():
		_check(not IncData.get_companion(machine.helper).is_empty() and IncData.machine_of(machine.helper) == machine.id, machine.name + ": 켜 주는 동물이 따로 있다")

## 선물: 뱁새와 펭귄은 낮에 동전을 물어 오고, 갈매기는 저녁 정산에 보탠다
func _test_gifts() -> void:
	for pair: Array in [["bushtit", .3], ["penguin", 1.0]]:
		for tool: String in ["tool_01_hand", "tool_06_bazooka"]:
			for bait in IncData.BAITS:
				_fresh()
				GS.tools = {tool: true}
				GS.equip_tool(tool)
				GS.baits[bait.id] = true
				GS.equip_bait(bait.id)
				var one: float = GS.throw_worth()        # 톡 한 번 던질 때 떨어지는 동전
				var got: Array = GS.helper_gift(pair[0])
				_check(absf(_sum(got) - one * 10.0 * pair[1]) <= 5.0 and GS.ground_value == _sum(got) and got.size() <= 3, "%s: %s 열 번 값의 %d%% (%s)" % [pair[0], bait.name, pair[1] * 100, got])
	# 갈매기: 광장에 있던 동안 쉬지 않고 던졌을 때 떨어질 동전의 15%
	for seconds: float in [10.0, 30.0]:
		_fresh()
		GS._join("seagull")
		GS.baits["bread_baguette"] = true
		GS.equip_bait("bread_baguette")
		GS.advance(seconds)
		var want: float = GS.hand_worth() * seconds * .15
		var book: Dictionary = GS.end_day()
		_check(book.gift > 0 and absf(book.gift - want) <= 5.0 and book.won == book.gift and GS.money == book.gift, "갈매기: %d초에 ₩%d" % [seconds, book.gift])

## 뒤지기: 처음에는 ₩100~500이고, 손으로 던져 버는 돈을 따라 커진다
func _test_rummage() -> void:
	_fresh()
	var seen := {}
	for i in 300:
		var found: Dictionary = GS.rummage()
		_check(found.won in [100, 200, 300, 400, 500] and not found.lucky, "처음에는 ₩100~500 (%s)" % [found])
		seen[found.won] = true
	_check(seen.size() == 5 and GS.count("rummages") == 300, "골고루 나온다")
	var first: float = GS.find_unit()
	GS.upgrades = {"upg_bait_rate": 5}
	GS.baits["bread_baguette"] = true
	GS.equip_bait("bread_baguette")
	GS.tools = {"tool_06_bazooka": true}
	GS.equip_tool("tool_06_bazooka")
	var earn: float = GS.hand_worth() / (50.0 / 2.4)
	_check(is_equal_approx(first, 100.0) and earn > 50.0 and absf(GS.find_unit() / (100.0 * pow(earn, .7)) - 1.0) < .001, "버는 돈이 %.0f배면 뒤진 돈은 %.0f배" % [earn, GS.find_unit() / first])
	# 눈썰미와 재빠른 손놀림: 다 키우면 3.8배, 열에 여섯은 두 배
	_fresh()
	GS.upgrades = {"upg_stat_rummage_luck": 8, "upg_stat_rummage_cd": 6}
	var won := 0
	var lucky := 0
	for i in 4000:
		var found: Dictionary = GS.rummage()
		won += found.won
		lucky += int(found.lucky)
	_check(absf(lucky / 4000.0 - .6) < .03 and absf(won / 4000.0 / 300.0 / (3.8 * 1.6) - 1.0) < .03, "대박 %.0f%%, 평균 ×%.2f" % [lucky / 40.0, won / 4000.0 / 300.0])

## 내 스펙 열다섯을 하나씩 키우며, 적힌 능력만 적힌 만큼 오르는지 본다 (ADR-047 · 051).
func _test_spec() -> void:
	var groups := {}
	for def in IncData.upgrades():
		groups[def.group_name] = int(groups.get(def.group_name, 0)) + 1
		_check(def.max > 0 and def.price > 0 and def.grow > 1.0 and def.step != 0.0 and def.text != "" and def.quip != "", def.id + ": 빈칸 없음")
	_check(groups == {"스텟": 5, "먹이": 5, "휘파람": 5}, "내 스펙 15종 (스텟 · 먹이 · 휘파람 다섯씩) %s" % groups)
	# 능력 → 단계마다 달라지는 값. 표의 숫자가 바뀌면 여기서 알려 준다.
	var changes := {
		"player_move_speed": func(n: int) -> Dictionary: return {"walk": 4.2 + .5 * n},
		"coin_pickup_radius": func(n: int) -> Dictionary: return {"reach": 1.35 + .6 * n},
		"rummage_coin_mult": func(n: int) -> Dictionary: return {"find": 1.0 + .35 * n},
		"rummage_double_chance": func(n: int) -> Dictionary: return {"lucky": .1 * n},
		"day_duration_sec": func(n: int) -> Dictionary: return {"day": 45.0 + 7.5 * n},
		"extra_throw_pieces": func(n: int) -> Dictionary: return {"hand_pieces": 1.0 + n, "hand": 1.0 + IncData.PIECE * n, "ultimate": 250.0 * (1.0 + IncData.PIECE * n)},
		"throw_cooldown_mult": func(n: int) -> Dictionary: return {"pace": 1.0 / (1.0 - .07 * n)},
		"pigeons_per_piece_bonus": func(n: int) -> Dictionary: return {"birds": 1.0 + n, "coins": 50.0 * pow(1.0 + n, .42)},
		"charge_throw_max_pieces": func(n: int) -> Dictionary: return {"most": maxf(1.0, 3.0 * n), "full": maxf(1.0, 3.0 * n)},
		"charge_time_mult": func(n: int) -> Dictionary: return {"gather": 2.4 * .25 * (1.0 - .1 * n)},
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
	# 하루를 길게 하면 다음 날 아침부터 길어진다
	_fresh()
	GS.money = 1_000_000
	GS.buy_upgrade("upg_day_time")
	_check(GS.day_seconds == 45.0, "오늘은 그대로")
	_next_day()
	_check(GS.day_seconds == 52.5, "다음 날부터 52.5초")
	# 황금 음표: 휘파람 피버일 때 떨어진 동전만 비싸진다
	_fresh()
	GS.upgrades = {"upg_whistle_coin_drop": 8}
	var before := _sum(_throw().coins)
	GS.do_whistle()
	_check(before == 50 and _sum(_throw().coins) == 120, "휘파람 피버면 2.44배 (10원 단위)")
	# 다 키운 휘파람: 숨은 6초면 돌아오고 피버는 14초라, 계속 불면 끊이지 않는다
	_fresh()
	for def in IncData.upgrades():
		GS.upgrades[def.id] = def.max
	_check(GS.do_whistle() and is_equal_approx(GS.fever_mult(), 2.94) and is_equal_approx(GS.fever_left, 14.0) and is_equal_approx(GS.whistle_cooldown_remaining, 6.0), "다 키운 휘파람: 2.94배로 14초, 6초 뒤에 다시")

## 손 도구 7단계 (ADR-048): 사면 바로 들고, 한 번에 표에 적힌 수만큼 던지며, 먹이 하나마다 표의 배율만큼 온다.
func _test_tools() -> void:
	_fresh()
	var held: Array = []
	var on_tool := func(id: String) -> void: held.append(id)
	GS.tool_changed.connect(on_tool)
	var tools := IncData.tools()
	_check(GS.equipped_tool_id == "tool_01_hand" and GS.has_tool("tool_01_hand") and GS.tools.is_empty() and tools[0].price == 0, "맨손으로 시작한다")
	_check(not GS.buy_tool("tool_01_hand") and not GS.equip_tool("tool_01_hand"), "맨손은 살 일이 없다")
	_check(tools.map(func(t: Dictionary) -> int: return t.breads) == [1, 3, 2, 4, 1, 10, 25], "도구마다 한 번에 던지는 먹이")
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
		_check(is_equal_approx(GS.throw_speed(), tool.rate) and is_equal_approx(GS.throw_seconds(), 2.4 / tool.rate), tool.name + ": 빠르기")
		GS.pigeons = 0
		GS._carry = 0.0
		var ctx: Dictionary = GS.begin_throw()
		_check(ctx.pieces == tool.pieces and ctx.tool.id == tool.id and ctx.used == tool.breads, "%s: 한 번에 먹이 %d개" % [tool.name, tool.breads])
		var result: Dictionary = GS.resolve_throw(ctx)
		var birds: float = tool.breads * tool.birds
		_check(result.birds == int(birds + .000001), "%s: 식빵으로 비둘기 %d마리 (%d)" % [tool.name, int(birds), result.birds])
		var coins: float = tool.breads * 50.0 * pow(tool.birds, .42)
		_check(absf(_sum(result.coins) - coins) <= 5.0 and result.coins.size() <= IncData.TOOL_COIN_COUNT[i], "%s: 동전 %s (%.0f)" % [tool.name, result.coins, coins])
		GS.companions = {}
		GS.counts = {}
	_check(GS.tools.size() == 6 and IncData.get_tool("tool_08_orbital").is_empty() and not GS.equip_tool("tool_08_orbital"), "살 수 있는 도구는 여섯. 필살기는 손에 들지 않는다")
	held.clear()
	_check(GS.equip_tool("tool_01_hand") and not GS.equip_tool("tool_01_hand") and GS.equip_tool("tool_04_racket") and held == ["tool_01_hand", "tool_04_racket"], "산 도구는 언제든 바꿔 든다")
	# 한 손에 와르르: 다섯 조각이 더 날아가면 비둘기가 그만큼 더 온다
	GS.money = 10_000_000
	for i in 5:
		GS.buy_upgrade("upg_bait_pieces")
	_check(is_equal_approx(GS.hand_power(), 3.8 * 1.4), "다섯 조각 더: ×%.2f" % GS.hand_power())
	GS.tool_changed.disconnect(on_tool)

## 꾹 눌러 던지기 (v6.4): 배우면 누르고 있는 동안 먹이가 하나씩 모이고, 놓으면 모은 만큼 한꺼번에 던진다.
func _test_charge() -> void:
	_fresh()
	_check(not GS.can_charge() and GS.throw_least() == 1 and GS.throw_most() == 1 and is_equal_approx(GS.charged(99.0), 1.0), "배우기 전에는 모이지 않는다")
	_check(GS.begin_throw(15).used == 1, "배우기 전에는 하나씩만")
	for tool in IncData.tools():
		for level in [1, 3, 5]:
			_fresh()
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
			_check(is_equal_approx(GS.charged(0.0), tool.breads) and is_equal_approx(GS.charged(tap), tool.breads) and is_equal_approx(GS.charged(tap + full * .5), (tool.breads + most) * .5), "%s Lv.%d: 톡 누르면 평소만큼, 꾹 누르면 차오른다" % [tool.name, level])
			_check(is_equal_approx(GS.charged(tap + full), most) and is_equal_approx(GS.charged(99.0), most) and full < 9.0, "%s Lv.%d: %.1f초면 다 모이고 더 넘치지 않는다" % [tool.name, level, full])
			# 모아 던지면 여러 번 나눠 던지는 것보다 빠르다
			_check((GS.throw_seconds() + full) / most < GS.throw_seconds() / tool.breads or most == tool.breads, "%s Lv.%d: 모아 던지는 쪽이 빠르다" % [tool.name, level])
			GS._carry = 0.0
			var ctx: Dictionary = GS.begin_throw(most)
			_check(ctx.used == most and is_equal_approx(ctx.share, most) and GS.count("charged") == int(most > tool.breads), "%s Lv.%d: 모은 만큼 던진다" % [tool.name, level])
			var got: Dictionary = GS.resolve_throw(ctx)
			_check(got.birds == int(most * tool.birds + .000001) and GS.count("throws") == 1, "%s Lv.%d: 모은 만큼 온다" % [tool.name, level])
			_check(got.coins.size() == clampi(_sum(got.coins) / 100, 1, IncData.TOOL_COIN_COUNT[tool.tier - 1] + mini(most - tool.breads, IncData.CHARGE_COINS)), "%s Lv.%d: 동전도 더 잘게 나뉜다 (%d개)" % [tool.name, level, got.coins.size()])
			_check(GS.begin_throw(1).used == tool.breads, "%s Lv.%d: 살짝 누르면 평소만큼" % [tool.name, level])
	# 빠른 모으기: 다 키우면 절반의 시간에 모인다
	_fresh()
	GS.upgrades = {"upg_bait_charge": 5}
	var slow := _full_time()
	GS.upgrades["upg_charge_speed"] = 5
	_check(absf(_full_time() / slow - .5) < .001, "빠른 모으기: %.1f초 → %.1f초" % [slow, _full_time()])

## 맨손으로 빨리 던지는 과자와 사료: 한 줌(먹이 하나)을 여러 번에 나눠 던져도 모두 합치면 한 줌만큼 온다.
func _test_quick() -> void:
	var quick := 0
	for bait in IncData.BAITS:
		if bait.quick == 1:
			continue
		quick += 1
		_fresh()
		GS.baits[bait.id] = true
		GS.equip_bait(bait.id)
		for i in int(bait.quick) * 2:
			_check(_throw().birds >= 1, "%s: 조금 던져도 한 마리는 온다" % bait.name)
		_check(GS.pigeons == bait.birds * 2, "%s: 두 줌에 비둘기 %d마리" % [bait.name, GS.pigeons])
		# 도구에 넣어 쏘거나 모아 던지면 나누지 않는다
		GS.tools = {"tool_03_slingshot": true}
		GS.equip_tool("tool_03_slingshot")
		_check(is_equal_approx(GS.begin_throw().share, 2.0), bait.name + ": 새총으로 쏘면 한 번에 둘")
		GS.throw_locked = false
		GS.equip_tool("tool_01_hand")
		GS.upgrades = {"upg_bait_charge": 1}
		_check(is_equal_approx(GS.begin_throw(3).share, 3.0), bait.name + ": 꾹 눌러 던지면 세 줌")
	_check(quick == 5, "나눠 던지는 먹이 다섯 가지 (%d)" % quick)

## 처음 누른 때부터 다 모일 때까지 걸리는 시간 (손을 떼기 전의 짧은 틈은 뺀다)
func _full_time() -> float:
	var lo := 0.0
	var hi := 60.0
	for i in 40:
		var mid := (lo + hi) * .5
		if GS.charged(mid) >= GS.throw_most() - 1e-6:
			hi = mid
		else:
			lo = mid
	return hi - IncData.CHARGE_AFTER

## 자동 살포기 4종 (ADR-049 · 051): 사면 광장에 서고, 아침마다 켜야 돈다. 켜면 예열한 뒤 저녁까지 지금 든 먹이를 뿌린다.
func _test_dispensers() -> void:
	_fresh()
	var fired: Array = []
	var grew: Array = []
	var on_fire := func(id: String, ctx: Dictionary) -> void: fired.append([id, ctx])
	var on_grow := func(id: String, level: int) -> void: grew.append([id, level])
	GS.dispenser_fired.connect(on_fire)
	GS.dispenser_grew.connect(on_grow)
	GS.advance(10.0)
	_check(fired.is_empty() and not GS.switch_on("auto_01_sprinkler"), "사기 전에는 아무 일도 없다")
	var last := {"price": 0, "birds": 0.0}
	for machine in IncData.dispensers():
		_check(machine.price > last.price and machine.birds > last.birds and machine.max == 10 and machine.tall > .3, machine.name + ": 앞의 것보다 비싸고 좋다")
		_check(ResourceLoader.exists("res://assets/models/gear/%s.glb" % machine.model) and machine.text.length() > 30 and machine.fast < machine.slow, machine.name + ": 모델과 글이 있다")
		last = machine
		_fresh()
		fired.clear()
		grew.clear()
		GS.money = machine.price - 1
		_check(not GS.buy_dispenser(machine.id) and GS.dispenser_level(machine.id) == 0, machine.name + ": 돈이 모자라면 못 산다")
		GS.money = machine.price
		_check(GS.buy_dispenser(machine.id) and GS.money == 0 and grew == [[machine.id, 1]], machine.name + ": 사면 1단계로 선다")
		GS.advance(5.0)
		_check(fired.is_empty() and not GS.machine_on(machine.id), machine.name + ": 켜기 전에는 돌지 않는다")
		_check(GS.switch_on(machine.id) and GS.machine_on(machine.id) and GS.warm_up() == 4.0, machine.name + ": 켠다")
		GS.advance(3.99)
		_check(fired.is_empty(), machine.name + ": 예열 4초")
		GS.advance(.02)
		GS.advance(.01)
		_check(fired.size() == 1 and fired[0][0] == machine.id and fired[0][1].pieces == machine.pieces and fired[0][1].used == machine.breads and fired[0][1].bait_def.id == "bread_white", "%s: 한 번에 먹이 %d개" % [machine.name, machine.breads])
		GS.paused = true
		GS.advance(60.0)
		GS.paused = false
		GS.clock_held = true
		GS.advance(60.0)
		GS.clock_held = false
		_check(fired.size() == 1, machine.name + ": 메뉴에서도, 바게트가 떨어지는 동안에도 쉰다")
		GS.advance(machine.slow - .03)
		_check(fired.size() == 1, machine.name + ": 아직")
		GS.advance(.04)
		_check(fired.size() == 2, "%s: %.1f초마다" % [machine.name, machine.slow])
		# 던진 횟수는 건드리지 않고, 동전은 하나로 떨어진다
		GS._carry = 0.0
		var birds: float = machine.breads * machine.birds
		var result: Dictionary = GS.resolve_throw(fired[0][1])
		_check(result.birds == int(birds + .000001) and GS.count("throws") == 0, "%s: 비둘기 %d마리" % [machine.name, result.birds])
		_check(result.coins.size() == 1 and absf(result.coins[0] - machine.breads * 50.0 * pow(machine.birds, .42)) <= 5.0, "%s: 동전은 하나 (%s)" % [machine.name, result.coins])
		# 도는 동안 먹이를 바꿔 들면 바꾼 먹이가 나온다
		GS.baits["bread_salt"] = true
		GS.equip_bait("bread_salt")
		GS.advance(machine.slow)
		_check(fired.size() == 3 and fired[2][1].bait_def.id == "bread_salt", machine.name + ": 지금 든 먹이를 뿌린다")
		GS.equip_bait("bread_white")
		var step: float = pow(machine.fast / machine.slow, 1.0 / 9.0)
		for level in range(2, machine.max + 1):
			var price: int = GS.dispenser_price(machine.id)
			_check(absf(price / (machine.price * pow(machine.grow, level - 1)) - 1.0) < .051, "%s %d단계 값 %d" % [machine.name, level, price])
			var next: float = GS.dispenser_every(machine.id, level)
			_check(is_equal_approx(next / GS.dispenser_every(machine.id), step), "%s %d단계: 빨라진다" % [machine.name, level])
			GS.money = price
			_check(GS.buy_dispenser(machine.id) and GS.money == 0 and next == GS.dispenser_every(machine.id), "%s %d단계: 미리 본 값 그대로" % [machine.name, level])
		GS.money = 1_000_000_000_000
		_check(GS.dispenser_maxed(machine.id) and not GS.buy_dispenser(machine.id) and is_equal_approx(GS.dispenser_every(machine.id), machine.fast), "%s: 10단계가 끝 (%.1f초마다)" % [machine.name, machine.fast])
		# 끝 단계에서는 한 프레임이 길어도 밀린 만큼 다 뿌린다
		GS.advance(machine.slow)
		fired.clear()
		for i in 20:
			GS.advance(.5)
		_check(absf(fired.size() - 10.0 / machine.fast) <= 1.5, "%s: 10초에 %d번" % [machine.name, fired.size()])
		GS.advance(60.0)
		fired.clear()
		GS.advance(60.0)
		_check(not GS.day_on and fired.is_empty() and GS.machines.is_empty(), machine.name + ": 저녁이 되면 꺼진다")
	# 넷이 함께 돌아도 저마다 제 박자를 지킨다
	_fresh()
	for machine in IncData.dispensers():
		GS.dispensers[machine.id] = 1
		GS.switch_on(machine.id)
	GS.advance(4.0)
	fired.clear()
	for i in 400:
		GS.advance(.05)
	for machine in IncData.dispensers():
		var times := fired.filter(func(f: Array) -> bool: return f[0] == machine.id).size()
		_check(absf(times - 20.0 / machine.slow) <= 1.0, "%s: 20초에 %d번" % [machine.name, times])
	# 고슴도치가 있으면 예열이 없다
	_fresh()
	GS._join("hedgehog")
	GS.dispensers = {"auto_01_sprinkler": 1}
	fired.clear()
	GS.switch_on("auto_01_sprinkler")
	GS.advance(.05)
	_check(fired.size() == 1, "고슴도치: 켜자마자 나온다")
	GS.dispenser_fired.disconnect(on_fire)
	GS.dispenser_grew.disconnect(on_grow)

## 필살기 (v6.6): 지금 든 먹이 100개를 뭉쳐 떨어뜨린다. 손에 든 도구와 따로 논다.
func _test_ultimate() -> void:
	var seen: Array = []
	var on_ready := func() -> void: seen.append("ready")
	var on_rush := func(sec: float) -> void: seen.append(sec)
	GS.ultimate_ready.connect(on_ready)
	GS.rush_changed.connect(on_rush)
	_fresh()
	_check(not GS.can_ultimate() and GS.begin_ultimate().is_empty(), "사기 전에는 쓸 수 없다")
	var price: float = IncData.ultimate().price
	GS.money = int(price) - 1
	_check(not GS.buy_ultimate(), "돈이 모자라면 못 산다")
	var waits := [90.0, 78.75, 67.5, 56.25, 45.0]
	for level in range(1, 6):
		_check(absf(GS.ultimate_price() / price - 1.0) < .051, "필살기 %d단계 값 %d" % [level, GS.ultimate_price()])
		GS.money = GS.ultimate_price()
		_check(GS.buy_ultimate() and GS.money == 0 and GS.ultimate == level, "%d단계" % level)
		_check(is_equal_approx(GS.ultimate_cooldown(), waits[level-1]) and is_equal_approx(GS.ultimate_power(), 250.0 * (1.0 + .5 * (level - 1))), "%d단계: %.2f초마다 ×%.0f" % [level, GS.ultimate_cooldown(), GS.ultimate_power()])
		price *= 2.5
	GS.money = 1_000_000_000_000
	_check(GS.ultimate_maxed() and not GS.buy_ultimate(), "5단계가 끝")
	# 낮에 산 것은 그 자리에서 쓸 수 있고, 손은 그대로 던질 수 있다
	_fresh()
	GS.upgrades = {"upg_day_time": 10}
	_next_day()
	GS.ultimate = 1
	GS.ultimate_left = 0.0
	GS.tools = {"tool_02_basket": true}
	GS.equip_tool("tool_02_basket")
	var ctx: Dictionary = GS.begin_ultimate()
	_check(ctx.used == 100 and is_equal_approx(ctx.share, 100.0) and is_equal_approx(GS.ultimate_left, 90.0) and GS.count("throws") == 0 and GS.count("ultimates") == 1, "먹이 100개를 뭉치고 90초를 기다린다")
	_check(not GS.can_ultimate() and GS.begin_ultimate().is_empty(), "다시 찰 때까지 못 쓴다")
	var hand: Dictionary = GS.begin_throw()
	_check(hand.used == 3 and GS.equipped_tool_id == "tool_02_basket", "날아오는 동안에도 도구로 던진다")
	GS._pending.erase(hand.throw_id)
	GS.throw_locked = false
	GS._carry = 0.0
	GS.whistle_cooldown_remaining = 0.0
	var result: Dictionary = GS.resolve_throw(ctx)
	_check(result.birds == int(100 * 250 * 1.5 * IncData.RUSH) and result.coins.size() == 20, "떨어지면 비둘기 대군이 몰려온다 (%d마리, 동전 %d개)" % [result.birds, result.coins.size()])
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
	# 연출이 멈춰도 저절로 떨어진다
	ctx = GS.begin_ultimate()
	GS.throw_failsafe_sec = 5.0
	ctx.late = 5.0
	var before: int = GS.pigeons
	GS.advance(5.1)
	_check(GS.pigeons > before and GS._pending.is_empty(), "연출이 멈춰도 저절로 떨어진다")
	GS.throw_failsafe_sec = 1e9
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
	_check(_sum(GS.pet_stray()) == roundi(3.0 * GS.find_unit() / 100.0) * 100 and GS.find_unit() > 300.0, "좋은 도구를 들면 선물도 커진다")

## ---- 이웃이 권하는 스킬 개조 (v7) ---------------------------------------------
## 기획표의 글에 적힌 숫자와 규칙의 숫자가 같은지, 누가 언제 찾아오는지, 하나를 고르면 무엇이 달라지는지
func _test_mod_visits() -> void:
	var mods := IncData.mods()
	for def in mods:
		_check(def.name != "" and def.group_name != "" and def.npc_name != "" and def.says != "" and def.up != "" and def.down != "" and def.hover != "" and def.only == def.group + "_style", def.id + ": 빈칸 없음")
		_check(ResourceLoader.exists("res://assets/ui/%s.png" % def.art), "%s: 그림 있음 (%s)" % [def.id, def.art])
		_check(def.up.count("[") in [1, 2] and def.up.count("[") == def.up.count("]") and def.down.count("[") == 1 and def.down.count("]") == 1, "%s: 힘줄 말이 [ ] 안에 있다 (%s / %s)" % [def.id, def.up, def.down])
	_check(mods.size() == 12 and IncData.mod_groups() == ["throw", "whistle", "dispenser", "orbital"], "네 묶음 열둘 %s" % [IncData.mod_groups()])
	var visits: Array = []
	for group in IncData.mod_groups():
		var three := IncData.mods_in(group)
		visits.append([three[0].npc, three[0].needs])
		_check(three.size() == 3 and three.all(func(d: Dictionary) -> bool: return d.group == group and d.npc == three[0].npc and d.needs == three[0].needs and d.says == three[0].says and d.group_name == three[0].group_name), group + ": 한 이웃이 같은 때에 셋을 권한다")
	_check(visits == [["baker", "upg_bait_charge"], ["police", "whistle_10"], ["rider", "any_dispenser"], ["baker", "tool_08_orbital"]], "누가 언제 찾아오는지 %s" % [visits])
	# 글에 적힌 숫자는 모두 규칙과 같다
	var part := func(v: float) -> String: return "%+d%%" % roundi(100 * (v - 1))
	var told_as := {
		"mod_throw_minigun": {"up": "×%.1f" % IncData.MINIGUN_SPEED},
		"mod_throw_megaloaf": {"up": "×%.1f" % IncData.MEGALOAF_BIRDS, "down": part.call(IncData.MEGALOAF_SINGLE)},
		"mod_throw_firework": {"down": part.call(IncData.FIREWORK_CHARGE)},
		"mod_whistle_symphony": {"up": "×%.1f" % IncData.SYMPHONY_FEVER, "down": part.call(IncData.SYMPHONY_COOLDOWN), "hover": "두 배"},
		"mod_whistle_snap": {"up": part.call(IncData.SNAP_COOLDOWN)},
		"mod_whistle_coinrain": {"up": "500원", "down": "절반", "hover": "500원"},
		"mod_disp_overclock": {"up": "×%.1f" % IncData.OVERCLOCK_SPEED, "down": "+%d초" % int(IncData.OVERCLOCK_WARM)},
		"mod_disp_eco": {"up": "×%.1f" % IncData.ECO_BIRDS, "down": part.call(IncData.ECO_SPEED), "hover": "두 배"},
		"mod_disp_idleking": {"up": "×%.1f" % IncData.IDLE_SPEED, "down": part.call(IncData.IDLE_HAND)},
		"mod_orbital_heavy": {"up": "×%.1f" % IncData.HEAVY_BIRDS, "down": "×%.1f" % IncData.HEAVY_COOLDOWN, "hover": "두 배"},
		"mod_orbital_aura": {"up": "%d초" % int(IncData.AURA_SECONDS), "down": part.call(IncData.AURA_HIT), "hover": "%d초" % int(IncData.AURA_SECONDS)},
		"mod_orbital_triple": {"up": part.call(IncData.TRIPLE_COOLDOWN), "down": part.call(IncData.TRIPLE_REACH), "hover": "세 번"},
	}
	_check(told_as.size() == mods.size(), "열둘을 모두 견준다")
	var figure := RegEx.create_from_string("×\\d+\\.\\d+|[+-]\\d+%|\\+\\d+초")
	for id: String in told_as:
		var def := IncData.get_mod(id)
		for key: String in told_as[id]:
			_check(String(def[key]).contains(told_as[id][key]), "%s: 기획표의 %s에 %s (%s)" % [id, key, told_as[id][key], def[key]])
		for key: String in ["up", "down", "hover"]:                       # 규칙에 없는 배수나 %가 따로 적혀 있지 않다
			for hit in figure.search_all(def[key]):
				_check(told_as[id].values().any(func(t: String) -> bool: return t == hit.get_string()), "%s: %s의 %s는 규칙의 숫자다" % [id, key, hit.get_string()])
	_check(IncData.RAIN_FEVER == .5 and absf(IncData.ECO_BIRDS - 2.0) < .2, "절반은 절반, 두 배는 두 배쯤")
	# 비둘기가 아무리 모여도 스킬을 배우거나 써 보기 전에는 아무도 오지 않는다
	_fresh()
	GS.add_pigeons(700_000_000)
	_check(GS.mod_due() == "" and mods.all(func(d: Dictionary) -> bool: return not GS.mod_ready(d.group) and not GS.pick_mod(d.id)) and GS.mods.is_empty(), "배우지 않은 스킬은 아무도 권하지 않는다")
	# 휘파람은 열 번째를 분 그날, 나머지는 산 그날
	for i in 10:
		_check(GS.mod_steps("whistle") == [i, 10] and not GS.mod_ready("whistle") and GS.mod_due() == "", "휘파람 %d번: 아직" % i)
		GS.whistle_cooldown_remaining = 0.0
		GS.do_whistle()
	_check(GS.mod_steps("whistle") == [10, 10] and GS.mod_due() == "whistle", "휘파람을 열 번 불면 신입 순경")
	GS.money = 20_000_000_000
	_check(GS.mod_steps("dispenser") == [0, 1] and GS.buy_dispenser("auto_02_catapult") and GS.mod_steps("dispenser") == [1, 1] and GS.mod_ready("dispenser") and GS.mod_due() == "whistle", "어느 살포기든 하나 세우면 배달 라이더")
	_check(GS.mod_steps("orbital") == [0, 1] and GS.buy_ultimate() and GS.mod_steps("orbital") == [1, 1] and GS.mod_ready("orbital"), "필살기를 사면 빵집 사장님")
	_check(GS.mod_steps("throw") == [0, 1] and GS.buy_upgrade("upg_bait_charge") and GS.mod_steps("throw") == [1, 1] and GS.mod_due() == "throw", "꾹 눌러 와르르를 배우면 빵집 사장님. 여럿이면 표의 차례대로")
	# 찾아온 이웃마다 하나씩만 고른다
	var told: Array = []
	var on_pick := func(id: String) -> void: told.append(id)
	GS.mod_picked.connect(on_pick)
	_check(not GS.pick_mod("없는 개조") and GS.mods.is_empty(), "표에 없는 것은 고를 수 없다")
	for k in 4:
		var group: String = IncData.mod_groups()[k]
		var three := IncData.mods_in(group)
		var id: String = three[k % 3].id
		_check(GS.mod_due() == group and GS.pick_mod(id) and GS.has_mod(id) and GS.mod_in(group) == id and GS.mods[id] == k + 1 and told.size() == k + 1 and told.back() == id, "%d번째: %s" % [k + 1, three[k % 3].name])
		_check(not GS.mod_ready(group) and three.all(func(d: Dictionary) -> bool: return not GS.pick_mod(d.id)) and GS.mods.size() == k + 1, group + ": 하나를 고르면 바꾸거나 더 고를 수 없다")
	_check(GS.mod_due() == "" and told.size() == 4, "넷을 다 고르면 더 오지 않는다")
	GS.mod_picked.disconnect(on_pick)
	# 고른 것은 저장된다. 아직 고르지 않았으면 껐다 켜도 다시 찾아온다
	var picked: Dictionary = GS.mods.duplicate()
	var data: Dictionary = JSON.parse_string(JSON.stringify(GS.to_save()))
	_fresh()
	_check(GS.mods.is_empty() and GS.mod_due() == "", "새 게임에는 고른 것이 없다")
	GS.from_save(data)
	_check(GS.mods == picked and GS.mod_due() == "", "껐다 켜도 고른 것이 그대로다 %s" % [GS.mods])
	data.mods = {"mod_disp_eco": 1}
	GS.from_save(data)
	_check(GS.mods == {"mod_disp_eco": 1} and GS.mod_due() == "throw" and GS.mod_ready("whistle") and GS.mod_ready("orbital") and not GS.mod_ready("dispenser"), "고르기 전에 껐으면 다시 찾아온다")
	data.mods = {"mod_whistle_snap": 2, "mod_whistle_symphony": 1, "없는 개조": 3}
	GS.from_save(data)
	_check(GS.mods == {"mod_whistle_symphony": 1} and not GS.mod_ready("whistle"), "한 묶음에서 둘을 고른 저장이나 없는 것은 바로잡는다 %s" % [GS.mods])

## 스킬 개조 하나를 고른 채로 새로 시작한다
func _with(id: String, charge := 0) -> void:
	_fresh()
	if charge > 0:
		GS.upgrades["upg_bait_charge"] = charge
	if id != "":
		GS.mods = {id: 1}

func _test_mod_throw() -> void:
	# 기관총 손목: 2.2배 빨리 던지고, 모으는 재주는 없어진다. 송풍기는 바람이 세지는 도구라 그대로다
	for tool in IncData.tools():
		_with("", 4)
		GS.tools = {tool.id: true}
		GS.equip_tool(tool.id)
		var before: float = GS.throw_speed()
		var most: int = GS.throw_most()
		GS.mods = {"mod_throw_minigun": 1}
		_check(is_equal_approx(GS.throw_speed(), before * 2.2) and is_equal_approx(GS.begin_throw().speed, before * 2.2), tool.name + ": 기관총 손목은 2.2배 빠르다")
		_check(not GS.can_charge() and GS.throw_most() == (most if GS.streams() else tool.breads), tool.name + ": 모으지 않는다 (한 번에 %d개)" % GS.throw_most())
		_check(GS.upgrade_shut("upg_bait_charge") == not GS.streams() and GS.upgrade_shut("upg_charge_speed") == not GS.streams(), tool.name + ": 꾹 눌러 와르르와 빠른 모으기는 더 살 일이 없다")
	_with("mod_throw_minigun", 4)
	GS.money = 1_000_000_000
	_check(not GS.buy_upgrade("upg_bait_charge") and not GS.buy_upgrade("upg_charge_speed") and GS.buy_upgrade("upg_bait_rate"), "쓰지 않는 강화는 팔지 않는다")
	_check(is_equal_approx(GS.charged(99.0), 1.0) and GS.begin_throw(9).used == 1, "오래 눌러도 하나씩")
	# 거대 압축빵 · 산탄 폭죽: 끝까지 모았을 때만 더 온다
	for row: Array in [["mod_throw_megaloaf", "megaloaf", 2.2], ["mod_throw_firework", "firework", 2.0]]:
		for tool in IncData.tools():
			if tool.id == "tool_05_blower":
				continue
			var got := {}
			for id: String in ["", row[0]]:
				_with(id, 4)
				GS.tools = {tool.id: true}
				GS.equip_tool(tool.id)
				for want: int in [tool.breads, GS.throw_most() - 1, GS.throw_most()]:
					GS._carry = 0.0
					GS.throw_locked = false
					var ctx: Dictionary = GS.begin_throw(want)
					got[id + str(want)] = [GS.resolve_throw(ctx).birds, ctx.finish]
				got[id + "most"] = GS.throw_most()
			var full: int = got[row[0] + "most"]
			_check(got[row[0] + str(full)][1] == row[1] and absf(got[row[0] + str(full)][0] / float(got[str(full)][0]) - row[2]) < .12, "%s %s: 끝까지 모으면 ×%.1f (%s → %s)" % [tool.name, row[1], row[2], got[str(full)][0], got[row[0] + str(full)][0]])
			for less: int in [tool.breads, full - 1]:
				_check(got[row[0] + str(less)] == got[str(less)] and got[str(less)][1] == "", "%s %s: %d개만 모으면 그대로" % [tool.name, row[1], less])
	# 제약: 압축빵은 톡 던질 때만 35% 느리고, 폭죽은 모으는 데 25% 더 걸린다
	_with("", 4)
	var slow: float = GS.throw_seconds()
	var full_time := _full_time()
	_with("mod_throw_megaloaf", 4)
	_check(is_equal_approx(GS.throw_seconds(), slow * 1.35) and is_equal_approx(GS.throw_seconds(false), slow) and is_equal_approx(_full_time(), full_time), "거대 압축빵: 톡 던지기만 35%% 느리다")
	_check(is_equal_approx(GS.begin_throw(1).speed, 1.0 / 1.35), "톡 던지는 손도 느려진다")
	GS.throw_locked = false
	_check(is_equal_approx(GS.begin_throw(GS.throw_most()).speed, 1.0), "모아 던지는 손은 그대로")
	_with("mod_throw_firework", 4)
	_check(is_equal_approx(GS.throw_seconds(), slow) and absf(_full_time() / full_time - 1.25) < .001, "산탄 폭죽: 모으는 데 25%% 더 걸린다 (%.2f → %.2f초)" % [full_time, _full_time()])
	# 송풍기: 바람이 가장 세졌을 때 뿜는 빵에 붙는다
	for row: Array in [["mod_throw_megaloaf", 2.2], ["mod_throw_firework", 2.0]]:
		_with(row[0], 3)
		GS.tools = {"tool_05_blower": true}
		GS.equip_tool("tool_05_blower")
		var one: Dictionary = GS.begin_throw(1)
		GS.throw_locked = false
		var blast: Dictionary = GS.begin_throw(GS.throw_most())
		_check(one.finish == "" and blast.finish != "" and is_equal_approx(blast.power / one.power, row[1]), "송풍기 %s: 바람이 가장 셀 때 ×%.1f" % [row[0], row[1]])

func _test_mod_orbital() -> void:
	var plain := {}
	for id: String in ["", "mod_orbital_heavy", "mod_orbital_aura", "mod_orbital_triple"]:
		_with(id)
		GS.ultimate = 2
		var ctx: Dictionary = GS.begin_ultimate()
		var all: Array = [ctx] + ctx.more
		var wait: float = GS.ultimate_left
		_check(all.reduce(func(n: int, c: Dictionary) -> int: return n + c.used, 0) == 100 and is_equal_approx(all.reduce(func(n: float, c: Dictionary) -> float: return n + c.share, 0.0), 100.0), id + ": 먹이는 똑같이 100개")
		var hits: Array = []
		for one: Dictionary in all:
			hits.append(GS.birds_for(one.bait_def, one.share * one.power))
		if id == "":
			plain = {"wait": wait, "birds": hits[0]}
			_check(hits.size() == 1 and is_equal_approx(wait, 78.75), "개조하지 않은 필살기는 그대로")
			continue
		var want: Array = {"mod_orbital_heavy": [1, 2.5, 2.0], "mod_orbital_aura": [1, .7, 1.0], "mod_orbital_triple": [3, .4, .65]}[id]
		_check(hits.size() == want[0] and hits.all(func(n: float) -> bool: return is_equal_approx(n / plain.birds, want[1])), "%s: %d번 떨어지고 한 번에 ×%.1f %s" % [id, want[0], want[1], hits])
		_check(is_equal_approx(wait / plain.wait, want[2]) and is_equal_approx(GS.ultimate_cooldown(), wait), "%s: 다시 부르기까지 ×%.2f (%.1f초)" % [id, want[2], wait])
	# 3연타: 저마다 떨어질 때 정산하고, 연출이 멈춰도 저절로 떨어진다
	_with("mod_orbital_triple")
	GS.ultimate = 1
	var ctx: Dictionary = GS.begin_ultimate()
	_check([ctx.used, ctx.more[0].used, ctx.more[1].used] == [34, 33, 33], "100개를 34 · 33 · 33으로 나눈다")
	GS.resolve_throw(ctx)
	_check(GS._pending.size() == 2, "하나가 떨어지면 둘이 남는다")
	var had: int = GS.pigeons
	GS.resolve_throw(ctx.more[0])
	_check(GS.pigeons > had and GS.resolve_throw(ctx.more[0]).is_empty(), "저마다 한 번씩 정산한다")
	GS.throw_failsafe_sec = 5.0
	GS.ultimate_left = 0.0
	GS._pending.clear()
	had = GS.pigeons
	GS.begin_ultimate()
	GS.advance(5.1)
	var once: int = GS.pigeons
	GS.advance(2.1)
	_check(once > had and GS.pigeons > once and GS._pending.is_empty(), "연출이 멈춰도 셋 다 저절로 떨어진다")
	GS.throw_failsafe_sec = 1e9
	# 오오라: 15초 동안 비둘기와 동전이 1.5배. 폭주와도 휘파람과도 함께 곱한다
	var told: Array = []
	var on_aura := func(sec: float) -> void: told.append(sec)
	GS.aura_changed.connect(on_aura)
	_with("mod_orbital_aura")
	GS.ultimate = 1
	GS.resolve_throw(GS.begin_ultimate())
	_check(is_equal_approx(GS.aura_left, 15.0) and told == [15.0], "떨어지면 황금빛 15초")
	GS.advance(IncData.RUSH_SECONDS + .1)
	var bread := IncData.get_bait("bread_white")
	_check(is_equal_approx(GS.birds_for(bread, 1.0), 1.5) and is_equal_approx(GS.coins_for(bread, 1.0), 75.0) and is_equal_approx(GS.fever_mult(), 1.5), "황금빛 속에서는 비둘기도 동전도 1.5배")
	GS.fever_left = 3.0
	_check(is_equal_approx(GS.fever_mult(), 2.25), "휘파람 피버와 함께면 2.25배")
	GS.fever_left = 0.0
	GS.advance(5.0)
	_check(GS.aura_left == 0.0 and told == [15.0, 0.0] and is_equal_approx(GS.birds_for(bread, 1.0), 1.0), "15초 뒤에는 원래대로")
	# 저녁이 되면 황금빛도 그 자리에서 꺼진다
	GS.ultimate_left = 0.0
	GS.resolve_throw(GS.begin_ultimate())
	GS.end_day()
	_check(told == [15.0, 0.0, 15.0, 0.0] and GS.aura_left == 0.0, "저녁이 되면 꺼진다")
	GS.aura_changed.disconnect(on_aura)

func _test_mod_whistle() -> void:
	# 장기전 교향곡: 피버 2배, 쿨타임 1.5배
	_with("mod_whistle_symphony")
	GS.do_whistle()
	_check(is_equal_approx(GS.fever_left, 10.0) and is_equal_approx(GS.whistle_cooldown_remaining, 22.5) and is_equal_approx(GS.fever_mult(), 1.5), "교향곡: 피버 10초, 다시 불기까지 22.5초")
	# 즉발 기습: 피버 없이 바로 몰려온다. 쿨타임은 65% 짧다
	var told: Array = []
	var on_snap := func(birds: int, coins: Array[int]) -> void: told.append([birds, _sum(coins)])
	GS.whistle_snapped.connect(on_snap)
	_with("mod_whistle_snap")
	GS.do_whistle()
	_check(told.size() == 1 and told[0][0] == GS.pigeons and GS.pigeons >= 1 and told[0][1] == 0 and GS.ground_value == 0, "기습: 부는 순간 비둘기가 늘어난다 %s" % [told])
	_check(GS.fever_left == 0.0 and is_equal_approx(GS.fever_mult(), 1.0) and is_equal_approx(GS.whistle_cooldown_remaining, 5.25), "기습: 피버는 없고 5.25초 뒤에 또 분다")
	var small: int = GS.snap_birds()
	GS.upgrades = {"upg_whistle_fever": 8, "upg_whistle_duration": 6, "upg_whistle_coin_drop": 8, "upg_bait_charge": 5, "upg_bait_power": 10}
	GS.tools = {"tool_06_bazooka": true}
	GS.equip_tool("tool_06_bazooka")
	_check(GS.snap_birds() > 200 * small and GS.snap_birds(2.94, 14.0) >= GS.snap_birds(1.5, 5.0), "휘파람과 도구를 키우면 함께 커진다 (%d → %d)" % [small, GS.snap_birds()])
	GS.whistle_cooldown_remaining = 0.0
	GS.whistle_waited = 0.0
	told.clear()
	GS.do_whistle()
	var one: float = GS.hand_worth() / GS.hand_rate()           # 손으로 던져 부른 비둘기 한 마리가 떨어뜨리는 동전
	_check(told.size() == 1 and told[0][1] > 0 and absf(told[0][1] - told[0][0] * one * 1.44) <= 5.0 and GS.ground_value == told[0][1], "황금 음표를 키웠으면 동전도 떨어진다 %s" % [told])
	# 피버로 던졌을 때와 견주어 터무니없지 않다: 피버가 벌어 줄 비둘기의 0.1~0.6배가 한꺼번에 온다
	var fever: float = GS.hand_rate() * (GS.ability("whistle_fever_mult") - 1.0) * GS.ability("whistle_fever_duration")
	_check(GS.snap_birds() / fever > .1 and GS.snap_birds() / fever < .6, "기습 한 번은 피버 한 번의 %.2f배" % [GS.snap_birds() / fever])
	# 다시 불 수 있게 된 뒤 참으면 참은 만큼, 6초면 2.5배까지 더 온다 (3초면 1.38배). 분 뒤에는 처음부터 다시 센다
	GS.day_left = 1000.0
	var base: int = GS.snap_birds()
	var waited: Array = []
	for wait: float in [0.0, 3.0, 6.0, 20.0]:
		GS.advance(GS.whistle_cooldown_remaining + .001)
		GS.whistle_waited = 0.0
		GS.advance(wait)
		told.clear()
		GS.do_whistle()
		waited.append(float(told[0][0]) / base)
	_check(range(4).all(func(i: int) -> bool: return absf(waited[i] - [1.0, 1.375, 2.5, 2.5][i]) < .01) and GS.whistle_waited == 0.0, "참았다 불면 더 많이 몰려온다 %s" % [waited])
	# 앵무새와 필살기도 휘파람처럼 몰려오게 한다. 앵무새의 몫은 조금 적다
	GS._join("parrot")
	GS.whistle_cooldown_remaining = 0.0
	GS.whistle_waited = 0.0
	told.clear()
	var blown: int = GS.count("whistles")
	GS.do_whistle()
	GS.advance(3.1)
	_check(told.size() == 2 and GS.count("whistles") == blown + 1 and absf(told[1][0] / float(told[0][0]) - .35) < .01, "앵무새가 따라 불면 한 번 더 몰려온다 %s" % [told])
	GS.whistle_snapped.disconnect(on_snap)
	# 피버 중에 기습을 고르면 피버는 그 자리에서 끝난다
	_with("")
	GS.do_whistle()
	GS.counts["whistles"] = 10
	_check(GS.fever_left > 0.0 and GS.pick_mod("mod_whistle_snap") and GS.fever_left == 0.0 and GS.whistle_cooldown_remaining <= 5.25, "피버 중에 고르면 피버가 끝나고 숨도 짧아진다")
	# 황금 동전 비: 피버 동안 금화가 비처럼. 더 오는 비둘기는 절반
	var rain: Array = []
	var on_rain := func(value: int) -> void: rain.append(value)
	GS.coin_rained.connect(on_rain)
	_with("mod_whistle_coinrain")
	GS.do_whistle()
	_check(is_equal_approx(GS.fever_mult(), 1.25) and is_equal_approx(GS.fever_left, 5.0), "동전 비: 피버는 1.25배")
	for i in 100:
		GS.advance(.1)
	_check(rain.size() >= 12 and rain.size() <= 13 and rain.all(func(v: int) -> bool: return v == 500) and GS.ground_value == 500 * rain.size(), "피버 5초 동안 ₩500 금화 %d개" % rain.size())
	rain.clear()
	GS.advance(5.0)
	_check(rain.is_empty(), "피버가 끝나면 그친다")
	GS.tools = {"tool_07_drone": true}
	GS.equip_tool("tool_07_drone")
	GS.baits["bread_loaf"] = true
	GS.equip_bait("bread_loaf")
	GS.upgrades = {"upg_bait_charge": 5, "upg_bait_power": 10, "upg_whistle_coin_drop": 8}
	var part: float = GS.rain_coin() / IncData.RAIN_EVERY / (GS.hand_worth() * GS.ability("whistle_coin_mult"))
	_check(GS.rain_coin() % 500 == 0 and absf(part - .3) < .01, "금화의 값은 손으로 버는 돈을 따라 커진다 (₩%d, %.2f)" % [GS.rain_coin(), part])
	GS.coin_rained.disconnect(on_rain)

func _test_mod_dispensers() -> void:
	for machine in IncData.dispensers():
		var base := {}
		for id: String in ["", "mod_disp_overclock", "mod_disp_eco", "mod_disp_idleking"]:
			_with(id)
			var fired: Array = []
			var on_fire := func(_id: String, ctx: Dictionary) -> void: fired.append(ctx)
			GS.dispenser_fired.connect(on_fire)
			GS.dispensers = {machine.id: 5}
			GS.switch_on(machine.id)
			GS.advance(GS.warm_up())
			GS.advance(.01)
			GS.dispenser_fired.disconnect(on_fire)
			var now := {"every": GS.dispenser_every(machine.id), "warm": GS.warm_up(), "birds": GS.birds_for(fired[0].bait_def, fired[0].share * fired[0].power), "hand": GS.hand_power()}
			_check(fired.size() == 1 and fired[0].used == machine.breads, "%s %s: 한 번에 먹이 %d개" % [machine.name, id, machine.breads])
			if id == "":
				base = now
				continue
			var want: Array = {"mod_disp_overclock": [1.8, 3.0, 1.0, 1.0], "mod_disp_eco": [.7, 0.0, 2.1, 1.0], "mod_disp_idleking": [1.6, 0.0, 1.0, .9]}[id]
			_check(is_equal_approx(base.every / now.every, want[0]), "%s %s: 빠르기 ×%.1f" % [machine.name, id, want[0]])
			_check(is_equal_approx(now.warm - base.warm, want[1]), "%s %s: 시동이 %.0f초 더 걸린다" % [machine.name, id, want[1]])
			_check(is_equal_approx(now.birds / base.birds, want[2]), "%s %s: 한 번에 비둘기 ×%.1f" % [machine.name, id, want[2]])
			_check(is_equal_approx(now.hand / base.hand, want[3]), "%s %s: 손으로 던진 먹이 ×%.1f" % [machine.name, id, want[3]])
	# 고슴도치가 있으면 예열은 없지만, 오버클럭의 시동은 그대로 걸린다
	_with("mod_disp_overclock")
	GS._join("hedgehog")
	_check(GS.warm_up() == 3.0, "고슴도치와 오버클럭: 3초")
	# 방치형 자동화: 일하는 동물도 1.6배 자주 일한다. 카피바라와 함께면 곱한다
	_with("mod_disp_idleking")
	GS._join("magpie")
	_check(is_equal_approx(GS.helper_interval("magpie"), 14.0 / 1.6), "까치가 %.1f초마다" % GS.helper_interval("magpie"))
	GS._join("capybara")
	_check(is_equal_approx(GS.helper_interval("magpie"), 14.0 * .75 / 1.6), "카피바라까지 있으면 %.1f초마다" % GS.helper_interval("magpie"))
	# 필살기는 손으로 던진 것이 아니다
	_with("")
	GS.ultimate = 1
	var full: float = GS.ultimate_power()
	GS.mods = {"mod_disp_idleking": 1}
	_check(is_equal_approx(GS.ultimate_power(), full), "방치형 자동화는 필살기를 약하게 하지 않는다")
	# 돌고 있던 살포기도 고른 순간부터 빨라진다
	_with("")
	GS.dispensers = {"auto_02_catapult": 1}
	GS.switch_on("auto_02_catapult")
	GS.advance(4.0)
	GS.advance(.01)
	_check(GS.pick_mod("mod_disp_overclock") and GS._auto_wait["auto_02_catapult"] <= GS.dispenser_every("auto_02_catapult") + .001, "기다리던 시간도 줄어든다")

func _write_save(data: Variant) -> void:
	var f := FileAccess.open(GS.SAVE_PATH, FileAccess.WRITE)
	f.store_string(data if data is String else JSON.stringify(data))
	f.close()

func _test_save() -> void:
	_fresh()
	_next_day()
	GS.add_pigeons(9_007_199_254_740_993)
	GS.companions = {"sparrow": 1, "rat": 2, "cat": 3}
	GS.money = 9_007_199_254_740_995
	GS.money_earned = 9_007_199_254_740_997
	GS.baits = {"bread_white": true, "bread_salt": true, "bread_loaf": true}
	GS.equip_bait("bread_loaf")
	GS.upgrades = {"upg_bait_power": 2, "upg_day_time": 3}
	GS.tools = {"tool_02_basket": true, "tool_05_blower": true}
	GS.equipped_tool_id = "tool_02_basket"
	GS.dispensers = {"auto_01_sprinkler": 3, "auto_04_bread_turret": 1}
	GS.ultimate = 2
	GS.ground_value = 700
	GS.play_seconds = 1234.5
	GS.set_skin("santa", true)
	GS.save_enabled = true
	var file := ProjectSettings.globalize_path(GS.SAVE_PATH)
	_check(not FileAccess.file_exists(file), "저장을 끄면 파일을 만들지 않는다")
	GS.end_day()
	_check(GS.has_saved_run and FileAccess.file_exists(GS.SAVE_PATH), "저녁마다 저장된다")
	_check(not FileAccess.file_exists(GS.SAVE_PATH + ".tmp"), "임시 파일은 남지 않는다")
	GS.reset_run()
	_check(GS.load_game() and not GS.day_on, "불러오기: 광장은 아직 닫혀 있다")
	_check(GS.day == 3 and GS.best == 9_007_199_254_740_993 and GS.money == 9_007_199_254_740_995 + 350 and GS.money_earned == 9_007_199_254_740_997 + 350, "날짜와 큰 수가 어긋나지 않는다 (%d, %d)" % [GS.best, GS.money])
	_check(GS.baits.size() == 3 and GS.has_bait("bread_salt") and GS.selected_bait == "bread_loaf", "산 먹이와 든 먹이")
	_check(GS.upgrade_level("upg_bait_power") == 2 and GS.skin_on("santa") and GS.ultimate == 2 and is_equal_approx(GS.play_seconds, 1234.5) and GS.top_rate > 0.0, "강화 · 스킨 · 필살기 · 놀던 시간")
	_check(GS.tools.size() == 2 and GS.equipped_tool_id == "tool_02_basket" and GS.dispensers == {"auto_01_sprinkler": 3, "auto_04_bread_turret": 1}, "도구와 살포기")
	var here := IncData.companions().filter(func(def: Dictionary) -> bool: return def.by == "pigeons_total" or def.id in ["cat", "rat"])
	_check(GS.companions.size() == here.size() and GS.stage == 9, "이미 조건을 채운 동료는 알리지 않고 와 있다 (%d)" % GS.companions.size())
	_check(not GS.ending_seen, "엔딩을 못 보고 껐으면 다시 켰을 때 볼 수 있다")
	GS.note_ending()
	GS.reset_run()
	_check(GS.load_game() and GS.ending_seen, "본 엔딩은 다시 부르지 않는다")
	# 낮에 끄면 그날 아침부터 다시 한다: 번 돈은 남고, 모으던 비둘기는 세지 않는다
	_fresh()
	GS.add_pigeons(30)
	GS.collect(500)
	GS.save_before_leaving()
	GS.reset_run()
	_check(GS.load_game() and GS.day == 1 and GS.pigeons == 0 and GS.best == 30 and GS.money == 500 and GS.has_companion("sparrow"), "낮에 끄면 그날 아침부터")
	GS.start_day()
	_check(GS.day_on and GS.pigeons == 0 and GS.day_left == 47.0, "다시 연 광장은 0마리, 참새 덕에 47초")
	_write_save("{깨진 저장")
	_check(not GS.load_game() and GS.read_save().is_empty(), "깨진 저장은 무시한다")
	_write_save({"version": 99, "day": 4})
	_check(not GS.load_game(), "모르는 판의 저장은 열지 않는다")
	GS.save_enabled = false

## 예전 저장을 잇는다. 날짜 없이 모으던 때의 비둘기는 하루 기록이 아니므로 기록은 새로 쓰고, 산 것과 번 돈은 모두 가져온다.
func _test_old_save() -> void:
	var noisy := [0]
	var on_any := func(_id: Variant) -> void: noisy[0] += 1
	GS.companion_unlocked.connect(on_any)
	GS.tier_unlocked.connect(on_any)
	# v5.5 (새 네 종, 도우미 여덟)
	_write_save({"version": 5, "birds": {"pigeon": "70000", "sparrow": "20000", "crow": "9000", "seagull": "1000"}, "money": "500", "earned": "900000",
		"stage": 4, "stock": {"bread_garlic": 7}, "selected": "bread_garlic", "helpers": {"rat_base": 5, "cat_base": 3, "rat_shrew": 1, "cat_raccoon": 2},
		"hearts": {"cat_calico": 1}, "upgrades": {"coin": 3, "magnet": 4, "handful": 5, "speed": 2}, "equips": ["hat_baker"], "collectors": {"hen": 1, "santa": 2}, "skins": {"santa": true},
		"counts": {"throws": "200", "bread": "180", "coins": "950", "whistles": "4", "rummages": "11"}, "liked": [], "ground": "0"})
	_check(GS.load_game(), "v5 저장을 불러온다")
	_check(GS.day == 1 and GS.best == 0 and GS.pigeons == 0 and GS.stage == 4, "첫날부터 새로 모으고, 지나온 광장의 모습은 그대로다")
	_check(GS.money == 5 * (500 + 419_192 + 17_460 + 12_000_000), "도우미를 키우고 없어진 강화와 장비를 사는 데 쓴 돈은 돌려준다. 돈의 크기가 다섯 배로 바뀌었다 (%d)" % GS.money)
	_check(GS.upgrades == {"upg_stat_coin_magnet": 4, "upg_bait_pieces": 5, "upg_bait_rate": 2}, "키우던 자석 · 한 움큼 · 빠른 손은 같은 능력으로 이어진다 %s" % GS.upgrades)
	_check(["cat", "rat", "chick"].all(GS.has_companion) and not ["hamster", "raccoon", "dog", "rabbit"].any(GS.has_companion), "키우던 도우미와 조건을 채운 동료가 와 있다 %s" % [GS.companions.keys()])
	_check(GS.tools.is_empty() and GS.equipped_tool_id == "tool_01_hand" and GS.baits.size() == 11 and GS.selected_bait == "feed_cheese", "그때 살 수 있던 먹이는 내 것이 된다 (%d가지, %s)" % [GS.baits.size(), GS.selected_bait])
	_check(noisy[0] == 0 and int(GS.to_save().version) == GS.SAVE_VERSION, "불러오면서 알림이 쏟아지지 않고, 다시 저장하면 새 형식")
	# v5.8: 키우던 동료 넷에 쓴 돈을 돌려준다
	_write_save({"version": 6, "pigeons": "3000", "money": "1000", "earned": "90000", "stage": 2, "stock": {"bread_white": 120}, "selected": "bread_white",
		"companions": {"rat": 1, "sparrow": 2, "dog": 3, "cat": 4}, "levels": {"rat": 3, "dog": 2, "cat": 1}, "upgrades": {"upg_bait_power": 3, "upg_whistle_fever": 99},
		"tools": ["tool_02_basket"], "equipped_tool_id": "tool_02_basket", "dispensers": {"auto_01_sprinkler": 2}, "skins": {}, "liked": [], "counts": {"throws": "90"}, "ground": "40"})
	_check(GS.load_game() and GS.money == 5 * (1000 + 4800 + 3000), "v5.8: 키우던 동료에 쓴 돈은 돌려준다 (%d)" % GS.money)
	_check(GS.upgrade_level("upg_bait_power") == 3 and GS.upgrade_level("upg_whistle_fever") == 8 and GS.selected_bait == "snack_shrimp", "강화는 그대로 (끝 단계까지만)")
	_check(["rat", "sparrow", "dog", "cat", "chick"].all(GS.has_companion) and GS.equipped_tool_id == "tool_02_basket" and GS.dispenser_level("auto_01_sprinkler") == 2 and noisy[0] == 0, "동료와 도구와 살포기")
	# v6.3: 손에 들던 궤도 호출기는 필살기 1단계가 되고, 손에는 그다음으로 좋은 도구를 든다
	_write_save({"version": 7, "pigeons": "700000000", "money": "1000", "earned": "9000000000", "stage": 8, "stock": {"bread_loaf": 900}, "selected": "bread_loaf",
		"companions": {"rat": 1, "hedgehog": 2}, "upgrades": {"upg_bait_power": 10}, "tools": ["tool_02_basket", "tool_06_bazooka", "tool_08_orbital"], "equipped_tool_id": "tool_08_orbital",
		"dispensers": {"auto_01_sprinkler": 10, "auto_03_feeder_booth": 2}, "skins": {}, "liked": [], "counts": {}, "ground": "0", "auto_reorder": true})
	_check(GS.load_game() and GS.ultimate == 1 and GS.equipped_tool_id == "tool_06_bazooka" and GS.tools.size() == 2 and GS.baits.size() == 18 and GS.selected_bait == "bread_loaf", "v6.3: 궤도 호출기는 필살기로 바뀐다 (%s, %s)" % [GS.equipped_tool_id, GS.tools])
	GS.start_day()
	_check(GS.machine_on("auto_01_sprinkler") and not GS.machine_on("auto_03_feeder_booth") and GS.begin_throw().used == 10, "첫날 아침부터 시궁쥐가 스프링클러를 켜 둔다")
	# v6.6 (한 마리에 ₩10이던 때)과 v6.9 (₩50): 앞의 것만 돈이 다섯 배가 되고, 없어진 에코백에 쓴 돈은 둘 다 돌려받는다
	for row: Array in [[8, 5], [9, 1]]:
		_write_save({"version": row[0], "pigeons": "250000", "money": "123456", "earned": "9000000", "stage": 4, "stock": {"bread_white": 30}, "selected": "bread_white", "companions": {},
			"upgrades": {"upg_bait_charge": 2, "upg_bait_bag_bonus": 3}, "tools": ["tool_02_basket"], "equipped_tool_id": "tool_02_basket", "dispensers": {"auto_01_sprinkler": 1}, "tanks": {}, "ultimate": 0,
			"mods": {"mod_throw_firework": 1} if row[0] == 9 else {}, "skins": {}, "liked": [], "counts": {"fed_auto_01_sprinkler": "30"}, "ground": "70"})
		var bag := roundi(1800.0 * (1.0 + 3.32 + 3.32 * 3.32))
		_check(GS.load_game() and GS.money == 123_456 * row[1] + bag and GS.money_earned == 9_000_000 * row[1] and not GS.upgrades.has("upg_bait_bag_bonus"), "v%d: 돈 ×%d, 에코백 값 ₩%d을 돌려받는다 (%d)" % [row[0], row[1], bag, GS.money])
		_check(GS.mod_in("throw") == ("mod_throw_firework" if row[0] == 9 else "") and GS.mod_ready("dispenser") and not GS.mod_ready("whistle") and not GS.has_companion("rat") and GS.hand_switched("auto_01_sprinkler") == 0, "v%d: 고른 스킬은 그대로, 시궁쥐는 새 조건으로 만난다" % row[0])
		var again: Dictionary = JSON.parse_string(JSON.stringify(GS.to_save()))
		var had: int = GS.money
		GS.from_save(again)
		_check(GS.money == had, "한 번 바꾼 돈을 또 늘리지 않는다")
	GS.companion_unlocked.disconnect(on_any)
	GS.tier_unlocked.disconnect(on_any)

func _test_title() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.SAVE_PATH))
	GS.reset_run()
	GS.save_enabled = true
	GS.title_active = true
	GS.has_saved_run = false
	var seen: Array = []
	GS.title_pickup_started.connect(func() -> void: seen.append("pickup"), CONNECT_ONE_SHOT)
	GS.title_dismissed.connect(func() -> void: seen.append("play"), CONNECT_ONE_SHOT)
	GS.start_day()
	_check(not GS.can_throw() and not GS.in_play() and not GS.day_on, "타이틀에서는 하루가 시작되지 않는다")
	GS.start_new_game_from_title()
	_check(GS.title_opening_sms and GS.title_transitioning, "새 게임은 문자 장면부터")
	await process_frame
	await process_frame
	_check(seen == ["pickup", "play"] and GS.in_play() and GS.has_saved_run, "광장에서 시작하고 저장된다")
	GS.start_day()
	GS.add_pigeons(77)
	GS.return_to_title()
	_check(GS.title_active and GS.pigeons == 0 and GS.best == 0 and not GS.day_on, "타이틀로")
	GS.continue_game_from_title()
	_check(not GS.title_opening_sms and GS.best == 77, "이어하기")
	await process_frame
	await process_frame
	_check(GS.in_play() and GS.day == 1 and not GS.day_on, "이어하기로 시작하면 광장을 열기 전이다")
	GS.save_enabled = false

func _test_settings() -> void:
	GS.set_setting("bgm_vol", 250)
	_check(GS.get_setting("bgm_vol") == 100, "설정 값은 범위 안")
	GS.set_setting("swarm_density", 0)
	_check(is_equal_approx(GS.get_swarm_density_scale(), .5), "비둘기 떼 밀도")
	GS.reset_run()
	_check(GS.get_setting("swarm_density") == 0, "새 게임에도 설정은 남는다")
	# 예전에 따로 고르던 전체 음량과 해상도는 지금 설정으로 옮겨진다
	var file := ConfigFile.new()
	for pair: Array in [["master_vol", 51], ["bgm_vol", 70], ["sfx_vol", 100], ["resolution", 2], ["window_mode", 1], ["look_speed", 30]]:
		file.set_value("settings", pair[0], pair[1])
	file.save(GS.SETTINGS_PATH)
	GS._load_settings()
	_check(GS.get_setting("bgm_vol") == 42 and GS.get_setting("sfx_vol") == 60 and GS.get_setting("window_size") == Vector2i(1920, 1080) and GS.get_setting("window_mode") == 1 and GS.get_setting("look_speed") == 30 \
		and not GS.settings.has("master_vol") and not GS.settings.has("resolution"), "예전 설정을 잇는다 %s" % GS.settings)
	# 끌어 놓은 창 크기는 저장되고, 터무니없는 값은 기본으로 돌아간다
	GS.settings_save_enabled = true
	GS.set_setting("window_size", Vector2i(1500, 844))
	GS._load_settings()
	_check(GS.get_setting("window_size") == Vector2i(1500, 844), "창 크기를 기억한다")
	GS.set_setting("window_size", Vector2i(5, 5))
	GS._load_settings()
	_check(GS.get_setting("window_size") == Vector2i(1280, 720), "너무 작은 창은 기본 크기로")
	GS.settings_save_enabled = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.SETTINGS_PATH))
