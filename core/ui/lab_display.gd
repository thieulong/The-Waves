extends Label

var update_elapsed: float = 0.25

func _process(delta: float) -> void:
	update_elapsed += delta
	if update_elapsed < 0.25:
		return
	update_elapsed = 0.0
	var capture_hint: String = "Click to capture"
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		capture_hint = "WASD move   Mouse look   Esc release"
	text = "%d FPS    %s   R reset" % [Engine.get_frames_per_second(), capture_hint]
