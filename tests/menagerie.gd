# Run through tests/menagerie.sh. Timed fixtures, not a campaign playthrough.
extends Node

const BOSSES := ["infernal", "abom_boss", "dreadlord", "frost_wyrm", "pit_lord", "magma_titan", "void_reaper", "lich_lord", "goblin_bounty", "xp_sage"]
const LEGACY_WALK_BOSSES := {"infernal": true, "frost_wyrm": true, "lich_lord": true, "goblin_bounty": true}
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
	_optional_boss_overtime()
	_bounty_rewards()
	_endless_optional_bosses()
	_sage_rewards()
	_optional_rewards_across_endless()
	print("menagerie: %d bosses, %d cast frames, KO, pause, cap, restore, vault, dampening; %d checks; %d failures" % [BOSSES.size(), BOSSES.size() * 6, checks, failures])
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
			if tex == null or (LEGACY_WALK_BOSSES.has(id) and k == "sprite") or path.ends_with("infernal_roar.png"):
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
	# Remove summoned adds (e.g. dreadlord's shade) before isolated boss death checks.
	if a.enemies.size() > 1:
		a.enemies = [en]
	var old_gold := a.gold
	var old_lv: int = int(a.hero.lv)
	var old_xp: float = float(a.hero.xp)
	a._active_tower_source = a._tower_source(0)
	a._apply_damage(en, en.hp * 5, "archer", true)
	a._active_tower_source = a.NO_TOWER_SOURCE
	a._update_enemies(0.01)
	check(a.pads[0].kills == 1 and a.combo_count == 1 and a.gold == old_gold + _bounty(en.gold), id + " kill credit")
	if id == "xp_sage":
		check(a.run_souls == 5 and (int(a.hero.lv) > old_lv or float(a.hero.xp) > old_xp), id + " xp drops")
	elif id == "goblin_bounty":
		check(a.run_souls == 5 and a.hero.lv == old_lv and a.hero.xp == old_xp, "bounty pays a soul, not XP")
		check(a.loot_drops.size() == 2 and not a.battle_paused_by_modal, "bounty drops without free relic modal")
	else:
		check(a.run_souls == 6 and a.loot_drops[0].val == 45 and a.hero.xp == 62, id + " campaign boss drops")
	check(a.enemies.is_empty() and a.get_active_boss().is_empty() and a._find_enemy_by_uid(en.uid).is_empty(), id + " removed")
	check(a.corpses.size() == 1 and a.corpses[0].strip == GameData.ENEMIES[id].death_sprite, id + " snapshot")
	check(not a.has_skill_target("blizzard") and a._find_target(en.pos, 900.0, true).is_empty(), id + " corpse is untargetable")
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
		a._spawn_enemy({"id":["ghoul", "gargoyle", "grunt"][i % 3], "elite":i % 7 == 0})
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

func _optional_boss_overtime() -> void:
	for mode in ["none", "xp", "bounty", "both", "main", "boss_wave"]:
		a.start_battle(0)
		a.wave = 4 if mode == "boss_wave" else 2
		a.launch_next_wave()
		var next_wave := a.wave + 1
		a.spawn_queue.clear()
		a._spawn_enemy({"id": "grunt"})
		var grunt: Dictionary = a.enemies.back()
		if mode in ["xp", "both", "boss_wave"]:
			var timer_before := a.wave_overtime
			check(a.summon_xp_boss() and a.wave_overtime == timer_before, mode + " Sage does not extend the timer")
		if mode in ["bounty", "both"]:
			check(a.summon_bounty_boss(), mode + " bounty summoned")
		if mode == "main":
			a._spawn_enemy({"id": "infernal"})
		a.wave_overtime = 0.04
		a._check_wave_or_overflow(0.05)
		if mode in ["none", "xp"]:
			check(a.wave == next_wave and a._boss_overtime_ticks == 0 and grunt.armor_shred == 0.0, mode + " ordinary wave forces overlap without grace or shred")
		else:
			check(a.wave == next_wave - 1 and a._boss_overtime_ticks == 1, mode + " still grants boss-wave overtime")

func _win_bounty(label: String, expected_hammers: int) -> void:
	if a.get_bounty_charges() == 0:
		a._tick_optional_boss_cd(a.bounty_cd + 0.05)
	var stake := a.get_bounty_deposit()
	var funds := a.gold
	var hammers := a.hammers
	var summoned := a.summon_bounty_boss()
	check(summoned and a.gold == funds - stake, label + " pays exactly one stake")
	if not summoned:
		return
	a.enemies.back().hp = 0.0
	a._update_enemies(0.0)
	check(a.gold == funds - stake + roundi(float(stake) * 1.25), label + " returns 125% including principal")
	check(a.bounty_hammer_claimed, label + " records the first kill before pickup")
	check(a.loot_drops.filter(func(d: Dictionary) -> bool: return d.kind == "hammer").size() == expected_hammers,
		label + " correct hammer drops")
	a._sweep_loot_drops()
	check(a.hammers == hammers + expected_hammers, label + " correct hammers collected")

func _check_optional_disabled(label: String) -> void:
	check(not a.allows_optional_bosses() and a.get_bounty_charges() == 0 and a.get_xp_charges() == 0,
		label + " no usable charges")
	check(not a._bounty_unlocked and a.bounty_charges == 0 and a.bounty_cd == 0.0,
		label + " bounty locked with no stored charge or cooldown")
	check(not a._xp_boss_unlocked and a.xp_boss_charges == 0 and a.xp_boss_cd == 0.0,
		label + " Sage locked with no stored charge or cooldown")

func _check_endless_wave(label: String) -> void:
	check(a.endless_mode and a.in_wave and not a.battle_paused_by_modal and not a.bullet_time_active
		and a.enemies.is_empty() and a.gold >= a.get_bounty_deposit(), label + " active wave with sufficient gold")
	var funds := a.gold
	var timer := a.wave_overtime
	var pending := a.spawn_queue.size()
	a._ensure_optional_boss_unlocked()
	a._tick_optional_boss_cd(600.0)
	_check_optional_disabled(label + " after recharge")
	check(not a.can_summon_bounty() and not a.can_summon_xp_boss(), label + " neither summon available")
	check(not a.summon_bounty_boss(), label + " rejects bounty")
	check(not a.summon_xp_boss(), label + " rejects Sage")
	check(a.gold == funds and a.enemies.is_empty() and a.spawn_queue.size() == pending and a.wave_overtime == timer,
		label + " no deposit, extra enemies or overtime")

func _endless_optional_bosses() -> void:
	a.start_battle(2, true)
	_check_optional_disabled("direct endless")
	var legacy := a.serialize_battle().duplicate(true)
	a.launch_next_wave()
	_check_endless_wave("direct endless W41")

	# Old checkpoints may have both ongoing cooldowns and unspent charges.
	legacy.wave = 55
	legacy.last_cleared_wave = 55
	legacy.bounty_unlocked = true
	legacy.bounty_charges = 2
	legacy.bounty_cd = 23.0
	legacy.xp_boss_unlocked = true
	legacy.xp_boss_charges = 1
	legacy.xp_boss_cd = 12.0
	legacy.bounty_hammer_claimed = true
	legacy.hammers = 4
	legacy.relics_owned["xp_overdrive"] = 2
	for explicit_mode in [true, false]:
		var label := "explicit endless" if explicit_mode else "endless inferred from wave"
		if not explicit_mode:
			legacy.erase("endless_mode")
		GameData.save_battle_checkpoint(legacy)
		a.restore_battle(GameData.load_battle_checkpoint())
		_check_optional_disabled(label + " on restore")
		check(a.bounty_hammer_claimed and a.hammers == 4 and is_equal_approx(a.get_xp_overdrive_damage_bonus(), 0.03),
			label + " preserves existing rewards")
		a.launch_next_wave()
		check(a.wave == 56, label + " launches next wave")
		_check_endless_wave(label)

func _bounty_rewards() -> void:
	a.start_battle(0)
	a.wave = 2
	a.launch_next_wave()
	a.spawn_queue.clear()
	var initial_gold := a.gold
	var initial_souls := a.run_souls
	var stake := a.get_bounty_deposit()
	check(stake == 37, "W3 stake unchanged")
	a.battle_paused_by_modal = true
	check(not a.summon_bounty_boss() and not a.summon_xp_boss() and a.gold == initial_gold, "paused summons rejected")
	a.battle_paused_by_modal = false
	check(a.summon_bounty_boss() and a.gold == initial_gold - stake, "bounty stake paid on summon")
	var cooldown := a.bounty_cd
	a.battle_paused_by_modal = true
	a._process(0.05)
	check(a.bounty_cd == cooldown and a.enemies.back().escape_timer == a.get_bounty_escape_time(), "pause freezes bounty timers")
	a.battle_paused_by_modal = false
	a._update_enemies(a.get_bounty_escape_time() + 0.05)
	check(a.enemies.is_empty() and a.gold == initial_gold - stake and a.loot_drops.is_empty(), "bounty escape pays nothing")
	check(not a.bounty_hammer_claimed and a.hammers == 0 and a.run_souls == initial_souls and a.hero.xp == 0.0,
		"escape leaves first-kill hammer available without XP or souls")
	_win_bounty("first bounty after escape", 1)
	_win_bounty("second bounty", 0)

	# Retreat rolls back the entire unfinished wave, including both the hammer
	# and its claim. A cleared wave must commit both to the signed checkpoint.
	a.save_and_retreat()
	var retry := GameData.load_battle_checkpoint()
	check(retry.get("wave") == 2 and retry.get("hammers") == 0 and retry.get("bounty_hammer_claimed") == false,
		"unfinished bounty and claim roll back together")
	a._check_wave_or_overflow(0.0)
	var cleared := GameData.load_battle_checkpoint()
	check(cleared.get("wave") == 3 and cleared.get("hammers") == 1 and cleared.get("bounty_hammer_claimed") == true,
		"cleared bounty and claim saved together")
	a.restore_battle(cleared)
	check(a.bounty_hammer_claimed and a.hammers == 1, "restored bounty claim and inventory")
	a.launch_next_wave()
	a.spawn_queue.clear()
	_win_bounty("bounty after reload", 0)

	var legacy := cleared.duplicate(true)
	legacy.erase("bounty_hammer_claimed")
	a.restore_battle(legacy)
	check(not a.bounty_hammer_claimed and a.hammers == 1, "legacy inventory does not imply a bounty claim")
	a.launch_next_wave()
	a.spawn_queue.clear()
	_win_bounty("legacy first bounty", 1)
	_win_bounty("legacy repeat bounty", 0)
	a.start_battle(0)
	check(not a.bounty_hammer_claimed and a.hammers == 0, "new run resets bounty claim")
	a.wave = 2
	a.launch_next_wave()
	a.spawn_queue.clear()
	_win_bounty("first bounty after restart", 1)

	for wave in [5, 10]:
		a.wave = wave
		var hammers := a.hammers
		a._spawn_enemy({"id": "infernal", "boss": true})
		a.enemies.back().hp = 0.0
		a._update_enemies(0.0)
		a._sweep_loot_drops()
		check(a.hammers == hammers + 1, "W%d main boss still guarantees a hammer after bounty" % wave)
		_win_bounty("W%d bounty cannot take the main boss guarantee" % wave, 0)

	a.start_battle(2)
	a.wave = 2
	a.launch_next_wave()
	a.spawn_queue.clear()
	a._tick_optional_boss_cd(a.bounty_cd + 0.05)
	var opening_hammers := a.hammers
	check(a.summon_bounty_boss() and a.summon_bounty_boss(), "two concurrent campaign bounties")
	for en in a.enemies:
		en.hp = 0.0
	a._update_enemies(0.0)
	a._sweep_loot_drops()
	check(a.bounty_hammer_claimed and a.hammers == opening_hammers + 1, "same-tick bounty kills share one hammer")

func _sage_rewards() -> void:
	# Campaign wave, chapter index, base gold and flat post-cap gold.
	for fixture in [[3, 0, 12, 35], [20, 2, 26, 45], [30, 1, 29, 48], [40, 2, 38, 63]]:
		var wave: int = fixture[0]
		var base_gold: int = fixture[2]
		var bonus: int = fixture[3]
		a.start_battle(fixture[1])
		a.wave = wave - 1
		a.launch_next_wave()
		a.spawn_queue.clear()
		var max_lv: int = a.get_hero_xp_progress().max_lv
		a.hero.lv = max_lv - 1
		a.hero.xp = float(a.get_hero_xp_progress().need) - 1.0
		var initial_hammers := a.hammers
		for i in range(4):
			var label := "W%d Sage kill %d" % [wave, i + 1]
			var gold := a.gold
			var souls := a.run_souls
			var summoned := a.summon_xp_boss()
			check(summoned, label + " summoned")
			if not summoned:
				break
			var sage: Dictionary = a.enemies.back()
			check(sage.gold == base_gold, label + " capped base gold")
			sage.hp = 0.0
			a._update_enemies(0.0)
			check(a.hero.lv == max_lv, label + " reached or remained at cap")
			check(a.gold - gold == _bounty(base_gold) + (0 if i == 0 else bonus), label + " flat bonus only if already capped")
			check(a.run_souls - souls == 1, label + " no extra souls at stack cap")
			var stacks := mini(i, 2)
			check(int(a.relics_owned.get("xp_overdrive", 0)) == stacks, label + " no crossing stack, maximum two")
			check(is_equal_approx(a.get_xp_overdrive_damage_bonus(), 0.015 * stacks), label + " 1.5% per stack")
			check(a.hammers == initial_hammers and a.loot_drops.is_empty(), label + " never pays a hammer")
			a._tick_optional_boss_cd(a.xp_boss_cd + 0.05)

	var legacy_save := a.serialize_battle().duplicate(true)
	legacy_save.relics_owned["xp_overdrive"] = 16
	a.restore_battle(legacy_save)
	check(int(a.relics_owned.get("xp_overdrive", 0)) == 2 and is_equal_approx(a.get_xp_overdrive_damage_bonus(), 0.03),
		"old save restores at most two Sage stacks and 3% damage")

func _optional_rewards_across_endless() -> void:
	var final_wave := GameData.CAMPAIGN_WAVES
	a.start_battle(0)
	a.wave = final_wave - 1
	a.gold = 1500
	a.hero.lv = 18
	a.launch_next_wave()
	a.spawn_queue.clear()
	check(a.allows_optional_bosses() and a.get_bounty_deposit() == 294, "W40 campaign summons and stake unchanged")
	a._tick_optional_boss_cd(a.get_xp_boss_cd_duration() * 2.0 + 0.05)
	_win_bounty("campaign finale bounty", 1)
	for i in range(2):
		if not a.summon_xp_boss():
			check(false, "campaign finale Sage summon %d" % (i + 1))
			return
		a.enemies.back().hp = 0.0
		a._update_enemies(0.0)
	check(a.hammers == 1 and a.relics_owned.get("xp_overdrive") == 2, "earned campaign hammer and both Sage stacks")
	check(a.bounty_charges > 0 and a.xp_boss_charges > 0 and a.bounty_cd > 0.0 and a.xp_boss_cd > 0.0,
		"both campaign charge pools still active before victory")
	a._check_wave_or_overflow(0.0)
	check(a.campaign_reward_claimed and not GameData.has_battle_checkpoint(), "victory retired the campaign retry point")

	a.continue_endless()
	_check_optional_disabled("continue at W40")
	var saved := GameData.load_battle_checkpoint()
	check(saved.get("wave") == final_wave and saved.get("endless_mode") == true and saved.get("bounty_hammer_claimed") == true,
		"endless checkpoint includes the campaign bounty claim")
	for prefix in ["bounty", "xp_boss"]:
		check(saved.get(prefix + "_unlocked") == false and saved.get(prefix + "_charges") == 0 and saved.get(prefix + "_cd") == 0.0,
			"continued checkpoint clears " + prefix + " unlock, charges and cooldown")
	for reload_checkpoint in [false, true]:
		var label := "restored continuation" if reload_checkpoint else "live continuation"
		if reload_checkpoint:
			a.restore_battle(saved)
			_check_optional_disabled(label)
		check(a.endless_mode and a.hero.lv == 18 and a.get_hero_xp_progress().max_lv == 28, label + " opens ten more hero levels")
		check(a.bounty_hammer_claimed and a.hammers == 1 and a.relics_owned.get("xp_overdrive") == 2,
			label + " keeps the campaign hammer, claim and both stacks")
		check(a.battle_paused_by_modal and not a._pending_relics.is_empty(), label + " offers the finale relic choice")
		for relic in a._pending_relics:
			if relic.id not in ["goblin_ledger", "abyss_starforge"]:
				a.apply_relic_choice(relic.id)
				break
		a.launch_next_wave()
		check(a.wave == final_wave + 1, label + " relic choice releases W41")
		_check_endless_wave(label)
		check(a.relics_owned.get("xp_overdrive") == 2 and is_equal_approx(a.get_xp_overdrive_damage_bonus(), 0.03),
			label + " preserves both campaign Sage stacks")

func _vault() -> void:
	a.start_battle(0, false, true)
	_check_optional_disabled("vault")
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
	check(absf((float(ab["hp"]) - hp_before) - float(ab["max_hp"]) * 0.0105) < 2.0, "abom anti_heal cuts 3.5% heal to 1.05%")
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
	# 5. Inject cast fixtures directly: hex halves haste and blocks shield gain.
	a.start_battle(0)
	a.wave = GameData.CAMPAIGN_WAVES + 5
	a._spawn_enemy({"id": "goblin_bounty", "boss": true, "bounty_boss": true})
	a._spawn_enemy({"id": "xp_sage", "boss": true, "xp_boss": true})
	var gb := a.enemies[0]
	var xs := a.enemies[1]
	gb["hex_timer"] = 3.0
	gb["shield"] = 0.0
	gb["max_shield"] = 0.0
	xs["hex_timer"] = 3.0
	xs["shield"] = 0.0
	xs["max_shield"] = 0.0
	a._boss_cast_mechanic(gb)
	a._boss_cast_mechanic(xs)
	check(absf(float(gb["haste_timer"]) - 1.0) < 0.05 and not a.has_enemy_shield(gb), "goblin_bounty hex dampens haste & no shield")
	check(absf(float(xs["haste_timer"]) - 1.0) < 0.05 and not a.has_enemy_shield(xs), "xp_sage hex dampens haste & blocks shield")
	# 6. W26 shade pacing + Auto-Combat Overdrive ice-seal crisis thaw while Overdrive active
	var w26_plan: Array = a.plan_wave(26)
	var w26_shades: int = w26_plan.filter(func(s): return s.id == "shade").size()
	check(w26_shades >= 6 and w26_shades <= 12 and w26_shades * 2 <= w26_plan.size(), "W26 shade density smoothed (%d/%d)" % [w26_shades, w26_plan.size()])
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
	a.wave = GameData.CAMPAIGN_WAVES + 5
	a._spawn_enemy({"id": "goblin_bounty", "boss": true, "bounty_boss": true})
	var gb2 := a.enemies[0]
	gb2["sunder_timer"] = 3.0
	gb2["shield"] = 0.0
	gb2["max_shield"] = 0.0
	a._boss_cast_mechanic(gb2)
	check(not a.has_enemy_shield(gb2) and absf(float(gb2["haste_timer"]) - 2.0) < 0.05, "goblin_bounty cast has no shield regeneration")
	var w18_plan: Array = a.plan_wave(18)
	var w18_gargs: int = w18_plan.filter(func(s): return s.id == "gargoyle").size()
	check(w18_gargs >= 5 and w18_gargs <= 10 and w18_gargs * 2 <= w18_plan.size(), "W18 gargoyle spike smoothed (%d/%d)" % [w18_gargs, w18_plan.size()])
	# 8. 4 new campaign bosses dampening (dreadlord, pit_lord, magma_titan, void_reaper)
	a.start_battle(0)
	a.wave = 15
	a._spawn_enemy({"id": "dreadlord", "boss": true})
	var dl := a.enemies[0]
	dl["shock_timer"] = 3.0
	a._boss_cast_mechanic(dl)
	check(a.enemies.size() == 1 and absf(float(dl["haste_timer"]) - 0.7) < 0.05, "dreadlord shock cancels shade summon & dampens haste")
	a.start_battle(0)
	a.wave = 25
	a._spawn_enemy({"id": "pit_lord", "boss": true})
	var pl := a.enemies[0]
	pl["sunder_timer"] = 3.0
	pl["shield_taps"] = 0
	a._boss_cast_mechanic(pl)
	check(int(pl["shield_taps"]) == 0, "pit_lord sunder blocks shield gain")
	a.start_battle(0)
	a.wave = 30
	a._spawn_enemy({"id": "magma_titan", "boss": true})
	var mt := a.enemies[0]
	mt["slow_timer"] = 3.0
	mt["shield_taps"] = 0
	a._boss_cast_mechanic(mt)
	check(int(mt["shield_taps"]) == 0 and a.enemies.size() == 1, "magma_titan chill quenches shield & escort")
	a.start_battle(0)
	a.wave = 35
	a._spawn_enemy({"id": "void_reaper", "boss": true})
	var vr := a.enemies[0]
	vr["shock_timer"] = 3.0
	vr["shield_taps"] = 0
	a._boss_cast_mechanic(vr)
	check(int(vr["shield_taps"]) == 0 and absf(float(vr["haste_timer"]) - 0.85) < 0.05, "void_reaper shock blocks shield & dampens phase haste")
