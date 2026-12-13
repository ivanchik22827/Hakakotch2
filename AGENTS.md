# Инструкции для ИИ-агентов

Проект: Godot 4.7 (Forward Plus, Jolt Physics). План работ: `godot_hackathon_plan.md`.

## Godot MCP (обязательно перед работой)

Для связи агента с живым редактором Godot используется аддон **Godot AI**
([hi-godot/godot-ai](https://github.com/hi-godot/godot-ai)).

- **Версия: 4.5.3** (релиз `v4.5.3`, 2026-12-07)
- Папка `addons/godot_ai/` **в git не хранится** (она в `.gitignore`), поэтому её нужно скачать самому.
- Плагин уже включён в `project.godot` (`[editor_plugins]`).
- Требуется Godot 4.7+ и [uv](https://docs.astral.sh/uv/getting-started/installation/).

### Установка / обновление до зафиксированной версии

Если папки `addons/godot_ai/` нет или версия в `addons/godot_ai/plugin.cfg` не `4.5.3`, выполните из корня проекта (нужен `gh`):

```bash
gh release download v4.5.3 -R hi-godot/godot-ai --pattern 'godot-ai-v4-plugin.zip' --pattern 'godot-ai-v4-plugin.manifest.json' --dir /tmp/godot-ai --clobber
# проверьте sha256 архива по полю asset.sha256 в manifest.json
unzip -o /tmp/godot-ai/godot-ai-v4-plugin.zip -d .
```

Эталонный sha256 для `godot-ai-v4-plugin.zip` v4.5.3:
`dd402f16f0647fd41799a5932cd1979c4e9a399542d3847aac406c5f0aac648e`

Не распаковывайте новую версию поверх старой вручную при смене версии: обновляйте кнопкой **Update** в доке Godot AI.

### Подключение клиента

1. Откройте проект в Godot 4.7+ (плагин включится сам; иначе Project → Project Settings → Plugins → Godot AI).
2. В доке **Godot AI** нажмите **Configure** напротив своего клиента (Claude Code, Codex, Cursor и др.).
3. Запускайте агента из папки проекта и перезапустите его, если MCP не появился.

## Скилы

Для Godot-задач используйте скилы из пака `godot-skills-pack` (46 скилов: GDScript, физика, UI, шейдеры, мультиплеер и т. д.).
Они ставятся в каталог скилов агента установщиком пака (`install.ps1 -Agent claude|cursor|agents`).

## Правила

- Не коммитьте `addons/godot_ai/`.
- Изменение версии MCP отражайте в этом файле.
- Переходы между меню и главами, сохранение (`user://save.json`), пауза, клавиша «дальше» и время показа реплик — через `core/game.gd` (автозагрузка `Game`). Таймеры в главах создавайте так, чтобы они вставали на паузу: `create_timer(x, false)`, а покадровые циклы — через `await Game.frame()`.
- Качество графики задаётся только через `core/graphics_settings.gd` и действует на все основные сцены. Правила, замеры и планы: `docs/optimization.md`.
