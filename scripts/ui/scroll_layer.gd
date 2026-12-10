@tool
class_name ScrollLayer
extends Node2D
## Pozioma warstwa tła kafelkowana bez końca (paralaksa).
##
## Rysuje teksturę tyle razy, ile trzeba do pokrycia szerokości kontrolki-rodzica (tła
## sięgają krawędzi ekranu), dlatego działa przy dowolnych proporcjach ekranu telefonu.
## Pozycja pionowa liczona jest od dołu rodzica ([member bottom_margin]). Bez rodzica-kontrolki
## liczy się widok. Przesunięcie zaokrąglamy do pełnych pikseli.

@export var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()
## Odległość dolnej krawędzi warstwy od dołu rodzica (px).
@export var bottom_margin: int = 0:
	set(value):
		bottom_margin = value
		queue_redraw()
## Mnożnik prędkości przewijania względem [member CityBackground.drive_speed] / kamery.
@export var factor: float = 1.0

## Bieżące przesunięcie w px (rośnie = obraz jedzie w lewo).
var scroll: float = 0.0:
	set(value):
		scroll = value
		queue_redraw()


func _ready() -> void:
	var parent := get_parent() as Control
	if parent:
		parent.resized.connect(queue_redraw)
	else:
		get_viewport().size_changed.connect(queue_redraw)


func _draw() -> void:
	if texture == null:
		return
	var parent := get_parent() as Control
	var view := parent.size if parent else get_viewport_rect().size
	var w := texture.get_width()
	var y := view.y - bottom_margin - texture.get_height()
	var x := -fposmod(floorf(scroll), float(w))
	while x < view.x:
		draw_texture(texture, Vector2(x, y))
		x += w
