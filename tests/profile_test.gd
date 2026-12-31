extends SceneTree
const P = preload("res://scripts/start_profile.gd")
func _init() -> void:
	var gib := 1073741824
	for row in [[false,false,2,false],[true,false,4,true],[true,false,6,false],[true,true,6,true],[true,false,0,true],[true,false,3,true]]:
		assert(P.compact(row[0], row[1], row[2]*gib)==row[3])
	for small in [true,false]:
		for saved in [true,false]:
			var d := {"detail": 1, "quality": 1, "motion": 1, "light": 1, "frames": 2}
			P.defaults(d, small, saved)
			for k in ["detail","quality","motion","light"]:
				assert(d[k]==(0 if small and not saved else 1))
			assert(d.frames==2)
			assert(P.simple_menu(small,d.detail)==(small and not saved))
	print("PASS profile")
	quit()
