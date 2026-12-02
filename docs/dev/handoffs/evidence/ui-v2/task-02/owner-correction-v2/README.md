# Nitro Wheelz · korekta właściciela v2

Gałąź `feat/v0165-ui-v2-creative-tools`, zadanie #96, draft PR #98. Czysty stan początkowy `bcb6cc37114e2a438f56f82a9356156047d2ee33`. Zatwierdzona baza Task 01 i baza PR to `650760cd585efb0309b6bcb65b61f2440a2524ef`. Kod interfejsu w `dc63519e52a3fa4a4ba7c8909041a28a03ce45f9`. Ostatnia aktualizacja testów w `be10390cfecf9f808ea41addc79f28d2d8c2239d`. Końcowy commit dokumentacji wskazuje Git w historii tego katalogu.

[Pobierz galerię i otwórz index.html](nitro-wheelz-korekta-v2.zip). Każdy obraz ma opis, rozdzielczość i pochodzenie w pliku manifest.json. Galeria zawiera referencje właściciela, stan z poprzedniego PR oraz nowe obrazy z gry. Dla obu edytorów zawiera dodatkowo zdjęcie starszego układu z bezpośrednimi narzędziami. Pozycje obrazów z tego samego klastra UI mogły być zarejestrowane na różnych commitach implementacji. Nie zmienia to danych ani geometrii scen pokazanych w porównaniu.

## Źródła

- Archiwum właściciela w repozytorium, `global-consistency/nitro-wheelz-ui-porownanie.zip`. Stan „po” w tym archiwum jest punktem „przed” bieżącej korekty. Starszy układ porównano również z implementacją `37045af`.
- Referencje portretowe Main, Garage i Track Select oraz PC z `design/ui-ux-v2` w `6b147a9a31b56a4d3cfe3da56d088580616c6dcc`, w tym `sprint-03/05-pc-track-builder.png`. Lokalne katalogi właściciela pod `/home/karll/NITRO Wheelz/` były niedostępne. Odpowiednikami użytymi do audytu były pliki z gałęzi design, handoff Task 01, PR #95, specyfikacja Task 02 i archiwum przeglądu.
- Weryfikacja funkcji obejmowała połączenia sygnałów w kodzie oraz sceny Godota. Dokumenty projektowe z wcześniejszymi nazwami sekcji i makiety elementów przyszłych potraktowano jako materiał porównawczy.

## Nawigacja i kryteria przyjęcia

W oknie 720 × 1280 każdy z sześciu przycisków menu ma obszar interakcji szeroki na 591,75 px i wysoki na 88,33 px. Boczne marginesy mierzą po 64,13 px. Profil oraz ikona Developer mają wysokość dotyku 88 px. Kształt widocznej powierzchni jest węższy od prostokąta interakcji.

[Szybki podgląd Settings i Developer](settings-developer.jpg) · [Szybki podgląd edytorów](edytory.jpg)

| Obszar | Wynik w badanym zakresie |
|---|---|
| Menu główne | Sześć pozycji w kolejności DRIFT NOW, DRIFT PARK, GARAGE, MULTIPLAYER, TRACK BUILDER, SETTINGS. Menu portretowe zachowuje boczne marginesy, ilustracje i pełną wysokość obszarów dotyku. Zrzuty pokazują cały zestaw. Profil jest u góry po lewej, Developer pod okrągłą ikoną u góry po prawej. Na PC pozostaje Quit oraz informacyjna karta postępu Parku. |
| Freestyle | DRIFT NOW → FREESTYLE → wybór oficjalnego, własnego lub losowego toru, auta i pory → DRIFT → istniejąca sesja punktowana. Podsumowanie zawiera prawdziwe wyniki lokalne, czasy i gwiazdki. Wybór auta/toru z konfiguracji wraca do niej przed startem. |
| Drift Park | DRIFT PARK → lekcje lub FREE DRIVE. Postęp lekcji pozostaje niezależny od najlepszych wyników torów. |
| Garage | Bezramkowe miniatury pokazują nazwę pod autem. Wybrane auto ma złoty podpis i krótką linię. Flaga w szachownicę oznacza DRIFT. Przy wyborze auta dla innego ekranu przycisk SELECT wraca do wywołującego. Presety, paleta, obrót, koła i ustawienia tuningowe zachowują swoje wcześniejsze działanie. |
| Track Select i zarządzanie | Ukośne maski zdjęć, zachowane proporcje i gradient pokrywający całe zdjęcie. Przezroczystość przyciemnienia od lewej góry wynosi 0%, na początku pola mapy 40%, w prawym dolnym rogu 80%. Punkty odniesienia mapy to 62% szerokości i 38% wysokości. Schemat drogi rysuje się powyżej. Tory bez zdjęć nadal pokazują geometrię. TRACK BUILDER → MY TRACKS otwiera listę przy zapisach gracza. Oryginalne edytory, Rename, Delete, Trash i Restore zachowują identyfikatory. |
| Ładowanie | Pięć fabrycznych wyglądów i dodatkowy RYU-32 z lakierem i pasami w obu proporcjach. Auto i odbicie pochodzą z kamer podglądu garażu, są składane we wspólnych współrzędnych i kadrowane razem. Gotowe obrazy fabryczne są dostarczane z grą. Zmieniony wygląd ma osobny lokalny cache z wersjonowanym kluczem, odtwarzany asynchronicznie. Zimne ładowanie starego zapisu może zakończyć się przed uzyskaniem nowej klatki. Silnik zachowuje brandowany splash i dotychczasowy moment gotowości. |
| Welcome, Profile i Records | Dokładny nagłówek WELCOME DRIVE!, rzeczywista walidacja nazwy. Karta gracza i edytowalny avatar korzystają z istniejącego zapisu. Rekordy wyświetlają lokalnego kierowcę, pojazd, punkty i dostępne dane czasu/gwiazdek. Powrót zachowuje kontekst ekranu. |
| Settings i Developer | Wspólny motyw przycisków, pól i wyborów. Sound & Style, Graphics z jakością renderowania oraz Controls zachowują istniejące powiązania. Wszystkie trzy zakładki Settings miały 0 px pionowego przewijania przy 720×1280 i 1280×720. Developer zachowuje przewijanie długich sekcji, opcje techniczne oraz przycisk Back. |
| Pozostałe interfejsy | Galeria obejmuje 3D Tile Builder, Forest Lab / Tree Designer, Elevation Physics, diagnostykę kontrolera, Multiplayer, Join, pomoc hotspotu, hosta i gościa w Ready Room, pauzę, ustawienia w pauzie i wyniki. Okna przejmują odpowiednie stany wspólnego motywu. Zastosowano profile QA i zamaskowano adres hosta. |
| Kolory, fokus i branding | `NWTokens.SELECTION` wskazuje kolor gwiazd `REWARD #FFC542`. Wspólne przyciski zachowują grafit w spoczynku, ciemny ciepły wybór, wyraźniejszy stan nacisku i odrębny ciągły złoty fokus. NWTheme, NWNavButton, mobilne dialogi, selektory i starsze przyciski HUD Style wykorzystują ten język. Białe obwódki i pomarańczowe narożniki z poprzednich stanów zniknęły na sprawdzonych ekranach. Pozostały białe napisy, nieaktywne punkty toru i kolory próbek lakieru. Osobna preferencja koloru HUD pozostaje edytowalna. Zwykłe menu nie dostały dodatkowego logo. |
| Zakres i integracja | Nie zmieniano fizyki, punktacji, progresji, plików torów, generacji świata, protokołu LAN ani konfiguracji rendererów i cieni. PR #99 utrzymuje odrębny HUD i sterowanie. #100 i #101 prowadzą prace nad jakością i cieniami. Przy przyszłej integracji wymagają sprawdzenia współdzielonych styli i konfiguracji Settings. |

**Career pozostaje koncepcją.** Beginner Events, Club Events i Pro Events nie mają aktywnego wejścia kampanii. Istniejące ustawienia Practice / Club Event / Pro Event w Terrain Builder określają typ zdarzenia dla budowanej trasy. Lokalne rankingi, Park i sesje LAN zachowują własne znaczenie.

## Audyt czynności edytorów

Lokalizacja historyczna to układ z bezpośrednimi kontrolkami. Kolumna „przed v2” opisuje stan startowy tego PR. Testy ruszały na izolowanych profilach. `creative_tools_test` sprawdza również, czy widoczny przycisk mieści się w ekranie, zachowuje wymaganą wysokość i nie wchodzi w prostokąt gestów mapy.

| Edytor i rzeczywista czynność | Historycznie → przed v2 → po v2 | Obsługa i dowód |
|---|---|---|
| Node · wybór/przeciąganie, pan, pinch | Płótno → płótno → płótno pomiędzy narzędziami | `_start_touch`, `_drag_touch`, `_begin_pinch`, `_zoom_at`. Test geometrii i Creative Tools sprawdzają chwyt, przesunięcie i odrzucenie drugiego dotyku na UI. |
| Node · Add Node, Delete Node, Undo, Fit | Panel narzędzi → dolny rząd → bezpośrednie narzędzia | `_add_point`, `_delete_point`, `_undo`, `_fit_all`. Podpięte przyciski oraz testy geometrii, interakcji i routingu fokusu. |
| Node · Set Start, Reverse, Auto-Smooth, Zoom −/+ | Panel narzędzi → ROUTE → bezpośrednie narzędzia | `_set_start`, `_reverse`, `_auto_smooth`, `_zoom_out/in`. Test otwierania i geometrii weryfikuje początek, kierunek, poprawną i błędną krzywą. |
| Node · Open, Save, Save As, Start New, Rename, Drive | Pasek plików → FILES → widoczny pasek | `_request_open/save/save_as/new/rename`, `_drive`. Normalny przebieg wykonuje Save As, otwiera ten sam zapis, uruchamia jazdę i wraca do Edit Track. Testy magazynu i dialogów sprawdzają zmianę nazwy, kopię, blokadę nadpisania zmienionego pliku, chronioną trasę wbudowaną i odrzucenie niewłaściwej geometrii. |
| Node · Details, Help, Back | Właściwości i nagłówek → DETAILS i nagłówek → właściwości i nagłówek | `_toggle_inspector`, `_show_dialog("help")`, `_back`. Telefon przełącza właściwości, PC ma prawy panel. Anulowanie wyjścia z niezapisanej geometrii zachowuje szkic. |
| Terrain · kraj, krajobraz, generowanie ziarna, typ wydarzenia, Open, View, Draw Road | Setup → Setup → Setup | `_pick_country/landscape/event`, `_generate_pressed`, `_open_tracks`, `_cycle_view`, `_enter_build`. Test generatora i ścieżka nawigacyjna sprawdzają generację i wejście w edycję. |
| Terrain · Draw, Erase, Move, Undo, Fit, Clear | Bezpośrednie narzędzia → główny rząd, Clear w ROUTE → bezpośrednie narzędzia | `_set_draw`, `_set_erase`, `_toggle_pan`, `_undo`, `_fit`, `_clear`. Testy Terrain i dotyku sprawdzają kładzenie, kasowanie, cofanie oraz nawigację mapy. |
| Terrain · Route/Loop, Close, Auto, View | Bezpośredni panel → ROUTE → bezpośredni rząd / PC właściwości | `_toggle_topology`, `_close_loop`, `_auto`, `_cycle_view`. Testy terenu sprawdzają właściwy typ, trasę, ruch po mapie i bramki walidacji. |
| Terrain · Event, Surface, Details/Hide | Inspektor → DETAILS → widoczne domyślnie, HIDE na telefonie | `_cycle_event`, `_toggle_surface`, `_toggle_details`. Złożenie inspektora powiększa prostokąt gestów. Pozostałe narzędzia pozostają widoczne. Nagłówek pokazuje krajobraz i ziarno. |
| Terrain · Open, Save, Save As, Rename, Drive, Back | Pasek plików/nagłówek → FILES/nagłówek → pasek plików/nagłówek | `_open_tracks`, `_save`, `_request_save_as/rename`, `_drive`, `_back`. Testy store, terenu i macierzy integracji sprawdzają plik, teren, rekord, powrót i zapis szkicu. |
| Redo | Brak w Node. Starszy kod Terrain miał wewnętrzną obsługę i pozycję w grupie ROUTE. | Usunięto wejście z UI. Nie dodano operacji, skrótu ani sprawdzania działania przycisku Redo. |

Na telefonie oba edytory zaczynają się na górnej granicy bezpiecznego obszaru i kończą dolnym paskiem. Na PC narzędzia są po lewej, właściwości po prawej i pliki na dole. Większy obszar mapy w poprzedniej galerii wynikał z ukrycia podstawowych poleceń za kategoriami. Właściciel wskazał bezpośredni dostęp jako ważniejsze kryterium. Zdjęcia pokazują rozmiar tego kompromisu.

## Weryfikacja i ograniczenia

Godot 4.7.2, X11, Mesa llvmpipe. Pion jest emulowanym oknem z marginesem dla paska systemowego i gestów. Programowe testy klawiszy, fokusu i dotyku korzystają z istniejących zdarzeń Godota. Test host/guest łączy dwie lokalne strony przez loopback. Android na rzeczywistym telefonie, drugi fizyczny host LAN, fizyczny pad i interaktywna sesja Windows pozostają NOT RUN. Akceptacja wizualna należy do właściciela.


| Obszar przyjmujący gesty jako część całego okna | 720 × 1280 | 1280 × 720 |
|---|---:|---:|
| Node Editor, stan początkowy | 39,2% | 43,4% |
| Terrain Builder, edycja z widocznymi właściwościami | 43,0% | 46,2% |

Poprzedni układ z zamkniętymi grupami narzędzi dawał odpowiednio 63,1% i 70,2% dla Node oraz 59,6% i 62,9% dla Terrain. W nowym układzie jeden rząd pięciu operacji plikowych na telefonie daje w Terrain o 17,2 punktu procentowego więcej mapy niż pierwsza próba odtworzenia starszego układu. Bezpieczne marginesy telefonu i szerokości stref dotyku uwzględniono w pomiarze. Nie przywracano wcześniejszego celu 70–80% kosztem widoczności narzędzi.

## Odtworzenie testów

W katalogu repozytorium, z osobnym XDG_DATA_HOME dla każdej próby:

```sh
bash tools/run_godot_checks.sh
TEST_SIZE=720x1280 godot --headless --path game --script res://tests/creative_tools_test.gd
godot --headless --path game --script res://tests/creative_tools_navigation_test.gd
PERSIST_CHECK=read godot --headless --path game --script res://tests/creative_tools_navigation_test.gd
PYTHONPATH=tools python3 -m unittest discover -s tools -p 'test_*.py'
python3 tools/check_project.py --base-ref origin/main
```

Rozmiary testu Creative Tools to 720×1280, 1080×1920, 1080×2340, 1280×720, 1920×1080 i 800×600. Wszystkie sześć przeszło. Dodatkowo powtórzono test w 1024×768, 1366×768, 2560×1080 i 1440×3200, również z wynikiem PASS. Test restartu procesu odczytał zapisany turkusowy RYU z pasami i niezmieniony wygląd E30. Porównanie referencyjne obejmuje ścieżkę myszy, obsługę podstawowego fokusu, rozdzielenie dotyków interfejsu od mapy oraz prawdziwy zapis pod własną nazwą, konflikt przy zapisie, test drive i powrót. Pełne zrzuty w archiwum mają dwa rozmiary. W osobnym przebiegu potwierdzono, że Random Track wraca do Freestyle, wybór auta wraca do Parku, Back z My Tracks otwartego w edytorach wraca do Track Builder, a profil otwarty z Developer wraca do Developer. Treść porównania nie jest dowodem działania na urządzeniu mobilnym.

**Wynik lokalny.** Import i 86 przypadków repozytoryjnego zestawu Godota przeszły po aktualizacji starego oczekiwania testu Garage. Pierwszy przebieg zatrzymał się na tym teście, po czym wznowiono sprawdzanie od poprawionego przypadku. Testy LAN przeprowadzono w dwóch niezależnych procesach z zamianą ról. Zestawy Pythona przeszły łącznie 45 testów. Eksport Linux x86_64 uruchomiono przez X11. Test z prawdziwymi zdarzeniami myszy i klawiatury przeszedł od Welcome przez Freestyle, jazdę, restart i powrót do osobnego Drift Park, wraz z weryfikacją kamer, oświetlenia i hamowania. [Wyniki testów](verification.txt) · [Pomiary z eksportu Linux](linux-runtime.json)

Podczas jednej sesji zdjęciowej Creative Tools silnik po pomyślnym teście zgłosił przy zamykaniu dwa zasoby pozostające w użyciu. Powtórzony przebieg natywny z pełnym logiem zakończył się bez tego komunikatu. Przy szeregu wcześniejszych testów headless występowały również ostrzeżenia przy wyłączaniu silnika. Brak pomiaru na sprzętowym Androidzie nadal uniemożliwia ocenę rzeczywistej wydajności GPU i ergonomii kciuka.

**CI i decyzja właściciela.** GitHub nie zwrócił wyników nowych checks dla przesłanej korekty w momencie publikacji galerii. Na starcie pracy przy bcb6cc3 dwa przebiegi CI (Godot i desktop) były czerwone. Wyniki lokalne powyżej są niezależnymi pomiarami. Draft PR #98 nadal celuje w zatwierdzoną gałąź Task 01. Do decyzji właściciela pozostaje akceptacja wyglądu, szczególnie proporcji edytorów i odbicia pod autem. Merge, stemplowanie wersji i publikacja wydania pozostają odrębnymi decyzjami.
