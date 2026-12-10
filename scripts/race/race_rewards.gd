class_name RaceRewards
extends RefCounted
## Nagrody gotówkowe za wyścig drag. Sama logika, bez autoloadów (testy w tests/test_core.gd).
##
## Nagroda za wygraną rośnie z poziomem rywala (zaokrąglona do 10): do poziomu 15
## o 15% na poziom (auto startowe: 1: 500, 5: 870, 10: 1 760, 15: 3 540), dalej o 1,45%
## ([constant GROWTH_STEPS]), tak żeby nadążała za cenami części i aut droższych klas
## (balans: tools/balance_sim.gd). Ponad ostatnim poziomem tabeli rywali już nie rośnie.
## Przegrana daje 25% tej kwoty („za udział”), falstart nic.
## Premie liczone od nagrody za wygraną (także przy przegranej, ale nie przy falstarcie):
##   idealny start +10%, każda idealna zmiana biegu +4% (najwyżej 5), pobity rekord auta +20%.
## Reklama „Podwój nagrodę” dodaje drugi raz całą sumę.

const WIN_BASE := 500.0
## [ostatni poziom odcinka, wzrost na poziom]; poziomy powyżej ostatniego odcinka: bez wzrostu.
const GROWTH_STEPS: Array = [[15, 1.15], [9999, 1.0145]]
const LOSS_SHARE := 0.25
const PERFECT_START_SHARE := 0.10
const PERFECT_SHIFT_SHARE := 0.04
const MAX_PERFECT_SHIFTS := 5
const RECORD_SHARE := 0.20

static var _win_cache: Array[int] = []


## Nagroda za wygraną z rywalem danego poziomu.
static func win_reward(level: int) -> int:
	var top := RivalTable.LEVELS.size()
	if _win_cache.size() != top:
		_win_cache.clear()
		var v := WIN_BASE
		for lvl in range(1, top + 1):
			if lvl > 1:
				v *= _growth(lvl)
			_win_cache.append(_round10(v))
	return _win_cache[clampi(level, 1, top) - 1]


## Wzrost nagrody przy wejściu na poziom [param lvl].
static func _growth(lvl: int) -> float:
	for step: Array in GROWTH_STEPS:
		if lvl <= int(step[0]):
			return float(step[1])
	return 1.0


## Wynik wyścigu -> {"items": [[opis, kwota], ...], "total": suma}.
## Klucze wyniku: won, falstart, level, perfect_start, perfect_shifts, new_record.
static func compute(result: Dictionary) -> Dictionary:
	var level := maxi(1, int(result.get("level", 1)))
	if bool(result.get("falstart", false)):
		return {"items": [["Falstart: bez nagrody", 0]], "total": 0}
	var base := win_reward(level)
	var items: Array = []
	if bool(result.get("won", false)):
		items.append(["Wygrana (poziom %d)" % level, base])
	else:
		items.append(["Za udział (poziom %d)" % level, _round10(base * LOSS_SHARE)])
	if bool(result.get("perfect_start", false)):
		items.append(["Idealny start", _round10(base * PERFECT_START_SHARE)])
	var shifts := mini(int(result.get("perfect_shifts", 0)), MAX_PERFECT_SHIFTS)
	if shifts > 0:
		items.append(["Idealne zmiany ×%d" % shifts, _round10(base * PERFECT_SHIFT_SHARE * shifts)])
	if bool(result.get("new_record", false)):
		items.append(["Nowy rekord auta", _round10(base * RECORD_SHARE)])
	var total := 0
	for it in items:
		total += int(it[1])
	return {"items": items, "total": total}


static func _round10(value: float) -> int:
	return roundi(value / 10.0) * 10
