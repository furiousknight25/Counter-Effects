extends Node

const MUSIC_BUS_NAME := "Music"
const AMBIENCE_BUS_NAME := "Ambience"
const PLAYLIST_DIR := "res://assets/Music/playlist"
const MUSIC_ROOT_DIR := "res://assets/Music"
const FALLBACK_TRACK_PATH := "res://assets/Music/INurMIND.chop.wav"
const AMBIENCE_CANDIDATE_PATHS := [
	"res://assets/theartmarket/marketambience.ogg",
	"res://assets/Music/marketambience.ogg",
	"res://assets/sfx/marketambience.ogg",
	"res://assets/marketambience.ogg",
]

const OPEN_LPF_HZ: float = 20000.0
const SHOP_LPF_HZ: float = 600.0
const SHOP_MUSIC_DB: float = -12.0
const SHOP_AMBIENCE_DB: float = 10.0
const LEGACY_IGNORE_PREFIXES := ["inurmind.", "inurshop.", "glob."]

@export var playlist: Array[AudioStream] = []

@onready var battle_player: AudioStreamPlayer = get_node_or_null("BattleMusicPlayer") as AudioStreamPlayer
@onready var ambience_player: AudioStreamPlayer = get_node_or_null("MarketAmbiencePlayer") as AudioStreamPlayer

var _music_bus_idx: int = -1
var _ambience_bus_idx: int = -1
var _lpf_effect: AudioEffectLowPassFilter = null
var _lpf_cutoff_hz: float = OPEN_LPF_HZ
var _shop_tween: Tween = null
var _battle_should_play: bool = false
var _in_shop: bool = false
var _current_track_index: int = 0
var _resolved_playlist: Array[AudioStream] = []


func _ready() -> void:
	_ensure_audio_buses()
	_ensure_players()
	_rebuild_playlist()
	_load_ambience_stream()
	_apply_lpf_cutoff(OPEN_LPF_HZ)


func _ensure_audio_buses() -> void:
	_music_bus_idx = AudioServer.get_bus_index(MUSIC_BUS_NAME)
	if _music_bus_idx < 0:
		_music_bus_idx = AudioServer.bus_count
		AudioServer.add_bus(_music_bus_idx)
		AudioServer.set_bus_name(_music_bus_idx, MUSIC_BUS_NAME)
		AudioServer.set_bus_send(_music_bus_idx, "Master")

	_lpf_effect = null
	for i in range(AudioServer.get_bus_effect_count(_music_bus_idx)):
		var fx := AudioServer.get_bus_effect(_music_bus_idx, i)
		if fx is AudioEffectLowPassFilter:
			_lpf_effect = fx as AudioEffectLowPassFilter
			break
	if _lpf_effect == null:
		_lpf_effect = AudioEffectLowPassFilter.new()
		_lpf_effect.cutoff_hz = OPEN_LPF_HZ
		_lpf_effect.resonance = 0.5
		AudioServer.add_bus_effect(_music_bus_idx, _lpf_effect, 0)

	_ambience_bus_idx = AudioServer.get_bus_index(AMBIENCE_BUS_NAME)
	if _ambience_bus_idx < 0:
		_ambience_bus_idx = AudioServer.bus_count
		AudioServer.add_bus(_ambience_bus_idx)
		AudioServer.set_bus_name(_ambience_bus_idx, AMBIENCE_BUS_NAME)
		AudioServer.set_bus_send(_ambience_bus_idx, "Master")


func _ensure_players() -> void:
	if battle_player == null:
		battle_player = AudioStreamPlayer.new()
		battle_player.name = "BattleMusicPlayer"
		add_child(battle_player)
	battle_player.bus = MUSIC_BUS_NAME
	if not battle_player.finished.is_connected(_on_battle_player_finished):
		battle_player.finished.connect(_on_battle_player_finished)

	if ambience_player == null:
		ambience_player = AudioStreamPlayer.new()
		ambience_player.name = "MarketAmbiencePlayer"
		add_child(ambience_player)
	ambience_player.bus = AMBIENCE_BUS_NAME
	ambience_player.volume_db = -80.0
	if not ambience_player.finished.is_connected(_on_ambience_player_finished):
		ambience_player.finished.connect(_on_ambience_player_finished)


func _rebuild_playlist() -> void:
	_resolved_playlist.clear()
	for s in playlist:
		if s != null:
			_resolved_playlist.append(s)

	if _resolved_playlist.is_empty():
		_scan_dir_into_playlist(PLAYLIST_DIR, false)
	if _resolved_playlist.is_empty():
		_scan_dir_into_playlist(MUSIC_ROOT_DIR, true)
	if _resolved_playlist.is_empty() and ResourceLoader.exists(FALLBACK_TRACK_PATH):
		var fallback := load(FALLBACK_TRACK_PATH) as AudioStream
		if fallback != null:
			_resolved_playlist.append(fallback)


func _scan_dir_into_playlist(dir_path: String, filter_legacy_root: bool) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	var da := DirAccess.open(dir_path)
	if da == null:
		return
	var files: Array[String] = []
	da.list_dir_begin()
	while true:
		var fname := da.get_next()
		if fname == "":
			break
		if da.current_is_dir() or fname.begins_with("."):
			continue
		var lower := fname.to_lower()
		if not (lower.ends_with(".ogg") or lower.ends_with(".mp3") or lower.ends_with(".wav")):
			continue
		if filter_legacy_root:
			if lower == "cselect.mp3" or lower == "marketambience.ogg":
				continue
			var skip := false
			for pref in LEGACY_IGNORE_PREFIXES:
				if lower.begins_with(pref):
					skip = true
					break
			if skip:
				continue
		files.append(fname)
	da.list_dir_end()
	files.sort()
	for fname in files:
		var full := "%s/%s" % [dir_path, fname]
		if ResourceLoader.exists(full):
			var stream := load(full) as AudioStream
			if stream != null:
				_resolved_playlist.append(stream)


func _load_ambience_stream() -> void:
	if ambience_player == null:
		return
	for p in AMBIENCE_CANDIDATE_PATHS:
		if ResourceLoader.exists(p):
			var stream := load(p) as AudioStream
			if stream != null:
				ambience_player.stream = stream
				return


func _on_battle_player_finished() -> void:
	if _battle_should_play and battle_player != null and battle_player.stream != null:
		battle_player.play()


func _on_ambience_player_finished() -> void:
	if _in_shop and ambience_player != null and ambience_player.stream != null:
		ambience_player.play()


func _apply_lpf_cutoff(hz: float) -> void:
	_lpf_cutoff_hz = clampf(hz, 120.0, 20500.0)
	if _lpf_effect != null:
		_lpf_effect.cutoff_hz = _lpf_cutoff_hz


func get_lpf_cutoff_hz() -> float:
	return _lpf_effect.cutoff_hz if _lpf_effect != null else _lpf_cutoff_hz


## Starts the single looped battle track on first ball hit (does not restart between rounds).
func start_battle_music() -> void:
	_ensure_audio_buses()
	_ensure_players()
	if _resolved_playlist.is_empty():
		_rebuild_playlist()
	_battle_should_play = true
	if _resolved_playlist.is_empty():
		return
	var idx := clampi(_current_track_index, 0, _resolved_playlist.size() - 1)
	var track := _resolved_playlist[idx]
	if battle_player.stream != track:
		battle_player.stream = track
	if not battle_player.playing:
		battle_player.volume_db = SHOP_MUSIC_DB if _in_shop else 0.0
		battle_player.play()


func select_track(index: int, restart_if_playing: bool = true) -> void:
	if _resolved_playlist.is_empty():
		_rebuild_playlist()
	if _resolved_playlist.is_empty():
		return
	_current_track_index = posmod(index, _resolved_playlist.size())
	if battle_player != null:
		battle_player.stream = _resolved_playlist[_current_track_index]
		if _battle_should_play and restart_if_playing:
			battle_player.play()


func next_track() -> void:
	select_track(_current_track_index + 1, true)


## Sweeps low-pass filter down, ducks battle track, and fades in marketambience.ogg in Shop.
func enter_shop(duration_sec: float = 0.8) -> void:
	_ensure_audio_buses()
	_ensure_players()
	_in_shop = true
	if ambience_player != null and ambience_player.stream == null:
		_load_ambience_stream()
	if _shop_tween != null and _shop_tween.is_valid():
		_shop_tween.kill()
		_shop_tween = null

	if ambience_player != null and ambience_player.stream != null:
		ambience_player.volume_db = -30.0
		if not ambience_player.playing:
			ambience_player.play()

	var dur := maxf(0.05, duration_sec)
	if not is_inside_tree():
		_apply_lpf_cutoff(SHOP_LPF_HZ)
		if battle_player != null:
			battle_player.volume_db = SHOP_MUSIC_DB
		if ambience_player != null and ambience_player.stream != null:
			ambience_player.volume_db = SHOP_AMBIENCE_DB
		return

	_shop_tween = create_tween()
	_shop_tween.set_parallel(true)
	_shop_tween.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_shop_tween.tween_method(_apply_lpf_cutoff, _lpf_cutoff_hz, SHOP_LPF_HZ, dur)
	if battle_player != null:
		_shop_tween.tween_property(battle_player, "volume_db", SHOP_MUSIC_DB, dur)
	if ambience_player != null and ambience_player.stream != null:
		_shop_tween.tween_property(ambience_player, "volume_db", SHOP_AMBIENCE_DB, dur)


## Sweeps low-pass filter back open and fades out marketambience.ogg on leaving Shop.
func exit_shop(duration_sec: float = 0.8) -> void:
	_ensure_audio_buses()
	_in_shop = false
	if _shop_tween != null and _shop_tween.is_valid():
		_shop_tween.kill()
		_shop_tween = null

	var dur := maxf(0.05, duration_sec)
	if not is_inside_tree():
		_apply_lpf_cutoff(OPEN_LPF_HZ)
		if battle_player != null:
			battle_player.volume_db = 0.0
		if ambience_player != null:
			ambience_player.stop()
			ambience_player.volume_db = -80.0
		return

	_shop_tween = create_tween()
	_shop_tween.set_parallel(true)
	_shop_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shop_tween.tween_method(_apply_lpf_cutoff, _lpf_cutoff_hz, OPEN_LPF_HZ, dur)
	if battle_player != null:
		_shop_tween.tween_property(battle_player, "volume_db", 0.0, dur)
	if ambience_player != null and ambience_player.playing:
		_shop_tween.tween_property(ambience_player, "volume_db", -40.0, dur)
		_shop_tween.chain().tween_callback(func():
			if not _in_shop and is_instance_valid(ambience_player):
				ambience_player.stop()
		)


func stop_music() -> void:
	_battle_should_play = false
	_in_shop = false
	if _shop_tween != null and _shop_tween.is_valid():
		_shop_tween.kill()
		_shop_tween = null
	if battle_player != null:
		battle_player.stop()
		battle_player.volume_db = 0.0
	if ambience_player != null:
		ambience_player.stop()
		ambience_player.volume_db = -80.0
	_apply_lpf_cutoff(OPEN_LPF_HZ)


func stop() -> void:
	stop_music()


func the_beg() -> void:
	start_battle_music()
