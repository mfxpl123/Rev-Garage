extends Control
## Opcje: dźwięk, wibracje, jednostki prędkości, konto (logowanie i zapis w chmurze, okno
## [AccountDialog]: zaloguj, wyloguj, usuń konto i dane) i reset postępu (z potwierdzeniem).
##
## Ustawienia zapisują się od razu (GameState.set_setting). Reset postępu zeruje auta,
## części, waluty, rekordy i poziom rywali; ustawienia zostają.
##
## Układ kompaktowy (telefon, tablet: [CompactLayout]): dźwięk i wibracje w jednym wierszu,
## przyciski jak najwyższe (30–44 px), na dole [RESET POSTĘPU][WRÓĆ]; podsumowanie postępu,
## jeśli się mieści.

const MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"

var _toast_tween: Tween
var _units_group := ButtonGroup.new()
var _compact := false
var _bottom_row: HBoxContainer

@onready var _sound: Button = $Panel/VBox/Grid/Sound
@onready var _vibration: Button = $Panel/VBox/Grid/Vibration
@onready var _kmh: Button = $Panel/VBox/Grid/Units/Kmh
@onready var _mph: Button = $Panel/VBox/Grid/Units/Mph
@onready var _account: Button = $Panel/VBox/Grid/Account
@onready var _progress: Label = $Panel/VBox/Progress
@onready var _toast: PanelContainer = $Toast
@onready var _toast_label: Label = $Toast/Label
@onready var _panel: PanelContainer = $Panel
@onready var _grid: GridContainer = $Panel/VBox/Grid
@onready var _units: HBoxContainer = $Panel/VBox/Grid/Units
@onready var _reset: Button = $Panel/VBox/Reset
@onready var _back_btn: Button = $Back
@onready var _progress_title: Label = $Panel/VBox/ProgressTitle
@onready var _labels: Array[Control] = [$Panel/VBox/Grid/SoundLabel, $Panel/VBox/Grid/VibrationLabel,
	$Panel/VBox/Grid/UnitsLabel, $Panel/VBox/Grid/AccountLabel]


func _ready() -> void:
	PixelScaler.fit_screen(self, [$CityBackground])
	_toast.modulate.a = 0.0
	$Version.text = "v%s" % ProjectSettings.get_setting("application/config/version", "0.1.0")
	_kmh.button_group = _units_group
	_mph.button_group = _units_group
	_sound.toggled.connect(_on_toggle.bind("sound"))
	_vibration.toggled.connect(_on_toggle.bind("vibration"))
	_kmh.pressed.connect(_set_units.bind("kmh"))
	_mph.pressed.connect(_set_units.bind("mph"))
	_reset.pressed.connect(_on_reset)
	_account.pressed.connect(_on_account)
	CloudSave.changed.connect(_refresh)
	GameState.progress_replaced.connect(_refresh)
	_back_btn.pressed.connect(_back)
	_bottom_row = HBoxContainer.new()
	_bottom_row.name = "BottomRow"
	_bottom_row.add_theme_constant_override(&"separation", 6)
	_bottom_row.visible = false
	add_child(_bottom_row)
	move_child(_bottom_row, $TopBar.get_index())
	resized.connect(_layout)
	_refresh()


## Układ ze sceny (komputer) albo kompaktowy (telefon, tablet).
func _layout() -> void:
	if not is_node_ready():
		return
	_compact = CompactLayout.is_compact(size)
	var toggles: Array[Control] = [_sound, _vibration, _kmh, _mph, _account]
	var kept: Array[Control] = [_panel, _units, _reset, _back_btn, $Version, _progress_title, _progress]
	kept.append_array(toggles)
	kept.append_array(_labels)
	if not _compact:
		CompactLayout.move_back([_reset, _back_btn])
		for c in kept:
			CompactLayout.restore(c)
		_grid.columns = 2
		_grid.remove_theme_constant_override(&"h_separation")
		_grid.add_theme_constant_override(&"h_separation", 10)
		_bottom_row.visible = false
		return
	var top := float(CompactLayout.TOP)
	var bottom := size.y - 2.0
	for c: Control in [_sound, _vibration, _units, _kmh, _mph, _account]:
		CompactLayout.keep(c)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for l in _labels:
		CompactLayout.keep(l)
	CompactLayout.show_if($Version, false)
	# Na dole [RESET POSTĘPU][WRÓĆ].
	CompactLayout.move(_reset, _bottom_row)
	CompactLayout.move(_back_btn, _bottom_row)
	CompactLayout.keep(_reset)
	_reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reset.theme_type_variation = &""
	if _bottom_row.get_combined_minimum_size().x > size.x:
		_reset.theme_type_variation = &"SmallButton"
	_bottom_row.visible = true
	var bh := clampf(floorf(size.y * 0.18), 30.0, 44.0)
	for b: Control in [_reset, _back_btn]:
		CompactLayout.set_min_height(b, bh)
	# Pierwszy wariant, który się mieści (z podsumowaniem postępu): ustawienia w trzech wierszach
	# czcionką 24 (tablet), potem dźwięk i wibracje w jednym wierszu z coraz mniejszą czcionką.
	# Przełączniki jak najwyższe (30–44 px). Mierzone z dłuższymi napisami (WYŁĄCZONY), żeby
	# układ nie skakał po przełączeniu.
	var avail := bottom - bh - 3.0 - top
	CompactLayout.wrap_width(_progress, size.x - 12.0)
	CompactLayout.show_if(_progress_title, true)
	CompactLayout.show_if(_progress, true)
	var texts := [_sound.text, _vibration.text, _account.text]
	_sound.text = "WYŁĄCZONY"
	_vibration.text = "WYŁĄCZONE"
	_account.text = _widest(_account, ["ZALOGUJ SIĘ", "ZALOGOWANO"])
	for v: Array in [[2, true, true, 36.0], [4, true, true, 30.0], [4, false, true, 30.0],
			[4, false, false, 30.0]]:
		_grid.columns = v[0]
		_grid.add_theme_constant_override(&"h_separation", 10 if v[0] == 2 else 8)
		for l in _labels:
			l.theme_type_variation = &"TitleLabel" if v[1] else &""
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL if v[0] == 2 else Control.SIZE_FILL
			CompactLayout.restyle(l)
		for b in toggles:
			b.theme_type_variation = &"" if v[2] else &"SmallButton"
			CompactLayout.restyle(b)
		var h := 44.0
		while h > v[3]:
			_set_toggle_height(h)
			if _panel.get_combined_minimum_size().y <= avail:
				break
			h -= 2.0
		_set_toggle_height(h)
		var need := _panel.get_combined_minimum_size()
		if need.x <= size.x and need.y <= avail:
			break
	_sound.text = texts[0]
	_vibration.text = texts[1]
	_account.text = texts[2]
	CompactLayout.fit_optional([_progress, _progress_title], avail,
		func() -> float: return _panel.get_combined_minimum_size().y)
	var panel_h := minf(avail, _panel.get_combined_minimum_size().y)
	CompactLayout.place(_panel, Rect2(0, top + floorf((avail - panel_h) * 0.5), size.x, panel_h))
	CompactLayout.place(_bottom_row, Rect2(0, bottom - bh, size.x, bh))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	_sound.set_pressed_no_signal(bool(GameState.get_setting("sound", true)))
	_vibration.set_pressed_no_signal(bool(GameState.get_setting("vibration", true)))
	_sound.text = "WŁĄCZONY" if _sound.button_pressed else "WYŁĄCZONY"
	_vibration.text = "WŁĄCZONE" if _vibration.button_pressed else "WYŁĄCZONE"
	var mph := str(GameState.get_setting("units", "kmh")) == "mph"
	_kmh.set_pressed_no_signal(not mph)
	_mph.set_pressed_no_signal(mph)
	_refresh_account()
	var prog: Dictionary = GameState.data["progress"]
	_progress.text = "Auta: %d, rywal: poziom %d, wyścigi: %d, gotówka: %s." % [
		GameState.owned_cars().size(), GameState.rival_level(), int(prog["races"]),
		Economy.format_amount(Economy.get_amount(Economy.CASH))]
	_layout()


## Najszerszy z napisów przycisku (układ mierzony z nim nie skacze po zmianie napisu).
static func _widest(b: Button, texts: Array) -> String:
	var font := b.get_theme_font(&"font")
	var fs := b.get_theme_font_size(&"font_size")
	var best := str(texts[0])
	for t: String in texts:
		if font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > font.get_string_size(best,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x:
			best = t
	return best


## Przycisk w wierszu „Konto”: ZALOGUJ SIĘ (gość), ZALOGOWANO (zielony) albo wyszarzony,
## gdy logowania nie ma w tej wersji gry (pokazuje wtedy dlaczego).
func _refresh_account() -> void:
	var signed := CloudSave.is_signed_in()
	_account.text = "ZALOGOWANO" if signed else "ZALOGUJ SIĘ"
	var locked := not CloudSave.is_available()
	_account.remove_theme_color_override("font_color")
	_account.remove_theme_color_override("font_hover_color")
	if locked:
		_account.add_theme_color_override("font_color", Color(0.5, 0.5, 0.56))
		_account.add_theme_color_override("font_hover_color", Color(0.58, 0.58, 0.64))
	elif signed:
		_account.add_theme_color_override("font_color", Color(0.55, 1.0, 0.55))
		_account.add_theme_color_override("font_hover_color", Color(0.7, 1.0, 0.7))


func _on_account() -> void:
	AudioManager.play_ui(&"click")
	AccountDialog.open(self)


func _set_toggle_height(h: float) -> void:
	for b: Control in [_sound, _vibration, _kmh, _mph, _account]:
		b.custom_minimum_size = Vector2(0.0, h)
		PixelScaler.fit_touch(b)


func _on_toggle(on: bool, key: String) -> void:
	AudioManager.play_ui(&"click")
	GameState.set_setting(key, on)
	if key == "vibration" and on:
		Input.vibrate_handheld(40)
	_refresh()


func _set_units(units: String) -> void:
	AudioManager.play_ui(&"click")
	GameState.set_setting("units", units)
	_refresh()


func _on_reset() -> void:
	AudioManager.play_ui(&"click")
	# Zalogowany gracz: zapis w chmurze idzie za urządzeniem, więc reset obejmuje też chmurę.
	var where := " (także w chmurze)" if CloudSave.is_signed_in() else ""
	var d := ConfirmDialog.open(self, "RESET POSTĘPU?",
		"Stracisz auta, części, gotówkę, rekordy i poziom rywali%s. Ustawienia zostaną.\nTego nie da się cofnąć." % where,
		"RESETUJ", true)
	d.confirmed.connect(_do_reset)


func _do_reset() -> void:
	GameState.reset_progress()
	_refresh()
	_show_toast("Postęp wyzerowany. Zaczynasz od nowa.")


func _back() -> void:
	AudioManager.play_ui(&"click")
	get_tree().change_scene_to_file(MENU_SCENE)


func _show_toast(text: String) -> void:
	_toast_label.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.12)
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.3)
