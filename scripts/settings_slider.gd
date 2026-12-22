extends HSlider

# The thumb tracks the pointer continuously. Only the committed setting is discrete.
signal profile_preview(target: float)
var tracking := false
var glide: Tween

func _ready() -> void:
	drag_started.connect(begin_drag)
	drag_ended.connect(end_drag)

func stop_glide() -> void:
	if glide != null and glide.is_valid():
		glide.kill()

func begin_drag() -> void:
	stop_glide()
	tracking = true
	step = 0.0

func end_drag(_changed: bool) -> void:
	tracking = false
	if max_value == 1.0: step = 0.001

func settle(target: float) -> void:
	stop_glide()
	step = 0.0
	if is_equal_approx(target, value):
		set_value_no_signal(target)
		step = 1.0
		return
	glide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	glide.tween_method(set_value_no_signal, value, target, 0.16)
	glide.tween_callback(func(): step = 1.0)

func sync_profile(target: float) -> void:
	profile_preview.emit(target)
	settle(target)
