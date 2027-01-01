extends RefCounted
## 코끼리 땃쥐의 추천: 지금 가진 돈으로 살 수 있는 것 가운데, 값에 견주어 내일의 비둘기를 가장 많이 늘려 주는 것 하나.
## 하나씩 산 셈 치고 1초에 올 비둘기를 견준다. 규칙의 값은 잠깐 바꿨다가 그대로 돌려놓고, 아무 신호도 보내지 않는다.

const HAND := .8                  # 걷고 줍느라 손이 쉬는 만큼 뺀다
const SLACK := 3.0                # 휘파람과 궤도 바게트를 다시 쓸 수 있게 된 뒤에 누르기까지 (초)

## {"id": 살 것, "name": 이름, "tab": 구구마켓의 탭, "chip": 그 안의 칩}. 살 만한 것이 없으면 {}
static func best() -> Dictionary:
	var now := _flow()
	var out := {}
	var top := 0.0
	var tries: Array[Dictionary] = []
	for def in IncData.BAITS:
		if not GameState.has_bait(def.id) and def.birds > GameState.selected_def().birds:
			tries.append({"id": def.id, "name": def.name, "tab": "bread", "chip": "bread", "price": GameState.bait_price(def.id), "on": "selected_bait", "to": def.id})
	for def in IncData.tools():
		if not GameState.has_tool(def.id) and def.tier > GameState.tool().tier:
			tries.append({"id": def.id, "name": def.name, "tab": "gear", "chip": "hand", "price": int(def.price), "on": "equipped_tool_id", "to": def.id})
	if not GameState.ultimate_maxed():
		tries.append({"id": IncData.ultimate().id, "name": "궤도 바게트", "tab": "gear", "chip": "hand", "price": GameState.ultimate_price(), "on": "ultimate", "to": GameState.ultimate + 1})
	for def in IncData.dispensers():
		if not GameState.dispenser_maxed(def.id):
			tries.append({"id": def.id, "name": def.name, "tab": "gear", "chip": "auto", "price": GameState.dispenser_price(def.id), "on": "dispensers", "to": _grown(GameState.dispensers, def.id)})
	for def in IncData.upgrades():
		if not GameState.upgrade_maxed(def.id) and not GameState.upgrade_shut(def.id):
			tries.append({"id": def.id, "name": def.name, "tab": "spec", "chip": def.group, "price": GameState.upgrade_price(def.id), "on": "upgrades", "to": _grown(GameState.upgrades, def.id)})
	for one in tries:
		if one.price > GameState.money:
			continue
		var was: Variant = GameState.get(one.on)
		GameState.set(one.on, one.to)
		var gain: float = (_flow() / now - 1.0) / float(one.price)
		GameState.set(one.on, was)
		if gain > top + .0000000001:
			top = gain
			out = one
	return out

static func _grown(levels: Dictionary, id: String) -> Dictionary:
	var out := levels.duplicate()
	out[id] = int(levels.get(id, 0)) + 1
	return out

## 지금 그대로 내일 하루를 보내면 올 비둘기
static func _flow() -> float:
	var day := GameState.day_length()
	var birds := GameState.hand_rate() * HAND
	for id: String in GameState.dispensers:
		birds += GameState.bait_birds(GameState.selected_def()) * GameState.dispenser_power(id) * IncData.get_dispenser(id).breads \
			/ GameState.dispenser_every(id) * maxf(0.0, 1.0 - GameState.warm_up() / day)
	if GameState.ultimate > 0:
		var hits := maxf(0.0, day / (GameState.ultimate_cooldown() + SLACK) - (0.0 if GameState.helps("morning_quick_prep") else IncData.MORNING_WAIT))
		birds += GameState.bait_birds(GameState.selected_def()) * 100.0 * GameState.ultimate_power() * IncData.RUSH * hits / day
	var lasts := GameState.ability("whistle_fever_duration")
	birds *= 1.0 + (GameState.ability("whistle_fever_mult") - 1.0) * minf(1.0, lasts / (GameState.ability("whistle_cooldown_mult") + SLACK))
	return maxf(.001, birds) * day
