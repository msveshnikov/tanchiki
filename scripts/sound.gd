extends Node

var music: AudioStreamPlayer
var engine: AudioStreamPlayer
var clips = {}
var muted = false
var songs = true

var playlist=[]
var in_lobby=true
var index=-1
var duck=0.

func setup():
	if not OS.has_feature("web"):
		AudioServer.add_bus_effect(0,AudioEffectLimiter.new())
	for i in [1,2]: playlist.append(load("res://assets/audio/thunder%d.mp3"%i))
	if OS.has_feature("windows"):
		var folder=OS.get_executable_path().get_base_dir().path_join("music")
		var folders=["res://music"] if OS.has_feature("editor") else [folder]
		if folder.replace("\\","/").ends_with("/tanks/build/windows/music"):
			folders.append(folder.get_base_dir().get_base_dir().get_base_dir().path_join("music"))
		for path in folders:
			if not DirAccess.dir_exists_absolute(path): continue
			for file in DirAccess.get_files_at(path):
				if file.get_extension().to_lower()=="mp3":
					var song=AudioStreamMP3.load_from_file(path.path_join(file))
					if song: playlist.push_front(song)
	for key in ["drive","shot0","shot1","shot2","distant","burst","break","hit","select","won","lost"]:
		clips[key] = load("res://assets/audio/"+key+".wav")
	var motor=clips.drive
	motor.loop_mode=AudioStreamWAV.LOOP_FORWARD
	motor.loop_end=roundi(motor.get_length()*motor.mix_rate)
	engine=AudioStreamPlayer.new()
	add_child(engine)
	engine.stream=motor
	engine.volume_db=-60.
	engine.play()
	music=AudioStreamPlayer.new()
	add_child(music)
	music.finished.connect(on_track_end)

func play_track(track):
	music.stream=track
	music.volume_db=-30. if songs else -80.
	music.play()

func on_track_end():
	if in_lobby: music.play()
	else: next_song()

func next_song():
	in_lobby=false
	index=(index+1)%playlist.size()
	play_track(playlist[index])

func lobby():
	in_lobby=true
	duck=0.
	if music.stream!=playlist.back() or not music.playing:
		play_track(playlist.back())

func update(active, speed):
	var dt=get_process_delta_time()
	duck=maxf(0.,duck-dt*13.)
	var vol=(-14.5-duck if active else -13. if in_lobby else -23.)
	music.volume_db=move_toward(music.volume_db,vol,dt*(72 if music.volume_db>vol else 24)) if songs else -80.
	engine.volume_db = (-26+speed*8 if active else -80) if not muted else -80
	engine.pitch_scale = .68+speed*.76

func play(key, volume=-8.0, pitch=1.0, pan=0.0):
	if muted or volume < -34 or (get_child_count()>26 and volume<-8): return
	var p = AudioStreamPlayer2D.new()
	add_child(p)
	p.position = get_viewport().get_visible_rect().size*.5 + Vector2(pan*570,0)
	p.max_distance = 3000
	p.stream = clips[key]
	p.volume_db = volume
	p.pitch_scale = pitch
	p.finished.connect(p.queue_free)
	p.play()

