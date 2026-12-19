# PROGRESS LOG

## Текущий статус: Все шаги завершены (24/24 автотестов, 0 ошибок)
- [x] Проведено интервью и утверждён `SPEC.md`
- [x] Согласован `PLAN.md`
- [x] Шаг 1: Конфигурация проекта Godot 4 (Mobile), структура каталогов и headless-раннер тестов
- [x] Шаг 2: Ресурс `CharacterProfile`, `AbilityTypes` и два профиля оперативников (`.tres`)
- [x] Шаг 3: Модульная система способностей, «Холодный расчёт» (`ColdCalculationAbility`), заглушка Персонажа 2 и сцена улики
- [x] Шаг 4: FPS-контроллер `PlayerCharacter` и регистрация `InputActions`
- [x] Шаг 5: Гибридный UI — `TouchJoystick`, `TouchLookArea` (мультитач) и `GameHUD`
- [x] Шаг 6: `CharacterSwitcher` (адаптивный перелёт GTA 5) и основная сцена `TestArena` (CSG + улики)
- [x] Шаг 7: Независимое код-ревью в чистом контексте и финальная проверка

## Решения и заметки
- Обнаружен установленный бинарник Godot `4.7.2.stable.official` по пути `D:\User\Загрузки\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`.
- После каждого добавления `.gd` (с `class_name`), `.tscn`, `.tres`, `.svg` обязательно запускаем `--headless --path . --import` перед тестами.
- Для `CharacterSwitcher` используем `Basis.from_euler(Vector3(-deg_to_rad(80.0), yaw, 0.0))` и quaternion slerp, чтобы избежать gimbal lock.
- Шаг 1 проверен: `--import` и `--script res://tests/run_tests.gd` (3/3 passed, 0 ошибок).
- Шаг 2 проверен: `--import` и `--script res://tests/run_tests.gd` (5/5 passed, 0 ошибок). В `run_tests.gd` добавлена проверка `can_instantiate()`, чтобы битый скрипт не вешал раннер до watchdog.
- Шаг 3 проверен: `--import` и `--script res://tests/run_tests.gd` (10/10 passed, 0 ошибок). `ColdCalculationAbility` сохраняет `_base_saturation` в `setup()`, использует `no_depth_test = true`, безопасно восстанавливает оверлеи через `Array[Dictionary]` с проверками `is_instance_valid`.
- Шаг 4 проверен: `--import` и `--script res://tests/run_tests.gd` (14/14 passed, 0 ошибок). `PlayerCharacter` применяет `move_speed` из `CharacterProfile`, скрывает модель в активном FPS-режиме, обнуляет скорость при деактивации и ограничивает pitch в `[-85°, +85°]`.
- Шаг 5 проверен: `--import` и `--script res://tests/run_tests.gd` (18/18 passed, 0 ошибок). В Godot 4.7 добавлен встроенный класс `VirtualJoystick`, поэтому наш компонент переименован в `class_name TouchJoystick` (`res://scripts/ui/virtual_joystick.gd`). Проверена изоляция мультитача, исключение кнопок из `TouchLookArea` и перепривязка сигналов способностей в `GameHUD`.
- Шаг 6 проверен: `--import`, `--script res://tests/run_tests.gd` (21/21 passed, 0 ошибок) и smoke-запуск `--quit-after 5` главной сцены `res://scenes/test_arena.tscn` (exit 0). Проверены оба режима перелёта (`DIRECT_SHORT` < 8 м и `OVERHEAD_GTA` >= 8 м с подъёмом камеры), блокировка повторных нажатий и авто-отключение «Холодного расчёта».
- Шаг 7 (независимое код-ревью): замечаний `Critical` не обнаружено. Исправлены `Warning`:
  - `TouchJoystick` и `TouchLookArea`: добавлены `set_locked()` / `_is_locked`, чтобы новые касания во время перелёта камеры игнорировались.
  - `ColdCalculationAbility`: `deactivate(immediate)` сбрасывает `adjustment_saturation` только если способность была активна или шёл tween; зафиксирован нюанс, что `WorldEnvironment` пост-процессинг обесцвечивает также HDR-оверлей улик до ярко-белого/светло-голубого (при необходимости чисто цветной подсветки поверх ЧБ в будущем — вынести в отдельный композитный проход/шейдер).
  - `PlayerCharacter` / `TestArena`: добавлен `set_world_environment()`, убрана двойная инициализация способностей при запуске `TestArena`.
  - `CharacterSwitcher`: усилены проверки валидности и границ `_active_index`.
  - Убраны неиспользуемые `@onready` поля в `GameHUD`, выровнен расчёт радиуса в `TouchJoystick`.
  - Добавлены автотесты: блокировка новых тачей, реальное отключение сигналов при ребинде `GameHUD`, пустая группа `"clue"`, неактивный `deactivate(true)`, точная граница `8.0 м`.
  - Финальная проверка: `--import`, `--script res://tests/run_tests.gd` (**24/24 passed**, 0 ошибок), `--quit-after 5` (exit 0). В репозиторий также добавлены `*.gd.uid` файлы (рекомендация Godot 4.4+).

