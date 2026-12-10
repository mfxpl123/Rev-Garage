extends Control
## Menu główne: logo, przyciski ekranów, pasek walut, jadące auto na tle miasta.

## Przycisk otwiera scenę, jeśli istnieje (inaczej komunikat o kolejnym etapie).
## WYŚCIG prowadzi do garażu, gdzie wybiera się tryb (Drag uruchamia wyścig).
const SCREENS := {
	"race": "res://scenes/garage/garage.tscn",
	"garage": "res://scenes/garage/garage.tscn",
	"dealer": "res://scenes/dealer/dealer.tscn",
	"parts": "res://scenes/parts_shop/parts_shop.tscn",
	"options": "res://scenes/options/options.tscn",
}

var _toast_tween: Tween

@onready var _toast: PanelContainer = $Toast
@onready var _toast_label: Label = $Toast/Label


func _ready() -> void:
	PixelScaler.fit_screen(self, [$CityBackground])
	$Buttons/Race.pressed.connect(_open.bind("race"))
	$Buttons/Garage.pressed.connect(_open.bind("garage"))
	$Buttons/Dealer.pressed.connect(_open.bind("dealer"))
	$Buttons/Parts.pressed.connect(_open.bind("parts"))
	$Buttons/Options.pressed.connect(_open.bind("options"))
	$Version.text = "v%s" % ProjectSettings.get_setting("application/config/version", "0.1.0")
	_toast.modulate.a = 0.0
	if GameState.cars_replaced_refund >= 0:
		_show_cars_replaced(GameState.cars_replaced_refund)
		GameState.cars_replaced_refund = -1


## Komunikat po wczytaniu zapisu sprzed wymiany aut.
func _show_cars_replaced(refund: int) -> void:
	var text := "Nowe auta w grze! Twoje auto to teraz %s." % CarDB.display_name(CarDB.STARTER)
	if refund > 0:
		text += "\nZa pozostałe auta dostajesz %s." % Economy.format_amount(refund)
	show_toast(text, 4.0)


func _open(screen: String) -> void:
	AudioManager.play_ui(&"click")
	# Z przycisku WYŚCIG garaż od razu podświetla wybór trybu.
	GameState.highlight_modes = screen == "race"
	# Sklep części otwarty z menu wraca do menu (także przez hamownię).
	GameState.shop_back_scene = ""
	GameState.dyno_back_scene = ""
	GameState.dealer_back_scene = ""
	var path: String = SCREENS[screen]
	if ResourceLoader.exists(path):
		get_tree().change_scene_to_file(path)
	else:
		show_toast("Ten ekran pojawi się w kolejnym etapie.")


func show_toast(text: String, duration: float = 1.6) -> void:
	_toast_label.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.12)
	_toast_tween.tween_interval(duration)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.3)
