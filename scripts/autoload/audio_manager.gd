extends Node
## Dźwięk gry.
##
## Etap 1: szkielet — włączanie/wyłączanie dźwięku i interfejs, z którego będą
## korzystać ekrany. Pełny dźwięk silnika (płynna zmiana wysokości tonu wg obrotów)
## i efekty dochodzą w etapie 7; wtedy zmienia się tylko ten plik.

## Obroty, przy których próbka silnika gra z naturalną wysokością tonu.
const ENGINE_BASE_RPM := 3000.0

var sound_enabled := true
var _engine_rpm := 0.0
var _engine_running := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	sound_enabled = bool(GameState.get_setting("sound", true))
	_apply_mute()
	GameState.setting_changed.connect(_on_setting_changed)
	GameState.progress_reset.connect(_on_progress_reset)


func set_sound_enabled(enabled: bool) -> void:
	GameState.set_setting("sound", enabled)


## Krótki efekt interfejsu (kliknięcie przycisku itp.).
func play_ui(_sfx_name: StringName = &"click") -> void:
	pass  # Etap 7: odtwarzanie próbek.


func engine_start() -> void:
	_engine_running = true


func engine_stop() -> void:
	_engine_running = false


## Wywoływane co klatkę w wyścigu i na hamowni.
func set_engine_rpm(rpm: float, _throttle: float = 0.0) -> void:
	_engine_rpm = rpm


## Stosunek wysokości tonu do próbki bazowej dla danych obrotów.
static func pitch_for_rpm(rpm: float) -> float:
	return clampf(rpm / ENGINE_BASE_RPM, 0.25, 4.0)


func _apply_mute() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), not sound_enabled)


func _on_setting_changed(key: String, value: Variant) -> void:
	if key == "sound":
		sound_enabled = bool(value)
		_apply_mute()


func _on_progress_reset() -> void:
	sound_enabled = bool(GameState.get_setting("sound", true))
	_apply_mute()
