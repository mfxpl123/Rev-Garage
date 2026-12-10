class_name Dashboard
extends Control
## Deska rozdzielcza wyścigu (pas 72 px na dole ekranu).
##
## Od lewej: sprzęgło, hamulec, łopatki „-” i „+” (pod lewym kciukiem), w środku
## obrotomierz, diody zmiany biegu, bieg, prędkość cyfrowa i prędkościomierz,
## po prawej kontrolki i pedał gazu (pod prawym kciukiem). Elementy budujemy w kodzie
## i rozkładamy przy każdej zmianie szerokości ekranu. Obszary dotyku pedałów
## i łopatek są większe niż ich obrazki i sięgają nad deskę.

const HEIGHT := 72
const DIM := Color(0.22, 0.22, 0.28)
const LCD_COLOR := Color(0.45, 1.0, 0.55)
const LCD_FONT := preload("res://assets/fonts/PressStart2P-Regular.ttf")

const PAD_NAMES: Array[String] = ["clutch", "brake", "down", "up", "gas"]

var tacho: Gauge
var speedo: Gauge
var pads := {}
var falstart := false

var _bg: TextureRect
var _labels := {}
var _leds: Array[TextureRect] = []
var _gear_lcd: TextureRect
var _gear_label: Label
var _speed_lcd: TextureRect
var _speed_label: Label
var _indicators := {}
var _units := "kmh"
var _blink := 0.0
var _led_tex := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = TextureRect.new()
	_bg.texture = preload("res://assets/hud/dash_bg.png")
	_bg.stretch_mode = TextureRect.STRETCH_TILE
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)

	_add_pad("clutch", "pedal_clutch")
	_add_pad("brake", "pedal_brake")
	_add_pad("down", "paddle_minus")
	_add_pad("up", "paddle_plus")
	_add_pad("gas", "pedal_gas")
	_add_label("clutch", "SPRZĘGŁO")
	_add_label("brake", "HAMULEC")

	tacho = Gauge.new()
	tacho.needle = preload("res://assets/hud/needle_tacho.png")
	tacho.hub = preload("res://assets/hud/gauge_hub.png")
	tacho.needle_pivot = Vector2(2, 28)
	tacho.max_value = 10000.0
	tacho.zone_radius = Vector2(27, 30)
	tacho.dial = preload("res://assets/hud/tacho.png")
	add_child(tacho)

	speedo = Gauge.new()
	speedo.needle = preload("res://assets/hud/needle_speedo.png")
	speedo.hub = preload("res://assets/hud/gauge_hub.png")
	speedo.needle_pivot = Vector2(2, 22)
	add_child(speedo)
	set_units("kmh")

	for c in ["off", "green", "yellow", "red"]:
		_led_tex[c] = load("res://assets/hud/led_%s.png" % c)
	for i in 5:
		var led := TextureRect.new()
		led.texture = _led_tex["off"]
		led.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(led)
		_leds.append(led)

	_gear_lcd = _add_rect(preload("res://assets/hud/lcd_gear.png"))
	_gear_label = _add_lcd_label(_gear_lcd, 16)
	_speed_lcd = _add_rect(preload("res://assets/hud/lcd_speed.png"))
	_speed_label = _add_lcd_label(_speed_lcd, 16)
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	for ind in ["ind_engine", "ind_tire", "ind_shift", "ind_warning"]:
		var r := _add_rect(load("res://assets/hud/%s.png" % ind))
		r.modulate = DIM
		_indicators[ind] = r

	resized.connect(_layout)
	var ps := get_node_or_null(^"/root/PixelScaler")
	if ps:
		ps.layout_changed.connect(_layout)
	_layout()


func _add_pad(pad_name: String, tex: String) -> void:
	var p := TouchPad.new()
	p.texture_up = load("res://assets/hud/%s.png" % tex)
	p.texture_down = load("res://assets/hud/%s_down.png" % tex)
	add_child(p)
	pads[pad_name] = p


func _add_label(pad_name: String, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.modulate = Color(0.75, 0.75, 0.82)
	add_child(l)
	_labels[pad_name] = l


func _add_rect(tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _add_lcd_label(lcd: TextureRect, font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", LCD_FONT)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", LCD_COLOR)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lcd.add_child(l)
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


## Deska leży w bezpiecznym obszarze ekranu (pedały i łopatki z dala od wcięcia na kamerę
## i zaokrąglonych rogów); tło i obszary dotyku skrajnych pedałów sięgają krawędzi ekranu.
func _layout() -> void:
	var w := floorf(size.x)
	var e := _safe_insets()
	_bg.position = Vector2(-e.x, 0)
	_bg.size = Vector2(w + e.x + e.z, HEIGHT + e.w)

	# Lewa grupa (lewy kciuk).
	_place_pad("clutch", Vector2(6, 28), Rect2(-e.x, -40, 50 + e.x, 112 + e.w))
	_place_pad("brake", Vector2(52, 28), Rect2(50, -40, 52, 112))
	_place_pad("down", Vector2(104, 22), Rect2(102, -40, 44, 112))
	_place_pad("up", Vector2(148, 22), Rect2(146, -64, 52, 136))
	_center_label("clutch", 26.0, 12.0)
	_center_label("brake", 76.0, 12.0)

	# Prawa grupa (prawy kciuk): gaz przy krawędzi, kontrolki obok.
	var gas_x := w - 40.0
	_place_pad("gas", Vector2(gas_x, 5), Rect2(w - 68, -84, 68 + e.z, 156 + e.w))
	var ind_x := gas_x - 18.0
	var iy := 7.0
	for ind in ["ind_engine", "ind_tire", "ind_shift", "ind_warning"]:
		_indicators[ind].position = Vector2(ind_x, iy)
		iy += 15.0

	# Środek: obrotomierz, kolumna (diody, bieg, prędkość), prędkościomierz.
	var group_w := 72.0 + 4.0 + 60.0 + 4.0 + 64.0
	var left := 200.0
	var right := ind_x - 4.0
	var x0 := floorf(left + maxf(0.0, (right - left - group_w) / 2.0))
	tacho.position = Vector2(x0, 0)
	var cx := x0 + 76.0
	for i in _leds.size():
		_leds[i].position = Vector2(cx + 13 + i * 7, 5)
	_gear_lcd.position = Vector2(cx + 18, 13)
	_gear_label.position = Vector2(4, 5)
	_gear_label.size = Vector2(16, 16)
	_speed_lcd.position = Vector2(cx, 41)
	_speed_label.position = Vector2(4, 4)
	_speed_label.size = Vector2(50, 16)
	speedo.position = Vector2(cx + 64, 4)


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


## Nazwa pedału/łopatki pod punktem ekranu ("" = nic). Przy nakładaniu się obszarów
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


func update_car(car: CarPhysics, shift_rpm: float, delta: float) -> void:
	_blink = fmod(_blink + delta, 1.0)
	var blink_on := fmod(_blink, 0.125) < 0.0625
	tacho.value = car.rpm
	var spd := speed_in_units(car.speed)
	speedo.value = spd
	_speed_label.text = str(roundi(spd))
	_gear_label.text = "N" if car.gear == 0 else str(car.gear)

	# Diody zmiany biegu: zapalają się kolejno do optymalnego momentu zmiany.
	var top_gear := car.gear >= car.gear_count()
	for i in _leds.size():
		var threshold := shift_rpm - 1200.0 + i * 300.0
		var tex: Texture2D = _led_tex["off"]
		if car.rpm >= shift_rpm and not top_gear:
			tex = _led_tex["red"] if blink_on else _led_tex["off"]
		elif car.rpm >= threshold:
			tex = _led_tex["green"] if i < 2 else (_led_tex["yellow"] if i < 4 else _led_tex["red"])
		_leds[i].texture = tex

	_indicators["ind_engine"].modulate = Color(1.0, 0.25, 0.2) if car.limiter_cut else DIM
	_indicators["ind_tire"].modulate = Color(1.0, 0.72, 0.15) if car.is_wheelspin() else DIM
	var shift_now := not top_gear and car.gear > 0 and car.rpm >= shift_rpm - 150.0
	_indicators["ind_shift"].modulate = Color(0.35, 1.0, 0.45) if (shift_now and blink_on) else DIM
	_indicators["ind_warning"].modulate = Color(1.0, 0.2, 0.2) if falstart else DIM
