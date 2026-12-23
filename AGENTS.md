# AGENTS.md — Конвенции проекта LastCut

## Стек и окружение
- **Движок:** Godot 4.7.2 (Mobile renderer; GDScript-код совместим с Godot 4.3+)
- **Язык:** GDScript со строгой статической типизацией (включены предупреждения-ошибки для `untyped_declaration`, `unsafe_property_access`, `unsafe_method_access`, `unsafe_call_argument`)
- **Целевая платформа:** Android (тестирование также на Windows ПК)
- **Тесты:** встроенный headless-раннер на `SceneTree` (без сторонних аддонов), расположен в `res://tests/`
- **Локальный бинарник Godot (`$env:GODOT_BIN`):**
  `D:\User\Загрузки\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`
- **Удалённый репозиторий:** `https://github.com/Ali-bit-bot-ux/LastCut` (`origin`)

## Структура каталогов
- `res://scenes/` — сцены (`.tscn`): главное меню (`main_menu.tscn`), Глава 1 «Причал №4» (`chapter_1_pier4.tscn`), Глава 2 «Мотель "Север"» (`chapter_2_motel_north.tscn`), Глава 3 «Закрытый лот» (`chapter_3_auction.tscn`), Глава 4 «Черная смена» (`chapter_4_bank_archive.tscn`), Глава 5 «Последняя доля» (`chapter_5_penthouse.tscn`), финалы (`endings/`), тестовая арена (`test_arena.tscn`), персонажи, охранник, интерактивные объекты, HUD, улики
- `res://scripts/core/` — ядро, константы/перечисления, `CharacterProfile`, `CharacterSwitcher`, `CharacterModelSetup`, `CharacterAnimator`, `InputActions`, `RadioDialogueManager`, `HeistPlanData`, `TestArena`, `StoryChapter` (общая база глав), `Chapter1Pier4`, `Chapter2MotelNorth`, `Chapter3Auction`, `Chapter4BankArchive`, `Chapter5Penthouse`, `EndingCatalog`, `CutsceneActor`, `StoryState` (autoload `StoryStateService`), `SaveSystem`, `ChapterCatalog`, `CutsceneManager`, `GameSettings` (autoload `SettingsService`), `GraphicsPreset`, `AdaptiveResolution`, `UpgradeCatalog`, `LoadoutUpgrades`, `Atmosphere` (погода и вид камеры)
- `res://scripts/player/` — контроллер FPS-персонажа, фокус на `Interactable` и агрегация ввода
- `res://scripts/abilities/` — базовый класс способности и реализации (`ColdCalculationAbility`, `BluffAbility`)
- `res://scripts/interactables/` — базовый `Interactable`, щиток, заклинившая дверь, целевой кейс, камеры, `TimedInteractable`, `SecurityDoorInteractable`, `StoryNote`
- `res://scripts/ai/` — ИИ охранника (`GuardAI` FSM), ИИ-напарника (`PartnerAI`), выход из застреваний (`NavSteering`) и построение NavMesh (`NavMeshBuilder`)
- `res://scripts/combat/` — здоровье/ранение (`HealthComponent`), боевка (`CombatController`), эффекты выстрелов (`ShotEffects`, `OneShotEffect`) и шум (`NoiseSystem`)
- `res://scripts/endings/` — постановка трёх финалов (`EndingStage` и наследники)
- `res://scripts/audio/` — процедурная аудио-система `AudioManager` (autoload, `AudioStreamWAV` + слоты `.ogg`/`.wav`)
- `res://scripts/ui/` — виртуальный джойстик (`TouchJoystick`), сенсорный обзор (`TouchLookArea`), кнопки с мультитачем (`TouchActionButton`, `TouchIcons`) и их раскладка (`TouchControls`, `TouchLayout`), экран загрузки (`LoadingScreen`), HUD (`GameHUD`), тактическая карта (`TacticalMapOverlay`), планирование (`HeistPlanningOverlay`, `PlanningMapCanvas`), снаряжение и настройки (`EquipmentPanel`, `SettingsPanel`), выбор и эпилог (`ChoiceOverlay`, `EndingScreen`), шейдер виньетки (`damage_vignette.gdshader`)
- `res://scenes/props/`, `res://scripts/props/`, `res://resources/props/` — модульные 3D-пропсы, их скрипты (`MeshKit` и др.) и материалы/шейдеры
- `res://resources/environment/`, `res://resources/effects/`, `res://scenes/effects/` — шейдеры неба, дождя, мокрого пола и эффектов
- `res://scripts/tools/` — скрипты подготовки ресурсов, запускаются вручную (`bake_viewmodel_arms.gd`)
- `res://resources/` — ресурсы профилей персонажей (`.tres`) и `res://resources/materials/` (5 настроенных PBR-материалов `mat_*.tres` с Triplanar UV1)
- `res://assets/models/` — 3D-модели персонажей Mixamo (`characters/`: `Victor.fbx`, `Dan.fbx`, `Security.fbx`) и анимации (`animations/`: `Idle.fbx`, `Walking.fbx`, `Crouch Walking.fbx`, `Talking.fbx`, `Pistol Aim.fbx`, `Dying.fbx`)
- `res://assets/textures/` — PBR-текстуры окружения (`concrete/`, `asphalt/`, `brick/`, `metal/`), строго по 3 карты на материал (`Color`, `Roughness`, `NormalGL`)
- `res://tests/` — юнит- и сценовые автотесты (headless)

## Команды (Windows PowerShell 5.1)
```powershell
$GODOT = "D:\User\Загрузки\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
# 1. Обновление кэша классов и импорт ресурсов (обязательно после добавления/переименования/удаления .gd/.tscn/.tres/.svg)
& $GODOT --headless --path . --import

# 2. Запуск автотестов (headless)
& $GODOT --headless --path . --script res://tests/run_tests.gd

# 2a. То же быстрее: тесты делятся поровну, части можно запускать параллельно (i = 1..4)
& $GODOT --headless --path . --script res://tests/run_tests.gd -- --shard=1/4

# 3. Smoke-проверка загрузки и работы главной сцены
& $GODOT --headless --path . --quit-after 5
```

## Правила репозитория
- Перед написанием кода сверяться со `SPEC.md` и `PLAN.md`.
- Строгая типизация обязательна во всех `.gd` файлах (явные типы переменных, аргументов, возвращаемых значений, типизированные `Array[T]`, `class_name` для публичных компонентов).
- Соблюдать TDD: сначала падающий тест (Red), затем минимальная реализация (Green), затем рефакторинг (Refactor).
- Обновлять `PROGRESS.md` после каждого завершённого шага.
- Делать атомарный `git commit` после прохождения проверок на каждом шаге плана.
- **Защита Art Pass:** КАТЕГОРИЧЕСКИ ЗАПРЕЩЕНО перезаписывать, сбрасывать или удалять файлы в `res://resources/materials/` и `res://assets/textures/`, а также затирать назначенные материалы/свет при любых правках `test_arena.tscn` и сцен интерактивных объектов/улик.
