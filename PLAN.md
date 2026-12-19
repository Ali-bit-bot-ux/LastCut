# PLAN: LastCut — Модульный прототип 3D FPS на Godot 4 (Android)

## Архитектурные решения
- **Движок и рендерер:** Godot `4.7.2` (Mobile renderer, `config/features = ["4.7", "Mobile"]`), код совместим с Godot 4.3+ API.
- **Строгая типизация:** в `project.godot` включены ошибки компиляции для нетипизированных объявлений и небезопасных обращений к свойствам/методам/аргументам.
- **Тестовая инфраструктура:** легковесный headless-раннер `res://tests/run_tests.gd` на `SceneTree` + базовый класс `TestCase` с типизированными проверками и watchdog-таймером.
- **Модульность и слабая связанность:**
  - `CharacterProfile` (`Resource`) + `AbilityTypes` хранят данные оперативников в `res://resources/*.tres`.
  - `CharacterAbility` определяет единый контракт способностей; `AbilityFactory` создаёт `ColdCalculationAbility` (Персонаж 1) и `StubPulseAbility` (Персонаж 2).
  - `PlayerCharacter` управляет движением/обзором, учитывает `move_speed` профиля и скрывает собственную модель в активном FPS-режиме.
  - `VirtualJoystick`, `TouchLookArea` и `GameHUD` изолируют мультитач по `touch.index`, поддерживают исключение кнопок и автодетект + ручное переключение тач-HUD на ПК.
  - `CharacterSwitcher` реализует адаптивный перелёт камеры в стиле GTA 5 (< 8 м: прямой Tween 0.4 с; ≥ 8 м: 3-фазный подъём/перелёт/спуск 0.85 с) через slerp кватернионов без gimbal lock, с блокировкой ввода и авто-отключением способности.
  - `TestArena` объединяет CSG-уровень, 4 улики в группе `"clue"`, двух персонажей, `WorldEnvironment`, `CharacterSwitcher` и `GameHUD`.

## Шаги реализации
- [x] Шаг 1: Конфигурация проекта Godot 4 (Mobile), структура каталогов и headless-раннер тестов
- [ ] Шаг 2: Ресурс `CharacterProfile`, `AbilityTypes` и два профиля оперативников (`.tres`)
- [ ] Шаг 3: Модульная система способностей, «Холодный расчёт» (`ColdCalculationAbility`), заглушка Персонажа 2 и сцена улики
- [ ] Шаг 4: FPS-контроллер `PlayerCharacter` и регистрация `InputActions`
- [ ] Шаг 5: Гибридный UI — `VirtualJoystick`, `TouchLookArea` (мультитач) и `GameHUD`
- [ ] Шаг 6: `CharacterSwitcher` (адаптивный перелёт GTA 5) и основная сцена `TestArena` (CSG + улики)
- [ ] Шаг 7: Независимое код-ревью в чистом контексте и финальная проверка

