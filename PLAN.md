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
- [x] Шаг 17: Трёхцветная подсветка сквозь стены в «Холодном расчёте» Виктора (улики/интерактив — янтарный, охранники — красный, напарник — холодный голубой/белый)
- [x] Шаг 18: Независимое ревью, финальная проверка, merge в `main` и push в GitHub

### Milestone 3 (боевка, тревога, ранение/спасение и цикл ограбления)
- Архитектура: `HealthComponent` (у оперативников `DOWNED` с таймером `30 с` и `revive` на `50% HP`; у охраны `100 HP` и `NEUTRALIZED`), `NoiseSystem` (оповещение ближайшей охраны при выстрелах и шумном взломе), `CombatController` (RayCast-стрельба из камеры с разбросом от `aim_stability`, Aim Assist `6°`, перезарядка, ближний бой `2.2 м` и тихий backstab с 1 удара), `BonusSafeInteractable` (Виктор `3.0 с` тихо / Дэн мгновенно шумно), `ExtractionZone` (открывается после `TargetCase`), боевые кнопки и экраны итога/поражения в `GameHUD`.
- [x] Шаг 19: Обновление `SPEC.md`, `PLAN.md`, `AGENTS.md`, `PROGRESS.md` и увеличение watchdog-таймера в `run_tests.gd`
- [x] Шаг 20: `HealthComponent`, `DOWNED` (`30 с`), автопереключение в `CharacterSwitcher`, спасение (`2.5 м`, `50% HP`) и `mission_failed`
- [x] Шаг 21: Боевое поведение `GuardAI` (`100 HP`, `NEUTRALIZED`, реакция на шум, преследование по `NavMesh` на `6–10 м`, стрельба с трейсером)
- [x] Шаг 22: `CombatController` и боевые бинды (`InputActions`), стрельба с разбросом/Aim Assist/перезарядкой, ближний бой и тихое оглушение со спины
- [x] Шаг 23: Цикл ограбления (`BonusSafe`, `ExtractionZone`), боевой HUD/экраны итога и точечная интеграция в `test_arena.tscn` без изменения материалов/света
- [x] Шаг 24: Независимое ревью M3, финальная проверка, merge в `main` и push в GitHub

### Milestone 4 (Глава 1 «Причал №4», радиодиалоги, нуарная атмосфера и меню)
- Архитектура: `RadioDialogueManager` (очередь субтитров с `trigger_once` и разными цветами имён Виктора/Дэна) + панель `RadioPanel` в `GameHUD`; `MainMenu` (`main_menu.tscn` как `run/main_scene`) и `PauseMenu` внутри `GameHUD` (`process_mode = 3` для корректного снятия паузы по `Esc`/кнопке); поддержка нескольких охранников в `TestArena`; сцена `chapter_1_pier4.tscn` (`Chapter1Pier4 extends TestArena`) с 2 этажами, пологими рампами `CSGPolygon3D` для непрерывного NavMesh, 100% PBR-материалами, ACES/туманом/тёплым светом/`GPUParticles3D` дождём и 5 сюжетными триггерами.
- [x] Шаг 25: Фикс ощущения стрельбы (`device = -1`, FPS-трейсер, вспышка, искры, хитмаркер, `dry_fire_attempted`) и обновление `SPEC.md`, `PLAN.md`, `AGENTS.md`, `PROGRESS.md`
- [x] Шаг 26: `RadioDialogueManager` и панель радиосубтитров в `GameHUD`
- [x] Шаг 27: `MainMenu`, `PauseMenu`, поддержка нескольких охранников в `TestArena` и настройка `run/main_scene`
- [x] Шаг 28: Сцена Главы 1 `chapter_1_pier4.tscn` (PBR, 2 этажа, NavMesh, нуарный свет, дождь и сюжетные радиодиалоги)
- [x] Шаг 29: Независимое ревью M4, финальная проверка, merge в `main` и push в GitHub

### Milestone 5 (Полировка атмосферы, Game Feel, Фонарики охраны, Релизный нуарный HUD и Аудио-система)
- Архитектура: направленный `SpotLight3D` (`Flashlight`) + минималистичный `StateIndicator` (скрыт в `PATROL`) в `guard.tscn`/`GuardAI`; процедурный FPS Game Feel (headbob, strafe tilt, recoil kick, `MuzzleFlashLight` `OmniLight3D`, screen shake) в `PlayerCharacter`/`CombatController` + шейдерная виньетка `damage_vignette.gdshader` в `GameHUD`; релизный нуарный HUD (`show_debug_stats = false`, `ProgressBar` HP, компактные патроны, статус тревоги, скрытие ПК-хоткеев на Android, 2D-чертёж `TacticalMapOverlay` по `M`/кнопке); autoload `AudioManager` (`res://scripts/audio/audio_manager.gd`) с процедурной генерацией `AudioStreamWAV` и слотами под `.ogg`/`.wav`; плотный косой дождь и заземлённые светильники `LightFixtures` в `chapter_1_pier4.tscn`.
- [x] Шаг 30: Ветка `feature/milestone-5-polish-feel-hud-audio`, обновление `SPEC.md`, `PLAN.md`, `AGENTS.md`, `PROGRESS.md` и watchdog-таймер `90.0 с`
- [x] Шаг 31: Фонарики охранников (`SpotLight3D`) и минималистичный `StateIndicator`
- [x] Шаг 32: Тактильный FPS Game Feel (headbob, tilt, recoil, `MuzzleFlashLight`, screen shake) и виньетка урона/низкого HP
- [x] Шаг 33: Релизный нуарный HUD, скрытие ПК-хоткеев на Android и 2D-план склада `TacticalMapOverlay` (`M`)
- [x] Шаг 34: Процедурный `AudioManager` (autoload) и подключение игровых звуковых триггеров
- [x] Шаг 35: Плотный косой дождь и заземлённые фонарные столбы/плафоны `LightFixtures` в `chapter_1_pier4.tscn`
- [x] Шаг 36: Независимое ревью M5, финальная проверка, merge в `main` и push в GitHub

### Milestone 5.5 (Присед, прыжок, WeaponViewModel, цветной «Холодный расчёт» и подписи карты)
- Архитектура: прозрачные подписи с обводкой на `TacticalMapOverlay` (готово в `be9dd65`); `CROUCH` (`Ctrl`/`C`) и `JUMP` (`Space`) с дублированным `CapsuleShape3D`, проверкой потолка, снижением шума/заметности и звуком/шумом приземления `SFX_LAND`; `WeaponViewModel` на `CameraMount` со слотом `ModelSlot`, глушителем Виктора / массивным пистолетом Дэна, sway, отдачей, вспышкой и анимацией перезарядки; Layer-20 `SubViewport` цветной пасс поверх ЧБ в `ColdCalculationAbility` (при `UPDATE_DISABLED` в простое и исключении Layer 20 в `SharedCamera`).
- [x] Шаг 37: Ветка `feature/milestone-5-5-polish-stealth-viewmodel` и обновление `SPEC.md`, `PLAN.md`, `PROGRESS.md` (FR-24 готово в `be9dd65`)
- [x] Шаг 38: Приседание для стелса (`Ctrl`/`C` + кнопка) и прыжок (`Space` + кнопка) с шумом/звуком приземления
- [x] Шаг 39: Вид оружия от первого лица (`WeaponViewModel`) со слотом `.glb`, sway, отдачей и перезарядкой
- [x] Шаг 40: Цветная подсветка поверх ЧБ в «Холодном расчёте» Виктора (`Layer 20` `SubViewport`)
- [x] Шаг 41: Независимое ревью M5.5, финальная проверка, merge в `main` и push в GitHub

### Milestone 6 (Живой ИИ-напарник `PartnerAI`)
- Архитектура: компонент `PartnerAI` (`res://scripts/ai/partner_ai.gd`) и `PartnerNavAgent` (`NavigationAgent3D`) внутри `player_character.tscn`. Активируется только когда персонаж неактивен, жив/не `DOWNED` и на сцене есть другой активный оперативник (безопасно для перелёта камеры и изолированных юнит-тестов). Поддерживает `FOLLOW` (`3.0–3.8 м`, зеркалирование приседа, честный стелс в `GuardAI._find_visible_operative()`), `HOLD` (`G` / кнопка HUD), авто-`HOLD` при активном «Блефе», `COMBAT_ASSIST` (`14 м` + LOS по `ALERT`-охранникам, Виктор точно `~1.1 с`, Дэн ближний бой `< 3 м` / подавление `~0.9 с`, `~60%` урона игрока, трейсер/вспышка), и HUD-статус (`«Напарник: За мной / Ждет / В бою / Ранен»`).
- [x] Шаг 42: Ветка `feature/milestone-6-partner-ai`, обновление `SPEC.md`, `PLAN.md`, `AGENTS.md`, `PROGRESS.md` и `WATCHDOG_TIMEOUT_SEC = 120.0`
- [x] Шаг 43: `PartnerAI` ядро (`FOLLOW` / `HOLD`, авто-HOLD при Блефе, присед, честный стелс в `GuardAI`) + TDD-тесты
- [x] Шаг 44: Боевая помощь `COMBAT_ASSIST` для Виктора и Дэна + TDD-тесты
- [x] Шаг 45: HUD-статус напарника, кнопка приказа (`G`) и интеграция в `TestArena` + TDD-тесты
- [x] Шаг 46: Независимое ревью M6, финальная проверка, merge в `main` и push в GitHub

### Milestone 7 (Фаза планирования `HeistPlanningOverlay` и выполнение плана в `PartnerAI`)
- Архитектура: ресурс `HeistPlanData` (`res://scripts/core/heist_plan_data.gd`), модификаторы снаряжения в `CombatController.apply_loadout_modifiers()`, состояния `MOVE_TO_POINT` и `AUTO_BLUFF` (+ сигналы `tactical_point_reached` / `auto_bluff_triggered`) в `PartnerAI`, интерактивная бумажная карта `PlanningMapCanvas` (`res://scripts/ui/planning_map_canvas.gd`), оверлей планирования `HeistPlanningOverlay` (`res://scenes/heist_planning_overlay.tscn`, `layer = 20`, `process_mode = 3`) и интеграция в `TestArena` / `Chapter1Pier4` (`skip_planning_in_headless = true`).
- [x] Шаг 47: Ветка `feature/milestone-7-heist-planning`, обновление `SPEC.md`, `PLAN.md`, `AGENTS.md`, `PROGRESS.md` и `WATCHDOG_TIMEOUT_SEC = 140.0`
- [x] Шаг 48: Ресурс `HeistPlanData`, модификаторы снаряжения и выполнение `MOVE_TO_POINT` / `AUTO_BLUFF` в `PartnerAI` + TDD-тесты
- [x] Шаг 49: `PlanningMapCanvas`, `HeistPlanningOverlay` и интеграция в `TestArena` / `Chapter1Pier4` + TDD-тесты
- [x] Шаг 50: Независимое ревью M7, правки, финальная проверка, merge в `main` и push в GitHub

### Milestone 8 (Интеграция 3D-моделей персонажей Mixamo и анимаций)
- Архитектура: `CharacterModelSetup` (`res://scripts/core/character_model_setup.gd`) загружает `Victor.fbx`, `Dan.fbx`, `Security.fbx`, выравнивает рост `~1.78–1.80 м` / ноги `Y = 0` / ориентацию `180°` по `-Z` и применяет нуарные переопределения материалов (`outfit_variant 0/1/2` для охраны). `CharacterAnimator` (`res://scripts/core/character_animator.gd`) извлекает 6 клипов из `res://assets/models/animations/`, делает авто-ретаргетинг `mixamorig_ <-> mixamorig7_`, фиксирует XZ-дрейф `Hips` на циклических клипах и плавно переключает анимации (`blend_time = 0.18 с`). `ColdCalculationAbility` привязывает `skin`/`skeleton` для `ColdCalcColorProxy`.
- [x] Шаг 51: Ветка `feature/milestone-8-mixamo-models`, диагностика FBX, обновление `SPEC.md`, `PLAN.md`, `AGENTS.md`, `PROGRESS.md` и `WATCHDOG_TIMEOUT_SEC = 180.0`
- [x] Шаг 52: `CharacterModelSetup`, нуарная цветокоррекция, интеграция `Victor.fbx`/`Dan.fbx`/`Security.fbx` в `VisualRoot`, `outfit_variant` в `chapter_1_pier4.tscn` + TDD-тесты
- [x] Шаг 53: `CharacterAnimator` с авто-ретаргетингом, блендингом состояний и скининговые прокси в `ColdCalculationAbility` + TDD-тесты
- [x] Шаг 54: Независимое ревью M8, правки, финальная проверка, merge в `main` и push в GitHub

### Milestone 7 / редизайн (Архитектура «Причала №4», 3D-пропсы, видеонаблюдение и Lean)
- Архитектура: `MeshKit` (`res://scripts/props/mesh_kit.gd`) собирает низкополигональные меши в одну поверхность на материал; пропсы — `@tool`-скрипты в `res://scripts/props/` со сценами в `res://scenes/props/`. Новые материалы и шейдеры лежат отдельно в `res://resources/props/`, 5 базовых PBR-материалов не меняются. `SecurityCamera` наследует `SecurityCameraProp`, поэтому `test_arena.tscn` и `ElectricPanel` совместимы. Lean двигает `HeadPivot`, ограничение — `LeanShapeCast` в `player_character.tscn`. Раннер тестов поддерживает `-- --shard=i/n`.
- [x] Шаг 55: Ветка `feature/milestone-7-pier4-redesign`, `SPEC.md`/`PLAN.md`, шардинг `run_tests.gd`
- [x] Шаг 56: Библиотека пропсов + TDD-тесты
- [x] Шаг 57: `SecurityCamera` (обзор, тревога, отключение от щитка) + TDD-тесты
- [x] Шаг 58: Lean в `PlayerCharacter`, `InputActions`, `GameHUD` + TDD-тесты
- [x] Шаг 59: Перестройка `chapter_1_pier4.tscn`, NavMesh на оба этажа + TDD-тесты
- [x] Шаг 60: Независимое ревью, финальная проверка, `PROGRESS.md`

### Milestone 8 / кампания (StoryState, сохранение прогресса, Глава 2 «Мотель "Север"»)
- Архитектура: `SaveSystem` (файл) отделён от `StoryState` (правила кампании); `ChapterCatalog` — единственный список глав и сцен для меню и экрана итогов. `StoryChapter extends TestArena` содержит общее для глав (планирование, дождь, катсцены), `Chapter1Pier4` и `Chapter2MotelNorth` — только своё. `CommanderPhone extends TargetCaseInteractable` и `TrunkCash extends BonusSafeInteractable`, поэтому выход, карта и итоги работают без отдельных веток. Схема мотеля на картах рисуется из данных (`MapSchematic`).
- [x] Шаг 61: Ветка `feature/milestone-8-campaign-chapter2`, `SPEC.md` (FR-45..FR-52), `PLAN.md`
- [x] Шаг 62: `SaveSystem`, `StoryState`, запись результата главы из `TestArena` + TDD-тесты
- [x] Шаг 63: Кнопка следующей главы на экране итогов, Глава 2 и сумма в `MainMenu` + TDD-тесты
- [x] Шаг 64: `CutsceneManager`, `GuardAI.perception_enabled`, `StoryChapter` + TDD-тесты
- [x] Шаг 65: `CommanderGuard`, `CommanderPhone`, `TrunkCash` + TDD-тесты
- [x] Шаг 66: Пропсы мотеля и `chapter_2_motel_north.tscn`, NavMesh + TDD-тесты
- [x] Шаг 67: Диалоги, катсцены и планирование Главы 2, сквозное прохождение + TDD-тесты
- [x] Шаг 68: Независимое ревью, визуальная проверка, полный прогон, `PROGRESS.md`

### Milestone 9 / релиз 1.0 (Главы 3–5, финалы, снаряжение, настройки)
- Архитектура: главы 3–5 наследуют `StoryChapter` и содержат только своё. Общие механики вынесены в отдельные классы (`TimedInteractable`, `SecurityDoorInteractable`, `CutsceneActor`, `StoryNote`), общая тестовая основа глав — `tests/chapter_test_case.gd`. Новые материалы лежат в `res://resources/props/`, 5 базовых PBR-материалов не меняются.
- [x] Шаг 69: Общие механики глав + TDD-тесты
- [x] Шаг 70: Фаза A — Глава 3 «Закрытый лот», пропсы особняка, меню на `ChapterCatalog` + TDD-тесты
- [x] Шаг 71: Фаза B — Глава 4 «Черная смена», поворот и экран выбора + TDD-тесты
- [x] Шаг 72: Фаза C — Глава 5 «Последняя доля», 3 финала, экран эпилога + TDD-тесты
- [x] Шаг 73: Фаза D — «Снаряжение» и «Настройки» + TDD-тесты
- [x] Шаг 74: Фаза E — аудит под Android, сквозной тест кампании, отчёт 1.0
- [x] Шаг 75: Модели и звук в Git LFS, текстуры персонажей до 1024
- [x] Шаг 76: Сенсорное управление с мультитачем, раскладка и её настройки + TDD-тесты
- [x] Шаг 77: Пресет для телефонов, динамическое разрешение, экран загрузки, замеры + TDD-тесты
- [x] Шаг 78: Графический проход — небо, мокрый асфальт, контактные тени, руки и оружие от первого лица, пропсы, эффекты выстрелов, меню + TDD-тесты
