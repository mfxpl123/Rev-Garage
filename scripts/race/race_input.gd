class_name RaceInput
extends Node
## Sterowanie wyścigu: dotyk (wiele palców), mysz i klawiatura naraz.
##
## - Dotyk: każdy palec jest przypisany do pedału/łopatki, na której go położono,
##   więc gaz i łopatka (albo sprzęgło i gaz) działają jednocześnie.
## - Mysz: lewy przycisk działa jak palec (projekt zamienia go na dotyk),
##   prawy przycisk trzymany = sprzęgło, kółko = zmiana biegu.
## - Klawiatura: akcje race_* z ustawień projektu (strzałki/WSAD, spacja, Esc).

signal shift_up
signal shift_down
signal pause_requested

const HOLD_PADS: Array[String] = ["gas", "brake", "clutch"]

var dashboard: Dashboard
## Wyłączone sterowanie (pauza, koniec wyścigu) — wszystko puszczone.
var enabled := true:
	set(value):
		enabled = value
		if not enabled:
			release_all()

var _touches := {}  # indeks palca -> nazwa pedału
var _mouse_clutch := false
## Łopatka zostaje „wciśnięta” na chwilę także przy klawiaturze i kółku myszy.
var _flash_until := {}


func _ready() -> void:
	# Działa też w pauzie, żeby Esc mógł ją wyłączyć.
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_held(pad: String) -> bool:
	if not enabled or get_tree().paused:
		return false
	if Input.is_action_pressed("race_" + pad):
		return true
	if pad == "clutch" and _mouse_clutch:
		return true
	return _touches.values().has(pad)


func release_all() -> void:
	_touches.clear()
	_mouse_clutch = false
	_refresh_visuals()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("race_pause") and not event.is_echo():
		pause_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if not enabled or dashboard == null or get_tree().paused:
		return
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)
	elif event is InputEventMouseButton:
		_on_mouse(event)
	elif event is InputEventKey and not event.is_echo():
		if event.is_action_pressed("race_shift_up"):
			_tap("up")
		elif event.is_action_pressed("race_shift_down"):
			_tap("down")
	_refresh_visuals()


func _on_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		var pad := dashboard.pad_at(event.position)
		if pad == "":
			return
		if pad in HOLD_PADS:
			_touches[event.index] = pad
		else:
			_tap(pad)
			_touches[event.index] = pad
	else:
		_touches.erase(event.index)


## Palec przesunięty na inny pedał przejmuje go (np. ze sprzęgła na łopatkę „+”).
func _on_drag(event: InputEventScreenDrag) -> void:
	if not _touches.has(event.index):
		return
	var pad := dashboard.pad_at(event.position)
	if pad == "" or pad == _touches[event.index]:
		return
	if pad == "up" or pad == "down":
		_tap(pad)
	_touches[event.index] = pad


func _on_mouse(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_RIGHT:
			_mouse_clutch = event.pressed
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				_tap("up")
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				_tap("down")


func _tap(pad: String) -> void:
	if pad == "up":
		shift_up.emit()
		_flash(pad)
	elif pad == "down":
		shift_down.emit()
		_flash(pad)


func _flash(pad: String) -> void:
	_flash_until[pad] = Time.get_ticks_msec() + 120


func _process(_delta: float) -> void:
	_refresh_visuals()


func _refresh_visuals() -> void:
	if dashboard == null:
		return
	var now := Time.get_ticks_msec()
	for pad in Dashboard.PAD_NAMES:
		var down := false
		if enabled:
			if pad in HOLD_PADS:
				down = is_held(pad)
			else:
				down = _touches.values().has(pad) or int(_flash_until.get(pad, 0)) > now
		dashboard.set_pad_down(pad, down)
