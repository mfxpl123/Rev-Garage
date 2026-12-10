class_name SmokeLayer
extends Node2D
## Dym spod buksujących kół: kłęby w układzie świata (zostają w miejscu, auto odjeżdża).
##
## Węzeł przesuwa się razem z „kamerą” toru ([member position] = -kamera), a kłęby
## rysujemy w pikselach świata. Klatki rosnącego kłębu: assets/sprites/fx/smoke.png.

const TEX := preload("res://assets/sprites/fx/smoke.png")
const FRAME := 16
const FRAMES := 4
const MAX_PUFFS := 90

var _puffs: Array[Dictionary] = []
var _carry := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = hash(get_path())


## Dodaje kłęby w punkcie świata; [param rate] = kłęby na sekundę.
func emit(world_pos: Vector2, rate: float, delta: float, drift_px: float = 0.0) -> void:
	_carry += rate * delta
	while _carry >= 1.0:
		_carry -= 1.0
		if _puffs.size() >= MAX_PUFFS:
			_puffs.pop_front()
		_puffs.append({
			"pos": world_pos + Vector2(_rng.randf_range(-3, 3), _rng.randf_range(-2, 1)),
			"vel": Vector2(drift_px + _rng.randf_range(-14, 8), _rng.randf_range(-16, -5)),
			"age": 0.0,
			"life": _rng.randf_range(0.55, 1.0),
		})


func clear() -> void:
	_puffs.clear()
	queue_redraw()


func _process(delta: float) -> void:
	if _puffs.is_empty():
		return
	var alive: Array[Dictionary] = []
	for p in _puffs:
		p["age"] += delta
		if p["age"] < p["life"]:
			p["pos"] += p["vel"] * delta
			p["vel"] *= 0.97
			alive.append(p)
	_puffs = alive
	queue_redraw()


func _draw() -> void:
	for p in _puffs:
		var frame := mini(FRAMES - 1, int(p["age"] / p["life"] * FRAMES))
		var pos: Vector2 = (p["pos"] - Vector2(FRAME / 2.0, FRAME / 2.0)).floor()
		draw_texture_rect_region(TEX, Rect2(pos, Vector2(FRAME, FRAME)),
			Rect2(frame * FRAME, 0, FRAME, FRAME))
