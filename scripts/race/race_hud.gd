class_name RaceHud
extends Control
## Nakładka wyścigu: pasek postępu obu aut, stoper, choinka, komunikaty,
## temperatura opon, odległość do rywala, podpowiedzi i pauza. Ekran wyniku to osobna scena (scenes/result/).
## Logika wyścigu jest w race.gd — tutaj tylko wyświetlanie i przyciski.

signal pause_pressed
signal resume_pressed
signal retry_pressed
signal garage_pressed

const TOP_H := 28
const LCD_FONT := preload("res://assets/fonts/PressStart2P-Regular.ttf")
const LCD_COLOR := Color(0.45, 1.0, 0.55)
const COLD := Color(0.45, 0.7, 1.0)
const GOOD := Color(0.45, 1.0, 0.5)
const HOT := Color(1.0, 0.4, 0.3)
const YELLOW := Color(1.0, 0.84, 0.25)
const RIVAL_AHEAD := Color(1.0, 0.5, 0.45)

var tree: StartTree

var _top_bg: NinePatchRect
var _bar_player: TextureProgressBar
var _bar_rival: TextureProgressBar
var _name_player: Label
var _name_rival: Label
var _timer_lcd: TextureRect
var _timer_label: Label
var _mode_label: Label
var _pause_btn: Button
var _ribbon: PanelContainer
var _ribbon_style: StyleBoxFlat
var _message: Label
var _message_tween: Tween
var _sub: Label
var _sub_back: ColorRect
var _sub_blink := false
var _sub_time := 0.0
var _sub_left := 0.0
var _temp_box: Control
var _temp_bar: TextureProgressBar
var _temp_state: Label
var _gap_box: PanelContainer
var _gap_label: Label
var _hint: PanelContainer
var _hint_label: Label
var _pause_layer: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_top_bg = NinePatchRect.new()
	_top_bg.texture = preload("res://assets/ui/topbar_bg.png")
	_top_bg.patch_margin_bottom = 3
	_top_bg.patch_margin_top = 1
	_top_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top_bg)
	_bar_player = _make_bar(preload("res://assets/hud/bar_fill_green.png"))
	_bar_rival = _make_bar(preload("res://assets/hud/bar_fill_red.png"))
	_name_player = _make_label("TY")
	_name_rival = _make_label("RYWAL")
	_name_rival.modulate = Color(1.0, 0.75, 0.72)
	_timer_lcd = TextureRect.new()
	_timer_lcd.texture = preload("res://assets/hud/lcd_timer.png")
	_timer_lcd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_timer_lcd)
	_timer_label = Label.new()
	_timer_label.add_theme_font_override("font", LCD_FONT)
	_timer_label.add_theme_font_size_override("font_size", 8)
	_timer_label.add_theme_color_override("font_color", LCD_COLOR)
	_timer_label.add_theme_constant_override("shadow_offset_x", 0)
	_timer_label.add_theme_constant_override("shadow_offset_y", 0)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_timer_label.position = Vector2(6, 4)
	_timer_label.size = Vector2(60, 8)
	_timer_label.text = "0.000"
	_timer_lcd.add_child(_timer_label)
	_mode_label = _make_label("")
	_mode_label.modulate = Color(0.75, 0.75, 0.85)

	_pause_btn = Button.new()
	_pause_btn.name = "PauseButton"
	_pause_btn.theme_type_variation = &"SmallButton"
	_pause_btn.icon = preload("res://assets/ui/icon_pause.png")
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.tooltip_text = "Pauza (Esc)"
	_pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	add_child(_pause_btn)

	tree = StartTree.new()
	add_child(tree)

	_ribbon = PanelContainer.new()
	_ribbon_style = StyleBoxFlat.new()
	_ribbon_style.bg_color = Color(0.03, 0.02, 0.07, 0.82)
	_ribbon_style.border_width_top = 1
	_ribbon_style.border_width_bottom = 1
	_ribbon_style.content_margin_left = 10
	_ribbon_style.content_margin_right = 10
	_ribbon_style.content_margin_top = 1
	_ribbon_style.content_margin_bottom = 1
	_ribbon.add_theme_stylebox_override("panel", _ribbon_style)
	_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ribbon.modulate.a = 0.0
	add_child(_ribbon)
	_message = Label.new()
	_message.theme_type_variation = &"TitleLabel"
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_constant_override("shadow_offset_x", 2)
	_message.add_theme_constant_override("shadow_offset_y", 2)
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ribbon.add_child(_message)
	_sub_back = ColorRect.new()
	_sub_back.color = Color(0.03, 0.02, 0.07, 0.72)
	_sub_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sub_back)
	_sub = _make_label("")
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_build_temp_box()
	_build_gap()
	_build_hint()
	_build_pause()

	resized.connect(_layout)
	PixelScaler.layout_changed.connect(_layout)
	_layout()


func _make_bar(fill: Texture2D) -> TextureProgressBar:
	var b := TextureProgressBar.new()
	b.texture_under = preload("res://assets/hud/bar_under.png")
	b.texture_progress = fill
	b.min_value = 0.0
	b.max_value = 1.0
	b.step = 0.0
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(b)
	return b


func _make_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _build_temp_box() -> void:
	_temp_box = Control.new()
	_temp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_temp_box)
	var back := ColorRect.new()
	back.color = Color(0.03, 0.02, 0.07, 0.75)
	back.position = Vector2(-4, -3)
	back.size = Vector2(212, 14)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_temp_box.add_child(back)
	var l := Label.new()
	l.text = "OPONY"
	l.position = Vector2(0, -1)
	_temp_box.add_child(l)
	_temp_bar = TextureProgressBar.new()
	_temp_bar.texture_under = preload("res://assets/hud/bar_under.png")
	_temp_bar.texture_progress = preload("res://assets/hud/bar_fill_temp.png")
	_temp_bar.max_value = 1.0
	_temp_bar.step = 0.0
	_temp_bar.position = Vector2(36, 0)
	_temp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_temp_box.add_child(_temp_bar)
	# Znaczniki zakresu optymalnej temperatury nad paskiem.
	var x0 := 36.0 + 2.0 + roundf(100.0 * CarPhysics.TEMP_OPT_MIN)
	var x1 := 36.0 + 2.0 + roundf(100.0 * CarPhysics.TEMP_OPT_MAX)
	for rect in [Rect2(x0, -3, x1 - x0, 1), Rect2(x0, -3, 1, 3), Rect2(x1 - 1, -3, 1, 3)]:
		var c := ColorRect.new()
		c.color = GOOD
		c.position = rect.position
		c.size = rect.size
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_temp_box.add_child(c)
	_temp_state = Label.new()
	_temp_state.position = Vector2(144, -1)
	_temp_box.add_child(_temp_state)


## Odległość do rywala przy prawej krawędzi toru, nad pasem gracza (auto gracza stoi
## w 0,3 szerokości ekranu, więc prawa część jego pasa jest wolna).
func _build_gap() -> void:
	_gap_box = PanelContainer.new()
	_gap_box.name = "RivalGap"
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.02, 0.07, 0.78)
	st.border_color = Color(0.0, 0.0, 0.0, 0.9)
	st.border_width_bottom = 1
	st.content_margin_left = 5
	st.content_margin_right = 5
	st.content_margin_top = -3
	st.content_margin_bottom = -3
	_gap_box.add_theme_stylebox_override("panel", st)
	_gap_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gap_box.visible = false
	add_child(_gap_box)
	_gap_label = Label.new()
	_gap_label.theme_type_variation = &"TitleLabel"
	_gap_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gap_box.add_child(_gap_label)


func _build_hint() -> void:
	_hint = PanelContainer.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	_hint_label = Label.new()
	_hint.add_child(_hint_label)


## Pauza: przyciemnienie na cały ekran (także pod wcięciami) i panel zawsze na środku ekranu.
## Warstwa jest top_level (kotwice względem widoku), a środek trzyma CenterContainer, więc
## panel nadąża za każdą zmianą rozmiaru okna.
func _build_pause() -> void:
	_pause_layer = Control.new()
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_layer.visible = false
	_pause_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.top_level = true
	add_child(_pause_layer)
	_pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(dim)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	var t := Label.new()
	t.text = "PAUZA"
	t.theme_type_variation = &"TitleLabel"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var resume := _make_button(v, "WZNÓW", true)
	resume.pressed.connect(func() -> void: resume_pressed.emit())
	var retry := _make_button(v, "OD NOWA", false)
	retry.pressed.connect(func() -> void: retry_pressed.emit())
	var garage := _make_button(v, "GARAŻ", false)
	garage.icon = preload("res://assets/ui/icon_garage.png")
	garage.pressed.connect(func() -> void: garage_pressed.emit())


func _make_button(parent: Control, text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if primary:
		b.theme_type_variation = &"PrimaryButton"
	parent.add_child(b)
	return b


## Nakładka leży w bezpiecznym obszarze ekranu (scena wyścigu woła PixelScaler.fit_screen);
## tło górnego paska sięga krawędzi ekranu.
func _layout() -> void:
	var w := size.x
	var h := size.y
	var e := PixelScaler.insets
	_top_bg.position = Vector2(-e.x, -e.y)
	_top_bg.size = Vector2(w + e.x + e.z, TOP_H + e.y)
	_bar_player.position = Vector2(4, 3)
	_bar_rival.position = Vector2(4, 15)
	_name_player.position = Vector2(112, 1)
	_name_rival.position = Vector2(112, 13)
	var tx := floorf(maxf(w / 2.0 + 10.0, 250.0))
	_timer_lcd.position = Vector2(tx, 6)
	for l in [_name_player, _name_rival]:
		l.clip_text = true
		l.size = Vector2(tx - 116.0, 12)
	_mode_label.position = Vector2(tx + 78, 7)
	_pause_btn.size = Vector2.ZERO
	var pb := _pause_btn.get_combined_minimum_size()
	_pause_btn.position = Vector2(w - pb.x - 3, 3)
	# Choinka nad linią startu: tor sięga krawędzi ekranu, a kamera trzyma auto w 0,3 jego szerokości.
	tree.position = Vector2(floorf((w + e.x + e.z) * 0.3 + 72.0 - e.x), TOP_H + 4)
	_layout_texts()
	var dash_top := h - Dashboard.HEIGHT
	# Pasek opon na krawężniku pod pasem gracza, tuż pod kołami auta (nie zasłania ich),
	# na prawo od przycisków biegów.
	_temp_box.position = Vector2(Dashboard.LEFT_W + 8, dash_top - 11)
	_layout_gap()
	_layout_hint()


func _layout_gap() -> void:
	var ground := size.y - Dashboard.HEIGHT - TrackView.ROAD_H + TrackView.NEAR_GROUND
	_gap_box.size = Vector2.ZERO
	var s := _gap_box.get_combined_minimum_size()
	_gap_box.size = s
	_gap_box.position = Vector2(floorf(size.x - s.x - 4.0), ground - s.y - 8.0)


## Napisy na środku ekranu albo — gdy widać choinkę — w pasie po jej lewej stronie.
func _layout_texts() -> void:
	var region_w := size.x
	if tree.visible:
		region_w = tree.position.x - 6.0
	_ribbon.size = Vector2.ZERO
	var rs := _ribbon.get_combined_minimum_size()
	_ribbon.size = rs
	_ribbon.position = Vector2(floorf((region_w - rs.x) / 2.0), TOP_H + 16)
	_sub.position = Vector2(0, TOP_H + 46)
	_sub.size = Vector2(region_w, 12)
	_update_sub_back()


func _update_sub_back() -> void:
	var tw := _sub.get_theme_font("font").get_string_size(_sub.text, HORIZONTAL_ALIGNMENT_LEFT,
		-1, _sub.get_theme_font_size("font_size")).x
	_sub_back.visible = _sub.text != "" and _sub.visible
	_sub_back.size = Vector2(ceilf(tw) + 12.0, 13)
	_sub_back.position = Vector2(floorf((_sub.size.x - _sub_back.size.x) / 2.0), _sub.position.y)


func _layout_hint() -> void:
	_hint.size = Vector2.ZERO
	var s := _hint.get_combined_minimum_size()
	_hint.size = s
	_hint.position = Vector2(floorf((size.x - s.x) / 2.0), TOP_H + 4)


func _process(delta: float) -> void:
	if _sub_blink:
		_sub_time += delta
		_sub.visible = fmod(_sub_time, 0.8) < 0.55
		_sub_back.visible = _sub.visible and _sub.text != ""
	if _sub_left > 0.0:
		_sub_left -= delta
		if _sub_left <= 0.0:
			_sub.text = ""
			_sub_back.visible = false


# --- API dla race.gd --------------------------------------------------------

func setup(rival_nick: String, rival_level: int, mode_text: String) -> void:
	_name_player.text = "TY"
	_name_rival.text = "%s • poz. %d" % [rival_nick, rival_level]
	_mode_label.text = mode_text
	_temp_box.visible = true
	_pause_layer.visible = false
	tree.reset()
	_ribbon.modulate.a = 0.0
	set_sub("")
	_layout()


func set_progress(player_frac: float, rival_frac: float) -> void:
	_bar_player.value = clampf(player_frac, 0.0, 1.0)
	_bar_rival.value = clampf(rival_frac, 0.0, 1.0)


func set_timer(t: float) -> void:
	_timer_label.text = "%.3f" % maxf(t, 0.0)


func set_temp(temp: float) -> void:
	_temp_bar.value = temp
	if temp < CarPhysics.TEMP_OPT_MIN:
		_temp_state.text = "ZIMNE"
		_temp_state.modulate = COLD
	elif temp <= CarPhysics.TEMP_OPT_MAX:
		_temp_state.text = "OK"
		_temp_state.modulate = GOOD
	else:
		_temp_state.text = "ZA GORĄCE"
		_temp_state.modulate = HOT


## Odległość do rywala [m] (dodatnia = rywal z przodu); [param on] = pokaż (po starcie).
func set_gap(meters: float, on: bool) -> void:
	_gap_box.visible = on
	if not on:
		return
	var d := roundi(absf(meters))
	var text := "%d m ▶" % d if meters >= 0.5 else ("◀ %d m" % d if meters <= -0.5 else "0 m")
	if text != _gap_label.text:
		_gap_label.text = text
		_gap_label.modulate = RIVAL_AHEAD if meters >= 0.5 else (GOOD if meters <= -0.5 else Color.WHITE)
		_layout_gap()


func show_hint(text: String) -> void:
	_hint.visible = text != ""
	_hint_label.text = text
	_layout_hint()


func set_tree_visible(on: bool) -> void:
	if tree.visible != on:
		tree.visible = on
		_layout_texts()


## Duży komunikat na środku (znika po [param duration] s).
func show_message(text: String, color: Color = YELLOW, duration: float = 1.2) -> void:
	_message.text = text
	_message.modulate = color
	_ribbon_style.border_color = color
	_layout_texts()
	if _message_tween:
		_message_tween.kill()
	_message_tween = create_tween()
	_ribbon.modulate.a = 1.0
	_message_tween.tween_interval(duration)
	_message_tween.tween_property(_ribbon, "modulate:a", 0.0, 0.25)


## Mniejszy komunikat pod dużym; [param blink] = miganie (np. polecenie),
## [param duration] > 0 = napis znika po tylu sekundach.
func set_sub(text: String, color: Color = Color.WHITE, blink: bool = false,
		duration: float = 0.0) -> void:
	if text == _sub.text and blink == _sub_blink and color == _sub.modulate:
		return
	_sub.text = text
	_sub.modulate = color
	_sub_blink = blink
	_sub.visible = true
	_sub_time = 0.0
	_sub_left = duration
	_update_sub_back()


func set_pause_visible(on: bool) -> void:
	_pause_layer.visible = on


func is_paused_visible() -> bool:
	return _pause_layer.visible
