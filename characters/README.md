# Персонажи и NPC для локации

Godot 4.7. Для карты бери `*_character.tscn`. Соседние `*_preview.tscn` запускаются через F6 для проверки. Клавиши тестовых стендов и квестовые события на карту автоматически не переносятся.

| Персонаж | Сцена | Логика |
|---|---|---|
| Вера | [vera_character.tscn](vera/vera_character.tscn) | [vera_character.gd](vera/vera_character.gd) |
| Противник | [nacik_character.tscn](nacik/nacik_character.tscn) | [nacik_character.gd](nacik/nacik_character.gd) |
| Партизан | [partizan_character.tscn](partizan/partizan_character.tscn) | [partizan_character.gd](partizan/partizan_character.gd) |
| Связной, советский солдат | [courier_character.tscn](courier/courier_character.tscn) | [courier_character.gd](courier/courier_character.gd) |

У всех четырёх корень `CharacterBody3D`, коллизия `Collision`, модель под `Facing`. Ставь корень на пол с коллизией, масштаб 1. Клипами управляет `AnimationTree`. Действия запускай через скрипт персонажа.

## Вера

Внутри уже есть камера, прицел и захват мыши. WASD — движение, Shift — бег, ПКМ — прицеливание, пробел при зажатой ПКМ — встать на колено, ЛКМ при ПКМ — выстрел. Ввод опрашивается напрямую. Взаимодействие по E и блокировку управления на время диалогов реализует локация.

`fired(hit: Dictionary)` приходит при попадании. Объект — `hit.get("collider")`. `play_hit()`, `die()` и `reload(duration)` играют клипы из [vera_extra.res](vera/vera_extra.res) (печёт [bake_character_clips.gd](../chapters/vera/tools/bake_character_clips.gd)).

## Противник

Задай `target_path` относительно NPC или вызови `enemy.set_target(vera)`. Для автопоиска добавь Веру в группу `player`. С `auto_engage = true` NPC сам преследует цель, ищет укрытия и меняет позицию. Для ручного управления отключи этот флаг и используй `set_move_direction()`, `set_crouching()`, `set_aiming()`.

**Урон подключает локация.** У самостоятельных Веры и противника нет своего HP и `take_damage()`. Противник вызывает `take_damage(damage)` у объекта, если метод есть, затем испускает `fired(hit)`. Не начисляй урон дважды. При гибели вызови `enemy.die()`. Сигнал `died(kind: StringName)` приходит в конце анимации, коллизия тела остаётся.

## Партизан

Поставь в центре баррикады лицом по локальной +Z. Секции идут вдоль локальной X, `available_sections = [-1, 0, 1]`, шаг `section_spacing` по умолчанию 2 м. Центр фиксируется при входе в сцену. В `player` укажи Веру.

- После разговора вызови `start_support()`. До этого партизан сидит и ждёт.
- Каждые 3,5–7 с (`pause_seconds`) выбирает паузу, смену секции или бросок. `throw_released(at: Vector3)` передаёт мировую позицию заглушки.
- После гибели последнего противника вызови `finish_support()`. Партизан встанет, отдаст честь игроку и убежит.

## Связной

Ждёт в idle. Для подсказки проверь этап задания и `courier.can_receive(vera)`. Радиус `handover_radius` по умолчанию 2,2 м. По E или после диалога вызови `courier.hand_over(vera)`. При успехе метод вернёт `true` и сразу испустит `received` один раз. Затем связной отдаст честь и убежит. Подпишись на сигнал до вызова метода.

**Выход обоих союзников.** Каждому назначь `exit_marker` — отдельный `Marker3D` на карте вне видимости игрока. Оставь до него ровный пол и свободный проход. NPC бегут напрямую без поиска пути. На выходе скрываются, отключают коллизию и испускают `escaped`.

## Если работаешь в готовой главе

- В главе Веры все модели уже стоят через обёртки [chapters/vera/actors](../chapters/vera/actors): контроллеры моделей там выключены, анимации ведут скрипты главы. Ниже — заметки для других сцен.
- [Глава Веры](../chapters/vera/vera.gd) уже управляет `Player`, `CamRig` и HUD. У [игрока главы](../chapters/vera/scripts/player.gd) другие сигналы и есть здоровье. `Allies/Partisan`, `ContactMan`, `Man` и `Woman` используют [ally.gd](../chapters/vera/scripts/ally.gd) с `face_point()`, `pose()`, `walk_to()` и `walk_path()`. При замене связного адаптируй `_s_contact()`, назначь `Marks/ContactExit` и согласуй радиус взаимодействия главы (2,6 м) с `handover_radius`. Старую последовательность салюта и ухода замени вызовом `hand_over(player)`.
- [Враги](../chapters/vera/scripts/enemy.gd) и [патрули](../chapters/vera/scripts/patrol.gd) главы передают в `died` сам узел. При замене на Nacik адаптируй обработчики и физические слои по [detect.gd](../chapters/vera/scripts/detect.gd).
- [Глава Ефросиньи](../chapters/euphrosyne/euphrosyne_chapter.gd) использует `Actors/Player` с [собственным контроллером](../chapters/euphrosyne/scripts/player.gd). Остальные актёры собраны на [npc.tscn](../chapters/euphrosyne/npc.tscn) и [npc.gd](../chapters/euphrosyne/scripts/npc.gd). Модель и стартовую позу задают `character_scene` и `start_pose`. Для появления вместе с коллизией используй `set_present()`, для постановки — `face_toward()`, `set_speaking()`, `gesture()` и `await npc.walk_path(points)`.
