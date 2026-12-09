# VFX Forge 1.0.0

Чистый архив: **только аддон VFX Forge и документация к нему**. Без стартового
проекта, демо-сцен и тестов.

VFX Forge — editor-плагин для Godot 4, который добавляет док с каталогом
эффектов, предпросмотром, редактированием параметров, композициями из слоёв,
детерминированным рандомизатором и runtime-узлом эффекта.

## Что внутри

```
addons/vfx_forge/            сам аддон
  plugin.gd                  EditorPlugin + док
  catalog.gd                 каталог, валидация и запись JSON
  vfx_effect_node.gd         runtime-узел эффекта
  composition/               слои, проигрывание, randomizer
  effects/                   эффекты и spec.json
  recipes/                   готовые JSON-рецепты
  surface/                   surface reactions helper
  README.md                  экспорт JSON

docs/
  HUMAN_GUIDE.md             руководство для человека
  COMPOSITION_FORMAT.md      формат JSON: эффекты, композиции, слои
  RANDOMIZER.md              режимы и правила рандомизатора
  AI_PROMPTS_RU.md           готовые промпты для ИИ-агентов

AGENTS.md                    технические правила для coding-агентов
CHANGELOG.md                 история изменений
VERSION                      версия аддона
README.md                    этот файл
```

## Требования

- Godot **4.7.x** (проверено на 4.7.2).
- GDScript; C# и Mono не обязательны.
- 3D-проект. Эффекты рассчитаны на 3D.
- GL Compatibility — проверенный рендерер. Forward+ может работать, но в этом
  пакете отдельно не проверялся.
- Внешние ассеты и autoload не нужны.

## Установка

1. Скопируйте папку `addons/vfx_forge` в свой Godot-проект:
   `ваш_проект/addons/vfx_forge`.
2. Откройте **Project → Project Settings → Plugins**.
3. Найдите **VFX Forge** и включите **Enable**.
4. В редакторе появится вкладка **VFX Forge**. Если её нет — проверьте
   **Output/Errors**, там должна быть причина (обычно ошибка парсинга
   `plugin.gd`), затем перезапустите редактор.
5. Плагин хранит включение в `project.godot`:

   ```ini
   [editor_plugins]
   enabled=PackedStringArray("res://addons/vfx_forge/plugin.cfg")
   ```

## Быстрый старт

1. Откройте любую 3D-сцену проекта.
2. Выберите эффект в списке **Effects**.
3. Нажмите **Play Preview** — эффект играет в SubViewport.
4. Меняйте параметры: предпросмотр обновляется.
5. **Recipes** — готовые JSON-рецепты. Откройте любой, чтобы посмотреть
   параметры или композицию.
6. **Add Layer** добавляет текущий эффект в композицию.
7. **Save variant…** сохраняет рецепт или композицию в JSON.
8. **Randomize** открывает окно рандомизации слоёв.

Подробные шаги: [docs/HUMAN_GUIDE.md](docs/HUMAN_GUIDE.md).

## Документация

- [docs/HUMAN_GUIDE.md](docs/HUMAN_GUIDE.md) — установка, док, эффекты,
  композиции, randomizer, runtime, экспорт, ошибки.
- [docs/COMPOSITION_FORMAT.md](docs/COMPOSITION_FORMAT.md) — JSON-формат
  эффектов, композиций и параметров.
- [docs/RANDOMIZER.md](docs/RANDOMIZER.md) — режимы, seed, симметрия центра,
  Undo.
- [docs/AI_PROMPTS_RU.md](docs/AI_PROMPTS_RU.md) — готовые промпты для
  ИИ-агентов.
- [AGENTS.md](AGENTS.md) — технические правила для coding-агентов (English).
- [addons/vfx_forge/README.md](addons/vfx_forge/README.md) — экспорт JSON.

## Экспорт

`VFXForgeEffectNode` читает рецепт через `FileAccess`, поэтому JSON не попадает
в PCK автоматически. В каждом export preset добавьте `*.json` в
**Resources → Filters to export non-resource files/folders**:

```ini
include_filter="*.json"
```

Это нужно и для runtime-рецептов, и для `spec.json` эффектов.

## Важно

- Пакет не содержит `project.godot`; это именно аддон, а не готовый проект.
- Визуальное качество и производительность зависят от вашего проекта, камеры,
  рендерера и GPU.
- UI дока на английском; человеческая документация — на русском.
