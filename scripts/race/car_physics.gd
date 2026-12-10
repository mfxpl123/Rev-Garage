class_name CarPhysics
extends RefCounted
## Fizyka auta w wyścigu drag (ruch w jednej osi).
##
## Model to trzy ciała połączone tarciem:
##   silnik (z kołem zamachowym) —sprzęgło+skrzynia— koła napędzane —opona— nadwozie.
## Każde połączenie albo „trzyma” (prędkości równe), albo ślizga się z ograniczoną
## siłą: sprzęgło do swojej pojemności, opona do granicy przyczepności. Z tego samego
## schematu wynikają: dławienie silnika przy za niskich obrotach startu, uślizg kół
## przy za wysokich, spadek obrotów po zmianie biegu i dociąganie obrotów przy
## redukcji. Wszystkie siły liczymy w jednostkach „liniowych” na obwodzie koła.
##
## Przyczepność zależy od opon (grip auta), temperatury opon i nacisku na oś napędzaną
## (przenoszenie masy przy przyspieszaniu: tył dociążony, przód odciążony).
## Na czerwonym polu działa odcięcie zapłonu, przy zmianie biegu jest krótka przerwa
## w napędzie. Przed startem auto stoi na linii ([member hold]); gaz + hamulec robią
## wtedy burnout, który nagrzewa opony.

const G := 9.81
const AIR_DENSITY := 1.2
const ROLLING := 0.012
const SUBSTEP := 1.0 / 240.0
## Symulacje pomocnicze (okno obrotów startu) liczą z dłuższym krokiem.
const SUBSTEP_FAST := 1.0 / 120.0
const RPM_TO_RAD := TAU / 60.0
const LOCK_EPS := 0.002
const CLUTCH_ENGAGE_TIME := 0.10
const LIMITER_HYST := 220.0
const BRAKE_DECEL := 0.9  # hamowanie w g przy pełnym hamulcu

## Temperatura opon (0..1): otoczenie, zakres optymalny.
const TEMP_AMBIENT := 0.18
const TEMP_OPT_MIN := 0.5
const TEMP_OPT_MAX := 0.72
const BURNOUT_HEAT := 0.2       # na sekundę przy pełnym gazie
const SLIP_HEAT := 0.06         # na sekundę przy mocnym buksowaniu
const TIRE_COOLING := 0.006     # na sekundę

# --- Dane auta -------------------------------------------------------------
var spec: Dictionary
var model_id := ""
var mass := 1000.0
var gears: PackedFloat32Array
var final_drive := 4.0
var wheel_radius := 0.3
var cd_a := 0.65
var grip := 1.0
var idle_rpm := 900.0
var redline_rpm := 7000.0
var limiter_rpm := 7400.0
var max_rpm := 9000.0
var engine_inertia := 0.15
var wheel_inertia := 1.5
var shift_time := 0.22
var peak_torque := 100.0
var peak_torque_rpm := 4000.0
var clutch_capacity := 200.0
var drive_weight := 0.6
var weight_transfer := 0.0

# --- Sterowanie (ustawiane z zewnątrz co klatkę) ---------------------------
var throttle := 0.0
var brake := 0.0
## 1 = sprzęgło wciśnięte (napęd rozłączony).
var clutch_pedal := 0.0
## Auto przytrzymane na linii: nie rusza się, silnik kręci się na luzie.
var hold := false

# --- Stan ------------------------------------------------------------------
var rpm := 900.0
var speed := 0.0          ## m/s
var distance := 0.0       ## m (przód auta względem linii startu)
var wheel_speed := 0.0    ## prędkość obwodowa kół napędzanych, m/s
var gear := 1             ## 0 = luz (N)
var tire_temp := TEMP_AMBIENT
var accel := 0.0          ## m/s²
var clutch_engaged := 0.0
var shift_timer := 0.0
var limiter_cut := false
var burnout := false

## Krok wewnętrzny symulacji (s).
var substep := SUBSTEP

var _torque_table := PackedFloat32Array()
const TABLE_STEP := 50.0


func _init(car_spec: Dictionary = {}) -> void:
	if car_spec.is_empty():
		car_spec = CarDB.build_spec(CarDB.STARTER)
	spec = car_spec
	model_id = str(spec.get("model_id", ""))
	mass = float(spec["mass"])
	gears = PackedFloat32Array(spec["gears"])
	final_drive = float(spec["final_drive"])
	wheel_radius = float(spec["wheel_radius"])
	cd_a = float(spec["cd_a"])
	grip = float(spec["grip"])
	idle_rpm = float(spec["idle_rpm"])
	redline_rpm = float(spec["redline_rpm"])
	limiter_rpm = float(spec["limiter_rpm"])
	max_rpm = limiter_rpm + 1200.0
	engine_inertia = float(spec["engine_inertia"])
	wheel_inertia = float(spec["wheel_inertia"])
	shift_time = float(spec["shift_time"])
	var peak := CarDB.peak_torque(spec)
	peak_torque = peak.y
	peak_torque_rpm = peak.x
	# Nacisk na oś napędzaną: przy przyspieszaniu masa przechodzi na tył, więc napęd
	# na przód traci przyczepność na starcie (łatwo o uślizg), a napęd na tył zyskuje.
	match str(spec["drive"]):
		"FF":
			drive_weight = 0.62
			weight_transfer = -0.2
		"FR", "RR":
			drive_weight = 0.53 if str(spec["drive"]) == "FR" else 0.6
			weight_transfer = 0.2
		_:
			drive_weight = 1.0
			weight_transfer = 0.0
	drive_weight = float(spec.get("drive_weight", drive_weight))
	# Krzywa momentu jest „na wale”; na koła trafia część po stratach w napędzie.
	var eff := float(spec.get("driveline_eff", 1.0))
	_torque_table.resize(int(max_rpm / TABLE_STEP) + 2)
	for i in _torque_table.size():
		_torque_table[i] = CarDB.torque_at(spec, i * TABLE_STEP) * eff
	peak_torque *= eff
	clutch_capacity = peak_torque * 1.7
	reset()


func reset() -> void:
	rpm = idle_rpm
	speed = 0.0
	distance = 0.0
	wheel_speed = 0.0
	gear = 1
	tire_temp = TEMP_AMBIENT
	accel = 0.0
	clutch_engaged = 0.0
	shift_timer = 0.0
	limiter_cut = false
	burnout = false
	throttle = 0.0
	brake = 0.0
	clutch_pedal = 0.0
	hold = false


# --- Zapytania -------------------------------------------------------------

func gear_count() -> int:
	return gears.size()


## Przełożenie całkowite (bieg × główne); 0 na luzie.
func total_ratio(g: int = -1) -> float:
	if g < 0:
		g = gear
	if g <= 0 or g > gears.size():
		return 0.0
	return gears[g - 1] * final_drive


## Moment z krzywej przy pełnym gazie [Nm].
func torque_curve(at_rpm: float) -> float:
	var f := clampf(at_rpm, 0.0, max_rpm) / TABLE_STEP
	var i := int(f)
	if i >= _torque_table.size() - 1:
		return _torque_table[_torque_table.size() - 1]
	return lerpf(_torque_table[i], _torque_table[i + 1], f - i)


## Moment silnika przy danym otwarciu przepustnicy (z hamowaniem silnikiem i wolnymi obrotami).
func engine_torque(at_rpm: float, thr: float) -> float:
	var fric := peak_torque * (0.06 + 0.10 * at_rpm / redline_rpm)
	var t := thr * torque_curve(at_rpm) - (1.0 - thr) * fric
	if at_rpm < idle_rpm:
		# Sterownik wolnych obrotów nie pozwala silnikowi zgasnąć.
		var k := clampf((idle_rpm - at_rpm) / (idle_rpm * 0.4), 0.0, 1.0)
		t = maxf(t, peak_torque * 0.6 * k)
	return t


## Czy koła napędzane wyraźnie buksują (dla kontrolki, dymu i dźwięku).
func is_wheelspin() -> bool:
	return burnout or wheel_speed - speed > maxf(1.2, speed * 0.12)


func slip_amount() -> float:
	return maxf(0.0, wheel_speed - speed)


## Obroty wynikające z prędkości kół na bieżącym biegu. Po zmianie biegu od razu
## spadają, a obroty silnika jeszcze chwilę nie (sprzęgło łapie z opóźnieniem),
## dlatego automaty zmieniają bieg według nich — inaczej wrzucałyby kilka biegów naraz.
func drive_rpm() -> float:
	return wheel_speed / wheel_radius * total_ratio() / RPM_TO_RAD


## Optymalne obroty zmiany biegu g -> g+1: tam, gdzie siła na kołach na wyższym
## biegu zaczyna przewyższać siłę na obecnym.
func optimal_shift_rpm(g: int) -> float:
	if g <= 0 or g >= gears.size():
		return redline_rpm
	var ra := total_ratio(g)
	var rb := total_ratio(g + 1)
	var r := peak_torque_rpm
	while r < limiter_rpm - 150.0:
		if torque_curve(r * rb / ra) * rb >= torque_curve(r) * ra:
			return r
		r += 25.0
	return limiter_rpm - 150.0


## Mnożnik przyczepności od temperatury opon.
static func temp_grip(t: float) -> float:
	if t < TEMP_OPT_MIN:
		return lerpf(0.72, 1.0, clampf(t / TEMP_OPT_MIN, 0.0, 1.0))
	if t <= TEMP_OPT_MAX:
		return 1.0
	return lerpf(1.0, 0.86, clampf((t - TEMP_OPT_MAX) / (1.0 - TEMP_OPT_MAX), 0.0, 1.0))


## Siła przy buksowaniu w stosunku do granicy przyczepności: lekki uślizg prawie nic
## nie kosztuje, mocne buksowanie (różnica prędkości koła i auta w m/s) zabiera do 25%.
static func kinetic_factor(slip_speed: float) -> float:
	return 1.0 - 0.25 * clampf((slip_speed - 1.0) / 11.0, 0.0, 1.0)


# --- Sterowanie skrzynią ---------------------------------------------------

func shift_up() -> bool:
	if gear >= gears.size() or shift_timer > 0.0:
		return false
	gear += 1
	_begin_shift()
	return true


func shift_down() -> bool:
	if gear <= 0 or shift_timer > 0.0:
		return false
	gear -= 1
	_begin_shift()
	return true


func _begin_shift() -> void:
	shift_timer = shift_time
	clutch_engaged = 0.0


# --- Symulacja -------------------------------------------------------------

func step(dt: float) -> void:
	var left := dt
	while left > 1e-6:
		var h := minf(substep, left)
		_substep(h)
		left -= h


func _substep(h: float) -> void:
	if shift_timer > 0.0:
		shift_timer = maxf(0.0, shift_timer - h)
	var shifting := shift_timer > 0.0
	if rpm >= limiter_rpm:
		limiter_cut = true
	elif limiter_cut and rpm < limiter_rpm - LIMITER_HYST:
		limiter_cut = false
	var thr := 0.0 if (limiter_cut or shifting) else clampf(throttle, 0.0, 1.0)
	var t_eng := engine_torque(rpm, thr)

	burnout = hold and brake > 0.5 and throttle > 0.05 and gear > 0 and clutch_pedal < 0.5
	if hold:
		_step_held(h, t_eng)
	else:
		_step_driving(h, t_eng, shifting)
	tire_temp = move_toward(tire_temp, TEMP_AMBIENT, TIRE_COOLING * h)


## Auto stoi na linii: silnik na luzie albo burnout (hamulec trzyma auto, koła mielą).
func _step_held(h: float, t_eng: float) -> void:
	speed = 0.0
	accel = 0.0
	clutch_engaged = 0.0
	if burnout:
		var target := lerpf(idle_rpm * 1.6, redline_rpm * 0.82, clampf(throttle, 0.0, 1.0))
		rpm = move_toward(rpm, target, 5000.0 * h)
		wheel_speed = rpm * RPM_TO_RAD * wheel_radius / maxf(total_ratio(), 1.0)
		tire_temp = minf(1.0, tire_temp + BURNOUT_HEAT * clampf(throttle, 0.0, 1.0) * h)
	else:
		_free_rev(h, t_eng)
		wheel_speed = move_toward(wheel_speed, 0.0, 25.0 * h)


func _free_rev(h: float, t_eng: float) -> void:
	var w := rpm * RPM_TO_RAD + t_eng / engine_inertia * h
	rpm = clampf(w / RPM_TO_RAD, 0.0, max_rpm)


func _step_driving(h: float, t_eng: float, shifting: bool) -> void:
	var ratio := total_ratio()
	# Sprzęgło: pedał, zmiana biegu i luz rozłączają napęd; łączenie trwa chwilę.
	var target_c := 0.0 if (shifting or ratio <= 0.0) else 1.0 - clampf(clutch_pedal, 0.0, 1.0)
	if target_c < clutch_engaged:
		clutch_engaged = target_c
	else:
		clutch_engaged = minf(target_c, clutch_engaged + h / CLUTCH_ENGAGE_TIME)

	var r := wheel_radius
	var load := clampf(drive_weight + weight_transfer * accel / G, 0.25, 1.0)
	var f_static := grip * temp_grip(tire_temp) * mass * G * load
	var f_kinetic := f_static * kinetic_factor(absf(wheel_speed - speed))

	# Ciało 0: silnik (w jednostkach liniowych na kole), 1: koła napędzane, 2: nadwozie.
	var coupled := ratio > 0.0 and clutch_engaged > 0.0
	var m0 := 1.0
	var u0 := 0.0
	var f0 := 0.0
	var s0 := 0.0
	if ratio > 0.0:
		m0 = engine_inertia * ratio * ratio / (r * r)
		u0 = rpm * RPM_TO_RAD * r / ratio
		f0 = t_eng * ratio / r
		if coupled:
			s0 = clutch_capacity * clutch_engaged * ratio / r
	var m1 := wheel_inertia / (r * r)
	var u1 := wheel_speed
	var f1 := 0.0
	var fixed2 := brake > 0.5 and speed < 0.05
	var m2 := mass
	var u2 := speed
	var f2 := 0.0
	if speed > 0.01:
		f2 = -(0.5 * AIR_DENSITY * cd_a * speed * speed + ROLLING * mass * G
			+ clampf(brake, 0.0, 1.0) * BRAKE_DECEL * mass * G)
	var s1 := f_static

	var lock0 := s0 > 0.0 and absf(u0 - u1) < LOCK_EPS
	var lock1 := absf(u1 - u2) < LOCK_EPS
	var d0 := signf(u0 - u1)
	var d1 := signf(u1 - u2)
	var a0 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	for _iter in 3:
		var l0 := 0.0 if lock0 else d0 * s0
		var l1 := 0.0 if lock1 else d1 * f_kinetic
		var g0 := f0 - l0
		var g1 := f1 + l0 - l1
		var g2 := f2 + l1
		var force0 := 0.0
		var force1 := 0.0
		if lock0 and lock1:
			var a := 0.0 if fixed2 else (g0 + g1 + g2) / (m0 + m1 + m2)
			a0 = a
			a1 = a
			a2 = a
			force0 = g0 - m0 * a
			force1 = (g0 + g1 - (m0 + m1) * a) if fixed2 else (m2 * a - g2)
		elif lock0:
			var a01 := (g0 + g1) / (m0 + m1)
			a0 = a01
			a1 = a01
			a2 = 0.0 if fixed2 else g2 / m2
			force0 = g0 - m0 * a01
		elif lock1:
			a0 = g0 / m0
			var a12 := 0.0 if fixed2 else (g1 + g2) / (m1 + m2)
			a1 = a12
			a2 = a12
			force1 = g1 - m1 * a12 if fixed2 else m2 * a12 - g2
		else:
			a0 = g0 / m0
			a1 = g1 / m1
			a2 = 0.0 if fixed2 else g2 / m2
		# Połączenie, które nie utrzyma wymaganej siły, zaczyna się ślizgać.
		var over0 := absf(force0) / s0 if (lock0 and s0 > 0.0) else 0.0
		var over1 := absf(force1) / s1 if lock1 else 0.0
		if over0 <= 1.0 and over1 <= 1.0:
			break
		if over0 >= over1:
			lock0 = false
			d0 = signf(force0)
		else:
			lock1 = false
			d1 = signf(force1)

	var n0 := u0 + a0 * h
	var n1 := u1 + a1 * h
	var n2 := 0.0 if fixed2 else u2 + a2 * h
	if lock0:
		n0 = n1
	# Ślizgające się połączenie łapie, gdy prędkości się zrównają (zachowanie pędu).
	if not lock0 and s0 > 0.0 and d0 != 0.0 and signf(n0 - n1) != d0:
		var mb := m1 + (m2 if lock1 else 0.0)
		var v := n1 if (lock1 and fixed2) else (m0 * n0 + mb * n1) / (m0 + mb)
		n0 = v
		n1 = v
		if lock1:
			n2 = v
		lock0 = true
	if not lock1 and d1 != 0.0 and signf(n1 - n2) != d1:
		var ma := m1 + (m0 if lock0 else 0.0)
		var v := n2 if fixed2 else (ma * n1 + m2 * n2) / (ma + m2)
		n1 = v
		n2 = v
		if lock0:
			n0 = v
	n2 = maxf(n2, 0.0)
	n1 = maxf(n1, 0.0)

	if ratio > 0.0:
		rpm = clampf(n0 * ratio / (r * RPM_TO_RAD), 0.0, max_rpm)
	else:
		_free_rev(h, t_eng)
	wheel_speed = n1
	distance += (u2 + n2) * 0.5 * h
	accel = lerpf(accel, (n2 - u2) / h, 0.25)
	speed = n2
	if wheel_speed - speed > 1.0:
		tire_temp = minf(1.0, tire_temp + SLIP_HEAT * clampf((wheel_speed - speed) / 6.0, 0.0, 1.0) * h)


# --- Narzędzia -------------------------------------------------------------

## Czas przejechania [param dist] metrów po starcie z danych obrotów (pełny gaz).
## Używane do wyznaczenia okna obrotów startu.
static func simulate_launch(car_spec: Dictionary, launch_rpm: float, temp: float,
		dist: float = 18.3) -> float:
	var car := CarPhysics.new(car_spec)
	car.substep = SUBSTEP_FAST
	car.tire_temp = temp
	car.rpm = launch_rpm
	car.throttle = 1.0
	var shift_rpm := car.optimal_shift_rpm(1)
	var dt := 1.0 / 60.0
	var t := 0.0
	while car.distance < dist and t < 6.0:
		car.step(dt)
		t += dt
		if car.gear == 1 and car.drive_rpm() >= shift_rpm:
			car.shift_up()
	return t


## Przejazd kierowcy-automatu od puszczenia sprzęgła: start z [param launch_rpm], pełny gaz,
## zmiana biegu przy [param shift_rpms] (dla biegów 1, 2, …; brak = optymalne obroty).
## Tuż przed metą automat nie zmienia już biegu (przerwa w napędzie kosztowałaby więcej,
## niż daje wyższy bieg). Zwraca (czas [s], prędkość na mecie [m/s]); czas bez reakcji.
static func simulate_run(car_spec: Dictionary, launch_rpm: float, temp: float,
		shift_rpms: Array = [], dist: float = 402.0) -> Vector2:
	var car := CarPhysics.new(car_spec)
	car.substep = SUBSTEP_FAST
	car.tire_temp = temp
	car.rpm = launch_rpm
	car.throttle = 1.0
	var shifts: Array[float] = []
	for g in range(1, car.gear_count()):
		shifts.append(float(shift_rpms[g - 1]) if g - 1 < shift_rpms.size() else car.optimal_shift_rpm(g))
	var dt := SUBSTEP_FAST
	var t := 0.0
	var prev := 0.0
	while t < 40.0:
		prev = car.distance
		car.step(dt)
		t += dt
		if car.distance >= dist:
			return Vector2(t - dt * (car.distance - dist) / maxf(car.distance - prev, 1e-6), car.speed)
		var g := car.gear
		if g >= 1 and g <= shifts.size() and car.drive_rpm() >= shifts[g - 1] \
				and dist - car.distance > car.speed * (car.shift_time + 0.35):
			car.shift_up()
	return Vector2(t, car.speed)


static var _ideal_cache := {}


## Najlepszy przejazd 1/4 mili (402 m) bez reakcji: opony w optimum, zmiany biegów
## w optymalnych obrotach, start z najlepszych obrotów (okno startu ± 250 obr./min,
## liczone na całym dystansie). Wynik zapamiętany dla danych auta.
## Używane na hamowni i w sklepie (szacowany czas) oraz do podpowiedzi ulepszeń.
static func ideal_run(car_spec: Dictionary) -> Vector2:
	var key := hash(car_spec)
	if _ideal_cache.has(key):
		return _ideal_cache[key]
	var window := launch_window(car_spec)
	var temp := (TEMP_OPT_MIN + TEMP_OPT_MAX) * 0.5
	var best := Vector2(INF, 0.0)
	for d in [-250.0, -125.0, 0.0, 125.0, 250.0]:
		var r := simulate_run(car_spec, clampf(window.x + d, 1200.0, float(car_spec["limiter_rpm"]) - 300.0), temp)
		if r.x < best.x:
			best = r
	_ideal_cache[key] = best
	return best


static var _window_cache := {}


## Okno obrotów startu: (najlepsze obroty, od, do) — czas na pierwsze 18 m najwyżej
## o 3% gorszy od najlepszego, przy optymalnej temperaturze opon. Wynik jest
## zapamiętywany dla danego zestawu danych auta.
static func launch_window(car_spec: Dictionary) -> Vector3:
	var key := hash(car_spec)
	if _window_cache.has(key):
		return _window_cache[key]
	var probe := CarPhysics.new(car_spec)
	var temp := (TEMP_OPT_MIN + TEMP_OPT_MAX) * 0.5
	var top := probe.limiter_rpm - 300.0
	var times := {}
	var r := 1500.0
	while r <= top:
		times[r] = simulate_launch(car_spec, r, temp)
		r += 500.0
	var best_rpm := _best_key(times)
	for extra in [best_rpm - 250.0, best_rpm + 250.0]:
		if extra >= 1250.0 and extra <= top:
			times[extra] = simulate_launch(car_spec, extra, temp)
	best_rpm = _best_key(times)
	var best_t: float = times[best_rpm]
	var lo := best_rpm
	var hi := best_rpm
	for key_rpm in times:
		if times[key_rpm] <= best_t * 1.03:
			lo = minf(lo, key_rpm)
			hi = maxf(hi, key_rpm)
	var result := Vector3(best_rpm, lo - 150.0, hi + 150.0)
	_window_cache[key] = result
	return result


static func _best_key(times: Dictionary) -> float:
	var best := 0.0
	var best_t := INF
	for k in times:
		if times[k] < best_t:
			best_t = times[k]
			best = k
	return best
