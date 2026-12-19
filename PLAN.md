# PLAN: LastCut — Модульный прототип 3D FPS на Godot 4 (Android)

## Архитектурные решения

### Milestone 1 (завершён)
- **Движок и рендерер:** Godot `4.7.2` (Mobile renderer, `config/features = ["4.7", "Mobile"]`), код совместим с Godot 4.3+ API.
- **Строгая типизация:** в `project.godot` включены ошибки компиляции для нетипизированных объявлений и небезопасных обращений.
- **Тестовая инфраструктура:** легковесный headless-раннер `res://tests/run_tests.gd` на `SceneTree` + `TestCase` с watchdog-таймером.
- **Модули M1:** `CharacterProfile`, `AbilityTypes`, `CharacterAbility`, `AbilityFactory`, `ColdCalculationAbility`, `PlayerCharacter`, `TouchJoystick`, `TouchLookArea`, `GameHUD`, `CharacterSwitcher` (GTA 5 перелёт через quaternion slerp), `TestArena`.

### Milestone 2 (стелс, ИИ, «Блеф», интерактивы, «Причал №4»)
- **Слот под модели (`VisualRoot`):** и `PlayerCharacter`, и `GuardAI` хранят визуальные примитивы (капсула + визор + стрелка направления `-Z`) строго внутри `VisualRoot`, без жёстких ссылок из логики на конкретные меши (безопасный `get_node_or_null` для покраски).
- **Разделение клавиш:** `Q` — способность (`USE_ABILITY`), `E` — взаимодействие (`INTERACT`), `Tab` — смена персонажа.
- **Система `Interactable`:** базовый `StaticBody3D` в группе `"interactable"` с проверкой `required_character_id`, контекстным промптом и сигналами `interacted` / `interaction_denied` / `state_changed`. Реализации: `ElectricPanelInteractable` (только `victor`, отключает `SecurityCameraProp` и свет), `JammedDoorInteractable` (только `dan`, открывает проход и отключает коллизию), `TargetCaseInteractable` (обоим).
- **ИИ охранника (`GuardAI`):** FSM `PATROL -> SUSPICIOUS -> DISTRACTED -> ALERT`, патрулирование через `NavigationAgent3D` в `NavigationRegion3D` (авто-запекание из коллайдеров через `NavMeshBuilder`), конус зрения с проверкой перекрытия стенами через `RayCast3D`, 3D-индикатор состояния над головой (`Label3D` billboard + цветной маяк).
- **«Блеф» Дэна (`BluffAbility`):** заменяет `StubPulseAbility`. Радиус `4 м`, длительность `15 с`, игнорирует охранников в `ALERT`. Состояние `DISTRACTED` хранится автономно в `GuardAI`, поэтому `BluffAbility.deactivate()` при переключении на Виктора **не** сбрасывает отвлечение охранника.
- **Тестовая арена «Причал №4»:** расширенная открытая сверху CSG-сцена (`32×32`) со стартовой зоной дуэта, патрулируемым коридором, охранной комнатой (щиток + камера + прожектор + заклинившая дверь) и внутренним хранилищем (целевой кейс).

## Шаги реализации

### Milestone 1
- [x] Шаг 1: Конфигурация проекта Godot 4 (Mobile), структура каталогов и headless-раннер тестов
- [x] Шаг 2: Ресурс `CharacterProfile`, `AbilityTypes` и два профиля оперативников (`.tres`)
- [x] Шаг 3: Модульная система способностей, «Холодный расчёт» (`ColdCalculationAbility`), заглушка Персонажа 2 и сцена улики
- [x] Шаг 4: FPS-контроллер `PlayerCharacter` и регистрация `InputActions`
- [x] Шаг 5: Гибридный UI — `TouchJoystick`, `TouchLookArea` (мультитач) и `GameHUD`
- [x] Шаг 6: `CharacterSwitcher` (адаптивный перелёт GTA 5) и основная сцена `TestArena` (CSG + улики)
- [x] Шаг 7: Независимое код-ревью в чистом контексте и финальная проверка

### Milestone 2
- [x] Шаг 0 (подготовка): Синхронизация M1 с GitHub (`main`) и обновление `SPEC.md`, `PLAN.md`, `AGENTS.md`, `PROGRESS.md`
- [x] Шаг 8: Слот `VisualRoot`, профили Виктора и Дэна (`character_id`) и разделение `Q`/`E`
- [x] Шаг 9: Система `Interactable` — щиток (Виктор), заклинившая дверь (Дэн), целевой кейс и HUD-промпт/кнопка
- [x] Шаг 10: `GuardAI` FSM (`PATROL -> SUSPICIOUS -> DISTRACTED -> ALERT`), `NavigationAgent3D`, конус зрения и 3D-индикатор
- [x] Шаг 11: Способность Дэна «Блеф» (`BluffAbility`) вместо заглушки и сохранение `DISTRACTED` при переключении
- [x] Шаг 12: Расширение CSG-сцены («Причал №4») и end-to-end интеграция полного цикла дуэта
- [x] Шаг 13: Независимое код-ревью M2, финальная проверка, merge в `main` и push в GitHub

### Milestone 2.5 (баланс, UX и подготовка PBR-текстур)
- [x] Шаг 14: Организация PBR-текстур в `res://assets/textures/` (по 3 карты: `Color`, `Roughness`, `NormalGL`) и синхронизация `SPEC.md`/`PLAN.md`/`AGENTS.md`
- [x] Шаг 15: Плавная шкала подозрительности `suspicion` (`0.0 -> 1.0`, `~2.4 с`) и 3D-индикатор заполнения в `GuardAI`
- [x] Шаг 16: «Блеф» Дэна — радиус `7 м`, применение в `PATROL`/`SUSPICIOUS` со сбросом подозрительности, подсветка кнопки и подсказка «Блеф доступен» в `GameHUD`
- [ ] Шаг 17: Трёхцветная подсветка сквозь стены в «Холодном расчёте» Виктора (улики/интерактив — янтарный, охранники — красный, напарник — холодный голубой/белый)
- [ ] Шаг 18: Независимое ревью, финальная проверка, merge в `main` и push в GitHub
