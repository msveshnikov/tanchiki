extends Node3D
var pieces = []
var mats = {}
var ball = SphereMesh.new()
var cloud = QuadMesh.new()
var chunk = BoxMesh.new()
var beams = []
var rng = RandomNumberGenerator.new()
const COLORS = ["ffdb89","ffad63"]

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
	if pieces.size()>460: return
	var m = make([chunk,ball,cloud][mode],c,mode==1,mode==2)
	m.position=p
	m.scale=s
	m.rotation=Vector3(randf(),randf(),randf())*6
	pieces.append({node=m,vel=v,life=t,total=t,size=s,mode=mode})

func smoke(p,scale_factor=1.0,dark=false):
	piece(p,Vector3(.65,1.25,0)*scale_factor,Vector3.ONE*scale_factor,1.7,"48413d" if dark else "ceb796",2)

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

func update(dt,sim):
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

