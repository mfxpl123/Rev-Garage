extends Control
## Hamownia: auto na rolkach, animowany pomiar mocy i momentu, porównanie z poprzednim pomiarem.
##
## Poprzedni pomiar to ulepszenia auta zapisane w garage.dyno przy ostatnim pomiarze
## (brak = auto seryjne). Jeśli coś się zmieniło, stara krzywa jest przerywana, nowa ciągła,
## a po pomiarze widać przyrost („+18 KM”, „+21 Nm”) i zmianę szacowanego czasu 1/4 mili.
## Po pełnym pomiarze bieżące ulepszenia stają się „poprzednim pomiarem”.
## Otwiera ją sklep części (po każdym zakupie) i garaż; WRÓĆ prowadzi tam, skąd przyszedł gracz.
##
## Układ kompaktowy (telefon, tablet: [CompactLayout]): wykres nad autem po lewej, wynik
## i przyciski w kolumnie po prawej; wiersze tabeli według ważności (moc, moment, 1/4 mili…),
## ile się zmieści; wentylator tylko, gdy jest na niego miejsce.

const MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"
const ROLLER := [preload("res://assets/sprites/dyno/roller_0.png"), preload("res://assets/sprites/dyno/roller_1.png")]
const SWEEP_START := 1500.0
const SWEEP_TIME := 3.2
const GOOD := Color(0.55, 1.0, 0.55)
const BAD := Color(1.0, 0.55, 0.5)
const DIM := Color(0.7, 0.7, 0.8)
const CAR_SCALE := 2.0
## Kolejność wierszy tabeli w układzie kompaktowym (od najważniejszego; "" = dopisek „szacunek”).
const COMPACT_ROWS := ["Moc", "Moment", "1/4 mili", "Masa", "Odcięcie", "Przyczep.", ""]

var _car := ""
var _upgrades := {}
var _spec := {}
var _old_spec := {}
var _changed := false
var _running := false
var _sweep := 0.0
var _rollers: Array[Sprite2D] = []
var _roller_phase := 0.0
var _tween: Tween
var _compact := false
var _col: VBoxContainer
## Wiersze tabeli: nazwa → [etykieta, wartość, różnica].
var _stat_rows := {}

@onready var _chart: DynoChart = $ChartPanel/VBox/Chart
@onready var _readout: Label = $ChartPanel/VBox/Head/Readout
@onready var _legend: Label = $ChartPanel/VBox/Legend
@onready var _power_delta: Label = $Info/VBox/Deltas/Power
@onready var _torque_delta: Label = $Info/VBox/Deltas/Torque
@onready var _status: Label = $Info/VBox/Status
@onready var _stats: GridContainer = $Info/VBox/Stats
@onready var _again: Button = $Bottom/Again
@onready var _stage: Node2D = $Stage
@onready var _car_view: CarView = $Stage/Car
@onready var _fan: Sprite2D = $Stage/Fan
@onready var _blades: Sprite2D = $Stage/Fan/Blades
@onready var _back_btn: Button = $Bottom/Back
@onready var _chart_panel: PanelContainer = $ChartPanel
@onready var _info: PanelContainer = $Info


func _ready() -> void:
	PixelScaler.fit_screen(self, [$Wall, $Floor])
	_car = GameState.current_car_id()
	_upgrades = GameState.upgrades_of(_car)
	_spec = CarDB.build_spec(_car, _upgrades)
	var old_upgrades := GameState.dyno_snapshot(_car)
	_changed = false
	for part in PartsDB.PARTS:
		if PartsDB.level_of(old_upgrades, part) != PartsDB.level_of(_upgrades, part):
			_changed = true
	_old_spec = CarDB.build_spec(_car, old_upgrades) if _changed else {}
	$TopBar.title = "HAMOWNIA: %s" % CarView.model_name(_car).to_upper()
	_car_view.model_id = _car
	_car_view.paint_id = GameState.current_paint_id()
	_car_view.driven = CarDB.driven_wheels(_spec)
	_build_rollers()
	_chart.setup(_spec, _old_spec)
	_again.pressed.connect(_on_again)
	_back_btn.pressed.connect(_back)
	_col = VBoxContainer.new()
	_col.name = "Column"
	_col.visible = false
	add_child(_col)
	move_child(_col, $TopBar.get_index())
	resized.connect(_layout)
	_compact = CompactLayout.is_compact(size)
	_fill_stats(false)
	_layout()
	_start_run()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()
	elif _running and event is InputEventScreenTouch and event.pressed:
		# Dotknięcie w trakcie pomiaru: od razu wynik.
		_finish_run()
		get_viewport().set_input_as_handled()


# --- Scena: auto na rolkach --------------------------------------------------------

func _build_rollers() -> void:
	var meta: Dictionary = CarView.meta()
	var m: Dictionary = meta["models"][_car]
	var half_w := int(meta["body_size"][0]) >> 1
	for w in m["wheels"]:
		var s := Sprite2D.new()
		s.texture = ROLLER[0]
		s.scale = Vector2(CAR_SCALE, CAR_SCALE)
		s.position = Vector2((int(w[0]) - half_w) * CAR_SCALE, 0)
		$Stage/Rollers.add_child(s)
		_rollers.append(s)


## Auto stoi na rolkach nad podłogą (środek w [param center_x], domyślnie przy lewej krawędzi);
## wentylator przed maską.
func _layout_stage(center_x := -1.0) -> void:
	var ground := size.y - _floor_h() + 3.0
	# Podłoga sięga pod wcięcie ekranu (PixelScaler.bleed), więc zmienia się jej zapamiętany bok.
	var floor_rect: Control = $Floor
	var o: Vector4 = floor_rect.get_meta(&"_safe_offsets", Vector4(floor_rect.offset_left,
		floor_rect.offset_top, floor_rect.offset_right, floor_rect.offset_bottom))
	o.y = -_floor_h()
	floor_rect.set_meta(&"_safe_offsets", o)
	PixelScaler.bleed(floor_rect)
	var half := float(CarView.meta()["body_size"][0]) * 0.5 * CAR_SCALE
	_stage.position = Vector2(roundf(center_x if center_x >= 0.0 else 8.0 + half), roundf(ground))
	_car_view.position = Vector2(0, -1)
	$Stage/Rollers.position = Vector2(0, 4)
	_fan.position = Vector2(roundf(half + 6.0), -44.0)


## Wysokość podłogi: na niskim ekranie (telefon) niższa, żeby nad autem zmieścił się wykres.
func _floor_h() -> float:
	return 13.0 if _compact and size.y < 240.0 else 24.0


func _legend_text() -> String:
	if not _changed:
		return "krzywe mocy (KM) i momentu (Nm)"
	return "ciągła: teraz, kreski: wcześniej" if _compact \
		else "ciągła: teraz   przerywana: poprzedni pomiar"


## Układ ze sceny (komputer) albo kompaktowy (telefon, tablet).
func _layout() -> void:
	if not is_node_ready():
		return
	_compact = CompactLayout.is_compact(size)
	var title: Label = $ChartPanel/VBox/Head/Title
	var info_title: Label = $Info/VBox/Title
	var kept: Array = [_chart_panel, _info, $Bottom, _again, _back_btn, title, info_title, _legend,
		_status, _readout, $ChartPanel/VBox/Head]
	if not _compact:
		CompactLayout.move_back([_again, _back_btn])
		for c: Control in kept:
			CompactLayout.restore(c)
		_col.visible = false
		for row: Array in _stat_rows.values():
			for l: Control in row:
				l.visible = true
		_fan.visible = true
		_legend.clip_text = false
		_legend.text = _legend_text()
		_readout.clip_text = false
		_layout_stage()
		return
	var top := float(CompactLayout.TOP)
	var bottom := size.y - 2.0
	# Kolumna po prawej: wynik pomiaru, pod nim POMIAR i WRÓĆ jeden nad drugim.
	CompactLayout.show_if($Bottom, false)
	for b: Button in [_again, _back_btn]:
		CompactLayout.move(b, _col)
		CompactLayout.keep(b)
		b.size_flags_horizontal = Control.SIZE_FILL
	_col.visible = true
	var col_h := CompactLayout.fill_column(_col, [_again, _back_btn], clampf(size.y * 0.38, 62.0, 88.0))
	CompactLayout.show_if(info_title, false)
	CompactLayout.wrap_width(_status, 100.0)
	for row: Array in _stat_rows.values():
		for l: Control in row:
			l.visible = true
	var col_w := clampf(maxf(floorf(size.x * 0.4), CompactLayout.min_width([_info, _col])), 150.0, 200.0)
	var left_w := size.x - col_w - 4.0
	CompactLayout.wrap_width(_status, col_w - 12.0)
	# Wiersze tabeli od najważniejszego, ile się zmieści nad przyciskami.
	var info_h := bottom - col_h - 3.0 - top
	for row: Array in _stat_rows.values():
		for l: Control in row:
			l.visible = false
	for key: String in COMPACT_ROWS:
		if not _stat_rows.has(key):
			continue
		for l: Control in _stat_rows[key]:
			l.visible = true
		if _info.get_combined_minimum_size().y > info_h:
			for l: Control in _stat_rows[key]:
				l.visible = false
			break
	# Auto na rolkach na środku lewej części (z wentylatorem, gdy się mieści), wykres nad nim.
	var half := float(CarView.meta()["body_size"][0]) * 0.5 * CAR_SCALE
	var fan_w := float(_fan.texture.get_width())
	_fan.visible = left_w >= 2.0 * half + 6.0 + fan_w + 16.0
	var group := 2.0 * half + (6.0 + fan_w if _fan.visible else 0.0)
	_layout_stage(roundf((left_w - group) * 0.5) + half)
	var car_top := size.y - _floor_h() + 3.0 - 1.0 - float(CarView.meta()["body_size"][1]) * CAR_SCALE
	CompactLayout.show_if(title, false)
	_readout.clip_text = true
	CompactLayout.keep(_readout)
	_readout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_legend.clip_text = true
	_legend.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_legend.text = _legend_text()
	# Odczyt nad wykresem i legenda pod nim tylko, gdy wykres zostaje wysoki na 46 px (opisy osi
	# co działkę bez nakładania; bez odczytu obroty w trakcie pomiaru pokazuje panel wyniku).
	var chart_h := car_top - 2.0 - top
	var plot := chart_h - 8.0 - float(DynoChart.PAD_TOP + DynoChart.PAD_BOTTOM)
	var head: Control = $ChartPanel/VBox/Head
	CompactLayout.show_if(head, plot - 12.0 >= 46.0)
	CompactLayout.show_if(_legend, plot - 24.0 >= 46.0)
	CompactLayout.place(_chart_panel, Rect2(0, top, left_w, chart_h))
	CompactLayout.place(_info, Rect2(size.x - col_w, top, col_w, info_h))
	CompactLayout.place(_col, Rect2(size.x - col_w, bottom - col_h, col_w, col_h))


func _process(delta: float) -> void:
	var rpm := _current_rpm()
	if _running:
		_sweep += delta / SWEEP_TIME
		_chart.sweep_rpm = rpm
		_update_readout(rpm)
		AudioManager.set_engine_rpm(rpm, 1.0)
		if _sweep >= 1.0:
			_finish_run()
	# Koła i rolki kręcą się z obrotami silnika (na biegu bezpośrednim).
	var spin := rpm / 60.0 * 14.0 if _running else 0.0
	_car_view.speed_px = spin
	_roller_phase += spin * delta * 0.15
	for r in _rollers:
		r.texture = ROLLER[int(_roller_phase) % 2]
	_blades.rotation = wrapf(_blades.rotation + delta * (18.0 if _running else 3.0), -PI, PI)


func _current_rpm() -> float:
	var top := float(_spec["limiter_rpm"])
	return lerpf(SWEEP_START, top, clampf(_sweep, 0.0, 1.0))


# --- Pomiar --------------------------------------------------------------------------

func _start_run() -> void:
	_running = true
	_sweep = 0.0
	_again.text = "POMIŃ"
	_status.text = "Pomiar w toku…" if _compact else "Pomiar w toku… (dotknij, aby pominąć)"
	_power_delta.modulate.a = 0.0
	_torque_delta.modulate.a = 0.0
	_car_view.engine_running = true
	AudioManager.engine_start()


func _finish_run() -> void:
	if not _running:
		return
	_running = false
	_sweep = 1.0
	_chart.sweep_rpm = INF
	_again.text = "POMIAR"
	AudioManager.set_engine_rpm(float(_spec["idle_rpm"]), 0.0)
	var now := CarDB.summary(_spec)
	_readout.text = "%d KM przy %s obr./min" % [roundi(now["hp"]), _fmt_rpm(_peak_power_rpm(_spec))]
	_show_result()
	_fill_stats(true)
	_layout()
	GameState.set_dyno_snapshot(_car, _upgrades)
	AudioManager.play_ui(&"click")


func _on_again() -> void:
	AudioManager.play_ui(&"click")
	if _running:
		_finish_run()
	else:
		# Kolejny pomiar porównuje już z tym, co właśnie zmierzono.
		_changed = false
		_old_spec = {}
		_chart.setup(_spec, _old_spec)
		_legend.text = _legend_text()
		_fill_stats(false)
		_start_run()
		_layout()


func _show_result() -> void:
	if not _changed:
		_status.text = "Bez zmian od ostatniego pomiaru." if GameState.dyno_snapshot(_car).size() > 0 \
			or PartsDB.total_levels(_upgrades) > 0 else "Auto seryjne. Kup części, a hamownia pokaże przyrost."
		_power_delta.text = "%d KM" % roundi(CarDB.peak_power_hp(_spec))
		_torque_delta.text = "%d Nm" % roundi(CarDB.peak_torque(_spec).y)
	else:
		var dhp := roundi(CarDB.peak_power_hp(_spec)) - roundi(CarDB.peak_power_hp(_old_spec))
		var dnm := roundi(CarDB.peak_torque(_spec).y) - roundi(CarDB.peak_torque(_old_spec).y)
		_power_delta.text = _signed(dhp) + " KM"
		_torque_delta.text = _signed(dnm) + " Nm"
		_status.text = "Od poprzedniego pomiaru:"
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	for l: Label in [_power_delta, _torque_delta]:
		l.pivot_offset = l.size * 0.5
		l.scale = Vector2(1.6, 1.6)
		_tween.tween_property(l, "modulate:a", 1.0, 0.15)
		_tween.tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_readout(rpm: float) -> void:
	var t := CarDB.torque_at(_spec, rpm)
	_readout.text = "%s obr./min  %d KM  %d Nm" % [_fmt_rpm(rpm), roundi(t * rpm / 9549.0 * 1.3596), roundi(t)]
	if not _readout.is_visible_in_tree():
		_status.text = "Pomiar: %s obr./min" % _fmt_rpm(rpm)


## Tabela: moc, moment, odcięcie, masa, przyczepność, czas 1/4 mili (z różnicami po pomiarze).
func _fill_stats(with_delta: bool) -> void:
	for c in _stats.get_children():
		_stats.remove_child(c)
		c.queue_free()
	_stat_rows.clear()
	var now := CarDB.summary(_spec)
	var old := CarDB.summary(_old_spec) if (with_delta and _changed) else now
	_row("Moc", "%d KM" % roundi(now["hp"]), roundi(now["hp"]) - roundi(old["hp"]), "%+d", false)
	_row("Moment", "%d Nm" % roundi(now["torque"]), roundi(now["torque"]) - roundi(old["torque"]), "%+d", false)
	_row("Odcięcie", _fmt_rpm(now["limiter"]), roundi(now["limiter"] - old["limiter"]), "%+d", false)
	_row("Masa", "%d kg" % roundi(now["mass"]), roundi(now["mass"]) - roundi(old["mass"]), "%+d", true)
	_row("Przyczep.", ("%.2f" % now["grip"]).replace(".", ","), snappedf(now["grip"] - old["grip"], 0.01),
		"%+.2f", false)
	_row("1/4 mili", ("%.2f s" % now["quarter"]).replace(".", ","),
		snappedf(now["quarter"] - old["quarter"], 0.01), "%+.2f", true)
	var foot := Label.new()
	foot.text = "(szacunek)"
	foot.modulate = DIM
	var row: Array = [Control.new(), foot, Control.new()]
	for c: Control in row:
		_stats.add_child(c)
	_stat_rows[""] = row


func _row(label: String, value: String, delta: float, fmt: String, lower_better: bool) -> void:
	var a := Label.new()
	a.text = label
	a.modulate = DIM
	_stats.add_child(a)
	var b := Label.new()
	b.text = value
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats.add_child(b)
	var c := Label.new()
	if absf(delta) >= 0.001:
		c.text = (fmt % delta).replace(".", ",").replace("-", "−")
		var better := delta < 0.0 if lower_better else delta > 0.0
		c.modulate = GOOD if better else BAD
	_stats.add_child(c)
	_stat_rows[label] = [a, b, c]


static func _signed(v: int) -> String:
	if v > 0:
		return "+%d" % v
	if v < 0:
		return "−%d" % -v
	return "±0"


static func _fmt_rpm(rpm: float) -> String:
	var r := roundi(rpm / 10.0) * 10
	return "%d %03d" % [r / 1000, r % 1000] if r >= 1000 else str(r)


static func _peak_power_rpm(spec: Dictionary) -> float:
	var best := 0.0
	var best_rpm := 0.0
	var rpm := 1000.0
	while rpm <= float(spec["limiter_rpm"]):
		var p := CarDB.torque_at(spec, rpm) * rpm
		if p > best:
			best = p
			best_rpm = rpm
		rpm += 100.0
	return best_rpm


# --- Nawigacja -----------------------------------------------------------------------

func _back() -> void:
	AudioManager.play_ui(&"click")
	if _running:
		_finish_run()
	AudioManager.engine_stop()
	var target := GameState.dyno_back_scene
	GameState.dyno_back_scene = ""
	get_tree().change_scene_to_file(target if target != "" else MENU_SCENE)
