# Rev Garage

Gra mobilna na Androida: retro wyścigi drag w nocnym mieście. Pixel art z widokiem z boku,
grube czarne obrysy, mocne kolory. Silnik **Godot 4** (GDScript), cały interfejs po polsku.

Wszystkie grafiki są oryginalne i powstają ze skryptu `tools/generate_sprites.py`.
Auta i marki są fikcyjne (Mirai Kei, Kazu S13R, Torano GT, Raijin RZ).

![Menu główne](docs/zrzut_menu.png)

Wszystkie grafiki: [docs/podglad_grafik.png](docs/podglad_grafik.png)

## Stan prac

| Etap | Zakres | Status |
|------|--------|--------|
| 1 | Szkielet projektu, generator grafik, menu główne | ✅ gotowe |
| 2 | Garaż | ⏳ |
| 3 | Wyścig z fizyką i deską rozdzielczą | ⏳ |
| 4 | Ekran wyniku i ekonomia | ⏳ |
| 5 | Hamownia i sklep części | ⏳ |
| 6 | Salon i zapis gry | ⏳ |
| 7 | Dźwięk, dopieszczenie, eksport Android | ⏳ |

## Wymagania

- **Godot 4.7** (wersja standardowa, nie .NET). Projekt powinien działać na każdej wersji 4.3+.
- **Python 3.8+ z Pillow** — tylko jeśli chcesz ponownie wygenerować grafiki
  (`pip install pillow`). Gotowe grafiki są już w repozytorium.

## Uruchomienie

W edytorze: *Project Manager → Import →* wskaż `project.godot`, potem **F5**.

Z linii poleceń:

```bash
godot --path .                      # gra w oknie 1440x810 (3x)
godot --headless --path . --quit    # szybkie sprawdzenie, czy projekt startuje bez błędów
```

Przy pierwszym otwarciu Godot importuje zasoby (folder `.godot/`, nie trzymamy go w gicie).

## Grafiki

```bash
python3 tools/generate_sprites.py
```

Skrypt jest deterministyczny i nadpisuje pliki w `assets/`:

| Folder | Zawartość |
|--------|-----------|
| `assets/sprites/cars/` | 4 modele aut × 6 lakierów (96×32), osobne koła, cień, `cars.json` z pozycjami kół |
| `assets/sprites/bg/` | niebo, księżyc, 3 warstwy miasta do paralaksy, ulica (kafelki 480 px) |
| `assets/sprites/track/` | trybuny, nawierzchnia toru, opony-bandy, linia startu/mety, tablica META |
| `assets/hud/` | choinka startowa + lampki, obrotomierz, prędkościomierz (km/h i mph), wskazówki, LCD, diody, kontrolki, pedały, łopatki, paski |
| `assets/ui/` | przyciski-klocki (9-patch), panel, żetony walut, ikony, logo REV GARAGE |

Arkusz podglądu wszystkich grafik: `docs/podglad_grafik.png`.

Po wygenerowaniu otwórz projekt w Godot (albo `godot --headless --path . --import`), żeby
zaimportował zmienione pliki.

## Testy logiki

```bash
godot --headless --path . -s tests/test_core.gd
```

Sprawdza waluty, formatowanie kwot, zapis/odczyt (także uszkodzony i stary zapis),
atrapę reklam i komplet tekstur aut. Testy używają osobnego pliku zapisu.

## Struktura projektu

```
project.godot            ustawienia (480x270, skalowanie całkowite, filtr Nearest, autoloady)
scenes/main_menu/        menu główne
scenes/common/           tło nocnego miasta (wielokrotnego użytku)
scenes/ui/               pasek górny, żeton waluty
scripts/autoload/        GameState, Economy, AdManager, AudioManager
scripts/car/car_view.gd  auto z obracającymi się kołami
scripts/ui/              warstwa paralaksy, logika elementów UI
ui/theme.tres            motyw: czcionka, przyciski-klocki, panele
tools/                   generator grafik (Python + Pillow)
tests/                   testy logiki
```

### Autoloady

- **GameState** — wszystkie dane gracza w jednym słowniku, zapis JSON w `user://save.json`
  (atomowo, z uzupełnianiem brakujących pól przy wczytywaniu starszych zapisów).
- **Economy** — gotówka, diamenty, skrzynki; sygnał `currency_changed`.
- **AdManager** — atrapa reklam nagradzanych (`show_rewarded()` → sygnał `reward_earned`),
  przygotowana pod podpięcie pluginu AdMob.
- **AudioManager** — włączanie dźwięku i interfejs silnika (`set_engine_rpm`); pełny dźwięk w etapie 7.

## Ekran i skalowanie

Rozdzielczość bazowa to **480×270** (poziomo). Obraz skalowany jest tylko o całkowitą
wielokrotność (np. ×4 na telefonie 1080p), więc piksele zostają ostre. Tryb *expand* poszerza
widok na wydłużonych ekranach (np. 20:9 → 600×270) zamiast dodawać czarne pasy, a interfejs
jest zakotwiczony do krawędzi.

## Czcionki i licencje

- [Jersey 10](https://fonts.google.com/specimen/Jersey+10) — SIL Open Font License 1.1 (`assets/fonts/OFL-Jersey10.txt`)
- [Press Start 2P](https://fonts.google.com/specimen/Press+Start+2P) — SIL Open Font License 1.1 (`assets/fonts/OFL-PressStart2P.txt`)

Obie mają polskie znaki (ą ć ę ł ń ó ś ź ż). Czcionki importowane są bez wygładzania.

## Budowanie APK

Instrukcja (preset eksportu Android: pakiet `com.revgarage.game`, orientacja pozioma,
min SDK 24, podpisywanie i instalacja przez `adb`) zostanie dodana w etapie 7.
