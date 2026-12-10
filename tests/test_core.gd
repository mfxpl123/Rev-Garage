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
	_check(gs.current_car_id() == "mirai_kei", "domyślne auto")

	# Uzupełnianie brakujących kluczy (stary zapis).
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string('{"currencies": {"cash": 42}}')
	f.close()
	gs.load_game()
	_check(int(gs.data["currencies"]["cash"]) == 42, "stary zapis: gotówka")
	_check(gs.data["currencies"].has("diamonds"), "stary zapis: uzupełnione diamenty")
	_check(gs.data["settings"].has("vibration"), "stary zapis: uzupełnione ustawienia")

	# Uszkodzony plik -> wartości domyślne.
	f = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("{to nie jest json")
	f.close()
	gs.load_game()
	_check(int(gs.data["currencies"]["cash"]) == 5000, "uszkodzony zapis -> domyślne")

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

	# Sprzątanie.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	gs.save_path = real_path
	gs.data = real_data

	print("Testy: %d OK, %d błędów" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
