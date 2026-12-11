class_name WaveBanner
extends Control
## Minimal vampiric wave display added under the HUD CanvasLayer at runtime:
## persistent top-right wave counter, next-wave countdown during breaks, and
## a brief glowing-white "WAVE n" announcement at each wave start.

const DISPLAY_FONT: FontFile = preload("res://assets/fonts/Cinzel-Bold.ttf")
const BODY_FONT: FontFile = preload("res://assets/fonts/AlegreyaSans-Regular.ttf")

const TEXT_WHITE: Color = Color(0.97, 0.97, 1.0, 1.0)
const TEXT_SUB: Color = Color(0.78, 0.80, 0.86, 0.95)
const GLOW_WHITE: Color = Color(0.92, 0.95, 1.0, 0.5)
const OUTLINE_DARK: Color = Color(0.03, 0.01, 0.05, 0.95)
const BACKING_DARK: Color = Color(0.03, 0.01, 0.05, 0.66)
const RULE_WHITE: Color = Color(0.92, 0.94, 1.0, 0.3)

const ANNOUNCE_FADE_IN: float = 0.22
const ANNOUNCE_HOLD: float = 1.5
const ANNOUNCE_FADE_OUT: float = 0.55

var run: Run
var counter_box: Control
var counter_label: Label
var countdown_label: Label
var announcement_box: Control
var announcement_label: Label
var announced_wave: int = 0
var announcement_tween: Tween

var _shown_wave: int = -1
var _shown_break: bool = false
var _shown_seconds: int = -1


func _ready() -> void:
	name = &"WaveBanner"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	counter_box = Control.new()
	counter_box.name = &"WaveCounter"
	counter_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counter_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	counter_box.offset_left = -226.0
	counter_box.offset_right = -16.0
	counter_box.offset_top = 34.0
	counter_box.offset_bottom = 96.0
	counter_box.draw.connect(_draw_counter_box)
	add_child(counter_box)

	counter_label = Label.new()
	counter_label.name = &"WaveLabel"
	counter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	counter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	counter_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	counter_label.offset_left = 12.0
	counter_label.offset_right = -12.0
	counter_label.offset_top = 4.0
	counter_label.offset_bottom = 32.0
	counter_label.label_settings = _make_settings(DISPLAY_FONT, 18, TEXT_WHITE, 3, 8, 0.42)
	counter_box.add_child(counter_label)

	countdown_label = Label.new()
	countdown_label.name = &"NextWaveLabel"
	countdown_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	countdown_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	countdown_label.offset_left = 12.0
	countdown_label.offset_right = -12.0
	countdown_label.offset_top = 34.0
	countdown_label.offset_bottom = 56.0
	countdown_label.label_settings = _make_settings(BODY_FONT, 14, TEXT_SUB, 2, 6, 0.3)
	countdown_label.visible = false
	counter_box.add_child(countdown_label)

	announcement_box = Control.new()
	announcement_box.name = &"WaveAnnouncement"
	announcement_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	announcement_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	announcement_box.offset_left = -220.0
	announcement_box.offset_right = 220.0
	announcement_box.offset_top = 170.0
	announcement_box.offset_bottom = 226.0
	announcement_box.pivot_offset = Vector2(220.0, 28.0)
	announcement_box.visible = false
	announcement_box.draw.connect(_draw_announcement_box)
	add_child(announcement_box)

	announcement_label = Label.new()
	announcement_label.name = &"Title"
	announcement_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	announcement_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	announcement_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	announcement_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	announcement_label.label_settings = _make_settings(DISPLAY_FONT, 34, TEXT_WHITE, 4, 14, 0.55)
	announcement_box.add_child(announcement_label)

	if is_instance_valid(run):
		if not run.wave_started.is_connected(announce_wave):
			run.wave_started.connect(announce_wave)
		_refresh(true)
		if run.wave > 0 and run.has_landed and not run.ended:
			announce_wave(run.wave)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh(true)


func _process(_delta: float) -> void:
	_refresh(false)


func announce_wave(wave_number: int) -> void:
	if wave_number <= 0:
		return
	announced_wave = wave_number
	announcement_label.text = tr("WAVE %d") % wave_number
	announcement_box.visible = true
	announcement_box.modulate.a = 0.0
	announcement_box.scale = Vector2(0.94, 0.94)
	if announcement_tween != null and announcement_tween.is_valid():
		announcement_tween.kill()
	announcement_tween = announcement_box.create_tween().set_ignore_time_scale()
	announcement_tween.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	announcement_tween.tween_property(announcement_box, ^"modulate:a", 1.0, ANNOUNCE_FADE_IN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	announcement_tween.parallel().tween_property(announcement_box, ^"scale", Vector2.ONE, ANNOUNCE_FADE_IN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	announcement_tween.tween_interval(ANNOUNCE_HOLD)
	announcement_tween.tween_property(announcement_box, ^"modulate:a", 0.0, ANNOUNCE_FADE_OUT).set_trans(Tween.TRANS_SINE)
	announcement_tween.tween_callback(announcement_box.hide)


func _refresh(force: bool) -> void:
	if not is_instance_valid(run) or run.ended or not run.has_landed or run.wave <= 0:
		visible = false
		return
	visible = true
	var on_break: bool = run.in_wave_break and run.wave_time_left > 0.0
	var seconds: int = ceili(run.wave_time_left) if on_break else -1
	if force or run.wave != _shown_wave:
		_shown_wave = run.wave
		counter_label.text = tr("WAVE %d") % run.wave
	if force or on_break != _shown_break or seconds != _shown_seconds:
		var break_changed: bool = force or on_break != _shown_break
		_shown_break = on_break
		_shown_seconds = seconds
		countdown_label.visible = on_break
		if on_break:
			countdown_label.text = "%s  %d" % [tr("NEXT WAVE"), seconds]
		if break_changed:
			counter_box.queue_redraw()
	if force and announcement_box.visible and announced_wave > 0:
		announcement_label.text = tr("WAVE %d") % announced_wave


func _make_settings(font: FontFile, font_size: int, color: Color, outline: int, glow_size: int, glow_alpha: float) -> LabelSettings:
	var settings: LabelSettings = LabelSettings.new()
	settings.font = font
	settings.font_size = font_size
	settings.font_color = color
	settings.outline_size = outline
	settings.outline_color = OUTLINE_DARK
	settings.shadow_size = glow_size
	settings.shadow_offset = Vector2.ZERO
	settings.shadow_color = Color(GLOW_WHITE.r, GLOW_WHITE.g, GLOW_WHITE.b, glow_alpha)
	return settings


func _draw_counter_box() -> void:
	var box_height: float = 60.0 if _shown_break else 36.0
	var rect: Rect2 = Rect2(0.0, 0.0, counter_box.size.x, box_height)
	counter_box.draw_rect(rect, BACKING_DARK)
	counter_box.draw_line(Vector2(0.0, 0.0), Vector2(rect.size.x, 0.0), RULE_WHITE, 1.0, true)
	counter_box.draw_line(Vector2(0.0, rect.size.y), Vector2(rect.size.x, rect.size.y), RULE_WHITE, 1.0, true)
	counter_box.draw_line(Vector2(rect.size.x - 1.0, 0.0), Vector2(rect.size.x - 1.0, rect.size.y), Color(GLOW_WHITE.r, GLOW_WHITE.g, GLOW_WHITE.b, 0.45), 1.5, true)


func _draw_announcement_box() -> void:
	var w: float = announcement_box.size.x
	var h: float = announcement_box.size.y
	announcement_box.draw_rect(Rect2(40.0, 2.0, w - 80.0, h - 4.0), Color(BACKING_DARK.r, BACKING_DARK.g, BACKING_DARK.b, 0.56))
	announcement_box.draw_line(Vector2(24.0, 2.0), Vector2(w - 24.0, 2.0), RULE_WHITE, 1.0, true)
	announcement_box.draw_line(Vector2(24.0, h - 2.0), Vector2(w - 24.0, h - 2.0), RULE_WHITE, 1.0, true)
	# Minimal vampiric diamond tips at the rule ends.
	for x: float in [24.0, w - 24.0]:
		var cy: float = h * 0.5
		announcement_box.draw_colored_polygon(PackedVector2Array([
			Vector2(x, cy - 3.0), Vector2(x + 3.0, cy), Vector2(x, cy + 3.0), Vector2(x - 3.0, cy),
		]), Color(GLOW_WHITE.r, GLOW_WHITE.g, GLOW_WHITE.b, 0.55))
