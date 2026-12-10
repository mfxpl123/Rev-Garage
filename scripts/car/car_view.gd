@tool
class_name CarView
extends Node2D
## Auto z boku: nadwozie + osobne, obracające się koła + cień.
##
## Punkt (0, 0) węzła to ziemia pod środkiem auta (dół opon). Grafiki i pozycje kół
## pochodzą z assets/sprites/cars/cars.json (tworzone przez tools/generate_sprites.py).

const CARS_DIR := "res://assets/sprites/cars/"
const META_PATH := CARS_DIR + "cars.json"

@export var model_id: String = "mirai_kei":
	set(value):
		model_id = value
		_rebuild()
@export var paint_id: String = "czerwony":
	set(value):
		paint_id = value
		_rebuild()
## Prędkość liniowa auta w px/s — z niej liczony jest obrót kół.
@export var speed_px: float = 0.0
## Drganie nadwozia na pracującym silniku (1 px, jak w starych grach).
@export var engine_running: bool = true

static var _meta: Dictionary = {}

var _body: Sprite2D
var _wheels: Array[Sprite2D] = []
var _wheel_radius := 7.0
var _time := 0.0


static func meta() -> Dictionary:
	if _meta.is_empty():
		var res: JSON = load(META_PATH)
		_meta = res.data
	return _meta


static func model_name(id: String) -> String:
	return str(meta()["models"][id]["name"])


static func body_texture(model: String, paint: String) -> Texture2D:
	return load("%s%s_%s.png" % [CARS_DIR, model, paint])


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		child.queue_free()
	_wheels.clear()
	var models: Dictionary = meta()["models"]
	if not models.has(model_id):
		push_warning("Nieznany model auta: %s" % model_id)
		return
	var m: Dictionary = models[model_id]
	var size: Array = meta()["body_size"]
	var half_w := int(size[0]) >> 1
	var h := int(size[1])

	var shadow := Sprite2D.new()
	shadow.texture = load(CARS_DIR + "car_shadow.png")
	shadow.centered = false
	shadow.offset = Vector2(-half_w, -3)
	add_child(shadow)

	_body = Sprite2D.new()
	_body.texture = body_texture(model_id, paint_id)
	_body.centered = false
	_body.offset = Vector2(-half_w, -h)
	add_child(_body)

	# Koła mają parzyste wymiary, więc wyśrodkowany sprite obraca się dokładnie
	# wokół rogu piksela — bez rozmycia przy przyciąganiu do siatki pikseli.
	var wheel_tex: Texture2D = load(CARS_DIR + str(m["wheel"]) + ".png")
	_wheel_radius = float(m["wheel_size"]) / 2.0
	for w in m["wheels"]:
		var s := Sprite2D.new()
		s.texture = wheel_tex
		s.position = Vector2(int(w[0]) - half_w, int(w[1]) - h)
		add_child(s)
		_wheels.append(s)


func _process(delta: float) -> void:
	if _body == null:
		return
	_time += delta
	if speed_px != 0.0:
		var spin := speed_px / _wheel_radius * delta
		for w in _wheels:
			w.rotation = wrapf(w.rotation + spin, -PI, PI)
	if engine_running:
		# Postój: szybkie drganie; jazda: rzadsze podbicie.
		var rate := 16.0 if absf(speed_px) < 1.0 else 6.0
		_body.position.y = -1.0 if int(_time * rate) % 2 == 0 else 0.0
	else:
		_body.position.y = 0.0
