# PROGRESS LOG

## Текущий статус: Milestone 9 / версия 1.0 собрана (ветка `feature/release-1.0-campaign`)

### Отчёт готовности версии 1.0
**Содержание:** 5 глав, поворот и выбор в Главе 4, 3 финала с эпилогом и титрами, снаряжение, настройки, сохранение прогресса.

| Проверка | Результат |
| --- | --- |
| `--import`, компиляция всех скриптов | exit 0, 177 скриптов, 0 ошибок |
| `run_tests.gd` | **276 passed, 0 failed** (6 частей) |
| `--quit-after 5` | exit 0 |
| Сквозная кампания (`test_campaign_full_run.gd`) | 5 глав подряд, покупка 4 улучшений, перечитывание сохранения, все 3 финала |
| Патрули (`test_release_audit.gd`) | каждый охранник каждой главы обошёл все точки своего маршрута |
| Утечки | повторная загрузка 5 глав: число узлов и «сирот» не растёт |
| Интерфейс (`test_ui_aspect_ratios.gd`) | меню, магазин, настройки, планирование, пауза, итоги, выбор, эпилог: 16:9 и 20:9, без наложений, кнопки не ниже 44 px |
| Случайная игра, 5 глав | около 2800 действий и около 24 000 касаний четырьмя пальцами: 0 ошибок скриптов, 0 залипших кнопок |
| Кадр, GTX 1650, 1280×720, «Высокая» | 4–7 мс в среднем, худший замер 9.6 мс; до 430 draw calls |
| «Сбалансированная», среднее по 5 главам | до и после шага 77 в одном запуске: треугольники 86 → 53 тыс. (−39%), вызовы отрисовки 278 → 241, видеокарта 1.04 → 0.86 мс, процессор на отрисовку 1.04 → 0.82 мс |
| Видеопамять | 183–268 МБ (было 400–700) |
| Вход в главу | самый долгий застывший кадр 0.8–1.1 с (до шага 77 — 1.7 с), всё под экраном загрузки; перезапуск главы 0.5–0.8 с |
| Пакет ресурсов под Android (до шага 75) | собирается без ошибок, 167 МБ; игра запускается из него (меню, 5 глав, 3 финала) |

**Не проверено и требует решения перед публикацией:**
1. **Устройство.** APK/AAB не собирался и на телефоне игра не запускалась: на машине нет шаблонов экспорта Godot для Android. FPS на телефоне неизвестен.
2. **Git LFS.** Модели и звук лежат в LFS: перед клонированием на новой машине нужна команда `git lfs install`.
3. Для Google Play понадобятся ключ подписи, иконки, возрастной рейтинг и политика конфиденциальности.

### Milestone 9 / релиз 1.0
- [x] Шаг 78: графический проход
  - **Атмосфера (`Atmosphere`, `resources/environment/`):** ночное небо с луной, облаками и заревом города, кольца от капель, плёночное зерно и виньетка. Только «Высокая»: плёнка воды с отражениями экрана на асфальте (`material_overlay`, сам материал пола не меняется) и контактные тени — в Mobile-рендерере своих нет.
  - **Вид от первого лица:** `PistolModel` вместо коробок и настоящие руки героев. Руки вырезаны из моделей в позе прицеливания скриптом `scripts/tools/bake_viewmodel_arms.gd` (два файла, 340 КБ); после замены модели героя, анимации прицеливания или места пистолета в руке скрипт нужно запустить снова.
  - **Модели:** `MeshKit` умеет фаски, сглаженные нормали, эллипсоиды и натяжение по сечениям; переделаны седан, диван, кровать, колонны, ящики, изгородь, ели, детали кейса, сейфа, щитка и двери (`InteractableTrim` поверх прежних коробок и их материалов), комнаты мотеля обставлены.
  - **Выстрелы (`ShotEffects`):** одна реализация вместо трёх копий: трассер, искры, пыль, след пули на 9 с, вспышка.
  - **Независимое ревью (1 HIGH, 3 MEDIUM, 4 LOW — исправлены все):** контактные тени через `blend_mul` вдвое затемняли весь кадр на «Высокой» (Mobile-рендерер масштабирует unshaded-цвет), теперь чёрный с альфой, экспозиция глав настроена заново, режимы совпадают по яркости; кольца дождя в Главе 4 лежали под двором, а в финалах и у стен выходили за край земли (`Atmosphere.rain_areas`); финалы соблюдают «Сбалансированную»; на дверях и людях не остаются следы пуль; в шейдерах нет `smoothstep` с убывающими границами.
  - **Art Pass:** файлы `resources/materials/` и `assets/textures/` не изменены. Анизотропная фильтрация пяти материалов включается только в памяти (`GraphicsPreset.sharpen_floor_materials()`).
  - **Цена кадра, Глава 2, GTX 1650, 3D с удвоенным разрешением по обеим осям, до → после.** «Сбалансированная» (балкон / двор / стоянка / комната): 3.40 → 3.89, 3.14 → 3.60, 2.43 → 2.81, 4.08 → 3.22 мс. «Высокая» (2560×1440, MSAA 4x): 5.8 → 14.1, 5.3 → 13.5, 4.3 → 12.4, 7.0 → 12.3 мс — для телефонов она стала в 2–3 раза тяжелее. На телефоне не проверялось.
  - **Проверка:** `run_tests.gd` — **295 passed, 0 failed** (6 частей); `--import` без ошибок; запуск и выход за 1.5 с, как до прохода.
- [x] Шаг 77: оптимизация для телефонов — `GraphicsPreset` (LOD, тени только у крупного, сон анимаций вне кадра), `AdaptiveResolution`, ограничение кадров, `LoadingScreen`
  - Глава 1 занимала на ~230 МБ больше остальных: атлас отражений был рассчитан на 64 пробы, а используется одна (`project.godot`, `reflection_count=4`).
  - Независимое ревью шагов 76–77, исправлено: «Пауза» и «План» не нажимались, пока другой палец на стике; касания открытой карты двигали героя; после перезапуска главы терялось свечение (перезапущенная локация делит ресурсы со старой, теперь окружение копируется); разрешение могло подскочить под растущей нагрузкой; ни разу не увиденные охранники не засыпали; после смены героя надо было заново толкать стик.
  - Отсечение за стенами написано, измерено и удалено: процессору оно стоило больше, чем экономило.
- [x] Шаг 76: сенсорное управление — кнопки с мультитачем, плавающий аналоговый стик, огонь удержанием, раскладка под большие пальцы и её настройки
  - Причина переделки: кнопки Godot реагируют только на первое касание, поэтому на телефоне нельзя было стрелять на ходу.
- [x] Шаг 75: `assets/models/` и `assets/audio/` в Git LFS, `Size Limit = 1024` для текстур персонажей (сами файлы не менялись); сборка проверена из чистого клона
- [x] Шаг 69: `TimedInteractable`, `SecurityDoorInteractable`, тихий шум, `CutsceneActor`, `StoryNote`, несколько камер на локацию
- [x] Шаг 70 (Фаза A): Глава 3 «Закрытый лот» — особняк, 2 щитка и 3 камеры, серверная, «Чёрный сокол», 3 катсцены; список глав в меню из `ChapterCatalog`
  - Независимое ревью Фазы A, исправлено: оставленный у машины напарник завершал миссию в момент взятия ключа; во время катсцен камеры и таймер «Блефа» продолжали работать; старая реплика рации сбивала субтитры сцены.
- [x] Шаг 71 (Фаза B): Глава 4 «Черная смена» — терминал дешифровки, блокировка архива, 2 группы подкрепления, договор с именем Дэна, ячейки под таймером, `ChoiceOverlay` и `StoryState.trust_dan`
  - Найдено и исправлено: охранник застревал у торца перил на верхней площадке лестницы, встречные патрули запирали друг друга (`NavSteering`, исключения столкновений). Исправление действует во всех главах.
  - Независимое ревью Фазы B, исправлено: Дэн мог остаться запертым в вестибюле, и раненого Виктора было не спасти; выбор не открывался, если напарника подняли уже внутри зоны; стол терминала терял коллизию; после выбора можно было уйти без раненого напарника.
- [x] Шаг 72 (Фаза C): Глава 5 «Последняя доля» — стройка, пентхаус, вертолётная площадка, главный сейф под таймером подмоги; 3 финала отдельными 3D-сценами, эпилог, титры, `StoryState.endings_seen`
- [x] Шаг 73 (Фаза D): «Снаряжение» (4 улучшения, меню и экран итогов), «Настройки» (громкость, чувствительность, графика; меню и пауза), слышимые шаги, пресеты графики
  - Независимое ревью Фазы C, исправлено: с западной галереи пентхауса можно было спрыгнуть с крыши и застрять; вскрытие сейфа под сиреной засчитывалось как «без тревоги»; раненый Дэн стоял здоровым в сцене с папкой; после пропуска финала продолжалась стрельба; на рассвете шумел дождь.
- [x] Шаг 74 (Фаза E): сквозной тест кампании, аудит патрулей, утечек и управления, проверка интерфейса 16:9 и 20:9, случайная игра, замер производительности, пробная упаковка под Android
  - Независимое ревью Фаз D и E, исправлено: «Назад» на Android закрывал игру и терял настройки; бедное перепрохождение создавало скрытый долг в магазине; громкость пересчитывала графику; шаги были слышны сквозь стены на полную дальность.
  - Найдено и исправлено: путь охранника, построенный до открытия двери, обрывался, и он стоял вечно; кнопки экрана планирования были ниже 44 px.
  - `run_tests.gd`: `--shard=i/n` делит тесты по одному, а не наборами, — части получаются равными.
  - `project.godot`: возвращена строка `window/handheld/orientation=0`. Редактор Godot удалял её как значение по умолчанию, и `test_android_landscape_project_settings…` падал.


### Milestone 8 / кампания (StoryState, сохранение прогресса, Глава 2 «Мотель "Север"»)
- [x] Шаг 61: Ветка, `SPEC.md` (FR-45..FR-52), `PLAN.md`
- [x] Шаг 62: `SaveSystem` + `StoryState` (autoload `StoryStateService`, `user://savegame.json`), запись результата главы при эвакуации; раннер тестов пишет в отдельный файл сохранения
- [x] Шаг 63: Кнопка «Следующая глава: Мотель "Север"», Глава 2, сумма и debug-разблокировка в `MainMenu`
- [x] Шаг 64: `CutsceneManager` / `CutsceneShot`, `GuardAI.perception_enabled`; общая логика глав вынесена из `Chapter1Pier4` в `StoryChapter`
- [x] Шаг 65: `CommanderGuard` (220 HP, красный берет, повязка, метка), `CommanderPhone`, `TrunkCash` ($60000)
- [x] Шаг 66: Пропсы мотеля и `chapter_2_motel_north.tscn`; NavMesh проверен на все точки миссии, обе лестницы пройдены физически
- [x] Шаг 67: Интро, диалоги, финал, планирование со схемой мотеля (`MapSchematic`), сквозной сценарий в тестах
- [x] Шаг 68: Независимое ревью и исправления:
  - Телефон Командира мог упасть внутрь глухого блока здания, и глава становилась непроходимой. Теперь точка берётся как конец реального пути от выхода (проверено у стен, на лестнице и у машины, 4 поворота).
  - Патруль и напарник застревали у основания лестниц: точный проход поворотов и скольжение вдоль углов (`_tune_movement`, только Глава 2).
  - Показатели кампании всегда пересчитываются из результатов глав; стиль прохождения фиксируется в момент эвакуации.
  - `test_abilities.gd`: ожидание анимации не зависит от одного долгого кадра на загруженном ПК.
  - Проверка: `--import` (exit 0), `run_tests.gd` (**162 passed, 0 failed**, 6 шардов), `--quit-after 5` (exit 0), рендер на Mobile renderer (GTX 1650, 1280×720): ~60 FPS, до ~290 draw calls. На Android-устройстве не проверялось.
  - Защита Art Pass: контрольные суммы `resources/materials/`, всех файлов `assets/`, `test_arena.tscn` и `chapter_1_pier4.tscn` не изменились.

### Milestone 7 / редизайн (Архитектура «Причала №4», 3D-пропсы, видеонаблюдение и Lean)
- [x] Шаг 55: Ветка, `SPEC.md` (FR-41..FR-44), `PLAN.md`; `run_tests.gd` умеет `-- --shard=i/n` и `--suite=имя`, watchdog `300 с` (полный прогон на загруженном ПК не укладывался в `180 с`)
- [x] Шаг 56: Библиотека пропсов `scenes/props/` на `MeshKit`/`PropBody` (одна поверхность на материал, общие меши, только `BoxShape3D`)
- [x] Шаг 57: `SecurityCamera` — поворот, мигающий диод, `RayCast3D`, `IDLE -> SUSPICIOUS -> ALERT -> OFFLINE`, вызов охраны, `set_powered()` от щитка
- [x] Шаг 58: Lean — `Z`/`X`, кнопки-переключатели тач-HUD, `LeanShapeCast` против проваливания в стены
- [x] Шаг 59: `chapter_1_pier4.tscn` — крыша с фермами и 3 окнами, мостик, остеклённый офис, стальные лестницы, ворота, забор, силуэт порта, лужи, кабель «щиток -> камера»; NavMesh проверен на все точки миссии, обе лестницы пройдены физически
- [x] Шаг 60: Независимое ревью и исправления:
  - Хранилище закрыто потолком: раньше в него можно было спрыгнуть со 2-го этажа в обход двери Дэна (дыра была и в старой сцене).
  - Lean: поворот вплотную к стене ограничивается сразу, а не на следующем тике; фиксация снимается при выключении тач-HUD и нажатии `Z`/`X`.
  - Видимый конус камеры строится из реальных `vision_range` и угла; звук тревоги не накладывается; раннер падает, если не выбран ни один набор.
  - `CSGArena` разделена на `Yard`/`Hangar`/`Upper` (лимит света Mobile считается на меш); `Puddle` и лампа не записывают сгенерированные ресурсы в сцены.
  - Проверка: `--import` (exit 0), `run_tests.gd` (**135/135 passed, 0 failed**, 3 шарда), `--quit-after 5` (exit 0), рендер на Mobile renderer (GTX 1650): до ~100 draw calls в кадре. На Android-устройстве FPS не измерялся.
  - Защита Art Pass: `resources/materials/`, `assets/textures/`, `scenes/test_arena.tscn` не изменялись.

### Milestone 8 (Интеграция 3D-моделей персонажей Mixamo и анимаций)
- [x] Шаг 51: Ветка `feature/milestone-8-mixamo-models`, диагностика FBX, обновление `SPEC.md`/`PLAN.md`/`AGENTS.md`/`PROGRESS.md`, `WATCHDOG_TIMEOUT_SEC = 180.0`
- [x] Шаг 52: `CharacterModelSetup`, нуарная цветокоррекция, `Victor.fbx`/`Dan.fbx`/`Security.fbx` и `outfit_variant` в `chapter_1_pier4.tscn` (104/104 passed, 0 failed)
- [x] Шаг 53: `CharacterAnimator` (авто-ретаргетинг, блендинг) и скининговые прокси в `ColdCalculationAbility` (108/108 passed, 0 failed)
- [x] Шаг 54: Независимое ревью M8 (`CHANGES_REQUESTED` -> исправлены кодовые замечания), финальная проверка (108/108 passed, 0 failed), merge в `main` и push в GitHub
- [x] Фикс материалов охранников (`CharacterModelSetup`): читаемые множители `outfit_variant` (`0`: `(0.85, 0.85, 0.90)`, `1`: `(0.60, 0.75, 1.0)`, `2`: `(0.78, 0.85, 0.68)`), `roughness = 0.60`, контурный свет (`rim_enabled = true`, `rim = 0.3`, `rim_tint = 0.4`), защита кожи/лица (`Color.WHITE` для мультимешевых/мультиматериальных моделей при сохранении различий вариантов для одноатласного `Security.fbx`).
- [x] Финальный штрих недели (3D-пистолеты в руке + Android Landscape HUD):
  - `CharacterModelSetup.build_hand_pistol()` и пропуск `BoneAttachment3D` в `_collect_meshes()`.
  - `CharacterAnimator`: `BoneAttachment3D` (`RightHandAttachment`) на кости `RightHand` + `HandPistol` (с глушителем у Виктора, стандартный у Дэна и охранников), контекстная видимость (`GuardAI`: только `ALERT`; неактивные Виктор/Дэн: только `COMBAT_ASSIST`, скрыт при `talk`/Блефе и `DOWNED`).
  - `project.godot`: явно задан `window/handheld/orientation=0` (`Landscape`), подтверждены `mobile` / `canvas_items` / `expand`.
  - `scenes/hud.tscn`: устранено перекрытие `InteractionPromptLabel` и `MeleeButton`, кнопки верхней панели доведены до `48 px` по высоте, увеличен зазор `MovementButtons` над `TouchJoystick` (`18 px`, `separation = 10`).
  - Новый тестовый набор `tests/test_hand_weapons_and_android_readiness.gd` (TDD Red -> Green, проверка на `1280×720` и `1600×720`).
- [x] Быстрые визуальные фиксы (ПК-HUD и пистолет напарника):
  - `GameHUD.set_touch_hud_enabled()`: при выключенном тач-HUD скрываются `MovementButtons`, `CombatButtons`, `ActionButtons` (все 9 нижних кнопок действий) вместе с джойстиком и зоной обзора; на Android / при включённом тач-HUD все элементы видны.
  - `PlayerCharacter`: 3D-пистолет в правой руке неактивных Виктора и Дэна виден в покое, при ходьбе, приседе и `COMBAT_ASSIST`, и скрывается только при «Блефе» (`talk`), в `DOWNED` и при скрытом FPS-теле (обновление сразу в `set_active()`).

### Milestone 7 завершён (ветка `feature/milestone-7-heist-planning` -> `main`)

### Milestone 7 (Фаза планирования `HeistPlanningOverlay` и выполнение плана в `PartnerAI`)
- [x] Шаг 47: Ветка `feature/milestone-7-heist-planning`, обновление `SPEC.md`/`PLAN.md`/`AGENTS.md`/`PROGRESS.md`, `WATCHDOG_TIMEOUT_SEC = 140.0`
- [x] Шаг 48: Ресурс `HeistPlanData`, модификаторы снаряжения и выполнение `MOVE_TO_POINT` / `AUTO_BLUFF` в `PartnerAI` (98/98 passed, 0 ошибок)
- [x] Шаг 49: `PlanningMapCanvas`, `HeistPlanningOverlay` и интеграция в `TestArena` / `Chapter1Pier4` (101/101 passed, 0 ошибок)
- [x] Шаг 50: Независимое ревью M7 (`CHANGES_REQUESTED` -> исправлены 2 MAJOR + 4 MINOR), финальная проверка (101/101 passed, 0 ошибок), merge в `main` и push в GitHub

### Milestone 6 завершён (ветка `feature/milestone-6-partner-ai` -> `main`)

### Milestone 6 (Живой ИИ-напарник `PartnerAI`)
- [x] Шаг 42: Ветка `feature/milestone-6-partner-ai`, обновление `SPEC.md`/`PLAN.md`/`AGENTS.md`/`PROGRESS.md`, `WATCHDOG_TIMEOUT_SEC = 120.0`
- [x] Шаг 43: `PartnerAI` ядро (`FOLLOW` / `HOLD`, авто-HOLD при Блефе, присед, честный стелс в `GuardAI`) (86/86 passed, 0 ошибок)
- [x] Шаг 44: Боевая помощь `COMBAT_ASSIST` для Виктора и Дэна (90/90 passed, 0 ошибок)
- [x] Шаг 45: HUD-статус напарника, кнопка приказа (`G`) и интеграция в `TestArena` (91/91 passed, 0 ошибок)
- [x] Шаг 46: Независимое ревью M6 (`CHANGES_REQUESTED` -> исправлены 3 MAJOR + 4 MINOR), финальная проверка (93/93 passed, 0 ошибок), merge в `main` и push в GitHub

### Milestone 5.5 завершён (ветка `feature/milestone-5-5-polish-stealth-viewmodel` -> `main`)

### Milestone 5.5 (Подписи карты, Присед, Прыжок, WeaponViewModel и Цветной «Холодный расчёт»)
- [x] Шаг 37: Ветка `feature/milestone-5-5-polish-stealth-viewmodel`, обновление `SPEC.md`/`PLAN.md`/`PROGRESS.md` (FR-24: прозрачные кремовые подписи `#e6dcc8` с обводкой на карте уже в `be9dd65`)
- [x] Шаг 38: Приседание для стелса (`Ctrl`/`C` + кнопка) и прыжок (`Space` + кнопка) с шумом/звуком приземления (77/77 passed, 0 ошибок)
- [x] Шаг 39: Вид оружия от первого лица (`WeaponViewModel`) со слотом `.glb`, sway, отдачей и перезарядкой (79/79 passed, 0 ошибок)
- [x] Шаг 40: Цветная подсветка поверх ЧБ в «Холодном расчёте» Виктора (`Layer 20` `SubViewport`) (80/80 passed, 0 ошибок)
- [x] Шаг 41: Независимое ревью M5.5 (`CHANGES_REQUESTED` -> исправлены 1 MAJOR + ключевые MINOR), финальная проверка (80/80 passed, 0 ошибок), merge в `main` и push в GitHub

### Milestone 5 завершён (ветка `feature/milestone-5-polish-feel-hud-audio` -> `main`)

### Milestone 5 (Полировка атмосферы, Game Feel, Фонарики охраны, Релизный HUD и Аудио)
- [x] Шаг 30: Ветка `feature/milestone-5-polish-feel-hud-audio`, обновление `SPEC.md`/`PLAN.md`/`AGENTS.md`/`PROGRESS.md`, `WATCHDOG_TIMEOUT_SEC = 90.0`
- [x] Шаг 31: Фонарики охранников (`SpotLight3D`) и минималистичный `StateIndicator` (65/65 passed, 0 ошибок)
- [x] Шаг 32: FPS Game Feel (headbob, tilt, recoil, `MuzzleFlashLight`, screen shake) и виньетка урона/низкого HP (69/69 passed, 0 ошибок)
- [x] Шаг 33: Релизный нуарный HUD, скрытие ПК-хоткеев на Android и 2D-план склада `TacticalMapOverlay` (`M`) (71/71 passed, 0 ошибок)
- [x] Шаг 34: Процедурный `AudioManager` (autoload `AudioService` в `project.godot`) и игровые звуковые триггеры (73/73 passed, 0 ошибок)
- [x] Шаг 35: Косой плотный дождь (`amount = 340`, `align_y = true`) и 6 заземлённых светильников `LightFixtures` в `chapter_1_pier4.tscn` (73/73 passed, 0 ошибок)
- [x] Шаг 36: Независимое ревью M5 (`CHANGES_REQUESTED` -> исправлены 4 MAJOR + ключевые MINOR), финальная проверка (73/73 passed, 0 ошибок), merge в `main` и push в GitHub

### Milestone 4 (завершён и запушен в `origin/main`)

### Milestone 4 (Глава 1 «Причал №4», радиодиалоги, нуар, меню)
- [x] Шаг 25: Фикс стрельбы (`device = -1`, FPS-трейсер от ствола, вспышка, искры, хитмаркер, `dry_fire_attempted`, 56/56 passed) и обновление `SPEC.md`/`PLAN.md`/`AGENTS.md`/`PROGRESS.md`
- [x] Шаг 26: `RadioDialogueManager` и панель радиосубтитров `RadioPanel` в `GameHUD` (58/58 passed, 0 ошибок)
- [x] Шаг 27: `MainMenu`, `PauseMenu`, поддержка нескольких охранников в `TestArena` и `run/main_scene = main_menu.tscn` (61/61 passed, 0 ошибок)
- [x] Шаг 28: Сцена Главы 1 `chapter_1_pier4.tscn` (100% PBR, 2 этажа, NavMesh, свет, дождь, сюжетные триггеры, CSG-безопасное запекание NavMesh, 63/63 passed)
- [x] Шаг 29: Независимое ревью M4 (`CHANGES_REQUESTED` -> исправлены 4 MAJOR + ключевые MINOR), финальная проверка (63/63 passed, 0 ошибок), merge в `main` и push в GitHub

### Milestone 3 + Art Pass Шаг 1 (завершены и запушены в `origin/main`)

### Art Pass — Шаг 1 (выполнено разработчиком вручную в Godot Editor)
- [x] Настроены 5 PBR-материалов в `res://resources/materials/` (`mat_concrete`, `mat_concrete_plates`, `mat_asphalt`, `mat_bricks`, `mat_metal`) с `Color`/`Roughness`/`NormalGL` и `UV1 Triplanar`.
- [x] Материалы применены к геометрии `test_arena.tscn` и дочерним сценам (`clue_object.tscn`, `jammed_door.tscn` и др.) через `Surface Material Override` / `Material Override`.
- [x] Правило защиты Art Pass зафиксировано в `SPEC.md` и `AGENTS.md`.

### Milestone 3 (боевка, тревога, ранение/спасение и цикл ограбления)
- [x] Шаг 19: Обновлены `SPEC.md`, `PLAN.md`, `AGENTS.md`, `PROGRESS.md`, увеличен `WATCHDOG_TIMEOUT_SEC` до `55.0 с`
- [x] Шаг 20: `HealthComponent`, `DOWNED` (`30 с`), автопереключение в `CharacterSwitcher`, спасение (`2.5 м`, `50% HP`) и `mission_failed` (46/46 passed, 0 ошибок)
- [x] Шаг 21: Боевое поведение `GuardAI` (`100 HP`, `NEUTRALIZED`, `NoiseSystem`, преследование и стрельба с трейсером, пропуск вырубленных в `ColdCalculationAbility`) (50/50 passed, 0 ошибок)
- [x] Шаг 22: `CombatController`, бинды `FIRE_WEAPON`/`RELOAD_WEAPON`/`MELEE_ATTACK`, стрельба с разбросом/Aim Assist/перезарядкой, ближний бой и backstab (54/54 passed, 0 ошибок)
- [x] Шаг 23: `BonusSafe`, `ExtractionZone`, боевой HUD/экраны итога и точечная интеграция в `test_arena.tscn` (материалы и свет сохранены, 56/56 passed, 0 ошибок)
- [x] Шаг 24: Независимое ревью M3, фиксы (race-condition переключения на `DOWNED`, пауза дерева при завершении миссии, `tracer.create_tween()`, safe `look_at`, локальная ось pitch-разброса, `InputActions.FIRE_WEAPON`, toast-приоритет ранения, отступ кнопок HUD), финальная проверка, merge в `main` и push в GitHub

### Milestone 2.5 (завершён и запушен в `origin/main`)
- [x] Шаг 14: PBR-текстуры разложены по `assets/textures/{asphalt,brick,concrete,metal}/` (15 `.jpg`: только `Color`, `Roughness`, `NormalGL`), удалён `Metal025_1K-JPG_Metalness.jpg` и `.tmp_tex/`, обновлены `SPEC.md`/`PLAN.md`/`AGENTS.md`
- [x] Шаг 15: Плавная шкала подозрительности `suspicion` (`0.0 -> 1.0`, `~2.4 с`, `suspicion_changed`, 3D-полоска `SuspicionBarBg`/`SuspicionBarFill` + текстовый индикатор с `%`) в `GuardAI` (40/40 passed, 0 ошибок)
- [x] Шаг 16: «Блеф» Дэна — радиус `7 м`, работа в `PATROL`/`SUSPICIOUS` со сбросом подозрительности в 0, `availability_changed`, подсветка кнопки и «Блеф доступен» в `GameHUD` (42/42 passed, 0 ошибок)
- [x] Шаг 17: Трёхцветная подсветка в «Холодном расчёте» Виктора (янтарный — улики/интерактив, красный — охрана, холодный голубой — напарник, дедупликация по `instance_id`, исключение активного владельца и `Label3D`) (43/43 passed, 0 ошибок)
- [x] Шаг 18: Независимое ревью (`APPROVE`), точечные правки, финальная проверка, merge в `main` и push в GitHub

### Milestone 1 (завершён и запушен в `origin/main`)
- [x] Шаги 1–7: фундамент, профили, способности, контроллер, мультитач-HUD, GTA 5 `CharacterSwitcher`, CSG-арена, ревью (24/24 passed)

### Milestone 2 (ветка `feature/milestone-2-stealth-bluff` -> `main`)
- [x] Шаг 0: Пуш Milestone 1 в `https://github.com/Ali-bit-bot-ux/LastCut` и обновление документации под M2
- [x] Шаг 8: Слот `VisualRoot`, профили Виктора и Дэна (`character_id`) и разделение `Q`/`E`
- [x] Шаг 9: Система `Interactable` — щиток (Виктор), заклинившая дверь (Дэн), целевой кейс и HUD-промпт/кнопка
- [x] Шаг 10: `GuardAI` FSM (`PATROL -> SUSPICIOUS -> DISTRACTED -> ALERT`), `NavigationAgent3D`, конус зрения и 3D-индикатор
- [x] Шаг 11: Способность Дэна «Блеф» (`BluffAbility`) вместо заглушки и сохранение `DISTRACTED` при переключении
- [x] Шаг 12: Расширение CSG-сцены («Причал №4») и end-to-end интеграция полного цикла дуэта
- [x] Шаг 13: Независимое код-ревью M2, финальная проверка, merge в `main` и push в GitHub

## Решения и заметки
- Обнаружен установленный бинарник Godot `4.7.2.stable.official` по пути `D:\User\Загрузки\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`.
- В Godot 4.7 добавлен встроенный класс `VirtualJoystick`, поэтому наш джойстик назван `TouchJoystick` (`res://scripts/ui/virtual_joystick.gd`).
- `WorldEnvironment` пост-процессинг обесцвечивает также HDR-оверлей улик/охраны/напарника до оттенков разной яркости; для сохранения насыщенных 3 цветов поверх ЧБ на устройстве понадобится отдельный `SubViewport`/шейдер (отмечено в ревью M2.5 как non-blocking visual follow-up).
- Незакоммиченные пользовательские материалы в `resources/materials/` (`mat_*.tres`) не затрагивались и оставлены в рабочем каталоге.
- Milestone 1 успешно смержен в `main` и запушен в `https://github.com/Ali-bit-bot-ux/LastCut`.
- Шаг 8 проверен: `--import` и `--script res://tests/run_tests.gd` (25/25 passed, 0 ошибок). `VisualRoot` изолирует меши; добавлены `character_id` (`victor`/`dan`) и разделение `Q`/`E`.
- Шаг 9 проверен: `--import` и `--script res://tests/run_tests.gd` (29/29 passed, 0 ошибок). Реализованы `Interactable`, `ElectricPanelInteractable` (только `victor`), `JammedDoorInteractable` (только `dan`), `TargetCaseInteractable`, `SecurityCameraProp`, фокус игрока и кнопка/подсказка в `GameHUD`.
- Шаг 10 проверен: `--import` и `--script res://tests/run_tests.gd` (33/33 passed, 0 ошибок). Выровнены `cell_size = 0.25`, `cell_height = 0.25`, `agent_max_climb = 0.25`, `agent_radius = 0.5` в `NavMeshBuilder` для полного отсутствия предупреждений навигации.
- Шаг 11 проверен: `--import` и `--script res://tests/run_tests.gd` (36/36 passed, 0 ошибок и 0 предупреждений). `StubPulseAbility` заменён на `BluffAbility`; подтверждено сохранение `DISTRACTED` и фокуса на Дэне после переключения на Виктора.
- Шаг 12 проверен: `--import`, `--script res://tests/run_tests.gd` (37/37 passed, 0 ошибок и 0 предупреждений) и `--quit-after 5` (exit 0). Добавлены: защита фокуса от стен (`intersect_ray`), `Interactable.get_focus_position()` (центр `CollisionShape3D`), запекание NavMesh из `CSGCombiner3D.bake_collision_shape()`, `platform_on_leave = DO_NOTHING` у `PlayerCharacter`, сброс `queue_free()` между тестами в `run_tests.gd` и полный e2e-сценарий «Причала №4».
- Шаг 13 (независимое ревью M2 + исправления):
  - **Critical (`NavMeshBuilder`):** теперь запекает и `CSGCombiner3D.bake_collision_shape()`, и все активные `CollisionShape3D` на `StaticBody3D` (через `BoxMesh`/примитивы без предупреждений `RenderingServer`); `JammedDoor` реально блокирует NavMesh при закрытии и открывает проход в хранилище после взлома.
  - **`GuardAI`:** добавлено отслеживание `map_iteration`, убран переход к прямому движению при готовой карте навигации, кэшируются материалы 3D-маяка, `path_desired_distance`/`target_desired_distance` подняты до `0.9` (выше вертикального сдвига Recast `2 * cell_height = 0.50`).
  - **`BluffAbility`:** `state_changed` больше не шлёт `false` при неудачном повторном триггере во время активного отвлечения; радиус 4 м работает как голосовой/ближний (без LOS-проверки по `SPEC.md`).
  - **`GameHUD`:** добавлен `_controls_locked`, чтобы `set_interaction_prompt()` не разблокировал кнопку во время перелёта камеры.
  - **`PlayerCharacter`:** исключены коллайдеры напарников из raycast-проверки фокуса на `Interactable`.
  - **`scenes/test_arena.tscn`:** `SecurityCamera` опущена на стену `NorthDividerEast` (`y = 2.35, z = -1.9`).
  - Добавлены тесты: смена содержимого `VisualRoot` у охранника, повторный вызов «Блефа» вне радиуса и проверка NavMesh-блокировки/открытия двери `JammedDoor`.
  - Финальная проверка: `--import`, `--script res://tests/run_tests.gd` (**39/39 passed**, 0 ошибок и 0 предупреждений), `--quit-after 5` (exit 0).
- Шаг 28 проверен: `--import`, `--script res://tests/run_tests.gd` (**63/63 passed**, 0 ошибок и 0 предупреждений) и `--quit-after 5` (exit 0).
  - Исправлен баг отложенного запекания `CSGCombiner3D` в `TestArena._setup_navigation()`: ожидание `process_frame` + `physics_frame`, до 6 попыток до `get_polygon_count() > 0`, флаг `is_navigation_ready()` и сигнал `navigation_baked()`. Это устраняет гонку инициализации NavMesh как в тестах, так и на медленных Android-устройствах.
  - Создана двухэтажная сцена `scenes/chapter_1_pier4.tscn` (`Chapter1Pier4`) со 100% PBR-материалами, пологими рампами `StairWest`/`StairEast`, 3 охранниками, ACES/туманом/тёплым светом/`NightRain` и 5 сюжетными триггерами `RadioDialogueManager`.
- Шаг 54 (независимое ревью M8 + исправления):
  - **MAJOR (`character_animator.gd`):** добавлены `tree_exiting -> unbind` (с отключением в `unbind()`), `_anim_player.active = false` вместо пустого `root_node = ""` (полностью устранено предупреждение `invalid root_node path`), проверка `is_inside_tree()` перед `get_path_to()` и полная MD5-сигнатура скелета в ключе кэша `_retargeted_libraries` (вместо префикса первой кости).
  - **MINOR (`player_controller.gd`, `guard_ai.gd`, `cold_calculation_ability.gd`, `character_model_setup.gd`):** пауза `AnimationPlayer` при скрытии тела в FPS (`set_paused`), сброс в `ANIM_IDLE` (`blend = 0.0`) при `revive()`, приоритет `walk` над `talk` при перебивании «Блефа» в `FOLLOW`, ранний выход в `set_outfit_variant()`, соседние скининговые прокси `ColdCalcColorProxy` (`add_child(..., true)`, без двойного `transform`) и проверка `begins_with("ColdCalcColorProxy")`.
  - **Тесты:** добавлены `assert_not_null` на `Ch18`, проверки `albedo_color.a == 1.0`, `TRANSPARENCY_DISABLED`, `blend_time == 0.18`, `DOWNED -> revive()` без завала `75°` и сброса в `idle`; в `test_guard_flashlight_and_indicator.gd` безопасный `unbind()` + `queue_free()`.
  - **Важно для репозитория:** каталог `assets/models/` (~155 МБ бинарных FBX/PNG) пока не отслеживается в Git (`?? assets/models/`) — перед клонированием на другую машину/CI нужно настроить Git LFS.
  - Финальная проверка: `--import` (exit 0), `run_tests.gd` (**108/108 passed, 0 failed**, без `ObjectDB`-утечек и без `invalid root_node path`; остаётся 1 безвредная строка Dummy-рендерера `material_get_instance_shader_parameters` в `test_guard_flashlight_and_indicator.gd`), `--quit-after 5` (exit 0).
  - Защита Art Pass подтверждена: 0 изменений в `resources/materials/`, `assets/textures/`, `scenes/test_arena.tscn`, `scenes/electric_panel.tscn`; в `scenes/chapter_1_pier4.tscn` добавлены только 3 строки `outfit_variant`.
- Шаг 50 (независимое ревью M7 + исправления):
  - **MAJOR (`chapter_1_pier4.gd`, `partner_ai.gd`):** устранён пост-фактум флаг `_suppress_next_generic_bluff_dialogue` — теперь `_on_dan_bluff_state_changed()` напрямую проверяет `PartnerAI.Order.AUTO_BLUFF` у неактивного Дэна, чтобы не дублировать общую реплику «Заговорил охранника» поверх «Я его занял, давай, двигай!»; при мгновенном `AUTO_BLUFF` на точке не эмитится лишняя реплика прибытия «Я на месте, жду сигнала».
  - **MINOR:** защита `if not _planning_active: return` в `_on_heist_plan_confirmed()`, закрытие карты/паузы в `open_planning_phase()`, синхронизация `_runtime_state`/`_order`/`order_changed` при отмене тактического плана и в `notify_disabled()`, убран `_sync_paper_rect()` из `PlanningMapCanvas._draw()`, валидация `target_point_id` в `configure_points()`, убран дублирующий `_hud.bind_character()` в `apply_heist_plan()`, добавлен `AudioManager.stop_all()` перед `quit()` в `run_tests.gd`.
  - **Тесты:** `test_heist_planning.gd` проверяет реальный вызов `PartnerAI` -> `BluffAbility.trigger()` (без синтетического `emit`), отсутствие дубля общей реплики, блокировку `Esc`/`M`/`Tab`/`G` на экране планирования; `test_partner_plan_execution.gd` дополнен тестами `DOWNED` (сброс плана) и fallback `assign_auto_bluff()` на Викторе.
  - Финальная проверка: `--import` (exit 0), `run_tests.gd` (**101/101 passed, 0 failed**; в Dummy audio-драйвере остаётся безвредный хвост 4 `AudioStreamWAV`/`PlaybackWAV` при выходе), `--quit-after 5` (exit 0).
  - Защита Art Pass подтверждена по `git diff --name-only main...HEAD`: 0 изменений в `resources/materials/`, `assets/textures/`, `scenes/test_arena.tscn`, `scenes/chapter_1_pier4.tscn` и `scenes/electric_panel.tscn`.
- Шаг 46 (независимое ревью M6 + исправления):
  - **MAJOR (`partner_ai.gd`):** добавлена 3D-дистанция и проверка вертикального зазора (`vert_diff <= 1.8`) для ближнего боя Дэна (исключён удар через пол 2-го этажа в Главе 1).
  - **MAJOR (`partner_ai.gd`):** сохранён честный стелс (`_was_following_partner`) для `FOLLOW`-напарника во время перелёта камеры `CharacterSwitcher` (проверка `tree.current_scene` с fallback на цепочку родителей для headless-фикстур).
  - **MAJOR (`test_arena.gd`):** при активном «Блефе» нажатие `G` больше не переключает тихо отложенный приказ — выводится явный фидбэк с именем напарника из `profile.display_name`.
  - **MINOR:** честный спад `_combat_cooldown` без сброса при мигании LOS (`maxf(_combat_cooldown, 0.15)` при входе в `COMBAT_ASSIST` для естественной паузы реакции), троттлинг проверок потолка (`0.2 с`) при невозможности встать, отключение `PartnerOrderButton` при `DOWNED`/`DEAD`.
  - **Тесты:** добавлены регрессионные тесты на перелёт камеры, 2-й этаж для melee Дэна, HUD-переходы `В бою`/`Ранен` и блокировку `G` во время «Блефа». Финальная проверка: `run_tests.gd` (**93/93 passed**, 0 ошибок), `--quit-after 5` (exit 0).
  - Защита Art Pass подтверждена по `git diff --name-only main...HEAD`: 0 изменений в `resources/materials/`, `assets/textures/`, `scenes/test_arena.tscn`, `scenes/chapter_1_pier4.tscn` и `scenes/electric_panel.tscn`.
- Шаг 41 (независимое ревью M5.5 + исправления):
  - **MAJOR (`cold_calculation_ability.gd`):** подключение к `GuardAI.neutralized`, чтобы сразу удалять красный `ColdCalcColorProxy` и восстанавливать исходный `material_overlay` у вырубленного охранника во время активного «Холодного расчёта».
  - **MINOR:** добавлен `_exit_tree()` для очистки `_reload_tween` в `WeaponViewModel` и `_crouch_tween` в `PlayerCharacter`, проверка `_can_stand_up()` в `_on_health_downed()`, ранний выход при неизменном состоянии в `GameHUD.set_crouch_active()`, усилены тесты нейтрализации в «Холодном расчёте» и прыжка под низким потолком.
  - Защита Art Pass подтверждена по `git diff --name-only main...HEAD`: 0 изменений в `resources/materials/`, `assets/textures/`, `scenes/test_arena.tscn` и `scenes/electric_panel.tscn`.
  - Финальная проверка: `--import`, `run_tests.gd` (**80/80 passed**, 0 ошибок), `--quit-after 5` (exit 0).
- Шаг 36 (независимое ревью M5 + исправления):
  - **MAJOR (`chapter_1_pier4.tscn` + `electric_panel_interactable.gd`):** заземлены 4 светильника (`EntranceFixture` с перемычкой-линтелем над проёмом, `HangarPendant` на `PillarSW`, `OfficeFixture` в `WallNorth` и `OfficeLamp` на `y = 7.2`, `SecurityBeaconFixture` на `ContainerCenter`), `SecurityBeaconFixture/Bulb` привязан к `ElectricPanel.linked_nodes` (отключает эмиссию при обесточивании).
  - **MAJOR (`test_arena.gd` + `game_hud.gd`):** при открытой тактической карте курсор мыши освобождается (`MOUSE_MODE_VISIBLE`) и ввод заблокирован; пауза/экран финала автоматически закрывают карту и выключают `MapButton`.
  - **MAJOR (`audio_manager.gd` + `chapter_1_pier4.gd`):** добавлен `AudioManager.get_existing()` для `_exit_tree()` (без создания autoload при выключении сцены), очистка `stream = null` при выходе и восстановление громкости дождя при `set_muted(false)`.
  - **MAJOR (`game_hud.gd`):** покраска `HealthBar` переведена на дублированный `StyleBoxFlat.bg_color` (чистый красный при низком HP вместо грязно-коричневого `modulate`).
  - **MINOR:** исправлены координаты лестниц в `TacticalMapOverlay` (`[-16,-13]` и `[3.5,6.5]`), скрыт `[R]` в `dry_fire` на мобильных, исправлено накопление `apply_screen_shake()`, восстановлен `set_muted(false)` в `test_audio_manager.gd::after_each()`.
  - Защита Art Pass подтверждена по `git diff --name-only main...HEAD`: 0 изменений в `resources/materials/`, `assets/textures/`, `scenes/test_arena.tscn` и `scenes/electric_panel.tscn`.
  - Финальная проверка: `--import`, `run_tests.gd` (**73/73 passed**, 0 ошибок), `--quit-after 5` (exit 0).
- Полировка карты (после M5): синий sci-fi чертёж в `TacticalMapOverlay` заменён на нуарный бумажный план с фоном `res://assets/textures/ui/pier4_map_paper.jpeg` (1:1 `TextureRect` за маркерами, выравнивание по внутренней рамке `0.09..0.91`), удалена программная отрисовка сетки/стен/контейнеров, палитра маркеров/рамки/заголовка переведена на приглушённые чернильные тона; исправлено предупреждение `draw_rect()`. Проверено: `--import`, `run_tests.gd` (**74/74 passed**, 0 ошибок), `--quit-after 5` (exit 0).
- Шаг 29 (независимое ревью M4 + исправления):
  - **MAJOR (`chapter_1_pier4.tscn`):** точка патруля `EastB` сдвинута с `(8, 0, -5)` (внутри `PillarSE`) на `(9.2, 0, -4.5)`; поворот `SecurityCamera` изменён с 180° на `Transform3D(1,0,0,...)`, чтобы камера смотрела в ангар (`-Z`), а не в стену; закрыт зазор `0.3 м` у `JammedDoor` (`SafeWallSouth` + `SafeWallJambWest` с `mat_concrete_plates`).
  - **MAJOR (`test_arena.gd`):** добавлен монотонный токен `_nav_bake_generation` в `_setup_navigation()` и `_on_jammed_door_opened()`, а `navigation_baked` / `_navigation_ready = true` выставляются только при `get_polygon_count() > 0`.
  - **MAJOR (`game_hud.gd` + `test_arena.gd`):** снятие паузы сохраняет блокировку кнопок во время перелёта камеры `CharacterSwitcher.is_transitioning()`, на экране завершения миссии кнопка паузы выключается и скрывается `PausePanel`, добавлена проверка `_hud != null` перед `is_touch_hud_enabled()`.
  - **MINOR:** `_mission_ended`-защита в 3 триггерах `Chapter1Pier4`, `_radio_manager.clear()` при победе/поражении, ограничение `forward_offset` у `muzzle_pos` в `CombatController` (чтобы трассер не спавнился за стеной в упор).
  - **Тесты:** добавлены `assert_true(is_navigation_ready())` в `_wait_for_navigation()`, проверка достижимости `EastB` и направления `SecurityCamera`, проверка сохранения блокировки HUD при снятии паузы во время перелёта. Финальный прогон: `--import`, `run_tests.gd` (**63/63 passed**, 0 ошибок), `--quit-after 5` (exit 0).
  - Защита Art Pass подтверждена ревьюером по `git diff --name-only main...HEAD`: 0 изменений в `resources/materials/`, `assets/textures/`, `scenes/test_arena.tscn` и `scenes/electric_panel.tscn`.
