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
	for tier in range(3):
		game._enter_battle(tier, false, false)
		await get_tree().process_frame
		for w in range(1, 56):
			a.wave = w - 1
			a.endless_mode = w > 30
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
			for spec in a.spawn_queue:
				tally[spec.id] = tally.get(spec.id, 0) + 1
				if GameData.ENEMIES[spec.id].get("flying", false):
					air += 1
				if spec.get("elite", false):
					elite += 1
				check(spec.loop < a.loops.size(), "missing lane")
			var gate_counts := {}
			for entry in a.spawn_queue:
				gate_counts[entry.loop] = gate_counts.get(entry.loop, 0) + 1
			check(gate_counts == forecast.gates, "gate forecast W%d" % w)
			check(tally == forecast.counts and air == forecast.air and elite == forecast.elite, "scout W%d" % w)
			check(not a.can_call_next_wave(), "overlap during spawn")
			if w == 20:
				check(tally.get("frost_wyrm", 0) == 1 and air > tally.gargoyle, "air boss")
			if w == 30:
				check(a.scout_next_wave().is_empty(), "phantom campaign W31")
			reports += 1
		a.cycle_zoom_preset()
		check(is_equal_approx(a.cam_zoom, 1.35), "close preset")
		a.cycle_zoom_preset()
		check(a.cam_zoom * a.world_w <= a.size.x and a.cam_zoom * a.world_h <= a.size.y, "map clipped tier %d" % tier)
		a.cycle_zoom_preset()
		check(is_equal_approx(a.cam_zoom, a.get_default_zoom()), "standard preset")

	game._enter_battle(2, false, false)
	a.wave = 19
	for lang in ["zh_cn", "zh_tw", "en"]:
		I18n.set_lang(lang)
		game._refresh_live_counters()
		await get_tree().process_frame
		await get_tree().process_frame
		check(game.scout_row.get_child_count() == 9, "missing portraits")
		check(game.scout_panel.size.x <= 366, "scout width %s: %s" % [lang, game.scout_panel.size])
		for portrait in game.scout_row.get_children().slice(1):
			check(portrait.texture != null, "missing strip")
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
	check(not game.scout_panel.visible and not a.can_call_next_wave() and a.spawn_queue.size() == 24, "vault")
	game._enter_battle(1,true,false)
	game._refresh_live_counters()
	check(game.scout_panel.visible and a.scout_next_wave().wave == 31, "endless")
	a.launch_next_wave()
	for tick in range(180):
		a._process(1.0 / 60.0)
	check(a.enemies.size() > 0 or a.spawn_queue.size() < 32, "simulation did not advance")
	await get_tree().process_frame
	print("scout: %d plans, 3 languages, overlap, gesture and mode checks; %d failures" % [reports, failures])
	get_tree().quit(1 if failures else 0)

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
	check(a.skill_cds.blizzard == 16.0 and first.hp < hp and first.freeze_timer == 1.4 and first.slow_pct == 0.55, "smart Blizzard")
	check(not a.cast_skill_at("blizzard", pos), "double cast")
	check(not a.floating_texts.is_empty() and a.floating_texts.back().txt == I18n.tf("skill_hits", [1]), "hit count")
	var damage: float = a.damage_stats.skills
	GameData.save_battle_checkpoint(a.serialize_battle())
	a.restore_battle(GameData.load_battle_checkpoint())
	check(a.enemies.is_empty() and a.damage_stats.skills == damage and a.skill_cds.blizzard == 0.0, "checkpoint contract")
	var pad := a.pads[0]
	pad.ice_seal_hp = 3
	pad.ice_seal_timer = 4.0
	game._refresh_live_counters()
	check(game.hud_blizzard_orb.dimmed and not game.hud_thunder_orb.dimmed, "seal-only availability")
	_tap(game.hud_thunder_orb)
	check(a.skill_cds.thunder == 13.0 and pad.ice_seal_hp == 0 and pad.ice_seal_timer == 0.0, "seal-only smart Thunder")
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
	check(a.skill_cds.thunder == 13.0 and not a.bullet_time_active and pad.ice_seal_hp == 0, "drag Thunder")
	check(a.enemies[1].stun_timer == 1.6 and a.enemies[2].stun_timer == 0.0, "Thunder radius")
	check(not a.floating_texts.is_empty() and a.floating_texts.back().txt == I18n.tf("skill_hits", [2]) + " · " + I18n.tf("skill_thaws", [1]), "mixed feedback")
	a.start_battle(0)
	a.hero.ult_cd = 5.0
	a.skill_cds.thunder = 1.0
	a._spawn_enemy({"id": "ghoul"})
	a._spawn_enemy({"id": "ghoul"})
	a._try_auto_cast_skills()
	check(a.skill_cds.blizzard == 16.0 and a.enemies[1].freeze_timer == 1.4, "auto Blizzard")
	print("skills: window ", get_window().size, ", viewport ", a.size, "; campaign, 3 locales, empty/queued/live/dead targets, mixed and seal-only Thunder, auto, checkpoint; %d failures" % failures)

func _test_gates(game, a: Arena) -> void:
	# Unlock only the lobby cards for this fixture. Enter via routed GUI taps.
	var prior_records := GameData.best_waves.duplicate()
	for tier in 3:
		if tier > 0:
			GameData.best_waves[tier - 1] = 30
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
		check(a.summon_bounty_boss() and a.enemies.back().slow_timer == 0, "bounty excluded")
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
	a.wave = 30
	game._refresh_live_counters()
	check(not game.gate_row.visible, "campaign complete")
	a.continue_endless()
	game._refresh_live_counters()
	check(game.gate_row.visible and game.scout_panel.visible, "W31 scout reappears on continue")
