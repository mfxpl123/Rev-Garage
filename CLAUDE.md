# Rev Garage: specyfikacja i stan projektu

Ten plik to źródło prawdy o grze. Przeczytaj go przed każdym etapem.
Sekcje od „Zasady pracy” do „Etapy” to pełna specyfikacja z pierwszego zlecenia.
Niżej jest stan prac, wprowadzone poprawki i ustalenia techniczne.

Gra mobilna na Androida „Rev Garage” w Godot 4.x (GDScript). Cały interfejs po polsku.

## Zasady pracy

- Pracuj etapami (lista niżej). Zrób TYLKO etap, o który poprosi użytkownik.
- Po etapie:
  - uruchom projekt (`godot --headless --quit`, bez błędów),
  - zrób commit w git,
  - opisz krótko, co zostało zrobione i jak to przetestować.
- Potem czekaj na decyzję użytkownika.

## Styl

- Pixel art w stylu retro japońskich gier drag racingowych:
  - widok z boku, ostre piksele, grube czarne obrysy, mocne kolory;
  - przyciski jak ciemnoszare klocki z pikselowym cieniem.
- Rozdzielczość bazowa 480x270, poziomo, skalowanie całkowite, filtr Nearest.
- Wszystkie grafiki ORYGINALNE.
  - Nie kopiuj grafik, nazw, logo ani układu z istniejących gier.
  - Żadnych prawdziwych marek aut: tylko fikcyjne modele (np. „Kazu S13R”, „Torano GT”, „Mirai Kei”).
- Grafiki generuje skrypt Python + Pillow (`tools/generate_sprites.py`) do `assets/`:
  - auta z boku (ok. 96x32 px, osobne koła do obracania, 4–6 kolorów lakieru);
  - tło miasta nocą (paralaksa);
  - tor drag z trybunami, opony-bandy;
  - choinka startowa;
  - zegary (obrotomierz, prędkościomierz), pedały, łopatki zmiany biegów;
  - ikony walut, logo „REV GARAGE”.
- Pikselowa czcionka na licencji OFL z polskimi znakami (ą ć ę ł ń ó ś ź ż).

## Ekrany

1. **Menu główne**
   - Logo „REV GARAGE”.
   - Przyciski: Wyścig, Garaż, Salon, Sklep części, Opcje.
   - Górny pasek: skrzynki, diamenty, gotówka.
2. **Garaż**
   - Auto gracza z boku na tle nocnego miasta, menu boczne.
   - Tryby: Drag, Ulica, Fabuła (zablokowana z kłódką).
3. **Wyścig drag** (1/4 mili, 402 m)
   - Dwa pasy, rywal z nickiem, choinka startowa, pasek postępu obu aut, stoper 0.000.
   - Na dole deska: analogowy obrotomierz (czerwone pole), prędkościomierz, cyfrowa prędkość,
     wskaźnik biegu, kontrolki.
   - Sterowanie: pedał gazu (prawy), sprzęgło i hamulec (lewe), łopatki „-” i „+”.
   - Pasek „Temperatura opon”: przed startem burnout (gaz + hamulec) nagrzewa opony.
4. **Wynik**
   - Czasy, reakcja, prędkość na mecie, nagroda.
   - Przycisk „Podwój nagrodę (reklama)”.
5. **Hamownia**
   - Auto na rolkach i animowany pomiar.
   - Wykres mocy (KM) i momentu (Nm) w funkcji obrotów, porównanie z poprzednim pomiarem.
6. **Sklep części**
   - Turbo, wtrysk, ECU, wydech, opony, skrzynia (przełożenia), redukcja masy.
   - 5 poziomów; każdy zmienia krzywą momentu, przyczepność albo masę.
7. **Salon**: 4 fikcyjne auta z różnymi statystykami i cenami.
8. **Opcje**: dźwięk, wibracje, jednostki, reset postępu.

## Fizyka

- Napęd: krzywa momentu od obrotów, przełożenia biegów i główne.
- Opory: masa, opór powietrza.
- Przyczepność:
  - ograniczenie przyczepności zależne od opon i temperatury;
  - uślizg kół przy za dużym gazie na starcie.
- Odcięcie na czerwonym polu.
- Krótka przerwa przy zmianie biegu.
- Falstart przed zielonym.
- Rywale z rosnącym poziomem trudności.

## Technika

- Nazwa pakietu: `com.revgarage.game`.
- Autoloady:
  - GameState: zapis JSON w `user://`;
  - Economy;
  - AdManager: na razie atrapa z sygnałem nagrody, gotowa pod plugin AdMob;
  - AudioManager: dźwięk silnika z płynną zmianą wysokości tonu wg obrotów.
- Dotyk: duże pola przycisków, multitouch (gaz + łopatka jednocześnie).
- Preset eksportu Android (landscape, min SDK 24).
- README.md po polsku: jak zbudować i zainstalować APK na telefonie.

## Etapy

1) Szkielet projektu + generator grafik + menu główne.
2) Garaż.
3) Wyścig z fizyką i deską rozdzielczą.
4) Ekran wyniku i ekonomia.
5) Hamownia i sklep części.
6) Salon i zapis gry.
7) Dźwięk, dopieszczenie, eksport Android.

---

## Stan prac

| Etap | Zakres | Status | Commit |
|------|--------|--------|--------|
| 1 | Szkielet projektu, generator grafik, menu główne | ✅ zrobione | `be70a35` |
| 2 | Garaż | ⏳ następny, czeka na decyzję | |
| 3 | Wyścig z fizyką i deską rozdzielczą | ⏳ | |
| 4 | Ekran wyniku i ekonomia | ⏳ | |
| 5 | Hamownia i sklep części | ⏳ | |
| 6 | Salon i zapis gry | ⏳ | |
| 7 | Dźwięk, dopieszczenie, eksport Android | ⏳ | |

Etap 1 obejmuje też grafiki potrzebne w późniejszych etapach:
- auta, koła, tor, trybuny, choinkę, zegary, LCD, pedały, łopatki, paski, kontrolki;
- autoloady w wersji podstawowej: GameState z zapisem, Economy, atrapa AdManager, szkielet AudioManager.

### Zadania dodatkowe (poza listą etapów)

- **Wersja Web do testów na iPhonie** (`79c9d04`, `e4857b9`):
  - renderer Compatibility, eksport jednowątkowy (bez SharedArrayBuffer), sterowanie dotykiem;
  - nakładka „Obróć telefon poziomo” w pionie;
  - GitHub Actions (`.github/workflows/web.yml`) po każdym pushu buduje wersję Web, uruchamia
    testy i publikuje na GitHub Pages: https://mfxpl123.github.io/Rev-Garage/
  - Autoload `PixelScaler` poszerza widok do proporcji ekranu, żeby skalowanie całkowite
    nie zostawiało czarnych pasów.

### Poprawki menu głównego (`c971ae2`)

- **Czcionka z polskimi znakami.** Jersey 10 nie trzymała siatki pikseli i rozmywała ogonki.
  - Zastąpiła ją własna czcionka bitmapowa **Rev Pixel** (OFL, `assets/fonts/RevPixel-Regular.ttf`).
    Ma ręcznie narysowane ą ć ę ł ń ó ś ź ż i Ą Ć Ę Ł Ń Ó Ś Ź Ż.
  - Źródło: `tools/pixel_font.py`, które buduje TTF.
  - Jersey 10 leży tylko w `tools/fonts/` i służy wyłącznie do napisu w logo.
- **Podtytuł logo:** „NOCNE WYŚCIGI DRAG” na ciemnym ukośnym pasku z czerwoną linią.
- **Auto w menu:** zamiast kombi jest niskie dwudrzwiowe coupé **Kazu S13R** (przerysowana
  sylwetka) w kolorze lakieru gracza. Służy do tego `CityBackground.car_model = "kazu_s13r"`,
  a lakier pochodzi z zapisu gracza.
- **Neony:** czytelne krótkie napisy.
  - Szyldy pionowe: BAR, HOTEL, KLUB, SUSHI, NEON.
  - Billboardy: RAMEN, 24H.
  - Reklamy na trybunach i tablica META też są pisane nową czcionką.
- **Układ:** szersza kolumna przycisków (mieści „SKLEP CZĘŚCI” w 2×); księżyc i komunikat
  nie nachodzą na przyciski.

---

## Ustalenia techniczne

### Polecenia

```bash
python3 tools/generate_sprites.py             # grafiki + czcionka (pip install pillow fonttools)
godot --headless --path . --import            # import po zmianie zasobów
godot --headless --path . --quit              # sprawdzenie startu, musi być bez błędów
godot --headless --path . -s tests/test_core.gd   # testy logiki (obecnie 47 OK)
godot --headless --path . --export-release "Web" build/web/index.html
```

### Grafika i czcionki

- **Generator grafik**
  - Grafik i czcionki nie edytuje się ręcznie: zmiany robi się w generatorze i przegenerowuje.
  - Generator jest deterministyczny: dwa uruchomienia dają identyczne pliki.
- **Rev Pixel**
  - Używaj tylko rozmiarów 12, 24, 36 (1×, 2×, 3×); inne rozmywają piksele.
  - W motywie: domyślnie 12, przyciski i `TitleLabel` 24.
  - Brakujący znak dorysuj w `tools/pixel_font.py`. Siatka komórki:
    - wiersze 0–2: kreski i kropki nad literą;
    - wiersze 3–9: wersaliki;
    - wiersze 5–9: małe litery;
    - wiersze 10–11: opadające elementy i ogonki.
- **Press Start 2P:** tylko cyfry na wyświetlaczach (wariant `DigitLabel`, rozmiar 8).
- **Import czcionek:** bez wygładzania, hintingu i subpixel; `allow_system_fallback=false`.
- **Motyw** `ui/theme.tres` ma warianty: `PrimaryButton`, `TitleLabel`, `DigitLabel`, `ChipPanel`.
- **Obracane sprite'y** (koła, wskazówki) mają parzyste rozmiary, żeby oś obrotu leżała na rogu piksela.

### Ekran

- Widok ma co najmniej 480x270: `stretch viewport`, `aspect expand`, skala całkowita, Nearest.
- `PixelScaler` dobiera skalę i poszerza widok, np. iPhone 13 daje widok 750x342.
- Interfejs zawsze kotwicz do krawędzi; nie zakładaj stałych 480x270.

### Auta

- Modele (`assets/sprites/cars/cars.json`):
  - `mirai_kei`: auto startowe gracza;
  - `kazu_s13r`: coupé z menu;
  - `torano_gt`;
  - `raijin_rz`.
- Lakiery: `czerwony`, `niebieski`, `bialy`, `czarny`, `zolty`, `zielony`.
- `CarView` (`scripts/car/car_view.gd`) składa nadwozie, koła i cień.
  - Punkt zaczepienia to ziemia pod środkiem auta.
  - Właściwości: `speed_px` kręci kołami, `engine_running` daje drganie nadwozia.

### Sceny i dane

- **Ścieżki przyszłych ekranów** są w `SCREENS` w `scenes/main_menu/main_menu.gd`:
  - `res://scenes/garage/garage.tscn`;
  - `res://scenes/race/race.tscn`;
  - `res://scenes/dealer/dealer.tscn`;
  - `res://scenes/parts_shop/parts_shop.tscn`;
  - `res://scenes/options/options.tscn`.

  Menu otwiera scenę, jeśli istnieje, a w przeciwnym razie pokazuje komunikat
  „Ten ekran pojawi się w kolejnym etapie.”
- **Tło nocnego miasta** jest wielokrotnego użytku: `scenes/common/city_background.tscn`.
- **Górny pasek** z walutami: `scenes/ui/top_bar.tscn`.
- **Zapis**
  - Wszystkie dane gracza są w `GameState.data`.
  - Gałęzie: `currencies`, `garage` (owned, current, paint, upgrades), `progress`, `settings`.
  - Po zmianie wołaj `GameState.request_save()`.
  - Nowe pola dodawaj w `default_data()`; stare zapisy uzupełnią się same.
- **Waluty** zmieniaj tylko przez `Economy.add()` / `Economy.spend()`; zmianę ogłasza sygnał `currency_changed`.

### Git

- Repozytorium: https://github.com/mfxpl123/Rev-Garage (gałąź `main`).
- Commity piszemy po polsku, jeden commit na etap lub poprawkę.
- Każdy push uruchamia build Web i publikację na Pages.
