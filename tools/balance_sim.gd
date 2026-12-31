extends SceneTree
## v6.9 진행 속도 확인: 실제 GameState 규칙으로 세 사람이 10억 마리까지 노는 시간을 잰다.
## 이웃이 권하는 스킬 개조에 따라 시간이 다르므로, 81가지를 고르게 대표하는 아홉 판을 하고 평균을 본다 (GAMES).
##   HOME=$(mktemp -d) godot --headless --path . -s res://tools/balance_sim.gd
##   … -- busy                     한 사람만
##   … -- busy games=0000,0001     이 판들만 (숫자는 GAMES와 같다)
##   … -- busy mods=3              아무거나 고르는 한 판 (숫자마다 다른 판)
##   … -- busy mods=mod_a,mod_b    이것만 고르는 한 판 (mods=none이면 하나도 고르지 않는다)
## 목표(ADR v6.0): 보통 2~3시간. 평균이 부지런한 사람 105~135분, 느긋한 사람 150~210분, 아주 빠른 사람 90분 위.
## 무엇을 고르든 그 끝에서 1/4 넘게 벗어나지 않는다.
## 첫 마일스톤(50마리)은 빵 하나에 한 마리에서 시작하므로 3분 안 (v6.7).
## 던지는 빠르기는 실제 장면에서 잰 값이다: 맨손은 먹이 하나에 2.33초, 도구는 2.4초 ÷ 빠르기 (과자와 사료도 한 줌이 그만큼 걸린다).

const PEOPLE := {
	# hand 던지는 데 쓰는 시간, hold 꾹 눌러 모으는 정도, full 끝까지 모아야 하는 개조를 골랐을 때 끝까지 모으는 비율, late 다 모은 것을 보고 손을 떼기까지, pick 떨어진 동전을 줍는 비율, search 몇 초마다 뒤지는지, shop 몇 초마다 폰을 볼 생각을 하는지,
	# phone 폰을 한 번 여는 데 드는 시간, walk 빵통까지 걸어가 채우는 시간, plan 몇 초 뒤에 살 수 있는 것까지 기다리는지, whistle 다시 불 수 있게 된 뒤 부르기까지, ult 필살기도 마찬가지
	"fast": {"name": "아주 빠른 사람", "hand": .97, "hold": 1.0, "full": 1.0, "late": .1, "pick": 1.0, "search": 30.0, "shop": 2.0, "phone": 2.0, "walk": 3.0, "plan": 420.0, "whistle": .0, "ult": .0, "least": 90.0, "most": 125.0},
	"busy": {"name": "부지런한 사람", "hand": .85, "hold": .8, "full": .9, "late": .2, "pick": .92, "search": 30.0, "shop": 5.0, "phone": 3.5, "walk": 5.0, "plan": 420.0, "whistle": 1.0, "ult": 3.0, "least": 105.0, "most": 135.0},
	"calm": {"name": "느긋한 사람", "hand": .65, "hold": .4, "full": .7, "late": .35, "pick": .82, "search": 45.0, "shop": 20.0, "phone": 6.0, "walk": 8.0, "plan": 90.0, "whistle": 6.0, "ult": 15.0, "least": 150.0, "most": 210.0},
}
## 한 판에 숫자 넷: 던지기 · 휘파람 · 살포기 · 필살기에서 몇 번째 스킬을 고르는지.
## 서로 다른 묶음의 어떤 두 스킬을 집어도 꼭 한 판에서 만난다. 그래서 짝의 궁합이 한쪽으로 쏠리지 않는다 (81판을 다 한 평균과 1% 안).
const GAMES := "0000,0111,0222,1012,1120,1201,2021,2102,2210"
const STEP := .25
const TRIP := 9.0                # 담당 동물이 빵을 챙겨 빵통에 붓기까지

var GS: Node
var _clock := 0.0
var _who := {}
var _tally := {}
var _mods := ""                  # 스킬 개조를 고르는 방법. 비면 GAMES
var _groups: Array[String] = []  # 스킬 개조의 네 묶음
var _rest := 0.0                 # 다음 이웃은 이때부터 찾아온다
var _luck := RandomNumberGenerator.new()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	GS = root.get_node("GameState")
	GS.set_process(false)
	GS.save_enabled = false
	GS.settings_save_enabled = false
	GS.throw_failsafe_sec = 1e9
	# 세 사람은 서로 상관이 없다. 뒤에 "-- busy", "-- calm", "-- fast"를 붙이면 따로 (동시에) 돌릴 수 있다.
	_groups = IncData.mod_groups()
	var only: Array[String] = []
	var games := GAMES
	for word in OS.get_cmdline_user_args():
		if word.begins_with("mods="):
			_mods = word.trim_prefix("mods=")
		elif word.begins_with("games="):
			games = word.trim_prefix("games=")
		else:
			only.append(word)
	var ok := true
	for id: String in PEOPLE:
		if only.is_empty() or id in only:
			_who = PEOPLE[id]
			var how := _mods
			var ends: Array[float] = []
			for game in (games.split(",") if how == "" else PackedStringArray([""])):
				if how == "":
					_mods = ",".join(range(4).map(func(i: int) -> String: return IncData.mods_in(_groups[i])[int(game[i])].id))
				var marks := _play(11)
				ok = ok and marks.size() == 9 and marks[0] < 3.0
				ends.append(marks[-1] if marks.size() == 9 else INF)
			_mods = how
			var mean: float = ends.reduce(func(sum: float, end: float) -> float: return sum + end) / ends.size()
			ok = ok and mean > _who.least and mean < _who.most and ends.min() > _who.least * .75 and ends.max() < _who.most * 1.25
			print("%s: 평균 %.1f분 (%s)" % [_who.name, mean, ", ".join(ends.map(func(end: float) -> String: return "%.1f" % end))])
	print("BALANCE_SIM_OK" if ok else "BALANCE_SIM_FAIL")
	quit(0 if ok else 1)

func _add(what: String, n: float) -> void:
	_tally[what] = float(_tally.get(what, 0.0)) + n

func _settle(ctx: Dictionary, who: String) -> void:
	var result: Dictionary = GS.resolve_throw(ctx)
	_add(who, result.birds)
	_gather(result.coins)

## 스킬을 배우거나 써 보면 이웃이 찾아온다. 셋 가운데 하나를 고른다 (고르는 동안 게임은 멈춰 있다).
func _meet(at: Callable, picks: Array[String]) -> void:
	if _mods == "none" or _clock < _rest:
		return
	for group in _groups:
		if not GS.mod_ready(group):
			continue
		var three := IncData.mods_in(group)
		var pick: Dictionary = three[_luck.randi() % three.size()] if _mods.is_valid_int() else {}
		for def in three:
			if def.id in _mods.split(","):
				pick = def
		if not pick.is_empty() and GS.pick_mod(pick.id):
			picks.append(pick.name + at.call())
			_rest = _clock + 20.0
			return

func _play(rng_seed: int) -> Array[float]:
	GS._rng.seed = rng_seed + (_mods.to_int() if _mods.is_valid_int() else 1) - 1
	_luck.seed = GS._rng.seed * 7919
	GS.reset_run()
	GS.title_active = false
	GS.paused = false
	_tally = {}
	var marks: Array[float] = []
	var visits: Array[String] = []
	var bought: Array[String] = []
	var placed: Array[String] = []
	var done: Array[String] = []
	var picks: Array[String] = []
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
		[GS.whistle_snapped, func(birds: int, coins: Array[int]) -> void:
			_add("휘파람", birds)
			_gather(coins)],
		[GS.coin_rained, func(value: int) -> void:
			_add("금화 비", value)
			_gather([value])],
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
	var helpers := IncData.companions().filter(func(def: Dictionary) -> bool: return def.value > 5.0)
	var turns := {}
	var trips := {}
	var last_mark := 0.0
	_clock = 0.0
	_rest = 0.0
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
				var strike: Dictionary = GS.begin_ultimate()
				for ctx: Dictionary in [strike] + strike.more:
					_settle(ctx, "필살기")
				_add("필살기 횟수", 1)
				next_throw += .9
		if _clock >= next_search:
			next_search = _clock + _who.search
			GS.rummage()
		for def: Dictionary in helpers:
			if GS.has_companion(def.id):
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
		_meet(at, picks)
	for tie: Array in ties:
		tie[0].disconnect(tie[1])
	print("  동료 %d: " % visits.size(), ", ".join(visits))
	print("  손 도구: ", ", ".join(bought))
	print("  자동 살포기: ", ", ".join(placed), "  단계 ", GS.dispensers.values())
	print("  스킬 개조: ", ", ".join(picks))
	print("  다 키운 스펙 %d/%d: " % [done.size(), IncData.upgrades().size()], ", ".join(done))
	var parts: Array[String] = []
	for what: String in ["손", "살포기", "필살기", "휘파람"]:
		parts.append("%s %d%%" % [what, roundi(100.0 * _tally.get(what, 0) / GS.pigeons)])
	print("  비둘기 %s  번 돈 %s 남은 돈 %s" % [" ".join(parts), IncData.fmt_won_short(GS.money_earned), IncData.fmt_won_short(GS.money)])
	var rest: Array[String] = []
	for what: String in _tally:
		if what not in ["손", "살포기", "필살기", "휘파람"]:
			rest.append("%s %s" % [what, IncData.fmt_num(_tally[what])])
	print("  ", ", ".join(rest))
	return marks

## 한 번에 몇 개를 던지는지: 꾹 눌러 모으는 정도만큼. 끝까지 모아야 하는 개조를 골랐으면 끝까지 모으거나 톡 던진다.
func _handful() -> int:
	var least: int = GS.throw_least()
	if GS.finisher() != "" and GS.throw_most() > least:
		return GS.throw_most() if _luck.randf() < _who.full else least
	return least + roundi((GS.throw_most() - least) * (.9 if GS.streams() else _who.hold))

## 그렇게 던지는 데 걸리는 시간. 톡 누른 것과 가르는 시간(CHARGE_AFTER)은 앞서 던진 손이 돌아오는 동안 지나간다.
## 모을 줄 모르거나 기관총 손목이면 누르고만 있으면 되므로 쉬는 틈이 반으로 준다.
func _seconds(n: int) -> float:
	var least: int = GS.throw_least()
	if GS.streams() or GS.throw_most() == least:
		return GS.throw_seconds() / (.5 + .5 * _who.hand)
	var extra: float = IncData.CHARGE_PART * (n - least) / least * (IncData.FIREWORK_CHARGE if GS.has_mod("mod_throw_firework") else 1.0)
	return GS.throw_seconds(n <= least) * (1.0 + extra) / _who.hand + (_who.late if n > least else 0.0)

## 손으로 1초에 던지는 먹이의 수와, 먹이 하나의 힘이 스킬 개조 덕분에 몇 배가 되는지
func _hands() -> Array[float]:
	var least: int = GS.throw_least()
	var most: int = GS.throw_most()
	if GS.finisher() == "" or most <= least:
		var n := _handful()
		return [n / _seconds(n), 1.0]
	var breads: float = most * _who.full + least * (1.0 - _who.full)
	var strong: float = most * _who.full * GS._finish_birds(GS.finisher()) + least * (1.0 - _who.full)
	return [breads / (_seconds(most) * _who.full + _seconds(least) * (1.0 - _who.full)), strong / breads]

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
	if GS.stock_total() >= maxi(2 * GS.throw_most(), GS.bag_size() / 5):
		return
	var pick: Dictionary = GS.best_bait()
	if GS.buy_bait(pick.id, GS.bag_room()) > 0:
		GS.select_bait(pick.id)

## 1초에 느는 비둘기와 동전의 기댓값
func _rate() -> Array[float]:
	var bait: Dictionary = GS.best_bait()
	var hands := _hands()
	var breads := hands[0]
	var machines := 0.0
	var power := 0.0
	for id: String in GS.dispensers:
		var eats: float = GS.dispenser_breads(id) / GS.dispenser_every(id)
		machines += eats
		power += GS.dispenser_power(id) * eats
	if not GS.helps("auto_reorder_bait"):      # 가방이 작으면 폰을 자주 열어야 한다
		var lasts: float = GS.bag_size() * .8 / (breads + machines)
		breads *= lasts / (lasts + _who.phone)
	power += breads * GS.hand_power() * hands[1]
	if GS.ultimate > 0:
		var turn: float = GS.ultimate_cooldown() + _who.ult
		var lift: float = 1.0 + (IncData.RUSH - 1.0) * IncData.RUSH_SECONDS / turn
		if GS.has_mod("mod_orbital_aura"):
			lift *= 1.0 + (IncData.AURA - 1.0) * minf(1.0, IncData.AURA_SECONDS / turn)
		power = (power + 100.0 * GS.ultimate_power() * IncData.RUSH / turn) * lift
	var birds: float = power * GS.bait_birds(bait)
	var again: float = GS.ability("whistle_cooldown_mult") + _who.whistle
	var on: float = minf(1.0, GS.ability("whistle_fever_duration") / maxf(again, GS.ability("whistle_fever_duration")))
	var fever: float = on * (GS.ability("whistle_fever_mult") - 1.0) * birds
	var more: float = GS.ability("whistle_coin_mult") - 1.0
	var won: float = birds * (1.0 + on * more) * IncData.WON_PER_BIRD
	if GS.has_mod("mod_whistle_snap"):
		fever = GS.snap_birds(GS.ability("whistle_fever_mult"), GS.ability("whistle_fever_duration"), _who.whistle) / again
		won = (birds + fever * more) * IncData.WON_PER_BIRD
	elif GS.has_mod("mod_whistle_coinrain"):
		won += on * GS.rain_coin() / IncData.RAIN_EVERY
	won = won * _picked() + GS.find_unit() * 3.0 / _who.search - (breads + machines) * bait.won
	return [birds + fever, won]

## 사고 싶은 것 하나를 산다. 비둘기와 동전이 느는 만큼을 값으로 나눠 가장 좋은 것을 고르고, 곧 살 수 있으면 기다린다.
## 살 수 없는 것은 따져 보지도 않는다 (따지는 데 시간이 가장 많이 든다).
func _shop() -> bool:
	var now := _rate()
	var keep: int = mini(GS.bag_size(), 40 * GS.throw_most()) / 4 * GS.bait_won(GS.best_bait().id)
	# 부지런한 사람은 plan초 안에 살 수 있는 것 가운데 가장 값어치 있는 것을 기다리고, 느긋한 사람은 지금 살 수 있는 것만 본다.
	var reach: float = GS.money - keep + maxf(0.0, now[1]) * _who.plan
	var dream: float = GS.money - keep + maxf(0.0, now[1]) * _who.plan * 3.0      # 필살기는 더 오래 모은다
	var best := []
	for def in IncData.upgrades():
		if not GS.upgrade_maxed(def.id) and not GS.upgrade_shut(def.id) and GS.upgrade_price(def.id) <= reach:
			var level: int = GS.upgrade_level(def.id)
			var price: int = GS.upgrade_price(def.id)
			GS.upgrades[def.id] = level + 1
			_weigh(best, now, GS.buy_upgrade.bind(def.id), price, .03 if def.stat in ["player_move_speed", "rummage_cooldown_mult", "whistle_radius", "bait_bag_capacity_mult"] else .004)
			GS.upgrades[def.id] = level
	var tool_at: int = GS.tool().tier
	if tool_at < IncData.tools().size() and IncData.tools()[tool_at].price <= reach:
		var held: String = GS.equipped_tool_id
		GS.equipped_tool_id = IncData.tools()[tool_at].id
		_weigh(best, now, GS.buy_tool.bind(IncData.tools()[tool_at].id), IncData.tools()[tool_at].price, .004)
		GS.equipped_tool_id = held
	if not GS.ultimate_maxed() and GS.ultimate_price() <= dream:
		var price: int = GS.ultimate_price()
		GS.ultimate += 1
		_weigh(best, now, GS.buy_ultimate, price, .004)
		GS.ultimate -= 1
	for def in IncData.dispensers():
		if not GS.dispenser_maxed(def.id) and GS.dispenser_price(def.id) <= reach:
			var level: int = GS.dispenser_level(def.id)
			var price: int = GS.dispenser_price(def.id)
			GS.dispensers[def.id] = level + 1
			_weigh(best, now, GS.buy_dispenser.bind(def.id), price, .004)
			if level > 0:
				GS.dispensers[def.id] = level
			else:
				GS.dispensers.erase(def.id)
	if best.is_empty():
		return false
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] / a[1] > b[0] / b[1])
	return GS.money >= best[0][1] + keep and best[0][2].call()

func _weigh(out: Array, now: Array[float], buy: Callable, price: int, least: float) -> void:
	var then := _rate()
	out.append([maxf(least, then[0] / now[0] - 1.0 + .6 * (then[1] / maxf(1.0, now[1]) - 1.0)), price, buy])
