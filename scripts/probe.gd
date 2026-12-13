extends SceneTree
func _initialize():
	var l=JSON.parse_string(FileAccess.get_file_as_string("res://assets/levels/valley_layout.json"))
	var p=JSON.parse_string(FileAccess.get_file_as_string("res://assets/levels/valley_population.json"))
	for i in 6:
		var s=preload("res://scripts/match.gd").new()
		s.setup(l,p,i%3,124+i)
		for j in 7350:
			s.events.clear()
			s.step(1./30.,{},true)
			if s.winner!=-1: break
		print("TEST ",i," ",s.clock," ",s.winner," ",s.points," flips ",s.captures," ",s.stats," ",s.units.map(func(u):return u.shots))
		assert(s.winner!=-1)
	quit()

