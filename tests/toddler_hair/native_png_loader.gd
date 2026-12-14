extends ResourceFormatLoader
## Test harness: load source PNGs directly while a fresh editor import is running.
func _get_recognized_extensions() -> PackedStringArray:
    return PackedStringArray(["png", "ctex"])
func _handles_type(type: StringName) -> bool:
    return type in [&"Texture2D", &"CompressedTexture2D", &"ImageTexture"]
func _get_resource_type(path: String) -> String:
    return "Texture2D" if path.get_extension() in ["png", "ctex"] else ""
func _exists(path: String) -> bool:
    return FileAccess.file_exists(path)
func _load(path: String, original_path: String, _use_sub_threads: bool, _cache_mode: int) -> Variant:
    var source := original_path if original_path.ends_with(".png") else path
    if not source.ends_with(".png"):
        return ERR_FILE_UNRECOGNIZED
    if source.begins_with("res://assets/hair/approved_toddler_classic_straight/") or source.begins_with("res://assets/hair/approved_toddler_wavy_updos/") or source.begins_with("res://assets/hair/approved_toddler_regular_wavy/"):
        var settings := ConfigFile.new()
        if settings.load(source + ".import") != OK:
            return ERR_FILE_CANT_READ
        var imported := CompressedTexture2D.new()
        var status := imported.load(str(settings.get_value("remap", "path")))
        return imported if status == OK else status
    var image := Image.new()
    if image.load_png_from_buffer(FileAccess.get_file_as_bytes(source)) != OK:
        return ERR_FILE_CANT_READ
    return ImageTexture.create_from_image(image)
