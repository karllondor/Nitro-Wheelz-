# Nitro Wheelz · przegląd warsztatu, garażu i Drift Park

Kod do przeglądu powstał na gałęzi `feat/v0165-ui-v2-creative-tools` od `9ce548c1b9cae69a3e5b06ecf9cf6c288d580bfb`. Ostatni commit kodu to `d60848141226a1aa215931ce0983b7044c6a08c8`. Podstawą zrzutów jest `b72ce1331fcf54b176c48276639e412e143508c4`. Po przywróceniu wielokropków w przyciskach Open i Save As ponownie zarejestrowano Node Editor. Manifest podaje commit dla każdego obrazu. Wspólną bazą Task 01 pozostaje zatwierdzony `650760cd585efb0309b6bcb65b61f2440a2524ef`.

[Pobierz paczkę z galerią](nitro-wheelz-okna.zip) · [Podgląd sześciu ekranów](przeglad.jpg) · [Zapis testów](verification.txt)

Po rozpakowaniu otwórz `index.html`. Galeria zawiera 65 widoków w dwóch orientacjach, 32 obrazy sprzed korekty i 12 zatwierdzonych wizualizacji.

## Obszar mapy

Procent całego okna wyliczono z prostokąta mapy w działającym Godocie. Pomiary dotyczą zwykłego widoku budowy. Na mapie mieszczą się także małe przyciski nawigacji. W pionie symulowano wcięcia po 54 i 42 jednostki projektowe u góry i dołu. Powierzchnia paneli sięga krawędzi okna, a przyciski pozostają w bezpiecznym obszarze.

| Okno | Node Editor przed | Node Editor teraz | Terrain Builder przed | Terrain Builder teraz |
| --- | ---: | ---: | ---: | ---: |
| 720 × 1280 | 39,2% | 72,2% | 43,0% | 70,6% |
| 1080 × 2340 | 50,1% | 77,2% | 53,2% | 75,9% |
| 1280 × 720 | 43,4% | 71,4% | 46,2% | 71,7% |
| 800 × 600 | 35,6% | 72,5% | 38,4% | 72,8% |

## Ekrany do obejrzenia

- **Node Editor.** Górna belka zawiera nazwę edytora i toru oraz New, Back i Help. Pierwszy rząd pod mapą zawiera dodanie węzła, usunięcie zaznaczonego węzła, Undo, Redo i kosz. Kosz wymaga potwierdzenia i czyści bieżący szkic. Undo odzyskuje poprzednią geometrię. Drugi rząd zmienia start, kierunek i wygładzenie, a trzeci obsługuje pliki i jazdę. Osobny kolor mapy i obrysu pokazuje wynik walidacji. Pod mapą są liczba węzłów i długość wyliczonej krzywej. Help podaje szczegóły walidacji. Na telefonie działają gest dwoma palcami i Fit, na PC również przyciski przybliżenia.
- **Terrain Builder.** Draw, Erase, Undo, Redo i Clear zajmują jeden rząd. Ręka i Fit działają na mapie. Drugi rząd przełącza istniejące tryby Practice, Club Event i Pro Event oraz otwartą drogę lub zamknięty tor. Details daje dostęp do zamknięcia pętli, osobnego wyboru nawierzchni i informacji o trasie. Pozostały Auto, View i pięć akcji plików oraz jazdy. Gotowość toru nadal decyduje o dostępności jazdy i zapisu.
- **Garage, Livery Editor, Tuning & Upgrades.** Jeden obraz garażu stanowi tło za interfejsem, rzeczywistym modelem i odbiciem. Podgląd dziedziczy kolor lakieru i koła wybranego auta. Obrót zachowuje stałą ogniskową i wraca po puszczeniu.
- **Main Menu.** Auto można obracać myszą lub palcem. Galeria pokazuje pozycję spoczynkową, obrót oraz powrót. Track Builder otrzymał ilustrację Drift Park, Multiplayer ilustrację Buildera, a Drift Park ilustrację Multiplayer.
- **Drift Park.** Ekran powitalny, opisy sterowania i lekcje korzystają z angielskich tekstów. Grafitowy panel i złote akcenty pochodzą z systemu UI 2.0. Oznaczenia odnoszą się do faktycznych kontrolek jazdy.
- **Multiplayer.** W Ready Room gospodarz i gość widzą swoje auta, tor, porę dnia, gotowość i wyjście. Widok czterech kart jest próbą skalowania interfejsu. Sesja sieciowa gry obsługuje dwóch graczy. Nowe ikony świtu, dnia, złotej godziny i nocy pochodzą z jednego zestawu SVG współdzielonego z wyborem oświetlenia w innych ekranach.

## Warunki kontroli

Godot 4.7.2, Linux x86_64, renderer OpenGL Compatibility, Mesa llvmpipe. Zrzuty powstały z lokalnymi profilami testowymi. W galerii oznaczono osobno zdjęcia z bieżącego przebiegu, wcześniejsze zrzuty oraz zatwierdzone wizualizacje. Manifest przypisuje każdemu obrazowi źródło i rozdzielczość. W eksporcie Linux przeszła ścieżka od Welcome przez Freestyle, wyścig, restart i Drift Park wraz z wyborem pory dnia. W pierwszych próbach automatyzacja przekroczyła czas rozpoznania napisów Freestyle i Golden Hour. Powtórka odczytała wybór oświetlenia bezpośrednio z jego panelu. Część sesji z wyjściem dźwięku Dummy zgłosiła przy zamykaniu referencje do muzyki `night_drift.ogg`.

Testów na fizycznym telefonie z Androidem, w eksporcie Windows, na kontrolerze Xbox i w przeglądarce mobilnej w tym przebiegu nie wykonano. Odbiór wizualny należy do właściciela.

Import projektu i 86 przypadków Godota przeszło w kilku przebiegach. Przeszło także 45 testów Pythona i trzy scenariusze LAN z zamianą ról. W równoległych próbach wystąpiły skok zdalnego auta do 1,19 m i pojedynczy błąd resetu rundy. Oba testy przeszły w oddzielnych przebiegach na końcowym kodzie przy zwykłych ustawieniach. W wyeksportowanej grze sprawdzono także wejście z głównego menu do obu edytorów myszą i klawiaturą.

## Nawigacja

Drift Now prowadzi do Freestyle, wyboru trasy i przygotowania jazdy. Drift Park prowadzi do lekcji oraz swobodnej jazdy w parku. Z Track Builder dostępne są My Tracks, Terrain Builder, edytor 3D, Node Editor i generowanie trasy. Ustawienia, Developer, Forest Lab oraz pozostałe widoki można przejrzeć w tej samej galerii. Career pozostaje koncepcją projektową.

## Pomiary menu w spoczynku

Porównanie obejmuje po 240 klatek na wersję i rozdzielczość. Wyniki pochodzą z renderera programowego pod obciążeniem równoległymi testami i z ograniczeniem 30 kl./s. Odzwierciedlają koszt tego środowiska. Rzeczywisty model i jego odbicie pozostają w pamięci. Bufory podglądu menu odświeżają się przy zmianie kadru lub kąta.

| Okno | Wersja | Mediana / 95. percentyl, ms | Maks. wywołań rysowania | Pamięć tekstur, MiB |
| --- | --- | ---: | ---: | ---: |
| 720 × 1280 | Poprzednia | 66,6 / 96,9 | 80 | 40,1 |
| 720 × 1280 | Obecna | 99,2 / 145,0 | 81 | 73,3 |
| 1280 × 720 | Poprzednia | 34,5 / 56,8 | 124 | 39,9 |
| 1280 × 720 | Obecna | 40,6 / 89,0 | 125 | 65,9 |
