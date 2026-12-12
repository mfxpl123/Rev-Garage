extends Node
## Waluty gry: gotówka, diamenty i skrzynki.
##
## Stan trzymany jest w GameState.data["currencies"]; ten autoload pilnuje
## poprawności operacji i rozgłasza zmiany sygnałem [signal currency_changed].

signal currency_changed(currency: StringName, amount: int, delta: int)

const CASH := &"cash"
const DIAMONDS := &"diamonds"
const CRATES := &"crates"
const ALL: Array[StringName] = [CRATES, DIAMONDS, CASH]

const NAMES := {
	CASH: "Gotówka",
	DIAMONDS: "Diamenty",
	CRATES: "Skrzynki",
}


func _ready() -> void:
	GameState.progress_reset.connect(_on_progress_reset)
	GameState.progress_replaced.connect(_on_progress_reset)


func get_amount(currency: StringName) -> int:
	return int(GameState.data["currencies"].get(String(currency), 0))


func can_afford(currency: StringName, amount: int) -> bool:
	return get_amount(currency) >= amount


func add(currency: StringName, amount: int) -> void:
	if amount == 0:
		return
	var value := maxi(0, get_amount(currency) + amount)
	GameState.data["currencies"][String(currency)] = value
	GameState.request_save()
	currency_changed.emit(currency, value, amount)


## Zwraca false (i nic nie zmienia), jeśli gracza nie stać.
func spend(currency: StringName, amount: int) -> bool:
	if amount < 0 or not can_afford(currency, amount):
		return false
	add(currency, -amount)
	return true


## 1234567 -> "1 234 567" (polski zapis z odstępami co trzy cyfry).
static func format_amount(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = " " + out
	return ("-" + out) if value < 0 else out


func _on_progress_reset() -> void:
	for c in ALL:
		currency_changed.emit(c, get_amount(c), 0)
