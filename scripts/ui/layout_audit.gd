class_name LayoutAudit
extends RefCounted
## Sprawdzanie układu ekranu: przyciski, pedały, napisy i panele poza ekranem, elementy
## do dotykania poza bezpieczną strefą i nachodzące na siebie przyciski.
## Używają go zrzuty (tools/screenshots.gd) i testy w przeglądarce (scripts/ui/web_test_hook.gd).


## Opisy problemów z układem. [param safe] to bezpieczny obszar w pikselach widoku
## (PixelScaler.ui_rect()), [param touch_min] najmniejszy rozmiar przycisku dotykowego
## (PixelScaler.touch_min; 0 = bez sprawdzania). Pusta lista = układ w porządku.
static func issues(root: Window, safe: Rect2, touch_min := 0.0) -> PackedStringArray:
	var out := PackedStringArray()
	var view := root.get_visible_rect()
	var touch: Array = []
	for entry in visible_controls(root, Rect2(-1e6, -1e6, 2e6, 2e6)):
		var c: Control = entry[0]
		var r: Rect2 = c.get_global_rect()
		var clip: Rect2 = entry[1]
		if r.size.x < 1.0 or r.size.y < 1.0 or not clip.intersects(r):
			continue
		# Część przycięta przez listę przewijaną nie liczy się (tak ma być).
		r = r.intersection(clip)
		var interactive := is_touch_target(c)
		var text_like: bool = c is Label or c is PanelContainer or c is Panel
		if not interactive and not text_like:
			continue
		if c is Label and str(c.text).strip_edges() == "":
			continue
		var limit: Rect2 = safe if interactive else view
		if not limit.grow(0.5).encloses(r):
			out.append("%s poza %s: %s, granica %s" % [describe(c),
				"bezpieczną strefą" if interactive else "ekranem", r, limit])
		if interactive:
			touch.append([c, r])
			var small := too_small(c, touch_min)
			if small != "":
				out.append("%s za mały do dotyku: %s" % [describe(c), small])
	for i in touch.size():
		for j in range(i + 1, touch.size()):
			var a: Control = touch[i][0]
			var b: Control = touch[j][0]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a) or layer(a) != layer(b):
				continue
			var inter: Rect2 = touch[i][1].intersection(touch[j][1])
			if inter.size.x > 1.0 and inter.size.y > 1.0:
				out.append("nachodzą na siebie: %s i %s" % [describe(a), describe(b)])
	return out


## Widoczne przyciski i pedały: [{"path", "text", "rect" (piksele widoku, przycięty do listy
## przewijanej), "full" (cały), "hit" (obszar dotyku pedału albo przycisku deski, inaczej "full"),
## "button", "icon_only", "disabled", "layer"}].
## Przykryte oknem (np. przyciski ekranu pod pauzą) też są na liście; "layer" mówi, na jakiej
## warstwie leżą (ścieżka węzła top_level albo CanvasLayer, "" = ekran).
static func touch_targets(root: Window) -> Array:
	var out: Array = []
	for entry in visible_controls(root, Rect2(-1e6, -1e6, 2e6, 2e6)):
		var c: Control = entry[0]
		if not is_touch_target(c):
			continue
		var r: Rect2 = c.get_global_rect().intersection(entry[1])
		if r.size.x < 1.0 or r.size.y < 1.0:
			continue
		var l := layer(c)
		out.append({
			"path": scene_path(c),
			"text": str(c.text).replace("\n", " ") if c is Button else "",
			"rect": r,
			"full": c.get_global_rect(),
			"hit": hit_rect(c),
			"button": c is BaseButton,
			"icon_only": c is TextureButton or (c is Button and c.text == ""),
			"disabled": c is BaseButton and c.disabled,
			"layer": "" if l == root else scene_path(l),
		})
	return out


## Obszar dotyku w pikselach widoku: dla [TouchPad] jego hit_rect, dla reszty cała kontrolka.
static func hit_rect(c: Control) -> Rect2:
	if c is TouchPad:
		var parent := c.get_parent() as CanvasItem
		var xf := parent.get_global_transform() if parent else Transform2D.IDENTITY
		return xf * (c as TouchPad).hit_rect
	return c.get_global_rect()


static func is_touch_target(c: Control) -> bool:
	return c is BaseButton or c is TouchPad


## Przycisk niższy niż [param touch_min] (a bez napisu także węższy): opis rozmiaru, inaczej "".
## Liczy się cały przycisk, także część schowana w liście przewijanej. Pedały i przyciski deski
## ([TouchPad]) mierzy się obszarem dotyku (hit_rect), w obu wymiarach.
static func too_small(c: Control, touch_min: float) -> String:
	if touch_min <= 0.0 or c.has_meta(&"no_touch_min"):
		return ""
	if c is TouchPad:
		var hit: Vector2 = c.hit_rect.size * c.get_global_transform().get_scale()
		if hit.x < touch_min - 0.5 or hit.y < touch_min - 0.5:
			return "obszar dotyku %dx%d px, potrzeba %dx%d px" % [roundi(hit.x), roundi(hit.y),
				roundi(touch_min), roundi(touch_min)]
		return ""
	if not c is BaseButton:
		return ""
	var sz := c.get_global_rect().size
	var icon_only: bool = c is TextureButton or (c is Button and c.text == "")
	if sz.y < touch_min - 0.5 or (icon_only and sz.x < touch_min - 0.5):
		return "%dx%d px, potrzeba %s%d px" % [roundi(sz.x), roundi(sz.y),
			"%dx" % roundi(touch_min) if icon_only else "wysokości ", roundi(touch_min)]
	return ""


## Warstwa rysowania: najbliższy przodek top_level (okna nad ekranem) albo CanvasLayer.
## Okno zasłaniające przyciski ekranu pod spodem to nie błąd.
static func layer(c: Node) -> Node:
	var root := c.get_tree().root
	var n := c
	while n != null and n != root:
		if (n is CanvasItem and n.top_level) or n is CanvasLayer:
			return n
		n = n.get_parent()
	return root


## Widoczne kontrolki z prostokątem przycięcia od przodków (clip_contents, np. listy).
static func visible_controls(n: Node, clip: Rect2) -> Array:
	var out: Array = []
	for ch in n.get_children():
		if ch is CanvasItem and not ch.visible:
			continue
		var child_clip := clip
		if ch is Control:
			if ch.modulate.a > 0.05:
				out.append([ch, clip])
			if ch.clip_contents:
				child_clip = clip.intersection(ch.get_global_rect())
		out.append_array(visible_controls(ch, child_clip))
	return out


## Ścieżka węzła względem bieżącej sceny (albo pełna, gdy węzeł jest poza nią).
static func scene_path(c: Node) -> String:
	var scene := c.get_tree().current_scene
	return str(scene.get_path_to(c)) if scene and scene.is_ancestor_of(c) else str(c.get_path())


static func describe(c: Node) -> String:
	var s := scene_path(c)
	if c is Label or c is Button:
		s += " „%s”" % str(c.text).replace("\n", " ").left(24)
	return s
