class_name Dashboard
extends Control
## Deska rozdzielcza wyścigu: pas [constant HEIGHT] px na dole sceny i przyciski biegów nad nim.
## Na telefonie scena wyścigu jest powiększona ([member PixelScaler.zoom], zwykle 2×), więc deska
## zajmuje ok. 35–40% wysokości ekranu; wymiary niżej są w pikselach sceny.
##
## Od lewej, na całą szerokość bezpiecznego obszaru: pedały SPRZĘGŁO i HAMULEC (nad nimi,
## nad deską, przyciski ▲ BIEG + i ▼ BIEG −); obrotomierz z listwą diod zmiany biegu i numerem
## biegu w okienku; prędkościomierz z prędkością w okienku; doładowanie TURBO (tylko auta
## z turbo) nad lewarkiem skrzyni, który przesuwa się przy każdej zmianie biegu; pedał GAZ.
## Wolne miejsce rozkłada się równo między grupy (zegary trzymają się razem).
##
## Grafiki i ich układ (okienka wyświetlaczy, osie wskazówek, kulisa lewarka) pochodzą
## z generatora (assets/hud, hud/dash.json). Obszary dotyku ([member TouchPad.hit_rect]) są
## większe niż obrazki: kolumny pedałów na całą wysokość deski i do dolnej krawędzi ekranu,
## skrajne do bocznych krawędzi ekranu, gaz także nad deskę.

const HEIGHT := 54
const LAYOUT_PATH := "res://assets/hud/dash.json"
const LCD_COLOR := Color(0.45, 1.0, 0.55)
const LABEL_COLOR := Color(0.8, 0.8, 0.9)
const PAD_NAMES: Array[String] = ["clutch", "brake", "up", "down", "gas"]
## Lewa grupa: dwie kolumny po PEDAL_COL px (sprzęgło z ▲ nad nim, hamulec z ▼); podpis
## SPRZĘGŁO ma 48 px, więc mieści się nad swoją kolumną z odstępem od podpisu HAMULEC.
const PEDAL_COL := 48
const LEFT_W := PEDAL_COL * 2
## Kolumna gazu przy prawej krawędzi i grupa doładowania z lewarkiem obok niej.
const GAS_W := 42
const RIGHT_W := 30
## Przyciski biegów: rozmiar obrazka i odstęp od górnej krawędzi deski.
const SHIFT_SIZE := Vector2(44, 28)
const SHIFT_GAP := 3
## Obszar dotyku gazu sięga tyle px nad deskę (wygodniej trafić kciukiem).
const GAS_REACH := 30
## Najwięcej wolnego miejsca między obrotomierzem a prędkościomierzem.
const GAUGE_GAP_MAX := 6
## Diody zmiany biegu (od lewej): zapalają się co LED_STEP obr./min do optymalnego momentu.
const LED_COLORS: Array[String] = ["green", "green", "green", "yellow", "yellow", "yellow", "red", "red"]
const LED_STEP := 200.0
## Czas przesunięcia gałki lewarka między biegami (s).
const KNOB_TIME := 0.15
## Opóźnienie turbiny: narastanie i spadek doładowania (stałe czasowe, s).
const BOOST_RISE := 0.35
const BOOST_FALL := 0.12

## Wcięcia ekranu w pikselach sceny (x lewo, y góra, z prawo, w dół): tło i obszary dotyku
## skrajnych pedałów sięgają pod nie. Ustawia scena wyścigu.
var edge_insets := Vector4.ZERO:
	set(value):
		edge_insets = value
		_layout()
var tacho: Gauge
var speedo: Gauge
## Wskaźnik doładowania (segmenty 0–2 bar).
var turbo: TextureProgressBar
var pads := {}
## Doładowanie pokazywane na wskaźniku (bar).
var boost := 0.0
## Bieg pokazywany na lewarku (zmiana uruchamia animację gałki).
var shown_gear := -1

var _layout_data := {}
var _bg: TextureRect
var _labels := {}
var _led_strip: TextureRect
var _leds: Array[TextureRect] = []
var _led_tex := {}
var _gear_label: Label
var _speed_label: Label
var _turbo_box: Control
var _turbo_max := 2.0
var _turbo_segments := 9
var _shifter: TextureRect
var _knob: TextureRect
var _knob_tween: Tween
var _gate_gears := 6
var _units := "kmh"
var _blink := 0.0
var _spec := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_data = (load(LAYOUT_PATH) as JSON).data
	_bg = TextureRect.new()
	_bg.texture = preload("res://assets/hud/dash_bg.png")
	_bg.stretch_mode = TextureRect.STRETCH_TILE
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)

	_add_pad("clutch", "pedal_clutch")
	_add_pad("brake", "pedal_brake")
	_add_pad("gas", "pedal_gas")
	_add_pad("up", "shift_up")
	_add_pad("down", "shift_down")
	_add_label("clutch", "SPRZĘGŁO")
	_add_label("brake", "HAMULEC")
	_add_label("gas", "GAZ")

	var t: Dictionary = _layout_data["tacho"]
	tacho = _make_gauge(t, preload("res://assets/hud/needle_tacho.png"))
	tacho.dial = preload("res://assets/hud/tacho.png")
	tacho.max_value = 10000.0
	_gear_label = _add_lcd_label(tacho, t["lcd"])
	_gear_label.text = "1"

	var s: Dictionary = _layout_data["speedo"]
	speedo = _make_gauge(s, preload("res://assets/hud/needle_speedo.png"))
	set_units("kmh")
	_speed_label = _add_lcd_label(speedo, s["lcd"])
	_speed_label.text = "0"

	# Doładowanie: napis TURBO i segmenty (zgaszone pod spodem, zapalone odsłaniane od lewej).
	var tb: Dictionary = _layout_data["turbo"]
	_turbo_max = float(tb["max_bar"])
	_turbo_segments = int(tb["segments"])
	_turbo_box = Control.new()
	_turbo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_turbo_box)
	turbo = TextureProgressBar.new()
	turbo.texture_under = preload("res://assets/hud/turbo_off.png")
	turbo.texture_progress = preload("res://assets/hud/turbo_on.png")
	turbo.min_value = 0.0
	turbo.max_value = _turbo_max
	turbo.step = 0.0
	turbo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turbo_box.add_child(turbo)
	var tl := _make_label("TURBO", _turbo_box)
	var bar_w := turbo.texture_under.get_width()
	_turbo_box.size = Vector2(maxf(bar_w, tl.get_minimum_size().x), 20)
	tl.position = Vector2(floorf((_turbo_box.size.x - tl.get_minimum_size().x) / 2.0), 0)
	turbo.position = Vector2(floorf((_turbo_box.size.x - bar_w) / 2.0), 12)
	_turbo_box.visible = false

	_led_strip = TextureRect.new()
	_led_strip.texture = preload("res://assets/hud/led_strip.png")
	_led_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_led_strip)
	for c in ["off", "green", "yellow", "red"]:
		_led_tex[c] = load("res://assets/hud/led_%s.png" % c)
	var leds: Dictionary = _layout_data["leds"]
	for i in int(leds["count"]):
		var led := TextureRect.new()
		led.texture = _led_tex["off"]
		led.mouse_filter = Control.MOUSE_FILTER_IGNORE
		led.position = Vector2(float(leds["x0"]) + i * float(leds["pitch"]), float(leds["y"]))
		_led_strip.add_child(led)
		_leds.append(led)

	_shifter = TextureRect.new()
	_shifter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shifter)
	_knob = TextureRect.new()
	_knob.texture = preload("res://assets/hud/shifter_knob.png")
	_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shifter.add_child(_knob)
	_set_gate(6)

	resized.connect(_layout)
	_layout()


func _make_gauge(data: Dictionary, needle: Texture2D) -> Gauge:
	var g := Gauge.new()
	g.needle = needle
	g.hub = preload("res://assets/hud/gauge_hub.png")
	var piv: Array = data["needle_pivot"]
	g.needle_pivot = Vector2(piv[0], piv[1])
	var c: Array = data["center"]
	g.center = Vector2(c[0], c[1])
	var zr: Array = data["zone_radius"]
	g.zone_radius = Vector2(zr[0], zr[1])
	add_child(g)
	return g


func _add_pad(pad_name: String, tex: String) -> void:
	var p := TouchPad.new()
	p.name = "Pad_" + pad_name
	p.texture_up = load("res://assets/hud/%s.png" % tex)
	p.texture_down = load("res://assets/hud/%s_down.png" % tex)
	var info: Variant = _layout_data.get(tex)
	if info is Dictionary and (info as Dictionary).has("plate"):
		var pr: Array = info["plate"]
		p.plate_rect = Rect2(pr[0], pr[1], pr[2], pr[3])
	add_child(p)
	pads[pad_name] = p


func _make_label(text: String, parent: Node) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.modulate = LABEL_COLOR
	parent.add_child(l)
	return l


func _add_label(pad_name: String, text: String) -> void:
	_labels[pad_name] = _make_label(text, self)


## Cyfry w okienku zegara: Rev Pixel 24 (wersaliki 14 px) na środku okienka [x, y, w, h].
## Napis leży w przycinającym pudełku okienka (wiersz czcionki 24 px jest wyższy niż okienko).
func _add_lcd_label(gauge: Gauge, lcd: Array) -> Label:
	var box := Control.new()
	box.clip_contents = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(lcd[0], lcd[1])
	box.size = Vector2(lcd[2], lcd[3])
	gauge.add_child(box)
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", LCD_COLOR)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("outline_size", 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	l.position = Vector2(0, floorf((float(lcd[3]) - 14.0) / 2.0) - 6.0)
	l.size = Vector2(lcd[2], 24)
	box.add_child(l)
	return l


func set_units(units: String) -> void:
	_units = units
	if units == "mph":
		speedo.max_value = 200.0
		speedo.dial = preload("res://assets/hud/speedo_mph.png")
	else:
		speedo.max_value = 300.0
		speedo.dial = preload("res://assets/hud/speedo_kmh.png")


## Prędkość w jednostkach gracza.
func speed_in_units(mps: float) -> float:
	return mps * (2.23694 if _units == "mph" else 3.6)


## Auto gracza: kulisa lewarka według liczby biegów, wskaźnik turbo tylko z doładowaniem.
func set_car(car: CarPhysics) -> void:
	_spec = car.spec
	_set_gate(car.gear_count())
	_turbo_box.visible = has_turbo()
	boost = 0.0
	turbo.value = 0.0
	shown_gear = car.gear
	_knob.position = _knob_pos(car.gear, car.gear)
	_gear_label.text = gear_text(car.gear)
	_layout()


func has_turbo() -> bool:
	return CarDB.turbo_bar(_spec) > 0.0


static func gear_text(g: int) -> String:
	return "N" if g <= 0 else str(g)


func _set_gate(gears: int) -> void:
	_gate_gears = clampi(gears, 6, 8)
	_shifter.texture = load("res://assets/hud/shifter_%d.png" % _gate_gears)
	_shifter.size = _shifter.texture.get_size()


## Środek gałki dla biegu (współrzędne kulisy). Luz: środkowy rząd w kolumnie [param from_gear].
func _knob_center(g: int, from_gear: int) -> Vector2:
	var sh: Dictionary = _layout_data["shifter"]
	var ref := g if g > 0 else maxi(from_gear, 1)
	var col := (ref - 1) / 2
	var x := float(sh["x0"]) + float(sh["pitch"]) * col
	var y := float(sh["mid"])
	if g > 0:
		y = float(sh["top"]) if g % 2 == 1 else float(sh["bottom"])
	return Vector2(x, y)


func _knob_pos(g: int, from_gear: int) -> Vector2:
	var half := float(_layout_data["shifter"]["knob"]) / 2.0
	return _knob_center(g, from_gear) - Vector2(half, half)


## Gałka jedzie po rowkach kulisy: do środkowego rzędu, wzdłuż niego i do nowego biegu.
func _animate_knob(from_g: int, to_g: int) -> void:
	if _knob_tween:
		_knob_tween.kill()
	var half := float(_layout_data["shifter"]["knob"]) / 2.0
	var mid := float(_layout_data["shifter"]["mid"]) - half
	var path: Array[Vector2] = [_knob.position]
	var a := Vector2(_knob.position.x, mid)
	var target := _knob_pos(to_g, from_g)
	var b := Vector2(target.x, mid)
	for p in [a, b, target]:
		if not p.is_equal_approx(path[path.size() - 1]):
			path.append(p)
	if path.size() < 2:
		return
	_knob_tween = create_tween()
	var step := KNOB_TIME / float(path.size() - 1)
	for i in range(1, path.size()):
		_knob_tween.tween_property(_knob, "position", path[i], step)


## Deska leży w bezpiecznym obszarze ekranu (pedały i przyciski z dala od wcięcia na kamerę
## i zaokrąglonych rogów); tło i obszary dotyku skrajnych pedałów sięgają krawędzi ekranu.
func _layout() -> void:
	if _shifter == null:
		return
	var w := floorf(size.x)
	var e := edge_insets
	_bg.position = Vector2(-e.x, 0)
	_bg.size = Vector2(w + e.x + e.z, HEIGHT + e.w)

	# Wolne miejsce: między zegarami najwyżej GAUGE_GAP_MAX, reszta po równo między grupy.
	var fixed := LEFT_W + tacho.size.x + speedo.size.x + RIGHT_W + GAS_W
	var spare := maxf(0.0, w - fixed)
	var g_mid := floorf(minf(spare / 4.0, GAUGE_GAP_MAX))
	var g := floorf((spare - g_mid) / 3.0)

	# Lewa grupa (lewy kciuk): sprzęgło i hamulec, nad nimi ▲ BIEG + i ▼ BIEG −.
	var shift_y := -SHIFT_SIZE.y - SHIFT_GAP
	var hit_top := shift_y - 4.0
	var brake_hit_w := PEDAL_COL + floorf(g / 2.0)
	_place_pad("up", Vector2(_center_x(0, "up"), shift_y),
		Rect2(-e.x, hit_top, PEDAL_COL + e.x, -hit_top - 1.0))
	_place_pad("down", Vector2(_center_x(1, "down"), shift_y),
		Rect2(PEDAL_COL, hit_top, brake_hit_w, -hit_top - 1.0))
	var pedal_y: float = HEIGHT - 2.0 - (pads["clutch"] as TouchPad).size.y
	_place_pad("clutch", Vector2(_center_x(0, "clutch"), pedal_y),
		Rect2(-e.x, -1, PEDAL_COL + e.x, HEIGHT + 1 + e.w))
	_place_pad("brake", Vector2(_center_x(1, "brake"), pedal_y),
		Rect2(PEDAL_COL, -1, brake_hit_w, HEIGHT + 1 + e.w))
	_center_label("clutch", PEDAL_COL / 2.0)
	_center_label("brake", PEDAL_COL * 1.5)

	# Środek: obrotomierz z diodami nad nim i prędkościomierz.
	var tx := LEFT_W + g
	tacho.position = Vector2(tx, HEIGHT - tacho.size.y)
	_led_strip.position = Vector2(tx + floorf((tacho.size.x - _led_strip.size.x) / 2.0), 0)
	var sx := tx + tacho.size.x + g_mid
	speedo.position = Vector2(sx, HEIGHT - 1.0 - speedo.size.y)

	# Prawa grupa (prawy kciuk): doładowanie nad lewarkiem, gaz przy krawędzi.
	var rx := sx + speedo.size.x + g
	var turbo_on := _turbo_box.visible
	_turbo_box.position = Vector2(rx + floorf((RIGHT_W - _turbo_box.size.x) / 2.0), 0)
	var shifter_y := HEIGHT - 1.0 - _shifter.size.y if turbo_on else floorf(pedal_y + 4.0)
	_shifter.position = Vector2(rx + floorf((RIGHT_W - _shifter.size.x) / 2.0), shifter_y)
	var gas: TouchPad = pads["gas"]
	var gas_cx := w - GAS_W / 2.0
	var gas_hit_x := w - GAS_W - floorf(g / 2.0)
	_place_pad("gas", Vector2(floorf(gas_cx - gas.size.x / 2.0), pedal_y),
		Rect2(gas_hit_x, -GAS_REACH, w - gas_hit_x + e.z, HEIGHT + GAS_REACH + e.w))
	_center_label("gas", gas_cx)


func _center_x(slot: int, pad_name: String) -> float:
	var p: TouchPad = pads[pad_name]
	return floorf(PEDAL_COL * (slot + 0.5) - p.size.x / 2.0)


func _place_pad(pad_name: String, pos: Vector2, hit: Rect2) -> void:
	var p: TouchPad = pads[pad_name]
	p.position = pos
	p.hit_rect = hit


## Podpis nad pedałem (Rev Pixel 12, wersaliki w wierszach 3–9 deski).
func _center_label(pad_name: String, center_x: float) -> void:
	var l: Label = _labels[pad_name]
	var lw := l.get_minimum_size().x
	l.position = Vector2(floorf(center_x - lw / 2.0), 0)


## Nazwa pedału/przycisku pod punktem ekranu ("" = nic). Przy nakładaniu się obszarów
## wygrywa element, którego obrazek jest bliżej.
func pad_at(global_pos: Vector2) -> String:
	var local := get_global_transform().affine_inverse() * global_pos
	var best := ""
	var best_d := INF
	for pad_name in PAD_NAMES:
		var p: TouchPad = pads[pad_name]
		if p.hit_rect.has_point(local):
			var d := local.distance_to(p.position + p.size / 2.0)
			if d < best_d:
				best_d = d
				best = pad_name
	return best


func set_pad_down(pad_name: String, is_down: bool) -> void:
	if pads.has(pad_name):
		pads[pad_name].down = is_down


## Pulsujące obwódki (podpowiedzi przed startem) na pedałach i przyciskach z [param names];
## pozostałe gasną.
func set_glow(names: Array) -> void:
	for pad_name in PAD_NAMES:
		(pads[pad_name] as TouchPad).glow = pad_name in names


## Nazwy pedałów i przycisków, które teraz pulsują.
func glowing() -> Array[String]:
	var out: Array[String] = []
	for pad_name in PAD_NAMES:
		if (pads[pad_name] as TouchPad).glow:
			out.append(pad_name)
	return out


## Okno obrotów startu na obrotomierzu (zielone) i czerwone pole.
func set_tacho_zones(redline: float, launch_window: Vector2) -> void:
	var zones := [[redline, 10000.0, Color(0.92, 0.16, 0.19)]]
	if launch_window.y > launch_window.x:
		zones.append([launch_window.x, launch_window.y, Color(0.25, 0.9, 0.38)])
	tacho.set_zones(zones)


## Stan diody [param i] (0 = pierwsza z lewej): "off", "green", "yellow" albo "red".
## Od optymalnego momentu zmiany biegu wszystkie diody migają (poza najwyższym biegiem
## i postojem na linii startu).
static func led_state(i: int, rpm: float, shift_rpm: float, blink_on: bool, can_shift: bool) -> String:
	if can_shift and rpm >= shift_rpm:
		return LED_COLORS[i] if blink_on else "off"
	var threshold := shift_rpm - LED_STEP * (LED_COLORS.size() - i)
	return LED_COLORS[i] if rpm >= threshold else "off"


func update_car(car: CarPhysics, shift_rpm: float, delta: float) -> void:
	_blink = fmod(_blink + delta, 1.0)
	var blink_on := fmod(_blink, 0.125) < 0.0625
	tacho.value = car.rpm
	var spd := speed_in_units(car.speed)
	speedo.value = spd
	_speed_label.text = str(roundi(spd))
	_gear_label.text = gear_text(car.gear)

	var can_shift := car.gear > 0 and car.gear < car.gear_count() and not car.hold
	for i in _leds.size():
		_leds[i].texture = _led_tex[led_state(i, car.rpm, shift_rpm, blink_on, can_shift)]

	if car.gear != shown_gear:
		var from := shown_gear
		shown_gear = car.gear
		_animate_knob(from, car.gear)

	if _turbo_box.visible:
		var thr := car.throttle if car.shift_timer <= 0.0 and not car.limiter_cut else 0.0
		var target := CarDB.boost_target(car.spec, car.rpm, thr)
		var tau := BOOST_RISE if target > boost else BOOST_FALL
		boost += (target - boost) * (1.0 - exp(-delta / tau))
		# Całe segmenty (bez połówek przy odsłanianiu obrazka).
		var seg := _turbo_max / _turbo_segments
		turbo.value = floorf(boost / seg + 0.001) * seg
