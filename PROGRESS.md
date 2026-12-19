# PROGRESS LOG

## Текущий статус: Milestone 1 опубликован на GitHub, выполняется Milestone 2 (Шаг 8)

### Milestone 1 (завершён и запушен в `origin/main`)
- [x] Проведено интервью и утверждён `SPEC.md`
- [x] Согласован `PLAN.md`
- [x] Шаг 1: Конфигурация проекта Godot 4 (Mobile), структура каталогов и headless-раннер тестов
- [x] Шаг 2: Ресурс `CharacterProfile`, `AbilityTypes` и два профиля оперативников (`.tres`)
- [x] Шаг 3: Модульная система способностей, «Холодный расчёт» (`ColdCalculationAbility`), заглушка Персонажа 2 и сцена улики
- [x] Шаг 4: FPS-контроллер `PlayerCharacter` и регистрация `InputActions`
- [x] Шаг 5: Гибридный UI — `TouchJoystick`, `TouchLookArea` (мультитач) и `GameHUD`
- [x] Шаг 6: `CharacterSwitcher` (адаптивный перелёт GTA 5) и основная сцена `TestArena` (CSG + улики)
- [x] Шаг 7: Независимое код-ревью в чистом контексте и финальная проверка (24/24 passed)

### Milestone 2 (ветка `feature/milestone-2-stealth-bluff`)
- [x] Шаг 0: Пуш Milestone 1 в `https://github.com/Ali-bit-bot-ux/LastCut` и обновление документации под M2
- [/] Шаг 8: Слот `VisualRoot`, профили Виктора и Дэна (`character_id`) и разделение `Q`/`E`
- [ ] Шаг 9: Система `Interactable` — щиток (Виктор), заклинившая дверь (Дэн), целевой кейс и HUD-промпт/кнопка
- [ ] Шаг 10: `GuardAI` FSM (`PATROL -> SUSPICIOUS -> DISTRACTED -> ALERT`), `NavigationAgent3D`, конус зрения и 3D-индикатор
- [ ] Шаг 11: Способность Дэна «Блеф» (`BluffAbility`) вместо заглушки и сохранение `DISTRACTED` при переключении
- [ ] Шаг 12: Расширение CSG-сцены («Причал №4») и end-to-end интеграция полного цикла дуэта
- [ ] Шаг 13: Независимое код-ревью M2, финальная проверка, merge в `main` и push в GitHub

## Решения и заметки
- Обнаружен установленный бинарник Godot `4.7.2.stable.official` по пути `D:\User\Загрузки\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`.
- В Godot 4.7 добавлен встроенный класс `VirtualJoystick`, поэтому наш джойстик назван `TouchJoystick` (`res://scripts/ui/virtual_joystick.gd`).
- `WorldEnvironment` пост-процессинг обесцвечивает также HDR-оверлей улик до ярко-светлого силуэта; цветная подсветка поверх ЧБ оставлена на отдельный проход/шейдер при необходимости.
- Milestone 1 успешно смержен в `main` и запушен в `https://github.com/Ali-bit-bot-ux/LastCut`.
