extends Control
## Garaż: auto gracza na tle nocnego miasta, dane techniczne, lakier i wybór trybu.
##
## Strzałki przy aucie (i klawisze ← →) przełączają aktywne auto spośród posiadanych;
## każde auto ma własne części, lakier i rekord. SALON otwiera salon i wraca tutaj.
## Tryby: DRAG (wyścig 1/4 mili), ULICA (nieaktywna, „WKRÓTCE”), FABUŁA (zablokowana, z kłódką).
## Z menu otwiera go zarówno GARAŻ, jak i WYŚCIG (wtedy podświetla wybór trybu).

const MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"
const RACE_SCENE := "res://scenes/race/race.tscn"
const GARAGE_SCENE := "res://scenes/garage/garage.tscn"
const SHOP_SCENE := "res://scenes/parts_shop/parts_shop.tscn"
const DYNO_SCENE := "res://scenes/dyno/dyno.tscn"
const DEALER_SCENE := "res://scenes/dealer/dealer.tscn"
const SWATCH := preload("res://assets/ui/swatch.png")
const SWATCH_SELECTED := preload("res://assets/ui/swatch_selected.png")

var _toast_tween: Tween
var _swatches := {}

@onready var _city: CityBackground = $CityBackground
@onready var _name: Label = $Card/VBox/Head/Name
@onready var _count: Label = $Card/VBox/Head/Count
@onready var _prev: Button = $Prev
@onready var _next: Button = $Next
@onready var _stats: GridContainer = $Card/VBox/Stats
@onready var _swatch_row: HBoxContainer = $Card/VBox/Paint/Swatches
@onready var _info: Label = $Modes/Info/Label
@onready var _drag: Button = $Modes/Drag
@onready var _toast: PanelContainer = $Toast
@onready var _toast_label: Label = $Toast/Label


func _ready() -> void:
	PixelScaler.fit_screen(self, [_city])
	_drag.pressed.connect(_start_drag)
	$Modes/Story.pressed.connect(_show_toast.bind("FABUŁA jest jeszcze zablokowana."))
	$Bottom/Back.pressed.connect(_back)
	$Card/VBox/Tune/Parts.pressed.connect(_open_tuning.bind(SHOP_SCENE))
	$Card/VBox/Tune/Dyno.pressed.connect(_open_tuning.bind(DYNO_SCENE))
	$Bottom/Dealer.pressed.connect(_open_dealer)
	_prev.pressed.connect(switch_car.bind(-1))
	_next.pressed.connect(switch_car.bind(1))
	_city.resized.connect(_place_arrows)
	PixelScaler.layout_changed.connect(_place_arrows)
	_toast.modulate.a = 0.0
	_build_swatches()
	_refresh()
	if GameState.highlight_modes:
		GameState.highlight_modes = false
		_highlight_modes()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		switch_car(-1 if event.is_action_pressed("ui_left") else 1)
		get_viewport().set_input_as_handled()


## Przełącza aktywne auto na poprzednie/następne posiadane (w kolejności salonu).
func switch_car(dir: int) -> void:
	var cars := GameState.owned_cars()
	if cars.size() < 2:
		return
	AudioManager.play_ui(&"click")
	var i := cars.find(GameState.current_car_id())
	GameState.set_current_car(cars[wrapi(i + dir, 0, cars.size())])
	_refresh()
	# Nowe auto wjeżdża z boku.
	var car := _city.car
	var base_x := car.position.x
	car.position.x = base_x + 48.0 * dir
	car.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(car, "position:x", base_x, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(car, "modulate:a", 1.0, 0.12)


## Strzałki po obu stronach auta (auto w skali 2 ma 192 px szerokości), na wysokości nadwozia,
## ale w bezpiecznym obszarze (na telefonie są większe: PixelScaler.touch_min).
func _place_arrows() -> void:
	var cx := _city.position.x + floorf(_city.size.x * _city.car_x_ratio)
	var ground := _city.position.y + _city.size.y - _city.car_ground_from_bottom
	for b: Button in [_prev, _next]:
		b.size = Vector2.ZERO
	var s := _prev.get_combined_minimum_size()
	var y := minf(floorf(ground - 28.0 - s.y / 2.0), size.y - s.y - 2.0)
	var next_x := cx + 96.0 + 4.0
	# Wąski ekran: strzałka nie może wejść na przyciski SALON / MENU, więc obie idą wyżej.
	var bottom: Control = $Bottom
	if next_x + s.x > bottom.position.x and y + s.y > bottom.position.y - 2.0:
		y = bottom.position.y - s.y - 2.0
	_prev.position = Vector2(maxf(2.0, cx - 96.0 - s.x - 4.0), y)
	_next.position = Vector2(next_x, y)


func _refresh() -> void:
	var car_id := GameState.current_car_id()
	var upgrades := GameState.upgrades_of(car_id)
	var spec := CarDB.build_spec(car_id, upgrades)
	_name.text = CarView.model_name(car_id).to_upper()
	var cars := GameState.owned_cars()
	_count.text = "%d/%d" % [cars.find(car_id) + 1, cars.size()]
	_count.visible = cars.size() > 1
	_prev.visible = cars.size() > 1
	_next.visible = cars.size() > 1
	_place_arrows()
	for c in _stats.get_children():
		c.queue_free()
	var peak := CarDB.peak_torque(spec)
	_add_stat("Moc", "%d KM" % roundi(CarDB.peak_power_hp(spec)))
	_add_stat("Moment", "%d Nm" % roundi(peak.y))
	_add_stat("Masa", "%d kg" % roundi(float(spec["mass"])))
	_add_stat("Napęd", "%s, %d biegów" % [CarDB.DRIVE_NAMES.get(str(spec["drive"]), "?"),
		(spec["gears"] as Array).size()])
	_add_stat("Części", "%d/%d poziomów" % [PartsDB.total_levels(upgrades),
		PartsDB.PARTS.size() * PartsDB.MAX_LEVEL])
	var paint := GameState.current_paint_id()
	for id in _swatches:
		_swatches[id]["frame"].visible = id == paint
	var prog: Dictionary = GameState.data["progress"]
	var level := GameState.rival_level()
	var best := GameState.best_time(car_id)
	_info.text = "1/4 mili (402 m) na torze.\nRywal: poziom %d\nZa wygraną: %s\nRekord auta: %s\nWyścigi: %d, wygrane: %d" % [
		level, Economy.format_amount(RaceRewards.win_reward(level)),
		("%.3f s" % best) if best < INF else "—",
		int(prog.get("races", 0)), int(prog.get("wins", 0))]
	_city.refresh_car()


func _add_stat(label: String, value: String) -> void:
	var a := Label.new()
	a.text = label
	a.modulate = Color(0.7, 0.7, 0.8)
	_stats.add_child(a)
	var b := Label.new()
	b.text = value
	_stats.add_child(b)


func _build_swatches() -> void:
	var paints: Dictionary = CarView.meta()["paints"]
	for id in paints:
		# Próbka 24x24 na środku przycisku; na ekranie dotykowym przycisk jest większy
		# (PixelScaler.touch_min), a ramka wyboru (pod próbką) zostaje na środku.
		var b := TextureButton.new()
		b.texture_normal = SWATCH
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
		b.custom_minimum_size = Vector2(28, 28)
		b.self_modulate = Color(str(paints[id]["color"]))
		b.tooltip_text = str(paints[id]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_set_paint.bind(id))
		var frame := TextureRect.new()
		frame.texture = SWATCH_SELECTED
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.show_behind_parent = true
		frame.anchor_left = 0.5
		frame.anchor_top = 0.5
		frame.anchor_right = 0.5
		frame.anchor_bottom = 0.5
		frame.offset_left = -14
		frame.offset_top = -14
		frame.offset_right = 14
		frame.offset_bottom = 14
		b.add_child(frame)
		_swatch_row.add_child(b)
		_swatches[id] = {"frame": frame, "button": b}


func _set_paint(paint_id: String) -> void:
	AudioManager.play_ui(&"click")
	GameState.set_current_paint(paint_id)
	_refresh()


func _start_drag() -> void:
	AudioManager.play_ui(&"click")
	get_tree().change_scene_to_file(RACE_SCENE)


## Sklep części i hamownia wracają potem do garażu.
func _open_tuning(scene: String) -> void:
	AudioManager.play_ui(&"click")
	GameState.shop_back_scene = GARAGE_SCENE
	GameState.dyno_back_scene = GARAGE_SCENE
	get_tree().change_scene_to_file(scene)


func _open_dealer() -> void:
	AudioManager.play_ui(&"click")
	GameState.dealer_back_scene = GARAGE_SCENE
	get_tree().change_scene_to_file(DEALER_SCENE)


func _back() -> void:
	AudioManager.play_ui(&"click")
	get_tree().change_scene_to_file(MENU_SCENE)


## Krótkie mignięcie kolumny trybów po wejściu przyciskiem WYŚCIG.
func _highlight_modes() -> void:
	var t := create_tween()
	for i in 2:
		t.tween_property(_drag, "modulate", Color(1.6, 1.4, 0.8), 0.15)
		t.tween_property(_drag, "modulate", Color.WHITE, 0.2)


func _show_toast(text: String) -> void:
	AudioManager.play_ui(&"click")
	_toast_label.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.12)
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.3)
