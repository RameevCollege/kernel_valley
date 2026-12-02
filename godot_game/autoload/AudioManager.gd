extends Node

signal music_changed(track_name: String)
signal volume_changed(bus: String, volume_db: float)

## Audio buses
const BUS_MASTER: int = 0
const BUS_MUSIC: int = 1
const BUS_SFX: int = 2
const BUS_AMBIENT: int = 3
const BUS_UI: int = 4

## Music tracks
enum MusicTrack {
	DAY,
	NIGHT,
	BOSS,
	MENU,
	VICTORY,
	DEFEAT,
}

## Sound effects
enum SfxType {
	PLANT,
	HARVEST,
	SHOOT,
	HIT,
	ENEMY_HIT,
	ENEMY_DEATH,
	BUILD,
	DEMOLISH,
	BUY,
	SELL,
	TERMINAL_SUCCESS,
	TERMINAL_FAIL,
	ALARM,
	PULSE,
	ABILITY,
	LEVEL_UP,
	DRONE_COMPILE,
	FOOTSTEP,
	MENU_OPEN,
	MENU_CLOSE,
	ERROR,
}

## Internal state
var current_music: MusicTrack = MusicTrack.MENU
var music_tween: Tween = null
var sfx_players: Array[AudioStreamPlayer] = []
var max_sfx_players: int = 16
var music_volume_db: float = 0.0
var sfx_volume_db: float = 0.0
var master_volume_db: float = 0.0

## Procedural audio generators
var procedural_sfx: Dictionary = {}
var _event_bus = null

func _ready() -> void:
	_setup_audio_buses()
	_generate_procedural_sfx()
	_event_bus = get_node("/root/EventBus")
	play_music(MusicTrack.MENU)

func _setup_audio_buses() -> void:
	# Ensure buses exist (they're created in project settings)
	# Check if buses exist before setting volumes
	if AudioServer.get_bus_count() > BUS_MASTER:
		AudioServer.set_bus_volume_db(BUS_MASTER, master_volume_db)
	if AudioServer.get_bus_count() > BUS_MUSIC:
		AudioServer.set_bus_volume_db(BUS_MUSIC, music_volume_db)
	if AudioServer.get_bus_count() > BUS_SFX:
		AudioServer.set_bus_volume_db(BUS_SFX, sfx_volume_db)
	if AudioServer.get_bus_count() > BUS_AMBIENT:
		AudioServer.set_bus_volume_db(BUS_AMBIENT, -6.0)
	if AudioServer.get_bus_count() > BUS_UI:
		AudioServer.set_bus_volume_db(BUS_UI, 0.0)

func _generate_procedural_sfx() -> void:
	# Generate 8-bit style sound effects using AudioStreamGenerator
	# For now, create placeholder empty streams - procedural audio needs proper playback handling
	# TODO: Implement proper procedural audio with AudioStreamGeneratorPlayback
	for i in SfxType:
		procedural_sfx[i] = AudioStreamGenerator.new()
		procedural_sfx[i].mix_rate = 44100

func _create_tone(freq: float, duration: float, volume: float, wave_type: String) -> AudioStreamGenerator:
	var generator = AudioStreamGenerator.new()
	var sample_rate = 44100
	var samples = int(sample_rate * duration)
	var phase = 0.0
	var phase_inc = freq * 2.0 * PI / sample_rate
	
	var data = PackedVector2Array()
	data.resize(samples)
	
	for i in range(samples):
		var sample = 0.0
		match wave_type:
			"sine":
				sample = sin(phase)
			"square":
				sample = 1.0 if sin(phase) > 0 else -1.0
			"saw":
				sample = 2.0 * (phase / (2.0 * PI) - floor(phase / (2.0 * PI) + 0.5))
			"triangle":
				sample = 2.0 * abs(2.0 * (phase / (2.0 * PI) - floor(phase / (2.0 * PI) + 0.5))) - 1.0
		
		# Envelope
		var env = 1.0
		if i < samples * 0.01:
			env = i / (samples * 0.01)
		elif i > samples * 0.8:
			env = (samples - i) / (samples * 0.2)
		
		sample *= volume * env
		data[i] = Vector2(sample, sample)
		phase += phase_inc
	
	generator.buffer = data
	generator.mix_rate = sample_rate
	return generator

func _create_arpeggio(freqs: Array[float], note_duration: float, volume: float, wave_type: String) -> AudioStreamGenerator:
	var generator = AudioStreamGenerator.new()
	var sample_rate = 44100
	var total_duration = freqs.size() * note_duration
	var samples = int(sample_rate * total_duration)
	
	var data = PackedVector2Array()
	data.resize(samples)
	
	for i in range(samples):
		var t = i / sample_rate
		var note_idx = int(t / note_duration)
		if note_idx >= freqs.size():
			note_idx = freqs.size() - 1
		var freq = freqs[note_idx]
		var note_t = t - note_idx * note_duration
		
		var phase = freq * 2.0 * PI * note_t
		var sample = 0.0
		
		match wave_type:
			"sine":
				sample = sin(phase)
			"square":
				sample = 1.0 if sin(phase) > 0 else -1.0
			"saw":
				sample = 2.0 * (phase / (2.0 * PI) - floor(phase / (2.0 * PI) + 0.5))
		
		# Envelope per note
		var env = 1.0
		if note_t < note_duration * 0.01:
			env = note_t / (note_duration * 0.01)
		elif note_t > note_duration * 0.8:
			env = (note_duration - note_t) / (note_duration * 0.2)
		
		sample *= volume * env
		data[i] = Vector2(sample, sample)
	
	generator.buffer = data
	generator.mix_rate = sample_rate
	return generator

func _create_chord(freqs: Array[float], duration: float, volume: float) -> AudioStreamGenerator:
	var generator = AudioStreamGenerator.new()
	var sample_rate = 44100
	var samples = int(sample_rate * duration)
	
	var data = PackedVector2Array()
	data.resize(samples)
	
	for i in range(samples):
		var t = i / sample_rate
		var sample = 0.0
		
		for freq in freqs:
			var phase = freq * 2.0 * PI * t
			sample += sin(phase)
		
		sample /= freqs.size()
		
		# Envelope
		var env = 1.0
		if t < duration * 0.01:
			env = t / (duration * 0.01)
		elif t > duration * 0.8:
			env = (duration - t) / (duration * 0.2)
		
		sample *= volume * env
		data[i] = Vector2(sample, sample)
	
	generator.buffer = data
	generator.mix_rate = sample_rate
	return generator

func _create_noise_burst(duration: float, volume: float) -> AudioStreamGenerator:
	var generator = AudioStreamGenerator.new()
	var sample_rate = 44100
	var samples = int(sample_rate * duration)
	
	var data = PackedVector2Array()
	data.resize(samples)
	
	for i in range(samples):
		var t = i / sample_rate
		var sample = (randf() * 2.0 - 1.0) * volume
		
		# Envelope
		var env = 1.0
		if t < duration * 0.01:
			env = t / (duration * 0.01)
		elif t > duration * 0.1:
			env = (duration - t) / (duration * 0.9)
		
		sample *= env
		data[i] = Vector2(sample, sample)
	
	generator.buffer = data
	generator.mix_rate = sample_rate
	return generator

func _create_alarm(duration: float, volume: float) -> AudioStreamGenerator:
	var generator = AudioStreamGenerator.new()
	var sample_rate = 44100
	var samples = int(sample_rate * duration)
	
	var data = PackedVector2Array()
	data.resize(samples)
	
	for i in range(samples):
		var t = i / sample_rate
		var freq = 880.0 if sin(t * 20.0) > 0 else 440.0
		var phase = freq * 2.0 * PI * t
		var sample = sin(phase) * volume
		data[i] = Vector2(sample, sample)
	
	generator.buffer = data
	generator.mix_rate = sample_rate
	return generator

func _create_sweep(start_freq: float, end_freq: float, duration: float, volume: float) -> AudioStreamGenerator:
	var generator = AudioStreamGenerator.new()
	var sample_rate = 44100
	var samples = int(sample_rate * duration)
	
	var data = PackedVector2Array()
	data.resize(samples)
	
	for i in range(samples):
		var t = i / sample_rate
		var progress = t / duration
		var freq = lerp(start_freq, end_freq, progress)
		var phase = freq * 2.0 * PI * t
		var sample = sin(phase) * volume
		
		# Envelope
		var env = 1.0
		if t < duration * 0.01:
			env = t / (duration * 0.01)
		elif t > duration * 0.5:
			env = (duration - t) / (duration * 0.5)
		
		sample *= env
		data[i] = Vector2(sample, sample)
	
	generator.buffer = data
	generator.mix_rate = sample_rate
	return generator

func play_sfx(sfx_type: SfxType, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if not procedural_sfx.has(sfx_type):
		return
	
	# Find available player
	var player: AudioStreamPlayer = null
	for p in sfx_players:
		if not p.playing:
			player = p
			break
	
	if player == null and sfx_players.size() < max_sfx_players:
		player = AudioStreamPlayer.new()
		player.bus = "SFX"
		add_child(player)
		sfx_players.append(player)
	elif player == null:
		# Steal oldest
		player = sfx_players[0]
		for p in sfx_players:
			if p.get_playback_position() > player.get_playback_position():
				player = p
	
	player.stream = procedural_sfx[sfx_type]
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.play()

func play_music(track: MusicTrack, fade_time: float = 2.0) -> void:
	if current_music == track:
		return
	
	# For now, just generate procedural music loops
	# In production, these would be loaded from files
	var new_stream = _generate_music_loop(track)
	
	if music_tween != null and music_tween.is_running():
		music_tween.kill()
	
	var music_player = get_tree().root.find_child("MusicPlayer", true, false)
	if music_player == null:
		music_player = AudioStreamPlayer.new()
		music_player.name = "MusicPlayer"
		music_player.bus = "Music"
		music_player.autoplay = false
		get_tree().root.add_child(music_player)
	
	if fade_time > 0.0:
		# Crossfade
		var old_volume = music_player.volume_db
		music_tween = create_tween()
		music_tween.set_parallel(true)
		music_tween.tween_property(music_player, "volume_db", -80.0, fade_time * 0.5)
		music_tween.tween_callback(_switch_music.bind(music_player, new_stream, old_volume, fade_time * 0.5))
	else:
		music_player.stream = new_stream
		music_player.play()
	
	current_music = track
	_event_bus.music_changed.emit(MusicTrack.keys()[track])

func _switch_music(player: AudioStreamPlayer, new_stream: AudioStream, target_volume: float, fade_in_time: float) -> void:
	player.stream = new_stream
	player.play()
	music_tween = create_tween()
	music_tween.tween_property(player, "volume_db", target_volume, fade_in_time)

func _generate_music_loop(track: MusicTrack) -> AudioStreamGenerator:
	# Generate simple procedural music loops
	var generator = AudioStreamGenerator.new()
	var sample_rate = 44100
	var duration = 8.0  # 8 second loop
	var samples = int(sample_rate * duration)
	
	var data = PackedVector2Array()
	data.resize(samples)
	
	# Define note sequences for each track
	var sequences: Dictionary = {
		MusicTrack.DAY: {
			"tempo": 120,
			"notes": [
				[523, 0.5], [587, 0.5], [659, 0.5], [698, 0.5],  # C D E F
				[784, 0.5], [698, 0.5], [659, 0.5], [587, 0.5],  # G F E D
			],
			"bass": [131, 131, 147, 147, 165, 165, 175, 175],
		},
		MusicTrack.NIGHT: {
			"tempo": 90,
			"notes": [
				[330, 1.0], [294, 1.0], [262, 1.0], [247, 1.0],  # E D C B
			],
			"bass": [82, 82, 73, 73, 65, 65, 62, 62],
		},
		MusicTrack.BOSS: {
			"tempo": 160,
			"notes": [
				[440, 0.25], [466, 0.25], [494, 0.25], [523, 0.25],
				[587, 0.25], [622, 0.25], [659, 0.25], [698, 0.25],
			],
			"bass": [110, 110, 117, 117, 123, 123, 131, 131],
		},
		MusicTrack.MENU: {
			"tempo": 100,
			"notes": [
				[392, 0.5], [523, 0.5], [659, 0.5], [784, 1.0],
			],
			"bass": [98, 131, 165, 196],
		},
		MusicTrack.VICTORY: {
			"tempo": 140,
			"notes": [
				[523, 0.25], [659, 0.25], [784, 0.25], [1047, 0.25],
				[1047, 0.5], [784, 0.5],
			],
			"bass": [131, 131, 165, 165, 196, 196],
		},
		MusicTrack.DEFEAT: {
			"tempo": 60,
			"notes": [
				[330, 1.0], [294, 1.0], [262, 2.0],
			],
			"bass": [82, 73, 65],
		},
	}
	
	var seq = sequences.get(track, sequences[MusicTrack.DAY])
	var beat_duration = 60.0 / seq["tempo"]
	var notes = seq["notes"]
	var bass_notes = seq["bass"]
	
	for i in range(samples):
		var t = i / sample_rate
		var sample = 0.0
		
		# Melody
		var note_time = fmod(t, beat_duration * notes.size())
		var note_idx = int(note_time / beat_duration)
		if note_idx < notes.size():
			var freq = notes[note_idx][0]
			var note_dur = notes[note_idx][1] * beat_duration
			var note_t = fmod(note_time, beat_duration)
			if note_t < note_dur:
				var phase = freq * 2.0 * PI * note_t
				sample += sin(phase) * 0.15
			
			# Add harmonics for richness
			if note_t < note_dur:
				var phase2 = freq * 2.0 * 2.0 * PI * note_t
				sample += sin(phase2) * 0.05
		
		# Bass
		var bass_idx = int(fmod(t, beat_duration * bass_notes.size()) / beat_duration)
		if bass_idx < bass_notes.size():
			var freq = bass_notes[bass_idx]
			var phase = freq * 2.0 * PI * t
			sample += sin(phase) * 0.1
		
		# Drums - simple kick on beat 1 and 3
		var beat_pos = fmod(t, beat_duration * 4)
		if beat_pos < 0.05:
			sample += (randf() * 2.0 - 1.0) * 0.3 * (1.0 - beat_pos / 0.05)
		elif abs(beat_pos - beat_duration * 2) < 0.05:
			sample += (randf() * 2.0 - 1.0) * 0.2 * (1.0 - abs(beat_pos - beat_duration * 2) / 0.05)
		
		# Hi-hat on off-beats
		var off_beat = fmod(t + beat_duration * 0.5, beat_duration)
		if off_beat < 0.01:
			sample += (randf() * 2.0 - 1.0) * 0.1
		
		data[i] = Vector2(clamp(sample, -1.0, 1.0), clamp(sample, -1.0, 1.0))
	
	generator.buffer = data
	generator.mix_rate = sample_rate
	generator.loop = true
	return generator

func set_master_volume(db: float) -> void:
	master_volume_db = clamp(db, -80.0, 24.0)
	AudioServer.set_bus_volume_db(BUS_MASTER, master_volume_db)
	_event_bus.volume_changed.emit("master", master_volume_db)

func set_music_volume(db: float) -> void:
	music_volume_db = clamp(db, -80.0, 24.0)
	AudioServer.set_bus_volume_db(BUS_MUSIC, music_volume_db)
	_event_bus.volume_changed.emit("music", music_volume_db)

func set_sfx_volume(db: float) -> void:
	sfx_volume_db = clamp(db, -80.0, 24.0)
	AudioServer.set_bus_volume_db(BUS_SFX, sfx_volume_db)
	_event_bus.volume_changed.emit("sfx", sfx_volume_db)

func get_master_volume() -> float:
	return master_volume_db

func get_music_volume() -> float:
	return music_volume_db

func get_sfx_volume() -> float:
	return sfx_volume_db

func stop_music(fade_time: float = 1.0) -> void:
	var music_player = get_tree().root.find_child("MusicPlayer", true, false)
	if music_player and music_player.playing:
		if fade_time > 0.0:
			var tween = create_tween()
			tween.tween_property(music_player, "volume_db", -80.0, fade_time)
			tween.tween_callback(music_player.stop.bind())
		else:
			music_player.stop()