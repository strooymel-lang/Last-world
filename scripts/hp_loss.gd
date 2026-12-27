extends RefCounted
# Actual lost HP after armour, independent of healing or when the card opened.
const PERIOD:=3.0
var hits:Array[Vector2]=[]

func _expire(now:float)->void:
	while not hits.is_empty() and now-hits[0].x>=PERIOD:
		hits.pop_front()

func note(now:float,hp:float,damage:float)->void:
	var lost:=minf(hp,damage)
	if lost<=0: return
	_expire(now)
	if not hits.is_empty() and is_equal_approx(hits[-1].x,now):
		hits[-1].y+=lost
	else:
		hits.append(Vector2(now,lost))

func total(now:float)->float:
	_expire(now)
	var n:=0.0
	for hit in hits: n+=hit.y
	return n

func format_loss(n:float)->String:
	return "−<0,1" if n<0.05 else "−"+String.num(n,1).replace(".",",")

func caption(now:float,hp:float,cap:float)->String:
	var n:=total(now)
	return "%d/%d HP"%[maxi(0,ceili(hp)),ceili(cap)]+("  "+format_loss(n) if n>0 else "")
