extends Node
## Sons du jeu (autoload "Sfx") : musique qui continue d'une scène à l'autre, bruitages,
## pas du joueur en boucle (marche / course). Fichiers : assets/audio/music/*.wav, assets/audio/sfx/*.wav

const MUSIC_DIR := "res://assets/audio/music/"
const SFX_DIR := "res://assets/audio/sfx/"
const POOL := 10

var music: AudioStreamPlayer
var _music_name := ""
var _pool: Array[AudioStreamPlayer] = []
var _steps: AudioStreamPlayer
var _steps_name := ""
var _cache := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # les sons des menus marchent aussi en pause
	music = AudioStreamPlayer.new()
	add_child(music)
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_steps = AudioStreamPlayer.new()
	_steps.volume_db = -6.0
	add_child(_steps)


func _stream(path: String, loop := false) -> AudioStream:
	var key := path + ("#loop" if loop else "")
	if _cache.has(key):
		return _cache[key]
	if not ResourceLoader.exists(path):
		push_warning("Son introuvable : " + path)
		return null
	var s: AudioStream = load(path)
	if loop and s is AudioStreamWAV:
		s = s.duplicate()
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	_cache[key] = s
	return s


## Musique en boucle ; ne redémarre pas si c'est déjà celle-là (on change juste le volume).
func play_music(name: String, volume_db := 0.0) -> void:
	if _music_name == name and music.playing:
		create_tween().tween_property(music, "volume_db", volume_db, 0.6)
		return
	music.stream = _stream(MUSIC_DIR + name + ".wav", true)
	music.volume_db = volume_db
	music.play()
	_music_name = name


## Baisse / remonte la musique (ex. pendant l'écran de fin).
func duck_music(volume_db: float, time := 0.4) -> void:
	create_tween().tween_property(music, "volume_db", volume_db, time)


## Bruitage ponctuel. pitch_jitter : petite variation pour éviter la répétition.
func play(name: String, volume_db := 0.0, pitch_jitter := 0.0) -> AudioStreamPlayer:
	var s := _stream(SFX_DIR + name + ".wav")
	if s == null:
		return null
	var p: AudioStreamPlayer = null
	for q in _pool:
		if not q.playing:
			p = q
			break
	if p == null:
		p = _pool[0]   # tout est occupé : on coupe le plus ancien
		_pool.push_back(_pool.pop_front())
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()
	return p


## Coupe un bruitage en cours (ex. le minuteur quand la course part).
func stop(name: String) -> void:
	var s := _stream(SFX_DIR + name + ".wav")
	for q in _pool:
		if q.playing and q.stream == s:
			q.stop()


## Pas du joueur : "walk", "run" ou "" (silence).
func set_steps(name: String) -> void:
	if get_tree().paused:
		name = ""
	if name == _steps_name:
		return
	_steps_name = name
	if name == "":
		_steps.stop()
		return
	_steps.stream = _stream(SFX_DIR + name + ".wav", true)
	_steps.play()


func _process(_d: float) -> void:
	if get_tree().paused and _steps.playing:
		set_steps("")
