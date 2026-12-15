# Run through tests/menagerie.sh. Timed fixtures, not a campaign playthrough.
extends Node

const BOSSES := ["infernal", "abom_boss", "goblin_bounty", "frost_wyrm", "lich_lord"]
var failures := 0
var checks := 0
var a: Arena

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)

func _ready() -> void:
	if OS.get_environment("GREEN_BOSS_TEST") != "1":
		push_error("Use tests/menagerie.sh with an isolated profile")
		get_tree().quit(1)
		return
	AudioManager.set_sfx_enabled(false)
	AudioManager.set_bgm_enabled(false)
	a = Arena.new()
	add_child(a)
	a.size = Vector2(1280, 720)
	a.set_process(false)
	a.start_battle(0)
	if "biome_quality" in a:
		a.set("biome_quality", 2)
	_art()
	for id in BOSSES:
		await _cycle(id)
	await _crowd()
	_redemption()
	_vault()
	_cast_dampening()
	print("menagerie: 5 bosses, 30 cast frames, KO, pause, cap, restore, vault, dampening; %d checks; %d failures" % [checks, failures])
	get_tree().quit(1 if failures else 0)

func _art() -> void:
	var paths := {}
	for id in BOSSES:
		var meta: Dictionary = GameData.ENEMIES[id]
		for k in ["sprite", "cast_sprite", "death_sprite"]:
			var path: String = meta[k]
			check(not paths.has(path) and path != GameData.ENEMIES.abomination.sprite, path + " reused")
			paths[path] = true
			var tex := a._get_tex(path)
			check(tex != null and tex.get_width() == 6 * tex.get_height(), path + " cells")
			if tex == null or (id != "abom_boss" and k == "sprite") or path.ends_with("infernal_roar.png"):
				continue
			var raw := tex.get_image()
			var size := raw.get_height()
			var distinct := {}
			for frame in 6:
				var img := raw.get_region(Rect2i(frame * size, 0, size, size))
				var bounds := img.get_used_rect()
				check(bounds.has_area() and Rect2i(4,4,size-8,size-8).encloses(bounds), "%s gutter %d: %s" % [id, frame, bounds])
				distinct[hash(img.get_data())] = true
			check(distinct.size() == 6, path + " repeated artwork")
	check(GameData.ENEMIES.infernal.cast_sprite.ends_with("infernal_roar.png"), "legacy roar")

func _bounty(base: int) -> int:
	# New profiles roll three random equipped gems, possibly a bounty gem.
	return roundi(base * (1.0 + float(GemSystem.compute_bonuses().bounty_pct)))

func _cycle(id: String) -> void:
	a.start_battle(0)
	a._spawn_enemy({"id":id})
	var en := a.enemies[0]
	check(a._cast_frame(en) == -1 and en.cast_cd == 6.5, id + " initial")
	# No changes to cast outcome: two nearby towers are sealed by lich only.
	for i in 3:
		a.pads[i].tower_id = "archer"
		a.pads[i].pos = en.pos + Vector2.RIGHT * 50 * i
	en.freeze_timer = 7.0
	a._update_enemies(6.5)
	check(en.cast_cd == 8.0 and a.telegraphs.size() == 1, id + " cast timing")
	check(a.pads.filter(func(p): return p.ice_seal_hp == 1).size() == (2 if id == "lich_lord" else 0), id + " seals")
	for i in 6:
		check(a._cast_frame(en) == i, id + " cast frame %d" % i)
		if i == 2:
			a.battle_paused_by_modal = true
			var before: float = en.cast_anim_timer
			a._process(2.0)
			check(en.cast_anim_timer == before, id + " paused cast")
			a.battle_paused_by_modal = false
		a.queue_redraw()
		await get_tree().process_frame
		a._update_enemies(0.1)
	a._update_enemies(0.001)
	check(a._cast_frame(en) == -1 and en.dist > 0, id + " returns to walk")
	var old_gold := a.gold
	a._active_pad_idx_for_credit = 0
	a._apply_damage(en, en.hp * 5, "archer", true)
	a._active_pad_idx_for_credit = -1
	a._update_enemies(0.01)
	check(a.pads[0].kills == 1 and a.combo_count == 1 and a.gold == old_gold + _bounty(en.gold), id + " kill credit")
	check(a.run_souls == 6 and a.loot_drops[0].val == 85 and a.hero.xp == 35, id + " drops")
	check(a.enemies.is_empty() and a.get_active_boss().is_empty() and a._find_enemy_by_uid(en.uid).is_empty(), id + " removed")
	check(a.corpses.size() == 1 and a.corpses[0].strip == GameData.ENEMIES[id].death_sprite, id + " snapshot")
	check(not a.has_skill_target("blizzard") and a._find_target(en.pos, 900.0, true).is_empty(), id + " corpse is untargetable")
	if id == "goblin_bounty":
		check(a.loot_drops.size() == 2 and a.battle_paused_by_modal, "bounty relic")
		a.apply_relic_choice(a._pending_relics[0].id)
	var anchor := a.world_to_screen(en.pos)
	var cam := a.cam_center
	check(a._death_kick_pixels().length() > 0.0, id + " camera impulse")
	a._on_pointer_down(2, Vector2(550, 300))
	check(a._death_kick_pixels() == Vector2.ZERO, id + " no drag shake")
	a._on_pointer_up(2, Vector2(550, 300), true)
	a.battle_paused_by_modal = true
	a._process(1.0)
	check(a.corpses[0].age == 0 and a._death_kick_pixels() == Vector2.ZERO, "pause")
	a.battle_paused_by_modal = false
	if "biome_quality" in a:
		a.set("biome_quality", 0)
		check(a._death_kick_pixels() == Vector2.ZERO, "effects off")
		a.set("biome_quality", 2)
	for frame in 6:
		a.queue_redraw()
		await get_tree().process_frame
		check(a.cam_center == cam and a.world_to_screen(en.pos) == anchor and a.screen_to_world(anchor).distance_to(en.pos) < 0.01, "input projection")
		a._update_enemies(0.058)
	check(a.corpses.size() == 1 and a._death_shake_left == 0, id + " 348ms")
	a._update_enemies(0.003)
	check(a.corpses.is_empty() and a.combo_count == 1 and a.pads[0].kills == 1, id + " 351ms, no duplicate kill")

func _crowd() -> void:
	a.start_battle(0)
	a.launch_next_wave()
	a.spawn_queue.clear()
	a._spawn_enemy({"id":"knight"})
	var survivor := a.enemies[0]
	for i in 60:
		a._spawn_enemy({"id":["ghoul", "gargoyle", "abomination"][i % 3], "elite":i % 7 == 0})
		a.enemies.back().hp = 0.0
	a._spawn_enemy({"id":"infernal"})
	a.enemies.back().hp = 0.0
	a._update_enemies(0.01)
	a._check_wave_or_overflow(0.01)
	check(a.enemies.size() == 1 and a.combo_count == 61 and a.in_wave and a.holy_grace_ready, "mass kill")
	check(a.corpses.size() == Arena.CORPSE_LIMIT and a.corpses[0].boss, "cap protects bosses")
	check(a._skill_targets("thunder", survivor.pos).mobs == [survivor], "one live target")
	a.queue_redraw()
	await get_tree().process_frame
	a.bullet_time_active = true
	a._process(0.04)
	check(is_equal_approx(a.corpses[0].age,0.01) and a._death_kick_pixels() == Vector2.ZERO, "bullet time")
	a.bullet_time_active = false
	survivor.hp = 0.0
	a._update_enemies(0.01)
	a._check_wave_or_overflow(0.01)
	check(not a.in_wave and a.can_call_next_wave() and a.corpses.size() == Arena.CORPSE_LIMIT, "wave clears with full queue")
	a.launch_next_wave()
	check(a.wave == 2 and a.in_wave and not a.spawn_queue.is_empty(), "next wave with full queue")
	a.save_and_retreat()
	var snap := GameData.load_battle_checkpoint()
	check(not snap.has("corpses") and not snap.has("enemies") and not snap.has("_death_shake_left"), "no persisted visual state")
	a.restore_battle(snap)
	check(a.wave == 1 and a.corpses.is_empty() and a.enemies.is_empty() and a._death_shake_left == 0, "clean reload")

func _redemption() -> void:
	a.start_battle(0)
	for i in 10:
		a._spawn_enemy({"id":"ghoul"})
	var funds := a.gold
	a._trigger_holy_redemption()
	check(a.combo_count == 0 and a.gold == funds + 180 and a.loot_drops.is_empty(), "purge grants no kill rewards")
	check(a.enemies.size() == 5 and a.corpses.size() == 5, "purge silhouettes")

func _vault() -> void:
	a.start_battle(0, false, true)
	a._spawn_enemy({"id":"goblin_bounty", "vault_mob":true})
	var g := a.enemies[0]
	g.hp = 0.0
	a._update_enemies(0.0)
	check(a.corpses.size() == 1 and not a.corpses[0].boss and a.corpses[0].strip == "", "vault bounty uses normal fall")
	check(not a.battle_paused_by_modal and a._death_shake_left == 0 and a.vault_gold_earned == _bounty(125), "vault payout")
	a.wave = 11
	a._spawn_enemy({"id":"goblin_bounty", "vault_mob":true})
	var g11 := a.enemies[0]
	g11.hp = 0.0
	a._update_enemies(0.0)
	check(a.vault_gold_earned == _bounty(125) + _bounty(200), "vault wave 11 gold scales to 200G")

func _cast_dampening() -> void:
	# 1. lich_lord: shock cuts seal timer 4.2 -> 2.6; sunder blocks dual-affix shield refresh
	a.start_battle(0)
	a.gold = 9999
	a.build_tower(0, "archer")
	a.build_tower(1, "archer")
	a.wave = 55
	a._spawn_enemy({"id": "lich_lord", "boss": true, "dual_affix": true})
	var ll := a.enemies[0]
	ll["pos"] = a.pads[0]["pos"]
	ll["shock_timer"] = 3.0
	ll["sunder_timer"] = 3.0
	ll["shield_taps"] = 0
	a._boss_cast_mechanic(ll)
	var sealed_damp := 0
	for p_ll in a.pads:
		if int(p_ll["ice_seal_hp"]) > 0 and absf(float(p_ll["ice_seal_timer"]) - 2.6) < 0.05:
			sealed_damp += 1
	check(sealed_damp == 2, "lich_lord shock dampens 2 seals to 2.6s")
	check(int(ll["shield_taps"]) == 0, "lich_lord sunder blocks dual-affix shield")
	# 2. infernal: sunder retains 0.65x slow and cuts ally haste to 1.0s
	a.start_battle(0)
	a.wave = 15
	a._spawn_enemy({"id": "infernal", "boss": true})
	a._spawn_enemy({"id": "grunt"})
	var inf := a.enemies[0]
	var ally := a.enemies[1]
	ally["pos"] = inf["pos"]
	inf["sunder_timer"] = 3.0
	inf["slow_timer"] = 4.0
	inf["shield_taps"] = 0
	a._boss_cast_mechanic(inf)
	check(absf(float(inf["slow_timer"]) - 2.6) < 0.05, "infernal sunder retains 0.65x slow")
	check(absf(float(ally["haste_timer"]) - 1.0) < 0.05, "infernal sunder halves ally haste")
	check(int(inf["shield_taps"]) == 0, "infernal sunder blocks shield gain")
	# 3. abom_boss: anti_heal + sunder cuts heal to 1.5%, shred cleanse to 1.0, belch to 1 ghoul
	a.start_battle(0)
	a.wave = 10
	a._spawn_enemy({"id": "abom_boss", "boss": true})
	var ab := a.enemies[0]
	ab["hp"] = float(ab["max_hp"]) * 0.50
	var hp_before: float = float(ab["hp"])
	ab["armor_shred"] = 5.0
	ab["anti_heal_timer"] = 3.0
	ab["sunder_timer"] = 3.0
	a._boss_cast_mechanic(ab)
	check(absf((float(ab["hp"]) - hp_before) - float(ab["max_hp"]) * 0.015) < 2.0, "abom anti_heal cuts heal to 1.5%")
	check(absf(float(ab["armor_shred"]) - 4.0) < 0.05, "abom sunder cuts shred cleanse to 1.0")
	check(a.enemies.size() == 2, "abom anti_heal trims ghoul belch to 1")
	# 4. frost_wyrm: shock halves haste to 0.9s and retains 0.70x slow
	a.start_battle(0)
	a._spawn_enemy({"id": "frost_wyrm", "boss": true})
	var fw := a.enemies[0]
	fw["shock_timer"] = 3.0
	fw["slow_timer"] = 4.0
	a._boss_cast_mechanic(fw)
	check(absf(float(fw["haste_timer"]) - 0.9) < 0.05, "frost_wyrm shock halves haste")
	check(absf(float(fw["slow_timer"]) - 2.8) < 0.05, "frost_wyrm shock retains 0.70x slow")
	# 5. goblin_bounty (W35) & xp_sage (W20): hex halves haste and blocks shield gain
	a.start_battle(0)
	a.wave = 35
	a._spawn_enemy({"id": "goblin_bounty", "boss": true, "bounty_boss": true})
	a._spawn_enemy({"id": "xp_sage", "boss": true, "xp_boss": true})
	var gb := a.enemies[0]
	var xs := a.enemies[1]
	gb["hex_timer"] = 3.0
	gb["shield_taps"] = 0
	xs["hex_timer"] = 3.0
	xs["shield_taps"] = 0
	a._boss_cast_mechanic(gb)
	a._boss_cast_mechanic(xs)
	check(absf(float(gb["haste_timer"]) - 1.2) < 0.05 and int(gb["shield_taps"]) == 0, "goblin_bounty hex dampens haste & blocks shield")
	check(absf(float(xs["haste_timer"]) - 1.0) < 0.05 and int(xs["shield_taps"]) == 0, "xp_sage hex dampens haste & blocks shield")
	# 6. W26 shade pacing + Auto-Combat Overdrive ice-seal crisis thaw while Overdrive active
	var w26_shades: int = a.plan_wave(26).filter(func(s): return s.id == "shade").size()
	check(w26_shades == 12, "W26 shade density smoothed to 12/37")
	a.start_battle(0)
	a.gold = 9999
	a.build_tower(0, "archer")
	a.build_tower(1, "archer")
	a.pads[0]["ice_seal_hp"] = 2
	a.pads[1]["ice_seal_hp"] = 2
	a.auto_combat = true
	a.soul_overdrive_timer = 8.0
	a.run_souls = 6
	a.skill_cds["thunder"] = 5.0
	a._spawn_enemy({"id": "grunt"})
	a._try_auto_cast_skills()
	check(a.run_souls == 3 and int(a.pads[0]["ice_seal_hp"]) == 0 and int(a.pads[1]["ice_seal_hp"]) == 0, "auto-combat overdrive thaws 2 ice seals while active")
	# 7. Run AA: interrupt applies sunder_timer >= 4.0, abom belched ghoul haste dampened, bounty sunder dampening, W18 gargoyle smoothed
	a.start_battle(0)
	a.wave = 10
	a._spawn_enemy({"id": "infernal", "boss": true})
	var ib := a.enemies[0]
	ib["cast_cd"] = 1.5
	ib["sunder_timer"] = 0.0
	ib["shock_timer"] = 0.0
	check(a._try_interrupt_boss_cast(ib, 2.5) and float(ib["sunder_timer"]) >= 4.0 and float(ib["shock_timer"]) >= 3.0, "boss cast interrupt applies sunder >= 4.0s and shock >= 3.0s")
	a.start_battle(0)
	a.wave = 10
	a._spawn_enemy({"id": "abom_boss", "boss": true})
	var ab2 := a.enemies[0]
	ab2["anti_heal_timer"] = 3.0
	a._boss_cast_mechanic(ab2)
	check(a.enemies.size() == 2 and float(a.enemies[1]["haste_timer"]) <= 0.85, "abom anti_heal dampens belched ghoul haste to 0.8s")
	a.start_battle(0)
	a.wave = 35
	a._spawn_enemy({"id": "goblin_bounty", "boss": true, "bounty_boss": true})
	var gb2 := a.enemies[0]
	gb2["sunder_timer"] = 3.0
	gb2["shield_taps"] = 0
	a._boss_cast_mechanic(gb2)
	check(int(gb2["shield_taps"]) == 0 and absf(float(gb2["haste_timer"]) - 2.4) < 0.05, "goblin_bounty sunder blocks W35 shield gain")
	var w18_gargs: int = a.plan_wave(18).filter(func(s): return s.id == "gargoyle").size()
	check(w18_gargs == 9, "W18 gargoyle spike smoothed to 9/30")
