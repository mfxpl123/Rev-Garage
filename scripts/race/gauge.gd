class_name Gauge
extends Control
## Analogowy zegar deski: tarcza, kolorowe strefy (czerwone pole, okno startu) i wskazówka.
##
## Tarcza i wskazówka pochodzą z generatora (assets/hud, układ w hud/dash.json), a strefy
## rysujemy tutaj, bo zależą od auta. Strefa leży w pierścieniu [member zone_radius] i nie
## zakrywa jasnych kresek ani cyfr tarczy. Skala zegarów deski: zero na 180° (z lewej),
## maksimum na 0° (z prawej), łukiem przez górę ([member angle_min], [member angle_span]).

@export var dial: Texture2D:
	set(value):
		dial = value
		if is_node_ready():
			_build()
@export var needle: Texture2D
@export var hub: Texture2D
@export var needle_pivot := Vector2(2, 28)
@export var max_value := 10000.0
## Kąt zera skali i rozpiętość skali w stopniach (zgodnie z ruchem wskazówek zegara).
@export var angle_min := 180.0
@export var angle_span := 180.0
## Wewnętrzny i zewnętrzny promień pierścienia stref (px).
@export var zone_radius := Vector2(27, 30)
## Oś wskazówki i środek skali na tarczy (px); ujemne = środek obrazka. Tarcze deski mają
## płaski dół, więc oś leży wyżej niż środek obrazka.
@export var center := Vector2(-1, -1)

## Wartość wskazywana (np. obroty albo km/h).
var value := 0.0:
	set(v):
		value = v
		_update_needle()

var _zones: Array = []
var _dial_rect: TextureRect
var _zone_rect: TextureRect
var _needle: Sprite2D
var _hub: Sprite2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func _build() -> void:
	for c in get_children():
		if c != _dial_rect and c != _zone_rect and c != _needle and c != _hub:
			continue
		c.queue_free()
	if dial == null:
		return
	custom_minimum_size = dial.get_size()
	size = dial.get_size()
	_dial_rect = TextureRect.new()
	_dial_rect.texture = dial
	_dial_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dial_rect)
	move_child(_dial_rect, 0)
	_zone_rect = TextureRect.new()
	_zone_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_zone_rect)
	move_child(_zone_rect, 1)
	_needle = Sprite2D.new()
	_needle.texture = needle
	_needle.centered = false
	_needle.offset = -needle_pivot
	_needle.position = _center()
	add_child(_needle)
	move_child(_needle, 2)
	_hub = null
	if hub:
		_hub = Sprite2D.new()
		_hub.texture = hub
		_hub.position = _needle.position
		add_child(_hub)
		move_child(_hub, 3)
	_redraw_zones()
	_update_needle()


func _center() -> Vector2:
	if center.x >= 0.0 and center.y >= 0.0:
		return center
	return (dial.get_size() / 2.0).floor() if dial else Vector2.ZERO


## Strefy: tablica [od, do, kolor] w jednostkach wartości zegara.
func set_zones(zones: Array) -> void:
	if zones == _zones:
		return
	_zones = zones.duplicate(true)
	if is_node_ready():
		_redraw_zones()


## Kąt wskazówki (stopnie, matematycznie: 0 = w prawo, 90 = w górę) dla wartości.
func angle_for(v: float) -> float:
	var frac := clampf(v / max_value, 0.0, 1.03)
	return angle_min - angle_span * frac


func _update_needle() -> void:
	if _needle == null:
		return
	_needle.rotation = deg_to_rad(90.0 - angle_for(value))


func _redraw_zones() -> void:
	if _zone_rect == null or dial == null:
		return
	if _zones.is_empty() or zone_radius.y <= 0.0:
		_zone_rect.texture = null
		return
	var src := dial.get_image()
	if src.is_compressed():
		src.decompress()
	var w := src.get_width()
	var h := src.get_height()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var c := _center()
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5) - c
			var d := p.length()
			if d < zone_radius.x or d > zone_radius.y:
				continue
			var under := src.get_pixel(x, y)
			if under.get_luminance() > 0.45:
				continue  # kreski i cyfry tarczy zostają widoczne
			var ang := rad_to_deg(atan2(-p.y, p.x))
			while ang > angle_min:
				ang -= 360.0
			while ang <= angle_min - 360.0:
				ang += 360.0
			var frac := (angle_min - ang) / angle_span
			if frac < 0.0 or frac > 1.0:
				continue
			var v := frac * max_value
			for z in _zones:
				if v >= float(z[0]) and v <= float(z[1]):
					img.set_pixel(x, y, z[2])
	_zone_rect.texture = ImageTexture.create_from_image(img)
