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
	_check(gs.current_car_id() == "hayate_kei", "domyślne auto")

	# Uzupełnianie brakujących kluczy (stary zapis).
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string('{"currencies": {"cash": 42}}')
	f.close()
	gs.load_game()
	_check(int(gs.data["currencies"]["cash"]) == 42, "stary zapis: gotówka")
	_check(gs.data["currencies"].has("diamonds"), "stary zapis: uzupełnione diamenty")
	_check(gs.data["settings"].has("vibration"), "stary zapis: uzupełnione ustawienia")

	# Zapis w wersji 1 ze starymi identyfikatorami aut -> nowe nazwy.
	f = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1,
		"garage": {"owned": ["mirai_kei", "kazu_s13r", "raijin_rz", "torano_gt"], "current": "kazu_s13r",
			"paint": {"mirai_kei": "niebieski", "kazu_s13r": "zolty", "torano_gt": "bialy"},
			"upgrades": {"raijin_rz": {"turbo": 2}, "torano_gt": {"ecu": 1}}},
		"progress": {"races": 4, "best_times": {"mirai_kei": 15.9}}}))
	f.close()
	gs.load_game()
	var g: Dictionary = gs.data["garage"]
	_check(g["owned"] == ["hayate_kei", "hayate_r", "kagero_rs", "raiden_gts"], "migracja: posiadane auta")
	_check(gs.current_car_id() == "hayate_r", "migracja: bieżące auto")
	_check(g["paint"] == {"hayate_kei": "niebieski", "hayate_r": "zolty", "kagero_rs": "czerwony",
		"raiden_gts": "bialy"}, "migracja: lakiery (stary wybór zostaje, brakujący domyślny)")
	_check(g["upgrades"].keys() == ["kagero_rs", "raiden_gts"] and int(g["upgrades"]["kagero_rs"]["turbo"]) == 2
		and int(g["upgrades"]["raiden_gts"]["ecu"]) == 1, "migracja: ulepszenia")
	_check(gs.best_time("hayate_kei") == 15.9 and int(gs.data["progress"]["races"]) == 4, "migracja: rekordy i postęp")
	gs.save_game()
	_check(int(JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))["version"]) == 2,
		"migracja: zapis w nowej wersji")
	for model_id in ["hayate_kei", "hayate_r", "kagero_rs", "raiden_gts"]:
		_check(CarDB.has_model(model_id), "dane auta: %s" % model_id)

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
	_check(meta["models"].size() == 4, "4 modele aut")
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
	await _test_race_flow(gs)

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
	_check(gs.buy_car("hayate_r", "niebieski") and gs.buy_car("raiden_gts", "zolty"), "zapis: zakup aut")
	gs.set_current_car("hayate_r")
	gs.set_paint("hayate_kei", "zielony")
	gs.set_part_level("hayate_kei", "turbo", 5)
	gs.set_part_level("hayate_r", "opony", 3)
	gs.set_part_level("raiden_gts", "ecu", 1)
	gs.set_dyno_snapshot("hayate_r", {"opony": 2})
	gs.submit_time("hayate_kei", 13.512)
	gs.submit_time("hayate_r", 12.345)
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
	_check(gs.owned_cars() == ["hayate_kei", "hayate_r", "raiden_gts"], "odczyt: auta (%s)" % [gs.owned_cars()])
	_check(gs.current_car_id() == "hayate_r", "odczyt: aktywne auto")
	_check(gs.paint_of("hayate_kei") == "zielony" and gs.paint_of("hayate_r") == "niebieski"
		and gs.paint_of("raiden_gts") == "zolty", "odczyt: lakier każdego auta")
	_check(gs.upgrades_of("hayate_kei") == {"turbo": 5} and gs.upgrades_of("hayate_r") == {"opony": 3}
		and gs.upgrades_of("raiden_gts") == {"ecu": 1}, "odczyt: części każdego auta")
	_check(gs.dyno_snapshot("hayate_r") == {"opony": 2}, "odczyt: pomiar hamowni")
	_check(gs.best_time("hayate_kei") == 13.512 and gs.best_time("hayate_r") == 12.345
		and gs.best_time("raiden_gts") == INF, "odczyt: rekordy każdego auta")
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

	# Zapis z etapu 5 (wersja 2): tylko Kei, części, hamownia, rekord, poziom rywala.
	_write_test_save(JSON.stringify({"version": 2,
		"currencies": {"cash": 12345, "diamonds": 10, "crates": 1},
		"garage": {"owned": ["hayate_kei"], "current": "hayate_kei", "paint": {"hayate_kei": "czarny"},
			"upgrades": {"hayate_kei": {"turbo": 3, "opony": 1}}, "dyno": {"hayate_kei": {"turbo": 2}}},
		"progress": {"races": 30, "wins": 14, "rival_level": 15, "best_times": {"hayate_kei": 14.2}},
		"settings": {"sound": true, "vibration": false, "units": "kmh"}}))
	gs.load_game()
	_check(gs.owned_cars() == ["hayate_kei"] and gs.paint_of("hayate_kei") == "czarny"
		and gs.upgrades_of("hayate_kei") == {"turbo": 3, "opony": 1} and gs.dyno_snapshot("hayate_kei") == {"turbo": 2},
		"zapis z etapu 5: garaż")
	_check(eco.get_amount(&"cash") == 12345 and gs.rival_level() == 15 and gs.best_time("hayate_kei") == 14.2
		and gs.get_setting("vibration") == false, "zapis z etapu 5: gotówka, postęp, ustawienia")

	# Zapis z błędnymi wartościami (ręczna edycja, inna wersja gry): poprawiany, bez awarii.
	_write_test_save(JSON.stringify({"version": 2,
		"currencies": {"cash": -500, "diamonds": "dużo", "crates": 2.7},
		"garage": {"owned": ["nieznane_auto", "hayate_r", "hayate_r", 7], "current": "nieznane_auto",
			"paint": {"hayate_r": "różowy"}, "upgrades": {"hayate_r": {"turbo": 9, "nitro": 2, "ecu": -1},
			"kagero_rs": {"turbo": 1}}, "dyno": []},
		"progress": {"races": "x", "wins": 5, "rival_level": 99999, "best_times": {"hayate_r": -3, "x": 12}},
		"settings": {"sound": "tak", "units": "węzły"}, "z_nowszej_wersji": {"a": 1}}))
	gs.load_game()
	_check(gs.owned_cars() == ["hayate_r"] and gs.current_car_id() == "hayate_r", "błędny zapis: znane auta")
	_check(gs.paint_of("hayate_r") == "czerwony", "błędny zapis: nieznany lakier -> domyślny")
	_check(gs.upgrades_of("hayate_r") == {"turbo": 5} and not gs.data["garage"]["upgrades"].has("kagero_rs"),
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
	gs.buy_car("hayate_r")
	gs.set_part_level("hayate_r", "turbo", 2)
	gs.submit_time("hayate_r", 12.5)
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
	_check(gs.owned_cars() == ["hayate_kei"] and gs.upgrades_of("hayate_r").is_empty()
		and eco.get_amount(&"cash") == int(gs.START_CASH) and gs.rival_level() == 1
		and gs.best_time("hayate_r") == INF, "reset: auta, części, gotówka, rywal, rekordy")
	_check(gs.get_setting("units") == "mph", "reset: ustawienia zostają")
	_check(not FileAccess.file_exists(TEST_SAVE + ".bak"), "reset: bez kopii zapasowej")
	gs.load_game()
	_check(gs.owned_cars() == ["hayate_kei"] and gs.get_setting("units") == "mph", "reset: zapisany na dysku")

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
	_check(CarDB.ORDER == RivalDriver.MODELS and CarDB.price("hayate_kei") == 0, "salon: kolejność aut, Kei za darmo")
	for i in range(1, CarDB.ORDER.size()):
		var prev: String = CarDB.ORDER[i - 1]
		var car: String = CarDB.ORDER[i]
		var ratio := float(CarDB.price(car)) / PartsDB.full_tune_price(prev)
		_check(ratio > 0.8 and ratio <= 1.0, "cena %s = %.2f pełnego tuningu %s" % [car, ratio, prev])
		_check(CarDB.next_model(prev) == car, "następne auto po %s" % prev)
	_check(CarDB.price("hayate_r") >= 60000 and CarDB.price("hayate_r") <= 75000, "Hayate R: 60–75 tys.")
	_check(CarDB.next_model("raiden_gts") == "", "Raiden GT-S: ostatnie auto")
	var upg := {"turbo": 2, "opony": 1}
	var parts: int = PartsDB.price("hayate_r", "turbo", 1) + PartsDB.price("hayate_r", "turbo", 2) \
		+ PartsDB.price("hayate_r", "opony", 1)
	_check(CarDB.parts_value("hayate_r", upg) == parts, "wartość części auta")
	_check(CarDB.sell_value("hayate_r", upg) == roundi((CarDB.price("hayate_r") + parts) * 0.05) * 10,
		"sprzedaż: 50% ceny auta + 50% części")
	_check(CarDB.sell_value("hayate_kei", {}) == 0, "seryjne Kei nic nie jest warte")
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
	_check(not gs.buy_car("hayate_r"), "zakup: brak gotówki")
	_check(gs.owned_cars() == ["hayate_kei"], "zakup: bez gotówki nic się nie zmienia")
	_check(not gs.can_sell("hayate_kei") and gs.sell_car("hayate_kei") == -1, "nie da się sprzedać ostatniego auta")
	eco.add(&"cash", CarDB.price("hayate_r") + 1000)
	var changes := [0]
	var on_change := func() -> void: changes[0] += 1
	gs.garage_changed.connect(on_change)
	_check(gs.buy_car("hayate_r", "zolty"), "zakup Hayate R")
	_check(eco.get_amount(&"cash") == 1000 and gs.current_car_id() == "hayate_r" and gs.paint_of("hayate_r") == "zolty"
		and gs.upgrades_of("hayate_r").is_empty(), "zakup: gotówka, aktywne auto, lakier, bez części")
	_check(not gs.buy_car("hayate_r"), "zakup: drugi raz to samo auto")
	_check(changes[0] == 1, "zakup: sygnał zmiany garażu")
	gs.garage_changed.disconnect(on_change)
	gs.set_part_level("hayate_kei", "turbo", 3)
	gs.submit_time("hayate_kei", 14.0)
	gs.set_current_car("hayate_kei")
	var value := CarDB.sell_value("hayate_kei", {"turbo": 3})
	_check(gs.sell_car("hayate_kei") == value and eco.get_amount(&"cash") == 1000 + value, "sprzedaż Kei z częściami")
	_check(gs.owned_cars() == ["hayate_r"] and gs.current_car_id() == "hayate_r", "po sprzedaży: aktywne pozostałe auto")
	_check(not gs.data["garage"]["upgrades"].has("hayate_kei") and gs.best_time("hayate_kei") == 14.0,
		"po sprzedaży: części przepadają, rekord zostaje")
	_check(not gs.can_sell("hayate_r"), "ostatnie auto nie na sprzedaż")
	gs.advance_rival_level(gs.max_rival_level())
	_check(gs.rival_level() == gs.max_rival_level(), "poziom rywala najwyżej ostatni z tabeli")

	# Ekran salonu.
	gs.data = gs.default_data()
	var dealer: Node = load("res://scenes/dealer/dealer.tscn").instantiate()
	root.add_child(dealer)
	await process_frame
	_check(dealer._selected == "hayate_r", "salon: na start pierwsze auto do kupienia")
	_check(dealer._action.disabled and dealer._action.text.begins_with("BRAKUJE"), "salon: brak gotówki")
	eco.add(&"cash", CarDB.price("hayate_r"))
	_check(not dealer._action.disabled and dealer._action.text == "KUP", "salon: przycisk KUP")
	dealer._set_paint("bialy")
	_check(dealer._city.car.model_id == "hayate_r" and dealer._city.car.paint_id == "bialy", "salon: podgląd auta i lakieru")
	dealer._on_action()
	await process_frame
	var dialog: Node = _open_dialog(dealer)
	_check(dialog != null and not gs.owns("hayate_r"), "salon: zakup czeka na potwierdzenie")
	dialog._confirm()
	_check(gs.owns("hayate_r") and gs.current_car_id() == "hayate_r" and gs.paint_of("hayate_r") == "bialy",
		"salon: kupione auto aktywne, w wybranym lakierze")
	_check(dealer._action.disabled and dealer._action.text == "AKTYWNE", "salon: przycisk AKTYWNE")
	dealer._select("hayate_kei")
	_check(dealer._action.text == "WYBIERZ" and dealer._sell.visible, "salon: posiadane auto do wyboru i sprzedaży")
	dealer._on_sell()
	await process_frame
	dialog = _open_dialog(dealer)
	dialog._confirm()
	_check(not gs.owns("hayate_kei") and gs.owned_cars() == ["hayate_r"], "salon: sprzedaż po potwierdzeniu")
	dealer._select("hayate_r")
	dealer._on_sell()
	await process_frame
	_check(_open_dialog(dealer) == null and gs.owns("hayate_r"), "salon: ostatniego auta nie sprzedaje")
	dealer.queue_free()
	await process_frame

	# Garaż: strzałki zmieniają aktywne auto, każde ma swój lakier.
	gs.data = gs.default_data()
	eco.add(&"cash", CarDB.price("hayate_r") + CarDB.price("kagero_rs"))
	gs.buy_car("hayate_r", "niebieski")
	gs.buy_car("kagero_rs", "zielony")
	gs.set_current_car("hayate_kei")
	var garage: Node = load("res://scenes/garage/garage.tscn").instantiate()
	root.add_child(garage)
	await process_frame
	_check(garage._prev.visible and garage._count.text == "1/3", "garaż: strzałki i licznik aut")
	garage.switch_car(1)
	_check(gs.current_car_id() == "hayate_r" and garage._name.text == "HAYATE R"
		and garage._city.car.paint_id == "niebieski", "garaż: następne auto z własnym lakierem")
	garage.switch_car(-1)
	garage.switch_car(-1)
	_check(gs.current_car_id() == "kagero_rs" and garage._count.text == "3/3", "garaż: strzałka w lewo zawija")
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
		if car.gear < car.gear_count() and car.rpm >= car.optimal_shift_rpm(car.gear):
			car.shift_up()
		car.step(1.0 / 60.0)
		t += 1.0 / 60.0
		if sixty == 0.0 and car.distance >= 18.3:
			sixty = t
	return {"et": t, "sixty": sixty, "speed": car.speed}


func _test_physics() -> void:
	var ets := {}
	for model in ["hayate_kei", "hayate_r", "kagero_rs", "raiden_gts"]:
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
	_check(ets["hayate_kei"] > 14.5 and ets["hayate_kei"] < 17.5, "Hayate Kei: czas 1/4 mili %.2f" % ets["hayate_kei"])
	_check(ets["raiden_gts"] > 10.5 and ets["raiden_gts"] < 12.8, "Raiden GT-S: czas 1/4 mili %.2f" % ets["raiden_gts"])
	_check(ets["hayate_kei"] > ets["hayate_r"] and ets["hayate_r"] > ets["kagero_rs"]
		and ets["kagero_rs"] > ets["raiden_gts"], "kolejność aut od najwolniejszego")

	var car := CarPhysics.new(CarDB.build_spec("hayate_kei"))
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
	_check(p1["model"] == "hayate_kei" and p1["points"] == 0, "rywal poz. 1: seryjne Hayate Kei")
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
	dash.position = Vector2(0, 198)
	dash.size = Vector2(480, 72)
	await process_frame
	for pad in Dashboard.PAD_NAMES:
		var r: Control = dash.pads[pad]
		_check(dash.pad_at(r.get_global_rect().get_center()) == pad, "dotyk trafia w: %s" % pad)
	_check(dash.pad_at(dash.tacho.get_global_rect().get_center()) == "", "obrotomierz nie jest przyciskiem")
	_check(dash.pad_at(Vector2(470, 160)) == "gas", "gaz: obszar dotyku nad deską")
	_check(dash.pad_at(Vector2(170, 150)) == "up", "łopatka +: obszar dotyku nad deską")
	dash.queue_free()


# --- Przebieg wyścigu (sterowanie jak gracz) ---------------------------------

func _race_step(race: Node, n: int = 1) -> void:
	for i in n:
		race._physics_process(1.0 / 60.0)


func _start_race(gs: Node) -> Node:
	gs.data = gs.default_data()
	var race: Node = load("res://scenes/race/race.tscn").instantiate()
	root.add_child(race)
	await process_frame
	return race


func _release_all() -> void:
	for a in ["race_gas", "race_brake", "race_clutch"]:
		Input.action_release(a)


func _test_race_flow(gs: Node) -> void:
	# Falstart: sprzęgło puszczone przy żółtym świetle.
	var race: Node = await _start_race(gs)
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
	_check(screen._hint_title.text.contains("Hayate R") and screen._hint_detail.text.contains("brakuje")
		and screen._hint_button.text == "SALON", "podpowiedź po pełnym tuningu: następne auto z salonu")
	gs.data["garage"]["current"] = "raiden_gts"
	gs.data["garage"]["owned"].append("raiden_gts")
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
			prices_ok = prices_ok and PartsDB.price("hayate_kei", part, lvl) > PartsDB.price("hayate_kei", part, lvl - 1)
		prices_ok = prices_ok and PartsDB.price("raiden_gts", part, 1) > PartsDB.price("hayate_kei", part, 1)
	_check(prices_ok, "ceny rosną z poziomem i klasą auta")
	_check(PartsDB.price("hayate_kei", "turbo", 6) == 0 and PartsDB.price("hayate_kei", "turbo", 0) == 0,
		"brak ceny poza poziomami 1–5")

	# Efekty części.
	var base := CarDB.build_spec("hayate_kei")
	_check(CarDB.build_spec("hayate_kei", {}) == base and PartsDB.apply(base, {}) == base, "bez części: dane seryjne")
	var turbo := CarDB.build_spec("hayate_kei", {"turbo": 5})
	_check(CarDB.torque_at(turbo, 5000.0) > CarDB.torque_at(base, 5000.0) * 1.2
		and CarDB.torque_at(turbo, 1200.0) < CarDB.torque_at(base, 1200.0) * 1.05, "turbo: moment od średnich obrotów")
	var ecu := CarDB.build_spec("hayate_kei", {"ecu": 3})
	_check(float(ecu["limiter_rpm"]) > float(base["limiter_rpm"]), "ECU: wyższe odcięcie")
	_check(float(CarDB.build_spec("hayate_kei", {"opony": 2})["grip"]) > float(base["grip"]), "opony: przyczepność")
	_check(float(CarDB.build_spec("hayate_kei", {"masa": 2})["mass"]) < float(base["mass"]), "redukcja masy")
	var box := CarDB.build_spec("hayate_kei", {"skrzynia": 2})
	_check(float(box["shift_time"]) < float(base["shift_time"]), "skrzynia: krótsza zmiana biegu")
	_check(str(PartsDB.effect_text("hayate_kei", "turbo")).contains("%"), "opis efektu części")

	# Każda część przyspiesza auto, a pełny tuning zostaje wolniejszy od seryjnego auta wyższej klasy.
	var t0 := CarPhysics.ideal_run(base).x
	for part in PartsDB.PARTS:
		var t := CarPhysics.ideal_run(CarDB.build_spec("hayate_kei", {part: 3})).x
		_check(t < t0 - 0.02, "%s 3: szybciej (%.2f -> %.2f s)" % [part, t0, t])
	var full := {}
	for part in PartsDB.PARTS:
		full[part] = PartsDB.MAX_LEVEL
	var t_full := CarPhysics.ideal_run(CarDB.build_spec("hayate_kei", full)).x
	var t_next := CarPhysics.ideal_run(CarDB.build_spec("hayate_r")).x
	_check(t_full < t0 - 1.5 and t_full > t_next, "pełny tuning Kei %.2f s: szybciej, ale wolniej od Hayate R (%.2f s)"
		% [t_full, t_next])

	# Podpowiedź na start i założenia balansu (szczegóły: tools/balance_sim.gd).
	var rec := PartsDB.recommend("hayate_kei", {})
	_check(rec.get("part", "") == "turbo" and float(rec["gain"]) > 0.1, "podpowiedź na start: turbo (%s)" % rec)
	var cheapest := 1000000
	for part in PartsDB.PARTS:
		cheapest = mini(cheapest, PartsDB.price("hayate_kei", part, 1))
	var one_win := RaceRewards.win_reward(1) * 1.5   # z premiami za start, zmiany i rekord
	var three_wins := RaceRewards.win_reward(1) + RaceRewards.win_reward(2) + RaceRewards.win_reward(3)
	_check(cheapest > one_win and int(rec["price"]) <= three_wins * 1.3,
		"pierwsza część po 2–3 wygranych (najtańsza %d, polecana %d)" % [cheapest, rec["price"]])
	_check(PartsDB.full_tune_price("hayate_kei") > 50000 and PartsDB.full_tune_price("hayate_kei") < 100000,
		"pełny tuning Kei: %d" % PartsDB.full_tune_price("hayate_kei"))
	_check(PartsDB.spread(9) == {"turbo": 2, "wtrysk": 2, "ecu": 1, "wydech": 1, "opony": 1, "skrzynia": 1, "masa": 1},
		"punkty ulepszeń rywala rozdane po kolei")

	# Zapis ulepszeń i pomiaru hamowni.
	gs.data = gs.default_data()
	_check(gs.upgrades_of("hayate_kei").is_empty() and gs.dyno_snapshot("hayate_kei").is_empty(), "nowa gra: bez części")
	gs.set_part_level("hayate_kei", "turbo", 2)
	gs.set_dyno_snapshot("hayate_kei", {"turbo": 1})
	gs.save_game()
	gs.load_game()
	_check(gs.upgrades_of("hayate_kei") == {"turbo": 2}, "ulepszenia po odczycie")
	_check(gs.dyno_snapshot("hayate_kei") == {"turbo": 1}, "pomiar hamowni po odczycie")

	# Hamownia: pomiar porównuje z poprzednim i zapisuje nowy punkt odniesienia.
	var dyno: Node = load("res://scenes/dyno/dyno.tscn").instantiate()
	root.add_child(dyno)
	await process_frame
	_check(dyno._changed and not dyno._old_spec.is_empty(), "hamownia: jest zmiana od poprzedniego pomiaru")
	dyno._finish_run()
	_check(dyno._power_delta.text.begins_with("+") and dyno._power_delta.text.ends_with("KM"),
		"hamownia: przyrost mocy (%s)" % dyno._power_delta.text)
	_check(gs.dyno_snapshot("hayate_kei") == {"turbo": 2}, "hamownia: nowy pomiar zapisany")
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
	_check(gs.best_time("hayate_kei") == INF, "brak rekordu = INF")
	_check(gs.submit_time("hayate_kei", 15.8123), "pierwszy czas zostaje rekordem")
	_check(not gs.submit_time("hayate_kei", 16.0), "wolniejszy czas nie jest rekordem")
	_check(gs.submit_time("hayate_kei", 15.5) and gs.best_time("hayate_kei") == 15.5, "szybszy czas: nowy rekord")
	_check(not gs.submit_time("hayate_kei", INF), "brak czasu (INF) nie jest rekordem")
	var old_save: Dictionary = gs._merge(gs.default_data(), {"progress": {"races": 3, "wins": 1, "rival_level": 2}})
	_check(old_save["progress"].has("best_times") and old_save["progress"]["races"] == 3,
		"stary zapis dostaje pole rekordów")
	_check(gs.rival_level() == 1, "poziom rywala w nowym zapisie")
