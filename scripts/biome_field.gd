extends Sprite2D

# One world-anchored sheet, always behind Arena's immediate-mode drawings.
# Not a Control: no GUI focus, pointer hit area or input handler.
const FIELD := preload("res://shaders/biome_field.gdshader")
const LEAF := preload("res://assets/maps/wind_leaf.svg")
var _leaf_uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
var elapsed := 0.0
var _paint := ShaderMaterial.new()
var _paper_light: Array[GradientTexture2D] = []

func _init() -> void:
	name = "BiomeField"
	show_behind_parent = true
	centered = false
	visible = false
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_paint.shader = FIELD
	material = _paint

func place_tile(tile: Texture2D, view: Rect2, viewport_size: Vector2, span: float,
		ink: Color, chapter: int, quality: int) -> bool:
	visible = quality > 0 and tile != null
	if not visible:
		return false
	if texture != tile:
		texture = tile
		self_modulate = ink
		_paint.set_shader_parameter("chapter", chapter)
	scale = viewport_size / tile.get_size()
	_paint.set_shader_parameter("field", Vector4(view.position.x, view.position.y, view.size.x, view.size.y))
	_paint.set_shader_parameter("tile_span", span)
	_paint.set_shader_parameter("elapsed", elapsed)
	_paint.set_shader_parameter("high_detail", quality == 2)
	return true

# Draw sparse folded leaves in the existing world transform, before roads,
# pedestals or actors. A fixed sequence means no use of the battle RNG.
func draw_leaves(surface: CanvasItem, view: Rect2, quality: int) -> void:
	var reach := view.grow(15.0)
	for i in (17 if quality == 2 else 8):
		var seed_angle := float(i) * 2.39996
		var cycle := fposmod(elapsed * (0.097 + 0.009 * (i % 4)) + i * 0.618, 1.0)
		var sway := sin(seed_angle + cycle * TAU * 1.6)
		var center := Vector2(68 + i * 439 % 1125, 35 + i * 169 % 470)
		center += Vector2(72.0 * cycle + 23.0 * sway, cycle * 174.0 + 6.0 * sway)
		if not reach.has_point(center):
			continue
		var tip := Vector2.from_angle(sway * 0.88 + 0.45) * (8.0 + i % 4)
		var rib := tip.orthogonal() * (0.46 + 0.17 * sin(seed_angle + cycle * TAU * 2.5))
		var fade := smoothstep(0.0, 0.16, minf(cycle, 1.0 - cycle))
		var dye := Color(1.0, 0.85, 0.60, 0.85 * fade) if i % 3 == 0 else Color(1, 1, 1, 0.84 * fade)
		var quad := PackedVector2Array([center - tip - rib, center + tip - rib, center + tip + rib, center - tip + rib])
		surface.draw_polygon(quad, PackedColorArray([dye]), _leaf_uv, LEAF)

# A single generated texture pass on the battle canvas after world effects.
# The HUD and localized labels are separate CanvasItems above this pass.
func draw_paper_light(surface: CanvasItem, view_size: Vector2, chapter: int, quality: int) -> void:
	if quality <= 0:
		return
	if _paper_light.is_empty():
		for glow: Color in [Color(1.00,0.91,0.53,0.038), Color(0.76,0.94,1.00,0.036), Color(1.00,0.60,0.27,0.048)]:
			var curve := Gradient.new()
			curve.offsets = PackedFloat32Array([0.0, 0.36, 0.61, 1.0])
			curve.colors = PackedColorArray([glow, Color(glow, 0.0), Color(0.08,0.06,0.12,0.0), Color(0.08,0.06,0.12,0.105)])
			var paper := GradientTexture2D.new()
			paper.gradient = curve
			paper.width = 112
			paper.height = 96
			paper.fill = GradientTexture2D.FILL_RADIAL
			paper.fill_from = Vector2(0.50, 0.53)
			paper.fill_to = Vector2(1.0, 1.0)
			_paper_light.append(paper)
	surface.draw_texture_rect(_paper_light[clampi(chapter, 0, 2)], Rect2(Vector2.ZERO, view_size),
		false, Color(1.0, 1.0, 1.0, 0.57 if quality == 1 else 1.0))
