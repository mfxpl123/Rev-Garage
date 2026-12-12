class_name CloudLoginButton
extends Button
## Przycisk „ZALOGUJ PRZEZ GOOGLE” (i później innych dostawców, [member provider]).
##
## W przeglądarce okno logowania otwiera strona już w obsłudze dotknięcia (web/shell.html,
## rgAuth.setZone): przycisk co klatkę podaje stronie swój prostokąt w pikselach canvasu,
## dopóki jest widoczny i włączony. Safari blokuje okna otwarte później, a Godot obsługuje
## dotyk dopiero w następnej klatce. Sam sygnał pressed tylko ustawia stan „Logowanie…”
## (i jest zapasowym wywołaniem, np. w Chrome).

## Klucz dostawcy z CloudSave.PROVIDERS.
var provider := "google"

var _zone := Rect2()


func _ready() -> void:
	text = "ZALOGUJ PRZEZ %s" % CloudSave.provider_name(provider).to_upper()
	theme_type_variation = &"PrimaryButton"
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size.y = 28.0
	pressed.connect(_on_pressed)


func _on_pressed() -> void:
	AudioManager.play_ui(&"click")
	CloudSave.sign_in(provider)


func _process(_delta: float) -> void:
	var r := Rect2()
	if is_visible_in_tree() and not disabled and _visible_alpha() > 0.5:
		var xf := get_viewport().get_final_transform() * get_global_transform_with_canvas()
		r = xf * Rect2(Vector2.ZERO, size)
	if r != _zone:
		_zone = r
		CloudSave.web_set_zone(get_instance_id(), provider, r)


func _exit_tree() -> void:
	if _zone.has_area():
		_zone = Rect2()
		CloudSave.web_set_zone(get_instance_id(), provider, Rect2())


## Przezroczystość z rodziców (okno pojawia się i znika płynnie).
func _visible_alpha() -> float:
	var a := 1.0
	var n: Node = self
	while n is CanvasItem:
		a *= (n as CanvasItem).modulate.a
		n = n.get_parent()
	return a
