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
	print("menagerie: 5 bosses, 30 cast frames, KO, pause, cap, restore, vault; %d checks; %d failures" % [checks, failures])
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
