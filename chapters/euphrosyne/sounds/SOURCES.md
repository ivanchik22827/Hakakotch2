# Звуки главы Евфросинии

Файлы собирает `chapters/euphrosyne/tools/build_sounds.py`: там видно, какой отрезок взят и что с ним сделано.
Исходных записей в гите нет, игре они не нужны. Чтобы пересобрать звуки, положите записи в `music/Ефросиня`.

| Запись (freesound.org) | Что из неё сделано |
|---|---|
| 161925, dobroide, village morning | `village_morning`, `village_day`, `village_school`, петухи `rooster_*`, птицы `bird_*`, `sparrow_01`, `swift_01` |
| 258094, joedeshon, classroom ambiance | `school_room` |
| 325134, mokoloko, writing with scissors | `writing_*`, `school_writing`, скольжение в `board_slide` |
| 414554, kessir, wooden spinning wheel | `loom_work`, `loom_weave` |
| 486178, craigsmith, men and women talking quickly | `crowd`, `crowd_shout` |
| 811536, designerschoice, small pile of twigs | `wood_knock_*`, стук в конце `board_slide` |

Номера и авторы взяты из названий файлов. Лицензии перед публикацией нужно проверить на freesound.org.

Синтезированы: `bell`, `task_done`, `years_later`, `wind_leaves`, `rope_pull`.
`rupture` — переход в первую сцену (`transitions/immersion_cut.gd`), сведённый в один файл.
Шаги, огонь, ткань, далёкие собаки и сбои «НИТИ» — файлы главы Веры, их источники в `chapters/vera/sounds/*/SOURCES.md`.
Звук QTE общий для всех глав: `core/qte_sounds.gd`.
