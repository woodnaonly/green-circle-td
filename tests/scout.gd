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
	AudioManager.set_sfx_enabled(false)
	AudioManager.set_bgm_enabled(false)
	var game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	var a: Arena = game.arena
	a.set_process(false)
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
