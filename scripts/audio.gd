extends Node
# Audio — 효과음 재생 풀 + 배경 음악 (자동 로드 Audio)
# 선행 프로젝트 fraction-gems/scripts/audio.gd 패턴을 재사용했다.
# 브라우저 자동재생 정책: 첫 입력(클릭·탭·키) 때 배경 음악을 시작한다.

var num_players: int = 10
var bus: StringName = &"SFX"
var available: Array = []
var queue: Array = []
var active_sounds: Dictionary = {}
var _music_player: AudioStreamPlayer = null
var _music_started: bool = false
var _stream_cache: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(&"SFX")
	_ensure_bus(&"Music")
	for i in range(num_players):
		var p := AudioStreamPlayer.new()
		add_child(p)
		available.append(p)
		p.volume_db = -10.0
		p.bus = bus
		p.finished.connect(_on_stream_finished.bind(p))
	_setup_music()

func _ensure_bus(bus_name: StringName) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, &"Master")

func _setup_music() -> void:
	var path := "res://sounds/spire_theme.mp3"
	if not ResourceLoader.exists(path):
		return
	var stream: Resource = load(path)
	if stream == null:
		return
	if "loop" in stream:
		stream.set("loop", true)
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "SpireMusic"
	_music_player.bus = &"Music"
	_music_player.volume_db = -8.0
	_music_player.stream = stream
	add_child(_music_player)

func _input(event: InputEvent) -> void:
	if _music_started or _music_player == null:
		return
	var pressed := false
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		pressed = true
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		pressed = true
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		pressed = true
	if pressed:
		_music_started = true
		_music_player.play()

func _on_stream_finished(player: AudioStreamPlayer) -> void:
	for path in active_sounds.keys():
		var players: Array = active_sounds[path]
		if players.has(player):
			players.erase(player)
			if players.is_empty():
				active_sounds.erase(path)
			break
	available.append(player)

func _is_in_queue(sound_path: String) -> bool:
	for item in queue:
		if str((item as Dictionary).get("path", "")) == sound_path:
			return true
	return false

func play(sound_path: String, allow_overlap: bool = false, pitch: float = 1.0, volume: float = 0.8) -> void:
	if allow_overlap:
		queue.append({"path": sound_path, "overlap": true, "pitch": pitch, "volume": volume})
	else:
		if not active_sounds.has(sound_path) and not _is_in_queue(sound_path):
			queue.append({"path": sound_path, "overlap": false, "pitch": pitch, "volume": volume})

func _process(_delta: float) -> void:
	while not queue.is_empty() and not available.is_empty():
		var data: Dictionary = queue.pop_front()
		var sound_path: String = str(data.get("path", ""))
		var player: AudioStreamPlayer = available.pop_front()
		if not ResourceLoader.exists(sound_path):
			available.append(player)
			continue
		if not _stream_cache.has(sound_path):
			_stream_cache[sound_path] = load(sound_path)
		var stream: Variant = _stream_cache.get(sound_path, null)
		if stream == null or not (stream is AudioStream):
			available.append(player)
			continue
		if not bool(data.get("overlap", false)):
			if not active_sounds.has(sound_path):
				active_sounds[sound_path] = []
			(active_sounds[sound_path] as Array).append(player)
		player.stream = stream as AudioStream
		player.pitch_scale = float(data.get("pitch", 1.0))
		player.volume_db = linear_to_db(float(data.get("volume", 0.8)))
		player.play()

func linear_to_db(linear: float) -> float:
	if linear > 0.0:
		return 20.0 * log(linear) / log(10.0)
	return -80.0
