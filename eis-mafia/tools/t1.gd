extends SceneTree
func _init():
	var t:=Time.get_ticks_msec(); var c=load("res://scripts/city.gd").new(); print("ms ",Time.get_ticks_msec()-t," boxes ",c.b0.size()," props ",c.props.size()," loot ",c.loot.size()," shops ",c.shops.size())
	print(c.road_path(Vector3(-150,0,-100),Vector3(130,0,140)).size()," ",c.walk_path(c.lager[0].door,c.lager[3].door).size())
	t=Time.get_ticks_usec(); for i in 1000: c.ray(Vector3(3,1,3),Vector3(cos(i),0.0,sin(i)),100); 
	print("ray us ",(Time.get_ticks_usec()-t)/1000.0); t=Time.get_ticks_usec(); for i in 1000: c.push(Vector3(-20+i*.04,0,-12),.4,0,1.8)
	print("push us ",(Time.get_ticks_usec()-t)/1000.0)
	for s in c.shops: if c.walk_path(s.pos,Vector3.ZERO).size()<2 or c.walk_path(s.pos,Vector3(0,0,0))[-1].length()>4: print("unerreichbar ",s)
	var bad:=0
	for l in c.loot: 
		var w=c.walk_path(l.pos,Vector3.ZERO); if w.is_empty() or w[-1].length()>4 or w[0].distance_to(l.pos)>2.5: bad+=1
	print("loot unerreichbar ",bad)
	quit()
