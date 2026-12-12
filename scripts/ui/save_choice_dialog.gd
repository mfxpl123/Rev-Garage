class_name SaveChoiceDialog
extends Control
## Okno wyboru zapisu po zalogowaniu: na urządzeniu i w chmurze są różne postępy.
## Dwie kolumny (gotówka, wyścigi, auta z rekordami, czas zapisu) i „ZOSTAW TEN” pod każdą;
## drugi zapis zostaje zastąpiony (kopia na urządzeniu na wszelki wypadek: CloudSave).
## „WYLOGUJ” rezygnuje z logowania (nic się nie zmienia). Pokazuje je nakładka CloudSave.

const HEAD_COLOR := Color(1.0, 0.84, 0.25)
const DIM_COLOR := Color(0.72, 0.72, 0.84)

## Dane z CloudSave.choice: {"local", "cloud"} (CloudSync.summary), "local_time", "cloud_time".
var data := {}

var _panel: PanelContainer
var _title: Label
var _note: Label
var _columns: HBoxContainer
var _cols: Array[VBoxContainer] = []
var _keep_buttons: Array[Button] = []
var _logout: Button
var _closing := false


func setup(choice: Dictionary) -> void:
	data = choice


func is_save_choice() -> bool:
	return true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_panel.add_child(box)
	_title = Label.new()
	_title.text = "KTÓRY POSTĘP ZOSTAWIĆ?"
	_title.theme_type_variation = &"TitleLabel"
	_title.modulate = HEAD_COLOR
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_note = Label.new()
	_note.text = "Na tym urządzeniu i w chmurze są różne postępy. Drugi zostanie zastąpiony."
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.modulate = DIM_COLOR
	box.add_child(_note)
	_columns = HBoxContainer.new()
	_columns.add_theme_constant_override("separation", 6)
	box.add_child(_columns)
	_add_column("NA TYM URZĄDZENIU", data.get("local", {}), str(data.get("local_time", "")), true)
	_add_column("W CHMURZE", data.get("cloud", {}), str(data.get("cloud_time", "")), false)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(bottom)
	_logout = Button.new()
	_logout.text = "WYLOGUJ (NIC NIE ZMIENIAJ)"
	_logout.theme_type_variation = &"SmallButton"
	_logout.focus_mode = Control.FOCUS_NONE
	_logout.custom_minimum_size = Vector2(0, 22)
	_logout.pressed.connect(_on_logout)
	bottom.add_child(_logout)
	resized.connect(_fit)
	_fit()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)


func _add_column(head: String, summary: Dictionary, time: String, local: bool) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columns.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	panel.add_child(col)
	_cols.append(col)
	var h := Label.new()
	h.text = head
	h.modulate = HEAD_COLOR
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(h)
	if time != "":
		var t := Label.new()
		t.text = "zapis: " + time
		t.modulate = DIM_COLOR
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(t)
	for line in CloudSync.summary_lines(summary):
		var l := Label.new()
		l.text = line
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	var b := Button.new()
	b.name = "KeepLocal" if local else "KeepCloud"
	b.text = "ZOSTAW TEN"
	b.theme_type_variation = &"PrimaryButton"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 28)
	b.pressed.connect(_choose.bind(local))
	col.add_child(b)
	_keep_buttons.append(b)


## Miejsce na okno: bezpieczny obszar ekranu, gdy okno zajmuje cały widok (zwykle), albo
## własny rozmiar (testy układu w mniejszym prostokącie).
func _area() -> Vector2:
	if not is_inside_tree():
		return Vector2.ZERO
	if size.is_equal_approx(get_viewport_rect().size) or size == Vector2.ZERO:
		return PixelScaler.ui_rect().size
	return size


## Na telefonie: mniejszy tytuł i przyciski, bez dopisku, gdy panel nie mieści się w wysokości.
func _fit() -> void:
	var area := _area()
	if area.x <= 0.0:
		return
	var panel_w := minf(420.0, area.x - 8.0)
	var col_w := floorf((panel_w - 12.0 - 6.0) * 0.5) - 12.0
	_note.custom_minimum_size = Vector2(panel_w - 12.0, 0)
	_note.size.x = panel_w - 12.0
	_note.update_minimum_size()
	for col in _cols:
		for c in col.get_children():
			if c is Label:
				c.custom_minimum_size.x = col_w
				c.size.x = col_w
				c.update_minimum_size()
	for variant: Array in [[true, false, true], [false, false, true], [false, true, true], [false, true, false]]:
		_title.theme_type_variation = &"TitleLabel" if variant[0] else &""
		CompactLayout.restyle(_title)
		for b in _keep_buttons:
			if variant[1]:
				b.add_theme_font_size_override("font_size", 12)
			else:
				b.remove_theme_font_size_override("font_size")
			CompactLayout.restyle(b)
			PixelScaler.fit_touch(b)
		_note.visible = variant[2]
		if _panel.get_combined_minimum_size().y <= area.y - 4.0:
			break
	_panel.custom_minimum_size = Vector2(panel_w, 0)
	_panel.reset_size()


func _choose(keep_local: bool) -> void:
	if _closing:
		return
	AudioManager.play_ui(&"click")
	_close()
	CloudSave.resolve_choice(keep_local)


func _on_logout() -> void:
	if _closing:
		return
	AudioManager.play_ui(&"click")
	_close()
	CloudSave.sign_out()


func _close() -> void:
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.1)
	t.tween_callback(queue_free)
