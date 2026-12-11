class_name CityBackground
extends Control
## Nocne miasto z paralaksą i (opcjonalnie) autem gracza na ulicy.
## Używane w menu głównym i w garażu.

## Prędkość "jazdy" w px/s (0 = postój). Warstwy przesuwają się z własnym mnożnikiem.
@export var drive_speed: float = 0.0
@export var show_car := true
## Model auta na ulicy; pusty = aktualne auto gracza. Lakier zawsze z zapisu gracza.
@export var car_model := ""
## Pozioma pozycja auta jako ułamek szerokości ekranu.
@export_range(0.0, 1.0) var car_x_ratio := 0.3
## Odległość ziemi pod autem od dołu ekranu (px).
@export var car_ground_from_bottom := 22
## Powiększenie auta (całkowite, np. 2 w garażu — auto „bliżej kamery”).
@export_range(1, 3) var car_scale := 1
## Pozioma pozycja środka księżyca jako ułamek szerokości ekranu.
@export_range(0.0, 1.0) var moon_x_ratio := 0.63
## Środek auta w px tła (zamiast [member car_x_ratio]); ujemny = według ułamka. Układ kompaktowy
## ekranu ustawia auto pod swoją lewą kolumną.
var car_center_x := -1.0
## Lewy górny róg księżyca w px tła (zamiast [member moon_x_ratio]); ujemny = domyślnie.
var moon_position := Vector2(-1, -1)

@onready var car: CarView = $Car
@onready var _moon: Sprite2D = $Moon
@onready var _layers: Array[ScrollLayer] = [$Sky, $Far, $Mid, $Near, $Street]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	_layout()
	if not Engine.is_editor_hint():
		car.model_id = car_model if car_model != "" else GameState.current_car_id()
		car.paint_id = GameState.current_paint_id()


func _process(delta: float) -> void:
	if drive_speed != 0.0:
		for layer in _layers:
			layer.scroll += drive_speed * layer.factor * delta
	car.speed_px = drive_speed


func _layout() -> void:
	car.visible = show_car
	car.scale = Vector2(car_scale, car_scale)
	var cx := car_center_x if car_center_x >= 0.0 else size.x * car_x_ratio
	car.position = Vector2(floorf(cx), size.y - car_ground_from_bottom)
	_moon.position = Vector2(floorf(size.x * moon_x_ratio) - 17.0, floorf(maxf(24.0, size.y - 240.0)))
	if moon_position.x >= 0.0:
		_moon.position = moon_position.floor()


## Przelicza położenie auta i księżyca po zmianie ustawień (np. układ kompaktowy ekranu).
func relayout() -> void:
	if is_node_ready():
		_layout()


## Odświeża auto po zmianie modelu albo lakieru w zapisie gracza.
func refresh_car() -> void:
	car.model_id = car_model if car_model != "" else GameState.current_car_id()
	car.paint_id = GameState.current_paint_id()
