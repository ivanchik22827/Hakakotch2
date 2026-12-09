# Инструкции для ИИ-агентов

## Назначение

Godot 4 editor add-on для работы с локальными shader-ресурсами. Исходный README заявляет Godot 4.3+ и проверку на Godot 4.7.2; не предполагайте проверку каждой версии. Аддон не скачивает контент.

## Точки входа

- `addons/shader_manager/plugin.cfg`: метаданные плагина, версия 1.0.0, указывает `plugin.gd`.
- `addons/shader_manager/plugin.gd`: `EditorPlugin`; `_enter_tree()` создаёт dock, `_exit_tree()` удаляет его. Загружает dock через `res://addons/shader_manager/shader_manager_dock.gd`.
- `addons/shader_manager/shader_manager_dock.gd`: построение UI и вся логика. `setup()` получает `EditorInterface` и `EditorUndoRedoManager`.
- `addons/shader_manager/library/*.gdshader`: 12 оригинальных standalone demo shaders. Они появляются автоматически, так как `_scan_dir("res://")` индексирует проект рекурсивно.

Ключевые функции: `_rescan`, `_scan_dir`, `_get_details`, `_filter_entries`, `_load_entry`, `_update_preview`, `_edit_parameters`, `_save_material`/`_save_to_path`, `_apply_to_selection`, `_import_local_files`, `_collect_dependencies`, `_import_zip`, `_write_bytes`.

## Контракт и поведение

- Индекс: `.gdshader`, `.tres`, `.res`; resource включается только если `ResourceLoader.load()` возвращает `ShaderMaterial`.
- Тип определяется регулярным выражением для `shader_type <word>` в `Shader.code`.
- Теги — комментарий `// tags: tag1, tag2`; фильтр требует все введённые теги.
- При выборе Shader создаётся новый `ShaderMaterial`; существующий `ShaderMaterial` загружается как `duplicate(true)`. Результат временный до сохранения.
- Локальный импорт копирует исходники и распознанные текстовые зависимости в `res://shader_library/imported/<common-root-name>/`. Распознаются `#include "..."` и `path="..."`.
- ZIP-контент попадает в `res://shader_library/imported/<zip-basename>/`; небезопасные пути пропускаются, типы файлов не фильтруются. Повторный импорт может перезаписать одноимённые файлы.
- Preview: только `canvas_item` и `spatial`. Apply: один выбранный `CanvasItem.material` или `GeometryInstance3D.material_override`, операция через `EditorUndoRedoManager`.

## Изменения и проверка

Не перемещайте entry scripts без коррекции `preload`. Не включайте `.godot`, пользовательские project metadata, секреты или сторонний контент без подтверждённых прав передачи. Для отсутствующих ассетов объясните получение у оригинального автора и импорт вместе с зависимостями.

Перед передачей проверьте путь `plugin.cfg`, preload dock, включение плагина в чистом проекте и Output на ошибки скриптов. Для smoke-check используйте только временные локальные `.gdshader` и совместимые узлы; не кладите тестовые данные в архив. Ожидаемое содержимое командного ZIP: `addons/shader_manager/` (с `library/`), `README.md`, `MANUAL_RU.md`, `AGENTS.md`. Не приписывайте примерам происхождение или лицензию сторонних паков из исследовательского каталога.
