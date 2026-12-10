extends SceneTree
## Symulacja balansu: rywale, nagrody i ceny części (etap 5).
##
##   godot --headless --path . -s tools/balance_sim.gd                  # raport
##   godot --headless --path . -s tools/balance_sim.gd -- --calibrate    # nowa tabela rywali
##
## Gracz i rywale jeżdżą tym samym automatem kierowcy ([RivalDriver]) na tej samej fizyce;
## błędy kierowcy (reakcja, obroty startu, zmiany biegów, temperatura opon) zależą od
## umiejętności. Gracz kupuje części według podpowiedzi z gry ([method PartsDB.recommend]:
## największy zysk czasu na wydaną gotówkę), gdy tylko go stać. Reklamy „×2” pomijamy.
##
## --calibrate dobiera dla każdego poziomu rywala auto, ulepszenia i mnożnik momentu tak,
## żeby mediana jego czasu wypadła na krzywej [method target_time], i zapisuje tabelę
## do scripts/race/rival_table.gd. Po zmianie fizyki, aut albo części uruchom ją ponownie.

const TABLE_PATH := "res://scripts/race/rival_table.gd"
const TABLE_LEVELS := 30
const SAMPLES := 32
## Umiejętności gracza w raporcie: dobry gracz i przeciętny.
const PLAYER_SKILLS: Array[float] = [0.85, 0.65]
const CAREERS := 4
const MAX_RACES := 250

var _median_cache := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--calibrate" in args:
		_calibrate()
	else:
		_report("--quick" in args)
	quit()


## Docelowa mediana czasu rywala (od zielonego, z reakcją) na poziomie.
static func target_time(lvl: int) -> float:
	if lvl <= 8:
		return 17.8 - 0.35 * (lvl - 1)
	if lvl <= 16:
		return 15.35 - 0.25 * (lvl - 8)
	return 13.35 - 0.2 * (lvl - 16)


# --- Próbkowanie ------------------------------------------------------------------

## Mediana czasów [SAMPLES] przejazdów kierowcy o umiejętności [param skill] autem
## [param spec] (wspólne ziarna losowania, żeby porównania były gładkie).
func median_time(spec: Dictionary, skill: float) -> float:
	var key := hash([spec, skill])
	if _median_cache.has(key):
		return _median_cache[key]
	var times: Array[float] = []
	for i in SAMPLES:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7919 * (i + 1)
		times.append(RivalDriver.new(1, rng, "", spec, skill).simulate_quarter()["time"])
	times.sort()
	var m := (times[SAMPLES / 2 - 1] + times[SAMPLES / 2]) * 0.5
	_median_cache[key] = m
	return m


func rival_median(model: String, points: int, mult: float, skill: float) -> float:
	return median_time(CarDB.build_rival_spec(model, mult, PartsDB.spread(points)), skill)


func win_rate(spec: Dictionary, skill: float, lvl: int, n: int = 40) -> float:
	var wins := 0
	for i in n:
		var rng := RandomNumberGenerator.new()
		rng.seed = 104729 * (i + 1) + lvl
		var p: float = RivalDriver.new(1, rng, "", spec, skill).simulate_quarter()["time"]
		var r: float = RivalDriver.new(lvl, rng).simulate_quarter()["time"]
		if p < r:
			wins += 1
	return float(wins) / n


# --- Kalibracja rywali ------------------------------------------------------------

func _calibrate() -> void:
	var rows: Array = []
	var targets: Array = []
	var idx := 0
	for lvl in range(1, TABLE_LEVELS + 1):
		var target := target_time(lvl)
		var skill := RivalDriver.skill_for(lvl)
		var row: Array = []
		while row.is_empty():
			var model: String = RivalDriver.MODELS[idx]
			var full := rival_median(model, 35, 1.0, skill)
			var last := idx == RivalDriver.MODELS.size() - 1
			if full > target and not last:
				idx += 1
				continue
			if full > target:
				row = [model, 35, _bisect_mult(model, 35, skill, target, 1.0, 1.4)]
			elif rival_median(model, 0, 1.0, skill) <= target:
				row = [model, 0, _bisect_mult(model, 0, skill, target, 0.5, 1.0)]
			else:
				var lo := 0
				var hi := 35
				while hi - lo > 1:
					var mid := (lo + hi) / 2
					if rival_median(model, mid, 1.0, skill) <= target:
						hi = mid
					else:
						lo = mid
				row = [model, lo, _bisect_mult(model, lo, skill, target, 1.0, 1.15)]
		var got := rival_median(row[0], row[1], row[2], skill)
		print("poziom %2d  cel %.2f  %-11s pkt %2d  ×%.3f  mediana %.2f" % [lvl, target, row[0], row[1], row[2], got])
		rows.append(row)
		targets.append(target)
	_write_table(rows, targets)


func _bisect_mult(model: String, points: int, skill: float, target: float, lo: float, hi: float) -> float:
	for i in 7:
		var mid := (lo + hi) * 0.5
		if rival_median(model, points, mid, skill) <= target:
			hi = mid
		else:
			lo = mid
	return snappedf((lo + hi) * 0.5, 0.001)


func _write_table(rows: Array, targets: Array) -> void:
	var lines: Array[String] = [
		"class_name RivalTable",
		"extends RefCounted",
		"## WYGENEROWANE przez tools/balance_sim.gd (tryb --calibrate). Nie edytuj ręcznie.",
		"##",
		"## Każdy poziom rywala: auto, punkty ulepszeń (PartsDB.spread) i mnożnik momentu",
		"## dobrane tak, żeby mediana czasu rywala (od zielonego, z reakcją) wypadła na TARGETS.",
		"",
		"const TARGETS: Array[float] = [",
	]
	for i in targets.size():
		lines.append("\t%.2f,  # poziom %d" % [targets[i], i + 1])
	lines.append("]")
	lines.append("")
	lines.append("## Poziom rywala -> [model, punkty ulepszeń, mnożnik momentu].")
	lines.append("const LEVELS: Array = [")
	for i in rows.size():
		var r: Array = rows[i]
		lines.append("\t[\"%s\", %d, %.3f],  # poziom %d" % [r[0], r[1], r[2], i + 1])
	lines.append("]")
	var f := FileAccess.open(TABLE_PATH, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("Zapisano ", TABLE_PATH)


# --- Raport -----------------------------------------------------------------------

## [param quick]: tylko ceny i kariery (bez tabeli rywali i szans).
func _report(quick: bool) -> void:
	var gs: Node = root.get_node_or_null("GameState")
	var start_cash := int(gs.default_data()["currencies"]["cash"]) if gs else 0
	var model := "hayate_kei"
	print("== Ceny części: %s ==" % CarView.model_name(model))
	for part in PartsDB.PARTS:
		var line := "%-14s" % PartsDB.part_name(part)
		for lvl in range(1, PartsDB.MAX_LEVEL + 1):
			line += " %6d" % PartsDB.price(model, part, lvl)
		print(line)
	print("Pełny tuning: %d (start gry: %d gotówki)" % [PartsDB.full_tune_price(model), start_cash])
	if quick:
		for skill in PLAYER_SKILLS:
			_report_careers(model, skill, start_cash)
		return

	print("\n== Rywale: cel / mediana (umiejętność rywala) ==")
	for lvl in [1, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 25, 30]:
		var spec := RivalDriver.spec_for(lvl)
		var p := RivalDriver.profile(lvl)
		print("poziom %2d  %-11s pkt %2d  cel %.2f  mediana %.2f" % [lvl, p["model"], p["points"],
			target_time(lvl), median_time(spec, p["skill"])])

	for skill in PLAYER_SKILLS:
		_report_player(model, skill, start_cash)


func _report_player(model: String, skill: float, start_cash: int) -> void:
	print("\n== Gracz: umiejętność %.2f, %s ==" % [skill, CarView.model_name(model)])
	# Szanse z kolejnymi zakupami według podpowiedzi.
	var path: Array = [{}]
	var upg := {}
	while PartsDB.total_levels(upg) < PartsDB.PARTS.size() * PartsDB.MAX_LEVEL:
		var rec := PartsDB.recommend(model, upg)
		if rec.is_empty():
			break
		upg = PartsDB.with_level(upg, rec["part"], rec["level"])
		path.append(upg)
	var levels := [4, 6, 7, 8, 9, 10, 12, 14, 15, 16]
	var head := "ulepszeń  czas  "
	for lvl in levels:
		head += " p%-3d" % lvl
	print(head)
	for n in [0, 1, 3, 5, 7, 10, 15, 20, 35]:
		if n >= path.size():
			continue
		var spec := CarDB.build_spec(model, path[n])
		var line := "%7d  %5.2f " % [n, median_time(spec, skill)]
		for lvl in levels:
			line += " %3d%%" % roundi(win_rate(spec, skill, lvl) * 100.0)
		print(line)
	_report_careers(model, skill, start_cash)


## Kariery od zera: zakupy według podpowiedzi, gdy tylko stać gracza.
func _report_careers(model: String, skill: float, start_cash: int) -> void:
	print("-- kariery (umiejętność %.2f) --" % skill)
	var stats := []
	for c in CAREERS:
		stats.append(_career(model, skill, start_cash, 31 * (c + 1)))
	var keys := ["first_races", "first_wins", "l8_races", "l8_upgrades", "full_races", "full_wins", "full_level",
		"earned"]
	var names := {
		"first_races": "wyścigi do 1. zakupu",
		"first_wins": "wygrane do 1. zakupu",
		"l8_races": "wyścigi do wygranej z poz. 8",
		"l8_upgrades": "ulepszenia przy wygranej z poz. 8",
		"full_races": "wyścigi do pełnego tuningu",
		"full_wins": "wygrane do pełnego tuningu",
		"full_level": "poziom rywala po pełnym tuningu",
		"earned": "zarobione do pełnego tuningu",
	}
	for k in keys:
		var vals: Array = []
		for s in stats:
			vals.append(s[k])
		vals.sort()
		var sum := 0.0
		for v in vals:
			sum += float(v)
		print("%-34s śr. %5.1f  (od %s do %s)" % [names[k], sum / vals.size(), vals[0], vals[vals.size() - 1]])


func _career(model: String, skill: float, start_cash: int, seed_base: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_base
	var upg := {}
	var cash := start_cash
	var lvl := 1
	var best := INF
	var races := 0
	var wins := 0
	var out := {"first_races": -1, "first_wins": -1, "l8_races": -1, "l8_upgrades": -1,
		"full_races": -1, "full_wins": -1, "full_level": -1, "earned": 0}
	var full := PartsDB.PARTS.size() * PartsDB.MAX_LEVEL
	while races < MAX_RACES:
		while true:
			var rec := PartsDB.recommend(model, upg)
			if rec.is_empty() or cash < int(rec["price"]):
				break
			cash -= int(rec["price"])
			upg = PartsDB.with_level(upg, rec["part"], rec["level"])
			if out["first_races"] < 0:
				out["first_races"] = races
				out["first_wins"] = wins
		if PartsDB.total_levels(upg) >= full and out["full_races"] < 0:
			out["full_races"] = races
			out["full_wins"] = wins
			out["full_level"] = lvl
			break
		var spec := CarDB.build_spec(model, upg)
		var p := RivalDriver.new(1, rng, "", spec, skill).simulate_quarter()
		var r := RivalDriver.new(lvl, rng).simulate_quarter()
		var won: bool = p["time"] < r["time"]
		var new_record: bool = p["time"] < best and best < INF
		best = minf(best, p["time"])
		var reward := RaceRewards.compute({"won": won, "level": lvl, "perfect_start": p["perfect_start"],
			"perfect_shifts": p["perfect_shifts"], "new_record": new_record})
		cash += int(reward["total"])
		if PartsDB.total_levels(upg) < full:
			out["earned"] = int(out["earned"]) + int(reward["total"])
		races += 1
		if won:
			wins += 1
			if lvl == 8:
				out["l8_races"] = races
				out["l8_upgrades"] = PartsDB.total_levels(upg)
			lvl += 1
	return out
