extends Node
var failures:=0
func check(label:String, cond:bool, _more:="") -> void:
	if not cond: failures+=1
	print("PASS " if cond else "FAIL ",label)
func _ready() -> void:
	preload("res://tests/fort.gd").run(self)
	print("END ",failures)
	get_tree().quit(failures)
