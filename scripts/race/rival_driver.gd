class_name RivalDriver
extends RefCounted
## Kierowca-rywal: steruje swoim [CarPhysics] tak jak gracz (gaz, hamulec, sprzęgło,
## łopatki), tylko z błędami zależnymi od umiejętności.
##
## Poziom rywala (GameState progress.rival_level) wyznacza auto i umiejętności:
## model, ulepszenia części i mnożnik momentu pochodzą z [RivalTable] (tabela
## wygenerowana przez tools/balance_sim.gd tak, żeby mediana czasu rywala szła po
## gładkiej krzywej), a z każdym poziomem rośnie umiejętność: krótszy czas reakcji,
## celniejsze obroty startu i zmiany biegów.

const MODELS: Array[String] = ["hayate_kei", "hayate_r", "kagero_rs", "raiden_gts"]
const NICKS: Array[String] = [
	"Nocny Marek", "Turbo Zenek", "Kocur GT", "Szybka Ola", "Kaczor Drift", "Sakura R",
	"Zygmunt V8", "Lis z Osiedla", "Pani Gaz", "Wiesiek W8", "Kapitan Nitro",
	"Mała Iskra", "Duch Nocy", "Bartek Bokiem", "Hania 7000", "Prof. Sprzęgło",
]
const PAINTS: Array[String] = ["czerwony", "niebieski", "bialy", "czarny", "zolty", "zielony"]

var car: CarPhysics
var level := 1
var nick := ""
var model_id := ""
var paint_id := ""
var skill := 0.3
var reaction := 0.4
var launch_rpm := 3000.0
var target_temp := 0.5
var launched := false

var _shift_rpms: Array[float] = []
var _rng: RandomNumberGenerator


## Umiejętność rywala na poziomie (0..1).
static func skill_for(lvl: int) -> float:
	return clampf(0.25 + 0.07 * (maxi(1, lvl) - 1), 0.25, 0.95)


## Parametry rywala dla poziomu (bez losowania) — używane też w testach.
## Powyżej ostatniego poziomu tabeli rywal już się nie wzmacnia.
static func profile(lvl: int) -> Dictionary:
	lvl = maxi(1, lvl)
	var row: Array = RivalTable.LEVELS[mini(lvl, RivalTable.LEVELS.size()) - 1]
	return {
		"model": str(row[0]),
		"points": int(row[1]),
		"torque_mult": float(row[2]),
		"skill": skill_for(lvl),
	}


## Dane auta rywala na poziomie.
static func spec_for(lvl: int) -> Dictionary:
	var p := profile(lvl)
	return CarDB.build_rival_spec(p["model"], p["torque_mult"], PartsDB.spread(p["points"]))


## [param car_spec] i [param skill_override] pozwalają posadzić „kierowcę” w dowolnym
## aucie (symulacja balansu jeździ tak autem gracza).
func _init(lvl: int, rng: RandomNumberGenerator, avoid_paint: String = "",
		car_spec: Dictionary = {}, skill_override: float = -1.0) -> void:
	_rng = rng
	level = maxi(1, lvl)
	skill = skill_for(level) if skill_override < 0.0 else skill_override
	var spec := car_spec if not car_spec.is_empty() else spec_for(level)
	model_id = str(spec.get("model_id", MODELS[0]))
	car = CarPhysics.new(spec)
	nick = NICKS[_rng.randi() % NICKS.size()]
	var paints := PAINTS.filter(func(c: String) -> bool: return c != avoid_paint)
	paint_id = paints[_rng.randi() % paints.size()]

	# Błędy kierowcy: im wyższa umiejętność, tym mniejsze.
	reaction = lerpf(0.42, 0.12, skill) + _rng.randf_range(0.0, lerpf(0.18, 0.04, skill))
	var window := CarPhysics.launch_window(car.spec)
	launch_rpm = window.x + _rng.randf_range(-1.0, 1.0) * lerpf(1600.0, 150.0, skill)
	launch_rpm = clampf(launch_rpm, car.idle_rpm + 600.0, car.limiter_rpm - 200.0)
	var temp_err := lerpf(0.3, 0.04, skill)
	target_temp = clampf(0.6 + _rng.randf_range(-1.0, 1.0) * temp_err, 0.25, 0.95)
	for g in range(1, car.gear_count()):
		var opt := car.optimal_shift_rpm(g)
		var err := _rng.randf_range(-1.0, 0.4) * lerpf(1500.0, 150.0, skill)
		# Najpóźniej tuż pod odcięciem — inaczej obroty nigdy nie dojdą do progu.
		_shift_rpms.append(clampf(opt + err, car.peak_torque_rpm, car.limiter_rpm - 80.0))


## Przed startem: burnout do docelowej temperatury opon, potem spokojne wolne obroty.
func drive_prep() -> void:
	car.clutch_pedal = 0.0
	if car.tire_temp < target_temp:
		car.brake = 1.0
		car.throttle = 0.9
	else:
		car.brake = 0.0
		car.throttle = 0.0


## Na linii: sprzęgło wciśnięte, gaz trzyma obroty startu.
func drive_staged() -> void:
	car.brake = 0.0
	car.clutch_pedal = 1.0
	car.throttle = clampf((launch_rpm - car.rpm) / 900.0 + 0.35, 0.0, 1.0)


## Czy rywal puszcza sprzęgło ([param since_green] < 0 przed zielonym).
func wants_launch(since_green: float) -> bool:
	return since_green >= reaction


func drive_race() -> void:
	car.brake = 0.0
	car.clutch_pedal = 0.0
	car.throttle = 1.0
	# Lepsi kierowcy ujmują gazu przy mocnym buksowaniu.
	if skill > 0.55 and car.slip_amount() > 4.0:
		car.throttle = 0.8
	var g := car.gear
	if g >= 1 and g <= _shift_rpms.size() and car.drive_rpm() >= _shift_rpms[g - 1]:
		car.shift_up()


func drive_finished() -> void:
	car.throttle = 0.0
	car.clutch_pedal = 1.0
	car.brake = 0.6


## Szybki przejazd bez sceny (symulacja balansu, testy): start z obrotów [member launch_rpm]
## przy oponach w [member target_temp]. Zwraca czas od zielonego (z reakcją) i to, co
## ekran wyniku liczy do premii: idealny start i liczbę idealnych zmian biegów.
func simulate_quarter(dist: float = 402.0) -> Dictionary:
	car.reset()
	car.substep = CarPhysics.SUBSTEP_FAST
	car.rpm = launch_rpm
	car.tire_temp = target_temp
	var window := CarPhysics.launch_window(car.spec)
	var perfect_shifts := 0
	var dt := 1.0 / 60.0
	var t := 0.0
	var prev := 0.0
	while t < 40.0:
		var g := car.gear
		var rpm := car.rpm
		drive_race()
		if car.gear > g and rpm >= car.optimal_shift_rpm(g) - 400.0:
			perfect_shifts += 1
		prev = car.distance
		car.step(dt)
		t += dt
		if car.distance >= dist:
			t -= dt * (car.distance - dist) / maxf(car.distance - prev, 1e-6)
			break
	return {
		"time": reaction + t,
		"reaction": reaction,
		"perfect_start": reaction < 0.25 and launch_rpm >= window.y and launch_rpm <= window.z,
		"perfect_shifts": perfect_shifts,
		"trap": car.speed,
	}
