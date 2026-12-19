# Use tests/scout.sh to isolate test saves from the user's profile.
extends Node

var failures := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)

func _ready() -> void:
	if OS.get_environment("GREEN_CIRCLE_SCOUT_TEST") != "1":
		push_error("Run via tests/scout.sh with isolated save data")
		get_tree().quit(1)
		return
	get_window().size = Vector2i(1280, 720)
	AudioManager.set_sfx_enabled(false)
	AudioManager.set_bgm_enabled(false)
	var game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	var a: Arena = game.arena
	a.set_process(false)
	await get_tree().process_frame
	await _test_skills(game, a)
	await _test_gates(game, a)
	get_window().size = Vector2i(800, 360)
	game._show_lobby()
	await get_tree().process_frame
	await _test_skills(game, a)
	await _test_gates(game, a)
	get_window().size = Vector2i(1280, 720)
	await get_tree().process_frame
	var reports := 0
	var cw: int = GameData.CAMPAIGN_WAVES
	for tier in range(3):
		game._enter_battle(tier, false, false)
		await get_tree().process_frame
		for w in range(1, cw + 16):
			a.wave = w - 1
			a.endless_mode = w > cw
			a.in_wave = false
			a.spawn_queue.clear()
			var forecast := a.scout_next_wave()
			var expected := a.plan_wave(w)
			check(a.spawn_queue.is_empty(), "scout changed queue")
			a.launch_next_wave()
			check(expected == a.spawn_queue, "plan/order W%d" % w)
			var tally := {}
			var air := 0
			var elite := 0
			var vanguard := 0
			for spec in a.spawn_queue:
				tally[spec.id] = tally.get(spec.id, 0) + 1
				if GameData.ENEMIES[spec.id].get("flying", false):
					air += 1
				if spec.get("elite", false):
					elite += 1
				if spec.get("vanguard", false):
					vanguard += 1
					var expected_id := "knight" if w == 13 else ("troll" if w == 12 else "gargoyle")
					check(spec.id == expected_id and spec.elite and not spec.boss and spec.speed_mul > 1.0, "vanguard spec W%d" % w)
				check(spec.loop < a.loops.size(), "missing lane")
			var gate_counts := {}
			for entry in a.spawn_queue:
				gate_counts[entry.loop] = gate_counts.get(entry.loop, 0) + 1
			check(gate_counts == forecast.gates, "gate forecast W%d" % w)
			check(tally == forecast.counts and air == forecast.air and elite == forecast.elite, "scout W%d" % w)
			var expected_vanguard := 3 if w in [11, 12] else (5 if w in [13, 14] else 0)
			check(vanguard == forecast.vanguard and vanguard == expected_vanguard, "vanguard forecast W%d" % w)
			check(not a.can_call_next_wave(), "overlap during spawn")
			if w == 20:
				check(tally.get("frost_wyrm", 0) == 1 and air > tally.gargoyle, "air boss")
			if w == cw:
				check(a.scout_next_wave().is_empty(), "phantom campaign W%d" % (cw + 1))
			reports += 1
		a.cycle_zoom_preset()
		check(is_equal_approx(a.cam_zoom, 1.35), "close preset")
		a.cycle_zoom_preset()
		check(a.cam_zoom * a.world_w <= a.size.x and a.cam_zoom * a.world_h <= a.size.y, "map clipped tier %d" % tier)
		a.cycle_zoom_preset()
		check(is_equal_approx(a.cam_zoom, a.get_default_zoom()), "standard preset")

	game._enter_battle(2, false, false)
	a.wave = 24
	for lang in ["zh_cn", "zh_tw", "en"]:
		I18n.set_lang(lang)
		game._refresh_live_counters()
		await get_tree().process_frame
		await get_tree().process_frame
		check(game.scout_row.get_child_count() == 9, "missing portraits")
		check(game.scout_panel.size.x <= 366, "scout width %s: %s" % [lang, game.scout_panel.size])
		for portrait in game.scout_row.get_children().slice(1):
			check(portrait.texture != null, "missing strip")
	a.wave = 19
	var center := a.size * 0.5
	a.cam_center = Vector2(a.world_w, a.world_h) * 0.5
	a.set_zoom_at_screen(1.5, center)
	var anchor := a.screen_to_world(center)
	a._on_pointer_down(0,center)
	a._on_pointer_move(0,center + Vector2(48,0))
	check(a.world_to_screen(anchor).distance_to(center+Vector2(48,0)) < 0.1, "lost first pan motion")
	a._on_pointer_down(1,center + Vector2(-48,0))
	a._on_pointer_move(1,center + Vector2(-96,0))
	a._on_pointer_up(0,center)
	a._on_pointer_up(1,center)
	check(a.cam_zoom > 1.5 and a._touches.is_empty(), "pinch")
	a.launch_next_wave()
	a.spawn_queue.clear()
	a._spawn_enemy({"id":"frost_wyrm", "boss":true})
	a._check_wave_or_overflow(100)
	check(a.wave == 20 and not a.can_call_next_wave(), "boss settlement bypass")
	var mob := a.enemies[0]
	var before := a._enemy_draw_position(mob,86)
	a._apply_damage(mob,mob.max_hp * 0.1,"hero",true)
	check(a._enemy_draw_position(mob,86) != before, "missing recoil")
	mob.freeze_timer = 2.0
	var anim: float = mob.anim_t
	a._update_enemies(0.25)
	check(mob.anim_t == anim and mob.recoil == 0, "freeze or hit decay")
	await get_tree().process_frame

	for forced in [false,true]:
		game._enter_battle(0,false,false)
		game.hud_next_wave_btn.pressed.emit()
		while not a.spawn_queue.is_empty():
			a._update_spawner(1)
		var early := a.overlap_gold()
		a.wave_overtime *= 0.5
		var late := a.overlap_gold()
		var timeout := a.overlap_gold(true)
		check(early > late and late > timeout, "decaying reward")
		game._refresh_live_counters()
		check(game.hud_shield_lbl.text.contains("+%dG" % late), "shown vs paid")
		var old := a.gold
		if forced:
			a._check_wave_or_overflow(100)
		else:
			game.hud_next_wave_btn.pressed.emit()
		check(a.gold == old + (timeout if forced else late) and a.wave == 2, "reward paid")
		a.launch_next_wave()
		check(a.wave == 2, "repeat tap")
	game._enter_battle(0,false,true)
	game._refresh_live_counters()
	check(not game.scout_panel.visible and not a.can_call_next_wave() and a.vault_prep_timer == 12.0 and a.spawn_queue.is_empty(), "vault prep")
	a.start_vault_now()
	game._refresh_live_counters()
	check(a.vault_prep_timer == 0.0 and a.spawn_queue.size() == 24, "vault")
	game._enter_battle(1,true,false)
	game._refresh_live_counters()
	check(game.scout_panel.visible and a.scout_next_wave().wave == GameData.CAMPAIGN_WAVES + 1, "endless")
	a.launch_next_wave()
	for tick in range(180):
		a._process(1.0 / 60.0)
	check(a.enemies.size() > 0 or a.spawn_queue.size() < 32, "simulation did not advance")
	_test_vanguard_control(a)
	_test_audit_fixes(a)
	_test_endless_settlement_rank(a)
	await get_tree().process_frame
	print("scout: %d plans, 3 languages, overlap, gesture and mode checks; %d failures" % [reports, failures])
	get_tree().quit(1 if failures else 0)

func _test_vanguard_control(a: Arena) -> void:
	a.start_battle(0, false, false)
	a.wave = 14
	var wave_plan := a.plan_wave(a.wave)
	var leaders := wave_plan.filter(func(spec: Dictionary) -> bool: return spec.get("vanguard", false))
	check(not leaders.is_empty(), "W14 vanguard missing")
	if leaders.is_empty():
		return
	a._spawn_enemy(leaders[0])
	a._spawn_enemy({"id": "gargoyle", "elite": true})
	var leader: Dictionary = a.enemies[0]
	var regular: Dictionary = a.enemies[1]
	check(leader.get("vanguard", false) and not regular.get("vanguard", false) and leader.spd > regular.spd, "vanguard spawn stats")
	for en in [leader, regular]:
		a._apply_slow(en, 0.5, 2.0)
	a._update_enemies(0.25)
	check(is_equal_approx(leader.dist / (leader.spd * 0.25), 1.0 - 0.5 * Arena.VANGUARD_CC_MULT), "vanguard slow resistance")
	check(is_equal_approx(regular.dist / (regular.spd * 0.25), 0.5), "ordinary slow changed")
	for cc in ["freeze", "stun"]:
		a._apply_hard_cc(leader, cc, 1.0)
		a._apply_hard_cc(regular, cc, 1.0)
		var key: String = cc + "_timer"
		check(is_equal_approx(leader[key], Arena.VANGUARD_CC_MULT) and is_equal_approx(regular[key], 1.0), "vanguard " + cc + " resistance")

func _test_endless_settlement_rank(a: Arena) -> void:
	var saved_title := GameData.highest_endless_title
	var saved_records := GameData.best_waves.duplicate()
	var target := GameData.CAMPAIGN_WAVES + 25
	var captured: Array[Dictionary] = []
	var cb := func(_kind: String, stats: Dictionary) -> void: captured.append(stats)
	a.battle_ended.connect(cb)
	for cleared in [false, true]:
		captured.clear()
		GameData.highest_endless_title = "rank_c"
		a.start_battle(0, true, false)
		a.wave = target - 5
		a._on_wave_cleared()
		a.wave = target
		if cleared:
			a._on_wave_cleared()
		a._finish_battle("endless_over")
		var expected_grade := "SS" if cleared else "S"
		var expected_title := "rank_ss" if cleared else "rank_s"
		check(GameData.highest_endless_title == expected_title, "endless saved rank " + expected_grade)
		check(captured.size() == 1 and captured[0].wave == target and captured[0].grade == expected_grade \
			and captured[0].title_key == expected_title, "endless result rank " + expected_grade)
	a.battle_ended.disconnect(cb)
	GameData.highest_endless_title = saved_title
	GameData.best_waves = saved_records

func _test_audit_fixes(a: Arena) -> void:
	# P0-1A: Direct Endless 0-wave suicide yields 0 rewards
	var captured: Array = []
	var cb := func(_k: String, s: Dictionary) -> void: captured.append(s)
	a.battle_ended.connect(cb)
	a.start_battle(2, true, false)
	check(a.gold >= 27000 and a.relics_owned.has("frost_heart") and not a.relics_owned.has("goblin_ledger"), "P1-2 direct endless start")
	check(not a.allows_optional_bosses() and a.get_bounty_charges() == 0 and a.get_xp_charges() == 0,
		"P1-2 direct endless has no optional boss charges")
	a.launch_next_wave()
	a._finish_battle("endless_over")
	check(captured.size() == 1 and int(captured[0]["souls"]) == 0 and int(captured[0]["dust"]) == 0 and int(captured[0]["silver_keys"]) == 0 and int(captured[0]["gold_keys"]) == 0, "P0-1A direct endless 0-wave = 0 loot")
	# P0-1B: W40 Victory -> Continue Endless -> W41 lose yields 0 double loot; clearing W41 yields incremental loot
	captured.clear()
	a.start_battle(0, false, false)
	check(is_equal_approx(a.get_default_zoom(), 1.0), "P1-5 Ch1 default zoom 1.0")
	a.wave = GameData.CAMPAIGN_WAVES - 1
	a.launch_next_wave()
	a.spawn_queue.clear()
	a.enemies.clear()
	a._check_wave_or_overflow(0.0)
	check(captured.size() == 1 and int(captured[0]["souls"]) > 0 and a.campaign_reward_claimed, "P0-1B W40 victory settled once")
	a.continue_endless()
	check(not a.allows_optional_bosses(), "W40 continuation disables both optional bosses before relic choice")
	check(a._relic_modal_open or not a._pending_relics.is_empty(), "P0-1B W40 relic offered on continue_endless")
	a.battle_paused_by_modal = false
	a.launch_next_wave()
	a._finish_battle("endless_over")
	check(captured.size() == 2 and int(captured[1]["souls"]) == 0 and int(captured[1]["dust"]) == 0 and int(captured[1]["gold_keys"]) == 0, "P0-1B continue endless W41 lose = 0 double loot")
	# Now clear W41 and finish -> gets incremental W41 loot
	a.battle_paused_by_modal = false
	a.last_cleared_wave = GameData.CAMPAIGN_WAVES + 1
	a.run_souls_earned += 4
	a._finish_battle("endless_over")
	check(captured.size() == 3 and int(captured[2]["new_waves"]) == 1 and int(captured[2]["souls"]) > 0 and int(captured[2]["dust"]) > 0, "P0-1B endless incremental loot after clearing W41")
	a.battle_ended.disconnect(cb)
	# P0-4 & P1-3 & P2-4: Shrine gate, silver cost, paragon 30, Asc 2-10 tier==2 guard
	check(GameData.EXCHANGE_SILVER_DUST_COST == 250 and GameData.EXCHANGE_GOLD_DUST_COST == 900 and GameData.PARAGON_MAX_LV == 30, "P1-3 constants")
	var sv_tal := GameData.talents.duplicate(true)
	var sv_bw := GameData.best_waves.duplicate(true)
	var sv_souls := GameData.souls
	var sv_asc := GameData.max_ascension_unlocked
	GameData.talents = {"atk_mastery": 0, "econ_mastery": 0, "mythic_mastery": 0, "cap_mastery": 0}
	GameData.best_waves = {0: 40, 1: 40, 2: 0}
	GameData.souls = 1000
	check(not GameData.is_endgame_shrine_unlocked() and not GameData.can_upgrade_paragon() and not GameData.can_exchange_souls_for_gold_key(), "P0-4 shrine locked before Ch3/32 talents")
	GameData.max_ascension_unlocked = 1
	GameData.record_wave_progress(0, 40, 1, true)
	check(GameData.max_ascension_unlocked == 1, "P2-4 Ch1 cannot unlock Asc.2")
	GameData.record_wave_progress(2, 40, 1, true)
	check(GameData.max_ascension_unlocked == 2 and GameData.is_endgame_shrine_unlocked() and GameData.can_upgrade_paragon(), "P2-4 Ch3 unlocks Asc.2 & P0-4 shrine")
	GameData.talents = sv_tal
	GameData.best_waves = sv_bw
	GameData.souls = sv_souls
	GameData.max_ascension_unlocked = sv_asc
	# P0-5: Dynamic interest scaling & Econ Mastery efficacy
	a.start_battle(0, false, false)
	a.wave = 10
	a.gold = 500
	GameData.talents["econ_mastery"] = 0
	var i0: Dictionary = a.get_interest_preview_info(10, 500)
	GameData.talents["econ_mastery"] = 10
	var i10: Dictionary = a.get_interest_preview_info(10, 500)
	check(int(i10["est_gold"]) > int(i0["est_gold"]) + 10 and int(i0["t1"]) == int(i0["cap"]) * 5, "P0-5 dynamic interest scaling")
	GameData.talents["econ_mastery"] = int(sv_tal.get("econ_mastery", 0))
	# P0-6: Ch.3 geometry & econ_zone visual glow
	a.start_battle(2, false, false)
	var min_nb_right: int = 99
	for pi_r in range(a.pads.size()):
		var pr: Vector2 = a.pads[pi_r]["pos"]
		if pr.x > 3150.0:
			var nb_r: int = 0
			for pj_r in range(a.pads.size()):
				if pj_r != pi_r and pr.distance_to(a.pads[pj_r]["pos"]) <= 275.0:
					nb_r += 1
			min_nb_right = mini(min_nb_right, nb_r)
	check(min_nb_right >= 2, "P0-6 Ch3 right ring pads can fuse horizontally & vertically")
	var ez_idx: int = -1
	for pi_e in range(a.pads.size()):
		if bool(a.pads[pi_e]["econ_zone"]):
			ez_idx = pi_e
			break
	a.gold = 500
	a.build_tower(ez_idx, "archer")
	check(a._econ_zone_bonus > 0.0, "P0-6 econ_zone glow lights up for combat tower")
	# P0-7: Single-source APIs + true damage pierce = 0
	var comb := Arena.get_combined_reward_pct(10, ["greed_rush", "ironclad", "frenzy_loop"])
	check(int(comb["asc_pct"]) == 184 and is_equal_approx(float(comb["soul_total_mul"]), 3.94) and is_equal_approx(float(comb["dust_total_mul"]), 3.69) and is_equal_approx(float(comb["key_total_mul"]), 1.425), "P0-7 additive combined reward")
	check(int(Arena.get_star_break_step_pct(1)["dmg_pct"]) == 11 and int(Arena.get_star_break_step_pct(11)["dmg_pct"]) == 8, "P0-7 star break step")
	check(str(Arena.get_vault_rank_info(26000, 0)["grade"]) == "SSS" and str(Arena.get_vault_rank_info(12000, 0)["grade"]) == "S", "P1-6 vault rank info")
	# P1-1: Linear hammer discount
	a.start_battle(0, true, false)
	a.pads[0]["tower_id"] = "archer"
	a.pads[0]["mythic_id"] = "lunar_temple"
	a.pads[0]["p1"] = "archer"
	a.pads[0]["p2"] = "aura"
	a.pads[0]["level"] = 5
	a.pads[0]["star_lv"] = 7
	var lt_stats: Dictionary = a.get_pad_tower_stats(0)
	check(float(lt_stats["pierce"]) >= 5.0, "P0-7 true damage mythic retains armor-shred pierce")
	var h7_full: int = a.star_break_cost(0, 7)
	var h7_rem: int = a.star_break_hammer_gold_cost(0, 7)
	check(h7_full - h7_rem >= 2000 or h7_rem == 0, "P1-1 2-hammer linear discount >= 2000G")
	# P0-9: GemSystem slot-2 60% efficacy & signature(slot 0) / universal(slot 1) split
	check(is_equal_approx(GemSystem.get_slot_efficacy(0), 1.0) and is_equal_approx(GemSystem.get_slot_efficacy(1), 0.60), "P0-9 slot efficacy API")
	var sv_inv := GemSystem.inventory.duplicate(true)
	var sv_pre := GemSystem.presets.duplicate(true)
	GameData.best_waves[1] = GameData.CAMPAIGN_WAVES
	GemSystem.inventory = [
		{"uid": 901, "tower": "archer", "rarity": 4, "affix": "dmg_pct", "val": 0.16, "locked": false},
		{"uid": 902, "tower": "archer", "rarity": 4, "affix": "archer_dmg", "val": 0.28, "locked": false}
	]
	GemSystem.auto_equip_best()
	var arch_slots: Array = GemSystem.presets[GemSystem.active_preset]["archer"]
	check(int(arch_slots[0]) == 902 and int(arch_slots[1]) == 901, "P0-9 signature gem in slot 0 (100%) and universal gem in slot 1 (60%)")
	GemSystem.inventory = sv_inv
	GemSystem.presets = sv_pre
	# Optional boss CD & 3-charge stacking (unlocks at Wave 3 for both XP & Bounty)
	a.start_battle(0, false, false)
	check(a.allows_optional_bosses(), "campaign supports optional bosses before the W3 unlock")
	check(a.get_bounty_unlock_wave() == 3 and a.get_xp_unlock_wave() == 3, "optional bosses unlock at W3")
	check(a.get_bounty_max_charges() == 3 and a.get_xp_max_charges() == 3, "optional bosses max 3 charges")
	# Wave 1 & Wave 2: locked, 0 charges, CD does not tick
	for _w_pre in range(2):
		a.launch_next_wave()
		a.gold = 9999
		a._update_timers(120.0)
		check(a.get_bounty_charges() == 0 and a.get_xp_charges() == 0 and not a.can_summon_bounty() and not a.can_summon_xp_boss(), "optional bosses locked before W3")
		a.spawn_queue.clear()
		a.enemies.clear()
		a._on_wave_cleared()
		a.in_wave = false
	# Wave 3: unlocks immediately with 1/3 charges and active recharge CD
	a.launch_next_wave()
	a.gold = 9999
	check(a.wave == 3 and a.get_bounty_charges() == 1 and a.get_xp_charges() == 1, "W3 unlocks with 1 charge each")
	check(a.can_summon_bounty() and a.can_summon_xp_boss(), "both optional bosses summonable on W3")
	var bounty_interval := a.get_bounty_cd_duration()
	var xp_interval := a.get_xp_boss_cd_duration()
	check(is_equal_approx(a.bounty_cd, bounty_interval), "W3 starts Bounty recharge")
	check(is_equal_approx(a.xp_boss_cd, xp_interval), "W3 starts XP recharge")
	a._update_timers(xp_interval + 0.1)
	check(a.get_bounty_charges() == 1 and a.get_xp_charges() == 2, "XP recharges before Bounty")
	a._update_timers(bounty_interval * 2.0)
	check(a.get_bounty_charges() == 3 and a.bounty_cd == 0.0, "Bounty stacks up to cap 3")
	check(a.get_xp_charges() == 3 and a.xp_boss_cd == 0.0, "XP stacks up to cap 3")
	# Spend all 3 stacked XP charges sequentially while preserving CD progress
	check(a.summon_xp_boss() and a.get_xp_charges() == 2 and is_equal_approx(a.xp_boss_cd, a.get_xp_boss_cd_duration()), "1st XP summon starts CD")
	a._update_timers(10.0)
	var mid_xp_cd: float = a.xp_boss_cd
	check(a.summon_xp_boss() and a.get_xp_charges() == 1 and is_equal_approx(a.xp_boss_cd, mid_xp_cd), "2nd XP summon keeps CD progress")
	check(a.summon_xp_boss() and a.get_xp_charges() == 0 and not a.can_summon_xp_boss(), "3rd XP summon empties charges")
	# Spend all 3 stacked Bounty charges and verify wave-clear -8s bonus & recharge
	var bounty_stake: int = a.get_bounty_deposit()
	var gold_before_bounty: int = a.gold
	check(a.summon_bounty_boss() and a.summon_bounty_boss() and a.summon_bounty_boss(), "3 stacked Bounty summons succeed")
	check(a.get_bounty_charges() == 0 and not a.can_summon_bounty(), "Bounty empty after 3 summons")
	check(a.gold == gold_before_bounty - bounty_stake * 3, "all three summons pay the forecast deposit")
	var bounty: Dictionary = a.enemies.back()
	check(bounty.escape_duration == a.get_bounty_escape_time() and bounty.escape_timer == bounty.escape_duration, "summon uses forecast escape limit")
	var pre_clr_b_cd: float = a.bounty_cd
	var pre_clr_xp_cd: float = a.xp_boss_cd
	a._on_wave_cleared()
	check(is_equal_approx(a.bounty_cd, pre_clr_b_cd - 8.0), "wave clear advances Bounty recharge by 8s")
	check(is_equal_approx(a.xp_boss_cd, pre_clr_xp_cd - 8.0), "wave clear advances XP recharge by 8s")
	a._update_timers(a.xp_boss_cd + 0.1)
	check(a.get_bounty_charges() == 0 and a.get_xp_charges() == 1, "spent XP charge recharges independently")
	# Serialize / restore preserves the distinct charge states and cooldowns.
	var exp_b_ch: int = a.get_bounty_charges()
	var exp_xp_ch: int = a.get_xp_charges()
	var opt_snap: Dictionary = a.serialize_battle()
	var exp_xp_cd: float = a.xp_boss_cd
	var exp_b_cd: float = a.bounty_cd
	a.restore_battle(opt_snap)
	check(a.get_bounty_charges() == exp_b_ch and is_equal_approx(a.bounty_cd, exp_b_cd), "checkpoint preserves Bounty charges and CD")
	check(a.get_xp_charges() == exp_xp_ch and is_equal_approx(a.xp_boss_cd, exp_xp_cd), "checkpoint preserves XP charges and CD")
	a.launch_next_wave()
	a._update_timers(a.bounty_cd + 0.1)
	check(a.get_bounty_charges() == 1 and a.bounty_cd > 0.0, "spent Bounty charge recharges after restore")
	GameData.best_waves = sv_bw
	GameData.save_data()

func _mouse_at(pos: Vector2, pressed: bool, canceled := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.canceled = canceled
	event.position = pos
	event.global_position = pos
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	get_viewport().push_input(event, true)

func _tap(control: Control) -> void:
	var center := control.get_global_rect().get_center()
	_mouse_at(center, true)
	_mouse_at(center, false)

func _drag_to(control: Control, pos: Vector2) -> void:
	_mouse_at(control.get_global_rect().get_center(), true)
	_move_to(pos)

func _move_to(pos: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(move, true)

func _test_skills(game, a: Arena) -> void:
	# Exercise real GUI dispatch rather than calling the spell handler directly.
	await get_tree().process_frame
	for button in game.lobby_layer.find_children("*", "Button", true, false):
		if button.text.contains(I18n.t("start_campaign")) and not button.disabled:
			_tap(button)
			break
	await get_tree().process_frame
	check(game.battle_layer.visible, "campaign button")
	if not game.battle_layer.visible:
		return
	for lang in ["zh_cn", "zh_tw", "en"]:
		I18n.set_lang(lang)
		await get_tree().process_frame
		game._refresh_live_counters()
		for id in ["blizzard", "thunder"]:
			var orb = game.hud_blizzard_orb if id == "blizzard" else game.hud_thunder_orb
			check(orb.dimmed and orb.badge_txt == I18n.t("skill_empty"), "idle badge " + lang)
			check(a.get_global_rect().encloses(orb.get_global_rect()), "orb offscreen " + lang)
			for key in ["skill_empty", "skill_ready"]:
				var text_width := I18n.main_font.get_string_size(I18n.t(key), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				check(text_width + 6.0 <= orb.size.x, "orb text clipped " + lang)
			_tap(orb)
			check(game.toast_label.text == I18n.t("skill_wait_" + id), "waiting hint " + id + lang)
			check(not a.bullet_time_active and a.skill_cds[id] == 0.0, "empty tap " + id)
			check(not a.cast_skill_at(id, a.hero.pos) and a.skill_cds[id] == 0.0, "direct empty " + id)

	_tap(game.hud_next_wave_btn)
	check(a.in_wave and a.enemies.is_empty(), "queued wave must not count as a target")
	_tap(game.hud_blizzard_orb)
	check(a.skill_cds.blizzard == 0.0, "queued enemy spent cooldown")
	a._update_spawner(1.0)
	game._refresh_live_counters()
	check(a.enemies.size() > 0 and game.hud_blizzard_orb.badge_txt == I18n.t("skill_ready"), "spawn enables casting")
	if a.enemies.is_empty():
		return
	var first := a.enemies[0]
	var pos: Vector2 = first.pos
	_mouse_at(game.hud_blizzard_orb.get_global_rect().get_center(), true)
	_mouse_at(game.hud_blizzard_orb.get_global_rect().get_center(), false, true)
	check(not a.bullet_time_active and a.skill_cds.blizzard == 0.0, "canceled press")
	# A press that leaves its orb and comes back is a cancel, not a tap.
	# Exercise the full GUI path, including the move back into the dock.
	var empty := a.size * 0.5
	for id in ["blizzard", "thunder"]:
		var orb: Control = game.hud_blizzard_orb if id == "blizzard" else game.hud_thunder_orb
		var center := orb.get_global_rect().get_center()
		var before := float(first.hp)
		_drag_to(orb, empty)
		_move_to(center)
		game._refresh_live_counters()
		var cue := str(game.hud_aim_banner.text)
		_mouse_at(center, false)
		print("return-to-dock ", id, " HP ", before, " -> ", first.hp, " cooldown ", a.skill_cds[id], " cue ", cue)
		check(not a.bullet_time_active and a.skill_cds[id] == 0.0 and first.hp == before, "drag back consumed " + id)
		check(cue == I18n.t("skill_cancel_hint") and not a.show_aim_reticle, "return cue " + id)
		check(game.toast_label.text == I18n.t("skill_canceled"), "missing cancel feedback " + id)
		# Leaving and re-entering the battlefield still lets us aim the same spell.
		_drag_to(orb, empty)
		_move_to(center)
		check(not a.show_aim_reticle and a.bullet_time_active, "reticle stayed visible " + id)
		_move_to(empty)
		check(a.show_aim_reticle, "reticle did not resume " + id)
		_mouse_at(empty, false, true)
		check(not a.bullet_time_active and not a.show_aim_reticle, "canceled re-aim " + id)
		_drag_to(orb, empty)
		_mouse_at(Vector2(-8, 192), false)
		check(a.skill_cds[id] == 0.0 and not a.bullet_time_active, "outside release " + id)
	_drag_to(game.hud_blizzard_orb, empty)
	game._refresh_live_counters()
	check(game.hud_aim_banner.visible and game.hud_aim_banner.text == I18n.t("skill_miss"), "empty preview")
	_mouse_at(empty, false)
	check(not a.bullet_time_active and a.skill_cds.blizzard == 0.0 and game.toast_label.text == I18n.t("skill_miss"), "empty drag")
	check(a.begin_skill_aim("blizzard", pos), "valid aim")
	var hp: float = first.hp
	first.hp = 0.0
	check(not a.has_skill_target("blizzard") and not a.best_skill_cluster("blizzard").ok, "dead target")
	check(not a.cast_skill_at("blizzard", pos) and a.skill_cds.blizzard == 0.0, "died during aim")
	first.hp = hp
	_tap(game.hud_blizzard_orb)
	check(a.skill_cds.blizzard == a.skill_max_cds.blizzard and first.hp < hp and first.freeze_timer == 1.4 and first.slow_pct == 0.55, "smart Blizzard")
	check(not a.cast_skill_at("blizzard", pos), "double cast")
	check(not a.floating_texts.is_empty() and a.floating_texts.back().txt == I18n.tf("skill_hits", [1]), "hit count")
	var damage: float = a.damage_stats.skills
	GameData.save_battle_checkpoint(a.serialize_battle())
	a.restore_battle(GameData.load_battle_checkpoint())
	check(a.enemies.is_empty() and is_equal_approx(float(a.damage_stats.skills), damage) and is_equal_approx(a.skill_cds.blizzard, a.skill_max_cds.blizzard), "checkpoint contract")
	a.skill_cds.blizzard = 0.0
	var pad := a.pads[0]
	pad.ice_seal_hp = 3
	pad.ice_seal_timer = 4.0
	game._refresh_live_counters()
	check(game.hud_blizzard_orb.dimmed and not game.hud_thunder_orb.dimmed, "seal-only availability")
	_tap(game.hud_thunder_orb)
	check(a.skill_cds.thunder == a.skill_max_cds.thunder and pad.ice_seal_hp == 0 and pad.ice_seal_timer == 0.0, "seal-only smart Thunder")
	check(not a.floating_texts.is_empty() and a.floating_texts.back().txt == I18n.tf("skill_thaws", [1]), "thaw count")
	a.start_battle(0)
	var center := a.screen_to_world(a.size * 0.5)
	for offset in [0, 165, 166]:
		a._spawn_enemy({"id": "ghoul"})
		a.enemies.back().pos = center + Vector2.RIGHT * offset
	pad = a.pads[0]
	pad.pos = center + Vector2.DOWN * 205
	pad.ice_seal_hp = 2
	_drag_to(game.hud_thunder_orb, a.size * 0.5)
	await get_tree().process_frame
	game._refresh_live_counters()
	check(game.hud_aim_banner.text == I18n.tf("skill_foes", [2]) + " · " + I18n.tf("skill_seals", [1]), "mixed drag preview")
	_mouse_at(a.size * 0.5, false)
	check(a.skill_cds.thunder == a.skill_max_cds.thunder and not a.bullet_time_active and pad.ice_seal_hp == 0, "drag Thunder")
	check(a.enemies[1].stun_timer == 1.6 and a.enemies[2].stun_timer == 0.0, "Thunder radius")
	check(not a.floating_texts.is_empty() and a.floating_texts.back().txt == I18n.tf("skill_hits", [2]) + " · " + I18n.tf("skill_thaws", [1]), "mixed feedback")
	a.start_battle(0)
	a.wave = 1
	a.hero.ult_cd = 5.0
	a.skill_cds.thunder = 1.0
	a._spawn_enemy({"id": "ghoul"})
	a._spawn_enemy({"id": "ghoul"})
	a._try_auto_cast_skills()
	check(a.skill_cds.blizzard == 0.0, "W1 holds auto Blizzard on 2 mobs")
	a.wave = 3
	for _gi in range(4):
		a._spawn_enemy({"id": "ghoul"})
	a._try_auto_cast_skills()
	check(a.skill_cds.blizzard == a.skill_max_cds.blizzard and a.enemies[1].freeze_timer == 1.4, "auto Blizzard")
	print("skills: window ", get_window().size, ", viewport ", a.size, "; campaign, 3 locales, empty/queued/live/dead targets, mixed and seal-only Thunder, auto, checkpoint; %d failures" % failures)

func _test_gates(game, a: Arena) -> void:
	# Unlock only the lobby cards for this fixture. Enter via routed GUI taps.
	var prior_records := GameData.best_waves.duplicate()
	for tier in 3:
		if tier > 0:
			GameData.best_waves[tier - 1] = GameData.CAMPAIGN_WAVES
		I18n.set_lang(["zh_cn", "zh_tw", "en"][tier])
		game._show_lobby()
		await get_tree().process_frame
		await get_tree().process_frame
		var nodes: Array[Button] = []
		for button in game.lobby_layer.find_children("*", "Button", true, false):
			if button.has_meta("chapter_node"):
				nodes.append(button)
		check(nodes.size() == GameData.CHAPTERS.size(), "chapter node count")
		if nodes.size() <= tier:
			return
		_tap(nodes[tier])
		await get_tree().process_frame
		var start_btn: Button = null
		for button in game.lobby_layer.find_children("*", "Button", true, false):
			if button.text.contains(I18n.t("start_campaign")) and not button.disabled:
				start_btn = button
				break
		check(start_btn != null, "campaign start button")
		if start_btn == null:
			return
		_tap(start_btn)
		await get_tree().process_frame
		check(game.battle_layer.visible and a.chapter_tier == tier, "chapter button %d" % tier)
		if not game.battle_layer.visible:
			return
		if tier == 2:
			check(game.gate_row.get_child_count() == 3, "no phantom boss gate W1")
			a.wave = 4 # third entrance is boss-only; exercise the W5 split
			game._refresh_live_counters()
		await get_tree().process_frame
		await get_tree().process_frame
		var row: HBoxContainer = game.gate_row
		check(row.visible and row.get_child_count() == tier + 2, "prep gates")
		if row.get_child_count() < tier + 2:
			return
		var west: Button = row.get_child(1)
		var last: Button = row.get_child(tier + 1)
		var money := a.run_souls
		_tap(west)
		check(a.frost_gate == 0 and a.run_souls == money, "arm without payment")
		_tap(west)
		check(a.frost_gate == -1 and a.run_souls == money, "cancel without payment")
		_tap(west)
		_tap(game.hud_auto_btn)
		check(a.frost_gate == -1 and a.auto_wave and a.run_souls == money, "auto unarms gate")
		_tap(game.hud_auto_btn)
		game._refresh_live_counters()
		if tier > 0:
			_tap(west)
		_tap(last)
		game._refresh_live_counters()
		await get_tree().process_frame
		check(last.text.begins_with("✓ ") and a.frost_gate == tier and a.run_souls == money, "switch lane")
		check(a.get_global_rect().has_point(a.world_to_screen(a.loops[tier][0])), "reserved gate visible")
		check(row.size.x <= 326.0 and not row.get_global_rect().intersects(game.hud_auto_combat_btn.get_global_rect()) and not row.get_global_rect().intersects(game.hud_bounty_btn.get_global_rect()), "HUD width: " + str(row.size))
		GameData.save_battle_checkpoint(a.serialize_battle())
		var checkpoint := GameData.load_battle_checkpoint()
		a.restore_battle(checkpoint)
		check(a.frost_gate == tier and a.run_souls == money, "signed restore")
		var expected: int = a.scout_next_wave().gates[tier]
		_tap(game.hud_next_wave_btn)
		game._refresh_live_counters()
		check(not row.visible and a.in_wave and a.run_souls == money - 1 and a.frost_gate == -1, "pay at launch only")
		check(GameData.load_battle_checkpoint().get("frost_gate", 0) == -1, "no stale queued reservation")
		_tap(game.hud_next_wave_btn)
		check(a.run_souls == money - 1, "no double bill")
		var count := 0
		while not a.spawn_queue.is_empty():
			a._update_spawner(1)
			var mob: Dictionary = a.enemies.back()
			if mob.loop == tier:
				check(mob.slow_pct == 0.5 and mob.slow_timer == 3.0, "ward strength")
				count += 1
			else:
				check(mob.slow_pct == 0 and mob.slow_timer == 0, "other lane affected")
		check(count == expected and a._frost_portal == -1, "ward tally")
		var prev_w_g: int = a.wave
		if a.wave < a.BOUNTY_UNLOCK_WAVE:
			check(not a.can_summon_bounty(), "bounty locked before W3")
			a.wave = a.BOUNTY_UNLOCK_WAVE
		a.gold = maxi(a.gold, a.get_bounty_deposit())
		check(a.summon_bounty_boss() and a.enemies.back().slow_timer == 0, "bounty excluded")
		a.wave = prev_w_g
		a._update_enemies(0.5)
		for mob in a.enemies:
			var multiplier := 0.5 if mob.loop == tier and not mob.bounty_boss else 1.0
			check(is_equal_approx(mob.dist, mob.spd * 0.5 * multiplier), "actual displacement")
		a._update_enemies(2.501)
		check(a.enemies.all(func(en): return en.slow_pct == 0), "timed expiration")
		checkpoint.erase("frost_gate")
		a.restore_battle(checkpoint)
		check(a.frost_gate == -1, "old save unarmed")
		a.run_souls = 3
		a.toggle_frost_gate(0)
		check(a.trigger_soul_overdrive() and a.frost_gate == -1, "overdrive unarms when empty")
		a.launch_next_wave()
		check(a.run_souls == 0 and not a.spawn_queue.any(func(spec): return spec.has("frost_ward")), "spent before launch")
		print("wards: ", get_window().size, " ", I18n.lang, " Ch", tier + 1, " W", a.wave, " slowed ", count, "/", a.spawn_queue.size(), " · ", failures, " failures")
	GameData.best_waves = prior_records
	game._enter_battle(1, false, true)
	game._refresh_live_counters()
	check(not game.gate_row.visible, "vault excluded")
	game._enter_battle(0, false, false)
	a.wave = GameData.CAMPAIGN_WAVES
	game._refresh_live_counters()
	check(not game.gate_row.visible, "campaign complete")
	a.continue_endless()
	game._refresh_live_counters()
	check(game.gate_row.visible and game.scout_panel.visible, "W%d scout reappears on continue" % (GameData.CAMPAIGN_WAVES + 1))
