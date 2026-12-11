extends Control
## Sklep części: siedem części po 5 poziomów dla bieżącego auta.
##
## Lista po lewej (ikona, nazwa, poziom, cena następnego poziomu), szczegóły po prawej:
## opis, efekt następnego poziomu, zmiana mocy, momentu, masy i szacowanego czasu 1/4 mili,
## przycisk KUP. Po zakupie od razu otwiera się hamownia z porównaniem krzywych.
## Podpowiedź „Polecane” to część z największym zyskiem czasu na wydaną gotówkę.
##
## Układ kompaktowy (telefon, tablet: [CompactLayout]): lista bez cen (cena jest na KUP),
## pod nią HAMOWNIA; w szczegółach bez opisu i wykresu, tylko wiersze, które zmienia zakup.

const MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"
const DYNO_SCENE := "res://scenes/dyno/dyno.tscn"
const SHOP_SCENE := "res://scenes/parts_shop/parts_shop.tscn"
const PIP_ON := preload("res://assets/ui/parts/pip_on.png")
const PIP_OFF := preload("res://assets/ui/parts/pip_off.png")
const PIP_NEXT := preload("res://assets/ui/parts/pip_next.png")
const GOOD := Color(0.55, 1.0, 0.55)
const DIM := Color(0.7, 0.7, 0.8)
const GOLD := Color(1.0, 0.84, 0.25)

var _car := ""
var _upgrades := {}
var _selected := ""
var _rows := {}
var _recommended := ""
var _toast_tween: Tween
var _group := ButtonGroup.new()
var _compact := false
## Efekt następnego poziomu bez „Poziom n:” (układ kompaktowy, gdy brakuje miejsca).
var _effect_full := ""
var _effect_short := ""

@onready var _scroll: TouchScroll = $List/VBox/Scroll
@onready var _rows_box: VBoxContainer = $List/VBox/Scroll/Rows
@onready var _car_label: Label = $List/VBox/Car
@onready var _icon: TextureRect = $Side/Detail/VBox/Head/Icon
@onready var _name: Label = $Side/Detail/VBox/Head/Name
@onready var _level: Label = $Side/Detail/VBox/Head/Level
@onready var _desc: Label = $Side/Detail/VBox/Desc
@onready var _effect: Label = $Side/Detail/VBox/Effect
@onready var _stats: GridContainer = $Side/Detail/VBox/Stats
@onready var _recommend: Label = $Side/Detail/VBox/Recommend
@onready var _chart: DynoChart = $Side/Detail/VBox/Chart
@onready var _buy: Button = $Side/Detail/VBox/Buy
@onready var _toast: PanelContainer = $Toast
@onready var _toast_label: Label = $Toast/Label
@onready var _list: Control = $List
@onready var _side: Control = $Side
@onready var _dyno_btn: Button = $Side/Bottom/Dyno
@onready var _detail_box: VBoxContainer = $Side/Detail/VBox


static func part_icon(part: String) -> Texture2D:
	return load("res://assets/ui/parts/part_%s.png" % part)


func _ready() -> void:
	PixelScaler.fit_screen(self, [$Wall, $Floor])
	_car = GameState.current_car_id()
	_upgrades = GameState.upgrades_of(_car)
	_car_label.text = CarView.model_name(_car).to_upper()
	_toast.modulate.a = 0.0
	# Podgląd krzywych tylko, gdy zostaje na niego miejsce (szersze i wyższe ekrany).
	_chart.min_plot_height = 60
	_buy.pressed.connect(_buy_selected)
	$Side/Bottom/Dyno.pressed.connect(_open_dyno)
	$Side/Bottom/Back.pressed.connect(_back)
	Economy.currency_changed.connect(func(_c: StringName, _a: int, _d: int) -> void: _refresh())
	for part in PartsDB.PARTS:
		_rows[part] = _make_row(part)
	var start := GameState.shop_selected_part
	resized.connect(_layout)
	_compact = CompactLayout.is_compact(size)
	_select(start if start in PartsDB.PARTS else PartsDB.PARTS[0])
	_find_recommendation()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()


func _make_row(part: String) -> Dictionary:
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = _group
	b.focus_mode = Control.FOCUS_NONE
	b.theme_type_variation = &"SmallButton"
	b.custom_minimum_size = Vector2(0, 28)
	b.pressed.connect(_on_row_pressed.bind(part))
	_rows_box.add_child(b)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6
	h.offset_right = -8
	h.offset_bottom = -2
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 4)
	b.add_child(h)
	var icon := TextureRect.new()
	icon.texture = part_icon(part)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(icon)
	var name := Label.new()
	name.text = PartsDB.part_name(part)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(name)
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 1)
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in PartsDB.MAX_LEVEL:
		var p := TextureRect.new()
		p.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.add_child(p)
	h.add_child(pips)
	var price := Label.new()
	price.custom_minimum_size = Vector2(40, 0)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(price)
	return {"button": b, "pips": pips, "price": price, "name": name}


## Układ ze sceny (komputer) albo kompaktowy (telefon, tablet).
func _layout() -> void:
	if not is_node_ready():
		return
	var was := _compact
	_compact = CompactLayout.is_compact(size)
	var kept: Array = [_list, _side, _dyno_btn, _desc, _effect, _recommend, _chart, _icon, _toast]
	if not _compact:
		CompactLayout.move_back([_dyno_btn])
		for c: Control in kept:
			CompactLayout.restore(c)
		for part in _rows:
			_rows[part]["price"].visible = true
		_name.remove_theme_font_size_override(&"font_size")
		if _effect_full != "":
			_effect.text = _effect_full
		if was:
			_refresh()
		return
	if not was:
		_refresh()
	for part in _rows:
		_rows[part]["price"].visible = false
	var top := float(CompactLayout.TOP)
	var bottom := size.y - 2.0
	CompactLayout.move(_dyno_btn, self, _side.get_index() + 1)
	_dyno_btn.size = Vector2.ZERO
	var bh := maxf(30.0, _dyno_btn.get_combined_minimum_size().y)
	var lw := clampf(floorf(size.x * 0.44), 160.0, 220.0)
	for c: Control in [_desc, _chart, _icon]:
		CompactLayout.show_if(c, false)
	# Szczegóły: gdy brakuje miejsca, efekt bez „Poziom n:”, potem mniejsza nazwa;
	# opis i polecana część tylko, jeśli zostaje miejsce.
	var inner := size.x - lw - 4.0 - 12.0
	for l: Label in [_effect, _desc, _recommend]:
		CompactLayout.wrap_width(l, inner)
	var room: float = bottom - top - ($Side/Bottom as Control).get_combined_minimum_size().y - 4.0
	var detail: Control = $Side/Detail
	_name.remove_theme_font_size_override(&"font_size")
	_effect.text = _effect_full
	if detail.get_combined_minimum_size().y > room:
		_effect.text = _effect_short
	if detail.get_combined_minimum_size().y > room:
		_name.add_theme_font_size_override(&"font_size", 12)
	CompactLayout.fit_optional([_recommend, _desc], room,
		func() -> float: return detail.get_combined_minimum_size().y)
	# Prostokąty dopiero po dopasowaniu treści: kontrolka przyjmuje rozmiar nie mniejszy niż
	# najmniejszy z chwili ustawienia i nie kurczy się sama, gdy wróci on do wcześniejszej wartości.
	CompactLayout.place(_list, Rect2(0, top, lw, bottom - bh - 3.0 - top))
	CompactLayout.place(_dyno_btn, Rect2(0, bottom - bh, lw, bh))
	CompactLayout.place(_side, Rect2(lw + 4.0, top, size.x - lw - 4.0, bottom - top))
	CompactLayout.place(_toast, Rect2(lw + 8.0, top + 40.0, size.x - lw - 12.0, 20.0))


func _on_row_pressed(part: String) -> void:
	AudioManager.play_ui(&"click")
	_select(part)


func _select(part: String) -> void:
	_selected = part
	GameState.shop_selected_part = part
	_rows[part]["button"].button_pressed = true
	# Wybrana część widoczna także wtedy, gdy lista przewija się (np. na iPhonie).
	_scroll.ensure_control_visible.call_deferred(_rows[part]["button"])
	_refresh()


func _refresh() -> void:
	var cash := Economy.get_amount(Economy.CASH)
	for part in PartsDB.PARTS:
		var row: Dictionary = _rows[part]
		var lvl := PartsDB.level_of(_upgrades, part)
		var pips: Array = row["pips"].get_children()
		for i in pips.size():
			pips[i].texture = PIP_ON if i < lvl else (PIP_NEXT if i == lvl else PIP_OFF)
		var price_label: Label = row["price"]
		if lvl >= PartsDB.MAX_LEVEL:
			price_label.text = "MAKS"
			price_label.modulate = GOLD
		else:
			var p := PartsDB.price(_car, part, lvl + 1)
			price_label.text = Economy.format_amount(p)
			price_label.modulate = Color.WHITE if p <= cash else Color(1.0, 0.55, 0.5)
		row["name"].modulate = GOLD if part == _recommended else Color.WHITE
	_refresh_detail(cash)


func _refresh_detail(cash: int) -> void:
	var part := _selected
	var lvl := PartsDB.level_of(_upgrades, part)
	_icon.texture = part_icon(part)
	_name.text = PartsDB.part_name(part).to_upper()
	_level.text = ("%d/%d" if _compact else "Poziom %d/%d") % [lvl, PartsDB.MAX_LEVEL]
	_desc.text = str(PartsDB.DESCRIPTIONS[part])
	for c in _stats.get_children():
		_stats.remove_child(c)
		c.queue_free()
	var spec_now := CarDB.build_spec(_car, _upgrades)
	var now := CarDB.summary(spec_now)
	if lvl >= PartsDB.MAX_LEVEL:
		_chart.caption = "obecne krzywe"
		_chart.setup(spec_now, {})
		_effect.text = "Najwyższy poziom zainstalowany."
		_effect_short = _effect.text
		_effect_full = _effect.text
		_effect.modulate = GOLD
		_add_stats(now, now)
		_buy.disabled = true
		_buy.text = "MAKS. POZIOM"
		_buy.icon = null
	else:
		_effect_short = PartsDB.effect_text(_car, part)
		_effect_full = "Poziom %d: %s" % [lvl + 1, _effect_short]
		_effect.text = _effect_full
		_effect.modulate = GOOD
		var spec_after := CarDB.build_spec(_car, PartsDB.with_level(_upgrades, part, lvl + 1))
		var after := CarDB.summary(spec_after)
		_add_stats(now, after)
		_chart.caption = "przerywana: teraz, ciągła: po zakupie"
		_chart.setup(spec_after, spec_now)
		var price := PartsDB.price(_car, part, lvl + 1)
		_buy.icon = preload("res://assets/ui/icon_cash.png")
		if price <= cash:
			_buy.disabled = false
			_buy.text = "KUP  %s" % Economy.format_amount(price)
		else:
			_buy.disabled = true
			_buy.text = "BRAKUJE %s" % Economy.format_amount(price - cash)
	_recommend.visible = _recommended != ""
	if _recommended == _selected:
		_recommend.text = "Polecane: najwięcej czasu za tę cenę."
	elif _recommended != "":
		_recommend.text = "Polecane teraz: %s" % PartsDB.part_name(_recommended)
	_layout()


func _add_stats(now: Dictionary, after: Dictionary) -> void:
	if _compact:
		_add_stats_compact(now, after)
		return
	_stat_row("Moc", "%d KM" % roundi(now["hp"]), roundi(after["hp"]) - roundi(now["hp"]), "%+d KM", false)
	_stat_row("Moment", "%d Nm" % roundi(now["torque"]),
		roundi(after["torque"]) - roundi(now["torque"]), "%+d Nm", false)
	_stat_row("Masa", "%d kg" % roundi(now["mass"]), roundi(after["mass"]) - roundi(now["mass"]), "%+d kg", true)
	_stat_row("Przyczepność", _dec(now["grip"]), snappedf(after["grip"] - now["grip"], 0.01), "%+.2f", false)
	var dt: float = snappedf(after["quarter"] - now["quarter"], 0.01)
	_stat_row("1/4 mili (szac.)", _secs(now["quarter"]), dt, "%+.2f s", true)


## Układ kompaktowy: tylko wiersze, które zakup zmienia (po pełnym tuningu moc i moment),
## zawsze szacowany czas 1/4 mili.
func _add_stats_compact(now: Dictionary, after: Dictionary) -> void:
	var rows := [
		["Moc", "%d KM" % roundi(now["hp"]), roundi(after["hp"]) - roundi(now["hp"]), "%+d KM", false],
		["Moment", "%d Nm" % roundi(now["torque"]), roundi(after["torque"]) - roundi(now["torque"]), "%+d Nm", false],
		["Masa", "%d kg" % roundi(now["mass"]), roundi(after["mass"]) - roundi(now["mass"]), "%+d kg", true],
		["Przyczepność", _dec(now["grip"]), snappedf(after["grip"] - now["grip"], 0.01), "%+.2f", false],
	]
	var changed := rows.filter(func(r: Array) -> bool: return absf(float(r[2])) >= 0.001)
	if changed.is_empty():
		changed = rows.slice(0, 2)
	for r: Array in changed:
		_stat_row(r[0], r[1], r[2], r[3], r[4])
	_stat_row("1/4 mili", _secs(now["quarter"]), snappedf(after["quarter"] - now["quarter"], 0.01),
		"%+.2f s", true)


func _stat_row(label: String, value: String, delta: float, fmt: String, lower_better: bool) -> void:
	var a := Label.new()
	a.text = label
	a.modulate = DIM
	_stats.add_child(a)
	var b := Label.new()
	b.text = value
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats.add_child(b)
	var c := Label.new()
	if absf(delta) < 0.001:
		c.text = ""
	else:
		c.text = (fmt % delta).replace(".", ",").replace("-", "−")
		var better := delta < 0.0 if lower_better else delta > 0.0
		c.modulate = GOOD if better else Color(1.0, 0.55, 0.5)
	_stats.add_child(c)


static func _dec(v: float) -> String:
	return ("%.2f" % v).replace(".", ",")


static func _secs(t: float) -> String:
	return ("%.2f s" % t).replace(".", ",")


func _buy_selected() -> void:
	var lvl := PartsDB.level_of(_upgrades, _selected) + 1
	if lvl > PartsDB.MAX_LEVEL:
		return
	var price := PartsDB.price(_car, _selected, lvl)
	if not Economy.spend(Economy.CASH, price):
		_show_toast("Za mało gotówki.")
		return
	AudioManager.play_ui(&"buy")
	GameState.set_part_level(_car, _selected, lvl)
	# Hamownia od razu pokazuje różnicę względem poprzedniego pomiaru.
	_open_dyno()


func _open_dyno() -> void:
	AudioManager.play_ui(&"click")
	GameState.dyno_back_scene = SHOP_SCENE
	get_tree().change_scene_to_file(DYNO_SCENE)


func _back() -> void:
	AudioManager.play_ui(&"click")
	var target := GameState.shop_back_scene
	GameState.shop_back_scene = ""
	GameState.shop_selected_part = ""
	get_tree().change_scene_to_file(target if target != "" else MENU_SCENE)


## Polecana część liczona w tle (jedna symulacja na klatkę).
func _find_recommendation() -> void:
	var rec: Dictionary = await PartsDB.recommend_async(get_tree(), _car, _upgrades)
	if not is_inside_tree():
		return
	_recommended = str(rec.get("part", ""))
	_refresh()


func _show_toast(text: String) -> void:
	_toast_label.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.12)
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.3)
