extends Node
## Skalowanie "pixel perfect" bez szerokich czarnych pasów i bezpieczny obszar ekranu.
##
## Skala: Godot w trybie skalowania całkowitego poszerza widok tylko w jednej osi, a resztę
## ekranu zostawia czarną (np. iPhone w Safari: ok. 20% ekranu). Tutaj dobieramy rozmiar
## widoku tak, by pokrył cały ekran: skala = największa całkowita, przy której bezpieczny
## obszar ekranu (bez wcięć) ma co najmniej [member ui_min] px widoku, a widok = ekran / skala.
## Pasy mają wtedy najwyżej (skala - 1) pikseli urządzenia. Gdy okno jest mniejsze, skala jest
## ułamkowa: obraz traci ostrość pikseli, ale cała gra jest widoczna.
##
## Skala zależy od fizycznego rozmiaru ekranu ([member ui_min]): komputer (bez ekranu dotykowego)
## ma widok co najmniej [constant BASE_SIZE] (480x270), tablet [constant UI_MIN_TABLET],
## a telefon [constant UI_MIN_PHONE], więc na telefonie piksel jest fizycznie większy (napisy,
## przyciski i ikony ok. 1,7× większe niż przy 480x270). Przykłady: iPhone 15 w Safari: skala 5,
## widok 440x205; Android 20:9 (2400x1080): 5, widok 480x216; iPhone SE: 3, 444x213; iPad:
## 6, ok. 395x275; komputer 1920x1080: 4, 480x270 (bez zmian).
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
## w przeglądarce), niezależnie od skali. Przyciski bez napisu (strzałki, pauza, próbki lakieru)
## dostają też tyle szerokości. Ekrany muszą to zmieścić (audyt układu sprawdza rozmiar).
## Wyłączenie dla jednego przycisku: metadana "no_touch_min".
##
## Powiększenie ([member zoom]): ekran, który o nie prosi ([method set_zoom_wanted], wyścig),
## rysuje swoją scenę w pikselach [member zoom] razy większych niż piksel widoku (całkowicie,
## więc piksele zostają ostre). Skala widoku i powiększenie liczone są wtedy od skali dla 480x270
## i dają razem największy iloczyn (pikseli urządzenia na piksel sceny), przy którym bezpieczny
## obszar sceny ma co najmniej [constant ZOOM_MIN_SIZE] px na telefonie albo
## [constant ZOOM_MIN_LARGE] px na większym ekranie, więc na telefonie scena jest względnie
## większa (deska ok. 40% wysokości zamiast 30%). Telefon rozpoznajemy po fizycznym rozmiarze
## ekranu: ekran dotykowy, którego krótszy bok ma mniej niż [constant PHONE_MAX_PT] punktów
## (ok. 9 cm). Przykłady: iPhone w Safari i Android 20:9: 2× (scena ok. 300–370 x 135–170);
## telefon 16:9 i komputer 1920x1080: widok 640x360, scena 320x180; komputer 1440x1080: scena
## 360x270; iPad: scena 398x278. Gdy nie ma miejsca (np. okno 960x540), [member zoom] = 1.
## Okna nad powiększoną sceną (pauza) mają własne powiększenie [member overlay_zoom]: piksel
## możliwie bliski pikselowi zwykłych ekranów (na telefonie nie mniejszy).

signal layout_changed

## Najmniejszy bezpieczny obszar widoku na komputerze (i w oknie bez ekranu dotykowego).
const BASE_SIZE := Vector2i(480, 270)
## Najmniejszy bezpieczny obszar interfejsu na telefonie (px widoku); ekrany muszą się w nim
## zmieścić. Wysokość 190 mieści menu (5 przycisków w kolumnie) pod paskiem walut.
const UI_MIN_PHONE := Vector2i(360, 190)
## To samo na tablecie (iPad: skala 6, jak scena wyścigu).
const UI_MIN_TABLET := Vector2i(360, 240)
## Margines od lewej i prawej krawędzi na zaokrąglone rogi telefonu (px widoku). Używany tylko
## z nadmiaru szerokości ponad [member ui_min] (w wyścigu ponad 480 px), więc układ 16:9 i 4:3
## się nie zmienia.
const CORNER_MARGIN := 12
## Zapas na pasek tytułu i ramkę okna przy dopasowaniu okna do monitora (px urządzenia).
const WINDOW_DECOR := Vector2i(16, 64)
## Najmniejszy rozmiar przycisku dotykowego w punktach ekranu (zalecenie Apple: 44 pt;
## Android zaleca 48 dp).
const TOUCH_MIN_PT := 44.0
## Najmniejszy bezpieczny obszar powiększonej sceny (px sceny); układ wyścigu jest pod niego
## zaprojektowany (Android 20:9 z wcięciem na kamerę: 282x135).
const ZOOM_MIN_SIZE := Vector2i(280, 135)
## To samo na komputerze i tablecie: deska zajmuje najwyżej 30% wysokości (1920x1080: scena
## 320x180 bez 2 x 6 px marginesu na rogi).
const ZOOM_MIN_LARGE := Vector2i(300, 180)
## Telefon: krótszy bok ekranu poniżej tylu punktów (pt / dp / px CSS, ok. 0,16 mm każdy).
## Telefony poziomo mają 320–430, tablety od ok. 740.
const PHONE_MAX_PT := 560.0

## Wcięcia interfejsu w pikselach widoku: x = lewo, y = góra, z = prawo, w = dół.
var insets := Vector4.ZERO
## Bieżąca skala (piksele urządzenia na piksel widoku; ułamkowa tylko w bardzo małym oknie).
var scale := 1.0
## Najmniejsza wysokość przycisku w pikselach widoku: [constant TOUCH_MIN_PT] przeliczone
## przez gęstość ekranu i skalę; 0 bez ekranu dotykowego (komputer z myszą).
var touch_min := 0.0
## Powiększenie sceny, która o nie prosi (piksele widoku na piksel sceny); 1 = bez powiększenia.
var zoom := 1
## Ekran telefonu (dotykowy i mały, patrz [constant PHONE_MAX_PT]).
var is_phone := false
## Najmniejszy bezpieczny obszar widoku dla tego ekranu: [constant BASE_SIZE] na komputerze,
## [constant UI_MIN_TABLET] na tablecie, [constant UI_MIN_PHONE] na telefonie.
var ui_min := BASE_SIZE
## Powiększenie okien nad powiększoną sceną (pauza w wyścigu): skala widoku razy ono jest
## możliwie bliska skali zwykłych ekranów, na telefonie nie mniejsza (iPhone: widok 3×,
## pauza 2× = 6 przy zwykłych 5; Android 20:9: 4 × 2 = 8 przy 5). 1 bez powiększenia.
var overlay_zoom := 1
var _zoom_wanted := false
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
## Wcięcia z ostatniego [method _update] (px urządzenia).
var _last_px := Vector4i(-1, -1, -1, -1)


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
	elif OS.has_feature("mobile"):
		# Aplikacja na telefonie: obrót o 180° przenosi wcięcie (aparat) na drugą stronę bez zmiany
		# rozmiaru okna, więc system nie zgłasza size_changed. Wcięcia sprawdzamy co 0,5 s.
		var t := Timer.new()
		t.wait_time = 0.5
		t.timeout.connect(_check_insets)
		add_child(t)
		t.start()
	_fit_window_to_screen()
	_update()


func _check_insets() -> void:
	if _screen_insets(get_window().size) != _last_px:
		_update()


## Telefon albo tablet (także udawany parametrem --touch-dpr). Na komputerze Godot zgłasza ekran
## dotykowy, bo mysz udaje dotyk (pointing/emulate_touch_from_mouse), więc [member touch_min]
## tego nie rozstrzyga.
func is_touch_device() -> bool:
	return _forced_dpr > 0.0 or OS.has_feature("mobile") or OS.has_feature("web_android") \
		or OS.has_feature("web_ios")


## Wymusza wcięcia ekranu w pikselach urządzenia (null = z systemu). Do zrzutów i testów.
func set_debug_insets(px: Variant) -> void:
	_forced_insets = px
	_update()


## Ekran prosi o powiększenie na telefonie (wyścig: true w _ready, false przy wyjściu).
## Wynik w [member zoom]; zmiana ogłasza [signal layout_changed].
func set_zoom_wanted(on: bool) -> void:
	if _zoom_wanted == on:
		return
	_zoom_wanted = on
	if is_inside_tree():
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
	_last_px = px
	var safe := Vector2i(maxi(1, screen.x - px.x - px.z), maxi(1, screen.y - px.y - px.w))
	var dpr := _touch_dpr()
	is_phone = dpr > 0.0 and minf(safe.x, safe.y) / dpr < PHONE_MAX_PT
	ui_min = BASE_SIZE if dpr <= 0.0 else (UI_MIN_PHONE if is_phone else UI_MIN_TABLET)
	var k := _fit_scale(screen, px, ui_min)
	var s := k
	var z := 1
	var oz := 1
	var min_size := ui_min
	if _zoom_wanted:
		# Wyścig: skala widoku i powiększenie sceny jak przy widoku 480x270 (patrz _best_zoom).
		min_size = BASE_SIZE
		s = mini(floori(float(safe.x) / BASE_SIZE.x), floori(float(safe.y) / BASE_SIZE.y))
		if s >= 1:
			var best := _best_zoom(screen, px, s, ZOOM_MIN_SIZE if is_phone else ZOOM_MIN_LARGE)
			s = best.x
			z = best.y
			# Na telefonie w górę (Android 20:9: widok 4×, pauza 2× = 8 zamiast 4), gdzie indziej
			# do najbliższej (komputer 1920x1080: widok 3×, pauza 1×, jak dotąd).
			var r := float(maxi(k, 1)) / s
			oz = maxi(1, ceili(r - 0.001) if is_phone else roundi(r))
	var content: Vector2i
	var stretch := Window.CONTENT_SCALE_STRETCH_INTEGER
	if s >= 1:
		scale = float(s)
		content = Vector2i(floori(float(screen.x) / s), floori(float(screen.y) / s))
	else:
		# Okno mniejsze niż najmniejszy widok: skala ułamkowa, żeby nic nie wyszło poza ekran.
		scale = minf(float(safe.x) / min_size.x, float(safe.y) / min_size.y)
		content = Vector2i(ceili(screen.x / scale), ceili(screen.y / scale))
		stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	if window.content_scale_stretch != stretch:
		window.content_scale_stretch = stretch
	if window.content_scale_size != content:
		window.content_scale_size = content

	var touch := ceilf(TOUCH_MIN_PT * maxf(dpr, 0.5) / scale) if dpr > 0.0 else 0.0
	var touch_changed := touch != touch_min
	touch_min = touch
	if touch_changed:
		for b in get_tree().root.find_children("*", "BaseButton", true, false):
			fit_touch(b)

	var e := _view_insets(px, content, scale, min_size.x)
	var zoom_changed := z != zoom or oz != overlay_zoom
	zoom = z
	overlay_zoom = oz
	if e != insets or touch_changed or zoom_changed:
		insets = e
		for entry in _screens.duplicate():
			var root: Control = entry[0].get_ref()
			if root == null:
				_screens.erase(entry)
			else:
				_apply_fit(root, entry[1])
		layout_changed.emit()


## Największa skala całkowita, przy której bezpieczny obszar widoku ma co najmniej
## [param min_size] px; 0, gdy nie mieści się nawet przy skali 1.
func _fit_scale(screen: Vector2i, px: Vector4i, min_size: Vector2i) -> int:
	for k in range(mini(screen.x / min_size.x, screen.y / min_size.y), 0, -1):
		var content := Vector2i(floori(float(screen.x) / k), floori(float(screen.y) / k))
		var room := Vector2(content.x - ceilf(px.x / float(k)) - ceilf(px.z / float(k)),
			content.y - ceilf(px.y / float(k)) - ceilf(px.w / float(k)))
		if room.x >= min_size.x and room.y >= min_size.y:
			return k
	return 0


## Wcięcia w pikselach widoku przy danej skali: wcięcia ekranu i zaokrąglone rogi (margines
## z lewej i prawej tylko z nadmiaru szerokości ponad [param min_w] px).
func _view_insets(px: Vector4i, content: Vector2i, s: float, min_w: int = BASE_SIZE.x) -> Vector4:
	var e := Vector4(ceilf(px.x / s), ceilf(px.y / s), ceilf(px.z / s), ceilf(px.w / s))
	var room := float(content.x) - e.x - e.z - min_w
	var corner := clampf(floorf(room / 2.0), 0.0, CORNER_MARGIN)
	e.x = maxf(e.x, corner)
	e.z = maxf(e.z, corner)
	return e


## Skala widoku i powiększenie sceny: największy iloczyn (piksele urządzenia na piksel sceny),
## przy którym bezpieczny obszar sceny ma co najmniej [param min_size]; przy równym iloczynie
## większa skala widoku. Skala widoku spada najwyżej do 2/3 zwykłej (okna bez powiększenia, np.
## pauza i wynik, nie robią się o połowę mniejsze). Zwraca (skala, powiększenie); bez miejsca
## (s_max, 1).
func _best_zoom(screen: Vector2i, px: Vector4i, s_max: int, min_size: Vector2i) -> Vector2i:
	var best := Vector2i(s_max, 1)
	var best_k := s_max
	for s in range(s_max, maxi(1, ceili(s_max * 2.0 / 3.0)) - 1, -1):
		var content := Vector2i(floori(float(screen.x) / s), floori(float(screen.y) / s))
		var e := _view_insets(px, content, s)
		for z in range(2, 5):
			if s * z <= best_k:
				continue
			var ez := (e / float(z)).ceil()
			var room := Vector2(floorf(float(content.x) / z) - ez.x - ez.z,
				floorf(float(content.y) / z) - ez.y - ez.w)
			if room.x >= min_size.x and room.y >= min_size.y:
				best = Vector2i(s, z)
				best_k = s * z
	return best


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


## Piksele urządzenia na punkt ekranu (devicePixelRatio w przeglądarce, dpi/160 na Androidzie,
## skala ekranu na iOS); 0 bez ekranu dotykowego. Wersja na komputer zawsze daje 0: Godot zgłasza
## tam ekran dotykowy, bo mysz udaje dotyk (pointing/emulate_touch_from_mouse).
func _touch_dpr() -> float:
	if _forced_dpr > 0.0:
		return _forced_dpr
	if OS.has_feature("web"):
		# Główny wskaźnik to palec (telefon, tablet). DisplayServer.is_touchscreen_available()
		# zgłasza dotyk także w przeglądarce na komputerze (mysz udaje dotyk), a WebKit na
		# komputerze ma „ontouchstart”; laptop z ekranem dotykowym ma główny wskaźnik „fine”.
		var v: Variant = JavaScriptBridge.eval(
			"(window.matchMedia && matchMedia('(pointer: coarse)').matches) ? (window.devicePixelRatio || 1) : 0",
			true)
		return float(v) if typeof(v) in [TYPE_FLOAT, TYPE_INT] else 0.0
	if OS.has_feature("android"):
		return DisplayServer.screen_get_dpi() / 160.0
	if OS.has_feature("ios"):
		return DisplayServer.screen_get_scale()
	return 0.0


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
