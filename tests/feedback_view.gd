extends Node
# Exercise real camera pointer routing and the original atlas entries in isolation.
var fail := 0
var checks := 0
var game
var a: Arena
func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		push_error(what)
		fail += 1

func settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func drag(start: Vector2, finish: Vector2) -> void:
	var down := InputEventScreenTouch.new()
	down.position = start
	down.pressed = true
	get_viewport().push_input(down, true)
	var move := InputEventScreenDrag.new()
	move.position = finish
	move.relative = finish - start
	get_viewport().push_input(move, true)
	var up := InputEventScreenTouch.new()
	up.position = finish
	get_viewport().push_input(up, true)

func camera(tier: int, size: Vector2i) -> void:
	get_window().size = size
	game._enter_battle(tier, false, false)
	await settle()
	var exp_zoom: float = 1.0 if tier == 0 else 1.05
	var exp_pct: String = "100%" if tier == 0 else "105%"
	check(is_equal_approx(a.cam_zoom, exp_zoom), "battle opens at " + exp_pct)
	check(exp_pct in game.hud_zoom_btn.text, "HUD reports " + exp_pct)
	check(not a.has_method("_get_radar_rect"), "minimap removed, not just hidden")
	check(is_equal_approx(game.hud_boss_wrap.offset_left + game.hud_boss_wrap.offset_right, 0.0), "boss panel centered")
	a.cycle_zoom_preset()
	check(is_equal_approx(a.cam_zoom, 1.35), "close preset")
	a.cycle_zoom_preset()
	check(is_equal_approx(a.cam_zoom, a.get_fit_zoom()), "fit preset")
	a.cycle_zoom_preset()
	check(is_equal_approx(a.cam_zoom, exp_zoom), "default preset again")
	if tier > 0:
		var previous: Vector2 = a.cam_center
		# Begins inside the navigation strip the old radar captured. Test it at
		# its world input layer as well as ordinary full-viewport touch below.
		a._on_pointer_down(7, Vector2(400, 35))
		a._on_pointer_move(7, Vector2(310, 35))
		a._on_pointer_up(7, Vector2(310, 35))
		check(absf(a.cam_center.x - previous.x - 90.0/1.05) < 0.1, "previous radar region pans rather than jumps")
		previous = a.cam_center
		drag(Vector2(740, 350), Vector2(620, 350))
		await settle()
		check(a.cam_center.x > previous.x + 60.0, "ordinary drag still pans wide maps")
		var world := a.screen_to_world(Vector2(760,310))
		check(a.world_to_screen(world).is_equal_approx(Vector2(760,310)), "pointer world roundtrip")

func press_at(at: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		get_viewport().push_input(event, true)

func field_menu() -> void:
	game._open_pause_modal()
	await settle()
	var initial: int = a.biome_quality
	for i in range(1,4):
		var b: Button = game.modal_layer.find_child("BiomeQuality", true, false) as Button
		check(b != null and b.is_visible_in_tree(), "quality switch reachable")
		if b == null:
			return
		var q := b.get_global_rect()
		check(get_viewport().get_visible_rect().encloses(q), "quality button has full visible bounds")
		press_at(q.get_center())
		await settle()
		check(a.biome_quality == (initial + i) % 3, "effect cycle with real mouse input")
		var cfg := ConfigFile.new()
		check(cfg.load(game.VISUAL_PREFERENCES) == OK and int(cfg.get_value("field", "quality", -1)) == a.biome_quality, "independent quality preference")
	game._clear_modals()
	await settle()
	game._open_settlement_modal("victory", {"wave":30})
	await settle()
	var commander: TextureRect = game.modal_layer.find_child("SettlementPortrait", true, false) as TextureRect
	check(commander != null and commander.texture != null, "battle commander included in settlement")
	if commander != null:
		check(get_viewport().get_visible_rect().encloses(commander.get_global_rect()), "commander portrait bounds")
	game._clear_modals()

func tap_key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	get_viewport().push_input(ev, true)

func optional_boss_hud() -> void:
	var orb = game.hud_bounty_btn
	var sage = game.hud_xp_btn
	for locale in I18n.LANG_ORDER:
		var label: String = (I18n.DICT["bounty_escape_pill_fmt"][locale] % 34) + " 0/3"
		check(I18n.main_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x <= 60.0, "escape label fits 64px orb: " + label)
	a.start_battle(0, true)
	a.launch_next_wave()
	game._refresh_live_counters()
	check(not orb.visible and not sage.visible, "both optional boss controls hidden in endless")
	var funds := a.gold
	orb.pressed.emit()
	sage.pressed.emit()
	check(a.in_wave and a.gold == funds and a.enemies.is_empty(), "stale summon signals cannot spend or spawn in endless")
	a.start_battle(0, false, true)
	game._refresh_live_counters()
	check(not sage.visible and orb.visible and not orb.disabled and orb.icon_kind == "vault_start",
		"vault reuses bounty control for start only")
	orb.pressed.emit()
	game._refresh_live_counters()
	check(a.in_wave and not sage.visible and orb.visible and not orb.disabled and orb.icon_kind == "vault_settle",
		"vault starts and exposes settlement instead of summons")
	for xp_first in [true, false]:
		a.start_battle(0, false, false)
		a.wave = 3
		a.in_wave = true
		a.gold = 9999
		a._ensure_optional_boss_unlocked()
		game._refresh_live_counters()
		check(orb.visible and not orb.disabled and orb.icon_kind == "bounty"
			and sage.visible and not sage.disabled and sage.icon_kind == "xp", "campaign restores both summon controls")
		if xp_first:
			check(a.summon_xp_boss(), "summon sage before bounty")
		else:
			a._tick_optional_boss_cd(a.get_bounty_cd_duration())
		check(a.summon_bounty_boss(), "summon bounty")
		var bounty: Dictionary = a.enemies.back()
		if not xp_first:
			check(a.summon_xp_boss(), "summon sage after bounty")
		game._refresh_live_counters()
		var charge: String = " %d/%d" % [a.get_bounty_charges(), a.get_bounty_max_charges()]
		var normal: String = I18n.t("bounty_orb_name") + charge
		var cd: String = "%ds" % ceili(a.bounty_cd)
		if xp_first:
			check(game._boss_prog_fill_kind == "xp" and orb.pill_text == I18n.tf("bounty_escape_pill_fmt", [ceili(bounty.escape_timer)]) + charge, "sage keeps top slot; orb shows hidden escape")
			check(orb.center_text == cd and orb.corner_cd_text == "", "empty orb center still shows recharge")
		else:
			check(game._boss_prog_fill_kind == "bounty" and game.hud_boss_cast_badge.text == I18n.tf("bounty_escape_hud_fmt", [bounty.escape_timer]), "bounty keeps top timer when summoned first")
			check(orb.pill_text == normal and orb.center_text == "" and orb.corner_cd_text == cd, "visible timer leaves charge and corner cooldown intact")
		a._spawn_enemy({"id": "infernal", "boss": true})
		a._update_enemies(1.1)
		game._refresh_live_counters()
		check(game._boss_prog_fill_kind == "crimson" and orb.pill_text == I18n.tf("bounty_escape_pill_fmt", [ceili(bounty.escape_timer)]) + charge, "main boss takes top slot; orb tracks escape countdown")
		check(I18n.tf("bounty_escape_hud_fmt", [bounty.escape_timer]) in orb.tooltip_text and orb.cost_text == "%dG" % a.get_bounty_deposit(), "orb tooltip and deposit remain distinct")
		if xp_first:
			bounty.hp = 0.0
		else:
			bounty.escape_timer = 0.1
		a._update_enemies(0.2)
		game._refresh_live_counters()
		check(orb.pill_text == normal, "orb resets on kill or escape")

func lobby_and_narrow_layout() -> void:
	get_window().size = Vector2i(640, 360)
	game._show_lobby()
	await settle()
	var dock_bg: Control = game.lobby_layer.find_child("LobbyDockBg", true, false) as Control
	var launch_card: Control = game.lobby_layer.find_child("LobbyLaunchCard", true, false) as Control
	check(dock_bg != null and launch_card != null, "lobby bottom controls present")
	if dock_bg != null and launch_card != null:
		check(not dock_bg.get_global_rect().intersects(launch_card.get_global_rect()), "640x360 lobby dock clear of launch card: %s vs %s" % [dock_bg.get_global_rect(), launch_card.get_global_rect()])
		check(get_viewport().get_visible_rect().encloses(launch_card.get_global_rect()), "640x360 lobby launch card fits inside viewport: %s in %s" % [launch_card.get_global_rect(), get_viewport().get_visible_rect()])
	get_window().size = Vector2i(1280, 720)
	game._show_lobby()
	await settle()
	var launch_card_hd: Control = game.lobby_layer.find_child("LobbyLaunchCard", true, false) as Control
	check(launch_card_hd != null and get_viewport().get_visible_rect().encloses(launch_card_hd.get_global_rect()), "1280x720 lobby launch card fits inside viewport: %s in %s" % [launch_card_hd.get_global_rect() if launch_card_hd else Rect2(), get_viewport().get_visible_rect()])
	var hero_chip_hd: Control = game.lobby_layer.find_child("LobbyHeroChip", true, false) as Control
	check(hero_chip_hd != null and hero_chip_hd.get_global_rect().size.x >= 48.0, "1280x720 lobby hero chip does not collapse: %s" % [hero_chip_hd.get_global_rect() if hero_chip_hd else Rect2()])
	get_window().size = Vector2i(640, 360)
	game._show_lobby()
	await settle()
	for kc in [KEY_G, KEY_H, KEY_P, KEY_C, KEY_M]:
		tap_key(kc)
		await settle()
		check(game.modal_layer.get_child_count() > 0, "lobby shortcut opens modal: " + OS.get_keycode_string(kc))
		tap_key(KEY_ESCAPE)
		await settle()
		check(game.modal_layer.get_child_count() == 0, "Esc closes modal after " + OS.get_keycode_string(kc))
	game._enter_battle(0, false, false)
	await settle()
	var b_dock: Control = game.battle_layer.find_child("BattleBottomDock", true, false) as Control
	var b_pills: Control = game.battle_layer.find_child("BattleRightPills", true, false) as Control
	check(b_dock != null and b_pills != null, "battle bottom controls present")
	if b_dock != null and b_pills != null:
		var shield_r: Rect2 = game.hud_next_wave_btn.get_global_rect()
		var pills_r: Rect2 = b_pills.get_global_rect()
		check(not shield_r.intersects(pills_r), "640x360 battle wave orb clear of right pills: %s vs %s" % [shield_r, pills_r])
		check(not game.hud_quick_target.get_global_rect().intersects(pills_r), "640x360 quick target pill clear of right pills")
	# Run AA: Boss HUD trail, shield strip, boss-type fill, and in-world hp_trail checks
	a._spawn_enemy({"id": "infernal", "boss": true})
	var b0 := a.enemies[0]
	game._refresh_live_counters()
	await settle()
	check(a.grant_enemy_shield(b0, 0.05) > 0.0 and b0.shield_taps == 0, "grant real boss shield")
	game._refresh_live_counters()
	check(game.hud_boss_trail_prog != null and game.hud_boss_shield_bar != null and game.hud_boss_shield_bar.visible, "boss HUD trail bar & shield strip active")
	var strip: ColorRect = game.hud_boss_shield_bar
	var full: float = strip.get_parent().size.x - 8.0
	check(full > 0.0 and is_equal_approx(strip.size.x, full), "shield strip starts full")
	a._apply_damage_internal(b0, float(b0.shield) * 0.5, true, 0.0)
	game._refresh_live_counters()
	check(is_equal_approx(strip.size.x, full * 0.5), "shield strip tracks shield / max_shield")
	check(game.hud_boss_btn.text.begins_with("🛡%s " % game._fmt_compact_num(ceili(b0.shield))), "header shows remaining shield HP")
	check(I18n.tf("boss_bar_live_stat_fmt", [roundi(b0.armor), ceili(b0.shield)]) in game.hud_boss_btn.tooltip_text, "shield tooltip tracks damage")
	a._apply_damage_internal(b0, float(b0.shield), true, 0.0)
	game._refresh_live_counters()
	check(not strip.visible and not game.hud_boss_btn.text.contains("🛡"), "broken shield disappears")
	b0["shield_taps"] = 2
	game._refresh_live_counters()
	check(strip.visible and is_equal_approx(strip.size.x, full * 0.5) and game.hud_boss_btn.text.begins_with("🛡×2 "), "legacy shield taps remain readable")
	b0["hp"] = float(b0["max_hp"]) * 0.5
	game._refresh_live_counters()
	check(game.hud_boss_trail_prog.value > game.hud_boss_prog.value + 5.0, "boss HUD damage trail lags behind live HP")
	a._process(0.05)
	check(float(b0.get("hp_trail", 0.0)) > float(b0["hp"]) / maxf(1.0, float(b0["max_hp"])), "in-world boss hp_trail lags behind live HP")
	optional_boss_hud()
	# 640x360 WorldMapStrip cleared medallion stays clear of top ribbon
	game._show_lobby()
	await settle()
	var ws = game.lobby_layer.find_child("WorldMapStrip", true, false)
	check(ws != null, "WorldMapStrip node present")
	if ws != null:
		var badge_c: Vector2 = ws.get_cleared_badge_center(0)
		check(badge_c.y >= 64.0, "640x360 cleared medallion clear of top bar: y=%.1f" % badge_c.y)
		ws.hovered_tier = 1
		check(ws.hovered_tier == 1, "WorldMapStrip hover halo state tracks tier")

func _ready() -> void:
	if OS.get_environment("GREEN_CIRCLE_SCOUT_TEST") != "1":
		get_tree().quit(1)
		return
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	a = game.arena
	await settle()
	for sz in [Vector2i(1280,720), Vector2i(640,360)]:
		for tier in range(3):
			await camera(tier, sz)
	await field_menu()
	await lobby_and_narrow_layout()
	for id in ["archer","cannon"]:
		var t := a._get_tex(GameData.TOWERS[id].turret)
		check(t != null and t.get_size() == Vector2(96,96), "original aiming portrait loaded")
	var shapes: Dictionary = {}
	for id in GameData.TOWER_ORDER:
		var col: int = Arena.CROWN_COL[id]
		for br in GameData.TOWERS[id].branches:
			var row := Arena.crown_row(id, br.id)
			var img := Arena.ARMORY.get_image().get_region(Arena.armory_region(col,row))
			var h := img.get_data().hex_encode().sha256_text()
			shapes[h] = true
			check(row in [5, 6] and img.get_used_rect().size.x > 30, "specialization texture " + br.id)
	check(shapes.size() == 12, "all twelve specialization silhouettes differ")
	var squash: Vector2 = a._tower_action_pose(1)
	var rebound: Vector2 = a._tower_action_pose(0.69)
	check(squash.x > 1.0 and squash.y < 1.0 and rebound.x < 1.0 and rebound.y > 1.0, "compression plus rebound")
	check(a._tower_action_pose(0) == Vector2.ONE, "returns to neutral")
	print("feedback_view: ", checks, " checks; ", fail, " failures")
	get_window().close_requested.emit()
