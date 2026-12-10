extends SceneTree
## Symulacja balansu: rywale, nagrody, ceny części i aut (etapy 5 i 6).
##
##   godot --headless --path . -s tools/balance_sim.gd                  # pełny raport
##   godot --headless --path . -s tools/balance_sim.gd -- --quick        # tylko kariery
##   godot --headless --path . -s tools/balance_sim.gd -- --quick --sell # stare auto sprzedawane
##   godot --headless --path . -s tools/balance_sim.gd -- --calibrate    # nowa tabela rywali
##
## Gracz i rywale jeżdżą tym samym automatem kierowcy ([RivalDriver]) na tej samej fizyce;
## błędy kierowcy (reakcja, obroty startu, zmiany biegów, temperatura opon) zależą od
## umiejętności. Kariera gracza: kupuje części według podpowiedzi z gry
## ([method PartsDB.recommend]: największy zysk czasu na wydaną gotówkę), gdy tylko go stać.
## Po pełnym tuningu zbiera na następne auto z salonu, kupuje je i od razu nim jeździ
## (stare auto zostaje w garażu, a z --sell jest od razu sprzedawane). Kariery liczone są
## bez reklam i z podwajaniem każdej nagrody reklamą.
##
## --calibrate dobiera dla każdego poziomu rywala auto, ulepszenia i mnożnik momentu tak,
## żeby mediana jego czasu wypadła na krzywej [constant KNOTS], i zapisuje tabelę
## do scripts/race/rival_table.gd. Po zmianie fizyki, aut albo części uruchom ją ponownie.

const TABLE_PATH := "res://scripts/race/rival_table.gd"
const SAMPLES := 32
## Docelowa mediana czasu rywala (od zielonego, z reakcją): punkty [poziom, czas],
## między nimi liniowo. Każde auto ma trzy odcinki:
## - wejście: kilka poziomów, które nowe, seryjne auto wygrywa od razu (auto startowe:
##   poziomy 1–7, z których gracz zbiera na pierwsze części);
## - tuning: 16 poziomów ułożonych według kosztu części — co 2 poziomy rywal odpowiada
##   graczowi, który wydał kolejną 1/8 kosztu pełnego tuningu (pierwsze części dają
##   najwięcej, więc rywale najpierw szybko mocnieją, potem wolniej); czas to średnia
##   median gracza przeciętnego (0,65) i dobrego (0,85) + 0,03 s;
## - plateau: 12–14 poziomów z łagodnym spadkiem do czasu dobrego gracza z pełnym tuningiem
##   (gracz wciąż wygrywa co któryś wyścig, zbierając na następne auto).
## Mediany graczy (przeciętny / dobry) po wydaniu 0, 1/8, …, 8/8 kosztu pełnego tuningu:
##   hayate_epr   15,15/15,05 14,45/14,34 14,16/14,06 13,86/13,76 13,56/13,47 13,37/13,26
##                13,20/13,09 13,09/12,97 12,98/12,84
##   kessler_k140 12,59/12,51 12,28/12,20 12,11/12,03 11,92/11,83 11,80/11,71 11,71/11,63
##                11,63/11,55 11,57/11,49 11,53/11,45
##   falke_r9rs   11,24/11,15 10,94/10,85 10,73/10,64 10,58/10,49 10,49/10,40 10,40/10,30
##                10,31/10,23 10,24/10,16 10,17/10,09
## Po zmianie fizyki, aut albo cen części policz mediany od nowa i uruchom --calibrate.
const KNOTS: Array = [
	[1, 17.30], [7, 15.13],                                # auto startowe: wejście
	[9, 14.425], [11, 14.14], [13, 13.84], [15, 13.545],    # auto startowe: tuning
	[17, 13.345], [19, 13.175], [21, 13.06], [23, 12.94],
	[35, 12.84],                                          # plateau: zbieranie na drugie auto
	[38, 12.58], [40, 12.27], [42, 12.10], [44, 11.905],    # drugie auto: wejście i tuning
	[46, 11.785], [48, 11.70], [50, 11.62], [52, 11.56], [54, 11.52],
	[68, 11.45],                                          # plateau: zbieranie na trzecie auto
	[71, 11.225], [73, 10.925], [75, 10.715], [77, 10.565], # trzecie auto: wejście i tuning
	[79, 10.475], [81, 10.38], [83, 10.30], [85, 10.23], [87, 10.16],
	[101, 10.04],                                         # po pełnym tuningu: coraz trudniej
]
## Umiejętności gracza w raporcie: dobry gracz i przeciętny.
const PLAYER_SKILLS: Array[float] = [0.85, 0.65]
const CAREERS := 4
const MAX_RACES := 900
const FULL_LEVELS := 35

var _median_cache := {}
## --sell: po zakupie nowego auta stare jest sprzedawane (50% ceny i części).
var _sell_old := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_sell_old = "--sell" in args
	if "--calibrate" in args:
		_calibrate()
	else:
		_report("--quick" in args)
	quit()


static func table_levels() -> int:
	return int(KNOTS[KNOTS.size() - 1][0])


## Docelowa mediana czasu rywala na poziomie (z [constant KNOTS]).
static func target_time(lvl: int) -> float:
	lvl = clampi(lvl, 1, table_levels())
	for i in range(1, KNOTS.size()):
		var a: Array = KNOTS[i - 1]
		var b: Array = KNOTS[i]
		if lvl <= int(b[0]):
			return lerpf(float(a[1]), float(b[1]), float(lvl - int(a[0])) / float(int(b[0]) - int(a[0])))
	return float(KNOTS[KNOTS.size() - 1][1])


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


static func full_upgrades() -> Dictionary:
	var full := {}
	for part in PartsDB.PARTS:
		full[part] = PartsDB.MAX_LEVEL
	return full


# --- Kalibracja rywali ------------------------------------------------------------

func _calibrate() -> void:
	var rows: Array = []
	var targets: Array = []
	var idx := 0
	for lvl in range(1, table_levels() + 1):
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
		print("poziom %3d  cel %.3f  %-11s pkt %2d  ×%.3f  mediana %.3f" % [lvl, target, row[0], row[1], row[2], got])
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
		"## Ostatni poziom tabeli to najwyższy poziom rywala w grze.",
		"",
		"const TARGETS: Array[float] = [",
	]
	for i in targets.size():
		lines.append("\t%.3f,  # poziom %d" % [targets[i], i + 1])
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

## [param quick]: tylko kariery (bez tabeli rywali i czasów aut).
func _report(quick: bool) -> void:
	var gs: Node = root.get_node_or_null("GameState")
	var start_cash := int(gs.default_data()["currencies"]["cash"]) if gs else 0
	print("== Auta: cena, pełny tuning, czas 1/4 mili (idealny kierowca) ==")
	for model in CarDB.ORDER:
		var stock := CarPhysics.ideal_run(CarDB.build_spec(model)).x
		var tuned := CarPhysics.ideal_run(CarDB.build_spec(model, full_upgrades())).x
		print("%-12s cena %7d  tuning %7d  seryjnie %.2f s  po tuningu %.2f s" % [CarView.model_name(model),
			CarDB.price(model), PartsDB.full_tune_price(model), stock, tuned])
	if not quick:
		_report_rivals()
		_report_players()
	for ads in [false, true]:
		for skill in PLAYER_SKILLS:
			_report_careers(skill, ads, start_cash)


func _report_rivals() -> void:
	print("\n== Rywale: cel / mediana, nagroda za wygraną ==")
	for lvl in [1, 4, 7, 11, 15, 19, 23, 29, 35, 38, 42, 46, 50, 54, 61, 68, 71, 75, 79, 83, 87, 94, 101]:
		if lvl > RivalTable.LEVELS.size():
			continue
		var spec := RivalDriver.spec_for(lvl)
		var p := RivalDriver.profile(lvl)
		print("poziom %3d  %-11s pkt %2d  cel %.2f  mediana %.2f  nagroda %6d" % [lvl, p["model"], p["points"],
			RivalTable.TARGETS[lvl - 1], median_time(spec, p["skill"]), RaceRewards.win_reward(lvl)])


## Mediana czasu gracza i ostatni poziom, na którym jest szybszy od mediany rywala.
func _report_players() -> void:
	print("\n== Gracz: mediana czasu i ostatni poziom rywala, z którym zwykle wygrywa ==")
	for model in CarDB.ORDER:
		for upg in [{}, full_upgrades()]:
			var spec := CarDB.build_spec(model, upg)
			var line := "%-12s %-11s" % [CarView.model_name(model), "seryjnie" if upg.is_empty() else "po tuningu"]
			for skill in PLAYER_SKILLS:
				var m := median_time(spec, skill)
				var top := 0
				for i in RivalTable.TARGETS.size():
					if RivalTable.TARGETS[i] > m:
						top = i + 1
				line += "  gracz %.2f: %.2f s, poziom %3d" % [skill, m, top]
			print(line)


## Kariery od zera przez wszystkie auta salonu.
func _report_careers(skill: float, ads: bool, start_cash: int) -> void:
	print("\n-- kariery: umiejętność %.2f, %s%s --" % [skill, "nagroda podwajana reklamą" if ads else "bez reklam",
		", stare auto sprzedawane" if _sell_old else ""])
	var runs: Array = []
	for c in CAREERS:
		runs.append(_career(skill, ads, start_cash, 31 * (c + 1)))
	print("%-12s %9s %9s %13s %9s %13s %8s" % ["auto", "kupno", "poz.", "tuning: wyśc.", "wygr.", "poz. po tun.",
		"zbieranie"])
	for i in CarDB.ORDER.size():
		var keys := ["bought_race", "bought_level", "tune_races", "tune_wins", "full_level", "save_races"]
		var avg := {}
		for k in keys:
			var sum := 0.0
			var n := 0
			for r: Array in runs:
				if i < r.size() and int(r[i].get(k, -1)) >= 0:
					sum += float(r[i][k])
					n += 1
			avg[k] = ("%.0f" % (sum / n)) if n == runs.size() else ("—" if n == 0 else "%.0f*" % (sum / n))
		print("%-12s %9s %9s %13s %9s %13s %8s" % [CarView.model_name(CarDB.ORDER[i]), avg["bought_race"],
			avg["bought_level"], avg["tune_races"], avg["tune_wins"], avg["full_level"], avg["save_races"]])
	var tune: Array = []
	for r: Array in runs:
		for i in r.size():
			if int(r[i].get("tune_races", -1)) >= 0:
				tune.append(int(r[i]["tune_races"]))
	tune.sort()
	print("tuning jednego auta: od %d do %d wyścigów (wszystkie auta i kariery)" % [tune[0], tune[tune.size() - 1]])


## Jedna kariera. Zwraca statystyki każdego kupionego auta: wyścig i poziom rywala przy zakupie,
## liczba wyścigów i wygranych do pełnego tuningu, poziom po tuningu, wyścigi zbierania
## na następne auto (-1 = nie doszło do tego w limicie wyścigów).
func _career(skill: float, ads: bool, start_cash: int, seed_base: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_base
	var model := CarDB.ORDER[0]
	var upg := {}
	var cash := start_cash
	var lvl := 1
	var best := INF
	var races := 0
	var wins := 0
	var cars: Array = [_car_entry(0, 1, 0)]
	while races < MAX_RACES:
		while true:
			var rec := PartsDB.recommend(model, upg)
			if rec.is_empty() or cash < int(rec["price"]):
				break
			cash -= int(rec["price"])
			upg = PartsDB.with_level(upg, rec["part"], rec["level"])
		var cur: Dictionary = cars[cars.size() - 1]
		if PartsDB.total_levels(upg) >= FULL_LEVELS:
			if int(cur["tune_races"]) < 0:
				cur["tune_races"] = races - int(cur["bought_race"])
				cur["tune_wins"] = wins - int(cur["_wins"])
				cur["full_level"] = lvl
				cur["_full_race"] = races
			var next := CarDB.next_model(model)
			if next == "":
				break
			if cash >= CarDB.price(next):
				cash -= CarDB.price(next)
				if _sell_old:
					cash += CarDB.sell_value(model, upg)
				cur["save_races"] = races - int(cur["_full_race"])
				model = next
				upg = {}
				best = INF
				cars.append(_car_entry(races, lvl, wins))
				continue
		var spec := CarDB.build_spec(model, upg)
		var p := RivalDriver.new(1, rng, "", spec, skill).simulate_quarter()
		var r := RivalDriver.new(lvl, rng).simulate_quarter()
		var won: bool = p["time"] < r["time"]
		var new_record: bool = p["time"] < best and best < INF
		best = minf(best, p["time"])
		var reward := RaceRewards.compute({"won": won, "level": lvl, "perfect_start": p["perfect_start"],
			"perfect_shifts": p["perfect_shifts"], "new_record": new_record})
		cash += int(reward["total"]) * (2 if ads else 1)
		races += 1
		if won:
			wins += 1
			lvl = mini(lvl + 1, RivalTable.LEVELS.size())
	return cars


func _car_entry(race: int, lvl: int, wins: int) -> Dictionary:
	return {"bought_race": race, "bought_level": lvl, "tune_races": -1, "tune_wins": -1, "full_level": -1,
		"save_races": -1, "_wins": wins, "_full_race": -1}
