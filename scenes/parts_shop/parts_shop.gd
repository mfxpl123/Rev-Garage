extends Control
## Sklep części: siedem części po 5 poziomów dla bieżącego auta.
##
## Lista po lewej (ikona, nazwa, poziom, cena następnego poziomu), szczegóły po prawej:
## opis, efekt następnego poziomu, zmiana mocy, momentu, masy i szacowanego czasu 1/4 mili,
## przycisk KUP. Po zakupie od razu otwiera się hamownia z porównaniem krzywych.
## Podpowiedź „Polecane” to część z największym zyskiem czasu na wydaną gotówkę.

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
	_level.text = "Poziom %d/%d" % [lvl, PartsDB.MAX_LEVEL]
	_desc.text = str(PartsDB.DESCRIPTIONS[part])
	for c in _stats.get_children():
		c.queue_free()
	var spec_now := CarDB.build_spec(_car, _upgrades)
	var now := CarDB.summary(spec_now)
	if lvl >= PartsDB.MAX_LEVEL:
		_chart.caption = "obecne krzywe"
		_chart.setup(spec_now, {})
		_effect.text = "Najwyższy poziom zainstalowany."
		_effect.modulate = GOLD
		_add_stats(now, now)
		_buy.disabled = true
		_buy.text = "MAKS. POZIOM"
		_buy.icon = null
	else:
		_effect.text = "Poziom %d: %s" % [lvl + 1, PartsDB.effect_text(_car, part)]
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


func _add_stats(now: Dictionary, after: Dictionary) -> void:
	_stat_row("Moc", "%d KM" % roundi(now["hp"]), roundi(after["hp"]) - roundi(now["hp"]), "%+d KM", false)
	_stat_row("Moment", "%d Nm" % roundi(now["torque"]),
		roundi(after["torque"]) - roundi(now["torque"]), "%+d Nm", false)
	_stat_row("Masa", "%d kg" % roundi(now["mass"]), roundi(after["mass"]) - roundi(now["mass"]), "%+d kg", true)
	_stat_row("Przyczepność", _dec(now["grip"]), snappedf(after["grip"] - now["grip"], 0.01), "%+.2f", false)
	var dt: float = snappedf(after["quarter"] - now["quarter"], 0.01)
	_stat_row("1/4 mili (szac.)", _secs(now["quarter"]), dt, "%+.2f s", true)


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
