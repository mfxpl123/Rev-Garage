class_name TouchPad
extends TextureRect
## Pedał albo łopatka na desce: dwa obrazki (puszczony / wciśnięty).
##
## Sam nie obsługuje wejścia — dotyk, mysz i klawiaturę zbiera [RaceInput]
## i ustawia [member down]. Obszar dotyku jest większy niż obrazek ([member hit_rect]).
## Podpowiedź przed startem może włączyć pulsującą obwódkę wokół płyty ([member glow]).

## Kolor obwódki i liczba pulsów na sekundę.
const GLOW_COLOR := Color(1.0, 0.84, 0.25)
const GLOW_HZ := 1.2

@export var texture_up: Texture2D
@export var texture_down: Texture2D

## Obszar dotyku w układzie rodzica (ustawia deska przy rozkładzie elementów).
var hit_rect := Rect2()
## Płyta pedału w obrazku (bez ramienia u góry); pusty = cały obrazek. Ustawia deska
## z assets/hud/dash.json.
var plate_rect := Rect2()

var down := false:
	set(value):
		if down == value:
			return
		down = value
		texture = texture_down if down else texture_up

## Pulsująca obwódka wokół płyty: „naciśnij ten pedał” (podpowiedzi przed startem).
var glow := false:
	set(value):
		if glow == value:
			return
		glow = value
		if _glow_node:
			_glow_node.visible = value
			_glow_node.queue_redraw()
		set_process(value)

var _glow_node: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch_mode = TextureRect.STRETCH_KEEP
	texture = texture_up
	if texture_up:
		size = texture_up.get_size()
	# Obwódka w osobnym węźle nad obrazkiem: puls zmienia tylko jego przezroczystość.
	_glow_node = Control.new()
	_glow_node.name = "Glow"
	_glow_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow_node.visible = glow
	_glow_node.draw.connect(_draw_glow)
	add_child(_glow_node)
	set_process(glow)


func _process(_delta: float) -> void:
	_glow_node.modulate.a = glow_alpha(Time.get_ticks_msec() / 1000.0)


## Jasność obwódki w chwili [param t] (s): łagodny puls 0,3–0,9, ten sam zegar dla wszystkich
## pedałów (GAZ i HAMULEC pulsują razem).
static func glow_alpha(t: float) -> float:
	return 0.3 + 0.6 * (0.5 - 0.5 * cos(t * TAU * GLOW_HZ))


## Dwupikselowa obwódka na krawędzi płyty (w miejscu jej ciemnego obrysu i piksel na zewnątrz)
## ze ściętymi rogami i słabsza poświata piksel dalej.
func _draw_glow() -> void:
	var r := plate_rect if plate_rect.has_area() else Rect2(Vector2.ZERO, size)
	var c := GLOW_COLOR
	_ring(r, c, false)
	_ring(r.grow(1), c, true)
	_ring(r.grow(2), Color(c, 0.4), true)


## Ramka grubości 1 px; boki bez wierszy górnego i dolnego, więc nic się nie nakłada.
func _ring(r: Rect2, c: Color, cut_corners: bool) -> void:
	var cut := 1.0 if cut_corners else 0.0
	_glow_node.draw_rect(Rect2(r.position.x + cut, r.position.y, r.size.x - 2.0 * cut, 1), c)
	_glow_node.draw_rect(Rect2(r.position.x + cut, r.end.y - 1.0, r.size.x - 2.0 * cut, 1), c)
	_glow_node.draw_rect(Rect2(r.position.x, r.position.y + 1.0, 1, r.size.y - 2.0), c)
	_glow_node.draw_rect(Rect2(r.end.x - 1.0, r.position.y + 1.0, 1, r.size.y - 2.0), c)
