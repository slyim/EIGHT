extends SceneTree
## Native Godot smoke check for numbered horde waves, short breaks, break countdown,
## wave start announcement, wave-only Horde Surge gating, Turkish wave strings, and
## Satan's ritual map behavior.

const RUN_SCENE: PackedScene = preload("res://scenes/run.tscn")
const SATAN_SCENE: PackedScene = preload("res://scenes/sins/satan.tscn")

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


func _run() -> void:
	root.size = Vector2i(1280, 720)
	TranslationServer.set_locale("en")

	# 1. Descent intro: waves wait for touchdown, then Wave 1 starts with its announcement.
	var intro_run: Run = RUN_SCENE.instantiate() as Run
	intro_run.intro_enabled = true
	intro_run.spawning_enabled = true
	root.add_child(intro_run)
	current_scene = intro_run
	await _wait_ticks(20)
	_check(intro_run.wave == 0 and not intro_run.wave_banner.visible, "Waves and wave UI must wait for touchdown (wave %d)." % intro_run.wave)
	await _wait_ticks(95)
	_check(intro_run.has_landed and intro_run.wave == 1 and not intro_run.in_wave_break, "Touchdown must start Wave 1 (wave %d)." % intro_run.wave)
	_check(intro_run.wave_banner.get_parent() == intro_run.hud.get_parent(), "WaveBanner must sit under the HUD CanvasLayer.")
	_check(intro_run.wave_banner.visible and intro_run.wave_banner.counter_label.text == "WAVE 1", "Persistent counter must show WAVE 1 (%s)." % intro_run.wave_banner.counter_label.text)
	_check(intro_run.wave_banner.announcement_box.visible and intro_run.wave_banner.announcement_label.text == "WAVE 1", "Wave 1 start must announce WAVE 1 (%s)." % intro_run.wave_banner.announcement_label.text)
	_check(not intro_run.wave_banner.countdown_label.visible, "Break countdown must stay hidden during an active wave.")
	intro_run.queue_free()
	await _wait_ticks(5)

	# 2. Waves number up, breaks halt new spawns while keeping existing enemies/guards/bosses,
	#    break countdown ticks down, and Horde Surge never fires during a break.
	var run: Run = RUN_SCENE.instantiate() as Run
	run.intro_enabled = false
	run.spawning_enabled = true
	root.add_child(run)
	current_scene = run
	await _wait_ticks(3)
	run.player.invulnerable_left = 100000.0
	run.elite_left = 100000.0
	run.surge_next = 100000.0
	run.max_enemies = 500
	var started_waves: Array[int] = []
	var started_breaks: Array[int] = []
	run.wave_started.connect(func(n: int) -> void: started_waves.append(n))
	run.wave_break_started.connect(func(next_n: int, _dur: float) -> void: started_breaks.append(next_n))

	var w1_interval: float = run.spawn_interval()
	var w1_batch: int = run.spawn_batch()
	_check(run.wave == 1 and not run.in_wave_break and run.wave_time_left > Run.WAVE_TIME - 1.0, "Run must start in Wave 1 with full wave duration (%.1f)." % run.wave_time_left)

	# Spawn a Wave 1 batch so we can verify existing enemies stay during the break.
	run.spawn_left = 0.0
	await _wait_ticks(2)
	var before_break: int = run.enemy_count
	_check(before_break > 0, "Wave 1 must spawn enemies (%d)." % before_break)

	# End Wave 1 -> enters break.
	run.wave_time_left = 0.05
	await _wait_ticks(5)
	_check(run.in_wave_break and run.wave == 1 and started_breaks == [2], "Ending Wave 1 must enter break before Wave 2.")
	_check(run.wave_time_left > Run.WAVE_BREAK_TIME - 1.0, "Break must start near WAVE_BREAK_TIME (%.1f)." % run.wave_time_left)
	_check(run.wave_banner.countdown_label.visible and run.wave_banner.countdown_label.text.begins_with("NEXT WAVE"), "Break must show NEXT WAVE countdown (%s)." % run.wave_banner.countdown_label.text)
	var first_countdown: String = run.wave_banner.countdown_label.text

	# Force spawn_left and surge_next to 0 during the break: neither may fire, existing enemies & guards stay.
	run.spawn_left = 0.0
	run.surge_next = 0.0
	var guard_count_before: int = run.guards.size()
	run.wave_time_left = 3.2
	await _wait_ticks(20)
	_check(run.in_wave_break and run.enemy_count == before_break, "No new horde enemies may spawn during a break, and existing ones must stay (%d vs %d)." % [run.enemy_count, before_break])
	_check(run.surge_left == 0.0, "Horde Surge must never start during a break (%.2f)." % run.surge_left)
	_check(run.guards.size() == guard_count_before and guard_count_before > 0 and run.guards[0].is_physics_processing(), "Shrine guards must continue during breaks.")
	_check(run.wave_banner.countdown_label.text != first_countdown and run.wave_banner.countdown_label.text.contains("3"), "Break countdown must count down (%s -> %s)." % [first_countdown, run.wave_banner.countdown_label.text])

	# Turkish localization for WAVE %d and NEXT WAVE.
	TranslationServer.set_locale("tr")
	await process_frame
	_check(run.wave_banner.counter_label.text == "DALGA 1", "Turkish wave counter must read DALGA 1 (%s)." % run.wave_banner.counter_label.text)
	_check(run.wave_banner.countdown_label.text.begins_with("SONRAKİ DALGA"), "Turkish break countdown must read SONRAKİ DALGA (%s)." % run.wave_banner.countdown_label.text)
	TranslationServer.set_locale("en")
	await process_frame

	# Break finishes -> Wave 2 starts, announces WAVE 2, spawns immediately, and the waiting surge fires inside Wave 2.
	run.wave_time_left = 0.05
	await _wait_ticks(5)
	_check(run.wave == 2 and not run.in_wave_break and started_waves == [2], "Break end must start Wave 2 (wave %d)." % run.wave)
	_check(run.wave_banner.counter_label.text == "WAVE 2" and not run.wave_banner.countdown_label.visible, "Wave 2 must update counter and hide break countdown (%s)." % run.wave_banner.counter_label.text)
	_check(run.wave_banner.announcement_box.visible and run.wave_banner.announcement_label.text == "WAVE 2", "Wave 2 must announce WAVE 2 (%s)." % run.wave_banner.announcement_label.text)
	_check(run.surge_left > 0.0, "A due Horde Surge must fire once the wave begins (%.2f)." % run.surge_left)
	_check(run.enemy_count > before_break, "Wave 2 must resume spawning (%d vs %d)." % [run.enemy_count, before_break])

	# If a wave's clock runs out mid-surge, the surge finishes inside that wave before the break starts.
	run.wave_time_left = 0.05
	await _wait_ticks(5)
	_check(not run.in_wave_break and run.wave == 2 and run.surge_left > 0.0, "An active Horde Surge must finish inside its wave rather than bleeding into a break.")
	run.surge_left = 0.05
	await _wait_ticks(5)
	_check(run.in_wave_break and run.surge_left == 0.0 and started_breaks == [2, 3], "Once the surge ends after wave time, the break must begin cleanly.")

	# Advance to Wave 3 and confirm wave density scaling on top of tier scaling.
	run.surge_next = 100000.0
	run.wave_time_left = 0.05
	await _wait_ticks(5)
	_check(run.wave == 3 and not run.in_wave_break and started_waves == [2, 3], "Second break must advance to Wave 3 (wave %d)." % run.wave)
	var saved_elapsed: float = run.elapsed
	run.elapsed = 0.0
	_check(run.spawn_interval() < w1_interval and run.spawn_batch() > w1_batch, "Later waves must be denser on top of time/tier scaling (interval %.3f vs %.3f, batch %d vs %d)." % [run.spawn_interval(), w1_interval, run.spawn_batch(), w1_batch])
	run.elapsed = saved_elapsed

	# White/vampiric styling check: no yellow/gold/amber tint on wave labels.
	var title_color: Color = run.wave_banner.announcement_label.label_settings.font_color
	_check(title_color.r > 0.9 and title_color.g > 0.9 and title_color.b > 0.9, "Wave text must be glowing white, not yellow/gold (%s)." % title_color)

	# Ending a run hides the wave display.
	run.ended = true
	await process_frame
	_check(not run.wave_banner.visible, "An ended run must hide the wave display.")
	run.queue_free()
	await _wait_ticks(5)

	# 3. Satan's map keeps current ritual behavior: Wave 1 runs during the 40 s ritual so the angel levels up before Satan arrives.
	var satan_run: Run = SATAN_SCENE.instantiate() as Run
	satan_run.intro_enabled = false
	satan_run.spawning_enabled = true
	root.add_child(satan_run)
	current_scene = satan_run
	satan_run.player.invulnerable_left = 100000.0
	await _wait_ticks(90)
	_check(satan_run.current_boss == null and satan_run.wave == 1 and satan_run.enemy_count > 0, "Satan's ritual must run Wave 1 horde spawns so the angel can level before Satan arrives (wave %d, enemies %d)." % [satan_run.wave, satan_run.enemy_count])
	satan_run.queue_free()
	await _wait_ticks(15)

	if failures == 0:
		print("wave_smoke: PASS")
	quit(1 if failures > 0 else 0)
