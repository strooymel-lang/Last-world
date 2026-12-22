extends ColorRect

const MENU := preload("res://scenes/menu.tscn")
var leaving := false

func _ready() -> void:
	var author: RichTextLabel = $Author
	author.modulate.a = 0.0
	var fade := create_tween().set_trans(Tween.TRANS_SINE)
	fade.tween_property(author, "modulate:a", 1.0, 0.32)
	fade.tween_interval(0.82)
	fade.tween_property(author, "modulate:a", 0.0, 0.31)
	fade.tween_callback(finish)

func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey) and event.is_pressed():
		get_viewport().set_input_as_handled()
		finish()

func finish() -> void:
	if leaving: return
	leaving = true
	get_tree().change_scene_to_packed(MENU)
