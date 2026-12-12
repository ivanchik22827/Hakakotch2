extends Node3D

signal finished
@export var sound_enabled := false
const Audio = preload("res://characters/interrogation/game/audio_bank.gd")
@onready var hud = $HUD
@onready var post = $Post
var play_time := 0.0
const DEBUG_POINT := &"interrogation_debug_point"
@export_enum("Intro", "Questions", "Retort", "Finale", "Shot") var debug_start := 0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.set_combat_visible(false)
	$Interrogation.level = self
	hud.spoken.connect($Interrogation.cue)
	if OS.is_debug_build() and get_tree().has_meta(DEBUG_POINT):
		debug_start = get_tree().get_meta(DEBUG_POINT)
		get_tree().remove_meta(DEBUG_POINT)
	await $Interrogation.run(debug_start if OS.is_debug_build() else 0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	finished.emit()

func _process(delta: float) -> void:
	play_time += delta

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and $Interrogation.running:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo:
		var points := {KEY_F1: 4, KEY_F2: 1, KEY_F3: 2, KEY_F4: 3, KEY_F5: 0}
		if OS.is_debug_build() and get_tree().current_scene == self and points.has(event.physical_keycode):
			get_viewport().set_input_as_handled()
			get_tree().set_meta(DEBUG_POINT, points[event.physical_keycode])
			get_tree().reload_current_scene.call_deferred()

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func sound(id: String) -> AudioStream:
	return Audio.get_sound(id)

func play_loop_2d(id: String, volume: float) -> AudioStreamPlayer:
	var audio := AudioStreamPlayer.new()
	if sound_enabled:
		audio.stream = sound(id)
	audio.volume_db = volume
	$Sfx.add_child(audio)
	if sound_enabled:
		audio.play()
	return audio

func play_2d(id: String, volume: float) -> void:
	if not sound_enabled:
		return
	var audio := play_loop_2d(id, volume)
	audio.finished.connect(audio.queue_free)

func fire_final_shot() -> void:
	play_2d("pistol_final", 4.0)

func silence_all() -> void:
	for audio in $Sfx.get_children():
		audio.stop()
