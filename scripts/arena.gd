class_name Arena
extends Control

signal pad_selected(pad_idx: int)
signal branch_choice_requested(pad_idx: int, tower_id: String)
signal relic_choice_requested(options: Array)
signal battle_ended(kind: String, summary: Dictionary)
signal toast_requested(msg: String, col: Color)
signal wave_banner_requested(wave_num: int, boss_id: String, is_dual: bool)
signal boss_interrupted(boss_id: String, delay_sec: float)
signal hud_dirty

const MAX_PARTICLES := 140
const LOW_PRIO_PARTICLE_CAP := 105
const MAX_PROJECTILES_MOBILE := 120
const MAX_PROJECTILES_DESKTOP := 200
const MAX_FLOATING_TEXTS := 24
const PAUSED_REDRAW_INTERVAL := 0.1
const AUTO_CAST_EVAL_INTERVAL := 0.2
const LUNAR_FOCUS_BY_HIT_COUNT: Array[float] = [1.45, 1.40, 1.28, 1.15]
const SNIPER_NORMAL_HIT: float = 1.35
const SNIPER_PRIORITY_HIT: float = 2.06
const MULTISHOT_HIT: float = 0.95
const MULTISHOT_FOCUS: Array[float] = [1.25, 1.12, 1.0]
const LV5_SPEED_BONUS: float = 0.05
const VANGUARD_CC_MULT: float = 0.52
var _is_mobile_runtime: bool = OS.has_feature("mobile")

var _hud_dirty_pending: bool = false
var _paused_redraw_accum: float = 0.0
var _auto_cast_eval_timer: float = 0.0
var _frame_kick_px: Vector2 = Vector2.ZERO
var _enemy_by_uid: Dictionary = {}
var _frame_cache_id: int = -1
var _cached_active_boss: Dictionary = {}
var _cached_active_boss_valid: bool = false
var _cached_blood_frenzy: bool = false
var _cached_blood_frenzy_valid: bool = false
var _cluster_cache_frame: int = -1
var _cluster_cache_enemy_count: int = -1
var _cluster_cache: Dictionary = {}
var _pad_aura_cache: Array[Dictionary] = []
var _pad_aura_dirty: bool = true
var _pad_badge_cache: Array[String] = []
var _pad_badge_keys: PackedInt32Array = PackedInt32Array()
var _pad_ready_cache: PackedInt32Array = PackedInt32Array()
var _pad_ready_dirty: bool = true
var _pad_ready_cached_gold: int = -1
var _pad_ready_cached_crown: bool = false
var _loop_cum_lens: Array[PackedFloat32Array] = []
var _loop_seg_lens: Array[PackedFloat32Array] = []
var _soft_shadow_tex: ImageTexture = null
var _quality_user_overridden: bool = false
var _auto_q_checked: bool = false
var _auto_q_frame_count: int = 0
var _auto_q_dt_sum: float = 0.0

var battle_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var battle_seed: int = 0
var _battle_seed_explicit: bool = false

func _particle_cap() -> int:
	return 92 if _is_mobile_runtime else MAX_PARTICLES

func _low_prio_particle_cap() -> int:
	return 60 if _is_mobile_runtime else LOW_PRIO_PARTICLE_CAP

func _projectile_cap() -> int:
	return MAX_PROJECTILES_MOBILE if _is_mobile_runtime else MAX_PROJECTILES_DESKTOP

func _mark_hud_dirty() -> void:
	_hud_dirty_pending = true

func _flush_hud_dirty() -> void:
	if _hud_dirty_pending:
		_hud_dirty_pending = false
		hud_dirty.emit()

func _invalidate_frame_enemy_caches() -> void:
	_cached_active_boss_valid = false
	_cached_blood_frenzy_valid = false
	_cluster_cache_frame = -1

func _invalidate_aura_cache() -> void:
	_pad_aura_dirty = true

func _invalidate_pad_draw_caches() -> void:
	_pad_ready_dirty = true

func _invalidate_pad_badge(pad_idx: int) -> void:
	if pad_idx >= 0 and pad_idx < _pad_badge_keys.size():
		_pad_badge_keys[pad_idx] = -1

func _rebuild_enemy_uid_index() -> void:
	_enemy_by_uid.clear()
	for en in enemies:
		_enemy_by_uid[int(en["uid"])] = en
	_invalidate_frame_enemy_caches()

func set_battle_seed(seed_val: int) -> void:
	battle_seed = seed_val
	_battle_seed_explicit = true
	battle_rng.seed = battle_seed

func _battle_shuffle(arr: Array) -> void:
	var n: int = arr.size()
	for i in range(n - 1, 0, -1):
		var j: int = battle_rng.randi_range(0, i)
		if j != i:
			var tmp: Variant = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp

func _append_projectile(proj: Dictionary) -> void:
	if projectiles.size() >= _projectile_cap():
		var t_en: Dictionary = _find_enemy_by_uid(int(proj.get("target_uid", -1)))
		var dest: Vector2 = t_en["pos"] if not t_en.is_empty() else (proj.get("tpos", proj.get("pos", Vector2.ZERO)) as Vector2)
		_on_projectile_hit(proj, t_en, dest)
		return
	proj["tower_source"] = _active_tower_source
	projectiles.append(proj)

func _get_soft_shadow_tex() -> ImageTexture:
	if _soft_shadow_tex != null:
		return _soft_shadow_tex
	var sz: int = 32
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r2: float = dx * dx + dy * dy
			if r2 >= 1.0:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			else:
				var falloff: float = 1.0 - r2
				var a: float = clampf(falloff * falloff * 0.62, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_soft_shadow_tex = ImageTexture.create_from_image(img)
	return _soft_shadow_tex

var chapter_tier: int = 0
var ascension_lv: int = 0
var world_w: float = 1280.0
var world_h: float = 720.0
var cam_x: float = 0.0
var cam_center: Vector2 = Vector2(640.0, 360.0)
const DEFAULT_BATTLE_ZOOM := 1.05
var cam_zoom: float = DEFAULT_BATTLE_ZOOM

var wave: int = 0
var battle_start_wave: int = 0
var last_cleared_wave: int = 0
var campaign_reward_claimed: bool = false
var _endless_souls_baseline: int = 0
var _w40_relic_offered: bool = false
var in_wave: bool = false
# Live enemies aren't stored in a checkpoint. Keep the last safe deployment,
# even when several waves have been called early and are still on the map.
var _deployment: Dictionary = {}
var _pending_relics: Array = []
var endless_mode: bool = false
var vault_mode: bool = false
var vault_prep_timer: float = 0.0
var vault_timer: float = 90.0
var vault_gold_earned: int = 0
var auto_wave: bool = false
var auto_wave_delay: float = 0.0
const WAVE1_AUTO_DELAY: float = 2.5
var wave1_auto_timer: float = 0.0
var _wave1_auto_armed: bool = false
var auto_combat: bool = true
var _auto_skill_gcd: float = 0.0
var serpent_wards: Array[Dictionary] = []
var wave_overtime: float = 28.0
var game_speed: float = 1.0
var bullet_time_active: bool = false
var battle_paused_by_modal: bool = false
var aim_skill_id: String = ""
var show_aim_reticle := false
var aim_world_pos: Vector2 = Vector2.ZERO

var gold: int = 260
var run_souls: int = 0
var run_souls_earned: int = 0
# Only a confirmed launch costs a soul. Active wards live on this wave's
# queued arrivals, so a bounty, overlap or bonus spawn cannot inherit one.
var frost_gate := -1
var _frost_portal := -1
var hammers: int = 0
var holy_grace_ready: bool = true
var soul_overdrive_timer: float = 0.0
var _blood_frenzy_was_active: bool = false
var bounty_cd: float = 0.0
var bounty_charges: int = 0
var _bounty_unlocked: bool = false
var bounty_relics_claimed: int = 0
var bounty_hammer_claimed: bool = false
var xp_boss_cd: float = 0.0
var xp_boss_charges: int = 0
var _xp_boss_unlocked: bool = false
const BOUNTY_UNLOCK_WAVE: int = 3
const XP_BOSS_UNLOCK_WAVE: int = 3
const OPTIONAL_BOSS_MAX_CHARGES: int = 3
const BOUNTY_ESCAPE_TIME: float = 22.0
const BOUNTY_DEPOSIT_RETURN: float = 1.25
const BOUNTY_ENDLESS_STAKE_DEPTH: int = 15
const XP_OVERDRIVE_MAX_STACKS: int = 2
const XP_OVERDRIVE_DMG_PER_STACK: float = 0.015
const HERO_TOWER_DMG_PER_LV: float = 0.018
const HERO_TOWER_SPD_PER_LV: float = 0.006
const BOUNTY_RELIC_MAX: int = 2
const SOUL_HAMMER_COST: int = 6
const SOUL_HAMMER_MAX: int = 3
var soul_hammers_bought: int = 0
const SKILL_RADII := {"blizzard": 185.0, "thunder": 165.0}
const MAX_STAR_LV: int = 25
const CAMPAIGN_STAR_UNLOCK_WAVE: int = 25
const CAMPAIGN_MAX_STAR_LV: int = 3
const MAX_NORMAL_RELICS: int = 5
const MAX_NORMAL_RELIC_LV: int = 2
const CRIT_MULT_CAP: float = 4.5
const THAW_REACH := 40.0
var skill_cds: Dictionary = {"blizzard": 0.0, "thunder": 0.0}
var skill_max_cds: Dictionary = {"blizzard": 26.0, "thunder": 22.0}

var combo_count: int = 0
var combo_timer: float = 0.0
var active_anomaly: String = ""
var _pulse_t: float = 0.0

var loops: Array[PackedVector2Array] = []
var loop_rects: Array[Rect2] = []
var bridge_rects: Array[Rect2] = []
var loop_lengths: Array[float] = []
var pads: Array[Dictionary] = []
var props: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
const BOSS_CAST_TIME := 0.60
const CORPSE_TIME := 0.35
const CORPSE_LIMIT := 24
const DEATH_SHAKE_TIME := 0.14
const SOUL_INK := {
	"infernal": Color("d4ff48"), "goblin_bounty": Color("ffcd49"),
	"frost_wyrm": Color("6ee9ff"), "lich_lord": Color("caacff"),
	"abom_boss": Color("88ff72"), "xp_sage": Color("5ce8ff"),
	"dreadlord": Color("b832e8"), "pit_lord": Color("58ff42"),
	"magma_titan": Color("ff5418"), "void_reaper": Color("a84cff")
}
var corpses: Array[Dictionary] = []
var _death_shake_left := 0.0
var _draw_kick_px := Vector2.ZERO
var spawn_queue: Array[Dictionary] = []
var spawn_timer: float = 0.0
var projectiles: Array[Dictionary] = []
var floating_texts: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var loot_drops: Array[Dictionary] = []
var telegraphs: Array[Dictionary] = []

var selected_pad: int = -1
var quick_pad: int = -1
var pending_sell_pad: int = -1
var fusion_highlight_pad: int = -1
var relics_owned: Dictionary = {}
var pending_relic_queue: Array[Array] = []
var _relic_modal_open: bool = false
var active_bonds: Array[String] = []
var _bond_strength: Dictionary = {}
var _mythic_counts: Dictionary = {}
var _fusion_pairs: Array[Dictionary] = []
var run_mutators: Array[String] = []
var _boss_overtime_ticks: int = 0
var damage_stats: Dictionary = {
	"archer": 0.0, "frost": 0.0, "poison": 0.0, "cannon": 0.0,
	"lightning": 0.0, "aura": 0.0, "hero": 0.0, "skills": 0.0
}
var _retired_dmg_total: float = 0.0
var _retired_kills_total: int = 0
var _scratch_shield_poly: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])

const HERO_CAST_FX_TIME := 1.65

var hero: Dictionary = {
	"id": "blademaster",
	"pos": Vector2(640.0, 356.0),
	"target_pos": Vector2(640.0, 356.0),
	"dashing": false,
	"lv": 1,
	"xp": 0.0,
	"atk_cd": 0.0,
	"ult_cd": 0.0,
	"ult_max_cd": 24.0,
	"ult_fx_timer": 0.0,
	"ult_tick_cd": 0.0,
	"atk_anim_timer": 0.0,
	"atk_lunge_dir": Vector2.RIGHT,
	"lock_uid": -1,
	"ai_timer": 0.0,
	"dash_cd": 0.0,
	"manual_hold_timer": 0.0,
	"anim_t": 0.0,
	"facing": 1.0
}

var _tex_cache: Dictionary = {}
var _touches: Dictionary = {}
var _gesture_had_multitouch: bool = false
var _panning_active: bool = false
var _tap_start_pos: Vector2 = Vector2.ZERO
var _tap_max_drift: float = 0.0
var _pan_anchor_world: Vector2 = Vector2.ZERO
var _pinch_start_dist: float = 100.0
var _pinch_start_zoom: float = DEFAULT_BATTLE_ZOOM
var _pinch_anchor_world: Vector2 = Vector2.ZERO
var _boss_alert_rect: Rect2 = Rect2()
var _saw_screen_touch: bool = false
var _mouse_dragging: bool = false
var _mouse_press_pos: Vector2 = Vector2.ZERO
var _next_enemy_uid: int = 1
var _gem_bonuses: Dictionary = {}
var _econ_zone_bonus: float = 0.0
# Pad index and occupant serial. Delayed hits survive a sale or fusion.
const NO_TOWER_SOURCE := Vector2i(-1, 0)
var _next_tower_serial: int = 1
var _active_tower_source: Vector2i = NO_TOWER_SOURCE

const PRIO_ORDER: Array[String] = ["first", "boss", "strong", "weak", "air"]
const PERSP_Y: float = 0.70
const PAD_RING_PERSP_Y: float = 0.68

var _ysort_keys: Array[int] = []
var _scratch_quad: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _scratch_uvs: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _scratch_tri: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _scratch_cols4: PackedColorArray = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _scratch_fan_curb: PackedVector2Array = PackedVector2Array()
var _scratch_fan_road: PackedVector2Array = PackedVector2Array()
var _scratch_fan_uvs: PackedVector2Array = PackedVector2Array()

# These PNG atlases are baked from art/armory.mjs. Crown movement, independent
# of targeting and shot position, never enters a signed pad dictionary.
const ARMORY = preload("res://assets/sprites/towers/armory.png")
const RELIQUARY = preload("res://assets/maps/reliquary.png")
const CROWN_COL := {
	"archer":0, "frost":1, "poison":2, "cannon":3, "lightning":4, "aura":5,
	"frost_dragon":0, "plague_doom":1, "lunar_temple":2, "storm_shrine":3,
	"cryo_fortress":4, "wither_altar":5,
}
const RADIAL_CAST_KINDS := {"aura": true, "lightning": true, "frost": true, "storm_shrine": true, "wither_altar": true}
const WARM_FLASH_KINDS := {"cannon": true, "archer": true, "aura": true}
const LONG_BARREL_KINDS := {"cannon": true, "plague_doom": true}
const HEAVY_RECOIL_KINDS := {"cannon": true, "plague_doom": true, "cryo_fortress": true}
const BOSS_CASTER_IDS := {
	"infernal": true, "abom_boss": true, "dreadlord": true, "frost_wyrm": true,
	"pit_lord": true, "magma_titan": true, "void_reaper": true, "lich_lord": true
}
const RANGED_HERO_IDS := {"archmage": true, "shadow_hunter": true}
const FORGE_SHOT_SRCS := {"archer": true, "cannon": true, "frost": true, "poison": true}
const CAST_SECONDS := 0.23
const GROWTH_SECONDS := 0.36
# Cut only the aiming hardware out of the original composite turret paintings.
const TURRET_CROPS := {
	"archer": Rect2(10, 12, 76, 53),
	"cannon": Rect2(15, 3, 74, 53),
}
const FIELD_TINT := [Color("d3fbef"), Color("d5edff"), Color("efddee")]
const STAMP_INK := [Color("12442b"), Color("286589"), Color("cf5233")]
const STAMP_EDGE := [Color("ecff9e"), Color("f4fffd"), Color("ff9941")]
var _cast_left := PackedFloat32Array()
var _shot_cycle := PackedFloat32Array()
var _growth_left := PackedFloat32Array()
var _portal_flash := PackedFloat32Array()
var _forge_clock := 0.0
const BiomeField := preload("res://scripts/biome_field.gd")
const ArenaStaticLayerScript := preload("res://scripts/arena/arena_static_layer.gd")
const _SettingsStore := preload("res://scripts/settings_store.gd")
var _biome: BiomeField
var _static_layer: ArenaStaticLayerScript
var biome_quality: int = 1:
	set(value):
		var clamped: int = clampi(value, 0, 2)
		if biome_quality != clamped:
			biome_quality = clamped
			_rebuild_static_layer()
			queue_redraw()

func set_biome_quality(level: int) -> void:
	_quality_user_overridden = true
	biome_quality = clampi(level, 0, 2)
	_rebuild_static_layer()
	queue_redraw()

func _has_user_saved_quality() -> bool:
	if _quality_user_overridden:
		return true
	if _SettingsStore.is_biome_quality_user_set():
		return true
	if _SettingsStore.get_biome_quality() >= 0:
		return true
	return false

func _apply_low_end_default_quality() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _has_user_saved_quality():
		_quality_user_overridden = true
		var saved_q: int = _SettingsStore.get_biome_quality()
		if saved_q >= 0:
			biome_quality = saved_q
		return
	if _is_mobile_runtime:
		var r_method: String = RenderingServer.get_current_rendering_method()
		if r_method == "gl_compatibility":
			biome_quality = 0
		else:
			biome_quality = 1

func _sync_static_layer_xform() -> void:
	if _static_layer != null:
		_static_layer.position = _world_xform_origin()
		_static_layer.scale = Vector2(cam_zoom, cam_zoom)

func _rebuild_static_layer() -> void:
	if _static_layer == null or loop_rects.is_empty():
		return
	var terrain_path: String = "res://assets/maps/tile_grass.png"
	var road_path: String = "res://assets/maps/tile_road.png"
	var curb_col: Color = Color(0.14, 0.13, 0.10, 0.94)
	var road_tint: Color = Color(0.96, 0.94, 0.90)
	if chapter_tier == 1:
		terrain_path = "res://assets/maps/tile_snow.png"
		road_path = "res://assets/maps/tile_ice_road.png"
		curb_col = Color(0.11, 0.20, 0.30, 0.94)
		road_tint = Color(0.92, 0.97, 1.0)
	elif chapter_tier == 2:
		terrain_path = "res://assets/maps/tile_lava.png"
		road_path = "res://assets/maps/tile_road.png"
		curb_col = Color(0.16, 0.08, 0.07, 0.95)
		road_tint = Color(0.86, 0.68, 0.62)
	_static_layer.configure(
		chapter_tier,
		biome_quality,
		world_w,
		world_h,
		loop_rects,
		bridge_rects,
		_get_tex(terrain_path),
		_get_tex(road_path),
		RELIQUARY,
		FIELD_TINT[chapter_tier],
		STAMP_INK[chapter_tier],
		STAMP_EDGE[chapter_tier],
		curb_col,
		road_tint
	)
	_sync_static_layer_xform()

# Both the battlefield and the specialization preview use these atlas rows.
# Mythic fusions may retain their previous branch in a restored checkpoint.
static func crown_row(kind: String, branch: String) -> int:
	if GameData.MYTHIC_TOWERS.has(kind):
		return 3
	if branch != "":
		var options: Array = GameData.TOWERS[kind].branches
		for slot in options.size():
			if options[slot].id == branch:
				return 5 + slot
	return 1

static func armory_region(col: int, row: int) -> Rect2:
	return Rect2(144.0 * col, 144.0 * row, 144, 144)

func _armory_part(col: int, row: int, pivot: Vector2, at: Vector2, scale_xy: Vector2, angle: float, tint: Color) -> void:
	# 192px master cells baked at 75% to bound Android texture memory.
	var src := armory_region(col, row)
	draw_set_transform(world_to_screen(at), angle, scale_xy * cam_zoom)
	draw_texture_rect_region(ARMORY, Rect2(-pivot, Vector2(192, 192)), src, tint)
	_apply_world_draw_xform()

func _tower_action_pose(kick: float) -> Vector2:
	# A quick compression and a separate recovery overshoot, anchored at the foot.
	if kick <= 0.0:
		return Vector2.ONE
	var t := 1.0 - clampf(kick, 0.0, 1.0)
	if t < 0.31:
		return Vector2(1.18, 0.84).lerp(Vector2(0.94, 1.10), smoothstep(0.0, 0.31, t))
	return Vector2(0.94, 1.10).lerp(Vector2.ONE, smoothstep(0.31, 1.0, t))

func _draw_legacy_turret(kind: String, crown: Vector2, scale_xy: Vector2, angle: float, tint: Color) -> bool:
	if not TURRET_CROPS.has(kind):
		return false
	var meta: Dictionary = GameData.TOWERS[kind]
	var tex := _get_tex(str(meta.get("turret", "")))
	if tex == null:
		return false
	var crop: Rect2 = TURRET_CROPS[kind]
	draw_set_transform(world_to_screen(crown), angle, scale_xy * cam_zoom)
	draw_texture_rect_region(tex, Rect2(Vector2(-43, -34), Vector2(86, 60)), crop, tint, false, true)
	_apply_world_draw_xform()
	return true

func _draw_bastion_trim(pi: int, p: Dictionary, pos: Vector2, kind: String, cast: float, growth: float, sealed: bool) -> void:
	var level: int = int(p.level)
	var branch: String = p.branch
	var color := Color("efd291") if level < 5 else Color("ffe483")
	if branch != "" and p.mythic_id == "":
		color = _get_branch_gem_color(kind, branch)
	if sealed:
		color = color.lerp(Color("95d0e7"), 0.58)
	if level == 2:
		_draw_world_ellipse_arc(pos + Vector2(0, 6), 21.5, 21.5 * PERSP_Y, Color(0.14, 0.08, 0.04, 0.50), 2.8, 18, 0.20, PI - 0.20)
		_draw_world_ellipse_arc(pos + Vector2(0, 6), 21.5, 21.5 * PERSP_Y, Color(color, 0.68), 1.45, 18, 0.20, PI - 0.20)
	elif level >= 3:
		var sway := 0.0 if sealed else sin(_forge_clock * 3.1 + pi * 1.73)
		var pennant := pos + Vector2(-24, -10.0 - 1.5 * float(level))
		draw_line(pennant + Vector2(0, 20), pennant + Vector2(0, -6), Color("5a382c"), 2.2, true)
		if level >= 5:
			_draw_world_diamond(pennant + Vector2(0.0, -7.0), 3.0, Color("ffe98a"), Color("4a2a10"), 1.0)
		_scratch_quad[0] = pennant
		_scratch_quad[1] = pennant + Vector2(-12, 3 + sway)
		_scratch_quad[2] = pennant + Vector2(-8, 9 + sway)
		_scratch_quad[3] = pennant + Vector2(0, 9)
		draw_colored_polygon(_scratch_quad, color.darkened(0.18))
		draw_line(pennant + Vector2(-11, 4+sway), pennant + Vector2(0, 3), color.lightened(0.15), 1.2, true)
		var rim := 23.0 + float(level - 3) * 2.5
		_draw_world_ellipse_arc(pos + Vector2(0, 6), rim, rim * PERSP_Y, Color(0.14, 0.08, 0.04, 0.55), 3.0, 24)
		_draw_world_ellipse_arc(pos + Vector2(0, 6), rim, rim * PERSP_Y, Color(color, 0.72), 1.55, 24)
		if branch != "" and p.mythic_id == "":
			var bp_spin: float = 0.0 if sealed else (_forge_clock * 0.72 + float(pi) * 0.45)
			for bp_i in 2:
				var bp_a: float = float(bp_i) * PI + 0.35 + bp_spin
				var bp_pt: Vector2 = pos + Vector2(0, 6) + Vector2(cos(bp_a) * rim, sin(bp_a) * (rim * PERSP_Y))
				_draw_world_diamond(bp_pt, 3.3, color.lightened(0.28), Color(0.18, 0.09, 0.04, 0.92), 1.0, bp_a)
	if level >= 5:
		var levitate := 0.0 if sealed else sin(_forge_clock * 3.8 + pi) * 2.8
		var gem := pos + Vector2(25, -26 + levitate)
		_draw_world_diamond(gem, 4.8 + 2.0 * growth, color.lightened(0.26), Color("51362e"), 1.1)
		draw_circle(gem + Vector2(-1.0,-1.2), 1.2, Color(color.lightened(0.65), 0.90))
	var star_v: int = int(p.get("star_lv", 0))
	if star_v > 0 and not sealed:
		var s_cnt: int = 4 if star_v >= 20 else mini(3, star_v)
		var s_col: Color = Color(1.0, 0.96, 0.74) if star_v >= 20 else (Color(0.86, 0.46, 1.0) if star_v >= 15 else (Color(1.0, 0.46, 0.24) if star_v >= 10 else Color(1.0, 0.88, 0.36)))
		for si in range(s_cnt):
			var s_ang: float = _forge_clock * (1.75 if star_v >= 20 else 1.45) + float(pi) * 0.7 + float(si) * (TAU / float(s_cnt))
			var s_pt: Vector2 = pos + Vector2(cos(s_ang) * 20.0, -34.0 + sin(s_ang) * (20.0 * PERSP_Y * 0.65))
			_draw_world_diamond(s_pt, 3.8 if star_v >= 20 else 3.4, s_col.lightened(0.22), Color(0.22, 0.08, 0.02, 0.92), 1.0, s_ang)
		var tier_r: float = 32.5 if star_v >= 20 else (31.0 if star_v >= 15 else (29.0 if star_v >= 10 else (27.5 if star_v >= 5 else 25.5)))
		var tier_c: Color = Color(s_col.r, s_col.g, s_col.b, 0.88 if star_v >= 15 else (0.80 if star_v >= 10 else 0.70))
		if star_v >= 5:
			var sb_wash_a: float = (0.16 if star_v >= 20 else (0.12 if star_v >= 15 else (0.09 if star_v >= 10 else 0.06))) + 0.04 * sin(_forge_clock * 3.4 + float(pi))
			_draw_world_ellipse(pos + Vector2(0, 6), tier_r + 2.0, (tier_r + 2.0) * PERSP_Y, Color(s_col.r, s_col.g, s_col.b, sb_wash_a))
		_draw_world_ellipse_arc(pos + Vector2(0, 6), tier_r, tier_r * PERSP_Y, Color(0.16, 0.07, 0.02, 0.62), 3.2 if star_v >= 15 else 3.0, 24)
		var sb_arcs: int = 5 if star_v >= 20 else (4 if star_v >= 15 else (3 if star_v >= 10 else (2 if star_v >= 5 else 1)))
		for sa_i in range(sb_arcs):
			var sa0: float = _forge_clock * (1.35 if star_v >= 15 else (1.15 if star_v >= 10 else 0.90)) + float(pi) * 0.5 + float(sa_i) * (TAU / float(sb_arcs))
			_draw_world_ellipse_arc(pos + Vector2(0, 6), tier_r, tier_r * PERSP_Y, tier_c, 2.0 if star_v >= 15 else (1.8 if star_v >= 10 else 1.4), 12, sa0, sa0 + (0.86 if star_v >= 20 else 1.05))
		if star_v >= 15 and cam_zoom >= 0.48:
			var fil_r: float = tier_r - 3.6
			var fil_c: Color = Color(s_col.lightened(0.24).r, s_col.lightened(0.24).g, s_col.lightened(0.24).b, 0.64)
			for fi_sb in range(3):
				var fa0: float = -_forge_clock * 1.15 + float(pi) * 0.35 + float(fi_sb) * (TAU / 3.0)
				_draw_world_ellipse_arc(pos + Vector2(0, 6), fil_r, fil_r * PERSP_Y, fil_c, 1.3, 10, fa0, fa0 + 0.95)
		if star_v >= 20 and cam_zoom >= 0.48:
			for sm_i in range(2):
				var sm_cyc: float = fposmod(_forge_clock * 0.85 + float(pi) * 0.19 + float(sm_i) * 0.5, 1.0)
				var sm_ang: float = _forge_clock * 1.6 + float(sm_i) * PI + float(pi)
				var sm_pt: Vector2 = pos + Vector2(cos(sm_ang) * (tier_r * 0.72), 4.0 + sin(sm_ang) * (tier_r * 0.72) * PERSP_Y - sm_cyc * 34.0)
				var sm_a: float = sin(sm_cyc * PI)
				_draw_world_diamond(sm_pt, 2.6, Color(1.0, 0.96, 0.76, 0.92 * sm_a), Color(0.24, 0.10, 0.02, 0.82 * sm_a), 0.9, sm_ang)
	if growth > 0.0 and not sealed:
		var rad := lerpf(23.0, 48.0, 1.0 - growth)
		_draw_world_ellipse_arc(pos + Vector2(0, 4), rad, rad * PERSP_Y, Color(0.14, 0.07, 0.02, 0.56 * growth), 3.6, 26)
		_draw_world_ellipse_arc(pos + Vector2(0, 4), rad, rad * PERSP_Y, Color(color, 0.84 * growth), 2.0, 26)
		var sheen_y: float = lerpf(6.0, -34.0, 1.0 - growth)
		var sheen_w: float = 16.0 * sin(growth * PI)
		draw_line(pos + Vector2(-sheen_w, sheen_y), pos + Vector2(sheen_w, sheen_y), Color(0.16, 0.08, 0.02, 0.50 * growth), 4.0, true)
		draw_line(pos + Vector2(-sheen_w, sheen_y), pos + Vector2(sheen_w, sheen_y), Color(1.0, 0.97, 0.82, 0.72 * growth), 2.2, true)
		for k in 3:
			var off := Vector2.from_angle(k * TAU / 3.0 + pi * 0.31) * rad
			off.y *= PERSP_Y
			_draw_world_diamond(pos + off - Vector2(0, 17 * (1.0-growth)), 2.3 * growth,
				Color(color.lightened(0.4), growth), Color(color, 0.5 * growth), 0.9)
	if in_wave and not sealed and cast < 0.20 and _shot_cycle[pi] > 0.0 and cam_zoom >= 0.60:
		var cd := float(p.cd)
		var window := minf(0.20, _shot_cycle[pi] * 0.52)
		if cd > 0.081 and cd < window:
			var q := 1.0 - clampf((cd - 0.081) / maxf(0.001, window - 0.081), 0.0, 1.0)
			var br_chg: String = str(p.get("branch", ""))
			var charge_col: Color = GameData.MYTHIC_TOWERS[kind].color if p.mythic_id != "" else (_get_branch_gem_color(p.tower_id, br_chg) if br_chg != "" else GameData.TOWERS[p.tower_id].color)
			var r_chg: float = (25.0 - 5.0 * q) * (1.18 if p.mythic_id != "" else 1.0)
			_draw_world_ellipse_arc(pos - Vector2(0, 7), r_chg, r_chg * PERSP_Y, Color(charge_col, 0.38 + 0.34 * q), 1.9, 24)
			if p.mythic_id != "" or br_chg == "sniper" or br_chg == "siege_breaker" or br_chg == "thunder_orb" or br_chg == "ice_lance" or br_chg == "cluster_bomb" or br_chg == "war_drum" or br_chg == "gold_totem":
				var cr_y: float = -34.0 if p.mythic_id != "" else -27.0
				var glint_s: float = (2.4 + 2.8 * q) * (1.15 if p.mythic_id != "" else 1.0)
				_draw_world_diamond(pos + Vector2(0.0, cr_y), glint_s, Color(charge_col.lightened(0.45), 0.45 + 0.50 * q), Color(0.08, 0.06, 0.04, 0.85 * q), 1.1, q * PI * 0.5)
	if soul_overdrive_timer > 0.0 and not sealed and cam_zoom >= 0.45:
		var od_fast: float = 11.5 if soul_overdrive_timer <= 3.5 else 7.0
		var od_a: float = 0.36 + 0.20 * sin(_forge_clock * od_fast + float(pi))
		var od_r: float = 34.0 if p.mythic_id != "" else 29.0
		_draw_world_ellipse_arc(pos + Vector2(0.0, 6.0), od_r, od_r * PERSP_Y, Color(0.46, 0.96, 1.0, od_a), 1.8, 24)
		for si_od in range(2):
			var cyc_od: float = fposmod(_forge_clock * (1.55 if soul_overdrive_timer <= 3.5 else 1.1) + float(pi) * 0.23 + float(si_od) * 0.5, 1.0)
			var ang_od: float = float(si_od) * PI + _forge_clock * 2.1 + float(pi)
			var mp_od: Vector2 = pos + Vector2(cos(ang_od) * (od_r * 0.74), 6.0 + sin(ang_od) * (od_r * 0.74) * PERSP_Y - cyc_od * 30.0)
			var m_col_od: Color = Color(1.0, 0.90, 0.38, 0.88 * sin(cyc_od * PI)) if si_od == 1 else Color(0.68, 0.98, 1.0, 0.86 * sin(cyc_od * PI))
			_draw_world_diamond(mp_od, 2.8, m_col_od, Color(0.08, 0.14, 0.22, 0.85 * sin(cyc_od * PI)), 1.0, ang_od)
	if _is_blood_frenzy_active() and not sealed and cam_zoom >= 0.45:
		var bf_a: float = 0.34 + 0.22 * sin(_forge_clock * 7.5 + float(pi) * 0.8)
		var bf_r: float = 31.0 if p.mythic_id != "" else 26.0
		_draw_world_ellipse_arc(pos + Vector2(0.0, 6.0), bf_r, bf_r * PERSP_Y, Color(1.0, 0.34, 0.18, bf_a), 2.0, 22)

func _draw_bastion(pi: int, p: Dictionary) -> void:
	var mythic: bool = p.mythic_id != ""
	var kind: String = p.mythic_id if mythic else p.tower_id
	var pos: Vector2 = p.pos
	var sealed: bool = p.ice_seal_hp > 0
	var row := 2 if mythic else 0
	var col: int = CROWN_COL[kind]
	var sc := 0.425 if mythic else 0.358 + 0.009 * (mini(5, p.level) - 1)
	var facing := Vector2.from_angle(p.angle)
	var tint := Color(0.60, 0.82, 1.0) if sealed else Color.WHITE
	var kick := 0.0 if sealed else _cast_left[pi] / CAST_SECONDS
	var growth := 0.0 if sealed else _growth_left[pi] / GROWTH_SECONDS
	var spring := kick * kick
	var pose := _tower_action_pose(kick)
	var hop_off := Vector2.ZERO
	if growth > 0.0:
		var g_prog: float = 1.0 - growth
		var g_wave: float = sin(g_prog * PI)
		var g_sq: float = sin(g_prog * TAU) * (1.0 - g_prog)
		pose = Vector2(pose.x * (1.0 + 0.14 * g_sq + 0.06 * g_wave), pose.y * (1.0 - 0.14 * g_sq + 0.12 * g_wave))
		hop_off = Vector2(0.0, -g_wave * 8.5)
	_armory_part(col, row, Vector2(96,132), pos + hop_off, pose * sc, 0.0, tint)

	var sway := 0.0 if sealed else sin(_forge_clock * 2.8 + pi * 2.01)
	var tilt := 0.0
	var mirror := 1.0
	var crown := pos + hop_off - Vector2(0, 53.0 * sc * pose.y)
	var stretch := pose
	match kind:
		"archer", "cannon", "plague_doom", "cryo_fortress":
			mirror = -1.0 if facing.x < 0 else 1.0
			tilt = mirror * (0.20 * facing.y - spring * 0.18)
			if kind == "plague_doom":
				mirror = -mirror
			crown -= facing * (4.0 if kind == "archer" else 7.0) * spring
			crown.y += sway * (0.75 if kind == "archer" else 0.0)
		"aura", "poison":
			stretch += Vector2(0.05, -0.08) * spring
			crown.y += 2.8 * spring + sway * 0.65
			tilt = sway * 0.045
		_:
			crown.y += sway * 1.45 - 3.5 * spring
			tilt = sway * 0.055
	var head_tint := tint.lerp(Color(1.45, 1.38, 1.27), spring)
	# Existing branch crowns already supply 12 unique silhouettes. Keep them
	# untouched; the legacy sprites are the aiming assemblies before promotion.
	if mythic and not sealed and cam_zoom >= 0.50:
		var m_col_b: Color = GameData.MYTHIC_TOWERS[kind].color
		var m_hi_b: Color = m_col_b.lerp(Color(1.0, 0.90, 0.42), 0.38)
		var crown_c_b: Vector2 = crown + Vector2(0.0, -8.0)
		for oi_b in range(2):
			var oa_b: float = _forge_clock * 1.85 + float(pi) * 0.9 + float(oi_b) * PI
			if sin(oa_b) < 0.0:
				var opt_b: Vector2 = crown_c_b + Vector2(cos(oa_b) * 23.0, sin(oa_b) * 23.0 * PERSP_Y * 0.62)
				_draw_world_diamond(opt_b, 2.8, m_hi_b, Color(0.16, 0.07, 0.02, 0.90), 1.0, oa_b)
	var rendered := false
	if not mythic and p.branch == "":
		rendered = _draw_legacy_turret(kind, crown, Vector2(mirror,1) * stretch * (sc / 0.60), tilt, head_tint)
	if not rendered:
		_armory_part(col, crown_row(kind, p.branch), Vector2(96,79), crown, Vector2(mirror,1) * sc * stretch, tilt, head_tint)
	if mythic and not sealed and cam_zoom >= 0.50:
		var m_col_f: Color = GameData.MYTHIC_TOWERS[kind].color
		var m_hi_f: Color = m_col_f.lerp(Color(1.0, 0.90, 0.42), 0.38)
		var crown_c_f: Vector2 = crown + Vector2(0.0, -8.0)
		for oi_f in range(2):
			var oa_f: float = _forge_clock * 1.85 + float(pi) * 0.9 + float(oi_f) * PI
			if sin(oa_f) >= 0.0:
				var opt_f: Vector2 = crown_c_f + Vector2(cos(oa_f) * 23.0, sin(oa_f) * 23.0 * PERSP_Y * 0.62)
				_draw_world_diamond(opt_f, 3.6, m_hi_f, Color(0.16, 0.07, 0.02, 0.90), 1.0, oa_f)
	if not sealed and cam_zoom >= 0.52:
		var idle_t: float = _forge_clock + float(pi) * 1.37
		if kind == "poison":
			var br_po: String = str(p.get("branch", ""))
			var pb_cyc: float = fposmod(idle_t * 0.65, 1.0)
			var pb_pt: Vector2 = crown + Vector2(sin(idle_t * 2.4) * 5.0, -4.0 - pb_cyc * 14.0)
			var pb_al: float = smoothstep(0.0, 0.25, minf(pb_cyc, 1.0 - pb_cyc)) * 0.78
			draw_circle(pb_pt, 2.8, Color(0.10, 0.22, 0.04, pb_al * 0.72))
			draw_circle(pb_pt, 1.8, Color(0.58, 0.98, 0.28, pb_al))
			if br_po == "plague_cloud":
				var pc_a: float = 0.45 + 0.35 * sin(idle_t * 2.6)
				_draw_world_ellipse_arc(crown + Vector2(0.0, -5.0), 11.5, 11.5 * PERSP_Y * 0.72, Color(0.52, 0.94, 0.24, 0.55 * pc_a), 1.4, 14)
			elif br_po == "venom_lord":
				var vl_p: Vector2 = crown + Vector2(0.0, -9.5 + sin(idle_t * 3.4) * 2.0)
				_draw_world_diamond(vl_p, 3.0, Color(0.84, 0.46, 1.0, 0.88), Color(0.16, 0.05, 0.24, 0.90), 1.0, idle_t * 1.2)
		elif kind == "frost":
			var br_fr: String = str(p.get("branch", ""))
			var fa: float = idle_t * 1.45
			var fp: Vector2 = crown + Vector2(cos(fa) * 14.0, -6.0 + sin(fa) * 14.0 * PERSP_Y * 0.65)
			_draw_world_diamond(fp, 2.4, Color(0.84, 0.98, 1.0, 0.80), Color(0.12, 0.36, 0.56, 0.72), 0.9, fa)
			if br_fr == "ice_lance":
				var il_p: Vector2 = crown + facing * 13.0 + Vector2(0.0, -4.0)
				_draw_world_diamond(il_p, 2.8, Color(0.90, 0.99, 1.0, 0.88), Color(0.08, 0.28, 0.48, 0.88), 0.9, facing.angle())
			elif br_fr == "blizzard_spire":
				var fp2: Vector2 = crown + Vector2(cos(fa + PI) * 14.0, -6.0 + sin(fa + PI) * 14.0 * PERSP_Y * 0.65)
				_draw_world_diamond(fp2, 2.2, Color(0.70, 0.94, 1.0, 0.78), Color(0.10, 0.30, 0.50, 0.72), 0.9, fa + PI)
		elif kind == "lightning":
			var br_lt: String = str(p.get("branch", ""))
			if sin(_forge_clock * 9.0 + float(pi) * 3.1) > 0.86:
				var la: Vector2 = crown + Vector2(-9.0, -4.0)
				var lm: Vector2 = crown + Vector2(0.0, -8.5 + sin(idle_t * 19.0) * 3.0)
				var lb: Vector2 = crown + Vector2(9.0, -4.0)
				draw_line(la, lm, Color(0.76, 0.92, 1.0, 0.85), 1.4, true)
				draw_line(lm, lb, Color(0.95, 0.98, 1.0, 0.90), 1.2, true)
			if br_lt == "thunder_orb":
				var to_a: float = 0.68 + 0.28 * sin(idle_t * 4.2)
				draw_circle(crown + Vector2(0.0, -8.5), 4.0, Color(0.16, 0.14, 0.04, 0.70 * to_a))
				draw_circle(crown + Vector2(0.0, -8.5), 2.5, Color(1.0, 0.92, 0.44, to_a))
			elif br_lt == "chain_storm":
				var cs_a: float = idle_t * 2.3
				var cs_p: Vector2 = crown + Vector2(cos(cs_a) * 11.0, -6.0 + sin(cs_a) * 11.0 * PERSP_Y * 0.62)
				_draw_world_diamond(cs_p, 2.3, Color(0.78, 0.92, 1.0, 0.88), Color(0.12, 0.24, 0.48, 0.82), 0.9, cs_a)
		elif kind == "cannon" and in_wave:
			var em_a: float = 0.50 + 0.40 * sin(idle_t * 4.5)
			var br_i: String = str(p.get("branch", ""))
			if br_i == "siege_breaker":
				draw_circle(crown + Vector2(mirror * 6.0, -3.0), 3.4, Color(0.18, 0.06, 0.02, 0.72 * em_a))
				draw_circle(crown + Vector2(mirror * 6.0, -3.0), 2.4, Color(1.0, 0.42, 0.12, em_a))
			elif br_i == "cluster_bomb":
				draw_circle(crown + Vector2(mirror * 4.5, -4.0), 1.8, Color(1.0, 0.74, 0.24, em_a))
				draw_circle(crown + Vector2(mirror * 8.5, -1.8), 1.8, Color(1.0, 0.54, 0.16, em_a))
			else:
				draw_circle(crown + Vector2(mirror * 6.0, -3.0), 2.1, Color(1.0, 0.56, 0.16, em_a))
		elif kind == "archer" and in_wave:
			var br_a: String = str(p.get("branch", ""))
			if br_a == "sniper":
				var sn_a: float = 0.48 + 0.42 * sin(idle_t * 3.6)
				_draw_world_diamond(crown + Vector2(0.0, -6.5), 3.0, Color(1.0, 0.90, 0.42, sn_a), Color(0.18, 0.08, 0.02, 0.85 * sn_a), 0.9)
			elif br_a == "multishot":
				var ms_a: float = 0.46 + 0.40 * sin(idle_t * 5.2)
				draw_circle(crown + Vector2(-4.5, -5.0), 1.6, Color(0.84, 0.98, 0.52, ms_a))
				draw_circle(crown + Vector2(4.5, -5.0), 1.6, Color(0.84, 0.98, 0.52, ms_a))
		elif kind == "aura":
			var br_au: String = str(p.get("branch", ""))
			var au_a: float = 0.52 + 0.36 * sin(idle_t * 3.8)
			if br_au == "gold_totem":
				_draw_world_diamond(crown + Vector2(0.0, -8.0), 3.4, Color(1.0, 0.88, 0.34, au_a), Color(0.24, 0.12, 0.02, 0.88 * au_a), 1.0)
			elif br_au == "war_drum":
				_draw_world_ellipse_arc(crown + Vector2(0.0, -4.0), 8.5 + 2.0 * au_a, (8.5 + 2.0 * au_a) * PERSP_Y, Color(1.0, 0.44, 0.18, 0.65 * au_a), 1.5, 14)
		elif kind == "lunar_temple":
			var lt_a: float = 0.56 + 0.34 * sin(idle_t * 2.8)
			_draw_world_ellipse_arc(crown + Vector2(0.0, -9.0), 8.2, 8.2 * PERSP_Y, Color(0.92, 0.96, 1.0, 0.78 * lt_a), 1.6, 12, PI + 0.45, TAU - 0.45)
			_draw_world_diamond(crown + Vector2(0.0, -11.0 - 1.5 * lt_a), 2.8, Color(0.96, 0.98, 1.0, lt_a), Color(0.16, 0.20, 0.36, 0.85 * lt_a), 0.9)
		elif kind == "wither_altar":
			var wa_a: float = idle_t * 2.1
			var wa_p0: Vector2 = crown + Vector2(cos(wa_a) * 10.5, -7.0 + sin(wa_a) * 10.5 * PERSP_Y * 0.65)
			var wa_p1: Vector2 = crown + Vector2(cos(wa_a + PI) * 10.5, -7.0 + sin(wa_a + PI) * 10.5 * PERSP_Y * 0.65)
			_draw_world_diamond(wa_p0, 2.6, Color(0.72, 1.0, 0.38, 0.88), Color(0.14, 0.24, 0.06, 0.85), 0.9, wa_a)
			_draw_world_diamond(wa_p1, 2.5, Color(0.84, 0.48, 1.0, 0.86), Color(0.22, 0.06, 0.30, 0.85), 0.9, wa_a + PI)
		elif kind == "plague_doom":
			var pd_p: float = 0.55 + 0.35 * sin(idle_t * 2.9)
			_draw_world_ellipse_arc(crown + Vector2(0.0, -5.5), 11.2, 11.2 * PERSP_Y * 0.72, Color(0.56, 0.98, 0.26, 0.64 * pd_p), 1.5, 14)
			var pd_c: Vector2 = crown + Vector2(sin(idle_t * 2.4) * 4.2, -9.5 - pd_p * 2.5)
			_draw_world_diamond(pd_c, 2.7, Color(0.74, 1.0, 0.36, 0.90), Color(0.16, 0.28, 0.06, 0.88), 0.9, idle_t)
		elif kind == "frost_dragon":
			var fd_a: float = idle_t * 1.9
			for fd_i in range(2):
				var fd_ang: float = fd_a + float(fd_i) * PI
				var fd_pt: Vector2 = crown + Vector2(cos(fd_ang) * 11.0, -8.5 + sin(fd_ang) * 11.0 * PERSP_Y * 0.65)
				_draw_world_diamond(fd_pt, 2.8, Color(0.68, 0.96, 1.0, 0.90), Color(0.10, 0.28, 0.44, 0.88), 0.9, fd_ang)
		elif kind == "cryo_fortress":
			var cf_p: float = 0.52 + 0.38 * sin(idle_t * 2.4)
			_draw_world_ellipse_arc(crown + Vector2(0.0, -6.5), 9.6, 9.6 * PERSP_Y * 0.75, Color(0.62, 0.94, 1.0, 0.72 * cf_p), 1.6, 12, 0.25, PI - 0.25)
			_draw_world_ellipse_arc(crown + Vector2(0.0, -6.5), 9.6, 9.6 * PERSP_Y * 0.75, Color(0.62, 0.94, 1.0, 0.72 * cf_p), 1.6, 12, PI + 0.25, TAU - 0.25)
		elif kind == "storm_shrine":
			var ss_a: float = idle_t * 3.4
			var ss_p0: Vector2 = crown + Vector2(cos(ss_a) * 9.5, -9.0 + sin(ss_a) * 9.5 * PERSP_Y * 0.60)
			var ss_p1: Vector2 = crown + Vector2(cos(ss_a + PI) * 9.5, -9.0 + sin(ss_a + PI) * 9.5 * PERSP_Y * 0.60)
			draw_line(ss_p0, ss_p1, Color(0.64, 0.86, 1.0, 0.46 + 0.28 * sin(idle_t * 6.0)), 1.3)
			_draw_world_diamond(ss_p0, 2.5, Color(0.84, 0.94, 1.0, 0.92), Color(0.14, 0.24, 0.48, 0.86), 0.9, ss_a)
			_draw_world_diamond(ss_p1, 2.5, Color(1.0, 0.92, 0.46, 0.92), Color(0.24, 0.16, 0.04, 0.86), 0.9, ss_a + PI)
	_draw_bastion_trim(pi, p, pos, kind, kick, growth, sealed)
	if kick > 0.49 and cam_zoom > 0.54:
		var is_radial_cast: bool = RADIAL_CAST_KINDS.has(kind)
		var flash := 4 if WARM_FLASH_KINDS.has(kind) else 5
		var muzzle := (crown + Vector2(0.0, -10.0)) if is_radial_cast else (crown + facing * (22.0 if LONG_BARREL_KINDS.has(kind) else 17.0))
		var m_alpha: float = clampf((kick - 0.49) * 1.95, 0.0, 1.0)
		var cast_tint: Color = GameData.MYTHIC_TOWERS[kind].color if mythic else GameData.TOWERS[p.tower_id].color
		if is_radial_cast:
			var shock_r: float = lerpf(24.0, 38.0, 1.0 - m_alpha) * (1.16 if mythic else 1.0)
			_draw_world_ellipse_arc(pos + Vector2(0.0, 6.0), shock_r, shock_r * PERSP_Y, Color(cast_tint.lightened(0.2), 0.48 * m_alpha), 1.8, 22)
		else:
			_draw_world_ellipse(pos + Vector2(0.0, 4.0), 22.0, 22.0 * PERSP_Y, Color(cast_tint, 0.14 * m_alpha))
			if HEAVY_RECOIL_KINDS.has(kind):
				var recoil_r: float = lerpf(22.0, 34.0, 1.0 - m_alpha)
				_draw_world_ellipse_arc(pos + Vector2(0.0, 6.0), recoil_r, recoil_r * PERSP_Y, Color(0.16, 0.09, 0.05, 0.42 * m_alpha), 2.4, 20)
				var puff_c: Vector2 = muzzle - facing * lerpf(4.0, 14.0, 1.0 - m_alpha)
				draw_circle(puff_c + Vector2(0.0, -2.0), 4.5 + 3.5 * (1.0 - m_alpha), Color(0.92, 0.86, 0.74, 0.36 * m_alpha))
		_armory_part(flash, 4, Vector2(96,96), muzzle, Vector2.ONE * (0.20 + 0.11 * kick),
			0.0 if is_radial_cast else facing.angle(), Color(1,1,1, m_alpha))
		if chapter_tier >= 1:
			draw_circle(muzzle, 4.6 + 3.0 * kick, Color(0.12, 0.06, 0.03, 0.42 * m_alpha))
		if kind == "lunar_temple":
			draw_line(crown + Vector2(0.0, -34.0), crown, Color(1.0, 0.96, 0.82, 0.42 * m_alpha), 5.5 * kick, true)
			_draw_world_ellipse_arc(pos + Vector2(0.0, 6.0), 26.0 + 6.0 * (1.0 - m_alpha), (26.0 + 6.0 * (1.0 - m_alpha)) * PERSP_Y, Color(1.0, 0.96, 0.82, 0.52 * m_alpha), 1.8, 22)
			draw_arc(muzzle, 7.5 + 4.0 * kick, facing.angle() - 1.2, facing.angle() + 1.2, 10, Color(0.96, 0.92, 1.0, 0.85 * m_alpha), 2.4)
			draw_circle(muzzle, 2.8 + 2.5 * kick, Color(1.0, 0.98, 1.0, 0.78 * m_alpha))
		elif kind == "storm_shrine":
			draw_line(crown + Vector2(-13.0, -2.0), muzzle + Vector2(-3.0, 2.0), Color(0.76, 0.92, 1.0, 0.85 * m_alpha), 1.8, true)
			draw_line(crown + Vector2(13.0, -2.0), muzzle + Vector2(3.0, 2.0), Color(0.76, 0.92, 1.0, 0.85 * m_alpha), 1.8, true)
			_draw_world_diamond(muzzle, 5.5 + 3.2 * kick, Color(0.56, 0.72, 1.0, 0.86 * m_alpha), Color(0.10, 0.14, 0.34, 0.92 * m_alpha), 1.6)
		elif kind == "frost_dragon":
			var fd_l: Vector2 = muzzle + facing.rotated(-0.28) * (15.0 * kick)
			var fd_r: Vector2 = muzzle + facing.rotated(0.28) * (15.0 * kick)
			draw_line(muzzle, fd_l, Color(0.52, 0.95, 1.0, 0.78 * m_alpha), 2.0, true)
			draw_line(muzzle, fd_r, Color(0.52, 0.95, 1.0, 0.78 * m_alpha), 2.0, true)
			_draw_world_diamond(fd_l, 3.0, Color(0.86, 0.99, 1.0, 0.86 * m_alpha), Color(0.10, 0.30, 0.46, 0.85 * m_alpha), 1.0)
			_draw_world_diamond(fd_r, 3.0, Color(0.86, 0.99, 1.0, 0.86 * m_alpha), Color(0.10, 0.30, 0.46, 0.85 * m_alpha), 1.0)
			draw_arc(muzzle, 6.5 + 3.5 * kick, 0.0, TAU, 8, Color(0.45, 0.95, 1.0, 0.85 * m_alpha), 2.0)
			draw_circle(muzzle, 2.5 + 2.4 * kick, Color(0.86, 0.98, 1.0, 0.80 * m_alpha))
		elif kind == "plague_doom":
			var pd_perp: Vector2 = Vector2(-facing.y, facing.x)
			draw_circle(muzzle, 4.6 + 3.6 * kick, Color(0.14, 0.28, 0.06, 0.78 * m_alpha))
			draw_circle(muzzle, 3.2 + 2.8 * kick, Color(0.58, 0.98, 0.24, 0.86 * m_alpha))
			draw_circle(muzzle + pd_perp * 5.2 + Vector2(0.0, -3.5 * (1.0 - m_alpha)), 2.2 + 1.2 * kick, Color(0.76, 1.0, 0.42, 0.84 * m_alpha))
			draw_circle(muzzle - pd_perp * 4.8 + Vector2(0.0, -5.0 * (1.0 - m_alpha)), 1.8 + 1.0 * kick, Color(0.62, 0.96, 0.26, 0.80 * m_alpha))
		elif kind == "cryo_fortress":
			var cf_l: Vector2 = muzzle + facing.rotated(-0.34) * (11.5 * kick)
			var cf_r: Vector2 = muzzle + facing.rotated(0.34) * (11.5 * kick)
			draw_line(muzzle, cf_l, Color(0.12, 0.34, 0.52, 0.78 * m_alpha), 3.4, true)
			draw_line(muzzle, cf_r, Color(0.12, 0.34, 0.52, 0.78 * m_alpha), 3.4, true)
			draw_line(muzzle, cf_l, Color(0.84, 0.98, 1.0, 0.92 * m_alpha), 1.6, true)
			draw_line(muzzle, cf_r, Color(0.84, 0.98, 1.0, 0.92 * m_alpha), 1.6, true)
			_draw_world_diamond(muzzle, 6.0 + 3.2 * kick, Color(0.76, 0.96, 1.0, 0.90 * m_alpha), Color(0.16, 0.38, 0.54, 0.92 * m_alpha), 1.5, facing.angle())
		elif kind == "wither_altar":
			var wa_a: float = _forge_clock * 3.2
			draw_arc(muzzle, 7.6 + 3.8 * kick, wa_a, wa_a + PI * 1.15, 10, Color(0.18, 0.05, 0.28, 0.82 * m_alpha), 3.6)
			draw_arc(muzzle, 7.6 + 3.8 * kick, wa_a, wa_a + PI * 1.15, 10, Color(0.82, 0.44, 1.0, 0.90 * m_alpha), 2.0)
			_draw_world_diamond(muzzle, 4.2 + 2.2 * kick, Color(1.0, 0.86, 0.44, 0.90 * m_alpha), Color(0.24, 0.06, 0.34, 0.88 * m_alpha), 1.2, -wa_a)
		elif kind == "lightning":
			var l_br: String = str(p.get("branch", ""))
			if l_br == "thunder_orb":
				draw_line(muzzle, muzzle + Vector2(0.0, -18.0 * kick), Color(1.0, 0.95, 0.54, 0.90 * m_alpha), 2.2, true)
				_draw_world_diamond(muzzle, 4.8 + 2.4 * kick, Color(1.0, 0.94, 0.48, 0.92 * m_alpha), Color(0.24, 0.14, 0.04, 0.88 * m_alpha), 1.3)
			elif l_br == "chain_storm":
				var cs_a: float = _forge_clock * 5.2
				draw_arc(muzzle, 6.2 + 3.0 * kick, cs_a, cs_a + PI * 1.1, 8, Color(0.56, 0.86, 1.0, 0.88 * m_alpha), 2.2)
				draw_line(muzzle, muzzle + facing.rotated(-0.42) * (12.0 * kick), Color(0.76, 0.94, 1.0, 0.92 * m_alpha), 1.8, true)
				draw_line(muzzle, muzzle + facing.rotated(0.42) * (12.0 * kick), Color(0.76, 0.94, 1.0, 0.92 * m_alpha), 1.8, true)
				draw_circle(muzzle, 3.0 + 1.8 * kick, Color(0.92, 0.98, 1.0, 0.90 * m_alpha))
			else:
				draw_line(muzzle, muzzle + Vector2(-9.0, -7.0) * kick, Color(0.68, 0.88, 1.0, 0.90 * m_alpha), 1.8, true)
				draw_line(muzzle, muzzle + Vector2(9.0, -6.0) * kick, Color(0.68, 0.88, 1.0, 0.90 * m_alpha), 1.8, true)
				draw_circle(muzzle, 3.2 + 2.0 * kick, Color(0.84, 0.95, 1.0, 0.82 * m_alpha))
		elif kind == "frost":
			var f_br: String = str(p.get("branch", ""))
			_draw_world_diamond(muzzle, 4.4 + 2.6 * kick, Color(0.84, 0.98, 1.0, 0.90 * m_alpha), Color(0.10, 0.28, 0.46, 0.88 * m_alpha), 1.3, PI * 0.25)
			if f_br == "ice_lance":
				draw_line(muzzle, muzzle + facing * (12.0 * kick), Color(0.62, 0.96, 1.0, 0.86 * m_alpha), 2.0, true)
			elif f_br == "blizzard_spire":
				var bs_r: float = 6.8 + 3.4 * kick
				draw_arc(muzzle, bs_r, 0.0, TAU, 14, Color(0.56, 0.92, 1.0, 0.78 * m_alpha), 1.8)
				for bi_f in range(3):
					var b_ang: float = _forge_clock * 3.8 + float(bi_f) * (TAU / 3.0)
					draw_circle(muzzle + Vector2(cos(b_ang), sin(b_ang)) * bs_r, 1.8, Color(0.92, 0.99, 1.0, 0.90 * m_alpha))
		elif kind == "poison":
			var p_br: String = str(p.get("branch", ""))
			if p_br == "venom_lord":
				draw_line(muzzle, muzzle + facing * (11.0 * kick), Color(0.76, 0.42, 1.0, 0.90 * m_alpha), 2.2, true)
				_draw_world_diamond(muzzle + facing * (3.0 * kick), 4.0 + 1.8 * kick, Color(0.66, 1.0, 0.34, 0.92 * m_alpha), Color(0.24, 0.08, 0.34, 0.90 * m_alpha), 1.2, facing.angle())
			elif p_br == "plague_cloud":
				draw_circle(muzzle + Vector2(-4.0, -2.0), 4.8 + 2.2 * kick, Color(0.14, 0.28, 0.06, 0.74 * m_alpha))
				draw_circle(muzzle + Vector2(-4.0, -2.0), 3.4 + 1.6 * kick, Color(0.58, 0.96, 0.24, 0.80 * m_alpha))
				draw_circle(muzzle + Vector2(4.5, -1.5), 4.0 + 1.8 * kick, Color(0.14, 0.28, 0.06, 0.70 * m_alpha))
				draw_circle(muzzle + Vector2(4.5, -1.5), 2.8 + 1.3 * kick, Color(0.74, 1.0, 0.38, 0.82 * m_alpha))
				draw_circle(muzzle + Vector2(0.5, 3.0), 3.4 + 1.4 * kick, Color(0.68, 0.98, 0.30, 0.72 * m_alpha))
			else:
				draw_circle(muzzle + Vector2(-3.0, -1.5), 4.0 + 1.8 * kick, Color(0.12, 0.24, 0.06, 0.80 * m_alpha))
				draw_circle(muzzle + Vector2(-3.0, -1.5), 2.6 + 1.4 * kick, Color(0.64, 0.98, 0.28, 0.86 * m_alpha))
				draw_circle(muzzle + Vector2(4.0, 1.5), 3.0 + 1.2 * kick, Color(0.12, 0.24, 0.06, 0.78 * m_alpha))
				draw_circle(muzzle + Vector2(4.0, 1.5), 1.9 + 1.0 * kick, Color(0.72, 1.0, 0.40, 0.84 * m_alpha))
		elif kind == "archer":
			var a_br: String = str(p.get("branch", ""))
			if a_br == "sniper":
				var sn_end: Vector2 = muzzle + facing * (13.0 * kick)
				draw_line(muzzle, sn_end, Color(0.18, 0.09, 0.03, 0.72 * m_alpha), 4.2, true)
				draw_line(muzzle, sn_end, Color(1.0, 0.92, 0.44, 0.90 * m_alpha), 2.4, true)
				_draw_world_diamond(muzzle + facing * (4.0 * kick), 3.6 + 2.0 * kick, Color(1.0, 0.96, 0.72, 0.92 * m_alpha), Color(0.20, 0.12, 0.04, 0.80 * m_alpha), 1.1, facing.angle())
			elif a_br == "multishot":
				for mf_i in range(-1, 2):
					var mf_dir: Vector2 = facing.rotated(float(mf_i) * 0.28)
					var mf_end: Vector2 = muzzle + mf_dir * (9.5 * kick)
					draw_line(muzzle, mf_end, Color(0.10, 0.18, 0.06, 0.68 * m_alpha), 3.4, true)
					draw_line(muzzle, mf_end, Color(0.56, 1.0, 0.54, 0.85 * m_alpha), 1.8, true)
			else:
				draw_circle(muzzle, 2.4 + 3.0 * kick, Color(1.0, 0.90, 0.58, 0.72 * m_alpha))
		elif kind == "cannon":
			var c_br: String = str(p.get("branch", ""))
			if c_br == "siege_breaker":
				var sb_c: Vector2 = muzzle + facing * (4.0 * kick)
				draw_arc(sb_c, 6.5 + 4.5 * kick, facing.angle() - 0.85, facing.angle() + 0.85, 8, Color(0.22, 0.07, 0.02, 0.78 * m_alpha), 4.0)
				draw_arc(sb_c, 6.5 + 4.5 * kick, facing.angle() - 0.85, facing.angle() + 0.85, 8, Color(1.0, 0.62, 0.24, 0.90 * m_alpha), 2.4)
				for sb_i in range(-1, 2, 2):
					var sb_dir: Vector2 = facing.rotated(float(sb_i) * 0.42)
					draw_line(muzzle, muzzle + sb_dir * (10.0 * kick), Color(1.0, 0.78, 0.34, 0.82 * m_alpha), 1.6, true)
				_draw_world_diamond(muzzle + facing * (2.5 * kick), 4.0 + 2.2 * kick, Color(1.0, 0.88, 0.48, 0.90 * m_alpha), Color(0.24, 0.08, 0.02, 0.80 * m_alpha), 1.1, facing.angle())
			elif c_br == "cluster_bomb":
				var c_perp: Vector2 = Vector2(-facing.y, facing.x)
				for cb_i in range(-1, 2):
					var cb_pt: Vector2 = muzzle + c_perp * (float(cb_i) * 4.2) + facing * ((4.8 - absf(float(cb_i)) * 1.4) * kick)
					draw_circle(cb_pt, 3.2 + 1.4 * kick, Color(0.20, 0.08, 0.02, 0.76 * m_alpha))
					draw_circle(cb_pt, 2.2 + 1.2 * kick, Color(1.0, 0.76 if cb_i == 0 else 0.58, 0.26, 0.92 * m_alpha))
			else:
				draw_circle(muzzle, 3.0 + 3.8 * kick, Color(1.0, 0.78, 0.36, 0.76 * m_alpha))
		elif kind == "aura":
			var au_br: String = str(p.get("branch", ""))
			if au_br == "war_drum":
				var wd_r: float = 8.5 + 4.5 * kick
				_draw_world_ellipse_arc(muzzle + Vector2(0.0, 2.0), wd_r, wd_r * PERSP_Y, Color(0.22, 0.06, 0.02, 0.72 * m_alpha), 3.2, 14)
				_draw_world_ellipse_arc(muzzle + Vector2(0.0, 2.0), wd_r, wd_r * PERSP_Y, Color(1.0, 0.48, 0.18, 0.90 * m_alpha), 1.8, 14)
				_draw_world_ellipse_arc(muzzle + Vector2(0.0, 2.0), wd_r + 3.5, (wd_r + 3.5) * PERSP_Y, Color(1.0, 0.76, 0.34, 0.78 * m_alpha), 1.5, 10, -0.45, 0.45)
				_draw_world_ellipse_arc(muzzle + Vector2(0.0, 2.0), wd_r + 3.5, (wd_r + 3.5) * PERSP_Y, Color(1.0, 0.76, 0.34, 0.78 * m_alpha), 1.5, 10, PI - 0.45, PI + 0.45)
				_draw_world_diamond(muzzle, 3.8 + 1.8 * kick, Color(1.0, 0.88, 0.42, 0.92 * m_alpha), Color(0.26, 0.08, 0.02, 0.85 * m_alpha), 1.1)
			elif au_br == "gold_totem":
				var ray_l: float = 6.5 + 4.5 * kick
				draw_line(muzzle + Vector2(-ray_l, 0.0), muzzle + Vector2(ray_l, 0.0), Color(1.0, 0.92, 0.44, 0.88 * m_alpha), 1.8, true)
				draw_line(muzzle + Vector2(0.0, -ray_l), muzzle + Vector2(0.0, ray_l), Color(1.0, 0.92, 0.44, 0.88 * m_alpha), 1.8, true)
				for gt_i in range(4):
					var gt_a: float = float(gt_i) * (PI * 0.5) + PI * 0.25 + (1.0 - m_alpha) * 0.9
					var gt_p: Vector2 = muzzle + Vector2(cos(gt_a) * (ray_l + 2.5), sin(gt_a) * (ray_l + 2.5) * PERSP_Y)
					draw_circle(gt_p, 1.8, Color(1.0, 0.94, 0.58, 0.86 * m_alpha))
				_draw_world_diamond(muzzle, 4.0 + 1.8 * kick, Color(1.0, 0.96, 0.68, 0.94 * m_alpha), Color(0.24, 0.12, 0.02, 0.88 * m_alpha), 1.1)
			else:
				_draw_world_ellipse_arc(muzzle + Vector2(0.0, 2.0), 7.5 + 3.8 * kick, (7.5 + 3.8 * kick) * PERSP_Y, Color(1.0, 0.88, 0.36, 0.82 * m_alpha), 1.8, 14)
		else:
			draw_circle(muzzle, 2.6 + 3.5 * kick, Color(1.0, 0.86, 0.55, 0.65 * kick))

func _draw_forge_shot(shot: Dictionary, col: int) -> void:
	var pos: Vector2 = shot.pos
	var start_p: Vector2 = shot.start
	var tpos: Vector2 = shot.tpos
	var dir := pos.direction_to(tpos)
	var dist_traveled: float = pos.distance_to(start_p)
	var span := minf(30.0, dist_traveled)
	var tail := pos - dir * span
	var total_d: float = maxf(1.0, tpos.distance_to(start_p))
	var u: float = clampf(dist_traveled / total_d, 0.0, 1.0)
	var u_tail: float = clampf((dist_traveled - span) / total_d, 0.0, 1.0)
	var s_br: String = str(shot.get("branch", ""))
	var loft_max: float = (34.0 if s_br == "siege_breaker" else 26.0) if col == 3 else (14.0 if col == 2 else (10.0 if col == 0 else (3.5 if s_br == "ice_lance" else 6.0)))
	var arc_h: float = 4.0 * u * (1.0 - u) * loft_max
	var tail_h: float = 4.0 * u_tail * (1.0 - u_tail) * loft_max
	var loft_pos: Vector2 = pos - Vector2(0.0, arc_h)
	var loft_tail: Vector2 = tail - Vector2(0.0, tail_h)
	var alt_k: float = sin(u * PI)
	var sh_rx: float = ((9.2 if s_br == "siege_breaker" else 7.5) if col == 3 else 5.2) * (1.0 - 0.24 * alt_k)
	_draw_world_ellipse(pos + Vector2(0.0, 6.0), sh_rx, sh_rx * PERSP_Y, Color(0.08, 0.05, 0.09, 0.26 * (1.0 - 0.35 * alt_k)))
	var tint: Color = shot.col
	var aim_dir: Vector2 = (loft_pos - loft_tail).normalized() if loft_pos.distance_squared_to(loft_tail) > 0.25 else dir
	var aim_perp: Vector2 = Vector2(-aim_dir.y, aim_dir.x)
	var is_sniper_tr: bool = (col == 0 and (s_br == "sniper" or bool(shot.get("crit", false))))
	if is_sniper_tr:
		draw_line(loft_tail, loft_pos, Color(0.18, 0.10, 0.04, 0.65), 6.2)
		draw_line(loft_tail, loft_pos, Color(1.0, 0.88, 0.34, 0.92), 3.0)
		draw_line(loft_tail.lerp(loft_pos, 0.45), loft_pos, Color(1.0, 0.99, 0.90, 0.96), 1.6)
		if s_br == "sniper":
			_scratch_tri[0] = loft_pos + aim_dir * 8.0
			_scratch_tri[1] = loft_pos - aim_dir * 3.0 + aim_perp * 3.8
			_scratch_tri[2] = loft_pos - aim_dir * 3.0 - aim_perp * 3.8
			draw_colored_polygon(_scratch_tri, Color(1.0, 0.94, 0.56, 0.94))
			draw_line(loft_tail + aim_perp * 3.2, loft_tail + aim_dir * 5.0, Color(1.0, 0.84, 0.28, 0.88), 1.6)
			draw_line(loft_tail - aim_perp * 3.2, loft_tail + aim_dir * 5.0, Color(1.0, 0.84, 0.28, 0.88), 1.6)
	elif col == 0 and s_br == "multishot":
		draw_line(loft_tail, loft_pos, Color(0.08, 0.16, 0.06, 0.56), 5.4)
		draw_line(loft_tail, loft_pos, Color(0.38, 0.96, 0.56, 0.86), 2.6)
		draw_line(loft_tail.lerp(loft_pos, 0.45), loft_pos, Color(0.92, 1.0, 0.88, 0.92), 1.3)
	else:
		draw_line(loft_tail, loft_pos, Color(0.14, 0.08, 0.05, 0.34), 6.4)
		draw_line(loft_tail, loft_pos, Color(tint, 0.48), 4.6)
		draw_line(loft_tail.lerp(loft_pos, 0.38), loft_pos, Color(1.0,0.98,0.89,0.82), 2.0)
	if col == 3:
		for si_p in range(3):
			var tf: float = 0.22 + float(si_p) * 0.28
			var sp_pt: Vector2 = loft_pos.lerp(loft_tail, tf)
			var pr: float = (3.4 if s_br == "siege_breaker" else 2.6) + float(si_p) * 1.4
			draw_circle(sp_pt, pr + 1.0, Color(0.16, 0.12, 0.09, 0.24 * (1.0 - tf * 0.6)))
			draw_circle(sp_pt, pr, Color(1.0, 0.62, 0.22, 0.55 * (1.0 - tf * 0.5)) if s_br == "siege_breaker" else Color(0.92, 0.88, 0.78, 0.44 * (1.0 - tf * 0.5)))
		if s_br == "siege_breaker":
			draw_circle(loft_pos, 7.6, Color(1.0, 0.44, 0.12, 0.38))
		elif s_br == "cluster_bomb":
			for cb_i in range(2):
				var cb_s: float = -1.0 if cb_i == 0 else 1.0
				var b_pt: Vector2 = loft_pos - aim_dir * 4.5 + aim_perp * (cb_s * 6.5)
				draw_circle(b_pt, 3.6, Color(0.16, 0.10, 0.06, 0.88))
				draw_circle(b_pt, 2.3, Color(1.0, 0.68, 0.24, 0.92))
		if bool(shot.get("crit", false)):
			draw_circle(loft_pos.lerp(loft_tail, 0.18), 3.6, Color(1.0, 0.62, 0.16, 0.78))
	elif col == 1:
		if s_br == "ice_lance":
			_scratch_tri[0] = loft_pos + aim_dir * 10.5
			_scratch_tri[1] = loft_pos - aim_dir * 4.5 + aim_perp * 3.6
			_scratch_tri[2] = loft_pos - aim_dir * 4.5 - aim_perp * 3.6
			draw_colored_polygon(_scratch_tri, Color(0.76, 0.97, 1.0, 0.94))
			draw_polyline(_scratch_tri, Color(0.10, 0.38, 0.62, 0.90), 1.4, true)
		elif s_br == "blizzard_spire":
			draw_circle(loft_pos, 8.8, Color(0.64, 0.94, 1.0, 0.26))
			for sf_i in range(3):
				var sf_a: float = _pulse_t * 5.2 + float(sf_i) * (TAU / 3.0)
				_draw_world_diamond(loft_pos + Vector2(cos(sf_a), sin(sf_a)) * 7.2, 2.4, Color(0.92, 0.99, 1.0, 0.92), Color(0.14, 0.46, 0.72, 0.80), 0.9, sf_a)
		for si_f in range(2):
			var tf_f: float = 0.28 + float(si_f) * 0.34
			var fp_pt: Vector2 = loft_pos.lerp(loft_tail, tf_f)
			_draw_world_diamond(fp_pt, 3.2 - float(si_f) * 0.7, Color(0.86, 0.98, 1.0, 0.88), Color(0.14, 0.48, 0.72, 0.72), 1.0, _pulse_t * 3.0 + float(si_f))
	elif col == 2:
		if s_br == "plague_cloud":
			var pc_r: float = 7.4 + 1.6 * sin(_pulse_t * 9.0)
			draw_circle(loft_pos, pc_r, Color(0.46, 0.92, 0.20, 0.24))
			draw_arc(loft_pos, pc_r, 0.0, TAU, 16, Color(0.68, 0.98, 0.32, 0.72), 1.4)
		elif s_br == "venom_lord":
			_scratch_tri[0] = loft_pos + aim_dir * 8.2
			_scratch_tri[1] = loft_pos - aim_dir * 3.5 + aim_perp * 3.6
			_scratch_tri[2] = loft_pos - aim_dir * 3.5 - aim_perp * 3.6
			draw_colored_polygon(_scratch_tri, Color(0.42, 0.96, 0.26, 0.92))
		for si_v in range(2):
			var tf_v: float = 0.26 + float(si_v) * 0.34
			var vp_pt: Vector2 = loft_pos.lerp(loft_tail, tf_v) + Vector2(0.0, 2.2 + float(si_v) * 1.5)
			draw_circle(vp_pt, 3.1 - float(si_v) * 0.6, Color(0.12, 0.24, 0.06, 0.68))
			draw_circle(vp_pt, 2.1 - float(si_v) * 0.5, Color(0.64, 0.98, 0.28, 0.86))
	var shot_scale := (0.295 if s_br == "siege_breaker" else 0.23) if col == 3 else (0.274 if col == 0 else 0.23)
	var aim_ang: float = (loft_pos - loft_tail).angle() if loft_pos.distance_squared_to(loft_tail) > 0.25 else dir.angle()
	_armory_part(col, 4, Vector2(96,96), loft_pos, Vector2.ONE * shot_scale, aim_ang, Color.WHITE)

# Two banks of 3 chapter illustrations by 4 rows, at 160 px per illustration.
# Rows 0/1: landscape; 2/3: crest/sigil; 4/5: cottage/accent; 6/7: gate/prop.
func _relic_tile(col: int, row: int) -> Rect2:
	return Rect2(160 * (col + (3 if row >= 4 else 0)), 160 * (row % 4), 160, 160)

# At overview zoom the map exposes a large strip of unused ground. Four
# textured quads share the lobby skyline. Use a centred crop, not a stretch;
# blend only the inner edges so paving never shows through the clouds.
func _draw_far_scenery(vis_tl: Vector2, vis_br: Vector2) -> void:
	var blend := smoothstep(0.0, 0.32, 0.72 - cam_zoom)
	if blend <= 0.0:
		return
	var width := vis_br.x - vis_tl.x
	var y := 642.0 + chapter_tier * 96.0
	if vis_tl.y < -1.0:
		var half_w := clampf(width * 45.5 / -vis_tl.y, 132.0, 476.0)
		var split := vis_tl.y * 0.26
		var tint := Color(0.85,0.88,0.95,blend)
		_horizon_band(Rect2(vis_tl.x,vis_tl.y,width,split-vis_tl.y),
			Rect2(480-half_w,y,half_w*2,67), tint, tint)
		_horizon_band(Rect2(vis_tl.x,split,width,-split),
			Rect2(480-half_w,y+67,half_w*2,24), tint, Color(tint,0))
	if vis_br.y > world_h + 1.0:
		var half_w := clampf(width * 23.0 / (vis_br.y-world_h), 165.0, 476.0)
		var split := lerpf(world_h, vis_br.y, 0.40)
		var tint := Color(0.57,0.72,0.85,blend)
		_horizon_band(Rect2(vis_tl.x,world_h,width,split-world_h),
			Rect2(480-half_w,y+45,half_w*2,18), Color(tint,0), tint)
		_horizon_band(Rect2(vis_tl.x,split,width,vis_br.y-split),
			Rect2(480-half_w,y+63,half_w*2,28), tint, tint)

func _horizon_band(area: Rect2, source: Rect2, top: Color, bottom: Color) -> void:
	var a := area.position
	var b := area.end
	_scratch_quad[0] = a
	_scratch_quad[1] = Vector2(b.x, a.y)
	_scratch_quad[2] = b
	_scratch_quad[3] = Vector2(a.x, b.y)
	var uv0 := source.position / RELIQUARY.get_size()
	var uv1 := source.end / RELIQUARY.get_size()
	_scratch_uvs[0] = uv0
	_scratch_uvs[1] = Vector2(uv1.x, uv0.y)
	_scratch_uvs[2] = uv1
	_scratch_uvs[3] = Vector2(uv0.x, uv1.y)
	_scratch_cols4[0] = top
	_scratch_cols4[1] = top
	_scratch_cols4[2] = bottom
	_scratch_cols4[3] = bottom
	draw_polygon(_scratch_quad, _scratch_cols4, _scratch_uvs, RELIQUARY)

# Every scene has one landmark off the route. Keep the centre of the lower
# edge quiet for the ward/forecast. No trees or marks hide build pads.
func _draw_heraldry(cull: Rect2) -> void:
	for ring in loop_rects:
		if ring.size.y < 300.0 or not ring.intersects(cull):
			continue
		var center := ring.get_center()
		var dest := Rect2(center - Vector2(125,94), Vector2(250,188))
		var stamp := _relic_tile(chapter_tier, 2)
		draw_texture_rect_region(RELIQUARY, Rect2(dest.position + Vector2(0,2), dest.size),
			stamp, Color(STAMP_EDGE[chapter_tier], 0.26))
		draw_texture_rect_region(RELIQUARY, dest, stamp, Color(STAMP_INK[chapter_tier], 0.38))
		for i in 5:
			var rnd := _det_hash(i, int(ring.position.x), 28)
			var t := (float(i) + 0.20 + 0.64 * rnd) / 5.0
			var x := lerpf(ring.position.x, ring.end.x, t)
			var span := 74.0 + 55.0 * rnd
			var above := Vector2(x, ring.position.y - 124.0 - 9.0 * rnd)
			var below := Vector2(x + 46.0 - 73.0 * rnd, ring.end.y + 137.0)
			_draw_grove(above, span, 5 if i % 2 == 1 else int(i == 2), cull)
			if i != 2:
				_draw_grove(below, 178.0 - span * 0.73, 5 if i % 2 == 0 else int(i == 1), cull)
	for side in 2:
		var edge := 40.0 if side == 0 else world_w - 40.0
		for i in 6:
			var jitter := _det_hash(i, side, 61)
			var point := Vector2(edge + 64.0 * (jitter - 0.5), 38.0 + i * 126.0 + 26.0 * jitter)
			if i == 2 and side == 1:
				_draw_grove(point, 139.0, 4, cull)
			elif (i + side) % 3 == 1:
				_draw_grove(point, 82.0 + 20.0 * jitter, 5, cull)
			else:
				_draw_grove(point, 172.0 - jitter * 63.0, (side + i) % 2, cull)

func _draw_grove(center: Vector2, span: float, variant: int, cull: Rect2) -> void:
	if not cull.has_point(center):
		return
	var sh_rx: float = span * 0.34
	_draw_world_ellipse(center + Vector2(0.0, span * 0.24), sh_rx, sh_rx * PERSP_Y, Color(0.11, 0.07, 0.04, 0.24))
	var patch := Rect2(center - Vector2.ONE * span * 0.5, Vector2.ONE * span)
	draw_texture_rect_region(RELIQUARY, patch, _relic_tile(chapter_tier, variant), Color(0.90,0.97,0.94,0.86))

func _draw_boss_sigil(en: Dictionary, center: Vector2, pulse: float) -> void:
	var is_xp_b: bool = bool(en.get("xp_boss", false))
	var is_bounty_b: bool = bool(en.get("bounty_boss", false))
	var eid_s: String = str(en.id)
	var ice: bool = eid_s == "frost_wyrm" or eid_s == "lich_lord" or is_xp_b
	var astral: bool = eid_s == "void_reaper" or eid_s == "dreadlord"
	var fel: bool = eid_s == "pit_lord"
	var magma: bool = eid_s == "magma_titan"
	var col := 2 if is_bounty_b else (1 if (ice or astral) else 0)
	var radius := 46.0 + pulse * 1.6
	var extent := Vector2(radius, radius * PERSP_Y)
	var stamp := _relic_tile(col, 3)
	var stamp_tint := Color(1.0, 1.0, 1.0, 0.84)
	if eid_s == "dreadlord":
		stamp_tint = Color(0.95, 0.56, 1.0, 0.86)
	elif eid_s == "void_reaper":
		stamp_tint = Color(0.80, 0.62, 1.0, 0.88)
	elif fel:
		stamp_tint = Color(0.68, 1.0, 0.66, 0.86)
	elif magma:
		stamp_tint = Color(1.0, 0.66, 0.42, 0.88)
	draw_texture_rect_region(RELIQUARY, Rect2(center - extent, extent * 2.0), stamp, stamp_tint)
	if not is_xp_b and not is_bounty_b:
		if eid_s == "dreadlord":
			var dl_a: float = _pulse_t * 1.35
			var dl_r: float = 36.0 + pulse * 1.2
			_draw_world_ellipse_arc(center, dl_r, dl_r * PERSP_Y, Color(0.24, 0.04, 0.22, 0.72), 3.6, 24, dl_a, dl_a + PI * 0.82)
			_draw_world_ellipse_arc(center, dl_r, dl_r * PERSP_Y, Color(0.92, 0.34, 0.98, 0.86), 1.8, 24, dl_a, dl_a + PI * 0.82)
			_draw_world_ellipse_arc(center, dl_r, dl_r * PERSP_Y, Color(0.92, 0.22, 0.48, 0.82), 1.8, 24, dl_a + PI, dl_a + PI * 1.82)
		elif fel:
			var pl_r: float = 38.0 + pulse * 1.4
			_draw_world_ellipse_arc(center, pl_r, pl_r * PERSP_Y, Color(0.08, 0.20, 0.06, 0.78), 3.8, 28)
			_draw_world_ellipse_arc(center, pl_r, pl_r * PERSP_Y, Color(0.42, 0.98, 0.44, 0.82), 1.8, 28)
			for pli in range(4):
				var pla: float = _pulse_t * 0.85 + float(pli) * (PI * 0.5)
				var plp: Vector2 = center + Vector2(cos(pla) * pl_r, sin(pla) * pl_r * PERSP_Y)
				_draw_world_diamond(plp, 3.8, Color(0.56, 1.0, 0.48), Color(0.10, 0.26, 0.08, 0.92), 1.1, pla)
		elif magma:
			var mt_r: float = 38.0 + pulse * 1.3
			_draw_world_ellipse(center, mt_r * 0.82, mt_r * 0.82 * PERSP_Y, Color(0.95, 0.34, 0.08, 0.14 + 0.05 * pulse))
			_draw_world_ellipse_arc(center, mt_r, mt_r * PERSP_Y, Color(0.22, 0.06, 0.02, 0.80), 4.0, 28)
			_draw_world_ellipse_arc(center, mt_r, mt_r * PERSP_Y, Color(1.0, 0.48, 0.14, 0.88), 2.0, 28)
			for mti in range(4):
				var mta: float = -_pulse_t * 0.65 + float(mti) * (PI * 0.5) + 0.38
				var mtp: Vector2 = center + Vector2(cos(mta) * mt_r, sin(mta) * mt_r * PERSP_Y)
				_draw_world_diamond(mtp, 4.0, Color(1.0, 0.76, 0.24), Color(0.28, 0.06, 0.02, 0.92), 1.2, mta)
		elif eid_s == "void_reaper":
			var vr_a: float = _pulse_t * 1.55
			var vr_r1: float = 39.0 + pulse * 1.2
			var vr_r2: float = 30.0
			_draw_world_ellipse_arc(center, vr_r1, vr_r1 * PERSP_Y, Color(0.14, 0.05, 0.28, 0.76), 3.6, 28, vr_a, vr_a + PI * 1.15)
			_draw_world_ellipse_arc(center, vr_r1, vr_r1 * PERSP_Y, Color(0.72, 0.46, 1.0, 0.90), 1.9, 28, vr_a, vr_a + PI * 1.15)
			_draw_world_ellipse_arc(center, vr_r2, vr_r2 * PERSP_Y, Color(0.42, 0.92, 1.0, 0.78), 1.6, 24, -vr_a * 1.2, -vr_a * 1.2 + PI * 1.25)
			for vri in range(2):
				var vra: float = vr_a + float(vri) * PI
				var vrp: Vector2 = center + Vector2(cos(vra) * vr_r1, sin(vra) * vr_r1 * PERSP_Y)
				_draw_world_diamond(vrp, 4.0, Color(0.84, 0.72, 1.0), Color(0.16, 0.06, 0.30, 0.94), 1.1, vra)
	if bool(en.get("dual_affix", false)):
		var da_r: float = radius + 6.5
		var da_a: float = -_pulse_t * 1.45
		_draw_world_ellipse_arc(center, da_r, da_r * PERSP_Y, Color(0.14, 0.06, 0.02, 0.78), 3.6, 28, da_a, da_a + PI * 0.78)
		_draw_world_ellipse_arc(center, da_r, da_r * PERSP_Y, Color(1.0, 0.78, 0.28, 0.90), 1.9, 28, da_a, da_a + PI * 0.78)
		_draw_world_ellipse_arc(center, da_r, da_r * PERSP_Y, Color(0.14, 0.06, 0.02, 0.78), 3.6, 28, da_a + PI, da_a + PI * 1.78)
		_draw_world_ellipse_arc(center, da_r, da_r * PERSP_Y, Color(1.0, 0.44, 0.24, 0.88), 1.9, 28, da_a + PI, da_a + PI * 1.78)
		for dc_i in range(2):
			var dc_ang: float = da_a + float(dc_i) * PI
			var dc_p: Vector2 = center + Vector2(cos(dc_ang) * da_r, sin(dc_ang) * da_r * PERSP_Y)
			_draw_world_diamond(dc_p, 4.4, Color(1.0, 0.88, 0.42, 0.95), Color(0.14, 0.06, 0.02, 0.92), 1.3, dc_ang)
	var sp_fx: float = float(en.get("spawn_fx_t", 0.0))
	if sp_fx > 0.0:
		var sp_a: float = clampf(sp_fx / 0.65, 0.0, 1.0)
		var sp_col: Color = Color(1.0, 0.86, 0.30, sp_a) if is_bounty_b else (Color(0.88, 0.34, 1.0, sp_a) if eid_s == "dreadlord" else (Color(0.42, 0.98, 0.44, sp_a) if fel else (Color(1.0, 0.44, 0.16, sp_a) if magma else (Color(0.70, 0.48, 1.0, sp_a) if eid_s == "void_reaper" else (Color(0.46, 0.94, 1.0, sp_a) if ice else Color(1.0, 0.42, 0.24, sp_a))))))
		var pil_h: float = lerpf(42.0, 96.0, sp_a)
		draw_line(center + Vector2(0.0, 4.0), center + Vector2(0.0, -pil_h), Color(0.14, 0.07, 0.03, 0.52 * sp_a), 14.0 * sp_a)
		draw_line(center + Vector2(0.0, 4.0), center + Vector2(0.0, -pil_h), Color(sp_col.r, sp_col.g, sp_col.b, 0.56 * sp_a), 8.0 * sp_a)
		var seal_r: float = lerpf(62.0, 32.0, sp_a)
		var seal_ang: float = -_pulse_t * 5.2
		_draw_world_ellipse_arc(center, seal_r, seal_r * PERSP_Y, Color(0.14, 0.06, 0.02, 0.72 * sp_a), 4.0, 28, seal_ang, seal_ang + PI * 1.35)
		_draw_world_ellipse_arc(center, seal_r, seal_r * PERSP_Y, sp_col, 2.2, 28, seal_ang, seal_ang + PI * 1.35)
	if is_xp_b:
		var xp_p: float = 0.5 + 0.5 * sin(_pulse_t * 4.8)
		var rx_xp: float = 34.0 + 3.5 * xp_p
		_draw_world_ellipse(center, rx_xp, rx_xp * PERSP_Y, Color(0.28, 0.86, 1.0, 0.16 + 0.08 * xp_p))
		_draw_world_ellipse_arc(center, rx_xp, rx_xp * PERSP_Y, Color(0.06, 0.18, 0.28, 0.72), 4.0, 32)
		_draw_world_ellipse_arc(center, rx_xp, rx_xp * PERSP_Y, Color(0.58, 0.96, 1.0, 0.86), 2.2, 32)
		for xi in range(3):
			var x_ang: float = _pulse_t * 1.1 + float(xi) * (TAU / 3.0)
			var x_pt: Vector2 = center + Vector2(cos(x_ang) * rx_xp, sin(x_ang) * (rx_xp * PERSP_Y))
			_draw_world_diamond(x_pt, 4.0, Color(0.76, 0.98, 1.0), Color(0.08, 0.24, 0.36, 0.92), 1.1, x_ang)
		for xri in range(2):
			var x_ph: float = fposmod(_pulse_t * 1.05 + float(xri) * 0.5, 1.0)
			var x_rp: Vector2 = center + Vector2(sin(_pulse_t * 2.4 + float(xri) * 3.1) * 14.0, -4.0 - x_ph * 30.0)
			draw_circle(x_rp, 2.2 * (1.0 - x_ph * 0.4), Color(0.64, 0.98, 1.0, sin(x_ph * PI) * 0.88))
	elif is_bounty_b:
		var bn_p: float = 0.5 + 0.5 * sin(_pulse_t * 4.2)
		var rx_bn: float = 36.0 + 3.0 * bn_p
		_draw_world_ellipse(center, rx_bn, rx_bn * PERSP_Y, Color(1.0, 0.78, 0.22, 0.14 + 0.07 * bn_p))
		_draw_world_ellipse_arc(center, rx_bn, rx_bn * PERSP_Y, Color(0.24, 0.12, 0.03, 0.72), 4.0, 32)
		_draw_world_ellipse_arc(center, rx_bn, rx_bn * PERSP_Y, Color(1.0, 0.88, 0.36, 0.88), 2.2, 32)
		for bi in range(4):
			var b_ang: float = -_pulse_t * 0.9 + float(bi) * (PI * 0.5)
			var b_pt: Vector2 = center + Vector2(cos(b_ang) * rx_bn, sin(b_ang) * (rx_bn * PERSP_Y))
			_draw_world_diamond(b_pt, 4.2, Color(1.0, 0.92, 0.44), Color(0.32, 0.16, 0.04, 0.92), 1.1, b_ang)
		for bri in range(2):
			var b_ph: float = fposmod(_pulse_t * 1.15 + float(bri) * 0.5, 1.0)
			var b_rp: Vector2 = center + Vector2(cos(_pulse_t * 2.2 + float(bri) * 3.1) * 15.0, -4.0 - b_ph * 30.0)
			draw_circle(b_rp, 2.3 * (1.0 - b_ph * 0.4), Color(1.0, 0.90, 0.36, sin(b_ph * PI) * 0.88))
	if not is_xp_b and not is_bounty_b and in_wave and _boss_overtime_ticks > 0:
		var ot_lvl: int = mini(4, _boss_overtime_ticks)
		var ot_p: float = 0.5 + 0.5 * sin(_pulse_t * (8.5 + float(ot_lvl) * 1.4))
		var ot_rx: float = 41.0 + float(ot_lvl) * 1.8 + 3.2 * ot_p
		_draw_world_ellipse_arc(center, ot_rx, ot_rx * PERSP_Y, Color(0.18, 0.03, 0.02, 0.82), 4.8, 32)
		_draw_world_ellipse_arc(center, ot_rx, ot_rx * PERSP_Y, Color(1.0, 0.22, 0.14, 0.76 + 0.24 * ot_p), 2.6, 32)
		var ot_nodes: int = mini(6, 2 + _boss_overtime_ticks)
		for oti in range(ot_nodes):
			var ot_a: float = _pulse_t * (2.4 + float(ot_lvl) * 0.45) + float(oti) * (TAU / float(ot_nodes))
			var ot_pt: Vector2 = center + Vector2(cos(ot_a) * ot_rx, sin(ot_a) * (ot_rx * PERSP_Y))
			_draw_world_diamond(ot_pt, 3.8 + float(ot_lvl) * 0.35, Color(1.0, 0.42, 0.20), Color(0.20, 0.02, 0.02, 0.92), 1.0, ot_a)
	var hp_ratio_b: float = float(en.get("hp", 1.0)) / maxf(1.0, float(en.get("max_hp", 1.0)))
	if not is_xp_b and not is_bounty_b and hp_ratio_b < 0.35:
		var rage_p: float = 0.5 + 0.5 * sin(_pulse_t * 7.2)
		var rage_rx: float = 33.0 + 3.0 * rage_p
		_draw_world_ellipse_arc(center, rage_rx, rage_rx * PERSP_Y, Color(0.16, 0.04, 0.02, 0.72), 4.4, 32)
		_draw_world_ellipse_arc(center, rage_rx, rage_rx * PERSP_Y, Color(0.98, 0.26, 0.16, 0.62 + 0.30 * rage_p), 2.4, 32)
		var cr_core: Color = Color(0.45, 0.92, 1.0, 0.72 + 0.24 * rage_p) if ice else Color(1.0, 0.46, 0.14, 0.72 + 0.24 * rage_p)
		for rt_i in range(4):
			var rt_a: float = float(rt_i) * (PI * 0.5) + 0.42
			var bend_a: float = rt_a + (0.14 if (rt_i % 2 == 0) else -0.14)
			var p0_c: Vector2 = center + Vector2(cos(rt_a) * (rage_rx * 0.65), sin(rt_a) * (rage_rx * 0.65) * PERSP_Y)
			var p1_c: Vector2 = center + Vector2(cos(bend_a) * (rage_rx + 3.0), sin(bend_a) * (rage_rx + 3.0) * PERSP_Y)
			var p2_c: Vector2 = center + Vector2(cos(rt_a) * (rage_rx + 12.0), sin(rt_a) * (rage_rx + 12.0) * PERSP_Y)
			draw_line(p0_c, p1_c, Color(0.14, 0.04, 0.02, 0.82), 3.8, true)
			draw_line(p1_c, p2_c, Color(0.14, 0.04, 0.02, 0.76), 3.0, true)
			draw_line(p0_c, p1_c, cr_core, 1.7, true)
			draw_line(p1_c, p2_c, cr_core, 1.3, true)
		for ri_b in range(3):
			var cyc_b: float = fposmod(_pulse_t * 1.15 + float(ri_b) * 0.333, 1.0)
			var ex_b: float = sin(_pulse_t * 2.4 + float(ri_b) * 2.1) * 18.0
			var ep_b: Vector2 = center + Vector2(ex_b, -6.0 - cyc_b * 34.0)
			_draw_world_diamond(ep_b, 2.8 * (1.0 - cyc_b * 0.5), Color(1.0, 0.78, 0.24, 1.0 - cyc_b), Color(0.55, 0.10, 0.04, 0.85 * (1.0 - cyc_b)), 0.9)
	if _has_threat_boss_cast(en):
		var remaining: float = float(en.get("cast_cd", 99.0))
		if remaining > 0.0 and remaining < 2.5:
			var wind_p: float = clampf(1.0 - remaining / 2.5, 0.0, 1.0)
			var angle := PI * wind_p
			var clk_col: Color = Color("adffff")
			if en.id == "infernal":
				clk_col = Color("ff9e4a")
			elif en.id == "abom_boss":
				clk_col = Color("8ef55a")
			elif en.id == "dreadlord":
				clk_col = Color("e86cff")
			elif en.id == "pit_lord":
				clk_col = Color("6bff72")
			elif en.id == "magma_titan":
				clk_col = Color("ff6e2b")
			elif en.id == "void_reaper":
				clk_col = Color("b682ff")
			elif is_bounty_b:
				clk_col = Color("ffe052")
			var is_damp: bool = false
			if en.id == "lich_lord":
				is_damp = float(en.get("shock_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0 or (bool(en.get("dual_affix", false)) and float(en.get("sunder_timer", 0.0)) > 0.0)
			elif en.id == "frost_wyrm" or en.id == "void_reaper":
				is_damp = float(en.get("shock_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
			elif en.id == "dreadlord":
				is_damp = float(en.get("shock_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0 or float(en.get("anti_heal_timer", 0.0)) > 0.0
			elif en.id == "goblin_bounty":
				is_damp = float(en.get("shock_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0 or (wave >= GameData.CAMPAIGN_WAVES + 5 and float(en.get("sunder_timer", 0.0)) > 0.0)
			elif en.id == "xp_sage":
				is_damp = float(en.get("shock_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0 or (wave >= 20 and float(en.get("sunder_timer", 0.0)) > 0.0)
			elif en.id == "infernal" or en.id == "pit_lord":
				is_damp = float(en.get("sunder_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
			elif en.id == "magma_titan":
				is_damp = float(en.get("sunder_timer", 0.0)) > 0.0 or float(en.get("slow_timer", 0.0)) > 0.0 or float(en.get("freeze_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
			elif en.id == "abom_boss":
				is_damp = float(en.get("anti_heal_timer", 0.0)) > 0.0 or float(en.get("sunder_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
			if is_damp:
				clk_col = clk_col.lerp(Color(0.74, 0.58, 1.0), 0.45)
			var urgent_p: float = (0.5 + 0.5 * sin(_pulse_t * 18.0)) if remaining < 0.7 else 0.35
			var conv_r: float = lerpf(56.0, 26.0, wind_p)
			_draw_world_ellipse_arc(center, conv_r, conv_r * PERSP_Y, Color(clk_col.r, clk_col.g, clk_col.b, 0.28 + 0.42 * urgent_p), 2.2, 32)
			if en.id == "frost_wyrm" or en.id == "lich_lord":
				for ci_w in range(6):
					var ca_w: float = float(ci_w) * (TAU / 6.0) + _pulse_t * 1.2
					var p_out: Vector2 = center + Vector2(cos(ca_w) * conv_r, sin(ca_w) * conv_r * PERSP_Y)
					var p_in: Vector2 = center + Vector2(cos(ca_w) * maxf(10.0, conv_r - 9.0), sin(ca_w) * maxf(10.0, conv_r - 9.0) * PERSP_Y)
					draw_line(p_out, p_in, Color(0.10, 0.18, 0.28, 0.85), 3.0)
					draw_line(p_out, p_in, clk_col, 1.5)
			elif en.id == "infernal" or en.id == "magma_titan" or en.id == "pit_lord":
				var fill_c_w: Color = Color(0.08, 0.26, 0.08, 0.16 + 0.10 * urgent_p) if en.id == "pit_lord" else Color(0.32, 0.08, 0.02, 0.16 + 0.10 * urgent_p)
				_draw_world_ellipse(center, conv_r * 0.72, conv_r * 0.72 * PERSP_Y, fill_c_w)
				for ci_w in range(4):
					var ca_w: float = float(ci_w) * (PI * 0.5) + _pulse_t * 1.6
					var cpt_w: Vector2 = center + Vector2(cos(ca_w) * conv_r, sin(ca_w) * conv_r * PERSP_Y)
					_draw_world_diamond(cpt_w, 3.6 + urgent_p * 1.4, clk_col, Color(0.22, 0.05, 0.02, 0.92), 1.2, ca_w)
			else:
				var pa0: float = _pulse_t * 2.2
				var pa1: float = -_pulse_t * 2.2 + PI * 0.5
				_draw_world_ellipse_arc(center, conv_r * 0.86, conv_r * 0.86 * PERSP_Y, Color(clk_col.r, clk_col.g, clk_col.b, 0.55 + 0.30 * urgent_p), 2.2, 20, pa0, pa0 + 1.9)
				_draw_world_ellipse_arc(center, conv_r * 0.68, conv_r * 0.68 * PERSP_Y, Color(0.78, 0.42, 1.0, 0.48 + 0.30 * urgent_p), 2.0, 20, pa1, pa1 + 1.9)
			_draw_world_ellipse_arc(center, 40, 40 * PERSP_Y, Color("321e47"), 6.0, 42)
			_draw_world_ellipse_arc(center, 40, 40 * PERSP_Y, clk_col, 3.5, 42,
				-PI * 0.5 - angle, -PI * 0.5 + angle)
			if is_damp:
				var damp_col: Color = Color(0.76, 0.56, 1.0, 0.78 + 0.16 * urgent_p)
				for di_s in range(2):
					var da0: float = -_pulse_t * 2.4 + float(di_s) * PI
					_draw_world_ellipse_arc(center, 45.0, 45.0 * PERSP_Y, Color(0.18, 0.06, 0.28, 0.64), 3.4, 14, da0, da0 + 0.85)
					_draw_world_ellipse_arc(center, 45.0, 45.0 * PERSP_Y, damp_col, 1.8, 14, da0, da0 + 0.85)
					var dp_s: Vector2 = center + Vector2(cos(da0 + 0.425) * 45.0, sin(da0 + 0.425) * 45.0 * PERSP_Y)
					_draw_world_diamond(dp_s, 3.2, damp_col, Color(0.18, 0.06, 0.28, 0.90), 1.0, da0)
			if remaining < 0.85:
				var urg_t: float = clampf(1.0 - remaining / 0.85, 0.0, 1.0)
				var r_out_u: float = lerpf(54.0, 43.0, urg_t)
				var r_in_u: float = r_out_u - 7.5
				for ui in range(4):
					var ua: float = float(ui) * (PI * 0.5) + PI * 0.25
					var p_o: Vector2 = center + Vector2(cos(ua) * r_out_u, sin(ua) * r_out_u * PERSP_Y)
					var p_i: Vector2 = center + Vector2(cos(ua) * r_in_u, sin(ua) * r_in_u * PERSP_Y)
					draw_line(p_o, p_i, Color(0.14, 0.07, 0.02, 0.92), 3.2)
					draw_line(p_o, p_i, clk_col, 1.6)
	var int_fx: float = float(en.get("interrupt_fx_t", 0.0))
	if int_fx > 0.0:
		var int_p: float = 1.0 - clampf(int_fx / 0.55, 0.0, 1.0)
		var int_r: float = lerpf(36.0, 62.0, int_p)
		var int_a: float = clampf(1.0 - int_p, 0.0, 1.0)
		for fi in range(4):
			var fa0: float = float(fi) * (PI * 0.5) + 0.18 + int_p * 0.45
			_draw_world_ellipse_arc(center, int_r, int_r * PERSP_Y, Color(0.16, 0.08, 0.02, 0.82 * int_a), 3.6, 8, fa0, fa0 + 0.92)
			_draw_world_ellipse_arc(center, int_r, int_r * PERSP_Y, Color(1.0, 0.88, 0.36, 0.92 * int_a), 1.8, 8, fa0, fa0 + 0.92)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(_on_resized)
	_biome = BiomeField.new()
	add_child(_biome)
	_static_layer = ArenaStaticLayerScript.new()
	add_child(_static_layer)
	_apply_low_end_default_quality()

func _on_resized() -> void:
	_clamp_camera()
	_sync_static_layer_xform()
	queue_redraw()

func _vp_w() -> float:
	return maxf(640.0, size.x)

func _vp_h() -> float:
	return maxf(360.0, size.y)

func get_min_zoom() -> float:
	var fit_w: float = maxf(320.0, _vp_w() - 28.0) / maxf(1.0, world_w)
	var fit_h: float = maxf(200.0, _vp_h() - 140.0) / maxf(1.0, world_h)
	return clampf(minf(fit_w, fit_h) * 0.94, 0.24, 0.70)

func get_fit_zoom() -> float:
	var fit_w: float = maxf(320.0, _vp_w() - 32.0) / maxf(1.0, world_w)
	var fit_h: float = maxf(200.0, _vp_h() - 142.0) / maxf(1.0, world_h)
	return clampf(minf(fit_w, fit_h), get_min_zoom(), 0.90)

func get_default_zoom() -> float:
	return 1.0 if chapter_tier == 0 else DEFAULT_BATTLE_ZOOM

func get_max_zoom() -> float:
	return 2.25

func reset_touch_gestures() -> void:
	_touches.clear()
	_gesture_had_multitouch = false
	_panning_active = false
	_mouse_dragging = false

func _clamp_camera() -> void:
	cam_zoom = clampf(cam_zoom, get_min_zoom(), get_max_zoom())
	var vis_w: float = _vp_w() / cam_zoom
	var vis_h: float = _vp_h() / cam_zoom
	var pad_x: float = 84.0 + 32.0 / cam_zoom
	var pad_top: float = 56.0 + 72.0 / cam_zoom
	var pad_bot: float = 56.0 + 76.0 / cam_zoom
	var min_wx: float = -pad_x
	var max_wx: float = world_w + pad_x
	var min_wy: float = -pad_top
	var max_wy: float = world_h + pad_bot
	if vis_w >= (max_wx - min_wx):
		cam_center.x = (min_wx + max_wx) * 0.5
	else:
		cam_center.x = clampf(cam_center.x, min_wx + vis_w * 0.5, max_wx - vis_w * 0.5)
	if vis_h >= (max_wy - min_wy):
		cam_center.y = (min_wy + max_wy) * 0.5
	else:
		cam_center.y = clampf(cam_center.y, min_wy + vis_h * 0.5, max_wy - vis_h * 0.5)
	cam_x = cam_center.x - vis_w * 0.5
	_sync_static_layer_xform()

func world_to_screen(wpos: Vector2) -> Vector2:
	var vp_c: Vector2 = Vector2(_vp_w() * 0.5, _vp_h() * 0.5)
	return (wpos - cam_center) * cam_zoom + vp_c + _draw_kick_px

func screen_to_world(spos: Vector2) -> Vector2:
	var vp_c: Vector2 = Vector2(_vp_w() * 0.5, _vp_h() * 0.5)
	return (spos - vp_c) / cam_zoom + cam_center

func _world_xform_origin() -> Vector2:
	return Vector2(_vp_w() * 0.5, _vp_h() * 0.5) - cam_center * cam_zoom + _draw_kick_px

func _apply_world_draw_xform() -> void:
	draw_set_transform(_world_xform_origin(), 0.0, Vector2(cam_zoom, cam_zoom))

func set_zoom_at_screen(new_zoom: float, focal_screen: Vector2) -> void:
	var anchor_w: Vector2 = screen_to_world(focal_screen)
	cam_zoom = clampf(new_zoom, get_min_zoom(), get_max_zoom())
	var vp_c: Vector2 = Vector2(_vp_w() * 0.5, _vp_h() * 0.5)
	cam_center = anchor_w - (focal_screen - vp_c) / cam_zoom
	_clamp_camera()
	_mark_hud_dirty()
	queue_redraw()

func step_zoom(delta_z: float) -> void:
	var center_scr: Vector2 = Vector2(_vp_w() * 0.5, _vp_h() * 0.5)
	set_zoom_at_screen(cam_zoom + delta_z, center_scr)

func cycle_zoom_preset() -> void:
	var fit_z: float = get_fit_zoom()
	var std_z: float = get_default_zoom()
	var close_z: float = 1.35
	var center_scr: Vector2 = Vector2(_vp_w() * 0.5, _vp_h() * 0.5)
	var target_z: float = std_z
	var toast_key: String = "zoom_std_toast"
	if cam_zoom >= close_z - 0.015:
		target_z = fit_z
		toast_key = "zoom_fit_toast"
		cam_center = Vector2(world_w, world_h) * 0.5
	elif absf(cam_zoom - std_z) <= 0.015:
		target_z = close_z
		toast_key = "zoom_close_toast"
	set_zoom_at_screen(target_z, center_scr)
	toast_requested.emit(I18n.tf(toast_key, [int(round(cam_zoom * 100.0))]), Color(0.58, 0.94, 1.0))

func _get_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if _tex_cache.has(path):
		return _tex_cache[path]
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path) as Texture2D
		if t != null:
			_tex_cache[path] = t
			return t
	return null

func start_battle(tier: int, direct_endless: bool = false, is_vault: bool = false) -> void:
	_deployment = {}
	_pending_relics = []
	frost_gate = -1
	_frost_portal = -1
	chapter_tier = clampi(tier, 0, 2)
	var cmeta: Dictionary = GameData.CHAPTERS[chapter_tier]
	world_w = float(cmeta["world_w"])
	world_h = float(cmeta["world_h"])
	reset_touch_gestures()
	cam_zoom = get_default_zoom()
	cam_center = Vector2(minf(640.0, world_w * 0.5), world_h * 0.5)
	_clamp_camera()
	ascension_lv = 0 if is_vault else GameData.selected_ascension
	run_mutators.clear()
	if not is_vault:
		for m_id in GameData.active_mutators:
			run_mutators.append(str(m_id))
	_boss_overtime_ticks = 0
	fusion_highlight_pad = -1
	vault_mode = is_vault
	vault_prep_timer = 12.0 if is_vault else 0.0
	vault_timer = 90.0
	vault_gold_earned = 0
	endless_mode = direct_endless and not is_vault
	active_anomaly = ""
	wave = GameData.CAMPAIGN_WAVES if endless_mode else 0
	battle_start_wave = wave
	last_cleared_wave = wave
	campaign_reward_claimed = endless_mode
	_endless_souls_baseline = 0
	_w40_relic_offered = endless_mode
	in_wave = false
	auto_wave = false
	wave1_auto_timer = 0.0
	_wave1_auto_armed = false
	wave_overtime = 28.0
	game_speed = 1.0
	AudioManager.combat_speed_scale = 1.0
	bullet_time_active = false
	aim_skill_id = ""
	show_aim_reticle = false
	battle_paused_by_modal = false
	pending_relic_queue.clear()
	_relic_modal_open = false
	selected_pad = -1
	quick_pad = -1
	pending_sell_pad = -1
	holy_grace_ready = true
	soul_overdrive_timer = 0.0
	_blood_frenzy_was_active = false
	_reset_optional_boss_charges()
	bounty_relics_claimed = 0
	bounty_hammer_claimed = false
	soul_hammers_bought = 0
	combo_count = 0
	combo_timer = 0.0
	skill_cds = {"blizzard": 0.0, "thunder": 0.0}
	relics_owned.clear()
	enemies.clear()
	_enemy_by_uid.clear()
	_invalidate_frame_enemy_caches()
	_paused_redraw_accum = 0.0
	_auto_cast_eval_timer = 0.0
	_frame_kick_px = Vector2.ZERO
	if not _battle_seed_explicit:
		battle_seed = int(Time.get_ticks_usec()) ^ int(randi())
	battle_rng.seed = battle_seed
	corpses.clear()
	_death_shake_left = 0.0
	_draw_kick_px = Vector2.ZERO
	spawn_queue.clear()
	projectiles.clear()
	floating_texts.clear()
	particles.clear()
	loot_drops.clear()
	telegraphs.clear()
	for k in damage_stats.keys():
		damage_stats[k] = 0.0
	_retired_dmg_total = 0.0
	_retired_kills_total = 0
	_next_tower_serial = 1
	_active_tower_source = NO_TOWER_SOURCE
	_gem_bonuses = GemSystem.compute_bonuses()
	_build_chapter_layout(chapter_tier)
	_cast_left.resize(pads.size())
	_cast_left.fill(0.0)
	_shot_cycle.resize(pads.size())
	_shot_cycle.fill(0.0)
	_growth_left.resize(pads.size())
	_growth_left.fill(0.0)
	_portal_flash.resize(loops.size())
	_portal_flash.fill(0.0)
	_forge_clock = 0.0
	if _biome != null:
		_biome.elapsed = 0.0
	var econ_lv: int = GameData.get_talent_level("econ_mastery")
	gold = int(cmeta.get("campaign_start_gold", cmeta["start_gold"])) + econ_lv * 15 + ascension_lv * 24
	run_souls = 4
	run_souls_earned = 4
	hammers = 0
	_auto_skill_gcd = 0.0
	serpent_wards.clear()
	var hid: String = GameData.selected_hero
	var start_pt: Vector2 = Vector2(360.0, 210.0) if not loops.is_empty() else Vector2(640.0, 356.0)
	hero = {
		"id": hid,
		"pos": start_pt,
		"target_pos": start_pt,
		"dashing": false,
		"lv": 1,
		"xp": 0.0,
		"atk_cd": 0.0,
		"ult_cd": 0.0,
		"ult_max_cd": 24.0,
		"ult_fx_timer": 0.0,
		"ult_tick_cd": 0.0,
		"atk_anim_timer": 0.0,
		"atk_lunge_dir": Vector2.RIGHT,
		"lock_uid": -1,
		"ai_timer": 0.0,
		"dash_cd": 0.0,
		"manual_hold_timer": 0.0,
		"anim_t": 0.0,
		"facing": 1.0
	}
	if vault_mode:
		gold = 4200 + chapter_tier * 2100
		run_souls = 15 + chapter_tier * 3
		run_souls_earned = run_souls
		hammers = 3 + chapter_tier
		hero["lv"] = 10 + chapter_tier * 2
	elif endless_mode:
		var ch_econ_e: float = float(cmeta.get("econ_mul", 1.0))
		gold = int(round(22500.0 * ch_econ_e)) + econ_lv * 60 + ascension_lv * 40
		run_souls = 44 + chapter_tier * 10
		run_souls_earned = run_souls
		_endless_souls_baseline = run_souls_earned
		hammers = 5
		hero["lv"] = 18
		relics_owned["sharp_blades"] = 2
		relics_owned["haste_drums"] = 2
		relics_owned["giant_slayer"] = 1
		relics_owned["frost_heart"] = 1
		relics_owned["mythic_crown"] = 1
		_update_abyss_anomaly(GameData.CAMPAIGN_WAVES + 1)
	_recompute_bonds()
	_invalidate_aura_cache()
	_invalidate_pad_draw_caches()
	_pad_badge_cache.resize(pads.size())
	_pad_badge_cache.fill("")
	_pad_badge_keys.resize(pads.size())
	_pad_badge_keys.fill(-1)
	_pad_ready_cache.resize(pads.size())
	_pad_ready_cache.fill(0)
	AudioManager.play_bgm("battle")
	_mark_hud_dirty()
	_flush_hud_dirty()
	queue_redraw()

func _add_custom_loop(pts: PackedVector2Array) -> void:
	loops.append(pts)
	var seg_count: int = maxi(0, pts.size() - 1)
	var cum: PackedFloat32Array = PackedFloat32Array()
	var segs: PackedFloat32Array = PackedFloat32Array()
	cum.resize(seg_count)
	segs.resize(seg_count)
	var total: float = 0.0
	for i in range(seg_count):
		var seg_l: float = pts[i].distance_to(pts[i + 1])
		total += seg_l
		segs[i] = seg_l
		cum[i] = total
	loop_lengths.append(total)
	_loop_seg_lens.append(segs)
	_loop_cum_lens.append(cum)

func _build_chapter_layout(tier: int) -> void:
	loops.clear()
	loop_rects.clear()
	bridge_rects.clear()
	loop_lengths.clear()
	_loop_cum_lens.clear()
	_loop_seg_lens.clear()
	pads.clear()
	props.clear()
	var portal_positions: Array[Vector2] = []
	if tier == 0:
		var r0: Rect2 = Rect2(190.0, 152.0, 900.0, 404.0)
		loop_rects.append(r0)
		_add_custom_loop(PackedVector2Array([
			r0.position, Vector2(r0.end.x, r0.position.y), r0.end, Vector2(r0.position.x, r0.end.y), r0.position
		]))
		_place_ring_pads(r0, true)
		portal_positions.append(r0.position)
	elif tier == 1:

		var r1a: Rect2 = Rect2(170.0, 152.0, 1020.0, 404.0)
		var r1b: Rect2 = Rect2(1370.0, 152.0, 1020.0, 404.0)
		loop_rects.append(r1a)
		loop_rects.append(r1b)
		bridge_rects.append(Rect2(1190.0, 331.0, 180.0, 46.0))
		_add_custom_loop(PackedVector2Array([
			Vector2(170.0, 152.0), Vector2(1190.0, 152.0), Vector2(1190.0, 354.0), Vector2(1370.0, 354.0),
			Vector2(1370.0, 152.0), Vector2(2390.0, 152.0), Vector2(2390.0, 556.0), Vector2(1370.0, 556.0),
			Vector2(1370.0, 354.0), Vector2(1190.0, 354.0), Vector2(1190.0, 556.0), Vector2(170.0, 556.0),
			Vector2(170.0, 152.0)
		]))
		_add_custom_loop(PackedVector2Array([
			Vector2(2390.0, 152.0), Vector2(2390.0, 556.0), Vector2(1370.0, 556.0), Vector2(1370.0, 354.0),
			Vector2(1190.0, 354.0), Vector2(1190.0, 556.0), Vector2(170.0, 556.0), Vector2(170.0, 152.0),
			Vector2(1190.0, 152.0), Vector2(1190.0, 354.0), Vector2(1370.0, 354.0), Vector2(1370.0, 152.0),
			Vector2(2390.0, 152.0)
		]))
		_place_ring_pads_sparse(r1a, 12, [0, 10])
		_place_ring_pads_sparse(r1b, 12, [0, 10])

		pads.append(_make_pad(Vector2(1280.0, 266.0), true, false))
		pads.append(_make_pad(Vector2(1280.0, 442.0), true, false))
		portal_positions.append(Vector2(170.0, 152.0))
		portal_positions.append(Vector2(2390.0, 152.0))
	else:

		var r2a: Rect2 = Rect2(170.0, 152.0, 1180.0, 404.0)
		var r2b: Rect2 = Rect2(1650.0, 152.0, 1180.0, 404.0)
		var r2c_top: Rect2 = Rect2(3110.0, 148.0, 1160.0, 206.0)
		var r2c_bot: Rect2 = Rect2(3110.0, 354.0, 1160.0, 206.0)
		loop_rects.append(r2a)
		loop_rects.append(r2b)
		loop_rects.append(r2c_top)
		loop_rects.append(r2c_bot)
		bridge_rects.append(Rect2(1350.0, 331.0, 300.0, 46.0))
		bridge_rects.append(Rect2(2830.0, 331.0, 280.0, 46.0))

		_add_custom_loop(PackedVector2Array([
			Vector2(170.0, 152.0), Vector2(1350.0, 152.0), Vector2(1350.0, 354.0), Vector2(1650.0, 354.0),
			Vector2(1650.0, 152.0), Vector2(2830.0, 152.0), Vector2(2830.0, 354.0), Vector2(3110.0, 354.0),
			Vector2(3110.0, 148.0), Vector2(4270.0, 148.0), Vector2(4270.0, 354.0), Vector2(2830.0, 354.0),
			Vector2(2830.0, 556.0), Vector2(1650.0, 556.0), Vector2(1650.0, 354.0), Vector2(1350.0, 354.0),
			Vector2(1350.0, 556.0), Vector2(170.0, 556.0), Vector2(170.0, 152.0)
		]))

		_add_custom_loop(PackedVector2Array([
			Vector2(1650.0, 152.0), Vector2(2830.0, 152.0), Vector2(2830.0, 354.0), Vector2(3110.0, 354.0),
			Vector2(3110.0, 148.0), Vector2(4270.0, 148.0), Vector2(4270.0, 354.0), Vector2(2830.0, 354.0),
			Vector2(2830.0, 556.0), Vector2(1650.0, 556.0), Vector2(1650.0, 354.0), Vector2(1350.0, 354.0),
			Vector2(1350.0, 556.0), Vector2(170.0, 556.0), Vector2(170.0, 152.0), Vector2(1350.0, 152.0),
			Vector2(1350.0, 354.0), Vector2(1650.0, 354.0), Vector2(1650.0, 152.0)
		]))

		_add_custom_loop(PackedVector2Array([
			Vector2(170.0, 556.0), Vector2(170.0, 152.0), Vector2(1350.0, 152.0), Vector2(1350.0, 354.0),
			Vector2(1650.0, 354.0), Vector2(1650.0, 152.0), Vector2(2830.0, 152.0), Vector2(2830.0, 354.0),
			Vector2(3110.0, 354.0), Vector2(3110.0, 560.0), Vector2(4270.0, 560.0), Vector2(4270.0, 354.0),
			Vector2(2830.0, 354.0), Vector2(2830.0, 556.0), Vector2(1650.0, 556.0), Vector2(1650.0, 354.0),
			Vector2(1350.0, 354.0), Vector2(1350.0, 556.0), Vector2(170.0, 556.0)
		]))
		_place_ring_pads_sparse(r2a, 10, [0, 8])
		_place_ring_pads_sparse(r2b, 12, [2, 8], true)

		for si in range(4):
			var sx: float = lerpf(3305.0, 4070.0, float(si) / 3.0)
			pads.append(_make_pad(Vector2(sx, 251.0), si == 1, false))
			pads.append(_make_pad(Vector2(sx, 457.0), si == 2, false))

		pads.append(_make_pad(Vector2(1465.0, 266.0), true, false))
		pads.append(_make_pad(Vector2(1465.0, 442.0), true, false))
		pads.append(_make_pad(Vector2(2945.0, 266.0), true, false))
		pads.append(_make_pad(Vector2(2945.0, 442.0), true, false))
		portal_positions.append(Vector2(170.0, 152.0))
		portal_positions.append(Vector2(1650.0, 152.0))
		portal_positions.append(Vector2(170.0, 556.0))

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1440 + tier * 77
	var prop_count: int = int(world_w / 155.0)
	for i in range(prop_count):
		var px: float = rng.randf_range(70.0, world_w - 70.0)
		var py: float = rng.randf_range(84.0, 96.0) if i % 2 == 0 else rng.randf_range(614.0, 628.0)
		var kind: String = "pine" if (tier != 2 and i % 3 != 0) else ("torch" if i % 3 == 0 else "rock")
		var too_close: bool = false
		for p in pads:
			if (p["pos"] as Vector2).distance_to(Vector2(px, py)) < 80.0:
				too_close = true
				break
		if not too_close:
			props.append({"pos": Vector2(px, py), "kind": kind})
	for p_pos in portal_positions:
		props.append({"pos": p_pos, "kind": "portal"})
	_rebuild_static_layer()

func _make_pad(pos: Vector2, vip: bool, econ_zone: bool) -> Dictionary:
	return {
		"pos": pos,
		"vip": vip,
		"econ_zone": econ_zone,
		"tower_serial": 0,
		"tower_id": "",
		"mythic_id": "",
		"p1": "",
		"p2": "",
		"level": 0,
		"branch": "",
		"star_lv": 0,
		"spent": 0,
		"built_wave": -1,
		"cd": 0.0,
		"angle": 0.0,
		"ice_seal_hp": 0,
		"ice_seal_timer": 0.0,
		"dealt_dmg": 0.0,
		"kills": 0,
		"prio": "first"
	}

func _place_ring_pads(r: Rect2, with_corners_vip: bool) -> void:
	var inner_top: float = r.position.y + 68.0
	var inner_bot: float = r.end.y - 68.0
	for i in range(6):
		var x: float = lerpf(r.position.x + 112.0, r.end.x - 112.0, float(i) / 5.0)
		var is_vip_t: bool = with_corners_vip and (i == 0 or i == 5)
		var is_vip_b: bool = with_corners_vip and (i == 0 or i == 5)
		pads.append(_make_pad(Vector2(x, inner_top), is_vip_t, false))
		pads.append(_make_pad(Vector2(x, inner_bot), is_vip_b, false))
	var out_top: float = r.position.y - 52.0
	var out_bot: float = r.end.y + 50.0
	for i in range(4):
		var xo: float = lerpf(r.position.x + 180.0, r.end.x - 180.0, float(i) / 3.0)
		pads.append(_make_pad(Vector2(xo, out_top), false, false))
		pads.append(_make_pad(Vector2(xo, out_bot), false, false))
	for j in range(2):
		var ym: float = lerpf(r.position.y + 138.0, r.end.y - 138.0, float(j))
		pads.append(_make_pad(Vector2(r.position.x + 74.0, ym), false, false))
		pads.append(_make_pad(Vector2(r.end.x - 74.0, ym), false, false))

func _place_ring_pads_sparse(r: Rect2, count: int, vip_indices: Array, econ_zone: bool = false) -> void:
	var half: int = maxi(2, count / 2)
	for i in range(half):
		var t: float = float(i) / float(maxi(1, half - 1))
		var x: float = lerpf(r.position.x + 115.0, r.end.x - 115.0, t)
		var idx1: int = i * 2
		var idx2: int = i * 2 + 1
		pads.append(_make_pad(Vector2(x, r.position.y + 68.0), vip_indices.has(idx1), econ_zone))
		if pads.size() < 64 and idx2 < count:
			pads.append(_make_pad(Vector2(x, r.end.y - 68.0), vip_indices.has(idx2), econ_zone))

func get_monster_cap() -> int:
	if vault_mode:
		return 999
	var base_cap: int = int(GameData.CHAPTERS[chapter_tier]["monster_cap"])
	base_cap += int(floor(float(GameData.get_talent_level("cap_mastery")) * 1.5))
	if ascension_lv >= 3:
		base_cap -= mini(5, 1 + (ascension_lv - 3) / 2)
	if run_mutators.has("greed_rush"):
		base_cap -= 8
	var safe_cap: int = maxi(24, base_cap)
	if _boss_overtime_ticks > 0:
		safe_cap = maxi(10, safe_cap - _boss_overtime_ticks * 2)
	return safe_cap

func get_next_holy_recharge_wave() -> int:
	var cw: int = GameData.CAMPAIGN_WAVES
	var ref_w: int = maxi(cw + 1, wave + (0 if in_wave else 1))
	var step_idx: int = ((maxi(cw + 1, ref_w) - cw - 1) / 15) + 1
	return cw + step_idx * 15

func _update_abyss_anomaly(w: int) -> void:
	var cw: int = GameData.CAMPAIGN_WAVES
	if w <= cw:
		active_anomaly = ""
		return
	var cycle: int = ((w - (cw + 1)) / 5) % 3
	if cycle == 0:
		active_anomaly = "blood"
	elif cycle == 1:
		active_anomaly = "rift"
	else:
		active_anomaly = "soul"

func get_next_abyss_anomaly_info() -> Dictionary:
	var cw: int = GameData.CAMPAIGN_WAVES
	var ref_w: int = wave if in_wave else (wave + 1)
	var w_cur: int = maxi(cw + 1, ref_w)
	var next_w: int = (cw + 1) + (((w_cur - (cw + 1)) / 5) + 1) * 5
	var next_cycle: int = ((next_w - (cw + 1)) / 5) % 3
	var next_id: String = "blood" if next_cycle == 0 else ("rift" if next_cycle == 1 else "soul")
	return {"next_id": next_id, "next_wave": next_w, "waves_left": maxi(1, next_w - ref_w)}

func can_call_next_wave() -> bool:
	if vault_mode or battle_paused_by_modal or not spawn_queue.is_empty():
		return false
	# Boss rounds must settle before continuing, or the relic gets skipped.
	return not in_wave or (not enemies.is_empty() and wave % 5 != 0 and (endless_mode or wave < GameData.CAMPAIGN_WAVES))

func _overtime_duration(w: int) -> float:
	if w == GameData.CAMPAIGN_WAVES and not endless_mode:
		return 75.0 + float(chapter_tier) * 10.0
	if w % 5 == 0:
		return 36.0 + float(chapter_tier) * 6.0
	return 32.0 + float(chapter_tier) * 5.0

func get_overtime_duration(w: int = -1) -> float:
	return _overtime_duration(wave if w < 0 else w)

func set_modal_pause(paused: bool) -> void:
	if battle_paused_by_modal != paused:
		battle_paused_by_modal = paused
		_paused_redraw_accum = 0.0
		queue_redraw()

func is_modal_paused() -> bool:
	return battle_paused_by_modal

func is_relic_modal_open() -> bool:
	return _relic_modal_open

func get_vault_prep_timer() -> float:
	return vault_prep_timer

func get_min_tower_cost() -> int:
	var best: int = 999999
	for tid in GameData.TOWERS.keys():
		best = mini(best, int(GameData.TOWERS[tid]["cost"]))
	return best

func _has_any_tower() -> bool:
	for p in pads:
		if str(p.get("tower_id", "")) != "":
			return true
	return false

func _should_arm_wave1_auto() -> bool:
	return not in_wave and wave == 0 and not vault_mode and not endless_mode and not auto_wave and gold < get_min_tower_cost() and _has_any_tower()

func is_wave1_auto_countdown_active() -> bool:
	return _wave1_auto_armed and _should_arm_wave1_auto()

func is_wave1_auto_paused() -> bool:
	return is_wave1_auto_countdown_active() and (selected_pad >= 0 or battle_paused_by_modal)

func get_wave1_auto_timer() -> float:
	return wave1_auto_timer if is_wave1_auto_countdown_active() else 0.0

func sync_wave1_auto_state() -> void:
	if _should_arm_wave1_auto():
		if not _wave1_auto_armed:
			_wave1_auto_armed = true
			wave1_auto_timer = WAVE1_AUTO_DELAY
			_mark_hud_dirty()
		elif selected_pad >= 0 and not is_equal_approx(wave1_auto_timer, WAVE1_AUTO_DELAY):
			wave1_auto_timer = WAVE1_AUTO_DELAY
			_mark_hud_dirty()
	elif _wave1_auto_armed or wave1_auto_timer > 0.0:
		_wave1_auto_armed = false
		wave1_auto_timer = 0.0
		_mark_hud_dirty()

func _update_wave1_auto(real_dt: float) -> void:
	if not _should_arm_wave1_auto():
		if _wave1_auto_armed or wave1_auto_timer > 0.0:
			_wave1_auto_armed = false
			wave1_auto_timer = 0.0
			_mark_hud_dirty()
		return
	if not _wave1_auto_armed:
		_wave1_auto_armed = true
		wave1_auto_timer = WAVE1_AUTO_DELAY
		_mark_hud_dirty()
	if selected_pad >= 0:
		if not is_equal_approx(wave1_auto_timer, WAVE1_AUTO_DELAY):
			wave1_auto_timer = WAVE1_AUTO_DELAY
			_mark_hud_dirty()
		return
	wave1_auto_timer = maxf(0.0, wave1_auto_timer - real_dt)
	if wave1_auto_timer <= 0.0:
		launch_next_wave()

func get_bounty_escape_time() -> float:
	if wave > GameData.CAMPAIGN_WAVES:
		return BOUNTY_ESCAPE_TIME + 4.0
	return lerpf(34.0, BOUNTY_ESCAPE_TIME, clampf(float(wave - BOUNTY_UNLOCK_WAVE) / 12.0, 0.0, 1.0))

func get_bounty_unlock_wave() -> int:
	return BOUNTY_UNLOCK_WAVE

func get_xp_unlock_wave() -> int:
	return XP_BOSS_UNLOCK_WAVE

func get_soul_hammer_max() -> int:
	return SOUL_HAMMER_MAX

func get_soul_hammers_bought() -> int:
	return soul_hammers_bought

func has_threat_boss_cast(en: Dictionary = {}) -> bool:
	var target_en: Dictionary = get_active_boss() if en.is_empty() else en
	if target_en.is_empty():
		return false
	return _has_threat_boss_cast(target_en)

func get_bond_strength(bond_id: String) -> float:
	return float(_bond_strength.get(bond_id, 0.0))

func is_blood_frenzy_active() -> bool:
	return _is_blood_frenzy_active()

func get_hud_snapshot() -> Dictionary:
	var boss_en: Dictionary = get_active_boss()
	return {
		"wave": wave,
		"chapter_tier": chapter_tier,
		"ascension_lv": ascension_lv,
		"in_wave": in_wave,
		"vault_mode": vault_mode,
		"endless_mode": endless_mode,
		"vault_prep_timer": vault_prep_timer,
		"vault_timer": vault_timer,
		"vault_gold_earned": vault_gold_earned,
		"gold": gold,
		"run_souls": run_souls,
		"hammers": hammers,
		"alive_enemies": enemies.size(),
		"monster_cap": get_monster_cap(),
		"combo_count": combo_count,
		"active_anomaly": active_anomaly,
		"holy_grace_ready": holy_grace_ready,
		"blood_frenzy_active": _is_blood_frenzy_active(),
		"auto_wave": auto_wave,
		"auto_combat": auto_combat,
		"game_speed": game_speed,
		"wave_overtime": wave_overtime,
		"overtime_max": _overtime_duration(wave),
		"active_boss": boss_en,
		"has_threat_boss_cast": not boss_en.is_empty() and _has_threat_boss_cast(boss_en),
		"relic_modal_open": _relic_modal_open,
		"modal_paused": battle_paused_by_modal,
		"active_bonds_count": active_bonds.size(),
		"soul_hammers_bought": soul_hammers_bought,
		"soul_hammer_max": SOUL_HAMMER_MAX,
	}

func _clear_bonus() -> int:
	var cw: int = GameData.CAMPAIGN_WAVES
	var base_cb: int = 12 + int(round(float(wave) * 2.2)) + maxi(0, wave - 20) * 2 + maxi(0, wave - cw) * 14 + maxi(0, wave - (cw + 15)) * 18 + maxi(0, wave - (cw + 35)) * 24
	if not endless_mode and not vault_mode:
		base_cb += 14 + mini(8, maxi(0, 24 - wave))
	var econ_mul: float = float(GameData.CHAPTERS[chapter_tier].get("econ_mul", 1.0))
	return int(round(float(base_cb) * econ_mul))

static func get_ascension_reward_pct(asc_lv: int) -> int:
	return int(round((float(asc_lv) * 0.16 + float(maxi(0, asc_lv - 6)) * 0.06) * 100.0))

static func get_combined_reward_pct(asc_lv: int, mut_ids: Array) -> Dictionary:
	var asc_bonus: float = float(asc_lv) * 0.16 + float(maxi(0, asc_lv - 6)) * 0.06
	var soul_mut_bonus: float = (0.35 if mut_ids.has("greed_rush") else 0.0) + (0.35 if mut_ids.has("ironclad") else 0.0) + (0.40 if mut_ids.has("frenzy_loop") else 0.0)
	var dust_mut_bonus: float = (0.25 if mut_ids.has("greed_rush") else 0.0) + (0.25 if mut_ids.has("ironclad") else 0.0) + (0.35 if mut_ids.has("frenzy_loop") else 0.0)
	var key_mut_bonus: float = dust_mut_bonus * 0.50
	return {
		"asc_pct": int(round(asc_bonus * 100.0)),
		"soul_mut_pct": int(round(soul_mut_bonus * 100.0)),
		"dust_mut_pct": int(round(dust_mut_bonus * 100.0)),
		"key_mut_pct": int(round(key_mut_bonus * 100.0)),
		"soul_total_mul": 1.0 + asc_bonus + soul_mut_bonus,
		"dust_total_mul": 1.0 + asc_bonus + dust_mut_bonus,
		"key_total_mul": 1.0 + key_mut_bonus
	}

static func get_star_break_step_pct(next_star: int) -> Dictionary:
	var dmg_pct: int = 11 if next_star <= 10 else 8
	return {"dmg_pct": dmg_pct, "spd_pct": 2.5, "pen": 0.9, "tier_str": "11/8"}

static func get_vault_rank_info(gold_earned: int, tier: int = 0) -> Dictionary:
	var v_cap_mul: float = 1.0 + float(tier) * 0.20
	var vg_norm: float = float(gold_earned) / v_cap_mul
	if vg_norm >= 26000.0:
		return {"grade": "SSS", "title_key": "rank_sss", "color": Color(1.0, 0.32, 0.36)}
	if vg_norm >= 18000.0:
		return {"grade": "SS", "title_key": "rank_ss", "color": Color(1.0, 0.68, 0.18)}
	if vg_norm >= 11000.0:
		return {"grade": "S", "title_key": "rank_s", "color": Color(0.76, 0.42, 1.0)}
	if vg_norm >= 5500.0:
		return {"grade": "A", "title_key": "rank_a", "color": Color(0.35, 0.8, 1.0)}
	return {"grade": "B", "title_key": "rank_c", "color": Color(0.72, 0.82, 0.78)}

func get_interest_preview_info(wave_override: int = -1, gold_override: int = -1) -> Dictionary:
	var cw: int = GameData.CAMPAIGN_WAVES
	var w_ref: int = maxi(1, wave_override if wave_override > 0 else maxi(1, wave))
	var g_ref: int = gold_override if gold_override >= 0 else gold
	var end_w_c: int = maxi(0, w_ref - cw)
	var econ_lv: int = GameData.get_talent_level("econ_mastery")
	var gl_lv: int = int(relics_owned.get("goblin_ledger", 0))
	var gl_cap_c: int = (12 + (6 if gl_lv >= 2 else 0) + (end_w_c * 2 if endless_mode else 0)) if gl_lv > 0 else 0
	var base_int_cap: int = 12 + int(round(float(w_ref) * 2.5)) + econ_lv * 4 + gl_cap_c
	var end_int_mul: float = ((1.0 + float(end_w_c) * 0.035) * (1.0 + float(chapter_tier) * 0.15)) if (endless_mode and w_ref > cw) else 1.0
	var int_cap: int = int(round(float(base_int_cap) * end_int_mul))
	var t1: float = round(float(int_cap) * 5.0)
	var t2: float = round(float(int_cap) * 5.0)
	var rate_mul: float = (1.0 + float(econ_lv) * 0.03) * (1.15 if gl_lv > 0 else 1.0)
	var r1: float = 0.07 * rate_mul
	var est_gold: int = mini(int_cap, int(round(float(g_ref) * r1)))
	return {
		"cap": int_cap,
		"t1": int(t1),
		"t2": int(t2),
		"r1": r1,
		"r2": r1,
		"r3": r1,
		"est_gold": est_gold
	}

func start_vault_now() -> void:
	if not vault_mode:
		return
	vault_prep_timer = 0.0
	if not in_wave and spawn_queue.is_empty():
		launch_next_wave()
	_mark_hud_dirty()

func overlap_gold(forced: bool = false) -> int:
	if not in_wave or not can_call_next_wave():
		return 0
	# Lose interest in exchange for a dynamic early-call premium tied to interest cap.
	var int_info: Dictionary = get_interest_preview_info(wave, gold)
	var int_cap: int = int(int_info["cap"])
	var call_premium: float = float(int_cap) * 0.65
	var rebate: int = int(round(float(_clear_bonus()) * 0.72))
	var remaining: float = clampf(wave_overtime / _overtime_duration(wave), 0.0, 1.0)
	return rebate if forced else _clear_bonus() + int(round(call_premium * pow(remaining, 0.65)))

func _bounty_stake_budget() -> float:
	var cw: int = GameData.CAMPAIGN_WAVES
	var w_eff: int = clampi(wave, 1, cw + BOUNTY_ENDLESS_STAKE_DEPTH)
	var end_w: int = maxi(0, w_eff - cw)
	var ch_mul: float = float(GameData.CHAPTERS[chapter_tier].get("econ_mul", 1.0))
	return (200.0 + float(w_eff) * 16.0) * ch_mul * (1.0 + float(end_w) * 0.07)

func get_bounty_deposit() -> int:
	var normal_stake: int = maxi(70, roundi(roundf(_bounty_stake_budget()) * 0.35))
	var early_scale: float = lerpf(0.42, 1.0, clampf(float(wave - BOUNTY_UNLOCK_WAVE) / 9.0, 0.0, 1.0))
	return int(round(float(normal_stake) * early_scale))

func get_bounty_cd_duration() -> float:
	return 85.0 + minf(25.0, float(maxi(0, wave - GameData.CAMPAIGN_WAVES)) * 1.0)

func get_xp_boss_cd_duration() -> float:
	return 75.0 + minf(20.0, float(maxi(0, wave - GameData.CAMPAIGN_WAVES)) * 0.8)

func get_xp_overdrive_damage_bonus() -> float:
	return float(clampi(int(relics_owned.get("xp_overdrive", 0)), 0, XP_OVERDRIVE_MAX_STACKS)) * XP_OVERDRIVE_DMG_PER_STACK

func allows_optional_bosses() -> bool:
	return not endless_mode and not vault_mode

func _reset_optional_boss_charges() -> void:
	bounty_cd = 0.0
	bounty_charges = 0
	_bounty_unlocked = false
	xp_boss_cd = 0.0
	xp_boss_charges = 0
	_xp_boss_unlocked = false

func _ensure_optional_boss_unlocked() -> void:
	if not allows_optional_bosses():
		return
	if not _bounty_unlocked and wave >= BOUNTY_UNLOCK_WAVE:
		_bounty_unlocked = true
		bounty_charges = clampi(maxi(1, bounty_charges), 1, OPTIONAL_BOSS_MAX_CHARGES)
		if bounty_charges < OPTIONAL_BOSS_MAX_CHARGES and bounty_cd <= 0.0:
			bounty_cd = get_bounty_cd_duration()
	if not _xp_boss_unlocked and wave >= XP_BOSS_UNLOCK_WAVE:
		_xp_boss_unlocked = true
		xp_boss_charges = clampi(maxi(1, xp_boss_charges), 1, OPTIONAL_BOSS_MAX_CHARGES)
		if xp_boss_charges < OPTIONAL_BOSS_MAX_CHARGES and xp_boss_cd <= 0.0:
			xp_boss_cd = get_xp_boss_cd_duration()

func _tick_optional_boss_cd(delta: float) -> void:
	if not allows_optional_bosses() or delta <= 0.0:
		return
	_ensure_optional_boss_unlocked()
	var dirty_cd: bool = false
	if _bounty_unlocked:
		if bounty_charges < OPTIONAL_BOSS_MAX_CHARGES:
			if bounty_cd <= 0.0:
				bounty_cd = get_bounty_cd_duration()
			var prev_b_ch: int = bounty_charges
			bounty_cd -= delta
			while bounty_cd <= 0.0 and bounty_charges < OPTIONAL_BOSS_MAX_CHARGES:
				bounty_charges += 1
				if bounty_charges < OPTIONAL_BOSS_MAX_CHARGES:
					bounty_cd += get_bounty_cd_duration()
				else:
					bounty_cd = 0.0
			if bounty_charges != prev_b_ch:
				dirty_cd = true
		else:
			bounty_cd = 0.0
	if _xp_boss_unlocked:
		if xp_boss_charges < OPTIONAL_BOSS_MAX_CHARGES:
			if xp_boss_cd <= 0.0:
				xp_boss_cd = get_xp_boss_cd_duration()
			var prev_x_ch: int = xp_boss_charges
			xp_boss_cd -= delta
			while xp_boss_cd <= 0.0 and xp_boss_charges < OPTIONAL_BOSS_MAX_CHARGES:
				xp_boss_charges += 1
				if xp_boss_charges < OPTIONAL_BOSS_MAX_CHARGES:
					xp_boss_cd += get_xp_boss_cd_duration()
				else:
					xp_boss_cd = 0.0
			if xp_boss_charges != prev_x_ch:
				dirty_cd = true
		else:
			xp_boss_cd = 0.0
	if dirty_cd:
		_mark_hud_dirty()

func get_bounty_max_charges() -> int:
	return OPTIONAL_BOSS_MAX_CHARGES

func get_bounty_charges() -> int:
	if not allows_optional_bosses() or wave < BOUNTY_UNLOCK_WAVE:
		return 0
	if not _bounty_unlocked:
		return 1
	return clampi(bounty_charges, 0, OPTIONAL_BOSS_MAX_CHARGES)

func get_xp_max_charges() -> int:
	return OPTIONAL_BOSS_MAX_CHARGES

func get_xp_charges() -> int:
	if not allows_optional_bosses() or wave < XP_BOSS_UNLOCK_WAVE:
		return 0
	if not _xp_boss_unlocked:
		return 1
	return clampi(xp_boss_charges, 0, OPTIONAL_BOSS_MAX_CHARGES)

func get_soul_hammer_cost() -> int:
	return SOUL_HAMMER_COST

func can_buy_hammer_with_souls() -> bool:
	return not vault_mode and not battle_paused_by_modal and soul_hammers_bought < SOUL_HAMMER_MAX and run_souls >= SOUL_HAMMER_COST

func buy_hammer_with_souls() -> bool:
	if not can_buy_hammer_with_souls():
		return false
	run_souls -= SOUL_HAMMER_COST
	hammers += 1
	soul_hammers_bought += 1
	_spawn_ring_fx(hero["pos"], 56.0, Color(1.0, 0.78, 0.28, 0.88), 0.34, 10)
	_spawn_float_text(hero["pos"] + Vector2(0.0, -24.0), "+1⚒", Color(1.0, 0.84, 0.32))
	AudioManager.play_loot_pickup_sfx("hammer")
	toast_requested.emit(I18n.tf("soul_hammer_bought_fmt", [SOUL_HAMMER_MAX - soul_hammers_bought]), Color(1.0, 0.86, 0.36))
	_mark_hud_dirty()
	return true

func can_summon_bounty() -> bool:
	return in_wave and not battle_paused_by_modal and not bullet_time_active and get_bounty_charges() > 0 and gold >= get_bounty_deposit() and enemies.size() + 1 < get_monster_cap()

func can_summon_xp_boss() -> bool:
	return in_wave and not battle_paused_by_modal and not bullet_time_active and get_xp_charges() > 0 and enemies.size() + 1 < get_monster_cap()

func can_plan_gate() -> bool:
	return not in_wave and not auto_wave and not vault_mode and (wave < GameData.CAMPAIGN_WAVES or endless_mode)

func frost_gate_view_bounds(gate: int) -> Rect2:
	var portal: Vector2 = loops[gate][0]
	for ring: Rect2 in loop_rects:
		# Some entrances are on the east or south edge; Rect2 excludes its end.
		if ring.grow(1.0).has_point(portal):
			# Keep the near ring's path AND outer tower pads together. Framing
			# loops[gate] would shrink connected chapters to a tiny overview.
			return ring.grow(70.0)
	return Rect2(portal - Vector2(125.0, 125.0), Vector2(250.0, 250.0))

func _frame_frost_gate(gate: int, clear: Rect2) -> void:
	var vp_center := Vector2(_vp_w(), _vp_h()) * 0.5
	var frame := clear
	if not frame.has_area():
		frame = Rect2(Vector2(32.0, 80.0), Vector2(_vp_w() - 64.0, _vp_h() - 268.0))
	var bounds := frost_gate_view_bounds(gate)
	# Never zoom in on a player who has already made room. Only move as
	# far as required to reveal the entry and the bottom of its local ring.
	var fit := minf(frame.size.x / bounds.size.x, frame.size.y / bounds.size.y)
	cam_zoom = maxf(get_min_zoom(), minf(cam_zoom, fit))
	var first := bounds.end - (frame.end - vp_center) / cam_zoom
	var last := bounds.position - (frame.position - vp_center) / cam_zoom
	cam_center.x = clampf(cam_center.x, minf(first.x, last.x), maxf(first.x, last.x))
	cam_center.y = clampf(cam_center.y, minf(first.y, last.y), maxf(first.y, last.y))
	_clamp_camera()

func toggle_frost_gate(gate: int, clear := Rect2()) -> void:
	if not can_plan_gate() or not can_call_next_wave() or bullet_time_active:
		return
	if run_souls < 1 or not scout_next_wave().gates.has(gate):
		return
	frost_gate = -1 if frost_gate == gate else gate
	if frost_gate >= 0:
		_frame_frost_gate(frost_gate, clear)
		toast_requested.emit(I18n.t("ward_ready"), Color("91efff"))
	else:
		toast_requested.emit(I18n.t("ward_clear"), Color("ffd68d"))
	AudioManager.play_frost_ward_arm_sfx(frost_gate >= 0)
	_mark_hud_dirty()
	queue_redraw()

func launch_next_wave(forced_overtime: bool = false) -> void:
	if not spawn_queue.is_empty() or (not vault_mode and not can_call_next_wave()):
		return
	var enable_auto_after_launch: bool = is_wave1_auto_countdown_active()
	_wave1_auto_armed = false
	wave1_auto_timer = 0.0
	var ward := frost_gate if can_plan_gate() and run_souls > 0 else -1
	frost_gate = -1
	_frost_portal = -1
	if not in_wave and not vault_mode:
		# Return the cost of the ward; it must be deliberately re-armed on retry.
		_deployment = serialize_battle().duplicate(true)
		GameData.save_battle_checkpoint(_deployment)
	var reward: int = overlap_gold(forced_overtime)
	if reward > 0:
		gold += reward
		_spawn_float_text(hero["pos"], "+%dG!" % reward, Color(1.0, 0.9, 0.32))
	wave += 1
	in_wave = true
	if combo_count > 0:
		combo_timer = maxf(combo_timer, 6.0)
	_boss_overtime_ticks = 0
	if wave > GameData.CAMPAIGN_WAVES:
		if not endless_mode:
			endless_mode = true
			_reset_optional_boss_charges()
		_update_abyss_anomaly(wave)
		if wave >= GameData.CAMPAIGN_WAVES + 15 and (wave - GameData.CAMPAIGN_WAVES) % 15 == 0 and not holy_grace_ready:
			holy_grace_ready = true
			AudioManager.play_holy_grace_recharge_sfx()
			toast_requested.emit(I18n.t("holy_recharged"), Color(1.0, 0.88, 0.32))
	else:
		_ensure_optional_boss_unlocked()
	AudioManager.play_wave_horn_sfx(reward > 0, not vault_mode and wave % 5 == 0)
	wave_overtime = _overtime_duration(wave)
	spawn_queue = plan_wave(wave)
	var _active_portals: Dictionary = {}
	for _sp_p in spawn_queue:
		var _plp: int = clampi(int(_sp_p.get("loop", 0)), 0, loops.size() - 1)
		_active_portals[_plp] = _active_portals.get(_plp, false) or bool(_sp_p.get("boss", false))
	for _plp_k in _active_portals.keys():
		var _p_orig: Vector2 = loops[int(_plp_k)][0]
		var _is_bp: bool = bool(_active_portals[_plp_k])
		_spawn_ring_fx(_p_orig, 66.0 if _is_bp else 48.0, Color(1.0, 0.42, 0.26, 0.88) if _is_bp else Color(0.46, 0.94, 0.78, 0.78), 0.38 if _is_bp else 0.28)
		if _is_bp:
			_spawn_ring_fx(_p_orig, 38.0, Color(1.0, 0.84, 0.38, 0.86), 0.24)
	if ward >= 0:
		for spec in spawn_queue:
			if spec.loop == ward:
				spec.frost_ward = true
				_frost_portal = ward
		if _frost_portal >= 0:
			run_souls -= 1
			AudioManager.play_frost_ward_cast_sfx()
			_spawn_float_text(loops[ward][0], I18n.t("ward_cast"), Color("91efff"))
	spawn_timer = 0.08 if vault_mode else 0.28
	if not vault_mode and wave % 5 == 0:
		AudioManager.play_bgm("boss")
		AudioManager.play_sfx("boss_warn", -2.5)
		if not spawn_queue.is_empty():
			var bspec: Dictionary = spawn_queue.back()
			if bool(bspec.get("boss", false)):
				wave_banner_requested.emit(wave, str(bspec.get("id", "")), bool(bspec.get("dual_affix", false)))
	elif not vault_mode and wave == GameData.CAMPAIGN_WAVES + 1:
		wave_banner_requested.emit(wave, "", false)
	elif not vault_mode and wave > GameData.CAMPAIGN_WAVES + 1 and (wave - (GameData.CAMPAIGN_WAVES + 1)) % 5 == 0 and active_anomaly != "":
		wave_banner_requested.emit(wave, "anom:" + active_anomaly, false)
		AudioManager.play_anomaly_shift_sfx(active_anomaly)
	if enable_auto_after_launch:
		auto_wave = true
		auto_wave_delay = 0.85
	_auto_cast_eval_timer = 0.0
	_mark_hud_dirty()

# Pure: scouting must not advance timers, play a horn or alter the queue.
func plan_wave(w: int) -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	if vault_mode:
		for i in range(24):
			var vid: String = "goblin_bounty" if (i % 4 == 3) else ("troll" if i % 2 == 1 else "ghoul")
			plan.append({"id": vid, "boss": false, "loop": i % loops.size(), "vault_mob": true})
		return plan
	var cw: int = GameData.CAMPAIGN_WAVES
	var pool: Array[String] = ["ghoul", "grunt"]
	if w >= 4:
		pool.append("troll")
	if w >= 7:
		pool.append("gargoyle")
	if w >= 11:
		pool.append("knight")
	if w >= 16:
		pool.append("shade")
	if w >= 21:
		pool.append("abomination")
	if w >= cw + 8:
		pool.erase("ghoul")
	if w >= cw + 18:
		pool.erase("grunt")
	var raw_mob_count: int = 13 + mini(25, int(round(float(w) * 0.62)))
	if w > cw:
		raw_mob_count = 36 + mini(18, (w - cw) / 2)
	if w % 5 == 0:
		raw_mob_count = maxi(8, int(round(float(raw_mob_count) * 0.62)))
	var mob_count: int = raw_mob_count
	var cap_limit: int = maxi(18, get_monster_cap() - 6)
	if w > cw:
		var ch_e_cap: int = mini(42 if chapter_tier == 0 else (48 if chapter_tier == 1 else 52), cap_limit)
		mob_count = mini(ch_e_cap, raw_mob_count)
	else:
		mob_count = mini(cap_limit, raw_mob_count)
	var trimmed_cnt: int = maxi(0, raw_mob_count - mob_count)
	var creep_loops: int = maxi(1, (2 if chapter_tier == 2 else loops.size()))
	var elite_stride: int = 5 if w >= 28 else (6 if w >= 16 else 8)
	var spec_eid: String = ""
	if w > 5 and w % 5 != 0:
		if (w == 8 or w == 14 or w == 18 or w == 28 or w == 34) and pool.has("gargoyle"):
			spec_eid = "gargoyle"
		elif (w == 13 or w == 23 or w == 32) and pool.has("knight"):
			spec_eid = "knight"
		elif (w == 16 or w == 26 or w == 36) and pool.has("shade"):
			spec_eid = "shade"
		elif (w == 22 or w == 33 or w == 38) and pool.has("abomination"):
			spec_eid = "abomination"
		elif w > cw:
			var ew_mod: int = w % 10
			if ew_mod == 2 and pool.has("knight"):
				spec_eid = "knight"
			elif ew_mod == 4 and pool.has("gargoyle"):
				spec_eid = "gargoyle"
			elif ew_mod == 7 and pool.has("abomination"):
				spec_eid = "abomination"
			elif ew_mod == 9 and pool.has("shade"):
				spec_eid = "shade"
	var elite_cnt: int = 0
	var formation_wave: bool = w >= 11 and w <= 14
	for i in range(mob_count):
		var eid: String = pool[(w + i) % pool.size()]
		var vanguard: bool = false
		if formation_wave:
			# Keep the first two waves forgiving; widen the later threat group and alternate gates.
			vanguard = i % 7 == 2 if w <= 12 else (i % 5 == 1 or (w == 13 and i == 20))
		var spec_stride: int = 4 if (spec_eid == "abomination" or w <= 13) else 3
		if vanguard:
			eid = "knight" if w == 13 else ("troll" if w == 12 else "gargoyle")
		elif spec_eid != "" and (i % spec_stride == 0):
			eid = spec_eid
		elif w <= 12 and eid == "knight":
			eid = "grunt"
		elif w == 21 and eid == "abomination" and i < 14:
			eid = "grunt"
		var lp: int = i % creep_loops
		var elite_off: int = elite_stride - 1
		if creep_loops > 1 and elite_stride % creep_loops == 0:
			elite_off -= (i / elite_stride) % creep_loops
		var is_el: bool = vanguard or (w >= 8 and not formation_wave and i % elite_stride == elite_off)
		if is_el:
			elite_cnt += 1
		var row: Dictionary = {"id": eid, "boss": false, "loop": lp, "elite": is_el}
		if vanguard:
			row["vanguard"] = true
			row["speed_mul"] = [1.55, 1.44, 1.80, 2.20][w - 11]
			row["hp_comp"] = [1.70, 1.38, 1.50, 1.89][w - 11]
		elif formation_wave and not is_el:
			row["hp_comp"] = 0.84 if w <= 12 else 0.90
		plan.append(row)
	if trimmed_cnt > 0 and mob_count > 0:
		# Spread part of the campaign's trimmed strength across the wave.
		var extra_ratio: float = float(trimmed_cnt) / float(mob_count)
		if elite_cnt > 0:
			var norm_cnt: float = float(mob_count - elite_cnt)
			var elite_hp_frac: float = (float(elite_cnt) * 2.05) / maxf(1.0, norm_cnt + float(elite_cnt) * 2.05)
			var elite_gold_frac: float = (float(elite_cnt) * 1.50) / maxf(1.0, norm_cnt + float(elite_cnt) * 1.50)
			var shared: float = extra_ratio * 0.50 if w <= cw else 0.0
			var el_hp_comp: float = 1.0 + shared + (extra_ratio - shared) / elite_hp_frac
			var el_gold_comp: float = 1.0 + shared + (extra_ratio - shared) / elite_gold_frac
			for row_p in plan:
				if bool(row_p.get("elite", false)):
					row_p["hp_comp"] = float(row_p.get("hp_comp", 1.0)) * el_hp_comp
					row_p["gold_comp"] = el_gold_comp
				elif shared > 0.0:
					row_p["hp_comp"] = float(row_p.get("hp_comp", 1.0)) * (1.0 + shared)
					row_p["gold_comp"] = 1.0 + shared
		else:
			var flat_comp: float = 1.0 + extra_ratio
			for row_p in plan:
				row_p["hp_comp"] = float(row_p.get("hp_comp", 1.0)) * flat_comp
				row_p["gold_comp"] = flat_comp
	if w % 5 == 0:
		var b_idx: int = ((w / 5) - 1) % GameData.BOSS_WAVE_ORDER.size()
		var bid: String = GameData.BOSS_WAVE_ORDER[b_idx]
		var boss_loop: int = 2 if (chapter_tier == 2 and loops.size() >= 3) else 0
		var is_dual: bool = (w >= cw + 10) or (ascension_lv >= 7 and w >= 25)
		plan.append({"id": bid, "boss": true, "loop": boss_loop, "dual_affix": is_dual})
	return plan

func scout_next_wave() -> Dictionary:
	if vault_mode or (wave >= GameData.CAMPAIGN_WAVES and not endless_mode):
		return {}
	var plan := plan_wave(wave + 1)
	var counts := {}
	var gates := {}
	var elite := 0
	var aerial := 0
	var vanguard := 0
	var boss_id := ""
	var dual_affix := false
	for spec in plan:
		gates[spec.loop] = int(gates.get(spec.loop, 0)) + 1
		var id: String = spec["id"]
		counts[id] = int(counts.get(id, 0)) + 1
		if spec.get("boss", false) and boss_id == "":
			boss_id = id
			dual_affix = bool(spec.get("dual_affix", false))
		if spec.get("elite", false):
			elite += 1
		if spec.get("vanguard", false):
			vanguard += 1
		if GameData.ENEMIES[id].get("flying", false):
			aerial += 1
	return {"wave":wave + 1, "total":plan.size(), "gates":gates, "counts":counts, "elite":elite, "air":aerial, "vanguard":vanguard, "boss_id":boss_id, "dual_affix":dual_affix}

func summon_bounty_boss() -> bool:
	if not can_summon_bounty():
		return false
	_ensure_optional_boss_unlocked()
	var dep: int = get_bounty_deposit()
	gold -= dep
	bounty_charges = maxi(0, bounty_charges - 1)
	if bounty_cd <= 0.0:
		bounty_cd = get_bounty_cd_duration()
	var esc_t: float = get_bounty_escape_time()
	wave_overtime = maxf(wave_overtime, 26.0 + float(chapter_tier) * 5.0)
	_spawn_enemy({"id": "goblin_bounty", "boss": true, "loop": 0, "bounty": true, "deposit": dep, "escape_timer": esc_t})
	AudioManager.play_special_boss_summon_sfx(false)
	toast_requested.emit(I18n.tf("bounty_summon_bet_toast", [dep, int(esc_t)]), Color(1.0, 0.86, 0.34))
	_mark_hud_dirty()
	return true

func summon_xp_boss() -> bool:
	if not can_summon_xp_boss():
		return false
	_ensure_optional_boss_unlocked()
	xp_boss_charges = maxi(0, xp_boss_charges - 1)
	if xp_boss_cd <= 0.0:
		xp_boss_cd = get_xp_boss_cd_duration()
	_spawn_enemy({"id": "xp_sage", "boss": true, "loop": 0, "xp_boss": true})
	AudioManager.play_special_boss_summon_sfx(true)
	toast_requested.emit(I18n.t("xp_boss_summon_toast"), Color(0.45, 0.94, 1.0))
	_mark_hud_dirty()
	return true

func _spawn_enemy(spec: Dictionary) -> void:
	var eid: String = str(spec.get("id", "ghoul"))
	var meta: Dictionary = GameData.ENEMIES.get(eid, GameData.ENEMIES["ghoul"])
	GameData.mark_enemy_seen(eid)
	var cmeta: Dictionary = GameData.CHAPTERS[chapter_tier]
	var cw: int = GameData.CAMPAIGN_WAVES
	var w_eff: int = maxi(1, wave)
	var end_w: int = maxi(0, w_eff - cw)
	var asc_prog: float = 1.0 if w_eff >= 28 else lerpf(0.30, 1.0, float(w_eff - 1) / 27.0)
	var base_ch_hp: float = float(cmeta["hp_mul"])
	var campaign: bool = not vault_mode and not endless_mode and w_eff <= cw
	if campaign:
		base_ch_hp = float(cmeta.get("campaign_hp_mul", base_ch_hp))
	var hp_mul: float = base_ch_hp * pow(1.12, float(ascension_lv) * asc_prog)
	var wave_scale: float = pow(1.138, float(mini(10, w_eff) - 1))
	if w_eff > 10:
		wave_scale *= pow(1.119 if campaign else 1.125, float(mini(22, w_eff) - 10))
	if w_eff > 22:
		wave_scale *= pow(1.115 if campaign else 1.120, float(mini(cw, w_eff) - 22))
	if w_eff > cw:
		wave_scale *= pow(1.135, float(mini(cw + 15, w_eff) - cw))
	if w_eff > cw + 15:
		wave_scale *= pow(1.145, float(mini(cw + 35, w_eff) - (cw + 15)))
	if w_eff > cw + 35:
		wave_scale *= pow(1.155, float(w_eff - (cw + 35)))
	var is_vault_mob: bool = bool(spec.get("vault_mob", false))
	if vault_mode:
		hp_mul = 1.65 * (1.0 + float(chapter_tier) * 0.25)
		wave_scale = 1.45 * pow(1.145, float(w_eff - 1))
		if eid == "goblin_bounty":
			wave_scale *= 0.32
	var is_elite: bool = bool(spec.get("elite", false))
	var is_boss: bool = (bool(spec.get("boss", false)) or bool(meta.get("boss", false))) and not is_vault_mob
	var dual_affix: bool = bool(spec.get("dual_affix", false))
	var base_unit_hp: float = float(meta["hp"])
	if campaign and is_boss and w_eff >= 15 and eid != "goblin_bounty" and eid != "xp_sage":
		base_unit_hp *= 0.88 if (eid == "frost_wyrm" or eid == "lich_lord") else 0.94
	if w_eff > cw and is_boss and not is_vault_mob and eid != "goblin_bounty" and eid != "xp_sage":
		var mech_m: float = 0.96 if eid == "infernal" else (0.98 if eid == "abom_boss" else (0.95 if eid == "dreadlord" else (0.98 if eid == "frost_wyrm" else (1.02 if eid == "pit_lord" else (1.06 if eid == "magma_titan" else (0.96 if eid == "void_reaper" else 1.05))))))
		base_unit_hp = 7800.0 * mech_m
	var early_hp_ease: float = 1.0
	if not vault_mode and w_eff <= 3:
		early_hp_ease = 0.62 if w_eff == 1 else (0.74 if w_eff == 2 else 0.86)
	var max_hp: float = base_unit_hp * hp_mul * wave_scale * early_hp_ease
	if is_elite:
		max_hp *= 2.05
	var opt_boss_ramp: float = 1.0 + minf(0.28, float(maxi(0, w_eff - 10)) * 0.012)
	if spec.has("hp_comp"):
		max_hp *= float(spec["hp_comp"])
	if not is_vault_mob and (eid == "goblin_bounty" or bool(spec.get("bounty", false))):
		var early_b_ease: float = lerpf(0.60, 1.0, clampf(float(w_eff - BOUNTY_UNLOCK_WAVE) / 12.0, 0.0, 1.0))
		var endless_b_ramp: float = 1.0 + minf(0.40, float(end_w) * 0.014)
		max_hp *= 0.84 * early_b_ease * opt_boss_ramp * endless_b_ramp
	elif not is_vault_mob and (eid == "xp_sage" or bool(spec.get("xp_boss", false))):
		var early_xp_ease: float = lerpf(0.46, 1.0, clampf(float(w_eff - 1) / 9.0, 0.0, 1.0))
		var endless_x_ramp: float = 1.0 + minf(0.30, float(end_w) * 0.01)
		max_hp *= 1.15 * early_xp_ease * opt_boss_ramp * endless_x_ramp
	if dual_affix:
		max_hp *= (1.16 if w_eff < cw + 25 else 1.24)
	var ring_pace: float = 1.24 if chapter_tier == 2 else (1.12 if chapter_tier == 1 else 1.0)
	var asc_spd: float = 1.0 if vault_mode else (1.0 + minf(0.14, float(ascension_lv) * 0.015) * asc_prog)
	var spd: float = float(meta["spd"]) * (1.3 if vault_mode else ring_pace) * asc_spd * float(spec.get("speed_mul", 1.0))
	if is_elite and not vault_mode and w_eff >= 12:
		spd *= 1.05
	if run_mutators.has("frenzy_loop"):
		spd *= 1.25
	if active_anomaly == "blood":
		spd *= 1.18
	elif active_anomaly == "rift" and (is_elite or is_boss):
		max_hp *= 1.08
		if is_elite:
			spd *= 1.10
	elif active_anomaly == "soul":
		max_hp *= 1.12
	var tier_armor: float = 0.0 if vault_mode else float(chapter_tier) * 1.0
	var endless_armor: float = 0.0 if vault_mode else minf(6.0, float(end_w) * 0.16)
	var base_armor: float = maxf(0.0, float(meta["armor"]) - 1.0) if (not vault_mode and w_eff <= 3) else float(meta["armor"])
	var armor: float = base_armor + tier_armor + floorf(float(w_eff) / 6.0) * 0.8 + endless_armor + float(ascension_lv) * 0.40 * asc_prog
	if run_mutators.has("ironclad"):
		armor += 4.0
	if active_anomaly == "soul":
		armor += 2.0
	if dual_affix:
		armor += (2.5 if w_eff < cw + 25 else 3.5)
		spd *= 1.06
	var base_gold: int = int(meta["gold"])
	if vault_mode:
		base_gold = 125 if eid == "goblin_bounty" else 26
		var vault_w_mul: float = 1.0 + minf(1.50, float(w_eff - 1) * 0.06)
		base_gold = int(round(float(base_gold) * (1.0 + float(chapter_tier) * 0.35) * vault_w_mul))
	else:
		var econ_mul: float = float(cmeta.get("econ_mul", 1.0))
		if eid == "goblin_bounty":
			base_gold = 0
		elif eid == "xp_sage":
			base_gold = roundi((10.0 + float(mini(w_eff, cw)) * 0.5) * econ_mul)
		else:
			base_gold = int(round(float(base_gold) * econ_mul))
		if is_elite and not is_boss:
			base_gold = int(round(float(base_gold) * 1.5))
		if eid != "goblin_bounty" and eid != "xp_sage":
			var camp_gold_mul: float = 0.68 if w_eff <= 15 else (0.68 + float(mini(cw, w_eff) - 15) * 0.046)
			if campaign:
				camp_gold_mul = 0.70 + float(maxi(0, w_eff - 15)) * 0.039
			base_gold = int(round(float(base_gold) * camp_gold_mul))
			if w_eff > cw:
				base_gold = int(round(float(base_gold) * (1.0 + float(end_w) * 0.12) * pow(1.025, float(maxi(0, w_eff - (cw + 20))))))
		if spec.has("gold_comp"):
			base_gold = int(round(float(base_gold) * float(spec["gold_comp"])))
		if bool(spec.get("no_gold", false)):
			base_gold = 0
	var lp_idx: int = clampi(int(spec.get("loop", 0)), 0, loops.size() - 1)
	var start_pt: Vector2 = loops[lp_idx][0]
	var regen_wave_scale: float = pow(1.102, float(mini(cw, w_eff) - 1)) * pow(1.08, float(end_w))
	var meta_regen: float = float(meta.get("regen", 0.0))
	var regen_floor: float = (0.012 if dual_affix else 0.010) if eid == "abom_boss" else (0.010 if eid == "abomination" else (0.008 if eid == "troll" else 0.008))
	var raw_flat_regen: float = meta_regen * hp_mul * regen_wave_scale * (1.25 if dual_affix else 1.0)
	var scaled_regen: float = 0.0 if (vault_mode or meta_regen <= 0.0) else clampf(raw_flat_regen, max_hp * regen_floor, max_hp * (regen_floor * 1.35))
	var en: Dictionary = {
		"uid": _next_enemy_uid,
		"id": eid,
		"pos": start_pt,
		"loop": lp_idx,
		"dist": 0.0,
		"laps": 0.0,
		"hp": max_hp,
		"max_hp": max_hp,
		"spd": spd,
		"base_spd": spd,
		"armor": armor,
		"armor_shred": 0.0,
		"gold": base_gold,
		"no_gold": bool(spec.get("no_gold", false)),
		"is_split": bool(spec.get("is_split", false)),
		"regen": scaled_regen,
		"flying": bool(meta.get("flying", false)),
		"evasion": float(meta.get("evasion", 0.0)),
		"boss": is_boss,
		"bounty_boss": (bool(meta.get("bounty_boss", false)) or bool(spec.get("bounty", false))) and not is_vault_mob,
		"deposit": int(spec.get("deposit", 0)),
		"escape_timer": float(spec.get("escape_timer", 0.0)),
		"xp_boss": (bool(meta.get("xp_boss", false)) or bool(spec.get("xp_boss", false))) and not is_vault_mob,
		"elite": is_elite,
		"dual_affix": dual_affix,
		"slow_pct": 0.0,
		"slow_timer": 0.0,
		"freeze_timer": 0.0,
		"stun_timer": 0.0,
		"poison_dps": 0.0,
		"poison_timer": 0.0,
		"anti_heal_timer": 0.0,
		"shock_timer": 0.0,
		"hex_timer": 0.0,
		"cast_cd": 6.5 if is_boss else 999.0,
		"shield": 0.0,
		"max_shield": 0.0,
		"shield_taps": 0,
		"last_hit_pad": -1,
		"anim_t": battle_rng.randf() * 6.0,
		"recoil": 0.0,
		"facing": 1.0,
		"spawn_pop": 0.0 if is_boss else (0.34 if is_elite else 0.22),
		"hp_trail": 1.0,
		"hp_trail_hold": 0.0
	}
	if float(en["escape_timer"]) > 0.0:
		en["escape_duration"] = en["escape_timer"]
	if bool(spec.get("vanguard", false)):
		en["vanguard"] = true
	if is_boss and not is_vault_mob and not bool(en["bounty_boss"]) and not bool(en["xp_boss"]):
		if dual_affix:
			grant_enemy_shield(en, 0.20, 0.25)
		elif eid == "infernal" or eid == "pit_lord" or eid == "magma_titan" or eid == "void_reaper" or eid == "lich_lord":
			grant_enemy_shield(en, 0.15, 0.22)
		if eid == "lich_lord":
			en["phase_shields"] = [0.70, 0.35]
		elif w_eff >= 15:
			en["phase_shields"] = [0.55]
		else:
			en["phase_shields"] = []
	else:
		en["phase_shields"] = []
	if is_elite and not is_boss and not vault_mode:
		_spawn_ring_fx(start_pt, 42.0, Color(0.92, 0.72, 1.0, 0.82), 0.28, 10)
	if is_boss:
		en.cast_anim_timer = 0.0
		if not vault_mode:
			en["spawn_fx_t"] = 0.65
			_death_shake_left = maxf(_death_shake_left, DEATH_SHAKE_TIME * 0.85)
			var b_ink: Color = SOUL_INK.get(eid, Color("ffd44f"))
			_spawn_ring_fx(start_pt, 118.0, Color(b_ink, 0.90), 0.42)
			_spawn_ring_fx(start_pt, 72.0, Color(1.0, 0.92, 0.56, 0.85), 0.30)
			if particles.size() < _particle_cap() - 4:
				for sk_i in range(4):
					var sk_a: float = float(sk_i) * (PI * 0.5) + 0.35
					particles.append({"kind": "sparkle", "pos": start_pt + Vector2(cos(sk_a) * 16.0, sin(sk_a) * 16.0 * PERSP_Y), "vel": Vector2(cos(sk_a) * 86.0, sin(sk_a) * 86.0 * PERSP_Y - 32.0), "col": Color(b_ink, 0.95), "r": 5.0, "t": 0.40, "max_t": 0.40})
			if not bool(en.get("bounty_boss", false)) and not bool(en.get("xp_boss", false)):
				AudioManager.play_boss_arrive_sfx(eid, dual_affix)
	if spec.get("frost_ward", false):
		var end_w_fw: int = maxi(0, w_eff - cw)
		en.slow_pct = 0.5
		en.slow_timer = 3.0 + minf(4.0, float(end_w_fw) * 0.16)
		var ward_shred: float = 3.0 + float(chapter_tier) * 1.5 + minf(10.0, float(maxi(0, w_eff - 15)) * 0.22) + minf(8.0, float(end_w_fw) * 0.25)
		en["armor_shred"] = maxf(float(en.get("armor_shred", 0.0)), ward_shred)
		en["anti_heal_timer"] = maxf(float(en.get("anti_heal_timer", 0.0)), 10.0 + minf(6.0, float(maxi(0, w_eff - 20)) * 0.15))
		en["shock_timer"] = maxf(float(en.get("shock_timer", 0.0)), 7.0 + minf(5.0, float(maxi(0, w_eff - 20)) * 0.12))
		if end_w_fw > 0:
			en["sunder_timer"] = maxf(float(en.get("sunder_timer", 0.0)), 6.0)
		var ward_boss_hit: bool = is_boss and not bool(en["bounty_boss"])
		if ward_boss_hit:
			var had_sh: bool = has_enemy_shield(en)
			if had_sh:
				_chip_enemy_shield(en, false, 0.60 if w_eff >= cw + 25 else 0.40)
				_spawn_float_text(start_pt + Vector2(0.0, -24.0), "❄ 🛡▼", Color(0.68, 0.96, 1.0))
			en["cast_cd"] = float(en["cast_cd"]) + (2.2 if end_w_fw > 0 else 1.5)
			_spawn_ring_fx(start_pt, 62.0, Color(0.68, 0.96, 1.0, 0.92), 0.34, 8)
			if particles.size() < _particle_cap() - 4:
				for fwi in range(4):
					var fwa: float = float(fwi) * (PI * 0.5) + 0.42
					particles.append({"kind": "sparkle", "pos": start_pt + Vector2(0.0, -6.0), "vel": Vector2(cos(fwa) * 74.0, sin(fwa) * 52.0 - 24.0), "r": 3.8, "col": Color(0.82, 0.98, 1.0, 0.95), "t": 0.32, "max_t": 0.32})
		elif particles.size() < _low_prio_particle_cap():
			_spawn_ring_fx(start_pt, 30.0, Color(0.62, 0.94, 1.0, 0.78), 0.24, 8)
		AudioManager.play_frost_ward_trigger_sfx(ward_boss_hit)
	if lp_idx >= 0 and lp_idx < _portal_flash.size():
		_portal_flash[lp_idx] = maxf(_portal_flash[lp_idx], 1.0 if is_boss else 0.55)
	_next_enemy_uid += 1
	enemies.append(en)
	_enemy_by_uid[int(en["uid"])] = en
	_invalidate_frame_enemy_caches()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var safe_delta: float = minf(delta, 0.1)
	_pulse_t += safe_delta
	if battle_paused_by_modal:
		_frame_kick_px = Vector2.ZERO
		_paused_redraw_accum += safe_delta
		if _paused_redraw_accum >= PAUSED_REDRAW_INTERVAL:
			_paused_redraw_accum = 0.0
			_sync_static_layer_xform()
			queue_redraw()
		_flush_hud_dirty()
		return
	_paused_redraw_accum = 0.0
	if not _auto_q_checked and not _quality_user_overridden and DisplayServer.get_name() != "headless":
		_auto_q_frame_count += 1
		_auto_q_dt_sum += safe_delta
		if _auto_q_frame_count >= 180:
			_auto_q_checked = true
			var avg_dt: float = _auto_q_dt_sum / float(_auto_q_frame_count)
			if avg_dt > 0.036 and biome_quality > 0:
				biome_quality = 0
			elif avg_dt > 0.025 and biome_quality > 1:
				biome_quality = 1
	_frame_cache_id = Engine.get_process_frames()
	_cached_active_boss_valid = false
	_cached_blood_frenzy_valid = false
	if biome_quality > 0:
		_biome.elapsed += safe_delta
		var has_boss: bool = not get_active_boss().is_empty()
		var target_tension: float = clampf(float(maxi(0, wave - 10)) / 25.0 * 0.45 + (0.55 if has_boss else 0.0) + (0.18 if soul_overdrive_timer > 0.0 else 0.0), 0.0, 1.0)
		_biome.step_atmosphere(safe_delta, target_tension, active_anomaly, has_boss, soul_overdrive_timer, bullet_time_active)
	var eff_speed: float = 0.25 if bullet_time_active else game_speed
	var dt: float = safe_delta * eff_speed
	if dt <= 0.0:
		_flush_hud_dirty()
		return
	_update_timers(dt)
	_update_spawner(dt)
	_update_enemies(dt)
	_update_hero(dt)
	_update_towers(dt)
	_update_projectiles(dt)
	_update_loot_and_fx(dt)
	_check_wave_or_overflow(dt)
	_update_wave1_auto(safe_delta)
	_frame_kick_px = _death_kick_pixels()
	_draw_kick_px = _frame_kick_px
	_sync_static_layer_xform()
	_draw_kick_px = Vector2.ZERO
	queue_redraw()
	_flush_hud_dirty()

func _update_timers(dt: float) -> void:
	_forge_clock += dt
	if _auto_cast_eval_timer > 0.0:
		_auto_cast_eval_timer = maxf(0.0, _auto_cast_eval_timer - dt)
	for pi in _cast_left.size():
		if _cast_left[pi] > 0.0:
			_cast_left[pi] = maxf(0.0, _cast_left[pi] - dt)
		if _growth_left[pi] > 0.0:
			_growth_left[pi] = maxf(0.0, _growth_left[pi] - dt)
	for li in _portal_flash.size():
		if _portal_flash[li] > 0.0:
			_portal_flash[li] = maxf(0.0, _portal_flash[li] - dt * 2.8)
	if in_wave and soul_overdrive_timer > 0.0:
		var prev_od_t: float = soul_overdrive_timer
		soul_overdrive_timer = maxf(0.0, soul_overdrive_timer - dt)
		if prev_od_t > 3.5 and soul_overdrive_timer <= 3.5:
			AudioManager.play_overdrive_urgent_sfx()
		elif prev_od_t > 0.0 and soul_overdrive_timer <= 0.0:
			AudioManager.play_overdrive_end_sfx()
	var bf_now: bool = in_wave and _is_blood_frenzy_active()
	if bf_now and not _blood_frenzy_was_active:
		AudioManager.play_blood_frenzy_sfx()
	_blood_frenzy_was_active = bf_now
	if in_wave:
		_tick_optional_boss_cd(dt)
	if in_wave and not enemies.is_empty() and combo_timer > 0.0:
		combo_timer = maxf(0.0, combo_timer - dt)
		if combo_timer <= 0.0:
			combo_count = 0
	var cd_mul: float = 1.0
	if str(hero.get("id", "")) == "archmage":
		var am_star_s: int = int(GameData.hero_stars.get("archmage", 1))
		var am_lv_s: int = mini(25, maxi(1, int(hero.get("lv", 1))))
		cd_mul += 0.16 + float(am_star_s - 1) * 0.04 + float(am_lv_s - 1) * 0.005
	if active_anomaly == "rift":
		cd_mul += 0.25
	if soul_overdrive_timer > 0.0:
		cd_mul += 0.25
	cd_mul += _abyss_chrono_cd_bonus(int(relics_owned.get("abyss_chrono", 0)))
	var tome_cd_t: float = _relic_val("arcane_tome", 0.18, 0.06)
	if tome_cd_t > 0.0:
		cd_mul *= (1.0 + tome_cd_t)
	for k in skill_cds.keys():
		var prev_sk_cd: float = float(skill_cds[k])
		if prev_sk_cd > 0.0:
			skill_cds[k] = maxf(0.0, prev_sk_cd - dt * cd_mul)
			if in_wave and float(skill_cds[k]) <= 0.0:
				AudioManager.play_active_skill_ready_sfx(str(k))
	for p in pads:
		if int(p["ice_seal_hp"]) > 0:
			var rem_ice: float = float(p.get("ice_seal_timer", 5.5)) - dt
			p["ice_seal_timer"] = maxf(0.0, rem_ice)
			if rem_ice <= 0.0:
				p["ice_seal_hp"] = 0
				_invalidate_aura_cache()
				_invalidate_pad_draw_caches()
				_spawn_ring_fx(p["pos"], 44.0, Color(0.72, 0.96, 1.0, 0.72), 0.22, 2)
				AudioManager.play_ice_seal_thaw_sfx()
	if vault_mode:
		if vault_prep_timer > 0.0:
			vault_prep_timer = maxf(0.0, vault_prep_timer - dt)
			if vault_prep_timer <= 0.0:
				start_vault_now()
		else:
			vault_timer = maxf(0.0, vault_timer - dt)
			if vault_timer <= 0.0:
				settle_vault_now()

func _update_spawner(dt: float) -> void:
	if spawn_queue.is_empty():
		if vault_mode and vault_prep_timer <= 0.0 and enemies.size() < 34:
			launch_next_wave()
		return
	spawn_timer -= dt
	if spawn_timer <= 0.0:
		var spec: Dictionary = spawn_queue.pop_front()
		_spawn_enemy(spec)
		if spawn_queue.is_empty():
			_frost_portal = -1
		var cw_sp: int = GameData.CAMPAIGN_WAVES
		var creep_loops_sp: int = maxi(1, 2 if chapter_tier == 2 else loops.size())
		var gr_pad: float = (0.06 if (run_mutators.has("greed_rush") and wave >= 14) else 0.0) + (0.04 if (ascension_lv >= 5 and wave >= 18) else 0.0)
		if vault_mode:
			spawn_timer = 0.15
		elif not endless_mode and wave >= 11 and wave <= 14 and not spawn_queue.is_empty():
			# Keep the vanguard spread out so ring coverage matters before the boss.
			spawn_timer = (0.90 if spawn_queue.size() % 5 == 0 else 0.65) + gr_pad
			if creep_loops_sp >= 2:
				spawn_timer *= 0.78
			if run_mutators.has("frenzy_loop"):
				spawn_timer *= 0.85
		elif wave >= 9 and not spawn_queue.is_empty():
			var rem_q: int = spawn_queue.size()
			var next_is_boss: bool = bool(spawn_queue[0].get("boss", false))
			var has_tail_boss: bool = bool(spawn_queue[rem_q - 1].get("boss", false))
			if next_is_boss:
				spawn_timer = 0.45
			else:
				var squad_sz: int = (6 if wave < 20 else 8) if has_tail_boss else (4 if wave < 16 else 5)
				var burst_t: float = clampf(float(wave - 9) / 25.0, 0.0, 1.0)
				var in_burst_iv: float = lerpf(0.24, 0.18, burst_t)
				var squad_gap: float = lerpf(1.35, 1.10, burst_t)
				if wave > cw_sp:
					in_burst_iv = minf(0.24, 0.18 + float(wave - cw_sp) * 0.002)
					squad_gap = minf(1.35, 1.10 + float(wave - cw_sp) * 0.008)
				if creep_loops_sp >= 2:
					in_burst_iv *= 0.92
					squad_gap *= 0.92
				squad_gap += gr_pad * 3.0
				if run_mutators.has("frenzy_loop"):
					in_burst_iv *= 0.85
					squad_gap *= 0.85
				var rem_non_boss: int = (rem_q - 1) if has_tail_boss else rem_q
				var is_squad_break: bool = rem_non_boss > 0 and (rem_non_boss % squad_sz == 0)
				var b_floor: float = 0.14 if run_mutators.has("frenzy_loop") else 0.16
				spawn_timer = maxf(b_floor, squad_gap if is_squad_break else in_burst_iv)
		else:
			var base_iv: float = lerpf(0.62, 0.46, clampf(float(maxi(1, wave) - 1) / 34.0, 0.0, 1.0))
			if wave > cw_sp:
				base_iv = minf(0.58, 0.46 + float(wave - cw_sp) * 0.005)
			if creep_loops_sp >= 2:
				base_iv *= 0.76
			var eff_iv: float = base_iv + gr_pad
			if run_mutators.has("frenzy_loop"):
				eff_iv *= 0.85
			var iv_floor: float = 0.25 if run_mutators.has("frenzy_loop") else (0.34 if creep_loops_sp >= 2 else 0.42)
			spawn_timer = maxf(iv_floor, eff_iv)

func _sample_loop_pos(loop_idx: int, dist: float) -> Vector2:
	var pts: PackedVector2Array = loops[loop_idx]
	var total: float = maxf(1.0, loop_lengths[loop_idx])
	var rem: float = fposmod(dist, total)
	if loop_idx < _loop_cum_lens.size():
		var cum: PackedFloat32Array = _loop_cum_lens[loop_idx]
		var segs: PackedFloat32Array = _loop_seg_lens[loop_idx]
		var seg_count: int = cum.size()
		if seg_count > 0:
			var prev_c: float = 0.0
			for i in range(seg_count):
				var cur_c: float = cum[i]
				if rem <= cur_c or i == seg_count - 1:
					var seg_l: float = maxf(0.001, segs[i])
					var t: float = clampf((rem - prev_c) / seg_l, 0.0, 1.0)
					return pts[i].lerp(pts[i + 1], t)
				prev_c = cur_c
	return pts[0]

func _update_enemies(dt: float) -> void:
	_age_corpses(dt)
	var i: int = enemies.size() - 1
	while i >= 0:
		var en: Dictionary = enemies[i]
		en["recoil"] = maxf(0.0, float(en["recoil"]) - dt * 6.0)
		if bool(en.get("boss", false)) or bool(en.get("elite", false)):
			var cur_hp_r: float = clampf(float(en["hp"]) / maxf(1.0, float(en["max_hp"])), 0.0, 1.0)
			var tr_r: float = float(en.get("hp_trail", cur_hp_r))
			if cur_hp_r >= tr_r:
				en["hp_trail"] = cur_hp_r
				en["hp_trail_hold"] = 0.0
			else:
				var tr_h: float = float(en.get("hp_trail_hold", 0.0))
				if tr_h > 0.0:
					en["hp_trail_hold"] = maxf(0.0, tr_h - dt)
				else:
					en["hp_trail"] = move_toward(tr_r, cur_hp_r, dt * 0.55)
		if float(en["freeze_timer"]) > 0.0:
			en["freeze_timer"] = maxf(0.0, float(en["freeze_timer"]) - dt)
		if float(en["stun_timer"]) > 0.0:
			en["stun_timer"] = maxf(0.0, float(en["stun_timer"]) - dt)
		if float(en.get("cc_immune_timer", 0.0)) > 0.0:
			en["cc_immune_timer"] = maxf(0.0, float(en["cc_immune_timer"]) - dt)
		if float(en.get("cc_dr_window", 0.0)) > 0.0:
			en["cc_dr_window"] = maxf(0.0, float(en["cc_dr_window"]) - dt)
			if float(en["cc_dr_window"]) <= 0.0:
				en["cc_dr_stage"] = 0
		if float(en["slow_timer"]) > 0.0:
			en["slow_timer"] = maxf(0.0, float(en["slow_timer"]) - dt)
			if float(en["slow_timer"]) <= 0.0:
				en["slow_pct"] = 0.0
		if float(en["anti_heal_timer"]) > 0.0:
			en["anti_heal_timer"] = maxf(0.0, float(en["anti_heal_timer"]) - dt)
		if float(en["shock_timer"]) > 0.0:
			en["shock_timer"] = maxf(0.0, float(en["shock_timer"]) - dt)
		if float(en["hex_timer"]) > 0.0:
			en["hex_timer"] = maxf(0.0, float(en["hex_timer"]) - dt)
		if float(en.get("sunder_timer", 0.0)) > 0.0:
			en["sunder_timer"] = maxf(0.0, float(en["sunder_timer"]) - dt)
		if float(en.get("shield_tap_cd", 0.0)) > 0.0:
			en["shield_tap_cd"] = maxf(0.0, float(en["shield_tap_cd"]) - dt)
		if float(en.get("auto_shield_chip_cd", 0.0)) > 0.0:
			en["auto_shield_chip_cd"] = maxf(0.0, float(en["auto_shield_chip_cd"]) - dt)
		if float(en.get("evade_fx_t", 0.0)) > 0.0:
			en["evade_fx_t"] = maxf(0.0, float(en["evade_fx_t"]) - dt)
		if float(en.get("interrupt_fx_t", 0.0)) > 0.0:
			en["interrupt_fx_t"] = maxf(0.0, float(en["interrupt_fx_t"]) - dt)
		var poison_left: float = float(en["poison_timer"])
		if poison_left > 0.0 and float(en["hp"]) > 0.0 and dt > 0.0:
			var poison_dps: float = float(en["poison_dps"])
			var pdmg: float = poison_dps * minf(poison_left, dt)
			if active_bonds.has("toxic_rot"):
				pdmg *= (1.0 + _bond_val("toxic_rot", 0.22))
			_apply_poison_damage(en, pdmg, en.get("poison_sources", {}), poison_dps)
			# A lethal final tick can still trigger death contagion.
			if float(en["hp"]) > 0.0:
				var time_left: float = poison_left - dt
				if time_left <= 0.0 or is_zero_approx(time_left):
					en["poison_timer"] = 0.0
					en["poison_dps"] = 0.0
					en.erase("poison_sources")
					en.erase("plague_contagion")
				else:
					en["poison_timer"] = time_left
		if float(en["regen"]) > 0.0 and float(en["hp"]) > 0.0:
			var heal_mul: float = 0.12 if float(en["anti_heal_timer"]) > 0.0 else 1.0
			en["hp"] = minf(float(en["max_hp"]), float(en["hp"]) + float(en["regen"]) * heal_mul * dt)
		if float(en.get("haste_timer", 0.0)) > 0.0:
			en["haste_timer"] = maxf(0.0, float(en["haste_timer"]) - dt)
		if float(en["freeze_timer"]) <= 0.0 and float(en["stun_timer"]) <= 0.0:
			var cur_spd: float = float(en["spd"]) * (1.25 if float(en.get("haste_timer", 0.0)) > 0.0 else 1.0)
			var fh_slow_b: float = _relic_val("frost_heart", 0.08, 0.04) if float(en["slow_timer"]) > 0.0 else 0.0
			var fh_own: bool = fh_slow_b > 0.0
			var is_boss_sl: bool = bool(en.get("boss", false))
			var sl_cap: float = 0.50 if is_boss_sl else (0.78 if fh_own else 0.72)
			var sl: float = clampf(float(en["slow_pct"]) + fh_slow_b * (0.55 if is_boss_sl else 1.0), 0.0, sl_cap)
			if active_bonds.has("toxic_rot") and float(en["poison_timer"]) > 0.0:
				var tr_sl: float = _bond_val("toxic_rot", 0.12) * (0.55 if is_boss_sl else 1.0)
				sl = clampf(sl + tr_sl, 0.0, 0.50 if is_boss_sl else (0.80 if fh_own else 0.76))
			if bool(en.get("vanguard", false)):
				sl *= VANGUARD_CC_MULT
			cur_spd *= (1.0 - sl)
			# Tie stride cadence to distance, including freezes and slows.
			en["anim_t"] = float(en["anim_t"]) + dt * cur_spd / (16.0 if en["boss"] else 13.0)
			var lp: int = int(en["loop"])
			var prev_pos: Vector2 = en["pos"]
			var new_dist: float = float(en["dist"]) + cur_spd * dt
			en["dist"] = new_dist
			var ref_lap_len: float = minf(2700.0, maxf(1.0, loop_lengths[lp]))
			en["laps"] = new_dist / ref_lap_len
			var next_pos: Vector2 = _sample_loop_pos(lp, new_dist)
			if absf(next_pos.x - prev_pos.x) > 0.15:
				en["facing"] = -1.0 if next_pos.x < prev_pos.x else 1.0
			en["pos"] = next_pos
		if float(en.get("spawn_pop", 0.0)) > 0.0:
			en["spawn_pop"] = maxf(0.0, float(en["spawn_pop"]) - dt)
		if bool(en["boss"]) and float(en["hp"]) > 0.0:
			en.cast_anim_timer = maxf(0.0, float(en.get("cast_anim_timer", 0.0)) - dt)
			if float(en.get("spawn_fx_t", 0.0)) > 0.0:
				en["spawn_fx_t"] = maxf(0.0, float(en["spawn_fx_t"]) - dt)
			var is_stunned_b: bool = float(en["stun_timer"]) > 0.0
			var cc_slow: float = 0.20 if is_stunned_b else 1.0
			en["cast_cd"] = float(en["cast_cd"]) - dt * (1.15 if active_anomaly == "rift" else 1.0) * cc_slow
			if is_stunned_b:
				en["cast_cd"] = maxf(0.05, float(en["cast_cd"]))
			elif float(en["cast_cd"]) <= 0.0:
				en["cast_cd"] = 8.0
				_boss_cast_mechanic(en)
		if float(en.get("escape_timer", 0.0)) > 0.0 and float(en["hp"]) > 0.0:
			en["escape_timer"] = float(en["escape_timer"]) - dt
			if float(en["escape_timer"]) <= 0.0:
				var esc_pos: Vector2 = en["pos"]
				_spawn_ring_fx(esc_pos, 72.0, Color(1.0, 0.42, 0.22, 0.88), 0.36, 4)
				_spawn_float_text(esc_pos + Vector2(0.0, -24.0), I18n.t("bounty_escaped_float"), Color(1.0, 0.48, 0.26))
				toast_requested.emit(I18n.t("bounty_escaped_toast"), Color(1.0, 0.48, 0.26))
				AudioManager.play_sfx("click", -4.0)
				_enemy_by_uid.erase(int(en["uid"]))
				enemies.remove_at(i)
				_invalidate_frame_enemy_caches()
				_mark_hud_dirty()
				i -= 1
				continue
		if float(en["hp"]) <= 0.0:
			_on_enemy_killed(en)
			_enemy_by_uid.erase(int(en["uid"]))
			enemies.remove_at(i)
			_invalidate_frame_enemy_caches()
		i -= 1

func _boss_cast_mechanic(en: Dictionary) -> void:
	en.cast_anim_timer = BOSS_CAST_TIME
	var eid: String = str(en["id"])
	var bpos: Vector2 = en["pos"]
	var tg_arch: int = 1 if (eid == "lich_lord" or eid == "frost_wyrm") else (3 if (eid == "dreadlord" or eid == "void_reaper") else (2 if (eid == "abom_boss" or eid == "pit_lord" or bool(en.get("dual_affix", false))) else 0))
	telegraphs.append({"pos": bpos, "radius": 170.0, "t": 1.2, "max_t": 1.2, "ice": (eid == "lich_lord"), "arch": tg_arch})
	var cast_dampened: bool = false
	if eid == "lich_lord" or bool(en.get("dual_affix", false)):
		var candidates: Array[int] = []
		for pi in range(pads.size()):
			var p: Dictionary = pads[pi]
			if str(p["tower_id"]) != "" and int(p["ice_seal_hp"]) <= 0 and (p["pos"] as Vector2).distance_to(bpos) <= 620.0:
				candidates.append(pi)
		_battle_shuffle(candidates)
		var ll_damp: bool = float(en.get("shock_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
		if ll_damp:
			cast_dampened = true
		var seal_cnt: int = 2 if eid == "lich_lord" else 1
		var sealed_n: int = mini(seal_cnt, candidates.size())
		for k in range(sealed_n):
			var s_pad: Dictionary = pads[candidates[k]]
			s_pad["ice_seal_hp"] = 1
			s_pad["ice_seal_timer"] = 2.6 if ll_damp else 4.2
			var sp_pos: Vector2 = s_pad["pos"]
			_spawn_beam(bpos + Vector2(0.0, -24.0), sp_pos + Vector2(0.0, -14.0), Color(0.54, 0.94, 1.0, 0.90), 4.6, 3)
			_spawn_ring_fx(sp_pos, 48.0, Color(0.56, 0.95, 1.0, 0.88), 0.30, 8)
		if sealed_n > 0:
			_invalidate_aura_cache()
			_invalidate_pad_draw_caches()
			AudioManager.play_ice_seal_lock_sfx()
	if eid == "infernal":
		var inf_damp: bool = float(en.get("sunder_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
		if inf_damp:
			cast_dampened = true
		var inf_sh_added: float = 0.0
		if not inf_damp:
			inf_sh_added = grant_enemy_shield(en, 0.15, 0.22)
		en["slow_timer"] = float(en.get("slow_timer", 0.0)) * (0.65 if inf_damp else 0.35)
		if inf_sh_added > 0.0:
			_spawn_float_text(bpos + Vector2(0.0, -24.0), "🛡+", Color(1.0, 0.54, 0.22))
		elif inf_damp:
			_spawn_float_text(bpos + Vector2(0.0, -24.0), "🛡✖ ⚡▼", Color(0.84, 0.64, 1.0))
		if wave >= 15:
			var is_dual_inf: bool = bool(en.get("dual_affix", false))
			var inf_rad: float = (280.0 if is_dual_inf else 240.0) * (0.80 if inf_damp else 1.0)
			_spawn_ring_fx(bpos, inf_rad, Color(1.0, 0.44, 0.14, 0.72), 0.34, 1)
			for ally_i in enemies:
				if not bool(ally_i.get("boss", false)) and float(ally_i.get("hp", 0.0)) > 0.0 and (ally_i["pos"] as Vector2).distance_to(bpos) <= inf_rad:
					ally_i["haste_timer"] = maxf(float(ally_i.get("haste_timer", 0.0)), 1.0 if inf_damp else 2.0)
					ally_i["armor_shred"] = maxf(0.0, float(ally_i.get("armor_shred", 0.0)) - (0.5 if inf_damp else 2.0))
			var inf_stag: float = (0.65 if is_dual_inf else 0.45) * (0.55 if inf_damp else 1.0)
			for p_inf in pads:
				if str(p_inf["tower_id"]) != "" and int(p_inf["ice_seal_hp"]) <= 0 and (p_inf["pos"] as Vector2).distance_to(bpos) <= 220.0:
					p_inf["cd"] = minf(1.6, float(p_inf.get("cd", 0.0)) + inf_stag)
	elif eid == "goblin_bounty":
		var gb_damp: bool = float(en.get("shock_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
		if gb_damp:
			cast_dampened = true
		en["haste_timer"] = 1.0 if gb_damp else 2.0
		en["slow_timer"] = float(en.get("slow_timer", 0.0)) * (0.75 if gb_damp else 0.50)
		var gb_txt: String = "⚡▼" if gb_damp else "⚡"
		_spawn_float_text(bpos + Vector2(0.0, -24.0), gb_txt, Color(0.84, 0.64, 1.0) if gb_damp else Color(1.0, 0.86, 0.28))
	elif eid == "xp_sage":
		var xp_damp: bool = float(en.get("shock_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
		var xp_sh_block: bool = wave >= 20 and (float(en.get("sunder_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0)
		if xp_damp or xp_sh_block:
			cast_dampened = true
		en["haste_timer"] = 1.0 if xp_damp else 2.0
		var xp_gained: bool = false
		if wave >= 20 and not xp_sh_block:
			xp_gained = grant_enemy_shield(en, 0.12, 0.16) > 0.0
		var xp_txt: String = "🛡+" if xp_gained else ("⚡▼" if (xp_damp or xp_sh_block) else "⚡")
		_spawn_float_text(bpos + Vector2(0.0, -24.0), xp_txt, Color(0.84, 0.64, 1.0) if (xp_damp or xp_sh_block) else Color(0.54, 0.92, 1.0))
	elif eid == "abom_boss":
		var ab_anti: bool = float(en.get("anti_heal_timer", 0.0)) > 0.0
		var ab_shred_damp: bool = float(en.get("sunder_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
		if ab_anti or ab_shred_damp:
			cast_dampened = true
		var heal_mul: float = 0.30 if ab_anti else 1.0
		var heal_amt: float = float(en["max_hp"]) * 0.035 * heal_mul
		en["hp"] = minf(float(en["max_hp"]), float(en["hp"]) + heal_amt)
		en["armor_shred"] = maxf(0.0, float(en.get("armor_shred", 0.0)) - (1.0 if ab_shred_damp else 3.0))
		var ab_heal_c: Color = Color(0.52, 0.98, 0.34, 0.84) if heal_mul >= 0.99 else Color(0.84, 0.56, 0.36, 0.72)
		_spawn_ring_fx(bpos, 68.0, ab_heal_c, 0.36, 3)
		for hi_ab in range(4):
			if particles.size() >= _low_prio_particle_cap():
				break
			var ha_ab: float = float(hi_ab) * (PI * 0.5) + 0.4
			particles.append({"kind": "sparkle", "pos": bpos + Vector2(cos(ha_ab) * 20.0, sin(ha_ab) * 12.0), "vel": Vector2(cos(ha_ab) * 10.0, -48.0), "r": 3.6, "col": ab_heal_c, "t": 0.42, "max_t": 0.42})
		var ab_ftxt: String = ("+%d ▼" % int(round(heal_amt))) if ab_anti else (("+%d 🛡▼" % int(round(heal_amt))) if ab_shred_damp else ("+%d" % int(round(heal_amt))))
		_spawn_float_text(bpos + Vector2(0.0, -24.0), ab_ftxt, Color(0.84, 0.64, 1.0) if (ab_anti or ab_shred_damp) else Color(0.56, 0.96, 0.34))
		if wave >= 10:
			var is_dual_ab: bool = bool(en.get("dual_affix", false))
			var raw_belch: int = (3 if is_dual_ab else 2) - (1 if ab_anti else 0)
			var belch_n: int = mini(raw_belch, maxi(0, get_monster_cap() - 2 - enemies.size()))
			var lp_ab: int = int(en.get("loop", 0))
			var d_ab: float = float(en.get("dist", 0.0))
			for bi_ab in range(belch_n):
				_spawn_enemy({"id": "ghoul", "boss": false, "loop": lp_ab, "hp_comp": 0.55 if is_dual_ab else 0.65, "no_gold": true})
				var spawned_g: Dictionary = enemies[enemies.size() - 1]
				spawned_g["dist"] = maxf(0.0, d_ab - float(bi_ab) * 18.0)
				var land_ab: Vector2 = _sample_loop_pos(lp_ab, float(spawned_g["dist"]))
				spawned_g["pos"] = land_ab
				spawned_g["haste_timer"] = 0.8 if (ab_anti or ab_shred_damp) else 1.6
				if particles.size() < _particle_cap():
					var b_src: Vector2 = bpos + Vector2(0.0, -24.0)
					particles.append({"kind": "orb", "a": b_src, "ctrl": (b_src + land_ab) * 0.5 + Vector2(0.0, -56.0), "b": land_ab, "col": Color(0.58, 0.96, 0.24, 0.94), "r": 5.2, "t": 0.28, "max_t": 0.28})
				_spawn_ring_fx(land_ab, 36.0, Color(0.52, 0.94, 0.24, 0.78), 0.26, 3)
	elif eid == "frost_wyrm":
		var fw_damp: bool = float(en.get("shock_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
		if fw_damp:
			cast_dampened = true
		en["slow_timer"] = float(en.get("slow_timer", 0.0)) * (0.70 if fw_damp else 0.45)
		en["haste_timer"] = maxf(float(en.get("haste_timer", 0.0)), 0.9 if fw_damp else 1.8)
		var fw_rad: float = 210.0 if fw_damp else 260.0
		var fw_chill: float = (0.72 if bool(en.get("dual_affix", false)) else 0.55) * (0.60 if fw_damp else 1.0)
		for p_fw in pads:
			if str(p_fw["tower_id"]) != "" and int(p_fw["ice_seal_hp"]) <= 0 and (p_fw["pos"] as Vector2).distance_to(bpos) <= fw_rad:
				p_fw["cd"] = minf(1.55, float(p_fw.get("cd", 0.0)) + fw_chill)
		_spawn_ring_fx(bpos, fw_rad, Color(0.45, 0.88, 1.0, 0.55), 0.32, 2)
		if fw_damp:
			_spawn_float_text(bpos + Vector2(0.0, -24.0), "❄▼", Color(0.84, 0.64, 1.0))
	elif eid == "dreadlord":
		var is_dual_dl: bool = bool(en.get("dual_affix", false))
		var dl_damp: bool = float(en.get("shock_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0 or float(en.get("anti_heal_timer", 0.0)) > 0.0
		if dl_damp:
			cast_dampened = true
		var dl_heal_pct: float = 0.012 if dl_damp else (0.040 if is_dual_dl else 0.030)
		var dl_heal: float = float(en["max_hp"]) * dl_heal_pct
		en["hp"] = minf(float(en["max_hp"]), float(en["hp"]) + dl_heal)
		en["haste_timer"] = maxf(float(en.get("haste_timer", 0.0)), 0.7 if dl_damp else 1.7)
		_spawn_ring_fx(bpos, 180.0 if dl_damp else 220.0, Color(0.86, 0.32, 0.98, 0.78), 0.36, 4)
		_spawn_float_text(bpos + Vector2(0.0, -26.0), ("+%d ◈▼" % int(round(dl_heal))) if dl_damp else ("+%d ◈" % int(round(dl_heal))), Color(0.84, 0.64, 1.0) if dl_damp else Color(0.96, 0.44, 1.0))
		var raw_shades: int = (2 if is_dual_dl else 1) - (1 if dl_damp else 0)
		var shade_n: int = mini(raw_shades, maxi(0, get_monster_cap() - 2 - enemies.size()))
		var lp_dl: int = int(en.get("loop", 0))
		var d_dl: float = float(en.get("dist", 0.0))
		for sdi in range(shade_n):
			_spawn_enemy({"id": "shade", "boss": false, "loop": lp_dl, "hp_comp": 0.45 if is_dual_dl else 0.52, "no_gold": true})
			var sp_sh: Dictionary = enemies[enemies.size() - 1]
			sp_sh["dist"] = maxf(0.0, d_dl - float(sdi + 1) * 24.0)
			var land_dl: Vector2 = _sample_loop_pos(lp_dl, float(sp_sh["dist"]))
			sp_sh["pos"] = land_dl
			sp_sh["haste_timer"] = 1.4
			_spawn_beam(bpos + Vector2(0.0, -22.0), land_dl, Color(0.88, 0.34, 1.0, 0.90), 3.6, 1)
			_spawn_ring_fx(land_dl, 34.0, Color(0.86, 0.36, 1.0, 0.80), 0.26, 4)
	elif eid == "pit_lord":
		var is_dual_pl: bool = bool(en.get("dual_affix", false))
		var pl_damp: bool = float(en.get("sunder_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
		if pl_damp:
			cast_dampened = true
		var pl_sh_added: float = 0.0
		if not pl_damp:
			pl_sh_added = grant_enemy_shield(en, 0.16 if is_dual_pl else 0.14, 0.24 if is_dual_pl else 0.20)
		en["slow_timer"] = float(en.get("slow_timer", 0.0)) * (0.75 if pl_damp else 0.45)
		var pl_rad: float = (280.0 if is_dual_pl else 255.0) * (0.78 if pl_damp else 1.0)
		_spawn_ring_fx(bpos, pl_rad, Color(0.38, 0.98, 0.42, 0.78), 0.36, 3)
		for ally_p in enemies:
			if not bool(ally_p.get("boss", false)) and float(ally_p.get("hp", 0.0)) > 0.0 and (ally_p["pos"] as Vector2).distance_to(bpos) <= pl_rad:
				ally_p["haste_timer"] = maxf(float(ally_p.get("haste_timer", 0.0)), 1.0 if pl_damp else 2.2)
				ally_p["armor_shred"] = maxf(0.0, float(ally_p.get("armor_shred", 0.0)) - (0.8 if pl_damp else 2.2))
		var pl_stag: float = (0.68 if is_dual_pl else 0.52) * (0.50 if pl_damp else 1.0)
		for p_pl in pads:
			if str(p_pl["tower_id"]) != "" and int(p_pl["ice_seal_hp"]) <= 0 and (p_pl["pos"] as Vector2).distance_to(bpos) <= 235.0:
				p_pl["cd"] = minf(1.6, float(p_pl.get("cd", 0.0)) + pl_stag)
		var pl_txt: String = "🛡+ ⚡" if pl_sh_added > 0.0 else ("🛡✖ ▼" if pl_damp else "⚡")
		_spawn_float_text(bpos + Vector2(0.0, -26.0), pl_txt, Color(0.84, 0.64, 1.0) if pl_damp else Color(0.46, 1.0, 0.48))
	elif eid == "magma_titan":
		var is_dual_mt: bool = bool(en.get("dual_affix", false))
		var mt_damp: bool = float(en.get("sunder_timer", 0.0)) > 0.0 or float(en.get("slow_timer", 0.0)) > 0.0 or float(en.get("freeze_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
		if mt_damp:
			cast_dampened = true
		en["armor_shred"] = maxf(0.0, float(en.get("armor_shred", 0.0)) - (1.2 if mt_damp else 3.5))
		var mt_sh_added: float = 0.0
		if not mt_damp:
			mt_sh_added = grant_enemy_shield(en, 0.18 if is_dual_mt else 0.15, 0.25 if is_dual_mt else 0.22)
		var mt_rad: float = (275.0 if is_dual_mt else 245.0) * (0.78 if mt_damp else 1.0)
		_spawn_ring_fx(bpos, mt_rad, Color(1.0, 0.42, 0.14, 0.84), 0.38, 1)
		_spawn_ring_fx(bpos, mt_rad * 0.56, Color(1.0, 0.78, 0.24, 0.86), 0.28, 1)
		var mt_stag: float = (0.72 if is_dual_mt else 0.56) * (0.50 if mt_damp else 1.0)
		for p_mt in pads:
			if str(p_mt["tower_id"]) != "" and int(p_mt["ice_seal_hp"]) <= 0 and (p_mt["pos"] as Vector2).distance_to(bpos) <= mt_rad:
				p_mt["cd"] = minf(1.65, float(p_mt.get("cd", 0.0)) + mt_stag)
		if not mt_damp:
			var escort_n: int = mini(2 if is_dual_mt else 1, maxi(0, get_monster_cap() - 3 - enemies.size()))
			var lp_mt: int = int(en.get("loop", 0))
			var d_mt: float = float(en.get("dist", 0.0))
			for emi in range(escort_n):
				_spawn_enemy({"id": "knight", "boss": false, "loop": lp_mt, "hp_comp": 0.40 if is_dual_mt else 0.46, "no_gold": true})
				var sp_kn: Dictionary = enemies[enemies.size() - 1]
				sp_kn["dist"] = maxf(0.0, d_mt - float(emi + 1) * 26.0)
				sp_kn["pos"] = _sample_loop_pos(lp_mt, float(sp_kn["dist"]))
				_spawn_ring_fx(sp_kn["pos"], 38.0, Color(1.0, 0.48, 0.18, 0.82), 0.26, 1)
		var mt_txt: String = "★🛡+" if mt_sh_added > 0.0 else ("❄★▼" if mt_damp else "★")
		_spawn_float_text(bpos + Vector2(0.0, -26.0), mt_txt, Color(0.68, 0.90, 1.0) if mt_damp else Color(1.0, 0.54, 0.20))
	elif eid == "void_reaper":
		var is_dual_vr: bool = bool(en.get("dual_affix", false))
		var vr_damp: bool = float(en.get("shock_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
		if vr_damp:
			cast_dampened = true
		en["slow_timer"] = float(en.get("slow_timer", 0.0)) * (0.75 if vr_damp else 0.40)
		en["haste_timer"] = maxf(float(en.get("haste_timer", 0.0)), 0.85 if vr_damp else 1.9)
		var vr_sh_added: float = 0.0
		if not vr_damp:
			vr_sh_added = grant_enemy_shield(en, 0.15 if is_dual_vr else 0.13, 0.22 if is_dual_vr else 0.18)
		_spawn_ring_fx(bpos, 230.0 if vr_damp else 285.0, Color(0.72, 0.46, 1.0, 0.80), 0.36, 4)
		var vr_cands: Array[int] = []
		for pi_vr in range(pads.size()):
			var pv: Dictionary = pads[pi_vr]
			if str(pv["tower_id"]) != "" and int(pv["ice_seal_hp"]) <= 0 and (pv["pos"] as Vector2).distance_to(bpos) <= 420.0:
				vr_cands.append(pi_vr)
		_battle_shuffle(vr_cands)
		var vr_beams: int = mini(3 if is_dual_vr else 2, vr_cands.size())
		var vr_stag: float = (0.85 if is_dual_vr else 0.72) * (0.48 if vr_damp else 1.0)
		for vbi in range(vr_beams):
			var vp: Dictionary = pads[vr_cands[vbi]]
			vp["cd"] = minf(1.85, float(vp.get("cd", 0.0)) + vr_stag)
			_spawn_beam(bpos + Vector2(0.0, -26.0), (vp["pos"] as Vector2) + Vector2(0.0, -14.0), Color(0.76, 0.50, 1.0, 0.92), 4.2, 1)
			_spawn_ring_fx(vp["pos"], 44.0, Color(0.72, 0.52, 1.0, 0.84), 0.28, 4)
		var vr_txt: String = "✦🛡+" if vr_sh_added > 0.0 else ("✦▼" if vr_damp else "✦")
		_spawn_float_text(bpos + Vector2(0.0, -26.0), vr_txt, Color(0.84, 0.64, 1.0) if vr_damp else Color(0.76, 0.58, 1.0))
	elif eid == "lich_lord":
		var is_dual_ll: bool = bool(en.get("dual_affix", false))
		var ll_damp_c: bool = float(en.get("shock_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
		var ll_sh_blocked: bool = float(en.get("sunder_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0
		if ll_damp_c or ll_sh_blocked:
			cast_dampened = true
		var ll_rad: float = (165.0 if is_dual_ll else 150.0) if ll_damp_c else (220.0 if is_dual_ll else 200.0)
		var ll_chill: float = (0.30 if is_dual_ll else 0.20) if ll_damp_c else (0.50 if is_dual_ll else 0.35)
		var ll_cap: float = 1.8 if is_dual_ll else 1.5
		for p_ll in pads:
			if str(p_ll["tower_id"]) != "" and int(p_ll["ice_seal_hp"]) <= 0 and (p_ll["pos"] as Vector2).distance_to(bpos) <= ll_rad:
				p_ll["cd"] = minf(ll_cap, float(p_ll.get("cd", 0.0)) + ll_chill)
		_spawn_ring_fx(bpos, ll_rad, Color(0.48, 0.86, 1.0, 0.62), 0.34, 2)
		if not ll_sh_blocked:
			var ll_sh_added: float = grant_enemy_shield(en, 0.18 if is_dual_ll else 0.14, 0.25 if is_dual_ll else 0.22)
			if ll_sh_added > 0.0:
				_spawn_float_text(bpos + Vector2(0.0, -24.0), "🛡+", Color(0.58, 0.94, 1.0))
		elif ll_sh_blocked:
			_spawn_float_text(bpos + Vector2(0.0, -24.0), "🛡✖", Color(0.84, 0.64, 1.0))
		elif ll_damp_c:
			_spawn_float_text(bpos + Vector2(0.0, -24.0), "❄▼", Color(0.84, 0.64, 1.0))
	if cast_dampened:
		_spawn_ring_fx(bpos, 78.0, Color(0.76, 0.58, 1.0, 0.80), 0.30, 4)
	AudioManager.play_boss_cast_sfx(eid, cast_dampened)

func _get_hero_meta_bonuses() -> Dictionary:
	var active_hid_m: String = str(hero.get("id", GameData.selected_hero))
	var bench_stars_m: int = 0
	for bh_m in GameData.hero_stars.keys():
		if str(bh_m) != active_hid_m:
			bench_stars_m += maxi(0, int(GameData.hero_stars[bh_m]) - 1)
	var atk_lv_m: int = GameData.get_talent_level("atk_mastery")
	var cap_lv_m: int = GameData.get_talent_level("cap_mastery")
	var dmg_pct: float = (float(atk_lv_m) * 0.03 + minf(0.12, float(bench_stars_m) * 0.015) + float(GameData.paragon_lv) * 0.005 + float(_gem_bonuses.get("dmg_pct", 0.0))) * 0.50
	var spd_pct: float = (float(cap_lv_m) * 0.015 + float(GameData.paragon_lv) * 0.003 + float(_gem_bonuses.get("spd_pct", 0.0))) * 0.50
	var crit_rate: float = float(_gem_bonuses.get("crit_rate", 0.0)) * 0.50
	var crit_dmg: float = (float(GameData.paragon_lv) * 0.005 + float(_gem_bonuses.get("crit_dmg", 0.0))) * 0.50
	var armor_pen: float = (float(atk_lv_m) * 0.3 + float(_gem_bonuses.get("armor_pen", 0.0))) * 0.50
	return {
		"dmg_mul": 1.0 + dmg_pct,
		"spd_add": spd_pct,
		"crit_rate": crit_rate,
		"crit_dmg": crit_dmg,
		"armor_pen": armor_pen
	}

func _get_hero_wave_resonance() -> float:
	var cw: int = GameData.CAMPAIGN_WAVES
	var w_eff: int = maxi(1, wave)
	var ch_scale: float = 1.0 + float(chapter_tier) * 0.05
	var w_p1: float = pow(1.068, float(mini(10, w_eff) - 1))
	var w_p2: float = pow(1.076, float(maxi(0, mini(25, w_eff) - 10)))
	var w_p3: float = pow(1.080, float(maxi(0, mini(cw, w_eff) - 25)))
	var w_endless: float = pow(1.045, minf(20.0, float(maxi(0, w_eff - cw))))
	return 0.21 * ch_scale * w_p1 * w_p2 * w_p3 * w_endless

func _pick_hero_auto_target(origin: Vector2, atk_rng: float) -> Dictionary:
	var locked_uid: int = int(hero.get("lock_uid", -1))
	if locked_uid > 0:
		var cur_en: Dictionary = _find_enemy_by_uid(locked_uid)
		if not cur_en.is_empty() and float(cur_en["hp"]) > 0.0:
			var d_cur: float = origin.distance_to(cur_en["pos"])
			var boss_track_r: float = maxf(1100.0, world_w * 0.55)
			var boss_cast_r: float = maxf(1400.0, world_w * 0.85)
			if bool(cur_en["boss"]) and d_cur <= boss_track_r:
				var keep_boss: bool = _has_threat_boss_cast(cur_en) and float(cur_en.get("cast_cd", 99.0)) > 0.0 and float(cur_en.get("cast_cd", 99.0)) < 2.5
				if not keep_boss:
					keep_boss = true
					for b_ov in enemies:
						if float(b_ov["hp"]) > 0.0 and int(b_ov["uid"]) != locked_uid and _has_threat_boss_cast(b_ov) and float(b_ov.get("cast_cd", 99.0)) > 0.0 and float(b_ov.get("cast_cd", 99.0)) < 2.5 and origin.distance_to(b_ov["pos"]) <= boss_cast_r:
							keep_boss = false
							break
				if keep_boss:
					return cur_en
			if d_cur <= atk_rng * 1.12:
				var urgent_boss: bool = false
				for b_chk in enemies:
					if float(b_chk["hp"]) > 0.0 and bool(b_chk.get("boss", false)):
						var bd: float = origin.distance_to(b_chk["pos"])
						if bd <= boss_track_r or (_has_threat_boss_cast(b_chk) and float(b_chk.get("cast_cd", 99.0)) < 2.5 and bd <= boss_cast_r):
							urgent_boss = true
							break
				if not urgent_boss:
					return cur_en
	var best: Dictionary = {}
	var best_sc: float = -1e+18
	for en in enemies:
		if float(en["hp"]) <= 0.0:
			continue
		var epos: Vector2 = en["pos"]
		var d: float = origin.distance_to(epos)
		var sc: float = (-minf(d, 1400.0) * 0.45 if bool(en["boss"]) else -d * 0.58) + minf(340.0, float(en["dist"]) * 0.09)
		if bool(en["boss"]):
			sc += 940.0
			if _has_threat_boss_cast(en) and float(en.get("cast_cd", 99.0)) > 0.0 and float(en.get("cast_cd", 99.0)) < 2.5:
				sc += 620.0
		elif bool(en["elite"]):
			sc += 260.0
		if has_enemy_shield(en):
			sc += 260.0
		if d <= atk_rng:
			sc += 225.0
		if sc > best_sc:
			best_sc = sc
			best = en
	return best

func _try_interrupt_boss_cast(en: Dictionary, delay_sec: float, with_bolt: bool = false) -> bool:
	if not bool(en.get("boss", false)) or float(en.get("hp", 0.0)) <= 0.0:
		return false
	var ccd: float = float(en.get("cast_cd", 99.0))
	if ccd <= 0.0 or ccd >= 2.5:
		return false
	en["cast_cd"] = minf(8.0, ccd + delay_sec)
	en["recoil"] = 1.0
	_add_armor_shred(en, 3.0, 15.0)
	en["shock_timer"] = maxf(float(en.get("shock_timer", 0.0)), 3.0)
	en["sunder_timer"] = maxf(float(en.get("sunder_timer", 0.0)), 4.0)
	en["interrupt_fx_t"] = 0.55
	if _biome != null and _biome.has_method("pulse_skill_flash"):
		_biome.pulse_skill_flash(Color(1.0, 0.88, 0.36), 0.62, en["pos"], 210.0)
	_spawn_ring_fx(en["pos"], 72.0 if with_bolt else 56.0, Color(1.0, 0.82, 0.24, 0.94), 0.34)
	_spawn_ring_fx(en["pos"], 42.0, Color(1.0, 0.96, 0.78, 0.90), 0.22, 4)
	for ii in range(6):
		if particles.size() >= _low_prio_particle_cap():
			break
		var ia: float = (TAU / 6.0) * float(ii) + 0.35
		particles.append({"kind": "sparkle", "pos": (en["pos"] as Vector2) + Vector2(0.0, -10.0), "vel": Vector2(cos(ia) * 74.0, sin(ia) * 52.0 - 38.0), "r": 3.8, "col": Color(1.0, 0.88, 0.36, 0.95), "t": 0.32, "max_t": 0.32})
	if with_bolt:
		_spawn_lightning_bolt(en["pos"] + Vector2(0.0, -135.0), en["pos"], Color(1.0, 0.88, 0.34))
	_spawn_float_text(en["pos"] + Vector2(0.0, -28.0), I18n.t("boss_delay_callout"), Color(1.0, 0.90, 0.36))
	boss_interrupted.emit(str(en.get("id", "")), delay_sec)
	return true

func _find_best_cluster_pos(origin: Vector2, max_cast_range: float, aoe_rad: float, mode: String = "blizzard", use_cache: bool = false) -> Dictionary:
	var cache_key: String = ""
	if use_cache:
		var cur_frame: int = Engine.get_process_frames()
		var en_cnt: int = enemies.size()
		if cur_frame != _cluster_cache_frame or en_cnt != _cluster_cache_enemy_count:
			_cluster_cache_frame = cur_frame
			_cluster_cache_enemy_count = en_cnt
			_cluster_cache.clear()
		cache_key = "%s|%.0f|%.0f|%.0f|%.0f" % [mode, origin.x, origin.y, max_cast_range, aoe_rad]
		if _cluster_cache.has(cache_key):
			return _cluster_cache[cache_key]

	var for_thunder: bool = (mode == "thunder")
	var for_hero_ult: bool = (mode == "hero_ult")
	var best_pos: Vector2 = Vector2.ZERO
	var best_score: float = 0.0
	var has_pos: bool = false
	var aoe_rad_sq: float = aoe_rad * aoe_rad
	var use_range: bool = max_cast_range > 0.0
	var max_range_sq: float = max_cast_range * max_cast_range

	var alive_pos: PackedVector2Array = PackedVector2Array()
	var alive_weight: PackedFloat32Array = PackedFloat32Array()
	var cand_indices: PackedInt32Array = PackedInt32Array()
	var cand_scores: PackedFloat32Array = PackedFloat32Array()
	var max_k: int = 24

	for en in enemies:
		if float(en["hp"]) <= 0.0:
			continue
		var epos: Vector2 = en["pos"]
		var is_any_boss: bool = bool(en["boss"])
		var is_elite: bool = bool(en["elite"])
		var w: float = 3.6 if is_any_boss else (1.8 if is_elite else 1.0)
		var is_threat_cast: bool = is_any_boss and _has_threat_boss_cast(en) and float(en.get("cast_cd", 99.0)) > 0.0 and float(en.get("cast_cd", 99.0)) < 2.5
		if for_thunder:
			if is_threat_cast:
				w += 9.5
			if has_enemy_shield(en):
				w += 2.6
		elif for_hero_ult:
			if has_enemy_shield(en):
				w += 2.4
			if is_threat_cast:
				w += 5.5
		else:
			if is_threat_cast:
				w += 6.8
			if float(en["freeze_timer"]) <= 0.0 and float(en["slow_pct"]) < 0.25:
				w += 0.35
				if float(en.get("evasion", 0.0)) > 0.0:
					w += 0.8
				if float(en.get("spd", 0.0)) >= 125.0 or bool(en.get("flying", false)):
					w += 0.45
			elif float(en["freeze_timer"]) > 0.0:
				w += 0.85
			elif (is_any_boss or is_elite) and float(en.get("slow_timer", 0.0)) > 0.0:
				w += 0.45
			if float(en.get("regen", 0.0)) > 0.0 and float(en.get("anti_heal_timer", 0.0)) <= 0.0:
				w += 2.2 if str(en.get("id", "")) == "abom_boss" else (1.2 if is_elite else 0.5)
		var idx: int = alive_pos.size()
		alive_pos.append(epos)
		alive_weight.append(w)

		if not use_range or origin.distance_squared_to(epos) <= max_range_sq:
			var c_pri: float = float(en["dist"]) * 0.001 + (10000.0 if is_threat_cast else (5000.0 if is_any_boss else (1000.0 if is_elite else 0.0))) + float(en["hp"]) * 0.0001
			if cand_indices.size() < max_k:
				cand_indices.append(idx)
				cand_scores.append(c_pri)
			else:
				var min_slot: int = 0
				var min_pri: float = cand_scores[0]
				for k in range(1, max_k):
					if cand_scores[k] < min_pri:
						min_pri = cand_scores[k]
						min_slot = k
				if c_pri > min_pri:
					cand_indices[min_slot] = idx
					cand_scores[min_slot] = c_pri

	var sealed_pts: Array[Vector2] = []
	var thaw_reach: float = aoe_rad + THAW_REACH
	var thaw_reach_sq: float = thaw_reach * thaw_reach
	if for_thunder:
		for p in pads:
			if int(p["ice_seal_hp"]) > 0:
				sealed_pts.append(p["pos"] as Vector2)

	var alive_n: int = alive_pos.size()
	for ci in cand_indices:
		var cpos: Vector2 = alive_pos[ci]
		var sc: float = 0.0
		for ei in range(alive_n):
			if alive_pos[ei].distance_squared_to(cpos) <= aoe_rad_sq:
				sc += alive_weight[ei]
		if for_thunder and not sealed_pts.is_empty():
			for sp in sealed_pts:
				if sp.distance_squared_to(cpos) <= thaw_reach_sq:
					sc += 7.5
		if sc > best_score:
			best_score = sc
			best_pos = cpos
			has_pos = true

	if for_thunder and not sealed_pts.is_empty():
		var thunder_pts: Array[Vector2] = sealed_pts.duplicate()
		var double_thaw_sq: float = (thaw_reach * 2.0) * (thaw_reach * 2.0)
		for si in range(sealed_pts.size()):
			for sj in range(si + 1, sealed_pts.size()):
				if sealed_pts[si].distance_squared_to(sealed_pts[sj]) <= double_thaw_sq:
					thunder_pts.append((sealed_pts[si] + sealed_pts[sj]) * 0.5)
		for ppos in thunder_pts:
			var ice_sc: float = 0.0
			for sp in sealed_pts:
				if sp.distance_squared_to(ppos) <= thaw_reach_sq:
					ice_sc += 8.0
			for ei in range(alive_n):
				if alive_pos[ei].distance_squared_to(ppos) <= aoe_rad_sq:
					ice_sc += alive_weight[ei]
			if ice_sc > best_score:
				best_score = ice_sc
				best_pos = ppos
				has_pos = true

	var res: Dictionary = {"ok": has_pos, "pos": best_pos, "score": best_score}
	if use_cache:
		_cluster_cache[cache_key] = res
	return res

func _try_auto_cast_skills() -> void:
	if not auto_combat or bullet_time_active or battle_paused_by_modal:
		return
	if enemies.is_empty():
		if in_wave and _auto_skill_gcd <= 0.0 and float(skill_cds.get("thunder", 0.0)) <= 0.0:
			var thaw_only: Dictionary = best_skill_cluster("thunder", true)
			if bool(thaw_only["ok"]) and float(thaw_only["score"]) >= 4.0:
				if cast_skill_at("thunder", thaw_only["pos"]):
					_auto_skill_gcd = 1.05
		return
	var mcap_a: int = get_monster_cap()
	var urgent: bool = enemies.size() >= int(float(mcap_a) * 0.55)
	var has_active_boss_ai: bool = not get_active_boss().is_empty()
	var has_imminent_cast_ai: bool = false
	for en_ic in enemies:
		if float(en_ic["hp"]) > 0.0 and _has_threat_boss_cast(en_ic) and float(en_ic.get("cast_cd", 99.0)) > 0.0 and float(en_ic.get("cast_cd", 99.0)) < 2.5:
			has_imminent_cast_ai = true
			break
	var early_hold_ai: bool = (not vault_mode) and wave <= 2 and not urgent and not has_imminent_cast_ai
	var normal_pack_ready: bool = vault_mode or urgent or has_active_boss_ai or has_imminent_cast_ai or enemies.size() >= 5
	var hid: String = str(hero["id"])
	if float(hero["ult_cd"]) <= 0.0 and not early_hold_ai and normal_pack_ready:
		if hid == "blademaster":
			if not bool(hero.get("dashing", false)):
				var near_sc: float = 0.0
				var hpos: Vector2 = hero["pos"]
				for en in enemies:
					if float(en["hp"]) <= 0.0:
						continue
					var bm_threat_c: bool = _has_threat_boss_cast(en) and float(en.get("cast_cd", 99.0)) > 0.0 and float(en.get("cast_cd", 99.0)) < 2.5
					var bm_chk_r: float = 290.0 if bm_threat_c else 185.0
					if (en["pos"] as Vector2).distance_to(hpos) <= bm_chk_r:
						near_sc += 3.6 if bool(en["boss"]) else (1.8 if bool(en["elite"]) else 1.0)
						if bm_threat_c:
							near_sc += 2.0
						if has_enemy_shield(en):
							near_sc += 2.0
				var req_sc: float = 3.0 if (urgent or has_active_boss_ai) else 5.0
				if near_sc >= req_sc:
					cast_hero_ultimate()
				else:
					var bm_rng_a: float = 680.0 + float(chapter_tier) * 260.0
					var bm_cl_a: Dictionary = _find_best_cluster_pos(hpos, bm_rng_a, 220.0, "hero_ult", true)
					if not bool(bm_cl_a["ok"]) and chapter_tier > 0:
						bm_cl_a = _find_best_cluster_pos(hpos, -1.0, 220.0, "hero_ult", true)
					if bool(bm_cl_a["ok"]) and float(bm_cl_a["score"]) >= maxf(req_sc, 5.2):
						cast_hero_ultimate()
		else:
			var cast_rng: float = 680.0 + float(chapter_tier) * 260.0
			var best_u: Dictionary = _find_best_cluster_pos(hero["pos"], cast_rng, 280.0, "hero_ult", true)
			var req_u: float = 3.0 if (urgent or has_active_boss_ai) else 5.0
			if not (bool(best_u["ok"]) and float(best_u["score"]) >= req_u) and chapter_tier > 0:
				var global_u: Dictionary = _find_best_cluster_pos(hero["pos"], -1.0, 280.0, "hero_ult", true)
				if bool(global_u["ok"]) and float(global_u["score"]) >= maxf(req_u, 5.2):
					best_u = global_u
			if bool(best_u["ok"]) and float(best_u["score"]) >= req_u:
				var cast_pt: Vector2 = best_u["pos"]
				if hid == "shadow_hunter":
					cast_pt = _lead_shadow_hunter_ult_pos(cast_pt)
				cast_hero_ultimate_at(cast_pt)
	var gcd_ready: bool = _auto_skill_gcd <= 0.0
	if frost_gate < 0:
		var sealed_od_cnt: int = 0
		if run_souls >= 5 and float(skill_cds.get("thunder", 0.0)) > 1.5:
			for p_od in pads:
				if int(p_od["ice_seal_hp"]) > 0:
					sealed_od_cnt += 1
		var od_ice_crisis: bool = sealed_od_cnt >= 2
		if od_ice_crisis:
			trigger_soul_overdrive()
		elif soul_overdrive_timer <= 1.0:
			var od_emerg: bool = enemies.size() >= maxi(4, mcap_a - 3) and run_souls >= 4
			var od_end_boss: bool = false
			if run_souls >= 6:
				for en_od in enemies:
					if bool(en_od.get("boss", false)) and not bool(en_od.get("bounty_boss", false)) and not bool(en_od.get("xp_boss", false)) and float(en_od.get("hp", 0.0)) > 0.0:
						if endless_mode or wave == GameData.CAMPAIGN_WAVES or bool(en_od.get("dual_affix", false)) or (wave >= 25 and run_souls >= 8):
							od_end_boss = true
							break
			var od_soul_anom: bool = active_anomaly == "soul" and run_souls >= 5 and enemies.size() >= maxi(6, int(float(mcap_a) * 0.25))
			var od_vault: bool = vault_mode and run_souls >= 3 and enemies.size() >= 8
			if od_emerg or (gcd_ready and (od_end_boss or od_soul_anom or od_vault)):
				trigger_soul_overdrive()
	var lone_boss_endless: bool = endless_mode and wave > GameData.CAMPAIGN_WAVES and enemies.size() <= 3 and not get_active_boss().is_empty()
	var min_skill_sc: float = 3.0 if urgent else (3.5 if lone_boss_endless else (5.5 if (endless_mode and wave > GameData.CAMPAIGN_WAVES) else 5.2))
	var th_ready: bool = float(skill_cds.get("thunder", 0.0)) <= 0.0
	var th_best: Dictionary = best_skill_cluster("thunder", true) if th_ready else {"ok": false, "score": 0.0}
	var th_crisis: bool = enemies.size() >= maxi(4, mcap_a - 5)
	var th_urgent_reason: bool = th_crisis
	if not th_urgent_reason and th_ready:
		for p_th in pads:
			if int(p_th["ice_seal_hp"]) > 0:
				th_urgent_reason = true
				break
	if not th_urgent_reason and th_ready:
		for en_th in enemies:
			if float(en_th["hp"]) <= 0.0:
				continue
			if (_has_threat_boss_cast(en_th) and float(en_th.get("cast_cd", 99.0)) > 0.0 and float(en_th.get("cast_cd", 99.0)) < 2.5) or (bool(en_th.get("boss", false)) and has_enemy_shield(en_th)):
				th_urgent_reason = true
				break
	var hold_for_boss: bool = false
	if th_ready:
		for en_hb in enemies:
			if float(en_hb["hp"]) <= 0.0:
				continue
			if _has_threat_boss_cast(en_hb):
				var hb_cd: float = float(en_hb.get("cast_cd", 99.0))
				if hb_cd >= 2.5 and hb_cd < 4.8:
					hold_for_boss = true
					break
	if th_ready and bool(th_best["ok"]) and ((not early_hold_ai and normal_pack_ready and gcd_ready and not hold_for_boss and float(th_best["score"]) >= 8.0) or (th_urgent_reason and float(th_best["score"]) >= minf(min_skill_sc, 4.5))):
		if cast_skill_at("thunder", th_best["pos"]):
			_auto_skill_gcd = 1.05
			return
	var bl_ready: bool = float(skill_cds.get("blizzard", 0.0)) <= 0.0
	var has_imminent_boss_cast: bool = false
	if bl_ready and not th_ready:
		for en_bl in enemies:
			if float(en_bl["hp"]) <= 0.0:
				continue
			if _has_threat_boss_cast(en_bl) and float(en_bl.get("cast_cd", 99.0)) > 0.0 and float(en_bl.get("cast_cd", 99.0)) < 2.5:
				has_imminent_boss_cast = true
				break
	var bl_urgent_reason: bool = th_crisis or (not th_ready and has_imminent_boss_cast)
	if bl_ready and (bl_urgent_reason or (gcd_ready and not early_hold_ai and normal_pack_ready)):
		var bl_best: Dictionary = best_skill_cluster("blizzard", true)
		var bl_req: float = minf(min_skill_sc, 4.5) if bl_urgent_reason else min_skill_sc
		if bool(bl_best["ok"]) and float(bl_best["score"]) >= bl_req:
			if cast_skill_at("blizzard", bl_best["pos"]):
				_auto_skill_gcd = 1.05
				return
	if not gcd_ready or early_hold_ai or not normal_pack_ready:
		return
	if th_ready and not hold_for_boss and bool(th_best["ok"]) and float(th_best["score"]) >= min_skill_sc:
		if cast_skill_at("thunder", th_best["pos"]):
			_auto_skill_gcd = 1.05
			return

func _update_serpent_wards(dt: float) -> void:
	var wi: int = serpent_wards.size() - 1
	while wi >= 0:
		var w: Dictionary = serpent_wards[wi]
		w["ttl"] = float(w["ttl"]) - dt
		if float(w.get("atk_fx", 0.0)) > 0.0:
			w["atk_fx"] = maxf(0.0, float(w["atk_fx"]) - dt)
		if float(w["ttl"]) <= 0.0:
			var exp_wp: Vector2 = w["pos"]
			_spawn_ring_fx(exp_wp, 28.0, Color(0.52, 0.96, 0.36, 0.56), 0.24, 3)
			_spawn_celebration_fx(exp_wp + Vector2(0.0, -10.0), Color(0.56, 0.98, 0.38, 0.72), 26.0, 4, 0.22)
			AudioManager.play_serpent_ward_expire_sfx()
			serpent_wards.remove_at(wi)
			wi -= 1
			continue
		w["cd"] = float(w["cd"]) - dt
		if float(w["cd"]) <= 0.0 and not enemies.is_empty():
			var wpos: Vector2 = w["pos"]
			var w_hstar: int = int(GameData.hero_stars.get(str(hero.get("id", "shadow_hunter")), 1))
			var w_rng: float = (360.0 + float(chapter_tier) * 35.0) * (1.0 + float(w_hstar - 1) * 0.06) * (1.12 if relics_owned.has("eagle_lens") else 1.0)
			var wtgt: Dictionary = _find_target(wpos, w_rng, true, "boss")
			if not wtgt.is_empty():
				var w_aura: Dictionary = _get_aura_buffs_at(wpos)
				var w_meta: Dictionary = _get_hero_meta_bonuses()
				var w_chrono: int = int(relics_owned.get("abyss_chrono", 0))
				var w_haste: float = (1.0 + float(w_hstar - 1) * 0.06 + float(w_aura["spd"]) + float(w_meta["spd_add"]) + (0.35 if soul_overdrive_timer > 0.0 else 0.0) + (0.25 if active_anomaly == "rift" else 0.0)) * (1.0 + _relic_val("haste_drums", 0.11, 0.04)) * _abyss_chrono_spd_mult(w_chrono)
				w["cd"] = 0.62 / maxf(0.5, minf(3.2, w_haste))
				var w_was_hexed: bool = float(wtgt.get("hex_timer", 0.0)) > 0.0
				wtgt["hex_timer"] = maxf(float(wtgt["hex_timer"]), 3.5)
				_add_armor_shred(wtgt, 0.8, 10.0)
				wtgt["anti_heal_timer"] = maxf(float(wtgt.get("anti_heal_timer", 0.0)), 4.0)
				if has_enemy_shield(wtgt) and float(wtgt.get("auto_shield_chip_cd", 0.0)) <= 0.0:
					wtgt["auto_shield_chip_cd"] = 0.40
					_chip_enemy_shield(wtgt, false, 0.14)
				var w_lv_crit: float = float(mini(25, maxi(1, int(hero.get("lv", 1)))) - 1) * 0.005
				var w_crit_ch: float = 0.14 + w_lv_crit + float(w_hstar - 1) * 0.02 + float(w_aura["crit"]) + float(w_meta["crit_rate"]) + _relic_val("eagle_lens", 0.08, 0.04) + _bond_val("war_volley", 0.10) + _abyss_chrono_crit(w_chrono)
				var w_cm: float = minf(CRIT_MULT_CAP, 1.85 + float(w_hstar - 1) * 0.08 + float(w_meta["crit_dmg"]) + _abyss_chrono_cdmg(w_chrono) + _relic_val("eagle_lens", 0.20, 0.12) + _bond_val("war_volley", 0.20))
				var w_crit: bool = battle_rng.randf() < minf(0.90, w_crit_ch)
				var w_od: float = (1.25 * (1.15 if active_anomaly == "soul" else 1.0)) if soul_overdrive_timer > 0.0 else 1.0
				var w_blood: float = 1.12 if _is_blood_frenzy_active() else 1.0
				var w_base_dmg: float = float(w["dmg"]) * (1.0 + float(w_aura["dmg"])) * w_od * w_blood * (1.15 if w_was_hexed else 1.0)
				var w_dmg: float = w_base_dmg * (w_cm if w_crit else 1.0)
				var w_pct: float = minf(w_base_dmg * 1.1, float(wtgt["max_hp"]) * (0.001 if bool(wtgt.get("boss", false)) else 0.002))
				var w_total: float = w_dmg + w_pct
				w["atk_fx"] = 0.22
				_spawn_beam(wpos + Vector2(0.0, -24.0), wtgt["pos"], Color(0.76, 1.0, 0.44, 0.96) if w_crit else Color(0.52, 0.98, 0.36, 0.92), 4.0 if w_crit else 3.2, 4)
				if w_crit:
					_spawn_crit_fx(wtgt["pos"], w_total, Color(0.64, 1.0, 0.38), int(wtgt["uid"]), bool(wtgt.get("boss", false)) or bool(wtgt.get("elite", false)))
				AudioManager.play_serpent_ward_shot_sfx()
				_apply_damage(wtgt, w_total, "hero", false, float(w["pen"]), false)
		wi -= 1

func _update_hero(dt: float) -> void:
	var hid: String = str(hero["id"])
	var hmeta: Dictionary = GameData.HEROES.get(hid, GameData.HEROES["blademaster"])
	hero["anim_t"] = float(hero["anim_t"]) + dt * 8.5
	var am_cd_b: float = (0.16 + float(int(GameData.hero_stars.get("archmage", 1)) - 1) * 0.04 + float(mini(25, maxi(1, int(hero.get("lv", 1)))) - 1) * 0.005) if hid == "archmage" else 0.0
	var chrono_stacks_h: int = int(relics_owned.get("abyss_chrono", 0))
	var chrono_cd_b: float = _abyss_chrono_cd_bonus(chrono_stacks_h)
	var tome_cd_h: float = 1.0 + _relic_val("arcane_tome", 0.18, 0.06)
	var h_meta_u: Dictionary = _get_hero_meta_bonuses()
	if float(hero["ult_cd"]) > 0.0:
		var prev_ult_cd: float = float(hero["ult_cd"])
		var ult_cd_rate: float = (1.0 + am_cd_b + chrono_cd_b + (0.25 if active_anomaly == "rift" else 0.0) + (0.25 if soul_overdrive_timer > 0.0 else 0.0)) * tome_cd_h
		hero["ult_cd"] = maxf(0.0, prev_ult_cd - dt * ult_cd_rate)
		if prev_ult_cd > 0.0 and float(hero["ult_cd"]) <= 0.0 and in_wave:
			_spawn_ring_fx(hero["pos"], 54.0, Color(1.0, 0.88, 0.34, 0.90), 0.34, 10)
			AudioManager.play_hero_ult_ready_sfx(hid)
	if float(hero.get("atk_anim_timer", 0.0)) > 0.0:
		hero["atk_anim_timer"] = maxf(0.0, float(hero["atk_anim_timer"]) - dt)
	if float(hero.get("dash_cd", 0.0)) > 0.0:
		var prev_dash_cd: float = float(hero["dash_cd"])
		var dash_cd_rate: float = (1.0 + (am_cd_b if hid == "archmage" else 0.0) + chrono_cd_b + (0.25 if active_anomaly == "rift" else 0.0) + (0.25 if soul_overdrive_timer > 0.0 else 0.0)) * tome_cd_h
		hero["dash_cd"] = maxf(0.0, prev_dash_cd - dt * dash_cd_rate)
		if prev_dash_cd > 0.0 and float(hero["dash_cd"]) <= 0.0 and in_wave:
			_spawn_ring_fx((hero["pos"] as Vector2) + Vector2(0.0, 12.0), 34.0, Color(0.56, 0.96, 1.0, 0.78), 0.24)
			AudioManager.play_hero_dash_ready_sfx(hid)
	if float(hero.get("manual_hold_timer", 0.0)) > 0.0:
		hero["manual_hold_timer"] = maxf(0.0, float(hero["manual_hold_timer"]) - dt)
	if _auto_skill_gcd > 0.0:
		_auto_skill_gcd = maxf(0.0, _auto_skill_gcd - dt)

	_update_serpent_wards(dt)

	if float(hero.get("ult_fx_timer", 0.0)) > 0.0:
		hero["ult_fx_timer"] = maxf(0.0, float(hero["ult_fx_timer"]) - dt)
		if hid == "blademaster" and not enemies.is_empty():
			hero["ult_tick_cd"] = float(hero.get("ult_tick_cd", 0.0)) - dt
			if float(hero["ult_tick_cd"]) <= 0.0:
				var lv_u: int = int(hero["lv"])
				var star_u: int = int(GameData.hero_stars.get(hid, 1))
				var aura_u: Dictionary = _get_aura_buffs_at(hero["pos"])
				var spin_haste: float = (1.0 + float(star_u - 1) * 0.06 + float(aura_u["spd"]) + float(h_meta_u["spd_add"]) + (0.35 if soul_overdrive_timer > 0.0 else 0.0) + (0.25 if active_anomaly == "rift" else 0.0)) * (1.0 + _relic_val("haste_drums", 0.11, 0.04)) * _abyss_chrono_spd_mult(chrono_stacks_h)
				hero["ult_tick_cd"] = clampf(0.32 / maxf(1.0, sqrt(spin_haste)), 0.18, 0.32)
				var od_u: float = (1.25 * (1.15 if active_anomaly == "soul" else 1.0)) if soul_overdrive_timer > 0.0 else 1.0
				var tome_u: float = 1.0 + _relic_val("arcane_tome", 0.35, 0.15)
				var wrath_u: int = int(relics_owned.get("abyss_wrath", 0))
				var blood_u: float = 1.12 if _is_blood_frenzy_active() else 1.0
				var xp_ov_u: float = 1.0 + get_xp_overdrive_damage_bonus()
				var spin_base_dmg: float = (10.5 + float(lv_u) * 3.8) * (1.0 + float(star_u - 1) * 0.12) * float(h_meta_u["dmg_mul"]) * (1.0 + float(aura_u["dmg"])) * _get_hero_wave_resonance() * od_u * tome_u * blood_u * xp_ov_u * _abyss_wrath_mult(wrath_u)
				var spin_dmg: float = spin_base_dmg
				var bm_spin_lv_c: float = float(mini(25, maxi(1, lv_u)) - 1) * 0.006
				var bm_spin_crit: float = 0.26 + bm_spin_lv_c + float(star_u - 1) * 0.03 + float(aura_u["crit"]) + float(h_meta_u["crit_rate"]) + _relic_val("eagle_lens", 0.08, 0.04) + _bond_val("war_volley", 0.10) + _abyss_chrono_crit(chrono_stacks_h)
				var spin_crit: bool = battle_rng.randf() < minf(0.88, bm_spin_crit)
				if spin_crit:
					spin_dmg *= minf(CRIT_MULT_CAP, 1.65 + float(star_u - 1) * 0.08 + float(h_meta_u["crit_dmg"]) + _relic_val("eagle_lens", 0.20, 0.12) + _bond_val("war_volley", 0.20) + _abyss_chrono_cdmg(chrono_stacks_h))
				_spawn_ring_fx(hero["pos"], 175.0, Color(1.0, 0.44, 0.20, 0.84) if spin_crit else Color(1.0, 0.38, 0.18, 0.76), 0.24, 13)
				var spin_hits: int = 0
				var first_hit: Vector2 = hero["pos"]
				var first_uid_s: int = -1
				var first_hvt_s: bool = false
				for en_s in enemies:
					if float(en_s["hp"]) > 0.0 and (en_s["pos"] as Vector2).distance_to(hero["pos"]) <= 185.0:
						if spin_hits == 0:
							first_hit = en_s["pos"]
							first_uid_s = int(en_s["uid"])
							first_hvt_s = bool(en_s.get("boss", false)) or bool(en_s.get("elite", false))
						elif bool(en_s.get("boss", false)) or bool(en_s.get("elite", false)):
							first_hvt_s = true
						spin_hits += 1
						en_s["sunder_timer"] = maxf(float(en_s.get("sunder_timer", 0.0)), 4.5)
						if has_enemy_shield(en_s) and float(en_s.get("auto_shield_chip_cd", 0.0)) <= 0.0:
							en_s["auto_shield_chip_cd"] = 0.55
							_chip_enemy_shield(en_s, false, 0.16)
						var bm_pct: float = minf(spin_base_dmg * 1.2, float(en_s["max_hp"]) * (0.001 if bool(en_s.get("boss", false)) else 0.0025))
						_apply_damage(en_s, spin_dmg + bm_pct, "hero", false, float(lv_u) * 0.45 + float(h_meta_u["armor_pen"]) + _abyss_wrath_pen(wrath_u) + 3.0, false)
				if spin_hits > 0:
					if spin_crit:
						_spawn_crit_fx(first_hit, spin_dmg, Color(1.0, 0.88, 0.34), first_uid_s, first_hvt_s)
					AudioManager.play_bladestorm_tick_sfx(spin_crit)
		elif hid == "archmage" and not enemies.is_empty():
			hero["ult_tick_cd"] = float(hero.get("ult_tick_cd", 0.0)) - dt
			if float(hero["ult_tick_cd"]) <= 0.0:
				var am_pos: Vector2 = hero.get("ult_cast_pos", hero["pos"])
				var lv_a: int = int(hero["lv"])
				var star_a: int = int(GameData.hero_stars.get(hid, 1))
				var aura_a: Dictionary = _get_aura_buffs_at(hero["pos"])
				var am_haste: float = (1.0 + float(star_a - 1) * 0.06 + float(aura_a["spd"]) + float(h_meta_u["spd_add"]) + (0.35 if soul_overdrive_timer > 0.0 else 0.0) + (0.25 if active_anomaly == "rift" else 0.0)) * (1.0 + _relic_val("haste_drums", 0.11, 0.04)) * _abyss_chrono_spd_mult(chrono_stacks_h)
				hero["ult_tick_cd"] = clampf(0.46 / maxf(1.0, sqrt(am_haste)), 0.28, 0.46)
				var od_a: float = (1.25 * (1.15 if active_anomaly == "soul" else 1.0)) if soul_overdrive_timer > 0.0 else 1.0
				var tome_a: float = 1.0 + _relic_val("arcane_tome", 0.35, 0.15)
				var wrath_a: int = int(relics_owned.get("abyss_wrath", 0))
				var blood_a: float = 1.12 if _is_blood_frenzy_active() else 1.0
				var xp_ov_a: float = 1.0 + get_xp_overdrive_damage_bonus()
				var after_dmg: float = (8.0 + float(lv_a) * 3.2) * (1.0 + float(star_a - 1) * 0.12) * float(h_meta_u["dmg_mul"]) * (1.0 + float(aura_a["dmg"])) * _get_hero_wave_resonance() * od_a * tome_a * blood_a * xp_ov_a * _abyss_wrath_mult(wrath_a)
				var am_crit_c: float = 0.12 + float(mini(25, maxi(1, lv_a)) - 1) * 0.005 + float(star_a - 1) * 0.02 + float(aura_a["crit"]) + float(h_meta_u["crit_rate"]) + _relic_val("eagle_lens", 0.08, 0.04) + _bond_val("war_volley", 0.10) + _abyss_chrono_crit(chrono_stacks_h)
				var am_crit_m: float = minf(CRIT_MULT_CAP, 1.85 + float(star_a - 1) * 0.08 + float(h_meta_u["crit_dmg"]) + _abyss_chrono_cdmg(chrono_stacks_h) + _relic_val("eagle_lens", 0.20, 0.12) + _bond_val("war_volley", 0.20))
				_spawn_ring_fx(am_pos, 185.0, Color(0.42, 0.88, 1.0, 0.72), 0.26, 2)
				var am_after_hits: int = 0
				for en_a in enemies:
					if float(en_a["hp"]) > 0.0 and (en_a["pos"] as Vector2).distance_to(am_pos) <= 185.0:
						am_after_hits += 1
						var was_chilled_a: bool = float(en_a.get("slow_timer", 0.0)) > 0.0 or float(en_a.get("freeze_timer", 0.0)) > 0.0
						_apply_slow(en_a, 0.35, 2.2)
						en_a["shock_timer"] = maxf(float(en_a.get("shock_timer", 0.0)), 2.5)
						if has_enemy_shield(en_a) and float(en_a.get("auto_shield_chip_cd", 0.0)) <= 0.0:
							en_a["auto_shield_chip_cd"] = 0.55
							_chip_enemy_shield(en_a, false, 0.16)
						var tick_base: float = after_dmg * (1.20 * (1.0 + _bond_val("frost_shatter", 0.15)) if was_chilled_a else 1.0)
						var tick_d: float = tick_base * (am_crit_m if battle_rng.randf() < minf(0.85, am_crit_c) else 1.0)
						var am_pct: float = minf(tick_base * 1.2, float(en_a["max_hp"]) * (0.001 if bool(en_a.get("boss", false)) else 0.0025))
						_apply_damage(en_a, tick_d + am_pct, "hero", true, float(lv_a) * 0.4 + float(h_meta_u["armor_pen"]) + _abyss_wrath_pen(wrath_a) + 2.0, false)
				if am_after_hits > 0:
					AudioManager.play_archmage_aftershock_sfx(am_after_hits)

	var h_star_base: int = int(GameData.hero_stars.get(hid, 1))
	var rng: float = float(hmeta["range"]) * (1.0 + float(h_star_base - 1) * 0.06)
	if relics_owned.has("eagle_lens") and hid != "blademaster":
		rng *= 1.12

	if auto_combat and float(hero.get("manual_hold_timer", 0.0)) <= 0.0:
		hero["ai_timer"] = float(hero.get("ai_timer", 0.0)) - dt
		var lock_en: Dictionary = _find_enemy_by_uid(int(hero.get("lock_uid", -1)))
		if float(hero["ai_timer"]) <= 0.0 or lock_en.is_empty() or float(lock_en["hp"]) <= 0.0:
			hero["ai_timer"] = 0.16
			var picked: Dictionary = _pick_hero_auto_target(hero["pos"], rng)
			if not picked.is_empty():
				hero["lock_uid"] = int(picked["uid"])
				lock_en = picked
			else:
				hero["lock_uid"] = -1
		if not lock_en.is_empty():
			var hpos_cur: Vector2 = hero["pos"]
			var epos_cur: Vector2 = lock_en["pos"]
			var d_en: float = hpos_cur.distance_to(epos_cur)
			var is_melee: bool = (hid == "blademaster")
			var stop_r: float = rng * (0.64 if is_melee else 0.80)
			var chase_r: float = rng * (0.86 if is_melee else 0.94)
			var boss_cast_chase: bool = _has_threat_boss_cast(lock_en) and float(lock_en.get("cast_cd", 99.0)) > 0.0 and float(lock_en.get("cast_cd", 99.0)) < 2.5
			var boss_shield_chase: bool = bool(lock_en.get("boss", false)) and has_enemy_shield(lock_en)
			var boss_urgent_chase: bool = boss_cast_chase or boss_shield_chase
			var lead_p_chk: Vector2 = _sample_loop_pos(int(lock_en["loop"]), float(lock_en["dist"]) + 38.0) if boss_urgent_chase else epos_cur
			var can_interrupt_dash: bool = boss_urgent_chase and float(hero.get("dash_cd", 0.0)) <= 0.0 and d_en > 145.0 and hpos_cur.distance_to(lead_p_chk) > 145.0
			var keep_interrupt_dash: bool = boss_urgent_chase and bool(hero.get("dashing", false))
			if d_en > chase_r or can_interrupt_dash or keep_interrupt_dash:
				var lead_ahead: float = 38.0 if (can_interrupt_dash or keep_interrupt_dash) else (22.0 if is_melee else 10.0)
				var lead_p: Vector2 = _sample_loop_pos(int(lock_en["loop"]), float(lock_en["dist"]) + lead_ahead)
				var dir_from_e: Vector2 = (hpos_cur - lead_p).normalized()
				if dir_from_e.length_squared() < 0.01:
					dir_from_e = Vector2.LEFT
				var standoff_d: float = stop_r * (0.45 if is_melee else 0.82)
				if can_interrupt_dash or keep_interrupt_dash:
					standoff_d = minf(standoff_d, 55.0)
				var desired: Vector2 = lead_p + dir_from_e * standoff_d
				desired = Vector2(clampf(desired.x, 46.0, world_w - 46.0), clampf(desired.y, 76.0, world_h - 76.0))
				hero["target_pos"] = desired
				var dash_trig: float = 145.0 if can_interrupt_dash else (310.0 if boss_urgent_chase else 420.0)
				var dash_dist: float = hpos_cur.distance_to(lead_p) if boss_urgent_chase else hpos_cur.distance_to(desired)
				if dash_dist > dash_trig and float(hero.get("dash_cd", 0.0)) <= 0.0:
					hero["dashing"] = true
					hero["dash_cd"] = (1.8 if relics_owned.has("eagle_lens") else 2.2) if hid == "blademaster" else 3.4
					var ad_col: Color = Color(1.0, 0.48, 0.20, 0.88) if is_melee else (Color(0.42, 0.90, 1.0, 0.88) if hid == "archmage" else Color(0.56, 0.96, 0.42, 0.88))
					_spawn_ring_fx(hpos_cur, 44.0, ad_col, 0.26)
					_spawn_celebration_fx(hpos_cur, ad_col, 38.0, 5, 0.24)
					AudioManager.play_hero_dash_sfx(hid)
			elif not bool(hero["dashing"]) and (not is_melee or d_en <= stop_r):
				hero["target_pos"] = hpos_cur
		elif enemies.is_empty() and not loot_drops.is_empty():
			var nearest_loot: Vector2 = loot_drops[0]["pos"]
			var best_ld: float = (hero["pos"] as Vector2).distance_to(nearest_loot)
			for ld_item in loot_drops:
				var dl: float = (hero["pos"] as Vector2).distance_to(ld_item["pos"])
				if dl < best_ld:
					best_ld = dl
					nearest_loot = ld_item["pos"]
			hero["target_pos"] = Vector2(clampf(nearest_loot.x, 46.0, world_w - 46.0), clampf(nearest_loot.y, 76.0, world_h - 76.0))

	var pos: Vector2 = hero["pos"]
	var tgt: Vector2 = hero["target_pos"]
	var dist_to_tgt: float = pos.distance_to(tgt)
	if dist_to_tgt > 6.0:
		var ch_h_spd: float = 1.0 + float(chapter_tier) * 0.16
		var lv_h_spd: float = 1.0 + float(mini(25, maxi(1, int(hero.get("lv", 1)))) - 1) * 0.008
		var od_h_spd: float = 1.15 if soul_overdrive_timer > 0.0 else 1.0
		var spd: float = float(hmeta["speed"]) * ch_h_spd * lv_h_spd * od_h_spd * (3.4 if bool(hero["dashing"]) else 1.0) * (1.12 if (hid == "blademaster" and relics_owned.has("eagle_lens")) else 1.0)
		var dir: Vector2 = (tgt - pos).normalized()
		hero["facing"] = -1.0 if dir.x < -0.05 else (1.0 if dir.x > 0.05 else float(hero["facing"]))
		var step: float = spd * dt
		if step >= dist_to_tgt:
			hero["pos"] = tgt
			if bool(hero["dashing"]):
				hero["dashing"] = false
				_hero_dash_landing(tgt)
		else:
			hero["pos"] = pos + dir * step
	elif bool(hero["dashing"]):
		hero["dashing"] = false
		_hero_dash_landing(pos)

	var aura_h: Dictionary = _get_aura_buffs_at(hero["pos"])
	var h_spd_mul: float = (1.0 + float(h_star_base - 1) * 0.06 + float(aura_h["spd"]) + float(h_meta_u["spd_add"]) + (0.35 if soul_overdrive_timer > 0.0 else 0.0) + (0.25 if active_anomaly == "rift" else 0.0)) * (1.0 + _relic_val("haste_drums", 0.11, 0.04)) * _abyss_chrono_spd_mult(chrono_stacks_h)
	hero["atk_cd"] = float(hero["atk_cd"]) - dt
	if float(hero["atk_cd"]) <= 0.0 and not enemies.is_empty():
		var target: Dictionary = {}
		var locked_cand: Dictionary = _find_enemy_by_uid(int(hero.get("lock_uid", -1)))
		if not locked_cand.is_empty() and float(locked_cand.get("hp", 0.0)) > 0.0 and (hero["pos"] as Vector2).distance_to(locked_cand["pos"]) <= rng:
			target = locked_cand
		else:
			target = _find_target(hero["pos"], rng, true, "boss")
		if not target.is_empty():
			if locked_cand.is_empty() or not bool(locked_cand.get("boss", false)) or bool(target.get("boss", false)):
				hero["lock_uid"] = int(target["uid"])
			var h_now: Vector2 = hero["pos"]
			var t_now: Vector2 = target["pos"]
			var dx_t: float = t_now.x - h_now.x
			if absf(dx_t) > 3.0:
				hero["facing"] = -1.0 if dx_t < 0.0 else 1.0
			var h_star: int = int(GameData.hero_stars.get(hid, 1))
			var lv: int = int(hero["lv"])
			var od_h: float = (1.25 * (1.15 if active_anomaly == "soul" else 1.0)) if soul_overdrive_timer > 0.0 else 1.0
			var blood_h: float = 1.12 if _is_blood_frenzy_active() else 1.0
			var xp_ov_h: float = 1.0 + get_xp_overdrive_damage_bonus()
			var wrath_h: int = int(relics_owned.get("abyss_wrath", 0))
			var hid_atk_mul: float = 1.35 if hid == "blademaster" else (1.18 if hid == "shadow_hunter" else 1.05)
			var dmg: float = float(hmeta["dmg"]) * hid_atk_mul * (1.0 + float(lv - 1) * 0.14) * (1.0 + float(h_star - 1) * 0.12) * float(h_meta_u["dmg_mul"]) * (1.0 + float(aura_h["dmg"])) * _get_hero_wave_resonance() * od_h * blood_h * xp_ov_h * _abyss_wrath_mult(wrath_h)
			var hero_pen: float = float(lv) * 0.40 + float(h_meta_u["armor_pen"]) + _abyss_wrath_pen(wrath_h)
			hero["atk_cd"] = float(hmeta["rate"]) / maxf(0.4, h_spd_mul)
			hero["atk_anim_timer"] = 0.24
			var swing_dir: Vector2 = (t_now - h_now).normalized()
			hero["atk_lunge_dir"] = swing_dir if swing_dir.length_squared() > 0.01 else Vector2(float(hero["facing"]), 0.0)
			if hid != "archmage":
				_chip_enemy_shield(target, true, 0.16)
			if hid == "blademaster":
				var bm_lv_crit: float = float(mini(25, maxi(1, int(hero.get("lv", 1)))) - 1) * 0.006
				var bm_crit_ch: float = 0.26 + bm_lv_crit + float(h_star - 1) * 0.03 + float(aura_h["crit"]) + float(h_meta_u["crit_rate"]) + _relic_val("eagle_lens", 0.08, 0.04) + _bond_val("war_volley", 0.10) + _abyss_chrono_crit(chrono_stacks_h)
				var is_crit: bool = battle_rng.randf() < minf(0.95, bm_crit_ch)
				if is_crit:
					dmg *= minf(CRIT_MULT_CAP, 1.90 + float(h_star - 1) * 0.08 + float(h_meta_u["crit_dmg"]) + _relic_val("eagle_lens", 0.20, 0.12) + _bond_val("war_volley", 0.20) + _abyss_chrono_cdmg(chrono_stacks_h))
					_add_armor_shred(target, 2.5, 10.0)
					target["sunder_timer"] = maxf(float(target.get("sunder_timer", 0.0)), 4.5)
				else:
					target["sunder_timer"] = maxf(float(target.get("sunder_timer", 0.0)), 3.5)
				var perp: Vector2 = Vector2(-swing_dir.y, swing_dir.x)
				var slash_pts: PackedVector2Array = PackedVector2Array([
					t_now - swing_dir * 14.0 + perp * 28.0,
					t_now + swing_dir * 12.0,
					t_now - swing_dir * 14.0 - perp * 28.0
				])
				if particles.size() < _particle_cap():
					particles.append({"kind": "bolt", "pts": slash_pts, "col": Color(1.0, 0.88, 0.32, 0.95) if is_crit else Color(1.0, 0.46, 0.2, 0.9), "t": 0.18, "max_t": 0.18})
				_spawn_beam(h_now + Vector2(0.0, -8.0), t_now, Color(1.0, 0.72, 0.26, 0.88))
				_spawn_ring_fx(t_now, 54.0 if is_crit else 38.0, Color(1.0, 0.36, 0.18, 0.82), 0.18)
				_apply_damage(target, dmg, "hero", false, hero_pen + 3.0, false)
				for en_c in enemies:
					if float(en_c["hp"]) > 0.0 and int(en_c["uid"]) != int(target["uid"]) and (en_c["pos"] as Vector2).distance_to(t_now) <= 92.0:
						en_c["sunder_timer"] = maxf(float(en_c.get("sunder_timer", 0.0)), 4.0)
						_apply_damage(en_c, dmg * 0.40, "hero", false, hero_pen + 3.0, false)
				if is_crit:
					_spawn_crit_fx(t_now, dmg, Color(1.0, 0.82, 0.24), int(target["uid"]), bool(target.get("boss", false)) or bool(target.get("elite", false)))
				AudioManager.play_hero_attack_sfx("blademaster", is_crit)
			elif hid == "archmage":
				var muzzle: Vector2 = h_now + Vector2(float(hero["facing"]) * 14.0, -14.0)
				_append_projectile({
					"pos": muzzle,
					"prev": muzzle,
					"start": muzzle,
					"tpos": t_now,
					"target_uid": int(target["uid"]),
					"spd": 760.0,
					"dmg": dmg,
					"pen": hero_pen,
					"src": "hero_am",
					"col": Color(0.38, 0.88, 1.0)
				})
				_spawn_ring_fx(muzzle, 18.0, Color(0.45, 0.9, 1.0, 0.7), 0.14)
				AudioManager.play_hero_attack_sfx("archmage", false)
			else:
				var sh_lv_now: int = mini(25, maxi(1, int(hero.get("lv", 1))))
				var sh_crit_ch: float = 0.16 + float(sh_lv_now - 1) * 0.005 + float(h_star - 1) * 0.02 + float(aura_h["crit"]) + float(h_meta_u["crit_rate"]) + _relic_val("eagle_lens", 0.08, 0.04) + _bond_val("war_volley", 0.10) + _abyss_chrono_crit(chrono_stacks_h)
				var sh_crit: bool = battle_rng.randf() < minf(0.90, sh_crit_ch)
				if sh_crit:
					dmg *= minf(CRIT_MULT_CAP, 1.90 + float(h_star - 1) * 0.08 + float(h_meta_u["crit_dmg"]) + _abyss_chrono_cdmg(chrono_stacks_h) + _relic_val("eagle_lens", 0.20, 0.12) + _bond_val("war_volley", 0.20))
				var hand_p: Vector2 = h_now + Vector2(float(hero["facing"]) * 14.0, -12.0)
				_spawn_beam(hand_p, t_now, Color(0.92, 0.56, 1.0, 0.96) if sh_crit else Color(0.78, 0.42, 1.0, 0.92), 3.6 if sh_crit else 2.8, 1)
				var sh_was_hexed: bool = float(target.get("hex_timer", 0.0)) > 0.0
				target["hex_timer"] = maxf(float(target.get("hex_timer", 0.0)), 4.0)
				target["anti_heal_timer"] = maxf(float(target.get("anti_heal_timer", 0.0)), 3.5)
				_add_armor_shred(target, 1.5, 10.0)
				var sh_bounces: int = 2 + (1 if sh_lv_now >= 14 else 0) + (1 if sh_lv_now >= 24 else 0)
				_chain_strike(target, sh_bounces, dmg * (1.15 if sh_was_hexed else 1.0), "hero", hero_pen, 0.72, 0.30)
				if sh_crit:
					_spawn_crit_fx(t_now, dmg, Color(0.86, 0.56, 1.0), int(target["uid"]), bool(target.get("boss", false)) or bool(target.get("elite", false)))
				AudioManager.play_hero_attack_sfx("shadow_hunter", sh_crit)

	if _auto_cast_eval_timer <= 0.0:
		_auto_cast_eval_timer = AUTO_CAST_EVAL_INTERVAL
		_try_auto_cast_skills()

func _hero_dash_landing(pos: Vector2) -> void:
	var d_hid: String = str(hero.get("id", GameData.selected_hero))
	if d_hid == "blademaster":
		_spawn_ring_fx(pos, 138.0, Color(1.0, 0.56, 0.20, 0.88), 0.34, 4)
		_spawn_ring_fx(pos, 86.0, Color(1.0, 0.84, 0.36, 0.82), 0.24, 1)
	elif d_hid == "archmage":
		_spawn_ring_fx(pos, 138.0, Color(0.46, 0.90, 1.0, 0.88), 0.34, 8)
		_spawn_ring_fx(pos, 86.0, Color(0.72, 0.94, 1.0, 0.82), 0.24, 9)
	else:
		_spawn_ring_fx(pos, 138.0, Color(0.78, 0.44, 1.0, 0.88), 0.34, 12)
		_spawn_ring_fx(pos, 86.0, Color(0.56, 0.96, 0.42, 0.82), 0.24, 3)
	_death_shake_left = maxf(_death_shake_left, 0.06)
	var lv: int = int(hero["lv"])
	var h_star_d: int = int(GameData.hero_stars.get(d_hid, 1))
	var aura_d: Dictionary = _get_aura_buffs_at(pos)
	var meta_d: Dictionary = _get_hero_meta_bonuses()
	var od_d: float = (1.25 * (1.15 if active_anomaly == "soul" else 1.0)) if soul_overdrive_timer > 0.0 else 1.0
	var wrath_d: int = int(relics_owned.get("abyss_wrath", 0))
	var blood_d: float = 1.12 if _is_blood_frenzy_active() else 1.0
	var xp_ov_d: float = 1.0 + get_xp_overdrive_damage_bonus()
	var shock_dmg: float = (18.0 + float(lv) * 7.0) * (1.0 + float(h_star_d - 1) * 0.12) * float(meta_d["dmg_mul"]) * (1.0 + float(aura_d["dmg"])) * od_d * blood_d * xp_ov_d * _get_hero_wave_resonance() * _abyss_wrath_mult(wrath_d)
	var hit_cnt: int = 0
	for en in enemies:
		if float(en["hp"]) <= 0.0:
			continue
		if (en["pos"] as Vector2).distance_to(pos) <= 135.0:
			hit_cnt += 1
			_apply_hard_cc(en, "stun", 1.0)
			_try_interrupt_boss_cast(en, 1.5, false)
			_chip_enemy_shield(en, false, 0.25)
			if d_hid == "blademaster":
				en["sunder_timer"] = maxf(float(en.get("sunder_timer", 0.0)), 3.5)
			elif d_hid == "archmage":
				_apply_slow(en, 0.30, 2.5)
				en["shock_timer"] = maxf(float(en.get("shock_timer", 0.0)), 3.0)
			elif d_hid == "shadow_hunter":
				en["hex_timer"] = maxf(float(en.get("hex_timer", 0.0)), 4.0)
				en["anti_heal_timer"] = maxf(float(en.get("anti_heal_timer", 0.0)), 4.0)
				_add_armor_shred(en, 2.0, 10.0)
			_apply_damage(en, shock_dmg, "hero", false, float(lv) * 0.4 + float(meta_d["armor_pen"]) + _abyss_wrath_pen(wrath_d))
	AudioManager.play_hero_dash_land_sfx(d_hid, hit_cnt)

func _lead_shadow_hunter_ult_pos(cast_pt: Vector2) -> Vector2:
	var best_boss: Dictionary = {}
	var best_pri: float = -1.0
	for en_sh in enemies:
		if float(en_sh["hp"]) <= 0.0 or not bool(en_sh.get("boss", false)):
			continue
		var ep_sh: Vector2 = en_sh["pos"]
		if ep_sh.distance_to(cast_pt) > 280.0:
			continue
		var is_wave_b: bool = not bool(en_sh.get("bounty_boss", false)) and not bool(en_sh.get("xp_boss", false))
		var pri: float = (2.0 if is_wave_b else 1.0) + (3.0 if (_has_threat_boss_cast(en_sh) and float(en_sh.get("cast_cd", 99.0)) < 2.5) else 0.0)
		if pri > best_pri:
			best_pri = pri
			best_boss = en_sh
	if best_boss.is_empty():
		return cast_pt
	if float(best_boss.get("freeze_timer", 0.0)) > 0.0 or float(best_boss.get("stun_timer", 0.0)) > 0.0:
		return cast_pt
	var ep_b: Vector2 = best_boss["pos"]
	var cur_track: Vector2 = _sample_loop_pos(int(best_boss["loop"]), float(best_boss["dist"]))
	if ep_b.distance_to(cur_track) > 32.0:
		return cast_pt
	var lead_sh: Vector2 = _sample_loop_pos(int(best_boss["loop"]), float(best_boss["dist"]) + 90.0)
	return Vector2(clampf(lead_sh.x, 56.0, world_w - 56.0), clampf(lead_sh.y, 82.0, world_h - 82.0))

func command_hero_move(world_pos: Vector2) -> void:
	var clamped: Vector2 = Vector2(clampf(world_pos.x, 50.0, world_w - 50.0), clampf(world_pos.y, 82.0, world_h - 82.0))
	var dist: float = (hero["pos"] as Vector2).distance_to(clamped)
	hero["target_pos"] = clamped
	var tap_boss_dash: bool = false
	for en_td in enemies:
		if float(en_td["hp"]) <= 0.0:
			continue
		if (en_td["pos"] as Vector2).distance_to(clamped) <= 135.0:
			if has_enemy_shield(en_td) or (_has_threat_boss_cast(en_td) and float(en_td.get("cast_cd", 99.0)) < 2.5):
				tap_boss_dash = true
				break
	var dash_min_d: float = 145.0 if tap_boss_dash else 380.0
	var already_dashing: bool = bool(hero.get("dashing", false))
	var can_dash: bool = (not already_dashing) and dist > dash_min_d and float(hero.get("dash_cd", 0.0)) <= 0.0
	if can_dash:
		hero["dashing"] = true
		var d_hid: String = str(hero.get("id", ""))
		var is_bm_d: bool = (d_hid == "blademaster")
		hero["dash_cd"] = (1.8 if relics_owned.has("eagle_lens") else 2.2) if is_bm_d else 3.4
		var d_col: Color = Color(1.0, 0.48, 0.20, 0.88) if is_bm_d else (Color(0.42, 0.90, 1.0, 0.88) if d_hid == "archmage" else Color(0.56, 0.96, 0.42, 0.88))
		_spawn_ring_fx(hero["pos"], 44.0, d_col, 0.26)
		_spawn_celebration_fx(hero["pos"], d_col, 38.0, 5, 0.24)
		AudioManager.play_hero_dash_sfx(d_hid)
	elif not already_dashing:
		AudioManager.play_sfx("hero_move", -5.0)
	var m_hid: String = str(hero.get("id", "blademaster"))
	var est_spd: float = float(GameData.HEROES.get(m_hid, GameData.HEROES["blademaster"])["speed"]) * (1.0 + float(chapter_tier) * 0.16)
	hero["manual_hold_timer"] = 6.0 if bool(hero.get("dashing", false)) else clampf(dist / maxf(180.0, est_spd) + 2.0, 6.0, 8.5)
	_spawn_ring_fx(clamped, 28.0, Color(0.45, 0.96, 1.0, 0.85), 0.32)

func cast_hero_ultimate() -> bool:
	if battle_paused_by_modal or float(hero["ult_cd"]) > 0.0 or enemies.is_empty():
		return false
	var hid: String = str(hero["id"])
	if hid == "blademaster":
		var near_bm_sc: float = 0.0
		var has_near_boss: bool = false
		var has_far_threat_boss: bool = false
		var bm_rng_chk: float = 680.0 + float(chapter_tier) * 260.0
		for en_bm in enemies:
			if float(en_bm["hp"]) <= 0.0:
				continue
			var bm_d: float = (en_bm["pos"] as Vector2).distance_to(hero["pos"])
			if bm_d <= 165.0:
				if bool(en_bm.get("boss", false)):
					has_near_boss = true
				near_bm_sc += 3.6 if bool(en_bm.get("boss", false)) else (1.8 if bool(en_bm.get("elite", false)) else 1.0)
			elif bm_d <= bm_rng_chk and _has_threat_boss_cast(en_bm):
				var bm_ccd: float = float(en_bm.get("cast_cd", 99.0))
				if bm_ccd > 0.0 and bm_ccd < 2.5:
					has_far_threat_boss = true
		var has_near_bm: bool = near_bm_sc >= 2.0 and not (has_far_threat_boss and not has_near_boss)
		if not has_near_bm:
			var bm_rng: float = 680.0 + float(chapter_tier) * 260.0
			var bm_c: Dictionary = _find_best_cluster_pos(hero["pos"], bm_rng, 220.0, "hero_ult")
			var bm_dst: Vector2 = hero["pos"]
			var has_bm_dst: bool = false
			if bool(bm_c["ok"]):
				bm_dst = bm_c["pos"]
				has_bm_dst = true
			else:
				var bm_boss: Dictionary = get_active_boss()
				if not bm_boss.is_empty():
					bm_dst = bm_boss["pos"]
					has_bm_dst = true
				else:
					var bm_g: Dictionary = _find_best_cluster_pos(hero["pos"], -1.0, 220.0, "hero_ult")
					if bool(bm_g["ok"]):
						bm_dst = bm_g["pos"]
						has_bm_dst = true
			if has_bm_dst:
				var bm_prev: Vector2 = hero["pos"]
				var bm_clamped: Vector2 = Vector2(clampf(bm_dst.x, 56.0, world_w - 56.0), clampf(bm_dst.y, 82.0, world_h - 82.0))
				_spawn_ring_fx(bm_prev, 42.0, Color(1.0, 0.54, 0.20, 0.84), 0.24, 13)
				_spawn_beam(bm_prev + Vector2(0.0, -10.0), bm_clamped + Vector2(0.0, -10.0), Color(1.0, 0.56, 0.22, 0.88), 4.0, 2)
				AudioManager.play_hero_dash_sfx("blademaster")
				hero["pos"] = bm_clamped
				hero["target_pos"] = bm_clamped
				hero["dashing"] = false
		return cast_hero_ultimate_at(hero["pos"])
	if hid != "blademaster":
		var cast_rng: float = 680.0 + float(chapter_tier) * 260.0
		var best_c: Dictionary = _find_best_cluster_pos(hero["pos"], cast_rng, 280.0, "hero_ult")
		var cast_pt: Vector2 = hero["pos"]
		var has_pt: bool = false
		if bool(best_c["ok"]):
			cast_pt = best_c["pos"]
			has_pt = true
		else:
			var aboss: Dictionary = get_active_boss()
			if not aboss.is_empty():
				cast_pt = aboss["pos"]
				has_pt = true
			else:
				var best_global: Dictionary = _find_best_cluster_pos(hero["pos"], -1.0, 280.0, "hero_ult")
				if bool(best_global["ok"]):
					cast_pt = best_global["pos"]
					has_pt = true
		if has_pt:
			if hid == "shadow_hunter":
				cast_pt = _lead_shadow_hunter_ult_pos(cast_pt)
			return cast_hero_ultimate_at(cast_pt)
	return cast_hero_ultimate_at(hero["pos"])

func cast_hero_ultimate_at(cast_pos: Vector2) -> bool:
	if battle_paused_by_modal or float(hero["ult_cd"]) > 0.0 or enemies.is_empty():
		return false
	var has_alive_ult: bool = false
	for en_chk in enemies:
		if float(en_chk["hp"]) > 0.0:
			has_alive_ult = true
			break
	if not has_alive_ult:
		return false
	hero["ult_cd"] = float(hero["ult_max_cd"])
	hero["ult_fx_timer"] = HERO_CAST_FX_TIME
	var hid: String = str(hero["id"])
	hero["ult_tick_cd"] = 0.34 if hid == "blademaster" else 0.48
	var center: Vector2 = hero["pos"] if hid == "blademaster" else cast_pos
	hero["ult_cast_pos"] = center
	var lv: int = int(hero["lv"])
	var h_star: int = int(GameData.hero_stars.get(hid, 1))
	var aura_u: Dictionary = _get_aura_buffs_at(hero["pos"])
	var meta_u: Dictionary = _get_hero_meta_bonuses()
	var chrono_ult: int = int(relics_owned.get("abyss_chrono", 0))
	var ult_amp: float = (1.0 + _relic_val("arcane_tome", 0.35, 0.15)) * (1.0 + float(aura_u["dmg"]))
	var od_ult: float = (1.25 * (1.15 if active_anomaly == "soul" else 1.0)) if soul_overdrive_timer > 0.0 else 1.0
	var wrath_ult: int = int(relics_owned.get("abyss_wrath", 0))
	var blood_ult: float = 1.12 if _is_blood_frenzy_active() else 1.0
	var xp_ov_ult: float = 1.0 + get_xp_overdrive_damage_bonus()
	var base_ult: float = (48.0 + float(lv) * 16.0) * (1.0 + float(h_star - 1) * 0.12) * float(meta_u["dmg_mul"]) * _get_hero_wave_resonance() * ult_amp * od_ult * blood_ult * xp_ov_ult * _abyss_wrath_mult(wrath_ult)
	if hid == "blademaster":
		base_ult *= 1.20
	elif hid == "shadow_hunter":
		base_ult *= 0.85
	elif hid == "archmage":
		base_ult *= 0.98
	var rad: float = 220.0
	var ring_col: Color = Color(1.0, 0.45, 0.18, 0.88) if hid == "blademaster" else (Color(0.38, 0.86, 1.0, 0.9) if hid == "archmage" else Color(0.62, 0.98, 0.38, 0.88))
	particles.append({"kind": "ring", "pos": center, "r": rad, "col": ring_col, "t": 0.85, "max_t": 0.85, "stamp_hid": hid})
	_spawn_ring_fx(center, rad * 0.58, ring_col.lightened(0.25), 0.42)
	var am_ult_hits: int = 0
	for en in enemies:
		if float(en["hp"]) <= 0.0:
			continue
		var epos: Vector2 = en["pos"]
		if epos.distance_to(center) <= rad:
			var pct_cap: float = base_ult * 1.6
			var pct_bonus: float = minf(pct_cap, float(en["max_hp"]) * (0.005 if bool(en["boss"]) else 0.008))
			var ult_hit_d: float = base_ult + pct_bonus
			if hid == "archmage":
				am_ult_hits += 1
				if float(en.get("slow_timer", 0.0)) > 0.0 or float(en.get("freeze_timer", 0.0)) > 0.0:
					ult_hit_d *= 1.28 * (1.0 + _bond_val("frost_shatter", 0.15))
				var am_crit_c: float = 0.12 + float(mini(25, maxi(1, lv)) - 1) * 0.005 + float(h_star - 1) * 0.02 + float(aura_u["crit"]) + float(meta_u["crit_rate"]) + _relic_val("eagle_lens", 0.08, 0.04) + _bond_val("war_volley", 0.10) + _abyss_chrono_crit(chrono_ult)
				if battle_rng.randf() < minf(0.90, am_crit_c):
					ult_hit_d *= minf(CRIT_MULT_CAP, 1.85 + float(h_star - 1) * 0.08 + float(meta_u["crit_dmg"]) + _abyss_chrono_cdmg(chrono_ult) + _relic_val("eagle_lens", 0.20, 0.12) + _bond_val("war_volley", 0.20))
			elif hid == "shadow_hunter":
				var sh_crit_c: float = 0.16 + float(mini(25, maxi(1, lv)) - 1) * 0.005 + float(h_star - 1) * 0.02 + float(aura_u["crit"]) + float(meta_u["crit_rate"]) + _relic_val("eagle_lens", 0.08, 0.04) + _bond_val("war_volley", 0.10) + _abyss_chrono_crit(chrono_ult)
				if battle_rng.randf() < minf(0.90, sh_crit_c):
					ult_hit_d *= minf(CRIT_MULT_CAP, 1.90 + float(h_star - 1) * 0.08 + float(meta_u["crit_dmg"]) + _abyss_chrono_cdmg(chrono_ult) + _relic_val("eagle_lens", 0.20, 0.12) + _bond_val("war_volley", 0.20))
			elif hid == "blademaster":
				var bm_ult_crit: float = 0.26 + float(mini(25, maxi(1, lv)) - 1) * 0.006 + float(h_star - 1) * 0.03 + float(aura_u["crit"]) + float(meta_u["crit_rate"]) + _relic_val("eagle_lens", 0.08, 0.04) + _bond_val("war_volley", 0.10) + _abyss_chrono_crit(chrono_ult)
				if battle_rng.randf() < minf(0.95, bm_ult_crit):
					ult_hit_d *= minf(CRIT_MULT_CAP, 1.90 + float(h_star - 1) * 0.08 + float(meta_u["crit_dmg"]) + _abyss_chrono_cdmg(chrono_ult) + _relic_val("eagle_lens", 0.20, 0.12) + _bond_val("war_volley", 0.20))
			if hid == "archmage":
				_add_armor_shred(en, 3.0, 10.0)
				_apply_slow(en, 0.40, 3.5)
				_apply_hard_cc(en, "freeze", 0.75)
				en["shock_timer"] = maxf(float(en.get("shock_timer", 0.0)), 4.5)
				_spawn_beam(epos + Vector2(-28.0, -150.0), epos, Color(0.48, 0.9, 1.0, 0.92), 4.2, 3)
				_try_interrupt_boss_cast(en, 1.4, false)
			elif hid == "shadow_hunter":
				en["hex_timer"] = maxf(float(en.get("hex_timer", 0.0)), 6.0)
				_add_armor_shred(en, 2.5, 10.0)
				en["anti_heal_timer"] = maxf(float(en.get("anti_heal_timer", 0.0)), 6.0)
				_try_interrupt_boss_cast(en, 1.4, false)
			elif hid == "blademaster":
				_apply_hard_cc(en, "stun", 1.2)
				en["shock_timer"] = maxf(float(en.get("shock_timer", 0.0)), 3.0)
				en["sunder_timer"] = maxf(float(en.get("sunder_timer", 0.0)), 5.0)
				_try_interrupt_boss_cast(en, 1.8, false)
			_chip_enemy_shield(en, true, 0.35)
			_apply_damage(en, ult_hit_d, "hero", hid == "archmage", float(lv) * 0.45 + float(meta_u["armor_pen"]) + _abyss_wrath_pen(wrath_ult), false)
	if hid == "archmage" and am_ult_hits > 0:
		for sk_am in skill_cds.keys():
			var prev_am_cd: float = float(skill_cds[sk_am])
			if prev_am_cd > 0.0:
				skill_cds[sk_am] = maxf(0.0, prev_am_cd - (1.5 + float(h_star - 1) * 0.25))
				if in_wave and float(skill_cds[sk_am]) <= 0.0:
					AudioManager.play_active_skill_ready_sfx(str(sk_am))
	if hid == "shadow_hunter":
		var ward_tome: float = 1.0 + _relic_val("arcane_tome", 0.35, 0.15)
		var ward_dmg: float = (5.0 + float(lv) * 1.55) * (1.0 + float(h_star - 1) * 0.12) * float(meta_u["dmg_mul"]) * _get_hero_wave_resonance() * xp_ov_ult * ward_tome * _abyss_wrath_mult(wrath_ult)
		for wi in range(3):
			var ang: float = float(wi) * (TAU / 3.0) - PI * 0.5
			var raw_wpt: Vector2 = center + Vector2(cos(ang), sin(ang)) * 64.0
			var w_pt: Vector2 = Vector2(clampf(raw_wpt.x, 46.0, world_w - 46.0), clampf(raw_wpt.y, 76.0, world_h - 76.0))
			var w_ttl_init: float = 5.5 + float(h_star - 1) * 0.3
			serpent_wards.append({"pos": w_pt, "ttl": w_ttl_init, "max_ttl": w_ttl_init, "atk_fx": 0.0, "cd": 0.12 * float(wi), "dmg": ward_dmg, "pen": float(lv) * 0.4 + float(meta_u["armor_pen"]) + _abyss_wrath_pen(wrath_ult)})
	_spawn_float_text(center + Vector2(0.0, -28.0), I18n.pick(GameData.HEROES[hid], "ult_name") + "!", ring_col.lightened(0.3))
	if _biome != null:
		_biome.pulse_skill_flash(ring_col, 0.55, center, 250.0)
	AudioManager.play_hero_ult_sfx(hid)
	_mark_hud_dirty()
	return true

func _bond_val(bid: String, full_val: float) -> float:
	return full_val * float(_bond_strength.get(bid, 0.0))

func _lv_dmg_mult(lv: int) -> float:
	if lv <= 1:
		return 1.0
	if lv == 2:
		return 1.62
	if lv == 3:
		return 2.50
	if lv == 4:
		return 3.55
	return 4.65

func _star_dmg_mult(star_lv: int) -> float:
	if star_lv <= 0:
		return 1.0
	return pow(1.11, float(mini(10, star_lv))) * pow(1.08, float(maxi(0, star_lv - 10)))

func _abyss_step_bonus(stacks: int, s1: float, s2: float, s3: float) -> float:
	if stacks <= 0:
		return 0.0
	var a: int = mini(3, stacks)
	var b: int = mini(3, maxi(0, stacks - 3))
	var c: int = maxi(0, stacks - 6)
	return float(a) * s1 + float(b) * s2 + float(c) * s3

func _abyss_wrath_mult(stacks: int) -> float:
	return 1.0 + _abyss_step_bonus(stacks, 0.10, 0.06, 0.03)

func _abyss_wrath_pen(stacks: int) -> float:
	return minf(9.0, float(maxi(0, stacks)) * 1.5)

func _abyss_chrono_spd_mult(stacks: int) -> float:
	return 1.0 + _abyss_step_bonus(stacks, 0.08, 0.05, 0.025)

func _abyss_chrono_crit(stacks: int) -> float:
	return minf(0.24, float(maxi(0, stacks)) * 0.04)

func _abyss_chrono_cdmg(stacks: int) -> float:
	return minf(0.90, float(maxi(0, stacks)) * 0.15)

func _abyss_chrono_cd_bonus(stacks: int) -> float:
	return minf(0.42, float(maxi(0, stacks)) * 0.06)

func _abyss_starforge_mult(stacks: int, star_lv: int) -> float:
	if stacks <= 0 or star_lv <= 0:
		return 1.0
	var star_ratio: float = clampf(float(star_lv) / 10.0, 0.35, 1.0)
	return 1.0 + _abyss_step_bonus(stacks, 0.08, 0.05, 0.025) * star_ratio

func _relic_lv(rid: String) -> int:
	return mini(MAX_NORMAL_RELIC_LV, int(relics_owned.get(rid, 0)))

func _relic_val(rid: String, lv1: float, per_extra: float) -> float:
	var rlv: int = _relic_lv(rid)
	if rlv <= 0:
		return 0.0
	return lv1 + float(rlv - 1) * per_extra

func _normal_relic_count() -> int:
	var cnt: int = 0
	for k in relics_owned.keys():
		var rk: String = str(k)
		if rk.begins_with("abyss_") or rk == "xp_overdrive":
			continue
		if int(relics_owned[k]) > 0:
			cnt += 1
	return cnt

func _recompute_bonds() -> void:
	var prev_bonds: Array[String] = active_bonds.duplicate()
	active_bonds.clear()
	_bond_strength.clear()
	_mythic_counts.clear()
	var max_lv_by_tid: Dictionary = {}
	for p in pads:
		var tid: String = str(p["tower_id"])
		if tid == "":
			continue
		var mid: String = str(p["mythic_id"])
		if mid != "":
			_mythic_counts[mid] = int(_mythic_counts.get(mid, 0)) + 1
			var mp1: String = str(p["p1"])
			var mp2: String = str(p["p2"])
			max_lv_by_tid[mp1] = maxi(int(max_lv_by_tid.get(mp1, 0)), 6)
			max_lv_by_tid[mp2] = maxi(int(max_lv_by_tid.get(mp2, 0)), 6)
		else:
			max_lv_by_tid[tid] = maxi(int(max_lv_by_tid.get(tid, 0)), int(p["level"]))
	var ez_combat_cnt: int = 0
	for p_ez in pads:
		var ez_tid: String = str(p_ez["tower_id"])
		if bool(p_ez.get("econ_zone", false)) and ez_tid != "" and (ez_tid != "aura" or str(p_ez["mythic_id"]) != ""):
			ez_combat_cnt += 1
	_econ_zone_bonus = minf(0.18, float(ez_combat_cnt) * 0.03)
	var newly_unlocked_bonds: Array[Dictionary] = []
	for b in GameData.BONDS:
		var req: Array = b["req"]
		var r0_lv: int = int(max_lv_by_tid.get(str(req[0]), 0))
		var r1_lv: int = int(max_lv_by_tid.get(str(req[1]), 0))
		if r0_lv > 0 and r1_lv > 0:
			var bid: String = str(b["id"])
			active_bonds.append(bid)
			_bond_strength[bid] = 1.0 if (r0_lv >= 5 and r1_lv >= 5) else (0.70 if (r0_lv >= 3 and r1_lv >= 3) else 0.35)
			if not prev_bonds.has(bid):
				newly_unlocked_bonds.append(b)
	if not newly_unlocked_bonds.is_empty() and wave >= 1 and not pads.is_empty():
		AudioManager.play_bond_activate_sfx()
		for nb in newly_unlocked_bonds:
			var req_b: Array = nb["req"]
			var r0: String = str(req_b[0])
			var r1: String = str(req_b[1])
			var pos_a: Vector2 = Vector2.ZERO
			var pos_b: Vector2 = Vector2.ZERO
			var has_a: bool = false
			var has_b: bool = false
			for p_bn in pads:
				var t_bn: String = str(p_bn["tower_id"])
				if t_bn == "":
					continue
				var m_bn: String = str(p_bn["mythic_id"])
				var matches_0: bool = (t_bn == r0) or (m_bn != "" and (str(p_bn["p1"]) == r0 or str(p_bn["p2"]) == r0))
				var matches_1: bool = (t_bn == r1) or (m_bn != "" and (str(p_bn["p1"]) == r1 or str(p_bn["p2"]) == r1))
				if matches_0 and not has_a:
					pos_a = p_bn["pos"]
					has_a = true
				elif matches_1 and not has_b:
					pos_b = p_bn["pos"]
					has_b = true
			if has_a and has_b:
				_spawn_beam(pos_a + Vector2(0.0, -18.0), pos_b + Vector2(0.0, -18.0), Color(1.0, 0.88, 0.36, 0.92), 4.0, 2)
				_spawn_ring_fx(pos_a, 44.0, Color(1.0, 0.88, 0.36, 0.88), 0.34, 10)
				_spawn_ring_fx(pos_b, 44.0, Color(1.0, 0.88, 0.36, 0.88), 0.34, 10)
				_spawn_float_text((pos_a + pos_b) * 0.5 + Vector2(0.0, -28.0), "✦ " + I18n.pick(nb, "name"), Color(1.0, 0.92, 0.42), 2)
	_fusion_pairs.clear()
	for i_fp in range(pads.size()):
		var pa: Dictionary = pads[i_fp]
		if str(pa["tower_id"]) == "" or str(pa["mythic_id"]) != "" or int(pa["level"]) < 5:
			continue
		var ta: String = str(pa["tower_id"])
		var pa_pos: Vector2 = pa["pos"]
		for j_fp in range(i_fp + 1, pads.size()):
			var pb: Dictionary = pads[j_fp]
			if str(pb["tower_id"]) == "" or str(pb["mythic_id"]) != "" or int(pb["level"]) < 5:
				continue
			if pa_pos.distance_to(pb["pos"]) > 275.0:
				continue
			var tb: String = str(pb["tower_id"])
			for m_fp in GameData.MYTHIC_TOWERS.keys():
				var md_fp: Dictionary = GameData.MYTHIC_TOWERS[m_fp]
				if (str(md_fp["p1"]) == ta and str(md_fp["p2"]) == tb) or (str(md_fp["p1"]) == tb and str(md_fp["p2"]) == ta):
					_fusion_pairs.append({"a": i_fp, "b": j_fp, "mythic": str(m_fp), "col": md_fp["color"]})
					break
	_invalidate_aura_cache()
	_invalidate_pad_draw_caches()

func _ensure_pad_aura_cache() -> void:
	if not _pad_aura_dirty and _pad_aura_cache.size() == pads.size():
		return
	_pad_aura_cache.resize(pads.size())
	for pi in range(pads.size()):
		_pad_aura_cache[pi] = _get_aura_buffs_at(pads[pi]["pos"], pi)
	_pad_aura_dirty = false

func _get_pad_aura_buffs(pad_idx: int) -> Dictionary:
	_ensure_pad_aura_cache()
	if pad_idx >= 0 and pad_idx < _pad_aura_cache.size():
		return _pad_aura_cache[pad_idx]
	return {"dmg": 0.0, "spd": 0.0, "crit": 0.0}

func _get_aura_buffs_at(pos: Vector2, recipient_pad_idx: int = -1) -> Dictionary:
	var dmg_b: float = 0.0
	var spd_b: float = 0.0
	var crit_b: float = 0.0
	var rng_mul: float = 1.0 + float(_gem_bonuses.get("aura_range", 0.0))
	var mult: float = 1.0 + float(_gem_bonuses.get("aura_buff", 0.0))
	for pi in range(pads.size()):
		var p: Dictionary = pads[pi]
		var tid: String = str(p["tower_id"])
		if tid == "" or int(p["ice_seal_hp"]) > 0:
			continue
		var mid: String = str(p["mythic_id"])
		if pi == recipient_pad_idx and (mid == "lunar_temple" or mid == "wither_altar"):
			continue
		if tid == "aura" or mid == "lunar_temple" or mid == "wither_altar":
			var vip_r: float = 1.10 if bool(p["vip"]) else 1.0
			var r: float = 280.0 * vip_r * rng_mul
			if (p["pos"] as Vector2).distance_squared_to(pos) <= r * r:
				var s_lv: int = int(p.get("star_lv", 0))
				var star_b: float = minf(0.14, float(mini(8, s_lv)) * 0.01 + float(maxi(0, s_lv - 8)) * 0.0035)
				if mid == "lunar_temple":
					dmg_b = maxf(dmg_b, minf(0.36, (0.18 + star_b * 0.70) * mult))
					spd_b = maxf(spd_b, minf(0.32, (0.15 + star_b * 0.60) * mult))
					crit_b = maxf(crit_b, minf(0.18, (0.09 + star_b * 0.16) * mult))
				elif mid != "":
					dmg_b = maxf(dmg_b, minf(0.34, (0.16 + star_b * 0.65) * mult))
					spd_b = maxf(spd_b, minf(0.30, (0.13 + star_b * 0.55) * mult))
					crit_b = maxf(crit_b, minf(0.18, (0.09 + star_b * 0.16) * mult))
				else:
					var lv: int = int(p["level"])
					var br: String = str(p["branch"])
					if br == "war_drum":
						var wd_dmg: float = 0.21 if lv <= 4 else 0.25
						var wd_spd: float = 0.17 if lv <= 4 else 0.21
						var wd_crit: float = 0.10 if lv <= 4 else 0.12
						dmg_b = maxf(dmg_b, minf(0.42, (wd_dmg + star_b * 0.75) * mult))
						spd_b = maxf(spd_b, minf(0.36, (wd_spd + star_b * 0.65) * mult))
						crit_b = maxf(crit_b, minf(0.20, (wd_crit + star_b * 0.16) * mult))
					elif br == "gold_totem":
						var gt_dmg: float = 0.12 if lv <= 4 else 0.15
						var gt_spd: float = 0.10 if lv <= 4 else 0.13
						var gt_crit: float = 0.12 if lv <= 4 else 0.15
						dmg_b = maxf(dmg_b, minf(0.30, (gt_dmg + star_b * 0.50) * mult))
						spd_b = maxf(spd_b, minf(0.26, (gt_spd + star_b * 0.45) * mult))
						crit_b = maxf(crit_b, minf(0.22, (gt_crit + star_b * 0.20) * mult))
					else:
						var base_d: float = 0.06 if lv <= 1 else (0.10 if lv == 2 else 0.14)
						var base_s: float = 0.05 if lv <= 1 else (0.08 if lv == 2 else 0.11)
						var base_c: float = 0.04 if lv <= 1 else (0.06 if lv == 2 else 0.08)
						dmg_b = maxf(dmg_b, minf(0.30, (base_d + star_b * 0.50) * mult))
						spd_b = maxf(spd_b, minf(0.26, (base_s + star_b * 0.45) * mult))
						crit_b = maxf(crit_b, minf(0.14, base_c * mult))
	return {"dmg": dmg_b, "spd": spd_b, "crit": crit_b}

func _get_gold_totem_bounty_at(pos: Vector2) -> float:
	var best_b: float = 0.0
	var mult_b: float = 1.0 + float(_gem_bonuses.get("aura_buff", 0.0))
	var rng_mul_b: float = 1.0 + float(_gem_bonuses.get("aura_range", 0.0))
	for p in pads:
		var tid: String = str(p["tower_id"])
		if tid == "" or int(p["ice_seal_hp"]) > 0:
			continue
		var mid: String = str(p["mythic_id"])
		if (mid == "" and tid == "aura" and str(p["branch"]) == "gold_totem") or mid == "lunar_temple":
			var vip_r: float = 1.10 if bool(p["vip"]) else 1.0
			var r: float = (295.0 if mid == "lunar_temple" else 340.0) * vip_r * rng_mul_b
			if (p["pos"] as Vector2).distance_squared_to(pos) <= r * r:
				var star_bty: float = minf(0.05, float(int(p.get("star_lv", 0))) * 0.004)
				var base_b: float = (0.12 if mid == "lunar_temple" else (0.15 + float(maxi(0, int(p["level"]) - 4)) * 0.04)) + star_bty
				best_b = maxf(best_b, minf(0.18 if mid == "lunar_temple" else 0.25, base_b * mult_b))
	return best_b

func get_pad_tower_stats(pad_idx: int) -> Dictionary:
	if pad_idx < 0 or pad_idx >= pads.size():
		return {}
	var p: Dictionary = pads[pad_idx]
	var tid: String = str(p["tower_id"])
	if tid == "":
		return {}
	var mid: String = str(p["mythic_id"])
	var is_mythic: bool = mid != ""
	var tmeta: Dictionary = GameData.MYTHIC_TOWERS[mid] if is_mythic else GameData.TOWERS[tid]
	var rng := _tower_range(p, tmeta)
	var aura_b: Dictionary = _get_pad_aura_buffs(pad_idx)
	var star_lv: int = int(p["star_lv"])
	var abyss_wrath_stacks: int = int(relics_owned.get("abyss_wrath", 0))
	var abyss_chrono_stacks: int = int(relics_owned.get("abyss_chrono", 0))
	var hero_lv_s: int = maxi(1, int(hero.get("lv", 1)))
	var hero_cmd_dmg: float = 1.0 + float(hero_lv_s - 1) * HERO_TOWER_DMG_PER_LV + get_xp_overdrive_damage_bonus()
	var hero_cmd_spd: float = float(hero_lv_s - 1) * HERO_TOWER_SPD_PER_LV
	var paragon_spd_s: float = float(GameData.paragon_lv) * 0.003
	var paragon_cdmg_s: float = float(GameData.paragon_lv) * 0.005
	var spd_mul: float = 1.0 + float(_gem_bonuses.get("spd_pct", 0.0)) + float(aura_b["spd"]) + float(star_lv) * 0.025 + hero_cmd_spd + float(GameData.get_talent_level("cap_mastery")) * 0.015 + paragon_spd_s
	if not is_mythic and int(p["level"]) >= 5:
		spd_mul += LV5_SPEED_BONUS
	if bool(p["vip"]):
		spd_mul += 0.10
	var br_u_s: String = str(p["branch"])
	if br_u_s == "thunder_orb":
		spd_mul += 0.20
	elif br_u_s == "chain_storm":
		spd_mul += 0.14
	elif br_u_s == "ice_lance":
		spd_mul += 0.20
	elif br_u_s == "multishot":
		spd_mul += 0.12
	elif br_u_s == "blizzard_spire":
		spd_mul += 0.12
	elif br_u_s == "siege_breaker":
		spd_mul += 0.12
	elif br_u_s == "plague_cloud":
		spd_mul += 0.10
	elif br_u_s == "cluster_bomb":
		spd_mul += 0.10
	elif br_u_s == "venom_lord":
		spd_mul += 0.14
	elif br_u_s == "sniper":
		spd_mul += 0.12
	if soul_overdrive_timer > 0.0:
		spd_mul += 0.35
	if active_anomaly == "rift":
		spd_mul += 0.25
	if abyss_chrono_stacks > 0:
		spd_mul *= _abyss_chrono_spd_mult(abyss_chrono_stacks)
	if active_bonds.has("storm_hunt") and ((mid == "" and (tid == "archer" or tid == "lightning")) or mid == "storm_shrine" or mid == "lunar_temple" or mid == "frost_dragon"):
		spd_mul *= (1.0 + _bond_val("storm_hunt", 0.16))
	var haste_rel_s: float = _relic_val("haste_drums", 0.11, 0.04)
	if haste_rel_s > 0.0:
		spd_mul *= (1.0 + haste_rel_s)
	var raw_eff_rate: float = float(tmeta["rate"]) / maxf(0.35, spd_mul)
	var eff_rate: float = maxf(0.05, raw_eff_rate)
	var spd_ov_s: float = (0.05 / raw_eff_rate) if raw_eff_rate < 0.05 else 1.0
	var atk_lv_s: int = GameData.get_talent_level("atk_mastery")
	var active_hid_s: String = str(hero.get("id", GameData.selected_hero))
	var h_star_s: int = int(GameData.hero_stars.get(active_hid_s, 1))
	var bench_stars_s: int = 0
	for bh_k in GameData.hero_stars.keys():
		if str(bh_k) != active_hid_s:
			bench_stars_s += maxi(0, int(GameData.hero_stars[bh_k]) - 1)
	var atk_bonus_s: float = float(atk_lv_s) * 0.03
	var hero_star_b_s: float = float(h_star_s - 1) * 0.03 + minf(0.12, float(bench_stars_s) * 0.015)
	var paragon_b_s: float = float(GameData.paragon_lv) * 0.005
	var t_gem_b_s: float = 0.0
	if not is_mythic:
		t_gem_b_s = float(_gem_bonuses.get(tid + "_dmg", 0.0))
	else:
		var aura_m_g_s: float = float(_gem_bonuses.get("aura_buff", 0.0))
		var p1_g_s: float = aura_m_g_s if str(p["p1"]) == "aura" else float(_gem_bonuses.get(str(p["p1"]) + "_dmg", 0.0))
		var p2_g_s: float = aura_m_g_s if str(p["p2"]) == "aura" else float(_gem_bonuses.get(str(p["p2"]) + "_dmg", 0.0))
		t_gem_b_s = (p1_g_s + p2_g_s) * 0.80
	var add_dmg_bucket_s: float = 1.0 + atk_bonus_s + hero_star_b_s + paragon_b_s + float(_gem_bonuses.get("dmg_pct", 0.0)) + t_gem_b_s
	var aura_dmg_mul_s: float = 1.0 + float(aura_b["dmg"])
	var dmg: float = float(tmeta["dmg"]) * add_dmg_bucket_s * aura_dmg_mul_s * hero_cmd_dmg * spd_ov_s
	if not is_mythic:
		var lv: int = int(p["level"])
		dmg *= _lv_dmg_mult(lv) * _star_dmg_mult(star_lv)
		if br_u_s == "sniper":
			dmg *= SNIPER_NORMAL_HIT
		elif br_u_s == "multishot":
			dmg *= MULTISHOT_HIT
		elif br_u_s == "siege_breaker":
			dmg *= 1.85
		elif br_u_s == "ice_lance":
			dmg *= 2.95
		elif br_u_s == "blizzard_spire":
			dmg *= 1.40
		elif br_u_s == "venom_lord":
			dmg *= 1.60
	var dup_scale_s: float = 1.0
	if is_mythic:
		var mythic_bucket_s: float = 1.0 + float(GameData.get_talent_level("mythic_mastery")) * 0.025 + float(_gem_bonuses.get("mythic_dmg", 0.0)) + _relic_val("mythic_crown", 0.14, 0.06)
		dmg *= mythic_bucket_s * _star_dmg_mult(star_lv)
		var same_cnt_s: int = int(_mythic_counts.get(mid, 1))
		dup_scale_s = maxf(0.45, 1.0 - float(maxi(0, same_cnt_s - 2)) * 0.18)
		dmg *= dup_scale_s
		if mid == "lunar_temple":
			dmg *= 0.76
		elif mid == "storm_shrine":
			dmg *= 0.77
		elif mid == "frost_dragon":
			dmg *= 0.88
		elif mid == "plague_doom":
			dmg *= 0.72
		elif mid == "cryo_fortress":
			dmg *= 0.90
		elif mid == "wither_altar":
			dmg *= 0.79
	var has_st_s: bool = active_bonds.has("siege_thunder") and ((not is_mythic and (tid == "cannon" or tid == "lightning" or br_u_s == "blizzard_spire" or br_u_s == "plague_cloud")) or mid == "storm_shrine" or mid == "frost_dragon" or mid == "plague_doom" or mid == "cryo_fortress")
	if has_st_s:
		dmg *= (1.0 + _bond_val("siege_thunder", 0.18))
	var has_fs_pd: bool = active_bonds.has("frost_shatter") and mid == "plague_doom"
	if active_bonds.has("frost_shatter"):
		if (not is_mythic and tid == "frost") or mid == "frost_dragon":
			dmg *= (1.0 + _bond_val("frost_shatter", 0.15))
		elif (not is_mythic and tid == "cannon") or mid == "cryo_fortress" or has_fs_pd:
			dmg *= (1.0 + _bond_val("frost_shatter", 0.25))
	var sharp_rel_s: float = _relic_val("sharp_blades", 0.12, 0.05)
	if sharp_rel_s > 0.0:
		dmg *= (1.0 + sharp_rel_s)
	var tome_rel_s: float = _relic_val("arcane_tome", 0.10, 0.04)
	if tome_rel_s > 0.0:
		dmg *= (1.0 + tome_rel_s)
	if soul_overdrive_timer > 0.0:
		dmg *= 1.25 * (1.15 if active_anomaly == "soul" else 1.0)
	if _is_blood_frenzy_active():
		dmg *= 1.12
	if abyss_wrath_stacks > 0:
		dmg *= _abyss_wrath_mult(abyss_wrath_stacks)
	var sf_stacks_s: int = int(relics_owned.get("abyss_starforge", 0))
	if sf_stacks_s > 0 and star_lv > 0:
		dmg *= _abyss_starforge_mult(sf_stacks_s, star_lv)
	var will_star: bool = (is_mythic or int(p["level"]) >= 5) and can_star_break(pad_idx)
	var cur_lv_i: int = int(p["level"])
	var next_lv_mul: float = _lv_dmg_mult(cur_lv_i + 1) / maxf(0.01, _lv_dmg_mult(cur_lv_i))
	var sf_cur_s: float = _abyss_starforge_mult(sf_stacks_s, star_lv)
	var sf_next_s: float = _abyss_starforge_mult(sf_stacks_s, star_lv + 1)
	var star_step_mul: float = (_star_dmg_mult(star_lv + 1) / maxf(0.01, _star_dmg_mult(star_lv))) * (sf_next_s / maxf(0.01, sf_cur_s))
	var next_dmg: float = dmg * next_lv_mul if (not is_mythic and int(p["level"]) < 5) else (dmg * star_step_mul if will_star else dmg)
	var flat_pen: float = float(_gem_bonuses.get("armor_pen", 0.0)) + float(atk_lv_s) * 0.3 + float(star_lv) * 0.9 + _abyss_wrath_pen(abyss_wrath_stacks)
	flat_pen += _relic_val("giant_slayer", 2.0, 1.0)
	if not is_mythic:
		if int(p["level"]) >= 5:
			flat_pen += 1.5
		if br_u_s == "sniper":
			flat_pen += 6.0
		elif br_u_s == "thunder_orb":
			flat_pen += 4.0
		elif br_u_s == "ice_lance":
			flat_pen += 5.0
		elif br_u_s == "venom_lord":
			flat_pen += 4.0
		elif br_u_s == "chain_storm":
			flat_pen += 3.0
		elif br_u_s == "cluster_bomb":
			flat_pen += 3.0
		elif br_u_s == "multishot":
			flat_pen += 3.0
		elif br_u_s == "blizzard_spire":
			flat_pen += 2.0
		elif br_u_s == "plague_cloud":
			flat_pen += 2.0
		elif br_u_s == "siege_breaker":
			flat_pen += 7.0
	elif mid == "storm_shrine":
		flat_pen += 7.0
	elif mid == "frost_dragon" or mid == "cryo_fortress":
		flat_pen += 6.0
	elif mid == "plague_doom":
		flat_pen += 5.0
	elif mid == "lunar_temple" or mid == "wither_altar":
		flat_pen += 4.0
	var crit_rate_s: float = 0.08 + float(_gem_bonuses.get("crit_rate", 0.0)) + float(aura_b["crit"])
	if (not is_mythic and tid == "archer") or mid == "lunar_temple" or mid == "storm_shrine":
		crit_rate_s += float(_gem_bonuses.get("archer_crit", 0.0)) * (0.80 if is_mythic else 1.0)
	if active_bonds.has("war_volley"):
		crit_rate_s += _bond_val("war_volley", 0.10)
	crit_rate_s += _relic_val("eagle_lens", 0.08, 0.04)
	if abyss_chrono_stacks > 0:
		crit_rate_s += _abyss_chrono_crit(abyss_chrono_stacks)
	if not is_mythic and br_u_s == "sniper":
		crit_rate_s += 0.18
	if is_mythic:
		crit_rate_s += float(GameData.get_talent_level("mythic_mastery")) * 0.01
	var over_crit_s: float = maxf(0.0, crit_rate_s - 1.0)
	crit_rate_s = clampf(crit_rate_s, 0.0, 1.0)
	var crit_mult_s: float = minf(CRIT_MULT_CAP, 1.85 + float(_gem_bonuses.get("crit_dmg", 0.0)) + paragon_cdmg_s + _abyss_chrono_cdmg(abyss_chrono_stacks) + _relic_val("eagle_lens", 0.20, 0.12) + _bond_val("war_volley", 0.20) + (0.30 if (not is_mythic and br_u_s == "sniper") else 0.0) + over_crit_s * 0.50)
	var exp_mult: float = 1.0 + crit_rate_s * (crit_mult_s - 1.0)
	var next_spd_add: float = (0.025 if will_star else (LV5_SPEED_BONUS if (not is_mythic and int(p["level"]) == 4) else 0.0)) * _abyss_chrono_spd_mult(abyss_chrono_stacks) * (1.0 + haste_rel_s) * ((1.0 + _bond_val("storm_hunt", 0.16)) if (active_bonds.has("storm_hunt") and ((mid == "" and (tid == "archer" or tid == "lightning")) or mid == "storm_shrine" or mid == "lunar_temple" or mid == "frost_dragon")) else 1.0)
	var raw_next_rate: float = float(tmeta["rate"]) / maxf(0.35, spd_mul + next_spd_add)
	var next_rate: float = maxf(0.05, raw_next_rate)
	var next_spd_ov_s: float = (0.05 / raw_next_rate) if raw_next_rate < 0.05 else 1.0
	next_dmg *= next_spd_ov_s / spd_ov_s
	var volley_mult: float = 1.0
	if is_mythic:
		if mid == "lunar_temple":
			volley_mult = (5.65 + float(_gem_bonuses.get("archer_multishot", 0.0)) * 0.80) * LUNAR_FOCUS_BY_HIT_COUNT[-1]
		elif mid == "storm_shrine":
			var ss_ch_s: int = 4 + int(round(float(_gem_bonuses.get("lightning_chain", 0.0)) * 0.80))
			volley_mult = minf(8.2, (4.0 + float(_gem_bonuses.get("archer_multishot", 0.0)) * 0.80) * minf(2.0, (1.0 - pow(0.80, float(ss_ch_s))) / 0.20))
		elif mid == "wither_altar":
			volley_mult = 4.0
		elif mid == "frost_dragon":
			var fd_ch: int = 5 + int(round(float(_gem_bonuses.get("lightning_chain", 0.0)) * 0.80))
			volley_mult = (1.25 + (0.88 - pow(0.88, float(fd_ch))) / 0.12) * 1.40
		elif mid == "cryo_fortress":
			volley_mult = 3.45 * 1.50
		elif mid == "plague_doom":
			volley_mult = 3.60 * 1.22
	else:
		if tid == "archer":
			volley_mult = (3.0 if br_u_s == "multishot" else 1.0) + float(_gem_bonuses.get("archer_multishot", 0.0))
		elif tid == "cannon" and br_u_s == "cluster_bomb":
			volley_mult = 1.83 * 1.65
		elif tid == "frost" and br_u_s == "blizzard_spire":
			volley_mult = 3.0
		elif tid == "poison" and br_u_s == "plague_cloud":
			volley_mult = 2.44
		elif tid == "lightning" and br_u_s == "thunder_orb":
			volley_mult = 3.45 * (1.0 + float(_gem_bonuses.get("lightning_chain", 0.0)) * 0.045)
		elif tid == "lightning" and br_u_s == "chain_storm":
			var cs_ch: int = 6 + int(round(float(_gem_bonuses.get("lightning_chain", 0.0))))
			volley_mult = 0.95 * (1.0 - pow(0.91, float(cs_ch))) / 0.09
		elif tid == "lightning" and br_u_s == "":
			var base_ch: int = 3 + int(round(float(_gem_bonuses.get("lightning_chain", 0.0))))
			volley_mult = (1.0 - pow(0.86, float(base_ch))) / 0.14
	var dot_dps_now: float = 0.0
	var dot_dps_next: float = 0.0
	var tr_dot_mul: float = 1.0 + _bond_val("toxic_rot", 0.22)
	if is_mythic and mid == "plague_doom":
		var pd_st_div: float = (1.0 + _bond_val("siege_thunder", 0.18) if has_st_s else 1.0) * (1.0 + _bond_val("frost_shatter", 0.25) if has_fs_pd else 1.0)
		var pd_dot_f: float = (0.28 + float(_gem_bonuses.get("poison_dot", 0.0)) * 0.80) * 2.40 * tr_dot_mul * 0.76 / (pd_st_div * 0.72)
		dot_dps_now = dmg * exp_mult * pd_dot_f * 3.0
		dot_dps_next = next_dmg * exp_mult * pd_dot_f * 3.0
	elif is_mythic and mid == "wither_altar":
		var wa_dot_f: float = (0.30 + float(_gem_bonuses.get("poison_dot", 0.0)) * 0.80) * 3.0 * tr_dot_mul * 0.76 / 0.79
		dot_dps_now = dmg * exp_mult * wa_dot_f * 3.0 + (dmg * 0.95 * 4.0) / maxf(0.05, eff_rate)
		dot_dps_next = next_dmg * exp_mult * wa_dot_f * 3.0 + (next_dmg * 0.95 * 4.0) / maxf(0.05, next_rate)
	elif not is_mythic and tid == "poison" and br_u_s == "venom_lord":
		var vl_dot_f: float = (0.48 + float(_gem_bonuses.get("poison_dot", 0.0))) * 5.6 * tr_dot_mul
		dot_dps_now = (dmg / 1.60) * exp_mult * vl_dot_f
		dot_dps_next = (next_dmg / 1.60) * exp_mult * vl_dot_f
	elif not is_mythic and tid == "poison" and br_u_s == "plague_cloud":
		var pc_dot_f: float = (0.48 + float(_gem_bonuses.get("poison_dot", 0.0)) * 0.85) * 2.6 * tr_dot_mul
		dot_dps_now = dmg * exp_mult * pc_dot_f * 3.0
		dot_dps_next = next_dmg * exp_mult * pc_dot_f * 3.0
	elif not is_mythic and tid == "poison":
		var base_p_f: float = (0.48 + float(_gem_bonuses.get("poison_dot", 0.0))) * tr_dot_mul
		dot_dps_now = dmg * exp_mult * base_p_f
		dot_dps_next = next_dmg * exp_mult * base_p_f
	var dps_now: float = (dmg * exp_mult * volley_mult) / maxf(0.05, eff_rate) + dot_dps_now
	var next_dps: float = (next_dmg * exp_mult * volley_mult) / maxf(0.05, next_rate) + dot_dps_next
	var partners: Array[String] = []
	if not is_mythic:
		for m_key in GameData.MYTHIC_TOWERS.keys():
			var md: Dictionary = GameData.MYTHIC_TOWERS[m_key]
			if str(md["p1"]) == tid:
				partners.append(I18n.pick(GameData.TOWERS[str(md["p2"])], "name"))
			elif str(md["p2"]) == tid:
				partners.append(I18n.pick(GameData.TOWERS[str(md["p1"])], "name"))
	return {
		"dmg": dmg,
		"next_dmg": next_dmg,
		"dps": dps_now,
		"next_dps": next_dps,
		"crit_rate": crit_rate_s,
		"over_crit": over_crit_s,
		"rate": eff_rate,
		"range": rng,
		"pierce": flat_pen,
		"dealt": float(p.get("dealt_dmg", 0.0)),
		"kills": int(p.get("kills", 0)),
		"prio": str(p.get("prio", "first")),
		"dup_scale": dup_scale_s,
		"same_cnt": int(_mythic_counts.get(mid, 1)) if is_mythic else 1,
		"partners": " / ".join(partners),
		"aura_dmg": float(aura_b["dmg"]),
		"aura_spd": float(aura_b["spd"]),
		"aura_crit": float(aura_b["crit"])
	}

func get_build_synergy_hint(pad_idx: int, tower_id: String) -> String:
	if pad_idx < 0 or pad_idx >= pads.size():
		return ""
	var ppos: Vector2 = pads[pad_idx]["pos"]
	for oi in range(pads.size()):
		if oi == pad_idx:
			continue
		var op: Dictionary = pads[oi]
		var otid: String = str(op["tower_id"])
		if otid == "" or str(op["mythic_id"]) != "":
			continue
		if ppos.distance_to(op["pos"]) <= 275.0:
			for mid in GameData.MYTHIC_TOWERS.keys():
				var m: Dictionary = GameData.MYTHIC_TOWERS[mid]
				if (str(m["p1"]) == tower_id and str(m["p2"]) == otid) or (str(m["p2"]) == tower_id and str(m["p1"]) == otid):
					return I18n.tf("syn_fuse_fmt", [I18n.pick(m, "name")])
	var present: Dictionary = {}
	for op in pads:
		var ot: String = str(op["tower_id"])
		if ot != "":
			present[ot] = true
	if not present.has(tower_id):
		for b in GameData.BONDS:
			var req: Array = b["req"]
			if str(req[0]) == tower_id and present.has(str(req[1])):
				return I18n.tf("syn_bond_fmt", [I18n.pick(b, "name")])
			if str(req[1]) == tower_id and present.has(str(req[0])):
				return I18n.tf("syn_bond_fmt", [I18n.pick(b, "name")])
	return ""

func _tower_range(p: Dictionary, tmeta: Dictionary) -> float:
	var rng: float = float(tmeta["range"]) * (1.0 + float(_gem_bonuses.get("range_pct", 0.0)))
	if bool(p["vip"]):
		rng *= 1.10
	var el_rng: float = _relic_val("eagle_lens", 0.12, 0.04)
	if el_rng > 0.0:
		rng *= (1.0 + el_rng)
	if str(p["branch"]) == "sniper":
		rng *= 1.35
	return rng

func can_target_air(p: Dictionary) -> bool:
	return p.tower_id != "cannon" or p.mythic_id != "" or str(p.get("branch", "")) == "cluster_bomb"

func set_tower_prio(pad_idx: int, mode: String) -> void:
	if pad_idx < 0 or pad_idx >= pads.size() or mode not in PRIO_ORDER:
		return
	var p := pads[pad_idx]
	if p.tower_id == "" or (mode == "air" and not can_target_air(p)):
		return
	p.prio = mode
	pending_sell_pad = -1
	AudioManager.play_sfx("click", -5.0)
	_mark_hud_dirty()

func tower_focus(pad_idx: int) -> Dictionary:
	if pad_idx < 0 or pad_idx >= pads.size():
		return {}
	var p := pads[pad_idx]
	if p.tower_id == "" or p.ice_seal_hp > 0:
		return {}
	var meta: Dictionary = GameData.TOWERS[p.tower_id] if p.mythic_id == "" else GameData.MYTHIC_TOWERS[p.mythic_id]
	return _find_target(p.pos, _tower_range(p, meta), can_target_air(p), p.prio)

func _update_towers(dt: float) -> void:
	if enemies.is_empty():
		return
	var atk_lv_s: int = GameData.get_talent_level("atk_mastery")
	var active_hid_u: String = str(hero.get("id", GameData.selected_hero))
	var h_star_s: int = int(GameData.hero_stars.get(active_hid_u, 1))
	var bench_stars_u: int = 0
	for bh_u in GameData.hero_stars.keys():
		if str(bh_u) != active_hid_u:
			bench_stars_u += maxi(0, int(GameData.hero_stars[bh_u]) - 1)
	var atk_bonus_u: float = float(atk_lv_s) * 0.03
	var hero_star_b_u: float = float(h_star_s - 1) * 0.03 + minf(0.12, float(bench_stars_u) * 0.015)
	var paragon_b_u: float = float(GameData.paragon_lv) * 0.005
	var paragon_spd_u: float = float(GameData.paragon_lv) * 0.003
	var paragon_cdmg_u: float = float(GameData.paragon_lv) * 0.005
	var atk_lv_u: int = atk_lv_s
	var mythic_tal_lv: int = GameData.get_talent_level("mythic_mastery")
	var mythic_tal_b: float = float(mythic_tal_lv) * 0.025
	var mythic_crit_b: float = float(mythic_tal_lv) * 0.01
	var cap_mastery_spd: float = float(GameData.get_talent_level("cap_mastery")) * 0.015
	var abyss_wrath_stacks: int = int(relics_owned.get("abyss_wrath", 0))
	var abyss_chrono_stacks: int = int(relics_owned.get("abyss_chrono", 0))
	var hero_lv_u: int = maxi(1, int(hero.get("lv", 1)))
	var hero_cmd_dmg: float = 1.0 + float(hero_lv_u - 1) * HERO_TOWER_DMG_PER_LV + get_xp_overdrive_damage_bonus()
	var hero_cmd_spd: float = float(hero_lv_u - 1) * HERO_TOWER_SPD_PER_LV
	var haste_rel_u: float = _relic_val("haste_drums", 0.11, 0.04)
	var sharp_rel_u: float = _relic_val("sharp_blades", 0.12, 0.05)
	var tome_rel_u: float = _relic_val("arcane_tome", 0.10, 0.04)
	var crown_rel_u: float = _relic_val("mythic_crown", 0.14, 0.06)
	var eagle_crit_u: float = _relic_val("eagle_lens", 0.08, 0.04)
	var eagle_cdmg_u: float = _relic_val("eagle_lens", 0.20, 0.12)
	var slayer_pen_u: float = _relic_val("giant_slayer", 2.0, 1.0)
	_ensure_pad_aura_cache()
	for pi in range(pads.size()):
		var p: Dictionary = pads[pi]
		var tid: String = str(p["tower_id"])
		if tid == "" or int(p["ice_seal_hp"]) > 0:
			continue
		p["cd"] = float(p["cd"]) - dt
		if float(p["cd"]) > 0.0:
			continue
		var mid: String = str(p["mythic_id"])
		var is_mythic: bool = mid != ""
		var br: String = str(p["branch"])
		var tmeta: Dictionary = GameData.MYTHIC_TOWERS[mid] if is_mythic else GameData.TOWERS[tid]
		var rng := _tower_range(p, tmeta)
		var target := _find_target(p.pos, rng, can_target_air(p), p.prio)
		if target.is_empty():
			p["cd"] = 0.08
			continue
		p["angle"] = ((target["pos"] as Vector2) - (p["pos"] as Vector2)).angle()
		var aura_b: Dictionary = _pad_aura_cache[pi]
		var star_lv: int = int(p["star_lv"])
		var spd_mul: float = 1.0 + float(_gem_bonuses.get("spd_pct", 0.0)) + float(aura_b["spd"]) + float(star_lv) * 0.025 + hero_cmd_spd + cap_mastery_spd + paragon_spd_u
		if not is_mythic and int(p["level"]) >= 5:
			spd_mul += LV5_SPEED_BONUS
		if bool(p["vip"]):
			spd_mul += 0.10
		if br == "thunder_orb":
			spd_mul += 0.20
		elif br == "chain_storm":
			spd_mul += 0.14
		elif br == "ice_lance":
			spd_mul += 0.20
		elif br == "multishot":
			spd_mul += 0.12
		elif br == "blizzard_spire":
			spd_mul += 0.12
		elif br == "siege_breaker":
			spd_mul += 0.12
		elif br == "plague_cloud":
			spd_mul += 0.10
		elif br == "cluster_bomb":
			spd_mul += 0.10
		elif br == "venom_lord":
			spd_mul += 0.14
		elif br == "sniper":
			spd_mul += 0.12
		if soul_overdrive_timer > 0.0:
			spd_mul += 0.35
		if active_anomaly == "rift":
			spd_mul += 0.25
		if abyss_chrono_stacks > 0:
			spd_mul *= _abyss_chrono_spd_mult(abyss_chrono_stacks)
		if active_bonds.has("storm_hunt") and ((mid == "" and (tid == "archer" or tid == "lightning")) or mid == "storm_shrine" or mid == "lunar_temple" or mid == "frost_dragon"):
			spd_mul *= (1.0 + _bond_val("storm_hunt", 0.16))
		if haste_rel_u > 0.0:
			spd_mul *= (1.0 + haste_rel_u)
		var raw_cd: float = float(tmeta["rate"]) / maxf(0.35, spd_mul)
		var shot_cd: float = maxf(0.05, raw_cd)
		var spd_overflow: float = (0.05 / raw_cd) if raw_cd < 0.05 else 1.0
		var cd_carry: float = maxf(-shot_cd * 0.5, minf(0.0, float(p["cd"])))
		p["cd"] = shot_cd + cd_carry
		var t_gem_b_u: float = 0.0
		if not is_mythic:
			t_gem_b_u = float(_gem_bonuses.get(tid + "_dmg", 0.0))
		else:
			var aura_m_g_u: float = float(_gem_bonuses.get("aura_buff", 0.0))
			var p1_g_u: float = aura_m_g_u if str(p["p1"]) == "aura" else float(_gem_bonuses.get(str(p["p1"]) + "_dmg", 0.0))
			var p2_g_u: float = aura_m_g_u if str(p["p2"]) == "aura" else float(_gem_bonuses.get(str(p["p2"]) + "_dmg", 0.0))
			t_gem_b_u = (p1_g_u + p2_g_u) * 0.80
		var add_dmg_bucket_u: float = 1.0 + atk_bonus_u + hero_star_b_u + paragon_b_u + float(_gem_bonuses.get("dmg_pct", 0.0)) + t_gem_b_u
		var aura_dmg_mul_u: float = 1.0 + float(aura_b["dmg"])
		var base_dmg: float = float(tmeta["dmg"]) * add_dmg_bucket_u * aura_dmg_mul_u * hero_cmd_dmg * spd_overflow
		if not is_mythic:
			var lv: int = int(p["level"])
			base_dmg *= _lv_dmg_mult(lv) * _star_dmg_mult(star_lv)
		else:
			var mythic_bucket_u: float = 1.0 + mythic_tal_b + float(_gem_bonuses.get("mythic_dmg", 0.0)) + crown_rel_u
			base_dmg *= mythic_bucket_u * _star_dmg_mult(star_lv)
		if sharp_rel_u > 0.0:
			base_dmg *= (1.0 + sharp_rel_u)
		if tome_rel_u > 0.0:
			base_dmg *= (1.0 + tome_rel_u)
		if soul_overdrive_timer > 0.0:
			base_dmg *= 1.25 * (1.15 if active_anomaly == "soul" else 1.0)
		if _is_blood_frenzy_active():
			base_dmg *= 1.12
		if abyss_wrath_stacks > 0:
			base_dmg *= _abyss_wrath_mult(abyss_wrath_stacks)
		var sf_stacks_u: int = int(relics_owned.get("abyss_starforge", 0))
		if sf_stacks_u > 0 and star_lv > 0:
			base_dmg *= _abyss_starforge_mult(sf_stacks_u, star_lv)
		var crit_rate: float = 0.08 + float(_gem_bonuses.get("crit_rate", 0.0)) + float(aura_b["crit"])
		if (not is_mythic and tid == "archer") or mid == "lunar_temple" or mid == "storm_shrine":
			crit_rate += float(_gem_bonuses.get("archer_crit", 0.0)) * (0.80 if is_mythic else 1.0)
		if active_bonds.has("war_volley"):
			crit_rate += _bond_val("war_volley", 0.10)
		crit_rate += eagle_crit_u
		if abyss_chrono_stacks > 0:
			crit_rate += _abyss_chrono_crit(abyss_chrono_stacks)
		if not is_mythic and br == "sniper":
			crit_rate += 0.18
		if is_mythic:
			crit_rate += mythic_crit_b
		var over_crit: float = maxf(0.0, crit_rate - 1.0)
		var eff_crit_rate: float = clampf(crit_rate, 0.0, 1.0)
		var crit_mult: float = minf(CRIT_MULT_CAP, 1.85 + float(_gem_bonuses.get("crit_dmg", 0.0)) + paragon_cdmg_u + _abyss_chrono_cdmg(abyss_chrono_stacks) + eagle_cdmg_u + _bond_val("war_volley", 0.20) + (0.30 if (not is_mythic and br == "sniper") else 0.0) + over_crit * 0.50)
		var flat_pen: float = float(_gem_bonuses.get("armor_pen", 0.0)) + float(atk_lv_u) * 0.3 + float(star_lv) * 0.9 + _abyss_wrath_pen(abyss_wrath_stacks) + slayer_pen_u
		if not is_mythic and int(p["level"]) >= 5:
			flat_pen += 1.5
		_fire_tower_attack(pi, p, target, base_dmg, flat_pen, rng, eff_crit_rate, crit_mult)

func _roll_hit_crit(base_dmg: float, crit_rate: float, crit_mult: float) -> Dictionary:
	var did: bool = crit_rate > 0.0 and battle_rng.randf() < crit_rate
	return {"dmg": base_dmg * (crit_mult if did else 1.0), "crit": did}

func _fire_tower_attack(pad_idx: int, p: Dictionary, target: Dictionary, base_dmg: float, flat_pen: float, rng: float, crit_rate: float = 0.0, crit_mult: float = 1.85) -> void:
	var mid: String = str(p["mythic_id"])
	var tid: String = str(p["tower_id"])
	var origin: Vector2 = p["pos"] + Vector2(0.0, -14.0)
	var crit_exp: float = 1.0 + clampf(crit_rate, 0.0, 1.0) * (crit_mult - 1.0)
	var dot_base_dmg: float = base_dmg * crit_exp
	var any_crit: bool = false
	_cast_left[pad_idx] = CAST_SECONDS
	_shot_cycle[pad_idx] = maxf(0.05, float(p["cd"]))
	_active_tower_source = _tower_source(pad_idx)
	if mid != "":
		var p1: String = str(p["p1"])
		var p2: String = str(p["p2"])
		var same_cnt: int = int(_mythic_counts.get(mid, 1))
		var dup_scale: float = maxf(0.45, 1.0 - float(maxi(0, same_cnt - 2)) * 0.18)
		match mid:
			"lunar_temple":
				var lt_extra: int = 1 if battle_rng.randf() < (float(_gem_bonuses.get("archer_multishot", 0.0)) * 0.80) else 0
				var hits: Array[Dictionary] = _volley(p, target, rng, 5 + lt_extra)
				var lt_focus: float = LUNAR_FOCUS_BY_HIT_COUNT[mini(hits.size(), LUNAR_FOCUS_BY_HIT_COUNT.size()) - 1]
				if lt_extra == 1 and hits.size() == 1:
					lt_focus *= 1.18
				for hi in range(hits.size()):
					var h: Dictionary = hits[hi]
					var rc_lt: Dictionary = _roll_hit_crit(base_dmg, crit_rate, crit_mult)
					if bool(rc_lt["crit"]):
						any_crit = true
					_spawn_beam(origin, h["pos"], Color(0.96, 0.92, 1.0), 4.6, 2)
					if hi == 0:
						_spawn_beam((h["pos"] as Vector2) + Vector2(0.0, -110.0), h["pos"], Color(1.0, 0.94, 0.72, 0.88), 5.2, 2)
					_spawn_ring_fx(h["pos"], 44.0, Color(0.95, 0.9, 1.0, 0.80), 0.22, 11)
					var lt_mul: float = (1.65 if hi == 0 else 1.0) * lt_focus * 0.76
					_apply_mythic_damage(h, float(rc_lt["dmg"]) * lt_mul * dup_scale, p1, p2, true, flat_pen + 4.0)
			"storm_shrine":
				var ss_extra: int = 1 if battle_rng.randf() < (float(_gem_bonuses.get("archer_multishot", 0.0)) * 0.80) else 0
				var hits_s: Array[Dictionary] = _volley(p, target, rng, 4 + ss_extra)
				var ss_bounces: int = 4 + int(round(float(_gem_bonuses.get("lightning_chain", 0.0)) * 0.80))
				var ss_focus: float = (2.45 if hits_s.size() == 1 else (1.52 if hits_s.size() == 2 else (1.15 if hits_s.size() == 3 else 1.0))) * (1.16 if (ss_extra == 1 and hits_s.size() == 1) else 1.0)
				var ss_hit_counts: Dictionary = {}
				_spawn_ring_fx(origin, 32.0, Color(0.56, 0.72, 1.0, 0.78), 0.18, 9)
				for h in hits_s:
					var rc_ss: Dictionary = _roll_hit_crit(base_dmg, crit_rate, crit_mult)
					if bool(rc_ss["crit"]):
						any_crit = true
					_spawn_lightning_bolt(origin, h["pos"], Color(0.58, 0.74, 1.0))
					if hits_s.size() == 1:
						_spawn_lightning_bolt((h["pos"] as Vector2) + Vector2(0.0, -76.0), h["pos"], Color(0.76, 0.86, 1.0))
					_chain_mythic(h, ss_bounces, float(rc_ss["dmg"]) * 0.77 * ss_focus * dup_scale, p1, p2, flat_pen + 7.0, 0.0, 0.0, ss_hit_counts, 2)
			"frost_dragon":
				var fd_slow: float = minf(0.72, 0.56 + float(_gem_bonuses.get("frost_slow", 0.0)) * 0.80)
				var fd_frz: float = minf(0.48, 0.30 + float(_gem_bonuses.get("frost_freeze", 0.0)) * 0.80)
				var fd_bounces: int = 5 + int(round(float(_gem_bonuses.get("lightning_chain", 0.0)) * 0.80))
				var rc_fd: Dictionary = _roll_hit_crit(base_dmg, crit_rate, crit_mult)
				any_crit = bool(rc_fd["crit"])
				_spawn_beam(origin, target["pos"], Color(0.62, 0.96, 1.0, 0.58), 9.0, 3)
				_spawn_lightning_bolt(origin, target["pos"], Color(0.45, 0.94, 1.0))
				_spawn_ring_fx(target["pos"], 54.0, Color(0.56, 0.95, 1.0, 0.86), 0.26, 8)
				_chain_mythic(target, fd_bounces, float(rc_fd["dmg"]) * 0.88 * dup_scale, p1, p2, flat_pen + 6.0, fd_slow, fd_frz)
			"plague_doom":
				var pd_rad: float = 135.0 * (1.0 + float(_gem_bonuses.get("cannon_splash", 0.0)) * 0.80)
				var rc_pd: Dictionary = _roll_hit_crit(base_dmg, crit_rate, crit_mult)
				any_crit = bool(rc_pd["crit"])
				_spawn_beam(origin, target["pos"], Color(0.68, 0.96, 0.24, 0.85), 4.2, 4)
				_spawn_ring_fx(target["pos"], 78.0, Color(0.54, 0.94, 0.22, 0.80), 0.28, 3)
				_splash_mythic(target["pos"], pd_rad, float(rc_pd["dmg"]) * 0.72 * dup_scale, p1, p2, flat_pen + 5.0, true, false, dot_base_dmg * 0.76 * dup_scale)
			"cryo_fortress":
				var cf_rad: float = 125.0 * (1.0 + float(_gem_bonuses.get("cannon_splash", 0.0)) * 0.80)
				var rc_cf: Dictionary = _roll_hit_crit(base_dmg, crit_rate, crit_mult)
				any_crit = bool(rc_cf["crit"])
				_spawn_beam(origin, target["pos"], Color(0.74, 0.96, 1.0, 0.88), 4.4, 3)
				_spawn_ring_fx(target["pos"], 72.0, Color(0.72, 0.96, 1.0, 0.84), 0.26, 8)
				_splash_mythic(target["pos"], cf_rad, float(rc_cf["dmg"]) * 0.90 * dup_scale, p1, p2, flat_pen + 6.0, false, true, dot_base_dmg * dup_scale)
			"wither_altar":
				var base_cap: float = 340.0 * pow(1.135, float(maxi(0, wave - GameData.CAMPAIGN_WAVES)))
				var hits_w: Array[Dictionary] = _volley(p, target, rng, 4)
				var wa_focus: float = 2.05 if hits_w.size() <= 1 else (1.42 if hits_w.size() == 2 else (1.15 if hits_w.size() == 3 else 1.0))
				var wa_dot_base: float = dot_base_dmg * 0.76 * dup_scale * (0.30 + float(_gem_bonuses.get("poison_dot", 0.0)) * 0.80)
				for h in hits_w:
					var rc_wa: Dictionary = _roll_hit_crit(base_dmg, crit_rate, crit_mult)
					if bool(rc_wa["crit"]):
						any_crit = true
					var is_wa_boss: bool = bool(h.get("boss", false))
					var is_wa_hvt: bool = is_wa_boss or bool(h.get("elite", false))
					var cap_mul: float = 1.45 if is_wa_hvt else 0.95
					var cap_burn: float = minf(maxf(base_dmg * 0.79 * cap_mul, base_cap), float(h["max_hp"]) * (0.008 if is_wa_boss else 0.015))
					var burn: float = minf(cap_burn, float(h["max_hp"]) * (0.008 if is_wa_boss else 0.015))
					h["anti_heal_timer"] = 14.0
					_add_armor_shred(h, 2.5, 10.0)
					_apply_poison(h, wa_dot_base * 0.85, wa_dot_base * 0.85, wa_dot_base * 3.0, 5.0)
					_spawn_beam(origin, h["pos"], Color(0.76, 0.38, 0.98), 3.8, 1)
					_spawn_ring_fx(h["pos"], 36.0, Color(0.78, 0.38, 0.98, 0.76), 0.22, 12)
					_apply_mythic_damage(h, (float(rc_wa["dmg"]) * 0.79 * wa_focus + burn) * dup_scale, p1, p2, true, flat_pen + 4.0)
		if any_crit:
			var m_crit_col: Color = GameData.MYTHIC_TOWERS[mid].get("color", Color(1.0, 0.88, 0.34)) if GameData.MYTHIC_TOWERS.has(mid) else Color(1.0, 0.88, 0.34)
			_spawn_crit_fx(target["pos"], base_dmg * dup_scale, m_crit_col, int(target["uid"]), bool(target.get("boss", false)) or bool(target.get("elite", false)))
		_active_tower_source = NO_TOWER_SOURCE
		AudioManager.play_mythic_attack_sfx(mid, any_crit)
		return
	var col: Color = GameData.TOWERS[tid]["color"]
	var br: String = str(p["branch"])
	if tid == "archer":
		var shots: int = 3 if br == "multishot" else 1
		var extra_arrow: bool = battle_rng.randf() < float(_gem_bonuses.get("archer_multishot", 0.0))
		if extra_arrow:
			shots += 1
		var targets: Array[Dictionary] = _volley(p, target, rng, shots)
		var ms_focus: float = MULTISHOT_FOCUS[mini(targets.size(), MULTISHOT_FOCUS.size()) - 1] if br == "multishot" else 1.0
		var solo_extra_mul: float = 1.30 if (extra_arrow and targets.size() < shots) else 1.0
		for ti in range(targets.size()):
			var t_en: Dictionary = targets[ti]
			var rc_a: Dictionary = _roll_hit_crit(base_dmg, crit_rate, crit_mult)
			if bool(rc_a["crit"]):
				any_crit = true
			var shot_mul: float = ms_focus * (solo_extra_mul if ti == 0 else 1.0)
			_append_projectile({"pos": origin, "prev": origin, "start": origin, "target_uid": int(t_en["uid"]), "tpos": t_en["pos"], "spd": 800.0, "dmg": float(rc_a["dmg"]) * shot_mul, "dot_dmg": dot_base_dmg, "src": tid, "col": col, "pen": flat_pen, "branch": br, "crit": bool(rc_a["crit"])})
		AudioManager.play_tower_attack_sfx("archer", br, any_crit)
	elif tid == "frost":
		var rc_f: Dictionary = _roll_hit_crit(base_dmg, crit_rate, crit_mult)
		_append_projectile({"pos": origin, "prev": origin, "start": origin, "target_uid": int(target["uid"]), "tpos": target["pos"], "spd": 640.0, "dmg": float(rc_f["dmg"]), "dot_dmg": dot_base_dmg, "src": tid, "col": col, "pen": flat_pen, "branch": br, "crit": bool(rc_f["crit"])})
		AudioManager.play_tower_attack_sfx("frost", br, bool(rc_f["crit"]))
	elif tid == "poison":
		var rc_p: Dictionary = _roll_hit_crit(base_dmg, crit_rate, crit_mult)
		_append_projectile({"pos": origin, "prev": origin, "start": origin, "target_uid": int(target["uid"]), "tpos": target["pos"], "spd": 620.0, "dmg": float(rc_p["dmg"]), "dot_dmg": dot_base_dmg, "src": tid, "col": col, "pen": flat_pen, "branch": br, "crit": bool(rc_p["crit"])})
		AudioManager.play_tower_attack_sfx("poison", br, bool(rc_p["crit"]))
	elif tid == "cannon":
		var rc_c: Dictionary = _roll_hit_crit(base_dmg, crit_rate, crit_mult)
		_append_projectile({"pos": origin, "prev": origin, "start": origin, "target_uid": int(target["uid"]), "tpos": target["pos"], "spd": 520.0, "dmg": float(rc_c["dmg"]), "dot_dmg": dot_base_dmg, "src": tid, "col": col, "pen": flat_pen, "branch": br, "crit": bool(rc_c["crit"])})
		AudioManager.play_tower_attack_sfx("cannon", br, bool(rc_c["crit"]))
	elif tid == "lightning":
		if br == "thunder_orb":
			var smite_targets: Array[Dictionary] = _volley(p, target, rng, 3)
			var chain_amp: float = 1.0 + float(_gem_bonuses.get("lightning_chain", 0.0)) * 0.045
			var orb_focus: float = 1.55 if smite_targets.size() == 1 else 1.15
			for st_en in smite_targets:
				var rc_to: Dictionary = _roll_hit_crit(base_dmg, crit_rate, crit_mult)
				if bool(rc_to["crit"]):
					any_crit = true
				var is_hvt: bool = bool(st_en["boss"]) or bool(st_en["elite"]) or bool(st_en["flying"])
				var bonus_smite: float = (1.45 if is_hvt else 1.0) * (1.0 + _bond_val("siege_thunder", 0.18)) * chain_amp * orb_focus
				st_en["shock_timer"] = 4.0
				_add_armor_shred(st_en, 2.0, 8.0)
				_spawn_lightning_bolt(origin, st_en["pos"], Color(1.0, 0.92, 0.45))
				var sm_col: Color = Color(1.0, 0.90, 0.42, 0.92) if (is_hvt or orb_focus > 1.2) else Color(0.72, 0.86, 1.0, 0.85)
				_spawn_ring_fx(st_en["pos"], 48.0 if is_hvt else 40.0, sm_col, 0.24 if is_hvt else 0.22, 9)
				if (is_hvt or orb_focus > 1.2) and particles.size() < _particle_cap():
					_spawn_beam((st_en["pos"] as Vector2) + Vector2(0.0, -76.0), st_en["pos"], Color(1.0, 0.92, 0.48, 0.88), 4.2, 2)
					AudioManager.play_status_proc_sfx("smite")
				_apply_damage(st_en, float(rc_to["dmg"]) * bonus_smite, "lightning", false, flat_pen + 4.0, false)
		else:
			var rc_cs: Dictionary = _roll_hit_crit(base_dmg, crit_rate, crit_mult)
			any_crit = bool(rc_cs["crit"])
			var bounces: int = (6 if br == "chain_storm" else 3) + int(round(float(_gem_bonuses.get("lightning_chain", 0.0))))
			_spawn_lightning_bolt(origin, target["pos"], Color(0.68, 0.82, 1.0))
			_chain_strike(target, bounces, float(rc_cs["dmg"]) * (0.95 if br == "chain_storm" else 1.0), "lightning", flat_pen + (3.0 if br == "chain_storm" else 0.0), 0.91 if br == "chain_storm" else 0.86, 0.65 if br == "chain_storm" else 0.0)
		if any_crit:
			_spawn_crit_fx(target["pos"], base_dmg, Color(1.0, 0.92, 0.44) if br == "thunder_orb" else Color(0.68, 0.88, 1.0), int(target["uid"]), bool(target.get("boss", false)) or bool(target.get("elite", false)))
		AudioManager.play_tower_attack_sfx("lightning", br, any_crit)
	elif tid == "aura":
		var rc_au: Dictionary = _roll_hit_crit(base_dmg, crit_rate, crit_mult)
		var ap_col: Color = Color(1.0, 0.46, 0.22, 0.62) if br == "war_drum" else Color(1.0, 0.86, 0.30, 0.58)
		_spawn_ring_fx(p["pos"], 82.0 if br == "war_drum" else 76.0, ap_col, 0.26, 10)
		_spawn_beam(origin, target["pos"], Color(1.0, 0.56, 0.24) if br == "war_drum" else col, 3.0 if br != "" else 2.6, 1 if br == "war_drum" else (2 if br == "gold_totem" else 0))
		_apply_damage(target, float(rc_au["dmg"]), "aura", false, flat_pen)
		if bool(rc_au["crit"]):
			_spawn_crit_fx(target["pos"], float(rc_au["dmg"]), Color(1.0, 0.56, 0.24) if br == "war_drum" else Color(1.0, 0.88, 0.36), int(target["uid"]), bool(target.get("boss", false)) or bool(target.get("elite", false)))
		AudioManager.play_tower_attack_sfx("aura", br, bool(rc_au["crit"]))
	_active_tower_source = NO_TOWER_SOURCE

func _update_projectiles(dt: float) -> void:
	var i: int = projectiles.size() - 1
	while i >= 0:
		var pr: Dictionary = projectiles[i]
		var t_en: Dictionary = _find_enemy_by_uid(int(pr["target_uid"]))
		if not t_en.is_empty():
			pr["tpos"] = t_en["pos"]
		var dest: Vector2 = pr["tpos"]
		var cur: Vector2 = pr["pos"]
		pr["prev"] = cur
		var d: float = cur.distance_to(dest)
		var step: float = float(pr["spd"]) * dt
		if step >= d:
			_active_tower_source = pr["tower_source"]
			_on_projectile_hit(pr, t_en, dest)
			_active_tower_source = NO_TOWER_SOURCE
			var last_p: int = projectiles.size() - 1
			if i != last_p:
				projectiles[i] = projectiles[last_p]
			projectiles.pop_back()
		else:
			pr["pos"] = cur + (dest - cur).normalized() * step
		i -= 1

func _on_projectile_hit(pr: Dictionary, t_en: Dictionary, dest: Vector2) -> void:
	var src: String = str(pr["src"])
	var dmg: float = float(pr["dmg"])
	var dot_dmg: float = float(pr.get("dot_dmg", dmg))
	var pen: float = float(pr.get("pen", 0.0))
	var br: String = str(pr.get("branch", ""))
	if src == "hero_am":
		var t_alive: bool = not t_en.is_empty() and float(t_en["hp"]) > 0.0
		if t_alive:
			_chip_enemy_shield(t_en, true, 0.16)
		var am_aura: Dictionary = _get_aura_buffs_at(hero["pos"])
		var am_meta: Dictionary = _get_hero_meta_bonuses()
		var am_hstar: int = int(GameData.hero_stars.get("archmage", 1))
		var am_lv_c: float = float(mini(25, maxi(1, int(hero.get("lv", 1)))) - 1) * 0.005
		var am_crit_ch: float = 0.12 + am_lv_c + float(am_hstar - 1) * 0.02 + float(am_aura["crit"]) + float(am_meta["crit_rate"]) + _relic_val("eagle_lens", 0.08, 0.04) + _bond_val("war_volley", 0.10) + _abyss_chrono_crit(int(relics_owned.get("abyss_chrono", 0)))
		var am_dmg_eff: float = dmg * (1.0 + _bond_val("siege_thunder", 0.18))
		var am_did_crit: bool = battle_rng.randf() < minf(0.80, am_crit_ch)
		if am_did_crit:
			am_dmg_eff *= minf(CRIT_MULT_CAP, 1.75 + float(am_hstar - 1) * 0.08 + float(am_meta["crit_dmg"]) + _abyss_chrono_cdmg(int(relics_owned.get("abyss_chrono", 0))) + _relic_val("eagle_lens", 0.20, 0.12) + _bond_val("war_volley", 0.20))
		if t_alive:
			t_en["shock_timer"] = maxf(float(t_en.get("shock_timer", 0.0)), 2.4)
		_spawn_ring_fx(dest, 64.0, Color(0.42, 0.9, 1.0, 0.82), 0.22, 2)
		var am_hits: int = 0
		for en_amc in enemies:
			if float(en_amc["hp"]) > 0.0 and (en_amc["pos"] as Vector2).distance_to(dest) <= 64.0:
				am_hits += 1
		var am_focus: float = 1.15 if am_hits <= 1 else 1.0
		var am_hit_any: bool = false
		var am_primary_uid: int = int(t_en.get("uid", -1)) if t_alive else -1
		for en_am in enemies:
			if float(en_am["hp"]) <= 0.0:
				continue
			if (en_am["pos"] as Vector2).distance_to(dest) <= 64.0:
				am_hit_any = true
				var am_chilled: bool = float(en_am.get("freeze_timer", 0.0)) > 0.0 or float(en_am.get("slow_timer", 0.0)) > 0.0
				var shat_mul: float = (1.30 if float(en_am.get("freeze_timer", 0.0)) > 0.0 else (1.12 if float(en_am.get("slow_timer", 0.0)) > 0.0 else 1.0)) * ((1.0 + _bond_val("frost_shatter", 0.15)) if am_chilled else 1.0)
				_apply_slow(en_am, 0.22, 1.8)
				if am_did_crit:
					en_am["shock_timer"] = maxf(float(en_am.get("shock_timer", 0.0)), 1.6)
				_add_armor_shred(en_am, 1.5, 10.0)
				var am_splash_r: float = 1.0 if (am_primary_uid < 0 or int(en_am["uid"]) == am_primary_uid) else 0.40
				_apply_damage(en_am, am_dmg_eff * am_focus * shat_mul * am_splash_r, "hero", false, pen + 3.0, false)
		if am_did_crit and am_hit_any:
			var am_c_uid: int = int(t_en["uid"]) if not t_en.is_empty() else -1
			var am_c_hvt: bool = (bool(t_en.get("boss", false)) or bool(t_en.get("elite", false))) if not t_en.is_empty() else false
			_spawn_crit_fx(dest, am_dmg_eff, Color(1.0, 0.88, 0.34), am_c_uid, am_c_hvt)
			AudioManager.play_hero_attack_sfx("archmage", true)
		return
	if src == "cannon":
		var rad: float = (115.0 if br == "cluster_bomb" else (64.0 if br == "siege_breaker" else 85.0)) * (1.0 + float(_gem_bonuses.get("cannon_splash", 0.0)))
		if active_bonds.has("siege_thunder"):
			dmg *= (1.0 + _bond_val("siege_thunder", 0.18))
		_spawn_ring_fx(dest, rad, Color(1.0, 0.54, 0.16, 0.82), 0.26, 1)
		for en in enemies:
			if bool(en["flying"]) and br != "cluster_bomb":
				continue
			if (en["pos"] as Vector2).distance_to(dest) <= rad:
				var is_sb_hvt: bool = bool(en["boss"]) or bool(en["elite"]) or float(en["armor"]) >= 8.0
				var sb_mul: float = (3.00 if is_sb_hvt else 1.85) if br == "siege_breaker" else (0.78 if br == "cluster_bomb" else 1.0)
				var d_eff: float = dmg * sb_mul * ((1.0 + _bond_val("frost_shatter", 0.25)) if (active_bonds.has("frost_shatter") and (float(en["slow_timer"]) > 0.0 or float(en["freeze_timer"]) > 0.0)) else 1.0)
				var stun_ch: float = (0.26 if br == "siege_breaker" else 0.0) + float(_gem_bonuses.get("cannon_stun", 0.0))
				if stun_ch > 0.0 and battle_rng.randf() < minf(0.50, stun_ch):
					if _apply_hard_cc(en, "stun", 0.75 if br == "siege_breaker" else 0.65):
						AudioManager.play_status_proc_sfx("stun")
				if br == "siege_breaker":
					_add_armor_shred(en, 3.0, 12.0)
				elif br == "cluster_bomb":
					_add_armor_shred(en, 2.0, 8.0)
				_apply_damage(en, d_eff, "cannon", false, pen + (7.0 if br == "siege_breaker" else (3.0 if br == "cluster_bomb" else 0.0)), false)
		if br == "cluster_bomb":
			var cb_rad: float = 64.0 * (1.0 + float(_gem_bonuses.get("cannon_splash", 0.0)))
			for cb_i in range(3):
				var cb_ang: float = float(cb_i) * (TAU / 3.0) + 0.52
				var cb_pt: Vector2 = dest + Vector2(cos(cb_ang), sin(cb_ang)) * 46.0
				_spawn_ring_fx(cb_pt, cb_rad, Color(1.0, 0.64, 0.22, 0.70), 0.20, 1)
				for en_cb in enemies:
					if (en_cb["pos"] as Vector2).distance_to(cb_pt) <= cb_rad:
						var cb_d: float = dmg * 0.35
						if active_bonds.has("frost_shatter") and (float(en_cb["slow_timer"]) > 0.0 or float(en_cb["freeze_timer"]) > 0.0):
							cb_d *= (1.0 + _bond_val("frost_shatter", 0.25))
						_apply_damage(en_cb, cb_d, "cannon", false, pen + 3.0, false)
		if bool(pr.get("crit", false)):
			var cn_c_uid: int = int(t_en["uid"]) if not t_en.is_empty() else -1
			var cn_c_hvt: bool = (bool(t_en.get("boss", false)) or bool(t_en.get("elite", false))) if not t_en.is_empty() else false
			_spawn_crit_fx(dest, dmg, Color(1.0, 0.62, 0.24), cn_c_uid, cn_c_hvt)
		return
	if t_en.is_empty():
		return
	if src == "frost":
		var was_chilled_il: bool = float(t_en["freeze_timer"]) > 0.0 or float(t_en["slow_timer"]) > 0.0
		if br == "ice_lance":
			if float(t_en["freeze_timer"]) > 0.0:
				dmg *= 3.45
			elif float(t_en["slow_timer"]) > 0.0:
				dmg *= 2.95
			if was_chilled_il:
				_add_armor_shred(t_en, 2.5, 8.0)
				if bool(t_en.get("boss", false)) or bool(t_en.get("elite", false)):
					t_en["sunder_timer"] = maxf(float(t_en.get("sunder_timer", 0.0)), 3.0)
		_apply_slow(t_en, 0.42 + float(_gem_bonuses.get("frost_slow", 0.0)), 3.0)
		var is_shatter_proc: bool = (br == "ice_lance" and was_chilled_il)
		if is_shatter_proc:
			AudioManager.play_status_proc_sfx("shatter")
		_spawn_ring_fx(dest, 108.0 if br == "blizzard_spire" else (46.0 if is_shatter_proc else 34.0), Color(0.42, 0.88, 1.0, 0.78 if is_shatter_proc else 0.72), 0.24 if is_shatter_proc else 0.22, 8 if is_shatter_proc else 2)
		var bs_main_focus: float = 1.0
		if br == "blizzard_spire":
			var bs_slow: float = 0.50 + float(_gem_bonuses.get("frost_slow", 0.0))
			var bs_frz: float = 0.15 + float(_gem_bonuses.get("frost_freeze", 0.0)) * 0.65
			var bs_hits: int = 0
			for en_c in enemies:
				if float(en_c["hp"]) > 0.0 and (en_c["pos"] as Vector2).distance_to(dest) <= 110.0:
					bs_hits += 1
			var bs_focus: float = 1.35 if bs_hits <= 1 else (1.15 if bs_hits == 2 else 1.0)
			bs_main_focus = bs_focus
			for en in enemies:
				if float(en["hp"]) <= 0.0:
					continue
				if (en["pos"] as Vector2).distance_to(dest) <= 110.0:
					var was_frz: bool = float(en["freeze_timer"]) > 0.0
					var was_chilled: bool = was_frz or float(en["slow_timer"]) > 0.0
					var fs_aoe: float = (1.60 if was_frz else (1.40 if was_chilled else 1.0)) * bs_focus * ((1.0 + _bond_val("frost_shatter", 0.15)) if (active_bonds.has("frost_shatter") and was_chilled) else 1.0)
					_apply_slow(en, bs_slow, 3.0)
					_add_armor_shred(en, 2.0, 8.0)
					if int(en["uid"]) != int(t_en["uid"]):
						_apply_damage(en, dmg * fs_aoe * (1.0 + _bond_val("siege_thunder", 0.18)), "frost", false, pen + 2.0)
					if battle_rng.randf() < bs_frz:
						_apply_hard_cc(en, "freeze", 0.75)
		var frz_base: float = 0.20 if br == "blizzard_spire" else (0.24 if br == "ice_lance" else 0.14)
		if battle_rng.randf() < (frz_base + float(_gem_bonuses.get("frost_freeze", 0.0))):
			_apply_hard_cc(t_en, "freeze", 0.85)
		var bs_main_chill: float = (1.60 if float(t_en["freeze_timer"]) > 0.0 else (1.40 if float(t_en["slow_timer"]) > 0.0 else 1.0)) * bs_main_focus if br == "blizzard_spire" else 1.0
		var fs_main: float = bs_main_chill * (1.0 + _bond_val("frost_shatter", 0.15)) * ((1.0 + _bond_val("siege_thunder", 0.18)) if br == "blizzard_spire" else 1.0)
		_apply_damage(t_en, dmg * fs_main, "frost", false, pen + (5.0 if br == "ice_lance" else (2.0 if br == "blizzard_spire" else 0.0)), not is_shatter_proc)
		if bool(pr.get("crit", false)):
			_spawn_crit_fx(dest, dmg * fs_main, Color(0.56, 0.94, 1.0), int(t_en["uid"]), bool(t_en.get("boss", false)) or bool(t_en.get("elite", false)))
	elif src == "poison":
		var base_pdot: float = dot_dmg * (0.48 + float(_gem_bonuses.get("poison_dot", 0.0)))
		var was_poisoned: bool = _live_poison_dps(t_en) > 0.0
		if br == "venom_lord":
			_apply_poison(t_en, base_pdot * 1.45, base_pdot * 1.45, base_pdot * 5.6, 5.0)
			_add_armor_shred(t_en, 2.5, 10.0)
		else:
			_apply_poison(t_en, base_pdot, base_pdot, base_pdot, 4.5 if br == "plague_cloud" else 5.0)
		t_en["anti_heal_timer"] = 14.0
		_spawn_ring_fx(dest, 100.0 if br == "plague_cloud" else 32.0, Color(0.52, 0.96, 0.24, 0.65), 0.22, 3)
		var pc_focus: float = 1.0
		if br == "plague_cloud":
			var pc_hits: int = 0
			for en_pc in enemies:
				if float(en_pc["hp"]) > 0.0 and (en_pc["pos"] as Vector2).distance_to(dest) <= 104.0:
					pc_hits += 1
			pc_focus = 1.35 if pc_hits <= 1 else (1.15 if pc_hits == 2 else 1.0)
			var pc_st_mul: float = 1.0 + _bond_val("siege_thunder", 0.18)
			var pc_dot: float = dot_dmg * pc_st_mul * (0.48 + float(_gem_bonuses.get("poison_dot", 0.0)) * 0.85)
			for en in enemies:
				if float(en["hp"]) <= 0.0:
					continue
				if (en["pos"] as Vector2).distance_to(dest) <= 104.0:
					_apply_poison(en, pc_dot, pc_dot * 0.85, pc_dot * 2.6, 4.5, true)
					en["anti_heal_timer"] = 14.0
					_add_armor_shred(en, 2.0, 8.0)
					if int(en["uid"]) != int(t_en["uid"]):
						_apply_damage(en, dmg * 0.72 * pc_focus * pc_st_mul, "poison", false, pen + 2.0)
		var vl_bite: float = 1.95 if (bool(t_en.get("boss", false)) or bool(t_en.get("elite", false))) else 1.60
		var vl_mul: float = vl_bite if (br == "venom_lord" and was_poisoned) else (pc_focus * (1.0 + _bond_val("siege_thunder", 0.18)) if br == "plague_cloud" else 1.0)
		if br == "venom_lord" and was_poisoned:
			_spawn_ring_fx(dest, 38.0, Color(0.78, 0.40, 1.0, 0.84), 0.20, 12)
			AudioManager.play_status_proc_sfx("venom_bite")
		_apply_damage(t_en, dmg * vl_mul, "poison", false, pen + (4.0 if br == "venom_lord" else (2.0 if br == "plague_cloud" else 0.0)))
		if bool(pr.get("crit", false)):
			_spawn_crit_fx(dest, dmg * vl_mul, Color(0.64, 1.0, 0.34), int(t_en["uid"]), bool(t_en.get("boss", false)) or bool(t_en.get("elite", false)))
	else:
		var hit_d: float = dmg * ((SNIPER_PRIORITY_HIT if (bool(t_en["boss"]) or bool(t_en["elite"])) else SNIPER_NORMAL_HIT) if br == "sniper" else (MULTISHOT_HIT if br == "multishot" else 1.0))
		_apply_damage(t_en, hit_d, src, false, pen + (6.0 if br == "sniper" else (3.0 if br == "multishot" else 0.0)), br != "sniper")
		var did_crit_a: bool = bool(pr.get("crit", false))
		if did_crit_a:
			_spawn_crit_fx(dest, hit_d, Color(1.0, 0.88, 0.34), int(t_en["uid"]), bool(t_en.get("boss", false)) or bool(t_en.get("elite", false)))
		if br == "sniper" and particles.size() < _particle_cap():
			var s_dir: Vector2 = (dest - (pr["start"] as Vector2)).normalized()
			particles.append({"kind": "ring", "pos": dest, "r": 32.0 if did_crit_a else 26.0, "col": Color(1.0, 0.92, 0.46, 0.94), "t": 0.18, "max_t": 0.18, "style": 7, "dir": s_dir})
		elif not did_crit_a and particles.size() < _low_prio_particle_cap():
			_spawn_ring_fx(dest, 15.0, Color(1.0, 0.94, 0.72, 0.72), 0.13)

func _chain_strike(first: Dictionary, bounces: int, dmg: float, src: String, pen: float = 0.0, decay: float = 0.86, isolated_echo: float = 0.0) -> void:
	var visited: Dictionary = {}
	var cur: Dictionary = first
	var cur_dmg: float = dmg * (1.0 + _bond_val("siege_thunder", 0.18))
	var bolt_c: Color = Color(0.84, 0.50, 1.0) if src == "hero" else Color(0.62, 0.84, 1.0)
	for b in range(bounces):
		if cur.is_empty():
			break
		visited[int(cur["uid"])] = true
		if src == "lightning":
			cur["shock_timer"] = 3.5
			if b < 3 and particles.size() < _low_prio_particle_cap():
				_spawn_ring_fx(cur["pos"], 22.0, Color(0.68, 0.86, 1.0, 0.78), 0.16, 9)
		elif src == "hero":
			cur["hex_timer"] = maxf(float(cur["hex_timer"]), 3.0)
		_apply_damage(cur, cur_dmg, src, false, pen, false)
		var next_en: Dictionary = {}
		var best_d_sq: float = 195.0 * 195.0
		var cur_pos: Vector2 = cur["pos"]
		for en in enemies:
			if float(en["hp"]) <= 0.0 or visited.has(int(en["uid"])):
				continue
			var dd_sq: float = (en["pos"] as Vector2).distance_squared_to(cur_pos)
			if dd_sq < best_d_sq:
				best_d_sq = dd_sq
				next_en = en
		if not next_en.is_empty():
			_spawn_lightning_bolt(cur["pos"], next_en["pos"], bolt_c)
		elif b == 0 and isolated_echo > 0.0 and float(cur["hp"]) > 0.0:
			_spawn_lightning_bolt((cur["pos"] as Vector2) + Vector2(0.0, -48.0), cur["pos"], bolt_c.lightened(0.18))
			_spawn_ring_fx(cur["pos"], 30.0, Color(bolt_c.r, bolt_c.g, bolt_c.b, 0.88), 0.18, 9)
			AudioManager.play_status_proc_sfx("smite")
			_apply_damage(cur, cur_dmg * isolated_echo, src, false, pen, false)
		cur = next_en
		cur_dmg *= decay

func _chain_mythic(first: Dictionary, bounces: int, dmg: float, p1: String, p2: String, pen: float, cryo_slow: float = 0.0, cryo_frz: float = 0.0, target_hit_counts: Dictionary = {}, max_hits_per_target: int = 0) -> void:
	var visited: Dictionary = {}
	var cur: Dictionary = first
	var cur_dmg: float = dmg * (1.0 + _bond_val("siege_thunder", 0.18))
	for b in range(bounces):
		if cur.is_empty():
			break
		var cur_uid: int = int(cur["uid"])
		if max_hits_per_target > 0 and int(target_hit_counts.get(cur_uid, 0)) >= max_hits_per_target:
			break
		if max_hits_per_target > 0:
			target_hit_counts[cur_uid] = int(target_hit_counts.get(cur_uid, 0)) + 1
		visited[cur_uid] = true
		cur["shock_timer"] = 4.5 if cryo_slow <= 0.0 else 4.0
		if cryo_slow <= 0.0:
			_add_armor_shred(cur, 1.5, 8.0)
		var hit_dmg: float = cur_dmg
		if cryo_slow > 0.0:
			if b == 0:
				hit_dmg *= 1.25
			if float(cur["slow_timer"]) > 0.0 or float(cur["freeze_timer"]) > 0.0:
				hit_dmg *= 1.40 * (1.0 + _bond_val("frost_shatter", 0.15))
			_apply_slow(cur, cryo_slow, 3.5)
			_add_armor_shred(cur, 2.0, 10.0)
			var frz_ch: float = cryo_frz if b == 0 else cryo_frz * 0.60
			if frz_ch > 0.0 and battle_rng.randf() < frz_ch:
				_apply_hard_cc(cur, "freeze", 1.0 if b == 0 else 0.80)
		if b < 3 and cryo_slow <= 0.0 and particles.size() < _low_prio_particle_cap():
			_spawn_ring_fx(cur["pos"], 24.0, Color(0.58, 0.78, 1.0, 0.80), 0.16, 9)
		_apply_mythic_damage(cur, hit_dmg, p1, p2, false, pen, false)
		var next_en: Dictionary = {}
		var best_d_sq: float = 215.0 * 215.0
		var cur_pos_m: Vector2 = cur["pos"]
		for en in enemies:
			var euid: int = int(en["uid"])
			if float(en["hp"]) <= 0.0 or visited.has(euid):
				continue
			if max_hits_per_target > 0 and int(target_hit_counts.get(euid, 0)) >= max_hits_per_target:
				continue
			var dd_sq: float = (en["pos"] as Vector2).distance_squared_to(cur_pos_m)
			if dd_sq < best_d_sq:
				best_d_sq = dd_sq
				next_en = en
		if not next_en.is_empty():
			var m_bolt_c: Color = Color(0.52, 0.96, 1.0) if cryo_slow > 0.0 else Color(0.62, 0.76, 1.0)
			_spawn_lightning_bolt(cur["pos"], next_en["pos"], m_bolt_c)
		elif b == 0 and cryo_slow > 0.0 and float(cur["hp"]) > 0.0:
			_spawn_ring_fx(cur["pos"], 42.0, Color(0.56, 0.95, 1.0, 0.88), 0.22, 8)
			AudioManager.play_status_proc_sfx("smite")
			_apply_mythic_damage(cur, hit_dmg * 0.65, p1, p2, false, pen, false)
		cur = next_en
		cur_dmg *= (0.88 if cryo_slow > 0.0 else 0.80)

func _splash_mythic(center: Vector2, rad: float, dmg: float, p1: String, p2: String, pen: float, corrosive: bool, cryo: bool = false, dot_dmg: float = -1.0) -> void:
	var eff_dot_dmg: float = dmg if dot_dmg < 0.0 else dot_dmg
	var col: Color = Color(0.62, 0.96, 0.25, 0.82) if corrosive else Color(0.45, 0.88, 1.0, 0.82)
	_spawn_ring_fx(center, rad, col, 0.3, 3 if corrosive else 2)
	if corrosive:
		_spawn_ring_fx(center, 46.0, Color(0.76, 1.0, 0.34, 0.90), 0.22, 12)
	elif cryo:
		_spawn_ring_fx(center, 46.0, Color(0.76, 0.98, 1.0, 0.90), 0.22, 8)
	var rad_sq: float = rad * rad
	var inner_sq: float = 46.0 * 46.0
	for en in enemies:
		if float(en["hp"]) <= 0.0:
			continue
		var d_sq: float = (en["pos"] as Vector2).distance_squared_to(center)
		if d_sq <= rad_sq:
			var eff: float = dmg * (1.0 + _bond_val("siege_thunder", 0.18))
			if active_bonds.has("frost_shatter") and (float(en["slow_timer"]) > 0.0 or float(en["freeze_timer"]) > 0.0):
				eff *= (1.0 + _bond_val("frost_shatter", 0.25))
			if corrosive:
				if d_sq <= inner_sq:
					eff *= (2.00 if (bool(en["boss"]) or bool(en["elite"])) else 1.60)
				if float(en.get("poison_timer", 0.0)) > 0.0:
					eff *= 1.22
				_add_armor_shred(en, 3.0, 12.0)
				en["anti_heal_timer"] = 14.0
				var pd_dot: float = eff_dot_dmg * (0.28 + float(_gem_bonuses.get("poison_dot", 0.0)) * 0.80)
				_apply_poison(en, pd_dot * 0.70, pd_dot * 0.70, pd_dot * 2.4, 5.0, true)
			if cryo:
				if float(en["freeze_timer"]) > 0.0:
					eff *= 1.80
				elif float(en["slow_timer"]) > 0.0:
					eff *= 1.50
				else:
					eff *= 1.20
				if d_sq <= inner_sq:
					eff *= 1.30
				var cf_slow: float = minf(0.72, 0.56 + float(_gem_bonuses.get("frost_slow", 0.0)) * 0.80)
				var cf_frz: float = minf(0.48, 0.28 + float(_gem_bonuses.get("frost_freeze", 0.0)) * 0.80)
				_apply_slow(en, cf_slow, 3.5)
				_add_armor_shred(en, 2.5, 10.0)
				if battle_rng.randf() < cf_frz:
					_apply_hard_cc(en, "freeze", 0.95)
			if p1 == "cannon" or p2 == "cannon":
				var m_stun: float = minf(0.32, float(_gem_bonuses.get("cannon_stun", 0.0)) * 0.80)
				if m_stun > 0.0 and battle_rng.randf() < m_stun:
					if _apply_hard_cc(en, "stun", 0.6):
						AudioManager.play_status_proc_sfx("stun")
			_apply_mythic_damage(en, eff, p1, p2, false, pen, false)

func _deal_splash(center: Vector2, rad: float, dmg: float, src: String, pen: float = 0.0) -> void:
	_spawn_ring_fx(center, rad, Color(0.45, 0.84, 1.0, 0.72), 0.24)
	var rad_sq: float = rad * rad
	for en in enemies:
		if (en["pos"] as Vector2).distance_squared_to(center) <= rad_sq:
			_apply_damage(en, dmg, src, false, pen)

func _spawn_beam(a: Vector2, b: Vector2, col: Color, width: float = 3.0, style: int = 0) -> void:
	if particles.size() >= _low_prio_particle_cap():
		return
	particles.append({"kind": "beam", "a": a, "b": b, "col": col, "w": width, "t": 0.15, "max_t": 0.15, "style": style})

func _spawn_lightning_bolt(a: Vector2, b: Vector2, col: Color) -> void:
	if particles.size() >= _particle_cap():
		return
	var pts: PackedVector2Array = PackedVector2Array([a])
	var diff: Vector2 = b - a
	var perp: Vector2 = Vector2(-diff.y, diff.x).normalized()
	for s in range(1, 5):
		var frac: float = float(s) / 5.0
		var jitter: float = randf_range(-16.0, 16.0)
		pts.append(a + diff * frac + perp * jitter)
	pts.append(b)
	var fork_a: Vector2 = pts[2]
	var fork_b: Vector2 = fork_a + perp * randf_range(-22.0, 22.0) + diff * 0.22
	particles.append({"kind": "bolt", "pts": pts, "fork_a": fork_a, "fork_b": fork_b, "col": col, "t": 0.16, "max_t": 0.16})

func _spawn_ring_fx(pos: Vector2, max_r: float, col: Color, dur: float = 0.25, style: int = 0) -> void:
	if particles.size() >= (_low_prio_particle_cap() if max_r < 22.0 else _particle_cap()):
		return
	particles.append({"kind": "ring", "pos": pos, "r": max_r, "col": col, "t": dur, "max_t": dur, "style": style})

func _tower_source(pad_idx: int) -> Vector2i:
	return Vector2i(pad_idx, int(pads[pad_idx]["tower_serial"]))

func _credit_tower_damage(source: Vector2i, dealt: float, killed: bool) -> void:
	if source == NO_TOWER_SOURCE:
		return
	var p: Dictionary = pads[source.x]
	if int(p["tower_serial"]) != source.y:
		_retired_dmg_total += dealt
		_retired_kills_total += int(killed)
	else:
		p["dealt_dmg"] = float(p["dealt_dmg"]) + dealt
		p["kills"] = int(p["kills"]) + int(killed)

func _credit_pad_damage(en: Dictionary, dealt: float) -> void:
	if dealt > 0.0 and _active_tower_source != NO_TOWER_SOURCE:
		_credit_tower_damage(_active_tower_source, dealt, float(en["hp"]) <= 0.0)
		en["last_hit_pad"] = _active_tower_source.x

func _live_poison_dps(en: Dictionary) -> float:
	return float(en["poison_dps"]) if float(en["poison_timer"]) > 0.0 else 0.0

func _refresh_poison(en: Dictionary, current_dps: float, added_dps: float, duration: float) -> Dictionary:
	if current_dps <= 0.0:
		en.erase("plague_contagion")
		en["poison_sources"] = {}
	en["poison_dps"] = current_dps + added_dps
	en["poison_timer"] = maxf(float(en["poison_timer"]), duration)
	return en["poison_sources"]

func _apply_poison(en: Dictionary, initial_dps: float, stack_dps: float, cap_dps: float, duration: float, contagious: bool = false) -> void:
	if float(en["hp"]) <= 0.0 or initial_dps <= 0.0:
		return
	var current: float = _live_poison_dps(en)
	# A weaker application must not keep a strong stack alive indefinitely.
	if current > cap_dps and not is_equal_approx(current, cap_dps):
		return
	var gained: float = maxf(0.0, minf(cap_dps - current, stack_dps)) if current > 0.0 else initial_dps
	var sources: Dictionary = _refresh_poison(en, current, gained, duration)
	if gained > 0.0:
		sources[_active_tower_source] = float(sources.get(_active_tower_source, 0.0)) + gained
	if contagious:
		en["plague_contagion"] = true

func _apply_poison_damage(en: Dictionary, raw_dmg: float, sources: Dictionary, total_dps: float) -> void:
	var dealt: float = _apply_damage_internal(en, raw_dmg, true, 0.0, false)
	damage_stats["poison"] += dealt
	if dealt <= 0.0 or total_dps <= 0.0:
		return
	# Resolve armor/status/shields once, then split actual damage by the applied stacks.
	var leading_source: Vector2i = NO_TOWER_SOURCE
	var leading_dps: float = 0.0
	for source: Vector2i in sources:
		var dps: float = float(sources[source])
		_credit_tower_damage(source, dealt * dps / total_dps, false)
		if dps > leading_dps:
			leading_dps = dps
			leading_source = source
	if leading_source != NO_TOWER_SOURCE:
		en["last_hit_pad"] = leading_source.x
		if float(en["hp"]) <= 0.0:
			_credit_tower_damage(leading_source, 0.0, true)

func _add_armor_shred(en: Dictionary, amount: float, source_cap: float) -> void:
	var current: float = float(en.get("armor_shred", 0.0))
	if current < source_cap:
		en["armor_shred"] = minf(source_cap, current + amount)

func _apply_slow(en: Dictionary, pct: float, dur: float) -> void:
	if en.is_empty() or float(en.get("hp", 0.0)) <= 0.0:
		return
	var eff_pct: float = pct * (0.55 if bool(en.get("boss", false)) else 1.0)
	en["slow_pct"] = maxf(float(en.get("slow_pct", 0.0)), eff_pct)
	en["slow_timer"] = maxf(float(en.get("slow_timer", 0.0)), dur)

func _apply_hard_cc(en: Dictionary, kind: String, dur: float) -> bool:
	if en.is_empty() or float(en.get("hp", 0.0)) <= 0.0 or dur <= 0.0:
		return false
	var timer_key: String = "freeze_timer" if kind == "freeze" else "stun_timer"
	if bool(en.get("boss", false)):
		if float(en.get("cc_immune_timer", 0.0)) > 0.0:
			return false
		if float(en.get("freeze_timer", 0.0)) > 0.05 or float(en.get("stun_timer", 0.0)) > 0.05:
			return false
		var stage: int = int(en.get("cc_dr_stage", 0))
		var dr_mul: float = 1.0 if stage <= 0 else (0.50 if stage == 1 else 0.25)
		var eff_dur: float = dur * 0.50 * dr_mul
		en[timer_key] = maxf(float(en.get(timer_key, 0.0)), eff_dur)
		stage += 1
		if stage >= 3:
			en["cc_dr_stage"] = 0
			en["cc_dr_window"] = 0.0
			en["cc_immune_timer"] = 4.0
		else:
			en["cc_dr_stage"] = stage
			en["cc_dr_window"] = 3.5
		return true
	en[timer_key] = maxf(float(en.get(timer_key, 0.0)), dur * (VANGUARD_CC_MULT if bool(en.get("vanguard", false)) else 1.0))
	return true

func has_enemy_shield(en: Dictionary) -> bool:
	return float(en.get("shield", 0.0)) > 0.0 or int(en.get("shield_taps", 0)) > 0

func grant_enemy_shield(en: Dictionary, ratio_of_max_hp: float, max_cap_ratio: float = 0.25) -> float:
	if en.is_empty() or float(en.get("hp", 0.0)) <= 0.0 or ratio_of_max_hp <= 0.0:
		return 0.0
	var max_hp_v: float = maxf(1.0, float(en.get("max_hp", 1.0)))
	var add_sh: float = max_hp_v * ratio_of_max_hp
	var cap_sh: float = max_hp_v * max_cap_ratio
	var prev_sh: float = float(en.get("shield", 0.0))
	var next_sh: float = minf(cap_sh, prev_sh + add_sh)
	en["shield"] = next_sh
	en["max_shield"] = maxf(float(en.get("max_shield", 0.0)), next_sh)
	en["shield_taps"] = 0
	return maxf(0.0, next_sh - prev_sh)

func _on_shield_broken(en: Dictionary, show_text: bool = true) -> void:
	en["shield"] = 0.0
	en["shield_taps"] = 0
	_apply_hard_cc(en, "stun", 0.85)
	_add_armor_shred(en, 2.5, 12.0)
	_try_interrupt_boss_cast(en, 1.2, false)
	var bpos_sb: Vector2 = en["pos"]
	_spawn_shield_chip_fx(bpos_sb, true)
	_spawn_ring_fx(bpos_sb, 74.0 if bool(en.get("boss", false)) else 46.0, Color(0.56, 0.96, 1.0, 0.92), 0.30, 8)
	AudioManager.play_sfx("shield_break", -4.6, 1.08)
	if show_text:
		var sb_txt: String = "🛡 SHATTER!" if I18n.lang == "en" else "🛡 破盾!"
		_spawn_float_text(bpos_sb + Vector2(0.0, -18.0), sb_txt, Color(0.45, 0.95, 1.0), 3 if bool(en.get("boss", false)) else 2)

func _apply_mythic_damage(en: Dictionary, raw_dmg: float, p1: String, p2: String, is_true: bool, pen: float, can_evade: bool = true) -> void:
	var sh_mul: float = 2.0 if (p1 == "lightning" or p2 == "lightning" or pen >= 6.0) else 1.0
	var dealt: float = _apply_damage_internal(en, raw_dmg, is_true, pen, can_evade, sh_mul)
	damage_stats[p1] = float(damage_stats.get(p1, 0.0)) + dealt * 0.5
	damage_stats[p2] = float(damage_stats.get(p2, 0.0)) + dealt * 0.5
	_credit_pad_damage(en, dealt)

func _apply_damage(en: Dictionary, raw_dmg: float, src: String, is_true: bool, pen: float = 0.0, can_evade: bool = true) -> void:
	var sh_mul: float = 2.0 if (src == "lightning" or src == "hero" or src == "skills" or pen >= 6.0) else 1.0
	var dealt: float = _apply_damage_internal(en, raw_dmg, is_true, pen, can_evade, sh_mul)
	if damage_stats.has(src):
		damage_stats[src] = float(damage_stats[src]) + dealt
	_credit_pad_damage(en, dealt)

func _apply_damage_internal(en: Dictionary, raw_dmg: float, is_true: bool, pen: float, can_evade: bool = true, shield_mul: float = 1.0) -> float:
	if float(en["hp"]) <= 0.0:
		return 0.0
	var eff_ev: float = float(en["evasion"])
	if can_evade and not is_true and eff_ev > 0.0 and float(en["freeze_timer"]) <= 0.0 and float(en["stun_timer"]) <= 0.0:
		if float(en.get("slow_timer", 0.0)) > 0.0 or float(en.get("shock_timer", 0.0)) > 0.0 or float(en.get("hex_timer", 0.0)) > 0.0:
			eff_ev *= 0.5
		if relics_owned.has("eagle_lens"):
			eff_ev *= 0.5
	if can_evade and not is_true and eff_ev > 0.0 and float(en["freeze_timer"]) <= 0.0 and float(en["stun_timer"]) <= 0.0 and battle_rng.randf() < eff_ev:
		en["evade_fx_t"] = 0.28
		if _pulse_t - float(en.get("miss_fx_t", -10.0)) >= 0.45:
			en["miss_fx_t"] = _pulse_t
			_spawn_ring_fx(en["pos"], 26.0, Color(0.78, 0.66, 1.0, 0.78), 0.18)
			_spawn_float_text(en["pos"] + Vector2(0.0, -14.0), I18n.t("float_miss"), Color(0.86, 0.92, 1.0))
			AudioManager.play_status_proc_sfx("evade")
		return 0.0
	var add_mult: float = 1.0
	if float(en["shock_timer"]) > 0.0:
		add_mult += 0.20
	if float(en["hex_timer"]) > 0.0:
		add_mult += 0.24
	if bool(en["boss"]) or bool(en["elite"]):
		add_mult += float(_gem_bonuses.get("boss_dmg", 0.0))
		if bool(en["boss"]) and (float(en["laps"]) >= 2.0 or _boss_overtime_ticks > 0):
			var lap_b: float = (0.18 + floorf(float(en["laps"]) - 2.0) * 0.14) if float(en["laps"]) >= 2.0 else 0.0
			add_mult += minf(1.20, lap_b + float(_boss_overtime_ticks) * 0.15)
	elif wave % 5 == 0 and float(en["laps"]) >= 2.5:
		add_mult += minf(1.20, 0.25 + floorf(float(en["laps"]) - 2.0) * 0.25)
	var final_mul: float = 1.0
	var fh_mul: float = _relic_val("frost_heart", 0.11, 0.05)
	if fh_mul > 0.0 and (float(en["slow_timer"]) > 0.0 or float(en["freeze_timer"]) > 0.0 or float(en["stun_timer"]) > 0.0):
		final_mul *= (1.0 + fh_mul)
	if active_bonds.has("toxic_rot") and float(en.get("poison_timer", 0.0)) > 0.0 and (float(en["slow_timer"]) > 0.0 or float(en["freeze_timer"]) > 0.0):
		final_mul *= (1.0 + _bond_val("toxic_rot", 0.18))
	if bool(en["boss"]) or bool(en["elite"]):
		var gs_mul: float = _relic_val("giant_slayer", 0.12, 0.05)
		if gs_mul > 0.0:
			final_mul *= (1.0 + gs_mul)
		if active_bonds.has("dark_ritual"):
			final_mul *= (1.0 + _bond_val("dark_ritual", 0.22))
		if float(en.get("sunder_timer", 0.0)) > 0.0:
			final_mul *= 1.18
	elif float(en.get("sunder_timer", 0.0)) > 0.0:
		final_mul *= 1.10
	var final_dmg: float = raw_dmg * add_mult * final_mul
	var eff_pen: float = pen * (0.75 if run_mutators.has("ironclad") else 1.0)
	var eff_armor: float = maxf(-4.0, float(en["armor"]) - float(en["armor_shred"]) - eff_pen)
	var phys_factor: float = (1.0 - eff_armor * 0.03) if eff_armor < 0.0 else (1.0 / (1.0 + eff_armor * 0.055))
	var armor_factor: float = maxf(1.0, phys_factor) if is_true else phys_factor
	final_dmg *= armor_factor
	if float(en.get("shield", 0.0)) <= 0.0 and int(en.get("shield_taps", 0)) > 0:
		grant_enemy_shield(en, 0.16)
	var cur_sh: float = float(en.get("shield", 0.0))
	var dealt: float
	if cur_sh > 0.0:
		var eff_sh_mul: float = maxf(1.0, shield_mul)
		var sh_dmg: float = final_dmg * eff_sh_mul
		if sh_dmg >= cur_sh:
			var overflow_hp_dmg: float = (sh_dmg - cur_sh) / eff_sh_mul
			dealt = cur_sh + minf(float(en["hp"]), overflow_hp_dmg)
			_on_shield_broken(en, true)
			en["hp"] = float(en["hp"]) - overflow_hp_dmg
		else:
			dealt = sh_dmg
			en["shield"] = cur_sh - sh_dmg
			final_dmg = 0.0
	else:
		dealt = minf(float(en["hp"]), final_dmg)
		en["hp"] = float(en["hp"]) - final_dmg
	if float(en["hp"]) > 0.0 and bool(en.get("boss", false)):
		var ps_arr: Array = en.get("phase_shields", [])
		if not ps_arr.is_empty():
			var hp_ratio_ps: float = float(en["hp"]) / maxf(1.0, float(en["max_hp"]))
			if hp_ratio_ps <= float(ps_arr[0]):
				ps_arr.remove_at(0)
				var ps_ratio: float = 0.12 if str(en.get("id", "")) == "lich_lord" else 0.10
				var added_ps: float = grant_enemy_shield(en, ps_ratio, 0.25)
				if added_ps > 0.0:
					var bpos_ps: Vector2 = en["pos"]
					_spawn_ring_fx(bpos_ps, 98.0, Color(0.45, 0.95, 1.0, 0.92), 0.38, 10)
					_spawn_ring_fx(bpos_ps, 58.0, Color(1.0, 0.94, 0.62, 0.88), 0.28, 4)
					if particles.size() < _particle_cap() - 4:
						for psi in range(4):
							var psa: float = float(psi) * (PI * 0.5) + 0.4
							particles.append({"kind": "sparkle", "pos": bpos_ps + Vector2(cos(psa) * 18.0, sin(psa) * 12.0), "vel": Vector2(cos(psa) * 78.0, sin(psa) * 52.0 - 28.0), "r": 4.4, "col": Color(0.68, 0.98, 1.0, 0.96), "t": 0.34, "max_t": 0.34})
					_death_shake_left = maxf(_death_shake_left, 0.06)
					var ps_txt: String = "🛡 PHASE SHIELD!" if I18n.lang == "en" else ("🛡 護盾階段!" if I18n.lang == "zh_tw" else "🛡 护盾阶段!")
					_spawn_float_text(bpos_ps + Vector2(0.0, -28.0), ps_txt, Color(0.45, 0.95, 1.0), 3)
					AudioManager.play_sfx("aura", -5.2, 0.82)
					AudioManager.play_sfx("frost", -7.5, 0.96)
	if active_anomaly == "blood" and bool(en["boss"]):
		_cached_blood_frenzy_valid = false
	var hp_max_r: float = maxf(1.0, float(en["max_hp"]))
	if (bool(en.get("boss", false)) or bool(en.get("elite", false))) and final_dmg >= hp_max_r * 0.02:
		en["hp_trail_hold"] = 0.14
	if final_dmg >= hp_max_r * 0.08:
		en["recoil"] = maxf(float(en.get("recoil", 0.0)), 0.85)
	elif final_dmg >= maxf(1.0, hp_max_r * 0.015) and float(en.get("recoil", 0.0)) <= 0.0:
		en["recoil"] = 1.0
	return maxf(0.0, dealt)

func _on_enemy_killed(en: Dictionary) -> void:
	_leave_corpse(en)
	var pos: Vector2 = en["pos"]
	var poison_dps: float = _live_poison_dps(en)
	if bool(en.get("plague_contagion", false)) and poison_dps > 0.0:
		var spread_dps: float = poison_dps * 0.85
		var det_base: float = poison_dps * 1.15
		var sources: Dictionary = en["poison_sources"]
		_spawn_ring_fx(pos, 105.0, Color(0.50, 0.94, 0.24, 0.62), 0.24, 3)
		var spread_arcs: int = 0
		for other in enemies:
			if int(other["uid"]) != int(en["uid"]) and float(other.get("hp", 0.0)) > 0.0 and (other["pos"] as Vector2).distance_to(pos) <= 105.0:
				var current: float = _live_poison_dps(other)
				var gained: float = maxf(0.0, minf(spread_dps * 1.5 - current, spread_dps * 0.35))
				if gained > 0.0 or is_equal_approx(current, spread_dps * 1.5):
					var other_sources: Dictionary = _refresh_poison(other, current, gained, 3.5)
					if gained > 0.0:
						for source: Vector2i in sources:
							other_sources[source] = float(other_sources.get(source, 0.0)) + gained * float(sources[source]) / poison_dps
				other["anti_heal_timer"] = maxf(float(other["anti_heal_timer"]), 14.0)
				_apply_poison_damage(other, minf(float(other["max_hp"]) * 0.12, det_base), sources, poison_dps)
				if spread_arcs < 4 and particles.size() < _particle_cap():
					_spawn_beam(pos, other["pos"], Color(0.46, 0.96, 0.24, 0.85), 2.8, 4)
					_spawn_ring_fx(other["pos"], 18.0, Color(0.54, 0.96, 0.26, 0.72), 0.18)
					spread_arcs += 1
		if spread_arcs > 0:
			AudioManager.play_status_proc_sfx("contagion")
	combo_count += 1
	if combo_count == 15 and active_anomaly == "blood":
		_cached_blood_frenzy_valid = false
	combo_timer = 4.2
	var combo_bonus: float = 0.15 if combo_count >= 50 else (0.1 if combo_count >= 30 else (0.05 if combo_count >= 15 else 0.0))
	var totem_bonus: float = _get_gold_totem_bounty_at(pos)
	var lhp_idx: int = int(en.get("last_hit_pad", -1))
	var econ_kill_b: float = (0.15 if (lhp_idx >= 0 and lhp_idx < pads.size() and bool(pads[lhp_idx].get("econ_zone", false))) else 0.0) + _econ_zone_bonus
	var b_mult: float = 1.0 + combo_bonus + econ_kill_b + float(GameData.get_talent_level("econ_mastery")) * 0.010 + float(ascension_lv) * 0.025
	var ledger_b: float = _relic_val("goblin_ledger", 0.12, 0.05)
	if ledger_b > 0.0:
		b_mult *= (1.0 + ledger_b)
	if run_mutators.has("greed_rush"):
		b_mult += 0.18
	if active_anomaly == "soul" and soul_overdrive_timer > 0.0 and (bool(en["boss"]) or bool(en.get("elite", false))):
		soul_overdrive_timer = minf(24.0, soul_overdrive_timer + 1.5)
	if active_anomaly == "blood":
		b_mult += 0.35
	var b_cap: float = 2.20 if (endless_mode or not run_mutators.is_empty()) else 1.85
	var totem_cap_extra: float = minf(0.15, totem_bonus)
	b_mult = minf(b_cap + totem_cap_extra, b_mult + totem_bonus) + float(_gem_bonuses.get("bounty_pct", 0.0))
	var gain_g: int = 0 if int(en["gold"]) <= 0 else maxi(1, int(round(float(en["gold"]) * b_mult)))
	gold += gain_g
	if vault_mode:
		vault_gold_earned += gain_g
	if combo_count % 8 == 0:
		AudioManager.play_combo_sfx(combo_count)
	if bool(en.get("xp_boss", false)):
		var cw_xp: int = GameData.CAMPAIGN_WAVES
		var end_w_xp: int = maxi(0, wave - cw_xp)
		var max_lv: int = 28 if endless_mode else 18
		var campaign_depth: int = clampi(wave, 1, cw_xp)
		_spawn_ring_fx(pos, 58.0, Color(0.36, 0.92, 1.0, 0.80), 0.28)
		_spawn_beam(pos, hero["pos"], Color(0.42, 0.94, 1.0, 0.92))
		if int(hero["lv"]) < max_lv:
			var xp_gain: float = (75.0 + float(campaign_depth) * 9.0 + float(end_w_xp) * 12.0) * (1.0 + float(chapter_tier) * 0.18)
			_gain_hero_xp(xp_gain)
			_spawn_float_text(pos + Vector2(0.0, -14.0), "+%d XP!" % roundi(xp_gain), Color(0.45, 0.96, 1.0))
		else:
			var econ_xp: float = float(GameData.CHAPTERS[chapter_tier]["econ_mul"])
			var ov_gold: int = roundi((35.0 + minf(35.0, float(maxi(0, wave - 20)) * 0.7)) * econ_xp)
			gold += ov_gold
			var cur_ov: int = int(relics_owned.get("xp_overdrive", 0))
			if cur_ov < XP_OVERDRIVE_MAX_STACKS:
				relics_owned["xp_overdrive"] = cur_ov + 1
				_spawn_float_text(pos + Vector2(0.0, -14.0), I18n.tf("xp_boss_max_bonus", [ov_gold, XP_OVERDRIVE_DMG_PER_STACK * 100.0]), Color(0.45, 0.96, 1.0))
			else:
				_spawn_float_text(pos + Vector2(0.0, -14.0), "+%dG!" % ov_gold, Color(0.45, 0.96, 1.0))
		var xp_s: int = (2 if active_anomaly == "soul" else 1) + (1 if relics_owned.has("arcane_tome") else 0)
		run_souls += xp_s
		run_souls_earned += xp_s
		AudioManager.play_relic_pick_sfx(true)
	else:
		var is_no_gold: bool = bool(en.get("no_gold", false))
		var is_bounty: bool = bool(en["bounty_boss"])
		if not is_no_gold and not is_bounty:
			var mainline_xp: bool = not endless_mode and not vault_mode
			var xp_w_mul: float = 1.0 + float(maxi(0, wave - 10)) * (0.045 if mainline_xp else 0.055)
			var kill_xp: float = 62.0 if mainline_xp else 35.0
			if not bool(en["boss"]):
				kill_xp = (9.0 if mainline_xp else 6.0) if bool(en.get("elite", false)) else (4.2 if mainline_xp else 2.5)
			_gain_hero_xp(kill_xp * xp_w_mul)
		_spawn_ring_fx(pos, 48.0 if bool(en["boss"]) else 24.0, Color(1.0, 0.82, 0.28, 0.65), 0.2)
		if bool(en["boss"]):
			var s_gain: int = 1 if is_bounty else ((4 if active_anomaly == "soul" else 2) + (1 if relics_owned.has("arcane_tome") else 0) + (1 if bool(en.get("dual_affix", false)) else 0))
			run_souls += s_gain
			run_souls_earned += s_gain
			var b_soul_col: Color = SOUL_INK.get(en["id"], Color(1.0, 0.84, 0.30))
			_death_shake_left = maxf(_death_shake_left, 0.14)
			_spawn_celebration_fx(pos, b_soul_col, 96.0, 10, 0.38)
			_spawn_ring_fx(pos, 128.0, b_soul_col, 0.42, 4)
			if particles.size() < _low_prio_particle_cap():
				particles.append({"kind": "beam", "a": pos + Vector2(0.0, 10.0), "b": pos + Vector2(0.0, -148.0), "col": b_soul_col, "w": 10.5, "t": 0.46, "max_t": 0.46})
			var h_dst_b: Vector2 = (hero["pos"] as Vector2) + Vector2(0.0, -10.0)
			for obi in range(mini(3, s_gain)):
				if particles.size() >= _low_prio_particle_cap():
					break
				var lat_x: float = (-30.0 if obi == 0 else (30.0 if obi == 1 else 0.0))
				var arc_y: float = -46.0 - float(obi) * 9.0
				var orb_t: float = 0.40 + float(obi) * 0.06
				particles.append({"kind": "orb", "a": pos, "b": h_dst_b, "ctrl": pos.lerp(h_dst_b, 0.5) + Vector2(lat_x, arc_y), "col": Color(0.46, 0.98, 0.82, 0.96), "r": 4.2, "t": orb_t, "max_t": orb_t})
			var cw_g: int = GameData.CAMPAIGN_WAVES
			var end_w_g: int = maxi(0, wave - cw_g)
			var boss_gold: float = 45.0 + float(maxi(0, wave - 5)) * 5.5 + float(end_w_g) * 24.0
			if is_bounty:
				boss_gold = 38.0 + float(mini(wave, cw_g)) * 3.0 + minf(150.0, float(end_w_g) * 6.0)
			var boss_g_val: int = roundi(boss_gold * float(GameData.CHAPTERS[chapter_tier]["econ_mul"]))
			loot_drops.append({"pos": pos + Vector2(-18.0, 0.0), "kind": "gold", "val": boss_g_val, "ttl": 8.0, "boss_drop": true})
			var guaranteed_main_hammer: bool = not endless_mode and (wave == 5 or wave == 10)
			var drop_boss_h: bool = not bounty_hammer_claimed if is_bounty else (guaranteed_main_hammer or bool(en.get("dual_affix", false)) or battle_rng.randf() < 0.55)
			if drop_boss_h:
				loot_drops.append({"pos": pos + Vector2(18.0, 0.0), "kind": "hammer", "val": 1, "ttl": 9.0})
			if is_bounty:
				bounty_hammer_claimed = true
				var dep_ret: int = int(round(float(en.get("deposit", 0)) * BOUNTY_DEPOSIT_RETURN))
				if dep_ret > 0:
					gold += dep_ret
					_spawn_float_text(pos + Vector2(0.0, -34.0), "+%dG!" % dep_ret, Color(1.0, 0.90, 0.32))
			AudioManager.play_boss_defeat_sfx(bool(en.get("dual_affix", false)) or wave >= GameData.CAMPAIGN_WAVES)
			var other_wave_boss: bool = false
			for ob in enemies:
				if int(ob["uid"]) != int(en["uid"]) and float(ob.get("hp", 0.0)) > 0.0 and bool(ob.get("boss", false)) and not bool(ob.get("bounty_boss", false)) and not bool(ob.get("xp_boss", false)):
					other_wave_boss = true
					break
			if not other_wave_boss:
				for sq_b in spawn_queue:
					if bool(sq_b.get("boss", false)):
						other_wave_boss = true
						break
			if not other_wave_boss:
				AudioManager.play_bgm("battle")
		elif not is_no_gold:
			if battle_rng.randf() < (0.12 if active_anomaly == "soul" else 0.06):
				run_souls += 1
				run_souls_earned += 1
				if particles.size() < _low_prio_particle_cap():
					var h_dst_s: Vector2 = (hero["pos"] as Vector2) + Vector2(0.0, -10.0)
					particles.append({"kind": "orb", "a": pos, "b": h_dst_s, "ctrl": pos.lerp(h_dst_s, 0.5) + Vector2(0.0, -40.0), "col": Color(0.46, 0.98, 0.82, 0.94), "r": 3.2, "t": 0.40, "max_t": 0.40})
			if bool(en.get("elite", false)):
				AudioManager.play_elite_kill_sfx()
				if particles.size() < _low_prio_particle_cap():
					var h_dst_e: Vector2 = (hero["pos"] as Vector2) + Vector2(0.0, -10.0)
					particles.append({"kind": "orb", "a": pos, "b": h_dst_e, "ctrl": pos.lerp(h_dst_e, 0.5) + Vector2(0.0, -34.0), "col": Color(1.0, 0.86, 0.30, 0.92), "r": 3.0, "t": 0.36, "max_t": 0.36})
			if battle_rng.randf() < 0.07:
				var k: String = "rune" if battle_rng.randf() < 0.35 else "gold"
				var norm_g_val: int = int(round((16.0 + float(maxi(0, wave - 1)) * 2.0 + float(maxi(0, wave - GameData.CAMPAIGN_WAVES)) * 12.0) * float(GameData.CHAPTERS[chapter_tier].get("econ_mul", 1.0))))
				loot_drops.append({"pos": pos, "kind": k, "val": norm_g_val, "ttl": 7.5})
		var kill_meta: Dictionary = GameData.ENEMIES.get(str(en.get("id", "")), {})
		if bool(kill_meta.get("split_on_death", false)) and not bool(en.get("is_split", false)) and not vault_mode:
			var split_room: int = maxi(0, get_monster_cap() - 2 - enemies.size())
			var split_n: int = mini(2, split_room)
			var lp_sp: int = int(en.get("loop", 0))
			var d_sp: float = float(en.get("dist", 0.0))
			for spi in range(split_n):
				_spawn_enemy({"id": "ghoul", "boss": false, "loop": lp_sp, "hp_comp": 0.35, "no_gold": true, "is_split": true})
				var sp_ch: Dictionary = enemies[enemies.size() - 1]
				sp_ch["dist"] = maxf(0.0, d_sp - float(spi + 1) * 18.0)
				sp_ch["pos"] = _sample_loop_pos(lp_sp, float(sp_ch["dist"]))
				_spawn_ring_fx(sp_ch["pos"], 22.0, Color(0.54, 0.94, 0.32, 0.72), 0.20, 3)
	_mark_hud_dirty()

func get_hero_xp_progress() -> Dictionary:
	var max_lv: int = 28 if endless_mode else 18
	var lv: int = int(hero.get("lv", 1))
	var need: float = 85.0 + float(mini(18, lv)) * 44.0 + float(maxi(0, lv - 18)) * 32.0
	var cur_xp: float = float(hero.get("xp", 0.0))
	var ratio: float = 1.0 if lv >= max_lv else clampf(cur_xp / maxf(1.0, need), 0.0, 1.0)
	return {"lv": lv, "max_lv": max_lv, "xp": int(round(cur_xp)), "need": int(round(need)), "ratio": ratio}

func _gain_hero_xp(amount: float) -> void:
	var max_lv: int = 28 if endless_mode else 18
	var lv: int = int(hero["lv"])
	var need: float = 85.0 + float(mini(18, lv)) * 44.0 + float(maxi(0, lv - 18)) * 32.0
	if lv >= max_lv:
		if not endless_mode and lv == 18:
			hero["xp"] = minf(need - 1.0, float(hero["xp"]) + amount)
		return
	hero["xp"] = float(hero["xp"]) + amount
	while float(hero["xp"]) >= need and int(hero["lv"]) < max_lv:
		hero["xp"] = float(hero["xp"]) - need
		hero["lv"] = int(hero["lv"]) + 1
		var new_lv: int = int(hero["lv"])
		need = 85.0 + float(mini(18, new_lv)) * 44.0 + float(maxi(0, new_lv - 18)) * 32.0
		var hid_lv: String = str(hero.get("id", "blademaster"))
		var h_col: Color = Color(1.0, 0.46, 0.20) if hid_lv == "blademaster" else (Color(0.38, 0.88, 1.0) if hid_lv == "archmage" else Color(0.68, 0.44, 1.0))
		var is_milestone: bool = (new_lv == 5 or new_lv % 5 == 0)
		var hp_v: Vector2 = hero["pos"]
		_spawn_celebration_fx(hp_v, h_col, 86.0 if is_milestone else 64.0, 9 if is_milestone else 5, 0.46 if is_milestone else 0.36)
		if particles.size() < _particle_cap():
			var pil_col: Color = h_col.lerp(Color(1.0, 0.92, 0.46), 0.55)
			particles.append({"kind": "beam", "a": hp_v + Vector2(0.0, 14.0), "b": hp_v + Vector2(0.0, -96.0 if is_milestone else -64.0), "col": Color(pil_col.r, pil_col.g, pil_col.b, 0.94), "w": 7.6 if is_milestone else 4.8, "t": 0.44 if is_milestone else 0.34, "max_t": 0.44 if is_milestone else 0.34, "style": 2})
		if is_milestone:
			_spawn_ring_fx(hp_v + Vector2(0.0, 12.0), 84.0, h_col.lightened(0.18), 0.42, 10)
		_spawn_float_text(hp_v, "Lv.%d!" % new_lv, Color(1.0, 0.88, 0.3))
		AudioManager.play_hero_level_up_sfx(new_lv, is_milestone)
	if int(hero["lv"]) >= max_lv:
		hero["xp"] = 0.0 if endless_mode else minf(need - 1.0, float(hero["xp"]))

func _update_loot_and_fx(dt: float) -> void:
	var i: int = loot_drops.size() - 1
	while i >= 0:
		var d: Dictionary = loot_drops[i]
		d["ttl"] = float(d["ttl"]) - dt
		var lpos: Vector2 = d["pos"]
		var hpos: Vector2 = hero["pos"]
		var ldist: float = lpos.distance_to(hpos)
		var magnet_r: float = 155.0 + float(chapter_tier) * 95.0
		var is_vac: bool = bool(d.get("vacuumed", false))
		if ldist <= 68.0 and not is_vac:
			_collect_loot(d, 1.0)
			var last_ld0: int = loot_drops.size() - 1
			if i != last_ld0:
				loot_drops[i] = loot_drops[last_ld0]
			loot_drops.pop_back()
		elif ldist <= magnet_r and not is_vac:
			d["pos"] = lpos.move_toward(hpos, (320.0 + float(chapter_tier) * 140.0) * dt)
			if (d["pos"] as Vector2).distance_to(hpos) <= 68.0:
				_collect_loot(d, 1.0)
				var last_ld1: int = loot_drops.size() - 1
				if i != last_ld1:
					loot_drops[i] = loot_drops[last_ld1]
				loot_drops.pop_back()
		else:
			var lkind_v: String = str(d.get("kind", ""))
			var is_bd_v: bool = bool(d.get("boss_drop", false))
			var vac_ttl: float = 5.5 if lkind_v == "hammer" else (4.0 if is_bd_v else (3.0 if lkind_v == "rune" else 1.8))
			if is_vac or float(d["ttl"]) <= vac_ttl:
				d["vacuumed"] = true
				d["pos"] = lpos.lerp(hpos, clampf(dt * 6.5, 0.0, 1.0))
				if float(d["ttl"]) <= 0.0 or (d["pos"] as Vector2).distance_to(hpos) <= 42.0:
					var vac_ratio: float = 1.0 if (lkind_v == "hammer" or is_bd_v) else (0.88 if chapter_tier > 0 else 0.85)
					_collect_loot(d, vac_ratio)
					var last_ld2: int = loot_drops.size() - 1
					if i != last_ld2:
						loot_drops[i] = loot_drops[last_ld2]
					loot_drops.pop_back()
		i -= 1
	var pi: int = particles.size() - 1
	while pi >= 0:
		var pt_u: Dictionary = particles[pi]
		pt_u["t"] = float(pt_u["t"]) - dt
		if str(pt_u.get("kind", "")) == "sparkle":
			pt_u["pos"] = (pt_u["pos"] as Vector2) + (pt_u["vel"] as Vector2) * dt
		if float(pt_u["t"]) <= 0.0:
			var last_pt: int = particles.size() - 1
			if pi != last_pt:
				particles[pi] = particles[last_pt]
			particles.pop_back()
		pi -= 1
	var ti: int = telegraphs.size() - 1
	while ti >= 0:
		telegraphs[ti]["t"] = float(telegraphs[ti]["t"]) - dt
		if float(telegraphs[ti]["t"]) <= 0.0:
			var last_tg: int = telegraphs.size() - 1
			if ti != last_tg:
				telegraphs[ti] = telegraphs[last_tg]
			telegraphs.pop_back()
		ti -= 1
	var fi: int = floating_texts.size() - 1
	while fi >= 0:
		var ft: Dictionary = floating_texts[fi]
		var max_t: float = maxf(0.1, float(ft.get("max_t", 1.1)))
		var rem_t: float = float(ft["t"]) - dt
		ft["t"] = rem_t
		var p_frac: float = clampf(1.0 - rem_t / max_t, 0.0, 1.0)
		var rise_spd: float = (44.0 if int(ft.get("tier", 1)) >= 2 else 34.0) * (1.0 - p_frac * 0.55)
		ft["pos"] = (ft["pos"] as Vector2) + Vector2(0.0, -rise_spd * dt)
		if rem_t <= 0.0:
			var last_ft: int = floating_texts.size() - 1
			if fi != last_ft:
				floating_texts[fi] = floating_texts[last_ft]
			floating_texts.pop_back()
		fi -= 1

func _collect_loot(d: Dictionary, gold_ratio: float) -> void:
	var k: String = str(d["kind"])
	if k == "gold":
		var g: int = maxi(5, int(round(float(d["val"]) * gold_ratio)))
		gold += g
		if vault_mode:
			vault_gold_earned += g
		_spawn_float_text(d["pos"], "+%dG" % g, Color(1.0, 0.86, 0.25))
		AudioManager.play_loot_pickup_sfx("gold")
	elif k == "hammer":
		hammers += 1
		_spawn_float_text(d["pos"], "+1⚒", Color(1.0, 0.65, 0.25))
		AudioManager.play_loot_pickup_sfx("hammer")
	else:
		var od_overflow: bool = (soul_overdrive_timer + 5.0 > 24.0)
		soul_overdrive_timer = minf(24.0, soul_overdrive_timer + 5.0)
		if od_overflow:
			for sk_k in skill_cds.keys():
				skill_cds[sk_k] = maxf(0.0, float(skill_cds[sk_k]) - 2.0)
			hero["ult_cd"] = maxf(0.0, float(hero.get("ult_cd", 0.0)) - 2.0)
			if wave >= 25:
				run_souls += 1
				run_souls_earned += 1
			_spawn_float_text(d["pos"], I18n.t("float_overdrive_ext_cd"), Color(0.55, 0.92, 1.0))
			AudioManager.play_rune_overflow_sfx()
		else:
			_spawn_float_text(d["pos"], I18n.t("float_overdrive_ext"), Color(0.55, 0.92, 1.0))
			AudioManager.play_loot_pickup_sfx("rune")
	var lcol: Color = Color(1.0, 0.86, 0.25, 0.78) if k == "gold" else (Color(1.0, 0.65, 0.25, 0.80) if k == "hammer" else Color(0.55, 0.92, 1.0, 0.82))
	_spawn_ring_fx(d["pos"], 24.0, lcol, 0.20)
	_mark_hud_dirty()

func _sweep_loot_drops(gold_ratio: float = 1.0) -> void:
	while not loot_drops.is_empty():
		var d: Dictionary = loot_drops.pop_back()
		_collect_loot(d, gold_ratio)

func _check_wave_or_overflow(dt: float) -> void:
	if in_wave and spawn_queue.is_empty() and not enemies.is_empty() and not vault_mode:
		wave_overtime -= dt
		if wave_overtime <= 0.0:
			var active_b: Dictionary = _get_overtime_boss()
			if can_call_next_wave() and active_b.is_empty():
				launch_next_wave(true)
			else:
				_boss_overtime_ticks += 1
				wave_overtime = 10.0
				for en_w in enemies:
					if float(en_w.get("hp", 0.0)) <= 0.0:
						continue
					en_w["armor_shred"] = maxf(float(en_w.get("armor_shred", 0.0)), 6.0)
					en_w["anti_heal_timer"] = maxf(float(en_w.get("anti_heal_timer", 0.0)), 10.0)
					_chip_enemy_shield(en_w, false, 0.35)
				var ot_loops: int = maxi(1, 2 if chapter_tier == 2 else loops.size())
				if not active_b.is_empty():
					var b_base_s: float = maxf(40.0, float(active_b.get("base_spd", active_b.get("spd", 75.0))))
					active_b["spd"] = minf(b_base_s * 3.0, float(active_b["spd"]) * 1.15)
					var ab_pos: Vector2 = active_b["pos"]
					_death_shake_left = maxf(_death_shake_left, 0.09)
					_spawn_ring_fx(ab_pos, 118.0, Color(1.0, 0.26, 0.16, 0.88), 0.42, 6)
					_spawn_ring_fx(ab_pos, 74.0, Color(1.0, 0.62, 0.22, 0.84), 0.30, 4)
					_spawn_float_text(ab_pos + Vector2(0.0, -34.0), "⚡+%d%%" % mini(120, _boss_overtime_ticks * 15), Color(1.0, 0.42, 0.24))
					AudioManager.play_boss_overtime_sfx(_boss_overtime_ticks)
				if not active_b.is_empty() and not bool(active_b.get("bounty_boss", false)):
					var ot_b_cnt: int = 2
					for r_b in range(ot_b_cnt):
						var ot_eid: String = ("grunt" if r_b % 2 == 0 else "troll") if wave <= 15 else (("knight" if r_b % 2 == 0 else "troll") if wave <= 25 else ("abomination" if r_b % 2 == 0 else "knight"))
						_spawn_enemy({"id": ot_eid, "boss": false, "loop": r_b % ot_loops, "elite": true, "no_gold": true})
				if _boss_overtime_ticks >= 8 and holy_grace_ready:
					_trigger_holy_redemption()
					_boss_overtime_ticks = maxi(0, _boss_overtime_ticks - 2)
				elif _boss_overtime_ticks >= 10:
					_finish_battle("endless_over" if endless_mode else "defeat")
					return
	if not vault_mode and enemies.size() >= get_monster_cap():
		if holy_grace_ready:
			_trigger_holy_redemption()
		else:
			_finish_battle("endless_over" if endless_mode else "defeat")
			return
	if in_wave and spawn_queue.is_empty() and enemies.is_empty() and not vault_mode:
		in_wave = false
		_on_wave_cleared()
	elif not in_wave and auto_wave and not vault_mode and not battle_paused_by_modal:
		auto_wave_delay -= dt
		if auto_wave_delay <= 0.0:
			auto_wave_delay = 0.85
			launch_next_wave()

func _trigger_holy_redemption() -> void:
	holy_grace_ready = false
	gold += 180 + chapter_tier * 60 + maxi(0, wave - 20) * 28
	var normals: Array[int] = []
	for i in range(enemies.size()):
		if not bool(enemies[i]["boss"]):
			normals.append(i)
	_battle_shuffle(normals)
	var purge_n: int = normals.size() / 2
	var kill_set: Dictionary = {}
	for k in range(purge_n):
		kill_set[normals[k]] = true
	var rem: Array[Dictionary] = []
	for i in range(enemies.size()):
		if kill_set.has(i):
			_leave_corpse(enemies[i]) # Redemption removes without kill credit.
			continue
		enemies[i]["freeze_timer"] = 5.0
		if bool(enemies[i]["boss"]):
			enemies[i]["cast_cd"] = maxf(float(enemies[i].get("cast_cd", 0.0)), 5.0)
			_chip_enemy_shield(enemies[i], false, 0.50)
			enemies[i]["anti_heal_timer"] = maxf(float(enemies[i].get("anti_heal_timer", 0.0)), 8.0)
		rem.append(enemies[i])
	enemies = rem
	_rebuild_enemy_uid_index()
	for pi_h in range(pads.size()):
		if int(pads[pi_h]["ice_seal_hp"]) > 0:
			pads[pi_h]["ice_seal_hp"] = 0
			pads[pi_h]["ice_seal_timer"] = 0.0
			pads[pi_h]["cd"] = 0.0
			_spawn_ring_fx(pads[pi_h]["pos"], 46.0, Color(1.0, 0.88, 0.34, 0.85), 0.30)
	_invalidate_aura_cache()
	_invalidate_pad_draw_caches()
	wave_overtime = maxf(wave_overtime, 10.0)
	var h_c: Vector2 = hero["pos"]
	_spawn_ring_fx(h_c, 190.0, Color(1.0, 0.92, 0.44, 0.92), 0.58, 10)
	_spawn_celebration_fx(h_c, Color(1.0, 0.90, 0.36, 0.92), 165.0, 10, 0.55)
	for sp_i in range(3):
		var sp_pt: Vector2 = h_c + Vector2((float(sp_i) - 1.0) * 62.0, 0.0)
		_spawn_beam(sp_pt + Vector2(0.0, -190.0), sp_pt, Color(1.0, 0.94, 0.54, 0.92), 5.0, 2)
	_death_shake_left = maxf(_death_shake_left, 0.14)
	AudioManager.play_holy_redemption_sfx()
	toast_requested.emit(I18n.t("holy_triggered"), Color(1.0, 0.88, 0.34))
	_mark_hud_dirty()

func _on_wave_cleared() -> void:
	_deployment = {}
	last_cleared_wave = maxi(last_cleared_wave, wave)
	_tick_optional_boss_cd(8.0)
	for p_clr in pads:
		if int(p_clr["ice_seal_hp"]) > 0:
			p_clr["ice_seal_hp"] = 0
			p_clr["ice_seal_timer"] = 0.0
	_invalidate_aura_cache()
	_invalidate_pad_draw_caches()
	var cw: int = GameData.CAMPAIGN_WAVES
	var int_info: Dictionary = get_interest_preview_info(wave, gold)
	var interest: int = int(int_info["est_gold"])
	var clear_bonus: int = _clear_bonus()
	gold += interest + clear_bonus
	_sweep_loot_drops(1.0)
	_spawn_float_text(hero["pos"], "+%dG (+%d)" % [interest + clear_bonus, interest], Color(1.0, 0.88, 0.3))
	_spawn_ring_fx(hero["pos"], 74.0, Color(1.0, 0.88, 0.36, 0.78), 0.34)
	if _biome != null:
		_biome.pulse_wave_warmth(1.0 if wave % 5 == 0 else 0.68)
	if wave != cw or endless_mode:
		AudioManager.play_wave_clear_sfx(wave % 5 == 0)
		toast_requested.emit(I18n.tf("wave_clear_gold_fmt", [wave, interest + clear_bonus, interest]), Color(1.0, 0.90, 0.42))
	GameData.record_wave_progress(chapter_tier, wave, ascension_lv, wave == cw and not endless_mode)
	if wave == cw and not endless_mode:
		_finish_battle("victory")
		return
	if wave % 5 == 0:
		if endless_mode:
			var iron_m: bool = run_mutators.has("ironclad")
			var end_dust_mut: float = 1.0 + (0.25 if run_mutators.has("greed_rush") else 0.0) + (0.25 if iron_m else 0.0) + (0.35 if run_mutators.has("frenzy_loop") else 0.0)
			var ch_end_mul: float = 1.0 + float(chapter_tier) * 0.25
			var dust_m: int = int(round(80.0 * ch_end_mul * (1.0 + float(ascension_lv) * 0.12) * end_dust_mut))
			if wave % 10 == 0:
				GameData.gold_keys += 2 if iron_m else 1
			else:
				GameData.silver_keys += 1
			GameData.stardust += dust_m
			var end_s: int = (3 if run_mutators.has("frenzy_loop") else 2) + (1 if chapter_tier >= 2 else 0)
			run_souls += end_s
			run_souls_earned += end_s
			if run_mutators.has("greed_rush") and wave % 10 == 0:
				hammers += 1
			GameData.save_data()
			_prompt_relic_selection(true)
		elif wave >= 10:
			_prompt_relic_selection(false)
		else:
			var w5_bonus_g: int = int(round(40.0 * float(GameData.CHAPTERS[chapter_tier].get("econ_mul", 1.0))))
			gold += w5_bonus_g
			run_souls += 1
			run_souls_earned += 1
			_spawn_float_text(hero["pos"] + Vector2(0.0, -24.0), "+%dG +1✦" % w5_bonus_g, Color(1.0, 0.90, 0.42))
	if endless_mode:
		_update_abyss_anomaly(wave + 1)
	GameData.save_battle_checkpoint(serialize_battle())
	_mark_hud_dirty()

func _prompt_relic_selection(include_abyss: bool, from_bounty: bool = false) -> void:
	var pool: Array[Dictionary] = []
	var owned_cnt: int = _normal_relic_count()
	if owned_cnt < MAX_NORMAL_RELICS:
		for r in GameData.RELICS:
			var r_id: String = str(r["id"])
			if r_id == "mythic_crown" and wave < 15 and _mythic_counts.is_empty():
				continue
			if r_id == "goblin_ledger" and wave >= 25:
				continue
			if int(relics_owned.get(r_id, 0)) <= 0:
				pool.append(r)
	else:
		# Cap reached: allow upgrading already-owned normal relics up to Lv.2.
		for r in GameData.RELICS:
			var r_id2: String = str(r["id"])
			var cur_lv: int = int(relics_owned.get(r_id2, 0))
			if cur_lv > 0 and cur_lv < MAX_NORMAL_RELIC_LV:
				pool.append(r)
	_battle_shuffle(pool)
	var opts: Array = []
	if include_abyss:
		var ab: Dictionary = GameData.ABYSS_BLESSINGS[battle_rng.randi() % GameData.ABYSS_BLESSINGS.size()]
		opts.append(ab)
	for r in pool:
		if opts.size() >= 3:
			break
		opts.append(r)
	if opts.size() < 3 and include_abyss:
		var ab_pool: Array[Dictionary] = GameData.ABYSS_BLESSINGS.duplicate()
		_battle_shuffle(ab_pool)
		for ab_r in ab_pool:
			if opts.size() >= 3:
				break
			var dup_ab := false
			for existing in opts:
				if str(existing["id"]) == str(ab_r["id"]):
					dup_ab = true
					break
			if not dup_ab:
				opts.append(ab_r)
	if opts.is_empty():
		var end_w_fb: int = maxi(0, wave - GameData.CAMPAIGN_WAVES)
		var fb_ch_mul: float = 1.0 + float(chapter_tier) * 0.25
		var fb_g: int = int(round(float((280 + end_w_fb * 55) if endless_mode else (180 + wave * 6)) * fb_ch_mul))
		var fb_s: int = 3 if endless_mode else 2
		gold += fb_g
		run_souls += fb_s
		run_souls_earned += fb_s
		var grant_fb_h: bool = not from_bounty
		if grant_fb_h:
			hammers += 1
		_spawn_float_text(hero["pos"] + Vector2(0.0, -24.0), "+%dG +%d✦%s" % [fb_g, fb_s, " +1⚒" if grant_fb_h else ""], Color(1.0, 0.88, 0.34))
		_mark_hud_dirty()
		return
	pending_relic_queue.append(opts)
	if not _relic_modal_open:
		_pop_next_relic_modal()

func _pop_next_relic_modal() -> void:
	if pending_relic_queue.is_empty():
		_relic_modal_open = false
		battle_paused_by_modal = false
		return
	cancel_skill_aim()
	_relic_modal_open = true
	battle_paused_by_modal = true
	_pending_relics = pending_relic_queue.pop_front()
	relic_choice_requested.emit(_pending_relics)
	if not _relic_modal_open:

		battle_paused_by_modal = false

func apply_relic_choice(relic_id: String) -> void:
	var picked_opt: Dictionary = {}
	for opt_r in _pending_relics:
		if str(opt_r.get("id", "")) == relic_id:
			picked_opt = opt_r
			break
	if picked_opt.is_empty():
		return
	_pending_relics = []
	relics_owned[relic_id] = int(relics_owned.get(relic_id, 0)) + 1
	if relic_id == "abyss_starforge":
		var cw_sf: int = GameData.CAMPAIGN_WAVES
		var sf_stacks: int = int(relics_owned.get("abyss_starforge", 1))
		hammers += (4 if wave >= cw_sf + 25 else (3 if wave >= cw_sf + 15 else 2)) + (1 if sf_stacks > 6 else 0)
		gold += int(round(float(520 + maxi(0, wave - cw_sf) * 65 + maxi(0, wave - (cw_sf + 15)) * 90 + maxi(0, wave - (cw_sf + 30)) * 120) * (1.0 + float(chapter_tier) * 0.22)))
	var is_abyss_r: bool = relic_id.begins_with("abyss_")
	var r_col: Color = Color(0.84, 0.48, 1.0) if is_abyss_r else Color(1.0, 0.88, 0.34)
	_spawn_celebration_fx(hero["pos"], r_col, 62.0, 6, 0.36)
	_spawn_beam((hero["pos"] as Vector2) + Vector2(0.0, 12.0), (hero["pos"] as Vector2) + Vector2(0.0, -112.0), Color(r_col, 0.92), 5.0, 2)
	_spawn_float_text((hero["pos"] as Vector2) + Vector2(0.0, -48.0), "✦ " + I18n.pick(picked_opt, "name"), r_col.lightened(0.20), 2)
	AudioManager.play_relic_pick_sfx(is_abyss_r)
	if not pending_relic_queue.is_empty():
		_pop_next_relic_modal()
	else:
		_relic_modal_open = false
		battle_paused_by_modal = false
	if not in_wave and not vault_mode:
		GameData.save_battle_checkpoint(serialize_battle())
	_invalidate_pad_draw_caches()
	_mark_hud_dirty()

func continue_endless() -> void:
	endless_mode = true
	_reset_optional_boss_charges()
	holy_grace_ready = true
	battle_paused_by_modal = false
	_update_abyss_anomaly(wave + 1)
	if wave == GameData.CAMPAIGN_WAVES and not _w40_relic_offered:
		_w40_relic_offered = true
		_prompt_relic_selection(true)
	GameData.save_battle_checkpoint(serialize_battle())
	AudioManager.play_bgm("battle")
	_mark_hud_dirty()

func settle_vault_now() -> void:
	if not vault_mode:
		return
	_sweep_loot_drops(1.0)
	_finish_battle("vault_done")

func _finish_battle(kind: String) -> void:
	cancel_skill_aim()
	in_wave = false
	auto_wave = false
	battle_paused_by_modal = true
	var comb_rew: Dictionary = get_combined_reward_pct(ascension_lv, run_mutators)
	var soul_mut_pct: int = int(comb_rew["soul_mut_pct"])
	var dust_mut_pct: int = int(comb_rew["dust_mut_pct"])
	var soul_total_mul: float = float(comb_rew["soul_total_mul"])
	var dust_total_mul: float = float(comb_rew["dust_total_mul"])
	var key_bonus_mul: float = float(comb_rew["key_total_mul"])
	var ch_soul_mul: float = 1.0 if chapter_tier == 0 else (1.44 if chapter_tier == 1 else 2.00)
	var ch_meta_mul: float = 1.0 + float(chapter_tier) * 0.25
	var new_waves: int = maxi(0, last_cleared_wave - battle_start_wave)
	var souls_reward: int = 0
	var dust_reward: int = 0
	var silver_reward: int = 0
	var gold_key_reward: int = 0
	var bonus_gem_desc: String = ""
	var bonus_gem_rarity: int = 0
	if vault_mode:
		var v_cap_mul: float = 1.0 + float(chapter_tier) * 0.20
		var vg_norm: float = float(vault_gold_earned) / v_cap_mul
		souls_reward = clampi(int(round((12.0 + vg_norm / 240.0) * v_cap_mul)), 12, int(round(110.0 * v_cap_mul)))
		dust_reward = clampi(int(round((30.0 + vg_norm / 110.0) * v_cap_mul)), 30, int(round(240.0 * v_cap_mul)))
		silver_reward = 2 if vg_norm >= 7500.0 else 1
		gold_key_reward = 1 if vg_norm >= 6000.0 else 0
		var rolled_g: Dictionary = GemSystem.roll_gem(3 if vg_norm >= 26000.0 else (2 if vg_norm >= 5000.0 else 1))
		bonus_gem_rarity = int(rolled_g["rarity"])
		bonus_gem_desc = "[%s] %s" % [GemSystem.get_rarity_name(bonus_gem_rarity), GemSystem.format_gem_desc(rolled_g)]
	elif endless_mode or campaign_reward_claimed:
		if new_waves > 0:
			var new_souls_earned: float = maxf(0.0, float(run_souls_earned - _endless_souls_baseline))
			souls_reward = int(round((new_souls_earned * 0.85 + float(new_waves) * 3.2) * ch_soul_mul * soul_total_mul))
			dust_reward = int(round((float(new_waves) * 5.0) * ch_meta_mul * dust_total_mul))
			var end_base_silver: int = new_waves / 5
			var end_base_gold: int = new_waves / 10
			silver_reward = int(ceili(float(end_base_silver) * key_bonus_mul)) if end_base_silver > 0 else 0
			gold_key_reward = int(ceili(float(end_base_gold) * key_bonus_mul)) if end_base_gold > 0 else 0
			battle_start_wave = last_cleared_wave
			_endless_souls_baseline = run_souls_earned
	else:
		var eff_souls: float = float(maxi(run_souls, run_souls_earned)) * 0.80 + float(run_souls) * 0.20
		var clear_soul_bonus: float = 75.0 if (wave >= GameData.CAMPAIGN_WAVES and kind == "victory") else 0.0
		souls_reward = int(round((eff_souls + float(wave) * 1.8 + clear_soul_bonus) * ch_soul_mul * soul_total_mul))
		dust_reward = int(round((24.0 + float(wave) * 3.0) * ch_meta_mul * dust_total_mul))
		var base_silver: int = ((3 if ascension_lv >= 8 else (2 if ascension_lv >= 3 else 1)) + (1 if chapter_tier >= 1 else 0)) if wave >= 20 else 0
		var base_gold_k: int = ((3 if ascension_lv >= 8 else (2 if ascension_lv >= 3 else 1)) + (1 if chapter_tier >= 2 else 0)) if (wave >= GameData.CAMPAIGN_WAVES and kind == "victory") else 0
		silver_reward = int(ceili(float(base_silver) * key_bonus_mul))
		gold_key_reward = int(ceili(float(base_gold_k) * key_bonus_mul))
		if kind == "victory":
			campaign_reward_claimed = true
			battle_start_wave = GameData.CAMPAIGN_WAVES
			last_cleared_wave = maxi(last_cleared_wave, GameData.CAMPAIGN_WAVES)
			_endless_souls_baseline = run_souls_earned
	GameData.souls += souls_reward
	GameData.stardust += dust_reward
	GameData.silver_keys += silver_reward
	GameData.gold_keys += gold_key_reward
	# Only _on_wave_cleared records a clear. Dying on final campaign wave must not unlock
	# the next chapter, and winning must consume the old retry point.
	if not vault_mode:
		GameData.clear_battle_checkpoint()
	GameData.save_data()
	AudioManager.play_battle_end_sfx(kind)
	if kind == "victory" or kind == "vault_done" or kind == "endless_over":
		_spawn_celebration_fx(hero["pos"], Color(1.0, 0.88, 0.36), 88.0, 12, 0.45)
	var dmg_entries: Array[Dictionary] = []
	var total_dmg: float = 0.0
	for p_d in pads:
		var pdmg: float = float(p_d.get("dealt_dmg", 0.0))
		if pdmg > 0.0 and str(p_d.get("tower_id", "")) != "":
			var pmid: String = str(p_d.get("mythic_id", ""))
			dmg_entries.append({"id": pmid if pmid != "" else str(p_d["tower_id"]), "is_mythic": pmid != "", "level": int(p_d.get("level", 1)), "star_lv": int(p_d.get("star_lv", 0)), "spent": int(p_d.get("spent", 0)), "dmg": pdmg, "kills": int(p_d.get("kills", 0))})
			total_dmg += pdmg
	var hdmg: float = float(damage_stats.get("hero", 0.0))
	if hdmg > 0.0:
		dmg_entries.append({"id": "hero", "hero_id": str(hero.get("id", "blademaster")), "is_mythic": false, "dmg": hdmg, "kills": 0})
		total_dmg += hdmg
	var sdmg: float = float(damage_stats.get("skills", 0.0))
	if sdmg > 0.0:
		dmg_entries.append({"id": "skills", "is_mythic": false, "dmg": sdmg, "kills": 0})
		total_dmg += sdmg
	dmg_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dmg"]) > float(b["dmg"]))
	var breakdown: Array[Dictionary] = []
	var other_dmg: float = _retired_dmg_total
	var other_kills: int = _retired_kills_total
	total_dmg += _retired_dmg_total
	for di in range(dmg_entries.size()):
		if di < 3:
			breakdown.append(dmg_entries[di])
		else:
			other_dmg += float(dmg_entries[di]["dmg"])
			other_kills += int(dmg_entries[di].get("kills", 0))
	if other_dmg > 0.0:
		breakdown.append({"id": "other", "is_mythic": false, "dmg": other_dmg, "kills": other_kills})
	var mythic_total: int = 0
	var top_star_lv: int = 0
	var top_star_id: String = ""
	var top_star_mythic: bool = false
	for p_mt in pads:
		var mt_id: String = str(p_mt.get("mythic_id", ""))
		if mt_id != "":
			mythic_total += 1
		var p_slv: int = int(p_mt.get("star_lv", 0))
		if p_slv > top_star_lv and str(p_mt.get("tower_id", "")) != "":
			top_star_lv = p_slv
			top_star_id = mt_id if mt_id != "" else str(p_mt["tower_id"])
			top_star_mythic = mt_id != ""
	var relic_total: int = 0
	for r_k in relics_owned.keys():
		if str(r_k) != "xp_overdrive":
			relic_total += int(relics_owned[r_k])
	var rank_wave: int = last_cleared_wave if endless_mode else wave
	var rank_info: Dictionary = get_vault_rank_info(vault_gold_earned, chapter_tier) if vault_mode else GameData.get_endless_rank_info(rank_wave)
	battle_ended.emit(kind, {
		"wave": wave,
		"new_waves": new_waves,
		"chapter": chapter_tier,
		"souls": souls_reward,
		"dust": dust_reward,
		"silver_keys": silver_reward,
		"gold_keys": gold_key_reward,
		"vault_gold": vault_gold_earned,
		"bonus_gem": bonus_gem_desc,
		"bonus_gem_rarity": bonus_gem_rarity,
		"grade": str(rank_info["grade"]),
		"title_key": str(rank_info["title_key"]),
		"total_dmg": total_dmg,
		"damage_breakdown": breakdown,
		"asc_lv": ascension_lv,
		"mutator_count": run_mutators.size(),
		"souls_mul_pct": soul_mut_pct,
		"dust_mul_pct": dust_mut_pct,
		"active_anomaly": active_anomaly,
		"mythic_count": mythic_total,
		"relic_count": relic_total,
		"bond_count": active_bonds.size(),
		"top_star_lv": top_star_lv,
		"top_star_id": top_star_id,
		"top_star_mythic": top_star_mythic
	})

func build_tower(pad_idx: int, tower_id: String) -> bool:
	if pad_idx < 0 or pad_idx >= pads.size():
		return false
	var p: Dictionary = pads[pad_idx]
	if str(p["tower_id"]) != "" or not GameData.TOWERS.has(tower_id):
		return false
	var cost: int = int(GameData.TOWERS[tower_id]["cost"])
	if gold < cost:
		return false
	gold -= cost
	_cast_left[pad_idx] = 0.0
	_shot_cycle[pad_idx] = 0.0
	_growth_left[pad_idx] = GROWTH_SECONDS * 0.60
	p["tower_serial"] = _next_tower_serial
	_next_tower_serial += 1
	p["tower_id"] = tower_id
	p["level"] = 1
	p["spent"] = cost
	p["built_wave"] = -1 if in_wave else wave
	p["cd"] = 0.1
	p["dealt_dmg"] = 0.0
	p["kills"] = 0
	p["prio"] = "first"
	pending_sell_pad = -1
	_invalidate_pad_badge(pad_idx)
	_recompute_bonds()
	_spawn_ring_fx(p["pos"], 52.0, Color(1.0, 0.88, 0.34, 0.8), 0.28, 1)
	AudioManager.play_tower_build_sfx(tower_id)
	sync_wave1_auto_state()
	_mark_hud_dirty()
	return true

func get_upgrade_cost(pad_idx: int) -> int:
	if pad_idx < 0 or pad_idx >= pads.size():
		return 999999
	var p: Dictionary = pads[pad_idx]
	var tid: String = str(p["tower_id"])
	if tid == "" or str(p["mythic_id"]) != "":
		return 999999
	var lv: int = int(p["level"])
	if lv >= 5:
		return 999999
	var arr: Array = GameData.TOWERS[tid]["up_cost"]
	return int(arr[lv - 1])

func upgrade_tower(pad_idx: int, use_hammer: bool = false, emit_branch_signal: bool = true) -> bool:
	if pad_idx < 0 or pad_idx >= pads.size():
		return false
	var p: Dictionary = pads[pad_idx]
	var tid: String = str(p["tower_id"])
	if tid == "" or str(p["mythic_id"]) != "" or int(p["level"]) >= 5:
		return false
	# A dismissed specialization must never be bypassed, even with a hammer.
	if int(p["level"]) == 4 and str(p["branch"]) == "":
		return false
	var cost: int = get_upgrade_cost(pad_idx)
	if use_hammer:
		if hammers <= 0:
			return false
		hammers -= 1
	else:
		if gold < cost:
			return false
		gold -= cost
		p["spent"] = int(p["spent"]) + cost
	p["level"] = int(p["level"]) + 1
	_growth_left[pad_idx] = GROWTH_SECONDS * 0.70
	pending_sell_pad = -1
	_invalidate_pad_badge(pad_idx)
	if int(p["level"]) in [3, 5]:
		_recompute_bonds()
	else:
		_invalidate_aura_cache()
		_invalidate_pad_draw_caches()
	if int(p["level"]) >= 5:
		_spawn_celebration_fx(p["pos"], Color(1.0, 0.88, 0.34, 0.92), 68.0, 7, 0.42)
		_spawn_ring_fx(p["pos"], 76.0, Color(1.0, 0.88, 0.34, 0.94), 0.42, 14)
		_spawn_beam((p["pos"] as Vector2) + Vector2(0.0, 12.0), (p["pos"] as Vector2) + Vector2(0.0, -56.0), Color(1.0, 0.92, 0.48, 0.90), 4.6, 2)
	else:
		_spawn_celebration_fx(p["pos"], Color(0.46, 0.92, 0.56, 0.84), 52.0, 4, 0.30)
		if int(p["level"]) == 4:
			_spawn_ring_fx(p["pos"], 64.0, Color(1.0, 0.86, 0.36, 0.90), 0.38, 14)
	AudioManager.play_tower_upgrade_sfx(int(p["level"]), use_hammer)
	if emit_branch_signal and int(p["level"]) == 4 and str(p["branch"]) == "":
		branch_choice_requested.emit(pad_idx, tid)
	sync_wave1_auto_state()
	_mark_hud_dirty()
	return true

func choose_branch(pad_idx: int, branch_id: String) -> void:
	if pad_idx < 0 or pad_idx >= pads.size():
		return
	pads[pad_idx]["branch"] = branch_id
	_growth_left[pad_idx] = GROWTH_SECONDS
	_invalidate_aura_cache()
	_invalidate_pad_draw_caches()
	# Use boss priority as a starting choice, not a hidden override of First.
	if branch_id == "thunder_orb" and pads[pad_idx].prio == "first":
		pads[pad_idx].prio = "boss"
	var br_col: Color = _get_branch_gem_color(str(pads[pad_idx]["tower_id"]), branch_id)
	_spawn_celebration_fx(pads[pad_idx]["pos"], br_col, 66.0, 6, 0.38)
	_spawn_ring_fx(pads[pad_idx]["pos"], 74.0, br_col.lightened(0.14), 0.44, 14)
	AudioManager.play_branch_choice_sfx(str(pads[pad_idx]["tower_id"]))
	_mark_hud_dirty()

func get_star_break_cap() -> int:
	if endless_mode:
		return MAX_STAR_LV
	if wave >= CAMPAIGN_STAR_UNLOCK_WAVE:
		return CAMPAIGN_MAX_STAR_LV
	return 0

func can_star_break(pad_idx: int) -> bool:
	var sb_cap: int = get_star_break_cap()
	if sb_cap <= 0 or pad_idx < 0 or pad_idx >= pads.size():
		return false
	var p: Dictionary = pads[pad_idx]
	if str(p["tower_id"]) == "":
		return false
	if str(p["mythic_id"]) == "" and int(p["level"]) < 5:
		return false
	return int(p["star_lv"]) < sb_cap

func star_break_hammer_cost(pad_idx: int, star_override: int = -1) -> int:
	if pad_idx < 0 or pad_idx >= pads.size():
		return 99
	var p_hc: Dictionary = pads[pad_idx]
	var s: int = star_override if star_override >= 0 else int(p_hc["star_lv"])
	if str(p_hc.get("mythic_id", "")) == "":
		return 1 if s < 8 else 2
	return 1 if s < 7 else (2 if s < 14 else 3)

func _std_star_break_cost(is_mythic: bool, s: int) -> int:
	var raw: float = (300.0 + float(s) * 140.0) * pow(1.055, float(mini(8, s))) * pow(1.032, float(maxi(0, s - 8)))
	if not is_mythic:
		raw *= 0.55
	return int(round(raw))

func _total_star_gold_value(is_mythic: bool, star_lv: int) -> int:
	var total: int = 0
	for st in range(maxi(0, star_lv)):
		total += _std_star_break_cost(is_mythic, st)
	return total

func star_break_cost(pad_idx: int, star_override: int = -1) -> int:
	if pad_idx < 0 or pad_idx >= pads.size():
		return 999999
	var p_sb: Dictionary = pads[pad_idx]
	var s: int = star_override if star_override >= 0 else int(p_sb["star_lv"])
	var raw: float = float(_std_star_break_cost(str(p_sb.get("mythic_id", "")) != "", s))
	var disc_stacks: int = int(relics_owned.get("abyss_starforge", 0))
	if disc_stacks > 0:
		raw *= maxf(0.70, 1.0 - float(disc_stacks) * 0.06)
	return int(round(raw))

func star_break_hammer_gold_cost(pad_idx: int, star_override: int = -1) -> int:
	var full_c: int = star_break_cost(pad_idx, star_override)
	var h_cost: int = star_break_hammer_cost(pad_idx, star_override)
	var disc: int = mini(full_c, maxi(1000 * h_cost, int(round(float(full_c) * 0.50))))
	return maxi(0, full_c - disc)

func star_break_tower(pad_idx: int, use_hammer: bool = false) -> bool:
	if not can_star_break(pad_idx):
		return false
	var cost: int = star_break_cost(pad_idx)
	var h_cost: int = star_break_hammer_cost(pad_idx)
	if use_hammer:
		var rem_g: int = star_break_hammer_gold_cost(pad_idx)
		if hammers < h_cost or gold < rem_g:
			return false
		hammers -= h_cost
		gold -= rem_g
		pads[pad_idx]["spent"] = int(pads[pad_idx]["spent"]) + rem_g
	else:
		if gold < cost:
			return false
		gold -= cost
		pads[pad_idx]["spent"] = int(pads[pad_idx]["spent"]) + cost
	pads[pad_idx]["star_lv"] = int(pads[pad_idx]["star_lv"]) + 1
	_growth_left[pad_idx] = GROWTH_SECONDS * 0.65
	_invalidate_pad_badge(pad_idx)
	_invalidate_aura_cache()
	_invalidate_pad_draw_caches()
	var sb_lv_s: int = int(pads[pad_idx]["star_lv"])
	var hit_ms_s: bool = (sb_lv_s % 5 == 0)
	var sb_col_s: Color = Color(1.0, 0.96, 0.74, 0.96) if sb_lv_s >= 20 else (Color(0.86, 0.46, 1.0, 0.95) if sb_lv_s >= 15 else (Color(1.0, 0.50, 0.22, 0.92) if sb_lv_s >= 10 else Color(1.0, 0.84, 0.26, 0.88)))
	_spawn_celebration_fx(pads[pad_idx]["pos"], sb_col_s, 78.0 if hit_ms_s else 64.0, 8 if hit_ms_s else 6, 0.42 if hit_ms_s else 0.36)
	if hit_ms_s and particles.size() < _particle_cap():
		var sp_vs: Vector2 = pads[pad_idx]["pos"]
		particles.append({"kind": "beam", "a": sp_vs + Vector2(0.0, 8.0), "b": sp_vs + Vector2(0.0, -98.0), "w": 8.0, "col": sb_col_s, "t": 0.42, "max_t": 0.42, "style": 2})
		_spawn_ring_fx(sp_vs, 86.0, sb_col_s, 0.40, 10)
		_death_shake_left = maxf(_death_shake_left, 0.07)
	_spawn_float_text(pads[pad_idx]["pos"], "★+%d!" % sb_lv_s, sb_col_s)
	AudioManager.play_star_break_sfx(sb_lv_s, false, hit_ms_s)
	_mark_hud_dirty()
	return true

func preview_star_break_batch(pad_idx: int, max_steps: int, use_hammer: bool = false) -> Dictionary:
	if not can_star_break(pad_idx) or max_steps <= 0:
		return {"steps": 0, "gold_cost": 0, "hammer_cost": 0}
	var p: Dictionary = pads[pad_idx]
	var cur_star: int = int(p["star_lv"])
	var cap_steps: int = mini(max_steps, maxi(0, get_star_break_cap() - cur_star))
	var steps: int = 0
	var total_g: int = 0
	var total_h: int = 0
	for i in range(cap_steps):
		var st: int = cur_star + i
		if use_hammer:
			var hc: int = star_break_hammer_cost(pad_idx, st)
			var rg: int = star_break_hammer_gold_cost(pad_idx, st)
			if hammers < total_h + hc or gold < total_g + rg:
				break
			total_h += hc
			total_g += rg
		else:
			var gc: int = star_break_cost(pad_idx, st)
			if gold < total_g + gc:
				break
			total_g += gc
		steps += 1
	return {"steps": steps, "gold_cost": total_g, "hammer_cost": total_h}

func star_break_batch(pad_idx: int, max_steps: int, use_hammer: bool = false) -> int:
	var plan: Dictionary = preview_star_break_batch(pad_idx, max_steps, use_hammer)
	var steps: int = int(plan.get("steps", 0))
	if steps <= 0:
		return 0
	if use_hammer:
		var h_gold: int = int(plan["gold_cost"])
		hammers -= int(plan["hammer_cost"])
		gold -= h_gold
		pads[pad_idx]["spent"] = int(pads[pad_idx]["spent"]) + h_gold
	else:
		var gc: int = int(plan["gold_cost"])
		gold -= gc
		pads[pad_idx]["spent"] = int(pads[pad_idx]["spent"]) + gc
	var prev_sb_b: int = int(pads[pad_idx]["star_lv"])
	pads[pad_idx]["star_lv"] = prev_sb_b + steps
	_growth_left[pad_idx] = GROWTH_SECONDS * 0.85
	_invalidate_pad_badge(pad_idx)
	_invalidate_aura_cache()
	_invalidate_pad_draw_caches()
	var sb_lv_b: int = int(pads[pad_idx]["star_lv"])
	var hit_ms_b: bool = int(sb_lv_b / 5) > int(prev_sb_b / 5)
	var sb_col_b: Color = Color(1.0, 0.96, 0.74, 0.96) if sb_lv_b >= 20 else (Color(0.86, 0.46, 1.0, 0.95) if sb_lv_b >= 15 else (Color(1.0, 0.50, 0.22, 0.94) if sb_lv_b >= 10 else Color(1.0, 0.84, 0.26, 0.92)))
	_spawn_celebration_fx(pads[pad_idx]["pos"], sb_col_b, 84.0 if hit_ms_b else 74.0, 10 if hit_ms_b else 8, 0.46 if hit_ms_b else 0.42)
	if (hit_ms_b or steps >= 3) and particles.size() < _particle_cap():
		var sp_vb: Vector2 = pads[pad_idx]["pos"]
		particles.append({"kind": "beam", "a": sp_vb + Vector2(0.0, 8.0), "b": sp_vb + Vector2(0.0, -104.0 if hit_ms_b else -88.0), "w": 8.5 if hit_ms_b else 7.5, "col": sb_col_b, "t": 0.44, "max_t": 0.44, "style": 2})
		if hit_ms_b:
			_spawn_ring_fx(sp_vb, 92.0, sb_col_b, 0.42, 10)
			_death_shake_left = maxf(_death_shake_left, 0.08)
	_spawn_float_text(pads[pad_idx]["pos"], "★+%d (★%d)!" % [steps, sb_lv_b], sb_col_b)
	AudioManager.play_star_break_sfx(sb_lv_b, true, hit_ms_b)
	_mark_hud_dirty()
	return steps

func get_fusion_candidates(pad_idx: int) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	if pad_idx < 0 or pad_idx >= pads.size():
		return res
	var p: Dictionary = pads[pad_idx]
	if str(p["tower_id"]) == "" or str(p["mythic_id"]) != "" or int(p["level"]) < 5:
		return res
	var tid: String = str(p["tower_id"])
	var used_mythics: Dictionary = {}
	for other_idx in range(pads.size()):
		if other_idx == pad_idx:
			continue
		var op: Dictionary = pads[other_idx]
		if str(op["tower_id"]) == "" or str(op["mythic_id"]) != "" or int(op["level"]) < 5:
			continue
		if (p["pos"] as Vector2).distance_to(op["pos"]) > 275.0:
			continue
		var otid: String = str(op["tower_id"])
		for mid in GameData.MYTHIC_TOWERS.keys():
			if used_mythics.has(mid):
				continue
			var m: Dictionary = GameData.MYTHIC_TOWERS[mid]
			if (str(m["p1"]) == tid and str(m["p2"]) == otid) or (str(m["p2"]) == tid and str(m["p1"]) == otid):
				var cost: int = int(m["cost"])
				if relics_owned.has("mythic_crown"):
					cost = int(round(float(cost) * 0.85))
				res.append({"mythic_id": mid, "partner_idx": other_idx, "partner_tid": otid, "cost": cost})
				used_mythics[mid] = true
	return res

func get_fusion_near_miss_hints(pad_idx: int) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	if pad_idx < 0 or pad_idx >= pads.size():
		return res
	var p: Dictionary = pads[pad_idx]
	var tid: String = str(p["tower_id"])
	if tid == "" or str(p["mythic_id"]) != "" or int(p["level"]) < 5:
		return res
	var seen_m: Dictionary = {}
	for mid in GameData.MYTHIC_TOWERS.keys():
		var m: Dictionary = GameData.MYTHIC_TOWERS[mid]
		var want_tid: String = ""
		if str(m["p1"]) == tid:
			want_tid = str(m["p2"])
		elif str(m["p2"]) == tid:
			want_tid = str(m["p1"])
		else:
			continue
		var best_lv: int = 0
		var has_far_lv5: bool = false
		for oi in range(pads.size()):
			if oi == pad_idx:
				continue
			var op: Dictionary = pads[oi]
			if str(op["tower_id"]) != want_tid or str(op["mythic_id"]) != "":
				continue
			var d_o: float = (p["pos"] as Vector2).distance_to(op["pos"])
			var olv: int = int(op["level"])
			if d_o <= 275.0:
				if olv < 5 and olv > best_lv:
					best_lv = olv
			elif olv >= 5:
				has_far_lv5 = true
		if best_lv > 0 and not seen_m.has(mid):
			seen_m[mid] = true
			res.append({"kind": "level_up", "partner_tid": want_tid, "partner_lv": best_lv, "mythic_id": mid})
		elif has_far_lv5 and not seen_m.has(mid):
			seen_m[mid] = true
			res.append({"kind": "too_far", "partner_tid": want_tid, "partner_lv": 5, "mythic_id": mid})
	return res

func fuse_mythic(pad_idx: int, partner_idx: int, mythic_id: String) -> bool:
	var cands: Array[Dictionary] = get_fusion_candidates(pad_idx)
	var found: Dictionary = {}
	for c in cands:
		if str(c["mythic_id"]) == mythic_id and int(c["partner_idx"]) == partner_idx:
			found = c
			break
	if found.is_empty():
		return false
	var cost: int = int(found["cost"])
	if gold < cost:
		return false
	gold -= cost
	var p: Dictionary = pads[pad_idx]
	var op: Dictionary = pads[partner_idx]
	var m: Dictionary = GameData.MYTHIC_TOWERS[mythic_id]
	_cast_left[pad_idx] = 0.0
	_cast_left[partner_idx] = 0.0
	_shot_cycle[pad_idx] = 0.0
	_shot_cycle[partner_idx] = 0.0
	_growth_left[pad_idx] = GROWTH_SECONDS
	_growth_left[partner_idx] = 0.0
	p["tower_serial"] = _next_tower_serial
	_next_tower_serial += 1
	p["mythic_id"] = mythic_id
	p["branch"] = ""
	p["p1"] = str(m["p1"])
	p["p2"] = str(m["p2"])
	p["level"] = 6
	p["spent"] = int(p["spent"]) + int(op["spent"]) + cost
	var prev_p_dmg: float = float(p.get("dealt_dmg", 0.0))
	var prev_op_dmg: float = float(op.get("dealt_dmg", 0.0))
	var prev_p_kills: int = int(p.get("kills", 0))
	var prev_op_kills: int = int(op.get("kills", 0))
	_retired_dmg_total += prev_p_dmg + prev_op_dmg
	_retired_kills_total += prev_p_kills + prev_op_kills
	p["pre_fusion_dmg"] = prev_p_dmg + prev_op_dmg
	p["dealt_dmg"] = 0.0
	p["kills"] = 0
	var s_a: int = int(p["star_lv"])
	var s_b: int = int(op["star_lv"])
	var combined_star_val: int = _total_star_gold_value(false, s_a) + _total_star_gold_value(false, s_b)
	var eq_star: int = 0
	var max_fus_star: int = MAX_STAR_LV if endless_mode else maxi(CAMPAIGN_MAX_STAR_LV, maxi(s_a, s_b))
	while eq_star < max_fus_star and _total_star_gold_value(true, eq_star + 1) <= combined_star_val:
		eq_star += 1
	p["star_lv"] = eq_star
	var partner_pos: Vector2 = op["pos"]
	pads[partner_idx] = _make_pad(partner_pos, bool(op["vip"]), bool(op["econ_zone"]))
	_invalidate_pad_badge(pad_idx)
	_invalidate_pad_badge(partner_idx)
	if not GameData.mythic_fused_once:
		GameData.mythic_fused_once = true
		GameData.save_data()
	_recompute_bonds()
	var m_col_f: Color = m.get("color", Color(1.0, 0.78, 0.24))
	var fp_dst: Vector2 = p["pos"]
	_spawn_ring_fx(partner_pos, 56.0, Color(1.0, 0.88, 0.36, 0.88), 0.38, 10)
	_spawn_ring_fx(fp_dst, 126.0, m_col_f.lightened(0.16), 0.52, 14)
	if particles.size() < _particle_cap() - 4:
		var m_mid_pt: Vector2 = partner_pos.lerp(fp_dst, 0.5)
		particles.append({"kind": "beam", "a": partner_pos + Vector2(0.0, -10.0), "b": fp_dst + Vector2(0.0, -14.0), "w": 5.8, "col": m_col_f.lightened(0.22), "t": 0.40, "max_t": 0.40, "style": 2})
		particles.append({"kind": "beam", "a": fp_dst + Vector2(0.0, 10.0), "b": fp_dst + Vector2(0.0, -146.0), "w": 11.5, "col": m_col_f.lightened(0.18), "t": 0.52, "max_t": 0.52, "style": 2})
		particles.append({"kind": "orb", "a": partner_pos + Vector2(0.0, -10.0), "b": fp_dst + Vector2(0.0, -18.0), "ctrl": m_mid_pt + Vector2(0.0, -62.0), "col": Color(1.0, 0.90, 0.38, 0.96), "r": 5.4, "t": 0.40, "max_t": 0.40})
		particles.append({"kind": "orb", "a": partner_pos + Vector2(0.0, -10.0), "b": fp_dst + Vector2(0.0, -18.0), "ctrl": m_mid_pt + Vector2(0.0, 36.0), "col": m_col_f.lightened(0.24), "r": 4.8, "t": 0.42, "max_t": 0.42})
	_spawn_celebration_fx(fp_dst, m_col_f, 108.0, 10, 0.50)
	if _biome != null and _biome.has_method("pulse_skill_flash"):
		_biome.pulse_skill_flash(m_col_f.lightened(0.18), 0.76, fp_dst, 240.0)
	_death_shake_left = maxf(_death_shake_left, 0.12)
	_spawn_float_text(p["pos"], I18n.pick(m, "name"), Color(1.0, 0.78, 0.24), 3)
	AudioManager.play_mythic_ascension_sfx()
	_mark_hud_dirty()
	return true

func get_sell_refund_ratio(pad_idx: int = -1) -> float:
	if vault_mode:
		return 1.0
	if pad_idx >= 0 and pad_idx < pads.size():
		var sp: Dictionary = pads[pad_idx]
		if not in_wave and int(sp.get("built_wave", -1)) == wave and int(sp.get("level", 1)) == 1 and str(sp.get("mythic_id", "")) == "":
			return 1.0
	return 0.68

func sell_tower(pad_idx: int) -> bool:
	if pad_idx < 0 or pad_idx >= pads.size():
		return false
	var p: Dictionary = pads[pad_idx]
	if str(p["tower_id"]) == "":
		return false
	var high_value: bool = (int(p["level"]) >= 4 or str(p["mythic_id"]) != "") and not vault_mode
	if high_value and pending_sell_pad != pad_idx:
		pending_sell_pad = pad_idx
		AudioManager.play_sell_confirm_sfx()
		_mark_hud_dirty()
		return false
	var refund: int = int(round(float(p["spent"]) * get_sell_refund_ratio(pad_idx)))
	var sell_pos: Vector2 = p["pos"]
	_retired_dmg_total += float(p.get("dealt_dmg", 0.0))
	_retired_kills_total += int(p.get("kills", 0))
	gold += refund
	_cast_left[pad_idx] = 0.0
	_shot_cycle[pad_idx] = 0.0
	_growth_left[pad_idx] = 0.0
	pads[pad_idx] = _make_pad(sell_pos, bool(p["vip"]), bool(p["econ_zone"]))
	_invalidate_pad_badge(pad_idx)
	pending_sell_pad = -1
	selected_pad = -1
	_recompute_bonds()
	_spawn_ring_fx(sell_pos, 46.0, Color(0.86, 0.78, 0.62, 0.78), 0.28, 1)
	_spawn_ring_fx(sell_pos, 32.0, Color(1.0, 0.86, 0.30, 0.85), 0.22)
	if particles.size() < _particle_cap() - 4:
		for si_s in range(4):
			var sa_s: float = float(si_s) * (PI * 0.5) + 0.4
			particles.append({"kind": "sparkle", "pos": sell_pos + Vector2(cos(sa_s) * 10.0, sin(sa_s) * 6.0), "vel": Vector2(cos(sa_s) * 34.0, -randf_range(38.0, 60.0)), "r": 3.4, "col": Color(1.0, 0.88, 0.32, 0.92), "t": 0.34, "max_t": 0.34})
	if refund > 0:
		_spawn_float_text(sell_pos + Vector2(0.0, -14.0), "+%dG" % refund, Color(1.0, 0.88, 0.34))
	AudioManager.play_tower_sell_sfx(refund)
	sync_wave1_auto_state()
	_mark_hud_dirty()
	return true

# One quote drives both the hammer and the purchase. Preserve the existing
# progression weights; when broke, show the first price that unlocks a buy.
func quick_upgrade_offer() -> Dictionary:
	var idx := -1
	var best := INF
	var price := 0
	var kind := ""
	var goal := 0
	for i in pads.size():
		var p := pads[i]
		if p.tower_id == "":
			continue
		var star: bool = p.mythic_id != "" or p.level >= 5
		if star and not can_star_break(i):
			continue
		if not star and p.level == 4 and p.branch == "":
			return {"pad":i, "cost":0, "kind":"choice", "goal":4}
		var cost := star_break_cost(i) if star else get_upgrade_cost(i)
		var score := float(cost)
		if cost > gold:
			# Never displace an affordable upgrade with an unaffordable one.
			score += 1000000.0
		elif star:
			score *= 0.72
		elif p.level == 4:
			score -= 390.0
		elif p.level == 3:
			score -= 150.0
		if score < best:
			best = score
			idx = i
			price = cost
			kind = "star" if star else "level"
			goal = int(p.star_lv if star else p.level) + 1
	if idx < 0:
		return {}
	return {"pad":idx, "cost":price, "kind":kind, "goal":goal}

func quick_upgrade_cheapest(expected: Dictionary = {}) -> bool:
	var offer := quick_upgrade_offer()
	if offer.is_empty() or offer.cost > gold or (not expected.is_empty() and expected != offer):
		return false
	var idx := int(offer.pad)
	if offer.kind == "choice":
		branch_choice_requested.emit(idx, pads[idx].tower_id)
		return false # Reopen the choice without charging a second time.
	if offer.kind == "star":
		return star_break_tower(idx)
	# Lv.4 is a deliberate fork, not an automatic choice of the first branch.
	return upgrade_tower(idx)

func trigger_soul_overdrive() -> bool:
	if battle_paused_by_modal or run_souls < 3:
		return false
	run_souls -= 3
	if run_souls == 0 and frost_gate >= 0:
		frost_gate = -1
		toast_requested.emit(I18n.t("ward_clear"), Color("ffd68d"))
	var od_overflow_s: float = maxf(0.0, soul_overdrive_timer + 12.0 - 24.0)
	soul_overdrive_timer = minf(24.0, soul_overdrive_timer + 12.0)
	if od_overflow_s > 0.5:
		var cd_cut: float = minf(5.0, od_overflow_s * 0.40)
		for sk_k in skill_cds.keys():
			skill_cds[sk_k] = maxf(0.0, float(skill_cds[sk_k]) - cd_cut)
		hero["ult_cd"] = maxf(0.0, float(hero.get("ult_cd", 0.0)) - cd_cut)
		_spawn_float_text((hero["pos"] as Vector2) + Vector2(0.0, -24.0), I18n.tf("float_cd_cut_fmt", [cd_cut]), Color(0.55, 0.92, 1.0))
	var thawed_any: bool = false
	for p in pads:
		if int(p["ice_seal_hp"]) > 0:
			p["ice_seal_hp"] = 0
			p["ice_seal_timer"] = 0.0
			p["cd"] = 0.0
			thawed_any = true
			_spawn_ring_fx(p["pos"], 48.0, Color(0.72, 0.96, 1.0, 0.90), 0.28, 8)
		elif str(p["tower_id"]) != "" and float(p.get("cd", 0.0)) > 0.25:
			p["cd"] = minf(float(p["cd"]), 0.25)
	if thawed_any:
		_invalidate_aura_cache()
		_invalidate_pad_draw_caches()
		AudioManager.play_ice_seal_shatter_sfx()
	for en in enemies:
		if float(en["hp"]) > 0.0:
			_chip_enemy_shield(en, true, 0.35)
	_spawn_celebration_fx(hero["pos"], Color(0.46, 0.94, 1.0, 0.92), 115.0, 8, 0.45)
	AudioManager.play_soul_overdrive_sfx()
	_mark_hud_dirty()
	return true

func best_skill_cluster(skill_id: String, use_cache: bool = false) -> Dictionary:
	return _find_best_cluster_pos(Vector2.ZERO, -1.0, SKILL_RADII[skill_id], "thunder" if skill_id == "thunder" else "blizzard", use_cache)

func has_skill_target(skill_id: String) -> bool:
	if not SKILL_RADII.has(skill_id):
		return false
	# Enemies killed by a tower stay in the array until the next simulation tick.
	for en in enemies:
		if float(en["hp"]) > 0.0:
			return true
	if skill_id == "thunder":
		for pad in pads:
			if int(pad["ice_seal_hp"]) > 0:
				return true
	return false

func _skill_targets(skill_id: String, center: Vector2) -> Dictionary:
	var radius: float = SKILL_RADII[skill_id]
	var mobs: Array[Dictionary] = []
	var seals: Array[Dictionary] = []
	for en in enemies:
		if float(en["hp"]) > 0.0 and (en["pos"] as Vector2).distance_to(center) <= radius:
			mobs.append(en)
	if skill_id == "thunder":
		for pad in pads:
			if int(pad["ice_seal_hp"]) > 0 and (pad["pos"] as Vector2).distance_to(center) <= radius + THAW_REACH:
				seals.append(pad)
	return {"mobs": mobs, "seals": seals}

func _skill_summary(targets: Dictionary, preview: bool) -> String:
	var parts: PackedStringArray = []
	if not targets.mobs.is_empty():
		parts.append(I18n.tf("skill_foes" if preview else "skill_hits", [targets.mobs.size()]))
	if not targets.seals.is_empty():
		parts.append(I18n.tf("skill_seals" if preview else "skill_thaws", [targets.seals.size()]))
	return " · ".join(parts) if not parts.is_empty() else I18n.t("skill_miss")

func skill_aim_summary() -> String:
	return _skill_summary(_skill_targets(aim_skill_id, aim_world_pos), true)

func begin_skill_aim(skill_id: String, world_pos: Vector2) -> bool:
	if battle_paused_by_modal or not SKILL_RADII.has(skill_id) or float(skill_cds[skill_id]) > 0.0:
		return false
	if not has_skill_target(skill_id):
		toast_requested.emit(I18n.t("skill_wait_" + skill_id), Color.WHITE)
		return false
	bullet_time_active = true
	aim_skill_id = skill_id
	show_aim_reticle = true
	aim_world_pos = world_pos
	queue_redraw()
	return true

func update_skill_aim(world_pos: Vector2, show_reticle := true) -> void:
	show_aim_reticle = show_reticle
	aim_world_pos = world_pos
	queue_redraw()

func _get_skill_wave_scale() -> float:
	var cw: int = GameData.CAMPAIGN_WAVES
	var w_eff: int = maxi(1, wave)
	var ch_mul: float = 1.0 + float(chapter_tier) * 0.06
	var p1: float = pow(1.072, float(mini(10, w_eff) - 1))
	var p2: float = pow(1.082, float(maxi(0, mini(25, w_eff) - 10)))
	var p3: float = pow(1.086, float(maxi(0, mini(cw, w_eff) - 25)))
	var endless_part: float = pow(1.050, minf(20.0, float(maxi(0, w_eff - cw))))
	return 0.54 * p1 * p2 * p3 * endless_part * ch_mul

func cancel_skill_aim() -> void:
	bullet_time_active = false
	aim_skill_id = ""
	show_aim_reticle = false
	queue_redraw()

func cast_skill_at(skill_id: String, world_pos: Vector2) -> bool:
	cancel_skill_aim()
	if battle_paused_by_modal or not SKILL_RADII.has(skill_id) or float(skill_cds[skill_id]) > 0.0:
		return false
	# Resolve again on release: enemies can move or die during bullet time.
	var targets := _skill_targets(skill_id, world_pos)
	if targets.mobs.is_empty() and targets.seals.is_empty():
		toast_requested.emit(I18n.t("skill_miss"), Color.WHITE)
		return false
	skill_cds[skill_id] = float(skill_max_cds[skill_id])
	var sk_meta: Dictionary = _get_hero_meta_bonuses()
	var mult: float = (1.0 + _relic_val("arcane_tome", 0.35, 0.15)) * ((1.12 + float(int(GameData.hero_stars.get("archmage", 1)) - 1) * 0.04) if str(hero.get("id", "")) == "archmage" else 1.0) * float(sk_meta["dmg_mul"])
	var od_sk: float = (1.25 * (1.15 if active_anomaly == "soul" else 1.0)) if soul_overdrive_timer > 0.0 else 1.0
	var blood_sk: float = 1.12 if _is_blood_frenzy_active() else 1.0
	var w_mul: float = _get_skill_wave_scale() * mult * od_sk * blood_sk * _abyss_wrath_mult(int(relics_owned.get("abyss_wrath", 0)))
	var frost := skill_id == "blizzard"
	var tint := Color(0.42, 0.88, 1.0, 0.85) if frost else Color(1.0, 0.78, 0.25, 0.88)
	if _biome != null:
		_biome.pulse_skill_flash(tint, 0.70, world_pos, SKILL_RADII[skill_id] * 1.25)
	_spawn_ring_fx(world_pos, SKILL_RADII[skill_id], tint, 0.55 if frost else 0.45)
	if frost:
		_spawn_ring_fx(world_pos, SKILL_RADII[skill_id] * 1.04, Color(0.10, 0.24, 0.38, 0.65), 0.50)
		_spawn_ring_fx(world_pos, SKILL_RADII[skill_id] * 0.94, Color(0.68, 0.94, 1.0, 0.82), 1.35, 5)
		_spawn_celebration_fx(world_pos, Color(0.76, 0.96, 1.0, 0.92), SKILL_RADII[skill_id] * 0.85, 7, 0.45)
	else:
		_spawn_ring_fx(world_pos, SKILL_RADII[skill_id] * 0.48, Color(1.0, 0.94, 0.64, 0.90), 0.28)
		_spawn_ring_fx(world_pos, SKILL_RADII[skill_id] * 0.88, Color(1.0, 0.86, 0.34, 0.85), 0.95, 6)
		_spawn_lightning_bolt(world_pos + Vector2(0.0, -165.0), world_pos, Color(1.0, 0.92, 0.42))
		var bolt_hits: int = 0
		for en_b in targets.mobs:
			if bolt_hits >= 2:
				break
			_spawn_lightning_bolt((en_b["pos"] as Vector2) + Vector2(18.0 * float(bolt_hits * 2 - 1), -150.0), en_b["pos"], Color(1.0, 0.86, 0.32))
			bolt_hits += 1
		_death_shake_left = maxf(_death_shake_left, 0.08)
	var sk_had_shatter: bool = not targets.seals.is_empty()
	for en in targets.mobs:
		var shatter_sk: float = 1.0
		if frost:
			if float(en["freeze_timer"]) > 0.0:
				shatter_sk = 1.35
			elif float(en["slow_timer"]) > 0.0:
				shatter_sk = 1.25
			_apply_slow(en, 0.55, 4.5)
			_apply_hard_cc(en, "freeze", 1.4)
			_add_armor_shred(en, 2.5, 10.0)
			en["anti_heal_timer"] = maxf(float(en.get("anti_heal_timer", 0.0)), 6.0)
			_try_interrupt_boss_cast(en, 1.0, false)
		else:
			_apply_hard_cc(en, "stun", 1.6)
			en["shock_timer"] = maxf(float(en.get("shock_timer", 0.0)), 4.5)
			_try_interrupt_boss_cast(en, 2.5, true)
			if _chip_enemy_shield(en, true, 0.45):
				sk_had_shatter = true
		var sk_base: float = (20.0 if frost else 32.0) * w_mul * shatter_sk
		var sk_pct: float = minf(sk_base * 1.8, float(en["max_hp"]) * (0.006 if bool(en["boss"]) else 0.010))
		_apply_damage(en, round(sk_base + sk_pct), "skills", true, float(sk_meta["armor_pen"]), false)
	if not targets.seals.is_empty():
		_invalidate_aura_cache()
		_invalidate_pad_draw_caches()
		AudioManager.play_ice_seal_shatter_sfx()
	for pad in targets.seals:
		pad["ice_seal_hp"] = 0
		pad["ice_seal_timer"] = 0.0
		pad["cd"] = 0.0
		_spawn_ring_fx(pad["pos"], 48.0, Color(0.72, 0.96, 1.0, 0.90), 0.28, 8)
		for si_s in range(5):
			if particles.size() >= _low_prio_particle_cap():
				break
			var sa_s: float = (TAU / 5.0) * float(si_s) + 0.3
			particles.append({"kind": "sparkle", "pos": (pad["pos"] as Vector2) + Vector2(0.0, -8.0), "vel": Vector2(cos(sa_s) * 68.0, sin(sa_s) * 48.0 - 30.0), "r": 3.4, "col": Color(0.78, 0.97, 1.0, 0.95), "t": 0.28, "max_t": 0.28})
	_spawn_float_text(world_pos + Vector2.UP * 64.0, _skill_summary(targets, false), tint)
	AudioManager.play_active_skill_sfx(skill_id, targets.mobs.size(), sk_had_shatter)
	_mark_hud_dirty()
	return true

func tap_unfreeze_pad(pad_idx: int) -> bool:
	if pad_idx < 0 or pad_idx >= pads.size():
		return false
	var p: Dictionary = pads[pad_idx]
	if int(p["ice_seal_hp"]) <= 0:
		return false
	p["ice_seal_hp"] = 0
	p["ice_seal_timer"] = 0.0
	p["cd"] = 0.0
	_invalidate_aura_cache()
	_invalidate_pad_draw_caches()
	_spawn_ring_fx(p["pos"], 48.0, Color(0.72, 0.96, 1.0, 0.90), 0.28, 8)
	for si_u in range(5):
		if particles.size() >= _low_prio_particle_cap():
			break
		var sa_u: float = (TAU / 5.0) * float(si_u) + 0.3
		particles.append({"kind": "sparkle", "pos": (p["pos"] as Vector2) + Vector2(0.0, -8.0), "vel": Vector2(cos(sa_u) * 68.0, sin(sa_u) * 48.0 - 30.0), "r": 3.4, "col": Color(0.78, 0.97, 1.0, 0.95), "t": 0.28, "max_t": 0.28})
	AudioManager.play_ice_seal_shatter_sfx()
	_spawn_float_text(p["pos"], "❄!", Color(0.55, 0.95, 1.0))
	_mark_hud_dirty()
	return true

func focus_active_boss() -> void:
	var b: Dictionary = get_active_boss()
	if not b.is_empty():
		cam_center = b["pos"] as Vector2
		_clamp_camera()
		queue_redraw()

func get_active_boss() -> Dictionary:
	var cur_f: int = Engine.get_process_frames()
	if _cached_active_boss_valid and cur_f == _frame_cache_id:
		if _cached_active_boss.is_empty() or float(_cached_active_boss.get("hp", 0.0)) > 0.0:
			return _cached_active_boss
	_frame_cache_id = cur_f
	var opt_boss: Dictionary = {}
	for en in enemies:
		if float(en["hp"]) <= 0.0:
			continue
		if bool(en["boss"]):
			if not bool(en.get("bounty_boss", false)) and not bool(en.get("xp_boss", false)):
				_cached_active_boss = en
				_cached_active_boss_valid = true
				return en
			if opt_boss.is_empty():
				opt_boss = en
	_cached_active_boss = opt_boss
	_cached_active_boss_valid = true
	return opt_boss

func _get_overtime_boss() -> Dictionary:
	var active_b := get_active_boss()
	if not bool(active_b.get("xp_boss", false)):
		return active_b
	# The Sage may carry into the next ordinary wave without granting a grace period.
	for en in enemies:
		if bool(en.get("bounty_boss", false)) and float(en["hp"]) > 0.0:
			return en
	return {}

func _has_threat_boss_cast(en: Dictionary) -> bool:
	if not bool(en.get("boss", false)):
		return false
	if bool(en.get("bounty_boss", false)) and wave < GameData.CAMPAIGN_WAVES + 5:
		return false
	if bool(en.get("xp_boss", false)) and wave < 20:
		return false
	return true

func _is_blood_frenzy_active() -> bool:
	if active_anomaly != "blood":
		return false
	var cur_f: int = Engine.get_process_frames()
	if _cached_blood_frenzy_valid and cur_f == _frame_cache_id:
		return _cached_blood_frenzy
	_frame_cache_id = cur_f
	if combo_count >= 15:
		_cached_blood_frenzy = true
		_cached_blood_frenzy_valid = true
		return true
	for en in enemies:
		if bool(en.get("boss", false)) and float(en.get("hp", 0.0)) > 0.0:
			if float(en["hp"]) <= float(en.get("max_hp", 1.0)) * 0.70:
				_cached_blood_frenzy = true
				_cached_blood_frenzy_valid = true
				return true
	_cached_blood_frenzy = false
	_cached_blood_frenzy_valid = true
	return false

func _chip_enemy_shield(en: Dictionary, show_text: bool = true, break_pct: float = 0.35) -> bool:
	if float(en.get("hp", 0.0)) <= 0.0:
		return false
	if float(en.get("shield", 0.0)) <= 0.0 and int(en.get("shield_taps", 0)) > 0:
		grant_enemy_shield(en, 0.16)
	var cur_sh: float = float(en.get("shield", 0.0))
	if cur_sh <= 0.0:
		return false
	var max_sh: float = maxf(cur_sh, float(en.get("max_shield", cur_sh)))
	var cut: float = maxf(1.0, max_sh * clampf(break_pct, 0.05, 1.0))
	en["shield"] = maxf(0.0, cur_sh - cut)
	var sh_broke: bool = float(en["shield"]) <= 0.0
	if sh_broke:
		_on_shield_broken(en, show_text)
	else:
		_spawn_shield_chip_fx(en["pos"], false)
		if show_text:
			_spawn_float_text(en["pos"], "🛡-%d%%" % int(round(break_pct * 100.0)), Color(0.45, 0.95, 1.0))
	return true

func _boss_rank(en: Dictionary) -> int:
	return 3 if en.boss else (2 if en.elite else (1 if en.flying else 0))

func _before(a: Dictionary, b: Dictionary, prio: String) -> bool:
	match prio:
		"boss":
			var diff := _boss_rank(a) - _boss_rank(b)
			if diff != 0:
				return diff > 0
		"strong", "weak":
			if a.hp != b.hp:
				return a.hp < b.hp if prio == "weak" else a.hp > b.hp
		"air":
			if a.flying != b.flying:
				return a.flying
	if a.dist != b.dist:
		return a.dist > b.dist
	return a.uid < b.uid

func _in_reach(en: Dictionary, origin: Vector2, rng: float, allow_flying: bool) -> bool:
	return en.hp > 0.0 and (allow_flying or not en.flying) and origin.distance_squared_to(en.pos) <= rng * rng

func _find_target(origin: Vector2, rng: float, allow_flying: bool, prio: String = "first") -> Dictionary:
	var best: Dictionary = {}
	for en in enemies:
		if _in_reach(en, origin, rng, allow_flying) and (best.is_empty() or _before(en, best, prio)):
			best = en
	return best

# The projectile's visual start is offset above the pad. Never use that
# offset or a second, hard-coded range to re-pick the primary target.
func _volley(p: Dictionary, primary: Dictionary, rng: float, count: int) -> Array[Dictionary]:
	var hits: Array[Dictionary] = [primary]
	if count == 1:
		return hits
	var allow_air := can_target_air(p)
	for en in enemies:
		if en.uid == primary.uid or not _in_reach(en, p.pos, rng, allow_air):
			continue
		var slot := hits.size()
		while slot > 1 and _before(en, hits[slot - 1], p.prio):
			slot -= 1
		if slot < count:
			hits.insert(slot, en)
			if hits.size() > count:
				hits.pop_back()
	return hits

func _find_enemy_by_uid(uid: int) -> Dictionary:
	if uid < 0:
		return {}
	var found: Variant = _enemy_by_uid.get(uid, null)
	if found != null:
		return found as Dictionary
	return {}

func _spawn_shield_chip_fx(pos: Vector2, shattered: bool) -> void:
	AudioManager.play_shield_chip_sfx(shattered)
	var c_main: Color = Color(0.48, 0.96, 1.0, 0.92) if shattered else Color(0.62, 0.92, 1.0, 0.78)
	_spawn_ring_fx(pos, 56.0 if shattered else 34.0, c_main, 0.28 if shattered else 0.18, 8 if shattered else 0)
	if shattered:
		_spawn_ring_fx(pos, 38.0, Color(1.0, 0.94, 0.62, 0.92), 0.22, 4)
		_death_shake_left = maxf(_death_shake_left, 0.08)
	var sc_cnt: int = 6 if shattered else 3
	for sci in range(sc_cnt):
		if particles.size() >= _low_prio_particle_cap():
			break
		var sca: float = (TAU / float(sc_cnt)) * float(sci) + (0.25 if shattered else -0.4)
		var sc_spd: float = 82.0 if shattered else 54.0
		particles.append({"kind": "sparkle", "pos": pos + Vector2(cos(sca) * 14.0, sin(sca) * 10.0 - 6.0), "vel": Vector2(cos(sca) * sc_spd, sin(sca) * sc_spd * PERSP_Y - (34.0 if shattered else 22.0)), "r": 4.2 if shattered else 2.8, "col": Color(0.84, 0.99, 1.0, 0.96), "t": 0.34 if shattered else 0.22, "max_t": 0.34 if shattered else 0.22})

func _spawn_float_text(pos: Vector2, txt: String, col: Color, tier_override: int = 0, meta: Dictionary = {}) -> void:
	var is_crit_ft: bool = bool(meta.get("is_crit", false))
	var is_hvt_ft: bool = bool(meta.get("is_hvt", false))
	var crit_uid: int = int(meta.get("crit_uid", -1))
	var crit_dmg: float = float(meta.get("crit_dmg", 0.0))
	var tier: int = tier_override
	if tier <= 0:
		tier = 1
		if txt.contains("★") or txt.contains("Lv.") or txt.contains("⚡") or txt.contains("🛡!"):
			tier = 3
		elif txt.contains("!") or txt.contains("⚒"):
			tier = 2
	if is_crit_ft and not is_hvt_ft:
		tier = mini(tier, 2)
	if is_crit_ft:
		for fi_agg in range(floating_texts.size()):
			var ex_ft: Dictionary = floating_texts[fi_agg]
			if not bool(ex_ft.get("is_crit", false)):
				continue
			if (_pulse_t - float(ex_ft.get("spawn_t", -99.0))) >= 0.22:
				continue
			var same_tgt: bool = (crit_uid >= 0 and int(ex_ft.get("crit_uid", -2)) == crit_uid) or (crit_uid < 0 and (ex_ft["pos"] as Vector2).distance_squared_to(pos) <= 44.0 * 44.0)
			if same_tgt:
				var next_sum: float = float(ex_ft.get("crit_sum", 0.0)) + crit_dmg
				ex_ft["crit_sum"] = next_sum
				ex_ft["crit_cnt"] = int(ex_ft.get("crit_cnt", 1)) + 1
				ex_ft["txt"] = I18n.tf("crit_float_fmt", [int(round(next_sum))])
				ex_ft["t"] = maxf(float(ex_ft["t"]), float(ex_ft["max_t"]) * 0.82)
				if is_hvt_ft:
					ex_ft["is_hvt"] = true
					ex_ft["tier"] = maxi(int(ex_ft.get("tier", 2)), tier)
				return
	if floating_texts.size() >= MAX_FLOATING_TEXTS:
		if tier <= 1:
			return
		var evict_idx: int = -1
		for ei_ft in range(floating_texts.size()):
			if int(floating_texts[ei_ft].get("tier", 1)) < tier:
				evict_idx = ei_ft
				break
		if evict_idx < 0:
			evict_idx = 0
		var last_ev: int = floating_texts.size() - 1
		if evict_idx != last_ev:
			floating_texts[evict_idx] = floating_texts[last_ev]
		floating_texts.pop_back()
	var dur: float = 1.32 if tier == 3 else (1.16 if tier == 2 else 0.96)
	var slot: int = floating_texts.size() % 5
	var stagger: Vector2 = Vector2(float(slot - 2) * 9.5, -float(slot % 3) * 7.0)
	if is_crit_ft:
		stagger += Vector2(randf_range(-16.0, 16.0), randf_range(-6.0, 4.0))
	var entry: Dictionary = {
		"pos": pos + stagger,
		"txt": txt,
		"col": col,
		"t": dur,
		"max_t": dur,
		"tier": tier,
		"clamp_slot": floating_texts.size() % 3
	}
	if is_crit_ft:
		entry["is_crit"] = true
		entry["is_hvt"] = is_hvt_ft
		entry["crit_uid"] = crit_uid
		entry["crit_sum"] = crit_dmg
		entry["crit_cnt"] = 1
		entry["spawn_t"] = _pulse_t
	floating_texts.append(entry)

func _refresh_pinch_anchors() -> void:
	var keys: Array = _touches.keys()
	if keys.size() >= 2:
		var p0: Vector2 = _touches[keys[0]]
		var p1: Vector2 = _touches[keys[1]]
		_pinch_start_dist = maxf(24.0, p0.distance_to(p1))
		_pinch_start_zoom = cam_zoom
		_pinch_anchor_world = screen_to_world((p0 + p1) * 0.5)

func _on_pointer_down(idx: int, pos: Vector2) -> void:
	if _boss_alert_rect.size.x > 0.0 and _boss_alert_rect.grow(8.0).has_point(pos):
		AudioManager.play_sfx("click", -5.0)
		focus_active_boss()
		return
	_touches[idx] = pos
	if _touches.size() == 1 and not _gesture_had_multitouch:
		_tap_start_pos = pos
		_tap_max_drift = 0.0
		_panning_active = false
		_pan_anchor_world = screen_to_world(pos)
	elif _touches.size() >= 2:
		_gesture_had_multitouch = true
		_panning_active = false
		_refresh_pinch_anchors()

func _on_pointer_move(idx: int, pos: Vector2) -> void:
	if not _touches.has(idx):
		return
	_touches[idx] = pos
	if _touches.size() >= 2:
		_gesture_had_multitouch = true
		var keys: Array = _touches.keys()
		var p0: Vector2 = _touches[keys[0]]
		var p1: Vector2 = _touches[keys[1]]
		var cur_mid: Vector2 = (p0 + p1) * 0.5
		var cur_dist: float = maxf(24.0, p0.distance_to(p1))
		var ratio: float = cur_dist / maxf(24.0, _pinch_start_dist)
		cam_zoom = clampf(_pinch_start_zoom * ratio, get_min_zoom(), get_max_zoom())
		var vp_c: Vector2 = Vector2(_vp_w() * 0.5, _vp_h() * 0.5)
		cam_center = _pinch_anchor_world - (cur_mid - vp_c) / cam_zoom
		_clamp_camera()
		_mark_hud_dirty()
		queue_redraw()
	elif _touches.size() == 1:
		_tap_max_drift = maxf(_tap_max_drift, pos.distance_to(_tap_start_pos))
		if _tap_max_drift > 8.0 or _panning_active:
			_panning_active = true
			var vp_c2: Vector2 = Vector2(_vp_w() * 0.5, _vp_h() * 0.5)
			cam_center = _pan_anchor_world - (pos - vp_c2) / cam_zoom
			_clamp_camera()
			queue_redraw()

func _on_pointer_up(idx: int, pos: Vector2, canceled: bool = false) -> void:
	if not _touches.has(idx):
		return
	_touches.erase(idx)
	if _touches.size() >= 2:
		_refresh_pinch_anchors()
	elif _touches.size() == 1:
		var rem_pos: Vector2 = _touches.values()[0]
		_pan_anchor_world = screen_to_world(rem_pos)
		_panning_active = true
	else:
		if not canceled and not _gesture_had_multitouch and not _panning_active and pos.distance_to(_tap_start_pos) <= 8.0:
			_handle_arena_tap(screen_to_world(pos))
		_gesture_had_multitouch = false
		_panning_active = false
		_tap_max_drift = 0.0

func _gui_input(event: InputEvent) -> void:
	if battle_paused_by_modal and (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMagnifyGesture or event is InputEventPanGesture):
		_paused_redraw_accum = 0.0
		queue_redraw()
	if event is InputEventScreenTouch:
		_saw_screen_touch = true
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_on_pointer_down(st.index, st.position)
		else:
			_on_pointer_up(st.index, st.position, st.canceled)
	elif event is InputEventScreenDrag:
		_saw_screen_touch = true
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		_on_pointer_move(sd.index, sd.position)
	elif event is InputEventMagnifyGesture:
		var mg: InputEventMagnifyGesture = event as InputEventMagnifyGesture
		set_zoom_at_screen(cam_zoom * mg.factor, mg.position)
	elif event is InputEventPanGesture:
		var pg: InputEventPanGesture = event as InputEventPanGesture
		cam_center += pg.delta * (24.0 / maxf(0.25, cam_zoom))
		_clamp_camera()
		queue_redraw()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_zoom_at_screen(cam_zoom * 1.12, mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_zoom_at_screen(cam_zoom / 1.12, mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT and not _saw_screen_touch:
			if mb.pressed:
				_mouse_dragging = true
				_mouse_press_pos = mb.position
				_on_pointer_down(0, mb.position)
			else:
				_mouse_dragging = false
				_on_pointer_up(0, mb.position)
	elif event is InputEventMouseMotion and _mouse_dragging and not _saw_screen_touch:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_on_pointer_move(0, mm.position)

func _handle_arena_tap(wpos: Vector2) -> void:
	var shield_hit_r: float = clampf(maxf(58.0, 34.0 / maxf(0.25, cam_zoom)), 58.0, 82.0)
	for en in enemies:
		if float(en.get("hp", 0.0)) > 0.0 and has_enemy_shield(en) and float(en.get("shield_tap_cd", 0.0)) <= 0.0 and (en["pos"] as Vector2).distance_to(wpos) <= shield_hit_r:
			en["shield_tap_cd"] = 0.28
			if _chip_enemy_shield(en, true, 0.35):
				return
	var loot_hit_r: float = clampf(maxf(52.0, 32.0 / maxf(0.25, cam_zoom)), 52.0, 76.0)
	for li in range(loot_drops.size() - 1, -1, -1):
		if (loot_drops[li]["pos"] as Vector2).distance_to(wpos) <= loot_hit_r:
			_collect_loot(loot_drops[li], 1.0)
			loot_drops.remove_at(li)
			return
	var best_pi: int = -1
	var best_pd: float = clampf(maxf(48.0, 30.0 / maxf(0.25, cam_zoom)), 48.0, 64.0)
	for pi in range(pads.size()):
		var d_pad: float = (pads[pi]["pos"] as Vector2).distance_to(wpos)
		if d_pad <= best_pd:
			best_pd = d_pad
			best_pi = pi
	if best_pi >= 0:
		var p: Dictionary = pads[best_pi]
		if int(p["ice_seal_hp"]) > 0:
			tap_unfreeze_pad(best_pi)
			return
		selected_pad = best_pi
		pending_sell_pad = -1
		AudioManager.play_sfx("click", -5.0)
		pad_selected.emit(best_pi)
		return
	command_hero_move(wpos)

var _ice_shard_pts: PackedVector2Array = PackedVector2Array([
	Vector2(0.0, -28.0),
	Vector2(9.0, -5.0),
	Vector2(5.2, 10.0),
	Vector2(-5.2, 10.0),
	Vector2(-9.0, -5.0)
])

var _ice_facet_pts: PackedVector2Array = PackedVector2Array([
	Vector2(0.0, -28.0),
	Vector2(9.0, -5.0),
	Vector2(0.0, 10.0)
])

var _ice_rim_pts: PackedVector2Array = PackedVector2Array([
	Vector2(0.0, -28.0),
	Vector2(9.0, -5.0),
	Vector2(5.2, 10.0),
	Vector2(-5.2, 10.0),
	Vector2(-9.0, -5.0),
	Vector2(0.0, -28.0)
])

func _det_hash(ix: int, iy: int, salt: int = 0) -> float:
	var n: int = (ix * 374761393 + iy * 668265263 + salt * 1442695041 + chapter_tier * 224682519) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float(n & 0xffff) / 65535.0

func _draw_world_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	if rx <= 0.1 or ry <= 0.1:
		return
	var s_center: Vector2 = world_to_screen(center)
	draw_set_transform(s_center, 0.0, Vector2(cam_zoom, cam_zoom * (ry / rx)))
	draw_circle(Vector2.ZERO, rx, col)
	_apply_world_draw_xform()

func _draw_world_ellipse_arc(center: Vector2, rx: float, ry: float, col: Color, line_w: float = 2.0, pts: int = 32, a0: float = 0.0, a1: float = TAU) -> void:
	if rx <= 0.1 or ry <= 0.1:
		return
	var eff_pts: int = clampi(pts, 12, 18) if biome_quality == 0 else pts
	var s_center: Vector2 = world_to_screen(center)
	draw_set_transform(s_center, 0.0, Vector2(cam_zoom, cam_zoom * (ry / rx)))
	draw_arc(Vector2.ZERO, rx, a0, a1, eff_pts, col, line_w)
	_apply_world_draw_xform()

func _draw_world_diamond(center: Vector2, rad: float, fill_col: Color, rim_col: Color = Color(0.0, 0.0, 0.0, 0.0), rim_w: float = 1.5, rot: float = 0.0) -> void:
	if rad <= 0.1:
		return
	var s: float = rad * 0.70710678
	var s_center: Vector2 = world_to_screen(center)
	draw_set_transform(s_center, rot + PI * 0.25, Vector2(cam_zoom, cam_zoom))
	var r_box: Rect2 = Rect2(-s, -s, s * 2.0, s * 2.0)
	draw_rect(r_box, fill_col)
	if rim_col.a > 0.01:
		draw_rect(r_box, rim_col, false, rim_w)
	_apply_world_draw_xform()

func _draw_ice_crystal_shard(center: Vector2, shard_sc: float, rot: float, alpha_mul: float = 1.0) -> void:
	var s_center: Vector2 = world_to_screen(center)
	draw_set_transform(s_center, rot, Vector2(cam_zoom * shard_sc, cam_zoom * shard_sc))
	draw_polyline(_ice_rim_pts, Color(0.06, 0.14, 0.24, 0.88 * alpha_mul), 3.0)
	draw_colored_polygon(_ice_shard_pts, Color(0.26, 0.80, 0.98, 0.78 * alpha_mul))
	draw_colored_polygon(_ice_facet_pts, Color(0.78, 0.97, 1.0, 0.64 * alpha_mul))
	draw_polyline(_ice_rim_pts, Color(0.92, 0.99, 1.0, 0.94 * alpha_mul), 1.4)
	_apply_world_draw_xform()

func _get_branch_gem_color(tid: String, br: String) -> Color:
	match br:
		"sniper":
			return Color(1.0, 0.78, 0.22)
		"multishot":
			return Color(0.36, 0.96, 0.52)
		"ice_lance":
			return Color(0.32, 0.76, 1.0)
		"blizzard_spire":
			return Color(0.72, 0.96, 1.0)
		"venom_lord":
			return Color(0.56, 1.0, 0.22)
		"plague_cloud":
			return Color(0.78, 0.46, 1.0)
		"cluster_bomb":
			return Color(1.0, 0.56, 0.18)
		"siege_breaker":
			return Color(1.0, 0.28, 0.26)
		"thunder_orb":
			return Color(1.0, 0.90, 0.30)
		"chain_storm":
			return Color(0.46, 0.84, 1.0)
		"war_drum":
			return Color(1.0, 0.36, 0.24)
		"gold_totem":
			return Color(1.0, 0.86, 0.24)
	if GameData.TOWERS.has(tid):
		return (GameData.TOWERS[tid]["color"] as Color).lightened(0.18)
	return Color(0.55, 0.92, 1.0)

func _draw_tex_keep_aspect(tex: Texture2D, center: Vector2, target_h: float, flip_x: bool = false, mod: Color = Color.WHITE, anchor_y: float = 0.55) -> void:
	if tex == null:
		return
	var tw: float = maxf(1.0, float(tex.get_width()))
	var th: float = maxf(1.0, float(tex.get_height()))
	var w: float = target_h * (tw / th)
	var s_center: Vector2 = world_to_screen(center)
	draw_set_transform(s_center, 0.0, Vector2((-1.0 if flip_x else 1.0) * cam_zoom, cam_zoom))
	draw_texture_rect(tex, Rect2(-w * 0.5, -target_h * anchor_y, w, target_h), false, mod)
	_apply_world_draw_xform()

func _draw_strip_frame(tex: Texture2D, center: Vector2, frames: int, frame_idx: int, target_h: float, flip_x: bool = false, mod: Color = Color.WHITE, angle: float = 0.0, stretch: Vector2 = Vector2.ONE) -> void:
	if tex == null:
		return
	var f_cnt: int = maxi(1, frames)
	var fw: float = float(tex.get_width()) / float(f_cnt)
	var fh: float = maxf(1.0, float(tex.get_height()))
	var src_r: Rect2 = Rect2(float(frame_idx % f_cnt) * fw, 0.0, fw, fh)
	var w: float = target_h * (fw / fh)
	var s_center: Vector2 = world_to_screen(center)
	draw_set_transform(s_center, angle, Vector2((-1.0 if flip_x else 1.0) * cam_zoom, cam_zoom) * stretch)
	draw_texture_rect_region(tex, Rect2(-w * 0.5, -target_h * 0.58, w, target_h), src_r, mod)
	_apply_world_draw_xform()

func _draw_terrain_biome_accents(vis_tl: Vector2, vis_br: Vector2) -> void:
	if cam_zoom < 0.36:
		return
	var cell: float = 210.0
	var gx0: int = maxi(-1, int(floor(vis_tl.x / cell)))
	var gx1: int = mini(int(ceil(world_w / cell)) + 1, int(ceil(vis_br.x / cell)))
	var gy0: int = maxi(-1, int(floor(vis_tl.y / cell)))
	var gy1: int = mini(int(ceil(world_h / cell)) + 1, int(ceil(vis_br.y / cell)))
	for gx in range(gx0, gx1 + 1):
		for gy in range(gy0, gy1 + 1):
			var h0: float = _det_hash(gx, gy, 11)
			if h0 < 0.34:
				continue
			var px: float = (float(gx) + 0.18 + _det_hash(gx, gy, 17) * 0.64) * cell
			var py: float = (float(gy) + 0.18 + _det_hash(gx, gy, 23) * 0.64) * cell
			var pt: Vector2 = Vector2(px, py)
			if chapter_tier == 0:
				var rx0: float = 12.0 + h0 * 6.0
				_draw_world_ellipse(pt, rx0, rx0 * PERSP_Y, Color(0.14, 0.38, 0.18, 0.24))
				_draw_world_ellipse(pt + Vector2(-4.0, -1.0), 4.2, 4.2 * PERSP_Y, Color(0.26, 0.64, 0.28, 0.40))
				_draw_world_ellipse(pt + Vector2(3.5, 1.0), 3.4, 3.4 * PERSP_Y, Color(0.46, 0.82, 0.36, 0.38))
				if h0 > 0.72:
					_draw_world_ellipse(pt + Vector2(1.0, -2.0), 2.0, 1.5, Color(1.0, 0.92, 0.46, 0.64))
			elif chapter_tier == 1:
				var rx1: float = 14.0 + h0 * 7.0
				_draw_world_ellipse(pt, rx1, rx1 * PERSP_Y, Color(0.74, 0.92, 1.0, 0.18))
				if h0 > 0.62:
					_draw_world_diamond(pt + Vector2(3.0, -1.5), 3.2, Color(0.76, 0.96, 1.0, 0.55), Color(0.24, 0.56, 0.78, 0.45), 1.0, h0 * 1.4)
			else:
				var ember_p: float = 0.5 + 0.5 * sin(_pulse_t * 2.8 + h0 * 6.28)
				var rx2: float = 13.0 + h0 * 6.0
				_draw_world_ellipse(pt, rx2, rx2 * PERSP_Y, Color(0.08, 0.03, 0.02, 0.30))
				draw_line(pt + Vector2(-7.0, -1.5), pt + Vector2(1.5, 1.5), Color(1.0, 0.38, 0.10, 0.34 + 0.26 * ember_p), 2.0)
				draw_line(pt + Vector2(1.5, 1.5), pt + Vector2(8.0, -1.0), Color(1.0, 0.76, 0.24, 0.30 + 0.25 * ember_p), 1.3)

func _draw_tiled_road_strip(rect_s: Rect2, road_tex: Texture2D, tint: Color, horizontal: bool) -> void:
	if road_tex == null:
		draw_rect(rect_s, tint)
		return
	var tile_sz: float = 88.0
	var tw: float = float(road_tex.get_width())
	var th: float = float(road_tex.get_height())
	if horizontal:
		var x: float = rect_s.position.x
		var end_x: float = rect_s.end.x
		var idx: int = 0
		while x < end_x - 0.5:
			var seg_w: float = minf(tile_sz, end_x - x)
			var src_y: float = 36.0 if (idx % 2 == 0) else 128.0
			var src_w: float = tw * (seg_w / tile_sz)
			var src_h: float = th * (rect_s.size.y / tile_sz)
			draw_texture_rect_region(road_tex, Rect2(x, rect_s.position.y, seg_w, rect_s.size.y), Rect2(0.0, src_y, src_w, minf(th - src_y, src_h)), tint)
			x += seg_w
			idx += 1
	else:
		var y: float = rect_s.position.y
		var end_y: float = rect_s.end.y
		var idx_y: int = 0
		while y < end_y - 0.5:
			var seg_h: float = minf(tile_sz, end_y - y)
			var src_x: float = 36.0 if (idx_y % 2 == 0) else 128.0
			var src_w2: float = tw * (rect_s.size.x / tile_sz)
			var src_h2: float = th * (seg_h / tile_sz)
			draw_texture_rect_region(road_tex, Rect2(rect_s.position.x, y, rect_s.size.x, seg_h), Rect2(src_x, 0.0, minf(tw - src_x, src_w2), src_h2), tint)
			y += seg_h
			idx_y += 1

var _curb_cols_t0: Array[Color] = [
	Color(0.38, 0.34, 0.26, 0.94),
	Color(0.46, 0.41, 0.31, 0.94),
	Color(0.86, 0.78, 0.54, 0.44),
	Color(0.14, 0.11, 0.07, 0.88)
]

var _curb_cols_t1: Array[Color] = [
	Color(0.32, 0.46, 0.60, 0.94),
	Color(0.42, 0.58, 0.72, 0.94),
	Color(0.76, 0.92, 1.0, 0.48),
	Color(0.08, 0.14, 0.22, 0.88)
]

var _curb_cols_t2: Array[Color] = [
	Color(0.26, 0.16, 0.14, 0.95),
	Color(0.34, 0.21, 0.18, 0.95),
	Color(0.92, 0.48, 0.22, 0.36),
	Color(0.09, 0.04, 0.03, 0.92)
]

var _embank_cols_t0: Array[Color] = [
	Color(0.30, 0.22, 0.14, 0.92),
	Color(0.37, 0.28, 0.18, 0.92),
	Color(0.13, 0.09, 0.05, 0.92),
	Color(0.20, 0.33, 0.15, 0.42)
]

var _embank_cols_t1: Array[Color] = [
	Color(0.26, 0.36, 0.48, 0.92),
	Color(0.33, 0.45, 0.58, 0.92),
	Color(0.09, 0.15, 0.24, 0.92),
	Color(0.70, 0.90, 1.0, 0.34)
]

var _embank_cols_t2: Array[Color] = [
	Color(0.18, 0.11, 0.14, 0.94),
	Color(0.25, 0.15, 0.18, 0.94),
	Color(0.07, 0.03, 0.04, 0.95),
	Color(0.92, 0.34, 0.10, 0.32)
]

func _get_curb_stone_colors() -> Array[Color]:
	if chapter_tier == 1:
		return _curb_cols_t1
	elif chapter_tier == 2:
		return _curb_cols_t2
	return _curb_cols_t0

func _get_embankment_colors() -> Array[Color]:
	if chapter_tier == 1:
		return _embank_cols_t1
	elif chapter_tier == 2:
		return _embank_cols_t2
	return _embank_cols_t0

func _draw_road_front_embankment_h(x0: float, x1: float, y_top: float, riser_h: float, cull_r: Rect2, salt: int) -> void:
	if y_top + riser_h + 7.0 < cull_r.position.y or y_top > cull_r.end.y or x1 <= x0:
		return
	var cx0: float = maxf(x0, cull_r.position.x - 40.0)
	var cx1: float = minf(x1, cull_r.end.x + 40.0)
	if cx1 <= cx0:
		return
	draw_rect(Rect2(cx0, y_top + riser_h, cx1 - cx0, 6.0), Color(0.0, 0.0, 0.0, 0.24))
	draw_rect(Rect2(cx0, y_top + riser_h, cx1 - cx0, 2.8), Color(0.0, 0.0, 0.0, 0.18))
	var ecols: Array[Color] = _get_embankment_colors()
	var step_w: float = 32.0
	var start_idx: int = maxi(0, int(floor((cx0 - x0) / step_w)))
	var end_idx: int = mini(int(ceil((x1 - x0) / step_w)), int(ceil((cx1 - x0) / step_w)) + 1)
	for bi in range(start_idx, end_idx):
		var bx: float = x0 + float(bi) * step_w
		var bw: float = minf(step_w, x1 - bx)
		if bw <= 1.0:
			continue
		var h_val: float = _det_hash(bi + int(x0), int(y_top), salt)
		var c_fill: Color = ecols[0].lerp(ecols[1], h_val)
		draw_rect(Rect2(bx, y_top, bw, riser_h), c_fill)
		draw_rect(Rect2(bx, y_top + riser_h - 2.4, bw, 2.4), ecols[3])
		draw_line(Vector2(bx, y_top), Vector2(bx, y_top + riser_h), ecols[2], 1.5)
		if h_val > 0.56 and bw > 8.0:
			var split_y: float = y_top + riser_h * 0.52
			draw_line(Vector2(bx + 1.0, split_y), Vector2(bx + bw - 1.0, split_y), Color(ecols[2].r, ecols[2].g, ecols[2].b, 0.55), 1.1)
	draw_line(Vector2(cx0, y_top + 0.8), Vector2(cx1, y_top + 0.8), ecols[2], 1.8)
	draw_line(Vector2(cx0, y_top + riser_h), Vector2(cx1, y_top + riser_h), ecols[2], 1.4)

func _draw_road_verge_clump(pt: Vector2, scale_mul: float, h_a: float, h_b: float) -> void:
	if chapter_tier == 0:
		var r_base: float = (5.8 + h_a * 2.4) * scale_mul
		_draw_world_ellipse(pt + Vector2(0.0, 1.8), r_base * 1.15, r_base * 1.15 * PERSP_Y, Color(0.06, 0.14, 0.06, 0.34))
		_draw_world_ellipse(pt, r_base, r_base * PERSP_Y, Color(0.16, 0.44, 0.20, 0.86))
		_draw_world_ellipse(pt + Vector2(3.4 * scale_mul, -1.2 * scale_mul), r_base * 0.76, r_base * 0.76 * PERSP_Y, Color(0.28, 0.66, 0.28, 0.84))
		_draw_world_ellipse(pt + Vector2(-2.5 * scale_mul, 0.6 * scale_mul), r_base * 0.60, r_base * 0.60 * PERSP_Y, Color(0.56, 0.86, 0.36, 0.78))
		if h_b > 0.58:
			_draw_world_ellipse(pt + Vector2(1.2 * scale_mul, -1.8 * scale_mul), 2.1 * scale_mul, 1.6 * scale_mul, Color(1.0, 0.92, 0.44, 0.88))
	elif chapter_tier == 1:
		var r_snow: float = (6.4 + h_a * 2.4) * scale_mul
		_draw_world_ellipse(pt + Vector2(0.0, 1.6), r_snow * 1.12, r_snow * 1.12 * PERSP_Y, Color(0.10, 0.22, 0.36, 0.32))
		_draw_world_ellipse(pt, r_snow, r_snow * PERSP_Y, Color(0.64, 0.86, 0.98, 0.86))
		_draw_world_ellipse(pt + Vector2(-1.4 * scale_mul, -1.0 * scale_mul), r_snow * 0.72, r_snow * 0.72 * PERSP_Y, Color(0.90, 0.98, 1.0, 0.90))
		if h_b > 0.42:
			_draw_world_diamond(pt + Vector2(3.8 * scale_mul, -1.4 * scale_mul), 3.2 * scale_mul, Color(0.76, 0.96, 1.0, 0.88), Color(0.20, 0.50, 0.74, 0.72), 1.0, h_a * 1.7)
	else:
		var r_rock: float = (5.6 + h_a * 2.2) * scale_mul
		var glow_t: float = 0.5 + 0.5 * sin(_pulse_t * 3.2 + h_a * 6.28)
		_draw_world_ellipse(pt + Vector2(0.0, 1.8), r_rock * 1.15, r_rock * 1.15 * PERSP_Y, Color(0.04, 0.01, 0.01, 0.46))
		_draw_world_ellipse(pt, r_rock, r_rock * PERSP_Y, Color(0.17, 0.10, 0.12, 0.94))
		_draw_world_ellipse(pt + Vector2(2.8 * scale_mul, -1.0 * scale_mul), r_rock * 0.68, r_rock * 0.68 * PERSP_Y, Color(0.28, 0.17, 0.19, 0.92))
		draw_line(pt + Vector2(-3.2 * scale_mul, 0.8 * scale_mul), pt + Vector2(2.6 * scale_mul, -0.6 * scale_mul), Color(1.0, 0.44, 0.12, 0.54 + 0.34 * glow_t), 1.5)

func _draw_outer_corner_rounded(cp: Vector2, dir_x: float, dir_y: float, hw: float, cb_w: float, riser_h: float, road_tex: Texture2D, curb_col: Color, inner_tint: Color, trim_col: Color, cull_r: Rect2, salt: int) -> void:
	var htw: float = hw + cb_w
	var bound_r: Rect2 = Rect2(cp.x - htw - 14.0, cp.y - htw - 14.0, (htw + 14.0) * 2.0, (htw + 20.0) * 2.0)
	if not bound_r.intersects(cull_r):
		return
	var a0: float = 0.0
	var a1: float = PI * 0.5
	if dir_x < 0.0 and dir_y < 0.0:
		a0 = PI
		a1 = PI * 1.5
	elif dir_x > 0.0 and dir_y < 0.0:
		a0 = PI * 1.5
		a1 = TAU
	elif dir_x < 0.0 and dir_y > 0.0:
		a0 = PI * 0.5
		a1 = PI

	var segs: int = 6
	if dir_y > 0.0:
		var ecols: Array[Color] = _get_embankment_colors()
		for si in range(segs):
			var t0: float = float(si) / float(segs)
			var t1: float = float(si + 1) / float(segs)
			var ang0: float = lerpf(a0, a1, t0)
			var ang1: float = lerpf(a0, a1, t1)
			var p0: Vector2 = cp + Vector2(cos(ang0), sin(ang0)) * htw
			var p1: Vector2 = cp + Vector2(cos(ang1), sin(ang1)) * htw
			_scratch_quad[0] = p0 + Vector2(0.0, riser_h)
			_scratch_quad[1] = p1 + Vector2(0.0, riser_h)
			_scratch_quad[2] = p1 + Vector2(0.0, riser_h + 6.0)
			_scratch_quad[3] = p0 + Vector2(0.0, riser_h + 6.0)
			draw_colored_polygon(_scratch_quad, Color(0.0, 0.0, 0.0, 0.24))
			var h_e: float = _det_hash(si + int(cp.x), int(cp.y), salt + 3)
			var c_riser: Color = ecols[0].lerp(ecols[1], h_e)
			_scratch_quad[0] = p0
			_scratch_quad[1] = p1
			_scratch_quad[2] = p1 + Vector2(0.0, riser_h)
			_scratch_quad[3] = p0 + Vector2(0.0, riser_h)
			draw_colored_polygon(_scratch_quad, c_riser)
			_scratch_quad[0] = p0 + Vector2(0.0, riser_h - 2.4)
			_scratch_quad[1] = p1 + Vector2(0.0, riser_h - 2.4)
			_scratch_quad[2] = p1 + Vector2(0.0, riser_h)
			_scratch_quad[3] = p0 + Vector2(0.0, riser_h)
			draw_colored_polygon(_scratch_quad, ecols[3])
			draw_line(p0, p0 + Vector2(0.0, riser_h), ecols[2], 1.4)
			draw_line(p0 + Vector2(0.0, 0.8), p1 + Vector2(0.0, 0.8), ecols[2], 1.6)
			draw_line(p0 + Vector2(0.0, riser_h), p1 + Vector2(0.0, riser_h), ecols[2], 1.4)
	else:
		draw_arc(cp, htw + 2.0, a0, a1, 10, Color(0.0, 0.0, 0.0, 0.20), 4.0)

	var fan_steps: int = 10
	if _scratch_fan_curb.size() != fan_steps + 2:
		_scratch_fan_curb.resize(fan_steps + 2)
		_scratch_fan_road.resize(fan_steps + 2)
		_scratch_fan_uvs.resize(fan_steps + 2)
	_scratch_fan_curb[0] = cp
	_scratch_fan_road[0] = cp
	_scratch_fan_uvs[0] = Vector2(0.5, 0.5)
	for fi in range(fan_steps + 1):
		var ang_f: float = lerpf(a0, a1, float(fi) / float(fan_steps))
		var dv: Vector2 = Vector2(cos(ang_f), sin(ang_f))
		_scratch_fan_curb[fi + 1] = cp + dv * htw
		_scratch_fan_road[fi + 1] = cp + dv * hw
		_scratch_fan_uvs[fi + 1] = Vector2(0.5 + dv.x * 0.28, 0.5 + dv.y * 0.28)
	draw_colored_polygon(_scratch_fan_curb, curb_col)
	if road_tex != null:
		draw_colored_polygon(_scratch_fan_road, inner_tint, _scratch_fan_uvs, road_tex)
	else:
		draw_colored_polygon(_scratch_fan_road, inner_tint)

	var ccols: Array[Color] = _get_curb_stone_colors()
	for ci in range(segs):
		var ca0: float = lerpf(a0, a1, float(ci) / float(segs))
		var ca1: float = lerpf(a0, a1, float(ci + 1) / float(segs))
		var in0: Vector2 = cp + Vector2(cos(ca0), sin(ca0)) * hw
		var in1: Vector2 = cp + Vector2(cos(ca1), sin(ca1)) * hw
		var out0: Vector2 = cp + Vector2(cos(ca0), sin(ca0)) * htw
		var out1: Vector2 = cp + Vector2(cos(ca1), sin(ca1)) * htw
		var h_c: float = _det_hash(ci + int(cp.x), int(cp.y), salt + 11)
		_scratch_quad[0] = in0
		_scratch_quad[1] = out0
		_scratch_quad[2] = out1
		_scratch_quad[3] = in1
		draw_colored_polygon(_scratch_quad, ccols[0].lerp(ccols[1], h_c))
		draw_line(in0.lerp(out0, 0.25), in1.lerp(out1, 0.25), ccols[2], 1.2)
		draw_line(in0, out0, ccols[3], 1.4)
	draw_arc(cp, htw, a0, a1, 12, trim_col, 1.8)

func _draw_inner_corner_apron(ic: Vector2, dx: float, dy: float, cut: float, riser_h: float, trim_col: Color, cull_r: Rect2, salt: int) -> void:
	var bound_r: Rect2 = Rect2(ic.x - cut - 8.0, ic.y - cut - 8.0, (cut + 8.0) * 2.0, (cut + 18.0) * 2.0)
	if not bound_r.intersects(cull_r):
		return
	var p_h: Vector2 = ic + Vector2(dx * cut, 0.0)
	var p_v: Vector2 = ic + Vector2(0.0, dy * cut)
	if dy > 0.0:
		var ecols: Array[Color] = _get_embankment_colors()
		_scratch_quad[0] = p_h + Vector2(0.0, riser_h)
		_scratch_quad[1] = p_v + Vector2(0.0, riser_h)
		_scratch_quad[2] = p_v + Vector2(0.0, riser_h + 6.0)
		_scratch_quad[3] = p_h + Vector2(0.0, riser_h + 6.0)
		draw_colored_polygon(_scratch_quad, Color(0.0, 0.0, 0.0, 0.22))
		_scratch_quad[0] = p_h
		_scratch_quad[1] = p_v
		_scratch_quad[2] = p_v + Vector2(0.0, riser_h)
		_scratch_quad[3] = p_h + Vector2(0.0, riser_h)
		draw_colored_polygon(_scratch_quad, ecols[0].lerp(ecols[1], 0.35))
		draw_line(p_h + Vector2(0.0, riser_h), p_v + Vector2(0.0, riser_h), ecols[2], 1.4)
		var mid_p: Vector2 = (p_h + p_v) * 0.5
		draw_line(mid_p, mid_p + Vector2(0.0, riser_h), ecols[2], 1.3)
	var ccols: Array[Color] = _get_curb_stone_colors()
	_scratch_tri[0] = ic
	_scratch_tri[1] = p_h
	_scratch_tri[2] = p_v
	draw_colored_polygon(_scratch_tri, ccols[0].lerp(ccols[1], 0.45))
	draw_line(p_h, p_v, ccols[3], 1.6)
	draw_line(p_h, p_v, trim_col, 1.5)
	var verge_pt: Vector2 = (p_h + p_v) * 0.5 + Vector2(dx * 3.0, dy * (riser_h + 2.0 if dy > 0.0 else 3.0))
	var h_a: float = _det_hash(int(ic.x), int(ic.y), salt + 5)
	var h_b: float = _det_hash(int(ic.x), int(ic.y), salt + 19)
	_draw_road_verge_clump(verge_pt, 0.92, h_a, h_b)

func _draw_road_corner_slab(cp: Vector2, hw: float, rw: float, road_tex: Texture2D, inner_tint: Color, cull_r: Rect2, dir_x: float = -1.0, dir_y: float = -1.0) -> void:
	var cr: Rect2 = Rect2(cp.x - hw - 12.0, cp.y - hw - 12.0, rw + 24.0, rw + 28.0)
	if not cr.intersects(cull_r):
		return
	var p_rx: float = hw * 0.78
	var p_ry: float = p_rx * 0.76
	var plaza_fill: Color = Color(inner_tint.r, inner_tint.g, inner_tint.b, 0.34).lightened(0.14)
	if road_tex == null:
		plaza_fill = inner_tint.lightened(0.08)
	_draw_world_ellipse(cp, p_rx, p_ry, plaza_fill)
	var ring_c: Color = Color(0.96, 0.82, 0.40, 0.38) if chapter_tier == 0 else (Color(0.78, 0.94, 1.0, 0.42) if chapter_tier == 1 else Color(0.96, 0.50, 0.22, 0.36))
	_draw_world_ellipse_arc(cp, p_rx, p_ry, ring_c, 1.6, 24)
	_draw_world_ellipse_arc(cp, p_rx * 0.62, p_ry * 0.62, Color(0.16, 0.11, 0.06, 0.28), 1.2, 18)
	_draw_world_diamond(cp, 5.2, Color(0.95, 0.78, 0.32, 0.48), Color(0.16, 0.10, 0.05, 0.58), 1.2)

	var out_ang: float = atan2(dir_y, dir_x)
	var h_a: float = _det_hash(int(cp.x), int(cp.y), 29)
	var h_b: float = _det_hash(int(cp.x), int(cp.y), 37)
	var r_verge: float = hw + 6.5
	var y_drop: float = 9.5 if dir_y > 0.0 else 0.0
	var v_pt1: Vector2 = cp + Vector2(cos(out_ang - 0.36) * r_verge, sin(out_ang - 0.36) * r_verge + y_drop * maxf(0.0, sin(out_ang - 0.36)))
	var v_pt2: Vector2 = cp + Vector2(cos(out_ang + 0.38) * r_verge, sin(out_ang + 0.38) * r_verge + y_drop * maxf(0.0, sin(out_ang + 0.38)))
	_draw_road_verge_clump(v_pt1, 1.05, h_a, h_b)
	if h_a > 0.28:
		_draw_road_verge_clump(v_pt2, 0.88, h_b, h_a)

func _draw_curb_stones_h(x0: float, x1: float, y_pos: float, curb_h: float, cull_r: Rect2, salt: int) -> void:
	if y_pos + curb_h < cull_r.position.y or y_pos > cull_r.end.y or x1 <= x0:
		return
	var cols: Array[Color] = _get_curb_stone_colors()
	var step_w: float = 36.0
	var start_idx: int = maxi(0, int(floor((cull_r.position.x - x0) / step_w)))
	var end_idx: int = mini(int(ceil((x1 - x0) / step_w)), int(ceil((cull_r.end.x - x0) / step_w)) + 1)
	for bi in range(start_idx, end_idx):
		var bx: float = x0 + float(bi) * step_w
		var bw: float = minf(step_w, x1 - bx)
		if bw <= 1.0:
			continue
		var h_val: float = _det_hash(bi + int(x0), int(y_pos), salt)
		var c_fill: Color = cols[0].lerp(cols[1], h_val)
		draw_rect(Rect2(bx, y_pos, bw, curb_h), c_fill)
		draw_line(Vector2(bx + 1.0, y_pos + 1.0), Vector2(bx + bw - 1.0, y_pos + 1.0), cols[2], 1.2)
		draw_line(Vector2(bx, y_pos), Vector2(bx, y_pos + curb_h), cols[3], 1.4)

func _draw_curb_stones_v(x_pos: float, y0: float, y1: float, curb_w: float, cull_r: Rect2, salt: int) -> void:
	if x_pos + curb_w < cull_r.position.x or x_pos > cull_r.end.x or y1 <= y0:
		return
	var cols: Array[Color] = _get_curb_stone_colors()
	var step_h: float = 36.0
	var start_idx: int = maxi(0, int(floor((cull_r.position.y - y0) / step_h)))
	var end_idx: int = mini(int(ceil((y1 - y0) / step_h)), int(ceil((cull_r.end.y - y0) / step_h)) + 1)
	for bi in range(start_idx, end_idx):
		var by: float = y0 + float(bi) * step_h
		var bh: float = minf(step_h, y1 - by)
		if bh <= 1.0:
			continue
		var h_val: float = _det_hash(int(x_pos), bi + int(y0), salt)
		var c_fill: Color = cols[0].lerp(cols[1], h_val)
		draw_rect(Rect2(x_pos, by, curb_w, bh), c_fill)
		draw_line(Vector2(x_pos + 1.0, by + 1.0), Vector2(x_pos + 1.0, by + bh - 1.0), cols[2], 1.2)
		draw_line(Vector2(x_pos, by), Vector2(x_pos + curb_w, by), cols[3], 1.4)

func _draw_road_biome_details(strip_r: Rect2, horizontal: bool, cull_r: Rect2, salt: int) -> void:
	if not strip_r.intersects(cull_r):
		return
	var step_len: float = 54.0
	var total_len: float = strip_r.size.x if horizontal else strip_r.size.y
	if total_len <= 12.0:
		return
	var start_coord: float = strip_r.position.x if horizontal else strip_r.position.y
	var cull_min: float = cull_r.position.x if horizontal else cull_r.position.y
	var cull_max: float = cull_r.end.x if horizontal else cull_r.end.y
	var i0: int = maxi(0, int(floor((cull_min - start_coord) / step_len)))
	var i1: int = mini(int(floor(total_len / step_len)), int(ceil((cull_max - start_coord) / step_len)))
	for si in range(i0, i1):
		var h_a: float = _det_hash(si + int(strip_r.position.x), int(strip_r.position.y), salt)
		var h_b: float = _det_hash(si + int(strip_r.position.x), int(strip_r.position.y), salt + 31)
		var along: float = (float(si) + 0.22 + h_a * 0.56) * step_len
		if along >= total_len - 8.0:
			continue
		var across: float = 10.0 + h_b * maxf(6.0, (strip_r.size.y if horizontal else strip_r.size.x) - 20.0)
		var cob_pt: Vector2 = Vector2(strip_r.position.x + along, strip_r.position.y + across) if horizontal else Vector2(strip_r.position.x + across, strip_r.position.y + along)
		if h_a > 0.30:
			var cob_col: Color = Color(0.92, 0.86, 0.70, 0.20) if chapter_tier == 0 else (Color(0.82, 0.95, 1.0, 0.24) if chapter_tier == 1 else Color(0.46, 0.30, 0.26, 0.26))
			var cob_rim: Color = Color(0.20, 0.15, 0.09, 0.24) if chapter_tier != 1 else Color(0.18, 0.34, 0.50, 0.25)
			var cob_rx: float = 7.5 + h_b * 3.5
			var cob_ry: float = cob_rx * PERSP_Y
			_draw_world_ellipse(cob_pt, cob_rx, cob_ry, cob_col)
			_draw_world_ellipse_arc(cob_pt, cob_rx, cob_ry, cob_rim, 1.1, 16)
			if biome_quality == 2 and cam_zoom >= 0.55:
				var cob_hi: Color = Color(1.0, 0.96, 0.84, 0.24) if chapter_tier == 0 else (Color(0.92, 0.99, 1.0, 0.28) if chapter_tier == 1 else Color(0.82, 0.56, 0.42, 0.22))
				var hl_a: Vector2 = cob_pt + Vector2(-cob_rx * 0.62, -cob_ry * 0.48)
				var hl_b: Vector2 = cob_pt + Vector2(cob_rx * 0.28, -cob_ry * 0.72)
				draw_line(hl_a, hl_b, cob_hi, 1.1, true)
				if si % 3 == 0:
					var wear_col: Color = Color(0.18, 0.12, 0.06, 0.10) if chapter_tier != 1 else Color(0.16, 0.30, 0.46, 0.11)
					for lane_i in range(2):
						var lane_f: float = 0.36 if lane_i == 0 else 0.64
						if horizontal:
							var wy_l: float = strip_r.position.y + strip_r.size.y * lane_f
							draw_line(Vector2(strip_r.position.x + along - 8.0, wy_l), Vector2(strip_r.position.x + along + 8.0, wy_l), wear_col, 1.4, true)
						else:
							var wx_l: float = strip_r.position.x + strip_r.size.x * lane_f
							draw_line(Vector2(wx_l, strip_r.position.y + along - 8.0), Vector2(wx_l, strip_r.position.y + along + 8.0), wear_col, 1.4, true)
		if h_b > 0.42:
			var on_high_edge: bool = (si % 2 == 0)
			var edge_pt: Vector2 = Vector2.ZERO
			if horizontal:
				edge_pt = Vector2(strip_r.position.x + along, strip_r.position.y + (1.5 if on_high_edge else strip_r.size.y - 1.5))
			else:
				edge_pt = Vector2(strip_r.position.x + (1.5 if on_high_edge else strip_r.size.x - 1.5), strip_r.position.y + along)
			if chapter_tier == 2 and h_a < 0.52:
				var glow_t: float = 0.5 + 0.5 * sin(_pulse_t * 3.4 + h_a * 6.28)
				var dir_in: Vector2 = (Vector2(0.0, 1.0 if on_high_edge else -1.0) if horizontal else Vector2(1.0 if on_high_edge else -1.0, 0.0))
				var lat: Vector2 = Vector2(-dir_in.y, dir_in.x)
				var p_mid: Vector2 = edge_pt + dir_in * 6.5 + lat * ((h_a - 0.5) * 7.0)
				var p_tip: Vector2 = edge_pt + dir_in * 13.0 + lat * ((h_b - 0.5) * 9.0)
				draw_line(edge_pt, p_mid, Color(0.14, 0.04, 0.02, 0.88), 3.4)
				draw_line(p_mid, p_tip, Color(0.14, 0.04, 0.02, 0.82), 2.4)
				draw_line(edge_pt, p_mid, Color(1.0, 0.42, 0.10, 0.62 + 0.32 * glow_t), 2.0)
				draw_line(p_mid, p_tip, Color(1.0, 0.82, 0.26, 0.54 + 0.36 * glow_t), 1.2)
			else:
				_draw_road_verge_clump(edge_pt, 0.84, h_a, h_b)

func _draw_textured_road_rect(r_world: Rect2, road_tex: Texture2D, curb_col: Color, inner_tint: Color, cull_r: Rect2) -> void:
	var tl: Vector2 = r_world.position
	var br: Vector2 = r_world.end
	var rw: float = 46.0
	var hw: float = rw * 0.5
	var cb_w: float = 6.0
	var htw: float = hw + cb_w
	var riser_h: float = 9.0
	var outer_r: Rect2 = Rect2(tl.x - htw, tl.y - htw, (br.x - tl.x) + htw * 2.0, (br.y - tl.y) + htw * 2.0)
	if not outer_r.grow(24.0).intersects(cull_r):
		return
	var inner_hole: Rect2 = Rect2(tl.x + htw, tl.y + htw, maxf(0.0, (br.x - tl.x) - htw * 2.0), maxf(0.0, (br.y - tl.y) - htw * 2.0))
	var trim_col: Color = Color(0.76, 0.94, 1.0, 0.38) if chapter_tier == 1 else (Color(1.0, 0.54, 0.20, 0.36) if chapter_tier == 2 else Color(0.96, 0.80, 0.34, 0.38))

	draw_rect(Rect2(tl.x, outer_r.position.y - 3.5, maxf(0.0, br.x - tl.x), 4.0), Color(0.0, 0.0, 0.0, 0.18))
	draw_rect(Rect2(outer_r.position.x - 4.0, tl.y, 4.5, maxf(0.0, br.y - tl.y)), Color(0.0, 0.0, 0.0, 0.20))
	draw_rect(Rect2(outer_r.end.x - 0.5, tl.y, 4.5, maxf(0.0, br.y - tl.y)), Color(0.0, 0.0, 0.0, 0.20))
	if inner_hole.size.x > 12.0 and inner_hole.size.y > 12.0:
		draw_rect(Rect2(inner_hole.position.x, inner_hole.end.y - 4.0, inner_hole.size.x, 4.0), Color(0.0, 0.0, 0.0, 0.18))
		draw_rect(Rect2(inner_hole.position.x, inner_hole.position.y, 4.0, inner_hole.size.y), Color(0.0, 0.0, 0.0, 0.18))
		draw_rect(Rect2(inner_hole.end.x - 4.0, inner_hole.position.y, 4.0, inner_hole.size.y), Color(0.0, 0.0, 0.0, 0.18))

	_draw_road_front_embankment_h(tl.x, br.x, outer_r.end.y, riser_h, cull_r, 83)
	var inner_cut: float = 16.0 if (inner_hole.size.x > 64.0 and inner_hole.size.y > 64.0) else 0.0
	if inner_hole.size.x > 12.0 and inner_hole.size.y > 12.0:
		_draw_road_front_embankment_h(inner_hole.position.x + inner_cut, inner_hole.end.x - inner_cut, inner_hole.position.y, riser_h, cull_r, 81)

	draw_rect(Rect2(tl.x, outer_r.position.y, maxf(0.0, br.x - tl.x), htw * 2.0), curb_col)
	draw_rect(Rect2(tl.x, br.y - htw, maxf(0.0, br.x - tl.x), htw * 2.0), curb_col)
	draw_rect(Rect2(outer_r.position.x, tl.y, htw * 2.0, maxf(0.0, br.y - tl.y)), curb_col)
	draw_rect(Rect2(br.x - htw, tl.y, htw * 2.0, maxf(0.0, br.y - tl.y)), curb_col)

	_draw_outer_corner_rounded(tl, -1.0, -1.0, hw, cb_w, riser_h, road_tex, curb_col, inner_tint, trim_col, cull_r, 101)
	_draw_outer_corner_rounded(Vector2(br.x, tl.y), 1.0, -1.0, hw, cb_w, riser_h, road_tex, curb_col, inner_tint, trim_col, cull_r, 107)
	_draw_outer_corner_rounded(br, 1.0, 1.0, hw, cb_w, riser_h, road_tex, curb_col, inner_tint, trim_col, cull_r, 113)
	_draw_outer_corner_rounded(Vector2(tl.x, br.y), -1.0, 1.0, hw, cb_w, riser_h, road_tex, curb_col, inner_tint, trim_col, cull_r, 119)

	var top_strip: Rect2 = Rect2(tl.x, tl.y - hw, maxf(0.0, br.x - tl.x), rw)
	var bot_strip: Rect2 = Rect2(tl.x, br.y - hw, maxf(0.0, br.x - tl.x), rw)
	var lft_strip: Rect2 = Rect2(tl.x - hw, tl.y, rw, maxf(0.0, br.y - tl.y))
	var rgt_strip: Rect2 = Rect2(br.x - hw, tl.y, rw, maxf(0.0, br.y - tl.y))

	_draw_tiled_road_strip(top_strip, road_tex, inner_tint, true)
	_draw_tiled_road_strip(bot_strip, road_tex, inner_tint, true)
	_draw_tiled_road_strip(lft_strip, road_tex, inner_tint, false)
	_draw_tiled_road_strip(rgt_strip, road_tex, inner_tint, false)

	_draw_curb_stones_h(tl.x, br.x, outer_r.position.y, cb_w, cull_r, 3)
	_draw_curb_stones_h(tl.x, br.x, outer_r.end.y - cb_w, cb_w, cull_r, 5)
	_draw_curb_stones_h(inner_hole.position.x, inner_hole.end.x, tl.y + hw, cb_w, cull_r, 7)
	_draw_curb_stones_h(inner_hole.position.x, inner_hole.end.x, br.y - hw - cb_w, cb_w, cull_r, 9)

	_draw_curb_stones_v(outer_r.position.x, tl.y, br.y, cb_w, cull_r, 13)
	_draw_curb_stones_v(outer_r.end.x - cb_w, tl.y, br.y, cb_w, cull_r, 15)
	_draw_curb_stones_v(tl.x + hw, inner_hole.position.y, inner_hole.end.y, cb_w, cull_r, 19)
	_draw_curb_stones_v(br.x - hw - cb_w, inner_hole.position.y, inner_hole.end.y, cb_w, cull_r, 21)

	if inner_cut > 0.0:
		_draw_inner_corner_apron(inner_hole.position, 1.0, 1.0, inner_cut, riser_h, trim_col, cull_r, 131)
		_draw_inner_corner_apron(Vector2(inner_hole.end.x, inner_hole.position.y), -1.0, 1.0, inner_cut, riser_h, trim_col, cull_r, 137)
		_draw_inner_corner_apron(inner_hole.end, -1.0, -1.0, inner_cut, riser_h, trim_col, cull_r, 143)
		_draw_inner_corner_apron(Vector2(inner_hole.position.x, inner_hole.end.y), 1.0, -1.0, inner_cut, riser_h, trim_col, cull_r, 149)

	_draw_road_corner_slab(tl, hw, rw, road_tex, inner_tint, cull_r, -1.0, -1.0)
	_draw_road_corner_slab(Vector2(br.x, tl.y), hw, rw, road_tex, inner_tint, cull_r, 1.0, -1.0)
	_draw_road_corner_slab(br, hw, rw, road_tex, inner_tint, cull_r, 1.0, 1.0)
	_draw_road_corner_slab(Vector2(tl.x, br.y), hw, rw, road_tex, inner_tint, cull_r, -1.0, 1.0)

	var strip_in_top: Rect2 = Rect2(tl.x + hw, tl.y - hw, maxf(0.0, (br.x - tl.x) - rw), rw)
	var strip_in_bot: Rect2 = Rect2(tl.x + hw, br.y - hw, maxf(0.0, (br.x - tl.x) - rw), rw)
	var strip_in_lft: Rect2 = Rect2(tl.x - hw, tl.y + hw, rw, maxf(0.0, (br.y - tl.y) - rw))
	var strip_in_rgt: Rect2 = Rect2(br.x - hw, tl.y + hw, rw, maxf(0.0, (br.y - tl.y) - rw))
	_draw_road_biome_details(strip_in_top, true, cull_r, 41)
	_draw_road_biome_details(strip_in_bot, true, cull_r, 43)
	_draw_road_biome_details(strip_in_lft, false, cull_r, 47)
	_draw_road_biome_details(strip_in_rgt, false, cull_r, 53)

	var shim_t: float = (0.5 + 0.5 * sin(_pulse_t * 2.1)) if (biome_quality > 0 and cam_zoom >= 0.45) else 0.0
	var dyn_trim: Color = Color(1.0, 0.94, 0.72, 0.28 + 0.12 * shim_t) if chapter_tier == 0 else (Color(0.76, 0.94, 1.0, 0.34 + 0.18 * shim_t) if chapter_tier == 1 else Color(1.0, 0.54, 0.20, 0.36 + 0.14 * shim_t))
	draw_line(Vector2(tl.x, outer_r.position.y), Vector2(br.x, outer_r.position.y), dyn_trim, 1.8)
	draw_line(Vector2(tl.x, outer_r.end.y), Vector2(br.x, outer_r.end.y), dyn_trim, 1.8)
	if biome_quality > 0 and cam_zoom >= 0.45:
		if chapter_tier == 2:
			draw_rect(Rect2(tl.x, outer_r.end.y + riser_h, maxf(0.0, br.x - tl.x), 3.5), Color(1.0, 0.36, 0.08, 0.10 + 0.08 * shim_t))
		elif chapter_tier == 1:
			for gi in range(3):
				var gx: float = lerpf(tl.x + 48.0, br.x - 48.0, (float(gi) + 0.5) / 3.0)
				var gp: float = 0.5 + 0.5 * sin(_pulse_t * 2.8 + float(gi) * 2.1)
				if gp > 0.55 and cull_r.has_point(Vector2(gx, outer_r.position.y)):
					_draw_world_diamond(Vector2(gx, outer_r.position.y), 2.5 * gp, Color(0.88, 0.98, 1.0, 0.72 * gp), Color(0.18, 0.42, 0.62, 0.5 * gp), 1.0, 0.0)
	draw_line(Vector2(outer_r.position.x, tl.y), Vector2(outer_r.position.x, br.y), dyn_trim, 1.8)
	draw_line(Vector2(outer_r.end.x, tl.y), Vector2(outer_r.end.x, br.y), dyn_trim if chapter_tier == 2 else trim_col, 1.8)
	if inner_hole.size.x > inner_cut * 2.0 and inner_hole.size.y > inner_cut * 2.0:
		draw_line(Vector2(inner_hole.position.x + inner_cut, inner_hole.position.y), Vector2(inner_hole.end.x - inner_cut, inner_hole.position.y), trim_col, 1.6)
		draw_line(Vector2(inner_hole.position.x + inner_cut, inner_hole.end.y), Vector2(inner_hole.end.x - inner_cut, inner_hole.end.y), trim_col, 1.6)
		draw_line(Vector2(inner_hole.position.x, inner_hole.position.y + inner_cut), Vector2(inner_hole.position.x, inner_hole.end.y - inner_cut), trim_col, 1.6)
		draw_line(Vector2(inner_hole.end.x, inner_hole.position.y + inner_cut), Vector2(inner_hole.end.x, inner_hole.end.y - inner_cut), trim_col, 1.6)

func _draw_bridge_causeway(b_world: Rect2, road_tex: Texture2D, curb_col: Color, inner_tint: Color, cull_r: Rect2) -> void:
	var rs: Rect2 = b_world
	if not rs.grow(24.0).intersects(cull_r):
		return
	var hw: float = rs.size.y * 0.5
	var cb_w: float = 6.0
	var riser_h: float = 10.0
	var cx0: float = rs.position.x + hw
	var cx1: float = rs.end.x - hw
	if cx1 > cx0 + 8.0:
		draw_rect(Rect2(cx0, rs.position.y - cb_w - 3.5, cx1 - cx0, 4.0), Color(0.0, 0.0, 0.0, 0.20))
		_draw_road_front_embankment_h(cx0 + cb_w, cx1 - cb_w, rs.end.y + cb_w, riser_h, cull_r, 69)
		var arch_span: float = (cx1 - cb_w) - (cx0 + cb_w)
		if arch_span > 80.0:
			for ai in range(2):
				var ax: float = (cx0 + cb_w) + arch_span * (0.32 + float(ai) * 0.36)
				var arch_fill: Color = Color(0.04, 0.03, 0.03, 0.62)
				var arch_rim: Color = Color(0.86, 0.72, 0.38, 0.30)
				if chapter_tier == 1:
					arch_fill = Color(0.05, 0.14, 0.24, 0.64)
					arch_rim = Color(0.72, 0.94, 1.0, 0.44)
				elif chapter_tier == 2:
					var lp_a: float = 0.5 + 0.5 * sin(_pulse_t * 2.8 + float(ai) * 1.9)
					arch_fill = Color(0.28 + 0.14 * lp_a, 0.07 + 0.05 * lp_a, 0.03, 0.72)
					arch_rim = Color(1.0, 0.52, 0.16, 0.44 + 0.22 * lp_a)
				var arch_c: Vector2 = Vector2(ax, rs.end.y + cb_w + riser_h - 1.5)
				_draw_world_ellipse(arch_c, 14.0, 5.2, arch_fill)
				_draw_world_ellipse_arc(arch_c, 14.0, 5.2, arch_rim, 1.4, 14, PI, TAU)
				if biome_quality >= 1 and cam_zoom >= 0.48:
					var cv_ph: float = fposmod(_pulse_t * (0.55 if chapter_tier == 1 else 0.72) + float(ai) * 0.47, 1.0)
					var cv_a: float = sin(cv_ph * PI)
					if chapter_tier == 0:
						var cv_y: float = arch_c.y + 1.4 + cv_ph * 5.2
						var cv_w: float = 9.0 * (1.0 - cv_ph * 0.35)
						draw_line(Vector2(ax - cv_w, cv_y), Vector2(ax + cv_w, cv_y), Color(0.72, 0.94, 0.88, 0.34 * cv_a), 1.3)
					elif chapter_tier == 1:
						var fm_x: float = ax + sin(_pulse_t * 1.4 + float(ai) * 2.1) * 5.0
						_draw_world_ellipse(Vector2(fm_x, arch_c.y + 1.8 - cv_ph * 3.0), 7.5 + cv_ph * 4.5, 2.4, Color(0.82, 0.96, 1.0, 0.24 * cv_a))
					else:
						var em_p: Vector2 = Vector2(ax + sin(_pulse_t * 3.1 + float(ai) * 2.5) * 6.5, arch_c.y + 1.5 - cv_ph * 9.5)
						draw_circle(em_p, 1.9 * (1.0 - cv_ph * 0.4), Color(1.0, 0.64, 0.18, 0.68 * cv_a))
		draw_rect(Rect2(cx0, rs.position.y - cb_w, cx1 - cx0, rs.size.y + cb_w * 2.0), curb_col)
	_draw_tiled_road_strip(rs, road_tex, inner_tint.lightened(0.05), true)
	if cx1 > cx0 + 8.0:
		_draw_curb_stones_h(cx0, cx1, rs.position.y - cb_w, cb_w, cull_r, 61)
		_draw_curb_stones_h(cx0, cx1, rs.end.y, cb_w, cull_r, 67)
		var trim_b: Color = Color(1.0, 0.84, 0.34, 0.52)
		draw_line(Vector2(cx0 + cb_w, rs.position.y - cb_w), Vector2(cx1 - cb_w, rs.position.y - cb_w), trim_b, 1.8)
		draw_line(Vector2(cx0 + cb_w, rs.end.y + cb_w), Vector2(cx1 - cb_w, rs.end.y + cb_w), trim_b, 1.8)
		var l_core: Color = Color(0.64, 0.94, 1.0) if chapter_tier == 1 else (Color(1.0, 0.54, 0.18) if chapter_tier == 2 else Color(1.0, 0.86, 0.42))
		var l_posts: Array[Vector2] = [
			Vector2(cx0 + cb_w, rs.position.y - cb_w * 0.5),
			Vector2(cx1 - cb_w, rs.position.y - cb_w * 0.5),
			Vector2(cx0 + cb_w, rs.end.y + cb_w * 0.5),
			Vector2(cx1 - cb_w, rs.end.y + cb_w * 0.5)
		]
		for li_b in range(4):
			var lp_pt: Vector2 = l_posts[li_b]
			_draw_world_diamond(lp_pt, 3.6, Color(0.96, 0.82, 0.36, 0.75), Color(0.14, 0.08, 0.04, 0.82), 1.1)
			if cam_zoom >= 0.45:
				var flk_b: float = 0.82 + 0.18 * sin(_pulse_t * 4.4 + float(li_b) * 1.7)
				_draw_world_ellipse(lp_pt + Vector2(0.0, 2.5), 11.0, 11.0 * PERSP_Y, Color(l_core.r, l_core.g, l_core.b, 0.16 * flk_b))
				draw_line(lp_pt, lp_pt + Vector2(0.0, -10.5), Color(0.16, 0.09, 0.04, 0.92), 3.0)
				draw_line(lp_pt, lp_pt + Vector2(0.0, -10.5), Color(0.46, 0.30, 0.16, 0.95), 1.5)
				_draw_world_diamond(lp_pt + Vector2(0.0, -11.5), 3.1 * flk_b, Color(l_core.r, l_core.g, l_core.b, 0.94), Color(0.14, 0.08, 0.03, 0.88), 1.0)
	var j_l: Vector2 = Vector2(rs.position.x, rs.position.y + hw)
	var j_r: Vector2 = Vector2(rs.end.x, rs.position.y + hw)
	_draw_world_ellipse_arc(j_l, hw * 0.72, hw * 0.72 * PERSP_Y, Color(0.96, 0.82, 0.38, 0.34), 1.5, 20)
	_draw_world_ellipse_arc(j_r, hw * 0.72, hw * 0.72 * PERSP_Y, Color(0.96, 0.82, 0.38, 0.34), 1.5, 20)
	_draw_road_biome_details(Rect2(cx0, rs.position.y, maxf(0.0, cx1 - cx0), rs.size.y), true, cull_r, 71)

func _portal_loop_idx(ppos: Vector2) -> int:
	for lp_i in range(loops.size()):
		if not loops[lp_i].is_empty() and (loops[lp_i][0] as Vector2).distance_squared_to(ppos) < 3600.0:
			return lp_i
	return 0

func _portal_queue_state(lp_idx: int) -> int:
	var state: int = 0
	for sp_q in spawn_queue:
		if clampi(int(sp_q.get("loop", 0)), 0, maxi(0, loops.size() - 1)) == lp_idx:
			if bool(sp_q.get("boss", false)):
				return 2
			state = 1
	return state

func _draw_prop_ground(pkind: String, ppos: Vector2) -> void:
	if pkind == "portal":
		var p_main: Color = Color(0.28, 0.96, 0.58)
		var p_hi: Color = Color(0.72, 1.0, 0.84)
		if chapter_tier == 1:
			p_main = Color(0.36, 0.86, 1.0)
			p_hi = Color(0.82, 0.97, 1.0)
		elif chapter_tier == 2:
			p_main = Color(1.0, 0.38, 0.14)
			p_hi = Color(1.0, 0.84, 0.30)
		var pulse_a: float = 0.5 + 0.5 * sin(_pulse_t * 3.2 + ppos.x * 0.01)
		var ground_c: Vector2 = ppos + Vector2(0.0, 17.0)
		var ward := frost_gate if frost_gate >= 0 else _frost_portal
		if ward >= 0 and loops[ward][0].is_equal_approx(ppos):
			p_main = Color("40d7ff")
			p_hi = Color("ecfcff")
			var ward_active: bool = (_frost_portal >= 0 and ward == _frost_portal)
			var radius := 56.0 + pulse_a * (4.5 if ward_active else 2.5)
			_draw_world_ellipse_arc(ground_c, radius, radius * PERSP_Y, Color(0.05, 0.16, 0.30, 0.82), 5.0, 44)
			_draw_world_ellipse_arc(ground_c, radius, radius * PERSP_Y, p_main, 2.7, 44)
			if ward_active:
				_draw_world_ellipse(ground_c, 50.0, 50.0 * PERSP_Y, Color(0.45, 0.92, 1.0, 0.14 + 0.08 * pulse_a))
			for i in 6:
				var a := i * TAU / 6.0 - _pulse_t * 0.52
				var ice := ground_c + Vector2(cos(a), sin(a) * PERSP_Y) * radius
				_draw_world_diamond(ice, 6.8, p_hi, Color("165092"), 1.7, a)
			for mi_f in range(4):
				var mf_ph: float = fposmod(_pulse_t * (0.62 if ward_active else 0.34) + float(mi_f) * 0.25, 1.0)
				var mf_r: float = lerpf(34.0, 68.0 if ward_active else 58.0, mf_ph)
				var mf_a: float = sin(mf_ph * PI) * (0.18 if ward_active else 0.10)
				_draw_world_ellipse(ground_c, mf_r, mf_r * PERSP_Y, Color(0.72, 0.96, 1.0, mf_a))
			if ward_active:
				for wi_a in range(3):
					var wa0: float = _pulse_t * 1.25 + float(wi_a) * (TAU / 3.0)
					_draw_world_ellipse_arc(ground_c, radius * 0.78, radius * 0.78 * PERSP_Y, Color(0.88, 0.99, 1.0, 0.76), 1.8, 12, wa0, wa0 + 0.72)
				var fw_lp: int = _portal_loop_idx(ppos)
				if fw_lp < loops.size() and loops[fw_lp].size() >= 2:
					var fw_dir: Vector2 = ((loops[fw_lp][1] as Vector2) - (loops[fw_lp][0] as Vector2)).normalized()
					for fw_i in range(3):
						var fw_d: float = 52.0 + float(fw_i) * 24.0
						var fw_r: float = 20.0 - float(fw_i) * 3.5
						var fw_c: Vector2 = ground_c + Vector2(fw_dir.x * fw_d, fw_dir.y * fw_d * PERSP_Y)
						_draw_world_ellipse(fw_c, fw_r, fw_r * PERSP_Y, Color(0.62, 0.94, 1.0, 0.24 - float(fw_i) * 0.05))
						if fw_i < 2:
							_draw_world_diamond(fw_c + Vector2(0.0, -3.0), 3.2, Color(0.88, 0.99, 1.0, 0.86), Color(0.08, 0.24, 0.42, 0.80), 1.0, _pulse_t * 1.6 + float(fw_i))
		var rx_outer: float = 47.0 + 4.0 * pulse_a
		_draw_world_ellipse(ground_c, rx_outer * 1.48, rx_outer * 1.48 * PERSP_Y, Color(p_main.r, p_main.g, p_main.b, 0.07 + 0.04 * pulse_a))
		_draw_world_ellipse(ground_c, rx_outer, rx_outer * PERSP_Y, Color(p_main.r, p_main.g, p_main.b, 0.15 + 0.08 * pulse_a))
		_draw_world_ellipse(ground_c, 32.0, 32.0 * PERSP_Y, Color(0.0, 0.0, 0.0, 0.36))
		_draw_world_ellipse_arc(ground_c, 45.0, 45.0 * PERSP_Y, Color(p_main.r, p_main.g, p_main.b, 0.52 + 0.22 * pulse_a), 2.2, 40)
		_draw_world_ellipse_arc(ground_c, 33.0, 33.0 * PERSP_Y, Color(p_hi.r, p_hi.g, p_hi.b, 0.62), 1.6, 32)
		var lp_idx: int = _portal_loop_idx(ppos)
		var q_state: int = _portal_queue_state(lp_idx)
		var active_spawn: bool = q_state > 0
		var spin_spd: float = 2.45 if q_state == 2 else (2.15 if active_spawn else 1.15)
		var seg_col: Color = Color(1.0, 0.48, 0.26, 0.90) if q_state == 2 else Color(p_hi.r, p_hi.g, p_hi.b, 0.86 if active_spawn else 0.78)
		for seg_i in range(4):
			var a_start: float = _pulse_t * spin_spd + float(seg_i) * (PI * 0.5)
			_draw_world_ellipse_arc(ground_c, 39.0, 39.0 * PERSP_Y, seg_col, 2.4 if q_state == 2 else (2.2 if active_spawn else 2.0), 12, a_start, a_start + 0.62)
			var orb_a: float = -_pulse_t * (1.65 if q_state == 2 else (1.45 if active_spawn else 0.85)) + float(seg_i) * (PI * 0.5)
			var r_pt: Vector2 = ground_c + Vector2(cos(orb_a) * 45.0, sin(orb_a) * 45.0 * PERSP_Y)
			_draw_world_diamond(r_pt, 4.4 if q_state == 2 else 4.0, Color(1.0, 0.72, 0.34) if q_state == 2 else p_hi, Color(0.10, 0.06, 0.04, 0.85), 1.2, orb_a)
		if active_spawn and lp_idx < loops.size() and loops[lp_idx].size() >= 2:
			var e_dir: Vector2 = ((loops[lp_idx][1] as Vector2) - (loops[lp_idx][0] as Vector2)).normalized()
			var e_perp: Vector2 = Vector2(-e_dir.y, e_dir.x)
			var ch_col: Color = Color(1.0, 0.50, 0.24) if q_state == 2 else p_hi
			for ch_i in range(2):
				var ch_d: float = 54.0 + float(ch_i) * 12.0 + 4.0 * sin(_pulse_t * 6.0 - float(ch_i) * 1.4)
				var ch_c: Vector2 = ground_c + Vector2(e_dir.x * ch_d, e_dir.y * ch_d * PERSP_Y)
				var ch_l: Vector2 = ch_c - Vector2(e_dir.x * 6.0 - e_perp.x * 6.5, (e_dir.y * 6.0 - e_perp.y * 6.5) * PERSP_Y)
				var ch_r: Vector2 = ch_c - Vector2(e_dir.x * 6.0 + e_perp.x * 6.5, (e_dir.y * 6.0 + e_perp.y * 6.5) * PERSP_Y)
				var ch_a: float = 0.55 + 0.35 * (0.5 + 0.5 * sin(_pulse_t * 6.0 - float(ch_i) * 1.4))
				draw_line(ch_l, ch_c, Color(0.12, 0.06, 0.02, 0.80 * ch_a), 3.6, true)
				draw_line(ch_r, ch_c, Color(0.12, 0.06, 0.02, 0.80 * ch_a), 3.6, true)
				draw_line(ch_l, ch_c, Color(ch_col.r, ch_col.g, ch_col.b, ch_a), 1.8, true)
				draw_line(ch_r, ch_c, Color(ch_col.r, ch_col.g, ch_col.b, ch_a), 1.8, true)
		if not in_wave and not vault_mode:
			var next_boss_wave: bool = ((wave + 1) % 5 == 0)
			var boss_lp: int = 2 if (chapter_tier == 2 and loops.size() >= 3) else 0
			var is_boss_gate: bool = next_boss_wave and (lp_idx == boss_lp)
			var is_creep_gate: bool = (lp_idx < 2) if chapter_tier == 2 else true
			if is_boss_gate or is_creep_gate:
				var tele_c: Color = Color(1.0, 0.34, 0.22, 0.72 + 0.22 * pulse_a) if is_boss_gate else Color(1.0, 0.88, 0.36, 0.58 + 0.20 * pulse_a)
				var sweep_frac: float = clampf(1.0 - auto_wave_delay / 0.85, 0.25, 1.0) if auto_wave else (0.55 + 0.35 * pulse_a)
				_draw_world_ellipse_arc(ground_c, 51.5, 51.5 * PERSP_Y, Color(0.14, 0.06, 0.02, 0.76), 4.4 if is_boss_gate else 3.4, 32, -PI * 0.5, -PI * 0.5 + TAU * sweep_frac)
				_draw_world_ellipse_arc(ground_c, 51.5, 51.5 * PERSP_Y, tele_c, 2.5 if is_boss_gate else 1.8, 32, -PI * 0.5, -PI * 0.5 + TAU * sweep_frac)
	elif pkind == "torch":
		var flk: float = 0.5 + 0.32 * sin(_pulse_t * 7.4 + ppos.x * 0.07) + 0.18 * cos(_pulse_t * 13.1 + ppos.y * 0.05)
		_draw_world_ellipse(ppos + Vector2(2.5, 14.0), 15.5, 15.5 * PERSP_Y, Color(0.0, 0.0, 0.0, 0.38))
		var light_rx: float = 36.0 + 4.5 * flk
		_draw_world_ellipse(ppos + Vector2(0.0, 11.5), light_rx, light_rx * PERSP_Y, Color(1.0, 0.64, 0.16, 0.13 + 0.06 * flk))
	else:
		var sh_off: Vector2 = Vector2(3.5, 16.0) if pkind == "pine" else Vector2(2.5, 13.5)
		var sh_rx: float = 21.0 if pkind == "pine" else 19.0
		var sh_ry: float = sh_rx * PERSP_Y
		_draw_world_ellipse(ppos + sh_off, sh_rx, sh_ry, Color(0.0, 0.0, 0.0, 0.24))
		_draw_world_ellipse(ppos + sh_off * 0.88, sh_rx * 0.68, sh_ry * 0.68, Color(0.0, 0.0, 0.0, 0.32))

func _draw_prop_upright(pkind: String, ppos: Vector2) -> void:
	if pkind == "portal":
		var p_main: Color = Color(0.28, 0.96, 0.58)
		var p_hi: Color = Color(0.72, 1.0, 0.84)
		if chapter_tier == 1:
			p_main = Color(0.36, 0.86, 1.0)
			p_hi = Color(0.82, 0.97, 1.0)
		elif chapter_tier == 2:
			p_main = Color(1.0, 0.38, 0.14)
			p_hi = Color(1.0, 0.84, 0.30)
		var lp_u: int = _portal_loop_idx(ppos)
		var p_flash: float = _portal_flash[lp_u] if (lp_u >= 0 and lp_u < _portal_flash.size()) else 0.0
		var ward_u := frost_gate if frost_gate >= 0 else _frost_portal
		var is_ward_u: bool = (ward_u >= 0 and ward_u < loops.size() and loops[ward_u][0].is_equal_approx(ppos))
		if is_ward_u:
			p_main = Color("40d7ff")
			p_hi = Color("ecfcff")
		var veil_p: float = 0.5 + 0.5 * sin(_pulse_t * 3.8 + ppos.x * 0.01)
		var veil_c: Vector2 = ppos + Vector2(0.0, -4.0)
		_draw_world_ellipse(veil_c, 15.0 + 2.0 * veil_p + 4.0 * p_flash, 22.0 + 3.0 * p_flash, Color(p_main.r, p_main.g, p_main.b, 0.24 + 0.14 * veil_p + 0.34 * p_flash))
		_draw_world_ellipse(veil_c, 7.5 + 3.0 * p_flash, 15.0 + 3.5 * p_flash, Color(p_hi.r, p_hi.g, p_hi.b, 0.30 + 0.45 * p_flash))
		var arch_lift: float = p_flash * 2.5
		draw_texture_rect_region(RELIQUARY, Rect2(ppos - Vector2(37.0, 43.0 + arch_lift), Vector2(74.0, 74.0 + arch_lift)), _relic_tile(chapter_tier, 6))
		if p_flash > 0.05:
			_draw_world_ellipse_arc(ppos + Vector2(0.0, 14.0), lerpf(28.0, 54.0, 1.0 - p_flash), lerpf(28.0, 54.0, 1.0 - p_flash) * PERSP_Y, Color(p_hi.r, p_hi.g, p_hi.b, 0.78 * p_flash), 2.4, 24)
		if is_ward_u:
			_draw_world_ellipse(ppos + Vector2(-28.0, 14.0), 11.0, 11.0 * PERSP_Y, Color(0.10, 0.34, 0.56, 0.28))
			_draw_world_ellipse(ppos + Vector2(28.0, 14.0), 11.0, 11.0 * PERSP_Y, Color(0.10, 0.34, 0.56, 0.28))
			var sh_pulse: float = 0.84 + 0.16 * sin(_pulse_t * (5.4 if _frost_portal >= 0 else 3.6))
			_draw_ice_crystal_shard(ppos + Vector2(-28.0, 12.0), 0.78, -0.26, sh_pulse)
			_draw_ice_crystal_shard(ppos + Vector2(28.0, 12.0), 0.78, 0.26, sh_pulse)
			draw_arc(ppos + Vector2(0.0, -6.0), 34.0, PI * 1.12, PI * 1.88, 18, Color(0.54, 0.94, 1.0, 0.65), 2.2)
			draw_circle(ppos + Vector2(0.0, -40.0), 8.5 + 2.0 * sin(_pulse_t * 4.0), Color(0.54, 0.94, 1.0, 0.26))
			_draw_world_diamond(ppos + Vector2(0.0, -40.0), 5.4, p_hi, Color(0.08, 0.24, 0.44, 0.95), 1.4, _pulse_t * (1.8 if _frost_portal >= 0 else 0.5))
		if in_wave:
			var u_q_state: int = _portal_queue_state(_portal_loop_idx(ppos))
			if u_q_state > 0:
				var ks_p: float = 0.72 + 0.28 * sin(_pulse_t * 6.2)
				var ks_col: Color = Color(1.0, 0.56, 0.26, 0.96) if u_q_state == 2 else Color(p_hi.r, p_hi.g, p_hi.b, 0.92)
				_draw_world_diamond(ppos + Vector2(0.0, -40.0), (5.0 if u_q_state == 2 else 4.2) + 1.2 * ks_p, ks_col, Color(0.10, 0.05, 0.03, 0.90), 1.2, _pulse_t * 2.2)
		for mi in range(6):
			var m_phase: float = fposmod(_pulse_t * 0.55 + float(mi) * 0.167 + ppos.y * 0.003, 1.0)
			var m_ang: float = _pulse_t * 1.3 + float(mi) * (TAU / 6.0)
			var m_rad: float = lerpf(26.0, 11.0, m_phase)
			var m_pos: Vector2 = ppos + Vector2(cos(m_ang) * m_rad, 12.0 - m_phase * 48.0 + sin(m_ang) * (m_rad * PERSP_Y * 0.32))
			var m_alpha: float = sin(m_phase * PI)
			draw_circle(m_pos, 4.2, Color(p_main.r, p_main.g, p_main.b, 0.34 * m_alpha))
			draw_circle(m_pos, 2.9, Color(0.10, 0.05, 0.03, 0.62 * m_alpha))
			draw_circle(m_pos, 2.0, Color(p_hi.r, p_hi.g, p_hi.b, 0.92 * m_alpha))
	elif pkind == "torch":
		var flk: float = 0.5 + 0.32 * sin(_pulse_t * 7.4 + ppos.x * 0.07) + 0.18 * cos(_pulse_t * 13.1 + ppos.y * 0.05)
		var torch := _get_tex("res://assets/maps/props/prop_torch.png")
		_draw_tex_keep_aspect(torch, ppos, 50.0, false, Color.WHITE, 0.55)
		var flame_c: Vector2 = ppos + Vector2(0.0, -14.5)
		draw_circle(flame_c, 26.0 + 4.5 * flk, Color(1.0, 0.52, 0.10, 0.15 + 0.07 * flk))
		draw_circle(flame_c, 14.5 + 2.5 * flk, Color(1.0, 0.78, 0.24, 0.24 + 0.08 * flk))
		draw_circle(flame_c, 6.0 + 1.2 * flk, Color(1.0, 0.95, 0.62, 0.42))
		for ei in range(2):
			var ep: float = fposmod(_pulse_t * 0.9 + float(ei) * 0.5 + ppos.x * 0.01, 1.0)
			var e_pt: Vector2 = flame_c + Vector2(sin(_pulse_t * 4.0 + float(ei) * 2.1) * 5.0, -ep * 18.0)
			draw_circle(e_pt, 1.6, Color(1.0, 0.86, 0.34, (1.0 - ep) * 0.80))
	else:
		draw_texture_rect_region(RELIQUARY, Rect2(ppos - Vector2(27,29), Vector2(54,54)), _relic_tile(chapter_tier, 7))

func _draw_tactical_range_compass(spos: Vector2, rng_show: float, is_mythic_or_vip: bool) -> void:
	# Target checks use screen-plane world distances, not sprite foreshortening.
	var gpos: Vector2 = spos
	var ry: float = rng_show
	var fill_c: Color = Color(0.56, 0.92, 0.98, 0.09) if is_mythic_or_vip else Color(0.42, 0.88, 1.0, 0.088)
	var rim_a: float = 0.68 + 0.14 * sin(_pulse_t * 3.0)
	var rim_c: Color = Color(1.0, 0.88, 0.36, rim_a) if is_mythic_or_vip else Color(0.56, 0.94, 1.0, rim_a)
	var inner_c: Color = Color(0.56, 0.94, 1.0, 0.32) if is_mythic_or_vip else Color(1.0, 0.86, 0.36, 0.30)
	_draw_world_ellipse(gpos, rng_show, ry, fill_c)
	_draw_world_ellipse_arc(gpos, rng_show, ry, Color(0.05, 0.10, 0.14, 0.42), 4.4, 72)
	_draw_world_ellipse_arc(gpos, rng_show, ry, rim_c, 2.2, 72)
	if rng_show > 40.0:
		var in_rx: float = rng_show - 8.5
		_draw_world_ellipse_arc(gpos, in_rx, in_rx, inner_c, 1.4, 64)
	if rng_show >= 110.0:
		var mid_r: float = rng_show * 0.5
		_draw_world_ellipse_arc(gpos, mid_r, mid_r, Color(rim_c.r, rim_c.g, rim_c.b, 0.18), 1.2, 48)
		for mp_i in range(4):
			var mp_a: float = float(mp_i) * (PI * 0.5)
			draw_circle(gpos + Vector2(cos(mp_a) * mid_r, sin(mp_a) * mid_r), 2.2, Color(1.0, 0.90, 0.42, 0.48))
	for ti in range(12):
		var t_ang: float = float(ti) * (TAU / 12.0)
		var ca: float = cos(t_ang)
		var sa: float = sin(t_ang)
		var is_major: bool = (ti % 3 == 0)
		var tick_len: float = 12.0 if is_major else 7.0
		var r_in: float = maxf(4.0, rng_show - tick_len)
		var p_out: Vector2 = gpos + Vector2(ca * rng_show, sa * ry)
		var p_in: Vector2 = gpos + Vector2(ca * r_in, sa * r_in)
		draw_line(p_out, p_in, Color(0.06, 0.09, 0.12, 0.65), 3.4 if is_major else 2.4)
		draw_line(p_out, p_in, Color(1.0, 0.90, 0.38, 0.90) if is_major else rim_c, 2.0 if is_major else 1.4)
	for ci in range(4):
		var c_ang: float = _pulse_t * 0.42 + float(ci) * (PI * 0.5)
		var c_pt: Vector2 = gpos + Vector2(cos(c_ang) * rng_show, sin(c_ang) * ry)
		var tan_ang: float = atan2(cos(c_ang), -sin(c_ang))
		_draw_world_diamond(c_pt, 5.8, Color(1.0, 0.88, 0.32), Color(0.14, 0.07, 0.02, 0.95), 1.6, tan_ang)
		draw_circle(c_pt, 1.6, Color(1.0, 0.98, 0.82))

func _draw_pad_special_halos(plinth_c: Vector2, is_vip: bool, is_econ: bool, build_pulse: float) -> void:
	if is_econ:
		var ec_rx: float = 36.5
		var ec_ry: float = ec_rx * PERSP_Y
		_draw_world_ellipse(plinth_c, ec_rx + 1.5, (ec_rx + 1.5) * PERSP_Y, Color(1.0, 0.72, 0.14, 0.13 + 0.05 * build_pulse))
		_draw_world_ellipse_arc(plinth_c + Vector2(0.0, 2.5), ec_rx, ec_ry, Color(0.14, 0.07, 0.02, 0.60), 3.6, 32)
		_draw_world_ellipse_arc(plinth_c, ec_rx, ec_ry, Color(0.96, 0.72, 0.18, 0.66), 2.0, 32)
		_draw_world_ellipse_arc(plinth_c + Vector2(0.0, -0.8), ec_rx - 1.2, (ec_rx - 1.2) * PERSP_Y, Color(1.0, 0.97, 0.76, 0.42 + 0.18 * build_pulse), 1.4, 16, PI * 1.05, PI * 1.72)
		var ec_sh_t: float = fposmod(_pulse_t * 0.22 + plinth_c.x * 0.0027 + plinth_c.y * 0.0019, 1.0)
		if ec_sh_t < 0.28:
			var ec_sh_u: float = ec_sh_t / 0.28
			var ec_sh_a: float = lerpf(PI * 1.08, PI * 1.88, ec_sh_u)
			var ec_sh_pt: Vector2 = plinth_c + Vector2(cos(ec_sh_a) * ec_rx, sin(ec_sh_a) * ec_ry)
			_draw_world_diamond(ec_sh_pt, 3.8 * sin(ec_sh_u * PI), Color(1.0, 0.99, 0.86, 0.92), Color(0.20, 0.10, 0.02, 0.72), 1.0, ec_sh_a)
		for ri in range(4):
			var r_a: float = -_pulse_t * 0.55 + float(ri) * (PI * 0.5) + 0.35
			var coin_pt: Vector2 = plinth_c + Vector2(cos(r_a) * ec_rx, sin(r_a) * ec_ry)
			draw_circle(coin_pt, 3.8, Color(0.16, 0.08, 0.02, 0.90))
			draw_circle(coin_pt, 2.6, Color(1.0, 0.82, 0.22, 0.95))
			draw_circle(coin_pt + Vector2(-0.6, -0.6), 0.9, Color(1.0, 0.97, 0.75))
	if is_vip:
		var vip_rx: float = 34.0
		var vip_ry: float = vip_rx * PERSP_Y
		_draw_world_ellipse(plinth_c, vip_rx + 2.0, (vip_rx + 2.0) * PERSP_Y, Color(1.0, 0.86, 0.26, 0.18 + 0.08 * build_pulse))
		_draw_world_ellipse_arc(plinth_c + Vector2(0.0, 2.5), vip_rx, vip_ry, Color(0.14, 0.07, 0.02, 0.60), 3.6, 32)
		_draw_world_ellipse_arc(plinth_c, vip_rx, vip_ry, Color(1.0, 0.88, 0.34, 0.78), 2.2, 32)
		_draw_world_ellipse_arc(plinth_c + Vector2(0.0, -0.8), vip_rx - 1.2, (vip_rx - 1.2) * PERSP_Y, Color(1.0, 0.97, 0.76, 0.46 + 0.18 * build_pulse), 1.4, 16, PI * 1.05, PI * 1.72)
		var vip_sh_t: float = fposmod(_pulse_t * 0.22 + plinth_c.x * 0.0027 + plinth_c.y * 0.0019 + 0.35, 1.0)
		if vip_sh_t < 0.28:
			var vip_sh_u: float = vip_sh_t / 0.28
			var vip_sh_a: float = lerpf(PI * 1.08, PI * 1.88, vip_sh_u)
			var vip_sh_pt: Vector2 = plinth_c + Vector2(cos(vip_sh_a) * vip_rx, sin(vip_sh_a) * vip_ry)
			_draw_world_diamond(vip_sh_pt, 3.8 * sin(vip_sh_u * PI), Color(1.0, 0.99, 0.86, 0.92), Color(0.20, 0.10, 0.02, 0.72), 1.0, vip_sh_a)
		for si in range(8):
			var s_a: float = _pulse_t * 0.62 + float(si) * (TAU / 8.0)
			var ray_pt: Vector2 = plinth_c + Vector2(cos(s_a) * (vip_rx + 1.0), sin(s_a) * ((vip_rx + 1.0) * PERSP_Y))
			var ray_r: float = 3.8 if (si % 2 == 0) else 2.6
			_draw_world_diamond(ray_pt, ray_r, Color(1.0, 0.90, 0.36, 0.92), Color(0.24, 0.12, 0.02, 0.82), 1.1, s_a)

func _get_pad_badge_text(pi: int, p: Dictionary) -> String:
	var is_mythic: bool = str(p["mythic_id"]) != ""
	var lv: int = int(p["level"])
	var star_lv: int = int(p["star_lv"])
	var key: int = (lv << 10) | (star_lv << 2) | (1 if is_mythic else 0)
	if pi >= 0 and pi < _pad_badge_keys.size() and _pad_badge_keys[pi] == key:
		return _pad_badge_cache[pi]
	var badge: String = ""
	if is_mythic:
		badge = ("★+%d" % star_lv) if star_lv > 0 else "★M"
	else:
		badge = "Lv.%d" % lv
		if star_lv > 0:
			badge += "★%d" % star_lv
	if pi >= 0:
		if _pad_badge_keys.size() < pads.size():
			_pad_badge_keys.resize(pads.size())
			_pad_badge_keys.fill(-1)
			_pad_badge_cache.resize(pads.size())
			_pad_badge_cache.fill("")
		if pi < _pad_badge_keys.size():
			_pad_badge_keys[pi] = key
			_pad_badge_cache[pi] = badge
	return badge

func _draw_tower_pedestal_signboard(font: Font, spt: Vector2, p: Dictionary, pi: int = -1) -> void:
	if font == null:
		return
	var tid: String = str(p["tower_id"])
	var mid: String = str(p["mythic_id"])
	var is_mythic: bool = mid != ""
	var star_lv: int = int(p["star_lv"])
	var br: String = str(p["branch"])
	var badge: String = _get_pad_badge_text(pi, p)
	var has_gem: bool = is_mythic or (br != "")
	var gem_pad: float = 10.0 if has_gem else 0.0
	var bw_pill: float = maxf(48.0 if is_mythic else 44.0, float(badge.length()) * 8.6 + 13.0 + gem_pad)
	var bh_pill: float = 20.0 if is_mythic else 19.0
	var pill_r: Rect2 = Rect2(spt.x - bw_pill * 0.5, spt.y + 16.0, bw_pill, bh_pill)

	if is_mythic:
		var wy: float = pill_r.position.y + 3.0
		draw_rect(Rect2(pill_r.position.x - 6.0, wy + 1.5, bw_pill + 12.0, bh_pill - 6.0), Color(0.10, 0.04, 0.02, 0.72))
		draw_rect(Rect2(pill_r.position.x - 6.0, wy, 6.0, bh_pill - 6.0), Color(0.62, 0.12, 0.16, 0.96))
		draw_rect(Rect2(pill_r.end.x, wy, 6.0, bh_pill - 6.0), Color(0.62, 0.12, 0.16, 0.96))
		draw_rect(Rect2(pill_r.position.x - 6.0, wy, 6.0, bh_pill - 6.0), Color(1.0, 0.84, 0.30, 0.95), false, 1.4)
		draw_rect(Rect2(pill_r.end.x, wy, 6.0, bh_pill - 6.0), Color(1.0, 0.84, 0.30, 0.95), false, 1.4)
		_draw_world_diamond(Vector2(pill_r.position.x - 6.5, pill_r.position.y + bh_pill * 0.5), 3.2, Color(1.0, 0.88, 0.34), Color(0.16, 0.06, 0.02, 0.95), 1.1)
		_draw_world_diamond(Vector2(pill_r.end.x + 6.5, pill_r.position.y + bh_pill * 0.5), 3.2, Color(1.0, 0.88, 0.34), Color(0.16, 0.06, 0.02, 0.95), 1.1)

	draw_rect(Rect2(pill_r.position + Vector2(0.0, 2.2), pill_r.size), Color(0.08, 0.04, 0.01, 0.76))
	var body_c: Color = Color(0.46, 0.09, 0.14, 0.97) if is_mythic else (Color(0.38, 0.28, 0.10, 0.97) if star_lv >= 20 else (Color(0.30, 0.13, 0.38, 0.97) if star_lv >= 15 else (Color(0.38, 0.14, 0.08, 0.97) if star_lv >= 10 else (Color(0.34, 0.19, 0.07, 0.96) if star_lv >= 5 else Color(0.28, 0.16, 0.08, 0.96)))))
	var sheen_c: Color = Color(0.84, 0.24, 0.28, 0.36) if is_mythic else (Color(1.0, 0.92, 0.62, 0.40) if star_lv >= 20 else (Color(0.76, 0.42, 0.94, 0.38) if star_lv >= 15 else (Color(0.86, 0.42, 0.18, 0.38) if star_lv >= 10 else Color(0.52, 0.33, 0.17, 0.36))))
	var frame_c: Color = Color(1.0, 0.84, 0.32, 0.98) if is_mythic else (Color(1.0, 0.96, 0.74, 0.99) if star_lv >= 20 else (Color(0.88, 0.50, 1.0, 0.98) if star_lv >= 15 else (Color(1.0, 0.54, 0.24, 0.98) if star_lv >= 10 else (Color(1.0, 0.86, 0.34, 0.97) if star_lv >= 5 else Color(0.92, 0.72, 0.26, 0.95)))))
	draw_rect(pill_r, body_c)
	draw_rect(Rect2(pill_r.position.x + 1.5, pill_r.position.y + 1.5, pill_r.size.x - 3.0, pill_r.size.y * 0.42), sheen_c)
	draw_rect(pill_r.grow(1.0), Color(0.12, 0.05, 0.02, 0.94), false, 1.4)
	draw_rect(pill_r, frame_c, false, 1.6)

	var r_in: float = 2.6
	var rivet_c: Color = Color(1.0, 0.88, 0.42, 0.95)
	draw_circle(pill_r.position + Vector2(r_in, r_in), 1.2, rivet_c)
	draw_circle(Vector2(pill_r.end.x - r_in, pill_r.position.y + r_in), 1.2, rivet_c)
	draw_circle(Vector2(pill_r.position.x + r_in, pill_r.end.y - r_in), 1.2, rivet_c)
	draw_circle(pill_r.end - Vector2(r_in, r_in), 1.2, rivet_c)

	if has_gem:
		var gem_pt: Vector2 = Vector2(pill_r.position.x + 8.0, pill_r.position.y + bh_pill * 0.5)
		if is_mythic:
			_draw_world_diamond(gem_pt, 3.8, Color(1.0, 0.88, 0.36), Color(0.14, 0.05, 0.02, 0.95), 1.2)
			draw_circle(gem_pt + Vector2(-0.6, -0.6), 1.0, Color(1.0, 0.99, 0.90))
		else:
			var gem_c: Color = _get_branch_gem_color(tid, br)
			draw_circle(gem_pt, 3.8, Color(0.12, 0.05, 0.02, 0.95))
			draw_circle(gem_pt, 2.7, gem_c)
			draw_circle(gem_pt + Vector2(-0.8, -0.8), 1.0, Color(1.0, 1.0, 0.94, 0.90))

	var txt_x: float = pill_r.position.x + (12.5 if has_gem else 3.0)
	var txt_w: float = maxf(18.0, bw_pill - (15.5 if has_gem else 6.0))
	var txt_y: float = pill_r.position.y + bh_pill - 4.5
	var txt_col: Color = Color(1.0, 0.95, 0.62) if is_mythic else Color(1.0, 0.92, 0.50)
	draw_string_outline(font, Vector2(txt_x, txt_y), badge, HORIZONTAL_ALIGNMENT_CENTER, txt_w, 13, 2, Color(0.14, 0.06, 0.02, 0.98))
	draw_string(font, Vector2(txt_x, txt_y), badge, HORIZONTAL_ALIGNMENT_CENTER, txt_w, 13, txt_col)

# Zero-alloc fusion readiness check for _draw(): 0 = none, 1 = partner ready, 2 = affordable.
func _get_fusion_ready_state(pad_idx: int) -> int:
	var p: Dictionary = pads[pad_idx]
	var tid: String = str(p["tower_id"])
	if tid == "" or str(p["mythic_id"]) != "" or int(p["level"]) < 5:
		return 0
	var ppos: Vector2 = p["pos"]
	var crown_mul: float = 0.85 if relics_owned.has("mythic_crown") else 1.0
	var state: int = 0
	for other_idx in range(pads.size()):
		if other_idx == pad_idx:
			continue
		var op: Dictionary = pads[other_idx]
		if str(op["tower_id"]) == "" or str(op["mythic_id"]) != "" or int(op["level"]) < 5:
			continue
		if ppos.distance_to(op["pos"]) > 275.0:
			continue
		var otid: String = str(op["tower_id"])
		for mid in GameData.MYTHIC_TOWERS:
			var m: Dictionary = GameData.MYTHIC_TOWERS[mid]
			var mp1: String = str(m["p1"])
			var mp2: String = str(m["p2"])
			if (mp1 == tid and mp2 == otid) or (mp2 == tid and mp1 == otid):
				var cost: int = int(round(float(int(m["cost"])) * crown_mul))
				if gold >= cost:
					return 2
				state = 1
	return state

# Cached per-pad readiness state: 0=none, 1=fusion_partner_wait, 2=fusion_affordable, 3=upgrade_affordable, 4=branch_wait.
func _ensure_pad_ready_cache() -> void:
	var has_crown: bool = relics_owned.has("mythic_crown")
	if not _pad_ready_dirty and _pad_ready_cache.size() == pads.size() and _pad_ready_cached_gold == gold and _pad_ready_cached_crown == has_crown:
		return
	_pad_ready_dirty = false
	_pad_ready_cached_gold = gold
	_pad_ready_cached_crown = has_crown
	_pad_ready_cache.resize(pads.size())
	_pad_ready_cache.fill(0)
	for pi in range(pads.size()):
		var p: Dictionary = pads[pi]
		if str(p["tower_id"]) == "" or int(p["ice_seal_hp"]) > 0 or str(p["mythic_id"]) != "":
			continue
		var lv: int = int(p["level"])
		if lv == 5:
			var f_state: int = _get_fusion_ready_state(pi)
			if f_state > 0:
				_pad_ready_cache[pi] = f_state
		elif lv == 4 and str(p["branch"]) == "":
			_pad_ready_cache[pi] = 4
		elif lv < 5 and gold >= get_upgrade_cost(pi):
			_pad_ready_cache[pi] = 3

func _draw_tower_ready_indicator(font: Font, pi: int, spt: Vector2, p: Dictionary, build_pulse: float) -> void:
	if font == null or int(p["ice_seal_hp"]) > 0 or str(p["mythic_id"]) != "":
		return
	var r_state: int = _pad_ready_cache[pi] if pi < _pad_ready_cache.size() else 0
	if r_state == 0:
		return
	var bob_y: float = sin(_pulse_t * 5.2 + float(pi) * 0.95) * 2.6
	if r_state == 1 or r_state == 2:
		var can_afford_fusion: bool = (r_state == 2)
		var f_pos: Vector2 = spt + Vector2(22.0, -35.0 + (bob_y if can_afford_fusion else 0.0))
		if can_afford_fusion:
			draw_circle(f_pos, 13.5 + 2.5 * build_pulse, Color(1.0, 0.36, 0.18, 0.28 + 0.14 * build_pulse))
			draw_circle(f_pos + Vector2(0.0, 1.8), 10.5, Color(0.08, 0.03, 0.01, 0.65))
			draw_circle(f_pos, 10.5, Color(0.14, 0.06, 0.02, 0.96))
			draw_circle(f_pos, 8.8, Color(0.68, 0.12, 0.18, 0.98))
			draw_arc(f_pos, 8.8, 0.0, TAU, 16 if biome_quality == 0 else 24, Color(1.0, 0.84, 0.28, 0.98), 1.8)
			draw_string_outline(font, Vector2(f_pos.x - 16.0, f_pos.y + 4.8), "❂", HORIZONTAL_ALIGNMENT_CENTER, 32.0, 13, 3, Color(0.14, 0.05, 0.02, 0.98))
			draw_string(font, Vector2(f_pos.x - 16.0, f_pos.y + 4.8), "❂", HORIZONTAL_ALIGNMENT_CENTER, 32.0, 13, Color(1.0, 0.93, 0.46))
		else:
			draw_circle(f_pos + Vector2(0.0, 1.4), 9.2, Color(0.08, 0.04, 0.02, 0.48))
			draw_circle(f_pos, 9.2, Color(0.18, 0.12, 0.08, 0.78))
			draw_circle(f_pos, 7.6, Color(0.42, 0.26, 0.14, 0.78))
			draw_arc(f_pos, 7.6, 0.0, TAU, 14 if biome_quality == 0 else 20, Color(0.84, 0.68, 0.38, 0.78), 1.3)
			draw_string_outline(font, Vector2(f_pos.x - 16.0, f_pos.y + 4.4), "❂", HORIZONTAL_ALIGNMENT_CENTER, 32.0, 12, 2, Color(0.12, 0.06, 0.02, 0.78))
			draw_string(font, Vector2(f_pos.x - 16.0, f_pos.y + 4.4), "❂", HORIZONTAL_ALIGNMENT_CENTER, 32.0, 12, Color(0.92, 0.80, 0.56, 0.82))
	elif r_state == 3 or r_state == 4:
		var u_pos: Vector2 = spt + Vector2(21.0, -33.0 + bob_y)
		var is_branch_wait: bool = (r_state == 4)
		draw_circle(u_pos, 11.5 + 1.8 * build_pulse, Color(0.45, 0.88, 1.0, 0.26) if is_branch_wait else Color(1.0, 0.86, 0.26, 0.26))
		draw_circle(u_pos + Vector2(0.0, 1.6), 9.4, Color(0.08, 0.03, 0.01, 0.62))
		draw_circle(u_pos, 9.4, Color(0.14, 0.06, 0.02, 0.96))
		draw_circle(u_pos, 7.8, Color(0.18, 0.48, 0.72, 0.98) if is_branch_wait else Color(0.22, 0.56, 0.26, 0.98))
		draw_arc(u_pos, 7.8, 0.0, TAU, 14 if biome_quality == 0 else 22, Color(1.0, 0.86, 0.30, 0.98), 1.6)
		draw_string_outline(font, Vector2(u_pos.x - 14.0, u_pos.y + 4.2), "▲", HORIZONTAL_ALIGNMENT_CENTER, 28.0, 11, 3, Color(0.12, 0.05, 0.02, 0.98))
		draw_string(font, Vector2(u_pos.x - 14.0, u_pos.y + 4.2), "▲", HORIZONTAL_ALIGNMENT_CENTER, 28.0, 11, Color(1.0, 0.94, 0.48))

func _draw_ice_sealed_shards(spt: Vector2, rem_t: float = 5.5) -> void:
	var melt_a: float = (0.62 + 0.38 * sin(_pulse_t * 16.0)) if rem_t <= 1.2 else 1.0
	_draw_ice_crystal_shard(spt + Vector2(-18.0, 4.0), 0.86, -0.46, melt_a)
	_draw_ice_crystal_shard(spt + Vector2(18.0, 4.0), 0.86, 0.46, melt_a)
	_draw_ice_crystal_shard(spt + Vector2(-9.5, -1.0), 1.02, -0.20, melt_a)
	_draw_ice_crystal_shard(spt + Vector2(9.5, -1.0), 1.02, 0.20, melt_a)
	_draw_ice_crystal_shard(spt + Vector2(0.0, -4.0), 1.18, 0.0, melt_a)
	draw_circle(spt + Vector2(0.0, -7.0), 24.0, Color(0.45, 0.90, 1.0, 0.22 * melt_a))

func _draw_ice_sealed_hud(font: Font, spt: Vector2, p: Dictionary) -> void:
	var ice_rem: float = clampf(float(p.get("ice_seal_timer", 5.5)), 0.0, 5.5)
	var ice_ratio: float = clampf(ice_rem / 5.5, 0.0, 1.0)
	var ib_w: float = 48.0
	var ib_h: float = 6.5
	var ib_x: float = spt.x - ib_w * 0.5
	var ib_y: float = spt.y - 45.0
	draw_rect(Rect2(ib_x - 2.0, ib_y - 1.0, ib_w + 4.0, ib_h + 4.0), Color(0.04, 0.08, 0.14, 0.55))
	draw_rect(Rect2(ib_x - 2.0, ib_y - 2.0, ib_w + 4.0, ib_h + 4.0), Color(0.08, 0.14, 0.24, 0.96))
	draw_rect(Rect2(ib_x, ib_y, ib_w, ib_h), Color(0.14, 0.26, 0.40, 0.92))
	draw_rect(Rect2(ib_x, ib_y, ib_w * ice_ratio, ib_h), Color(0.38, 0.90, 1.0, 0.98))
	draw_rect(Rect2(ib_x, ib_y, ib_w * ice_ratio, ib_h * 0.45), Color(0.92, 0.99, 1.0, 0.65))
	draw_rect(Rect2(ib_x - 2.0, ib_y - 2.0, ib_w + 4.0, ib_h + 4.0), Color(0.76, 0.96, 1.0, 0.85), false, 1.2)
	if font != null:
		var seal_lbl: String = "❄ " + I18n.t("ice_sealed_tap")
		draw_string_outline(font, Vector2(spt.x - 110.0, ib_y - 5.0), seal_lbl, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 13, 3, Color(0.06, 0.12, 0.22, 0.98))
		draw_string(font, Vector2(spt.x - 110.0, ib_y - 5.0), seal_lbl, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 13, Color(0.74, 0.97, 1.0))

# A snapshot never keeps the combat dictionary or a target UID alive. Evict
# the oldest ordinary silhouette first, even during an entire lane wipe.
func _leave_corpse(en: Dictionary) -> void:
	var boss: bool = en.boss
	if corpses.size() >= CORPSE_LIMIT:
		var oldest := 0
		while oldest < corpses.size() and corpses[oldest].boss:
			oldest += 1
		if oldest == corpses.size() and not boss:
			return
		corpses.remove_at(oldest if oldest < corpses.size() else 0)
	var span := _enemy_span(en)
	var meta: Dictionary = GameData.ENEMIES[en.id]
	var strip := str(meta.get("death_sprite", "")) if boss else ""
	corpses.append({
		"age": 0.0, "pos": en.pos, "start": _enemy_draw_position(en, span),
		"facing": en.facing, "span": span, "boss": boss, "elite": bool(en.get("elite", false)), "frame": int(en.anim_t) % 6,
		"strip": strip, "walk": meta.sprite, "color": SOUL_INK.get(en.id, Color("6cffe8"))
	})
	if boss:
		_death_shake_left = DEATH_SHAKE_TIME

func _age_corpses(dt: float) -> void:
	_death_shake_left = maxf(0.0, _death_shake_left - dt)
	for i in range(corpses.size() - 1, -1, -1):
		var c := corpses[i]
		c.age += dt
		if c.age >= CORPSE_TIME:
			corpses.remove_at(i)

# Draw offset in logical pixels, never a camera mutation. Suppress it while
# aiming, scrubbing the map or holding any pointer. Multiple hits never stack.
func _death_kick_pixels() -> Vector2:
	if _death_shake_left <= 0.0 or battle_paused_by_modal or bullet_time_active:
		return Vector2.ZERO
	if not _touches.is_empty() or _mouse_dragging or selected_pad >= 0:
		return Vector2.ZERO
	var strength := 0.5 * clampi(int(get("biome_quality")), 0, 2) if "biome_quality" in self else 1.0
	var t := 1.0 - _death_shake_left / DEATH_SHAKE_TIME
	return Vector2(cos(t * TAU * 2.0) * 1.6, sin(t * TAU * 2.5) * 2.1) * (1.0 - t) * strength

func _enemy_span(en: Dictionary) -> float:
	return 86.0 if en.boss else (62.0 if en.elite else 52.0)

func _cast_frame(en: Dictionary) -> int:
	var left: float = en.get("cast_anim_timer", 0.0)
	if left <= 0.0:
		return -1
	return clampi(floori((1.0 - left / BOSS_CAST_TIME) * 6.0 + 0.00001), 0, 5)

func _draw_cast_light(en: Dictionary, center: Vector2, span: float) -> float:
	# No extra threat circle: the existing seal clock is the only warning
	# for the ice mechanic. These short strokes stay near the silhouette.
	var left: float = en.get("cast_anim_timer", 0.0)
	var power := left / BOSS_CAST_TIME if left > 0.0 else clampf(1.0 - float(en.cast_cd) / 0.48, 0.0, 1.0)
	if power <= 0.0:
		return 0.0
	var ink: Color = SOUL_INK.get(en.id, Color("fff482"))
	var glow := power * (0.83 + 0.17 * cos(12.0 * power))
	draw_circle(center, span * (0.42 + glow * 0.16), Color(ink, glow * 0.25))
	for j in 6:
		var ray := Vector2.from_angle(TAU * float(j) / 6.0 + power * 0.5)
		var tip := center + ray * span * (0.62 - power * 0.09)
		draw_line(tip, tip - ray * (7.0 + glow * 14.0), Color(ink, glow * 0.95), 3.0, true)
		_draw_world_diamond(tip, 4.6 * glow, Color(Color.WHITE, glow))
	return glow

func _draw_corpses(cull: Rect2) -> void:
	for c in corpses:
		if not cull.has_point(c.pos):
			continue
		var t := clampf(float(c.age) / CORPSE_TIME, 0.0, 1.0)
		var span: float = c.span
		var face: float = c.facing
		var ink: Color = c.color
		var ground: Vector2 = c.pos + Vector2.DOWN * (span * 0.29)
		var landing := smoothstep(0.12, 0.66, t)
		var fade := 1.0 - smoothstep(0.56, 1.0, t)
		var pos: Vector2 = c.start.lerp(c.pos, landing)
		pos.x -= face * span * 0.21 * (1.0 - pow(1.0 - t, 3.0))
		pos.y -= span * 0.10 * sin(PI * minf(1.0, t / 0.58))
		var strip := _get_tex(c.strip)
		var has_death := strip != null
		var frame := mini(5, int(6.0 * t)) if has_death else int(c.frame)
		var squash := sin(PI * minf(t / 0.30, 1.0))
		var stretch := Vector2(1.0 + squash * 0.14, 1.0 - squash * 0.24)
		var spin := 0.0
		if not has_death:
			# A regular fall pivots onto the side; boss rigs fold in the art.
			strip = _get_tex(c.walk)
			spin = -face * landing * 1.36
			stretch.x -= landing * 0.44
			pos.y += span * landing * 0.16
		_draw_world_ellipse(Vector2(pos.x, ground.y), span * 0.30, span * 0.09, Color(0.10,0.05,0.14,0.36 * fade))
		var tint := Color.WHITE.lerp(Color(1.65,1.38,1.12), maxf(0.0, 1.0 - t * 5.0))
		_draw_strip_frame(strip, pos, 6, frame, span, face < 0, Color(tint, fade), spin, stretch)
		if c.boss:
			var wave_r := lerpf(22.0, 126.0, 1.0 - pow(1.0 - t, 2.0))
			_draw_world_ellipse_arc(ground, wave_r, wave_r * PERSP_Y, Color(0.14, 0.06, 0.04, 0.72 * (1.0 - t)), 6.4, 48)
			_draw_world_ellipse_arc(ground, wave_r, wave_r * PERSP_Y, Color(ink, 0.94 * (1.0 - t)), 3.8, 48)
			_draw_world_ellipse_arc(ground, wave_r * 0.86, wave_r * 0.86 * PERSP_Y, Color(1, 1, 1, 0.70 * fade), 1.8, 36)
			if biome_quality == 2 and t < 0.45:
				var ray_f: float = 1.0 - (t / 0.45)
				for rk in range(4):
					var ra: float = float(rk) * (PI * 0.5) + 0.38
					var rp0: Vector2 = ground + Vector2(cos(ra) * wave_r * 0.34, sin(ra) * wave_r * PERSP_Y * 0.34)
					var rp1: Vector2 = ground + Vector2(cos(ra) * wave_r * 1.08, sin(ra) * wave_r * PERSP_Y * 1.08)
					draw_line(rp0, rp1, Color(0.14, 0.06, 0.04, 0.68 * ray_f), 4.0, true)
					draw_line(rp0, rp1, Color(ink.lightened(0.35), 0.90 * ray_f), 1.8, true)
			var beam_a: float = sin(t * PI)
			var beam_w: float = lerpf(24.0, 4.0, t)
			draw_line(ground, ground + Vector2(0.0, -145.0), Color(ink.r, ink.g, ink.b, 0.42 * beam_a), beam_w)
			draw_line(ground, ground + Vector2(0.0, -145.0), Color(1.0, 0.98, 0.90, 0.75 * beam_a), beam_w * 0.32)
		elif bool(c.get("elite", false)):
			var el_r := lerpf(16.0, 56.0, 1.0 - pow(1.0 - t, 2.0))
			_draw_world_ellipse_arc(ground, el_r, el_r * PERSP_Y, Color(0.16, 0.06, 0.18, 0.65 * (1.0 - t)), 4.4, 28)
			_draw_world_ellipse_arc(ground, el_r, el_r * PERSP_Y, Color(0.84, 0.56, 1.0, 0.80 * (1.0 - t)), 2.4, 28)
			for ej in range(3):
				var e_ang := -2.2 + float(ej) * 0.62
				var e_pt := ground + Vector2(cos(e_ang) * span * (0.18 + t * 0.36), -span * t * 0.55 - float(ej) * 4.0)
				_draw_world_diamond(e_pt, sin(t * PI) * 4.4, Color(1.0, 0.90, 0.44, fade), Color(0.42, 0.14, 0.62, 0.85 * fade), 1.0)
		# Dust and soul wisps are computed from the same age. No allocations
		# into the gameplay particle list and no draws from the loot RNG.
		var puff := clampf((t - 0.34) / 0.66, 0.0, 1.0)
		if puff > 0.0:
			var puff_r: float = span * 0.14 * sin(puff * PI)
			var puff_a: float = 1.0 - puff
			for side in range(-1, 2, 2):
				var dust := Vector2(pos.x + side * span * (0.14 + 0.32 * puff), ground.y - 7.0 * puff)
				draw_circle(dust, puff_r + 1.5, Color(0.14, 0.08, 0.05, 0.58 * puff_a))
				draw_circle(dust, puff_r, Color(1.0, 0.90, 0.72, 0.72 * puff_a))
			if biome_quality >= 1:
				var top_dust := Vector2(pos.x, ground.y - span * 0.10 - 12.0 * puff)
				draw_circle(top_dust, puff_r * 0.82 + 1.4, Color(0.14, 0.08, 0.05, 0.48 * puff_a))
				draw_circle(top_dust, puff_r * 0.82, Color(0.98, 0.93, 0.80, 0.62 * puff_a))
		for j in (5 if c.boss else 2):
			var angle := -2.55 + (2.0 if not c.boss else 0.50) * j
			var spark := ground + Vector2.from_angle(angle) * span * (0.21 + t * 0.55)
			spark.y -= span * t * 0.37
			var r := sin(t * PI) * span * 0.076
			draw_circle(spark, r * 1.5, Color(ink, 0.46 * fade))
			_draw_world_diamond(spark, r, Color(ink.lightened(0.5), fade))

func _enemy_draw_position(en: Dictionary, scale_px: float) -> Vector2:
	var t: float = float(en["anim_t"])
	var kick: float = float(en["recoil"]) * scale_px * 0.065
	var lift: float = 0.0
	if en["flying"]:
		lift = scale_px * (0.14 + sin(t * 0.65) * 0.07)
		var fly_id: String = str(en.get("id", ""))
		if (fly_id == "frost_wyrm" or fly_id == "void_reaper") and float(en.get("haste_timer", 0.0)) > 0.0:
			lift *= 0.68
	elif not en["boss"]:
		lift = absf(sin(t * PI / 3.0)) * scale_px * 0.035
	return Vector2(en["pos"]) - Vector2(float(en["facing"]) * kick, lift + kick * 0.5)

func _draw_armor_badge(font: Font, anchor: Vector2, base_armor: float, shred_val: float, is_boss: bool) -> void:
	if base_armor < 8.0 and shred_val <= 0.5:
		return
	var eff_arm: int = int(round(maxf(-4.0, base_armor - shred_val)))
	var hw: float = 9.2 if is_boss else 7.8
	var hh: float = 8.4 if is_boss else 7.0
	var is_broken: bool = eff_arm <= 0
	var is_shredded: bool = shred_val > 0.5 and not is_broken
	var bg_col: Color = Color(0.18, 0.25, 0.35, 0.96)
	var rim_col: Color = Color(0.70, 0.82, 0.94, 0.96)
	var txt_col: Color = Color(0.92, 0.96, 1.0, 0.98)
	if is_broken:
		var pulse_b: float = 0.5 + 0.5 * sin(_pulse_t * 10.0)
		bg_col = Color(0.07, 0.34 + 0.10 * pulse_b, 0.48 + 0.10 * pulse_b, 0.98)
		rim_col = Color(0.46, 0.96, 1.0, 0.98)
		txt_col = Color(0.90, 1.0, 1.0, 1.0)
	elif is_shredded:
		bg_col = Color(0.48, 0.22, 0.06, 0.96)
		rim_col = Color(1.0, 0.78, 0.24, 0.98)
		txt_col = Color(1.0, 0.94, 0.72, 1.0)
	var ow: float = hw + 1.4
	var oh: float = hh + 1.4
	_scratch_shield_poly[0] = anchor + Vector2(-ow, -oh * 0.82)
	_scratch_shield_poly[1] = anchor + Vector2(ow, -oh * 0.82)
	_scratch_shield_poly[2] = anchor + Vector2(ow, oh * 0.18)
	_scratch_shield_poly[3] = anchor + Vector2(0.0, oh)
	_scratch_shield_poly[4] = anchor + Vector2(-ow, oh * 0.18)
	draw_colored_polygon(_scratch_shield_poly, Color(0.08, 0.04, 0.02, 0.95))
	_scratch_shield_poly[0] = anchor + Vector2(-hw, -hh * 0.82)
	_scratch_shield_poly[1] = anchor + Vector2(hw, -hh * 0.82)
	_scratch_shield_poly[2] = anchor + Vector2(hw, hh * 0.18)
	_scratch_shield_poly[3] = anchor + Vector2(0.0, hh)
	_scratch_shield_poly[4] = anchor + Vector2(-hw, hh * 0.18)
	draw_colored_polygon(_scratch_shield_poly, bg_col)
	draw_polyline(_scratch_shield_poly, rim_col, 1.35 if is_boss else 1.15, true)
	draw_line(_scratch_shield_poly[4], _scratch_shield_poly[0], rim_col, 1.35 if is_boss else 1.15, true)
	if font != null:
		var a_txt: String = str(eff_arm)
		var f_sz: int = 10 if is_boss else 9
		var ty: float = anchor.y + (3.6 if is_boss else 3.2)
		draw_string_outline(font, Vector2(anchor.x - 16.0, ty), a_txt, HORIZONTAL_ALIGNMENT_CENTER, 32.0, f_sz, 2, Color(0.08, 0.04, 0.02, 0.98))
		draw_string(font, Vector2(anchor.x - 16.0, ty), a_txt, HORIZONTAL_ALIGNMENT_CENTER, 32.0, f_sz, txt_col)

func _draw_enemy_bars_and_status(font: Font, en: Dictionary, draw_epos: Vector2, esz: float, enemy_lod_lite: bool = false) -> void:
	var is_boss: bool = bool(en.get("boss", false))
	var is_elite: bool = bool(en.get("elite", false))
	var hp_ratio: float = clampf(float(en["hp"]) / maxf(1.0, float(en["max_hp"])), 0.0, 1.0)
	var raw_sh: float = float(en.get("shield", 0.0))
	var sh_taps: int = int(en.get("shield_taps", 0))
	var shield_ratio: float = 0.0
	if raw_sh > 0.0:
		shield_ratio = clampf(raw_sh / maxf(1.0, float(en.get("max_shield", en["max_hp"]))), 0.0, 1.0)
	elif sh_taps > 0:
		shield_ratio = clampf(float(sh_taps) / 3.0, 0.0, 1.0)

	var top_pip_y: float = 0.0
	var skip_normal_bar: bool = enemy_lod_lite and not is_boss and not is_elite and hp_ratio >= 0.999 and shield_ratio <= 0.0
	if is_boss:
		var bw: float = 84.0
		var bh: float = 8.0
		var bx: float = draw_epos.x - bw * 0.5 + 4.0
		var bar_y: float = draw_epos.y - esz * 0.79 # Headroom for the crown and cast pulse.
		draw_rect(Rect2(bx - 3.0, bar_y - 1.0, bw + 6.0, bh + 6.0), Color(0.0, 0.0, 0.0, 0.42))
		draw_rect(Rect2(bx - 3.0, bar_y - 3.0, bw + 6.0, bh + 6.0), Color(0.96, 0.78, 0.28, 0.94))
		draw_rect(Rect2(bx - 2.0, bar_y - 2.0, bw + 4.0, bh + 4.0), Color(0.12, 0.06, 0.02, 0.96))
		draw_rect(Rect2(bx, bar_y, bw, bh), Color(0.24, 0.08, 0.08, 0.94))
		var is_xp_b: bool = bool(en.get("xp_boss", false))
		var b_hp_col: Color = Color(0.30, 0.86, 1.0) if is_xp_b else (Color(1.0, 0.74, 0.18) if bool(en.get("bounty_boss", false)) else Color(0.94, 0.20, 0.22))
		var b_trail_r: float = clampf(float(en.get("hp_trail", hp_ratio)), hp_ratio, 1.0)
		if b_trail_r > hp_ratio + 0.005:
			draw_rect(Rect2(bx, bar_y, bw * b_trail_r, bh), Color(1.0, 0.94, 0.74, 0.88))
		var b_fill_w: float = bw * hp_ratio
		if b_fill_w > 0.5:
			draw_rect(Rect2(bx, bar_y, b_fill_w, bh), b_hp_col)
			draw_rect(Rect2(bx, bar_y, b_fill_w, bh * 0.46), Color(1.0, 0.94, 0.84, 0.36))
		for seg_k in range(1, 4):
			var tx_seg: float = bx + bw * (float(seg_k) * 0.25)
			draw_line(Vector2(tx_seg, bar_y), Vector2(tx_seg, bar_y + bh), Color(0.12, 0.06, 0.02, 0.84), 1.4)
		if shield_ratio > 0.0:
			var sh_w: float = bw * shield_ratio
			draw_rect(Rect2(bx - 1.5, bar_y - 6.5, bw + 3.0, 4.5), Color(0.10, 0.14, 0.20, 0.94))
			draw_rect(Rect2(bx, bar_y - 5.5, sh_w, 3.0), Color(0.42, 0.92, 1.0, 0.98))
			draw_rect(Rect2(bx, bar_y - 5.5, sh_w, 1.3), Color(0.94, 0.99, 1.0, 0.86))
			if sh_taps > 0 and float(en.get("shield", 0.0)) <= 0.0:
				for st_k in range(1, 3):
					var st_x: float = bx + bw * (float(st_k) / 3.0)
					draw_line(Vector2(st_x, bar_y - 5.5), Vector2(st_x, bar_y - 2.5), Color(0.10, 0.06, 0.03, 0.90), 1.4)
			draw_rect(Rect2(bx - 1.5, bar_y - 6.5, bw + 3.0, 4.5), Color(0.80, 0.96, 1.0, 0.90), false, 1.1)
		var crown_c: Vector2 = Vector2(bx - 6.0, bar_y + bh * 0.5)
		draw_circle(crown_c + Vector2(0.0, 1.5), 9.6, Color(0.0, 0.0, 0.0, 0.45))
		draw_circle(crown_c, 9.6, Color(0.12, 0.06, 0.02, 0.98))
		draw_circle(crown_c, 8.0, Color(0.14, 0.42, 0.62, 0.98) if is_xp_b else Color(0.56, 0.11, 0.14, 0.98))
		draw_arc(crown_c, 8.0, 0.0, TAU, 22, Color(0.62, 0.96, 1.0, 0.98) if is_xp_b else Color(1.0, 0.84, 0.28, 0.98), 1.8)
		if bool(en.get("dual_affix", false)):
			draw_arc(crown_c, 11.4, 0.0, TAU, 24, Color(1.0, 0.66, 0.24, 0.92), 1.5)
			draw_circle(crown_c + Vector2(-11.4, 0.0), 2.1, Color(1.0, 0.88, 0.40, 0.98))
			draw_circle(crown_c + Vector2(11.4, 0.0), 2.1, Color(1.0, 0.44, 0.24, 0.98))
		if font != null:
			var badge_sym: String = "★" if is_xp_b else "♛"
			var badge_col: Color = Color(0.76, 0.98, 1.0) if is_xp_b else Color(1.0, 0.92, 0.42)
			draw_string_outline(font, Vector2(crown_c.x - 14.0, crown_c.y + 4.4), badge_sym, HORIZONTAL_ALIGNMENT_CENTER, 28.0, 12, 3, Color(0.12, 0.05, 0.02, 0.98))
			draw_string(font, Vector2(crown_c.x - 14.0, crown_c.y + 4.4), badge_sym, HORIZONTAL_ALIGNMENT_CENTER, 28.0, 12, badge_col)
		var has_cast_bar: bool = false
		if _has_threat_boss_cast(en):
			var ccd_b: float = float(en.get("cast_cd", 99.0))
			if ccd_b > 0.0 and ccd_b < 2.5:
				has_cast_bar = true
				var c_prog: float = clampf(1.0 - ccd_b / 2.5, 0.0, 1.0)
				var c_y: float = bar_y + bh + 3.0
				var c_col: Color = Color("adffff")
				var c_eid: String = str(en.get("id", ""))
				if c_eid == "infernal":
					c_col = Color("ff9e4a")
				elif c_eid == "abom_boss":
					c_col = Color("8ef55a")
				elif c_eid == "dreadlord":
					c_col = Color("e86cff")
				elif c_eid == "pit_lord":
					c_col = Color("6bff72")
				elif c_eid == "magma_titan":
					c_col = Color("ff6e2b")
				elif c_eid == "void_reaper":
					c_col = Color("b682ff")
				elif bool(en.get("bounty_boss", false)):
					c_col = Color("ffe052")
				if ccd_b < 0.7:
					c_col = c_col.lightened(0.28 * (0.5 + 0.5 * sin(_pulse_t * 18.0)))
				draw_rect(Rect2(bx - 1.5, c_y - 1.0, bw + 3.0, 5.5), Color(0.14, 0.07, 0.03, 0.94))
				draw_rect(Rect2(bx, c_y, bw, 3.5), Color(0.22, 0.13, 0.08, 0.90))
				if bw * c_prog > 0.5:
					draw_rect(Rect2(bx, c_y, bw * c_prog, 3.5), c_col)
				draw_rect(Rect2(bx - 1.5, c_y - 1.0, bw + 3.0, 5.5), Color(0.92, 0.78, 0.42, 0.85), false, 1.0)
		var esc_rem: float = float(en.get("escape_timer", 0.0))
		if bool(en.get("bounty_boss", false)) and esc_rem > 0.0:
			var e_ratio: float = clampf(esc_rem / maxf(1.0, float(en.get("escape_duration", get_bounty_escape_time()))), 0.0, 1.0)
			var e_y: float = bar_y + bh + (9.5 if has_cast_bar else 3.5)
			var e_urgent: bool = esc_rem <= 5.0
			var e_blink: float = (0.5 + 0.5 * sin(_pulse_t * 16.0)) if e_urgent else 0.0
			var e_col: Color = Color(1.0, 0.24 + 0.22 * e_blink, 0.18 + 0.14 * e_blink) if e_urgent else Color(1.0, 0.84, 0.24)
			draw_rect(Rect2(bx - 1.5, e_y - 1.0, bw + 3.0, 6.0), Color(0.12, 0.06, 0.02, 0.96))
			draw_rect(Rect2(bx, e_y, bw, 4.0), Color(0.24, 0.14, 0.06, 0.92))
			if bw * e_ratio > 0.5:
				draw_rect(Rect2(bx, e_y, bw * e_ratio, 4.0), e_col)
			draw_rect(Rect2(bx - 1.5, e_y - 1.0, bw + 3.0, 6.0), e_col.lightened(0.20), false, 1.1)
			if font != null:
				var e_txt: String = "%.1fs" % esc_rem
				draw_string_outline(font, Vector2(bx + bw + 5.0, e_y + 5.5), e_txt, HORIZONTAL_ALIGNMENT_LEFT, 48.0, 11, 3, Color(0.12, 0.05, 0.02, 0.98))
				draw_string(font, Vector2(bx + bw + 5.0, e_y + 5.5), e_txt, HORIZONTAL_ALIGNMENT_LEFT, 48.0, 11, e_col.lightened(0.18))
		_draw_armor_badge(font, Vector2(bx + bw + 14.0, bar_y + bh * 0.5), float(en.get("armor", 0.0)), float(en.get("armor_shred", 0.0)), true)
		top_pip_y = bar_y - (12.0 if shield_ratio > 0.0 else 8.5)
	elif skip_normal_bar:
		top_pip_y = draw_epos.y - esz * 0.62 - 3.5
	else:
		var bw_m: float = 48.0 if is_elite else 38.0
		var bh_m: float = 6.0 if is_elite else 5.0
		var bx_m: float = draw_epos.x - bw_m * 0.5
		var bar_ym: float = draw_epos.y - esz * 0.62
		draw_rect(Rect2(bx_m - 2.0, bar_ym - 0.8, bw_m + 4.0, bh_m + 4.0), Color(0.0, 0.0, 0.0, 0.36))
		draw_rect(Rect2(bx_m - 2.0, bar_ym - 2.0, bw_m + 4.0, bh_m + 4.0), Color(0.12, 0.06, 0.02, 0.95))
		if is_elite:
			draw_rect(Rect2(bx_m - 2.5, bar_ym - 2.5, bw_m + 5.0, bh_m + 5.0), Color(0.94, 0.72, 0.26, 0.76), false, 1.1)
		draw_rect(Rect2(bx_m, bar_ym, bw_m, bh_m), Color(0.20, 0.11, 0.07, 0.92))
		var m_hp_col: Color = Color(1.0, 0.74, 0.20)
		if not is_elite:
			m_hp_col = Color(0.30, 0.92, 0.42) if hp_ratio > 0.5 else (Color(0.98, 0.74, 0.22) if hp_ratio > 0.25 else Color(0.96, 0.28, 0.24))
		if is_elite:
			var e_trail_r: float = clampf(float(en.get("hp_trail", hp_ratio)), hp_ratio, 1.0)
			if e_trail_r > hp_ratio + 0.005:
				draw_rect(Rect2(bx_m, bar_ym, bw_m * e_trail_r, bh_m), Color(1.0, 0.94, 0.74, 0.88))
		var m_fill_w: float = bw_m * hp_ratio
		if m_fill_w > 0.5:
			draw_rect(Rect2(bx_m, bar_ym, m_fill_w, bh_m), m_hp_col)
			draw_rect(Rect2(bx_m, bar_ym, m_fill_w, bh_m * 0.46), Color(1.0, 1.0, 0.88, 0.35))
		if shield_ratio > 0.0:
			var m_sh_w: float = bw_m * shield_ratio
			draw_rect(Rect2(bx_m, bar_ym, m_sh_w, bh_m), Color(0.45, 0.94, 1.0, 0.65))
			draw_rect(Rect2(bx_m, bar_ym, m_sh_w, bh_m * 0.5), Color(0.92, 0.99, 1.0, 0.82))
			draw_rect(Rect2(bx_m - 1.0, bar_ym - 1.0, bw_m + 2.0, bh_m + 2.0), Color(0.76, 0.96, 1.0, 0.92), false, 1.2)
		if bool(en.get("flying", false)):
			var wc: Vector2 = Vector2(bx_m - 7.5, bar_ym + bh_m * 0.5)
			draw_circle(wc, 5.2, Color(0.10, 0.06, 0.03, 0.94))
			draw_circle(wc, 3.8, Color(0.22, 0.54, 0.78, 0.96))
			draw_line(wc + Vector2(-2.6, 0.6), wc + Vector2(0.0, -1.8), Color(0.94, 0.99, 1.0, 0.96), 1.4)
			draw_line(wc + Vector2(0.0, -1.8), wc + Vector2(2.6, 0.6), Color(0.94, 0.99, 1.0, 0.96), 1.4)
		_draw_armor_badge(font, Vector2(bx_m + bw_m + 11.5, bar_ym + bh_m * 0.5), float(en.get("armor", 0.0)), float(en.get("armor_shred", 0.0)), false)
		top_pip_y = bar_ym - 7.5

	var has_ice: bool = float(en.get("slow_timer", 0.0)) > 0.0 or float(en.get("freeze_timer", 0.0)) > 0.0
	var has_psn: bool = float(en.get("poison_timer", 0.0)) > 0.0
	var has_hex: bool = float(en.get("hex_timer", 0.0)) > 0.0
	var has_stn: bool = float(en.get("stun_timer", 0.0)) > 0.0
	var has_shk: bool = float(en.get("shock_timer", 0.0)) > 0.0
	var has_shred: bool = float(en.get("armor_shred", 0.0)) >= 1.0
	var has_anti: bool = float(en.get("anti_heal_timer", 0.0)) > 0.0
	var has_sunder: bool = float(en.get("sunder_timer", 0.0)) > 0.0
	var has_haste: bool = float(en.get("haste_timer", 0.0)) > 0.0
	var pip_cnt: int = (1 if has_ice else 0) + (1 if has_psn else 0) + (1 if has_hex else 0) + (1 if has_stn else 0) + (1 if has_shk else 0) + (1 if has_shred else 0) + (1 if has_anti else 0) + (1 if has_sunder else 0) + (1 if has_haste else 0)
	if pip_cnt > 0:
		var spacing: float = 10.5 if (is_boss or pip_cnt <= 4) else maxf(7.2, 42.0 / float(pip_cnt - 1))
		var cur_px: float = draw_epos.x - float(pip_cnt - 1) * spacing * 0.5
		if has_ice:
			var p_ice: Vector2 = Vector2(cur_px, top_pip_y)
			if float(en.get("freeze_timer", 0.0)) > 0.0:
				_draw_world_diamond(p_ice, 4.8, Color(0.42, 0.94, 1.0), Color(0.10, 0.06, 0.03, 0.96), 1.3)
			else:
				draw_circle(p_ice, 4.2, Color(0.12, 0.06, 0.02, 0.96))
				draw_circle(p_ice, 3.0, Color(0.36, 0.92, 1.0))
			draw_circle(p_ice + Vector2(-0.8, -0.8), 1.1, Color(0.96, 1.0, 1.0))
			cur_px += spacing
		if has_psn:
			var p_psn: Vector2 = Vector2(cur_px, top_pip_y)
			if bool(en.get("plague_contagion", false)):
				draw_arc(p_psn, 5.4, 0.0, TAU, 12, Color(0.64, 1.0, 0.26, 0.88), 1.3, true)
			draw_circle(p_psn, 4.2, Color(0.12, 0.06, 0.02, 0.96))
			draw_circle(p_psn, 3.0, Color(0.42, 0.96, 0.24))
			draw_circle(p_psn + Vector2(-0.9, -0.9), 1.1, Color(0.88, 1.0, 0.72))
			cur_px += spacing
		if has_hex:
			var p_hex: Vector2 = Vector2(cur_px, top_pip_y)
			_draw_world_diamond(p_hex, 4.8, Color(0.80, 0.32, 1.0), Color(0.12, 0.05, 0.03, 0.96), 1.4)
			draw_circle(p_hex, 1.3, Color(1.0, 0.88, 1.0))
			cur_px += spacing
		if has_stn:
			var p_stn: Vector2 = Vector2(cur_px, top_pip_y)
			_draw_world_diamond(p_stn, 4.8, Color(1.0, 0.84, 0.22), Color(0.12, 0.06, 0.02, 0.96), 1.3)
			draw_circle(p_stn, 1.2, Color(1.0, 0.98, 0.86))
			cur_px += spacing
		if has_shk:
			var p_shk: Vector2 = Vector2(cur_px, top_pip_y)
			draw_circle(p_shk, 4.2, Color(0.10, 0.14, 0.28, 0.96))
			draw_circle(p_shk, 3.0, Color(1.0, 0.90, 0.28))
			draw_line(p_shk + Vector2(-1.4, -2.0), p_shk + Vector2(1.0, 0.0), Color(0.10, 0.14, 0.28, 0.96), 1.3)
			draw_line(p_shk + Vector2(1.0, 0.0), p_shk + Vector2(-0.8, 2.2), Color(0.10, 0.14, 0.28, 0.96), 1.3)
			cur_px += spacing
		if has_shred:
			var p_shr: Vector2 = Vector2(cur_px, top_pip_y)
			_draw_world_diamond(p_shr, 4.4, Color(0.95, 0.52, 0.20), Color(0.12, 0.06, 0.02, 0.96), 1.3)
			draw_line(p_shr + Vector2(-2.2, -2.2), p_shr + Vector2(2.2, 2.2), Color(0.16, 0.06, 0.02, 0.95), 1.3)
			cur_px += spacing
		if has_anti:
			var p_ah: Vector2 = Vector2(cur_px, top_pip_y)
			draw_circle(p_ah, 4.1, Color(0.12, 0.06, 0.02, 0.96))
			draw_circle(p_ah, 2.9, Color(0.86, 0.18, 0.30))
			draw_line(p_ah + Vector2(-1.8, -1.8), p_ah + Vector2(1.8, 1.8), Color(1.0, 0.92, 0.82), 1.2)
			draw_line(p_ah + Vector2(1.8, -1.8), p_ah + Vector2(-1.8, 1.8), Color(1.0, 0.92, 0.82), 1.2)
			cur_px += spacing
		if has_sunder:
			var p_sun: Vector2 = Vector2(cur_px, top_pip_y)
			_draw_world_diamond(p_sun, 4.6, Color(0.96, 0.24, 0.22), Color(0.14, 0.05, 0.02, 0.96), 1.3)
			draw_line(p_sun + Vector2(-2.2, -1.0), p_sun + Vector2(0.0, 2.0), Color(1.0, 0.88, 0.36), 1.3)
			draw_line(p_sun + Vector2(0.0, 2.0), p_sun + Vector2(2.2, -1.0), Color(1.0, 0.88, 0.36), 1.3)
			cur_px += spacing
		if has_haste:
			var p_hst: Vector2 = Vector2(cur_px, top_pip_y)
			_draw_world_diamond(p_hst, 4.5, Color(0.36, 0.96, 0.78), Color(0.06, 0.20, 0.18, 0.96), 1.3)
			draw_line(p_hst + Vector2(-1.6, -1.8), p_hst + Vector2(1.4, 0.0), Color(0.06, 0.20, 0.18, 0.95), 1.3)
			draw_line(p_hst + Vector2(1.4, 0.0), p_hst + Vector2(-1.6, 1.8), Color(0.06, 0.20, 0.18, 0.95), 1.3)
			cur_px += spacing

func _spawn_crit_fx(hit_pos: Vector2, dmg_val: float, tint_col: Color = Color(1.0, 0.88, 0.34), target_uid: int = -1, is_hvt: bool = false) -> void:
	var is_mega: bool = dmg_val >= maxf(600.0, float(wave) * 180.0)
	var c_col: Color = tint_col.lerp(Color(1.0, 0.42, 0.18), 0.35) if is_mega else tint_col
	if particles.size() < _particle_cap():
		_spawn_ring_fx(hit_pos, 40.0 if is_mega else 30.0, Color(c_col.r, c_col.g, c_col.b, 0.92 if is_mega else 0.86), 0.24 if is_mega else 0.19, 4)
	if particles.size() < _low_prio_particle_cap():
		var sp_cnt: int = 4 if is_mega else 2
		for ci_s in range(sp_cnt):
			var c_ang: float = -PI * 0.5 + (float(ci_s) - float(sp_cnt - 1) * 0.5) * 0.52
			particles.append({"kind": "sparkle", "pos": hit_pos, "vel": Vector2(cos(c_ang), sin(c_ang)) * (72.0 if is_mega else 58.0), "col": c_col.lightened(0.16), "r": 3.8 if is_mega else 3.0, "t": 0.30 if is_mega else 0.24, "max_t": 0.30 if is_mega else 0.24})
	if is_mega:
		_death_shake_left = maxf(_death_shake_left, 0.045)
	if floating_texts.size() < MAX_FLOATING_TEXTS - 4:
		var c_tier: int = (3 if (is_mega and is_hvt) else 2)
		_spawn_float_text(hit_pos + Vector2(0.0, -16.0), I18n.tf("crit_float_fmt", [int(round(dmg_val))]), c_col, c_tier, {"is_crit": true, "is_hvt": is_hvt, "crit_uid": target_uid, "crit_dmg": dmg_val})

func _spawn_celebration_fx(pos: Vector2, main_col: Color, radius: float, sparkle_cnt: int, dur: float) -> void:
	_spawn_ring_fx(pos, radius, Color(main_col.r, main_col.g, main_col.b, 0.88), dur)
	_spawn_ring_fx(pos, radius * 0.60, Color(1.0, 0.88, 0.34, 0.86), dur * 0.75)
	for si in range(sparkle_cnt):
		if particles.size() >= _particle_cap():
			break
		var ang: float = (TAU / float(maxi(1, sparkle_cnt))) * float(si) + randf_range(-0.22, 0.22)
		var dist: float = randf_range(radius * 0.22, radius * 0.52)
		var sp_pos: Vector2 = pos + Vector2(cos(ang) * dist, sin(ang) * dist * PERSP_Y)
		var sp_vel: Vector2 = Vector2(cos(ang) * 18.0, -randf_range(34.0, 62.0))
		var sp_dur: float = dur * randf_range(1.05, 1.45)
		particles.append({"kind": "sparkle", "pos": sp_pos, "vel": sp_vel, "r": randf_range(3.2, 4.8), "col": main_col.lerp(Color(1.0, 0.90, 0.42), 0.45), "t": sp_dur, "max_t": sp_dur})

func _draw_mythic_pedestal_aura(plinth_c: Vector2, mid: String, build_pulse: float) -> void:
	var m_col: Color = GameData.MYTHIC_TOWERS[mid].get("color", Color(1.0, 0.82, 0.28)) if GameData.MYTHIC_TOWERS.has(mid) else Color(1.0, 0.82, 0.28)
	var gild_col: Color = m_col.lerp(Color(1.0, 0.86, 0.34), 0.40)
	var wash_rx: float = 39.5 + 1.8 * build_pulse
	_draw_world_ellipse(plinth_c, wash_rx, wash_rx * PERSP_Y, Color(m_col.r, m_col.g, m_col.b, 0.13 + 0.05 * build_pulse))
	_draw_world_ellipse_arc(plinth_c, 38.0, 38.0 * PERSP_Y, Color(0.16, 0.08, 0.03, 0.72), 3.2, 36)
	_draw_world_ellipse_arc(plinth_c, 38.0, 38.0 * PERSP_Y, Color(gild_col.r, gild_col.g, gild_col.b, 0.80), 1.8, 36)
	if cam_zoom >= 0.48:
		for ri in range(3):
			var ra0: float = -_pulse_t * 0.75 + float(ri) * (TAU / 3.0)
			_draw_world_ellipse_arc(plinth_c, 31.5, 31.5 * PERSP_Y, Color(gild_col.r, gild_col.g, gild_col.b, 0.68), 1.4, 10, ra0, ra0 + 0.95)
		for di in range(4):
			var da: float = _pulse_t * 0.65 + float(di) * (PI * 0.5)
			var dpt: Vector2 = plinth_c + Vector2(cos(da) * 38.0, sin(da) * (38.0 * PERSP_Y))
			_draw_world_diamond(dpt, 3.4, gild_col.lightened(0.20), Color(0.16, 0.07, 0.02, 0.90), 1.1, da)
		if mid == "lunar_temple":
			var la0: float = _pulse_t * 0.9
			_draw_world_ellipse_arc(plinth_c + Vector2(0.0, -2.0), 42.0, 42.0 * PERSP_Y, Color(1.0, 0.96, 0.82, 0.62), 1.6, 12, la0, la0 + 0.75)
			_draw_world_ellipse_arc(plinth_c + Vector2(0.0, -2.0), 42.0, 42.0 * PERSP_Y, Color(0.84, 0.90, 1.0, 0.56), 1.6, 12, la0 + PI, la0 + PI + 0.75)
		elif mid == "storm_shrine":
			var sa_i: int = int(floor(_pulse_t * 7.0)) % 4
			var sa0: float = float(sa_i) * (PI * 0.5) + 0.4
			var sp0: Vector2 = plinth_c + Vector2(cos(sa0) * 28.0, sin(sa0) * 28.0 * PERSP_Y)
			var sp1: Vector2 = plinth_c + Vector2(cos(sa0 + 0.25) * 36.0, sin(sa0 + 0.25) * 36.0 * PERSP_Y - 5.0)
			var sp2: Vector2 = plinth_c + Vector2(cos(sa0 + 0.50) * 41.0, sin(sa0 + 0.50) * 41.0 * PERSP_Y)
			draw_line(sp0, sp1, Color(0.68, 0.88, 1.0, 0.78), 1.6, true)
			draw_line(sp1, sp2, Color(0.92, 0.98, 1.0, 0.85), 1.3, true)
		elif mid == "frost_dragon" or mid == "cryo_fortress":
			for fi_m in range(3):
				var fa_m: float = -_pulse_t * 0.9 + float(fi_m) * (TAU / 3.0)
				var fp_m: Vector2 = plinth_c + Vector2(cos(fa_m) * 41.0, sin(fa_m) * 41.0 * PERSP_Y - 4.0 * absf(sin(_pulse_t * 2.0 + float(fi_m))))
				_draw_world_diamond(fp_m, 2.8, Color(0.76, 0.98, 1.0, 0.88), Color(0.14, 0.34, 0.48, 0.80), 0.9, fa_m)
		elif mid == "plague_doom" or mid == "wither_altar":
			var sp_col: Color = Color(0.62, 0.98, 0.28) if mid == "plague_doom" else Color(0.82, 0.48, 1.0)
			for wi_m in range(3):
				var wc_m: float = fposmod(_pulse_t * 0.72 + float(wi_m) * 0.333, 1.0)
				var wa_m: float = float(wi_m) * 2.1 + _pulse_t * 0.6
				var wp_m: Vector2 = plinth_c + Vector2(cos(wa_m) * 28.0, sin(wa_m) * 28.0 * PERSP_Y - wc_m * 26.0)
				var wf_m: float = sin(wc_m * PI)
				draw_circle(wp_m, 3.4, Color(0.10, 0.18, 0.05, 0.74 * wf_m) if mid == "plague_doom" else Color(0.16, 0.05, 0.22, 0.74 * wf_m))
				draw_circle(wp_m, 2.4, Color(sp_col.r, sp_col.g, sp_col.b, 0.78 * wf_m))

func _draw_hero_ground_crest(hid_cur: String, hpos_s: Vector2, build_pulse: float, lunge_off: Vector2 = Vector2.ZERO) -> void:
	var h_foot: Vector2 = hpos_s + Vector2(0.0, 19.0)
	_draw_world_ellipse(h_foot + lunge_off * Vector2(0.70, 0.45), 22.0, 22.0 * PERSP_Y, Color(0.0, 0.0, 0.0, 0.38))

	var crest_main: Color = Color(1.0, 0.34, 0.18)
	var crest_hi: Color = Color(1.0, 0.88, 0.34)
	if hid_cur == "archmage":
		crest_main = Color(0.36, 0.86, 1.0)
		crest_hi = Color(0.84, 0.97, 1.0)
	elif hid_cur == "shadow_hunter":
		crest_main = Color(0.76, 0.38, 1.0)
		crest_hi = Color(0.42, 0.98, 0.52)

	var glow_rx: float = 28.0 + 2.0 * build_pulse
	_draw_world_ellipse(h_foot, glow_rx, glow_rx * PERSP_Y, Color(crest_main.r, crest_main.g, crest_main.b, 0.22))
	_draw_world_ellipse_arc(h_foot, 26.5, 26.5 * PERSP_Y, Color(crest_main.r, crest_main.g, crest_main.b, 0.86), 2.2, 36)
	_draw_world_ellipse_arc(h_foot, 20.5, 20.5 * PERSP_Y, Color(crest_hi.r, crest_hi.g, crest_hi.b, 0.72), 1.5, 28)
	if in_wave and float(hero.get("ult_cd", 1.0)) <= 0.0 and float(hero.get("ult_fx_timer", 0.0)) <= 0.0:
		var ur_rx: float = 30.5 + 1.8 * build_pulse
		for ui_r in range(2):
			var ua0: float = _pulse_t * 1.05 + float(ui_r) * PI
			_draw_world_ellipse_arc(h_foot, ur_rx, ur_rx * PERSP_Y, Color(0.16, 0.08, 0.02, 0.56), 3.4, 12, ua0, ua0 + 0.82)
			_draw_world_ellipse_arc(h_foot, ur_rx, ur_rx * PERSP_Y, Color(1.0, 0.90, 0.38, 0.78 + 0.18 * build_pulse), 1.7, 12, ua0, ua0 + 0.82)
	elif in_wave and float(hero.get("ult_fx_timer", 0.0)) <= 0.0:
		var u_max: float = maxf(1.0, float(hero.get("ult_max_cd", 22.0)))
		var u_fill: float = clampf(1.0 - float(hero.get("ult_cd", 0.0)) / u_max, 0.0, 1.0)
		if u_fill > 0.04:
			var uc_rx: float = 29.5
			var uc_end: float = -PI * 0.5 + TAU * u_fill
			_draw_world_ellipse_arc(h_foot, uc_rx, uc_rx * PERSP_Y, Color(0.12, 0.08, 0.04, 0.42), 2.8, 22, -PI * 0.5, uc_end)
			var uc_col: Color = crest_hi.lerp(Color(1.0, 0.90, 0.38), clampf((u_fill - 0.5) * 2.0, 0.0, 1.0))
			_draw_world_ellipse_arc(h_foot, uc_rx, uc_rx * PERSP_Y, Color(uc_col.r, uc_col.g, uc_col.b, 0.56 + 0.28 * u_fill), 1.5, 22, -PI * 0.5, uc_end)
			if u_fill >= 0.75:
				var tip_pt: Vector2 = h_foot + Vector2(cos(uc_end) * uc_rx, sin(uc_end) * uc_rx * PERSP_Y)
				_draw_world_diamond(tip_pt, 2.8, Color(1.0, 0.92, 0.46, 0.92), Color(0.18, 0.08, 0.02, 0.88), 0.9, uc_end)
	if holy_grace_ready and not vault_mode:
		var hg_rx: float = 25.0 + 1.2 * build_pulse
		_draw_world_ellipse_arc(h_foot, hg_rx, hg_rx * PERSP_Y, Color(0.18, 0.10, 0.02, 0.44), 2.8, 28)
		_draw_world_ellipse_arc(h_foot, hg_rx, hg_rx * PERSP_Y, Color(1.0, 0.94, 0.66, 0.56 + 0.20 * build_pulse), 1.3, 28)
	if in_wave and float(hero.get("dash_cd", 0.0)) <= 0.0:
		var dw_x: float = 24.5 + 1.4 * build_pulse
		for d_s in [-1.0, 1.0]:
			var dt_tip: Vector2 = h_foot + Vector2(d_s * (dw_x + 4.5), 0.0)
			var dt_u: Vector2 = h_foot + Vector2(d_s * dw_x, -3.4)
			var dt_d: Vector2 = h_foot + Vector2(d_s * dw_x, 3.4)
			draw_line(dt_u, dt_tip, Color(0.14, 0.07, 0.02, 0.84), 3.2, true)
			draw_line(dt_d, dt_tip, Color(0.14, 0.07, 0.02, 0.84), 3.2, true)
			draw_line(dt_u, dt_tip, Color(1.0, 0.92, 0.44, 0.90), 1.6, true)
			draw_line(dt_d, dt_tip, Color(1.0, 0.92, 0.44, 0.90), 1.6, true)

	if hid_cur == "blademaster":
		for bi in range(4):
			var b_ang: float = _pulse_t * 0.75 + float(bi) * (PI * 0.5)
			var b_pt: Vector2 = h_foot + Vector2(cos(b_ang) * 27.5, sin(b_ang) * (27.5 * PERSP_Y))
			_draw_world_diamond(b_pt, 4.2, crest_hi, Color(0.22, 0.06, 0.02, 0.92), 1.2, b_ang)
		var ult_t: float = float(hero.get("ult_fx_timer", 0.0))
		if ult_t > 0.0:
			var spin_rx: float = 92.0 + 6.0 * sin(_pulse_t * 14.0)
			var spin_ry: float = spin_rx * PERSP_Y
			_draw_world_ellipse(h_foot, spin_rx, spin_ry, Color(1.0, 0.36, 0.14, 0.10))
			_draw_world_ellipse_arc(h_foot, spin_rx, spin_ry, Color(1.0, 0.44, 0.16, 0.62), 2.6, 44)
			for si in range(4):
				var sa0: float = _pulse_t * 11.5 + float(si) * (PI * 0.5)
				_draw_world_ellipse_arc(h_foot, spin_rx * 0.82, spin_ry * 0.82, Color(1.0, 0.90, 0.36, 0.84), 2.4, 14, sa0, sa0 + 0.85)
	elif hid_cur == "archmage":
		for ai in range(3):
			var a_st: float = -_pulse_t * 1.1 + float(ai) * (TAU / 3.0)
			_draw_world_ellipse_arc(h_foot, 23.5, 23.5 * PERSP_Y, Color(1.0, 0.92, 0.48, 0.82), 1.8, 10, a_st, a_st + 0.75)
		for ri in range(6):
			var r_ang: float = _pulse_t * 0.9 + float(ri) * (TAU / 6.0)
			var r_pt: Vector2 = h_foot + Vector2(cos(r_ang) * 26.5, sin(r_ang) * (26.5 * PERSP_Y))
			draw_circle(r_pt, 2.2, crest_hi)
		var am_ut: float = float(hero.get("ult_fx_timer", 0.0))
		if am_ut > 0.0:
			var am_rx: float = 48.0 + 4.0 * sin(_pulse_t * 10.0)
			_draw_world_ellipse(h_foot, am_rx, am_rx * PERSP_Y, Color(0.16, 0.86, 1.0, 0.12))
			_draw_world_ellipse_arc(h_foot, am_rx, am_rx * PERSP_Y, Color(0.32, 0.94, 1.0, 0.78), 2.2, 32)
			for si in range(3):
				var sa: float = -_pulse_t * 5.2 + float(si) * (TAU / 3.0)
				var sp: Vector2 = h_foot + Vector2(cos(sa) * am_rx, sin(sa) * am_rx * PERSP_Y)
				_draw_world_diamond(sp, 4.6, Color(1.0, 0.92, 0.46), Color(0.06, 0.24, 0.42, 0.92), 1.1, sa)
			var am_zc: Vector2 = (hero.get("ult_cast_pos", hpos_s) as Vector2) + Vector2(0.0, 10.0)
			var am_fade: float = clampf(am_ut / 0.35, 0.0, 1.0)
			var am_zrx: float = 214.0 + 4.0 * sin(_pulse_t * 9.0)
			_draw_world_ellipse(am_zc, am_zrx, am_zrx * PERSP_Y, Color(0.24, 0.86, 1.0, 0.07 * am_fade))
			for azi in range(3):
				var aza0: float = -_pulse_t * 2.1 + float(azi) * (TAU / 3.0)
				_draw_world_ellipse_arc(am_zc, am_zrx, am_zrx * PERSP_Y, Color(0.06, 0.16, 0.28, 0.56 * am_fade), 3.4, 14, aza0, aza0 + 1.15)
				var az_col: Color = Color(0.46, 0.94, 1.0, 0.78 * am_fade) if (azi % 2 == 0) else Color(1.0, 0.90, 0.44, 0.72 * am_fade)
				_draw_world_ellipse_arc(am_zc, am_zrx, am_zrx * PERSP_Y, az_col, 2.0, 14, aza0, aza0 + 1.15)
				var az_pt: Vector2 = am_zc + Vector2(cos(aza0 + 0.575) * am_zrx, sin(aza0 + 0.575) * am_zrx * PERSP_Y)
				_draw_world_diamond(az_pt, 3.8, Color(0.76, 0.96, 1.0, 0.88 * am_fade), Color(0.06, 0.20, 0.34, 0.88 * am_fade), 1.0, aza0)
	else:
		for vi in range(3):
			var v_ang: float = _pulse_t * 0.85 + float(vi) * (TAU / 3.0)
			var v_pt: Vector2 = h_foot + Vector2(cos(v_ang) * 27.0, sin(v_ang) * (27.0 * PERSP_Y))
			_draw_world_diamond(v_pt, 4.4, crest_hi, Color(0.18, 0.05, 0.24, 0.92), 1.2, v_ang)
		var sh_ut: float = float(hero.get("ult_fx_timer", 0.0))
		if sh_ut > 0.0:
			var sh_rx: float = 46.0 + 4.0 * sin(_pulse_t * 9.0)
			_draw_world_ellipse(h_foot, sh_rx, sh_rx * PERSP_Y, Color(0.58, 0.24, 0.96, 0.13))
			_draw_world_ellipse_arc(h_foot, sh_rx, sh_rx * PERSP_Y, Color(0.58, 0.98, 0.34, 0.78), 2.2, 30)
			for vi2 in range(4):
				var va: float = _pulse_t * 4.4 + float(vi2) * (PI * 0.5)
				var vp2: Vector2 = h_foot + Vector2(cos(va) * sh_rx * 0.85, sin(va) * sh_rx * 0.85 * PERSP_Y - 5.0 * abs(sin(_pulse_t * 6.0 + float(vi2))))
				draw_circle(vp2, 2.8, Color(0.75, 0.35, 1.0, 0.86))
	var h_lv_c: int = maxi(1, int(hero.get("lv", 1)))
	var xp_ov_c: int = int(relics_owned.get("xp_overdrive", 0))
	if h_lv_c >= 5:
		var cmd_rx: float = 34.0 + minf(12.0, float(h_lv_c - 5) * 1.1) + 1.4 * build_pulse
		_draw_world_ellipse(h_foot, cmd_rx, cmd_rx * PERSP_Y, Color(1.0, 0.84, 0.30, 0.06 + 0.03 * build_pulse))
		_draw_world_ellipse_arc(h_foot, cmd_rx, cmd_rx * PERSP_Y, Color(0.16, 0.08, 0.02, 0.42), 3.0, 36)
		_draw_world_ellipse_arc(h_foot, cmd_rx, cmd_rx * PERSP_Y, Color(1.0, 0.86, 0.32, 0.46 + 0.18 * build_pulse), 1.7, 36)
		if h_lv_c >= 10:
			var cr_rx: float = cmd_rx * 0.82
			for cr_i in range(2):
				var cr_a: float = _pulse_t * 0.85 + float(cr_i) * PI
				_draw_world_ellipse_arc(h_foot, cr_rx, cr_rx * PERSP_Y, Color(1.0, 0.92, 0.48, 0.54), 1.8, 12, cr_a, cr_a + 0.95)
		for ci in range(4):
			var c_ang: float = -_pulse_t * 0.55 + float(ci) * (PI * 0.5)
			var c_pt: Vector2 = h_foot + Vector2(cos(c_ang) * cmd_rx, sin(c_ang) * (cmd_rx * PERSP_Y))
			_draw_world_diamond(c_pt, 3.2, Color(1.0, 0.94, 0.54), Color(0.28, 0.14, 0.02, 0.88), 1.0, c_ang)
	if xp_ov_c > 0:
		var ov_rx: float = 41.0 + 2.0 * sin(_pulse_t * 4.5)
		for oi in range(2):
			var oa0: float = _pulse_t * 1.35 + float(oi) * PI
			_draw_world_ellipse_arc(h_foot, ov_rx, ov_rx * PERSP_Y, Color(0.45, 0.95, 1.0, 0.84), 2.0, 14, oa0, oa0 + 1.25)
			var os_pt: Vector2 = h_foot + Vector2(cos(oa0 + 0.62) * ov_rx, sin(oa0 + 0.62) * (ov_rx * PERSP_Y) - 4.0 * absf(sin(_pulse_t * 2.5 + float(oi))))
			_draw_world_diamond(os_pt, 3.8, Color(0.84, 0.99, 1.0), Color(0.10, 0.36, 0.52, 0.92), 1.0, oa0)
	if soul_overdrive_timer > 0.0:
		var so_spd: float = 10.5 if soul_overdrive_timer <= 3.5 else 6.5
		var so_p: float = 0.5 + 0.5 * sin(_pulse_t * so_spd)
		var so_rx: float = 47.0 + 3.0 * so_p
		_draw_world_ellipse_arc(h_foot, so_rx, so_rx * PERSP_Y, Color(0.46, 0.96, 1.0, 0.62 + 0.28 * so_p), 2.4, 36)
		_draw_world_ellipse_arc(h_foot, so_rx - 4.0, (so_rx - 4.0) * PERSP_Y, Color(1.0, 0.88, 0.36, 0.55 + 0.25 * so_p), 1.5, 32)
		for so_i in range(4):
			var so_a: float = _pulse_t * 2.2 + float(so_i) * (TAU * 0.25)
			var so_pt: Vector2 = h_foot + Vector2(cos(so_a) * so_rx, sin(so_a) * (so_rx * PERSP_Y))
			_draw_world_diamond(so_pt, 3.4, Color(0.84, 0.99, 1.0) if (so_i % 2 == 0) else Color(1.0, 0.92, 0.44), Color(0.08, 0.20, 0.34, 0.90), 1.0, so_a)

# Read only simulation clocks. No pose can start a cast or affect its cooldown.
# Ranged strips: idle 0–1, stride 2–3, shot/recoil 4–5, invoke/lift/release 6–8.
func _hero_frame(hid: String, frames: int, moving: bool, attack_left: float) -> int:
	var clock := float(hero["anim_t"])
	var cast_left := float(hero.get("ult_fx_timer", 0.0))
	if frames == 9 and RANGED_HERO_IDS.has(hid):
		if cast_left > 0.0:
			# Three pulses, measured from the *successful cast*, not global walk phase.
			var phase := fposmod(HERO_CAST_FX_TIME - cast_left, HERO_CAST_FX_TIME / 3.0)
			return 6 if phase < 0.13 else (7 if phase < 0.34 else 8)
		if attack_left > 0.0:
			return 4 if attack_left > 0.12 else 5
		if moving:
			return 2 + (int(clock * (1.55 if hero.get("dashing", false) else 1.0)) % 2)
		return int(clock * 0.20) % 2

	# Original blade spin and three-cell compatibility.
	if hid == "blademaster" and cast_left > 0.0 and frames >= 6:
		return 3 + (int(clock * 2.1) % 3)
	if attack_left > 0.0:
		return mini(1 if attack_left > 0.12 else 2, frames - 1)
	return (int(clock) % mini(3, frames)) if moving else 0

func _draw_hero_upright(hid_cur: String, hmeta: Dictionary, hpos_s: Vector2, hpos_draw: Vector2, htgt_s: Vector2, hero_moving: bool, atk_anim_t: float) -> void:
	var crest_main: Color = Color(1.0, 0.34, 0.18)
	var crest_hi: Color = Color(1.0, 0.88, 0.34)
	if hid_cur == "archmage":
		crest_main = Color(0.36, 0.86, 1.0)
		crest_hi = Color(0.84, 0.97, 1.0)
	elif hid_cur == "shadow_hunter":
		crest_main = Color(0.76, 0.38, 1.0)
		crest_hi = Color(0.42, 0.98, 0.52)

	if hero_moving:
		var move_dir: Vector2 = (htgt_s - hpos_s).normalized()
		var is_dashing: bool = bool(hero.get("dashing", false))
		var trail_cnt: int = 4 if is_dashing else 2
		for ti in range(trail_cnt):
			var t_frac: float = float(ti + 1) / float(trail_cnt + 1)
			var t_dist: float = (14.0 + float(ti) * 12.0) if is_dashing else (10.0 + float(ti) * 8.0)
			var t_pt: Vector2 = hpos_s - move_dir * t_dist + Vector2(0.0, 6.0)
			if is_dashing:
				var perp_m: Vector2 = Vector2(-move_dir.y, move_dir.x)
				var off_l: Vector2 = perp_m * (7.0 if (ti % 2 == 0) else -7.0)
				draw_line(t_pt + off_l, t_pt + off_l - move_dir * 18.0, Color(0.12, 0.06, 0.02, 0.54 * (1.0 - t_frac)), 4.4)
				draw_line(t_pt + off_l, t_pt + off_l - move_dir * 18.0, Color(crest_hi.r, crest_hi.g, crest_hi.b, 0.72 * (1.0 - t_frac)), 2.6)
				_draw_world_ellipse(t_pt + Vector2(0.0, 6.0), 10.0 * (1.0 - t_frac * 0.5), 10.0 * (1.0 - t_frac * 0.5) * PERSP_Y, Color(crest_main.r, crest_main.g, crest_main.b, 0.24 * (1.0 - t_frac)))
			else:
				_draw_world_ellipse(t_pt + Vector2(0.0, 9.0), 4.0 * (1.0 - t_frac * 0.35), 4.0 * (1.0 - t_frac * 0.35) * PERSP_Y, Color(crest_hi.r, crest_hi.g, crest_hi.b, 0.32 * (1.0 - t_frac)))

	var hanim: Texture2D = _get_tex(str(hmeta["anim"]))
	var h_flip: bool = float(hero["facing"]) < 0.0
	if bool(hero.get("dashing", false)) and hanim != null:
		var hpos_g: Vector2 = hero["pos"]
		var htgt_g: Vector2 = hero["target_pos"]
		var mdir_g: Vector2 = (htgt_g - hpos_g).normalized()
		var hf_g: int = maxi(1, int(round(float(hanim.get_width()) / maxf(1.0, float(hanim.get_height())))))
		var fi_g: int = _hero_frame(hid_cur, hf_g, true, atk_anim_t)
		var g_tint: Color = Color(0.50, 0.90, 1.0) if hid_cur == "archmage" else (Color(0.68, 0.96, 0.56) if hid_cur == "shadow_hunter" else Color(1.0, 0.72, 0.42))
		for gi in range(2, 0, -1):
			var g_pos: Vector2 = hpos_draw - mdir_g * (float(gi) * 18.0)
			_draw_strip_frame(hanim, g_pos, hf_g, fi_g, 66.0, h_flip, Color(g_tint.r, g_tint.g, g_tint.b, 0.34 / float(gi)))
	if soul_overdrive_timer > 0.0 and cam_zoom >= 0.48:
		for sw_i in range(2):
			var sw_ph: float = fposmod(_pulse_t * 1.35 + float(sw_i) * 0.5, 1.0)
			var sw_a: float = sin(sw_ph * PI)
			var sw_pt: Vector2 = hpos_draw + Vector2((18.0 if sw_i == 0 else -18.0) * cos(sw_ph * TAU), 12.0 - sw_ph * 46.0)
			_draw_world_diamond(sw_pt, 3.2, Color(0.56, 0.98, 1.0, 0.88 * sw_a) if sw_i == 0 else Color(1.0, 0.90, 0.42, 0.88 * sw_a), Color(0.08, 0.16, 0.28, 0.82 * sw_a), 1.0)
	if cam_zoom > 0.55:
		if hid_cur == "archmage":
			for mi in range(2):
				var mang: float = _pulse_t * 2.4 + float(mi) * PI
				if sin(mang) < 0.0:
					var mpt: Vector2 = hpos_draw + Vector2(cos(mang) * 26.0, sin(mang) * 11.0 - 10.0)
					_draw_world_diamond(mpt, 3.8, Color(0.54, 0.90, 1.0, 0.78), Color(0.10, 0.24, 0.42, 0.85), 1.2)
		elif not hero_moving and hid_cur == "blademaster":
			for mi in range(2):
				var mang: float = _pulse_t * 2.0 + float(mi) * PI
				if sin(mang) < 0.0:
					var mph: float = fposmod(_pulse_t * 0.85 + float(mi) * 0.5, 1.0)
					var mpt: Vector2 = hpos_draw + Vector2(cos(mang) * 22.0, 6.0 - mph * 34.0)
					var ma: float = sin(mph * PI)
					draw_circle(mpt, 3.2, Color(1.0, 0.54, 0.16, 0.72 * ma))
					draw_circle(mpt, 1.5, Color(1.0, 0.94, 0.58, 0.90 * ma))
		elif not hero_moving and hid_cur == "shadow_hunter":
			for mi in range(2):
				var mang: float = _pulse_t * 1.9 + float(mi) * PI
				if sin(mang) < 0.0:
					var mpt: Vector2 = hpos_draw + Vector2(cos(mang) * 24.0, sin(mang) * 12.0 * PERSP_Y - 12.0)
					draw_circle(mpt, 3.6, Color(0.76, 0.38, 1.0, 0.52))
					draw_circle(mpt, 1.9, Color(0.46, 0.98, 0.54, 0.82))
	if hanim != null:
		var hframes: int = maxi(1, int(round(float(hanim.get_width()) / maxf(1.0, float(hanim.get_height())))))
		var hf_idx := _hero_frame(hid_cur, hframes, hero_moving, atk_anim_t)
		var h_mod: Color = Color.WHITE
		if atk_anim_t > 0.0:
			h_mod = h_mod.lerp(Color(1.24, 1.18, 1.06), clampf(atk_anim_t / 0.24, 0.0, 1.0) * 0.55)
		elif float(hero.get("ult_fx_timer", 0.0)) > 0.0:
			var h_ult_tint: Color = Color(0.50, 0.90, 1.0) if hid_cur == "archmage" else (Color(0.68, 0.96, 0.56) if hid_cur == "shadow_hunter" else Color(1.0, 0.72, 0.42))
			h_mod = h_mod.lerp(h_ult_tint.lightened(0.25), 0.22 * (0.5 + 0.5 * sin(_pulse_t * 10.0)))
		_draw_strip_frame(hanim, hpos_draw, hframes, hf_idx, 66.0, h_flip, h_mod)
	else:
		_draw_tex_keep_aspect(_get_tex(str(hmeta["portrait"])), hpos_draw, 64.0, h_flip, Color.WHITE, 0.58)
	if cam_zoom > 0.55:
		if hid_cur == "archmage":
			for mi in range(2):
				var mang_f: float = _pulse_t * 2.4 + float(mi) * PI
				if sin(mang_f) >= 0.0:
					var mpt_f: Vector2 = hpos_draw + Vector2(cos(mang_f) * 26.0, sin(mang_f) * 11.0 - 10.0)
					_draw_world_diamond(mpt_f, 4.4, Color(0.76, 0.96, 1.0, 0.92), Color(0.10, 0.24, 0.42, 0.92), 1.3)
		elif not hero_moving and hid_cur == "blademaster":
			for mi in range(2):
				var mang_f: float = _pulse_t * 2.0 + float(mi) * PI
				if sin(mang_f) >= 0.0:
					var mph_f: float = fposmod(_pulse_t * 0.85 + float(mi) * 0.5, 1.0)
					var mpt_f: Vector2 = hpos_draw + Vector2(cos(mang_f) * 22.0, 6.0 - mph_f * 34.0)
					var ma_f: float = sin(mph_f * PI)
					draw_circle(mpt_f, 3.6, Color(1.0, 0.54, 0.16, 0.82 * ma_f))
					draw_circle(mpt_f, 1.8, Color(1.0, 0.94, 0.58, 0.95 * ma_f))
		elif not hero_moving and hid_cur == "shadow_hunter":
			for mi in range(2):
				var mang_f: float = _pulse_t * 1.9 + float(mi) * PI
				if sin(mang_f) >= 0.0:
					var mpt_f: Vector2 = hpos_draw + Vector2(cos(mang_f) * 24.0, sin(mang_f) * 12.0 * PERSP_Y - 12.0)
					draw_circle(mpt_f, 4.0, Color(0.76, 0.38, 1.0, 0.62))
					draw_circle(mpt_f, 2.2, Color(0.46, 0.98, 0.54, 0.92))

	if atk_anim_t > 0.0:
		var sw_prog: float = clampf(atk_anim_t / 0.24, 0.0, 1.0)
		var l_dir: Vector2 = hero.get("atk_lunge_dir", Vector2.RIGHT) as Vector2
		var l_ang: float = l_dir.angle()
		if hid_cur == "blademaster":
			_draw_world_ellipse_arc(hpos_draw + Vector2(0.0, 2.0), 34.0, 34.0 * 0.76, Color(1.0, 0.42, 0.16, 0.78 * sw_prog), 5.5, 18, l_ang - 1.05, l_ang + 1.05)
			_draw_world_ellipse_arc(hpos_draw + Vector2(0.0, 2.0), 36.0, 36.0 * 0.76, Color(1.0, 0.94, 0.52, 0.90 * sw_prog), 2.4, 16, l_ang - 0.85, l_ang + 0.85)
		elif hid_cur == "archmage":
			var cast_pt: Vector2 = hpos_draw + Vector2(float(hero["facing"]) * 14.0, -14.0)
			draw_circle(cast_pt, 11.0 * sw_prog, Color(0.42, 0.90, 1.0, 0.38 * sw_prog))
			_draw_world_diamond(cast_pt, 7.5 * sw_prog, Color(0.88, 0.98, 1.0, 0.85 * sw_prog), crest_main, 1.3, _pulse_t * 4.0)
		else:
			var hex_pt: Vector2 = hpos_draw + Vector2(float(hero["facing"]) * 14.0, -12.0)
			_draw_world_ellipse_arc(hex_pt, 13.0 * sw_prog, 13.0 * sw_prog * PERSP_Y, Color(0.46, 0.98, 0.50, 0.78 * sw_prog), 2.2, 16)
			_draw_world_diamond(hex_pt, 6.5 * sw_prog, Color(0.84, 0.44, 1.0, 0.88 * sw_prog), Color(0.14, 0.05, 0.18, 0.9), 1.2, -_pulse_t * 3.5)

func _draw_hero_level_pill(font: Font, hid_cur: String, hpos_s: Vector2, build_pulse: float) -> void:
	if font == null:
		return
	var xp_ov_p: int = int(relics_owned.get("xp_overdrive", 0))
	var h_lbl: String = ("Lv.%d ★%d" % [int(hero["lv"]), xp_ov_p]) if xp_ov_p > 0 else ("Lv.%d" % int(hero["lv"]))
	var pw: float = maxf(44.0, float(h_lbl.length()) * 7.8 + 18.0)
	var ph: float = 16.0
	var pr: Rect2 = Rect2(hpos_s.x - pw * 0.5, hpos_s.y + 25.0, pw, ph)
	var ult_ready: bool = float(hero.get("ult_cd", 1.0)) <= 0.0
	var gem_c: Color = Color(1.0, 0.36, 0.20) if hid_cur == "blademaster" else (Color(0.38, 0.88, 1.0) if hid_cur == "archmage" else Color(0.50, 0.98, 0.54))
	draw_rect(Rect2(pr.position + Vector2(0.0, 1.8), pr.size), Color(0.06, 0.03, 0.01, 0.74))
	draw_rect(pr, Color(0.24, 0.13, 0.06, 0.96))
	draw_rect(Rect2(pr.position.x + 1.5, pr.position.y + 1.5, pr.size.x - 3.0, pr.size.y * 0.42), Color(0.50, 0.30, 0.14, 0.38))
	var rim_c: Color = Color(0.48, 0.94, 1.0, 0.88 + 0.12 * build_pulse) if xp_ov_p > 0 else (Color(1.0, 0.90, 0.36, 0.86 + 0.14 * build_pulse) if ult_ready else Color(0.90, 0.70, 0.26, 0.92))
	draw_rect(pr.grow(0.8), Color(0.12, 0.05, 0.02, 0.94), false, 1.2)
	draw_rect(pr, rim_c, false, 1.5)
	var gp: Vector2 = Vector2(pr.position.x + 7.5, pr.position.y + ph * 0.5)
	draw_circle(gp, 3.4, Color(0.10, 0.04, 0.02, 0.95))
	draw_circle(gp, 2.4, gem_c)
	draw_string_outline(font, Vector2(pr.position.x + 11.5, pr.position.y + ph - 3.6), h_lbl, HORIZONTAL_ALIGNMENT_CENTER, pw - 14.0, 11, 3, Color(0.12, 0.05, 0.02, 0.98))
	draw_string(font, Vector2(pr.position.x + 11.5, pr.position.y + ph - 3.6), h_lbl, HORIZONTAL_ALIGNMENT_CENTER, pw - 14.0, 11, Color(1.0, 0.94, 0.56))

func _pack_ysort_key(foot_y: float, kind_code: int, idx: int) -> int:
	var y_q: int = maxi(0, int(round((foot_y + 1024.0) * 10.0)))
	return (y_q << 17) | ((kind_code & 0x7) << 14) | (idx & 0x3fff)

func _draw() -> void:
	var font: Font = I18n.main_font if I18n.main_font != null else ThemeDB.fallback_font
	var vw: float = _vp_w()
	var vh: float = _vp_h()
	var vis_tl: Vector2 = screen_to_world(Vector2.ZERO)
	var vis_br: Vector2 = screen_to_world(Vector2(vw, vh))
	var cull_rect: Rect2 = Rect2(vis_tl - Vector2(120.0, 120.0), (vis_br - vis_tl) + Vector2(240.0, 240.0))

	var terrain_path: String = "res://assets/maps/tile_grass.png"
	if chapter_tier == 1:
		terrain_path = "res://assets/maps/tile_snow.png"
	elif chapter_tier == 2:
		terrain_path = "res://assets/maps/tile_lava.png"

	_draw_kick_px = _frame_kick_px
	_sync_static_layer_xform()
	_apply_world_draw_xform()

	var bg_tex: Texture2D = _get_tex(terrain_path)
	var tw: float = 512.0 if cam_zoom < 0.58 else 256.0
	var bg_tint: Color = FIELD_TINT[chapter_tier]
	var view := Rect2(vis_tl, vis_br - vis_tl)
	if _biome.place_tile(bg_tex, view, Vector2(vw, vh), tw, bg_tint, chapter_tier, biome_quality):
		if cam_zoom >= 0.36:
			_biome.draw_ambient(self, view, chapter_tier, biome_quality)

	# Static terrain accents, heraldry, roads, curbs, and bridge causeways are
	# baked once into _static_layer (child behind Arena._draw()). Only dynamic
	# overview horizon blend and Ch.2 animated econ zone overlay draw per frame.
	_draw_far_scenery(vis_tl, vis_br)

	if chapter_tier == 2:
		var ez_r: Rect2 = Rect2(1610.0, 112.0, 1260.0, 484.0)
		var ez_act: float = clampf(_econ_zone_bonus / 0.18, 0.0, 1.0)
		var ez_pulse: float = 0.5 + 0.5 * sin(_pulse_t * 2.8)
		draw_rect(ez_r, Color(1.0, 0.78, 0.18, 0.07 + ez_act * (0.045 + 0.025 * ez_pulse)))
		draw_rect(ez_r.grow(-5.0), Color(1.0, 0.84, 0.28, 0.26 + ez_act * (0.20 + 0.12 * ez_pulse)), false, 1.4 + ez_act * 0.8)
		var c_len: float = 22.0 + ez_act * 6.0
		for ci_e in range(4):
			var sx: float = 1.0 if (ci_e == 0 or ci_e == 3) else -1.0
			var sy: float = 1.0 if (ci_e < 2) else -1.0
			var cpt_e: Vector2 = Vector2(ez_r.position.x if sx > 0.0 else ez_r.end.x, ez_r.position.y if sy > 0.0 else ez_r.end.y)
			draw_line(cpt_e, cpt_e + Vector2(sx * c_len, 0.0), Color(0.18, 0.09, 0.03, 0.78), 4.6)
			draw_line(cpt_e, cpt_e + Vector2(0.0, sy * c_len), Color(0.18, 0.09, 0.03, 0.78), 4.6)
			draw_line(cpt_e, cpt_e + Vector2(sx * c_len, 0.0), Color(1.0, 0.86, 0.34, 0.90), 2.2)
			draw_line(cpt_e, cpt_e + Vector2(0.0, sy * c_len), Color(1.0, 0.86, 0.34, 0.90), 2.2)
			_draw_world_diamond(cpt_e, 4.2 + ez_act * 1.4, Color(1.0, 0.92, 0.48), Color(0.18, 0.09, 0.03, 0.92), 1.2)
		if ez_act > 0.01 and cam_zoom >= 0.42:
			var ez_inner: Rect2 = ez_r.grow(-5.0)
			for bi_ez in range(4):
				var bt_ez: float = fposmod(_forge_clock * 0.22 + float(bi_ez) * 0.25, 1.0)
				var bx_ez: float = lerpf(ez_inner.position.x, ez_inner.end.x, bt_ez if bi_ez % 2 == 0 else (1.0 - bt_ez))
				var by_ez: float = ez_inner.position.y if bi_ez < 2 else ez_inner.end.y
				var bpt_ez: Vector2 = Vector2(bx_ez, by_ez)
				if cull_rect.has_point(bpt_ez):
					draw_circle(bpt_ez, 3.6 + 1.4 * ez_act, Color(1.0, 0.88, 0.32, 0.26 * ez_act))
					_draw_world_diamond(bpt_ez, 2.8 + 0.8 * ez_act, Color(1.0, 0.96, 0.66, 0.92), Color(0.22, 0.11, 0.03, 0.85), 1.0)
		if font != null and cam_zoom >= 0.45:
			var ez_lbl_c: Vector2 = Vector2(ez_r.position.x + ez_r.size.x * 0.5, ez_r.position.y + 15.0)
			if cull_rect.has_point(ez_lbl_c):
				var ez_pct: int = int(round(_econ_zone_bonus * 100.0))
				var ez_txt: String = ("✦ Gold Zone +%d%%" % ez_pct) if I18n.lang == "en" else (("✦ 金礦區 +%d%%" % ez_pct) if I18n.lang == "zh_tw" else ("✦ 金矿区 +%d%%" % ez_pct))
				if ez_pct <= 0:
					ez_txt = "✦ Gold Zone +0%" if I18n.lang == "en" else ("✦ 金礦區 · 建塔增收" if I18n.lang == "zh_tw" else "✦ 金矿区 · 建塔增收")
				var ez_tw: float = clampf(font.get_string_size(ez_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 22.0, 128.0, 220.0)
				var ez_pr: Rect2 = Rect2(ez_lbl_c.x - ez_tw * 0.5, ez_lbl_c.y - 10.5, ez_tw, 21.0)
				var ez_a: float = 0.88 if ez_pct > 0 else 0.66
				draw_rect(ez_pr, Color(0.16, 0.09, 0.03, 0.74 * ez_a), true)
				draw_rect(ez_pr, Color(1.0, 0.84, 0.30, (0.72 + 0.24 * ez_pulse) * ez_a), false, 1.4)
				draw_string_outline(font, Vector2(ez_lbl_c.x - 120.0, ez_lbl_c.y + 4.2), ez_txt, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 12, 3, Color(0.12, 0.06, 0.02, 0.96 * ez_a))
				draw_string(font, Vector2(ez_lbl_c.x - 120.0, ez_lbl_c.y + 4.2), ez_txt, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 12, Color(1.0, 0.92, 0.50, ez_a) if ez_pct > 0 else Color(0.92, 0.84, 0.64, ez_a))

	for fp in _fusion_pairs:
		var ia: int = int(fp["a"])
		var ib: int = int(fp["b"])
		if ia < pads.size() and ib < pads.size():
			var fa_p: Vector2 = (pads[ia]["pos"] as Vector2) + Vector2(0.0, 8.0)
			var fb_p: Vector2 = (pads[ib]["pos"] as Vector2) + Vector2(0.0, 8.0)
			var sel_pair: bool = (ia == selected_pad or ib == selected_pad)
			var hov_pair: bool = sel_pair and (ia == fusion_highlight_pad or ib == fusion_highlight_pad)
			var fcol: Color = fp["col"]
			var la: float = 0.96 if hov_pair else (0.78 if sel_pair else 0.34)
			draw_line(fa_p, fb_p, Color(0.16, 0.08, 0.02, la * 0.65), 5.6 if hov_pair else (4.4 if sel_pair else 2.8))
			draw_line(fa_p, fb_p, Color(1.0, 0.88, 0.34, la) if not hov_pair else fcol.lightened(0.25), 3.0 if hov_pair else (2.2 if sel_pair else 1.4))
			if sel_pair:
				for dm_i in range(2):
					var dm_t: float = fposmod(_pulse_t * 0.68 + float(dm_i) * 0.5, 1.0)
					var dm_pt: Vector2 = fa_p.lerp(fb_p, dm_t)
					_draw_world_diamond(dm_pt, 4.4 if hov_pair else 3.6, fcol.lightened(0.35), Color(0.16, 0.08, 0.02, 0.92), 1.2, _pulse_t * 3.0)
	if selected_pad >= 0 and selected_pad < pads.size():
		var sp: Dictionary = pads[selected_pad]
		var spos: Vector2 = sp["pos"]
		var sel_tid: String = str(sp["tower_id"])
		if sel_tid != "":
			var st_info: Dictionary = get_pad_tower_stats(selected_pad)
			var rng_show: float = float(st_info.get("range", 230.0))
			_draw_tactical_range_compass(spos, rng_show, str(sp["mythic_id"]) != "" or bool(sp["vip"]))
			var focus_en: Dictionary = tower_focus(selected_pad)
			if not focus_en.is_empty():
				var fpos: Vector2 = focus_en["pos"]
				var f_pulse: float = 0.5 + 0.5 * sin(_pulse_t * 6.0)
				draw_dashed_line(spos + Vector2(0.0, -10.0), fpos, Color(0.10, 0.22, 0.12, 0.55), 3.6, 8.0)
				draw_dashed_line(spos + Vector2(0.0, -10.0), fpos, Color(0.46, 0.98, 0.62, 0.88), 1.8, 8.0)
				var f_rad: float = 19.0 + 3.0 * f_pulse
				_draw_world_ellipse_arc(fpos + Vector2(0.0, 12.0), f_rad, f_rad * PERSP_Y, Color(0.10, 0.22, 0.12, 0.72), 3.8, 24)
				_draw_world_ellipse_arc(fpos + Vector2(0.0, 12.0), f_rad, f_rad * PERSP_Y, Color(0.46, 0.98, 0.62, 0.94), 2.0, 24)
				for ti_f in range(4):
					var ta_f: float = _pulse_t * 1.4 + float(ti_f) * (PI * 0.5)
					var tp_f: Vector2 = fpos + Vector2(cos(ta_f) * f_rad, 12.0 + sin(ta_f) * f_rad * PERSP_Y)
					_draw_world_diamond(tp_f, 3.0, Color(0.86, 1.0, 0.76), Color(0.08, 0.24, 0.12, 0.92), 1.0, ta_f)
		for oi in range(pads.size()):
			if oi == selected_pad:
				continue
			var op: Dictionary = pads[oi]
			if spos.distance_to(op["pos"]) <= 275.0 and str(op["tower_id"]) != "":
				var opos: Vector2 = op["pos"]
				draw_dashed_line(spos + Vector2(0.0, 8.0), opos + Vector2(0.0, 8.0), Color(0.16, 0.08, 0.02, 0.65), 4.2, 8.0)
				draw_dashed_line(spos + Vector2(0.0, 8.0), opos + Vector2(0.0, 8.0), Color(1.0, 0.88, 0.30, 0.94), 2.4, 8.0)

	_ysort_keys.clear()
	var build_pulse: float = 0.5 + 0.5 * sin(_pulse_t * 3.6)

	var pad_stone: Texture2D = _get_tex("res://assets/maps/props/prop_pad_stone.png")
	var pad_gold: Texture2D = _get_tex("res://assets/maps/props/prop_pad_gold.png")
	for pi in range(pads.size()):
		var p: Dictionary = pads[pi]
		var spt: Vector2 = p["pos"]
		if not cull_rect.has_point(spt):
			continue
		var tid: String = str(p["tower_id"])
		var mid: String = str(p["mythic_id"])
		var occupied: bool = tid != ""
		var plinth_c: Vector2 = (spt + Vector2(0.0, 10.0)) if occupied else (spt + Vector2(0.0, 4.0))
		var ink_sh: Color = Color(0.05, 0.10, 0.18) if chapter_tier == 1 else Color(0.11, 0.07, 0.06)
		if occupied:
			var pl_rx: float = 35.5 if mid != "" else 33.0
			_draw_world_ellipse(plinth_c + Vector2(0.0, 9.5), pl_rx, pl_rx * PERSP_Y, Color(ink_sh, 0.38))
			_draw_world_ellipse(plinth_c + Vector2(0.0, 7.5), 25.5, 25.5 * PERSP_Y, Color(ink_sh, 0.24))
		else:
			_draw_world_ellipse(plinth_c + Vector2(0.0, 8.5), 29.5, 29.5 * PERSP_Y, Color(ink_sh, 0.35))
		_draw_pad_special_halos(plinth_c, bool(p["vip"]), bool(p["econ_zone"]), build_pulse)
		var ptex_pad: Texture2D = pad_gold if bool(p["vip"]) else pad_stone
		var plinth_h: float = (60.0 if mid != "" else 58.0) if occupied else 54.0
		var pad_tint: Color = Color.WHITE
		if chapter_tier == 1:
			pad_tint = Color(0.95, 0.98, 1.0) if bool(p["vip"]) else Color(0.88, 0.95, 1.0)
		elif chapter_tier == 2:
			pad_tint = Color(1.0, 0.93, 0.86) if bool(p["vip"]) else Color(0.92, 0.80, 0.76)
		if ptex_pad != null:
			_draw_tex_keep_aspect(ptex_pad, plinth_c, plinth_h, false, pad_tint, 0.5)
		else:
			var fb_col: Color = Color(0.85, 0.72, 0.24) if bool(p["vip"]) else Color(0.34, 0.37, 0.40)
			_draw_world_ellipse(plinth_c + Vector2(0.0, 4.0), 27.0, 27.0 * PERSP_Y, fb_col.darkened(0.35))
			_draw_world_ellipse(plinth_c, 26.0, 26.0 * PERSP_Y, fb_col)
		if cam_zoom >= 0.42:
			var bm_rx: float = 28.5 if occupied else 26.5
			if chapter_tier == 1:
				_draw_world_ellipse_arc(plinth_c + Vector2(0.0, -1.0), bm_rx, bm_rx * PERSP_Y, Color(0.88, 0.97, 1.0, 0.52), 2.0, 16, PI * 1.12, PI * 1.88)
				if pi % 2 == 0:
					var fg_a: float = 0.55 + 0.35 * sin(_pulse_t * 2.2 + float(pi) * 1.3)
					_draw_world_diamond(plinth_c + Vector2(-bm_rx * 0.62, bm_rx * PERSP_Y * 0.42), 2.4, Color(0.86, 0.99, 1.0, 0.72 * fg_a), Color(0.14, 0.38, 0.56, 0.68 * fg_a), 0.9)
			elif chapter_tier == 2:
				var eg_p: float = 0.45 + 0.55 * sin(_pulse_t * 2.6 + float(pi) * 1.1)
				_draw_world_ellipse_arc(plinth_c + Vector2(0.0, 3.2), bm_rx + 1.0, (bm_rx + 1.0) * PERSP_Y, Color(1.0, 0.42, 0.10, 0.26 + 0.22 * eg_p), 2.2, 16, PI * 0.14, PI * 0.86)
				_draw_world_ellipse_arc(plinth_c + Vector2(0.0, 2.8), bm_rx, bm_rx * PERSP_Y, Color(1.0, 0.84, 0.34, 0.22 * eg_p), 1.1, 14, PI * 0.24, PI * 0.76)
		if not occupied and gold >= 85:
			var r_top: Vector2 = plinth_c + Vector2(0.0, -2.0)
			var r_rdy: float = 25.0 + 1.4 * build_pulse
			var r_rdy_y: float = r_rdy * PAD_RING_PERSP_Y
			_draw_world_ellipse(r_top, 17.5, 17.5 * PAD_RING_PERSP_Y, Color(0.32, 0.96, 0.58, 0.08 + 0.06 * build_pulse))
			_draw_world_ellipse_arc(r_top, r_rdy, r_rdy_y, Color(0.08, 0.20, 0.12, 0.48), 3.4, 32)
			_draw_world_ellipse_arc(r_top, r_rdy, r_rdy_y, Color(0.42, 0.98, 0.64, 0.30 + 0.34 * build_pulse), 2.0, 32)
			var plus_a: float = 0.55 + 0.35 * build_pulse
			draw_line(r_top + Vector2(-6.0, 0.0), r_top + Vector2(6.0, 0.0), Color(0.10, 0.18, 0.10, 0.78 * plus_a), 4.2)
			draw_line(r_top + Vector2(0.0, -4.2), r_top + Vector2(0.0, 4.2), Color(0.10, 0.18, 0.10, 0.78 * plus_a), 4.2)
			draw_line(r_top + Vector2(-5.4, 0.0), r_top + Vector2(5.4, 0.0), Color(0.58, 1.0, 0.72, plus_a), 2.2)
			draw_line(r_top + Vector2(0.0, -3.8), r_top + Vector2(0.0, 3.8), Color(0.58, 1.0, 0.72, plus_a), 2.2)
		if pi == fusion_highlight_pad and pi != selected_pad:
			var fh_rx: float = 36.0 + 2.4 * build_pulse
			_draw_world_ellipse_arc(plinth_c, fh_rx, fh_rx * PERSP_Y, Color(0.18, 0.08, 0.02, 0.85), 5.0, 36)
			_draw_world_ellipse_arc(plinth_c, fh_rx, fh_rx * PERSP_Y, Color(1.0, 0.76, 0.24, 0.96), 2.8, 36)
		if pi == selected_pad:
			var sel_rx: float = 34.0 + 1.2 * build_pulse
			var sel_ry: float = sel_rx * PERSP_Y
			_draw_world_ellipse_arc(plinth_c, sel_rx, sel_ry, Color(0.14, 0.07, 0.02, 0.85), 5.2, 40)
			_draw_world_ellipse_arc(plinth_c, sel_rx, sel_ry, Color(1.0, 0.90, 0.30, 0.98), 2.8, 40)
			for di in range(4):
				var d_ang: float = PI * 0.25 + float(di) * (PI * 0.5)
				var d_pt: Vector2 = plinth_c + Vector2(cos(d_ang) * sel_rx, sin(d_ang) * sel_ry)
				_draw_world_diamond(d_pt, 4.0, Color(1.0, 0.94, 0.48), Color(0.14, 0.06, 0.02, 0.95), 1.3, d_ang)
		if occupied:
			if mid != "" and int(p["ice_seal_hp"]) <= 0:
				_draw_mythic_pedestal_aura(plinth_c, mid, build_pulse)
			if (tid == "aura" or mid == "lunar_temple" or mid == "wither_altar") and int(p["ice_seal_hp"]) <= 0:
				var br_a: String = str(p["branch"])
				var aura_c: Color = Color(0.84, 0.62, 1.0, 0.30) if mid == "wither_altar" else (Color(1.0, 0.44, 0.20, 0.34) if (mid == "" and br_a == "war_drum") else Color(1.0, 0.86, 0.30, 0.32))
				var aura_rx: float = 44.0 + (6.0 * build_pulse if br_a == "war_drum" else 4.5 * build_pulse)
				if mid == "" and br_a == "war_drum":
					_draw_world_ellipse_arc(plinth_c, aura_rx, aura_rx * PERSP_Y, Color(0.24, 0.08, 0.04, 0.42), 3.6, 36)
				_draw_world_ellipse_arc(plinth_c, aura_rx, aura_rx * PERSP_Y, aura_c, 2.3, 36)
				_draw_world_ellipse_arc(plinth_c, aura_rx * 0.78, aura_rx * 0.78 * PERSP_Y, Color(aura_c.r, aura_c.g, aura_c.b, aura_c.a * 0.65), 1.4, 28)
				var rip_spd: float = 0.82 if (mid == "" and br_a == "war_drum") else 0.55
				var rip_t: float = fposmod(_pulse_t * rip_spd + float(pi) * 0.19, 1.0)
				var rip_r: float = lerpf(38.0, 68.0 if (mid == "" and br_a == "war_drum") else 62.0, rip_t)
				_draw_world_ellipse_arc(plinth_c, rip_r, rip_r * PERSP_Y, Color(aura_c.r, aura_c.g, aura_c.b, 0.30 * (1.0 - rip_t)), 1.6 if (mid == "" and br_a == "war_drum") else 1.4, 24)
				if mid == "" and br_a == "war_drum":
					var rip_t2: float = fposmod(rip_t + 0.35, 1.0)
					var rip_r2: float = lerpf(38.0, 64.0, rip_t2)
					_draw_world_ellipse_arc(plinth_c, rip_r2, rip_r2 * PERSP_Y, Color(1.0, 0.78, 0.34, 0.22 * (1.0 - rip_t2)), 1.2, 20)
				if pi == selected_pad:
					var buff_r: float = 280.0 * (1.10 if bool(p["vip"]) else 1.0) * (1.0 + float(_gem_bonuses.get("aura_range", 0.0)))
					for seg_a in range(6):
						var a_s0: float = _pulse_t * 0.32 + float(seg_a) * (TAU / 6.0)
						_draw_world_ellipse_arc(spt, buff_r, buff_r, Color(0.14, 0.07, 0.02, 0.42), 3.6, 12, a_s0, a_s0 + 0.62)
						_draw_world_ellipse_arc(spt, buff_r, buff_r, Color(aura_c.r, aura_c.g, aura_c.b, 0.62), 2.0, 12, a_s0, a_s0 + 0.62)
					for ni in range(pads.size()):
						if ni == pi:
							continue
						var np: Dictionary = pads[ni]
						if str(np["tower_id"]) != "" and int(np["ice_seal_hp"]) <= 0 and spt.distance_to(np["pos"]) <= buff_r:
							var npos: Vector2 = (np["pos"] as Vector2) + Vector2(0.0, 8.0)
							draw_dashed_line(plinth_c, npos, Color(0.14, 0.07, 0.02, 0.46), 3.4, 9.0)
							draw_dashed_line(plinth_c, npos, Color(aura_c.r, aura_c.g, aura_c.b, 0.78), 1.8, 9.0)
							_draw_world_diamond(npos + Vector2(0.0, -28.0 - 2.0 * build_pulse), 3.6, Color(aura_c.r, aura_c.g, aura_c.b, 0.95), Color(0.14, 0.06, 0.02, 0.92), 1.1)
				if mid == "" and br_a == "gold_totem":
					for ci_a in range(4):
						var ca_a: float = _pulse_t * 1.15 + float(ci_a) * (PI * 0.5)
						var cp_a: Vector2 = plinth_c + Vector2(cos(ca_a) * aura_rx * 0.88, sin(ca_a) * aura_rx * 0.88 * PERSP_Y)
						draw_circle(cp_a, 3.0, Color(0.20, 0.12, 0.02, 0.78))
						draw_circle(cp_a, 2.0, Color(1.0, 0.90, 0.36, 0.95))
			if int(p["ice_seal_hp"]) > 0:
				var mist_rx: float = 36.0 + 3.0 * build_pulse
				_draw_world_ellipse(plinth_c, mist_rx, mist_rx * PERSP_Y, Color(0.56, 0.92, 1.0, 0.26))
				_draw_world_ellipse_arc(plinth_c, 34.0, 34.0 * PERSP_Y, Color(0.76, 0.96, 1.0, 0.72), 2.0, 28)
			_ysort_keys.append(_pack_ysort_key(spt.y + 18.0, 1, pi))

	for tg in telegraphs:
		var tpos: Vector2 = tg["pos"]
		var trad: float = float(tg["radius"])
		var try_r: float = trad * PERSP_Y
		var tg_arch_d: int = int(tg.get("arch", 1 if bool(tg["ice"]) else 0))
		var t_prog: float = 1.0 - clampf(float(tg["t"]) / maxf(0.05, float(tg.get("max_t", 1.2))), 0.0, 1.0)
		var tcol: Color = Color(0.35, 0.88, 1.0, 0.24) if tg_arch_d == 1 else (Color(0.42, 0.92, 0.34, 0.22) if tg_arch_d == 2 else (Color(0.76, 0.38, 1.0, 0.24) if tg_arch_d == 3 else Color(1.0, 0.25, 0.22, 0.24)))
		var trim_tg: Color = Color(0.62, 0.96, 1.0, 0.82) if tg_arch_d == 1 else (Color(0.58, 0.98, 0.44, 0.84) if tg_arch_d == 2 else (Color(0.88, 0.56, 1.0, 0.86) if tg_arch_d == 3 else Color(1.0, 0.44, 0.28, 0.82)))
		_draw_world_ellipse(tpos, trad, try_r, tcol)
		_draw_world_ellipse(tpos, trad * t_prog, try_r * t_prog, Color(tcol.r, tcol.g, tcol.b, 0.22))
		_draw_world_ellipse_arc(tpos, trad, try_r, Color(0.14, 0.06, 0.03, 0.62), 4.6, 48)
		_draw_world_ellipse_arc(tpos, trad, try_r, trim_tg, 2.6, 48)
		_draw_world_ellipse_arc(tpos, trad * t_prog, try_r * t_prog, Color(0.14, 0.06, 0.03, 0.56), 3.2, 36)
		_draw_world_ellipse_arc(tpos, trad * t_prog, try_r * t_prog, Color(1.0, 0.96, 0.84, 0.88), 1.8, 36)
		for tk_i in range(4):
			var tk_a: float = float(tk_i) * (PI * 0.5) + _pulse_t * (0.9 if tg_arch_d == 1 else 0.5)
			var tk_p: Vector2 = tpos + Vector2(cos(tk_a) * trad, sin(tk_a) * try_r)
			_draw_world_diamond(tk_p, 3.8, trim_tg, Color(0.14, 0.06, 0.03, 0.92), 1.1, tk_a)

	for pt_g in particles:
		if str(pt_g.get("kind", "ring")) != "ring":
			continue
		var max_rg: float = float(pt_g["r"])
		if max_rg < 22.0:
			continue
		var alpha_g: float = clampf(float(pt_g["t"]) / maxf(0.01, float(pt_g.get("max_t", 0.25))), 0.0, 1.0)
		var base_cg: Color = pt_g["col"]
		var c_fadeg: Color = Color(base_cg.r, base_cg.g, base_cg.b, base_cg.a * alpha_g)
		var r_center_g: Vector2 = pt_g["pos"]
		if not cull_rect.grow(max_rg).has_point(r_center_g):
			continue
		var cur_rg: float = lerpf(max_rg * 0.35, max_rg, 1.0 - alpha_g)
		var cur_ryg: float = cur_rg * PERSP_Y
		_draw_world_ellipse(r_center_g, cur_rg * 1.12, cur_ryg * 1.12, Color(base_cg.r, base_cg.g, base_cg.b, 0.10 * alpha_g))
		_draw_world_ellipse(r_center_g, cur_rg, cur_ryg, Color(base_cg.r, base_cg.g, base_cg.b, 0.18 * alpha_g))
		if alpha_g > 0.55:
			var fl_k: float = (alpha_g - 0.55) / 0.45
			_draw_world_ellipse(r_center_g, cur_rg * 0.42, cur_ryg * 0.42, Color(1.0, 0.98, 0.90, 0.28 * fl_k))
		_draw_world_ellipse_arc(r_center_g, cur_rg, cur_ryg, Color(base_cg.r, base_cg.g, base_cg.b, 0.28 * alpha_g), 6.2, 44)
		_draw_world_ellipse_arc(r_center_g, cur_rg, cur_ryg, c_fadeg, 2.8, 44)
		if max_rg >= 130.0:
			_draw_world_ellipse_arc(r_center_g, cur_rg * 0.66, cur_ryg * 0.66, Color(base_cg.r, base_cg.g, base_cg.b, 0.55 * alpha_g), 1.8, 32)
		var r_style: int = int(pt_g.get("style", 0))
		if r_style == 1:
			_draw_world_ellipse(r_center_g, cur_rg * 0.55, cur_ryg * 0.55, Color(0.12, 0.07, 0.04, 0.36 * alpha_g))
			var smk_r: float = lerpf(4.0, 9.5, 1.0 - alpha_g)
			for sm_i in range(4):
				var sm_a: float = float(sm_i) * (PI * 0.5) + 0.4
				var sm_p: Vector2 = r_center_g + Vector2(cos(sm_a) * cur_rg * 0.72, sin(sm_a) * cur_ryg * 0.72 - (1.0 - alpha_g) * 8.0)
				draw_circle(sm_p, smk_r, Color(0.76, 0.66, 0.54, 0.34 * alpha_g))
		elif r_style == 2:
			_draw_world_ellipse_arc(r_center_g, cur_rg, cur_ryg, Color(0.08, 0.18, 0.28, 0.46 * alpha_g), 4.2, 32)
			for fr_i in range(4):
				var fr_a: float = float(fr_i) * (PI * 0.5) + 0.785
				var fr_p: Vector2 = r_center_g + Vector2(cos(fr_a) * cur_rg * 0.85, sin(fr_a) * cur_ryg * 0.85)
				_draw_world_diamond(fr_p, 3.6 * alpha_g + 1.2, Color(0.84, 0.98, 1.0, 0.90 * alpha_g), Color(0.14, 0.38, 0.56, 0.82 * alpha_g), 1.0, fr_a)
		elif r_style == 3:
			if max_rg >= 60.0:
				_draw_world_ellipse(r_center_g, cur_rg * 0.62, cur_ryg * 0.62, Color(0.12, 0.34, 0.08, 0.24 * alpha_g))
			_draw_world_ellipse_arc(r_center_g, cur_rg, cur_ryg, Color(0.08, 0.16, 0.04, 0.52 * alpha_g), 4.2, 32)
			var ps_cnt: int = 5 if max_rg >= 60.0 else 3
			for ps_i in range(ps_cnt):
				var ps_a: float = float(ps_i) * (TAU / float(ps_cnt)) + 0.35
				var ps_rad_f: float = 0.58 if (ps_i % 2 == 0) else 0.36
				var ps_p: Vector2 = r_center_g + Vector2(cos(ps_a) * cur_rg * ps_rad_f, sin(ps_a) * cur_ryg * ps_rad_f - (1.0 - alpha_g) * (16.0 + float(ps_i % 2) * 5.0))
				draw_circle(ps_p, 3.4, Color(0.10, 0.22, 0.04, 0.72 * alpha_g))
				draw_circle(ps_p, 2.2, Color(0.62, 0.98, 0.28, 0.88 * alpha_g))
		elif r_style == 4:
			var star_r: float = lerpf(6.0, 14.0, 1.0 - alpha_g)
			_draw_world_diamond(r_center_g, star_r, Color(1.0, 0.94, 0.56, 0.92 * alpha_g), Color(0.18, 0.08, 0.02, 0.88 * alpha_g), 1.4, PI * 0.25)
			var sl_len: float = cur_rg * 0.90
			draw_line(r_center_g + Vector2(-sl_len, -sl_len * 0.55), r_center_g + Vector2(sl_len, sl_len * 0.55), Color(0.18, 0.08, 0.02, 0.72 * alpha_g), 3.4)
			draw_line(r_center_g + Vector2(-sl_len, -sl_len * 0.55), r_center_g + Vector2(sl_len, sl_len * 0.55), Color(1.0, 0.92, 0.44, 0.92 * alpha_g), 1.8)
			draw_line(r_center_g + Vector2(sl_len * 0.82, -sl_len * 0.55), r_center_g + Vector2(-sl_len * 0.82, sl_len * 0.55), Color(1.0, 0.98, 0.86, 0.85 * alpha_g), 1.4)
		elif r_style == 5:
			var blz_r: float = max_rg * (0.92 if alpha_g < 0.78 else lerpf(0.55, 0.92, (1.0 - alpha_g) / 0.22))
			var blz_ry: float = blz_r * PERSP_Y
			_draw_world_ellipse(r_center_g, blz_r, blz_ry, Color(0.68, 0.94, 1.0, 0.16 * alpha_g))
			_draw_world_ellipse_arc(r_center_g, blz_r, blz_ry, Color(0.08, 0.20, 0.34, 0.55 * alpha_g), 2.4, 32)
			for bsi in range(6):
				var bsa: float = float(bsi) * (TAU / 6.0) + 0.22
				var bsp0: Vector2 = r_center_g + Vector2(cos(bsa) * blz_r * 0.22, sin(bsa) * blz_ry * 0.22)
				var bsp1: Vector2 = r_center_g + Vector2(cos(bsa) * blz_r * 0.88, sin(bsa) * blz_ry * 0.88)
				draw_line(bsp0, bsp1, Color(0.84, 0.98, 1.0, 0.58 * alpha_g), 1.5, true)
				_draw_world_diamond(bsp1, 3.6, Color(0.88, 0.99, 1.0, 0.78 * alpha_g), Color(0.08, 0.22, 0.38, 0.75 * alpha_g), 1.0, bsa)
				var bg_a: float = bsa + 0.52 + (1.0 - alpha_g) * 0.9
				var bg_p: Vector2 = r_center_g + Vector2(cos(bg_a) * blz_r * 0.56, sin(bg_a) * blz_ry * 0.56)
				draw_circle(bg_p, 1.8, Color(0.92, 1.0, 1.0, 0.82 * alpha_g))
			var br_ang: float = -_pulse_t * 2.2
			_draw_world_ellipse_arc(r_center_g, blz_r * 0.56, blz_ry * 0.56, Color(0.76, 0.97, 1.0, 0.64 * alpha_g), 1.6, 20, br_ang, br_ang + PI * 1.15)
			if alpha_g > 0.55:
				var ic_fall: float = (1.0 - alpha_g) / 0.45
				for ici in range(3):
					var ic_x: float = (float(ici) - 1.0) * blz_r * 0.42
					var ic_p: Vector2 = r_center_g + Vector2(ic_x, lerpf(-96.0, -6.0, ic_fall) + float(ici % 2) * 14.0)
					draw_line(ic_p + Vector2(0.0, -18.0), ic_p, Color(0.08, 0.22, 0.38, 0.70 * alpha_g), 3.6, true)
					draw_line(ic_p + Vector2(0.0, -16.0), ic_p, Color(0.88, 0.99, 1.0, 0.92 * alpha_g), 1.8, true)
		elif r_style == 6:
			var th_r: float = max_rg * 0.62
			var th_ry: float = th_r * PERSP_Y
			_draw_world_ellipse(r_center_g, th_r, th_ry, Color(0.10, 0.06, 0.04, 0.38 * alpha_g))
			_draw_world_ellipse_arc(r_center_g, th_r * 0.96, th_ry * 0.96, Color(0.16, 0.08, 0.03, 0.74 * alpha_g), 2.8, 28)
			_draw_world_ellipse_arc(r_center_g, th_r * 0.82, th_ry * 0.82, Color(1.0, 0.86, 0.34, 0.72 * alpha_g), 2.0, 26)
			for ts_i in range(2):
				var ts_a: float = float(ts_i) * PI + (1.0 - alpha_g) * 2.4 + 0.6
				var ts_p: Vector2 = r_center_g + Vector2(cos(ts_a) * th_r * 0.90, sin(ts_a) * th_ry * 0.90)
				_draw_world_diamond(ts_p, 3.2, Color(1.0, 0.94, 0.52, 0.88 * alpha_g), Color(0.18, 0.08, 0.02, 0.82 * alpha_g), 1.0, ts_a)
			for thi in range(4):
				var tha: float = float(thi) * (PI * 0.5) + 0.35
				var th_mid: Vector2 = r_center_g + Vector2(cos(tha + 0.16) * th_r * 0.68, sin(tha + 0.16) * th_ry * 0.68)
				var th_tip: Vector2 = r_center_g + Vector2(cos(tha) * th_r * 1.18, sin(tha) * th_ry * 1.18)
				draw_line(r_center_g, th_mid, Color(0.10, 0.05, 0.02, 0.68 * alpha_g), 3.0, true)
				draw_line(th_mid, th_tip, Color(0.10, 0.05, 0.02, 0.60 * alpha_g), 2.2, true)
				draw_line(r_center_g, th_mid, Color(1.0, 0.82, 0.30, 0.78 * alpha_g), 1.3, true)
				draw_line(th_mid, th_tip, Color(1.0, 0.90, 0.44, 0.68 * alpha_g), 1.0, true)
		elif r_style == 7:
			var s_dir_g: Vector2 = pt_g.get("dir", Vector2.RIGHT)
			var s_perp_g: Vector2 = Vector2(-s_dir_g.y, s_dir_g.x)
			var s_tip: Vector2 = r_center_g + s_dir_g * (cur_rg * 0.85)
			var s_back: Vector2 = r_center_g - s_dir_g * (cur_rg * 0.45)
			draw_line(s_back, s_tip, Color(0.18, 0.09, 0.02, 0.78 * alpha_g), 4.0, true)
			draw_line(s_back, s_tip, Color(1.0, 0.94, 0.56, 0.96 * alpha_g), 2.0, true)
			draw_line(s_tip, s_tip - s_dir_g * 8.0 + s_perp_g * 6.5, Color(1.0, 0.86, 0.34, 0.88 * alpha_g), 1.8, true)
			draw_line(s_tip, s_tip - s_dir_g * 8.0 - s_perp_g * 6.5, Color(1.0, 0.86, 0.34, 0.88 * alpha_g), 1.8, true)
		elif r_style == 8:
			for shi in range(4):
				var sha: float = float(shi) * (PI * 0.5) + 0.42
				var sh_p0: Vector2 = r_center_g + Vector2(cos(sha) * cur_rg * 0.20, sin(sha) * cur_ryg * 0.20)
				var sh_p1: Vector2 = r_center_g + Vector2(cos(sha) * cur_rg * 1.05, sin(sha) * cur_ryg * 1.05)
				draw_line(sh_p0, sh_p1, Color(0.08, 0.22, 0.38, 0.78 * alpha_g), 3.4, true)
				draw_line(sh_p0, sh_p1, Color(0.88, 0.99, 1.0, 0.95 * alpha_g), 1.6, true)
				_draw_world_diamond(sh_p1, 3.4 * alpha_g + 1.0, Color(0.92, 1.0, 1.0, alpha_g), Color(0.10, 0.34, 0.54, 0.88 * alpha_g), 1.0, sha)
		elif r_style == 9:
			_draw_world_ellipse_arc(r_center_g, cur_rg * 0.76, cur_ryg * 0.76, Color(0.94, 0.98, 1.0, 0.82 * alpha_g), 1.6, 22)
			for eli in range(4):
				var ela: float = float(eli) * (PI * 0.5) + 0.35 + (1.0 - alpha_g) * 0.45
				var el0: Vector2 = r_center_g + Vector2(cos(ela) * cur_rg * 0.36, sin(ela) * cur_ryg * 0.36)
				var el1: Vector2 = r_center_g + Vector2(cos(ela + 0.24) * cur_rg * 0.78, sin(ela + 0.24) * cur_ryg * 0.78)
				var el2: Vector2 = r_center_g + Vector2(cos(ela - 0.12) * cur_rg * 1.12, sin(ela - 0.12) * cur_ryg * 1.12)
				draw_line(el0, el1, Color(0.10, 0.18, 0.38, 0.65 * alpha_g), 2.8, true)
				draw_line(el0, el1, Color(0.84, 0.95, 1.0, 0.92 * alpha_g), 1.3, true)
				draw_line(el1, el2, Color(1.0, 0.98, 0.88, 0.85 * alpha_g), 1.1, true)
		elif r_style == 10:
			_draw_world_ellipse_arc(r_center_g, cur_rg * 0.68, cur_ryg * 0.68, Color(c_fadeg.r, c_fadeg.g, c_fadeg.b, 0.62 * alpha_g), 2.0, 28)
			for wdi in range(4):
				var wda: float = float(wdi) * (PI * 0.5)
				var wdp: Vector2 = r_center_g + Vector2(cos(wda) * cur_rg * 0.96, sin(wda) * cur_ryg * 0.96)
				_draw_world_diamond(wdp, 3.0 * alpha_g + 1.0, Color(1.0, 0.92, 0.54, 0.88 * alpha_g), Color(0.18, 0.08, 0.02, 0.75 * alpha_g), 1.0, wda)
		elif r_style == 11:
			var lt_a: float = (1.0 - alpha_g) * 0.9
			_draw_world_ellipse_arc(r_center_g, cur_rg * 0.82, cur_ryg * 0.82, Color(0.18, 0.12, 0.24, 0.52 * alpha_g), 3.4, 14, lt_a, lt_a + 1.35)
			_draw_world_ellipse_arc(r_center_g, cur_rg * 0.82, cur_ryg * 0.82, Color(1.0, 0.96, 0.78, 0.90 * alpha_g), 1.8, 14, lt_a, lt_a + 1.35)
			_draw_world_ellipse_arc(r_center_g, cur_rg * 0.82, cur_ryg * 0.82, Color(0.84, 0.90, 1.0, 0.82 * alpha_g), 1.6, 14, lt_a + PI, lt_a + PI + 1.35)
			_draw_world_diamond(r_center_g, 5.2 * alpha_g + 1.4, Color(1.0, 0.98, 0.88, alpha_g), Color(0.20, 0.14, 0.28, 0.82 * alpha_g), 1.1, PI * 0.25)
		elif r_style == 12:
			_draw_world_ellipse_arc(r_center_g, cur_rg * 0.74, cur_ryg * 0.74, Color(0.16, 0.04, 0.24, 0.68 * alpha_g), 3.2, 22)
			_draw_world_ellipse_arc(r_center_g, cur_rg * 0.74, cur_ryg * 0.74, Color(0.86, 0.46, 1.0, 0.84 * alpha_g), 1.6, 22)
			for wa_i in range(3):
				var wa_ang: float = float(wa_i) * (TAU / 3.0) + 0.52
				var wa_p: Vector2 = r_center_g + Vector2(cos(wa_ang) * cur_rg * 0.62, sin(wa_ang) * cur_ryg * 0.62 - (1.0 - alpha_g) * 18.0)
				_draw_world_diamond(wa_p, 2.8 * alpha_g + 0.9, Color(1.0, 0.82, 0.36, 0.90 * alpha_g), Color(0.22, 0.05, 0.30, 0.88 * alpha_g), 1.0, wa_ang)
		elif r_style == 13:
			var sw_a: float = _pulse_t * 14.0
			for sw_i in range(3):
				var s_ang: float = sw_a + float(sw_i) * (TAU / 3.0)
				_draw_world_ellipse_arc(r_center_g, cur_rg * 0.94, cur_ryg * 0.94, Color(0.22, 0.04, 0.02, 0.64 * alpha_g), 4.6, 12, s_ang, s_ang + 1.25)
				_draw_world_ellipse_arc(r_center_g, cur_rg * 0.94, cur_ryg * 0.94, Color(1.0, 0.52, 0.18, 0.90 * alpha_g), 2.5, 12, s_ang, s_ang + 1.25)
				_draw_world_ellipse_arc(r_center_g, cur_rg * 0.72, cur_ryg * 0.72, Color(1.0, 0.88, 0.44, 0.78 * alpha_g), 1.6, 10, s_ang + 0.35, s_ang + 1.25)
		elif r_style == 14:
			var cr_in: float = cur_rg * 0.78
			var cr_iny: float = cur_ryg * 0.78
			_draw_world_ellipse_arc(r_center_g, cur_rg, cur_ryg, Color(0.16, 0.07, 0.02, 0.78 * alpha_g), 4.6, 36)
			_draw_world_ellipse_arc(r_center_g, cur_rg, cur_ryg, c_fadeg, 2.4, 36)
			_draw_world_ellipse_arc(r_center_g, cr_in, cr_iny, Color(1.0, 0.94, 0.62, 0.78 * alpha_g), 1.6, 28)
			var tick_cnt: int = 8 if biome_quality >= 1 else 4
			var lock_rot: float = (1.0 - alpha_g) * 0.35
			for cti in range(tick_cnt):
				var cta: float = float(cti) * (TAU / float(tick_cnt)) + lock_rot
				var is_maj: bool = (cti % 2 == 0)
				var r0_k: float = 0.74 if is_maj else 0.82
				var r1_k: float = 1.06 if is_maj else 1.00
				var tp0: Vector2 = r_center_g + Vector2(cos(cta) * cur_rg * r0_k, sin(cta) * cur_ryg * r0_k)
				var tp1: Vector2 = r_center_g + Vector2(cos(cta) * cur_rg * r1_k, sin(cta) * cur_ryg * r1_k)
				draw_line(tp0, tp1, Color(0.16, 0.07, 0.02, 0.76 * alpha_g), 3.4 if is_maj else 2.6, true)
				draw_line(tp0, tp1, Color(1.0, 0.92, 0.50, 0.92 * alpha_g), 1.6 if is_maj else 1.2, true)
				if is_maj:
					_draw_world_diamond(tp1, 3.6 * alpha_g + 1.2, c_fadeg.lightened(0.28), Color(0.16, 0.07, 0.02, 0.88 * alpha_g), 1.1, cta)
		var stamp_hid: String = str(pt_g.get("stamp_hid", ""))
		if stamp_hid != "":
			_draw_world_ellipse_arc(r_center_g, cur_rg, cur_ryg, Color(0.14, 0.06, 0.02, 0.58 * alpha_g), 4.4, 44)
			_draw_world_ellipse_arc(r_center_g, cur_rg, cur_ryg, c_fadeg, 2.4, 44)
			var rune_hi: Color = Color(1.0, 0.90, 0.44, 0.85 * alpha_g) if stamp_hid != "shadow_hunter" else Color(0.76, 0.38, 1.0, 0.85 * alpha_g)
			for ri in range(3):
				var ra: float = _pulse_t * 2.2 + float(ri) * (TAU / 3.0)
				_draw_world_ellipse_arc(r_center_g, cur_rg * 0.74, cur_ryg * 0.74, rune_hi, 2.2, 14, ra, ra + 0.95)
			for di in range(6):
				var da: float = -_pulse_t * 1.4 + float(di) * (TAU / 6.0)
				var dpt: Vector2 = r_center_g + Vector2(cos(da) * cur_rg, sin(da) * cur_ryg)
				_draw_world_diamond(dpt, 4.4, rune_hi, Color(0.14, 0.06, 0.02, 0.85 * alpha_g), 1.2, da)
			if stamp_hid == "blademaster":
				for sl_i in range(2):
					var sl_a: float = -_pulse_t * 4.5 + float(sl_i) * PI
					_draw_world_ellipse_arc(r_center_g, cur_rg * 0.92, cur_ryg * 0.92, Color(0.18, 0.06, 0.02, 0.74 * alpha_g), 5.0, 16, sl_a, sl_a + 1.15)
					_draw_world_ellipse_arc(r_center_g, cur_rg * 0.92, cur_ryg * 0.92, Color(1.0, 0.58, 0.22, 0.88 * alpha_g), 3.0, 16, sl_a, sl_a + 1.15)
			elif stamp_hid == "archmage":
				var hex_r: float = cur_rg * 0.68
				var hex_ry: float = cur_ryg * 0.68
				for hi_a in range(6):
					var a0_h: float = _pulse_t * 0.9 + float(hi_a) * (TAU / 6.0)
					var a2_h: float = a0_h + (TAU / 3.0)
					var p0_h: Vector2 = r_center_g + Vector2(cos(a0_h) * hex_r, sin(a0_h) * hex_ry)
					var p2_h: Vector2 = r_center_g + Vector2(cos(a2_h) * hex_r, sin(a2_h) * hex_ry)
					draw_line(p0_h, p2_h, Color(0.06, 0.16, 0.30, 0.64 * alpha_g), 3.2, true)
					draw_line(p0_h, p2_h, Color(0.62, 0.96, 1.0, 0.76 * alpha_g), 1.6, true)
			elif stamp_hid == "shadow_hunter":
				for wi_s in range(4):
					var wa_s: float = _pulse_t * 1.6 + float(wi_s) * (PI * 0.5)
					var wp_s: Vector2 = r_center_g + Vector2(cos(wa_s) * cur_rg * 0.55, sin(wa_s) * cur_ryg * 0.55 - (1.0 - alpha_g) * 26.0)
					draw_circle(wp_s, 4.4, Color(0.08, 0.18, 0.08, 0.76 * alpha_g))
					draw_circle(wp_s, 3.0, Color(0.46, 0.98, 0.56, 0.84 * alpha_g))

	var prop_cull: Rect2 = cull_rect.grow(48.0)
	for pri in range(props.size()):
		var pr: Dictionary = props[pri]
		var ppos: Vector2 = pr["pos"]
		if not prop_cull.has_point(ppos):
			continue
		var pkind: String = str(pr["kind"])
		_draw_prop_ground(pkind, ppos)
		var prop_foot_y: float = ppos.y + (17.0 if pkind == "portal" else (16.0 if pkind == "pine" else (14.0 if pkind == "torch" else 13.5)))
		_ysort_keys.append(_pack_ysort_key(prop_foot_y, 0, pri))

	for swi in range(serpent_wards.size()):
		var sw: Dictionary = serpent_wards[swi]
		var sw_p: Vector2 = sw["pos"]
		if not cull_rect.has_point(sw_p):
			continue
		var sw_base: Vector2 = sw_p + Vector2(0.0, 10.0)
		_draw_world_ellipse(sw_base, 20.0, 20.0 * PERSP_Y, Color(0.0, 0.0, 0.0, 0.34))
		_draw_world_ellipse(sw_base, 19.0, 19.0 * PERSP_Y, Color(0.32, 0.96, 0.42, 0.22))
		var sw_ttl_g: float = float(sw.get("ttl", 5.0))
		var sw_max_g: float = maxf(1.0, float(sw.get("max_ttl", 7.5)))
		var sw_age_g: float = maxf(0.0, sw_max_g - sw_ttl_g)
		var sw_atk_g: float = float(sw.get("atk_fx", 0.0))
		var sw_rx: float = 18.0 + 2.5 * build_pulse + (4.5 * (sw_atk_g / 0.22) if sw_atk_g > 0.0 else 0.0)
		if sw_age_g < 0.28:
			var sp_r_w: float = lerpf(10.0, 28.0, sw_age_g / 0.28)
			_draw_world_ellipse_arc(sw_base, sp_r_w, sp_r_w * PERSP_Y, Color(0.64, 1.0, 0.56, 0.85 * (1.0 - sw_age_g / 0.28)), 2.2, 20)
		if sw_ttl_g <= 1.8:
			var exp_f_w: float = clampf(sw_ttl_g / 1.8, 0.0, 1.0)
			_draw_world_ellipse_arc(sw_base, sw_rx, sw_rx * PERSP_Y, Color(0.14, 0.06, 0.02, 0.82), 3.6, 24, -PI * 0.5, -PI * 0.5 + TAU * exp_f_w)
			_draw_world_ellipse_arc(sw_base, sw_rx, sw_rx * PERSP_Y, Color(1.0, 0.86, 0.36, 0.90), 2.0, 24, -PI * 0.5, -PI * 0.5 + TAU * exp_f_w)
		else:
			_draw_world_ellipse_arc(sw_base, sw_rx, sw_rx * PERSP_Y, Color(0.55, 1.0, 0.44, 0.82), 2.0, 24)
		if str(hero.get("id", "")) == "shadow_hunter":
			var h_tether: Vector2 = (hero["pos"] as Vector2) + Vector2(0.0, -8.0)
			if h_tether.distance_to(sw_p) <= 380.0:
				var pulse_a: float = 0.26 + 0.16 * sin(_pulse_t * 5.0 + float(swi) * 2.1)
				var sw_end: Vector2 = sw_p + Vector2(0.0, -6.0)
				draw_line(h_tether, sw_end, Color(0.58, 0.98, 0.42, pulse_a), 2.2)
				var bead_p: Vector2 = h_tether.lerp(sw_end, fposmod(_pulse_t * 1.8 + float(swi) * 0.33, 1.0))
				draw_circle(bead_p, 2.8, Color(0.84, 1.0, 0.64, 0.85))
		_ysort_keys.append(_pack_ysort_key(sw_base.y, 2, swi))

	_draw_corpses(cull_rect)
	for ldi in range(loot_drops.size()):
		var ld: Dictionary = loot_drops[ldi]
		var lpos: Vector2 = ld["pos"]
		if not cull_rect.has_point(lpos):
			continue
		var lkind: String = str(ld["kind"])
		var l_glow_c: Color = Color(0.45, 0.92, 1.0, 0.24) if lkind == "rune" else Color(1.0, 0.82, 0.24, 0.24)
		var l_ttl_s: float = float(ld.get("ttl", 5.0))
		var l_sh_scale: float = (1.0 - 0.35 * sin((1.0 - clampf(l_ttl_s / 1.8, 0.0, 1.0)) * PI)) if l_ttl_s <= 1.8 else 1.0
		_draw_world_ellipse(lpos + Vector2(0.0, 12.0), 16.0 * l_sh_scale, 16.0 * l_sh_scale * PERSP_Y, Color(0.0, 0.0, 0.0, 0.34))
		var lg_rx: float = 20.0 + 2.0 * build_pulse
		var l_foot: Vector2 = lpos + Vector2(0.0, 10.5)
		_draw_world_ellipse(l_foot, lg_rx, lg_rx * PERSP_Y, l_glow_c)
		if lkind == "hammer":
			_draw_world_ellipse_arc(l_foot, lg_rx * 0.92, lg_rx * 0.92 * PERSP_Y, Color(1.0, 0.58, 0.16, 0.78), 2.0, 24)
			for hi_l in range(2):
				var ha_l: float = _pulse_t * 2.2 + float(hi_l) * PI
				var hp_l: Vector2 = l_foot + Vector2(cos(ha_l) * lg_rx * 0.88, sin(ha_l) * lg_rx * 0.88 * PERSP_Y)
				_draw_world_diamond(hp_l, 2.6, Color(1.0, 0.84, 0.36), Color(0.32, 0.12, 0.02, 0.88), 0.9)
		elif lkind == "rune":
			_draw_world_ellipse_arc(l_foot, lg_rx * 0.95, lg_rx * 0.95 * PERSP_Y, Color(0.42, 0.94, 1.0, 0.82), 2.0, 24)
			draw_line(lpos + Vector2(0.0, 8.0), lpos + Vector2(0.0, -34.0), Color(0.48, 0.94, 1.0, 0.24), 5.0)
		else:
			_draw_world_ellipse_arc(l_foot, lg_rx * 0.86, lg_rx * 0.86 * PERSP_Y, Color(1.0, 0.88, 0.32, 0.64), 1.6, 20)
		if lkind == "gold" or lkind == "hammer":
			var gl_ph: float = fposmod(_pulse_t * 1.4 + lpos.x * 0.03, 1.0)
			var gl_a: float = sin(gl_ph * PI)
			if gl_a > 0.25:
				var gl_pt: Vector2 = l_foot + Vector2(lerpf(-10.0, 10.0, gl_ph), -2.0)
				_draw_world_diamond(gl_pt, 2.8 * gl_a, Color(1.0, 0.98, 0.82, 0.92 * gl_a), Color(0.32, 0.16, 0.02, 0.68 * gl_a), 0.8, 0.78)
		if l_ttl_s <= 2.2:
			var exp_r: float = lerpf(24.0, 12.0, 1.0 - clampf(l_ttl_s / 2.2, 0.0, 1.0))
			var exp_p: float = 0.55 + 0.45 * sin(_pulse_t * 25.0)
			_draw_world_ellipse_arc(l_foot, exp_r, exp_r * PERSP_Y, Color(0.14, 0.06, 0.02, 0.78 * exp_p), 3.2, 20)
			_draw_world_ellipse_arc(l_foot, exp_r, exp_r * PERSP_Y, Color(1.0, 0.94, 0.64, 0.88 * exp_p), 1.7, 20)
		_ysort_keys.append(_pack_ysort_key(lpos.y + 11.0, 3, ldi))

	var enemy_lod_lite: bool = (enemies.size() > 40 or biome_quality == 0)
	var shadow_tex_lod: ImageTexture = _get_soft_shadow_tex() if enemy_lod_lite else null
	var f_ink_lod: Color = Color(0.08, 0.14, 0.22) if chapter_tier == 1 else (Color(0.14, 0.05, 0.04) if chapter_tier == 2 else Color(0.05, 0.08, 0.04))
	for ei in range(enemies.size()):
		var en: Dictionary = enemies[ei]
		var epos: Vector2 = en["pos"]
		if not cull_rect.has_point(epos):
			continue
		var is_boss_e: bool = bool(en["boss"])
		var is_elite_e: bool = bool(en["elite"])
		var is_flying_e: bool = bool(en.get("flying", false))
		var esz := _enemy_span(en)
		var anim_t_e: float = float(en["anim_t"])
		var rec_f: float = float(en["recoil"])
		var rec_x: float = -float(en["facing"]) * rec_f * esz * 0.065
		if is_flying_e:
			var alt_f: float = 0.5 + 0.5 * sin(anim_t_e * 0.65)
			var sh_fly: Vector2 = epos + Vector2(7.0 + 4.0 * alt_f + rec_x, esz * (0.43 + 0.05 * alt_f))
			var fly_rx: float = esz * (0.28 - 0.045 * alt_f)
			var fly_ry: float = fly_rx * PERSP_Y
			if enemy_lod_lite and shadow_tex_lod != null:
				draw_texture_rect(shadow_tex_lod, Rect2(sh_fly.x - fly_rx, sh_fly.y - fly_ry, fly_rx * 2.0, fly_ry * 2.0), false, Color(f_ink_lod.r, f_ink_lod.g, f_ink_lod.b, 0.44 - 0.08 * alt_f))
			else:
				_draw_world_ellipse(sh_fly, fly_rx, fly_ry, Color(f_ink_lod.r, f_ink_lod.g, f_ink_lod.b, 0.21 - 0.05 * alt_f))
				_draw_world_ellipse(sh_fly, fly_rx * 0.64, fly_ry * 0.64, Color(f_ink_lod.r, f_ink_lod.g, f_ink_lod.b, 0.30 - 0.06 * alt_f))
				if cam_zoom >= 0.50:
					_draw_world_ellipse_arc(sh_fly, fly_rx * (1.06 + 0.18 * (1.0 - alt_f)), fly_ry * (1.06 + 0.18 * (1.0 - alt_f)), Color(0.92, 0.96, 1.0, 0.16 * (1.0 - alt_f)), 1.1, 12, 0.25, PI - 0.25)
		else:
			var hop_f: float = 0.0 if is_boss_e else absf(sin(anim_t_e * PI / 3.0))
			var sh_gnd: Vector2 = epos + Vector2(rec_x, esz * 0.27)
			var gnd_rx: float = esz * (0.30 - 0.025 * hop_f - 0.022 * rec_f)
			var gnd_ry: float = gnd_rx * PERSP_Y
			if enemy_lod_lite and shadow_tex_lod != null:
				draw_texture_rect(shadow_tex_lod, Rect2(sh_gnd.x - gnd_rx, sh_gnd.y - gnd_ry, gnd_rx * 2.0, gnd_ry * 2.0), false, Color(0.0, 0.0, 0.0, 0.56 - 0.08 * hop_f))
			else:
				_draw_world_ellipse(sh_gnd, gnd_rx, gnd_ry, Color(0.0, 0.0, 0.0, 0.23 - 0.04 * hop_f))
				_draw_world_ellipse(sh_gnd, gnd_rx * 0.70, gnd_ry * 0.70, Color(0.0, 0.0, 0.0, 0.39 - 0.06 * hop_f))
		if is_boss_e:
			var b_aura_c: Vector2 = epos + Vector2(0.0, esz * 0.26)
			_draw_boss_sigil(en, b_aura_c, build_pulse)
			var b_cast_t: float = float(en.get("cast_anim_timer", 0.0))
			var b_cast_cd: float = float(en.get("cast_cd", 999.0))
			if b_cast_t > 0.0 or b_cast_cd < 0.48:
				var cpwr: float = clampf(b_cast_t / maxf(0.05, BOSS_CAST_TIME), 0.0, 1.0) if b_cast_t > 0.0 else clampf(1.0 - b_cast_cd / 0.48, 0.0, 1.0)
				var crx: float = lerpf(56.0, 32.0, cpwr)
				var c_ink: Color = SOUL_INK.get(str(en["id"]), Color("ffd44f"))
				if biome_quality > 0:
					_draw_world_ellipse_arc(b_aura_c, crx, crx * PERSP_Y, Color(0.14, 0.06, 0.03, 0.65 * cpwr), 3.8, 32)
				_draw_world_ellipse_arc(b_aura_c, crx, crx * PERSP_Y, Color(c_ink, 0.92 * cpwr), 2.0, 16 if biome_quality == 0 else 32)
		elif is_elite_e:
			var e_aura_c: Vector2 = epos + Vector2(0.0, esz * 0.25)
			var el_rx: float = esz * 0.30
			if biome_quality > 0:
				_draw_world_ellipse_arc(e_aura_c, el_rx, el_rx * PERSP_Y, Color(0.14, 0.06, 0.16, 0.72), 3.6, 28)
			_draw_world_ellipse_arc(e_aura_c, el_rx, el_rx * PERSP_Y, Color(0.92, 0.64, 1.0, 0.84), 1.9, 14 if biome_quality == 0 else 28)
			if not enemy_lod_lite and cam_zoom >= 0.48:
				var el_ang: float = _pulse_t * 1.4 + float(ei)
				for ed_i in range(2):
					var ed_a: float = el_ang + float(ed_i) * PI
					var ed_p: Vector2 = e_aura_c + Vector2(cos(ed_a) * el_rx, sin(ed_a) * el_rx * PERSP_Y)
					_draw_world_diamond(ed_p, 2.8, Color(1.0, 0.86, 0.46, 0.92), Color(0.16, 0.06, 0.14, 0.88), 0.9, ed_a)
		var en_foot_y: float = epos.y + (esz * 0.44 if is_flying_e else esz * 0.27)
		_ysort_keys.append(_pack_ysort_key(en_foot_y, 6 if is_flying_e else 4, ei))

	var lock_vis: Dictionary = _find_enemy_by_uid(int(hero.get("lock_uid", -1)))
	if not lock_vis.is_empty():
		var lk_p: Vector2 = (lock_vis["pos"] as Vector2) + Vector2(0.0, 14.0)
		var lk_r: float = 21.0 + 3.0 * build_pulse
		_draw_world_ellipse_arc(lk_p, lk_r, lk_r * PERSP_Y, Color(0.14, 0.06, 0.02, 0.78), 4.2, 28)
		_draw_world_ellipse_arc(lk_p, lk_r, lk_r * PERSP_Y, Color(1.0, 0.76, 0.26, 0.92), 2.1, 28)
		for lki in range(4):
			var lka: float = float(lki) * (PI * 0.5)
			var lkp: Vector2 = lk_p + Vector2(cos(lka) * lk_r, sin(lka) * lk_r * PERSP_Y)
			_draw_world_diamond(lkp, 3.0, Color(1.0, 0.88, 0.38), Color(0.18, 0.06, 0.02, 0.92), 1.0, lka)

	var hpos_s: Vector2 = hero["pos"]
	var htgt_s: Vector2 = hero["target_pos"]
	var hero_moving: bool = hpos_s.distance_to(htgt_s) > 6.0
	if hero_moving and float(hero.get("manual_hold_timer", 0.0)) > 0.0:
		draw_dashed_line(hpos_s + Vector2(0.0, 14.0), htgt_s, Color(0.45, 0.95, 1.0, 0.58), 2.2, 7.0)
		_draw_world_ellipse_arc(htgt_s, 15.5, 15.5 * PERSP_Y, Color(0.45, 0.95, 1.0, 0.82), 2.0, 24)
		_draw_world_diamond(htgt_s, 4.2, Color(0.82, 0.98, 1.0), Color(0.08, 0.18, 0.26, 0.9), 1.2)
	var hid_cur: String = str(hero["id"])
	var hmeta: Dictionary = GameData.HEROES.get(hid_cur, GameData.HEROES["blademaster"])
	var atk_anim_t: float = float(hero.get("atk_anim_timer", 0.0))
	var lunge_off: Vector2 = Vector2.ZERO
	if atk_anim_t > 0.0:
		var atk_phase: float = clampf(atk_anim_t / 0.24, 0.0, 1.0)
		lunge_off = (hero.get("atk_lunge_dir", Vector2.RIGHT) as Vector2) * (sin(atk_phase * PI) * 11.0)
	var hpos_draw: Vector2 = hpos_s + lunge_off
	_draw_hero_ground_crest(hid_cur, hpos_s, build_pulse, lunge_off)
	_ysort_keys.append(_pack_ysort_key(hpos_s.y + 19.0, 5, 0))

	_ysort_keys.sort()
	for ykey in _ysort_keys:
		var k_code: int = (ykey >> 14) & 0x7
		var k_idx: int = ykey & 0x3fff
		if k_code == 0:
			var pr_u: Dictionary = props[k_idx]
			var pkind_u: String = str(pr_u["kind"])
			_draw_prop_upright(pkind_u, pr_u["pos"])
		elif k_code == 1:
			var p_u: Dictionary = pads[k_idx]
			var spt_u: Vector2 = p_u["pos"]
			var is_m_sh: bool = str(p_u.get("mythic_id", "")) != ""
			var gr_sh: float = (_growth_left[k_idx] / GROWTH_SECONDS) if k_idx < _growth_left.size() else 0.0
			var hop_sh: float = 1.0 - 0.22 * sin(gr_sh * PI) if gr_sh > 0.01 else 1.0
			var sh_r_u: float = (25.5 if is_m_sh else (20.5 + 0.6 * float(mini(5, int(p_u.get("level", 1)))))) * hop_sh
			var base_ink_sh: Color = Color(0.05, 0.10, 0.18, 0.34 * hop_sh) if chapter_tier == 1 else Color(0.11, 0.07, 0.06, 0.34 * hop_sh)
			_draw_world_ellipse(spt_u + Vector2(0.0, 5.5), sh_r_u, sh_r_u * PERSP_Y, base_ink_sh)
			_draw_bastion(k_idx, p_u)
			if int(p_u["ice_seal_hp"]) > 0:
				_draw_ice_sealed_shards(spt_u, float(p_u.get("ice_seal_timer", 5.5)))
		elif k_code == 2:
			var sw_u: Dictionary = serpent_wards[k_idx]
			var sw_pu: Vector2 = sw_u["pos"]
			var sw_bu: Vector2 = sw_pu + Vector2(0.0, 10.0)
			var sw_ttl_u: float = float(sw_u.get("ttl", 5.0))
			var sw_age_u: float = maxf(0.0, float(sw_u.get("max_ttl", 7.5)) - sw_ttl_u)
			var rise_h: float = lerpf(0.25, 1.0, clampf(sw_age_u / 0.28, 0.0, 1.0))
			var sw_sway: float = sin(_pulse_t * 4.2 + sw_pu.x * 0.07) * 2.2 * rise_h
			var sw_top: Vector2 = sw_bu.lerp(sw_pu + Vector2(sw_sway, -22.0), rise_h)
			var sw_orb_c: Vector2 = sw_bu.lerp(sw_pu + Vector2(sw_sway * 1.15, -24.0), rise_h)
			var sw_atk_u: float = clampf(float(sw_u.get("atk_fx", 0.0)) / 0.22, 0.0, 1.0)
			var sw_flk: float = (0.55 + 0.45 * sin(_pulse_t * 28.0)) if sw_ttl_u <= 0.6 else 1.0
			draw_line(sw_bu, sw_top, Color(0.18, 0.09, 0.03, 0.96), 9.5)
			draw_line(sw_bu, sw_top, Color(0.54, 0.34, 0.16), 6.5)
			if rise_h > 0.55:
				var sw_band: Vector2 = sw_bu.lerp(sw_pu + Vector2(sw_sway * 0.45, -8.0), rise_h)
				draw_line(sw_band + Vector2(-4.0, 0.0), sw_band + Vector2(4.0, 0.0), Color(0.96, 0.78, 0.26), 2.2)
				var hood_w: float = 11.5 * rise_h
				_scratch_tri[0] = sw_orb_c + Vector2(0.0, -10.0 * rise_h)
				_scratch_tri[1] = sw_orb_c + Vector2(-hood_w, 4.5 * rise_h)
				_scratch_tri[2] = sw_orb_c + Vector2(hood_w, 4.5 * rise_h)
				draw_colored_polygon(_scratch_tri, Color(0.16, 0.08, 0.04, 0.94 * sw_flk))
				_scratch_tri[0] = sw_orb_c + Vector2(0.0, -7.8 * rise_h)
				_scratch_tri[1] = sw_orb_c + Vector2(-hood_w * 0.76, 3.0 * rise_h)
				_scratch_tri[2] = sw_orb_c + Vector2(hood_w * 0.76, 3.0 * rise_h)
				draw_colored_polygon(_scratch_tri, Color(0.46, 0.28, 0.14, sw_flk))
			var orb_r: float = lerpf(8.2, 10.6, sw_atk_u) * rise_h
			if sw_atk_u > 0.04:
				draw_arc(sw_orb_c, orb_r + 3.0 + (1.0 - sw_atk_u) * 8.0, 0.0, TAU, 14, Color(0.68, 1.0, 0.42, 0.72 * sw_atk_u * sw_flk), 2.0)
			draw_circle(sw_orb_c, orb_r + 1.8, Color(0.16, 0.08, 0.04, 0.94 * sw_flk))
			draw_circle(sw_orb_c, orb_r, Color(0.42, 0.98, 0.36, sw_flk).lerp(Color(0.96, 0.94, 0.56, sw_flk), sw_atk_u * 0.55))
			draw_circle(sw_orb_c, orb_r * 0.48, Color(1.0, 0.96, 0.48, sw_flk))
			draw_line(sw_orb_c + Vector2(0.0, -orb_r * 0.42), sw_orb_c + Vector2(0.0, orb_r * 0.42), Color(0.12, 0.22, 0.06, 0.88 * sw_flk), maxf(1.2, orb_r * 0.18))
			draw_circle(sw_orb_c + Vector2(-orb_r * 0.32, -orb_r * 0.32), maxf(1.2, orb_r * 0.22), Color(1.0, 1.0, 0.94, 0.92 * sw_flk))
		elif k_code == 3:
			var ld_u: Dictionary = loot_drops[k_idx]
			var lpos_u: Vector2 = ld_u["pos"]
			var lkind_u: String = str(ld_u["kind"])
			var lbob_u: float = sin(_pulse_t * 4.6 + lpos_u.x * 0.05) * 2.8
			var ltex_u: Texture2D = _get_tex("res://assets/sprites/loot/loot_" + lkind_u + ".png")
			# Keep the fall visible beneath instant rewards. The whole icon stays
			# inside its original 52+ unit tap radius, even at the arc's peak.
			var reveal := 1.0
			if lkind_u == "hammer" or (lkind_u == "gold" and (bool(ld_u.get("boss_drop", false)) or int(ld_u.get("val", 0)) >= 85)):
				var age := (9.0 if lkind_u == "hammer" else 8.0) - float(ld_u.ttl)
				reveal = smoothstep(0.12, CORPSE_TIME, age)
				lbob_u -= 12.0 * sin(PI * clampf(age / CORPSE_TIME, 0.0, 1.0))
			var l_ttl_u: float = float(ld_u.get("ttl", 5.0))
			if l_ttl_u <= 1.8:
				var pull_u: float = 1.0 - clampf(l_ttl_u / 1.8, 0.0, 1.0)
				lbob_u -= 18.0 * sin(pull_u * PI)
			var hpos_l: Vector2 = hero["pos"]
			if l_ttl_u <= 1.8 or lpos_u.distance_to(hpos_l) <= 155.0:
				var to_h_l: Vector2 = (hpos_l - lpos_u).normalized()
				var head_l: Vector2 = lpos_u + Vector2(0.0, lbob_u)
				var t_col_l: Color = Color(0.45, 0.94, 1.0, 0.68) if lkind_u == "rune" else Color(1.0, 0.86, 0.30, 0.68)
				draw_line(head_l - to_h_l * 20.0, head_l, Color(0.14, 0.07, 0.02, 0.45), 5.2, true)
				draw_line(head_l - to_h_l * 20.0, head_l, t_col_l, 2.6, true)
			var loot_h := lerpf(14.0, 38.0, reveal)
			var loot_tint := Color(1, 1, 1, lerpf(0.58, 1.0, reveal))
			_draw_tex_keep_aspect(ltex_u, lpos_u + Vector2(0.0, lbob_u), loot_h, false, loot_tint, 0.5)
		elif k_code == 4 or k_code == 6:
			var en_u: Dictionary = enemies[k_idx]
			var emeta_u: Dictionary = GameData.ENEMIES[str(en_u["id"])]
			var esz_u := _enemy_span(en_u)
			var draw_epos_u := _enemy_draw_position(en_u, esz_u)
			var glow := _draw_cast_light(en_u, draw_epos_u, esz_u) if en_u.boss else 0.0
			var cast_idx := _cast_frame(en_u) if en_u.boss else -1
			var etex_u := _get_tex(str(emeta_u.get("cast_sprite", ""))) if cast_idx >= 0 else null
			if etex_u == null:
				cast_idx = -1
				etex_u = _get_tex(str(emeta_u.sprite))
			if etex_u != null:
				var frames_u: int = maxi(1, int(round(float(etex_u.get_width()) / maxf(1.0, float(etex_u.get_height())))))
				var f_idx_u: int = cast_idx if cast_idx >= 0 else int(floor(float(en_u["anim_t"]))) % frames_u
				var mod_u: Color = Color.WHITE
				if float(en_u["freeze_timer"]) > 0.0:
					mod_u = Color(0.52, 0.92, 1.0)
				elif float(en_u.get("hex_timer", 0.0)) > 0.0:
					mod_u = Color(0.90, 0.70, 1.0)
				elif float(en_u["poison_timer"]) > 0.0:
					mod_u = Color(0.76, 1.0, 0.68)
				elif float(en_u.get("stun_timer", 0.0)) > 0.0:
					mod_u = mod_u.lerp(Color(1.0, 0.93, 0.66), 0.35)
				elif float(en_u.get("sunder_timer", 0.0)) > 0.0:
					mod_u = mod_u.lerp(Color(1.0, 0.66, 0.56), 0.30)
				elif float(en_u.get("shock_timer", 0.0)) > 0.0:
					mod_u = mod_u.lerp(Color(0.72, 0.88, 1.0), 0.28)
				elif float(en_u.get("anti_heal_timer", 0.0)) > 0.0:
					mod_u = mod_u.lerp(Color(0.92, 0.58, 0.64), 0.24)
				elif float(en_u.get("slow_timer", 0.0)) > 0.0:
					mod_u = mod_u.lerp(Color(0.74, 0.94, 1.0), 0.28)
				mod_u = mod_u.lerp(Color(1.65, 1.40, 1.18), float(en_u["recoil"]) * 0.85)
				mod_u *= 1.0 + 0.23 * glow
				mod_u.a = 1.0
				var size_u := esz_u * (1.0 + 0.08 * glow)
				var anchor_u := draw_epos_u - Vector2.DOWN * (size_u - esz_u) * 0.32
				var e_facing_f: float = float(en_u.get("facing", 1.0))
				if float(en_u.get("evasion", 0.0)) > 0.0:
					var sh_ph: float = 0.5 + 0.5 * sin(_pulse_t * 5.2 + float(int(en_u.get("uid", 0)) % 17))
					var ev_fx: float = clampf(float(en_u.get("evade_fx_t", 0.0)) / 0.28, 0.0, 1.0)
					var gh_off: float = 6.5 + 8.5 * ev_fx
					_draw_strip_frame(etex_u, anchor_u + Vector2(-e_facing_f * gh_off, 0.0), frames_u, f_idx_u, size_u, e_facing_f < 0.0, Color(0.74, 0.56, 1.0, 0.24 * sh_ph + 0.34 * ev_fx))
					if ev_fx > 0.01:
						var ev_r: float = (12.0 + (1.0 - ev_fx) * 18.0) * (1.18 if bool(en_u.get("boss", false)) else 1.0)
						_draw_world_ellipse_arc(draw_epos_u + Vector2(0.0, 4.0), ev_r, ev_r * 0.52, Color(0.82, 0.68, 1.0, 0.52 * ev_fx), 1.8, 16)
						_draw_strip_frame(etex_u, anchor_u + Vector2(e_facing_f * gh_off * 0.6, -2.0 * ev_fx), frames_u, f_idx_u, size_u, e_facing_f < 0.0, Color(0.88, 0.80, 1.0, 0.28 * ev_fx))
					mod_u.a = (0.80 + 0.20 * sh_ph) * (1.0 - 0.32 * ev_fx)
				var rec_u: float = float(en_u["recoil"])
				var hit_stretch: Vector2 = Vector2(1.0 + rec_u * 0.11, 1.0 - rec_u * 0.09) if rec_u > 0.01 else Vector2.ONE
				var sp_pop: float = float(en_u.get("spawn_pop", 0.0))
				if sp_pop > 0.001:
					var sp_dur: float = 0.34 if bool(en_u.get("elite", false)) else 0.22
					var sp_k: float = clampf(1.0 - sp_pop / sp_dur, 0.0, 1.0)
					hit_stretch *= Vector2(lerpf(0.68, 1.0, sp_k), lerpf(1.24, 1.0, sp_k))
					mod_u.a *= lerpf(0.35, 1.0, sp_k)
				var hit_rot: float = -e_facing_f * rec_u * 0.085 if rec_u > 0.01 else 0.0
				_draw_strip_frame(etex_u, anchor_u, frames_u, f_idx_u, size_u, e_facing_f < 0.0, mod_u, hit_rot, hit_stretch)
				if rec_u > 0.65 and cam_zoom >= 0.48:
					var imp_c: Vector2 = anchor_u + Vector2(e_facing_f * size_u * 0.22, -size_u * 0.08)
					var imp_a0: float = -0.65 if e_facing_f >= 0.0 else (PI - 0.65)
					draw_arc(imp_c, size_u * 0.24, imp_a0, imp_a0 + 1.3, 8, Color(1.0, 0.96, 0.80, (rec_u - 0.65) * 2.5), 2.2)
			else:
				draw_circle(draw_epos_u, esz_u * 0.35, Color(0.92, 0.28, 0.26))
			var draw_status_rings: bool = (not enemy_lod_lite) or bool(en_u.get("boss", false))
			if draw_status_rings and bool(en_u.get("flying", false)) and cam_zoom >= 0.48:
				var ww_p: float = 0.5 + 0.5 * sin(float(en_u.get("anim_t", 0.0)) * 2.4)
				var ww_c: Vector2 = draw_epos_u + Vector2(0.0, esz_u * 0.26)
				_draw_world_ellipse_arc(ww_c, esz_u * (0.24 + 0.06 * ww_p), esz_u * 0.14, Color(0.84, 0.96, 1.0, 0.36 + 0.20 * ww_p), 1.3, 12, 0.25, PI - 0.25)
			if draw_status_rings and float(en_u.get("freeze_timer", 0.0)) > 0.0 and cam_zoom >= 0.45:
				var f_base: Vector2 = draw_epos_u + Vector2(0.0, esz_u * 0.20)
				_draw_world_ellipse_arc(f_base + Vector2(0.0, 2.0), esz_u * 0.32, esz_u * 0.32 * PERSP_Y, Color(0.56, 0.94, 1.0, 0.62), 1.6, 18)
				_draw_ice_crystal_shard(f_base + Vector2(-esz_u * 0.18, 0.0), 0.48, -0.35)
				_draw_ice_crystal_shard(f_base + Vector2(esz_u * 0.18, 0.0), 0.48, 0.35)
			elif draw_status_rings and float(en_u.get("slow_timer", 0.0)) > 0.0 and cam_zoom >= 0.48:
				var sl_c: Vector2 = draw_epos_u + Vector2(0.0, esz_u * 0.22)
				if biome_quality > 0:
					_draw_world_ellipse_arc(sl_c, esz_u * 0.28, esz_u * 0.28 * PERSP_Y, Color(0.10, 0.28, 0.44, 0.45), 2.8, 16)
				_draw_world_ellipse_arc(sl_c, esz_u * 0.28, esz_u * 0.28 * PERSP_Y, Color(0.62, 0.94, 1.0, 0.68), 1.4, 16)
			if draw_status_rings and float(en_u.get("stun_timer", 0.0)) > 0.0 and cam_zoom >= 0.45:
				var st_top: Vector2 = draw_epos_u + Vector2(0.0, -esz_u * 0.42)
				for si_e in range(3):
					var sa_e: float = _pulse_t * 5.2 + float(si_e) * (TAU / 3.0)
					var sp_e: Vector2 = st_top + Vector2(cos(sa_e) * esz_u * 0.24, sin(sa_e) * esz_u * 0.24 * PERSP_Y)
					_draw_world_diamond(sp_e, 3.0, Color(1.0, 0.92, 0.38), Color(0.32, 0.16, 0.02, 0.92), 0.9, sa_e)
			if draw_status_rings and cam_zoom >= 0.48:
				var euid_f: float = float(int(en_u.get("uid", 0)) % 17)
				if float(en_u.get("poison_timer", 0.0)) > 0.0:
					if bool(en_u.get("plague_contagion", false)):
						var pc_r: float = esz_u * (0.30 + 0.03 * sin(_pulse_t * 6.0 + euid_f))
						var pc_c: Vector2 = draw_epos_u + Vector2(0.0, esz_u * 0.22)
						_draw_world_ellipse_arc(pc_c, pc_r, pc_r * PERSP_Y, Color(0.08, 0.18, 0.03, 0.78), 3.0, 16)
						_draw_world_ellipse_arc(pc_c, pc_r, pc_r * PERSP_Y, Color(0.62, 1.0, 0.22, 0.86), 1.5, 16)
					for pb_i in range(2):
						var pb_ph: float = fposmod(_pulse_t * 1.45 + euid_f * 0.13 + float(pb_i) * 0.5, 1.0)
						var pb_p: Vector2 = draw_epos_u + Vector2((-1.0 if pb_i == 0 else 1.0) * esz_u * 0.22, esz_u * (0.14 - pb_ph * 0.42))
						var pb_a: float = sin(pb_ph * PI)
						draw_circle(pb_p, 3.0, Color(0.10, 0.22, 0.04, 0.78 * pb_a))
						draw_circle(pb_p, 2.0, Color(0.62, 0.98, 0.26, 0.92 * pb_a))
				if float(en_u.get("hex_timer", 0.0)) > 0.0:
					var hx_a: float = _pulse_t * 2.8 + euid_f
					_draw_world_ellipse_arc(draw_epos_u + Vector2(0.0, esz_u * 0.22), esz_u * 0.32, esz_u * 0.32 * PERSP_Y, Color(0.14, 0.04, 0.24, 0.82), 3.0, 14, hx_a, hx_a + 1.8)
					_draw_world_ellipse_arc(draw_epos_u + Vector2(0.0, esz_u * 0.22), esz_u * 0.32, esz_u * 0.32 * PERSP_Y, Color(0.76, 0.42, 1.0, 0.68), 1.6, 14, hx_a, hx_a + 1.8)
					var hx_p: Vector2 = draw_epos_u + Vector2(cos(hx_a) * esz_u * 0.28, -esz_u * 0.18 + sin(hx_a) * esz_u * 0.12)
					_draw_world_diamond(hx_p, 3.0, Color(0.86, 0.62, 1.0), Color(0.22, 0.06, 0.36, 0.92), 0.9, hx_a)
				var eff_arm_u: float = maxf(0.0, float(en_u.get("armor", 0.0)) - float(en_u.get("armor_shred", 0.0)))
				if float(en_u.get("armor_shred", 0.0)) >= 1.0:
					var sh_v: float = float(en_u.get("armor_shred", 0.0))
					var sh_r: float = esz_u * 0.29
					var sh_c: Vector2 = draw_epos_u + Vector2(0.0, esz_u * 0.14)
					_draw_world_ellipse_arc(sh_c, sh_r, sh_r * PERSP_Y, Color(0.18, 0.08, 0.02, 0.85), 3.0, 10, -0.45, 0.55)
					_draw_world_ellipse_arc(sh_c, sh_r, sh_r * PERSP_Y, Color(1.0, 0.62, 0.18, 0.92), 1.6, 10, -0.45, 0.55)
					_draw_world_ellipse_arc(sh_c, sh_r, sh_r * PERSP_Y, Color(0.18, 0.08, 0.02, 0.85), 3.0, 10, 0.85, 1.55)
					_draw_world_ellipse_arc(sh_c, sh_r, sh_r * PERSP_Y, Color(1.0, 0.62, 0.18, 0.92), 1.6, 10, 0.85, 1.55)
					if sh_v >= 12.0:
						_draw_world_diamond(sh_c + Vector2(sh_r, 0.0), 3.2, Color(1.0, 0.84, 0.34), Color(0.22, 0.08, 0.02, 0.92), 1.0)
				elif eff_arm_u >= 5.0 and not bool(en_u.get("boss", false)):
					var ia_c: Vector2 = draw_epos_u + Vector2(0.0, esz_u * 0.16)
					var ia_r: float = esz_u * 0.27
					_draw_world_ellipse_arc(ia_c, ia_r, ia_r * PERSP_Y, Color(0.12, 0.14, 0.18, 0.78), 2.8, 12, 0.25, PI - 0.25)
					_draw_world_ellipse_arc(ia_c, ia_r, ia_r * PERSP_Y, Color(0.76, 0.84, 0.94, 0.82), 1.3, 12, 0.25, PI - 0.25)
					_draw_world_diamond(draw_epos_u + Vector2(esz_u * 0.20, -esz_u * 0.12), 2.4, Color(0.88, 0.94, 1.0, 0.88), Color(0.14, 0.18, 0.24, 0.85), 0.9)
				if float(en_u.get("anti_heal_timer", 0.0)) > 0.0:
					var ah_sc: float = 3.2 + 0.65 * sin(_pulse_t * 5.0 + euid_f)
					var ah_p: Vector2 = draw_epos_u + Vector2(-esz_u * 0.28, -esz_u * 0.24)
					draw_line(ah_p + Vector2(-ah_sc, -ah_sc), ah_p + Vector2(ah_sc, ah_sc), Color(0.26, 0.02, 0.04, 0.88), 3.0)
					draw_line(ah_p + Vector2(ah_sc, -ah_sc), ah_p + Vector2(-ah_sc, ah_sc), Color(0.26, 0.02, 0.04, 0.88), 3.0)
					draw_line(ah_p + Vector2(-ah_sc, -ah_sc), ah_p + Vector2(ah_sc, ah_sc), Color(1.0, 0.28, 0.34, 0.95), 1.5)
					draw_line(ah_p + Vector2(ah_sc, -ah_sc), ah_p + Vector2(-ah_sc, ah_sc), Color(1.0, 0.28, 0.34, 0.95), 1.5)
					if float(en_u.get("regen", 0.0)) > 0.0 or str(en_u.get("id", "")) == "abom_boss":
						_draw_world_ellipse_arc(draw_epos_u + Vector2(0.0, esz_u * 0.18), esz_u * 0.26, esz_u * 0.26 * PERSP_Y, Color(0.22, 0.02, 0.04, 0.82), 3.2, 14, 0.2, PI - 0.2)
						_draw_world_ellipse_arc(draw_epos_u + Vector2(0.0, esz_u * 0.18), esz_u * 0.26, esz_u * 0.26 * PERSP_Y, Color(0.96, 0.24, 0.28, 0.78), 1.8, 14, 0.2, PI - 0.2)
				if float(en_u.get("sunder_timer", 0.0)) > 0.0:
					var sun_p: Vector2 = draw_epos_u + Vector2(0.0, -esz_u * 0.30)
					draw_line(sun_p + Vector2(-4.5, -2.0), sun_p + Vector2(0.0, 2.5), Color(0.22, 0.04, 0.02, 0.90), 2.8)
					draw_line(sun_p + Vector2(0.0, 2.5), sun_p + Vector2(4.5, -2.0), Color(0.22, 0.04, 0.02, 0.90), 2.8)
					draw_line(sun_p + Vector2(-4.5, -2.0), sun_p + Vector2(0.0, 2.5), Color(1.0, 0.32, 0.20, 0.95), 1.5)
					draw_line(sun_p + Vector2(0.0, 2.5), sun_p + Vector2(4.5, -2.0), Color(1.0, 0.82, 0.32, 0.95), 1.5)
					_draw_world_ellipse_arc(draw_epos_u + Vector2(0.0, esz_u * 0.20), esz_u * 0.29, esz_u * 0.29 * PERSP_Y, Color(0.20, 0.04, 0.02, 0.78), 3.0, 12, PI + 0.35, TAU - 0.35)
					_draw_world_ellipse_arc(draw_epos_u + Vector2(0.0, esz_u * 0.20), esz_u * 0.29, esz_u * 0.29 * PERSP_Y, Color(1.0, 0.44, 0.22, 0.76), 1.6, 12, PI + 0.35, TAU - 0.35)
				if float(en_u.get("shock_timer", 0.0)) > 0.0:
					var sk_step: float = floorf(_pulse_t * 10.0 + euid_f)
					var sk_a0: float = fposmod(sk_step * 1.7 + euid_f, TAU)
					var sk_p0: Vector2 = draw_epos_u + Vector2(cos(sk_a0) * esz_u * 0.24, sin(sk_a0) * esz_u * 0.16 - 4.0)
					var sk_p1: Vector2 = draw_epos_u + Vector2(cos(sk_a0 + 1.1) * esz_u * 0.14, sin(sk_a0 + 1.1) * esz_u * 0.12 - 9.0)
					var sk_p2: Vector2 = draw_epos_u + Vector2(cos(sk_a0 + 2.2) * esz_u * 0.26, sin(sk_a0 + 2.2) * esz_u * 0.16 - 2.0)
					draw_line(sk_p0, sk_p1, Color(0.14, 0.08, 0.02, 0.78), 2.8, true)
					draw_line(sk_p1, sk_p2, Color(0.14, 0.08, 0.02, 0.78), 2.6, true)
					draw_line(sk_p0, sk_p1, Color(1.0, 0.94, 0.42, 0.94), 1.6, true)
					draw_line(sk_p1, sk_p2, Color(0.76, 0.94, 1.0, 0.94), 1.3, true)
					_draw_world_ellipse_arc(draw_epos_u + Vector2(0.0, esz_u * 0.20), esz_u * 0.23, esz_u * 0.23 * PERSP_Y, Color(0.14, 0.08, 0.02, 0.72), 3.0, 10, sk_a0, sk_a0 + 1.25)
					_draw_world_ellipse_arc(draw_epos_u + Vector2(0.0, esz_u * 0.20), esz_u * 0.23, esz_u * 0.23 * PERSP_Y, Color(1.0, 0.92, 0.42, 0.72), 1.5, 10, sk_a0, sk_a0 + 1.25)
				if float(en_u.get("regen", 0.0)) > 0.0 and float(en_u.get("anti_heal_timer", 0.0)) <= 0.0:
					var rg_rim_p: float = 0.5 + 0.5 * sin(_pulse_t * 3.4 + euid_f * 0.37)
					_draw_world_ellipse_arc(draw_epos_u + Vector2(0.0, esz_u * 0.18), esz_u * 0.26, esz_u * 0.26 * PERSP_Y, Color(0.44, 0.94, 0.36, 0.26 + 0.22 * rg_rim_p), 1.6, 14, 0.2, PI - 0.2)
					if float(en_u["hp"]) < float(en_u["max_hp"]):
						var rg_ph: float = fposmod(_pulse_t * 1.15 + euid_f * 0.19, 1.0)
						var rg_p: Vector2 = draw_epos_u + Vector2(sin(rg_ph * TAU + euid_f) * esz_u * 0.18, esz_u * (0.12 - rg_ph * 0.46))
						var rg_a: float = sin(rg_ph * PI)
						draw_line(rg_p + Vector2(-3.4, 0.0), rg_p + Vector2(3.4, 0.0), Color(0.08, 0.16, 0.06, 0.85 * rg_a), 3.4)
						draw_line(rg_p + Vector2(0.0, -3.4), rg_p + Vector2(0.0, 3.4), Color(0.08, 0.16, 0.06, 0.85 * rg_a), 3.4)
						draw_line(rg_p + Vector2(-3.0, 0.0), rg_p + Vector2(3.0, 0.0), Color(0.56, 1.0, 0.42, 0.92 * rg_a), 1.8)
						draw_line(rg_p + Vector2(0.0, -3.0), rg_p + Vector2(0.0, 3.0), Color(0.56, 1.0, 0.42, 0.92 * rg_a), 1.8)
				if float(en_u.get("haste_timer", 0.0)) > 0.0:
					var h_dir: float = -float(en_u.get("facing", 1.0))
					var h_eid: String = str(en_u.get("id", ""))
					var is_fw_h: bool = h_eid == "frost_wyrm"
					var is_vr_h: bool = h_eid == "void_reaper"
					if is_fw_h or is_vr_h:
						var h_arc_col: Color = Color(0.76, 0.52, 1.0, 0.58) if is_vr_h else Color(0.56, 0.94, 1.0, 0.54)
						_draw_world_ellipse_arc((en_u["pos"] as Vector2) + Vector2(h_dir * 16.0, 12.0), esz_u * 0.36, esz_u * 0.36 * PERSP_Y, h_arc_col, 2.2, 20)
					for hi_s in range(2):
						var hs_ph: float = fposmod(_pulse_t * 2.6 + euid_f * 0.21 + float(hi_s) * 0.5, 1.0)
						var hs_y: float = -esz_u * (0.06 + float(hi_s) * 0.14)
						var hs_p0: Vector2 = draw_epos_u + Vector2(h_dir * (esz_u * 0.16 + hs_ph * 14.0), hs_y)
						var hs_p1: Vector2 = hs_p0 + Vector2(h_dir * (10.0 + 6.0 * (1.0 - hs_ph)), 0.0)
						var hs_a: float = sin(hs_ph * PI)
						var h_out_c: Color = Color(0.18, 0.06, 0.30, 0.56 * hs_a) if is_vr_h else (Color(0.08, 0.22, 0.34, 0.56 * hs_a) if is_fw_h else Color(0.16, 0.08, 0.02, 0.50 * hs_a))
						var h_in_c: Color = Color(0.84, 0.62, 1.0, 0.92 * hs_a) if is_vr_h else (Color(0.62, 0.96, 1.0, 0.92 * hs_a) if is_fw_h else Color(1.0, 0.90, 0.42, 0.86 * hs_a))
						draw_line(hs_p0, hs_p1, h_out_c, 3.4)
						draw_line(hs_p0, hs_p1, h_in_c, 1.8 if (is_fw_h or is_vr_h) else 1.6)
			var sh_taps_u: int = int(en_u.get("shield_taps", 0))
			if sh_taps_u > 0 or float(en_u.get("shield", 0.0)) > 0.0:
				var sh_c_u: Vector2 = draw_epos_u + Vector2(0.0, -4.0)
				var sh_fragile: bool = (sh_taps_u == 1)
				var sh_p: float = 0.5 + 0.5 * sin(_pulse_t * (10.5 if sh_fragile else 3.8) + float(int(en_u.get("uid", 0)) % 13))
				var sh_r_u: float = esz_u * (0.36 + 0.015 * sh_p)
				draw_circle(sh_c_u, sh_r_u, Color(0.42, 0.92, 1.0, 0.14 + (0.06 * sh_p if sh_fragile else 0.0)))
				var sh_arc_pts: int = 16 if biome_quality == 0 else 32
				if biome_quality > 0:
					draw_arc(sh_c_u, sh_r_u, 0.0, TAU, sh_arc_pts, Color(0.08, 0.22, 0.34, 0.58), 3.4)
				draw_arc(sh_c_u, sh_r_u, 0.0, TAU, sh_arc_pts, Color(1.0, 0.88, 0.44, 0.78 + 0.18 * sh_p) if sh_fragile else Color(0.72, 0.96, 1.0, 0.72), 1.8)
				draw_arc(sh_c_u, sh_r_u * 0.84, -PI * 0.82, -PI * 0.36, 12, Color(0.95, 0.99, 1.0, 0.78), 2.0)
				if sh_fragile and cam_zoom >= 0.48:
					var cr0: Vector2 = sh_c_u + Vector2(sh_r_u * 0.28, -sh_r_u * 0.58)
					var cr1: Vector2 = sh_c_u + Vector2(sh_r_u * 0.06, -sh_r_u * 0.14)
					var cr2: Vector2 = sh_c_u + Vector2(sh_r_u * 0.22, sh_r_u * 0.34)
					draw_line(cr0, cr1, Color(0.08, 0.18, 0.30, 0.86), 2.8, true)
					draw_line(cr1, cr2, Color(0.08, 0.18, 0.30, 0.86), 2.8, true)
					draw_line(cr0, cr1, Color(1.0, 0.95, 0.72, 0.92), 1.3, true)
					draw_line(cr1, cr2, Color(1.0, 0.95, 0.72, 0.92), 1.3, true)
				for pi_sh in range(mini(4, sh_taps_u)):
					var pa_sh: float = -PI * 0.5 + (float(pi_sh) - float(mini(4, sh_taps_u) - 1) * 0.5) * 0.45
					var pp_sh: Vector2 = sh_c_u + Vector2(cos(pa_sh), sin(pa_sh)) * sh_r_u
					_draw_world_diamond(pp_sh, 3.6, Color(1.0, 0.92, 0.48) if sh_fragile else Color(0.84, 0.99, 1.0), Color(0.08, 0.32, 0.46, 0.95), 1.1, pa_sh)
		elif k_code == 5:
			_draw_hero_upright(hid_cur, hmeta, hpos_s, hpos_draw, htgt_s, hero_moving, atk_anim_t)

	if selected_pad >= 0 and selected_pad < pads.size() and font != null:
		var sp_lbl: Dictionary = pads[selected_pad]
		var spos_lbl: Vector2 = sp_lbl["pos"]
		for oi_lbl in range(pads.size()):
			if oi_lbl == selected_pad:
				continue
			var op_lbl: Dictionary = pads[oi_lbl]
			if spos_lbl.distance_to(op_lbl["pos"]) <= 275.0 and str(op_lbl["tower_id"]) != "":
				var mid_l: Vector2 = (spos_lbl + (op_lbl["pos"] as Vector2)) * 0.5
				draw_string_outline(font, Vector2(mid_l.x - 80.0, mid_l.y + 8.0), I18n.t("link_preview"), HORIZONTAL_ALIGNMENT_CENTER, 160.0, 13, 3, Color(0.14, 0.06, 0.02, 0.96))
				draw_string(font, Vector2(mid_l.x - 80.0, mid_l.y + 8.0), I18n.t("link_preview"), HORIZONTAL_ALIGNMENT_CENTER, 160.0, 13, Color(1.0, 0.93, 0.42))

	_ensure_pad_ready_cache()
	for pi_h in range(pads.size()):
		var p_h: Dictionary = pads[pi_h]
		if str(p_h["tower_id"]) == "":
			continue
		var spt_h: Vector2 = p_h["pos"]
		if not cull_rect.has_point(spt_h):
			continue
		_draw_tower_pedestal_signboard(font, spt_h, p_h, pi_h)
		_draw_tower_ready_indicator(font, pi_h, spt_h, p_h, build_pulse)
		if pi_h == quick_pad and selected_pad < 0 and not bullet_time_active:
			var tip := spt_h + Vector2(0, -58.0 - 3.0 * build_pulse)
			_scratch_tri[0] = tip + Vector2(-11, -6)
			_scratch_tri[1] = tip
			_scratch_tri[2] = tip + Vector2(11, -6)
			draw_polyline(_scratch_tri, Color("351f14"), 9.0, true)
			draw_polyline(_scratch_tri, Color("6ff7dc"), 5.0, true)
		if int(p_h["ice_seal_hp"]) > 0:
			_draw_ice_sealed_hud(font, spt_h, p_h)

	for en_h in enemies:
		var epos_h: Vector2 = en_h["pos"]
		if not cull_rect.has_point(epos_h):
			continue
		var esz_h := _enemy_span(en_h)
		var draw_epos_h: Vector2 = _enemy_draw_position(en_h, esz_h)
		_draw_enemy_bars_and_status(font, en_h, draw_epos_h, esz_h, enemy_lod_lite)

	_draw_hero_level_pill(font, hid_cur, hpos_s, build_pulse)

	for prj in projectiles:
		var ppos_s: Vector2 = prj["pos"]
		var prev_s: Vector2 = prj.get("prev", prj["pos"])
		if not cull_rect.has_point(ppos_s) and not cull_rect.has_point(prev_s):
			continue
		var psrc: String = str(prj["src"])
		var pcol: Color = prj["col"]
		if FORGE_SHOT_SRCS.has(psrc):
			_draw_forge_shot(prj, CROWN_COL[psrc])
		elif psrc == "hero_am":
			var am_start: Vector2 = prj.get("start", prev_s)
			var am_tpos: Vector2 = prj.get("tpos", ppos_s)
			var am_dir: Vector2 = ppos_s.direction_to(am_tpos) if ppos_s.distance_squared_to(am_tpos) > 1.0 else (ppos_s - prev_s).normalized()
			var am_dist: float = ppos_s.distance_to(am_start)
			var am_tot: float = maxf(1.0, am_tpos.distance_to(am_start))
			var am_span: float = minf(34.0, am_dist)
			var am_u: float = clampf(am_dist / am_tot, 0.0, 1.0)
			var am_ut: float = clampf((am_dist - am_span) / am_tot, 0.0, 1.0)
			var am_head: Vector2 = ppos_s - Vector2(0.0, 4.0 * am_u * (1.0 - am_u) * 14.0)
			var am_tail: Vector2 = (ppos_s - am_dir * am_span) - Vector2(0.0, 4.0 * am_ut * (1.0 - am_ut) * 14.0)
			_draw_world_ellipse(ppos_s + Vector2(0.0, 14.0), 6.5, 6.5 * PERSP_Y, Color(0.06, 0.16, 0.28, 0.28))
			draw_line(am_tail, am_head, Color(0.06, 0.22, 0.42, 0.54), 7.2, true)
			draw_line(am_tail, am_head, Color(0.24, 0.90, 1.0, 0.74), 4.4, true)
			draw_line(am_tail.lerp(am_head, 0.42), am_head, Color(0.94, 0.99, 1.0, 0.92), 2.0, true)
			for fi_am in range(2):
				var ft_am: Vector2 = am_head.lerp(am_tail, 0.34 + float(fi_am) * 0.34)
				_draw_world_diamond(ft_am, 3.0 - float(fi_am) * 0.7, Color(0.86, 0.99, 1.0, 0.88), Color(0.08, 0.28, 0.48, 0.78), 0.9, _pulse_t * 5.0 + float(fi_am))
			draw_circle(am_head, 8.5, Color(0.20, 0.92, 1.0, 0.28))
			_draw_world_diamond(am_head, 6.6, Color(0.74, 0.98, 1.0), Color(0.06, 0.22, 0.42, 0.92), 1.3, _pulse_t * 7.5)
			_draw_world_diamond(am_head, 3.6, Color(1.0, 0.96, 0.72), Color(0.20, 0.86, 1.0, 0.80), 0.9, -_pulse_t * 7.5)
		else:
			_draw_world_ellipse(ppos_s + Vector2(0.0, 12.0), 5.5, 5.5 * PERSP_Y, Color(0.08, 0.05, 0.09, 0.24))
			draw_line(prev_s, ppos_s, Color(pcol.r, pcol.g, pcol.b, 0.22), 11.0, true)
			draw_line(prev_s, ppos_s, Color(0.12, 0.06, 0.04, 0.48), 7.2, true)
			draw_line(prev_s, ppos_s, Color(pcol.r, pcol.g, pcol.b, 0.80), 4.6, true)
			draw_line(prev_s.lerp(ppos_s, 0.38), ppos_s, Color(1.0, 0.98, 0.90, 0.86), 2.0, true)
			draw_circle(ppos_s, 11.4, Color(pcol.r, pcol.g, pcol.b, 0.14))
			draw_circle(ppos_s, 7.6, Color(pcol.r, pcol.g, pcol.b, 0.30))
			_draw_world_diamond(ppos_s, 6.2, pcol.lightened(0.26), Color(0.14, 0.07, 0.03, 0.90), 1.3, _pulse_t * 6.0)
			draw_circle(ppos_s, 2.6, Color(1.0, 0.99, 0.92))

	for pt in particles:
		var pk: String = str(pt.get("kind", "ring"))
		var alpha: float = clampf(float(pt["t"]) / maxf(0.01, float(pt.get("max_t", 0.25))), 0.0, 1.0)
		var base_c: Color = pt["col"]
		var c_fade: Color = Color(base_c.r, base_c.g, base_c.b, base_c.a * alpha)
		if pk == "beam":
			var ba: Vector2 = pt["a"]
			var bb: Vector2 = pt["b"]
			if not cull_rect.has_point(ba) and not cull_rect.has_point(bb) and not cull_rect.has_point((ba + bb) * 0.5):
				continue
			var bw_l: float = float(pt.get("w", 3.0))
			var b_st: int = int(pt.get("style", 0))
			draw_line(ba, bb, Color(base_c.r, base_c.g, base_c.b, 0.22 * alpha), bw_l + 9.2, true)
			draw_line(ba, bb, Color(0.12, 0.06, 0.04, 0.52 * alpha), bw_l + 4.2, true)
			draw_line(ba, bb, c_fade, bw_l + 2.2, true)
			draw_line(ba, bb, Color(1.0, 1.0, 1.0, 0.88 * alpha), bw_l * 0.55, true)
			draw_circle(ba, (bw_l + 4.0) * alpha, Color(base_c.r, base_c.g, base_c.b, 0.28 * alpha))
			draw_circle(bb, (bw_l + 7.5) * alpha, Color(base_c.r, base_c.g, base_c.b, 0.30 * alpha))
			draw_circle(bb, (bw_l + 2.4) * alpha, Color(1.0, 0.99, 0.92, 0.84 * alpha))
			if b_st == 1:
				var b_diff: Vector2 = bb - ba
				var b_perp: Vector2 = Vector2(-b_diff.y, b_diff.x).normalized()
				var bm1: Vector2 = ba.lerp(bb, 0.35) + b_perp * (7.5 * sin(alpha * TAU))
				var bm2: Vector2 = ba.lerp(bb, 0.70) - b_perp * (7.5 * sin(alpha * TAU))
				draw_line(ba, bm1, Color(1.0, 0.72, 0.24, 0.84 * alpha), 1.8, true)
				draw_line(bm1, bm2, Color(1.0, 0.72, 0.24, 0.84 * alpha), 1.8, true)
				draw_line(bm2, bb, Color(1.0, 0.72, 0.24, 0.84 * alpha), 1.8, true)
				_draw_world_diamond(bb, 5.2 * alpha + 1.8, Color(0.92, 0.52, 1.0, alpha), Color(0.16, 0.04, 0.24, 0.92 * alpha), 1.2)
			elif b_st == 2:
				var b2_mid: Vector2 = ba.lerp(bb, 0.5)
				_draw_world_diamond(b2_mid, 4.2 * alpha + 1.2, Color(1.0, 0.96, 0.72, alpha), Color(0.24, 0.14, 0.04, 0.85 * alpha), 1.1)
				_draw_world_diamond(bb, 5.8 * alpha + 1.6, Color(1.0, 0.98, 0.86, alpha), Color(0.24, 0.14, 0.04, 0.88 * alpha), 1.2, PI * 0.25)
			elif b_st == 3:
				var b3_diff: Vector2 = bb - ba
				var b3_perp: Vector2 = Vector2(-b3_diff.y, b3_diff.x).normalized()
				for ci_b in range(3):
					var cf_t: float = 0.28 + float(ci_b) * 0.24
					var cf_p: Vector2 = ba.lerp(bb, cf_t) + b3_perp * (5.2 if ci_b % 2 == 0 else -5.2)
					_draw_world_diamond(cf_p, 3.6 * alpha + 1.0, Color(0.88, 0.99, 1.0, alpha), Color(0.08, 0.24, 0.42, 0.86 * alpha), 1.0)
			elif b_st == 4:
				var b4_diff: Vector2 = bb - ba
				var b4_perp: Vector2 = Vector2(-b4_diff.y, b4_diff.x).normalized()
				for pi_b in range(3):
					var pf_t: float = 0.26 + float(pi_b) * 0.26
					var pf_p: Vector2 = ba.lerp(bb, pf_t) + b4_perp * (4.8 * sin(alpha * TAU + float(pi_b) * 1.9))
					draw_circle(pf_p, 3.4 * alpha + 1.2, Color(0.10, 0.24, 0.06, 0.78 * alpha))
					draw_circle(pf_p, 2.2 * alpha + 0.8, Color(0.68, 1.0, 0.30, 0.92 * alpha))
			_draw_world_ellipse(bb + Vector2(0.0, 10.0), 12.0 * alpha + 4.0, (12.0 * alpha + 4.0) * PERSP_Y, Color(base_c.r, base_c.g, base_c.b, 0.26 * alpha))
		elif pk == "bolt":
			var w_pts: PackedVector2Array = pt["pts"]
			if w_pts.size() >= 2:
				if not cull_rect.has_point(w_pts[0]) and not cull_rect.has_point(w_pts[w_pts.size() - 1]):
					continue
				draw_polyline(w_pts, Color(base_c.r, base_c.g, base_c.b, 0.24 * alpha), 9.4)
				draw_polyline(w_pts, Color(0.08, 0.12, 0.22, 0.58 * alpha), 5.6)
				draw_polyline(w_pts, c_fade, 3.6)
				draw_polyline(w_pts, Color(1.0, 1.0, 1.0, 0.92 * alpha), 1.6)
				if pt.has("fork_a") and pt.has("fork_b"):
					draw_line(pt["fork_a"], pt["fork_b"], Color(base_c.r, base_c.g, base_c.b, 0.30 * alpha), 4.8, true)
					draw_line(pt["fork_a"], pt["fork_b"], Color(base_c.r, base_c.g, base_c.b, 0.80 * alpha), 1.8, true)
				var bolt_end: Vector2 = w_pts[w_pts.size() - 1]
				draw_circle(bolt_end, 10.5 * alpha + 2.0, Color(base_c.r, base_c.g, base_c.b, 0.26 * alpha))
				_draw_world_diamond(bolt_end, 4.4 * alpha + 1.4, Color(1.0, 1.0, 0.94, alpha), Color(base_c.r, base_c.g, base_c.b, 0.88 * alpha), 1.0)
		elif pk == "sparkle":
			var sp_p: Vector2 = pt["pos"]
			if not cull_rect.has_point(sp_p):
				continue
			var sp_r: float = float(pt.get("r", 3.6)) * (0.55 + 0.45 * alpha)
			_draw_world_diamond(sp_p, sp_r, c_fade, Color(0.16, 0.08, 0.02, 0.85 * alpha), 1.1)
			draw_circle(sp_p, maxf(1.0, sp_r * 0.32), Color(1.0, 0.98, 0.86, alpha))
		elif pk == "orb":
			var u_o: float = 1.0 - alpha
			var p0_o: Vector2 = pt["a"]
			var pc_o: Vector2 = pt["ctrl"]
			var p1_o: Vector2 = pt["b"]
			var cur_po: Vector2 = p0_o.lerp(pc_o, u_o).lerp(pc_o.lerp(p1_o, u_o), u_o)
			if not cull_rect.has_point(cur_po):
				continue
			var ut_o: float = maxf(0.0, u_o - 0.16)
			var tail_po: Vector2 = p0_o.lerp(pc_o, ut_o).lerp(pc_o.lerp(p1_o, ut_o), ut_o)
			var orad_o: float = float(pt.get("r", 3.4)) * (0.65 + 0.35 * sin(u_o * PI))
			draw_line(tail_po, cur_po, Color(0.10, 0.06, 0.03, 0.62 * alpha), orad_o * 1.7, true)
			draw_line(tail_po, cur_po, Color(base_c.r, base_c.g, base_c.b, 0.78 * alpha), orad_o * 0.95, true)
			draw_circle(cur_po, orad_o + 1.1, Color(0.12, 0.06, 0.03, 0.88 * alpha))
			draw_circle(cur_po, orad_o, c_fade)
			draw_circle(cur_po + Vector2(-0.7, -0.7), maxf(1.0, orad_o * 0.36), Color(1.0, 0.98, 0.88, alpha))
		else:
			var max_r: float = float(pt["r"])
			if max_r < 22.0:
				var r_center: Vector2 = pt["pos"]
				if not cull_rect.has_point(r_center):
					continue
				var cur_r: float = lerpf(max_r * 0.35, max_r, 1.0 - alpha)
				_draw_world_ellipse(r_center, cur_r, cur_r * PERSP_Y, Color(base_c.r, base_c.g, base_c.b, 0.18 * alpha))
				_draw_world_ellipse_arc(r_center, cur_r, cur_r * PERSP_Y, c_fade, 2.4, 24)

	if bullet_time_active and show_aim_reticle and aim_skill_id != "":
		var apos: Vector2 = aim_world_pos
		var arad: float = SKILL_RADII[aim_skill_id]
		# Use the cast's true radius, not the shorter perspective ellipse used for shadows.
		var targets := _skill_targets(aim_skill_id, apos)
		var rim := Color("83eaff") if aim_skill_id == "blizzard" else Color("ffda64")
		if targets.mobs.is_empty() and targets.seals.is_empty():
			rim = Color("ef927e")
		draw_circle(apos, arad, Color(rim, 0.14))
		draw_arc(apos, arad, 0.0, TAU, 64, Color(0.08, 0.05, 0.02, 0.55), 5.0)
		draw_arc(apos, arad, 0.0, TAU, 64, rim, 2.5)
		draw_arc(apos, arad * 0.62, 0.0, TAU, 48, Color(rim, 0.48), 1.6)
		draw_line(apos - Vector2.RIGHT * 22.0, apos + Vector2.RIGHT * 22.0, rim, 1.8)
		draw_line(apos - Vector2.UP * 22.0, apos + Vector2.UP * 22.0, rim, 1.8)
		if aim_skill_id == "blizzard":
			for si in range(6):
				var sa: float = _pulse_t * 0.7 + float(si) * (TAU / 6.0)
				var sp0: Vector2 = apos + Vector2.from_angle(sa) * (arad * 0.28)
				var sp1: Vector2 = apos + Vector2.from_angle(sa) * (arad * 0.58)
				draw_line(sp0, sp1, Color(rim, 0.62), 1.6, true)
				_draw_world_diamond(sp1, 3.8, rim, Color(0.08, 0.18, 0.30, 0.85), 1.1, sa)
		else:
			var sky_a: float = 0.28 + 0.24 * sin(_pulse_t * 6.0)
			draw_line(apos, apos + Vector2(0.0, -140.0), Color(rim, sky_a), 2.4, true)
			for ti in range(4):
				var ta: float = _pulse_t * 1.1 + float(ti) * (PI * 0.5)
				var t_tip: Vector2 = apos + Vector2.from_angle(ta) * (arad * 0.82)
				var t_l: Vector2 = apos + Vector2.from_angle(ta - 0.12) * (arad * 0.96)
				var t_r: Vector2 = apos + Vector2.from_angle(ta + 0.12) * (arad * 0.96)
				draw_line(t_l, t_tip, rim, 2.0, true)
				draw_line(t_r, t_tip, rim, 2.0, true)
		for ci in range(4):
			var ca: float = _pulse_t * 0.8 + float(ci) * (PI * 0.5)
			_draw_world_diamond(apos + Vector2.from_angle(ca) * arad, 5.2, rim, Color.BLACK, 1.3, ca)
		for en in targets.mobs:
			_draw_world_diamond(en.pos + Vector2.DOWN * 9.0, 6.0, rim, Color.BLACK, 1.5)
		for pad in targets.seals:
			_draw_world_ellipse_arc(pad.pos, 45.0, 30.0, rim, 3.0)

	if font != null:
		for ft in floating_texts:
			var ftxt: String = str(ft["txt"])
			var fp: Vector2 = ft["pos"]
			if not cull_rect.has_point(fp):
				continue
			var max_ft: float = maxf(0.1, float(ft.get("max_t", 1.1)))
			var rem_ft: float = clampf(float(ft["t"]), 0.0, max_ft)
			var life_p: float = 1.0 - (rem_ft / max_ft)
			var tier: int = int(ft.get("tier", 1))
			var peak_sc: float = 1.42 if tier == 3 else (1.28 if tier == 2 else 1.16)
			var pop_sc: float = 1.0
			if life_p < 0.14:
				pop_sc = lerpf(0.72, peak_sc, life_p / 0.14)
			elif life_p < 0.34:
				pop_sc = lerpf(peak_sc, 1.0, (life_p - 0.14) / 0.20)
			var fade_a: float = clampf(rem_ft / 0.26, 0.0, 1.0)
			var base_fc: Color = ft["col"]
			var f_sz: int = 21 if tier == 3 else (19 if tier == 2 else 17)
			if bool(ft.get("is_crit", false)):
				if bool(ft.get("is_hvt", false)):
					f_sz = 20 if tier >= 3 else 18
				else:
					f_sz = 14
			var s_fp: Vector2 = world_to_screen(fp)
			if s_fp.y < 112.0:
				s_fp.y = 112.0 + float(int(ft.get("clamp_slot", 0))) * 16.0
			draw_set_transform(s_fp, 0.0, Vector2(cam_zoom * pop_sc, cam_zoom * pop_sc))
			if tier == 3:
				var ft_w: float = clampf(font.get_string_size(ftxt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sz).x + 22.0, 56.0, 260.0)
				var pill_r: Rect2 = Rect2(-ft_w * 0.5, -14.0, ft_w, 26.0)
				draw_rect(pill_r, Color(0.14, 0.07, 0.03, 0.72 * fade_a), true)
				draw_rect(pill_r, Color(base_fc.r, base_fc.g, base_fc.b, 0.84 * fade_a), false, 1.8)
				var d_rim: Color = Color(0.14, 0.07, 0.03, 0.90 * fade_a)
				var d_fill: Color = Color(base_fc.r, base_fc.g, base_fc.b, 0.92 * fade_a)
				for d_side in 2:
					var dx: float = -ft_w * 0.5 if d_side == 0 else ft_w * 0.5
					_scratch_quad[0] = Vector2(dx, -5.0)
					_scratch_quad[1] = Vector2(dx + 4.0, -1.0)
					_scratch_quad[2] = Vector2(dx, 3.0)
					_scratch_quad[3] = Vector2(dx - 4.0, -1.0)
					draw_colored_polygon(_scratch_quad, d_rim)
					_scratch_quad[0] = Vector2(dx, -4.0)
					_scratch_quad[1] = Vector2(dx + 3.0, -1.0)
					_scratch_quad[2] = Vector2(dx, 2.0)
					_scratch_quad[3] = Vector2(dx - 3.0, -1.0)
					draw_colored_polygon(_scratch_quad, d_fill)
			draw_string(font, Vector2(-218.5, 8.2), ftxt, HORIZONTAL_ALIGNMENT_CENTER, 440.0, f_sz, Color(0.07, 0.03, 0.01, 0.74 * fade_a))
			draw_string_outline(font, Vector2(-220.0, 6.5), ftxt, HORIZONTAL_ALIGNMENT_CENTER, 440.0, f_sz, 6 if tier == 3 else (5 if tier == 2 else 4), Color(0.15, 0.06, 0.02, 0.98 * fade_a))
			draw_string(font, Vector2(-220.0, 6.5), ftxt, HORIZONTAL_ALIGNMENT_CENTER, 440.0, f_sz, Color(base_fc.r, base_fc.g, base_fc.b, fade_a))
		_apply_world_draw_xform()

	_draw_kick_px = Vector2.ZERO # HUD and input never inherit the impact.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_biome.draw_paper_light(self, Vector2(vw, vh), chapter_tier, biome_quality)
	_boss_alert_rect = Rect2()


	var boss_en: Dictionary = get_active_boss()
	if not boss_en.is_empty() and font != null:
		var b_scr: Vector2 = world_to_screen(boss_en["pos"])
		if b_scr.x < 12.0 or b_scr.x > vw - 12.0 or b_scr.y < 64.0 or b_scr.y > vh - 68.0:
			var on_left: bool = b_scr.x < vw * 0.5
			var edge_y: float = clampf(b_scr.y - 19.0, 108.0, vh - 118.0)
			var edge_w: float = 136.0
			var edge_r: Rect2 = Rect2(28.0 if on_left else vw - (edge_w + 28.0), edge_y, edge_w, 38.0)
			_boss_alert_rect = edge_r
			var b_wind: bool = _has_threat_boss_cast(boss_en) and float(boss_en.get("cast_cd", 99.0)) > 0.0 and float(boss_en.get("cast_cd", 99.0)) < 2.5
			var b_hp_pct: int = int(round(100.0 * float(boss_en["hp"]) / maxf(1.0, float(boss_en["max_hp"]))))
			var wp_e: float = (0.5 + 0.5 * sin(_pulse_t * 14.0)) if b_wind else 0.0
			draw_rect(Rect2(edge_r.position + Vector2(0.0, 2.5), edge_r.size), Color(0.08, 0.03, 0.01, 0.65))
			draw_rect(edge_r, Color(0.66, 0.14, 0.10, 0.97) if b_wind else Color(0.54, 0.11, 0.14, 0.95))
			draw_rect(edge_r.grow(1.0), Color(0.14, 0.05, 0.02, 0.95), false, 1.5)
			draw_rect(edge_r, Color(1.0, 0.42 + 0.46 * wp_e, 0.18 + 0.18 * wp_e) if b_wind else Color(1.0, 0.84, 0.30), false, 2.4 if b_wind else 2.0)
			var arrow_txt: String = ("⚠ " if b_wind else "") + I18n.tf("boss_edge_left_fmt" if on_left else "boss_edge_right_fmt", [b_hp_pct])
			draw_string_outline(font, Vector2(edge_r.position.x + 6.0, edge_r.position.y + 25.0), arrow_txt, HORIZONTAL_ALIGNMENT_CENTER, edge_r.size.x - 12.0, 13, 3, Color(0.14, 0.05, 0.02, 0.98))
			draw_string(font, Vector2(edge_r.position.x + 6.0, edge_r.position.y + 25.0), arrow_txt, HORIZONTAL_ALIGNMENT_CENTER, edge_r.size.x - 12.0, 13, Color(1.0, 0.94, 0.52))

func retry_wave() -> int:
	return int(_deployment.get("wave", wave)) + 1

func save_and_retreat() -> void:
	if not vault_mode:
		GameData.save_battle_checkpoint(_deployment if in_wave else serialize_battle())

func serialize_battle() -> Dictionary:
	var live_escapes: Array[Dictionary] = []
	for en_s in enemies:
		if float(en_s.get("escape_timer", 0.0)) > 0.0 and float(en_s.get("hp", 0.0)) > 0.0:
			live_escapes.append({"uid": int(en_s.get("uid", 0)), "escape_timer": float(en_s["escape_timer"])})
	return {
		"chapter_tier": chapter_tier,
		"ascension_lv": ascension_lv,
		"run_mutators": run_mutators.duplicate(),
		"wave": wave,
		"battle_start_wave": battle_start_wave,
		"last_cleared_wave": last_cleared_wave,
		"campaign_reward_claimed": campaign_reward_claimed,
		"endless_souls_baseline": _endless_souls_baseline,
		"w40_relic_offered": _w40_relic_offered,
		"vault_prep_timer": vault_prep_timer,
		"pending_relics": _pending_relics,
		"pending_relic_queue": pending_relic_queue.duplicate(true),
		"endless_mode": endless_mode,
		"gold": gold,
		"run_souls": run_souls,
		"run_souls_earned": run_souls_earned,
		"frost_gate": frost_gate if can_plan_gate() else -1,
		"hammers": hammers,
		"holy_grace_ready": holy_grace_ready,
		"soul_overdrive_timer": soul_overdrive_timer,
		"skill_cds": skill_cds.duplicate(),
		"bounty_escape_timers": live_escapes,
		"bounty_cd": bounty_cd,
		"bounty_charges": bounty_charges,
		"bounty_unlocked": _bounty_unlocked,
		"bounty_relics_claimed": bounty_relics_claimed,
		"bounty_hammer_claimed": bounty_hammer_claimed,
		"xp_boss_cd": xp_boss_cd,
		"xp_boss_charges": xp_boss_charges,
		"xp_boss_unlocked": _xp_boss_unlocked,
		"soul_hammers_bought": soul_hammers_bought,
		"relics_owned": relics_owned,
		"damage_stats": damage_stats,
		"retired_dmg_total": _retired_dmg_total,
		"retired_kills_total": _retired_kills_total,
		"hero_id": str(hero["id"]),
		"hero_lv": int(hero["lv"]),
		"hero_xp": float(hero["xp"]),
		"hero_ult_cd": float(hero.get("ult_cd", 0.0)),
		"hero_dash_cd": float(hero.get("dash_cd", 0.0)),
		"hero_pos": [float((hero["pos"] as Vector2).x), float((hero["pos"] as Vector2).y)],
		"pads": pads,
		"battle_seed": str(battle_seed),
		"battle_rng_state": str(battle_rng.state)
	}

func restore_battle(st: Dictionary) -> void:
	var tier: int = int(st.get("chapter_tier", 0))
	var is_endless: bool = bool(st.get("endless_mode", false))
	start_battle(tier, false, false)
	ascension_lv = int(st.get("ascension_lv", 0))
	if st.has("run_mutators") and typeof(st["run_mutators"]) == TYPE_ARRAY:
		run_mutators.clear()
		for rm in st["run_mutators"]:
			run_mutators.append(str(rm))
	wave = int(st.get("wave", 0))
	endless_mode = is_endless or wave > GameData.CAMPAIGN_WAVES
	# Legacy snapshots at campaign final wave came from a launch, not a victory.
	if not endless_mode and wave == GameData.CAMPAIGN_WAVES:
		wave = GameData.CAMPAIGN_WAVES - 1
	battle_start_wave = int(st.get("battle_start_wave", GameData.CAMPAIGN_WAVES if endless_mode else 0))
	last_cleared_wave = maxi(battle_start_wave, int(st.get("last_cleared_wave", wave)))
	campaign_reward_claimed = bool(st.get("campaign_reward_claimed", endless_mode))
	_endless_souls_baseline = maxi(0, int(st.get("endless_souls_baseline", 0)))
	_w40_relic_offered = bool(st.get("w40_relic_offered", endless_mode))
	vault_prep_timer = maxf(0.0, float(st.get("vault_prep_timer", 0.0)))
	gold = int(st.get("gold", gold))
	run_souls = int(st.get("run_souls", run_souls))
	run_souls_earned = maxi(run_souls, int(st.get("run_souls_earned", run_souls)))
	var reserved := int(st.get("frost_gate", -1))
	if reserved >= 0 and can_plan_gate() and run_souls > 0 and scout_next_wave().gates.has(reserved):
		frost_gate = reserved
	hammers = int(st.get("hammers", 0))
	holy_grace_ready = bool(st.get("holy_grace_ready", true))
	soul_overdrive_timer = clampf(float(st.get("soul_overdrive_timer", 0.0)), 0.0, 24.0)
	var saved_scds: Variant = st.get("skill_cds", {})
	if typeof(saved_scds) == TYPE_DICTIONARY:
		for sk_k in skill_cds.keys():
			if (saved_scds as Dictionary).has(sk_k):
				skill_cds[sk_k] = clampf(float((saved_scds as Dictionary)[sk_k]), 0.0, float(skill_max_cds.get(sk_k, 30.0)))
	var saved_esc: Variant = st.get("bounty_escape_timers", [])
	if typeof(saved_esc) == TYPE_ARRAY and not (saved_esc as Array).is_empty():
		var esc_map: Dictionary = {}
		for se in (saved_esc as Array):
			if typeof(se) == TYPE_DICTIONARY:
				esc_map[int((se as Dictionary).get("uid", -1))] = maxf(0.0, float((se as Dictionary).get("escape_timer", 0.0)))
		for en_r in enemies:
			var r_uid: int = int(en_r.get("uid", -1))
			if esc_map.has(r_uid):
				en_r["escape_timer"] = esc_map[r_uid]
	if allows_optional_bosses():
		_bounty_unlocked = bool(st.get("bounty_unlocked", wave >= BOUNTY_UNLOCK_WAVE))
		bounty_cd = maxf(0.0, float(st.get("bounty_cd", 0.0)))
		var def_b_ch: int = 0 if (not _bounty_unlocked or (not st.has("bounty_charges") and bounty_cd > 0.0)) else 1
		bounty_charges = clampi(int(st.get("bounty_charges", def_b_ch)), 0, OPTIONAL_BOSS_MAX_CHARGES)
		if not _bounty_unlocked:
			bounty_charges = 0
			bounty_cd = 0.0
		elif bounty_charges >= OPTIONAL_BOSS_MAX_CHARGES:
			bounty_cd = 0.0
		elif bounty_cd <= 0.0:
			bounty_cd = get_bounty_cd_duration()
		_xp_boss_unlocked = bool(st.get("xp_boss_unlocked", wave >= XP_BOSS_UNLOCK_WAVE))
		xp_boss_cd = maxf(0.0, float(st.get("xp_boss_cd", 0.0)))
		var def_x_ch: int = 0 if (not _xp_boss_unlocked or (not st.has("xp_boss_charges") and xp_boss_cd > 0.0)) else 1
		xp_boss_charges = clampi(int(st.get("xp_boss_charges", def_x_ch)), 0, OPTIONAL_BOSS_MAX_CHARGES)
		if not _xp_boss_unlocked:
			xp_boss_charges = 0
			xp_boss_cd = 0.0
		elif xp_boss_charges >= OPTIONAL_BOSS_MAX_CHARGES:
			xp_boss_cd = 0.0
		elif xp_boss_cd <= 0.0:
			xp_boss_cd = get_xp_boss_cd_duration()
	bounty_relics_claimed = maxi(0, int(st.get("bounty_relics_claimed", 0)))
	bounty_hammer_claimed = bool(st.get("bounty_hammer_claimed", false))
	soul_hammers_bought = clampi(int(st.get("soul_hammers_bought", 0)), 0, SOUL_HAMMER_MAX)
	relics_owned = (st.get("relics_owned", {}) as Dictionary).duplicate(true)
	if relics_owned.has("xp_overdrive"):
		relics_owned["xp_overdrive"] = clampi(int(relics_owned["xp_overdrive"]), 0, XP_OVERDRIVE_MAX_STACKS)
	var ds: Dictionary = st.get("damage_stats", {})
	for k in damage_stats.keys():
		if ds.has(k):
			damage_stats[k] = float(ds[k])
	_retired_dmg_total = float(st.get("retired_dmg_total", 0.0))
	_retired_kills_total = int(st.get("retired_kills_total", 0))
	var saved_hid: String = str(st.get("hero_id", hero["id"]))
	if GameData.HEROES.has(saved_hid):
		hero["id"] = saved_hid
	hero["lv"] = int(st.get("hero_lv", 1))
	hero["xp"] = float(st.get("hero_xp", 0.0))
	hero["ult_cd"] = clampf(float(st.get("hero_ult_cd", 0.0)), 0.0, float(hero.get("ult_max_cd", 24.0)))
	hero["dash_cd"] = clampf(float(st.get("hero_dash_cd", 0.0)), 0.0, 5.0)
	var saved_hpos: Variant = st.get("hero_pos", [])
	if typeof(saved_hpos) == TYPE_ARRAY and (saved_hpos as Array).size() >= 2:
		var hp_restored: Vector2 = Vector2(clampf(float(saved_hpos[0]), 46.0, world_w - 46.0), clampf(float(saved_hpos[1]), 76.0, world_h - 76.0))
		hero["pos"] = hp_restored
		hero["target_pos"] = hp_restored
	var saved_pads: Array = st.get("pads", [])
	for i in range(mini(pads.size(), saved_pads.size())):
		var sp: Dictionary = saved_pads[i]
		for k in ["tower_id", "mythic_id", "p1", "p2", "level", "branch", "star_lv", "spent", "built_wave", "dealt_dmg", "kills", "prio"]:
			if sp.has(k):
				if k in ["level", "star_lv", "spent", "built_wave", "kills"]:
					pads[i][k] = int(sp[k])
				elif k == "dealt_dmg":
					pads[i][k] = float(sp[k])
				else:
					pads[i][k] = sp[k]
		if str(pads[i]["tower_id"]) != "":
			pads[i]["tower_serial"] = _next_tower_serial
			_next_tower_serial += 1
		if pads[i].prio not in PRIO_ORDER or (pads[i].prio == "air" and not can_target_air(pads[i])):
			pads[i].prio = "first"
	if endless_mode:
		_update_abyss_anomaly(wave + 1)
	else:
		active_anomaly = ""
	var offers: Array = st.get("pending_relics", [])
	if not offers.is_empty():
		pending_relic_queue.append(offers.duplicate(true))
	var q_offers: Array = st.get("pending_relic_queue", [])
	for qo in q_offers:
		if typeof(qo) == TYPE_ARRAY and not (qo as Array).is_empty():
			pending_relic_queue.append((qo as Array).duplicate(true))
	if st.has("battle_seed"):
		var raw_seed: Variant = st["battle_seed"]
		battle_seed = int(raw_seed) if typeof(raw_seed) == TYPE_INT else str(raw_seed).to_int()
		_battle_seed_explicit = true
		battle_rng.seed = battle_seed
	if st.has("battle_rng_state"):
		var raw_state: Variant = st["battle_rng_state"]
		battle_rng.state = int(raw_state) if typeof(raw_state) == TYPE_INT else str(raw_state).to_int()
	if not pending_relic_queue.is_empty():
		_pop_next_relic_modal()
	_rebuild_enemy_uid_index()
	_recompute_bonds()
	_invalidate_aura_cache()
	_invalidate_pad_draw_caches()
	_pad_badge_keys.resize(pads.size())
	_pad_badge_keys.fill(-1)
	_pad_badge_cache.resize(pads.size())
	_pad_badge_cache.fill("")
	sync_wave1_auto_state()
	_mark_hud_dirty()
	_flush_hud_dirty()
	queue_redraw()
