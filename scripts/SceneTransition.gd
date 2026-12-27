extends CanvasLayer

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
