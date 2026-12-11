class_name Game
extends Control
## Host for one sin's map. The world renders at the window's native resolution with smooth
## filtering: the SubViewport's buffer has one pixel per physical pixel, while its 2D
## coordinates stay in UI units (size_2d_override), so one world unit is one UI unit. The
## run's HUD is moved to this root, whose content scale grows the UI with the window (1x at
## 1280x720, 1.5x at 1920x1080, 2x at 2560x1440). A won map is saved and returns to the hub
## after the ascension.

## The 1280x720 layout at half size: the window holds this many whole steps of it.
const WORLD_SIZE: Vector2i = Vector2i(640, 360)
## World units per UI unit (the traced art is drawn at 2x in world space, as before).
const WORLD_ZOOM: float = 1.0
const GAME_SCENE: String = "res://scenes/game.tscn"
const HUB_SCENE: String = "res://scenes/hub.tscn"
## Seconds the saved realm stays on screen before returning to the hub.
const WIN_LINGER: float = 1.6

## The map the next Game loads (a BOSSES index; 7 is Satan), its difficulty tier, and whether
## it rolled Scorched Earth. Kept across a restart (R).
static var map_index: int = 0
static var tier: int = 0
static var scorched: bool = false

@onready var view: SubViewportContainer = $WorldView
@onready var run: Run = $WorldView/World/Run


## The editable map scene for a sin (see tools/bake_sin_maps.gd).
static func map_path(index: int) -> String:
	return "res://scenes/sins/%s.tscn" % String(Run.BOSSES[index]["name"]).to_lower()


## Opens a sin's map on a tier from anywhere (the hub).
static func start_map(tree: SceneTree, index: int, on_tier: int = 0, with_scorched: bool = false) -> void:
	map_index = index
	tier = clampi(on_tier, 0, Run.TIERS.size() - 1)
	scorched = with_scorched
	tree.paused = false
	tree.change_scene_to_file(GAME_SCENE)


static func go_to_hub(tree: SceneTree) -> void:
	tree.paused = false
	tree.change_scene_to_file(HUB_SCENE)


func _notification(what: int) -> void:
	# Build the chosen map as soon as this scene is instantiated, so callers (and tests) can
	# configure the run before it enters the tree.
	if what == NOTIFICATION_SCENE_INSTANTIATED:
		var map: Run = (load(map_path(map_index)) as PackedScene).instantiate() as Run
		map.name = &"Run"
		map.tier = tier
		map.scorched = scorched
		get_node(^"WorldView/World").add_child(map)


func _ready() -> void:
	run.get_node(^"HUD").reparent(self)
	run.hud.world_view = view
	run.hud.hub_requested.connect(go_to_hub.bind(get_tree()))
	run.finished.connect(_on_finished)
	(run.hud.get_node(^"SaveFailed/Retry") as Button).pressed.connect(_save_win)
	(run.hud.get_node(^"SaveFailed/Leave") as Button).pressed.connect(go_to_hub.bind(get_tree()))
	run.player.camera.zoom = Vector2(WORLD_ZOOM, WORLD_ZOOM)
	# Shop ranks apply to hub-launched runs only (F6 and tests stay unaffected).
	var progress: Progress = Progress.load_saved()
	progress.apply_upgrades(run)
	run.hud.opening_help = run.tier == 0 and progress.sealed.is_empty()
	var settings: Settings = Settings.load_saved()
	settings.apply_language()
	settings.apply_display(get_window())
	settings.apply_run(run)
	get_window().size_changed.connect(_on_size_changed)
	_on_size_changed()


func _on_finished(victory: bool) -> void:
	if victory:
		_save_win()
		return
	# A defeat keeps half the feathers; the end card says how many (and offers Retry or the hub).
	var earned: int = run.feathers_total()
	var kept: int = earned / 2
	var progress: Progress = Progress.load_saved()
	progress.feathers += kept
	var error: Error = progress.save()
	if error != OK:
		push_error("Could not save feathers (error %d)." % error)
	run.hud.show_feathers(kept, earned, error == OK)


## A win is saved before anything else; only then does the hub show the new relic. If the
## save fails, the player is told and chooses: try again, or return knowingly unsaved.
func _save_win() -> void:
	var progress: Progress = Progress.load_saved()
	progress.record_win(run.sin_index, run.tier)
	progress.feathers += run.feathers_total()
	var error: Error = progress.save()
	if error != OK:
		push_error("Could not save progress (error %d)." % error)
		run.hud.show_save_failed(error)
		return
	run.hud.save_failed.hide()
	run.hud.show_feathers(run.feathers_total(), run.feathers_total(), true)
	Hub.just_sealed = run.sin_index
	# A static callable, so nothing resumes on this Game if the scene is gone by then.
	get_tree().create_timer(WIN_LINGER).timeout.connect(go_to_hub.bind(get_tree()))


func _on_size_changed() -> void:
	layout(Vector2(get_window().size))


## Whole steps of WORLD_SIZE that fit the window (physical pixels); never below 1.
static func scale_for(window: Vector2) -> int:
	return maxi(1, floori(minf(window.x / WORLD_SIZE.x, window.y / WORLD_SIZE.y)))


## UI scale for a window: half the step count, so 1280x720 is 1x.
static func ui_scale_for(window: Vector2) -> float:
	return scale_for(window) * 0.5


## Lays out for a window size in physical pixels. The view covers the window and is scaled
## down by the UI scale, so its buffer has the window's own resolution.
func layout(window: Vector2) -> void:
	var ui: float = ui_scale_for(window)
	if not is_equal_approx(get_window().content_scale_factor, ui):
		get_window().content_scale_factor = ui
	view.scale = Vector2.ONE / ui
	view.position = Vector2.ZERO
	view.size = window
	(view.get_child(0) as SubViewport).size_2d_override = Vector2i((window / ui).ceil())
