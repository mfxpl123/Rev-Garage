class_name TrackView
extends Control
## Widok toru drag z boku: niebo, miasto, trybuny i nawierzchnia z paralaksą,
## linie startu i mety, tablice odległości, dwa auta i dym spod kół.
##
## Świat liczymy w metrach (dystans przodu auta od linii startu), a na ekranie
## w pikselach: [constant PPM] px na metr. „Kamera” trzyma auto gracza w 30% szerokości
## ekranu. Tor leży nad deską rozdzielczą ([constant DASH_H] px od dołu).

const PPM := 9.0
const DASH_H := Dashboard.HEIGHT
const ROAD_H := 96
const STANDS_H := 100
## Ziemia pod kołami na pasach (y względem górnej krawędzi nawierzchni).
const FAR_GROUND := 44
const NEAR_GROUND := 82
const BARRIER_M := 560.0

const SKY := preload("res://assets/sprites/bg/sky.png")
const CITY_FAR := preload("res://assets/sprites/bg/city_far.png")
const STANDS := preload("res://assets/sprites/track/stands.png")
const ROAD := preload("res://assets/sprites/track/road.png")
const START_LINE := preload("res://assets/sprites/track/start_line.png")
const FINISH_LINE := preload("res://assets/sprites/track/finish_line.png")
const SIGN_META := preload("res://assets/sprites/track/sign_meta.png")
const BARRIER := preload("res://assets/sprites/track/barrier_tires.png")

var race_distance := 402.0
var cam_x := 0.0
var player_view: CarView
var rival_view: CarView

var _layers: Array[ScrollLayer] = []
var _far_decor: Node2D
var _road_decor: Node2D
var _smoke_rival: SmokeLayer
var _smoke_player: SmokeLayer
var _dist_signs := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	for d in [100, 200, 300]:
		_dist_signs[d] = load("res://assets/sprites/track/dist_%d.png" % d)
	_add_layer(SKY, DASH_H + ROAD_H + 92, 0.0)
	_add_layer(CITY_FAR, DASH_H + ROAD_H + 92, 0.04)
	_add_layer(STANDS, DASH_H + ROAD_H, 0.5)
	_far_decor = Node2D.new()
	_far_decor.draw.connect(_draw_far_decor)
	add_child(_far_decor)
	_add_layer(ROAD, DASH_H, 1.0)
	_road_decor = Node2D.new()
	_road_decor.draw.connect(_draw_road_decor)
	add_child(_road_decor)
	rival_view = CarView.new()
	add_child(rival_view)
	_smoke_rival = SmokeLayer.new()
	add_child(_smoke_rival)
	player_view = CarView.new()
	add_child(player_view)
	_smoke_player = SmokeLayer.new()
	add_child(_smoke_player)


func _add_layer(tex: Texture2D, bottom: int, factor: float) -> void:
	var l := ScrollLayer.new()
	l.texture = tex
	l.bottom_margin = bottom
	l.factor = factor
	add_child(l)
	_layers.append(l)


func setup_cars(player_model: String, player_paint: String, rival_model: String,
		rival_paint: String, player_drive: String, rival_drive: String) -> void:
	player_view.model_id = player_model
	player_view.paint_id = player_paint
	player_view.driven = _driven_name(player_drive)
	rival_view.model_id = rival_model
	rival_view.paint_id = rival_paint
	rival_view.driven = _driven_name(rival_drive)
	_smoke_player.clear()
	_smoke_rival.clear()


static func _driven_name(drive: String) -> String:
	match drive:
		"FF":
			return "front"
		"AWD":
			return "all"
		_:
			return "rear"


func road_top() -> float:
	return size.y - DASH_H - ROAD_H


## Pozycja przodu auta na ekranie (x) dla dystansu w metrach.
func screen_x(distance_m: float) -> float:
	return roundf(distance_m * PPM - cam_x)


func update_view(player: CarPhysics, rival: CarPhysics, delta: float) -> void:
	cam_x = roundf(_center_world(player_view, player) - size.x * 0.3)
	for l in _layers:
		l.scroll = cam_x * l.factor
	var top := road_top()
	_far_decor.position = Vector2(-cam_x, 0)
	_road_decor.position = Vector2(-cam_x, 0)
	_far_decor.queue_redraw()
	_road_decor.queue_redraw()
	_smoke_player.position = Vector2(-cam_x, 0)
	_smoke_rival.position = Vector2(-cam_x, 0)
	_place_car(player_view, player, top + NEAR_GROUND)
	_place_car(rival_view, rival, top + FAR_GROUND)
	_emit_smoke(_smoke_player, player_view, player, top + NEAR_GROUND, delta)
	_emit_smoke(_smoke_rival, rival_view, rival, top + FAR_GROUND, delta)


## Środek auta w pikselach świata: przód auta leży na jego dystansie.
func _center_world(view: CarView, car: CarPhysics) -> float:
	return car.distance * PPM - CarView.front_offset(view.model_id)


func _place_car(view: CarView, car: CarPhysics, ground_y: float) -> void:
	view.position = Vector2(roundf(_center_world(view, car) - cam_x), ground_y)
	view.speed_px = car.speed * PPM
	view.drive_speed_px = car.wheel_speed * PPM if (car.is_wheelspin() or car.hold) else NAN


func _emit_smoke(layer: SmokeLayer, view: CarView, car: CarPhysics, ground_y: float,
		delta: float) -> void:
	if not car.is_wheelspin():
		return
	var slip := clampf(car.slip_amount() / 8.0, 0.35, 1.0)
	var center_world := _center_world(view, car)
	var offsets := view.wheel_offsets()
	# Dym ucieka do tyłu: przy burnoucie mocniej (auto stoi), w jeździe zostaje za autem.
	var drift := -30.0 if car.hold else -car.speed * PPM * 0.15
	for i in offsets.size():
		if not view._is_driven(i):
			continue
		var wpos := Vector2(center_world + offsets[i].x - 6.0, ground_y - 3.0)
		layer.emit(wpos, 55.0 * slip, delta, drift)


func _draw_far_decor() -> void:
	var top := road_top()
	var view_l := cam_x - 64.0
	var view_r := cam_x + size.x + 64.0
	for d in _dist_signs:
		var x := float(d) * PPM - 16.0
		if x > view_l and x < view_r:
			_far_decor.draw_texture(_dist_signs[d], Vector2(x, top + 2 - 34))
	var fx := race_distance * PPM - 10.0
	if fx > view_l and fx < view_r:
		_far_decor.draw_texture(SIGN_META, Vector2(fx, top + 4 - SIGN_META.get_height()))


func _draw_road_decor() -> void:
	var top := road_top()
	var view_l := cam_x - 64.0
	var view_r := cam_x + size.x + 64.0
	if view_l < 16.0 and view_r > 0.0:
		_road_decor.draw_texture(START_LINE, Vector2(0, top + 14))
	var fx := race_distance * PPM
	if fx > view_l and fx < view_r:
		_road_decor.draw_texture(FINISH_LINE, Vector2(fx, top + 14))
	# Ściana z opon na końcu strefy hamowania.
	var bx := BARRIER_M * PPM
	if bx > view_l and bx < view_r:
		for row in 4:
			_road_decor.draw_texture(BARRIER, Vector2(bx + (row % 2) * 6, top + 6 + row * 20))
