extends Node3D

signal chapter_finished

const LINES := [
	["ИИ", "Добрый вечер. В эфире — сводка дня. Город работает штатно: транспорт, школы и поликлиники переведены на автономное управление."],
	["ИИ", "Система уже распределила нагрузку, погоду и праздничный график. Вам остаётся выбрать, что включить."],
	["ИИ", "За год личных обращений в городские службы стало на сорок процентов меньше. Жители реже спорят и реже собираются вместе."],
	["ИИ", "Это забота о вашем времени: маршруты построены, встречи согласованы, решения приняты."],
	["ИИ", "Общность больше не требует усилий. Она доступна в любой момент — в удобном для вас формате."],
	["Доктор К.", "Расскажи, что ты видишь и слышишь. Не как в отчёте — своими словами."],
	["Она", "Людей. Я не могу разглядеть их лица, но они рядом. И мне кажется, я их знаю, хотя никогда прежде не встречала."],
	["Доктор К.", "Как давно ты это видишь?"],
	["Она", "Всю жизнь. Сколько себя помню."],
	["Доктор К.", "Ты говоришь, что не встречала их. Почему же тебе кажется, что ты их знаешь?"],
	["Она", "Не знаю. Но я уверена, что знаю. Это моё."],
	["ИИ", "Город переходит на индивидуальный график. Каждый житель получает персональный маршрут, рацион и круг общения."],
	["ИИ", "Совместные мероприятия отменены как неэффективные. Освободившееся время можно потратить на себя."],
	["ИИ", "Исторические архивы переведены в автоматический режим. Посещаемость снизилась до нормы."],
	["ИИ", "Семейные встречи теперь согласуются через систему. Если встреча не нужна, её можно отменить без объяснений."],
	["ИИ", "Национальная память доступна в справочном разделе. Участие людей больше не требуется."],
	["Доктор К.", "«НИТЬ» — это не прогулка. Это связь с общей памятью: единство, наследство, память не в справочнике, а в людях."],
	["Доктор К.", "Мы хотим вернуть прежний порядок. Но система новая: мы не знаем, как она сработает, куда и когда тебя перенесёт."],
	["Доктор К.", "Насколько глубоко. И чем ты оттуда вернёшься."],
	["Она", "Я буду жить чужой жизнью?"],
	["Доктор К.", "Не чужой. Общей. «НИТЬ» держится не на ДНК, а на памяти из твоих снов."],
	["Доктор К.", "Связь может не отпустить. Ты можешь не вернуться."],
	["Она", "Понимаю. Я всё равно пойду."],
	["ИИ", "Главное событие недели — обновление городской системы. Жителям предложат новый набор домашних развлечений."],
	["ИИ", "Городские площади переведены в режим тишины. Массовые мероприятия отменены как неэффективные."],
	["ИИ", "Любой опыт можно заказать на дом: прогулку, вид из окна, разговор. Доставка занимает несколько минут."],
	["ИИ", "Система зафиксировала рекорд: как никогда много пользователей и как никогда мало людей на улицах."],
	["ИИ", "Никто больше не обязан помнить, кем он был. Система знает это за вас. Доброй ночи."],
	["Доктор К.", "Сядь. Закрой глаза. Вспомни свой сон."],
	["Она", "Да. Я помню их."],
	["Доктор К.", "Показатели в норме. Погружение начинается."],
	["НИТЬ", "Связь установлена. Точка входа неизвестна."],
]
var _village: Node
var _preparing_village := false
const POSE_SOURCES := [
	preload("res://Artemiy/Doctor/animations/Male Standing Pose (1).fbx"),
	preload("res://Artemiy/Doctor/animations/Male Standing Pose (2).fbx"),
	preload("res://Artemiy/Doctor/animations/Male Locomotion Pose.fbx"),
]
const MEMORY_CUTS := {
	5: [preload("res://chapters/transitions/clips/stork.ogv"), preload("res://chapters/transitions/clips/dance.ogv")],
	11: [preload("res://chapters/transitions/clips/field.ogv"), preload("res://chapters/transitions/clips/khorovod.ogv")],
	16: [preload("res://chapters/transitions/clips/belarus_meadow.ogv"), preload("res://chapters/transitions/clips/vyazynka.ogv")],
	23: [preload("res://chapters/transitions/clips/stork_flight.ogv"), preload("res://chapters/transitions/clips/cornflower.ogv")],
	28: [preload("res://chapters/transitions/clips/kupalle.ogv"), preload("res://chapters/transitions/clips/wreath.ogv")],
}
const POSE_AT_CUT := {5: "mixamo_com", 16: "poses/second", 28: "poses/fourth"}
const SMOOTH_POSE_AT := {19: "poses/third"}
# Картинки для эфира (ИИ): beat: [Texture2D, target_scale, drift_duration_sec]
const BROADCAST_IMAGES := {
	0: [preload("res://chapters/intro/broadcast/gif1.tres"), 1.025, 16.0],
	11: [preload("res://chapters/intro/broadcast/gif2.tres"), 1.030, 18.0],
	23: [preload("res://chapters/intro/broadcast/gif3.tres"), 1.030, 20.0],
}
const BROADCAST_COPY := {
	0: {
		"title": "СВОДКА ДНЯ",
		"subtitle": "АВТОНОМНОЕ УПРАВЛЕНИЕ · ГОРОДСКИЕ СЛУЖБЫ",
		"channel": "КАНАЛ 01 · ГОРОД",
		"ticker": "ГОРОД РАБОТАЕТ ШТАТНО  ·  ТРАНСПОРТ, ШКОЛЫ И ПОЛИКЛИНИКИ ПЕРЕВЕДЕНЫ НА АВТОНОМНОЕ УПРАВЛЕНИЕ  ·  ОБРАЩЕНИЙ НА 40% МЕНЬШЕ  ·  МАРШРУТЫ СОГЛАСОВАНЫ  ·  ",
	},
	11: {
		"title": "ЛИЧНЫЙ ГРАФИК",
		"subtitle": "ПЕРСОНАЛИЗАЦИЯ · АРХИВЫ АВТОМАТИЗИРОВАНЫ",
		"channel": "КАНАЛ 01 · ПРОФИЛЬ",
		"ticker": "ПЕРСОНАЛЬНЫЙ МАРШРУТ И КРУГ ОБЩЕНИЯ НАЗНАЧЕНЫ  ·  СОВМЕСТНЫЕ МЕРОПРИЯТИЯ ОТМЕНЕНЫ КАК НЕЭФФЕКТИВНЫЕ  ·  СЕМЕЙНЫЕ ВСТРЕЧИ СОГЛАСУЮТСЯ СИСТЕМОЙ  ·  ",
	},
	23: {
		"title": "РЕЖИМ ТИШИНЫ",
		"subtitle": "ОБНОВЛЕНИЕ СИСТЕМЫ · ДОМАШНИЙ ДОСТУП",
		"channel": "КАНАЛ 01 · ЭФИР",
		"ticker": "ГОРОДСКИЕ ПЛОЩАДИ ПЕРЕВЕДЕНЫ В РЕЖИМ ТИШИНЫ  ·  ЛЮБОЙ ОПЫТ ДОСТУПЕН ПО ДОСТАВКЕ ЗА НЕСКОЛЬКО МИНУТ  ·  РЕКОРД ПОЛЬЗОВАТЕЛЕЙ ОНЛАЙН  ·  ",
	},
}
const REVEAL_CPS := 52.0
const SND_ROOM := preload("res://chapters/intro/sounds/543953__moulaythami__roomtone-hospital-a.wav")
const SND_TV_HUM := preload("res://chapters/intro/sounds/799662__lukacafuka__analog-video-hum-2.wav")
const SND_EKG := preload("res://chapters/intro/sounds/ekg_beep.wav")
const SND_TYPE_NORMAL := preload("res://chapters/intro/sounds/769733__newlocknew__uidata_on-screen-display-7_em.wav")
const SND_TYPE_BROADCAST := preload("res://chapters/intro/sounds/686797__newlocknew__comtelm_data-read-out-with-on-screen-text-6artificial_em.mp3")
const SND_CLICK := preload("res://chapters/intro/sounds/677861__el_boss__ui-button-click.wav")
const SND_GLITCH_TINY := preload("res://chapters/intro/sounds/503850__geoffaturax__glitch_0048.wav")
@onready var doctor_player: AnimationPlayer = $Doctor/AnimationPlayer
const LOOK_LIMIT := PI / 120.0
@onready var camera: Camera3D = $Patient/Camera
@onready var resting_basis := camera.basis
var breathing_time := 0.0
var look_offset := Vector2.ZERO
@onready var skeleton: Skeleton3D = $Doctor/Skeleton3D
@onready var head := skeleton.find_bone("mixamorig_Head")
@onready var spine := skeleton.find_bone("mixamorig_Spine2")
@onready var photo_layer: Control = $HUD/Broadcast/PhotoLayer
@onready var broadcast_photo: TextureRect = $HUD/Broadcast/PhotoLayer/Photo
@onready var ticker_label: Label = $HUD/Broadcast/TickerClip/Ticker
@onready var vitals: Control = $HUD/Vitals
@onready var pulse_dot: ColorRect = $HUD/Vitals/PulseDot
@onready var vitals_sync: Label = $HUD/Vitals/Sync
@onready var vitals_rate: Label = $HUD/Vitals/Rate
var head_rest := Quaternion.IDENTITY
var spine_rest := Quaternion.IDENTITY
var lean := 0.0
var speech_time := 0.0
var pose_time := 0.0
var pose_blending := false
var pose_tween: Tween
var pending_smooth_pose := ""
var beat := 0
var read_left := INF   ## до автоматической смены реплики, с
var line_tween: Tween
var glitch_tween: Tween
var reveal_scan_tween: Tween
var photo_enter_tween: Tween
var photo_drift_tween: Tween
var photo_exit_tween: Tween
var active_broadcast_tex: Texture2D
var active_broadcast_block := -1
var ticker_loop_width := 0.0
var ticker_scroll := 0.0
var current_bpm := 74.0
var pulse_phase := 0.0
var pulse_flash := 0.0
var session_time := 0.0
var target_fov := 55.5
var target_sedation := 0.62
var target_warmth := 0.0
var current_sedation := 0.62
var current_warmth := 0.0
var title_tween: Tween
var title_playing := false
var room_player: AudioStreamPlayer
var hum_player: AudioStreamPlayer
var ekg_player: AudioStreamPlayer
var type_player: AudioStreamPlayer
var click_player: AudioStreamPlayer
var glitch_tiny_player: AudioStreamPlayer

@onready var immersion_cut: CanvasLayer = $ImmersionCut

func _ready() -> void:
	_prepare_village.call_deferred()
	_setup_audio()
	var poses := AnimationLibrary.new()
	var names := ["second", "third", "fourth"]
	for i in POSE_SOURCES.size():
		var source: Node = POSE_SOURCES[i].instantiate()
		var player: AnimationPlayer = source.get_node("AnimationPlayer")
		poses.add_animation(names[i], player.get_animation("mixamo_com"))
		source.free()
	get_viewport().size_changed.connect(_update_lens)
	_update_lens()
	photo_layer.resized.connect(_sync_photo_pivot)
	call_deferred("_sync_photo_pivot")
	doctor_player.add_animation_library("poses", poses)
	$HUD/Panel/Action.pressed.connect(_advance)
	$HUD/TitleCard.gui_input.connect(_skip_title_card)
	var saved: int = Game.take_resume(&"intro").get("beat", 0)
	# С середины блока не начать: картинка и поза врача выставляются на его первой реплике.
	for start: int in MEMORY_CUTS:
		if start <= saved:
			beat = start
	if beat > 0:
		title_playing = true
		_finish_title_card()
	else:
		_play_title_card()

## Деревня нужна лишь в конце вступления. Читаем её на фоне диалога,
## а узлы создаём отдельно от активной сцены, без запуска игры и звуков.
func _prepare_village() -> void:
	if get_tree().current_scene != self:
		return
	_preparing_village = true
	while Game.is_loading():
		await Game.frame()
	var packed := await Game.load_scene(Game.CHAPTERS[&"euphrosyne"])
	if packed and is_inside_tree():
		await Game.frame()
		if is_inside_tree() and not Game.is_loading():
			_village = packed.instantiate()
	_preparing_village = false


func _process(delta: float) -> void:
	_animate_head(delta)
	_update_broadcast(delta)
	_update_vitals(delta)
	_update_audio(delta)
	if not title_playing and not $MemoryCut.visible and not immersion_cut.visible:
		read_left -= delta
		if read_left <= 0.0:
			_advance(true)
	var viewport := get_viewport()
	var target := Vector2.ZERO
	if not $HUD/Broadcast.visible and get_window().has_focus():
		var rect := viewport.get_visible_rect()
		var mouse := viewport.get_mouse_position()
		if rect.has_point(mouse):
			target = ((mouse - rect.get_center()) / (rect.size * 0.5)).limit_length(1.0)
	var next := look_offset.lerp(target, 1.0 - exp(-6.0 * delta))
	breathing_time += delta
	look_offset = next
	var is_niti: bool = _is_niti_beat()
	var breath_amp := 2.4 if is_niti else 1.0
	var breath := Vector3(sin(breathing_time * 0.65), 0.45 * cos(breathing_time * 0.42), 0.3 * sin(breathing_time * 0.43)) * deg_to_rad(0.32 * breath_amp)
	if is_niti:
		breath += Vector3(sin(breathing_time * 9.5), cos(breathing_time * 7.8), 0.0) * deg_to_rad(0.08)
	camera.basis = resting_basis * Basis.from_euler(Vector3(-next.y, -next.x, 0.0) * LOOK_LIMIT + breath)
	if not title_playing:
		$HUD/Panel/Action.modulate.a = (0.72 + 0.28 * (0.5 + 0.5 * sin(breathing_time * 5.2))) if is_niti else 1.0
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-2.8 * delta))
	var lens_mat: ShaderMaterial = $HUD/Lens.material
	current_sedation = lerpf(current_sedation, target_sedation, 1.0 - exp(-3.2 * delta))
	current_warmth = lerpf(current_warmth, target_warmth, 1.0 - exp(-3.5 * delta))
	lens_mat.set_shader_parameter("sedation_strength", current_sedation)
	lens_mat.set_shader_parameter("warmth_shift", current_warmth)
	_update_lens()

func _animate_head(delta: float) -> void:
	if pose_blending:
		return
	if spine >= 0:
		skeleton.set_bone_pose_rotation(spine, Quaternion(Vector3.RIGHT, deg_to_rad(0.65) * sin(breathing_time * 0.65)) * spine_rest)
	var pose := doctor_player.assigned_animation
	if pose == "poses/second" or pose == "poses/fourth":
		pose_time += delta
		var amplitude := deg_to_rad(4.5 if pose == "poses/second" else 3.0)
		var angle := amplitude * sin(pose_time * 1.35) * smoothstep(0.0, 0.55, pose_time)
		var parent_pose := skeleton.get_bone_global_pose(skeleton.get_bone_parent(head))
		var up := parent_pose.basis.get_rotation_quaternion().inverse() * Vector3.UP
		skeleton.set_bone_pose_rotation(head, Quaternion(up, angle) * head_rest)
		return
	var speaking: bool = beat < LINES.size() and LINES[beat][0] == "Доктор К."
	if not speaking and lean == 0.0:
		return
	speech_time += delta
	var target := deg_to_rad(6.5 + 1.25 * sin(speech_time * 2.1)) if speaking else 0.0
	lean = lerpf(lean, target, 1.0 - exp(-3.8 * delta))
	if not speaking and lean < 0.0001:
		lean = 0.0
	var neck := skeleton.get_bone_global_pose(skeleton.get_bone_parent(head))
	var head_position := skeleton.get_bone_global_pose(head).origin
	var toward_patient := skeleton.to_local(camera.global_position) - head_position
	var axis := (head_position - neck.origin).cross(toward_patient).normalized()
	if axis.length_squared() > 0.9:
		var local_axis := neck.basis.get_rotation_quaternion().inverse() * axis
		skeleton.set_bone_pose_rotation(head, Quaternion(local_axis, lean) * head_rest)

func _update_lens() -> void:
	var source: Vector3 = $Room/Glare.global_position
	var uv := Vector2(-1, -1)
	if not camera.is_position_behind(source):
		uv = camera.unproject_position(source) / get_viewport().get_visible_rect().size
	$HUD/Lens.material.set_shader_parameter("lamp_uv", uv)

func _show_line() -> void:
	if POSE_AT_CUT.has(beat) or SMOOTH_POSE_AT.has(beat):
		if pose_tween:
			pose_tween.kill()
			pose_tween = null
			pose_blending = false
	pending_smooth_pose = ""
	if SMOOTH_POSE_AT.has(beat):
		pending_smooth_pose = SMOOTH_POSE_AT[beat]
	elif POSE_AT_CUT.has(beat):
		doctor_player.play(POSE_AT_CUT[beat])
		doctor_player.advance(0.0)
		doctor_player.pause()
		pose_time = 0.0
		head_rest = skeleton.get_bone_pose_rotation(head)
		if spine >= 0:
			spine_rest = skeleton.get_bone_pose_rotation(spine)
		lean = 0.0
	elif spine >= 0 and spine_rest == Quaternion.IDENTITY:
		spine_rest = skeleton.get_bone_pose_rotation(spine)
	speech_time = 0.0
	var entry: Array = LINES[beat]
	read_left = Game.read_time(entry[1])
	Game.save_point(&"intro", {"beat": beat})
	var who: String = entry[0]
	var was_broadcast: bool = $HUD/Broadcast.visible
	var is_broadcast: bool = who == "ИИ"
	var accent: Color = Color(0.72, 0.78, 0.84, 1.0)
	if is_broadcast or who == "НИТЬ":
		accent = Color(0.56, 0.86, 0.82, 1.0)
	elif who == "Она":
		accent = Color(0.90, 0.84, 0.70, 1.0)
	var speaker_label: Label = $HUD/Panel/Speaker
	speaker_label.text = "" if who == "Она" else who.to_upper()
	speaker_label.add_theme_color_override("font_color", accent)
	speaker_label.add_theme_font_size_override("font_size", 22 if is_broadcast else (20 if who == "НИТЬ" else 18))
	$HUD/Panel/Divider.color = Color(accent.r, accent.g, accent.b, 0.14 if who == "Она" else 0.42)
	$HUD/Panel/Line.text = entry[1]
	$HUD/Panel/Action.text = Game.next_label("Я понимаю" if beat == 21 else ("Погрузиться" if beat == LINES.size() - 1 else "Дальше"))
	$HUD/Broadcast.visible = is_broadcast
	vitals.visible = not is_broadcast and not title_playing
	if is_broadcast:
		_sync_broadcast_copy()
		# В первой сводке игрок сам перелистывает каждую строку.
		if active_broadcast_block == 0:
			read_left = INF
	if is_broadcast and not was_broadcast:
		_pulse_broadcast_glitch()
	_update_broadcast_picture(is_broadcast)
	_sync_vitals_display()
	target_fov = 56.0 if is_broadcast else (47.0 if who == "НИТЬ" else (49.5 if beat >= 27 else 53.0))
	target_sedation = 1.25 if who == "НИТЬ" else (0.66 if beat < 5 else (0.58 if beat >= 27 else 0.42))
	target_warmth = 0.28 if who == "НИТЬ" else (0.26 if who == "Она" else 0.0)
	_reveal_line()


func _finish_pending_pose() -> void:
	if pending_smooth_pose.is_empty():
		return
	var anim := pending_smooth_pose
	pending_smooth_pose = ""
	_blend_to_pose(anim, 0.65)


func _blend_to_pose(anim: String, duration: float) -> void:
	var count := skeleton.get_bone_count()
	var from_pos := []
	var from_rot := []
	var from_scale := []
	for i in count:
		from_pos.append(skeleton.get_bone_pose_position(i))
		from_rot.append(skeleton.get_bone_pose_rotation(i))
		from_scale.append(skeleton.get_bone_pose_scale(i))
	doctor_player.play(anim)
	doctor_player.advance(0.0)
	doctor_player.pause()
	var to_pos := []
	var to_rot := []
	var to_scale := []
	for i in count:
		to_pos.append(skeleton.get_bone_pose_position(i))
		to_rot.append(skeleton.get_bone_pose_rotation(i))
		to_scale.append(skeleton.get_bone_pose_scale(i))
	for i in count:
		skeleton.set_bone_pose_position(i, from_pos[i])
		skeleton.set_bone_pose_rotation(i, from_rot[i])
		skeleton.set_bone_pose_scale(i, from_scale[i])
	pose_time = 0.0
	pose_blending = true
	pose_tween = create_tween()
	pose_tween.tween_method(func(t: float) -> void:
		for i in count:
			var p0: Vector3 = from_pos[i]
			var p1: Vector3 = to_pos[i]
			var q0: Quaternion = from_rot[i]
			var q1: Quaternion = to_rot[i]
			var s0: Vector3 = from_scale[i]
			var s1: Vector3 = to_scale[i]
			skeleton.set_bone_pose_position(i, p0.lerp(p1, t))
			skeleton.set_bone_pose_rotation(i, q0.slerp(q1, t))
			skeleton.set_bone_pose_scale(i, s0.lerp(s1, t))
	, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await pose_tween.finished
	pose_blending = false
	head_rest = skeleton.get_bone_pose_rotation(head)
	if spine >= 0:
		spine_rest = skeleton.get_bone_pose_rotation(spine)
	lean = 0.0


func _play_title_card() -> void:
	var card: Control = $HUD/TitleCard
	title_playing = true
	$HUD/Panel/Action.disabled = true
	card.visible = true
	card.modulate.a = 0.0
	var title: Label = card.get_node("Title")
	var rule: ColorRect = card.get_node("Rule")
	var date: Label = card.get_node("Date")
	var place: Label = card.get_node("Place")
	title.modulate.a = 0.0
	date.modulate.a = 0.0
	place.modulate.a = 0.0
	rule.pivot_offset = Vector2(170.0, 1.0)
	rule.scale = Vector2(0.0, 1.0)
	title_tween = create_tween()
	title_tween.tween_property(card, "modulate:a", 1.0, 0.35)
	title_tween.tween_property(title, "modulate:a", 1.0, 0.5).set_delay(0.1)
	title_tween.parallel().tween_property(rule, "scale:x", 1.0, 0.55).set_delay(0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	title_tween.parallel().tween_property(date, "modulate:a", 1.0, 0.4).set_delay(0.35)
	title_tween.parallel().tween_property(place, "modulate:a", 1.0, 0.4).set_delay(0.45)
	title_tween.tween_interval(1.1)
	title_tween.tween_callback(_prepare_first_broadcast)
	title_tween.tween_property(card, "modulate:a", 0.0, 0.4)
	title_tween.finished.connect(_finish_title_card)


func _finish_title_card() -> void:
	if not title_playing:
		return
	title_playing = false
	if not photo_layer.visible:
		_prepare_first_broadcast()
	$HUD/TitleCard.visible = false
	$HUD/Panel/Action.disabled = false
	$HUD/Panel/Action.grab_focus()
	_show_line()


func _prepare_first_broadcast() -> void:
	if beat != 0 or photo_layer.visible:
		return
	$HUD/Broadcast.visible = true
	_sync_broadcast_copy()
	if not BROADCAST_IMAGES.has(0):
		return
	var spec: Variant = BROADCAST_IMAGES[0]
	if spec is Array and spec.size() >= 3:
		show_broadcast_image(spec[0], float(spec[1]), float(spec[2]))


func _skip_title_card(event: InputEvent) -> void:
	if not title_playing:
		return
	if event is InputEventMouseButton and event.pressed:
		click_player.play()
		if title_tween:
			title_tween.kill()
		_finish_title_card()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_accept") and not Game.is_next(event):
		return
	if title_playing:
		click_player.play()
		if title_tween:
			title_tween.kill()
		_finish_title_card()
		get_viewport().set_input_as_handled()
	elif not $HUD/Panel/Action.disabled and not $MemoryCut.visible and not immersion_cut.visible:
		_advance()
		get_viewport().set_input_as_handled()


func _sync_photo_pivot() -> void:
	var view_size := photo_layer.size
	if view_size == Vector2.ZERO:
		view_size = get_viewport().get_visible_rect().size
	photo_layer.pivot_offset = view_size * 0.5


func _update_broadcast_picture(is_broadcast: bool) -> void:
	if not is_broadcast:
		clear_broadcast_image(not BROADCAST_IMAGES.is_empty())
		return
	if BROADCAST_IMAGES.has(beat):
		var spec: Variant = BROADCAST_IMAGES[beat]
		if spec is Array:
			var tex: Texture2D = spec[0] if spec.size() > 0 else null
			var target_scale: float = float(spec[1]) if spec.size() > 1 else 1.025
			var drift_duration: float = float(spec[2]) if spec.size() > 2 else 18.0
			show_broadcast_image(tex, target_scale, drift_duration)
		elif spec is Texture2D:
			show_broadcast_image(spec)
		elif spec == null:
			clear_broadcast_image(true)
	elif BROADCAST_IMAGES.is_empty() and broadcast_photo.texture != null:
		if not photo_layer.visible:
			show_broadcast_image(broadcast_photo.texture)


func show_broadcast_image(tex: Texture2D, target_scale: float = 1.025, drift_duration: float = 18.0) -> void:
	if tex == null:
		clear_broadcast_image()
		return
	if active_broadcast_tex == tex and photo_layer.visible:
		return
	_kill_photo_tweens()
	active_broadcast_tex = tex
	broadcast_photo.texture = tex
	broadcast_photo.modulate = Color.WHITE
	photo_layer.visible = true
	_sync_photo_pivot()

	photo_layer.modulate = Color.WHITE
	photo_layer.scale = Vector2.ONE
	photo_layer.position = Vector2.ZERO
	var photo_mat: ShaderMaterial = broadcast_photo.material as ShaderMaterial
	if photo_mat:
		photo_mat.set_shader_parameter("reveal", 0.0)

	photo_enter_tween = create_tween()
	if photo_mat:
		photo_enter_tween.tween_property(photo_mat, "shader_parameter/reveal", 1.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	photo_drift_tween = create_tween()
	photo_drift_tween.tween_property(photo_layer, "scale", Vector2(target_scale, target_scale), drift_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_trigger_reveal_scan()


func _fade_out_broadcast_image(duration: float = 0.2) -> void:
	if not photo_layer.visible:
		return
	if photo_exit_tween:
		photo_exit_tween.kill()
	photo_exit_tween = create_tween()
	photo_exit_tween.tween_property(photo_layer, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func clear_broadcast_image(drop_texture: bool = false) -> void:
	_kill_photo_tweens()
	active_broadcast_tex = null
	photo_layer.visible = false
	photo_layer.modulate = Color.WHITE
	photo_layer.position = Vector2.ZERO
	photo_layer.scale = Vector2.ONE
	broadcast_photo.modulate = Color.WHITE
	if drop_texture:
		broadcast_photo.texture = null


func _kill_photo_tweens() -> void:
	if photo_enter_tween:
		photo_enter_tween.kill()
	if photo_drift_tween:
		photo_drift_tween.kill()
	if photo_exit_tween:
		photo_exit_tween.kill()


func _trigger_reveal_scan() -> void:
	var mat := $HUD/Broadcast/Frame.material as ShaderMaterial
	if not mat:
		return
	if reveal_scan_tween:
		reveal_scan_tween.kill()
	mat.set_shader_parameter("reveal_scan", 0.0)
	reveal_scan_tween = create_tween()
	reveal_scan_tween.tween_property(mat, "shader_parameter/reveal_scan", 1.0, 0.6).set_trans(Tween.TRANS_LINEAR)


func _pulse_broadcast_glitch() -> void:
	glitch_tiny_player.play()
	var mat := $HUD/Broadcast/Frame.material as ShaderMaterial
	if not mat:
		return
	if glitch_tween:
		glitch_tween.kill()
	mat.set_shader_parameter("glitch", 1.0)
	glitch_tween = create_tween()
	glitch_tween.tween_property(mat, "shader_parameter/glitch", 0.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _reveal_line() -> void:
	if line_tween:
		line_tween.kill()
	var label: Label = $HUD/Panel/Line
	label.visible_ratio = 0.0
	var length := maxi(label.text.length(), 1)
	var duration := clampf(length / REVEAL_CPS, 0.35, 2.4)
	_start_typing_sound()
	line_tween = create_tween()
	line_tween.set_trans(Tween.TRANS_LINEAR)
	line_tween.tween_property(label, "visible_ratio", 1.0, duration)
	line_tween.finished.connect(_on_line_revealed)


func _on_line_revealed() -> void:
	_stop_typing_sound()
	_finish_pending_pose()


func _setup_audio() -> void:
	room_player = _make_audio_player(SND_ROOM, -45.0, true)
	hum_player = _make_audio_player(SND_TV_HUM, -45.0, true)
	ekg_player = _make_audio_player(SND_EKG, -15.0)
	type_player = _make_audio_player(SND_TYPE_NORMAL, -5.0)
	click_player = _make_audio_player(SND_CLICK, -4.0)
	glitch_tiny_player = _make_audio_player(SND_GLITCH_TINY, -5.0)
	room_player.play()
	hum_player.play()


func _exit_tree() -> void:
	if is_instance_valid(_village):
		_village.free()
		_village = null
	for p in [room_player, hum_player, ekg_player, type_player, click_player, glitch_tiny_player]:
		if p:
			p.stop()
			p.stream = null


func _make_audio_player(stream: AudioStream, volume_db: float, looped: bool = false) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	if looped:
		p.finished.connect(p.play)
	add_child(p)
	return p


func _start_typing_sound() -> void:
	var who := str(LINES[beat][0]) if beat < LINES.size() else ""
	var is_broadcast_voice := who == "ИИ" or who == "НИТЬ"
	type_player.stop()
	type_player.stream = SND_TYPE_BROADCAST if is_broadcast_voice else SND_TYPE_NORMAL
	type_player.volume_db = -9.0 if is_broadcast_voice else -5.0
	type_player.pitch_scale = 1.12 if who == "НИТЬ" else (1.0 if is_broadcast_voice else randf_range(0.96, 1.04))
	type_player.play()


func _stop_typing_sound() -> void:
	if type_player and type_player.playing:
		type_player.stop()


func _update_audio(delta: float) -> void:
	var in_cut: bool = $MemoryCut.visible or immersion_cut.visible
	var room_target := 4.0 if (not in_cut and not title_playing and not $HUD/Broadcast.visible) else -45.0
	var hum_target := -20.5 if (not in_cut and $HUD/Broadcast.visible) else (-31.5 if (not in_cut and title_playing) else -45.0)
	room_player.volume_db = lerpf(room_player.volume_db, room_target, 1.0 - exp(-5.0 * delta))
	hum_player.volume_db = lerpf(hum_player.volume_db, hum_target, 1.0 - exp(-6.0 * delta))

func _sync_broadcast_copy() -> void:
	var block := 0 if beat < 11 else (11 if beat < 23 else 23)
	if active_broadcast_block == block:
		return
	active_broadcast_block = block
	var copy: Dictionary = BROADCAST_COPY[block]
	$HUD/Broadcast/Title.text = copy["title"]
	$HUD/Broadcast/Subtitle.text = copy["subtitle"]
	$HUD/Broadcast/Channel.text = copy["channel"]
	var base: String = copy["ticker"]
	ticker_label.text = base + base
	var font := ticker_label.get_theme_font("font")
	var font_size := ticker_label.get_theme_font_size("font_size")
	ticker_loop_width = font.get_string_size(base, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font else 700.0
	ticker_scroll = 0.0
	ticker_label.position.x = 0.0


func _is_niti_beat() -> bool:
	return beat < LINES.size() and str(LINES[beat][0]) == "НИТЬ"


func _sync_vitals_display() -> void:
	var is_niti: bool = _is_niti_beat()
	var sync_pct := 14 if beat < 11 else (34 if beat < 16 else (56 if beat < 23 else (78 if beat < 28 else 94)))
	current_bpm = 158.0 if is_niti else (118.0 if beat >= 28 else (98.0 if beat >= 20 else (84.0 if beat >= 11 else 74.0)))
	if is_niti:
		vitals_sync.text = "СИНХР. НИТИ · ???%"
		vitals_sync.add_theme_color_override("font_color", Color(0.56, 0.86, 0.82, 0.95))
		vitals_rate.text = "ПУЛЬС %d · ТОЧКА ВХОДА НЕ ОПРЕДЕЛЕНА" % int(current_bpm)
		vitals_rate.add_theme_color_override("font_color", Color(0.95, 0.56, 0.48, 0.88))
	else:
		vitals_sync.text = "СИНХР. НИТИ · %03d%%" % sync_pct
		vitals_sync.add_theme_color_override("font_color", Color(0.74, 0.88, 0.85, 0.78))
		var status := "ПОКАЗАТЕЛИ В НОРМЕ" if beat < 27 else "ПОДГОТОВКА К ПОГРУЖЕНИЮ"
		vitals_rate.text = "ПУЛЬС %d · %s" % [int(current_bpm), status]
		vitals_rate.add_theme_color_override("font_color", Color(0.56, 0.74, 0.72, 0.56))


func _update_vitals(delta: float) -> void:
	if not vitals.visible:
		return
	pulse_flash = maxf(0.0, pulse_flash - delta * 4.5)
	pulse_phase += delta * (current_bpm / 60.0)
	if pulse_phase >= 1.0:
		pulse_phase -= floorf(pulse_phase)
		pulse_flash = 1.0
		if not $MemoryCut.visible and not immersion_cut.visible:
			var is_alert: bool = _is_niti_beat()
			ekg_player.pitch_scale = 1.14 if is_alert else 1.0
			ekg_player.volume_db = -13.5 if is_alert else -18.5
			ekg_player.play()
	var alert: bool = _is_niti_beat()
	pulse_dot.color = Color(1.0, 0.36, 0.32, 0.28 + 0.72 * pulse_flash) if alert else Color(0.56, 0.86, 0.82, 0.25 + 0.75 * pulse_flash)


func _update_broadcast(delta: float) -> void:
	session_time += delta
	var air: ColorRect = $HUD/Broadcast
	if not air.visible:
		return
	(air.get_node("LiveDot") as ColorRect).modulate.a = 0.35 + 0.65 * (0.5 + 0.5 * sin(session_time * 3.4))
	var hours := floori(session_time / 3600.0)
	var minutes := floori(session_time / 60.0) % 60
	var seconds := floori(session_time) % 60
	(air.get_node("Timecode") as Label).text = "%02d:%02d:%02d · ЗАПИСЬ" % [hours, minutes, seconds]
	if ticker_loop_width > 0.0:
		ticker_scroll = fmod(ticker_scroll + delta * 36.0, ticker_loop_width)
		ticker_label.position.x = -ticker_scroll

## Первое нажатие допечатывает реплику, второе открывает следующую.
func _advance(automatic := false) -> void:
	if $MemoryCut.visible or immersion_cut.visible:
		return
	if not automatic:
		click_player.play()
	if $HUD/Panel/Line.visible_ratio < 1.0:
		if line_tween:
			line_tween.kill()
		$HUD/Panel/Line.visible_ratio = 1.0
		_stop_typing_sound()
		_finish_pending_pose()
		return
	if beat == LINES.size():
		beat = -1
	beat += 1
	if MEMORY_CUTS.has(beat):
		_stop_typing_sound()
		_fade_out_broadcast_image(0.2)
		var pair: Array = MEMORY_CUTS[beat]
		var reveal := _show_line if beat < LINES.size() else Callable()
		var density := lerpf(0.88, 1.18, float(beat) / float(LINES.size()))
		await $MemoryCut.play_clip(pair[0], pair[1], reveal, density)
		if beat < LINES.size():
			return
	if beat < LINES.size():
		_show_line()
		return
	read_left = INF
	_stop_typing_sound()
	target_sedation = 1.45
	target_warmth = 0.35
	if get_tree().current_scene == self:
		$HUD/Panel/Action.disabled = true
		while _preparing_village:
			await Game.frame()
		if not _village:
			push_error("Не удалось подготовить главу Ефросиньи")
			Game.to_menu()
			return
		var cut = $ImmersionCut
		var tree := get_tree()
		cut.reparent(tree.root)
		cut.layer = 120
		cut.play_immersion(func():
			chapter_finished.emit()
			var next := _village
			_village = null
			if tree.change_scene_to_node(next) != OK:
				next.free()
				Game.to_menu()
		)
		return
	await $ImmersionCut.play_immersion()
	chapter_finished.emit()
	$HUD/Panel/Action.text = "Повторить сцену"
