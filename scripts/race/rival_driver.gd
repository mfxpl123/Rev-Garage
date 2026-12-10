class_name RivalDriver
extends RefCounted
## Kierowca-rywal: steruje swoim [CarPhysics] tak jak gracz (gaz, hamulec, sprzęgło,
## łopatki), tylko z błędami zależnymi od umiejętności.
##
## Poziom rywala (GameState progress.rival_level) wyznacza auto, moc i umiejętności:
## co 4 poziomy lepszy model, w obrębie modelu rośnie moc, a z każdym poziomem
## krótszy czas reakcji, celniejsze obroty startu i zmiany biegów.

const MODELS: Array[String] = ["hayate_kei", "hayate_r", "torano_gt", "raiden_gts"]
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


## Parametry rywala dla poziomu (bez losowania) — używane też w testach.
static func profile(lvl: int) -> Dictionary:
	lvl = maxi(1, lvl)
	var tier := mini((lvl - 1) / 4, MODELS.size() - 1)
	var step := (lvl - 1) - tier * 4
	var mult := 0.86 + 0.08 * step
	if tier == 0:
		mult = 0.86 + 0.06 * step
	return {
		"model": MODELS[tier],
		"torque_mult": mult,
		"skill": clampf(0.25 + 0.07 * (lvl - 1), 0.25, 0.95),
	}


func _init(lvl: int, rng: RandomNumberGenerator, avoid_paint: String = "") -> void:
	_rng = rng
	level = maxi(1, lvl)
	var p := profile(level)
	model_id = p["model"]
	skill = p["skill"]
	car = CarPhysics.new(CarDB.build_rival_spec(model_id, p["torque_mult"]))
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
	if g >= 1 and g <= _shift_rpms.size() and car.rpm >= _shift_rpms[g - 1]:
		car.shift_up()


func drive_finished() -> void:
	car.throttle = 0.0
	car.clutch_pedal = 1.0
	car.brake = 0.6
