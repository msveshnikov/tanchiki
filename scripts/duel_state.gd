extends RefCounted

# Ordered WebSocket frames carry full poses and scores plus all events since
# the preceding frame. Keep IDs in map order, but show allies in teal on both PCs.
const EVENTS = ["pulse","hit","burst","chip","break","return","capture","bonus","skill"]
var pending=[]
var destinations=[]

static func integer(n,lo,hi):
	return (n is float or n is int) and is_finite(n) and n>=lo and n<=hi and n==floor(n)

static func row(a,count):
	if not a is Array or a.size()!=count: return false
	for n in a:
		if not integer(n,-1000000,1000000): return false
	return true

func collect(s):
	for e in s.events:
		var tag=EVENTS.find(e[0])
		if tag<0: continue
		var extra=0
		if e[0] in ["chip","break"]: extra=maxi(0,roundi(s.props[e[1]].hp))
		elif e.size()>3: extra=e[3]
		pending.append([tag,e[1],roundi(e[2].x*100),roundi(e[2].y*100),extra,e[4] if e.size()>4 else 0])

func snapshot(s,delay):
	var units=[]
	for u in s.units:
		units.append([roundi(u.pos.x*100),roundi(u.pos.y*100),roundi(wrapf(u.angle,-PI,PI)*1000),
			roundi(wrapf(u.aim,-PI,PI)*1000),roundi(u.speed*100),u.hp,roundi(u.cool*100),roundi(u.respawn*100),
			roundi(u.active*100),roundi(u.charge*100),roundi(u.guard*100),u.shots])
	var zones=[]
	for z in s.zones: zones.append([z.owner,roundi(z.value*1000),int(z.contested)])
	var bolts=[]
	for b in s.bolts:
		bolts.append([b.src,roundi(b.pos.x*100),roundi(b.pos.y*100),roundi(s.yaw(b.dir)*1000)])
	var data={t="t_state",delay=roundi(delay*1000),ms=roundi(s.clock*1000),end=s.winner,bonus=s.bonus,
		points=s.points.duplicate(),score=s.score.duplicate(),stats=s.rival_stats.duplicate(),u=units,z=zones,b=bolts,e=pending}
	pending=[]
	return data

func valid(s,d):
	if not integer(d.get("ms"),0,241000) or not integer(d.get("delay"),0,3000): return false
	if not integer(d.get("bonus"),-1,2) or not integer(d.get("end"),-1,2): return false
	if not row(d.get("points"),2) or not row(d.get("score"),2) or not row(d.get("stats"),4): return false
	for key in ["u","z","b","e"]:
		if not d.get(key) is Array: return false
	if d.u.size()!=10 or d.z.size()!=3 or d.b.size()>64 or d.e.size()>512: return false
	for i in 10:
		var a=d.u[i]
		if not row(a,12) or abs(a[0])>7000 or abs(a[1])>7000 or abs(a[4])>3000: return false
		if not integer(a[5],0,s.HEALTH[s.units[i].kind]) or not integer(a[6],0,500): return false
	for a in d.z:
		if not row(a,3) or not integer(a[0],-1,1) or abs(a[1])>1000: return false
	for a in d.b:
		if not row(a,4) or not integer(a[0],0,9): return false
	for a in d.e:
		if not row(a,6) or not integer(a[0],0,EVENTS.size()-1): return false
		var tag=EVENTS[int(a[0])]
		var limit=s.props.size() if tag in ["chip","break"] else (3 if tag in ["capture","bonus"] else 10)
		if not integer(a[1],0,limit-1): return false
		if tag in ["hit","burst"] and not integer(a[4],0,9): return false
		if tag=="capture" and not integer(a[4],0,1): return false
	return true

func apply(s,d):
	if not valid(s,d): return false
	s.clock=d.ms*.001
	s.bonus=int(d.bonus)
	s.winner=1-int(d.end) if int(d.end) in [0,1] else int(d.end)
	for i in 2:
		s.points[i]=int(d.points[1-i])
		s.score[i]=int(d.score[1-i])
	for i in 4: s.stats[i]=int(d.stats[i])
	for i in 3:
		var z=s.zones[i]
		var a=d.z[i]
		z.owner=-1 if a[0]<0 else 1-int(a[0])
		z.value=-a[1]*.001
		z.contested=a[2]==1
	destinations.clear()
	for i in 10:
		var u=s.units[i]
		var a=d.u[i]
		var p=Vector2(a[0],a[1])*.01
		destinations.append([p,a[2]*.001,a[3]*.001])
		if u.hp<=0 or u.pos.distance_to(p)>5:
			u.pos=p
			u.angle=a[2]*.001
			u.aim=a[3]*.001
		u.speed=a[4]*.01
		u.hp=int(a[5])
		u.cool=a[6]*.01
		u.respawn=a[7]*.01
		u.active=a[8]*.01
		u.charge=a[9]*.01
		u.guard=a[10]*.01
		u.shots=int(a[11])
	s.bolts.clear()
	for a in d.b:
		s.bolts.append({src=int(a[0]),pos=Vector2(a[1],a[2])*.01,dir=s.fwd(a[3]*.001)})
	for a in d.e:
		var tag=EVENTS[int(a[0])]
		var id=int(a[1])
		var arg=int(a[4])
		if tag=="capture": arg=1-arg
		if tag in ["chip","break"]: s.props[id].hp=arg
		s.events.append([tag,id,Vector2(a[2],a[3])*.01,arg,int(a[5])])
	return true

func smooth(s,dt,interval):
	for i in destinations.size():
		var u=s.units[i]
		var goal=destinations[i]
		var factor=1. if s.winner!=-1 else minf(1.,dt/interval*(1.9 if i==s.human else 1.))
		u.pos=u.pos.lerp(goal[0],factor)
		u.angle=lerp_angle(u.angle,goal[1],factor)
		u.aim=lerp_angle(u.aim,goal[2],factor)
