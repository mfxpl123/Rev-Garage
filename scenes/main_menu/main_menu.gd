extends Control
## Menu główne: logo, przyciski ekranów, pasek walut, jadące auto na tle miasta.
##
## Na telefonie i tablecie (układ kompaktowy, [CompactLayout]) logo i auto w skali 2 stoją
## w lewej kolumnie, a przyciski wypełniają prawą kolumnę na całą wysokość ekranu.

## Przycisk otwiera scenę, jeśli istnieje (inaczej komunikat o kolejnym etapie).
## WYŚCIG prowadzi do garażu, gdzie wybiera się tryb (Drag uruchamia wyścig).
const SCREENS := {
	"race": "res://scenes/garage/garage.tscn",
	"garage": "res://scenes/garage/garage.tscn",
	"dealer": "res://scenes/dealer/dealer.tscn",
	"parts": "res://scenes/parts_shop/parts_shop.tscn",
	"options": "res://scenes/options/options.tscn",
}

## Napis na przycisku sklepu części, gdy kolumna przycisków jest za wąska na pełną nazwę.
const PARTS_SHORT := "CZĘŚCI"

var _toast_tween: Tween

@onready var _toast: PanelContainer = $Toast
@onready var _toast_label: Label = $Toast/Label
@onready var _city: CityBackground = $CityBackground
@onready var _logo: TextureRect = $Logo
@onready var _buttons: VBoxContainer = $Buttons
@onready var _parts: Button = $Buttons/Parts
@onready var _version: Label = $Version
@onready var _scene_sep := _buttons.get_theme_constant(&"separation")


func _ready() -> void:
	PixelScaler.fit_screen(self, [$CityBackground])
	$Buttons/Race.pressed.connect(_open.bind("race"))
	$Buttons/Garage.pressed.connect(_open.bind("garage"))
	$Buttons/Dealer.pressed.connect(_open.bind("dealer"))
	$Buttons/Parts.pressed.connect(_open.bind("parts"))
	$Buttons/Options.pressed.connect(_open.bind("options"))
	$Version.text = "v%s" % ProjectSettings.get_setting("application/config/version", "0.1.0")
	_toast.modulate.a = 0.0
	resized.connect(_layout)
	_layout()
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


## Układ ze sceny (komputer) albo kompaktowy (telefon, tablet: bezpieczny obszar < 480x270).
func _layout() -> void:
	var parts_full := "SKLEP CZĘŚCI"
	if not CompactLayout.is_compact(size):
		for c: Control in [_logo, _buttons, _version, _toast]:
			CompactLayout.restore(c)
		for b: Control in _buttons.get_children():
			CompactLayout.restore(b)
		_buttons.add_theme_constant_override(&"separation", _scene_sep)
		_parts.text = parts_full
		_toast_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		_city.car_scale = 1
		_city.car_center_x = -1.0
		_city.moon_position = Vector2(-1, -1)
		_city.relayout()
		return
	var top := float(CompactLayout.TOP)
	var margin := 4.0 if size.x < 420.0 else 8.0
	var logo_w := _logo.texture.get_width() + 8.0
	# Kolumna przycisków: pełna nazwa sklepu, gdy obok mieści się logo; inaczej krótsza.
	_parts.text = parts_full
	var bw := _buttons_width()
	if size.x - margin - bw < logo_w:
		_parts.text = PARTS_SHORT
		bw = _buttons_width()
	bw = maxf(bw, 140.0)
	var col_h := CompactLayout.fill_column(_buttons, _buttons.get_children(), size.y - top - 2.0)
	CompactLayout.place(_buttons, Rect2(size.x - margin - bw, top, bw, col_h))
	# Lewa kolumna: logo u góry, pod nim auto w skali 2 na ulicy.
	var left_w := size.x - margin - bw - 4.0
	var logo_size := _logo.texture.get_size()
	var logo_pos := Vector2(floorf((left_w - logo_size.x) / 2.0), top + 4.0)
	CompactLayout.place(_logo, Rect2(logo_pos, logo_size))
	var screen_x := PixelScaler.insets.x
	_city.car_scale = 2 if left_w >= 200.0 else 1
	_city.car_center_x = screen_x + floorf(left_w / 2.0)
	_city.moon_position = Vector2(screen_x + left_w - 42.0, logo_pos.y + logo_size.y + 6.0)
	_city.relayout()
	var vw := _version.get_minimum_size()
	CompactLayout.place(_version, Rect2(Vector2(logo_pos.x + logo_size.x - vw.x,
		logo_pos.y + logo_size.y + 1.0), vw))
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	CompactLayout.place(_toast, Rect2(4.0, logo_pos.y + logo_size.y + 14.0, left_w - 8.0, 20.0))


func _buttons_width() -> float:
	var w := 0.0
	for b: Control in _buttons.get_children():
		b.size = Vector2.ZERO
		w = maxf(w, b.get_combined_minimum_size().x)
	return ceilf(w)


func show_toast(text: String, duration: float = 1.6) -> void:
	_toast_label.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.12)
	_toast_tween.tween_interval(duration)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.3)
