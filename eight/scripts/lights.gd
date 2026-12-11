extends Node2D
## PLACEHOLDER-tunable light sources for the Lighting group. Every visible CanvasItem in
## group "light" gets one additive falloff quad at its position; the group then multiplies
## the world by ambient + the sum (shaders/lighting.gdshader).
## A light is two metadata values: `light` (a Color; its alpha is energy / 4) and
## `light_radius` (px). They are read from the node, or from its material when the node has
## none. A node may also set a world-space `light_offset` to match raised art.


func _physics_process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	# The camera may have moved since this transform was read; the margin covers one frame.
	var view: Rect2 = (get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()).grow(32.0)
	var vx0: float = view.position.x
	var vy0: float = view.position.y
	var vx1: float = view.end.x
	var vy1: float = view.end.y
	var viewport: Viewport = get_viewport()
	var is_identity: bool = global_transform == Transform2D.IDENTITY
	var inv: Transform2D = Transform2D.IDENTITY if is_identity else global_transform.affine_inverse()
	var eye_mat: ShaderMaterial = Enemy.EYE_MATERIAL
	var eye_color: Color = eye_mat.get_meta(&"light")
	var eye_radius: float = eye_mat.get_meta(&"light_radius")
	var eye_diameter: float = eye_radius * 2.0
	var pickup_radius: float = Pickup.LIGHT_RADIUS
	var pickup_diameter: float = pickup_radius * 2.0
	for node: Node in get_tree().get_nodes_in_group(&"light"):
		var item: Node2D = node as Node2D
		if item == null or not item.visible:
			continue
		if item is Pickup:
			var pickup: Pickup = item as Pickup
			var at: Vector2 = pickup.global_position if is_identity else inv * pickup.global_position
			if at.x + pickup_radius >= vx0 and at.x - pickup_radius <= vx1 and at.y + pickup_radius >= vy0 and at.y - pickup_radius <= vy1:
				if pickup.get_viewport() == viewport:
					draw_rect(Rect2(at.x - pickup_radius, at.y - pickup_radius, pickup_diameter, pickup_diameter), Pickup.LIGHTS[pickup.kind])
			continue
		if item.material == eye_mat and not item.has_meta(&"light"):
			var at: Vector2 = item.global_position if is_identity else inv * item.global_position
			if at.x + eye_radius >= vx0 and at.x - eye_radius <= vx1 and at.y + eye_radius >= vy0 and at.y - eye_radius <= vy1:
				if item.get_viewport() == viewport:
					draw_rect(Rect2(at.x - eye_radius, at.y - eye_radius, eye_diameter, eye_diameter), eye_color)
			continue
		if item.get_viewport() != viewport or not item.is_visible_in_tree():
			continue
		var source: Object = item if item.has_meta(&"light") else item.material
		if source == null or not source.has_meta(&"light"):
			continue
		var radius: float = source.get_meta(&"light_radius")
		var pos: Vector2 = item.global_position
		if item.has_meta(&"light_offset"):
			pos += item.get_meta(&"light_offset") as Vector2
		var at: Vector2 = pos if is_identity else inv * pos
		if at.x + radius >= vx0 and at.x - radius <= vx1 and at.y + radius >= vy0 and at.y - radius <= vy1:
			var diameter: float = radius * 2.0
			draw_rect(Rect2(at.x - radius, at.y - radius, diameter, diameter), source.get_meta(&"light"))
