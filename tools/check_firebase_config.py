#!/usr/bin/env python3
"""Sprawdza config/firebase.json przed publikacją i robi z niego firebase-config.json dla strony.

W config/firebase.json są tylko publiczne dane aplikacji Web z konsoli Firebase (apiKey, authDomain,
projectId, appId). Klucz API Firebase nie jest tajny: i tak trafia do gry, a dostęp do danych
pilnują reguły Firestore (firebase/firestore.rules). Skrypt zatrzymuje build, gdy plik nie jest
poprawnym JSON-em, gdy ktoś wkleił klucz prywatny (plik konta usługi) albo gdy na stronę miałaby
trafić konfiguracja emulatora.

Użycie: python3 tools/check_firebase_config.py config/firebase.json [--out build/web/firebase-config.json] [--publish]
"""
import argparse
import json
import re
import sys
from pathlib import Path

# Te same klucze co CloudSync.CONFIG_KEYS (scripts/cloud/cloud_sync.gd).
CONFIG_KEYS = ["apiKey", "authDomain", "projectId", "appId"]
REQUIRED = ["apiKey", "authDomain", "projectId"]
# Pozostałe pola, które konsola Firebase pokazuje w konfiguracji aplikacji Web (gra ich nie używa).
CONSOLE_KEYS = ["storageBucket", "messagingSenderId", "measurementId", "databaseURL"]
SECRET_MARKERS = ["private_key", "client_email", "client_secret", "refresh_token", "service_account"]


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("config", type=Path)
    ap.add_argument("--out", type=Path)
    ap.add_argument("--publish", action="store_true", help="konfiguracja trafi na stronę produkcyjną")
    args = ap.parse_args()

    text = args.config.read_text(encoding="utf-8")
    lowered = text.lower()
    for marker in SECRET_MARKERS:
        if marker in lowered:
            print(f"::error file={args.config}::W pliku jest „{marker}”: to wygląda na klucz prywatny "
                  "(plik konta usługi), który nie może być w repozytorium. Usuń go z pliku i z historii, "
                  "a klucz unieważnij w konsoli Google Cloud. Do config/firebase.json wpisuje się tylko "
                  "apiKey, authDomain, projectId i appId z ustawień aplikacji Web w Firebase.")
            return 1
    try:
        cfg = json.loads(text)
    except json.JSONDecodeError as e:
        print(f"::error file={args.config},line={e.lineno}::config/firebase.json to nie jest poprawny JSON: {e.msg}. "
              "Wzór: {\"apiKey\": \"…\", \"authDomain\": \"….firebaseapp.com\", \"projectId\": \"…\", \"appId\": \"…\"}")
        return 1
    if not isinstance(cfg, dict):
        print(f"::error file={args.config}::config/firebase.json musi być obiektem JSON {{…}}.")
        return 1

    unknown = [k for k in cfg if k not in CONFIG_KEYS + CONSOLE_KEYS + ["emulator"]]
    if unknown:
        print(f"::error file={args.config}::Nieznane pola w config/firebase.json: {', '.join(unknown)}. "
              f"Dozwolone: {', '.join(CONFIG_KEYS + CONSOLE_KEYS)}.")
        return 1
    if "emulator" in cfg and args.publish:
        print(f"::error file={args.config}::Pole „emulator” jest tylko do testów lokalnych; usuń je przed publikacją.")
        return 1
    bad = [k for k in CONFIG_KEYS + CONSOLE_KEYS if k in cfg and not isinstance(cfg[k], str)]
    if bad:
        print(f"::error file={args.config}::Pola muszą być tekstem w cudzysłowie: {', '.join(bad)}.")
        return 1

    filled = {k: cfg[k].strip() for k in CONFIG_KEYS if isinstance(cfg.get(k), str) and cfg[k].strip()}
    missing = [k for k in REQUIRED if k not in filled]
    if not filled:
        print("Logowanie wyłączone: config/firebase.json jest pusty (gra działa bez konta).")
    elif missing:
        print(f"::warning file={args.config}::Brakuje pól {', '.join(missing)}: logowanie w grze będzie wyłączone.")
    else:
        if not re.fullmatch(r"AIza[0-9A-Za-z_\-]{35}", filled["apiKey"]):
            print(f"::warning file={args.config}::apiKey nie wygląda jak klucz z konsoli Firebase (zaczyna się od „AIza”, 39 znaków).")
        if not re.fullmatch(r"[a-z0-9\-]+\.(firebaseapp\.com|web\.app)", filled["authDomain"]):
            print(f"::warning file={args.config}::authDomain zwykle ma postać <projekt>.firebaseapp.com.")
        if not re.fullmatch(r"[a-z0-9\-]{4,40}", filled["projectId"]):
            print(f"::warning file={args.config}::projectId to identyfikator projektu (małe litery, cyfry, myślniki).")
        print(f"Logowanie włączone: projekt Firebase {filled['projectId']}.")

    if args.out:
        out = dict(filled)
        if "emulator" in cfg and not args.publish:
            out["emulator"] = cfg["emulator"]
        args.out.write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
