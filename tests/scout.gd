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
	await check_sigil(game,a)
	print("scout: %d plans, 3 languages, overlap, gesture and mode checks; %d failures" % [reports, failures])
	get_tree().quit(1 if failures else 0)

func check_sigil(game, a: Arena) -> void:
	for lang in ["zh_cn","zh_tw","en"]:
		I18n.set_lang(lang)
		game._enter_battle(0,false,false)
		a.gold = 12000
		check(not a.bind_sigil(0,"tide") and not a.cast_sigil(), "no phantom carrier")
		check(a.build_tower(0,"archer") and a.sigil_pad == 0, "auto-bind")
		check(a.build_tower(2,"lightning"), "partner build")
		game._open_pad_dialog(0)
		await get_tree().process_frame
		await get_tree().process_frame
		check(game.sigil_ember_button.disabled and not game.sigil_tide_button.disabled,"inspector state")
		var vp: Rect2 = game.get_viewport_rect()
		check(vp.encloses(game.sigil_tide_button.get_global_rect()),"modal outside viewport: "+lang)
		check(vp.encloses(game.sigil_ember_button.get_global_rect()),"ember outside viewport: "+lang)
		game.sigil_tide_button.pressed.emit()
		check(a.sigil_mode=="tide" and a.sigil_pad==0, "tide bind")
		a._spawn_enemy({"id":"lich_lord"})
		var boss: Dictionary = a.enemies[0]
		boss.cast_cd = 0.01
		a._update_enemies(0.1)
		a._tick_sigil(10)
		game._refresh_live_counters()
		a.queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		check(not game.scout_panel.visible and game.hud_boss_wrap.visible,"herald slot")
		check(not game.sigil_button.disabled and not game.hud_boss_wrap.get_global_rect().intersects(a._get_radar_rect()), "counter accessible")
		check(a.telegraphs.size()==1 and a.pads[0].ice_seal_hp==0,"warning before seal")
		game.sigil_button.pressed.emit()
		check(a.telegraphs.is_empty() and boss.stun_timer>0 and boss.freeze_timer>0 and not a.cast_sigil(),"single interrupt")
		check(not a.can_cast_sigil() and not a.bind_sigil(0,"tide"),"no free refill")
		a._boss_cast_mechanic(boss)
		a._tick_channels(2.5)
		check(a.pads[0].ice_seal_hp==1 and a.pads[2].ice_seal_hp==1, "delayed freeze")
		a._tick_sigil(10)
		check(a.sigil_charge==0,"sealed carrier cannot charge")
		check(a.tap_unfreeze_pad(0),"thaw")
		check(a.tap_unfreeze_pad(2),"thaw partner")
		a._boss_cast_mechanic(boss)
		check(a.cast_skill_at("thunder",boss.pos) and a.telegraphs.is_empty(),"thunder interrupts")
		a.in_wave=true
		a._tick_sigil(10)
		check(a.bind_sigil(2,"ember") and not a.cast_sigil(),"rebind lock")
		a._spawn_enemy({"id":"ghoul"})
		var ghoul: Dictionary = a.enemies[-1]
		ghoul.pos = a.pads[2].pos
		a._tick_sigil(1.05)
		var old_hp: float = ghoul.hp
		check(a.cast_sigil() and ghoul.hp<old_hp and ghoul.shock_timer>0,"ember nova")
		a._update_towers(0.25)
		a.queue_redraw()
		await get_tree().process_frame
		check(a.pads[2].kick>0,"attack recoil")
		a._update_timers(0.3)
		check(a.pads[2].kick==0,"recoil decay")
		a._tick_sigil(3.0)
		var backup := a.serialize_battle().duplicate(true)
		GameData.save_battle_checkpoint(backup)
		a.restore_battle(GameData.load_battle_checkpoint())
		check(a.sigil_pad==2 and a.sigil_mode=="ember" and a.sigil_charge==3.0,"saved sigil")
		for key in ["sigil_mode","sigil_pad","sigil_charge","sigil_lock"]:
			backup.erase(key)
		GameData.save_battle_checkpoint(backup)
		a.restore_battle(GameData.load_battle_checkpoint())
		check(a.sigil_pad==0 and a.sigil_charge==0 and a.gold==int(backup.gold),"old save migration")
		a.pads[0].level=5
		a.pads[2].level=5
		a.bind_sigil(2,"tide")
		var options := a.get_fusion_candidates(0)
		check(not options.is_empty() and a.fuse_mythic(0,2,options[0].mythic_id),"fusion")
		check(a.sigil_pad==0 and a.sigil_mode=="tide","carrier follows fusion")
		check(not a.sell_tower(0) and a.sell_tower(0) and a.sigil_pad==-1,"sold last carrier")
		a._spawn_enemy({"id":"infernal"})
		boss = a.enemies[0]
		a._boss_cast_mechanic(boss)
		a._tick_channels(2.5)
		check(boss.haste>0 and not boss.channel,"resolved haste")
		a._boss_cast_mechanic(boss)
		boss.hp=0
		a._tick_channels(0.1)
		check(a.telegraphs.is_empty(),"dead caster")
	print("sigils: three languages, transfer, casts, counterplay, save migration, fusion and recoil")
