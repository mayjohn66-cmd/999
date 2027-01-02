extends SceneTree
## v7 진행 속도 확인: 실제 GameState 규칙으로 세 사람이 며칠 만에, 몇 분 만에 하루 10억 마리를 모으는지 잰다.
## 이웃이 권하는 스킬 개조에 따라 다르므로, 81가지를 고르게 대표하는 아홉 판을 하고 평균을 본다 (GAMES).
##   HOME=$(mktemp -d) godot --headless --path . -s res://tools/balance_sim.gd
##   … -- busy                     한 사람만
##   … -- busy games=0000,0001     이 판들만 (숫자는 GAMES와 같다)
##   … -- busy mods=3              아무거나 고르는 한 판 (숫자마다 다른 판)
##   … -- busy mods=mod_a,mod_b    이것만 고르는 한 판 (mods=none이면 하나도 고르지 않는다)
##   … -- busy games=0000 days     날마다 한 줄씩
## 지금 값으로는 아주 빠른 사람이 18일 · 36분, 부지런한 사람이 19일 · 43분, 느긋한 사람이 24일 · 63분이다.
## 무엇을 고르든 그 끝에서 1/4 넘게 벗어나지 않는다. 첫 마일스톤(하루 50마리)은 셋째 날까지, 느긋한 사람은 넷째 날까지 넘는다.
## 던지는 빠르기는 실제 장면에서 잰 값이다: 맨손은 먹이 하나에 2.33초, 도구는 2.4초 ÷ 빠르기 (과자와 사료도 한 줌이 그만큼 걸린다).

const PEOPLE := {
	# hand 낮에 던지는 데 쓰는 시간, hold 꾹 눌러 모으는 정도, full 끝까지 모아야 하는 개조를 골랐을 때 끝까지 모으는 비율, late 다 모은 것을 보고 손을 떼기까지, pick 떨어진 동전 가운데 줍는 몫,
	# spots 하루에 손수 뒤지는 곳, walk 한 곳까지 가느라 던지지 못하는 시간, whistle 다시 불 수 있게 된 뒤 부르기까지, ult 필살기가 다 찬 뒤 누르기까지,
	# settle 저녁 장부를 보는 시간, market 폰을 둘러보는 시간, tap 하나 사는 데 걸리는 시간, plan 내일 벌 돈의 얼마만큼까지 미리 셈해 기다리는지,
	# first 첫 마일스톤을 넘어야 하는 날, days와 minutes 평균이 들어야 하는 곳
	"fast": {"name": "아주 빠른 사람", "hand": .97, "hold": 1.0, "full": 1.0, "late": .1, "pick": 1.0, "spots": 10, "walk": 1.5, "whistle": .0, "ult": .0,
		"settle": 4.0, "market": 8.0, "tap": 1.0, "plan": 1.0, "first": 3, "days": [14, 23], "minutes": [28.0, 45.0]},
	"busy": {"name": "부지런한 사람", "hand": .85, "hold": .8, "full": .9, "late": .2, "pick": .92, "spots": 7, "walk": 2.5, "whistle": 1.0, "ult": 2.0,
		"settle": 8.0, "market": 15.0, "tap": 2.0, "plan": .6, "first": 3, "days": [16, 25], "minutes": [36.0, 55.0]},
	"calm": {"name": "느긋한 사람", "hand": .65, "hold": .4, "full": .7, "late": .35, "pick": .82, "spots": 4, "walk": 4.0, "whistle": 5.0, "ult": 6.0,
		"settle": 12.0, "market": 25.0, "tap": 4.0, "plan": .0, "first": 4, "days": [20, 31], "minutes": [52.0, 82.0]},
}
## 한 판에 숫자 넷: 던지기 · 휘파람 · 살포기 · 필살기에서 몇 번째 스킬을 고르는지.
## 서로 다른 묶음의 어떤 두 스킬을 집어도 꼭 한 판에서 만난다. 그래서 짝의 궁합이 한쪽으로 쏠리지 않는다.
const GAMES := "0000,0111,0222,1012,1120,1201,2021,2102,2210"
const STEP := .25
## 뒤지는 동물마다 하루에 뒤질 곳 (광장에 있는 수). 한 곳은 누가 뒤지든 하루에 한 번만 동전이 나온다
const PLACES := {"crow": 4, "magpie": 10, "raccoon": 1, "raccoon_dog": 28, "otter": 1, "fox": 2}
const CHASE := 1.5               # 저녁에 시장님이 쫓아오는 시간
const CHOICE := 12.0             # 이웃의 말을 듣고 스킬 하나를 고르는 시간

var GS: Node
var _clock := 0.0
var _who := {}
var _tally := {}
var _mods := ""                  # 스킬 개조를 고르는 방법. 비면 GAMES
var _daily := false
var _groups: Array[String] = []  # 스킬 개조의 네 묶음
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
		elif word == "days":
			_daily = true
		else:
			only.append(word)
	var ok := true
	for id: String in PEOPLE:
		if only.is_empty() or id in only:
			_who = PEOPLE[id]
			var how := _mods
			var days: Array[float] = []
			var ends: Array[float] = []
			for game in (games.split(",") if how == "" else PackedStringArray([""])):
				if how == "":
					_mods = ",".join(range(4).map(func(i: int) -> String: return IncData.mods_in(_groups[i])[int(game[i])].id))
				var marks := _play(11)
				ok = ok and marks.size() == 9 and marks[0] <= _who.first
				days.append(marks[-1] if marks.size() == 9 else INF)
				ends.append(_clock / 60.0 if marks.size() == 9 else INF)
			_mods = how
			var mean := [_mean(days), _mean(ends)]
			ok = ok and mean[0] >= _who.days[0] and mean[0] <= _who.days[1] and mean[1] >= _who.minutes[0] and mean[1] <= _who.minutes[1] \
				and days.min() > _who.days[0] * .75 and days.max() < _who.days[1] * 1.25
			print("%s: 평균 %.1f일 %.1f분 (%s)" % [_who.name, mean[0], mean[1],
				", ".join(range(days.size()).map(func(i: int) -> String: return "%d일 %.0f분" % [days[i], ends[i]]))])
	print("BALANCE_SIM_OK" if ok else "BALANCE_SIM_FAIL")
	quit(0 if ok else 1)

static func _mean(list: Array[float]) -> float:
	return list.reduce(func(sum: float, one: float) -> float: return sum + one) / list.size()

func _add(what: String, n: float) -> void:
	_tally[what] = float(_tally.get(what, 0.0)) + n

func _settle(ctx: Dictionary, who: String) -> void:
	var result: Dictionary = GS.resolve_throw(ctx)
	_add(who, result.get("birds", 0))
	_gather(result.get("coins", []))

## 며칠째에 아홉 마일스톤을 지났는지 돌려준다.
func _play(rng_seed: int) -> Array[int]:
	GS._rng.seed = rng_seed + (_mods.to_int() if _mods.is_valid_int() else 1) - 1
	_luck.seed = GS._rng.seed * 7919
	GS.reset_run()
	GS.title_active = false
	GS.paused = false
	_tally = {}
	_clock = 0.0
	var marks: Array[int] = []
	var logs := {"동료": [], "손 도구": [], "살포기": [], "먹이": [], "스킬 개조": [], "다 키운 스펙": []}
	var at := func() -> String: return " %d" % GS.day
	var ties := [
		[GS.companion_unlocked, func(id: String) -> void: logs["동료"].append(IncData.get_companion(id).name + at.call())],
		[GS.tool_bought, func(id: String) -> void: logs["손 도구"].append(IncData.get_tool(id).name + at.call())],
		[GS.bait_bought, func(id: String) -> void: logs["먹이"].append(IncData.get_bait(id).name + at.call())],
		[GS.ultimate_grew, func(level: int) -> void: logs["손 도구"].append("필살기 Lv.%d" % level + at.call())],
		[GS.dispenser_grew, func(id: String, level: int) -> void:
			if level in [1, int(IncData.get_dispenser(id).max)]:
				logs["살포기"].append(IncData.get_dispenser(id).name + (" 끝 단계" if level > 1 else "") + at.call())],
		[GS.dispenser_fired, func(_id: String, ctx: Dictionary) -> void: _settle(ctx, "살포기")],
		[GS.whistle_snapped, func(birds: int, coins: Array[int]) -> void:
			_add("휘파람", birds)
			_gather(coins)],
		[GS.coin_rained, func(value: int) -> void: _gather([value])],
		[GS.upgrade_changed, func(id: String, _level: int) -> void:
			if GS.upgrade_maxed(id):
				logs["다 키운 스펙"].append(IncData.get_upgrade(id).name + at.call())],
	]
	for tie: Array in ties:
		tie[0].connect(tie[1])
	while GS.stage < 9 and GS.day < 120:
		var result := _one_day()
		while marks.size() < GS.stage:
			marks.append(result.day)
		if result.goal:
			if _daily:
				print("  DAY %2d  %5.0f초  비둘기 %-10s 끝" % [result.day, result.seconds, IncData.fmt_num(result.birds)])
			break
		_clock += CHASE + _who.settle
		var pick := _meet()
		if pick != "":
			logs["스킬 개조"].append(pick + " %d" % result.day)
		var had: int = GS.money
		var things := 0
		while things < 60 and _shop():
			things += 1
		_clock += _who.market + _who.tap * things
		_add("산 것", things)
		if _daily:
			print("  DAY %2d  %5.0f초  비둘기 %-10s 번 돈 %-9s 산 것 %2d개 %-9s 남은 돈 %-9s %s + %s" % [result.day, result.seconds, IncData.fmt_num(result.birds), IncData.fmt_won_short(result.won),
				things, IncData.fmt_won_short(had - GS.money), IncData.fmt_won_short(GS.money), GS.selected_def().name, GS.tool().name])
	for tie: Array in ties:
		tie[0].disconnect(tie[1])
	print(" %s: %d일 %.1f분  마일스톤 %s" % [_who.name, GS.day - (1 if not GS.day_on else 0), _clock / 60.0, marks])
	for what: String in logs:
		print("  %s %d: %s" % [what, logs[what].size(), ", ".join(logs[what])])
	var parts: Array[String] = []
	var all: float = maxf(1.0, float(_tally.get("손", 0)) + _tally.get("살포기", 0) + _tally.get("필살기", 0) + _tally.get("휘파람", 0))
	for what: String in ["손", "살포기", "필살기", "휘파람"]:
		parts.append("%s %d%%" % [what, roundi(100.0 * _tally.get(what, 0) / all)])
	print("  비둘기 %s  번 돈 %s 남은 돈 %s  산 것 %d개  살포기 단계 %s  던진 횟수 %s  뒤진 횟수 %s  휘파람 %s" % [" ".join(parts), IncData.fmt_won_short(GS.money_earned), IncData.fmt_won_short(GS.money),
		_tally.get("산 것", 0), GS.dispensers.values(), GS.count("throws"), GS.count("rummages"), GS.count("whistles")])
	return marks

## 하루: 살포기를 켜고, 몇 곳을 뒤지고, 나머지는 던진다.
func _one_day() -> Dictionary:
	var book := [{}]
	var close := func(result: Dictionary) -> void: book[0] = result
	GS.day_ended.connect(close)
	GS.start_day()
	var clock := 0.0
	var next_throw: float = 1.0
	for def in IncData.dispensers():             # 걸어가서 하나씩 켠다
		if GS.dispenser_level(def.id) > 0 and not GS.machine_on(def.id):
			next_throw += _who.walk
			GS.switch_on(def.id)
	var spots: int = _who.spots
	var next_spot := 4.0
	var rested := 0.0
	var waited := 0.0
	var turns := {}
	var left := {}
	for id: String in PLACES:
		left[id] = PLACES[id]
	while GS.day_on and not GS.won():
		_clock += STEP
		clock += STEP
		GS.advance(STEP)
		if not GS.day_on:
			break
		while clock >= next_throw and GS.can_throw():
			var n := _handful()
			var ctx: Dictionary = GS.begin_throw(n)
			_settle(ctx, "손")
			next_throw += _seconds(n) * minf(1.0, ctx.share)
		rested = rested + STEP if GS.can_whistle() else 0.0
		if GS.can_whistle() and rested >= _who.whistle:
			GS.do_whistle()
		if GS.can_ultimate():
			waited += STEP
			if waited >= _who.ult:
				waited = 0.0
				var strike: Dictionary = GS.begin_ultimate()
				for ctx: Dictionary in [strike] + strike.more:
					_settle(ctx, "필살기")
				_clock += 4.3                # 하늘에서 떨어지는 동안 하루는 멈춰 있다
				next_throw += .6
		if spots > 0 and clock >= next_spot:
			spots -= 1
			next_spot += 4.0
			var open := PLACES.keys().filter(func(id: String) -> bool: return left[id] > 0)
			if not open.is_empty():
				left[open[_luck.randi() % open.size()]] -= 1
				next_throw += _who.walk
				GS.rummage()
		for id: String in GS.companions:
			var def := IncData.get_companion(id)
			var digs: bool = IncData.SEARCHES.has(def.kind)
			if not digs and not String(def.kind).begins_with("gift_coin_") or def.kind == "gift_coin_15pct" or digs and left[id] == 0:
				continue
			turns[id] = float(turns.get(id, 0.0)) + STEP
			if turns[id] >= GS.helper_interval(id):
				turns[id] = 0.0
				if digs:
					left[id] -= 1
					GS.rummage()
				else:
					_gather(GS.helper_gift(id))
	if GS.won():
		return GS.end_day()
	GS.day_ended.disconnect(close)
	return book[0]

## 스킬을 배우거나 써 보면 저녁에 이웃이 찾아온다. 셋 가운데 하나를 고른다.
func _meet() -> String:
	var group: String = GS.mod_due() if _mods != "none" else ""
	if group == "":
		return ""
	var three := IncData.mods_in(group)
	var pick: Dictionary = three[_luck.randi() % three.size()] if _mods.is_valid_int() else {}
	for def in three:
		if def.id in _mods.split(","):
			pick = def
	if pick.is_empty() or not GS.pick_mod(pick.id):
		return ""
	_clock += CHOICE
	return pick.name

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
	return (GS.throw_seconds(n <= least) + GS._charge_one() * (n - least)) / _who.hand + (_who.late if n > least else 0.0)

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

## 내일 하루에 올 비둘기와 벌 돈의 기댓값
func _tomorrow() -> Array[float]:
	var bait: Dictionary = GS.selected_def()
	var day: float = GS.day_length()
	var hands := _hands()
	var busy := 1.0
	var power := 0.0
	var pay := 0.0                 # 1초에 떨어지는 동전
	for id: String in GS.dispensers:
		if not GS.has_companion(IncData.get_dispenser(id).helper):
			busy -= _who.walk / day
		var pace: float = IncData.get_dispenser(id).breads / GS.dispenser_every(id) * maxf(0.0, 1.0 - GS.warm_up() / day)
		power += GS.dispenser_power(id) * pace
		pay += GS.bait_coins(bait, GS.dispenser_power(id)) * pace
	power += hands[0] * GS.hand_power() * hands[1] * busy
	pay += hands[0] * GS.bait_coins(bait, GS.hand_power() * hands[1]) * busy
	var ready := 0.0 if GS.helps("morning_quick_prep") else 1.0
	if GS.ultimate > 0:
		var turn: float = GS.ultimate_cooldown() + _who.ult
		var hits := maxf(0.0, (day - ready * IncData.MORNING_WAIT * turn) / turn)
		hits = minf(hits + .5, ceilf(hits))
		var lift: float = 1.0 + (IncData.RUSH - 1.0) * minf(1.0, IncData.RUSH_SECONDS * hits / day)
		if GS.has_mod("mod_orbital_aura"):
			lift *= 1.0 + (IncData.AURA - 1.0) * minf(1.0, IncData.AURA_SECONDS * hits / day)
		power = (power + 100.0 * GS.ultimate_power() * IncData.RUSH * hits / day) * lift
		pay = (pay + 100.0 * GS.bait_coins(bait, GS.ultimate_power()) * IncData.RUSH * hits / day) * lift
	var birds: float = power * GS.bait_birds(bait)
	var again: float = GS.ability("whistle_cooldown_mult") + _who.whistle
	var on: float = minf(1.0, GS.ability("whistle_fever_duration") / maxf(again, GS.ability("whistle_fever_duration")))
	var fever: float = on * (GS.ability("whistle_fever_mult") - 1.0) * birds
	var more: float = GS.ability("whistle_coin_mult") - 1.0
	var won: float = pay * (1.0 + on * more)
	if GS.has_mod("mod_whistle_snap"):
		fever = GS.snap_birds(GS.ability("whistle_fever_mult"), GS.ability("whistle_fever_duration"), _who.whistle) / again
		won = pay * (1.0 + fever * more / birds)
	elif GS.has_mod("mod_whistle_coinrain"):
		won += on * GS.rain_coin() / IncData.RAIN_EVERY
	var digs := 0.0
	for id: String in PLACES:
		digs += minf(PLACES[id], day / GS.helper_interval(id) if GS.has_companion(id) else 0.0)
	digs += minf(_who.spots, PLACES.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0) - digs)
	var finds: float = GS.find_unit() * 3.0 * (1.0 + GS.ability("rummage_double_chance")) * digs
	return [(birds + fever) * day, won * (_picked() + (1.0 - _picked()) * IncData.LEFTOVER) * day + finds]

## 사고 싶은 것 하나를 산다. 내일 비둘기와 동전이 느는 만큼을 값으로 나눠 가장 좋은 것을 고르고, 내일이면 살 수 있는 더 좋은 것이 있으면 돈을 남긴다.
func _shop() -> bool:
	var now := _tomorrow()
	var reach: float = GS.money + now[1] * _who.plan
	var best := []
	for def in IncData.upgrades():
		if not GS.upgrade_maxed(def.id) and not GS.upgrade_shut(def.id) and GS.upgrade_price(def.id) <= reach:
			var level: int = GS.upgrade_level(def.id)
			var price: int = GS.upgrade_price(def.id)
			GS.upgrades[def.id] = level + 1
			_weigh(best, now, GS.buy_upgrade.bind(def.id), price, .02 if def.stat in ["player_move_speed", "whistle_radius"] else .004)
			GS.upgrades[def.id] = level
	for bait in IncData.BAITS:
		if not GS.has_bait(bait.id) and bait.birds > GS.selected_def().birds and bait.price <= reach:
			var held: String = GS.selected_bait
			GS.selected_bait = bait.id
			_weigh(best, now, GS.buy_bait.bind(bait.id), bait.price, .004)
			GS.selected_bait = held
	var held_tool: String = GS.equipped_tool_id
	for tool in IncData.tools():
		if not GS.has_tool(tool.id) and tool.tier > GS.tool().tier and tool.price <= reach:
			GS.equipped_tool_id = tool.id
			_weigh(best, now, GS.buy_tool.bind(tool.id), tool.price, .004)
			GS.equipped_tool_id = held_tool
	if not GS.ultimate_maxed() and GS.ultimate_price() <= reach:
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
	if GS.money >= best[0][1]:
		return best[0][2].call()
	# 기다리는 것의 1/8 값도 안 되는 것은 그래도 산다
	for other: Array in best:
		if other[1] <= GS.money and other[1] * 8 <= best[0][1]:
			return other[2].call()
	return false

func _weigh(out: Array, now: Array[float], buy: Callable, price: int, least: float) -> void:
	var then := _tomorrow()
	out.append([maxf(least, then[0] / now[0] - 1.0 + .6 * (then[1] / maxf(1.0, now[1]) - 1.0)), price, buy])
