class_name ConfirmDialog
extends Control
## Okno potwierdzenia nad bieżącym ekranem: tytuł, opis i dwa przyciski.
##
## Anulowanie: przycisk po lewej, Esc/wstecz albo dotknięcie obok okna.
## Użycie:
##   var d := ConfirmDialog.open(self, "SPRZEDAĆ AUTO?", "Opis…", "SPRZEDAJ")
##   d.confirmed.connect(_sell)

signal confirmed
signal cancelled

const DANGER_COLOR := Color(1.0, 0.42, 0.38)

var title := ""
var message := ""
var confirm_text := "TAK"
var cancel_text := "ANULUJ"
## Czerwony tytuł i przycisk potwierdzenia (np. reset postępu).
var danger := false

var confirm_button: Button
var cancel_button: Button
var _closing := false


static func open(parent: Node, p_title: String, p_message: String, p_confirm: String = "TAK",
		p_danger: bool = false) -> ConfirmDialog:
	var d := ConfirmDialog.new()
	d.title = p_title
	d.message = p_message
	d.confirm_text = p_confirm
	d.danger = p_danger
	parent.add_child(d)
	return d


func _ready() -> void:
	# Na cały ekran (także pod wcięciami), okno zawsze na środku ekranu.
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
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(272, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	var head := Label.new()
	head.theme_type_variation = &"TitleLabel"
	head.text = title
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if danger:
		head.modulate = DANGER_COLOR
	box.add_child(head)
	var body := Label.new()
	body.text = message
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.custom_minimum_size = Vector2(256, 0)
	box.add_child(body)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	cancel_button = Button.new()
	cancel_button.text = cancel_text
	cancel_button.custom_minimum_size = Vector2(110, 28)
	cancel_button.focus_mode = Control.FOCUS_NONE
	cancel_button.pressed.connect(_cancel)
	row.add_child(cancel_button)
	confirm_button = Button.new()
	confirm_button.theme_type_variation = &"PrimaryButton"
	confirm_button.text = confirm_text
	confirm_button.custom_minimum_size = Vector2(110, 28)
	confirm_button.focus_mode = Control.FOCUS_NONE
	if danger:
		confirm_button.add_theme_color_override("font_color", DANGER_COLOR)
		confirm_button.add_theme_color_override("font_hover_color", DANGER_COLOR.lightened(0.2))
	confirm_button.pressed.connect(_confirm)
	row.add_child(confirm_button)

	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_cancel()
		get_viewport().set_input_as_handled()


func _on_dim_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed():
		_cancel()


func _confirm() -> void:
	if _closing:
		return
	AudioManager.play_ui(&"click")
	_close()
	confirmed.emit()


func _cancel() -> void:
	if _closing:
		return
	AudioManager.play_ui(&"click")
	_close()
	cancelled.emit()


func _close() -> void:
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.1)
	t.tween_callback(queue_free)
