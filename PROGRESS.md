# PROGRESS LOG

## Текущий статус: Инициализация базовой документации и Git
- [x] Проведено интервью и утверждён `SPEC.md`
- [x] Согласован `PLAN.md`
- [ ] Шаг 1: Конфигурация проекта Godot 4 (Mobile), структура каталогов и headless-раннер тестов
- [ ] Шаг 2: Ресурс `CharacterProfile`, `AbilityTypes` и два профиля оперативников (`.tres`)
- [ ] Шаг 3: Модульная система способностей, «Холодный расчёт» (`ColdCalculationAbility`), заглушка Персонажа 2 и сцена улики
- [ ] Шаг 4: FPS-контроллер `PlayerCharacter` и регистрация `InputActions`
- [ ] Шаг 5: Гибридный UI — `VirtualJoystick`, `TouchLookArea` (мультитач) и `GameHUD`
- [ ] Шаг 6: `CharacterSwitcher` (адаптивный перелёт GTA 5) и основная сцена `TestArena` (CSG + улики)
- [ ] Шаг 7: Независимое код-ревью в чистом контексте и финальная проверка

## Решения и заметки
- Обнаружен установленный бинарник Godot `4.7.2.stable.official` по пути `D:\User\Загрузки\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`.
- После каждого добавления `.gd` (с `class_name`), `.tscn`, `.tres`, `.svg` обязательно запускаем `--headless --path . --import` перед тестами.
- Для `CharacterSwitcher` используем `Basis.from_euler(Vector3(-deg_to_rad(80.0), yaw, 0.0))` и quaternion slerp, чтобы избежать gimbal lock.
