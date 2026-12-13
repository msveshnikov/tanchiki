extends Node

var music: AudioStreamPlayer
var engine: AudioStreamPlayer
var clips = {}
var muted = false
var songs = true

func setup():
	for key in ["drive","valley","pulse","burst","break","hit","select","won","lost"]:
		clips[key] = load("res://assets/audio/"+key+".wav")
	for key in ["drive","valley"]:
		var clip = clips[key]
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = roundi(clip.get_length()*clip.mix_rate)
		var p = AudioStreamPlayer.new()
		add_child(p)
		p.stream = clip
		p.volume_db = -60
		p.play()
		if key == "drive": engine = p
		else: music = p

func update(active, speed):
	music.volume_db = (-19 if active else -15) if songs else -80
	engine.volume_db = (-26+speed*8 if active else -80) if not muted else -80
	engine.pitch_scale = .68+speed*.76

func play(key, volume=-8.0, pitch=1.0, pan=0.0):
	if muted or volume < -34 or get_child_count()>28: return
	var p = AudioStreamPlayer2D.new()
	add_child(p)
	p.position = get_viewport().get_visible_rect().size*.5 + Vector2(pan*420,0)
	p.max_distance = 3000
	p.stream = clips[key]
	p.volume_db = volume
	p.pitch_scale = pitch
	p.finished.connect(p.queue_free)
	p.play()

