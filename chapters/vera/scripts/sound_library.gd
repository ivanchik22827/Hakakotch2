extends RefCounted

const SOUNDS := {
	"front_far": [
		preload("res://chapters/vera/sounds/user/front_far.ogg"),
	],
	"step": [
		preload("res://chapters/vera/sounds/user/step.wav"),
	],
	"casing_pistol": [
		preload("res://chapters/vera/sounds/action/casing_pistol_01.wav"),
		preload("res://chapters/vera/sounds/action/casing_pistol_02.wav"),
		preload("res://chapters/vera/sounds/action/casing_pistol_03.wav"),
		preload("res://chapters/vera/sounds/action/casing_pistol_04.wav"),
		preload("res://chapters/vera/sounds/action/casing_pistol_05.wav"),
	],
	"collapse": [
		preload("res://chapters/vera/sounds/action/collapse_01.wav"),
		preload("res://chapters/vera/sounds/action/collapse_02.wav"),
	],
	"debris_settle": [
		preload("res://chapters/vera/sounds/action/debris_settle_01.wav"),
		preload("res://chapters/vera/sounds/action/debris_settle_02.wav"),
		preload("res://chapters/vera/sounds/action/debris_settle_03.wav"),
		preload("res://chapters/vera/sounds/action/debris_settle_04.wav"),
		preload("res://chapters/vera/sounds/action/debris_settle_05.wav"),
	],
	"empty": [
		preload("res://chapters/vera/sounds/action/empty_01.wav"),
		preload("res://chapters/vera/sounds/action/empty_02.wav"),
	],
	"explosion": [
		preload("res://chapters/vera/sounds/user/explosion.wav"),
	],
	"grenade_blast": [
		preload("res://chapters/vera/sounds/user/grenade_blast.wav"),
	],
	"grenade_land": [
		preload("res://chapters/vera/sounds/action/grenade_land_01.wav"),
		preload("res://chapters/vera/sounds/action/grenade_land_02.wav"),
		preload("res://chapters/vera/sounds/action/grenade_land_03.wav"),
	],
	"pistol": [
		preload("res://chapters/vera/sounds/user/pistol.wav"),
	],
	"pistol_cock": [
		preload("res://chapters/vera/sounds/action/pistol_cock.wav"),
	],
	"pistol_final": [
		preload("res://chapters/vera/sounds/action/pistol_final.wav"),
	],
	"reload": [
		preload("res://chapters/vera/sounds/action/reload_01.wav"),
	],
	"rifle": [
		preload("res://chapters/vera/sounds/user/rifle.wav"),
	],
	"rumble_far": [
		preload("res://chapters/vera/sounds/action/rumble_far_01.wav"),
		preload("res://chapters/vera/sounds/action/rumble_far_02.wav"),
		preload("res://chapters/vera/sounds/action/rumble_far_03.wav"),
		preload("res://chapters/vera/sounds/action/rumble_far_04.wav"),
		preload("res://chapters/vera/sounds/action/rumble_far_05.wav"),
	],
	"shell_far": [
		preload("res://chapters/vera/sounds/action/shell_far_01.wav"),
		preload("res://chapters/vera/sounds/action/shell_far_02.wav"),
		preload("res://chapters/vera/sounds/action/shell_far_03.wav"),
		preload("res://chapters/vera/sounds/action/shell_far_04.wav"),
	],
	"truck_blast": [
		preload("res://chapters/vera/sounds/action/truck_blast.wav"),
	],
	"truck_crash": [
		preload("res://chapters/vera/sounds/action/truck_crash.wav"),
	],
	"drone": [
		preload("res://chapters/vera/sounds/ambience/drone.ogg"),
	],
	"engine": [
		preload("res://chapters/vera/sounds/user/engine.ogg"),
	],
	"fire": [
		preload("res://chapters/vera/sounds/ambience/fire_01.ogg"),
		preload("res://chapters/vera/sounds/ambience/fire_02.ogg"),
	],
	"fire_small": [
		preload("res://chapters/vera/sounds/ambience/fire_small_01.ogg"),
		preload("res://chapters/vera/sounds/ambience/fire_small_02.ogg"),
	],
	"room": [
		preload("res://chapters/vera/sounds/ambience/room.ogg"),
	],
	"train_chug": [
		preload("res://chapters/vera/sounds/ambience/train_chug.ogg"),
	],
	"train_horn": [
		preload("res://chapters/vera/sounds/ambience/train_horn.ogg"),
	],
	"train_idle": [
		preload("res://chapters/vera/sounds/ambience/train_idle.ogg"),
	],
	"train_wheels": [
		preload("res://chapters/vera/sounds/ambience/train_wheels.ogg"),
	],
	"wind_day": [
		preload("res://chapters/vera/sounds/ambience/wind_day.ogg"),
	],
	"wind_night": [
		preload("res://chapters/vera/sounds/ambience/wind_night.ogg"),
	],
	"alarm": [
		preload("res://chapters/vera/sounds/design/alarm.wav"),
	],
	"bullet_whizz": [
		preload("res://chapters/vera/sounds/design/bullet_whizz_01.wav"),
		preload("res://chapters/vera/sounds/design/bullet_whizz_02.wav"),
		preload("res://chapters/vera/sounds/design/bullet_whizz_03.wav"),
		preload("res://chapters/vera/sounds/design/bullet_whizz_04.wav"),
		preload("res://chapters/vera/sounds/design/bullet_whizz_05.wav"),
	],
	"checkpoint": [
		preload("res://chapters/vera/sounds/design/checkpoint.wav"),
	],
	"detect_rise": [
		preload("res://chapters/vera/sounds/design/detect_rise.wav"),
	],
	"ear_ring": [
		preload("res://chapters/vera/sounds/design/ear_ring.wav"),
	],
	"enemy_death": [
		preload("res://chapters/vera/sounds/design/enemy_death_01.wav"),
		preload("res://chapters/vera/sounds/design/enemy_death_02.wav"),
		preload("res://chapters/vera/sounds/design/enemy_death_03.wav"),
		preload("res://chapters/vera/sounds/design/enemy_death_04.wav"),
		preload("res://chapters/vera/sounds/design/enemy_death_05.wav"),
		preload("res://chapters/vera/sounds/design/enemy_death_06.wav"),
	],
	"enemy_hurt": [
		preload("res://chapters/vera/sounds/design/enemy_hurt_01.wav"),
		preload("res://chapters/vera/sounds/design/enemy_hurt_02.wav"),
		preload("res://chapters/vera/sounds/design/enemy_hurt_03.wav"),
		preload("res://chapters/vera/sounds/design/enemy_hurt_04.wav"),
		preload("res://chapters/vera/sounds/design/enemy_hurt_05.wav"),
		preload("res://chapters/vera/sounds/design/enemy_hurt_06.wav"),
	],
	"glitch": [
		preload("res://chapters/vera/sounds/design/glitch_01.wav"),
		preload("res://chapters/vera/sounds/design/glitch_02.wav"),
		preload("res://chapters/vera/sounds/design/glitch_03.wav"),
		preload("res://chapters/vera/sounds/design/glitch_04.wav"),
		preload("res://chapters/vera/sounds/design/glitch_05.wav"),
	],
	"glitch_rise": [
		preload("res://chapters/vera/sounds/design/glitch_rise.wav"),
	],
	"heart": [
		preload("res://chapters/vera/sounds/design/heart.wav"),
	],
	"hurt": [
		preload("res://chapters/vera/sounds/design/hurt_01.wav"),
		preload("res://chapters/vera/sounds/design/hurt_02.wav"),
		preload("res://chapters/vera/sounds/design/hurt_03.wav"),
		preload("res://chapters/vera/sounds/design/hurt_04.wav"),
	],
	"objective": [
		preload("res://chapters/vera/sounds/design/objective.wav"),
	],
	"qte_miss": [
		preload("res://chapters/vera/sounds/design/qte_miss.wav"),
	],
	"qte_ok": [
		preload("res://chapters/vera/sounds/design/qte_ok.wav"),
	],
	"qte_tick": [
		preload("res://chapters/vera/sounds/design/qte_tick_01.wav"),
		preload("res://chapters/vera/sounds/design/qte_tick_02.wav"),
	],
	"searchlight_hum": [
		preload("res://chapters/vera/sounds/design/searchlight_hum.wav"),
	],
	"shell_whistle": [
		preload("res://chapters/vera/sounds/user/shell_whistle.wav"),
	],
	"thud": [
		preload("res://chapters/vera/sounds/user/car_hit.wav"),
	],
	"whistle": [
		preload("res://chapters/vera/sounds/user/whistle_echo.wav"),
	],
	"breath_pain": [
		preload("res://chapters/vera/sounds/details/breath_pain_01.wav"),
		preload("res://chapters/vera/sounds/details/breath_pain_02.wav"),
		preload("res://chapters/vera/sounds/details/breath_pain_03.wav"),
		preload("res://chapters/vera/sounds/details/breath_pain_04.wav"),
	],
	"breath_recover": [
		preload("res://chapters/vera/sounds/details/breath_recover_01.wav"),
		preload("res://chapters/vera/sounds/details/breath_recover_02.wav"),
	],
	"breath_run": [
		preload("res://chapters/vera/sounds/details/breath_run.wav"),
	],
	"dog_far": [
		preload("res://chapters/vera/sounds/details/dog_far_01.wav"),
		preload("res://chapters/vera/sounds/details/dog_far_02.wav"),
	],
	"metal_creak": [
		preload("res://chapters/vera/sounds/details/metal_creak_01.wav"),
		preload("res://chapters/vera/sounds/details/metal_creak_02.wav"),
		preload("res://chapters/vera/sounds/details/metal_creak_03.wav"),
		preload("res://chapters/vera/sounds/details/metal_creak_04.wav"),
	],
	"shutter_bang": [
		preload("res://chapters/vera/sounds/details/shutter_bang_01.wav"),
		preload("res://chapters/vera/sounds/details/shutter_bang_02.wav"),
		preload("res://chapters/vera/sounds/details/shutter_bang_03.wav"),
	],
	"body_fall": [
		preload("res://chapters/vera/sounds/foley/body_fall_01.wav"),
		preload("res://chapters/vera/sounds/foley/body_fall_02.wav"),
		preload("res://chapters/vera/sounds/foley/body_fall_03.wav"),
		preload("res://chapters/vera/sounds/foley/body_fall_04.wav"),
	],
	"cellar_door": [
		preload("res://chapters/vera/sounds/foley/cellar_door.wav"),
	],
	"cloth_move": [
		preload("res://chapters/vera/sounds/foley/cloth_move_01.wav"),
		preload("res://chapters/vera/sounds/foley/cloth_move_02.wav"),
		preload("res://chapters/vera/sounds/foley/cloth_move_03.wav"),
		preload("res://chapters/vera/sounds/foley/cloth_move_04.wav"),
	],
	"cuffs": [
		preload("res://chapters/vera/sounds/foley/cuffs_01.wav"),
		preload("res://chapters/vera/sounds/foley/cuffs_02.wav"),
		preload("res://chapters/vera/sounds/foley/cuffs_03.wav"),
		preload("res://chapters/vera/sounds/foley/cuffs_04.wav"),
	],
	"gear_rattle": [
		preload("res://chapters/vera/sounds/foley/gear_rattle_01.wav"),
		preload("res://chapters/vera/sounds/foley/gear_rattle_02.wav"),
		preload("res://chapters/vera/sounds/foley/gear_rattle_03.wav"),
		preload("res://chapters/vera/sounds/foley/gear_rattle_04.wav"),
		preload("res://chapters/vera/sounds/foley/gear_rattle_05.wav"),
	],
	"hit_body": [
		preload("res://chapters/vera/sounds/user/hit_body.wav"),
	],
	"hit_head": [
		preload("res://chapters/vera/sounds/user/hit_head.wav"),
	],
	"impact_metal": [
		preload("res://chapters/vera/sounds/foley/impact_metal_01.wav"),
		preload("res://chapters/vera/sounds/foley/impact_metal_02.wav"),
		preload("res://chapters/vera/sounds/foley/impact_metal_03.wav"),
		preload("res://chapters/vera/sounds/foley/impact_metal_04.wav"),
	],
	"impact_sand": [
		preload("res://chapters/vera/sounds/foley/impact_sand_01.wav"),
		preload("res://chapters/vera/sounds/foley/impact_sand_02.wav"),
		preload("res://chapters/vera/sounds/foley/impact_sand_03.wav"),
		preload("res://chapters/vera/sounds/foley/impact_sand_04.wav"),
	],
	"impact_stone": [
		preload("res://chapters/vera/sounds/foley/impact_stone_01.wav"),
		preload("res://chapters/vera/sounds/foley/impact_stone_02.wav"),
		preload("res://chapters/vera/sounds/foley/impact_stone_03.wav"),
		preload("res://chapters/vera/sounds/foley/impact_stone_04.wav"),
		preload("res://chapters/vera/sounds/foley/impact_stone_05.wav"),
		preload("res://chapters/vera/sounds/foley/impact_stone_06.wav"),
	],
	"paper_pass": [
		preload("res://chapters/vera/sounds/foley/paper_pass.wav"),
	],
	"slam": [
		preload("res://chapters/vera/sounds/foley/slam_01.wav"),
		preload("res://chapters/vera/sounds/foley/slam_02.wav"),
	],
	"step_boot_stone": [
		preload("res://chapters/vera/sounds/foley/step_boot_stone_01.wav"),
		preload("res://chapters/vera/sounds/foley/step_boot_stone_02.wav"),
		preload("res://chapters/vera/sounds/foley/step_boot_stone_03.wav"),
		preload("res://chapters/vera/sounds/foley/step_boot_stone_04.wav"),
		preload("res://chapters/vera/sounds/foley/step_boot_stone_05.wav"),
		preload("res://chapters/vera/sounds/foley/step_boot_stone_06.wav"),
	],
	"step_crouch_stone": [
		preload("res://chapters/vera/sounds/foley/step_crouch_stone_01.wav"),
		preload("res://chapters/vera/sounds/foley/step_crouch_stone_02.wav"),
		preload("res://chapters/vera/sounds/foley/step_crouch_stone_03.wav"),
		preload("res://chapters/vera/sounds/foley/step_crouch_stone_04.wav"),
	],
	"step_rubble": [
		preload("res://chapters/vera/sounds/foley/step_rubble_01.wav"),
		preload("res://chapters/vera/sounds/foley/step_rubble_02.wav"),
		preload("res://chapters/vera/sounds/foley/step_rubble_03.wav"),
		preload("res://chapters/vera/sounds/foley/step_rubble_04.wav"),
		preload("res://chapters/vera/sounds/foley/step_rubble_05.wav"),
		preload("res://chapters/vera/sounds/foley/step_rubble_06.wav"),
	],
	"step_run_dirt": [
		preload("res://chapters/vera/sounds/foley/step_run_dirt_01.wav"),
		preload("res://chapters/vera/sounds/foley/step_run_dirt_02.wav"),
		preload("res://chapters/vera/sounds/foley/step_run_dirt_03.wav"),
		preload("res://chapters/vera/sounds/foley/step_run_dirt_04.wav"),
	],
	"step_run_stone": [
		preload("res://chapters/vera/sounds/foley/step_run_stone_01.wav"),
		preload("res://chapters/vera/sounds/foley/step_run_stone_02.wav"),
		preload("res://chapters/vera/sounds/foley/step_run_stone_03.wav"),
		preload("res://chapters/vera/sounds/foley/step_run_stone_04.wav"),
		preload("res://chapters/vera/sounds/foley/step_run_stone_05.wav"),
		preload("res://chapters/vera/sounds/foley/step_run_stone_06.wav"),
	],
	"step_walk_dirt": [
		preload("res://chapters/vera/sounds/foley/step_walk_dirt_01.wav"),
		preload("res://chapters/vera/sounds/foley/step_walk_dirt_02.wav"),
		preload("res://chapters/vera/sounds/foley/step_walk_dirt_03.wav"),
		preload("res://chapters/vera/sounds/foley/step_walk_dirt_04.wav"),
	],
	"step_walk_stone": [
		preload("res://chapters/vera/sounds/foley/step_walk_stone_01.wav"),
		preload("res://chapters/vera/sounds/foley/step_walk_stone_02.wav"),
		preload("res://chapters/vera/sounds/foley/step_walk_stone_03.wav"),
		preload("res://chapters/vera/sounds/foley/step_walk_stone_04.wav"),
		preload("res://chapters/vera/sounds/foley/step_walk_stone_05.wav"),
		preload("res://chapters/vera/sounds/foley/step_walk_stone_06.wav"),
	],
	"type": [
		preload("res://chapters/intro/sounds/769733__newlocknew__uidata_on-screen-display-7_em.wav"),
	],
	"siren": [
		preload("res://chapters/vera/sounds/siren.res"),
	],
}
