# Реестр ассетов

Состояние на 28.12.2026, фаза 7Г.1. Пути даны от `game/`, то есть от `res://`. Исходники лежат в `assets_raw/`, в Git их нет.

Новый или заменённый ассет вносить сюда в том же коммите.

## Что мешает релизу в Steam

| № | Что | Что сделать |
|---|---|---|
| 2 | 🟠 Гром, 4 файла: Freesound #97757, лицензия CC BY 4.0 | Автор указан в титрах (`CreditsScreen.tscn`), текст ниже. Не убирать |
| 7 | 🟠 Звонарь, его колокол, два паломника, Послушник, скелет Крипты `crypt_skeleton.glb` и «Плачущая Заступница» `weeping_statue.glb`, Большой колокол `tower_great_bell.glb`, горгулья `broken_gargoyle.glb` и Предшественник `tower_predecessor.glb`, их карты нормалей: Hi3D Pro | Коммерческие права на тарифе Pro подтверждены Режиссёром 24.12.2026 (Terms of Use §4.3 и FAQ Hi3D). `Created with Hi3D` стоит в титрах (`CreditsScreen.tscn`). Осталось сохранить копию условий |
| 8 | 🟠 Гравюра крипты `crypt_engraving.png` и кадры-вспышки `flash_01_road.png`, `flash_02_courtyard.png`, `flash_02_gates.png`, `flash_03_eclipse_ritual.png`, `flash_04_wound_crimson.png`, иконка игры `app_icon.png` и `app_icon.ico` | Gemini (Google), генерация по заданию Режиссёра. По Условиям использования Google компания не заявляет прав на созданный контент; копия условий сохранена в `assets_raw/licenses/`. Обязательно указать в Steam AI Disclosure |

Закрыто в фазе 7В: № 1 (звуки ElevenLabs), № 5 (фон крипты), № 6 (`game/LICENSES.txt`).

Закрыто в фазе 7В.1: № 4. Модели, звуки и шейдеры прототипа Pillowfort удалены вместе с генераторами и заменены своей работой ✅.

Закрыто в фазе 7Г: № 3 (Pixabay) ✅. Подтверждено Terms of Service в `assets_raw/licenses/Terms of Service - Pixabay.html`, редакция от 20.10.2026, проверено 28.12.2026. Раздел 5 разрешает бесплатно использовать и менять звуки в коммерческой игре, раздел 6 не требует указывать автора. По решению Режиссёра в титрах стоит благодарность: «Additional sound effects via Pixabay». Это 8 исходников `.mp3` из `assets_raw/audio/`, на них построен 21 файл `.ogg`. **Ограничение:** продавать и раздавать эти звуки отдельно от игры нельзя, поэтому в саундтрек Supporter Pack DLC их не класть.

Закрыто в фазе 7В.2: № 9 (фон меню Veo). Кадры удалены, меню — живая 3D-сцена из своих моделей и Звонаря. Папка `game/pillowfort/` удалена: от прототипа в проекте ничего не осталось.

**Обозначения:** ✅ можно выпускать · 🟠 можно при выполнении условия · 🟡 нужно подтверждение · 🔴 нельзя без лицензии или замены.

**Откуда известен источник.** Модели — по генераторам в `tools/`. Звонарь, его колокол и анимации — по заданию режиссёра на фазу 2В.2, паломники и Послушник — на фазу 3А.2, права Hi3D Pro подтвердил Режиссёр, условия Adobe на сайте не сверялись. Гром — по странице Freesound, проверена 23.12.2026. ElevenLabs: 14 исходников в `assets_raw/audio/elevenlabs_commercial/` созданы 28.12.2026, внутри оплаченного периода Starter (квитанция от 27.12.2026 в `assets_raw/licenses/`). Pixabay как источник `.mp3` подтвердил Режиссёр, условия сверены по сохранённой странице Terms of Service.

**Текст для титров:** «Thunder-FP33-2XB3-STEREO_25-05-2010» by Duophonic, https://freesound.org/s/97757/, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Нарезано и выровнено по громкости. С фазы 6В он стоит в титрах: `assets/ui/credits_content.tres`.

**Лицензии в поставке.** `game/LICENSES.txt` — Godot, шрифты, гром, Hi3D. `game/LICENSES_GODOT.txt` — компоненты самого движка, список выдал сам Godot. Оба файла попадают в `.pck`; в папку билда для Steam их положить ещё и рядом с `.exe`, чтобы игрок мог открыть.

**Что указать в Steam AI Disclosure:** звуки ElevenLabs, 3D-модели Hi3D, картинки Gemini (гравюра, кадры-вспышки и иконка игры).

## 3D-модели

Треугольники посчитаны по всему файлу, без LOD.

| Файл | Что это | Треуг. | Источник | Steam |
|---|---|---|---|---|
| `assets/models/menu_belfry.glb` | Главное меню: проём колокольни со стрельчатой аркой, сводом, парапетом и кронштейном под фонарь | 5 732 | Blender, `tools/build_menu_belfry.py` | ✅ Своя работа |
| `assets/models/candelabra.glb` | Напольный кованый канделябр, Акты I–III | 5 932 | Blender MCP, `tools/build_candelabra.py` | ✅ Своя работа |
| `assets/models/winch_lever.glb` | Лебёдка с рычагом и барабаном, Акт I | 3 980 | Blender MCP, `tools/build_winch_rigging.py` | ✅ Своя работа |
| `assets/models/pulley_bracket.glb` | Каменный кронштейн со шкивом | 672 | Blender MCP, `tools/build_winch_rigging.py` | ✅ Своя работа |
| `assets/models/chain_port.glb` | Проём для цепи в стене | 180 | Blender MCP, `tools/build_winch_rigging.py` | ✅ Своя работа |
| `assets/models/chain_link.glb` → `chain_link.res` | Звено цепи. В `.res` меш для MultiMesh | 120 | Blender MCP, `tools/build_winch_rigging.py` | ✅ Своя работа |
| `assets/models/stair_door.glb` | Дверь между актами: крипта → неф → Средокрестие. С одной стороны видно ~15 000 | 28 130 | Blender MCP, `tools/build_stair_door.py` | ✅ Своя работа |
| `assets/models/nave_pier.glb` | Неф: пучковая колонна | 2 416 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_arcade.glb` | Неф: стрельчатая арка аркады с архивольтом | 1 502 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_vault.glb` | Неф: ячейка нервюрного свода с замковым камнем | 3 038 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_aisle_wall.glb` | Неф: стена бокового нефа, окно с масверком, глухая аркада | 2 212 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_aisle_vault.glb` | Неф: крестовый нервюрный свод бокового нефа с замковым камнем | 1 202 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_aisle_rib.glb` | Неф: подпружная арка бокового нефа между травеями | 468 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_respond.glb` | Неф: пристенная пучковая полуколонна под своды | 482 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_corbel.glb` | Неф: угловая консоль под пятой свода | 188 | Blender MCP, `tools/build_nave_bay.py` | ✅ Своя работа |
| `assets/models/nave_west_center.glb` | Западная стена: проём двери крипты, глухая галерея | 3 291 | Blender MCP, `tools/build_nave_ends.py` | ✅ Своя работа |
| `assets/models/nave_west_tower.glb` | Западная стена: портал башни с вимпергом, камерой под винтовую лестницу и глухими арками контрфорсов | 2 944 | Blender MCP, `tools/build_nave_ends.py` | ✅ Своя работа |
| `assets/models/nave_tower_grille.glb` | Створка кованой решётки башенного портала | 1 752 | Blender MCP, `tools/build_nave_ends.py` | ✅ Своя работа |
| `assets/models/nave_east_center.glb` | Восточная стена: портал Врат Средокрестия с тимпаном, глухой трифорий | 2 249 | Blender MCP, `tools/build_nave_ends.py` | ✅ Своя работа |
| `assets/models/nave_east_aisle.glb` | Восточная стена: торец бокового нефа с заложенным окном | 1 415 | Blender MCP, `tools/build_nave_ends.py` | ✅ Своя работа |
| `assets/models/nave_passage.glb` | Сводчатый проход за Вратами с проёмом двери в Акт III | 2 453 | Blender MCP, `tools/build_nave_ends.py` | ✅ Своя работа |
| `assets/models/gallery_arcade.glb` | Эмпоры: арка в неф со сдвоенным масверком | 2 002 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/gallery_balustrade.glb` | Эмпоры: резной парапет травеи | 1 476 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/gallery_floor.glb` | Эмпоры: пол травеи | 2 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/gallery_vault.glb` | Эмпоры: нервюрный свод | 1 062 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/gallery_vault_broken.glb` | Эмпоры: свод с проломом до кровли, над завалом | 1 132 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/gallery_rib.glb` | Эмпоры: подпружная арка между травеями | 352 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/gallery_respond.glb` | Эмпоры: пристенная полуколонна | 482 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/gallery_wall.glb` | Эмпоры: стена с глубокой нишей и окном-окулюсом | 1 144 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/gallery_wall_novice.glb` | Эмпоры: камера Послушника: свод с проломом, кольцо под замок, лаз с покосившейся решёткой | 3 005 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/gallery_collapse.glb` | Эмпоры: завал — блоки, балки, нервюры | 1 528 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/gallery_west_end.glb` | Эмпоры: западный торец с порталом башни | 1 544 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/gallery_east_end_n.glb` | Эмпоры: восточный торец с дверью трифория, север | 1 261 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/gallery_east_end_s.glb` | То же, юг | 1 261 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/tribune_rose.glb` | Западная трибуна: стена с Окном-Розой | 7 756 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/tribune_side.glb` | Западная трибуна: боковая стена с проходом | 1 677 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/tribune_pier.glb` | Западная трибуна: каменный устой | 908 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/tribune_balustrade.glb` | Западная трибуна: парапет | 1 412 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/tribune_floor.glb` | Западная трибуна: пол и карниз | 16 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/east_triforium.glb` | Восточный трифорий над Вратами: проход, колонки, парапет | 8 733 | Blender, `tools/build_nave_gallery.py` | ✅ Своя работа |
| `assets/models/tower_stair_n.glb` | Северо-западная винтовая лестница, из них 2 608 — невидимая коллизия | 11 276 | Blender, `tools/build_nave_towers.py` | ✅ Своя работа |
| `assets/models/tower_stair_s.glb` | Юго-западная винтовая лестница, из них 2 608 — невидимая коллизия | 11 276 | Blender, `tools/build_nave_towers.py` | ✅ Своя работа |
| `assets/models/nave_tomb.glb` | Саркофаг с аркатурой, крышку можно сдвинуть | 1 550 | Blender MCP, `tools/build_nave_props.py` | ✅ Своя работа |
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
| `assets/models/bellringer.glb` | Безликий Звонарь: скелет 53 кости, 5 клипов, отдельный материал пустоты в капюшоне | 21 000 | Hi3D Pro, авториг Mixamo. Сборка и кисти: `tools/build_bellringer_model.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/models/bellringer_handbell.glb` | Ручной колокол Звонаря | 3 704 | Hi3D Pro, чистая сетка по нему: `tools/build_handbell.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/models/pilgrim_kneeling.glb` | «Покорный»: паломник на коленях, Акты I–III | 3 899 | Hi3D Pro, облегчение и карта: `tools/build_pilgrims.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/models/pilgrim_crawling.glb` | «Боровшийся»: паломник ползёт к выходу, рука вытянута, Акты I–III | 3 899 | Hi3D Pro, облегчение и карта: `tools/build_pilgrims.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/models/novice.glb` | Искалеченный Послушник: рост 1.83 м, 65 костей, 5 клипов, повязка `BlindfoldMesh` отдельно, лицо и глаза под ней — свои меши | 17 985 | Hi3D Pro, авториг Mixamo. Сборка, лицо: `tools/build_novice_model.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/models/novice_beam.glb` | Балка с железными хомутами и полосой, придавившая голень | 432 | Blender, `tools/build_novice_props.py` | ✅ Своя работа |
| `assets/models/novice_shackle.glb` | Окова на щиколотке | 304 | Blender, `tools/build_novice_props.py` | ✅ Своя работа |
| `assets/models/novice_lock.glb` | Ржавый замок Послушника, 15 см | 461 | Blender, `tools/build_novice_props.py` | ✅ Своя работа |
| `assets/models/novice_cell_grille.glb` | Решётка камеры Послушника: целая и выломанная створки, глыба целая и расколотая | 2 960, в кадре 2 012 (целая) или 2 108 (выломанная) | Blender, `tools/build_novice_props.py` | ✅ Своя работа |
| `assets/models/novice_cell_relics.glb` | Утварь ризницы в камере Послушника: покосившиеся доски, фолианты, свитки, кадило, тряпьё, обломки | 6 226 | Blender, `tools/build_novice_props.py` | ✅ Своя работа |
| `assets/models/rose_wheel_stand.glb` | Штурвал Розы: стойка, циферблат с шестью знаками, кованое колесо с указателем | 7 712 | Blender, `tools/build_rose_mechanism.py` | ✅ Своя работа |
| `assets/models/rose_shutters.glb` | Заслонка в раме Окна-Розы: три кольца и валы от штурвалов | 8 588 | Blender, `tools/build_rose_mechanism.py` | ✅ Своя работа |
| `assets/models/rose_tablet.glb` | Каменная табличка «Три круга Розы» с осями парных знаков | 3 333 | Blender, `tools/build_rose_mechanism.py` | ✅ Своя работа |
| `assets/models/clue_eclipse_shrine.glb` | Улика «Судьи»: киот с медальоном «Затмение» | 2 725 | Blender, `tools/build_rose_clues.py` | ✅ Своя работа |
| `assets/models/clue_step_medallion.glb` | Улика «Стража»: медальон «Шаг» в полу | 800 | Blender, `tools/build_rose_clues.py` | ✅ Своя работа |
| `assets/models/gothic_lectern.glb` | Улика «Судьи»: пюпитр с прикованной хроникой | 3 879 | Blender, `tools/build_rose_clues.py` | ✅ Своя работа |
| `assets/models/gothic_relief_tablet.glb` | Улика «Свидетеля»: барельеф в стене | 2 312 | Blender, `tools/build_rose_clues.py` | ✅ Своя работа |
| `assets/models/nave_sigil_1…6.glb` | Плиты нефа со знаками: Трилистник, Крест-решётка, Рассечённый круг, Двойной серп, Ромб-остриё, Звезда | 672–833 | Blender, `tools/build_rose_clues.py` | ✅ Своя работа |
| `assets/models/gate_code_lock.glb` | Кодовый засов Врат: три диска со знаками плит и брус | 5 748 | Blender, `tools/build_gate_code_lock.py` | ✅ Своя работа |
| `assets/models/gate_bolt_keeper.glb` | Скоба под брус засова на левой створке | 356 | Blender, `tools/build_gate_code_lock.py` | ✅ Своя работа |
| `assets/models/crypt_engraving_frame.glb` | Готическое ретабло гравюры с полотном внутри, Акт I | 2 807 | Blender, `tools/build_engraving_frame.py` | ✅ Своя работа |
| `assets/models/cobweb_corner.glb` | Паутина в углу: радиальные нити к двум стенам, рваная ловчая спираль с провисом | 1 770 | Blender, `tools/build_cobweb.py` | ✅ Своя работа |
| `assets/models/penitent_collar.glb` | Покаянный ошейник «Покорного»: обруч с замком, кандалы, короткая цепь и кованая плита | 656 | Blender, `tools/build_penitent_collar.py` | ✅ Своя работа |
| `assets/models/iron_prybar.glb` | Железный прут, обломок решётки: прямой и погнутый | 496, в кадре 248 | Blender, `tools/build_iron_prybar.py` | ✅ Своя работа |
| `assets/models/crypt_columbarium.glb` | Колумбарий Крипты: портал, три травеи нервюрных сводов, ниши с плитами, урнами и костями, эпитафия | 31 227 | Blender, `tools/build_columbarium.py` | ✅ Своя работа |
| `assets/models/crypt_ceiling_grate.glb` | Кованая решётка продуха в своде колумбария | 2 988 | Blender, `tools/build_columbarium.py` | ✅ Своя работа |
| `assets/models/winch_pin.glb` | Железный клин храповика с кольцом | 332 | Blender, `tools/build_columbarium.py` | ✅ Своя работа |
| `assets/models/journal_pickup.glb` | «Записи паломника»: раскрытая книжка в потёртой коже, ремешки и обломок угля | 512 | Blender, `tools/build_journal_pickup.py` | ✅ Своя работа |
| `assets/models/crypt_skeleton.glb` | Скелет в капюшоне у надгробия, Акт I. Карта нормалей 1024², материал `mat_crypt_skeleton.tres` | 3 945 | Hi3D Pro. Сборка: `tools/build_pilgrims.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/models/crypt_memorial.glb` | Саркофаг с местом под надпись, Акт I: замкнутый короб и крышка с рельефным крестом | 936 | Blender, `tools/build_crypt_memorial.py` | ✅ Своя работа |
| `assets/models/crypt_pit.glb` | «Яма Сомневающихся»: колодец грубой кладки 2 × 2 × 2.2 м, обвязка проёма, дно | 2 198 | Blender, `tools/build_crypt_pit.py` | ✅ Своя работа |
| `assets/models/crypt_pit_grate.glb` | Кованая напольная решётка ямы с наружным запором: засов, скобы, висячий замок | 3 859 | Blender, `tools/build_crypt_pit.py` | ✅ Своя работа |
| `assets/models/crypt_pit_lantern.glb` | Разбитый готический фонарь без огня, в яме три штуки | 852 | Blender, `tools/build_crypt_pit.py` | ✅ Своя работа |
| `assets/models/crypt_pit_relics.glb` | Останки в яме: кольца с обрывками цепей, верёвка из повязок, повязки, черепа и кости | 5 412 | Blender, `tools/build_crypt_pit.py` | ✅ Своя работа |
| `assets/models/act3_floor.glb` | Акт III. Пол: зал, Хоры и кольцо — отдельные меши встык | 23 | Blender, `tools/build_act3_floor.py` | ✅ Своя работа |
| `assets/models/act3_crossing_pier.glb` | Акт III. Средокрестие: пучковый пилон | 3 338 | Blender, `tools/build_act3_transept.py` | ✅ Своя работа |
| `assets/models/act3_crossing_arch.glb` | Акт III. Средокрестие: подпружная арка | 1 104 | Blender, `tools/build_act3_transept.py` | ✅ Своя работа |
| `assets/models/act3_vault_square.glb` | Акт III. Нервюрный свод 8.4 × 8.4 м с замковым камнем: Средокрестие и рукава | 1 366 | Blender, `tools/build_act3_transept.py` | ✅ Своя работа |
| `assets/models/act3_vault_bay.glb` | Акт III. Нервюрный свод травеи: запад и Хоры | 1 582 | Blender, `tools/build_act3_transept.py` | ✅ Своя работа |
| `assets/models/act3_high_rib.glb` | Акт III. Подпружное ребро между травеями | 572 | Blender, `tools/build_act3_transept.py` | ✅ Своя работа |
| `assets/models/act3_transept_side_l.glb` | Акт III. Боковая стена рукава: арка прохода, ниша-укрытие 2.6 × 2.4 м, трифорий, окно | 4 752 | Blender, `tools/build_act3_transept.py` | ✅ Своя работа |
| `assets/models/act3_transept_side_r.glb` | Акт III. То же, зеркально | 4 752 | Blender, `tools/build_act3_transept.py` | ✅ Своя работа |
| `assets/models/act3_transept_end.glb` | Акт III. Торец рукава: портал, остеклённая галерея, окно-роза | 8 021 | Blender, `tools/build_act3_transept.py` | ✅ Своя работа |
| `assets/models/act3_west_upper.glb` | Акт III. Верх западной стены над дверью | 1 465 | Blender, `tools/build_act3_transept.py` | ✅ Своя работа |
| `assets/models/act3_choir_pier.glb` | Акт III. Пучковая колонна Хоров и полукружия | 1 518 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_choir_bay.glb` | Акт III. Стена травеи: аркада, трифорий, окно | 2 392 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_apse_bay.glb` | Акт III. Простенок полукружия с парапетом-балюстрадой | 2 713 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_apse_vault.glb` | Акт III. Веерный свод полукружия | 2 414 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_aisle_vault.glb` | Акт III. Свод травеи бокового прохода | 1 246 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_aisle_rib.glb` | Акт III. Подпружное ребро прохода | 416 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_aisle_respond.glb` | Акт III. Пристенный пучок прохода | 422 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_aisle_wall.glb` | Акт III. Наружная стена прохода с окном | 1 366 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_aisle_end.glb` | Акт III. Глухой западный торец прохода | 1 011 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_aisle_niche.glb` | Акт III. Стена прохода с нишей-укрытием 1.9 × 1.9 м | 996 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_ambulatory_vault.glb` | Акт III. Свод сектора Деамбулатория | 1 246 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_chapel.glb` | Акт III. Капелла: арка, пять ланцетов, веерный свод | 6 763 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_chapel_side.glb` | Акт III. Глухая боковая стена капеллы | 483 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_chapel_side_door.glb` | Акт III. Боковая стена капеллы с проходом | 346 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_chapel_passage.glb` | Акт III. Проход между капеллами с изломом 36° | 196 | Blender, `tools/build_act3_choir.py` | ✅ Своя работа |
| `assets/models/act3_choir_screen.glb` | Акт III. Преграда Хоров 2.7 м | 1 820 | Blender, `tools/build_act3_props.py` | ✅ Своя работа |
| `assets/models/act3_choir_screen_gap.glb` | Акт III. Преграда с проходом | 1 024 | Blender, `tools/build_act3_props.py` | ✅ Своя работа |
| `assets/models/act3_choir_screen_west.glb` | Акт III. Крыло западной преграды | 1 574 | Blender, `tools/build_act3_props.py` | ✅ Своя работа |
| `assets/models/act3_choir_stall.glb` | Акт III. Высокие резные скамьи певчих с навесом | 3 054 | Blender, `tools/build_act3_props.py` | ✅ Своя работа |
| `assets/models/act3_choir_bench.glb` | Акт III. Низкий ряд скамей с пюпитром | 1 386 | Blender, `tools/build_act3_props.py` | ✅ Своя работа |
| `assets/models/act3_high_altar.glb` | Акт III. Главный алтарь-престол | 3 690 | Blender, `tools/build_act3_props.py` | ✅ Своя работа |
| `assets/models/act3_statue_plinth.glb` | Акт III. Восьмигранный постамент «Плачущей Заступницы» | 1 998 | Blender, `tools/build_act3_props.py` | ✅ Своя работа |
| `assets/models/act3_tower_door.glb` | Акт III. Портал «В БАШНЮ»: створки, засов и противовес отдельными мешами. Цепи — узлы `ChainRun` в `TowerDoor.tscn` | 4 326 | Blender, `tools/build_act3_props.py` | ✅ Своя работа |
| `assets/models/act3_chapel_lever.glb` | Акт III. Рычаг капеллы: каменная консоль, храповой сектор, рукоять, груз и цепь отдельными мешами | 1 255 | Blender, `tools/build_act3_lever.py` | ✅ Своя работа |
| `assets/models/act3_tower_plaque.glb` | Акт III. Табличка «Засов колокольни» у портала: рамка, поле и рельеф засова | 658 | Blender, `tools/build_act3_lever.py` | ✅ Своя работа |
| `assets/models/act3_blind_portal.glb` | Акт III. Глухая кладка южного портала | 801 | Blender, `tools/build_act3_props.py` | ✅ Своя работа |
| `assets/models/act3_tomb_abbot.glb` | Акт III. Капелла I: саркофаг настоятеля, крест и посох на крышке | 3 846 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_tomb_open.glb` | Акт III. Капелла II: саркофаг со сдвинутой, упавшей на торец крышкой, внутри темно | 3 114 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_shrine_altar.glb` | Акт III. Капелла III: алтарь с раскрытым триптихом, середина пуста | 3 428 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_ledger.glb` | Акт III. Капелла III: надгробная плита в полу | 302 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_tomb_shrine.glb` | Акт III. Капелла IV: гробница-рака под сенью, внизу лазы для паломников | 4 322 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_tomb_nameless.glb` | Акт III. Капелла V: гробница со сбитым именем | 2 992 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_hearse.glb` | Акт III. Капелла V: кованая решётка-катафалк с шипами для свечей | 3 584 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_dead_lamp.glb` | Акт III. Капелла V: погасшая лампада на цепи | 2 188 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_drape.glb` | Акт III. Капелла I: рваная завеса на окне | 852 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_loose_collar.glb` | Акт III. Капелла V: пустой ошейник на полу | 552 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_chain_stone.glb` | Акт III. Камень с кольцом под цепь у постамента | 206 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_niche_collars.glb` | Акт III. Ниша рукава: доска с рядом пустых ошейников | 1 364 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_niche_bell.glb` | Акт III. Ниша рукава: немой колокол без языка | 1 128 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_niche_bindings.glb` | Акт III. Ниша рукава: повязки на пруте | 1 256 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_niche_reliquary.glb` | Акт III. Ниша рукава: опрокинутый реликварий | 1 029 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/act3_epitaph.glb` | Акт III. Плита эпитафии на постаменте | 204 | Blender, `tools/build_act3_chapels.py` | ✅ Своя работа |
| `assets/models/weeping_statue.glb` | Акт III. «Плачущая Заступница» в Хорах, 3,0 м. Материал `mat_weeping_statue.tres` | 4 900 | Hi3D Pro, облегчение, трещина и карта: `tools/build_weeping_statue.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/models/act4_wall_plain.glb` | Акт IV. Стена башни: аркатура, трифорий, узкое окно | 1 436 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_wall_flight.glb` | Акт IV. Стена вдоль марша: глухая кладка и узкая щель выше поручня | 489 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_wall_niche.glb` | Акт IV. Стена с нишей-укрытием | 2 855 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_wall_niche_side.glb` | Акт IV. Стена с нишей-укрытием у выхода с лестницы | 2 450 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_wall_gate.glb` | Акт IV. Стена входа: портал из собора, притвор и ниша | 1 916 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_corner.glb` | Акт IV. Пучок тяг в углу зала | 527 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_ground_floor.glb` | Акт IV. Пол яруса 1 и оклад колодца | 66 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_tier_floor.glb` | Акт IV. Каменный настил яруса с дубовыми балками | 1 244 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_tier_floor_rotten.glb` | Акт IV. Ветхие подмости яруса 3 с просветами | 2 184 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_stair_stone.glb` | Акт IV. Каменные марши яруса 1 | 5 639 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_stair_oak_a.glb` | Акт IV. Дубовый марш | 1 068 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_stair_oak_b.glb` | Акт IV. Дубовая угловая площадка и марш | 1 396 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_rail_stone_2.glb` | Акт IV. Каменная балюстрада 1,8 м, торцы закрыты | 564 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_rail_stone_4.glb` | Акт IV. Каменная балюстрада 4 м, торцы закрыты | 1 156 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_rail_stone_7.glb` | Акт IV. Каменная балюстрада 7 м, торцы закрыты | 2 044 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_rail_post.glb` | Акт IV. Угловой столб каменных перил | 52 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_deck_threshold.glb` | Акт IV. Дубовый порог проёма, которым Звонарь выходит на настил | 52 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_rail_oak_2.glb` | Акт IV. Дубовые перила 1,8 м | 188 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_rail_oak_4.glb` | Акт IV. Дубовые перила 4 м | 292 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_rail_oak_7.glb` | Акт IV. Дубовые перила 7 м | 436 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_edge_beam.glb` | Акт IV. Брус у края вместо сгнивших перил | 176 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_lumber.glb` | Акт IV. Штабель брёвен, укрытие на ярусе 3 | 844 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_gate_leaf_l.glb` | Акт IV. Левая створка врат | 1 052 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_gate_leaf_r.glb` | Акт IV. Правая створка врат | 908 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_belfry_wall.glb` | Акт IV. Стена звонницы с двумя открытыми проёмами | 4 174 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_belfry_wall_door.glb` | Акт IV. Стена звонницы с дверью на крышу | 4 553 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_belfry_corner.glb` | Акт IV. Угол звонницы | 904 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_belfry_roof.glb` | Акт IV. Стропила и настил кровли звонницы | 762 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_tower_crown.glb` | Акт IV. Плоский верх башни: парапет и угловые пинакли, без шпиля | 19 556 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_bell_frame.glb` | Акт IV. Дубовая ферма колокола | 972 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_bell_headstock.glb` | Акт IV. Дубовый хомут с коваными скобами | 688 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_bell_flywheel.glb` | Акт IV. Маховик колокола, отдельный узел: падает в Фазе 5Б | 1 124 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_bell_pin.glb` | Акт IV. Клиновой штифт маховика, отдельный узел: падает в Фазе 5Б | 288 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_bell_bracket.glb` | Акт IV. Кованая скоба под штифт | 196 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_roof_door.glb` | Акт IV. Дверь на крышу | 716 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_bell_rope.glb` | Акт IV. Оборванная верёвка колокола | 158 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_rope_coil.glb` | Акт IV. Бухта верёвки у Предшественника | 1 376 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_note.glb` | Акт IV. Записка Предшественника | 218 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/act4_counterweight.glb` | Акт IV. Противовес в кованой обвязке | 460 | Blender, `tools/build_act4_tower.py` | ✅ Своя работа |
| `assets/models/wedge_axe.glb` | Акт IV. Клиновой топор звонаря: в столбе фермы и в руке. Без тени | 416 | Blender, `tools/build_act4_duel.py` | ✅ Своя работа |
| `assets/models/act4_bell_tie.glb` | Акт IV. Дубовая тяга хомута, её держит клин | 152 | Blender, `tools/build_act4_duel.py` | ✅ Своя работа |
| `assets/models/act4_bell_wedge.glb` | Акт IV. Дубовый клин под тягой | 74 | Blender, `tools/build_act4_duel.py` | ✅ Своя работа |
| `assets/models/act4_ringer_deck.glb` | Акт IV. Настил звонаря в колодце под колоколом: 12 кусков `Seg01–Seg12` (`RigidBody3D`) и железо. Без тени | 1 004 | Blender, `tools/build_act4_duel.py` | ✅ Своя работа |
| `assets/models/act4_door_bar.glb` | Акт IV. Засов двери на крышу: две половины бруса и кованые скобы | 120 | Blender, `tools/build_act4_duel.py` | ✅ Своя работа |
| `assets/models/act4_frame_chunk.glb` | Акт IV. Обломок фермы, сбивает засов | 344 | Blender, `tools/build_act4_duel.py` | ✅ Своя работа |
| `assets/models/act4_clockwork.glb` | Акт IV. Часовой привод: рама, колёса, шестерни, барабан, храповик, стопор и клин отдельными мешами | 9 956 | Blender, `tools/build_act4_mechanism.py` | ✅ Своя работа |
| `assets/models/act4_sheave.glb` | Акт IV. Шкив под балкой | 348 | Blender, `tools/build_act4_mechanism.py` | ✅ Своя работа |
| `assets/models/act4_trap.glb` | Акт IV. Откидной дубовый трап к ярусу 3 | 1 608 | Blender, `tools/build_act4_mechanism.py` | ✅ Своя работа |
| `assets/models/act4_roof_bay.glb` | Акт IV. Травея свинцовой крыши: скаты, желоба, парапет, контрфорсы | 5 942 | Blender, `tools/build_act4_roof.py` | ✅ Своя работа |
| `assets/models/act4_cresting.glb` | Акт IV. Кованый гребень конька | 1 252 | Blender, `tools/build_act4_roof.py` | ✅ Своя работа |
| `assets/models/act4_flyer.glb` | Акты IV и V. Аркбутан с пинаклем | 1 818 | Blender, `tools/build_act4_roof.py` | ✅ Своя работа |
| `assets/models/act4_aisle_roof.glb` | Акт IV. Крыша бокового нефа | 536 | Blender, `tools/build_act4_roof.py` | ✅ Своя работа |
| `assets/models/act4_transept_roof.glb` | Акт IV. Крыша Трансепта | 7 920 | Blender, `tools/build_act4_roof.py` | ✅ Своя работа |
| `assets/models/act4_spire.glb` | Акт IV. Ажурный шпиль над Средокрестием | 23 768 | Blender, `tools/build_act4_roof.py` | ✅ Своя работа |
| `assets/models/act4_west_gable.glb` | Акт IV. Западный щипец Нефа | 1 506 | Blender, `tools/build_act4_roof.py` | ✅ Своя работа |
| `assets/models/act4_stair_turret.glb` | Акт IV. Лестничная башенка на крыше: стены, кровля, верхний портал | 1 849 | Blender, `tools/build_act4_turret.py` | ✅ Своя работа |
| `assets/models/act4_turret_stair.glb` | Акт IV. Винтовая лестница внутри башенки, стены шахты и нижний портал. Плюс 1 230 треугольников коллизии | 2 054 | Blender, `tools/build_act4_turret.py` | ✅ Своя работа |
| `assets/models/act4_yard_door.glb` | Акт IV. Кованая дверь во двор внизу башенки | 716 | Blender, `tools/build_act4_turret.py` | ✅ Своя работа |
| `assets/models/act4_roof_bay_turret.glb` | Акт IV. Травея крыши с проёмом под лестничную башенку | 4 446 | Blender, `tools/build_act4_turret.py` | ✅ Своя работа |
| `assets/models/act4_courtyard.glb` | Акт IV. Силуэт клуатра с северной стороны: ограда, часовня, деревья | 4 394 | Blender, `tools/build_act4_roof.py` | ✅ Своя работа |
| `assets/models/act4_tower_flank.glb` | Акты IV и V. Стены башни ниже крыши снаружи | 1 346 | Blender, `tools/build_act4_roof.py` | ✅ Своя работа |
| `assets/models/act4_roof_grille.glb` | Акт IV. Кованая решётка через желоб и скат, вместо невидимой стены | 4 936 | Blender, `tools/build_act4_roof.py` | ✅ Своя работа |
| `assets/models/act4_roof_grille_gable.glb` | Акт IV. Та же решётка у щипца между башнями | 3 584 | Blender, `tools/build_act4_roof.py` | ✅ Своя работа |
| `assets/models/act4_frame_hook.glb` | Акт IV. Ржавый такелажный крюк на раме колокола и щепа вокруг него. Без тени | 209 | Blender, `tools/build_act4_beats.py` | ✅ Своя работа |
| `assets/models/act4_gargoyle_banner.glb` | Акт IV. Обрывок тёмного стяга на древке у горгульи, качает шейдер. Без тени | 186 | Blender, `tools/build_act4_beats.py` | ✅ Своя работа |
| `assets/models/act4_roof_bay_breach.glb` | Акт IV. Травея крыши с проломом в южном парапете: виден двор | 5 960 | Blender, `tools/build_act4_beats.py` | ✅ Своя работа |
| `assets/models/act4_yard.glb` | Акт IV. Южный двор под проломом: ограда с дренажной аркой, склеп, дорожка. Земля светлая, `mat_yard_earth.tres`: на ней виден круг фонаря. Без тени | 3 276 | Blender, `tools/build_act4_beats.py` | ✅ Своя работа |
| `assets/models/act4_yard_grille.glb` | Акт IV. Решётка дренажной арки под навесным замком, если Послушника не спасли. | 624 | Blender, `tools/build_act4_beats.py` | ✅ Своя работа |
| `assets/models/act5_aisle_bay.glb` | Акт V. Травея южного бокового нефа до земли | 1 193 | Blender, `tools/build_act5_cathedral.py` | ✅ Своя работа |
| `assets/models/act5_aisle_bay_turret.glb` | Акт V. Та же травея под лестничной башенкой, с проёмом двери во двор | 1 312 | Blender, `tools/build_act5_cathedral.py` | ✅ Своя работа |
| `assets/models/act5_pier_foot.glb` | Акт V. Низ устоя аркбутана | 836 | Blender, `tools/build_act5_cathedral.py` | ✅ Своя работа |
| `assets/models/act5_transept_foot.glb` | Акт V. Южный рукав Трансепта ниже кровли: портал на сплошном каменном пороге, аркатура, стекло розы | 6 085 | Blender, `tools/build_act5_cathedral.py` | ✅ Своя работа |
| `assets/models/act5_west_front.glb` | Акт V. Западный фасад между башнями: главный портал и роза | 9 080 | Blender, `tools/build_act5_cathedral.py` | ✅ Своя работа |
| `assets/models/act5_tower_west.glb` | Акт V. Западная сторона башни с порталом | 6 922 | Blender, `tools/build_act5_cathedral.py` | ✅ Своя работа |
| `assets/models/act5_tower_south.glb` | Акт V. Южная сторона юго-западной башни, верх контрфорса обрушен | 6 842 | Blender, `tools/build_act5_cathedral.py` | ✅ Своя работа |
| `assets/models/act5_apse.glb` | Акт V. Хор и апсида, дальний силуэт. Без тени | 17 077 | Blender, `tools/build_act5_cathedral.py` | ✅ Своя работа |
| `assets/models/act5_fence_wall.glb` | Акт V. Глухая каменная ограда с дренажной аркой | 1 830 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_fence_pillar.glb` | Акт V. Каменный столб кованой ограды, для `MultiMesh`. Без тени | 212 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_fence_span.glb` | Акт V. Пролёт кованой ограды на цоколе, для `MultiMesh`. Без тени | 2 438 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_fence_breach.glb` | Акт V. Пролёт с брешью: выбитые и согнутые пики. Без тени | 1 890 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_breach_debris.glb` | Акт V. Камни и прутья у бреши. Без тени | 712 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_gravestone_slab.glb` | Акт V. Расколотая надгробная плита с крестом: её тащат к бреши. Без тени | 188 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_gravestone_stump.glb` | Акт V. Пень того же надгробия под сколотым краем плиты. Без тени | 93 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_novice_note.glb` | Акт V. Холст с углём, привязанный к верхней перекладине выдернутой решётки. Без тени | 656 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_breach_blood.glb` | Акт V. Кровь на цоколе и пиках после перелаза, снята с формы бреши. Без тени | 2 885 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_arch_grille.glb` | Акт V. Решётка дренажной арки под навесным замком. Без тени | 2 112 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_arch_grille_pried.glb` | Акт V. Та же решётка, выдернутая во двор, перекошенная и подпёртая ломом. Без тени | 2 132 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_gate.glb` | Акт V. Главные ворота в западной ограде, верх обрушен | 5 160 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_gate_leaves.glb` | Акт V. Смятые кованые створки ворот. Без тени | 6 264 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_gate_rubble.glb` | Акт V. Завал в воротах, с коллизией. Без тени | 11 254 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_crypt.glb` | Акт V. Склеп с решёткой | 3 768 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_lodge.glb` | Акт V. Сторожка у ограды: снаружи и комната 3,6 × 4,2 м с каменным полом, балками и окном. Тень даёт только коробка | 2 337 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_well.glb` | Акты IV–V. Старый колодец: восьмигранный сруб, просевший ворот с обрывком цепи, глухая шахта. Тень даёт только каменный сруб | 1 134 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_lodge_door.glb` | Акт V. Дощатая дверь сторожки. Без тени | 324 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_lodge_furniture.glb` | Акт V. Обстановка сторожки: стол, табурет, топчан, полка, крюки, скоба для лома. Без тени | 1 928 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_lodge_crowbar.glb` | Акт V. Тяжёлый железный лом. Без тени | 134 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_lodge_blindfold.glb` | Акт V. Ритуальная повязка Послушника на столе. Без тени | 738 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_lodge_record.glb` | Акт V. Раскрытая книга сторожа на столе. Без тени | 254 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_grave_iron.glb` | Акт V. Могила с кованым крестом, для `MultiMesh`. Без тени | 881 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_grave_cross.glb` | Акт V. Могила с каменным крестом, для `MultiMesh`. Без тени | 217 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_grave_lancet.glb` | Акт V. Стрельчатое надгробие, для `MultiMesh`. Без тени | 269 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_grave_round.glb` | Акт V. Скруглённое надгробие, для `MultiMesh`. Без тени | 297 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_grave_tomb.glb` | Акт V. Плита-саркофаг, для `MultiMesh`. Без тени | 115 | Blender, `tools/build_act5_yard.py` | ✅ Своя работа |
| `assets/models/act5_ground.glb` | Акт V. Земля двора, дорога с колеями и поворотом за угол ограды, лужи, тропа вдоль ограды, коллизия | 37 366 | Blender, `tools/build_act5_grounds.py` | ✅ Своя работа |
| `assets/models/act5_tree_a.glb` | Акт V. Корявое сухое дерево, для `MultiMesh`. Без тени | 4 720 | Blender, `tools/build_act5_grounds.py` | ✅ Своя работа |
| `assets/models/act5_tree_b.glb` | Акт V. Корявое сухое дерево, второй вид. Без тени | 4 488 | Blender, `tools/build_act5_grounds.py` | ✅ Своя работа |
| `assets/models/act5_tree_c.glb` | Акт V. Корявое сухое дерево, третий вид. Без тени | 3 966 | Blender, `tools/build_act5_grounds.py` | ✅ Своя работа |
| `assets/models/act5_fallen_tree.glb` | Акт V. Поваленное дерево, закрывает оба конца дороги и путь на восток от бреши. Без тени | 1 276 | Blender, `tools/build_act5_grounds.py` | ✅ Своя работа |
| `assets/models/act5_bramble.glb` | Акт V. Терновник, для `MultiMesh`. Без тени | 780 | Blender, `tools/build_act5_grounds.py` | ✅ Своя работа |
| `assets/models/act5_grass_tuft.glb` | Акт V. Пучок жухлой травы, для `MultiMesh`. Без тени | 66 | Blender, `tools/build_act5_grounds.py` | ✅ Своя работа |
| `assets/models/act5_cobble.glb` | Акт V. Камень мостовой, для `MultiMesh`. Без тени | 38 | Blender, `tools/build_act5_grounds.py` | ✅ Своя работа |
| `assets/models/act5_loose_stone.glb` | Акт V. Камень россыпью, для `MultiMesh`. Без тени | 44 | Blender, `tools/build_act5_grounds.py` | ✅ Своя работа |
| `assets/models/act5_far_tree_a.glb` | Акт V. Дальний лес, силуэт, для `MultiMesh`. Без тени | 484 | Blender, `tools/build_act5_grounds.py` | ✅ Своя работа |
| `assets/models/act5_far_tree_b.glb` | Акт V. Дальний лес, второй силуэт. Без тени | 484 | Blender, `tools/build_act5_grounds.py` | ✅ Своя работа |
| `assets/models/act5_horizon.glb` | Акт V. Холмы, закрывают горизонт. Без тени | 600 | Blender, `tools/build_act5_grounds.py` | ✅ Своя работа |
| `assets/models/tower_great_bell.glb` | Акт IV. Большой Погребальный колокол. Материал `mat_tower_great_bell.tres` | 4 800 | Hi3D Pro, облегчение и карта: `tools/build_act4_hi3d.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/models/broken_gargoyle.glb` | Акт IV. Расколотая горгулья на коньке: фигура 4 800 и готический пьедестал отдельным мешем. Родной постамент срезан. Материал `mat_broken_gargoyle.tres` | 8 151 | Фигура — Hi3D Pro, пьедестал свой: `tools/build_act4_hi3d.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/models/tower_predecessor.glb` | Акт IV. Мёртвый Предшественник на подмостях, тень выключена. Материал `mat_tower_predecessor.tres` | 3 888 | Hi3D Pro, облегчение и карта: `tools/build_act4_hi3d.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/models/gothic_lantern.glb` | Фонарь в руке игрока и на полу Крипты: кованая клеть, заслонка на петлях, кольцо и цепь | 2 032 | Blender, `tools/build_core_props.py` | ✅ Своя работа |
| `assets/models/portcullis_gate.glb` | Решётка ворот: клёпаные полосы, пики, рым под цепь. Заклёпки и накладки без тени | 1 650 | Blender, `tools/build_core_props.py` | ✅ Своя работа |
| `assets/models/hanging_chain.glb` | Висячая цепь с крюком. Без тени | 860 | Blender, `tools/build_core_props.py` | ✅ Своя работа |
| `assets/models/vault_rib_arch.glb` | Стрельчатая арка свода с боковыми арками к стенам | 748 | Blender, `tools/build_core_props.py` | ✅ Своя работа |
| `assets/models/gothic_column.glb` | Пучковая колонна с капителью. Листья капители без тени | 1 208 | Blender, `tools/build_core_props.py` | ✅ Своя работа |
| `assets/models/stone_tomb.glb` | Саркофаг с аркадой, памятной доской и крестом на крышке. Резьба без тени | 996 | Blender, `tools/build_core_props.py` | ✅ Своя работа |
| `assets/models/stone_debris.glb` | Обломки кладки. Без тени | 196 | Blender, `tools/build_core_props.py` | ✅ Своя работа |

Цепь Послушника — `chain_link.res` в масштабе 0.42, звено 8 см. Модель Послушника для авторига готовил `tools/prepare_novice_mixamo.py`.

Знаки Розы, плит и засова рисует один модуль `tools/sigils.py`: и на моделях, и на иконках окна они одинаковы.

## Анимации

**Звонарь.** Клипы лежат внутри `bellringer.glb`. Игра берёт их из библиотеки `assets/animations/bellringer.res`: её собирает `tools/build_bellringer_library.gd`, он же ставит метки шагов. Правки поз — в `tools/build_bellringer_model.py`. Исходные `.fbx` — в `assets_raw/animations/bellringer/`.

| Клип | Что это | Длина, с | Источник | Steam |
|---|---|---|---|---|
| `idle` | Стойка | 8,33 | Mixamo / Adobe | ✅ Бесплатная коммерческая лицензия |
| `patrol` | Шаг: патруль и расследование | 1,50 | Mixamo / Adobe | ✅ Бесплатная коммерческая лицензия |
| `chase` | Бег в погоне | 0,83 | Mixamo / Adobe | ✅ Бесплатная коммерческая лицензия |
| `search` | Осмотр на месте | 7,83 | Mixamo / Adobe | ✅ Бесплатная коммерческая лицензия |
| `kill_strike` | Захват и удар колоколом, удар в 1,02 с | 1,60 | Mixamo / Adobe, перемонтирован в проекте | ✅ Бесплатная коммерческая лицензия |
| `ring_bell` | Звонит под колоколом: левая рука тянет верёвку раз в 2,7 с, правая с колокольчиком опущена | 2,70 | Поверх `idle`, `tools/build_bellringer_library.gd` | ✅ Бесплатная коммерческая лицензия |

**Послушник.** Клипы лежат внутри `novice.glb`, библиотека `assets/animations/novice.res`: её собирает `tools/build_novice_library.gd`. Исходные `.fbx` — в `assets_raw/animations/novice/`.

| Клип | Что это | Длина, с | Исходник | Источник | Steam |
|---|---|---|---|---|---|
| `kneeling_idle` | Стоит на коленях | 4,25 | `Kneeling Idle.fbx` | Mixamo / Adobe | ✅ Бесплатная коммерческая лицензия |
| `praying` | Молит, когда игрок рядом | 1,93 | `Praying.fbx` | Mixamo / Adobe | ✅ Бесплатная коммерческая лицензия |
| `rise` | Поднимается с колен, срывает повязку | 4,40 | `prayer, rising from one's knees.fbx` | Mixamo / Adobe | ✅ Бесплатная коммерческая лицензия |
| `limp_walk` | Хромает на правую ногу | 1,63 | `Walking.fbx` | Mixamo / Adobe | ✅ Бесплатная коммерческая лицензия |
| `stoop_walk` | Хромает согнувшись, перед лазом и в нём | 1,63 | `limp_walk`, перестроен в `tools/build_novice_model.py` | Mixamo / Adobe | ✅ Бесплатная коммерческая лицензия |

## Звуки `.ogg`: нарезка из живых и сгенерированных записей

Все файлы лежат в `assets/audio/ogg/`, нарезает их `tools/cut_audio.py`. Исходники — в `assets_raw/audio/`.

| Файл | Что это | Исходник | Источник | Steam |
|---|---|---|---|---|
| `thunder_1…4.ogg` | Гром, 4 раската | `97757__duophonic__thunder-fp33….flac` | Freesound #97757, Duophonic | 🟠 CC BY 4.0: автор в титрах |
| `bellringer_bell_1…3.ogg` | Колокол Звонаря, патруль | `bellringer_bell_patrol_1…3.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `bellringer_bell_alert.ogg` | Колокол Звонаря, тревога | `bellringer_bell_alert.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `kill_bell_strike.ogg` | Удар в сцене смерти | `kill_bell_strike.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `portcullis_raise.ogg` | Подъём решётки | `portcullis_raise.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `seal_chain_strain.ogg` | Натяжение цепи печати | `seal_chain_strain.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `novice_breath.ogg` | Дыхание Послушника, петля | `novice_breath_loop.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `novice_gasp_1…2.ogg` | Всхлип под репликами Послушника | `novice_breath_loop.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `novice_chain_break.ogg` | Замок сбит, цепь сорвана | `novice_chain_break.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `novice_plea_chains.ogg` | Ветка Б: крик и лязг сверху | `novice_plea_chains.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `novice_death_cry.ogg` | Ветка Б: оборванный крик | `novice_death_cry.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `novice_grille_break.ogg` | Ветка Б: треск и срыв решётки | `novice_grille_break.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `chapel_levers_reset.ogg` | Венец Капелл: цепи сорвались, рычаги бьют вверх | `portcullis_raise.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `tower_bolt_shift.ogg` | Засов башни сдвинулся на ступень, сквозь камень, из `gate_lock_open.ogg` | `portcullis_raise.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `tower_bolt_release.ogg` | Засов башни снят, сквозь камень, из `portcullis_raise.ogg` | `portcullis_raise.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `rose_wheel_turn_1…2.ogg` | Штурвал Розы поворачивается | `portcullis_raise.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `rose_wheel_lock.ogg` | Штурвалы встали на верные знаки | `portcullis_raise.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `gate_lock_jam.ogg` | Засов Врат заклинило: код неверный | `seal_chain_strain.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `prybar_take.ogg` | Прут снят с камня: короткий лязг | `seal_chain_strain.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `lever_pull.ogg` | Рычаг лебёдки Крипты: сухое трение железа и щелчок храповика | `portcullis_raise.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `menu_chain_1…3.ogg` | Скрип цепи фонаря в главном меню | `seal_chain_strain.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `lantern_open.ogg` | Шторка фонаря открывается: жесть по пазу и упор. Верх срезан, пик на 5 кГц убран | `lantern_shutter.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `lantern_close.ogg` | Шторка фонаря закрывается: глухой хлопок заслонки | `lantern_shutter.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `gate_lock_open.ogg` | Засов Врат отошёл | `portcullis_raise.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `novice_call_out.ogg` | Ветка Б: зов Послушника сверху | `novice_plea_chains.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `winch_slip.ogg` | Барабан лебёдки сорвался | `portcullis_raise.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `crypt_ambience.ogg` | Фон крипты, петля 15 с без шва, стерео | `crypt_ambience.wav` | ElevenLabs, платный тариф Starter | ✅ Коммерческая лицензия ElevenLabs Starter (квитанция в `assets_raw/licenses/`, указать в Steam AI Disclosure) |
| `wake_breath.ogg` | Вдох героя при пробуждении | `мужское дыхание.mp3` | Pixabay, подтвердил Режиссёр | ✅ Лицензия Pixabay: коммерция без указания автора (Terms of Service в `assets_raw/licenses/`) |
| `funeral_bell_far.ogg` | Погребальный колокол сквозь камень, из `funeral_bell.ogg` | `Далекий глубокий резонанс церковного колокола.mp3` | Pixabay, подтвердил Режиссёр | ✅ Лицензия Pixabay: коммерция без указания автора (Terms of Service в `assets_raw/licenses/`) |
| `player_step_1…6.ogg` | Шаги игрока | `бетонные шаги.mp3` | Pixabay, подтвердил Режиссёр | ✅ Лицензия Pixabay: коммерция без указания автора (Terms of Service в `assets_raw/licenses/`) |
| `bellringer_step_1…5.ogg` | Шаги Звонаря | `Медленые глухие шаги для большого существа.mp3` | Pixabay, подтвердил Режиссёр | ✅ Лицензия Pixabay: коммерция без указания автора (Terms of Service в `assets_raw/licenses/`) |
| `player_breath.ogg` | Дыхание игрока, петля | `мужское дыхание.mp3` | Pixabay, подтвердил Режиссёр | ✅ Лицензия Pixabay: коммерция без указания автора (Terms of Service в `assets_raw/licenses/`) |
| `thought_breath.ogg` | Выдох героя при мысли | `мужское дыхание.mp3` | Pixabay, подтвердил Режиссёр | ✅ Лицензия Pixabay: коммерция без указания автора (Terms of Service в `assets_raw/licenses/`) |
| `nave_wind.ogg` | Ветер в нефе, петля | `ветер глухой гул.mp3` | Pixabay, подтвердил Режиссёр | ✅ Лицензия Pixabay: коммерция без указания автора (Terms of Service в `assets_raw/licenses/`) |
| `stair_door_wind.ogg` | Ветер за дверью, из `nave_wind.ogg` | `ветер глухой гул.mp3` | Pixabay, подтвердил Режиссёр | ✅ Лицензия Pixabay: коммерция без указания автора (Terms of Service в `assets_raw/licenses/`) |
| `stair_door_open.ogg` | Дверь открывается | `Открытие двери.mp3` | Pixabay, подтвердил Режиссёр | ✅ Лицензия Pixabay: коммерция без указания автора (Terms of Service в `assets_raw/licenses/`) |
| `stair_door_close.ogg` | Дверь закрывается | `Закрытие двери с 02сек.mp3` | Pixabay, подтвердил Режиссёр | ✅ Лицензия Pixabay: коммерция без указания автора (Terms of Service в `assets_raw/licenses/`) |
| `funeral_bell.ogg` | Погребальный колокол | `Далекий глубокий резонанс церковного колокола.mp3` | Pixabay, подтвердил Режиссёр | ✅ Лицензия Pixabay: коммерция без указания автора (Terms of Service в `assets_raw/licenses/`) |
| `storm_rain.ogg` | Ливень на крыше и в башне, петля 52 с без шва. Шина `Rain` идёт сразу в `Master`, громкость и фильтр ведёт `rain_sound.gd`. Во дворе Акта V тише, −5 дБ | `storm_rain.mp3` | Pixabay, подтвердил Режиссёр | ✅ Лицензия Pixabay: коммерция без указания автора (Terms of Service в `assets_raw/licenses/`) |

## Свой синтез

Все файлы лежат в `assets/audio/`.

| Файл | Что это | Источник | Steam |
|---|---|---|---|
| `ogg/water_drip.ogg` | Капли воды с эхом Крипты | Синтез, `tools/gen_core_sfx.py` | ✅ Своя работа |
| `journal_rustle.wav` | Шорох листа: «Записи паломника» взяты, открыты, закрыты | Синтез, `tools/gen_journal_sfx.py` | ✅ Своя работа |
| `ogg/hook_scrape.ogg` | Скрежет железа перед замахом Звонаря | Синтез, `tools/gen_duel_sfx.py` | ✅ Своя работа |
| `ogg/wound_slash.ogg` | Удар ранения | Синтез, `tools/gen_duel_sfx.py` | ✅ Своя работа |
| `ogg/bell_fall.ogg` | Колокол падает: гул нарастает | Синтез, `tools/gen_duel_sfx.py` | ✅ Своя работа |
| `ogg/bell_impact.ogg` | Удар колокола о дно башни и гаснущий гул | Синтез, `tools/gen_duel_sfx.py` | ✅ Своя работа |
| `ogg/bell_hum.ogg` | Колокол гудит и дрожит, когда выбит клин | Синтез, `tools/gen_duel_sfx.py` | ✅ Своя работа |
| `ogg/axe_wrench.ogg` | Топор вырван из дубового столба | Синтез, `tools/gen_duel_sfx.py` | ✅ Своя работа |
| `ogg/oak_strain.ogg` | Дуб скрипит, пока топор раскачивают | Синтез, `tools/gen_duel_sfx.py` | ✅ Своя работа |
| `ogg/deck_break.ogg` | Настил звонаря ломается под колоколом | Синтез, `tools/gen_duel_sfx.py` | ✅ Своя работа |
| `ogg/mud_step_1.ogg` … `mud_step_4.ogg` | Акт V. Шаг по мокрой грязи двора и дороги | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/tired_gasp.ogg` | Акт V. Хриплый выдох вместо спринта | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/grille_rattle.ogg` | Акт V. Лязг запертой решётки | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/slab_drag.ogg` | Акт V. Скрежет плиты по гравию, петля 3,2 с | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/slab_drop.ogg` | Акт V. Плита ложится на цоколь | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/fence_climb_pain.ogg` | Акт V. Срыв с пик и сдавленный крик | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/mud_fall.ogg` | Акт V. Падение в грязь | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/turret_door_open.ogg` | Акты IV–V. Узкая дверь башенки во двор: громкая щеколда, плотный короткий скрип дерева и петель. Ею же открывается сторожка | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/crowbar_take.ogg` | Акт V. Лом снят со скобы | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/crowbar_strain.ogg` | Акт V. Лом скрежещет в решётке, всё громче и выше | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/crowbar_slip.ogg` | Акт V. Лом срывается и падает на камни | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/shoulder_pain.ogg` | Акт V. Рана в плече при срыве лома: резкий хрип, вдох и тяжёлый выдох | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/dawn_wind.ogg` | Акт V. Мягкий рассветный ветер в траве, петля | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/calm_breath.ogg` | Акт V. Ровный спокойный выдох на рассвете, петля | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/credits_theme.ogg` | Титры. Рассветный ветер, далёкий орган и виолончель, три глухих удара колокола за круг. Петля 52 с без шва, стерео | Синтез, `tools/gen_act5_sfx.py` | ✅ Своя работа |
| `ogg/heartbeat_pulse.ogg` | Сердцебиение, петля 1,2 с | Синтез, `tools/gen_core_sfx.py` | ✅ Своя работа |
| `ogg/flash_pulse.ogg` | Удар сердца под кадром-вспышкой | Синтез, `tools/gen_core_sfx.py` | ✅ Своя работа |
| `ogg/chain_snap.ogg` | Срыв цепи печати | Синтез, `tools/gen_core_sfx.py` | ✅ Своя работа |
| `ogg/belltower_door_open.ogg` | Открываются Врата Средокрестия | Синтез, `tools/gen_core_sfx.py` | ✅ Своя работа |

`assets/audio/events/*.tres` — настройки проигрывания этих файлов, своих записей в них нет.

## Шрифты

Лежат в `assets/fonts/`. Текст лицензии — `assets/fonts/OFL.txt`, он должен войти в релиз. Строки авторов всех шрифтов стоят в его начале. Те же шрифты названы в титрах.

| Файл | Где виден | Источник | Steam |
|---|---|---|---|
| `Spectral-Regular.ttf` | Основной текст, меню | © 2017 The Spectral Project Authors | ✅ SIL OFL 1.1 |
| `Spectral-Bold.ttf` | Заголовки | © 2017 The Spectral Project Authors | ✅ SIL OFL 1.1 |
| `NotoSans-Bold.ttf` | Запасной шрифт | © 2012 Google | ✅ SIL OFL 1.1 |
| `NotoSansSymbols2-Regular.ttf` | Запасной, символы | © 2017 Google | ✅ SIL OFL 1.1 |
| `NotoEmoji-Regular.ttf` | Запасной, символы | © 2013, 2022 Google | ✅ SIL OFL 1.1 |
| `NotoSerifSC-Regular.otf` | Упрощённый китайский, 11,6 МБ | © 2017–2024 Adobe, официальный репозиторий `notofonts/noto-cjk`, `Serif/SubsetOTF/SC`, v2.003 | ✅ SIL OFL 1.1 |
| `NotoSerifJP-Regular.otf` | Японский, 6,2 МБ | © 2017–2024 Adobe, официальный репозиторий `notofonts/noto-cjk`, `Serif/SubsetOTF/JP`, v2.003 | ✅ SIL OFL 1.1 |

Кириллица и латиница всегда из Spectral. Китайский и японский — запасные шрифты в `default_font.tres`, `gothic_regular.tres` и `gothic_bold.tres`; какой из двух первый, решает язык игры (`GameSettings._order_fonts()`). Жирных файлов CJK нет: в `gothic_bold.tres` обычное начертание утолщает движок (`variation_embolden`).

## Перевод

| Файл | Что это | Источник | Steam |
|---|---|---|---|
| `assets/localization/translations.csv` | Все тексты игры: ru, en, zh_CN, ja. Файлы `.translation` рядом собирает импорт | Русский — тексты Этапов 1–3, перевод — Claude Code | ✅ Своя работа. Перед релизом желательна вычитка носителями zh-CN и ja |

## Шейдеры

Лежат в `assets/shaders/`. Материалы `mat_*.tres` в той же папке построены на них.

| Файл | Для чего | Источник | Steam |
|---|---|---|---|
| `manga_surface.gdshader` | Камень, железо, дерево: тушь и штриховка | Claude Code, переписан в фазе 7В.1 | ✅ Своя работа |
| `manga_ink.gdshaderinc` | Общая штриховка для `manga_surface` и `manga_relief` | Claude Code, переписан в фазе 7В.1 | ✅ Своя работа |
| `ink_noise.gdshaderinc` | Общий шум: зерно бумаги, разрывы штрихов, кривизна швов. Подключён в `manga_ink`, `manga_bellringer`, `manga_post` | Claude Code | ✅ Своя работа |
| `engraving_print.gdshader` | Печатный лист гравюры в раме | Claude Code | ✅ Своя работа |
| `manga_relief.gdshader` | Останки паломников и Послушник: та же тушь по карте нормалей | Claude Code | ✅ Своя работа |
| `manga_bellringer.gdshader` | Роба Звонаря | Claude Code, переписан в фазе 7В.1 | ✅ Своя работа |
| `manga_void.gdshader` | Чёрная пустота в капюшоне Звонаря, без света и бликов | Claude Code | ✅ Своя работа |
| `manga_post.gdshader` | Контуры, зерно, алый канал на весь экран | Claude Code, переписан в фазе 7В.1 | ✅ Своя работа |
| `manga_viewmodel.gdshader` | Рука и фонарь игрока | Claude Code, переписан в фазе 7В.1 | ✅ Своя работа |
| `manga_viewmodel_flame.gdshader` | Пламя фонаря | Claude Code, переписан в фазе 7В.1 | ✅ Своя работа |
| `manga_viewmodel_outline.gdshader` | Контур руки и фонаря | Claude Code, переписан в фазе 7В.1 | ✅ Своя работа |
| `ui_vignette.gdshader` | Виньетка HUD | Claude Code, переписан в фазе 7В.1 | ✅ Своя работа |
| `manga_scratches.gdshader` | Надписи на камне и дереве: дверь, стена эмпоры, плиты Крипты, постамент статуи | Claude Code | ✅ Своя работа |
| `ui_eyelids.gdshader` | Веки при пробуждении | Claude Code | ✅ Своя работа |
| `ui_panic_flash.gdshader` | Кадр-вспышка: негатив, серая печать и алый без искажений | Claude Code | ✅ Своя работа |
| `rose_beam.gdshader` | Лучи Окна-Розы | Claude Code | ✅ Своя работа |
| `sigil_glow.gdshader` | Вспышка плиты: белый камень, чёрный знак, гаснет штрихами | Claude Code | ✅ Своя работа |
| `storm_sky.gdshader` | Небо Актов IV и V: рваные тучи, Чёрное Затмение, ветвистая молния, светлый разрыв над горгульей | Claude Code | ✅ Своя работа |
| `ash_mote.gdshader` | Пепел и пыль во всех актах: видны только на свету, у глаз исчезают. Материал `mat_ash_mote.tres` | Claude Code | ✅ Своя работа |
| `rain_ink.gdshaderinc`, `rain_sheet.gdshader`, `rain_drop.gdshader` | Ливень: косые слои с порывами и ближние капли, под кровлей пусто | Claude Code | ✅ Своя работа |
| `manga_halo.gdshader` | Светлый контур вокруг горгульи: силуэт не тонет в резьбе шпиля, на время ложного чуда и вблизи гаснет. Он же — белый отблеск на штифте, `mat_pin_glint.tres` | Claude Code | ✅ Своя работа |
| `storm_shaft.gdshader` | Столб света за горгульей: семь ч/б лучей со штриховкой, без источника света | Claude Code | ✅ Своя работа |
| `banner_cloth.gdshader` | Качание стяга на ветру | Claude Code | ✅ Своя работа |
| `novice_light.gdshader` | Огонёк Послушника во дворе: белая точка с ореолом, всегда лицом к камере | Claude Code | ✅ Своя работа |
| `blood_decal.gdshader` | Кровь на полу: рваный контур, зерно, перекрёстная штриховка. Без алого канала она чёрная | Claude Code | ✅ Своя работа |
| `blood_smear.gdshader` | Кровь на цоколе и пиках: сплошной алый с той же штриховкой, что у пятен на полу | Claude Code | ✅ Своя работа |
| `ui_wound_vignette.gdshader` | Алые штрихи по краям кадра после ранения | Claude Code | ✅ Своя работа |
| `ink_calibration.gdshaderinc` | Настройка «Яркость»: изгибает средние тона, чёрное и белое не трогает. Подключён в `manga_post` и `ui_calibration_mark` | Claude Code | ✅ Своя работа |
| `ui_calibration_mark.gdshader` | Едва видимый знак затмения рядом с ползунком «Яркость» | Claude Code | ✅ Своя работа |
| `ui_ink_paper.gdshader` | Чёрный лист титров с зерном и волокном бумаги | Claude Code | ✅ Своя работа |

`mat_menu_stone.tres` — кладка арки главного меню на `manga_surface`.

Материалы двора Акта V — `mat_mud`, `mat_puddle`, `mat_bark`, `mat_bark_fallen` (кора поваленных стволов), `mat_dead_grass`, `mat_far_hills`, `mat_grave_earth.tres`, все на `manga_surface.gdshader`.

## Интерфейс и текстуры

| Файл | Что это | Источник | Steam |
|---|---|---|---|
| `assets/ui/ornaments/*.svg`, `fading_rule.tres` | Рамка, трилистники, указатели, ползунок, стрелка диска, знак затмения для калибровки `eclipse_mark.svg`, стрелка списка `option_arrow.svg`: 10 файлов | Claude Code | ✅ Своя работа |
| `assets/ui/cursors/cursor_default.svg`, `cursor_pendulum.svg`, `cursor_pendulum_grab.svg` | Курсор игры: ланцет, раскачка фонаря, захват. 32 × 32, белый с чёрной обводкой, без сжатия | Claude Code | ✅ Своя работа |
| `assets/ui/app_icon.png`, `app_icon.ico` | Иконка игры: фонарь на фоне затмения. Слои 16, 32, 48, 64, 128, 256; два мелких кадрированы | Gemini (Google), `assets_raw/ui/app_icon_src.jpeg`, обработка `tools/build_app_icon.py` | 🟠 Как в строке 8 |
| `assets/ui/sigils/sigil_*.svg` | Белые иконки шести знаков в окне засова | `tools/sigils.py` | ✅ Своя работа |
| `assets/ui/items/iron_prybar.svg` | Иконка прута в плашке взятого предмета | Claude Code | ✅ Своя работа |
| `assets/ui/items/winch_pin.svg` | Иконка клина в плашке взятого предмета | Claude Code | ✅ Своя работа |
| `assets/ui/items/journal.svg` | Иконка «Записей паломника»: плашка взятого предмета и индикатор новой записи | Claude Code | ✅ Своя работа |
| `assets/ui/items/wedge_axe.svg` | Иконка топора в плашке взятого предмета | Claude Code | ✅ Своя работа |
| `assets/ui/items/crowbar.svg` | Иконка лома в плашке взятого предмета | Claude Code | ✅ Своя работа |
| `assets/ui/credits_content.tres` | Финальный текст, титры, заметка автора и «Живи.»: правится в инспекторе | Текст ТЗ и Claude Code | ✅ Своя работа |
| `assets/textures/flash_01_road.png`, `flash_02_courtyard.png`, `flash_02_gates.png` | Кадры-вспышки пробуждения: дорога к собору, двор и врата, 1920 × 1080, честный серый `L8` | Gemini (Google), генерация по заданию Режиссёра. Исходники: `assets_raw/textures/` | 🟠 Google не заявляет прав на результат (строка 8). Указать в Steam AI Disclosure |
| `assets/textures/flash_03_eclipse_ritual.png` | Кадр-вспышка хроники, Акт III: ритуал Затмения, 1920 × 1080, честный серый `L8` | Gemini (Google), генерация по заданию Режиссёра. Исходник: `assets_raw/textures/` | 🟠 Google не заявляет прав на результат (строка 8). Указать в Steam AI Disclosure |
| `assets/textures/flash_04_wound_crimson.png` | Кадр-вспышка ранения, Акт IV: 1920 × 1080, `RGB8` без потерь. Все точки серые или алые, вычищено в `tools/clean_flash_04.py`. В Фазе 5В переимпортировано с каноничного исходника | Gemini (Google), генерация по заданию Режиссёра. Исходник: `assets_raw/textures/` | 🟠 Google не заявляет прав на результат (строка 8). Указать в Steam AI Disclosure |
| `assets/textures/crypt_plinth_scratches.png`, `crypt_epitaph_scratches.png` | Надпись на надгробии Крипты и эпитафия колумбария | `tools/draw_door_scratches.py` | ✅ Своя работа |
| `assets/textures/stair_door_scratches.png` | Царапины надписи на двери | `tools/draw_door_scratches.py` | ✅ Своя работа |
| `assets/textures/clue_guard_scratches.png` | Надпись о Страже на стене эмпоры | `tools/draw_door_scratches.py` | ✅ Своя работа |
| `assets/textures/statue_epitaph_scratches.png` | Надпись на постаменте статуи | `tools/draw_door_scratches.py` | ✅ Своя работа |
| `assets/textures/clue_rose_tablet.png`, `clue_lectern.png`, `clue_relief.png`, `clue_step.png` | Картинки карточек улик, 960 × 1280, серые `L8` | Кадры самой игры, `tools/render_clue_cards.gd` | ✅ Кадры игры. В `clue_step.png` виден паломник: 🟠 Hi3D в титрах |
| `assets/textures/chronicle_last_service.png` | Картинка карточки «Хроника Последней службы», 960 × 1280, серая `L8` | Кадр самой игры, `tools/render_clue_cards.gd` | ✅ Кадр игры |
| `assets/textures/epitaph_chapel_1.png` … `epitaph_chapel_5.png` | Картинки карточек пяти эпитафий, 960 × 1280, честный серый `L8` без потерь | Кадры самой игры, `tools/render_clue_cards.gd` | ✅ Кадры игры. Где виден паломник (I, III, IV): 🟠 Hi3D в титрах |
| `assets/textures/tower_plaque_card.png` | Картинка карточки «Засов колокольни», 960 × 1280, честный серый `L8` без потерь | Кадр самой игры, `tools/render_clue_cards.gd` | ✅ Кадр игры |
| `assets/textures/predecessor_note.png` | Картинка карточки «Записка на подмостях», 960 × 1280, серая `L8` | Кадр самой игры, `tools/render_clue_cards.gd` | ✅ Кадр из своей сцены, фигура — Hi3D (строка 7) |
| `assets/textures/tower_plaque_scratches.png` | Надпись на табличке у портала | `tools/draw_door_scratches.py` | ✅ Своя работа |
| `assets/textures/mason_mark_scratches.png` | Метка каменщика `D.M. · MMXXVI` на крыше | `tools/draw_door_scratches.py` | ✅ Своя работа |
| `assets/textures/novice_note.png` | Картинка карточки «Записка на холсте», 960 × 1280, серая `L8` | `tools/draw_novice_note.py` | ✅ Своя работа |
| `assets/textures/lodge_record.png` | Картинка карточки «Запись сторожа», 960 × 1280, серая `L8` | `tools/draw_lodge_record.py` | ✅ Своя работа |
| `stair_door_scratches`, `clue_guard_scratches`, `crypt_plinth_scratches`, `crypt_epitaph_scratches`, `statue_epitaph_scratches`, `tower_plaque_scratches` с суффиксами `_en`, `_zh_CN`, `_ja` в `assets/textures/` | Те же надписи на трёх языках: 18 файлов, размер исходных, честный серый `L8` без потерь | `tools/draw_door_scratches.py`, штрихи букв из Spectral и Noto Serif: `tools/letter_strokes.py` | ✅ Своя работа, шрифты SIL OFL 1.1 |
| `novice_note`, `lodge_record` с теми же суффиксами | Записки на трёх языках: 6 файлов, `L8` | `tools/draw_novice_note.py`, `tools/draw_lodge_record.py` | ✅ Своя работа, шрифты SIL OFL 1.1 |
| `tower_plaque_card` с теми же суффиксами | Карточка «Засов колокольни» на трёх языках: 3 файла, `L8` | Кадры самой игры, `tools/render_clue_cards.gd` с `--language=` | ✅ Кадры игры |
| `assets/textures/bellringer_normal.png` | Карта нормалей Звонаря, 2048² | Запечена с модели Hi3D Pro, `tools/bake_normals.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/textures/bellringer_handbell_normal.png` | Карта нормалей колокола, 1024² | Запечена с модели Hi3D Pro, `tools/bake_normals.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/textures/pilgrim_kneeling_normal.png`, `pilgrim_crawling_normal.png`, `crypt_skeleton_normal.png` | Карты нормалей паломников и скелета в Крипте, 1024² | Запечены с моделей Hi3D Pro, `tools/bake_normals.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/textures/novice_normal.png` | Карта нормалей Послушника, 2048² | Запечена с модели Hi3D Pro, `tools/bake_normals.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/textures/weeping_statue_normal.png` | Карта нормалей «Плачущей Заступницы», 2048² | Запечена с модели Hi3D Pro, `tools/build_weeping_statue.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/textures/tower_great_bell_normal.png`, `broken_gargoyle_normal.png` | Карты нормалей Большого колокола и горгульи, 2048² | Запечены с моделей Hi3D Pro, `tools/build_act4_hi3d.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/textures/tower_predecessor_normal.png` | Карта нормалей Предшественника, 1024² | Запечена с модели Hi3D Pro, `tools/build_act4_hi3d.py` | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/textures/novice_face_normal.png` | Карта нормалей лица под повязкой | `tools/build_novice_model.py`, по модели Hi3D Pro | 🟠 Коммерция разрешена, в титрах указать Hi3D |
| `assets/textures/crypt_engraving.png` | Гравюра в крипте и на карточке, 1296 × 1728, честный серый `L8` | Gemini (Google), генерация по заданию Режиссёра. Исходник: `assets_raw/textures/crypt_engraving.jpeg` | 🟠 Google не заявляет прав на результат (строка 8). Указать в Steam AI Disclosure |

## Маркетинг

Папка `marketing/` в сборку не входит. Сделана из самой игры: `game/tools/capture_marketing.gd` и `build_marketing.py`.

| Файл | Что это | Источник | Steam |
|---|---|---|---|
| `marketing/steam/*.png` | 8 скриншотов 1920×1080 и меню на русском | Кадры игры | ✅ Своя работа |
| `marketing/steam/gifs/*.gif` | 4 GIF, ширина 616 | Кадры игры | ✅ Своя работа |
| `marketing/steam/eclipse_belltower_trailer_1080p.mp4` | Трейлер. Не в Git | Кадры и звуки игры, без грома CC BY. Шрифт Spectral | ✅ В звуке есть ElevenLabs Starter и Pixabay |
| `marketing/tiktok/before_after_*.mp4` | «До / После». Не в Git | То же | ✅ То же |
