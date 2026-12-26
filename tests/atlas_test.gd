extends Node
func _ready():
 var w=World.new()
 add_child(w)
 w.new_world(4242,false)
 var count=0
 for tier in G.ART_LEVELS:
  G.choose_profile(tier)
  for season in 4:
   w.time_s=G.DAY_LEN*season*3
   w._grove()
   var image=w.grove_atlas.get_image()
   for k in 6:
    var info=w._tree_tex(k)
    for tex in [info[0],w._tree_snow(k)]:
     var source=tex.get_image()
     if source.is_compressed(): source.decompress()
     source.convert(Image.FORMAT_RGBA8)
     var rect=Rect2i(w.grove_sources[tex][info[3]])
     var ref=source.get_region(Rect2i(info[3]*info[1],0,info[1],info[2]))
     assert(ref.get_data()==image.get_region(rect).get_data())
     count+=1
 print("Exact atlas regions ",count)
 w.free()
 get_tree().quit()
