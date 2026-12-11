extends SceneTree
## Godot half of the sprite tracer; run by tools/trace_sprites.py, not by hand.
##   export <dir>: writes each generated sprite's packed sheet (PNG) and its animations (JSON).
##   bake <dir>: turns the traced 4x sheets (and their UI copies) into res://assets/art/traced/<name>.res textures
##   and <name>.tres SpriteFrames with the same animations, timing and frame sizes.
## The texture keeps the old sheet's size in pixels (size_override), so a traced frame
## draws at exactly the size and offset of the pixel frame it replaces.

const SOURCE_DIR: String = "res://assets/art/placeholder/"
const OUT_DIR: String = "res://assets/art/traced/"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in ["export", "bake"]:
		push_error("Usage: -- export|bake <dir>")
		quit(1)
		return
	var failed: bool = _export(args[1]) if args[0] == "export" else _bake(args[1])
	quit(1 if failed else 0)


func _sources() -> PackedStringArray:
	var names: PackedStringArray = []
	for file: String in DirAccess.get_files_at(SOURCE_DIR):
		if file.ends_with(".aseprite"):
			names.append(file.get_basename())
	return names


func _export(dir: String) -> bool:
	for source: String in _sources():
		var frames: SpriteFrames = load(SOURCE_DIR + source + ".aseprite") as SpriteFrames
		var sheet: Texture2D = null
		var animations: Array = []
		for animation: StringName in frames.get_animation_names():
			var cells: Array = []
			for index: int in frames.get_frame_count(animation):
				var cell: AtlasTexture = frames.get_frame_texture(animation, index) as AtlasTexture
				sheet = cell.atlas
				cells.append({"region": [cell.region.position.x, cell.region.position.y, cell.region.size.x, cell.region.size.y], "duration": frames.get_frame_duration(animation, index)})
			animations.append({"name": animation, "speed": frames.get_animation_speed(animation), "loop": frames.get_animation_loop(animation), "frames": cells})
		var name: String = source.trim_prefix("placeholder_")
		if sheet.get_image().save_png(dir.path_join(name + ".png")) != OK:
			return true
		var file: FileAccess = FileAccess.open(dir.path_join(name + ".json"), FileAccess.WRITE)
		file.store_string(JSON.stringify({"size": [sheet.get_width(), sheet.get_height()], "animations": animations}, "\t"))
	return false


func _bake(dir: String) -> bool:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	for file: String in DirAccess.get_files_at(dir):
		if not file.ends_with(".traced.json"):
			continue
		var name: String = file.trim_suffix(".traced.json")
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(name + ".traced.json")))
		var image: Image = Image.load_from_file(dir.path_join(name + ".traced.png"))
		image.generate_mipmaps()
		var texture: PortableCompressedTexture2D = PortableCompressedTexture2D.new()
		texture.keep_compressed_buffer = true
		texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		texture.size_override = Vector2(layout["size"][0], layout["size"][1])
		var texture_path: String = OUT_DIR + name + ".res"
		if ResourceSaver.save(texture, texture_path) != OK:
			return true
		texture = load(texture_path) as PortableCompressedTexture2D
		var frames: SpriteFrames = SpriteFrames.new()
		frames.remove_animation(&"default")
		for animation: Dictionary in layout["animations"]:
			var anim: StringName = StringName(animation["name"])
			frames.add_animation(anim)
			frames.set_animation_speed(anim, animation["speed"])
			frames.set_animation_loop(anim, animation["loop"])
			for cell: Dictionary in animation["frames"]:
				var region: Array = cell["region"]
				var atlas: AtlasTexture = AtlasTexture.new()
				atlas.atlas = texture
				atlas.region = Rect2(region[0], region[1], region[2], region[3])
				atlas.filter_clip = true
				frames.add_frame(anim, atlas, cell["duration"])
		if ResourceSaver.save(frames, OUT_DIR + name + ".tres") != OK:
			return true
		print("baked ", name)
	return false
