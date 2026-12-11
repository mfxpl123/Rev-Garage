class_name DynoChart
extends Control
## Wykres z hamowni: moc [KM] i moment [Nm] w funkcji obrotów.
##
## Nowy pomiar rysujemy linią ciągłą (pogrubioną), poprzedni przerywaną w przygaszonych
## kolorach. Podczas pomiaru nowa krzywa rośnie do [member sweep_rpm] razem z kursorem.
## Lewa oś: KM, prawa: Nm, dół: obroty ×1000. Rysowane piksel po pikselu (ostre linie).

const POWER := Color(1.0, 0.45, 0.22)
const TORQUE := Color(0.35, 0.85, 1.0)
const GRID := Color(0.22, 0.22, 0.3)
const AXIS := Color(0.5, 0.5, 0.6)
const LABEL := Color(0.7, 0.7, 0.8)
const RPM_MIN := 1000.0
const PAD_LEFT := 24
const PAD_RIGHT := 24
const PAD_TOP := 14
const PAD_BOTTOM := 14
const DASH := 3

## Dane auta po zmianach (nowy pomiar) i przed nimi (pusty słownik = bez porównania).
var new_spec: Dictionary = {}
var old_spec: Dictionary = {}
## Krótki podpis w lewym górnym rogu wykresu (np. w sklepie: co jest przerywane).
var caption := ""
## Poniżej tej wysokości obszaru wykresu nic nie rysujemy (za mało miejsca).
var min_plot_height := 20
## Obroty, do których narysowano nowy pomiar (animacja hamowni).
var sweep_rpm := INF:
	set(value):
		sweep_rpm = value
		queue_redraw()

var _rpm_max := 8000.0
var _hp_max := 100.0
var _nm_max := 100.0


func setup(spec_new: Dictionary, spec_old: Dictionary) -> void:
	new_spec = spec_new
	old_spec = spec_old
	var top := float(new_spec["limiter_rpm"])
	var hp := CarDB.peak_power_hp(new_spec)
	var nm := CarDB.peak_torque(new_spec).y
	if not old_spec.is_empty():
		top = maxf(top, float(old_spec["limiter_rpm"]))
		hp = maxf(hp, CarDB.peak_power_hp(old_spec))
		nm = maxf(nm, CarDB.peak_torque(old_spec).y)
	_rpm_max = ceilf((top + 100.0) / 1000.0) * 1000.0
	_hp_max = _nice_max(hp * 1.08)
	_nm_max = _nice_max(nm * 1.08)
	queue_redraw()


func rpm_max() -> float:
	return _rpm_max


## Górna granica osi podzielna na 5 „ładnych” działek.
static func _nice_max(v: float) -> float:
	for step in [5.0, 10.0, 20.0, 25.0, 40.0, 50.0, 100.0, 150.0, 200.0, 250.0]:
		if step * 5.0 >= v:
			return step * 5.0
	return ceilf(v / 500.0) * 500.0


func _plot_rect() -> Rect2i:
	return Rect2i(PAD_LEFT, PAD_TOP, int(size.x) - PAD_LEFT - PAD_RIGHT, int(size.y) - PAD_TOP - PAD_BOTTOM)


func _x_for(rpm: float, r: Rect2i) -> float:
	return r.position.x + (rpm - RPM_MIN) / (_rpm_max - RPM_MIN) * (r.size.x - 1)


func _y_for(value: float, vmax: float, r: Rect2i) -> float:
	return r.end.y - 1 - clampf(value / vmax, 0.0, 1.05) * (r.size.y - 1)


func _draw() -> void:
	if new_spec.is_empty():
		return
	var r := _plot_rect()
	if r.size.x < 40 or r.size.y < min_plot_height:
		return
	var font := get_theme_default_font()
	var fs := 12
	draw_rect(Rect2(r), Color(0.03, 0.03, 0.07, 0.9))
	# Siatka: 5 działek w pionie, co 1000 obr./min w poziomie.
	for i in range(1, 5):
		var y := r.end.y - 1 - roundi(i * (r.size.y - 1) / 5.0)
		_hline(r.position.x, r.end.x - 1, y, GRID)
	var rpm := 2000.0
	while rpm < _rpm_max:
		_vline(roundi(_x_for(rpm, r)), r.position.y, r.end.y - 1, GRID)
		rpm += 1000.0
	_hline(r.position.x, r.end.x - 1, r.end.y - 1, AXIS)
	_vline(r.position.x, r.position.y, r.end.y - 1, AXIS)
	_vline(r.end.x - 1, r.position.y, r.end.y - 1, AXIS)

	# Opisy osi (przy niskim wykresie tylko zero i góra, żeby się nie nakładały).
	var every := 1 if (r.size.y - 1) / 5.0 >= 9.0 else 5
	for i in range(0, 6, every):
		var y := r.end.y - 1 - roundi(i * (r.size.y - 1) / 5.0)
		var hp_txt := str(roundi(_hp_max * i / 5.0))
		var nm_txt := str(roundi(_nm_max * i / 5.0))
		var w := font.get_string_size(hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(r.position.x - 3 - w, y + 4), hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			POWER.darkened(0.15))
		draw_string(font, Vector2(r.end.x + 2, y + 4), nm_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			TORQUE.darkened(0.15))
	rpm = 2000.0
	while rpm <= _rpm_max:
		var txt := str(roundi(rpm / 1000.0))
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(roundi(_x_for(rpm, r) - w * 0.5), r.end.y + 11), txt,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, LABEL)
		rpm += 1000.0
	draw_string(font, Vector2(r.position.x - PAD_LEFT + 1, r.position.y - 3), "KM",
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs, POWER)
	var nm_w := font.get_string_size("Nm", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(r.end.x + PAD_RIGHT - nm_w - 1, r.position.y - 3), "Nm",
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TORQUE)
	var cap := "obr./min ×1000"
	var cap_w := font.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(r.end.x - cap_w - 2, r.end.y - 4), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		Color(LABEL, 0.7))

	if caption != "":
		draw_string(font, Vector2(r.position.x + 3, r.position.y + 10), caption, HORIZONTAL_ALIGNMENT_LEFT,
			-1, fs, Color(LABEL, 0.8))

	# Krzywe: najpierw poprzedni pomiar (przerywany), potem nowy (ciągły, gruby).
	if not old_spec.is_empty():
		_curve(old_spec, r, false, INF, true, Color(POWER.darkened(0.35), 0.9))
		_curve(old_spec, r, true, INF, true, Color(TORQUE.darkened(0.35), 0.9))
	_curve(new_spec, r, false, sweep_rpm, false, POWER)
	_curve(new_spec, r, true, sweep_rpm, false, TORQUE)
	if is_finite(sweep_rpm) and sweep_rpm < float(new_spec["limiter_rpm"]):
		var x := roundi(_x_for(sweep_rpm, r))
		_vline(x, r.position.y, r.end.y - 2, Color(1, 1, 1, 0.45))


## Jedna krzywa: dla każdej kolumny pikseli wartość z danych auta (do odcięcia).
func _curve(spec: Dictionary, r: Rect2i, torque: bool, upto: float, dashed: bool, color: Color) -> void:
	var limiter := float(spec["limiter_rpm"])
	var vmax := _nm_max if torque else _hp_max
	var prev_y := NAN
	for px in range(r.position.x, r.end.x):
		var rpm := RPM_MIN + float(px - r.position.x) / (r.size.x - 1) * (_rpm_max - RPM_MIN)
		if rpm > limiter or rpm > upto:
			break
		var t := CarDB.torque_at(spec, rpm)
		var v := t if torque else t * rpm / 9549.0 * 1.3596
		var y := roundi(_y_for(v, vmax, r))
		var visible := not dashed or ((px - r.position.x) / DASH) % 2 == 0
		if visible:
			# Pionowy odcinek łączy sąsiednie kolumny bez dziur (ostre piksele).
			var y0 := y if is_nan(prev_y) else int(prev_y)
			var a := y
			var b := y
			if y0 < y - 1:
				a = y0 + 1
			elif y0 > y + 1:
				b = y0 - 1
			_vline(px, a, b, color)
			if not dashed:
				_vline(px, a - 1, b - 1, color)
		prev_y = y


func _hline(x0: int, x1: int, y: int, c: Color) -> void:
	draw_rect(Rect2(x0, y, x1 - x0 + 1, 1), c)


func _vline(x: int, y0: int, y1: int, c: Color) -> void:
	draw_rect(Rect2(x, mini(y0, y1), 1, absi(y1 - y0) + 1), c)
