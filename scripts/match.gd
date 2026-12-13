extends RefCounted

const TYPES = ["Стриж", "Шмель", "Монолит"]
const MODELS = ["swift","bumblebee","monolith"]
const HEALTH = [155,215,290]
const SPEED = [15.0,12.0,9.0]
const COOLDOWN = [1.05,1.52,2.1]
const POWER = [19,29,43]
const TURN = [2.4,1.95,1.55]
const LIMIT = 70.0
const ROUND = 240.0
const GOAL = 420
const RADIUS = 8.5
const SKILLS = ["Рывок","Темп","Щит"]
const DURATION = [4.5,5.,4.]
var points = [0,0]
var zones = []
var bonus = -1
var next_tick = 1
var captures = 0
var units = []
var props = []
var bolts = []
var events = []
var human = 0
var duel = false
var rival_stats = [0,0,0,0]

func player_stats(id) -> Array:
	if id==human: return stats
	if duel and id==5: return rival_stats
	return []
var clock = 0.0
var winner = -1
var score = [5,5]
var stats = [0,0,0,0]
var grid = AStarGrid2D.new()
var rng = RandomNumberGenerator.new()
var buckets = {}
var dirty = false
var target = -1

func v2(p): return Vector2(p[0],p[2])
func fwd(a): return Vector2(sin(a),cos(a))
func yaw(d): return atan2(d.x,d.y)
func cell(p): return Vector2i((p/2.0).round()).clamp(Vector2i(-35,-35),Vector2i(35,35))

func setup(layout, population, choice, seed_value, rival_kind=-1, guest=false):
	duel=rival_kind>=0
	human=5 if guest else 0
	rng.seed = seed_value
	for i in 3:
		zones.append({pos=Vector2((i-1)*48,0),owner=-1,value=0.,contested=false,label="ABC"[i]})
	grid.region = Rect2i(-35,-35,71,71)
	grid.cell_size = Vector2(2,2)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for it in layout.instances:
		var pos = v2(it.pos)
		var size = Vector2(it.size[0],it.size[1])
		var w = Vector2(abs(cos(it.yaw)),abs(sin(it.yaw)))
		var half_size = Vector2(size.dot(w),size.dot(Vector2(w.y,w.x)))*.5
		var p = {id=props.size(),key=it.asset,pos=pos,half_size=half_size,box=Rect2(pos-half_size,half_size*2),hp=int(it.hp),full=int(it.hp),heavy=it.hp>=40,house=it.hp>=80}
		props.append(p)
		if it.hp==0: continue
		var c = Vector2i((pos/12).floor())
		for x in range(c.x-1,c.x+2):
			for y in range(c.y-1,c.y+2):
				var k = Vector2i(x,y)
				if not buckets.has(k): buckets[k]=[]
				buckets[k].append(p)
	refresh_grid()
	for item in population.units:
		var m = layout.markers[int(item.marker)]
		var kind = choice if units.size()==human else int(item.kind)
		if duel and units.size()==5-human: kind=rival_kind
		units.append({id=units.size(),nick=item.name,team=(1-int(item.team) if guest else int(item.team)),variant=int(item.variant),kind=kind,			pos=v2(m.pos),angle=m.yaw,aim=m.yaw,speed=0.0,hp=HEALTH[kind],cool=0.0,flash=0.0,			think=0.0,enemy=-1,way=v2(m.pos),err=0.0,stuck=0.0,back=0.0,shots=0,dist=0.0,home=v2(m.pos),heading=m.yaw,respawn=0.,guard=0.,active=0.,charge=0.,lane=[1,0,2,0,2][int(item.marker)%5]})

func refresh_grid():
	grid.fill_solid_region(grid.region,false)
	for p in props:
		if p.hp<=0 or not p.heavy: continue
		var lo = Vector2i(((p.box.position-Vector2.ONE*2.35)/2).ceil())
		var hi = Vector2i(((p.box.end+Vector2.ONE*2.35)/2).floor())
		grid.fill_solid_region(Rect2i(lo,hi-lo+Vector2i.ONE))
	dirty=false

func near(p): return buckets.get(Vector2i((p/12).floor()),[])

func crosses(p,a,b):
	var m = (a+b)*.5-p.pos
	var d = (b-a)*.5
	var h = p.half_size
	if abs(m.x)>h.x+abs(d.x) or abs(m.y)>h.y+abs(d.y): return false
	return abs(m.cross(d))<=h.x*abs(d.y)+h.y*abs(d.x)

func barrier(a,b):
	var best = 1e9
	var result = -1
	for p in props:
		if p.hp<=0 or not p.heavy: continue
		if not crosses(p,a,b): continue
		var d = a.distance_squared_to(p.pos)
		if d<best:
			best=d
			result=p.id
	return result

func plan(u):
	var best = INF
	var old=u.enemy
	u.enemy=-1
	for e in units:
		if e.team==u.team or e.hp<=0: continue
		var d = e.pos.distance_to(u.pos)
		if d>=best+5: continue
		if barrier(u.pos,e.pos)!=-1: d+=23
		if e.id==old: d-=5
		if d<best:
			u.enemy=e.id
			best=d
	var lane=u.lane
	if u.id%5 in [1,2]:
		if bonus>=0 and u.id%5==1+int(clock/45)%2: lane=bonus
		elif zones[lane].owner==u.team and not zones[lane].contested:
			lane=1 if zones[1].owner!=u.team else 2-lane
	var end=zones[lane].pos+Vector2(0,2.7 if u.team==0 else -2.7)
	if zones[lane].owner==u.team and best<30 and best>14 and not zones[lane].contested:
		end=units[u.enemy].pos.lerp(end,.48)
	var path = grid.get_point_path(cell(u.pos),cell(end),true)
	u.way=path[mini(3,path.size()-1)] if path.size()>2 else end
	u.think=rng.randf_range(.35,.68)
	u.err=rng.randfn(0,.065+u.kind*.005)

func ai(u,dt):
	u.think-=dt
	if u.think<=0 or (u.enemy>=0 and units[u.enemy].hp<=0): plan(u)
	var move = yaw(u.way-u.pos)
	var aim=move
	var d=INF
	if u.enemy>=0:
		var e=units[u.enemy]
		d=e.pos.distance_to(u.pos)
		aim=yaw(e.pos+fwd(e.angle)*e.speed*d/100.-u.pos)+u.err
	u.aim=rotate_toward(u.aim,aim,dt*2.2)
	var gas = .87 if u.pos.distance_to(u.way)>2.1 else 0.
	if gas==0: move=u.angle
	if u.back>0:
		u.back-=dt
		gas=-.68
		move=u.angle+1
	else:
		if abs(angle_difference(u.angle,move))>1.0: gas=0
		if gas>0 and abs(u.speed)>2 and u.dist<dt*.6: u.stuck+=dt
		else: u.stuck=0
		if u.stuck>.6:
			u.back=.85
			u.stuck=0
	u.angle=rotate_toward(u.angle,move,dt*TURN[u.kind])
	drive(u,gas,dt)
	if d<59 and abs(angle_difference(u.aim,aim))<.09 and u.cool<=0:
		# Bots do not pour shells into solid walls; they only shoot through cover
		# that one or two more hits will bring down.
		var wall=barrier(u.pos,units[u.enemy].pos)
		if wall>=0 and props[wall].hp>70:
			u.cool=rng.randf_range(.2,.4)
			return
		shoot(u)
		u.cool+=rng.randf_range(.95,1.85)

func drive(u,gas,dt):
	u.speed=move_toward(u.speed,gas*SPEED[u.kind]*(1.75 if u.active>0 and u.kind==0 else 1.),dt*(28 if gas==0 or u.active>0 else 16))
	var prev = u.pos
	var p = u.pos+fwd(u.angle)*u.speed*dt
	for e in units:
		if e.id==u.id or e.hp<=0: continue
		var l = p.distance_to(e.pos)
		if l<4.2: p+=(p-e.pos).normalized()*(4.2-l)
	for obj in near(p):
		if obj.hp<=0: continue
		var off = p-p.clamp(obj.box.position,obj.box.end)
		var gap = off.length()
		if gap>=1.97: continue
		if not obj.heavy:
			damage_prop(obj,100,u.id,p)
		elif gap>.001: p+=off*(1.97-gap)/gap
	u.pos=p.clamp(-Vector2.ONE*LIMIT,Vector2.ONE*LIMIT)
	u.dist=prev.distance_to(u.pos)

func shoot(u):
	if u.cool>0: return
	u.cool=COOLDOWN[u.kind]*(.51 if u.kind==1 and u.active>0 else 1.)
	u.shots+=1
	var dir = fwd(u.aim)
	var pos = u.pos+dir*1.65
	var b = {pos=pos,dir=dir,src=u.id,life=1.85}
	bolts.append(b)
	events.append(["pulse",u.id,pos])
	var tally=player_stats(u.id)
	if not tally.is_empty(): tally[0]+=1

func damage_prop(p,damage,src,pos):
	p.hp-=damage
	if p.hp<=0:
		if p.heavy: dirty=true
		events.append(["break",p.id,p.pos])
		var tally=player_stats(src)
		if not tally.is_empty(): tally[3]+=1
	else:
		events.append(["chip",p.id,pos])

func fly(b,dt):
	var owner = units[b.src]
	b.life-=dt
	var dest = b.pos+b.dir*dt*75
	var hit = null
	var type = ""
	var dist = INF
	for p in near(dest):
		if p.hp<=0 or not crosses(p,b.pos,dest): continue
		var d = b.pos.distance_squared_to(b.pos.clamp(p.box.position,p.box.end))
		if d<dist:
			dist=d
			type="prop"
			hit=p
	for u in units:
		if u.hp<=0 or u.team==owner.team: continue
		var near_pt = Geometry2D.get_closest_point_to_segment(u.pos,b.pos,dest)
		if u.pos.distance_squared_to(near_pt)>4.4: continue
		var d = pow(maxf(0,b.pos.distance_to(u.pos)-2.1),2)
		if d<dist:
			dist=d
			type="tank"
			hit=u
	b.pos=dest
	if hit==null: return
	b.life=0
	var dmg = POWER[owner.kind]
	if type=="prop":
		damage_prop(hit,dmg*1.6,b.src,dest)
		return
	if hit.guard>0: return
	if hit.active>0 and hit.kind==2: dmg=roundi(dmg*.32)
	hit.hp=maxi(hit.hp-dmg,0)
	hit.flash=.22
	var tally=player_stats(owner.id)
	if not tally.is_empty():
		tally[1]+=1
		if hit.hp==0: tally[2]+=1
	events.append(["hit",hit.id,dest,b.src,dmg])
	if hit.hp==0:
		points[owner.team]+=7
		hit.respawn=5.0 if not player_stats(hit.id).is_empty() else rng.randf_range(6.,8.)
		hit.speed=0.
		hit.active=0.
		if hit.id==human: target=-1
		score[hit.team]-=1
		events.append(["burst",hit.id,hit.pos,b.src])

func lock_on(u,look):
	var best=.055
	var idx=-1
	for e in units:
		if e.team==u.team or e.hp<=0: continue
		var dir = e.pos-u.pos
		var diff = abs(angle_difference(look,yaw(dir)))
		if diff<best and barrier(u.pos,e.pos)<0:
			idx=e.id
			best=diff
	return idx

func reinforce(u):
	u.pos=u.home
	u.angle=u.heading
	u.aim=u.heading
	u.cool=0.
	u.hp=HEALTH[u.kind]
	u.think=0.
	u.back=0.
	u.enemy=-1
	u.guard=2.5
	score[u.team]+=1
	if not player_stats(u.id).is_empty(): events.append(["return",u.id,u.pos])

func territory(dt):
	var boosted = (int(clock/45.)-1)%3 if clock>=45 else -1
	if boosted!=bonus:
		bonus=boosted
		events.append(["bonus",bonus,zones[bonus].pos])
	for i in 3:
		var z=zones[i]
		var count=[0,0]
		for u in units:
			if u.hp>0 and u.pos.distance_squared_to(z.pos)<RADIUS*RADIUS:
				count[u.team]+=1
		z.contested=count.min()>0
		if not z.contested and count.max()>0:
			var team=0 if count[0]>0 else 1
			var goal=1. if team==0 else -1.
			z.value=move_toward(z.value,goal,dt*(.34 if count.max()==1 else .5))
			if z.owner==1-team and z.value*goal>=0: z.owner=-1
			if z.owner!=team and z.value==goal:
				z.owner=team
				captures+=1
				events.append(["capture",i,z.pos,team])
		if clock>=next_tick and z.owner>=0:
			points[z.owner]+=2 if i==bonus else 1
	if clock>=next_tick: next_tick+=1

func step(dt,input,auto=false,remote=null):
	if winner!=-1: return
	clock+=dt
	if dirty: refresh_grid()
	for u in units:
		u.charge=maxf(0,u.charge-dt)
		u.active=maxf(0,u.active-dt)
		u.guard=maxf(0,u.guard-dt)
		if u.hp<=0:
			u.respawn-=dt
			if u.respawn<=0: reinforce(u)
			continue
		u.cool=maxf(0,u.cool-dt)
		u.flash=maxf(0,u.flash-dt)
		var cmd=input if u.id==human else (remote if duel and u.id==5 else null)
		if cmd==null or auto: ai(u,dt)
		else:
			if cmd.get("skill",false) and u.charge<=0:
				u.charge=19.
				u.active=DURATION[u.kind]
				if u.kind==1: u.cool=0.
				events.append(["skill",u.id,u.pos])
			u.angle+=cmd.turn*dt*TURN[u.kind]
			drive(u,cmd.gas,dt)
			var idx=lock_on(u,cmd.look)
			if u.id==human: target=idx
			var wanted = yaw(units[idx].pos-u.pos) if idx>=0 else cmd.look
			u.aim=rotate_toward(u.aim,wanted,dt*5.1)
			if cmd.fire: shoot(u)
	for i in range(bolts.size()-1,-1,-1):
		var b = bolts[i]
		fly(b,dt)
		if b.life<=0: bolts.remove_at(i)
	territory(dt)
	if points.max()>=GOAL or clock>=ROUND:
		winner=2 if points[0]==points[1] else (0 if points[0]>points[1] else 1)

