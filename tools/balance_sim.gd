extends SceneTree
## v6.6 진행 속도 확인: 실제 GameState 규칙으로 세 사람이 10억 마리까지 노는 시간을 잰다.
##   HOME=$(mktemp -d) godot --headless --path . -s res://tools/balance_sim.gd
## 목표(ADR v6.0): 보통 2~3시간. 부지런한 사람 105~135분, 느긋한 사람 150~210분, 아무리 빨라도 90분 위, 첫 마일스톤 1분 안.
## 던지는 빠르기는 실제 장면에서 잰 값이다: 맨손은 먹이 하나에 2.33초, 도구는 2.4초 ÷ 빠르기 (과자와 사료도 한 줌이 그만큼 걸린다).

const PEOPLE := {
	# hand 던지는 데 쓰는 시간, hold 꾹 눌러 모으는 정도, pick 떨어진 동전을 줍는 비율, search 몇 초마다 뒤지는지, shop 몇 초마다 폰을 볼 생각을 하는지,
	# phone 폰을 한 번 여는 데 드는 시간, walk 빵통까지 걸어가 채우는 시간, plan 몇 초 뒤에 살 수 있는 것까지 기다리는지, whistle 다시 불 수 있게 된 뒤 부르기까지, ult 필살기도 마찬가지
	"fast": {"name": "아주 빠른 사람", "hand": .97, "hold": 1.0, "pick": 1.0, "search": 30.0, "shop": 2.0, "phone": 2.0, "walk": 3.0, "plan": 420.0, "whistle": .0, "ult": .0, "least": 90.0, "most": 125.0},
	"busy": {"name": "부지런한 사람", "hand": .85, "hold": .8, "pick": .92, "search": 30.0, "shop": 5.0, "phone": 3.5, "walk": 5.0, "plan": 420.0, "whistle": 1.0, "ult": 3.0, "least": 105.0, "most": 135.0},
	"calm": {"name": "느긋한 사람", "hand": .65, "hold": .4, "pick": .82, "search": 45.0, "shop": 20.0, "phone": 6.0, "walk": 8.0, "plan": 90.0, "whistle": 6.0, "ult": 15.0, "least": 150.0, "most": 210.0},
}
const STEP := .25
const TRIP := 9.0                # 담당 동물이 빵을 챙겨 빵통에 붓기까지

var GS: Node
var _clock := 0.0
var _who := {}
var _tally := {}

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

func _add(what: String, n: float) -> void:
	_tally[what] = float(_tally.get(what, 0.0)) + n

func _settle(ctx: Dictionary, who: String) -> void:
	var result: Dictionary = GS.resolve_throw(ctx)
	_add(who, result.birds)
	_gather(result.coins)

func _play(rng_seed: int) -> Array[float]:
	GS._rng.seed = rng_seed
	GS.reset_run()
	GS.title_active = false
	GS.paused = false
	_tally = {}
	var marks: Array[float] = []
	var visits: Array[String] = []
	var bought: Array[String] = []
	var placed: Array[String] = []
	var done: Array[String] = []
	var at := func() -> String: return " %.1f" % (_clock / 60.0)
	var ties := [
		[GS.companion_unlocked, func(id: String) -> void: visits.append(IncData.get_companion(id).name + at.call())],
		[GS.tool_changed, func(id: String) -> void: bought.append(IncData.get_tool(id).name + at.call())],
		[GS.ultimate_grew, func(level: int) -> void: bought.append("필살기 Lv.%d" % level + at.call())],
		[GS.dispenser_grew, func(id: String, level: int) -> void:
			if level in [1, int(IncData.get_dispenser(id).max)]:
				placed.append(IncData.get_dispenser(id).name + (" 끝 단계" if level > 1 else "") + at.call())],
		[GS.dispenser_fired, func(_id: String, ctx: Dictionary) -> void:
			_add("살포기 빵", ctx.used)
			_settle(ctx, "살포기")],
		[GS.upgrade_changed, func(id: String, _level: int) -> void:
			if GS.upgrade_maxed(id):
				done.append(IncData.get_upgrade(id).name + at.call())],
	]
	for tie: Array in ties:
		tie[0].connect(tie[1])
	var next_throw := 2.0
	var next_shop := 4.0
	var next_search := 30.0
	var next_walk := 0.0
	var rested := 0.0
	var spun := 0.0                  # 송풍기를 꾹 누르고 있은 시간
	var turns := {}
	var trips := {}
	var last_mark := 0.0
	_clock = 0.0
	while GS.stage < 9 and _clock < 6.0 * 3600.0:
		_clock += STEP
		GS.advance(STEP)
		while _clock >= next_throw:
			if GS.stock_total() > 0:
				var n := _handful()
				var ctx: Dictionary = GS.begin_throw(n)
				_add("손 빵", ctx.used)
				_add("던진 횟수", 1)
				_settle(ctx, "손")
				next_throw += _seconds(n) * minf(1.0, ctx.share)
			else:
				GS.rummage()             # 먹이도 돈도 없으면 뒤져서 식빵 값을 마련한다
				_add("빈손", 1)
				next_throw += 4.0 / _who.hand
		rested = rested + STEP if GS.can_whistle() else 0.0
		if GS.can_whistle() and rested >= _who.whistle:
			GS.do_whistle()
		if GS.can_ultimate() and GS.ultimate > 0:
			spun += STEP
			if spun >= _who.ult and GS.stock_total() >= mini(100, GS.bag_size() / 3):
				spun = 0.0
				_settle(GS.begin_ultimate(), "필살기")
				_add("필살기 횟수", 1)
				next_throw += .9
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
		for def in IncData.dispensers():
			if GS.dispenser_level(def.id) < 1:
				continue
			if GS.has_companion(def.helper):
				if trips.has(def.id):
					if _clock >= trips[def.id]:
						GS.deliver_errand(def.id)
						trips.erase(def.id)
				elif GS.errand_ready(def.id) and GS.pack_errand(def.id) > 0:
					trips[def.id] = _clock + TRIP
			elif GS.tank_of(def.id) == 0 and GS.stock_total() > 0 and _clock >= next_walk:
				GS.fill_tank(def.id)
				_add("손으로 채움", 1)
				next_walk = _clock + 20.0
				next_throw += _who.walk
			if GS.tank_of(def.id) == 0:
				_add(def.name + " 빈 시간", STEP)
		if _clock >= next_shop:
			next_shop = _clock + _who.shop
			var spent: int = GS.money
			_buy_food()
			_add("먹이 값", spent - GS.money)
			_add("먹이 산 횟수", int(spent != GS.money))
			for i in 4:
				if not _shop():
					break
			if spent != GS.money:        # 폰을 보는 동안은 던지지 못한다
				next_throw = maxf(next_throw, _clock) + _who.phone
				_add("폰", 1)
		while marks.size() < GS.stage:
			marks.append(_clock / 60.0)
			print("  %s %-10s %5.1f분 (+%.1f)  %s 하나에 %s, 1초에 %s  번 돈 %s  가방 %d/%d  폰 %d번(먹이 %d번)" % [_who.name, IncData.fmt_num(IncData.MILESTONES[marks.size() - 1].at),
				_clock / 60.0, _clock / 60.0 - last_mark, GS.best_bait().name, IncData.fmt_birds(GS.birds_for(GS.best_bait(), 1.0, GS.hand_power())), IncData.fmt_birds(_rate()[0]),
				IncData.fmt_won_short(GS.money_earned), GS.stock_total(), GS.bag_size(), _tally.get("폰", 0), _tally.get("먹이 산 횟수", 0)])
			last_mark = _clock / 60.0
	for tie: Array in ties:
		tie[0].disconnect(tie[1])
	print("  동료 %d: " % visits.size(), ", ".join(visits))
	print("  손 도구: ", ", ".join(bought))
	print("  자동 살포기: ", ", ".join(placed), "  단계 ", GS.dispensers.values())
	print("  다 키운 스펙 %d/%d: " % [done.size(), IncData.upgrades().size()], ", ".join(done))
	print("  비둘기 손 %d%% 살포기 %d%% 필살기 %d%%  남은 돈 %s" % [roundi(100.0 * _tally.get("손", 0) / GS.pigeons), roundi(100.0 * _tally.get("살포기", 0) / GS.pigeons),
		roundi(100.0 * _tally.get("필살기", 0) / GS.pigeons), IncData.fmt_won_short(GS.money)])
	var rest: Array[String] = []
	for what: String in _tally:
		if what not in ["손", "살포기", "필살기"]:
			rest.append("%s %s" % [what, IncData.fmt_num(_tally[what])])
	print("  ", ", ".join(rest))
	return marks

## 한 번에 몇 개를 던지는지: 꾹 눌러 모으는 정도만큼
func _handful() -> int:
	var least: int = GS.throw_least()
	return least + roundi((GS.throw_most() - least) * (.9 if GS.streams() else _who.hold))

## 그렇게 던지는 데 걸리는 시간. 톡 누른 것과 가르는 시간(CHARGE_AFTER)은 앞서 던진 손이 돌아오는 동안 지나간다.
func _seconds(n: int) -> float:
	var extra: float = 0.0 if GS.streams() else IncData.CHARGE_PART * (n - GS.throw_least()) / GS.throw_least()
	return GS.throw_seconds() * (1.0 + extra) / _who.hand

## 주우러 가지 않은 동전은 남는다. 자석과 고양이 · 황구가 그만큼 채워 준다.
func _picked() -> float:
	return minf(1.0, _who.pick + .2 * (GS.pick_radius() - IncData.PICK_RADIUS) / 6.0 + (.05 if GS.has_companion("cat") else 0.0) + (.05 if GS.has_companion("dog") else 0.0))

func _gather(coins: Array) -> void:
	var share := _picked()
	for c: int in coins:
		if GS._rng.randf() < share:
			GS.collect(c)

## 가방이 1/5 아래로 줄거나 두 번 던질 만큼도 없으면 지금 살 수 있는 가장 좋은 먹이로 가득 채운다.
func _buy_food() -> void:
	if GS.stock_total() >= maxi(2 * _handful(), GS.bag_size() / 5):
		return
	var pick: Dictionary = GS.best_bait()
	if GS.buy_bait(pick.id, GS.bag_room()) > 0:
		GS.select_bait(pick.id)

## 1초에 느는 비둘기와 동전의 기댓값
func _rate() -> Array[float]:
	var bait: Dictionary = GS.best_bait()
	var n := _handful()
	var breads := n / _seconds(n)
	var machines := 0.0
	var power := 0.0
	for id: String in GS.dispensers:
		var def := IncData.get_dispenser(id)
		machines += def.breads / GS.dispenser_every(id)
		power += def.birds * def.breads / GS.dispenser_every(id)
	if not GS.helps("auto_reorder_bait"):      # 가방이 작으면 폰을 자주 열어야 한다
		var lasts: float = GS.bag_size() * .8 / (breads + machines)
		breads *= lasts / (lasts + _who.phone)
	power += breads * GS.hand_power()
	if GS.ultimate > 0:
		var turn: float = GS.ultimate_cooldown() + _who.ult
		power = (power + 100.0 * GS.ultimate_power() * IncData.RUSH / turn) * (1.0 + (IncData.RUSH - 1.0) * IncData.RUSH_SECONDS / turn)
	var on: float = minf(1.0, GS.ability("whistle_fever_duration") / maxf(GS.ability("whistle_cooldown_mult") + _who.whistle, GS.ability("whistle_fever_duration")))
	var birds: float = power * GS.bait_birds(bait)
	var won: float = birds * IncData.WON_PER_BIRD * (1.0 + on * (GS.ability("whistle_coin_mult") - 1.0)) * _picked()
	won += GS.find_unit() * 3.0 / _who.search - (breads + machines) * bait.won
	return [birds * (1.0 + on * (GS.ability("whistle_fever_mult") - 1.0)), won]

## 사고 싶은 것 하나를 산다. 비둘기와 동전이 느는 만큼을 값으로 나눠 가장 좋은 것을 고르고, 곧 살 수 있으면 기다린다.
func _shop() -> bool:
	var now := _rate()
	var keep: int = mini(GS.bag_size(), 40 * _handful()) / 4 * GS.bait_won(GS.best_bait().id)
	var best := []
	for def in IncData.upgrades():
		if not GS.upgrade_maxed(def.id):
			var level: int = GS.upgrade_level(def.id)
			GS.upgrades[def.id] = level + 1
			_weigh(best, now, GS.buy_upgrade.bind(def.id), 0, .03 if def.stat in ["player_move_speed", "rummage_cooldown_mult", "whistle_radius", "bait_bag_capacity_mult"] else .004)
			GS.upgrades[def.id] = level
			best[-1][1] = GS.upgrade_price(def.id)
	var tool_at: int = GS.tool().tier
	if tool_at < IncData.tools().size():
		var held: String = GS.equipped_tool_id
		GS.equipped_tool_id = IncData.tools()[tool_at].id
		_weigh(best, now, GS.buy_tool.bind(IncData.tools()[tool_at].id), IncData.tools()[tool_at].price, .004)
		GS.equipped_tool_id = held
	if not GS.ultimate_maxed():
		var price: int = GS.ultimate_price()
		GS.ultimate += 1
		_weigh(best, now, GS.buy_ultimate, price, .004)
		GS.ultimate -= 1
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
	var dream: float = GS.money - keep + maxf(0.0, now[1]) * _who.plan * 3.0      # 필살기는 더 오래 모은다
	best = best.filter(func(row: Array) -> bool: return row[1] <= (dream if row[2].get_method() == &"buy_ultimate" else reach))
	if best.is_empty():
		return false
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] / a[1] > b[0] / b[1])
	return GS.money >= best[0][1] + keep and best[0][2].call()

func _weigh(out: Array, now: Array[float], buy: Callable, price: int, least: float) -> void:
	var then := _rate()
	out.append([maxf(least, then[0] / now[0] - 1.0 + .6 * (then[1] / maxf(1.0, now[1]) - 1.0)), price, buy])
