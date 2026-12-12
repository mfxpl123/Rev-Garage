extends Node
## Stan gry i zapis do pliku JSON w user://.
##
## Wszystkie dane trwałe trzymamy w jednym słowniku [member data]. Inne skrypty
## czytają/zmieniają go przez metody pomocnicze i wołają [method request_save].
## Zapis jest atomowy (najpierw plik tymczasowy, potem zamiana); poprzedni zapis zostaje
## jako kopia zapasowa (save.json.bak), z której gra wczytuje stan, gdy główny plik jest
## uszkodzony. Przy wczytaniu: brakujące klucze uzupełniamy wartościami domyślnymi,
## starsze wersje przenosimy na bieżące identyfikatory ([method _migrate]), a na koniec
## [method _sanitize] poprawia typy i wartości spoza zakresu — dzięki temu zapisy
## działają po aktualizacji gry.

signal loaded
signal progress_reset
signal setting_changed(key: String, value: Variant)
## Zmiana aut w garażu: zakup, sprzedaż, wybór aktywnego auta.
signal garage_changed
## Zapis trafił na dysk (po wyścigu, zakupie, zmianie ustawień…). Słucha go CloudSave.
signal saved
## Postęp podmieniony w całości (zapis z chmury, [method adopt_payload]).
signal progress_replaced

const SAVE_VERSION := 3
## Gotówka na start nowej gry (pierwsza część po 2–3 wygranych, patrz tools/balance_sim.gd).
const START_CASH := 0

## Wersja 2: zmiana identyfikatorów aut (stary id -> nowy id).
const RENAMED_CARS := {
	"mirai_kei": "hayate_kei",
	"kazu_s13r": "hayate_r",
	"raijin_rz": "kagero_rs",
	"torano_gt": "raiden_gts",
}

## Wersja 3: wszystkie auta wymienione na nowe (lista w CarDB.ORDER, nazwy w config/cars.json).
## Stare auto startowe zamienia się na nowe auto startowe razem z częściami, a za pozostałe
## stare auta gracz dostaje gotówkę: cenę auta i zainstalowanych części według cen z wersji 2
## (zamrożone tutaj, żeby zmiany cen w grze nie zmieniały zwrotu).
const V2_STARTER := "hayate_kei"
const V2_CAR_PRICES := {"hayate_kei": 0, "hayate_r": 65000, "kagero_rs": 155000, "raiden_gts": 260000}
const V2_PART_CLASS := {"hayate_kei": 1.0, "hayate_r": 2.4, "kagero_rs": 4.0, "raiden_gts": 6.0}
const V2_PART_BASE := {"turbo": 1500, "wtrysk": 1200, "ecu": 1300, "wydech": 1200, "opony": 1100,
	"skrzynia": 1100, "masa": 1200}
const V2_LEVEL_MULT: Array[float] = [1.0, 1.35, 1.7, 2.1, 2.5]
## O ile gracz jeździ wolniej od idealnego kierowcy (reakcja, start, zmiany biegów) — do
## dobrania poziomu rywala po wymianie aut.
const PLAYER_TIME_MARGIN := 0.4

## Ustawienia i ich dozwolone wartości (inne wartości z zapisu wracają do domyślnych).
const UNITS: Array[String] = ["kmh", "mph"]
const DEFAULT_PAINT := "czerwony"

## Ścieżka pliku zapisu (zmienna, żeby testy mogły używać osobnego pliku).
var save_path := "user://save.json"

var data: Dictionary = {}

## Stan między ekranami, którego nie zapisujemy (np. garaż otwarty przyciskiem WYŚCIG).
var highlight_modes := false
## Dokąd wracają sklep części i hamownia (ścieżka sceny; pusta = menu główne).
var shop_back_scene := ""
var dyno_back_scene := ""
## Dokąd wraca salon (pusta = menu główne).
var dealer_back_scene := ""
## Część zaznaczona w sklepie (żeby po powrocie z hamowni była ta sama).
var shop_selected_part := ""
## Zwrot za stare auta przy wczytaniu zapisu sprzed wymiany aut (-1 = nie było wymiany);
## menu główne pokazuje komunikat i zeruje tę wartość.
var cars_replaced_refund := -1

var _save_pending := false


func _ready() -> void:
	load_game()


func default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"currencies": {"cash": START_CASH, "diamonds": 10, "crates": 1},
		"garage": {
			"owned": [CarDB.STARTER],
			"current": CarDB.STARTER,
			"paint": {CarDB.STARTER: DEFAULT_PAINT},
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
	var loaded_data: Variant = _read_save(save_path)
	if loaded_data == null and FileAccess.file_exists(backup_path()):
		loaded_data = _read_save(backup_path())
		if loaded_data != null:
			push_warning("Wczytano kopię zapasową zapisu.")
			request_save()
	if loaded_data is Dictionary:
		data = _adopt(loaded_data)
	loaded.emit()


## Słownik z pliku albo z chmury → pełne, poprawne dane gry: brakujące klucze, przeniesienie
## starszej wersji, poprawki wartości.
func _adopt(loaded_data: Dictionary) -> Dictionary:
	var version := int(_num(loaded_data.get("version", 1), 1))
	var d := _merge(default_data(), loaded_data)
	if version < SAVE_VERSION:
		_migrate(d, version)
		request_save()
	# Zapis z nowszej wersji gry (np. po cofnięciu aktualizacji) zachowuje swój numer,
	# żeby nowsza wersja nie przenosiła danych drugi raz.
	d["version"] = maxi(version, SAVE_VERSION)
	_sanitize(d)
	return d


# --- Zapis w chmurze (CloudSave) ---------------------------------------------

## Postęp do zapisu w chmurze: wszystko oprócz ustawień (dźwięk, wibracje i jednostki zostają
## na urządzeniu). Kopia.
func cloud_payload() -> Dictionary:
	var out := data.duplicate(true)
	out.erase("settings")
	return out


## Podmienia postęp na zapis z chmury ([param payload] jak z [method cloud_payload]); ustawienia
## tego urządzenia zostają. Zapis od razu na dysk i sygnały dla otwartych ekranów.
func adopt_payload(payload: Dictionary) -> void:
	var settings: Dictionary = data.get("settings", {}).duplicate(true)
	var incoming := payload.duplicate(true)
	incoming.erase("settings")
	data = _adopt(incoming)
	data["settings"] = _merge(data["settings"], settings)
	_sanitize(data)
	save_game()
	progress_replaced.emit()
	garage_changed.emit()


func backup_path() -> String:
	return save_path + ".bak"


## Słownik z pliku zapisu albo null (brak pliku, błąd odczytu, uszkodzony JSON).
## Uszkodzony plik zostaje skopiowany obok (save.json.bad), żeby dało się go obejrzeć.
func _read_save(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("Nie można otworzyć zapisu %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return null
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) == OK and json.data is Dictionary:
		return json.data
	push_warning("Plik zapisu %s jest uszkodzony (linia %d: %s)."
		% [path, json.get_error_line(), json.get_error_message()])
	if path == save_path:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".bad"))
	return null


func save_game() -> void:
	_save_pending = false
	data["version"] = maxi(int(_num(data.get("version", SAVE_VERSION), SAVE_VERSION)), SAVE_VERSION)
	var text := JSON.stringify(data, "\t")
	var tmp_path := save_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		push_error("Nie można zapisać gry: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(text)
	f.close()
	var abs_save := ProjectSettings.globalize_path(save_path)
	# Poprzedni zapis zostaje jako kopia zapasowa.
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(backup_path()))
		DirAccess.rename_absolute(abs_save, ProjectSettings.globalize_path(backup_path()))
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_path), abs_save)
	if err != OK:
		# Awaryjnie zapis bezpośredni (np. system plików bez atomowej zamiany).
		var f2 := FileAccess.open(save_path, FileAccess.WRITE)
		if f2:
			f2.store_string(text)
	saved.emit()


## Zbiera wiele zmian z jednej klatki w jeden zapis.
func request_save() -> void:
	if not _save_pending:
		_save_pending = true
		_flush_save.call_deferred()


func _flush_save() -> void:
	# Jeśli w międzyczasie ktoś zapisał grę ręcznie, nie zapisujemy drugi raz.
	if _save_pending:
		save_game()


## Nowa gra: auta, części, waluty, rekordy i poziom rywali od zera; ustawienia zostają.
## Kopia zapasowa jest usuwana, żeby nie przywróciła starego postępu.
func reset_progress() -> void:
	var settings: Dictionary = data.get("settings", {}).duplicate(true)
	data = default_data()
	data["settings"] = _merge(data["settings"], settings)
	_sanitize(data)
	save_game()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(backup_path()))
	progress_reset.emit()
	garage_changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if _save_pending:
			save_game()


## Przenosi starszy zapis (wersja [param from_version]) na bieżące auta i identyfikatory.
func _migrate(d: Dictionary, from_version: int) -> void:
	if from_version < 2:
		_rename_cars_v2(d)
	if from_version < 3:
		_replace_cars_v3(d)


## Wersja 2: nowe identyfikatory aut (garaż, lakiery, ulepszenia, rekordy).
func _rename_cars_v2(d: Dictionary) -> void:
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


## Wersja 3: wymiana wszystkich aut. Auto startowe z wersji 2 zamienia się na nowe auto
## startowe (części, lakier i pomiar zostają; rekord nie, bo to inne auto), za pozostałe
## stare auta gracz dostaje ich cenę i cenę części. Poziom rywala dopasowuje się do
## nowego auta (najwyżej taki, jaki był).
func _replace_cars_v3(d: Dictionary) -> void:
	# Typy gałęzi są już sprawdzone przez _merge (lista / słowniki).
	var garage: Dictionary = d["garage"]
	var upgrades: Dictionary = garage["upgrades"]
	var dyno: Dictionary = garage["dyno"]
	var paints: Dictionary = garage["paint"]
	var refund := 0
	var owned: Array = [CarDB.STARTER]
	var starter_parts := {}
	var starter_dyno := {}
	var starter_paint: Variant = paints.get(V2_STARTER, DEFAULT_PAINT)
	for car in garage["owned"]:
		var id := str(car)
		if id == V2_STARTER:
			if upgrades.get(id) is Dictionary:
				starter_parts = _clean_levels(upgrades[id])
			if dyno.get(id) is Dictionary:
				starter_dyno = _clean_levels(dyno[id])
		elif V2_CAR_PRICES.has(id):
			var parts: Dictionary = upgrades[id] if upgrades.get(id) is Dictionary else {}
			refund += int(V2_CAR_PRICES[id]) + _v2_parts_value(id, _clean_levels(parts))
		elif CarDB.has_model(id) and not id in owned:
			owned.append(id)
	for old_id in V2_CAR_PRICES:
		for branch: Dictionary in [upgrades, dyno, paints, d["progress"]["best_times"]]:
			branch.erase(old_id)
	if not starter_parts.is_empty():
		upgrades[CarDB.STARTER] = starter_parts
	if not starter_dyno.is_empty():
		dyno[CarDB.STARTER] = starter_dyno
	paints[CarDB.STARTER] = starter_paint
	garage["owned"] = owned
	garage["upgrades"] = upgrades
	garage["dyno"] = dyno
	garage["paint"] = paints
	if not str(garage["current"]) in owned:
		garage["current"] = CarDB.STARTER
	var cur: Dictionary = d["currencies"]
	cur["cash"] = maxi(0, int(_num(cur.get("cash", 0)))) + refund
	var prog: Dictionary = d["progress"]
	var level := rival_level_for(CarDB.build_spec(CarDB.STARTER, starter_parts))
	prog["rival_level"] = clampi(mini(int(_num(prog["rival_level"], 1)), level), 1, max_rival_level())
	cars_replaced_refund = refund


## Ile kosztowały części starego auta (ceny z wersji 2).
static func _v2_parts_value(car_id: String, parts: Dictionary) -> int:
	var total := 0
	for part in parts:
		for lvl in range(1, clampi(int(parts[part]), 0, V2_LEVEL_MULT.size()) + 1):
			var p := float(V2_PART_BASE.get(part, 0)) * V2_LEVEL_MULT[lvl - 1] * float(V2_PART_CLASS[car_id])
			total += int(roundf(p / 50.0)) * 50
	return total


## Pierwszy poziom rywala, którego gracz tym autem raczej nie pokona: rywale o docelowym
## czasie ([RivalTable] TARGETS) wolniejszym od czasu gracza są do wygrania.
static func rival_level_for(spec: Dictionary) -> int:
	var t := CarPhysics.ideal_run(spec).x + PLAYER_TIME_MARGIN
	var beatable := 0
	for i in RivalTable.TARGETS.size():
		if float(RivalTable.TARGETS[i]) < t:
			break
		beatable = i + 1
	return clampi(beatable + 1, 1, max_rival_level())


## Rekurencyjnie uzupełnia brakujące klucze wartościami domyślnymi. Wartość innego rodzaju
## niż domyślna (np. lista zamiast słownika) zostaje zastąpiona domyślną; nieznane klucze
## (np. z nowszej wersji gry) zostają bez zmian.
func _merge(defaults: Dictionary, loaded_data: Dictionary) -> Dictionary:
	var out := defaults.duplicate(true)
	for key in loaded_data:
		var value: Variant = loaded_data[key]
		if not out.has(key):
			out[key] = value
		elif out[key] is Dictionary:
			if value is Dictionary:
				# Słowniki z identyfikatorami aut są puste w danych domyślnych: bierzemy całe.
				out[key] = _merge(out[key], value) if not out[key].is_empty() else value.duplicate(true)
		elif _same_kind(out[key], value):
			out[key] = value
	return out


static func _same_kind(a: Variant, b: Variant) -> bool:
	var num := [TYPE_INT, TYPE_FLOAT]
	if typeof(a) in num:
		return typeof(b) in num
	return typeof(a) == typeof(b)


## Liczba z zapisu (JSON zwraca liczby jako float) albo [param fallback].
static func _num(v: Variant, fallback: float = 0.0) -> float:
	if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v)):
		return float(v)
	return fallback


## Poprawia wczytane dane: typy liczb, nieznane auta i części, poziomy poza zakresem,
## brak aktywnego auta, lakiery spoza palety, ujemne waluty, ustawienia spoza listy.
func _sanitize(d: Dictionary) -> void:
	var cur: Dictionary = d["currencies"]
	for key in cur.keys():
		cur[key] = maxi(0, int(_num(cur[key])))

	var garage: Dictionary = d["garage"]
	var owned: Array = []
	for car in garage["owned"]:
		if car is String and CarDB.has_model(car) and not car in owned:
			owned.append(car)
	if owned.is_empty():
		owned.append(CarDB.ORDER[0])
	garage["owned"] = owned
	if not garage["current"] is String or not garage["current"] in owned:
		garage["current"] = owned[0]
	var paints: Dictionary = CarView.meta()["paints"]
	var paint_out := {}
	for car in owned:
		var p: Variant = garage["paint"].get(car, DEFAULT_PAINT)
		paint_out[car] = p if p is String and paints.has(p) else DEFAULT_PAINT
	garage["paint"] = paint_out
	for branch in ["upgrades", "dyno"]:
		var out := {}
		for car in garage[branch]:
			if car in owned and garage[branch][car] is Dictionary:
				out[car] = _clean_levels(garage[branch][car])
		garage[branch] = out

	var prog: Dictionary = d["progress"]
	prog["races"] = maxi(0, int(_num(prog["races"])))
	prog["wins"] = clampi(int(_num(prog["wins"])), 0, int(prog["races"]))
	prog["rival_level"] = clampi(int(_num(prog["rival_level"], 1)), 1, max_rival_level())
	var times := {}
	for car in prog["best_times"]:
		var t := _num(prog["best_times"][car], -1.0)
		if CarDB.has_model(str(car)) and t > 0.0:
			times[str(car)] = t
	prog["best_times"] = times

	var st: Dictionary = d["settings"]
	for key in ["sound", "vibration"]:
		if not st[key] is bool:
			st[key] = true
	if not st["units"] in UNITS:
		st["units"] = UNITS[0]


## Poziomy części {część: poziom} tylko ze znanymi częściami i poziomami 1–5.
static func _clean_levels(levels: Dictionary) -> Dictionary:
	var out := {}
	for part in levels:
		var lvl := clampi(int(_num(levels[part])), 0, PartsDB.MAX_LEVEL)
		if str(part) in PartsDB.PARTS and lvl > 0:
			out[str(part)] = lvl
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
	return paint_of(current_car_id())


func paint_of(car_id: String) -> String:
	return str(data["garage"]["paint"].get(car_id, DEFAULT_PAINT))


func set_current_paint(paint_id: String) -> void:
	set_paint(current_car_id(), paint_id)


## Lakier posiadanego auta (każde auto ma własny).
func set_paint(car_id: String, paint_id: String) -> void:
	if owns(car_id) and CarView.meta()["paints"].has(paint_id):
		data["garage"]["paint"][car_id] = paint_id
		request_save()
		garage_changed.emit()


func set_current_car(car_id: String) -> void:
	if owns(car_id) and car_id != current_car_id():
		data["garage"]["current"] = car_id
		request_save()
		garage_changed.emit()


func owns(car_id: String) -> bool:
	return car_id in data["garage"]["owned"]


## Posiadane auta w kolejności salonu (od najwolniejszego).
func owned_cars() -> Array[String]:
	var out: Array[String] = []
	for car in CarDB.ORDER:
		if owns(car):
			out.append(car)
	return out


## Kupuje auto z salonu za gotówkę i od razu ustawia je jako aktywne (seryjne, bez części).
## Zwraca false, jeśli auto już jest w garażu albo gracza nie stać.
func buy_car(car_id: String, paint_id: String = DEFAULT_PAINT) -> bool:
	if owns(car_id) or not CarDB.has_model(car_id):
		return false
	if not Economy.spend(Economy.CASH, CarDB.price(car_id)):
		return false
	var garage: Dictionary = data["garage"]
	garage["owned"].append(car_id)
	garage["paint"][car_id] = paint_id if CarView.meta()["paints"].has(paint_id) else DEFAULT_PAINT
	garage["upgrades"].erase(car_id)
	garage["dyno"].erase(car_id)
	garage["current"] = car_id
	request_save()
	garage_changed.emit()
	return true


func can_sell(car_id: String) -> bool:
	return owns(car_id) and data["garage"]["owned"].size() > 1


## Sprzedaje auto razem z częściami (lakier i pomiar hamowni przepadają, rekord zostaje).
## Ostatniego auta nie da się sprzedać. Zwraca otrzymaną kwotę albo -1.
func sell_car(car_id: String) -> int:
	if not can_sell(car_id):
		return -1
	var value := CarDB.sell_value(car_id, upgrades_of(car_id))
	var garage: Dictionary = data["garage"]
	garage["owned"].erase(car_id)
	for branch in ["paint", "upgrades", "dyno"]:
		garage[branch].erase(car_id)
	if garage["current"] == car_id:
		# Aktywne zostaje najszybsze z pozostałych aut.
		var left := owned_cars()
		garage["current"] = left[left.size() - 1]
	Economy.add(Economy.CASH, value)
	request_save()
	garage_changed.emit()
	return value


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
	return clampi(int(_num(data["progress"].get("rival_level", 1), 1)), 1, max_rival_level())


## Najwyższy poziom rywala (ostatni wiersz tabeli rywali).
static func max_rival_level() -> int:
	return RivalTable.LEVELS.size()


## Po wygranej: następny rywal (najwyżej ostatni poziom tabeli).
func advance_rival_level(beaten_level: int) -> void:
	data["progress"]["rival_level"] = mini(beaten_level + 1, max_rival_level())
	request_save()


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
