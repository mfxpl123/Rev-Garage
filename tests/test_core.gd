extends SceneTree
## Szybkie testy logiki (bez grafiki). Uruchomienie:
##   godot --headless --path . -s tests/test_core.gd
## Testy używają osobnego pliku zapisu — nie ruszają postępu gracza.

const TEST_SAVE := "user://test_save.json"

var _failed := 0
var _passed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("  BŁĄD: ", what)


func _run() -> void:
	var gs: Node = root.get_node("GameState")
	var eco: Node = root.get_node("Economy")
	var real_path: String = gs.save_path
	var real_data: Dictionary = gs.data.duplicate(true)
	gs.save_path = TEST_SAVE
	_remove_test_files()

	# Formatowanie kwot.
	var fmt: Callable = eco.format_amount
	_check(fmt.call(0) == "0", "format 0")
	_check(fmt.call(999) == "999", "format 999")
	_check(fmt.call(5000) == "5 000", "format 5000")
	_check(fmt.call(1234567) == "1 234 567", "format 1234567")
	_check(fmt.call(-25000) == "-25 000", "format -25000")

	# Waluty.
	gs.data = gs.default_data()
	var start: int = eco.get_amount(&"cash")
	eco.add(&"cash", 1500)
	_check(eco.get_amount(&"cash") == start + 1500, "dodanie gotówki")
	_check(eco.spend(&"cash", 500), "wydatek, na który stać")
	_check(eco.get_amount(&"cash") == start + 1000, "saldo po wydatku")
	_check(not eco.spend(&"cash", 99999999), "odmowa wydatku ponad stan")
	_check(eco.get_amount(&"cash") == start + 1000, "saldo bez zmian po odmowie")
	_check(not eco.spend(&"diamonds", -5), "odmowa ujemnego wydatku")

	# Zapis i odczyt.
	gs.data["currencies"]["diamonds"] = 77
	gs.set_setting("units", "mph")
	gs.save_game()
	_check(FileAccess.file_exists(TEST_SAVE), "plik zapisu istnieje")
	gs.data = {}
	gs.load_game()
	_check(int(gs.data["currencies"]["diamonds"]) == 77, "diamenty po odczycie")
	_check(gs.get_setting("units") == "mph", "ustawienie po odczycie")
	_check(gs.current_car_id() == CarDB.STARTER and CarDB.STARTER == CarDB.ORDER[0], "domyślne auto")

	# Uzupełnianie brakujących kluczy (stary zapis).
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string('{"currencies": {"cash": 42}}')
	f.close()
	gs.load_game()
	_check(int(gs.data["currencies"]["cash"]) == 42, "stary zapis: gotówka")
	_check(gs.data["currencies"].has("diamonds"), "stary zapis: uzupełnione diamenty")
	_check(gs.data["settings"].has("vibration"), "stary zapis: uzupełnione ustawienia")

	# Zapis w wersji 1 (najstarsze identyfikatory aut) -> wersja 2 (zmiana id) -> wersja 3
	# (wymiana aut): auto startowe zamienia się na nowe, za pozostałe auta jest gotówka.
	f = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1,
		"garage": {"owned": ["mirai_kei", "kazu_s13r", "raijin_rz", "torano_gt"], "current": "kazu_s13r",
			"paint": {"mirai_kei": "niebieski", "kazu_s13r": "zolty", "torano_gt": "bialy"},
			"upgrades": {"raijin_rz": {"turbo": 2}, "torano_gt": {"ecu": 1}}},
		"progress": {"races": 4, "best_times": {"mirai_kei": 15.9}}}))
	f.close()
	gs.load_game()
	var g: Dictionary = gs.data["garage"]
	_check(g["owned"] == [CarDB.STARTER] and gs.current_car_id() == CarDB.STARTER,
		"migracja: zostaje nowe auto startowe")
	_check(g["paint"] == {CarDB.STARTER: "niebieski"}, "migracja: lakier starego auta startowego")
	_check(g["upgrades"].is_empty() and g["dyno"].is_empty(), "migracja: bez części starych aut")
	# Zwrot (ceny z wersji 2): 65 000 + 155 000 + 260 000 za auta, turbo 1–2 w klasie ×4
	# (6 000 + 8 100) i ECU 1 w klasie ×6 (7 800).
	var refund := 65000 + 155000 + 260000 + 6000 + 8100 + 7800
	_check(eco.get_amount(&"cash") == refund and gs.cars_replaced_refund == refund,
		"migracja: zwrot za stare auta %d" % eco.get_amount(&"cash"))
	_check(gs.best_time(CarDB.STARTER) == INF and gs.data["progress"]["best_times"].is_empty()
		and int(gs.data["progress"]["races"]) == 4 and gs.rival_level() == 1, "migracja: rekordy i postęp")
	gs.cars_replaced_refund = -1
	gs.save_game()
	_check(int(JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))["version"]) == gs.SAVE_VERSION,
		"migracja: zapis w nowej wersji")
	gs.load_game()
	_check(gs.cars_replaced_refund == -1 and eco.get_amount(&"cash") == refund, "migracja tylko raz")
	for model_id in CarDB.ORDER:
		_check(CarDB.has_model(model_id), "dane auta: %s" % model_id)
		_check(CarDB.display_name(model_id) != model_id and CarDB.description(model_id) != "",
			"nazwa i opis z pliku konfiguracyjnego: %s" % CarDB.display_name(model_id))

	# Uszkodzony plik bez kopii zapasowej -> wartości domyślne.
	_remove_test_files()
	f = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("{to nie jest json")
	f.close()
	gs.load_game()
	_check(int(gs.data["currencies"]["cash"]) == int(gs.START_CASH), "uszkodzony zapis -> domyślne")
	_check(FileAccess.file_exists(TEST_SAVE + ".bad"), "uszkodzony zapis zachowany obok (.bad)")

	# Metadane aut z generatora.
	var meta: Dictionary = CarView.meta()
	_check(meta["models"].keys() == Array(CarDB.ORDER), "grafiki wszystkich aut z salonu")
	for model_id in meta["models"]:
		for paint_id in meta["paints"]:
			_check(ResourceLoader.exists("res://assets/sprites/cars/%s_%s.png" % [model_id, paint_id]),
				"tekstura %s_%s" % [model_id, paint_id])

	# Atrapa reklamy nagradzanej.
	var ads: Node = root.get_node("AdManager")
	ads.stub_duration = 0.3
	var rewards: Array[String] = []
	ads.reward_earned.connect(func(placement: String) -> void: rewards.append(placement))
	ads.show_rewarded("test")
	_check(not ads.is_rewarded_ready(), "reklama w trakcie wyświetlania")
	await ads.rewarded_ad_closed
	_check(rewards == ["test"], "sygnał nagrody po reklamie")
	_check(ads.is_rewarded_ready(), "reklama gotowa ponownie")

	await _test_save_game(gs)
	_test_physics()
	await _test_parts(gs)
	await _test_dealer(gs)
	_test_rivals()
	_test_rewards()
	_test_records(gs)
	await _test_dashboard_touch()
	await _test_race_help(gs)
	await _test_race_hints(gs)
	await _test_race_flow(gs)
	await _test_compact_layouts(gs)
	_test_cloud_sync()
	await _test_cloud(gs)

	# Sprzątanie.
	_remove_test_files()
	gs.save_path = real_path
	gs.data = real_data

	print("Testy: %d OK, %d błędów" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _remove_test_files() -> void:
	for suffix in ["", ".bak", ".bad", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE + suffix))


## Otwarte (niezamykane) okno potwierdzenia na ekranie albo null. Bez typu ConfirmDialog:
## ta klasa używa autoloadów, a skrypt testów kompiluje się przed nimi.
func _open_dialog(screen: Node) -> Node:
	for c in screen.get_children():
		var script: Script = c.get_script()
		if script and script.resource_path == "res://scripts/ui/confirm_dialog.gd" and not c._closing:
			return c
	return null


func _write_test_save(text: String) -> void:
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


# --- Zapis gry (etap 6) -------------------------------------------------------

func _test_save_game(gs: Node) -> void:
	var eco: Node = root.get_node("Economy")
	_remove_test_files()
	# Pełny stan gry: kilka aut, części, lakiery, waluty, rekordy, poziom rywali, ustawienia.
	gs.data = gs.default_data()
	eco.add(&"cash", 400000)
	_check(gs.buy_car("kessler_k140", "niebieski") and gs.buy_car("falke_r9rs", "zolty"), "zapis: zakup aut")
	gs.set_current_car("kessler_k140")
	gs.set_paint("hayate_epr", "zielony")
	gs.set_part_level("hayate_epr", "turbo", 5)
	gs.set_part_level("kessler_k140", "opony", 3)
	gs.set_part_level("falke_r9rs", "ecu", 1)
	gs.set_dyno_snapshot("kessler_k140", {"opony": 2})
	gs.submit_time("hayate_epr", 13.512)
	gs.submit_time("kessler_k140", 12.345)
	gs.data["currencies"]["diamonds"] = 33
	gs.data["currencies"]["crates"] = 4
	gs.data["progress"]["races"] = 57
	gs.data["progress"]["wins"] = 21
	gs.advance_rival_level(27)
	gs.set_setting("sound", false)
	gs.set_setting("vibration", false)
	gs.set_setting("units", "mph")
	var before: Dictionary = gs.data.duplicate(true)
	gs.save_game()
	gs.data = {}
	gs.load_game()
	_check(gs.owned_cars() == ["hayate_epr", "kessler_k140", "falke_r9rs"], "odczyt: auta (%s)" % [gs.owned_cars()])
	_check(gs.current_car_id() == "kessler_k140", "odczyt: aktywne auto")
	_check(gs.paint_of("hayate_epr") == "zielony" and gs.paint_of("kessler_k140") == "niebieski"
		and gs.paint_of("falke_r9rs") == "zolty", "odczyt: lakier każdego auta")
	_check(gs.upgrades_of("hayate_epr") == {"turbo": 5} and gs.upgrades_of("kessler_k140") == {"opony": 3}
		and gs.upgrades_of("falke_r9rs") == {"ecu": 1}, "odczyt: części każdego auta")
	_check(gs.dyno_snapshot("kessler_k140") == {"opony": 2}, "odczyt: pomiar hamowni")
	_check(gs.best_time("hayate_epr") == 13.512 and gs.best_time("kessler_k140") == 12.345
		and gs.best_time("falke_r9rs") == INF, "odczyt: rekordy każdego auta")
	_check(eco.get_amount(&"cash") == int(before["currencies"]["cash"]) and eco.get_amount(&"diamonds") == 33
		and eco.get_amount(&"crates") == 4, "odczyt: waluty")
	_check(gs.rival_level() == 28 and int(gs.data["progress"]["races"]) == 57
		and int(gs.data["progress"]["wins"]) == 21, "odczyt: poziom rywala i liczniki")
	_check(gs.get_setting("sound") == false and gs.get_setting("vibration") == false
		and gs.get_setting("units") == "mph", "odczyt: ustawienia")
	# Drugi zapis i odczyt nic nie zmienia (liczby z JSON wracają jako float, porównujemy wartości).
	gs.save_game()
	var first := FileAccess.get_file_as_string(TEST_SAVE)
	gs.load_game()
	gs.save_game()
	_check(FileAccess.get_file_as_string(TEST_SAVE) == first, "zapis -> odczyt -> zapis: ten sam plik")
	_check(FileAccess.file_exists(TEST_SAVE + ".bak"), "kopia zapasowa poprzedniego zapisu")

	# Zapis sprzed wymiany aut (wersja 2, etap 5): tylko stare auto startowe z częściami.
	_write_test_save(JSON.stringify({"version": 2,
		"currencies": {"cash": 12345, "diamonds": 10, "crates": 1},
		"garage": {"owned": ["hayate_kei"], "current": "hayate_kei", "paint": {"hayate_kei": "czarny"},
			"upgrades": {"hayate_kei": {"turbo": 3, "opony": 1}}, "dyno": {"hayate_kei": {"turbo": 2}}},
		"progress": {"races": 30, "wins": 14, "rival_level": 15, "best_times": {"hayate_kei": 14.2}},
		"settings": {"sound": true, "vibration": false, "units": "kmh"}}))
	gs.load_game()
	_check(gs.owned_cars() == [CarDB.STARTER] and gs.paint_of(CarDB.STARTER) == "czarny"
		and gs.upgrades_of(CarDB.STARTER) == {"turbo": 3, "opony": 1} and gs.dyno_snapshot(CarDB.STARTER) == {"turbo": 2},
		"zapis z etapu 5: nowe auto startowe z częściami, lakierem i pomiarem")
	var expected_level := mini(15, gs.rival_level_for(CarDB.build_spec(CarDB.STARTER, {"turbo": 3, "opony": 1})))
	_check(eco.get_amount(&"cash") == 12345 and gs.rival_level() == expected_level and gs.rival_level() > 1
		and gs.best_time(CarDB.STARTER) == INF and gs.get_setting("vibration") == false and int(gs.data["progress"]["races"]) == 30,
		"zapis z etapu 5: gotówka, poziom rywala %d, ustawienia" % gs.rival_level())
	# Zapis z etapu 6 (wersja 2): kilka starych aut z częściami, aktywne nie startowe.
	_write_test_save(JSON.stringify({"version": 2,
		"currencies": {"cash": 1000, "diamonds": 3, "crates": 0},
		"garage": {"owned": ["hayate_r", "hayate_kei"], "current": "hayate_r",
			"paint": {"hayate_kei": "bialy", "hayate_r": "zolty"},
			"upgrades": {"hayate_kei": {"turbo": 5, "wtrysk": 5}, "hayate_r": {"turbo": 1}}, "dyno": {}},
		"progress": {"races": 120, "wins": 60, "rival_level": 50, "best_times": {"hayate_kei": 13.3, "hayate_r": 12.4}},
		"settings": {"sound": false, "vibration": true, "units": "mph"}}))
	gs.load_game()
	_check(gs.owned_cars() == [CarDB.STARTER] and gs.current_car_id() == CarDB.STARTER
		and gs.upgrades_of(CarDB.STARTER) == {"turbo": 5, "wtrysk": 5} and gs.paint_of(CarDB.STARTER) == "bialy",
		"zapis z etapu 6: auto startowe z częściami")
	_check(eco.get_amount(&"cash") == 1000 + 65000 + 3600, "zapis z etapu 6: zwrot za auto i części (%d)"
		% eco.get_amount(&"cash"))
	_check(gs.rival_level() < 50 and gs.data["progress"]["best_times"].is_empty()
		and gs.get_setting("units") == "mph", "zapis z etapu 6: poziom rywala dopasowany, ustawienia zostają")

	# Zapis z błędnymi wartościami (ręczna edycja, inna wersja gry): poprawiany, bez awarii.
	_write_test_save(JSON.stringify({"version": 3,
		"currencies": {"cash": -500, "diamonds": "dużo", "crates": 2.7},
		"garage": {"owned": ["nieznane_auto", "kessler_k140", "kessler_k140", 7], "current": "nieznane_auto",
			"paint": {"kessler_k140": "różowy"}, "upgrades": {"kessler_k140": {"turbo": 9, "nitro": 2, "ecu": -1},
			"falke_r9rs": {"turbo": 1}}, "dyno": []},
		"progress": {"races": "x", "wins": 5, "rival_level": 99999, "best_times": {"kessler_k140": -3, "x": 12}},
		"settings": {"sound": "tak", "units": "węzły"}, "z_nowszej_wersji": {"a": 1}}))
	gs.load_game()
	_check(gs.owned_cars() == ["kessler_k140"] and gs.current_car_id() == "kessler_k140", "błędny zapis: znane auta")
	_check(gs.paint_of("kessler_k140") == "czerwony", "błędny zapis: nieznany lakier -> domyślny")
	_check(gs.upgrades_of("kessler_k140") == {"turbo": 5} and not gs.data["garage"]["upgrades"].has("falke_r9rs"),
		"błędny zapis: poziomy części 1–5, części tylko posiadanych aut")
	_check(gs.data["garage"]["dyno"] is Dictionary, "błędny zapis: hamownia")
	_check(eco.get_amount(&"cash") == 0 and eco.get_amount(&"diamonds") == 10 and eco.get_amount(&"crates") == 2,
		"błędny zapis: waluty")
	_check(gs.rival_level() == gs.max_rival_level() and int(gs.data["progress"]["races"]) == 0
		and int(gs.data["progress"]["wins"]) == 0, "błędny zapis: postęp w zakresie")
	_check(gs.data["progress"]["best_times"].is_empty(), "błędny zapis: rekordy")
	_check(gs.get_setting("sound") == true and gs.get_setting("units") == "kmh", "błędny zapis: ustawienia")
	_check(gs.data.has("z_nowszej_wersji"), "nieznane pola z nowszej wersji zostają")

	# Uszkodzony główny plik: gra wczytuje kopię zapasową.
	gs.data = gs.default_data()
	gs.data["currencies"]["cash"] = 777
	gs.save_game()
	gs.data["currencies"]["cash"] = 888
	gs.save_game()
	_write_test_save("{\"currencies\": {\"cash\": 1")
	gs.load_game()
	_check(eco.get_amount(&"cash") == 777, "uszkodzony zapis: wczytana kopia zapasowa")

	# Reset postępu: wszystko od nowa, ustawienia zostają, kopia zapasowa usunięta.
	gs.data = gs.default_data()
	eco.add(&"cash", 100000)
	gs.buy_car("kessler_k140")
	gs.set_part_level("kessler_k140", "turbo", 2)
	gs.submit_time("kessler_k140", 12.5)
	gs.advance_rival_level(30)
	gs.set_setting("units", "mph")
	gs.save_game()
	gs.save_game()
	var resets := [0]
	var on_reset := func() -> void: resets[0] += 1
	gs.progress_reset.connect(on_reset)
	gs.reset_progress()
	gs.progress_reset.disconnect(on_reset)
	_check(resets[0] == 1, "reset: sygnał")
	_check(gs.owned_cars() == [CarDB.STARTER] and gs.upgrades_of("kessler_k140").is_empty()
		and eco.get_amount(&"cash") == int(gs.START_CASH) and gs.rival_level() == 1
		and gs.best_time("kessler_k140") == INF, "reset: auta, części, gotówka, rywal, rekordy")
	_check(gs.get_setting("units") == "mph", "reset: ustawienia zostają")
	_check(not FileAccess.file_exists(TEST_SAVE + ".bak"), "reset: bez kopii zapasowej")
	gs.load_game()
	_check(gs.owned_cars() == [CarDB.STARTER] and gs.get_setting("units") == "mph", "reset: zapisany na dysku")

	# Opcje: przełączniki zapisują ustawienia, reset wymaga potwierdzenia.
	gs.data = gs.default_data()
	var opts: Node = load("res://scenes/options/options.tscn").instantiate()
	root.add_child(opts)
	await process_frame
	opts._sound.button_pressed = false
	_check(gs.get_setting("sound") == false and opts._sound.text == "WYŁĄCZONY", "opcje: dźwięk")
	opts._mph.emit_signal("pressed")
	_check(gs.get_setting("units") == "mph", "opcje: jednostki")
	eco.add(&"cash", 5000)
	opts._on_reset()
	await process_frame
	var dialog: Node = _open_dialog(opts)
	_check(dialog != null and eco.get_amount(&"cash") == 5000, "opcje: reset czeka na potwierdzenie")
	dialog._cancel()
	_check(eco.get_amount(&"cash") == 5000, "opcje: anulowany reset nic nie zmienia")
	opts._on_reset()
	await process_frame
	dialog = _open_dialog(opts)
	dialog._confirm()
	_check(eco.get_amount(&"cash") == int(gs.START_CASH) and gs.get_setting("units") == "mph"
		and gs.get_setting("sound") == false, "opcje: reset po potwierdzeniu, ustawienia zostają")
	opts.queue_free()
	await process_frame
	gs.data = gs.default_data()


# --- Salon i auta (etap 6) ------------------------------------------------------

func _test_dealer(gs: Node) -> void:
	var eco: Node = root.get_node("Economy")
	# Kolejność, ceny i sprzedaż.
	_check(CarDB.ORDER == RivalDriver.MODELS and CarDB.ORDER == ["hayate_epr", "kessler_k140", "falke_r9rs"]
		and CarDB.price(CarDB.STARTER) == 0, "salon: kolejność aut, auto startowe za darmo")
	for i in range(1, CarDB.ORDER.size()):
		var prev: String = CarDB.ORDER[i - 1]
		var car: String = CarDB.ORDER[i]
		var ratio := float(CarDB.price(car)) / PartsDB.full_tune_price(prev)
		_check(ratio > 0.8 and ratio <= 1.0, "cena %s = %.2f pełnego tuningu %s" % [car, ratio, prev])
		_check(CarDB.next_model(prev) == car, "następne auto po %s" % prev)
	_check(CarDB.next_model("falke_r9rs") == "", "ostatnie auto w salonie")
	var upg := {"turbo": 2, "opony": 1}
	var parts: int = PartsDB.price("kessler_k140", "turbo", 1) + PartsDB.price("kessler_k140", "turbo", 2) \
		+ PartsDB.price("kessler_k140", "opony", 1)
	_check(CarDB.parts_value("kessler_k140", upg) == parts, "wartość części auta")
	_check(CarDB.sell_value("kessler_k140", upg) == roundi((CarDB.price("kessler_k140") + parts) * 0.05) * 10,
		"sprzedaż: 50% ceny auta + 50% części")
	_check(CarDB.sell_value(CarDB.STARTER, {}) == 0, "seryjne auto startowe nic nie jest warte")
	# Kolejne auto seryjnie szybsze od poprzedniego po pełnym tuningu.
	var full := {}
	for part in PartsDB.PARTS:
		full[part] = PartsDB.MAX_LEVEL
	for i in range(1, CarDB.ORDER.size()):
		var t_full := CarPhysics.ideal_run(CarDB.build_spec(CarDB.ORDER[i - 1], full)).x
		var t_next := CarPhysics.ideal_run(CarDB.build_spec(CarDB.ORDER[i])).x
		_check(t_next < t_full - 0.15, "%s seryjnie (%.2f s) szybszy od %s po tuningu (%.2f s)"
			% [CarDB.ORDER[i], t_next, CarDB.ORDER[i - 1], t_full])

	# Zakup i sprzedaż w GameState.
	gs.data = gs.default_data()
	_check(not gs.buy_car("kessler_k140"), "zakup: brak gotówki")
	_check(gs.owned_cars() == ["hayate_epr"], "zakup: bez gotówki nic się nie zmienia")
	_check(not gs.can_sell("hayate_epr") and gs.sell_car("hayate_epr") == -1, "nie da się sprzedać ostatniego auta")
	eco.add(&"cash", CarDB.price("kessler_k140") + 1000)
	var changes := [0]
	var on_change := func() -> void: changes[0] += 1
	gs.garage_changed.connect(on_change)
	_check(gs.buy_car("kessler_k140", "zolty"), "zakup drugiego auta")
	_check(eco.get_amount(&"cash") == 1000 and gs.current_car_id() == "kessler_k140"
		and gs.paint_of("kessler_k140") == "zolty" and gs.upgrades_of("kessler_k140").is_empty(),
		"zakup: gotówka, aktywne auto, lakier, bez części")
	_check(not gs.buy_car("kessler_k140"), "zakup: drugi raz to samo auto")
	_check(changes[0] == 1, "zakup: sygnał zmiany garażu")
	gs.garage_changed.disconnect(on_change)
	gs.set_part_level("hayate_epr", "turbo", 3)
	gs.submit_time("hayate_epr", 14.0)
	gs.set_current_car("hayate_epr")
	var value := CarDB.sell_value("hayate_epr", {"turbo": 3})
	_check(gs.sell_car("hayate_epr") == value and eco.get_amount(&"cash") == 1000 + value,
		"sprzedaż auta startowego z częściami")
	_check(gs.owned_cars() == ["kessler_k140"] and gs.current_car_id() == "kessler_k140",
		"po sprzedaży: aktywne pozostałe auto")
	_check(not gs.data["garage"]["upgrades"].has("hayate_epr") and gs.best_time("hayate_epr") == 14.0,
		"po sprzedaży: części przepadają, rekord zostaje")
	_check(not gs.can_sell("kessler_k140"), "ostatnie auto nie na sprzedaż")
	gs.advance_rival_level(gs.max_rival_level())
	_check(gs.rival_level() == gs.max_rival_level(), "poziom rywala najwyżej ostatni z tabeli")

	# Ekran salonu.
	gs.data = gs.default_data()
	var dealer: Node = load("res://scenes/dealer/dealer.tscn").instantiate()
	root.add_child(dealer)
	await process_frame
	_check(dealer._selected == "kessler_k140", "salon: na start pierwsze auto do kupienia")
	_check(dealer._desc.text == CarDB.description("kessler_k140")
		and dealer._name.text == CarDB.display_name("kessler_k140").to_upper(), "salon: nazwa i opis z konfiguracji")
	_check(dealer._action.disabled and dealer._action.text.begins_with("BRAKUJE"), "salon: brak gotówki")
	eco.add(&"cash", CarDB.price("kessler_k140"))
	_check(not dealer._action.disabled and dealer._action.text == "KUP", "salon: przycisk KUP")
	dealer._set_paint("bialy")
	_check(dealer._city.car.model_id == "kessler_k140" and dealer._city.car.paint_id == "bialy",
		"salon: podgląd auta i lakieru")
	dealer._on_action()
	await process_frame
	var dialog: Node = _open_dialog(dealer)
	_check(dialog != null and not gs.owns("kessler_k140"), "salon: zakup czeka na potwierdzenie")
	dialog._confirm()
	_check(gs.owns("kessler_k140") and gs.current_car_id() == "kessler_k140" and gs.paint_of("kessler_k140") == "bialy",
		"salon: kupione auto aktywne, w wybranym lakierze")
	_check(dealer._action.disabled and dealer._action.text == "AKTYWNE", "salon: przycisk AKTYWNE")
	dealer._select("hayate_epr")
	_check(dealer._action.text == "WYBIERZ" and dealer._sell.visible, "salon: posiadane auto do wyboru i sprzedaży")
	dealer._on_sell()
	await process_frame
	dialog = _open_dialog(dealer)
	dialog._confirm()
	_check(not gs.owns("hayate_epr") and gs.owned_cars() == ["kessler_k140"], "salon: sprzedaż po potwierdzeniu")
	dealer._select("kessler_k140")
	dealer._on_sell()
	await process_frame
	_check(_open_dialog(dealer) == null and gs.owns("kessler_k140"), "salon: ostatniego auta nie sprzedaje")
	dealer.queue_free()
	await process_frame

	# Garaż: strzałki zmieniają aktywne auto, każde ma swój lakier.
	gs.data = gs.default_data()
	eco.add(&"cash", CarDB.price("kessler_k140") + CarDB.price("falke_r9rs"))
	gs.buy_car("kessler_k140", "niebieski")
	gs.buy_car("falke_r9rs", "zielony")
	gs.set_current_car("hayate_epr")
	var garage: Node = load("res://scenes/garage/garage.tscn").instantiate()
	root.add_child(garage)
	await process_frame
	_check(garage._prev.visible and garage._count.text == "1/3", "garaż: strzałki i licznik aut")
	garage.switch_car(1)
	_check(gs.current_car_id() == "kessler_k140" and garage._name.text == CarDB.display_name("kessler_k140").to_upper()
		and garage._city.car.paint_id == "niebieski", "garaż: następne auto z własnym lakierem")
	garage.switch_car(-1)
	garage.switch_car(-1)
	_check(gs.current_car_id() == "falke_r9rs" and garage._count.text == "3/3", "garaż: strzałka w lewo zawija")
	garage.queue_free()
	await process_frame
	gs.data = gs.default_data()
	garage = load("res://scenes/garage/garage.tscn").instantiate()
	root.add_child(garage)
	await process_frame
	_check(not garage._prev.visible and not garage._count.visible, "garaż: jedno auto bez strzałek")
	garage.queue_free()
	await process_frame
	gs.data = gs.default_data()


# --- Fizyka wyścigu ---------------------------------------------------------

## Przejazd 1/4 mili: start z podanych obrotów, zmiana biegów przy optymalnych obrotach.
func _quarter_mile(spec: Dictionary, launch_rpm: float, temp: float) -> Dictionary:
	var car := CarPhysics.new(spec)
	car.tire_temp = temp
	car.rpm = launch_rpm
	car.throttle = 1.0
	var t := 0.0
	var sixty := 0.0
	while car.distance < 402.0 and t < 40.0:
		# Jak boty: według obrotów z prędkości kół (obroty silnika zaraz po zmianie są jeszcze wysokie).
		if car.gear < car.gear_count() and car.drive_rpm() >= car.optimal_shift_rpm(car.gear):
			car.shift_up()
		car.step(1.0 / 60.0)
		t += 1.0 / 60.0
		if sixty == 0.0 and car.distance >= 18.3:
			sixty = t
	return {"et": t, "sixty": sixty, "speed": car.speed}


func _test_physics() -> void:
	var ets := {}
	for model in CarDB.ORDER:
		_check(CarDB.has_model(model), "dane techniczne: %s" % model)
		var spec := CarDB.build_spec(model)
		var car := CarPhysics.new(spec)
		var shift := car.optimal_shift_rpm(1)
		_check(shift >= car.peak_torque_rpm and shift < car.limiter_rpm,
			"%s: obroty zmiany biegu w zakresie (%d)" % [model, shift])
		var win := CarPhysics.launch_window(spec)
		_check(win.y <= win.x and win.x <= win.z and win.y > car.idle_rpm and win.z < car.limiter_rpm,
			"%s: okno obrotów startu %s" % [model, win])
		var best: Dictionary = _quarter_mile(spec, win.x, 0.6)
		ets[model] = best["et"]
		var cold: Dictionary = _quarter_mile(spec, win.x, CarPhysics.TEMP_AMBIENT)
		_check(cold["et"] > best["et"], "%s: zimne opony wolniej" % model)
		var bog: Dictionary = _quarter_mile(spec, car.idle_rpm + 300.0, 0.6)
		_check(bog["sixty"] > best["sixty"], "%s: za niskie obroty startu wolniej" % model)
		var spin: Dictionary = _quarter_mile(spec, car.limiter_rpm - 100.0, 0.6)
		_check(spin["sixty"] > best["sixty"], "%s: start z odcięcia wolniej (uślizg)" % model)
	_check(ets["hayate_epr"] > 14.0 and ets["hayate_epr"] < 16.5, "auto startowe: czas 1/4 mili %.2f" % ets["hayate_epr"])
	_check(ets["falke_r9rs"] > 10.0 and ets["falke_r9rs"] < 12.0, "najszybsze auto: czas 1/4 mili %.2f" % ets["falke_r9rs"])
	_check(ets["hayate_epr"] > ets["kessler_k140"] and ets["kessler_k140"] > ets["falke_r9rs"],
		"kolejność aut od najwolniejszego")
	# Dane zbliżone do wzorów: moc i moment z krzywej, odcięcie, liczba biegów.
	for row in [["hayate_epr", 200, 196, 8000, 6], ["kessler_k140", 340, 500, 7000, 8],
			["falke_r9rs", 525, 465, 9000, 7]]:
		var sm := CarDB.summary(CarDB.build_spec(row[0]))
		_check(absf(sm["hp"] - row[1]) < row[1] * 0.03 and absf(sm["torque"] - row[2]) < 3.0
			and sm["limiter"] == row[3] and CarDB.build_spec(row[0])["gears"].size() == row[4],
			"%s: %d KM, %d Nm, odcięcie %d, %d biegów" % [row[0], sm["hp"], sm["torque"], sm["limiter"], row[4]])
	# Napęd a przyczepność na starcie: przy przyspieszaniu masa przechodzi na tył, więc to samo
	# auto z napędem na tył startuje lepiej niż z napędem na przód.
	var ff := CarDB.build_spec("hayate_epr")
	ff["drive_weight"] = 0.55
	var rwd := ff.duplicate(true)
	rwd["drive"] = "FR"
	var t_ff := CarPhysics.simulate_launch(ff, 5000.0, 0.6)
	var t_rwd := CarPhysics.simulate_launch(rwd, 5000.0, 0.6)
	_check(t_rwd < t_ff - 0.05, "napęd na tył startuje lepiej niż na przód (%.3f < %.3f s)" % [t_rwd, t_ff])
	# Auto z napędem na przód łatwo traci przyczepność przy wysokich obrotach startu.
	var epr := CarPhysics.new(CarDB.build_spec("hayate_epr"))
	epr.tire_temp = 0.6
	epr.rpm = 6000.0
	epr.throttle = 1.0
	epr.step(0.4)
	_check(epr.is_wheelspin(), "auto startowe: uślizg kół przy starcie z 6000 obr./min")

	var car := CarPhysics.new(CarDB.build_spec(CarDB.STARTER))
	# Wolne obroty na postoju.
	car.hold = true
	car.step(2.0)
	_check(absf(car.rpm - car.idle_rpm) < 120.0, "wolne obroty (%d)" % car.rpm)
	# Gaz na luzie: obroty dochodzą do odcięcia i go nie przekraczają.
	car.throttle = 1.0
	var max_rpm := 0.0
	for i in 120:
		car.step(1.0 / 60.0)
		max_rpm = maxf(max_rpm, car.rpm)
	_check(max_rpm >= car.limiter_rpm - 50.0 and max_rpm < car.limiter_rpm + 150.0,
		"odcięcie zapłonu (%d)" % max_rpm)
	# Burnout: gaz + hamulec na linii nagrzewa opony, auto stoi.
	car.brake = 1.0
	var temp0 := car.tire_temp
	car.step(1.5)
	_check(car.burnout and car.tire_temp > temp0 + 0.2, "burnout nagrzewa opony")
	_check(car.distance == 0.0 and car.speed == 0.0, "burnout: auto stoi")
	# Skrzynia.
	car.reset()
	_check(car.shift_up() and car.gear == 2, "zmiana biegu w górę")
	_check(not car.shift_up(), "brak zmiany w trakcie przerwy na zmianę")
	car.step(0.5)
	_check(car.shift_down() and car.gear == 1, "redukcja")
	car.step(0.5)
	_check(car.shift_down() and car.gear == 0, "luz (N)")
	# Na luzie auto nie rusza, a silnik wkręca się na obroty.
	car.step(0.5)
	car.speed = 0.0
	car.wheel_speed = 0.0
	car.distance = 0.0
	car.throttle = 1.0
	car.step(2.0)
	_check(car.distance < 0.01, "na luzie auto stoi")
	_check(car.rpm > car.redline_rpm * 0.8, "na luzie silnik się wkręca")
	# Hamowanie do zatrzymania.
	car.reset()
	car.speed = 30.0
	car.wheel_speed = 30.0
	car.clutch_pedal = 1.0
	car.brake = 1.0
	car.step(5.0)
	_check(car.speed == 0.0, "hamowanie do zera")


func _test_rivals() -> void:
	var p1 := RivalDriver.profile(1)
	var p4 := RivalDriver.profile(4)
	_check(p1["model"] == CarDB.STARTER and p1["points"] == 0, "rywal poz. 1: seryjne auto startowe")
	_check(p4["torque_mult"] > p1["torque_mult"], "rywale: moc rośnie z poziomem")
	_check(RivalDriver.profile(10)["skill"] > p1["skill"], "rywale: umiejętności rosną")
	# Tabela rywali (tools/balance_sim.gd): gładka krzywa czasów, auta tylko coraz lepsze.
	var n := RivalTable.LEVELS.size()
	_check(n >= 20 and RivalTable.TARGETS.size() == n, "tabela rywali: %d poziomów" % n)
	var tiers_ok := true
	var targets_ok := true
	for i in range(1, n):
		var a := RivalDriver.MODELS.find(str(RivalTable.LEVELS[i - 1][0]))
		var b := RivalDriver.MODELS.find(str(RivalTable.LEVELS[i][0]))
		tiers_ok = tiers_ok and a >= 0 and b >= a
		targets_ok = targets_ok and RivalTable.TARGETS[i] < RivalTable.TARGETS[i - 1]
	_check(tiers_ok, "tabela rywali: auta nie cofają się do słabszych")
	_check(targets_ok, "tabela rywali: docelowe czasy maleją")
	_check(RivalDriver.profile(n + 5)["model"] == RivalTable.LEVELS[n - 1][0], "rywal ponad tabelą = ostatni poziom")
	var medians := {}
	for lvl in [1, 8, 16]:
		var times: Array[float] = []
		for i in 9:
			var rng := RandomNumberGenerator.new()
			rng.seed = 500 + i
			times.append(RivalDriver.new(lvl, rng).simulate_quarter()["time"])
		times.sort()
		medians[lvl] = times[4]
		_check(absf(times[4] - RivalTable.TARGETS[lvl - 1]) < 0.35,
			"rywal poz. %d: mediana %.2f s blisko celu %.2f s" % [lvl, times[4], RivalTable.TARGETS[lvl - 1]])
	_check(medians[1] > medians[8] and medians[8] > medians[16], "rywale: coraz szybsi")
	# Rywal każdego poziomu dojeżdża do mety (nie utknie na odcięciu).
	for lvl in [1, 2, 4, 6, 9, 13, 20, 30, 50, 70, 95, n]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + lvl
		var r := RivalDriver.new(lvl, rng)
		var c := r.car
		c.hold = true
		for i in 120:
			r.drive_staged()
			c.step(1.0 / 60.0)
		c.hold = false
		var t := 0.0
		while c.distance < 402.0 and t < 30.0:
			r.drive_race()
			c.step(1.0 / 60.0)
			t += 1.0 / 60.0
		_check(c.distance >= 402.0, "rywal poz. %d dojeżdża do mety (%.1f s)" % [lvl, t])


# --- Deska i dotyk ------------------------------------------------------------

func _test_dashboard_touch() -> void:
	var dash := Dashboard.new()
	root.add_child(dash)
	dash.position = Vector2(0, 270 - Dashboard.HEIGHT)
	dash.size = Vector2(480, Dashboard.HEIGHT)
	await process_frame
	# Wymiary w pikselach sceny wyścigu (na telefonie 2× większe): 30 px sceny to co najmniej
	# 60 px widoku, czyli ≥ 44 pt na każdym telefonie; kolumny pedałów 46 px to ok. 1,5 cm
	# na iPhonie (najmniejszy piksel sceny: 0,33 mm).
	for pad in Dashboard.PAD_NAMES:
		var r: Control = dash.pads[pad]
		_check(dash.pad_at(r.get_global_rect().get_center()) == pad, "dotyk trafia w: %s" % pad)
		var hit: Rect2 = r.hit_rect
		_check(hit.size.x >= 30.0 and hit.size.y >= 30.0, "obszar dotyku %s co najmniej 30x30 px sceny" % pad)
	for pad in ["clutch", "brake", "gas"]:
		var hit: Rect2 = dash.pads[pad].hit_rect
		_check(hit.size.x >= 42.0 and hit.size.y >= Dashboard.HEIGHT and dash.pads[pad].size.x >= 40.0,
			"pedał %s duży (obrazek 40 px, obszar ≥ 42 px na całą wysokość deski)" % pad)
	var up: Control = dash.pads["up"]
	var down: Control = dash.pads["down"]
	var clutch: Control = dash.pads["clutch"]
	_check(up.get_global_rect().end.y <= dash.global_position.y and up.global_position.x < down.global_position.x
		and absf(up.get_global_rect().get_center().x - clutch.get_global_rect().get_center().x) < 2.0,
		"▲ nad sprzęgłem, ▼ obok, oba nad deską")
	_check(dash.pad_at(dash.tacho.get_global_rect().get_center()) == "", "obrotomierz nie jest przyciskiem")
	_check(dash.pad_at(dash.speedo.get_global_rect().get_center()) == "", "prędkościomierz nie jest przyciskiem")
	_check(dash.tacho.get_global_rect().end.x <= dash.speedo.global_position.x, "obrotomierz z lewej")
	_check(dash._led_strip.get_global_rect().end.y <= dash.tacho.global_position.y + 1.0
		and absf(dash._led_strip.get_global_rect().get_center().x - dash.tacho.get_global_rect().get_center().x) <= 1.0,
		"diody nad obrotomierzem")
	_check(dash.pad_at(Vector2(470, dash.global_position.y - 20)) == "gas", "gaz: obszar dotyku nad deską")
	_check(dash.pad_at(Vector2(4, 269)) == "clutch" and dash.pad_at(Vector2(476, 269)) == "gas",
		"skrajne pedały do krawędzi ekranu")
	# Deska na całą szerokość: zegary, lewarek i gaz bez nakładania, nic poza deską.
	for w in [480.0, 282.0]:
		dash.size = Vector2(w, Dashboard.HEIGHT)
		dash.set_car(CarPhysics.new(CarDB.build_spec("kessler_k140")))
		var parts: Array = [clutch, dash.pads["brake"], dash.tacho, dash.speedo, dash._turbo_box,
			dash.pads["gas"]]
		var ok := true
		for i in parts.size() - 1:
			var a: Rect2 = parts[i].get_global_rect()
			var b: Rect2 = parts[i + 1].get_global_rect()
			ok = ok and a.end.x <= b.position.x
		var all_in := true
		for c in parts + [dash._shifter, dash._led_strip]:
			var r: Rect2 = c.get_global_rect()
			all_in = all_in and r.position.x >= 0.0 and r.end.x <= w and r.position.y >= dash.global_position.y - 1.0
		_check(ok and all_in, "deska %d px: pedały, zegary, turbo i gaz po kolei, w granicach deski" % int(w))
	dash.size = Vector2(480, Dashboard.HEIGHT)

	# Diody: kolejno do optymalnego momentu, potem migają; na najwyższym biegu nie migają.
	_check(Dashboard.led_state(0, 5000.0, 7000.0, true, true) == "off", "dioda: za niskie obroty")
	_check(Dashboard.led_state(0, 5500.0, 7000.0, true, true) == "green", "dioda zielona")
	_check(Dashboard.led_state(4, 6300.0, 7000.0, true, true) == "yellow", "dioda żółta")
	_check(Dashboard.led_state(7, 6850.0, 7000.0, true, true) == "red", "dioda czerwona przed zmianą")
	_check(Dashboard.led_state(0, 7100.0, 7000.0, false, true) == "off"
		and Dashboard.led_state(0, 7100.0, 7000.0, true, true) == "green", "diody migają przy zmianie")
	_check(Dashboard.led_state(0, 7100.0, 7000.0, false, false) == "green", "najwyższy bieg: bez migania")
	_check(Dashboard.gear_text(0) == "N" and Dashboard.gear_text(3) == "3", "bieg w okienku")

	# Turbo: tylko auta z doładowaniem; lewarek jedzie przy zmianie biegu.
	var hayate := CarPhysics.new(CarDB.build_spec("hayate_epr"))
	dash.set_car(hayate)
	_check(not dash.turbo.is_visible_in_tree(), "Hayate bez turbo: bez wskaźnika")
	var knob_start: Vector2 = dash._knob.position
	hayate.gear = 2
	dash.update_car(hayate, 7000.0, 0.05)
	for i in 12:
		await process_frame
	_check(dash._knob.position.y > knob_start.y + 8.0, "gałka lewarka zjeżdża na 2 bieg")
	dash.set_car(CarPhysics.new(CarDB.build_spec("hayate_epr", {"turbo": 1})))
	_check(dash.turbo.is_visible_in_tree(), "Hayate z częścią turbo: wskaźnik widoczny")
	var k140 := CarPhysics.new(CarDB.build_spec("kessler_k140"))
	dash.set_car(k140)
	_check(dash.turbo.is_visible_in_tree(), "Kessler K140: seryjne turbo")
	k140.rpm = 5000.0
	k140.throttle = 1.0
	for i in 60:
		dash.update_car(k140, 6500.0, 1.0 / 30.0)
	_check(absf(dash.boost - 0.9) < 0.05 and dash.turbo.value > 0.8, "doładowanie rośnie do 0,9 bar")
	k140.throttle = 0.0
	for i in 15:
		dash.update_car(k140, 6500.0, 1.0 / 30.0)
	_check(dash.boost < 0.1, "bez gazu doładowanie spada")
	var tr: Rect2 = dash.turbo.get_global_rect()
	var sh: Rect2 = dash._shifter.get_global_rect()
	_check(tr.position.x >= dash.speedo.get_global_rect().end.x and tr.end.y <= sh.position.y
		and tr.position.x < sh.end.x and tr.end.x > sh.position.x, "turbo nad lewarkiem, za prędkościomierzem")
	dash.queue_free()


# --- Instrukcja przed startem ------------------------------------------------

func _test_race_help(gs: Node) -> void:
	gs.data = gs.default_data()
	gs.data["progress"]["races"] = 3
	var race: Node = load("res://scenes/race/race.tscn").instantiate()
	root.add_child(race)
	await process_frame
	_check(not race.hud.is_help_visible() and race.controls.enabled,
		"po pierwszym wyścigu instrukcja nie otwiera się sama")
	_check(race.hud._help_btn.visible, "przed startem przycisk „?” w pasku górnym")
	race.hud._help_btn.pressed.emit()
	_check(race.hud.is_help_visible() and not race.controls.enabled, "„?” otwiera instrukcję")
	_check(race.hud._help_steps.text.contains("BIEG +") and race.hud._help_steps.text.contains("SPRZĘGŁO"),
		"instrukcja: kroki startu i zmiany biegu")
	var panel: Rect2 = race.hud._help_panel.get_global_rect()
	_check(race.hud.get_global_rect().encloses(panel), "okno instrukcji mieści się w nakładce")
	race.hud._help_btn.pressed.emit()
	_check(not race.hud.is_help_visible() and race.controls.enabled, "drugie „?” zamyka instrukcję")
	Input.action_press("race_clutch")
	_race_step(race, 2)
	Input.action_release("race_clutch")
	_check(race.phase == race.Phase.STAGING and not race.hud._help_btn.visible,
		"po podjeździe do startu bez przycisku „?”")
	race._open_help()
	_check(not race.hud.is_help_visible(), "instrukcja tylko przed startem")
	race.queue_free()
	await process_frame


# --- Podpowiedzi przed startem ----------------------------------------------------

## Podpowiedź i pulsujące pedały w tej chwili (bez czekania na klatkę).
func _hint_now(race: Node) -> Array:
	race._update_hint()
	var glow: Array = race.dash.glowing()
	glow.sort()
	return [race.hint_id, glow]


## Bez typu RaceHud: nakładka używa autoloadów, a skrypt testów kompiluje się przed nimi.
func _test_race_hints(gs: Node) -> void:
	# Pierwsze wyścigi: podpowiedzi same, krok po kroku według tego, co zrobił gracz.
	gs.data = gs.default_data()
	gs.data["progress"]["races"] = 2
	var race: Node = load("res://scenes/race/race.tscn").instantiate()
	root.add_child(race)
	await process_frame
	_check(race.hints_on and not race.hud.is_help_visible(), "podpowiedzi same w pierwszych wyścigach")
	race.player.tire_temp = 0.2
	_check(_hint_now(race) == ["heat", ["brake", "gas"]], "1. zimne opony: GAZ + HAMULEC pulsują")
	_check(race.hud.hint_shown().contains("rozgrzej opony") and race.hud._hint_tire.visible
		and not race.hud._temp_box.visible, "1. podpowiedź z paskiem OPONY w panelu")
	race.player.tire_temp = 0.6
	_check(_hint_now(race) == ["ready", ["clutch"]], "2. opony gotowe: SPRZĘGŁO pulsuje")
	_check(race.hud.hint_shown().contains("Opony gotowe!"), "2. tekst „Opony gotowe!”")
	race.player.tire_temp = 0.8
	Input.action_press("race_gas")
	_check(_hint_now(race) == ["hot", []], "przegrzane opony przy gazie: „Za gorące! Puść gaz”")
	_check(race.hud._hint_style.border_color == race.hud.HINT_COLORS["hot"][0], "„Za gorące” w czerwonej ramce")
	Input.action_release("race_gas")
	_check(_hint_now(race) == ["ready", ["clutch"]], "puszczony gaz: znów krok 2")
	race.queue_free()
	await process_frame

	# Podjazd na zimnych oponach: dozwolony, z ostrzeżeniem; potem krok 3, start i krok 4.
	race = await _start_race(gs)
	_check(race.hints_on, "po zamknięciu instrukcji podpowiedzi włączone")
	race.player.tire_temp = 0.2
	Input.action_press("race_clutch")
	_race_step(race, 2)
	_check(race.phase == race.Phase.STAGING, "podjazd do startu na zimnych oponach")
	_check(_hint_now(race) == ["cold", []] and race.hud.hint_shown().contains("Zimne opony"),
		"ostrzeżenie „Zimne opony = gorszy start”")
	_race_step(race, int(race.COLD_WARN_TIME * 60.0) + 2)
	_check(race.phase != race.Phase.PREP and _hint_now(race) == ["line", []]
		and not race.hud._hint_tire.visible, "3. na linii startu: obroty w zielonym polu")
	var guard := 0
	while race._clock < race._green_at + 0.15 and guard < 1200:
		if race.player.rpm < race._launch_window.x:
			Input.action_press("race_gas")
		else:
			Input.action_release("race_gas")
		_race_step(race)
		guard += 1
	_check(_hint_now(race)[0] == "line", "3. do puszczenia sprzęgła")
	Input.action_release("race_clutch")
	Input.action_press("race_gas")
	_race_step(race, 2)
	var h: Array = _hint_now(race)
	_check(race.phase == race.Phase.RACING and h[0] == "shift"
		and h[1] == (["up"] if race._shift_leds_blinking() else []), "4. po starcie: BIEG +")
	guard = 0
	while not race._shift_leds_blinking() and guard < 600:
		_race_step(race)
		guard += 1
	_check(_hint_now(race) == ["shift", ["up"]], "4. BIEG + pulsuje, gdy migają diody")
	race._on_shift_up()
	_check(_hint_now(race) == ["", []] and race.hud.hint_shown() == "", "4. podpowiedź znika po zmianie biegu")
	_race_step(race, 30)
	_check(_hint_now(race)[0] == "", "po pierwszej zmianie biegu bez podpowiedzi")
	_release_all()
	var hint_races: int = race.HINT_RACES
	race.queue_free()
	await process_frame

	# Po kilku wyścigach: tylko po „?” (instrukcja, potem podpowiedzi w tym wyścigu).
	gs.data = gs.default_data()
	gs.data["progress"]["races"] = hint_races
	race = load("res://scenes/race/race.tscn").instantiate()
	root.add_child(race)
	await process_frame
	race.player.tire_temp = 0.2
	_check(_hint_now(race) == ["", []] and race.hud._temp_box.visible and not race.hud._hint_panel.visible,
		"po kilku wyścigach bez podpowiedzi (sam pasek OPONY)")
	race._open_help()
	race._close_help()
	_check(_hint_now(race)[0] == "heat", "„?” włącza podpowiedzi")

	# Panel w jednym miejscu: w nakładce, nie wyżej niż tor, nie na przyciskach biegów i choince;
	# tekst w ramce (także po ułożeniu kontenerów pod koniec klatki).
	race.set_process(false)
	race.set_physics_process(false)
	var hud: Control = race.hud
	for area: Vector2 in [Vector2(282, 135), Vector2(307, 172), Vector2(334, 160), Vector2(320, 180),
			Vector2(360, 270), Vector2(398, 278)]:
		race.size = area * float(root.get_node("PixelScaler").zoom)
		var bad := PackedStringArray()
		var fonts := {}
		for id: String in race.HINTS:
			for tree_on: bool in [false, true]:
				hud.set_tree_visible(tree_on)
				hud.set_hint(race.HINTS[id], "step", id in ["heat", "ready", "hot"] and not tree_on)
				var pr: Rect2 = hud._hint_panel.get_global_rect()
				var what := "%s %s%s" % [hud.size, id, " (choinka)" if tree_on else ""]
				if not hud.get_global_rect().encloses(pr) or pr.position.y < hud.global_position.y + hud.TOP_H:
					bad.append(what + ": poza miejscem")
				if pr.size.y > hud.hint_max_height() + 0.5:
					bad.append(what + ": za wysoki")
				for pad in ["up", "down"]:
					if pr.intersects(race.dash.pads[pad].get_global_rect()):
						bad.append(what + ": na przycisku biegu")
				if tree_on and pr.intersects(hud.tree.get_global_rect()):
					bad.append(what + ": na choince")
				if not pr.grow(0.5).encloses(hud._hint_label.get_global_rect()):
					bad.append(what + ": tekst poza ramką")
				if hud.hint_shown().replace("\n", " ") != hud.hint_plain(race.HINTS[id]):
					bad.append(what + ": tekst „%s”" % hud.hint_shown())
				fonts[hud._hint_label.get_theme_font_size("normal_font_size")] = true
		_check(bad.is_empty(), "panel podpowiedzi w %s: %s" % [hud.size, bad])
		if hud.size.y >= 270.0:
			_check(fonts.keys() == [24], "duży ekran: podpowiedzi czcionką 24")
		# Krótsza podpowiedź po dłuższej: wnętrze panelu nie zostaje wyższe od ramki.
		hud.set_tree_visible(true)
		hud.set_hint(race.HINTS["line"])
		hud.set_hint(race.HINTS["shift"])
		await process_frame
		await process_frame
		_check(hud._hint_panel.get_global_rect().grow(0.5).encloses(hud._hint_label.get_global_rect())
			and hud._hint_box.size.y <= hud._hint_panel.size.y, "%s: tekst w ramce po zmianie" % hud.size)
	race.queue_free()
	await process_frame


# --- Skala interfejsu i układ kompaktowy (telefon, tablet) ---------------------------

## Skala interfejsu wg rodzaju urządzenia i ekrany w najmniejszym bezpiecznym obszarze telefonu:
## nic poza ekranem, przyciski na siebie nie nachodzą; na komputerze układ ze sceny.
func _test_compact_layouts(gs: Node) -> void:
	var ps: Node = root.get_node("PixelScaler")
	# Klasy używające autoloadów ładowane dopiero tutaj (skrypt testów kompiluje się przed nimi).
	var compact: GDScript = load("res://scripts/ui/compact_layout.gd")
	var audit: GDScript = load("res://scripts/ui/layout_audit.gd")
	_check(ps._fit_scale(Vector2i(2202, 1029), Vector4i(177, 0, 177, 63), ps.UI_MIN_PHONE) == 5,
		"skala: iPhone 15 w Safari 5×")
	_check(ps._fit_scale(Vector2i(2400, 1080), Vector4i(90, 0, 0, 0), ps.UI_MIN_PHONE) == 5,
		"skala: Android 20:9 5×")
	_check(ps._fit_scale(Vector2i(1334, 640), Vector4i.ZERO, ps.UI_MIN_PHONE) == 3, "skala: iPhone SE 3×")
	_check(ps._fit_scale(Vector2i(2388, 1668), Vector4i.ZERO, ps.UI_MIN_TABLET) == 6, "skala: iPad 6×")
	_check(ps._fit_scale(Vector2i(1920, 1080), Vector4i.ZERO, ps.BASE_SIZE) == 4,
		"skala: komputer 1920x1080 bez zmian (4×)")
	_check(ps._fit_scale(Vector2i(1440, 1080), Vector4i.ZERO, ps.BASE_SIZE) == 3,
		"skala: komputer 1440x1080 bez zmian (3×)")
	_check(ps._fit_scale(Vector2i(400, 200), Vector4i.ZERO, ps.BASE_SIZE) == 0, "skala: za małe okno")
	_check(compact.is_compact(Vector2(368, 192)) and compact.is_compact(Vector2(479, 300))
		and not compact.is_compact(Vector2(480, 270)), "układ kompaktowy poniżej 480x270")

	gs.data = gs.default_data()
	gs.data["currencies"]["cash"] = 123456
	gs.data["garage"]["owned"] = CarDB.ORDER.duplicate()
	for path in ["res://scenes/main_menu/main_menu.tscn", "res://scenes/garage/garage.tscn",
			"res://scenes/dealer/dealer.tscn", "res://scenes/parts_shop/parts_shop.tscn",
			"res://scenes/dyno/dyno.tscn", "res://scenes/options/options.tscn"]:
		for area: Vector2 in [Vector2(368, 192), Vector2(360, 190), Vector2(480, 270)]:
			var screen: Control = load(path).instantiate()
			root.add_child(screen)
			await process_frame
			screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
			screen.position = Vector2.ZERO
			screen.size = area
			for i in 3:
				await process_frame
			var issues: PackedStringArray = audit.issues(root, Rect2(Vector2.ZERO, area))
			_check(issues.is_empty(), "układ %s w %s: %s" % [path.get_file(), area, issues])
			screen.queue_free()
			await process_frame

	# Ekran wyniku po przegranej (z podpowiedzią): na telefonie „Podwój” w rzędzie przycisków.
	for area: Vector2 in [Vector2(368, 192), Vector2(480, 270)]:
		var res: Control = load("res://scenes/result/result_screen.tscn").instantiate()
		root.add_child(res)
		await process_frame
		res.set_anchors_preset(Control.PRESET_TOP_LEFT)
		res.position = Vector2.ZERO
		res.size = area
		res.show_result({"won": false, "rival_nick": "Rywal", "level": 3, "et": 15.2, "rival_et": 14.9,
			"reaction": 0.21, "sixty": 2.6, "speed_text": "150 km/h", "best": 15.0},
			{"total": 250, "items": [["Za udział (poziom 3)", 200], ["Idealny start", 50]]})
		for i in 3:
			await process_frame
		var issues: PackedStringArray = audit.issues(root, Rect2(Vector2.ZERO, area))
		_check(issues.is_empty(), "układ wyniku w %s: %s" % [area, issues])
		var in_row: bool = res.get("_double").get_parent() == res.get_node("Panel/VBox/Buttons")
		_check(in_row == compact.is_compact(area), "wynik w %s: „Podwój” %s" % [area,
			"w rzędzie przycisków" if in_row else "w kolumnie nagrody"])
		res.queue_free()
		await process_frame


# --- Przebieg wyścigu (sterowanie jak gracz) ---------------------------------

func _race_step(race: Node, n: int = 1) -> void:
	for i in n:
		race._physics_process(1.0 / 60.0)


## Wyścig z nowym zapisem (pierwszy wyścig gracza: otwiera się instrukcja; [param close_help]
## zamyka ją jak przycisk OK).
func _start_race(gs: Node, close_help := true) -> Node:
	gs.data = gs.default_data()
	var race: Node = load("res://scenes/race/race.tscn").instantiate()
	root.add_child(race)
	await process_frame
	if close_help:
		race._close_help()
	return race


func _release_all() -> void:
	for a in ["race_gas", "race_brake", "race_clutch"]:
		Input.action_release(a)


func _test_race_flow(gs: Node) -> void:
	# Pierwszy wyścig: instrukcja otwiera się sama, sterowanie czeka na OK.
	var race: Node = await _start_race(gs, false)
	_check(race.hud.is_help_visible() and not race.controls.enabled, "instrukcja przed pierwszym wyścigiem")
	Input.action_press("race_clutch")
	_race_step(race, 2)
	_check(race.phase == race.Phase.PREP, "przy otwartej instrukcji sprzęgło nic nie robi")
	race.hud._help_ok.pressed.emit()
	_check(not race.hud.is_help_visible() and race.controls.enabled, "OK zamyka instrukcję")
	_race_step(race, 2)
	_check(race.phase == race.Phase.PREP, "spacja, która zamknęła instrukcję, nie rusza auta")
	Input.action_release("race_clutch")
	_race_step(race)

	# Falstart: sprzęgło puszczone przy żółtym świetle.
	Input.action_press("race_clutch")
	_race_step(race, 2)
	_check(race.phase == race.Phase.STAGING, "sprzęgło: podjazd do startu")
	var guard := 0
	while race.phase != race.Phase.COUNTDOWN and guard < 600:
		_race_step(race)
		guard += 1
	_check(race.phase == race.Phase.COUNTDOWN, "choinka rusza przy trzymanym sprzęgle")
	_race_step(race, 20)
	Input.action_release("race_clutch")
	_race_step(race)
	_check(race._falstart, "falstart przy puszczeniu sprzęgła przed zielonym")
	race.queue_free()
	_release_all()
	await process_frame

	# Pełny wyścig: burnout, start na zielonym, zmiany biegów, meta.
	race = await _start_race(gs)
	Input.action_press("race_brake")
	Input.action_press("race_gas")
	_race_step(race, 150)
	_check(race.player.tire_temp > CarPhysics.TEMP_OPT_MIN - 0.05, "burnout w wyścigu nagrzał opony")
	_check(race.player.distance == race.PREP_DISTANCE, "burnout: auto w strefie burnoutu")
	_release_all()
	_race_step(race)
	Input.action_press("race_clutch")
	guard = 0
	while race._clock < race._green_at + 0.15 and guard < 1200:
		if race.player.rpm < race._launch_window.x:
			Input.action_press("race_gas")
		else:
			Input.action_release("race_gas")
		_race_step(race)
		guard += 1
	Input.action_release("race_clutch")
	Input.action_press("race_gas")
	guard = 0
	while race.phase != race.Phase.FINISHED and guard < 3600:
		var p: CarPhysics = race.player
		if p.gear < p.gear_count() and p.rpm >= p.optimal_shift_rpm(p.gear) - 50.0:
			race._on_shift_up()
		_race_step(race)
		guard += 1
	_release_all()
	_check(not race._falstart, "start po zielonym bez falstartu")
	_check(race.phase == race.Phase.FINISHED, "gracz dojechał do mety")
	var et: float = race._player_finish - race._green_at
	_check(et > 14.5 and et < 17.5, "czas wyścigu gracza %.3f s" % et)
	_check(int(gs.data["progress"]["races"]) == 1, "licznik wyścigów")

	# Nagroda na mecie, rekord i ekran wyniku z podwojeniem przez reklamę (atrapa).
	var eco: Node = root.get_node("Economy")
	var ads: Node = root.get_node("AdManager")
	var total: int = race._reward["total"]
	_check(total > 0, "nagroda za ukończony wyścig (%d)" % total)
	var start_cash := int(gs.START_CASH)
	_check(eco.get_amount(&"cash") == start_cash + total, "nagroda dopisana do gotówki na mecie")
	_check(absf(gs.best_time(gs.current_car_id()) - et) < 0.002, "rekord auta zapisany")
	_check(bool(race._result["won"]) == race._player_won(), "wynik: wygrana/przegrana")
	race._show_result()
	await process_frame
	var screen: Node = race.result_screen
	_check(screen != null and screen.reward_total == total, "ekran wyniku z nagrodą")
	_check(not race.hud.visible, "HUD schowany pod ekranem wyniku")
	screen._on_double_pressed()
	_check(not ads.is_rewarded_ready(), "podwojenie: reklama wyświetlona")
	await ads.rewarded_ad_closed
	await process_frame
	_check(screen.doubled and eco.get_amount(&"cash") == start_cash + 2 * total, "nagroda podwojona po reklamie")
	screen._on_double_pressed()
	_check(ads.is_rewarded_ready() and eco.get_amount(&"cash") == start_cash + 2 * total,
		"drugie podwojenie niemożliwe")
	# Podpowiedź po przegranej: polecana część, cena albo brakująca kwota.
	screen.set_upgrade_hint({"part": "turbo", "level": 2, "price": 2050, "gain": 0.21}, 1000)
	_check(screen._hint_title.text.contains("Turbo") and screen._hint_detail.text.contains("brakuje 1 050")
		and screen._hint_detail.text.contains("0,21"), "podpowiedź: brakująca kwota")
	screen.set_upgrade_hint({"part": "opony", "level": 1, "price": 1100, "gain": 0.04}, 5000)
	_check(screen._hint_detail.text.contains("cena 1 100"), "podpowiedź: cena, gdy stać gracza")
	screen.set_upgrade_hint({}, 0)
	_check(screen._hint_title.text.contains(CarDB.display_name("kessler_k140")) and screen._hint_detail.text.contains("brakuje")
		and screen._hint_button.text == "SALON", "podpowiedź po pełnym tuningu: następne auto z salonu")
	gs.data["garage"]["current"] = "falke_r9rs"
	gs.data["garage"]["owned"].append("falke_r9rs")
	screen.set_upgrade_hint({}, 0)
	_check(screen._hint_title.text.contains("Najszybsze") and not screen._hint_button.visible,
		"podpowiedź: najszybsze auto ma pełny tuning")
	race.queue_free()
	await process_frame


# --- Części i hamownia (etap 5) ------------------------------------------------

func _test_parts(gs: Node) -> void:
	_check(PartsDB.PARTS.size() == 7, "7 części")
	var prices_ok := true
	for part in PartsDB.PARTS:
		for lvl in range(2, PartsDB.MAX_LEVEL + 1):
			prices_ok = prices_ok and PartsDB.price("hayate_epr", part, lvl) > PartsDB.price("hayate_epr", part, lvl - 1)
		prices_ok = prices_ok and PartsDB.price("falke_r9rs", part, 1) > PartsDB.price("hayate_epr", part, 1)
	_check(prices_ok, "ceny rosną z poziomem i klasą auta")
	_check(PartsDB.price("hayate_epr", "turbo", 6) == 0 and PartsDB.price("hayate_epr", "turbo", 0) == 0,
		"brak ceny poza poziomami 1–5")

	# Efekty części.
	var base := CarDB.build_spec("hayate_epr")
	_check(CarDB.build_spec("hayate_epr", {}) == base and PartsDB.apply(base, {}) == base, "bez części: dane seryjne")
	_check(CarDB.turbo_bar(base) == 0.0 and CarDB.turbo_bar(CarDB.build_spec("kessler_k140")) > 0.0,
		"turbo seryjnie tylko w Kessler K140")
	var t1 := CarDB.build_spec("hayate_epr", {"turbo": 1})
	var t5k := CarDB.build_spec("kessler_k140", {"turbo": 5})
	_check(is_equal_approx(CarDB.turbo_bar(t1), PartsDB.TURBO_BAR_BASE + PartsDB.TURBO_BAR_STEP)
		and CarDB.turbo_bar(t5k) > CarDB.turbo_bar(CarDB.build_spec("kessler_k140")) and CarDB.turbo_bar(t5k) <= 2.0,
		"część turbo: doładowanie na wskaźniku do 2 bar")
	_check(CarDB.boost_target(t1, 1000.0, 1.0) == 0.0 and CarDB.boost_target(t1, 5000.0, 0.0) == 0.0
		and is_equal_approx(CarDB.boost_target(t1, 5000.0, 1.0), CarDB.turbo_bar(t1)), "doładowanie od obrotów i gazu")
	var turbo := CarDB.build_spec("hayate_epr", {"turbo": 5})
	_check(CarDB.torque_at(turbo, 5000.0) > CarDB.torque_at(base, 5000.0) * 1.2
		and CarDB.torque_at(turbo, 1200.0) < CarDB.torque_at(base, 1200.0) * 1.05, "turbo: moment od średnich obrotów")
	var ecu := CarDB.build_spec("hayate_epr", {"ecu": 3})
	_check(float(ecu["limiter_rpm"]) > float(base["limiter_rpm"]), "ECU: wyższe odcięcie")
	_check(float(CarDB.build_spec("hayate_epr", {"opony": 2})["grip"]) > float(base["grip"]), "opony: przyczepność")
	_check(float(CarDB.build_spec("hayate_epr", {"masa": 2})["mass"]) < float(base["mass"]), "redukcja masy")
	var box := CarDB.build_spec("hayate_epr", {"skrzynia": 2})
	_check(float(box["shift_time"]) < float(base["shift_time"]), "skrzynia: krótsza zmiana biegu")
	_check(str(PartsDB.effect_text("hayate_epr", "turbo")).contains("%"), "opis efektu części")

	# Każda część przyspiesza auto, a pełny tuning zostaje wolniejszy od seryjnego auta wyższej klasy.
	var t0 := CarPhysics.ideal_run(base).x
	for part in PartsDB.PARTS:
		var t := CarPhysics.ideal_run(CarDB.build_spec("hayate_epr", {part: 3})).x
		_check(t < t0 - 0.02, "%s 3: szybciej (%.2f -> %.2f s)" % [part, t0, t])
	var full := {}
	for part in PartsDB.PARTS:
		full[part] = PartsDB.MAX_LEVEL
	var t_full := CarPhysics.ideal_run(CarDB.build_spec("hayate_epr", full)).x
	var t_next := CarPhysics.ideal_run(CarDB.build_spec("kessler_k140")).x
	_check(t_full < t0 - 1.5 and t_full > t_next, "pełny tuning auta startowego %.2f s: szybciej, ale wolniej od drugiego auta (%.2f s)"
		% [t_full, t_next])

	# Podpowiedź na start i założenia balansu (szczegóły: tools/balance_sim.gd).
	var rec := PartsDB.recommend("hayate_epr", {})
	_check(rec.get("part", "") == "turbo" and float(rec["gain"]) > 0.1, "podpowiedź na start: turbo (%s)" % rec)
	var cheapest := 1000000
	for part in PartsDB.PARTS:
		cheapest = mini(cheapest, PartsDB.price("hayate_epr", part, 1))
	var one_win := RaceRewards.win_reward(1) * 1.5   # z premiami za start, zmiany i rekord
	var three_wins := RaceRewards.win_reward(1) + RaceRewards.win_reward(2) + RaceRewards.win_reward(3)
	_check(cheapest > one_win and int(rec["price"]) <= three_wins * 1.3,
		"pierwsza część po 2–3 wygranych (najtańsza %d, polecana %d)" % [cheapest, rec["price"]])
	_check(PartsDB.full_tune_price("hayate_epr") > 80000 and PartsDB.full_tune_price("hayate_epr") < 150000,
		"pełny tuning auta startowego: %d" % PartsDB.full_tune_price("hayate_epr"))
	_check(PartsDB.spread(9) == {"turbo": 2, "wtrysk": 2, "ecu": 1, "wydech": 1, "opony": 1, "skrzynia": 1, "masa": 1},
		"punkty ulepszeń rywala rozdane po kolei")

	# Zapis ulepszeń i pomiaru hamowni.
	gs.data = gs.default_data()
	_check(gs.upgrades_of("hayate_epr").is_empty() and gs.dyno_snapshot("hayate_epr").is_empty(), "nowa gra: bez części")
	gs.set_part_level("hayate_epr", "turbo", 2)
	gs.set_dyno_snapshot("hayate_epr", {"turbo": 1})
	gs.save_game()
	gs.load_game()
	_check(gs.upgrades_of("hayate_epr") == {"turbo": 2}, "ulepszenia po odczycie")
	_check(gs.dyno_snapshot("hayate_epr") == {"turbo": 1}, "pomiar hamowni po odczycie")

	# Hamownia: pomiar porównuje z poprzednim i zapisuje nowy punkt odniesienia.
	var dyno: Node = load("res://scenes/dyno/dyno.tscn").instantiate()
	root.add_child(dyno)
	await process_frame
	_check(dyno._changed and not dyno._old_spec.is_empty(), "hamownia: jest zmiana od poprzedniego pomiaru")
	dyno._finish_run()
	_check(dyno._power_delta.text.begins_with("+") and dyno._power_delta.text.ends_with("KM"),
		"hamownia: przyrost mocy (%s)" % dyno._power_delta.text)
	_check(gs.dyno_snapshot("hayate_epr") == {"turbo": 2}, "hamownia: nowy pomiar zapisany")
	dyno.queue_free()

	# Sklep: zakup części za gotówkę (bez przejścia na hamownię).
	var shop: Node = load("res://scenes/parts_shop/parts_shop.tscn").instantiate()
	root.add_child(shop)
	await process_frame
	var eco: Node = root.get_node("Economy")
	gs.data["currencies"]["cash"] = 0
	shop._select("wtrysk")
	_check(shop._buy.disabled and shop._buy.text.begins_with("BRAKUJE"), "sklep: brak gotówki blokuje zakup")
	eco.add(&"cash", 5000)
	_check(not shop._buy.disabled and shop._buy.text.begins_with("KUP"), "sklep: przycisk KUP")
	shop.queue_free()
	await process_frame
	gs.data = gs.default_data()


# --- Nagrody i rekordy ---------------------------------------------------------

func _test_rewards() -> void:
	_check(RaceRewards.win_reward(1) == 500, "nagroda poz. 1: 500")
	_check(RaceRewards.win_reward(0) == 500, "nagroda: poziom co najmniej 1")
	var prev := 0
	var rising := true
	for lvl in range(1, 41):
		var r := RaceRewards.win_reward(lvl)
		rising = rising and r > prev and r % 10 == 0
		prev = r
	_check(rising, "nagroda rośnie z poziomem rywala (zaokrąglona do 10)")
	_check(RaceRewards.win_reward(10) > 3 * RaceRewards.win_reward(1), "poz. 10 daje ponad 3x więcej niż poz. 1")
	var win: Dictionary = RaceRewards.compute({"won": true, "level": 3})
	var loss: Dictionary = RaceRewards.compute({"won": false, "level": 3})
	var fals: Dictionary = RaceRewards.compute({"won": false, "falstart": true, "level": 3,
		"perfect_shifts": 4, "perfect_start": true})
	_check(win["total"] == RaceRewards.win_reward(3), "wygrana bez premii = nagroda poziomu")
	_check(loss["total"] > 0 and loss["total"] < win["total"] / 2, "przegrana: mniejsza nagroda za udział")
	_check(fals["total"] == 0, "falstart: bez nagrody")
	var full: Dictionary = RaceRewards.compute({"won": true, "level": 3, "perfect_start": true,
		"perfect_shifts": 9, "new_record": true})
	var capped: Dictionary = RaceRewards.compute({"won": true, "level": 3, "perfect_start": true,
		"perfect_shifts": 5, "new_record": true})
	_check(full["total"] > win["total"] and full["items"].size() == 4, "premie: start, zmiany, rekord")
	_check(full["total"] == capped["total"], "premia za zmiany biegów najwyżej za 5")
	var sum := 0
	for it in full["items"]:
		sum += int(it[1])
	_check(sum == full["total"], "suma pozycji nagrody")


func _test_records(gs: Node) -> void:
	gs.data = gs.default_data()
	_check(gs.data["progress"]["best_times"].is_empty(), "nowy zapis bez rekordów")
	_check(gs.best_time("hayate_epr") == INF, "brak rekordu = INF")
	_check(gs.submit_time("hayate_epr", 15.8123), "pierwszy czas zostaje rekordem")
	_check(not gs.submit_time("hayate_epr", 16.0), "wolniejszy czas nie jest rekordem")
	_check(gs.submit_time("hayate_epr", 15.5) and gs.best_time("hayate_epr") == 15.5, "szybszy czas: nowy rekord")
	_check(not gs.submit_time("hayate_epr", INF), "brak czasu (INF) nie jest rekordem")
	var old_save: Dictionary = gs._merge(gs.default_data(), {"progress": {"races": 3, "wins": 1, "rival_level": 2}})
	_check(old_save["progress"].has("best_times") and old_save["progress"]["races"] == 3,
		"stary zapis dostaje pole rekordów")
	_check(gs.rival_level() == 1, "poziom rywala w nowym zapisie")


# --- Logowanie i zapis w chmurze ----------------------------------------------

const TEST_CLOUD_META := "user://test_cloud.json"
const TEST_FIREBASE := '{"apiKey": "klucz", "authDomain": "rev-test.firebaseapp.com", "projectId": "rev-test", "appId": "1:2:web:3"}'


## Logika bez sieci: odcisk zapisu, decyzja, podsumowanie, dokument Firestore, konfiguracja.
func _test_cloud_sync() -> void:
	var gs_default := {"version": 3, "currencies": {"cash": 1500, "diamonds": 10, "crates": 1},
		"garage": {"owned": ["hayate_epr"], "current": "hayate_epr", "paint": {"hayate_epr": "czerwony"},
			"upgrades": {}, "dyno": {}},
		"progress": {"races": 0, "wins": 0, "rival_level": 1, "best_times": {}}}
	var h := CloudSync.payload_hash(gs_default)
	var round_trip: Dictionary = JSON.parse_string(JSON.stringify(gs_default, "\t"))
	_check(CloudSync.payload_hash(round_trip) == h, "chmura: odcisk taki sam po zapisie do JSON")
	var reordered := {"progress": gs_default["progress"], "garage": gs_default["garage"],
		"currencies": gs_default["currencies"], "version": 3.0}
	_check(CloudSync.payload_hash(reordered) == h, "chmura: odcisk nie zależy od kolejności kluczy i int/float")
	var other := gs_default.duplicate(true)
	other["currencies"]["cash"] = 1501
	_check(CloudSync.payload_hash(other) != h, "chmura: inna gotówka, inny odcisk")
	_check(CloudSync.is_fresh(gs_default), "chmura: nowa gra to świeży zapis")
	other["progress"]["races"] = 1
	_check(not CloudSync.is_fresh(other), "chmura: po wyścigu zapis nie jest świeży")

	# decide(lokalny, chmura, zsynchronizowany, lokalny świeży, chmura świeża)
	_check(CloudSync.decide("a", "", "", false, false) == CloudSync.UPLOAD, "decyzja: brak zapisu w chmurze → wyślij")
	_check(CloudSync.decide("a", "a", "", false, false) == CloudSync.SAME, "decyzja: te same → nic")
	_check(CloudSync.decide("a", "b", "a", false, false) == CloudSync.DOWNLOAD,
		"decyzja: tu bez zmian, chmura nowsza → pobierz")
	_check(CloudSync.decide("a", "b", "b", false, false) == CloudSync.UPLOAD,
		"decyzja: chmura bez zmian, tu nowy postęp → wyślij")
	_check(CloudSync.decide("a", "b", "", true, false) == CloudSync.DOWNLOAD,
		"decyzja: nowe urządzenie ze świeżą grą → pobierz")
	_check(CloudSync.decide("a", "b", "", false, true) == CloudSync.UPLOAD,
		"decyzja: w chmurze świeża gra → wyślij")
	_check(CloudSync.decide("a", "b", "", false, false) == CloudSync.ASK, "decyzja: dwa różne postępy → pytaj")
	_check(CloudSync.decide("a", "b", "c", false, false) == CloudSync.ASK,
		"decyzja: oba zmienione od synchronizacji → pytaj")

	var sum := CloudSync.summary({"currencies": {"cash": 1234567.0},
		"garage": {"owned": ["kessler_k140", "hayate_epr"]},
		"progress": {"races": 40.0, "wins": 22.0, "best_times": {"hayate_epr": 12.9014}}})
	var lines := CloudSync.summary_lines(sum)
	_check(lines[0] == "Gotówka: 1 234 567" and lines[1] == "Wyścigi: 40, wygrane: 22",
		"podsumowanie: gotówka i wyścigi (%s)" % [lines])
	_check(lines.size() == 4 and lines[2] == "%s: 12,901 s" % CarDB.display_name("hayate_epr")
		and lines[3] == "%s: bez czasu" % CarDB.display_name("kessler_k140"),
		"podsumowanie: auta w kolejności salonu z rekordami (%s)" % [lines])
	_check(CloudSync.group_digits(1000) == "1 000" and CloudSync.group_digits(999) == "999",
		"podsumowanie: odstępy w kwotach")

	var doc := CloudSync.to_document(gs_default, "0.1.0", "Web")
	_check(doc["fields"].keys() == Array(CloudSync.DOC_FIELDS), "dokument: tylko pola z reguł Firestore")
	doc["updateTime"] = "2026-12-12T13:03:05.123456Z"
	var back := CloudSync.from_document(JSON.parse_string(JSON.stringify(doc)))
	_check(back["hash"] == h and back["payload"] is Dictionary and back["update_time"] == doc["updateTime"]
		and back["platform"] == "Web", "dokument: obieg zapis → Firestore → zapis")
	var first := CloudSync.commit_body("rev-test", "u9", doc, "")
	var w: Dictionary = first["writes"][0]
	_check(w["update"]["name"] == "projects/rev-test/databases/(default)/documents/saves/u9"
		and w["update"]["fields"] == doc["fields"] and w["currentDocument"] == {"exists": false},
		"zapis (commit): pierwszy tylko, gdy dokumentu nie ma")
	_check(CloudSync.commit_body("rev-test", "u9", doc, "2026-12-12T13:03:05.123456Z")["writes"][0]["currentDocument"]
		== {"updateTime": "2026-12-12T13:03:05.123456Z"}, "zapis (commit): kolejny tylko na ostatnio widzianą wersję")
	_check(CloudSync.commit_update_time({"writeResults": [{"updateTime": "A"}], "commitTime": "B"}) == "A"
		and CloudSync.commit_update_time({"commitTime": "B"}) == "B" and CloudSync.commit_update_time(null) == "",
		"zapis (commit): czas nowej wersji z odpowiedzi")
	_check(CloudSync.from_document({"fields": {"data": {"stringValue": "{zepsute"}}})["hash"] == "",
		"dokument: uszkodzona treść = brak zapisu")
	_check(CloudSync.format_time("2026-12-12T13:03:05.123456Z", 60) == "12.12.2026, 14:03",
		"czas zapisu w strefie urządzenia")

	var cfg := CloudSync.parse_config(TEST_FIREBASE)
	_check(CloudSync.config_ready(cfg) and cfg["projectId"] == "rev-test", "konfiguracja z JSON")
	var repo_cfg := CloudSync.parse_config(FileAccess.get_file_as_string("res://config/firebase.json"))
	_check(repo_cfg.is_empty() or CloudSync.config_ready(repo_cfg),
		"config/firebase.json: pusty (logowanie wyłączone) albo kompletny")
	var snippet := 'const firebaseConfig = {\n  apiKey: "AIza-x",\n  authDomain: "gra.firebaseapp.com",\n' \
		+ '  projectId: "gra-123",\n  storageBucket: "gra.appspot.com",\n  appId: "1:2:web:3"\n};'
	var cfg2 := CloudSync.parse_config(snippet)
	_check(CloudSync.config_ready(cfg2) and cfg2["apiKey"] == "AIza-x" and not cfg2.has("storageBucket"),
		"konfiguracja wklejona z konsoli Firebase (JS)")
	_check(CloudSync.parse_config('{"apiKey": "", "authDomain": "", "projectId": "", "appId": ""}').is_empty(),
		"pusta konfiguracja = logowanie wyłączone")
	var claims := CloudSync.jwt_claims(FakeFirebase.token("uid-1", 1700000000))
	_check(claims.get("user_id") == "uid-1" and int(claims.get("auth_time", 0)) == 1700000000, "token: odczyt danych")
	_check(CloudSync.error_code('{"error": {"code": 400, "message": "CREDENTIAL_TOO_OLD_LOGIN_AGAIN"}}')
		== "CREDENTIAL_TOO_OLD_LOGIN_AGAIN", "kod błędu Identity Toolkit")
	_check(CloudSync.error_code('{"error": {"code": 400, "message": "precondition failed", "status": "FAILED_PRECONDITION"}}')
		== "FAILED_PRECONDITION", "kod błędu Firestore")
	_check(CloudSync.is_session_dead("TOKEN_EXPIRED") and not CloudSync.is_session_dead(""), "sesja do ponownego logowania")


## Czeka, aż CloudSave osiągnie jeden ze stanów (najwyżej ok. 3 s).
func _wait_cloud(cs: Node, wanted: Array, what: String) -> void:
	var t := Time.get_ticks_msec()
	while not (int(cs.status) in wanted and not cs._busy) and Time.get_ticks_msec() - t < 3000:
		await process_frame
	_check(int(cs.status) in wanted and not cs._busy, "%s (stan %s)" % [what, cs.Status.keys()[cs.status]])


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Audyt układu bez komunikatów nakładki CloudSave (dymek leży względem całego okna testów).
func _cloud_audit(cs: Node, area: Vector2) -> PackedStringArray:
	cs._toast_panel.visible = false
	var audit: GDScript = load("res://scripts/ui/layout_audit.gd")
	return audit.issues(root, Rect2(Vector2.ZERO, area))


func _cloud_doc_payload(fb: FakeFirebase, uid: String) -> Variant:
	if not fb.docs.has(uid):
		return null
	return JSON.parse_string(fb.docs[uid]["fields"]["data"]["stringValue"])


func _choice_dialog(cs: Node) -> Node:
	for c in cs.overlay().get_children():
		if c.has_method("is_save_choice") and not c._closing:
			return c
	return null


func _test_cloud(gs: Node) -> void:
	var cs: Node = root.get_node("CloudSave")
	var S: Dictionary = cs.Status
	var real_meta: String = cs.meta_path
	var fb := FakeFirebase.new()
	cs.meta_path = TEST_CLOUD_META
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CLOUD_META))
	cs.provider_override = ["google"]
	cs.transport = fb
	cs.upload_delay = 0.05
	cs.retry_delay = 0.2
	cs.load_config(TEST_FIREBASE)
	cs.reload_meta()
	_check(cs.status == S.GUEST and cs.is_available() and cs.should_offer(), "chmura: gość, logowanie dostępne")

	# Urządzenie A: gra z postępem, pierwsze logowanie → wysłanie do chmury.
	gs.data = gs.default_data()
	gs.data["currencies"]["cash"] = 5000
	gs.data["progress"]["races"] = 5
	gs.data["progress"]["wins"] = 3
	gs.save_game()
	fb.next_uid = "u1"
	cs.sign_in("google")
	await _wait_cloud(cs, [S.SYNCED], "logowanie → zapis w chmurze")
	var cloud: Variant = _cloud_doc_payload(fb, "u1")
	_check(cloud is Dictionary and CloudSync.payload_hash(cloud) == CloudSync.payload_hash(gs.cloud_payload()),
		"w chmurze ten sam postęp co na urządzeniu")
	_check(cloud is Dictionary and not cloud.has("settings"), "ustawienia nie trafiają do chmury")
	_check(cs.is_signed_in() and cs.account_email() == "u1@example.com" and cs.account_provider_name() == "Google",
		"zalogowany: e-mail i dostawca")
	_check(not cs.should_offer(), "po zalogowaniu bez propozycji po wygranej")
	var stored_keys: Array = fb.docs["u1"]["fields"].keys()
	stored_keys.sort()
	var allowed: Array = CloudSync.DOC_FIELDS.duplicate()
	allowed.sort()
	_check(stored_keys == allowed, "dokument ma tylko dozwolone pola (%s)" % [stored_keys])

	# Zapis po wyścigu / zakupie wysyła się sam.
	var eco: Node = root.get_node("Economy")
	eco.add(&"cash", 700)
	await process_frame
	_check(cs.status == S.PENDING, "nowy postęp czeka na wysłanie")
	await _wait_cloud(cs, [S.SYNCED], "wysłanie po zmianie gotówki")
	cloud = _cloud_doc_payload(fb, "u1")
	_check(cloud is Dictionary and int(cloud["currencies"]["cash"]) == 5700, "chmura ma nową gotówkę")
	var patches := fb.count("COMMIT")
	gs.set_setting("units", "mph")
	await _frames(10)
	await _wait_cloud(cs, [S.SYNCED], "zmiana ustawień")
	_check(fb.count("COMMIT") == patches, "zmiana ustawień nie wysyła zapisu")
	gs.set_setting("units", "kmh")

	# Wylogowanie: postęp zostaje na urządzeniu.
	await cs.sign_out()
	_check(cs.status == S.GUEST and not cs.is_signed_in() and int(gs.data["currencies"]["cash"]) == 5700,
		"wylogowanie: postęp zostaje")
	_check(not cs.should_offer(), "po wylogowaniu propozycja już się nie pokazuje")

	# Urządzenie B (nowa gra) → logowanie pobiera zapis z chmury bez pytania.
	gs.data = gs.default_data()
	gs.save_game()
	cs.sign_in("google")
	await _wait_cloud(cs, [S.SYNCED], "nowe urządzenie: pobranie z chmury")
	_check(int(gs.data["currencies"]["cash"]) == 5700 and int(gs.data["progress"]["races"]) == 5,
		"nowe urządzenie dostało postęp z chmury")
	_check(gs.get_setting("units") == "kmh", "ustawienia urządzenia zostają po pobraniu")
	var on_disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(gs.save_path))
	_check(on_disk is Dictionary and int(on_disk["currencies"]["cash"]) == 5700, "pobrany postęp zapisany na dysku")

	# Drugie urządzenie zmieniło chmurę, tu bez zmian → pobranie przy sprawdzeniu.
	fb.edit_cloud("u1", func(d: Dictionary) -> void: d["currencies"]["cash"] = 9100)
	cs._request_sync()
	await _wait_cloud(cs, [S.SYNCED], "zmiana z innego urządzenia")
	_check(int(gs.data["currencies"]["cash"]) == 9100, "pobrano postęp z innego urządzenia")

	# Oba zmienione → okno wyboru; „W CHMURZE” zostaje.
	fb.edit_cloud("u1", func(d: Dictionary) -> void:
		d["currencies"]["cash"] = 12000
		d["progress"]["races"] = 50)
	gs.data["progress"]["races"] = 6
	cs._upload_timer.stop()
	cs._dirty = false
	cs._request_sync()
	await _wait_cloud(cs, [S.CHOICE], "różne postępy → wybór")
	var dlg: Node = _choice_dialog(cs)
	_check(dlg != null, "okno wyboru na nakładce")
	_check(cs.choice["local"]["races"] == 6 and cs.choice["cloud"]["races"] == 50
		and cs.choice["cloud"]["cash"] == 12000 and str(cs.choice["cloud_time"]) != "",
		"okno wyboru: oba postępy i czas zapisu w chmurze")
	var patches_before := fb.count("COMMIT")
	eco.add(&"cash", 1)
	await _frames(10)
	_check(fb.count("COMMIT") == patches_before and cs.status == S.CHOICE, "w trakcie wyboru nic się nie wysyła")
	dlg._choose(false)
	await _wait_cloud(cs, [S.SYNCED], "wybór: zapis z chmury")
	_check(int(gs.data["progress"]["races"]) == 50 and int(gs.data["currencies"]["cash"]) == 12000,
		"zostaje postęp z chmury")
	_check(FileAccess.file_exists(cs.BACKUP_PATH), "kopia postępu z urządzenia przed pobraniem")
	_check(fb.count("COMMIT") == patches_before, "pobranie nie wysyła zapisu")

	# Jeszcze raz, tym razem zostaje postęp z urządzenia.
	fb.edit_cloud("u1", func(d: Dictionary) -> void: d["progress"]["races"] = 70)
	gs.data["progress"]["races"] = 51
	cs._request_sync()
	await _wait_cloud(cs, [S.CHOICE], "znowu różne postępy")
	cs.resolve_choice(true)
	await _wait_cloud(cs, [S.SYNCED], "wybór: zapis z urządzenia")
	cloud = _cloud_doc_payload(fb, "u1")
	_check(cloud is Dictionary and int(cloud["progress"]["races"]) == 51, "chmura ma postęp z urządzenia")
	var cloud_backup: Variant = JSON.parse_string(FileAccess.get_file_as_string(cs.CLOUD_BACKUP_PATH))
	_check(cloud_backup is Dictionary and int(cloud_backup["progress"]["races"]) == 70,
		"kopia zastąpionego zapisu z chmury")

	# Wysyłanie, gdy chmura zmieniła się w międzyczasie (warunek updateTime) → porównanie, wybór.
	fb.edit_cloud("u1", func(d: Dictionary) -> void: d["progress"]["races"] = 80)
	eco.add(&"cash", 5)
	await _wait_cloud(cs, [S.CHOICE], "konflikt przy wysyłaniu → wybór")
	_check(fb.count_status(400) + fb.count_status(409) > 0, "Firestore odrzucił nieaktualny zapis (warunek)")
	cs.resolve_choice(true)
	await _wait_cloud(cs, [S.SYNCED], "po wyborze")

	# Chmura ciągle odrzuca zapis (warunek wersji): kilka prób, potem przerwa zamiast pętli.
	fb.reject_commits = true
	var commits := fb.count("COMMIT")
	eco.add(&"cash", 3)
	await _wait_cloud(cs, [S.OFFLINE], "odrzucany zapis")
	_check(cs.status == S.OFFLINE and fb.count("COMMIT") - commits == cs.MAX_CONFLICTS,
		"odrzucany zapis: %d prób, potem przerwa (%d)" % [cs.MAX_CONFLICTS, fb.count("COMMIT") - commits])
	await _frames(5)
	_check(fb.count("COMMIT") - commits == cs.MAX_CONFLICTS, "odrzucany zapis: bez kolejnych prób przed przerwą")
	fb.reject_commits = false
	await _wait_cloud(cs, [S.SYNCED], "zapis po przerwie")
	_check(cs.status == S.SYNCED, "po przerwie zapis przechodzi")

	# Brak sieci: czeka i wysyła później.
	fb.offline = true
	eco.add(&"cash", 10)
	await _wait_cloud(cs, [S.OFFLINE], "brak sieci")
	var cash_now: int = eco.get_amount(&"cash")
	fb.offline = false
	await _wait_cloud(cs, [S.SYNCED], "sieć wróciła")
	cloud = _cloud_doc_payload(fb, "u1")
	_check(cloud is Dictionary and int(cloud["currencies"]["cash"]) == cash_now, "po powrocie sieci zapis w chmurze")

	# Usunięcie konta tuż po zalogowaniu.
	_check(cs.status_text().begins_with("Postęp zapisany w chmurze"), "tekst stanu po zapisie")
	await cs.delete_account()
	await _wait_cloud(cs, [S.GUEST], "usunięcie konta")
	_check(not fb.docs.has("u1") and not fb.users.values().has("u1"), "usunięte konto i dokument")
	_check(int(gs.data["currencies"]["cash"]) == cash_now, "po usunięciu konta postęp zostaje na urządzeniu")
	var meta_file: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEST_CLOUD_META))
	_check(meta_file is Dictionary and not meta_file.has("refresh_token"), "sesja usunięta z urządzenia")

	# Usunięcie po starym logowaniu: najpierw ponowne logowanie (to samo konto).
	fb.next_uid = "u2"
	fb.auth_age = 1000
	cs.sign_in("google")
	await _wait_cloud(cs, [S.SYNCED], "logowanie u2")
	cs.delete_account()
	await _wait_cloud(cs, [S.REAUTH], "stare logowanie → ponowne logowanie")
	_check(fb.docs.has("u2"), "przed ponownym logowaniem nic nie jest usuwane")
	eco.add(&"cash", 1)
	await _frames(3)
	_check(cs._upload_timer.is_stopped(), "w trakcie usuwania nic się nie wysyła")
	fb.auth_age = 0
	fb.next_uid = "u3"
	cs.sign_in("google")
	await _wait_cloud(cs, [S.REAUTH], "inne konto przy ponownym logowaniu")
	_check(cs.last_error.begins_with("To inne konto") and fb.docs.has("u2"), "inne konto: odmowa")
	fb.next_uid = "u2"
	cs.sign_in("google")
	await _wait_cloud(cs, [S.GUEST], "ponowne logowanie → usunięcie")
	_check(not fb.docs.has("u2") and not fb.users.values().has("u2"), "usunięte po ponownym logowaniu")

	# Sesja unieważniona (konto usunięte na stronie usuwania) → gość z komunikatem.
	fb.next_uid = "u4"
	cs.sign_in("google")
	await _wait_cloud(cs, [S.SYNCED], "logowanie u4")
	fb.users.clear()
	cs._id_token = ""
	cs._request_sync()
	await _wait_cloud(cs, [S.GUEST], "unieważniona sesja")
	_check(not cs.is_signed_in() and cs.last_error.begins_with("Sesja wygasła"), "unieważniona sesja: komunikat")

	# Błąd logowania (okno zablokowane) → gość z podpowiedzią.
	fb.fail_with = "auth/popup-blocked"
	cs.sign_in("google")
	await _wait_cloud(cs, [S.GUEST], "zablokowane okno")
	_check(cs.last_error.contains("jeszcze raz"), "zablokowane okno: podpowiedź")
	fb.fail_with = ""

	await _test_cloud_ui(gs, cs, fb)

	# Sprzątanie: prawdziwa sesja i konfiguracja.
	for c in cs.overlay().get_children():
		if c.has_method("is_save_choice"):
			c.queue_free()
	cs.transport = null
	cs.provider_override = null
	cs.upload_delay = cs.UPLOAD_DELAY
	cs.retry_delay = cs.RETRY_DELAY
	cs.meta_path = real_meta
	for path in [TEST_CLOUD_META, cs.BACKUP_PATH, cs.CLOUD_BACKUP_PATH]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	cs.load_config()
	cs.reload_meta()


## Okna konta, wyboru i propozycji: treść według stanu i układ na telefonie (360x190) i komputerze.
func _test_cloud_ui(gs: Node, cs: Node, fb: FakeFirebase) -> void:
	var S: Dictionary = cs.Status
	var dialog_script: GDScript = load("res://scripts/ui/account_dialog.gd")
	var choice_script: GDScript = load("res://scripts/ui/save_choice_dialog.gd")
	for area: Vector2 in [Vector2(360, 190), Vector2(480, 270)]:
		var host := Control.new()
		host.size = area
		root.add_child(host)
		var d: Control = dialog_script.open(host)
		await process_frame
		d.top_level = false
		d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await _frames(2)
		_check(d.button_texts() == PackedStringArray(["ZALOGUJ PRZEZ GOOGLE", "ZAMKNIJ", "PRYWATNOŚĆ"]),
			"okno konta (gość): %s" % [d.button_texts()])
		var issues := _cloud_audit(cs, area)
		_check(issues.is_empty(), "układ okna konta (gość) w %s: %s" % [area, issues])
		# Zalogowany.
		fb.next_uid = "u9"
		cs.sign_in("google")
		await _wait_cloud(cs, [S.SYNCED], "logowanie z okna konta")
		await _frames(2)
		_check(d.button_texts() == PackedStringArray(["WYLOGUJ", "USUŃ KONTO I DANE", "ZAMKNIJ"]),
			"okno konta (zalogowany): %s" % [d.button_texts()])
		issues = _cloud_audit(cs, area)
		_check(issues.is_empty(), "układ okna konta (zalogowany) w %s: %s" % [area, issues])
		# Ponowne logowanie przy usuwaniu.
		fb.auth_age = 1000
		cs._id_token = ""
		cs.delete_account()
		await _wait_cloud(cs, [S.REAUTH], "okno konta: ponowne logowanie")
		await _frames(2)
		_check(d.button_texts() == PackedStringArray(["ZALOGUJ PRZEZ GOOGLE", "ANULUJ"]),
			"okno konta (ponowne logowanie): %s" % [d.button_texts()])
		issues = _cloud_audit(cs, area)
		_check(issues.is_empty(), "układ okna ponownego logowania w %s: %s" % [area, issues])
		cs.cancel_delete()
		await _wait_cloud(cs, [S.SYNCED], "anulowane usuwanie")
		fb.auth_age = 0
		await cs.sign_out()
		host.queue_free()
		await process_frame

		# Okno wyboru zapisu z trzema autami.
		var local: Dictionary = gs.default_data()
		local["garage"]["owned"] = CarDB.ORDER.duplicate()
		local["progress"]["best_times"] = {"hayate_epr": 12.901, "kessler_k140": 11.224, "falke_r9rs": 9.871}
		local["currencies"]["cash"] = 1234567
		local["progress"]["races"] = 412
		local["progress"]["wins"] = 230
		var host2 := Control.new()
		host2.size = area
		root.add_child(host2)
		var ch: Control = choice_script.new()
		ch.setup({"local": CloudSync.summary(local), "cloud": CloudSync.summary(gs.default_data()),
			"local_time": "12.12.2026, 14:03", "cloud_time": "11.12.2026, 09:41"})
		host2.add_child(ch)
		await _frames(2)
		issues = _cloud_audit(cs, area)
		_check(issues.is_empty(), "układ okna wyboru w %s: %s" % [area, issues])
		host2.queue_free()
		await process_frame

	# Propozycja po pierwszej wygranej: raz, tylko gościowi.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CLOUD_META))
	cs.reload_meta()
	_check(cs.should_offer(), "propozycja dostępna dla gościa")
	var shown := 0
	for won in [false, true, true]:
		var res: Control = load("res://scenes/result/result_screen.tscn").instantiate()
		res.cloud_offer_delay = 0.05
		root.add_child(res)
		await process_frame
		res.show_result({"won": won, "rival_nick": "Rywal", "level": 3, "et": 15.2, "rival_et": 15.9,
			"reaction": 0.21, "sixty": 2.6, "speed_text": "150 km/h", "best": 15.0},
			{"total": 250, "items": [["Za udział (poziom 3)", 250]]})
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 400:
			await process_frame
		var offer: Node = null
		for c in res.get_children():
			if c.get_script() == dialog_script:
				offer = c
		if offer != null:
			shown += 1
			_check(won and offer.mode == "offer" and offer.button_texts()[0] == "ZALOGUJ PRZEZ GOOGLE"
				and offer.button_texts()[1] == "NIE TERAZ", "propozycja po wygranej: %s" % [offer.button_texts()])
			var issues := _cloud_audit(cs, root.get_visible_rect().size)
			_check(issues.is_empty(), "układ propozycji: %s" % [issues])
			_check(not cs.should_offer(), "propozycja oznaczona jako pokazana")
		res.queue_free()
		await process_frame
	_check(shown == 1, "propozycja tylko raz i tylko po wygranej (pokazana %d razy)" % shown)


## Atrapa Firebase (Authentication + Firestore REST) do testów CloudSave bez sieci. Pilnuje
## tego samego, co reguły Firestore (tylko własny dokument) i warunków zapisu (updateTime).
class FakeFirebase:
	extends RefCounted

	var docs := {}
	## refresh token → uid
	var users := {}
	var offline := false
	var next_uid := "u1"
	## Ile sekund temu było logowanie (auth_time w tokenie).
	var auth_age := 0
	var fail_with := ""
	## Każdy zapis odrzucony warunkiem wersji (np. chmura, która nie rozumie warunku).
	var reject_commits := false
	var calls: Array = []
	var _clock := 0

	static func token(uid: String, auth_time: int) -> String:
		var head := Marshalls.utf8_to_base64('{"alg":"none"}')
		var body := Marshalls.utf8_to_base64(JSON.stringify({"user_id": uid, "sub": uid, "auth_time": auth_time}))
		return "%s.%s.x" % [head.replace("=", "").replace("+", "-").replace("/", "_"),
			body.replace("=", "").replace("+", "-").replace("/", "_")]

	func _tok(uid: String) -> String:
		return token(uid, int(Time.get_unix_time_from_system()) - auth_age)

	func sign_in(_provider: String) -> Dictionary:
		await Engine.get_main_loop().process_frame
		if fail_with != "":
			return {"ok": false, "error": fail_with}
		users["rt-" + next_uid] = next_uid
		return {"ok": true, "idToken": _tok(next_uid), "refreshToken": "rt-" + next_uid, "uid": next_uid,
			"email": next_uid + "@example.com", "name": "Gracz", "provider": "google.com",
			"expiresAt": (Time.get_unix_time_from_system() + 3600.0) * 1000.0}

	func count(method: String) -> int:
		return calls.filter(func(c: Array) -> bool: return c[0] == method).size()

	func count_status(code: int) -> int:
		return calls.filter(func(c: Array) -> bool: return c[2] == code).size()

	## Zmiana zapisu w chmurze „z innego urządzenia”.
	func edit_cloud(uid: String, change: Callable) -> void:
		var d: Dictionary = JSON.parse_string(docs[uid]["fields"]["data"]["stringValue"])
		change.call(d)
		var doc := CloudSync.to_document(d, "0.1.0", "Android")
		_clock += 1
		doc["updateTime"] = "2026-12-12T10:00:%02d.%06dZ" % [_clock % 60, _clock]
		docs[uid] = doc

	func _reply(method: String, url: String, code: int, body: Variant) -> Dictionary:
		calls.append([method, url, code])
		return {"code": code, "body": JSON.stringify(body) if body != null else ""}

	func _err(method: String, url: String, code: int, msg: String, status := "") -> Dictionary:
		return _reply(method, url, code, {"error": {"code": code, "message": msg, "status": status}})

	func request(method: String, url: String, headers: PackedStringArray, body: String) -> Dictionary:
		await Engine.get_main_loop().process_frame
		if offline:
			calls.append([method, url, 0])
			return {"code": 0, "body": ""}
		var token_uid := ""
		for h in headers:
			if h.begins_with("Authorization: Bearer "):
				token_uid = str(CloudSync.jwt_claims(h.trim_prefix("Authorization: Bearer ")).get("user_id", ""))
		if "securetoken" in url:
			var rt := body.get_slice("refresh_token=", 1).uri_decode()
			if not users.has(rt):
				return _err(method, url, 400, "TOKEN_EXPIRED")
			return _reply(method, url, 200, {"id_token": _tok(users[rt]), "refresh_token": rt,
				"expires_in": "3600", "user_id": users[rt]})
		if "accounts:delete" in url:
			var claims := CloudSync.jwt_claims(str(JSON.parse_string(body)["idToken"]))
			if Time.get_unix_time_from_system() - int(claims.get("auth_time", 0)) > 300:
				return _err(method, url, 400, "CREDENTIAL_TOO_OLD_LOGIN_AGAIN")
			for rt in users.keys():
				if users[rt] == claims.get("user_id"):
					users.erase(rt)
			return _reply(method, url, 200, {})
		if url.ends_with("/documents:commit"):
			# Zapis z warunkiem (jak Firestore): tylko własny dokument, tylko znane pola.
			var write: Dictionary = JSON.parse_string(body)["writes"][0]
			var uid: String = str(write["update"]["name"]).get_slice("/documents/saves/", 1)
			if token_uid != uid:
				return _err("COMMIT", url, 403, "Missing or insufficient permissions.", "PERMISSION_DENIED")
			var pre: Dictionary = write.get("currentDocument", {})
			if pre.has("exists") and not bool(pre["exists"]) and docs.has(uid):
				return _err("COMMIT", url, 409, "exists", "ALREADY_EXISTS")
			if reject_commits or (pre.has("updateTime") and (not docs.has(uid) or docs[uid]["updateTime"] != pre["updateTime"])):
				return _err("COMMIT", url, 400, "precondition", "FAILED_PRECONDITION")
			var fields: Dictionary = write["update"]["fields"]
			for key in fields:
				if not key in CloudSync.DOC_FIELDS:
					return _err("COMMIT", url, 403, "field", "PERMISSION_DENIED")
			_clock += 1
			var t := "2026-12-12T10:00:%02d.%06dZ" % [_clock % 60, _clock]
			docs[uid] = {"fields": fields, "updateTime": t}
			return _reply("COMMIT", url, 200, {"writeResults": [{"updateTime": t}], "commitTime": t})
		if "/documents/saves/" in url:
			var uid := url.get_slice("/documents/saves/", 1).get_slice("?", 0)
			if token_uid != uid:
				return _err(method, url, 403, "Missing or insufficient permissions.", "PERMISSION_DENIED")
			match method:
				"GET":
					if not docs.has(uid):
						return _err(method, url, 404, "not found", "NOT_FOUND")
					return _reply(method, url, 200, docs[uid])
				"DELETE":
					docs.erase(uid)
					return _reply(method, url, 200, {})
		return _err(method, url, 404, "unknown")
