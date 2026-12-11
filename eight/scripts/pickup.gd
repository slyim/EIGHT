class_name Pickup
extends AnimatedSprite2D
## PLACEHOLDER collectible sprite: experience, life, an item, a weapon evolution (the item
## art, tinted by weapon: mint for the spear, violet for the bow), a side-weapon relic (gold),
## or a feather (the shop's currency, with its own pixel feather art).

signal collected(pickup: Pickup)

enum Kind { XP, HEART, ITEM, EVOLUTION, RELIC, FEATHER }

const COLLECT_RADIUS: float = 26.0
const FRAMES: Array[SpriteFrames] = [
	preload("res://assets/art/traced/pickup_xp.tres"),
	preload("res://assets/art/traced/pickup_life.tres"),
	preload("res://assets/art/traced/pickup_item.tres"),
	preload("res://assets/art/traced/pickup_item.tres"),
	preload("res://assets/art/traced/pickup_item.tres"),
	preload("res://assets/art/traced/pickup_feather.tres"),
]
## Side-weapon relic tint (gold).
const RELIC_TINT: Color = Color(1.0, 0.85, 0.45, 1.0)
## Evolution tint per MountedPlayer.Weapon.
const EVOLUTION_TINTS: Array[Color] = [Color(0.6, 1.0, 0.9, 1.0), Color(0.78, 0.6, 1.0, 1.0)]

## PLACEHOLDER light per kind, in Kind order (alpha is energy / 4), and its reach in px.
const LIGHTS: Array[Color] = [Color(0.447, 0.604, 0.631, 0.3), Color(0.9, 0.3, 0.4, 0.35), Color(0.902, 0.886, 0.62, 0.45), Color(0.6, 1.0, 0.9, 0.55), Color(1.0, 0.85, 0.45, 0.55), Color(1.0, 0.95, 0.7, 0.4)]
const LIGHT_RADIUS: float = 44.0

var kind: Kind = Kind.XP
var value: int = 1
## ITEM: index into Run.ITEMS. EVOLUTION: the MountedPlayer.Weapon it evolves.
var item_index: int = -1
var target: MountedPlayer
var attracted: bool = false
var pull_speed: float = 160.0
var managed: bool = false
var anim_phase: int = 0
var anim_frames: int = 1


func _ready() -> void:
	sprite_frames = FRAMES[kind]
	material = preload("res://shaders/pickup_light.tres")
	set_meta(&"light", LIGHTS[kind])
	set_meta(&"light_radius", LIGHT_RADIUS)
	add_to_group(&"light")
	# Always 2x so every art pixel matches; bigger drops need bigger art to read bigger.
	scale = Vector2(2.0, 2.0)
	if kind == Kind.EVOLUTION:
		self_modulate = EVOLUTION_TINTS[item_index]
	elif kind == Kind.RELIC:
		self_modulate = RELIC_TINT
	animation = &"idle"
	anim_frames = maxi(1, sprite_frames.get_frame_count(&"idle"))
	anim_phase = randi() % anim_frames
	frame = anim_phase
	# Run drives animation and pull in batch when spawned through Run.spawn_pickup.
	if managed:
		set_physics_process(false)
	else:
		play(&"idle")
		frame = anim_phase


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target) or target.is_dead:
		return
	# Life is left on the ground while the player is at full health.
	if kind == Kind.HEART and target.health >= target.max_health:
		return
	var offset: Vector2 = target.global_position - global_position
	var dist2: float = offset.length_squared()
	if dist2 <= COLLECT_RADIUS * COLLECT_RADIUS:
		collected.emit(self)
		queue_free()
		return
	# Items and evolutions must be walked over; experience and life are pulled in.
	if not attracted and (kind == Kind.XP or kind == Kind.HEART or kind == Kind.FEATHER) and dist2 <= target.pickup_radius * target.pickup_radius:
		attracted = true
	if attracted:
		var distance: float = sqrt(dist2)
		pull_speed += 900.0 * delta
		if distance > 0.0001:
			global_position += offset / distance * minf(distance, pull_speed * delta)
