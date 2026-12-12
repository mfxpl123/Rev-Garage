class_name CloudSync
extends RefCounted
## Logika zapisu w chmurze bez sieci i bez autoloadów (testowana w tests/test_core.gd):
## odcisk zapisu, decyzja, który zapis zostaje, podsumowanie do okna wyboru, format dokumentu
## Firestore i odczyt konfiguracji Firebase. Sieć i stan sesji: autoload CloudSave.

## Klucze konfiguracji Firebase (wartości z konsoli Firebase, „Ustawienia projektu → Twoje aplikacje”).
const CONFIG_KEYS: Array[String] = ["apiKey", "authDomain", "projectId", "appId"]
## Pola dokumentu saves/{uid} (te same w regułach firebase/firestore.rules).
const DOC_FIELDS: Array[String] = ["data", "hash", "save_version", "game_version", "platform"]

## Decyzje [method decide].
const SAME := "same"
const UPLOAD := "upload"
const DOWNLOAD := "download"
const ASK := "ask"


## JSON z sieci albo pliku: wartość albo null, bez komunikatu błędu w logu (JSON.parse_string
## wypisuje błąd przy każdym złym tekście, a tu to normalne: pusta odpowiedź, strona błędu).
static func parse_json(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null


## Tekst zapisu w jednej, stałej postaci (klucze posortowane, liczby jak po odczycie z JSON),
## żeby ten sam postęp zawsze dawał ten sam odcisk, także po drodze przez plik i chmurę.
static func canonical(d: Dictionary) -> String:
	var parsed: Variant = JSON.parse_string(JSON.stringify(d, "", true))
	return JSON.stringify(parsed, "", true)


## Odcisk postępu (SHA-256 z [method canonical]).
static func payload_hash(d: Dictionary) -> String:
	return canonical(d).sha256_text()


## Postęp „jak nowy”: żadnego wyścigu, jedno auto, bez części. Taki zapis można bez pytania
## zastąpić drugim (np. świeża instalacja na nowym telefonie).
static func is_fresh(d: Dictionary) -> bool:
	var prog: Variant = d.get("progress")
	var garage: Variant = d.get("garage")
	if not prog is Dictionary or not garage is Dictionary:
		return true
	if float(prog.get("races", 0)) > 0.0:
		return false
	var owned: Variant = garage.get("owned", [])
	if owned is Array and owned.size() > 1:
		return false
	var ups: Variant = garage.get("upgrades", {})
	if ups is Dictionary:
		for car in ups:
			if ups[car] is Dictionary and not ups[car].is_empty():
				return false
	return true


## Który zapis zostaje po zalogowaniu albo przy sprawdzeniu chmury.
## [param synced_hash]: odcisk ostatniego zapisu zgodnego z chmurą na tym urządzeniu ("" = nigdy).
## [param cloud_hash]: "" = w chmurze nie ma zapisu.
static func decide(local_hash: String, cloud_hash: String, synced_hash: String,
		local_fresh: bool, cloud_fresh: bool) -> String:
	if cloud_hash == "":
		return UPLOAD
	if cloud_hash == local_hash:
		return SAME
	if synced_hash != "" and synced_hash == local_hash:
		# Tu nic się nie zmieniło od ostatniej synchronizacji, w chmurze tak (inne urządzenie).
		return DOWNLOAD
	if synced_hash != "" and synced_hash == cloud_hash:
		# Chmura bez zmian, tu nowy postęp.
		return UPLOAD
	if local_fresh:
		return DOWNLOAD
	if cloud_fresh:
		return UPLOAD
	return ASK


## Podsumowanie zapisu do okna wyboru: gotówka, wyścigi, wygrane, poziom rywala
## i posiadane auta z rekordami ({"cars": [[nazwa, rekord albo -1]]}).
static func summary(d: Dictionary) -> Dictionary:
	var cur: Dictionary = d.get("currencies", {}) if d.get("currencies") is Dictionary else {}
	var prog: Dictionary = d.get("progress", {}) if d.get("progress") is Dictionary else {}
	var garage: Dictionary = d.get("garage", {}) if d.get("garage") is Dictionary else {}
	var times: Dictionary = prog.get("best_times", {}) if prog.get("best_times") is Dictionary else {}
	var owned: Array = garage.get("owned", []) if garage.get("owned") is Array else []
	var cars: Array = []
	for id in CarDB.ORDER:
		if id in owned:
			var t := float(times.get(id, -1.0)) if typeof(times.get(id)) in [TYPE_INT, TYPE_FLOAT] else -1.0
			cars.append([CarDB.display_name(id), t])
	return {
		"cash": int(float(cur.get("cash", 0))) if typeof(cur.get("cash")) in [TYPE_INT, TYPE_FLOAT] else 0,
		"races": int(float(prog.get("races", 0))) if typeof(prog.get("races")) in [TYPE_INT, TYPE_FLOAT] else 0,
		"wins": int(float(prog.get("wins", 0))) if typeof(prog.get("wins")) in [TYPE_INT, TYPE_FLOAT] else 0,
		"cars": cars,
	}


## Wiersze podsumowania do okna wyboru (kwoty z odstępami, czasy z przecinkiem).
static func summary_lines(s: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	out.append("Gotówka: %s" % group_digits(int(s.get("cash", 0))))
	out.append("Wyścigi: %d, wygrane: %d" % [int(s.get("races", 0)), int(s.get("wins", 0))])
	for car: Array in s.get("cars", []):
		var t := float(car[1])
		out.append("%s: %s" % [car[0], ("%.3f s" % t).replace(".", ",") if t > 0.0 else "bez czasu"])
	return out


## 1234567 → "1 234 567" (jak Economy.format_amount, bez autoloadu).
static func group_digits(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += " "
		out += digits[i]
	return ("-" + out) if value < 0 else out


# --- Dokument Firestore ----------------------------------------------------------

## Treść dokumentu saves/{uid} w formacie REST Firestore (pola jak w regułach).
static func to_document(payload: Dictionary, game_version: String, platform: String) -> Dictionary:
	var text := canonical(payload)
	return {"fields": {
		"data": {"stringValue": text},
		"hash": {"stringValue": text.sha256_text()},
		"save_version": {"integerValue": str(int(float(payload.get("version", 0))))},
		"game_version": {"stringValue": game_version},
		"platform": {"stringValue": platform},
	}}


## Zapis dokumentu przez documents:commit z warunkiem: [param update_time] to czas ostatnio
## widzianej wersji w chmurze (zapis przejdzie tylko, jeśli nikt jej w międzyczasie nie zmienił),
## pusty = dokumentu jeszcze nie ma. Warunek w treści zapytania, a nie w adresie
## (?currentDocument.updateTime=…), bo emulator Firestore pomija go w adresie.
static func commit_body(project_id: String, uid: String, doc: Dictionary, update_time: String) -> Dictionary:
	var pre := {"updateTime": update_time} if update_time != "" else {"exists": false}
	return {"writes": [{
		"update": {"name": "projects/%s/databases/(default)/documents/saves/%s" % [project_id, uid],
			"fields": doc.get("fields", {})},
		"currentDocument": pre,
	}]}


## Czas nowej wersji dokumentu z odpowiedzi documents:commit ("" przy złej odpowiedzi).
static func commit_update_time(response: Variant) -> String:
	if not response is Dictionary:
		return ""
	var results: Variant = response.get("writeResults")
	if results is Array and not results.is_empty() and results[0] is Dictionary \
			and str(results[0].get("updateTime", "")) != "":
		return str(results[0]["updateTime"])
	return str(response.get("commitTime", ""))


## Dokument z Firestore → {"payload": Dictionary albo null, "hash", "update_time", "platform"}.
## Odcisk liczony od nowa z treści (pole "hash" to tylko podpowiedź dla ludzi).
static func from_document(doc: Dictionary) -> Dictionary:
	var fields: Dictionary = doc.get("fields", {}) if doc.get("fields") is Dictionary else {}
	var out := {"payload": null, "hash": "", "update_time": str(doc.get("updateTime", "")),
		"platform": _field_string(fields, "platform")}
	var parsed: Variant = parse_json(_field_string(fields, "data"))
	if parsed is Dictionary:
		out["payload"] = parsed
		out["hash"] = payload_hash(parsed)
	return out


static func _field_string(fields: Dictionary, key: String) -> String:
	var f: Variant = fields.get(key)
	return str(f.get("stringValue", "")) if f is Dictionary else ""


# --- Konfiguracja i tokeny ------------------------------------------------------

## Konfiguracja Firebase z tekstu pliku config/firebase.json. Przyjmuje JSON, ale też fragment
## skopiowany z konsoli Firebase (const firebaseConfig = { apiKey: "…", … }), bo to częsta pomyłka.
## Zwraca tylko znane klucze z niepustymi wartościami (+ "emulator" do testów lokalnych).
static func parse_config(text: String) -> Dictionary:
	var out := {}
	var parsed: Variant = parse_json(text)
	if parsed is Dictionary:
		for key in CONFIG_KEYS:
			if parsed.get(key) is String and str(parsed[key]).strip_edges() != "":
				out[key] = str(parsed[key]).strip_edges()
		if parsed.get("emulator") is Dictionary:
			out["emulator"] = parsed["emulator"]
		return out
	var re := RegEx.create_from_string("[\"']?(\\w+)[\"']?\\s*:\\s*[\"']([^\"']*)[\"']")
	for m in re.search_all(text):
		var key := m.get_string(1)
		if key in CONFIG_KEYS and m.get_string(2).strip_edges() != "":
			out[key] = m.get_string(2).strip_edges()
	return out


## Konfiguracja wystarcza do logowania i zapisu (klucz API i identyfikator projektu).
static func config_ready(cfg: Dictionary) -> bool:
	return str(cfg.get("apiKey", "")) != "" and str(cfg.get("projectId", "")) != "" \
		and str(cfg.get("authDomain", "")) != ""


## Dane z tokenu ID (JWT, bez sprawdzania podpisu: to robi serwer). Pusty słownik przy błędzie.
static func jwt_claims(token: String) -> Dictionary:
	var parts := token.split(".")
	if parts.size() < 2:
		return {}
	var b64 := parts[1].replace("-", "+").replace("_", "/")
	while b64.length() % 4 != 0:
		b64 += "="
	var raw := Marshalls.base64_to_raw(b64)
	var parsed: Variant = parse_json(raw.get_string_from_utf8())
	return parsed if parsed is Dictionary else {}


## Kod błędu z odpowiedzi Google ({"error": {"message": "TOKEN_EXPIRED", "status": …}}).
static func error_code(body: String) -> String:
	var parsed: Variant = parse_json(body)
	if parsed is Dictionary and parsed.get("error") is Dictionary:
		var e: Dictionary = parsed["error"]
		var msg := str(e.get("message", ""))
		# Identity Toolkit: „CREDENTIAL_TOO_OLD_LOGIN_AGAIN”, czasem z opisem po dwukropku.
		if msg != "" and msg == msg.to_upper():
			return msg.split(" ")[0].trim_suffix(":")
		return str(e.get("status", msg))
	if parsed is Dictionary and parsed.get("error") is String:
		return str(parsed["error"]).to_upper()
	return ""


## Sesja nie do odnowienia (konto usunięte, wyłączone, token unieważniony): trzeba się zalogować.
static func is_session_dead(code: String) -> bool:
	return code in ["TOKEN_EXPIRED", "USER_DISABLED", "USER_NOT_FOUND", "INVALID_REFRESH_TOKEN",
		"INVALID_GRANT_TYPE", "MISSING_REFRESH_TOKEN", "INVALID_ID_TOKEN"]


## Czas z Firestore (UTC, „2026-12-12T13:03:05.123456Z”) jako „12.12.2026, 14:03” w strefie
## urządzenia ([param bias_min]: przesunięcie strefy w minutach, Time.get_time_zone_from_system()).
static func format_time(iso_utc: String, bias_min: int) -> String:
	if iso_utc.length() < 19:
		return ""
	var unix := Time.get_unix_time_from_datetime_string(iso_utc.substr(0, 19))
	return format_unix(unix + bias_min * 60)


## Czas uniksowy (już w strefie lokalnej) jako „12.12.2026, 14:03”.
static func format_unix(local_unix: int) -> String:
	var t := Time.get_datetime_dict_from_unix_time(local_unix)
	return "%02d.%02d.%d, %02d:%02d" % [t.day, t.month, t.year, t.hour, t.minute]
