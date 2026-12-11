class_name Run
extends Node2D

## The run is over: emitted after the angel's ascension on a win, or once the fallen angel
## has dropped on a defeat. A host (Game) returns to the hub from here.
signal finished(victory: bool)
## Any enemy (horde, guard, sin, Satan) took damage: where (world), how much, whether it was a
## finisher or evolved strike (shown gold), and a stable key per enemy so numbers can stack.
signal enemy_damaged(at: Vector2, amount: int, heavy: bool, key: int)
## Emitted when a numbered horde wave begins (1, 2, 3...).
signal wave_started(wave_number: int)
## Emitted when the short rest between numbered waves begins.
signal wave_break_started(next_wave_number: int, duration: float)
## Survival run on one sin's map: horde spawning, experience, life, items, Satan's five
## shrines with their guards and countdown, then the sin boss and an exit portal. Arena
## layout, sprites, audio, stats, upgrades, and items are PLACEHOLDER content, not final design.

const ARENA_RECT: Rect2 = Rect2(-2000.0, -2000.0, 4000.0, 4000.0)
const ENEMY_SCENE: PackedScene = preload("res://scenes/enemy.tscn")
const PORTAL_SCENE: PackedScene = preload("res://scenes/exit_portal.tscn")
const BOSS_SCENE: PackedScene = preload("res://scenes/boss.tscn")
const BOSS_INTRO_SCENE: PackedScene = preload("res://scenes/boss_intro.tscn")
const FLOOR_FRAMES: SpriteFrames = preload("res://assets/art/traced/env_floor.tres")
const BREAKABLE_SCENE: PackedScene = preload("res://scenes/breakable.tscn")
const DECOR_FRAMES: SpriteFrames = preload("res://assets/art/traced/env_decor.tres")
const POOF_FRAMES: SpriteFrames = preload("res://assets/art/traced/vfx_poof.tres")
const PIXEL_SCALE: float = 2.0
const LANDING_FRAMES: SpriteFrames = preload("res://assets/art/traced/env_landing.tres")
const DECOR_COUNT: int = 460
## Decorations stay clear of the landing site in the middle of the plain.
const LANDING_CLEARANCE: float = 260.0
const DESCENT_HEIGHT: float = 420.0
const DESCENT_TIME: float = 1.6
## BOSSES index of Satan's map: no shrines; the horde comes through the ritual, then Satan.
const LUST: int = 2
const SATAN: int = 7
## Satan's three targetable parts share the old boss's total health and scaling.
const SATAN_HEAD_HEALTH: int = 280
const SATAN_HAND_HEALTH: int = 120
const SATAN_HEAD_RADIUS: float = 72.0
const SATAN_HAND_RADIUS: float = 30.0
const SATAN_HAND_OFFSET: float = 170.0
const SATAN_HEAD_ART: String = "res://assets/art/traced/boss_satan_head.tres"
const SATAN_HAND_ART: String = "res://assets/art/traced/boss_satan_hand.tres"
## PLACEHOLDER seconds after landing on Satan's map before Satan arrives; the horde comes
## meanwhile, so the angel levels before the final fight.
const RITUAL_TIME: float = 40.0
## PLACEHOLDER win: the angel rises this high over this many seconds as the world heals.
const ASCENT_HEIGHT: float = 520.0
const ASCENT_TIME: float = 2.4
## PLACEHOLDER defeat: seconds the fallen angel lies before the end card, and the world's dim.
const FALL_TIME: float = 1.2
const FALLEN_TINT: Color = Color(0.5, 0.42, 0.55, 1.0)
## PLACEHOLDER: the darkness lifts to this ambient light as the won realm heals.
## Several times the darkness pass's ambient (shaders/lighting.gdshader; both are sRGB inputs
## made linear), a lift like the original one, so a win always brightens.
const SAVED_AMBIENT: Color = Color(1.9, 2.2, 2.05, 1.0)
## Satan's shrines stand on the points of a pentagram this far from the landing site.
const SHRINE_COUNT: int = 5
const SHRINE_RING: float = 1300.0
## PLACEHOLDER guards defend nearby shrines and return home when the angel leaves their leash.
const GUARD_HEALTH_SCALE: float = 0.35
const GUARD_LEASH: float = 520.0
const GUARD_OFFSET: float = 130.0
const GUARD_COUNT: int = 2
const GUARD_FRAMES: SpriteFrames = preload("res://assets/art/traced/enemy_brute.tres")
## PLACEHOLDER healing: ground this far around a destroyed shrine shows healed, with a light.
const HEAL_RADIUS: float = 300.0
const SHRINE_HEAL_RADIUS: float = 96.0
const SHRINE_HEAL_TIME: float = 10.0
const HEAL_COLOR: Color = Color(0.36, 0.55, 0.45, 0.5)
const HEAL_LIGHT: Color = Color(0.55, 1.0, 0.8, 0.5)
## PLACEHOLDER obstacle layout. Structures stand where the old pillars stood on every map;
## wall segments and trees are scattered per map.
const STRUCTURE_SPOTS: Array[Vector2] = [Vector2(-600, -400), Vector2(700, 300), Vector2(-300, 900),
	Vector2(1200, -1000), Vector2(-1300, 700), Vector2(400, -1300)]
const WALL_COUNT: int = 8
const TREE_COUNT: int = 40
## Open ground kept between obstacles and from the arena walls, wider than the largest boss.
const OBSTACLE_LANE: float = 140.0

## PLACEHOLDER lava hazard: pool count and blob sizes per sin map (burn rates live on the
## Lava node). Layouts are deterministic per sin map.
const LAVA_COUNT_MIN: int = 6
const LAVA_COUNT_MAX: int = 11
const LAVA_RADIUS_MIN: float = 70.0
const LAVA_RADIUS_MAX: float = 150.0
const LAVA_BLOBS_MAX: int = 3
## Keep-out between pools and from walls and pillars.
const LAVA_SPACING: float = 72.0
## Extra keep-out beyond LANDING_CLEARANCE, so a pool rim never nears the landing sigil.
const LAVA_LANDING_MARGIN: float = 80.0
## Deterministic per-map seed; the step differs from the decor seed's.
const LAVA_SEED: int = 5501
const LAVA_SEED_STEP: int = 104729
const LAVA_ATTEMPTS: int = 600

## Generated audio, synthesized by tools/placeholder_audio.py.
const SFX: Dictionary[StringName, AudioStream] = {
	&"spear_thrust": preload("res://assets/audio/placeholder/placeholder_spear_thrust.wav"),
	&"spear_sweep": preload("res://assets/audio/placeholder/placeholder_spear_sweep.wav"),
	&"jump": preload("res://assets/audio/placeholder/placeholder_jump.wav"),
	&"land": preload("res://assets/audio/placeholder/placeholder_land.wav"),
	&"holy_land": preload("res://assets/audio/placeholder/placeholder_holy_land.wav"),
	&"enemy_hit": preload("res://assets/audio/placeholder/placeholder_enemy_hit.wav"),
	&"enemy_death": preload("res://assets/audio/placeholder/placeholder_enemy_death.wav"),
	&"player_hurt": preload("res://assets/audio/placeholder/placeholder_player_hurt.wav"),
	&"dash": preload("res://assets/audio/placeholder/placeholder_dash.wav"),
	&"pickup_xp": preload("res://assets/audio/placeholder/placeholder_pickup_xp.wav"),
	&"pickup_life": preload("res://assets/audio/placeholder/placeholder_pickup_life.wav"),
	&"pickup_item": preload("res://assets/audio/placeholder/placeholder_pickup_item.wav"),
	&"level_up": preload("res://assets/audio/placeholder/placeholder_level_up.wav"),
	&"boss_spawn": preload("res://assets/audio/placeholder/placeholder_boss_spawn.wav"),
	&"boss_attack": preload("res://assets/audio/placeholder/placeholder_boss_attack.wav"),
	&"boss_death": preload("res://assets/audio/placeholder/placeholder_boss_death.wav"),
	&"victory": preload("res://assets/audio/placeholder/placeholder_victory.wav"),
	&"defeat": preload("res://assets/audio/placeholder/placeholder_defeat.wav"),
}
## Minimum seconds between repeats, so hordes do not stack dozens of identical sounds.
const SFX_SPACING: float = 0.045
const SFX_REPEAT_SPACING: Dictionary[StringName, float] = {
	&"enemy_hit": 0.09, &"enemy_death": 0.13, &"pickup_xp": 0.11,
}
const SFX_GAIN_DB: Dictionary[StringName, float] = {
	&"enemy_hit": -10.0, &"enemy_death": -10.0, &"spear_thrust": -8.0, &"spear_sweep": -8.0,
	&"boss_attack": -4.0, &"player_hurt": -4.0,
}
const SFX_VOICES: int = 16
const SFX_PRIORITY_VOICES: int = 4
const SFX_PRIORITY: Array[StringName] = [&"boss_attack", &"boss_spawn", &"player_hurt", &"victory", &"defeat"]
const PENANCE_RANGED_SPACING: float = 0.42

## Roster indices into ENEMY_TYPES (and the columns of ENEMY_UNLOCK and SIN_ENEMY_WEIGHTS).
const HUSK: int = 0
const IMP: int = 1
const BRUTE: int = 2
const FLYER: int = 3
const CHARGER: int = 4
const CASTER: int = 5
const BOMBER: int = 6
const SPLITTER: int = 7
const SHIELDER: int = 8
const MORTAR: int = 9
const SLEEPER: int = 10
const MIRROR: int = 11
## PLACEHOLDER horde types. An optional "scene" key instantiates a different enemy;
## the rest spawn the plain Enemy scene. "knockback" is the type's weight: light imps fly back,
## heavy brutes barely move. An optional "split" key makes the enemy die into that many of a
## type (which never split themselves).
const ENEMY_TYPES: Array[Dictionary] = [
	{"health": 1, "speed": 105.0, "radius": 14.0, "xp": 1, "damage": 10, "knockback": 240.0, "frames": preload("res://assets/art/traced/enemy_husk.tres")},
	{"health": 1, "speed": 165.0, "radius": 10.0, "xp": 1, "damage": 8, "knockback": 310.0, "frames": preload("res://assets/art/traced/enemy_imp.tres")},
	{"health": 4, "speed": 72.0, "radius": 22.0, "xp": 4, "damage": 25, "knockback": 120.0, "frames": preload("res://assets/art/traced/enemy_brute.tres")},
	# Flying: hovers at a distance and fires aimed shots that reach an airborne player.
	{"health": 2, "speed": 120.0, "radius": 14.0, "xp": 3, "damage": 8, "knockback": 220.0, "frames": preload("res://assets/art/traced/enemy_imp.tres"), "scene": preload("res://scenes/flying_enemy.tscn")},
	# Charger: stops, shows a lane, dashes along it, then stands still (punish it then).
	{"health": 3, "speed": 95.0, "radius": 18.0, "xp": 3, "damage": 18, "knockback": 160.0, "frames": preload("res://assets/art/traced/enemy_brute.tres"), "scene": preload("res://scenes/charger.tscn")},
	# Ground caster: keeps its distance and fires ground shots after an ember glint.
	{"health": 2, "speed": 110.0, "radius": 12.0, "xp": 3, "damage": 8, "knockback": 260.0, "frames": preload("res://assets/art/traced/enemy_imp.tres"), "scene": preload("res://scenes/ground_caster.tscn")},
	# Bomber: runs in, lights a fuse, and explodes, hurting the angel and nearby enemies.
	{"health": 1, "speed": 150.0, "radius": 11.0, "xp": 2, "damage": 22, "knockback": 300.0, "frames": preload("res://assets/art/traced/enemy_imp.tres"), "scene": preload("res://scenes/bomber.tscn")},
	# Splitter: dies into two husks.
	{"health": 4, "speed": 80.0, "radius": 20.0, "xp": 2, "damage": 15, "knockback": 140.0, "frames": preload("res://assets/art/traced/enemy_brute.tres"), "scene": preload("res://scenes/splitter.tscn"), "split": {"type": HUSK, "count": 2}},
	# Shielder: blocks blows from its front; finishers break its guard.
	{"health": 4, "speed": 70.0, "radius": 20.0, "xp": 4, "damage": 18, "knockback": 100.0, "frames": preload("res://assets/art/traced/enemy_brute.tres"), "scene": preload("res://scenes/shielder.tscn")},
	# Mortar: stands back and marks circles under the angel that land a moment later.
	{"health": 3, "speed": 85.0, "radius": 18.0, "xp": 3, "damage": 12, "knockback": 160.0, "frames": preload("res://assets/art/traced/enemy_brute.tres"), "scene": preload("res://scenes/mortar.tscn")},
	# Sleeper: still until woken, then fast, pulsing a slowing ring.
	{"health": 4, "speed": 95.0, "radius": 14.0, "xp": 3, "damage": 12, "knockback": 200.0, "frames": preload("res://assets/art/traced/enemy_husk.tres"), "scene": preload("res://scenes/sleeper.tscn")},
	# Mirror: rushes a spear, shoots at a bow.
	{"health": 3, "speed": 140.0, "radius": 12.0, "xp": 4, "damage": 12, "knockback": 240.0, "frames": preload("res://assets/art/traced/enemy_imp.tres"), "scene": preload("res://scenes/mirror.tscn")},
]

## One sin per map (sin_index); the last entry is Satan. Stats and patterns are PLACEHOLDER.
const BOSSES: Array[Dictionary] = [
	# Pride: phase 2 (half health) adds a guard stance that ends in a slam. Smarter tiers chain
	# its charges (smarts 1+) and turn some aimed fans into air fans (smarts 2+).
	{"name": "PRIDE", "health": 100, "speed": 95.0, "radius": 36.0, "interval": 2.4, "damage": 20,
		"frames": preload("res://assets/art/traced/boss_pride.tres"), "patterns": [Boss.Pattern.AIMED, Boss.Pattern.CHARGE],
		"phase_patterns": [[Boss.Pattern.AIMED, Boss.Pattern.CHARGE], [Boss.Pattern.AIMED, Boss.Pattern.CHARGE, Boss.Pattern.GUARD]],
		"phase_combos": [{}, {Boss.Pattern.GUARD: [Boss.Pattern.SLAM]}],
		"smart": {"chain_charges": 1, "air_fans": 2}},
	# Greed: coin rings with gaps either side of the angel, and ground casters at its side; at 60%
	# violet rain falls around the angel; at a quarter its coin rings spiral. Smarter tiers add a
	# coin wave to each volley (smarts 1+) and lead the rain (smarts 2+).
	{"name": "GREED", "health": 130, "speed": 80.0, "radius": 38.0, "interval": 2.6, "damage": 20,
		"frames": preload("res://assets/art/traced/boss_greed.tres"), "patterns": [Boss.Pattern.COINS, Boss.Pattern.SUMMON],
		"phase_thresholds": [0.6, 0.25],
		"phase_patterns": [[Boss.Pattern.COINS, Boss.Pattern.SUMMON], [Boss.Pattern.COINS, Boss.Pattern.RAIN, Boss.Pattern.SUMMON], [Boss.Pattern.COINS, Boss.Pattern.RAIN]],
		"phase_combos": [{}, {}, {Boss.Pattern.COINS: [Boss.Pattern.COINS, Boss.Pattern.COINS]}],
		"summon_type": CASTER, "smart": {"extra_waves": 1, "lead_rain": 2}},
	# Lust: charges and slow violet air kisses; at half health it blinks behind the angel and charges
	# at once (a quicker lane). Smarter tiers blink twice in a row (smarts 1+) and summon flyers once
	# past half health (smarts 2+).
	{"name": "LUST", "health": 110, "speed": 140.0, "radius": 32.0, "interval": 2.0, "damage": 20,
		"frames": preload("res://assets/art/traced/boss_lust.tres"), "patterns": [Boss.Pattern.CHARGE, Boss.Pattern.KISSES],
		"phase_patterns": [[Boss.Pattern.CHARGE, Boss.Pattern.KISSES], [Boss.Pattern.CHARGE, Boss.Pattern.KISSES, Boss.Pattern.BLINK]],
		"phase_combos": [{}, {Boss.Pattern.BLINK: [Boss.Pattern.CHARGE]}],
		"chained_charge_windup": 0.5,
		"smart": {"reaim": 0, "double_blink": 1, "summon": [2, FLYER]}},
	# Envy: mirrors the angel's weapon (a thrust against the spear; keeps away and shoots three in
	# the bow's rhythm against the bow) and fires aimed fans; at 60% it raises a darker decoy
	# that copies its fans (only the real Envy has the name tag). Smarter tiers mirror quicker
	# (smarts 1+), and raise two decoys and some air fans (smarts 2+).
	{"name": "ENVY", "health": 165, "speed": 105.0, "radius": 36.0, "interval": 2.2, "damage": 20,
		"frames": preload("res://assets/art/traced/boss_envy.tres"), "patterns": [Boss.Pattern.MIRROR, Boss.Pattern.AIMED],
		"phase_thresholds": [0.6],
		"phase_patterns": [[Boss.Pattern.MIRROR, Boss.Pattern.AIMED], [Boss.Pattern.MIRROR, Boss.Pattern.AIMED, Boss.Pattern.DECOY]],
		"phase_combos": [{Boss.Pattern.SHOT: [Boss.Pattern.SHOT, Boss.Pattern.SHOT]}, {Boss.Pattern.SHOT: [Boss.Pattern.SHOT, Boss.Pattern.SHOT]}],
		"mirrors": true, "smart": {"quick_mirror": 1, "two_decoys": 2, "air_fans": 2}},
	# Gluttony: leaps onto the angel's spot and leaves bile, and vomits a wide fan; at half health
	# it devours (pulls the angel and the horde into its mouth, eats horde enemies, bites; it never
	# heals); at a fifth it summons splitters. Smarter tiers leap twice (smarts 1+) and leave bile
	# longer (smarts 2+).
	{"name": "GLUTTONY", "health": 220, "speed": 60.0, "radius": 54.0, "interval": 2.6, "damage": 20,
		"frames": preload("res://assets/art/traced/boss_gluttony.tres"), "patterns": [Boss.Pattern.LEAP, Boss.Pattern.VOMIT],
		"phase_thresholds": [0.5, 0.2],
		"phase_patterns": [[Boss.Pattern.LEAP, Boss.Pattern.VOMIT], [Boss.Pattern.LEAP, Boss.Pattern.VOMIT, Boss.Pattern.DEVOUR],
			[Boss.Pattern.LEAP, Boss.Pattern.VOMIT, Boss.Pattern.DEVOUR, Boss.Pattern.SUMMON]],
		"phase_combos": [{}, {}, {}], "summon_type": SPLITTER,
		"smart": {"double_leap": 1, "long_bile": 2}},
	# Wrath: charges twice and slams where it stops; at half health it enrages (faster, and a
	# burst after each charge); at a fifth it adds shockwaves. Smarter tiers re-aim its second
	# charge (smarts 1+) and let it summon bombers once enraged (smarts 2+).
	{"name": "WRATH", "health": 200, "speed": 125.0, "radius": 40.0, "interval": 1.8, "damage": 20,
		"frames": preload("res://assets/art/traced/boss_wrath.tres"), "patterns": [Boss.Pattern.CHARGE, Boss.Pattern.AIMED],
		"phase_thresholds": [0.5, 0.2],
		"phase_patterns": [[Boss.Pattern.CHARGE, Boss.Pattern.AIMED], [Boss.Pattern.CHARGE], [Boss.Pattern.CHARGE, Boss.Pattern.SHOCKWAVE]],
		"phase_combos": [{Boss.Pattern.CHARGE: [Boss.Pattern.CHARGE, Boss.Pattern.SLAM]},
			{Boss.Pattern.CHARGE: [Boss.Pattern.BURST, Boss.Pattern.CHARGE, Boss.Pattern.BURST, Boss.Pattern.SLAM]},
			{Boss.Pattern.CHARGE: [Boss.Pattern.BURST, Boss.Pattern.CHARGE, Boss.Pattern.BURST, Boss.Pattern.SLAM]}],
		"phase_speeds": [1.0, 1.2, 1.2], "phase_paces": [1.0, 0.75, 0.75], "slam_radius": 90.0, "slam_windup": 0.5,
		"smart": {"reaim": 1, "summon": [2, BOMBER]}},
	# Sloth: snores slow rings and spreads slowing sludge; at half health it yawns (a huge slam
	# with a long tell) and naps (a long punish window); at a fifth it wakes: a new tint, three times
	# as fast, charging, attacking far more often. Smarter tiers spread longer-lasting sludge
	# (smarts 1+) and rain from the air right after a yawn (smarts 2+).
	{"name": "SLOTH", "health": 240, "speed": 45.0, "radius": 46.0, "interval": 2.4, "damage": 20,
		"frames": preload("res://assets/art/traced/boss_sloth.tres"), "patterns": [Boss.Pattern.SNORE, Boss.Pattern.SLUDGE],
		"phase_thresholds": [0.65, 0.25],
		"phase_patterns": [[Boss.Pattern.SNORE, Boss.Pattern.SLUDGE], [Boss.Pattern.SNORE, Boss.Pattern.SLUDGE, Boss.Pattern.YAWN],
			[Boss.Pattern.CHARGE, Boss.Pattern.SNORE, Boss.Pattern.SLUDGE]],
		"phase_combos": [{}, {Boss.Pattern.YAWN: [Boss.Pattern.NAP]}, {}],
		"phase_speeds": [1.0, 1.0, 2.5], "phase_paces": [1.0, 0.85, 0.7],
		"phase_tints": [Color.WHITE, Color.WHITE, Color(1.35, 0.8, 0.75, 1.0)],
		"smart": {"long_sludge": 1, "rain_after_yawn": 2}},
	# Satan's head: violet hellfire fans and air rain; at two thirds it cycles the seven sins'
	# signatures in pentagram order; at a third it strikes with the pentagram's five beams (ember
	# and violet in turn) and summons the sins' creatures. Smarter tiers turn the beams between
	# volleys (smarts 1+) and pair the sins' signatures back to back (smarts 2+).
	{"name": "SATAN", "health": 520, "speed": 110.0, "radius": 50.0, "interval": 1.5, "damage": 20,
		"frames": preload("res://assets/art/traced/boss_satan.tres"), "patterns": [Boss.Pattern.AIMED, Boss.Pattern.RAIN],
		"phase_thresholds": [0.66, 0.33],
		"phase_patterns": [[Boss.Pattern.AIMED, Boss.Pattern.RAIN],
			[Boss.Pattern.CHARGE, Boss.Pattern.COINS, Boss.Pattern.BLINK, Boss.Pattern.MIRROR, Boss.Pattern.LEAP, Boss.Pattern.GUARD, Boss.Pattern.YAWN],
			[Boss.Pattern.BEAMS, Boss.Pattern.AIMED, Boss.Pattern.SUMMON]],
		"phase_combos": [{}, {Boss.Pattern.GUARD: [Boss.Pattern.SLAM], Boss.Pattern.BLINK: [Boss.Pattern.CHARGE],
			Boss.Pattern.SHOT: [Boss.Pattern.SHOT, Boss.Pattern.SHOT], Boss.Pattern.CHARGE: [Boss.Pattern.CHARGE, Boss.Pattern.SLAM],
			Boss.Pattern.YAWN: [Boss.Pattern.NAP]}, {}],
		"phase_cycles": [false, true, false], "fans_always_air": true, "chained_charge_windup": 0.5,
		"summon_types": [CHARGER, CASTER, BOMBER, SPLITTER, SHIELDER, MORTAR, SLEEPER, MIRROR],
		"smart": {"reaim": 0, "rotating_beams": 1, "paired_sins": 2}},
]

## PLACEHOLDER shrine pacts: a broken shrine pauses like a level-up and offers two pacts still
## untaken (or the one left), or leaving without one. At most PACT_MAX per run.
const PACTS: Array[Dictionary] = [
	{"id": "glass_light", "name": "Glass Light", "text": "+25% damage from every weapon, but -25% max health"},
	{"id": "golden_tithe", "name": "Golden Tithe", "text": "+50% feathers, but hearts drop half as often"},
	{"id": "swift_blood", "name": "Swift Blood", "text": "Attacks, side weapons and dash 15% quicker; contact hits 20% harder"},
]
const PACT_LEAVE: Dictionary = {"id": "", "name": "Leave", "text": "Walk away without a pact"}
const PACT_MAX: int = 3
const GLASS_MIGHT: float = 0.25
const GLASS_HEALTH: float = 0.75
const TITHE_FEATHERS: float = 1.5
const TITHE_HEARTS: float = 0.5
const SWIFT_COOLDOWN: float = 0.85
const SWIFT_ENEMY_DAMAGE: float = 1.2

## Level-up choices. PLACEHOLDER names and values.
const UPGRADES: Array[Dictionary] = [
	{"name": "Sharper spear", "text": "+1 spear damage", "stat": "damage", "amount": 1.0},
	{"name": "Quicker thrusts", "text": "Thrust 12% faster", "stat": "attack_speed", "amount": 0.88},
	{"name": "Longer spear", "text": "+16 spear reach", "stat": "reach", "amount": 16.0},
	{"name": "Swifter mount", "text": "+20 movement speed", "stat": "speed", "amount": 20.0},
	{"name": "Vitality", "text": "+20 max health and heal 20", "stat": "max_health", "amount": 20.0},
	{"name": "Wider pull", "text": "+40 pickup radius", "stat": "magnet", "amount": 40.0},
	{"name": "Piercing spear", "text": "Thrust hits +1 more enemy", "stat": "pierce", "amount": 1.0},
	{"name": "Quicker dash", "text": "Dash cooldown -15%", "stat": "dash", "amount": 0.85},
	{"name": "Heavier arrows", "text": "+1 arrow damage", "stat": "bow_damage", "amount": 1.0},
	{"name": "Quicker shots", "text": "Bow fires 15% faster", "stat": "bow_speed", "amount": 0.85},
	{"name": "Piercing arrows", "text": "Arrows hit +1 more enemy", "stat": "bow_pierce", "amount": 1.0},
	{"name": "Might", "text": "+10% damage from every weapon", "stat": "might", "amount": 0.1},
	{"name": "Armor", "text": "Enemy hits deal 1 less damage", "stat": "armor", "amount": 1.0},
	{"name": "Haste", "text": "All cooldowns 8% shorter", "stat": "haste", "amount": 0.92},
	{"name": "Luck", "text": "+20% heart, item, and evolution drops", "stat": "luck", "amount": 0.2},
]
## PLACEHOLDER chests per map when its scene authors none, placed from the map's seed.
const CHEST_COUNT: int = 3
const CHEST_CLEARANCE: float = 500.0
## Experience given by a relic once every side weapon is at its highest level.
const SPARE_RELIC_XP: int = 10
## PLACEHOLDER feathers (the shop's currency) earned in a run: per kill, per guard, per shrine,
## for the sin (Satan pays more), and per feather gem picked up. Banked by the host when the run
## ends: all of it on a win, half (rounded down) on a defeat.
const FEATHERS_PER_KILL: int = 1
const FEATHERS_PER_GUARD: int = 10
const FEATHERS_PER_SHRINE: int = 15
const FEATHERS_PER_SIN: int = 50
const FEATHERS_PER_SATAN: int = 100
const FEATHER_GEM_VALUE: int = 5
## PLACEHOLDER champion elites: from 30 s in, about one horde spawn a minute (never more than
## two alive) comes out gold-tinted and ringed, tougher and faster, worth more experience, and
## always dropping a feather gem. Multipliers apply after the tier and the clock.
const ELITE_START: float = 30.0
const ELITE_GAP_MIN: float = 45.0
const ELITE_GAP_MAX: float = 75.0
const ELITE_MAX: int = 2
const ELITE_HEALTH: float = 4.0
const ELITE_DAMAGE: float = 1.5
const ELITE_SPEED: float = 1.1
const ELITE_XP: int = 4
const ELITE_TINT: Color = Color(1.35, 1.1, 0.45, 1.0)
const ELITE_RING: Color = Color(1.0, 0.82, 0.3, 1.0)
## PLACEHOLDER map modifier Scorched Earth, rolled by the hub for one run in three and announced
## on landing: lava burns harder and more often, and the run's feathers count for more.
const SCORCHED_CHANCE: float = 1.0 / 3.0
const SCORCHED_BURN: float = 1.5
const SCORCHED_INTERVAL: float = 0.85
const SCORCHED_FEATHERS: float = 1.25
## PLACEHOLDER random event Horde Surge (the only timed event so far; one at a time): every
## 90-150 s of horde time, 20 s of quicker, bigger spawns, announced and counted down on the HUD.
const SURGE_GAP_MIN: float = 90.0
const SURGE_GAP_MAX: float = 150.0
const SURGE_TIME: float = 20.0
const SURGE_INTERVAL: float = 0.6
const SURGE_BATCH: int = 2

## Weapon evolutions, per MountedPlayer.Weapon, in path order (path 1, path 2). Each changes
## that weapon's finisher; a weapon evolves once per run. PLACEHOLDER names and wording.
const EVOLUTIONS: Array[Array] = [
	[{"name": "Whirlwind", "text": "The finisher becomes a full spin, striking all around the angel."},
		{"name": "Chain Light", "text": "Finisher hits arc lightning on to up to 3 more enemies nearby."}],
	[{"name": "Ricochet", "text": "The finishing arrow bounces on to up to 4 more enemies."},
		{"name": "Rain of Light", "text": "The finishing shot calls light down on a circle at the aim."}],
]
## Experience given by an evolution item for a weapon that has already evolved.
const SPARE_EVOLUTION_XP: int = 10

## Collectible items found in the arena. PLACEHOLDER names and values.
const ITEMS: Array[Dictionary] = [
	{"name": "Item: Spearhead", "text": "+2 spear damage", "stat": "damage", "amount": 2.0},
	{"name": "Item: Feather", "text": "Thrust 20% faster", "stat": "attack_speed", "amount": 0.8},
	{"name": "Item: Heart vessel", "text": "+40 max health and heal 40", "stat": "max_health", "amount": 40.0},
	{"name": "Item: Lodestone", "text": "+90 pickup radius", "stat": "magnet", "amount": 90.0},
	{"name": "Item: Long haft", "text": "+28 spear reach", "stat": "reach", "amount": 28.0},
	{"name": "Item: Drill tip", "text": "Thrust hits +2 more enemies", "stat": "pierce", "amount": 2.0},
	{"name": "Item: Horseshoe", "text": "+40 movement speed", "stat": "speed", "amount": 40.0},
	{"name": "Item: Phial", "text": "Restore all life", "stat": "heal", "amount": 0.0},
]

## Difficulty (minutes) at which each roster entry joins the horde: husk, imp, brute, flyer.
## (Husk, imp, brute, flyer, charger, caster, bomber, splitter, shielder, mortar, sleeper,
## mirror.)
const ENEMY_UNLOCK: Array[float] = [0.0, 0.75, 2.0, 1.0, 1.5, 1.25, 2.5, 2.0, 2.25, 2.0, 1.75, 3.0]
## PLACEHOLDER horde mix per map: weights per roster type among the unlocked ones.
## Pride balanced with chargers and shielders, Greed imps, casters and mortars, Lust imps,
## flyers and casters, Envy flyers, splitters and mirrors, Gluttony brutes and splitters, Wrath
## imps, brutes, chargers and bombers, Sloth husks, sleepers and mortars, Satan everything.
const SIN_ENEMY_WEIGHTS: Array[Array] = [
	[4.0, 2.0, 1.0, 1.0, 2.0, 0.0, 0.0, 0.0, 2.0, 0.0, 0.0, 0.0],
	[2.0, 5.0, 1.0, 1.0, 0.0, 3.0, 0.0, 0.0, 0.0, 2.0, 0.0, 0.0],
	[1.0, 4.0, 0.0, 3.0, 0.0, 3.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	[2.0, 1.0, 1.0, 5.0, 0.0, 0.0, 0.0, 2.0, 0.0, 0.0, 0.0, 2.0],
	[2.0, 1.0, 5.0, 0.0, 0.0, 0.0, 0.0, 3.0, 0.0, 0.0, 0.0, 0.0],
	[1.0, 4.0, 4.0, 0.0, 3.0, 0.0, 2.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	[1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2.0, 3.0, 0.0],
	[3.0, 3.0, 2.0, 2.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
]
const PENANCE_LUST_WEIGHTS: Array[float] = [2.0, 4.0, 0.0, 1.25, 0.0, 1.25, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
## PLACEHOLDER spawn pace per map (interval multiplier): Sloth's horde comes slower.
const SIN_SPAWN_PACE: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.4, 1.0]
## One difficulty unit per minute; tiers step every two units.
const DIFFICULTY_SECONDS: float = 60.0
const TIER_UNITS: float = 2.0
const HORDE_SPEED_GAIN: float = 0.15
const MAX_HORDE_SPEED_SCALE: float = 1.5
const HORDE_HEALTH_GAIN: float = 0.6
const HORDE_DAMAGE_GAIN: float = 0.18
const BOSS_SPEED_GAIN: float = 0.04
const BOSS_HEALTH_GAIN: float = 0.15
const BOSS_DAMAGE_GAIN: float = 0.06
const BASE_SPAWN_INTERVAL: float = 1.1
const MIN_SPAWN_INTERVAL: float = 0.18
const SPAWN_PRESSURE_GAIN: float = 0.35
const MAX_SPAWN_BATCH: int = 12
## PLACEHOLDER numbered horde waves: each wave spawns for WAVE_TIME seconds, followed by a
## WAVE_BREAK_TIME rest with no new horde spawns (existing enemies, guards, and bosses stay).
## Later waves tighten spawn interval and add to the batch on top of difficulty and tier scaling.
const WAVE_TIME: float = 30.0
const WAVE_BREAK_TIME: float = 6.0
const WAVE_INTERVAL_STEP: float = 0.06
const WAVE_BATCH_EVERY: int = 2
## Difficulty tiers, chosen per map on the pentagram (see Progress.max_tier). PLACEHOLDER
## values (Kimi's proposal, health growth softened so the 8-minute countdown stays reachable). "health"/"damage"/"speed" multiply the horde's base stats and the
## "*_scaling" ones multiply its per-minute gains; "spawn_interval" and "spawn_pressure" shape
## the spawn pace and "batch" adds enemies per wave. "boss_*" do the same for the sin, Satan and
## the guards; "attack_rate" divides their attack interval and "patterns" adds that many of the
## generic patterns they lack. "feathers" multiplies every feather earned. The countdown never
## changes.
const TIERS: Array[Dictionary] = [
	{"name": "PENANCE", "health": 1.0, "damage": 1.0, "speed": 1.0, "health_scaling": 1.0, "damage_scaling": 1.0, "speed_scaling": 1.0,
		"spawn_interval": 1.0, "spawn_pressure": 1.0, "batch": 0, "boss_health": 1.0, "boss_damage": 1.0, "boss_speed": 1.0,
		"boss_scaling": 1.0, "attack_rate": 1.0, "patterns": 0, "feathers": 1.0},
	{"name": "PURGATORY", "health": 1.4, "damage": 1.25, "speed": 1.05, "health_scaling": 1.1, "damage_scaling": 1.15, "speed_scaling": 1.1,
		"spawn_interval": 0.85, "spawn_pressure": 1.15, "batch": 0, "boss_health": 1.3, "boss_damage": 1.2, "boss_speed": 1.03,
		"boss_scaling": 1.1, "attack_rate": 1.2, "patterns": 1, "feathers": 1.5},
	{"name": "DAMNATION", "health": 1.9, "damage": 1.6, "speed": 1.1, "health_scaling": 1.2, "damage_scaling": 1.3, "speed_scaling": 1.2,
		"spawn_interval": 0.7, "spawn_pressure": 1.3, "batch": 1, "boss_health": 1.7, "boss_damage": 1.5, "boss_speed": 1.06,
		"boss_scaling": 1.2, "attack_rate": 1.45, "patterns": 2, "feathers": 2.0},
	{"name": "ABYSS", "health": 2.5, "damage": 2.0, "speed": 1.15, "health_scaling": 1.35, "damage_scaling": 1.5, "speed_scaling": 1.3,
		"spawn_interval": 0.55, "spawn_pressure": 1.5, "batch": 2, "boss_health": 2.2, "boss_damage": 1.85, "boss_speed": 1.1,
		"boss_scaling": 1.25, "attack_rate": 1.75, "patterns": 2, "feathers": 3.0},
]
## PLACEHOLDER floor tints per sin map.
const REALM_TINTS: Array[Color] = [Color("e7a6b5"), Color("f0d483"), Color("eea4cd"),
	Color("9cd6ac"), Color("efae72"), Color("ee8672"), Color("99bde7"), Color("c08bba")]
## Temporary dialogue in BOSSES order. Speakers follow the week-six design board.
const REALM_GREETINGS: Array[String] = [
	"ODIN — Even the light bows here.",
	"MIDAS — What will you pay to pass?",
	"LILITH — Stay. The light can wait.",
	"LOKI — Does that light know whose hand it serves?",
	"WENDIGO — Another light to swallow.",
	"KERBEROS — Three mouths. One gate.",
	"EDWARD — Lay down your spear. Rest.",
	"SATAN — Seven seals brought you to me.",
]

@export var spawning_enabled: bool = true
## Open the run with the angel descending onto the plain.
@export var intro_enabled: bool = true
## Which sin this map belongs to (index into BOSSES; 7 is Satan). Seeds the layout and tint.
@export_range(0, 7, 1) var sin_index: int = 0
## Difficulty tier (index into TIERS). Set before the run enters the tree: guards are made in _ready.
@export_range(0, 3, 1) var tier: int = 0
## PLACEHOLDER countdown: seconds after landing to destroy every shrine, or the angel dies.
@export_range(10.0, 3600.0, 10.0) var shrine_time: float = 480.0
@export_range(10, 1000, 10) var max_enemies: int = 220
## PLACEHOLDER wave pacing: seconds of active spawning per wave and rest between waves.
@export_range(5.0, 120.0, 1.0) var wave_duration: float = WAVE_TIME
@export_range(0.0, 30.0, 0.5) var wave_break_duration: float = WAVE_BREAK_TIME
@export_range(0.0, 1.0, 0.005) var heart_drop_chance: float = 0.03
@export_range(0.0, 1.0, 0.001) var item_drop_chance: float = 0.006
## PLACEHOLDER chance a horde enemy drops a feather gem (scaled by luck).
@export_range(0.0, 1.0, 0.005) var feather_drop_chance: float = 0.03
## PLACEHOLDER chance a horde enemy drops an evolution item (guards always drop one).
@export_range(0.0, 1.0, 0.0005) var evolution_drop_chance: float = 0.002
## Authored lava: one entry per pool, each a list of [center, radius] blobs. Empty means
## generate from the map's seed. Sin map scenes carry theirs, so they can be edited.
@export var lava_layout: Array = []

var elapsed: float = 0.0
var spawn_left: float = 1.0
## Seconds until the next horde spawn comes out a champion elite.
@onready var elite_left: float = 55.0 if tier == 0 else ELITE_START
## Seconds until the next Horde Surge, and left in the current one (0 when none is running).
@onready var surge_next: float = randf_range(105.0 if tier == 0 else SURGE_GAP_MIN, SURGE_GAP_MAX)
var surge_left: float = 0.0
## Current numbered horde wave (0 before waves start; 1+ once active).
var wave: int = 0
## True during the short break between waves (no new horde spawns, no Horde Surge).
var in_wave_break: bool = false
## Seconds remaining in the active wave, or in the break when in_wave_break is true.
var wave_time_left: float = 0.0
var wave_banner: WaveBanner
## This run's map modifier (set before it enters the tree; see Game.start_map).
var scorched: bool = false
var shrine_time_left: float = 0.0
var shrines_left: int = 0
## Shrines the map started with (0 on Satan's map, or on a map authored without any).
var shrine_total: int = 0
## Where shrines fell; the ground around each is drawn healed.
var healed_spots: Array[Vector2] = []
var ready_heals: Array[Vector2] = []
var healing_at: Vector2 = Vector2.INF
var healing_time: float = 0.0
var guards: Array[Boss] = []
var sin_boss_defeated: bool = false
var ritual_left: float = RITUAL_TIME
## 0..1 while the won world heals over the ascension.
var heal_world: float = 0.0:
	set(value):
		heal_world = value
		queue_redraw()
var exit_portal: ExitPortal
var current_boss: Boss
var boss_intro: BossIntro
## All three Satan parts (dead ones become invalid); the HUD sums the survivors' health.
var satan_parts: Array[Boss] = []
var satan_max_health: int = 0
var satan_hand_max_health: int = 0
var enemy_count: int = 0
var level: int = 1
var xp: int = 0
var kills: int = 0
var pending_level_ups: int = 0
## Pacts taken this run (ids), pact offers waiting their turn, and what the pacts changed.
var pacts: Array[String] = []
var pending_pacts: int = 0
var pact_feathers: float = 1.0
var enemy_damage_scale: float = 1.0
var level_up_options: Array[Dictionary] = []
## The weapon whose evolution choice is open, or -1.
var evolution_weapon: int = -1
## Feathers earned this run (banked by the host when the run ends).
var feathers_earned: int = 0
## True once the end card is up (after the fall or the ascension); restart waits for it.
var ending_done: bool = false
## The newest side-weapon find, for the HUD to announce: [kind, level], or empty.
var last_relic: Array = []
var items: Array[Dictionary] = []
var ended: bool = false
var victory: bool = false
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_next_voice: int = 0
var sfx_next_priority_voice: int = 0
var ranged_windup_left: float = 0.0
var sfx_last_played: Dictionary[StringName, float] = {}
## Static decorations, drawn once with the floor: [texture, position, flip].
var decor_props: Array[Array] = []
var has_landed: bool = false
var sparks: ImpactSparks
var poofs: PoofBatch
var active_pickups: Array[Pickup] = []
var attracted_pickups: Array[Pickup] = []
var pickup_scan_slice: int = 0
var pickup_anim_accum: float = 0.0
var pickup_anim_tick: int = 0

@onready var geometry: StaticBody2D = $Geometry
@onready var obstacles: Node2D = $Obstacles
@onready var chests: Node2D = $Chests
@onready var pickups: Node2D = $Pickups
@onready var actors: Node2D = $Actors
@onready var player: MountedPlayer = $MountedPlayer
@onready var hud: Hud = $HUD/Hud
@onready var effects: Node2D = $Effects
@onready var music: AudioStreamPlayer = $Music
@onready var lava: LavaPools = $Lava
@onready var veil: ShaderMaterial = ($Atmosphere/Veil as ColorRect).material as ShaderMaterial


func _ready() -> void:
	shrine_time_left = shrine_time
	# The sin-eye material is shared by every enemy; start each run from the scene default
	# (HIGH). A hub-launched run then applies the player's quality (see Game and Settings).
	Enemy.EYE_MATERIAL.set_shader_parameter(&"pulse", Settings.PULSE_ON)
	var camera: Camera2D = player.get_node("Camera2D") as Camera2D
	camera.limit_left = int(ARENA_RECT.position.x)
	camera.limit_top = int(ARENA_RECT.position.y)
	camera.limit_right = int(ARENA_RECT.end.x)
	camera.limit_bottom = int(ARENA_RECT.end.y)
	player.died.connect(_on_player_died)
	player.hurt.connect(play_sfx.bind(&"player_hurt"))
	player.attack_started.connect(_on_player_attack)
	player.jumped.connect(play_sfx.bind(&"jump"))
	player.landed.connect(_on_player_landed)
	player.dashed.connect(play_sfx.bind(&"dash"))
	# Reused sound: a perfect dodge reuses the item chime.
	player.perfect_dodged.connect(play_sfx.bind(&"pickup_item", 0.0))
	sparks = ImpactSparks.new()
	sparks.name = &"Sparks"
	effects.add_child(sparks)
	poofs = PoofBatch.new()
	poofs.name = &"Poofs"
	poofs.scale = Vector2(PIXEL_SCALE, PIXEL_SCALE)
	effects.add_child(poofs)
	# Reused sound: the bow reuses the spear thrust sound.
	player.arrow_fired.connect(play_sfx.bind(&"spear_thrust", 0.12).unbind(1))
	hud.run = self
	wave_banner = WaveBanner.new()
	wave_banner.run = self
	var hud_layer: Node = hud.get_parent()
	hud_layer.add_child(wave_banner)
	hud_layer.move_child(wave_banner, 0)
	for index: int in range(SFX_VOICES):
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.bus = &"Master"
		# Level-up and victory sounds play while the tree is paused.
		voice.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(voice)
		sfx_players.append(voice)
	(music.stream as AudioStreamOggVorbis).loop = true
	# A sin map scene carries its own authored obstacles and lava; otherwise generate them.
	if obstacles.get_child_count() == 0:
		_place_obstacles()
	else:
		_adopt_obstacles()
	lava.player = player
	if lava_layout.is_empty():
		_scatter_lava()
	else:
		lava.set_pools(lava_layout)
	if scorched:
		lava.burn_damage = roundi(lava.burn_damage * SCORCHED_BURN)
		lava.burn_interval *= SCORCHED_INTERVAL
	_scatter_decor()
	_spawn_guards()
	_place_chests()
	player.ascended.connect(_on_ascended)
	if intro_enabled:
		player.begin_descent(DESCENT_HEIGHT, DESCENT_TIME)
		hud.announce(REALM_GREETINGS[sin_index])
	else:
		has_landed = true
		_announce_modifier()
		music.play()
		if spawning_enabled:
			_start_wave(1)


func _announce_modifier() -> void:
	if scorched:
		hud.announce("SCORCHED EARTH: THE LAVA BURNS HOTTER", Hud.BURN_TINT)


## Pins the haze to the world: the veil learns which world area the view shows this frame.
func _process(_delta: float) -> void:
	var canvas: Transform2D = get_viewport().get_canvas_transform()
	veil.set_shader_parameter(&"world_origin", canvas.affine_inverse() * Vector2.ZERO)
	veil.set_shader_parameter(&"world_size", get_viewport().get_visible_rect().size / canvas.get_scale())


func _on_player_attack(step: int) -> void:
	if step == MountedPlayer.COMBO_LENGTH - 1:
		play_sfx(&"spear_sweep", 0.05)
	else:
		play_sfx(&"spear_thrust", 0.12)


func _on_player_landed() -> void:
	if has_landed:
		play_sfx(&"land")
		_spawn_poof(player.global_position + Vector2(0.0, 12.0))
		return
	# First touchdown on the plain: the run begins.
	has_landed = true
	_announce_modifier()
	play_sfx(&"holy_land", 0.0)
	_spawn_poof(player.global_position + Vector2(0.0, 12.0))
	music.play()
	if spawning_enabled:
		_start_wave(1)


func play_sfx(sound: StringName, pitch_jitter: float = 0.08) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(sfx_last_played.get(sound, -1.0)) < SFX_REPEAT_SPACING.get(sound, SFX_SPACING):
		return
	sfx_last_played[sound] = now
	var regular_voices: int = SFX_VOICES - SFX_PRIORITY_VOICES
	var voice: AudioStreamPlayer
	if sound in SFX_PRIORITY:
		voice = sfx_players[regular_voices + sfx_next_priority_voice]
		sfx_next_priority_voice = (sfx_next_priority_voice + 1) % SFX_PRIORITY_VOICES
	else:
		voice = sfx_players[sfx_next_voice]
		sfx_next_voice = (sfx_next_voice + 1) % regular_voices
	voice.stream = SFX[sound]
	voice.volume_db = SFX_GAIN_DB.get(sound, -6.0)
	voice.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	voice.play()


## Always drawn at PIXEL_SCALE so every art pixel matches; bigger bursts need bigger art.
func _spawn_poof(at: Vector2) -> void:
	poofs.add(at)


## Batches all active poof animations in one Node2D instead of allocating an AnimatedSprite2D each time.
class PoofBatch extends Node2D:
	const CAP: int = 96
	var textures: Array[Texture2D] = []
	var offsets: Array[Vector2] = []
	var fps: float = 17.0
	var duration: float = 0.3
	var positions: PackedVector2Array = PackedVector2Array()
	var ages: PackedFloat32Array = PackedFloat32Array()
	var count: int = 0

	func _init() -> void:
		fps = POOF_FRAMES.get_animation_speed(&"poof")
		var frame_count: int = POOF_FRAMES.get_frame_count(&"poof")
		duration = float(frame_count) / maxf(fps, 1.0)
		for index: int in range(frame_count):
			var texture: Texture2D = POOF_FRAMES.get_frame_texture(&"poof", index)
			textures.append(texture)
			offsets.append(-texture.get_size() * 0.5)
		positions.resize(CAP)
		ages.resize(CAP)
		set_process(false)

	func add(at: Vector2) -> void:
		var local_pos: Vector2 = at / PIXEL_SCALE
		var slot: int = count
		if count < CAP:
			count += 1
		else:
			# Overwrite the oldest poof when capped.
			var oldest: int = 0
			var max_age: float = ages[0]
			for index: int in range(1, count):
				if ages[index] > max_age:
					max_age = ages[index]
					oldest = index
			slot = oldest
		positions[slot] = local_pos
		ages[slot] = 0.0
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		var index: int = 0
		while index < count:
			var next_age: float = ages[index] + delta
			if next_age >= duration:
				count -= 1
				positions[index] = positions[count]
				ages[index] = ages[count]
			else:
				ages[index] = next_age
				index += 1
		if count == 0:
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		var last: int = textures.size() - 1
		for index: int in range(count):
			var frame_index: int = mini(int(ages[index] * fps), last)
			draw_texture(textures[frame_index], positions[index] + offsets[frame_index])


## PLACEHOLDER decoration: static, non-blocking props scattered with a fixed seed.
func _scatter_decor() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	decor_props.clear()
	rng.seed = 8 + sin_index * 7919
	var animations: PackedStringArray = DECOR_FRAMES.get_animation_names()
	# Trees are breakable obstacles now; a dead-tree floor prop would read as one.
	animations.erase("deadtree")
	while decor_props.size() < DECOR_COUNT:
		var at: Vector2 = Vector2(
			rng.randf_range(ARENA_RECT.position.x + 48.0, ARENA_RECT.end.x - 48.0),
			rng.randf_range(ARENA_RECT.position.y + 48.0, ARENA_RECT.end.y - 48.0)
		)
		if _blocked_rect(at.x, at.y, 40.0) or at.length() < LANDING_CLEARANCE or lava.point_in_lava(at, 24.0):
			continue
		var animation: StringName = StringName(animations[rng.randi() % animations.size()])
		decor_props.append([DECOR_FRAMES.get_frame_texture(animation, 0), at, rng.randf() < 0.5])
	queue_redraw()


## PLACEHOLDER lava: irregular pools of one to three overlapping blobs, deterministic
## per sin map, clear of the landing site, walls and obstacles, and spaced from each other.
func _scatter_lava() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = LAVA_SEED + sin_index * LAVA_SEED_STEP
	var target: int = rng.randi_range(LAVA_COUNT_MIN, LAVA_COUNT_MAX)
	var pool_blobs: Array = []
	var accepted: Array = [] # [center, extent] of the pools placed so far.
	for attempt: int in range(LAVA_ATTEMPTS):
		if pool_blobs.size() >= target:
			break
		var base: float = rng.randf_range(LAVA_RADIUS_MIN, LAVA_RADIUS_MAX)
		var blobs: Array = [[Vector2.ZERO, base]]
		var extent: float = base
		for extra: int in range(rng.randi_range(0, LAVA_BLOBS_MAX - 1)):
			var offset: Vector2 = Vector2.from_angle(rng.randf() * TAU) * base * rng.randf_range(0.15, 0.5)
			var radius: float = base * rng.randf_range(0.45, 0.7)
			blobs.append([offset, radius])
			extent = maxf(extent, offset.length() + radius)
		var room: Rect2 = ARENA_RECT.grow(-(extent + LAVA_SPACING))
		var at: Vector2 = Vector2(
			rng.randf_range(room.position.x, room.end.x),
			rng.randf_range(room.position.y, room.end.y)
		)
		if at.length() - extent < LANDING_CLEARANCE + LAVA_LANDING_MARGIN:
			continue
		if _blocked_rect(at.x, at.y, extent + LAVA_SPACING):
			continue
		var clear: bool = true
		for other: Array in accepted:
			if at.distance_to(other[0]) <= extent + (other[1] as float) + LAVA_SPACING:
				clear = false
				break
		if not clear:
			continue
		accepted.append([at, extent])
		for blob: Array in blobs:
			blob[0] = (blob[0] as Vector2) + at
		pool_blobs.append(blobs)
	lava.set_pools(pool_blobs)


## True when (x, y) lies within margin of an arena wall or a standing obstacle. Anything
## placed on the floor can ask this; a broken obstacle no longer counts.
func _blocked_rect(x: float, y: float, margin: float) -> bool:
	for child: Node in geometry.get_children():
		var collision: CollisionShape2D = child as CollisionShape2D
		if collision == null or not collision.shape is RectangleShape2D:
			continue
		var size: Vector2 = (collision.shape as RectangleShape2D).size + Vector2(margin, margin) * 2.0
		if Rect2(collision.position - size * 0.5, size).has_point(Vector2(x, y)):
			return true
	for child: Node in obstacles.get_children():
		var obstacle: Breakable = child as Breakable
		if obstacle != null and obstacle.is_standing() and obstacle.footprint().grow(margin).has_point(Vector2(x, y)):
			return true
	for child: Node in chests.get_children():
		if (child as Chest).footprint().grow(margin).has_point(Vector2(x, y)):
			return true
	return false


## True when the point sits in molten lava (see LavaPools.point_in_lava). Lets hazards and
## placement, e.g. the exit portal, keep clear of the pools.
func point_in_lava(point: Vector2, inset: float = 0.0) -> bool:
	return lava.point_in_lava(point, inset)
## Shrine positions: the points of a pentagram around the landing site, the first due north.
static func shrine_spots() -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for index: int in range(SHRINE_COUNT):
		spots.append(Vector2.from_angle(-PI * 0.5 + TAU * index / SHRINE_COUNT) * SHRINE_RING)
	return spots


## PLACEHOLDER obstacles, built from a fixed seed per map: Satan's shrines, the structures, then
## wall segments and trees wherever they keep open lanes and the landing site clear.
func _place_obstacles() -> void:
	for child: Node in obstacles.get_children():
		child.free()
	if sin_index != SATAN:
		for spot: Vector2 in shrine_spots():
			_add_obstacle(Breakable.Kind.SHRINE, spot, false)
	_count_shrines()
	for spot: Vector2 in STRUCTURE_SPOTS:
		_add_obstacle(Breakable.Kind.STRUCTURE, spot, false)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 88 + sin_index * 6113
	var room: Rect2 = ARENA_RECT.grow(-OBSTACLE_LANE)
	for index: int in range(WALL_COUNT + TREE_COUNT):
		var kind: Breakable.Kind = Breakable.Kind.WALL if index < WALL_COUNT else Breakable.Kind.TREE
		# shortcut: a crowded map may get fewer than the counts; fine at these densities.
		for attempt: int in range(40):
			var vertical: bool = rng.randf() < 0.5
			var size: Vector2 = Breakable.footprint_size(kind, vertical)
			var at: Vector2 = Vector2(rng.randf_range(room.position.x, room.end.x), rng.randf_range(room.position.y, room.end.y))
			var spot: Rect2 = Rect2(at - size * 0.5, size)
			if room.encloses(spot) and not spot.grow(LANDING_CLEARANCE).has_point(Vector2.ZERO) and not _crowds_obstacle(spot):
				_add_obstacle(kind, at, vertical)
				break


## Hooks up obstacles authored in a sin map scene, exactly as _add_obstacle would.
func _adopt_obstacles() -> void:
	for child: Node in obstacles.get_children():
		var obstacle: Breakable = child as Breakable
		obstacle.hit.connect(play_sfx.bind(&"enemy_hit").unbind(1))
		obstacle.broken.connect(_on_obstacle_broken)
	_count_shrines()


func _count_shrines() -> void:
	shrines_left = 0
	for child: Node in obstacles.get_children():
		if (child as Breakable).kind == Breakable.Kind.SHRINE:
			shrines_left += 1
	shrine_total = shrines_left


func _crowds_obstacle(spot: Rect2) -> bool:
	for child: Node in obstacles.get_children():
		if spot.grow(OBSTACLE_LANE).intersects((child as Breakable).footprint()):
			return true
	return false


func _add_obstacle(kind: Breakable.Kind, at: Vector2, vertical: bool) -> Breakable:
	var obstacle: Breakable = BREAKABLE_SCENE.instantiate() as Breakable
	obstacle.kind = kind
	obstacle.vertical = vertical
	obstacle.position = at
	obstacle.hit.connect(play_sfx.bind(&"enemy_hit").unbind(1))
	obstacle.broken.connect(_on_obstacle_broken)
	obstacles.add_child(obstacle)
	return obstacle


func _on_obstacle_broken(obstacle: Breakable) -> void:
	# Reused sound: the landing thud doubles as the break sound.
	play_sfx(&"land")
	_spawn_poof(obstacle.position)
	if obstacle.kind == Breakable.Kind.SHRINE:
		_on_shrine_destroyed(obstacle)


## The world heals around a fallen shrine; the last one summons the sin and stops the countdown.
func _on_shrine_destroyed(shrine: Breakable) -> void:
	shrines_left -= 1
	feathers_earned += FEATHERS_PER_SHRINE
	healed_spots.append(shrine.position)
	ready_heals.append(shrine.position)
	var light: Node2D = Node2D.new()
	light.name = &"HealedLight"
	light.position = shrine.position
	light.set_meta(&"light", HEAL_LIGHT)
	light.set_meta(&"light_radius", HEAL_RADIUS)
	light.add_to_group(&"light")
	add_child(light, true)
	play_sfx(&"holy_land", 0.0)
	queue_redraw()
	if shrines_left == 0:
		spawn_sin_boss()
	if _pact_open():
		pending_pacts += 1
		if level_up_options.is_empty() and evolution_weapon < 0 and not ended:
			_offer_pact()


## Authored chests are kept; a map without any gets CHEST_COUNT from its seed, on open ground
## away from the landing site and out of lava.
func _place_chests() -> void:
	if chests.get_child_count() == 0:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 404 + sin_index * 2749
		var placed: int = 0
		for attempt: int in range(200):
			if placed >= CHEST_COUNT:
				break
			var room: Rect2 = ARENA_RECT.grow(-OBSTACLE_LANE)
			var at: Vector2 = Vector2(rng.randf_range(room.position.x, room.end.x), rng.randf_range(room.position.y, room.end.y))
			if at.length() < CHEST_CLEARANCE or _blocked_rect(at.x, at.y, 40.0) or lava.point_in_lava(at, -40.0):
				continue
			var chest: Chest = Chest.new()
			chest.name = "Chest%d" % (placed + 1)
			chest.position = SideWeapons.on_grid(at)
			chests.add_child(chest)
			placed += 1
	for child: Node in chests.get_children():
		var chest: Chest = child as Chest
		chest.target = player
		chest.opened.connect(_on_chest_opened)


func _on_chest_opened(chest: Chest) -> void:
	play_sfx(&"pickup_item", 0.0)
	_spawn_poof(chest.global_position)
	spawn_pickup(Pickup.Kind.RELIC, chest.global_position + Vector2(0.0, 30.0), 0)


## A relic: a random side weapon the angel lacks or can still level; experience once all are maxed.
func grant_relic() -> void:
	var open: Array[int] = player.side_weapons.can_grow()
	if open.is_empty():
		add_xp(SPARE_RELIC_XP)
		return
	var kind: int = open.pick_random()
	player.side_weapons.add(kind)
	last_relic = [kind, player.side_weapons.levels[kind]]
	hud.announce_relic(kind)


## Two guarded approaches leave room to pass between them.
func _spawn_guards() -> void:
	guards.clear()
	var shrines: Array[Breakable] = []
	for child: Node in obstacles.get_children():
		var shrine: Breakable = child as Breakable
		if shrine != null and shrine.kind == Breakable.Kind.SHRINE:
			shrines.append(shrine)
	for index: int in range(mini(GUARD_COUNT, shrines.size())):
		var shrine: Breakable = shrines[mini(index * 2, shrines.size() - 1)]
		var guard: Boss = _make_boss(GUARD_HEALTH_SCALE, true)
		guard.frames = GUARD_FRAMES
		guard.radius = 22.0
		(guard.get_node(^"Sprite") as AnimatedSprite2D).position.y = -16.0
		guard.boss_name = "%s GUARD" % BOSSES[sin_index]["name"]
		guard.home = shrine.position
		guard.leash = GUARD_LEASH
		guard.position = _open_spot(shrine.position + shrine.position.normalized() * GUARD_OFFSET, guard.radius + 8.0)
		guard.died.connect(_on_guard_died)
		actors.add_child(guard)
		guards.append(guard)


func _on_guard_died(guard: Enemy) -> void:
	kills += 1
	feathers_earned += FEATHERS_PER_GUARD
	guards.erase(guard)
	play_sfx(&"enemy_death", 0.0)
	_spawn_poof(guard.global_position)
	spawn_pickup(Pickup.Kind.XP, guard.global_position, guard.xp_value)
	drop_evolution(_open_spot(guard.global_position + Vector2(0.0, 30.0), 12.0))
	spawn_pickup(Pickup.Kind.RELIC, _open_spot(guard.global_position + Vector2(30.0, 0.0), 12.0), 0)


## Drops an evolution item for a weapon that has not evolved yet (none once both have).
func drop_evolution(at: Vector2) -> Pickup:
	var open: Array[int] = []
	for which: int in [MountedPlayer.Weapon.SPEAR, MountedPlayer.Weapon.BOW]:
		if not player.is_evolved(which):
			open.append(which)
	if open.is_empty():
		return null
	return spawn_pickup(Pickup.Kind.EVOLUTION, at, open.pick_random())


func _physics_process(delta: float) -> void:
	if not ended:
		_step_pickups(delta)
	if ended or not has_landed:
		return
	elapsed += delta
	ranged_windup_left = maxf(0.0, ranged_windup_left - delta)
	if shrines_left > 0:
		shrine_time_left = maxf(0.0, shrine_time_left - delta)
		if shrine_time_left == 0.0:
			# Satan's shrines outlasted the angel.
			player.kill()
			return
	if sin_index != SATAN and shrines_left == 0 and not sin_boss_defeated and current_boss == null:
		# No shrines stand (all broken, or none were authored): the sin comes.
		spawn_sin_boss()
	if sin_index == SATAN and not sin_boss_defeated and current_boss == null:
		# The ritual: the horde comes until Satan arrives.
		ritual_left -= delta
		if ritual_left <= 0.0:
			spawn_sin_boss()
	_update_shrine_heal(delta)
	if not spawning_enabled:
		return
	if wave == 0:
		_start_wave(1)
	if in_wave_break:
		wave_time_left = maxf(0.0, wave_time_left - delta)
		if wave_time_left <= 0.0:
			_start_wave(wave + 1)
		return
	wave_time_left = maxf(0.0, wave_time_left - delta)
	if surge_left > 0.0:
		surge_left = maxf(0.0, surge_left - delta)
		if surge_left == 0.0:
			surge_next = randf_range(SURGE_GAP_MIN, SURGE_GAP_MAX)
	elif wave_time_left > 0.0:
		surge_next -= delta
		if surge_next <= 0.0:
			surge_left = SURGE_TIME
			# A line already showing (a relic find) keeps it; the title counts the surge down anyway.
			if not hud.relic_label.visible:
				hud.announce("HORDE SURGE", Hud.ALERT_TINT)
	if wave_time_left <= 0.0 and surge_left <= 0.0:
		_start_wave_break()
		return
	spawn_left -= delta
	elite_left -= delta
	var surging: bool = surge_left > 0.0
	if spawn_left <= 0.0:
		var interval: float = spawn_interval() * SIN_SPAWN_PACE[sin_index] * (SURGE_INTERVAL if surging else 1.0)
		spawn_left = interval * (2.0 if current_boss != null else 1.0)
		for count: int in range(spawn_batch() + (SURGE_BATCH if surging else 0)):
			if enemy_count < max_enemies:
				var spot: Vector2 = _random_offscreen_point()
				if not spot.is_finite():
					break
				var enemy: Enemy = spawn_enemy(_pick_enemy_type(), spot)
				# A sleeper could doze off screen and hold an elite slot forever; the next spawn takes it.
				if elite_left <= 0.0 and not enemy is Sleeper and get_tree().get_nodes_in_group(&"elites").size() < ELITE_MAX:
					_make_elite(enemy)
					elite_left = randf_range(ELITE_GAP_MIN, ELITE_GAP_MAX)


func _start_wave(next_wave: int) -> void:
	wave = next_wave
	in_wave_break = false
	wave_time_left = wave_duration
	if next_wave > 1:
		spawn_left = 0.0
	wave_started.emit(wave)


func _start_wave_break() -> void:
	if wave_break_duration <= 0.0:
		_start_wave(wave + 1)
		return
	in_wave_break = true
	wave_time_left = wave_break_duration
	wave_break_started.emit(wave + 1, wave_break_duration)


func _update_shrine_heal(delta: float) -> void:
	var spot: Vector2 = Vector2.INF
	if player.health < player.max_health and not player.is_dead:
		for center: Vector2 in ready_heals:
			if player.position.distance_squared_to(center) <= SHRINE_HEAL_RADIUS * SHRINE_HEAL_RADIUS:
				spot = center
				break
	if spot != healing_at:
		healing_at = spot
		healing_time = 0.0
	if not spot.is_finite():
		return
	healing_time += delta
	if healing_time >= SHRINE_HEAL_TIME:
		ready_heals.erase(spot)
		healing_at = Vector2.INF
		healing_time = 0.0
		player.heal(ceili(player.max_health * 0.25))
		play_sfx(&"pickup_life")
		queue_redraw()


func difficulty() -> float:
	return elapsed / DIFFICULTY_SECONDS


func difficulty_tier() -> int:
	return 1 + int(difficulty() / TIER_UNITS)


func spawn_interval() -> float:
	var rules: Dictionary = TIERS[tier]
	var wave_scale: float = 1.0 + float(maxi(1, wave) - 1) * WAVE_INTERVAL_STEP
	return maxf(MIN_SPAWN_INTERVAL, BASE_SPAWN_INTERVAL * rules["spawn_interval"] / ((1.0 + difficulty() * SPAWN_PRESSURE_GAIN * rules["spawn_pressure"]) * wave_scale))


func spawn_batch() -> int:
	var wave_bonus: int = (maxi(1, wave) - 1) / WAVE_BATCH_EVERY
	return mini(MAX_SPAWN_BATCH, 1 + int(difficulty() / 1.5) + int(TIERS[tier]["batch"]) + wave_bonus)


## Feathers this run is worth: everything earned times the tier's reward.
func feathers_total() -> int:
	return floori(feathers_earned * float(TIERS[tier]["feathers"]) * (SCORCHED_FEATHERS if scorched else 1.0) * pact_feathers)


## Search outward from the death site, keeping the whole portal clear of walls and obstacles.
func _portal_position(at: Vector2) -> Vector2:
	return _open_spot(at, ExitPortal.RADIUS + 24.0, true)


## The nearest point to `at`, searching outward in rings, with `clearance` around it free of
## walls and standing obstacles (and of lava, for the portal; enemies may spawn in lava).
func _open_spot(at: Vector2, clearance: float, avoid_lava: bool = false) -> Vector2:
	var safe: Rect2 = ARENA_RECT.grow(-clearance)
	var origin: Vector2 = at.clamp(safe.position, safe.end)
	for ring: int in range(12):
		for step: int in range(16 if ring > 0 else 1):
			var candidate: Vector2 = origin + Vector2.from_angle(TAU * step / 16.0) * ring * 40.0
			if safe.has_point(candidate) and not _blocked_rect(candidate.x, candidate.y, clearance) and not (avoid_lava and lava.point_in_lava(candidate, -clearance)):
				return candidate
	return Vector2.ZERO # Landing site is always clear.


func xp_needed() -> int:
	return 3 + level * 4


## A weighted pick from this map's mix among the roster entries unlocked by difficulty.
func _pick_enemy_type() -> int:
	var weights: Array = PENANCE_LUST_WEIGHTS if tier == 0 and sin_index == LUST else SIN_ENEMY_WEIGHTS[sin_index]
	if tier == 0 and sin_index != LUST:
		weights = weights.duplicate()
		for ranged_type: int in [FLYER, CASTER, MORTAR]:
			weights[ranged_type] *= 0.55
	var total: float = 0.0
	for index: int in range(weights.size()):
		if difficulty() >= ENEMY_UNLOCK[index]:
			total += weights[index]
	var roll: float = randf() * total
	for index: int in range(weights.size()):
		if difficulty() >= ENEMY_UNLOCK[index] and weights[index] > 0.0:
			roll -= weights[index]
			if roll < 0.0:
				return index
	return 0


func _random_offscreen_point() -> Vector2:
	var view: Rect2 = (get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(48.0)
	var angle: float = randf() * TAU
	var distance: float = maxf(randf_range(720.0, 820.0), view.size.length() * 0.5 + 1.0)
	for step: int in range(16):
		var point: Vector2 = view.get_center() + Vector2.from_angle(angle + step * TAU / 16.0) * distance
		if ARENA_RECT.grow(-30.0).has_point(point) and not _blocked_rect(point.x, point.y, 30.0):
			return point
	return Vector2.INF


func spawn_enemy(type_index: int, at: Vector2) -> Enemy:
	var data: Dictionary = ENEMY_TYPES[type_index]
	var rules: Dictionary = TIERS[tier]
	var enemy: Enemy = (data.get("scene", ENEMY_SCENE) as PackedScene).instantiate() as Enemy
	var health_scale: float = rules["health"] * (1.0 + difficulty() * HORDE_HEALTH_GAIN * rules["health_scaling"])
	enemy.max_health = maxi(1, roundi(float(data["health"]) * health_scale))
	var speed_scale: float = minf(MAX_HORDE_SPEED_SCALE, 1.0 + difficulty() * HORDE_SPEED_GAIN * rules["speed_scaling"])
	enemy.speed = float(data["speed"]) * rules["speed"] * speed_scale
	enemy.radius = float(data["radius"])
	enemy.xp_value = int(data["xp"])
	enemy.knockback_strength = float(data["knockback"])
	if data.has("split"):
		enemy.set_meta(&"split", data["split"])
	if enemy is Bomber:
		(enemy as Bomber).enemy_damage = maxi(1, roundi(Bomber.ENEMY_DAMAGE * health_scale))
	var damage_scale: float = rules["damage"] * (1.0 + difficulty() * HORDE_DAMAGE_GAIN * rules["damage_scaling"])
	enemy.contact_damage = roundi(float(data["damage"]) * damage_scale * enemy_damage_scale)
	if enemy is FlyingEnemy:
		var ranged: FlyingEnemy = enemy as FlyingEnemy
		ranged.shot_damage = roundi(ranged.shot_damage * damage_scale)
		if tier == 0:
			ranged.request_windup = _allow_ranged_windup
	enemy.frames = data["frames"] as SpriteFrames
	enemy.position = at
	enemy.target = player
	enemy.died.connect(_on_enemy_died)
	enemy.hit.connect(_on_enemy_hit)
	enemy.damaged.connect(_on_enemy_damaged)
	actors.add_child(enemy)
	enemy_count += 1
	return enemy


func _allow_ranged_windup(at: Vector2) -> bool:
	if ended or not has_landed or ranged_windup_left > 0.0:
		return false
	if not get_viewport_rect().has_point(get_canvas_transform() * at):
		return false
	ranged_windup_left = PENANCE_RANGED_SPACING
	return true


## Turns a freshly spawned horde enemy into a champion elite (PLACEHOLDER tint and ring).
func _make_elite(enemy: Enemy) -> void:
	enemy.max_health = roundi(enemy.max_health * ELITE_HEALTH)
	enemy.health = enemy.max_health
	enemy.contact_damage = roundi(enemy.contact_damage * ELITE_DAMAGE)
	if enemy is FlyingEnemy:
		(enemy as FlyingEnemy).shot_damage = roundi((enemy as FlyingEnemy).shot_damage * ELITE_DAMAGE)
	enemy.speed *= ELITE_SPEED
	if enemy is Charger:
		(enemy as Charger).dash_speed *= ELITE_SPEED
	if enemy is Bomber:
		(enemy as Bomber).enemy_damage = roundi((enemy as Bomber).enemy_damage * ELITE_DAMAGE)
	enemy.xp_value *= ELITE_XP
	enemy.add_to_group(&"elites")
	# Gilds the type's own colour rather than replacing it, so an elite caster still reads as a caster.
	enemy.sprite.self_modulate *= ELITE_TINT
	# A gold ring on a dark backing behind the sprite: at a ground enemy's feet, around a flyer in
	# the air. A child of the sprite, so enemies keep their own _draw.
	var size: float = enemy.sprite.scale.x # Drawn in the sprite's space: undo its scale.
	var ring: Node2D = Node2D.new()
	ring.name = &"EliteRing"
	ring.show_behind_parent = true
	if not enemy.flying:
		ring.position = -enemy.sprite.position / size # At the feet, like the ground tells.
	var paint: Callable = func() -> void:
		ring.draw_arc(Vector2.ZERO, (enemy.radius + 6.0) / size, 0.0, TAU, 32, Boss.BACKING, 6.0 / size)
		ring.draw_arc(Vector2.ZERO, (enemy.radius + 6.0) / size, 0.0, TAU, 32, ELITE_RING, 2.0 / size)
	ring.draw.connect(paint)
	enemy.sprite.add_child(ring)


## A boss from this map's sin, scaled by difficulty and tier; health_scale weakens guards.
## Guards never summon, so their extra tier patterns are real attacks.
func _make_boss(health_scale: float = 1.0, guard: bool = false) -> Boss:
	var data: Dictionary = BOSSES[sin_index]
	var rules: Dictionary = TIERS[tier]
	var growth: float = difficulty() * rules["boss_scaling"]
	var boss: Boss = BOSS_SCENE.instantiate() as Boss
	boss.boss_name = data["name"]
	boss.max_health = maxi(1, roundi(float(data["health"]) * health_scale * rules["boss_health"] * (1.0 + growth * BOSS_HEALTH_GAIN)))
	boss.speed = float(data["speed"]) * rules["boss_speed"] * (1.0 + growth * BOSS_SPEED_GAIN)
	boss.radius = float(data["radius"])
	boss.attack_interval = float(data["interval"]) / rules["attack_rate"]
	var damage_scale: float = rules["boss_damage"] * (1.0 + growth * BOSS_DAMAGE_GAIN)
	boss.contact_damage = roundi(float(data["damage"]) * damage_scale * enemy_damage_scale)
	boss.shot_damage = roundi(boss.shot_damage * damage_scale)
	boss.frames = data["frames"] as SpriteFrames
	boss.patterns.assign(data["patterns"])
	if tier == 0:
		boss.projectile_step = 2
	if guard:
		boss.patterns.erase(Boss.Pattern.SUMMON)
		if sin_index == LUST:
			boss.patterns.erase(Boss.Pattern.KISSES)
	elif tier == 0:
		if sin_index == LUST:
			boss.kiss_angles = [-0.32, 0.32]
		boss.attack_interval *= 1.25
		boss.recovery_scale = 1.35
		boss.contact_damage = roundi(boss.contact_damage * 0.8)
		boss.shot_damage = roundi(boss.shot_damage * 0.8)
	# Smarter tiers add the generic patterns this sin lacks, in a fixed order.
	var extras: Array[int] = []
	var extra: int = rules["patterns"]
	# A sin with its own summon rule (smart "summon") keeps summons to that rule, and a pattern a
	# sin uses in any of its phases is never an extra (it keeps its place in the fight).
	var own_summons: bool = (data.get("smart", {}) as Dictionary).has("summon")
	var own: Array = []
	for list: Array in data.get("phase_patterns", []):
		own.append_array(list)
	for pattern: int in [Boss.Pattern.CHARGE, Boss.Pattern.AIMED, Boss.Pattern.BURST, Boss.Pattern.SUMMON]:
		if extra > 0 and not boss.patterns.has(pattern) and not own.has(pattern) and not ((guard or own_summons) and pattern == Boss.Pattern.SUMMON):
			extras.append(pattern)
			extra -= 1
	boss.patterns.append_array(extras)
	# A sin with its own phases swaps in each phase's patterns (plus the same extras), combos, and
	# speeds; guards fight with phase one only (its patterns and combos, no thresholds).
	var smart: Dictionary = data.get("smart", {})
	var combo_list: Array = data.get("phase_combos", [])
	for index: int in range(combo_list.size()):
		var combo: Dictionary = (combo_list[index] as Dictionary).duplicate(true)
		if smart.has("chain_charges") and tier >= int(smart["chain_charges"]):
			# A smarter boss follows each charge with a second, re-aimed one.
			combo[Boss.Pattern.CHARGE] = [Boss.Pattern.CHARGE] + combo.get(Boss.Pattern.CHARGE, [])
		if smart.has("double_blink") and tier >= int(smart["double_blink"]) and combo.has(Boss.Pattern.BLINK):
			# A smarter Lust blinks and charges twice in a row.
			combo[Boss.Pattern.BLINK] = combo[Boss.Pattern.BLINK] + [Boss.Pattern.BLINK] + combo[Boss.Pattern.BLINK]
		if smart.has("rain_after_yawn") and tier >= int(smart["rain_after_yawn"]) and combo.has(Boss.Pattern.YAWN):
			# A smarter Sloth rains from the air right after a yawn, before it naps.
			combo[Boss.Pattern.YAWN] = [Boss.Pattern.RAIN] + combo[Boss.Pattern.YAWN]
		if smart.has("double_leap") and tier >= int(smart["double_leap"]):
			# A smarter Gluttony leaps twice in a row.
			combo[Boss.Pattern.LEAP] = [Boss.Pattern.LEAP]
		if smart.has("extra_waves") and tier >= int(smart["extra_waves"]):
			# A smarter Greed adds a coin wave to every volley.
			combo[Boss.Pattern.COINS] = combo.get(Boss.Pattern.COINS, []) + [Boss.Pattern.COINS]
		boss.phase_combos.append(combo)
	if not boss.phase_combos.is_empty():
		boss.combos = boss.phase_combos[0]
	if guard:
		boss.phase_combos.clear()
		boss.combos.clear()
		boss.phase_thresholds.clear()
	elif data.has("phase_patterns"):
		var summons: Array = smart.get("summon", [])
		var cycle_list: Array = data.get("phase_cycles", [])
		for list: Array in data["phase_patterns"]:
			var phase_list: Array[int] = []
			phase_list.assign(list)
			# A phase taken in order (Satan's seven sins) keeps exactly its own patterns.
			var in_order: bool = boss.phase_patterns.size() < cycle_list.size() and bool(cycle_list[boss.phase_patterns.size()])
			if not in_order:
				phase_list.append_array(extras)
			# Smarter bosses summon their realm's enemy once past their first phase.
			if not summons.is_empty() and tier >= int(summons[0]) and boss.phase_patterns.size() > 0 and not phase_list.has(Boss.Pattern.SUMMON):
				phase_list.append(Boss.Pattern.SUMMON)
			boss.phase_patterns.append(phase_list)
		boss.phase_thresholds.assign(data.get("phase_thresholds", [0.5]))
		boss.phase_speeds.assign(data.get("phase_speeds", []))
		boss.phase_paces.assign(data.get("phase_paces", []))
		boss.phase_tints.assign(data.get("phase_tints", []))
	boss.summon_type = int(data.get("summon_type", HUSK))
	if smart.has("summon"):
		boss.summon_type = int((smart["summon"] as Array)[1])
	if smart.has("lead_rain") and tier >= int(smart["lead_rain"]):
		boss.lead_rain = true
	if smart.has("long_bile") and tier >= int(smart["long_bile"]):
		boss.bile_time = 6.0
	if smart.has("long_sludge") and tier >= int(smart["long_sludge"]):
		boss.sludge_time = 7.0
	boss.mirrors = bool(data.get("mirrors", false))
	boss.fans_always_air = bool(data.get("fans_always_air", false))
	boss.summon_types.assign(data.get("summon_types", []))
	if not guard:
		boss.phase_cycles.assign(data.get("phase_cycles", []))
	if smart.has("rotating_beams") and tier >= int(smart["rotating_beams"]):
		boss.rotating_beams = true
	if smart.has("paired_sins") and tier >= int(smart["paired_sins"]):
		boss.cycle_pairs = true
	if smart.has("quick_mirror") and tier >= int(smart["quick_mirror"]):
		boss.quick_mirror = true
	if smart.has("two_decoys") and tier >= int(smart["two_decoys"]):
		boss.decoy_count = 2
	boss.slam_radius = float(data.get("slam_radius", Boss.SLAM_RADIUS))
	boss.slam_windup = float(data.get("slam_windup", Boss.WINDUPS[Boss.Pattern.SLAM]))
	boss.chained_charge_windup = float(data.get("chained_charge_windup", Boss.WINDUPS[Boss.Pattern.CHARGE]))
	boss.smarts = tier
	# A smarter boss re-aims chained charges (Pride's chain always re-aims).
	if (smart.has("reaim") and tier >= int(smart["reaim"])) or (smart.has("chain_charges") and tier >= int(smart["chain_charges"])):
		boss.reaim_chains = true
	if smart.has("air_fans") and tier >= int(smart["air_fans"]):
		boss.air_fans = true
	boss.xp_value = roundi((20 + sin_index * 5) * maxf(health_scale, 0.5))
	boss.knockback_strength = 0.0
	boss.target = player
	boss.hit.connect(_on_enemy_hit)
	boss.damaged.connect(_on_enemy_damaged)
	boss.attacked.connect(play_sfx.bind(&"boss_attack", 0.05).unbind(1))
	boss.phase_changed.connect(play_sfx.bind(&"boss_spawn", 0.0).unbind(1))
	boss.ate.connect(_on_boss_ate)
	return boss


## Summons this map's sin once every shrine has fallen (never twice, never after the run ends).
func spawn_sin_boss() -> Boss:
	if ended or current_boss != null or sin_boss_defeated:
		return null
	# Bypassing the guards still leads to a single boss encounter.
	for guard: Boss in guards:
		if is_instance_valid(guard):
			guard.set_physics_process(false)
			guard.queue_free()
	guards.clear()
	var boss: Boss = _make_boss()
	boss.boss_name = GlassArt.BOSS_NAMES[sin_index]
	if sin_index == SATAN:
		satan_parts.assign([boss])
		satan_max_health = boss.max_health
		satan_hand_max_health = maxi(1, roundi(satan_max_health * float(SATAN_HAND_HEALTH) / float(BOSSES[SATAN]["health"])))
		boss.max_health = satan_max_health - 2 * satan_hand_max_health
		boss.speed = 0.0
		boss.radius = SATAN_HEAD_RADIUS
		boss.satan_part = Boss.SatanPart.HEAD
		if ResourceLoader.exists(SATAN_HEAD_ART):
			boss.frames = load(SATAN_HEAD_ART) as SpriteFrames
	boss.position = _open_spot((player.global_position + Vector2.RIGHT.rotated(randf() * TAU) * 520.0).clamp(
		ARENA_RECT.position + Vector2(120.0, 120.0), ARENA_RECT.end - Vector2(120.0, 120.0)
	), boss.radius + 8.0)
	boss.died.connect(_on_boss_died)
	# Only the sin summons; guards stay local to their shrines and off the horde cap.
	boss.summon_requested.connect(_on_boss_summon)
	boss.attacked.connect(_plan_summon)
	boss.decoys_requested.connect(_on_decoys)
	actors.add_child(boss)
	GlassArt.apply_boss_palette(boss.sprite, sin_index)
	current_boss = boss
	if sin_index == SATAN:
		_spawn_satan_hands(boss)
	_show_boss_intro(boss)
	play_sfx(&"boss_spawn", 0.0)
	return boss


## Hades-style arrival card: only the arriving boss (including Satan's hands) waits; the
## player, horde, clocks, and input keep running. intro_enabled also covers the realm descent.
func _show_boss_intro(boss: Boss) -> void:
	if not intro_enabled:
		return
	var held: Array[Boss] = []
	held.assign(satan_parts if sin_index == SATAN else [boss])
	var processing: Array[bool] = []
	for part: Boss in held:
		processing.append(part.is_physics_processing())
		part.set_physics_process(false)
	boss_intro = BOSS_INTRO_SCENE.instantiate() as BossIntro
	boss_intro.map = sin_index
	boss_intro.finished.connect(_on_boss_intro_finished.bind(held, processing))
	# Beside the HUD, not inside the run: Game lifts the HUD layer out of the low-resolution
	# world view, and the card must render at native resolution like it.
	hud.get_parent().add_child(boss_intro)


func _on_boss_intro_finished(held: Array[Boss], processing: Array[bool]) -> void:
	for index: int in range(held.size()):
		if is_instance_valid(held[index]):
			held[index].set_physics_process(processing[index])
	boss_intro = null


## Satan's hands fight on their own staggered clocks, leashed to the stationary head.
func _spawn_satan_hands(head: Boss) -> void:
	var hands: Array[Boss] = []
	for side: int in [-1, 1]:
		var hand: Boss = _make_boss()
		hand.max_health = satan_hand_max_health
		hand.radius = SATAN_HAND_RADIUS
		hand.satan_part = Boss.SatanPart.HAND
		hand.satan_head = head
		hand.satan_hand_side = side
		hand.home = head.global_position
		hand.patterns.assign([Boss.Pattern.SLAM, Boss.Pattern.CHARGE])
		hand.phase_thresholds.clear()
		hand.phase_patterns.clear()
		hand.phase_combos.clear()
		hand.combos.clear()
		hand.phase_cycles.clear()
		hand.cycle_pairs = false
		if ResourceLoader.exists(SATAN_HAND_ART):
			hand.frames = load(SATAN_HAND_ART) as SpriteFrames
		hand.position = _open_spot(head.global_position + Vector2(side * SATAN_HAND_OFFSET, 40.0), hand.radius + 8.0)
		hand.died.connect(_on_boss_died)
		actors.add_child(hand)
		GlassArt.apply_boss_palette(hand.sprite, SATAN)
		hand.attack_left = hand.attack_interval * (0.5 + hands.size())
		hands.append(hand)
		satan_parts.append(hand)
	hands[0].satan_partner = hands[1]
	hands[1].satan_partner = hands[0]


func satan_health() -> int:
	var total: int = 0
	for part: Boss in satan_parts:
		if is_instance_valid(part):
			total += maxi(0, part.health)
	return total


## A summon's spots are chosen when its wind-up starts, so its marks show exactly where the
## minions will appear.
## A devoured horde enemy is simply gone: no kill, no loot, and the boss does not heal.
func _on_boss_ate(_boss: Boss, enemy: Enemy) -> void:
	if not is_instance_valid(enemy) or enemy.health <= 0:
		return
	enemy.health = 0
	enemy.collision_shape.set_deferred(&"disabled", true)
	enemy_count -= 1
	_spawn_poof(enemy.global_position)
	enemy.queue_free()


func _plan_summon(boss: Boss) -> void:
	if boss.pending != Boss.Pattern.SUMMON:
		return
	for offset: Vector2 in boss.summon_offsets():
		boss.summon_spots.append(_open_spot(boss.global_position + offset, 20.0))


func _on_boss_summon(boss: Boss, count: int) -> void:
	var offsets: Array[Vector2] = boss.summon_offsets()
	for index: int in range(count):
		if enemy_count < max_enemies:
			var at: Vector2 = boss.summon_spots[index] if index < boss.summon_spots.size() else _open_spot(boss.global_position + offsets[index % offsets.size()], 20.0)
			spawn_enemy(boss.summon_types.pick_random() if not boss.summon_types.is_empty() else boss.summon_type, at)
	boss.summon_spots.clear()


## A splitter's children spread across the line to the angel from where it fell (never onto
## the angel), within the horde cap.
func _split(rule: Dictionary, at: Vector2) -> void:
	var count: int = rule["count"]
	var side: Vector2 = (at - player.global_position).orthogonal().normalized()
	if side.is_zero_approx():
		side = Vector2.UP
	for index: int in range(count):
		if ended or enemy_count >= max_enemies:
			return
		var offset: float = (float(index) - (count - 1) * 0.5) * 48.0
		spawn_enemy(rule["type"], _open_spot(at + side * offset, 20.0))


## Sparks along the push (or away from the angel for enemies too heavy to push), and the HUD's
## damage number.
func _on_enemy_damaged(enemy: Enemy, amount: int, heavy: bool) -> void:
	if amount == 0 and enemy.blocked_last:
		# Reused sound: a blocked blow reuses the landing thud.
		play_sfx(&"land", 0.0)
	var direction: Vector2 = enemy.knockback.normalized()
	if direction.is_zero_approx():
		direction = (enemy.global_position - player.global_position).normalized()
	sparks.add(enemy.global_position - direction * enemy.radius * 0.5, direction, heavy)
	enemy_damaged.emit(enemy.global_position - Vector2(0.0, enemy.radius), amount, heavy, enemy.get_instance_id())


func _on_enemy_hit(_enemy: Enemy) -> void:
	play_sfx(&"enemy_hit")


func _on_enemy_died(enemy: Enemy) -> void:
	enemy_count -= 1
	if ended:
		return # Nothing earned after the run is over.
	kills += 1
	feathers_earned += FEATHERS_PER_KILL
	play_sfx(&"enemy_death")
	_spawn_poof(enemy.global_position)
	spawn_pickup(Pickup.Kind.XP, enemy.global_position, enemy.xp_value)
	if enemy.has_meta(&"split"):
		# Deferred: deaths arrive inside hit callbacks and physics queries.
		_split.call_deferred(enemy.get_meta(&"split"), enemy.global_position)
	if randf() < heart_drop_chance * player.luck:
		spawn_pickup(Pickup.Kind.HEART, enemy.global_position + Vector2(12.0, 0.0), 20)
	if randf() < item_drop_chance * player.luck:
		spawn_pickup(Pickup.Kind.ITEM, enemy.global_position, randi() % ITEMS.size())
	if randf() < feather_drop_chance * player.luck:
		spawn_pickup(Pickup.Kind.FEATHER, enemy.global_position + Vector2(0.0, 12.0), FEATHER_GEM_VALUE)
	if randf() < evolution_drop_chance * player.luck:
		drop_evolution(enemy.global_position + Vector2(-12.0, 0.0))
	if enemy.is_in_group(&"elites"):
		spawn_pickup(Pickup.Kind.FEATHER, enemy.global_position + Vector2(0.0, -12.0), FEATHER_GEM_VALUE)


## PLACEHOLDER decoys (Envy): weak, darker copies that only fire its aimed fans. They are not
## part of the horde (no count, no loot), only the real boss has the name tag and health bar,
## and they vanish with it. At most the call's count stand at once.
const DECOY_HEALTH_SCALE: float = 0.08


## Raises a decoy on each spot the boss marked (planned when its tell started, on open ground).
func _on_decoys(boss: Boss, _count: int) -> void:
	for spot: Vector2 in boss.decoy_plan:
		var decoy: Boss = _make_boss(DECOY_HEALTH_SCALE, true)
		decoy.boss_name = "DECOY"
		decoy.patterns.assign([Boss.Pattern.AIMED])
		decoy.air_fans = boss.air_fans
		decoy.mirrors = true
		decoy.xp_value = 0
		decoy.add_to_group(&"decoys")
		decoy.position = spot
		decoy.died.connect(func(gone: Enemy) -> void: _spawn_poof(gone.global_position))
		actors.add_child(decoy)
		GlassArt.apply_boss_palette(decoy.sprite, sin_index)
		decoy.sprite.self_modulate = Boss.DECOY_TINT


## The sin falls: the map is won. Satan instead pays and wins only with his third part;
## each lost hand pushes the living head one phase forward, without a part-level reward.
func _on_boss_died(enemy: Enemy) -> void:
	if sin_index == SATAN:
		var gone: Boss = enemy as Boss
		if gone.satan_part == Boss.SatanPart.HAND:
			for part: Boss in satan_parts:
				if is_instance_valid(part) and part.satan_part == Boss.SatanPart.HEAD and part.health > 0:
					part.advance_phase()
					break
		for part: Boss in satan_parts:
			if is_instance_valid(part) and part.health > 0:
				current_boss = part
				play_sfx(&"boss_death", 0.0)
				_spawn_poof(enemy.global_position)
				return
	for decoy: Node in get_tree().get_nodes_in_group(&"decoys"):
		decoy.queue_free()
	kills += 1
	feathers_earned += FEATHERS_PER_SATAN if sin_index == SATAN else FEATHERS_PER_SIN
	var at: Vector2 = enemy.global_position
	current_boss = null
	sin_boss_defeated = true
	play_sfx(&"boss_death", 0.0)
	_spawn_poof(at)
	_end_run(true)


func spawn_pickup(kind: Pickup.Kind, at: Vector2, value: int) -> Pickup:
	var pickup: Pickup = Pickup.new()
	pickup.kind = kind
	if kind == Pickup.Kind.ITEM or kind == Pickup.Kind.EVOLUTION:
		pickup.item_index = value
	else:
		pickup.value = value
	pickup.position = at
	pickup.target = player
	pickup.managed = true
	pickup.collected.connect(_on_pickup_collected)
	pickups.add_child(pickup)
	active_pickups.append(pickup)
	return pickup


func _step_pickups(delta: float) -> void:
	if (active_pickups.is_empty() and attracted_pickups.is_empty()) or not is_instance_valid(player) or player.is_dead:
		return
	var player_pos: Vector2 = player.global_position
	var collect_r2: float = Pickup.COLLECT_RADIUS * Pickup.COLLECT_RADIUS
	var pull_r2: float = player.pickup_radius * player.pickup_radius
	var full_health: bool = player.health >= player.max_health
	var pull_accel: float = 900.0 * delta
	pickup_anim_accum += delta
	var advance_anim: bool = pickup_anim_accum >= 0.125
	if advance_anim:
		pickup_anim_accum -= 0.125
		pickup_anim_tick += 1
	# Attracted pickups move every physics tick for smooth pull-in.
	var ai: int = attracted_pickups.size() - 1
	while ai >= 0:
		var pickup: Pickup = attracted_pickups[ai]
		if not is_instance_valid(pickup):
			var last_a: int = attracted_pickups.size() - 1
			if ai != last_a and is_instance_valid(attracted_pickups[last_a]):
				attracted_pickups[ai] = attracted_pickups[last_a]
			attracted_pickups.pop_back()
			ai = mini(ai - 1, attracted_pickups.size() - 1)
			continue
		if advance_anim:
			pickup.frame = (pickup.anim_phase + pickup_anim_tick) % pickup.anim_frames
		if pickup.kind == Pickup.Kind.HEART and full_health:
			ai -= 1
			continue
		var dx: float = player_pos.x - pickup.position.x
		var dy: float = player_pos.y - pickup.position.y
		var dist2: float = dx * dx + dy * dy
		if dist2 <= collect_r2:
			var last_a: int = attracted_pickups.size() - 1
			if ai != last_a and is_instance_valid(attracted_pickups[last_a]):
				attracted_pickups[ai] = attracted_pickups[last_a]
			attracted_pickups.pop_back()
			pickup.collected.emit(pickup)
			pickup.queue_free()
			ai = mini(ai - 1, attracted_pickups.size() - 1)
			continue
		var distance: float = sqrt(dist2)
		pickup.pull_speed += pull_accel
		if distance > 0.0001:
			var step: float = minf(distance, pickup.pull_speed * delta) / distance
			pickup.position = Vector2(pickup.position.x + dx * step, pickup.position.y + dy * step)
		ai -= 1
	# Resting pickups are scanned in 3 staggered slices (20 Hz) once a pile grows large.
	var total: int = active_pickups.size()
	if total == 0:
		return
	var start: int = 0
	var stop: int = total
	if total > 32 and not advance_anim:
		var slice: int = pickup_scan_slice
		pickup_scan_slice = (pickup_scan_slice + 1) % 3
		start = (total * slice) / 3
		stop = (total * (slice + 1)) / 3
	var index: int = stop - 1
	while index >= start:
		if index >= active_pickups.size():
			index = active_pickups.size() - 1
			continue
		var pickup: Pickup = active_pickups[index]
		if not is_instance_valid(pickup):
			var last: int = active_pickups.size() - 1
			if index != last and is_instance_valid(active_pickups[last]):
				active_pickups[index] = active_pickups[last]
			active_pickups.pop_back()
			index -= 1
			continue
		if advance_anim:
			pickup.frame = (pickup.anim_phase + pickup_anim_tick) % pickup.anim_frames
		if pickup.kind == Pickup.Kind.HEART and full_health:
			index -= 1
			continue
		var dx: float = player_pos.x - pickup.position.x
		var dy: float = player_pos.y - pickup.position.y
		var dist2: float = dx * dx + dy * dy
		if dist2 <= collect_r2:
			var last: int = active_pickups.size() - 1
			if index != last and is_instance_valid(active_pickups[last]):
				active_pickups[index] = active_pickups[last]
			active_pickups.pop_back()
			pickup.collected.emit(pickup)
			pickup.queue_free()
			index -= 1
			continue
		if dist2 <= pull_r2 and (pickup.kind == Pickup.Kind.XP or pickup.kind == Pickup.Kind.HEART or pickup.kind == Pickup.Kind.FEATHER):
			pickup.attracted = true
			var last: int = active_pickups.size() - 1
			if index != last and is_instance_valid(active_pickups[last]):
				active_pickups[index] = active_pickups[last]
			active_pickups.pop_back()
			attracted_pickups.append(pickup)
		index -= 1


func _on_pickup_collected(pickup: Pickup) -> void:
	match pickup.kind:
		Pickup.Kind.XP:
			play_sfx(&"pickup_xp", 0.15)
			add_xp(pickup.value)
		Pickup.Kind.HEART:
			play_sfx(&"pickup_life", 0.0)
			player.heal(pickup.value)
		Pickup.Kind.ITEM:
			play_sfx(&"pickup_item", 0.0)
			var item: Dictionary = ITEMS[pickup.item_index]
			items.append(item)
			_apply_bonus(item["stat"] as String, float(item["amount"]))
		Pickup.Kind.RELIC:
			play_sfx(&"pickup_item", 0.0)
			grant_relic()
		Pickup.Kind.FEATHER:
			play_sfx(&"pickup_xp", 0.1)
			feathers_earned += pickup.value
		Pickup.Kind.EVOLUTION:
			play_sfx(&"pickup_item", 0.0)
			# Once per weapon per run: a spare item is experience instead.
			if player.is_evolved(pickup.item_index):
				add_xp(SPARE_EVOLUTION_XP)
			elif not ended:
				_offer_evolution(pickup.item_index)


## Pauses for the weapon's two evolution paths; a level-up waits until it is chosen.
func _offer_evolution(which: int) -> void:
	evolution_weapon = which
	get_tree().paused = true
	play_sfx(&"level_up", 0.0)
	hud.show_evolution(which, EVOLUTIONS[which])


## Takes path index 0 or 1 for the weapon on offer, then any queued level-up.
func choose_evolution(index: int) -> void:
	if evolution_weapon < 0 or index < 0 or index >= EVOLUTIONS[evolution_weapon].size():
		return
	player.evolve(evolution_weapon, index + 1)
	evolution_weapon = -1
	hud.hide_evolution()
	_offer_next_choice()


func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		pending_level_ups += 1
	if pending_level_ups > 0 and level_up_options.is_empty() and evolution_weapon < 0 and not ended:
		_offer_level_up()


func _offer_level_up() -> void:
	var pool: Array[Dictionary] = UPGRADES.duplicate()
	# Haste at its floor would do nothing.
	if player.haste <= MountedPlayer.HASTE_FLOOR + 0.001:
		pool = pool.filter(func(upgrade: Dictionary) -> bool: return upgrade["stat"] != "haste")
	pool.shuffle()
	level_up_options.assign(pool.slice(0, 3))
	get_tree().paused = true
	play_sfx(&"level_up", 0.0)
	hud.show_level_up(level_up_options)


## A pact offer: two untaken pacts at random (or the one left) and leaving without one.
func _offer_pact() -> void:
	var pool: Array[Dictionary] = PACTS.filter(func(pact: Dictionary) -> bool: return not pacts.has(pact["id"]))
	pool.shuffle()
	level_up_options.assign(pool.slice(0, 2))
	level_up_options.append(PACT_LEAVE)
	get_tree().paused = true
	play_sfx(&"level_up", 0.0)
	hud.show_level_up(level_up_options, "SHRINE PACT - TAKE ONE OR LEAVE")


## True while another pact can be taken (under PACT_MAX, and one is left untaken).
func _pact_open() -> bool:
	return pacts.size() < PACT_MAX and pacts.size() < PACTS.size()


## The next waiting choice (a pact offer first, then a level-up), or back to play. Offers
## queued before the last pact was taken lapse.
func _offer_next_choice() -> void:
	if not _pact_open():
		pending_pacts = 0
	if pending_pacts > 0:
		_offer_pact()
	elif pending_level_ups > 0:
		_offer_level_up()
	else:
		hud.hide_level_up()
		get_tree().paused = false


func choose_upgrade(index: int) -> void:
	if index < 0 or index >= level_up_options.size():
		return
	var upgrade: Dictionary = level_up_options[index]
	if upgrade.has("id"):
		pending_pacts -= 1
		if upgrade["id"] != "":
			_take_pact(upgrade["id"] as String)
	else:
		_apply_bonus(upgrade["stat"] as String, float(upgrade["amount"]))
		pending_level_ups -= 1
	level_up_options.clear()
	_offer_next_choice()


func _take_pact(id: String) -> void:
	pacts.append(id)
	match id:
		"glass_light":
			player.might += GLASS_MIGHT
			player.max_health = maxi(1, roundi(player.max_health * GLASS_HEALTH))
			player.health = mini(player.health, player.max_health)
		"golden_tithe":
			pact_feathers *= TITHE_FEATHERS
			heart_drop_chance *= TITHE_HEARTS
		"swift_blood":
			player.haste = maxf(MountedPlayer.HASTE_FLOOR, player.haste * SWIFT_COOLDOWN)
			player.dash_cooldown = maxf(0.1, player.dash_cooldown * SWIFT_COOLDOWN)
			enemy_damage_scale *= SWIFT_ENEMY_DAMAGE
			for actor: Node in actors.get_children():
				if actor is Enemy:
					(actor as Enemy).contact_damage = roundi((actor as Enemy).contact_damage * SWIFT_ENEMY_DAMAGE)


func _apply_bonus(stat: String, amount: float) -> void:
	match stat:
		"damage":
			player.spear_damage += int(amount)
		"attack_speed":
			player.thrust_cooldown = maxf(0.1, player.thrust_cooldown * amount)
			player.thrust_duration = maxf(0.1, player.thrust_duration * amount)
		"reach":
			player.spear_reach += amount
		"speed":
			player.movement_speed += amount
		"max_health":
			player.max_health += int(amount)
			player.heal(int(amount))
		"magnet":
			player.pickup_radius += amount
		"pierce":
			player.spear_pierce += int(amount)
		"dash":
			player.dash_cooldown = maxf(0.1, player.dash_cooldown * amount)
		"bow_damage":
			player.bow_damage += int(amount)
		"bow_speed":
			player.bow_cooldown = maxf(0.05, player.bow_cooldown * amount)
			player.bow_finisher_cooldown = maxf(0.05, player.bow_finisher_cooldown * amount)
		"bow_pierce":
			player.bow_pierce += int(amount)
		"heal":
			player.heal(player.max_health)
		"might":
			player.might += amount
		"armor":
			player.armor += int(amount)
		"haste":
			player.haste = maxf(MountedPlayer.HASTE_FLOOR, player.haste * amount)
		"luck":
			player.luck += amount
		"flight":
			player.flight_time += amount
			player.flight_stamina = player.flight_time
		_:
			push_error("Unknown bonus stat: %s" % stat)


func _on_player_died() -> void:
	_end_run(false)


func _end_run(won: bool) -> void:
	if ended:
		return
	ended = true
	victory = won
	# Nothing already in flight may act on the ended run: arrows, feathers, and falling light.
	for child: Node in get_children():
		if child is Arrow or child is LightRain:
			child.queue_free()
	for child: Node in chests.get_children():
		child.set_physics_process(false)
	music.stop()
	play_sfx(&"victory" if won else &"defeat", 0.0)
	# No choice survives the end (won or lost), or the paused tree would hold the ending back.
	hud.hide_level_up()
	hud.hide_evolution()
	evolution_weapon = -1
	pending_level_ups = 0
	pending_pacts = 0
	level_up_options.clear()
	get_tree().paused = false
	var tween: Tween = create_tween()
	if won:
		# The angel rises in a beam and the whole realm heals beneath it; the horde is gone.
		for child: Node in actors.get_children():
			child.queue_free()
		for child: Node in pickups.get_children():
			child.queue_free()
		if is_instance_valid(exit_portal):
			exit_portal.queue_free()
		player.begin_ascent(ASCENT_HEIGHT, ASCENT_TIME)
		tween.set_parallel()
		tween.tween_property(self, ^"heal_world", 1.0, ASCENT_TIME).set_trans(Tween.TRANS_SINE)
		# The darkness lifts from the shader's own ambient (unset until changed, so read its default).
		var lighting: ShaderMaterial = $Lighting.material
		var ambient: Variant = lighting.get_shader_parameter(&"ambient")
		if ambient == null:
			ambient = RenderingServer.shader_get_parameter_default(lighting.shader.get_rid(), &"ambient")
		if ambient is Color:
			tween.tween_method(func(value: Color) -> void: lighting.set_shader_parameter(&"ambient", value), ambient, SAVED_AMBIENT, ASCENT_TIME).set_trans(Tween.TRANS_SINE)
		return
	# The angel falls and the world dims; the end card follows.
	tween.tween_property(self, ^"modulate", FALLEN_TINT, FALL_TIME)
	tween.tween_callback(_show_ending.bind(false))


func _on_ascended() -> void:
	player.visible = false
	_show_ending(true)


func _show_ending(won: bool) -> void:
	ending_done = true
	hud.show_end(won)
	finished.emit(won)


func _draw() -> void:
	# PLACEHOLDER arena art: the corrupted plain, its static props, the landing site, and the
	# arena walls. Breakable obstacles draw themselves.
	draw_rect(ARENA_RECT.grow(400.0), Color("070109"))
	var tile: float = 32.0 * PIXEL_SCALE
	var variants: int = FLOOR_FRAMES.get_frame_count(&"tiles")
	var columns: int = int(ARENA_RECT.size.x / tile)
	var rows: int = int(ARENA_RECT.size.y / tile)
	for row: int in range(rows):
		for column: int in range(columns):
			# Mostly plain tiles, with rare marked variants.
			var roll: int = (column * 73856093 ^ row * 19349663 ^ sin_index * 83492791) & 0xffff
			var variant: int = 0 if roll % 13 != 0 else 1 + (roll / 13) % (variants - 1)
			var at: Vector2 = ARENA_RECT.position + Vector2(column, row) * tile
			draw_texture_rect(FLOOR_FRAMES.get_frame_texture(&"tiles", variant), Rect2(at, Vector2(tile, tile)), false, REALM_TINTS[sin_index])
	# PLACEHOLDER healed ground around each fallen shrine, then the whole realm once won.
	for spot: Vector2 in healed_spots:
		draw_circle(spot, HEAL_RADIUS, HEAL_COLOR)
	for spot: Vector2 in ready_heals:
		draw_arc(spot, SHRINE_HEAL_RADIUS, 0.0, TAU, 64, Color("bee5cf"), 2.0)
	if heal_world > 0.0:
		draw_rect(ARENA_RECT, Color(HEAL_COLOR, HEAL_COLOR.a * heal_world))
	var landing: Texture2D = LANDING_FRAMES.get_frame_texture(&"idle", 0)
	draw_texture_rect(landing, Rect2(-landing.get_size() * PIXEL_SCALE * 0.5 + Vector2(0.0, 12.0), landing.get_size() * PIXEL_SCALE), false)
	for prop: Array in decor_props:
		var texture: Texture2D = prop[0]
		var size: Vector2 = texture.get_size() * PIXEL_SCALE
		var bounds: Rect2 = Rect2(prop[1] as Vector2 - size * 0.5, size)
		if prop[2]:
			bounds = Rect2(bounds.position + Vector2(size.x, 0.0), Vector2(-size.x, size.y))
		draw_texture_rect(texture, bounds, false)
	for child: Node in geometry.get_children():
		var collision: CollisionShape2D = child as CollisionShape2D
		if collision == null or not collision.shape is RectangleShape2D:
			continue
		var size: Vector2 = (collision.shape as RectangleShape2D).size
		var bounds: Rect2 = Rect2(collision.position - size * 0.5, size)
		draw_rect(bounds, Color("1e182e"))
		draw_rect(bounds, Color("070109"), false, 4.0)
