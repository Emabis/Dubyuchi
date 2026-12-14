extends "res://tests/toddler_hair/test_saved_fastenings.gd"
var source_loader := preload("res://tests/toddler_hair/native_png_loader.gd").new()
func _initialize() -> void:
    ResourceLoader.add_resource_format_loader(source_loader, true)
    super._initialize()
