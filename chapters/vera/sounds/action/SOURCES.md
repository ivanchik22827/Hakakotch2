# Источники и обработка звуков

Все WAV: моно, 44 100 Гц, PCM 16 бит, пик −3 dBFS. Начало подрезано до сигнала, конец плавно затухает. Файлы сведены для игры; требуется прослушивание в сцене и художественная оценка.

## Источники

- The Free Firearm Sound Library, авторы Ben Jaszczak, Brian Nelson, Kevin Heras и Matthew Nanney, CC0 1.0: https://opengameart.org/content/the-free-firearm-sound-library. Использованы подготовленные фрагменты из https://github.com/yegors/hard-lines/tree/main/public/audio: `p226-report-0..2.wav`, `p226-tail-0..1.mp3`, `sg-report-0..1.wav`, `sg-tail-0..1.mp3`; происхождение фрагментов: https://github.com/yegors/hard-lines/blob/main/public/audio/README.md.
- Kenney Impact Sounds, CC0 1.0: https://kenney.nl/assets/impact-sounds — удары по металлу, дереву, стеклу и камню.
- Kenney RPG Audio, CC0 1.0: https://kenney.nl/assets/rpg-audio — `metalClick`, `metalLatch`, `beltHandle1`.
- Kenney Sci-Fi Sounds, CC0 1.0: https://kenney.nl/assets/sci-fi-sounds — `explosionCrunch_000..004`. Архивы Kenney получены из https://github.com/GeorgeQLe/assets-sfx-combat; лицензии находятся в `LICENSES/` этого репозитория.
- Текст CC0: https://creativecommons.org/publicdomain/zero/1.0/.

## Сведение

- `pistol`: отдельные записи пистолета с тихим натурным хвостом, небольшая вариация скорости; четвёртый вариант повторно использует первую запись. `rifle`: две записи с вариацией скорости и натурными отражениями; это приближение, не запись исторической винтовки. `pistol_final`: пистолет с короткими повторными отражениями.
- `empty`, `pistol_cock`, `reload`: механические щелчки и движение ремня; в перезарядке события скомпонованы заново. `casing_pistol`: металлический удар с затухающими повторами; `grenade_land`: дерево и металл с подскоками.
- `grenade_blast`, `explosion`, `truck_blast`: замедленные выстрелы в сочетании с Kenney explosionCrunch и каменными ударами. `shell_far`, `rumble_far`: приглушённые и повторённые фрагменты explosionCrunch. Это стилизованные приближения, не документальные записи взрывов; Kenney исходно относит эти фрагменты к научно-фантастическому набору.
- `collapse`, `debris_settle`: монтаж ударов по камню и дереву; `truck_crash`: удары по металлу и стеклу. В обвале нет отдельной записи скрипа балок и оседания пыли.

`bullet_whizz` отсутствует: подходящий источник с проверенной лицензией не найден. Источники не дают полноценного разнообразия самостоятельных дублей: часть вариантов отличается скоростью и монтажом. Отдельной аудиторской проверки на слух и проверки в Godot не проводилось.
