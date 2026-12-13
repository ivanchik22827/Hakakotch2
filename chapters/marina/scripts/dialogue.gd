extends PanelContainer
## Панель реплик внизу экрана — как в прошлых главах: имя, черта, текст, который печатается.
## Игрок в это время плавает свободно: реплики сменяются сами, клавиша только торопит.
##
## play() начинает разговор, enqueue() добавляет в конец, advance() — клавиша «дальше».
## Формат реплик — lines_ru.gd.

signal finished   ## разговор закончился или его прервали
signal spoke(who: String)   ## началась реплика

const REVEAL_CPS := 52.0    ## скорость печати, знаков в секунду
const COLORS := {
	"Марина": Color(0.6, 0.87, 1.0),
	"Земля": Color(0.98, 0.82, 0.55),
}

@onready var _speaker: Label = %Speaker
@onready var _trace: Control = %Trace
@onready var _divider: ColorRect = %Divider
@onready var _line: Label = %Line
@onready var _next_key: Label = %NextKey
@onready var _blip: AudioStreamPlayer = %Blip

var active := false
var _queue: Array = []
var _shown := 0.0     ## сколько знаков уже напечатано
var _hold := 0.0      ## сколько ещё висит готовая реплика


func _ready() -> void:
	hide()
	set_process(false)


func play(lines: Array) -> void:
	_queue = lines.duplicate()
	_next()


func enqueue(lines: Array) -> void:
	if active:
		_queue.append_array(lines)
	else:
		play(lines)


## Первое нажатие допечатывает реплику, второе открывает следующую.
func advance() -> void:
	if not active:
		return
	if _typing():
		_shown = _line.text.length()
		_line.visible_characters = -1
	else:
		_next()


func stop() -> void:
	_queue.clear()
	if active:
		_next()


func _typing() -> bool:
	return _shown < _line.text.length()


func _next() -> void:
	active = not _queue.is_empty()
	visible = active
	set_process(active)
	if not active:
		_blip.stop()
		finished.emit()
		return
	var line: Array = _queue.pop_front()
	var color: Color = COLORS.get(line[0], Color.WHITE)
	_speaker.text = line[0].to_upper()
	_speaker.add_theme_color_override("font_color", color)
	_divider.color = Color(color, 0.45)
	_trace.color = color
	_line.text = line[1]
	_line.visible_characters = 0
	_shown = 0.0
	_next_key.text = Game.key_label(&"ona_interact")
	_hold = line[2] if line.size() > 2 else Game.read_time(line[1]) - line[1].length() / REVEAL_CPS
	_blip.play()
	spoke.emit(line[0])


func _process(delta: float) -> void:
	if _typing():
		_shown += delta * REVEAL_CPS
		_line.visible_characters = int(_shown) if _typing() else -1
		_trace.level = 1.0
		return
	_trace.level = 0.0
	if _blip.playing:
		_blip.stop()
	_hold -= delta
	if _hold <= 0.0:
		_next()
