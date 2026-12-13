# Источники и обработка

- Kenney, [Impact Sounds](https://kenney.nl/assets/impact-sounds) и [RPG Audio](https://kenney.nl/assets/rpg-audio), CC0 1.0; файлы получены из [зеркала](https://github.com/receptron/mulmocast-media/tree/main/soundeffects/kenney).
- TinyWorlds, [Different steps on wood, stone, leaves, gravel and mud](https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud), CC0 1.0; [архив](https://opengameart.org/sites/default/files/%5Bkdd%5DDifferentSteps_0.zip).

OGG декодированы ffmpeg в моно 48 кГц, тишина в начале удалена по порогу; наложение, обрезка, плавное затухание конца, нормализация пика до −3 dBFS, PCM 16 бит. Файлы шагов и ударов собраны из подходящих записей: конкретная обувь, каменная крошка и цепь приблизительны. Некоторые варианты комбинируют повторно использованные исходники; они не являются полностью независимыми записями. Требуется прослушивание в сцене.

| Результат (WAV) | Исходные файлы |
|---|---|
| `step_walk_stone_01.wav` | `impact-sounds/footstep_concrete_000.ogg` |
| `step_run_stone_01.wav` | `impact-sounds/footstep_concrete_000.ogg, impact-sounds/impactSoft_heavy_000.ogg` |
| `step_boot_stone_01.wav` | `impact-sounds/footstep_concrete_000.ogg, impact-sounds/impactMetal_light_000.ogg` |
| `step_rubble_01.wav` | `steps/gravel.ogg, impact-sounds/impactMining_000.ogg` |
| `impact_stone_01.wav` | `impact-sounds/impactMining_000.ogg, steps/gravel.ogg` |
| `step_walk_stone_02.wav` | `impact-sounds/footstep_concrete_001.ogg` |
| `step_run_stone_02.wav` | `impact-sounds/footstep_concrete_001.ogg, impact-sounds/impactSoft_heavy_001.ogg` |
| `step_boot_stone_02.wav` | `impact-sounds/footstep_concrete_001.ogg, impact-sounds/impactMetal_light_001.ogg` |
| `step_rubble_02.wav` | `steps/gravel.ogg, impact-sounds/impactMining_001.ogg` |
| `impact_stone_02.wav` | `impact-sounds/impactMining_001.ogg, steps/gravel.ogg` |
| `step_walk_stone_03.wav` | `impact-sounds/footstep_concrete_002.ogg` |
| `step_run_stone_03.wav` | `impact-sounds/footstep_concrete_002.ogg, impact-sounds/impactSoft_heavy_002.ogg` |
| `step_boot_stone_03.wav` | `impact-sounds/footstep_concrete_002.ogg, impact-sounds/impactMetal_light_002.ogg` |
| `step_rubble_03.wav` | `steps/gravel.ogg, impact-sounds/impactMining_002.ogg` |
| `impact_stone_03.wav` | `impact-sounds/impactMining_002.ogg, steps/gravel.ogg` |
| `step_walk_stone_04.wav` | `impact-sounds/footstep_concrete_003.ogg` |
| `step_run_stone_04.wav` | `impact-sounds/footstep_concrete_003.ogg, impact-sounds/impactSoft_heavy_003.ogg` |
| `step_boot_stone_04.wav` | `impact-sounds/footstep_concrete_003.ogg, impact-sounds/impactMetal_light_003.ogg` |
| `step_rubble_04.wav` | `steps/gravel.ogg, impact-sounds/impactMining_003.ogg` |
| `impact_stone_04.wav` | `impact-sounds/impactMining_003.ogg, steps/gravel.ogg` |
| `step_walk_stone_05.wav` | `impact-sounds/footstep_concrete_004.ogg` |
| `step_run_stone_05.wav` | `impact-sounds/footstep_concrete_004.ogg, impact-sounds/impactSoft_heavy_004.ogg` |
| `step_boot_stone_05.wav` | `impact-sounds/footstep_concrete_004.ogg, impact-sounds/impactMetal_light_004.ogg` |
| `step_rubble_05.wav` | `steps/gravel.ogg, impact-sounds/impactMining_004.ogg` |
| `impact_stone_05.wav` | `impact-sounds/impactMining_004.ogg, steps/gravel.ogg` |
| `step_walk_stone_06.wav` | `steps/stone01.ogg` |
| `step_run_stone_06.wav` | `steps/stone01.ogg, impact-sounds/impactSoft_heavy_000.ogg` |
| `step_boot_stone_06.wav` | `steps/stone01.ogg, impact-sounds/impactMetal_light_000.ogg` |
| `step_rubble_06.wav` | `steps/stone01.ogg, impact-sounds/impactMining_000.ogg` |
| `impact_stone_06.wav` | `impact-sounds/impactMining_000.ogg, steps/stone01.ogg` |
| `step_crouch_stone_01.wav` | `rpg-audio/footstep00.ogg` |
| `step_walk_dirt_01.wav` | `rpg-audio/footstep04.ogg, steps/gravel.ogg` |
| `step_run_dirt_01.wav` | `rpg-audio/footstep04.ogg, steps/gravel.ogg, impact-sounds/impactSoft_heavy_000.ogg` |
| `cloth_move_01.wav` | `rpg-audio/cloth1.ogg` |
| `impact_sand_01.wav` | `impact-sounds/impactSoft_heavy_000.ogg, steps/gravel.ogg` |
| `impact_metal_01.wav` | `impact-sounds/impactMetal_medium_000.ogg` |
| `cuffs_01.wav` | `impact-sounds/impactMetal_light_000.ogg, rpg-audio/metalLatch.ogg` |
| `body_fall_01.wav` | `impact-sounds/impactSoft_heavy_000.ogg, impact-sounds/impactMetal_light_000.ogg, rpg-audio/clothBelt.ogg` |
| `step_crouch_stone_02.wav` | `rpg-audio/footstep01.ogg` |
| `step_walk_dirt_02.wav` | `rpg-audio/footstep05.ogg, steps/gravel.ogg` |
| `step_run_dirt_02.wav` | `rpg-audio/footstep05.ogg, steps/gravel.ogg, impact-sounds/impactSoft_heavy_001.ogg` |
| `cloth_move_02.wav` | `rpg-audio/cloth2.ogg` |
| `impact_sand_02.wav` | `impact-sounds/impactSoft_heavy_001.ogg, steps/gravel.ogg` |
| `impact_metal_02.wav` | `impact-sounds/impactMetal_medium_001.ogg` |
| `cuffs_02.wav` | `impact-sounds/impactMetal_light_001.ogg, rpg-audio/metalLatch.ogg` |
| `body_fall_02.wav` | `impact-sounds/impactSoft_heavy_001.ogg, impact-sounds/impactMetal_light_001.ogg, rpg-audio/clothBelt.ogg` |
| `step_crouch_stone_03.wav` | `rpg-audio/footstep02.ogg` |
| `step_walk_dirt_03.wav` | `rpg-audio/footstep06.ogg, steps/gravel.ogg` |
| `step_run_dirt_03.wav` | `rpg-audio/footstep06.ogg, steps/gravel.ogg, impact-sounds/impactSoft_heavy_002.ogg` |
| `cloth_move_03.wav` | `rpg-audio/cloth3.ogg` |
| `impact_sand_03.wav` | `impact-sounds/impactSoft_heavy_002.ogg, steps/gravel.ogg` |
| `impact_metal_03.wav` | `impact-sounds/impactMetal_medium_002.ogg` |
| `cuffs_03.wav` | `impact-sounds/impactMetal_light_002.ogg, rpg-audio/metalLatch.ogg` |
| `body_fall_03.wav` | `impact-sounds/impactSoft_heavy_002.ogg, impact-sounds/impactMetal_light_002.ogg, rpg-audio/clothBelt.ogg` |
| `step_crouch_stone_04.wav` | `rpg-audio/footstep03.ogg` |
| `step_walk_dirt_04.wav` | `rpg-audio/footstep07.ogg, steps/gravel.ogg` |
| `step_run_dirt_04.wav` | `rpg-audio/footstep07.ogg, steps/gravel.ogg, impact-sounds/impactSoft_heavy_003.ogg` |
| `cloth_move_04.wav` | `rpg-audio/cloth4.ogg` |
| `impact_sand_04.wav` | `impact-sounds/impactSoft_heavy_003.ogg, steps/gravel.ogg` |
| `impact_metal_04.wav` | `impact-sounds/impactMetal_medium_003.ogg` |
| `cuffs_04.wav` | `impact-sounds/impactMetal_light_003.ogg, rpg-audio/metalLatch.ogg` |
| `body_fall_04.wav` | `impact-sounds/impactSoft_heavy_003.ogg, impact-sounds/impactMetal_light_003.ogg, rpg-audio/clothBelt.ogg` |
| `gear_rattle_01.wav` | `rpg-audio/clothBelt.ogg, impact-sounds/impactTin_medium_000.ogg` |
| `gear_rattle_02.wav` | `rpg-audio/clothBelt2.ogg, impact-sounds/impactTin_medium_001.ogg` |
| `gear_rattle_03.wav` | `rpg-audio/clothBelt.ogg, impact-sounds/impactTin_medium_002.ogg` |
| `gear_rattle_04.wav` | `rpg-audio/clothBelt2.ogg, impact-sounds/impactTin_medium_003.ogg` |
| `gear_rattle_05.wav` | `rpg-audio/clothBelt.ogg, impact-sounds/impactTin_medium_004.ogg` |
| `hit_head_01.wav` | `impact-sounds/impactPunch_medium_000.ogg, impact-sounds/impactMetal_light_000.ogg` |
| `hit_head_02.wav` | `impact-sounds/impactPunch_medium_001.ogg, impact-sounds/impactMetal_light_001.ogg` |
| `hit_head_03.wav` | `impact-sounds/impactPunch_medium_002.ogg, impact-sounds/impactMetal_light_002.ogg` |
| `hit_body_01.wav` | `impact-sounds/impactPunch_medium_003.ogg` |
| `slam_01.wav` | `impact-sounds/impactWood_heavy_000.ogg, rpg-audio/bookFlip1.ogg, rpg-audio/metalPot1.ogg` |
| `hit_body_02.wav` | `impact-sounds/impactPunch_medium_004.ogg` |
| `slam_02.wav` | `impact-sounds/impactWood_heavy_001.ogg, rpg-audio/bookFlip1.ogg, rpg-audio/metalPot1.ogg` |
| `paper_pass.wav` | `rpg-audio/bookFlip1.ogg, rpg-audio/cloth1.ogg` |
| `cellar_door.wav` | `rpg-audio/creak1.ogg, rpg-audio/doorClose_1.ogg, rpg-audio/metalLatch.ogg` |
