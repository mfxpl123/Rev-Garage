extends Control
## Opcje: dźwięk, wibracje, jednostki prędkości i reset postępu (z potwierdzeniem).
##
## Ustawienia zapisują się od razu (GameState.set_setting). Reset postępu zeruje auta,
## części, waluty, rekordy i poziom rywali; ustawienia zostają.

const MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"

var _toast_tween: Tween
var _units_group := ButtonGroup.new()

@onready var _sound: Button = $Panel/VBox/Grid/Sound
@onready var _vibration: Button = $Panel/VBox/Grid/Vibration
@onready var _kmh: Button = $Panel/VBox/Grid/Units/Kmh
@onready var _mph: Button = $Panel/VBox/Grid/Units/Mph
@onready var _progress: Label = $Panel/VBox/Progress
@onready var _toast: PanelContainer = $Toast
@onready var _toast_label: Label = $Toast/Label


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
	$Panel/VBox/Reset.pressed.connect(_on_reset)
	$Back.pressed.connect(_back)
	_refresh()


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
	var prog: Dictionary = GameState.data["progress"]
	_progress.text = "Auta: %d, rywal: poziom %d, wyścigi: %d, gotówka: %s." % [
		GameState.owned_cars().size(), GameState.rival_level(), int(prog["races"]),
		Economy.format_amount(Economy.get_amount(Economy.CASH))]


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
	var d := ConfirmDialog.open(self, "RESET POSTĘPU?",
		"Stracisz auta, części, gotówkę, rekordy i poziom rywali. Ustawienia zostaną.\nTego nie da się cofnąć.",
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
