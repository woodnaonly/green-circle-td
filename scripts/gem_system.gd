extends Node

signal gems_updated

const SLOT_EFFICACY: Array[float] = [1.0, 0.60]

const BONUS_CAPS: Dictionary = {
	"dmg_pct": 0.35,
	"spd_pct": 0.24,
	"crit_rate": 0.22,
	"crit_dmg": 0.45,
	"boss_dmg": 0.25,
	"mythic_dmg": 0.28,
	"armor_pen": 6.0,
	"bounty_pct": 0.20,
	"range_pct": 0.25,
	"frost_freeze": 0.30,
	"cannon_stun": 0.28,
	"frost_slow": 0.25,
	"lightning_chain": 6.0,
	"archer_crit": 0.30,
	"archer_multishot": 0.45,
	"cannon_splash": 0.45,
	"poison_dot": 0.60
}

const TOWER_ORDER: Array[String] = ["archer", "frost", "poison", "cannon", "lightning", "aura"]

const AFFIX_WEIGHTS: Dictionary = {
	"crit_rate": 1.12,
	"aura_buff": 1.12,
	"boss_dmg": 1.10,
	"mythic_dmg": 1.10,
	"armor_pen": 1.08,
	"archer_multishot": 1.08,
	"spd_pct": 1.06,
	"crit_dmg": 1.06,
	"archer_crit": 1.06,
	"poison_dot": 1.06,
	"lightning_chain": 1.06,
	"cannon_splash": 1.02,
	"frost_freeze": 1.02,
	"cannon_stun": 1.00,
	"archer_dmg": 1.00,
	"frost_dmg": 1.00,
	"poison_dmg": 1.00,
	"cannon_dmg": 1.00,
	"lightning_dmg": 1.00,
	"dmg_pct": 0.98,
	"frost_slow": 0.98,
	"bounty_pct": 0.96,
	"aura_range": 0.90,
	"range_pct": 0.86
}

func _eff_crit_sum(raw_map: Dictionary) -> float:
	return float(raw_map.get("crit_rate", 0.0)) + float(raw_map.get("archer_crit", 0.0)) * 0.35

func _affix_weight(af_id: String, crit_rate_sum: float = 0.0) -> float:
	if af_id == "crit_dmg" and crit_rate_sum >= 0.22:
		return 1.12
	return float(AFFIX_WEIGHTS.get(af_id, 1.0))

const RARITY_NAMES: Dictionary = {
	0: {"zh_cn": "普通", "zh_tw": "普通", "en": "Common"},
	1: {"zh_cn": "精良", "zh_tw": "精良", "en": "Rare"},
	2: {"zh_cn": "史诗", "zh_tw": "史詩", "en": "Epic"},
	3: {"zh_cn": "传说", "zh_tw": "傳說", "en": "Legendary"},
	4: {"zh_cn": "神话", "zh_tw": "神話", "en": "Mythic"}
}

const RARITY_COLORS: Array[Color] = [
	Color(0.74, 0.78, 0.82),
	Color(0.3, 0.68, 1.0),
	Color(0.74, 0.36, 0.98),
	Color(1.0, 0.72, 0.18),
	Color(1.0, 0.28, 0.34)
]

const RARITY_CP: Array[int] = [45, 90, 160, 250, 360]

const AFFIX_POOL: Array[Dictionary] = [
	{"id": "dmg_pct", "tower": "all", "base": 0.06, "step": 0.03, "name": "全塔攻击", "name_tw": "全塔攻擊", "name_en": "All Tower DMG"},
	{"id": "spd_pct", "tower": "all", "base": 0.04, "step": 0.025, "name": "全塔攻速", "name_tw": "全塔攻速", "name_en": "All Tower SPD"},
	{"id": "crit_rate", "tower": "all", "base": 0.04, "step": 0.02, "name": "暴击几率", "name_tw": "暴擊機率", "name_en": "Crit Chance"},
	{"id": "crit_dmg", "tower": "all", "base": 0.08, "step": 0.05, "name": "暴击伤害", "name_tw": "暴擊傷害", "name_en": "Crit Damage"},
	{"id": "boss_dmg", "tower": "all", "base": 0.04, "step": 0.03, "name": "首领增伤", "name_tw": "首領增傷", "name_en": "Boss Damage"},
	{"id": "bounty_pct", "tower": "all", "base": 0.04, "step": 0.025, "name": "击杀赏金", "name_tw": "擊殺賞金", "name_en": "Kill Bounty"},
	{"id": "range_pct", "tower": "all", "base": 0.04, "step": 0.03, "name": "攻击射程", "name_tw": "攻擊射程", "name_en": "Attack Range"},
	{"id": "armor_pen", "tower": "all", "base": 1.3, "step": 0.8, "flat": true, "name": "护甲穿透", "name_tw": "護甲穿透", "name_en": "Armor Pierce"},
	{"id": "archer_dmg", "tower": "archer", "base": 0.06, "step": 0.04, "name": "神箭伤害", "name_tw": "神箭傷害", "name_en": "Archer DMG"},
	{"id": "archer_multishot", "tower": "archer", "base": 0.08, "step": 0.06, "name": "神箭连射率", "name_tw": "神箭連射率", "name_en": "Archer Multishot"},
	{"id": "archer_crit", "tower": "archer", "base": 0.06, "step": 0.04, "name": "神箭致命", "name_tw": "神箭致命", "name_en": "Archer Crit"},
	{"id": "frost_dmg", "tower": "frost", "base": 0.06, "step": 0.04, "name": "寒冰伤害", "name_tw": "寒冰傷害", "name_en": "Frost DMG"},
	{"id": "frost_slow", "tower": "frost", "base": 0.05, "step": 0.035, "name": "寒冰减速强度", "name_tw": "寒冰減速強度", "name_en": "Frost Slow"},
	{"id": "frost_freeze", "tower": "frost", "base": 0.04, "step": 0.035, "name": "寒冰冻结率", "name_tw": "寒冰凍結率", "name_en": "Freeze Chance"},
	{"id": "poison_dmg", "tower": "poison", "base": 0.06, "step": 0.04, "name": "剧毒伤害", "name_tw": "劇毒傷害", "name_en": "Poison DMG"},
	{"id": "poison_dot", "tower": "poison", "base": 0.10, "step": 0.07, "name": "毒伤持续加成", "name_tw": "毒傷持續加成", "name_en": "Poison DoT"},
	{"id": "cannon_dmg", "tower": "cannon", "base": 0.06, "step": 0.04, "name": "重炮伤害", "name_tw": "重砲傷害", "name_en": "Cannon DMG"},
	{"id": "cannon_splash", "tower": "cannon", "base": 0.08, "step": 0.055, "name": "重炮溅射范围", "name_tw": "重砲濺射範圍", "name_en": "Cannon Splash"},
	{"id": "cannon_stun", "tower": "cannon", "base": 0.04, "step": 0.035, "name": "重炮震晕率", "name_tw": "重砲震暈率", "name_en": "Cannon Stun"},
	{"id": "lightning_dmg", "tower": "lightning", "base": 0.06, "step": 0.04, "name": "雷霆伤害", "name_tw": "雷霆傷害", "name_en": "Lightning DMG"},
	{"id": "lightning_chain", "tower": "lightning", "base": 1.0, "step": 0.5, "flat": true, "name": "闪电链弹跳", "name_tw": "閃電鏈彈跳", "name_en": "Chain Bounces"},
	{"id": "aura_buff", "tower": "aura", "base": 0.05, "step": 0.035, "name": "战鼓增幅强度", "name_tw": "戰鼓增幅強度", "name_en": "Aura Buff"},
	{"id": "aura_range", "tower": "aura", "base": 0.08, "step": 0.05, "name": "战鼓光环范围", "name_tw": "戰鼓光環範圍", "name_en": "Aura Radius"},
	{"id": "mythic_dmg", "tower": "all", "base": 0.06, "step": 0.03, "name": "神话合体塔增伤", "name_tw": "神話合體塔增傷", "name_en": "Mythic Tower DMG"}
]

var inventory: Array[Dictionary] = []
var presets: Dictionary = {
	0: {},
	1: {}
}
var active_preset: int = 0
var next_uid: int = 1
var pity_gold_10: int = 0
var pity_red_40: int = 0

func _ready() -> void:
	_init_empty_presets()

func _init_empty_presets() -> void:
	for p in [0, 1]:
		if not presets.has(p) or typeof(presets[p]) != TYPE_DICTIONARY:
			presets[p] = {}
		var pd: Dictionary = presets[p]
		for tid in TOWER_ORDER:
			if not pd.has(tid) or typeof(pd[tid]) != TYPE_ARRAY:
				pd[tid] = [0, 0]

func is_second_slot_unlocked() -> bool:
	return GameData.is_chapter_cleared(1)

func max_slots_per_tower() -> int:
	return 2 if is_second_slot_unlocked() else 1

# Slot 0 (100% efficacy) = tower-specific mechanism affixes; Slot 1 (60% efficacy, Ch.2 clear) = universal base affixes
func get_affix_slot_type(affix_id: String) -> int:
	var meta: Dictionary = get_affix_meta(affix_id)
	return 1 if str(meta.get("tower", "all")) == "all" else 0

func get_required_slot_for_gem(g: Dictionary) -> int:
	if g.is_empty():
		return 0
	return get_affix_slot_type(str(g.get("affix", "dmg_pct")))

func is_gem_allowed_in_slot(g: Dictionary, slot_idx: int) -> bool:
	if g.is_empty() or slot_idx < 0 or slot_idx > 1:
		return false
	return get_required_slot_for_gem(g) == slot_idx

func can_equip_gem_now(g: Dictionary) -> bool:
	if g.is_empty():
		return false
	return get_required_slot_for_gem(g) < max_slots_per_tower()

func roll_gem(rarity: int = -1, forced_tower: String = "", emit_sig: bool = true, avoid_capped: bool = false, slot_filter: int = -1) -> Dictionary:
	var r: int = rarity
	if r < 0:
		var roll: float = randf()
		if roll < 0.45:
			r = 0
		elif roll < 0.77:
			r = 1
		elif roll < 0.93:
			r = 2
		elif roll < 0.988:
			r = 3
		else:
			r = 4
	r = clampi(r, 0, 4)
	var slot_tower: String = forced_tower if forced_tower != "" else TOWER_ORDER[randi() % TOWER_ORDER.size()]
	var cap_st: Dictionary = get_cap_status() if avoid_capped else {}
	var candidates: Array[Dictionary] = []
	for af in AFFIX_POOL:
		var af_tower: String = str(af["tower"])
		var matches_tower: bool = (af_tower == slot_tower or af_tower == "all")
		if not matches_tower:
			continue
		if slot_filter == 0 and af_tower == "all":
			continue
		if slot_filter == 1 and af_tower != "all":
			continue
		var af_id: String = str(af["id"])
		if avoid_capped and BONUS_CAPS.has(af_id):
			var eff_cand: float = get_slot_efficacy(1 if af_tower == "all" else 0)
			var cand_v: float = (float(af["base"]) + float(af["step"]) * float(r)) * eff_cand
			var rem_v: float = maxf(0.0, float(BONUS_CAPS[af_id]) - float(cap_st.get(af_id, {}).get("raw", 0.0)))
			if rem_v < cand_v * 0.50 - 0.0005:
				continue
		candidates.append(af)
	if candidates.is_empty():
		for af in AFFIX_POOL:
			var af_tower2: String = str(af["tower"])
			if not (af_tower2 == slot_tower or af_tower2 == "all"):
				continue
			if slot_filter == 0 and af_tower2 == "all":
				continue
			if slot_filter == 1 and af_tower2 != "all":
				continue
			candidates.append(af)
	if candidates.is_empty():
		candidates = AFFIX_POOL.duplicate()
	var picked: Dictionary = candidates[randi() % candidates.size()]
	if avoid_capped:
		var roll_crit_sum: float = float(cap_st.get("crit_rate", {}).get("raw", 0.0)) + float(cap_st.get("archer_crit", {}).get("raw", 0.0)) * 0.35
		var total_w: float = 0.0
		for c_af in candidates:
			total_w += maxf(0.25, _affix_weight(str(c_af["id"]), roll_crit_sum))
		var roll_w: float = randf() * maxf(0.001, total_w)
		var acc_w: float = 0.0
		picked = candidates[candidates.size() - 1]
		for c_af in candidates:
			acc_w += maxf(0.25, _affix_weight(str(c_af["id"]), roll_crit_sum))
			if roll_w <= acc_w:
				picked = c_af
				break
	var val: float = float(picked["base"]) + float(picked["step"]) * float(r)
	var gem: Dictionary = {
		"uid": next_uid,
		"rarity": r,
		"tower": slot_tower,
		"affix": str(picked["id"]),
		"val": snappedf(val, 0.001),
		"locked": false
	}
	next_uid += 1
	inventory.append(gem)
	if emit_sig:
		gems_updated.emit()
	return gem

func open_chest(is_gold: bool, count: int = 1) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for i in range(count):
		var r: int = 0
		if is_gold:
			pity_gold_10 += 1
			pity_red_40 += 1
			if pity_red_40 >= 32:
				r = 4
				pity_red_40 = 0
				pity_gold_10 = 0
			elif pity_gold_10 >= 8:
				r = 3
				pity_gold_10 = 0
			else:
				var p: float = randf()
				if p < 0.36:
					r = 1
				elif p < 0.78:
					r = 2
				elif p < 0.955:
					r = 3
					pity_gold_10 = 0
				else:
					r = 4
					pity_red_40 = 0
					pity_gold_10 = 0
		else:
			var ps: float = randf()
			if ps < 0.48:
				r = 0
			elif ps < 0.82:
				r = 1
			elif ps < 0.965:
				r = 2
			else:
				r = 3
		results.append(roll_gem(r, "", false, is_gold))
	if not results.is_empty():
		gems_updated.emit()
	GameData.save_data()
	return results

func get_gem_by_uid(uid: int) -> Dictionary:
	if uid <= 0:
		return {}
	for g in inventory:
		if int(g.get("uid", 0)) == uid:
			return g
	return {}

func toggle_lock(uid: int) -> bool:
	for g in inventory:
		if int(g.get("uid", 0)) == uid:
			var nxt: bool = not bool(g.get("locked", false))
			g["locked"] = nxt
			gems_updated.emit()
			GameData.save_data()
			return nxt
	return false

func is_gem_equipped_in_preset(uid: int, preset_idx: int) -> bool:
	if uid <= 0:
		return false
	var pd: Dictionary = presets.get(preset_idx, {})
	for tid in TOWER_ORDER:
		var arr: Array = pd.get(tid, [0, 0])
		for s in arr:
			if int(s) == uid:
				return true
	return false

func is_gem_equipped_anywhere(uid: int) -> bool:
	return is_gem_equipped_in_preset(uid, 0) or is_gem_equipped_in_preset(uid, 1)

func switch_preset(idx: int) -> void:
	active_preset = clampi(idx, 0, 1)
	gems_updated.emit()
	GameData.save_data()

func equip_gem(uid: int, tower_id: String, slot_idx: int = -1) -> bool:
	var g: Dictionary = get_gem_by_uid(uid)
	if g.is_empty():
		return false
	if str(g.get("tower", "")) != tower_id:
		return false
	var max_s: int = max_slots_per_tower()
	var req_slot: int = get_required_slot_for_gem(g)
	if req_slot >= max_s:
		return false
	if slot_idx >= 0 and slot_idx != req_slot:
		return false
	var pd: Dictionary = presets[active_preset]
	var slots: Array = pd.get(tower_id, [0, 0])
	for tid in TOWER_ORDER:
		var arr: Array = pd.get(tid, [0, 0])
		for si in range(arr.size()):
			if int(arr[si]) == uid:
				arr[si] = 0
	slots[req_slot] = uid
	pd[tower_id] = slots
	gems_updated.emit()
	GameData.save_data()
	return true

func unequip_slot(tower_id: String, slot_idx: int) -> void:
	var pd: Dictionary = presets[active_preset]
	if not pd.has(tower_id):
		return
	var slots: Array = pd[tower_id]
	if slot_idx >= 0 and slot_idx < slots.size():
		slots[slot_idx] = 0
	gems_updated.emit()
	GameData.save_data()

func get_slot_efficacy(slot_idx: int) -> float:
	return SLOT_EFFICACY[clampi(slot_idx, 0, SLOT_EFFICACY.size() - 1)]

func auto_equip_best() -> int:
	var equipped_count: int = 0
	var max_s: int = max_slots_per_tower()
	var pd: Dictionary = presets[active_preset]
	var running_sums: Dictionary = {}
	var used_uids: Dictionary = {}
	var filled_slot: Dictionary = {}
	for tid in TOWER_ORDER:
		pd[tid] = [0, 0]
		for si_init in range(max_s):
			filled_slot["%s_%d" % [tid, si_init]] = false
	var pot_crit_rate: float = 0.0
	var pot_archer_crit: float = 0.0
	for pg in inventory:
		var paf: String = str(pg.get("affix", ""))
		if paf == "crit_rate" and max_s >= 2:
			pot_crit_rate += float(pg.get("val", 0.0)) * get_slot_efficacy(1)
		elif paf == "archer_crit":
			pot_archer_crit += float(pg.get("val", 0.0)) * get_slot_efficacy(0)
	var pot_eff_crit: float = minf(float(BONUS_CAPS.get("crit_rate", 0.22)), pot_crit_rate) + minf(float(BONUS_CAPS.get("archer_crit", 0.30)), pot_archer_crit) * 0.35
	var total_picks: int = TOWER_ORDER.size() * max_s
	for _step in range(total_picks):
		var best_tid: String = ""
		var best_si: int = -1
		var best_g: Dictionary = {}
		var best_score: float = -1.0
		var eff_crit: float = maxf(_eff_crit_sum(running_sums), pot_eff_crit)
		for tid in TOWER_ORDER:
			for cur_si in range(max_s):
				var fkey: String = "%s_%d" % [tid, cur_si]
				if bool(filled_slot.get(fkey, false)):
					continue
				var slot_eff: float = get_slot_efficacy(cur_si)
				var top1_sc: float = -1.0
				var top2_sc: float = 0.0
				var top1_g: Dictionary = {}
				for cand in inventory:
					if str(cand.get("tower", "")) != tid:
						continue
					if not is_gem_allowed_in_slot(cand, cur_si):
						continue
					var cuid: int = int(cand.get("uid", 0))
					if used_uids.has(cuid):
						continue
					var af_id: String = str(cand.get("affix", ""))
					var cval: float = float(cand.get("val", 0.0))
					var eff_cval: float = cval * slot_eff
					var eff_ratio: float = 1.0
					if BONUS_CAPS.has(af_id) and eff_cval > 0.0:
						var cur_s: float = float(running_sums.get(af_id, 0.0))
						var cap_s: float = float(BONUS_CAPS[af_id])
						var marg: float = maxf(0.0, minf(cap_s, cur_s + eff_cval) - cur_s)
						eff_ratio = marg / eff_cval
					var w_mult: float = _affix_weight(af_id, eff_crit)
					var max_v: float = 1.0
					for ap_e in AFFIX_POOL:
						if str(ap_e["id"]) == af_id:
							max_v = maxf(0.01, float(ap_e["base"]) + float(ap_e["step"]) * 4.0)
							break
					var base_score: float = (float(RARITY_CP[clampi(int(cand.get("rarity", 0)), 0, 4)]) * w_mult + clampf(cval / max_v, 0.0, 1.5) * 10.0) * slot_eff
					var score: float = base_score * eff_ratio * (0.88 + 0.12 * eff_ratio)
					if score > top1_sc:
						if top1_sc > 0.0:
							top2_sc = maxf(top2_sc, top1_sc)
						top1_sc = score
						top1_g = cand
					elif score > top2_sc:
						top2_sc = score
				if not top1_g.is_empty():
					var pick_sc: float = top1_sc
					if BONUS_CAPS.has(str(top1_g.get("affix", ""))):
						pick_sc += maxf(0.0, top1_sc - top2_sc) * 0.25
					if pick_sc > best_score:
						best_score = pick_sc
						best_tid = tid
						best_si = cur_si
						best_g = top1_g
		if best_g.is_empty() or best_si < 0:
			break
		var buid: int = int(best_g["uid"])
		used_uids[buid] = true
		(pd[best_tid] as Array)[best_si] = buid
		filled_slot["%s_%d" % [best_tid, best_si]] = true
		var baf: String = str(best_g.get("affix", ""))
		var eff_s: float = get_slot_efficacy(best_si)
		running_sums[baf] = float(running_sums.get(baf, 0.0)) + float(best_g.get("val", 0.0)) * eff_s
		equipped_count += 1
	var cur_cp: int = get_gem_combat_power()
	for tid_sw in TOWER_ORDER:
		var slots_sw: Array = pd.get(tid_sw, [0, 0])
		for si_sw in range(min(max_s, slots_sw.size())):
			var old_u: int = int(slots_sw[si_sw])
			if old_u <= 0:
				continue
			var best_swap_u: int = 0
			var best_swap_cp: int = cur_cp
			for cand_sw in inventory:
				if str(cand_sw.get("tower", "")) != tid_sw or not is_gem_allowed_in_slot(cand_sw, si_sw):
					continue
				var cu_sw: int = int(cand_sw.get("uid", 0))
				if used_uids.has(cu_sw):
					continue
				slots_sw[si_sw] = cu_sw
				var try_cp: int = get_gem_combat_power()
				if try_cp > best_swap_cp:
					best_swap_cp = try_cp
					best_swap_u = cu_sw
			slots_sw[si_sw] = old_u
			if best_swap_u > 0:
				used_uids.erase(old_u)
				used_uids[best_swap_u] = true
				slots_sw[si_sw] = best_swap_u
				cur_cp = best_swap_cp
	gems_updated.emit()
	GameData.save_data()
	return equipped_count

func merge_three_in_one() -> int:
	var merged_total: int = 0
	var changed: bool = true
	while changed:
		changed = false
		var buckets: Dictionary = {}
		for g in inventory:
			var uid: int = int(g.get("uid", 0))
			var r: int = int(g.get("rarity", 0))
			if r >= 4:
				continue
			if bool(g.get("locked", false)) or is_gem_equipped_anywhere(uid):
				continue
			var key: String = "%s_%d" % [str(g.get("tower", "archer")), r]
			if not buckets.has(key):
				buckets[key] = []
			(buckets[key] as Array).append(uid)
		var cap_st: Dictionary = get_cap_status()
		for key in buckets.keys():
			var uids: Array = buckets[key]
			if uids.size() >= 3:
				uids.sort_custom(func (ua, ub) -> bool:
					var ga: Dictionary = get_gem_by_uid(int(ua))
					var gb: Dictionary = get_gem_by_uid(int(ub))
					var afa: String = str(ga.get("affix", ""))
					var afb: String = str(gb.get("affix", ""))
					var sa: int = 2 if bool(cap_st.get(afa, {}).get("capped", false)) else (1 if (BONUS_CAPS.has(afa) and float(cap_st.get(afa, {}).get("raw", 0.0)) + float(ga.get("val", 0.0)) > float(BONUS_CAPS[afa]) + 0.0005) else 0)
					var sb: int = 2 if bool(cap_st.get(afb, {}).get("capped", false)) else (1 if (BONUS_CAPS.has(afb) and float(cap_st.get(afb, {}).get("raw", 0.0)) + float(gb.get("val", 0.0)) > float(BONUS_CAPS[afb]) + 0.0005) else 0)
					if sa != sb:
						return sa > sb
					var cr_sum_m: float = float(cap_st.get("crit_rate", {}).get("raw", 0.0)) + float(cap_st.get("archer_crit", {}).get("raw", 0.0)) * 0.35
					var wa: float = _affix_weight(afa, cr_sum_m)
					var wb: float = _affix_weight(afb, cr_sum_m)
					if not is_equal_approx(wa, wb):
						return wa < wb
					var ma: Dictionary = get_affix_meta(afa)
					var mb: Dictionary = get_affix_meta(afb)
					var na: float = float(ga.get("val", 0.0)) / maxf(0.001, float(ma.get("base", 1.0)) + float(ma.get("step", 0.0)) * 4.0)
					var nb: float = float(gb.get("val", 0.0)) / maxf(0.001, float(mb.get("base", 1.0)) + float(mb.get("step", 0.0)) * 4.0)
					return na < nb
				)
				var first_gem: Dictionary = get_gem_by_uid(int(uids[0]))
				var t_id: String = str(first_gem.get("tower", "archer"))
				var new_r: int = int(first_gem.get("rarity", 0)) + 1
				var to_remove: Array[int] = [int(uids[0]), int(uids[1]), int(uids[2])]
				var next_inv: Array[Dictionary] = []
				for g in inventory:
					if not to_remove.has(int(g.get("uid", 0))):
						next_inv.append(g)
				inventory = next_inv
				roll_gem(new_r, t_id, false, true)
				merged_total += 1
				changed = true
				break
	if merged_total > 0:
		gems_updated.emit()
		GameData.save_data()
	return merged_total

func get_reforge_cost(rarity: int) -> int:
	var costs: Array[int] = [15, 40, 90, 180, 320]
	return costs[clampi(rarity, 0, costs.size() - 1)]

func reforge_gem(uid: int) -> bool:
	var g: Dictionary = get_gem_by_uid(uid)
	if g.is_empty() or bool(g.get("locked", false)):
		return false
	var r: int = int(g.get("rarity", 0))
	var cost: int = get_reforge_cost(r)
	if GameData.stardust < cost:
		return false
	GameData.stardust -= cost
	var t_id: String = str(g.get("tower", "archer"))
	var cur_af: String = str(g.get("affix", ""))
	var prev_af: String = str(g.get("prev_affix", ""))
	var keep_slot_type: int = get_affix_slot_type(cur_af)
	var other_raw: Dictionary = {}
	var pd_rf: Dictionary = presets.get(active_preset, {})
	var max_s_rf: int = max_slots_per_tower()
	for tid_rf in TOWER_ORDER:
		var sl_rf: Array = pd_rf.get(tid_rf, [0, 0])
		for si_rf in range(min(max_s_rf, sl_rf.size())):
			var euid: int = int(sl_rf[si_rf])
			if euid <= 0 or euid == uid:
				continue
			var eg: Dictionary = get_gem_by_uid(euid)
			if not eg.is_empty() and is_gem_allowed_in_slot(eg, si_rf):
				var eaf: String = str(eg.get("affix", ""))
				if BONUS_CAPS.has(eaf):
					var eff_rf: float = SLOT_EFFICACY[mini(si_rf, SLOT_EFFICACY.size() - 1)]
					other_raw[eaf] = float(other_raw.get(eaf, 0.0)) + float(eg.get("val", 0.0)) * eff_rf
	var candidates: Array[Dictionary] = []
	var keep_eff: float = get_slot_efficacy(keep_slot_type)
	for af in AFFIX_POOL:
		var af_id: String = str(af["id"])
		var af_tower: String = str(af["tower"])
		var slot_match: bool = (keep_slot_type == 1 and af_tower == "all") or (keep_slot_type == 0 and af_tower == t_id)
		if slot_match and af_id != cur_af and af_id != prev_af:
			if BONUS_CAPS.has(af_id):
				var cand_val: float = (float(af["base"]) + float(af["step"]) * float(r)) * keep_eff
				var cap_v: float = float(BONUS_CAPS[af_id])
				var rem_room: float = maxf(0.0, cap_v - float(other_raw.get(af_id, 0.0)))
				if rem_room < cand_val * 0.50 - 0.0005:
					continue
			candidates.append(af)
	if candidates.is_empty():
		for af in AFFIX_POOL:
			var af_tower2: String = str(af["tower"])
			var slot_match2: bool = (keep_slot_type == 1 and af_tower2 == "all") or (keep_slot_type == 0 and af_tower2 == t_id)
			if slot_match2 and str(af["id"]) != cur_af:
				candidates.append(af)
	if candidates.is_empty():
		candidates = AFFIX_POOL.duplicate()
	var rf_crit_sum: float = _eff_crit_sum(other_raw)
	var total_w: float = 0.0
	for c_af in candidates:
		total_w += maxf(0.25, _affix_weight(str(c_af["id"]), rf_crit_sum))
	var roll_w: float = randf() * maxf(0.001, total_w)
	var picked: Dictionary = candidates[candidates.size() - 1]
	var acc_w: float = 0.0
	for c_af in candidates:
		acc_w += maxf(0.25, _affix_weight(str(c_af["id"]), rf_crit_sum))
		if roll_w <= acc_w:
			picked = c_af
			break
	g["prev_affix"] = cur_af
	g["affix"] = str(picked["id"])
	g["val"] = snappedf(float(picked["base"]) + float(picked["step"]) * float(r), 0.001)
	gems_updated.emit()
	GameData.save_data()
	return true

func get_salvage_value(rarity: int) -> int:
	var vals: Array[int] = [10, 28, 80, 220, 560]
	return vals[clampi(rarity, 0, vals.size() - 1)]

func salvage_gem(uid: int) -> int:
	var g: Dictionary = get_gem_by_uid(uid)
	if g.is_empty():
		return 0
	if bool(g.get("locked", false)):
		return 0
	if is_gem_equipped_anywhere(uid):
		return 0
	var dust: int = get_salvage_value(int(g.get("rarity", 0)))
	for i in range(inventory.size()):
		if int(inventory[i].get("uid", 0)) == uid:
			inventory.remove_at(i)
			break
	for pk in presets.keys():
		var pd: Dictionary = presets[pk]
		for tk in pd.keys():
			var slots: Array = pd[tk]
			for si in range(slots.size()):
				if int(slots[si]) == uid:
					slots[si] = 0
	GameData.stardust += dust
	gems_updated.emit()
	GameData.save_data()
	return dust

func get_affix_meta(affix_id: String) -> Dictionary:
	for af in AFFIX_POOL:
		if str(af["id"]) == affix_id:
			return af
	return AFFIX_POOL[0]

func format_gem_desc(g: Dictionary) -> String:
	if g.is_empty():
		return ""
	var af: Dictionary = get_affix_meta(str(g.get("affix", "dmg_pct")))
	var label: String = I18n.pick(af, "name")
	var val: float = float(g.get("val", 0.05))
	if bool(af.get("flat", false)):
		return "%s +%.1f" % [label, val]
	return "%s +%d%%" % [label, int(round(val * 100.0))]

func get_rarity_name(r: int) -> String:
	var rr: int = clampi(r, 0, 4)
	var d: Dictionary = RARITY_NAMES[rr]
	if d.has(I18n.lang):
		return str(d[I18n.lang])
	return str(d["zh_cn"])

func compute_bonuses() -> Dictionary:
	var b: Dictionary = {}
	for af in AFFIX_POOL:
		b[str(af["id"])] = 0.0
	var pd: Dictionary = presets.get(active_preset, {})
	var max_s: int = max_slots_per_tower()
	for tid in TOWER_ORDER:
		var slots: Array = pd.get(tid, [0, 0])
		for si in range(min(max_s, slots.size())):
			var uid: int = int(slots[si])
			if uid <= 0:
				continue
			var g: Dictionary = get_gem_by_uid(uid)
			if g.is_empty() or not is_gem_allowed_in_slot(g, si):
				continue
			var af_id: String = str(g.get("affix", "dmg_pct"))
			var eff_s: float = SLOT_EFFICACY[mini(si, SLOT_EFFICACY.size() - 1)]
			b[af_id] = float(b.get(af_id, 0.0)) + float(g.get("val", 0.0)) * eff_s
	for cap_k in BONUS_CAPS.keys():
		if b.has(cap_k):
			b[cap_k] = minf(float(b[cap_k]), float(BONUS_CAPS[cap_k]))
	return b

func get_cap_status() -> Dictionary:
	var raw: Dictionary = {}
	var pd: Dictionary = presets.get(active_preset, {})
	var max_s: int = max_slots_per_tower()
	for tid in TOWER_ORDER:
		var slots: Array = pd.get(tid, [0, 0])
		for si in range(min(max_s, slots.size())):
			var uid: int = int(slots[si])
			if uid <= 0:
				continue
			var g: Dictionary = get_gem_by_uid(uid)
			if g.is_empty() or not is_gem_allowed_in_slot(g, si):
				continue
			var af_id: String = str(g.get("affix", ""))
			if BONUS_CAPS.has(af_id):
				var eff_c: float = SLOT_EFFICACY[mini(si, SLOT_EFFICACY.size() - 1)]
				raw[af_id] = float(raw.get(af_id, 0.0)) + float(g.get("val", 0.0)) * eff_c
	var res: Dictionary = {}
	for k in raw.keys():
		var r_val: float = float(raw[k])
		var c_val: float = float(BONUS_CAPS[k])
		res[k] = {"raw": r_val, "cap": c_val, "capped": r_val >= c_val - 0.0005, "over": r_val > c_val + 0.0005}
	return res

func replace_overflow_gem(affix_id: String = "") -> Dictionary:
	var cap_st: Dictionary = get_cap_status()
	var target_af: String = affix_id
	if target_af == "" or not bool(cap_st.get(target_af, {}).get("over", false)):
		target_af = ""
		for k in cap_st.keys():
			if bool(cap_st[k].get("over", false)):
				target_af = str(k)
				break
	if target_af == "":
		return {"replaced": false, "affix": "", "tower": "", "old_uid": 0, "new_uid": 0}
	var pd: Dictionary = presets.get(active_preset, {})
	var max_s: int = max_slots_per_tower()
	var cand_slots: Array[Dictionary] = []
	for tid in TOWER_ORDER:
		var slots: Array = pd.get(tid, [0, 0])
		for si in range(min(max_s, slots.size())):
			var uid: int = int(slots[si])
			var g: Dictionary = get_gem_by_uid(uid)
			if g.is_empty() or str(g.get("affix", "")) != target_af:
				continue
			cand_slots.append({"tid": tid, "slot": si, "uid": uid, "r": int(g.get("rarity", 0)), "v": float(g.get("val", 0.0))})
	if cand_slots.is_empty():
		return {"replaced": false, "affix": target_af, "tower": "", "old_uid": 0, "new_uid": 0}
	cand_slots.sort_custom(func (a: Dictionary, b: Dictionary) -> bool:
		if int(a["r"]) != int(b["r"]):
			return int(a["r"]) < int(b["r"])
		return float(a["v"]) < float(b["v"])
	)
	for cs in cand_slots:
		var c_tid: String = str(cs["tid"])
		var c_slot: int = int(cs["slot"])
		var c_uid: int = int(cs["uid"])
		var best_uid: int = 0
		var best_score: float = -1.0
		for cand in inventory:
			var cuid: int = int(cand.get("uid", 0))
			if cuid == c_uid or str(cand.get("tower", "")) != c_tid or is_gem_equipped_in_preset(cuid, active_preset):
				continue
			if not is_gem_allowed_in_slot(cand, c_slot):
				continue
			var caf: String = str(cand.get("affix", ""))
			if caf == target_af:
				continue
			var cval: float = float(cand.get("val", 0.0))
			var slot_eff_r: float = get_slot_efficacy(c_slot)
			var eff_cval_r: float = cval * slot_eff_r
			var eff_r: float = 1.0
			if BONUS_CAPS.has(caf):
				var cur_raw: float = float(cap_st.get(caf, {}).get("raw", 0.0))
				var cap_v: float = float(BONUS_CAPS[caf])
				eff_r = maxf(0.0, minf(cap_v, cur_raw + eff_cval_r) - cur_raw) / maxf(0.0001, eff_cval_r)
				if eff_r < 0.50 - 0.0005:
					continue
			var w_mult: float = _affix_weight(caf, float(cap_st.get("crit_rate", {}).get("raw", 0.0)) + float(cap_st.get("archer_crit", {}).get("raw", 0.0)) * 0.35)
			var sc: float = float(RARITY_CP[clampi(int(cand.get("rarity", 0)), 0, 4)]) * w_mult * slot_eff_r * eff_r * (0.88 + 0.12 * eff_r)
			if sc > best_score:
				best_score = sc
				best_uid = cuid
		if best_uid > 0:
			equip_gem(best_uid, c_tid, c_slot)
			return {"replaced": true, "affix": target_af, "tower": c_tid, "slot": c_slot, "old_uid": c_uid, "new_uid": best_uid}
	var first_cs: Dictionary = cand_slots[0]
	return {"replaced": false, "affix": target_af, "tower": str(first_cs["tid"]), "slot": int(first_cs["slot"]), "old_uid": int(first_cs["uid"]), "new_uid": 0}

func get_gem_combat_power() -> int:
	var cp: float = 0.0
	var pd: Dictionary = presets.get(active_preset, {})
	var max_s: int = max_slots_per_tower()
	var capped_cp: Dictionary = {}
	var capped_raw: Dictionary = {}
	var crit_rate_sum: float = 0.0
	for tid_c in TOWER_ORDER:
		var slots_c: Array = pd.get(tid_c, [0, 0])
		for si_c in range(min(max_s, slots_c.size())):
			var gc: Dictionary = get_gem_by_uid(int(slots_c[si_c]))
			if not gc.is_empty() and is_gem_allowed_in_slot(gc, si_c):
				var g_af_c: String = str(gc.get("affix", ""))
				var eff_cr: float = SLOT_EFFICACY[mini(si_c, SLOT_EFFICACY.size() - 1)]
				if g_af_c == "crit_rate":
					crit_rate_sum += float(gc.get("val", 0.0)) * eff_cr
				elif g_af_c == "archer_crit":
					crit_rate_sum += float(gc.get("val", 0.0)) * 0.35 * eff_cr
	for tid in TOWER_ORDER:
		var slots: Array = pd.get(tid, [0, 0])
		for si in range(min(max_s, slots.size())):
			var g: Dictionary = get_gem_by_uid(int(slots[si]))
			if not g.is_empty() and is_gem_allowed_in_slot(g, si):
				var r: int = clampi(int(g.get("rarity", 0)), 0, 4)
				var af_id: String = str(g.get("affix", ""))
				var eff_cp: float = SLOT_EFFICACY[mini(si, SLOT_EFFICACY.size() - 1)]
				var base_cp: float = float(RARITY_CP[r]) * _affix_weight(af_id, crit_rate_sum) * eff_cp
				var cval: float = maxf(0.0001, float(g.get("val", 0.0)) * eff_cp)
				if BONUS_CAPS.has(af_id):
					capped_cp[af_id] = float(capped_cp.get(af_id, 0.0)) + base_cp
					capped_raw[af_id] = float(capped_raw.get(af_id, 0.0)) + cval
				else:
					cp += base_cp
	for af_id in capped_cp.keys():
		var tot_raw: float = maxf(0.0001, float(capped_raw[af_id]))
		var eff_scale: float = minf(1.0, float(BONUS_CAPS[af_id]) / tot_raw)
		cp += float(capped_cp[af_id]) * eff_scale
	return int(round(cp))

func preview_equip_cp_delta(uid: int, tower_id: String, slot_idx: int = -1) -> int:
	var g: Dictionary = get_gem_by_uid(uid)
	if g.is_empty() or not TOWER_ORDER.has(tower_id) or str(g.get("tower", "")) != tower_id:
		return 0
	var max_s: int = max_slots_per_tower()
	var req_slot: int = get_required_slot_for_gem(g)
	if req_slot >= max_s:
		return 0
	if slot_idx >= 0 and slot_idx != req_slot:
		return 0
	var pd: Dictionary = presets.get(active_preset, {})
	if not pd.has(tower_id):
		return 0
	var slots: Array = pd[tower_id]
	var target_slot: int = req_slot
	var cur_cp: int = get_gem_combat_power()
	var saved: Array = []
	for tid in TOWER_ORDER:
		var arr: Array = pd.get(tid, [0, 0])
		for si in range(min(max_s, arr.size())):
			if int(arr[si]) == uid:
				saved.append([tid, si, int(arr[si])])
				arr[si] = 0
	var prev_uid: int = int(slots[target_slot])
	slots[target_slot] = uid
	var next_cp: int = get_gem_combat_power()
	slots[target_slot] = prev_uid
	for entry in saved:
		var stid: String = str(entry[0])
		var ssi: int = int(entry[1])
		var suid: int = int(entry[2])
		if pd.has(stid) and ssi < (pd[stid] as Array).size():
			(pd[stid] as Array)[ssi] = suid
	return next_cp - cur_cp

func serialize() -> Dictionary:
	return {
		"inventory": inventory,
		"presets": presets,
		"active_preset": active_preset,
		"next_uid": next_uid,
		"pity_gold_10": pity_gold_10,
		"pity_red_40": pity_red_40
	}

func _migrate_legacy_presets() -> void:
	var max_s: int = max_slots_per_tower()
	for p in [0, 1]:
		var pd: Dictionary = presets.get(p, {})
		for tid in TOWER_ORDER:
			var slots: Array = pd.get(tid, [0, 0])
			while slots.size() < 2:
				slots.append(0)
			var u0: int = int(slots[0])
			var u1: int = int(slots[1])
			var g0: Dictionary = get_gem_by_uid(u0)
			var g1: Dictionary = get_gem_by_uid(u1)
			var next0: int = 0
			var next1: int = 0
			if not g0.is_empty() and str(g0.get("tower", "")) == tid:
				var r0: int = get_required_slot_for_gem(g0)
				if r0 == 0:
					next0 = u0
				elif r0 == 1 and max_s >= 2 and next1 == 0:
					next1 = u0
			if not g1.is_empty() and str(g1.get("tower", "")) == tid:
				var r1: int = get_required_slot_for_gem(g1)
				if r1 == 1 and max_s >= 2 and next1 == 0:
					next1 = u1
				elif r1 == 0 and next0 == 0:
					next0 = u1
			slots[0] = next0
			slots[1] = next1
			pd[tid] = slots

func deserialize(data: Dictionary) -> void:
	inventory.clear()
	var inv_raw: Array = data.get("inventory", [])
	for item in inv_raw:
		if typeof(item) == TYPE_DICTIONARY:
			var d: Dictionary = (item as Dictionary).duplicate(true)
			if not d.has("locked"):
				d["locked"] = false
			var r_cal: int = clampi(int(d.get("rarity", 0)), 0, 4)
			var af_meta: Dictionary = get_affix_meta(str(d.get("affix", "dmg_pct")))
			d["val"] = snappedf(float(af_meta.get("base", 0.05)) + float(af_meta.get("step", 0.03)) * float(r_cal), 0.001)
			inventory.append(d)
	var p_raw: Dictionary = data.get("presets", {})
	for p in [0, 1]:
		var key_p: Variant = p if p_raw.has(p) else str(p)
		if p_raw.has(key_p) and typeof(p_raw[key_p]) == TYPE_DICTIONARY:
			presets[p] = (p_raw[key_p] as Dictionary).duplicate(true)
	_init_empty_presets()
	active_preset = clampi(int(data.get("active_preset", 0)), 0, 1)
	next_uid = maxi(1, int(data.get("next_uid", inventory.size() + 1)))
	pity_gold_10 = int(data.get("pity_gold_10", 0))
	pity_red_40 = int(data.get("pity_red_40", 0))
	_migrate_legacy_presets()
	if inventory.is_empty():
		for tid in ["archer", "frost", "cannon"]:
			var g: Dictionary = roll_gem(1, tid, true, false, 0)
			equip_gem(int(g["uid"]), tid, 0)
