class_name Hub
extends Control
## The pentagram: the game's main menu. The seven sins sit evenly on the outer ring; entering
## one opens its map. Each sealed sin's relic glows on its pedestal and a white chord joins it to
## the center, where Satan waits until all seven relics are in place. One difficulty picker (< >,
## or D) sets the tier for every map; each node shows that tier and its hardest tier beaten
## (BEST). Vector UI drawn by Godot from the shared theme; the pentagram geometry is code-drawn,
## not art.

## Set by Game when a map is won, so the hub can play the sealing shockwave once.
static var just_sealed: int = -1

const NUMERALS: Array[String] = ["I", "II", "III", "IV", "V", "VI", "VII"]
## Ring order, slot by slot (I at the top, then clockwise): the owner puts Wrath (Kerberos) first
## and Pride sixth. Sin indices, saves, and scenes keep their own order.
const RING_ORDER: Array[int] = [5, 1, 2, 3, 4, 0, 6]
## Ring radius in UI units (the UI scales with the window).
const RING_RADIUS: float = 232.0
const PEDESTAL_INSET: float = 78.0
## Thin white lines on black, blood crimson once Satan can be summoned.
const WHITE: Color = Color(0.965, 0.949, 0.957, 1.0)
const DIM: Color = Color(0.965, 0.949, 0.957, 0.28)
const CRIMSON: Color = Color(0.702, 0.078, 0.173, 1.0)
const STONE: Color = Color(0.11, 0.0784, 0.098, 1.0)

var progress: Progress
var sin_buttons: Array[Button] = []
var satan_button: Button
## 0..1 while the sealing shockwave expands from the newly sealed sin.
var seal_wave: float = 0.0:
	set(value):
		seal_wave = value
		pentagram.queue_redraw()
var sealed_now: int = -1
var preview_map: int = -1
var portrait_tween: Tween

@onready var pentagram: Control = $Pentagram
@onready var tier_down: Button = $Difficulty/Box/Row/Down
@onready var tier_up: Button = $Difficulty/Box/Row/Up
@onready var tier_label: Label = $Difficulty/Box/Row/Tier


const FEATHER_ART: SpriteFrames = preload("res://assets/art/traced/ui_feather.tres")


func _ready() -> void:
	UiMotion.watch(self)
	var settings: Settings = Settings.load_saved()
	settings.apply_language()
	settings.apply_display(get_window())
	progress = Progress.load_saved()
	($Feathers as Label).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	($Version as Label).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tier_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# 16 px art at 32 UI units: two units per art pixel, the same pixel size as the world.
	($FeatherIcon as TextureRect).texture = FEATHER_ART.get_frame_texture(&"idle", 0)
	GlassArt.dress($Rider/Angel)
	GlassArt.dress($Mount/Buffalo)
	GlassArt.dress($PortraitPanel/Box/Art)
	for index: int in range(Run.SATAN):
		var button: Button = Button.new()
		button.name = "Sin%d" % (index + 1)
		button.focus_mode = Control.FOCUS_ALL
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.custom_minimum_size = Vector2(136.0, 62.0)
		button.add_theme_font_size_override(&"font_size", 16)
		button.pressed.connect(enter_sin.bind(index))
		button.mouse_entered.connect(preview_boss.bind(index))
		button.focus_entered.connect(preview_boss.bind(index))
		button.mouse_exited.connect(preview_exited.bind(index))
		button.focus_exited.connect(preview_exited.bind(index))
		add_child(button)
		sin_buttons.append(button)
	satan_button = Button.new()
	satan_button.name = &"Satan"
	satan_button.focus_mode = Control.FOCUS_ALL
	satan_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	satan_button.custom_minimum_size = Vector2(190.0, 70.0)
	satan_button.add_theme_font_size_override(&"font_size", 20)
	satan_button.pressed.connect(summon_satan)
	satan_button.mouse_entered.connect(preview_boss.bind(Run.SATAN))
	satan_button.focus_entered.connect(preview_boss.bind(Run.SATAN))
	satan_button.mouse_exited.connect(preview_exited.bind(Run.SATAN))
	satan_button.focus_exited.connect(preview_exited.bind(Run.SATAN))
	add_child(satan_button)
	tier_down.pressed.connect(step_tier.bind(-1))
	tier_up.pressed.connect(step_tier.bind(1))
	($Guide as Button).pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/how_to_play.tscn"))
	($Quit as Button).pressed.connect(get_tree().quit)
	($Shop as Button).pressed.connect(open_shop)
	($Settings as Button).pressed.connect(open_settings)
	($About as Button).pressed.connect(open_about)
	pentagram.draw.connect(_draw_pentagram)
	_refresh()
	resized.connect(_layout)
	get_window().size_changed.connect(_on_size_changed)
	_on_size_changed()
	_layout()
	# Theatrical entrance: the nodes deal in around the ring, then a fresh seal ripples out.
	for index: int in range(sin_buttons.size()):
		_pop_in(sin_buttons[index], 0.1 + RING_ORDER.find(index) * 0.06)
	_pop_in(satan_button, 0.1 + sin_buttons.size() * 0.06)
	if just_sealed >= 0 and just_sealed < Run.SATAN and progress.sealed.has(just_sealed):
		sealed_now = just_sealed
		var tween: Tween = create_tween().set_ignore_time_scale()
		tween.tween_property(self, ^"seal_wave", 1.0, 1.4).set_delay(0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	just_sealed = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and progress != null and satan_button != null:
		_refresh()
		if preview_map >= 0:
			($PortraitPanel/Box/PortraitTitle as Label).text = tr(GlassArt.BOSS_NAMES[preview_map])


## The UI scale follows the window like the game's (half the world's whole-number scale).
func _on_size_changed() -> void:
	var ui: float = Game.ui_scale_for(Vector2(get_window().size))
	if not is_equal_approx(get_window().content_scale_factor, ui):
		get_window().content_scale_factor = ui


## Moves the one picker that sets every map's tier, within the open tiers, and saves it.
func step_tier(step: int) -> void:
	_pick(clampi(progress.tier + step, 0, progress.max_tier()))


## Keyboard: the next open tier, wrapping back to the first.
func cycle_tier() -> void:
	_pick((progress.tier + 1) % (progress.max_tier() + 1))


func _pick(tier: int) -> void:
	if tier == progress.tier:
		return
	progress.tier = tier
	var error: Error = progress.save()
	if error != OK:
		push_error("Could not save the difficulty tier (error %d)." % error)
	_refresh()


func _tier_name(tier: int) -> String:
	return tr(Run.TIERS[tier]["name"])


func _refresh() -> void:
	($Feathers as Label).text = tr("FEATHERS  %d") % progress.feathers
	($Version as Label).text = tr("ALPHA  v%s") % ProjectSettings.get_setting(&"application/config/version", "0.1")
	for index: int in range(sin_buttons.size()):
		var beaten: String = tr("BEST %s") % _tier_name(progress.best[index]) if progress.best.has(index) else tr("ENTER  [%d]") % (RING_ORDER.find(index) + 1)
		sin_buttons[index].text = "%s  %s\n%s\n%s" % [NUMERALS[RING_ORDER.find(index)], tr(Run.BOSSES[index]["name"]), _tier_name(progress.tier), beaten]
	var relics: int = progress.sealed.size()
	satan_button.disabled = not progress.satan_unlocked()
	var tier_line: String = _tier_name(progress.tier)
	if progress.satan_defeated:
		satan_button.text = tr("SATAN HAS FALLEN\n%s  ·  BEST %s\nSUMMON AGAIN  [S]") % [tier_line, _tier_name(progress.best.get(Run.SATAN, 0))]
	elif progress.satan_unlocked():
		satan_button.text = tr("SUMMON SATAN\n%s\n[S]") % tier_line
	else:
		satan_button.text = tr("SATAN\n%d / %d RELICS") % [relics, Run.SATAN]
	tier_label.text = _tier_name(progress.tier)
	tier_down.disabled = progress.tier == 0
	tier_up.disabled = progress.tier >= progress.max_tier()
	_layout()


func ring_center() -> Vector2:
	return size * 0.5 + Vector2(0.0, 52.0)


## Where sin index sits on the ring: its RING_ORDER slot, the first at the top, then clockwise.
func sin_point(index: int, radius: float = RING_RADIUS) -> Vector2:
	return ring_center() + Vector2.from_angle(-PI * 0.5 + TAU * RING_ORDER.find(index) / Run.SATAN) * radius


func _layout() -> void:
	for index: int in range(sin_buttons.size()):
		var button: Button = sin_buttons[index]
		button.size = button.get_combined_minimum_size()
		button.position = (sin_point(index) - button.size * 0.5).round()
		button.pivot_offset = button.size * 0.5
	satan_button.size = satan_button.get_combined_minimum_size()
	satan_button.position = (ring_center() - satan_button.size * 0.5).round()
	satan_button.pivot_offset = satan_button.size * 0.5
	pentagram.queue_redraw()


func preview_boss(map: int) -> void:
	if not GlassArt.has_boss_art(map):
		hide_boss_preview()
		return
	var panel: PanelContainer = $PortraitPanel
	var changed: bool = preview_map != map or not panel.visible
	preview_map = map
	if not changed:
		return
	if portrait_tween != null and portrait_tween.is_valid():
		portrait_tween.kill()
	($PortraitPanel/Box/Art as TextureRect).texture = load(GlassArt.BOSS_ART[map]) as Texture2D
	($PortraitPanel/Box/PortraitTitle as Label).text = tr(GlassArt.BOSS_NAMES[map])
	var home_x: float = size.x - 16.0 - panel.size.x
	panel.position.x = home_x + 28.0
	panel.modulate.a = 0.0
	panel.show()
	portrait_tween = panel.create_tween().set_ignore_time_scale()
	portrait_tween.set_parallel(true)
	portrait_tween.tween_property(panel, ^"modulate:a", 1.0, 0.22)
	portrait_tween.tween_property(panel, ^"position:x", home_x, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func preview_exited(map: int) -> void:
	var button: Button = satan_button if map == Run.SATAN else sin_buttons[map]
	if preview_map == map and not button.is_hovered() and not button.has_focus():
		hide_boss_preview()


func hide_boss_preview() -> void:
	var panel: PanelContainer = $PortraitPanel
	preview_map = -1
	if not panel.visible:
		return
	if portrait_tween != null and portrait_tween.is_valid():
		portrait_tween.kill()
	portrait_tween = panel.create_tween().set_ignore_time_scale()
	portrait_tween.set_parallel(true)
	portrait_tween.tween_property(panel, ^"modulate:a", 0.0, 0.16)
	portrait_tween.tween_property(panel, ^"position:x", size.x - 16.0 - panel.size.x + 28.0, 0.18)
	portrait_tween.chain().tween_callback(panel.hide)


func _unhandled_input(event: InputEvent) -> void:
	if has_node(^"SettingsPanel") or has_node(^"AboutPanel"):
		return # The open panel has the keys; the realm shortcuts stay closed.
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var index: int = key.physical_keycode - KEY_1
	if key.physical_keycode == KEY_D:
		get_viewport().set_input_as_handled()
		cycle_tier()
	elif index >= 0 and index < Run.SATAN:
		get_viewport().set_input_as_handled()
		enter_sin(RING_ORDER[index])
	elif key.physical_keycode == KEY_S:
		get_viewport().set_input_as_handled()
		summon_satan()
	elif key.physical_keycode == KEY_B:
		get_viewport().set_input_as_handled()
		open_shop()


func open_settings() -> SettingsPanel:
	var panel: SettingsPanel = (load("res://scenes/settings_panel.tscn") as PackedScene).instantiate() as SettingsPanel
	add_child(panel)
	return panel


func open_about() -> AboutPanel:
	if has_node(^"AboutPanel"):
		return $AboutPanel as AboutPanel
	hide_boss_preview()
	var panel: AboutPanel = (load("res://scenes/about_panel.tscn") as PackedScene).instantiate() as AboutPanel
	add_child(panel)
	return panel


func open_shop() -> void:
	get_tree().change_scene_to_file("res://scenes/shop.tscn")


func enter_sin(index: int) -> void:
	Game.start_map(get_tree(), index, progress.tier, randf() < Run.SCORCHED_CHANCE)


## Only with all seven relics on their pedestals.
func summon_satan() -> void:
	if progress.satan_unlocked():
		Game.start_map(get_tree(), Run.SATAN, progress.tier, randf() < Run.SCORCHED_CHANCE)


func _pop_in(control: Control, delay: float) -> void:
	UiMotion.pop_in(control, delay, 0.24)


## A line with a soft glow: wide faint strokes under a crisp one.
func _glow_line(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	pentagram.draw_line(from, to, Color(color, color.a * 0.15), width + 8.0, true)
	pentagram.draw_line(from, to, Color(color, color.a * 0.3), width + 3.0, true)
	pentagram.draw_line(from, to, color, width, true)


func _draw_pentagram() -> void:
	var center: Vector2 = ring_center()
	# Outer circle: a thin white line with a faint glow.
	pentagram.draw_arc(center, RING_RADIUS, 0.0, TAU, 160, Color(WHITE, 0.04), 8.0, true)
	pentagram.draw_arc(center, RING_RADIUS, 0.0, TAU, 160, DIM, 1.0, true)
	# The pentagram inside it: every second point of five.
	var star_radius: float = RING_RADIUS - PEDESTAL_INSET - 34.0
	for index: int in range(5):
		var from: Vector2 = center + Vector2.from_angle(-PI * 0.5 + TAU * index / 5.0) * star_radius
		var to: Vector2 = center + Vector2.from_angle(-PI * 0.5 + TAU * (index + 2) / 5.0) * star_radius
		_glow_line(from, to, CRIMSON if progress.satan_unlocked() else DIM, 1.0)
	pentagram.draw_arc(center, star_radius, 0.0, TAU, 120, Color(WHITE, 0.16), 1.0, true)
	# Pedestals between each sin and the center; a sealed sin's relic glows on it with a chord
	# to Satan. Sealed pedestals are also marked by shape (a relic), not only by color.
	for index: int in range(Run.SATAN):
		var at: Vector2 = sin_point(index, RING_RADIUS - PEDESTAL_INSET)
		pentagram.draw_rect(Rect2(at + Vector2(-16.0, 6.0), Vector2(32.0, 10.0)), STONE)
		pentagram.draw_rect(Rect2(at + Vector2(-10.0, 0.0), Vector2(20.0, 8.0)), STONE.lightened(0.15))
		if progress.sealed.has(index):
			_glow_line(at, center, Color(WHITE, 0.5), 1.0)
			var relic: PackedVector2Array = [at + Vector2(0.0, -22.0), at + Vector2(9.0, -10.0), at + Vector2(0.0, 2.0), at + Vector2(-9.0, -10.0)]
			pentagram.draw_circle(at + Vector2(0.0, -10.0), 16.0, Color(WHITE, 0.08))
			pentagram.draw_colored_polygon(relic, WHITE)
	# The sealing shockwave from the newly sealed sin.
	if sealed_now >= 0 and seal_wave > 0.0 and seal_wave < 1.0:
		var origin: Vector2 = sin_point(sealed_now, RING_RADIUS - PEDESTAL_INSET)
		pentagram.draw_arc(origin, 20.0 + 260.0 * seal_wave, 0.0, TAU, 96, Color(WHITE, 1.0 - seal_wave), 2.0, true)
