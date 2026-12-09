class_name Arena
extends Control

signal pad_selected(pad_idx: int)
signal branch_choice_requested(pad_idx: int, tower_id: String)
signal relic_choice_requested(options: Array)
signal battle_ended(kind: String, summary: Dictionary)
signal toast_requested(msg: String, col: Color)
signal hud_dirty

var chapter_tier: int = 0
var ascension_lv: int = 0
var world_w: float = 1280.0
var world_h: float = 720.0
var cam_x: float = 0.0
var cam_center: Vector2 = Vector2(640.0, 360.0)
var cam_zoom: float = 0.88

var wave: int = 0
var in_wave: bool = false
var endless_mode: bool = false
var vault_mode: bool = false
var vault_timer: float = 90.0
var vault_gold_earned: int = 0
var auto_wave: bool = false
var auto_wave_delay: float = 0.0
var auto_combat: bool = true
var _auto_skill_gcd: float = 0.0
var serpent_wards: Array[Dictionary] = []
var wave_overtime: float = 28.0
var game_speed: float = 1.0
var bullet_time_active: bool = false
var battle_paused_by_modal: bool = false
var aim_skill_id: String = ""
var aim_world_pos: Vector2 = Vector2.ZERO

var gold: int = 260
var run_souls: int = 0
var hammers: int = 0
var holy_grace_ready: bool = true
var soul_overdrive_timer: float = 0.0
var bounty_cd: float = 0.0
var bounty_used_this_wave: bool = false
var skill_cds: Dictionary = {"blizzard": 0.0, "thunder": 0.0}
var skill_max_cds: Dictionary = {"blizzard": 16.0, "thunder": 13.0}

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
var spawn_queue: Array[Dictionary] = []
var spawn_timer: float = 0.0
var projectiles: Array[Dictionary] = []
var floating_texts: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var loot_drops: Array[Dictionary] = []
var telegraphs: Array[Dictionary] = []

var selected_pad: int = -1
var pending_sell_pad: int = -1
var relics_owned: Dictionary = {}
var pending_relic_queue: Array[Array] = []
var _relic_modal_open: bool = false
var active_bonds: Array[String] = []
var _mythic_counts: Dictionary = {}
var damage_stats: Dictionary = {
	"archer": 0.0, "frost": 0.0, "poison": 0.0, "cannon": 0.0,
	"lightning": 0.0, "aura": 0.0, "hero": 0.0, "skills": 0.0
}

var hero: Dictionary = {
	"id": "blademaster",
	"pos": Vector2(640.0, 356.0),
	"target_pos": Vector2(640.0, 356.0),
	"dashing": false,
	"lv": 1,
	"xp": 0.0,
	"atk_cd": 0.0,
	"ult_cd": 0.0,
	"ult_max_cd": 14.0,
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
var _pinch_start_zoom: float = 0.88
var _pinch_anchor_world: Vector2 = Vector2.ZERO
var _radar_scrub_touch: int = -99
var _boss_alert_rect: Rect2 = Rect2()
var _saw_screen_touch: bool = false
var _mouse_dragging: bool = false
var _mouse_press_pos: Vector2 = Vector2.ZERO
var _next_enemy_uid: int = 1
var _gem_bonuses: Dictionary = {}
var _econ_zone_bonus: float = 0.0
var _active_pad_idx_for_credit: int = -1

const PRIO_ORDER: Array[String] = ["first", "boss", "strong"]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	resized.connect(_on_resized)

func _on_resized() -> void:
	_clamp_camera()
	queue_redraw()

func _vp_w() -> float:
	return maxf(640.0, size.x)

func _vp_h() -> float:
	return maxf(360.0, size.y)

func get_min_zoom() -> float:
	var fit_w: float = maxf(320.0, _vp_w() - 28.0) / maxf(1.0, world_w)
	var fit_h: float = maxf(200.0, _vp_h() - 140.0) / maxf(1.0, world_h)
	return clampf(minf(fit_w, fit_h) * 0.94, 0.32, 0.70)

func get_fit_zoom() -> float:
	var fit_w: float = maxf(320.0, _vp_w() - 32.0) / maxf(1.0, world_w)
	var fit_h: float = maxf(200.0, _vp_h() - 142.0) / 648.0
	return clampf(minf(fit_w, fit_h), get_min_zoom(), 0.90)

func get_default_zoom() -> float:
	return 0.88 if chapter_tier == 0 else 0.86

func get_max_zoom() -> float:
	return 2.25

func reset_touch_gestures() -> void:
	_touches.clear()
	_gesture_had_multitouch = false
	_panning_active = false
	_radar_scrub_touch = -99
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

func world_to_screen(wpos: Vector2) -> Vector2:
	var vp_c: Vector2 = Vector2(_vp_w() * 0.5, _vp_h() * 0.5)
	return (wpos - cam_center) * cam_zoom + vp_c

func screen_to_world(spos: Vector2) -> Vector2:
	var vp_c: Vector2 = Vector2(_vp_w() * 0.5, _vp_h() * 0.5)
	return (spos - vp_c) / cam_zoom + cam_center

func _world_xform_origin() -> Vector2:
	return Vector2(_vp_w() * 0.5, _vp_h() * 0.5) - cam_center * cam_zoom

func _apply_world_draw_xform() -> void:
	draw_set_transform(_world_xform_origin(), 0.0, Vector2(cam_zoom, cam_zoom))

func set_zoom_at_screen(new_zoom: float, focal_screen: Vector2) -> void:
	var anchor_w: Vector2 = screen_to_world(focal_screen)
	cam_zoom = clampf(new_zoom, get_min_zoom(), get_max_zoom())
	var vp_c: Vector2 = Vector2(_vp_w() * 0.5, _vp_h() * 0.5)
	cam_center = anchor_w - (focal_screen - vp_c) / cam_zoom
	_clamp_camera()
	hud_dirty.emit()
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
	if chapter_tier >= 1 and absf(fit_z - std_z) > 0.08:
		if absf(cam_zoom - std_z) <= 0.07:
			target_z = fit_z
			toast_key = "zoom_fit_toast"
			cam_center = Vector2(world_w * 0.5, world_h * 0.5)
		elif absf(cam_zoom - fit_z) <= 0.07:
			target_z = close_z
			toast_key = "zoom_close_toast"
		else:
			target_z = std_z
			toast_key = "zoom_std_toast"
	else:
		if cam_zoom < 1.12:
			target_z = close_z
			toast_key = "zoom_close_toast"
		elif cam_zoom > 1.12:
			target_z = get_min_zoom()
			toast_key = "zoom_fit_toast"
		else:
			target_z = std_z
			toast_key = "zoom_std_toast"
		if absf(cam_zoom - get_min_zoom()) <= 0.05:
			target_z = std_z
			toast_key = "zoom_std_toast"
	set_zoom_at_screen(target_z, center_scr)
	toast_requested.emit(I18n.tf(toast_key, [int(round(cam_zoom * 100.0))]), Color(0.58, 0.94, 1.0))

func _is_radar_visible() -> bool:
	var vis_w: float = _vp_w() / maxf(0.1, cam_zoom)
	var vis_h: float = _vp_h() / maxf(0.1, cam_zoom)
	return vis_w < world_w - 32.0 or vis_h < world_h - 32.0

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
	chapter_tier = clampi(tier, 0, 2)
	var cmeta: Dictionary = GameData.CHAPTERS[chapter_tier]
	world_w = float(cmeta["world_w"])
	world_h = float(cmeta["world_h"])
	reset_touch_gestures()
	cam_zoom = get_default_zoom()
	cam_center = Vector2(minf(640.0, world_w * 0.5), world_h * 0.5)
	_clamp_camera()
	ascension_lv = 0 if is_vault else GameData.selected_ascension
	vault_mode = is_vault
	vault_timer = 90.0
	vault_gold_earned = 0
	endless_mode = direct_endless and not is_vault
	wave = 30 if endless_mode else 0
	in_wave = false
	auto_wave = false
	wave_overtime = 28.0
	game_speed = 1.0
	bullet_time_active = false
	battle_paused_by_modal = false
	pending_relic_queue.clear()
	_relic_modal_open = false
	selected_pad = -1
	pending_sell_pad = -1
	holy_grace_ready = true
	soul_overdrive_timer = 0.0
	bounty_cd = 0.0
	bounty_used_this_wave = false
	combo_count = 0
	combo_timer = 0.0
	skill_cds = {"blizzard": 0.0, "thunder": 0.0}
	relics_owned.clear()
	enemies.clear()
	spawn_queue.clear()
	projectiles.clear()
	floating_texts.clear()
	particles.clear()
	loot_drops.clear()
	telegraphs.clear()
	for k in damage_stats.keys():
		damage_stats[k] = 0.0
	_gem_bonuses = GemSystem.compute_bonuses()
	_build_chapter_layout(chapter_tier)
	var econ_lv: int = GameData.get_talent_level("econ_mastery")
	gold = int(cmeta["start_gold"]) + econ_lv * 25 + ascension_lv * 32
	run_souls = 4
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
		"ult_max_cd": 14.0,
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
		gold = 4200
		run_souls = 15
		hammers = 3
		hero["lv"] = 10
		launch_next_wave()
	elif endless_mode:
		gold = 9000 + chapter_tier * 3600 + econ_lv * 60
		run_souls = 36 + chapter_tier * 8
		hammers = 3
		hero["lv"] = 10
		for rid in ["sharp_blades", "haste_drums", "giant_slayer", "goblin_ledger", "mythic_crown"]:
			relics_owned[rid] = 1
		_update_abyss_anomaly(31)
	_recompute_bonds()
	AudioManager.play_bgm("battle")
	hud_dirty.emit()
	queue_redraw()

func _add_custom_loop(pts: PackedVector2Array) -> void:
	loops.append(pts)
	var total: float = 0.0
	for i in range(pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
	loop_lengths.append(total)

func _build_chapter_layout(tier: int) -> void:
	loops.clear()
	loop_rects.clear()
	bridge_rects.clear()
	loop_lengths.clear()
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
			var sx: float = lerpf(3260.0, 4120.0, float(si) / 3.0)
			pads.append(_make_pad(Vector2(sx, 251.0), si == 1, false))
			pads.append(_make_pad(Vector2(sx, 457.0), si == 2, false))

		pads.append(_make_pad(Vector2(1465.0, 266.0), true, false))
		pads.append(_make_pad(Vector2(2945.0, 266.0), true, false))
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

func _make_pad(pos: Vector2, vip: bool, econ_zone: bool) -> Dictionary:
	return {
		"pos": pos,
		"vip": vip,
		"econ_zone": econ_zone,
		"tower_id": "",
		"mythic_id": "",
		"p1": "",
		"p2": "",
		"level": 0,
		"branch": "",
		"star_lv": 0,
		"spent": 0,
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
	base_cap += GameData.get_talent_level("cap_mastery") * 2
	if ascension_lv >= 3:
		base_cap -= 4
	if GameData.active_mutators.has("greed_rush"):
		base_cap -= 6
	return maxi(22, base_cap)

func _update_abyss_anomaly(w: int) -> void:
	if w <= 30:
		active_anomaly = ""
		return
	var cycle: int = ((w - 31) / 5) % 3
	if cycle == 0:
		active_anomaly = "blood"
	elif cycle == 1:
		active_anomaly = "rift"
	else:
		active_anomaly = "soul"

func can_call_next_wave() -> bool:
	if vault_mode:
		return false
	if not in_wave:
		return true
	if spawn_queue.is_empty() and (endless_mode or wave < 30):
		return true
	return false

func can_summon_bounty() -> bool:
	return in_wave and not vault_mode and not bounty_used_this_wave and bounty_cd <= 0.0

func launch_next_wave(forced_overtime: bool = false) -> void:
	if in_wave and spawn_queue.size() > 0:
		return
	if in_wave and not enemies.is_empty() and not vault_mode:
		if not endless_mode and wave >= 30:
			return
		if forced_overtime:
			gold += 22 + mini(65, wave * 2)
		else:
			gold += 25
			_spawn_float_text(hero["pos"], "+25G!", Color(1.0, 0.9, 0.32))
	wave += 1
	in_wave = true
	bounty_used_this_wave = false
	if wave > 30:
		endless_mode = true
		_update_abyss_anomaly(wave)
		if wave == 50 and not holy_grace_ready:
			holy_grace_ready = true
			toast_requested.emit(I18n.t("holy_recharged"), Color(1.0, 0.88, 0.32))
	AudioManager.play_sfx("horn", -3.0)
	wave_overtime = (115.0 if (wave == 30 and not endless_mode) else ((46.0 if (wave % 5 == 0) else 30.0) + float(chapter_tier) * 8.0))
	_populate_wave_spawns(wave)
	if not vault_mode:
		GameData.save_battle_checkpoint(serialize_battle())
	hud_dirty.emit()

func _populate_wave_spawns(w: int) -> void:
	if vault_mode:
		for i in range(24):
			var vid: String = "goblin_bounty" if (i % 4 == 3) else ("troll" if i % 2 == 1 else "ghoul")
			spawn_queue.append({"id": vid, "boss": false, "loop": i % loops.size(), "vault_mob": true})
		spawn_timer = 0.08
		return
	var pool: Array[String] = ["ghoul", "grunt"]
	if w >= 3:
		pool.append("troll")
	if w >= 6:
		pool.append("gargoyle")
	if w >= 9:
		pool.append("knight")
	if w >= 12:
		pool.append("shade")
	if w >= 16:
		pool.append("abomination")
	var mob_count: int = 15 + mini(32, int(round(float(w) * 1.15)))
	if w > 30:
		mob_count = 32 + mini(22, (w - 30) / 2)
	var creep_loops: int = maxi(1, (2 if chapter_tier == 2 else loops.size()))
	for i in range(mob_count):
		var eid: String = pool[(w + i) % pool.size()]
		var lp: int = i % creep_loops
		spawn_queue.append({"id": eid, "boss": false, "loop": lp, "elite": (w >= 7 and i % 6 == 5)})
	if w % 5 == 0:
		var bid: String = "infernal"
		if w == 10 or (w > 30 and w % 20 == 10):
			bid = "abom_boss"
		elif w == 20 or (w > 30 and w % 20 == 0):
			bid = "frost_wyrm"
		elif w == 30 or (w > 30 and w % 15 == 0):
			bid = "lich_lord"
		var boss_loop: int = 2 if (chapter_tier == 2 and loops.size() >= 3) else 0
		var is_dual: bool = (w >= 40) or (ascension_lv >= 7 and w >= 20)
		spawn_queue.append({"id": bid, "boss": true, "loop": boss_loop, "dual_affix": is_dual})
		AudioManager.play_bgm("boss")
		AudioManager.play_sfx("boss_warn", -2.5)
	spawn_timer = 0.22

func summon_bounty_boss() -> bool:
	if not can_summon_bounty():
		return false
	bounty_used_this_wave = true
	bounty_cd = 22.0
	_spawn_enemy({"id": "goblin_bounty", "boss": true, "loop": 0, "bounty": true})
	AudioManager.play_sfx("bounty", -2.5)
	hud_dirty.emit()
	return true

func _spawn_enemy(spec: Dictionary) -> void:
	var eid: String = str(spec.get("id", "ghoul"))
	var meta: Dictionary = GameData.ENEMIES.get(eid, GameData.ENEMIES["ghoul"])
	GameData.mark_enemy_seen(eid)
	var cmeta: Dictionary = GameData.CHAPTERS[chapter_tier]
	var w_eff: int = maxi(1, wave)
	var asc_prog: float = 1.0 if w_eff >= 22 else lerpf(0.32, 1.0, float(w_eff - 1) / 21.0)
	var base_ch_hp: float = float(cmeta["hp_mul"])
	if w_eff > 30:
		base_ch_hp = lerpf(base_ch_hp, 5.15, clampf(float(w_eff - 30) / 10.0, 0.0, 0.94))
	var hp_mul: float = base_ch_hp * (1.0 + float(ascension_lv) * 0.125 * asc_prog)
	var wave_scale: float = pow(1.136, float(mini(30, w_eff) - 1))
	if w_eff > 30:
		wave_scale *= pow(1.202, float(mini(52, w_eff) - 30))
	if w_eff > 52:
		wave_scale *= pow(1.182, float(w_eff - 52))
	var is_vault_mob: bool = bool(spec.get("vault_mob", false))
	if vault_mode:
		wave_scale = 1.45 * pow(1.18, float(w_eff - 1))
		if eid == "goblin_bounty":
			wave_scale *= 0.32
	var max_hp: float = float(meta["hp"]) * hp_mul * wave_scale
	var is_elite: bool = bool(spec.get("elite", false))
	var is_boss: bool = (bool(spec.get("boss", false)) or bool(meta.get("boss", false))) and not is_vault_mob
	var dual_affix: bool = bool(spec.get("dual_affix", false))
	if is_elite:
		max_hp *= 1.85
	if dual_affix:
		max_hp *= 1.32
	var ring_pace: float = 1.28 if chapter_tier == 2 else (1.15 if chapter_tier == 1 else 1.0)
	var spd: float = float(meta["spd"]) * (1.3 if vault_mode else ring_pace)
	if GameData.active_mutators.has("frenzy_loop"):
		spd *= 1.2
	if active_anomaly == "blood":
		spd *= 1.18
	var tier_armor: float = float(chapter_tier) * 1.6
	var armor: float = float(meta["armor"]) + tier_armor + float(ascension_lv) * 0.48 * asc_prog
	if GameData.active_mutators.has("ironclad"):
		armor += 5.0
	if dual_affix:
		armor += 5.0
		spd *= 1.1
	var base_gold: int = int(meta["gold"])
	if vault_mode:
		base_gold = 125 if eid == "goblin_bounty" else 26
	elif w_eff > 30:
		base_gold = int(round(float(base_gold) * (1.0 + float(w_eff - 30) * 0.14)))
	var lp_idx: int = clampi(int(spec.get("loop", 0)), 0, loops.size() - 1)
	var start_pt: Vector2 = loops[lp_idx][0]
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
		"armor": armor,
		"armor_shred": 0.0,
		"gold": base_gold,
		"regen": (0.0 if vault_mode else float(meta.get("regen", 0.0)) * hp_mul * (1.4 if dual_affix else 1.0)),
		"flying": bool(meta.get("flying", false)),
		"evasion": float(meta.get("evasion", 0.0)),
		"boss": is_boss,
		"bounty_boss": (bool(meta.get("bounty_boss", false)) or bool(spec.get("bounty", false))) and not is_vault_mob,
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
		"shield_taps": 3 if (is_boss and dual_affix) else 0,
		"last_hit_pad": -1,
		"anim_t": randf() * 6.0,
		"facing": 1.0
	}
	_next_enemy_uid += 1
	enemies.append(en)

func _process(delta: float) -> void:
	_pulse_t += delta
	if battle_paused_by_modal:
		queue_redraw()
		return
	var eff_speed: float = 0.25 if bullet_time_active else game_speed
	var dt: float = delta * eff_speed
	if dt <= 0.0:
		return
	_update_timers(dt)
	_update_spawner(dt)
	_update_enemies(dt)
	_update_hero(dt)
	_update_towers(dt)
	_update_projectiles(dt)
	_update_loot_and_fx(dt)
	_check_wave_or_overflow(dt)
	queue_redraw()

func _update_timers(dt: float) -> void:
	if soul_overdrive_timer > 0.0:
		soul_overdrive_timer = maxf(0.0, soul_overdrive_timer - dt)
	if bounty_cd > 0.0:
		bounty_cd = maxf(0.0, bounty_cd - dt)
	if combo_timer > 0.0:
		combo_timer = maxf(0.0, combo_timer - dt)
		if combo_timer <= 0.0:
			combo_count = 0
	var cd_mul: float = 1.0
	if str(hero.get("id", "")) == "archmage":
		cd_mul += 0.18
	if relics_owned.has("arcane_tome"):
		cd_mul += 0.22
	if active_anomaly == "rift":
		cd_mul += 0.25
	for k in skill_cds.keys():
		if float(skill_cds[k]) > 0.0:
			skill_cds[k] = maxf(0.0, float(skill_cds[k]) - dt * cd_mul)
	for p in pads:
		if int(p["ice_seal_hp"]) > 0:
			var rem_ice: float = float(p.get("ice_seal_timer", 7.5)) - dt
			p["ice_seal_timer"] = maxf(0.0, rem_ice)
			if rem_ice <= 0.0:
				p["ice_seal_hp"] = 0
	if vault_mode:
		vault_timer = maxf(0.0, vault_timer - dt)
		if vault_timer <= 0.0:
			settle_vault_now()

func _update_spawner(dt: float) -> void:
	if spawn_queue.is_empty():
		if vault_mode and enemies.size() < 34:
			launch_next_wave()
		return
	spawn_timer -= dt
	if spawn_timer <= 0.0:
		var spec: Dictionary = spawn_queue.pop_front()
		_spawn_enemy(spec)
		spawn_timer = 0.15 if vault_mode else 0.36

func _sample_loop_pos(loop_idx: int, dist: float) -> Vector2:
	var pts: PackedVector2Array = loops[loop_idx]
	var total: float = maxf(1.0, loop_lengths[loop_idx])
	var rem: float = fposmod(dist, total)
	for i in range(pts.size() - 1):
		var seg: float = pts[i].distance_to(pts[i + 1])
		if rem <= seg or i == pts.size() - 2:
			var t: float = rem / maxf(0.001, seg)
			return pts[i].lerp(pts[i + 1], clampf(t, 0.0, 1.0))
		rem -= seg
	return pts[0]

func _update_enemies(dt: float) -> void:
	var i: int = enemies.size() - 1
	while i >= 0:
		var en: Dictionary = enemies[i]
		en["anim_t"] = float(en["anim_t"]) + dt * 7.5
		if float(en["freeze_timer"]) > 0.0:
			en["freeze_timer"] = maxf(0.0, float(en["freeze_timer"]) - dt)
		if float(en["stun_timer"]) > 0.0:
			en["stun_timer"] = maxf(0.0, float(en["stun_timer"]) - dt)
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
		if float(en["poison_timer"]) > 0.0:
			en["poison_timer"] = maxf(0.0, float(en["poison_timer"]) - dt)
			var pdmg: float = float(en["poison_dps"]) * dt
			if active_bonds.has("toxic_rot"):
				pdmg *= 1.22
			_active_pad_idx_for_credit = int(en.get("last_hit_pad", -1))
			_apply_damage(en, pdmg, "poison", true)
			_active_pad_idx_for_credit = -1
		if float(en["regen"]) > 0.0 and float(en["hp"]) > 0.0:
			var heal_mul: float = 0.12 if float(en["anti_heal_timer"]) > 0.0 else 1.0
			en["hp"] = minf(float(en["max_hp"]), float(en["hp"]) + float(en["regen"]) * heal_mul * dt)
		if float(en["freeze_timer"]) <= 0.0 and float(en["stun_timer"]) <= 0.0:
			var cur_spd: float = float(en["spd"])
			var sl: float = clampf(float(en["slow_pct"]), 0.0, 0.72)
			if active_bonds.has("toxic_rot") and float(en["poison_timer"]) > 0.0:
				sl = clampf(sl + 0.12, 0.0, 0.76)
			cur_spd *= (1.0 - sl)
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
		if bool(en["boss"]) and float(en["hp"]) > 0.0:
			en["cast_cd"] = float(en["cast_cd"]) - dt
			if float(en["cast_cd"]) <= 0.0:
				en["cast_cd"] = 8.0
				_boss_cast_mechanic(en)
		if float(en["hp"]) <= 0.0:
			_on_enemy_killed(en)
			enemies.remove_at(i)
		i -= 1

func _boss_cast_mechanic(en: Dictionary) -> void:
	var eid: String = str(en["id"])
	var bpos: Vector2 = en["pos"]
	telegraphs.append({"pos": bpos, "radius": 170.0, "t": 1.2, "max_t": 1.2, "ice": (eid == "lich_lord")})
	if eid == "lich_lord" or bool(en.get("dual_affix", false)):
		var candidates: Array[int] = []
		for pi in range(pads.size()):
			var p: Dictionary = pads[pi]
			if str(p["tower_id"]) != "" and int(p["ice_seal_hp"]) <= 0 and (p["pos"] as Vector2).distance_to(bpos) <= 620.0:
				candidates.append(pi)
		candidates.shuffle()
		for k in range(mini(2, candidates.size())):
			pads[candidates[k]]["ice_seal_hp"] = 1
			pads[candidates[k]]["ice_seal_timer"] = 7.5
		if not candidates.is_empty():
			AudioManager.play_sfx("frost", -2.5)

func _get_hero_wave_resonance() -> float:
	var w_over: int = maxi(0, wave - 13)
	return 0.56 * pow(1.098, float(w_over))

func _pick_hero_auto_target(origin: Vector2, atk_rng: float) -> Dictionary:
	var locked_uid: int = int(hero.get("lock_uid", -1))
	if locked_uid > 0:
		var cur_en: Dictionary = _find_enemy_by_uid(locked_uid)
		if not cur_en.is_empty():
			var d_cur: float = origin.distance_to(cur_en["pos"])
			if bool(cur_en["boss"]) and d_cur <= 1100.0:
				return cur_en
			if d_cur <= atk_rng * 1.12:
				return cur_en
	var best: Dictionary = {}
	var best_sc: float = -1e+18
	for en in enemies:
		var epos: Vector2 = en["pos"]
		var d: float = origin.distance_to(epos)
		var sc: float = -d * 0.58 + minf(340.0, float(en["dist"]) * 0.09)
		if bool(en["boss"]):
			sc += 820.0
		elif bool(en["elite"]) or int(en.get("shield_taps", 0)) > 0:
			sc += 260.0
		if d <= atk_rng:
			sc += 225.0
		if sc > best_sc:
			best_sc = sc
			best = en
	return best

func _find_best_cluster_pos(origin: Vector2, max_cast_range: float, aoe_rad: float, for_thunder: bool = false) -> Dictionary:
	var best_pos: Vector2 = Vector2.ZERO
	var best_score: float = 0.0
	var has_pos: bool = false
	for cand in enemies:
		var cpos: Vector2 = cand["pos"]
		if max_cast_range > 0.0 and origin.distance_to(cpos) > max_cast_range:
			continue
		var sc: float = 0.0
		for en in enemies:
			if (en["pos"] as Vector2).distance_to(cpos) <= aoe_rad:
				if bool(en["boss"]):
					sc += 3.6
				elif bool(en["elite"]):
					sc += 1.8
				else:
					sc += 1.0
				if not for_thunder and float(en["freeze_timer"]) <= 0.0 and float(en["slow_pct"]) < 0.25:
					sc += 0.35
		if for_thunder:
			for p in pads:
				if int(p["ice_seal_hp"]) > 0 and (p["pos"] as Vector2).distance_to(cpos) <= aoe_rad + 38.0:
					sc += 4.5
		if sc > best_score:
			best_score = sc
			best_pos = cpos
			has_pos = true
	if for_thunder and best_score < 3.0:
		for p in pads:
			if int(p["ice_seal_hp"]) > 0:
				var ppos: Vector2 = p["pos"]
				var ice_sc: float = 0.0
				for p2 in pads:
					if int(p2["ice_seal_hp"]) > 0 and (p2["pos"] as Vector2).distance_to(ppos) <= aoe_rad + 38.0:
						ice_sc += 3.2
				for en2 in enemies:
					if (en2["pos"] as Vector2).distance_to(ppos) <= aoe_rad:
						ice_sc += 1.2
				if ice_sc > best_score:
					best_score = ice_sc
					best_pos = ppos
					has_pos = true
	return {"ok": has_pos, "pos": best_pos, "score": best_score}

func _try_auto_cast_skills() -> void:
	if not auto_combat or bullet_time_active or battle_paused_by_modal or enemies.is_empty():
		return
	var hid: String = str(hero["id"])
	if float(hero["ult_cd"]) <= 0.0:
		if hid == "blademaster":
			var near_sc: float = 0.0
			var hpos: Vector2 = hero["pos"]
			for en in enemies:
				if (en["pos"] as Vector2).distance_to(hpos) <= 275.0:
					near_sc += 3.6 if bool(en["boss"]) else (1.8 if bool(en["elite"]) else 1.0)
			var req_sc: float = 2.0 if (wave <= 3 or enemies.size() <= 2) else 3.0
			if near_sc >= req_sc:
				cast_hero_ultimate()
		else:
			var cast_rng: float = 460.0
			var best_u: Dictionary = _find_best_cluster_pos(hero["pos"], cast_rng, 280.0, false)
			var req_u: float = 2.0 if (wave <= 3 or enemies.size() <= 2) else 3.0
			if bool(best_u["ok"]) and float(best_u["score"]) >= req_u:
				cast_hero_ultimate_at(best_u["pos"])
	if _auto_skill_gcd > 0.0:
		return
	var urgent: bool = enemies.size() >= int(float(get_monster_cap()) * 0.55)
	var min_skill_sc: float = 2.0 if (urgent or wave <= 2) else 3.0
	if float(skill_cds.get("thunder", 0.0)) <= 0.0:
		var th_best: Dictionary = _find_best_cluster_pos(Vector2.ZERO, -1.0, 165.0, true)
		if bool(th_best["ok"]) and float(th_best["score"]) >= min_skill_sc:
			if cast_skill_at("thunder", th_best["pos"]):
				_auto_skill_gcd = 1.05
				return
	if float(skill_cds.get("blizzard", 0.0)) <= 0.0:
		var bl_best: Dictionary = _find_best_cluster_pos(Vector2.ZERO, -1.0, 185.0, false)
		if bool(bl_best["ok"]) and float(bl_best["score"]) >= min_skill_sc:
			if cast_skill_at("blizzard", bl_best["pos"]):
				_auto_skill_gcd = 1.05
				return

func _update_serpent_wards(dt: float) -> void:
	var wi: int = serpent_wards.size() - 1
	while wi >= 0:
		var w: Dictionary = serpent_wards[wi]
		w["ttl"] = float(w["ttl"]) - dt
		if float(w["ttl"]) <= 0.0:
			serpent_wards.remove_at(wi)
			wi -= 1
			continue
		w["cd"] = float(w["cd"]) - dt
		if float(w["cd"]) <= 0.0 and not enemies.is_empty():
			var wpos: Vector2 = w["pos"]
			var wtgt: Dictionary = _find_target(wpos, 265.0, true, "boss")
			if not wtgt.is_empty():
				w["cd"] = 0.48
				wtgt["hex_timer"] = maxf(float(wtgt["hex_timer"]), 3.5)
				_spawn_beam(wpos + Vector2(0.0, -18.0), wtgt["pos"], Color(0.56, 1.0, 0.42, 0.9))
				_apply_damage(wtgt, float(w["dmg"]), "hero", false, float(w["pen"]))
		wi -= 1

func _update_hero(dt: float) -> void:
	var hid: String = str(hero["id"])
	var hmeta: Dictionary = GameData.HEROES.get(hid, GameData.HEROES["blademaster"])
	hero["anim_t"] = float(hero["anim_t"]) + dt * 8.5
	if float(hero["ult_cd"]) > 0.0:
		hero["ult_cd"] = maxf(0.0, float(hero["ult_cd"]) - dt)
	if float(hero.get("atk_anim_timer", 0.0)) > 0.0:
		hero["atk_anim_timer"] = maxf(0.0, float(hero["atk_anim_timer"]) - dt)
	if float(hero.get("dash_cd", 0.0)) > 0.0:
		hero["dash_cd"] = maxf(0.0, float(hero["dash_cd"]) - dt)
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
				hero["ult_tick_cd"] = 0.34
				var lv_u: int = int(hero["lv"])
				var star_u: int = int(GameData.hero_stars.get(hid, 1))
				var spin_dmg: float = (34.0 + float(lv_u) * 8.5) * (1.0 + float(star_u - 1) * 0.2) * _get_hero_wave_resonance()
				_spawn_ring_fx(hero["pos"], 175.0, Color(1.0, 0.38, 0.18, 0.72), 0.22)
				for en_s in enemies:
					if (en_s["pos"] as Vector2).distance_to(hero["pos"]) <= 185.0:
						_apply_damage(en_s, spin_dmg, "hero", false, float(lv_u) * 0.9)

	var rng: float = float(hmeta["range"])
	if relics_owned.has("eagle_lens") and hid != "blademaster":
		rng *= 1.12

	if auto_combat and float(hero.get("manual_hold_timer", 0.0)) <= 0.0:
		hero["ai_timer"] = float(hero.get("ai_timer", 0.0)) - dt
		var lock_en: Dictionary = _find_enemy_by_uid(int(hero.get("lock_uid", -1)))
		if float(hero["ai_timer"]) <= 0.0 or lock_en.is_empty():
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
			if d_en > chase_r:
				var lead_p: Vector2 = _sample_loop_pos(int(lock_en["loop"]), float(lock_en["dist"]) + (22.0 if is_melee else 10.0))
				var dir_from_e: Vector2 = (hpos_cur - lead_p).normalized()
				if dir_from_e.length_squared() < 0.01:
					dir_from_e = Vector2.LEFT
				var desired: Vector2 = lead_p + dir_from_e * (stop_r * (0.45 if is_melee else 0.82))
				desired = Vector2(clampf(desired.x, 46.0, world_w - 46.0), clampf(desired.y, 76.0, world_h - 76.0))
				hero["target_pos"] = desired
				if hpos_cur.distance_to(desired) > 420.0 and float(hero.get("dash_cd", 0.0)) <= 0.0:
					hero["dashing"] = true
					hero["dash_cd"] = 3.6
			elif not is_melee and not bool(hero["dashing"]):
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
		var spd: float = float(hmeta["speed"]) * (3.4 if bool(hero["dashing"]) else 1.0)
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

	var aura_h: Dictionary = _get_aura_buffs_at(hero["pos"])
	var h_spd_mul: float = 1.0 + float(aura_h["spd"]) + float(int(relics_owned.get("abyss_chrono", 0))) * 0.18
	if relics_owned.has("haste_drums"):
		h_spd_mul += 0.15
	if soul_overdrive_timer > 0.0:
		h_spd_mul += 0.35
	if active_anomaly == "rift":
		h_spd_mul += 0.25
	hero["atk_cd"] = float(hero["atk_cd"]) - dt
	if float(hero["atk_cd"]) <= 0.0 and not enemies.is_empty():
		var target: Dictionary = {}
		var locked_cand: Dictionary = _find_enemy_by_uid(int(hero.get("lock_uid", -1)))
		if not locked_cand.is_empty() and (hero["pos"] as Vector2).distance_to(locked_cand["pos"]) <= rng:
			target = locked_cand
		else:
			target = _find_target(hero["pos"], rng, true, "boss")
		if not target.is_empty():
			hero["lock_uid"] = int(target["uid"])
			var h_now: Vector2 = hero["pos"]
			var t_now: Vector2 = target["pos"]
			var dx_t: float = t_now.x - h_now.x
			if absf(dx_t) > 3.0:
				hero["facing"] = -1.0 if dx_t < 0.0 else 1.0
			var h_star: int = int(GameData.hero_stars.get(hid, 1))
			var lv: int = int(hero["lv"])
			var dmg: float = float(hmeta["dmg"]) * (1.0 + float(lv - 1) * 0.15) * (1.0 + float(h_star - 1) * 0.18) * (1.0 + float(aura_h["dmg"])) * _get_hero_wave_resonance()
			var hero_pen: float = float(lv) * 0.75
			hero["atk_cd"] = float(hmeta["rate"]) / maxf(0.4, h_spd_mul)
			hero["atk_anim_timer"] = 0.24
			var swing_dir: Vector2 = (t_now - h_now).normalized()
			hero["atk_lunge_dir"] = swing_dir if swing_dir.length_squared() > 0.01 else Vector2(float(hero["facing"]), 0.0)
			if int(target.get("shield_taps", 0)) > 0:
				target["shield_taps"] = int(target["shield_taps"]) - 1
				_spawn_float_text(t_now, "🛡!" if int(target["shield_taps"]) <= 0 else "🛡-1", Color(0.45, 0.95, 1.0))
			if hid == "blademaster":
				var is_crit: bool = randf() < (0.35 + float(aura_h["crit"]))
				if is_crit:
					dmg *= 2.15
				var perp: Vector2 = Vector2(-swing_dir.y, swing_dir.x)
				var slash_pts: PackedVector2Array = PackedVector2Array([
					t_now - swing_dir * 14.0 + perp * 28.0,
					t_now + swing_dir * 12.0,
					t_now - swing_dir * 14.0 - perp * 28.0
				])
				particles.append({"kind": "bolt", "pts": slash_pts, "col": Color(1.0, 0.88, 0.32, 0.95) if is_crit else Color(1.0, 0.46, 0.2, 0.9), "t": 0.18, "max_t": 0.18})
				_spawn_beam(h_now + Vector2(0.0, -8.0), t_now, Color(1.0, 0.72, 0.26, 0.88))
				_spawn_ring_fx(t_now, 54.0 if is_crit else 38.0, Color(1.0, 0.36, 0.18, 0.82), 0.18)
				_apply_damage(target, dmg, "hero", false, hero_pen)
				for en_c in enemies:
					if int(en_c["uid"]) != int(target["uid"]) and (en_c["pos"] as Vector2).distance_to(t_now) <= 64.0:
						_apply_damage(en_c, dmg * 0.35, "hero", false, hero_pen)
				if is_crit:
					_spawn_float_text(t_now + Vector2(0.0, -18.0), I18n.tf("crit_float_fmt", [int(round(dmg))]), Color(1.0, 0.82, 0.24))
				AudioManager.play_sfx("arrow", -7.0, 0.82 if is_crit else 0.95)
			elif hid == "archmage":
				var muzzle: Vector2 = h_now + Vector2(float(hero["facing"]) * 14.0, -14.0)
				projectiles.append({
					"pos": muzzle,
					"prev": muzzle,
					"tpos": t_now,
					"target_uid": int(target["uid"]),
					"spd": 760.0,
					"dmg": dmg,
					"pen": hero_pen,
					"src": "hero_am",
					"pad_idx": -1,
					"col": Color(0.38, 0.88, 1.0)
				})
				_spawn_ring_fx(muzzle, 18.0, Color(0.45, 0.9, 1.0, 0.7), 0.14)
				AudioManager.play_sfx("frost", -8.0, 1.28)
			else:
				var hand_p: Vector2 = h_now + Vector2(float(hero["facing"]) * 14.0, -12.0)
				_spawn_beam(hand_p, t_now, Color(0.78, 0.42, 1.0, 0.92))
				target["hex_timer"] = 4.0
				_chain_strike(target, 3, dmg, "hero", hero_pen)
				AudioManager.play_sfx("lightning", -8.0, 1.22)

	_try_auto_cast_skills()

func _hero_dash_landing(pos: Vector2) -> void:
	_spawn_ring_fx(pos, 135.0, Color(1.0, 0.85, 0.32, 0.82), 0.36)
	var lv: int = int(hero["lv"])
	var shock_dmg: float = (75.0 + float(lv) * 24.0) * _get_hero_wave_resonance()
	for en in enemies:
		if (en["pos"] as Vector2).distance_to(pos) <= 135.0:
			en["stun_timer"] = maxf(float(en["stun_timer"]), 1.0)
			_apply_damage(en, shock_dmg, "hero", false, float(lv) * 0.7)
	AudioManager.play_sfx("thunder", -4.5, 1.15)

func command_hero_move(world_pos: Vector2) -> void:
	var clamped: Vector2 = Vector2(clampf(world_pos.x, 50.0, world_w - 50.0), clampf(world_pos.y, 82.0, world_h - 82.0))
	var dist: float = (hero["pos"] as Vector2).distance_to(clamped)
	hero["target_pos"] = clamped
	hero["dashing"] = dist > 380.0
	hero["manual_hold_timer"] = 2.4
	AudioManager.play_sfx("hero_move", -5.0)
	_spawn_ring_fx(clamped, 28.0, Color(0.45, 0.96, 1.0, 0.85), 0.32)

func cast_hero_ultimate() -> bool:
	var hid: String = str(hero["id"])
	if hid != "blademaster" and not enemies.is_empty():
		var best_c: Dictionary = _find_best_cluster_pos(hero["pos"], 480.0, 280.0, false)
		if bool(best_c["ok"]):
			return cast_hero_ultimate_at(best_c["pos"])
	return cast_hero_ultimate_at(hero["pos"])

func cast_hero_ultimate_at(cast_pos: Vector2) -> bool:
	if float(hero["ult_cd"]) > 0.0:
		return false
	hero["ult_cd"] = float(hero["ult_max_cd"])
	hero["ult_fx_timer"] = 1.65
	hero["ult_tick_cd"] = 0.34
	var hid: String = str(hero["id"])
	var center: Vector2 = hero["pos"] if hid == "blademaster" else cast_pos
	var lv: int = int(hero["lv"])
	var h_star: int = int(GameData.hero_stars.get(hid, 1))
	var base_ult: float = (220.0 + float(lv) * 52.0) * (1.0 + float(h_star - 1) * 0.2) * 1.25 * _get_hero_wave_resonance()
	if hid == "blademaster":
		base_ult *= 0.78
	var rad: float = 290.0
	var ring_col: Color = Color(1.0, 0.45, 0.18, 0.88) if hid == "blademaster" else (Color(0.38, 0.86, 1.0, 0.9) if hid == "archmage" else Color(0.62, 0.98, 0.38, 0.88))
	_spawn_ring_fx(center, rad, ring_col, 0.58)
	_spawn_ring_fx(center, rad * 0.58, ring_col.lightened(0.25), 0.42)
	for en in enemies:
		var epos: Vector2 = en["pos"]
		if epos.distance_to(center) <= rad:
			var pct_cap: float = base_ult * 2.4
			var pct_bonus: float = minf(pct_cap, float(en["max_hp"]) * (0.012 if bool(en["boss"]) else 0.032))
			_apply_damage(en, base_ult + pct_bonus, "hero", hid == "archmage", float(lv) * 0.9)
			if hid == "archmage":
				_spawn_beam(epos + Vector2(-28.0, -150.0), epos, Color(0.48, 0.9, 1.0, 0.92))
			elif hid == "shadow_hunter":
				en["hex_timer"] = 6.0
			elif hid == "blademaster":
				en["stun_timer"] = maxf(float(en["stun_timer"]), 1.2)
	if hid == "shadow_hunter":
		var ward_dmg: float = (26.0 + float(lv) * 6.5) * (1.0 + float(h_star - 1) * 0.18) * _get_hero_wave_resonance()
		for wi in range(3):
			var ang: float = float(wi) * (TAU / 3.0) - PI * 0.5
			var w_pt: Vector2 = center + Vector2(cos(ang), sin(ang)) * 64.0
			serpent_wards.append({"pos": w_pt, "ttl": 5.2, "cd": 0.12 * float(wi), "dmg": ward_dmg, "pen": float(lv) * 0.8})
	_spawn_float_text(center + Vector2(0.0, -28.0), I18n.pick(GameData.HEROES[hid], "ult_name") + "!", ring_col.lightened(0.3))
	AudioManager.play_hero_voice(hid, -2.0)
	AudioManager.vibrate(35)
	hud_dirty.emit()
	return true

func _recompute_bonds() -> void:
	active_bonds.clear()
	_mythic_counts.clear()
	var present: Dictionary = {}
	var econ_auras: int = 0
	for p in pads:
		var tid: String = str(p["tower_id"])
		if tid == "":
			continue
		var mid: String = str(p["mythic_id"])
		if mid != "":
			_mythic_counts[mid] = int(_mythic_counts.get(mid, 0)) + 1
			present[str(p["p1"])] = true
			present[str(p["p2"])] = true
			if (str(p["p1"]) == "aura" or str(p["p2"]) == "aura") and bool(p["econ_zone"]):
				econ_auras += 1
		else:
			present[tid] = true
			if tid == "aura" and bool(p["econ_zone"]):
				econ_auras += 1
	_econ_zone_bonus = minf(0.36, float(econ_auras) * 0.12)
	for b in GameData.BONDS:
		var req: Array = b["req"]
		if present.has(str(req[0])) and present.has(str(req[1])):
			active_bonds.append(str(b["id"]))

func _get_aura_buffs_at(pos: Vector2) -> Dictionary:
	var dmg_b: float = 0.0
	var spd_b: float = 0.0
	var crit_b: float = 0.0
	for p in pads:
		var tid: String = str(p["tower_id"])
		if tid == "" or int(p["ice_seal_hp"]) > 0:
			continue
		var mid: String = str(p["mythic_id"])
		if tid == "aura" or mid == "lunar_temple" or mid == "wither_altar":
			var r: float = 280.0 * (1.0 + float(_gem_bonuses.get("aura_range", 0.0)))
			if (p["pos"] as Vector2).distance_to(pos) <= r:
				var mult: float = 1.0 + float(_gem_bonuses.get("aura_buff", 0.0))
				if mid != "":
					dmg_b = maxf(dmg_b, 0.34 * mult)
					spd_b = maxf(spd_b, 0.25 * mult)
					crit_b = maxf(crit_b, 0.14)
				else:
					var lv: int = int(p["level"])
					var br: String = str(p["branch"])
					if br == "war_drum":
						dmg_b = maxf(dmg_b, (0.28 + float(maxi(0, lv - 4)) * 0.05) * mult)
						spd_b = maxf(spd_b, (0.22 + float(maxi(0, lv - 4)) * 0.04) * mult)
					else:
						dmg_b = maxf(dmg_b, (0.1 + float(lv) * 0.035) * mult)
						spd_b = maxf(spd_b, (0.08 + float(lv) * 0.03) * mult)
					if br == "gold_totem":
						crit_b = maxf(crit_b, 0.12)
	return {"dmg": dmg_b, "spd": spd_b, "crit": crit_b}

func _get_gold_totem_bounty_at(pos: Vector2) -> float:
	var best_b: float = 0.0
	for p in pads:
		var tid: String = str(p["tower_id"])
		if tid == "" or int(p["ice_seal_hp"]) > 0:
			continue
		var mid: String = str(p["mythic_id"])
		if (tid == "aura" and str(p["branch"]) == "gold_totem") or mid == "lunar_temple":
			var r: float = 295.0 * (1.0 + float(_gem_bonuses.get("aura_range", 0.0)))
			if (p["pos"] as Vector2).distance_to(pos) <= r:
				best_b = maxf(best_b, 0.24)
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
	var rng: float = float(tmeta["range"]) * (1.0 + float(_gem_bonuses.get("range_pct", 0.0)))
	if bool(p["vip"]):
		rng *= 1.15
	if relics_owned.has("eagle_lens"):
		rng *= 1.14
	if str(p["branch"]) == "sniper":
		rng *= 1.35
	var aura_b: Dictionary = _get_aura_buffs_at(p["pos"])
	var star_lv: int = int(p["star_lv"])
	var abyss_wrath_stacks: int = int(relics_owned.get("abyss_wrath", 0))
	var abyss_chrono_stacks: int = int(relics_owned.get("abyss_chrono", 0))
	var spd_mul: float = 1.0 + float(_gem_bonuses.get("spd_pct", 0.0)) + float(aura_b["spd"]) + float(star_lv) * 0.04
	if bool(p["vip"]):
		spd_mul += 0.15
	if str(p["branch"]) == "thunder_orb":
		spd_mul += 0.32
	if relics_owned.has("haste_drums"):
		spd_mul += 0.15
	if soul_overdrive_timer > 0.0:
		spd_mul += 0.35
	if active_anomaly == "rift":
		spd_mul += 0.25
	if active_bonds.has("storm_hunt") and (tid == "archer" or tid == "lightning" or mid == "storm_shrine"):
		spd_mul += 0.16
	spd_mul += float(abyss_chrono_stacks) * 0.18
	var eff_rate: float = float(tmeta["rate"]) / maxf(0.35, spd_mul)
	var atk_lv_s: int = GameData.get_talent_level("atk_mastery")
	var h_star_s: int = int(GameData.hero_stars.get(str(hero.get("id", GameData.selected_hero)), 1))
	var atk_tal: float = (1.0 + float(atk_lv_s) * 0.075) * (1.0 + float(h_star_s - 1) * 0.08)
	var mythic_tal: float = 1.0 + float(GameData.get_talent_level("mythic_mastery")) * 0.07
	var dmg: float = float(tmeta["dmg"]) * atk_tal * (1.0 + float(_gem_bonuses.get("dmg_pct", 0.0)) + float(aura_b["dmg"]))
	if not is_mythic:
		var lv: int = int(p["level"])
		dmg *= pow(1.42, float(lv - 1))
		dmg *= (1.0 + float(_gem_bonuses.get(tid + "_dmg", 0.0)))
		dmg *= (1.0 + float(star_lv) * 0.3)
		if str(p["branch"]) == "thunder_orb":
			dmg *= 1.35
	else:
		dmg *= mythic_tal * (1.0 + float(_gem_bonuses.get("mythic_dmg", 0.0)))
		if relics_owned.has("mythic_crown"):
			dmg *= 1.3
		dmg *= (1.0 + float(star_lv) * 0.38 + float(maxi(0, star_lv - 4)) * 0.16)
	if relics_owned.has("sharp_blades"):
		dmg *= 1.18
	if soul_overdrive_timer > 0.0:
		dmg *= 1.25 * (1.15 if active_anomaly == "soul" else 1.0)
	if abyss_wrath_stacks > 0:
		dmg *= (1.0 + float(abyss_wrath_stacks) * 0.24)
	var next_dmg: float = dmg * 1.42 if (not is_mythic and int(p["level"]) < 5) else (dmg * 1.28 if can_star_break(pad_idx) else dmg)
	var flat_pen: float = float(_gem_bonuses.get("armor_pen", 0.0)) + float(atk_lv_s) * 0.4 + float(star_lv) * 1.5 + float(abyss_wrath_stacks) * 3.0
	if relics_owned.has("giant_slayer"):
		flat_pen += 4.0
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
		"rate": eff_rate,
		"range": rng,
		"pierce": flat_pen,
		"dealt": float(p.get("dealt_dmg", 0.0)),
		"kills": int(p.get("kills", 0)),
		"prio": str(p.get("prio", "first")),
		"partners": " / ".join(partners)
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

func cycle_tower_prio(pad_idx: int) -> String:
	if pad_idx < 0 or pad_idx >= pads.size():
		return "first"
	var cur: String = str(pads[pad_idx].get("prio", "first"))
	var idx: int = PRIO_ORDER.find(cur)
	var nxt: String = PRIO_ORDER[(idx + 1) % PRIO_ORDER.size()]
	pads[pad_idx]["prio"] = nxt
	AudioManager.play_sfx("click", -5.0)
	hud_dirty.emit()
	return nxt

func _update_towers(dt: float) -> void:
	if enemies.is_empty():
		return
	var atk_lv_s: int = GameData.get_talent_level("atk_mastery")
	var h_star_s: int = int(GameData.hero_stars.get(str(hero.get("id", GameData.selected_hero)), 1))
	var atk_tal: float = (1.0 + float(atk_lv_s) * 0.075) * (1.0 + float(h_star_s - 1) * 0.08)
	var mythic_tal: float = 1.0 + float(GameData.get_talent_level("mythic_mastery")) * 0.07
	var abyss_wrath_stacks: int = int(relics_owned.get("abyss_wrath", 0))
	var abyss_chrono_stacks: int = int(relics_owned.get("abyss_chrono", 0))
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
		var rng: float = float(tmeta["range"]) * (1.0 + float(_gem_bonuses.get("range_pct", 0.0)))
		if bool(p["vip"]):
			rng *= 1.15
		if relics_owned.has("eagle_lens"):
			rng *= 1.14
		if br == "sniper":
			rng *= 1.35
		var prio: String = str(p.get("prio", "first"))
		if br == "thunder_orb" and prio == "first":
			prio = "boss"
		var target: Dictionary = _find_target(p["pos"], rng, tid != "cannon" or is_mythic, prio)
		if target.is_empty():
			p["cd"] = 0.08
			continue
		p["angle"] = ((target["pos"] as Vector2) - (p["pos"] as Vector2)).angle()
		var aura_b: Dictionary = _get_aura_buffs_at(p["pos"])
		var star_lv: int = int(p["star_lv"])
		var spd_mul: float = 1.0 + float(_gem_bonuses.get("spd_pct", 0.0)) + float(aura_b["spd"]) + float(star_lv) * 0.04
		if bool(p["vip"]):
			spd_mul += 0.15
		if br == "thunder_orb":
			spd_mul += 0.32
		if relics_owned.has("haste_drums"):
			spd_mul += 0.15
		if soul_overdrive_timer > 0.0:
			spd_mul += 0.35
		if active_anomaly == "rift":
			spd_mul += 0.25
		if active_bonds.has("storm_hunt") and (tid == "archer" or tid == "lightning" or mid == "storm_shrine"):
			spd_mul += 0.16
		spd_mul += float(abyss_chrono_stacks) * 0.18
		p["cd"] = float(tmeta["rate"]) / maxf(0.35, spd_mul)
		var dmg: float = float(tmeta["dmg"]) * atk_tal * (1.0 + float(_gem_bonuses.get("dmg_pct", 0.0)) + float(aura_b["dmg"]))
		if not is_mythic:
			var lv: int = int(p["level"])
			dmg *= pow(1.42, float(lv - 1))
			dmg *= (1.0 + float(_gem_bonuses.get(tid + "_dmg", 0.0)))
			dmg *= (1.0 + float(star_lv) * 0.3)
		else:
			dmg *= mythic_tal * (1.0 + float(_gem_bonuses.get("mythic_dmg", 0.0)))
			if relics_owned.has("mythic_crown"):
				dmg *= 1.3
			dmg *= (1.0 + float(star_lv) * 0.38 + float(maxi(0, star_lv - 4)) * 0.16)
		if relics_owned.has("sharp_blades"):
			dmg *= 1.18
		if soul_overdrive_timer > 0.0:
			dmg *= 1.25 * (1.15 if active_anomaly == "soul" else 1.0)
		if abyss_wrath_stacks > 0:
			dmg *= (1.0 + float(abyss_wrath_stacks) * 0.24)
		var crit_rate: float = 0.08 + float(_gem_bonuses.get("crit_rate", 0.0)) + float(aura_b["crit"])
		if tid == "archer" or mid == "lunar_temple" or mid == "storm_shrine":
			crit_rate += float(_gem_bonuses.get("archer_crit", 0.0))
		if active_bonds.has("war_volley"):
			crit_rate += 0.1
		if relics_owned.has("eagle_lens"):
			crit_rate += 0.08
		if br == "sniper":
			crit_rate += 0.22
		if randf() < crit_rate:
			var crit_mult: float = 1.85 + float(_gem_bonuses.get("crit_dmg", 0.0)) + float(abyss_chrono_stacks) * 0.35
			dmg *= crit_mult
		var flat_pen: float = float(_gem_bonuses.get("armor_pen", 0.0)) + float(star_lv) * 1.5 + float(abyss_wrath_stacks) * 3.0
		if relics_owned.has("giant_slayer"):
			flat_pen += 4.0
		_fire_tower_attack(pi, p, target, dmg, flat_pen)

func _fire_tower_attack(pad_idx: int, p: Dictionary, target: Dictionary, dmg: float, flat_pen: float) -> void:
	var mid: String = str(p["mythic_id"])
	var tid: String = str(p["tower_id"])
	var origin: Vector2 = p["pos"] + Vector2(0.0, -14.0)
	_active_pad_idx_for_credit = pad_idx
	if mid != "":
		var p1: String = str(p["p1"])
		var p2: String = str(p["p2"])
		var same_cnt: int = int(_mythic_counts.get(mid, 1))
		var dup_scale: float = maxf(0.45, 1.0 - float(maxi(0, same_cnt - 2)) * 0.18)
		match mid:
			"lunar_temple":
				var hits: Array[Dictionary] = _find_multi_targets(origin, 330.0, 5)
				for h in hits:
					_spawn_beam(origin, h["pos"], Color(0.96, 0.92, 1.0), 4.5)
					_spawn_ring_fx(h["pos"], 42.0, Color(0.95, 0.9, 1.0, 0.78), 0.22)
					_apply_mythic_damage(h, dmg * dup_scale, p1, p2, true, flat_pen)
			"storm_shrine":
				var hits_s: Array[Dictionary] = _find_multi_targets(origin, 320.0, 4)
				for h in hits_s:
					_spawn_lightning_bolt(origin, h["pos"], Color(0.55, 0.85, 1.0))
					_chain_mythic(h, 4, dmg * 0.85, p1, p2, flat_pen)
			"frost_dragon":
				target["slow_pct"] = maxf(float(target["slow_pct"]), 0.58)
				target["slow_timer"] = 3.5
				if randf() < 0.35:
					target["freeze_timer"] = maxf(float(target["freeze_timer"]), 1.1)
				_spawn_lightning_bolt(origin, target["pos"], Color(0.45, 0.94, 1.0))
				_chain_mythic(target, 5, dmg, p1, p2, flat_pen)
			"plague_doom":
				_splash_mythic(target["pos"], 135.0, dmg, p1, p2, flat_pen, true)
			"cryo_fortress":
				_splash_mythic(target["pos"], 125.0, dmg, p1, p2, flat_pen, false, true)
			"wither_altar":
				var cap_burn: float = 680.0 * pow(1.1, float(maxi(0, wave - 30))) * dup_scale
				var hits_w: Array[Dictionary] = _find_multi_targets(origin, 305.0, 4)
				for h in hits_w:
					var burn: float = minf(cap_burn, float(h["max_hp"]) * 0.022 * dup_scale)
					h["anti_heal_timer"] = 14.0
					h["poison_dps"] = maxf(float(h["poison_dps"]), dmg * 0.35)
					h["poison_timer"] = 5.0
					_spawn_beam(origin, h["pos"], Color(0.76, 0.38, 0.98), 3.8)
					_apply_mythic_damage(h, (dmg + burn) * dup_scale, p1, p2, true, flat_pen)
		_active_pad_idx_for_credit = -1
		AudioManager.play_sfx("mythic", -7.5)
		return
	var col: Color = GameData.TOWERS[tid]["color"]
	var br: String = str(p["branch"])
	if tid == "archer":
		var shots: int = 3 if br == "multishot" else 1
		if shots == 1 and randf() < float(_gem_bonuses.get("archer_multishot", 0.0)):
			shots = 2
		var targets: Array[Dictionary] = _find_multi_targets(origin, 265.0, shots)
		for t_en in targets:
			projectiles.append({"pos": origin, "prev": origin, "start": origin, "target_uid": int(t_en["uid"]), "tpos": t_en["pos"], "spd": 800.0, "dmg": dmg, "src": tid, "col": col, "pen": flat_pen, "branch": br, "pad_idx": pad_idx})
		AudioManager.play_sfx("arrow", -7.5)
	elif tid == "frost":
		projectiles.append({"pos": origin, "prev": origin, "start": origin, "target_uid": int(target["uid"]), "tpos": target["pos"], "spd": 640.0, "dmg": dmg, "src": tid, "col": col, "pen": flat_pen, "branch": br, "pad_idx": pad_idx})
		AudioManager.play_sfx("frost", -7.5)
	elif tid == "poison":
		projectiles.append({"pos": origin, "prev": origin, "start": origin, "target_uid": int(target["uid"]), "tpos": target["pos"], "spd": 620.0, "dmg": dmg, "src": tid, "col": col, "pen": flat_pen, "branch": br, "pad_idx": pad_idx})
		AudioManager.play_sfx("poison", -7.5)
	elif tid == "cannon":
		projectiles.append({"pos": origin, "prev": origin, "start": origin, "target_uid": int(target["uid"]), "tpos": target["pos"], "spd": 520.0, "dmg": dmg, "src": tid, "col": col, "pen": flat_pen, "branch": br, "pad_idx": pad_idx})
		AudioManager.play_sfx("cannon", -6.5)
	elif tid == "lightning":
		if br == "thunder_orb":
			var smite_targets: Array[Dictionary] = _find_multi_targets(origin, 260.0, 2)
			for st_en in smite_targets:
				var bonus_smite: float = 1.75 if (bool(st_en["boss"]) or bool(st_en["elite"]) or bool(st_en["flying"])) else 1.35
				st_en["shock_timer"] = 4.0
				_spawn_lightning_bolt(origin, st_en["pos"], Color(1.0, 0.92, 0.45))
				_spawn_ring_fx(st_en["pos"], 40.0, Color(0.72, 0.86, 1.0, 0.8), 0.2)
				_apply_damage(st_en, dmg * bonus_smite, "lightning", false, flat_pen + 5.0)
		else:
			var bounces: int = (6 if br == "chain_storm" else 3) + int(round(float(_gem_bonuses.get("lightning_chain", 0.0))))
			_spawn_lightning_bolt(origin, target["pos"], Color(0.68, 0.82, 1.0))
			_chain_strike(target, bounces, dmg, "lightning", flat_pen)
		AudioManager.play_sfx("lightning", -7.0)
	elif tid == "aura":
		_spawn_ring_fx(p["pos"], 78.0, Color(1.0, 0.84, 0.28, 0.55), 0.24)
		_spawn_beam(origin, target["pos"], col, 2.6)
		_apply_damage(target, dmg, "aura", false, flat_pen)
	_active_pad_idx_for_credit = -1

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
			_active_pad_idx_for_credit = int(pr.get("pad_idx", -1))
			_on_projectile_hit(pr, t_en, dest)
			_active_pad_idx_for_credit = -1
			projectiles.remove_at(i)
		else:
			pr["pos"] = cur + (dest - cur).normalized() * step
		i -= 1

func _on_projectile_hit(pr: Dictionary, t_en: Dictionary, dest: Vector2) -> void:
	var src: String = str(pr["src"])
	var dmg: float = float(pr["dmg"])
	var pen: float = float(pr.get("pen", 0.0))
	var br: String = str(pr.get("branch", ""))
	if src == "hero_am":
		_spawn_ring_fx(dest, 92.0, Color(0.42, 0.9, 1.0, 0.82), 0.22)
		_deal_splash(dest, 92.0, dmg, "hero", pen)
		return
	if src == "cannon":
		var rad: float = (115.0 if br == "cluster_bomb" else 85.0) * (1.0 + float(_gem_bonuses.get("cannon_splash", 0.0)))
		if active_bonds.has("siege_thunder"):
			dmg *= 1.18
		_spawn_ring_fx(dest, rad, Color(1.0, 0.54, 0.16, 0.82), 0.26)
		for en in enemies:
			if bool(en["flying"]) and br != "cluster_bomb":
				continue
			if (en["pos"] as Vector2).distance_to(dest) <= rad:
				var d_eff: float = dmg * (1.25 if (active_bonds.has("frost_shatter") and float(en["slow_timer"]) > 0.0) else 1.0)
				if br == "siege_breaker" or randf() < float(_gem_bonuses.get("cannon_stun", 0.0)):
					if randf() < 0.28:
						en["stun_timer"] = maxf(float(en["stun_timer"]), 0.7)
				_apply_damage(en, d_eff, "cannon", false, pen + (4.0 if br == "siege_breaker" else 0.0))
		return
	if t_en.is_empty():
		return
	if src == "frost":
		if br == "ice_lance" and (float(t_en["slow_timer"]) > 0.0 or float(t_en["freeze_timer"]) > 0.0):
			dmg *= 2.1
		t_en["slow_pct"] = maxf(float(t_en["slow_pct"]), 0.42 + float(_gem_bonuses.get("frost_slow", 0.0)))
		t_en["slow_timer"] = 3.0
		_spawn_ring_fx(dest, 92.0 if br == "blizzard_spire" else 34.0, Color(0.42, 0.88, 1.0, 0.72), 0.22)
		if br == "blizzard_spire":
			for en in enemies:
				if (en["pos"] as Vector2).distance_to(dest) <= 95.0:
					en["slow_pct"] = maxf(float(en["slow_pct"]), 0.5)
					en["slow_timer"] = 3.0
		if randf() < (0.14 + float(_gem_bonuses.get("frost_freeze", 0.0))):
			t_en["freeze_timer"] = maxf(float(t_en["freeze_timer"]), 0.9)
		_apply_damage(t_en, dmg, "frost", false, pen)
	elif src == "poison":
		t_en["poison_dps"] = maxf(float(t_en["poison_dps"]), dmg * (0.48 + float(_gem_bonuses.get("poison_dot", 0.0))))
		t_en["poison_timer"] = 5.0
		t_en["anti_heal_timer"] = 14.0
		_spawn_ring_fx(dest, 84.0 if br == "plague_cloud" else 32.0, Color(0.52, 0.96, 0.24, 0.65), 0.22)
		if br == "venom_lord":
			t_en["armor_shred"] = minf(10.0, float(t_en["armor_shred"]) + 1.5)
		elif br == "plague_cloud":
			for en in enemies:
				if (en["pos"] as Vector2).distance_to(dest) <= 88.0:
					en["poison_dps"] = maxf(float(en["poison_dps"]), dmg * 0.35)
					en["poison_timer"] = 4.0
					en["anti_heal_timer"] = 14.0
		_apply_damage(t_en, dmg, "poison", false, pen)
	else:
		_apply_damage(t_en, dmg, src, false, pen + (5.0 if br == "sniper" else 0.0))

func _chain_strike(first: Dictionary, bounces: int, dmg: float, src: String, pen: float = 0.0) -> void:
	var visited: Dictionary = {}
	var cur: Dictionary = first
	var cur_dmg: float = dmg * (1.18 if active_bonds.has("siege_thunder") else 1.0)
	for b in range(bounces):
		if cur.is_empty():
			break
		visited[int(cur["uid"])] = true
		cur["shock_timer"] = 3.5
		_apply_damage(cur, cur_dmg, src, false, pen)
		var next_en: Dictionary = {}
		var best_d: float = 195.0
		for en in enemies:
			if visited.has(int(en["uid"])):
				continue
			var dd: float = (en["pos"] as Vector2).distance_to(cur["pos"])
			if dd < best_d:
				best_d = dd
				next_en = en
		if not next_en.is_empty():
			_spawn_lightning_bolt(cur["pos"], next_en["pos"], Color(0.62, 0.84, 1.0))
		cur = next_en
		cur_dmg *= 0.86

func _chain_mythic(first: Dictionary, bounces: int, dmg: float, p1: String, p2: String, pen: float) -> void:
	var visited: Dictionary = {}
	var cur: Dictionary = first
	var cur_dmg: float = dmg
	for b in range(bounces):
		if cur.is_empty():
			break
		visited[int(cur["uid"])] = true
		cur["shock_timer"] = 4.0
		_apply_mythic_damage(cur, cur_dmg, p1, p2, false, pen)
		var next_en: Dictionary = {}
		var best_d: float = 215.0
		for en in enemies:
			if visited.has(int(en["uid"])):
				continue
			var dd: float = (en["pos"] as Vector2).distance_to(cur["pos"])
			if dd < best_d:
				best_d = dd
				next_en = en
		if not next_en.is_empty():
			_spawn_lightning_bolt(cur["pos"], next_en["pos"], Color(0.52, 0.94, 1.0))
		cur = next_en
		cur_dmg *= 0.88

func _splash_mythic(center: Vector2, rad: float, dmg: float, p1: String, p2: String, pen: float, corrosive: bool, cryo: bool = false) -> void:
	var col: Color = Color(0.62, 0.96, 0.25, 0.82) if corrosive else Color(0.45, 0.88, 1.0, 0.82)
	_spawn_ring_fx(center, rad, col, 0.3)
	for en in enemies:
		if (en["pos"] as Vector2).distance_to(center) <= rad:
			var eff: float = dmg
			if corrosive:
				en["armor_shred"] = minf(14.0, float(en["armor_shred"]) + 2.5)
				en["anti_heal_timer"] = 14.0
				en["poison_dps"] = maxf(float(en["poison_dps"]), dmg * 0.3)
				en["poison_timer"] = 5.0
			if cryo:
				if float(en["freeze_timer"]) > 0.0 or float(en["slow_timer"]) > 0.0:
					eff *= 1.55
				en["slow_pct"] = maxf(float(en["slow_pct"]), 0.6)
				en["slow_timer"] = 3.5
				if randf() < 0.32:
					en["freeze_timer"] = maxf(float(en["freeze_timer"]), 1.0)
			_apply_mythic_damage(en, eff, p1, p2, false, pen)

func _deal_splash(center: Vector2, rad: float, dmg: float, src: String, pen: float = 0.0) -> void:
	_spawn_ring_fx(center, rad, Color(0.45, 0.84, 1.0, 0.72), 0.24)
	for en in enemies:
		if (en["pos"] as Vector2).distance_to(center) <= rad:
			_apply_damage(en, dmg, src, false, pen)

func _spawn_beam(a: Vector2, b: Vector2, col: Color, width: float = 3.0) -> void:
	particles.append({"kind": "beam", "a": a, "b": b, "col": col, "w": width, "t": 0.15, "max_t": 0.15})

func _spawn_lightning_bolt(a: Vector2, b: Vector2, col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([a])
	var diff: Vector2 = b - a
	var perp: Vector2 = Vector2(-diff.y, diff.x).normalized()
	for s in range(1, 5):
		var frac: float = float(s) / 5.0
		var jitter: float = randf_range(-16.0, 16.0)
		pts.append(a + diff * frac + perp * jitter)
	pts.append(b)
	particles.append({"kind": "bolt", "pts": pts, "col": col, "t": 0.16, "max_t": 0.16})

func _spawn_ring_fx(pos: Vector2, max_r: float, col: Color, dur: float = 0.25) -> void:
	particles.append({"kind": "ring", "pos": pos, "r": max_r, "col": col, "t": dur, "max_t": dur})

func _credit_pad_damage(en: Dictionary, dealt: float) -> void:
	if _active_pad_idx_for_credit >= 0 and _active_pad_idx_for_credit < pads.size():
		var p: Dictionary = pads[_active_pad_idx_for_credit]
		p["dealt_dmg"] = float(p.get("dealt_dmg", 0.0)) + dealt
		en["last_hit_pad"] = _active_pad_idx_for_credit
		if float(en["hp"]) <= 0.0:
			p["kills"] = int(p.get("kills", 0)) + 1

func _apply_mythic_damage(en: Dictionary, raw_dmg: float, p1: String, p2: String, is_true: bool, pen: float) -> void:
	var before: float = float(en["hp"])
	_apply_damage_internal(en, raw_dmg, is_true, pen)
	var dealt: float = maxf(0.0, before - float(en["hp"]))
	damage_stats[p1] = float(damage_stats.get(p1, 0.0)) + dealt * 0.5
	damage_stats[p2] = float(damage_stats.get(p2, 0.0)) + dealt * 0.5
	_credit_pad_damage(en, dealt)

func _apply_damage(en: Dictionary, raw_dmg: float, src: String, is_true: bool, pen: float = 0.0) -> void:
	var before: float = float(en["hp"])
	_apply_damage_internal(en, raw_dmg, is_true, pen)
	var dealt: float = maxf(0.0, before - float(en["hp"]))
	if damage_stats.has(src):
		damage_stats[src] = float(damage_stats[src]) + dealt
	_credit_pad_damage(en, dealt)

func _apply_damage_internal(en: Dictionary, raw_dmg: float, is_true: bool, pen: float) -> void:
	if float(en["hp"]) <= 0.0:
		return
	if not is_true and float(en["evasion"]) > 0.0 and float(en["freeze_timer"]) <= 0.0 and randf() < float(en["evasion"]):
		return
	var mult: float = 1.0
	if int(en.get("shield_taps", 0)) > 0:
		mult *= 0.45
	if float(en["shock_timer"]) > 0.0:
		mult += 0.2
	if float(en["hex_timer"]) > 0.0:
		mult += 0.24
	if relics_owned.has("frost_heart") and (float(en["slow_timer"]) > 0.0 or float(en["freeze_timer"]) > 0.0):
		mult += 0.22
	if bool(en["boss"]) or bool(en["elite"]):
		mult += float(_gem_bonuses.get("boss_dmg", 0.0))
		if relics_owned.has("giant_slayer"):
			mult += 0.28
		if active_bonds.has("dark_ritual"):
			mult += 0.16
		if bool(en["boss"]) and float(en["laps"]) >= 1.5:
			mult += minf(1.85, 0.45 + floorf(float(en["laps"]) - 1.0) * 0.35)
	var final_dmg: float = raw_dmg * mult
	if not is_true:
		var eff_armor: float = maxf(-8.0, float(en["armor"]) - float(en["armor_shred"]) - pen)
		var reduc: float = 1.0 / (1.0 + maxf(0.0, eff_armor) * 0.055)
		if eff_armor < 0.0:
			reduc = 1.0 - eff_armor * 0.03
		final_dmg *= reduc
	en["hp"] = float(en["hp"]) - final_dmg

func _on_enemy_killed(en: Dictionary) -> void:
	var pos: Vector2 = en["pos"]
	combo_count += 1
	combo_timer = 4.2
	var combo_bonus: float = 0.15 if combo_count >= 50 else (0.1 if combo_count >= 30 else (0.05 if combo_count >= 15 else 0.0))
	var totem_bonus: float = _get_gold_totem_bounty_at(pos)
	var b_mult: float = 1.0 + combo_bonus + totem_bonus + float(_gem_bonuses.get("bounty_pct", 0.0)) + _econ_zone_bonus
	if relics_owned.has("goblin_ledger"):
		b_mult += 0.2
	if GameData.active_mutators.has("greed_rush"):
		b_mult += 0.25
	if active_anomaly == "blood":
		b_mult += 0.35
	var gain_g: int = maxi(1, int(round(float(en["gold"]) * b_mult)))
	gold += gain_g
	if vault_mode:
		vault_gold_earned += gain_g
	if combo_count % 8 == 0:
		AudioManager.play_combo_sfx(combo_count)
	_gain_hero_xp(35.0 if bool(en["boss"]) else 6.0)
	_spawn_ring_fx(pos, 48.0 if bool(en["boss"]) else 24.0, Color(1.0, 0.82, 0.28, 0.65), 0.2)
	if bool(en["boss"]):
		var s_gain: int = 4 if active_anomaly == "soul" else 2
		run_souls += s_gain
		loot_drops.append({"pos": pos + Vector2(-18.0, 0.0), "kind": "gold", "val": 85, "ttl": 8.0})
		if bool(en["bounty_boss"]) or randf() < 0.55:
			loot_drops.append({"pos": pos + Vector2(18.0, 0.0), "kind": "hammer", "val": 1, "ttl": 9.0})
		if bool(en["bounty_boss"]):
			_prompt_relic_selection(false)
		AudioManager.play_bgm("battle")
	else:
		if randf() < (0.12 if active_anomaly == "soul" else 0.06):
			run_souls += 1
		if randf() < 0.07:
			var k: String = "rune" if randf() < 0.35 else "gold"
			loot_drops.append({"pos": pos, "kind": k, "val": 28, "ttl": 7.5})
	hud_dirty.emit()

func _gain_hero_xp(amount: float) -> void:
	var max_lv: int = 25 if endless_mode else 15
	var lv: int = int(hero["lv"])
	if lv >= max_lv:
		return
	hero["xp"] = float(hero["xp"]) + amount
	var need: float = 40.0 + float(lv) * 25.0
	while float(hero["xp"]) >= need and int(hero["lv"]) < max_lv:
		hero["xp"] = float(hero["xp"]) - need
		hero["lv"] = int(hero["lv"]) + 1
		need = 40.0 + float(hero["lv"]) * 25.0
		_spawn_float_text(hero["pos"], "Lv.%d!" % int(hero["lv"]), Color(1.0, 0.88, 0.3))

func _update_loot_and_fx(dt: float) -> void:
	var i: int = loot_drops.size() - 1
	while i >= 0:
		var d: Dictionary = loot_drops[i]
		d["ttl"] = float(d["ttl"]) - dt
		var lpos: Vector2 = d["pos"]
		var hpos: Vector2 = hero["pos"]
		if lpos.distance_to(hpos) <= 68.0:
			_collect_loot(d, 1.0)
			loot_drops.remove_at(i)
		elif float(d["ttl"]) <= 1.8:
			d["pos"] = lpos.lerp(hpos, clampf(dt * 6.5, 0.0, 1.0))
			if float(d["ttl"]) <= 0.0 or (d["pos"] as Vector2).distance_to(hpos) <= 42.0:
				_collect_loot(d, 0.75)
				loot_drops.remove_at(i)
		i -= 1
	var pi: int = particles.size() - 1
	while pi >= 0:
		particles[pi]["t"] = float(particles[pi]["t"]) - dt
		if float(particles[pi]["t"]) <= 0.0:
			particles.remove_at(pi)
		pi -= 1
	var ti: int = telegraphs.size() - 1
	while ti >= 0:
		telegraphs[ti]["t"] = float(telegraphs[ti]["t"]) - dt
		if float(telegraphs[ti]["t"]) <= 0.0:
			telegraphs.remove_at(ti)
		ti -= 1
	var fi: int = floating_texts.size() - 1
	while fi >= 0:
		var ft: Dictionary = floating_texts[fi]
		ft["t"] = float(ft["t"]) - dt
		ft["pos"] = (ft["pos"] as Vector2) + Vector2(0.0, -32.0 * dt)
		if float(ft["t"]) <= 0.0:
			floating_texts.remove_at(fi)
		fi -= 1

func _collect_loot(d: Dictionary, gold_ratio: float) -> void:
	var k: String = str(d["kind"])
	if k == "gold":
		var g: int = maxi(5, int(round(float(d["val"]) * gold_ratio)))
		gold += g
		if vault_mode:
			vault_gold_earned += g
		_spawn_float_text(d["pos"], "+%dG" % g, Color(1.0, 0.86, 0.25))
	elif k == "hammer":
		hammers += 1
		_spawn_float_text(d["pos"], "+1⚒", Color(1.0, 0.65, 0.25))
	else:
		soul_overdrive_timer = maxf(soul_overdrive_timer, 5.0)
		_spawn_float_text(d["pos"], "⚡+5s!", Color(0.55, 0.92, 1.0))
	AudioManager.play_sfx("pickup", -5.0)
	hud_dirty.emit()

func _check_wave_or_overflow(dt: float) -> void:
	if in_wave and spawn_queue.is_empty() and not enemies.is_empty() and not vault_mode:
		wave_overtime -= dt
		if wave_overtime <= 0.0:
			if endless_mode or wave < 30:
				launch_next_wave(true)
			else:

				wave_overtime = 22.0
				for en_w in enemies:
					en_w["armor_shred"] = 18.0
				if enemies.size() >= 8:
					for r_i in range(18):
						_spawn_enemy({"id": "abomination", "boss": false, "loop": r_i % loops.size(), "elite": true})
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
			auto_wave_delay = 1.2
			launch_next_wave()

func _trigger_holy_redemption() -> void:
	holy_grace_ready = false
	gold += 180
	var normals: Array[int] = []
	for i in range(enemies.size()):
		if not bool(enemies[i]["boss"]):
			normals.append(i)
	normals.shuffle()
	var purge_n: int = normals.size() / 2
	var kill_set: Dictionary = {}
	for k in range(purge_n):
		kill_set[normals[k]] = true
	var rem: Array[Dictionary] = []
	for i in range(enemies.size()):
		if kill_set.has(i):
			continue
		enemies[i]["freeze_timer"] = 5.0
		rem.append(enemies[i])
	enemies = rem
	AudioManager.play_sfx("shield_break", -2.0)
	AudioManager.vibrate(65)
	toast_requested.emit(I18n.t("holy_triggered"), Color(1.0, 0.88, 0.34))
	hud_dirty.emit()

func _on_wave_cleared() -> void:
	var econ_lv: int = GameData.get_talent_level("econ_mastery")
	var int_cap: int = 60 + econ_lv * 6 + (25 if relics_owned.has("goblin_ledger") else 0)
	var b1: float = minf(float(gold), 200.0) * 0.1
	var b2: float = clampf(float(gold) - 200.0, 0.0, 300.0) * 0.06
	var b3: float = maxf(0.0, float(gold) - 500.0) * 0.03
	var interest: int = mini(int_cap, int(round(b1 + b2 + b3)))
	var clear_bonus: int = 32 + wave * 4 + (maxi(0, wave - 30) * 14)
	gold += interest + clear_bonus
	_spawn_float_text(hero["pos"], "+%dG (+%d)" % [interest + clear_bonus, interest], Color(1.0, 0.88, 0.3))
	GameData.record_wave_progress(chapter_tier, wave, ascension_lv)
	if wave == 30 and not endless_mode:
		_finish_battle("victory")
		return
	if wave % 5 == 0:
		if endless_mode:
			GameData.gold_keys += 1
			GameData.stardust += 80
			run_souls += 2
			GameData.save_data()
			_prompt_relic_selection(true)
		else:
			_prompt_relic_selection(false)
	GameData.save_battle_checkpoint(serialize_battle())
	hud_dirty.emit()

func _prompt_relic_selection(include_abyss: bool) -> void:
	var pool: Array[Dictionary] = GameData.RELICS.duplicate()
	pool.shuffle()
	var opts: Array = []
	if include_abyss:
		var ab: Dictionary = GameData.ABYSS_BLESSINGS[randi() % GameData.ABYSS_BLESSINGS.size()]
		opts.append(ab)
	for r in pool:
		if opts.size() >= 3:
			break
		opts.append(r)
	pending_relic_queue.append(opts)
	if not _relic_modal_open:
		_pop_next_relic_modal()

func _pop_next_relic_modal() -> void:
	if pending_relic_queue.is_empty():
		_relic_modal_open = false
		battle_paused_by_modal = false
		return
	_relic_modal_open = true
	battle_paused_by_modal = true
	var next_opts: Array = pending_relic_queue.pop_front()
	relic_choice_requested.emit(next_opts)
	if not _relic_modal_open:

		battle_paused_by_modal = false

func apply_relic_choice(relic_id: String) -> void:
	relics_owned[relic_id] = int(relics_owned.get(relic_id, 0)) + 1
	if relic_id == "abyss_starforge":
		hammers += 2
		gold += 750
	AudioManager.play_sfx("upgrade", -3.0)
	if not pending_relic_queue.is_empty():
		_pop_next_relic_modal()
	else:
		_relic_modal_open = false
		battle_paused_by_modal = false
	hud_dirty.emit()

func continue_endless() -> void:
	endless_mode = true
	holy_grace_ready = true
	battle_paused_by_modal = false
	_update_abyss_anomaly(wave + 1)
	AudioManager.play_bgm("battle")
	hud_dirty.emit()

func settle_vault_now() -> void:
	if not vault_mode:
		return
	_finish_battle("vault_done")

func _finish_battle(kind: String) -> void:
	in_wave = false
	auto_wave = false
	battle_paused_by_modal = true
	var asc_mul: float = 1.0 + float(ascension_lv) * 0.18
	var mut_mul: float = (1.0 + float(GameData.active_mutators.size()) * 0.3) * asc_mul
	var souls_reward: int = int(round((float(run_souls) + float(wave) * 1.5) * mut_mul))
	var dust_reward: int = int(round((22.0 + float(wave) * 2.8) * mut_mul))
	var silver_reward: int = 1 if wave >= 15 else 0
	var gold_key_reward: int = (2 if ascension_lv >= 5 else 1) if wave >= 30 else 0
	var bonus_gem_desc: String = ""
	if vault_mode:
		souls_reward = clampi(35 + vault_gold_earned / 160, 48, 115)
		dust_reward = clampi(75 + vault_gold_earned / 75, 105, 245)
		silver_reward = 2
		gold_key_reward = 2 if vault_gold_earned >= 5500 else 1
		var rolled_g: Dictionary = GemSystem.roll_gem(3 if vault_gold_earned >= 5000 else 2)
		bonus_gem_desc = "[%s] %s" % [GemSystem.get_rarity_name(int(rolled_g["rarity"])), GemSystem.format_gem_desc(rolled_g)]
	GameData.souls += souls_reward
	GameData.stardust += dust_reward
	GameData.silver_keys += silver_reward
	GameData.gold_keys += gold_key_reward
	if not vault_mode:
		GameData.record_wave_progress(chapter_tier, wave, ascension_lv)
		if kind != "victory":
			GameData.clear_battle_checkpoint()
	else:
		GameData.save_data()
	if kind == "victory" or kind == "vault_done" or kind == "endless_over":
		AudioManager.play_sfx("victory", -2.5)
	else:
		AudioManager.play_sfx("defeat", -2.5)
	var rank_info: Dictionary = GameData.get_endless_rank_info(wave)
	battle_ended.emit(kind, {
		"wave": wave,
		"chapter": chapter_tier,
		"souls": souls_reward,
		"dust": dust_reward,
		"silver_keys": silver_reward,
		"gold_keys": gold_key_reward,
		"vault_gold": vault_gold_earned,
		"bonus_gem": bonus_gem_desc,
		"grade": str(rank_info["grade"]),
		"title_key": str(rank_info["title_key"])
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
	p["tower_id"] = tower_id
	p["level"] = 1
	p["spent"] = cost
	p["cd"] = 0.1
	p["dealt_dmg"] = 0.0
	p["kills"] = 0
	p["prio"] = "first"
	pending_sell_pad = -1
	_recompute_bonds()
	_spawn_ring_fx(p["pos"], 52.0, Color(1.0, 0.88, 0.34, 0.8), 0.28)
	AudioManager.play_sfx("build", -3.5)
	hud_dirty.emit()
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
	pending_sell_pad = -1
	_spawn_ring_fx(p["pos"], 46.0, Color(0.45, 0.96, 0.58, 0.78), 0.24)
	AudioManager.play_sfx("upgrade", -3.5)
	if emit_branch_signal and int(p["level"]) == 4 and str(p["branch"]) == "":
		branch_choice_requested.emit(pad_idx, tid)
	hud_dirty.emit()
	return true

func choose_branch(pad_idx: int, branch_id: String) -> void:
	if pad_idx < 0 or pad_idx >= pads.size():
		return
	pads[pad_idx]["branch"] = branch_id
	_spawn_ring_fx(pads[pad_idx]["pos"], 56.0, Color(0.55, 0.88, 1.0, 0.8), 0.28)
	AudioManager.play_sfx("bond", -3.0)
	hud_dirty.emit()

func can_star_break(pad_idx: int) -> bool:
	if not endless_mode or pad_idx < 0 or pad_idx >= pads.size():
		return false
	var p: Dictionary = pads[pad_idx]
	if str(p["tower_id"]) == "":
		return false
	if str(p["mythic_id"]) == "" and int(p["level"]) < 5:
		return false
	return int(p["star_lv"]) < 20

func star_break_cost(pad_idx: int) -> int:
	if pad_idx < 0 or pad_idx >= pads.size():
		return 999999
	var s: int = int(pads[pad_idx]["star_lv"])
	var raw: float = 240.0 + float(s) * 135.0
	var disc_stacks: int = int(relics_owned.get("abyss_starforge", 0))
	if disc_stacks > 0:
		raw *= maxf(0.55, 1.0 - float(disc_stacks) * 0.1)
	return int(round(raw))

func star_break_tower(pad_idx: int) -> bool:
	if not can_star_break(pad_idx):
		return false
	var cost: int = star_break_cost(pad_idx)
	if gold < cost:
		return false
	gold -= cost
	pads[pad_idx]["star_lv"] = int(pads[pad_idx]["star_lv"]) + 1
	pads[pad_idx]["spent"] = int(pads[pad_idx]["spent"]) + cost
	_spawn_ring_fx(pads[pad_idx]["pos"], 58.0, Color(1.0, 0.8, 0.24, 0.85), 0.28)
	_spawn_float_text(pads[pad_idx]["pos"], "★+%d!" % int(pads[pad_idx]["star_lv"]), Color(1.0, 0.84, 0.25))
	AudioManager.play_sfx("mythic", -4.0, 1.12)
	hud_dirty.emit()
	return true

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
	p["mythic_id"] = mythic_id
	p["p1"] = str(m["p1"])
	p["p2"] = str(m["p2"])
	p["level"] = 6
	p["spent"] = int(p["spent"]) + int(op["spent"]) + cost
	p["dealt_dmg"] = float(p.get("dealt_dmg", 0.0)) + float(op.get("dealt_dmg", 0.0))
	p["kills"] = int(p.get("kills", 0)) + int(op.get("kills", 0))
	p["star_lv"] = maxi(int(p["star_lv"]), int(op["star_lv"])) + (1 if endless_mode else 0)
	pads[partner_idx] = _make_pad(op["pos"], bool(op["vip"]), bool(op["econ_zone"]))
	if not GameData.mythic_fused_once:
		GameData.mythic_fused_once = true
		GameData.save_data()
	_recompute_bonds()
	_spawn_ring_fx(p["pos"], 95.0, Color(1.0, 0.78, 0.24, 0.9), 0.42)
	_spawn_float_text(p["pos"], I18n.pick(m, "name"), Color(1.0, 0.78, 0.24))
	AudioManager.play_sfx("mythic", -2.0)
	AudioManager.vibrate(45)
	hud_dirty.emit()
	return true

func get_sell_refund_ratio() -> float:
	return 1.0 if vault_mode else 0.78

func sell_tower(pad_idx: int) -> bool:
	if pad_idx < 0 or pad_idx >= pads.size():
		return false
	var p: Dictionary = pads[pad_idx]
	if str(p["tower_id"]) == "":
		return false
	var high_value: bool = (int(p["level"]) >= 4 or str(p["mythic_id"]) != "") and not vault_mode
	if high_value and pending_sell_pad != pad_idx:
		pending_sell_pad = pad_idx
		hud_dirty.emit()
		return false
	var refund: int = int(round(float(p["spent"]) * get_sell_refund_ratio()))
	gold += refund
	pads[pad_idx] = _make_pad(p["pos"], bool(p["vip"]), bool(p["econ_zone"]))
	pending_sell_pad = -1
	selected_pad = -1
	_recompute_bonds()
	AudioManager.play_sfx("sell", -3.5)
	hud_dirty.emit()
	return true

func quick_upgrade_cheapest() -> bool:
	var best_idx: int = -1
	var best_score: float = 9999999.0
	var best_is_star: bool = false
	for i in range(pads.size()):
		var p: Dictionary = pads[i]
		if str(p["tower_id"]) == "":
			continue
		if str(p["mythic_id"]) == "" and int(p["level"]) < 5:
			var uc: int = get_upgrade_cost(i)
			var eff_sc: float = float(uc) - (390.0 if int(p["level"]) == 4 else (150.0 if int(p["level"]) == 3 else 0.0))
			if uc <= gold and eff_sc < best_score:
				best_score = eff_sc
				best_idx = i
				best_is_star = false
		elif can_star_break(i):
			var sc: int = star_break_cost(i)
			var weighted: float = float(sc) * 0.72
			if sc <= gold and weighted < best_score:
				best_score = weighted
				best_idx = i
				best_is_star = true
	if best_idx < 0:
		return false
	if best_is_star:
		return star_break_tower(best_idx)
	var ok: bool = upgrade_tower(best_idx, false, false)
	if ok and int(pads[best_idx]["level"]) == 4 and str(pads[best_idx]["branch"]) == "":
		var tid: String = str(pads[best_idx]["tower_id"])
		var brs: Array = GameData.TOWERS[tid]["branches"]
		pads[best_idx]["branch"] = str((brs[0] as Dictionary)["id"])
	return ok

func trigger_soul_overdrive() -> bool:
	if run_souls < 3:
		return false
	run_souls -= 3
	soul_overdrive_timer = 8.0
	for p in pads:
		if int(p["ice_seal_hp"]) > 0:
			p["ice_seal_hp"] = 0
	AudioManager.play_sfx("bond", -2.0)
	AudioManager.vibrate(35)
	hud_dirty.emit()
	return true

func begin_skill_aim(skill_id: String, world_pos: Vector2) -> bool:
	if float(skill_cds.get(skill_id, 0.0)) > 0.0:
		return false
	bullet_time_active = true
	aim_skill_id = skill_id
	aim_world_pos = world_pos
	queue_redraw()
	return true

func update_skill_aim(world_pos: Vector2) -> void:
	aim_world_pos = world_pos
	queue_redraw()

func _get_skill_wave_scale() -> float:
	var base_lin: float = 0.72 + float(mini(25, wave)) * 0.095
	var exp_part: float = pow(1.095, float(maxi(0, wave - 13)))
	return base_lin * exp_part

func cast_skill_at(skill_id: String, world_pos: Vector2) -> bool:
	bullet_time_active = false
	aim_skill_id = ""
	if float(skill_cds.get(skill_id, 0.0)) > 0.0:
		return false
	skill_cds[skill_id] = float(skill_max_cds[skill_id])
	var mult: float = 1.35 if relics_owned.has("arcane_tome") else 1.0
	var w_mul: float = _get_skill_wave_scale() * mult
	if skill_id == "blizzard":
		var rad: float = 185.0
		var dmg: float = 150.0 * w_mul
		_spawn_ring_fx(world_pos, rad, Color(0.42, 0.88, 1.0, 0.85), 0.55)
		for en in enemies:
			if (en["pos"] as Vector2).distance_to(world_pos) <= rad:
				en["slow_pct"] = maxf(float(en["slow_pct"]), 0.55)
				en["slow_timer"] = 4.5
				en["freeze_timer"] = maxf(float(en["freeze_timer"]), 1.4)
				_apply_damage(en, dmg, "skills", true)
		AudioManager.play_sfx("blizzard", -2.5)
	else:
		var rad_t: float = 165.0
		var dmg_t: float = 205.0 * w_mul
		_spawn_ring_fx(world_pos, rad_t, Color(1.0, 0.78, 0.25, 0.88), 0.45)
		for en in enemies:
			if (en["pos"] as Vector2).distance_to(world_pos) <= rad_t:
				en["stun_timer"] = maxf(float(en["stun_timer"]), 1.6)
				_apply_damage(en, dmg_t, "skills", true)
		for p in pads:
			if int(p["ice_seal_hp"]) > 0 and (p["pos"] as Vector2).distance_to(world_pos) <= rad_t + 40.0:
				p["ice_seal_hp"] = 0
		AudioManager.play_sfx("thunder", -2.5)
	AudioManager.vibrate(30)
	hud_dirty.emit()
	return true

func tap_unfreeze_pad(pad_idx: int) -> bool:
	if pad_idx < 0 or pad_idx >= pads.size():
		return false
	var p: Dictionary = pads[pad_idx]
	if int(p["ice_seal_hp"]) <= 0:
		return false
	p["ice_seal_hp"] = 0
	p["ice_seal_timer"] = 0.0
	AudioManager.play_sfx("shield_break", -3.0)
	_spawn_float_text(p["pos"], "❄!", Color(0.55, 0.95, 1.0))
	hud_dirty.emit()
	return true

func focus_active_boss() -> void:
	var b: Dictionary = get_active_boss()
	if not b.is_empty():
		cam_center = b["pos"] as Vector2
		_clamp_camera()
		queue_redraw()

func get_active_boss() -> Dictionary:
	for en in enemies:
		if bool(en["boss"]):
			return en
	return {}

func _find_target(origin: Vector2, rng: float, allow_flying: bool, prio: String = "first") -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = -1e+18
	for en in enemies:
		if not allow_flying and bool(en["flying"]):
			continue
		if (en["pos"] as Vector2).distance_to(origin) <= rng:
			var sc: float = float(en["dist"])
			if prio == "boss":
				sc = (100000000.0 if bool(en["boss"]) else (1000000.0 if bool(en["elite"]) else (500000.0 if bool(en["flying"]) else 0.0))) + float(en["dist"])
			elif prio == "strong":
				sc = float(en["hp"]) * 100.0 + float(en["dist"]) * 0.01
			if sc > best_score:
				best_score = sc
				best = en
	return best

func _find_multi_targets(origin: Vector2, rng: float, max_n: int) -> Array[Dictionary]:
	var arr: Array[Dictionary] = []
	for en in enemies:
		if (en["pos"] as Vector2).distance_to(origin) <= rng:
			arr.append(en)
	arr.sort_custom(func (a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist"]) > float(b["dist"])
	)
	if arr.size() > max_n:
		arr.resize(max_n)
	return arr

func _find_enemy_by_uid(uid: int) -> Dictionary:
	for en in enemies:
		if int(en["uid"]) == uid:
			return en
	return {}

func _spawn_float_text(pos: Vector2, txt: String, col: Color) -> void:
	floating_texts.append({"pos": pos, "txt": txt, "col": col, "t": 1.1})

func _get_radar_rect() -> Rect2:
	return Rect2(266.0, 16.0, 224.0, 26.0)

func _scrub_radar_at(spos: Vector2) -> void:
	var rr: Rect2 = _get_radar_rect()
	var rx: float = clampf((spos.x - rr.position.x) / maxf(1.0, rr.size.x), 0.0, 1.0)
	var ry: float = clampf((spos.y - rr.position.y) / maxf(1.0, rr.size.y), 0.0, 1.0)
	cam_center = Vector2(rx * world_w, ry * world_h)
	_clamp_camera()
	queue_redraw()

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
	if _is_radar_visible() and _get_radar_rect().grow(8.0).has_point(pos):
		_radar_scrub_touch = idx
		_scrub_radar_at(pos)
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
	if idx == _radar_scrub_touch:
		_scrub_radar_at(pos)
		return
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
		hud_dirty.emit()
		queue_redraw()
	elif _touches.size() == 1:
		_tap_max_drift = maxf(_tap_max_drift, pos.distance_to(_tap_start_pos))
		if _tap_max_drift > 8.0 or _panning_active:
			if not _panning_active:
				_panning_active = true
				_pan_anchor_world = screen_to_world(pos)
			var vp_c2: Vector2 = Vector2(_vp_w() * 0.5, _vp_h() * 0.5)
			cam_center = _pan_anchor_world - (pos - vp_c2) / cam_zoom
			_clamp_camera()
			queue_redraw()

func _on_pointer_up(idx: int, pos: Vector2) -> void:
	if idx == _radar_scrub_touch:
		_radar_scrub_touch = -99
		return
	var was_tracked: bool = _touches.has(idx)
	_touches.erase(idx)
	if _touches.size() >= 2:
		_refresh_pinch_anchors()
	elif _touches.size() == 1:
		var rem_pos: Vector2 = _touches.values()[0]
		_pan_anchor_world = screen_to_world(rem_pos)
		_panning_active = true
	else:
		if was_tracked and not _gesture_had_multitouch and not _panning_active and _tap_max_drift < 18.0:
			_handle_arena_tap(screen_to_world(pos))
		_gesture_had_multitouch = false
		_panning_active = false
		_tap_max_drift = 0.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_saw_screen_touch = true
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_on_pointer_down(st.index, st.position)
		else:
			_on_pointer_up(st.index, st.position)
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
		if int(en.get("shield_taps", 0)) > 0 and (en["pos"] as Vector2).distance_to(wpos) <= shield_hit_r:
			en["shield_taps"] = int(en["shield_taps"]) - 1
			AudioManager.play_sfx("shield_break", -3.0)
			_spawn_float_text(en["pos"], "🛡!" if int(en["shield_taps"]) <= 0 else "🛡-1", Color(0.45, 0.95, 1.0))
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

func _draw_strip_frame(tex: Texture2D, center: Vector2, frames: int, frame_idx: int, target_h: float, flip_x: bool = false, mod: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var f_cnt: int = maxi(1, frames)
	var fw: float = float(tex.get_width()) / float(f_cnt)
	var fh: float = maxf(1.0, float(tex.get_height()))
	var src_r: Rect2 = Rect2(float(frame_idx % f_cnt) * fw, 0.0, fw, fh)
	var w: float = target_h * (fw / fh)
	var s_center: Vector2 = world_to_screen(center)
	draw_set_transform(s_center, 0.0, Vector2((-1.0 if flip_x else 1.0) * cam_zoom, cam_zoom))
	draw_texture_rect_region(tex, Rect2(-w * 0.5, -target_h * 0.58, w, target_h), src_r, mod)
	_apply_world_draw_xform()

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

func _draw_textured_road_rect(r_world: Rect2, road_tex: Texture2D, curb_col: Color, inner_tint: Color) -> void:
	var tl: Vector2 = r_world.position
	var br: Vector2 = r_world.end
	var rw: float = 46.0
	var hw: float = rw * 0.5
	var outer_r: Rect2 = Rect2(tl.x - hw - 4.0, tl.y - hw - 4.0, (br.x - tl.x) + rw + 8.0, (br.y - tl.y) + rw + 8.0)
	var inner_hole: Rect2 = Rect2(tl.x + hw + 4.0, tl.y + hw + 4.0, maxf(0.0, (br.x - tl.x) - rw - 8.0), maxf(0.0, (br.y - tl.y) - rw - 8.0))
	draw_rect(Rect2(outer_r.position.x, outer_r.position.y, outer_r.size.x, rw + 8.0), curb_col)
	draw_rect(Rect2(outer_r.position.x, br.y - hw - 4.0, outer_r.size.x, rw + 8.0), curb_col)
	draw_rect(Rect2(outer_r.position.x, tl.y + hw + 4.0, rw + 8.0, inner_hole.size.y), curb_col)
	draw_rect(Rect2(br.x - hw - 4.0, tl.y + hw + 4.0, rw + 8.0, inner_hole.size.y), curb_col)

	_draw_tiled_road_strip(Rect2(tl.x + hw, tl.y - hw, maxf(0.0, (br.x - tl.x) - rw), rw), road_tex, inner_tint, true)
	_draw_tiled_road_strip(Rect2(tl.x + hw, br.y - hw, maxf(0.0, (br.x - tl.x) - rw), rw), road_tex, inner_tint, true)
	_draw_tiled_road_strip(Rect2(tl.x - hw, tl.y + hw, rw, maxf(0.0, (br.y - tl.y) - rw)), road_tex, inner_tint, false)
	_draw_tiled_road_strip(Rect2(br.x - hw, tl.y + hw, rw, maxf(0.0, (br.y - tl.y) - rw)), road_tex, inner_tint, false)

	var corners: Array[Vector2] = [tl, Vector2(br.x, tl.y), br, Vector2(tl.x, br.y)]
	for cp in corners:
		var cr: Rect2 = Rect2(cp.x - hw, cp.y - hw, rw, rw)
		if road_tex != null:
			draw_texture_rect_region(road_tex, cr, Rect2(64.0, 64.0, 128.0, 128.0), inner_tint.lightened(0.06))
		else:
			draw_rect(cr, inner_tint)
		draw_rect(cr, Color(0.95, 0.8, 0.34, 0.3), false, 1.5)

	draw_rect(outer_r, Color(0.95, 0.78, 0.3, 0.32), false, 2.0)
	draw_rect(inner_hole, Color(0.95, 0.78, 0.3, 0.25), false, 2.0)

func _draw_bridge_causeway(b_world: Rect2, road_tex: Texture2D, curb_col: Color, inner_tint: Color) -> void:
	var rs: Rect2 = b_world
	draw_rect(Rect2(rs.position.x - 4.0, rs.position.y - 4.0, rs.size.x + 8.0, rs.size.y + 8.0), curb_col)
	_draw_tiled_road_strip(rs, road_tex, inner_tint.lightened(0.04), true)
	draw_line(Vector2(rs.position.x, rs.position.y - 2.0), Vector2(rs.end.x, rs.position.y - 2.0), Color(1.0, 0.84, 0.34, 0.45), 2.0)
	draw_line(Vector2(rs.position.x, rs.end.y + 2.0), Vector2(rs.end.x, rs.end.y + 2.0), Color(1.0, 0.84, 0.34, 0.45), 2.0)

func _draw() -> void:
	var font: Font = I18n.main_font if I18n.main_font != null else ThemeDB.fallback_font
	var vw: float = _vp_w()
	var vh: float = _vp_h()
	var vis_tl: Vector2 = screen_to_world(Vector2.ZERO)
	var vis_br: Vector2 = screen_to_world(Vector2(vw, vh))
	var cull_rect: Rect2 = Rect2(vis_tl - Vector2(120.0, 120.0), (vis_br - vis_tl) + Vector2(240.0, 240.0))

	var terrain_path: String = "res://assets/maps/tile_grass.png"
	var road_path: String = "res://assets/maps/tile_road.png"
	var curb_col: Color = Color(0.07, 0.09, 0.08, 0.92)
	var road_tint: Color = Color(0.96, 0.94, 0.9)
	if chapter_tier == 1:
		terrain_path = "res://assets/maps/tile_snow.png"
		road_path = "res://assets/maps/tile_ice_road.png"
		curb_col = Color(0.09, 0.17, 0.26, 0.92)
		road_tint = Color(0.92, 0.97, 1.0)
	elif chapter_tier == 2:
		terrain_path = "res://assets/maps/tile_lava.png"
		road_path = "res://assets/maps/tile_road.png"
		curb_col = Color(0.14, 0.07, 0.06, 0.94)
		road_tint = Color(0.86, 0.68, 0.62)

	_apply_world_draw_xform()

	var bg_tex: Texture2D = _get_tex(terrain_path)
	if bg_tex != null:
		var tw: float = 512.0 if cam_zoom < 0.58 else 256.0
		var bg_tint: Color = Color(0.76, 0.76, 0.8) if (chapter_tier == 2 and cam_zoom < 0.58) else Color.WHITE
		var start_tx: int = int(floor(vis_tl.x / tw)) - 1
		var end_tx: int = int(ceil(vis_br.x / tw)) + 1
		var start_ty: int = int(floor(vis_tl.y / tw)) - 1
		var end_ty: int = int(ceil(vis_br.y / tw)) + 1
		for tx in range(start_tx, end_tx + 1):
			for ty in range(start_ty, end_ty + 1):
				draw_texture_rect(bg_tex, Rect2(float(tx) * tw, float(ty) * tw, tw, tw), false, bg_tint)
	else:
		draw_rect(Rect2(vis_tl, vis_br - vis_tl), Color(0.11, 0.18, 0.12))
	if cam_zoom < 0.78:
		var pf_r: Rect2 = Rect2(24.0, 36.0, world_w - 48.0, world_h - 72.0)
		draw_rect(pf_r, Color(0.03, 0.05, 0.08, 0.22))
		draw_rect(pf_r, Color(0.95, 0.8, 0.32, 0.24), false, 3.0)

	if chapter_tier == 2:
		var ez_r: Rect2 = Rect2(1610.0, 112.0, 1260.0, 484.0)
		draw_rect(ez_r, Color(1.0, 0.78, 0.18, 0.09))
		draw_rect(ez_r, Color(1.0, 0.82, 0.24, 0.42), false, 2.0)

	var road_tex: Texture2D = _get_tex(road_path)
	for lr in loop_rects:
		_draw_textured_road_rect(lr, road_tex, curb_col, road_tint)
	for br_r in bridge_rects:
		_draw_bridge_causeway(br_r, road_tex, curb_col, road_tint)

	for pr in props:
		var ppos: Vector2 = pr["pos"]
		if not cull_rect.has_point(ppos):
			continue
		var ptex: Texture2D = _get_tex("res://assets/maps/props/prop_" + str(pr["kind"]) + ".png")
		var psz: float = 66.0 if str(pr["kind"]) == "portal" else 50.0
		_draw_tex_keep_aspect(ptex, ppos, psz, false, Color.WHITE, 0.55)

	if selected_pad >= 0 and selected_pad < pads.size():
		var sp: Dictionary = pads[selected_pad]
		var spos: Vector2 = sp["pos"]
		var sel_tid: String = str(sp["tower_id"])
		if sel_tid != "":
			var st_info: Dictionary = get_pad_tower_stats(selected_pad)
			var rng_show: float = float(st_info.get("range", 230.0))
			draw_circle(spos, rng_show, Color(0.45, 0.88, 1.0, 0.09))
			draw_arc(spos, rng_show, 0.0, TAU, 64, Color(0.55, 0.92, 1.0, 0.42), 2.0)
		for oi in range(pads.size()):
			if oi == selected_pad:
				continue
			var op: Dictionary = pads[oi]
			if spos.distance_to(op["pos"]) <= 275.0 and str(op["tower_id"]) != "":
				var opos: Vector2 = op["pos"]
				draw_dashed_line(spos, opos, Color(1.0, 0.86, 0.28, 0.9), 2.5, 8.0)
				if font != null:
					draw_string(font, (spos + opos) * 0.5, I18n.t("link_preview"), HORIZONTAL_ALIGNMENT_CENTER, -1, 13, Color(1.0, 0.92, 0.38))

	var pad_stone: Texture2D = _get_tex("res://assets/maps/props/prop_pad_stone.png")
	var pad_gold: Texture2D = _get_tex("res://assets/maps/props/prop_pad_gold.png")
	var build_pulse: float = 0.5 + 0.5 * sin(_pulse_t * 3.6)
	for pi in range(pads.size()):
		var p: Dictionary = pads[pi]
		var spt: Vector2 = p["pos"]
		if not cull_rect.has_point(spt):
			continue
		var ptex_pad: Texture2D = pad_gold if bool(p["vip"]) else pad_stone
		if ptex_pad != null:
			_draw_tex_keep_aspect(ptex_pad, spt, 54.0, false, Color.WHITE, 0.5)
		else:
			draw_circle(spt, 25.0, Color(0.85, 0.72, 0.24) if bool(p["vip"]) else Color(0.32, 0.35, 0.38))
		var tid: String = str(p["tower_id"])
		if tid == "" and wave <= 1 and gold >= 85:
			draw_arc(spt, 26.0, 0.0, TAU, 28, Color(0.55, 0.98, 0.66, 0.16 + 0.2 * build_pulse), 1.6)
		if pi == selected_pad:
			draw_arc(spt, 33.0, 0.0, TAU, 36, Color(1.0, 0.9, 0.28), 3.0)
		if tid != "":
			var mid: String = str(p["mythic_id"])
			if tid == "aura" or mid == "lunar_temple" or mid == "wither_altar":
				draw_arc(spt, 42.0 + 4.0 * build_pulse, 0.0, TAU, 36, Color(1.0, 0.84, 0.28, 0.24), 1.8)
			var sp_path: String = str(GameData.MYTHIC_TOWERS[mid]["sprite"]) if mid != "" else str(GameData.TOWERS[tid]["sprite"])
			var ttex: Texture2D = _get_tex(sp_path)
			var th_target: float = 74.0 if mid != "" else 60.0
			_draw_tex_keep_aspect(ttex, spt, th_target, false, Color.WHITE, 0.65)
			var badge: String = "❂M" if mid != "" else "Lv.%d" % int(p["level"])
			if int(p["star_lv"]) > 0:
				badge += "★%d" % int(p["star_lv"])
			if font != null:
				var bw_pill: float = maxf(42.0, float(badge.length()) * 8.4 + 12.0)
				var pill_r: Rect2 = Rect2(spt.x - bw_pill * 0.5, spt.y + 15.0, bw_pill, 18.0)
				draw_rect(Rect2(pill_r.position + Vector2(0.0, 2.0), pill_r.size), Color(0.12, 0.06, 0.02, 0.72))
				draw_rect(pill_r, Color(0.32, 0.19, 0.09, 0.94))
				draw_rect(pill_r, Color(0.94, 0.74, 0.28, 0.92), false, 1.4)
				draw_string_outline(font, Vector2(pill_r.position.x + 4.0, pill_r.position.y + 13.5), badge, HORIZONTAL_ALIGNMENT_CENTER, bw_pill - 8.0, 12, 3, Color(0.15, 0.07, 0.02, 0.96))
				draw_string(font, Vector2(pill_r.position.x + 4.0, pill_r.position.y + 13.5), badge, HORIZONTAL_ALIGNMENT_CENTER, bw_pill - 8.0, 12, Color(1.0, 0.93, 0.52))
			if int(p["ice_seal_hp"]) > 0:
				draw_circle(spt, 31.0, Color(0.35, 0.85, 1.0, 0.55))
				if font != null:
					draw_string(font, spt + Vector2(-36.0, -34.0), I18n.t("ice_sealed_tap"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.65, 0.96, 1.0))

	for tg in telegraphs:
		var tpos: Vector2 = tg["pos"]
		var tcol: Color = Color(0.35, 0.88, 1.0, 0.32) if bool(tg["ice"]) else Color(1.0, 0.25, 0.22, 0.32)
		draw_circle(tpos, float(tg["radius"]), tcol)

	for en in enemies:
		var epos: Vector2 = en["pos"]
		if not cull_rect.has_point(epos):
			continue
		var emeta: Dictionary = GameData.ENEMIES[str(en["id"])]
		var etex: Texture2D = _get_tex(str(emeta["sprite"]))
		var esz: float = 86.0 if bool(en["boss"]) else (62.0 if bool(en["elite"]) else 52.0)
		draw_circle(epos + Vector2(0.0, esz * 0.26), esz * 0.25, Color(0.0, 0.0, 0.0, 0.4))
		if bool(en["boss"]):
			draw_arc(epos + Vector2(0.0, esz * 0.24), esz * 0.3, 0.0, TAU, 32, Color(1.0, 0.26, 0.24, 0.72), 2.2)
		elif bool(en["elite"]):
			draw_arc(epos + Vector2(0.0, esz * 0.24), esz * 0.28, 0.0, TAU, 28, Color(0.88, 0.52, 1.0, 0.65), 1.8)
		if etex != null:
			var frames: int = maxi(1, int(round(float(etex.get_width()) / maxf(1.0, float(etex.get_height())))))
			var f_idx: int = int(floor(float(en["anim_t"]))) % frames
			var mod: Color = Color.WHITE
			if float(en["freeze_timer"]) > 0.0:
				mod = Color(0.5, 0.9, 1.0)
			elif float(en["poison_timer"]) > 0.0:
				mod = Color(0.76, 1.0, 0.68)
			_draw_strip_frame(etex, epos, frames, f_idx, esz, float(en.get("facing", 1.0)) < 0.0, mod)
		else:
			draw_circle(epos, esz * 0.35, Color(0.92, 0.28, 0.26))
		var hp_ratio: float = clampf(float(en["hp"]) / maxf(1.0, float(en["max_hp"])), 0.0, 1.0)
		var bw: float = 62.0 if bool(en["boss"]) else (46.0 if bool(en["elite"]) else 38.0)
		var bar_y: float = epos.y - esz * 0.62
		draw_rect(Rect2(epos.x - bw * 0.5 - 1.0, bar_y - 1.0, bw + 2.0, 7.0), Color(0.04, 0.05, 0.07, 0.92))
		var hp_col: Color = Color(1.0, 0.26, 0.28) if bool(en["boss"]) else (Color(1.0, 0.74, 0.22) if bool(en["elite"]) else Color(0.32, 0.94, 0.44))
		draw_rect(Rect2(epos.x - bw * 0.5, bar_y, bw * hp_ratio, 5.0), hp_col)

	for sw in serpent_wards:
		var sw_p: Vector2 = sw["pos"]
		draw_circle(sw_p + Vector2(0.0, 10.0), 18.0, Color(0.32, 0.96, 0.42, 0.22))
		draw_arc(sw_p + Vector2(0.0, 10.0), 18.0 + 3.0 * build_pulse, 0.0, TAU, 24, Color(0.55, 1.0, 0.44, 0.8), 2.0)
		draw_line(sw_p + Vector2(0.0, 10.0), sw_p + Vector2(0.0, -22.0), Color(0.52, 0.34, 0.16), 7.0)
		draw_circle(sw_p + Vector2(0.0, -24.0), 8.5, Color(0.46, 1.0, 0.36))
		draw_circle(sw_p + Vector2(0.0, -24.0), 4.0, Color(1.0, 0.96, 0.55))

	var lock_vis: Dictionary = _find_enemy_by_uid(int(hero.get("lock_uid", -1)))
	if not lock_vis.is_empty():
		var lk_p: Vector2 = lock_vis["pos"]
		draw_arc(lk_p + Vector2(0.0, 14.0), 21.0 + 3.0 * build_pulse, 0.0, TAU, 28, Color(1.0, 0.58, 0.2, 0.76), 2.0)

	var hpos_s: Vector2 = hero["pos"]
	var htgt_s: Vector2 = hero["target_pos"]
	var hero_moving: bool = hpos_s.distance_to(htgt_s) > 6.0
	if hero_moving and float(hero.get("manual_hold_timer", 0.0)) > 0.0:
		draw_dashed_line(hpos_s + Vector2(0.0, 14.0), htgt_s, Color(0.45, 0.95, 1.0, 0.55), 2.0, 7.0)
		draw_arc(htgt_s, 14.0, 0.0, TAU, 24, Color(0.45, 0.95, 1.0, 0.75), 2.0)
	var hid_cur: String = str(hero["id"])
	var hmeta: Dictionary = GameData.HEROES.get(hid_cur, GameData.HEROES["blademaster"])
	var atk_anim_t: float = float(hero.get("atk_anim_timer", 0.0))
	var lunge_off: Vector2 = Vector2.ZERO
	if atk_anim_t > 0.0:
		var atk_phase: float = clampf(atk_anim_t / 0.24, 0.0, 1.0)
		lunge_off = (hero.get("atk_lunge_dir", Vector2.RIGHT) as Vector2) * (sin(atk_phase * PI) * 11.0)
	var hpos_draw: Vector2 = hpos_s + lunge_off
	draw_circle(hpos_s + Vector2(0.0, 18.0), 22.0, Color(1.0, 0.84, 0.24, 0.3))
	draw_arc(hpos_s + Vector2(0.0, 18.0), 22.0, 0.0, TAU, 32, Color(1.0, 0.88, 0.32, 0.82), 2.2)
	var hanim: Texture2D = _get_tex(str(hmeta["anim"]))
	if hanim != null:
		var hframes: int = maxi(1, int(round(float(hanim.get_width()) / maxf(1.0, float(hanim.get_height())))))
		var hf_idx: int = 0
		if hid_cur == "blademaster" and float(hero.get("ult_fx_timer", 0.0)) > 0.0 and hframes >= 6:
			hf_idx = 3 + (int(floor(float(hero["anim_t"]) * 2.1)) % 3)
		elif atk_anim_t > 0.0:
			var swing_cnt: int = mini(3, hframes)
			hf_idx = 1 if (atk_anim_t > 0.12 and swing_cnt >= 2) else mini(2, swing_cnt - 1)
		else:
			var walk_cnt: int = mini(3, hframes)
			hf_idx = (int(floor(float(hero["anim_t"]))) % walk_cnt) if hero_moving else 0
		_draw_strip_frame(hanim, hpos_draw, hframes, hf_idx, 66.0, float(hero["facing"]) < 0.0, Color.WHITE)
	else:
		_draw_tex_keep_aspect(_get_tex(str(hmeta["portrait"])), hpos_draw, 64.0, float(hero["facing"]) < 0.0, Color.WHITE, 0.58)

	for ld in loot_drops:
		var lpos: Vector2 = ld["pos"]
		var ltex: Texture2D = _get_tex("res://assets/sprites/loot/loot_" + str(ld["kind"]) + ".png")
		_draw_tex_keep_aspect(ltex, lpos, 38.0, false, Color.WHITE, 0.5)

	for prj in projectiles:
		var ppos_s: Vector2 = prj["pos"]
		var prev_s: Vector2 = prj.get("prev", prj["pos"])
		var psrc: String = str(prj["src"])
		var pcol: Color = prj["col"]
		if psrc == "archer":
			var dir_a: Vector2 = ((prj["tpos"] as Vector2) - ppos_s).normalized()
			draw_line(ppos_s - dir_a * 16.0, ppos_s + dir_a * 4.0, Color(1.0, 0.94, 0.58), 2.6)
			draw_circle(ppos_s + dir_a * 4.0, 3.2, pcol.lightened(0.35))
		elif psrc == "cannon":
			draw_line(prev_s, ppos_s, Color(1.0, 0.52, 0.16, 0.55), 5.0)
			draw_circle(ppos_s, 7.5, Color(0.18, 0.16, 0.16))
			draw_circle(ppos_s + Vector2(-1.5, -1.5), 4.2, Color(1.0, 0.62, 0.18))
		else:
			draw_line(prev_s, ppos_s, Color(pcol.r, pcol.g, pcol.b, 0.5), 4.0)
			draw_circle(ppos_s, 6.0, pcol)
			draw_circle(ppos_s, 3.0, Color.WHITE)

	for pt in particles:
		var pk: String = str(pt.get("kind", "ring"))
		var alpha: float = clampf(float(pt["t"]) / maxf(0.01, float(pt.get("max_t", 0.25))), 0.0, 1.0)
		var base_c: Color = pt["col"]
		var c_fade: Color = Color(base_c.r, base_c.g, base_c.b, base_c.a * alpha)
		if pk == "beam":
			var ba: Vector2 = pt["a"]
			var bb: Vector2 = pt["b"]
			var bw_l: float = float(pt.get("w", 3.0))
			draw_line(ba, bb, c_fade, bw_l + 2.0)
			draw_line(ba, bb, Color(1.0, 1.0, 1.0, 0.75 * alpha), bw_l * 0.5)
		elif pk == "bolt":
			var w_pts: PackedVector2Array = pt["pts"]
			if w_pts.size() >= 2:
				draw_polyline(w_pts, c_fade, 3.6)
				draw_polyline(w_pts, Color(1.0, 1.0, 1.0, 0.85 * alpha), 1.4)
		else:
			var r_center: Vector2 = pt["pos"]
			var max_r: float = float(pt["r"])
			var cur_r: float = lerpf(max_r * 0.35, max_r, 1.0 - alpha)
			draw_circle(r_center, cur_r, Color(base_c.r, base_c.g, base_c.b, 0.16 * alpha))
			draw_arc(r_center, cur_r, 0.0, TAU, 40, c_fade, 2.8)

	if bullet_time_active and aim_skill_id != "":
		var apos: Vector2 = aim_world_pos
		var arad: float = 185.0 if aim_skill_id == "blizzard" else 165.0
		var acol: Color = Color(0.38, 0.86, 1.0, 0.28) if aim_skill_id == "blizzard" else Color(1.0, 0.78, 0.24, 0.28)
		draw_circle(apos, arad, acol)
		draw_arc(apos, arad, 0.0, TAU, 48, acol.lightened(0.4), 3.0)

	if font != null:
		for ft in floating_texts:
			var ftxt: String = str(ft["txt"])
			var fp: Vector2 = ft["pos"]
			draw_string_outline(font, fp, ftxt, HORIZONTAL_ALIGNMENT_CENTER, -1, 18, 4, Color(0.16, 0.08, 0.03, 0.96))
			draw_string(font, fp, ftxt, HORIZONTAL_ALIGNMENT_CENTER, -1, 18, ft["col"])

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_boss_alert_rect = Rect2()

	if _is_radar_visible():
		var rr: Rect2 = _get_radar_rect()
		draw_rect(Rect2(rr.position + Vector2(0.0, 2.0), rr.size), Color(0.1, 0.05, 0.02, 0.55))
		draw_rect(rr, Color(0.24, 0.14, 0.07, 0.9))
		draw_rect(rr, Color(0.92, 0.72, 0.26, 0.92), false, 2.0)
		for p in pads:
			if str(p["tower_id"]) != "":
				var px_r: float = rr.position.x + ((p["pos"] as Vector2).x / world_w) * rr.size.x
				var py_r: float = rr.position.y + ((p["pos"] as Vector2).y / world_h) * rr.size.y
				draw_circle(Vector2(px_r, py_r), 2.2, Color(0.38, 0.96, 0.56))
		for en in enemies:
			var ex_r: float = rr.position.x + ((en["pos"] as Vector2).x / world_w) * rr.size.x
			var ey_r: float = rr.position.y + ((en["pos"] as Vector2).y / world_h) * rr.size.y
			draw_circle(Vector2(ex_r, ey_r), 3.5 if bool(en["boss"]) else 1.8, Color(1.0, 0.84, 0.22) if bool(en["boss"]) else Color(1.0, 0.3, 0.3))
		var bx0: float = clampf(vis_tl.x / world_w, 0.0, 1.0)
		var bx1: float = clampf(vis_br.x / world_w, 0.0, 1.0)
		var by0: float = clampf(vis_tl.y / world_h, 0.0, 1.0)
		var by1: float = clampf(vis_br.y / world_h, 0.0, 1.0)
		var vp_box: Rect2 = Rect2(
			rr.position.x + bx0 * rr.size.x,
			rr.position.y + by0 * rr.size.y,
			maxf(8.0, (bx1 - bx0) * rr.size.x),
			maxf(5.0, (by1 - by0) * rr.size.y)
		)
		draw_rect(vp_box, Color(1.0, 0.94, 0.55, 0.92), false, 1.8)

	var boss_en: Dictionary = get_active_boss()
	if not boss_en.is_empty() and font != null:
		var b_scr: Vector2 = world_to_screen(boss_en["pos"])
		if b_scr.x < 12.0 or b_scr.x > vw - 12.0 or b_scr.y < 64.0 or b_scr.y > vh - 68.0:
			var on_left: bool = b_scr.x < vw * 0.5
			var edge_y: float = clampf(b_scr.y - 19.0, 108.0, vh - 118.0)
			var edge_r: Rect2 = Rect2(28.0 if on_left else vw - 142.0, edge_y, 114.0, 38.0)
			_boss_alert_rect = edge_r
			draw_rect(edge_r, Color(0.52, 0.12, 0.14, 0.92))
			draw_rect(edge_r, Color(1.0, 0.82, 0.3), false, 2.0)
			var arrow_txt: String = "◀ ♛ BOSS" if on_left else "♛ BOSS ▶"
			draw_string(font, Vector2(edge_r.position.x + 8.0, edge_r.position.y + 25.0), arrow_txt, HORIZONTAL_ALIGNMENT_CENTER, edge_r.size.x - 16.0, 14, Color(1.0, 0.92, 0.45))

func serialize_battle() -> Dictionary:
	return {
		"chapter_tier": chapter_tier,
		"ascension_lv": ascension_lv,
		"wave": wave,
		"endless_mode": endless_mode,
		"gold": gold,
		"run_souls": run_souls,
		"hammers": hammers,
		"holy_grace_ready": holy_grace_ready,
		"relics_owned": relics_owned,
		"damage_stats": damage_stats,
		"hero_lv": int(hero["lv"]),
		"hero_xp": float(hero["xp"]),
		"pads": pads
	}

func restore_battle(st: Dictionary) -> void:
	var tier: int = int(st.get("chapter_tier", 0))
	var is_endless: bool = bool(st.get("endless_mode", false))
	start_battle(tier, false, false)
	ascension_lv = int(st.get("ascension_lv", 0))
	wave = int(st.get("wave", 0))
	endless_mode = is_endless or wave > 30
	gold = int(st.get("gold", gold))
	run_souls = int(st.get("run_souls", run_souls))
	hammers = int(st.get("hammers", 0))
	holy_grace_ready = bool(st.get("holy_grace_ready", true))
	relics_owned = (st.get("relics_owned", {}) as Dictionary).duplicate(true)
	var ds: Dictionary = st.get("damage_stats", {})
	for k in damage_stats.keys():
		if ds.has(k):
			damage_stats[k] = float(ds[k])
	hero["lv"] = int(st.get("hero_lv", 1))
	hero["xp"] = float(st.get("hero_xp", 0.0))
	var saved_pads: Array = st.get("pads", [])
	for i in range(mini(pads.size(), saved_pads.size())):
		var sp: Dictionary = saved_pads[i]
		for k in ["tower_id", "mythic_id", "p1", "p2", "level", "branch", "star_lv", "spent", "dealt_dmg", "kills", "prio"]:
			if sp.has(k):
				pads[i][k] = sp[k]
	if endless_mode:
		_update_abyss_anomaly(wave + 1)
	_recompute_bonds()
	hud_dirty.emit()
	queue_redraw()
