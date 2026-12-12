# Rev Garage

Gra mobilna na Androida: retro wyścigi drag w nocnym mieście. Pixel art z widokiem z boku,
grube czarne obrysy, mocne kolory. Silnik **Godot 4** (GDScript), cały interfejs po polsku.

Grafiki gry są oryginalne i powstają ze skryptu `tools/generate_sprites.py`. Wyjątek to
kupione grafiki na licencji w `assets/licensed/`: nie mogą trafić do żadnego publicznego
miejsca (patrz „Kupione grafiki”), dlatego repozytorium jest prywatne.
Auta i marki są fikcyjne (Hayate EP-R, Kessler K140, Falke R9 RS); nazwy i opisy aut są
w jednym pliku: `config/cars.json`.

**Zagraj w przeglądarce (także na iPhonie):** https://rev-garage.pages.dev

Gra działa bez konta. Logowanie przez Google jest dobrowolne i zapisuje postęp w chmurze
(sekcja „Logowanie i zapis w chmurze”). [Polityka prywatności](web/prywatnosc.html)
(na stronie: https://rev-garage.pages.dev/prywatnosc.html), usunięcie konta:
https://rev-garage.pages.dev/usun-konto.html.

![Menu główne](docs/zrzut_menu.png)

| Garaż z wyborem auta | Start |
|-------|-------|
| ![Garaż z wyborem auta](docs/zrzut_garaz_wybor.png) | ![Choinka startowa](docs/zrzut_wyscig_start.png) |
| **Wyścig** | **Wynik** |
| ![Wyścig drag](docs/zrzut_wyscig.png) | ![Wynik wyścigu](docs/zrzut_wynik.png) |
| **Sklep części** | **Hamownia** |
| ![Sklep części](docs/zrzut_sklep.png) | ![Hamownia](docs/zrzut_hamownia.png) |
| **Salon** | **Sprzedaż auta** |
| ![Salon](docs/zrzut_salon.png) | ![Sprzedaż auta w salonie](docs/zrzut_salon_potwierdzenie.png) |
| **Hayate EP-R** (auto startowe) | **Kessler K140** |
| ![Hayate EP-R w salonie](docs/zrzut_auto_hayate_epr.png) | ![Kessler K140 w salonie](docs/zrzut_auto_kessler_k140.png) |
| **Falke R9 RS** | **Wczytanie zapisu sprzed wymiany aut** |
| ![Falke R9 RS w salonie](docs/zrzut_auto_falke_r9rs.png) | ![Komunikat o wymianie aut](docs/zrzut_menu_wymiana_aut.png) |
| **Opcje** | **Reset postępu** |
| ![Opcje](docs/zrzut_opcje.png) | ![Potwierdzenie resetu postępu](docs/zrzut_opcje_reset.png) |
| **Konto: gra jako gość** | **Konto: zalogowany** |
| ![Okno konta, gość](docs/zrzut_konto_gosc.png) | ![Okno konta po zalogowaniu](docs/zrzut_konto_zalogowany.png) |
| **Który postęp zostawić?** | **Propozycja po pierwszej wygranej** |
| ![Wybór postępu](docs/zrzut_konto_wybor.png) | ![Propozycja zapisu w chmurze](docs/zrzut_konto_propozycja.png) |

Wszystkie grafiki: [docs/podglad_grafik.png](docs/podglad_grafik.png), auta w powiększeniu:
[docs/podglad_aut.png](docs/podglad_aut.png)

![Auta w powiększeniu](docs/podglad_aut.png)

## Stan prac

| Etap | Zakres | Status |
|------|--------|--------|
| 1 | Szkielet projektu, generator grafik, menu główne | ✅ gotowe |
| 2 | Garaż | ✅ gotowe |
| 3 | Wyścig z fizyką i deską rozdzielczą | ✅ gotowe |
| 4 | Ekran wyniku i ekonomia | ✅ gotowe |
| 5 | Hamownia i sklep części | ✅ gotowe |
| 6 | Salon i zapis gry | ✅ gotowe |
| 7 | Dźwięk, dopieszczenie, eksport Android | ⏳ |

## Jak grać

Menu → **WYŚCIG** → w garażu tryb **DRAG** (1/4 mili, 402 m).

1. **Burnout:** gaz + hamulec nagrzewa opony; pasek OPONY powinien dojść do zielonego pola.
2. **Podjazd:** wciśnij i trzymaj **sprzęgło**; auta podjadą do linii, po chwili ruszy choinka.
3. **Start:** gazem trzymaj obroty w zielonej strefie obrotomierza i puść sprzęgło na **zielonym**.
   Puszczenie przed zielonym to falstart; za dużo obrotów = uślizg kół, za mało = auto się dusi.
4. **Biegi:** wrzucaj wyższy bieg przyciskiem **▲ BIEG +**, gdy zaczną migać diody nad obrotomierzem.

Po mecie ekran wyniku pokazuje czasy (reakcja, 60 stóp, prędkość na mecie, rekord auta)
i nagrodę w gotówce. Nagroda za wygraną rośnie z poziomem rywala (poziom 1: 500, poziom 10:
1 760); przegrana daje 25% tej kwoty, falstart nic. Premie: idealny start, idealne zmiany biegów
i pobity rekord auta. Przycisk **„Podwój nagrodę (reklama)”** dopisuje drugi raz tę samą sumę
(na razie atrapa reklamy). Gotówka zapisuje się od razu na mecie.

Tryb **ULICA** jest na razie nieaktywny (WKRÓTCE).

Przed pierwszym wyścigiem otwiera się okno **INSTRUKCJA** z tymi krokami; później otworzysz je
przyciskiem **„?”** obok pauzy (przed startem). Na komputerze okno opisuje też klawiaturę i mysz.

### Podpowiedzi przed startem

W pierwszych 3 wyścigach nad torem, zawsze w tym samym miejscu (lewy górny róg, pod paskiem
górnym), pojawiają się duże podpowiedzi. Idą po kolei i zależą od tego, co gracz już zrobił:

1. Zimne opony: „Najpierw rozgrzej opony: trzymaj GAZ + HAMULEC (burnout)”; pedały **GAZ**
   i **HAMULEC** pulsują żółtą obwódką. Pasek OPONY jest wtedy w panelu podpowiedzi.
2. Pasek OPONY zielony: „Opony gotowe! Trzymaj SPRZĘGŁO: podjazd do startu”; pulsuje **SPRZĘGŁO**.
3. Na linii startu: „Trzymaj obroty w zielonym polu i puść SPRZĘGŁO na zielonym świetle”.
4. Po starcie: „Zmieniaj bieg (BIEG +), gdy migają diody”; **BIEG +** pulsuje, gdy migają diody.
   Podpowiedź znika po pierwszej zmianie biegu.

Przegrzane opony (czerwony pasek) przy wciśniętym gazie: „Za gorące! Puść gaz” (czerwona ramka).
Podjazd na zimnych oponach jest dozwolony, ale przez 2 s widać „Zimne opony = gorszy start”
(niebieska ramka). Nazwy pedałów i przycisków są żółte, „zielone” pola zielone. Na dużym ekranie
podpowiedź ma dużą czcionkę, na małym telefonie mniejszą, żeby zmieściła się w dwóch wierszach
nad torem. Od 4. wyścigu podpowiedzi pokazują się tylko po naciśnięciu **„?”**: otwiera się
instrukcja, a po OK podpowiedzi działają do końca tego wyścigu.

| iPhone 15: krok 1 (zimne opony) | iPhone 15: krok 2 (opony gotowe) |
|---|---|
| ![Podpowiedź 1 na iPhonie](docs/zrzut_podpowiedz_1_iphone.png) | ![Podpowiedź 2 na iPhonie](docs/zrzut_podpowiedz_2_iphone.png) |
| **iPhone 15: krok 3 (linia startu)** | **iPhone 15: krok 4 (po starcie)** |
| ![Podpowiedź 3 na iPhonie](docs/zrzut_podpowiedz_3_iphone.png) | ![Podpowiedź 4 na iPhonie](docs/zrzut_podpowiedz_4_iphone.png) |
| **Za gorące opony** | **Podjazd na zimnych oponach** |
| ![Za gorące opony](docs/zrzut_podpowiedz_goraco_iphone.png) | ![Zimne opony](docs/zrzut_podpowiedz_zimne_iphone.png) |
| **iPad Pro 11: krok 1** | **iPad Pro 11: krok 2** |
| ![Podpowiedź 1 na iPadzie](docs/zrzut_podpowiedz_1_ipad.png) | ![Podpowiedź 2 na iPadzie](docs/zrzut_podpowiedz_2_ipad.png) |
| **Android 20:9: krok 1** | **Android 20:9: krok 2** |
| ![Podpowiedź 1 na Androidzie](docs/zrzut_podpowiedz_1_20x9.png) | ![Podpowiedź 2 na Androidzie](docs/zrzut_podpowiedz_2_20x9.png) |

### Wyścig na telefonie

Na telefonie scena wyścigu jest powiększona 2× (auta, tor, zegary, pedały i napisy), tor z autami
leży na środku ekranu, a deska zajmuje ok. 40% wysokości na całą szerokość. Skala zależy od
fizycznego rozmiaru ekranu: telefon (ekran dotykowy o krótszym boku poniżej ok. 9 cm) dostaje
większe powiększenie niż komputer i tablet (tam deska ma ok. 30% wysokości). Pedały mają
co najmniej ok. 1,5 cm szerokości, a obszar dotyku pedałów i przycisków jest większy niż obrazek.

| iPhone 15 (Safari): przed startem | iPhone 15: w trakcie jazdy |
|---|---|
| ![Wyścig przed startem na iPhonie](docs/zrzut_telefon_iphone_start.png) | ![Wyścig w trakcie jazdy na iPhonie](docs/zrzut_telefon_iphone_jazda.png) |
| **Android 20:9 (Chrome): przed startem** | **Android 20:9: w trakcie jazdy** |
| ![Wyścig przed startem na Androidzie](docs/zrzut_telefon_android_start.png) | ![Wyścig w trakcie jazdy na Androidzie](docs/zrzut_telefon_android_jazda.png) |

![Okno instrukcji przed pierwszym wyścigiem](docs/zrzut_wyscig_instrukcja.png)

### Deska rozdzielcza

Pasek na dole ekranu, od lewej:

- pedały **SPRZĘGŁO** i **HAMULEC** pod lewy kciuk (metalowe, z podpisami; wciśnięty pedał
  się zapada), nad nimi przyciski **▲ BIEG +** i **▼ BIEG −**;
- **obrotomierz** z czerwonym polem, zieloną strefą startu i numerem biegu (N na luzie)
  na wyświetlaczu pod wskazówką; nad nim 8 **diod zmiany biegu** (zielone → żółte → czerwone),
  które migają, gdy przyszedł idealny moment na wyższy bieg;
- **prędkościomierz** obok obrotomierza (największy zegar, km/h albo mph według opcji)
  z cyfrową prędkością pod wskazówką;
- **turbo**: doładowanie w barach, tylko w autach z turbo (Kessler K140 seryjnie, inne auta
  po zakupie turbo w sklepie części);
- **lewarek skrzyni biegów** widziany z góry (6, 7 albo 8 biegów), gałka przesuwa się
  przy każdej zmianie biegu;
- pedał **GAZ** pod prawy kciuk, przy prawej krawędzi.

Przy prawej krawędzi toru widać odległość do rywala: „12 m ▶”, gdy rywal jest z przodu,
„◀ 12 m”, gdy gracz prowadzi. Pasek OPONY (temperatura opon) jest widoczny do startu.

### Tuning

**Sklep części** (z menu, z garażu albo z ekranu wyniku po przegranej): turbo, wtrysk, ECU,
wydech, opony, skrzynia i redukcja masy, każda część po 5 poziomów. Sklep pokazuje, co zmieni
następny poziom (moc, moment, masa, przyczepność, szacowany czas 1/4 mili), a złotą nazwą
wyróżnia część, która daje najwięcej za swoją cenę. Po zakupie auto jedzie na **hamownię**:
wykres mocy i momentu, stara krzywa przerywana, nowa ciągła, przyrost np. „+18 KM”.
Hamownię otworzysz też z garażu.

Nowa gra zaczyna bez gotówki. Pierwszą część kupisz po 3–4 wygranych, a pełny tuning
każdego auta to ok. 45–57 wyścigów bez reklam. Po przegranej ekran wyniku podpowiada, co warto ulepszyć,
a po pełnym tuningu: ile brakuje do następnego auta w salonie.

### Salon i garaż

**Salon** (z menu, z garażu albo z podpowiedzi po pełnym tuningu) ma trzy fikcyjne auta
w kolejności osiągów:

| Auto | Silnik | Napęd | Masa | Cena | 1/4 mili seryjnie → po pełnym tuningu* | Pełny tuning |
|------|--------|-------|------|------|-----------------------------------------|--------------|
| Hayate EP-R | 2.0 R4, 200 KM, 196 Nm, odcięcie 8000 | przód, 6 biegów | 1200 kg | auto startowe | 14,6 → 12,9 s | 104 200 |
| Kessler K140 | 3.0 R6 turbo, 340 KM, 500 Nm | tył, 8 biegów | 1475 kg | 98 000 | 12,3 → 11,2 s | 239 300 |
| Falke R9 RS | 4.0 bokser, 525 KM, 465 Nm, odcięcie 9000 | tył (silnik z tyłu), 7 biegów | 1450 kg | 225 000 | 10,8 → 9,8 s | 333 350 |

\* czas idealnego kierowcy. Każde auto kosztuje mniej więcej tyle, co pełny tuning poprzedniego,
i seryjnie jest szybsze od poprzedniego po pełnym tuningu.

Napęd zmienia start: przy przyspieszaniu masa przenosi się do tyłu, więc przedni napęd
(Hayate EP-R) łatwo wpada w uślizg i trzeba ruszać z niższych obrotów, a tylny napęd
(Kessler K140, Falke R9 RS) lepiej trzyma się asfaltu. Lakier wybierasz przed zakupem;
kupione auto od razu jest aktywne. **Sprzedaż** daje połowę ceny auta i połowę wartości
zainstalowanych części; ostatniego auta nie da się sprzedać. Zakup i sprzedaż trzeba potwierdzić.

W **garażu** strzałki po bokach auta (albo klawisze ← →) zmieniają aktywne auto. Każde auto
ma własne części, lakier, pomiar na hamowni i rekord.

### Opcje i zapis

**Opcje:** dźwięk, wibracje, jednostki prędkości (km/h albo mph), **Konto** (logowanie i zapis
w chmurze, niżej) i **Reset postępu** (z potwierdzeniem; zeruje auta, części, waluty, rekordy
i poziom rywali, ustawienia zostają; zalogowanemu graczowi także w chmurze).

**Konto (dobrowolne):** bez logowania grasz jako gość, a postęp jest tylko na urządzeniu.
*Opcje → Konto → ZALOGUJ SIĘ → ZALOGUJ PRZEZ GOOGLE* (albo jednorazowa propozycja po pierwszej
wygranej) zapisuje postęp w chmurze. Potem gra wysyła go sama: po wyścigu, po zakupie i przy
wyjściu z gry. Na nowym urządzeniu po zalogowaniu gra pobiera zapis z chmury; jeśli na urządzeniu
jest inny postęp, pokazuje oba (gotówka, auta, rekordy) i gracz wybiera, który zostaje.
W oknie konta są też **WYLOGUJ** i **USUŃ KONTO I DANE** (z potwierdzeniem).

Gra zapisuje się sama po każdej zmianie (`user://save.json`). Poprzedni zapis zostaje jako
kopia (`save.json.bak`), z której gra wczyta stan, gdy główny plik się uszkodzi. Zapisy
ze starszych wersji gry są uzupełniane i poprawiane przy wczytaniu.

Zapis sprzed wymiany aut wczytuje się bez utraty postępu: dotychczasowe auto startowe staje się
Hayate EP-R (z częściami, lakierem i pomiarem z hamowni), a za pozostałe auta gracz dostaje
w gotówce ich cenę i wartość zainstalowanych części. Menu pokazuje wtedy komunikat z kwotą.

### Sterowanie

| Akcja | Telefon (dotyk) | Mysz | Klawiatura |
|-------|-----------------|------|------------|
| Gaz | prawy pedał | klik na pedale | ↑ lub W |
| Hamulec | pedał HAMULEC | klik na pedale | ↓ lub S |
| Sprzęgło | pedał SPRZĘGŁO | klik na pedale albo prawy przycisk | spacja lub C |
| Bieg + / − | przyciski „▲ BIEG +” / „▼ BIEG −” | klik na przycisku albo kółko | → / ← (także D, E / A, Q) |
| Pauza | przycisk w rogu | klik | Esc lub P |

Dotyk obsługuje wiele palców naraz (np. gaz i BIEG +). Pedały i przyciski biegów mają na telefonie
co najmniej 44 pt w obu wymiarach.

## Wymagania

- **Godot 4.7** (wersja standardowa, nie .NET). Projekt powinien działać na każdej wersji 4.3+.
- **Python 3.8+ z Pillow i fontTools** — tylko jeśli chcesz ponownie wygenerować grafiki
  i czcionkę (`pip install pillow fonttools`). Gotowe pliki są już w repozytorium.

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
| `assets/sprites/cars/` | 3 modele aut × 6 lakierów (96×32), osobne koła, cień, `cars.json` z pozycjami kół |
| `assets/sprites/bg/` | niebo, księżyc, 3 warstwy miasta do paralaksy, ulica (kafelki 480 px) |
| `assets/sprites/track/` | trybuny, nawierzchnia toru, opony-bandy, linia startu/mety, tablica META, tablice 100/200/300 m |
| `assets/sprites/fx/` | dym spod kół (4 klatki) |
| `assets/hud/` | deska rozdzielcza: tło, obrotomierz, prędkościomierz (km/h i mph), turbo, wskazówki, diody, pedały (zwykłe i wciśnięte), przyciski biegów, lewarek (6/7/8 biegów), `dash.json` z układem; choinka startowa + lampki, LCD stopera, paski |
| `assets/sprites/dyno/` | hamownia: ściana, podłoga, rolki (2 klatki), wentylator z łopatkami |
| `assets/ui/` | przyciski-klocki (9-patch), panel, żetony walut, ikony, logo REV GARAGE; w `parts/` ikony części i kropki poziomów |
| `assets/fonts/` | pikselowa czcionka **Rev Pixel** (`RevPixel-Regular.ttf`, budowana z `tools/pixel_font.py`) |

Arkusz podglądu wszystkich grafik: `docs/podglad_grafik.png`, podgląd czcionki: `docs/podglad_czcionki.png`.

Po wygenerowaniu otwórz projekt w Godot (albo `godot --headless --path . --import`), żeby
zaimportował zmienione pliki.

## Testy logiki

```bash
godot --headless --path . -s tests/test_core.gd
```

Sprawdza waluty, formatowanie kwot, zapis/odczyt (także uszkodzony i stary zapis),
atrapę reklam, komplet tekstur aut, fizykę wyścigu (kolejność czasów aut, okno obrotów
startu, zimne opony, uślizg, odcięcie, burnout, skrzynię), rywali (każdy poziom dojeżdża
do mety), nagrody (wzrost z poziomem, przegrana, falstart, premie), rekordy aut w zapisie,
trafianie dotykiem w pedały oraz pełny wyścig sterowany jak przez gracza (falstart, burnout,
start, zmiany biegów, meta, wypłata nagrody, podwojenie przez atrapę reklamy). Od etapu 5 także
części (ceny, efekt każdej części, zysk czasu, polecana część), zapis ulepszeń i pomiaru,
hamownię, przycisk zakupu w sklepie i podpowiedź po przegranej. Od etapu 6: zapis i odczyt
całego stanu gry (auta, części, lakiery, waluty, rekordy, poziom rywala, ustawienia), zapis
z etapu 5, zapis z błędnymi wartościami, kopię zapasową, reset postępu, ceny i kolejność aut,
zakup i sprzedaż, ekran salonu, wybór auta w garażu i ekran opcji. Po wymianie aut także
wczytanie zapisu ze starymi autami (auto startowe z częściami, zwrot gotówki za pozostałe),
dane nowych aut (moc, moment, odcięcie, liczba biegów) i wpływ napędu na start
(przedni napęd łatwiej wpada w uślizg). Od skalowania według rozmiaru ekranu także skalę
interfejsu na telefonie, tablecie i komputerze oraz to, że każdy ekran (menu, garaż, salon, sklep,
hamownia, opcje, wynik) mieści się w najmniejszym obszarze telefonu bez nachodzących przycisków.
Od podpowiedzi przed startem także ich kolejność (zimne opony, opony gotowe, za gorące, podjazd
na zimnych oponach, linia startu, po starcie, znikanie po zmianie biegu), pulsujące pedały,
włączanie przyciskiem „?” po kilku wyścigach i panel podpowiedzi na ekranach różnej wielkości
(w jednym miejscu, tekst w ramce, nie na przyciskach biegów ani choince).
Od logowania i zapisu w chmurze także: odcisk zapisu i decyzję (wysłać, pobrać, zapytać gracza),
podsumowanie postępu w oknie wyboru, treść dokumentu Firestore, konfigurację Firebase, logowanie,
wysyłanie po zmianie postępu (nie po zmianie ustawień), pobranie na nowym urządzeniu, konflikt
i wybór postępu, brak sieci, odrzucony zapis, wylogowanie, usunięcie konta (także z ponownym
logowaniem) oraz okna konta na ekranach różnej wielkości (na atrapie Firebase, bez sieci).
Testy używają osobnego pliku zapisu.

Logowanie i zapis na **emulatorach Firebase** (prawdziwe zapytania z gry i reguły bezpieczeństwa
Firestore, bez projektu w Firebase; robi to też workflow przy każdym pushu):

```bash
tools/cloud_emulator_test.sh          # Godot: logowanie, zapis, konflikt, reguły, usunięcie konta
tools/cloud_emulator_test.sh --web    # + przeglądarki: przycisk logowania na stronie, okno Google,
                                      #   zapis przy chowaniu karty, strona usun-konto.html
```

Wymaga Javy 11+ i Node.js (firebase-tools pobiera się przez `npx`), a `--web` także Playwrighta.

### Balans

```bash
godot --headless --path . -s tools/balance_sim.gd -- --quick      # ceny i przebieg kariery
godot --headless --path . -s tools/balance_sim.gd                 # + rywale i szanse wygranej
godot --headless --path . -s tools/balance_sim.gd -- --calibrate  # nowa tabela rywali
```

Symulacja rozgrywa kariery przez wszystkie auta salonu (gracz kupuje polecaną część, gdy go
stać, a po pełnym tuningu zbiera na następne auto), bez reklam i z podwajaniem nagrody,
dla dobrego i przeciętnego gracza. Pokazuje, ile wyścigów zajmuje pełny tuning każdego auta
i zbieranie na następne. Opcja `--sell` dodaje sprzedaż starego auta po kupnie nowego.

Wynik (pełny tuning jednego auta, liczba wyścigów; średnia z 4 karier):

| | Hayate EP-R | Kessler K140 | Falke R9 RS |
|---|---|---|---|
| Dobry gracz, bez reklam | 44 | 44 | 44 |
| Przeciętny gracz, bez reklam | 57 | 56 | 57 |
| Dobry gracz, nagroda zawsze podwajana reklamą | 19 | 18 | 18 |
| Przeciętny gracz, nagroda zawsze podwajana reklamą | 22 | 21 | 20 |

Zbieranie na następne auto po pełnym tuningu: bez reklam 27 wyścigów na Kessler K140
i 46 na Falke R9 RS (dobry gracz), 48 i 71 (przeciętny); z reklamą 11–26.
Bez reklam przeciętny gracz kupuje Falke R9 RS ok. 232. wyścigu, z reklamą ok. 88.
Sprzedaż starego auta skraca tuning następnego (pieniądze ze sprzedaży idą na części):
bez reklam Kessler K140 28–40 wyścigów, Falke R9 RS 17–20.

## Struktura projektu

```
project.godot            ustawienia (480x270, skalowanie całkowite, filtr Nearest, autoloady)
scenes/main_menu/        menu główne
scenes/garage/           garaż: karta auta, wybór aktywnego auta, lakier, wybór trybu
scenes/dealer/           salon: trzy auta, zakup i sprzedaż
scenes/options/          opcje: dźwięk, wibracje, jednostki, konto, reset postępu
scenes/race/             wyścig drag (fazy, start, meta, pauza, rozliczenie nagrody)
scenes/result/           ekran wyniku: czasy, nagroda, podwojenie przez reklamę, podpowiedź ulepszenia
scenes/parts_shop/       sklep części
scenes/dyno/             hamownia z wykresem mocy i momentu
scripts/race/            fizyka auta, dane aut, części, rywale (z tabelą), nagrody, deska, sterowanie, widok toru, HUD
scenes/common/           tło nocnego miasta (wielokrotnego użytku)
scenes/ui/               pasek górny, żeton waluty
scripts/autoload/        GameState, Economy, AdManager, AudioManager, PixelScaler, CloudSave
scripts/cloud/           logika zapisu w chmurze bez sieci (odcisk, decyzja, dokument Firestore)
scripts/car/car_view.gd  auto z obracającymi się kołami
scripts/ui/              warstwa paralaksy, wykres hamowni, okno potwierdzenia, logika elementów UI, audyt układu
ui/theme.tres            motyw: czcionka, przyciski-klocki, panele
config/cars.json         nazwy i opisy aut (jedyne miejsce z nazwami aut)
config/firebase.json     publiczna konfiguracja Firebase (pusta = logowanie wyłączone)
firebase/                reguły bezpieczeństwa Firestore i ustawienia emulatorów
tools/                   generator grafik i czcionki (Python + Pillow + fontTools), symulacja balansu, zrzuty do docs/, cięcie eksportu Web dla Cloudflare, test układu w przeglądarkach
tests/                   testy logiki
assets/licensed/         kupione grafiki na licencji (tylko w prywatnym repozytorium, patrz niżej)
export_presets.cfg       presety eksportu Web i iOS (projekt Xcode)
platform/ios/            ikony aplikacji iOS z generatora (Godot ich nie importuje, czyta je tylko eksport)
build/                   wyniki eksportu (Web, projekt Xcode w build/ios/), poza gitem
web/shell.html           szablon strony wersji Web (rozmiar gry, plansza obrotu, wczytywanie, logowanie Google)
web/prywatnosc.html      polityka prywatności (publikowana obok gry)
web/usun-konto.html      instrukcja i samodzielne usunięcie konta (wymóg Google Play)
.github/workflows/       budowanie wersji Web i publikacja na Cloudflare Pages
```

### Autoloady

- **GameState** — wszystkie dane gracza w jednym słowniku, zapis JSON w `user://save.json`
  (atomowo, z kopią zapasową; przy wczytywaniu uzupełnia brakujące pola, przenosi stare
  identyfikatory i poprawia błędne wartości). Zakup, sprzedaż i wybór aut, reset postępu.
- **Economy** — gotówka, diamenty, skrzynki; sygnał `currency_changed`.
- **AdManager** — atrapa reklam nagradzanych (`show_rewarded()` → sygnał `reward_earned`),
  przygotowana pod podpięcie pluginu AdMob.
- **AudioManager** — włączanie dźwięku i interfejs silnika (`set_engine_rpm`); pełny dźwięk w etapie 7.
- **PixelScaler** — dobiera rozmiar widoku do ekranu, żeby skalowanie całkowite nie zostawiało
  szerokich czarnych pasów (patrz niżej).
- **CloudSave** — dobrowolne konto i zapis postępu w chmurze (Firebase): logowanie, wysyłanie
  po zmianie postępu, pobieranie, wybór postępu, wylogowanie i usunięcie konta.

## Ekran i skalowanie

Rozdzielczość bazowa to **480×270** (poziomo). Obraz skalowany jest tylko o całkowitą
wielokrotność, więc piksele zostają ostre. Autoload `PixelScaler` dobiera skalę do fizycznego
rozmiaru ekranu: wybiera największą skalę, przy której bezpieczny obszar ekranu ma co najmniej
tyle pikseli widoku, ile potrzeba na danym urządzeniu, i poszerza widok do rozmiaru ekranu:

| Urządzenie | Najmniejszy obszar | Przykłady |
|---|---|---|
| komputer (bez ekranu dotykowego) | 480×270 | 1920×1080 → skala 4, widok 480×270; 1440×1080 → skala 3, widok 480×360 |
| telefon (ekran dotykowy o krótszym boku poniżej ok. 9 cm) | 360×190 | iPhone 15 w Safari → skala 5, widok 440×205; Android 20:9 (2400×1080) → skala 5, widok 480×216; iPhone SE → skala 3, widok 444×213 |
| tablet | 360×240 | iPad Pro 11 → skala 6, widok 398×278 |

Na telefonie i tablecie piksel gry jest więc fizycznie większy niż na komputerze (iPhone 15:
1,7 pt zamiast 1 pt), a ekrany, które mają mniej niż 480×270 px, układają się inaczej (układ
kompaktowy): przyciski w kolumnie po prawej na całą wysokość, większe logo i auto po lewej,
z opisów tylko te, które się mieszczą (od najważniejszych). Na komputerze układ się nie zmienia.
Czarne pasy mają najwyżej kilka pikseli urządzenia, a cała gra jest zawsze widoczna
(okno mniejsze niż 480×270 dostaje skalę ułamkową; okno większe niż monitor zmniejsza się
przy starcie). W przeglądarce telefon albo tablet rozpoznaje się po tym, że głównym wskaźnikiem
jest palec (`pointer: coarse`); komputer z myszą (także z ekranem dotykowym) ma układ komputerowy.

| iPhone 15 (Safari) | iPad Pro 11 |
|---|---|
| ![Menu na iPhonie](docs/zrzut_menu_iphone.png) | ![Menu na iPadzie](docs/zrzut_menu_ipad.png) |
| ![Garaż na iPhonie](docs/zrzut_garaz_wybor_iphone.png) | ![Garaż na iPadzie](docs/zrzut_garaz_wybor_ipad.png) |

Pozostałe ekrany na iPhonie 15:

| Salon | Sklep części |
|---|---|
| ![Salon na iPhonie](docs/zrzut_salon_iphone.png) | ![Sklep części na iPhonie](docs/zrzut_sklep_iphone.png) |
| **Hamownia** | **Wynik po przegranej** |
| ![Hamownia na iPhonie](docs/zrzut_hamownia_iphone.png) | ![Wynik na iPhonie](docs/zrzut_wynik_podpowiedz_iphone.png) |
| **Opcje** | |
| ![Opcje na iPhonie](docs/zrzut_opcje_iphone.png) | |

Wyścig rysuje swoją scenę dodatkowo powiększoną (całkowicie, piksele zostają ostre): skala
i powiększenie dają razem największy rozmiar, przy którym scena ma co najmniej 280×135 px
na telefonie albo 300×180 px na komputerze i tablecie. Przykłady: Android 20:9 → scena 300×135
(powiększenie 2 przy skali 4), iPhone 15 w Safari → 367×172, komputer 1920×1080 → 320×180,
iPad Pro 11 → 398×278. Pauza ma własne powiększenie, tak żeby jej przyciski były tej samej
wielkości co na innych ekranach (na telefonie nie mniejsze), a ekran wyniku ma skalę zwykłych
ekranów.

Interfejs jest zakotwiczony do krawędzi i środka ekranu:

- **bezpieczne strefy telefonu** — wcięcie na kamerę, pasek gestów i zaokrąglone rogi: pedały,
  przyciski biegów, przyciski i napisy zostają w bezpiecznym obszarze (z systemu na Androidzie,
  z CSS `env(safe-area-inset-*)` w przeglądarce, plus margines 12 px na rogi szerokich ekranów),
  a tła (tor, miasto, deska rozdzielcza) sięgają krawędzi ekranu;
- **pauza i okna dialogowe** (potwierdzenia, ekran wyniku) są zawsze na środku ekranu,
  także po obrocie telefonu albo zmianie rozmiaru okna;
- **przyciski na telefonie** mają co najmniej 44 pt wysokości (przyciski z samą ikoną także
  szerokości), niezależnie od skali gry; ikony mają 24×24 px z grubym ciemnym obrysem, a liczby
  walut w górnym pasku są pisane dużą czcionką. Listę części w sklepie przewija się palcem.

| 4:3 (scena wyścigu 360×270) | 20:9 z wcięciem na kamerę z lewej (scena wyścigu 300×135) |
|---|---|
| ![Wyścig przy 4:3](docs/zrzut_wyscig_4x3.png) | ![Wyścig przy 20:9](docs/zrzut_wyscig_20x9.png) |
| ![Pauza przy 4:3](docs/zrzut_pauza_4x3.png) | ![Pauza przy 20:9](docs/zrzut_pauza_20x9.png) |

Układ sprawdza `tools/screenshots.gd`: robi zrzuty wszystkich ekranów i wypisuje elementy poza
ekranem albo poza bezpieczną strefą, nachodzące na siebie przyciski i przyciski za małe do
dotyku. Wcięcia telefonu można udać parametrem `--safe-area=lewo,góra,prawo,dół` (piksele okna),
a ekran dotykowy o gęstości x pikseli na punkt parametrem `--touch-dpr=x`:

```bash
xvfb-run -a -s "-screen 0 3000x2000x24" godot --path . --rendering-driver opengl3 \
    --resolution 2400x1080 -s tools/screenshots.gd -- /tmp/zrzuty all _20x9 \
    --safe-area=90,0,0,0 --touch-dpr=2.625
```

## Czcionki i licencje

- **Rev Pixel** — własna czcionka bitmapowa projektu, główna czcionka interfejsu.
  Każdy znak, w tym ą ć ę ł ń ó ś ź ż i wielkie Ą Ć Ę Ł Ń Ó Ś Ź Ż, jest narysowany ręcznie
  piksel po pikselu w `tools/pixel_font.py` (siatka 12 wierszy: strefa ogonków i kresek
  nad literą, wersaliki 7 px, opadające 2 px). Skrypt składa z tego plik TTF, w którym jeden
  piksel czcionki to jeden kwadrat, więc w rozmiarze 12 rysuje się 1:1, a w 24 dokładnie 2×.
  Licencja SIL Open Font License 1.1 (`assets/fonts/OFL-RevPixel.txt`).
- [Press Start 2P](https://fonts.google.com/specimen/Press+Start+2P) — cyfry na wyświetlaczach,
  SIL Open Font License 1.1 (`assets/fonts/OFL-PressStart2P.txt`).
- [Jersey 10](https://fonts.google.com/specimen/Jersey+10) — tylko do narysowania napisu
  REV GARAGE w logo (leży w `tools/fonts/`, nie trafia do gry), SIL Open Font License 1.1
  (`tools/fonts/OFL-Jersey10.txt`).

Czcionki importowane są bez wygładzania i bez hintingu. Używaj rozmiarów będących
wielokrotnością 12 (12, 24, 36), żeby piksele zostały ostre.

## Wersja Web (testy na iPhonie)

Preset eksportu **Web** (`export_presets.cfg`):

- renderer **Compatibility** (WebGL 2 — działa w Safari na iOS 15+),
- eksport **jednowątkowy** (`variant/thread_support=false`) — nie wymaga `SharedArrayBuffer`
  ani nagłówków COOP/COEP, więc działa na zwykłym hostingu statycznym (Cloudflare Pages),
- sterowanie **dotykiem** z obsługą wielu palców (pedały i przyciski biegów),
- własny szablon strony **`web/shell.html`** (`html/custom_html_shell`):
  - **rozmiar gry liczy strona**: canvas ma `position: fixed` i dokładnie rozmiar widocznego
    obszaru (najmniejsza z miar: okno, `100dvh`, `window.visualViewport`), liczony przy obrocie,
    pokazaniu i schowaniu pasków Safari, zmianie okna i dodatkowo co 0,5 s; Godot ma
    `html/canvas_resize_policy=0` i tylko odczytuje rozmiar canvasu,
  - strona się nie przewija ani nie powiększa (Safari ignoruje `user-scalable=no`, więc gesty
    powiększania są blokowane osobno, a `maximum-scale=1` wyłącza powiększanie po obrocie),
  - bezpieczne strefy ekranu (`env(safe-area-inset-*)`, wcięcie na kamerę i pasek gestów)
    trafiają do gry jako `window.rgSafeArea`; `viewport-fit=cover` pozwala rysować tło na cały
    ekran, a przyciski i pedały omijają wcięcia,
  - plansza „Obróć telefon poziomo” na urządzeniach dotykowych w pionie (przeglądarka nie
    pozwala zablokować orientacji), tryb pełnoekranowy po *Udostępnij → Do ekranu początkowego*.

Budowanie lokalne (potrzebne szablony eksportu Godota 4.7.2, w edytorze:
*Editor → Manage Export Templates*):

```bash
mkdir -p build/web
godot --headless --path . --export-release "Web" build/web/index.html
python3 -m http.server 8000 --directory build/web    # http://localhost:8000
```

### Test układu w przeglądarkach

`tools/web_layout_test.js` (Node + Playwright) uruchamia eksport w **WebKit** (silnik Safari)
z emulacją iPhone'a 15 i iPada (poziomo, pionowo, obrót w obie strony i o 180°, paski Safari) oraz
w **Chromium** przy 16:9, 4:3 i 20:9. W każdym przypadku przechodzi menu → garaż → wyścig
(okno instrukcji przed pierwszym wyścigiem i OK, burnout, odliczanie, start i jazda do 3. biegu
ze zmianami biegów przy diodach) → pauza, dotykając przycisków
jak gracz, robi zrzuty i sprawdza: strona się nie przewija, gra
wypełnia dokładnie widoczny obszar bez czarnych pasów, w pionie widać planszę obrotu, a audyt
układu w grze nie zgłasza elementów poza ekranem ani poza bezpieczną strefą. Na ekranach
dotykowych każdy przycisk musi mieć co najmniej 44 px CSS wysokości (przyciski z samą ikoną
także szerokości), a pedały i przyciski biegów co najmniej 44×44 px CSS.

```bash
npx playwright install chromium webkit   # raz (WebKit potrzebuje też: npx playwright install-deps webkit)
node tools/web_layout_test.js build/web /tmp/zrzuty_web          # wszystkie scenariusze
node tools/web_layout_test.js build/web /tmp/zrzuty_web iphone   # tylko te z „iphone” w nazwie
```

Test otwiera grę z `?rgtest` w adresie: wtedy gra podaje stronie położenie przycisków i pedałów,
wynik audytu i stan wyścigu (faza, bieg, prędkość, obroty; `scripts/ui/web_test_hook.gd`). `?rgsafe=lewo,góra,prawo,dół` (px CSS) udaje wcięcia
telefonu. Zwykły gracz tych parametrów nie używa.

Zrzuty z testu (WebKit, emulacja iPhone'a 15 z wcięciem na kamerę i iPada):

![Wersja Web na iPhonie 15](docs/zrzut_web_iphone.png)

![Wersja Web na iPadzie](docs/zrzut_web_ipad.png)

### Cloudflare Pages (automatycznie)

Workflow `.github/workflows/web.yml` po **każdym pushu** (na dowolną gałąź): pobiera
Godota 4.7.2 i jednowątkowy szablon Web (z pamięcią podręczną), importuje zasoby, uruchamia
testy logiki i eksportuje grę. Wersja z gałęzi **main** trafia na **Cloudflare Pages**
(projekt `rev-garage`; przy pierwszym wdrożeniu workflow sam zakłada projekt). Link do gry
jest na górze tego pliku i w podsumowaniu każdego uruchomienia workflow (zakładka *Actions*).

Workflow potrzebuje dwóch sekretów repozytorium (*Settings → Secrets and variables → Actions*):

| Sekret | Co to jest |
|---|---|
| `CLOUDFLARE_API_TOKEN` | token API Cloudflare z jednym uprawnieniem: *Account → Cloudflare Pages → Edit* |
| `CLOUDFLARE_ACCOUNT_ID` | identyfikator konta Cloudflare (*Account ID*) |

Bez sekretów gra się buduje i testuje, ale nie trafia na Cloudflare (w *Actions* widać
ostrzeżenie). Token wpisuje się tylko w GitHub Secrets: nie wklejaj go do plików, czatu
ani commitów. Workflow publikuje wyłącznie pliki `index.*` z eksportu (inne pliki w `build/web`
zatrzymują publikację), a po tej kontroli dokłada strony `web/prywatnosc.html`, `web/usun-konto.html`
i `firebase-config.json` (kopia publicznej konfiguracji z `config/firebase.json` dla strony
usuwania konta). Przed budowaniem sprawdza `config/firebase.json` (`tools/check_firebase_config.py`):
poprawny JSON, tylko znane pola, żadnych kluczy prywatnych.

Cloudflare Pages przyjmuje pliki do 25 MiB, a silnik gry (`index.wasm`) ma ok. 38 MiB.
Dlatego workflow kopiuje eksport do `build/cloudflare` i tnie tam za duże pliki na części
(`tools/split_web_build.py`: `index.0.wasm`, `index.1.wasm`; lista części trafia do `index.html`).
Strona pobiera części i skleja je w przeglądarce (skrypt w szablonie `web/shell.html`).
Bez listy części, np. przy eksporcie lokalnym albo na innym hostingu, gra wczytuje się jak zwykle.

Na czas przenosin gra trafia też na GitHub Pages (https://mfxpl123.github.io/Rev-Garage/);
ta publikacja zostanie wyłączona po sprawdzeniu wersji na Cloudflare.

## Logowanie i zapis w chmurze (Firebase)

![Okno konta po zalogowaniu w Safari (emulacja iPhone'a 15)](docs/zrzut_web_konto_iphone.png)

**Jak to działa.** Gra działa bez konta (gość, zapis tylko na urządzeniu). Logowanie jest dobrowolne:
przycisk w *Opcje → Konto* albo jednorazowa propozycja po pierwszej wygranej („Zapisz postęp
w chmurze, żeby nie stracić go przy zmianie telefonu”). Po zalogowaniu gra sama wysyła postęp
(po wyścigu, po zakupie, przy wyjściu z gry albo schowaniu karty), a na nowym urządzeniu go pobiera.
Gdy na urządzeniu i w chmurze są różne postępy, gra pokazuje oba (gotówka, wyścigi, auta z rekordami,
czas zapisu) i gracz wybiera, który zostaje; drugi zostaje na urządzeniu w kopii zapasowej.

**Dlaczego Firebase Authentication + Cloud Firestore i takie rozwiązanie:**

- **Jeden kod zapisu na Web, Androida i iOS.** Gra rozmawia z Firebase przez zwykłe zapytania HTTPS
  (REST) z GDScriptu (`scripts/autoload/cloud_save.gd`). To działa tak samo w przeglądarce
  i w aplikacjach, bez wtyczki Firebase do Godota (takie wtyczki są nieoficjalne i często nie nadążają
  za wersjami Godota i platformami).
- **Osobno na każdej platformie jest tylko okno wyboru konta.** W wersji Web otwiera je oficjalna
  biblioteka Firebase w stronie (`web/shell.html`). Na Androidzie i iOS zrobi to później mała wtyczka
  z systemowym logowaniem Google (a potem Apple i Facebook). Wtyczka oddaje grze token, a gra
  loguje się nim do Firebase (`CloudSave.sign_in_with_idp`). Dalej wszystko działa tak samo.
- **Zapis jest przypisany do konta Firebase, nie do Google.** Dokument `saves/{uid}` ma identyfikator
  konta Firebase. Facebook i Apple dochodzą jako kolejne sposoby logowania (wpis w `PROVIDERS`
  i przycisk), bez zmian w zapisie. Firebase potrafi też połączyć kilka sposobów logowania z jednym kontem.
- **Okno logowania (popup), a nie przekierowanie.** Safari blokuje dane innych witryn, przez co
  logowanie z przekierowaniem bywa zepsute. Okno otwiera się od razu w obsłudze dotknięcia
  przycisku, więc Safari go nie blokuje.
- **Bezpieczeństwo:** reguły Firestore (`firebase/firestore.rules`) pozwalają każdemu graczowi czytać,
  zapisywać i usuwać tylko własny dokument (`saves/{uid}`) i tylko ze znanymi polami. Zapis ma
  warunek wersji, więc dwa telefony nie nadpiszą sobie postępu po cichu. Klucz API z konfiguracji
  nie jest tajny (trafia do każdej gry), a dostęp pilnują reguły i lista domen logowania.

### Co zrobić w konsoli Firebase (krok po kroku)

Potrzebujesz tylko konta Google. Darmowy plan Spark wystarczy. Nazwy przycisków są takie, jak
w angielskiej wersji konsoli; po polsku mogą się trochę różnić.

1. **Projekt.** Wejdź na https://console.firebase.google.com i kliknij **Create a project**
   (Utwórz projekt). Nazwa: `Rev Garage`. Google Analytics: **wyłącz** (gra go nie używa,
   a polityka prywatności mówi, że nie ma analityki). Kliknij **Create project** i poczekaj.
2. **Aplikacja Web.** Na stronie projektu kliknij ikonę **`</>`** (Web). Pseudonim aplikacji: `Rev Garage Web`.
   **Nie** zaznaczaj Firebase Hosting (gra jest na Cloudflare Pages). Kliknij **Register app**.
   Pokaże się kod z `firebaseConfig`: zostaw tę kartę otwartą (te same dane są później w
   *Project settings → General → Your apps*).
3. **Logowanie Google.** Menu po lewej: **Build → Authentication → Get started**. Zakładka
   **Sign-in method** → **Google** → przełącznik **Enable**. *Project support email*: wybierz swój
   adres (widzą go gracze w oknie zgody Google). Kliknij **Save**.
4. **Nazwa w oknie Google.** Koło zębate → **Project settings → General → Public-facing name**:
   `Rev Garage` (gracz zobaczy „Zaloguj się w aplikacji Rev Garage”).
5. **Domena gry.** **Authentication → Settings → Authorized domains → Add domain**:
   `rev-garage.pages.dev` → **Add**. (`localhost` i domena projektu są już na liście.)
6. **Baza danych.** **Build → Firestore Database → Create database**. Gdy konsola zapyta o wersję,
   wybierz **Standard**. Identyfikator bazy: zostaw `(default)`. Lokalizacja: **`europe-central2` (Warszawa)**.
   Lokalizacji nie da się potem zmienić, a polityka prywatności mówi o centrum danych w UE.
   Tryb: **Start in production mode** → **Create**.
7. **Reguły bezpieczeństwa.** W Firestore zakładka **Rules**: usuń cały tekst i wklej zawartość pliku
   [`firebase/firestore.rules`](firebase/firestore.rules) z tego repozytorium (na GitHubie przycisk
   *Copy raw file*). Kliknij **Publish**.
8. **Konfiguracja w grze.** Na GitHubie otwórz [`config/firebase.json`](config/firebase.json), kliknij
   ołówek (*Edit this file*) i wpisz w cudzysłowach cztery wartości z kroku 2: `apiKey`,
   `authDomain`, `projectId`, `appId`. Kliknij **Commit changes** (gałąź `main`). Workflow sprawdzi
   plik i opublikuje grę (ok. 5 minut, zakładka *Actions*).

   ```json
   {
   	"apiKey": "AIza…",
   	"authDomain": "twoj-projekt.firebaseapp.com",
   	"projectId": "twoj-projekt",
   	"appId": "1:123456789:web:abc123"
   }
   ```

**Nie wklejaj nigdzie (ani do tego pliku, ani do czatu) haseł ani kluczy prywatnych.** Gra potrzebuje
tylko tych czterech publicznych wartości. Plik konta usługi (*service account*, JSON z `private_key`)
nie jest do niczego potrzebny; workflow zatrzyma build, jeśli ktoś wklei go do `config/firebase.json`.
Pusty plik wyłącza logowanie (gra działa jak dotąd, tylko jako gość).

Gdzie widać dane: **Authentication → Users** (konta: e-mail, sposób logowania, daty),
**Firestore Database → Data → saves** (jeden dokument na gracza, nazwany identyfikatorem konta).

### Test logowania na iPhonie w Safari

1. Poczekaj, aż workflow po zmianie `config/firebase.json` skończy się na zielono.
2. Otwórz w Safari **https://rev-garage.pages.dev** (główny adres; adresy podglądu
   `https://<hash>.rev-garage.pages.dev` nie są na liście domen logowania). Obróć telefon poziomo.
3. **Opcje → Konto → ZALOGUJ SIĘ → ZALOGUJ PRZEZ GOOGLE.** Safari otworzy nową kartę z wyborem
   konta Google; wybierz konto i potwierdź. Karta sama się zamknie, a gra pokaże „Zalogowano: …”
   i przycisk **ZALOGOWANO**. Okno konta pokaże e-mail i „Postęp zapisany w chmurze: data”.
   - Jeśli gra napisze, że przeglądarka zablokowała okno, dotknij przycisku jeszcze raz. Wyłączanie
     blokady okien w *Ustawienia → Safari* nie powinno być potrzebne.
   - Zamiast Opcji możesz wygrać pierwszy wyścig na świeżej grze: po wygranej pojawi się propozycja
     zapisu w chmurze (tylko raz).
4. **Automatyczny zapis:** przejedź wyścig albo kup część i otwórz *Opcje → Konto*: czas zapisu
   się zmieni. W konsoli Firebase (*Firestore → saves*) widać dokument z postępem.
5. **Drugie urządzenie:** otwórz grę na komputerze albo w prywatnej karcie Safari i zaloguj się tym
   samym kontem. Gra wczyta postęp z chmury („Wczytano postęp z chmury”).
6. **Wybór postępu:** w prywatnej karcie zagraj chwilę jako gość (np. jeden wyścig), potem się zaloguj.
   Gra pokaże oba postępy obok siebie; wybierz, który zostaje.
7. **Wyloguj** (postęp zostaje na telefonie) i **Usuń konto i dane** (*USUŃ* w potwierdzeniu).
   Jeśli logowanie było dawniej niż kilka minut temu, Google wymaga ponownego logowania: gra poprosi
   o nie i dokończy usuwanie. Strona https://rev-garage.pages.dev/usun-konto.html robi to samo bez gry.

### Gdy coś nie działa

| Komunikat albo objaw | Co zrobić |
|---|---|
| W okienku konta: „Logowanie nie jest jeszcze skonfigurowane” | `config/firebase.json` jest pusty albo niepełny (krok 8); workflow pokazuje to w logu kroku *Kontrola konfiguracji Firebase*. |
| „Ta strona nie jest na liście domen logowania w Firebase” | Krok 5; sprawdź, czy grasz na głównym adresie, a nie na adresie podglądu. |
| „Logowanie tym kontem jest wyłączone w konsoli Firebase” | Krok 3 (Google: *Enable*). |
| „Chmura odrzuciła zapis (reguły Firestore)” | Krok 7: reguły z repozytorium nie są opublikowane albo zmieniono je ręcznie. |
| „Nie udało się wczytać logowania” | Brak internetu albo zablokowany adres `www.gstatic.com` (np. przez blokadę treści); odśwież stronę. |
| Okno Google otwiera się i zamyka bez logowania | Wyłącz na chwilę blokadę treści w Safari dla tej strony i spróbuj ponownie. |

**Później:** na Androidzie i iOS wystarczy wtyczka z systemowym oknem logowania (Google, Apple,
Facebook), która przekaże token do `CloudSave.sign_in_with_idp()`. Zapis, synchronizacja, wybór
postępu i usuwanie konta są już gotowe. Przed wydaniem w Google Play dopisz w polityce prywatności
(`web/prywatnosc.html`, rozdział 1) adres e-mail do kontaktu.

## Kupione grafiki (`assets/licensed/`)

Do folderu `assets/licensed/` trafiają kupione grafiki, których licencja zabrania publicznego
udostępniania surowych plików. Zasady:

- **Grafiki z `assets/licensed/` nie mogą trafić do żadnego publicznego miejsca**: publicznego
  repozytorium ani forka, gista, zgłoszenia (issue) czy komentarza, czatu, forum, artefaktu,
  strony internetowej (także jako osobne pliki obok gry), paczki z zasobami.
- Repozytorium musi być **prywatne**, dopóki w `assets/licensed/` są kupione pliki.
  Zmiana na publiczne wymaga najpierw usunięcia ich także z historii gita.
- W grze (wersja Web, APK) grafiki są tylko wewnątrz spakowanego pliku gry (`index.pck`).
  Taki plik da się rozpakować, więc licencja musi pozwalać na użycie grafik w opublikowanej grze
  (zwykle pozwala; zabrania rozpowszechniania samych plików).
- W `assets/licensed/` trzymaj tylko pliki używane w grze: eksport Web dołącza do gry wszystkie
  zasoby projektu. Całe paczki, pliki źródłowe (np. PSD) i nieużywane grafiki odkładaj do
  `assets/licensed/zrodla/`: ten folder ma plik `.gdignore`, więc Godot go pomija i nic z niego
  nie trafia do gry.
- Każdą paczkę wpisz do spisu w `assets/licensed/README.md` (skąd, licencja, data zakupu).
- Generator (`tools/generate_sprites.py`) nie tworzy ani nie zmienia kupionych grafik.
- Workflow zatrzymuje build, jeśli repozytorium jest publiczne, a w `assets/licensed/` leżą
  kupione pliki (ostatnia linia obrony, gdy ktoś zmieni widoczność repozytorium).

## Instalacja na iPhonie (bez App Store, darmowe Apple ID)

Gra trafia na własnego iPhone'a przez kabel z Maca. Wystarczy darmowe Apple ID (w Xcode nazywa
się to **Personal Team**), bez płatnego konta dewelopera.

Ograniczenia darmowego konta:
- aplikacja działa **7 dni**, potem trzeba ją odnowić (krok 9; zapis gry zostaje);
- najwyżej 3 własne aplikacje naraz na jednym iPhonie.

**Co jest w projekcie:** preset eksportu **iOS** w `export_presets.cfg`:
- Godot tworzy projekt Xcode w `build/ios/` (opcja „Export Project Only”), a podpisuje
  i instaluje go Xcode;
- identyfikator `com.revgarage.game`, iPhone i iPad, iOS 15 lub nowszy;
- podpis automatyczny certyfikatem **Apple Development** (jedyny dostępny na darmowym koncie);
- orientacja pozioma w obie strony (ustawienie projektu: obraca się razem z telefonem);
- ikona z generatora grafik: `platform/ios/app_icon_1024.png`; ekran główny iPhone'a dostaje
  ostre wersje 180 i 120 px (`app_icon_180.png`, `app_icon_120.png`).

### 1. Xcode

1. Na Macu otwórz **App Store**, wyszukaj **Xcode** i kliknij **Pobierz** (to duży program,
   pobieranie potrwa).
2. Uruchom Xcode. Zaakceptuj licencję i pozwól doinstalować dodatkowe składniki.
3. Gdy Xcode zapyta o platformy, zaznacz **iOS** i kliknij **Download & Install**.
   Jeśli nie zapytał: menu **Xcode → Settings… → Components** i przy **iOS** kliknij **Get**.

### 2. Apple ID w Xcode i numer zespołu (Team ID)

1. **Xcode → Settings… → Accounts**, w lewym dolnym rogu **+** → **Apple ID** → zaloguj się.
   Na liście pojawi się zespół „Twoje Imię (Personal Team)”.
2. Zaznacz ten zespół i kliknij **Manage Certificates…**, potem **+** → **Apple Development**,
   na końcu **Done**.
3. Odczytaj numer zespołu:
   - otwórz program **Dostęp do pęku kluczy** (Spotlight: ⌘ + spacja, wpisz „pęk kluczy”);
   - wejdź w **Logowanie → Moje certyfikaty**;
   - kliknij dwa razy certyfikat **Apple Development: …**;
   - rozwiń **Szczegóły** i znajdź pole **Jednostka organizacyjna** (Organizational Unit);
   - zapisz te 10 znaków (np. `AB12CD34EF`): to Twój **Team ID**.

   Uwaga: znaki w nawiasie w nazwie certyfikatu to nie jest Team ID.

### 3. Godot 4.7.2 i szablony eksportu

1. Pobierz **Godot 4.7.2** dla macOS (wersja zwykła, nie .NET) ze strony
   https://godotengine.org/download/archive/ i przeciągnij **Godot.app** do folderu
   **Aplikacje**. Wersja musi być ta sama co w projekcie (4.7.2).
2. Uruchom Godota. Jeśli macOS go zablokuje: **Ustawienia systemowe → Prywatność i ochrona**,
   na dole **Otwórz mimo to**.
3. Pobierz projekt z GitHuba. Najprościej programem **GitHub Desktop**
   (https://desktop.github.com):
   - zaloguj się, **File → Clone repository…** → `mfxpl123/Rev-Garage` → **Clone**;
   - przy następnych zmianach w projekcie kliknij **Fetch origin**, a potem **Pull origin**.
4. W Godocie (okno listy projektów): **Import** → wskaż plik `project.godot` z pobranego
   folderu → **Import** (lub **Import & Edit**). Pierwsze otwarcie trwa chwilę.
5. Zainstaluj szablony eksportu (jednorazowo, ok. 1,3 GB):
   - menu **Editor → Manage Export Templates…** (po polsku: **Edytor → Zarządzaj szablonami
     eksportu…**);
   - kliknij **Download and Install**.

### 4. Eksport z Godota do projektu Xcode

1. Menu **Project → Export…** (**Projekt → Eksportuj…**) i wybierz z listy preset **iOS**.
2. W polu **App Store Team ID** wpisz Team ID z kroku 2. Godot zapamięta go na tym Macu.
3. Kliknij **Export Project…** (**Eksportuj projekt…**):
   - folder i nazwa są już wpisane: `build/ios/RevGarage.ipa`;
   - **odznacz** „Export With Debug” (gra działa wtedy płynniej);
   - kliknij **Save** (Zapisz).
4. W folderze projektu, w `build/ios/`, pojawi się **RevGarage.xcodeproj**. Przy kolejnych
   eksportach Godot podmienia go sam.

### 5. Tryb dewelopera na iPhonie

1. Podłącz iPhone'a kablem do Maca i odblokuj go. Na pytanie „Zaufać temu komputerowi?”
   stuknij **Zaufaj** i wpisz kod.
2. Na iPhonie: **Ustawienia → Prywatność i ochrona → Tryb dewelopera** (na samym dole) →
   włącz → **Uruchom ponownie**. Po restarcie potwierdź **Włącz** i wpisz kod.

   Opcja „Tryb dewelopera” pojawia się dopiero wtedy, gdy iPhone był podłączony do Maca
   z Xcode. Jeśli jej nie ma, zrób najpierw krok 6 do końca i wróć tutaj.

### 6. Podpisanie w Xcode (Personal Team)

1. Kliknij dwa razy `build/ios/RevGarage.xcodeproj`: otworzy się Xcode.
2. W lewej kolumnie kliknij niebieską ikonę **RevGarage** (na samej górze).
3. Na środku, pod **TARGETS**, wybierz **RevGarage**, a potem kartę **Signing & Capabilities**.
4. Zaznacz **Automatically manage signing**. W polu **Team** wybierz
   „Twoje Imię (Personal Team)”.
5. Jeśli pod spodem pojawi się czerwony błąd, że identyfikator `com.revgarage.game` jest zajęty
   (`Failed Registering Bundle Identifier`):
   - w Godocie zmień w presecie iOS **Bundle Identifier** na własny, np.
     `com.revgarage.game.twojeimie` (małe litery, bez spacji i polskich znaków);
   - wyeksportuj jeszcze raz (krok 4).

### 7. Instalacja przez kabel

1. U góry okna Xcode, obok nazwy **RevGarage**, wybierz z listy swojego iPhone'a
   (nie symulator). Za pierwszym razem Xcode przygotowuje telefon kilka minut
   („Preparing iPhone…”): poczekaj.
2. Kliknij **▶** (Run) albo naciśnij **⌘R**. Xcode zbuduje grę i zainstaluje ją na iPhonie.
3. Za pierwszym razem iPhone pokaże „Niezaufany deweloper”. Wtedy:
   - **Ustawienia → Ogólne → VPN i zarządzanie urządzeniem**;
   - w części **Aplikacja deweloperska** stuknij swoje Apple ID;
   - stuknij **Zaufaj „Apple Development: …”** → **Zaufaj**.

   Potem uruchom grę ikoną Rev Garage albo jeszcze raz **▶** w Xcode.
4. Gdy gra działa, możesz kliknąć **■** (Stop) w Xcode i odłączyć kabel: gra zostaje
   na iPhonie i uruchamia się z ekranu głównego.

### 8. Nowa wersja gry

1. Zaktualizuj projekt w GitHub Desktop (**Fetch origin**, potem **Pull origin**).
2. Wyeksportuj z Godota (krok 4; Team ID jest już wpisany).
3. Podłącz iPhone'a i kliknij **▶** w Xcode. Jeśli Xcode zapyta, czy wczytać zmieniony projekt
   z dysku, wybierz **Read From Disk**.

Gra nadpisuje się, a zapis postępu zostaje.

### 9. Odnowienie po 7 dniach

Po 7 dniach gra przestaje się uruchamiać (iPhone pisze, że aplikacja nie jest już dostępna albo
nie można jej zweryfikować). **Nie usuwaj jej**: usunięcie kasuje zapis gry. Odnowienie:

1. Podłącz iPhone'a kablem do Maca.
2. Otwórz w Xcode `build/ios/RevGarage.xcodeproj` (albo **File → Open Recent**).
3. Wybierz iPhone'a u góry okna i kliknij **▶**.

Nie trzeba eksportować z Godota ponownie, chyba że chcesz nową wersję gry (krok 8). Po odnowieniu
gra działa kolejne 7 dni, z zachowanym postępem.

### Gdy coś nie działa

| Komunikat | Co zrobić |
|---|---|
| Godot: „App Store Team ID not specified” | wpisz Team ID w presecie iOS (krok 4) |
| Godot: „No export template found” | zainstaluj szablony eksportu (krok 3) |
| Xcode: „Failed Registering Bundle Identifier” | zmień Bundle Identifier na własny (krok 6) |
| Xcode: „Developer Mode disabled” | włącz Tryb dewelopera (krok 5) |
| Xcode: „conflicting provisioning settings” / „Apple Distribution” | w Xcode: **Build Settings**, wyszukaj „Code Signing Identity” i ustaw **Apple Development** (preset już to ustawia, więc nie powinno się zdarzyć) |
| Xcode: „…has reached the maximum number of apps” / limit 3 aplikacji | usuń z iPhone'a inną aplikację zainstalowaną z Xcode |
| iPhone: „Niezaufany deweloper” | zaufaj certyfikatowi (krok 7) |
| Xcode nie widzi iPhone'a | odblokuj telefon, stuknij **Zaufaj**, spróbuj innego kabla |

## Budowanie APK

Instrukcja (preset eksportu Android: pakiet `com.revgarage.game`, orientacja pozioma,
min SDK 24, podpisywanie i instalacja przez `adb`) zostanie dodana w etapie 7.
