# Isolated profile via tests/scout.sh. Run the main scene normally first.
extends Node

var game
var a: Arena
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func tap(control: Control) -> void:
	var center := control.get_global_rect().get_center()
	check(get_viewport().get_visible_rect().has_point(center), "off-screen tap")
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = center
		event.global_position = center
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		get_viewport().push_input(event, true)

func press(label: String) -> void:
	for b in game.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.text.contains(label):
			tap(b)
			return
	check(false, "no button " + label)

func touch_pad(index: int) -> void:
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = a.world_to_screen(a.pads[index].pos)
		event.pressed = down
		get_viewport().push_input(event, true)
	await settle()
	check(game._active_pad_dialog_idx == index, "open pad %d" % index)

func build(index: int, id: String) -> void:
	await touch_pad(index)
	for label in game.modal_layer.find_children("*", "Label", true, false):
		if label.text == I18n.pick(GameData.TOWERS[id], "name"):
			tap(label)
			break
	await settle()
	check(a.pads[index].tower_id == id, "build " + id)

func _ready() -> void:
	if OS.get_environment("GREEN_CIRCLE_SCOUT_TEST") != "1":
		push_error("Use tests/scout.sh")
		get_tree().quit(1)
		return
	get_window().size = Vector2i(1280, 720)
	I18n.set_lang("zh_cn")
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	a = game.arena
	await settle()
	press(I18n.t("start_campaign"))
	await settle()
	check(game.battle_layer.visible and a.wave == 0, "campaign")
	await build(0, "archer")
	await build(2, "archer")
	await build(4, "archer")
	check(a.gold == int(GameData.CHAPTERS[0].start_gold) - 255, "3 archers for 255G")
	await touch_pad(0)
	press(I18n.t("prio_weak"))
	await settle()
	check(a.pads[0].prio == "weak", "plan cleanup tower")
	press(I18n.t("close"))
	await settle()
	tap(game.hud_auto_combat_btn)
	tap(game.hud_next_wave_btn)
	check(a.in_wave and a.wave == 1 and not a.auto_combat, "W1 manual")
	for i in 60:
		await get_tree().process_frame
		if a.enemies.size() >= 3:
			break
	await touch_pad(0)
	check(game._pad_focus_lbl != null and game._pad_focus_lbl.text.contains("%"), "live HP preview")
	if game._pad_focus_lbl != null:
		print("W1 cleanup: ", game._pad_focus_lbl.text)
	press(I18n.t("prio_strong"))
	await settle()
	check(a.pads[0].prio == "strong", "switch while fighting")
	if game._pad_focus_lbl != null:
		print("W1 highest: ", game._pad_focus_lbl.text)
	press(I18n.t("close"))
	await settle()
	tap(game.hud_blizzard_orb)
	check(a.skill_cds.blizzard > 0, "manual Blizzard")
	tap(game.hud_auto_combat_btn)
	tap(game.hud_speed_btn)
	tap(game.hud_speed_btn)
	for i in 900:
		await get_tree().process_frame
		if not a.in_wave or a.wave != 1:
			break
	print("live: W", a.wave, ", speed ", a.game_speed, ", queue ", a.spawn_queue.size(), ", alive ", a.enemies.size(), ", gold ", a.gold, ", archer damage ", a.damage_stats.archer)
	check(a.wave == 1 and not a.in_wave and a.enemies.is_empty() and a.damage_stats.archer > 0, "W1 clear")
	if not failures and OS.get_cmdline_user_args().has("route"):
		await campaign_route()
	if not failures:
		await boundaries()
	if not failures:
		await quick_orders()
	print("targeting: ", failures, " failures")
	get_window().close_requested.emit()

func boundaries() -> void:
	await settle()
	# Controlled fixtures reuse the real scene and signed saves, but step
	# single shots explicitly so a moving wave cannot change the comparison.
	a.set_process(false)
	# Random starter gems can extend reach or add a second arrow. Baseline
	# only these controlled checks; the live route uses the full inventory.
	GemSystem.presets[GemSystem.active_preset] = {}
	a.start_battle(0)
	check(a.build_tower(0, "archer"), "archer fixture")
	var p := a.pads[0]
	a.choose_branch(0, "multishot")
	for id in ["grunt", "infernal", "knight", "ghoul", "gargoyle", "troll", "gargoyle"]:
		a._spawn_enemy({"id":id})
	for i in a.enemies.size():
		a.enemies[i].hp = [200, 180, 240, 5, 25, 0, 1][i]
		a.enemies[i].dist = [220, 120, 130, 100, 50, 800, 900][i]
	a.enemies[6].pos = p.pos + Vector2.RIGHT * 276.0
	var expected := {"first":[0,2,1], "boss":[1,4,0], "strong":[2,0,1], "weak":[3,4,1], "air":[4,0,2]}
	var reports := 0
	for win in [Vector2i(1280,720), Vector2i(800,360)]:
		get_window().size = win
		await settle()
		for lang in ["zh_cn", "zh_tw", "en"]:
			I18n.set_lang(lang)
			await settle()
			await touch_pad(0)
			for mode in expected:
				press(I18n.t("prio_" + mode))
				await settle()
				var lead: Dictionary = a.enemies[expected[mode][0]]
				check(p.prio == mode and a.tower_focus(0) == lead, "focus " + mode)
				var preview: Label = game._pad_focus_lbl
				check(preview.text.contains(I18n.pick(GameData.ENEMIES[lead.id], "name")), "caption " + mode)
				for b in game.modal_layer.find_children("*", "Button", true, false):
					check(a.get_global_rect().encloses(b.get_global_rect()), "offscreen " + b.text)
					check(b.size.y >= 48, "button height")
					if b.text.trim_prefix("✓ ") == I18n.t("prio_" + mode):
						check(b.text.begins_with("✓ "), "selected check " + mode)
				a.projectiles.clear()
				a._update_towers(1.0)
				var ids := a.projectiles.map(func(shot): return shot.target_uid)
				var wanted: Array = expected[mode].map(func(idx): return a.enemies[idx].uid)
				check(ids == wanted, "actual volley " + mode + " " + str(ids))
				reports += 1
			press(I18n.t("close"))
			await settle()
	print("controlled: ", reports, " GUI orders and exact 3-hit volleys across 3 locales and 2 windows")
	GameData.save_battle_checkpoint(a.serialize_battle())
	var saved := GameData.load_battle_checkpoint()
	a.restore_battle(saved)
	check(a.pads[0].prio == "air", "signed air order")
	a._spawn_enemy({"id":"grunt"})
	check(a.tower_focus(0) == a.enemies[0], "air fallback to ground")
	a.pads[0].ice_seal_hp = 1
	check(a.tower_focus(0).is_empty(), "sealed tower has no target")
	saved.pads[0].erase("prio")
	a.restore_battle(saved)
	check(a.pads[0].prio == "first", "legacy default")
	a.choose_branch(0, "sniper")
	a._spawn_enemy({"id":"ghoul"})
	p = a.pads[0]
	a.enemies[0].pos = p.pos + Vector2.RIGHT * 340.0
	a._update_towers(1.0)
	check(a.projectiles.size() == 1 and p.cd > 0, "340 VIP sniper shot, no dry cooldown")
	print("controlled: VIP sniper range ", a.get_pad_tower_stats(0).range, ", distance 340, shots ", a.projectiles.size())
	a.projectiles.clear()
	a.enemies[0].pos = p.pos + Vector2.DOWN * 365.0
	a._update_towers(1.0)
	check(a.projectiles.is_empty() and a.tower_focus(0).is_empty(), "365 outside")
	a.relics_owned.eagle_lens = 1
	a._update_towers(1.0)
	check(a.projectiles.size() == 1, "eagle lens extends reach")
	a.start_battle(0)
	check(a.build_tower(0, "cannon"), "ground fixture")
	a.set_tower_prio(0, "air")
	a._spawn_enemy({"id":"gargoyle"})
	a._update_towers(1.0)
	check(a.projectiles.is_empty() and a.pads[0].prio == "first", "only air in cannon range")
	await touch_pad(0)
	check(game._pad_focus_lbl.text.contains(I18n.t("prio_ground")), "ground-only indicator")
	for b in game.modal_layer.find_children("*", "Button", true, false):
		check(not b.text.contains(I18n.t("prio_air")), "no false cannon order")
	press(I18n.t("close"))
	await settle()
	a.start_battle(0)
	check(a.build_tower(0, "lightning"), "conduit fixture")
	a.choose_branch(0, "thunder_orb")
	check(a.pads[0].prio == "boss", "visible conduit default")
	a.set_tower_prio(0, "first")
	for id in ["ghoul", "grunt", "troll", "infernal"]:
		a._spawn_enemy({"id":id})
	a._update_towers(1.0)
	check(a.enemies[0].shock_timer > 0 and a.enemies[1].shock_timer > 0 and a.enemies[2].shock_timer > 0 and a.enemies[3].shock_timer == 0, "no hidden boss override; stable ties")
	for mid in ["lunar_temple", "storm_shrine", "wither_altar"]:
		a.start_battle(0)
		var info: Dictionary = GameData.MYTHIC_TOWERS[mid]
		check(a.build_tower(0, info.p1), "mythic fixture")
		p = a.pads[0]
		p.mythic_id = mid
		p.p1 = info.p1
		p.p2 = info.p2
		a._spawn_enemy({"id":"infernal"})
		a.enemies[0].pos = p.pos + Vector2.DOWN * (a.get_pad_tower_stats(0).range - 1)
		a._update_towers(1.0)
		check(a.enemies[0].hp < a.enemies[0].max_hp, "actual VIP hit " + mid)

# Controlled resource/level setup, normal HUD button events. Keep these
# separate from campaign_route, which never edits gold or progression.
func quick_orders() -> void:
	var reports := 0
	for i in GameData.TOWER_ORDER.size():
		var id: String = GameData.TOWER_ORDER[i]
		var tower: Dictionary = GameData.TOWERS[id]
		for path in 2:
			get_window().size = Vector2i(800,450) if path else Vector2i(800,360)
			await settle()
			I18n.set_lang(["zh_cn", "zh_tw", "en"][i % 3])
			await settle()
			a.start_battle(0)
			check(a.build_tower(0, id), "quick fixture " + id)
			a.gold = tower.up_cost[0] + tower.up_cost[1] + tower.up_cost[2]
			a.hammers = 1
			await settle()
			for level in range(1, 4):
				var price := int(tower.up_cost[level - 1])
				check(a.quick_pad == 0 and game.hud_quick_label.text == "%dG" % price, "quoted cost")
				check(game.hud_quick_target.text.contains("Lv.%d" % (level + 1)), "quoted level")
				check(not game.hud_quick_target.get_global_rect().intersects(game.scout_panel.get_global_rect()), "readable scout")
				var before := a.gold
				tap(game.hud_quick_btn)
				await settle()
				check(a.gold == before - price and a.pads[0].level == level + 1, "charged exactly once")
			check(a.pads[0].branch == "" and game._active_pad_dialog_idx == 0, "no auto-specialization")
			press(I18n.t("close"))
			await settle()
			check(a.gold == 0 and game.hud_quick_label.text == I18n.t("quick_path"), "free reopen")
			check(not a.upgrade_tower(0, true) and a.hammers == 1, "cannot skip path via hammer")
			if i == 0:
				GameData.save_battle_checkpoint(a.serialize_battle())
				a.restore_battle(GameData.load_battle_checkpoint())
				await settle()
			tap(game.hud_quick_btn)
			await settle()
			var branches: Array = game.modal_layer.find_children("*", "Button", true, false).filter(func(b): return b.text == I18n.t("confirm"))
			check(branches.size() == 2 and a.gold == 0, "both alternatives on reopen")
			if branches.size() != 2:
				return
			tap(branches[path])
			await settle()
			check(a.pads[0].branch == tower.branches[path].id and a.gold == 0, "own path")
			press(I18n.t("close"))
			await settle()
			check(a.quick_pad == -1 and game.hud_quick_btn.disabled, "unaffordable upgrade")
			a.gold = tower.up_cost[3]
			await settle()
			tap(game.hud_quick_btn)
			await settle()
			check(a.gold == 0 and a.pads[0].level == 5 and game.hud_quick_btn.disabled, "Lv.5 after choice")
			a.endless_mode = true
			a.gold = a.star_break_cost(0)
			await settle()
			check(game.hud_quick_target.text.contains("★+1"), "breakthrough offer")
			tap(game.hud_quick_btn)
			await settle()
			check(a.gold == 0 and a.pads[0].star_lv == 1, "breakthrough paid once")
			reports += 1
	# A 140G Lv.3 offer becomes a 280G Lv.4 offer while the player holds
	# the button. Never silently redirect that click to a more costly tower.
	a.start_battle(0)
	a.gold = 1000
	check(a.build_tower(0, "archer") and a.build_tower(1, "archer"), "crossing fixture")
	check(a.upgrade_tower(0) and a.upgrade_tower(0) and a.upgrade_tower(1), "crossing setup")
	a.gold = 279
	await settle()
	var held := a.quick_upgrade_offer()
	check(held.pad == 1 and held.cost == 140, "affordable winner")
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = game.hud_quick_btn.get_global_rect().get_center()
		e.global_position = e.position
		e.pressed = down
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		get_viewport().push_input(e, true)
		if down:
			a.gold = 280
			await settle()
	check(game.toast_label.text == I18n.t("quick_change"), "reject stale HUD release")
	check(a.quick_pad == 0 and not a.quick_upgrade_cheapest(held) and a.gold == 280, "reject stale order")
	I18n.set_lang("en")
	await settle()
	for id in GameData.MYTHIC_TOWERS:
		a.start_battle(0)
		var t: Dictionary = GameData.MYTHIC_TOWERS[id]
		check(a.build_tower(0, t.p1), "mythic label fixture")
		a.endless_mode = true
		a.pads[0].mythic_id = id
		a.pads[0].star_lv = 19
		a.gold = a.star_break_cost(0)
		await settle()
		var label: Label = game.hud_quick_target
		var sz := label.get_theme_font_size("font_size")
		var width := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		check(width <= 148 and label.text.ends_with("★+20"), "mythic caption fits " + label.text)
	print("controlled: ", reports, " quick Lv.4 paths, signed restore, stale quote and endless upgrades")

# Optional long route: an uninterrupted new campaign through the first
# relic choice and the first flying wave. No state edits, no combat stepping.
func campaign_route() -> void:
	for w in range(2, 8):
		if failures:
			return
		for idx in [0, 2, 4]:
			if a.gold < a.get_upgrade_cost(idx) or a.pads[idx].level >= 5:
				continue
			await touch_pad(idx)
			var lv: int = a.pads[idx].level
			press(I18n.tf("upgrade_to_fmt", [lv + 1, a.get_upgrade_cost(idx)]))
			await settle()
			check(a.pads[idx].level == lv + 1, "upgrade")
			if a.pads[idx].level == 4:
				var branches = game.modal_layer.find_children("*", "Button", true, false).filter(func(b): return b.text == I18n.t("confirm"))
				check(branches.size() == 2, "specialization choice")
				if branches.size() == 2:
					tap(branches[0 if idx == 0 else 1])
					await settle()
			var mode := "boss" if idx == 0 else "weak"
			press(I18n.t("prio_" + mode))
			await settle()
			press(I18n.t("close"))
			await settle()
		if w == 7:
			await touch_pad(0)
			press(I18n.t("prio_air"))
			await settle()
			press(I18n.t("close"))
			await settle()
		tap(game.hud_next_wave_btn)
		check(a.in_wave and a.wave == w, "launch W%d" % w)
		var seen_air := false
		for i in 2400:
			await get_tree().process_frame
			if not a.in_wave or a.wave != w:
				break
			if w == 7 and not seen_air and a.enemies.any(func(en): return en.flying and en.hp > 0):
				await touch_pad(0)
				if game._pad_focus_lbl != null:
					print("W7 Air First: ", game._pad_focus_lbl.text)
					seen_air = game._pad_focus_lbl.text.contains(I18n.pick(GameData.ENEMIES.gargoyle, "name"))
				press(I18n.t("close"))
				await settle()
		if w == 5 and not a.in_wave:
			await settle()
			press(I18n.t("relic_inscribe_btn"))
			await settle()
			check(a.relics_owned.size() == 1, "boss relic")
		if w == 7:
			check(seen_air, "actual airborne target")
		print("live: W", a.wave, ", queue ", a.spawn_queue.size(), ", alive ", a.enemies.size(), ", gold ", a.gold, ", archer damage ", a.damage_stats.archer, ", levels ", [a.pads[0].level, a.pads[2].level, a.pads[4].level])
		check(a.wave == w and not a.in_wave and a.enemies.is_empty(), "W%d clear" % w)
