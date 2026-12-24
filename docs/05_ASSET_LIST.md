# Реестр ассетов

Состояние на 24.12.2026, фаза 3А.2. Пути даны от `game/`, то есть от `res://`. Исходники лежат в `assets_raw/`, в Git их нет.

Новый или заменённый ассет вносить сюда в том же коммите.

## Что мешает релизу в Steam

| № | Что | Что сделать |
|---|---|---|
| 1 | 🔴 8 звуков ElevenLabs: колокол Звонаря, решётка, печать, удар смерти | требует коммерческой лицензии или замены на CC0 до релиза Steam |
| 2 | 🟠 Гром, 4 файла: Freesound #97757, лицензия CC BY 4.0 | Указать автора в титрах, текст ниже |
| 3 | 🟡 7 исходников `.mp3` из `assets_raw/audio/` (на них построены 17 файлов `.ogg`) | Источник не записан. Подтвердить и сохранить ссылки на страницы |
| 4 | 🟡 Модели и звуки прототипа | Проверить, что условия Pillowfort разрешают продажу игры |
| 5 | 🟡 `crypt_ambience.mp3` | В метаданных стоит `Google`: похоже на генерацию через сервис Google. Уточнить условия или заменить |
| 6 | 🟡 `game/LICENSES.txt` | Перечислены Phaser, Three.js и Rapier, которых в игре нет. Перед релизом оставить Godot, добавить шрифты и гром |
| 7 | 🟡 Звонарь, его колокол, два паломника и Послушник: Hi3D Pro, лицензия «Частная» | До релиза проверить, что тариф даёт коммерческие права, и сохранить копию условий на дату генерации |

**Обозначения:** ✅ можно выпускать · 🟠 можно при выполнении условия · 🟡 нужно подтверждение · 🔴 нельзя без лицензии или замены.

**Откуда известен источник.** Модели — по генераторам в `tools/`. Звонарь, его колокол и анимации — по заданию режиссёра на фазу 2В.2, паломники и Послушник — на фазу 3А.2, условия Hi3D и Adobe на их сайтах не сверялись. Гром — по странице Freesound, проверена 23.12.2026. ElevenLabs и Pixabay названы режиссёром как источники проекта, но по отдельным файлам записей нет: здесь они разнесены по именам и формату исходников, поэтому разбивку нужно подтвердить.

**Текст для титров:** «Thunder-FP33-2XB3-STEREO_25-05-2010» by Duophonic, https://freesound.org/s/97757/, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Нарезано и выровнено по громкости.

## 3D-модели

Треугольники посчитаны по всему файлу, без LOD.

| Файл | Что это | Треуг. | Источник | Steam |
|---|---|---|---|---|
| `assets/models/candelabra.glb` | Напольный кованый канделябр, Акты I–II | 5 932 | Blender MCP, `tools/build_candelabra.py` | ✅ Своя работа |
| `assets/models/winch_lever.glb` | Лебёдка с рычагом и барабаном, Акт I | 3 980 | Blender MCP, `tools/build_winch_rigging.py` | ✅ Своя работа |
| `assets/models/pulley_bracket.glb` | Каменный кронштейн со шкивом | 672 | Blender MCP, `tools/build_winch_rigging.py` | ✅ Своя работа |
| `assets/models/chain_port.glb` | Проём для цепи в стене | 180 | Blender MCP, `tools/build_winch_rigging.py` | ✅ Своя работа |
| `assets/models/chain_link.glb` → `chain_link.res` | Звено цепи. В `.res` меш для MultiMesh | 120 | Blender MCP, `tools/build_winch_rigging.py` | ✅ Своя работа |
| `assets/models/stair_door.glb` | Дверь из крипты в неф. С одной стороны видно ~15 000 | 28 130 | Blender MCP, `tools/build_stair_door.py` | ✅ Своя работа |
| `assets/models/nave_pier.glb` | Неф: пучковая колонна | 1 446 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_arcade.glb` | Неф: стрельчатая арка аркады с архивольтом | 1 804 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_vault.glb` | Неф: ячейка нервюрного свода с замковым камнем | 3 038 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_aisle_wall.glb` | Неф: стена бокового нефа, окно с масверком, глухая аркада | 2 212 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_aisle_vault.glb` | Неф: крестовый нервюрный свод бокового нефа с замковым камнем | 1 202 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_aisle_rib.glb` | Неф: подпружная арка бокового нефа между травеями | 468 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_respond.glb` | Неф: пристенная пучковая полуколонна под своды | 482 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_corbel.glb` | Неф: угловая консоль под пятой свода | 188 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_west_center.glb` | Западная стена: проём двери крипты, глухая галерея, заложенная роза | 3 835 | Blender MCP, `tools/build_nave_ends.py` | ✅ Своя работа |
| `assets/models/nave_west_tower.glb` | Западная стена: портал башни с вимпергом и камерой под винтовую лестницу | 2 371 | Blender MCP, `tools/build_nave_ends.py` | ✅ Своя работа |
| `assets/models/nave_tower_grille.glb` | Створка кованой решётки башенного портала | 1 752 | Blender MCP, `tools/build_nave_ends.py` | ✅ Своя работа |
| `assets/models/nave_east_center.glb` | Восточная стена: портал Врат Средокрестия с тимпаном, глухой трифорий | 2 810 | Blender MCP, `tools/build_nave_ends.py` | ✅ Своя работа |
| `assets/models/nave_east_aisle.glb` | Восточная стена: торец бокового нефа с заложенным окном | 1 415 | Blender MCP, `tools/build_nave_ends.py` | ✅ Своя работа |
| `assets/models/nave_passage.glb` | Сводчатый проход за Вратами | 2 432 | Blender MCP, `tools/build_nave_ends.py` | ✅ Своя работа |
| `assets/models/nave_tomb.glb` | Саркофаг с аркатурой и сдвинутой крышкой | 1 530 | Blender MCP, `tools/build_nave_props.py` | ✅ Своя работа |
| `assets/models/nave_bench.glb` | Дубовая скамья | 868 | Blender MCP, `tools/build_nave_props.py` | ✅ Своя работа |
| `assets/models/nave_bench_broken.glb` | Дубовая скамья, сломанная | 768 | Blender MCP, `tools/build_nave_props.py` | ✅ Своя работа |
| `assets/models/nave_altar.glb` | Престол на подиуме, плита расколота | 2 880 | Blender MCP, `tools/build_nave_props.py` | ✅ Своя работа |
| `assets/models/nave_rubble.glb` | Обломки кладки и нервюр | 412 | Blender MCP, `tools/build_nave_props.py` | ✅ Своя работа |
| `assets/models/seal_pedestal.glb` | Железная печать: базальтовый столп | 1 051 | Blender MCP, `tools/build_nave_props.py` | ✅ Своя работа |
| `assets/models/seal_chains.glb` | Железная печать: диск, хомуты и цепи | 4 164 | Blender MCP, `tools/build_nave_props.py` | ✅ Своя работа |
| `assets/models/seal_rune.glb` | Железная печать: руна на диске | 64 | Blender MCP, `tools/build_nave_props.py` | ✅ Своя работа |
| `assets/models/gate_leaf.glb` | Створка Врат Средокрестия | 5 712 | Blender MCP, `tools/build_nave_props.py` | ✅ Своя работа |
| `assets/models/gate_lock.glb` | Навесной замок Врат | 269 | Blender MCP, `tools/build_nave_props.py` | ✅ Своя работа |
| `assets/models/bell_beam.glb` | Дубовая балка Погребального колокола со скобами | 828 | Blender MCP, `tools/build_nave_props.py` | ✅ Своя работа |
| `assets/models/chain_ends.glb` | Розетка и крюк висячей цепи | 456 | Blender MCP, `tools/build_nave_props.py` | ✅ Своя работа |
| `assets/models/cathedral_bell.glb` | Погребальный колокол | 1 676 | Claude Code, `tools/build_bell.py` | ✅ Своя работа |
| `assets/models/cathedral_bell_clapper.glb` | Язык колокола, отделён от него | 704 | Claude Code, `tools/build_bell.py` | ✅ Своя работа |
| `assets/models/bellringer.glb` | Безликий Звонарь: скелет 53 кости, 5 клипов, отдельный материал пустоты в капюшоне | 21 000 | Hi3D Pro, авториг Mixamo. Сборка и кисти: `tools/build_bellringer_model.py` | 🟡 Лицензия «Частная»: проверить коммерческие права |
| `assets/models/bellringer_handbell.glb` | Ручной колокол Звонаря | 3 704 | Hi3D Pro, чистая сетка по нему: `tools/build_handbell.py` | 🟡 Лицензия «Частная»: проверить коммерческие права |
| `assets/models/pilgrim_kneeling.glb` | «Покорный»: паломник на коленях, Акты I–II | 3 899 | Hi3D Pro, облегчение и карта: `tools/build_pilgrims.py` | 🟡 Hi3D Pro, лицензия «Частная» |
| `assets/models/pilgrim_crawling.glb` | «Боровшийся»: паломник ползёт к выходу, рука вытянута, Акты I–II | 3 899 | Hi3D Pro, облегчение и карта: `tools/build_pilgrims.py` | 🟡 Hi3D Pro, лицензия «Частная» |
| `assets/models/cobweb_corner.glb` | Паутина в углу | 2 416 | Pillowfort, `tools/build_horror_props.py` | 🟡 Проверить условия Pillowfort |
| `assets/models/gothic_lantern.glb` | Фонарь в руке игрока | 1 376 | Pillowfort, `tools/build_models.py` | 🟡 Проверить условия Pillowfort |
| `assets/models/portcullis_gate.glb` | Решётка ворот | 816 | Pillowfort, `tools/build_models.py` | 🟡 Проверить условия Pillowfort |
| `assets/models/hanging_chain.glb` | Висячая цепь | 700 | Pillowfort, `tools/build_models.py` | 🟡 Проверить условия Pillowfort |
| `assets/models/vault_rib_arch.glb` | Ребро свода | 512 | Pillowfort, `tools/build_models.py` | 🟡 Проверить условия Pillowfort |
| `assets/models/gothic_column.glb` | Пучковая колонна | 448 | Pillowfort, `tools/build_models.py` | 🟡 Проверить условия Pillowfort |
| `assets/models/stone_tomb.glb` | Саркофаг | 156 | Pillowfort, `tools/build_models.py` | 🟡 Проверить условия Pillowfort |
| `assets/models/stone_debris.glb` | Обломки камня | 60 | Pillowfort, `tools/build_models.py` | 🟡 Проверить условия Pillowfort |

Послушник пока не в игре: `assets_raw/models/novice_apose_mixamo.fbx` (18 000 треугольников, 0,63 МБ, не в Git) ждёт авторига Mixamo. Готовит его `tools/prepare_novice_mixamo.py`, источник — Hi3D Pro, 🟡 лицензия «Частная».

## Анимации

Клипы лежат внутри `bellringer.glb`. Игра берёт их из библиотеки `assets/animations/bellringer.res`: её собирает `tools/build_bellringer_library.gd`, он же ставит метки шагов. Правки поз — в `tools/build_bellringer_model.py`. Исходные `.fbx` — в `assets_raw/animations/bellringer/`.

| Клип | Что это | Длина, с | Источник | Steam |
|---|---|---|---|---|
| `idle` | Стойка | 8,33 | Mixamo / Adobe | ✅ Бесплатная коммерческая лицензия |
| `patrol` | Шаг: патруль и расследование | 1,50 | Mixamo / Adobe | ✅ Бесплатная коммерческая лицензия |
| `chase` | Бег в погоне | 0,83 | Mixamo / Adobe | ✅ Бесплатная коммерческая лицензия |
| `search` | Осмотр на месте | 7,83 | Mixamo / Adobe | ✅ Бесплатная коммерческая лицензия |
| `kill_strike` | Захват и удар колоколом, удар в 1,02 с | 1,60 | Mixamo / Adobe, перемонтирован в проекте | ✅ Бесплатная коммерческая лицензия |

## Звуки `.ogg`: нарезка из живых и сгенерированных записей

Все файлы лежат в `assets/audio/ogg/`, нарезает их `tools/cut_audio.py`. Исходники — в `assets_raw/audio/`.

| Файл | Что это | Исходник | Источник | Steam |
|---|---|---|---|---|
| `thunder_1…4.ogg` | Гром, 4 раската | `97757__duophonic__thunder-fp33….flac` | Freesound #97757, Duophonic | 🟠 CC BY 4.0: автор в титрах |
| `bellringer_bell_1…3.ogg` | Колокол Звонаря, патруль | `Single_heavy_rusted__#1…3.wav` | ElevenLabs | 🔴 требует коммерческой лицензии или замены на CC0 до релиза Steam |
| `bellringer_bell_alert.ogg` | Колокол Звонаря, тревога | `Loud_harsh_aggressiv_#4.wav` | ElevenLabs | 🔴 требует коммерческой лицензии или замены на CC0 до релиза Steam |
| `bellringer_bell_soft.ogg` | Тихий звон при ходьбе. Сейчас не используется | `Soft_muffled_metalli_#2.wav` | ElevenLabs | 🔴 требует коммерческой лицензии или замены на CC0 до релиза Steam |
| `kill_bell_strike.ogg` | Удар в сцене смерти | `kill_bell_strike.wav` | ElevenLabs | 🔴 требует коммерческой лицензии или замены на CC0 до релиза Steam |
| `portcullis_raise.ogg` | Подъём решётки | `portcullis_raise.wav` | ElevenLabs | 🔴 требует коммерческой лицензии или замены на CC0 до релиза Steam |
| `seal_chain_strain.ogg` | Натяжение цепи печати | `seal_chain_strain.wav` | ElevenLabs | 🔴 требует коммерческой лицензии или замены на CC0 до релиза Steam |
| `player_step_1…6.ogg` | Шаги игрока | `бетонные шаги.mp3` | Pixabay (подтвердить) | 🟡 Вероятно Pixabay: найти страницу файла и сохранить ссылку |
| `bellringer_step_1…5.ogg` | Шаги Звонаря | `Медленые глухие шаги для большого существа.mp3` | Pixabay (подтвердить) | 🟡 Вероятно Pixabay: найти страницу файла и сохранить ссылку |
| `player_breath.ogg` | Дыхание игрока, петля | `мужское дыхание.mp3` | Pixabay (подтвердить) | 🟡 Вероятно Pixabay: найти страницу файла и сохранить ссылку |
| `nave_wind.ogg` | Ветер в нефе, петля | `ветер глухой гул.mp3` | Pixabay (подтвердить) | 🟡 Вероятно Pixabay: найти страницу файла и сохранить ссылку |
| `stair_door_wind.ogg` | Ветер за дверью, из `nave_wind.ogg` | `ветер глухой гул.mp3` | Pixabay (подтвердить) | 🟡 Вероятно Pixabay: найти страницу файла и сохранить ссылку |
| `stair_door_open.ogg` | Дверь открывается | `Открытие двери.mp3` | Pixabay (подтвердить) | 🟡 Вероятно Pixabay: найти страницу файла и сохранить ссылку |
| `stair_door_close.ogg` | Дверь закрывается | `Закрытие двери с 02сек.mp3` | Pixabay (подтвердить) | 🟡 Вероятно Pixabay: найти страницу файла и сохранить ссылку |
| `funeral_bell.ogg` | Погребальный колокол | `Далекий глубокий резонанс церковного колокола.mp3` | Pixabay (подтвердить) | 🟡 Вероятно Pixabay: найти страницу файла и сохранить ссылку |

## Звуки прототипа

Все файлы лежат в `assets/audio/`.

| Файл | Что это | Источник | Steam |
|---|---|---|---|
| `lantern_open.wav` | Фонарь открыт | Pillowfort, синтез в `tools/gen_sfx.py` | 🟡 Проверить условия Pillowfort |
| `lantern_close.wav` | Фонарь закрыт | Pillowfort, синтез в `tools/gen_sfx.py` | 🟡 Проверить условия Pillowfort |
| `lever_pull.wav` | Рычаг лебёдки | Pillowfort, синтез в `tools/gen_sfx.py` | 🟡 Проверить условия Pillowfort |
| `water_drip.wav` | Капли воды | Pillowfort, синтез в `tools/gen_sfx.py` | 🟡 Проверить условия Pillowfort |
| `heartbeat_pulse.wav` | Сердцебиение | Pillowfort, генератор не сохранился | 🟡 Проверить условия Pillowfort |
| `chain_snap.wav` | Срыв цепи печати | Pillowfort, генератор не сохранился | 🟡 Проверить условия Pillowfort |
| `belltower_door_open.wav` | Открываются врата средокрестия | Pillowfort, генератор не сохранился | 🟡 Проверить условия Pillowfort |
| `crypt_ambience.mp3` | Фон крипты | Pillowfort, генератор не сохранился; в метаданных `Google` | 🟡 Уточнить условия сервиса или заменить |

`assets/audio/events/*.tres` — настройки проигрывания этих файлов, своих записей в них нет.

## Шрифты

Лежат в `assets/fonts/`. Текст лицензии — `assets/fonts/OFL.txt`, он должен войти в релиз. Перед релизом добавить в него строки авторов: сейчас там только общий текст.

| Файл | Где виден | Источник | Steam |
|---|---|---|---|
| `Spectral-Regular.ttf` | Основной текст, меню | © 2017 The Spectral Project Authors | ✅ SIL OFL 1.1 |
| `Spectral-Bold.ttf` | Заголовки | © 2017 The Spectral Project Authors | ✅ SIL OFL 1.1 |
| `NotoSans-Bold.ttf` | Запасной шрифт | © 2012 Google | ✅ SIL OFL 1.1 |
| `NotoSansSymbols2-Regular.ttf` | Запасной, символы | © 2017 Google | ✅ SIL OFL 1.1 |
| `NotoEmoji-Regular.ttf` | Запасной, символы | © 2013, 2022 Google | ✅ SIL OFL 1.1 |

## Шейдеры

Лежат в `assets/shaders/`. Материалы `mat_*.tres` в той же папке построены на них.

| Файл | Для чего | Источник | Steam |
|---|---|---|---|
| `manga_surface.gdshader` | Камень, железо, дерево: тушь и штриховка | Pillowfort, доработан в проекте | 🟡 Проверить условия Pillowfort |
| `manga_ink.gdshaderinc` | Общая штриховка для `manga_surface` и `manga_relief` | Pillowfort, доработан в проекте | 🟡 Проверить условия Pillowfort |
| `manga_relief.gdshader` | Останки паломников: та же тушь по карте нормалей | Claude Code поверх `manga_ink.gdshaderinc` | 🟡 Проверить условия Pillowfort |
| `manga_bellringer.gdshader` | Роба Звонаря | Pillowfort, доработан в проекте | 🟡 Проверить условия Pillowfort |
| `manga_void.gdshader` | Чёрная пустота в капюшоне Звонаря, без света и бликов | Claude Code | ✅ Своя работа |
| `manga_post.gdshader` | Контуры, зерно, алый канал на весь экран | Pillowfort, доработан в проекте | 🟡 Проверить условия Pillowfort |
| `manga_viewmodel.gdshader` | Рука и фонарь игрока | Pillowfort | 🟡 Проверить условия Pillowfort |
| `manga_viewmodel_flame.gdshader` | Пламя фонаря | Pillowfort | 🟡 Проверить условия Pillowfort |
| `manga_viewmodel_outline.gdshader` | Контур руки и фонаря | Pillowfort | 🟡 Проверить условия Pillowfort |
| `ui_vignette.gdshader` | Виньетка HUD | Pillowfort | 🟡 Проверить условия Pillowfort |
| `manga_scratches.gdshader` | Надпись, выцарапанная на двери | Claude Code | ✅ Своя работа |

## Интерфейс и текстуры

| Файл | Что это | Источник | Steam |
|---|---|---|---|
| `assets/ui/ornaments/*.svg`, `fading_rule.tres` | Рамка, трилистники, указатели, ползунок: 7 файлов | Claude Code | ✅ Своя работа |
| `assets/ui/menu/crypt_placeholder_01…12.png` | Временный фон меню: кадры самой игры | `tools/render_menu_placeholder.gd` | ✅ Кадры игры. Позже замена на Veo |
| `assets/textures/stair_door_scratches.png` | Царапины надписи на двери | `tools/draw_door_scratches.py` | ✅ Своя работа |
| `assets/textures/bellringer_normal.png` | Карта нормалей Звонаря, 2048² | Запечена с модели Hi3D Pro, `tools/bake_normals.py` | 🟡 Как у модели Звонаря |
| `assets/textures/bellringer_handbell_normal.png` | Карта нормалей колокола, 1024² | Запечена с модели Hi3D Pro, `tools/bake_normals.py` | 🟡 Как у модели колокола |
| `assets/textures/pilgrim_kneeling_normal.png`, `pilgrim_crawling_normal.png` | Карты нормалей паломников, 1024² | Запечены с моделей Hi3D Pro, `tools/bake_normals.py` | 🟡 Hi3D Pro, лицензия «Частная» |
| `assets/textures/novice_normal.png` | Карта нормалей Послушника, 2048². Ждёт модели после авторига | Запечена с модели Hi3D Pro, `tools/bake_normals.py` | 🟡 Hi3D Pro, лицензия «Частная» |
