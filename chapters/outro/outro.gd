extends Node3D

const DOCTOR_POSES := {
	"first": preload("res://Artemiy/Doctor/animations/Male Standing Pose.fbx"),
	"second": preload("res://Artemiy/Doctor/animations/Male Standing Pose (1).fbx"),
	"third": preload("res://Artemiy/Doctor/animations/Male Standing Pose (2).fbx"),
	"fourth": preload("res://Artemiy/Doctor/animations/Male Locomotion Pose.fbx"),
}

@export_enum("first", "second", "third", "fourth") var initial_pose := "first"

const LOOK_LIMIT := PI / 120.0

@onready var camera: Camera3D = $Patient/Camera
@onready var resting_basis := camera.basis
var look_offset := Vector2.ZERO
var breathing_time := 0.0


const LINES := [
	["Доктор К.", "Слышишь меня? С возвращением."],
	["Она", "Доктор?.. Вы так постарели."],
	["Доктор К.", "А ты — ни капли."],
	["Она", "Сколько меня не было?"],
	["Доктор К.", "Не спеши. Дай мне хоть минуту порадоваться, что ты здесь."],
	["Она", "Подождите… У меня опять темнеет в глазах."],
	["Доктор К.", "Посиди пока на кушетке. Голова ещё кружится?", "sit"],
	["Она", "Уже меньше. Я всё ещё помню их лица."],
	["Доктор К.", "Тех людей из твоего сна?"],
	["Она", "Да. Теперь я знаю, почему они были мне знакомы."],
	["Голос", "Доктор К., вы просили напомнить. Репортаж начинается.", "listen"],
	["Доктор К.", "Спасибо. Прибавьте, пожалуйста, звук.", "answer"],
	["Доктор К.", "Посмотри со мной. Хочу, чтобы ты это увидела. Это твоя заслуга.", "invite"],
]

@onready var screen: MeshInstance3D = $"20261213033400_1b22f9d6/Screen"
var watching := false
var beat := 0
var locked := true
var read_left := INF   ## до автоматической смены реплики, с
var fade: Tween
@onready var lens: ShaderMaterial = $HUD/Lens.material
@onready var lids: ShaderMaterial = $HUD/Eyelids.material
@onready var skeleton: Skeleton3D = $Doctor/Skeleton3D
@onready var head := skeleton.find_bone("mixamorig_Head")
var forward_pose: Quaternion


const SND_ROOM := preload("res://chapters/intro/sounds/543953__moulaythami__roomtone-hospital-a.wav")
const SND_TV_HUM := preload("res://chapters/intro/sounds/799662__lukacafuka__analog-video-hum-2.wav")
const SND_TYPE_NORMAL := preload("res://chapters/intro/sounds/769733__newlocknew__uidata_on-screen-display-7_em.wav")
const SND_CLICK := preload("res://chapters/intro/sounds/677861__el_boss__ui-button-click.wav")
var room_player: AudioStreamPlayer
var hum_player: AudioStreamPlayer
var type_player: AudioStreamPlayer
var click_player: AudioStreamPlayer
var reveal: Tween

func _make_audio_player(stream: AudioStream, volume_db: float, looped: bool = false) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	if looped:
		p.finished.connect(p.play)
	add_child(p)
	return p


var _from_station := false


func prepare_chapter(tree: SceneTree) -> void:
	_from_station = true
	await _setup_doctor($Doctor, tree)


func _ready() -> void:
	room_player = _make_audio_player(SND_ROOM, 4.0, true)
	hum_player = _make_audio_player(SND_TV_HUM, -45.0, true)
	type_player = _make_audio_player(SND_TYPE_NORMAL, -5.0, true)
	click_player = _make_audio_player(SND_CLICK, -4.0)
	room_player.play()
	hum_player.play()
	if not $Doctor/AnimationPlayer.has_animation_library("poses"):
		_setup_doctor($Doctor)
	Game.save_point(&"outro")
	$Report/ReportStudio.finished.connect(_finish_game)
	show_pose(initial_pose)
	$HUD/Panel/Action.pressed.connect(_advance)
	_eye_effect(true)
	_set_letters(1.0)
	var wake := create_tween().set_trans(Tween.TRANS_SINE)
	if not _from_station:
		wake.tween_interval(0.48)
	wake.tween_property(lids, "shader_parameter/openness", 0.26, 1.05)
	wake.tween_property(lids, "shader_parameter/openness", 0.0, 0.32)
	wake.tween_interval(0.28)
	wake.tween_property(lids, "shader_parameter/openness", 0.56, 1.32)
	wake.tween_property(lids, "shader_parameter/openness", 0.19, 0.29)
	wake.tween_property(lids, "shader_parameter/openness", 1.0, 1.68)
	wake.tween_callback(_eye_effect.bind(false))
	wake.tween_callback(_show_line)
	_update_lens()


func _eye_effect(active: bool) -> void:
	$HUD/EyeCopy.visible = active
	$HUD/Eyelids.visible = active


func _setup_doctor(doctor: Node, tree: SceneTree = null) -> void:
	var skeleton: Skeleton3D = doctor.get_node("Skeleton3D")
	var poses := AnimationLibrary.new()
	for pose in DOCTOR_POSES:
		if tree:
			await tree.process_frame
		var source: Node = DOCTOR_POSES[pose].instantiate()
		var player: AnimationPlayer = source.get_node("AnimationPlayer")
		var clip: Animation = player.get_animation("mixamo_com").duplicate()
		var rest: Skeleton3D = source.get_node("Skeleton3D")
		# Mixamo stores the pelvis translation in model units.
		var ratio := skeleton.get_bone_rest(0).origin.y / rest.get_bone_rest(0).origin.y
		for i in range(clip.get_track_count() - 1, -1, -1):
			var path := clip.track_get_path(i)
			if skeleton.find_bone(path.get_subname(0)) < 0:
				clip.remove_track(i)
			elif clip.track_get_type(i) == Animation.TYPE_POSITION_3D and path.get_subname(0) == &"mixamorig_Hips":
				for key in clip.track_get_key_count(i):
					clip.track_set_key_value(i, key, clip.track_get_key_value(i, key) * ratio)
		poses.add_animation(pose, clip)
		source.free()
	doctor.get_node("AnimationPlayer").add_animation_library("poses", poses)


func show_pose(pose: String) -> void:
	var doctor_player: AnimationPlayer = $Doctor/AnimationPlayer
	doctor_player.play("poses/" + pose)
	doctor_player.advance(0.0)
	doctor_player.pause()


func _process(delta: float) -> void:
	if watching:
		_update_lens()
		return
	if not locked:
		read_left -= delta
		if read_left <= 0.0:
			_advance(false)
	var viewport := get_viewport()
	var target := Vector2.ZERO
	if get_window().has_focus():
		var rect := viewport.get_visible_rect()
		var mouse := viewport.get_mouse_position()
		if rect.has_point(mouse):
			target = ((mouse - rect.get_center()) / (rect.size * 0.5)).limit_length(1.0)
	var next := look_offset.lerp(target, 1.0 - exp(-6.0 * delta))
	breathing_time += delta
	look_offset = next
	var breath := Vector3(
		sin(breathing_time * 0.65),
		0.45 * cos(breathing_time * 0.42),
		0.3 * sin(breathing_time * 0.43)
	) * deg_to_rad(0.32)
	camera.basis = resting_basis * Basis.from_euler(Vector3(-next.y, -next.x, 0.0) * LOOK_LIMIT + breath)
	_update_lens()


func _update_lens() -> void:
	var source: Vector3 = $Room/Glare.global_position
	var uv := Vector2(-1, -1)
	if $Room/Glare.visible and not camera.is_position_behind(source):
		uv = camera.unproject_position(source) / get_viewport().get_visible_rect().size
	$HUD/Lens.material.set_shader_parameter("lamp_uv", uv)


func _set_letters(amount: float) -> void:
	lens.set_shader_parameter("ascii_screen", 0.085 * amount)
	lens.set_shader_parameter("ascii_vignette", 0.255 * amount)


func _advance(manual := true) -> void:
	if locked:
		return
	if manual:
		click_player.play()
	if reveal and reveal.is_running():
		reveal.kill()
		type_player.stop()
		$HUD/Panel/Line.visible_ratio = 1.0
		if manual:
			return
	locked = true
	beat += 1
	if beat == LINES.size():
		$HUD/Panel.hide()
		_watch_report()
		return
	if LINES[beat].size() > 2 and LINES[beat][2] == "sit":
		$HUD/Panel.hide()
		_eye_effect(true)
		var blackout := create_tween().set_trans(Tween.TRANS_SINE)
		blackout.tween_property(lids, "shader_parameter/openness", 0.0, 0.78)
		blackout.tween_interval(0.45)
		blackout.tween_callback(_sit)
		blackout.tween_interval(0.55)
		blackout.tween_property(lids, "shader_parameter/openness", 1.0, 1.85)
		await blackout.finished
		_eye_effect(false)
	_show_line()


func _sit() -> void:
	# В сидячем ракурсе спрайт ореола пересекает камеру.
	$Room/Glare.hide()
	camera.global_transform = $Patient/SeatedView.global_transform
	resting_basis = camera.basis
	$Doctor.global_transform = $StandingDoctor.global_transform
	show_pose("first")
	forward_pose = skeleton.get_bone_pose_rotation(head)
	lens.set_shader_parameter("sedation_strength", 0.12)


func _show_line() -> void:
	var line: Array = LINES[beat]
	var cue: String = line[2] if line.size() > 2 else ""
	$HUD/Panel/Speaker.text = line[0]
	var label: Label = $HUD/Panel/Line
	label.text = line[1]
	label.visible_ratio = 0.0
	type_player.pitch_scale = randf_range(0.96, 1.04)
	type_player.play()
	reveal = create_tween()
	reveal.tween_property(label, "visible_ratio", 1.0, clampf(label.text.length() / 52.0, 0.35, 2.4))
	reveal.tween_callback(type_player.stop)
	if cue == "listen":
		create_tween().tween_property(hum_player, "volume_db", -31.5, 0.5)
	elif cue == "invite":
		create_tween().tween_property(hum_player, "volume_db", -20.5, 0.6)
	read_left = Game.read_time(line[1])
	$HUD/Panel/Action.text = Game.next_label("Смотреть" if cue == "invite" else "Дальше")
	$HUD/Panel.show()
	if fade:
		fade.kill()
	var amount := 1.0 - float(beat) / (LINES.size() - 1)
	var current := float(lens.get_shader_parameter("ascii_screen")) / 0.085
	fade = create_tween().set_trans(Tween.TRANS_SINE)
	fade.tween_method(_set_letters, current, amount, 0.7)
	if cue == "listen":
		$Report/ReportStudio.start_studio()
		$Report.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if cue == "listen" or cue == "invite":
		var target := forward_pose
		if cue == "listen":
			var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(head))
			var axis := parent.basis.get_rotation_quaternion().inverse() * Vector3.UP
			target = Quaternion(axis, deg_to_rad(54.0)) * forward_pose
		var turn := create_tween().set_trans(Tween.TRANS_SINE)
		turn.tween_method(_turn_head, skeleton.get_bone_pose_rotation(head), target, 0.76)
		await turn.finished
	locked = false


func _turn_head(rotation: Quaternion) -> void:
	skeleton.set_bone_pose_rotation(head, rotation.normalized())


func _unhandled_input(event: InputEvent) -> void:
	if Game.is_next(event) or event.is_action_pressed("ui_accept"):
		if watching:
			$Report/ReportStudio.advance()
			get_viewport().set_input_as_handled()
			return
		get_viewport().set_input_as_handled()
		_advance()


func _watch_report() -> void:
	watching = true
	create_tween().tween_property(room_player, "volume_db", -45.0, 3.7)
	$Report/ReportStudio.on_air.tune_in()
	var turn := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var right := Basis(Vector3.UP, -PI / 2.0) * resting_basis
	turn.tween_property(camera, "quaternion", right.get_rotation_quaternion(), 1.05)
	turn.tween_interval(0.24)
	turn.tween_method(_approach_screen.bind(camera.global_position), 0.0, 1.0, 2.45)
	await turn.finished
	$HUD/Lens.hide()
	$Report/ReportStudio.play_report($HUD)
	set_process(false)


## Репортаж закончился — это конец игры: дальше титры и меню.
func _finish_game() -> void:
	if get_tree().current_scene == self:
		Game.finish()


func _approach_screen(t: float, start: Vector3) -> void:
	var face := screen.global_basis.orthonormalized()
	var center := screen.global_position
	var size := (screen.mesh as QuadMesh).size * Vector2(screen.global_basis.x.length(), screen.global_basis.y.length())
	var viewport_size := get_viewport().get_visible_rect().size
	var height := minf(size.y, size.x * viewport_size.y / viewport_size.x)
	var distance := height * 0.5 / tan(deg_to_rad(camera.fov * 0.5))
	var end := center + face.z * distance
	var pos := start.lerp(end, t)
	camera.global_position = pos
	# Match the 2D layer to the projected glass while the bezel leaves the frame.
	var blend := smoothstep(0.94, 1.0, t)
	$HUD/FullReport.pivot_offset = viewport_size * 0.5
	$HUD/FullReport.scale = Vector2.ONE * distance / pos.distance_to(center)
	$HUD/FullReport.visible = blend > 0.0
	$HUD/FullReport.modulate.a = blend


func _exit_tree() -> void:
	for player in [room_player, hum_player, type_player, click_player]:
		if player:
			player.stop()
			player.stream = null
