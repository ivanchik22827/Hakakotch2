VFX Package v0.1.0
==================

Что внутри:
  vfx_pack_manager/  — плагин VFX Pack Manager без паков
  packs/             — 20 паков, 318 эффектов (~347 МБ)
  01_ИНСТРУКЦИЯ_ЧЕЛОВЕК.txt
  02_ИНСТРУКЦИЯ_АГЕНТ.md

Godot-проекта в архиве НЕТ.

Быстрый старт:
  1. Создай или открой пустой проект в Godot 4.7.2.
  2. Скопируй папку vfx_pack_manager в addons/ проекта.
     Папка должна называться именно vfx_pack_manager.
  3. Скопируй папку packs в addons/vfx_pack_manager/packs.
  4. Project → Project Settings → Plugins → включи VFX Pack Manager.
  5. Перезапусти Godot и дождись импорта ассетов (~347 МБ).

Git:
  addons/vfx_pack_manager/packs/ — локальная библиотека, НЕ коммить.
  Используемые эффекты копируются в res://vfx_baked/ и коммитятся.
  Добавь в .gitignore:
      .godot/
      addons/vfx_pack_manager/packs/
      *.zip
      *.7z
      *.rar

Подробности — в 01_ИНСТРУКЦИЯ_ЧЕЛОВЕК.txt.
Для ИИ-агента — 02_ИНСТРУКЦИЯ_АГЕНТ.md.
