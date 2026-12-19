extends "res://tests/combat_sim.gd"

# Runs the real Arena on a paid opening, with a counterfactual investment after W10.
# --plan-b: paired W11 formations. Add --holdout for unseen seeds instead of tuning seeds.
# --quick uses one seed; --plan-b --smoke exercises one paid reinvestment battle only.
class WaveProbe extends OptionalBossProbe:
	var rows: Dictionary = {}
	var cohort: Dictionary = {}
	var crossed: Dictionary = {}
	var from_queue := false
	var clock := 0.0
	var optional_tail_sec := 0.0
	var first_overlap := 0
	var first_main_overtime := 0
	var first_grace := 0
	var earlier_grace := 0
	var lead_pad := -1
	var rear_pad := -1

	func reset_probe(method: String) -> void:
		begin(method)
		rows.clear()
		cohort.clear()
		crossed.clear()
		clock = 0.0
		optional_tail_sec = 0.0
		first_overlap = 0
		first_main_overtime = 0
		first_grace = 0
		earlier_grace = 0

	func launch_next_wave(forced_overtime: bool = false) -> void:
		var previous := wave
		super.launch_next_wave(forced_overtime)
		if wave == previous:
			return
		if forced_overtime:
			rows[previous].overlap = true
			if previous >= 11 and first_overlap == 0:
				first_overlap = previous
		rows[wave] = {
			"wave": wave, "start": clock, "ordinary": 0, "peak": 0, "past_quarter": 0, "killed": 0,
			"vanguard": 0, "vanguard_past_quarter": 0,
			"last_spawn": -1.0, "last_kill": -1.0, "boss_spawn": -1.0, "boss_kill": -1.0,
			"overlap": false, "clear": -1.0, "gold": -1, "lead": 0.0, "rear": 0.0,
			"support": 0.0, "hero_and_skills": 0.0, "damage": 0.0, "clear_margin_sec": null
		}

	func _update_spawner(dt: float) -> void:
		from_queue = true
		super._update_spawner(dt)
		from_queue = false

	func _spawn_enemy(spec: Dictionary) -> void:
		super._spawn_enemy(spec)
		if not from_queue or not rows.has(wave):
			return
		var en := enemies.back() as Dictionary
		cohort[en.uid] = wave
		if en.boss:
			rows[wave].boss_spawn = clock
		else:
			rows[wave].ordinary += 1
			if en.get("vanguard", false):
				rows[wave].vanguard += 1
			rows[wave].last_spawn = clock

	func _update_enemies(dt: float) -> void:
		super._update_enemies(dt)
		var counts: Dictionary = {}
		var only_optional := not enemies.is_empty()
		for en in enemies:
			if float(en.hp) <= 0.0:
				continue
			if not en.bounty_boss and not en.xp_boss:
				only_optional = false
			if en.boss or not cohort.has(en.uid):
				continue
			var w: int = cohort[en.uid]
			counts[w] = int(counts.get(w, 0)) + 1
			if not crossed.has(en.uid) and float(en.dist) >= float(loop_lengths[en.loop]) * 0.25:
				crossed[en.uid] = true
				rows[w].past_quarter += 1
				if en.get("vanguard", false):
					rows[w].vanguard_past_quarter += 1
		for w in counts:
			rows[w].peak = maxi(rows[w].peak, counts[w])
		if only_optional and in_wave and spawn_queue.is_empty():
			optional_tail_sec += dt

	func _on_enemy_killed(en: Dictionary) -> void:
		if cohort.has(en.uid):
			var row: Dictionary = rows[cohort[en.uid]]
			if en.boss:
				row.boss_kill = clock
			else:
				row.killed += 1
				row.last_kill = clock
		super._on_enemy_killed(en)

	func _credit_tower_damage(source: Vector2i, dealt: float, killed: bool) -> void:
		super._credit_tower_damage(source, dealt, killed)
		if not rows.has(wave) or source == NO_TOWER_SOURCE:
			return
		if source.x == lead_pad:
			rows[wave].lead += dealt
		elif source.x == rear_pad:
			rows[wave].rear += dealt
		else:
			rows[wave].support += dealt

	func _on_wave_cleared() -> void:
		rows[wave].clear = clock
		# A forced overlap or a boss extension isn't spare time on the original clock.
		if _boss_overtime_ticks == 0 and wave != first_grace and wave != earlier_grace:
			rows[wave].clear_margin_sec = wave_overtime
		super._on_wave_cleared()
		rows[wave].gold = gold

	func _trigger_holy_redemption() -> void:
		if wave >= 11 and first_grace == 0:
			first_grace = wave
		elif wave < 11:
			earlier_grace = wave
		super._trigger_holy_redemption()

const SEEDS := [20261709, 20261728, 20261747]
const HOLDOUT_SEEDS := [20262971, 20263017]
const OTHER_TOWERS := {
	"frost": "blizzard_spire", "cannon": "cluster_bomb", "lightning": "chain_storm", "poison": "plague_cloud"
}
var probe: WaveProbe

func _closest_open(pos: Vector2, excluded: Array = []) -> int:
	var best := -1
	var dist := INF
	for pi in range(a.pads.size()):
		if pi in excluded or a.pads[pi].tower_id != "":
			continue
		var d: float = pos.distance_squared_to(a.pads[pi].pos)
		if d < dist:
			best = pi
			dist = d
	return best

func _raise(pi: int, tid: String, goal: int, branch: String = "") -> bool:
	if a.pads[pi].tower_id == "" and not a.build_tower(pi, tid):
		return false
	while a.pads[pi].level < goal:
		if not a.upgrade_tower(pi, false, false):
			return false
	if goal >= 4 and a.pads[pi].branch == "":
		a.choose_branch(pi, branch)
	return true

func _invest_opening(plan: Array) -> void:
	for step in plan:
		if not _raise(step[0], step[1], step[2], step[3]):
			break

func _balances() -> Dictionary:
	return {
		"gold": a.gold, "souls": a.run_souls, "hammers": a.hammers, "hero": a.hero.lv,
		"soul_hammers": a.soul_hammers_bought, "rng": str(a.battle_rng.state),
		"relics": a.relics_owned.duplicate()
	}

func _board() -> Array:
	var out := []
	for pi in range(a.pads.size()):
		var p: Dictionary = a.pads[pi]
		if p.tower_id != "":
			out.append([pi, p.tower_id, p.level, p.branch])
	return out

func _build_dense_support(entry: int, control: int, drum: int, rear: int) -> void:
	if _raise(control, "frost", 3):
		if a.hammers == 0 and a.can_buy_hammer_with_souls():
			a.buy_hammer_with_souls()
		if a.upgrade_tower(control, a.hammers > 0, false):
			a.choose_branch(control, "blizzard_spire")
	_raise(drum, "aura", 3)
	var lead_pos: Vector2 = a.pads[entry].pos
	var lightning := _closest_open(lead_pos + Vector2(350.0, 0.0), [rear])
	_raise(lightning, "lightning", 2)
	_raise(_closest_open(lead_pos + Vector2(80.0, -145.0), [rear]), "poison", 2)
	for pi in range(3):
		var far_pos: Vector2 = a.pads[rear].pos + Vector2(390.0 * float(pi), 0.0)
		_raise(_closest_open(far_pos), "poison", 1)

func _split_budget(control: int, escort: String, rear: int, budget: int, plan_b: bool) -> bool:
	# Upgrade control, then buy the closest affordable anti-air backstop to
	# the cash Lv5 price. Report actual spend, never grant the difference.
	var remaining := budget - a.get_upgrade_cost(control)
	var best := 0
	var target := 0
	var selected := ""
	for tid in (["archer", "lightning"] if plan_b else ["archer"]):
		var def: Dictionary = GameData.TOWERS[tid]
		var price := int(def.cost)
		for lv in range(1, 4):
			if lv > 1:
				price += int(def.up_cost[lv - 2])
			if price <= remaining and price > best:
				best = price
				selected = tid
				target = lv
	return target > 0 and _raise(control, escort, 3) and _raise(rear, selected, target)

func _run_progression(cfg: Dictionary, sim_seed: int) -> Dictionary:
	_setup_meta("ZERO")
	seed(sim_seed)
	_battle_done = false
	_battle_kind = ""
	var tid: String = cfg.get("tower", "archer")
	var br: String = cfg.get("branch", "multishot")
	var mode: String = cfg.mode
	var position: String = cfg.get("position", "entry")
	var method: String = cfg.get("policy", "none")
	var dense: bool = cfg.get("dense", false)
	var plan_b: bool = cfg.get("plan_b", false)
	var strategy: String = cfg.get("strategy", "balanced_smart")
	probe.reset_probe(method)
	a.set_battle_seed(sim_seed)
	a.start_battle(0)
	a.auto_combat = true
	a.auto_wave = true
	a.auto_wave_delay = 0.0

	var portal: Vector2 = a.loops[0][0]
	var ranked: Array[int] = _get_sorted_pad_indices()
	var vips := ranked.filter(func(pi: int) -> bool: return a.pads[pi].vip)
	vips.sort_custom(func(i: int, j: int) -> bool:
		return portal.distance_squared_to(a.pads[i].pos) < portal.distance_squared_to(a.pads[j].pos)
	)
	var entry: int = vips[0]
	var rear: int = vips[1]
	var primary: int = rear if position == "rear" else entry
	var lead_pos: Vector2 = a.pads[entry].pos
	if position == "normal":
		primary = _closest_open(lead_pos, vips)
	var control_pos := lead_pos + Vector2(180.0, 0.0) if dense else lead_pos
	var control := _closest_open(control_pos, vips + [primary])
	var drum := _closest_open(lead_pos, vips + [primary, control])
	var backstop := rear if position != "rear" else entry
	probe.lead_pad = primary
	probe.rear_pad = backstop
	var escort := "frost" if tid != "frost" else "archer"
	var plan := [
		[primary, tid, 1, ""], [control, escort, 1, ""], [primary, tid, 2, ""],
		[control, escort, 2, ""], [primary, tid, 3, ""], [drum, "aura", 1, ""],
		[primary, tid, 4 if mode != "hold3" else 3, br]
	]
	var invested := 0
	var payment := ""
	var paid := 0
	var bank_at_w10: Dictionary = {}
	var rewards_at_w10: Dictionary = {}
	var formation: Dictionary = {}
	var fork: Dictionary = {}
	var budget := 0
	var reinvest_start := 0
	var total_ticks := 0
	var hud_wave_ticks := 0
	var peak_wave_time := 0.0
	var before_hero := 0.0
	var before_all := 0.0
	var reinvest: bool = cfg.get("reinvest", false)
	var dense_setup := false
	while not _battle_done and a.wave < int(cfg.get("limit", 41)) and total_ticks * DT < MAX_BATTLE_SEC:
		if a.battle_paused_by_modal:
			if a._pending_relics.is_empty():
				_battle_kind = "blocked_modal"
				break
			_on_relic_choice(a._pending_relics)
		if a.wave == 10 and not a.in_wave and bank_at_w10.is_empty():
			bank_at_w10 = _balances()
			bank_at_w10.lead_level = a.pads[primary].level
			rewards_at_w10 = probe.ledger.duplicate(true)
		if a.wave <= 10 and invested == 0 and (not a.in_wave or (mode == "rush" and total_ticks % 20 == 0)):
			_invest_opening(plan)
		if dense and not dense_setup and a.wave == 10 and not a.in_wave:
			_build_dense_support(entry, control, drum, rear)
			dense_setup = true
			bank_at_w10.dense_board = _board()
		if a.last_cleared_wave == 10 and a.wave == 10 and not a.in_wave and fork.is_empty():
			fork = _balances()
			fork.board = _board()
			fork.lead_level = a.pads[primary].level
			fork.lead_branch = a.pads[primary].branch
			if plan_b:
				# Includes paid pads, cooldowns, hero XP, grace, relics and RNG state.
				fork.fingerprint = JSON.stringify(a.serialize_battle(), "", true, true).sha256_text()
				var ready: bool = fork.lead_level == 4 and fork.lead_branch == br
				if dense:
					ready = ready and fork.board.size() >= 7 and a.pads[control].level == 4 and a.pads[drum].level == 3
				else:
					ready = ready and fork.board.size() == 3 and a.pads[control].level == 2 and a.pads[drum].level == 1
				fork.ready = ready
		if invested == 0 and int(a.pads[primary].level) == 4:
			var cost := a.get_upgrade_cost(primary)
			if mode == "rush" and total_ticks % 20 == 0:
				if a.hammers == 0 and a.gold < cost and a.can_buy_hammer_with_souls():
					a.buy_hammer_with_souls()
				var use_hammer := a.hammers > 0
				if a.upgrade_tower(primary, use_hammer, false):
					invested = a.wave if a.in_wave else a.wave + 1
					payment = "hammer" if use_hammer else "gold"
					paid = 0 if use_hammer else cost
			elif not a.in_wave and a.last_cleared_wave == a.wave and a.wave == 10:
				budget = cost
				if mode == "lv5" and dense and a.hammers == 0 and a.can_buy_hammer_with_souls():
					a.buy_hammer_with_souls()
				var use_hammer := dense and a.hammers > 0
				var before := a.gold
				var old_hammers := a.hammers
				if mode == "lv5" and a.upgrade_tower(primary, use_hammer, false):
					invested = a.wave + 1
					payment = "hammer" if use_hammer else "gold"
					paid = before - a.gold
					_check(paid == (0 if use_hammer else budget) and old_hammers - a.hammers == int(use_hammer),
						"Lv5 payment mismatch seed=%d branch=%s" % [sim_seed, br])
				elif mode == "split" and a.gold >= budget and _split_budget(control, escort, backstop, budget, plan_b):
					invested = a.wave + 1
					payment = "gold"
					paid = before - a.gold
		if invested > 0 and formation.is_empty():
			formation = _balances()
			formation.level = a.pads[primary].level
			formation.board = _board()
		if reinvest and invested > 0 and a.wave > invested and total_ticks % 40 == 0:
			var gold_before := a.gold
			_bot_spend_gold(strategy, a.wave, ranked, "*" if plan_b else "")
			if reinvest_start == 0 and a.gold < gold_before:
				reinvest_start = a.wave
		if a.wave <= 16 and total_ticks % 20 == 0:
			probe.try_summons()

		var previous := a.wave
		var was_active := a.in_wave
		total_ticks += 1
		probe.clock = total_ticks * DT
		_tick_combat()
		if previous == a.wave and was_active:
			hud_wave_ticks += 1
			peak_wave_time = maxf(peak_wave_time, hud_wave_ticks * DT)
			if hud_wave_ticks * DT > MAX_WAVE_SEC:
				_battle_kind = "wave_deadlock"
				break
			if a.wave >= 11 and a._boss_overtime_ticks > 0 and probe.first_main_overtime == 0:
				var boss := a._get_overtime_boss()
				if not boss.is_empty() and not boss.bounty_boss and not boss.xp_boss:
					probe.first_main_overtime = a.wave
		if was_active and (previous != a.wave or not a.in_wave or _battle_done):
			hud_wave_ticks = 0
			var heroes := float(a.damage_stats.hero) + float(a.damage_stats.skills)
			var total := 0.0
			for value in a.damage_stats.values():
				total += float(value)
			if probe.rows.has(previous):
				var row: Dictionary = probe.rows[previous]
				row.hero_and_skills = heroes - before_hero
				row.damage = total - before_all
			before_hero = heroes
			before_all = total

	var result := _battle_kind
	if result == "defeat":
		result = "overtime_loss" if a._boss_overtime_ticks >= 10 else "overflow"
	elif result == "":
		result = "sample_limit" if a.wave >= int(cfg.get("limit", 41)) else "timeout"
	var escaped := 0
	for en in probe.bounties:
		if en.hp > 0.0 and en.escape_timer <= 0.0:
			escaped += 1
	_check(probe.invalid_summons == 0, "Invalid optional summon")
	var label := "%s/%s dense=%s reinvest=%s seed=%d" % [br, mode, dense, reinvest, sim_seed]
	_check(mode != "split" or invested == 0 or (paid > 0 and paid <= budget), label + " split exceeded Lv5 budget")
	_check(result not in ["timeout", "wave_deadlock", "blocked_modal", "sample_limit"], label + " incomplete: " + result)
	if plan_b:
		_check(fork.get("ready", false), label + " failed to form the pre-investment W10 board")
		if mode != "lv4":
			_check(invested == 11 and formation.get("level", 0) == (5 if mode == "lv5" else 4),
				label + " W11 investment missing")
			_check(dense or payment == "gold", label + " cash comparison must not spend a hammer")
		_check(not reinvest or reinvest_start > 11, label + " no follow-up spending")
	var pressure := 0
	for w in [probe.first_overlap, probe.first_main_overtime, probe.first_grace]:
		if w > 0 and (pressure == 0 or w < pressure):
			pressure = w
	if plan_b and not reinvest:
		_check(result != "victory" and pressure > 0 and pressure <= 25, label + " stopped board must encounter pressure by W25 and lose")
		if mode == "split":
			var rear_damage := 0.0
			for w in range(11, 15):
				rear_damage += float(probe.rows.get(w, {}).get("rear", 0.0))
			_check(paid == budget and rear_damage > 0.0, label + " budget split must spend the same gold and engage its rear tower")
	var report := {
		"seed": sim_seed, "tower": tid, "branch": br, "mode": mode, "position": position,
		"policy": method, "dense": dense, "reinvest": reinvest, "investment_wave": invested,
		"plan_b": plan_b, "holdout": sim_seed in HOLDOUT_SEEDS, "fork": fork, "budget": budget,
		"payment": payment, "paid": paid, "reinvest_start": reinvest_start, "strategy": strategy if reinvest else "",
		"formation": formation, "w10": bank_at_w10, "w10_rewards": rewards_at_w10,
		"end": result, "end_wave": a.wave, "last_cleared": a.last_cleared_wave, "balance": _balances(),
		"first_pressure": pressure,
		"first_overlap": probe.first_overlap, "first_main_overtime": probe.first_main_overtime,
		"first_grace": probe.first_grace, "earlier_grace": probe.earlier_grace, "max_wave_seconds": peak_wave_time,
		"optional": probe.ledger, "optional_only_seconds": probe.optional_tail_sec, "bounty_escaped": escaped,
		"rows": probe.rows.values()
	}
	print("PROGRESSION " + JSON.stringify(report))
	return report

func _run_plan_b(sim_seed: int, smoke: bool, wins: Dictionary, late_pressure: Dictionary) -> void:
	for branch in ["multishot", "sniper"]:
		var strategy := "balanced_smart" if branch == "multishot" else "poison_aura"
		if smoke:
			var smoke_result := _run_progression({"mode": "lv5", "plan_b": true, "branch": branch, "reinvest": true}, sim_seed)
			_check(smoke_result.end == "victory", "Smoke reinvestment did not clear W40")
			return
		for dense in [false, true]:
			var baseline: Dictionary = {}
			for action in (["lv4", "lv5"] if dense else ["lv4", "lv5", "split", "reinvest"]):
				var refill: bool = action == "reinvest"
				var report := _run_progression({
					"plan_b": true, "branch": branch, "dense": dense, "mode": "lv5" if refill else action,
					"reinvest": refill, "strategy": strategy
				}, sim_seed)
				if refill and report.end == "victory" and report.last_cleared == GameData.CAMPAIGN_WAVES:
					wins[branch] = wins.get(branch, 0) + 1
				if dense and action == "lv5":
					var calm := 0
					var pushed := 0
					for row in report.rows:
						if row.wave in [11, 12] and not row.overlap and row.clear_margin_sec > 0.0:
							calm += 1
						elif row.wave in [13, 14] and row.ordinary > 0 and row.past_quarter * 100 >= row.ordinary * 15:
							pushed += 1
					_check(calm == 2, "%s seed=%d dense Lv5 must clear W11-12 on the original clock" % [branch, sim_seed])
					if pushed == 2:
						late_pressure[branch] = late_pressure.get(branch, 0) + 1
				if action == "lv4":
					baseline = report.fork
				else:
					_check(not baseline.is_empty() and report.fork == baseline,
						"Unpaired W10 board: %s/%s dense=%s seed=%d" % [branch, action, dense, sim_seed])

func _ready() -> void:
	AudioManager.set_sfx_enabled(false)
	AudioManager.set_bgm_enabled(false)
	probe = WaveProbe.new()
	a = probe
	add_child(a)
	a.size = Vector2(1280, 720)
	a.set_process(false)
	a.battle_ended.connect(_on_battle_ended)
	a.relic_choice_requested.connect(_on_relic_choice)
	await get_tree().process_frame

	var args := OS.get_cmdline_user_args()
	var seeds := HOLDOUT_SEEDS if "--holdout" in args else SEEDS
	if "--quick" in args or ("--plan-b" in args and "--smoke" in args):
		seeds = seeds.slice(0, 1)
	var wins: Dictionary = {}
	var late_pressure: Dictionary = {}
	for value in seeds:
		if "--plan-b" in args:
			_run_plan_b(value, "--smoke" in args, wins, late_pressure)
		elif "--summons" in args:
			for method in ["none", "bounty", "xp", "both", "staggered"]:
				_run_progression({"mode": "rush", "policy": method}, value)
		elif "--dense" in args:
			for br in ["multishot", "sniper"]:
				for mode in ["lv4", "lv5"]:
					for pos in ["entry", "normal"]:
						_run_progression({"mode": mode, "branch": br, "position": pos, "dense": true}, value)
					_run_progression({"mode": mode, "branch": br, "dense": true, "policy": "both"}, value)
		else:
			for br in ["multishot", "sniper"]:
				for mode in ["hold3", "lv4", "lv5", "split"]:
					_run_progression({"mode": mode, "branch": br}, value)
			_run_progression({"mode": "lv5", "reinvest": true}, value)
			for mode in ["lv4", "lv5"]:
				_run_progression({"mode": mode, "position": "rear"}, value)
			if "--quick" not in args:
				for tid in OTHER_TOWERS:
					for mode in ["lv4", "lv5"]:
						_run_progression({"mode": mode, "tower": tid, "branch": OTHER_TOWERS[tid]}, value)
	if "--plan-b" in args and "--smoke" not in args:
		for branch in ["multishot", "sniper"]:
			var cleared: int = wins.get(branch, 0)
			var pushed: int = late_pressure.get(branch, 0)
			_check(cleared * 3 >= seeds.size() * 2, "%s reinvestment: %d/%d clears (expected >=2/3)" % [branch, cleared, seeds.size()])
			_check(pushed * 3 >= seeds.size() * 2, "%s dense Lv5: %d/%d saw >=15%% past the quarter mark in both W13 and W14" % [branch, pushed, seeds.size()])
	print("progression_probe: %d checks; %d harness failures" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
