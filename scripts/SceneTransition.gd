extends CanvasLayer

# Overlap large texture decodes with the existing fades. Load scripts and
# scenes on the main thread, including the cyclic Rivet catalog references.
static func request_textures(files: Array) -> Array[String]:
	var pending: Array[String] = []
	for file in files:
		var path := "res://assets/" + String(file)
		if not ResourceLoader.has_cached(path) and ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			pending.append(path)
	return pending

static func load_scene(path: String, pending: Array[String]) -> PackedScene:
	# Keep references alive until the scene has acquired its dependencies.
	var textures := []
	for file in pending:
		textures.append(ResourceLoader.load_threaded_get(file))
	return load(path)

func _ready() -> void:
	layer = 100
	process_mode = PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color("#0d1928")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fade := create_tween()
	fade.tween_property(shade, "modulate:a", 0.0, 0.36).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(queue_free)
