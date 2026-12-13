# Источники и обработка

Все результаты — PCM WAV 48 кГц, 16 бит, моно, пик около −3 dBFS. Записи — кандидаты, художественное прослушивание не выполнено.

- `breath_run`, `breath_recover_*`, `breath_pain_*`: mikeask, [Breathing Tired](https://opengameart.org/content/breathing-tired), [исходный WAV](https://opengameart.org/sites/default/files/breathing%20tired.wav), CC0. Автор описывает запись как усталое дыхание после бега; пол исполнителя не указан. Все варианты получены из одной трёхсекундной записи, поэтому они не независимы, а `breath_pain` лишь приблизительная замена без подтверждённого стона. В loop концы сглажены; бесшовность нужно проверить на слух.
- `dog_far_*`: Brandon Morris, [Dog barking mono](https://opengameart.org/content/dog-barking-mono), лицензия CC0 из предложенных автором вариантов; [исходный WAV](https://opengameart.org/sites/default/files/dog_barking_mono.wav). Обрезка, низкочастотный фильтр для отдаления; оба варианта из одной записи, эхо не добавлялось.
- `metal_creak_*`: stephan, [Rusty metal door clasp 02](https://commons.wikimedia.org/wiki/File:Rusty_metal_door_clasp_02.ogg), public domain (PDSounds). Четыре фрагмента одной записи ржавого металлического замка.
- `shutter_bang_*`: rubberduck, [100 CC0 metal and wood SFX](https://opengameart.org/content/100-cc0-metal-and-wood-sfx), CC0, `wood_slam_01..03.ogg` + `metal_sheet_01..03.ogg`. Деревянный удар и металлический лист сведены вместе; звук стекла не добавлен.

Все источники декодированы ffmpeg; обрезка, микширование, сглаживание концов и нормализация выполнены отдельно.
