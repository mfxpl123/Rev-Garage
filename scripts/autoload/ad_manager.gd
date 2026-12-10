extends Node
## Reklamy nagradzane — na razie ATRAPA.
##
## Interfejs jest taki, jakiego będzie używać gra po podpięciu pluginu AdMob:
##   AdManager.show_rewarded("double_reward")
##   AdManager.reward_earned.connect(func(placement): ...)
## Atrapa pokazuje na chwilę planszę "Reklama (atrapa)" i wysyła sygnał nagrody.
## Po dodaniu pluginu wystarczy podmienić ciało metod _load_rewarded() i
## _show_rewarded_real() — reszta gry się nie zmienia.

signal rewarded_ad_ready
signal reward_earned(placement: String)
signal rewarded_ad_closed(placement: String)
signal rewarded_ad_failed(placement: String, reason: String)

## Oficjalny testowy identyfikator Google dla reklam nagradzanych (Android).
const TEST_REWARDED_UNIT_ANDROID := "ca-app-pub-3940256099942544/5224354917"

## Czas "oglądania" reklamy w atrapie (sekundy).
@export var stub_duration := 2.0

var use_stub := true
var _showing := false
var _overlay: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_rewarded()


func is_rewarded_ready() -> bool:
	return not _showing


func show_rewarded(placement: String) -> void:
	if _showing:
		rewarded_ad_failed.emit(placement, "busy")
		return
	if use_stub:
		_show_stub(placement)
	else:
		_show_rewarded_real(placement)


# --- Atrapa -----------------------------------------------------------------

func _load_rewarded() -> void:
	# TODO (plugin AdMob): wczytanie reklamy przez plugin.
	rewarded_ad_ready.emit.call_deferred()


func _show_rewarded_real(placement: String) -> void:
	# TODO (plugin AdMob): wyświetlenie reklamy; po nagrodzie reward_earned.emit(placement).
	rewarded_ad_failed.emit(placement, "no_plugin")


func _show_stub(placement: String) -> void:
	_showing = true
	_overlay = CanvasLayer.new()
	_overlay.layer = 100
	add_child(_overlay)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.05, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(bg)
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.theme_type_variation = &"TitleLabel"
	bg.add_child(label)
	var left := stub_duration
	while left > 0.0:
		label.text = "REKLAMA (ATRAPA)\n%d" % ceili(left)
		await get_tree().create_timer(0.25, true, false, true).timeout
		left -= 0.25
	_overlay.queue_free()
	_overlay = null
	_showing = false
	reward_earned.emit(placement)
	rewarded_ad_closed.emit(placement)
	_load_rewarded()
