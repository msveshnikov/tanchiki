extends SceneTree
var world
func _initialize():
	world=load("res://main.tscn").instantiate()
	root.add_child(world)
	call_deferred("exercise")

func finger(i,p,pressed):
	var e=InputEventScreenTouch.new()
	e.index=i
	e.position=p
	e.pressed=pressed
	world.mobile_input(e)

func exercise():
	for j in 400:
		await process_frame
		if world.state=="menu" and world.ui.buttons.has("play"): break
	if world.state!="menu":
		quit(1)
		return
	var title_track=world.sound.music.stream
	if not world.sound.music.playing or title_track!=world.sound.playlist.back(): quit(11); return
	print("SUNO TITLE ",title_track.get_length())
	world.tour=true
	world.set_process(false)
	world.russian=false
	world.sound.index=-1
	world.launched=0
	if world.loc("Шмель")!="Hornet": quit(6); return
	finger(0,Vector2(1280,60),true)
	if world.loc("Шмель")!="Шмель": quit(7); return
	finger(0,Vector2(1280,60),false)
	finger(0,Vector2(1280,60),true)
	finger(0,Vector2(1280,60),false)
	if world.russian: quit(8); return
	finger(0,Vector2(120,355),true)
	finger(0,Vector2(120,355),false)
	finger(0,Vector2(200,635),true)
	finger(0,Vector2(200,635),false)
	if world.state!="play" or world.choice!=0: quit(2); return
	finger(1,world.STICK-Vector2(0,95),true)
	finger(2,world.FIRE,true)
	finger(3,world.SCOPE,true)
	finger(5,world.SKILL,true)
	var before=world.look
	var e=InputEventScreenDrag.new()
	e.index=2
	e.relative=Vector2(35,0)
	world.mobile_input(e)
	var result=world.controls()
	print("MULTITOUCH ",result," zoom=",world.zoom)
	if not result.skill or result.gas<.9 or not result.fire or not world.zoom or world.look==before: quit(3); return
	finger(4,world.PAUSE,true)
	if world.state!="pause" or not world.fingers.is_empty() or world.stick!=Vector2.ZERO: quit(4); return
	world.ui.queue_redraw()
	for j in 3: await process_frame
	finger(1,Vector2(585,646),true)
	if world.state!="play": quit(5); return
	world.sim.step(1./60.,result)
	if world.sim.units[0].active<=0: quit(9); return
	var first=world.sound.music.stream
	world.start()
	var second=world.sound.music.stream
	print("MUSIC ",first.get_length()," / ",second.get_length())
	if first==second or first.get_length()<208 or second.get_length()<192: quit(10); return
	world.menu()
	if world.sound.music.stream!=title_track or not world.sound.music.playing: quit(12); return
	print("TOUCH, LANGUAGE, ABILITY AND MUSIC PASS")
	quit()
