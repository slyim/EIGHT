class_name GlassArt
extends RefCounted
## The team's stained-glass portraits and their corresponding combat sprite palettes.

const SHADER: Shader = preload("res://shaders/stained_glass.gdshader")
const BOSS_ART: Array[String] = [
	"res://assets/art/vector/odin.png", "res://assets/art/vector/midas.png", "res://assets/art/vector/lilith.png",
	"res://assets/art/vector/loki.png", "res://assets/art/vector/wendigo.png",
	"res://assets/art/vector/kerberos.png", "res://assets/art/vector/edward.png", "res://assets/art/vector/satan.png",
]
const BOSS_NAMES: Array[String] = ["ODIN", "MIDAS", "LILITH", "LOKI", "WENDIGO", "KERBEROS", "EDWARD", "SATAN"]
## Each pair maps one sprite ink to a color sampled from the corresponding portrait.
const BOSS_INKS: Array[Array] = [
	[0x729aa1, 0x689ba3, 0x6b2c40, 0x3d607a, 0x995154, 0x2a3851],
	[0xb7836b, 0xc4e2d7, 0x995154, 0x689ba3, 0x6b2c40, 0x3d607a, 0x310e25, 0x2a3851],
	[0x97576c, 0x85ba4c, 0x6e3f5f, 0x0d6e4b, 0x6b2c40, 0x763e5f, 0x310e25, 0x201933],
	[0x2f6b4e, 0x0d6e4b, 0x123735, 0x0a3936, 0x4b974f, 0x239944, 0x91b95b, 0xdecd8a],
	[0xb7836b, 0x689ba3, 0x995154, 0x0a3936, 0x6b2c40, 0x74273f, 0x310e25, 0x071921],
	[0x6b2c40, 0x74273f, 0x995154, 0xa64b54, 0x310e25, 0x140c1a, 0x446077, 0x3d607a],
	[0x729aa1, 0xa64b54, 0x446077, 0x74273f, 0x2e3850, 0x511c2a, 0xcaebe0, 0xdecd8a],
	[0x995154, 0xa64b54, 0x6b2c40, 0x74273f, 0x310e25, 0x360e27, 0x446077, 0x2a3851],
]


static func apply_boss_palette(sprite: CanvasItem, map: int) -> void:
	var inks: Array = BOSS_INKS[map]
	sprite.set_instance_shader_parameter(&"emission_scale", 0.65)
	var light: Color = sprite.get_meta(&"light", Color.TRANSPARENT)
	light.a *= 0.65
	sprite.set_meta(&"light", light)
	for slot: int in range(inks.size() >> 1):
		var source: Color = Color.hex((int(inks[slot * 2]) << 8) | 255)
		var target: Color = Color.hex((int(inks[slot * 2 + 1]) << 8) | 255)
		sprite.set_instance_shader_parameter(StringName("ink_from_%d" % slot), Vector3(source.r, source.g, source.b))
		sprite.set_instance_shader_parameter(StringName("ink_to_%d" % slot), Vector3(target.r, target.g, target.b))


static func has_boss_art(map: int) -> bool:
	return map >= 0 and map < BOSS_ART.size() and not BOSS_ART[map].is_empty()


static func material() -> ShaderMaterial:
	var glass: ShaderMaterial = ShaderMaterial.new()
	glass.shader = SHADER
	glass.set_shader_parameter(&"sweep_strength", 0.25)
	return glass


static func dress(portrait: TextureRect) -> void:
	# Smooth vector art is deliberately not sampled like the world's pixel sprites.
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.material = material()
