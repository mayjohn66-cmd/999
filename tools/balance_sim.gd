extends SceneTree
## v6.2 진행 속도 확인: 실제 GameState 규칙으로 세 사람이 10억 마리까지 노는 시간을 잰다.
##   HOME=$(mktemp -d) godot --headless --path . -s res://tools/balance_sim.gd
## 목표(ADR v6.0): 보통 2~3시간. 부지런한 사람 105~135분, 느긋한 사람 150~210분, 아무리 빨라도 90분 위, 첫 마일스톤 1분 안.
## 던지는 빠르기는 실제 장면에서 잰 값이다: 단추를 누르고 있으면 맨손은 먹이 하나에 2.33초, 도구는 2.4초 ÷ 빠르기 (과자와 사료도 한 줌이 그만큼 걸린다).

const PEOPLE := {
	# hand 던지는 데 쓰는 시간, pick 떨어진 동전을 줍는 비율, search 몇 초마다 뒤지는지, shop 몇 초마다 폰을 여는지,
	# plan 몇 초 뒤에 살 수 있는 것까지 기다리는지, whistle 다시 불 수 있게 된 뒤 부르기까지
	"fast": {"name": "아주 빠른 사람", "hand": .97, "pick": 1.0, "search": 30.0, "shop": 2.0, "plan": 420.0, "whistle": .0, "least": 90.0, "most": 125.0},
	"busy": {"name": "부지런한 사람", "hand": .80, "pick": .92, "search": 30.0, "shop": 5.0, "plan": 420.0, "whistle": 1.0, "least": 105.0, "most": 135.0},
	"calm": {"name": "느긋한 사람", "hand": .60, "pick": .82, "search": 45.0, "shop": 20.0, "plan": 0.0, "whistle": 6.0, "least": 150.0, "most": 210.0},
}
const BEAT := 2.4
const STEP := .25

var GS: Node
var _clock := 0.0
var _who := {}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	GS = root.get_node("GameState")
	GS.set_process(false)
	GS.save_enabled = false
	GS.settings_save_enabled = false
	GS.throw_failsafe_sec = 1e9
	# 세 사람은 서로 상관이 없다. 뒤에 "-- busy", "-- calm", "-- fast"를 붙이면 따로 (동시에) 돌릴 수 있다.
	var only := OS.get_cmdline_user_args()
	var ok := true
	for id: String in PEOPLE:
		if only.is_empty() or id in only:
			_who = PEOPLE[id]
			var marks := _play(11)
			ok = ok and marks.size() == 9 and marks[8] > _who.least and marks[8] < _who.most and marks[0] < 1.0
	print("BALANCE_SIM_OK" if ok else "BALANCE_SIM_FAIL")
	quit(0 if ok else 1)

func _play(rng_seed: int) -> Array[float]:
	GS._rng.seed = rng_seed
	GS.reset_run()
	GS.title_active = false
	GS.paused = false
	var marks: Array[float] = []
	var visits: Array[String] = []
	var bought: Array[String] = []
	var placed: Array[String] = []
	var done: Array[String] = []
	var birds := {"손": 0, "살포기": 0}
	var ties := [
		[GS.companion_unlocked, func(id: String) -> void: visits.append("%s %.1f" % [IncData.get_companion(id).name, _clock / 60.0])],
		[GS.tool_changed, func(id: String) -> void: bought.append("%s %.1f" % [IncData.get_tool(id).name, _clock / 60.0])],
		[GS.dispenser_grew, func(id: String, level: int) -> void:
			if level in [1, int(IncData.get_dispenser(id).max)]:
				placed.append("%s%s %.1f" % [IncData.get_dispenser(id).name, " 끝 단계" if level > 1 else "", _clock / 60.0])],
		[GS.dispenser_fired, func(id: String, _pieces: int) -> void:
			var result: Dictionary = GS.resolve_throw(GS.dispenser_throw(id))
			birds["살포기"] += result.birds
			_gather(result.coins)],
		[GS.upgrade_changed, func(id: String, _level: int) -> void:
			if GS.upgrade_maxed(id):
				done.append("%s %.1f" % [IncData.get_upgrade(id).name, _clock / 60.0])],
	]
	for tie: Array in ties:
		tie[0].connect(tie[1])
	var next_throw := 2.0
	var next_shop := 4.0
	var next_search := 30.0
	var rested := 0.0
	var food := 0
	var turns := {}
	var last_mark := 0.0
	_clock = 0.0
	while GS.stage < 9 and _clock < 5.0 * 3600.0:
		_clock += STEP
		GS.advance(STEP)
		while _clock >= next_throw:
			if GS.stock_total() > 0:
				var ctx: Dictionary = GS.begin_throw()
				var result: Dictionary = GS.resolve_throw(ctx)
				birds["손"] += result.birds
				_gather(result.coins)
				next_throw += BEAT * ctx.share / GS.throw_speed() / _who.hand
			else:
				GS.rummage()             # 먹이도 돈도 없으면 뒤져서 식빵 값을 마련한다
				next_throw += 4.0 / _who.hand
		rested = rested + STEP if GS.can_whistle() else 0.0
		if GS.can_whistle() and rested >= _who.whistle:
			GS.do_whistle()
		if _clock >= next_search:
			next_search = _clock + _who.search
			GS.rummage()
		for def in IncData.companions():
			if def.value > 5.0 and GS.has_companion(def.id):
				turns[def.id] = float(turns.get(def.id, 0.0)) + STEP
				if turns[def.id] >= GS.helper_interval(def.id):
					turns[def.id] = 0.0
					if IncData.SEARCHES.has(def.kind):
						GS.helper_find()
					else:
						_gather(GS.helper_gift(def.id).get("coins", []))
			elif IncData.REFILLS.has(def.kind) and GS.has_companion(def.id) and GS.tank_low(IncData.REFILLS[def.kind]):
				GS.fill_tank(IncData.REFILLS[def.kind])
		if _clock >= next_shop:
			next_shop = _clock + _who.shop
			var before: int = GS.money
			_buy_food()
			food += before - GS.money
			for i in 4:
				if not _shop():
					break
		while marks.size() < GS.stage:
			marks.append(_clock / 60.0)
			print("  %s %-10s %5.1f분 (+%.1f)  한 번에 %s, 1초에 %s  번 돈 %s  가방 %d/%d" % [_who.name, IncData.fmt_num(IncData.MILESTONES[marks.size() - 1].at),
				_clock / 60.0, _clock / 60.0 - last_mark, IncData.fmt_birds(GS.birds_for(GS.best_bait(), 1.0, GS.hand_power())), IncData.fmt_birds(_rate()[0]),
				IncData.fmt_won_short(GS.money_earned), GS.stock_total(), GS.bag_size()])
			last_mark = _clock / 60.0
	for tie: Array in ties:
		tie[0].disconnect(tie[1])
	print("  동료 %d: " % visits.size(), ", ".join(visits))
	print("  손 도구 %d/%d: " % [bought.size() + 1, IncData.tools().size()], ", ".join(bought))
	print("  자동 살포기: ", ", ".join(placed), "  단계 ", GS.dispensers.values())
	print("  다 키운 스펙 %d/%d: " % [done.size(), IncData.upgrades().size()], ", ".join(done))
	print("  비둘기 손 %d%% 살포기 %d%%  먹이에 쓴 돈 %s  남은 돈 %s" % [roundi(100.0 * birds["손"] / GS.pigeons), roundi(100.0 * birds["살포기"] / GS.pigeons),
		IncData.fmt_won_short(food), IncData.fmt_won_short(GS.money)])
	return marks

## 주우러 가지 않은 동전은 남는다. 자석과 고양이 · 황구가 그만큼 채워 준다.
func _picked() -> float:
	return minf(1.0, _who.pick + .2 * (GS.pick_radius() - IncData.PICK_RADIUS) / 6.0 + (.05 if GS.has_companion("cat") else 0.0) + (.05 if GS.has_companion("dog") else 0.0))

func _gather(coins: Array) -> void:
	var share := _picked()
	for c: int in coins:
		if GS._rng.randf() < share:
			GS.collect(c)

## 가방에 여섯 번 던질 만큼도 없으면 지금 살 수 있는 가장 좋은 먹이로 채운다. 다음에 살 것을 위해 돈의 절반까지만 쓴다.
func _buy_food() -> void:
	if GS.stock_total() >= maxi(6, GS.bag_size() / 4):
		return
	var pick := IncData.START_BAIT
	for bait in IncData.BAITS:
		if GS.bait_open(bait.id) and bait.birds > IncData.get_bait(pick).birds and GS.money >= bait.price:
			pick = bait.id
	var most: int = mini(GS.bundles_most(pick), 60 / GS.bait_clicks(pick) * 2)
	if GS.stock_total() > 6:
		most = mini(most, GS.money / 2 / GS.bait_price(pick))
	if most > 0:
		GS.buy_bait(pick, most)
		GS.select_bait(pick)

## 1초에 느는 비둘기와 동전의 기댓값
func _rate() -> Array[float]:
	var bait: Dictionary = GS.best_bait()
	var throws: float = _who.hand * GS.throw_speed() / BEAT
	var power: float = throws * GS.hand_power()
	for id: String in GS.dispensers:
		power += IncData.DISPENSER_SHARE * GS.dispenser_throw(id).power / IncData.get_dispenser(id).every
	var on: float = minf(1.0, GS.ability("whistle_fever_duration") / (GS.ability("whistle_cooldown_mult") + _who.whistle))
	var birds: float = power * GS.bait_birds(bait)
	var won: float = birds * IncData.WON_PER_BIRD * (1.0 + on * (GS.ability("whistle_coin_mult") - 1.0)) * _picked()
	won += GS.find_unit() * 3.0 / _who.search - throws * bait.price / bait.clicks
	return [birds * (1.0 + on * (GS.ability("whistle_fever_mult") - 1.0)), won]

## 사고 싶은 것 하나를 산다. 비둘기와 동전이 느는 만큼을 값으로 나눠 가장 좋은 것을 고르고, 곧 살 수 있으면 기다린다.
func _shop() -> bool:
	var now := _rate()
	var keep: int = 2 * GS.bait_price(GS.best_bait().id)
	var best := []
	for def in IncData.upgrades():
		if not GS.upgrade_maxed(def.id):
			var level: int = GS.upgrade_level(def.id)
			GS.upgrades[def.id] = level + 1
			_weigh(best, now, GS.buy_upgrade.bind(def.id), 0, .03 if def.stat in ["player_move_speed", "rummage_cooldown_mult", "whistle_radius", "bait_bag_capacity_mult"] else .004)
			GS.upgrades[def.id] = level
			best[-1][1] = GS.upgrade_price(def.id)
	var tool_at: int = GS.tool().tier
	if tool_at < 8:
		var held: String = GS.equipped_tool_id
		GS.equipped_tool_id = IncData.tools()[tool_at].id
		_weigh(best, now, GS.buy_tool.bind(IncData.tools()[tool_at].id), IncData.tools()[tool_at].price, .004)
		GS.equipped_tool_id = held
	for def in IncData.dispensers():
		if not GS.dispenser_maxed(def.id):
			var level: int = GS.dispenser_level(def.id)
			var price: int = GS.dispenser_price(def.id)
			GS.dispensers[def.id] = level + 1
			_weigh(best, now, GS.buy_dispenser.bind(def.id), price, .004)
			if level > 0:
				GS.dispensers[def.id] = level
			else:
				GS.dispensers.erase(def.id)
	# 부지런한 사람은 plan초 안에 살 수 있는 것 가운데 가장 값어치 있는 것을 기다리고, 느긋한 사람은 지금 살 수 있는 것만 본다.
	var reach: float = GS.money - keep + maxf(0.0, now[1]) * _who.plan
	best = best.filter(func(row: Array) -> bool: return row[1] <= reach)
	if best.is_empty():
		return false
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] / a[1] > b[0] / b[1])
	return GS.money >= best[0][1] + keep and best[0][2].call()

func _weigh(out: Array, now: Array[float], buy: Callable, price: int, least: float) -> void:
	var then := _rate()
	out.append([maxf(least, then[0] / now[0] - 1.0 + .6 * (then[1] / maxf(1.0, now[1]) - 1.0)), price, buy])
