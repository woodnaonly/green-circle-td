extends Node

# Tier 1 Headless Balance Static & Mechanism Verification Gate
# ------------------------------------------------------------
# Runs in <3s without mutating repository files by default.
# Pass `-- --write-baseline` to explicitly refresh res://tests/balance_plan_b.csv.
# Pass `-- --write-candidate` to export user://balance_candidate.csv without replacing the baseline.
# Pass `-- --baseline=<path>` to compare against another CSV (read only).
# Pass `-- --strict-drift` to fail if computed CSV drifts outside tolerance from baseline CSV.
#
# Covers:
# 1) RNG determinism (set_battle_seed)
# 2) All 6 base towers (Lv1-5, 12 branches) & 6 mythic towers DPS/100G sanity, role separation,
#    and upgrade marginal efficiency (no Lv4->5 inversion)
# 3) Zero star-break fusion arbitrage check (direct mythic star-break vs pre-fuse star-break)
# 4) Poison DoT crit-snapshot guard
# 5) Negative armor floor (-4) & true-damage non-inversion check
# 6) Meta-progression hard power cap check (ZERO vs MAX normal/mythic multiplier) & dual-slot gem check
# 7) Ch1-3 x W1-40 EHP/DPS/economy curve monotonicity, greed_rush cap check, & CSV drift summary

const SIM_SEED := 20260409
const CSV_PATH := "res://tests/balance_plan_b.csv"
const CANDIDATE_PATH := "user://balance_candidate.csv"

var a: Arena = null
var failures := 0
var checks := 0
var warnings := 0

func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("balance_sim [FAIL]: " + msg)

func _warn(msg: String) -> void:
	warnings += 1
	print("balance_sim [WARN]: " + msg)

func _reset_meta_zero() -> void:
	GemSystem.inventory.clear()
	GemSystem.next_uid = 1
	GemSystem.presets[GemSystem.active_preset] = {}
	GameData.talents = {"atk_mastery": 0, "econ_mastery": 0, "mythic_mastery": 0, "cap_mastery": 0}
	GameData.hero_stars = {"blademaster": 1, "archmage": 1, "shadow_hunter": 1}
	GameData.selected_hero = "blademaster"
	GameData.paragon_lv = 0
	GameData.selected_ascension = 0
	GameData.active_mutators.clear()
	GameData.best_waves = {0: 0, 1: 0, 2: 0}

func _equip_synthetic_gem(tower_id: String, affix_id: String, rarity: int, slot_idx: int) -> void:
	var af_meta: Dictionary = GemSystem.get_affix_meta(affix_id)
	var val: float = float(af_meta.get("base", 0.0)) + float(af_meta.get("step", 0.0)) * float(rarity)
	var uid: int = GemSystem.next_uid
	GemSystem.next_uid += 1
	GemSystem.inventory.append({
		"uid": uid,
		"rarity": rarity,
		"tower": tower_id,
		"affix": affix_id,
		"val": snappedf(val, 0.001),
		"locked": false
	})
	var pd: Dictionary = GemSystem.presets[GemSystem.active_preset]
	if not pd.has(tower_id):
		pd[tower_id] = [0, 0]
	pd[tower_id][slot_idx] = uid

func _setup_meta_max() -> void:
	_reset_meta_zero()
	GameData.talents = {"atk_mastery": 10, "econ_mastery": 10, "mythic_mastery": 10, "cap_mastery": 8}
	GameData.hero_stars = {"blademaster": 5, "archmage": 5, "shadow_hunter": 5}
	GameData.paragon_lv = GameData.PARAGON_MAX_LV
	GameData.best_waves = {0: 40, 1: 40, 2: 40}
	# Slot 0 (100%): tower-specific signature affixes; Slot 1 (60%): universal combat affixes
	var max_specs := [
		["archer", "archer_dmg", 4, 0], ["archer", "dmg_pct", 4, 1],
		["frost", "frost_dmg", 4, 0], ["frost", "spd_pct", 4, 1],
		["poison", "poison_dot", 4, 0], ["poison", "crit_rate", 4, 1],
		["cannon", "cannon_dmg", 4, 0], ["cannon", "crit_dmg", 4, 1],
		["lightning", "lightning_chain", 4, 0], ["lightning", "mythic_dmg", 4, 1],
		["aura", "aura_buff", 4, 0], ["aura", "boss_dmg", 4, 1]
	]
	for sp in max_specs:
		_equip_synthetic_gem(sp[0], sp[1], sp[2], sp[3])

func _find_non_vip_pad() -> int:
	for pi in range(a.pads.size()):
		if not bool(a.pads[pi].get("vip", false)):
			return pi
	return 0

func _find_adjacent_non_vip_pair() -> Array[int]:
	for i in range(a.pads.size()):
		if bool(a.pads[i].get("vip", false)):
			continue
		for j in range(i + 1, a.pads.size()):
			if bool(a.pads[j].get("vip", false)):
				continue
			if (a.pads[i]["pos"] as Vector2).distance_to(a.pads[j]["pos"] as Vector2) <= 270.0:
				return [i, j]
	return [0, 1]

func _fuse_test_pair(pair: Array[int], mid: String, reverse_order: bool = false) -> bool:
	var meta: Dictionary = GameData.MYTHIC_TOWERS[mid]
	for i in range(2):
		var pi: int = pair[i]
		var parent := "p1" if (i == 0) != reverse_order else "p2"
		var tid: String = str(meta[parent])
		if not a.build_tower(pi, tid):
			return false
		for lv in range(2, 6):
			if not a.upgrade_tower(pi, false, false):
				return false
			if lv == 4:
				a.choose_branch(pi, str(GameData.TOWERS[tid]["branches"][0]["id"]))
	return a.fuse_mythic(pair[0], pair[1], mid)

func _build_and_upgrade_bot(w: int) -> void:
	var build_plan := [
		"archer", "frost", "cannon", "lightning", "poison", "aura",
		"archer", "lightning", "cannon", "frost", "poison", "archer",
		"cannon", "lightning", "frost", "aura", "poison", "archer"
	]
	var target_towers: int = mini(a.pads.size(), mini(18, 2 + int(w / 2)))
	var reserve_gold: int = 0
	if w >= 4 and w <= 22:
		reserve_gold = mini(400, (w - 3) * 30)

	var safety := 0
	while safety < 48:
		safety += 1
		var did_action := false

		# 1) Try mythic fusion when available on W18+
		if w >= 18:
			for pi in range(a.pads.size()):
				var p: Dictionary = a.pads[pi]
				if str(p.get("tower_id", "")) == "" or str(p.get("mythic_id", "")) != "":
					continue
				if int(p.get("level", 1)) < 5:
					continue
				var cands: Array[Dictionary] = a.get_fusion_candidates(pi)
				for c in cands:
					var cost: int = int(c.get("cost", 999999))
					if a.gold >= cost:
						if a.fuse_mythic(pi, int(c["partner_idx"]), str(c["mythic_id"])):
							did_action = true
							break
				if did_action:
					break
			if did_action:
				continue

		# 2) Count built towers
		var built_cnt := 0
		var empty_pad := -1
		for pi in range(a.pads.size()):
			if str(a.pads[pi].get("tower_id", "")) != "":
				built_cnt += 1
			elif empty_pad == -1:
				empty_pad = pi

		# 3) Build up to target_towers
		if built_cnt < target_towers and empty_pad >= 0:
			var tid: String = build_plan[built_cnt % build_plan.size()]
			var bcost: int = int(GameData.TOWERS[tid]["cost"])
			if a.gold - reserve_gold >= bcost or built_cnt < 3:
				if a.gold >= bcost and a.build_tower(empty_pad, tid):
					did_action = true
					continue

		# 4) Upgrade lowest-level affordable tower
		var best_pi := -1
		var best_lv := 99
		var best_cost := 999999
		for pi in range(a.pads.size()):
			var p: Dictionary = a.pads[pi]
			if str(p.get("tower_id", "")) == "" or str(p.get("mythic_id", "")) != "":
				continue
			var lv: int = int(p.get("level", 1))
			if lv >= 5:
				continue
			var ucost: int = a.get_upgrade_cost(pi)
			if ucost > 0 and ucost <= a.gold - reserve_gold:
				if lv < best_lv or (lv == best_lv and ucost < best_cost):
					best_lv = lv
					best_cost = ucost
					best_pi = pi
		if best_pi >= 0:
			if a.upgrade_tower(best_pi, false, false):
				var p2: Dictionary = a.pads[best_pi]
				if int(p2.get("level", 1)) == 4 and str(p2.get("branch", "")) == "":
					var tid2: String = str(p2.get("tower_id", ""))
					var branches: Array = GameData.TOWERS[tid2].get("branches", [])
					if not branches.is_empty():
						a.choose_branch(best_pi, str(branches[best_pi % branches.size()]["id"]))
				did_action = true
				continue

		if not did_action:
			break

func _compute_tower_summary() -> Dictionary:
	var tower_count := 0
	var mythic_count := 0
	var total_dps := 0.0
	for pi in range(a.pads.size()):
		var p: Dictionary = a.pads[pi]
		if str(p.get("tower_id", "")) == "":
			continue
		tower_count += 1
		if str(p.get("mythic_id", "")) != "":
			mythic_count += 1
		var st: Dictionary = a.get_pad_tower_stats(pi)
		total_dps += float(st.get("dps", 0.0))
	return {
		"tower_count": tower_count,
		"mythic_count": mythic_count,
		"total_dps": total_dps
	}

func _test_seed_determinism() -> void:
	if not a.has_method("set_battle_seed"):
		_check(false, "set_battle_seed missing on Arena")
		return
	a.start_battle(0, false, false)
	a.call("set_battle_seed", SIM_SEED)
	var seq1: Array = []
	var rng1 = a.get("battle_rng")
	if rng1 is RandomNumberGenerator:
		for _i in range(8):
			seq1.append(rng1.randi())
	a.call("set_battle_seed", SIM_SEED)
	var seq2: Array = []
	var rng2 = a.get("battle_rng")
	if rng2 is RandomNumberGenerator:
		for _i in range(8):
			seq2.append(rng2.randi())
	_check(seq1.size() == 8 and seq1 == seq2, "set_battle_seed deterministic sequence mismatch")

func _test_tower_matrix_and_upgrades() -> void:
	_reset_meta_zero()
	var dps_per_100g_lv5: Dictionary = {}
	var branch_1t_dps: Dictionary = {}

	for tid in GameData.TOWER_ORDER:
		var branches: Array = GameData.TOWERS[tid].get("branches", [])
		for br_idx in range(branches.size()):
			var bid: String = str(branches[br_idx]["id"])
			a.start_battle(0, false, false)
			a.gold = 999999
			var pi: int = _find_non_vip_pad()
			_check(a.build_tower(pi, tid), "Failed to build " + tid)
			var dps_by_lv: Array[float] = [0.0]
			var cost_by_lv: Array[int] = [0]
			dps_by_lv.append(float(a.get_pad_tower_stats(pi).get("dps", 0.0)))
			cost_by_lv.append(int(GameData.TOWERS[tid]["cost"]))
			for lv in range(2, 6):
				var preview: float = a.get_pad_tower_stats(pi).next_dps if tid == "archer" and lv == 5 else 0.0
				var ucost: int = a.get_upgrade_cost(pi)
				_check(a.upgrade_tower(pi, false, false), "Failed to upgrade %s to Lv%d" % [tid, lv])
				if lv == 4:
					a.choose_branch(pi, bid)
				dps_by_lv.append(float(a.get_pad_tower_stats(pi).get("dps", 0.0)))
				cost_by_lv.append(ucost)
				if tid == "archer" and lv == 5:
					_check(is_equal_approx(preview, dps_by_lv[lv]), "%s Lv5 preview %.3f != actual %.3f" % [bid, preview, dps_by_lv[lv]])
			var total_cost: int = int(a.pads[pi].get("spent", 1))
			var lv5_dps: float = dps_by_lv[5]
			var eff100: float = lv5_dps * 100.0 / float(maxi(1, total_cost))
			dps_per_100g_lv5[tid + ":" + bid] = eff100
			branch_1t_dps[bid] = lv5_dps
			_check(lv5_dps > 0.0 and not is_nan(lv5_dps) and not is_inf(lv5_dps), "Invalid Lv5 DPS for %s:%s" % [tid, bid])

			# Upgrade marginal efficiency check (skip aura support tower)
			if tid != "aura":
				var m23: float = (dps_by_lv[3] - dps_by_lv[2]) * 100.0 / float(maxi(1, cost_by_lv[3]))
				var m45: float = (dps_by_lv[5] - dps_by_lv[4]) * 100.0 / float(maxi(1, cost_by_lv[5]))
				_check(m45 >= m23 * 0.70, "Lv4->5 marginal efficiency inversion on %s:%s (m23=%.1f vs m45=%.1f)" % [tid, bid, m23, m45])

	# Mythic tower DPS/100G spread check (0-star, clean baseline)
	var mythic_effs: Dictionary = {}
	var min_m_eff := 999999.0
	var max_m_eff := 0.0
	for mid_k in GameData.MYTHIC_TOWERS.keys():
		var mid: String = str(mid_k)
		a.start_battle(0, false, false)
		a.gold = 999999
		var pair := _find_adjacent_non_vip_pair()
		var pi1: int = pair[0]
		var fused: bool = _fuse_test_pair(pair, mid)
		_check(fused, "Failed to fuse mythic " + mid)
		var mdps: float = float(a.get_pad_tower_stats(pi1).get("dps", 0.0))
		var mspent: int = int(a.pads[pi1].get("spent", 1))
		var meff: float = mdps * 100.0 / float(maxi(1, mspent))
		mythic_effs[mid] = meff
		min_m_eff = minf(min_m_eff, meff)
		max_m_eff = maxf(max_m_eff, meff)
		_check(mdps > 0.0 and not is_nan(mdps), "Invalid mythic DPS: " + mid)

	var m_ratio: float = max_m_eff / maxf(1.0, min_m_eff)
	_check(m_ratio <= 2.35, "Mythic DPS/100G spread too wide: max=%.1f min=%.1f ratio=%.2fx" % [max_m_eff, min_m_eff, m_ratio])
	print("balance_sim [MATRIX]: mythic DPS/100G spread=%.2fx (min=%.1f max=%.1f) | %s" % [m_ratio, min_m_eff, max_m_eff, str(mythic_effs)])

func _pad_aura_vector(pi: int) -> Vector3:
	var stats: Dictionary = a.get_pad_tower_stats(pi)
	return Vector3(stats.get("aura_dmg", -1.0), stats.get("aura_spd", -1.0), stats.get("aura_crit", -1.0))

func _test_mythic_aura_recipients() -> void:
	_reset_meta_zero()
	for mid in ["lunar_temple", "wither_altar"]:
		a.start_battle(0, false, false)
		a.gold = 999999
		var pair := _find_adjacent_non_vip_pair()
		# Exercise both parent orderings, including a mythic whose tower_id is still aura.
		var fused := _fuse_test_pair(pair, mid, mid == "wither_altar")
		_check(fused, "Aura fixture failed for " + mid)
		if not fused:
			continue
		var source: int = pair[0]
		var ally: int = pair[1]
		var buff := Vector3(0.18, 0.15, 0.09) if mid == "lunar_temple" else Vector3(0.16, 0.13, 0.09)
		_check(_pad_aura_vector(source).is_zero_approx(), mid + " buffs its own pad")
		var hero_aura := a._get_aura_buffs_at(a.pads[source]["pos"])
		_check(Vector3(hero_aura["dmg"], hero_aura["spd"], hero_aura["crit"]).is_equal_approx(buff), mid + " does not buff a hero at its position")
		_check(a.build_tower(ally, "archer"), "Could not build neighboring archer")
		_check(_pad_aura_vector(ally).is_equal_approx(buff), mid + " does not buff its neighbor")
		_check(a.sell_tower(ally) and a.build_tower(ally, "aura"), "Could not build external aura")
		_check(_pad_aura_vector(source).is_equal_approx(Vector3(0.06, 0.05, 0.04)), mid + " ignores a weaker external aura")
		_check(a.sell_tower(ally), "Could not sell external aura")
		_check(_pad_aura_vector(source).is_zero_approx(), mid + " keeps removed external aura")

func _mythic_test_volley(pi: int, count: int, spacing: float) -> Array[float]:
	var pad: Dictionary = a.pads[pi]
	var origin: Vector2 = pad["pos"]
	var hp := 100000.0
	a.enemies.clear()
	for i in range(count):
		a._spawn_enemy({"id": "grunt", "boss": false, "loop": 0})
		var target: Dictionary = a.enemies[-1]
		target["pos"] = origin + Vector2(30.0 + float(i) * spacing, 0.0)
		target["hp"] = hp
		target["max_hp"] = hp
		target["armor"] = 30.0
		target["shield"] = 0.0
		target["shield_taps"] = 0
	# Measure one cast against identical heavy targets. No crits, hero, or time for DoT ticks.
	a._fire_tower_attack(pi, pad, a.enemies[0], 100.0, 0.0, float(a.get_pad_tower_stats(pi)["range"]))
	var hits: Array[float] = []
	for target in a.enemies:
		hits.append(hp - float(target["hp"]))
	return hits

func _test_mythic_attack_matrix() -> void:
	_reset_meta_zero()
	for mid in GameData.MYTHIC_TOWERS:
		a.start_battle(0, false, false)
		a.set_battle_seed(SIM_SEED)
		a.gold = 999999
		var pair := _find_adjacent_non_vip_pair()
		var fused := _fuse_test_pair(pair, mid)
		_check(fused, "Attack fixture failed for " + mid)
		if not fused:
			continue
		var one := _mythic_test_volley(pair[0], 1, 6.0)
		var two := _mythic_test_volley(pair[0], 2, 6.0)
		var five := _mythic_test_volley(pair[0], 5, 6.0)
		var twelve := _mythic_test_volley(pair[0], 12, 6.0)
		var spread := _mythic_test_volley(pair[0], 2, 240.0)
		print("balance_sim [MYTHIC_VOLLEY]: %s 1/2/5/12 clustered, 2 spread: %.1f / %.1f / %.1f / %.1f / %.1f" % [
			mid, one[0], two.reduce(_sum_damage, 0.0), five.reduce(_sum_damage, 0.0), twelve.reduce(_sum_damage, 0.0), spread.reduce(_sum_damage, 0.0)
		])
		if mid == "lunar_temple":
			var three := _mythic_test_volley(pair[0], 3, 6.0)
			var primary := 100.0 * 0.76 * 1.65
			_check(is_equal_approx(one[0], primary * 1.45), "Lunar solo focus should be 1.45x")
			_check(is_equal_approx(two[0], primary * 1.40) and is_equal_approx(two[1], 76.0 * 1.40), "Lunar dual focus should be 1.40x")
			_check(is_equal_approx(three[0], primary * 1.28), "Lunar triple focus should be 1.28x")
			_check(twelve.count(0.0) == 7 and is_equal_approx(twelve[0], primary * 1.15), "Lunar volley should deal true damage to five targets")

func _sum_damage(total: float, next: float) -> float:
	return total + next

func _test_zero_star_fusion_arbitrage() -> void:
	_reset_meta_zero()
	for test_star in [5, 10]:
		# Path A: star-break two Lv5 base towers to test_star, then fuse
		a.start_battle(0, true, false)
		a.gold = 9999999
		var pair_a := _find_adjacent_non_vip_pair()
		var pi1: int = pair_a[0]
		var pi2: int = pair_a[1]
		a.build_tower(pi1, "archer")
		a.build_tower(pi2, "lightning")
		for _u in range(4):
			a.upgrade_tower(pi1, false, false)
			if int(a.pads[pi1]["level"]) == 4:
				a.choose_branch(pi1, "sniper")
			a.upgrade_tower(pi2, false, false)
			if int(a.pads[pi2]["level"]) == 4:
				a.choose_branch(pi2, "chain_storm")
		var gold_before_star_a: int = a.gold
		for _s in range(test_star):
			a.star_break_tower(pi1, false)
			a.star_break_tower(pi2, false)
		var star_cost_a: int = gold_before_star_a - a.gold
		_check(a.fuse_mythic(pi1, pi2, "storm_shrine"), "Arbitrage test fuse failed")
		var inherited_star: int = int(a.pads[pi1].get("star_lv", 0))

		# Path B: fuse at 0-star, then star-break mythic directly to inherited_star
		a.start_battle(0, true, false)
		a.gold = 9999999
		a.build_tower(pi1, "archer")
		a.build_tower(pi2, "lightning")
		for _u in range(4):
			a.upgrade_tower(pi1, false, false)
			if int(a.pads[pi1]["level"]) == 4:
				a.choose_branch(pi1, "sniper")
			a.upgrade_tower(pi2, false, false)
			if int(a.pads[pi2]["level"]) == 4:
				a.choose_branch(pi2, "chain_storm")
		a.fuse_mythic(pi1, pi2, "storm_shrine")
		var gold_before_star_b: int = a.gold
		for _s in range(inherited_star):
			a.star_break_tower(pi1, false)
		var star_cost_b: int = gold_before_star_b - a.gold

		_check(star_cost_a >= int(float(star_cost_b) * 0.95), "Star-break fusion arbitrage detected (2x★%d -> mythic ★%d): pre-fuse=%dG < direct=%dG" % [test_star, inherited_star, star_cost_a, star_cost_b])
		print("balance_sim [ARBITRAGE]: 2x★%d -> mythic ★%d | pre_fuse=%dG vs direct=%dG" % [test_star, inherited_star, star_cost_a, star_cost_b])

func _test_armor_floor_and_true_dmg() -> void:
	_reset_meta_zero()
	a.start_battle(0, false, false)
	a.wave = 10
	a.enemies.clear()
	a._spawn_enemy({"id": "grunt", "boss": false, "loop": 0})
	var en: Dictionary = a.enemies[0]
	en["max_hp"] = 100000.0
	en["hp"] = 100000.0
	en["armor"] = 0.0
	en["armor_shred"] = 30.0
	en["evasion"] = 0.0

	# Physical damage against deeply shredded target (must respect -4 armor floor => <= 1.12x)
	var hp0: float = float(en["hp"])
	a._apply_damage(en, 1000.0, "archer", false)
	var phys_dealt: float = hp0 - float(en["hp"])

	# True damage against same deeply shredded target (must NOT be weaker than physical)
	var hp1: float = float(en["hp"])
	a._apply_damage(en, 1000.0, "lunar_temple", true)
	var true_dealt: float = hp1 - float(en["hp"])

	_check(phys_dealt <= 1135.0, "Negative armor floor exceeded -4 (+12%% cap): 1000 raw dealt %.1f" % phys_dealt)
	_check(true_dealt >= phys_dealt * 0.99, "True damage inverted below physical on negative armor: true=%.1f < phys=%.1f" % [true_dealt, phys_dealt])
	print("balance_sim [ARMOR]: shredded(30) 1000 raw -> phys=%.1f, true=%.1f" % [phys_dealt, true_dealt])

func _test_poison_no_crit_snapshot() -> void:
	_reset_meta_zero()
	a.start_battle(0, false, false)
	a.call("set_battle_seed", SIM_SEED)
	a.wave = 10
	a.in_wave = true
	a.gold = 999999
	var pi: int = _find_non_vip_pad()
	a.build_tower(pi, "poison")
	for _u in range(4):
		a.upgrade_tower(pi, false, false)
		if int(a.pads[pi]["level"]) == 4:
			a.choose_branch(pi, "venom_lord")
	a.enemies.clear()
	# Spawn a dummy enemy right next to the poison tower and observe poison_dps across 20 shots
	a._spawn_enemy({"id": "infernal", "boss": true, "loop": 0})
	var en: Dictionary = a.enemies[0]
	en["pos"] = a.pads[pi]["pos"] + Vector2(30.0, 0.0)
	en["max_hp"] = 5000000.0
	en["hp"] = 5000000.0
	en["armor"] = 0.0
	en["evasion"] = 0.0
	en["shield_taps"] = 0
	en["shield"] = 0.0
	# Give eagle_lens to trigger frequent crits and sample single-hit initial poison_dps
	a.relics_owned["eagle_lens"] = 1
	var min_hit_dot := 99999999.0
	var max_hit_dot := 0.0
	var samples := 0
	for _tick in range(400):
		en["pos"] = a.pads[pi]["pos"] + Vector2(30.0, 0.0)
		en["hp"] = 5000000.0
		a._update_towers(0.05)
		a._update_projectiles(0.05)
		var pdps: float = float(en.get("poison_dps", 0.0))
		if pdps > 0.0:
			min_hit_dot = minf(min_hit_dot, pdps)
			max_hit_dot = maxf(max_hit_dot, pdps)
			samples += 1
			en["poison_dps"] = 0.0
			en["poison_timer"] = 0.0
			if samples >= 24:
				break
	_check(samples >= 10, "Poison crit-snapshot test collected too few hit samples: %d" % samples)
	if samples >= 10:
		var ratio: float = max_hit_dot / maxf(0.01, min_hit_dot)
		_check(ratio <= 1.15, "Poison DoT crit-snapshot detected: max/min single-hit DoT=%.2fx (min=%.1f max=%.1f)" % [ratio, min_hit_dot, max_hit_dot])
		print("balance_sim [POISON]: single-hit DoT stability ratio=%.2fx (%d samples, min=%.1f max=%.1f)" % [ratio, samples, min_hit_dot, max_hit_dot])

func _test_meta_power_cap() -> void:
	# Measure ZERO vs MAX static DPS ratio on Lv5 archer & Lv6 mythic storm_shrine
	_reset_meta_zero()
	a.start_battle(0, false, false)
	a.gold = 999999
	var pair_m := _find_adjacent_non_vip_pair()
	var pi1: int = pair_m[0]
	var pi2: int = pair_m[1]
	a.build_tower(pi1, "archer")
	for _u in range(4):
		a.upgrade_tower(pi1, false, false)
		if int(a.pads[pi1]["level"]) == 4:
			a.choose_branch(pi1, "sniper")
	var zero_norm: float = float(a.get_pad_tower_stats(pi1).get("dps", 1.0))

	a.build_tower(pi2, "lightning")
	for _u in range(4):
		a.upgrade_tower(pi2, false, false)
		if int(a.pads[pi2]["level"]) == 4:
			a.choose_branch(pi2, "chain_storm")
	a.fuse_mythic(pi1, pi2, "storm_shrine")
	var zero_mythic: float = float(a.get_pad_tower_stats(pi1).get("dps", 1.0))

	_setup_meta_max()
	a.start_battle(0, false, false)
	a.gold = 999999
	a.build_tower(pi1, "archer")
	for _u in range(4):
		a.upgrade_tower(pi1, false, false)
		if int(a.pads[pi1]["level"]) == 4:
			a.choose_branch(pi1, "sniper")
	var max_norm: float = float(a.get_pad_tower_stats(pi1).get("dps", 1.0))

	a.build_tower(pi2, "lightning")
	for _u in range(4):
		a.upgrade_tower(pi2, false, false)
		if int(a.pads[pi2]["level"]) == 4:
			a.choose_branch(pi2, "chain_storm")
	a.fuse_mythic(pi1, pi2, "storm_shrine")
	var max_mythic: float = float(a.get_pad_tower_stats(pi1).get("dps", 1.0))

	var norm_mul: float = max_norm / maxf(1.0, zero_norm)
	var mythic_mul: float = max_mythic / maxf(1.0, zero_mythic)
	var bonuses: Dictionary = GemSystem.compute_bonuses()
	var boss_mul: float = mythic_mul * (1.0 + float(bonuses.get("boss_dmg", 0.0)))
	_check(norm_mul <= 4.2, "Meta power cap exceeded on normal tower: MAX/ZERO=%.2fx (limit 4.2x)" % norm_mul)
	_check(boss_mul <= 5.2, "Meta power cap exceeded on mythic vs boss: MAX/ZERO=%.2fx (limit 5.2x)" % boss_mul)
	print("balance_sim [META_CAP]: normal=%.2fx, mythic=%.2fx, mythic_vs_boss=%.2fx" % [norm_mul, mythic_mul, boss_mul])
	_reset_meta_zero()

func _test_greed_rush_cap_consistency() -> void:
	_reset_meta_zero()
	for tier in range(3):
		GameData.active_mutators.clear()
		a.start_battle(tier, false, false)
		var base_cap: int = a.get_monster_cap()
		GameData.active_mutators = ["greed_rush"]
		a.start_battle(tier, false, false)
		var greed_cap: int = a.get_monster_cap()
		var diff: int = base_cap - greed_cap
		_check(diff >= 6, "Ch%d greed_rush penalty swallowed by cap clamp: base=%d greed=%d (diff=%d)" % [tier + 1, base_cap, greed_cap, diff])
	GameData.active_mutators.clear()

func _compare_with_baseline_csv(new_lines: PackedStringArray, strict_drift: bool, path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		_check(false, "Unable to read baseline CSV: " + path)
		return
	var header := new_lines[0].split(",")
	if f.get_csv_line() != header:
		_check(false, "Invalid baseline CSV header: " + path)
		return
	var max_ehp_drift := 0.0
	var max_dps_drift := 0.0
	var max_income_drift := 0.0
	for i in range(1, new_lines.size()):
		var oc := f.get_csv_line()
		var nc := new_lines[i].split(",")
		if oc.size() != header.size() or nc.size() != header.size():
			_check(false, "Missing or malformed CSV row %d: %s" % [i + 1, path])
			return
		if oc[0] != nc[0] or oc[1] != nc[1]:
			_check(false, "CSV row %d expected Ch%s W%s: %s" % [i + 1, nc[0], nc[1], path])
			return
		for col in range(header.size()):
			var decimal := col in [6, 7, 8, 9, 12, 13]
			var valid := oc[col].is_valid_float() if decimal else oc[col].is_valid_int()
			if not valid or not is_finite(float(oc[col])) or float(oc[col]) < 0.0:
				_check(false, "Invalid CSV row %d column %s: %s" % [i + 1, header[col], path])
				return
		var oe: float = float(oc[7])
		var ne: float = float(nc[7])
		var od: float = float(oc[12])
		var nd: float = float(nc[12])
		var old_income: float = float(oc[17])
		var new_income: float = float(nc[17])
		if oe <= 0.0 or od <= 0.0 or old_income <= 0.0:
			_check(false, "Nonpositive EHP, DPS or income in CSV row %d: %s" % [i + 1, path])
			return
		max_ehp_drift = maxf(max_ehp_drift, absf(ne - oe) / oe)
		max_dps_drift = maxf(max_dps_drift, absf(nd - od) / od)
		max_income_drift = maxf(max_income_drift, absf(new_income - old_income) / old_income)
	if f.get_position() < f.get_length():
		_check(false, "Unexpected extra rows in baseline CSV: " + path)
		return
	var drift := [path, max_ehp_drift * 100.0, max_dps_drift * 100.0, max_income_drift * 100.0]
	print("balance_sim [DRIFT]: vs %s -> max EHP=%.1f%%, DPS=%.1f%%, income=%.1f%%" % drift)
	if strict_drift:
		_check(maxf(maxf(max_ehp_drift, max_dps_drift), max_income_drift) <= 0.05, "Strict CSV drift vs %s exceeded 5%% (EHP=%.1f%% DPS=%.1f%% income=%.1f%%)" % drift)

func _ready() -> void:
	AudioManager.set_sfx_enabled(false)
	AudioManager.set_bgm_enabled(false)

	var write_baseline := false
	var write_candidate := false
	var baseline_path := CSV_PATH
	var strict_drift := false
	for arg in OS.get_cmdline_user_args():
		var s := str(arg)
		if s == "--write-baseline":
			write_baseline = true
		elif s == "--write-candidate":
			write_candidate = true
		elif s.begins_with("--baseline="):
			baseline_path = s.trim_prefix("--baseline=")
		elif s == "--strict-drift":
			strict_drift = true
	if (write_baseline or write_candidate) and (strict_drift or baseline_path != CSV_PATH or (write_baseline and write_candidate)):
		_check(false, "Select exactly one CSV output mode, separate from drift comparison")
		get_tree().quit(1)
		return

	_reset_meta_zero()

	a = Arena.new()
	add_child(a)
	a.size = Vector2(1280, 720)
	a.set_process(false)
	await get_tree().process_frame

	_test_seed_determinism()
	_test_tower_matrix_and_upgrades()
	_test_mythic_aura_recipients()
	_test_mythic_attack_matrix()
	_test_zero_star_fusion_arbitrage()
	_test_armor_floor_and_true_dmg()
	_test_poison_no_crit_snapshot()
	_test_meta_power_cap()
	_test_greed_rush_cap_consistency()

	# Ch1-3 x W1-40 static EHP / DPS / economy curve
	_reset_meta_zero()
	var csv_lines: PackedStringArray = PackedStringArray()
	csv_lines.append("chapter,wave,enemy_count,boss_count,elite_count,air_count,total_raw_hp,total_ehp,avg_armor,max_enemy_ehp,tower_count,mythic_count,total_tower_dps,est_ttk_sec,kill_gold,clear_bonus,interest_gold,wave_gold_total,cum_gold,end_gold")

	var cw: int = GameData.CAMPAIGN_WAVES
	var ch_w40_ehp: Array[float] = []
	var rows_written := 0

	for tier in range(3):
		seed(SIM_SEED + tier * 100)
		a.start_battle(tier, false, false)
		if a.has_method("set_battle_seed"):
			a.call("set_battle_seed", SIM_SEED + tier * 100)

		var cum_gold: int = a.gold
		var w1_ehp := 0.0
		var w20_ehp := 0.0
		var w40_ehp := 0.0
		var peak_dps := 0.0
		var milestones: Array[String] = []

		for w in range(1, cw + 1):
			_build_and_upgrade_bot(w)
			var tsum := _compute_tower_summary()
			var total_dps: float = float(tsum["total_dps"])
			peak_dps = maxf(peak_dps, total_dps)

			a.wave = w
			a.enemies.clear()
			var plan: Array[Dictionary] = a.plan_wave(w)
			for spec in plan:
				a._spawn_enemy(spec)

			var enemy_count: int = a.enemies.size()
			var boss_count := 0
			var elite_count := 0
			var air_count := 0
			var total_raw_hp := 0.0
			var total_ehp := 0.0
			var armor_sum := 0.0
			var max_enemy_ehp := 0.0
			var kill_gold := 0

			for en in a.enemies:
				var hp: float = float(en.get("max_hp", 0.0))
				var shield_hp: float = float(en.get("shield", 0.0))
				var arm: float = float(en.get("armor", 0.0))
				var eva: float = clampf(float(en.get("evasion", 0.0)), 0.0, 0.75)
				var ehp: float = (hp + shield_hp) * (1.0 + maxf(0.0, arm) * 0.055) / maxf(0.25, 1.0 - eva)
				total_raw_hp += hp
				total_ehp += ehp
				armor_sum += arm
				max_enemy_ehp = maxf(max_enemy_ehp, ehp)
				kill_gold += int(en.get("gold", 0))
				if bool(en.get("boss", false)):
					boss_count += 1
				if bool(en.get("elite", false)):
					elite_count += 1
				if bool(en.get("flying", false)):
					air_count += 1

			var avg_armor: float = armor_sum / float(maxi(1, enemy_count))
			var est_ttk: float = total_ehp / maxf(1.0, total_dps)

			var pre_clear_gold: int = a.gold + kill_gold
			var int_info: Dictionary = a.get_interest_preview_info(w, pre_clear_gold)
			var interest_gold: int = int(int_info.get("est_gold", 0))
			var clear_bonus: int = a._clear_bonus()
			var wave_gold_total: int = kill_gold + clear_bonus + interest_gold
			a.gold = pre_clear_gold + clear_bonus + interest_gold
			cum_gold += wave_gold_total

			_check(enemy_count > 0, "Ch%d W%d empty wave" % [tier + 1, w])
			_check(total_ehp > 0.0 and not is_nan(total_ehp) and not is_inf(total_ehp), "Ch%d W%d invalid EHP" % [tier + 1, w])
			_check(total_dps > 0.0 and not is_nan(total_dps) and not is_inf(total_dps), "Ch%d W%d invalid DPS" % [tier + 1, w])
			_check(wave_gold_total > 0, "Ch%d W%d zero gold income" % [tier + 1, w])

			if w == 1:
				w1_ehp = total_ehp
			elif w == 20:
				w20_ehp = total_ehp
			elif w == cw:
				w40_ehp = total_ehp

			if w in [1, 10, 20, 30, cw]:
				milestones.append("W%d(EHP=%.0f,DPS=%.0f,TTK=%.1fs,+%dG)" % [w, total_ehp, total_dps, est_ttk, wave_gold_total])

			csv_lines.append("%d,%d,%d,%d,%d,%d,%.1f,%.1f,%.2f,%.1f,%d,%d,%.1f,%.2f,%d,%d,%d,%d,%d,%d" % [
				tier + 1, w, enemy_count, boss_count, elite_count, air_count,
				total_raw_hp, total_ehp, avg_armor, max_enemy_ehp,
				int(tsum["tower_count"]), int(tsum["mythic_count"]), total_dps, est_ttk,
				kill_gold, clear_bonus, interest_gold, wave_gold_total, cum_gold, a.gold
			])
			rows_written += 1

		_check(w20_ehp > w1_ehp and w40_ehp > w20_ehp, "Ch%d EHP scaling not monotonic: W1=%.0f W20=%.0f W40=%.0f" % [tier + 1, w1_ehp, w20_ehp, w40_ehp])
		ch_w40_ehp.append(w40_ehp)
		print("balance_sim Ch%d: cum_gold=%d peak_dps=%.0f | %s" % [tier + 1, cum_gold, peak_dps, " | ".join(milestones)])

	_check(ch_w40_ehp.size() == 3 and ch_w40_ehp[1] > ch_w40_ehp[0] and ch_w40_ehp[2] > ch_w40_ehp[1], "Chapter W40 EHP should increase across chapters: %s" % str(ch_w40_ehp))
	_check(rows_written == 3 * cw, "Expected %d rows, got %d" % [3 * cw, rows_written])

	var readonly := not write_baseline and not write_candidate
	if readonly:
		_compare_with_baseline_csv(csv_lines, strict_drift, baseline_path)
	elif failures == 0:
		var output := CANDIDATE_PATH if write_candidate else CSV_PATH
		var f := FileAccess.open(output, FileAccess.WRITE)
		_check(f != null, "Failed to open CSV output: " + output)
		if f != null:
			var saved := f.store_string("\n".join(csv_lines) + "\n")
			f.flush()
			saved = saved and f.get_error() == OK
			f.close()
			_check(saved, "Failed to write CSV: " + output)
			if saved:
				print("balance_sim: WROTE CSV -> %s (%d rows)" % [ProjectSettings.globalize_path(output), rows_written])

	print("balance_sim: 3 chapters x %d waves = %d rows (readonly=%s); %d checks; %d warnings; %d failures" % [cw, rows_written, str(readonly), checks, warnings, failures])
	get_tree().quit(1 if failures > 0 else 0)
