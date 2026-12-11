extends Control
## Salon: cztery fikcyjne auta w kolejności osiągów, z cenami, danymi i podglądem lakieru.
##
## Lista aut po prawej (cena, „W GARAŻU” albo „AKTYWNE”), wybrane auto stoi na ulicy
## w skali 2, a karta po lewej pokazuje opis, moc, moment, masę, napęd i szacowany czas
## 1/4 mili seryjnie i po pełnym tuningu (posiadane auto: z obecnymi częściami).
## Zakup i sprzedaż wymagają potwierdzenia. Kupione auto od razu staje się aktywne;
## sprzedaż daje połowę ceny auta i połowę wartości części, ostatniego auta nie da się sprzedać.
##
## Układ kompaktowy (telefon, tablet: [CompactLayout]): zamiast listy aut strzałki „‹ 1/3 ›”
## w karcie, dane w kilku wierszach (tyle, ile mieści się nad autem), a cena, KUP / WYBIERZ,
## SPRZEDAJ i WRÓĆ w prawej kolumnie.

const MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"
const SWATCH := preload("res://assets/ui/swatch.png")
const SWATCH_SELECTED := preload("res://assets/ui/swatch_selected.png")
const GOOD := Color(0.55, 1.0, 0.55)
const DIM := Color(0.7, 0.7, 0.8)
const GOLD := Color(1.0, 0.84, 0.25)
const BAD := Color(1.0, 0.55, 0.5)

var _selected := ""
## Lakier oglądany w salonie dla auta, którego gracz jeszcze nie ma.
var _preview_paint := {}
var _rows := {}
var _swatches := {}
var _group := ButtonGroup.new()
## Szacowane czasy 1/4 mili {klucz: s}, liczone w tle (jedna symulacja na klatkę).
var _times := {}
var _timing := false
var _toast_tween: Tween
var _compact := false
## Węzły układu kompaktowego (tworzone w _ready, ukryte na komputerze).
var _col: VBoxContainer
var _pager: HBoxContainer
var _pager_count: Label
var _pager_tag: Label
var _lines: Array[Label] = []

@onready var _city: CityBackground = $CityBackground
@onready var _name: Label = $Card/VBox/Name
@onready var _desc: Label = $Card/VBox/Desc
@onready var _stats: GridContainer = $Card/VBox/Stats
@onready var _swatch_row: HBoxContainer = $Card/VBox/Paint/Swatches
@onready var _cars_box: VBoxContainer = $Side/Cars
@onready var _status: Label = $Side/StatusPanel/Status
@onready var _action: Button = $Side/Action
@onready var _sell: Button = $Bottom/Sell
@onready var _toast: PanelContainer = $Toast
@onready var _toast_label: Label = $Toast/Label
@onready var _status_panel: Control = $Side/StatusPanel
@onready var _back_btn: Button = $Bottom/Back
@onready var _desktop_only: Array[Control] = [$Side, $Bottom, $Card/VBox/Desc, $Card/VBox/Stats,
	$Card/VBox/Paint/Label]


func _ready() -> void:
	PixelScaler.fit_screen(self, [_city])
	_toast.modulate.a = 0.0
	_action.pressed.connect(_on_action)
	_sell.pressed.connect(_on_sell)
	$Bottom/Back.pressed.connect(_back)
	Economy.currency_changed.connect(func(_c: StringName, _a: int, _d: int) -> void: _refresh())
	for car in CarDB.ORDER:
		_rows[car] = _make_row(car)
	_build_swatches()
	_build_compact()
	resized.connect(_layout)
	# Na start: pierwsze auto, którego gracz jeszcze nie ma (albo aktywne).
	var start := GameState.current_car_id()
	for car in CarDB.ORDER:
		if not GameState.owns(car):
			start = car
			break
	_select(start)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()


func _make_row(car: String) -> Dictionary:
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = _group
	b.focus_mode = Control.FOCUS_NONE
	b.theme_type_variation = &"SmallButton"
	b.custom_minimum_size = Vector2(0, 24)
	b.pressed.connect(_on_row_pressed.bind(car))
	_cars_box.add_child(b)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -8
	h.offset_bottom = -2
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var name := Label.new()
	name.text = CarView.model_name(car).to_upper()
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(name)
	var tag := Label.new()
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(tag)
	return {"button": b, "name": name, "tag": tag}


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
		_swatches[id] = frame


## Węzły układu kompaktowego: kolumna (cena, akcja, sprzedaż, powrót), rząd strzałek w karcie
## i wiersze danych.
func _build_compact() -> void:
	_col = VBoxContainer.new()
	_col.name = "Column"
	_col.visible = false
	add_child(_col)
	move_child(_col, $TopBar.get_index())
	var box: VBoxContainer = $Card/VBox
	_pager = HBoxContainer.new()
	_pager.name = "Pager"
	_pager.visible = false
	_pager.add_theme_constant_override(&"separation", 2)
	box.add_child(_pager)
	box.move_child(_pager, 1)
	for i in 2:
		var b := Button.new()
		b.name = "Prev" if i == 0 else "Next"
		b.icon = preload("res://assets/ui/icon_prev.png") if i == 0 else preload("res://assets/ui/icon_next.png")
		b.tooltip_text = "Poprzednie auto" if i == 0 else "Następne auto"
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_step.bind(-1 if i == 0 else 1))
		_pager.add_child(b)
		CompactLayout.tight(b)
		if i == 0:
			_pager_count = Label.new()
			_pager_count.modulate = DIM
			_pager_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_pager.add_child(_pager_count)
	_pager_tag = Label.new()
	_pager_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pager_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pager_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pager_tag.clip_text = true
	_pager.add_child(_pager_tag)
	for i in 4:
		var l := Label.new()
		l.visible = false
		l.modulate = DIM if i == 3 else Color.WHITE
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		box.add_child(l)
		box.move_child(l, $Card/VBox/Paint.get_index())
		_lines.append(l)


## Następne / poprzednie auto salonu (strzałki w układzie kompaktowym).
func _step(dir: int) -> void:
	AudioManager.play_ui(&"click")
	var i := CarDB.ORDER.find(_selected)
	_select(CarDB.ORDER[wrapi(i + dir, 0, CarDB.ORDER.size())])


## Układ ze sceny (komputer) albo kompaktowy (telefon, tablet).
func _layout() -> void:
	if not is_node_ready() or _col == null:
		return
	_compact = CompactLayout.is_compact(size)
	var moved: Array = [_status_panel, _action, _sell, _back_btn]
	var kept: Array = moved + [$Card, _toast]
	kept.append_array(_desktop_only)
	if not _compact:
		_col.visible = false
		_pager.visible = false
		for l in _lines:
			l.visible = false
		CompactLayout.move_back(moved)
		for c: Control in kept:
			CompactLayout.restore(c)
		_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_city.car_center_x = -1.0
		_city.relayout()
		return
	for c: Control in moved:
		CompactLayout.move(c, _col)
	for c: Control in _desktop_only:
		CompactLayout.show_if(c, false)
	_back_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_col.visible = true
	var top := float(CompactLayout.TOP)
	var margin := 4.0 if size.x < 420.0 else 8.0
	var rows: Array = [_action, _back_btn]
	if _sell.visible:
		rows.insert(1, _sell)
	var status_h := _status_panel.get_combined_minimum_size().y
	var col_h := CompactLayout.fill_column(_col, rows, size.y - top - 2.0 - status_h - 3.0) + status_h + 3.0
	var bw := maxf(150.0, CompactLayout.min_width(moved))
	CompactLayout.place(_col, Rect2(size.x - margin - bw, size.y - 2.0 - col_h, bw, col_h))
	var left_w := size.x - margin - bw - 4.0
	_city.car_center_x = PixelScaler.insets.x + floorf(left_w / 2.0)
	_city.relayout()
	var car_top := _city.position.y + _city.size.y - _city.car_ground_from_bottom \
		- float(CarView.meta()["body_size"][1]) * _city.car_scale
	_pager.visible = true
	var card: Control = $Card
	CompactLayout.place(card, Rect2(0, top, left_w, 0))
	CompactLayout.fit_optional(_lines, car_top - 2.0 - top,
		func() -> float: return card.get_combined_minimum_size().y)
	card.size = Vector2(left_w, card.get_combined_minimum_size().y)
	CompactLayout.place(_toast, Rect2(4.0, car_top + 4.0, left_w - 8.0, 20.0))


func _on_row_pressed(car: String) -> void:
	AudioManager.play_ui(&"click")
	_select(car)


func _select(car: String) -> void:
	_selected = car
	_rows[car]["button"].button_pressed = true
	_refresh()
	_compute_times()


## Lakier wybranego auta: posiadane mają własny (z zapisu), pozostałe — oglądany w salonie.
func _paint() -> String:
	if GameState.owns(_selected):
		return GameState.paint_of(_selected)
	return str(_preview_paint.get(_selected, GameState.DEFAULT_PAINT))


func _set_paint(paint_id: String) -> void:
	AudioManager.play_ui(&"click")
	if GameState.owns(_selected):
		GameState.set_paint(_selected, paint_id)
	else:
		_preview_paint[_selected] = paint_id
	_refresh()


func _refresh() -> void:
	var cash := Economy.get_amount(Economy.CASH)
	for car in CarDB.ORDER:
		var row: Dictionary = _rows[car]
		var tag: Label = row["tag"]
		row["name"].modulate = GOLD if car == _selected else Color.WHITE
		if car == GameState.current_car_id():
			tag.text = "AKTYWNE"
			tag.modulate = GOLD
		elif GameState.owns(car):
			tag.text = "W GARAŻU"
			tag.modulate = GOOD
		else:
			tag.text = Economy.format_amount(CarDB.price(car))
			tag.modulate = Color.WHITE if CarDB.price(car) <= cash else BAD
	_refresh_card()
	_refresh_actions(cash)
	var sel_tag: Label = _rows[_selected]["tag"]
	_pager_count.text = "%d/%d" % [CarDB.ORDER.find(_selected) + 1, CarDB.ORDER.size()]
	_pager_tag.text = sel_tag.text
	_pager_tag.modulate = sel_tag.modulate
	_city.car.model_id = _selected
	_city.car.paint_id = _paint()
	for id in _swatches:
		_swatches[id].visible = id == _paint()
	_layout()


func _refresh_card() -> void:
	var car := _selected
	var owned := GameState.owns(car)
	var upgrades := GameState.upgrades_of(car) if owned else {}
	var spec := CarDB.build_spec(car, upgrades)
	_name.text = CarView.model_name(car).to_upper()
	_desc.text = CarDB.description(car)
	for c in _stats.get_children():
		c.queue_free()
	_add_stat("Moc", "%d KM" % roundi(CarDB.peak_power_hp(spec)))
	_add_stat("Moment", "%d Nm" % roundi(CarDB.peak_torque(spec).y))
	_add_stat("Masa", "%d kg" % roundi(float(spec["mass"])))
	_add_stat("Napęd", "%s, %d biegów" % [CarDB.DRIVE_NAMES.get(str(spec["drive"]), "?"),
		(spec["gears"] as Array).size()])
	_add_stat("1/4 mili teraz" if PartsDB.total_levels(upgrades) > 0 else "1/4 mili (szac.)",
		_time_text(_time_key(car, upgrades)))
	_add_stat("Pełny tuning", _time_text(_time_key(car, _full())))
	# Układ kompaktowy: te same dane w kilku wierszach, od najważniejszego.
	var texts := [
		"%d KM, %d Nm, %d kg" % [roundi(CarDB.peak_power_hp(spec)), roundi(CarDB.peak_torque(spec).y),
			roundi(float(spec["mass"]))],
		"1/4 mili: %s, tuning %s" % [_time_text(_time_key(car, upgrades)), _time_text(_time_key(car, _full()))],
		"Napęd: %s, %d biegów" % [CarDB.DRIVE_NAMES.get(str(spec["drive"]), "?"),
			(spec["gears"] as Array).size()],
		CarDB.description(car),
	]
	for i in _lines.size():
		_lines[i].text = texts[i]


func _refresh_actions(cash: int) -> void:
	var car := _selected
	_action.icon = null
	if GameState.owns(car):
		var value := CarDB.sell_value(car, GameState.upgrades_of(car))
		var active := car == GameState.current_car_id()
		_status.text = "W garażu, części %d/%d" % [PartsDB.total_levels(GameState.upgrades_of(car)),
			PartsDB.PARTS.size() * PartsDB.MAX_LEVEL]
		_action.text = "AKTYWNE" if active else "WYBIERZ"
		_action.disabled = active
		_sell.visible = true
		_sell.text = "SPRZEDAJ  %s" % Economy.format_amount(value)
		_sell.theme_type_variation = &"SmallButton" if GameState.can_sell(car) else &"LockedButton"
		_sell.add_theme_font_size_override("font_size", 12)
		_status.modulate = GOOD
	else:
		var price := CarDB.price(car)
		_sell.visible = false
		_action.icon = preload("res://assets/ui/icon_cash.png")
		_status.text = "Cena: %s" % Economy.format_amount(price)
		_status.modulate = Color.WHITE
		if price <= cash:
			_action.text = "KUP"
			_action.disabled = false
		else:
			_action.text = "BRAKUJE %s" % Economy.format_amount(price - cash)
			_action.disabled = true
			_status.modulate = BAD
			if CompactLayout.is_compact(size):
				# Wąska kolumna: brakująca kwota w polu ceny, na przycisku samo KUP.
				_action.text = "KUP"
				_status.text = "Brakuje %s" % Economy.format_amount(price - cash)


func _add_stat(label: String, value: String) -> void:
	var a := Label.new()
	a.text = label
	a.modulate = DIM
	_stats.add_child(a)
	var b := Label.new()
	b.text = value
	_stats.add_child(b)


static func _full() -> Dictionary:
	var full := {}
	for part in PartsDB.PARTS:
		full[part] = PartsDB.MAX_LEVEL
	return full


func _time_key(car: String, upgrades: Dictionary) -> String:
	var parts: Array[String] = []
	for part in PartsDB.PARTS:
		parts.append(str(PartsDB.level_of(upgrades, part)))
	return car + ":" + "".join(parts)


func _time_text(key: String) -> String:
	return ("%.2f s" % _times[key]).replace(".", ",") if _times.has(key) else "…"


## Czasy 1/4 mili wybranego auta: seryjnie (albo z obecnymi częściami) i po pełnym tuningu.
## Jedna symulacja na klatkę, żeby ekran nie przycinał się na telefonie.
func _compute_times() -> void:
	if _timing:
		return
	_timing = true
	while is_inside_tree():
		var car := _selected
		var jobs := [GameState.upgrades_of(car) if GameState.owns(car) else {}, _full()]
		var job := {}
		var missing := false
		for upg: Dictionary in jobs:
			if not _times.has(_time_key(car, upg)):
				job = upg
				missing = true
				break
		if not missing:
			break
		await get_tree().process_frame
		if not is_inside_tree():
			return
		_times[_time_key(car, job)] = CarPhysics.ideal_run(CarDB.build_spec(car, job)).x
		_refresh_card()
		_layout()
	_timing = false


func _on_action() -> void:
	var car := _selected
	if GameState.owns(car):
		AudioManager.play_ui(&"click")
		GameState.set_current_car(car)
		_show_toast("%s jest teraz aktywnym autem." % CarView.model_name(car))
		_refresh()
		return
	var price := CarDB.price(car)
	if not Economy.can_afford(Economy.CASH, price):
		_show_toast("Za mało gotówki.")
		return
	AudioManager.play_ui(&"click")
	var d := ConfirmDialog.open(self, "KUPIĆ AUTO?", "%s za %s.\nAuto od razu będzie aktywne." % [
		CarView.model_name(car), Economy.format_amount(price)], "KUP")
	d.confirmed.connect(_buy.bind(car))


func _buy(car: String) -> void:
	if GameState.buy_car(car, _paint()):
		AudioManager.play_ui(&"buy")
		_show_toast("%s stoi już w twoim garażu!" % CarView.model_name(car))
	else:
		_show_toast("Za mało gotówki.")
	_refresh()
	_compute_times()


func _on_sell() -> void:
	var car := _selected
	if not GameState.can_sell(car):
		AudioManager.play_ui(&"click")
		_show_toast("Nie można sprzedać ostatniego auta.")
		return
	AudioManager.play_ui(&"click")
	var upgrades := GameState.upgrades_of(car)
	var value := CarDB.sell_value(car, upgrades)
	var detail := "Połowa ceny auta."
	if PartsDB.total_levels(upgrades) > 0:
		detail = "Połowa ceny auta i części.\nCzęści odchodzą razem z autem."
	var d := ConfirmDialog.open(self, "SPRZEDAĆ AUTO?", "%s za %s.\n%s" % [CarView.model_name(car),
		Economy.format_amount(value), detail], "SPRZEDAJ", true)
	d.confirmed.connect(_do_sell.bind(car))


func _do_sell(car: String) -> void:
	var value := GameState.sell_car(car)
	if value >= 0:
		AudioManager.play_ui(&"buy")
		_show_toast("Sprzedano za %s." % Economy.format_amount(value))
	_refresh()
	_compute_times()


func _back() -> void:
	AudioManager.play_ui(&"click")
	var target := GameState.dealer_back_scene
	GameState.dealer_back_scene = ""
	get_tree().change_scene_to_file(target if target != "" else MENU_SCENE)


func _show_toast(text: String) -> void:
	_toast_label.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.12)
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.3)
