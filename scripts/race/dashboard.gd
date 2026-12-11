class_name Dashboard
extends Control
## Deska rozdzielcza wyścigu: pas [constant HEIGHT] px na dole ekranu i przyciski biegów nad nim.
##
## Od lewej: pedały SPRZĘGŁO i HAMULEC, nad nimi przyciski ▲ BIEG + i ▼ BIEG −; obrotomierz
## z listwą diod zmiany biegu i numerem biegu w okienku; prędkościomierz (na środku ekranu)
## z prędkością w okienku; wskaźnik doładowania TURBO (tylko auta z turbo); lewarek skrzyni,
## który przesuwa się przy każdej zmianie biegu; pedał GAZ.
##
## Grafiki i ich układ (okienka wyświetlaczy, osie wskazówek, kulisa lewarka) pochodzą
## z generatora (assets/hud, hud/dash.json). Obszary dotyku ([member TouchPad.hit_rect]) są
## większe niż obrazki (co najmniej 50x50 px widoku, więcej niż 44 pt na każdym telefonie),
## skrajne sięgają krawędzi ekranu, a gaz także nad deskę.

const HEIGHT := 82
const LAYOUT_PATH := "res://assets/hud/dash.json"
const LCD_COLOR := Color(0.45, 1.0, 0.55)
const LABEL_COLOR := Color(0.8, 0.8, 0.9)
const PAD_NAMES: Array[String] = ["clutch", "brake", "up", "down", "gas"]
## Lewa grupa: dwie kolumny po SLOT_W px (sprzęgło z ▲ nad nim, hamulec z ▼).
const SLOT_W := 50
const LEFT_W := SLOT_W * 2
## Przyciski biegów: wysokość obrazka i odstęp od górnej krawędzi deski.
const SHIFT_H := 44
const SHIFT_GAP := 4
## Obszar dotyku gazu sięga tyle px nad deskę (wygodniej trafić kciukiem).
const GAS_REACH := 72
const GAP := 6
## Diody zmiany biegu (od lewej): zapalają się co LED_STEP obr./min do optymalnego momentu.
const LED_COLORS: Array[String] = ["green", "green", "green", "yellow", "yellow", "yellow", "red", "red"]
const LED_STEP := 200.0
## Czas przesunięcia gałki lewarka między biegami (s).
const KNOB_TIME := 0.15
## Opóźnienie turbiny: narastanie i spadek doładowania (stałe czasowe, s).
const BOOST_RISE := 0.35
const BOOST_FALL := 0.12

var tacho: Gauge
var speedo: Gauge
var turbo: Gauge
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
	tacho = _make_gauge(t, preload("res://assets/hud/needle_tacho.png"),
		preload("res://assets/hud/gauge_hub.png"))
	tacho.dial = preload("res://assets/hud/tacho.png")
	tacho.max_value = 10000.0
	_gear_label = _add_lcd_label(tacho, t["lcd"])
	_gear_label.text = "1"

	var s: Dictionary = _layout_data["speedo"]
	speedo = _make_gauge(s, preload("res://assets/hud/needle_speedo.png"),
		preload("res://assets/hud/gauge_hub.png"))
	set_units("kmh")
	_speed_label = _add_lcd_label(speedo, s["lcd"])
	_speed_label.text = "0"

	_turbo_box = Control.new()
	_turbo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_turbo_box)
	var tb: Dictionary = _layout_data["turbo"]
	turbo = _make_gauge(tb, preload("res://assets/hud/needle_turbo.png"),
		preload("res://assets/hud/gauge_hub_small.png"), _turbo_box)
	turbo.dial = preload("res://assets/hud/turbo.png")
	turbo.max_value = float(tb["max_bar"])
	turbo.position = Vector2(0, 14)
	var tl := _make_label("TURBO", _turbo_box)
	tl.position = Vector2(floorf((turbo.size.x - tl.get_minimum_size().x) / 2.0), 0)
	_turbo_box.size = Vector2(turbo.size.x, turbo.position.y + turbo.size.y)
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
	var ps := get_node_or_null(^"/root/PixelScaler")
	if ps:
		ps.layout_changed.connect(_layout)
	_layout()


func _make_gauge(data: Dictionary, needle: Texture2D, hub: Texture2D, parent: Node = self) -> Gauge:
	var g := Gauge.new()
	g.needle = needle
	g.hub = hub
	var piv: Array = data["needle_pivot"]
	g.needle_pivot = Vector2(piv[0], piv[1])
	if data.has("zone_radius"):
		var zr: Array = data["zone_radius"]
		g.zone_radius = Vector2(zr[0], zr[1])
	parent.add_child(g)
	return g


func _add_pad(pad_name: String, tex: String) -> void:
	var p := TouchPad.new()
	p.name = "Pad_" + pad_name
	p.texture_up = load("res://assets/hud/%s.png" % tex)
	p.texture_down = load("res://assets/hud/%s_down.png" % tex)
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
func _add_lcd_label(gauge: Gauge, lcd: Array) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", LCD_COLOR)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("outline_size", 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	l.position = Vector2(lcd[0], float(lcd[1]) + floorf((float(lcd[3]) - 14.0) / 2.0) - 6.0)
	l.size = Vector2(lcd[2], 24)
	gauge.add_child(l)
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
	var e := _safe_insets()
	_bg.position = Vector2(-e.x, 0)
	_bg.size = Vector2(w + e.x + e.z, HEIGHT + e.w)

	# Lewa grupa (lewy kciuk): sprzęgło i hamulec, nad nimi ▲ BIEG + i ▼ BIEG −.
	var shift_y := -float(SHIFT_H + SHIFT_GAP)
	var hit_top := shift_y - 6.0
	_place_pad("up", Vector2(_center_x(0, "up"), shift_y),
		Rect2(-e.x, hit_top, SLOT_W + e.x, -hit_top - 1.0))
	_place_pad("down", Vector2(_center_x(1, "down"), shift_y),
		Rect2(SLOT_W, hit_top, SLOT_W, -hit_top - 1.0))
	var pedal_y: float = HEIGHT - 2.0 - (pads["clutch"] as TouchPad).size.y
	_place_pad("clutch", Vector2(_center_x(0, "clutch"), pedal_y),
		Rect2(-e.x, -1, SLOT_W + e.x, HEIGHT + 1 + e.w))
	_place_pad("brake", Vector2(_center_x(1, "brake"), pedal_y),
		Rect2(SLOT_W, -1, SLOT_W, HEIGHT + 1 + e.w))
	_center_label("clutch", SLOT_W / 2.0, 3.0)
	_center_label("brake", SLOT_W * 1.5, 3.0)

	# Prawa grupa (prawy kciuk): gaz przy krawędzi, lewarek obok.
	var gas: TouchPad = pads["gas"]
	var gas_cx := w - SLOT_W / 2.0
	_place_pad("gas", Vector2(floorf(gas_cx - gas.size.x / 2.0), HEIGHT - 2.0 - gas.size.y),
		Rect2(w - SLOT_W - 6, -GAS_REACH, SLOT_W + 6 + e.z, HEIGHT + GAS_REACH + e.w))
	_center_label("gas", gas_cx, 3.0)
	var shifter_x := w - SLOT_W - GAP - _shifter.size.x
	_shifter.position = Vector2(shifter_x, floorf(3.0 + (HEIGHT - 5.0 - _shifter.size.y) / 2.0))

	# Środek: prędkościomierz na środku ekranu, obrotomierz z diodami z lewej, turbo z prawej.
	var turbo_w := _turbo_box.size.x + GAP if _turbo_box.visible else 0.0
	var min_x := LEFT_W + GAP + tacho.size.x + GAP
	var max_x := shifter_x - GAP - turbo_w - speedo.size.x
	var screen_mid := (w + e.z - e.x) / 2.0
	var sx := floorf(clampf(screen_mid - speedo.size.x / 2.0, min_x, maxf(min_x, max_x)))
	speedo.position = Vector2(sx, HEIGHT - 2.0 - speedo.size.y)
	tacho.position = Vector2(sx - GAP - tacho.size.x, HEIGHT - 2.0 - tacho.size.y)
	_led_strip.position = Vector2(tacho.position.x + floorf((tacho.size.x - _led_strip.size.x) / 2.0),
		tacho.position.y - _led_strip.size.y - 2.0)
	_turbo_box.position = Vector2(sx + speedo.size.x + GAP,
		floorf(3.0 + (HEIGHT - 5.0 - _turbo_box.size.y) / 2.0))


func _center_x(slot: int, pad_name: String) -> float:
	var p: TouchPad = pads[pad_name]
	return floorf(SLOT_W * (slot + 0.5) - p.size.x / 2.0)


## Wcięcia ekranu z PixelScaler (bez nazwy autoloadu: testy kompilują tę klasę przed autoloadami).
func _safe_insets() -> Vector4:
	var ps := get_node_or_null(^"/root/PixelScaler")
	return ps.insets if ps else Vector4.ZERO


func _place_pad(pad_name: String, pos: Vector2, hit: Rect2) -> void:
	var p: TouchPad = pads[pad_name]
	p.position = pos
	p.hit_rect = hit


func _center_label(pad_name: String, center_x: float, y: float) -> void:
	var l: Label = _labels[pad_name]
	var lw := l.get_minimum_size().x
	l.position = Vector2(floorf(center_x - lw / 2.0), y)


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
		turbo.value = boost
