extends Control
## После финала: сначала справки о трёх героинях (history.gd), потом лента титров (roll.gd).
## Из главного меню (кнопка «Титры») справок нет: Game.history_first = false.
## Рисунок общий с главным меню (Menu/print.gd и его шейдеры), текст — в credits_text.gd.
##
## Справки: Пробел, E, Enter или левая кнопка мыши — дальше; Esc — сразу к титрам.
## Титры: те же клавиши держать — быстрее; колесо и стрелки — листать; Esc — в меню.

const SPEED := 46.0         ## точек макета в секунду
const FAST := 6.0
const START_PAUSE := 3.2    ## сколько стоит первый кадр, с
const END_PAUSE := 6.0      ## и последний
const HISTORY_HINTS: PackedStringArray = ["[ПРОБЕЛ]", "ДАЛЬШЕ", "[ESC]", "К ТИТРАМ"]
const ROLL_HINTS: PackedStringArray = ["[ПРОБЕЛ]", "БЫСТРЕЕ", "[ESC]", "В МЕНЮ"]
const END_HINTS: PackedStringArray = ["[ESC]", "В МЕНЮ"]

const GATHER := 1.5         ## за сколько «ОНА» собирается в начале, с
const FINALE := 2.4         ## и в конце, вместе с подписью
const FINALE_AT := 190.0    ## последняя строка поднялась сюда — пора
const FINAL_TITLE := 214.0  ## верх «ОНА» на последнем экране
const FINAL_LINE := 396.0   ## здесь нить становится чертой под словом
const TRAVEL := 0.75        ## нить переходит к следующему заголовку, с
const THREAD_TOP := 132.0   ## выше и ниже нить за заголовком не тянется
const THREAD_BOTTOM := 500.0
const FINAL := 1000        ## вместо номера заголовка: нить держит черту под «ОНА»

@onready var art := $Print
@onready var history := $Print/History
@onready var roll := $Print/Roll
@onready var title: Control = $Print/Title
@onready var screen: ShaderMaterial = $Signal.material

var _rolling := false       ## справок нет или они кончились, едет лента
var _wait := START_PAUSE
var _leaving := false
var _pulse: Tween
var _held := -1             ## заголовок, за который держится нить
var _from := 0.0            ## откуда нить идёт, в координатах ленты
var _travel := 1.0


func _ready() -> void:
	for player: AudioStreamPlayer in [$Wind, $Hum, $Music]:
		player.finished.connect(player.play)
		_play(player)
	roll.hide()
	title.hide()
	art.controls = HISTORY_HINTS
	_tie(history.NAME_Y)
	if Game.history_first:
		history.turned.connect(_on_card_turned)
		history.open(0)
	else:
		art.band = 0.0
		_start_roll()
	screen.set_shader_parameter("dissolve", 1.0)
	create_tween().tween_property(screen, "shader_parameter/dissolve", 0.0, 0.9)


func _exit_tree() -> void:
	for player: AudioStreamPlayer in [$Music, $Wind, $Hum, $Tick, $Break]:
		player.stop()
		player.stream = null


func _process(delta: float) -> void:
	if _leaving or Game.is_loading():
		return
	if not _rolling:
		if not history.advance(delta):
			_start_roll()
		return
	roll.age += delta
	_scroll(delta)
	_place(delta)


func _scroll(delta: float) -> void:
	if roll.scroll >= roll.finish:
		_wait -= delta
		if _wait <= 0.0:
			_leave()
		return
	var fast := _hurry()
	if _wait > 0.0 and not fast:
		_wait -= delta
		return
	_move(SPEED * (FAST if fast else 1.0) * delta)


func _on_card_turned() -> void:
	_play($Tick)
	_glitch(0.6)


func _start_roll() -> void:
	_rolling = true
	history.hide()
	roll.show()
	title.show()
	art.controls = ROLL_HINTS
	roll.scroll = 0.0
	_play($Tick)
	_place(0.0)


func _move(by: float) -> void:
	roll.scroll = clampf(roll.scroll + by, 0.0, roll.finish)
	_wait = END_PAUSE if roll.scroll >= roll.finish else 0.0


## Слово, нить и плашка каждый кадр выводятся из места ленты: листать можно в обе стороны.
func _place(delta: float) -> void:
	var ending: bool = roll.tail_y() < FINALE_AT
	roll.finale = move_toward(roll.finale, 1.0 if ending else 0.0, delta / FINALE * (1.0 if ending else 4.0))
	art.controls = END_HINTS if roll.finale >= 1.0 else ROLL_HINTS

	var letters: ShaderMaterial = title.material
	if roll.finale > 0.0:
		title.position.y = FINAL_TITLE
		letters.set_shader_parameter("gather", smoothstep(0.0, 0.75, roll.finale))
		letters.set_shader_parameter("edge_at", -1.0)
	else:
		title.position.y = roll.TITLE.x - roll.scroll
		letters.set_shader_parameter("gather", smoothstep(0.0, GATHER, roll.age))
		letters.set_shader_parameter("edge_at", (roll.TOP - title.position.y) / title.size.y)
		letters.set_shader_parameter("edge_depth", roll.FADE / title.size.y)

	var hold: int = FINAL if ending else roll.active
	if hold != _held:
		if _held >= 0:
			_play_tick()
		_held = hold
		_from = art.thread_y + roll.scroll
		_travel = 0.0
	_travel = minf(_travel + delta / TRAVEL, 1.0)
	var goal := FINAL_LINE
	var band := 0.0
	if not ending:
		var heading: float = roll.heading_y(hold)
		goal = clampf(heading, THREAD_TOP, THREAD_BOTTOM)
		# Плашка уходит вместе с заголовком, а не остаётся под рушником одна.
		band = smoothstep(THREAD_TOP - 34.0, THREAD_TOP - 6.0, heading) * smoothstep(THREAD_BOTTOM + 34.0, THREAD_BOTTOM + 6.0, heading)
	_tie(lerpf(_from - roll.scroll, goal, smoothstep(0.0, 1.0, _travel)))
	roll.bright = _travel > 0.6 and not ending
	art.band = move_toward(art.band, band if roll.bright else 0.0, delta / 0.2)
	art.underline = move_toward(art.underline, 1.0 if ending and _travel >= 1.0 else 0.0, delta / 0.8)


func _tie(y: float) -> void:
	art.thread_y = y
	art.target_y = y


func _play_tick() -> void:
	$Tick.pitch_scale = randf_range(0.92, 1.16)
	_play($Tick)
	_glitch(0.3)


func _hurry() -> bool:
	return Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ENTER) \
			or Input.is_action_pressed(&"ona_interact") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or Game.is_loading():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _rolling:
			_leave()
		else:
			history.skip()
	elif _forward(event):
		get_viewport().set_input_as_handled()
		if not _rolling:
			history.next()
		elif roll.finale >= 1.0:
			_leave()
	elif not _rolling:
		return
	elif event.is_action_pressed("ui_down", true) or _wheel(event, MOUSE_BUTTON_WHEEL_DOWN):
		_move(60.0)
	elif event.is_action_pressed("ui_up", true) or _wheel(event, MOUSE_BUTTON_WHEEL_UP):
		_move(-60.0)
		_wait = 1.5         # отлистали назад — дать прочитать


func _forward(event: InputEvent) -> bool:
	var key := event as InputEventKey
	return Game.is_next(event) or _wheel(event, MOUSE_BUTTON_LEFT) \
			or key != null and key.pressed and not key.echo and key.physical_keycode == KEY_SPACE


func _wheel(event: InputEvent, button: MouseButton) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == button


func _leave() -> void:
	if _leaving or Game.is_loading():
		return
	_leaving = true
	_play($Break)
	_glitch(0.85)
	var out := create_tween().set_parallel()
	out.tween_property(screen, "shader_parameter/dissolve", 1.0, 0.8)
	for player: AudioStreamPlayer in [$Music, $Wind, $Hum]:
		out.tween_property(player, "volume_db", -50.0, 0.8)
	await out.finished
	Game.to_menu()


func _play(player: AudioStreamPlayer) -> void:
	if DisplayServer.get_name() != "headless":
		player.play()


func _glitch(strength: float) -> void:
	art.disturbance = strength
	if _pulse:
		_pulse.kill()
	screen.set_shader_parameter("glitch", strength)
	_pulse = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pulse.tween_property(screen, "shader_parameter/glitch", 0.0, 0.31)
