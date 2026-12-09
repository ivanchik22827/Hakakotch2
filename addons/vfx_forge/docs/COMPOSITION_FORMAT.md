# JSON-формат: эффекты, композиции, слои

Это технический справочник. Пользовательские шаги — в
[HUMAN_GUIDE.md](HUMAN_GUIDE.md). Правила рандомизатора — в
[RANDOMIZER.md](RANDOMIZER.md).

Источник истины:

- `addons/vfx_forge/catalog.gd` — чтение/валидация/запись;
- `addons/vfx_forge/effects/<id>/spec.json` — параметры эффекта;
- `addons/vfx_forge/composition/player.gd` — проигрывание слоёв;
- `addons/vfx_forge/vfx_effect_node.gd` — runtime-узел.

Версия схемы: **1**.

---

## 1. Effect recipe

```json
{
  "version": 1,
  "type": "<effect_id>",
  "params": {
    "...": "..."
  }
}
```

Требования `catalog.read_recipe()` / `validate_effect_recipe()`:

- `version` — целое 1;
- `type` — ID из каталога (`effects/<id>/spec.json`, где `id == имя папки`);
- `params` — объект (Dictionary);
- для каждого параметра из spec, если он есть в params, значение должно быть
  валидным (curve/gradient проверяются; scene_path проверяется);
- отсутствующие параметры получают default при `setup()` / `make_default_recipe()`;
- неизвестные ключи не запрещены валидатором, но эффект может их игнорировать;
  не используйте их как контракт.

Пример:

```json
{
  "version": 1,
  "type": "zap_arc",
  "params": {
    "start": [0, 1, 0],
    "end": [4, 2, 0],
    "pulse_count": 3,
    "interval": 0.18,
    "width": 0.08,
    "jaggedness": 0.3,
    "color": [0.3, 0.75, 1.0, 1.0]
  }
}
```

---

## 2. Effect spec

Путь: `addons/vfx_forge/effects/<id>/spec.json`.

```json
{
  "id": "my_effect",
  "label": "My Effect",
  "script": "res://addons/vfx_forge/effects/my_effect/effect.gd",
  "parameters": [
    {
      "key": "scale",
      "label": "Scale",
      "type": "float",
      "default": 1.0,
      "min": 0.1,
      "max": 10.0,
      "step": 0.05
    }
  ]
}
```

Обязательные поля:

- `id` — строка, должна совпадать с именем папки;
- `label` — строка для дока;
- `script` — абсолютный `res://` путь; для `<id>` должен быть
  `res://addons/vfx_forge/effects/<id>/effect.gd`;
- `parameters` — массив; каждый элемент — объект с ключами
  `key`, `label`, `type`, `default`, `min`, `max`, `step`.

Допустимые `type`:

| type | default | min/max/step |
|---|---|---|
| `float` | число | числа |
| `int` | число | числа; step обычно 1 |
| `color` | `[r,g,b,a]` | min/max/step относятся к компонентам; default — массив |
| `vector3` | `[x,y,z]` | min/max/step относятся к компонентам; default — массив |
| `scene_path` | строка `res://...` | min/max/step игнорируются |
| `curve` | объект curve | min/max — диапазон y |
| `gradient` | объект gradient | min/max/step игнорируются |

`catalog.read_spec()` проверяет только наличие ключей и допустимый type, а для
curve/gradient — валидность default. Значения min/max/step должны быть
осмысленными; док использует их для SpinBox/Slider.

### Необязательный `preview`

```json
"preview": {
  "radius": 3.6,
  "height": 4.14,
  "center_y": 2.07,
  "scale_param": "scale"
}
```

Каталог его игнорирует; `plugin.gd` использует для кадрирования камеры
предпросмотра. `scale_param` — имя параметра, который масштабирует эффект.
Не удаляйте у `explosion`: без него камера при увеличении scale уезжает вниз.

---

## 3. Composition recipe

```json
{
  "version": 1,
  "type": "composition",
  "layers": [
    {
      "start_time": 0.0,
      "offset": [0.0, 0.0, 0.0],
      "rotation": [0.0, 0.0, 0.0],
      "anchor": "origin",
      "repeat_count": 1,
      "repeat_interval": 0.0,
      "recipe": {
        "version": 1,
        "type": "aoe",
        "params": {
          "radius": 3.6
        }
      }
    }
  ]
}
```

Требования `validate_composition()`:

- `layers` — массив, 1..64;
- каждый слой — объект с `recipe` (объект);
- `start_time` — число >= 0;
- `repeat_count` — целое 1..32;
- `repeat_interval` — число >= 0;
- `offset` — массив ровно из 3 чисел (по умолчанию `[0,0,0]`);
- `anchor` — `origin`, `start` или `end` (по умолчанию `origin`);
- `recipe.version` — 1;
- если `recipe.type == "composition"` — рекурсивная проверка, максимум 8
  уровней;
- иначе — обычная проверка effect recipe.

`rotation` не проверяется валидатором, но `player.gd` читает его как массив из
3 чисел (градусы) и применяет к `rotation_degrees` слоя. Если поля нет — 0.

### Семантика полей

| Поле | Тип | Смысл |
|---|---|---|
| `start_time` | float | Секунды от старта композиции. |
| `offset` | [x,y,z] | Локальное смещение слоя. |
| `rotation` | [x,y,z] | Градусы вокруг origin слоя. |
| `anchor` | string | `origin` — как есть; `start` — сместить так, чтобы `params.start` оказался в offset; `end` — аналогично для `params.end`. |
| `repeat_count` | int 1..32 | Сколько раз проиграть слой. |
| `repeat_interval` | float | Пауза между повторами (от завершения предыдущего). |
| `recipe` | object | Полный effect recipe или вложенная composition. |

`anchor` имеет смысл только для эффектов с параметрами `start`/`end`
(например, `zap`). Для AoE/explosion он просто не меняет позицию.

### Тайминг

- Одинаковый `start_time` — параллельный запуск.
- Разные — последовательность.
- `repeat_interval` отсчитывается после `finished` предыдущего проигрывания,
  а не от старта.
- Композиция завершается, когда все слои завершены; `finished` испускается один
  раз.

---

## 4. Типы значений параметров

### Числа

```json
"radius": 3.6,
"count": 12
```

`int` — целое; `float` — число. Док округляет к step.

### Color

```json
"color": [0.3, 0.75, 1.0, 1.0]
```

RGBA, каждое 0..1. В `spec.json` default тоже массив.

### Vector3

```json
"direction": [0.0, 1.0, 0.5]
```

Ровно 3 числа.

### Curve

```json
{
  "interpolation": "linear",
  "points": [
    { "x": 0.0, "y": 1.0 },
    { "x": 0.25, "y": 0.6 },
    { "x": 1.0, "y": 0.0 }
  ]
}
```

- `interpolation` — только `"linear"` (в текущей версии);
- 2..32 точки;
- `x` в 0..1, по возрастанию;
- `y` — число; диапазон обычно из min/max параметра.

### Gradient

```json
{
  "interpolation": "linear",
  "points": [
    { "position": 0.0, "color": [1.0, 0.5, 0.1, 1.0] },
    { "position": 0.5, "color": [1.0, 0.2, 0.05, 0.8] },
    { "position": 1.0, "color": [0.1, 0.1, 0.1, 0.0] }
  ]
}
```

- 2..32 стопа;
- `position` в 0..1, по возрастанию;
- `color` — RGBA 0..1;
- `interpolation` — только `"linear"`.

### scene_path

```json
"scene_path": "res://effects/my_pulse.tscn"
```

- должен начинаться с `res://`;
- расширение `.tscn` или `.scn`;
- файл должен существовать и быть `PackedScene`;
- путь должен быть внутри текущего проекта (проверка через
  `ProjectSettings.globalize_path`).

В доке есть кнопка **Choose…** с FileDialog по `res://`.

---

## 5. Валидация и сохранение

### Открытие

`catalog.read_recipe(path)`:

- парсит JSON;
- проверяет version/type/params;
- для композиции — `validate_composition`;
- для эффекта — `validate_effect_recipe`;
- возвращает `{ok:true, recipe:...}` или `{ok:false, error:"..."}`.

Док показывает `error` в статусе.

### Сохранение

`catalog.write_recipe(path, recipe)` пишет:

```text
JSON.stringify(recipe, "\t") + "\n"
```

- отступ — таб;
- завершающий перевод строки;
- файл перезаписывается.

`catalog.validate_save_path(path)` запрещает сохранять в
`addons/vfx_forge/effects/**` (это spec-директория). Сохраняйте рецепты в
`addons/vfx_forge/recipes/**` или в свою папку проекта.

### Runtime

`VFXForgeEffectNode` читает JSON через `FileAccess`:

- `recipe_path` должен быть `res://...`;
- JSON должен попасть в экспорт (non-resource filter);
- `parameter_overrides` накладываются на копию params;
- для composition вызывается `validate_composition`, для эффекта —
  `validate_effect_recipe`.

---

## 6. Примеры

### Простой эффект

```json
{
  "version": 1,
  "type": "aoe",
  "params": {
    "radius": 3.6,
    "duration": 0.84,
    "height": 1.25,
    "color": [1.0, 0.31, 0.075, 0.95]
  }
}
```

### Композиция с задержкой и повтором

```json
{
  "version": 1,
  "type": "composition",
  "layers": [
    {
      "start_time": 0.0,
      "offset": [0, 0, 0],
      "anchor": "origin",
      "repeat_count": 1,
      "repeat_interval": 0.0,
      "recipe": {
        "version": 1,
        "type": "aoe",
        "params": { "radius": 3.6, "duration": 0.84 }
      }
    },
    {
      "start_time": 0.18,
      "offset": [0, 0.85, 0],
      "anchor": "start",
      "repeat_count": 2,
      "repeat_interval": 0.34,
      "recipe": {
        "version": 1,
        "type": "zap",
        "params": {
          "start": [0, 0.85, 0],
          "end": [4.2, 1.25, 0],
          "pulse_count": 1,
          "pulse_duration": 0.17
        }
      }
    }
  ]
}
```

### Вложенная композиция

```json
{
  "version": 1,
  "type": "composition",
  "layers": [
    {
      "start_time": 0.0,
      "offset": [0, 0, 0],
      "repeat_count": 1,
      "recipe": {
        "version": 1,
        "type": "composition",
        "layers": [
          {
            "start_time": 0.0,
            "offset": [0, 0, 0],
            "recipe": {
              "version": 1,
              "type": "pulse_ring",
              "params": {}
            }
          }
        ]
      }
    }
  ]
}
```

Вложенность глубже 8 запрещена. Не делайте циклических ссылок; JSON их всё равно
не поддерживает, но структура может быть бессмысленно глубокой.

---

## 7. Проверки

- Откройте JSON в доке VFX Forge: он показывает ошибку, если схема невалидна.
- Для нового эффекта проверьте, что он появился в **Effects**, и нажмите
  **Play Preview**.
- Для композиции выберите слой и проверьте тайминг/смещения в предпросмотре.
- Проверьте editor-load проекта:

```powershell
godot --headless --editor --path <project> --quit-after 15
```

Ошибки парсинга `plugin.gd`/`catalog.gd` видны в **Output/Errors**. Отдельного
тестового проекта в пакете нет: аддон проверяется в вашем host-проекте.

---

## 8. Частые ошибки

| Ошибка | Причина |
|---|---|
| `Recipe must match version 1...` | Нет `version:1` или `params` не объект. |
| `Recipe type is not present...` | Нет `effects/<type>/spec.json` или `id` не совпадает с папкой. |
| `Layer N offset must be a three-number array.` | offset не массив из 3 чисел. |
| `Layer N anchor must be origin, start, or end.` | Опечатка в anchor. |
| `A composition must contain 1–64 layers.` | Пустая/слишком большая композиция. |
| `Parameter ... must use a linear curve...` | Кривая не 2..32 точки/не по порядку/не linear. |
| `Recipe scene_path must reference...` | Сцена не существует/вне проекта/не PackedScene. |
| `Choose a JSON file path outside...` | Пытаетесь сохранить в `effects/**`. |
| В экспорте JSON не найден | Не добавлен `*.json` в non-resource filter. |

---

## 9. Правила для агентов

- Не меняйте `version` и не вводите новые top-level поля без необходимости.
- Не переименовывайте `type`/`id`; это ломает рецепты и сцены.
- Все новые параметры — сначала в `spec.json`, потом в `effect.gd`.
- Новые рецепты проверяйте `catalog.read_recipe()` или smoke test.
- Не сохраняйте рецепты в `effects/**`; только в `recipes/**` или папку проекта.
- Для runtime `recipe_path` — `res://...json`; для экспорта — фильтр `*.json`.
- Не трогайте `preview` metadata у explosion без теста камеры.
