class_name RaceHud
extends Control
## Nakładka wyścigu: pasek postępu obu aut, stoper, choinka, komunikaty, temperatura opon,
## podpowiedzi przed startem, odległość do rywala, okno instrukcji (przycisk „?”) i pauza.
## Ekran wyniku to osobna scena (scenes/result/). Logika wyścigu jest w race.gd — tutaj tylko
## wyświetlanie i przyciski.
##
## Podpowiedź ([method set_hint]) ma jedno stałe miejsce: panel w lewym górnym rogu toru, tuż pod
## paskiem górnym. Przed podjazdem do startu panel ma po lewej pasek OPONY (zamiast osobnego
## wiersza OPONY). Czcionka 24, gdy tekst mieści się nad torem, inaczej 12; panel omija choinkę
## i przyciski biegów, a komunikaty idą pod nim.
##
## Nakładka leży w powiększonej scenie wyścigu (na telefonie 2×), w bezpiecznym obszarze;
## wymiary są w pikselach sceny. Okno pauzy jest top_level: zawsze na cały ekran, z własnym
## powiększeniem [member PixelScaler.overlay_zoom] (piksel jak w menu, nie jak w scenie).

signal pause_pressed
signal resume_pressed
signal retry_pressed
signal garage_pressed
signal help_pressed
signal help_closed

const TOP_H := 20
## Najmniejszy przycisk paska górnego (px sceny); na telefonie więcej, jeśli wymaga tego
## minimum dotykowe ([member touch_min]).
const TOP_BUTTON := 20
const LCD_FONT := preload("res://assets/fonts/PressStart2P-Regular.ttf")
const LCD_COLOR := Color(0.45, 1.0, 0.55)
const COLD := Color(0.45, 0.7, 1.0)
const GOOD := Color(0.45, 1.0, 0.5)
const HOT := Color(1.0, 0.4, 0.3)
const YELLOW := Color(1.0, 0.84, 0.25)
const RIVAL_AHEAD := Color(1.0, 0.5, 0.45)
const BACK := Color(0.03, 0.02, 0.07, 0.78)
## Panel podpowiedzi: szerokość bloku OPONY (pasek temperatury), odstęp od tekstu, margines.
const HINT_TIRE_W := 80
const HINT_GAP := 6
const HINT_PAD := 3
## Wyróżnienia w tekście podpowiedzi: *pedał lub przycisk* (żółty jak pulsująca obwódka),
## ~zielone pole / światło~; „^” to spacja, przy której wiersz się nie łamie.
const HINT_MARKS := {"*": "ffd640", "~": "73ff80"}
## Ramka i kolor tekstu podpowiedzi: krok (żółta ramka), za gorące, zimne opony.
const HINT_COLORS := {
	"step": [YELLOW, Color.WHITE],
	"hot": [HOT, Color(1.0, 0.72, 0.66)],
	"cold": [COLD, Color(0.78, 0.88, 1.0)],
}

var tree: StartTree
## Wcięcia ekranu w pikselach sceny (tła sięgają pod nie). Ustawia scena wyścigu.
var edge_insets := Vector4.ZERO
## Najmniejszy przycisk dotykowy w pikselach sceny (0 = komputer z myszą). Ustawia scena wyścigu.
var touch_min := 0.0
## Środek auta gracza na ekranie (x w układzie nakładki): choinka stoi tuż za linią startu.
var car_x := 144.0

var _top_bg: NinePatchRect
var _bar_player: TextureProgressBar
var _bar_rival: TextureProgressBar
var _name_player: Label
var _name_rival: Label
var _timer_lcd: TextureRect
var _timer_label: Label
var _mode_label: Label
var _pause_btn: Button
var _help_btn: Button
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
var _temp_back: ColorRect
var _temp_bar: TextureProgressBar
var _temp_state: Label
var _temp_wanted := true
var _gap_box: PanelContainer
var _gap_label: Label
var _gap_on := false
var _hint_panel: PanelContainer
var _hint_style: StyleBoxFlat
var _hint_box: BoxContainer
var _hint_tire: Control
var _hint_tire_label: Label
var _hint_marks: Array[ColorRect] = []
var _hint_bar: TextureProgressBar
var _hint_label: RichTextLabel
var _hint_text := ""
var _help_layer: Control
var _help_dim: ColorRect
var _help_panel: PanelContainer
var _help_steps: Label
var _help_extra: Label
var _help_ok: Button
var _pause_layer: Control
var _pause_buttons: Array[Button] = []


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

	_pause_btn = _make_top_button("PauseButton", preload("res://assets/ui/icon_pause.png"), "Pauza (Esc)")
	_pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	_help_btn = _make_top_button("HelpButton", preload("res://assets/ui/icon_help.png"), "Instrukcja")
	_help_btn.pressed.connect(func() -> void: help_pressed.emit())
	_help_btn.visible = false

	tree = StartTree.new()
	add_child(tree)

	_ribbon = PanelContainer.new()
	_ribbon_style = StyleBoxFlat.new()
	_ribbon_style.bg_color = Color(0.03, 0.02, 0.07, 0.82)
	_ribbon_style.border_width_top = 1
	_ribbon_style.border_width_bottom = 1
	_ribbon_style.content_margin_left = 8
	_ribbon_style.content_margin_right = 8
	_ribbon_style.content_margin_top = 0
	_ribbon_style.content_margin_bottom = 0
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
	_build_hint()
	_build_gap()
	_build_help()
	_build_pause()

	resized.connect(_layout)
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


## Kwadratowy przycisk z ikoną 18x18 w pasku górnym. Rozmiar ustawia [method _layout]
## (minimum dotykowe liczone w pikselach powiększonej sceny), dlatego "no_touch_min".
func _make_top_button(node_name: String, icon_tex: Texture2D, tip: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.set_meta(&"no_touch_min", true)
	b.icon = icon_tex
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb := get_theme_stylebox(st, "Button").duplicate() as StyleBox
		sb.content_margin_left = 1
		sb.content_margin_right = 1
		sb.content_margin_top = 0
		sb.content_margin_bottom = 2 if st in ["normal", "hover", "disabled"] else 0
		if st in ["pressed", "hover_pressed"]:
			sb.content_margin_top = 2
		b.add_theme_stylebox_override(st, sb)
	add_child(b)
	return b


## Pasek OPONY w jednym wierszu (12 px): napis, pasek temperatury ze znacznikiem optymalnego
## zakresu nad nim i stan (ZIMNE / OK / ZA GORĄCE). Widoczny do startu (potem opon już
## nie da się nagrzać, a miejsce zajmują komunikaty).
func _build_temp_box() -> void:
	_temp_box = Control.new()
	_temp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_temp_box)
	_temp_back = ColorRect.new()
	_temp_back.color = BACK
	_temp_back.position = Vector2(-3, -1)
	_temp_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_temp_box.add_child(_temp_back)
	var l := Label.new()
	l.text = "OPONY"
	l.position = Vector2(0, 0)
	_temp_box.add_child(l)
	var bar_x := ceilf(l.get_minimum_size().x) + 3.0
	_temp_bar = TextureProgressBar.new()
	_temp_bar.texture_under = preload("res://assets/hud/temp_under.png")
	_temp_bar.texture_progress = preload("res://assets/hud/bar_fill_temp.png")
	_temp_bar.max_value = 1.0
	_temp_bar.step = 0.0
	_temp_bar.position = Vector2(bar_x, 3)
	_temp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_temp_box.add_child(_temp_bar)
	# Znaczniki zakresu optymalnej temperatury nad paskiem.
	var bw := float(_temp_bar.texture_under.get_width())
	var x0 := bar_x + roundf(bw * CarPhysics.TEMP_OPT_MIN)
	var x1 := bar_x + roundf(bw * CarPhysics.TEMP_OPT_MAX)
	for rect in [Rect2(x0, 1, x1 - x0, 1), Rect2(x0, 1, 1, 2), Rect2(x1 - 1, 1, 1, 2)]:
		var c := ColorRect.new()
		c.color = GOOD
		c.position = rect.position
		c.size = rect.size
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_temp_box.add_child(c)
	_temp_state = Label.new()
	_temp_state.position = Vector2(bar_x + bw + 4.0, 0)
	_temp_box.add_child(_temp_state)
	_temp_box.size = Vector2(bar_x + bw, 12)


## Panel podpowiedzi: [blok OPONY: napis i pasek temperatury] [tekst]. Blok OPONY tylko przed
## podjazdem do startu (wtedy zastępuje osobny wiersz OPONY).
func _build_hint() -> void:
	_hint_panel = PanelContainer.new()
	_hint_panel.name = "Hint"
	_hint_style = StyleBoxFlat.new()
	_hint_style.bg_color = Color(0.03, 0.02, 0.07, 0.9)
	_hint_style.set_border_width_all(1)
	_hint_style.content_margin_left = HINT_PAD
	_hint_style.content_margin_right = HINT_PAD
	_hint_style.content_margin_top = 0
	_hint_style.content_margin_bottom = 0
	_hint_panel.add_theme_stylebox_override("panel", _hint_style)
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.visible = false
	add_child(_hint_panel)
	# Blok OPONY obok tekstu (napis nad paskiem) albo nad nim (napis obok paska),
	# [method _arrange_hint].
	_hint_box = BoxContainer.new()
	_hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.add_child(_hint_box)
	var row := _hint_box
	_hint_tire = Control.new()
	_hint_tire.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_hint_tire.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hint_tire.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_hint_tire)
	_hint_tire_label = Label.new()
	_hint_tire_label.text = "OPONY"
	_hint_tire.add_child(_hint_tire_label)
	_hint_bar = TextureProgressBar.new()
	_hint_bar.texture_under = preload("res://assets/hud/temp_under.png")
	_hint_bar.texture_progress = preload("res://assets/hud/bar_fill_temp.png")
	_hint_bar.max_value = 1.0
	_hint_bar.step = 0.0
	_hint_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_tire.add_child(_hint_bar)
	for i in 3:
		var c := ColorRect.new()
		c.color = GOOD
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hint_tire.add_child(c)
		_hint_marks.append(c)
	_arrange_hint(false)
	# RichTextLabel: wyróżnione słowa w kolorach (podział wierszy liczy [method wrap_hint]).
	_hint_label = RichTextLabel.new()
	_hint_label.name = "HintText"
	_hint_label.bbcode_enabled = true
	_hint_label.fit_content = true
	_hint_label.scroll_active = false
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.add_theme_color_override("font_shadow_color", Color(0.047, 0.039, 0.07))
	_hint_label.add_theme_constant_override("shadow_offset_x", 1)
	_hint_label.add_theme_constant_override("shadow_offset_y", 1)
	row.add_child(_hint_label)


## Blok OPONY obok tekstu: napis nad paskiem (80x24); nad tekstem: napis, pasek i znaczniki
## w jednym wierszu (jak osobny wiersz OPONY).
func _arrange_hint(tire_top: bool) -> void:
	_hint_box.vertical = tire_top
	_hint_box.add_theme_constant_override("separation", 1 if tire_top else HINT_GAP)
	var bw := float(_hint_bar.texture_under.get_width())
	var bar := Vector2(0, 15)
	if tire_top:
		bar = Vector2(ceilf(_hint_tire_label.get_minimum_size().x) + 3.0, 3)
	_hint_bar.position = bar
	_hint_tire.custom_minimum_size = Vector2(bar.x + bw, 12 if tire_top else 24)
	var x0 := bar.x + roundf(bw * CarPhysics.TEMP_OPT_MIN)
	var x1 := bar.x + roundf(bw * CarPhysics.TEMP_OPT_MAX)
	var y := bar.y - 2.0
	var rects := [Rect2(x0, y, x1 - x0, 1), Rect2(x0, y, 1, 2), Rect2(x1 - 1, y, 1, 2)]
	for i in 3:
		_hint_marks[i].position = rects[i].position
		_hint_marks[i].size = rects[i].size


## Odległość do rywala przy prawej krawędzi toru, nad pasem gracza (prawa część jego pasa
## jest wolna: auto gracza stoi przed środkiem ekranu).
func _build_gap() -> void:
	_gap_box = PanelContainer.new()
	_gap_box.name = "RivalGap"
	var st := StyleBoxFlat.new()
	st.bg_color = BACK
	st.border_color = Color(0.0, 0.0, 0.0, 0.9)
	st.border_width_bottom = 1
	st.content_margin_left = 4
	st.content_margin_right = 4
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


## Okno instrukcji: przyciemnienie sceny i panel na środku bezpiecznego obszaru (w powiększonej
## scenie, więc na telefonie duże). Zamyka je przycisk OK.
func _build_help() -> void:
	_help_layer = Control.new()
	_help_layer.name = "Help"
	_help_layer.visible = false
	_help_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_help_layer)
	_help_dim = ColorRect.new()
	_help_dim.color = Color(0.02, 0.02, 0.06, 0.66)
	_help_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_layer.add_child(_help_dim)
	_help_panel = PanelContainer.new()
	_help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_layer.add_child(_help_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	_help_panel.add_child(v)
	var t := Label.new()
	t.text = "INSTRUKCJA"
	t.theme_type_variation = &"TitleLabel"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.modulate = YELLOW
	v.add_child(t)
	_help_steps = Label.new()
	_help_steps.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_help_steps)
	_help_extra = Label.new()
	_help_extra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help_extra.modulate = Color(0.75, 0.75, 0.85)
	v.add_child(_help_extra)
	_help_ok = Button.new()
	_help_ok.name = "HelpOk"
	_help_ok.text = "OK"
	_help_ok.theme_type_variation = &"PrimaryButton"
	_help_ok.add_theme_font_size_override("font_size", 12)
	_help_ok.set_meta(&"no_touch_min", true)
	_help_ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_help_ok.focus_mode = Control.FOCUS_ALL
	_help_ok.pressed.connect(func() -> void: help_closed.emit())
	v.add_child(_help_ok)


## Pauza: przyciemnienie na cały ekran (także pod wcięciami) i panel zawsze na środku ekranu.
## Warstwa jest top_level (poza powiększeniem sceny) i ma własne powiększenie
## [member PixelScaler.overlay_zoom] ([method _layout_pause]); środek trzyma CenterContainer,
## więc panel nadąża za każdą zmianą rozmiaru okna.
func _build_pause() -> void:
	_pause_layer = Control.new()
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_layer.visible = false
	_pause_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.top_level = true
	add_child(_pause_layer)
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
	_pause_buttons = [resume, retry, garage]
	for b: Button in _pause_buttons:
		b.set_meta(&"no_touch_min", true)
	_layout_pause()


## Warstwa pauzy na cały widok w pikselach powiększonych [member PixelScaler.overlay_zoom] razy;
## przyciski mają co najmniej [member PixelScaler.touch_min] px widoku.
func _layout_pause() -> void:
	if not is_inside_tree():
		return
	var oz := float(PixelScaler.overlay_zoom)
	var view := get_viewport_rect().size
	_pause_layer.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_pause_layer.position = Vector2.ZERO
	_pause_layer.scale = Vector2(oz, oz)
	_pause_layer.size = (view / oz).ceil()
	for b: Button in _pause_buttons:
		b.custom_minimum_size = Vector2(0, ceilf(PixelScaler.touch_min / oz))


func _make_button(parent: Control, text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if primary:
		b.theme_type_variation = &"PrimaryButton"
	parent.add_child(b)
	return b


## Nakładka leży w bezpiecznym obszarze ekranu; tło górnego paska i przyciemnienie okna
## instrukcji sięgają krawędzi ekranu.
func _layout() -> void:
	var w := size.x
	var h := size.y
	var e := edge_insets
	_top_bg.position = Vector2(-e.x, -e.y)
	_top_bg.size = Vector2(w + e.x + e.z, TOP_H + e.y)

	# Przyciski: pauza w prawym rogu, „?” obok (tylko przed startem).
	var b := maxf(TOP_BUTTON, ceilf(touch_min))
	for btn in [_pause_btn, _help_btn]:
		btn.custom_minimum_size = Vector2(b, b)
		btn.size = Vector2(b, b)
	_pause_btn.position = Vector2(w - b, 0)
	_help_btn.position = Vector2(w - 2.0 * b - 3.0, 0)

	# Stoper przed przyciskami, paski i nazwy z lewej (dwa wiersze, Rev Pixel 12).
	var tx := floorf(w - 2.0 * b - 3.0 - 4.0 - _timer_lcd.size.x)
	_timer_lcd.position = Vector2(tx, 2)
	_bar_player.position = Vector2(2, 1)
	_bar_rival.position = Vector2(2, 11)
	var names_x := _bar_player.position.x + _bar_player.size.x + 4.0
	var names_end := tx - 4.0
	_mode_label.size = Vector2.ZERO
	var mode_w := _mode_label.get_minimum_size().x
	_mode_label.visible = _mode_label.text != "" and names_end - names_x - mode_w - 8.0 >= 120.0
	if _mode_label.visible:
		names_end -= mode_w + 8.0
		_mode_label.position = Vector2(names_end + 8.0, 2)
	_name_player.position = Vector2(names_x, 0)
	_name_rival.position = Vector2(names_x, 8)
	for l in [_name_player, _name_rival]:
		l.clip_text = true
		l.size = Vector2(maxf(0.0, names_end - names_x), 12)

	# Choinka tuż za linią startu (przód auta gracza stoi na niej po podjeździe), słupek na
	# dalszym pasie; na niskim ekranie telefonu pod samym paskiem górnym.
	var road_top := size.y - Dashboard.HEIGHT - TrackView.ROAD_H
	tree.position = Vector2(floorf(car_x + 56.0), maxf(TOP_H + 1, road_top + 31.0 - tree.size.y))
	# Pasek opon pod paskiem górnym, z lewej (auta stoją dalej w prawo, przyciski biegów niżej).
	_temp_box.position = Vector2(3, TOP_H + 3)
	_layout_gap()
	_layout_texts()
	_layout_help()


## Najwyższy panel podpowiedzi: do górnej krawędzi toru (podpowiedź nad torem), ale co najmniej
## dwa wiersze czcionki 12 (niski ekran telefonu: tor zaczyna się tuż pod paskiem górnym)
## i nigdy na przyciskach biegów.
func hint_max_height() -> float:
	var top := TOP_H + 1.0
	var road_top := size.y - Dashboard.HEIGHT - TrackView.ROAD_H
	var shift_top := size.y - Dashboard.HEIGHT - Dashboard.SHIFT_SIZE.y - Dashboard.SHIFT_GAP
	return minf(maxf(28.0, road_top - top - 1.0), shift_top - top - 1.0)


## Tekst podpowiedzi bez znaczników (tak, jak go widać, w jednym wierszu).
static func hint_plain(text: String) -> String:
	var out := text.replace("|", " ").replace("^", " ")
	for mark in HINT_MARKS:
		out = out.replace(mark, "")
	return out


## Wiersze podpowiedzi o szerokości najwyżej [param max_w] px ([param text] bez znaczników
## kolorów): cały tekst w jednym wierszu, jeśli się mieści; inaczej podział w miejscach „|”,
## jeśli każda część się mieści; inaczej zawijanie słowami („^” nie łamie wiersza).
static func wrap_hint(font: Font, text: String, max_w: float, font_size: int) -> PackedStringArray:
	var whole := text.replace("|", " ")
	if _text_w(font, whole, font_size) <= max_w:
		return PackedStringArray([whole])
	var parts := text.split("|")
	if parts.size() > 1:
		var fits := true
		for part in parts:
			fits = fits and _text_w(font, part, font_size) <= max_w
		if fits:
			return parts
	var lines := PackedStringArray()
	var cur := ""
	for word in whole.split(" "):
		var cand := word if cur == "" else cur + " " + word
		if cur != "" and _text_w(font, cand, font_size) > max_w:
			lines.append(cur)
			cur = word
		else:
			cur = cand
	if cur != "":
		lines.append(cur)
	return lines


static func _text_w(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text.replace("^", " "), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## BBCode podpowiedzi: wiersze z [method wrap_hint] i kolory ze znaczników [constant HINT_MARKS].
static func hint_bbcode(font: Font, text: String, max_w: float, font_size: int) -> Array:
	var chars := ""
	var cols: Array[String] = []
	var cur := ""
	for ch in text:
		if HINT_MARKS.has(ch):
			cur = "" if cur == HINT_MARKS[ch] else str(HINT_MARKS[ch])
			continue
		chars += ch
		cols.append(cur)
	var lines := wrap_hint(font, chars, max_w, font_size)
	var whole := chars.replace("|", " ")
	var out := PackedStringArray()
	var at := 0
	for line in lines:
		var bb := ""
		var open := ""
		for i in range(at, at + line.length()):
			if cols[i] != open:
				if open != "":
					bb += "[/color]"
				if cols[i] != "":
					bb += "[color=#%s]" % cols[i]
				open = cols[i]
			bb += " " if whole[i] == "^" else whole[i]
		if open != "":
			bb += "[/color]"
		out.append(bb)
		at += line.length() + 1
	return [out, lines.size()]


## Panel podpowiedzi w stałym miejscu (lewy górny róg toru). Szerokość do prawej krawędzi albo
## do choinki (gdy stoi na wysokości panelu); czcionka 24, gdy tekst się mieści w wysokości
## [method hint_max_height], inaczej 12 (odstęp wierszy 1 px, na niskim ekranie 0).
func _layout_hint() -> void:
	if not _hint_panel.visible:
		return
	var top := TOP_H + 1.0
	var max_h := hint_max_height()
	var full := size.x - 2.0
	var beside_tree := minf(full, tree.position.x - 4.0) if tree.visible else full
	# Od największej czcionki: 24 w najwyżej dwóch wierszach (blok OPONY obok tekstu albo nad
	# nim), inaczej 12. Szerokość do prawej krawędzi, a gdy panel sięga choinki, do choinki.
	var options := [[24, false], [24, true], [12, false]] if _hint_tire.visible else [[24, false], [12, false]]
	for i in options.size():
		var last := i == options.size() - 1
		for right: float in [full, beside_tree]:
			var lines := _fit_hint(int(options[i][0]), bool(options[i][1]), right, max_h)
			var ps := _hint_panel.get_combined_minimum_size()
			if tree.visible and right > beside_tree and top + ps.y > tree.position.y:
				continue
			if last or (lines <= 2 and ps.y <= max_h):
				_hint_panel.size = Vector2.ZERO
				_hint_panel.size = ps
				_hint_panel.position = Vector2(2.0, top)
				_fit_hint_box()
				_fit_hint_box.call_deferred()
				return


## Wnętrze panelu od razu w jego rozmiarze i ułożone. Kontenery same układają dzieci dopiero
## pod koniec klatki, a próby większych czcionek w [method _layout_hint] potrafiły zostawić
## wnętrze wyższe od panelu (tekst rysował się wtedy pod ramką).
func _fit_hint_box() -> void:
	var ps := _hint_panel.size
	_hint_box.size = Vector2.ZERO
	_hint_box.position = Vector2(HINT_PAD, 0.0)
	_hint_box.size = Vector2(ps.x - 2.0 * HINT_PAD, ps.y)
	_hint_box.notification(Container.NOTIFICATION_SORT_CHILDREN)


## Tekst podpowiedzi czcionką [param fs] w panelu do [param right]; zwraca liczbę wierszy.
func _fit_hint(fs: int, tire_top: bool, right: float, max_h: float) -> int:
	_arrange_hint(tire_top)
	var tire_w := 0.0
	if _hint_tire.visible and not tire_top:
		tire_w = _hint_tire.custom_minimum_size.x + HINT_GAP
	var text_w := maxf(40.0, right - 2.0 - 2.0 - 2.0 * HINT_PAD - tire_w)
	var bb := hint_bbcode(_hint_label.get_theme_font("normal_font"), _hint_text, text_w, fs)
	var n := int(bb[1])
	var spacing := 0
	if fs == 12:
		spacing = 1 if n * 13 + 1 <= max_h else 0
	_hint_label.add_theme_font_size_override("normal_font_size", fs)
	_hint_label.add_theme_constant_override("line_separation", spacing)
	_hint_label.text = "\n".join(bb[0])
	return n


func _layout_gap() -> void:
	var dash_top := size.y - Dashboard.HEIGHT
	var ground := dash_top - TrackView.ROAD_H + TrackView.NEAR_GROUND
	_gap_box.size = Vector2.ZERO
	var s := _gap_box.get_combined_minimum_size()
	_gap_box.size = s
	_gap_box.position = Vector2(floorf(size.x - s.x - 2.0), ground - s.y - 4.0)


## Duży komunikat pod paskiem górnym, mniejszy pod nim (przed startem pod paskiem OPONY).
## Oba na środku wolnego pasa: po lewej stronie choinki, gdy ją widać; mniejszy omija też
## przyciski biegów i odległość do rywala, gdy leży na ich wysokości (niski ekran telefonu).
func _layout_texts() -> void:
	_layout_hint()
	if _hint_panel.visible:
		_layout_texts_below_hint()
		return
	_set_ribbon_font(24)
	var region := Vector2(0.0, size.x)
	var sub_y := TOP_H + 16.0 if _temp_box.visible else TOP_H + 30.0
	if tree.visible and tree.position.y < sub_y + 13.0:
		region.y = tree.position.x - 4.0
	_ribbon.size = Vector2.ZERO
	var rs := _ribbon.get_combined_minimum_size()
	_ribbon.size = rs
	_ribbon.position = Vector2(floorf(region.x + (region.y - region.x - rs.x) / 2.0), TOP_H + 3)
	_place_sub(region, sub_y)


## Z podpowiedzią: duży komunikat tuż pod panelem podpowiedzi (czcionka 24, gdy nie sięga
## przycisków biegów i mieści się obok choinki, inaczej 12), mniejszy pod nim (albo pod panelem,
## gdy dużego nie ma).
func _layout_texts_below_hint() -> void:
	var y := _hint_panel.position.y + _hint_panel.size.y + 1.0
	var shift_top := size.y - Dashboard.HEIGHT - Dashboard.SHIFT_SIZE.y - Dashboard.SHIFT_GAP
	var region := Vector2(0.0, size.x)
	if tree.visible and tree.position.y < y + 26.0:
		region.y = tree.position.x - 4.0
	_set_ribbon_font(24)
	_ribbon.size = Vector2.ZERO
	var rs := _ribbon.get_combined_minimum_size()
	if y + rs.y > shift_top or rs.x > region.y - region.x:
		_set_ribbon_font(12)
		_ribbon.size = Vector2.ZERO
		rs = _ribbon.get_combined_minimum_size()
	var ribbon_region := region
	if y + rs.y > shift_top:
		ribbon_region.x = Dashboard.LEFT_W + 4.0
	_ribbon.size = rs
	_ribbon.position = Vector2(floorf(ribbon_region.x
		+ (ribbon_region.y - ribbon_region.x - rs.x) / 2.0), y)
	var sub_y := y + rs.y + 1.0 if _ribbon.modulate.a > 0.0 else y
	_place_sub(region, sub_y)


func _set_ribbon_font(fs: int) -> void:
	_message.add_theme_font_size_override("font_size", fs)
	_ribbon_style.content_margin_left = 8 if fs >= 24 else 4
	_ribbon_style.content_margin_right = _ribbon_style.content_margin_left


## Mniejszy komunikat na wysokości [param sub_y], na środku pasa [param region] (omija przyciski
## biegów i odległość do rywala, gdy leży na ich wysokości).
func _place_sub(region: Vector2, sub_y: float) -> void:
	var shift_top := size.y - Dashboard.HEIGHT - Dashboard.SHIFT_SIZE.y - Dashboard.SHIFT_GAP
	if sub_y + 13.0 > shift_top:
		region.x = Dashboard.LEFT_W + 4.0
	if _gap_box.visible and sub_y + 13.0 > _gap_box.position.y:
		region.y = minf(region.y, _gap_box.position.x - 4.0)
	_sub.position = Vector2(region.x, sub_y)
	_sub.size = Vector2(maxf(0.0, region.y - region.x), 12)
	_update_sub_back()


func _update_sub_back() -> void:
	var tw := _sub.get_theme_font("font").get_string_size(_sub.text, HORIZONTAL_ALIGNMENT_LEFT,
		-1, _sub.get_theme_font_size("font_size")).x
	_sub_back.visible = _sub.text != "" and _sub.visible
	_sub_back.size = Vector2(ceilf(tw) + 10.0, 12)
	_sub_back.position = Vector2(_sub.position.x + floorf((_sub.size.x - _sub_back.size.x) / 2.0),
		_sub.position.y + 1.0)


func _layout_help() -> void:
	var e := edge_insets
	_help_layer.position = Vector2.ZERO
	_help_layer.size = size
	_help_dim.position = Vector2(-e.x, -e.y)
	_help_dim.size = size + Vector2(e.x + e.z, e.y + e.w)
	var text_w := clampf(size.x - 28.0, 160.0, 300.0)
	_help_steps.custom_minimum_size = Vector2(text_w, 0)
	_help_extra.custom_minimum_size = Vector2(text_w, 0)
	_help_extra.visible = _help_extra.text != ""
	_help_ok.custom_minimum_size = Vector2(64, maxf(TOP_BUTTON, ceilf(touch_min)))
	_help_panel.size = Vector2.ZERO
	var ps := _help_panel.get_combined_minimum_size()
	if ps.y > size.y and _help_extra.visible:
		# Niski ekran: opis klawiatury i myszy się nie mieści, zostają same kroki.
		_help_extra.visible = false
		_help_panel.size = Vector2.ZERO
		ps = _help_panel.get_combined_minimum_size()
	_help_panel.size = ps
	_help_panel.position = ((size - ps) / 2.0).floor()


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


## Układ od sceny wyścigu: wcięcia i minimum dotykowe w pikselach sceny, środek auta gracza.
func set_screen(insets: Vector4, touch_px: float, player_x: float) -> void:
	edge_insets = insets
	touch_min = touch_px
	car_x = player_x
	_layout()
	if _pause_layer:
		_layout_pause()


func set_progress(player_frac: float, rival_frac: float) -> void:
	_bar_player.value = clampf(player_frac, 0.0, 1.0)
	_bar_rival.value = clampf(rival_frac, 0.0, 1.0)


func set_timer(t: float) -> void:
	_timer_label.text = "%.3f" % maxf(t, 0.0)


func set_temp(temp: float) -> void:
	_temp_bar.value = temp
	_hint_bar.value = temp
	if temp < CarPhysics.TEMP_OPT_MIN:
		_temp_state.text = "ZIMNE"
		_temp_state.modulate = COLD
	elif temp <= CarPhysics.TEMP_OPT_MAX:
		_temp_state.text = "OK"
		_temp_state.modulate = GOOD
	else:
		_temp_state.text = "ZA GORĄCE"
		_temp_state.modulate = HOT
	var state_w := ceilf(_temp_state.get_minimum_size().x) if _temp_state.text != "" else 0.0
	_temp_back.size = Vector2(_temp_state.position.x + state_w + 6.0, 14)


## Pasek OPONY (do startu). Gdy widać podpowiedź, pasek jest w jej panelu, a nie w osobnym wierszu.
func set_temp_visible(on: bool) -> void:
	_temp_wanted = on
	_update_temp_row()


func _update_temp_row() -> void:
	var on := _temp_wanted and not _hint_panel.visible
	if _temp_box.visible != on:
		_temp_box.visible = on
		_layout_texts()


## Podpowiedź w stałym miejscu ("" = bez podpowiedzi). [param kind]: "step" (krok), "hot"
## (za gorące opony), "cold" (zimne opony); [param tire] = blok OPONY w panelu. „|” w tekście
## to miejsce podziału na dwa wiersze, gdy całość się nie mieści.
func set_hint(text: String, kind: String = "step", tire: bool = false) -> void:
	var colors: Array = HINT_COLORS.get(kind, HINT_COLORS["step"])
	var vis := text != ""
	if vis == _hint_panel.visible and text == _hint_text and tire == _hint_tire.visible \
			and _hint_style.border_color == colors[0]:
		return
	_hint_text = text
	_hint_panel.visible = vis
	_hint_tire.visible = tire
	_hint_style.border_color = colors[0]
	_hint_label.add_theme_color_override("default_color", colors[1])
	_update_temp_row()
	_layout_texts()


## Tekst podpowiedzi tak, jak jest wyświetlany (z podziałem wierszy, bez kolorów), "" = brak.
func hint_shown() -> String:
	return _hint_label.get_parsed_text() if _hint_panel.visible else ""


## Odległość do rywala [m] (dodatnia = rywal z przodu); [param on] = pokaż (po starcie,
## gdy choinka już zniknęła).
func set_gap(meters: float, on: bool) -> void:
	_gap_on = on
	var vis := on and not tree.visible
	if _gap_box.visible != vis:
		_gap_box.visible = vis
		_layout_texts()
	if not on:
		return
	var d := roundi(absf(meters))
	var text := "%d m ▶" % d if meters >= 0.5 else ("◀ %d m" % d if meters <= -0.5 else "0 m")
	if text != _gap_label.text:
		_gap_label.text = text
		_gap_label.modulate = RIVAL_AHEAD if meters >= 0.5 else (GOOD if meters <= -0.5 else Color.WHITE)
		_layout_gap()
		_layout_texts()


## Przycisk „?” w pasku górnym (przed startem).
func set_help_available(on: bool) -> void:
	_help_btn.visible = on


## Okno instrukcji: kroki i (na komputerze) opis klawiatury i myszy.
func show_help(steps: String, extra: String = "") -> void:
	_help_steps.text = steps
	_help_extra.text = extra
	_help_layer.visible = true
	_layout_help()
	if _help_ok.is_inside_tree() and _help_ok.focus_mode != Control.FOCUS_NONE:
		_help_ok.grab_focus()


func hide_help() -> void:
	_help_layer.visible = false
	if _help_ok.has_focus():
		_help_ok.release_focus()


func is_help_visible() -> bool:
	return _help_layer.visible


func set_tree_visible(on: bool) -> void:
	if tree.visible != on:
		tree.visible = on
		_gap_box.visible = _gap_on and not on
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
	_layout_texts()
	_message_tween.tween_interval(duration)
	_message_tween.tween_property(_ribbon, "modulate:a", 0.0, 0.25)
	_message_tween.tween_callback(_layout_texts)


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
