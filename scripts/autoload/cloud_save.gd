extends Node
## Logowanie (Firebase Authentication) i zapis postępu w chmurze (Firestore). Opcjonalne:
## bez logowania gra działa jak dotąd (gość, zapis tylko w user://).
##
## Jak to działa (opis w CLAUDE.md, „Logowanie i zapis w chmurze”):
## - wybór konta to jedyny krok zależny od platformy: w przeglądarce Firebase JS SDK w oknie
##   Google (most window.rgAuth w web/shell.html); później na Androidzie i iOS wtyczka logowania
##   da token Google / Apple / Facebook, który trafi do [method sign_in_with_idp];
## - wszystko inne jest wspólne i idzie przez REST z GDScript: odnawianie sesji (securetoken),
##   zapis i odczyt dokumentu saves/{uid} (Firestore), usunięcie konta (identitytoolkit);
## - zapis jest przypięty do identyfikatora konta Firebase (uid), nie do dostawcy logowania:
##   Facebook i Apple dołączone później do tego samego konta trafią w ten sam zapis;
## - postęp wysyła się sam [constant UPLOAD_DELAY] s po każdym zapisie gry (wyścig, zakup…)
##   i przy wyjściu z gry; w przeglądarce przy chowaniu strony wysyła go strona (keepalive);
## - po zalogowaniu i po powrocie do gry: porównanie z chmurą ([method CloudSync.decide]);
##   dwa różne postępy → okno wyboru ([signal choice_needed]).

signal changed
## Krótki komunikat dla gracza (pokazuje go nakładka tego autoloadu).
signal toast(text: String)
## Na urządzeniu i w chmurze są różne postępy: gracz wybiera ([member choice]).
signal choice_needed
## Konto usunięte (dane w chmurze też).
signal account_deleted

enum Status { OFF, GUEST, SIGNING_IN, SYNCING, SYNCED, PENDING, OFFLINE, CHOICE, REAUTH, DELETING }

const CONFIG_PATH := "res://config/firebase.json"
## Kopia postępu z urządzenia sprzed wczytania zapisu z chmury (na wszelki wypadek).
const BACKUP_PATH := "user://save.before_cloud.json"
## Kopia zapisu z chmury, który gracz zastąpił postępem z urządzenia.
const CLOUD_BACKUP_PATH := "user://save.cloud_backup.json"
const UPLOAD_DELAY := 2.0
const RETRY_DELAY := 30.0
## Po tylu odrzuceniach zapisu z rzędu (warunek wersji) przerwa [constant RETRY_DELAY] s.
const MAX_CONFLICTS := 3
## Po powrocie do gry (inna karta, inna aplikacja) sprawdzamy chmurę, jeśli minęło tyle sekund.
const RECHECK_AFTER := 60.0
## Firebase usuwa konto tylko krótko po zalogowaniu (5 min); starsze logowanie trzeba powtórzyć.
const REAUTH_AGE := 240
## Dostawcy logowania: klucz w grze → identyfikator dostawcy w Firebase i nazwa dla gracza.
## Kolejni (facebook → "facebook.com", apple → "apple.com") dochodzą tylko tutaj i w moście
## platformy; zapis się nie zmienia.
const PROVIDERS := {
	"google": {"id": "google.com", "name": "Google"},
}

## Plik sesji (zmienna, żeby testy używały osobnego pliku).
var meta_path := "user://cloud.json"
var config := {}
var status := Status.OFF
## Ostatni problem do pokazania pod przyciskami (pusty, gdy wszystko w porządku).
var last_error := ""
## Zapisana sesja (user://cloud.json): uid, email, name, provider, refresh_token, synced_hash,
## cloud_update_time, last_sync; offer_shown zostaje także po wylogowaniu.
var meta := {}
## Okno wyboru: {"local": podsumowanie, "cloud": podsumowanie, "local_time", "cloud_time"}.
var choice := {}
## Testy: obiekt z request(method, url, headers, body) -> {"code", "body"} zamiast sieci.
var transport: Object = null
## Testy: lista dostawców zamiast tej z platformy (null = z platformy).
var provider_override: Variant = null
## Opóźnienia (zmienne, żeby testy nie czekały sekundami).
var upload_delay := UPLOAD_DELAY
var retry_delay := RETRY_DELAY

var _id_token := ""
var _id_expires := 0.0
var _busy := false
var _dirty := false
var _want_sync := false
var _pending_delete := false
## Kolejne odrzucenia zapisu z warunkiem wersji (zeruje je udany zapis).
var _conflicts := 0
var _choice_cloud := {}
var _last_check := -1e9
var _upload_timer: Timer
var _retry_timer: Timer
var _js: JavaScriptObject
var _js_cb: JavaScriptObject
var _js_ready := false
var _overlay: CanvasLayer
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_upload_timer = _make_timer(UPLOAD_DELAY, _on_upload_timer)
	_retry_timer = _make_timer(RETRY_DELAY, _on_retry_timer)
	_build_overlay()
	load_config()
	_load_meta()
	GameState.saved.connect(_on_saved)
	if OS.has_feature("web"):
		_web_init()
	_refresh_status()
	if is_signed_in() and is_available():
		_request_sync()


func _make_timer(wait: float, cb: Callable) -> Timer:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = wait
	t.timeout.connect(cb)
	add_child(t)
	return t


# --- Stan dla interfejsu ---------------------------------------------------------

func load_config(text: Variant = null) -> void:
	if text == null:
		text = FileAccess.get_file_as_string(CONFIG_PATH) if FileAccess.file_exists(CONFIG_PATH) else ""
	config = CloudSync.parse_config(str(text))


func is_configured() -> bool:
	return CloudSync.config_ready(config)


## Dostawcy logowania dostępni na tej platformie (klucze [constant PROVIDERS]).
func providers() -> Array:
	if provider_override != null:
		return provider_override
	if OS.has_feature("web") and _js != null:
		return ["google"]
	# Android / iOS: po dodaniu wtyczki logowania (CLAUDE.md, „Logowanie i zapis w chmurze”).
	return []


## Logowanie można pokazać graczowi (jest konfiguracja i sposób logowania na tej platformie).
func is_available() -> bool:
	return is_configured() and not providers().is_empty()


## Dlaczego logowanie jest niedostępne (pusty tekst, gdy jest dostępne).
func unavailable_reason() -> String:
	if is_available():
		return ""
	if providers().is_empty() and provider_override == null and not OS.has_feature("web"):
		return "Logowanie i zapis w chmurze będą w tej wersji aplikacji później. Na razie działają w wersji przeglądarkowej."
	return "Logowanie nie jest jeszcze skonfigurowane (projekt Firebase)."


func is_signed_in() -> bool:
	return str(meta.get("refresh_token", "")) != "" and str(meta.get("uid", "")) != ""


func account_email() -> String:
	var email := str(meta.get("email", ""))
	return email if email != "" else str(meta.get("name", ""))


func account_provider_name() -> String:
	for key in PROVIDERS:
		if PROVIDERS[key]["id"] == str(meta.get("provider", "")):
			return str(PROVIDERS[key]["name"])
	return str(meta.get("provider", ""))


static func provider_name(key: String) -> String:
	return str(PROVIDERS.get(key, {}).get("name", key))


func is_busy() -> bool:
	return status in [Status.SIGNING_IN, Status.DELETING] or _busy


func status_text() -> String:
	match status:
		Status.OFF:
			return unavailable_reason()
		Status.GUEST:
			return "Grasz jako gość: postęp jest zapisany tylko na tym urządzeniu."
		Status.SIGNING_IN:
			return "Logowanie… Wybierz konto w oknie %s." % provider_name("google")
		Status.SYNCING:
			return "Sprawdzam zapis w chmurze…"
		Status.SYNCED:
			var t := int(meta.get("last_sync", 0))
			if t > 0:
				return "Postęp zapisany w chmurze: %s." % CloudSync.format_unix(t + _bias() * 60)
			return "Postęp zapisany w chmurze."
		Status.PENDING:
			return "Nowy postęp czeka na zapis w chmurze."
		Status.OFFLINE:
			return "Brak połączenia z chmurą. Postęp zapisze się, gdy wróci internet."
		Status.CHOICE:
			return "Na urządzeniu i w chmurze są różne postępy. Wybierz, który zostaje."
		Status.REAUTH:
			return "Żeby usunąć konto, zaloguj się jeszcze raz (zabezpieczenie Google)."
		Status.DELETING:
			return "Usuwam konto i dane z chmury…"
	return ""


## Jednorazowa propozycja logowania po wygranej (ekran wyniku).
func should_offer() -> bool:
	return is_available() and not is_signed_in() and not bool(meta.get("offer_shown", false))


func mark_offer_shown() -> void:
	meta["offer_shown"] = true
	_save_meta()


func _refresh_status() -> void:
	if not is_available():
		status = Status.OFF
	elif not is_signed_in():
		if status not in [Status.SIGNING_IN]:
			status = Status.GUEST
	changed.emit()


func _set_status(s: Status) -> void:
	status = s
	changed.emit()


# --- Logowanie -------------------------------------------------------------------

## Przycisk „Zaloguj przez …”. W przeglądarce okno Google otwiera już strona przy dotknięciu
## przycisku (strefa dotyku, [method web_set_zone]); tu tylko stan i zapasowe wywołanie.
func sign_in(provider: String) -> void:
	if not is_available() or not provider in providers():
		last_error = unavailable_reason()
		changed.emit()
		return
	if (is_signed_in() and status != Status.REAUTH) or status == Status.SIGNING_IN:
		return
	last_error = ""
	if _js != null:
		var res := str(_js.signIn(provider))
		_on_web_start(res)
	elif transport != null and transport.has_method("sign_in"):
		_set_status(Status.SIGNING_IN)
		_on_sign_in_result(await transport.sign_in(provider))
	else:
		last_error = unavailable_reason()
		changed.emit()


## Logowanie tokenem dostawcy z wtyczki platformy (Android, iOS): [param post_body] jak
## w Identity Toolkit, np. "id_token=…&providerId=google.com" albo "access_token=…&providerId=facebook.com".
func sign_in_with_idp(post_body: String) -> void:
	if not is_configured():
		return
	_set_status(Status.SIGNING_IN)
	var body := {"postBody": post_body, "requestUri": "http://localhost", "returnSecureToken": true,
		"returnIdpCredential": true}
	var r := await _http("POST", _auth_url("accounts:signInWithIdp"), ["Content-Type: application/json"],
		JSON.stringify(body))
	var d: Variant = CloudSync.parse_json(str(r["body"])) if int(r["code"]) == 200 else null
	if d is Dictionary and str(d.get("refreshToken", "")) != "":
		_on_sign_in_result({"ok": true, "idToken": d.get("idToken", ""), "refreshToken": d["refreshToken"],
			"uid": d.get("localId", ""), "email": d.get("email", ""), "name": d.get("displayName", ""),
			"provider": d.get("providerId", ""),
			"expiresAt": (Time.get_unix_time_from_system() + float(d.get("expiresIn", "3600"))) * 1000.0})
	else:
		_on_sign_in_result({"ok": false, "error": CloudSync.error_code(str(r["body"])) if int(r["code"]) else "network"})


## Wynik logowania z mostu platformy: {"ok", "idToken", "refreshToken", "uid", "email", "name",
## "provider", "expiresAt" (ms)} albo {"ok": false, "error": kod}.
func _on_sign_in_result(res: Dictionary) -> void:
	if not bool(res.get("ok", false)):
		last_error = sign_in_error_text(str(res.get("error", "")))
		status = Status.REAUTH if _pending_delete else Status.GUEST
		if not is_available():
			status = Status.OFF
		changed.emit()
		return
	var uid := str(res.get("uid", ""))
	if _pending_delete:
		if uid != str(meta.get("uid", "")):
			last_error = "To inne konto. Zaloguj się na konto, które chcesz usunąć."
			_set_status(Status.REAUTH)
			return
		_take_tokens(res)
		_continue_delete()
		return
	# Po zalogowaniu propozycja logowania po wygranej już się nie pokaże (także po wylogowaniu).
	meta = {"uid": uid, "email": str(res.get("email", "")), "name": str(res.get("name", "")),
		"provider": str(res.get("provider", "")), "refresh_token": "", "synced_hash": "",
		"cloud_update_time": "", "last_sync": 0, "offer_shown": true}
	_take_tokens(res)
	last_error = ""
	toast.emit("Zalogowano: %s" % account_email())
	_set_status(Status.SYNCING)
	_request_sync()


func _take_tokens(res: Dictionary) -> void:
	_id_token = str(res.get("idToken", ""))
	_id_expires = float(res.get("expiresAt", 0.0)) / 1000.0
	if _id_expires <= 0.0:
		_id_expires = Time.get_unix_time_from_system() + 3000.0
	meta["refresh_token"] = str(res.get("refreshToken", ""))
	_save_meta()


static func sign_in_error_text(code: String) -> String:
	var c := code.trim_prefix("auth/")
	match c:
		"popup-blocked":
			return "Przeglądarka zablokowała okno logowania. Dotknij przycisku jeszcze raz."
		"popup-closed-by-user", "cancelled-popup-request", "user-cancelled", "cancelled":
			return "Logowanie przerwane."
		"network-request-failed", "network":
			return "Brak połączenia z internetem."
		"unauthorized-domain":
			return "Ta strona nie jest na liście domen logowania w Firebase (Authorized domains)."
		"operation-not-allowed", "OPERATION_NOT_ALLOWED":
			return "Logowanie tym kontem jest wyłączone w konsoli Firebase."
		"not-ready":
			return "Logowanie jeszcze się wczytuje. Spróbuj za chwilę."
		"unavailable", "sdk-failed":
			return "Nie udało się wczytać logowania. Sprawdź internet i odśwież stronę."
		"account-exists-with-different-credential":
			return "Ten e-mail jest już przypisany do konta z innym sposobem logowania."
	return "Nie udało się zalogować (%s)." % (c if c != "" else "nieznany błąd")


## Wylogowanie: najpierw próba wysłania niezapisanego postępu; postęp zostaje na urządzeniu.
func sign_out() -> void:
	if not is_signed_in():
		return
	if _dirty and status != Status.CHOICE and not _pending_delete:
		_upload_timer.stop()
		await _flush_now()
	_end_session("")
	toast.emit("Wylogowano. Postęp zostaje na tym urządzeniu.")


func _end_session(message: String) -> void:
	var keep_offer := bool(meta.get("offer_shown", false))
	meta = {"offer_shown": keep_offer} if keep_offer else {}
	_save_meta()
	_end_session_state()
	last_error = message
	status = Status.GUEST if is_available() else Status.OFF
	changed.emit()
	if message != "":
		toast.emit(message)


func _end_session_state() -> void:
	_id_token = ""
	_id_expires = 0.0
	_dirty = false
	_want_sync = false
	_pending_delete = false
	_conflicts = 0
	choice = {}
	_choice_cloud = {}
	_upload_timer.stop()
	_retry_timer.stop()
	_web_set_pending({})


## „Anuluj” w trakcie logowania (np. okno Google zamknięte tak, że przeglądarka tego nie zgłosiła).
func cancel_sign_in() -> void:
	if status != Status.SIGNING_IN:
		return
	if _js != null:
		_js.cancel()
	last_error = ""
	_refresh_status()


# --- Usuwanie konta --------------------------------------------------------------

## „Usuń konto i dane” (po potwierdzeniu): dokument w Firestore, potem konto Firebase.
## Postęp na urządzeniu zostaje (jako gość). Starsze logowanie: najpierw ponowne zalogowanie.
func delete_account() -> void:
	if not is_signed_in() or _pending_delete:
		return
	_pending_delete = true
	_upload_timer.stop()
	last_error = ""
	_set_status(Status.DELETING)
	await _wait_idle()
	if not await _ensure_token():
		_pending_delete = false
		if is_signed_in():
			last_error = "Nie udało się połączyć z chmurą. Spróbuj jeszcze raz."
			_set_status(Status.OFFLINE)
		return
	var auth_time := int(CloudSync.jwt_claims(_id_token).get("auth_time", 0))
	if Time.get_unix_time_from_system() - auth_time > REAUTH_AGE:
		_set_status(Status.REAUTH)
		return
	await _continue_delete()


## Rezygnacja z usuwania w trakcie ponownego logowania.
func cancel_delete() -> void:
	if not _pending_delete:
		return
	_pending_delete = false
	last_error = ""
	_set_status(Status.SYNCED)
	_request_sync()


func _continue_delete() -> void:
	_set_status(Status.DELETING)
	var r := await _fs("DELETE")
	if int(r["code"]) not in [200, 404]:
		_delete_failed(r)
		return
	var r2 := await _http("POST", _auth_url("accounts:delete"), ["Content-Type: application/json"],
		JSON.stringify({"idToken": _id_token}))
	var code := CloudSync.error_code(str(r2["body"]))
	if int(r2["code"]) == 200 or code == "USER_NOT_FOUND":
		_end_session("")
		toast.emit("Konto i zapis w chmurze usunięte. Postęp na tym urządzeniu został.")
		account_deleted.emit()
	elif code in ["CREDENTIAL_TOO_OLD_LOGIN_AGAIN", "TOKEN_EXPIRED", "INVALID_ID_TOKEN"]:
		_set_status(Status.REAUTH)
	else:
		_delete_failed(r2)


func _delete_failed(r: Dictionary) -> void:
	_pending_delete = false
	last_error = "Nie udało się usunąć konta (%s). Spróbuj jeszcze raz." % _http_problem(r)
	_set_status(Status.OFFLINE if int(r["code"]) == 0 else Status.SYNCED)


# --- Wybór postępu ---------------------------------------------------------------

## Gracz wybrał w oknie wyboru: true = zostaje postęp z urządzenia, false = z chmury.
func resolve_choice(keep_local: bool) -> void:
	if status != Status.CHOICE:
		return
	var cloud := _choice_cloud
	choice = {}
	_choice_cloud = {}
	if keep_local:
		# Zastępowany zapis z chmury zostaje na urządzeniu (na wszelki wypadek).
		if cloud.get("payload") is Dictionary:
			var f := FileAccess.open(CLOUD_BACKUP_PATH, FileAccess.WRITE)
			if f:
				f.store_string(JSON.stringify(cloud["payload"], "\t"))
		meta["cloud_update_time"] = str(cloud.get("update_time", ""))
		meta["synced_hash"] = ""
		_dirty = true
		_set_status(Status.SYNCING)
		_pump()
	else:
		_download(cloud)
		_pump()


# --- Synchronizacja --------------------------------------------------------------

func _on_saved() -> void:
	if not is_signed_in() or _pending_delete or not is_available():
		return
	_dirty = true
	if status == Status.SYNCED:
		_set_status(Status.PENDING)
	_upload_timer.start(upload_delay)
	_web_update_pending()


func _on_upload_timer() -> void:
	_pump()


func _on_retry_timer() -> void:
	if is_signed_in() and (_dirty or _want_sync):
		_pump()


func _request_sync() -> void:
	_want_sync = true
	_pump()


## Kolejka operacji sieciowych: jedna naraz (sprawdzenie chmury przed wysłaniem).
func _pump() -> void:
	if _busy:
		return
	_busy = true
	var rounds := 0
	while is_signed_in() and not _pending_delete and rounds < 6:
		rounds += 1
		if _want_sync:
			_want_sync = false
			if not await _sync():
				break
		elif _dirty and status != Status.CHOICE:
			if not await _upload():
				break
		else:
			break
	_busy = false
	if is_signed_in() and (_dirty or _want_sync) and status != Status.CHOICE and not _pending_delete \
			and _retry_timer.is_stopped() and _upload_timer.is_stopped():
		_retry_timer.start(retry_delay)


func _wait_idle() -> void:
	while _busy:
		await get_tree().process_frame


## Wysyła od razu (wyjście z gry, wylogowanie).
func _flush_now() -> void:
	await _wait_idle()
	if is_signed_in() and _dirty and status != Status.CHOICE:
		_busy = true
		await _upload()
		_busy = false


## Porównanie z chmurą i decyzja. Zwraca false przy problemie z siecią.
func _sync() -> bool:
	if status != Status.CHOICE:
		_set_status(Status.SYNCING)
	if not await _ensure_token():
		return false
	var r := await _fs("GET")
	var cloud := {"payload": null, "hash": "", "update_time": "", "platform": ""}
	if int(r["code"]) == 200:
		var doc: Variant = CloudSync.parse_json(str(r["body"]))
		if doc is Dictionary:
			cloud = CloudSync.from_document(doc)
	elif int(r["code"]) != 404:
		_net_problem(r)
		return false
	_last_check = Time.get_ticks_msec() / 1000.0
	var local := GameState.cloud_payload()
	var local_hash := CloudSync.payload_hash(local)
	var cloud_payload: Variant = cloud["payload"]
	var decision := CloudSync.decide(local_hash, str(cloud["hash"]), str(meta.get("synced_hash", "")),
		CloudSync.is_fresh(local), cloud_payload is Dictionary and CloudSync.is_fresh(cloud_payload))
	match decision:
		CloudSync.SAME:
			meta["synced_hash"] = local_hash
			meta["cloud_update_time"] = str(cloud["update_time"])
			_mark_synced()
		CloudSync.UPLOAD:
			meta["cloud_update_time"] = str(cloud["update_time"])
			_dirty = true
		CloudSync.DOWNLOAD:
			_download(cloud)
		CloudSync.ASK:
			_choice_cloud = cloud
			choice = {"local": CloudSync.summary(local), "cloud": CloudSync.summary(cloud_payload),
				"local_time": _local_save_time(), "cloud_time": CloudSync.format_time(str(cloud["update_time"]), _bias())}
			_set_status(Status.CHOICE)
			choice_needed.emit()
			_show_choice()
	return true


func _download(cloud: Dictionary) -> void:
	var local := GameState.cloud_payload()
	if not CloudSync.is_fresh(local):
		var f := FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(GameState.data, "\t"))
	GameState.adopt_payload(cloud["payload"])
	meta["synced_hash"] = str(cloud["hash"])
	meta["cloud_update_time"] = str(cloud["update_time"])
	# Po wczytaniu gra mogła poprawić zapis (nowsza wersja): wtedy wyśle poprawiony.
	_dirty = CloudSync.payload_hash(GameState.cloud_payload()) != str(cloud["hash"])
	_mark_synced()
	toast.emit("Wczytano postęp z chmury.")


## Wysyła postęp. Zwraca false przy problemie z siecią (ponowna próba za [constant RETRY_DELAY] s).
func _upload() -> bool:
	var local := GameState.cloud_payload()
	var h := CloudSync.payload_hash(local)
	if h == str(meta.get("synced_hash", "")) and str(meta.get("cloud_update_time", "")) != "":
		_dirty = false
		_mark_synced()
		return true
	if not await _ensure_token():
		return false
	var r := await _http("POST", _commit_url(), _auth_headers(), JSON.stringify(_commit_body(local)))
	var code := int(r["code"])
	if code == 200:
		meta["cloud_update_time"] = CloudSync.commit_update_time(CloudSync.parse_json(str(r["body"])))
		meta["synced_hash"] = h
		_conflicts = 0
		_dirty = CloudSync.payload_hash(GameState.cloud_payload()) != h
		_mark_synced()
		return true
	var err := CloudSync.error_code(str(r["body"]))
	if code in [404, 409] or err in ["FAILED_PRECONDITION", "ALREADY_EXISTS", "NOT_FOUND", "ABORTED"]:
		# W chmurze jest inny zapis niż ostatnio widziany (np. z drugiego telefonu): porównanie.
		# Gdyby warunek nie przechodził mimo porównania, po kilku próbach przerwa zamiast pętli.
		_conflicts += 1
		if _conflicts >= MAX_CONFLICTS:
			_conflicts = 0
			last_error = "Chmura nie przyjęła zapisu. Spróbuję ponownie za chwilę."
			_set_status(Status.OFFLINE)
			_retry_timer.start(retry_delay)
			return false
		_want_sync = true
		return true
	if code == 401:
		_id_token = ""
		_want_sync = true
		return true
	_net_problem(r)
	return false


## Treść documents:commit z postępem i warunkiem: zapis przejdzie tylko na ostatnio widzianą
## wersję w chmurze (albo gdy dokumentu jeszcze nie ma).
func _commit_body(payload: Dictionary) -> Dictionary:
	var doc := CloudSync.to_document(payload, _game_version(), OS.get_name())
	return CloudSync.commit_body(str(config.get("projectId", "")), str(meta.get("uid", "")), doc,
		str(meta.get("cloud_update_time", "")))


func _mark_synced() -> void:
	meta["last_sync"] = int(Time.get_unix_time_from_system())
	_save_meta()
	last_error = ""
	_retry_timer.stop()
	if _dirty:
		_set_status(Status.PENDING)
		_upload_timer.start(upload_delay)
	else:
		_set_status(Status.SYNCED)
	_web_update_pending()


func _net_problem(r: Dictionary) -> void:
	var code := int(r["code"])
	if code == 403:
		last_error = "Chmura odrzuciła zapis (reguły Firestore)."
	elif code != 0 and code < 500:
		last_error = "Błąd zapisu w chmurze (%s)." % _http_problem(r)
	else:
		last_error = ""
	_set_status(Status.OFFLINE)
	_retry_timer.start(retry_delay)


static func _http_problem(r: Dictionary) -> String:
	var code := int(r["code"])
	if code == 0:
		return "brak połączenia"
	var err := CloudSync.error_code(str(r["body"]))
	return "%d %s" % [code, err] if err != "" else str(code)


## Ważny token ID (odnawiany z refresh tokenu). False: brak sieci albo sesja się skończyła.
func _ensure_token() -> bool:
	if _id_token != "" and Time.get_unix_time_from_system() < _id_expires - 120.0:
		return true
	var body := "grant_type=refresh_token&refresh_token=" + str(meta.get("refresh_token", "")).uri_encode()
	var r := await _http("POST", _token_url(), ["Content-Type: application/x-www-form-urlencoded"], body)
	if not is_signed_in():
		return false
	if int(r["code"]) == 200:
		var d: Variant = CloudSync.parse_json(str(r["body"]))
		if d is Dictionary and str(d.get("id_token", "")) != "":
			_id_token = str(d["id_token"])
			_id_expires = Time.get_unix_time_from_system() + float(str(d.get("expires_in", "3600")))
			if str(d.get("refresh_token", "")) != "":
				meta["refresh_token"] = str(d["refresh_token"])
				_save_meta()
			_web_update_pending()
			return true
	var err := CloudSync.error_code(str(r["body"]))
	if CloudSync.is_session_dead(err):
		await _cleanup_if_deleted()
		_end_session("Sesja wygasła albo konto zostało usunięte. Zaloguj się ponownie.")
		return false
	_net_problem(r)
	return false


## Konto usunięte na innym urządzeniu albo na stronie, a ten telefon zdążył jeszcze zapisać
## postęp (token ID działa do końca swojej godziny): póki token jest ważny, sprawdzamy, czy konta
## naprawdę nie ma, i usuwamy osierocony zapis. Odświeżenie tokenu zgłasza to różnie
## (USER_NOT_FOUND na serwerze, INVALID_REFRESH_TOKEN w emulatorze), lookup jednoznacznie.
func _cleanup_if_deleted() -> void:
	if _id_token == "" or Time.get_unix_time_from_system() >= _id_expires - 5.0:
		return
	var r := await _http("POST", _auth_url("accounts:lookup"), ["Content-Type: application/json"],
		JSON.stringify({"idToken": _id_token}))
	if int(r["code"]) == 400 and CloudSync.error_code(str(r["body"])) == "USER_NOT_FOUND":
		await _fs("DELETE")


# --- Sieć ------------------------------------------------------------------------

func _auth_url(method: String) -> String:
	var emu := _emulator("auth")
	var base := (emu + "/identitytoolkit.googleapis.com") if emu != "" else "https://identitytoolkit.googleapis.com"
	return "%s/v1/%s?key=%s" % [base, method, str(config.get("apiKey", "")).uri_encode()]


func _token_url() -> String:
	var emu := _emulator("auth")
	var base := (emu + "/securetoken.googleapis.com") if emu != "" else "https://securetoken.googleapis.com"
	return "%s/v1/token?key=%s" % [base, str(config.get("apiKey", "")).uri_encode()]


func _doc_url() -> String:
	var emu := _emulator("firestore")
	var base := emu if emu != "" else "https://firestore.googleapis.com"
	return "%s/v1/projects/%s/databases/(default)/documents/saves/%s" % [base,
		str(config.get("projectId", "")).uri_encode(), str(meta.get("uid", "")).uri_encode()]


func _commit_url() -> String:
	var emu := _emulator("firestore")
	var base := emu if emu != "" else "https://firestore.googleapis.com"
	return "%s/v1/projects/%s/databases/(default)/documents:commit" % [base,
		str(config.get("projectId", "")).uri_encode()]


func _auth_headers() -> PackedStringArray:
	return PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + _id_token])


## Adres emulatora Firebase z konfiguracji (tylko testy lokalne: tools/cloud_emulator_test.sh).
func _emulator(kind: String) -> String:
	var emu: Variant = config.get("emulator")
	return str(emu.get(kind, "")).trim_suffix("/") if emu is Dictionary else ""


## Dokument saves/{uid}: GET albo DELETE (zapis: documents:commit, [method _upload]).
func _fs(method: String) -> Dictionary:
	return await _http(method, _doc_url(), _auth_headers(), "")


func _http(method: String, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	if transport != null:
		return await transport.request(method, url, headers, body)
	var req := HTTPRequest.new()
	req.timeout = 20.0
	req.use_threads = not OS.has_feature("web")
	add_child(req)
	var m: int = {"GET": HTTPClient.METHOD_GET, "POST": HTTPClient.METHOD_POST,
		"PATCH": HTTPClient.METHOD_PATCH, "DELETE": HTTPClient.METHOD_DELETE}[method]
	if req.request(url, headers, m, body) != OK:
		req.queue_free()
		return {"code": 0, "body": ""}
	var res: Array = await req.request_completed
	req.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"code": 0, "body": ""}
	return {"code": int(res[1]), "body": (res[3] as PackedByteArray).get_string_from_utf8()}


# --- Zapis sesji -----------------------------------------------------------------

func _load_meta() -> void:
	var parsed: Variant = CloudSync.parse_json(FileAccess.get_file_as_string(meta_path)) \
		if FileAccess.file_exists(meta_path) else null
	meta = parsed if parsed is Dictionary else {}


## Wczytuje sesję od nowa (testy po zmianie [member meta_path]).
func reload_meta() -> void:
	_end_session_state()
	_load_meta()
	_refresh_status()


func _save_meta() -> void:
	var f := FileAccess.open(meta_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(meta, "\t"))


func _local_save_time() -> String:
	var t := FileAccess.get_modified_time(GameState.save_path)
	return CloudSync.format_unix(int(t) + _bias() * 60) if t > 0 else ""


static func _bias() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0))


static func _game_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


# --- Cykl życia aplikacji ---------------------------------------------------------

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if is_signed_in() and _dirty:
				_upload_timer.stop()
				_pump()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_recheck()


## Powrót do gry: chmura mogła się zmienić na innym urządzeniu.
func _recheck() -> void:
	if is_signed_in() and is_available() and status in [Status.SYNCED, Status.OFFLINE, Status.PENDING] \
			and Time.get_ticks_msec() / 1000.0 - _last_check > RECHECK_AFTER:
		_request_sync()


# --- Most przeglądarki (web/shell.html, window.rgAuth) -----------------------------

func _web_init() -> void:
	_js = JavaScriptBridge.get_interface("rgAuth")
	if _js == null:
		return
	if not is_configured():
		_js = null
		return
	_js_cb = JavaScriptBridge.create_callback(_on_web_event)
	_js.onEvent = _js_cb
	_js.init(JSON.stringify(config))


func _on_web_event(args: Array) -> void:
	var ev: Variant = CloudSync.parse_json(str(args[0])) if args.size() > 0 else null
	if ev is Dictionary:
		_handle_web_event.call_deferred(ev)


func _handle_web_event(ev: Dictionary) -> void:
	match str(ev.get("type", "")):
		"ready":
			_js_ready = bool(ev.get("ok", false))
			if not _js_ready:
				last_error = sign_in_error_text("sdk-failed")
			changed.emit()
		"tap":
			_on_web_start(str(ev.get("status", "")))
		"signin":
			_on_sign_in_result(ev)
		"page":
			if bool(ev.get("visible", false)):
				_recheck()
			elif is_signed_in() and _dirty:
				_upload_timer.stop()
				_pump()
		"flushed":
			# Strona wysłała postęp przy chowaniu karty (keepalive), a karta żyje dalej.
			if int(ev.get("status", 0)) == 200 and str(ev.get("hash", "")) != "":
				var d: Variant = CloudSync.parse_json(str(ev.get("body", "")))
				if d is Dictionary and is_signed_in() and CloudSync.commit_update_time(d) != "":
					meta["cloud_update_time"] = CloudSync.commit_update_time(d)
					meta["synced_hash"] = str(ev["hash"])
					_dirty = CloudSync.payload_hash(GameState.cloud_payload()) != str(ev["hash"])
					_mark_synced()


## Odpowiedź strony na rozpoczęcie logowania (dotknięcie przycisku albo wywołanie z Godota).
func _on_web_start(res: String) -> void:
	match res:
		"started", "busy":
			last_error = ""
			if status != Status.SIGNING_IN:
				_set_status(Status.SIGNING_IN)
		"":
			pass
		_:
			last_error = sign_in_error_text(res)
			changed.emit()


## Prostokąt przycisku logowania w pikselach canvasu: strona otwiera okno Google od razu
## w obsłudze dotknięcia (Safari blokuje okna otwarte później, a Godot obsługuje dotyk
## dopiero w następnej klatce). Pusty prostokąt usuwa strefę.
func web_set_zone(id: int, provider: String, r: Rect2) -> void:
	if _js == null:
		return
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		_js.clearZone(str(id))
	else:
		_js.setZone(str(id), provider, r.position.x, r.position.y, r.size.x, r.size.y)


## Treść do wysłania przez stronę przy chowaniu karty (fetch keepalive), gdy postęp czeka.
func _web_update_pending() -> void:
	if _js == null:
		return
	if not is_signed_in() or not _dirty or _id_token == "" or _pending_delete or status == Status.CHOICE:
		_web_set_pending({})
		return
	var local := GameState.cloud_payload()
	_web_set_pending({"url": _commit_url(), "method": "POST",
		"headers": {"Content-Type": "application/json", "Authorization": "Bearer " + _id_token},
		"body": JSON.stringify(_commit_body(local)), "hash": CloudSync.payload_hash(local)})


func _web_set_pending(p: Dictionary) -> void:
	if _js != null:
		_js.setPending(JSON.stringify(p) if not p.is_empty() else "")


# --- Nakładka: komunikaty i okno wyboru ---------------------------------------------

func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 90
	add_child(_overlay)
	_toast_panel = PanelContainer.new()
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_panel.modulate.a = 0.0
	_toast_panel.visible = false
	_toast_label = Label.new()
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.custom_minimum_size = Vector2(220, 0)
	_toast_panel.add_child(_toast_label)
	_overlay.add_child(_toast_panel)
	toast.connect(_show_toast)


func _show_toast(text: String) -> void:
	_toast_label.text = text
	var view := get_viewport().get_visible_rect().size
	_toast_label.custom_minimum_size.x = minf(300.0, view.x - 24.0)
	_toast_panel.reset_size()
	var sz := _toast_panel.get_combined_minimum_size()
	# Na górze, na pasku walut: na dole komunikat zasłaniałby przyciski okien (ZAMKNIJ, WRÓĆ).
	_toast_panel.position = Vector2(floorf((view.x - sz.x) * 0.5), PixelScaler.insets.y + 3.0)
	_toast_panel.visible = true
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.12)
	_toast_tween.tween_interval(2.6)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.3)
	_toast_tween.tween_callback(func() -> void: _toast_panel.visible = false)


func _show_choice() -> void:
	for c in _overlay.get_children():
		if c.has_method("is_save_choice"):
			return
	var dialog: Control = load("res://scripts/ui/save_choice_dialog.gd").new()
	dialog.setup(choice)
	_overlay.add_child(dialog)


## Nakładka z oknami tego autoloadu (testy i zrzuty).
func overlay() -> CanvasLayer:
	return _overlay
