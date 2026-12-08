# Nitro Wheelz · kandydat migracji renderera

**Decyzja na 8 grudnia 2026: LAB do gry i prób urządzeniowych. Wdrożenie do QA wymaga akceptacji właściciela.** Harbor Drift można wybrać z ekranu DRIFT NOW. To zamknięta pętla 872,25 m z szerokim zakrętem treningowym na północnym zachodzie, podjazdami, dwiema przeprawami przez rzekę, kontenerami i oświetleniem portu. Wzdłuż tej samej trasy pracują dotychczasowe auto, fizyka, kamery i HUD.

**Trwała kopia dla właściciela.** [Szkic wydania #89](https://github.com/karllondor/Nitro-Wheelz-/releases/tag/untagged-af21755491e451ce9fb2) zawiera trzy osobne pliki (Android Vulkan, Android GL, Linux ZIP) i SHA256SUMS. GitHub sprawdził SHA-256 każdego przesłanego pliku. Te pliki pochodzą z jednej kompilacji RC2 `b61e1b6` i wspólnego klucza Android LAB. RC2 standardowo uruchamia Vulkan z bezpośrednią prezentacją. Szkic widzą osoby z uprawnieniami do zapisu repozytorium. Poniżej są również alternatywne linki do Actions. [Weryfikacja digestów i rozmiarów](evidence/github-release.json) · [Zakończona archiwizacja](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48098283231)

| Alternatywne pobieranie z GitHub Actions | Zawartość |
|---|---|
| [Android LAB](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48097528600/artifacts/16184646841) | APK debug, osobny pakiet `com.karllondor.nitrowheelz.lab.renderer89`, wersja 0.1.69 (69) |
| [Android LAB GL · tryb awaryjny](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48097528600/artifacts/16182974051) | Grywalny APK z wymuszonym Compatibility, osobny pakiet `com.karllondor.nitrowheelz.lab.renderer89.gl`. Można go zainstalować równolegle z LAB Vulkan i QA. |
| [Linux x86_64](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48097528600/artifacts/16184017328) | ZIP z wykonywalną grą i osadzonym PCK. Obok ZIP-a znajduje się SHA256SUMS dla wszystkich trzech buildów |
| [Źródła pomiarów RC2](evidence/rc2-linux-benchmark.zip) | 24 serie, surowe odstępy czasu w ms, faktyczny backend, adapter, logi silnika i szczyt RSS. [CSV](evidence/rc2-bench.csv) |

Po rozpakowaniu archiwum z Actions rozpakuj wewnętrzny Linux ZIP. Uruchom `./Nitro-Wheelz-Renderer-LAB.x86_64`, w razie potrzeby po `chmod +x Nitro-Wheelz-Renderer-LAB.x86_64`. Na starszym GPU można wymusić `--rendering-method gl_compatibility`. Na Androidzie APK instaluje się obok zwykłej gry. GL recovery wykorzystuje to samo drzewo gry RC2, z nadpisaniem backendu i identyfikatora w tymczasowym eksporcie. CI podpisuje każdą kompilację tymczasowym kluczem LAB. Android może zażądać odinstalowania **wcześniejszego LAB** przed instalacją wyniku kolejnego przebiegu. Pobrane powyżej artefakty mają retencję 30 dni, do 7 stycznia 2027. Skrypt budowy działa z przypiętej rewizji.

Godot 4.7.2 stable official `ed1daf0bf`. Baza QA `634836da509b`. Binaria RC2 pochodzą z `b61e1b6dbe66`. Referencyjne zdjęcia i pierwsza tabela 1080p pochodzą z wcześniejszej rewizji `71d6fe828f04` (drzewo gry `9eeab23`). Od tego pomiaru zmieniły się ustawienia Androida i testy. Narzędzia i wyniki są na gałęzi `agent/renderer-migration-lab`. Codex, dokładny identyfikator modelu wykonawczego nieudostępniony. [Draft PR #153](https://github.com/karllondor/Nitro-Wheelz-/pull/153) · [Zakres właściciela #89](https://github.com/karllondor/Nitro-Wheelz-/issues/89)

## Co zmienia się dla gracza

| Platforma | Uruchomienie | Profil AUTO kandydata |
|---|---|---|
| Natywny desktop | Forward+ | HIGH, limit 2,10 mln pikseli 3D, 2× MSAA, profilowy filtr cieni |
| Android | Mobile z Vulkanem | MEDIUM, limit 1,35 mln pikseli 3D, MSAA wyłączone, tańszy filtr cieni |
| Web | Compatibility, WebGL2 | dotychczasowe ograniczenia rozdzielczości i aa dla przeglądarki |
| Starsze urządzenia natywne | awaryjny OpenGL 3 przy błędzie inicjalizacji RenderingDevice | wspólna ścieżka materiałów i ta sama gra. Próba na Linuksie z niedostępnym ICD uruchomiła menu w OpenGL |

Gra stosuje skalowanie biliniowe wyłącznie do obrazu 3D. HUD i menu zachowują rozdzielczość okna. Ręczny wybór jakości pozostaje dostępny. Atlas LOW ma 2048, MEDIUM/HIGH wymagają do 4096 z ograniczeniami profilu i urządzenia. Weryfikacja sprawdza stan viewportu i obrazu. Godot nie raportuje rzeczywistej liczby próbek framebuffer na każdym backendzie. Nie wszystkie telefony umożliwiają odzyskanie obrazu, gdy sterownik przejdzie inicjalizację, a potem traci możliwość prezentacji klatki.

Na RD pole **Depth of field** w ręcznej edycji Replay Studio tworzy `CameraAttributesPractical`. Odległość ostrości zależy od głębokości auta w przestrzeni kamery. Podgląd ukrywa UI, wyjście przywraca kamerę. GL zachowuje ręczną fotografię z ostrym obrazem. Domyślny wyścig korzysta z dotychczasowego oświetlenia, odbić materiałowych, mgły i dymu. Kosztowne funkcje obrazu pozostają opcjami eksperymentalnymi.

## Obraz i źródła porównania

![Ten sam Harbor Drift i auto na trzech rendererach](harbor.jpg)

![Świt, dzień, złota godzina i noc na tym samym odcinku](dayparts.jpg)

W pełnym dziennym kadrze pościgowym średnia luminancja względna wyniosła 0,245 w GL, 0,215 w Mobile i 0,217 w Forward+. Nocny kadr dał odpowiednio 0,023, 0,034 i 0,034. Wartości policzono po dekodowaniu wyjściowego sRGB do liniowego RGB, dla identycznych pikselowych obszarów. Przed korektą ekspozycji warto ocenić osobno dzień i noc. [Pomiary czterech pór dnia](evidence/color-dayparts.json)

![Ostrość ręcznej kamery na Mobile i Forward+](focus.jpg)

Na wszystkich trzech ścieżkach użyliśmy czerwonej Łady, tej samej geometrii, zaimportowanych tekstur i fazy atmosfery 12 s. Klatki źródłowe mają 1920×1080. Zestawy zawierają ujęcia z góry, pościgowe, ujęcie portu, 24 klatki podejścia i manifest pozycji. Porównano macierze auta i kamery, pole widzenia, skalę oraz skrót trasy. W próbie ostrości średnia bezwzględna różnica składowej RGB OFF/ON wyniosła 5,73/255 na Mobile i 5,60/255 na Forward+. Praktyczne CameraAttributes pozwalają porównać ten sam kadr. Kamera fizyczna może narzucić własne pole widzenia.

- [Compatibility · bezstratne klatki 1:1](evidence/gl_compatibility-1920x1080.zip)
- [Mobile · bezstratne klatki 1:1](evidence/mobile-1920x1080.zip)
- [Forward+ · bezstratne klatki 1:1](evidence/forward_plus-1920x1080.zip)
- [Ruch w jednym kadrze porównawczym, 24 próbki przy 20 Hz](approach.mp4)
- [Przyspieszone pełne okrążenie, ujęcia porównawcze](lap.mp4)

Klip okrążenia próbuje tę samą linię jazdy co jedną sekundę symulacji. Sterowanie podąża za środkiem jezdni, fizyka auta pracuje przy 120 Hz. Trzy przebiegi pokonały 872,47 m, dając 80 zgodnych pozycji auta i kamery. Największa odległość od środka jezdni wyniosła 0,074 m. Częstszy klip podejścia pokazuje ruch w czasie rzeczywistym. Oddzielny test normalnego eksportu Linux użył klawiatury, bieżących menu i zapisywanej zmiany kamery.

![Harbor Drift w dostarczanym eksporcie Linux](linux-play.jpg)

Prototypowy port wykorzystuje istniejące zasoby oraz wspólną, proceduralną scenografię. Oryginały właściciela sprawdzono po sumach SHA-256 z #89, bez kopiowania do gry. Industrial Drift Park `9ddd6ed0a727e680babd4ccb92c8caa4114f910badba522c71559dfa9cde7d17`, Harbor Drift `b5f89ecb7f4e17e04303e067479b1c125490b5f1e51794a6fd3e82dd5bec246c`. Szeroki zakręt treningowy korzysta z tego samego modelu granic trasy. Osobny wolny plac i gęstsza zabudowa z konceptu wymagają pracy projektowej.

## Wyniki wydajności

GitHub Actions Ubuntu 24.04, wirtualny X11, Mesa llvmpipe LLVM 20.1.2, OpenGL 4.5 lub Vulkan 1.4.318. Wszystkie serie wykonywał ten sam runner kolejno, w drugim powtórzeniu w odwrotnej kolejności. Harbor DAY, LOW, atlas 2048, MSAA wyłączone, 1920×1080 przy skali 1, bez VSync. Dwa tryby kamery × postój/jazda × 60 klatek × dwa powtórzenia dla każdego renderera. Rozruch i 10 klatek rozgrzewki wyłączono z okna pomiarowego. Ruch próby 60 klatek wynika z czterech kroków fizyki na klatkę, po 1/240 s. Proces symulacji dla tych samych kamer i ustawień jest deterministyczny.

**Jazda, kamera pościgowa.** W każdej komórce podano próbę 1 / próbę 2. FPS to 1000/średnia czasu klatki. p95 i p99 używają najbliższej wyższej rangi, 1% low oznacza 1000/średnia najwolniejszych zaokrąglonych w górę 1% klatek. Dla N=60 jest to jedna klatka.

| Renderer | FPS | Mediana ms | p95 ms | p99 ms | 1% low FPS | Szczyt RSS procesu MiB |
|---|---:|---:|---:|---:|---:|---:|
| Compatibility | 7,4 / 7,4 | 135,2 / 135,3 | 139,6 / 137,8 | 141,2 / 139,7 | 7,1 / 7,2 | 932 / 631 |
| Mobile | 4,9 / 5,0 | 203,7 / 201,2 | 208,9 / 207,1 | 221,3 / 207,7 | 4,5 / 4,8 | 2248 / 1930 |
| Forward+ | 5,3 / 5,3 | 187,0 / 188,8 | 192,7 / 192,8 | 193,3 / 195,4 | 5,2 / 5,1 | 1849 / 1655 |

Sterta Godota w pierwszej próbie pościgowej wyniosła kolejno 78,2, 90,0 i 94,7 MiB. Licznik alokacji renderera wskazał 87,4, 146,2 i 210,9 MiB. Zakres tego licznika zależy od backendu. Renderery programowe korzystały z RAM hosta. Nie zmierzono wydzielonej VRAM sprzętowego GPU. Ta sama geometria dała 114274 prymitywy i odpowiednio 46, 24 i 23 widoczne wywołania rysowania. Czas od utworzenia sceny do pierwszego rysowania wyniósł 7,6 / 1,2 s, 32,7 / 6,0 s i 29,2 / 5,3 s. Drugie uruchomienie mogło korzystać z cache. Pole pomiaru czasu GPU jest pojedynczą próbką backendu i może zwracać zero. Wnioski o sprzęcie oraz celach 60/30 FPS wymagają próby z fizycznym GPU. [Pełne wyniki kamer, postojów, stutterów i pamięci](evidence/bench.csv)


### Powtórzenie na gotowym źródle RC2

Oddzielny, dedykowany runner ponownie wykonał komplet 24 serii po 60 klatek na rewizji dystrybucyjnej `b61e1b6`. Poniżej jazda w pościgu, z dwoma pomiarami na renderer. Pozostałe czynniki obejmują tę samą geometrię, tryb LOW i 1920×1080.

| Renderer | FPS 1 / 2 | p95 ms 1 / 2 | Szczyt RSS MiB 1 / 2 |
|---|---:|---:|---:|
| Compatibility | 10,2 / 10,5 | 102,0 / 100,0 | 933 / 631 |
| Mobile | 5,7 / 5,6 | 190,3 / 198,7 | 2226 / 1929 |
| Forward+ | 7,0 / 7,1 | 155,0 / 150,4 | 1834 / 1652 |

[Kompletny CSV RC2](evidence/rc2-bench.csv) · [Logi i szeregi czasowe RC2](evidence/rc2-linux-benchmark.zip)

### Dziesięć kolejnych wyścigów w jednym procesie

Każda iteracja załadowała Harbor Drift w 640×360, narysowała scenę, zwolniła ją i odczekała trzy kolejne rysowania. Zmierzono RSS procesu Linux z /proc, stertę Godota i licznik alokacji renderera. Po każdym demontażu pozostały 4 węzły i 280 zasobów.

| Renderer | RSS po cyklu 1 / 5 / 10, MiB | Sterta po cyklu 10, MiB | Alokacje renderera po cyklu 10, MiB |
|---|---:|---:|---:|
| Compatibility | 550 / 564 / 564 | 83,5 | 57,1 |
| Mobile | 1870 / 2041 / 2091 | 92,5 | 93,9 |
| Forward+ | 1598 / 2000 / 2240 | 97,6 | 98,8 |

GL ustabilizował RSS w tym oknie. Na RD zmieniała się rezydentna pamięć procesu mimo stałej liczby zasobów sceny. Po zapisaniu dziesiątej próbki Mobile na tym hoście pozostawał uruchomiony przez ponad trzy minuty. Proces pomiarowy zakończono sygnałem TERM. Wniosek o wycieku lub zachowaniu podczas normalnego wyjścia z gry wymaga dłuższej sesji i izolacji cache sterownika.

## Android, Web i regresje funkcjonalne

**Android API 35.** Ta sama rozdzielczość 450×800 i ten sam APK pomiarowy z wybieranym przy eksporcie backendem. Na emulatorze z ANGLE Compatibility ukończył cztery serie. W jeździe pościgowej dał 2,4 FPS, p95 849,0 ms, stertę 67,7 MiB. Drugi emulator z Google SwiftShader zwrócił 52,8 FPS, p95 28,7 ms i 67,6 MiB sterty w tej samej serii Compatibility, lecz log zawiera 97 błędów przekroczenia limitu uniformów shadera. **Te czasy nie kwalifikują poprawnego obrazu.** Obie próby Mobile zgłosiły rzeczywisty Vulkan 1.3, następnie wielokrotnie `Couldn't present to Vulkan queue (VkResult error 5)`. Próba Mobile na API 35 z włączonym Swappy zakończyła się przed zebraniem rozkładu czasów. Duża rozbieżność nawet między emulatorami GL pokazuje wagę pomiaru bezpośrednio na telefonie. Identyfikatory instrumentacji i gry są rozdzielone. [API 35 · lavapipe](evidence/android-api35-lavapipe) · [API 35 · SwiftShader](evidence/android-api35-swiftshader)

**Kontrola API 36 z początkowym APK.** Scenariusze ENet na loopbacku, blokady rekordów, Buildera, jazdy i dotykowych świateł doszły do pozytywnego werdyktu wewnątrz aplikacji GL. Osobna weryfikacja zrzutów z Androida wykazała ten sam jednolity obraz w obu kamerach, mimo braku nakładki SystemUI. GLES3 zgłosił `Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)`. W tej wersji komunikat PASS scenariusza potwierdza wyłącznie jego asercje logiczne. W kolejnym kandydacie limit OpenGL dla obiektu na Androidzie zmniejszono z 8 do 4 świateł i dodano kontrolę kompilacji i odczyt pikseli po pomiarze. Próba z bezpośrednią prezentacją Vulkan pozwala oddzielnie sprawdzić wpływ Swappy. [Werdykty i skróty klatek](evidence/android36-presentation-control.json)

**Mobile/Vulkan z bezpośrednią prezentacją.** Na API 36 z tym samym SwiftShaderem standardowy Swappy zgłaszał błąd prezentacji. Po wyłączeniu `display/window/frame_pacing/android/enable_frame_pacing` Godot 4.7.2 ukończył wszystkie cztery serie zadanej trasy i narysował grę. Różne klatki z Androida potwierdzają widok pościgowy, widok z góry, wyścig ENet, edytor i przejazd po zapisaniu trasy. W tej samej pracy sprawdzono zdarzenia READY/GO, blokadę rekordów w sesji multiplayer, ponowne dopuszczenie zapisu w solo oraz sterowanie dotykowe i lampy. Zmianę ustawiono domyślnie na gałęzi LAB. Kamera pościgowa w ruchu dała 1,43 FPS i p95 733,0 ms, stertę 79,0 MiB i 101,6 MiB alokacji renderera w 450×800 na programowym GPU. Pozycje i ustawienia dopasowano do sąsiedniej próby GL. Płynność i pacing na fizycznym telefonie nadal wymagają decyzji. [Przetestowany opcjonalny APK .direct](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48093945338/artifacts/16180754935) · [Surowe dane i werdykt](evidence/android36-vulkan-direct)

![Mobilny Vulkan w działającym APK na Androidzie API 36](android-vulkan.jpg)

**Pomiar z rewizji wydania RC2 na API 36 / SwiftShader.** W tej samej pozie pościgowej Mobile dał 1,09 FPS i p95 967,6 ms, a próbka 32×24 zawierała 456 kolorów. GL z limitem czterech świateł nadal zgłosił przekroczenie limitu uniformów i zwrócił dokładnie jeden kolor. Jego pozorne 60 FPS ma status FAIL. Problem pozostaje otwarty dla tego sterownika. Przed kwalifikacją starszych urządzeń należy przetestować limit shaderów na rzeczywistym GLES. W tym przebiegu standardowego APK host i klient ENet przekroczyli czas na READY/GO. Test sieciowy RC2 zakończył się niepowodzeniem. Wcześniejsza próba z pakietem .direct uzyskała READY/GO i zapisała obrazy obu kamer. [Surowe pomiary i obie klatki bezstratne](evidence/rc2-android) · [GitHub Actions, job Android](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48097528600/job/147587603684)

![Zrzuty końcowej próby RC2 na tym samym SwiftShaderze, ta sama trasa i pozycja](rc2-android.jpg)

### Jazda w obu APK dokładnie z wydania RC2

Test zainstalował podpisane pliki z GitHub i uruchomił je z normalnego menu na Androidzie 36. W obu pakietach potwierdzono DRIFT NOW → Harbor Drift → gaz dotykowy → kamera pościgowa, zapis nowej kamery przez grę i obraz asfaltu, samochodu oraz HUD. Wszystkie klatki mają 450×800. Poniżej liczba różnych kolorów centralnej próbki startowej oraz średnia zmiana intensywności tego obszaru po każdym wejściu, w skali 0–255.

| Pakiet i sterownik podany przez Godota | Kolory | Po gazie | Po zmianie kamery | Błędy kompilacji / linkowania |
|---|---:|---:|---:|---:|
| Mobile · Vulkan 1.3 SwiftShader Subzero | 876 | 23,54 | 59,03 | 0 |
| Compatibility · OpenGL ES 3.1 przez ANGLE 2.1 nad Vulkan SwiftShader 5.0.0 | 963 | 25,74 | 51,82 | 0 |

Godot podał powyższy adapter ANGLE przy opcji emulatora `-gpu lavapipe`. Osobny przebieg z bezpośrednim GLES 3.0 SwiftShader 4.0.0.1 zwrócił jednolity obraz. Galeria pokazuje reakcję na wejścia w normalnej grze. Dokładne dopasowanie czasu i pozycji do porównania rendererów zapewnia osobny benchmark.

![Harbor Drift w dwóch podpisanych APK z wydania, od linii startu do kamery pościgowej](rc2-player.jpg)

[Zrzuty, logi i pomiary obu APK](evidence/rc2-player) · [Zakończona próba sterowania na Androidzie](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48103919041)

Poprzednia automatyzacja warsztatu szukała przycisku `TRACK BUILDER` pod nieaktualną ścieżką w scenie menu. Pierwszy test zewnętrzny dotarł do jazdy, ale OCR nie odczytał małego napisu LAP. Końcowy test obu APK potwierdza start na podstawie większego licznika okrążeń 1/3, a zmianę kamery również przez odczyt ustawienia zapisanego przez grę. [Próba warsztatu](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48101481697) · [Pierwsza próba odczytu HUD](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48103387141)

**Web.** Wyeksportowane HTML, WASM i PCK otwarto w Chromium z WebGL2. W normalnym menu wpisano kierowcę, wybrano tor, użyto gazu i pauzy. Próba 1280×720 zatrzymała się na potwierdzeniu restartu pod obciążeniem programowego GPU. Przebieg przy 960×540 objął restart, wszystkie trzy kamery i cztery pory dnia. Automatyczna kontrola w tym rozmiarze nie odczytała opcji AUTO w wierszu świateł. Końcowy pełny przebieg w Chromium 156.0.8078.79 przeszedł w 1280×720 i po zmianie rozmiaru do 800×600. Sprawdzono restart, trzy kamery, cztery pory dnia, światła AUTO/ON/OFF oraz obie lampy STOP przy wciskaniu i puszczaniu klawiszy. Kontrola obrazu uwzględnia ostatni potwierdzony kadr zwolnionego hamulca. [Wynik testu przeglądarki](evidence/web-qa.json). [Ujęcia z rzeczywistej przeglądarki](web-play.jpg)

**Rozgrywka i dane.** Gra Linux uruchomiła Harbor z menu, reagowała na gaz i zapisała zmianę kamery do profilu LAB. Nie migrujemy rekordów do katalogu testowego. Modele pojazdów, sieć, format zapisu gracza i eksportowe presety kanałów pozostały bajtowo zgodne z bazą. Nowe buildy otrzymują oddzielne identyfikatory przy eksporcie. Pełny test gotowej gry na Linuksie (X11, Vulkan, klawiatura/mysz, zmiany kamery, światła i Park) zakończył się sukcesem po wydłużeniu oczekiwania na pierwszą narysowaną klatkę nowej kamery. [Test gotowego eksportu](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48090065809). Oficjalne testy Godota obejmują rekonstrukcję z DNA, progresję i wymianę danych między procesami multiplayer. Odtworzenie sesji na fizycznych klientach mieszanych Android–PC pozostaje zadaniem urządzeniowym. [Zielony pełny przebieg Godot na źródle artefaktów](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48085485076)

## Macierz obrazu i stabilności

| Obszar | Co sprawdziliśmy | Wynik / ograniczenie |
|---|---|---|
| Karoseria i szyby | A86 KITSUNE i E30 w tej samej pozie, ten sam materiał, caster szyb ON/OFF i powtórzenie ON, 960×540 | A86 zmienił 979 / 486 / 510 pikseli dla GL / Mobile / F+, E30 odpowiednio 0 / 671 / 690. Próg różnicy kanału >4/255. Powtórzenie ON dało 0 w każdym przypadku. Dla E30 w tym kadrze GL nie pokazuje mierzalnego wkładu. |
| Asfalt, karoseria, głębia, MSAA | Fuji, wyścig i Replay Studio, 60 kombinacji na backend, powrót LOW → HIGH → LOW | 180/180 przypadków przeszło bramki widoczności. Kontrola negatywna z celowo ukrytym asfaltem na Forward+ zakończyła się wymaganym błędem i `passed=false`. Przebiegi zawierają obrazy 450×800 i liczniki po demontażu sceny. Na stałym końcowym LOW nie przybywało węzłów ani zasobów pomiędzy pierwszym a ostatnim demontażem w obrębie przebiegu. |
| Track Builder | 7 poz, zmiana zoomu i kąta, rzeczywisty viewport 1080×1920, droga i pobocze oznaczone osobno | Na trzech rendererach 0 pikseli pobocza zasłaniających wnętrze drogi i 0 dodatkowych przebudów doboru kadru. Zasłonięcia przez teren i scenografię z niektórych kątów pozostały widoczne w pomiarze. |
| Światła, refleksy, atmosfera | Dwie kamery, cztery pory dnia, wspólny sun/sky, lakier, woda i szkło. Chmury oraz wariant z odczytem głębi w Fuji | Przejścia DAWN/DAY/GOLDEN HOUR/NIGHT i zasłanianie drogi sprawdzono na wszystkich trzech. Próbki barw w różnych backendach mogą się różnić przy tych samych wartościach wejściowych. Refleksy shaderowe reagują na porę dnia; noc wyłącza odbicia ze sky w dotychczasowej atmosferze. |
| Dym i trails | Produkcyjny dym opon oraz próba natywnego `GPUParticles3D` z `TubeTrailMesh` i kontrolnym billboardem | W #140 na każdym backendzie powstała para live/replay ze stanem dymu w tym samym ticku po 5,0 s. Obie ścieżki RD narysowały smugę o 540 jasnych pikselach. GL zgłasza brak obsługi trails i potrafi mimo to narysować geometrię. Produkcyjny dym nadal używa `CPUParticles3D`; odczyt właściwości `trail_enabled` sam nie potwierdza smugi. |
| Dynamic Snow | Odrębna rewizja #136. Te same 10 kontrolowanych pętli po linii 56,55 m, fizyka 120 Hz | Na każdym backendzie średni udział puchu pod kołami spadł z 0,9904 do 0,0588. Powrót do fragmentu trasy zachował skrót mapy po 3480 odciskach. To próba modułu Winter, który nadal oczekuje na integrację. |
| Replay Studio i Photo Pro | LAB: ręczny kadr, przełącznik DOF, podgląd i anulowanie. Zintegrowana roboczo aktualna #140: Frame Lock, kolekcja, ekspozycja i piksele soczewki | LAB przywrócił kamerę na wszystkich backendach. W #140 średnia zmiana od natywnego DOF wyniosła 0 / 4,79 / 4,93, a od ekspozycji 4,12 / 16,83 / 16,93. 16 asercji Photo Pro przeszło po uzgodnieniu czterech plików. Eksport przez systemowy wybór plików na fizycznym Androidzie wymaga próby. |
| Black Box | Osobny worktree LAB + #131, OFF i ON. Na każdą konfigurację po 2 wyścigi, 2 wizyty w garażu i Builderze, 8 zmian kamery | Po drugiej iteracji 189 węzłów OFF / 191 ON i 324 zasoby w obu wariantach na każdym rendererze. Krótkie przebiegi pod obciążeniem obejmowały ładowanie scen. Bramka narzutu p95 Black Box na urządzeniu pozostaje otwarta. |
| Pamięć i stabilność | Szczyt RSS i liczniki Godota w obu przebiegach, ponowne ładowanie, diagnostyka przy zamknięciu | Forward+ w CI zgłosił dwa zasoby przy zamknięciu. Lokalny przebieg verbose wskazał `night_drift.ogg` i `OggPacketSequence`. Nie ma tu pomiaru długiego przyrostu PSS/VRAM ani dowodu resetu GPU. |

![Wpływ cieni szyb na dwa samochody](glazing.jpg)

![Dziesięć przejazdów po śniegu na trzech rendererach](snow.jpg)

[Dokładne liczby i komunikaty kontroli funkcji](evidence/feature-checks.json) · [Piksele szyb](evidence/glass-delta.json) · [Surowe wyniki GL](evidence/gl_compatibility) · [Surowe wyniki Mobile](evidence/mobile) · [Surowe wyniki Forward+](evidence/forward_plus)

## Zgodność shaderów i koszt efektów

- Shader chmur traktuje surową głębię jako odwrócone Z. `mix(CLIP_SPACE_FAR, 1.0, depth)` przelicza próbkę do przestrzeni klipu przed zastosowaniem odwrotnej projekcji. To uwzględnia zakres od –1 do 1 w GL i od 0 do 1 w Vulkanie. Zachowano osobny wariant sky-only i wspólną fazę szumu. Odczyt głębi wymaga kopii lub dodatkowego przejścia. Na mobilnym GPU opartym o kafelki należy zmierzyć przepustowość. [Kod chmur](../../../../game/assets/shaders/race_cloud_field.gdshaderinc)
- Kolory materiałów i nieba używają `source_color`. Tekstury masek i dane szumu pozostają liniowe. Zachowano importy i tonemapping środowiska. Porównanie należy robić po kompozycji do jednego formatu wyjścia, bo bufory pośrednie HDR i precyzja ścieżek różnią się. [Atmosfera](../../../../game/scripts/lighting/race_atmosphere.gd) · [Materiał szkła](../../../../game/assets/shaders/nitro_car_glass.gdshader)
- Szkło renderuje się w przejściu transparentnym. Dodatkowa geometria `SHADOWS_ONLY` korzysta z powierzchni szyby, więc można osobno sprawdzić widoczność szkła i jego cień. Zachowano istniejącą korektę głębokości cieni drzew. Odbicia na wodzie i lakierze wykorzystują obecne materiały. Dynamiczny tor i zmienna pora dnia ograniczają użyteczność jednego statycznego bake’u GI. [Caster pojazdu](../../../../game/scripts/vehicles/glb_car.gd)
- Przy wdrażaniu jakości porównujemy pojedynczo MSAA, skalę, sondę odbić i funkcje dostępne dla danego backendu. W osobnych próbach Forward+ zarejestrowano także FXAA, TAA, SSAO, SSIL, SSR, SDFGI i mgłę wolumetryczną. Ocena migotania krawędzi i smużenia TAA w ruchu wymaga fizycznego GPU oraz docelowej gęstości pikseli. Dla Mobile i GL alternatywą pozostają refleksy materiałowe i zamglenie sceny. [Narzędzie porównawcze](../../../../tools/renderer_lab_effects.gd)

### Pojedyncze efekty na tym samym kadrze

Harbor w złotej godzinie, 640×360, ta sama kamera. Tabela pokazuje średnią bezwzględną zmianę kanału RGB w skali 0–255 względem bazowego kadru. Powtórzenie bazowe ujmuje niewielki ruch materiału. Kreska oznacza pominiętą próbę. Większa różnica mówi o zakresie zmiany obrazu. Pomiary czasu tych 24-klatkowych próbek wykonano przy równoległym obciążeniu hosta, więc do porównania wydajności służy dedykowany przebieg 1080p.

| Zmiana pojedynczego ustawienia | Compatibility | Mobile | Forward+ |
|---|---:|---:|---:|
| Powtórzenie bazowe | 0,02 | 0,01 | 0,02 |
| MSAA 2× | 1,25 | 2,28 | 1,87 |
| Skala 0,75 | 3,18 | 2,67 | 2,59 |
| Lokalna sonda odbić | 0,46 | 2,75 | 1,90 |
| FXAA | — | 1,23 | 1,17 |
| TAA | — | — | 1,79 |
| SSAO | — | — | 0,25 |
| SSIL | — | — | 0,67 |
| SSR | — | — | 0,20 |
| SDFGI | — | — | 5,83 |
| Mgła wolumetryczna | — | — | 28,07 |

Na obu backendach RD proces z próbami efektów zgłosił przy zamknięciu 7 RID tekstur. Pochodzenie tych alokacji wymaga izolacji na sprzęcie, w szczególności po utworzeniu i usunięciu sondy odbić. We wspólnym profilu pozostawiono dotychczasowe refleksy materiałowe.

![Przykłady izolowanych zmian Forward+](effects.jpg)

## Aktywne PR i kolejność integracji

| PR, zbadana rewizja | Uzgodnienie na izolowanych drzewach |
|---|---|
| [#131 Black Box](https://github.com/karllondor/Nitro-Wheelz-/pull/131) `8126f9b` | Kod połączył się z LAB. Gate OFF/ON obejmuje także ręczną sesję telefonu, czas klatki i pamięć. |
| [#136 Winter](https://github.com/karllondor/Nitro-Wheelz-/pull/136) `3d401fe` | Kod połączył się z LAB. Śnieg zmierzono na własnej rewizji Winter. W zimowym replay trzeba porównać stan nawierzchni przed i po wznowieniu. |
| [#140 Replay Studio](https://github.com/karllondor/Nitro-Wheelz-/pull/140) `48420c4` → `816af05` | Pierwsza rewizja dała porównanie dymu. Aktualizacja wniosła docelowe Photo Pro. Konflikty tekstowe obejmują `replay_studio.gd` i `studio_test.gd`. Samo rozwiązanie tych dwóch pozostawia niezgodne wywołanie `studio.Lens`. W sprawdzonym worktree przyjęliśmy z #140 również `replay_controls.gd` i `replay_director.gd`. Na tej podstawie wykonano testy Photo Pro. W integracji należy pozostawić jeden właścicielski zestaw kontrolek soczewki. |
| [#142 Glass](https://github.com/karllondor/Nitro-Wheelz-/pull/142) `7f640de` | W LAB jest implementacja castera szyb; kod łączy się niezależnie. E30 w GL wymaga dodatkowego kąta światła i inspekcji na urządzeniu. |
| [#144 Opaque visibility](https://github.com/karllondor/Nitro-Wheelz-/pull/144) `c53f11b` | W LAB jest korekta near Buildera i obydwa testy. `opaque_visibility.gd` w LAB dodatkowo zapisuje metodę i sterownik. Przy konflikcie add/add zachować ten wariant raportu. |

#136 i aktualny #140 wchodzą sobie w siedem plików produkcyjnych, w tym `race.gd`, efekty i store/recorder/stage/studio/take. #140 rozróżnia wersje i zapisuje dodatkowe metadane dymu. Przed integracją trzeba odczytać prawdziwe stare nagranie, nagranie Winter i nagranie Studio, sprawdzić zdarzenia dymu oraz stan śniegu po seek/scrub. Dotychczasowy test macierzy nie zastępuje takiego łącznego przebiegu.

## Poprawki do rozstrzygnięcia przed QA

| Priorytet i zakres | Zadanie | Kryterium zamknięcia |
|---|---|---|
| P0 · awaryjny GLES na Androidzie | Wyizolować wariant shadera przekraczający limit uniformów na SwiftShaderze i sprawdzić go na najsłabszym wspieranym GPU. Zmniejszenie liczby świateł do czterech okazało się niewystarczające. | Brak błędów linkera, droga i auto widoczne w obu kamerach, przejazd i powrót do menu na urządzeniu GLES. |
| P0 · multiplayer RC2 | Rozdzielić problem synchronizacji hosta i klienta od czasu uruchamiania scen, następnie powtórzyć próbę na dwóch urządzeniach. | Obaj gracze przechodzą przez READY i GO, kończą przejazd, rekord solo jest chroniony, kolejny wyścig solo znów zapisuje wynik. |
| P1 · stabilność | Ustalić, ile wzrostu RSS pochodzi z cache sterownika, i wyjaśnić zasoby audio oraz tekstury raportowane przy wyjściu. | Pomiar PSS/RSS i alokacji GPU przed rozgrzaniem oraz po serii zmian trasy. Powtarzalne zamknięcie procesu i powrót z tła. |
| P1 · integracja Winter i Studio | Uzgodnić zmiany schematu replay i jeden zestaw kontrolek Photo Pro z aktywnych PR. | Odczyt starych nagrań, poprawny dym oraz śnieg po przewijaniu i wznowieniu. Szczegóły konfliktów podano wyżej. |

## Plan przejścia i kryteria właściciela

1. Zachować oba starty na Androidzie do próby na fizycznym telefonie. Odtworzyć objaw #141 na wersji zgłaszającego, zapisać konfigurację, tor, auto, moment awarii i logcat, następnie powtórzyć identyczne kroki na obu backendach. Błąd prezentacji na emulatorze ma własną sygnaturę. Związek z #141 pozostaje nieustalony.
2. Na tym samym telefonie wykonać Mobile i Compatibility przy identycznych ustawieniach. Zapisać model i sterownik, częstotliwość ekranu, PSS z `adb shell dumpsys meminfo`, temperaturę z `dumpsys thermalservice` i stan baterii z `dumpsys battery` przed przebiegiem i po rozgrzaniu. Powtórzyć serię po co najmniej 20 min jazdy, przetestować powrót z tła, obrót, odbudowę swapchainu, pamięć po zmianie trasy i powrót do menu. Potrzebne pokrycie urządzeń Adreno i Mali.
3. Na sprzętowym GPU desktopu wykonać tę samą macierz, porównać p95 z budżetem 16,7 ms dla 60 FPS lub 33,3 ms dla 30 FPS. Zmierzyć dedykowaną VRAM, shader cache i restart po utracie urządzenia. Potwierdzić koszt jednego opcjonalnego efektu naraz. Ustalić limit AUTO na podstawie pomiaru. Uwzględnić E30/GL, Black Box, HDR i test długiej sesji pamięci.
4. Po połączeniu aktualnych modułów przejść zapis/odczyt starego profilu i rekordu w kopii danych, odtworzyć mecz LAN między platformami, odbudować własną trasę w Builderze, otworzyć dawne replay i zapisać zdjęcie w Photo Pro. Sprawdzić dźwięk po serii zmian scen oraz zamknięcie procesu na natywnym sterowniku audio.
5. Po decyzji właściciela wydać najpierw kandydat QA, zachować osobny kanał LAB i sprawdzony GL, porównać zgłoszenia z urządzeń. Rollback przywraca dotychczasowy wybór renderera i profil, przy zachowaniu formatu danych i assetów.

## Odtworzenie

Z katalogu głównego repozytorium, z aktywnym X11, Godotem 4.7.2, odpowiednimi szablonami oraz Android SDK:

```sh
python3 tools/build_renderer_lab.py --out /tmp/nw89-play --revision b61e1b6dbe66
python3 tools/build_renderer_lab.py --out /tmp/nw89-play --revision b61e1b6dbe66 --compatibility
python3 tools/renderer_lab_matrix.py bench /tmp/nw89-bench --resolution 1920x1080 --repeats 2
python3 tools/renderer_lab_matrix.py stills /tmp/nw89-stills --resolution 1920x1080 --repeats 1
for method in gl_compatibility mobile; do
    python3 tools/build_renderer_lab.py --out /tmp/nw89-probe --probe "$method"
done
python3 tools/android_renderer_lab.py --out /tmp/nw89-probe --serial "$ANDROID_SERIAL"
```

Każdy przebieg macierzy wymaga świeżego katalogu wyników. Dodatkowe próby native używają np. `EXPECT_METHOD=mobile OUT_DIR=/tmp/nw89-lap godot --path game --rendering-method mobile --resolution 640x360 --fixed-fps 60 --script "$PWD/tools/renderer_lab_lap.gd"`. Analogicznie działają `renderer_lab_photo.gd`, `renderer_lab_trails.gd`, `renderer_lab_glass.gd` i `renderer_lab_effects.gd`. Dla pomiaru efektów użyj `--disable-vsync` bez stałego FPS. Dla własnych zapisów QA ustaw osobne `XDG_DATA_HOME` i `XDG_CONFIG_HOME`.

**Handoff Dev Log.** WORKFLOW_REF `3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`. CONTENT_PLAN i STORY opisują ten sam przejazd i zmianę ostrości. CONTENT_STATUS: materiał techniczny w GitHub. DRIVE: bez transferu w tej dostawie. Brak nagrań z fizycznego telefonu i akceptacji do publikacji. [STORY](../../../content-events/2026-12-08/task-renderer-migration-lab/9eeab23/v001/STORY.md) · [MANIFEST](../../../content-events/2026-12-08/task-renderer-migration-lab/9eeab23/v001/manifest.json)
