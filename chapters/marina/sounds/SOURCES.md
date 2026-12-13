# Звуки главы Марины

Файлы собирает `chapters/marina/tools/build_sounds.py`: там видно, какой отрезок взят и как сделан каждый синтез.
Исходных записей в гите нет, игре они не нужны. Чтобы пересобрать звуки, положите записи в `music/Марина`.

## Из записей

| Запись в `music/Марина` | Файл | Где звучит |
|---|---|---|
| попадание на станцию или заход в какуюто комнату | `station_calm` | фон станции, пока есть питание |
| страшноватый, можнокогда свет вырубается | `station_dark` | фон станции в аварию |
| тоже просто звук космоса | `space` | тихий слой под обоими фонами |
| аварийная сигнализация | `alarm` | дважды громко, потом издалека, пока нет питания |
| Резкое отключение электричества | `power_down` | питание пропало |
| Восстановление питания | `power_up` | питание вернулось |
| Отталкивание от металла в невесомости | `push` | толчок от стены и удар о неё |
| Включение терминала | `terminal_on`, `terminal_off` | терминал открылся и закрылся |

Авторы и лицензии записей неизвестны: в названиях файлов их нет. Перед публикацией их нужно узнать.

## Синтез

| Где | Файлы |
|---|---|
| Полёт и руки | `drift`, `grip_*` |
| Приборы | `bioreactor`, `freezer`, `fan`, `power_core`, `centrifuge` |
| Авария | `relay_*`, `spark_*`, `creak_*` |
| Интерфейс | `window_open`, `window_close`, `notice`, `denied`, `button`, `solved`, `failed` |
| Связь с Землёй | `earth_in`, `earth_cut` |
| Приёмник | `radio_noise`, `radio_carrier`, `radio_voice`, `radio_data`, `knob_*`, `channel_lock` |
| Щит | `switch_*`, `breaker_trip`, `reset_crank`, `fans_start` |
| Сепаратор | `flow`, `valve_*`, `sample_ok`, `sample_error`, `shatter`, `countdown`, `new_wave` |
| Биология | `droplet_*`, `freeze`, `mold_*` |
| Сеанс с Землёй | `contact_air`, `contact_pad`, `contact_pulse`, `contact_melody`, `contact_static`, `breath`, `type_key` |

`window_open` и `window_close` сделаны из записи перехода `chapters/transitions/long_ascii`.
Звук QTE общий для всех глав: `core/qte_sounds.gd`.
