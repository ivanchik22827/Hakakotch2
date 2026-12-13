extends "res://characters/interrogation/game/stage.gd"
## Только экземпляр допроса в главе Веры.
var bank: Node


func sound(id: String) -> AudioStream:
	return bank.pick(id)


func play_loop_2d(id: String, volume: float) -> AudioStreamPlayer:
	var p := super.play_loop_2d(id, volume - 7.0 + bank.gain(id))
	p.bus = bank.bus
	return p


func _ready() -> void:
	if is_instance_valid($HUD._type_player):
		$HUD._type_player.volume_db += bank.gain("type")
	await super._ready()
