# PROGRESS LOG

## Текущий статус: Milestone 2 — Шаг 12 завершён, выполняется Шаг 13 (ревью, merge и push)

### Milestone 1 (завершён и запушен в `origin/main`)
- [x] Шаги 1–7: фундамент, профили, способности, контроллер, мультитач-HUD, GTA 5 `CharacterSwitcher`, CSG-арена, ревью (24/24 passed)

### Milestone 2 (ветка `feature/milestone-2-stealth-bluff`)
- [x] Шаг 0: Пуш Milestone 1 в `https://github.com/Ali-bit-bot-ux/LastCut` и обновление документации под M2
- [x] Шаг 8: Слот `VisualRoot`, профили Виктора и Дэна (`character_id`) и разделение `Q`/`E`
- [x] Шаг 9: Система `Interactable` — щиток (Виктор), заклинившая дверь (Дэн), целевой кейс и HUD-промпт/кнопка
- [x] Шаг 10: `GuardAI` FSM (`PATROL -> SUSPICIOUS -> DISTRACTED -> ALERT`), `NavigationAgent3D`, конус зрения и 3D-индикатор
- [x] Шаг 11: Способность Дэна «Блеф» (`BluffAbility`) вместо заглушки и сохранение `DISTRACTED` при переключении
- [x] Шаг 12: Расширение CSG-сцены («Причал №4») и end-to-end интеграция полного цикла дуэта
- [/] Шаг 13: Независимое код-ревью M2, финальная проверка, merge в `main` и push в GitHub

## Решения и заметки
- Обнаружен установленный бинарник Godot `4.7.2.stable.official` по пути `D:\User\Загрузки\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`.
- В Godot 4.7 добавлен встроенный класс `VirtualJoystick`, поэтому наш джойстик назван `TouchJoystick` (`res://scripts/ui/virtual_joystick.gd`).
- `WorldEnvironment` пост-процессинг обесцвечивает также HDR-оверлей улик до ярко-светлого силуэта; цветная подсветка поверх ЧБ оставлена на отдельный проход/шейдер при необходимости.
- Milestone 1 успешно смержен в `main` и запушен в `https://github.com/Ali-bit-bot-ux/LastCut`.
- Шаг 8 проверен: `--import` и `--script res://tests/run_tests.gd` (25/25 passed, 0 ошибок). `VisualRoot` изолирует меши; добавлены `character_id` (`victor`/`dan`) и разделение `Q`/`E`.
- Шаг 9 проверен: `--import` и `--script res://tests/run_tests.gd` (29/29 passed, 0 ошибок). Реализованы `Interactable`, `ElectricPanelInteractable` (только `victor`), `JammedDoorInteractable` (только `dan`), `TargetCaseInteractable`, `SecurityCameraProp`, фокус игрока и кнопка/подсказка в `GameHUD`.
- Шаг 10 проверен: `--import` и `--script res://tests/run_tests.gd` (33/33 passed, 0 ошибок). Выровнены `cell_size = 0.25`, `cell_height = 0.25`, `agent_max_climb = 0.25`, `agent_radius = 0.5` в `NavMeshBuilder` для полного отсутствия предупреждений навигации.
- Шаг 11 проверен: `--import` и `--script res://tests/run_tests.gd` (36/36 passed, 0 ошибок и 0 предупреждений). `StubPulseAbility` заменён на `BluffAbility`; подтверждено сохранение `DISTRACTED` и фокуса на Дэне после переключения на Виктора.
- Шаг 12 проверен: `--import`, `--script res://tests/run_tests.gd` (37/37 passed, 0 ошибок и 0 предупреждений) и `--quit-after 5` (exit 0). Добавлены: защита фокуса от стен (`intersect_ray`), `Interactable.get_focus_position()` (центр `CollisionShape3D`), запекание NavMesh из `CSGCombiner3D.bake_collision_shape()`, `platform_on_leave = DO_NOTHING` у `PlayerCharacter`, сброс `queue_free()` между тестами в `run_tests.gd` и полный e2e-сценарий «Причала №4».
