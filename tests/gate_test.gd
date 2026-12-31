extends SceneTree
var calls:=0
func _init()->void:
	run.call_deferred()
func run()->void:
	var Clip=load("res://scripts/gate_movie.gd")
	for mode in ["mute","skip","play"]:
		var m=Clip.new()
		root.add_child(m)
		m.closed.connect(func(): calls+=1)
		var before:=calls
		var vol:=0.0 if mode=="mute" else 0.6
		m.start(vol,vol)
		assert(m.lines.playing==(mode!="mute"))
		assert(m.night.playing==(mode!="mute"))
		m.notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
		m._process(0.5)
		assert(m.elapsed==0)
		m.notification(MainLoop.NOTIFICATION_APPLICATION_RESUMED)
		if mode=="skip": m.skip.pressed.emit()
		elif mode=="mute":
			m._process(2.4)
			assert(m.caption.text=="Рейнар? Ты где?")
			m._process(20)
		else:
			while m.elapsed<6.6: await process_frame
			assert(absf(m.elapsed-m.lines.get_playback_position())<0.45)
			assert(m.current==3 and m.lines.playing)
			await m.closed
			assert(m.elapsed>=22 and m.elapsed<23)
		m.finish()
		assert(calls==before+1)
		print("PASS ",mode)
	quit()
