extends Node
## Skalowanie "pixel perfect" bez szerokich czarnych pasów.
##
## Godot w trybie skalowania całkowitego poszerza widok tylko w jednej osi, a resztę
## ekranu zostawia czarną (np. iPhone w Safari: ok. 20% ekranu). Tutaj dobieramy
## rozmiar widoku tak, by pokrył cały ekran: skala = największa całkowita, przy której
## widok ma co najmniej 480x270, a widok = ekran / skala. Pasy mają wtedy najwyżej
## (skala - 1) pikseli urządzenia.

const BASE_SIZE := Vector2i(480, 270)


func _ready() -> void:
	get_tree().root.size_changed.connect(_update)
	_update()


func _update() -> void:
	var window := get_window()
	var screen := window.size
	if screen.x <= 0 or screen.y <= 0:
		return
	var scale := maxi(1, mini(floori(float(screen.x) / BASE_SIZE.x), floori(float(screen.y) / BASE_SIZE.y)))
	var content := Vector2i(floori(float(screen.x) / scale), floori(float(screen.y) / scale))
	content = content.max(BASE_SIZE)
	if window.content_scale_size != content:
		window.content_scale_size = content
