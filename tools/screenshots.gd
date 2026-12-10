extends SceneTree
## Zrzuty ekranów do docs/ (osobny plik zapisu, prawdziwy postęp nietknięty).
## Zrzut ma rozmiar widoku (480x270 przy 16:9) powiększony 2× filtrem Nearest.
## Użycie:
##   xvfb-run -a -s "-screen 0 3000x2000x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1440x810 -s tools/screenshots.gd -- docs <tryby> [sufiks]
## Tryby (po przecinku albo „all”): menu migration dealer garage shop dyno race pause loss options.
## Sufiks trafia do nazw plików (np. „_4x3” → zrzut_menu_4x3.png). Przy każdym zrzucie skrypt
## sprawdza układ i wypisuje „UKŁAD:” dla elementów poza ekranem, poza bezpieczną strefą
## albo nachodzących na siebie. Wcięcia telefonu: --safe-area=lewo,góra,prawo,dół (piksele okna).
const ALL_MODES := ["menu", "migration", "dealer", "garage", "shop", "dyno", "race", "pause",
	"loss", "options"]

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
## czy elementy do dotykania są w bezpiecznej strefie i czy przyciski nie nachodzą na siebie.
func _audit(shot: String) -> void:
	var view := root.get_visible_rect()
	var safe: Rect2 = root.get_node("PixelScaler").ui_rect()
	var touch: Array = []
	for entry in _visible_controls(root, Rect2(-1e6, -1e6, 2e6, 2e6)):
		var c: Control = entry[0]
		var r: Rect2 = c.get_global_rect()
		var clip: Rect2 = entry[1]
		if r.size.x < 1.0 or r.size.y < 1.0 or not clip.intersects(r):
			continue
		# Część przycięta przez listę przewijaną nie liczy się (tak ma być).
		r = r.intersection(clip)
		var interactive: bool = c is BaseButton or c is TouchPad
		var text_like: bool = c is Label or c is PanelContainer or c is Panel
		if not interactive and not text_like:
			continue
		if c is Label and str(c.text).strip_edges() == "":
			continue
		var limit: Rect2 = safe if interactive else view
		if not limit.grow(0.5).encloses(r):
			_issue(shot, "%s poza %s: %s, granica %s" % [_path(c),
				"bezpieczną strefą" if interactive else "ekranem", r, limit])
		if interactive:
			touch.append([c, r])
	for i in touch.size():
		for j in range(i + 1, touch.size()):
			var a: Control = touch[i][0]
			var b: Control = touch[j][0]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a) or _layer(a) != _layer(b):
				continue
			var inter: Rect2 = touch[i][1].intersection(touch[j][1])
			if inter.size.x > 1.0 and inter.size.y > 1.0:
				_issue(shot, "nachodzą na siebie: %s i %s" % [_path(a), _path(b)])


## Warstwa rysowania: najbliższy przodek top_level (okna nad ekranem) albo CanvasLayer.
## Okno zasłaniające przyciski ekranu pod spodem to nie błąd.
func _layer(c: Node) -> Node:
	var n := c
	while n != null and n != root:
		if (n is CanvasItem and n.top_level) or n is CanvasLayer:
			return n
		n = n.get_parent()
	return root


## Widoczne kontrolki z prostokątem przycięcia od przodków (clip_contents, np. listy).
func _visible_controls(n: Node, clip: Rect2) -> Array:
	var out: Array = []
	for ch in n.get_children():
		if ch is CanvasItem and not ch.visible:
			continue
		var child_clip := clip
		if ch is Control:
			if ch.modulate.a > 0.05:
				out.append([ch, clip])
			if ch.clip_contents:
				child_clip = clip.intersection(ch.get_global_rect())
		out.append_array(_visible_controls(ch, child_clip))
	return out


func _path(c: Node) -> String:
	var s := str(current_scene.get_path_to(c)) if current_scene and current_scene.is_ancestor_of(c) else str(c.get_path())
	if c is Label or c is Button:
		s += " „%s”" % str(c.text).replace("\n", " ").left(24)
	return s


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
	for mode in modes:
		await _mode(mode)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://screenshot_save.json"))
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
		_:
			push_error("Nieznany tryb zrzutów: " + mode)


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
			if not mid_done and race._clock >= race._green_at + 3.0:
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
