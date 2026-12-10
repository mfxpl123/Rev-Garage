class_name CarDB
extends RefCounted
## Dane techniczne aut (fikcyjne modele) używane przez fizykę wyścigu.
##
## Grafika i nazwy aut są w assets/sprites/cars/cars.json (z generatora), a tutaj
## tylko to, co potrzebne do jazdy. Krzywa momentu to punkty [obroty, Nm] mierzone
## „na kołach” (straty napędu są już w nich uwzględnione).
## Ulepszenia części (etap 5) nakłada [method build_spec] przez [method PartsDB.apply].

const SPECS := {
	"hayate_kei": {
		"drive": "FF",
		"mass": 760.0,
		"torque_curve": [[800, 52], [1500, 66], [2500, 84], [3500, 100], [4500, 104],
			[5500, 100], [6500, 90], [7200, 78], [7800, 64]],
		"idle_rpm": 900.0,
		"redline_rpm": 7000.0,
		"limiter_rpm": 7400.0,
		"gears": [3.27, 1.89, 1.31, 1.00, 0.82],
		"final_drive": 4.4,
		"wheel_radius": 0.28,
		"cd_a": 0.70,
		"grip": 1.4,
		"engine_inertia": 0.10,
		"wheel_inertia": 1.2,
		"shift_time": 0.24,
	},
	"hayate_r": {
		"drive": "FR",
		"mass": 1240.0,
		"torque_curve": [[800, 120], [1500, 150], [2500, 215], [3500, 275], [4500, 290],
			[5500, 280], [6500, 255], [7200, 225], [7800, 190]],
		"idle_rpm": 850.0,
		"redline_rpm": 7000.0,
		"limiter_rpm": 7500.0,
		"gears": [3.32, 1.90, 1.31, 1.00, 0.80],
		"final_drive": 4.1,
		"wheel_radius": 0.31,
		"cd_a": 0.62,
		"grip": 1.8,
		"engine_inertia": 0.18,
		"wheel_inertia": 1.8,
		"shift_time": 0.22,
	},
	"kagero_rs": {
		"drive": "FR",
		"mass": 1480.0,
		"torque_curve": [[800, 187], [1500, 253], [2500, 363], [3500, 446], [4500, 462],
			[5500, 446], [6500, 407], [7000, 374], [7600, 330]],
		"idle_rpm": 800.0,
		"redline_rpm": 6800.0,
		"limiter_rpm": 7200.0,
		"gears": [3.13, 1.98, 1.42, 1.08, 0.86, 0.72],
		"final_drive": 3.7,
		"wheel_radius": 0.32,
		"cd_a": 0.66,
		"grip": 1.8,
		"engine_inertia": 0.22,
		"wheel_inertia": 2.0,
		"shift_time": 0.20,
	},
	"raiden_gts": {
		"drive": "AWD",
		"mass": 1460.0,
		"torque_curve": [[800, 195], [1500, 268], [2500, 403], [3500, 525], [4500, 555],
			[5500, 549], [6500, 518], [7300, 470], [8000, 403]],
		"idle_rpm": 900.0,
		"redline_rpm": 7500.0,
		"limiter_rpm": 7900.0,
		"gears": [3.25, 2.05, 1.48, 1.12, 0.90, 0.75],
		"final_drive": 3.9,
		"wheel_radius": 0.32,
		"cd_a": 0.68,
		"grip": 1.35,
		"engine_inertia": 0.22,
		"wheel_inertia": 2.6,
		"shift_time": 0.18,
	},
}

const DRIVE_NAMES := {
	"FF": "przedni (FF)",
	"FR": "tylny (FR)",
	"AWD": "4x4 (AWD)",
}

## Kolejność aut w salonie, od najwolniejszego (etap 6). Każde auto seryjnie jest szybsze
## od poprzedniego po pełnym tuningu (sprawdza to test).
const ORDER: Array[String] = ["hayate_kei", "hayate_r", "kagero_rs", "raiden_gts"]
## Ceny w salonie: mniej więcej tyle, co pełny tuning poprzedniego auta
## (Kei 74 300, Hayate R 178 600, Kagero RS 297 700; patrz [method PartsDB.full_tune_price]).
const PRICES := {
	"hayate_kei": 0,
	"hayate_r": 65000,
	"kagero_rs": 155000,
	"raiden_gts": 260000,
}
## Sprzedaż: połowa ceny auta i połowa tego, co kosztowały zainstalowane części.
const SELL_SHARE := 0.5

## Krótkie opisy do salonu (najwyżej dwie linijki na karcie auta).
const DESCRIPTIONS := {
	"hayate_kei": "Lekkie auto miejskie. Tanie części, dobre na start.",
	"hayate_r": "Zwinne auto z tylnym napędem i mocnym środkiem obrotów.",
	"kagero_rs": "Ciężkie RS: dużo momentu i 6 biegów.",
	"raiden_gts": "Napęd 4x4 i najwięcej mocy w salonie.",
}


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
		model_id = "hayate_kei"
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
