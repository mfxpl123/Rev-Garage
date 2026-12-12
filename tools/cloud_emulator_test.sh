#!/usr/bin/env bash
# Testy logowania i zapisu w chmurze na emulatorach Firebase (Authentication + Firestore),
# bez prawdziwego projektu Firebase i bez internetu po stronie Google:
#   1. Godot: tools/cloud_emulator_test.gd (zapytania REST z gry, reguły firebase/firestore.rules);
#   2. z --web: eksport Web z konfiguracją emulatora i tools/web_cloud_test.js (Playwright:
#      most logowania w web/shell.html, okno Google, keepalive, strona usun-konto.html).
#
# Wymaga: godot w PATH (albo GODOT=…), Java 11+ (emulator Firestore), Node 18+ i npx
# (firebase-tools pobiera się sam; własna kopia: FIREBASE_CLI=…/firebase), dla --web Playwright.
# Zmienne dla --web: FIREBASE_SDK_DIR i GAPI_STUB=1, gdy www.gstatic.com / apis.google.com są
# niedostępne (opis w tools/web_cloud_test.js).
#
# Użycie: tools/cloud_emulator_test.sh [--web]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
GODOT="${GODOT:-godot}"
FIREBASE="${FIREBASE_CLI:-npx --yes firebase-tools@15}"
WEB=0
[ "${1:-}" = "--web" ] && WEB=1

TESTS="$GODOT --headless --path '$ROOT' -s tools/cloud_emulator_test.gd"
if [ "$WEB" = 1 ]; then
  OUT="$(mktemp -d)"
  BACKUP="$(mktemp)"
  cp config/firebase.json "$BACKUP"
  # Konfiguracja emulatora tylko na czas eksportu; prawdziwa wraca nawet po błędzie.
  trap 'cp "$BACKUP" "$ROOT/config/firebase.json"; rm -rf "$OUT" "$BACKUP"' EXIT
  printf '%s\n' '{"apiKey": "fake-api-key", "authDomain": "localhost", "projectId": "demo-rev-garage", "appId": "1:1:web:1", "emulator": {"auth": "http://127.0.0.1:9099", "firestore": "http://127.0.0.1:8080"}}' > config/firebase.json
  "$GODOT" --headless --path . --export-release "Web" "$OUT/index.html"
  cp "$BACKUP" config/firebase.json
  SHOTS="${SHOTS:-$OUT/zrzuty}"
  TESTS="$TESTS && node '$ROOT/tools/web_cloud_test.js' '$OUT' '$SHOTS'"
fi

cd firebase
$FIREBASE emulators:exec --only auth,firestore --project demo-rev-garage "$TESTS"
