extends SceneTree
## Zrzuty ekranów do docs/ (osobny plik zapisu, prawdziwy postęp nietknięty).
## Zrzut ma rozmiar widoku (480x270 przy 16:9) powiększony 2× filtrem Nearest.
## Użycie:
##   xvfb-run -a -s "-screen 0 3000x2000x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1440x810 -s tools/screenshots.gd -- docs <tryby> [sufiks]
## Tryby (po przecinku albo „all”): menu migration dealer garage shop dyno race help hints cold
## pause loss options cloud (hints: podpowiedzi przed startem krok po kroku, cold: podjazd na zimnych
## oponach, cloud: okno konta, wybór zapisu i propozycja zapisu w chmurze po wygranej; bez sieci).
## Sufiks trafia do nazw plików (np. „_4x3” → zrzut_menu_4x3.png). Przy każdym zrzucie skrypt
## sprawdza układ i wypisuje „UKŁAD:” dla elementów poza ekranem, poza bezpieczną strefą
## albo nachodzących na siebie, a na udawanym telefonie także za małych przycisków.
## Wcięcia telefonu: --safe-area=lewo,góra,prawo,dół (piksele okna); ekran dotykowy o gęstości
## x pikseli na punkt: --touch-dpr=x (np. 3 jak iPhone; przyciski min. 44 pt).
const ALL_MODES := ["menu", "migration", "dealer", "garage", "shop", "dyno", "race", "help",
	"hints", "cold", "pause", "loss", "options", "cloud"]

var out_dir := ""
var suffix := ""
var gs: Node
var layout_issues := 0

const STAGED := 2
const COUNTDOWN := 3
const FINISHED := 5


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	if suffix != "":
		name = name.get_basename() + suffix + ".png"
	img.save_png(out_dir + "/" + name)
	print("zapisano ", name, " (widok ", root.get_visible_rect().size, ")")
	_audit(name)


## Sprawdza widoczne przyciski, pedały, napisy i panele: czy mieszczą się na ekranie,
## czy elementy do dotykania są w bezpiecznej strefie i czy przyciski nie nachodzą na siebie
## (LayoutAudit, ten sam audyt co w testach przeglądarkowych).
func _audit(shot: String) -> void:
	var scaler := root.get_node("PixelScaler")
	for msg in LayoutAudit.issues(root, scaler.ui_rect(), scaler.touch_min):
		_issue(shot, msg)


func _issue(shot: String, msg: String) -> void:
	layout_issues += 1
	print("UKŁAD: [", shot, "] ", msg)


func _wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await process_frame


func _full() -> Dictionary:
	var full := {}
	for p in PartsDB.PARTS:
		full[p] = 5
	return full


func _base_save() -> Dictionary:
	gs.data = gs.default_data()
	var d: Dictionary = gs.data
	d["currencies"]["cash"] = 176420
	d["currencies"]["diamonds"] = 10
	d["currencies"]["crates"] = 1
	d["garage"]["owned"] = ["hayate_epr", "kessler_k140"]
	d["garage"]["current"] = "kessler_k140"
	d["garage"]["paint"] = {"hayate_epr": "czerwony", "kessler_k140": "niebieski", "falke_r9rs": "zolty"}
	d["garage"]["upgrades"] = {"hayate_epr": _full(),
		"kessler_k140": {"turbo": 3, "wtrysk": 2, "opony": 2, "ecu": 2, "skrzynia": 1}}
	d["progress"]["races"] = 96
	d["progress"]["wins"] = 41
	d["progress"]["rival_level"] = 44
	d["progress"]["best_times"] = {"hayate_epr": 12.981, "kessler_k140": 11.874}
	return d


func _run() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	if not out_dir.is_absolute_path():
		out_dir = ProjectSettings.globalize_path("res://").path_join(out_dir)
	var args := OS.get_cmdline_user_args()
	var modes: Array = ALL_MODES if args[1] == "all" else Array(args[1].split(","))
	if args.size() > 2:
		suffix = args[2]
	gs = root.get_node("GameState")
	gs.save_path = "user://screenshot_save.json"
	# Logowanie wyłączone (zrzuty bez propozycji zapisu w chmurze), osobny plik sesji.
	var cs := root.get_node("CloudSave")
	cs.meta_path = "user://screenshot_cloud.json"
	cs.provider_override = []
	cs.reload_meta()
	for mode in modes:
		await _mode(mode)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://screenshot_save.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://screenshot_cloud.json"))
	print("Problemy z układem: ", layout_issues)
	quit()


func _mode(mode: String) -> void:
	var d := _base_save()
	match mode:
		"menu":
			d["garage"]["current"] = "hayate_epr"
			change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
			await _wait(1.5)
			await _shot("zrzut_menu.png")
		"migration":
			d["garage"]["owned"] = ["hayate_epr"]
			d["garage"]["current"] = "hayate_epr"
			gs.cars_replaced_refund = 512500
			change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
			await _wait(1.0)
			await _shot("zrzut_menu_wymiana_aut.png")
		"dealer":
			change_scene_to_file("res://scenes/dealer/dealer.tscn")
			await _wait(0.3)
			var dealer := current_scene
			await _wait(3.0)
			await _shot("zrzut_salon.png")
			for car in CarDB.ORDER:
				dealer._select(car)
				if car == "falke_r9rs":
					dealer._set_paint("zolty")
				await _wait(2.5)
				await _shot("zrzut_auto_%s.png" % car)
			dealer._select("hayate_epr")
			await _wait(1.5)
			await _shot("zrzut_salon_sprzedaz.png")
			dealer._on_sell()
			await _wait(0.6)
			await _shot("zrzut_salon_potwierdzenie.png")
		"garage":
			d["garage"]["owned"].append("falke_r9rs")
			change_scene_to_file("res://scenes/garage/garage.tscn")
			await _wait(1.0)
			await _shot("zrzut_garaz_wybor.png")
		"shop":
			d["garage"]["current"] = "hayate_epr"
			d["garage"]["upgrades"]["hayate_epr"] = {"turbo": 2, "opony": 1, "wtrysk": 1}
			d["currencies"]["cash"] = 4630
			change_scene_to_file("res://scenes/parts_shop/parts_shop.tscn")
			await _wait(3.0)
			await _shot("zrzut_sklep.png")
		"dyno":
			d["garage"]["current"] = "hayate_epr"
			d["garage"]["upgrades"]["hayate_epr"] = {"turbo": 3, "opony": 1, "wtrysk": 1, "ecu": 1}
			d["garage"]["dyno"] = {"hayate_epr": {"turbo": 2, "opony": 1, "wtrysk": 1}}
			change_scene_to_file("res://scenes/dyno/dyno.tscn")
			await _wait(4.5)
			await _shot("zrzut_hamownia.png")
		"race":
			# Gracz: seryjny Kessler K140 przeciw rywalowi z końca progu auta startowego.
			d["garage"]["current"] = "kessler_k140"
			d["garage"]["upgrades"]["kessler_k140"] = {}
			d["progress"]["rival_level"] = 35
			d["progress"]["best_times"] = {"hayate_epr": 12.981}
			await _race("zrzut_wyscig_start.png", "zrzut_wyscig.png", "zrzut_wynik.png")
		"help":
			# Pierwszy wyścig: instrukcja otwiera się sama przed startem.
			d["garage"]["current"] = "hayate_epr"
			d["progress"]["races"] = 0
			d["progress"]["wins"] = 0
			d["progress"]["rival_level"] = 1
			change_scene_to_file("res://scenes/race/race.tscn")
			await _wait(1.0)
			await _shot("zrzut_wyscig_instrukcja.png")
		"hints", "cold":
			# Pierwszy wyścig: podpowiedzi krok po kroku (okno instrukcji zamyka OK).
			d["garage"]["current"] = "hayate_epr"
			d["progress"]["races"] = 0
			d["progress"]["wins"] = 0
			d["progress"]["rival_level"] = 1
			if mode == "hints":
				await _hints()
			else:
				await _cold_staging()
		"pause":
			d["garage"]["current"] = "kessler_k140"
			d["progress"]["rival_level"] = 35
			await _race("", "", "", "zrzut_pauza.png")
		"loss":
			d["garage"]["current"] = "hayate_epr"
			d["garage"]["upgrades"]["hayate_epr"] = {"turbo": 1, "opony": 1}
			d["progress"]["rival_level"] = 14
			d["progress"]["best_times"] = {"hayate_epr": 14.402}
			d["currencies"]["cash"] = 1240
			await _race("", "", "zrzut_wynik_podpowiedz.png")
		"options":
			change_scene_to_file("res://scenes/options/options.tscn")
			await _wait(0.5)
			await _shot("zrzut_opcje.png")
			current_scene._on_reset()
			await _wait(0.6)
			await _shot("zrzut_opcje_reset.png")
		"cloud":
			await _cloud()
		_:
			push_error("Nieznany tryb zrzutów: " + mode)


## Logowanie i zapis w chmurze (stany ustawiane bez sieci): okno konta gościa i zalogowanego,
## potwierdzenie usunięcia konta, wybór zapisu i propozycja po wygranej.
func _cloud() -> void:
	var cs := root.get_node("CloudSave")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cs.meta_path))
	cs.provider_override = ["google"]
	cs.load_config('{"apiKey": "x", "authDomain": "x.firebaseapp.com", "projectId": "x", "appId": "x"}')
	cs.reload_meta()
	change_scene_to_file("res://scenes/options/options.tscn")
	await _wait(0.5)
	await _shot("zrzut_opcje_konto.png")
	current_scene._on_account()
	await _wait(0.4)
	await _shot("zrzut_konto_gosc.png")
	cs.meta = {"uid": "demo", "email": "gracz@example.com", "provider": "google.com", "refresh_token": "x",
		"last_sync": int(Time.get_unix_time_from_system()), "offer_shown": true}
	cs.status = cs.Status.SYNCED
	cs.changed.emit()
	await _wait(0.3)
	await _shot("zrzut_konto_zalogowany.png")
	var dialog: Node = current_scene.get_child(current_scene.get_child_count() - 1)
	dialog._ask_delete()
	await _wait(0.4)
	await _shot("zrzut_konto_usun.png")
	change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
	await _wait(0.5)
	var other: Dictionary = gs.default_data()
	other["currencies"]["cash"] = 48210
	other["progress"]["races"] = 37
	other["progress"]["wins"] = 19
	other["progress"]["best_times"] = {"hayate_epr": 13.264}
	cs.choice = {"local": CloudSync.summary(gs.cloud_payload()), "cloud": CloudSync.summary(other),
		"local_time": "12.12.2026, 18:42", "cloud_time": "10.12.2026, 21:07"}
	cs.status = cs.Status.CHOICE
	cs._show_choice()
	await _wait(0.4)
	await _shot("zrzut_konto_wybor.png")
	for c in cs.overlay().get_children():
		if c.has_method("is_save_choice"):
			c.queue_free()
	# Propozycja po wygranej (gość, pierwsza wygrana).
	cs.meta = {}
	cs.status = cs.Status.GUEST
	gs.data["garage"]["current"] = "hayate_epr"
	gs.data["progress"]["rival_level"] = 3
	await _race("", "", "zrzut_konto_propozycja.png")
	cs.provider_override = []
	cs.load_config()
	cs.reload_meta()


## Zrzut, gdy pulsujące obwódki pedałów są najjaśniejsze.
func _glow_peak() -> void:
	var t0 := Time.get_ticks_msec()
	while TouchPad.glow_alpha(Time.get_ticks_msec() / 1000.0) < 0.86 and Time.get_ticks_msec() - t0 < 2000:
		await process_frame


func _open_first_race() -> Node:
	change_scene_to_file("res://scenes/race/race.tscn")
	await _wait(0.6)
	var race := current_scene
	race._close_help()
	await _wait(0.3)
	return race


## Podpowiedzi po kolei: 1. zimne opony, 2. opony gotowe, za gorące, 3. na linii startu,
## 4. po starcie, gdy migają diody (przed pierwszą zmianą biegu).
func _hints() -> void:
	var race := await _open_first_race()
	await _glow_peak()
	await _shot("zrzut_podpowiedz_1.png")
	Input.action_press("race_gas")
	Input.action_press("race_brake")
	while race.player.tire_temp < 0.6:
		await process_frame
	Input.action_release("race_brake")
	Input.action_release("race_gas")
	await _wait(0.4)
	await _glow_peak()
	await _shot("zrzut_podpowiedz_2.png")
	Input.action_press("race_gas")
	Input.action_press("race_brake")
	while race.player.tire_temp < CarPhysics.TEMP_OPT_MAX + 0.04:
		await process_frame
	await _shot("zrzut_podpowiedz_goraco.png")
	Input.action_release("race_brake")
	Input.action_release("race_gas")
	await _wait(0.3)
	var window: Vector3 = CarPhysics.launch_window(race.player.spec)
	Input.action_press("race_clutch")
	var shot3 := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000:
		var p: CarPhysics = race.player
		if p.hold:
			if race.phase >= STAGED and p.rpm < window.x:
				Input.action_press("race_gas")
			elif race.phase >= STAGED:
				Input.action_release("race_gas")
			if not shot3 and race.phase == COUNTDOWN and race._clock >= race._tree_start + 0.7:
				await _shot("zrzut_podpowiedz_3.png")
				shot3 = true
			if race._clock >= race._green_at + 0.18:
				Input.action_release("race_clutch")
				Input.action_press("race_gas")
		elif race._shift_leds_blinking():
			await _glow_peak()
			await _shot("zrzut_podpowiedz_4.png")
			break
		await process_frame
	Input.action_release("race_gas")
	Input.action_release("race_clutch")


## Podjazd do startu bez burnoutu: ostrzeżenie o zimnych oponach.
func _cold_staging() -> void:
	var race := await _open_first_race()
	Input.action_press("race_clutch")
	await _wait(0.8)
	await _shot("zrzut_podpowiedz_zimne.png")
	Input.action_release("race_clutch")


## Wyścig sterowany skryptem: burnout, start w zielonej strefie, zmiany biegów jak boty.
## Z pause_shot: w połowie wyścigu pauza, zrzut i koniec (bez ekranu wyniku).
func _race(start_shot: String, mid_shot: String, result_shot: String, pause_shot := "") -> void:
	change_scene_to_file("res://scenes/race/race.tscn")
	await _wait(0.6)
	var race := current_scene
	var car: String = gs.data["garage"]["current"]
	var window: Vector3 = CarPhysics.launch_window(CarDB.build_spec(car, gs.upgrades_of(car)))
	Input.action_press("race_gas")
	Input.action_press("race_brake")
	await _wait(2.2)
	Input.action_release("race_brake")
	Input.action_release("race_gas")
	await _wait(0.3)
	Input.action_press("race_clutch")
	var start_done := start_shot == ""
	var mid_done := mid_shot == ""
	var launched := false
	var last_shift := 0.0
	var t0 := Time.get_ticks_msec()
	while race.phase != FINISHED and Time.get_ticks_msec() - t0 < 40000:
		var p: CarPhysics = race.player
		if not launched:
			if race.phase >= STAGED and p.rpm < window.x:
				Input.action_press("race_gas")
			elif race.phase >= STAGED:
				Input.action_release("race_gas")
			if not start_done and race.phase == COUNTDOWN and race._clock >= race._tree_start + 0.7:
				await _shot(start_shot)
				start_done = true
			if race._clock >= race._green_at + 0.18:
				Input.action_release("race_clutch")
				Input.action_press("race_gas")
				launched = true
		else:
			if p.gear < p.gear_count() and p.drive_rpm() >= p.optimal_shift_rpm(p.gear):
				race._on_shift_up()
				last_shift = race._clock
			# Zrzut 0,7 s po zmianie biegu: turbo zdąży znów zbudować doładowanie.
			if not mid_done and race._clock >= race._green_at + 3.0 and race._clock - last_shift >= 0.7:
				await _shot(mid_shot)
				mid_done = true
			if pause_shot != "" and race._clock >= race._green_at + 3.0:
				Input.action_release("race_gas")
				race._toggle_pause()
				await _wait(0.4)
				await _shot(pause_shot)
				paused = false
				return
		await process_frame
	Input.action_release("race_gas")
	await _wait(6.0)
	await _shot(result_shot)
