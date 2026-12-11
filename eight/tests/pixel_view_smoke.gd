extends SceneTree
## World view host: a window-filling world buffer at the window's native resolution with
## smooth filtering, the traced vector art at the old pixel sizes, squash and stretch about
## the feet, a native-resolution HUD, and mouse aim through the scaled view. Native Godot
## only; the look itself is verified in a window.

const GAME_SCENE: PackedScene = preload("res://scenes/game.tscn")

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _wait_ticks(count: int) -> void:
	for tick: int in range(count):
		await physics_frame
	await process_frame


## Physical window position of a world point, through the camera, the buffer's stretch to
## native pixels, the scaled-down view, and the UI content scale.
func _to_window(game: Game, world_point: Vector2) -> Vector2:
	var buffer: SubViewport = game.view.get_child(0) as SubViewport
	return game.view.get_global_transform() * (buffer.get_final_transform() * (buffer.get_canvas_transform() * world_point)) * root.content_scale_factor


func _move_mouse(at: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	await _wait_ticks(2)


func _press_key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait_ticks(1)


func _click(at: Vector2) -> void:
	await _move_mouse(at)
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait_ticks(1)


## HUD position of a world point computed from first principles, independent of Hud.world_to_hud:
## one world unit per UI unit, the camera at the center of the window.
func _expected_hud(window: Vector2, run: Run, point: Vector2) -> Vector2:
	var ui: float = maxi(1, floori(minf(window.x / 640.0, window.y / 360.0))) * 0.5
	return window / ui * 0.5 + (point - run.player.camera.get_screen_center_position())


## Resizes the real window; the host lays itself out on size_changed.
func _resize(window: Vector2) -> void:
	root.size = Vector2i(window)
	await _wait_ticks(2)


## Every sprite draws at 2 world units per source pixel; a squashing sprite at rest scale.
func _art_scale(item: Node2D) -> bool:
	var squash: Squash = item.get_node_or_null(^"Squash") as Squash
	var rest: Vector2 = item.get_parent().global_scale * squash.base_scale if squash != null else item.global_scale
	return rest.abs().is_equal_approx(Vector2(2.0, 2.0))


## Bottom of a centered sprite's frame, in its parent's space.
func _feet(sprite: AnimatedSprite2D) -> float:
	var frame: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	return sprite.position.y + sprite.scale.y * (frame.get_height() * 0.5 + sprite.offset.y)


## Traced frames keep the pixel frame's size while holding 4 texels per source pixel.
func _traced(frames: SpriteFrames, animation: StringName, size: Vector2) -> bool:
	var frame: AtlasTexture = frames.get_frame_texture(animation, 0) as AtlasTexture
	return frames.resource_path.begins_with("res://assets/art/traced/") and frame.get_size() == size and frame.filter_clip and frame.atlas.get_image().get_width() == roundi(frame.atlas.size_override.x * 4.0)


func _run() -> void:
	# Headless windows start tiny; use the minimum game window so HUD clicks land on screen.
	root.size = Vector2i(1280, 720)
	var game: Game = GAME_SCENE.instantiate() as Game
	var run: Run = game.get_node(^"WorldView/World/Run") as Run
	run.spawning_enabled = false
	run.intro_enabled = false
	root.add_child(game)
	current_scene = game
	run.player.auto_attack = false
	await _wait_ticks(3)
	var buffer: SubViewport = game.view.get_child(0) as SubViewport

	# One buffer pixel per window pixel, including odd widths and ultrawide views; the world's
	# 2D coordinates stay in UI units, so it shows as much of the map as before.
	var cases: Array[Array] = [
		[Vector2(1280, 720), 1.0, Vector2i(1280, 720)],
		[Vector2(1366, 768), 1.0, Vector2i(1366, 768)],
		[Vector2(1440, 900), 1.0, Vector2i(1440, 900)],
		[Vector2(1707, 959), 1.0, Vector2i(1707, 959)],
		[Vector2(1920, 1080), 1.5, Vector2i(1280, 720)],
		[Vector2(2560, 1300), 1.5, Vector2i(1707, 867)],
		[Vector2(3840, 2160), 3.0, Vector2i(1280, 720)],
	]
	for case: Array in cases:
		await _resize(case[0])
		var ui: float = root.content_scale_factor
		_check(is_equal_approx(ui, case[1]), "%s must scale the UI by %.1f (got %.2f)." % [case[0], case[1], ui])
		var frame: Rect2 = Rect2(game.view.get_rect().position * ui, game.view.get_rect().size * ui)
		_check(buffer.size == Vector2i(case[0]), "%s needs a native %s world buffer (got %s)." % [case[0], case[0], buffer.size])
		_check(buffer.size_2d_override == case[2], "%s must show %s world units (got %s)." % [case[0], case[2], buffer.size_2d_override])
		_check(frame.is_equal_approx(Rect2(Vector2.ZERO, case[0])), "%s: the world must cover the window exactly (got %s)." % [case[0], frame])
		_check((run.hud.size * ui).is_equal_approx(case[0]), "%s: the scaled HUD must still cover the window (got %s)." % [case[0], run.hud.size * ui])
		_check(run.hud.difficulty_label.position.y >= run.hud.stage_label.get_rect().end.y, "%s: the timer must sit below the realm label." % [case[0]])
	await _resize(Vector2(1280, 720))

	# Rendering settings: smooth sampling, no pixel snapping, HDR, the world's own glow, and one
	# world unit per UI unit.
	_check(buffer.use_hdr_2d and buffer.own_world_3d, "The world buffer must be HDR with its own environment.")
	_check(game.view.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR and game.view.stretch_shrink == 1, "The world view must be smooth and unshrunk.")
	_check(buffer.canvas_item_default_texture_filter == Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS and not buffer.snap_2d_transforms_to_pixel, "World sprites must sample smoothly, unsnapped.")
	_check(buffer.size_2d_override_stretch, "The world's UI-unit coordinates must stretch to the native buffer.")
	_check(run.player.camera.zoom == Vector2.ONE, "The camera must show one world unit per UI unit.")
	_check(ProjectSettings.get_setting("display/window/size/min_width") >= 1280 and ProjectSettings.get_setting("display/window/size/min_height") >= 720, "The minimum window must be 1280x720.")

	# The HUD renders at native resolution, outside the world buffer.
	_check(run.hud.get_viewport() == root, "The HUD must render in the native root viewport.")
	_check(run.player.get_viewport() == buffer, "The world must render in the pixel buffer.")

	# The traced art replaces the pixel frames at their old sizes, so every sprite keeps one art scale.
	_check(_traced(run.player.sprite.sprite_frames, &"idle", Vector2(32.0, 32.0)) and _traced(run.player.spear.sprite_frames, &"idle", Vector2(48.0, 16.0)), "The player and spear must use traced frames at their pixel sizes.")
	_check(_traced(Run.BOSSES[Run.SATAN]["frames"], &"idle", Vector2(64.0, 64.0)) and _traced(Pickup.FRAMES[0], &"idle", Vector2(16.0, 16.0)), "Bosses and pickups must use traced frames.")
	_check(_art_scale(run.player.sprite) and _art_scale(run.player.spear), "The player and spear must be 2x.")
	var husk: Enemy = run.spawn_enemy(0, Vector2(300.0, 300.0))
	var flyer: Enemy = run.spawn_enemy(Run.FLYER, Vector2(-300.0, 300.0))
	var gem: Pickup = run.spawn_pickup(Pickup.Kind.XP, Vector2(300.0, -300.0), 20)
	var item: Pickup = run.spawn_pickup(Pickup.Kind.ITEM, Vector2(-300.0, -300.0), 0)
	run._spawn_poof(Vector2(200.0, 200.0))
	await _wait_ticks(2)
	_check(_art_scale(husk.sprite) and _art_scale(flyer.sprite), "Enemies must be 2x.")
	_check(_art_scale(gem) and _art_scale(item), "Pickups, including big XP, must be 2x.")
	_check(_art_scale(run.effects.get_child(run.effects.get_child_count() - 1) as Node2D), "Poofs must be 2x.")
	(flyer as FlyingEnemy)._fire()
	var shot: EnemyProjectile = null
	for child: Node in run.actors.get_children():
		if child is EnemyProjectile:
			shot = child
	_check(shot != null and _art_scale(shot), "Flying-enemy shots must be 2x.")
	_check(shot != null and shot.modulate == FlyingEnemy.SHOT_COLOR and FlyingEnemy.SHOT_COLOR != Color.WHITE, "Flying-enemy shots must be tinted apart from boss shots.")
	run.player.spear_reach += 60.0
	run.player.thrust_direction = Vector2.RIGHT
	run.player._spawn_slash()
	var slash: Node2D = run.player.get_child(run.player.get_child_count() - 1) as Node2D
	_check(slash is AnimatedSprite2D and _art_scale(slash), "The finisher slash must stay 2x after a reach upgrade.")
	# Squash and stretch: a dash stretches the angel about its feet; a hit squashes an enemy,
	# which then settles back to its exact rest scale; the collision shapes never change.
	var stretchy: Squash = run.player.sprite.get_node(^"Squash") as Squash
	var feet: float = _feet(run.player.sprite)
	var body_shape: CollisionShape2D = run.player.get_node(^"CollisionShape2D") as CollisionShape2D
	run.player.dashed.emit()
	await _wait_ticks(1)
	_check(run.player.sprite.scale.y > stretchy.base_scale.y * 1.05 and run.player.sprite.scale.x < stretchy.base_scale.x, "A dash must stretch the angel (scale %s)." % run.player.sprite.scale)
	_check(absf(_feet(run.player.sprite) - feet) < 0.05, "The stretch must keep the angel's feet in place.")
	_check(body_shape.scale == Vector2.ONE and (body_shape.shape as CircleShape2D).radius == 22.0, "Squash must not touch the angel's collision shape.")
	var squashed: Squash = husk.sprite.get_node(^"Squash") as Squash
	husk.hit.emit(husk)
	await _wait_ticks(1)
	_check(husk.sprite.scale.y < squashed.base_scale.y * 0.95 and husk.sprite.scale.x > squashed.base_scale.x, "A hit must squash an enemy (scale %s)." % husk.sprite.scale)
	await _wait_ticks(60)
	_check(husk.sprite.scale == squashed.base_scale and husk.sprite.offset == squashed.base_offset and not squashed.is_processing(), "A walking enemy must settle back to rest and stop updating.")
	_check((husk.get_node(^"CollisionShape2D") as CollisionShape2D).scale == Vector2.ONE, "Squash must not touch an enemy's collision shape.")
	husk.queue_free()
	flyer.queue_free()
	await _wait_ticks(2)

	# Mouse aim reaches the world through the scaled, centered view, including clipped edges.
	for window: Vector2 in [Vector2(1280, 720), Vector2(1707, 959), Vector2(2560, 1300)]:
		await _resize(window)
		for direction: Vector2 in [Vector2.RIGHT, Vector2.UP, Vector2(-1.0, 1.0).normalized()]:
			await _move_mouse(_to_window(game, run.player.global_position + direction * 200.0))
			_check(run.player.aim_direction.dot(direction) > 0.99, "At %s, aiming %s must reach the world (aim %s)." % [window, direction, run.player.aim_direction])
	await _resize(Vector2(1280, 720))

	# The camera lands on whole buffer pixels while the player keeps a fractional position.
	run.player.global_position = Vector2(10.25, -7.75)
	await _wait_ticks(2)
	run.player.camera.force_update_scroll()
	var origin: Vector2 = (buffer.get_final_transform() * run.get_global_transform_with_canvas()).origin
	_check(origin.is_equal_approx(origin.round()), "The camera must snap to whole buffer pixels (origin %s)." % origin)
	_check(not run.player.global_position.is_equal_approx(run.player.global_position.round()), "Snapping must not round the player's position.")

	# Keys and clicks reach the world through the host: Q switches, a click attacks.
	run.player.global_position = Vector2.ZERO
	await _wait_ticks(2)
	await _press_key(KEY_Q)
	_check(run.player.weapon == MountedPlayer.Weapon.BOW, "Q must switch weapons through the host.")
	var shots: Array[int] = []
	run.player.arrow_fired.connect(func(step: int) -> void: shots.append(step))
	await _click(_to_window(game, run.player.global_position + Vector2(200.0, 0.0)))
	_check(shots == [0], "A click in the view must fire the bow (got %s)." % [shots])

	# Level-ups pause the world; the native HUD takes a click and a number key.
	var speed: float = run.player.movement_speed
	run.add_xp(run.xp_needed())
	await _wait_ticks(1)
	_check(paused and run.hud.level_up_panel.visible, "A level-up must pause and show its choices.")
	var choice: Button = run.hud.choice_buttons[0]
	await _click(choice.get_global_rect().get_center())
	_check(not paused and not run.hud.level_up_panel.visible, "Clicking a choice in the native HUD must resume the run.")
	run.add_xp(run.xp_needed())
	await _wait_ticks(1)
	await _press_key(KEY_2)
	_check(not paused and not run.hud.level_up_panel.visible, "Pressing 2 must pick a choice and resume.")
	_check(run.level == 3, "Both level-ups must have been taken.")

	# Esc pauses and resumes; the Resume button works; Esc never opens over a level-up.
	await _press_key(KEY_ESCAPE)
	_check(paused and run.hud.pause_menu.visible, "Esc must pause and open the pause menu.")
	await _press_key(KEY_ESCAPE)
	_check(not paused and not run.hud.pause_menu.visible, "Esc again must resume.")
	await _press_key(KEY_ESCAPE)
	await _wait_ticks(20)
	var resume: Button = run.hud.get_node(^"PauseMenu/Box/Resume") as Button
	await _click(resume.get_global_rect().get_center() * root.content_scale_factor)
	_check(not paused and not run.hud.pause_menu.visible, "The Resume button must resume.")
	run.add_xp(run.xp_needed())
	await _wait_ticks(1)
	await _press_key(KEY_ESCAPE)
	_check(not run.hud.pause_menu.visible and run.hud.level_up_panel.visible, "Esc must not open the pause menu over a level-up.")
	await _press_key(KEY_1)
	_check(not paused, "Picking the level-up must still resume.")

	# A level-up arriving while paused replaces the pause menu; choosing then resumes cleanly.
	run.hud.set_paused(true)
	run.add_xp(run.xp_needed())
	await _wait_ticks(1)
	_check(run.hud.level_up_panel.visible and not run.hud.pause_menu.visible and paused, "A level-up must replace an open pause menu and stay paused.")
	await _press_key(KEY_1)
	_check(not paused and not run.hud.pause_menu.visible, "Choosing must resume with no pause menu left behind.")

	# Boss and portal names are crisp HUD labels just above them, placed by an independent
	# calculation: camera center -> buffer pixel -> whole-number scale -> overhang -> UI scale.
	var boss: Boss = run.spawn_sin_boss()
	boss.speed = 0.0
	boss.global_position = run.player.global_position + Vector2(180.0, -40.0)
	var tag: Label = run.hud.boss_tag
	for window: Vector2 in [Vector2(1920, 1080), Vector2(2560, 1080)]:
		await _resize(window)
		await _wait_ticks(2)
		var anchor: Vector2 = boss.global_position - Vector2(0.0, boss.radius + 18.0)
		var expected: Vector2 = _expected_hud(window, run, anchor)
		var rect: Rect2 = tag.get_global_rect()
		_check(tag.visible and tag.text == boss.boss_name and tag.get_viewport() == root, "At %s the boss tag must be a visible native HUD label." % window)
		_check(absf(rect.get_center().x - expected.x) < 1.5 and absf(rect.end.y - expected.y) < 1.5, "At %s the boss tag must sit centered on %s (tag %s)." % [window, expected, rect])
	# Off the ultrawide world view, the tag hides.
	boss.global_position = run.player.global_position + Vector2(-1060.0, 0.0)
	await _wait_ticks(3)
	_check(not tag.visible, "A boss outside the world view must not show a tag.")
	await _resize(Vector2(1280, 720))
	boss.queue_free()
	await _wait_ticks(2)
	_check(not tag.visible and not run.hud.portal_tag.visible, "World tags must hide once the boss is gone.")

	# R restarts the whole host: a fresh, unpaused Game with its HUD back at native resolution.
	paused = true
	await _press_key(KEY_R)
	await _wait_ticks(3)
	var fresh: Game = current_scene as Game
	_check(fresh != null and fresh != game and not is_instance_valid(game), "R must reload a fresh Game.")
	_check(not paused, "Restart must unpause.")
	if fresh != null:
		_check(fresh.run.hud.get_viewport() == root and fresh.run.player.get_viewport() != root, "The restarted Game must keep the HUD native and the world in the buffer.")
		fresh.queue_free()
	await _wait_ticks(15)
	if failures == 0:
		print("PASS: native-resolution smooth HDR world, traced art at its pixel sizes, squash and stretch, native HUD, aim, camera on whole pixels, and hosted controls and world tags.")
	quit(1 if failures > 0 else 0)
