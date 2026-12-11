class_name TouchScroll
extends ScrollContainer
## Lista przewijana palcem także wtedy, gdy przeciąganie zaczyna się na przycisku.
##
## ScrollContainer w Godocie przewija przeciąganiem tylko po pustym miejscu: przycisk zabiera
## dotyk i lista stoi. Tu śledzimy dotyk w _input: po przesunięciu o [constant DEADZONE] px
## w pionie lista jedzie za palcem, a przycisk, na którym zaczął się dotyk, nie zadziała po
## puszczeniu (zwykłe stuknięcie działa jak dotąd). Kółko myszy przewija jak w ScrollContainer.
## Pasek przewijania jest ukryty; lista, która się nie mieści, ucina ostatni wiersz.

const DEADZONE := 6.0

var _touch := -1
var _start := Vector2.ZERO
var _start_scroll := 0
var _dragging := false


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	# Własne przeciąganie ScrollContainer (po pustym miejscu) wyłączone, żeby nie dublować ruchu.
	scroll_deadzone = 100000


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed and _touch == -1 and get_global_rect().has_point(event.position):
			_touch = event.index
			_start = event.position
			_start_scroll = scroll_vertical
			_dragging = false
		elif not event.pressed and event.index == _touch:
			_touch = -1
			_dragging = false
	elif event is InputEventScreenDrag and event.index == _touch:
		var dy: float = event.position.y - _start.y
		if not _dragging and absf(dy) >= DEADZONE:
			_dragging = true
			_cancel_presses()
		if _dragging:
			scroll_vertical = _start_scroll - roundi(dy)
			get_viewport().set_input_as_handled()


## Przerywa wciśnięcie przycisków listy: wyłączenie i włączenie przycisku kasuje rozpoczęte
## kliknięcie (stan przełącznika zostaje), więc puszczenie palca niczego nie wybierze.
func _cancel_presses() -> void:
	for b in find_children("*", "BaseButton", true, false):
		if not b.disabled:
			b.disabled = true
			b.disabled = false
