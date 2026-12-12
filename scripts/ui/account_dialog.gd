class_name AccountDialog
extends Control
## Okno konta: logowanie (zapis w chmurze), wylogowanie i usunięcie konta z danymi.
##
## Tryby:
## - "account": z Opcji (przycisk w wierszu „Konto”);
## - "offer": jednorazowa propozycja po wygranej („Zapisz postęp w chmurze…”); po zalogowaniu
##   zamyka się sama.
## Treść zależy od stanu CloudSave (gość, logowanie, zalogowany, ponowne logowanie przy usuwaniu)
## i odświeża się po jego sygnale changed. Okno jak [ConfirmDialog]: na cały ekran, panel na
## środku, Esc i dotknięcie obok zamykają (poza logowaniem i usuwaniem).

signal closed

const TEXT_COLOR := Color(0.82, 0.82, 0.92)
const ERROR_COLOR := Color(1.0, 0.5, 0.42)
const GOOD_COLOR := Color(0.55, 1.0, 0.55)
## Strona z polityką prywatności (w przeglądarce obok gry, w aplikacji pełny adres).
const PRIVACY_URL := "https://rev-garage.pages.dev/prywatnosc.html"

var mode := "account"

var _panel: PanelContainer
var _box: VBoxContainer
var _title: Label
var _body: Label
var _status: Label
var _error: Label
var _rows: VBoxContainer
var _buttons: Array[Button] = []
var _closing := false
var _signed_in_at_open := false


static func open(parent: Node, p_mode := "account") -> AccountDialog:
	var d := AccountDialog.new()
	d.mode = p_mode
	parent.add_child(d)
	return d


func _ready() -> void:
	top_level = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	center.add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 5)
	_panel.add_child(_box)
	_title = _label(&"TitleLabel")
	_title.modulate = Color(1.0, 0.84, 0.25)
	_body = _label()
	_status = _label()
	_status.modulate = TEXT_COLOR
	_error = _label()
	_error.modulate = ERROR_COLOR
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 4)
	_box.add_child(_rows)
	_signed_in_at_open = CloudSave.is_signed_in()
	CloudSave.changed.connect(_rebuild)
	resized.connect(_fit)
	PixelScaler.layout_changed.connect(_fit)
	_rebuild()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)


func _label(variation := &"") -> Label:
	var l := Label.new()
	l.theme_type_variation = variation
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(l)
	return l


## Treść i przyciski według stanu CloudSave.
func _rebuild() -> void:
	if _closing:
		return
	var S := CloudSave.Status
	var st: int = CloudSave.status
	# Propozycja po wygranej: po zalogowaniu okno nie jest już potrzebne.
	if mode == "offer" and CloudSave.is_signed_in() and st != S.SIGNING_IN:
		_close()
		return
	for b in _buttons:
		b.get_parent().remove_child(b)
		b.queue_free()
	_buttons.clear()
	_status.modulate = TEXT_COLOR
	_error.text = CloudSave.last_error
	var buttons: Array[Button] = []
	if st == S.OFF:
		_title.text = "KONTO"
		_body.text = CloudSave.unavailable_reason()
		_status.text = ""
		buttons.append(_button("ZAMKNIJ", _close))
	elif st == S.SIGNING_IN:
		_title.text = "LOGOWANIE"
		_body.text = CloudSave.status_text()
		_status.text = "Okno logowania może otworzyć się w nowej karcie. Po wybraniu konta wróć do gry."
		buttons.append(_button("ANULUJ", CloudSave.cancel_sign_in))
	elif st == S.REAUTH:
		_title.text = "USUWANIE KONTA"
		_body.text = "Żeby usunąć konto, zaloguj się jeszcze raz tym samym kontem (zabezpieczenie Google)."
		_status.text = ""
		buttons.append_array(_login_buttons())
		buttons.append(_button("ANULUJ", CloudSave.cancel_delete))
	elif st == S.DELETING:
		_title.text = "USUWANIE KONTA"
		_body.text = CloudSave.status_text()
		_status.text = ""
	elif st == S.GUEST:
		if mode == "offer":
			_title.text = "ZAPISZ POSTĘP W CHMURZE"
			_body.text = "Zapisz postęp w chmurze, żeby nie stracić go przy zmianie telefonu."
			_status.text = "Logowanie jest opcjonalne: bez niego gra działa jak dotąd."
		else:
			_title.text = "KONTO"
			_body.text = "Grasz jako gość: postęp jest zapisany tylko na tym urządzeniu. " \
				+ "Zaloguj się, żeby zapisywać go w chmurze i przenieść na inny telefon."
			_status.text = ""
		buttons.append_array(_login_buttons())
		buttons.append(_button("NIE TERAZ" if mode == "offer" else "ZAMKNIJ", _close))
		buttons.append(_button("PRYWATNOŚĆ", _open_privacy))
	else:
		# Zalogowany (synchronizacja, zapisany, czeka, brak sieci, wybór zapisu).
		_title.text = "KONTO"
		_body.text = "Zalogowano przez %s:\n%s" % [CloudSave.account_provider_name(), CloudSave.account_email()]
		_status.text = CloudSave.status_text()
		if st == S.SYNCED:
			_status.modulate = GOOD_COLOR
		buttons.append(_button("WYLOGUJ", _ask_sign_out))
		var del := _button("USUŃ KONTO I DANE", _ask_delete)
		del.add_theme_color_override("font_color", ConfirmDialog.DANGER_COLOR)
		del.add_theme_color_override("font_hover_color", ConfirmDialog.DANGER_COLOR.lightened(0.2))
		buttons.append(del)
		buttons.append(_button("ZAMKNIJ", _close))
	_error.visible = _error.text != ""
	_buttons = buttons
	_fit()


func _login_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for p in CloudSave.providers():
		var b := CloudLoginButton.new()
		b.provider = p
		_rows.add_child(b)
		out.append(b)
	return out


func _button(text: String, cb: Callable, variation := &"") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variation
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 28)
	b.pressed.connect(func() -> void:
		AudioManager.play_ui(&"click")
		cb.call())
	_rows.add_child(b)
	return b


## Układ: szerokość panelu według ekranu, przyciski w rzędach (tyle w rzędzie, ile się mieści),
## mniejsze napisy, gdy panel nie mieści się w wysokości (telefon).
## Miejsce na okno: bezpieczny obszar ekranu, gdy okno zajmuje cały widok (zwykle), albo
## własny rozmiar (testy układu w mniejszym prostokącie).
func _area() -> Vector2:
	if not is_inside_tree():
		return Vector2.ZERO
	if size.is_equal_approx(get_viewport_rect().size) or size == Vector2.ZERO:
		return PixelScaler.ui_rect().size
	return size


func _fit() -> void:
	if _panel == null or _closing:
		return
	var area := _area()
	if area.x <= 0.0:
		return
	var panel_w := minf(330.0, area.x - 8.0)
	var inner := panel_w - 12.0
	for l: Label in [_title, _body, _status, _error]:
		l.custom_minimum_size = Vector2(inner, 0)
		l.size.x = inner
		l.update_minimum_size()
	# Kolejne próby: tytuł 24 i przyciski 24, tytuł 12, przyciski 12, bez dopisku pod treścią.
	for variant: Array in [[true, false, true], [false, false, true], [false, true, true], [false, true, false]]:
		_title.theme_type_variation = &"TitleLabel" if variant[0] else &""
		CompactLayout.restyle(_title)
		for b in _buttons:
			if variant[1]:
				b.add_theme_font_size_override("font_size", 12)
			else:
				b.remove_theme_font_size_override("font_size")
			CompactLayout.restyle(b)
		_status.visible = variant[2] and _status.text != ""
		_arrange(inner)
		if _panel.get_combined_minimum_size().y <= area.y - 4.0:
			break
	_panel.custom_minimum_size = Vector2(panel_w, 0)
	_panel.reset_size()


## Przyciski w rzędach: kolejno, dopóki mieszczą się w [param width].
func _arrange(width: float) -> void:
	for row in _rows.get_children():
		if row is HBoxContainer:
			for b in row.get_children():
				row.remove_child(b)
				_rows.add_child(b)
			_rows.remove_child(row)
			row.queue_free()
	var row: HBoxContainer = null
	var used := 0.0
	for b in _buttons:
		if b.get_parent() == _rows:
			_rows.remove_child(b)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var w := b.get_combined_minimum_size().x
		if row == null or used + 6.0 + w > width:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			_rows.add_child(row)
			used = w
		else:
			used += 6.0 + w
		row.add_child(b)
		PixelScaler.fit_touch(b)


func _ask_sign_out() -> void:
	var d := ConfirmDialog.open(self, "WYLOGOWAĆ?",
		"Postęp zostanie na tym urządzeniu, a w chmurze zostanie ostatni zapis. Możesz się zalogować ponownie w każdej chwili.",
		"WYLOGUJ")
	d.confirmed.connect(func() -> void: CloudSave.sign_out())


func _ask_delete() -> void:
	var d := ConfirmDialog.open(self, "USUNĄĆ KONTO?",
		"Usuniemy konto w grze i zapis postępu w chmurze. Postęp na tym urządzeniu zostanie (jako gość).\nTego nie da się cofnąć.",
		"USUŃ", true)
	d.confirmed.connect(func() -> void: CloudSave.delete_account())


func _open_privacy() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.open('prywatnosc.html', '_blank')", true)
	else:
		OS.shell_open(PRIVACY_URL)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_try_close()
		get_viewport().set_input_as_handled()


func _on_dim_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed():
		_try_close()


## Zamknięcie z Esc / obok okna: nie w trakcie logowania ani usuwania (tam jest ANULUJ).
func _try_close() -> void:
	var S := CloudSave.Status
	if CloudSave.status in [S.SIGNING_IN, S.DELETING, S.REAUTH]:
		return
	AudioManager.play_ui(&"click")
	_close()


func _close() -> void:
	if _closing:
		return
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if CloudSave.changed.is_connected(_rebuild):
		CloudSave.changed.disconnect(_rebuild)
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.1)
	t.tween_callback(queue_free)
	closed.emit()


## Teksty przycisków (testy).
func button_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for b in _buttons:
		out.append(b.text)
	return out
