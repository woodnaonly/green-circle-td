extends Node

# Tier 2 Headless Real-Combat Regression Suite
# --------------------------------------------
# Drives Arena's real tick-by-tick combat loop (_update_timers .. _check_wave_or_overflow)
# across campaign progression, meta-power tiers, archetypes, heroes, ascension/mutators,
# endless abyss, Boss CC DR, and anti-stomp edge cases.
#
# CLI user args (after `--`):
#   --full         Run deeper 5-seed / 3-seed matrices (slower, for final sign-off)
#   --mythic-only  Only run Ch1 ZERO rush-to-fusion and reinvestment comparisons
#   --audit-campaign  Compare campaign rosters and meta tiers on shared seeds without manual skills
#   --audit-endless   Compare standard Ch3 MAX direct endless with and without the ice fortress
#   --audit-overdrive Compare automatic combat with and without the bot's extra soul spending
#   --audit-optional  Compare real bounty/XP summons on Ch1 mixed and Lunar stop; --full adds Ch2/3
#   --audit-optional-endless  Attempt both disabled summons in Ch3 MAX direct endless (2 seeds; --full uses 4)
#   --optional-smoke  Run all five optional boss policies on the first Ch1 mixed seed only
#   --audit-optional-b  Seven summon policies on Ch1 ZERO, Ch2 ZERO/MID, Ch3 MID/MAX
#   --audit-fusion-b    Real Ch1 ZERO stop/reinvest pairs for all six mythics
#   --holdout       B audits only: run the two held-out seeds instead of the three baseline seeds
#   --full          B audits only: include both seed sets
#   --optional-b-smoke  Single Ch1 ZERO twice-per-type run
#   --report-only  Print full telemetry without failing assertions (for tuning loops)

const BASE_SEED := 20260409
const B_HOLDOUT_SEEDS: Array[int] = [20300117, 20300829]
const DT := 0.05
const MAX_WAVE_SEC := 240.0
const MAX_BATTLE_SEC := 2800.0

var a: Arena = null
var failures := 0
var checks := 0
var report_only := false
var full_mode := false
var holdout_only := false

var _battle_done := false
var _battle_kind := ""
var _soft_failures := 0
var _b_rows := 0

# Observe individual settlements, not whole-tick deltas: several enemies can
# die in the same tick, and a bounty's drops need not be collected on defeat.
class OptionalBossProbe extends Arena:
	# First legal second from the indicated wave, never stacking with a boss.
	const OCCASIONAL_WAVES := {"xp": [6, 16], "bounty": [8, 18]}
	var policy: String
	var ledger: Dictionary
	var pending_drops: Array[Dictionary] = []
	var bounties: Array[Dictionary] = []
	var rewarding: Dictionary = {}
	var first_cap_wave := 0
	var invalid_summons := 0
	var blocked_attempts := 0

	func begin(method: String) -> void:
		policy = method
		ledger = {}
		for key in ["bounty", "xp"]:
			ledger[key] = {
				"count": 0, "first": 0, "last": 0, "kills": 0, "first_kill": 0, "cost": 0,
				"paid": 0, "picked": 0, "hammers": 0, "souls": 0, "xp_fed": 0.0,
				"at_cap": 0, "timer_added": 0.0, "waves": [], "hammers_awarded": 0,
				"paid_at_cap": 0, "paid_on_cap": 0
			}
		pending_drops.clear()
		bounties.clear()
		rewarding = {}
		first_cap_wave = 0
		invalid_summons = 0
		blocked_attempts = 0

	func occasional_limit() -> int:
		return 1 if policy == "once" else (2 if policy == "twice" else 0)

	func optional_bosses_inactive() -> bool:
		return not allows_optional_bosses() and not _bounty_unlocked and not _xp_boss_unlocked \
			and bounty_charges == 0 and xp_boss_charges == 0 and bounty_cd == 0.0 and xp_boss_cd == 0.0 \
			and get_bounty_charges() == 0 and get_xp_charges() == 0 \
			and not can_summon_bounty() and not can_summon_xp_boss()

	func _try_blocked_summons() -> void:
		var before_gold := gold
		var before_timer := wave_overtime
		var before_count := enemies.size()
		var bounty_spawned := summon_bounty_boss()
		var xp_spawned := summon_xp_boss()
		blocked_attempts += 2
		if bounty_spawned or xp_spawned or not optional_bosses_inactive() \
				or gold != before_gold or wave_overtime != before_timer or enemies.size() != before_count:
			invalid_summons += 1

	# Once per second, at most one charge per type per wave. The staggered
	# variant also skips main bosses and never stacks two optional bosses.
	func try_summons() -> void:
		if not in_wave or policy == "none":
			return
		if policy == "blocked":
			_try_blocked_summons()
			return
		var limit := occasional_limit()
		var avoid_boss := policy == "staggered" or limit > 0
		if avoid_boss and wave % 5 == 0:
			return
		for key in ledger:
			var row: Dictionary = ledger[key]
			if row.last == wave:
				continue
			if limit > 0:
				if row.count >= limit or wave < OCCASIONAL_WAVES[key][row.count]:
					continue
			elif policy not in [key, "both", "staggered"]:
				continue
			if avoid_boss and not get_active_boss().is_empty():
				return
			var bounty: bool = key == "bounty"
			if not (can_summon_bounty() if bounty else can_summon_xp_boss()):
				continue
			var charges := get_bounty_charges() if bounty else get_xp_charges()
			var cost := get_bounty_deposit() if bounty else 0
			var before_gold := gold
			var before_timer := wave_overtime
			var ok := summon_bounty_boss() if bounty else summon_xp_boss()
			var remaining := get_bounty_charges() if bounty else get_xp_charges()
			if not ok or charges - remaining != 1 or before_gold - gold != cost:
				invalid_summons += 1
			if not ok:
				continue
			if bounty:
				bounties.append(enemies.back())
			row.count += 1
			row.last = wave
			row.waves.append(wave)
			if row.first == 0:
				row.first = wave
			row.cost += before_gold - gold
			row.timer_added += wave_overtime - before_timer

	func _on_enemy_killed(en: Dictionary) -> void:
		if not en.bounty_boss and not en.xp_boss:
			super._on_enemy_killed(en)
			return
		var row: Dictionary = ledger["bounty" if en.bounty_boss else "xp"]
		var old_gold := gold
		var old_hammers := hammers
		var old_souls := run_souls_earned
		var old_drops := loot_drops.size()
		var was_capped: bool = hero.lv >= get_hero_xp_progress().max_lv
		if was_capped:
			row.at_cap += 1
		rewarding = row
		super._on_enemy_killed(en)
		rewarding = {}
		if row.kills == 0:
			row.first_kill = wave
		row.kills += 1
		row.paid += gold - old_gold
		# Direct gold includes normal kill gold. Keep the crossing kill separate
		# from kills made entirely at cap, without copying Arena's reward math.
		if was_capped:
			row.paid_at_cap += gold - old_gold
		elif first_cap_wave == wave:
			row.paid_on_cap += gold - old_gold
		row.hammers += hammers - old_hammers
		row.hammers_awarded += hammers - old_hammers
		row.souls += run_souls_earned - old_souls
		for i in range(old_drops, loot_drops.size()):
			if loot_drops[i].kind == "hammer":
				row.hammers_awarded += int(loot_drops[i].val)
			pending_drops.append({"item": loot_drops[i], "row": row})

	func _gain_hero_xp(amount: float) -> void:
		# Count XP sent to the leveling function before clipping, not the XP
		# nominally advertised for kills that convert directly at max level.
		if not rewarding.is_empty() and first_cap_wave == 0:
			rewarding.xp_fed += amount
		var old_level: int = hero.lv
		super._gain_hero_xp(amount)
		if old_level != hero.lv and hero.lv == get_hero_xp_progress().max_lv:
			first_cap_wave = wave

	func _collect_loot(d: Dictionary, gold_ratio: float) -> void:
		var old_gold := gold
		var old_hammers := hammers
		super._collect_loot(d, gold_ratio)
		for i in range(pending_drops.size()):
			var drop := pending_drops[i]
			if is_same(drop.item, d):
				drop.row.picked += gold - old_gold
				drop.row.hammers += hammers - old_hammers
				pending_drops.remove_at(i)
				break

var _optional: OptionalBossProbe

func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		if report_only:
			_soft_failures += 1
			print("combat_sim [SOFT-FAIL]: " + msg)
		else:
			failures += 1
			push_error("combat_sim [FAIL]: " + msg)

func _on_battle_ended(kind: String, _summary: Dictionary) -> void:
	_battle_done = true
	_battle_kind = kind

func _on_relic_choice(options: Array) -> void:
	if options.is_empty():
		return
	var prio := [
		"abyss_wrath", "abyss_chrono", "abyss_starforge",
		"sharp_blades", "haste_drums", "giant_slayer", "mythic_crown",
		"eagle_lens", "frost_heart", "arcane_tome", "goblin_ledger"
	]
	if a.wave <= 10:
		prio = [
			"goblin_ledger", "sharp_blades", "haste_drums", "eagle_lens",
			"frost_heart", "giant_slayer", "arcane_tome", "mythic_crown"
		]
	var chosen := str(options[0].get("id", ""))
	var best_rank := 999
	for opt in options:
		var oid := str(opt.get("id", ""))
		var r := prio.find(oid)
		if r >= 0 and r < best_rank:
			best_rank = r
			chosen = oid
	a.apply_relic_choice(chosen)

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

func _setup_meta(profile: String, hero_id: String = "blademaster") -> void:
	GameData.selected_hero = hero_id
	GameData.selected_ascension = 0
	GameData.active_mutators.clear()
	GemSystem.inventory.clear()
	GemSystem.next_uid = 1
	GemSystem.presets[GemSystem.active_preset] = {}

	if profile == "ZERO":
		GameData.talents = {"atk_mastery": 0, "econ_mastery": 0, "mythic_mastery": 0, "cap_mastery": 0}
		GameData.hero_stars = {"blademaster": 1, "archmage": 1, "shadow_hunter": 1}
		GameData.paragon_lv = 0
		GameData.best_waves = {0: 0, 1: 0, 2: 0}
	elif profile == "MID":
		# Mid-game progression: Lv.5 talents, 3-star heroes, 6 R2-R3 slot-0 signature gems
		GameData.talents = {"atk_mastery": 5, "econ_mastery": 5, "mythic_mastery": 5, "cap_mastery": 4}
		GameData.hero_stars = {"blademaster": 3, "archmage": 3, "shadow_hunter": 3}
		GameData.paragon_lv = 0
		GameData.best_waves = {0: 40, 1: 25, 2: 0}
		var mid_specs := [
			["archer", "archer_dmg", 2, 0],
			["frost", "frost_slow", 2, 0],
			["poison", "poison_dot", 2, 0],
			["cannon", "cannon_dmg", 3, 0],
			["lightning", "lightning_chain", 2, 0],
			["aura", "aura_buff", 3, 0]
		]
		for sp in mid_specs:
			_equip_synthetic_gem(sp[0], sp[1], sp[2], sp[3])
	elif profile == "MAX":
		# Endgame maxed progression: max talents, 5-star heroes, Paragon 30, 12 compliant R4 gems
		GameData.talents = {"atk_mastery": 10, "econ_mastery": 10, "mythic_mastery": 10, "cap_mastery": 8}
		GameData.hero_stars = {"blademaster": 5, "archmage": 5, "shadow_hunter": 5}
		GameData.paragon_lv = GameData.PARAGON_MAX_LV
		GameData.best_waves = {0: 40, 1: 40, 2: 40}
		var max_specs := [
			["archer", "archer_dmg", 4, 0], ["archer", "dmg_pct", 4, 1],
			["frost", "frost_freeze", 4, 0], ["frost", "spd_pct", 4, 1],
			["poison", "poison_dot", 4, 0], ["poison", "crit_rate", 4, 1],
			["cannon", "cannon_dmg", 4, 0], ["cannon", "crit_dmg", 4, 1],
			["lightning", "lightning_chain", 4, 0], ["lightning", "mythic_dmg", 4, 1],
			["aura", "aura_buff", 4, 0], ["aura", "boss_dmg", 4, 1]
		]
		for sp in max_specs:
			_equip_synthetic_gem(sp[0], sp[1], sp[2], sp[3])

func _get_sorted_pad_indices() -> Array[int]:
	var idxs: Array[int] = []
	for i in range(a.pads.size()):
		idxs.append(i)
	var cx: float = a.world_w * 0.5
	var cy: float = a.world_h * 0.5
	idxs.sort_custom(func(i1: int, i2: int) -> bool:
		var p1: Dictionary = a.pads[i1]
		var p2: Dictionary = a.pads[i2]
		var v1: int = 1 if bool(p1.get("vip", false)) else 0
		var v2: int = 1 if bool(p2.get("vip", false)) else 0
		if v1 != v2:
			return v1 > v2
		var e1: int = 1 if bool(p1.get("econ_zone", false)) else 0
		var e2: int = 1 if bool(p2.get("econ_zone", false)) else 0
		if e1 != e2:
			return e1 > e2
		var d1: float = (p1["pos"] as Vector2).distance_to(Vector2(cx, cy))
		var d2: float = (p2["pos"] as Vector2).distance_to(Vector2(cx, cy))
		return d1 < d2
	)
	return idxs

func _pick_branch(strategy: String, tid: String, pad_idx: int) -> String:
	var branches: Array = GameData.TOWERS[tid].get("branches", [])
	if branches.is_empty():
		return ""
	if strategy == "pure_cannon_ground":
		return "siege_breaker"
	if strategy == "pure_cannon_air":
		return "cluster_bomb"
	match tid:
		"archer":
			return "sniper" if (pad_idx % 2 == 0) else "multishot"
		"frost":
			return "blizzard_spire" if (pad_idx % 2 == 0) else "ice_lance"
		"poison":
			return "plague_cloud" if (pad_idx % 2 == 0) else "venom_lord"
		"cannon":
			return "cluster_bomb" if (pad_idx % 2 == 0) else "siege_breaker"
		"lightning":
			return "chain_storm" if (pad_idx % 2 == 0) else "thunder_orb"
		"aura":
			return "war_drum" if (pad_idx % 2 == 0) else "gold_totem"
	return str(branches[0]["id"])

func _get_build_plan(strategy: String) -> Array[String]:
	match strategy:
		"balanced_smart":
			return ["archer", "frost", "cannon", "lightning", "poison", "aura",
				"archer", "lightning", "cannon", "frost", "poison", "archer",
				"cannon", "lightning", "frost", "aura", "poison", "archer"]
		"archer_aura":
			return ["archer", "aura", "archer", "frost", "archer", "aura",
				"archer", "archer", "aura", "frost", "archer", "aura",
				"archer", "archer", "aura", "archer", "frost", "archer"]
		"storm_archer":
			return ["archer", "lightning", "frost", "aura", "archer", "lightning",
				"archer", "lightning", "aura", "archer", "lightning", "frost",
				"archer", "lightning", "aura", "archer", "lightning", "archer"]
		"cannon_frost":
			return ["frost", "cannon", "aura", "frost", "cannon", "frost",
				"cannon", "aura", "frost", "cannon", "frost", "cannon",
				"aura", "frost", "cannon", "frost", "cannon", "frost"]
		"poison_aura":
			return ["poison", "aura", "frost", "poison", "aura", "poison",
				"poison", "aura", "frost", "poison", "aura", "poison",
				"poison", "aura", "frost", "poison", "aura", "poison"]
		"pure_archer", "one_tower_only":
			return ["archer"]
		"pure_cannon_air", "pure_cannon_ground":
			return ["cannon"]
		"pure_lightning":
			return ["lightning"]
		"pure_poison":
			return ["poison"]
		"pure_frost":
			return ["frost"]
		"spam_lv1":
			return ["archer", "frost", "cannon", "lightning", "poison", "aura"]
	return ["archer", "frost", "cannon", "lightning", "poison", "aura"]

func _bot_spend_gold(strategy: String, w: int, pad_order: Array[int], skip_fusion: String = "") -> void:
	if strategy == "afk_none":
		return
	var plan := _get_build_plan(strategy)
	var allow_fusion := skip_fusion != "*" and not strategy.begins_with("pure_") and strategy != "one_tower_only" and strategy != "spam_lv1"
	var allow_upgrade := strategy != "spam_lv1"
	var target_towers: int = mini(a.pads.size(), mini(18, 2 + int(w / 2)))
	if strategy == "one_tower_only":
		target_towers = 1
	elif strategy == "spam_lv1":
		target_towers = mini(a.pads.size(), 18)
	elif a.endless_mode:
		target_towers = mini(a.pads.size(), 20)

	var reserve_gold: int = 0
	if strategy != "spam_lv1" and strategy != "one_tower_only":
		if w >= 5 and w <= 18 and a.enemies.size() < 12:
			reserve_gold = mini(360, (w - 4) * 30)

	if strategy != "spam_lv1":
		while a.can_buy_hammer_with_souls() and a.run_souls >= 8:
			if not a.buy_hammer_with_souls():
				break

	var safety := 0
	while safety < 60:
		safety += 1
		var did_action := false

		# 1) Star-break (works for both campaign W25+ ★1-3 and endless ★1-25 via Arena.can_star_break)
		if allow_upgrade:
			var best_sb := -1
			var best_sb_cost := 999999999
			var best_sb_hammer := false
			for pi in pad_order:
				if not a.can_star_break(pi):
					continue
				var p: Dictionary = a.pads[pi]
				var is_m := str(p.get("mythic_id", "")) != ""
				var h_cost: int = a.star_break_hammer_cost(pi)
				var hg_cost: int = a.star_break_hammer_gold_cost(pi)
				if a.hammers >= h_cost and a.gold >= hg_cost and is_m:
					if hg_cost < best_sb_cost:
						best_sb = pi
						best_sb_cost = hg_cost
						best_sb_hammer = true
				else:
					var g_cost: int = a.star_break_cost(pi)
					if a.gold >= g_cost and (is_m or int(p.get("star_lv", 0)) < 3):
						if g_cost < best_sb_cost:
							best_sb = pi
							best_sb_cost = g_cost
							best_sb_hammer = false
			if best_sb >= 0 and a.star_break_tower(best_sb, best_sb_hammer):
				did_action = true
				continue

		# 2) Mythic fusion
		if allow_fusion and (w >= 14 or a.endless_mode):
			for pi in pad_order:
				var p: Dictionary = a.pads[pi]
				if str(p.get("tower_id", "")) == "" or str(p.get("mythic_id", "")) != "":
					continue
				if int(p.get("level", 1)) < 5:
					continue
				var cands: Array[Dictionary] = a.get_fusion_candidates(pi)
				for c in cands:
					if str(c["mythic_id"]) == skip_fusion:
						continue
					var cost: int = int(c.get("cost", 999999))
					if a.gold >= cost and a.fuse_mythic(pi, int(c["partner_idx"]), str(c["mythic_id"])):
						did_action = true
						break
				if did_action:
					break
			if did_action:
				continue

		# 3) Count built towers & find next empty pad
		var built_cnt := 0
		var empty_pad := -1
		for pi in pad_order:
			if str(a.pads[pi].get("tower_id", "")) != "":
				built_cnt += 1
			elif empty_pad == -1:
				empty_pad = pi

		# 4) Build up to target_towers
		if built_cnt < target_towers and empty_pad >= 0:
			var tid: String = plan[built_cnt % plan.size()]
			var bcost: int = int(GameData.TOWERS[tid]["cost"])
			if a.gold - reserve_gold >= bcost or built_cnt < 3:
				if a.gold >= bcost and a.build_tower(empty_pad, tid):
					did_action = true
					continue

		# 5) Upgrade towers
		if allow_upgrade:
			if a.hammers > 0:
				var h_pi := -1
				var h_lv := -1
				for pi in pad_order:
					var p: Dictionary = a.pads[pi]
					if str(p.get("tower_id", "")) == "" or str(p.get("mythic_id", "")) != "":
						continue
					var lv: int = int(p.get("level", 1))
					if lv >= 5:
						continue
					if lv == 4 and str(p.get("branch", "")) == "":
						a.choose_branch(pi, _pick_branch(strategy, str(p["tower_id"]), pi))
					if lv >= 3 and lv > h_lv:
						h_lv = lv
						h_pi = pi
				if h_pi >= 0 and a.upgrade_tower(h_pi, true, false):
					var p_h: Dictionary = a.pads[h_pi]
					if int(p_h.get("level", 1)) == 4 and str(p_h.get("branch", "")) == "":
						a.choose_branch(h_pi, _pick_branch(strategy, str(p_h["tower_id"]), h_pi))
					did_action = true
					continue

			var best_pi := -1
			var best_lv := 99
			var best_cost := 999999
			for pi in pad_order:
				var p: Dictionary = a.pads[pi]
				if str(p.get("tower_id", "")) == "" or str(p.get("mythic_id", "")) != "":
					continue
				var lv: int = int(p.get("level", 1))
				if lv >= 5:
					continue
				if lv == 4 and str(p.get("branch", "")) == "":
					a.choose_branch(pi, _pick_branch(strategy, str(p["tower_id"]), pi))
				var ucost: int = a.get_upgrade_cost(pi)
				if ucost > 0 and ucost <= a.gold - reserve_gold:
					if lv < best_lv or (lv == best_lv and ucost < best_cost):
						best_lv = lv
						best_cost = ucost
						best_pi = pi
			if best_pi >= 0 and a.upgrade_tower(best_pi, false, false):
				var p2: Dictionary = a.pads[best_pi]
				if int(p2.get("level", 1)) == 4 and str(p2.get("branch", "")) == "":
					a.choose_branch(best_pi, _pick_branch(strategy, str(p2["tower_id"]), best_pi))
				did_action = true
				continue

		if not did_action:
			break

func _tick_combat() -> void:
	a._invalidate_frame_enemy_caches()
	a._update_timers(DT)
	a._update_spawner(DT)
	a._update_enemies(DT)
	a._update_hero(DT)
	a._update_towers(DT)
	a._update_projectiles(DT)
	a._update_loot_and_fx(DT)
	a._check_wave_or_overflow(DT)
	a.particles.clear()
	a.floating_texts.clear()

func _main_overtime_started(previous_ticks: int) -> bool:
	if a._boss_overtime_ticks <= previous_ticks:
		return false
	var boss := a._get_overtime_boss()
	return not boss.is_empty() and not boss.bounty_boss and not boss.xp_boss

func _run_one_battle(cfg: Dictionary) -> Dictionary:
	var tier: int = int(cfg.get("tier", 0))
	var meta: String = str(cfg.get("meta", "ZERO"))
	var strategy: String = str(cfg.get("strategy", "balanced_smart"))
	var hero_id: String = str(cfg.get("hero", "blademaster"))
	var sim_seed: int = int(cfg.get("seed", BASE_SEED))
	var asc: int = int(cfg.get("asc", 0))
	var mutators: Array = cfg.get("mutators", [])
	var direct_endless: bool = bool(cfg.get("direct_endless", false))
	var max_wave: int = int(cfg.get("max_wave", 40))
	var auto_only: bool = bool(cfg.get("auto_only", false))
	var skip_fusion: String = str(cfg.get("skip_fusion", ""))

	_setup_meta(meta, hero_id)
	GameData.selected_ascension = asc
	GameData.active_mutators.clear()
	for m in mutators:
		GameData.active_mutators.append(str(m))

	seed(sim_seed)
	_battle_done = false
	_battle_kind = ""

	a.call("set_battle_seed", sim_seed)
	a.start_battle(tier, direct_endless, false)
	a.auto_combat = (strategy != "afk_none")
	a.auto_wave = false
	a.game_speed = 1.0

	var pad_order := _get_sorted_pad_indices()
	var loop_len: float = float(a.loop_lengths[0]) if a.loop_lengths.size() > 0 else 2608.0
	var total_sec := 0.0
	var wave_sec := 0.0
	var max_wave_sec_seen := 0.0
	var deadlock := false
	var holy_trigger_wave := 0
	var first_overlap := 0
	var first_overtime := 0
	var first_main_overtime := 0
	var manual_overdrive_casts := 0
	var had_holy := bool(a.holy_grace_ready)
	var boss_alive_ticks := 0
	var boss_cc_ticks := 0

	# Per-wave midgame telemetry (W10, W16, W20)
	var mid_stats: Dictionary = {}
	var cur_w_peak := 0
	var cur_w_max_dist := 0.0

	_bot_spend_gold(strategy, int(a.wave) + 1, pad_order, skip_fusion)
	a.launch_next_wave(false)
	if _optional != null and direct_endless:
		_check(a.wave == GameData.CAMPAIGN_WAVES + 1 and _optional.optional_bosses_inactive(),
			"Endless seed=%d: optional bosses must stay locked at opening" % sim_seed)
	var prev_wave: int = int(a.wave)

	while not _battle_done and total_sec < MAX_BATTLE_SEC:
		if a.battle_paused_by_modal:
			if not a._pending_relics.is_empty():
				_on_relic_choice(a._pending_relics)
			else:
				_battle_kind = "blocked_modal"
				break

		if _optional != null and roundi(total_sec / DT) % roundi(1.0 / DT) == 0:
			_optional.try_summons()
		if not auto_only and strategy != "afk_none" and a.in_wave and a.soul_overdrive_timer <= 0.0 and a.run_souls >= 3:
			var cap_now: int = a.get_monster_cap()
			if (a.wave % 5 == 0 and not a.get_active_boss().is_empty()) or a.enemies.size() >= int(float(cap_now) * 0.65):
				if a.trigger_soul_overdrive():
					manual_overdrive_casts += 1

		var prior_overtime := a._boss_overtime_ticks
		_tick_combat()

		total_sec += DT
		wave_sec += DT
		if wave_sec > max_wave_sec_seen:
			max_wave_sec_seen = wave_sec

		if a.enemies.size() > cur_w_peak:
			cur_w_peak = a.enemies.size()

		# Track Boss hard-CC uptime ratio & midgame wave progress
		for en in a.enemies:
			var d_en: float = float(en.get("dist", 0.0))
			if d_en > cur_w_max_dist:
				cur_w_max_dist = d_en
			if bool(en.get("boss", false)):
				boss_alive_ticks += 1
				if float(en.get("freeze_timer", 0.0)) > 0.0 or float(en.get("stun_timer", 0.0)) > 0.0:
					boss_cc_ticks += 1

		if wave_sec > MAX_WAVE_SEC:
			deadlock = true
			_battle_done = true
			_battle_kind = "wave_deadlock"
			break

		if had_holy and not a.holy_grace_ready and holy_trigger_wave == 0:
			holy_trigger_wave = a.wave
		had_holy = bool(a.holy_grace_ready)
		if first_overtime == 0 and a._boss_overtime_ticks > 0:
			first_overtime = a.wave
		if first_main_overtime == 0 and _main_overtime_started(prior_overtime):
			first_main_overtime = a.wave

		if int(a.wave) != prev_wave:
			if first_overlap == 0:
				first_overlap = prev_wave
			if prev_wave in [10, 16, 20] and not mid_stats.has(prev_wave):
				var sp_m := 0
				for p_m in a.pads:
					if str(p_m.get("tower_id", "")) != "":
						sp_m += int(p_m.get("spent", 0))
				mid_stats[prev_wave] = {
					"peak": cur_w_peak,
					"loop_pct": (cur_w_max_dist / maxf(1.0, loop_len)) * 100.0,
					"clear_sec": wave_sec,
					"cum_gold": int(a.gold) + sp_m
				}
			prev_wave = int(a.wave)
			wave_sec = 0.0
			cur_w_peak = 0
			cur_w_max_dist = 0.0
			_bot_spend_gold(strategy, int(a.wave), pad_order, skip_fusion)

		if not _battle_done and not a.in_wave:
			if not a._pending_relics.is_empty():
				_on_relic_choice(a._pending_relics)
			if int(a.wave) in [10, 16, 20] and not mid_stats.has(int(a.wave)):
				var sp_m2 := 0
				for p_m2 in a.pads:
					if str(p_m2.get("tower_id", "")) != "":
						sp_m2 += int(p_m2.get("spent", 0))
				mid_stats[int(a.wave)] = {
					"peak": cur_w_peak,
					"loop_pct": (cur_w_max_dist / maxf(1.0, loop_len)) * 100.0,
					"clear_sec": wave_sec,
					"cum_gold": int(a.gold) + sp_m2
				}
			if a.wave >= max_wave:
				_battle_done = true
				_battle_kind = "reached_cap"
				break
			_bot_spend_gold(strategy, int(a.wave) + 1, pad_order, skip_fusion)
			a.launch_next_wave(false)
			prev_wave = int(a.wave)
			wave_sec = 0.0
			cur_w_peak = 0
			cur_w_max_dist = 0.0

		if not _battle_done and int(total_sec * 20.0) % 40 == 0 and a.gold >= 150:
			_bot_spend_gold(strategy, int(a.wave), pad_order, skip_fusion)

	var dmg_by_type: Dictionary = {}
	var total_tower_spent := 0
	var mythic_cnt := 0
	var top_pad := -1
	var top_pad_dmg := 0.0
	var cryo_pads: Array[int] = []
	for pi in range(a.pads.size()):
		var p: Dictionary = a.pads[pi]
		var tid := str(p.get("tower_id", ""))
		if tid == "":
			continue
		var mid := str(p.get("mythic_id", ""))
		var key := ("M:" + mid) if mid != "" else tid
		if mid != "":
			mythic_cnt += 1
		if mid == "cryo_fortress":
			cryo_pads.append(pi)
		var pad_dmg: float = float(p.get("dealt_dmg", 0.0))
		if pad_dmg > top_pad_dmg:
			top_pad_dmg = pad_dmg
			top_pad = pi
		dmg_by_type[key] = float(dmg_by_type.get(key, 0.0)) + pad_dmg
		total_tower_spent += int(p.get("spent", 0))

	var hero_dmg: float = float(a.damage_stats.get("hero", 0.0))
	var skill_dmg: float = float(a.damage_stats.get("skills", 0.0))
	var total_dmg: float = hero_dmg + skill_dmg
	for v in dmg_by_type.values():
		total_dmg += float(v)

	var top_share := 0.0
	var top_key := "-"
	for k in dmg_by_type.keys():
		var sh: float = float(dmg_by_type[k]) / maxf(1.0, total_dmg)
		if sh > top_share:
			top_share = sh
			top_key = str(k)

	var gold_rem_ratio: float = float(a.gold) / maxf(1.0, float(a.gold + total_tower_spent))
	var boss_cc_ratio: float = float(boss_cc_ticks) / float(maxi(1, boss_alive_ticks))
	# Keep the existing active-type guardrail. Audit shares use the battle summary's denominator.
	var full_dmg: float = maxf(1.0, total_dmg + a._retired_dmg_total)
	var cryo_detail := PackedStringArray()
	for pi in cryo_pads:
		var p: Dictionary = a.pads[pi]
		cryo_detail.append("#%d:%dstar:%.2f%%" % [pi, int(p.star_lv), 100.0 * float(p.dealt_dmg) / full_dmg])
	var top_pad_id := "-"
	if top_pad >= 0:
		var p: Dictionary = a.pads[top_pad]
		top_pad_id = "%s#%d" % [p.mythic_id if p.mythic_id != "" else p.tower_id, top_pad]
	var end_reason := _battle_kind if _battle_kind != "" else "timeout"
	if end_reason in ["defeat", "endless_over"]:
		end_reason = "overtime_limit" if a._boss_overtime_ticks >= 10 else "overflow"

	return {
		"kind": _battle_kind if _battle_kind != "" else "timeout",
		"end_reason": end_reason,
		"victory": (_battle_kind == "victory" or _battle_kind == "reached_cap"),
		"deadlock": deadlock,
		"wave": int(a.wave),
		"cleared": int(a.last_cleared_wave),
		"sec": total_sec,
		"max_wave_sec": max_wave_sec_seen,
		"end_gold": int(a.gold),
		"spent_gold": total_tower_spent,
		"gold_rem_ratio": gold_rem_ratio,
		"holy_w": holy_trigger_wave,
		"overlap_w": first_overlap,
		"overtime_w": first_overtime,
		"main_overtime_w": first_main_overtime,
		"manual_overdrive": manual_overdrive_casts,
		"soul_hammers": a.soul_hammers_bought,
		"mythics": mythic_cnt,
		"hero_skill_pct": (hero_dmg + skill_dmg) / maxf(1.0, total_dmg),
		"top_key": top_key,
		"top_share": top_share,
		"top_type_full_share": float(dmg_by_type.get(top_key, 0.0)) / full_dmg,
		"top_pad_id": top_pad_id,
		"top_pad_share": top_pad_dmg / full_dmg,
		"retired_share": a._retired_dmg_total / full_dmg,
		"cryo_detail": ",".join(cryo_detail),
		"boss_cc_ratio": boss_cc_ratio,
		"mid_stats": mid_stats
	}

func _rush_fusion(mid: String, primary: int, partner: int) -> bool:
	var recipe: Dictionary = GameData.MYTHIC_TOWERS[mid]
	var branches := {
		"archer": "multishot", "aura": "war_drum", "cannon": "cluster_bomb",
		"frost": "blizzard_spire", "lightning": "chain_storm", "poison": "plague_cloud"
	}
	for pi in [primary, partner]:
		var tid := str(recipe["p1"] if pi == primary else recipe["p2"])
		var p: Dictionary = a.pads[pi]
		if p.tower_id == "" and not a.build_tower(pi, tid):
			return false
		while int(p.level) < 5:
			if p.level == 4:
				if p.branch == "":
					a.choose_branch(pi, branches[tid])
				if a.hammers == 0 and a.can_buy_hammer_with_souls():
					a.buy_hammer_with_souls()
			if not a.upgrade_tower(pi, p.level == 4 and a.hammers > 0, false):
				return false
	return a.fuse_mythic(primary, partner, mid)

func _run_fusion(mid: String, sim_seed: int, reinvest: bool) -> Dictionary:
	_setup_meta("ZERO")
	seed(sim_seed)
	_battle_done = false
	_battle_kind = ""
	a.set_battle_seed(sim_seed)
	a.start_battle(0)
	a.auto_combat = true
	a.auto_wave = true
	a.auto_wave_delay = 0.0 # Let Arena launch W1, then use its normal 0.85s between waves.

	var order := _get_sorted_pad_indices()
	var portal: Vector2 = a.loops[0][0]
	var vips := order.filter(func(pi: int) -> bool: return a.pads[pi].vip)
	vips.sort_custom(func(i: int, j: int) -> bool:
		return portal.distance_squared_to(a.pads[i].pos) < portal.distance_squared_to(a.pads[j].pos)
	)
	var primary: int = vips[0]
	var partner := -1
	for pi in order:
		if not a.pads[pi].vip and (a.pads[primary].pos as Vector2).distance_to(a.pads[pi].pos) <= 275.0:
			partner = pi
			break
	# The next VIP nearest the entrance is on the returning leg of the loop.
	var backline: int = vips[1]
	var support_count := 0
	var fusion_w := 0
	var formation := {}
	var first_overlap := 0
	var first_overtime := 0
	var first_main_overtime := 0
	var first_grace := 0
	var prior_grace := 0
	var first_pressure := 0
	var wave_ticks := 0
	var max_active_ticks := 0
	var active_ticks := 0
	var ticks := 0
	while not _battle_done and ticks * DT < MAX_BATTLE_SEC:
		if a.battle_paused_by_modal:
			# Relics are normally resolved synchronously by the signal handler.
			if a._pending_relics.is_empty():
				_battle_kind = "blocked_modal"
				break
			_on_relic_choice(a._pending_relics)
		if ticks % 40 == 0:
			if fusion_w == 0:
				if _rush_fusion(mid, primary, partner):
					fusion_w = a.wave
					formation = {
						"tick": ticks, "gold": a.gold, "souls": a.run_souls, "hammers": a.hammers,
						"level": a.hero.lv, "xp": a.hero.xp, "rng": str(a.battle_rng.state),
						"relics": a.relics_owned.duplicate()
					}
			elif reinvest:
				if support_count == 0 and a.build_tower(partner, "frost"):
					support_count += 1
				if support_count == 1 and a.build_tower(backline, "archer"):
					support_count += 1
				if support_count == 2:
					_bot_spend_gold("balanced_smart", a.wave, order)

		if _optional != null and fusion_w > 0 and ticks % roundi(1.0 / DT) == 0:
			_optional.try_summons()
		var previous_wave := a.wave
		var was_active := a.in_wave
		var had_grace := a.holy_grace_ready
		var prior_overtime := a._boss_overtime_ticks
		_tick_combat()
		ticks += 1
		active_ticks = active_ticks + 1 if was_active else 0
		max_active_ticks = maxi(max_active_ticks, active_ticks)
		if a.wave != previous_wave:
			active_ticks = 0
		wave_ticks = wave_ticks + 1 if a.wave == previous_wave else 0
		if wave_ticks * DT > MAX_WAVE_SEC:
			_battle_kind = "wave_deadlock"
			break

		# Ignore the partial wave of fusion. Automatic overlap advances the
		# counter before returning, so blame the unfinished previous wave.
		if fusion_w == 0 or previous_wave <= fusion_w:
			if had_grace and not a.holy_grace_ready:
				prior_grace = previous_wave
		else:
			if first_overlap == 0 and was_active and a.wave != previous_wave:
				first_overlap = previous_wave
			if first_overtime == 0 and a._boss_overtime_ticks > 0:
				first_overtime = previous_wave
			if first_main_overtime == 0 and _main_overtime_started(prior_overtime):
				first_main_overtime = previous_wave
			if first_grace == 0 and had_grace and not a.holy_grace_ready:
				first_grace = previous_wave
			if first_pressure == 0 and (first_overlap > 0 or first_overtime > 0 or first_grace > 0):
				first_pressure = previous_wave

	var kind := _battle_kind if _battle_kind != "" else "timeout"
	if kind == "defeat":
		kind = "boss_timeout" if a._boss_overtime_ticks >= 10 else "overflow"
	var label := "%s/%s seed=%d" % [mid, "reinvest" if reinvest else "stop", sim_seed]
	if _optional != null:
		label += " policy=" + _optional.policy
	var towers := a.pads.filter(func(p: Dictionary) -> bool: return p.tower_id != "").size()
	print("COMBAT | FUSION %s | fuse=%s pressure=%d overlap=%d overtime=%d grace=%d prior_grace=%d cleared=%d end=%s@%d gold=%d towers=%d" % [
		label, str(fusion_w) if fusion_w > 0 else "unformed", first_pressure, first_overlap,
		first_overtime, first_grace, prior_grace, a.last_cleared_wave, kind, a.wave, a.gold, towers
	])
	_check(kind in ["victory", "boss_timeout", "overflow"], "%s incomplete: %s" % [label, kind])
	if fusion_w > 0 and reinvest:
		_check(support_count == 2 and towers >= 3, label + " missing frost or backline archer")
	if fusion_w > 0 and not reinvest:
		_check(towers == 1 and a.pads[primary].mythic_id == mid and a.pads[primary].star_lv == 0, label + " invested after fusion")
	return {
		"fuse": fusion_w, "pressure": first_pressure, "cleared": a.last_cleared_wave, "end": kind,
		"overtime_w": first_overtime, "overlap_w": first_overlap, "holy_w": first_grace,
		"main_overtime_w": first_main_overtime, "prior_grace": prior_grace, "formation": formation,
		"wave": a.wave, "end_gold": a.gold, "towers": towers, "supports": support_count,
		"sec": ticks * DT, "max_wave_sec": max_active_ticks * DT
	}

func _test_fusion_matrix() -> void:
	var pressured := 0
	var reinvest_wins := 0
	for mid in GameData.MYTHIC_TOWERS:
		for i in range(3):
			var sim_seed := BASE_SEED + 1300 + i * 19
			var idle := _run_fusion(mid, sim_seed, false)
			if mid != "lunar_temple":
				_check(idle.fuse > 0, "%s seed=%d did not fuse" % [mid, sim_seed])
				continue
			var played := _run_fusion(mid, sim_seed, true)
			var label := "Lunar seed=%d" % sim_seed
			_check(idle.fuse > 0 and idle.fuse == played.fuse, label + " missing or unpaired fusion")
			if idle.fuse == 0 or played.fuse != idle.fuse:
				continue
			_check(idle.end in ["overflow", "boss_timeout"], label + " did not lose after stopping")
			_check(idle.cleared >= idle.fuse + 3 and (idle.pressure == 0 or idle.pressure > idle.fuse + 3), label + " lacks 3 safe waves")
			if idle.pressure > 0 and idle.pressure <= 25:
				pressured += 1
			if played.end == "victory":
				reinvest_wins += 1
	_check(pressured >= 2, "Lunar stop: %d/3 pressured by W25 (expected >=2/3)" % pressured)
	_check(reinvest_wins >= 2, "Lunar reinvest: %d/3 wins (expected >=2/3)" % reinvest_wins)

func _b_seeds(offset: int) -> Array[int]:
	var seeds: Array[int] = []
	if not holdout_only:
		for i in range(3):
			seeds.append(BASE_SEED + offset + i * 19)
	if holdout_only or full_mode:
		seeds.append_array(B_HOLDOUT_SEEDS)
	return seeds

func _b_result(r: Dictionary, sim_seed: int, meta: String, policy: String) -> Dictionary:
	# An optional bounty can extend the wave by itself. Report its overtime
	# separately from pressure caused by the main boss.
	var pressure := 0
	for event_wave in [r.overlap_w, r.main_overtime_w, r.holy_w]:
		if event_wave > 0 and (pressure == 0 or event_wave < pressure):
			pressure = event_wave
	var reason: String = r.get("end", r.get("end_reason", ""))
	return {
		"seed": sim_seed, "cohort": "holdout" if sim_seed in B_HOLDOUT_SEEDS else "baseline",
		"chapter": a.chapter_tier + 1, "meta": meta, "policy": policy,
		"end": reason, "reached": r.wave, "cleared": r.cleared,
		"pressure": pressure, "overlap": r.overlap_w, "grace": r.holy_w,
		"main_overtime": r.main_overtime_w, "any_overtime": r.overtime_w,
		"seconds": snappedf(r.sec, DT), "max_wave_seconds": snappedf(r.max_wave_sec, DT),
		"end_gold": r.end_gold
	}

func _emit_b(row: Dictionary, errors_before: int) -> void:
	row.valid = errors_before == failures + _soft_failures
	row.won = row.valid and row.end == "victory"
	print("BALANCE_B " + JSON.stringify(row))
	_b_rows += 1

func _run_fusion_b() -> void:
	_check(GameData.MYTHIC_TOWERS.size() >= 6, "Expected all six mythic recipes")
	var seeds := _b_seeds(1300)
	for mid in GameData.MYTHIC_TOWERS:
		var early_pressure := 0
		var reinvest_wins := 0
		for sim_seed in seeds:
			var errors_before := failures + _soft_failures
			var idle := _run_fusion(mid, sim_seed, false)
			var played := _run_fusion(mid, sim_seed, true)
			var paired: bool = idle.fuse > 0 and idle.fuse == played.fuse and idle.formation == played.formation
			_check(paired, "%s seed=%d missing or mismatched fusion" % [mid, sim_seed])
			for r in [idle, played]:
				var row := _b_result(r, sim_seed, "ZERO", "stop" if is_same(r, idle) else "reinvest")
				var safe_end := mini(r.cleared, row.pressure - 1) if row.pressure > 0 else int(r.cleared)
				row.merge({
					"matrix": "fusion", "mythic": mid, "fuse": r.fuse, "paired": paired,
					"formation": r.formation, "prior_grace": r.prior_grace,
					"safe_waves": maxi(0, safe_end - r.fuse) if r.fuse > 0 else null,
					"supports": r.supports, "towers": r.towers
				})
				if row.policy == "stop":
					_check(row.fuse > 0 and row.safe_waves >= 3 and row.end in ["overflow", "boss_timeout"], "%s seed=%d stop must lose after at least three safe waves" % [mid, sim_seed])
					if row.pressure > 0 and row.pressure <= 25:
						early_pressure += 1
				elif row.end == "victory" and row.cleared == GameData.CAMPAIGN_WAVES:
					reinvest_wins += 1
				_emit_b(row, errors_before)
		_check(early_pressure * 2 > seeds.size(), "%s stop: %d/%d pressured by W25 (expected majority)" % [mid, early_pressure, seeds.size()])
		_check(reinvest_wins * 3 >= seeds.size() * 2, "%s reinvest: %d/%d clears (expected >=2/3)" % [mid, reinvest_wins, seeds.size()])

func _run_w16_spawncamp_check() -> Dictionary:
	# Isolated Ch1 W16 anti-spawn-camp test: 1x VIP Lv5 Multishot + 1x Lv4 Glacial Nova + 2 relics + 4 bonds, no hero/skills
	_setup_meta("ZERO", "blademaster")
	seed(BASE_SEED + 77)
	_battle_done = false
	_battle_kind = ""
	a.call("set_battle_seed", BASE_SEED + 77)
	a.start_battle(0, false, false)
	a.auto_combat = false
	a.auto_wave = false
	a.game_speed = 1.0
	a.gold = 99999
	a.hero["lv"] = 6
	a.hero["pos"] = Vector2(1150.0, 640.0)
	a.hero["target_pos"] = Vector2(1150.0, 640.0)
	a.hero["manual_hold_timer"] = 999.0

	var portal: Vector2 = a.loops[0][0]
	var idxs: Array[int] = []
	for i in range(a.pads.size()):
		idxs.append(i)
	idxs.sort_custom(func(i1: int, i2: int) -> bool:
		return (a.pads[i1]["pos"] as Vector2).distance_to(portal) < (a.pads[i2]["pos"] as Vector2).distance_to(portal)
	)
	var vip_pi: int = idxs[0]
	var nb_pi: int = idxs[1]
	a.build_tower(vip_pi, "archer")
	for _u in range(4):
		a.upgrade_tower(vip_pi, false, false)
		if int(a.pads[vip_pi]["level"]) == 4:
			a.choose_branch(vip_pi, "multishot")
	a.build_tower(nb_pi, "frost")
	for _u in range(3):
		a.upgrade_tower(nb_pi, false, false)
		if int(a.pads[nb_pi]["level"]) == 4:
			a.choose_branch(nb_pi, "blizzard_spire")

	# Activate 4 bonds via distant Lv1 towers (matches W16 player board)
	var far_idxs: Array[int] = idxs.duplicate()
	far_idxs.reverse()
	var b_tids := ["aura", "lightning", "poison", "cannon"]
	for bi in range(4):
		a.build_tower(far_idxs[bi], b_tids[bi])
	# 2 relics earned at W10 & W15 (new staggered schedule)
	a.relics_owned["haste_drums"] = 1
	a.relics_owned["frost_heart"] = 1

	var loop_len: float = float(a.loop_lengths[0])
	a.wave = 15
	a.launch_next_wave(false) # launches W16

	var peak_alive := 0
	var max_dist := 0.0
	var escaped_25 := 0
	var seen_25: Dictionary = {}
	var w_sec := 0.0
	while not _battle_done and a.in_wave and int(a.wave) == 16 and w_sec < 120.0:
		a.hero["manual_hold_timer"] = 999.0
		a._invalidate_frame_enemy_caches()
		a._update_timers(DT)
		a._update_spawner(DT)
		a._update_enemies(DT)
		a._update_towers(DT)
		a._update_projectiles(DT)
		a._update_loot_and_fx(DT)
		a._check_wave_or_overflow(DT)
		a.particles.clear()
		a.floating_texts.clear()
		w_sec += DT
		if a.enemies.size() > peak_alive:
			peak_alive = a.enemies.size()
		for en in a.enemies:
			var d: float = float(en.get("dist", 0.0))
			if d > max_dist:
				max_dist = d
			if d / maxf(1.0, loop_len) >= 0.25 and not seen_25.has(int(en["uid"])):
				seen_25[int(en["uid"])] = true
				escaped_25 += 1

	var max_loop_pct: float = (max_dist / maxf(1.0, loop_len)) * 100.0
	print("COMBAT | CAMP W16 1xLv5+1xLv4     | peak=%2d/%2d | maxLoop=%5.1f%% | past25%%=%2d | t=%4.1fs" % [
		peak_alive, a.get_monster_cap(), max_loop_pct, escaped_25, w_sec
	])
	return {
		"peak": peak_alive,
		"max_loop_pct": max_loop_pct,
		"past25": escaped_25,
		"sec": w_sec
	}

func _run_batch(label: String, cfg_base: Dictionary, n_seeds: int, seed_offset: int) -> Dictionary:
	var wins := 0
	var deadlocks := 0
	var sum_w := 0.0
	var sum_sec := 0.0
	var sum_rem_r := 0.0
	var sum_hs := 0.0
	var sum_cc := 0.0
	var max_top_sh := 0.0
	var top_k := "-"
	var min_w := 999
	var max_w := 0
	var sum_end_g := 0.0
	var sum_sp_g := 0.0
	var sum_w16_cum := 0.0
	var sum_w16_peak := 0.0
	var sum_w16_loop := 0.0
	var w16_cnt := 0
	var sum_mid_loop := 0.0
	var sum_mid_sec := 0.0
	var mid_cnt := 0

	for si in range(n_seeds):
		var cfg: Dictionary = cfg_base.duplicate(true)
		cfg["seed"] = BASE_SEED + seed_offset + si * 19
		var r: Dictionary = _run_one_battle(cfg)
		if bool(cfg.get("audit", false)):
			print("AUDIT | %s seed=%d | %s@%d cleared=%d overtime=%d overlap=%d grace=%d maxWave=%.1fs gold=%d mythics=%d extraOD=%d soulHammers=%d | type=%s %.2f%% (incl. retired %.2f%%) pad=%s %.2f%% retired=%.2f%% cryo=[%s]" % [
				label, cfg.seed, r.end_reason, r.wave, r.cleared, r.overtime_w, r.overlap_w, r.holy_w,
				r.max_wave_sec, r.end_gold, r.mythics, r.manual_overdrive, r.soul_hammers,
				r.top_key, 100.0 * r.top_share, 100.0 * r.top_type_full_share,
				r.top_pad_id, 100.0 * r.top_pad_share, 100.0 * r.retired_share, r.cryo_detail
			])
			_check(r.end_reason not in ["timeout", "wave_deadlock", "blocked_modal"], "%s seed=%d did not finish: %s" % [label, cfg.seed, r.end_reason])
		elif r.kind in ["timeout", "wave_deadlock", "blocked_modal"]:
			_check(false, "%s seed=%d did not finish: %s" % [label, cfg.seed, r.kind])
		if bool(r["victory"]):
			wins += 1
		if bool(r["deadlock"]):
			deadlocks += 1
		var wv: int = int(r["wave"])
		sum_w += float(wv)
		min_w = mini(min_w, wv)
		max_w = maxi(max_w, wv)
		sum_sec += float(r["sec"])
		sum_rem_r += float(r["gold_rem_ratio"])
		sum_hs += float(r["hero_skill_pct"])
		sum_cc += float(r["boss_cc_ratio"])
		sum_end_g += float(r["end_gold"])
		sum_sp_g += float(r["spent_gold"])
		if float(r["top_share"]) > max_top_sh:
			max_top_sh = float(r["top_share"])
			top_k = str(r["top_key"])
		var ms: Dictionary = r.get("mid_stats", {})
		if ms.has(16):
			w16_cnt += 1
			sum_w16_cum += float(ms[16]["cum_gold"])
			sum_w16_peak += float(ms[16]["peak"])
			sum_w16_loop += float(ms[16]["loop_pct"])
		for mw in [10, 16, 20]:
			if ms.has(mw):
				mid_cnt += 1
				sum_mid_loop += float(ms[mw]["loop_pct"])
				sum_mid_sec += float(ms[mw]["clear_sec"])

	var n: float = float(maxi(1, n_seeds))
	var out := {
		"win_rate": float(wins) / n,
		"avg_wave": sum_w / n,
		"min_wave": min_w,
		"max_wave": max_w,
		"avg_sec": sum_sec / n,
		"avg_gold_rem_ratio": sum_rem_r / n,
		"avg_hero_skill_pct": sum_hs / n,
		"avg_boss_cc_ratio": sum_cc / n,
		"max_top_share": max_top_sh,
		"top_key": top_k,
		"deadlocks": deadlocks,
		"w16_cum_gold": sum_w16_cum / float(maxi(1, w16_cnt)),
		"w16_peak": sum_w16_peak / float(maxi(1, w16_cnt)),
		"w16_loop_pct": sum_w16_loop / float(maxi(1, w16_cnt)),
		"mid_avg_loop_pct": sum_mid_loop / float(maxi(1, mid_cnt)),
		"mid_avg_clear_sec": sum_mid_sec / float(maxi(1, mid_cnt))
	}
	print("COMBAT | %-24s | Win=%3.0f%%(%d/%d) | W=%.1f[%d..%d] | t=%4.0fs | RemG=%4.1f%%(%d/%d) | H+S=%4.1f%% | BossCC=%4.1f%% | Top=%s(%.0f%%) | DL=%d" % [
		label, out["win_rate"] * 100.0, wins, n_seeds, out["avg_wave"], min_w, max_w,
		out["avg_sec"], out["avg_gold_rem_ratio"] * 100.0, int(sum_end_g / n), int(sum_sp_g / n),
		out["avg_hero_skill_pct"] * 100.0, out["avg_boss_cc_ratio"] * 100.0,
		top_k, max_top_sh * 100.0, deadlocks
	])
	return out

func _run_campaign_audit() -> void:
	# Same chapter/seed pairs for all policies to reduce spawn-seed bias.
	var cfg := {"audit": true, "auto_only": true, "tier": 0, "meta": "ZERO"}
	for strategy in ["balanced_smart", "archer_aura", "cannon_frost", "poison_aura", "storm_archer"]:
		cfg["strategy"] = strategy
		_run_batch("C1 ZERO " + strategy, cfg, 4, 1600)
	cfg["strategy"] = "balanced_smart"
	cfg["skip_fusion"] = "*"
	_run_batch("C1 ZERO mixed no fusion", cfg, 4, 1600)
	cfg.erase("skip_fusion")

	for entry in [[1, "ZERO"], [1, "MID"], [2, "MID"], [2, "MAX"]]:
		cfg["tier"] = entry[0]
		cfg["meta"] = entry[1]
		_run_batch("C%d %s mixed auto" % [entry[0] + 1, entry[1]], cfg, 4, 1600)

func _run_endless_audit() -> void:
	var cfg := {"audit": true, "tier": 2, "meta": "MAX", "direct_endless": true, "max_wave": 85}
	_run_batch("C3 MAX endless normal", cfg, 4, 1200)
	cfg["skip_fusion"] = "cryo_fortress"
	_run_batch("C3 MAX endless no cryo", cfg, 4, 1200)

func _run_overdrive_audit() -> void:
	for entry in [[1, "ZERO", 200], [2, "MID", 500]]:
		var cfg := {"audit": true, "tier": entry[0], "meta": entry[1]}
		var label := "C%d %s" % [entry[0] + 1, entry[1]]
		for auto_only in [true, false]:
			cfg["auto_only"] = auto_only
			var policy := "auto" if auto_only else "extraOD"
			_run_batch("%s %s standard seeds" % [label, policy], cfg, 3, entry[2])
			_run_batch("%s %s audit seeds" % [label, policy], cfg, 4, 1600)

func _report_optional(label: String, r: Dictionary) -> void:
	_check(_optional.invalid_summons == 0, label + " invalid charge, deposit or blocked summon")
	if _optional.policy == "blocked":
		_check(_optional.blocked_attempts >= 2 and _optional.optional_bosses_inactive(), label + " incomplete summon rejection probe")
		print("OPTIONAL BLOCKED | %s | attempts=%d invalid=%d" % [label, _optional.blocked_attempts, _optional.invalid_summons])
	var reason: String = r.get("end", r.get("end_reason", ""))
	var cleared_cap: bool = a.endless_mode and reason == "reached_cap" and r.cleared >= 85
	_check(cleared_cap or reason in ["victory", "overflow", "boss_timeout", "overtime_limit"], label + " incomplete: " + reason)
	var escaped := 0
	for en in _optional.bounties:
		if en.hp > 0.0 and en.escape_timer <= 0.0 and not a._enemy_by_uid.has(en.uid):
			escaped += 1
	var details := PackedStringArray()
	for key in _optional.ledger:
		var row: Dictionary = _optional.ledger[key]
		var pending := 0
		for en in a.enemies:
			if (en.bounty_boss if key == "bounty" else en.xp_boss):
				pending += 1
		var lost := escaped if key == "bounty" else 0
		var limit := _optional.occasional_limit()
		if limit > 0:
			_check(row.count == limit, "%s %s summoned %d/%d" % [label, key, row.count, limit])
		else:
			var expected: bool = _optional.policy in [key, "both", "staggered"]
			_check((row.count > 0) == expected, "%s %s policy not exercised" % [label, key])
		_check(row.count == row.kills + lost + pending, "%s %s unresolved accounting" % [label, key])
		row.escaped = lost
		row.pending = pending
		row.net = row.paid + row.picked - row.cost
		row.hammers_pending = _optional.pending_drops.filter(func(d: Dictionary) -> bool:
			return d.item.kind == "hammer" and is_same(d.row, row)
		).size()
		_check(row.hammers + row.hammers_pending == row.hammers_awarded, "%s %s hammer accounting" % [label, key])
		if row.count == 0:
			continue
		_check(row.souls >= row.kills and row.paid >= row.kills, "%s %s missing kill reward" % [label, key])
		if key == "bounty":
			_check(row.hammers_awarded == mini(1, int(row.kills)), label + " bounty should award exactly one first-kill hammer")
		else:
			if row.kills > row.at_cap:
				_check(row.xp_fed > 0.0, label + " no XP before cap")
			_check(row.hammers_awarded == 0, label + " XP summon paid a hammer")
			_check(is_zero_approx(row.timer_added), label + " XP summon extended the wave timer")
		details.append("%s first=%d firstKill=%d n=%d kills=%d escaped=%d pending=%d cost=%d paid=%d loot=%d net=%d hammers=%d souls=%d xpFed=%.1f atCap=%d timerAdded=%.1fs" % [
			key, row.first, row.first_kill, row.count, row.kills, lost, pending, row.cost, row.paid, row.picked,
			row.net, row.hammers, row.souls, row.xp_fed, row.at_cap, row.timer_added
		])
	print("OPTIONAL | %s | %s@%d cleared=%d overtime=%d overlap=%d grace=%d t=%.1fs maxWave=%.1fs gold=%d heroLv=%d capWave=%d xpStacks=%d uncollected=%d | %s" % [
		label, reason, a.wave, r.cleared, r.overtime_w, r.overlap_w, r.holy_w, r.sec, r.max_wave_sec, a.gold,
		a.hero.lv, _optional.first_cap_wave, a.relics_owned.get("xp_overdrive", 0),
		_optional.pending_drops.size(), " | ".join(details)
	])

func _run_optional_audit(mode: String) -> void:
	# Reuse the exact campaign/fusion baselines. Summons consume battle RNG;
	# shared seeds guarantee the same opening, not identical later drops.
	var scenarios := [["C1 mixed", 0, "ZERO", 1600], ["C1 Lunar stop", 0, "ZERO", 1300]]
	var endless := mode == "audit-optional-endless"
	var audit_b := mode in ["audit-optional-b", "optional-b-smoke"]
	var policies := ["none", "bounty", "xp", "both", "staggered"]
	var seed_count := 3
	if audit_b:
		scenarios = [["C1 mixed", 0, "ZERO", 1600], ["C2 mixed", 1, "ZERO", 1600],
			["C2 mixed", 1, "MID", 1600], ["C3 mixed", 2, "MID", 1600], ["C3 mixed", 2, "MAX", 1600]]
		policies.append_array(["once", "twice"])
		if mode == "optional-b-smoke":
			scenarios.resize(1)
			policies = ["twice"]
	elif endless:
		scenarios = [["C3 endless", 2, "MAX", 1200]]
		seed_count = 4 if full_mode else 2
		policies = ["blocked"]
	elif mode == "optional-smoke":
		scenarios.resize(1)
		seed_count = 1
	elif full_mode:
		scenarios.append_array([["C2 mixed", 1, "ZERO", 1600], ["C3 mixed", 2, "MID", 1600]])
	for entry in scenarios:
		var seeds: Array[int] = []
		var no_summon_clears := 0
		if audit_b:
			seeds = _b_seeds(entry[3])
			if mode == "optional-b-smoke":
				seeds.resize(1)
		else:
			for i in range(seed_count):
				seeds.append(BASE_SEED + entry[3] + i * 19)
		for sim_seed in seeds:
			var baseline_fuse := 0
			for policy in policies:
				var errors_before := failures + _soft_failures
				_optional.begin(policy)
				var label := "%s %s seed=%d policy=%s" % [entry[0], entry[2], sim_seed, policy]
				var r: Dictionary
				if entry[0] == "C1 Lunar stop":
					r = _run_fusion("lunar_temple", sim_seed, false)
					if policy == "none":
						baseline_fuse = r.fuse
					_check(r.fuse > 0 and r.fuse == baseline_fuse, label + " missing or unpaired fusion")
				else:
					r = _run_one_battle({
						"tier": entry[1], "meta": entry[2], "seed": sim_seed, "auto_only": true,
						"direct_endless": endless, "max_wave": 85 if endless else GameData.CAMPAIGN_WAVES
					})
					_check(r.manual_overdrive == 0, label + " unexpected manual overdrive")
				_report_optional(label, r)
				if audit_b:
					var row := _b_result(r, sim_seed, entry[2], policy)
					if policy == "none" and row.end == "victory" and row.cleared == GameData.CAMPAIGN_WAVES:
						no_summon_clears += 1
					row.merge({
						"matrix": "optional", "hero_level": a.hero.lv, "cap_wave": _optional.first_cap_wave,
						"xp_stacks": a.relics_owned.get("xp_overdrive", 0), "soul_hammers": r.soul_hammers,
						"bounty": _optional.ledger.bounty, "xp": _optional.ledger.xp
					})
					_emit_b(row, errors_before)
		if audit_b and "none" in policies and not (entry[1] == 1 and entry[2] == "ZERO"):
			_check(no_summon_clears * 3 >= seeds.size() * 2, "%s %s without optional bosses: %d/%d clears (expected >=2/3)" % [entry[0], entry[2], no_summon_clears, seeds.size()])

func _ready() -> void:
	AudioManager.set_sfx_enabled(false)
	AudioManager.set_bgm_enabled(false)

	var mythic_only := false
	var audit_mode := ""
	for arg in OS.get_cmdline_user_args():
		var s := str(arg)
		if s == "--full":
			full_mode = true
		elif s == "--holdout":
			holdout_only = true
		elif s == "--mythic-only":
			mythic_only = true
		elif s in ["--audit-campaign", "--audit-endless", "--audit-overdrive", "--audit-optional",
				"--audit-optional-endless", "--optional-smoke", "--audit-fusion-b", "--audit-optional-b", "--optional-b-smoke"]:
			audit_mode = s.trim_prefix("--")
		elif s == "--report-only":
			report_only = true

	if audit_mode in ["audit-optional", "audit-optional-endless", "optional-smoke", "audit-optional-b", "optional-b-smoke"]:
		_optional = OptionalBossProbe.new()
		a = _optional
	else:
		a = Arena.new()
	add_child(a)
	a.size = Vector2(1280, 720)
	a.set_process(false)
	a.battle_ended.connect(_on_battle_ended)
	a.relic_choice_requested.connect(_on_relic_choice)
	await get_tree().process_frame

	var t0 := Time.get_ticks_msec()
	if audit_mode == "audit-campaign":
		_run_campaign_audit()
	elif audit_mode == "audit-endless":
		_run_endless_audit()
	elif audit_mode == "audit-overdrive":
		_run_overdrive_audit()
	elif audit_mode == "audit-fusion-b":
		_run_fusion_b()
		_check(_b_rows == GameData.MYTHIC_TOWERS.size() * 2 * _b_seeds(1300).size(), "Incomplete B fusion matrix")
	elif _optional != null:
		_run_optional_audit(audit_mode)
		if audit_mode in ["audit-optional-b", "optional-b-smoke"]:
			var expected := 1 if audit_mode == "optional-b-smoke" else 5 * 7 * _b_seeds(1600).size()
			_check(_b_rows == expected, "Incomplete B optional matrix")
	else:
		if not mythic_only:
			_run_standard_checks()
		_test_fusion_matrix()
	var elapsed_s: float = float(Time.get_ticks_msec() - t0) / 1000.0
	var mode := audit_mode if audit_mode != "" else ("mythic" if mythic_only else ("full" if full_mode else "standard"))
	if report_only:
		print("combat_sim [REPORT-ONLY]: %d soft failures" % _soft_failures)
	print("combat_sim: mode=%s elapsed=%.1fs; %d checks; %d failures" % [mode, elapsed_s, checks, failures])
	get_tree().quit(0 if failures == 0 else 1)

func _run_standard_checks() -> void:
	var core_seeds: int = 5 if full_mode else 3
	var side_seeds: int = 3 if full_mode else 2

	# 1) Campaign Progression & Meta Gradient
	var ch1_z := _run_batch("Ch1 ZERO balanced", {"tier": 0, "meta": "ZERO", "strategy": "balanced_smart"}, core_seeds, 100)
	var ch1_m := _run_batch("Ch1 MID  balanced", {"tier": 0, "meta": "MID", "strategy": "balanced_smart"}, side_seeds, 150)
	var ch2_z := _run_batch("Ch2 ZERO balanced", {"tier": 1, "meta": "ZERO", "strategy": "balanced_smart"}, core_seeds, 200)
	var ch3_z := _run_batch("Ch3 ZERO balanced", {"tier": 2, "meta": "ZERO", "strategy": "balanced_smart"}, core_seeds, 300)
	var ch2_m := _run_batch("Ch2 MID  balanced", {"tier": 1, "meta": "MID", "strategy": "balanced_smart"}, core_seeds, 400)
	var ch3_m := _run_batch("Ch3 MID  balanced", {"tier": 2, "meta": "MID", "strategy": "balanced_smart"}, core_seeds, 500)
	var ch3_x := _run_batch("Ch3 MAX  balanced", {"tier": 2, "meta": "MAX", "strategy": "balanced_smart"}, core_seeds, 600)

	# 1B) Midgame W8-W24 Pressure & Anti-Spawn-Camp Gate (Stage 3B)
	print("COMBAT | MIDGAME Ch1 ZERO         | W16: cumG=%.0f peak=%.1f loop=%.1f%% | W10/16/20 avgLoop=%.1f%% avgClear=%.1fs" % [
		float(ch1_z["w16_cum_gold"]), float(ch1_z["w16_peak"]), float(ch1_z["w16_loop_pct"]),
		float(ch1_z["mid_avg_loop_pct"]), float(ch1_z["mid_avg_clear_sec"])
	])
	print("COMBAT | MIDGAME Ch1 MID          | W16: cumG=%.0f peak=%.1f loop=%.1f%% | W10/16/20 avgLoop=%.1f%% avgClear=%.1fs" % [
		float(ch1_m["w16_cum_gold"]), float(ch1_m["w16_peak"]), float(ch1_m["w16_loop_pct"]),
		float(ch1_m["mid_avg_loop_pct"]), float(ch1_m["mid_avg_clear_sec"])
	])
	var w16_camp := _run_w16_spawncamp_check()
	_check(float(ch1_z["w16_cum_gold"]) >= 2600.0 and float(ch1_z["w16_cum_gold"]) <= 4600.0, "Ch1 ZERO W16 economy out of band [2600..4600]: %.0fG" % float(ch1_z["w16_cum_gold"]))
	_check(float(ch1_z["w16_peak"]) >= 8.0 and float(ch1_z["w16_loop_pct"]) >= 28.0, "Ch1 ZERO W16 lacks battlefield pressure: peak=%.1f (<8) or loop=%.1f%% (<28%%)" % [float(ch1_z["w16_peak"]), float(ch1_z["w16_loop_pct"])])
	_check(float(ch1_z["mid_avg_loop_pct"]) >= 25.0 and float(ch1_z["mid_avg_clear_sec"]) >= 17.5, "Ch1 ZERO midgame (W10/16/20) faceroll dip: avgLoop=%.1f%% avgClear=%.1fs" % [float(ch1_z["mid_avg_loop_pct"]), float(ch1_z["mid_avg_clear_sec"])])
	_check(float(ch1_m["w16_loop_pct"]) >= 14.0, "Ch1 MID W16 portal instakill: loop=%.1f%% (<14%%)" % float(ch1_m["w16_loop_pct"]))
	_check((float(w16_camp["max_loop_pct"]) >= 35.0 and int(w16_camp["past25"]) >= 3) or float(w16_camp["sec"]) >= 22.0, "W16 1xLv5+1xLv4 spawn-camp cheese detected: loop=%.1f%% past25=%d t=%.1fs" % [float(w16_camp["max_loop_pct"]), int(w16_camp["past25"]), float(w16_camp["sec"])])

	_check(ch1_z["deadlocks"] == 0 and ch2_z["deadlocks"] == 0 and ch3_z["deadlocks"] == 0 and ch2_m["deadlocks"] == 0 and ch3_m["deadlocks"] == 0 and ch3_x["deadlocks"] == 0, "Wave deadlock (>240s) occurred in campaign baseline")
	_check(float(ch1_z["win_rate"]) >= 0.65, "Ch1 ZERO win rate too low: %.0f%% (expected >=65%%)" % [float(ch1_z["win_rate"]) * 100.0])
	_check(float(ch2_z["avg_wave"]) >= 22.0 and (float(ch2_z["win_rate"]) <= 0.70 or float(ch2_z["avg_sec"]) >= 1100.0), "Ch2 ZERO too trivial (must feel pressured without meta): win=%.0f%% avgW=%.1f t=%.0fs" % [float(ch2_z["win_rate"]) * 100.0, float(ch2_z["avg_wave"]), float(ch2_z["avg_sec"])])
	_check(float(ch3_z["win_rate"]) <= 0.35, "Ch3 ZERO must not free-clear Ch3 without meta: win=%.0f%% avgW=%.1f" % [float(ch3_z["win_rate"]) * 100.0, float(ch3_z["avg_wave"])])
	_check(float(ch2_m["win_rate"]) >= 0.65, "Ch2 MID win rate too low: %.0f%%" % [float(ch2_m["win_rate"]) * 100.0])
	_check(float(ch3_m["avg_wave"]) >= 32.0 and (float(ch3_m["win_rate"]) >= 0.33 or float(ch3_m["avg_wave"]) >= 35.0), "Ch3 MID progression out of band: win=%.0f%% avgW=%.1f" % [float(ch3_m["win_rate"]) * 100.0, float(ch3_m["avg_wave"])])
	_check(float(ch3_x["win_rate"]) >= 0.99, "Ch3 MAX should clear Ch3 W40 reliably: %.0f%%" % [float(ch3_x["win_rate"]) * 100.0])

	# Economy overflow & pacing checks on winning campaign runs
	for tag_res in [["Ch1 ZERO", ch1_z], ["Ch2 MID", ch2_m], ["Ch3 MAX", ch3_x]]:
		var nm: String = tag_res[0]
		var res: Dictionary = tag_res[1]
		if float(res["win_rate"]) >= 0.65:
			_check(float(res["avg_gold_rem_ratio"]) <= 0.25, "%s campaign gold overflow: %.1f%% unspent (limit 25%%)" % [nm, float(res["avg_gold_rem_ratio"]) * 100.0])
			_check(float(res["avg_sec"]) <= 1750.0, "%s campaign duration too long: %.0fs (limit 1750s = ~9.7m at 3x)" % [nm, float(res["avg_sec"])])
			_check(float(res["avg_boss_cc_ratio"]) <= 0.40, "%s Boss hard-CC uptime too high: %.1f%% (limit 40%%)" % [nm, float(res["avg_boss_cc_ratio"]) * 100.0])

	# 2) Anti-Stomp Guardrails (dual-tier: ZERO skill floor + MAX anti-cheese)
	var e_afk  := _run_batch("EDGE Ch1 ZERO afk", {"tier": 0, "meta": "ZERO", "strategy": "afk_none"}, 1, 700)
	var e_z1   := _run_batch("EDGE Ch1 ZERO 1-tower", {"tier": 0, "meta": "ZERO", "strategy": "one_tower_only"}, 1, 705)
	var e_zlv1 := _run_batch("EDGE Ch1 ZERO spam-lv1", {"tier": 0, "meta": "ZERO", "strategy": "spam_lv1"}, 1, 708)
	var e_one  := _run_batch("EDGE Ch1 MAX 1-tower", {"tier": 0, "meta": "MAX", "strategy": "one_tower_only"}, 1, 710)
	var e_lv1  := _run_batch("EDGE Ch1 MAX spam-lv1", {"tier": 0, "meta": "MAX", "strategy": "spam_lv1"}, 1, 720)
	_check(float(e_afk["win_rate"]) == 0.0 and float(e_afk["avg_wave"]) <= 6.0, "AFK must fail by W6 (got W%.1f)" % float(e_afk["avg_wave"]))
	_check(float(e_z1["win_rate"]) == 0.0 and float(e_z1["avg_wave"]) <= 22.0, "ZERO 1-tower exceeded floor: reached W%.1f (limit <=22)" % float(e_z1["avg_wave"]))
	_check(float(e_zlv1["win_rate"]) == 0.0 and float(e_zlv1["avg_wave"]) <= 25.0, "ZERO spam-Lv1 exceeded floor: reached W%.1f (limit <=25)" % float(e_zlv1["avg_wave"]))
	_check(float(e_one["win_rate"]) == 0.0 and float(e_one["avg_wave"]) <= 35.0, "MAX 1-tower stomp detected: reached W%.1f (must fail <=35)" % float(e_one["avg_wave"]))
	_check(float(e_lv1["win_rate"]) == 0.0 and float(e_lv1["avg_wave"]) <= 38.0, "MAX spam-Lv1 stomp detected: reached W%.1f (must fail before W39-40)" % float(e_lv1["avg_wave"]))

	# 3) Archetype Diversity, Counter Checks & Hero Presence
	var a_arc := _run_batch("ARCH Ch1 ZERO archer_au", {"tier": 0, "meta": "ZERO", "strategy": "archer_aura"}, side_seeds, 800)
	var a_can := _run_batch("ARCH Ch1 ZERO cannon_fr", {"tier": 0, "meta": "ZERO", "strategy": "cannon_frost"}, side_seeds, 820)
	var a_poi := _run_batch("ARCH Ch1 ZERO poison_au", {"tier": 0, "meta": "ZERO", "strategy": "poison_aura"}, side_seeds, 840)
	var a_gnd := _run_batch("CNTR Ch1 ZERO ground_cn", {"tier": 0, "meta": "ZERO", "strategy": "pure_cannon_ground"}, 1, 860)
	var a_pa  := _run_batch("PURE Ch1 ZERO archer", {"tier": 0, "meta": "ZERO", "strategy": "pure_archer"}, 1, 870)
	var a_pf  := _run_batch("PURE Ch1 ZERO frost", {"tier": 0, "meta": "ZERO", "strategy": "pure_frost"}, 1, 880)

	var arch_avg_w: float = (float(a_arc["avg_wave"]) + float(a_can["avg_wave"]) + float(a_poi["avg_wave"])) / 3.0
	_check(float(a_arc["avg_wave"]) >= 26.0 and float(a_can["avg_wave"]) >= 30.0 and float(a_poi["avg_wave"]) >= 32.0 and arch_avg_w >= 32.0, "Hybrid archetypes underperforming on Ch1 ZERO (arc=%.1f can=%.1f poi=%.1f)" % [float(a_arc["avg_wave"]), float(a_can["avg_wave"]), float(a_poi["avg_wave"])])
	_check(float(a_gnd["win_rate"]) == 0.0 and float(a_gnd["avg_wave"]) <= 28.0, "Ground-only cannon should be blocked by air waves (got W%.1f)" % float(a_gnd["avg_wave"]))
	_check(float(a_pa["win_rate"]) == 0.0 and float(a_pf["win_rate"]) == 0.0 and float(a_pf["avg_wave"]) >= 15.0, "Pure single-tower without mythic should not clear Ch1 ZERO (archer=%.0f%% frost=W%.1f)" % [float(a_pa["win_rate"]) * 100.0, float(a_pf["avg_wave"])])

	var h_bm := _run_batch("HERO Ch1 ZERO blademast", {"tier": 0, "meta": "ZERO", "strategy": "balanced_smart", "hero": "blademaster"}, side_seeds, 900)
	var h_am := _run_batch("HERO Ch1 ZERO archmage", {"tier": 0, "meta": "ZERO", "strategy": "balanced_smart", "hero": "archmage"}, side_seeds, 920)
	var h_sh := _run_batch("HERO Ch1 ZERO shadow_h", {"tier": 0, "meta": "ZERO", "strategy": "balanced_smart", "hero": "shadow_hunter"}, side_seeds, 940)
	var avg_hs: float = (float(h_bm["avg_hero_skill_pct"]) + float(h_am["avg_hero_skill_pct"]) + float(h_sh["avg_hero_skill_pct"])) / 3.0
	_check(avg_hs >= 0.06, "Hero + Active Skill damage share too low: %.1f%% (expected >=6%%)" % [avg_hs * 100.0])

	# 4) Ascension 10 + 3 Mutators & Endless Abyss Ceiling
	var asc10 := _run_batch("HIGH Ch3 MAX Asc10+3Mut", {"tier": 2, "meta": "MAX", "strategy": "balanced_smart", "asc": 10, "mutators": ["greed_rush", "ironclad", "frenzy_loop"]}, side_seeds, 1000)
	var end_m := _run_batch("ENDL Ch2 MID W41+", {"tier": 1, "meta": "MID", "strategy": "balanced_smart", "direct_endless": true, "max_wave": 85}, side_seeds, 1100)
	var end_x := _run_batch("ENDL Ch3 MAX W41+", {"tier": 2, "meta": "MAX", "strategy": "balanced_smart", "direct_endless": true, "max_wave": 85}, side_seeds, 1200)

	_check(asc10["deadlocks"] == 0 and end_m["deadlocks"] == 0 and end_x["deadlocks"] == 0, "Wave deadlock (>240s) in high-difficulty or endless")
	_check(float(asc10["avg_wave"]) >= 30.0, "Ch3 MAX Asc10+3Mut too punishing: avgW=%.1f" % float(asc10["avg_wave"]))
	_check(float(end_m["avg_wave"]) >= 46.0 and float(end_m["avg_wave"]) <= 72.0, "Ch2 MID Endless out of ceiling band [46..72]: avgW=%.1f" % float(end_m["avg_wave"]))
	_check(float(end_x["avg_wave"]) >= 54.0 and float(end_x["avg_wave"]) <= 82.0, "Ch3 MAX Endless out of ceiling band [54..82]: avgW=%.1f" % float(end_x["avg_wave"]))
	_check(float(end_x["max_top_share"]) <= 0.55, "Endless active tower-type concentration: %s dealt %.2f%% (limit <=55%%)" % [str(end_x["top_key"]), float(end_x["max_top_share"]) * 100.0])

