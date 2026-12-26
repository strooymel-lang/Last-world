# Last World • testing, база c7c5d5f (159)
Перед правкой сверить git status и git rev-parse HEAD. Пути ниже относительно scripts/. Поиск по символам из корня проекта через python3 tools/context.py 'read_slot|write_slot' --calls. Открывать только нужные функции и ближайший тест.
* Слоты — game.gd save_game → globals.gd write_slot/read_slot, archives.gd enter_saved. tests/fort.gd.
* Мир — world.gd _sim, to_dict/load_dict. tests/smoke.gd.
* Работы — villager.gd _do_job, _work. tests/paths.gd.
* Стройка — world.gd place_building, stronghold.gd found_village. tests/growth.gd.
* Рисование — world.gd _draw и work_anim.gd draw. tests/perf.gd и tools/bench.tscn.
* Меню — menu.gd, menu_film.gd. tests/settlement_ui.gd.
CI — .github/workflows/build-apk.yml. godot --headless --import затем godot --headless res://tests/smoke.tscn. Проверить ИТОГО, FAIL и SCRIPT ERROR.
