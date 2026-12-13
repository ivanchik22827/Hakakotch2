extends RefCounted
## Звуки быстрых нажатий, общие для всех глав. Образец — допрос Веры: те же файлы и та же громкость.

const SOUNDS := {
	&"tick": [preload("res://chapters/vera/sounds/interrogation/qte_tick.wav"), -13.0],  ## пора жать
	&"step": [preload("res://chapters/vera/sounds/interrogation/qte_step.wav"), -11.0],  ## верно, но это ещё не всё
	&"ok": [preload("res://chapters/vera/sounds/design/qte_ok.wav"), -11.0],             ## получилось
	&"miss": [preload("res://chapters/vera/sounds/design/qte_miss.wav"), -11.0],         ## промах
}


static func play(owner: Node, id: StringName) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = SOUNDS[id][0]
	player.volume_db = SOUNDS[id][1]
	player.finished.connect(player.queue_free)
	owner.add_child(player)
	player.play()
