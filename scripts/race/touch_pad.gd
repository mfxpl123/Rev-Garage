class_name TouchPad
extends TextureRect
## Pedał albo łopatka na desce: dwa obrazki (puszczony / wciśnięty).
##
## Sam nie obsługuje wejścia — dotyk, mysz i klawiaturę zbiera [RaceInput]
## i ustawia [member down]. Obszar dotyku jest większy niż obrazek ([member hit_rect]).

@export var texture_up: Texture2D
@export var texture_down: Texture2D

## Obszar dotyku w układzie rodzica (ustawia deska przy rozkładzie elementów).
var hit_rect := Rect2()

var down := false:
	set(value):
		if down == value:
			return
		down = value
		texture = texture_down if down else texture_up


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch_mode = TextureRect.STRETCH_KEEP
	texture = texture_up
	if texture_up:
		size = texture_up.get_size()
