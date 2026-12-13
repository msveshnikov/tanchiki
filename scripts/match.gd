extends RefCounted

const TYPES = ["Стриж", "Шмель", "Монолит"]
const MODELS = ["swift","bumblebee","monolith"]
const HEALTH = [155,215,290]
const SPEED = [15.0,12.0,9.0]
const COOLDOWN = [1.05,1.52,2.1]
const POWER = [19,29,43]
const TURN = [2.4,1.95,1.55]
const LIMIT = 70.0
const ROUND = 180.0
var units = []
var props = []
var bolts = []
var events = []
var human = 0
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

func setup(layout, population, choice, seed_value):
	rng.seed = seed_value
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
		var kind = choice if units.is_empty() else int(item.kind)
		units.append({id=units.size(),nick=item.name,team=int(item.team),variant=int(item.variant),kind=kind,			pos=v2(m.pos),angle=m.yaw,aim=m.yaw,speed=0.0,hp=HEALTH[kind],cool=0.0,flash=0.0,			think=0.0,enemy=-1,way=v2(m.pos),err=0.0,stuck=0.0,back=0.0,shots=0,dist=0.0})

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
	for e in units:
		if e.team==u.team or e.hp<=0: continue
		var d = e.pos.distance_to(u.pos)
		if d>=best+5: continue
		if barrier(u.pos,e.pos)!=-1: d+=23
		if e.id==u.enemy: d-=5
		if d<best:
			u.enemy=e.id
			best=d
	if u.enemy<0: return
	var end = units[u.enemy].pos
	var path = grid.get_point_path(cell(u.pos),cell(end),true)
	u.way=path[mini(3,path.size()-1)] if path.size()>2 else end
	u.think=rng.randf_range(.35,.68)
	u.err=rng.randfn(0,.065+u.kind*.005)

func ai(u,dt):
	u.think-=dt
	if u.think<=0 or u.enemy<0 or units[u.enemy].hp<=0: plan(u)
	if u.enemy<0: return
	var e = units[u.enemy]
	var d = e.pos.distance_to(u.pos)
	var aim = yaw(e.pos+fwd(e.angle)*e.speed*d/105.0-u.pos)+u.err
	u.aim=rotate_toward(u.aim,aim,dt*2.2)
	var move = yaw(u.way-u.pos)
	var blocked = u.pos.distance_to(u.way)>1 and abs(angle_difference(move,aim))>.26
	var ideal = [13,21,28][u.kind]
	var gas = .84 if d>ideal or blocked else 0.0
	if not blocked and d<8: gas=-.42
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
		shoot(u)
		u.cool+=rng.randf_range(.95,1.85)

func drive(u,gas,dt):
	u.speed=move_toward(u.speed,gas*SPEED[u.kind],dt*(20 if gas==0 else 13))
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
	u.cool=COOLDOWN[u.kind]
	u.shots+=1
	var dir = fwd(u.aim)
	var pos = u.pos+dir*1.65
	var b = {pos=pos,dir=dir,src=u.id,life=1.85}
	bolts.append(b)
	events.append(["pulse",u.id,pos])
	if u.id==human: stats[0]+=1

func damage_prop(p,damage,src,pos):
	p.hp-=damage
	if p.hp<=0:
		if p.heavy: dirty=true
		events.append(["break",p.id,p.pos])
		if src==human: stats[3]+=1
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
	hit.hp=maxi(hit.hp-dmg,0)
	hit.flash=.22
	if owner.id==human:
		stats[1]+=1
		if hit.hp==0: stats[2]+=1
	events.append(["hit",hit.id,dest,b.src,dmg])
	if hit.hp==0:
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

func step(dt,input,auto=false):
	if winner!=-1: return
	clock+=dt
	if dirty: refresh_grid()
	for u in units:
		if u.hp<=0: continue
		u.cool=maxf(0,u.cool-dt)
		u.flash=maxf(0,u.flash-dt)
		if u.id!=human or auto: ai(u,dt)
		else:
			u.angle+=input.turn*dt*TURN[u.kind]
			drive(u,input.gas,dt)
			target=lock_on(u,input.look)
			var wanted = yaw(units[target].pos-u.pos) if target>=0 else input.look
			u.aim=rotate_toward(u.aim,wanted,dt*5.1)
			if input.fire: shoot(u)
	for i in range(bolts.size()-1,-1,-1):
		var b = bolts[i]
		fly(b,dt)
		if b.life<=0: bolts.remove_at(i)
	if score.min()==0 or clock>=ROUND:
		var points = [score[0]*1000,score[1]*1000]
		for u in units: points[u.team]+=u.hp
		winner=2 if points[0]==points[1] else (0 if points[0]>points[1] else 1)
	elif units[human].hp<=0:
		for u in units:
			if u.team==0 and u.hp>0:
				human=u.id
				target=-1
				events.append(["swap",human,u.pos])
				break

