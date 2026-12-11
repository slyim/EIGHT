@tool
class_name OrnateBox
extends StyleBox
## Vector frame for the vampiric UI: a near-black chamfered plate with one thin white line, a soft
## drop shadow, and (on hover and focus) a faint white glow around the line. Drawn in code so it
## stays crisp at every UI scale and renders the same on Forward+ and Compatibility; the theme
## uses it for buttons, cards, and menu panels, the HUD for its gauges.

@export var fill_top: Color = Color("0d090c")
@export var fill_bottom: Color = Color("060406")
## The frame's line.
@export var rim: Color = Color(0.953, 0.933, 0.941, 0.55)
## An optional hairline just inside the rim; transparent draws none.
@export var trim: Color = Color(0.0, 0.0, 0.0, 0.0)
## A halo around the frame (hover and focus); transparent draws none.
@export var glow: Color = Color(0.0, 0.0, 0.0, 0.0)
@export var chamfer: float = 5.0
@export var rim_width: float = 1.0
@export var shadow_color: Color = Color(0.0, 0.0, 0.0, 0.5)
@export var shadow_offset: Vector2 = Vector2(0.0, 4.0)
## A dark keyline just outside the rim, so frames separate from bright effects behind them.
@export var keyline: Color = Color(0.0, 0.0, 0.0, 0.85)
## Draws this far inside the given rect (gauge fills nest inside their frame this way).
@export var inset: float = 0.0


func _draw(to_canvas_item: RID, area: Rect2) -> void:
	var rect: Rect2 = area.grow(-inset)
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	if shadow_color.a > 0.0:
		# Three widening, fading plates stand in for a blurred shadow.
		for step: int in range(3):
			var color: Color = shadow_color
			color.a *= 0.45 - step * 0.12
			var under: Rect2 = Rect2(rect.position + shadow_offset, rect.size).grow(1.0 + step * 2.0)
			RenderingServer.canvas_item_add_polygon(to_canvas_item, plate(under, chamfer + 1.0 + step * 2.0), [color])
	if glow.a > 0.0:
		for step: int in range(3):
			var color: Color = glow
			color.a *= 1.0 - step / 3.0
			_rule(to_canvas_item, plate(rect.grow(1.5 + step * 1.5), chamfer + 1.5 + step * 1.5), color, 2.0)
	var points: PackedVector2Array = plate(rect, chamfer)
	if fill_top.a > 0.0 or fill_bottom.a > 0.0:
		var colors: PackedColorArray = []
		for point: Vector2 in points:
			colors.append(fill_top.lerp(fill_bottom, clampf((point.y - rect.position.y) / maxf(rect.size.y, 1.0), 0.0, 1.0)))
		RenderingServer.canvas_item_add_polygon(to_canvas_item, points, colors)
	if rim.a > 0.0:
		if keyline.a > 0.0:
			_rule(to_canvas_item, plate(rect.grow(rim_width * 0.5 + 0.75), chamfer + 0.75), keyline, 1.5)
		_rule(to_canvas_item, points, rim, rim_width)
	var inner: Rect2 = rect.grow(-(rim_width + 3.0))
	if trim.a > 0.0 and inner.size.x > 12.0 and inner.size.y > 12.0:
		_rule(to_canvas_item, plate(inner, maxf(chamfer - 3.0, 1.0)), trim, 1.0)


## The chamfered outline of a rect, clockwise from the top left edge.
static func plate(rect: Rect2, corner: float) -> PackedVector2Array:
	var c: float = _cut(rect, corner)
	var a: Vector2 = rect.position
	var b: Vector2 = rect.end
	return PackedVector2Array([
		Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c),
		Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c),
	])


static func _cut(rect: Rect2, corner: float) -> float:
	return clampf(corner, 0.0, minf(rect.size.x, rect.size.y) * 0.5)


static func _rule(item: RID, points: PackedVector2Array, color: Color, width: float) -> void:
	var closed: PackedVector2Array = points.duplicate()
	closed.append(points[0])
	RenderingServer.canvas_item_add_polyline(item, closed, [color], width, true)
