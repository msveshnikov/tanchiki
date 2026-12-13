extends RefCounted

# Run two copies in an isolated test queue. No gameplay or preference changes
# during normal launches.
var selected=0
var speed=10.
var phase=0
var since=0
var disconnect=false
var pause_at=0
var resumed=false

func configure(args):
	for arg in args:
		if arg.begins_with("--tank="): selected=clampi(int(arg.trim_prefix("--tank=")),0,2)
		if arg=="--disconnect": disconnect=true
		if arg=="--realtime": speed=1.
	since=Time.get_ticks_msec()

func tick(w):
	if phase==6: return
	var now=Time.get_ticks_msec()
	if now-since>int(260000./speed)+60000:
		w.record("TIMEOUT "+w.state+" "+str(w.net.phase if w.net else ""))
		w.get_tree().quit(4)
		return
	if phase==0 and w.state=="menu":
		w.choose(selected)
		w.action("quick")
		w.action("menu")
		w.action("quick")
		phase=1
		w.record("Searching "+w.queue_name)
		return
	if phase==1 and w.state=="queue" and now-since>200:
		w.shot("queue")
		phase=2
	if w.state=="disconnected" and phase<5:
		w.record("DISCONNECTED "+w.net_error)
		if disconnect and w.net_error=="left":
			w.action("menu")
			w.start()
			w.record("OFFLINE "+str(w.sim.duel)+" "+str(w.sim.human))
			w.get_tree().quit(0 if not w.sim.duel and w.sim.human==0 else 8)
		else: w.get_tree().quit(3)
		phase=5
		return
	if phase<=2 and w.state=="play":
		w.record("START host=%s human=%s local=%s rival=%s"%[w.net.host,w.sim.human,w.choice,w.net.opponent])
		if w.choice!=w.sim.units[w.sim.human].kind or w.sim.units[w.sim.human].team!=0 or w.net.opponent!=w.sim.units[5-w.sim.human].kind:
			w.get_tree().quit(7)
			return
		phase=3
	if phase==3 and w.sim.clock>=4 and w.state=="play":
		phase=4
		w.shot("battle")
		if disconnect and selected==0:
			w.menu()
			w.record("EXIT")
			w.get_tree().quit()
			return
	if phase==4 and w.sim.clock>=8 and not resumed and not disconnect:
		if not pause_at:
			w.pause_game()
			pause_at=now
			w.record("PAUSE "+str(w.sim.clock))
		elif now-pause_at>=270:
			w.record("RESUME "+str(w.sim.clock))
			w.pause_game()
			resumed=true
	if w.state=="end" and phase<5:
		var s=w.sim
		var flags=[]
		for p in s.props:
			if p.full>0 and p.hp<=0: flags.append(p.id)
		w.record("END host=%s score=%s winner=%s ms=%d stats=%s destroyed=%d hash=%d shots=%d/%d packets=%d"%[w.net.host,s.points,s.winner,roundi(s.clock*1000),s.stats,flags.size(),hash(flags),s.units[0].shots,s.units[5].shots,w.net.received])
		w.shot("result")
		phase=5
		pause_at=now
		var expected=2 if s.points[0]==s.points[1] else (0 if s.points[0]>s.points[1] else 1)
		if expected!=s.winner: w.get_tree().quit(9); return
		if s.stats[0]<1 or w.net.received<5 or s.units[0].shots<1 or s.units[5].shots<1:
			w.get_tree().quit(6)
	if phase==5 and now-pause_at>1500:
		w.menu()
		w.start()
		w.record("OFFLINE "+str(w.sim.duel)+" "+str(w.sim.human))
		if OS.has_feature("web"):
			phase=6
			return
		w.get_tree().quit(0 if not w.sim.duel and w.sim.human==0 else 8)
