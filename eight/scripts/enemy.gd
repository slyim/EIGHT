class_name Enemy
extends CharacterBody2D
## PLACEHOLDER horde enemy: placeholder sprite and test stats, not an enemy design.

signal died(enemy: Enemy)
signal hit(enemy: Enemy)
## Every hit: how much (the weapon's damage) and whether it was a finisher or evolved strike.
signal damaged(enemy: Enemy, amount: int, heavy: bool)

## Sin glow: every cream pixel of the sprite glows red, and the sprite is a small red light.
const EYE_MATERIAL: ShaderMaterial = preload("res://shaders/eyes.tres")
const FLASH_COLOR: Color = Color(3.0, 3.0, 3.0, 1.0)
## Shared spatial-grid soft separation (built once every two physics frames for all active enemies).
const SEPARATION_CELL: float = 48.0
const INV_SEPARATION_CELL: float = 1.0 / SEPARATION_CELL
const SEPARATION_STRENGTH: float = 200.0
const BOSS_PUSH_STRENGTH: float = 260.0
const MAX_SEPARATION_SPEED: float = 180.0
const MAX_SEPARATION_SPEED_SQ: float = MAX_SEPARATION_SPEED * MAX_SEPARATION_SPEED
const CELL_WALK_CAP: int = 3
const NEIGHBOR_PUSH_CAP: int = 2
const GRID_DIM: int = 88
const GRID_SIZE: int = GRID_DIM * GRID_DIM
const GRID_ORIGIN: float = -2112.0

static var _active_horde: Array[Enemy] = []
static var _active_bosses: Array[Enemy] = []
static var _shared_frame: int = -1
static var _sep_frame: int = -10
static var _sep_dirty: bool = false
static var _anim_time: float = 0.0
static var _anim_step_accum: float = 0.0
static var _grid_head: PackedInt32Array = PackedInt32Array()
static var _touched_cells: PackedInt32Array = PackedInt32Array()
static var _touched_count: int = 0
static var _next_idx: PackedInt32Array = PackedInt32Array()
static var _px: PackedFloat32Array = PackedFloat32Array()
static var _py: PackedFloat32Array = PackedFloat32Array()
static var _pr: PackedFloat32Array = PackedFloat32Array()
static var _sx: PackedFloat32Array = PackedFloat32Array()
static var _sy: PackedFloat32Array = PackedFloat32Array()
static var _flags: PackedByteArray = PackedByteArray()
static var _cx: PackedInt32Array = PackedInt32Array()
static var _cy: PackedInt32Array = PackedInt32Array()

@export_range(1, 5000, 1) var max_health: int = 2
@export_range(0.0, 600.0, 5.0) var speed: float = 105.0
@export_range(0, 100, 1) var contact_damage: int = 1
@export_range(0, 500, 1) var xp_value: int = 1
@export_range(4.0, 120.0, 1.0) var radius: float = 14.0
@export_range(0.0, 1000.0, 10.0) var knockback_strength: float = 240.0
@export var frames: SpriteFrames

## True for flying enemies (physics layer 5): they ignore walls, and their attacks
## reach an airborne player where ground attacks miss.
var flying: bool = false
var target: MountedPlayer
var health: int = 0
var hit_flash: float = 0.0
var knockback: Vector2 = Vector2.ZERO
var separation: Vector2 = Vector2.ZERO
## The last blow met a raised guard (a shielder's or a guarding boss's): piercing weapons stop.
var blocked_last: bool = false
var _anim_phase: int = 0
var _anim_frames: int = 1
var _anim_fps: float = 8.0
var _registry_index: int = -1
var _registered_as_boss: bool = false

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	health = max_health
	max_slides = 2
	(collision_shape.shape as CircleShape2D).radius = radius
	if frames != null:
		sprite.sprite_frames = frames
		# The colour key uses the unmodulated texture, so flashes/tints cannot turn eyes white.
		sprite.material = EYE_MATERIAL
		sprite.add_to_group(&"light")
		var anim: StringName = _base_animation()
		sprite.animation = anim
		_anim_frames = maxi(1, sprite.sprite_frames.get_frame_count(anim))
		_anim_fps = maxf(1.0, sprite.sprite_frames.get_animation_speed(anim))
		_anim_phase = randi() % _anim_frames
		sprite.frame = _anim_phase
		if _is_heavy_boss():
			sprite.play(anim)
			sprite.frame = _anim_phase
	_register_active()


func _exit_tree() -> void:
	_unregister_active()


func _is_heavy_boss() -> bool:
	return false


func _pushes_horde() -> bool:
	return false


func _register_active() -> void:
	if _registry_index >= 0:
		return
	_registered_as_boss = _is_heavy_boss()
	var list: Array[Enemy] = _active_bosses if _registered_as_boss else _active_horde
	_registry_index = list.size()
	list.append(self)
	_sep_dirty = true


func _unregister_active() -> void:
	if _registry_index < 0:
		return
	var list: Array[Enemy] = _active_bosses if _registered_as_boss else _active_horde
	while not list.is_empty() and not is_instance_valid(list[list.size() - 1]):
		list.pop_back()
	var last_idx: int = list.size() - 1
	if _registry_index <= last_idx and list[_registry_index] == self:
		if _registry_index != last_idx:
			var moved: Enemy = list[last_idx]
			list[_registry_index] = moved
			moved._registry_index = _registry_index
		list.pop_back()
	_registry_index = -1


static func _compact_active(list: Array[Enemy]) -> void:
	var write: int = 0
	for read: int in range(list.size()):
		var item: Enemy = list[read]
		if is_instance_valid(item):
			if write != read:
				list[write] = item
			item._registry_index = write
			write += 1
	if write < list.size():
		list.resize(write)


static func _step_shared(delta: float) -> void:
	var frame: int = Engine.get_physics_frames()
	if frame == _shared_frame:
		return
	_shared_frame = frame
	_anim_time += delta
	_anim_step_accum += delta
	var update_anim: bool = _anim_step_accum >= 0.066
	if update_anim:
		_anim_step_accum = 0.0
	var update_sep: bool = _sep_dirty or (frame - _sep_frame) >= 2
	if not update_anim and not update_sep:
		return
	_compact_active(_active_horde)
	var count: int = _active_horde.size()
	if count == 0:
		return
	if update_anim and not update_sep:
		for idx: int in range(count):
			var enemy: Enemy = _active_horde[idx]
			if enemy.health > 0 and enemy._anim_frames > 1:
				var next_frame: int = (enemy._anim_phase + int(_anim_time * enemy._anim_fps)) % enemy._anim_frames
				if enemy.sprite.frame != next_frame:
					enemy.sprite.frame = next_frame
		return
	_sep_frame = frame
	_sep_dirty = false
	if _grid_head.is_empty():
		_grid_head.resize(GRID_SIZE)
		_grid_head.fill(-1)
	if _next_idx.size() < count:
		_next_idx.resize(count)
		_touched_cells.resize(count)
		_px.resize(count)
		_py.resize(count)
		_pr.resize(count)
		_sx.resize(count)
		_sy.resize(count)
		_flags.resize(count)
		_cx.resize(count)
		_cy.resize(count)
	for t: int in range(_touched_count):
		_grid_head[_touched_cells[t]] = -1
	_touched_count = 0
	var common_parent: Node = _active_horde[0].get_parent()
	var single_parent: bool = true
	for idx: int in range(count):
		var enemy: Enemy = _active_horde[idx]
		_sx[idx] = 0.0
		_sy[idx] = 0.0
		if enemy.health <= 0:
			_next_idx[idx] = -2
			continue
		if update_anim and enemy._anim_frames > 1:
			var next_frame: int = (enemy._anim_phase + int(_anim_time * enemy._anim_fps)) % enemy._anim_frames
			if enemy.sprite.frame != next_frame:
				enemy.sprite.frame = next_frame
		if single_parent and enemy.get_parent() != common_parent:
			single_parent = false
		var pos: Vector2 = enemy.position if single_parent else enemy.global_position
		var cx: int = clampi(int(floorf((pos.x - GRID_ORIGIN) * INV_SEPARATION_CELL)), 0, GRID_DIM - 1)
		var cy: int = clampi(int(floorf((pos.y - GRID_ORIGIN) * INV_SEPARATION_CELL)), 0, GRID_DIM - 1)
		_px[idx] = pos.x
		_py[idx] = pos.y
		_pr[idx] = enemy.radius
		_flags[idx] = (1 if enemy.flying else 0) | (2 if enemy.speed > 0.0 else 0)
		_cx[idx] = cx
		_cy[idx] = cy
		var cell: int = cx + cy * GRID_DIM
		var head: int = _grid_head[cell]
		if head == -1:
			_touched_cells[_touched_count] = cell
			_touched_count += 1
		_next_idx[idx] = head
		_grid_head[cell] = idx
	# Symmetric half-neighborhood pair pass: each nearby pair is tested at most once, capped per cell.
	for idx: int in range(count):
		if _next_idx[idx] == -2:
			continue
		var ax: float = _px[idx]
		var ay: float = _py[idx]
		var ar: float = _pr[idx]
		var af: int = _flags[idx]
		var a_fly: int = af & 1
		var a_moves: bool = (af & 2) != 0
		var a_parent: Node = null if single_parent else _active_horde[idx].get_parent()
		var cx: int = _cx[idx]
		var cy: int = _cy[idx]
		var cell: int = cx + cy * GRID_DIM
		var pushes: int = 0
		for pass_i: int in range(5):
			var j: int = -1
			if pass_i == 0:
				j = _next_idx[idx]
			elif pass_i == 1:
				if cx + 1 < GRID_DIM:
					j = _grid_head[cell + 1]
			elif pass_i == 2:
				if cy + 1 < GRID_DIM and cx > 0:
					j = _grid_head[cell + GRID_DIM - 1]
			elif pass_i == 3:
				if cy + 1 < GRID_DIM:
					j = _grid_head[cell + GRID_DIM]
			else:
				if cy + 1 < GRID_DIM and cx + 1 < GRID_DIM:
					j = _grid_head[cell + GRID_DIM + 1]
			var steps: int = 0
			while j >= 0 and steps < CELL_WALK_CAP:
				var bf: int = _flags[j]
				if (bf & 1) == a_fly:
					var b_moves: bool = (bf & 2) != 0
					if (a_moves or b_moves) and (single_parent or a_parent == _active_horde[j].get_parent()):
						var dx: float = ax - _px[j]
						var dy: float = ay - _py[j]
						var min_d: float = ar + _pr[j]
						var dist2: float = dx * dx + dy * dy
						if dist2 < min_d * min_d:
							var px: float
							var py: float
							if dist2 < 0.0001:
								var angle: float = float(idx) * 2.3999632
								px = cos(angle) * SEPARATION_STRENGTH
								py = sin(angle) * SEPARATION_STRENGTH
							else:
								var dist: float = sqrt(dist2)
								var scale_f: float = ((min_d - dist) / min_d) * SEPARATION_STRENGTH / dist
								px = dx * scale_f
								py = dy * scale_f
							if a_moves:
								_sx[idx] += px
								_sy[idx] += py
							if b_moves:
								_sx[j] -= px
								_sy[j] -= py
							pushes += 1
							if pushes >= NEIGHBOR_PUSH_CAP:
								break
				j = _next_idx[j]
				steps += 1
			if pushes >= NEIGHBOR_PUSH_CAP:
				break
	# Bosses push ground horde enemies out of their body radius, but are never pushed back.
	_compact_active(_active_bosses)
	for boss: Enemy in _active_bosses:
		if boss.health > 0 and boss._pushes_horde():
			var bpos: Vector2 = boss.position if single_parent and boss.get_parent() == common_parent else boss.global_position
			var br: float = boss.radius
			var b_parent: Node = boss.get_parent()
			var reach: float = br + 24.0
			var min_cx: int = clampi(int(floorf((bpos.x - reach - GRID_ORIGIN) * INV_SEPARATION_CELL)), 0, GRID_DIM - 1)
			var max_cx: int = clampi(int(floorf((bpos.x + reach - GRID_ORIGIN) * INV_SEPARATION_CELL)), 0, GRID_DIM - 1)
			var min_cy: int = clampi(int(floorf((bpos.y - reach - GRID_ORIGIN) * INV_SEPARATION_CELL)), 0, GRID_DIM - 1)
			var max_cy: int = clampi(int(floorf((bpos.y + reach - GRID_ORIGIN) * INV_SEPARATION_CELL)), 0, GRID_DIM - 1)
			for gy: int in range(min_cy, max_cy + 1):
				var row: int = gy * GRID_DIM
				for gx: int in range(min_cx, max_cx + 1):
					var h_idx: int = _grid_head[gx + row]
					while h_idx >= 0:
						var hf: int = _flags[h_idx]
						if (hf & 1) == 0 and (hf & 2) != 0 and (b_parent == common_parent if single_parent else _active_horde[h_idx].get_parent() == b_parent):
							var dx: float = _px[h_idx] - bpos.x
							var dy: float = _py[h_idx] - bpos.y
							var min_d: float = br + _pr[h_idx]
							var dist2: float = dx * dx + dy * dy
							if dist2 < min_d * min_d:
								if dist2 < 0.0001:
									var angle: float = float(h_idx + 1) * 2.3999632
									_sx[h_idx] += cos(angle) * BOSS_PUSH_STRENGTH
									_sy[h_idx] += sin(angle) * BOSS_PUSH_STRENGTH
								else:
									var dist: float = sqrt(dist2)
									var scale_f: float = ((min_d - dist) / min_d) * BOSS_PUSH_STRENGTH / dist
									_sx[h_idx] += dx * scale_f
									_sy[h_idx] += dy * scale_f
						h_idx = _next_idx[h_idx]
	# Write clamped separation back once per enemy.
	for idx: int in range(count):
		var sx: float = _sx[idx]
		var sy: float = _sy[idx]
		var len2: float = sx * sx + sy * sy
		if len2 > MAX_SEPARATION_SPEED_SQ:
			var scale_c: float = MAX_SEPARATION_SPEED / sqrt(len2)
			_active_horde[idx].separation = Vector2(sx * scale_c, sy * scale_c)
		else:
			_active_horde[idx].separation = Vector2(sx, sy)


func _clamped_separation() -> Vector2:
	return separation


func _base_animation() -> StringName:
	return &"walk"


func _physics_process(delta: float) -> void:
	if health <= 0 or not is_instance_valid(target):
		return
	_step_shared(delta)
	if hit_flash > 0.0:
		_tick_flash(delta)
	var target_pos: Vector2 = target.global_position
	var to_target: Vector2 = target_pos - global_position
	var dist2: float = to_target.length_squared()
	var vx: float = knockback.x
	var vy: float = knockback.y
	if speed > 0.0:
		if dist2 > 0.0001:
			var s: float = speed / sqrt(dist2)
			vx += to_target.x * s
			vy += to_target.y * s
		vx += separation.x
		vy += separation.y
	velocity = Vector2(vx, vy)
	if knockback.x != 0.0 or knockback.y != 0.0:
		knockback = knockback.move_toward(Vector2.ZERO, 1400.0 * delta)
	move_and_slide()
	_face(to_target.x)
	var touch_r: float = radius + MountedPlayer.HURT_RADIUS
	if global_position.distance_squared_to(target_pos) <= touch_r * touch_r:
		target.take_damage(contact_damage)


## The art faces right; mirror it toward the player.
func _face(direction_x: float) -> void:
	if absf(direction_x) > 1.0:
		var flip: bool = direction_x < 0.0
		if sprite.flip_h != flip:
			sprite.flip_h = flip


func _tick_flash(delta: float) -> void:
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
		# Enemies too heavy to push (bosses, guards) shudder a pixel instead.
		sprite.offset = Vector2(randi_range(-1, 1), 0.0) if knockback_strength <= 0.0 and hit_flash > 0.0 else Vector2.ZERO
		if hit_flash == 0.0:
			sprite.modulate = Color.WHITE


func _touch_player() -> void:
	var touch_r: float = radius + MountedPlayer.HURT_RADIUS
	if global_position.distance_squared_to(target.global_position) <= touch_r * touch_r:
		target.take_damage(contact_damage)


## heavy marks a finisher or evolved strike; from is where the blow came from (an arrow's
## tail, a light circle's center), so the push follows it. By default the push is away from
## the angel.
func take_hit(damage: int, heavy: bool = false, from: Vector2 = Vector2.INF) -> void:
	if health <= 0:
		return
	blocked_last = false
	health = maxi(0, health - maxi(0, damage))
	hit_flash = 0.08
	sprite.modulate = FLASH_COLOR
	if from == Vector2.INF and is_instance_valid(target):
		from = target.global_position
	if from != Vector2.INF:
		var away: Vector2 = global_position - from
		knockback = (away.normalized() if away.length() > 0.01 else Vector2.RIGHT) * knockback_strength
	damaged.emit(self, maxi(0, damage), heavy)
	hit.emit(self)
	if health == 0:
		_perish()


## Removes a dead enemy; the run counts the kill and drops its loot on died.
func _perish() -> void:
	health = 0
	collision_shape.set_deferred(&"disabled", true)
	died.emit(self)
	queue_free()

