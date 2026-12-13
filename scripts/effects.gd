extends Node3D
var pieces = []
var mats = {}
var ball = SphereMesh.new()
var cloud = QuadMesh.new()
var chunk = BoxMesh.new()
var beams = []
# Burning spots: houses after a collapse and tank wrecks.
var fires = []
# Large loose parts that fall, bounce and settle: turrets, wheels, wreck hulls.
var parts = []
var char_mat: StandardMaterial3D
var rubble_mat: StandardMaterial3D
var rng = RandomNumberGenerator.new()
const COLORS = ["ffdb89","ffad63"]
const FLAME = preload("res://scripts/flame.gdshader")
const MAX_PIECES = 520

func _ready():
	ball.radial_segments=10
	ball.rings=5
	rng.randomize()

func make(mesh,c,glow=false,fade=false):
	var m = MeshInstance3D.new()
	m.mesh=mesh
	var key = c+str(glow)+str(fade)
	if fade:
		var mat = ShaderMaterial.new()
		mat.shader=preload("res://scripts/smoke.gdshader")
		mat.set_shader_parameter("tint",Color(c))
		m.material_override=mat
	elif not mats.has(key):
		var mat = StandardMaterial3D.new()
		mat.albedo_color=Color(c)
		mat.roughness=.92
		if glow:
			mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.emission_enabled=true
			mat.emission=Color(c)
			mat.emission_energy_multiplier=4
		mats[key]=mat
	if not fade: m.material_override=mats[key]
	if glow or fade: m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

func piece(p,v,s,t,c,mode):
	if pieces.size()>MAX_PIECES: return
	var m = make([chunk,ball,cloud][mode],c,mode==1,mode==2)
	m.position=p
	m.scale=s
	m.rotation=Vector3(randf(),randf(),randf())*6
	pieces.append({node=m,vel=v,life=t,total=t,size=s,mode=mode})

func smoke(p,scale_factor=1.0,dark=false):
	piece(p,Vector3(.65,1.25,0)*scale_factor,Vector3.ONE*scale_factor,1.7,"48413d" if dark else "ceb796",2)

# A light plume of dust that rises slowly and spreads wide.
func dust(p,s):
	if pieces.size()>MAX_PIECES: return
	var m = make(cloud,["cdb999","bfa98a","d8c8ab"].pick_random(),false,true)
	m.position=p
	pieces.append({node=m,vel=Vector3(randf_range(-1,1)*s*.5,randf_range(.4,1.1)*s,randf_range(-1,1)*s*.5),life=randf_range(2.2,3.4),total=3.4,size=Vector3.ONE*s,mode=2})

func flame(p,s,rise=2.6):
	if pieces.size()>MAX_PIECES: return
	var m = MeshInstance3D.new()
	m.mesh=cloud
	var mat = ShaderMaterial.new()
	mat.shader=FLAME
	m.material_override=mat
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position=p
	add_child(m)
	var t=randf_range(.45,.8)
	pieces.append({node=m,vel=Vector3(randf_range(-.35,.35),rise*randf_range(.8,1.25),randf_range(-.35,.35)),life=t,total=t,size=Vector3(s,s*1.6,s),mode=3})

func flash(p,c,s):
	var l = OmniLight3D.new()
	l.position=p
	l.light_color=Color(c)
	l.light_energy=6
	l.omni_range=s*5
	add_child(l)
	var t = create_tween()
	t.tween_property(l,"light_energy",0.,.19)
	t.tween_callback(l.queue_free)
	piece(p,Vector3.ZERO,Vector3.ONE*s,.17,c,1)

func explode(p,amount,wood=false):
	flash(p,"ff9b3d",amount*1.6)
	for i in int(11*amount):
		var v = Vector3(randf_range(-6,6),randf_range(2,10),randf_range(-6,6))
		if i%2==0:
			piece(p,v*1.55,Vector3(.06,.22,.06),randf_range(.2,.8),"ffab45",1)
		else:
			var size = Vector3(randf_range(.12,.5),.17,randf_range(.2,.7))*amount*.64
			piece(p,v,size,randf_range(2,6),["744527","ac8051","533321"].pick_random() if wood else ["645547","998775","42362c"].pick_random(),0)
	for i in int(4*amount):
		smoke(p+Vector3(randf_range(-1,1),randf(),randf_range(-1,1))*amount,amount*.8,i%2==0)

# Bricks and boards thrown out of a box (local AABB of a mesh): a wall hitting the ground, a roof caving in.
func crumble(xf,box,colors,count,force=1.0):
	for i in count:
		var p=xf*(box.position+box.size*Vector3(randf(),randf(),randf()))
		p.y=maxf(p.y,.25)
		var v=Vector3(randf_range(-3,3),randf_range(1.5,6.5),randf_range(-3,3))*force
		var s=randf_range(.22,.62)
		piece(p,v,Vector3(s,s*randf_range(.45,.8),s*randf_range(.8,1.6)),randf_range(2.5,5.),colors.pick_random(),0)
	for i in maxi(2,count/5):
		var p=xf*(box.position+box.size*Vector3(randf(),.2,randf()))
		dust(Vector3(p.x,randf()*.6,p.z),randf_range(1.6,2.6)*force)

# Broken stones and planks under a box, left on the ground until the next match. One heap is one draw call.
func rubble(xf,box,colors,count,ground=0.):
	if not rubble_mat:
		rubble_mat=StandardMaterial3D.new()
		rubble_mat.vertex_color_use_as_albedo=true
		rubble_mat.vertex_color_is_srgb=true
		rubble_mat.roughness=.95
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=chunk
	mm.instance_count=count
	for i in count:
		var p=xf*(box.position+box.size*Vector3(randf(),randf(),randf()))
		var s=randf_range(.4,1.2)
		var size=Vector3(s,s*randf_range(.25,.5),s*randf_range(.7,1.6))
		var b=Basis.from_euler(Vector3(randf_range(-.5,.5),randf()*TAU,randf_range(-.5,.5)))*Basis.from_scale(size)
		mm.set_instance_transform(i,Transform3D(b,Vector3(p.x,ground+size.y*randf_range(.05,.35),p.z)))
		mm.set_instance_color(i,Color(colors.pick_random()))
	var heap=MultiMeshInstance3D.new()
	heap.multimesh=mm
	heap.material_override=rubble_mat
	heap.visibility_range_end=95
	add_child(heap)

# A dark burnt patch on the ground under a ruin or a wreck.
func scorch(p,size,time=0.):
	var m=MeshInstance3D.new()
	var plane=PlaneMesh.new()
	plane.size=Vector2(size,size)
	m.mesh=plane
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://scripts/shadow.gdshader")
	m.material_override=mat
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position=Vector3(p.x,.1,p.z)
	m.rotation.y=randf()*TAU
	add_child(m)
	if time>0: create_tween().tween_callback(m.queue_free).set_delay(time)

func fire(p,spread,time):
	# Only a few fires light their surroundings: lights are expensive on phones.
	var l=null
	if fires.filter(func(f): return f.light!=null).size()<4:
		l = OmniLight3D.new()
		l.light_color=Color("ff8a3a")
		l.omni_range=spread*4.+3.
		l.position=p+Vector3.UP*(spread*.8+.6)
		l.shadow_enabled=false
		add_child(l)
	fires.append({pos=p,spread=spread,life=time,total=time,tick=0.,puff=0.,light=l})

func update_fires(dt):
	var eye=get_viewport().get_camera_3d()
	for i in range(fires.size()-1,-1,-1):
		var f=fires[i]
		f.life-=dt
		if f.life<=0:
			if f.light: f.light.queue_free()
			fires.remove_at(i)
			continue
		# Flares up at first, then dies down over the last third.
		var k=clampf(f.life/(f.total*.35),0.,1.)*minf(1.,(f.total-f.life)*2.5+.35)
		if f.light: f.light.light_energy=(1.5+.7*sin(f.life*23.)+randf()*.5)*k
		var near=eye==null or eye.global_position.distance_to(f.pos)<85
		f.tick-=dt
		while f.tick<=0:
			f.tick+=.075/maxf(.4,f.spread*.6)
			if not near or randf()>k+.15: continue
			var o=Vector3(randf_range(-1,1),0,randf_range(-1,1))*f.spread
			flame(f.pos+o*(1.-.4*randf())+Vector3.UP*randf()*.5,randf_range(.8,1.3)*(.55+.45*k)*(.9+f.spread*.45))
			if randf()<.12: piece(f.pos+o,Vector3(randf_range(-1,1),randf_range(4,7),randf_range(-1,1)),Vector3(.05,.05,.05),randf_range(.6,1.2),"ffb35a",1)
		f.puff-=dt
		if f.puff<=0:
			f.puff=.24
			if near: smoke(f.pos+Vector3(randf_range(-.5,.5)*f.spread,1.4+f.spread*.6,randf_range(-.5,.5)*f.spread),(.8+.38*f.spread)*(.45+.55*k),true)

# Hands a node over to simple rigid-body motion. floor is the height of its origin when it lies on the ground.
func fling(node,vel,spin,life,floor_y,upright=false):
	if node.get_parent()!=self: node.reparent(self)
	parts.append({node=node,vel=vel,spin=spin,life=life,floor=floor_y,rest=false,upright=upright,sink=0.})

func update_parts(dt):
	for i in range(parts.size()-1,-1,-1):
		var p=parts[i]
		var n=p.node
		p.life-=dt
		if p.life<=0 or not is_instance_valid(n):
			if is_instance_valid(n): n.queue_free()
			parts.remove_at(i)
			continue
		if p.life<1.3:
			# Wrecks sink into the ground before they vanish.
			n.position.y-=dt*1.6
			continue
		if not p.rest:
			p.vel.y-=18.*dt
			n.position+=p.vel*dt
			if p.spin.length_squared()>.0001:
				n.basis=Basis(p.spin.normalized(),p.spin.length()*dt)*n.basis
			if n.position.y<p.floor:
				n.position.y=p.floor
				if absf(p.vel.y)<2.2:
					p.rest=true
				else:
					p.vel=Vector3(p.vel.x*.45,-p.vel.y*.32,p.vel.z*.45)
					p.spin*=.5
					smoke(n.position,.6)
		else:
			# Lies down flat: up stays up, or the part ends upside down.
			var b=n.basis
			var s=b.get_scale()
			var o=b.orthonormalized()
			var target=Vector3.UP if p.upright or o.y.dot(Vector3.UP)>=0 else Vector3.DOWN
			if o.y.cross(target).length()>.001 or o.y.dot(target)<0:
				var fix=Quaternion(o.y,target)
				o=Basis(Quaternion.IDENTITY.slerp(fix,minf(1.,dt*7.)))*o
				n.basis=o.scaled_local(s) if s!=Vector3.ONE else o

# Burnt-out tank: the turret is blown off, some road wheels fly away, the hull jumps and burns.
func wreck(body,turret_name):
	var w=body.duplicate(0)
	add_child(w)
	w.global_transform=body.global_transform
	w.visible=true
	if not char_mat:
		char_mat=StandardMaterial3D.new()
		char_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		char_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		char_mat.albedo_color=Color(.045,.035,.03,.74)
	for m in w.find_children("*","MeshInstance3D",true,false):
		if m.material_override:
			m.queue_free()
			continue
		m.material_overlay=char_mat
		m.visible=true
	var side=w.global_transform.basis.x
	var ahead=-w.global_transform.basis.z
	var turret=w.find_child(turret_name,true,false)
	if turret:
		var dir=Vector3(randf_range(-1,1),0,randf_range(-1,1)).normalized()
		fling(turret,dir*randf_range(4.6,7.)+Vector3.UP*randf_range(10.5,13.5),Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1)).normalized()*randf_range(6,10),8.6,.42)
	var wheels=w.find_children("Wheel*","MeshInstance3D",true,false)
	wheels.shuffle()
	for i in mini(4,wheels.size()):
		var wh=wheels[i]
		var out=side*signf(wh.position.x if wh.position.x!=0 else 1.)
		fling(wh,out*randf_range(3.,6.)+ahead*randf_range(-2.,2.)+Vector3.UP*randf_range(5.,8.),Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1)).normalized()*randf_range(8,14),8.6,.35)
	fling(w,Vector3.UP*3.4+ahead*randf_range(-.6,.6),side*randf_range(-1.2,1.2)+ahead*randf_range(-.6,.6),9.2,0.,true)
	fire(w.global_position+Vector3.UP*.9,1.15,8.4)
	scorch(w.global_position,7.,9.2)
	crumble(w.global_transform,AABB(Vector3(-1.2,.4,-2.),Vector3(2.4,1.,4.)),["2b2622","3a3430","4f463c","6b5a48"],12,1.5)
	var p=w.global_position+Vector3.UP*1.4
	var t=create_tween()
	t.tween_interval(.32)
	t.tween_callback(func(): explode(p+Vector3.UP*.6,1.1))
	t.tween_interval(.5)
	t.tween_callback(func(): explode(p,.7))

func update(dt,sim):
	update_fires(dt)
	update_parts(dt)
	for i in range(pieces.size()-1,-1,-1):
		var p = pieces[i]
		var m = p.node
		p.life-=dt
		if p.life<=0:
			m.queue_free()
			pieces.remove_at(i)
			continue
		var f = p.life/p.total
		m.position+=p.vel*dt
		if p.mode==2:
			m.material_override.set_shader_parameter("opacity",.58*f)
			m.scale=p.size*(5.2-3.1*f)
		elif p.mode==3:
			p.vel.y+=1.6*dt
			var mat=m.material_override
			mat.set_shader_parameter("opacity",minf(1.,(1.-f)*6.)*f*.95)
			mat.set_shader_parameter("tint",Color(1.,.3+.3*f,.06*f))
			m.scale=p.size*(.45+.55*f)
		else:
			p.vel.y-=18*dt
			if m.position.y<p.size.y*.42:
				m.position.y=p.size.y*.42
				p.vel*=Vector3(.53,-.32,.53)
			if p.vel.length_squared()>1: m.rotation+=Vector3(4,6,2)*dt
			m.scale=p.size*minf(1,f*(1 if p.mode==1 else 5))
	while beams.size()<sim.bolts.size():
		beams.append(make(ball,COLORS[0],true))
	for i in beams.size():
		var m = beams[i]
		m.visible=i<sim.bolts.size()
		if m.visible:
			var b = sim.bolts[i]
			var u = sim.units[b.src]
			var v = Vector3(b.dir.x,0,b.dir.y)
			m.position=Vector3(b.pos.x,1.65,b.pos.y)+v*1.4
			m.rotation.y=sim.yaw(b.dir)
			m.scale=Vector3(.105,.105,1.34)
			var key = COLORS[u.team]+"truefalse"
			if not mats.has(key): make(ball,COLORS[u.team],true).queue_free()
			m.material_override=mats[key]
