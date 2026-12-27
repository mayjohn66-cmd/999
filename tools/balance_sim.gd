extends SceneTree
## v5.8 진행 속도 확인: 실제 GameState 규칙으로 두 사람이 10억 마리까지 노는 시간을 잰다.
##   HOME=$(mktemp -d) godot --headless --path . -s res://tools/balance_sim.gd
## 목표: 부지런한 사람 45~65분, 느긋한 사람 70~110분, 첫 마일스톤 1분 안.

var GS: Node
var _clock := 0.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	GS = root.get_node("GameState")
	GS.set_process(false)
	GS.save_enabled = false
	GS.settings_save_enabled = false
	GS.throw_failsafe_sec = 1e9
	# 두 사람은 서로 상관이 없다. 뒤에 "-- busy", "-- calm"을 붙이면 따로 (동시에) 돌릴 수 있다.
	var only := OS.get_cmdline_user_args()
	var ok := true
	if only.is_empty() or "busy" in only:
		var busy := _play("부지런한 사람", 1.0, 11)
		ok = ok and busy.size() == 9 and busy[8] > 45.0 and busy[8] < 65.0 and busy[0] < 1.0
	if only.is_empty() or "calm" in only:
		var calm := _play("느긋한 사람", .45, 12)
		ok = ok and calm.size() == 9 and calm[8] > 70.0 and calm[8] < 110.0
	print("BALANCE_SIM_OK" if ok else "BALANCE_SIM_FAIL")
	quit(0 if ok else 1)

## hand = 던지는 부지런함. 동전은 줍는 동료가 없으면 열에 여덟만 줍는다.
func _play(who: String, hand: float, rng_seed: int) -> Array[float]:
	GS._rng.seed = rng_seed
	GS.reset_run()
	GS.title_active = false
	GS.paused = false
	var marks: Array[float] = []
	var visits: Array[String] = []
	var t := 0.0
	var next_throw := 2.0
	var next_shop := 4.0
	var next_call := 40.0
	var next_whistle := 15.0
	var next_search := 30.0
	var turns := {}
	var on_visit := func(id: String) -> void: visits.append("%s %.1f" % [IncData.get_companion(id).name, _clock / 60.0])
	GS.companion_unlocked.connect(on_visit)
	var bought: Array[String] = []
	var on_tool := func(id: String) -> void: bought.append("%s %.1f" % [IncData.get_tool(id).name, _clock / 60.0])
	GS.tool_changed.connect(on_tool)
	var placed: Array[String] = []
	var on_dispenser := func(id: String, level: int) -> void:
		if level in [1, int(IncData.get_dispenser(id).max)]:
			placed.append("%s%s %.1f" % [IncData.get_dispenser(id).name, " 끝 단계" if level > 1 else "", _clock / 60.0])
	GS.dispenser_grew.connect(on_dispenser)
	var on_fire := func(id: String, _pieces: int) -> void: _gather(GS.resolve_throw(GS.dispenser_throw(id)))
	GS.dispenser_fired.connect(on_fire)
	var done: Array[String] = []
	var on_upgrade := func(id: String, _level: int) -> void:
		if GS.upgrade_maxed(id):
			done.append("%s %.1f" % [IncData.get_upgrade(id).name, _clock / 60.0])
	GS.upgrade_changed.connect(on_upgrade)
	var last_mark := 0.0
	while GS.stage < 9 and t < 4.0 * 3600.0:
		t += .25
		_clock = t
		GS.advance(.25)
		if t >= next_throw:
			if GS.stock_total() > 0:
				_gather(GS.resolve_throw(GS.begin_throw()))
			else:
				GS.rummage()
			next_throw = t + (2.7 / GS.throw_speed() + _stroll()) / hand
		for id: String in ["rat", "hamster"]:
			if GS.worker_level(id) > 0:
				turns[id] = float(turns.get(id, 0.0)) + .25
				while turns[id] >= GS.worker_interval(id):
					turns[id] -= GS.worker_interval(id)
					_gather(GS.resolve_throw(GS.worker_throw(id)))
		if t >= next_whistle:
			next_whistle = t + 22.0 / hand
			GS.do_whistle()
		if t >= next_search:
			next_search = t + 40.0 / hand * GS.ability("rummage_cooldown_mult") / IncData.RUMMAGE_COOLDOWN
			GS.rummage()
		if t >= next_call:
			next_call = t + 60.0 / hand
			for c: int in GS.pet_stray(GS.next_stray()).coins:
				GS.collect(c)
		if t >= next_shop:
			next_shop = t + 4.0
			_shop(t)
		while marks.size() < GS.stage:
			marks.append(t / 60.0)
			print("  %s %-10s %5.1f분 (+%.1f)  비둘기 배율 ×%.0f  동전 배율 ×%.1f  번 돈 %s" % [who, IncData.fmt_num(IncData.MILESTONES[marks.size() - 1].at),
				t / 60.0, t / 60.0 - last_mark, GS.bird_mult() / GS.fever_mult(), GS.coin_mult(), IncData.fmt_won_short(GS.money_earned)])
			last_mark = t / 60.0
	GS.companion_unlocked.disconnect(on_visit)
	GS.tool_changed.disconnect(on_tool)
	GS.dispenser_grew.disconnect(on_dispenser)
	GS.dispenser_fired.disconnect(on_fire)
	GS.upgrade_changed.disconnect(on_upgrade)
	print("  동료 %d: " % visits.size(), ", ".join(visits))
	print("  손 도구 %d/%d: " % [bought.size() + 1, IncData.tools().size()], ", ".join(bought))
	print("  자동 살포기: ", ", ".join(placed), "  단계 ", GS.dispensers.values())
	print("  다 키운 스펙 %d/%d: " % [done.size(), IncData.upgrades().size()], ", ".join(done))
	print("  일하는 동료: ", GS.levels, "  남은 돈 ", IncData.fmt_won_short(GS.money))
	return marks

func _fetched() -> bool:
	return GS.has_companion("cat") or GS.has_companion("dog")

## 동전이 떨어진 곳까지 얼마나 손이 닿는지 (0 = 처음, 1 = 던진 자리에서 다 주움)
func _reach() -> float:
	return clampf((GS.pick_radius() - IncData.PICK_RADIUS) / 4.0, 0.0, 1.0)

## 던지고 나서 동전을 주우러 걷는 시간. 주워 오는 동료, 자석, 러닝화가 줄여 준다.
func _stroll() -> float:
	if _fetched():
		return .25
	return .25 + 1.05 * (1.0 - _reach()) * IncData.WALK / GS.ability("player_move_speed")

func _gather(result: Dictionary) -> void:
	var share: float = 1.0 if _fetched() else .8 + .2 * _reach()
	for c: int in result.coins:
		if GS._rng.randf() < share:
			GS.collect(c, not _fetched())

func _shop(_t: float) -> void:
	var best := IncData.START_BAIT
	for bait in IncData.BAITS:
		if GS.bait_open(bait.id) and int(bait.birds) > int(IncData.get_bait(best).birds) and GS.money >= GS.bait_price(bait.id):
			best = bait.id
	if GS.stock_total() < 6:
		GS.buy_bait(best)
	var keep := 0
	for bait in IncData.BAITS:
		if GS.bait_open(bait.id):
			keep = maxi(keep, mini(1500, GS.bait_price(bait.id)))
	if GS.stage < 3:
		keep = int(keep * .4)
	# [끌리는 정도로 고친 값, 종류, 무엇, 값]. 비둘기가 많이 늘수록 비싸도 먼저 모으고, 표 안 나게 느는 것은 뒤로 미룬다.
	var picks: Array = []
	var mine: float = GS.hand_power() * GS.throw_speed() / 2.7       # 1초에 손으로 부르는 비둘기 (먹이와 배율을 뺀 값)
	var all := mine + _others()
	for def in IncData.WORKERS:
		if GS.worker_level(def.id) > 0 and not GS.worker_maxed(def.id):
			var cost: int = GS.worker_price(def.id)
			var more: float = IncData.THROW_LEVEL * IncData.THROW_SHARE * GS.perk("auto_throw_pigeon_mult") / GS.worker_interval(def.id) if def.food != "" else INF
			picks.append([_worth(cost, minf(more / all, .1)), "worker", def.id, cost])
	for def in IncData.upgrades():
		if not GS.upgrade_maxed(def.id):
			picks.append([float(GS.upgrade_price(def.id)), "upgrade", def.id, GS.upgrade_price(def.id)])
	for def in IncData.tools():
		if not GS.has_tool(def.id):
			var step: float = def.birds * def.rate / (GS.tool().birds * GS.tool().rate) - 1.0
			picks.append([_worth(def.price, mine / all * step), "tool", def.id, def.price])
	for def in IncData.dispensers():
		if not GS.dispenser_maxed(def.id):
			var level: int = GS.dispenser_level(def.id)
			var now: float = 0.0 if level == 0 else GS.dispenser_throw(def.id).power
			var price: int = GS.dispenser_price(def.id)
			picks.append([_worth(price, (GS.dispenser_throw(def.id, level + 1).power - now) / def.every / all), "dispenser", def.id, price])
	picks.sort()
	# 폰을 한 번 열면 싼 것부터 세 가지까지 산다.
	for pick: Array in picks.slice(0, 3):
		if GS.money < pick[3] + keep:
			return
		match pick[1]:
			"worker": GS.grow_worker(pick[2])
			"upgrade": GS.buy_upgrade(pick[2])
			"tool": GS.buy_tool(pick[2])
			"dispenser": GS.buy_dispenser(pick[2])

## 쥐 · 햄스터 · 살포기가 1초에 부르는 비둘기 (먹이와 배율을 뺀 값)
func _others() -> float:
	var sum := 0.0
	for id: String in ["rat", "hamster"]:
		if GS.worker_level(id) > 0:
			var ctx: Dictionary = GS.worker_throw(id)
			sum += ctx.share * ctx.power / GS.worker_interval(id)
	for id: String in GS.dispensers:
		sum += GS.dispenser_throw(id).power / IncData.get_dispenser(id).every
	return sum

## 사고 싶은 마음으로 고친 값: 비둘기가 40% 넘게 늘면 네 배 비싸도 그것부터, 2%도 안 늘면 다섯 배 뒤로
func _worth(price: int, more: float) -> float:
	return price / clampf(more * 10.0, .2, 4.0)
