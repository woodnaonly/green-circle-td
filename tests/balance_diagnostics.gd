extends "res://tests/balance_sim.gd"

# Standalone, fixed-seed probes. Pass -- --strict to gate on observed anomalies.
func _ready() -> void:
	AudioManager.set_sfx_enabled(false)
	AudioManager.set_bgm_enabled(false)
	_reset_meta_zero()
	# Keep the first-fusion achievement from saving synthetic progress.
	GameData.mythic_fused_once = true
	a = Arena.new()
	add_child(a)
	a.size = Vector2(1280, 720)
	a.set_process(false)
	await get_tree().process_frame
	for hammer in [false, true]:
		for lv in [3, 5]:
			_probe_bond(lv, hammer)
	_probe_expiry()
	_probe_weak_refresh()
	_probe_spread()
	_probe_final_spread()
	_probe_credit()
	_probe_mixed_credit()
	for dot in [false, true]:
		_probe_phase_shield(dot)
	for source in ["poison", "venom_lord", "plague_cloud", "plague_doom", "wither_altar"]:
		_probe_last_tick(source)
	for replacement in ["rebuild", "fusion", "partner"]:
		for airborne in [false, true]:
			_probe_retired_source(replacement, airborne)
	print("balance_diagnostics: seed=%d, %d fixture checks, %d failures, %d anomalies" % [SIM_SEED, checks, failures, warnings])
	get_tree().quit(1 if failures > 0 or (warnings > 0 and "--strict" in OS.get_cmdline_user_args()) else 0)

func _setup_pair(left: String, right: String) -> Array[int]:
	a.start_battle(0, false, false)
	a.set_battle_seed(SIM_SEED)
	a.gold = 10000
	a.hammers = 8
	var pair := _find_adjacent_non_vip_pair()
	_check(a.build_tower(pair[0], left) and a.build_tower(pair[1], right), "Pair construction failed")
	return pair

func _upgrade(pi: int, lv: int, branch: String, hammer := false) -> void:
	for step in range(2, lv + 1):
		_check(a.upgrade_tower(pi, hammer, false), "Upgrade failed at %d" % step)
		if step == 4:
			a.choose_branch(pi, branch)

func _target(pos: Vector2, boss := false) -> Dictionary:
	a._spawn_enemy({"id": "lich_lord" if boss else "grunt", "boss": boss, "loop": 0})
	var en: Dictionary = a.enemies.back()
	en.pos = pos
	en.hp = 100000.0
	en.max_hp = en.hp
	# Keep armor positive after shred so existing stacks cannot amplify a true-damage tick.
	en.armor = 20.0
	en.evasion = 0.0
	en.shield_taps = 0
	en.shield = 0.0
	en.freeze_timer = 60.0
	return en

func _fire(pi: int, airborne := false) -> float:
	# Force only the selected pad to fire; read its actual cooldown with no carry.
	for pad in a.pads:
		pad.cd = 1.0
	a.pads[pi].cd = 0.0
	a._update_towers(0.0)
	var expected := 1 if a.pads[pi].mythic_id == "" else 0
	_check(a.projectiles.size() == expected and a.pads[pi].cd > 0.0, "Expected one shot from pad %d" % pi)
	if not airborne:
		a._update_projectiles(0.5)
		_check(a.projectiles.is_empty(), "Shot did not land")
	return float(a.pads[pi].cd)

func _bond_sample(pi: int) -> Dictionary:
	if a.enemies.is_empty():
		_target(a.pads[pi].pos + Vector2(30, 0))
	var cd := _fire(pi)
	var stats := a.get_pad_tower_stats(pi)
	_check(is_equal_approx(cd, stats.rate), "Panel attack interval disagrees with live shot")
	return {"strength": a.get_bond_strength("storm_hunt"), "cd": cd, "dps": stats.dps,
		"links": a._fusion_pairs.size(), "candidates": a.get_fusion_candidates(pi).size()}

func _probe_bond(lv: int, hammer: bool) -> void:
	var pair := _setup_pair("archer", "lightning")
	_check(is_equal_approx(a.get_bond_strength("storm_hunt"), 0.35), "Lv1 storm_hunt missing")
	_upgrade(pair[0], lv, "sniper", hammer)
	_check(is_equal_approx(a.get_bond_strength("storm_hunt"), 0.35) and a._fusion_pairs.is_empty(), "Single upgrade raised pair bonus")
	_upgrade(pair[1], lv, "chain_storm", hammer)
	var before := _bond_sample(pair[0])
	var snapshot := a.serialize_battle().duplicate(true)
	for pi in range(a.pads.size()):
		if not pair.has(pi):
			_check(a.build_tower(pi, "poison"), "Unrelated construction failed")
			break
	var built := _bond_sample(pair[0])
	a.restore_battle(snapshot)
	var restored := _bond_sample(pair[0])
	var expected := 1.0 if lv == 5 else 0.70
	var label := "%s Lv%d" % ["hammer" if hammer else "gold", lv]
	_check(is_equal_approx(restored.strength, expected) and is_equal_approx(restored.cd, built.cd), "Reference mismatch: " + label)
	_check(before.candidates == (1 if lv == 5 else 0) and restored.links == before.candidates, "Recipe mismatch: " + label)
	print("DIAG | %s | upgrade/build/restore strength=%.2f/%.2f/%.2f cd=%.5f/%.5f/%.5f dps=%.1f/%.1f/%.1f links=%d/%d/%d candidates=%d" % [
		label, before.strength, built.strength, restored.strength, before.cd, built.cd, restored.cd,
		before.dps, built.dps, restored.dps, before.links, built.links, restored.links, before.candidates])
	if not is_equal_approx(before.strength, expected) or not is_equal_approx(before.cd, restored.cd) or not is_equal_approx(before.dps, restored.dps):
		_warn("Upgrade left stale storm_hunt: " + label)
	if before.links != before.candidates:
		_warn("Fusion links disagree with available recipes: " + label)

func _probe_expiry() -> void:
	var pair := _setup_pair("poison", "poison")
	_upgrade(pair[0], 5, "venom_lord")
	var pos: Vector2 = a.pads[pair[0]].pos.lerp(a.pads[pair[1]].pos, 0.5)
	var en := _target(pos)
	for i in range(4):
		_fire(pair[0])
	var strong := float(en.poison_dps)
	for i in range(100):
		a._update_enemies(0.05)
	_check(en.poison_timer == 0.0 and strong > 0.0, "Strong venom did not expire at 100 x 50ms")
	var residual := float(en.poison_dps)
	if residual != 0.0:
		_warn("Expired poison retained a nonzero DPS")
	_fire(pair[1])
	var hp := float(en.hp)
	a._update_enemies(0.1)
	var tick := hp - float(en.hp)
	pair = _setup_pair("poison", "poison")
	_upgrade(pair[0], 5, "venom_lord")
	en = _target(pos)
	_fire(pair[1])
	hp = float(en.hp)
	a._update_enemies(0.1)
	var fresh_tick := hp - float(en.hp)
	_check(fresh_tick > 0.0, "Fresh poison tick missing")
	print("DIAG | venom Lv5 x4 then 5s idle | strong=%.2f expired=%.2f Lv1 100ms tick after/fresh=%.3f/%.3f" % [strong, residual, tick, fresh_tick])
	if not is_equal_approx(tick, fresh_tick):
		_warn("Expired venom changed a subsequent Lv1 tick")

func _probe_weak_refresh() -> void:
	var pair := _setup_pair("poison", "poison")
	_upgrade(pair[0], 5, "venom_lord")
	var en := _target(a.pads[pair[0]].pos.lerp(a.pads[pair[1]].pos, 0.5))
	for i in range(4):
		_fire(pair[0])
	var strong := float(en.poison_dps)
	_check(not a.sell_tower(pair[0]) and a.sell_tower(pair[0]), "Failed to retire strong poison")
	var retired_before := a._retired_dmg_total
	for second in range(1, 5):
		a._update_enemies(1.0)
		_fire(pair[1])
		_check(is_equal_approx(en.poison_dps, strong), "Weak shot displaced active strong poison")
	a._update_enemies(1.1)
	var retired_delta := a._retired_dmg_total - retired_before
	print("DIAG | sold Lv5 + 4 Lv1 shots | 5.1s remaining DPS=%.2f retired=%.3f expected=%.3f" % [en.poison_dps, retired_delta, strong * 5.0])
	if en.poison_timer != 0.0 or en.poison_dps != 0.0 or not is_equal_approx(retired_delta, strong * 5.0):
		_warn("Lower-cap shots extended a retired tower's poison")

func _probe_spread() -> void:
	var pair := _setup_pair("poison", "poison")
	_upgrade(pair[0], 5, "venom_lord")
	_upgrade(pair[1], 4, "plague_cloud")
	var victim := _target(a.pads[pair[0]].pos + Vector2(30, 0))
	for i in range(4):
		_fire(pair[0])
	a._update_enemies(4.0)
	var carrier := _target(a.pads[pair[1]].pos + Vector2(30, 0))
	# Put the carrier first in target priority, then bring it next to the victim.
	carrier.dist = 1000.0
	carrier.laps = 0.4
	_fire(pair[1])
	_check(carrier.get("plague_contagion", false) and carrier.poison_dps > 0.0, "Cloud shot missed the carrier")
	var before := float(victim.poison_dps)
	carrier.pos = victim.pos + Vector2(10, 0)
	var fresh := _target(victim.pos + Vector2(20, 0))
	var expected_spread := float(carrier.poison_dps) * 0.85 * 0.35
	var credit_before := float(a.pads[pair[1]].dealt_dmg)
	var hp_before := float(victim.hp) + float(fresh.hp)
	a._apply_damage(carrier, 200000.0, "archer", true)
	a._update_enemies(0.0)
	_check(a.enemies.size() == 2 and victim.hp > 0.0 and victim.poison_timer > 0.0, "Carrier was not killed in isolation")
	_check(is_equal_approx(fresh.poison_dps, expected_spread) and is_equal_approx(fresh.poison_timer, 3.5), "Missing contagion on clean target")
	var burst := hp_before - float(victim.hp) - float(fresh.hp)
	if burst <= 0.0 or not is_equal_approx(burst, float(a.pads[pair[1]].dealt_dmg) - credit_before):
		_warn("Cloud death burst not credited to the cloud source")
	print("DIAG | Lv4 cloud death next to active Lv5 venom | carrier=%.2f victim before/after=%.2f/%.2f" % [carrier.poison_dps, before, victim.poison_dps])
	if victim.poison_dps < before:
		_warn("Weak death spread reduced existing stronger poison")
	if not is_equal_approx(victim.poison_timer, 1.0):
		_warn("Weak death spread extended stronger poison")
	var strong_before := float(a.pads[pair[0]].dealt_dmg)
	var cloud_before := float(a.pads[pair[1]].dealt_dmg)
	a._update_enemies(0.1)
	if not is_equal_approx(float(a.pads[pair[0]].dealt_dmg) - strong_before, before * 0.1):
		_warn("Weak death spread stole stronger poison credit")
	if not is_equal_approx(float(a.pads[pair[1]].dealt_dmg) - cloud_before, expected_spread * 0.1):
		_warn("Freshly spread poison did not retain the carrier's source")

func _probe_final_spread() -> void:
	var pair := _setup_pair("poison", "archer")
	_upgrade(pair[0], 4, "plague_cloud")
	var carrier := _target(a.pads[pair[0]].pos + Vector2(30, 0))
	_fire(pair[0])
	_check(carrier.get("plague_contagion", false) and carrier.poison_timer > 0.025, "Missing contagious carrier")
	var dps := float(carrier.poison_dps)
	a._update_enemies(float(carrier.poison_timer) - 0.025)
	carrier.hp = dps * 0.01
	# Added last so the bystander is updated before the carrier dies.
	var fresh := _target(carrier.pos + Vector2(10, 0))
	a._update_enemies(0.1)
	_check(a.enemies.size() == 1 and carrier.hp <= 0.0, "Final tick failed to kill the carrier")
	if not is_equal_approx(fresh.poison_dps, dps * 0.85 * 0.35) or fresh.hp >= fresh.max_hp:
		_warn("Lethal final tick lost contagion")

func _probe_credit() -> void:
	var pair := _setup_pair("poison", "archer")
	var en := _target(a.pads[pair[0]].pos.lerp(a.pads[pair[1]].pos, 0.5))
	_fire(pair[0])
	_fire(pair[1])
	var poison := float(a.pads[pair[0]].dealt_dmg)
	var archer := float(a.pads[pair[1]].dealt_dmg)
	var hp := float(en.hp)
	a._update_enemies(0.1)
	var tick := hp - float(en.hp)
	var poison_delta := float(a.pads[pair[0]].dealt_dmg) - poison
	var archer_delta := float(a.pads[pair[1]].dealt_dmg) - archer
	_check(tick > 0.0 and is_equal_approx(tick, poison_delta + archer_delta), "Tick accounting mismatch")
	print("DIAG | poison then archer | 100ms tick=%.3f credited poison=%.3f archer=%.3f" % [tick, poison_delta, archer_delta])
	if not is_equal_approx(tick, poison_delta):
		_warn("Poison tick credited to another tower")
	en.hp = tick * 0.5
	a._update_enemies(0.1)
	_check(a.enemies.is_empty(), "Expected poison kill")
	if a.pads[pair[0]].kills != 1 or a.pads[pair[1]].kills != 0:
		_warn("Poison kill credited to another tower")

func _probe_mixed_credit() -> void:
	var pair := _setup_pair("poison", "poison")
	for pi in pair:
		_upgrade(pi, 5, "venom_lord")
	var en := _target(a.pads[pair[0]].pos.lerp(a.pads[pair[1]].pos, 0.5))
	for i in range(3):
		_fire(pair[0])
	var left := float(en.poison_dps)
	_fire(pair[1])
	var right := float(en.poison_dps) - left
	_check(left > right and right > 0.0, "Expected two distinct contributions to stacked venom")
	var before_left := float(a.pads[pair[0]].dealt_dmg)
	var before_right := float(a.pads[pair[1]].dealt_dmg)
	a._update_enemies(0.1)
	var left_credit := float(a.pads[pair[0]].dealt_dmg) - before_left
	var right_credit := float(a.pads[pair[1]].dealt_dmg) - before_right
	print("DIAG | capped venom shares | expected=%.3f/%.3f credited=%.3f/%.3f" % [left * 0.1, right * 0.1, left_credit, right_credit])
	if not is_equal_approx(left_credit, left * 0.1) or not is_equal_approx(right_credit, right * 0.1):
		_warn("Stacked venom damage did not follow each tower's actual contribution")
	# Selling a Lv5 tower requires confirmation; only its share retires.
	_check(not a.sell_tower(pair[0]) and a.sell_tower(pair[0]), "Failed confirmed sale of the first contributor")
	var retired_before := a._retired_dmg_total
	before_right = float(a.pads[pair[1]].dealt_dmg)
	a._update_enemies(0.1)
	if not is_equal_approx(a._retired_dmg_total - retired_before, left * 0.1) or not is_equal_approx(float(a.pads[pair[1]].dealt_dmg) - before_right, right * 0.1):
		_warn("Selling one contributor changed the other tower's share")

func _probe_phase_shield(dot: bool) -> void:
	var pair := _setup_pair("poison", "archer")
	var en := _target(a.pads[pair[0]].pos.lerp(a.pads[pair[1]].pos, 0.5), true)
	var pi := pair[0] if dot else pair[1]
	var source := "poison" if dot else "archer"
	if dot:
		_fire(pi)
	# Cross the first phase while also consuming the old shield's last fraction.
	var threshold := float(en.phase_shields[0]) * float(en.max_hp)
	en.hp = threshold + 0.25
	en.shield = 0.25
	var pool := float(en.hp) + float(en.shield)
	var pad_before := float(a.pads[pi].dealt_dmg)
	var global_before := float(a.damage_stats[source])
	if dot:
		a._update_enemies(0.1)
	else:
		_fire(pi)
	_check(en.hp < threshold and en.shield > 0.25 and en.phase_shields.size() == 1, "Did not cross a shield phase: " + source)
	var consumed := pool - float(en.hp)
	var pad_delta := float(a.pads[pi].dealt_dmg) - pad_before
	var global_delta := float(a.damage_stats[source]) - global_before
	print("DIAG | %s phase shield | consumed=%.3f pad=%.3f global=%.3f" % [source, consumed, pad_delta, global_delta])
	if not is_equal_approx(consumed, pad_delta) or not is_equal_approx(consumed, global_delta):
		_warn("New phase shield canceled damage credit: " + source)

func _probe_last_tick(source: String) -> void:
	var mythic := GameData.MYTHIC_TOWERS.has(source)
	var partner := str(GameData.MYTHIC_TOWERS[source].p2) if mythic else "archer"
	var pair := _setup_pair("poison", partner)
	if mythic:
		_upgrade(pair[0], 5, "venom_lord")
		_upgrade(pair[1], 5, str(GameData.TOWERS[partner].branches[0].id))
		_check(a.fuse_mythic(pair[0], pair[1], source), "Fusion failed: " + source)
		_check(a.build_tower(pair[1], "archer"), "Archer missing: " + source)
	elif source != "poison":
		_upgrade(pair[0], 5, source)
	# A legacy deployment has no serials, live enemies or projectiles.
	var legacy := a.serialize_battle().duplicate(true)
	for pad in legacy.pads:
		pad.erase("tower_serial")
	a.restore_battle(legacy)
	var en := _target(a.pads[pair[0]].pos.lerp(a.pads[pair[1]].pos, 0.5))
	_fire(pair[0])
	_fire(pair[1])
	var dps := float(en.poison_dps)
	var duration := float(en.poison_timer)
	_check(dps > 0.0 and duration > 0.025 and en.last_hit_pad == pair[1], "Missing poison or archer follow-up: " + source)
	var initial_credit := float(a.pads[pair[0]].dealt_dmg)
	a._update_enemies(duration - 0.025)
	var credit_before := float(a.pads[pair[0]].dealt_dmg)
	if not is_equal_approx(credit_before - initial_credit, dps * (duration - 0.025)):
		_warn("Archer stole active poison credit: " + source)
	var hp := float(en.hp)
	a._update_enemies(0.1)
	var tick := hp - float(en.hp)
	var credit := float(a.pads[pair[0]].dealt_dmg) - credit_before
	print("DIAG | %s | last 25ms tick=%.3f expected=%.3f source=%.3f" % [source, tick, dps * 0.025, credit])
	if not is_equal_approx(tick, dps * 0.025) or not is_equal_approx(tick, credit):
		_warn("Incorrect partial final tick or owner: " + source)
	if en.poison_timer != 0.0 or en.poison_dps != 0.0 or en.get("plague_contagion", false):
		_warn("Stale poison after final tick: " + source)
	var bystander := _target(en.pos + Vector2(10, 0))
	a._apply_damage(en, 200000.0, "archer", true)
	a._update_enemies(0.1)
	if bystander.hp != bystander.max_hp or bystander.poison_timer > 0.0:
		_warn("Death after poison expiry still spread contagion: " + source)

func _probe_retired_source(replacement: String, airborne: bool) -> void:
	var label := replacement + (" in flight" if airborne else " after impact")
	var pair := _setup_pair("poison", "cannon")
	if replacement != "rebuild":
		_upgrade(pair[0], 5, "venom_lord")
		_upgrade(pair[1], 5, "siege_breaker")
	var en := _target(a.pads[pair[0]].pos + Vector2(30, 0))
	_fire(pair[0], airborne)
	if replacement == "rebuild":
		_check(a.sell_tower(pair[0]), "Failed to sell poison")
	else:
		var main := 0 if replacement == "fusion" else 1
		_check(a.fuse_mythic(pair[main], pair[1 - main], "plague_doom"), "Failed to fuse poison: " + replacement)
	if replacement != "fusion":
		_check(a.build_tower(pair[0], "poison"), "Failed to reuse poison pad: " + replacement)
	var retired_before := a._retired_dmg_total
	var global_before := float(a.damage_stats.poison)
	var hp := float(en.hp)
	if airborne:
		a._update_projectiles(0.5)
		_check(a.projectiles.is_empty() and en.hp < hp, "Original shot failed to land: " + label)
	_check(en.poison_dps > 0.0, "Missing original poison: " + label)
	var after_impact := float(en.hp)
	a._update_enemies(0.1)
	var tick := after_impact - float(en.hp)
	_check(tick > 0.0 and is_equal_approx(hp - float(en.hp), float(a.damage_stats.poison) - global_before), "Missing global residual damage: " + label)
	if not is_equal_approx(hp - float(en.hp), a._retired_dmg_total - retired_before):
		_warn("Retired tower damage missing from totals: " + label)
	en.hp = tick * 0.5
	a._update_enemies(0.1)
	_check(a.enemies.is_empty(), "Retired poison failed to kill: " + label)
	if a._retired_kills_total != 1:
		_warn("Retired tower kill missing from totals: " + label)
	for pi in pair:
		if a.pads[pi].dealt_dmg != 0.0 or a.pads[pi].kills != 0:
			_warn("Old poison credited to a replacement pad: " + label)
