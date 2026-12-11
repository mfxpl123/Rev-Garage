class_name PartsDB
extends RefCounted
## Części tuningowe (etap 5): siedem części po 5 poziomów.
##
## Ulepszenia auta to słownik {id_części: poziom} (zapis: garage.upgrades[id_auta]).
## [method apply] zmienia dane techniczne auta (krzywa momentu, odcięcie, przyczepność,
## masa, przełożenia, czas zmiany biegu); woła ją [method CarDB.build_spec].
## Ceny rosną z poziomem i klasą auta. Bez autoloadów (używane w testach).

const MAX_LEVEL := 5
const PARTS: Array[String] = ["turbo", "wtrysk", "ecu", "wydech", "opony", "skrzynia", "masa"]

const NAMES := {
	"turbo": "Turbo",
	"wtrysk": "Wtrysk",
	"ecu": "ECU",
	"wydech": "Wydech",
	"opony": "Opony",
	"skrzynia": "Skrzynia",
	"masa": "Redukcja masy",
}

const DESCRIPTIONS := {
	"turbo": "Doładowanie: dużo momentu od średnich obrotów.",
	"wtrysk": "Większe wtryskiwacze: moment w całym zakresie obrotów.",
	"ecu": "Nowa mapa silnika: wyższe odcięcie i mocniejsza góra.",
	"wydech": "Mniejsze opory wydechu: więcej momentu u góry.",
	"opony": "Miękka mieszanka: lepsza przyczepność na starcie.",
	"skrzynia": "Krótsze przełożenia i szybsza zmiana biegu.",
	"masa": "Lżejsze fotele, szyby i felgi: mniejsza masa.",
}

## Efekty na jeden poziom (sumują się liniowo z poziomem), przed skalą klasy auta.
const TURBO_GAIN := 0.075        ## moment, w pełni od SPOOL_FULL obr./min
const SPOOL_START := 1800.0
const SPOOL_FULL := 4200.0
## Wskaźnik doładowania na desce: auto bez seryjnego turbo dostaje TURBO_BAR_BASE, a każdy
## poziom części dokłada TURBO_BAR_STEP barów (także do seryjnego turbo).
const TURBO_BAR_BASE := 0.25
const TURBO_BAR_STEP := 0.15
const INJECTION_GAIN := 0.03     ## moment w całym zakresie
const ECU_GAIN := 0.015          ## moment w całym zakresie
const ECU_RPM := 120.0           ## podniesienie czerwonego pola i odcięcia
const ECU_STRETCH := 0.03        ## rozciągnięcie krzywej powyżej szczytu momentu
const EXHAUST_GAIN := 0.025      ## moment u góry (od 40% przy 2500 do 100% przy 5500)
const TIRE_GAIN := 0.06          ## przyczepność
const GEAR_FINAL := 0.01         ## krótsze przełożenie główne
const GEAR_SHIFT := 0.12         ## krótsza przerwa przy zmianie biegu
const MASS_CUT := 0.025          ## mniejsza masa

## Cena poziomu 1 dla auta startowego i mnożniki kolejnych poziomów. Ceny dobrane symulacją
## (tools/balance_sim.gd --quick): bez reklam pełny tuning każdego auta to ok. 44 wyścigi
## dobrego gracza i 56 przeciętnego.
const BASE_PRICE := {
	"turbo": 2100,
	"wtrysk": 1680,
	"ecu": 1820,
	"wydech": 1680,
	"opony": 1540,
	"skrzynia": 1540,
	"masa": 1680,
}
const LEVEL_MULT: Array[float] = [1.0, 1.35, 1.7, 2.1, 2.5]
## Skala efektów dla klasy auta: auto startowe zyskuje najwięcej (względnie), żeby po pełnym
## tuningu było blisko, ale nie szybciej niż seryjne auto z wyższej klasy.
const CLASS_GAIN := {
	"hayate_epr": 0.7,
	"kessler_k140": 0.3,
	"falke_r9rs": 0.35,
}
## Mnożnik cen dla klasy auta (droższe auta = droższe części).
const CLASS_MULT := {
	"hayate_epr": 1.0,
	"kessler_k140": 2.3,
	"falke_r9rs": 3.2,
}


static func part_name(part: String) -> String:
	return str(NAMES.get(part, part))


static func level_of(upgrades: Dictionary, part: String) -> int:
	return clampi(int(upgrades.get(part, 0)), 0, MAX_LEVEL)


## Cena poziomu [param lvl] (1..5) części dla auta.
static func price(model_id: String, part: String, lvl: int) -> int:
	if lvl < 1 or lvl > MAX_LEVEL:
		return 0
	var p := float(BASE_PRICE.get(part, 1000)) * LEVEL_MULT[lvl - 1] * float(CLASS_MULT.get(model_id, 1.0))
	return int(roundf(p / 50.0)) * 50


## Suma cen wszystkich poziomów wszystkich części (pełny tuning auta).
static func full_tune_price(model_id: String) -> int:
	var total := 0
	for part in PARTS:
		for lvl in range(1, MAX_LEVEL + 1):
			total += price(model_id, part, lvl)
	return total


## Liczba zainstalowanych poziomów (0..35).
static func total_levels(upgrades: Dictionary) -> int:
	var n := 0
	for part in PARTS:
		n += level_of(upgrades, part)
	return n


## Kopia ulepszeń z poziomem części podniesionym o 1.
static func with_level(upgrades: Dictionary, part: String, lvl: int) -> Dictionary:
	var out := upgrades.duplicate()
	out[part] = clampi(lvl, 0, MAX_LEVEL)
	return out


## Ulepszenia rywala: [param points] poziomów rozdanych po kolei na wszystkie części
## (7 punktów = każda część na poziomie 1).
static func spread(points: int) -> Dictionary:
	var out := {}
	points = clampi(points, 0, PARTS.size() * MAX_LEVEL)
	for i in points:
		var part: String = PARTS[i % PARTS.size()]
		out[part] = int(out.get(part, 0)) + 1
	return out


static func class_gain(model_id: String) -> float:
	return float(CLASS_GAIN.get(model_id, 0.6))


## Krótki opis efektu jednego poziomu części dla auta (do sklepu).
static func effect_text(model_id: String, part: String) -> String:
	var k := class_gain(model_id)
	match part:
		"turbo":
			return "+%s momentu od %d obr./min" % [_pct(TURBO_GAIN * k), int(SPOOL_FULL)]
		"wtrysk":
			return "+%s momentu w całym zakresie" % _pct(INJECTION_GAIN * k)
		"ecu":
			return "+%d obr./min odcięcia, +%s momentu" % [roundi(ECU_RPM * k), _pct(ECU_GAIN * k)]
		"wydech":
			return "+%s momentu u góry" % _pct(EXHAUST_GAIN * k)
		"opony":
			return "+%s przyczepności" % _pct(TIRE_GAIN * k)
		"skrzynia":
			return "−%s czasu zmiany biegu, krótsze przełożenia" % _pct(GEAR_SHIFT * k)
		"masa":
			return "−%s masy" % _pct(MASS_CUT * k)
	return ""


## Procent z jednym miejscem po przecinku (bez „,0”).
static func _pct(v: float) -> String:
	var p := snappedf(v * 100.0, 0.1)
	if is_equal_approx(p, roundf(p)):
		return "%d%%" % roundi(p)
	return ("%.1f%%" % p).replace(".", ",")


## Dane auta z ulepszeniami (kopia; [param spec] się nie zmienia).
static func apply(spec: Dictionary, upgrades: Dictionary) -> Dictionary:
	if total_levels(upgrades) == 0:
		return spec
	var out := spec.duplicate(true)
	var t := level_of(upgrades, "turbo")
	var w := level_of(upgrades, "wtrysk")
	var e := level_of(upgrades, "ecu")
	var x := level_of(upgrades, "wydech")
	var o := level_of(upgrades, "opony")
	var s := level_of(upgrades, "skrzynia")
	var m := level_of(upgrades, "masa")
	var k := class_gain(str(spec.get("model_id", "")))

	if t + w + e + x > 0:
		var peak_rpm := CarDB.peak_torque(spec).x
		var stretch := 1.0 + ECU_STRETCH * k * e
		var curve: Array = spec["torque_curve"]
		var top := float(curve[curve.size() - 1][0])
		top = peak_rpm + (top - peak_rpm) * stretch
		var new_curve: Array = []
		var r := 500.0
		while r <= top + 1.0:
			var src := r if r <= peak_rpm else peak_rpm + (r - peak_rpm) / stretch
			var gain := INJECTION_GAIN * w + ECU_GAIN * e
			gain += TURBO_GAIN * t * smoothstep(SPOOL_START, SPOOL_FULL, r)
			gain += EXHAUST_GAIN * x * lerpf(0.4, 1.0, clampf((r - 2500.0) / 3000.0, 0.0, 1.0))
			new_curve.append([r, snappedf(CarDB.torque_at(spec, src) * (1.0 + gain * k), 0.1)])
			r += 250.0
		out["torque_curve"] = new_curve
		out["redline_rpm"] = float(spec["redline_rpm"]) + roundf(ECU_RPM * k) * e
		out["limiter_rpm"] = float(spec["limiter_rpm"]) + roundf(ECU_RPM * k) * e
	if t > 0:
		var stock := CarDB.turbo_bar(spec)
		out["turbo_bar"] = (stock if stock > 0.0 else TURBO_BAR_BASE) + TURBO_BAR_STEP * t
		if not spec.has("turbo_spool"):
			out["turbo_spool"] = [SPOOL_START, SPOOL_FULL]
	out["grip"] = float(spec["grip"]) * (1.0 + TIRE_GAIN * k * o)
	out["final_drive"] = float(spec["final_drive"]) * (1.0 + GEAR_FINAL * k * s)
	out["shift_time"] = float(spec["shift_time"]) * (1.0 - GEAR_SHIFT * k * s)
	out["mass"] = float(spec["mass"]) * (1.0 - MASS_CUT * k * m)
	return out


# --- Podpowiedzi ----------------------------------------------------------------

## Zysk czasu [s] na 1/4 mili (najlepszy przejazd) z następnego poziomu części;
## 0, gdy część jest na maksimum. Każde wywołanie to dwie krótkie symulacje.
static func next_gain(model_id: String, upgrades: Dictionary, part: String) -> float:
	var lvl := level_of(upgrades, part)
	if lvl >= MAX_LEVEL:
		return 0.0
	var now := CarPhysics.ideal_run(CarDB.build_spec(model_id, upgrades)).x
	var after := CarPhysics.ideal_run(CarDB.build_spec(model_id, with_level(upgrades, part, lvl + 1))).x
	return now - after


## Najlepsze ulepszenie wg zysku czasu na wydaną gotówkę spośród [param gains]
## ({część: zysk [s]}). Gdy żadna część już nie przyspiesza, najtańsza z pozostałych.
## Zwraca {part, level, price, gain} albo pusty słownik (wszystko na maksimum).
static func pick_best(model_id: String, upgrades: Dictionary, gains: Dictionary) -> Dictionary:
	var best := {}
	var best_score := 0.0
	var cheapest := {}
	for part in PARTS:
		var lvl := level_of(upgrades, part) + 1
		if lvl > MAX_LEVEL:
			continue
		var cost := price(model_id, part, lvl)
		var gain := float(gains.get(part, 0.0))
		if cheapest.is_empty() or cost < int(cheapest["price"]):
			cheapest = {"part": part, "level": lvl, "price": cost, "gain": maxf(gain, 0.0)}
		if gain < 0.005:
			continue
		var score := gain / float(cost)
		if score > best_score:
			best_score = score
			best = {"part": part, "level": lvl, "price": cost, "gain": gain}
	return best if not best.is_empty() else cheapest


## Podpowiedź „co warto ulepszyć” (od razu, wszystkie części naraz).
static func recommend(model_id: String, upgrades: Dictionary) -> Dictionary:
	var gains := {}
	for part in PARTS:
		gains[part] = next_gain(model_id, upgrades, part)
	return pick_best(model_id, upgrades, gains)


## Jak [method recommend], ale jedna część na klatkę, żeby ekran nie przycinał się na telefonie.
static func recommend_async(tree: SceneTree, model_id: String, upgrades: Dictionary) -> Dictionary:
	var gains := {}
	for part in PARTS:
		gains[part] = next_gain(model_id, upgrades, part)
		await tree.process_frame
	return pick_best(model_id, upgrades, gains)
