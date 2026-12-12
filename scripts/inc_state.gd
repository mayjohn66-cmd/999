extends Node

## ============================================================================
## 🕊️ 구구단 정통 로그라이트 상태 엔진 (Autoload: GameState)
## - 8구역 원정 런(실패 시 런 종료 → 🏛️ 민원 도장 정산 → 영구 메타 스킬트리 강화!)
## - 구청장 보스 방해 규칙 8종 + 42종 장비(저주 포함) 좌→우 순차 발동 + 장비 도감!
## ============================================================================

const SAVE_PATH: String = "user://gugudan_roguelite_save.json"

enum Phase {
	THROWING,
	RESOLVING,
	EVENING_SHOP,
	PROTEST_READY,
	META_HUB,      # 런 종료(패배/승리) 후 영구 메타 스킬트리 & 새 런 출격 허브!
}

signal state_changed()
signal phase_changed(new_phase: int)
signal fever_changed(active: bool, progress: float)
signal news_changed(headline: String)
signal cutscene_requested(cutscene_id: String)
signal loot_box_offered(choices: Array)
signal landmark_transformed(landmark_id: String, landmark_name: String)
signal protest_resolved(won: bool, stage_idx: int, gained_feathers: float, run_summary: Dictionary)
signal equipment_changed()
signal throw_cascade_ready(result: Dictionary)
signal day_started(day_num: int, max_days: int)
signal stage_changed(stage_idx: int)
signal meta_changed()
signal feature_unlocked(feature_key: String, toast_msg: String)
signal title_pickup_started()
signal title_dismissed()
signal intro_throw_completed()

# === 🎬 타이틀 & 점진적 UI 공개 (처음부터 한꺼번에 쏟지 않기!) ===
var title_active: bool = true
var title_transitioning: bool = false
var intro_throw_pending: bool = false # 새 게임 시작 시 외로운 비둘기 1마리에게 첫 빵 던지기!
var has_saved_progress: bool = false
var unlocked: Dictionary = {
	"fever": false,      # 1번째 빵 투척 직후 공개
	"equip": false,      # 1일차 저녁 상점 진입 시 장비 슬롯 & 도감 공개
	"scooter": false,    # 2일차 아침 배달 오토바이 & 황금 쥐 해금
	"boss_rule": false,  # 2구역 진입 시 구청장 방해 규칙 배너 공개
	"meta": false,       # 첫 민원 도장 획득(1구역 돌파 or 첫 런 종료) 시 메타트리 공개
}

# === 🏛️ 영구 메타 진행도 (런이 끝나도 영원히 유지!) ===
var stamps: int = 0                          # 🏛️ 민원 도장 (메타 화폐)
var run_number: int = 1
var best_pigeons: float = 5.0
var best_stage_cleared: int = 0
var total_victories: int = 0
var meta_levels: Dictionary = {}             # skill_id -> int
var discovered_items: Dictionary = {}        # item_id -> true (42종 도감!)
var seen_cutscenes: Dictionary = {}

# === 현재 런 상태 (실패 시 리셋!) ===
var phase: int = Phase.THROWING
var pigeons: float = 5.0
var feathers: float = 30.0
var bread_tier: int = 0
var upgrade_levels: Dictionary = {
	"mitosis": 0, "multi_throw": 0, "gugudan_hype": 0, "hotspot_luck": 0, "fever_boost": 0,
}
var current_stage: int = 0                   # 0..7 (8개 구역!)
var current_day: int = 1                     # 1..3
var throws_left: int = 5
var throws_used_today: int = 0
var day_pigeons_gained: float = 0.0
var day_feathers_gained: float = 0.0
var run_new_discoveries: int = 0
var run_stamps_earned: int = 0
var last_run_summary: Dictionary = {}
var endless_mode: bool = false

# === 콤보 · 피버 · 강풍 ===
var hotspot_streak: int = 0
var fever_gauge: float = 0.0
var fever_active: bool = false
var fever_throws_left: int = 0
var current_wind_x: float = 0.0              # 강풍 구역에서 빵이 휘는 X 오프셋!

# === 🎒 장비 슬롯 (엄격한 장착 or 버리기!) ===
var equipped_hat: String = ""
var equipped_top: String = ""
var equipped_wings: String = ""
var equipped_accs: Array[String] = [""]
var acc_slots_unlocked: int = 1

var shop_offers: Array[String] = []
var shop_reroll_count: int = 0
var transformed_landmarks: Dictionary = {}
var last_news_idx: int = -1
var pending_loot_box: bool = false

func _ready() -> void:
	randomize()
	for s in IncData.META_SKILLS:
		meta_levels[str(s["id"])] = 0
	load_game()
	if shop_offers.is_empty():
		roll_shop_offers(false)
	_roll_daily_wind()
	_check_news()
	call_deferred("_emit_initial_signals")

func _emit_initial_signals() -> void:
	state_changed.emit()
	phase_changed.emit(phase)
	equipment_changed.emit()
	stage_changed.emit(current_stage)
	fever_changed.emit(fever_active, get_fever_progress())
	meta_changed.emit()

func is_unlocked(key: String) -> bool:
	return bool(unlocked.get(key, false))

func unlock_feature(key: String, toast_msg: String = "") -> void:
	if bool(unlocked.get(key, false)):
		return
	unlocked[key] = true
	feature_unlocked.emit(key, toast_msg)
	state_changed.emit()
	save_game()

func begin_title_pickup(is_fresh_start: bool = false) -> void:
	if not title_active or title_transitioning:
		return
	title_transitioning = true
	if is_fresh_start or not seen_cutscenes.has("intro"):
		intro_throw_pending = true
	Sfx.play_ui_click()
	title_pickup_started.emit()
	state_changed.emit()

func finish_title_transition() -> void:
	if not title_active and not title_transitioning:
		return
	title_active = false
	title_transitioning = false
	Sfx.play_coo()
	title_dismissed.emit()
	state_changed.emit()

func complete_intro_throw() -> void:
	if not intro_throw_pending:
		return
	intro_throw_pending = false
	seen_cutscenes["intro"] = true
	pigeons = maxf(pigeons, 10.0)
	feathers = maxf(feathers, 30.0)
	Sfx.play_jackpot()
	intro_throw_completed.emit()
	state_changed.emit()
	save_game()

func dismiss_title() -> void:
	begin_title_pickup(false)

## ============================================================================
## 조회 / 보스 규칙 / 메타 보정 헬퍼
## ============================================================================
func get_meta_lv(skill_id: String) -> int:
	return int(meta_levels.get(skill_id, 0))

func get_stage_def(idx: int = -1) -> Dictionary:
	var si: int = current_stage if idx < 0 else idx
	return IncData.PROTEST_STAGES[clampi(si, 0, IncData.PROTEST_STAGES.size() - 1)]

func get_boss_rule() -> String:
	return str(get_stage_def()["boss_rule"])

func is_inspector_active() -> bool:
	var r: String = get_boss_rule()
	return r == "inspector" or r == "ban_basic" or r == "final_boss" or has_equip("cursed_mayor_plate")

func is_wind_active() -> bool:
	var r: String = get_boss_rule()
	if has_equip("windbreaker_han") or get_meta_lv("meta_wind_resist") >= 3:
		return false
	return r == "wind" or r == "final_boss"

func is_rain_active() -> bool:
	return get_boss_rule() == "rain"

func is_basic_banned() -> bool:
	return get_boss_rule() == "ban_basic"

func get_price_multiplier() -> float:
	var disc: float = maxf(0.55, 1.0 - float(get_meta_lv("meta_reroll_disc")) * 0.10)
	var infl: float = 1.35 if get_boss_rule() == "inflation" else 1.0
	return disc * infl

func get_stage_target() -> float:
	if endless_mode:
		return IncData.GOAL_PIGEONS * pow(2.8, float(maxi(0, current_stage - 7)))
	return float(get_stage_def()["target_pigeons"])

func get_max_days() -> int:
	return IncData.DAYS_PER_STAGE

func get_max_throws_per_day() -> int:
	var base_t: int = IncData.BASE_THROWS_PER_DAY + get_meta_lv("meta_extra_throw")
	if has_equip("rocket_backpack"):
		base_t += 1
	if has_equip("cursed_hole_bag"):
		base_t -= 1
	return maxi(2, base_t)

func get_shop_offer_count() -> int:
	return clampi(3 + get_meta_lv("meta_shop_slot"), 3, 5)

func get_bread_count_per_throw() -> int:
	var cnt: int = 1 + int(upgrade_levels.get("multi_throw", 0))
	if has_equip("convenience_bag"):
		cnt += 1
	if has_equip("used_megaphone"):
		cnt += 2
	return cnt

func get_hotspot_radius_mult() -> float:
	return 1.65 if has_equip("gold_magnet") else 1.0

func get_hotspot_spawn_count() -> int:
	var lv: int = int(upgrade_levels.get("hotspot_luck", 0))
	return clampi(4 + int(floor(float(lv) * 0.5)), 4, 7)

func get_fever_mult() -> float:
	return 2.8 + float(int(upgrade_levels.get("fever_boost", 0))) * 0.9 + float(get_meta_lv("meta_fever_start")) * 0.6

func get_fever_progress() -> float:
	if fever_active:
		return clampf(float(fever_throws_left) / 3.0, 0.0, 1.0)
	return clampf(fever_gauge / 100.0, 0.0, 1.0)

func can_protest_now() -> bool:
	return pigeons >= get_stage_target()

func _roll_daily_wind() -> void:
	if not is_wind_active():
		current_wind_x = 0.0
		return
	var resist: float = 1.0 - float(get_meta_lv("meta_wind_resist")) * 0.35
	var dir_sign: float = -1.0 if randf() < 0.5 else 1.0
	current_wind_x = dir_sign * randf_range(2.2, 3.6) * maxf(0.0, resist)

## ============================================================================
## 🎒 장비 & 5대 시너지 & 42종 도감
## ============================================================================
func get_all_equipped_ids() -> Array[String]:
	var res: Array[String] = []
	if equipped_hat != "":
		res.append(equipped_hat)
	if equipped_top != "":
		res.append(equipped_top)
	if equipped_wings != "":
		res.append(equipped_wings)
	for a in equipped_accs:
		if a != "":
			res.append(a)
	return res

func get_equipped_entries_ordered() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if equipped_hat != "":
		list.append({"slot_key": "hat", "id": equipped_hat})
	if equipped_top != "":
		list.append({"slot_key": "top", "id": equipped_top})
	if equipped_wings != "":
		list.append({"slot_key": "wings", "id": equipped_wings})
	for i in range(equipped_accs.size()):
		if equipped_accs[i] != "":
			list.append({"slot_key": "acc_%d" % i, "id": equipped_accs[i]})
	return list

func has_equip(item_id: String) -> bool:
	return get_all_equipped_ids().has(item_id)

func get_synergy_counts() -> Dictionary:
	var counts: Dictionary = {"bread": 0, "spot": 0, "fever": 0, "combo": 0, "gold": 0}
	for id in get_all_equipped_ids():
		var item: Dictionary = IncData.get_equip_item(id)
		if item.is_empty():
			continue
		var tags: Array = item["tags"]
		for t in tags:
			var ts: String = str(t)
			counts[ts] = int(counts.get(ts, 0)) + 1
	return counts

func get_active_synergy_count() -> int:
	var syn: Dictionary = get_synergy_counts()
	var n: int = 0
	for k in syn.keys():
		if int(syn[k]) >= 2:
			n += 1
	return n

func equip_item(item_id: String, acc_index: int = -1) -> bool:
	var item: Dictionary = IncData.get_equip_item(item_id)
	if item.is_empty():
		return false
	var slot: String = str(item["slot"])
	match slot:
		"hat":
			equipped_hat = item_id
		"top":
			equipped_top = item_id
		"wings":
			equipped_wings = item_id
		"acc":
			while equipped_accs.size() < acc_slots_unlocked:
				equipped_accs.append("")
			var target_i: int = acc_index
			if target_i < 0 or target_i >= acc_slots_unlocked:
				target_i = -1
				for i in range(acc_slots_unlocked):
					if equipped_accs[i] == "":
						target_i = i
						break
				if target_i == -1:
					target_i = acc_slots_unlocked - 1
			equipped_accs[target_i] = item_id

	# 📖 도감 신규 등록 보너스 민원 도장 +5!
	if not discovered_items.has(item_id):
		discovered_items[item_id] = true
		run_new_discoveries += 1
		stamps += 5
		unlock_feature("meta", "🏛️ 민원 도장 & [🌳 메타트리]가 해금되었습니다!")
		meta_changed.emit()

	Sfx.play_jackpot()
	equipment_changed.emit()
	state_changed.emit()
	save_game()
	return true

func discard_equipped_slot(slot_key: String) -> void:
	if slot_key == "hat":
		equipped_hat = ""
	elif slot_key == "top":
		equipped_top = ""
	elif slot_key == "wings":
		equipped_wings = ""
	elif slot_key.begins_with("acc_"):
		var idx: int = int(slot_key.replace("acc_", ""))
		if idx >= 0 and idx < equipped_accs.size():
			equipped_accs[idx] = ""
	Sfx.play_ui_click()
	equipment_changed.emit()
	state_changed.emit()
	save_game()

func get_next_acc_unlock_cost() -> float:
	if acc_slots_unlocked >= IncData.ACC_UNLOCK_COSTS.size():
		return -1.0
	return round(IncData.ACC_UNLOCK_COSTS[acc_slots_unlocked] * get_price_multiplier())

func buy_acc_slot() -> bool:
	var cost: float = get_next_acc_unlock_cost()
	if cost < 0.0 or feathers < cost:
		return false
	feathers -= cost
	acc_slots_unlocked += 1
	while equipped_accs.size() < acc_slots_unlocked:
		equipped_accs.append("")
	Sfx.play_jackpot()
	equipment_changed.emit()
	state_changed.emit()
	save_game()
	return true

## ============================================================================
## 🎯 핵심: 1회 빵 투척 → 보스 방해 판정 → 42종 장비 좌→우 순차 발동(Cascade)!
## ============================================================================
func begin_throw() -> bool:
	if phase != Phase.THROWING or throws_left <= 0:
		return false
	throws_left -= 1
	throws_used_today += 1
	phase = Phase.RESOLVING
	phase_changed.emit(phase)
	state_changed.emit()
	return true

func resolve_throw_impact(hit_hotspot: Dictionary, caught_by_inspector: bool = false) -> Dictionary:
	var is_first_throw: bool = (throws_used_today == 1)
	var is_last_throw: bool = (throws_left == 0)
	var hit_spot: bool = not hit_hotspot.is_empty() and not caught_by_inspector
	var spot_id: String = str(hit_hotspot.get("id", "")) if hit_spot else ""
	var prev_streak: int = hotspot_streak
	var boss_rule: String = get_boss_rule()
	var shield_recover: float = float(get_meta_lv("meta_boss_shield")) * 0.22

	if hit_spot:
		hotspot_streak += 1
	else:
		hotspot_streak = 0

	var tier: Dictionary = IncData.BREAD_TIERS[clampi(bread_tier, 0, IncData.BREAD_TIERS.size() - 1)]
	var bread_base: float = float(tier["base_pigeons"])
	var bread_cnt: int = get_bread_count_per_throw()
	var mitosis_lv: int = int(upgrade_levels.get("mitosis", 0))
	var hype_lv: int = int(upgrade_levels.get("gugudan_hype", 0))
	var spot_lv: int = int(upgrade_levels.get("hotspot_luck", 0))
	var meta_mult: float = pow(1.35, float(get_meta_lv("meta_pigeon_mult")))

	var base_gain: float = bread_base * float(bread_cnt) * pow(1.55, float(mitosis_lv)) * pow(1.85, float(hype_lv)) * meta_mult
	var current_val: float = base_gain
	var feather_mult: float = float(tier["feather_mult"]) * (1.0 + float(get_meta_lv("meta_start_feathers")) * 0.20)
	var fever_gain: float = (22.0 if hit_spot else 14.0) * (1.0 + float(get_meta_lv("meta_fever_start")) * 0.25)

	var steps: Array[Dictionary] = []
	steps.append({
		"slot_key": "bread", "icon": "🥐",
		"label": "%s ×%d개" % [str(tier["short"]), bread_cnt],
		"mult_text": "+%s" % IncData.format_korean(base_gain),
		"running_total": current_val, "color": "#ffd166", "jackpot": false,
	})

	# === 🏛️ 구청장 보스 방해 규칙 판정! ===
	var weather_immune: bool = has_equip("windbreaker_han") or has_equip("umbrella_broken")
	if caught_by_inspector:
		var pen: float = minf(0.85, 0.22 + shield_recover)
		current_val *= pen
		steps.append({"slot_key": "boss", "icon": "👮", "label": "단속반 빵 압수!!", "mult_text": "×%.2f" % pen, "running_total": current_val, "color": "#ff595e", "jackpot": false})
	if (boss_rule == "ultrasound" and throws_used_today <= 2) or (boss_rule == "final_boss" and throws_used_today == 1):
		if not has_equip("umbrella_broken"):
			var pen: float = minf(0.92, 0.50 + shield_recover)
			current_val *= pen
			steps.append({"slot_key": "boss", "icon": "🔊", "label": "퇴치 초음파 간섭!", "mult_text": "×%.2f" % pen, "running_total": current_val, "color": "#ff595e", "jackpot": false})
	if boss_rule == "rain" and not hit_spot and not caught_by_inspector and not weather_immune:
		var pen: float = minf(0.85, 0.35 + shield_recover)
		current_val *= pen
		steps.append({"slot_key": "boss", "icon": "🌧️", "label": "빗물에 빵 눅눅해짐!", "mult_text": "×%.2f" % pen, "running_total": current_val, "color": "#4cc9f0", "jackpot": false})

	# === 🎯 명당 / 🛵 배달 오토바이 적중 판정! ===
	if hit_spot:
		var spot_mult: float = float(hit_hotspot["mult"]) * (1.0 + float(spot_lv) * 0.22)
		if spot_id == "delivery_scooter":
			spot_mult += float(get_meta_lv("meta_scooter_freq")) * 1.5
		current_val *= spot_mult
		feather_mult *= float(hit_hotspot["feather_mult"])
		steps.append({
			"slot_key": "hotspot", "icon": str(hit_hotspot["icon"]),
			"label": "%s 명중!!" % str(hit_hotspot["name"]),
			"mult_text": "×%.1f" % spot_mult,
			"running_total": current_val, "color": "#4cc9f0",
			"jackpot": (spot_id == "golden_rat" or spot_id == "delivery_scooter"),
		})
		if spot_id == "citizen":
			current_val *= 1.35
			steps.append({"slot_key": "hotspot", "icon": "🥖", "label": "시민이 소금빵 드랍!", "mult_text": "×1.35", "running_total": current_val, "color": "#2ec4b6", "jackpot": false})
		if hotspot_streak >= 2:
			var cm: float = 1.0 + float(hotspot_streak - 1) * 0.26
			current_val *= cm
			steps.append({"slot_key": "combo", "icon": "⚡", "label": "%d연속 명당 콤보!" % hotspot_streak, "mult_text": "×%.2f" % cm, "running_total": current_val, "color": "#c77dff", "jackpot": false})
		if (spot_id == "golden_rat" and randf() < 0.45) or (spot_id == "delivery_scooter" and randf() < 0.35):
			pending_loot_box = true

	# === 🎒 42종 장착 장비 좌→우 순차 발동! ===
	var equipped_list: Array[Dictionary] = get_equipped_entries_ordered()
	var total_equip_cnt: int = equipped_list.size()
	var instant_fever_triggered: bool = false
	var extra_throw_refill: bool = false
	var block_fever: bool = has_equip("cursed_heavy_brick")

	for entry in equipped_list:
		var sk: String = str(entry["slot_key"])
		var eid: String = str(entry["id"])
		var item: Dictionary = IncData.get_equip_item(eid)
		var ic: String = str(item["icon"])
		var nm: String = str(item["name"])
		var is_cursed: bool = bool(item.get("cursed", false))
		var base_col: String = "#c77dff" if is_cursed else "#ffd166"

		match eid:
			# --- 모자 10종 ---
			"saltbread_beret":
				var m: float = 1.85 * (1.5 if hit_spot else 1.0)
				current_val *= m
				steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×%.2f" % m, "running_total": current_val, "color": base_col, "jackpot": false})
			"newspaper_hat":
				current_val *= 1.55
				feather_mult *= 1.25
				steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×1.55", "running_total": current_val, "color": base_col, "jackpot": false})
			"beanie_hongdae":
				if hotspot_streak >= 2:
					current_val *= 2.2
					steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×2.2", "running_total": current_val, "color": "#c77dff", "jackpot": false})
			"hongdae_shades":
				if not block_fever and not fever_active and randf() < 0.32:
					instant_fever_triggered = true
					fever_active = true
					fever_throws_left = 3
					fever_gauge = 100.0
					steps.append({"slot_key": sk, "icon": ic, "label": "즉시 피버 폭발!", "mult_text": "🔥ON!", "running_total": current_val, "color": "#ff595e", "jackpot": true})
				if fever_active:
					current_val *= 2.1
					steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×2.1", "running_total": current_val, "color": "#ff595e", "jackpot": false})
			"baker_toque":
				var m: float = pow(1.45, float(bread_tier + 1))
				current_val *= m
				steps.append({"slot_key": sk, "icon": ic, "label": "빵등급 ×%d" % (bread_tier + 1), "mult_text": "×%.2f" % m, "running_total": current_val, "color": base_col, "jackpot": m >= 3.0})
			"protest_headband":
				if current_day == get_max_days():
					current_val *= 3.2
					steps.append({"slot_key": sk, "icon": ic, "label": "D-Day 투쟁 머리띠!", "mult_text": "×3.2", "running_total": current_val, "color": "#ff595e", "jackpot": true})
			"delivery_helmet":
				if hit_spot:
					var m: float = 4.0 if spot_id == "delivery_scooter" else 1.9
					current_val *= m
					steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×%.1f" % m, "running_total": current_val, "color": "#ff9f1c", "jackpot": m >= 3.5})
			"bottlecap_crown":
				var m: float = pow(1.38, float(maxi(1, total_equip_cnt)))
				current_val *= m
				steps.append({"slot_key": sk, "icon": ic, "label": "왕관(%d장비)" % total_equip_cnt, "mult_text": "×%.2f" % m, "running_total": current_val, "color": "#ffd166", "jackpot": m >= 3.0})
			"cursed_buldak_cap":
				var m: float = 4.6 if hit_spot else 0.25
				current_val *= m
				steps.append({"slot_key": sk, "icon": ic, "label": "불닭 폭딜!" if hit_spot else "불닭 매워(미스)!", "mult_text": "×%.2f" % m, "running_total": current_val, "color": "#ff595e" if not hit_spot else "#c77dff", "jackpot": hit_spot})
			"cursed_mayor_plate":
				current_val *= 4.8
				steps.append({"slot_key": sk, "icon": ic, "label": "훔친 구청장 명패!!", "mult_text": "×4.8", "running_total": current_val, "color": "#c77dff", "jackpot": true})

			# --- 상의 10종 ---
			"gray_hoodie":
				current_val *= 1.5
				fever_gain *= 1.25
				steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×1.5", "running_total": current_val, "color": base_col, "jackpot": false})
			"gugudan_vest":
				var m: float = 3.8 if is_last_throw else 1.4
				current_val *= m
				steps.append({"slot_key": sk, "icon": ic, "label": "막빵 조끼 폭발!" if is_last_throw else nm, "mult_text": "×%.1f" % m, "running_total": current_val, "color": "#ff6b6b", "jackpot": is_last_throw})
			"bakery_apron":
				fever_gain *= 1.65
				if fever_active:
					current_val *= 2.5
					steps.append({"slot_key": sk, "icon": ic, "label": "피버 앞치마!", "mult_text": "×2.5", "running_total": current_val, "color": "#f4a261", "jackpot": false})
			"windbreaker_han":
				current_val *= 2.0
				steps.append({"slot_key": sk, "icon": ic, "label": "방풍 바람막이!", "mult_text": "×2.0", "running_total": current_val, "color": "#4cc9f0", "jackpot": false})
			"pigeon_feather_coat":
				feather_mult *= 2.4
				if feathers >= 1000.0:
					current_val *= 2.6
					steps.append({"slot_key": sk, "icon": ic, "label": "깃털 부자 롱패딩!", "mult_text": "×2.6", "running_total": current_val, "color": "#ffd166", "jackpot": true})
			"protest_vest":
				var m: float = 1.0 + 0.45 * float(current_stage + 1)
				current_val *= m
				steps.append({"slot_key": sk, "icon": ic, "label": "%d구역 행동대장!" % (current_stage + 1), "mult_text": "×%.2f" % m, "running_total": current_val, "color": "#ff595e", "jackpot": m >= 3.0})
			"chicken_coat":
				if hit_spot:
					var m: float = 2.6 * (2.5 if (spot_id == "golden_rat" or spot_id == "cat_boss" or spot_id == "delivery_scooter") else 1.0)
					current_val *= m
					steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×%.1f" % m, "running_total": current_val, "color": "#ffd166", "jackpot": m >= 5.0})
			"tuxedo_mayor":
				var m: float = 5.2 if fever_active else 2.8
				current_val *= m
				steps.append({"slot_key": sk, "icon": ic, "label": "취임식 턱시도!", "mult_text": "×%.1f" % m, "running_total": current_val, "color": "#ffd166", "jackpot": fever_active})
			"cursed_late_slipper":
				var m: float = 9.5 if is_last_throw else 0.65
				current_val *= m
				steps.append({"slot_key": sk, "icon": ic, "label": "막빵 원펀치!!" if is_last_throw else "지각 잠옷(감소)", "mult_text": "×%.2f" % m, "running_total": current_val, "color": "#c77dff", "jackpot": is_last_throw})
			"cursed_glass_hoodie":
				if hotspot_streak >= 3:
					current_val *= 6.2
					steps.append({"slot_key": sk, "icon": ic, "label": "유리멘탈 3콤보 폭딜!!", "mult_text": "×6.2", "running_total": current_val, "color": "#c77dff", "jackpot": true})
				elif prev_streak > 0 and hotspot_streak == 0:
					current_val *= 0.3
					steps.append({"slot_key": sk, "icon": ic, "label": "유리멘탈 깨짐!!", "mult_text": "×0.3", "running_total": current_val, "color": "#ff595e", "jackpot": false})

			# --- 등·가방 10종 ---
			"convenience_bag":
				current_val *= 1.35
				steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×1.35", "running_total": current_val, "color": base_col, "jackpot": false})
			"rocket_backpack":
				current_val *= 1.5
				steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×1.5", "running_total": current_val, "color": "#4cc9f0", "jackpot": false})
			"firework_pack":
				if hit_spot:
					current_val *= 2.5
					fever_gain += 30.0
					steps.append({"slot_key": sk, "icon": ic, "label": "연쇄 폭죽!", "mult_text": "×2.5", "running_total": current_val, "color": "#ff595e", "jackpot": true})
			"ramen_cooler":
				var m: float = 2.3 if current_day >= 2 else 1.75
				current_val *= m
				steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×%.2f" % m, "running_total": current_val, "color": "#f4a261", "jackpot": false})
			"umbrella_broken":
				if hit_spot:
					current_val *= 1.9
					steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×1.9", "running_total": current_val, "color": "#4cc9f0", "jackpot": false})
			"pigeon_carrier":
				var m: float = 1.0 + 0.45 * float(throws_used_today)
				current_val *= m
				steps.append({"slot_key": sk, "icon": ic, "label": "둥지 %d회차!" % throws_used_today, "mult_text": "×%.2f" % m, "running_total": current_val, "color": "#4cc9f0", "jackpot": m >= 2.8})
			"busking_guitar":
				if hotspot_streak >= 1:
					var m: float = pow(1.62, float(hotspot_streak))
					current_val *= m
					steps.append({"slot_key": sk, "icon": ic, "label": "기타 %d연주!" % hotspot_streak, "mult_text": "×%.2f" % m, "running_total": current_val, "color": "#c77dff", "jackpot": hotspot_streak >= 3})
			"golden_wings":
				current_val *= 3.4
				if randf() < 0.25:
					extra_throw_refill = true
					steps.append({"slot_key": sk, "icon": ic, "label": "황금날개 빵 +1 리필!!", "mult_text": "×3.4 & +1빵!", "running_total": current_val, "color": "#ffd166", "jackpot": true})
				else:
					steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×3.4", "running_total": current_val, "color": "#ffd166", "jackpot": true})
			"cursed_hole_bag":
				current_val *= 3.9
				steps.append({"slot_key": sk, "icon": ic, "label": "구멍 봉투 농축!!", "mult_text": "×3.9", "running_total": current_val, "color": "#c77dff", "jackpot": true})
			"cursed_heavy_brick":
				current_val *= 4.3
				steps.append({"slot_key": sk, "icon": ic, "label": "벽돌 배낭 폭격!!", "mult_text": "×4.3", "running_total": current_val, "color": "#c77dff", "jackpot": true})

			# --- 소지품 12종 ---
			"lucky_coin":
				feather_mult *= 1.5
				if randf() < 0.32:
					current_val *= 4.2
					steps.append({"slot_key": sk, "icon": ic, "label": "500원 대박 잭팟!!", "mult_text": "×4.2", "running_total": current_val, "color": "#ffd166", "jackpot": true})
			"iced_americano":
				if is_first_throw or is_last_throw:
					current_val *= 2.6
					steps.append({"slot_key": sk, "icon": ic, "label": "아아 카페인 부스트!", "mult_text": "×2.6", "running_total": current_val, "color": "#4cc9f0", "jackpot": true})
			"used_megaphone":
				current_val *= 1.45
				steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×1.45", "running_total": current_val, "color": "#4cc9f0", "jackpot": false})
			"gold_magnet":
				if hit_spot:
					current_val *= 2.0
					steps.append({"slot_key": sk, "icon": ic, "label": "자석 명당 흡입!", "mult_text": "×2.0", "running_total": current_val, "color": "#ffd166", "jackpot": false})
			"subway_card":
				current_val *= 1.45
				feather_mult *= 1.4
				steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×1.45", "running_total": current_val, "color": base_col, "jackpot": false})
			"pigeon_whistle":
				if hit_spot:
					current_val *= 2.1
					steps.append({"slot_key": sk, "icon": ic, "label": nm, "mult_text": "×2.1", "running_total": current_val, "color": "#4cc9f0", "jackpot": false})
			"bluetooth_mic":
				if fever_active:
					current_val *= 2.6
					steps.append({"slot_key": sk, "icon": ic, "label": "피버 노래방 떼창!", "mult_text": "×2.6", "running_total": current_val, "color": "#ff595e", "jackpot": true})
			"salt_shaker":
				var m: float = pow(1.28, float(bread_cnt))
				current_val *= m
				steps.append({"slot_key": sk, "icon": ic, "label": "소금통(산탄×%d)" % bread_cnt, "mult_text": "×%.2f" % m, "running_total": current_val, "color": "#f4a261", "jackpot": m >= 2.5})
			"gold_stamp_charm":
				var ac: int = get_active_synergy_count()
				if ac >= 1:
					var m: float = pow(2.1, float(ac))
					current_val *= m
					steps.append({"slot_key": sk, "icon": ic, "label": "도장부적(%d시너지)!!" % ac, "mult_text": "×%.2f" % m, "running_total": current_val, "color": "#ffd166", "jackpot": true})
			"energy_bar":
				current_val *= 2.8
				if not block_fever and not fever_active and randf() < 0.40:
					instant_fever_triggered = true
					fever_active = true
					fever_throws_left = 3
					fever_gauge = 100.0
				steps.append({"slot_key": sk, "icon": ic, "label": "에너지젤 부스터!!", "mult_text": "×2.8", "running_total": current_val, "color": "#ff595e", "jackpot": true})
			"cursed_loan_badge":
				current_val *= 3.7
				steps.append({"slot_key": sk, "icon": ic, "label": "사채 뱃지 폭증!!", "mult_text": "×3.7", "running_total": current_val, "color": "#c77dff", "jackpot": true})
			"cursed_gamble_die":
				var win_d: bool = randf() < 0.50
				var m: float = 6.8 if win_d else 0.35
				current_val *= m
				steps.append({"slot_key": sk, "icon": ic, "label": "야바위 초대박!!" if win_d else "야바위 꽝...", "mult_text": "×%.2f" % m, "running_total": current_val, "color": "#ffd166" if win_d else "#ff595e", "jackpot": win_d})

	if extra_throw_refill:
		throws_left += 1

	# === ⚡ 5대 시너지 발동! ===
	var syn: Dictionary = get_synergy_counts()
	var bread_c: int = int(syn["bread"])
	if bread_c >= 2:
		var m: float = float(IncData.SYNERGY_TAGS["bread"]["mult3"]) if bread_c >= 3 else float(IncData.SYNERGY_TAGS["bread"]["mult2"])
		current_val *= m
		steps.append({"slot_key": "syn_bread", "icon": "🥐", "label": "빵집 단골(%d세트)" % bread_c, "mult_text": "×%.2f" % m, "running_total": current_val, "color": "#f4a261", "jackpot": bread_c >= 3})
	var spot_c: int = int(syn["spot"])
	if spot_c >= 2 and hit_spot:
		var m: float = float(IncData.SYNERGY_TAGS["spot"]["mult3"]) if spot_c >= 3 else float(IncData.SYNERGY_TAGS["spot"]["mult2"])
		current_val *= m
		steps.append({"slot_key": "syn_spot", "icon": "🎯", "label": "명당 헌터(%d세트)" % spot_c, "mult_text": "×%.2f" % m, "running_total": current_val, "color": "#4cc9f0", "jackpot": spot_c >= 3})
	var combo_c: int = int(syn["combo"])
	if combo_c >= 2 and hotspot_streak >= 1:
		var per: float = float(IncData.SYNERGY_TAGS["combo"]["mult3"]) if combo_c >= 3 else float(IncData.SYNERGY_TAGS["combo"]["mult2"])
		var m: float = 1.0 + float(hotspot_streak) * per
		current_val *= m
		steps.append({"slot_key": "syn_combo", "icon": "⚡", "label": "연쇄 콤보(%d세트)" % combo_c, "mult_text": "×%.2f" % m, "running_total": current_val, "color": "#9b5de5", "jackpot": combo_c >= 3})
	var fever_c: int = int(syn["fever"])
	if fever_c >= 2:
		fever_gain *= (1.75 if fever_c >= 3 else 1.35)
		if fever_active:
			var m: float = float(IncData.SYNERGY_TAGS["fever"]["mult3"]) if fever_c >= 3 else float(IncData.SYNERGY_TAGS["fever"]["mult2"])
			current_val *= m
			steps.append({"slot_key": "syn_fever", "icon": "🔥", "label": "홍대 피버(%d세트)" % fever_c, "mult_text": "×%.2f" % m, "running_total": current_val, "color": "#ff595e", "jackpot": fever_c >= 3})
	var gold_c: int = int(syn["gold"])
	if gold_c >= 2:
		feather_mult *= (4.0 if gold_c >= 3 else 2.0)
		var jp_ch: float = 0.40 if gold_c >= 3 else 0.25
		if randf() < jp_ch:
			var jm: float = 4.2 if gold_c >= 3 else 2.6
			current_val *= jm
			steps.append({"slot_key": "syn_gold", "icon": "💰", "label": "황금 거위 대박!!", "mult_text": "×%.1f" % jm, "running_total": current_val, "color": "#ffd166", "jackpot": true})

	# === 🔥 피버 최종 배율 & 갱신 ===
	if fever_active and not block_fever:
		var fm: float = get_fever_mult()
		current_val *= fm
		steps.append({"slot_key": "fever", "icon": "🔥", "label": "홍대 피버 타임!!", "mult_text": "×%.1f" % fm, "running_total": current_val, "color": "#ff595e", "jackpot": true})
		if not instant_fever_triggered:
			fever_throws_left -= 1
			if fever_throws_left <= 0:
				if has_equip("bluetooth_mic") and randf() < 0.25:
					fever_throws_left = 2
				else:
					fever_active = false
					fever_gauge = 0.0
	elif not block_fever:
		fever_gauge = minf(100.0, fever_gauge + fever_gain)
		if fever_gauge >= 100.0:
			fever_active = true
			fever_throws_left = 3
	else:
		fever_active = false
		fever_gauge = 0.0

	var gained_pigeons: float = maxf(1.0, round(current_val))
	var gained_feathers: float = maxf(5.0, round((9.0 + pow(gained_pigeons, 0.50) * 2.15) * feather_mult))

	pigeons += gained_pigeons
	feathers += gained_feathers
	day_pigeons_gained += gained_pigeons
	day_feathers_gained += gained_feathers
	if pigeons > best_pigeons:
		best_pigeons = pigeons

	fever_changed.emit(fever_active, get_fever_progress())
	_check_news()
	save_game()

	var result: Dictionary = {
		"steps": steps, "pigeons_gained": gained_pigeons, "feathers_gained": gained_feathers,
		"hit_hotspot": hit_hotspot, "throws_left": throws_left,
	}
	throw_cascade_ready.emit(result)
	state_changed.emit()
	return result

func finish_throw_cascade() -> void:
	# 1번째 빵 투척 후 피버 & 콤보 HUD 순차 공개!
	if not is_unlocked("fever"):
		unlock_feature("fever", "🔥 빵을 던질수록 [홍대 피버] 게이지가 차오릅니다!")

	if pending_loot_box:
		pending_loot_box = false
		offer_free_loot_box()

	if throws_left <= 0:
		# 💀 사채업자 비둘기 뱃지 저녁 깃털 25% 압수!
		if has_equip("cursed_loan_badge"):
			feathers = floor(feathers * 0.75)
		if current_day >= get_max_days():
			phase = Phase.PROTEST_READY
		else:
			if not is_unlocked("equip"):
				unlock_feature("equip", "🎒 [장착 장비]와 [📖 42종 도감]이 해금되었습니다!")
			roll_shop_offers(false)
			phase = Phase.EVENING_SHOP
	else:
		phase = Phase.THROWING

	phase_changed.emit(phase)
	state_changed.emit()
	save_game()

func start_next_day() -> void:
	if current_day >= get_max_days():
		phase = Phase.PROTEST_READY
		phase_changed.emit(phase)
		return
	current_day += 1
	throws_left = get_max_throws_per_day()
	throws_used_today = 0
	day_pigeons_gained = 0.0
	day_feathers_gained = 0.0
	phase = Phase.THROWING
	if current_day >= 2 and not is_unlocked("scooter"):
		unlock_feature("scooter", "🛵 2일차부터 치킨 배달 오토바이(×6.0) & 황금 쥐가 출현합니다!")
	_roll_daily_wind()
	Sfx.play_coo()
	day_started.emit(current_day, get_max_days())
	phase_changed.emit(phase)
	state_changed.emit()
	save_game()

## ============================================================================
## 🪧 D-Day 마포구청 시위 결산 (승리 → 다음 구역 / 패배 → 정통 로그라이트 민원 도장 정산!)
## ============================================================================
func execute_protest_showdown() -> bool:
	var target: float = get_stage_target()
	var sd: Dictionary = get_stage_def()
	var won: bool = pigeons >= target

	if won:
		var bonus_days: int = maxi(0, get_max_days() - current_day)
		var base_rew: float = float(sd["reward_feathers"])
		var total_rew: float = round(base_rew * (1.0 + 0.25 * float(bonus_days)))
		feathers += total_rew

		# 🏛️ 구역 돌파 민원 도장 적립!
		var stamp_mult: float = 1.0 + float(get_meta_lv("meta_stamp_gain")) * 0.30
		var earned_s: int = int(round(float(int(sd["stamp_reward"])) * stamp_mult))
		stamps += earned_s
		run_stamps_earned += earned_s

		var lm_id: String = str(sd["landmark_id"])
		var lm_name: String = str(sd["landmark_name"])
		if not transformed_landmarks.has(lm_id):
			transformed_landmarks[lm_id] = true
			landmark_transformed.emit(lm_id, lm_name)

		var cleared_idx: int = current_stage
		if cleared_idx + 1 > best_stage_cleared:
			best_stage_cleared = cleared_idx + 1
		current_stage += 1
		unlock_feature("meta", "🏛️ 민원 도장 & [🌳 메타트리] 해금!")
		if current_stage >= 1:
			unlock_feature("boss_rule", "⚠️ 2구역부터 마포구청장의 방해 규칙이 시작됩니다!")

		var summary: Dictionary = {}
		if current_stage >= IncData.PROTEST_STAGES.size() and not endless_mode:
			total_victories += 1
			endless_mode = true
			summary = _build_run_summary(true)
			if not seen_cutscenes.has("ending"):
				seen_cutscenes["ending"] = true
				cutscene_requested.emit("ending")

		current_day = 1
		throws_left = get_max_throws_per_day()
		throws_used_today = 0
		day_pigeons_gained = 0.0
		day_feathers_gained = 0.0
		roll_shop_offers(false)
		_roll_daily_wind()
		phase = Phase.THROWING

		Sfx.play_boss_break()
		meta_changed.emit()
		protest_resolved.emit(true, cleared_idx, total_rew, summary)
		stage_changed.emit(current_stage)
		offer_free_loot_box()
	else:
		# 💀 정통 로그라이트 패배 → 런 종료! 민원 도장 정산 후 영구 메타 스킬트리로!
		var stamp_mult: float = 1.0 + float(get_meta_lv("meta_stamp_gain")) * 0.30
		var progress_ratio: float = clampf(pigeons / maxf(1.0, target), 0.0, 1.0)
		var consolation_stamps: int = maxi(8, int(round((10.0 + float(current_stage) * 14.0 + progress_ratio * 15.0) * stamp_mult)))
		stamps += consolation_stamps
		run_stamps_earned += consolation_stamps
		last_run_summary = _build_run_summary(false)
		phase = Phase.META_HUB
		unlock_feature("meta", "")
		Sfx.play_citizen_yelp()
		meta_changed.emit()
		protest_resolved.emit(false, current_stage, 0.0, last_run_summary)

	day_started.emit(current_day, get_max_days())
	phase_changed.emit(phase)
	state_changed.emit()
	save_game()
	return won

func _build_run_summary(victory: bool) -> Dictionary:
	return {
		"victory": victory,
		"run_number": run_number,
		"stages_cleared": current_stage,
		"pigeons": pigeons,
		"stamps_earned": run_stamps_earned,
		"new_discoveries": run_new_discoveries,
	}

## 🔄 새 로그라이트 런 출격! (영구 메타 스킬 & 도감 효과 적용!)
func start_new_run() -> void:
	run_number += 1
	if run_number >= 2:
		for k in unlocked.keys():
			unlocked[k] = true
	pigeons = 5.0
	feathers = 30.0 + float(get_meta_lv("meta_start_feathers")) * 40.0
	bread_tier = 0
	for k in upgrade_levels.keys():
		upgrade_levels[k] = 0
	current_stage = 0
	current_day = 1
	endless_mode = false
	hotspot_streak = 0
	fever_gauge = 0.0
	fever_active = false
	fever_throws_left = 0
	equipped_hat = ""
	equipped_top = ""
	equipped_wings = ""
	acc_slots_unlocked = clampi(1 + get_meta_lv("meta_start_acc"), 1, 3)
	equipped_accs.clear()
	for _i in range(acc_slots_unlocked):
		equipped_accs.append("")
	throws_left = get_max_throws_per_day()
	throws_used_today = 0
	day_pigeons_gained = 0.0
	day_feathers_gained = 0.0
	run_new_discoveries = 0
	run_stamps_earned = 0
	transformed_landmarks.clear()
	pending_loot_box = false
	phase = Phase.THROWING
	roll_shop_offers(false)
	_roll_daily_wind()
	_check_news()

	Sfx.play_charge()
	stage_changed.emit(current_stage)
	day_started.emit(current_day, get_max_days())
	equipment_changed.emit()
	fever_changed.emit(false, 0.0)
	phase_changed.emit(phase)
	state_changed.emit()
	save_game()

func buy_meta_skill(skill_id: String) -> bool:
	var sk: Dictionary = IncData.get_meta_skill(skill_id)
	if sk.is_empty():
		return false
	var lv: int = get_meta_lv(skill_id)
	if lv >= int(sk["max_lv"]):
		return false
	var cost: int = IncData.get_meta_skill_cost(sk, lv)
	if stamps < cost:
		return false
	stamps -= cost
	meta_levels[skill_id] = lv + 1
	Sfx.play_jackpot()
	meta_changed.emit()
	state_changed.emit()
	save_game()
	return true

## ============================================================================
## 🛍️ 당근마켓 상점 (42종 가중치 롤링 + 저주/전설 풀 메타 반영!)
## ============================================================================
func get_reroll_cost() -> float:
	return round(IncData.BASE_REROLL_COST * pow(1.35, float(shop_reroll_count)) * get_price_multiplier())

func roll_shop_offers(charge_cost: bool = true) -> bool:
	if charge_cost:
		var c: float = get_reroll_cost()
		if feathers < c:
			return false
		feathers -= c
		shop_reroll_count += 1
		Sfx.play_ui_click()
	else:
		shop_reroll_count = 0

	var owned: Array[String] = get_all_equipped_ids()
	var offer_cnt: int = get_shop_offer_count()
	shop_offers.clear()
	var picked: Dictionary = {}

	for _i in range(offer_cnt):
		var chosen: String = _pick_weighted_shop_item(owned, picked)
		if chosen != "":
			picked[chosen] = true
			shop_offers.append(chosen)
	state_changed.emit()
	return true

func _pick_weighted_shop_item(owned: Array[String], picked: Dictionary) -> String:
	var leg_bonus: float = 1.0 + float(get_meta_lv("meta_legend_pool")) * 0.75 + float(current_stage) * 0.35
	var pool: Array[Dictionary] = []
	var total_w: float = 0.0
	for item in IncData.EQUIP_ITEMS:
		var iid: String = str(item["id"])
		if owned.has(iid) or picked.has(iid):
			continue
		var rar: String = str(item["rarity"])
		var w: float = 32.0
		match rar:
			"일반": w = 34.0
			"고급": w = 30.0
			"희귀": w = 22.0 + float(current_stage) * 3.0
			"저주": w = 10.0 * leg_bonus
			"전설": w = 6.0 * leg_bonus
		pool.append({"id": iid, "w": w})
		total_w += w
	if pool.is_empty():
		return ""
	var r: float = randf() * total_w
	var acc: float = 0.0
	for p in pool:
		acc += float(p["w"])
		if r <= acc:
			return str(p["id"])
	return str(pool[0]["id"])

func buy_shop_equip(offer_idx: int) -> bool:
	if offer_idx < 0 or offer_idx >= shop_offers.size():
		return false
	var iid: String = shop_offers[offer_idx]
	if iid == "":
		return false
	var item: Dictionary = IncData.get_equip_item(iid)
	if item.is_empty():
		return false
	var cost: float = round(float(item["cost"]) * get_price_multiplier())
	if feathers < cost:
		return false
	feathers -= cost
	shop_offers[offer_idx] = ""
	equip_item(iid)
	return true

func offer_free_loot_box() -> void:
	var owned: Array[String] = get_all_equipped_ids()
	var picked: Dictionary = {}
	var picks: Array = []
	for _i in range(3):
		var cid: String = _pick_weighted_shop_item(owned, picked)
		if cid != "":
			picked[cid] = true
			picks.append(cid)
	if not picks.is_empty():
		loot_box_offered.emit(picks)

func buy_bread_tier() -> bool:
	var next_t: int = bread_tier + 1
	if next_t >= IncData.BREAD_TIERS.size():
		return false
	var cost: float = round(float(IncData.BREAD_TIERS[next_t]["cost"]) * get_price_multiplier())
	if feathers < cost:
		return false
	feathers -= cost
	bread_tier = next_t
	Sfx.play_jackpot()
	state_changed.emit()
	save_game()
	return true

func buy_upgrade(upg_id: String) -> bool:
	for upg in IncData.SHOP_UPGRADES:
		if str(upg["id"]) == upg_id:
			var lv: int = int(upgrade_levels.get(upg_id, 0))
			if lv >= int(upg["max_level"]):
				return false
			var cost: float = IncData.get_upgrade_cost(upg, lv, get_price_multiplier())
			if feathers < cost:
				return false
			feathers -= cost
			upgrade_levels[upg_id] = lv + 1
			Sfx.play_absorb(lv + 2)
			state_changed.emit()
			save_game()
			return true
	return false

func _check_news() -> void:
	var best_idx: int = 0
	for i in range(IncData.NEWS_MILESTONES.size()):
		if pigeons >= float(IncData.NEWS_MILESTONES[i]["pigeons"]):
			best_idx = i
	if best_idx != last_news_idx:
		last_news_idx = best_idx
		news_changed.emit(str(IncData.NEWS_MILESTONES[best_idx]["text"]))

## ============================================================================
## 💾 저장 / 불러오기 / 전체 초기화
## ============================================================================
func save_game() -> void:
	var data: Dictionary = {
		"stamps": stamps, "run_number": run_number, "best_pigeons": best_pigeons,
		"best_stage_cleared": best_stage_cleared, "total_victories": total_victories,
		"meta_levels": meta_levels, "discovered_items": discovered_items, "seen_cutscenes": seen_cutscenes,
		"phase": phase, "pigeons": pigeons, "feathers": feathers, "bread_tier": bread_tier,
		"upgrade_levels": upgrade_levels, "current_stage": current_stage, "current_day": current_day,
		"throws_left": throws_left, "throws_used_today": throws_used_today, "endless_mode": endless_mode,
		"hotspot_streak": hotspot_streak, "fever_gauge": fever_gauge, "fever_active": fever_active,
		"fever_throws_left": fever_throws_left, "equipped_hat": equipped_hat, "equipped_top": equipped_top,
		"equipped_wings": equipped_wings, "equipped_accs": equipped_accs, "acc_slots_unlocked": acc_slots_unlocked,
		"shop_offers": shop_offers, "transformed_landmarks": transformed_landmarks,
		"run_stamps_earned": run_stamps_earned, "run_new_discoveries": run_new_discoveries,
		"unlocked": unlocked,
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	has_saved_progress = true
	var d: Dictionary = parsed
	stamps = int(d.get("stamps", 0))
	run_number = int(d.get("run_number", 1))
	best_pigeons = float(d.get("best_pigeons", 5.0))
	best_stage_cleared = int(d.get("best_stage_cleared", 0))
	total_victories = int(d.get("total_victories", 0))
	if typeof(d.get("meta_levels", null)) == TYPE_DICTIONARY:
		var ml: Dictionary = d["meta_levels"]
		for k in meta_levels.keys():
			meta_levels[k] = int(ml.get(k, 0))
	if typeof(d.get("discovered_items", null)) == TYPE_DICTIONARY:
		discovered_items = d["discovered_items"]
	if typeof(d.get("seen_cutscenes", null)) == TYPE_DICTIONARY:
		seen_cutscenes = d["seen_cutscenes"]

	pigeons = float(d.get("pigeons", 5.0))
	feathers = float(d.get("feathers", 30.0))
	bread_tier = int(d.get("bread_tier", 0))
	if typeof(d.get("upgrade_levels", null)) == TYPE_DICTIONARY:
		var ul: Dictionary = d["upgrade_levels"]
		for k in upgrade_levels.keys():
			upgrade_levels[k] = int(ul.get(k, 0))
	current_stage = clampi(int(d.get("current_stage", 0)), 0, IncData.PROTEST_STAGES.size())
	current_day = clampi(int(d.get("current_day", 1)), 1, 3)
	throws_left = maxi(0, int(d.get("throws_left", 5)))
	throws_used_today = maxi(0, int(d.get("throws_used_today", 0)))
	endless_mode = bool(d.get("endless_mode", false))
	hotspot_streak = int(d.get("hotspot_streak", 0))
	fever_gauge = float(d.get("fever_gauge", 0.0))
	fever_active = bool(d.get("fever_active", false))
	fever_throws_left = int(d.get("fever_throws_left", 0))
	equipped_hat = str(d.get("equipped_hat", ""))
	equipped_top = str(d.get("equipped_top", ""))
	equipped_wings = str(d.get("equipped_wings", ""))
	acc_slots_unlocked = clampi(int(d.get("acc_slots_unlocked", 1)), 1, 3)
	equipped_accs.clear()
	var sa: Variant = d.get("equipped_accs", [""])
	if typeof(sa) == TYPE_ARRAY:
		for v in sa:
			equipped_accs.append(str(v))
	while equipped_accs.size() < acc_slots_unlocked:
		equipped_accs.append("")
	shop_offers.clear()
	var so: Variant = d.get("shop_offers", [])
	if typeof(so) == TYPE_ARRAY:
		for v in so:
			shop_offers.append(str(v))
	if typeof(d.get("transformed_landmarks", null)) == TYPE_DICTIONARY:
		transformed_landmarks = d["transformed_landmarks"]
	run_stamps_earned = int(d.get("run_stamps_earned", 0))
	run_new_discoveries = int(d.get("run_new_discoveries", 0))
	if typeof(d.get("unlocked", null)) == TYPE_DICTIONARY:
		var su: Dictionary = d["unlocked"]
		for k in unlocked.keys():
			unlocked[k] = bool(su.get(k, false))
	elif run_number >= 2 or current_stage >= 1 or stamps > 0:
		for k in unlocked.keys():
			unlocked[k] = true

	var lp: int = int(d.get("phase", Phase.THROWING))
	phase = Phase.THROWING if lp == Phase.RESOLVING else lp
	if phase == Phase.THROWING and throws_left <= 0:
		phase = Phase.PROTEST_READY if current_day >= get_max_days() else Phase.EVENING_SHOP

func reset_all_save(play_pickup: bool = false) -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	stamps = 0
	run_number = 0
	best_pigeons = 5.0
	best_stage_cleared = 0
	total_victories = 0
	for k in meta_levels.keys():
		meta_levels[k] = 0
	discovered_items.clear()
	seen_cutscenes.clear()
	has_saved_progress = false
	for k in unlocked.keys():
		unlocked[k] = false
	start_new_run()
	if play_pickup:
		title_active = true
		title_transitioning = false
		intro_throw_pending = true
		begin_title_pickup(true)
	else:
		title_active = false
		title_transitioning = false
		intro_throw_pending = false
		seen_cutscenes["intro"] = true
	meta_changed.emit()
