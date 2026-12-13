extends Node
## Поправки к существующей громкости в дБ. Ноль сохраняет прежний баланс.
@export_group("Помещение")
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var room_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var heart_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var breath_recover_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var step_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var spark_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var burn_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var voice_db := 0.0
@export_group("Война за стенами")
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var war_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var blast_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var siren_db := 0.0
@export_group("Допрос и интерфейс")
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var slam_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var glitch_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var outro_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var pistol_final_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var qte_tick_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var qte_step_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var qte_ok_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var qte_miss_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var type_db := 0.0

func gain(id: String) -> float:
	var key := "voice" if id.begins_with("voice") else id
	var value = get(key + "_db")
	return float(value) if value != null else 0.0
