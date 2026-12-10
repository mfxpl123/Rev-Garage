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
  - Żadnych prawdziwych marek aut: tylko fikcyjne modele (obecnie „Hayate Kei”, „Hayate R”, „Kagero RS”, „Raiden GT-S”).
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
| 2 | Garaż | ✅ zrobione (razem z etapem 3) | `4aa4305` |
| 3 | Wyścig z fizyką i deską rozdzielczą | ✅ zrobione (razem z etapem 2) | `4aa4305` |
| 4 | Ekran wyniku i ekonomia | ✅ zrobione | `ee78eae` |
| 5 | Hamownia i sklep części | ✅ zrobione | `46a6d90` |
| 6 | Salon i zapis gry | ⏳ następny, czeka na decyzję | |
| 7 | Dźwięk, dopieszczenie, eksport Android | ⏳ | |

Etap 1 obejmuje też grafiki potrzebne w późniejszych etapach:
- auta, koła, tor, trybuny, choinkę, zegary, LCD, pedały, łopatki, paski, kontrolki;
- autoloady w wersji podstawowej: GameState z zapisem, Economy, atrapa AdManager, szkielet AudioManager.

### Etapy 2 i 3: garaż i wyścig drag

Zrobione razem, na prośbę użytkownika („wyścig to serce gry”).
Zrzuty: `docs/zrzut_garaz.png`, `docs/zrzut_wyscig_start.png`, `docs/zrzut_wyscig.png`, `docs/zrzut_wynik.png`.

- **Przepływ:** menu → WYŚCIG → garaż (przycisk DRAG miga) → DRAG → wyścig.
  Przycisk GARAŻ w menu też otwiera garaż, ale bez migania.
- **Garaż** (`scenes/garage/`):
  - auto gracza w skali 2 na tle nocnego miasta;
  - karta auta: moc, moment, masa, napęd i liczba biegów (z `CarDB`), wybór lakieru (6 próbek, zapis w `garage.paint`);
  - kolumna trybów: DRAG, ULICA (od etapu 4 nieaktywna z plakietką „WKRÓTCE”), FABUŁA (zablokowana, kłódka);
  - panel: dystans, poziom rywala, nagroda za wygraną, rekord auta, liczba wyścigów i wygranych;
    przycisk MENU (i Esc/wstecz).
- **Wyścig** (`scenes/race/`):
  - dwa pasy (rywal na górnym, dalszym), paralaksa: niebo, miasto, trybuny, tablice 100/200/300 m, meta, ściana z opon;
  - górny pas: paski postępu, nazwy, stoper LCD, tryb, pauza;
  - choinka startowa, komunikaty (IDEALNY START, IDEALNA ZMIANA, FALSTART…), pasek temperatury opon;
  - deska: sprzęgło, hamulec, łopatki „−” i „+”, obrotomierz z czerwonym polem i zieloną strefą startu,
    5 diod zmiany biegu, LCD biegu i prędkości, prędkościomierz (km/h albo mph), kontrolki, pedał gazu;
  - dym spod kół przy burnoucie i uślizgu, każde koło auta kręci się osobno (napędzane szybciej przy uślizgu);
  - pauza (przycisk, Esc, utrata fokusu): WZNÓW, OD NOWA, GARAŻ.
- W etapie 3 wynik był prostym oknem; w etapie 4 zastąpił go osobny ekran wyniku.
- **Postęp:** każdy ukończony wyścig zwiększa `progress.races`; wygrana zwiększa `progress.wins`
  i `progress.rival_level`.

### Etap 4: ekran wyniku i ekonomia

Zrzut: `docs/zrzut_wynik.png`.

- **Ekran wyniku** (`scenes/result/result_screen.tscn` + `.gd`, klasa `ResultScreen`):
  - pełny ekran nad przyciemnionym torem, u góry pasek walut z tytułem WYNIK;
  - tytuł WYGRANA! / PRZEGRANA / FALSTART i podpis (kto został w tyle, następny poziom rywala);
  - kolumna CZASY: twój czas, czas rywala, różnica, reakcja, 60 stóp (18 m), prędkość na mecie,
    rekord auta (z dopiskiem NOWY!);
  - kolumna NAGRODA: pozycje nagrody, RAZEM z licznikiem, przycisk „PODWÓJ NAGRODĘ (REKLAMA)”;
  - przyciski JESZCZE RAZ i GARAŻ; HUD wyścigu jest wtedy schowany.
- **Nagrody** (`scripts/race/race_rewards.gd`, klasa `RaceRewards`, bez autoloadów):
  - wygrana: 500 × 1,15^(poziom rywala − 1), zaokrąglone do 10
    (poziom 1: 500, 2: 580, 5: 870, 10: 1 760, 15: 3 540, 20: 7 120);
  - przegrana: 25% tej kwoty („za udział”), falstart: 0;
  - premie liczone od nagrody za wygraną (także przy przegranej, nie przy falstarcie):
    idealny start +10%, idealna zmiana biegu +4% za każdą (najwyżej 5), pobity rekord auta +20%
    (pierwszy przejazd autem ustawia rekord bez premii).
- **Wypłata:** `race.gd` (`_settle_race`) już na mecie zapisuje rekord i postęp oraz dopisuje
  nagrodę przez `Economy.add()`. Wyjście z wyścigu przed ekranem wyniku niczego nie zabiera.
  Na ekranie wyniku `CurrencyChip.animate_from()` pokazuje przyrost gotówki.
- **Podwojenie:** `AdManager.show_rewarded("double_reward")`; po sygnale `reward_earned` ekran dopisuje
  drugi raz tę samą sumę. Najwyżej raz na wyścig; przy `rewarded_ad_failed` komunikat i przycisk
  wraca. Na razie atrapa reklamy (plansza „REKLAMA (ATRAPA)” na 2 s).
- **Zapis:** nowe pole `progress.best_times` (`{id_auta: czas}`), metody `GameState.best_time()`,
  `submit_time()`, `rival_level()`. Gotówka jest w `currencies.cash` jak dotąd.
- **Garaż:** ULICA nieaktywna z plakietką „WKRÓTCE”; w panelu nagroda za wygraną z bieżącym rywalem
  i rekord auta.
- Diamenty i skrzynki nie są jeszcze przyznawane za wyścigi.

**Pomysł na później: tryb ULICA** (odłożony decyzją użytkownika, przycisk nieaktywny):
- wyścig ze startem z jazdy: oba auta jadą ok. 60 km/h, start na sygnał;
- dystans 800 m;
- ta sama fizyka (`CarPhysics`), deska i sterowanie co w DRAG; do przemyślenia sygnał startu,
  bieg na starcie i nagrody.

Balans rywali względem cen części ustalono w etapie 5 (tabela rywali, niżej).

### Zmiana nazw aut po etapie 4 (`fa016f8`, poprawka `745552c`)

Na prośbę użytkownika; stare nazwy przypominały prawdziwe auta („Mirai” to model istniejącej
marki, „S13” to kod nadwozia istniejącego coupé, „RZ” to oznaczenie wersji istniejącego modelu).
Pierwsza wersja (`fa016f8`, wypchnięta dopiero razem z poprawką) zostawiała Torano GT; w poprawce użytkownik przemianował
Torano GT na Raiden GT-S (najszybsze), a czwarte auto (dawny Raijin RZ) dostało nową nazwę Kagero RS.

| Było (id) | Jest (id) | Nazwa w grze | Rola |
|-----------|-----------|--------------|------|
| `mirai_kei` | `hayate_kei` | Hayate Kei | auto startowe, FF |
| `kazu_s13r` | `hayate_r` | Hayate R | coupé (także w menu), FR |
| `raijin_rz` | `kagero_rs` | Kagero RS | trzecie auto, FR |
| `torano_gt` | `raiden_gts` | Raiden GT-S | najszybsze, 4x4 |

- Każda nazwa trzyma się swojego nadwozia z generatora (sylwetka Torano GT nazywa się teraz Raiden GT-S).
  Dane techniczne zostały przy kolejności: najszybsze auto (4x4, 455 Nm) to Raiden GT-S,
  trzecie (FR, 420 Nm) to Kagero RS.
- Nazwy sprawdzone wyszukiwarką: żadna nie jest marką ani modelem produkowanego auta.
- Pliki grafik: `assets/sprites/cars/<id>_<lakier>.png`.
- Zapis w wersji 2: `GameState._migrate()` przenosi stare id w `garage` (owned, current, paint,
  upgrades) i `progress.best_times`. Kolejne zmiany id dopisuj do `RENAMED_CARS`
  i podbijaj `SAVE_VERSION`.

### Etap 5: hamownia i sklep części

Zrzuty: `docs/zrzut_sklep.png`, `docs/zrzut_hamownia.png`, `docs/zrzut_wynik_podpowiedz.png`.

- **Przepływ:**
  - menu → SKLEP CZĘŚCI;
  - garaż → CZĘŚCI albo HAMOWNIA (przyciski na karcie auta);
  - ekran wyniku po przegranej → SKLEP.
  - Każdy zakup otwiera hamownię. WRÓĆ z hamowni prowadzi do sklepu, a ze sklepu tam,
    skąd przyszedł gracz (`GameState.shop_back_scene` / `dyno_back_scene`, nie zapisywane;
    menu je zeruje).
- **Części** (`scripts/race/parts_db.gd`, klasa `PartsDB`, bez autoloadów): 7 części × 5 poziomów.
  Efekt jednego poziomu (sumuje się liniowo) razy skala klasy auta `CLASS_GAIN`
  (Kei 0,7; Hayate R 0,35; Kagero RS 0,35; Raiden GT-S 0,5):

  | Część | Efekt na poziom (przed skalą klasy) |
  |-------|-------------------------------------|
  | Turbo | +7,5% momentu, w pełni od 4200 obr./min (od 1800 narasta) |
  | Wtrysk | +3% momentu w całym zakresie |
  | ECU | +1,5% momentu, +120 obr./min odcięcia, krzywa rozciągnięta nad szczytem |
  | Wydech | +2,5% momentu u góry (40% przy 2500, 100% od 5500) |
  | Opony | +6% przyczepności |
  | Skrzynia | przełożenie główne krótsze o 1%, przerwa przy zmianie biegu krótsza o 12% |
  | Redukcja masy | −2,5% masy |

  - `PartsDB.apply(spec, upgrades)` przelicza krzywą momentu co 250 obr./min; woła ją
    `CarDB.build_spec(model, upgrades)`. `CarDB.summary(spec)` daje moc, moment, masę, grip
    i szacowany czas 1/4 mili.
  - Ceny: `BASE_PRICE` (1100–1500) × `LEVEL_MULT` (1,0 / 1,35 / 1,7 / 2,1 / 2,5) × `CLASS_MULT`
    (Kei 1; Hayate R 2,4; Kagero RS 4; Raiden GT-S 6), zaokrąglone do 50.
    Pełny tuning Hayate Kei: 74 300.
  - `PartsDB.recommend()` wybiera część z najlepszym zyskiem czasu na 1/4 mili do ceny;
    `recommend_async()` liczy po jednej części na klatkę (bez przycięcia ekranu).
- **Sklep** (`scenes/parts_shop/`):
  - lista 7 części z ikoną, poziomem (5 kropek) i ceną; polecana część ma złotą nazwę;
  - szczegóły: opis, efekt następnego poziomu, tabela teraz → po zakupie (moc, moment, masa,
    przyczepność, szacowany czas 1/4 mili), podgląd wykresu, przycisk KUP / BRAKUJE / MAKS. POZIOM;
  - zakup: `Economy.spend()` → `GameState.set_part_level()` → hamownia.
- **Hamownia** (`scenes/dyno/`, wykres `scripts/ui/dyno_chart.gd`, klasa `DynoChart`):
  - auto na rolkach, wentylator, pomiar przemiata obroty od 1500 do odcięcia w 3,2 s
    (dotknięcie pomija animację);
  - wykres mocy (KM, pomarańczowy) i momentu (Nm, niebieski): poprzedni pomiar przerywany,
    nowy ciągły;
  - wynik: przyrost „+18 KM” / „+12 Nm” i tabela różnic względem poprzedniego pomiaru;
  - poprzedni pomiar to poziomy części zapisane w `garage.dyno[id_auta]`
    (pusty = auto seryjne); po pomiarze zapis się aktualizuje.
- **Podpowiedź po przegranej** (ekran wyniku, nie przy falstarcie):
  - „Warto ulepszyć: Turbo (poziom 2)”, zysk czasu i cena (albo ile brakuje), przycisk SKLEP;
  - po pełnym tuningu: „To auto ma już pełny tuning.”
- **Zapis:**
  - `garage.upgrades[id_auta] = {część: poziom}` (pole było od etapu 1);
  - nowe `garage.dyno[id_auta]` (stan części przy ostatnim pomiarze);
  - metody `GameState.upgrades_of()`, `set_part_level()`, `dyno_snapshot()`, `set_dyno_snapshot()`;
  - nowa gra zaczyna z 0 gotówki (`GameState.START_CASH`), istniejące zapisy zachowują gotówkę.
- **Garaż:** przyciski CZĘŚCI i HAMOWNIA, wiersz „Części n/35 poziomów”; moc i moment z ulepszeniami.
- **Rywale** (`scripts/race/rival_driver.gd` + tabela `scripts/race/rival_table.gd`, klasa `RivalTable`):
  - każdy poziom ma docelowy czas 1/4 mili:
    - poziomy 1–8: 17,8 − 0,35 na poziom;
    - poziomy 9–16: −0,25 na poziom;
    - od 17: −0,2 na poziom.
  - `tools/balance_sim.gd --calibrate` dobiera do każdego z 30 poziomów auto, części i mnożnik
    momentu tak, żeby mediana czasu rywala trafiła w cel (wyżej używany jest ostatni wiersz);
  - auta: poziomy 1–15 Hayate Kei (od 7 z częściami), 16–24 Hayate R, 25–27 Kagero RS,
    28–30 Raiden GT-S;
  - umiejętność 0,25 + 0,07 na poziom (najwyżej 0,95).
  - Po zmianie fizyki, części albo celów trzeba przeliczyć tabelę (`--calibrate`, ok. 80 s).
- **Fizyka:** poprawki potrzebne do tego, żeby każde ulepszenie skracało czas:
  - uślizg na pełnym gazie zabiera najwyżej 25% siły (wcześniej 40%; komentarz w kodzie mówił 25%);
  - boty zmieniają bieg według obrotów wynikających z prędkości kół (`CarPhysics.drive_rpm()`),
    a nie obrotów silnika, więc przy krótkiej przerwie nie wrzucają kilku biegów naraz;
  - bot nie zmienia biegu tuż przed metą;
  - `CarPhysics.ideal_run(spec)` to czas 1/4 mili idealnego kierowcy: najlepszy z 5 obrotów startu,
    krok 1/120 s, z pamięcią podręczną. Używają go sklep, hamownia i balans.
- **Wynik symulacji balansu** (`tools/balance_sim.gd`, gracz kupuje polecaną część, gdy go stać,
  bez podwajania nagrody reklamą):

  | | Dobry gracz (0,85) | Przeciętny gracz (0,65) |
  |---|---|---|
  | Pierwszy zakup (turbo, 1 500) | po 3 wygranych | po 3 wygranych |
  | Pierwsza wygrana z poziomem 8 | 8. wyścig, 3–4 poziomy części | ok. 9. wyścig, ok. 4 poziomy |
  | Pełny tuning Hayate Kei | ok. 45 wyścigów | ok. 56 wyścigów |
  | Rywal po pełnym tuningu | poziom 16 (seryjny Hayate R) | poziom 16 |

  - Seryjny Kei (dobry gracz, 15,9 s) wygrywa do poziomu 6.
  - Z 5 poziomami części (15,1 s) wygrywa do poziomu 8.
  - Po pełnym tuningu (13,45 s) wygrywa do poziomu 15; na dalsze poziomy potrzebne jest lepsze auto (etap 6).
  - Kei po pełnym tuningu jest wolniejszy od seryjnego Hayate R (sprawdza to test).

**Do decyzji użytkownika:**
- Ceny aut w salonie (etap 6) trzeba dopasować do tego, że po pełnym tuningu Kei
  (ok. 75 tys. zarobione) gracz utyka na poziomie ok. 16. Części droższych aut kosztują
  2,4× / 4× / 6× więcej.
- Podwajanie nagrody reklamą skraca wszystkie te czasy mniej więcej o połowę.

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
- **Auto w menu:** zamiast kombi jest niskie dwudrzwiowe coupé (dziś **Hayate R**, przerysowana
  sylwetka) w kolorze lakieru gracza. Służy do tego `CityBackground.car_model = "hayate_r"`,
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
godot --headless --path . -s tests/test_core.gd   # testy logiki (obecnie 190 OK)
godot --headless --path . -s tools/balance_sim.gd -- --quick      # balans: ceny i kariery (ok. 20 s)
godot --headless --path . -s tools/balance_sim.gd                 # pełny raport balansu (ok. 2 min)
godot --headless --path . -s tools/balance_sim.gd -- --calibrate  # przelicza scripts/race/rival_table.gd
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
- **Motyw** `ui/theme.tres` ma warianty: `PrimaryButton`, `TitleLabel`, `DigitLabel`, `ChipPanel`,
  `LockedButton` (wygląda na wyłączony, ale da się go kliknąć i pokazać komunikat),
  `SmallButton` (czcionka 12, np. pauza).
- **Obracane sprite'y** (koła, wskazówki) mają parzyste rozmiary, żeby oś obrotu leżała na rogu piksela.

### Ekran

- Widok ma co najmniej 480x270: `stretch viewport`, `aspect expand`, skala całkowita, Nearest.
- `PixelScaler` dobiera skalę i poszerza widok, np. iPhone 13 daje widok 750x342.
- Interfejs zawsze kotwicz do krawędzi; nie zakładaj stałych 480x270.

### Auta

- Modele (`assets/sprites/cars/cars.json`):
  - `hayate_kei` (Hayate Kei): auto startowe gracza, przedni napęd;
  - `hayate_r` (Hayate R): coupé z menu, tylny napęd;
  - `kagero_rs` (Kagero RS): tylny napęd;
  - `raiden_gts` (Raiden GT-S): najszybsze, napęd 4x4.
- Lakiery: `czerwony`, `niebieski`, `bialy`, `czarny`, `zolty`, `zielony`.
- `CarView` (`scripts/car/car_view.gd`) składa nadwozie, koła i cień.
  - Punkt zaczepienia to ziemia pod środkiem auta.
  - Właściwości: `speed_px` kręci kołami, `engine_running` daje drganie nadwozia.

### Sceny i dane

- **Ścieżki ekranów** są w `SCREENS` w `scenes/main_menu/main_menu.gd`:
  - `res://scenes/garage/garage.tscn` (przyciski WYŚCIG i GARAŻ; WYŚCIG ustawia
    `GameState.highlight_modes`, więc w garażu miga DRAG);
  - wyścig `res://scenes/race/race.tscn` otwiera się z garażu (tryb DRAG), a na końcu dodaje
    do siebie ekran wyniku `res://scenes/result/result_screen.tscn`;
  - `res://scenes/dealer/dealer.tscn`;
  - `res://scenes/parts_shop/parts_shop.tscn` (sklep części; także z garażu i z ekranu wyniku);
  - hamownia `res://scenes/dyno/dyno.tscn` otwiera się z garażu i po zakupie w sklepie;
  - `res://scenes/options/options.tscn`.

  Menu otwiera scenę, jeśli istnieje, a w przeciwnym razie pokazuje komunikat
  „Ten ekran pojawi się w kolejnym etapie.”
- **Tło nocnego miasta** jest wielokrotnego użytku: `scenes/common/city_background.tscn`.
- **Górny pasek** z walutami: `scenes/ui/top_bar.tscn`.
- **Zapis**
  - Wszystkie dane gracza są w `GameState.data`.
  - Gałęzie: `currencies`, `garage` (owned, current, paint, upgrades, dyno),
    `progress` (races, wins, rival_level, best_times), `settings`.
  - Po zmianie wołaj `GameState.request_save()`.
  - Nowe pola dodawaj w `default_data()`; stare zapisy uzupełnią się same.
  - Zmiana id albo struktury: podbij `SAVE_VERSION` i dopisz przeniesienie w `_migrate()`.
  - Auto i lakier zmieniaj przez `GameState.set_current_car()` / `set_current_paint()`.
- **Waluty** zmieniaj tylko przez `Economy.add()` / `Economy.spend()`; zmianę ogłasza sygnał `currency_changed`.
- **Reklamy nagradzane:** każde miejsce ma własny `placement` (np. `double_reward`); ekran
  reaguje tylko na sygnały ze swoim placementem.

### Sterowanie wyścigu

Wszystkie sposoby działają naraz (`scripts/race/race_input.gd`):

| Akcja | Dotyk | Mysz | Klawiatura |
|-------|-------|------|------------|
| Gaz | prawy pedał | lewy przycisk na pedale | ↑ / W |
| Hamulec | lewy pedał HAMULEC | lewy przycisk na pedale | ↓ / S |
| Sprzęgło | lewy pedał SPRZĘGŁO | lewy przycisk na pedale albo prawy przycisk w dowolnym miejscu | spacja / C |
| Bieg w górę / w dół | łopatka „+” / „−” | kliknięcie łopatki albo kółko | → D E / ← A Q |
| Pauza | przycisk w prawym górnym rogu | to samo | Esc / P |

- Dotyk: każdy palec jest przypisany do pedału, na którym go położono, więc działa multitouch
  (gaz + łopatka, sprzęgło + gaz). Przesunięty palec przejmuje pedał, na który wjechał.
- Projekt ma `pointing/emulate_touch_from_mouse=true`: lewy przycisk myszy przychodzi jako dotyk.
- Obszary dotyku gazu i łopatki „+” sięgają nad deskę (`Dashboard.pad_at`), żeby łatwo było trafić kciukiem.
- Akcje `race_*` są w sekcji `[input]` w `project.godot`.

### Wyścig: fazy i model

- **Fazy** (`race.gd`, `enum Phase`):
  1. `PREP`: auto w strefie burnoutu (7 m przed linią); gaz + hamulec = burnout nagrzewa opony.
  2. `STAGING`: wciśnięcie sprzęgła; oba auta toczą się do linii (1,3 s).
  3. `STAGED`: trzymanie sprzęgła przez losowe 0,6–1,4 s uruchamia choinkę.
  4. `COUNTDOWN`: trzy żółte co 0,5 s; puszczenie sprzęgła teraz = falstart.
  5. `RACING`: po zielonym; start = puszczenie sprzęgła.
  6. `FINISHED`: meta liczona z interpolacją w obrębie klatki; wynik po 1,6 s.
- **Fizyka** (`scripts/race/car_physics.gd`, bez węzłów, testowalna):
  - silnik ↔ sprzęgło i skrzynia ↔ koła napędzane ↔ opona ↔ nadwozie, podkroki 1/240 s
    (symulacje bez gracza: 1/120 s);
  - przyczepność: grip auta × temperatura opon × obciążenie osi napędzanej (FR dociąża przy
    przyspieszaniu, FF odciąża, AWD ma całą masę); przy uślizgu siła spada z prędkością poślizgu;
  - opony: zimne 0,72 przyczepności, optimum 0,50–0,72 temperatury, przegrzane 0,86;
  - odcięcie zapłonu z histerezą, przerwa przy zmianie biegu (sprzęgło rozłączone, gaz odcięty);
  - `hold` = auto stoi na linii (silnik na luzie albo burnout);
  - `launch_window(spec)`: najlepsze obroty startu liczone symulacją 18,3 m (60 stóp), z pamięcią podręczną;
    pokazywane jako zielona strefa na obrotomierzu;
  - `optimal_shift_rpm(g)`: obroty, przy których wyższy bieg daje więcej siły; zapalają diody;
  - `drive_rpm()`: obroty wynikające z prędkości kół; według nich boty zmieniają biegi;
  - `simulate_run()` / `ideal_run(spec)`: przejazd idealnego kierowcy (sklep, hamownia, balans).
- **Dane aut** (`scripts/race/car_db.gd`): moment, masa, grip, napęd, biegi czterech modeli.
  `CarDB.build_spec(model_id, upgrades)` nakłada części (`PartsDB.apply`).
  Czasy 1/4 mili idealnego kierowcy (`ideal_run`), seryjnie: Hayate Kei 15,6 s, Hayate R 12,6 s,
  Kagero RS 11,9 s, Raiden GT-S 11,2 s; Hayate Kei po pełnym tuningu 13,1 s.
- **Rywale** (`scripts/race/rival_driver.gd`): poziom wyznacza auto, części i mnożnik momentu
  (z tabeli `RivalTable`, patrz etap 5) oraz umiejętność (reakcja, celność obrotów startu
  i zmiany biegów, burnout). Rywal steruje tym samym modelem fizyki co gracz.
- **Widok** (`scripts/race/track_view.gd`): bez Camera2D; `PPM` = 9 px na metr, kamera trzyma
  auto gracza w 0,3 szerokości ekranu, warstwy przesuwają się z mnożnikiem paralaksy.
  `CarView.front_offset(model)` wyrównuje nos każdego auta do linii startu.

### Zrzuty ekranu i testy sterowania

- Zrzuty: `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1440x810 -s <skrypt>`,
  w skrypcie `root.get_texture().get_image().save_png(...)` po `RenderingServer.frame_post_draw`.
  Proporcje iPhone'a: `--resolution 2250x1026` (widok 750x342).
- Symulowane wejście: `Input.parse_input_event`. Dotyk podaje się w pikselach okna:
  `root.get_final_transform() * pozycja_w_grze`.
- Skrypt testów (`-s tests/test_core.gd`) kompiluje się przed autoloadami: klasy, do których
  odwołuje się bezpośrednio (`CarPhysics`, `CarDB`, `RivalDriver`, `RaceRewards`, `Dashboard`,
  `PartsDB`, `RivalTable`), nie mogą używać nazw autoloadów. Po dodaniu nowej klasy z `class_name`
  uruchom `--import`, żeby trafiła do globalnej listy klas. Deska dostaje jednostki od `race.gd` (`set_units`).
  Do węzłów korzystających z autoloadów (np. `ResultScreen`) testy sięgają bez typu (`Node`).

### Git

- Repozytorium: https://github.com/mfxpl123/Rev-Garage (gałąź `main`).
- Commity piszemy po polsku, jeden commit na etap lub poprawkę.
- Każdy push uruchamia build Web i publikację na Pages.
