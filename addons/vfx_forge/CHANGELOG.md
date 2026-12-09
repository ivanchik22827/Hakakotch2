# Changelog

## 1.0.0 — 2026-12-09

Чистый пакет аддона VFX Forge: только аддон и документация к нему.

### Возможности

- Док VFX Forge с фильтром эффектов, предпросмотром и параметрами.
- Предпросмотр следует выбору: эффект → эффект, слой композиции → композиция.
- Композиции: слои, тайминг, offset/rotation/anchor, повторы, reorder, remove.
- Randomizer: Shape/Position/Overall, Selected/All, strength, spread,
  time spread, seed, re-roll, Undo, симметричная раскладка с сохранением центра.
- Сохранение вариантов, открытие JSON, Add to Scene (через сохранённый JSON).
- Runtime `VFXForgeEffectNode`: `recipe_path`, `play_on_ready`, `start`/`end`,
  `parameter_overrides`, `swap_recipe`, `finished`.
- Explosion preview metadata: камера учитывает `scale` и держит центр.
- Surface reactions helper в `addons/vfx_forge/surface`.

### Исправления/уточнения

- Add to Scene корректно берёт `params` у композиции (не падает на отсутствующем
  `params`) и называет узел по типу рецепта.
- Док расширен до 580×620 минимум; список эффектов 220+; фильтр и tooltips.
- Randomizer сохраняет горизонтальный центр при раскладке всех слоёв.
- Документация разделена: человеческое руководство, формат JSON, randomizer,
  промпты для ИИ; `AGENTS.md` — технические правила для агентов.

### Ограничения

- Визуальное качество и производительность не проверялись на всех GPU;
  headless-проверки не рендерят картинку.
- Пакет не содержит `project.godot`, демо-сцен и тестового проекта.
- Экспорт нужно настраивать самостоятельно: обязательно `*.json` в
  non-resource filters.
- UI дока на английском; человеческая документация — на русском.
