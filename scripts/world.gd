extends Node3D
const MatchSim = preload("res://scripts/match.gd")
const Duel = preload("res://scripts/duel.gd")
var net
var net_error=""
var online_test=false
var queue_name="quick"
var relay_url=Duel.SERVER
var probe
const Sound = preload("res://scripts/sound.gd")
const FX = preload("res://scripts/effects.gd")
const Overlay = preload("res://scripts/ui.gd")
const CFG = "user://preferences.cfg"
var sim
var layout
var population
var sound = Sound.new()
var cam = Camera3D.new()
var ui = Overlay.new()
var stage = Node3D.new()
var props = []
var cars = []
var library = {}
var fx
var env = Environment.new()
var sun = DirectionalLight3D.new()
var state = "load"
var russian=false
func loc(key): return ui.loc(key)

var choice = 1
var look = PI
var pitch = 0.0
var zoom = false
var shake = 0.0
var shield_mat: StandardMaterial3D
var kick=0.
var damage=0
var rings=[]
var red = 0.0
var hit_timer = 0.0
var message = ""
var message_t = 0.0
var feed = []
var clock = 0.0
var accumulator = 0.0
# Poses before the last fixed step, so frames between steps are interpolated.
var before = []
var blend = 1.0
var dust = 0.0
var anim
var low = false
var sensitivity = 1.0
var test = false
var tour = false
# --boom: destroys a house and a tank in front of a fixed camera and takes shots over time.
var boom = false
var boom_t = -1.
var boom_shots = []
var frame = 0
var launched = 0
var won = 0
var last_visible = []
var log_file
var out = ""
var sections = {}
var collapses = {}
# Houses that already caught fire from damage.
var burning = {}
var anim_prop = -1
const STONE = ["b49b78","9a8266","7d6a55","c4ad8b","5f5246","3d342d"]
const TIMBER = ["6a4128","4f321f","35261c"]
const TILES = ["9a432e","7c3526","a8563a","4a3328"]
var meter = 0
var smoke_tick=0.
var free_cam = false
var touch = false
var fingers = {}
var stick = Vector2.ZERO
# Logical positions relative to the centered 1440 × 810 HUD.
var stick_center: Vector2:
	get: return Vector2(158,641)+Vector2(-ui.edge.x,ui.edge.y)
var fire_center: Vector2:
	get: return Vector2(1270,653)+ui.edge
var scope_center: Vector2:
	get: return Vector2(1114,694)+ui.edge
var skill_center: Vector2:
	get: return Vector2(1114,548)+ui.edge
var pause_center: Vector2:
	get: return Vector2(70,62)-ui.edge
var portable = OS.has_feature("web") or OS.has_feature("android")

func _ready():
	var args = OS.get_cmdline_user_args()
	touch=OS.has_feature("android") or DisplayServer.is_touchscreen_available() or args.has("--touch")
	if (OS.has_feature("web") and touch) or args.has("--phone"):
		get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	test=args.has("--autotest")
	tour=args.has("--tour")
	boom=args.has("--boom")
	if boom: tour=true
	online_test=args.has("--net-test")
	if online_test:
		queue_name="test-local"
		probe=preload("res://scripts/duel_probe.gd").new()
		for arg in args:
			if arg.begins_with("--queue="): queue_name="test-"+arg.trim_prefix("--queue=").left(12)
			if arg.begins_with("--relay="): relay_url=arg.trim_prefix("--relay=")
	if test or tour or online_test:
		out=ProjectSettings.globalize_path("res://renders/game/") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir()+"/checks/"
		DirAccess.make_dir_recursive_absolute(out)
		if online_test:
			probe.configure(args)
			out+="duel"+str(probe.selected)+"-"
			Engine.max_fps=60
		log_file=FileAccess.open(out+"autotest.log",FileAccess.WRITE)
	add_child(ui)
	ui.w=self
	add_child(sound)
	add_child(stage)
	add_child(cam)
	add_child(sun)
	cam.far=670
	cam.near=.15
	cam.current=true
	await get_tree().process_frame
	await get_tree().process_frame
	sound.setup()
	low=portable or "UHD" in RenderingServer.get_video_adapter_name() or args.has("--low")
	if args.has("--high"): low=false
	var cfg = ConfigFile.new()
	if cfg.load(CFG)==OK and not (test or tour or online_test):
		russian=cfg.get_value("game","russian",false)
		choice=cfg.get_value("game","choice",1)
		sound.songs=cfg.get_value("game","songs",true)
		sound.muted=cfg.get_value("game","muted",false)
		low=cfg.get_value("game","low",false)
		sensitivity=cfg.get_value("game","sensitivity",1.0)
		won=cfg.get_value("game","won",0)
		launched=cfg.get_value("game","launched",0)
	if args.has("--ru"): russian=true
	layout=JSON.parse_string(FileAccess.get_file_as_string("res://assets/levels/valley_layout.json"))
	population=JSON.parse_string(FileAccess.get_file_as_string("res://assets/levels/valley_population.json"))
	lighting()
	for it in layout.instances:
		if not library.has(it.asset): library[it.asset]=load(it.path)
	for model in MatchSim.MODELS: library[model]=load("res://assets/characters/"+model+".gltf")
	build()
	menu()

func save():
	if test or tour or online_test: return
	var cfg = ConfigFile.new()
	var data = {russian=russian,choice=choice,songs=sound.songs,muted=sound.muted,low=low,sensitivity=sensitivity,won=won,launched=launched}
	for key in data: cfg.set_value("game",key,data[key])
	cfg.save(CFG)

func lighting():
	var we = WorldEnvironment.new()
	add_child(we)
	we.environment=env
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var sky_mat = ShaderMaterial.new()
	sky_mat.shader=load("res://scripts/sky.gdshader")
	env.sky.sky_material=sky_mat
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b3cafa")
	env.ambient_light_energy=.46
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.02
	env.tonemap_white=5.0
	env.fog_enabled=true
	env.fog_density=layout.lighting.fog*.82
	env.fog_light_color=Color("b8c5d3")
	env.fog_sky_affect=.1
	env.fog_sun_scatter=.13
	env.glow_intensity=.62
	env.glow_hdr_threshold=1.5
	sun.rotation_degrees=Vector3(layout.lighting.sun[0],layout.lighting.sun[1],0)
	sun.light_energy=layout.lighting.energy
	sun.light_color=Color("ffe1b3")
	sun.light_angular_distance=0
	sun.shadow_enabled=true
	sun.shadow_bias=.045
	sun.shadow_normal_bias=1.15
	sun.directional_shadow_blend_splits=true
	quality()

func quality():
	env.glow_enabled=not low and not portable
	sun.directional_shadow_max_distance=52 if low else 115
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL if low else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# MSAA stays off on Android: Mali drivers leaked or crashed with it under Godot 4.7.
	get_viewport().msaa_3d=Viewport.MSAA_DISABLED if low or OS.get_name()=="Android" else Viewport.MSAA_2X
	get_viewport().scaling_3d_scale=.74 if low else 1.0

func xyz(p,h=0.0): return Vector3(p.x,h,p.y)

func build():
	sim=MatchSim.new()
	sim.setup(layout,population,choice,129 if test or tour else randi())
	for it in layout.instances:
		var obj = library[it.asset].instantiate()
		stage.add_child(obj)
		obj.position=xyz(sim.v2(it.pos))
		obj.rotation.y=it.yaw
		obj.scale=Vector3.ONE*it.scale
		props.append(obj)
		if it.hp>=80:
			sections[props.size()-1]=[]
			for part in obj.find_children("*","MeshInstance3D",true,false):
				sections[props.size()-1].append([part,part.transform])
		if it.asset=="mill":
			anim=obj.find_child("ANIM_Sails*",true,false)
			anim_prop=props.size()-1
		for m in obj.find_children("*","MeshInstance3D",true,false):
			if it.asset in ["barrel","crate","bush","hay","fence"]: m.visibility_range_end=53
			if it.asset in ["apple","poplar"] and obj.position.length()>74:
				m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if m.name.begins_with("Forest") or m.name.begins_with("Flowers") or m.name.begins_with("Gravel"):
				m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if not m.name.begins_with("Forest"): m.visibility_range_end=46
	for u in sim.units: cars.append(vehicle(u))
	for z in sim.zones:
		var ring=MeshInstance3D.new()
		var mesh=TorusMesh.new()
		mesh.outer_radius=MatchSim.RADIUS+.12
		mesh.inner_radius=MatchSim.RADIUS-.12
		mesh.rings=64
		mesh.ring_segments=6
		ring.mesh=mesh
		ring.position=xyz(z.pos,.11)
		ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m=StandardMaterial3D.new()
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override=m
		stage.add_child(ring)
		rings.append(ring)
	reset_fx()

func reset_fx():
	if fx!=null: fx.queue_free()
	fx=FX.new()
	add_child(fx)

func vehicle(u):
	var obj = library[MatchSim.MODELS[u.kind]].instantiate()
	stage.add_child(obj)
	var turret = obj.find_child("Turret*",true,false)
	var tip = obj.find_child("MARK_Muzzle*",true,false)
	var wheels = obj.find_children("Wheel*","Node3D",true,false)
	var paint=u.id%5+5*u.team
	var paints = ["419da3","448ca3","4b9b8a","427d95","328583","bb4734","bf5531","a53834","bf4135","9e3e32"]
	for m in obj.find_children("*","MeshInstance3D",true,false):
		if not m.mesh: continue
		if m.name.begins_with("Wheel"):
			m.visibility_range_end=42
			m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in m.mesh.get_surface_count():
			var mat = m.get_active_material(i)
			if not mat: continue
			if mat.resource_name=="TeamPaint" or mat.resource_name=="FieldPaint":
				var cp = mat.duplicate()
				if mat.resource_name=="TeamPaint": cp.albedo_color=Color(paints[paint])
				else: cp.albedo_color=Color(["e0ebdf","f9f9ee","dacfb3","eee4cd","cad6cf","f3cab1","ffd6ae","dbbda7","e9c5b7","cfb4a1"][paint])
				m.set_surface_override_material(i,cp)
	var shade = MeshInstance3D.new()
	var sm = PlaneMesh.new()
	sm.size=Vector2(5.5,6.5)
	shade.mesh=sm
	var mat = ShaderMaterial.new()
	mat.shader=load("res://scripts/shadow.gdshader")
	shade.material_override=mat
	shade.position.y=.045
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.add_child(shade)
	# Shows the respawn protection and the Monolith shield on the tank itself.
	var bubble = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius=3.3
	sphere.height=4.6
	sphere.radial_segments=24
	sphere.rings=10
	bubble.mesh=sphere
	if not shield_mat:
		shield_mat=StandardMaterial3D.new()
		shield_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		shield_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		shield_mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		shield_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		shield_mat.albedo_color=Color(.33,.85,.95,.2)
	bubble.material_override=shield_mat
	bubble.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble.position.y=1.3
	bubble.visible=false
	obj.add_child(bubble)
	return {kind=u.kind,team=u.team,body=obj,head=turret,tip=tip,wheels=wheels,bubble=bubble,recoil=0.,home=turret.position if turret else Vector3.ZERO}

func update_title():
	get_window().title="Танчики — Янтарная долина" if russian else "Tanchiki — Amber Valley"

func cancel_net():
	if net: net.close()
	net=null
	net_error=""

func quick():
	if state!="menu": menu()
	cancel_net()
	clear_touches()
	net=Duel.new()
	net.queue=queue_name
	net.server=relay_url
	state="queue"
	net.search(choice)

func network_step(dt):
	net.poll()
	if state=="queue" and net.phase=="playing":
		start()
	elif state=="queue" and not online_test and net.phase in ["queue","failed"] and Time.get_ticks_msec()-net.wait_started>=net.bot_wait:
		net.substitute()
		start()
	# Without a connection the search screen stays until the bot takes the seat.
	if net.phase=="failed" and state=="queue" and not online_test: return
	if net.phase=="failed" and state!="end":
		net_error=net.error
		state="disconnected"
		clear_touches()
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		return
	if state not in ["play","pause"]: return
	var cmd=controls() if state=="play" else Duel.idle(look)
	if online_test and state=="play":
		cmd={gas=1. if sim.clock<3 else 0.,turn=0.,look=look,fire=true,skill=true}
	if net.host:
		net.countdown=maxf(0.,net.countdown-dt)
		if net.countdown<=0:
			accumulator+=dt*(probe.speed if online_test else 1.)
			while accumulator>=1./60. and sim.winner==-1:
				advance(cmd,false,null if net.fake else net.take_controls())
				accumulator-=1./60.
			blend=clampf(accumulator*60.,0.,1.)
		net.publish(sim)
	else:
		net.send_controls(cmd)
		net.playback(sim,dt,look)

func advance(cmd,auto=false,remote=null):
	before=sim.units.map(func(u): return [u.pos,u.angle,u.aim])
	sim.step(1./60.,cmd,auto,remote)

# Where a unit is drawn this frame: between its last two fixed steps.
func pose(u) -> Array:
	if before.size()==sim.units.size() and blend<1. and u.hp>0:
		var b=before[u.id]
		if b[0].distance_squared_to(u.pos)<16.:
			return [b[0].lerp(u.pos,blend),lerp_angle(b[1],u.angle,blend),lerp_angle(b[2],u.aim,blend)]
	return [u.pos,u.angle,u.aim]

func replay():
	if net: quick()
	else: start()

func menu():
	cancel_net()
	update_title()
	state="menu"
	sound.lobby()
	for ring in rings: ring.visible=false
	clear_touches()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if sim.clock>0 or sim.duel: reset_world()
	for i in cars.size(): cars[i].body.visible=i==0
	choose(choice)

func choose(i):
	choice=wrapi(i,0,3)
	if sim.units[0].kind!=choice:
		cars[0].body.queue_free()
		sim.units[0].kind=choice
		cars[0]=vehicle(sim.units[0])
	var c=cars[0]
	c.body.position=Vector3(0,0,13)
	c.body.rotation.y=-.63
	if c.head: c.head.rotation.y=-.21
	save()

func reset_world():
	collapses.clear()
	burning.clear()
	for id in sections:
		for data in sections[id]:
			data[0].transform=data[1]
			data[0].visible=true
	sim=MatchSim.new()
	sim.setup(layout,population,choice,129 if test or tour else randi(),net.opponent if net else -1,net!=null and not net.host)
	if sim.duel:
		sim.units[sim.human].nick="ВЫ"
		sim.units[5-sim.human].nick="СОПЕРНИК"
	for i in props.size():
		props[i].visible=true
		props[i].position=xyz(sim.props[i].pos)
		props[i].rotation=Vector3(0,layout.instances[i].yaw,0)
		props[i].scale=Vector3.ONE*layout.instances[i].scale
	for i in cars.size():
		var unit=sim.units[i]
		if cars[i].kind!=unit.kind or cars[i].team!=unit.team:
			cars[i].body.queue_free()
			cars[i]=vehicle(unit)
		var c = cars[i]
		c.body.visible=true
		c.body.rotation=Vector3.ZERO
		c.recoil=0.
		if c.head: c.head.position=c.home
	last_visible.clear()
	feed.clear()
	reset_fx()
	kick=0.
	shake=0.
	red=0.
	hit_timer=0.
	zoom=false
	pitch=0.
	accumulator=0.
	before.clear()
	blend=1.
	look=sim.units[sim.human].heading
	cam.h_offset=0.
	cam.v_offset=0.
	message_t=0.

func start():
	clear_touches()
	reset_world()
	state="play"
	if sound.index<0 and sound.playlist.size()>0: sound.index=launched%sound.playlist.size()-1
	sound.next_song()
	notify(loc("Захватывайте круги  •  Цель — 420 очков"),4.0)
	set_capture()
	sync_cars(0.)
	camera(0.,true)
	save()

func set_capture():
	if not (test or tour or touch or online_test): Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func clear_touches():
	fingers.clear()
	stick=Vector2.ZERO

func mobile_input(e):
	touch=true
	if e is InputEventScreenTouch:
		if not e.pressed or e.canceled:
			if fingers.get(e.index,"")=="drive": stick=Vector2.ZERO
			fingers.erase(e.index)
			return
		if state!="play":
			action(ui.pick(e.position-ui.position))
			return
		var pt=e.position-ui.position
		if pt.distance_to(pause_center)<53:
			pause_game()
			return
		if pt.distance_to(fire_center)<95: fingers[e.index]="fire"
		elif pt.distance_to(skill_center)<65: fingers[e.index]="skill"
		elif pt.distance_to(scope_center)<68: fingers[e.index]="zoom"
		elif pt.x<410-ui.edge.x and pt.y>385+ui.edge.y and not fingers.values().has("drive"):
			fingers[e.index]="drive"
			stick=((pt-stick_center)/96.).limit_length()
		else: fingers[e.index]="aim"
	elif state=="play":
		var role=fingers.get(e.index,"")
		if role=="drive": stick=((e.position-ui.position-stick_center)/96.).limit_length()
		if role in ["aim","fire","zoom"]:
			look-=e.relative.x*.0053*sensitivity*(.55 if zoom else 1.)
			pitch=clampf(pitch+e.relative.y*.012,-2.1,3.8)

func pause_game():
	clear_touches()
	if state=="play":
		state="pause"
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	elif state=="pause":
		state="play"
		set_capture()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and state=="play" and not (tour or test): pause_game()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if state in ["play","pause"]: pause_game()
		elif state in ["end","queue","disconnected"]: menu()
		else: get_tree().quit()

func _input(e):
	if state=="load" or test or tour or online_test: return
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		mobile_input(e)
		return
	if e is InputEventMouseButton and e.pressed:
		touch=false
		if state=="play" and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED: set_capture()
	if e is InputEventMouseMotion and state=="play":
		look-=e.relative.x*.003*sensitivity*(.55 if zoom else 1.)
		pitch=clampf(pitch+e.relative.y*.008,-2.1,3.8)
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and state!="play":
		action(ui.pick(e.position-ui.position))
	if not (e is InputEventKey and e.pressed and not e.echo): return
	var key=e.physical_keycode
	match key:
		KEY_ESCAPE:
			if state in ["end","queue","disconnected"]: menu()
			else: pause_game()
		KEY_ENTER,KEY_KP_ENTER:
			if state=="pause": pause_game()
			elif state=="menu": start()
			elif state in ["end","disconnected"]: replay()
		KEY_Q:
			if state=="menu": quick()
		KEY_F11:
			var win=get_window()
			win.mode=Window.MODE_WINDOWED if win.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		KEY_1,KEY_2,KEY_3:
			if state=="menu": choose(key-KEY_1)
		KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D:
			if state=="menu": choose(choice+(-1 if key in [KEY_LEFT,KEY_A] else 1))
		KEY_M: action("music")
		KEY_R:
			if state=="end": replay()
		KEY_C:
			if state=="play":
				look=sim.units[sim.human].angle
				pitch=0.

func action(key):
	if key=="": return
	if state=="queue" and key!="menu": return
	sound.play("select",-14)
	match key:
		"lang":
			russian=not russian
			update_title()
			message_t=0.
			feed.clear()
		"play": replay()
		"quick": quick()
		"resume": pause_game()
		"menu": menu()
		"exit": get_tree().quit()
		"music": sound.songs=not sound.songs
		"sound": sound.muted=not sound.muted
		"quality":
			low=not low
			quality()
		"sens": sensitivity=.6 if sensitivity>=1.4 else sensitivity+.4
		"0","1","2": choose(int(key))
	save()

func key_down(a,b): return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)

# Driving is camera-relative. Forward turns the hull towards the view and
# drives there, back reverses (keeping the front towards the view), and
# left/right steer the hull and swing the camera with it. The result is still
# plain gas/turn, so the simulation and the network protocol are unchanged.
const STEER_RATE = .92

func drive_input() -> Vector2:
	var forward=float(key_down(KEY_W,KEY_UP))-float(key_down(KEY_S,KEY_DOWN))
	var steer=float(key_down(KEY_A,KEY_LEFT))-float(key_down(KEY_D,KEY_RIGHT))
	if abs(stick.y)>.13: forward=clampf(-stick.y*1.25,-1,1)
	if abs(stick.x)>.15: steer=clampf(-stick.x*1.2,-1,1)
	return Vector2(steer,forward)

func steer_camera(dt):
	var u=sim.units[sim.human]
	if u.hp<=0: return
	look+=drive_input().x*MatchSim.TURN[u.kind]*STEER_RATE*dt

func controls():
	zoom=Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or fingers.values().has("zoom")
	var u=sim.units[sim.human]
	var input=drive_input()
	var forward=input.y
	var turn=input.x*STEER_RATE
	var gas=0.
	if forward!=0:
		var diff=angle_difference(u.angle,look)
		# The guest sees its own hull a round trip late, so it steers more gently.
		var gain=1.6 if net and not net.host else 3.2
		if forward>0 or abs(diff)<1.75: turn=clampf(turn+diff*gain,-1,1)
		if forward>0: gas=forward*clampf(cos(diff)*1.35,0,1)
		else: gas=forward*.73
	return {skill=fingers.values().has("skill") or Input.is_physical_key_pressed(KEY_E),gas=gas,turn=turn,look=look,fire=fingers.values().has("fire") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE)}

func notify(s,t):
	message=s
	message_t=t

func handle():
	for e in sim.events:
		var p = xyz(e[2],1.5)
		var dist = cam.global_position.distance_to(p)
		var gain = -6.-dist*.34
		var pan = clampf((p-cam.position).normalized().dot(cam.basis.x),-1,1)
		match e[0]:
			"pulse":
				var c=cars[e[1]]
				var u=sim.units[e[1]]
				if c.tip: p=c.tip.global_position
				var force=.74+u.kind*.24
				fx.flash(p,"ffbc62",force)
				fx.smoke(p,.52*force)
				c.recoil=force*.35
				if u.id==sim.human:
					shake=.16*force
					kick=.69*force
					sound.duck=5.
					sound.play("shot%d"%u.kind,-3.3,randf_range(.965,1.04))
				else:
					if dist<24: shake=maxf(shake,.09*(1.-dist/24.))
					sound.play("distant" if dist>43 else "shot%d"%u.kind,-10.-dist*.22,randf_range(.89,1.1),pan)
			"hit","chip":
				fx.explode(p,.51)
				if e[0]=="chip" and sections.has(e[1]):
					var prop=sim.props[e[1]]
					if prop.hp<prop.full*.75:
						var closest=null
						var d=INF
						for data in sections[e[1]]:
							var part=data[0]
							if not part.visible or not ("Roof" in part.name or "Wall" in part.name or "Cap" in part.name): continue
							if part.global_position.distance_to(p)<d:
								closest=part
								d=part.global_position.distance_to(p)
						if closest:
							closest.visible=false
							fx.crumble(closest.global_transform,closest.get_aabb(),TILES if "Roof" in closest.name else STONE,16,.8)
							fx.explode(closest.global_position,.8,true)
					if prop.hp<prop.full*.5 and not burning.has(e[1]):
						burning[e[1]]=true
						fx.fire(props[e[1]].global_position+Vector3.UP*.5,1.6*props[e[1]].scale.x,40.)
				sound.play("hit",gain-3,randf_range(.85,1.25),pan)
				if e[0]=="hit":
					if e[1]==sim.human:
						red=.46
						shake=.23
					if e[3]==sim.human:
						hit_timer=.48
						damage=e[4]
			"burst":
				fx.explode(p,2.65)
				fx.wreck(cars[e[1]].body,"Turret*")
				sound.play("burst",minf(-4.,gain+1),.92,pan)
				if dist<32: shake=maxf(shake,.37*(1.-dist/32.))
				if e[3]==sim.human: notify(loc("Машина выбита    +7"),1.6)
				var u = sim.units[e[1]]
				feed.push_front([loc(sim.units[e[3]].nick)+"   ›   "+loc(u.nick),4.,1-u.team])
				if feed.size()>3: feed.pop_back()
			"break":
				var prop = sim.props[e[1]]
				var obj = props[e[1]]
				fx.explode(p,2.8 if prop.house else 1.05,not prop.heavy)
				sound.play("break",gain-1,.72 if prop.house else 1.17,pan)
				begin_collapse(e[1])
			"return":
				if e[1]!=sim.human: continue
				look=sim.units[e[1]].aim
				pitch=0.
				notify(loc("Снова в бою   •   Защита на 2,5 с"),2.4)
			"capture":
				notify(loc("Точка ")+sim.zones[e[1]].label+(loc(" наша") if e[3]==0 else loc(" у соперника")),2.)
			"bonus": notify(loc("Двойные очки за точку ")+sim.zones[e[1]].label,3.)
			"skill":
				if e[1]!=sim.human: continue
				sound.play("break",-12,1.55)
				notify(loc(MatchSim.SKILLS[choice])+loc("   •   Активно"),1.4)
	sim.events.clear()
	if sim.winner!=-1 and state in ["play","pause"]:
		state="end"
		clear_touches()
		launched+=1
		if sim.winner==0: won+=1
		save()
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		sound.play("won" if sim.winner==0 else "lost",-6)

# Every wall and roof slope gets its own way to fall, so no two houses come down alike.
func begin_collapse(id):
	var obj=props[id]
	var c={t=0.,parts=[]}
	collapses[id]=c
	if not sections.has(id): return
	var g=obj.global_transform
	var inv=g.affine_inverse()
	var mill=sim.props[id].key=="mill"
	var fall=Vector3(randf_range(-1,1),0,randf_range(-1,1)).normalized()
	# Top of the foundation in the building's own space: the heap lies on it.
	var top=0.
	for data in sections[id]:
		if "Foot" in String(data[0].name): top=(data[1]*data[0].get_aabb()).end.y
	for data in sections[id]:
		var part=data[0]
		var n=String(part.name)
		if "Foot" in n or not part.visible: continue
		var rest=inv*part.global_transform
		var o=rest.origin
		var out=Vector3(o.x,0,o.z).normalized() if Vector2(o.x,o.z).length()>.1 else fall
		var e={part=part,rest=rest,mode="drop",delay=randf_range(0,.15),time=.8,dir=out,pivot=Vector3.ZERO,lean=randf_range(-.3,.3),landed=false,done=false,colors=STONE,top=top}
		if mill:
			e.mode="topple"
			e.dir=fall
			e.pivot=fall*1.7
			e.delay=.12
			e.time=1.85
			if not ("Tower" in n or "Collar" in n): e.colors=TIMBER
		elif "Wall" in n:
			e.delay=randf_range(.25,.8)
			if randf()<.55:
				e.mode="topple"
				e.dir=out if randf()<.7 else -out
				e.pivot=Vector3(o.x,0,o.z)+e.dir*.3
				e.time=randf_range(.8,1.1)
			else:
				e.mode="slump"
				e.time=randf_range(1.,1.4)
		else:
			e.colors=TILES
		c.parts.append(e)
	fx.fire(g*Vector3(0,top+.15,0),(1.1 if mill else 2.3)*obj.scale.x,26.)
	if not mill:
		fx.fire(g*Vector3(randf_range(-3,3),top+.15,randf_range(-2,2)),1.3*obj.scale.x,17.)
		fx.rubble(g,AABB(Vector3(-4.2,top,-3.2),Vector3(8.4,0,6.4)),STONE+TIMBER+TILES,34,(g*Vector3(0,top,0)).y)
		fx.scorch(g*Vector3(0,top+.02,0),10.5*obj.scale.x)
	fx.scorch(g.origin,(8. if mill else 16.)*obj.scale.x)

# A part that has hit the ground breaks into bricks, dust and a low heap.
func shatter(e):
	var part=e.part
	var box=part.get_aabb()
	var xf=part.global_transform
	var area=(xf.basis*box.size).abs()
	fx.crumble(xf,box,e.colors,clampi(int(area.x*area.z*.35),10,34))
	fx.rubble(xf,box,e.colors,clampi(int(area.x*area.z*.12),4,14))
	sound.play("hit",-14-cam.global_position.distance_to(xf.origin)*.3,randf_range(.55,.75))

func collapse(dt):
	for id in collapses.keys():
		var c=collapses[id]
		var obj=props[id]
		c.t+=dt
		if not sections.has(id):
			var t=minf(1,c.t*1.35)
			obj.rotation.x=1.42*t
			obj.position.y=-1.1*t*t
			if t>=1:
				obj.visible=false
				collapses.erase(id)
			continue
		var g=obj.global_transform
		var busy=false
		for e in c.parts:
			if e.done: continue
			busy=true
			var s=clampf((c.t-e.delay)/e.time,0.,1.)
			var part=e.part
			var r=e.rest
			match e.mode:
				"topple":
					# Falls over its bottom edge, faster and faster, and bursts on the ground.
					var axis=Vector3.UP.cross(e.dir).normalized()
					var turn=Transform3D(Basis(axis,1.5*s*s),e.pivot)*Transform3D(Basis.IDENTITY,-e.pivot)
					part.global_transform=g*(turn*r)
					if s>=1:
						shatter(e)
						part.visible=false
						e.done=true
				"slump":
					# Sinks into its own footing in jerks, throwing dust from the base.
					var h=r.origin.y*2.
					var jolt=Vector3(randf_range(-1,1),0,randf_range(-1,1))*.24*s*(1.-s)
					var tilt=Basis(e.dir.cross(Vector3.UP).normalized(),e.lean*s)
					part.global_transform=g*Transform3D(tilt*r.basis,r.origin-Vector3.UP*h*.97*s*s+jolt)
					if s>0 and randf()<dt*7.: fx.dust(g*Vector3(r.origin.x,.3,r.origin.z)+Vector3(randf_range(-2,2),0,randf_range(-2,2)),2.2)
					if s>=1:
						fx.rubble(g*Transform3D(r.basis,Vector3(r.origin.x,0,r.origin.z)),part.get_aabb(),e.colors,8)
						part.visible=false
						e.done=true
				"drop":
					# A roof slope caves in, slides to the middle and stays on the heap.
					var down=s*s
					var settle=clampf((c.t-e.delay-e.time)/1.6,0.,1.)
					var pos=r.origin
					pos.y=lerpf(pos.y,e.top+.95,down)-settle*.45
					pos-=e.dir*1.1*down
					var lean=Basis(e.dir.cross(Vector3.UP).normalized(),(.22+e.lean*.5)*down)*Basis(Vector3.UP,e.lean*.4*down)
					part.global_transform=g*Transform3D(lean*r.basis,pos)
					if s>=1 and not e.landed:
						e.landed=true
						fx.crumble(part.global_transform,part.get_aabb(),e.colors,18,.9)
					if settle>=1: e.done=true
		if not busy: collapses.erase(id)

func sync_cars(dt):
	dust-=dt
	for i in rings.size():
		var z=sim.zones[i]
		rings[i].visible=true
		var col=[Overlay.CYAN,Overlay.RED,Overlay.GOLD][z.owner]
		rings[i].material_override.albedo_color=col*(1.4+.55*sin(clock*7) if z.contested or sim.bonus==i else 1.15)
	for u in sim.units:
		var c = cars[u.id]
		var body=c.body
		body.visible=u.hp>0
		if u.hp<=0: continue
		var at=pose(u)
		var turret=at[2]-at[1]
		body.position=xyz(at[0])
		body.rotation.y=at[1]
		body.rotation.x=.009*sin(clock*19)*abs(u.speed)*.1-c.recoil*.11*cos(turret)
		body.rotation.z=c.recoil*.09*sin(turret)
		c.recoil=move_toward(c.recoil,0.,dt*1.65)
		if c.head:
			c.head.rotation.y=turret
			c.head.position=c.home-xyz(sim.fwd(turret))*c.recoil
		for wheel in c.wheels: wheel.rotate_x(u.speed*dt/.4)
		c.bubble.visible=u.guard>0 or (u.active>0 and u.kind==2)
		if c.bubble.visible: c.bubble.scale=Vector3.ONE*(1.+.035*sin(clock*9.+u.id))
		if dust<=0 and abs(u.speed)>3 and cam.position.distance_to(body.position)<50:
			fx.smoke(body.position-body.basis.z*1.95+body.basis.x*[-1.28,1.28].pick_random()+Vector3.UP*.15,.38)
		if dust<=0 and u.hp<MatchSim.HEALTH[u.kind]*.27:
			fx.smoke(body.position+Vector3.UP*1.85,.56,true)
	if dust<=0: dust=.12

func camera(dt,snap=false):
	if free_cam: return
	if state in ["menu","queue"]:
		var a=sin(clock*.18)*.14
		cam.position=Vector3(1.35+a*4,3.5,22.4-a*3)
		cam.fov=43
		cam.look_at(Vector3(-2.1,1.42,13.55))
		return
	var u = sim.units[sim.human]
	var dir = xyz(sim.fwd(look))
	var pos = xyz(pose(u)[0])
	cam.fov=lerpf(cam.fov,43. if zoom else 62.,1. if snap else 1-exp(-11*dt))
	var dist=(6.9 if zoom else 10.1)+kick
	cam.position=pos-dir*dist+Vector3.UP*((4.2 if zoom else 5.85)+pitch)
	cam.look_at(pos+dir*(19 if zoom else 12)+Vector3.UP*1.1)
	cam.h_offset=randf_range(-shake,shake)
	cam.v_offset=randf_range(-shake,shake)+kick*.31
	for obj in last_visible: obj.visible=true
	last_visible.clear()
	var point = Vector2(cam.position.x,cam.position.z)
	for p in sim.near((u.pos+point)*.5):
		if p.hp<=0 or not (p.house or p.key in ["apple","poplar"]): continue
		var nearest = Geometry2D.get_closest_point_to_segment(p.pos,u.pos,point)
		if p.box.grow(1.15 if p.house else 2.45).has_point(nearest):
			props[p.id].visible=false
			last_visible.append(props[p.id])

func _process(dt):
	ui.queue_redraw()
	if state=="load": return
	dt=minf(dt,.085)
	clock+=dt
	sound.update(state=="play",minf(1,abs(sim.units[sim.human].speed)/12))
	if test or tour: testing()
	if online_test: probe.tick(self)
	if state=="play" and not (test or tour or online_test): steer_camera(dt)
	if net: network_step(dt)
	if state=="pause" and not net: return
	if anim and sim.props[anim_prop].hp>0: anim.rotate_z(dt*.19)
	smoke_tick-=dt
	if smoke_tick<=0:
		smoke_tick=.45
		for src in population.fx:
			var obj=props[int(src.index)]
			if sim.props[int(src.index)].hp>0 and obj.visible and cam.position.distance_to(obj.position)<63:
				var chimney=obj.to_global(Vector3(3.04,11.86 if sim.props[int(src.index)].key=="manor" else 8.4,1))
				fx.smoke(chimney,.65,true)
	if state in ["play","pause"]:
		var input = controls() if not net else {}
		if test or tour: input={gas=1.,turn=0.,look=look,fire=true}
		if boom: input={gas=0.,turn=0.,look=look,fire=false}
		if not net: accumulator+=dt if not (test or tour) or boom else (1./12. if frame<100 else (.94 if test else .1))
		while not net and accumulator>=1./60. and sim.winner==-1:
			advance(input,test and frame>70)
			accumulator-=1./60.
		if not net: blend=clampf(accumulator*60.,0.,1.)
		if test and frame>70:
			look=sim.units[sim.human].aim
			sim.target=sim.lock_on(sim.units[sim.human],look)
		sync_cars(dt)
		handle()
		collapse(dt)
		message_t-=dt
		for line in feed: line[1]-=dt
		kick*=exp(-dt*9.)
		shake=move_toward(shake,0,dt*1.12)
		red=maxf(0,red-dt)
		hit_timer=maxf(0,hit_timer-dt)
	if state in ["menu","queue","play","pause"]: camera(dt)
	fx.update(dt,sim)

func record(line):
	print("AUTOTEST ",line)
	if log_file:
		log_file.store_line(str(line))
		log_file.flush()

func shot(label):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var err=get_viewport().get_texture().get_image().save_png(out+label+".png")
	record(label+" screenshot "+str(err))

func boom_test():
	frame+=1
	if frame==8:
		choose(1)
		start()
	if frame==12:
		free_cam=true
		var u=sim.units[sim.human]
		var best=null
		for prop in sim.props:
			if prop.key==("mill" if OS.get_cmdline_user_args().has("--mill") else "cottage") and (best==null or prop.pos.distance_to(u.pos)<best.pos.distance_to(u.pos)): best=prop
		boom_shots=[["a_house",best]]
		var at=xyz(best.pos)
		cam.position=at+(Vector3(-24,12,-24) if best.key=="mill" else Vector3(-15,8,-15))
		cam.look_at(at+Vector3.UP*2.5)
		# The nearest enemy is moved next to the house, so both fit in the frame.
		for e in sim.units:
			if e.team==1:
				e.pos=best.pos+Vector2(-9,1)
				e.heading=1.
				e.angle=1.
				e.aim=2.4
				break
	if frame==16: shot("boom_00_before")
	if frame==18:
		var prop=boom_shots[0][1]
		sim.damage_prop(prop,500,sim.human,prop.pos)
		for e in sim.units:
			if e.team==1:
				e.hp=0
				e.respawn=30.
				e.speed=0.
				sim.events.append(["burst",e.id,e.pos,sim.human])
				break
		boom_t=clock
		boom_shots=[.25,.6,1.,1.5,2.4,4.,7.,10.]
	if boom_t>=0 and not boom_shots.is_empty() and clock-boom_t>=boom_shots[0]:
		shot("boom_%02d_%.2f" % [9-boom_shots.size(),boom_shots[0]])
		record("fires %d pieces %d parts %d children %d" % [fx.fires.size(),fx.pieces.size(),fx.parts.size(),fx.get_child_count()])
		boom_shots.pop_front()
		if boom_shots.is_empty(): get_tree().create_timer(.3).timeout.connect(get_tree().quit)

func testing():
	if boom:
		boom_test()
		return
	frame+=1
	if frame==8:
		record("cars %s props %s turret %s tip %s" % [cars.size(),props.size(),cars[0].head!=null,cars[0].tip!=null])
		shot("01_menu")
	if frame==12: choose(0)
	if frame==15: shot("02_swift")
	if frame==18: choose(2)
	if frame==21: shot("03_monolith")
	if frame==24:
		choose(1)
		start()
	if frame==27: shot("04_start")
	if frame==39: pause_game()
	if frame==40: shot("05_pause")
	if frame==43: pause_game()
	if frame==45: meter=Time.get_ticks_msec()
	if frame==65: shot("06_lane")
	if frame==85: record("40 frames in %d ms, low=%s, draws=%s" % [Time.get_ticks_msec()-meter,low,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	if frame==80: shot("07_battle")
	if tour:
		if frame==89:
			free_cam=true
			cam.position=Vector3(39,66,59)
			cam.look_at(Vector3.ZERO)
		if frame==92: shot("08_valley")
		if frame==95:
			cam.position=Vector3(6,4,8)
			cam.look_at(Vector3(-7,6,-7))
		if frame==97: shot("09_mill")
		if frame==100:
			var prop=sim.props[1]
			sim.damage_prop(prop,200,0,prop.pos)
			record("demolition: "+prop.key+" hp="+str(prop.hp))
		if frame==121: shot("10_demolition")
		if frame==124: get_tree().quit()
		return
	if state=="end":
		record("winner %d points %s time %.1f stats %s" % [sim.winner,sim.points,sim.clock,sim.stats])
		shot("08_result")
		set_process(false)
		await get_tree().process_frame
		await get_tree().process_frame
		start()
		record("restart "+str(sim.score)+" time "+str(sim.clock))
		menu()
		get_tree().quit()
	if frame>520: get_tree().quit(2)

