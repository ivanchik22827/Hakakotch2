extends Node3D

signal finished

## Готовый сюжет вместо праздничной заставки. Сюда можно положить ролик .ogv со звуком.
@export var report_clip: VideoStream
## Слайды для репортажа без видео. Пустой список включает встроенную заставку.
@export var frames: Array[Texture2D] = []
@export_range(10.0, 80.0) var letters_per_second := 40.0
@export_range(0.5, 60.0) var frame_seconds := 4.0

const GESTURE := preload("res://chapters/outro/репортеры/Cheering While Sitting.fbx")
const BLEND_SECONDS := 1.0
const TALK_SPEED := [0.85, 0.75]
const DIALOGUE := [
	["Ведущая", "Добрый день! Сегодня 12 декабря 20YX года. В эфире городские новости."],
	["Ведущий", "Сегодня исполняется двадцать лет со дня основания культурно-социального института «ОНА»."],
	["Ведущая", "Общество наследия и антропологии отмечает юбилей вместе со всей страной."],
	["Ведущий", "В этом году праздничная программа посвящена белорусским женщинам и их роли в истории нашей страны."],
	["Ведущая", "Просвещение, защита Отечества, освоение космоса…"],
	["Ведущий", "И тысячи других историй, которые ещё предстоит рассказать."],
	["Ведущая", "Наши корреспонденты уже побывали в разных уголках Беларуси."],
	["Ведущая", "Переходим к сегодняшнему репортажу."],
	["Ведущий", "Са святам, Беларусь!"],
]

@onready var caption: Panel = $Broadcast/Caption
@onready var on_air := $Broadcast/OnAir
@onready var bed: AudioStreamPlayer = $Studio/Bed
@onready var line: Label = $Broadcast/Caption/Line
var line_index := -1
var typing_time := 0.0
var read_left := 0.0
var finale_time := -1.0
var pause_host := -1
var pause_left := 0.0
var resume_at := 0.0
@onready var players: Array[AnimationPlayer] = [$Studio/Anchor/AnimationPlayer, $Studio/CoAnchor/AnimationPlayer]
@onready var skeleton: Skeleton3D = $Studio/Anchor/Skeleton3D
@onready var head := skeleton.find_bone("mixamorig_Head")
@onready var camera_pitch: float = $Studio/Camera.rotation.x
var started := false
var elapsed := 0.0


const SND_TYPE_BROADCAST := preload("res://chapters/intro/sounds/686797__newlocknew__comtelm_data-read-out-with-on-screen-text-6artificial_em.mp3")
var typing_sound := AudioStreamPlayer.new()


func _ready() -> void:
	add_child(typing_sound)
	typing_sound.stream = SND_TYPE_BROADCAST
	typing_sound.volume_db = -9.0
	typing_sound.finished.connect(typing_sound.play)
	set_process(false)
	_prepare_print_filter()
	on_air.studio_covered.connect(_close_studio)
	on_air.resized.connect(_fit_broadcast)
	get_window().size_changed.connect(_fit_broadcast)
	_fit_broadcast()
	caption.get_node("Action").pressed.connect(advance)
	if get_tree().current_scene == self:
		start_studio()
		play_report()


func _prepare_print_filter() -> void:
	# Keep individual letters intact under the TV glass only during the ASCII insert.
	var screen: ColorRect = $Broadcast/Frame
	var film: ColorRect = $Broadcast/OnAir/Film
	var original := screen.material
	var print_filter := original.duplicate() as ShaderMaterial
	print_filter.set_shader_parameter("chroma_shift", 0.00026)
	print_filter.set_shader_parameter("grille_strength", 0.23)
	film.visibility_changed.connect(func() -> void:
		screen.material = print_filter if film.is_visible_in_tree() else original
	)


func _fit_broadcast() -> void:
	# FullReport fills the window by cropping the 16:9 TV image on the longer axis.
	var screen := get_window().get_visible_rect().size
	var feed: Vector2 = on_air.size
	if minf(feed.x, feed.y) <= 0.0 or minf(screen.x, screen.y) <= 0.0:
		return
	var visible_area := screen / maxf(screen.x / feed.x, screen.y / feed.y)
	$Broadcast/StationMarks.size = visible_area
	$Broadcast/StationMarks.position = (feed - visible_area) * 0.5
	on_air.fit_to(visible_area)


func _mirror_talk(source: Animation) -> Animation:
	var clip: Animation = source.duplicate()
	for track in clip.get_track_count():
		var path := String(clip.track_get_path(track))
		if "Left" in path:
			clip.track_set_path(track, NodePath(path.replace("Left", "Right")))
		elif "Right" in path:
			clip.track_set_path(track, NodePath(path.replace("Right", "Left")))
		# Reflect across the presenter's local YZ plane.
		for key in clip.track_get_key_count(track):
			match clip.track_get_type(track):
				Animation.TYPE_ROTATION_3D:
					var q: Quaternion = clip.track_get_key_value(track, key)
					clip.track_set_key_value(track, key, Quaternion(q.x, -q.y, -q.z, q.w))
				Animation.TYPE_POSITION_3D:
					var v: Vector3 = clip.track_get_key_value(track, key)
					clip.track_set_key_value(track, key, Vector3(-v.x, v.y, v.z))
	return clip


func start_studio() -> void:
	if players[0].has_animation_library("news"):
		return
	var gesture := GESTURE.instantiate()
	var library := AnimationLibrary.new()
	var talk: Animation = players[0].get_animation("mixamo_com").duplicate()
	talk.loop_mode = Animation.LOOP_LINEAR
	library.add_animation("talk", talk)
	library.add_animation("talk_mirrored", _mirror_talk(library.get_animation("talk")))
	var idle: Animation = players[1].get_animation("mixamo_com").duplicate()
	idle.loop_mode = Animation.LOOP_LINEAR
	library.add_animation("idle", idle)
	library.add_animation("raise", gesture.get_node("AnimationPlayer").get_animation("mixamo_com"))
	gesture.free()
	for player in players:
		player.add_animation_library("news", library)
		player.play("news/idle")
	players[1].seek(1.7, true)
	players[0].mixer_applied.connect(_face_camera)
	$Studio.hide()
	on_air.stand_by()
	set_process(true)


func _close_studio() -> void:
	$Studio.hide()
	$Studio.process_mode = Node.PROCESS_MODE_DISABLED


func _face_camera() -> void:
	var weight := smoothstep(0.0, 1.0, finale_time)
	if weight <= 0.0:
		return
	var pose := skeleton.get_bone_global_pose(head)
	var direction := skeleton.to_local($Studio/Camera.global_position) - pose.origin
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(head))
	var target := parent.basis.inverse() * Basis.looking_at(-direction, Vector3.UP)
	var rotation := skeleton.get_bone_pose_rotation(head)
	skeleton.set_bone_pose_rotation(head, rotation.slerp(target.get_rotation_quaternion(), weight))


func _process(delta: float) -> void:
	elapsed += delta
	var seconds := int(elapsed)
	$Broadcast/StationMarks/Timecode.text = "%02d:%02d:%02d" % [seconds / 3600, seconds / 60 % 60, seconds % 60]
	if not caption.visible:
		return
	if pause_host >= 0:
		pause_left -= delta
		if pause_left <= 0.0:
			_talk(pause_host, resume_at)
			pause_host = -1
	if finale_time >= 0.0:
		finale_time += delta
		$Studio/Camera.rotation.x = camera_pitch + deg_to_rad(3.5) * smoothstep(0.0, 0.77, finale_time)
	# Follow the presenters, including when a player advances ahead of the scheduled cut.
	if bed.playing:
		bed.volume_linear = minf(bed.volume_linear + delta * 1.5, 1.0 - smoothstep(0.1, 2.6, finale_time))
	if line.visible_ratio < 1.0:
		typing_time += delta
		line.visible_ratio = minf(1.0, typing_time * letters_per_second / line.text.length())
		if line.visible_ratio >= 1.0:
			typing_sound.stop()
	else:
		read_left -= delta
		if read_left <= 0.0:
			advance()


func _talk(host: int, offset: float) -> void:
	var clip := "news/talk" if host == 0 else "news/talk_mirrored"
	var player := players[host]
	player.play(clip, BLEND_SECONDS, TALK_SPEED[host])
	player.seek(fmod(offset, player.current_animation_length))


func _show_line() -> void:
	var entry: Array = DIALOGUE[line_index]
	caption.get_node("Speaker").text = entry[0]
	line.text = entry[1]
	caption.get_node("Action").text = Game.next_label("Далее")
	line.visible_ratio = 0.0
	typing_time = 0.0
	typing_sound.play()
	# Отсчёт идёт после печати.
	read_left = Game.read_time(line.text) - line.text.length() / letters_per_second
	if line_index == 0:
		_talk(0, 0.0)
		_talk(1, 22.0)
	elif line_index == DIALOGUE.size() - 1:
		pause_host = -1
		finale_time = 0.0
		players[0].play("news/idle", BLEND_SECONDS)
		players[1].play("news/raise", BLEND_SECONDS)
	elif line_index in [2, 3] and pause_host < 0:
		pause_host = 1 if line_index == 2 else 0
		resume_at = players[pause_host].current_animation_position + TALK_SPEED[pause_host]
		pause_left = 2.0
		players[pause_host].play("news/idle", BLEND_SECONDS)


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().current_scene != self or not started:
		return
	if event.is_action_pressed("ui_accept") or Game.is_next(event):
		get_viewport().set_input_as_handled()
		advance()


func play_report(hud: CanvasLayer = null) -> void:
	if started:
		return
	started = true
	# Keep the dialogue at native UI resolution, above the TV image.
	if hud:
		caption.reparent(hud, false)
	$Studio.show()
	on_air.opening()
	await on_air.finished
	if DisplayServer.get_name() != "headless":
		bed.volume_linear = 0.0
		bed.play()
	caption.show()
	line_index = 0
	_show_line()


func advance() -> void:
	if on_air.playing:
		on_air.skip()
		return
	if not caption.visible:
		return
	if line.visible_ratio < 1.0:
		line.visible_ratio = 1.0
		typing_sound.stop()
		return
	line_index += 1
	if line_index < DIALOGUE.size():
		_show_line()
		return
	caption.hide()
	bed.stop()
	if report_clip or frames.is_empty():
		on_air.story(report_clip)
		await on_air.finished
		finished.emit()
		return
	var photo: TextureRect = $Broadcast/Photo
	for frame in frames:
		if frame == null:
			continue
		photo.texture = frame
		photo.pivot_offset = photo.size * 0.5
		photo.scale = Vector2.ONE
		if not photo.visible:
			photo.modulate.a = 0.0
			photo.show()
			await create_tween().tween_property(photo, "modulate:a", 1.0, 0.35).finished
			_close_studio()
		await create_tween().tween_property(photo, "scale", Vector2.ONE * 1.045, frame_seconds).finished
	finished.emit()


func _exit_tree() -> void:
	typing_sound.stop()
	typing_sound.stream = null
