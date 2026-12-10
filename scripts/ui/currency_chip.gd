class_name CurrencyChip
extends PanelContainer
## Żeton waluty na górnym pasku: ikona + kwota z animacją przy zmianie.

const ICONS := {
	&"cash": preload("res://assets/ui/icon_cash.png"),
	&"diamonds": preload("res://assets/ui/icon_diamond.png"),
	&"crates": preload("res://assets/ui/icon_crate.png"),
}
const GAIN_COLOR := Color(0.55, 1.0, 0.55)
const LOSS_COLOR := Color(1.0, 0.45, 0.4)

@export var currency: StringName = &"cash"

var _shown := 0.0
var _tween: Tween

@onready var _icon: TextureRect = $HBox/Icon
@onready var _value: Label = $HBox/Value


func _ready() -> void:
	_icon.texture = ICONS.get(currency)
	tooltip_text = Economy.NAMES.get(currency, "")
	_shown = Economy.get_amount(currency)
	_refresh()
	Economy.currency_changed.connect(_on_currency_changed)


func _on_currency_changed(changed: StringName, amount: int, delta: int) -> void:
	if changed != currency:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if delta != 0:
		_value.modulate = GAIN_COLOR if delta > 0 else LOSS_COLOR
	_tween.tween_method(_set_shown, _shown, float(amount), 0.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_value, "modulate", Color.WHITE, 0.2)


## Pokazuje kwotę sprzed zmiany i animuje do bieżącej (np. nagroda dopisana przed
## otwarciem ekranu wyniku).
func animate_from(old_amount: int, delay := 0.0) -> void:
	_shown = float(old_amount)
	_refresh()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(delay)
	var amount := Economy.get_amount(currency)
	if amount != old_amount:
		_tween.tween_callback(func() -> void:
			_value.modulate = GAIN_COLOR if amount > old_amount else LOSS_COLOR)
	_tween.tween_method(_set_shown, _shown, float(amount), 0.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_value, "modulate", Color.WHITE, 0.2)


func _set_shown(value: float) -> void:
	_shown = value
	_refresh()


func _refresh() -> void:
	_value.text = Economy.format_amount(roundi(_shown))
