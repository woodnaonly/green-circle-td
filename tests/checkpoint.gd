# Two separate Godot processes share one isolated test profile; see tests/scout.sh.
extends Node

var failures := 0
var game
var a: Arena

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)

func _tap(control: Control) -> void:
	var center := control.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = center
		event.global_position = center
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		get_viewport().push_input(event, true)

func _press(label: String) -> void:
	for button in game.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and not button.disabled and button.text.contains(label):
			_tap(button)
			return
	check(false, "No visible button: " + label)

func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func _ready() -> void:
	if OS.get_environment("GREEN_CIRCLE_SCOUT_TEST") != "1":
		push_error("Run via tests/scout.sh with isolated save data")
		get_tree().quit(1)
		return
	get_window().size = Vector2i(1280, 720)
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	a = game.arena
	await _settle()
	check(AudioManager.current_bgm_key == "lobby" and AudioManager.bgm_player.playing, "music on cold start")
	var resume := OS.get_cmdline_user_args().has("resume")
	if not resume:
		GameData.clear_battle_checkpoint()
		_press(I18n.t("start_campaign"))
		await _settle()
		check(game.battle_layer.visible and a.wave == 0, "enter Chapter 1")
		_tap(game.gate_row.get_child(1))
		_tap(game.hud_next_wave_btn)
		await _settle()
		print("launch: W", a.wave, " queue ", a.spawn_queue.size(), " souls ", a.run_souls)
		check(a.wave == 1 and a.in_wave and a.run_souls == 3, "W1 ward launch")
		_press("⚙")
		await _settle()
		check(a.battle_paused_by_modal, "pause")
		_press(I18n.tf("retreat_retry", [1]))
		await _settle()
		check(game.lobby_layer.visible and AudioManager.current_bgm_key == "lobby" and AudioManager.bgm_player.playing, "retreat to lobby")
		print("retreat: saved W", GameData.load_battle_checkpoint().wave)
	else:
		_press(I18n.t("resume_battle"))
		await _settle()
		check(game.battle_layer.visible and AudioManager.current_bgm_key == "battle" and AudioManager.bgm_player.playing, "resume")
		print("cold resume: W", a.wave, " next ", a.scout_next_wave().wave, " souls ", a.run_souls)
		check(a.wave == 0 and a.run_souls == 4 and not a.in_wave, "no wave skip, no lost souls")
		_tap(game.hud_next_wave_btn)
		check(a.wave == 1 and a.in_wave and a.spawn_queue.size() == a.plan_wave(1).size(), "retry W1")
		await _boundaries()
	print("checkpoint ", "resume" if resume else "retreat", ": ", failures, " failures")
	if resume:
		get_window().propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	else:
		get_window().close_requested.emit()
	await get_tree().create_timer(1.0, true, false, true).timeout
	push_error("Close request never completed")
	get_tree().quit(1)

# Controlled state checks, not a campaign clear. Use the same arena and real
# signed checkpoint files; combat is stepped explicitly for boundary cases.
func _boundaries() -> void:
	a.set_process(false)
	var gold := a.gold
	while not a.spawn_queue.is_empty():
		a._update_spawner(1)
	a.launch_next_wave()
	check(a.wave == 2 and a.gold > gold and a.retry_wave() == 1, "overlap retains first unresolved wave")
	check(a.build_tower(0, "archer"), "build during overlap")
	a.save_and_retreat()
	a.restore_battle(GameData.load_battle_checkpoint())
	check(a.wave == 0 and a.gold == gold and a.pads[0].tower_id == "", "no overlap reward or free tower on retry")
	a.wave = 9
	a.launch_next_wave()
	check(GameData.load_battle_checkpoint().wave == 9 and a.retry_wave() == 10, "W10 restart before boss")
	a.spawn_queue.clear()
	a._check_wave_or_overflow(0)
	var saved := GameData.load_battle_checkpoint()
	check(saved.wave == 10 and saved.pending_relics.size() == 3, "save three boss drops")
	game._clear_modals()
	a.restore_battle(saved)
	await _settle()
	check(a.battle_paused_by_modal and a._pending_relics == saved.pending_relics, "same three choices on reload")
	var first: String = saved.pending_relics[0].id
	_press(I18n.t("relic_inscribe_btn"))
	await _settle()
	check(not a.battle_paused_by_modal and a.relics_owned.get(first) == 1, "select first relic")
	a.apply_relic_choice(first)
	a.restore_battle(GameData.load_battle_checkpoint())
	check(a.relics_owned.get(first) == 1 and not a._relic_modal_open, "exactly one reward")
	var cw: int = GameData.CAMPAIGN_WAVES
	a.wave = cw - 1
	a.launch_next_wave()
	check(GameData.load_battle_checkpoint().wave == cw - 1, "W%d safe snapshot" % cw)
	var legacy := a.serialize_battle()
	legacy.erase("pending_relics")
	a.restore_battle(legacy)
	check(a.wave == cw - 1 and a.scout_next_wave().wave == cw, "legacy W%d still fightable" % cw)
	a.launch_next_wave()
	a._finish_battle("defeat")
	check(not GameData.is_chapter_unlocked(1), "losing W%d is not a clear" % cw)
	game._clear_modals()
	a.start_battle(0)
	a.wave = cw - 1
	a.launch_next_wave()
	a.spawn_queue.clear()
	a._check_wave_or_overflow(0)
	check(GameData.is_chapter_unlocked(1) and not GameData.has_battle_checkpoint(), "victory removes stale save")
	game._clear_modals()
	a.continue_endless()
	var endless := GameData.load_battle_checkpoint()
	check(endless.wave == cw and endless.endless_mode, "endless committed when chosen")
	a.start_battle(0, false, true)
	a.save_and_retreat()
	check(GameData.load_battle_checkpoint() == endless, "vault preserves campaign checkpoint")
	a.restore_battle(endless)
	check(a.scout_next_wave().wave == cw + 1, "resume endless W%d" % (cw + 1))
	print("controlled: overlap, relic choice, W%d boundaries, vault, endless; " % cw, failures, " failures")
