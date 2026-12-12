# Rev Garage: specyfikacja i stan projektu

Ten plik to źródło prawdy o grze. Przeczytaj go przed każdym etapem.
Sekcje od „Zasady pracy” do „Etapy” to pełna specyfikacja z pierwszego zlecenia.
Niżej jest stan prac, wprowadzone poprawki i ustalenia techniczne.

Gra mobilna na Androida „Rev Garage” w Godot 4.x (GDScript). Cały interfejs po polsku.

**Ważne:** grafiki z `assets/licensed/` (kupione, na licencji) nie mogą trafić do żadnego
publicznego miejsca. Repozytorium jest przez to prywatne. Zasady: „Kupione grafiki” w ustaleniach technicznych.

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
  - Wyjątek (decyzja użytkownika): kupione grafiki na licencji w `assets/licensed/`
    (zasady w „Kupione grafiki”).
  - Nie kopiuj grafik, nazw, logo ani układu z istniejących gier.
  - Żadnych prawdziwych marek aut: tylko fikcyjne modele (obecnie „Hayate EP-R”, „Kessler K140”, „Falke R9 RS”).
  - Auta mogą być wzorowane wyglądem i osiągami na prawdziwych, ale w kodzie, plikach i opisach
    nie piszemy prawdziwych marek ani modeli (także wzorów). Nazwy i opisy aut są tylko
    w `config/cars.json`.
- Grafiki generuje skrypt Python + Pillow (`tools/generate_sprites.py`) do `assets/`
  (poza kupionymi w `assets/licensed/`):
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
7. **Salon**: fikcyjne auta z różnymi statystykami i cenami (pierwotnie 4, od wymiany aut 3).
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
- (Dodane później na prośbę użytkownika) preset eksportu iOS do testów na własnym iPhonie:
  sekcja „Eksport iOS na własnego iPhone'a”.
- (Dodane później na prośbę użytkownika) autoload CloudSave: dobrowolne logowanie (Google)
  i zapis postępu w chmurze (Firebase): sekcja „Logowanie i zapis w chmurze”.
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
| 6 | Salon i zapis gry | ✅ zrobione; po wymianie aut przeliczone dla nowych aut | `74cf0c6`, `5cce285`, `a0bae31` |
| 7 | Dźwięk, dopieszczenie, eksport Android | ⏳ następny, czeka na decyzję | |

Etap 1 obejmuje też grafiki potrzebne w późniejszych etapach:
- auta, koła, tor, trybuny, choinkę, zegary, LCD, pedały, łopatki, paski, kontrolki;
- autoloady w wersji podstawowej: GameState z zapisem, Economy, atrapa AdManager, szkielet AudioManager.

### Etapy 2 i 3: garaż i wyścig drag

Zrobione razem, na prośbę użytkownika („wyścig to serce gry”).
Zrzuty: `docs/zrzut_wyscig_start.png`, `docs/zrzut_wyscig.png`, `docs/zrzut_wynik.png`.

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
    (poziom 1: 500, 2: 580, 5: 870, 10: 1 760, 15: 3 540); od etapu 6 tak jest tylko do poziomu 15,
    dalej +1,45% na poziom (patrz etap 6);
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

Historia: te cztery auta zastąpiła później nowa trójka (sekcja „Wymiana aut” niżej).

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

Nazwy aut, ceny części i wyniki symulacji w tej sekcji dotyczą starych aut (sprzed wymiany aut).
Aktualne liczby są w sekcjach „Etap 6” i „Wymiana aut”.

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
  (Kei 0,7; Hayate R 0,35; Kagero RS 0,35; Raiden GT-S 0,5; od etapu 6: 0,7 / 0,2 / 0,2 / 0,25):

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
- **Rywale** (`scripts/race/rival_driver.gd` + tabela `scripts/race/rival_table.gd`, klasa `RivalTable`;
  stan z etapu 5, od etapu 6 tabela ma 124 poziomy, patrz niżej):
  - każdy poziom ma docelowy czas 1/4 mili:
    - poziomy 1–8: 17,8 − 0,35 na poziom;
    - poziomy 9–16: −0,25 na poziom;
    - od 17: −0,2 na poziom.
  - `tools/balance_sim.gd --calibrate` dobiera do każdego z 30 poziomów auto, części i mnożnik
    momentu tak, żeby mediana czasu rywala trafiła w cel (wyżej używany jest ostatni wiersz);
  - auta: poziomy 1–15 Hayate Kei (od 7 z częściami), 16–24 Hayate R, 25–27 Kagero RS,
    28–30 Raiden GT-S;
  - umiejętność 0,25 + 0,07 na poziom (najwyżej 0,95).
  - Po zmianie fizyki, części albo celów trzeba przeliczyć tabelę (`--calibrate`; od etapu 6 ok. 6 min).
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

**Do decyzji użytkownika** (rozstrzygnięte w etapie 6):
- Ceny aut w salonie (etap 6) trzeba dopasować do tego, że po pełnym tuningu Kei
  (ok. 75 tys. zarobione) gracz utyka na poziomie ok. 16. Części droższych aut kosztują
  2,4× / 4× / 6× więcej.
- Podwajanie nagrody reklamą skraca wszystkie te czasy mniej więcej o połowę.

### Etap 6: salon, wybór auta i zapis gry

Zrzuty: `docs/zrzut_salon.png`, `docs/zrzut_auto_hayate_epr.png`, `docs/zrzut_auto_kessler_k140.png`,
`docs/zrzut_auto_falke_r9rs.png`, `docs/zrzut_salon_sprzedaz.png`, `docs/zrzut_salon_potwierdzenie.png`,
`docs/zrzut_garaz_wybor.png`, `docs/zrzut_opcje.png`, `docs/zrzut_opcje_reset.png`.

Pierwsza wersja (`74cf0c6`) była zrobiona dla czterech starych aut. Po wymianie aut (`5cce285`,
sekcja niżej) ceny, rywale, nagrody i symulację przeliczono dla nowej trójki. Opis niżej dotyczy nowych aut.

- **Przepływ:**
  - menu → SALON; garaż → SALON (przycisk obok MENU); ekran wyniku po pełnym tuningu → SALON;
  - WRÓĆ z salonu prowadzi do `GameState.dealer_back_scene` (garaż; nie zapisywane, menu zeruje),
    a domyślnie do menu.
- **Kolejność i ceny aut** (`scripts/race/car_db.gd`): Hayate EP-R → Kessler K140 → Falke R9 RS
  (`CarDB.ORDER`, ta sama co `RivalDriver.MODELS`).

  | Auto | Cena | 1/4 mili seryjnie → pełny tuning (idealny kierowca) | Pełny tuning |
  |------|------|------------------------------------------------------|--------------|
  | Hayate EP-R | 0 (startowe) | 14,64 → 12,90 s | 104 200 |
  | Kessler K140 | 98 000 | 12,28 → 11,22 s | 239 300 |
  | Falke R9 RS | 225 000 | 10,79 → 9,76 s | 333 350 |

  - Cena auta to ok. 94% pełnego tuningu poprzedniego (test pilnuje przedziału 80–100%).
  - Każde nowe auto seryjnie jest szybsze od poprzedniego po pełnym tuningu (test: o ponad 0,15 s;
    zapas 0,62 s i 0,43 s).
  - Części (`PartsDB`): `BASE_PRICE` 1 540–2 100 (×1,4 względem etapu 5), `CLASS_MULT` 1 / 2,3 / 3,2,
    `CLASS_GAIN` 0,7 / 0,3 / 0,35. Ceny dobrane symulacją tak, żeby tuning każdego auta trwał podobnie.
  - **Sprzedaż:** `CarDB.sell_value()` = 50% × (cena auta + `parts_value()`, czyli suma cen
    zainstalowanych poziomów części), zaokrąglone do 10. Ostatniego auta nie da się sprzedać.
    Sprzedane auto traci części, lakier i pomiar z hamowni; rekord czasu zostaje w `progress.best_times`.
- **Salon** (`scenes/dealer/`):
  - auto w skali 2 na tle miasta; karta: nazwa i opis (`CarDB.display_name()` / `description()`
    z `config/cars.json`), moc, moment, masa, napęd, „1/4 mili (szac.)” albo „1/4 mili teraz”
    (z częściami), „Pełny tuning” i wybór lakieru (przed zakupem tylko podgląd); czasy liczone w tle,
    po jednym `ideal_run` na klatkę;
  - lista aut z plakietkami AKTYWNE (złota), W GARAŻU (zielona) albo cena (czerwona, gdy brakuje);
  - przycisk KUP / BRAKUJE x / WYBIERZ / AKTYWNE i SPRZEDAJ wartość (przy ostatnim aucie
    wygląda na wyłączony i pokazuje komunikat);
  - na starcie zaznaczone jest pierwsze auto, którego gracz nie ma;
  - zakup i sprzedaż trzeba potwierdzić; kupione auto od razu jest aktywne.
- **Okno potwierdzenia** `scripts/ui/confirm_dialog.gd` (klasa `ConfirmDialog`):
  `ConfirmDialog.open(rodzic, tytuł, treść, przycisk, groźne)`, sygnały `confirmed` / `cancelled`;
  Esc i kliknięcie obok okna anulują. Wersja „groźna” ma czerwony przycisk.
- **Garaż:** strzałki po bokach auta (i klawisze ←/→) zmieniają aktywne auto z animacją,
  licznik „2/3” obok nazwy, przycisk SALON. Przy jednym aucie strzałek i licznika nie ma.
  Każde auto ma własne `garage.paint[id]`, `garage.upgrades[id]`, `garage.dyno[id]`
  i `progress.best_times[id]`. Ikony strzałek (`icon_prev`, `icon_next`) są w generatorze.
- **Ekran wyniku** po pełnym tuningu zamiast podpowiedzi części:
  - „Pełny tuning! Czas na Kessler K140.” z ceną albo kwotą, której brakuje, i przyciskiem SALON;
  - gdy następne auto jest już w garażu: „W garażu czeka szybsze: …”;
  - na Falke R9 RS: „Najszybsze auto ma już pełny tuning.”
- **Opcje** (`scenes/options/`): dźwięk, wibracje, jednostki km/h / mph, podsumowanie postępu
  i czerwony RESET POSTĘPU z potwierdzeniem → `GameState.reset_progress()`
  (zeruje auta, części, waluty, rekordy i poziom rywali; ustawienia zostają, kopia `.bak` jest usuwana).
- **Zapis** (`SAVE_VERSION` 3 od wymiany aut):
  - zapis atomowy z kopią `save.json.bak`; uszkodzony plik trafia do `save.json.bad`,
    a gra wczytuje kopię;
  - przy wczytaniu `_merge` + `_migrate` + `_sanitize` (opis w „Ustaleniach technicznych”);
  - nieznane klucze zostają, a wersja zapisu nie jest obniżana, więc zapis z nowszej wersji gry
    przetrwa uruchomienie starszej;
  - test sprawdza pełny obieg (zapis → odczyt → zapis daje identyczny plik), zapisy z etapów 5 i 6
    ze starymi autami, zapis z błędnymi wartościami, uszkodzony zapis z kopią i reset.
- **Rywale:** tabela ma 101 poziomów (`--calibrate`, ok. 8 min). Auto rywala: Hayate EP-R 1–35,
  Kessler K140 36–68, Falke R9 RS 69–101. Cele (`KNOTS` w `tools/balance_sim.gd`) mają dla każdego
  auta trzy odcinki:
  - wejście: poziomy, które nowe, seryjne auto wygrywa od razu (auto startowe: 1–7, potem 3 poziomy);
  - tuning: 16 poziomów (EP-R 7–23, K140 38–54, Falke 71–87) ułożonych według kosztu części
    (co 2 poziomy rywal odpowiada graczowi, który wydał kolejną 1/8 kosztu pełnego tuningu;
    czas to średnia median gracza 0,65 i 0,85 + 0,03 s; mediany są w komentarzu przy `KNOTS`);
  - plateau: 12–14 poziomów z łagodnym spadkiem czasu (23–35, 54–68, 87–101): gracz po pełnym
    tuningu dalej wygrywa część wyścigów i zbiera na następne auto.
  Powyżej poziomu 101 rywal już się nie zmienia (`advance_rival_level`, `max_rival_level`).
  Mediany zależą od podziału kosztu części, nie od ich bezwzględnej ceny: równe przeskalowanie cen
  części jednego auta nie wymaga nowej tabeli.
- **Nagrody:** do poziomu 15 +15% na poziom, dalej +1,2% na poziom (`RaceRewards.GROWTH_STEPS`):
  15: 3 540, 23: 3 890, 36: 4 540, 58: 5 910, 69: 6 740, 91: 8 760, 101: 9 870; ponad tabelą nie rosną.
- **Wynik symulacji balansu** (`--quick`, 4 kariery na wariant; gracz kupuje polecaną część,
  gdy go stać, po pełnym tuningu zbiera na następne auto, starego nie sprzedaje):

  | Wyścigi na auto | Dobry (0,85) bez reklam | Przeciętny (0,65) bez reklam | Dobry z reklamą | Przeciętny z reklamą |
  |---|---|---|---|---|
  | Hayate EP-R: tuning / zbieranie na K140 | 44 / 27 | 57 / 48 | 19 / 11 | 22 / 20 |
  | Kessler K140: tuning / zbieranie na Falke | 44 / 46 | 56 / 71 | 18 / 15 | 21 / 26 |
  | Falke R9 RS: tuning | 44 | 57 | 18 | 20 |
  | Kupno Falke R9 RS (wyścig nr) | 161 | 232 | 62 | 88 |

  - Bez reklam tuning jednego auta to 43–45 wyścigów dla dobrego gracza i 51–62 dla przeciętnego
    (wszystkie auta i kariery); w trakcie tuningu gracz wygrywa ok. 22–24 wyścigi.
  - Reklama po każdym wyścigu skraca tuning ok. 2,5–2,8 raza (podwaja nagrodę, a gracz szybciej
    mija poziomy, na których przegrywa).
  - Gracz po pełnym tuningu jest na poziomie rywala ok. 23–24 (EP-R), 55–58 (K140), 87–91 (Falke).
  - Ze sprzedażą starego auta zaraz po kupnie nowego (`--quick --sell`) zbieranie się nie zmienia,
    ale pieniądze ze sprzedaży idą na części nowego auta: bez reklam tuning Kessler K140 28 / 40,
    Falke R9 RS 17 / 20 wyścigów (dobry / przeciętny), z reklamą 10–17. Sprzedaż pełnego tuningu
    oddaje: Hayate EP-R 52 100 (22% tuningu K140), Kessler K140 168 650 (51% tuningu Falke).
  - Próby cen: przy cenach części z etapu 5 tuning trwał 26–46 wyścigów (za krótko), przy ×1,5
    48–78 (za długo). Liczba wyścigów rośnie szybciej niż ceny, bo gracz dłużej stoi na poziomach,
    na których przegrywa (przegrana daje 25% nagrody).

**Do decyzji użytkownika:**
- Zbieranie na następne auto trwa długo, zwłaszcza na Falke R9 RS: przeciętny gracz bez reklam
  potrzebuje 71 wyścigów, więcej niż na tuning. Wynika to z zasady „auto kosztuje tyle, co pełny
  tuning poprzedniego”. Jeśli to za długo: tańszy Falke (np. 60–70% tuningu K140) albo wyższe
  nagrody na plateau rywali 54–68.
- Sprzedaż (50% ceny auta i 50% części) bardzo skraca tuning Falke R9 RS (17–20 wyścigów zamiast
  44–57), bo pełny K140 oddaje połowę kosztu tuningu Falke. Jeśli ma to być wolniejsze: niższy udział
  części w cenie sprzedaży (np. 25%).

### Wymiana aut: Hayate EP-R, Kessler K140, Falke R9 RS (`5cce285`)

Na prośbę użytkownika trzy nowe auta zastąpiły cztery stare (Hayate Kei, Hayate R, Kagero RS,
Raiden GT-S) w kodzie, grafikach, ekranach i dokumentacji. Wygląd i osiągi są wzorowane
na prawdziwych autach, ale nazwy są fikcyjne; prawdziwych marek i modeli nie piszemy nigdzie
(kod, pliki, opisy, commity). Zrzut z komunikatem po wczytaniu starego zapisu:
`docs/zrzut_menu_wymiana_aut.png`; auta w powiększeniu: `docs/podglad_aut.png`.

| Id | Nazwa | Silnik | Moc / moment | Odcięcie | Napęd | Masa | Biegi |
|----|-------|--------|--------------|----------|-------|------|-------|
| `hayate_epr` | Hayate EP-R | 2.0 R4 wolnossący | 200 KM / 196 Nm | 8 000 | FF | 1 200 kg | 6 |
| `kessler_k140` | Kessler K140 | 3.0 R6 turbo | 340 KM / 500 Nm (od 1 500 obr./min) | 7 000 | FR | 1 475 kg | 8 |
| `falke_r9rs` | Falke R9 RS | 4.0 bokser wolnossący | 525 KM / 465 Nm | 9 000 | RR | 1 450 kg | 7 |

- **Nazwy i opisy** są tylko w `config/cars.json` (czyta je `CarDB.config()`; w grze
  `CarDB.display_name()` / `CarView.model_name()` i `CarDB.description()`). Id muszą być takie same
  jak w `CarDB` i w generatorze. W scenach napisy zastępcze to „AUTO”.
- **Grafiki** (`CAR_MODELS` w `tools/generate_sprites.py`), bez logo i emblematów:
  - Hayate EP-R: krótki trzydrzwiowy hatchback, spojler na dachu, pionowe lampy tylne, felgi 12 px;
  - Kessler K140: hatchback z długą maską i krótkim tyłem, podwójna końcówka wydechu, felgi 14 px;
  - Falke R9 RS: fastback z opadającym tyłem, duże tylne skrzydło na wspornikach od góry,
    splitter, lampa w błotniku, czerwone centralne nakrętki kół. To auto stoi w menu.
  - Generator usuwa grafiki aut, których nie ma w `CAR_MODELS` (razem z plikami `.import`).
- **Fizyka:**
  - krzywe momentu w `CarDB.SPECS` to moment na wale; na koła trafia `driveline_eff`
    (EP-R 0,85, K140 0,83, Falke 0,86);
  - napęd zmienia przyczepność na starcie: nacisk na oś napędzaną to `drive_weight` ± 0,2 × a/g
    (FF traci, FR i RR zyskują);
  - zielone strefy startu: Hayate EP-R ok. 2 850–4 150 obr./min (start z wyższych obrotów kończy się
    uślizgiem: 60 stóp 2,95 zamiast 2,60 s), Kessler K140 ok. 1 350–4 150, Falke R9 RS ok. 4 850–7 650;
  - grip: EP-R 1,25, K140 1,85, Falke 1,80 (przy wyższym gripie Falke startowałby bez kary
    nawet z odcięcia);
  - testy sprawdzają moc, moment, odcięcie i liczbę biegów każdego auta, czasy 1/4 mili
    (EP-R 14–16,5 s, Falke 10–12 s) i to, że Hayate EP-R z napędem FR startuje szybciej niż z FF.
- **Zapis w wersji 3** (`GameState._replace_cars_v3`, raz, przy wczytaniu zapisu w wersji < 3):
  - dotychczasowe auto startowe (Hayate Kei) staje się Hayate EP-R z tymi samymi poziomami części,
    lakierem i pomiarem z hamowni; to jest aktywne auto;
  - za każde inne auto gracz dostaje w gotówce jego cenę i wartość zainstalowanych części według
    starych cen (`V2_CAR_PRICES`, `V2_PART_*`, zamrożone w `game_state.gd`);
  - rekordy starych aut znikają (inne auto, inny czas);
  - poziom rywala to najwyżej poziom, który wygrywa Hayate EP-R z przeniesionymi częściami
    (`GameState.rival_level_for(spec)`: czas idealnego kierowcy + 0,4 s);
  - menu raz pokazuje komunikat „Nowe auta w grze! Twoje auto to teraz Hayate EP-R. Za pozostałe auta
    dostajesz …” (`GameState.cars_replaced_refund`).
  - Kolejne migracje: v1 → v2 zmienia id (`RENAMED_CARS`), v2 → v3 wymienia auta.

### Zadania dodatkowe (poza listą etapów)

- **Wersja Web do testów na iPhonie** (`79c9d04`, `e4857b9`):
  - renderer Compatibility, eksport jednowątkowy (bez SharedArrayBuffer), sterowanie dotykiem;
  - nakładka „Obróć telefon poziomo” w pionie;
  - od poprawki dla Safari własny szablon strony `web/shell.html` (sekcja „Wersja Web na iPhonie
    i iPadzie”);
  - GitHub Actions (`.github/workflows/web.yml`) po każdym pushu buduje wersję Web, uruchamia
    testy i publikuje grę na Cloudflare Pages: https://rev-garage.pages.dev (sekcja „Hosting”).
    Do końca przenosin gra jest też na GitHub Pages.
  - Autoload `PixelScaler` poszerza widok do proporcji ekranu, żeby skalowanie całkowite
    nie zostawiało czarnych pasów.

### Poprawki menu głównego (`c971ae2`)

- **Czcionka z polskimi znakami.** Jersey 10 nie trzymała siatki pikseli i rozmywała ogonki.
  - Zastąpiła ją własna czcionka bitmapowa **Rev Pixel** (OFL, `assets/fonts/RevPixel-Regular.ttf`).
    Ma ręcznie narysowane ą ć ę ł ń ó ś ź ż i Ą Ć Ę Ł Ń Ó Ś Ź Ż.
  - Źródło: `tools/pixel_font.py`, które buduje TTF.
  - Jersey 10 leży tylko w `tools/fonts/` i służy wyłącznie do napisu w logo.
- **Podtytuł logo:** „NOCNE WYŚCIGI DRAG” na ciemnym ukośnym pasku z czerwoną linią.
- **Auto w menu:** zamiast kombi było niskie dwudrzwiowe coupé (Hayate R); od wymiany aut stoi tam
  **Falke R9 RS** w kolorze lakieru gracza. Służy do tego `CityBackground.car_model = "falke_r9rs"`,
  a lakier pochodzi z zapisu gracza.
- **Neony:** czytelne krótkie napisy.
  - Szyldy pionowe: BAR, HOTEL, KLUB, SUSHI, NEON.
  - Billboardy: RAMEN, 24H.
  - Reklamy na trybunach i tablica META też są pisane nową czcionką.
- **Układ:** szersza kolumna przycisków (mieści „SKLEP CZĘŚCI” w 2×); księżyc i komunikat
  nie nachodzą na przyciski.

### Poprawka układu przy innych proporcjach ekranu i bezpieczne strefy telefonu (`e4fabad`)

Zgłoszenie: po pauzie panel PAUZA / WZNÓW był częściowo poza prawą krawędzią, pedał GAZ ucięty.
Zrzuty: `docs/zrzut_wyscig_4x3.png`, `docs/zrzut_pauza_4x3.png`, `docs/zrzut_wyscig_20x9.png`,
`docs/zrzut_pauza_20x9.png` (20:9 z wcięciem na kamerę z lewej).

- **Przyczyny:**
  - panel pauzy był ustawiany na środek tylko przy zmianie jego własnego rozmiaru, więc po zmianie
    okna (obrót, inne proporcje) zostawał w starym miejscu i wychodził poza ekran;
  - okno 1440x810 na mniejszym monitorze (np. 1366x768) wystawało poza ekran razem z gazem i pauzą.
- **Skalowanie** (`PixelScaler`): `stretch viewport`, `aspect expand`, skala całkowita jak dotąd;
  skala liczona z bezpiecznego obszaru, widok pokrywa cały ekran. Okno mniejsze niż 480x270
  dostaje skalę ułamkową (cała gra widoczna). Na komputerze okno większe niż monitor zmniejsza się
  przy starcie do największej wielokrotności 480x270 i staje na środku.
- **Bezpieczne strefy:** wcięcia z systemu (`DisplayServer.get_display_safe_area()` na telefonie),
  w przeglądarce z CSS `env(safe-area-inset-*)` (wersja Web ma teraz `viewport-fit=cover`),
  plus 12 px widoku z lewej i prawej na zaokrąglone rogi (tylko z nadmiaru szerokości ponad 480 px,
  więc 16:9 i 4:3 bez zmian). Pedały, łopatki, pasek górny, choinka i przyciski są w bezpiecznym
  obszarze; tła (tor, miasto, deska, przyciemnienia) sięgają krawędzi ekranu.
- **Okna na środku:** pauza, okno potwierdzenia (`ConfirmDialog`) i ekran wyniku są `top_level`
  (na cały ekran, także pod wcięciami), a panele trzyma `CenterContainer` albo `_layout` względem
  własnego rozmiaru, więc są na środku przy każdym rozmiarze okna.
- **Pasek OPONY** przesunięty o 3 px w dół i niższy: nie zasłania już kół auta gracza
  (we wszystkich proporcjach); napis GAZ wyrównany do niego.
- **Sprawdzone zrzutami** wszystkich ekranów (menu, komunikat po wymianie aut, salon z oknem
  potwierdzenia, garaż, sklep, hamownia, start i środek wyścigu, pauza, wynik, wynik z podpowiedzią,
  opcje z oknem resetu) przy 16:9 (1920x1080), 4:3 (1440x1080), 16:10 (1680x1050),
  19,5:9 (2532x1170, wcięcia 141/0/141/63 px) i 20:9 (2400x1080, wcięcie 90 px z lewej).
  Audyt w `tools/screenshots.gd`: 0 elementów poza ekranem lub bezpieczną strefą, 0 nachodzących
  na siebie przycisków. Także: zmiana okna z 20:9 na 4:3 w trakcie wyścigu i pauza po niej,
  monitor 1366x768 (okno 960x540).

### Hosting wersji testowej: Cloudflare Pages i prywatne repozytorium (`9d8c269`, `53f0aba`, w toku)

Repozytorium stanie się prywatne (kupione grafiki w `assets/licensed/`), a GitHub Pages
na darmowym koncie wymaga repozytorium publicznego. Wersja testowa przenosi się na Cloudflare Pages.

**Adres gry: https://rev-garage.pages.dev** (wdrożenie produkcyjne z gałęzi `main`; każde wdrożenie
ma też własny adres `https://<hash>.rev-garage.pages.dev`, widoczny w logu „Link do gry”).

- **Workflow** `.github/workflows/web.yml` (job „Budowanie i publikacja wersji Web”):
  - jak dotąd: Godot 4.7.2 + jednowątkowy szablon Web, import, testy, eksport do `build/web`;
  - kontrola licencji: w publicznym repozytorium build się zatrzymuje, jeśli w `assets/licensed/`
    są pliki inne niż `README.md` i `.gdignore`;
  - kontrola publikacji: w `build/web` mogą być tylko pliki `index.*`;
  - z gałęzi `main`: projekt `rev-garage` na Cloudflare Pages (zakładany przez API Cloudflare,
    jeśli go nie ma; adres gry z pola `subdomain`), potem `wrangler pages deploy` przez
    `cloudflare/wrangler-action@v4` (Node 22 z `actions/setup-node@v7`, Wrangler 4 wymaga Node ≥ 22);
  - link do gry w logu kroku „Link do gry” i w podsumowaniu uruchomienia;
  - **limit 25 MiB na plik** w Cloudflare Pages (pierwsze wdrożenie padło: „Pages only supports
    files up to 25 MiB in size”, `index.wasm` ma ok. 38 MiB). Workflow kopiuje eksport do
    `build/cloudflare` i woła `tools/split_web_build.py`: pliki `.wasm` / `.pck` ponad 24 MiB
    są cięte na `index.0.wasm`, `index.1.wasm`…, oryginał znika, a przed `</head>` trafia
    `window.rgParts = {"index.wasm": [...]}`. Inny za duży plik zatrzymuje build.
    Skrypt w szablonie `web/shell.html` podmienia `window.fetch`: gdy nazwa pliku jest
    w `rgParts`, pobiera części i skleja je w jeden strumień (`application/wasm`, więc działa
    `instantiateStreaming`). Bez `rgParts` (eksport lokalny) fetch działa normalnie.
    Sprawdzone w Chromium: 2 części wasm oraz 126 części wasm + 2 części pck (limit 0,3 MiB),
    a od poprawki dla Safari także w WebKit (`tools/web_layout_test.js` testuje pocięty eksport);
  - sekrety: `CLOUDFLARE_API_TOKEN` (token z jednym uprawnieniem *Account → Cloudflare Pages → Edit*)
    i `CLOUDFLARE_ACCOUNT_ID`. Bez nich krok Cloudflare jest pomijany z ostrzeżeniem.
    Token wpisuje tylko użytkownik, w GitHub Secrets; nigdy nie prosić o niego w czacie.
- **Kolejność przenosin** (ustalona z użytkownikiem):
  1. workflow z Cloudflare (GitHub Pages działa równolegle) — zrobione;
  2. użytkownik zakłada konto Cloudflare, token i sekrety; pierwsze wdrożenie, link do gry
     w README i tutaj — zrobione (pierwsza próba padła na limicie 25 MiB, udane wdrożenie
     z `53f0aba`);
  3. użytkownik potwierdza, że gra działa;
  4. dopiero wtedy: wyłączenie publikacji na GitHub Pages (job `deploy` i strona Pages)
     i informacja, że repozytorium można zmienić na prywatne.
- Ta sesja nie ma dostępu sieciowego do `*.pages.dev`: adres i wynik wdrożenia czyta się
  z logów GitHub Actions (API repozytorium), a działanie gry sprawdza użytkownik.

### Wersja Web na iPhonie i iPadzie: ucięta gra w Safari (`4b5e4b1`)

Zgłoszenie: na iPhonie i iPadzie w Safari (rev-garage.pages.dev) logo u góry i przyciski menu
po prawej były prawie całe poza ekranem.
Zrzuty z emulacji: `docs/zrzut_web_iphone.png`, `docs/zrzut_web_ipad.png`.

- **Przyczyny:**
  - domyślna strona Godota (`canvas_resize_policy=2`) ustawiała canvas jako `position: absolute`
    o rozmiarze `innerWidth × innerHeight`; w Safari to bywa więcej niż widoczny obszar (paski,
    obrót), więc strona mogła się przewinąć albo powiększyć;
  - po obrocie telefonu Godot przyczepiał obraz do ekranu ze starymi liczbami skalowania
    (opis w „Ekran”, `PixelScaler`): z pionu do poziomu gra była pomniejszona z czarną ramką
    albo powiększona i ucięta (WebKit z emulacją iPhone'a odtwarza to: z pionu przy skali 1
    zostawał tylko prawy dolny fragment miasta, bez logo i przycisków). Błąd był też w starej
    wersji; po obrocie zostawał do następnej zmiany rozmiaru okna.
- **Szablon strony `web/shell.html`** (`html/custom_html_shell`, `head_include` pusty, `web/*`
  w `exclude_filter`): canvas `position: fixed` w rozmiarze widocznego obszaru (najmniejsza z miar
  `clientWidth`/`innerWidth`/`visualViewport.width` i `innerHeight`/`100dvh`/`visualViewport.height`,
  przy powiększonej stronie tylko miary układu), położenie z `visualViewport.offset*`; pomiar przy
  `resize`, `orientationchange` (kilka razy w pierwszej sekundzie), zdarzeniach `visualViewport`,
  `pageshow`, `visibilitychange` i co 0,5 s. Strona `position: fixed` bez przewijania, blokada
  gestów powiększania (`gesture*`, `dblclick`, `touchmove`), `maximum-scale=1`; gdy strona jednak
  jest powiększona, ponowne ustawienie znacznika viewport wraca do skali 1. Wcięcia
  `env(safe-area-inset-*)` liczone względem canvasu → `window.rgSafeArea` + `window.rgOnLayout`.
  Plansza obrotu, ekran wczytywania i sklejanie części `index.wasm` przeniesione do szablonu.
- **Godot:** `PixelScaler` czyta wcięcia z `rgSafeArea`, reaguje na `rgOnLayout` (obrót o 180°
  przenosi wcięcie bez zmiany rozmiaru) i na `size_changed` z opóźnieniem. Skalowanie jak dotąd
  (`aspect expand`, skala całkowita z bezpiecznego obszaru); układ i okna na środku bez zmian.
- **Testy** (`tools/web_layout_test.js`, opis w „Zrzuty ekranu i testy”): 9 scenariuszy, po 4–7
  ekranów, wszystkie bez uwag; zrzuty wszystkich ekranów obejrzane. Dla porównania przed poprawką
  test wykrywa czarną ramkę po obrocie na każdym ekranie.

### Czytelne ikony i przyciski na telefonie (`f2f5396`)

Zgłoszenie: ikony (przyciski menu, waluty w górnym pasku, garaż, sklep) i liczby walut były
za małe i słabo widoczne na telefonie. Zrzuty z emulacji `docs/zrzut_ikony_iphone.png`
i `docs/zrzut_ikony_android.png` zastąpiła następna zmiana („Skala interfejsu wg urządzenia”).
Rozmiary w px widoku niżej to stan z `f2f5396` (skala 3 na iPhonie).

- **Ikony od nowa** (`tools/generate_sprites.py`, `BUTTON_ICONS`): 24x24 zamiast 12x12, środek
  do 20x20 w jasnych kolorach (paleta `IC`) i 2-pikselowy ciemny obrys (`icon_finish`).
  Pauza 18x18, strzałki garażu 16x24, ikony części 24x24 (były 16x16, kolory `PMETAL`;
  `METAL` zostaje dla rolek hamowni). Kontrolki deski (12x12) bez zmian (od przebudowy deski
  ich nie ma).
- **Górny pasek** 30 px (`TopBar.HEIGHT`), tytuł i liczby walut czcionką 24 (`TitleLabel`).
  Treść ekranów zaczyna się poniżej (34 px; opcje 38, logo menu 42, przyciski menu 36).
- **Przyciski dotykowe min. 44 pt** (`PixelScaler.touch_min`, px widoku):
  `ceil(44 × dpr / skala)`, gdzie dpr to `devicePixelRatio` przeglądarki z ekranem dotykowym,
  `dpi/160` na Androidzie, `screen_get_scale()` na iOS; na komputerze z myszą 0 (bez zmian).
  `PixelScaler.fit_touch(b)` podnosi `custom_minimum_size` każdego `BaseButton` (sygnał
  `node_added`), przyciski z samą ikoną także na szerokość. Rozmiar ustawiony później w kodzie
  staje się nową bazą. Metadana `no_touch_min` wyłącza to dla przycisku. Na komputerze
  `--touch-dpr=x` udaje ekran dotykowy (iPhone 3, Android ok. 2,625). Najgorszy przypadek to
  iPhone w Safari (skala 3, DPR 3): 44 px widoku.
- **Przewijanie palcem** (`scripts/ui/touch_scroll.gd`, klasa `TouchScroll`): `ScrollContainer`
  Godota nie przewija, gdy ruch zaczyna się na przycisku. `TouchScroll` śledzi dotyk w `_input`
  (strefa martwa 6 px), anuluje wciśnięcie przycisku i ukrywa pasek przewijania.
- **Układ ekranów** pod większe przyciski:
  - sklep: lista części na całą wysokość w `TouchScroll`, szczegóły i przyciski w prawej kolumnie
    (`Side`), wybrana część przewija się do widoku;
  - garaż: SALON i MENU w dolnym rzędzie (`Bottom`), strzałki nad nim, gdy brakuje miejsca;
    próbki lakieru to `TextureButton` 28x28 z ramką wyboru;
  - salon: SPRZEDAJ obok WRÓĆ w dolnym rzędzie; komunikat menu na dole ekranu.
- **Audyt** (`LayoutAudit`) zgłasza przyciski „za mały do dotyku”, gdy `touch_min > 0`; test
  w przeglądarce sprawdza na scenariuszach dotykowych wysokość ≥ 44 px CSS (i szerokość przycisków
  z samą ikoną). Wyniki: najniższy przycisk iPhone 44,0 px CSS, iPad 44,8, iPad Pro 48,
  Chrome 20:9 44,8; zrzuty `tools/screenshots.gd` bez uwag przy 16:9, 4:3, iPhonie
  (2202x1029, wcięcia 177/0/177/63, `--touch-dpr=3`), iPhonie SE (1334x640, dpr 2), Androidzie
  20:9 (2400x1080, wcięcie 90, dpr 2,625), Androidzie 16:9 i iPadzie (2388x1668, dpr 2).


### Przebudowa deski rozdzielczej (`55fa364`)

Zgłoszenie: nowa deska w wyścigu, czytelna na telefonie, we własnym stylu gry.
Zrzuty z emulacji (`docs/zrzut_deska_iphone.png`, `docs/zrzut_deska_android.png`) i z Godota
zastąpiła następna zmiana („Wyścig pod telefon”). Rozmiary i układ niżej to stan z `55fa364`;
aktualne są w „Wyścig pod telefon”.

- **Układ** (`scripts/race/dashboard.gd`): pas `Dashboard.HEIGHT` = 82 px (było 72; `TrackView.DASH_H`
  i `race.tscn` idą za nim), od lewej:
  - SPRZĘGŁO i HAMULEC: pionowe metalowe pedały 36x62 z podpisami nad nimi, w kolumnach
    po `SLOT_W` = 50 px; nad nimi, nad deską, przyciski ▲ BIEG + i ▼ BIEG − (46x44);
  - obrotomierz (64 px) z czerwonym polem, zieloną strefą startu i biegiem w okienku LCD pod osią
    (N na luzie); nad nim listwa 8 diod;
  - prędkościomierz (76 px, największy) na środku ekranu (przesuwa się, gdy brakuje miejsca),
    skala 0–300 km/h albo 0–200 mph, prędkość w okienku LCD z jednostką pod spodem;
  - TURBO (44 px, 0–2 bar), tylko gdy `CarDB.turbo_bar(spec) > 0`;
  - lewarek: kulisa H z góry dla 6, 7 albo 8 biegów (`shifter_6/7/8`; nieparzyste u góry,
    parzyste u dołu, N w środkowym rzędzie); gałka jedzie kanałami (do środkowego rzędu,
    wzdłuż niego, do nowego biegu) w 0,15 s;
  - GAZ (38x62) przy prawej krawędzi.
  - Wciśnięty pedał to wariant `_down`: płyta niżej o 6 px (gaz 8 px), ciemniejsza, z cieniem
    nad płytą. Wciśnięty przycisk biegu: niżej o 2 px, żółta strzałka.
- **Zegary** (`scripts/race/gauge.gd`, `angle_min` / `angle_span`): skala na górnym łuku 180°
  (zero z lewej, maksimum z prawej), więc wskazówka nie zasłania okienka pod osią. Styl gry:
  granatowa tarcza, stalowy pierścień, pomarańczowa wskazówka, okienka w zieleni stopera
  (cyfry Rev Pixel 24, `Dashboard.LCD_COLOR`), jednostki pomarańczowe.
- **Diody** (`Dashboard.led_state`): 3 zielone, 3 żółte, 2 czerwone; dioda i zapala się od
  `shift_rpm − 200 × (8 − i)`, gdzie `shift_rpm` = `CarPhysics.optimal_shift_rpm(bieg)`.
  Od `shift_rpm` wszystkie migają (8 Hz), ale tylko gdy można wrzucić wyższy bieg (nie luz,
  nie ostatni bieg, nie `hold`). Wcześniej było 5 diod.
- **Turbo** (tylko wskaźnik, fizyka bez zmian):
  - w specyfikacji auta `turbo_bar` (maks. doładowanie) i `turbo_spool` [początek, pełne
    doładowanie]; Kessler K140 seryjnie 0,9 bar, 1 000–1 700 obr./min;
  - część Turbo (`PartsDB.apply`): +0,15 bar na poziom (`TURBO_BAR_STEP`); auto bez seryjnego
    turbo zaczyna od 0,25 bar (`TURBO_BAR_BASE`; Hayate EP-R z turbo 1: 0,4 bar, z turbo 5:
    1,0 bar) i dostaje spool `SPOOL_START`–`SPOOL_FULL` (1 800–4 200);
  - `CarDB.boost_target(spec, obroty, gaz)`; deska opóźnia wskazanie (narastanie τ 0,35 s,
    spadek 0,12 s), w trakcie zmiany biegu i odcięcia zapłonu doładowanie spada do 0.
- **Odległość do rywala** (`RaceHud.set_gap`, panel `RivalGap`, czcionka 24): przy prawej
  krawędzi, nad pasem gracza; „124 m ▶” (czerwonawy), gdy rywal jest z przodu, „◀ 124 m”
  (zielony), gdy gracz prowadzi. Widoczna od zielonego światła do mety.
- **Dotyk:** pedały i przyciski to `TouchPad` z obszarem `hit_rect` większym niż obrazek:
  kolumny 50 px na całą wysokość deski (skrajne do krawędzi ekranu i pod wcięcia), przyciski
  biegów 50x53 nad deską, gaz 56 px szerokości od 72 px nad deską (`GAS_REACH`) do dołu ekranu.
  Najmniej 50 px widoku, czyli ≥ 44 pt na każdym telefonie (najgorszy iPhone w Safari: 44 px).
  `RaceInput` bez zmian (nazwy `Dashboard.PAD_NAMES`: clutch, brake, up, down, gas);
  klawiatura i mysz działają jak dotąd.
- **Grafiki** (generator, sekcja „Deska rozdzielcza wyścigu”): tło deski, tarcze, wskazówki,
  osie, diody i listwa, pedały i przyciski (zwykłe i wciśnięte), kulisy i gałka lewarka
  oraz `assets/hud/dash.json` (rozmiary, okienka LCD, osie wskazówek, promienie strefy
  obrotomierza, diody, kulisa), który czytają `Dashboard` i `Gauge`. Usunięte: kontrolki
  (`ind_*`), łopatki (`paddle_*`), `lcd_gear`, `lcd_speed`, `gauges.json`.
- **HUD:** pasek OPONY zaczyna się za przyciskami biegów (`Dashboard.LEFT_W + 8`), napis GAZ
  nad paskiem zniknął (podpis jest nad pedałem). Podpowiedź przed startem:
  „4. Gdy diody nad obrotomierzem migają: BIEG +”.
- **Testy:** `_test_dashboard_touch` (trafienia i obszary ≥ 44x44 wszystkich pedałów
  i przycisków, położenie ▲/▼, zegarów i turbo, krawędzie ekranu, diody, `gear_text`, turbo
  w Hayate EP-R z częścią i bez, gałka lewarka, narastanie i spadek doładowania), turbo
  w `_test_parts`; razem 294 OK. `LayoutAudit` sprawdza obszar dotyku `TouchPad` (oba wymiary
  ≥ `touch_min`). Test w przeglądarkach ma krok „jazda” (opis w „Zrzuty ekranu i testy”).
- **Sprawdzone:** zrzuty `tools/screenshots.gd` bez uwag przy 16:9, 4:3, iPhonie (2202x1029,
  wcięcia 177/0/177/63, dpr 3), iPhonie SE, Androidzie 20:9 (wcięcie 90, dpr 2,625),
  Androidzie 16:9 i iPadzie; test w przeglądarkach: 9 scenariuszy bez uwag.

### Wyścig pod telefon: powiększenie sceny, deska 40% ekranu, instrukcja (`5d1e6ef`)

Zgłoszenie: na telefonie (poziomo) wyścig był za mały (zegary, pedały i auta malutkie, deska
z pustymi miejscami). Zrzuty z emulacji (test w przeglądarkach): przed startem i w trakcie jazdy
`docs/zrzut_telefon_iphone_start.png`, `docs/zrzut_telefon_iphone_jazda.png` (iPhone 15, WebKit),
`docs/zrzut_telefon_android_start.png`, `docs/zrzut_telefon_android_jazda.png` (20:9, Chromium);
z Godota `docs/zrzut_wyscig_start.png`, `docs/zrzut_wyscig.png`, `docs/zrzut_wyscig_instrukcja.png`,
`_4x3`, `_20x9`, pauza i wynik.

- **Powiększenie sceny** (`PixelScaler.zoom`, `set_zoom_wanted()`; prosi o nie tylko wyścig):
  scena wyścigu leży w węźle `Stage` (`race.tscn`: `Stage` → `TrackView`, `Dashboard`, `Hud`)
  powiększonym `zoom` razy (całkowicie). Skala widoku s i powiększenie z dają razem największy
  iloczyn s·z, przy którym bezpieczny obszar sceny ma co najmniej `ZOOM_MIN_SIZE` (280x135)
  na telefonie albo `ZOOM_MIN_LARGE` (300x180) na komputerze i tablecie; skala widoku spada
  najwyżej do ⌈2/3⌉ zwykłej (pauza i wynik nie robią się o połowę mniejsze).
  - Telefon (`PixelScaler.is_phone`): ekran dotykowy, którego krótszy bok bezpiecznego obszaru
    ma mniej niż `PHONE_MAX_PT` = 560 pt (ok. 9 cm). Dzięki temu skala zależy od fizycznego
    rozmiaru ekranu: na telefonie deska ma ok. 40% wysokości, na komputerze i tablecie ok. 30%.
  - Przykłady (scena w px): Android 20:9 2400x1080 → s 4, z 2, 300x135; iPhone 15 w Safari
    (734x343 pt) → s 3, z 2, 367x172; iPhone SE → s 2, z 2, 334x160; telefon 16:9 i komputer
    1920x1080 → s 3, z 2, 320x180; komputer 1440x810 → s 2, z 2, 360x203; 1440x1080 → 360x270;
    iPad Pro 11 → s 3, z 2, 398x278; okno 1024x768 albo 960x540 → bez powiększenia.
  - Wcięcia w px sceny: `ceil((PixelScaler.insets + nadmiar) / z)`, gdzie nadmiar to ułamek piksela,
    o który zaokrąglona w górę scena wystaje poza ekran (np. widok 667 px przy z = 2;
    `race.gd` `_apply_layout`).
  - Pauza (`top_level`) i ekran wyniku (dziecko korzenia wyścigu) nie są powiększone.
  - Przyciski w powiększonej scenie (pauza, „?”, OK w instrukcji) mają metadaną `no_touch_min`
    i rozmiar max(20, `touch_min` / z) px sceny; `LayoutAudit` i `RaceInput` liczą w globalnych
    transformacjach, więc obszary dotyku pedałów działają przy każdym powiększeniu.
- **Ekran dotykowy na komputerze:** `_touch_dpr()` daje 0 poza przeglądarką, Androidem i iOS.
  Godot na komputerze zgłasza ekran dotykowy, bo mysz udaje dotyk (`emulate_touch_from_mouse`);
  wcześniej komputer miał `touch_min` ok. 11 px, a testy bez okna 330 px.
  `PixelScaler.is_touch_device()` = telefon albo tablet (także udawany `--touch-dpr`).
- **Rozmiary fizyczne:** 1 px sceny to ok. 0,33 mm na iPhonie 15 (6 px urządzenia) i ok. 0,48 mm
  na Androidzie 20:9 (8 px urządzenia). Auta (te same sprite'y 96x32) i napisy są 2× większe niż
  przed zmianą. Kolumny pedałów 48 px (iPhone ok. 1,6 cm, Android ok. 2,3 cm), obrazki pedałów
  40x40. Zegary są fizycznie ok. 1,5× większe (prędkościomierz 58 px zamiast 76 px widoku,
  obrotomierz 48 zamiast 64): więcej nie mieści się przy desce 40% wysokości i pedałach ≥ 1,5 cm.
- **Tor** (`track_view.gd`, generator): nawierzchnia `ROAD_H` = 60 (ściana 0–5, pas daleki z ziemią
  `FAR_GROUND` = 28, linia środkowa, pas bliski z ziemią `NEAR_GROUND` = 54, krawężnik);
  trybuny `STANDS_H` = 106 (dach, 8 rzędów widzów, bandy reklamowe, barierka) leżą nad nią
  od dołu, więc na telefonie widać tylko barierkę i bandy, a rzędy widzów na wysokich ekranach
  (4:3, tablet); miasto i niebo nad trybunami. Linie startu i mety 48 px, tablica META 36x15,
  tablice 100/200/300 m 33x13, choinka 22x56.
  - Kamera: środek auta gracza w `TrackView.anchor_x` = max(0,3 szerokości, wcięcie + `LEFT_W` + 56),
    czyli tuż za przyciskami biegów (na telefonie ok. środka ekranu).
  - Choinka za linią startu (`car_x + 56`), słupek na dalszym pasie; na niskim ekranie tuż pod
    paskiem górnym.
- **Deska** (`dashboard.gd`, `Dashboard.HEIGHT` = 54 px sceny, na całą szerokość bezpiecznego
  obszaru; wolne miejsce rozkłada się po równo między grupy, między zegarami najwyżej 6 px):
  - lewa strona (lewy kciuk): SPRZĘGŁO i HAMULEC w kolumnach `PEDAL_COL` = 48 (`LEFT_W` = 96),
    nad deską ▲ BIEG + i ▼ BIEG − (44x28, obszar dotyku na całą kolumnę, 34 px wysokości);
  - środek: obrotomierz 48x46 i prędkościomierz 58x52 w kształcie „D” (płaski dół, okienko LCD
    do dolnej krawędzi; `Gauge.center`), nad obrotomierzem listwa 8 diod 5x5;
  - prawa strona (prawy kciuk): TURBO jako pasek 9 segmentów (30x8, 0–2 bar, tylko auta z turbo)
    nad lewarkiem (kulisa 6/7/8 biegów, wysokość 32, gałka 6), pedał GAZ 40x40 przy prawej
    krawędzi (obszar dotyku `GAS_W` = 42 + połowa odstępu, `GAS_REACH` = 30 px nad deskę, do
    krawędzi ekranu).
  - Podpisy pedałów, TURBO i liczby na skalach: Rev Pixel 12 (na telefonie 2×); cyfry w okienkach
    zegarów Rev Pixel 24 w przycinającym pudełku okienka.
  - Usunięte grafiki: `turbo.png`, `needle_turbo.png`, `gauge_hub_small.png`; nowe `turbo_off/on.png`,
    `temp_under.png`, ikona `icon_help.png` (18x18).
- **Nakładka** (`race_hud.gd`, wszystko w px sceny):
  - pasek górny `TOP_H` = 20: paski postępu, TY i rywal (Rev Pixel 12), stoper LCD, „?” i pauza;
  - pasek OPONY w jednym wierszu (napis, pasek, stan) pod paskiem górnym, widoczny do startu
    (`set_temp_visible(false)` przy puszczeniu sprzęgła);
  - duży komunikat (Rev Pixel 24) pod paskiem górnym, mniejszy pod nim (przed startem pod paskiem
    OPONY); oba po lewej stronie choinki, gdy ją widać, a mniejszy omija przyciski biegów
    i odległość do rywala, gdy leży na ich wysokości (niski ekran).
- **Instrukcja** (okno `Help` w nakładce, w powiększonej scenie): „INSTRUKCJA”, 5 kroków
  (`race.gd` `help_steps()`, każdy w jednym wierszu na Androidzie 20:9), na komputerze bez ekranu
  dotykowego także klawiatura i mysz (`help_controls()`; znika, gdy okno się nie mieści), przycisk OK.
  - Otwiera się sama przed pierwszym wyścigiem (`progress.races == 0`); później tylko przyciskiem
    „?” w pasku górnym. „?” jest widoczny w fazie PREP i znika przy podjeździe do startu.
  - Gdy okno jest otwarte, sterowanie jest wyłączone; po OK stan sprzęgła czyta się od nowa
    (trzymane sprzęgło nie uruchamia od razu podjazdu).
  - Od „Podpowiedzi przed startem” zamknięcie okna włącza też podpowiedzi krok po kroku
    do końca wyścigu, a stare podpisy pod paskiem OPONY zniknęły.
- **Testy:** `_test_dashboard_touch` dla nowych wymiarów (obszary ≥ 30 px sceny, pedały ≥ 42 px
  obszaru i obrazki 40 px, diody nad obrotomierzem, kolejność i granice przy szerokości 480 i 282
  z turbo), nowy `_test_race_help` (bez instrukcji po pierwszym wyścigu, „?” otwiera i zamyka,
  okno mieści się w nakładce, „?” znika po podjeździe); razem 311 OK. Test w przeglądarkach:
  okno instrukcji i OK przed burnoutem, zrzut `start` w trakcie odliczania; hak podaje `zoom`
  i `race.help`. `tools/screenshots.gd` ma tryb `help` (`zrzut_wyscig_instrukcja.png`).
- **Sprawdzone:** zrzuty `tools/screenshots.gd` (race, help, pause) bez uwag przy 16:9, 4:3,
  iPhonie 15, iPhonie SE, Androidzie 20:9, Androidzie 16:9 i iPadzie; test w przeglądarkach:
  9 scenariuszy bez uwag.

### Skala interfejsu wg urządzenia i układ kompaktowy (`3e9f255`)

Zgłoszenie: po zmianie wyścigu menu i inne ekrany były na telefonie i iPadzie za małe, z dużą
pustą przestrzenią. Skala interfejsu zależy teraz od fizycznego rozmiaru ekranu, a ekrany
mniejsze niż 480x270 px mają własny układ. Zrzuty z Godota (emulacja iPhone'a 15 w Safari,
880x410, i iPada Pro 11, 796x556): `docs/zrzut_menu_iphone.png`, `zrzut_garaz_wybor_iphone.png`,
`zrzut_salon_iphone.png`, `zrzut_sklep_iphone.png`, `zrzut_hamownia_iphone.png`,
`zrzut_wynik_podpowiedz_iphone.png`, `zrzut_opcje_iphone.png`, `zrzut_menu_ipad.png`,
`zrzut_garaz_wybor_ipad.png`. `zrzut_wynik.png` i `zrzut_wynik_podpowiedz.png` mają teraz
960x540 (skala zwykłych ekranów).

- **Profile skali** (`PixelScaler`): skala to największa liczba całkowita, przy której bezpieczny
  obszar ma co najmniej najmniejszy obszar profilu (`_fit_scale`):

  | Profil | Najmniejszy obszar | Przykłady (skala, widok) |
  |---|---|---|
  | komputer (`BASE_SIZE`) | 480x270 | 1920x1080 → 4, 480x270; 1440x1080 → 3, 480x360 (bez zmian) |
  | telefon (`UI_MIN_PHONE`, `is_phone`) | 360x190 | iPhone 15 Safari → 5, 440x205 (bezpieczny 368x192); Android 20:9 → 5, 480x216; iPhone SE → 3, 444x213; telefon 16:9 → 5, 384x216 |
  | tablet (`UI_MIN_TABLET`) | 360x240 | iPad Pro 11 → 6, 398x278; iPad (gen 11) → 6, 393x273 |

  Powiększenie wyścigu (`zoom`) bez zmian. Pauza ma `overlay_zoom` = stosunek zwykłej skali do skali
  wyścigu, na telefonie zaokrąglony w górę (Android 20:9: 2, przyciski jak na innych ekranach),
  gdzie indziej do najbliższej liczby. Ekran wyniku zwalnia powiększenie
  (`set_zoom_wanted(false)` w `race.gd` przed wynikiem), więc ma skalę zwykłych ekranów; JESZCZE RAZ
  przeładowuje scenę i powiększenie wraca. Na komputerze wynik jest przez to większy niż wcześniej
  (skala 4 zamiast skali wyścigu 3).
- **Telefon albo tablet w przeglądarce:** `_touch_dpr` pyta o `matchMedia('(pointer: coarse)')`.
  `DisplayServer.is_touchscreen_available()` w przeglądarce na komputerze też zwraca true
  (`emulate_touch_from_mouse`), więc Chrome na komputerze dostawał profil tabletu (1280x720 →
  skala 3, widok 426x240, przyciski 15 px). Teraz: komputer z myszą → profil komputera
  (1280x720 → skala 2, 640x360), WebKit z emulacją iPhone'a/iPada i Chromium z dotykiem →
  telefon albo tablet.
- **Układ kompaktowy** (`scripts/ui/compact_layout.gd`, klasa `CompactLayout`, funkcje statyczne):
  ekran przechodzi na niego, gdy bezpieczny obszar korzenia jest mniejszy niż 480x270
  (`is_compact`), a wraca do układu ze sceny, gdy znów się mieści (komputer bez zmian).
  - `keep` / `restore` zapamiętują i przywracają kotwice, odsunięcia, widoczność i minimalny
    rozmiar węzła ze sceny; `move` / `move_back` przenoszą węzeł do innego rodzica i z powrotem;
    `place` ustawia prostokąt; `show_if`, `tight`, `set_min_height`, `min_width`, `wrap_width`
    (etykieta z zawijaniem: szerokość ustawiona przed pomiarem), `own_min_size` (minimalny rozmiar
    ze sceny bez minimum dotykowego: po obrocie z pionu `keep` nie zapamiętuje 66 px jako rozmiaru
    ze sceny);
  - `fill_column(kolumna, przyciski, wysokość)`: przyciski na całą wysokość, 26–44 px (nie mniej
    niż `touch_min` i minimum przycisku), odstęp 3, 2 albo 1 px;
  - `fit_optional(elementy, wysokość, …)`: chowa elementy opcjonalne od końca listy, aż reszta
    się zmieści (element może być tablicą węzłów pokazywanych razem).
  - **Kolejność:** najpierw dopasuj treść (teksty, widoczność, wysokości), na końcu `place` paneli.
    Control nie zmniejsza się do mniejszego minimum, jeśli było już takie przy ustawieniu odsunięć.
  - Usuwane dzieci najpierw `remove_child`, potem `queue_free`: węzeł czekający na usunięcie
    dalej liczy się do minimalnego rozmiaru kontenera.
- **Ekrany w układzie kompaktowym** (kolumna przycisków po prawej na całą wysokość pod paskiem
  górnym, `fill_column`):
  - menu: logo ok. 2× większe (Jersey w skali 2, podtytuł 24), auto w skali 2 (`car_scale`,
    `CityBackground.car_center_x`, `moon_position`, `relayout`), przyciski z czcionką 24
    i ikonami 24, „CZĘŚCI” zamiast „SKLEP CZĘŚCI”; pasek walut jak na innych ekranach (30 px,
    czcionka 24, w skali 5 fizycznie ok. 1,7× większy niż na komputerze);
  - garaż: kolumna trybów i przycisków, karta auta z opisami w kolejności ważności (reszta
    ucięta wielokropkiem albo schowana), strzałki i licznik aut;
  - salon: lista aut i przyciski w kolumnie, karta auta jak w garażu;
  - sklep części: lista na ok. 44% szerokości (bez cen w wierszach, poziom „2/5”), pod nią
    HAMOWNIA; po prawej nazwa, efekt (pełny „Poziom n: …” albo krótki `PartsDB.effect_text`),
    tabela tylko zmienionych wartości + 1/4 mili, polecenie i opis, gdy się mieszczą (bez wykresu
    i ikony), KUP i WRÓĆ;
  - hamownia: auto na rolkach po lewej (wentylator, gdy się mieści; niższa podłoga na telefonie),
    wykres pod spodem (tytuł schowany, nagłówek i legenda „ciągła: teraz, kreski: wcześniej”, gdy
    się mieszczą; podpisy osi tylko 0 i maks., gdy podziałka < 9 px), po prawej wyniki
    (najważniejsze wiersze `COMPACT_ROWS`) i kolumna JESZCZE RAZ / WRÓĆ; status „Pomiar: n obr./min”,
    gdy odczyt nad wykresem jest schowany;
  - opcje: przełączniki w 2 albo 4 kolumnach (warianty od największych), RESET POSTĘPU i WRÓĆ
    w dolnym rzędzie, podsumowanie postępu, gdy się mieści, wersja schowana;
  - wynik: PODWÓJ NAGRODĘ w rzędzie przycisków na dole (tekst „PODWÓJ (REKLAMA)” albo „PODWÓJ”,
    gdy dłuższy się nie mieści), wiersze czasów i nagród chowane od najmniej ważnych
    (podpowiedź zostaje najdłużej), panel na całą szerokość;
  - pauza: większa przez `overlay_zoom` (wyżej). `TopBar` skraca tytuł, gdy brakuje miejsca.
- **Testy** (`_test_compact_layouts`; razem 341 OK): `_fit_scale` dla wszystkich profili
  (iPhone 5, Android 5, SE 3, iPad 6, komputer 4 i 3, 400x200 → 0), `is_compact`; menu, garaż,
  salon, sklep, hamownia i opcje w rozmiarach 368x192, 360x190 i 480x270 bez uwag `LayoutAudit`;
  wynik po przegranej w 368x192 i 480x270 (PODWÓJ w rzędzie przycisków tylko w kompaktowym).
  `CompactLayout` i `LayoutAudit` używają autoloadów, więc testy ładują je przez `load()`.
- **Sprawdzone:** `tools/screenshots.gd all` bez uwag przy 16:9, 4:3, iPhonie 15, iPhonie SE,
  Androidzie 20:9, Androidzie 16:9 i iPadzie; komputer 16:9 bez zmian względem poprzednich zrzutów
  (poza wynikiem, wyżej); test w przeglądarkach: 9 scenariuszy bez uwag (iPhone 15: skala 5,
  najniższy przycisk 50 px CSS; Chrome 1280x720: profil komputera).

### Podpowiedzi przed startem (`909855f`)

Zgłoszenie: podpowiedzi przed startem mają iść po kolei według tego, co gracz już zrobił, duże,
w jednym stałym miejscu nad torem; pedały, o których mowa, pulsują obwódką; po kilku wyścigach
tylko po „?”. Zrzuty (`tools/screenshots.gd`, tryby `hints` i `cold`):
`docs/zrzut_podpowiedz_{1,2,3,4,goraco,zimne}_iphone.png`, `zrzut_podpowiedz_{1,2}_ipad.png`,
`zrzut_podpowiedz_{1,2}_20x9.png`; zmienione `docs/zrzut_wyscig_start.png` (bez starych
podpisów pod paskiem OPONY) i `zrzut_wyscig_instrukcja.png` (panel podpowiedzi za oknem).

- **Kolejność** (`race.gd`, `current_hint()`, teksty w `HINTS`, wołane co klatkę w `_process`):

  | Stan | Podpowiedź (klucz) | Pulsuje |
  |---|---|---|
  | PREP, opony < `TEMP_OPT_MIN` | „Najpierw rozgrzej opony: trzymaj GAZ + HAMULEC (burnout)” (`heat`) | GAZ, HAMULEC |
  | PREP, opony ≥ `TEMP_OPT_MIN` (także w trakcie podjazdu, STAGING) | „Opony gotowe! Trzymaj SPRZĘGŁO: podjazd do startu” (`ready`) | SPRZĘGŁO |
  | PREP, opony > `TEMP_OPT_MAX` i wciśnięty gaz | „Za gorące! Puść gaz” (`hot`, czerwona ramka) | — |
  | podjazd na oponach < `TEMP_OPT_MIN`, przez `COLD_WARN_TIME` = 2 s | „Zimne opony = gorszy start” (`cold`, niebieska ramka) | — |
  | STAGED, COUNTDOWN, RACING przed puszczeniem sprzęgła | „Trzymaj obroty w zielonym polu i puść SPRZĘGŁO na zielonym świetle” (`line`) | — |
  | po starcie do pierwszej zmiany biegu (`_first_shift_done` w `_on_shift_up`) | „Zmieniaj bieg (BIEG +), gdy migają diody” (`shift`) | BIEG +, tylko gdy migają diody (`_shift_leds_blinking()`) |

  Puszczony gaz przy przegrzanych oponach wraca do `ready`. Podjazd na zimnych oponach jest
  dozwolony (stan zapamiętuje `_begin_staging`).
- **Kiedy:** same w pierwszych `HINT_RACES` = 3 wyścigach (`progress.races` < 3, `hints_on`);
  później tylko po „?”: instrukcja jak dotąd, a zamknięcie jej (`_close_help`) włącza podpowiedzi
  do końca tego wyścigu. Okno instrukcji przed pierwszym wyścigiem zostaje. Usunięte stare
  podpisy pod paskiem OPONY („Gaz + hamulec: burnout…”, „Puść SPRZĘGŁO na ZIELONYM!”); zostały
  komunikaty zwrotne (TRZYMAJ SPRZĘGŁO, PUŚĆ SPRZĘGŁO!, reakcja, FALSTART, uślizg…).
- **Panel** (`race_hud.gd`, `set_hint(tekst, rodzaj, opony)`, `hint_shown()`): `PanelContainer`
  „Hint” zawsze w (2, `TOP_H` + 1), ciemne tło z ramką w kolorze rodzaju (`HINT_COLORS`).
  - Tekst to `RichTextLabel` z BBCode: w `HINTS` `*…*` = żółty (pedały i przyciski), `~…~` =
    zielony, `^` = spacja bez łamania, `|` = preferowany podział wiersza (`HINT_MARKS`,
    `hint_bbcode`, `wrap_hint`: cały wiersz → podział w „|” → zawijanie słowami).
  - Czcionka 24, gdy tekst mieści się w najwyżej 2 wierszach i w `hint_max_height()` (do górnej
    krawędzi toru, co najmniej 28 px, nigdy na przyciskach biegów), inaczej 12 (odstęp wierszy
    1 px albo 0 na niskim ekranie). iPad i 4:3: 24; iPhone, Android 20:9, komputer 16:9: zwykle 12.
  - W fazie PREP panel ma blok OPONY (napis, pasek, znaczniki pola 80x24) obok tekstu albo nad
    nim (gdy dzięki temu mieści się czcionka 24); osobny wiersz OPONY jest wtedy schowany
    (`set_temp_visible` zapamiętuje życzenie, `_update_temp_row`).
  - Szerokość do prawej krawędzi, a gdy panel sięgałby choinki (sprawdzane po wysokości panelu),
    do choinki. Duży i mały komunikat leżą pod panelem (`_layout_texts_below_hint`; duży czcionką
    12, gdy 24 sięgałaby przycisków biegów, i wtedy za przyciskami).
  - `_fit_hint_box()`: po dopasowaniu wnętrze panelu (`BoxContainer`) dostaje rozmiar panelu
    i jest układane od razu (`NOTIFICATION_SORT_CHILDREN`) oraz drugi raz pod koniec klatki.
    Bez tego próby czcionki 24 zostawiały wnętrze wyższe od panelu i tekst rysował się pod ramką
    (komputer 16:9, krok 4).
- **Pulsujące obwódki** (`touch_pad.gd`): `TouchPad.glow` włącza węzeł „Glow”, który rysuje
  żółte ramki (1 px na płycie, 1 px wokół i półprzezroczysta zewnętrzna) wokół `plate_rect`;
  jasność `TouchPad.glow_alpha(t)` = 0,3–0,9 z częstotliwością `GLOW_HZ` = 1,2. Płyta pedału
  (`plate` w `assets/hud/dash.json`, z generatora) bez ramienia; przyciski biegów: cały obrazek.
  `Dashboard.set_glow(nazwy)` / `glowing()`.
- **Testy** (`_test_race_hints`; razem 374 OK): kolejność kroków i obwódki (zimne, gotowe,
  za gorące z gazem i bez, podjazd na zimnych, linia, start, BIEG + przy migających diodach,
  znikanie po zmianie biegu), brak podpowiedzi od 3. wyścigu i włączenie po „?”; panel przy
  282x135, 307x172, 334x160, 320x180, 360x270 i 398x278 dla każdej podpowiedzi z choinką i bez:
  w nakładce pod paskiem górnym, nie wyższy niż `hint_max_height()`, nie na przyciskach biegów
  ani choince, tekst w ramce (od razu i po klatce), tekst jak w `HINTS`; 398x278 tylko czcionką 24.
- **Sprawdzone:** `tools/screenshots.gd all` bez uwag przy 16:9, 4:3, iPhonie 15, iPhonie SE,
  Androidzie 20:9, Androidzie 16:9 i iPadzie (zrzuty wszystkich kroków obejrzane); test
  w przeglądarkach: 9 scenariuszy bez uwag.

### Eksport iOS na własnego iPhone'a (darmowe Apple ID) (`265f619`, poprawka `c1ff48f`)

Zgłoszenie: eksport iOS do testów na iPhonie użytkownika, bez App Store, z darmowym Apple ID
(Personal Team); poziomo; ikona; instrukcja krok po kroku dla Maca. Instrukcja jest w README
(„Instalacja na iPhonie”).

Kroki dla użytkownika:
- Xcode i Apple ID (Personal Team);
- Team ID z certyfikatu Apple Development (Dostęp do pęku kluczy → Jednostka organizacyjna);
- Godot 4.7.2 i szablony eksportu, projekt przez GitHub Desktop;
- eksport projektu Xcode bez debugowania;
- Tryb dewelopera na iPhonie;
- w Xcode „Automatically manage signing” i Team = Personal Team, ▶ przez kabel,
  potem zaufanie certyfikatowi na iPhonie;
- odnowienie po 7 dniach: ▶ w Xcode bez nowego eksportu (zapis zostaje, nie usuwać aplikacji).

- **Preset `iOS`** (`export_presets.cfg`, `[preset.1]`; opcje z kodu eksportera Godota 4.7.2,
  `editor/export/editor_export_platform_apple_embedded.cpp` i `platform/ios/export/export_plugin.cpp`):

  | Opcja | Wartość |
  |---|---|
  | `application/export_project_only` | `true`: Godot tworzy projekt Xcode, a podpisuje i instaluje Xcode (pewniejsze z Personal Team niż budowanie .ipa przez Godota) |
  | ścieżka | `build/ios/RevGarage.ipa` → `build/ios/RevGarage.xcodeproj`, `build/ios/RevGarage/`, `RevGarage.pck` |
  | `export_method_debug` / `_release` | `1` (Development) |
  | `code_sign_identity_release` | `Apple Development` (domyślnie Godot wpisuje „Apple Distribution”, której darmowe konto nie ma; ▶ w Xcode po eksporcie bez debugowania buduje konfigurację Release, więc Xcode zgłaszał konflikt podpisu) |
  | `bundle_identifier` | `com.revgarage.game`; gdy zajęty, użytkownik dopisuje własną końcówkę |
  | `targeted_device_family` | `2` (iPhone i iPad) |
  | `min_ios_version` | `15.0` |
  | `app_store_team_id` | pusty w repozytorium, wpisuje go użytkownik |

  - Bez Team ID Godot przerywa eksport („App Store Team ID not specified”). Podpis: Godot wpisuje
    styl „Automatic” i `DEVELOPMENT_TEAM` = Team ID, więc po eksporcie z wpisanym Team ID
    w Xcode wystarczy ▶.
  - Orientację bierze eksport z ustawienia projektu `display/window/handheld/orientation` = 4
    (poziomo w obie strony: `UIInterfaceOrientationLandscapeLeft` i `Right`); bez zmian.
  - `display/window/ios/*` domyślne: pasek „home” ukryty, gesty przy krawędziach wymagają
    dwóch ruchów (nie wyrzucają z gry przy pedałach).
- **Ikona** (`gen_app_icon` w generatorze; rysunek w `app_icon_art(s)`, układ skalowany
  z rozmiaru siatki):
  - `icon.png` i `assets/ui/app_icon_48.png` bez zmian (siatka 48);
  - iOS bez przezroczystości (rogi zaokrągla system): `platform/ios/app_icon_1024.png` (siatka
    64 × 16; z niej Godot zmniejsza pozostałe rozmiary metodą Lanczos) oraz ostre ikony ekranu
    głównego iPhone'a `app_icon_180.png` / `app_icon_120.png` (siatka 60 × 3 i × 2: `icons/iphone_180x180`,
    `icons/iphone_120x120`, `icons/spotlight_120x120`).
  - `platform/` ma `.gdignore`: Godot tych plików nie importuje i nie pakuje do gry
    (eksport czyta je z dysku).
- **`build/`** ma teraz `.gdignore` (Godot nie importuje wyników eksportu, także `build/web`),
  a `build/ios/.gitkeep` daje gotowy folder eksportu w świeżym klonie. `.gitignore`: `build/*`
  z wyjątkami tych dwóch plików.
- **Wcięcia w aplikacji na telefonie** (`PixelScaler`, `OS.has_feature("mobile")` poza przeglądarką):
  wcięcia sprawdzane co 0,5 s (`_check_insets`). Obrót o 180° przenosi wcięcie na drugą stronę
  bez zmiany rozmiaru okna, a system nie zgłasza wtedy `size_changed`. Na iPhonie wcięcia
  w poziomie są symetryczne, to zabezpieczenie głównie dla Androida.
- **Sprawdzone tutaj** (szablon `ios.zip` pobrany z paczki szablonów 4.7.2 zapytaniami HTTP Range,
  tylko ten plik; tymczasowy Team ID tylko na czas próby):
  - `godot --headless --export-release "iOS" build/ios/RevGarage.ipa` tworzy projekt Xcode
    („Project Files Only”); ostrzeżenia „.ipa can only be built on macOS” i „boot_splash/fullsize”
    są nieszkodliwe;
  - `Info.plist`: orientacje `LandscapeLeft` i `LandscapeRight` (iPhone i iPad), pełny ekran,
    ukryty pasek stanu;
  - `project.pbxproj`: `DEVELOPMENT_TEAM` = Team ID, `CODE_SIGN_STYLE` Automatic,
    `CODE_SIGN_IDENTITY` „Apple Development” w obu konfiguracjach, `com.revgarage.game`, iOS 15.0,
    rodzina urządzeń 1,2; schemat uruchamia konfigurację Release (eksport bez debugowania);
  - ikony: `Icon-1024`, `Icon-180`, `Icon-120` to pliki z `platform/ios/`, pozostałe zmniejszone,
    wszystkie bez kanału alfa; uprawnienia (entitlements) puste, więc pasują do Personal Team;
  - foldery `libgodot_camera.visionos.*` w wyniku to nieużywane resztki szablonu (projekt się do nich
    nie odwołuje);
  - eksport Web bez zmian (ikony iOS nie trafiają do `index.pck`); testy 374 OK;
  - budowania i instalacji w Xcode nie da się sprawdzić bez Maca: robi to użytkownik.

### Logowanie i zapis w chmurze (`e01201f`)

Zgłoszenie: opcjonalne logowanie i zapis w chmurze przez Firebase (Authentication + Firestore).
Gra działa bez konta (gość, zapis lokalny jak dotąd). Na start tylko Google, z miejscem na
Facebook i Apple bez przerabiania zapisu. Ma działać w wersji Web, a później na Androidzie i iOS.
Do tego: „Wyloguj”, „Usuń konto i dane”, strona z instrukcją usunięcia konta (wymóg Google Play)
i polityka prywatności. Zrzuty z Godota: `docs/zrzut_opcje_konto.png`, `zrzut_konto_gosc.png`,
`zrzut_konto_zalogowany.png`, `zrzut_konto_usun.png`, `zrzut_konto_wybor.png`,
`zrzut_konto_propozycja.png` (i `_iphone`); `zrzut_opcje*.png` przegenerowane. Z przeglądarki:
`docs/zrzut_web_konto_iphone.png` (WebKit, emulacja iPhone'a 15, po zalogowaniu na emulatorze),
`docs/zrzut_strona_usun_konto.png`. Kroki w konsoli Firebase i test na iPhonie: README,
„Logowanie i zapis w chmurze (Firebase)”.

- **Architektura** (wspólny rdzeń, osobno tylko wybór konta):
  - `scripts/autoload/cloud_save.gd` (autoload **CloudSave**, po PixelScaler) rozmawia z Firebase
    przez REST (`HTTPRequest`): odświeżanie tokenu `securetoken.googleapis.com/v1/token`,
    `identitytoolkit.googleapis.com/v1/accounts:signInWithIdp` / `accounts:delete` /
    `accounts:lookup`, Firestore `…/documents/saves/{uid}` (GET, DELETE) i zapis przez
    `…/documents:commit`. Ten sam kod będzie działał na Androidzie i iOS.
  - Wybór konta: w wersji Web Firebase JS SDK 13.5.0 z `www.gstatic.com` w `web/shell.html`
    (most `window.rgAuth`, niżej); na Androidzie i iOS później wtyczka z systemowym logowaniem,
    która poda token do `CloudSave.sign_in_with_idp("id_token=…&providerId=google.com")`.
    Poza przeglądarką bez wtyczki `providers()` jest puste, a okno konta mówi, że logowanie będzie
    w aplikacji później.
  - Dostawcy: `CloudSave.PROVIDERS` (`google` → `google.com`, „Google”); nowy dostawca to wpis tu,
    w `providerFor()` w `web/shell.html` i przycisk (`CloudLoginButton.provider`). Zapis jest
    przypisany do uid konta Firebase, nie do dostawcy.
  - `scripts/cloud/cloud_sync.gd` (klasa `CloudSync`, statyczna, bez autoloadów poza `CarDB`, więc
    testy używają jej wprost): odcisk zapisu (`canonical`, `payload_hash` = SHA-256 kanonicznego
    JSON-u), `decide`, `summary` / `summary_lines`, `to_document` / `from_document`, `commit_body` /
    `commit_update_time`, `parse_config` / `config_ready`, `jwt_claims`, `error_code`,
    `is_session_dead`, `format_time`.
  - Konfiguracja: `config/firebase.json` (apiKey, authDomain, projectId, appId; pusty = logowanie
    wyłączone, okno konta mówi „nie jest jeszcze skonfigurowane”). To dane publiczne (są w każdej
    grze); dostęp pilnują reguły i lista domen. Pole `emulator` (`{"auth", "firestore"}`, adresy)
    tylko do testów lokalnych; workflow go nie przepuszcza na `main`.
- **Zapis w chmurze:** jeden dokument `saves/{uid}` z polami `CloudSync.DOC_FIELDS`: `data` (tekst
  JSON postępu = `GameState.cloud_payload()`, czyli `GameState.data` bez `settings`), `hash`,
  `save_version`, `game_version`, `platform`; czas zapisu to `updateTime` z Firestore.
  - **Warunek wersji:** zapis przez `documents:commit` z `currentDocument` = `{"updateTime": ostatnio
    widziana}` albo `{"exists": false}`. Emulator Firestore pomija warunek podany w adresie
    (`?currentDocument.updateTime=`; zawsze „required base version (0)”), dlatego warunek jest
    w treści zapytania. Odrzucenie (400 FAILED_PRECONDITION, 409, 404) → porównanie z chmurą;
    po `MAX_CONFLICTS` = 3 odrzuceniach z rzędu przerwa `RETRY_DELAY` (30 s) zamiast pętli zapytań.
  - **Decyzja** `CloudSync.decide(lokalny, chmura, zsynchronizowany, lokalny_świeży, chmura_świeża)`:
    brak w chmurze → wyślij; równe → nic; lokalny = ostatnio zsynchronizowany → pobierz; chmura =
    ostatnio zsynchronizowany → wyślij; świeża gra na urządzeniu → pobierz; świeża w chmurze → wyślij;
    inaczej okno wyboru (`SaveChoiceDialog`).
  - **Kiedy:** sygnał `GameState.saved` (każdy zapis gry; zmiana samych ustawień nie wysyła, bo odcisk
    się nie zmienia) → wysłanie po `upload_delay` (2 s); pauza, wyjście z gry i utrata fokusu →
    od razu; w przeglądarce przy chowaniu karty strona wysyła przygotowany zapis sama (`fetch` z
    `keepalive`, `rgAuth.setPending`), a gra po powrocie przyjmuje wynik (`flushed`). Po powrocie
    do gry po ponad `RECHECK_AFTER` (60 s) gra sprawdza chmurę. Bez sieci: stan OFFLINE i ponowienie.
  - **Pobranie:** `GameState.adopt_payload()` (ustawienia z urządzenia zostają; `_adopt` = to samo
    scalanie, migracja i poprawki co przy wczytaniu pliku) i sygnał `progress_replaced` (opcje,
    waluty). Kopie: `user://save.before_cloud.json` (postęp z urządzenia przed pobraniem, gdy nie był
    świeży), `user://save.cloud_backup.json` (zapis z chmury zastąpiony wyborem „na tym urządzeniu”).
  - Sesja na urządzeniu: `user://cloud.json` (uid, e-mail, nazwa, dostawca, refresh token, odcisk
    i czas ostatniej synchronizacji, `offer_shown`). Token ID tylko w pamięci.
- **Usunięcie konta:** potwierdzenie → jeśli logowanie (`auth_time` z tokenu) starsze niż
  `REAUTH_AGE` (240 s; Firebase wymaga < 5 min), stan REAUTH i ponowne logowanie tym samym kontem
  (inne konto: komunikat) → DELETE dokumentu → `accounts:delete` → gość, postęp na urządzeniu
  zostaje. Konto usunięte gdzie indziej (strona, inny telefon): przy odświeżeniu tokenu sesja się
  kończy, a gra, póki stary token ID jest ważny, sprawdza `accounts:lookup` i przy USER_NOT_FOUND
  usuwa dokument, który mogła w międzyczasie odtworzyć (`_cleanup_if_deleted`; odświeżenie zgłasza
  to różnie: USER_NOT_FOUND na serwerze, INVALID_REFRESH_TOKEN w emulatorze).
- **Reguły** `firebase/firestore.rules` (wkleja je użytkownik w konsoli): `saves/{uid}` czyta
  i usuwa tylko właściciel (`request.auth.uid == uid`); zapis tylko właściciel i tylko pola z
  `DOC_FIELDS` (`data` tekst 1–199 999 znaków, `hash` 64 znaki, `save_version` liczba całkowita,
  `game_version` / `platform` do 32 znaków); wszystko inne zamknięte (także lista `saves`).
  `firebase/firebase.json`: emulatory auth 9099, firestore 8080; `firebase/` ma `.gdignore`
  i jest w `exclude_filter` obu presetów.
- **Wersja Web** (`web/shell.html`, `window.rgAuth`):
  - `init(konfiguracja)` (gra woła tylko przy uzupełnionej konfiguracji) wczytuje SDK
    (`import()` z gstatic), `initializeAuth` z `inMemoryPersistence` i `browserPopupRedirectResolver`,
    język `pl`, emulator z konfiguracji;
  - okno Google (`signInWithPopup`) musi się otworzyć w obsłudze dotknięcia, inaczej Safari je
    blokuje, a Godot obsługuje dotyk dopiero w następnej klatce. Dlatego `CloudLoginButton`
    (`scripts/ui/cloud_login_button.gd`) co klatkę podaje stronie swój prostokąt w pikselach canvasu
    (`rgAuth.setZone`, `CloudSave.web_set_zone`), a strona na `touchend` / `mouseup` (faza capture)
    w tym prostokącie od razu woła `signInWithPopup`. Naciśnięcie w Godocie to tylko zapas
    (`signIn` zwraca wtedy `busy`);
  - po zalogowaniu strona oddaje tokeny grze (`{type: 'signin', …}`) i wylogowuje SDK; dalej sesję
    prowadzi gra przez REST (jak na telefonie);
  - `setPending` / `flush` (keepalive, wyżej), zdarzenia `ready`, `signin`, `tap`, `flushed`, `page`.
- **Interfejs:**
  - Opcje: wiersz „Konto” z przyciskiem ZALOGUJ SIĘ / ZALOGOWANO (zielony) → `AccountDialog`
    (`scripts/ui/account_dialog.gd`, `AccountDialog.open(rodzic, "account" | "offer")`): stan konta,
    ZALOGUJ PRZEZ GOOGLE, WYLOGUJ (potwierdzenie), USUŃ KONTO I DANE (czerwony, potwierdzenie),
    PRYWATNOŚĆ (gość), ZAMKNIJ; przy ponownym logowaniu do usunięcia ZALOGUJ / ANULUJ.
    Reset postępu u zalogowanego gracza mówi „(także w chmurze)”.
  - Propozycja po pierwszej wygranej: `ResultScreen._offer_cloud()` po `cloud_offer_delay` (1,4 s),
    gdy `CloudSave.should_offer()` (dostępne, gość, nigdy nie pokazana i nigdy nie zalogowany);
    tytuł „ZAPISZ POSTĘP W CHMURZE”, przyciski ZALOGUJ PRZEZ GOOGLE i NIE TERAZ. Po zalogowaniu
    się zamyka.
  - Wybór postępu: `SaveChoiceDialog` (`scripts/ui/save_choice_dialog.gd`) w nakładce CloudSave
    (warstwa 90): „KTÓRY POSTĘP ZOSTAWIĆ?”, kolumny NA TYM URZĄDZENIU / W CHMURZE (czas zapisu,
    gotówka, wyścigi i wygrane, auta z rekordami), ZOSTAW TEN pod każdą, WYLOGUJ (NIC NIE ZMIENIAJ).
  - Komunikaty CloudSave (`toast`) na górze ekranu, na pasku walut (na dole zasłaniały ZAMKNIJ).
  - Okna mają warianty dla telefonu (`_fit`: tytuł 24/12, przyciski 24/12, bez dopisku stanu)
    i układają przyciski w rzędy. Czcionka Rev Pixel ma od tej zmiany znak „@” (e-mail).
- **Strony** (publikowane obok gry; przed publikacją dochodzą po kontroli „tylko `index.*`”):
  `web/prywatnosc.html` (polityka prywatności: gość bez danych, jakie dane zbiera logowanie, zapis
  w chmurze, Firestore w UE, Firebase Authentication także poza EOG, brak reklam i analityki, prawa
  z RODO, usunięcie konta) i `web/usun-konto.html` (trzy sposoby: w grze, na stronie po zalogowaniu
  przez Google, wiadomość do dewelopera; co jest usuwane i co zostaje). Strona usuwania czyta
  `firebase-config.json` (CI robi go z `config/firebase.json` przez `tools/check_firebase_config.py`).
- **CI** (`.github/workflows/web.yml`): kontrola `config/firebase.json` (JSON, znane pola, żadnych
  kluczy prywatnych: `private_key`, `client_email`…, bez `emulator` na `main`), testy na emulatorze
  (`tools/cloud_emulator_test.sh`), strony i `firebase-config.json` w `build/web` (GitHub Pages)
  i `build/cloudflare`.
- **Testy:**
  - `tests/test_core.gd` (`_test_cloud_sync`, `_test_cloud`, `_test_cloud_ui`; razem 491 OK)
    na atrapie `FakeFirebase` (tokeny, Firestore z warunkiem wersji i tylko własnym dokumentem,
    `reject_commits`, brak sieci);
  - `tools/cloud_emulator_test.sh` uruchamia emulatory (`npx firebase-tools@15 emulators:exec`,
    projekt `demo-rev-garage`) i `tools/cloud_emulator_test.gd` (45 OK): prawdziwe zapytania gry,
    odświeżenie tokenu, reguły (cudzy dokument, lista, złe pola, za duże dane, inne kolekcje),
    drugi telefon, konflikt z warunkiem wersji, wybór, konto usunięte gdzie indziej, usunięcie konta;
  - `--web`: eksport Web z konfiguracją emulatora (prawdziwy `config/firebase.json` wraca po teście)
    i `tools/web_cloud_test.js` (22 OK; Chromium i WebKit z emulacją iPhone'a 15): dotknięcie
    przycisku otwiera okno logowania, wybór konta w oknie emulatora, pobranie zapisu z chmury,
    zapis przez `keepalive` przy chowaniu karty, strona `usun-konto.html`. Hak `?rgtest` podaje
    `cloud` (stan, e-mail, uid, błąd, gotówka). W tej sesji `www.gstatic.com` i `apis.google.com`
    są zablokowane: `FIREBASE_SDK_DIR` (pliki z paczki npm `firebase@13.5.0`) i `GAPI_STUB=1`
    (atrapa `gapi.iframes` na `postMessage`, opis w skrypcie).
- **Sprawdzone:** zrzuty `tools/screenshots.gd options,cloud` bez uwag przy 16:9, 4:3, iPhonie 15,
  iPhonie SE, Androidzie 20:9 i iPadzie; testy wyżej. Prawdziwego projektu Firebase i logowania
  Google w Safari nie da się sprawdzić z tej sesji: robi to użytkownik (README).

**Do decyzji użytkownika:**
- Adres e-mail do kontaktu w polityce prywatności i na stronie usuwania konta: teraz „adres podany
  w karcie gry w Google Play i App Store”; przed wydaniem trzeba go wpisać (Google Play wymaga
  kontaktu). Strona usuwania obiecuje usunięcie na prośbę e-mailem w ciągu 30 dni.
- Android i iOS: wtyczki logowania (Google, potem Apple — App Store wymaga „Sign in with Apple”,
  gdy aplikacja ma logowanie Google — i Facebook) przy eksporcie na te platformy.

---

## Ustalenia techniczne

### Polecenia

```bash
python3 tools/generate_sprites.py             # grafiki, czcionka, podglądy w docs/ (pip install pillow fonttools)
godot --headless --path . --import            # import po zmianie zasobów
godot --headless --path . --quit              # sprawdzenie startu, musi być bez błędów
godot --headless --path . -s tests/test_core.gd   # testy logiki (obecnie 491 OK)
tools/cloud_emulator_test.sh                  # logowanie i zapis na emulatorach Firebase (Java, Node; 45 OK)
tools/cloud_emulator_test.sh --web            # + test w przeglądarkach (Playwright; 22 OK)
python3 tools/check_firebase_config.py config/firebase.json   # kontrola konfiguracji Firebase (jak w CI)
godot --headless --path . -s tools/balance_sim.gd -- --quick      # balans: ceny i kariery wszystkich aut (ok. 20 min)
godot --headless --path . -s tools/balance_sim.gd -- --quick --sell   # to samo, gracz sprzedaje stare auto
godot --headless --path . -s tools/balance_sim.gd                 # pełny raport: + rywale i szanse wygranej
godot --headless --path . -s tools/balance_sim.gd -- --calibrate  # przelicza scripts/race/rival_table.gd (ok. 8 min)
godot --headless --path . --export-release "Web" build/web/index.html
godot --headless --path . --export-release "iOS" build/ios/RevGarage.ipa   # projekt Xcode (na Macu; wymaga Team ID i szablonu iOS)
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
- **Ikony przycisków i walut** (`BUTTON_ICONS` w generatorze): 24x24, jasny środek do 20x20
  i 2-pikselowy ciemny obrys z `icon_finish()`; nowe ikony rysuj tak samo, żeby były czytelne
  na telefonie. Minimum dotykowe przycisków dokłada samo `PixelScaler.fit_touch` (sekcja
  „Czytelne ikony i przyciski na telefonie”); w scenach ustawiaj rozmiar dla komputera.
- **Ikona aplikacji:** `app_icon_art(s)` w generatorze; `icon.png` (siatka 48 × 4) i ikony iOS
  w `platform/ios/` (bez przezroczystości: 1024 = siatka 64 × 16, ekran główny 180/120 = siatka 60).
  Folder `platform/` ma `.gdignore` (pliki tylko dla eksportu, nie trafiają do gry).
- **Obracane sprite'y** (koła, wskazówki) mają parzyste rozmiary, żeby oś obrotu leżała na rogu piksela.
- **Deska rozdzielcza:** położenia wewnątrz grafik (okienka LCD, osie wskazówek, strefa obrotomierza,
  diody, kulisa lewarka, płyta pedału `plate` pod pulsującą obwódkę) zapisuje generator
  w `assets/hud/dash.json`; czytają je `Dashboard` i `Gauge`, więc po zmianie grafik deski
  nie poprawia się liczb w kodzie.

### Kupione grafiki (`assets/licensed/`)

- **Grafiki z `assets/licensed/` nie mogą trafić do żadnego publicznego miejsca.** Nie wolno ich
  umieszczać (ani ich kopii, wycinków, arkuszy sprite'ów) w: publicznym repozytorium lub forku,
  gistach, zgłoszeniach i komentarzach, artefaktach i stronach (także claude.ai), czatach,
  forach, paczkach do pobrania, na stronie z grą jako osobne pliki. Nie wysyłaj ich też do
  zewnętrznych usług (np. narzędzi online do grafiki).
- Repozytorium musi zostać prywatne, dopóki są w nim kupione pliki; zmiana na publiczne wymaga
  usunięcia ich także z historii gita. Workflow zatrzymuje build w publicznym repozytorium
  z kupionymi plikami.
- Do gry trafiają tylko wewnątrz `index.pck` (Web) albo APK. Eksport (`all_resources`) dołącza
  wszystkie zasoby projektu, więc w `assets/licensed/` leżą tylko pliki używane w grze.
  Całe paczki, pliki źródłowe i licencje (PDF/TXT) są w `assets/licensed/zrodla/`: ma `.gdignore`
  (Godot go nie importuje) i jest w `exclude_filter` presetu Web. Sprawdzone: plik z `zrodla/`
  nie trafia do `index.pck`.
- Każda paczka ma wpis w spisie w `assets/licensed/README.md` (skąd, licencja, data zakupu, pliki).
- Generator (`tools/generate_sprites.py`) nie tworzy ani nie zmienia tych plików; grafik
  z `assets/licensed/` nie edytuje się w generatorze ani skryptami.
- Zrzuty ekranu do `docs/` mogą pokazywać grę z tymi grafikami (to nie surowe pliki), ale
  nie dodawaj do `docs/` podglądów samych kupionych grafik.

### Ekran

- `stretch viewport`, `aspect expand`, skala całkowita, Nearest. `PixelScaler` dobiera skalę
  i poszerza widok do proporcji ekranu. Najmniejszy widok zależy od urządzenia: komputer 480x270,
  telefon 360x190, tablet 360x240 (przykłady w „Skala interfejsu wg urządzenia”; komputer:
  1920x1080 → 480x270, 4:3 → 480x360).
- **Układ kompaktowy:** ekran, którego bezpieczny obszar jest mniejszy niż 480x270, układa się
  inaczej przez `CompactLayout` (kolumna przycisków `fill_column`, opcjonalne elementy
  `fit_optional`), a przy 480x270 i więcej wraca do układu ze sceny. Sceny projektuj dla 480x270;
  nowy ekran musi przejść audyt także w 360x190 (test `_test_compact_layouts`). Najpierw dopasuj
  treść, potem `place` paneli; etykiety z zawijaniem mierz po `wrap_width`; usuwane dzieci
  `remove_child` przed `queue_free`. Po zmianie `theme_type_variation` (np. czcionka 24 → 12)
  w tej samej klatce, w której mierzysz, wołaj `CompactLayout.restyle(węzeł)`: Label i Button
  trzymają do końca klatki stare minimum (opcje po zalogowaniu wychodziły poza ekran).
- **Powiększenie sceny** (tylko wyścig, `PixelScaler.set_zoom_wanted(true)` w `_ready`, `false`
  w `_exit_tree`): `PixelScaler.zoom` i węzeł `Stage` w scenie; zasady i przykłady w „Wyścig pod
  telefon”. Ekran z powiększeniem liczy układ w px sceny (rozmiar = ⌈widok / zoom⌉), a przyciski
  w powiększonej scenie ustawia sam (`no_touch_min`).
- **Ekran dotykowy:** `PixelScaler.touch_min` > 0 tylko w przeglądarce, której głównym
  wskaźnikiem jest palec (`pointer: coarse`), na Androidzie i iOS (oraz z `--touch-dpr`); na komputerze 0, choć Godot zgłasza tam ekran
  dotykowy (mysz udaje dotyk). Telefon albo tablet: `PixelScaler.is_touch_device()`;
  mały telefon: `PixelScaler.is_phone`.
- Interfejs zawsze kotwicz do krawędzi albo środka; nie zakładaj stałych 480x270.
- **Bezpieczny obszar:** `PixelScaler.insets` (px widoku: x lewo, y góra, z prawo, w dół),
  `ui_rect()`, sygnał `layout_changed` (np. po obrocie telefonu).
  - Każdy ekran woła na początku `_ready` `PixelScaler.fit_screen(self, [tła])`: korzeń sceny
    trafia w bezpieczny obszar, a podane tła rozciągają się z powrotem do krawędzi ekranu
    (`bleed`; metadana `bleed_bottom = false` zostawia dół w bezpiecznym obszarze, np. tor nad deską).
  - Pasek górny (`TopBar`), górny pas HUD i deska same rozciągają tło pod wcięcia; ich przyciski
    i pedały zostają w bezpiecznym obszarze. Obszary dotyku pedałów przy krawędzi sięgają krawędzi ekranu.
  - Nakładki na cały ekran (pauza, `ConfirmDialog`, `ResultScreen`, `AccountDialog`,
    `SaveChoiceDialog`) są `top_level` i mają panel na środku (`CenterContainer`); nowe okna
    dialogowe rób tak samo.
  - Na komputerze `--safe-area=lewo,góra,prawo,dół` (px okna) udaje wcięcia telefonu.
- **`PixelScaler` reaguje na `size_changed` z opóźnieniem** (`CONNECT_DEFERRED`). Godot emituje
  ten sygnał w trakcie przeliczania skalowania okna; zmiana `content_scale_size` w tym momencie
  sprawia, że obraz trafia na ekran ze starymi liczbami (po obrocie: czarna ramka albo powiększony,
  ucięty obraz), choć dotyk i audyt układu wyglądają dobrze. Nie zmieniaj ustawień skalowania okna
  synchronicznie w obsłudze `size_changed`.
- **Wersja Web:** rozmiar canvasu ustala strona `web/shell.html` (canvas `position: fixed`,
  najmniejsza z miar: okno, `100dvh`, `visualViewport`), Godot ma `html/canvas_resize_policy=0`
  i tylko odczytuje rozmiar. Strona podaje wcięcia w pikselach canvasu w `window.rgSafeArea`
  i woła `window.rgOnLayout` (ustawia go `PixelScaler`) po każdej zmianie. Nie wracaj do
  `canvas_resize_policy=2` (Godot brał `innerWidth/innerHeight` i canvas `position: absolute`).
  Dodatki do strony (meta, style, skrypty) dopisuj w `web/shell.html`, nie w `html/head_include`.

### Auta

- Modele (id w `CarDB.ORDER`, grafiki i pozycje kół w `assets/sprites/cars/cars.json`,
  nazwy i opisy w `config/cars.json`):
  - `hayate_epr` (Hayate EP-R): auto startowe, trzydrzwiowy hatchback, przedni napęd;
  - `kessler_k140` (Kessler K140): hatchback z długą maską, tylny napęd;
  - `falke_r9rs` (Falke R9 RS): najszybsze, fastback z dużym skrzydłem, silnik z tyłu (RR); auto z menu.
- Nazwy w grze tylko przez `CarDB.display_name(id)` / `CarView.model_name(id)` i `CarDB.description(id)`.
  Nowe auto: id w `CarDB` (`ORDER`, `SPECS`, `PRICES`), `PartsDB.CLASS_GAIN` / `CLASS_MULT`,
  `CAR_MODELS` w `tools/generate_sprites.py` i wpis w `config/cars.json`; potem nowe mediany
  i `--calibrate`. Placeholdery nazw w scenach to „AUTO”.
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
- **Górny pasek** z walutami: `scenes/ui/top_bar.tscn`, wysokość `TopBar.HEIGHT` (30 px);
  treść ekranu zaczynaj co najmniej 4 px niżej.
- **Zapis**
  - Wszystkie dane gracza są w `GameState.data`.
  - Gałęzie: `currencies`, `garage` (owned, current, paint, upgrades, dyno),
    `progress` (races, wins, rival_level, best_times), `settings`.
  - Po zmianie wołaj `GameState.request_save()`. Każdy zapis emituje `GameState.saved` (zapis
    w chmurze, CloudSave); podmiana całego postępu (`adopt_payload`, pobranie z chmury) emituje
    `progress_replaced` i `garage_changed`. Do chmury trafia `GameState.cloud_payload()` (bez `settings`).
  - Nowe pola dodawaj w `default_data()`; stare zapisy uzupełnią się same.
  - Zmiana id albo struktury: podbij `SAVE_VERSION` i dopisz przeniesienie w `_migrate()`.
    Stałe starych wersji (np. `V2_CAR_PRICES`) są zamrożone w `game_state.gd`: nie zmieniaj ich
    razem z cenami w `CarDB`.
  - Auto i lakier zmieniaj przez `GameState.set_current_car()` / `set_current_paint()` / `set_paint(auto, lakier)`;
    kupno i sprzedaż tylko przez `GameState.buy_car()` / `sell_car()` (pilnują ceny, ostatniego auta
    i sprzątają części, lakier i pomiar). Zmianę aut w garażu ogłasza sygnał `garage_changed`.
  - Posiadane auta w kolejności salonu: `GameState.owned_cars()`. Poziom rywala po wygranej:
    `advance_rival_level(pokonany)`, najwyżej `GameState.max_rival_level()` (= liczba poziomów tabeli).
  - Wczytanie: `_merge` (brakujące klucze z `default_data()`, wartość złego typu → domyślna,
    int i float to ten sam rodzaj, nieznane klucze zostają), potem `_migrate` i `_sanitize`
    (naprawia błędne wartości, np. aktywne auto spoza garażu, poziomy części spoza 1–5).
    Nowe reguły poprawności dopisuj w `_sanitize`.
  - Zapis atomowy: plik tymczasowy, stary zapis jako `save.json.bak`, potem zmiana nazwy.
    Uszkodzony zapis gra odkłada do `save.json.bad` i wczytuje kopię `.bak`.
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
| Bieg w górę / w dół | przycisk „▲ BIEG +” / „▼ BIEG −” | kliknięcie przycisku albo kółko | → D E / ← A Q |
| Pauza | przycisk w prawym górnym rogu | to samo | Esc / P |

- Dotyk: każdy palec jest przypisany do pedału, na którym go położono, więc działa multitouch
  (gaz + BIEG +, sprzęgło + gaz). Przesunięty palec przejmuje pedał, na który wjechał.
- Projekt ma `pointing/emulate_touch_from_mouse=true`: lewy przycisk myszy przychodzi jako dotyk.
- Pedały i przyciski biegów to `TouchPad` z obszarem dotyku `hit_rect` większym niż obrazek
  (`Dashboard.pad_at`; przy nakładaniu wygrywa bliższy obrazek). Gaz sięga `GAS_REACH` (30 px
  sceny) nad deskę, ▲/▼ leżą nad deską nad sprzęgłem i hamulcem; układ w „Wyścig pod telefon”.
- Okno instrukcji („?”) wyłącza sterowanie (`RaceInput.enabled = false`) do OK.
- Podpowiedzi przed startem (pierwsze 3 wyścigi albo po „?”): panel w lewym górnym rogu
  i pulsujące obwódki pedałów (`Dashboard.set_glow`); zasady w „Podpowiedzi przed startem”.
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
- **Dane aut** (`scripts/race/car_db.gd`): krzywa momentu (na wale), masa, grip, napęd, biegi trzech modeli.
  `CarDB.build_spec(model_id, upgrades)` nakłada części (`PartsDB.apply`).
  - `driveline_eff`: sprawność przeniesienia napędu; `CarPhysics` mnoży przez nią krzywą
    (na koła trafia 83–86% momentu), a moc i moment w interfejsie to wartości na wale.
  - `drive_weight`: statyczny udział masy na osi napędzanej (EP-R 0,62, K140 0,48, Falke 0,61);
    przy przyspieszaniu FF traci 0,2 × a/g, FR i RR zyskują 0,2 × a/g. AWD ma całą masę.
  - Napęd: `FF`, `FR`, `RR`, `AWD`; `CarDB.driven_wheels(spec)` daje „front” / „rear” / „all” (widok kół).
  Czasy 1/4 mili idealnego kierowcy (`ideal_run`), seryjnie → po pełnym tuningu: Hayate EP-R 14,64 → 12,90 s,
  Kessler K140 12,28 → 11,22 s, Falke R9 RS 10,79 → 9,76 s.
  Kolejność salonu, ceny i wartość sprzedaży: `CarDB.ORDER`, `STARTER`, `PRICES`, `price()`, `parts_value()`,
  `sell_value()`, `next_model()`.
- **Rywale** (`scripts/race/rival_driver.gd`): poziom wyznacza auto, części i mnożnik momentu
  (z tabeli `RivalTable`, patrz etapy 5 i 6) oraz umiejętność (reakcja, celność obrotów startu
  i zmiany biegów, burnout). Rywal steruje tym samym modelem fizyki co gracz.
- **Widok** (`scripts/race/track_view.gd`): bez Camera2D; `PPM` = 9 px na metr, kamera trzyma
  środek auta gracza w `anchor_x` (tuż za przyciskami biegów, co najmniej 0,3 szerokości ekranu),
  warstwy przesuwają się z mnożnikiem paralaksy.
  `CarView.front_offset(model)` wyrównuje nos każdego auta do linii startu.

### Zrzuty ekranu i testy sterowania

- Zrzuty: `xvfb-run -a -s "-screen 0 3000x2000x24" godot --path . --rendering-driver opengl3 --resolution 1440x810 -s <skrypt>`,
  w skrypcie `root.get_texture().get_image().save_png(...)` po `RenderingServer.frame_post_draw`.
  Ekran xvfb musi być większy niż okno (domyślny jest mały, a okno większe od ekranu
  `PixelScaler` zmniejsza). Proporcje iPhone'a: `--resolution 2250x1026` (widok 750x342).
  Obraz z `root.get_texture()` ma rozmiar widoku (480x270); zrzuty w `docs/` są powiększone 2×
  filtrem Nearest (960x540).
- Wszystkie zrzuty z `docs/` robi `tools/screenshots.gd` (osobny plik zapisu, prawdziwy postęp
  nietknięty): `... -s tools/screenshots.gd -- docs <tryby> [sufiks]`, tryby po przecinku albo `all`:
  `menu migration dealer garage shop dyno race help hints cold pause loss options cloud` (`cloud`:
  okno konta gościa i zalogowanego, potwierdzenie usunięcia, wybór postępu, propozycja po wygranej,
  na osobnym pliku sesji i bez sieci; `help`: okno
  instrukcji przed pierwszym wyścigiem; `hints`: podpowiedzi krok po kroku `zrzut_podpowiedz_1…4`
  i `_goraco`, z obwódkami w najjaśniejszej chwili; `cold`: podjazd na zimnych oponach). Sufiks (np. `_4x3`) trafia
  do nazw plików. Przy każdym zrzucie skrypt sprawdza układ i wypisuje `UKŁAD:` dla elementów
  poza ekranem, przycisków i pedałów poza bezpieczną strefą i nachodzących na siebie przycisków.
  Proporcje do sprawdzania: 1920x1080, 1440x1080, 1680x1050,
  2532x1170 z `--safe-area=141,0,141,63`, 2400x1080 z `--safe-area=90,0,0,0`; telefony z
  `--touch-dpr` (audyt zgłasza też przyciski poniżej `PixelScaler.touch_min`): 2202x1029
  `--safe-area=177,0,177,63 --touch-dpr=3` (iPhone 15 w Safari, najmniejsze przyciski),
  1334x640 `--touch-dpr=2`, 2400x1080 `--safe-area=90,0,0,0 --touch-dpr=2.625`,
  2388x1668 `--touch-dpr=2`. Zrzuty `_20x9` w `docs/`: 2400x1080 z `--safe-area=90,0,0,0
  --touch-dpr=2.625`; `_4x3`: 1440x1080; `_iphone`: 2202x1029 z `--safe-area=177,0,177,63
  --touch-dpr=3` (widok 440x205, zrzut 880x410); `_ipad`: 2388x1668 z `--touch-dpr=2`
  (widok 398x278, zrzut 796x556). Wyścig prowadzi skrypt:
  `Input.action_press("race_gas")` / `"race_clutch"`, gaz trzyma obroty w zielonej strefie,
  biegi zmienia `race._on_shift_up()` według `drive_rpm()`; zrzut w trakcie jazdy powstaje 0,7 s
  po zmianie biegu (turbo zdąży zbudować doładowanie).
- Audyt układu jest w `scripts/ui/layout_audit.gd` (klasa `LayoutAudit`): używają go
  `tools/screenshots.gd` i hak testów przeglądarkowych.
- **Test wersji Web w przeglądarkach:** `node tools/web_layout_test.js <eksport Web> <katalog na zrzuty> [filtr]`
  (Playwright z chromium i webkit; webkit instaluje się `npx playwright install webkit` +
  `npx playwright install-deps webkit`, w tej sesji przez środowisko „Rev-Garage” z dozwolonymi hostami
  Playwrighta). Scenariusze: WebKit iPhone 15 (poziomo z paskami Safari i obrotem o 180°, czyli
  wcięciem przeniesionym na drugą stronę bez zmiany rozmiaru; obrót z pionu z wcięciami i bez), iPad (gen 11) poziomo i obrót, iPad Pro 11, Chromium 1280x720, 1024x768, 960x432 @2,5.
  Przechodzi menu → WYŚCIG → garaż → DRAG → wyścig (okno instrukcji przed pierwszym wyścigiem: zrzut
  `instrukcja` i OK; burnout z klawiatury, zrzut `start` w trakcie odliczania) → jazda → pauza, dotykając przycisków,
  i sprawdza: brak przewijania, canvas = widoczny obszar (także przy pasku zasłaniającym dół:
  udawany `visualViewport` niższy o `window.rgFakeBar`), piksele canvasu = CSS × DPR, brak czysto
  czarnych krawędzi na zrzucie (obraz Godota wypełnia canvas), plansza obrotu tylko w pionie,
  audyt `LayoutAudit` bez uwag, a na scenariuszach dotykowych przyciski min. 43,5 px CSS (z samą
  ikoną także szerokość; pedały i przyciski biegów: obszar dotyku w obu wymiarach). Pocięty
  eksport testuj tak samo (po `tools/split_web_build.py`).
  - Krok „jazda”: sprzęgło (podjazd, choinka), gaz, start na zielonym, BIEG + z klawiatury, gdy
    obroty z prędkości kół (`drive_rpm`) dojdą do `shift_rpm − 150` i zmiana biegu się skończyła
    (obroty silnika przy starcie są na odcięciu, a tuż po zmianie biegu jeszcze opadają),
    do 3. biegu; zrzut `jazda`, gdy na 3. biegu zapalają się diody. Błąd, gdy auto nie jedzie
    (bieg < 3, ≤ 60 km/h) albo wyścig już się skończył.
  - Gra z `?rgtest` w adresie tworzy hak `scripts/ui/web_test_hook.gd`: co 0,2 s `window.rgTestState`
    (JSON: scena, okno, widok, skala, `zoom`, wcięcia, przyciski i pedały w px canvasu z obszarem
    dotyku `hit`, audyt; w wyścigu `race`: faza, bieg, km/h, `rpm`, `drive_rpm`, `shift_rpm`,
    `shifting`, `help` = otwarte okno instrukcji).
    `?rgsafe=l,t,r,b` albo w trakcie gry `window.rgForceSafe = [l, t, r, b]` (px CSS) udaje wcięcia.
    Przycisk pauzy wyścigu ma nazwę `PauseButton`, przycisk „?” `HelpButton`, OK w instrukcji `HelpOk`.
  - Emulacja nie odtwarza wszystkiego z prawdziwego Safari (pasków, powiększenia po obrocie):
    ostatecznie sprawdza użytkownik na telefonie.
- Symulowane wejście: `Input.parse_input_event`. Dotyk podaje się w pikselach okna:
  `root.get_final_transform() * pozycja_w_grze`.
- Skrypt testów (`-s tests/test_core.gd`) kompiluje się przed autoloadami: klasy, do których
  odwołuje się bezpośrednio (`CarPhysics`, `CarDB`, `RivalDriver`, `RaceRewards`, `Dashboard`,
  `PartsDB`, `RivalTable`), nie mogą używać nazw autoloadów. Po dodaniu nowej klasy z `class_name`
  uruchom `--import`, żeby trafiła do globalnej listy klas. Deska dostaje jednostki od `race.gd` (`set_units`).
  Do węzłów korzystających z autoloadów (np. `ResultScreen`) testy sięgają bez typu (`Node`).
  CloudSave testy biorą z `root.get_node("CloudSave")` i podmieniają: `meta_path` (osobny plik sesji),
  `provider_override`, `transport` (atrapa sieci z `request()` i `sign_in()`), `upload_delay`,
  `retry_delay`, `load_config(tekst)`.
  Dotyczy to też `ConfirmDialog` (używa `AudioManager`): testy rozpoznają okno po ścieżce skryptu
  (`_open_dialog()` w `tests/test_core.gd`). Klasy statyczne używające autoloadów
  (`CompactLayout`, `LayoutAudit`) testy ładują przez `load("res://…")` i wołają bez typu.

### Git

- Repozytorium: https://github.com/mfxpl123/Rev-Garage (gałąź `main`); po przenosinach
  hostingu prywatne.
- Commity piszemy po polsku, jeden commit na etap lub poprawkę.
- Każdy push uruchamia build Web, testy logiki i testy chmury na emulatorze Firebase; push na `main`
  publikuje grę ze stronami `prywatnosc.html` i `usun-konto.html` na Cloudflare Pages
  (na czas przenosin także na GitHub Pages).
