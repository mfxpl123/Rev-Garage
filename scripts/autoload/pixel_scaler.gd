extends Node
## Skalowanie "pixel perfect" bez szerokich czarnych pasów i bezpieczny obszar ekranu.
##
## Skala: Godot w trybie skalowania całkowitego poszerza widok tylko w jednej osi, a resztę
## ekranu zostawia czarną (np. iPhone w Safari: ok. 20% ekranu). Tutaj dobieramy rozmiar
## widoku tak, by pokrył cały ekran: skala = największa całkowita, przy której bezpieczny
## obszar ekranu (bez wcięć) ma co najmniej 480x270 px widoku, a widok = ekran / skala.
## Pasy mają wtedy najwyżej (skala - 1) pikseli urządzenia. Gdy okno jest mniejsze niż
## 480x270, skala jest ułamkowa: obraz traci ostrość pikseli, ale cała gra jest widoczna.
##
## Bezpieczny obszar: wcięcie na kamerę, pasek gestów (z systemu albo w przeglądarce ze strony
## web/shell.html, która czyta CSS env(safe-area-inset-*))
## i zaokrąglone rogi szerokich telefonów (stały margines [constant CORNER_MARGIN], tylko gdy
## ekran ma zapas szerokości). Ekrany wołają [method fit_screen]: interfejs zostaje w bezpiecznym
## obszarze, a tła sięgają krawędzi ekranu.
##
## Na komputerze okno większe niż monitor jest przy starcie zmniejszane (do 960x540 itd.).
##
## Przyciski dotykowe: na ekranie dotykowym każdy przycisk (BaseButton) ma co najmniej
## [constant TOUCH_MIN_PT] punktów wysokości (pt na iPhonie, dp na Androidzie, px CSS
## w przeglądarce), niezależnie od skali. Na iPhonie w Safari 1 px widoku to 1 pt, więc
## przycisk ma tam 44 px widoku; na Androidzie 1080p ok. 29 px. Przyciski bez napisu (strzałki,
## pauza, próbki lakieru) dostają też tyle szerokości. Ekrany muszą to zmieścić (audyt układu
## sprawdza rozmiar). Wyłączenie dla jednego przycisku: metadana "no_touch_min".

signal layout_changed

const BASE_SIZE := Vector2i(480, 270)
## Margines od lewej i prawej krawędzi na zaokrąglone rogi telefonu (px widoku). Używany tylko
## z nadmiaru szerokości ponad 480 px, więc układ 16:9 i 4:3 się nie zmienia.
const CORNER_MARGIN := 12
## Zapas na pasek tytułu i ramkę okna przy dopasowaniu okna do monitora (px urządzenia).
const WINDOW_DECOR := Vector2i(16, 64)
## Najmniejszy rozmiar przycisku dotykowego w punktach ekranu (zalecenie Apple: 44 pt;
## Android zaleca 48 dp).
const TOUCH_MIN_PT := 44.0

## Wcięcia interfejsu w pikselach widoku: x = lewo, y = góra, z = prawo, w = dół.
var insets := Vector4.ZERO
## Bieżąca skala (piksele urządzenia na piksel widoku; ułamkowa tylko w bardzo małym oknie).
var scale := 1.0
## Najmniejsza wysokość przycisku w pikselach widoku: [constant TOUCH_MIN_PT] przeliczone
## przez gęstość ekranu i skalę; 0 bez ekranu dotykowego (komputer z myszą).
var touch_min := 0.0
## Piksele urządzenia na punkt ekranu wymuszone parametrem --touch-dpr=x (zrzuty, testy):
## udaje telefon z ekranem dotykowym o takiej gęstości. 0 = z systemu.
var _forced_dpr := 0.0

## Wcięcia ekranu w pikselach urządzenia (lewo, góra, prawo, dół) wymuszone parametrem
## --safe-area=l,t,r,b (zrzuty, testy) albo [method set_debug_insets]; null = z systemu.
var _forced_insets: Variant = null
var _screens: Array = []
## Funkcja JS window.rgOnLayout (strona woła ją po zmianie wcięć); trzymamy referencję,
## inaczej Godot by ją zwolnił.
var _js_layout_cb: JavaScriptObject


func _ready() -> void:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--safe-area="):
			var p := arg.trim_prefix("--safe-area=").split(",")
			if p.size() == 4:
				_forced_insets = Vector4i(p[0].to_int(), p[1].to_int(), p[2].to_int(), p[3].to_int())
		elif arg.begins_with("--touch-dpr="):
			_forced_dpr = maxf(0.0, arg.trim_prefix("--touch-dpr=").to_float())
	# Z opóźnieniem: Godot emituje size_changed w trakcie przeliczania skalowania okna. Zmiana
	# content_scale_size w tym momencie przelicza je drugi raz (dobrze), ale potem pierwsze
	# przeliczanie kończy się ze starymi liczbami i przyczepia obraz do ekranu w złym miejscu:
	# po obrocie telefonu gra była pomniejszona z czarną ramką albo powiększona i ucięta
	# (logo i przyciski poza ekranem), choć dotyk i układ działały jak należy.
	get_tree().root.size_changed.connect(_update, CONNECT_DEFERRED)
	get_tree().node_added.connect(_on_node_added)
	if OS.has_feature("web"):
		_connect_web()
	_fit_window_to_screen()
	_update()


## Wymusza wcięcia ekranu w pikselach urządzenia (null = z systemu). Do zrzutów i testów.
func set_debug_insets(px: Variant) -> void:
	_forced_insets = px
	_update()


## Prostokąt interfejsu w pikselach widoku (cały widok bez wcięć).
func ui_rect() -> Rect2:
	var view := get_tree().root.get_visible_rect().size
	return Rect2(insets.x, insets.y, view.x - insets.x - insets.z, view.y - insets.y - insets.w)


## Ustawia ekran (kontrolka na cały widok, korzeń sceny albo top_level) na bezpieczny obszar,
## a podane dzieci (tła) rozciąga z powrotem do krawędzi ekranu. Działa też po zmianie okna.
func fit_screen(root: Control, bleed: Array = []) -> void:
	_screens.append([weakref(root), bleed])
	_apply_fit(root, bleed)


## Rozciąga kontrolkę leżącą w bezpiecznym obszarze do krawędzi ekranu: każdy bok przyczepiony
## do krawędzi rodzica (kotwica 0 albo 1) przesuwa się o wcięcie. Można wołać wielokrotnie.
## Metadana "bleed_bottom" = false zostawia dolny bok w bezpiecznym obszarze (tor nad deską).
func bleed(c: Control) -> void:
	if not c.has_meta(&"_safe_offsets"):
		c.set_meta(&"_safe_offsets", Vector4(c.offset_left, c.offset_top, c.offset_right, c.offset_bottom))
	var o: Vector4 = c.get_meta(&"_safe_offsets")
	c.offset_left = o.x - (insets.x if is_zero_approx(c.anchor_left) else 0.0)
	c.offset_top = o.y - (insets.y if is_zero_approx(c.anchor_top) else 0.0)
	c.offset_right = o.z + (insets.z if is_equal_approx(c.anchor_right, 1.0) else 0.0)
	var bottom := is_equal_approx(c.anchor_bottom, 1.0) and bool(c.get_meta(&"bleed_bottom", true))
	c.offset_bottom = o.w + (insets.w if bottom else 0.0)


func _apply_fit(root: Control, bleed_nodes: Array) -> void:
	root.offset_left = insets.x
	root.offset_top = insets.y
	root.offset_right = -insets.z
	root.offset_bottom = -insets.w
	for c in bleed_nodes:
		if is_instance_valid(c):
			bleed(c)


func _update() -> void:
	var window := get_window()
	var screen := window.size
	if screen.x <= 0 or screen.y <= 0:
		return
	var px := _screen_insets(screen)
	var safe := Vector2i(maxi(1, screen.x - px.x - px.z), maxi(1, screen.y - px.y - px.w))
	var s := mini(floori(float(safe.x) / BASE_SIZE.x), floori(float(safe.y) / BASE_SIZE.y))
	var content: Vector2i
	var stretch := Window.CONTENT_SCALE_STRETCH_INTEGER
	if s >= 1:
		scale = float(s)
		content = Vector2i(floori(float(screen.x) / s), floori(float(screen.y) / s))
	else:
		# Okno mniejsze niż 480x270: skala ułamkowa, żeby nic nie wyszło poza ekran.
		scale = minf(float(safe.x) / BASE_SIZE.x, float(safe.y) / BASE_SIZE.y)
		content = Vector2i(ceili(screen.x / scale), ceili(screen.y / scale))
		stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	if window.content_scale_stretch != stretch:
		window.content_scale_stretch = stretch
	if window.content_scale_size != content:
		window.content_scale_size = content

	var touch := _touch_min_px()
	var touch_changed := touch != touch_min
	touch_min = touch
	if touch_changed:
		for b in get_tree().root.find_children("*", "BaseButton", true, false):
			fit_touch(b)

	var e := Vector4(ceilf(px.x / scale), ceilf(px.y / scale), ceilf(px.z / scale), ceilf(px.w / scale))
	# Zaokrąglone rogi: margines z lewej i prawej tylko z nadmiaru szerokości.
	var room := float(content.x) - e.x - e.z - BASE_SIZE.x
	var corner := clampf(floorf(room / 2.0), 0.0, CORNER_MARGIN)
	e.x = maxf(e.x, corner)
	e.z = maxf(e.z, corner)
	if e != insets or touch_changed:
		insets = e
		for entry in _screens.duplicate():
			var root: Control = entry[0].get_ref()
			if root == null:
				_screens.erase(entry)
			else:
				_apply_fit(root, entry[1])
		layout_changed.emit()


## Ustawia przyciskowi najmniejszy rozmiar do dotyku ([member touch_min]); własne
## custom_minimum_size przycisku zostaje jako dolna granica (także ustawione później w kodzie).
## Woła się samo dla każdego nowego przycisku i po zmianie skali.
func fit_touch(b: BaseButton) -> void:
	if not is_instance_valid(b) or b.has_meta(&"no_touch_min"):
		return
	var base := b.custom_minimum_size
	if b.has_meta(&"_touch_set") and base == b.get_meta(&"_touch_set"):
		base = b.get_meta(&"_touch_base")    # to nasze poprzednie ustawienie
	var m := Vector2(base.x, maxf(base.y, touch_min))
	if b is TextureButton or (b is Button and (b as Button).text == ""):
		m.x = maxf(base.x, touch_min)
	b.set_meta(&"_touch_base", base)
	b.set_meta(&"_touch_set", m)
	if b.custom_minimum_size != m:
		b.custom_minimum_size = m


func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		fit_touch(n)
		# Jeszcze raz po _ready sceny: ekran mógł zmienić przyciskowi własne minimum.
		fit_touch.call_deferred(n)


## [constant TOUCH_MIN_PT] w pikselach widoku: punkty × piksele urządzenia na punkt / skala.
func _touch_min_px() -> float:
	var dpr := _forced_dpr
	if dpr <= 0.0:
		if OS.has_feature("web"):
			if not DisplayServer.is_touchscreen_available():
				return 0.0
			var v: Variant = JavaScriptBridge.eval("window.devicePixelRatio || 1", true)
			dpr = float(v) if typeof(v) in [TYPE_FLOAT, TYPE_INT] else 1.0
		elif OS.has_feature("android"):
			dpr = DisplayServer.screen_get_dpi() / 160.0
		elif OS.has_feature("ios"):
			dpr = DisplayServer.screen_get_scale()
		elif DisplayServer.is_touchscreen_available():
			dpr = DisplayServer.screen_get_scale()
		else:
			return 0.0
	return ceilf(TOUCH_MIN_PT * maxf(dpr, 0.5) / scale)


## Wcięcia ekranu w pikselach urządzenia: x = lewo, y = góra, z = prawo, w = dół.
func _screen_insets(screen: Vector2i) -> Vector4i:
	if _forced_insets != null:
		return _forced_insets
	if OS.has_feature("web"):
		return _web_insets()
	if OS.has_feature("mobile"):
		# Bezpieczny obszar podaje system (we współrzędnych ekranu); okno zwykle zajmuje cały ekran.
		var safe := DisplayServer.get_display_safe_area()
		if safe.size.x > 0 and safe.size.y > 0:
			var win := Rect2i(get_window().position, screen)
			return Vector4i(maxi(0, safe.position.x - win.position.x), maxi(0, safe.position.y - win.position.y),
				maxi(0, win.end.x - safe.end.x), maxi(0, win.end.y - safe.end.y))
	return Vector4i.ZERO


## W przeglądarce rozmiar canvasu ustawia strona (web/shell.html); Godot dostaje zmianę rozmiaru
## sam, ale obrót telefonu o 180° przenosi tylko wcięcie na drugą stronę bez zmiany rozmiaru.
## Dlatego strona woła window.rgOnLayout po każdej zmianie wcięć. Adres z ?rgtest włącza hak
## do testów w przeglądarce (web_test_hook.gd).
func _connect_web() -> void:
	var win := JavaScriptBridge.get_interface("window")
	if win == null:
		return
	_js_layout_cb = JavaScriptBridge.create_callback(_on_web_layout)
	win.rgOnLayout = _js_layout_cb
	var search := str(JavaScriptBridge.eval("location.search", true))
	if "rgtest" in search:
		add_child(preload("res://scripts/ui/web_test_hook.gd").new())


func _on_web_layout(_args: Array) -> void:
	_update.call_deferred()


## W przeglądarce: wcięcia w pikselach canvasu (= okna gry) z window.rgSafeArea, które liczy
## strona z CSS env(safe-area-inset-*) (Safari na iPhonie, Chrome na Androidzie na pełnym
## ekranie). Bez tej strony (inny szablon HTML) mierzymy env() sami. Bez obsługi env() wychodzi 0.
func _web_insets() -> Vector4i:
	var shell: Variant = JavaScriptBridge.eval("window.rgSafeArea ? window.rgSafeArea.join(',') : ''", true)
	if typeof(shell) == TYPE_STRING and str(shell).split(",").size() == 4:
		var q := str(shell).split(",")
		return Vector4i(q[0].to_int(), q[1].to_int(), q[2].to_int(), q[3].to_int())
	var js := """(function () {
		var d = document.getElementById('rg-safe');
		if (!d) {
			d = document.createElement('div');
			d.id = 'rg-safe';
			d.style.cssText = 'position:fixed;left:0;top:0;width:0;height:0;visibility:hidden;pointer-events:none;' +
				'padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left);';
			document.body.appendChild(d);
		}
		var s = getComputedStyle(d), r = window.devicePixelRatio || 1;
		return [s.paddingLeft, s.paddingTop, s.paddingRight, s.paddingBottom]
			.map(function (v) { return Math.ceil((parseFloat(v) || 0) * r); }).join(',');
	})()"""
	var res: Variant = JavaScriptBridge.eval(js, true)
	if typeof(res) != TYPE_STRING:
		return Vector4i.ZERO
	var p := str(res).split(",")
	if p.size() != 4:
		return Vector4i.ZERO
	return Vector4i(p[0].to_int(), p[1].to_int(), p[2].to_int(), p[3].to_int())


## Okno większe niż monitor (np. 1440x810 na laptopie 1366x768) wychodzi poza ekran razem
## z pedałem gazu i pauzą. Na komputerze zmniejszamy je do największej wielokrotności
## 480x270, która mieści się na monitorze, i ustawiamy na środku.
func _fit_window_to_screen() -> void:
	if not OS.has_feature("pc") or OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	if Engine.has_method("is_embedded_in_editor") and Engine.call("is_embedded_in_editor"):
		return
	var window := get_window()
	if window.mode != Window.MODE_WINDOWED:
		return
	var usable := DisplayServer.screen_get_usable_rect(window.current_screen)
	if usable.size.x <= 0 or usable.size.y <= 0:
		return
	var room := usable.size - WINDOW_DECOR
	if window.size.x <= room.x and window.size.y <= room.y:
		return
	var s := mini(floori(float(room.x) / BASE_SIZE.x), floori(float(room.y) / BASE_SIZE.y))
	var target := BASE_SIZE * s if s >= 1 else room
	window.size = target
	window.position = usable.position + (usable.size - target) / 2
