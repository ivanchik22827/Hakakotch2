# Мужик и партизанка

Добавь на карту [mujik_character.tscn](mujik_character.tscn) или [partizanka_character.tscn](partizanka_character.tscn). Корень — CharacterBody3D у ног. Оставь масштаб 1. Модель смотрит вдоль локальной +Z.

Обе сцены стартуют в `idle`. В скрипте корня получи playback и вызывай `travel` при смене состояния.

```gdscript
extends CharacterBody3D

@onready var playback: AnimationNodeStateMachinePlayback = $AnimationTree.get("parameters/playback")

func set_pose(moving: bool, crouched: bool) -> void:
    var state := "walk" if moving else "idle"
    playback.travel("crouch_" + state if crouched else state)
```

| Состояние | Клип |
|---|---|
| `idle` | Idle Веры |
| `walk` | Crouched Walking Веры |
| `crouch_idle` | idle партизана |
| `crouch_walk` | move партизана |
| `run` | run партизана (`civil_extra.res`, 3,7 м/с) |

Переходы занимают 0,22 с, смена стойки — 0,35 с. Дерево меняет высоту и положение капсулы Collision. Перед подъёмом проверь свободное место над головой.

Клипы играют на месте. Поворот, velocity, гравитацию и move_and_slide() задаёт контроллер локации. Общие ресурсы — locomotion.tres и locomotion.res. Текстуры берутся из Artemiy/Mujik и Artemiy/Partizanka.
