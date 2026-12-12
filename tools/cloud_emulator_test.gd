extends SceneTree
## Test logowania i zapisu w chmurze na emulatorach Firebase (Authentication + Firestore):
## prawdziwe zapytania REST z gry (CloudSave) i reguły z firebase/firestore.rules.
## Uruchamia go tools/cloud_emulator_test.sh (emulatory startują i kończą się same):
##   tools/cloud_emulator_test.sh
## albo przy działających emulatorach (auth 9099, firestore 8080, projekt demo-rev-garage):
##   godot --headless --path . -s tools/cloud_emulator_test.gd
## Zapis gry i stan konta idą do osobnych plików testowych; prawdziwy postęp jest nietknięty.

const PROJECT := "demo-rev-garage"
const AUTH := "http://127.0.0.1:9099"
const FIRESTORE := "http://127.0.0.1:8080"
const SAVE := "user://emulator_test_save.json"
const META := "user://emulator_test_cloud.json"

var _ok := 0
var _fail := 0
var cs: Node
var gs: Node
var S: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	if cond:
		_ok += 1
		print("  OK  ", what)
	else:
		_fail += 1
		printerr("  BŁĄD ", what)


func _run() -> void:
	await process_frame
	gs = root.get_node("GameState")
	cs = root.get_node("CloudSave")
	S = cs.Status
	var real_save: String = gs.save_path
	var real_meta: String = cs.meta_path
	var real_data: Dictionary = gs.data.duplicate(true)
	gs.save_path = SAVE
	cs.meta_path = META
	for p in [SAVE, SAVE + ".bak", META]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	cs.provider_override = ["google"]
	cs.upload_delay = 0.05
	cs.retry_delay = 0.5
	cs.load_config(JSON.stringify({"apiKey": "fake-api-key", "authDomain": "localhost", "projectId": PROJECT,
		"appId": "1:1:web:1", "emulator": {"auth": AUTH, "firestore": FIRESTORE}}))
	cs.reload_meta()

	if not await _emulators_up():
		printerr("Emulatory Firebase nie odpowiadają (auth %s, firestore %s)." % [AUTH, FIRESTORE])
		quit(2)
		return
	await _http("DELETE", "%s/emulator/v1/projects/%s/accounts" % [AUTH, PROJECT])
	await _http("DELETE", "%s/emulator/v1/projects/%s/databases/(default)/documents" % [FIRESTORE, PROJECT])

	print("Pierwsze logowanie: postęp z urządzenia trafia do chmury")
	gs.data = gs.default_data()
	gs.data["currencies"]["cash"] = 4321
	gs.data["progress"]["races"] = 7
	gs.data["progress"]["wins"] = 4
	gs.save_game()
	cs.sign_in_with_idp(_google("g-alice", "alice@example.com"))
	await _wait([S.SYNCED], 8.0)
	_check(cs.status == S.SYNCED and cs.is_signed_in(), "zalogowano i zsynchronizowano (%s)" % cs.status_text())
	_check(cs.account_email() == "alice@example.com" and cs.account_provider_name() == "Google", "e-mail i dostawca")
	var uid: String = cs.meta.get("uid", "")
	var doc := await _admin_doc(uid)
	_check(_cash(doc) == 4321, "dokument saves/{uid} z gotówką 4321")
	var keys: Array = doc.get("fields", {}).keys()
	keys.sort()
	var allowed: Array = CloudSync.DOC_FIELDS.duplicate()
	allowed.sort()
	_check(keys == allowed, "dokument ma tylko pola %s" % [allowed])

	print("Zapis po zmianie postępu i odświeżenie tokenu")
	cs._id_token = ""  # wymusza odświeżenie przez securetoken (refresh token)
	root.get_node("Economy").add(&"cash", 1000)
	await _wait_change_then([S.SYNCED], 8.0)
	_check(_cash(await _admin_doc(uid)) == 5321, "chmura ma 5321 po dodaniu gotówki (nowy token)")

	print("Reguły Firestore")
	var url := _doc_url(uid)
	var good := JSON.stringify(CloudSync.to_document(gs.cloud_payload(), "test", "test"))
	var r := await _http("GET", url)
	_check(r["code"] == 403, "bez logowania: odczyt zabroniony (%d)" % r["code"])
	r = await _http("PATCH", url, [], good)
	_check(r["code"] == 403, "bez logowania: zapis zabroniony (%d)" % r["code"])
	var bob := await _sign_in_raw("g-bob", "bob@example.com")
	_check(bob["uid"] != "" and bob["uid"] != uid, "drugi gracz ma inne konto")
	r = await _http("GET", url, _bearer(bob["token"]))
	_check(r["code"] == 403, "inny gracz: odczyt cudzego zapisu zabroniony (%d)" % r["code"])
	r = await _http("PATCH", url, _bearer(bob["token"]), good)
	_check(r["code"] == 403, "inny gracz: nadpisanie cudzego zapisu zabronione (%d)" % r["code"])
	var commit_url := "%s/v1/projects/%s/databases/(default)/documents:commit" % [FIRESTORE, PROJECT]
	r = await _http("POST", commit_url, _bearer(bob["token"]), JSON.stringify(CloudSync.commit_body(PROJECT, uid,
		CloudSync.to_document(gs.cloud_payload(), "test", "test"), "")))
	_check(r["code"] == 403, "inny gracz: zapis do cudzego dokumentu przez commit zabroniony (%d)" % r["code"])
	r = await _http("DELETE", url, _bearer(bob["token"]))
	_check(r["code"] == 403, "inny gracz: usunięcie cudzego zapisu zabronione (%d)" % r["code"])
	r = await _http("GET", "%s/v1/projects/%s/databases/(default)/documents/saves" % [FIRESTORE, PROJECT],
		_bearer(bob["token"]))
	_check(r["code"] == 403, "lista wszystkich zapisów zabroniona (%d)" % r["code"])
	r = await _http("PATCH", _doc_url(bob["uid"]), _bearer(bob["token"]), good)
	_check(r["code"] == 200, "własny zapis: dozwolony (%d)" % r["code"])
	r = await _http("GET", _doc_url(bob["uid"]), _bearer(bob["token"]))
	_check(r["code"] == 200, "własny zapis: odczyt dozwolony (%d)" % r["code"])
	var bad_docs := {
		"dodatkowe pole": _doc_with(good, "admin", {"booleanValue": true}),
		"dane nie jako tekst": _doc_with(good, "data", {"integerValue": "5"}),
		"zły odcisk": _doc_with(good, "hash", {"stringValue": "abc"}),
		"wersja zapisu jako tekst": _doc_with(good, "save_version", {"stringValue": "3"}),
		"bez danych": _doc_without(good, "data"),
		"za duże dane": _doc_with(good, "data", {"stringValue": "x".repeat(200001)}),
	}
	for what in bad_docs:
		r = await _http("PATCH", _doc_url(bob["uid"]), _bearer(bob["token"]), bad_docs[what])
		_check(r["code"] == 403, "odrzucony zapis: %s (%d)" % [what, r["code"]])
	r = await _http("PATCH", "%s/v1/projects/%s/databases/(default)/documents/inne/%s" % [FIRESTORE, PROJECT,
		bob["uid"]], _bearer(bob["token"]), good)
	_check(r["code"] == 403, "inne kolekcje zamknięte (%d)" % r["code"])

	print("Drugi telefon: po zalogowaniu gra pobiera zapis z chmury")
	await cs.sign_out()
	_check(cs.status == S.GUEST and _local_cash() == 5321, "wylogowanie: postęp zostaje na urządzeniu")
	gs.data = gs.default_data()
	gs.save_game()
	cs.sign_in_with_idp(_google("g-alice", "alice@example.com"))
	await _wait([S.SYNCED], 8.0)
	_check(cs.meta.get("uid", "") == uid, "to samo konto (uid) przy ponownym logowaniu")
	_check(_local_cash() == 5321 and int(gs.data["progress"]["races"]) == 7, "nowa gra: wczytany postęp z chmury")

	print("Konflikt: inny postęp w chmurze (drugie urządzenie) i na tym urządzeniu")
	var other: Dictionary = gs.cloud_payload()
	other["currencies"]["cash"] = 99000
	other["progress"]["races"] = 40
	var alice_token := await _sign_in_raw("g-alice", "alice@example.com")
	r = await _http("PATCH", url, _bearer(alice_token["token"]),
		JSON.stringify(CloudSync.to_document(other, "test", "Android")))
	_check(r["code"] == 200, "drugie urządzenie zapisało inny postęp")
	root.get_node("Economy").add(&"cash", 50)
	await _wait_change_then([S.CHOICE, S.SYNCED], 8.0)
	_check(cs.status == S.CHOICE, "warunek zapisu (updateTime) wykrył zmianę w chmurze → wybór (%s)" % cs.status_text())
	_check(int(cs.choice.get("cloud", {}).get("cash", -1)) == 99000 and int(cs.choice.get("local", {}).get("cash", -1)) == 5371,
		"okno wyboru pokazuje oba postępy (99 000 w chmurze, 5 371 tutaj)")
	_check(_cash(await _admin_doc(uid)) == 99000, "chmura nienadpisana przed wyborem")
	cs.resolve_choice(false)
	await _wait([S.SYNCED], 8.0)
	_check(_local_cash() == 99000 and int(gs.data["progress"]["races"]) == 40, "wybór chmury: postęp z chmury na urządzeniu")
	root.get_node("Economy").add(&"cash", 1)
	await _wait_change_then([S.SYNCED], 8.0)
	_check(_cash(await _admin_doc(uid)) == 99001, "po wyborze zapis znów działa")

	print("Konflikt przy logowaniu: wybór postępu z urządzenia")
	await cs.sign_out()
	gs.data["currencies"]["cash"] = 777
	gs.data["progress"]["races"] = 3
	gs.save_game()
	cs.sign_in_with_idp(_google("g-alice", "alice@example.com"))
	await _wait([S.CHOICE, S.SYNCED], 8.0)
	_check(cs.status == S.CHOICE, "inny postęp na urządzeniu i w chmurze → wybór")
	cs.resolve_choice(true)
	await _wait([S.SYNCED], 8.0)
	_check(_cash(await _admin_doc(uid)) == 777 and _local_cash() == 777, "wybór urządzenia: chmura ma postęp z urządzenia")
	_check(FileAccess.file_exists(cs.CLOUD_BACKUP_PATH), "zastąpiony zapis z chmury zostaje w kopii na urządzeniu")

	print("Konto usunięte gdzie indziej (strona, inny telefon): gra kończy sesję i sprząta swój zapis")
	var other_device := await _sign_in_raw("g-alice", "alice@example.com")
	r = await _http("POST", "%s/identitytoolkit.googleapis.com/v1/accounts:delete?key=fake-api-key" % AUTH,
		["Content-Type: application/json"], JSON.stringify({"idToken": other_device["token"]}))
	_check(r["code"] == 200, "konto usunięte z innego urządzenia")
	# Ten telefon ma jeszcze ważny token i zapisuje postęp (odtwarza dokument w chmurze).
	root.get_node("Economy").add(&"cash", 2)
	await _wait_change_then([S.SYNCED], 8.0)
	_check(_cash(await _admin_doc(uid)) == 779, "stary token jeszcze działa: dokument odtworzony")
	cs._id_expires = Time.get_unix_time_from_system() + 60.0  # token blisko końca: gra go odświeża
	root.get_node("Economy").add(&"cash", 1)
	await _wait_change_then([S.GUEST], 8.0)
	_check(cs.status == S.GUEST and not cs.is_signed_in(), "odświeżenie: konta nie ma → gra jako gość")
	r = await _http("GET", url, _bearer("owner"))
	_check(r["code"] == 404, "osierocony zapis w chmurze usunięty (%d)" % r["code"])
	_check(_local_cash() == 780, "postęp na urządzeniu zostaje")

	print("Usunięcie konta i danych")
	cs.sign_in_with_idp(_google("g-alice", "alice@example.com"))
	await _wait([S.SYNCED], 8.0)
	uid = cs.meta.get("uid", "")
	url = _doc_url(uid)
	alice_token = await _sign_in_raw("g-alice", "alice@example.com")
	_check(cs.status == S.SYNCED and _cash(await _admin_doc(uid)) == 780, "nowe konto po usunięciu: zapis z urządzenia")
	cs.delete_account()
	await _wait([S.GUEST, S.REAUTH, S.SYNCED, S.OFFLINE], 8.0)
	_check(cs.status == S.GUEST and not cs.is_signed_in(), "konto usunięte, gra jako gość (%s)" % cs.status_text())
	r = await _http("GET", url, _bearer("owner"))
	_check(r["code"] == 404, "zapis w chmurze usunięty (%d)" % r["code"])
	r = await _http("POST", "%s/identitytoolkit.googleapis.com/v1/accounts:lookup?key=fake-api-key" % AUTH,
		["Content-Type: application/json"], JSON.stringify({"idToken": alice_token["token"]}))
	_check(r["code"] == 400 and CloudSync.error_code(r["body"]) == "USER_NOT_FOUND",
		"konto w Firebase Authentication usunięte (%s)" % CloudSync.error_code(r["body"]))
	_check(_local_cash() == 780, "postęp na urządzeniu zostaje")
	var meta_file: Variant = CloudSync.parse_json(FileAccess.get_file_as_string(META))
	_check(meta_file is Dictionary and not meta_file.has("refresh_token") and not meta_file.has("email"),
		"sesja i e-mail usunięte z urządzenia")

	gs.save_path = real_save
	cs.meta_path = real_meta
	gs.data = real_data
	cs.reload_meta()
	for p in [SAVE, SAVE + ".bak", META, cs.CLOUD_BACKUP_PATH, cs.BACKUP_PATH]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("Emulator Firebase: %d OK, %d błędów" % [_ok, _fail])
	quit(1 if _fail > 0 else 0)


# --- Pomocnicze ------------------------------------------------------------------

## Treść signInWithIdp dla emulatora: token Google to zwykły JSON (emulator go nie weryfikuje).
func _google(sub: String, email: String) -> String:
	var claims := {"sub": sub, "email": email, "email_verified": true, "name": email.get_slice("@", 0)}
	return "id_token=%s&providerId=google.com" % JSON.stringify(claims).uri_encode()


## Logowanie z pominięciem gry (inny gracz, drugie urządzenie): {"uid", "token"}.
func _sign_in_raw(sub: String, email: String) -> Dictionary:
	var body := {"postBody": _google(sub, email), "requestUri": "http://localhost", "returnSecureToken": true}
	var r := await _http("POST", "%s/identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=fake-api-key" % AUTH,
		["Content-Type: application/json"], JSON.stringify(body))
	var d: Variant = CloudSync.parse_json(r["body"])
	if d is Dictionary:
		return {"uid": str(d.get("localId", "")), "token": str(d.get("idToken", ""))}
	return {"uid": "", "token": ""}


func _doc_url(uid: String) -> String:
	return "%s/v1/projects/%s/databases/(default)/documents/saves/%s" % [FIRESTORE, PROJECT, uid]


## Dokument odczytany z pominięciem reguł (emulator: token „owner”).
func _admin_doc(uid: String) -> Dictionary:
	var r := await _http("GET", _doc_url(uid), _bearer("owner"))
	var d: Variant = CloudSync.parse_json(r["body"]) if r["code"] == 200 else null
	return d if d is Dictionary else {}


func _cash(doc: Dictionary) -> int:
	var p: Variant = CloudSync.from_document(doc)["payload"]
	return int(p["currencies"]["cash"]) if p is Dictionary else -1


func _local_cash() -> int:
	return int(gs.data["currencies"]["cash"])


func _doc_with(json: String, key: String, value: Dictionary) -> String:
	var d: Dictionary = JSON.parse_string(json)
	d["fields"][key] = value
	return JSON.stringify(d)


func _doc_without(json: String, key: String) -> String:
	var d: Dictionary = JSON.parse_string(json)
	d["fields"].erase(key)
	return JSON.stringify(d)


func _bearer(token: String) -> PackedStringArray:
	return PackedStringArray(["Authorization: Bearer " + token])


func _http(method: String, url: String, headers: PackedStringArray = [], body := "") -> Dictionary:
	var h := PackedStringArray(headers)
	if body != "" and not "Content-Type" in "".join(h):
		h.append("Content-Type: application/json")
	var r: Dictionary = await cs._http(method, url, h, body)
	return {"code": int(r["code"]), "body": str(r["body"])}


func _emulators_up() -> bool:
	for i in 40:
		var a := await _http("GET", AUTH + "/")
		var f := await _http("GET", FIRESTORE + "/")
		if a["code"] != 0 and f["code"] != 0:
			return true
		await create_timer(0.5).timeout
	return false


func _wait(wanted: Array, timeout: float) -> void:
	var t := Time.get_ticks_msec()
	while not (int(cs.status) in wanted and not cs._busy) and Time.get_ticks_msec() - t < timeout * 1000.0:
		await process_frame


## Po zmianie postępu: najpierw czeka, aż zapis ruszy (PENDING/SYNCING), potem na stan końcowy.
func _wait_change_then(wanted: Array, timeout: float) -> void:
	var t := Time.get_ticks_msec()
	while int(cs.status) == S.SYNCED and Time.get_ticks_msec() - t < 1000:
		await process_frame
	await _wait(wanted, timeout)
