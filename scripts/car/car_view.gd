@tool
class_name CarView
extends Node2D
## Auto z boku: nadwozie + osobne, obracające się koła + cień.
##
## Punkt (0, 0) węzła to ziemia pod środkiem auta (dół opon). Grafiki i pozycje kół
## pochodzą z assets/sprites/cars/cars.json (tworzone przez tools/generate_sprites.py),
## a nazwy aut z config/cars.json.

const CARS_DIR := "res://assets/sprites/cars/"
const META_PATH := CARS_DIR + "cars.json"

@export var model_id: String = "hayate_epr":
	set(value):
		model_id = value
		_rebuild()
@export var paint_id: String = "czerwony":
	set(value):
		paint_id = value
		_rebuild()
## Prędkość liniowa auta w px/s — z niej liczony jest obrót kół.
@export var speed_px: float = 0.0
## Napędzane koła: "rear", "front" albo "all" (dla [member drive_speed_px]).
@export var driven := "rear"
## Prędkość obwodowa kół napędzanych w px/s (buksowanie, burnout); NAN = jak [member speed_px].
var drive_speed_px := NAN
## Drganie nadwozia na pracującym silniku (1 px, jak w starych grach).
@export var engine_running: bool = true

static var _meta: Dictionary = {}
static var _front_cache := {}

var _body: Sprite2D
var _wheels: Array[Sprite2D] = []
var _wheel_radius := 7.0
var _time := 0.0


static func meta() -> Dictionary:
	if _meta.is_empty():
		var res: JSON = load(META_PATH)
		_meta = res.data
	return _meta


## Nazwa auta do wyświetlenia (z config/cars.json, patrz [method CarDB.display_name]).
static func model_name(id: String) -> String:
	return CarDB.display_name(id)


static func body_texture(model: String, paint: String) -> Texture2D:
	return load("%s%s_%s.png" % [CARS_DIR, model, paint])


## Odległość przedniego zderzaka od punktu zaczepienia (px) — sylwetki mają
## różną długość w kadrze 96 px, a na torze liczy się przód auta.
static func front_offset(model: String) -> float:
	if not _front_cache.has(model):
		var img := body_texture(model, "czerwony").get_image()
		var half_w := int(meta()["body_size"][0]) >> 1
		_front_cache[model] = float(img.get_used_rect().end.x - half_w)
	return _front_cache[model]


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
	for i in _wheels.size():
		var spd := speed_px
		if not is_nan(drive_speed_px) and _is_driven(i):
			spd = drive_speed_px
		if spd != 0.0:
			var w := _wheels[i]
			w.rotation = wrapf(w.rotation + spd / _wheel_radius * delta, -PI, PI)
	if engine_running:
		# Postój: szybkie drganie; jazda: rzadsze podbicie.
		var rate := 16.0 if absf(speed_px) < 1.0 else 6.0
		_body.position.y = -1.0 if int(_time * rate) % 2 == 0 else 0.0
	else:
		_body.position.y = 0.0


## Koło 0 to tylne, 1 przednie (kolejność z cars.json).
func _is_driven(index: int) -> bool:
	match driven:
		"front":
			return index == _wheels.size() - 1
		"all":
			return true
		_:
			return index == 0


## Położenie środka koła względem punktu zaczepienia auta.
func wheel_offsets() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for w in _wheels:
		out.append(w.position)
	return out
