extends Node
# Isolated scene check: see art/HEROES.md. Use the real lobby and HUD, controlled combat fixtures.
var game
var a: Arena
var failures := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error(msg)

func frame() -> int:
	var moving: bool = a.hero.pos.distance_to(a.hero.target_pos) > 6.0
	return a._hero_frame(a.hero.id, 9, moving, a.hero.atk_anim_timer)

func tap(btn: Control) -> void:
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = btn.get_global_rect().get_center()
		ev.global_position = ev.position
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		ev.pressed = down
		get_viewport().push_input(ev, true)

func test_art(hid: String) -> void:
	var meta: Dictionary = GameData.HEROES[hid]
	var portrait := load(str(meta.portrait)) as Texture2D
	check(portrait.get_size() == Vector2(512, 512), hid + " portrait dimensions")
	var image := portrait.get_image()
	# Headless builds may only expose size; check authored PNG, not the dummy texture.
	if image == null or image.is_empty():
		image = Image.load_from_file(meta.portrait)
	var used := image.get_used_rect()
	check(used.size.x > 350 and used.size.y > 400, hid + " wasted portrait space")
	check(Rect2i(4, 4, 504, 504).encloses(used), hid + " cut portrait edge")
	var icon := game._make_icon_rect(portrait, Vector2(44, 42)) as TextureRect
	check(icon.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, hid + " portrait filter")
	icon.free()
	var preview := game._make_icon_rect(game._get_strip_icon(meta.anim), Vector2(56, 56)) as TextureRect
	check(preview.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, hid + " preview filter")
	preview.free()
	if hid == "blademaster":
		return
	var strip := load(str(meta.anim)) as Texture2D
	check(strip.get_size() == Vector2(1728, 192), hid + " strip dimensions")
	var art := strip.get_image()
	if art == null or art.is_empty():
		art = Image.load_from_file(meta.anim)
	var unique := {}
	var gutter := 192
	for i in 9:
		var cell := art.get_region(Rect2i(i * 192, 0, 192, 192))
		var box := cell.get_used_rect()
		gutter = mini(gutter, mini(mini(box.position.x, box.position.y), mini(192-box.end.x, 192-box.end.y)))
		check(box.size.x > 112 and box.size.y > 130, hid + " blank pose " + str(i))
		unique[hash(cell.get_data())] = true
	print(hid, " portrait ", used, " distinct poses ", unique.size(), " min gutter ", gutter)
	check(gutter >= 4 and unique.size() == 9, hid + " clipping or duplicate frame")

func test_cast(hid: String) -> void:
	GameData.selected_hero = hid
	game._enter_battle(0, false, false)
	a.auto_combat = false
	await get_tree().process_frame
	await get_tree().process_frame
	var seen := {}
	for i in 80:
		seen[frame()] = true
		a._update_hero(1.0/60)
	check(seen.keys() == [0, 1], hid + " idle")
	a.command_hero_move(a.hero.pos + Vector2(-170, 0))
	for i in 50:
		seen[frame()] = true
		a._update_hero(1.0/60)
	check(a.hero.facing == -1.0 and seen.has(2) and seen.has(3), hid + " run left")
	a._spawn_enemy({"id":"infernal", "boss":true})
	var enemy := a.enemies[0]
	enemy.pos = a.hero.pos + Vector2(110, 0)
	a._update_hero(1.0/60)
	seen[frame()] = true
	check(frame() == 4 and a.hero.facing == 1.0, hid + " attack right")
	check(not a.projectiles.is_empty() if hid == "archmage" else enemy.hex_timer > 0, hid + " projectile or hex")
	a._update_hero(0.14)
	seen[frame()] = true
	check(frame() == 5, hid + " recoil")
	var hp_before := float(enemy.hp)
	tap(game.hud_hero_btn)
	check(a.hero.ult_cd > 0 and enemy.hp < hp_before, hid + " HUD cast")
	check(a.serpent_wards.size() == (3 if hid == "shadow_hunter" else 0), hid + " wards")
	check(frame() == 6, hid + " cast should override attack recovery")
	var cast_frames: Array[int] = []
	for i in 101:
		var pose := frame()
		seen[pose] = true
		if pose >= 6 and (cast_frames.is_empty() or pose != cast_frames.back()):
			cast_frames.append(pose)
		if i == 15:
			var remaining := float(a.hero.ult_fx_timer)
			tap(game.hud_hero_btn)
			a.battle_paused_by_modal = true
			a._process(0.33)
			check(a.hero.ult_fx_timer == remaining and frame() == pose, hid + " cooldown/paused pose")
			a.battle_paused_by_modal = false
		a._update_hero(1.0/60)
	check(cast_frames == [6,7,8,6,7,8,6,7,8], hid + " cast phases")
	check(frame() < 6 and a.hero.ult_cd > 0, hid + " stuck in cast")
	check(seen.size() == 9, hid + " unreachable poses")
	print(hid, " seen ", seen.keys(), " pulses ", cast_frames, " cooldown ", a.hero.ult_cd)
	game._show_lobby()
	await get_tree().process_frame

func _ready() -> void:
	if OS.get_environment("GREEN_CIRCLE_SCOUT_TEST") != "1":
		push_error("Use a disposable XDG profile: art/HEROES.md")
		get_tree().quit(1)
		return
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	a = game.arena
	a.set_process(false)
	AudioManager.set_sfx_enabled(false)
	AudioManager.set_bgm_enabled(false)
	await get_tree().process_frame
	var other := game._make_icon_rect(game._get_strip_icon(GameData.ENEMIES.ghoul.sprite), Vector2(56, 56)) as TextureRect
	check(other.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE, "enemy filter changed")
	other.free()
	game._open_shrine_modal()
	await get_tree().process_frame
	var confirmed := false
	for button in game.modal_layer.find_children("*", "Button", true, false):
		if button.text == I18n.t("tab_heroes"):
			confirmed = button.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	check(confirmed, "hero tab filter")
	game._clear_modals()
	await get_tree().process_frame
	for hid in ["blademaster", "archmage", "shadow_hunter"]:
		test_art(hid)
		if hid != "blademaster":
			await test_cast(hid)
	print("hero-motion: ", failures, " failures")
	get_tree().quit(1 if failures else 0)
