class_name InfoPopover
extends PanelContainer

# Touch-friendly tap / long-press tactical info popover.
# Automatically avoids viewport edges and safe-area cutouts, and dismisses on
# outside tap, Escape key, or tapping the same anchor control again.

const UITheme = preload("res://scripts/ui_theme.gd")
const _LayoutConstants = preload("res://scripts/ui/layout_constants.gd")

signal popover_opened(target: Control)
signal popover_closed()

const POPOVER_GAP: float = 8.0
const MAX_WIDTH: float = 340.0
const MIN_WIDTH: float = 216.0
const DISMISS_GUARD_MS: int = 80
const SAME_TARGET_REOPEN_GUARD_MS: int = 350
const LONG_PRESS_DRAG_LIMIT_PX: float = 16.0

var _title_lbl: Label
var _sep_line: ColorRect
var _body_lbl: Label
var _hint_lbl: Label

var _anchor_target: Control = null
var _last_anchor_rect: Rect2 = Rect2()
var _last_viewport_rect: Rect2 = Rect2()
var _last_safe_insets: Dictionary = {}

var _opened_msec: int = 0
var _last_dismissed_target: Control = null
var _dismissed_msec: int = 0
var _fade_tween: Tween = null

# Optional long-press tracking state (only runs _process while a finger/button is held).
var _press_target: Control = null
var _press_origin: Vector2 = Vector2.ZERO
var _press_elapsed: float = 0.0
var _press_threshold: float = 0.42
var _press_title_cb: Callable = Callable()
var _press_body_cb: Callable = Callable()
var _press_insets_cb: Callable = Callable()


func _init() -> void:
	name = "InfoPopover"
	visible = false
	z_index = 120
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.OBSIDIAN_DEEP, UITheme.GOLD_RIM, 12, 2, 14, 10, 14))

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 6)
	add_child(vb)

	_title_lbl = Label.new()
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_size_override("font_size", UITheme.FS_BODY)
	_title_lbl.add_theme_color_override("font_color", UITheme.LOOT_TEXT)
	_title_lbl.add_theme_color_override("font_outline_color", UITheme.OUTLINE_DARK)
	_title_lbl.add_theme_constant_override("outline_size", 2)
	vb.add_child(_title_lbl)

	_sep_line = ColorRect.new()
	_sep_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sep_line.custom_minimum_size = Vector2(0.0, 1.0)
	_sep_line.color = UITheme.GOLD_HAIRLINE
	vb.add_child(_sep_line)

	_body_lbl = Label.new()
	_body_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	_body_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	_body_lbl.add_theme_color_override("font_outline_color", UITheme.OUTLINE_DARK)
	_body_lbl.add_theme_constant_override("outline_size", 1)
	vb.add_child(_body_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	_hint_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	vb.add_child(_hint_lbl)

	set_process(false)
	set_process_input(false)


func _ready() -> void:
	set_process(false)
	set_process_input(visible)


func is_showing_for(target: Control) -> bool:
	return visible and target != null and _anchor_target == target


func show_for_control(
	target: Control,
	title: String,
	body: String,
	viewport_rect: Rect2,
	safe_insets: Dictionary = {},
	toggle_if_same: bool = true
) -> void:
	if target == null or not is_instance_valid(target):
		return

	var now_ms: int = Time.get_ticks_msec()
	if toggle_if_same:
		if visible and _anchor_target == target:
			hide_popover()
			return
		if not visible and _last_dismissed_target == target and (now_ms - _dismissed_msec) <= SAME_TARGET_REOPEN_GUARD_MS:
			_last_dismissed_target = null
			return

	_anchor_target = target
	_last_dismissed_target = null
	var anchor_rect: Rect2 = target.get_global_rect()
	_present_at_rect(anchor_rect, title, body, viewport_rect, safe_insets)
	popover_opened.emit(target)


func show_at_rect(
	anchor_rect: Rect2,
	title: String,
	body: String,
	viewport_rect: Rect2,
	safe_insets: Dictionary = {}
) -> void:
	_anchor_target = null
	_last_dismissed_target = null
	_present_at_rect(anchor_rect, title, body, viewport_rect, safe_insets)
	popover_opened.emit(null)


func hide_popover() -> void:
	if not visible:
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
	visible = false
	modulate.a = 1.0
	_anchor_target = null
	set_process_input(false)
	popover_closed.emit()


func attach_tap(
	target: Control,
	title_provider: Callable,
	body_provider: Callable,
	insets_provider: Callable = Callable()
) -> void:
	if target == null or not is_instance_valid(target):
		return
	if target is BaseButton:
		(target as BaseButton).pressed.connect(func () -> void:
			_show_from_providers(target, title_provider, body_provider, insets_provider)
		)
	else:
		if target.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			target.mouse_filter = Control.MOUSE_FILTER_STOP
		target.gui_input.connect(func (event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				_show_from_providers(target, title_provider, body_provider, insets_provider)
				target.accept_event()
		)


func attach_long_press(
	target: Control,
	title_provider: Callable,
	body_provider: Callable,
	hold_sec: float = 0.42,
	insets_provider: Callable = Callable()
) -> void:
	if target == null or not is_instance_valid(target):
		return
	if target.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		target.mouse_filter = Control.MOUSE_FILTER_PASS
	target.gui_input.connect(func (event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := event as InputEventMouseButton
			if mb.pressed:
				_begin_long_press(target, mb.global_position, hold_sec, title_provider, body_provider, insets_provider)
			else:
				_cancel_long_press(target)
		elif event is InputEventMouseMotion and _press_target == target:
			if (event as InputEventMouseMotion).global_position.distance_to(_press_origin) > LONG_PRESS_DRAG_LIMIT_PX:
				_cancel_long_press(target)
		elif event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed:
				_begin_long_press(target, st.position, hold_sec, title_provider, body_provider, insets_provider)
			else:
				_cancel_long_press(target)
		elif event is InputEventScreenDrag and _press_target == target:
			if (event as InputEventScreenDrag).position.distance_to(_press_origin) > LONG_PRESS_DRAG_LIMIT_PX:
				_cancel_long_press(target)
	)


func _begin_long_press(
	target: Control,
	origin: Vector2,
	hold_sec: float,
	title_cb: Callable,
	body_cb: Callable,
	insets_cb: Callable
) -> void:
	_press_target = target
	_press_origin = origin
	_press_elapsed = 0.0
	_press_threshold = maxf(0.18, hold_sec)
	_press_title_cb = title_cb
	_press_body_cb = body_cb
	_press_insets_cb = insets_cb
	set_process(true)


func _cancel_long_press(target: Control = null) -> void:
	if target != null and _press_target != target:
		return
	_press_target = null
	_press_elapsed = 0.0
	set_process(false)


func _process(delta: float) -> void:
	if _press_target == null or not is_instance_valid(_press_target) or not _press_target.is_visible_in_tree():
		_cancel_long_press()
		return
	_press_elapsed += delta
	if _press_elapsed >= _press_threshold:
		var t: Control = _press_target
		var t_cb: Callable = _press_title_cb
		var b_cb: Callable = _press_body_cb
		var i_cb: Callable = _press_insets_cb
		_cancel_long_press()
		_show_from_providers(t, t_cb, b_cb, i_cb)


func _show_from_providers(target: Control, title_cb: Callable, body_cb: Callable, insets_cb: Callable) -> void:
	if target == null or not is_instance_valid(target):
		return
	var title_txt: String = str(title_cb.call()) if title_cb.is_valid() else ""
	var body_txt: String = str(body_cb.call()) if body_cb.is_valid() else ""
	if title_txt == "" and body_txt == "":
		return
	var vp_rect: Rect2 = get_viewport_rect() if is_inside_tree() else Rect2(Vector2.ZERO, Vector2(1280.0, 720.0))
	var insets: Dictionary = {}
	if insets_cb.is_valid():
		var res: Variant = insets_cb.call()
		if typeof(res) == TYPE_DICTIONARY:
			insets = res
	else:
		insets = _LayoutConstants.get_safe_insets(vp_rect.size)
	show_for_control(target, title_txt, body_txt, vp_rect, insets, true)


func _present_at_rect(
	anchor_rect: Rect2,
	title: String,
	body: String,
	viewport_rect: Rect2,
	safe_insets: Dictionary
) -> void:
	_last_anchor_rect = anchor_rect
	_last_viewport_rect = viewport_rect
	_last_safe_insets = safe_insets.duplicate()

	var clean_title: String = title.strip_edges()
	var clean_body: String = body.strip_edges()
	_title_lbl.text = clean_title
	_title_lbl.visible = clean_title != ""
	_sep_line.visible = clean_title != "" and clean_body != ""
	_body_lbl.text = clean_body
	_body_lbl.visible = clean_body != ""

	var hint_txt: String = ""
	if is_inside_tree():
		var i18n_node: Node = get_node_or_null("/root/I18n")
		if i18n_node != null and i18n_node.has_method("t"):
			hint_txt = str(i18n_node.call("t", "popover_tap_close_hint"))
	_hint_lbl.text = hint_txt
	_hint_lbl.visible = hint_txt != ""

	_layout_and_position()

	visible = true
	_opened_msec = Time.get_ticks_msec()
	set_process_input(true)

	if is_inside_tree():
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()
		modulate.a = 0.0
		_fade_tween = create_tween()
		_fade_tween.tween_property(self, "modulate:a", 1.0, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		call_deferred("_reposition_current")
	else:
		modulate.a = 1.0


func _layout_and_position() -> void:
	var safe_rect: Rect2 = _LayoutConstants.get_safe_rect(_last_viewport_rect, _last_safe_insets)
	var avail_w: float = maxf(160.0, safe_rect.size.x - 8.0)
	var max_w: float = minf(MAX_WIDTH, avail_w)
	var min_w: float = minf(MIN_WIDTH, max_w)
	var max_h: float = maxf(80.0, safe_rect.size.y - 8.0)

	# Constrain label widths so wrapped text calculates a predictable height.
	var inner_w: float = maxf(120.0, max_w - 28.0)
	_title_lbl.custom_minimum_size = Vector2(inner_w, 0.0) if _title_lbl.visible else Vector2.ZERO
	_body_lbl.custom_minimum_size = Vector2(inner_w, 0.0) if _body_lbl.visible else Vector2.ZERO

	custom_minimum_size = Vector2(min_w, 0.0)
	size = Vector2(max_w, 0.0)
	reset_size()

	var min_sz: Vector2 = get_combined_minimum_size()
	var pop_w: float = clampf(maxf(min_w, min_sz.x), min_w, max_w)
	var pop_h: float = clampf(maxf(min_sz.y, size.y), 48.0, max_h)
	size = Vector2(pop_w, pop_h)

	var pos: Vector2 = compute_popover_position(
		_last_anchor_rect,
		size,
		_last_viewport_rect,
		_last_safe_insets,
		POPOVER_GAP
	)
	if is_inside_tree():
		global_position = pos
	else:
		position = pos


func _reposition_current() -> void:
	if not visible:
		return
	if _anchor_target != null and is_instance_valid(_anchor_target):
		_last_anchor_rect = _anchor_target.get_global_rect()
	_layout_and_position()


static func compute_popover_position(
	anchor_rect: Rect2,
	popover_size: Vector2,
	viewport_rect: Rect2,
	safe_insets: Dictionary = {},
	gap: float = POPOVER_GAP
) -> Vector2:
	var safe_rect: Rect2 = _LayoutConstants.get_safe_rect(viewport_rect, safe_insets)
	var min_x: float = safe_rect.position.x
	var max_x: float = maxf(min_x, safe_rect.end.x - popover_size.x)
	var min_y: float = safe_rect.position.y
	var max_y: float = maxf(min_y, safe_rect.end.y - popover_size.y)

	var desired_x: float = anchor_rect.get_center().x - popover_size.x * 0.5
	var x: float = clampf(desired_x, min_x, max_x)

	var below_y: float = anchor_rect.end.y + gap
	var above_y: float = anchor_rect.position.y - gap - popover_size.y
	var y: float
	if below_y + popover_size.y <= safe_rect.end.y:
		y = maxf(min_y, below_y)
	elif above_y >= safe_rect.position.y:
		y = minf(max_y, above_y)
	else:
		var space_below: float = safe_rect.end.y - anchor_rect.end.y
		var space_above: float = anchor_rect.position.y - safe_rect.position.y
		y = clampf(below_y if space_below >= space_above else above_y, min_y, max_y)

	return Vector2(round(x), round(y))


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and ke.keycode == KEY_ESCAPE:
			hide_popover()
			if is_inside_tree():
				get_viewport().set_input_as_handled()
			return

	var pressed_pos: Vector2 = Vector2(-1.0, -1.0)
	var is_tap_press: bool = false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			is_tap_press = true
			pressed_pos = mb.global_position
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			is_tap_press = true
			pressed_pos = st.position

	if not is_tap_press:
		return
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _opened_msec < DISMISS_GUARD_MS:
		return

	var tapped_anchor: bool = _anchor_target != null and is_instance_valid(_anchor_target) and _anchor_target.get_global_rect().has_point(pressed_pos)
	var tapped_inside: bool = get_global_rect().has_point(pressed_pos)
	if tapped_anchor:
		_last_dismissed_target = _anchor_target
		_dismissed_msec = now_ms
	hide_popover()
	if tapped_inside and is_inside_tree():
		get_viewport().set_input_as_handled()
