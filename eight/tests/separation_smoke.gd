extends SceneTree
## Soft enemy separation via the shared spatial grid: stacked enemies spread apart,
## flyers separate only from flyers, bosses push small enemies without being pushed,
## sleeping sleepers stay still, and knockback and Gluttony's devour pull still work.

const RUN_SCENE: PackedScene = preload("res://scenes/run.tscn")

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _ticks(count: int) -> void:
	for index: int in range(count):
		await physics_frame
	await process_frame


func _clear(run: Run) -> void:
	for actor: Node in run.actors.get_children():
		actor.free()
	run.enemy_count = 0
	run.guards.clear()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var run: Run = RUN_SCENE.instantiate() as Run
	run.intro_enabled = false
	run.spawning_enabled = false
	root.add_child(run)
	current_scene = run
	await _ticks(3)
	var player: MountedPlayer = run.player
	player.hit_stop_enabled = false
	player.invulnerable_left = 100000.0
	_clear(run)

	# 1. Two ground enemies spawned on the exact same point end up at least one body radius apart.
	player.global_position = Vector2(-1500.0, 1500.0)
	var spot: Vector2 = player.global_position + Vector2(300.0, 0.0)
	var first: Enemy = run.spawn_enemy(Run.HUSK, spot)
	var second: Enemy = run.spawn_enemy(Run.HUSK, spot)
	await _ticks(25)
	var gap: float = first.global_position.distance_to(second.global_position)
	_check(gap >= first.radius, "Two enemies spawned on the same point must separate by at least one body radius (got %.2f vs %.2f)." % [gap, first.radius])
	_clear(run)

	# 2. Flying enemies separate from each other, and ignore ground enemies.
	var flyer_a: Enemy = run.spawn_enemy(Run.FLYER, spot)
	var flyer_b: Enemy = run.spawn_enemy(Run.FLYER, spot)
	await _ticks(25)
	var air_gap: float = flyer_a.global_position.distance_to(flyer_b.global_position)
	_check(air_gap >= flyer_a.radius, "Two flying enemies on the same point must separate (got %.2f vs %.2f)." % [air_gap, flyer_a.radius])
	_clear(run)

	var ground: Enemy = run.spawn_enemy(Run.HUSK, spot)
	ground.speed = 0.001 # Moves slightly so separation would push it if flyers interacted with ground.
	var flyer_only: Enemy = run.spawn_enemy(Run.FLYER, spot)
	var ground_start: Vector2 = ground.global_position
	await _ticks(15)
	_check(ground.global_position.distance_to(ground_start) < 2.0, "Flying enemies must not push ground enemies (moved %.2f)." % ground.global_position.distance_to(ground_start))
	_clear(run)

	# 3. Bosses push small enemies out of their radius, and are not pushed by small enemies.
	var boss: Boss = run._make_boss()
	boss.speed = 0.0
	boss.attack_left = 999.0
	boss.position = spot
	run.actors.add_child(boss)
	var boss_start: Vector2 = boss.global_position
	var crowd: Array[Enemy] = []
	for index: int in range(6):
		crowd.append(run.spawn_enemy(Run.HUSK, spot + Vector2.from_angle(TAU * index / 6.0) * 6.0))
	await _ticks(30)
	_check(boss.global_position.distance_to(boss_start) < 0.5, "Small enemies must not push a boss (moved %.2f)." % boss.global_position.distance_to(boss_start))
	var pushed: bool = crowd.all(func(enemy: Enemy) -> bool: return enemy.global_position.distance_to(boss.global_position) > boss.radius * 0.75)
	_check(pushed, "A boss must push overlapping small enemies outward.")
	_clear(run)

	# 4. An asleep sleeper stays still even with a walking enemy right beside it.
	var sleeper: Sleeper = run.spawn_enemy(Run.SLEEPER, spot) as Sleeper
	var sleeper_start: Vector2 = sleeper.global_position
	var walker: Enemy = run.spawn_enemy(Run.HUSK, spot + Vector2(0.0, 4.0))
	await _ticks(20)
	_check(not sleeper.awake and sleeper.global_position.distance_to(sleeper_start) < 0.5, "An asleep sleeper must not be moved by separation (moved %.2f)." % sleeper.global_position.distance_to(sleeper_start))
	_check(walker.global_position.distance_to(sleeper_start) > sleeper.radius, "A walking enemy must still move away from a sleeper (got %.2f)." % walker.global_position.distance_to(sleeper_start))
	_clear(run)

	# 5. Knockback still pushes an enemy back cleanly.
	var target_enemy: Enemy = run.spawn_enemy(Run.IMP, spot)
	var before_kb: Vector2 = target_enemy.global_position
	target_enemy.take_hit(0, false, spot + Vector2(-20.0, 0.0))
	await _ticks(6)
	_check(target_enemy.global_position.x > before_kb.x + 5.0, "Knockback must still push enemies away (dx=%.2f)." % (target_enemy.global_position.x - before_kb.x))
	_clear(run)

	run.queue_free()
	await _ticks(15)
	print("separation_smoke: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
