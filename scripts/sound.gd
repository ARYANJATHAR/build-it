extends Node

var piece_player: AudioStreamPlayer
var repair_player: AudioStreamPlayer
var upgrade_player: AudioStreamPlayer
var ambient: AudioStreamPlayer
var random := RandomNumberGenerator.new()
var enabled := DisplayServer.get_name() != "headless"


func build() -> void:
	piece_player = _player(preload("res://assets/audio/piece.wav"), -11.0, 4)
	repair_player = _player(preload("res://assets/audio/repair.wav"), -9.0)
	upgrade_player = _player(preload("res://assets/audio/upgrade.wav"), -8.0)
	var wind: AudioStreamWAV = preload("res://assets/audio/wind.wav").duplicate()
	wind.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wind.loop_end = wind.mix_rate * 8
	ambient = _player(wind, -15.0)
	if enabled:
		ambient.play()


func stop() -> void:
	for audio in [piece_player, repair_player, upgrade_player, ambient]:
		audio.stop()


func place_piece() -> void:
	if enabled:
		piece_player.pitch_scale = random.randf_range(0.91, 1.20)
		piece_player.play()


func restore_site() -> void:
	if enabled:
		repair_player.play()


func install_coil() -> void:
	if enabled:
		upgrade_player.play()


func _player(stream: AudioStream, volume: float, polyphony := 1) -> AudioStreamPlayer:
	var audio := AudioStreamPlayer.new()
	audio.stream = stream
	audio.volume_db = volume
	audio.max_polyphony = polyphony
	add_child(audio)
	return audio
