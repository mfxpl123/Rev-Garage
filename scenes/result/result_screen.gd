class_name ResultScreen
extends Control
## Ekran wyniku wyścigu: czasy, nagroda, „Podwój nagrodę (reklama)”, JESZCZE RAZ i GARAŻ.
##
## Gotówkę dopisuje race.gd już na mecie (Economy.add), więc zamknięcie ekranu nic nie
## zabiera. Tutaj dochodzi tylko podwojenie po obejrzeniu reklamy (AdManager, placement
## "double_reward"): drugi raz ta sama suma, najwyżej raz na wyścig.
## Po przegranej (bez falstartu) podpowiedź: która część da najwięcej czasu za swoją cenę
## ([method PartsDB.recommend_async]) i przycisk SKLEP.
##
## Po wygranej, raz na zawsze: propozycja zapisu w chmurze ([AccountDialog] w trybie "offer"),
## jeśli logowanie jest dostępne, a gracz jest gościem (CloudSave.should_offer).
##
## Na telefonie (panel nie mieści się w bezpiecznym obszarze, [CompactLayout]) panel zajmuje całą
## szerokość, „Podwój nagrodę” przechodzi do rzędu przycisków (krótszy napis, jeśli trzeba),
## a reszta pokazuje się według ważności: podpowiedź, różnica czasu, pozycje nagrody, reakcja…

signal retry_pressed
signal garage_pressed
signal shop_pressed
## Podpowiedź po pełnym tuningu prowadzi do salonu (następne auto).
signal dealer_pressed

const AD_PLACEMENT := "double_reward"
const WIN_COLOR := Color(1.0, 0.84, 0.25)
const LOSS_COLOR := Color(1.0, 0.36, 0.3)
const GOOD := Color(0.45, 1.0, 0.5)
const DIM := Color(0.7, 0.7, 0.82)
const TOP_H := TopBar.HEIGHT

## Po ilu sekundach pojawia się propozycja zapisu w chmurze (po animacji nagrody).
var cloud_offer_delay := 1.4
## Suma nagrody za wyścig (bez podwojenia).
var reward_total := 0
var doubled := false

var _ad_pending := false
var _hint_rec := {}
var _hint_to_dealer := false
var _shown_total := 0.0
var _total_tween: Tween
var _toast_tween: Tween
var _hint_wanted := false
var _in_layout := false
## Wiersze czasów (klucz → [etykieta, wartość]) i pozycje nagrody (tablica par).
var _time_rows := {}
var _reward_rows: Array = []

@onready var _panel: PanelContainer = $Panel
@onready var _title: Label = $Panel/VBox/Title
@onready var _sub: Label = $Panel/VBox/Sub
@onready var _times: GridContainer = $Panel/VBox/Columns/Times/Grid
@onready var _items: GridContainer = $Panel/VBox/Columns/Reward/Grid
@onready var _total: Label = $Panel/VBox/Columns/Reward/Total/Value
@onready var _mult: Label = $Panel/VBox/Columns/Reward/Total/Mult
@onready var _double: Button = $Panel/VBox/Columns/Reward/Double
@onready var _retry: Button = $Panel/VBox/Buttons/Retry
@onready var _garage: Button = $Panel/VBox/Buttons/Garage
@onready var _cash_chip: CurrencyChip = $TopBar/Chips/Cash
@onready var _hint: PanelContainer = $Panel/VBox/Hint
@onready var _hint_icon: TextureRect = $Panel/VBox/Hint/HBox/Icon
@onready var _hint_title: Label = $Panel/VBox/Hint/HBox/Text/Title
@onready var _hint_detail: Label = $Panel/VBox/Hint/HBox/Text/Detail
@onready var _hint_button: Button = $Panel/VBox/Hint/HBox/Shop
@onready var _toast: PanelContainer = $Toast
@onready var _toast_label: Label = $Toast/Label


func _ready() -> void:
	# Ekran wyniku leży na scenie wyścigu, ale układa się względem całego ekranu: przyciemnienie
	# do krawędzi, panel i przyciski w bezpiecznym obszarze.
	top_level = true
	PixelScaler.fit_screen(self, [$Dim])
	_double.pressed.connect(_on_double_pressed)
	_retry.pressed.connect(func() -> void: retry_pressed.emit())
	_garage.pressed.connect(func() -> void: garage_pressed.emit())
	_hint_button.pressed.connect(_on_hint_button)
	AdManager.reward_earned.connect(_on_reward_earned)
	AdManager.rewarded_ad_closed.connect(_on_ad_closed)
	AdManager.rewarded_ad_failed.connect(_on_ad_failed)
	resized.connect(_layout)
	_panel.resized.connect(_layout)
	_toast.modulate.a = 0.0
	# „×2” zajmuje miejsce od początku (przezroczyste), żeby panel nie zmieniał szerokości.
	_mult.modulate.a = 0.0


## result: słownik z race.gd (czasy, prędkość, rekord), reward: RaceRewards.compute().
func show_result(result: Dictionary, reward: Dictionary) -> void:
	var won := bool(result.get("won", false))
	var falstart := bool(result.get("falstart", false))
	if falstart:
		_title.text = "FALSTART"
	else:
		_title.text = "WYGRANA!" if won else "PRZEGRANA"
	_title.modulate = WIN_COLOR if won else LOSS_COLOR
	var rival := str(result.get("rival_nick", "Rywal"))
	if falstart:
		_sub.text = "Sprzęgło puszczone przed zielonym światłem."
	elif won:
		# Nicki są męskie i żeńskie, więc formy bez rodzaju („zostaje”, „wygrywa”).
		_sub.text = "%s zostaje w tyle. Następny rywal: poziom %d." % [rival, int(result.get("next_level", 1))]
	else:
		_sub.text = "Wygrywa %s (poziom %d). Spróbuj jeszcze raz!" % [rival, int(result.get("level", 1))]

	_fill_times(result, rival, falstart)
	_fill_reward(reward)
	_hint_wanted = not won and not falstart
	if won:
		_offer_cloud()
	_hint.visible = _hint_wanted
	if _hint.visible:
		_find_upgrade_hint()
	_layout()

	# Wejście: przyciemnienie, wiersze nagrody po kolei, licznik sumy, pasek gotówki.
	modulate.a = 0.0
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0, 0.2)
	var rows := _items.get_children()
	for c in rows:
		(c as CanvasItem).modulate.a = 0.0
	for i in range(0, rows.size(), 2):
		t.tween_property(rows[i], "modulate:a", 1.0, 0.08)
		t.parallel().tween_property(rows[i + 1], "modulate:a", 1.0, 0.08)
	t.tween_callback(_count_total.bind(float(reward_total)))
	_cash_chip.animate_from(Economy.get_amount(Economy.CASH) - reward_total, 0.2 + 0.08 * rows.size() / 2.0)


func _fill_times(result: Dictionary, rival: String, falstart: bool) -> void:
	_clear(_times)
	_time_rows.clear()
	var et := float(result.get("et", INF))
	var rival_et := float(result.get("rival_et", INF))
	_add_row(_times, "Twój czas", _fmt_time(et))
	_add_row(_times, rival, _fmt_time(rival_et))
	if is_finite(et) and is_finite(rival_et):
		var diff := et - rival_et
		var diff_color := DIM if falstart else (GOOD if diff < 0.0 else LOSS_COLOR)
		_time_rows["diff"] = _add_row(_times, "Różnica", ("-" if diff < 0.0 else "+") + "%.3f s" % absf(diff),
			diff_color)
	var reaction := float(result.get("reaction", INF))
	_time_rows["reaction"] = _add_row(_times, "Reakcja", _fmt_time(reaction),
		LOSS_COLOR if reaction < 0.0 else Color.WHITE)
	_time_rows["sixty"] = _add_row(_times, "60 stóp (18 m)", _fmt_time(float(result.get("sixty", INF))))
	_time_rows["speed"] = _add_row(_times, "Na mecie", str(result.get("speed_text", "—")))
	var best := float(result.get("best", INF))
	if bool(result.get("new_record", false)):
		_time_rows["best"] = _add_row(_times, "Rekord auta", "%.3f s NOWY!" % best, GOOD)
	elif is_finite(best):
		_time_rows["best"] = _add_row(_times, "Rekord auta", "%.3f s" % best, DIM)


func _fill_reward(reward: Dictionary) -> void:
	_clear(_items)
	_reward_rows.clear()
	reward_total = int(reward.get("total", 0))
	for item in reward.get("items", []):
		var amount := int(item[1])
		_reward_rows.append(_add_row(_items, str(item[0]),
			("+" + Economy.format_amount(amount)) if amount > 0 else "0", GOOD if amount > 0 else DIM))
	_set_total(0.0)
	_total.modulate = GOOD if reward_total > 0 else DIM
	_double.visible = reward_total > 0
	_double.disabled = false
	_double.text = _double_texts()[0]


## Napisy przycisku podwojenia, od najdłuższego (układ kompaktowy bierze pierwszy, który się mieści).
func _double_texts() -> Array:
	if doubled:
		return ["NAGRODA PODWOJONA", "PODWOJONO"]
	return ["PODWÓJ NAGRODĘ (REKLAMA)", "PODWÓJ (REKLAMA)", "PODWÓJ"]


## Dodaje wiersz [etykieta, wartość] do siatki i go zwraca.
func _add_row(grid: GridContainer, label: String, value: String, color := Color.WHITE) -> Array:
	var a := Label.new()
	a.text = label
	a.modulate = DIM
	grid.add_child(a)
	var b := Label.new()
	b.text = value
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.modulate = color
	grid.add_child(b)
	return [a, b]


func _clear(grid: GridContainer) -> void:
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()


static func _fmt_time(t: float) -> String:
	return ("%.3f s" % t) if is_finite(t) else "—"


func _count_total(target: float) -> void:
	if _total_tween:
		_total_tween.kill()
	_total_tween = create_tween()
	_total_tween.tween_method(_set_total, _shown_total, target, 0.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_total(value: float) -> void:
	_shown_total = value
	_total.text = Economy.format_amount(roundi(value))


# --- Podpowiedź po przegranej ----------------------------------------------------

## Liczona w tle (jedna symulacja na klatkę). Gotówka już zawiera nagrodę za ten wyścig.
func _find_upgrade_hint() -> void:
	_hint_icon.texture = null
	_hint_title.text = "Liczę, co warto ulepszyć…"
	_hint_detail.text = ""
	var car := GameState.current_car_id()
	var rec: Dictionary = await PartsDB.recommend_async(get_tree(), car, GameState.upgrades_of(car))
	if not is_inside_tree():
		return
	set_upgrade_hint(rec, Economy.get_amount(Economy.CASH))
	_layout()


## Wypełnia podpowiedź (osobno, żeby dało się ją sprawdzić w testach).
func set_upgrade_hint(rec: Dictionary, cash: int) -> void:
	_hint_rec = rec
	_hint_to_dealer = false
	_hint_button.visible = true
	_hint_button.text = "SKLEP"
	_hint_button.icon = preload("res://assets/ui/icon_parts.png")
	if rec.is_empty():
		_set_next_car_hint(cash)
		return
	var part := str(rec["part"])
	_hint_icon.texture = load("res://assets/ui/parts/part_%s.png" % part)
	_hint_title.text = "Warto ulepszyć: %s (poziom %d)" % [PartsDB.part_name(part), int(rec["level"])]
	var price := int(rec["price"])
	var gain := float(rec["gain"])
	var gain_text := ("ok. −%.2f s na 1/4 mili, " % gain).replace(".", ",") if gain >= 0.01 else ""
	if price <= cash:
		_hint_detail.text = "%scena %s" % [gain_text, Economy.format_amount(price)]
	else:
		_hint_detail.text = "%sbrakuje %s" % [gain_text, Economy.format_amount(price - cash)]


## Pełny tuning: następne auto z salonu (cena albo brakująca kwota) i przycisk SALON.
func _set_next_car_hint(cash: int) -> void:
	var car := GameState.current_car_id()
	var next := CarDB.next_model(car)
	_hint_icon.texture = null
	_hint_button.visible = false
	if next == "":
		_hint_title.text = "Najszybsze auto ma już pełny tuning."
		_hint_detail.text = "Teraz liczy się start i zmiany biegów."
	elif GameState.owns(next):
		_hint_title.text = "To auto ma już pełny tuning."
		_hint_detail.text = "W garażu czeka szybsze: %s." % CarView.model_name(next)
	else:
		var price := CarDB.price(next)
		_hint_title.text = "Pełny tuning! Czas na %s." % CarView.model_name(next)
		if price <= cash:
			_hint_detail.text = "Cena w salonie: %s" % Economy.format_amount(price)
		else:
			_hint_detail.text = "Cena %s, brakuje %s" % [Economy.format_amount(price),
				Economy.format_amount(price - cash)]
		_hint_icon.texture = preload("res://assets/ui/icon_dealer.png")
		_hint_to_dealer = true
		_hint_button.visible = true
		_hint_button.text = "SALON"
		_hint_button.icon = preload("res://assets/ui/icon_dealer.png")


func _on_hint_button() -> void:
	if _hint_to_dealer:
		dealer_pressed.emit()
	else:
		shop_pressed.emit()


# --- Propozycja zapisu w chmurze ------------------------------------------------

func _offer_cloud() -> void:
	if not CloudSave.should_offer():
		return
	await get_tree().create_timer(cloud_offer_delay).timeout
	if not is_inside_tree() or not CloudSave.should_offer():
		return
	CloudSave.mark_offer_shown()
	AccountDialog.open(self, "offer")


# --- Podwojenie nagrody (reklama) -------------------------------------------

func _on_double_pressed() -> void:
	if doubled or _ad_pending or reward_total <= 0:
		return
	AudioManager.play_ui(&"click")
	_ad_pending = true
	_double.disabled = true
	AdManager.show_rewarded(AD_PLACEMENT)


func _on_reward_earned(placement: String) -> void:
	if placement != AD_PLACEMENT or not _ad_pending or doubled:
		return
	doubled = true
	Economy.add(Economy.CASH, reward_total)
	_double.text = _double_texts()[0]
	_double.disabled = true
	_mult.modulate.a = 1.0
	_count_total(float(reward_total * 2))
	if _hint.visible and (not _hint_rec.is_empty() or _hint_to_dealer):
		set_upgrade_hint(_hint_rec, Economy.get_amount(Economy.CASH))
	_layout()


func _on_ad_closed(placement: String) -> void:
	if placement != AD_PLACEMENT:
		return
	_ad_pending = false
	if not doubled:
		_double.disabled = false


func _on_ad_failed(placement: String, _reason: String) -> void:
	if placement != AD_PLACEMENT or not _ad_pending:
		return
	_ad_pending = false
	_double.disabled = false
	_show_toast("Reklama jest teraz niedostępna. Spróbuj za chwilę.")


func _show_toast(text: String) -> void:
	_toast_label.text = text
	_layout()
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.12)
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.3)


# --- Układ ---------------------------------------------------------------------

## Panel na środku obszaru pod paskiem walut, na pełnych pikselach. Gdy się nie mieści
## (telefon): układ kompaktowy ([method _layout_compact]).
func _layout() -> void:
	if _in_layout or not is_node_ready():
		return
	_in_layout = true
	# Najpierw układ ze sceny: wszystko widoczne, „Podwój” w kolumnie nagrody.
	CompactLayout.move_back([_double])
	for c: Control in [_double, _panel, $Panel/VBox/Columns/Times, $Panel/VBox/Columns/Reward,
			_retry, _garage]:
		CompactLayout.restore(c)
	_double.text = _double_texts()[0]
	_sub.visible = true
	_hint.visible = _hint_wanted
	for row: Array in _time_rows.values() + _reward_rows:
		for l: Control in row:
			l.visible = true
	_panel.size = Vector2.ZERO
	var s := _panel.get_combined_minimum_size()
	var avail := Vector2(size.x, size.y - TOP_H - 2.0)
	if s.x <= avail.x and s.y <= avail.y:
		_panel.size = s
		_panel.position = Vector2(floorf((size.x - s.x) / 2.0),
			floorf(TOP_H + maxf(0.0, (size.y - TOP_H - s.y) / 2.0)))
	else:
		_layout_compact(avail)
	_toast.size = Vector2.ZERO
	var ts := _toast.get_combined_minimum_size()
	_toast.size = ts
	_toast.position = Vector2(floorf((size.x - ts.x) / 2.0), floorf(size.y - ts.y - 4.0))
	_in_layout = false


## Telefon: panel na całą szerokość, „Podwój” w rzędzie przycisków, reszta według ważności.
func _layout_compact(avail: Vector2) -> void:
	var buttons: HBoxContainer = $Panel/VBox/Buttons
	CompactLayout.move(_double, buttons, 0)
	CompactLayout.keep(_double)
	_double.size_flags_vertical = Control.SIZE_FILL
	for col: Control in [$Panel/VBox/Columns/Times, $Panel/VBox/Columns/Reward]:
		CompactLayout.keep(col)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bh := clampf(floorf(avail.y * 0.2), 30.0, 40.0)
	for b: Control in [_double, _retry, _garage]:
		CompactLayout.set_min_height(b, bh)
	var inner := avail.x - 12.0
	for t: String in _double_texts():
		_double.text = t
		if buttons.get_combined_minimum_size().x <= inner:
			break
	var optional: Array = []
	if _hint_wanted:
		optional.append(_hint)
	if _time_rows.has("diff"):
		optional.append(_time_rows["diff"])
	var items: Array = []
	for row: Array in _reward_rows:
		items.append_array(row)
	optional.append(items)
	for key: String in ["reaction", "best", "sixty", "speed"]:
		if _time_rows.has(key):
			optional.append(_time_rows[key])
	optional.append(_sub)
	CompactLayout.fit_optional(optional, avail.y,
		func() -> float: return _panel.get_combined_minimum_size().y)
	var h := minf(avail.y, _panel.get_combined_minimum_size().y)
	CompactLayout.place(_panel, Rect2(0, TOP_H + 2.0 + floorf((avail.y - h) * 0.5), size.x, h))
