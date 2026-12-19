extends Node

# Performance benchmark: Chapter 3 W35 heavy combat (80 enemies, 20 max/mythic towers,
# auto-combat + projectiles + particles + open DPS panel) over 300 frames, plus 60 paused frames.

const ACTIVE_FRAMES := 300
const PAUSED_FRAMES := 60
const TARGET_ENEMIES := 80
const FIXED_DT := 1.0 / 60.0
const BENCH_SEED := 20260409

var game: Control = null
var a: Arena = null
var _hud_dirty_count := 0
var _arena_draw_count := 0
var _hud_refresh_samples_us: Array[int] = []

func _percentile(sorted_arr: Array[int], p: float) -> float:
	if sorted_arr.is_empty():
		return 0.0
	var idx: int = clampi(int(ceil(float(sorted_arr.size()) * p)) - 1, 0, sorted_arr.size() - 1)
	return float(sorted_arr[idx]) / 1000.0

func _avg_ms(arr: Array[int]) -> float:
	if arr.is_empty():
		return 0.0
	var total: int = 0
	for v in arr:
		total += v
	return float(total) / float(arr.size()) / 1000.0

func _max_ms(arr: Array[int]) -> float:
	if arr.is_empty():
		return 0.0
	var m: int = arr[0]
	for v in arr:
		if v > m:
			m = v
	return float(m) / 1000.0

func _settle(frames: int = 2) -> void:
	for _i in range(frames):
		await get_tree().process_frame

func _setup_heavy_battle() -> void:
	seed(BENCH_SEED)
	I18n.set_lang("zh_cn")
	# Reset gem presets for deterministic baseline
	GemSystem.presets[GemSystem.active_preset] = {}

	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	a = game.arena
	await _settle(3)

	# Enter Chapter 3 (tier = 2) directly through main flow so full HUD is built
	game._enter_battle(2, false, false)
	await _settle(2)

	if a.has_method("set_battle_seed"):
		a.call("set_battle_seed", BENCH_SEED)

	# Open DPS panel to measure realistic HUD refresh pressure under heavy kills
	if game.get("hud_dps_btn") != null and is_instance_valid(game.hud_dps_btn):
		if not bool(game.get("dps_panel_open")):
			game.hud_dps_btn.pressed.emit()
	await _settle(2)

	# Configure W35 heavy state
	a.wave = 35
	a.in_wave = true
	a.auto_combat = true
	a.auto_wave = false
	a.game_speed = 2.0
	a.gold = 999999
	a.run_souls = 20
	a.hammers = 5
	a.skill_cds = {"blizzard": 0.0, "thunder": 0.0}
	a.hero["lv"] = 12
	a.hero["ult_cd"] = 0.0
	a.active_anomaly = "blood_moon"

	# Build 6 Mythic towers + 14 Lv.5 branched towers = 20 towers across Chapter 3 pads
	var mythic_ids: Array = GameData.MYTHIC_TOWERS.keys()
	var pad_cursor := 0
	for mid_v in mythic_ids:
		if pad_cursor >= a.pads.size():
			break
		var mid: String = str(mid_v)
		var minfo: Dictionary = GameData.MYTHIC_TOWERS[mid]
		var p1: String = str(minfo["p1"])
		if a.build_tower(pad_cursor, p1):
			var p: Dictionary = a.pads[pad_cursor]
			p["mythic_id"] = mid
			p["p1"] = p1
			p["p2"] = str(minfo["p2"])
			p["level"] = 6
			p["star_lv"] = 3
		pad_cursor += 1

	var tower_order: Array = GameData.TOWER_ORDER
	var built_total: int = pad_cursor
	var ti := 0
	while built_total < 20 and pad_cursor < a.pads.size():
		var tid: String = str(tower_order[ti % tower_order.size()])
		ti += 1
		if a.build_tower(pad_cursor, tid):
			for _up in range(4):
				a.upgrade_tower(pad_cursor, false, false)
			var branches: Array = GameData.TOWERS[tid].get("branches", [])
			if not branches.is_empty():
				a.choose_branch(pad_cursor, str(branches[built_total % branches.size()]["id"]))
			a.pads[pad_cursor]["level"] = 5
			built_total += 1
		pad_cursor += 1

	a._recompute_bonds()
	a.gold = 12500

	# Spawn initial 80 enemies distributed across loops (mix of ground, flying, elite, boss)
	_top_up_enemies(TARGET_ENEMIES)
	# Prime a few waves of combat state so projectiles & particles are active
	for _w in range(12):
		a._process(FIXED_DT)
		game._process(FIXED_DT)
	_top_up_enemies(TARGET_ENEMIES)

	# Keep battle_paused_by_modal false during active benchmark if any boss kill opens relic modal
	if game.has_method("_clear_modals"):
		game._clear_modals()
	a.battle_paused_by_modal = false
	await _settle(2)

func _top_up_enemies(target_count: int) -> void:
	var roster := ["grunt", "knight", "ghoul", "gargoyle", "troll", "wyvern", "shade", "golem"]
	var loop_cnt: int = maxi(1, a.loops.size())
	var idx := a.enemies.size()
	while a.enemies.size() < target_count:
		var eid: String = roster[idx % roster.size()]
		if not GameData.ENEMIES.has(eid):
			eid = "grunt"
		var is_boss_slot: bool = (idx == 0 and not _has_any_boss())
		var spec: Dictionary = {
			"id": "infernal" if is_boss_slot else eid,
			"loop_idx": idx % loop_cnt,
			"elite": (not is_boss_slot) and (idx % 9 == 0),
			"boss": is_boss_slot,
		}
		a._spawn_enemy(spec)
		if not a.enemies.is_empty():
			var en: Dictionary = a.enemies[a.enemies.size() - 1]
			var li: int = int(en.get("loop_idx", 0))
			var loop_len: float = float(a.loop_lengths[li]) if li < a.loop_lengths.size() else 2000.0
			var dist_val: float = fmod(float(idx) * (loop_len / float(maxi(1, target_count))), maxf(100.0, loop_len))
			en["dist"] = dist_val
			if a.has_method("_sample_loop_pos"):
				en["pos"] = a._sample_loop_pos(li, dist_val)
		idx += 1

func _has_any_boss() -> bool:
	for en in a.enemies:
		if bool(en.get("boss", false)) and float(en.get("hp", 0.0)) > 0.0:
			return true
	return false

func _on_hud_dirty() -> void:
	_hud_dirty_count += 1

func _on_arena_draw() -> void:
	_arena_draw_count += 1

func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	await _setup_heavy_battle()

	a.hud_dirty.connect(_on_hud_dirty)
	a.draw.connect(_on_arena_draw)

	# Pause automatic _process on arena & main so we can time them explicitly per frame
	# while still running the real Godot frame loop (rendering, signals, UI layout, GC).
	a.set_process(false)
	game.set_process(false)

	var frame_total_us: Array[int] = []
	var arena_proc_us: Array[int] = []
	var main_proc_us: Array[int] = []
	var combined_cpu_us: Array[int] = []
	var draw_and_tree_us: Array[int] = []

	var sum_enemies := 0
	var peak_enemies := 0
	var sum_proj := 0
	var peak_proj := 0
	var sum_particles := 0
	var peak_particles := 0
	var sum_ftexts := 0
	var peak_ftexts := 0

	var start_draw_calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var sum_draw_calls := 0
	var peak_draw_calls := 0

	_hud_dirty_count = 0
	_arena_draw_count = 0

	for f in range(ACTIVE_FRAMES):
		# Maintain heavy enemy load outside timed region
		if a.enemies.size() < TARGET_ENEMIES - 6:
			_top_up_enemies(TARGET_ENEMIES)
		# Keep battle running even if a boss death triggers relic modal
		if a.battle_paused_by_modal:
			if game.has_method("_clear_modals"):
				game._clear_modals()
			a.battle_paused_by_modal = false
		if not a.in_wave:
			a.in_wave = true
		# Periodically refresh skill CDs so auto-cast triggers repeatedly
		if f % 45 == 0:
			a.skill_cds["blizzard"] = 0.0
			a.skill_cds["thunder"] = 0.0
			a.hero["ult_cd"] = 0.0

		var t_frame0 := Time.get_ticks_usec()

		var t_a0 := Time.get_ticks_usec()
		a._process(FIXED_DT)
		var t_a1 := Time.get_ticks_usec()

		var t_m0 := Time.get_ticks_usec()
		game._process(FIXED_DT)
		var t_m1 := Time.get_ticks_usec()

		await get_tree().process_frame
		var t_frame1 := Time.get_ticks_usec()

		var a_us := t_a1 - t_a0
		var m_us := t_m1 - t_m0
		var f_us := t_frame1 - t_frame0

		arena_proc_us.append(a_us)
		main_proc_us.append(m_us)
		combined_cpu_us.append(a_us + m_us)
		frame_total_us.append(f_us)
		draw_and_tree_us.append(maxi(0, f_us - (a_us + m_us)))

		var ec := a.enemies.size()
		var pc := a.projectiles.size()
		var ptc := a.particles.size()
		var ftc := a.floating_texts.size()
		sum_enemies += ec
		peak_enemies = maxi(peak_enemies, ec)
		sum_proj += pc
		peak_proj = maxi(peak_proj, pc)
		sum_particles += ptc
		peak_particles = maxi(peak_particles, ptc)
		sum_ftexts += ftc
		peak_ftexts = maxi(peak_ftexts, ftc)

		var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		sum_draw_calls += dc
		peak_draw_calls = maxi(peak_draw_calls, dc)

	# Measure explicit HUD refresh burst (30 calls simulating heavy combat UI churn)
	_hud_refresh_samples_us.clear()
	if game.has_method("_refresh_battle_hud"):
		for _h in range(30):
			a.gold += 1
			var th0 := Time.get_ticks_usec()
			game._refresh_battle_hud()
			var th1 := Time.get_ticks_usec()
			_hud_refresh_samples_us.append(th1 - th0)

	# Measure paused-modal frames (60 frames)
	a.battle_paused_by_modal = true
	var paused_draws_before := _arena_draw_count
	var paused_arena_us: Array[int] = []
	for _pf in range(PAUSED_FRAMES):
		var tp0 := Time.get_ticks_usec()
		a._process(FIXED_DT)
		var tp1 := Time.get_ticks_usec()
		paused_arena_us.append(tp1 - tp0)
		await get_tree().process_frame
	var paused_draws := _arena_draw_count - paused_draws_before

	# Compute percentiles
	var frame_sorted := frame_total_us.duplicate()
	frame_sorted.sort()
	var arena_sorted := arena_proc_us.duplicate()
	arena_sorted.sort()
	var main_sorted := main_proc_us.duplicate()
	main_sorted.sort()
	var comb_sorted := combined_cpu_us.duplicate()
	comb_sorted.sort()
	var draw_sorted := draw_and_tree_us.duplicate()
	draw_sorted.sort()
	var hud_sorted := _hud_refresh_samples_us.duplicate()
	hud_sorted.sort()
	var paused_sorted := paused_arena_us.duplicate()
	paused_sorted.sort()

	var total_towers := 0
	var mythic_towers := 0
	for p in a.pads:
		if str(p.get("tower_id", "")) != "":
			total_towers += 1
			if str(p.get("mythic_id", "")) != "":
				mythic_towers += 1

	print("=== PERF_BENCH_RESULT ===")
	print("config: ch=3 wave=35 frames=%d towers=%d(mythic=%d) auto_combat=%s speed=%.1f dps_open=%s renderer=%s" % [
		ACTIVE_FRAMES, total_towers, mythic_towers, str(a.auto_combat), a.game_speed,
		str(bool(game.get("dps_panel_open"))), DisplayServer.get_name()
	])
	print("frame_total_ms: avg=%.3f p95=%.3f max=%.3f" % [
		_avg_ms(frame_total_us), _percentile(frame_sorted, 0.95), _max_ms(frame_total_us)
	])
	print("arena_process_ms: avg=%.3f p95=%.3f max=%.3f" % [
		_avg_ms(arena_proc_us), _percentile(arena_sorted, 0.95), _max_ms(arena_proc_us)
	])
	print("main_process_ms: avg=%.3f p95=%.3f max=%.3f" % [
		_avg_ms(main_proc_us), _percentile(main_sorted, 0.95), _max_ms(main_proc_us)
	])
	print("combined_cpu_ms: avg=%.3f p95=%.3f max=%.3f" % [
		_avg_ms(combined_cpu_us), _percentile(comb_sorted, 0.95), _max_ms(combined_cpu_us)
	])
	print("draw_and_tree_ms: avg=%.3f p95=%.3f max=%.3f" % [
		_avg_ms(draw_and_tree_us), _percentile(draw_sorted, 0.95), _max_ms(draw_and_tree_us)
	])
	print("hud_refresh_ms: avg=%.3f p95=%.3f max=%.3f (n=%d)" % [
		_avg_ms(_hud_refresh_samples_us), _percentile(hud_sorted, 0.95), _max_ms(_hud_refresh_samples_us), _hud_refresh_samples_us.size()
	])
	print("paused_arena_ms: avg=%.3f p95=%.3f paused_draws=%d/%d" % [
		_avg_ms(paused_arena_us), _percentile(paused_sorted, 0.95), paused_draws, PAUSED_FRAMES
	])
	print("counts: hud_dirty_emits=%d arena_draws=%d rs_draw_calls_avg=%.1f rs_draw_calls_peak=%d(init=%d)" % [
		_hud_dirty_count, _arena_draw_count, float(sum_draw_calls) / float(ACTIVE_FRAMES), peak_draw_calls, start_draw_calls
	])
	print("entities: enemies_avg=%.1f(peak=%d) proj_avg=%.1f(peak=%d) particles_avg=%.1f(peak=%d) ftexts_avg=%.1f(peak=%d)" % [
		float(sum_enemies) / float(ACTIVE_FRAMES), peak_enemies,
		float(sum_proj) / float(ACTIVE_FRAMES), peak_proj,
		float(sum_particles) / float(ACTIVE_FRAMES), peak_particles,
		float(sum_ftexts) / float(ACTIVE_FRAMES), peak_ftexts
	])
	print("perf_bench: 0 failures")
	get_window().close_requested.emit()
