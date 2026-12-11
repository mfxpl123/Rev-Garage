extends Control
## Wyścig drag na 1/4 mili (402 m).
##
## Przebieg:
##   1. PREP      — auta w strefie burnoutu; gaz + hamulec nagrzewa opony.
##   2. STAGING   — po wciśnięciu sprzęgła auta podjeżdżają do linii startu.
##   3. STAGED    — gracz trzyma sprzęgło; po chwili rusza choinka.
##   4. COUNTDOWN — trzy żółte światła co 0,5 s, potem zielone. Puszczenie sprzęgła
##                  przed zielonym to falstart (czerwone światło, przegrana).
##   5. RACING    — jazda: gaz, łopatki zmiany biegów; rywal jedzie sam.
##   6. FINISHED  — gracz na mecie: auto hamuje, nagroda trafia na konto, potem ekran wyniku.
##
## Fizyka obu aut: [CarPhysics], rywal: [RivalDriver], sterowanie: [RaceInput],
## nagrody: [RaceRewards], ekran wyniku: scenes/result/result_screen.tscn.
##
## Tor, deska i nakładka leżą w węźle Stage, który na telefonie jest powiększony
## ([member PixelScaler.zoom], zwykle 2×): auta, zegary, pedały i napisy są tam dwa razy większe
## niż na komputerze. Pauza i ekran wyniku mają zwykłą skalę.
## Instrukcja przed startem otwiera się sama tylko przed pierwszym wyścigiem gracza; potem
## przyciskiem „?” w pasku górnym (do podjazdu do startu).
##
## Podpowiedzi krok po kroku ([method current_hint]) prowadzą przez start według tego, co gracz
## już zrobił: rozgrzanie opon, podjazd, start, pierwsza zmiana biegu (z ostrzeżeniami o zbyt
## gorących i zimnych oponach); pedały, które trzeba nacisnąć, pulsują obwódką. W pierwszych
## [constant HINT_RACES] wyścigach włączają się same, później po „?”.

enum Phase { PREP, STAGING, STAGED, COUNTDOWN, RACING, FINISHED }

const GARAGE_SCENE := "res://scenes/garage/garage.tscn"
const SHOP_SCENE := "res://scenes/parts_shop/parts_shop.tscn"
const DEALER_SCENE := "res://scenes/dealer/dealer.tscn"
const RESULT_SCENE := preload("res://scenes/result/result_screen.tscn")
const RACE_DISTANCE := 402.0
const SIXTY_FEET := 18.288
const PREP_DISTANCE := -7.0
const STAGE_ROLL_TIME := 1.3
const AMBER_STEP := 0.5
const RESULT_DELAY := 1.6
const RED := Color(1.0, 0.3, 0.25)
const ORANGE := Color(1.0, 0.6, 0.2)
const GREEN := Color(0.45, 1.0, 0.5)
const YELLOW := Color(1.0, 0.84, 0.25)

@onready var stage: Control = $Stage
@onready var track: TrackView = $Stage/TrackView
@onready var hud: RaceHud = $Stage/Hud
@onready var dash: Dashboard = $Stage/Dashboard
@onready var controls: RaceInput = $RaceInput

var player: CarPhysics
var rival: RivalDriver
var phase := Phase.PREP

var _rng := RandomNumberGenerator.new()
var _clock := 0.0          ## czas od początku wyścigu (s)
var _phase_time := 0.0     ## czas w bieżącej fazie
var _stage_wait := 0.0
var _stage_delay := 1.0
var _tree_start := INF
var _green_at := INF
var _player_launch := INF
var _player_finish := INF
var _rival_finish := INF
var _falstart := false
var _launch_window := Vector3()
var _launch_rpm := 0.0
var _launch_checked := false
var _spin_time := 0.0
var _limiter_time := 0.0
var _trap_speed := 0.0
var _clutch_was := false
var _result_shown := false
var _units := "kmh"
var _race_level := 1
var _perfect_start := false
var _perfect_shifts := 0
var _sixty_time := INF     ## czas od startu auta do 60 stóp (18,3 m)
var _result := {}
var _reward := {}
var result_screen: ResultScreen


func _ready() -> void:
	PixelScaler.set_zoom_wanted(true)
	PixelScaler.layout_changed.connect(_apply_layout)
	resized.connect(_apply_layout)
	_rng.randomize()
	controls.dashboard = dash
	controls.shift_up.connect(_on_shift_up)
	controls.shift_down.connect(_on_shift_down)
	controls.pause_requested.connect(_toggle_pause)
	hud.pause_pressed.connect(_toggle_pause)
	hud.resume_pressed.connect(_resume)
	hud.retry_pressed.connect(_retry)
	hud.garage_pressed.connect(_to_garage)
	hud.help_pressed.connect(_toggle_help)
	hud.help_closed.connect(_close_help)
	_units = str(GameState.get_setting("units", "kmh"))
	dash.set_units(_units)
	_apply_layout()
	_setup_race()


func _exit_tree() -> void:
	PixelScaler.set_zoom_wanted(false)


## Scena w pikselach powiększonych [member PixelScaler.zoom] razy: tor na całą szerokość nad
## deską, deska na dole bezpiecznego obszaru (tło do krawędzi ekranu), nakładka w bezpiecznym
## obszarze. Auto gracza stoi tuż za przyciskami biegów, więc tor z autami jest na środku ekranu.
func _apply_layout() -> void:
	var z := float(PixelScaler.zoom)
	stage.position = Vector2.ZERO
	stage.scale = Vector2(z, z)
	stage.size = (size / z).ceil()
	var sw := stage.size
	# Scena zaokrąglona w górę wystaje poza ekran o ułamek piksela sceny (np. widok 667 px
	# przy 2×): o tyle większe są wcięcia z prawej i u dołu.
	var over := sw * z - size
	var e := ((PixelScaler.insets + Vector4(0, 0, over.x, over.y)) / z).ceil()
	var dash_top := sw.y - e.w - Dashboard.HEIGHT
	track.position = Vector2.ZERO
	track.size = Vector2(sw.x, dash_top)
	dash.position = Vector2(e.x, dash_top)
	dash.size = Vector2(sw.x - e.x - e.z, Dashboard.HEIGHT)
	dash.edge_insets = e
	hud.position = Vector2(e.x, e.y)
	hud.size = Vector2(sw.x - e.x - e.z, sw.y - e.y - e.w)
	var anchor := maxf(roundf(sw.x * 0.3), e.x + Dashboard.LEFT_W + 56.0)
	track.anchor_x = anchor
	hud.set_screen(e, PixelScaler.touch_min / z, anchor - e.x)


func _setup_race() -> void:
	var car_id := GameState.current_car_id()
	var paint := GameState.current_paint_id()
	var upgrades := GameState.upgrades_of(car_id)
	var spec := CarDB.build_spec(car_id, upgrades)
	player = CarPhysics.new(spec)
	player.distance = PREP_DISTANCE
	player.hold = true
	var level := GameState.rival_level()
	_race_level = level
	rival = RivalDriver.new(level, _rng, paint)
	rival.car.distance = PREP_DISTANCE
	rival.car.hold = true

	track.race_distance = RACE_DISTANCE
	track.setup_cars(car_id, paint, rival.model_id, rival.paint_id,
		str(spec["drive"]), str(rival.car.spec["drive"]))
	_launch_window = CarPhysics.launch_window(spec)
	dash.set_tacho_zones(player.redline_rpm, Vector2(_launch_window.y, _launch_window.z))
	dash.set_car(player)
	hud.setup(rival.nick, level, "DRAG 1/4 MILI")
	hud.set_tree_visible(false)
	hud.set_help_available(true)
	hints_on = int(GameState.data["progress"].get("races", 0)) < HINT_RACES
	phase = Phase.PREP
	_phase_time = 0.0
	AudioManager.engine_start()
	_update_view(0.0)
	_update_hint()
	if int(GameState.data["progress"].get("races", 0)) == 0:
		_open_help()


# --- Podpowiedzi przed startem ----------------------------------------------

## Podpowiedzi włączone same w tylu pierwszych wyścigach gracza; później po „?”.
const HINT_RACES := 3
## Jak długo po podjeździe na zimnych oponach widać ostrzeżenie (s); potem krok 3.
const COLD_WARN_TIME := 2.0
## Teksty podpowiedzi; „|” to miejsce podziału na dwa wiersze, gdy całość się nie mieści,
## *pedał* (żółty) i ~zielone~ to wyróżnienia, „^” to spacja bez łamania wiersza
## ([constant RaceHud.HINT_MARKS]).
const HINTS := {
	"heat": "Najpierw rozgrzej opony:|trzymaj *GAZ* + *HAMULEC* (burnout)",
	"ready": "~Opony gotowe!~|Trzymaj *SPRZĘGŁO*: podjazd do startu",
	"line": "Trzymaj obroty w ~zielonym^polu~|i puść *SPRZĘGŁO* na ~zielonym^świetle~",
	"shift": "Zmieniaj bieg (*BIEG^+*),|gdy migają diody",
	"hot": "Za gorące! Puść gaz",
	"cold": "Zimne opony = gorszy start",
}
## Pedały i przyciski z pulsującą obwódką przy podpowiedzi (BIEG + tylko, gdy migają diody).
const HINT_GLOW := {"heat": ["gas", "brake"], "ready": ["clutch"], "shift": ["up"]}

## Podpowiedzi w tym wyścigu (pierwsze wyścigi albo po „?”).
var hints_on := false
## Bieżąca podpowiedź (klucz [constant HINTS], "" = brak).
var hint_id := ""
var _first_shift_done := false
var _cold_staging := false
var _staging_at := 0.0


## Podpowiedź według tego, co gracz już zrobił:
## 1. zimne opony: rozgrzej je (GAZ + HAMULEC); za gorące przy wciśniętym gazie: puść gaz;
## 2. opony gotowe: SPRZĘGŁO, podjazd (także w trakcie podjazdu);
## 3. na linii startu: obroty w zielonym polu, puść SPRZĘGŁO na zielonym (po podjeździe na zimnych
##    oponach najpierw przez [constant COLD_WARN_TIME] s ostrzeżenie);
## 4. po starcie: BIEG +, gdy migają diody; znika po pierwszej zmianie biegu.
func current_hint() -> String:
	if not hints_on:
		return ""
	match phase:
		Phase.PREP:
			var t := player.tire_temp
			if t > CarPhysics.TEMP_OPT_MAX and controls.is_held("gas"):
				return "hot"
			return "ready" if t >= CarPhysics.TEMP_OPT_MIN else "heat"
		Phase.STAGING, Phase.STAGED, Phase.COUNTDOWN:
			if _cold_staging and _clock - _staging_at < COLD_WARN_TIME:
				return "cold"
			return "ready" if phase == Phase.STAGING and not _cold_staging else "line"
		Phase.RACING:
			if player.hold:
				return "line"
			return "" if _first_shift_done else "shift"
	return ""


## Panel podpowiedzi (z paskiem OPONY przed podjazdem) i pulsujące pedały.
func _update_hint() -> void:
	hint_id = current_hint()
	var kind := hint_id if hint_id in ["hot", "cold"] else "step"
	hud.set_hint(str(HINTS.get(hint_id, "")), kind, phase == Phase.PREP)
	var glow: Array = HINT_GLOW.get(hint_id, [])
	if hint_id == "shift" and not _shift_leds_blinking():
		glow = []
	dash.set_glow(glow)


## Diody nad obrotomierzem migają: pora na wyższy bieg.
func _shift_leds_blinking() -> bool:
	var g := player.gear
	return g > 0 and g < player.gear_count() and not player.hold \
		and player.rpm >= player.optimal_shift_rpm(g)


# --- Instrukcja ----------------------------------------------------------------


static func help_steps() -> String:
	return "\n".join([
		"1. GAZ + HAMULEC: burnout nagrzewa OPONY.",
		"2. Trzymaj SPRZĘGŁO: auto podjedzie do startu.",
		"3. GAZ: obroty w zielonym polu obrotomierza.",
		"4. Zielone światło: puść SPRZĘGŁO.",
		"5. Diody nad obrotomierzem migają: BIEG +.",
	])


## Klawiatura i mysz (tylko na komputerze bez ekranu dotykowego).
func help_controls() -> String:
	if PixelScaler.is_touch_device() or PixelScaler.touch_min > 0.0:
		return ""
	return "Klawiatura: ↑ gaz, ↓ hamulec, spacja sprzęgło, → ← biegi, Esc pauza. " \
		+ "Mysz: klikaj pedały; prawy przycisk = sprzęgło, kółko = biegi."


func _open_help() -> void:
	if phase != Phase.PREP:
		return
	controls.enabled = false
	hud.show_help(help_steps(), help_controls())


func _close_help() -> void:
	if not hud.is_help_visible():
		return
	hud.hide_help()
	# „?” to prośba o pomoc: podpowiedzi krok po kroku do końca tego wyścigu.
	hints_on = true
	controls.enabled = phase != Phase.FINISHED
	# Spacja, która zamknęła okno, to też sprzęgło: start dopiero po ponownym wciśnięciu.
	_clutch_was = controls.is_held("clutch")


func _toggle_help() -> void:
	if hud.is_help_visible():
		_close_help()
	else:
		_open_help()


# --- Pętla wyścigu ------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_clock += delta
	_phase_time += delta
	var gas := controls.is_held("gas")
	var brake := controls.is_held("brake")
	var clutch := controls.is_held("clutch")
	var clutch_pressed := clutch and not _clutch_was
	_clutch_was = clutch

	if phase != Phase.FINISHED:
		player.throttle = 1.0 if gas else 0.0
		player.brake = 1.0 if brake else 0.0
		player.clutch_pedal = 1.0 if clutch else 0.0

	match phase:
		Phase.PREP:
			if clutch_pressed:
				_begin_staging()
		Phase.STAGING:
			player.brake = 0.0
		Phase.STAGED:
			player.brake = 0.0
			_wait_for_tree(clutch, delta)
		Phase.COUNTDOWN:
			player.brake = 0.0
			if not clutch and player.hold:
				_launch_player()
			if _clock >= _green_at:
				_set_phase(Phase.RACING)
		Phase.RACING:
			if player.hold:
				player.brake = 0.0
				if not clutch:
					_launch_player()
				elif _clock - _green_at > 1.2:
					hud.set_sub("PUŚĆ SPRZĘGŁO!", YELLOW, true)
		Phase.FINISHED:
			player.throttle = 0.0
			player.clutch_pedal = 1.0
			player.brake = 0.6

	_drive_rival()
	var p_prev := player.distance
	var r_prev := rival.car.distance
	player.step(delta)
	rival.car.step(delta)
	if phase == Phase.STAGING:
		_roll_to_line()
	_check_finish(p_prev, r_prev, delta)
	_track_driving_stats(delta)
	AudioManager.set_engine_rpm(player.rpm, player.throttle)


func _process(delta: float) -> void:
	_update_view(delta)
	_update_hint()
	if _result_shown == false and phase == Phase.FINISHED and _phase_time >= RESULT_DELAY:
		if _rival_finish < INF or _phase_time >= RESULT_DELAY + 3.0:
			_show_result()


func _set_phase(p: Phase) -> void:
	phase = p
	_phase_time = 0.0


func _begin_staging() -> void:
	_cold_staging = player.tire_temp < CarPhysics.TEMP_OPT_MIN
	_staging_at = _clock
	_set_phase(Phase.STAGING)
	hud.set_help_available(false)
	hud.set_sub("")


## Oba auta toczą się powoli ze strefy burnoutu do linii startu.
func _roll_to_line() -> void:
	var t := clampf(_phase_time / STAGE_ROLL_TIME, 0.0, 1.0)
	var eased := 1.0 - (1.0 - t) * (1.0 - t)
	var d := lerpf(PREP_DISTANCE, 0.0, eased)
	var v := -PREP_DISTANCE * 2.0 * (1.0 - t) / STAGE_ROLL_TIME
	for car in [player, rival.car]:
		car.distance = d
		car.speed = v
		car.wheel_speed = v
	if t >= 1.0:
		for car in [player, rival.car]:
			car.distance = 0.0
			car.speed = 0.0
			car.wheel_speed = 0.0
		_set_phase(Phase.STAGED)
		_stage_wait = 0.0
		_stage_delay = _rng.randf_range(0.6, 1.4)


## Choinka rusza, gdy gracz trzyma sprzęgło przez chwilę.
func _wait_for_tree(clutch: bool, delta: float) -> void:
	if clutch:
		_stage_wait += delta
		hud.set_sub("")
		if _stage_wait >= _stage_delay:
			_tree_start = _clock
			_green_at = _clock + AMBER_STEP * 3.0
			_set_phase(Phase.COUNTDOWN)
	else:
		_stage_wait = 0.0
		hud.set_sub("TRZYMAJ SPRZĘGŁO", YELLOW, true)


func _launch_player() -> void:
	player.hold = false
	hud.set_temp_visible(false)
	_player_launch = _clock
	_launch_rpm = player.rpm
	_spin_time = 0.0
	if _clock < _green_at:
		_falstart = true
		hud.show_message("FALSTART!", RED, 2.0)
		hud.set_sub("Sprzęgło puszczone przed zielonym", RED, false, 3.0)
		_vibrate(250)
	else:
		hud.set_sub("Reakcja %.3f s" % (_clock - _green_at), Color.WHITE, false, 2.5)
		_vibrate(40)


func _drive_rival() -> void:
	var c := rival.car
	match phase:
		Phase.PREP:
			rival.drive_prep()
		Phase.STAGING, Phase.STAGED:
			rival.drive_staged()
		_:
			if _rival_finish < INF:
				rival.drive_finished()
			elif c.hold:
				rival.drive_staged()
				if _green_at < INF and rival.wants_launch(_clock - _green_at):
					c.hold = false
					rival.launched = true
			else:
				rival.drive_race()


func _check_finish(p_prev: float, r_prev: float, delta: float) -> void:
	var t0 := _clock - delta
	if _sixty_time == INF and _player_launch < INF and player.distance >= SIXTY_FEET:
		var f6 := (SIXTY_FEET - p_prev) / maxf(player.distance - p_prev, 1e-6)
		_sixty_time = t0 + delta * f6 - _player_launch
	if _player_finish == INF and player.distance >= RACE_DISTANCE:
		var f := (RACE_DISTANCE - p_prev) / maxf(player.distance - p_prev, 1e-6)
		_player_finish = t0 + delta * f
		_trap_speed = player.speed
		_on_player_finish()
	if _rival_finish == INF and rival.car.distance >= RACE_DISTANCE:
		var f := (RACE_DISTANCE - r_prev) / maxf(rival.car.distance - r_prev, 1e-6)
		_rival_finish = t0 + delta * f
		if _player_finish == INF:
			hud.set_sub("Rywal już na mecie!", RED, false, 3.0)


func _track_driving_stats(delta: float) -> void:
	if phase != Phase.RACING or player.hold:
		return
	if player.limiter_cut:
		_limiter_time += delta
	if _clock - _player_launch < 1.2 and player.is_wheelspin():
		_spin_time += delta
	if not _launch_checked and _clock - _player_launch >= 0.9:
		_launch_checked = true
		_rate_launch()


func _rate_launch() -> void:
	if _falstart:
		return
	if _spin_time > 0.55:
		hud.show_message("UŚLIZG KÓŁ!", ORANGE)
	elif _launch_rpm < _launch_window.y:
		hud.show_message("ZA MAŁO OBROTÓW", ORANGE)
	elif _launch_rpm > _launch_window.z:
		hud.show_message("ZA DUŻO OBROTÓW", ORANGE)
	elif _player_launch - _green_at < 0.25:
		_perfect_start = true
		hud.show_message("IDEALNY START!", GREEN)
	else:
		hud.show_message("DOBRY START", Color.WHITE)


func _on_shift_up() -> void:
	if phase == Phase.FINISHED or get_tree().paused:
		return
	var rpm := player.rpm
	var g := player.gear
	if not player.shift_up():
		return
	_vibrate(20)
	if player.hold or g == 0:
		return
	_first_shift_done = true
	var opt := player.optimal_shift_rpm(g)
	if _limiter_time > 0.3:
		hud.show_message("ZA PÓŹNO", ORANGE, 0.8)
	elif rpm >= opt - 400.0:
		_perfect_shifts += 1
		hud.show_message("IDEALNA ZMIANA!", GREEN, 0.8)
	elif rpm >= opt - 1300.0:
		hud.show_message("DOBRA ZMIANA", Color.WHITE, 0.8)
	else:
		hud.show_message("ZA WCZEŚNIE", ORANGE, 0.8)
	_limiter_time = 0.0


func _on_shift_down() -> void:
	if phase == Phase.FINISHED or get_tree().paused:
		return
	if player.shift_down():
		_vibrate(20)
		_limiter_time = 0.0


func _on_player_finish() -> void:
	_set_phase(Phase.FINISHED)
	controls.enabled = false
	var won := _player_won()
	if _falstart:
		hud.show_message("FALSTART", RED, 2.5)
	elif won:
		hud.show_message("WYGRANA!", YELLOW, 2.5)
	else:
		hud.show_message("PRZEGRANA", RED, 2.5)
	hud.set_sub("")
	_vibrate(120 if won else 60)
	_settle_race(won)


## Wynik, rekord, postęp i nagroda zapisywane od razu na mecie — wyjście z wyścigu
## przed pokazaniem ekranu wyniku niczego nie zabiera.
func _settle_race(won: bool) -> void:
	var car_id := GameState.current_car_id()
	var et := _player_finish - _green_at
	var prev_best := GameState.best_time(car_id)
	var new_record := false
	if not _falstart:
		new_record = GameState.submit_time(car_id, et) and prev_best < INF
	var prog: Dictionary = GameState.data["progress"]
	prog["races"] = int(prog.get("races", 0)) + 1
	if won:
		prog["wins"] = int(prog.get("wins", 0)) + 1
		GameState.advance_rival_level(_race_level)
	GameState.request_save()
	_result = {
		"won": won,
		"falstart": _falstart,
		"level": _race_level,
		"next_level": GameState.rival_level(),
		"rival_nick": rival.nick,
		"et": et,
		"reaction": _player_launch - _green_at,
		"sixty": _sixty_time,
		"best": GameState.best_time(car_id),
		"new_record": new_record,
		"perfect_start": _perfect_start,
		"perfect_shifts": _perfect_shifts,
	}
	_reward = RaceRewards.compute(_result)
	Economy.add(Economy.CASH, int(_reward["total"]))


func _player_won() -> bool:
	return not _falstart and _player_finish < _rival_finish


func _show_result() -> void:
	_result_shown = true
	var unit := "mph" if _units == "mph" else "km/h"
	_result["speed_text"] = "%d %s" % [roundi(dash.speed_in_units(_trap_speed)), unit]
	_result["rival_et"] = _rival_finish - _green_at
	hud.visible = false
	# Ekran wyniku ma skalę zwykłych ekranów (na telefonie większą niż widok pod sceną wyścigu);
	# scena wyścigu pod nim przelicza się bez powiększenia.
	PixelScaler.set_zoom_wanted(false)
	result_screen = RESULT_SCENE.instantiate()
	add_child(result_screen)
	result_screen.retry_pressed.connect(_retry)
	result_screen.garage_pressed.connect(_to_garage)
	result_screen.shop_pressed.connect(_to_shop)
	result_screen.dealer_pressed.connect(_to_dealer)
	result_screen.show_result(_result, _reward)


# --- Widok ----------------------------------------------------------------------

func _update_view(delta: float) -> void:
	track.update_view(player, rival.car, delta)
	dash.update_car(player, player.optimal_shift_rpm(player.gear), delta)
	hud.set_progress(player.distance / RACE_DISTANCE, rival.car.distance / RACE_DISTANCE)
	hud.set_temp(player.tire_temp)
	var racing := _clock >= _green_at and phase != Phase.FINISHED
	hud.set_gap(rival.car.distance - player.distance, racing)
	if _player_finish < INF:
		hud.set_timer(_player_finish - _green_at)
	elif _green_at < INF:
		hud.set_timer(_clock - _green_at)
	else:
		hud.set_timer(0.0)
	_update_tree()


func _update_tree() -> void:
	var visible_tree := phase != Phase.PREP and (_green_at == INF or _clock < _green_at + 2.5)
	hud.set_tree_visible(visible_tree)
	if not visible_tree:
		return
	var pre := phase >= Phase.STAGING
	var staged := phase >= Phase.STAGED
	var amber := -1
	if _clock >= _tree_start and _clock < _green_at:
		amber = mini(2, int((_clock - _tree_start) / AMBER_STEP))
	var green := _clock >= _green_at
	hud.tree.set_column(0, pre, staged, amber, green and not _falstart, _falstart)
	hud.tree.set_column(1, pre, staged, amber, green, false)


# --- Pauza i nawigacja -----------------------------------------------------

func _toggle_pause() -> void:
	if _result_shown:
		return
	if get_tree().paused:
		_resume()
	else:
		get_tree().paused = true
		controls.release_all()
		hud.set_pause_visible(true)


func _resume() -> void:
	get_tree().paused = false
	hud.set_pause_visible(false)
	controls.release_all()
	_clutch_was = false
	# Pauza w trakcie odliczania: choinka startuje od nowa (palec mógł zejść ze sprzęgła).
	if phase == Phase.COUNTDOWN and player.hold:
		_tree_start = INF
		_green_at = INF
		_set_phase(Phase.STAGED)
		_stage_wait = 0.0


func _retry() -> void:
	get_tree().paused = false
	AudioManager.engine_stop()
	get_tree().reload_current_scene()


func _to_garage() -> void:
	get_tree().paused = false
	AudioManager.engine_stop()
	get_tree().change_scene_to_file(GARAGE_SCENE)


## Z podpowiedzi po przegranej: sklep części, z którego wraca się do garażu.
func _to_shop() -> void:
	get_tree().paused = false
	AudioManager.engine_stop()
	GameState.shop_back_scene = GARAGE_SCENE
	GameState.dyno_back_scene = GARAGE_SCENE
	get_tree().change_scene_to_file(SHOP_SCENE)


## Z podpowiedzi po pełnym tuningu: salon, z którego wraca się do garażu.
func _to_dealer() -> void:
	get_tree().paused = false
	AudioManager.engine_stop()
	GameState.dealer_back_scene = GARAGE_SCENE
	get_tree().change_scene_to_file(DEALER_SCENE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_inside_tree() and not get_tree().paused and not _result_shown and phase != Phase.FINISHED:
			_toggle_pause()


func _vibrate(ms: int) -> void:
	if bool(GameState.get_setting("vibration", true)):
		Input.vibrate_handheld(ms)
