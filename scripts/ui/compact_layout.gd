class_name CompactLayout
extends RefCounted
## Układ kompaktowy ekranów na telefonie i tablecie.
##
## Na komputerze bezpieczny obszar ma co najmniej 480x270 px widoku i ekrany mają układ ze sceny.
## Na telefonie i tablecie piksel jest fizycznie większy ([member PixelScaler.ui_min]), więc
## bezpieczny obszar bywa mniejszy (od 360x190): wtedy ekran układa się w kodzie (większe auto,
## przyciski w kolumnie, mniej opisów). [method keep] zapamiętuje układ ze sceny, a [method restore]
## go przywraca, gdy ekran znowu ma miejsce (np. po zmianie rozmiaru okna).

## Najmniejszy obszar, dla którego są zaprojektowane sceny (układ z komputera).
const FULL := Vector2(480, 270)
## Odstęp od górnego paska do treści ekranu w układzie kompaktowym.
const TOP := TopBar.HEIGHT + 2


## Obszar (zwykle bezpieczny obszar ekranu, czyli korzeń sceny) za mały na układ ze sceny.
static func is_compact(area: Vector2) -> bool:
	return area.x < FULL.x or area.y < FULL.y


## Zapamiętuje (raz) położenie, widoczność i najmniejszy rozmiar kontrolki ze sceny.
static func keep(c: Control) -> void:
	if c.has_meta(&"_scene_layout"):
		return
	var d := {
		"anchors": Vector4(c.anchor_left, c.anchor_top, c.anchor_right, c.anchor_bottom),
		"offsets": Vector4(c.offset_left, c.offset_top, c.offset_right, c.offset_bottom),
		"visible": c.visible,
		"min": own_min_size(c),
		"flags": Vector2i(c.size_flags_horizontal, c.size_flags_vertical),
		"variation": c.theme_type_variation,
	}
	if c is Button:
		d["text"] = (c as Button).text
		d["disabled"] = (c as Button).disabled
		d["align"] = (c as Button).alignment
	c.set_meta(&"_scene_layout", d)


## Własny najmniejszy rozmiar kontrolki: bez podniesienia do minimum dotykowego przez
## [method PixelScaler.fit_touch] (np. przyciski z układu ze sceny w pionie, przed obrotem telefonu).
static func own_min_size(c: Control) -> Vector2:
	if c.has_meta(&"_touch_set") and c.custom_minimum_size == c.get_meta(&"_touch_set"):
		return c.get_meta(&"_touch_base")
	return c.custom_minimum_size


## Przywraca układ ze sceny zapamiętany przez [method keep] (bez zapamiętanego nic nie robi).
static func restore(c: Control) -> void:
	if not c.has_meta(&"_scene_layout"):
		return
	var d: Dictionary = c.get_meta(&"_scene_layout")
	var a: Vector4 = d["anchors"]
	var o: Vector4 = d["offsets"]
	c.anchor_left = a.x
	c.anchor_top = a.y
	c.anchor_right = a.z
	c.anchor_bottom = a.w
	c.offset_left = o.x
	c.offset_top = o.y
	c.offset_right = o.z
	c.offset_bottom = o.w
	c.visible = d["visible"]
	c.custom_minimum_size = d["min"]
	var flags: Vector2i = d["flags"]
	c.size_flags_horizontal = flags.x
	c.size_flags_vertical = flags.y
	c.theme_type_variation = d["variation"]
	if c is Button:
		(c as Button).text = d["text"]
		(c as Button).disabled = d["disabled"]
		(c as Button).alignment = d["align"]
	if c.has_meta(&"_tight"):
		c.remove_meta(&"_tight")
		for style in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			c.remove_theme_stylebox_override(style)
	if c is BaseButton:
		PixelScaler.fit_touch(c)


## Przenosi węzeł do innego rodzica (pozycja [param index], -1 = na koniec), pamiętając,
## gdzie był w scenie ([method move_back]).
static func move(n: Node, parent: Node, index := -1) -> void:
	if not n.has_meta(&"_scene_parent"):
		n.set_meta(&"_scene_parent", [n.get_parent(), n.get_index()])
	if n.get_parent() != parent:
		n.reparent(parent, false)
	if index >= 0:
		parent.move_child(n, index)


## Odkłada węzły przeniesione przez [method move] na miejsca ze sceny.
static func move_back(nodes: Array) -> void:
	var moved := nodes.filter(func(n: Node) -> bool: return n.has_meta(&"_scene_parent"))
	moved.sort_custom(func(a: Node, b: Node) -> bool:
		return int(a.get_meta(&"_scene_parent")[1]) < int(b.get_meta(&"_scene_parent")[1]))
	for n: Node in moved:
		var m: Array = n.get_meta(&"_scene_parent")
		if n.get_parent() != m[0]:
			n.reparent(m[0], false)
		(m[0] as Node).move_child(n, m[1])


## Przycisk z samą ikoną i wąskimi marginesami (np. tryby obok DRAG w kolumnie garażu).
static func tight(b: Button) -> void:
	keep(b)
	b.text = ""
	b.set_meta(&"_tight", true)
	for style in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		b.remove_theme_stylebox_override(style)
		var sb := b.get_theme_stylebox(style).duplicate() as StyleBox
		sb.content_margin_left = 4.0
		sb.content_margin_right = 4.0
		b.add_theme_stylebox_override(style, sb)
	PixelScaler.fit_touch(b)


## Ustawia kontrolkę w prostokącie [param r] (px rodzica, kotwice w lewym górnym rogu).
static func place(c: Control, r: Rect2) -> void:
	keep(c)
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = 0.0
	c.anchor_bottom = 0.0
	c.offset_left = r.position.x
	c.offset_top = r.position.y
	c.offset_right = r.end.x
	c.offset_bottom = r.end.y


## Ustawia widoczność kontrolki (z zapamiętaniem stanu ze sceny).
static func show_if(c: Control, on: bool) -> void:
	keep(c)
	c.visible = on


## Po zmianie wariantu motywu albo rozmiaru czcionki: etykieta i przycisk przeliczają tekst od
## razu. Bez tego najmniejsza szerokość zostaje ze starej czcionki do następnego rysowania
## (wysokość już jest nowa), więc pomiar układu w tej samej klatce wychodzi za wąski.
static func restyle(c: Control) -> void:
	c.notification(Control.NOTIFICATION_THEME_CHANGED)
	c.update_minimum_size()


## Etykieta z zawijaniem o szerokości [param w]: wysokość liczy się od razu dla tej szerokości
## (kontener ustawi ją dopiero w następnej klatce), więc [method fit_optional] mierzy dobrze.
static func wrap_width(l: Label, w: float) -> void:
	keep(l)
	l.custom_minimum_size.x = w
	l.size.x = w
	l.update_minimum_size()


## Najmniejsza wysokość przycisku: własna (zapamiętana ze sceny) i [param h].
static func set_min_height(b: Control, h: float) -> void:
	keep(b)
	var base: Vector2 = b.get_meta(&"_scene_layout")["min"]
	b.custom_minimum_size = Vector2(base.x, maxf(base.y, h))
	if b is BaseButton:
		PixelScaler.fit_touch(b)


## Kolumna przycisków na całą wysokość (jak w menu): wysokość przycisku 30–44 px, odstęp 2–3 px.
## Gdy się nie mieści (najmniejszy telefon), odstęp spada do 1 px, a przycisk do najmniejszej
## wysokości, na jaką pozwala jego napis i [member PixelScaler.touch_min] (44 pt; nie mniej niż
## 26 px). [param rows] to przyciski albo rzędy przycisków; zwraca wysokość kolumny.
static func fill_column(column: BoxContainer, rows: Array, avail: float) -> float:
	var n := rows.size()
	var low := maxf(26.0, ceilf(PixelScaler.touch_min))
	for row: Control in rows:
		for b: Control in (row.get_children() if row is HBoxContainer else [row]):
			low = maxf(low, ceilf(b.get_minimum_size().y))
	var sep := 3.0
	if avail < n * maxf(30.0, low) + (n - 1) * 3.0:
		sep = 2.0
	if avail < n * low + (n - 1) * 2.0:
		sep = 1.0
	var h := clampf(floorf((avail - (n - 1) * sep) / n), low, 44.0)
	column.add_theme_constant_override(&"separation", int(sep))
	for row: Control in rows:
		var buttons: Array = row.get_children() if row is HBoxContainer else [row]
		for b: Control in buttons:
			set_min_height(b, h)
	return n * h + (n - 1) * sep


## Najmniejsza szerokość kontrolek (np. kolumny przycisków), zaokrąglona w górę.
static func min_width(controls: Array) -> float:
	var w := 0.0
	for c: Control in controls:
		w = maxf(w, c.get_combined_minimum_size().x)
	return ceilf(w)


## Pokazuje kolejne pozycje z [param optional] (od najważniejszej), dopóki [param height]
## (np. najmniejsza wysokość panelu) nie przekracza [param max_h]; resztę chowa.
## Pozycja to kontrolka albo tablica kontrolek (np. etykieta i wartość z jednego wiersza siatki).
static func fit_optional(optional: Array, max_h: float, height: Callable) -> void:
	for item: Variant in optional:
		for c: Control in (item if item is Array else [item]):
			show_if(c, false)
	for item: Variant in optional:
		var group: Array = item if item is Array else [item]
		for c: Control in group:
			c.visible = true
		if float(height.call()) > max_h:
			for c: Control in group:
				c.visible = false
			break
