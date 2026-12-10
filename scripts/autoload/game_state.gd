extends Node
## Stan gry i zapis do pliku JSON w user://.
##
## Wszystkie dane trwałe trzymamy w jednym słowniku [member data]. Inne skrypty
## czytają/zmieniają go przez metody pomocnicze i wołają [method request_save].
## Zapis jest atomowy (najpierw plik tymczasowy, potem zamiana), a przy wczytaniu
## brakujące klucze uzupełniamy wartościami domyślnymi — dzięki temu starsze zapisy
## działają po aktualizacji gry.

signal loaded
signal progress_reset
signal setting_changed(key: String, value: Variant)

const SAVE_VERSION := 2
## Gotówka na start nowej gry (pierwsza część po 2–3 wygranych, patrz tools/balance_sim.gd).
const START_CASH := 0

## Zmiany identyfikatorów aut między wersjami zapisu (stary -> nowy).
## Wersja 2: nowe fikcyjne nazwy (Hayate Kei, Hayate R, Kagero RS, Raiden GT-S).
const RENAMED_CARS := {
	"mirai_kei": "hayate_kei",
	"kazu_s13r": "hayate_r",
	"raijin_rz": "kagero_rs",
	"torano_gt": "raiden_gts",
}

## Ścieżka pliku zapisu (zmienna, żeby testy mogły używać osobnego pliku).
var save_path := "user://save.json"

var data: Dictionary = {}

## Stan między ekranami, którego nie zapisujemy (np. garaż otwarty przyciskiem WYŚCIG).
var highlight_modes := false
## Dokąd wracają sklep części i hamownia (ścieżka sceny; pusta = menu główne).
var shop_back_scene := ""
var dyno_back_scene := ""
## Część zaznaczona w sklepie (żeby po powrocie z hamowni była ta sama).
var shop_selected_part := ""

var _save_pending := false


func _ready() -> void:
	load_game()


func default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"currencies": {"cash": START_CASH, "diamonds": 10, "crates": 1},
		"garage": {
			"owned": ["hayate_kei"],
			"current": "hayate_kei",
			"paint": {"hayate_kei": "czerwony"},
			# upgrades: {id_auta: {id_części: poziom}} (patrz PartsDB).
			"upgrades": {},
			# dyno: ulepszenia auta przy ostatnim pomiarze na hamowni (porównanie krzywych).
			"dyno": {},
		},
		# best_times: najlepszy czas 1/4 mili (od zielonego światła) dla każdego auta.
		"progress": {"races": 0, "wins": 0, "rival_level": 1, "best_times": {}},
		"settings": {"sound": true, "vibration": true, "units": "kmh"},
	}


# --- Zapis / odczyt ---------------------------------------------------------

func load_game() -> void:
	data = default_data()
	if FileAccess.file_exists(save_path):
		var f := FileAccess.open(save_path, FileAccess.READ)
		if f == null:
			push_warning("Nie można otworzyć zapisu: %s" % error_string(FileAccess.get_open_error()))
		else:
			var json := JSON.new()
			if json.parse(f.get_as_text()) == OK and json.data is Dictionary:
				data = _merge(default_data(), json.data)
				if int(json.data.get("version", 1)) < SAVE_VERSION:
					_migrate(data)
					request_save()
			else:
				push_warning("Plik zapisu jest uszkodzony (linia %d: %s) — start od nowa."
					% [json.get_error_line(), json.get_error_message()])
	loaded.emit()


func save_game() -> void:
	_save_pending = false
	data["version"] = SAVE_VERSION
	var tmp_path := save_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		push_error("Nie można zapisać gry: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	var err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(save_path))
	if err != OK:
		# Awaryjnie zapis bezpośredni (np. system plików bez atomowej zamiany).
		var f2 := FileAccess.open(save_path, FileAccess.WRITE)
		if f2:
			f2.store_string(JSON.stringify(data, "\t"))


## Zbiera wiele zmian z jednej klatki w jeden zapis.
func request_save() -> void:
	if not _save_pending:
		_save_pending = true
		_flush_save.call_deferred()


func _flush_save() -> void:
	# Jeśli w międzyczasie ktoś zapisał grę ręcznie, nie zapisujemy drugi raz.
	if _save_pending:
		save_game()


func reset_progress() -> void:
	data = default_data()
	save_game()
	progress_reset.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if _save_pending:
			save_game()


## Przenosi starszy zapis na bieżące identyfikatory aut (garaż, lakiery, ulepszenia, rekordy).
func _migrate(d: Dictionary) -> void:
	var garage: Dictionary = d["garage"]
	var owned: Array = []
	for car in garage["owned"]:
		var id := str(RENAMED_CARS.get(str(car), str(car)))
		if not id in owned:
			owned.append(id)
	garage["owned"] = owned
	garage["current"] = RENAMED_CARS.get(str(garage["current"]), str(garage["current"]))
	for branch: Dictionary in [garage["paint"], garage["upgrades"], garage["dyno"], d["progress"]["best_times"]]:
		for old_id in RENAMED_CARS:
			if branch.has(old_id):
				branch[RENAMED_CARS[old_id]] = branch[old_id]
				branch.erase(old_id)


## Rekurencyjnie uzupełnia brakujące klucze wartościami domyślnymi.
func _merge(defaults: Dictionary, loaded_data: Dictionary) -> Dictionary:
	var out := defaults.duplicate(true)
	for key in loaded_data:
		if out.has(key) and out[key] is Dictionary and loaded_data[key] is Dictionary:
			out[key] = _merge(out[key], loaded_data[key])
		else:
			out[key] = loaded_data[key]
	return out


# --- Ustawienia -------------------------------------------------------------

func get_setting(key: String, default_value: Variant = null) -> Variant:
	return data["settings"].get(key, default_value)


func set_setting(key: String, value: Variant) -> void:
	data["settings"][key] = value
	setting_changed.emit(key, value)
	request_save()


# --- Garaż (skrót do najczęściej używanych pól) -----------------------------

func current_car_id() -> String:
	return str(data["garage"]["current"])


func current_paint_id() -> String:
	var car := current_car_id()
	return str(data["garage"]["paint"].get(car, "czerwony"))


func set_current_paint(paint_id: String) -> void:
	data["garage"]["paint"][current_car_id()] = paint_id
	request_save()


func set_current_car(car_id: String) -> void:
	if car_id in data["garage"]["owned"]:
		data["garage"]["current"] = car_id
		request_save()


# --- Części (etap 5) ----------------------------------------------------------

## Ulepszenia auta {id_części: poziom} (kopia).
func upgrades_of(car_id: String) -> Dictionary:
	var all: Dictionary = data["garage"]["upgrades"]
	var out := {}
	if all.get(car_id) is Dictionary:
		for part in all[car_id]:
			out[str(part)] = int(all[car_id][part])
	return out


func set_part_level(car_id: String, part: String, lvl: int) -> void:
	var all: Dictionary = data["garage"]["upgrades"]
	if not all.get(car_id) is Dictionary:
		all[car_id] = {}
	all[car_id][part] = lvl
	request_save()


## Ulepszenia przy ostatnim pomiarze na hamowni; brak pomiaru = auto seryjne.
func dyno_snapshot(car_id: String) -> Dictionary:
	var snap: Variant = data["garage"]["dyno"].get(car_id)
	var out := {}
	if snap is Dictionary:
		for part in snap:
			out[str(part)] = int(snap[part])
	return out


func set_dyno_snapshot(car_id: String, upgrades: Dictionary) -> void:
	data["garage"]["dyno"][car_id] = upgrades.duplicate()
	request_save()


# --- Postęp -----------------------------------------------------------------

func rival_level() -> int:
	return maxi(1, int(data["progress"].get("rival_level", 1)))


## Najlepszy czas auta albo INF, jeśli jeszcze nie jechało.
func best_time(car_id: String) -> float:
	var times: Dictionary = data["progress"]["best_times"]
	return float(times[car_id]) if times.has(car_id) else INF


## Zapisuje czas, jeśli jest lepszy od rekordu. Zwraca true przy nowym rekordzie.
func submit_time(car_id: String, time: float) -> bool:
	if not is_finite(time) or time >= best_time(car_id):
		return false
	data["progress"]["best_times"][car_id] = snappedf(time, 0.001)
	request_save()
	return true
