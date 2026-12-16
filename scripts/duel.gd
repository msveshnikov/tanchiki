extends RefCounted

# The existing room hub only forwards JSON. The first player runs the match,
# regardless of which socket the hub happens to call its room host.
const SERVER = "wss://maxims.top/village-ws"
const PREFIX = "tanks-v1-"
const INTERVAL = .05
const Codec = preload("res://scripts/duel_state.gd")
var codec = Codec.new()
var socket: WebSocketPeer
var server = SERVER
var queue = "quick"
var phase = "idle"
var mine = 0
var peer = 0
var peers = []
var waiting = []
var host = false
var kind = 0
var opponent = -1
var token = ""
var deadline = 0
var last_packet = 0
var next_send = 0
var last_cmd = []
var remote = idle(0.)
var fire_pressed = false
var skill_pressed = false
var buffered = []
var received = 0
var wait_started = 0
var countdown = 2.
var error = ""
# No player within a few seconds: a bot takes the rival seat, shown as an opponent.
var fake = false
var bot_wait = 5000

static func idle(look):
	return {gas=0.,turn=0.,look=look,fire=false,skill=false}

func search(selected):
	kind=selected
	wait_started=Time.get_ticks_msec()
	bot_wait=randi_range(4000,6000)
	_connect_room(queue,"queue")

func _connect_room(room,stage):
	close()
	phase=stage
	mine=0
	peer=0
	peers.clear()
	waiting.clear()
	opponent=-1
	deadline=Time.get_ticks_msec()+12000
	next_send=0
	socket=WebSocketPeer.new()
	socket.inbound_buffer_size=262144
	socket.outbound_buffer_size=131072
	var url=server+"?room="+PREFIX+room.uri_encode()+"&os="+OS.get_name().uri_encode()+"&v="+str(ProjectSettings.get_setting("application/config/version"))
	if socket.connect_to_url(url)!=OK: fail("connection")

func close():
	if socket:
		socket.close()
		socket=null
	phase="idle"

# Leaves the relay and plays the match locally: the rival tank is driven by the AI.
func substitute():
	close()
	fake=true
	host=true
	opponent=randi()%3
	countdown=2.
	last_packet=Time.get_ticks_msec()
	phase="playing"

func fail(reason):
	close()
	error=reason
	phase="failed"

func send(data):
	if not socket or socket.get_ready_state()!=WebSocketPeer.STATE_OPEN: return false
	var packet=JSON.stringify(data)
	if packet.length()>32000 or socket.send_text(packet)!=OK:
		fail("connection")
		return false
	return true

func _pair():
	if phase!="queue" or mine==0 or peers.is_empty(): return
	peers.sort()
	# A cancelled browser socket may join and leave before the next frame.
	# Only reserve a match once the second client explicitly signals readiness.
	if mine>peers[0] or not waiting.has(peers[0]): return
	host=true
	# Room names only prevent collisions. They are announced to the public queue.
	token="%08x%08x%04x"%[randi(),randi(),randi()&0xffff]
	phase="switch"
	deadline=Time.get_ticks_msec()+350
	send({t="t_pair",to=peers[0],room=token})

func _hello():
	send({t="t_hello",leader=host,kind=kind})
	next_send=Time.get_ticks_msec()+750

func _message(d,now):
	var type=d.get("t")
	if not d.has("from"):
		var id=int(d.get("id",0))
		match type:
			"welcome":
				mine=id
				for p in d.peers: peers.append(int(p))
				if phase=="queue": _pair()
				elif phase=="room": _hello()
			"join":
				if not peers.has(id): peers.append(id)
				if phase=="queue": _pair()
				elif phase=="room": _hello()
			"leave":
				peers.erase(id)
				waiting.erase(id)
				if phase=="queue": _pair()
				elif id==peer and phase=="playing" and buffered.is_empty(): fail("left")
				elif id==peer and phase=="playing": phase="last"
				elif id==peer and phase=="ending": close()
		return
	var sender=int(d.from)
	if not peers.has(sender): return
	if phase=="queue" and type=="t_wait":
		if not waiting.has(sender): waiting.append(sender)
		_pair()
		return
	if phase=="queue" and type=="t_pair" and d.get("to")==mine and sender==peers.min() and sender<mine:
		var code=d.get("room")
		if code is String and code.length()==20 and code.is_valid_hex_number(false):
			host=false
			token=code
			_connect_room(token,"room")
		return
	if phase=="room" and type=="t_hello" and d.get("leader")== (not host):
		var selected=d.get("kind")
		if not Codec.integer(selected,0,2): return
		peer=sender
		opponent=int(selected)
		phase="playing"
		last_packet=now
		_hello()
		next_send=0
		return
	if peer!=sender: return
	if phase=="ending" and type=="t_ack":
		close()
		return
	if phase!="playing": return
	if host and type=="t_cmd":
		var a=d.get("a")
		if not Codec.row(a,5) or abs(a[0])>100 or abs(a[1])>100 or abs(a[2])>3142: return
		if not Codec.integer(a[3],0,1) or not Codec.integer(a[4],0,1): return
		remote={gas=a[0]/100.,turn=a[1]/100.,look=a[2]/1000.,fire=a[3]==1,skill=a[4]==1}
		if countdown<=0:
			fire_pressed=fire_pressed or remote.fire
			skill_pressed=skill_pressed or remote.skill
		last_packet=now
		received+=1
	elif not host and type=="t_state":
		if buffered.size()>=96: fail("connection")
		else: buffered.append(d)

func poll():
	if not socket: return
	var now=Time.get_ticks_msec()
	var current=socket
	current.poll()
	if phase=="switch" and now>=deadline:
		_connect_room(token,"room")
		return
	while current==socket and current.get_available_packet_count()>0:
		var packet=current.get_packet()
		if packet.size()>32768: continue
		var d=JSON.parse_string(packet.get_string_from_utf8())
		if d is Dictionary: _message(d,now)
	if current!=socket: return
	if current.get_ready_state()==WebSocketPeer.STATE_CLOSED:
		if phase=="ending": close()
		elif phase=="playing" and not buffered.is_empty(): phase="last"
		elif phase!="last": fail("connection")
		return
	match phase:
		"queue":
			if mine==0 and now>deadline: fail("connection")
			elif mine and now>=next_send:
				send({t="t_wait"})
				next_send=now+12000
		"room":
			if now>deadline: _connect_room(queue,"queue")
			elif mine and now>=next_send: _hello()
		"playing":
			if now-last_packet>9000 and buffered.is_empty(): fail("connection")
			elif host and now-last_packet>550: remote=idle(remote.look)
		"ending":
			if now>deadline: close()

func take_controls():
	# Preserve a quick tap even if press and release arrive in the same poll.
	if not fire_pressed and not skill_pressed: return remote
	var cmd=remote.duplicate()
	cmd.fire=fire_pressed or cmd.fire
	cmd.skill=skill_pressed or cmd.skill
	fire_pressed=false
	skill_pressed=false
	return cmd

func send_controls(input):
	var now=Time.get_ticks_msec()
	var cmd=[roundi(input.gas*100),roundi(input.turn*100),roundi(wrapf(input.look,-PI,PI)*1000),int(input.fire),int(input.get("skill",false))]
	if now>=next_send or last_cmd.is_empty() or cmd[3]!=last_cmd[3] or cmd[4]!=last_cmd[4]:
		send({t="t_cmd",a=cmd})
		next_send=now+40
		last_cmd=cmd

func publish(sim):
	if fake: return
	var now=Time.get_ticks_msec()
	codec.collect(sim)
	if now<next_send and sim.winner<0: return
	if not send(codec.snapshot(sim,countdown)): return
	next_send=now+roundi(INTERVAL*1000)
	if sim.winner>=0:
		phase="ending"
		deadline=now+6000

func playback(sim,dt,look):
	for packet in buffered:
		if not codec.apply(sim,packet):
			fail("connection")
			return
		countdown=packet.delay*.001
		last_packet=Time.get_ticks_msec()
		received+=1
		if sim.winner!=-1:
			send({t="t_ack"})
			phase="ending"
			deadline=last_packet+600
			break
	buffered.clear()
	codec.smooth(sim,dt,INTERVAL)
	var u=sim.units[sim.human]
	sim.target=sim.lock_on(u,look) if u.hp>0 else -1
	if phase=="last": fail("left")
