class_name CarDB
extends RefCounted
## Dane techniczne aut (fikcyjne modele) używane przez fizykę wyścigu.
##
## Nazwy i opisy aut są tylko w pliku konfiguracyjnym config/cars.json ([method display_name],
## [method description]); grafika i pozycje kół w assets/sprites/cars/cars.json (z generatora).
## Tutaj jest to, co potrzebne do jazdy. Krzywa momentu to punkty [obroty, Nm] na wale
## (jak w danych fabrycznych); straty w napędzie liczy fizyka ([code]driveline_eff[/code]).
## [code]drive_weight[/code] to udział masy na osi napędzanej, gdy auto stoi
## (przy przyspieszaniu tył się dociąża, przód odciąża: patrz [CarPhysics]).
## [code]turbo_bar[/code] i [code]turbo_spool[/code] opisują doładowanie dla wskaźnika na desce
## (seryjne turbo albo część „turbo”, [method turbo_bar]); fizyka bierze moment z krzywej.
## Ulepszenia części nakłada [method build_spec] przez [method PartsDB.apply].

const CONFIG_PATH := "res://config/cars.json"

const SPECS := {
	"hayate_epr": {
		# 2.0 R4 wolnossący, ok. 200 KM / 196 Nm, odcięcie 8000, napęd na przód, 6 biegów.
		"drive": "FF",
		"drive_weight": 0.62,
		"driveline_eff": 0.85,
		"mass": 1200.0,
		"torque_curve": [[1000, 135], [2000, 150], [3000, 163], [4000, 172], [5000, 176],
			[5800, 196], [6500, 195], [7400, 190], [8000, 172], [8400, 150]],
		"idle_rpm": 850.0,
		"redline_rpm": 7600.0,
		"limiter_rpm": 8000.0,
		"gears": [3.27, 2.13, 1.52, 1.15, 0.92, 0.74],
		"final_drive": 4.76,
		"wheel_radius": 0.31,
		"cd_a": 0.68,
		"grip": 1.25,
		"engine_inertia": 0.12,
		"wheel_inertia": 1.6,
		"shift_time": 0.24,
	},
	"kessler_k140": {
		# 3.0 R6 turbo, ok. 340 KM / 500 Nm od 1500 obr./min, napęd na tył, 8 biegów.
		"drive": "FR",
		"drive_weight": 0.48,
		"driveline_eff": 0.83,
		"mass": 1475.0,
		"torque_curve": [[800, 250], [1200, 380], [1500, 500], [4500, 500], [5000, 480],
			[5500, 434], [6000, 390], [6500, 345], [7000, 300]],
		"idle_rpm": 750.0,
		"redline_rpm": 6800.0,
		"limiter_rpm": 7000.0,
		"gears": [5.00, 3.20, 2.14, 1.72, 1.31, 1.00, 0.82, 0.64],
		"final_drive": 3.08,
		"wheel_radius": 0.32,
		"cd_a": 0.70,
		"grip": 1.85,
		"engine_inertia": 0.20,
		"wheel_inertia": 2.0,
		"shift_time": 0.16,
		# Seryjne turbo: wskaźnik doładowania na desce (bar), pełne od 1700 obr./min.
		"turbo_bar": 0.9,
		"turbo_spool": [1000.0, 1700.0],
	},
	"falke_r9rs": {
		# 4.0 bokser wolnossący, ok. 525 KM / 465 Nm, odcięcie 9000, silnik i napęd z tyłu, 7 biegów.
		"drive": "RR",
		"drive_weight": 0.61,
		"driveline_eff": 0.86,
		"mass": 1450.0,
		"torque_curve": [[1000, 250], [2000, 320], [3000, 370], [4000, 410], [5000, 435],
			[6300, 465], [7000, 460], [8000, 450], [8500, 433], [9000, 410], [9400, 370]],
		"idle_rpm": 950.0,
		"redline_rpm": 8800.0,
		"limiter_rpm": 9000.0,
		"gears": [3.75, 2.38, 1.72, 1.34, 1.11, 0.96, 0.84],
		"final_drive": 4.30,
		"wheel_radius": 0.35,
		"cd_a": 0.78,
		"grip": 1.80,
		"engine_inertia": 0.15,
		"wheel_inertia": 2.4,
		"shift_time": 0.12,
	},
}

const DRIVE_NAMES := {
	"FF": "przedni (FF)",
	"FR": "tylny (FR)",
	"RR": "tylny (RR)",
	"AWD": "4x4 (AWD)",
}

## Kolejność aut w salonie, od najwolniejszego. Pierwsze to auto startowe (darmowe).
## Każde auto seryjnie jest szybsze od poprzedniego po pełnym tuningu (sprawdza to test).
const ORDER: Array[String] = ["hayate_epr", "kessler_k140", "falke_r9rs"]
const STARTER := "hayate_epr"
## Ceny w salonie: mniej więcej tyle, co pełny tuning poprzedniego auta
## (patrz [method PartsDB.full_tune_price]).
const PRICES := {
	"hayate_epr": 0,
	"kessler_k140": 98000,
	"falke_r9rs": 225000,
}
## Sprzedaż: połowa ceny auta i połowa tego, co kosztowały zainstalowane części.
const SELL_SHARE := 0.5

static var _config: Dictionary = {}


## Dane z pliku konfiguracyjnego config/cars.json ({"cars": {id: {name, description}}}).
static func config() -> Dictionary:
	if _config.is_empty():
		var res: JSON = load(CONFIG_PATH)
		_config = res.data if res != null and res.data is Dictionary else {"cars": {}}
	return _config


## Nazwa auta do wyświetlenia (z config/cars.json).
static func display_name(model_id: String) -> String:
	var cars: Dictionary = config().get("cars", {})
	return str(cars.get(model_id, {}).get("name", model_id))


## Krótki opis auta do salonu (z config/cars.json).
static func description(model_id: String) -> String:
	var cars: Dictionary = config().get("cars", {})
	return str(cars.get(model_id, {}).get("description", ""))


## Które koła napędza auto: "front", "rear" albo "all" (widok auta, dym, hamownia).
static func driven_wheels(spec: Dictionary) -> String:
	match str(spec.get("drive", "")):
		"FF":
			return "front"
		"AWD":
			return "all"
		_:
			return "rear"


static func has_model(model_id: String) -> bool:
	return SPECS.has(model_id)


## Cena auta w salonie (0 dla auta startowego).
static func price(model_id: String) -> int:
	return int(PRICES.get(model_id, 0))


## Ile kosztowały zainstalowane części auta (ceny z [PartsDB] dla tej klasy auta).
static func parts_value(model_id: String, upgrades: Dictionary) -> int:
	var total := 0
	for part in PartsDB.PARTS:
		for lvl in range(1, PartsDB.level_of(upgrades, part) + 1):
			total += PartsDB.price(model_id, part, lvl)
	return total


## Ile gracz dostanie za auto: połowa ceny plus połowa wartości części (zaokrąglone do 10).
static func sell_value(model_id: String, upgrades: Dictionary) -> int:
	var v := (price(model_id) + parts_value(model_id, upgrades)) * SELL_SHARE
	return roundi(v / 10.0) * 10


## Następne auto w kolejności salonu albo "" dla ostatniego.
static func next_model(model_id: String) -> String:
	var i := ORDER.find(model_id)
	return ORDER[i + 1] if i >= 0 and i + 1 < ORDER.size() else ""


## Kopia danych auta gotowa do użycia w [CarPhysics], z ulepszeniami części
## ({id_części: poziom}, patrz [PartsDB]).
static func build_spec(model_id: String, upgrades: Dictionary = {}) -> Dictionary:
	if not SPECS.has(model_id):
		push_warning("Brak danych technicznych auta: %s" % model_id)
		model_id = STARTER
	var spec: Dictionary = SPECS[model_id].duplicate(true)
	spec["model_id"] = model_id
	return PartsDB.apply(spec, upgrades)


## Dane auta rywala: model z ulepszeniami i mnożnikiem momentu (dostrojenie poziomu trudności).
static func build_rival_spec(model_id: String, torque_mult: float, upgrades: Dictionary = {}) -> Dictionary:
	var spec := build_spec(model_id, upgrades)
	var curve: Array = []
	for p in spec["torque_curve"]:
		curve.append([p[0], float(p[1]) * torque_mult])
	spec["torque_curve"] = curve
	return spec


## Największy moment [Nm] i obroty, przy których występuje.
## Największe doładowanie turbo w barach (0 = auto bez turbo): seryjne albo z części „turbo”.
static func turbo_bar(spec: Dictionary) -> float:
	return float(spec.get("turbo_bar", 0.0))


## Doładowanie [bar], do którego dąży turbo przy obrotach [param rpm] i gazie [param throttle]
## (bez opóźnienia turbiny — to dokłada wskaźnik na desce).
static func boost_target(spec: Dictionary, rpm: float, throttle: float) -> float:
	var bar := turbo_bar(spec)
	if bar <= 0.0:
		return 0.0
	var spool: Array = spec.get("turbo_spool", [PartsDB.SPOOL_START, PartsDB.SPOOL_FULL])
	return bar * clampf(throttle, 0.0, 1.0) * smoothstep(float(spool[0]), float(spool[1]), rpm)


static func peak_torque(spec: Dictionary) -> Vector2:
	var best := Vector2.ZERO
	for p in spec["torque_curve"]:
		if float(p[1]) > best.y:
			best = Vector2(float(p[0]), float(p[1]))
	return best


## Największa moc [KM] (liczona z krzywej co 100 obr./min do odcięcia).
static func peak_power_hp(spec: Dictionary) -> float:
	var best := 0.0
	var rpm := 1000.0
	while rpm <= float(spec["limiter_rpm"]):
		best = maxf(best, torque_at(spec, rpm) * rpm / 9549.0 * 1.3596)
		rpm += 100.0
	return best


## Moment z krzywej (interpolacja liniowa między punktami).
static func torque_at(spec: Dictionary, rpm: float) -> float:
	var curve: Array = spec["torque_curve"]
	var first: Array = curve[0]
	if rpm <= float(first[0]):
		return float(first[1]) * clampf(rpm / float(first[0]), 0.0, 1.0)
	for i in range(1, curve.size()):
		var a: Array = curve[i - 1]
		var b: Array = curve[i]
		if rpm <= float(b[0]):
			var t := (rpm - float(a[0])) / (float(b[0]) - float(a[0]))
			return lerpf(float(a[1]), float(b[1]), t)
	var last: Array = curve[curve.size() - 1]
	return float(last[1])


## Najważniejsze liczby auta (garaż, sklep, hamownia): moc [KM], moment [Nm] i jego obroty,
## masa, przyczepność, odcięcie i najlepszy czas 1/4 mili (symulacja, bez reakcji).
static func summary(spec: Dictionary) -> Dictionary:
	var peak := peak_torque(spec)
	return {
		"hp": peak_power_hp(spec),
		"torque": peak.y,
		"torque_rpm": peak.x,
		"mass": float(spec["mass"]),
		"grip": float(spec["grip"]),
		"limiter": float(spec["limiter_rpm"]),
		"quarter": CarPhysics.ideal_run(spec).x,
	}
