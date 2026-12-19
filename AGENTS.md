# AGENTS.md — Конвенции проекта LastCut

## Стек и окружение
- **Движок:** Godot 4.7.2 (Mobile renderer; GDScript-код совместим с Godot 4.3+)
- **Язык:** GDScript со строгой статической типизацией (включены предупреждения-ошибки для `untyped_declaration`, `unsafe_property_access`, `unsafe_method_access`, `unsafe_call_argument`)
- **Целевая платформа:** Android (тестирование также на Windows ПК)
- **Тесты:** встроенный headless-раннер на `SceneTree` (без сторонних аддонов), расположен в `res://tests/`
- **Локальный бинарник Godot (`$env:GODOT_BIN`):**
  `D:\User\Загрузки\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`

## Структура каталогов
- `res://scenes/` — сцены (`.tscn`): уровень, игрок, HUD, объекты-улики
- `res://scripts/core/` — ядро, константы/перечисления, `CharacterProfile`, `CharacterSwitcher`, `InputActions`, `TestArena`
- `res://scripts/player/` — контроллер FPS-персонажа и агрегация ввода
- `res://scripts/abilities/` — базовый класс/интерфейс способности и реализации (`ColdCalculationAbility`, заглушка для 2-го персонажа)
- `res://scripts/ui/` — виртуальный джойстик, сенсорный обзор, HUD
- `res://resources/` — ресурсы профилей персонажей (`.tres`) и общие материалы/окружение
- `res://tests/` — юнит- и сценовые автотесты (headless)

## Команды (Windows PowerShell 5.1)
```powershell
$GODOT = "D:\User\Загрузки\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
# 1. Обновление кэша классов и импорт ресурсов (обязательно после добавления/переименования .gd/.tscn/.tres/.svg)
& $GODOT --headless --path . --import

# 2. Запуск автотестов (headless)
& $GODOT --headless --path . --script res://tests/run_tests.gd

# 3. Smoke-проверка загрузки и работы главной сцены
& $GODOT --headless --path . --quit-after 5
```

## Правила репозитория
- Перед написанием кода сверяться со `SPEC.md` и `PLAN.md`.
- Строгая типизация обязательна во всех `.gd` файлах (явные типы переменных, аргументов, возвращаемых значений, типизированные `Array[T]`, `class_name` для публичных компонентов).
- Соблюдать TDD: сначала падающий тест (Red), затем минимальная реализация (Green), затем рефакторинг (Refactor).
- Обновлять `PROGRESS.md` после каждого завершённого шага.
- Делать атомарный `git commit` после прохождения проверок на каждом шаге плана.
