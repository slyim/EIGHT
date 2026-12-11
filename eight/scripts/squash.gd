class_name Squash
extends Node
## Squash and stretch for the creature sprite it sits under (issue #14): a stretch on a dash,
## charge, take-off or attack, a squash on landing or on a hit, and a soft breathe while the
## idle animation plays. It scales about the feet (through the sprite's offset) and touches
## only the sprite's scale and offset, never the body or its collision shape. Other scripts
## may still set those two; the squash then builds on their new value. It connects itself to
## the creature's dashed/jumped/attacked (stretch) and landed/hurt/hit (squash) signals where
## they exist, and runs on the game clock, so hit-stop holds the pose and pause stops it.

const STRETCH_SIGNALS: Array[StringName] = [&"dashed", &"jumped", &"attacked"]
const SQUASH_SIGNALS: Array[StringName] = [&"landed", &"hurt", &"hit"]

## How much taller (and thinner) a stretch makes the sprite at its peak.
@export_range(0.0, 0.5, 0.01) var stretch_amount: float = 0.16
## How much shorter (and wider) a squash makes the sprite at its peak.
@export_range(0.0, 0.5, 0.01) var squash_amount: float = 0.18
## Height change of the idle breathe; 0 turns it off.
@export_range(0.0, 0.1, 0.005) var breathe_amount: float = 0.025
## Seconds per breath.
@export_range(0.2, 5.0, 0.1) var breathe_period: float = 1.8
## The spring back to rest: higher stiffness is snappier, lower damping wobbles longer.
@export_range(10.0, 1000.0, 1.0) var stiffness: float = 300.0
@export_range(0.0, 60.0, 0.5) var damping: float = 16.0

## Current deformation: above 0 stretches, below 0 squashes.
var amount: float = 0.0
var amount_speed: float = 0.0
var breathe_time: float = 0.0
var sprite: AnimatedSprite2D
var base_scale: Vector2
var base_offset: Vector2
var written_scale: Vector2
var written_offset: Vector2


func _ready() -> void:
	sprite = get_parent() as AnimatedSprite2D
	process_priority = 100 # After the creature has moved its sprite this frame.
	base_scale = sprite.scale
	base_offset = sprite.offset
	written_scale = base_scale
	written_offset = base_offset
	sprite.animation_changed.connect(set_process.bind(true))
	var creature: Node = sprite.get_parent()
	for info: Dictionary in creature.get_signal_list():
		var event: StringName = info["name"]
		var react: Callable = stretch if event in STRETCH_SIGNALS else squash if event in SQUASH_SIGNALS else Callable()
		if react.is_valid():
			var args: int = info["args"].size()
			creature.connect(event, react.unbind(args) if args > 0 else react)


func stretch() -> void:
	amount = stretch_amount
	amount_speed = 0.0
	set_process(true)


func squash() -> void:
	amount = -squash_amount
	amount_speed = 0.0
	set_process(true)


func _process(delta: float) -> void:
	var step: float = minf(delta, 0.05)
	amount_speed -= (stiffness * amount + damping * amount_speed) * step
	amount += amount_speed * step
	var deform: float = amount
	if breathe_amount > 0.0 and sprite.animation == &"idle":
		breathe_time += step
		deform += breathe_amount * sin(breathe_time * TAU / breathe_period)
	elif absf(amount) < 0.001 and absf(amount_speed) < 0.01:
		amount = 0.0
		amount_speed = 0.0
		deform = 0.0
		set_process(false)
	_apply(deform)


## Scales by 1 + deform in height (and about half the opposite in width) with the feet fixed.
func _apply(deform: float) -> void:
	if sprite.scale != written_scale:
		base_scale = sprite.scale
	if sprite.offset != written_offset:
		base_offset = sprite.offset
	var factor: Vector2 = Vector2(1.0 - deform * 0.5, 1.0 + deform)
	var feet: float = 0.0
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(sprite.animation):
		var frame: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		feet = frame.get_height() * 0.5 if frame != null else 0.0
	written_scale = base_scale * factor
	written_offset = Vector2(base_offset.x, (feet + base_offset.y) / factor.y - feet)
	sprite.scale = written_scale
	sprite.offset = written_offset
