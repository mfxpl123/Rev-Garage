extends Node
## Hak do testów w przeglądarce (tools/web_layout_test.js). Tworzy go PixelScaler tylko w wersji
## Web, gdy adres strony ma ?rgtest; zwykły gracz go nie uruchamia.
##
## Co 0,2 s zapisuje w window.rgTestState (JSON): scenę, rozmiar okna i widoku, skalę, wcięcia,
## przyciski i pedały z prostokątami w pikselach canvasu (test klika w nie jak gracz; pedały także
## z obszarem dotyku), stan wyścigu (faza, bieg, prędkość), stan konta w chmurze (CloudSave)
## oraz wynik audytu układu (LayoutAudit).

const INTERVAL := 0.2

var _js_window: JavaScriptObject
var _left := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_js_window = JavaScriptBridge.get_interface("window")


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0 or _js_window == null:
		return
	_left = INTERVAL
	var root := get_tree().root
	var scaler: Node = get_parent()
	var to_window := root.get_final_transform()
	var targets: Array = []
	for t in LayoutAudit.touch_targets(root):
		var r: Rect2 = to_window * t.rect
		var full: Rect2 = to_window * t.full
		var hit: Rect2 = to_window * t.hit
		targets.append({"path": t.path, "text": t.text, "disabled": t.disabled, "layer": t.layer,
			"button": t.button, "icon_only": t.icon_only, "pad": not t.button,
			"rect": [r.position.x, r.position.y, r.size.x, r.size.y], "size": [full.size.x, full.size.y],
			"hit": [hit.position.x, hit.position.y, hit.size.x, hit.size.y]})
	var scene := get_tree().current_scene
	var view := root.get_visible_rect().size
	# Wyścig: faza (race.gd Phase), bieg, prędkość, obroty silnika i z prędkości kół
	# (drive_rpm, według nich zmieniają biegi boty), obroty zmiany biegu (jak diody na desce),
	# trwająca zmiana biegu i otwarte okno instrukcji — test prowadzi auto klawiaturą.
	var race := {}
	if scene and scene.get("player") is CarPhysics:
		var p: CarPhysics = scene.get("player")
		var hud: Node = scene.get("hud")
		race = {"phase": int(scene.get("phase")), "gear": p.gear, "kmh": p.speed * 3.6,
			"rpm": p.rpm, "drive_rpm": p.drive_rpm(), "shift_rpm": p.optimal_shift_rpm(p.gear),
			"shifting": p.shift_timer > 0.0, "help": hud != null and hud.is_help_visible()}
	# Konto i zapis w chmurze (tools/web_cloud_test.js): stan (CloudSave.Status), e-mail, błąd, gotówka.
	var cloud := {}
	var cs := get_node_or_null("/root/CloudSave")
	if cs:
		cloud = {"status": int(cs.status), "status_name": cs.Status.find_key(cs.status), "text": cs.status_text(),
			"email": cs.account_email(), "uid": str(cs.meta.get("uid", "")), "error": cs.last_error,
			"cash": int(GameState.data["currencies"]["cash"])}
	var ins: Vector4 = scaler.insets
	var state := {
		"scene": scene.scene_file_path if scene else "",
		"window": [root.size.x, root.size.y],
		"view": [view.x, view.y],
		"scale": scaler.scale,
		"zoom": scaler.zoom,
		"insets": [ins.x, ins.y, ins.z, ins.w],
		"touch_min": scaler.touch_min,
		"paused": get_tree().paused,
		"targets": targets,
		"race": race,
		"cloud": cloud,
		"issues": Array(LayoutAudit.issues(root, scaler.ui_rect(), scaler.touch_min)),
		"frame": Engine.get_process_frames(),
	}
	_js_window.rgTestState = JSON.stringify(state)
