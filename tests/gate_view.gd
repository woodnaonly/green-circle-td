extends Node
# This is a controlled scene check. Use a fresh XDG profile like tests/scout.sh.
var game
var a: Arena
var failures := 0
var checked := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error(msg)

func settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func tap(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = at
		ev.global_position = at
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		ev.pressed = down
		get_viewport().push_input(ev, true)

func touch(at: Vector2) -> void:
	for down in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.position = at
		ev.pressed = down
		get_viewport().push_input(ev, true)

func gate_button(gate: int) -> Button:
	for b in game.gate_row.get_children():
		if b is Button and b.get_meta("gate", -1) == gate:
			return b
	return null

func project_rect(r: Rect2) -> Rect2:
	return Rect2(a.world_to_screen(r.position), r.size * a.cam_zoom)

func fixture(tier: int, gate: int, initial_zoom: float, pick_pad: bool) -> void:
	game._enter_battle(tier, false, false)
	await settle()
	for plan_wave in range(30):
		a.wave = plan_wave
		if a.scout_next_wave().gates.has(gate):
			break
	a.cam_zoom = initial_zoom
	a.cam_center = Vector2(0.0, 280.0)
	a._clamp_camera()
	a.run_souls = 2
	game._refresh_battle_hud()
	await settle()
	var btn := gate_button(gate)
	check(btn != null and btn.is_visible_in_tree(), "gate control not visible")
	if btn == null:
		return
	var old_souls := a.run_souls
	var old_gold := a.gold
	var clear: Rect2 = game.frost_gate_clear_view()
	var bounds := a.frost_gate_view_bounds(gate)
	tap(btn)
	await settle()
	var after := project_rect(bounds)
	check(a.frost_gate == gate and a.run_souls == old_souls and a.gold == old_gold, "arming must not charge")
	# At the existing zoom floor, the outer 20-world-unit buffer can
	# extend past our 10-unit gutter. The pads and road must still fit.
	var buffer := 0.15 if initial_zoom > a.get_min_zoom() + 0.001 else 8.0
	check(a.cam_zoom <= initial_zoom + 0.001 and clear.grow(buffer).encloses(after),
		"local route not clear " + str([tier, gate, after, clear]))
	var margin := float(game.scout_panel.get_global_rect().position.y) - after.end.y
	check(margin + buffer >= 10.0, "route overlaps forecast")
	check(clear.has_point(a.world_to_screen(a.loops[gate][0])), "entrance not clear")
	var at := a.cam_center
	var zoom := a.cam_zoom
	tap(btn)
	await settle()
	check(a.frost_gate == -1 and a.run_souls == old_souls and a.cam_center.is_equal_approx(at), "cancel should neither charge nor move")
	tap(btn)
	await settle()
	check(a.cam_center.is_equal_approx(at) and is_equal_approx(a.cam_zoom, zoom), "rearm should not drift or magnify")
	var idx := -1
	var rightness := -1.0
	for i in range(a.pads.size()):
		var point: Vector2 = a.pads[i].pos
		if bounds.has_point(point) and point.y >= bounds.get_center().y and point.x > rightness:
			idx = i
			rightness = point.x
		if bounds.has_point(point):
			check(a.world_to_screen(point).y + 14.0 < game.scout_panel.get_global_rect().position.y,
				"lower pad hit center too close to the forecast")
	if pick_pad:
		check(idx >= 0, "no lower pad")
		if idx >= 0:
			touch(a.world_to_screen(a.pads[idx].pos))
			await settle()
			check(game._active_pad_dialog_idx == idx, "old HUD intercepts lower pad")
			game._clear_modals()
			await settle()
	else:
		var wheel := InputEventMouseButton.new()
		wheel.position = clear.get_center()
		wheel.global_position = wheel.position
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		get_viewport().push_input(wheel, true)
		await settle()
		check(a.cam_zoom > zoom and a.frost_gate == gate, "manual zoom must still work")
		var pan_start := a.cam_center
		var touch_at := clear.get_center()
		var down := InputEventScreenTouch.new()
		down.position = touch_at
		down.pressed = true
		get_viewport().push_input(down, true)
		var drag := InputEventScreenDrag.new()
		drag.position = touch_at - Vector2(0.0, 56.0)
		drag.relative = drag.position - touch_at
		get_viewport().push_input(drag, true)
		var up := InputEventScreenTouch.new()
		up.position = drag.position
		get_viewport().push_input(up, true)
		await settle()
		check(a.cam_center.distance_to(pan_start) > 1.0 and a.frost_gate == gate, "manual touch pan must still work")
		var prior_wave := a.wave
		# The real browser route covers tapping Next Wave. Emit its handler
		# here to isolate the cost from mixed synthetic pointer focus.
		game.hud_next_wave_btn.pressed.emit()
		check(a.frost_gate == -1 and a.run_souls == old_souls - 1 and a._frost_portal == gate,
			"launch must charge once on plan " + str([prior_wave, a.wave, a.frost_gate, a.run_souls, a._frost_portal]))
	print("gate-view ", get_window().size, " ", I18n.lang, " chapter ", tier + 1, " entrance ", gate,
		" zoom ", "%.3f" % a.cam_zoom, " map forecast gap ", "%.2f" % margin, " lower pad ", idx)
	checked += 1

func _ready() -> void:
	if OS.get_environment("GREEN_CIRCLE_SCOUT_TEST") != "1":
		get_tree().quit(1)
		return
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	a = game.arena
	for res in [Vector2i(1280, 720), Vector2i(800, 360), Vector2i(640, 360)]:
		get_window().size = res
		for lang in ["zh_cn", "en", "zh_tw"]:
			I18n.set_lang(lang)
			await settle()
			for tier in range(3):
				for gate in range(tier + 1):
					await fixture(tier, gate, 2.0 if gate == 1 else 0.88, true)
	await fixture(0, 0, 0.70, false)
	print("gate-view ", checked, " scenarios, ", failures, " failures")
	get_window().close_requested.emit()
