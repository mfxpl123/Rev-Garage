class_name TopBar
extends Control
## Górny pasek: tytuł ekranu po lewej, waluty (skrzynki, diamenty, gotówka) po prawej.
## Ikony walut 24 px i kwoty czcionką 24, żeby były czytelne na telefonie. Gdy tytuł nie mieści
## się obok walut (wąski ekran telefonu), ma czcionkę 12, a gdy i tak brakuje miejsca, znika.

## Wysokość paska (px widoku); treść ekranu zaczyna się niżej (zwykle HEIGHT + 4).
const HEIGHT := 30

@export var title: String = "":
	set(value):
		title = value
		if is_node_ready():
			_title_label.text = value
			_fit_title()

@onready var _title_label: Label = $Title


func _ready() -> void:
	_title_label.text = title
	PixelScaler.layout_changed.connect(_fit_safe_area)
	resized.connect(_fit_title)
	$Chips.minimum_size_changed.connect(_fit_title)
	_fit_safe_area()


## Pasek leży na ekranie dopasowanym do bezpiecznego obszaru ([method PixelScaler.fit_screen]):
## tło sięga krawędzi ekranu, a tytuł i waluty zostają w bezpiecznym obszarze.
func _fit_safe_area() -> void:
	PixelScaler.bleed(self)
	var e := PixelScaler.insets
	_shift($Title, e.x, e.y)
	_shift($Chips, -e.z, e.y)
	_fit_title()


## Tytuł czcionką 24, a gdy nie mieści się obok walut: 12 albo wcale.
func _fit_title() -> void:
	var e := PixelScaler.insets
	var base: Vector4 = _title_label.get_meta(&"_base_offsets", Vector4(6, 0, 0, 0))
	var room := size.x - e.x - e.z - base.x - ($Chips as Control).get_combined_minimum_size().x - 12.0
	_title_label.remove_theme_font_size_override(&"font_size")
	_title_label.visible = title != ""
	if _title_label.get_minimum_size().x > room:
		_title_label.add_theme_font_size_override(&"font_size", 12)
		_title_label.visible = title != "" and _title_label.get_minimum_size().x <= room


func _shift(c: Control, dx: float, dy: float) -> void:
	if not c.has_meta(&"_base_offsets"):
		c.set_meta(&"_base_offsets", Vector4(c.offset_left, c.offset_top, c.offset_right, c.offset_bottom))
	var o: Vector4 = c.get_meta(&"_base_offsets")
	c.offset_left = o.x + dx
	c.offset_top = o.y + dy
	c.offset_right = o.z + dx
	c.offset_bottom = o.w + dy
