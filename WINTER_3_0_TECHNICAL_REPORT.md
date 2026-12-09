# Winter 3.0 · Hybrid Adaptive Snow Deformation

> Historical A/B/C research. The subsequent owner decision is OpenGL Compatibility and A120 with A95 on AUTO LOW. See the [final-polish and integration handoff](docs/dev/handoffs/issue-134-final-polish.md).


**GO do oceny właściciela w osobnym LAB-ie z wariantem C i pokrywą 95 mm. NO-GO dla QA i produkcji.** Przy 40 mm krawędź ukośnej koleiny jest stabilniejsza niż przy 80 i 125 mm. Na najniższym presecie C zachowuje 28 wywołań rysujących i osiąga p95 108,0 ms wobec 119,3 ms Winter 2.0 w łącznym pomiarze programowego OpenGL. Rekonstrukcja 40 mm podnosi koszt HIGH. Ocena głębi względem Sola pozostaje decyzją wizualną właściciela. Test na fizycznym Androidzie pozostaje otwarty.

Winter 3.0 opracował **GPT-6.2 Astra**. Gałąź bazuje na Astrze #136, `3d401fe29074c01e95214d77c608190b68fe19bd`. Sol #143, `fe8b22fc915356c36ff3fc7923839c129fe8cb75`, pozostaje oddzielnym programem. Rozpoznanie replayu obejmuje #140, `48420c44e0726c89f92c3cb8fd69a63e05cb8975`. [PR #150](https://github.com/karllondor/Nitro-Wheelz-/pull/150) · [Materiały Dev Log](https://drive.google.com/drive/folders/19HWSaZkTS31cOBQjMgOIcq_98pJuxBMt)

## Co było w punktach odniesienia

* **Astra.** Fizyczny kafel ma 16 × 16 m i 128 × 128 komórek. Cztery kanały zapisują ubytek, ubicie, depozyt i elewację. Opona 234–235 mm zajmuje około 1,9 komórki. Ukośne przebiegi zmieniają fazę względem siatki. Filtrowanie wygładza amplitudę, lecz nie odzyskuje granicy styku. Poprzedni shader zmienia kolor i normalną płaskiej nawierzchni. Źródła obejmują kod i oryginalny film 1080 × 1920, SHA-256 `b77e75c4bb9b4f6413642a7c54ee4ac26934836b7aac07eeac70567f020da853`. [Winter 2.0](https://github.com/karllondor/Nitro-Wheelz-/pull/136) · [Oryginalny przejazd](https://drive.google.com/file/d/1vkLcG6rH8lKGB-VCW_dsqx4Siz31vyPt/view)
* **Sol.** Testowe pole SDF pozostaje ograniczone do warstwy śniegu nad asfaltem. Koła obniżają profil i odkładają materiał po bokach, a natywny mesher odtwarza powierzchnię. Wąski profil i próbkowanie powierzchni wraz z wałkiem powodują regularne zęby na ukośnych odcinkach. Zaokrąglenie profilu pomaga przed próbkowaniem. W osobnym scenariuszu Sola połączenie zdarzeń ograniczyło liczbę przebudów z 5 532 do 1 975. Przy 40 mm mesher jednego bloku kosztował p95 1,662 ms, a czas edycji do mesha wyniósł 6,758 ms w metodzie grupowanej. Porównanie zdjęć wyraźnie oznacza inny kadr, pole i przebieg Sola. [Kod i ocena Sola](https://github.com/karllondor/Nitro-Wheelz-/blob/fe8b22fc915356c36ff3fc7923839c129fe8cb75/labs/voxel_snow/ASSESSMENT.md) · [Film Sola](https://drive.google.com/file/d/16Dkd2tcoYXuyIkFOsxqDkuxRsovCdV1m/view)

## Od koła do powierzchni

Fizyka WINTER nadal oblicza kontakt na mapie 125 mm z nominalną głębokością 55 mm. Opona przekazuje pozycje końcowe odcinka, obciążenie, skręt, poślizg i energię ugniatania. Cztery piasty wykorzystują dotychczasowy zegar 20 Hz i kwantyzację dziennika. Wartość usuniętego śniegu z tego samego kontaktu steruje wałkiem i wyrzutem. SUMMER korzysta z dotychczasowej ścieżki.

Po dodatnim ubytku na tym samym kaflu powstaje pomocniczy, dwukanałowy obraz kształtu RG8. Odległość od odcinka omiatanego przez oponę wyznacza szerokość i przejście na pobocze. Orientacja osi opony decyduje o rzucie szerokości w zakręcie. Profil ma miękkie dno i boczny grzbiet. Jego intensywność zależy od ubytku i kierunku poślizgu. Następna opona może spłaszczyć wcześniejszy wałek. Głębokość, przyczepność, tarcie i progresja zawsze pochodzą z mapy Astry. Jest to przybliżenie kształtu, bez trójwymiarowego transportu i bez gwarancji zachowania objętości samej wizualizacji.

Rekonstrukcja zachowuje kontakt w rozdzielczości 40 mm. Strona ma 400 × 400 próbek i wspólny brzeg po jednej próbce z każdej strony. Po powrocie strona odzyskuje oryginalne bajty z Zstandard. Przy 24 gorących stronach same profile zajmują do ok. 7,4 MiB. Wygaszenie szczegółu do reprezentacji globalnej jest ciągłe w odległości od kamery. Replay Studio podaje cel reżysera lub punkt własnej kamery. Oryginalna siatka kieruje wysokością na mostach, ekspozycja dachu chroni wnętrze tunelu.

| Eksperyment | Zachowanie | Koszt i ograniczenie |
|---|---|---|
| A · Enhanced Heightfield | Biliniowo filtrowany profil 40 mm moduluje stan, kolor oraz normalną. Ubity śnieg zachowuje własne zabarwienie, a asfalt pojawia się dopiero przy dużym ubytku. | Brak lokalnych trójkątów. Najtańszy sposób na dokładniejsze krawędzie. W kamerze przy ziemi sylwetka pozostaje płaska. |
| B · Local Geometry | Przycięcie istniejących trójkątów do kwadratów 4 m. Barycentryczne UV i kolor pochodzą z drogi. Wierzchołki dostają wysokość z tego samego pola co fragmenty. | Okno 3 × 3, wygaszanie od 2,6 do 4 m, pamięć podręczna 36 pozycji. Pierwsza próba tworzyła osobne płaszczyzny na trójkąt i doszła do ok. 2,6 GiB RSS. Ostateczna siatka nadal jest droga przy pierwszym wjeździe. |
| C · Adaptive Hybrid | LOW używa obrazu profilu ok. 125 mm i reliefu. MEDIUM używa 80 mm. HIGH/ULTRA używają 40 mm i rzeczywistych wierzchołków w pobliżu. AUTO korzysta z wyniku istniejącego selektora jakości Nitro. | Odległy teren płynnie wraca do mapy Astry. Zmiana jakości wpływa na reprezentację. Dwa najwyższe poziomy współdzielą uzasadnione minimum 40 mm i różnią się zasięgiem. |

W B/C siatka zmienia kształt przez shader wierzchołków po publikacji brudnej strony. Nową topologię buduje się po zmianie okna, jakości lub odtworzeniu wyrzuconej siatki. Wysokość dziewiczej nawierzchni jest punktem odniesienia dla auta i rekwizytów. Głębszy wizualnie ślad nie obniża położenia koła w modelu fizycznym. Śnieg i wałek nie przebudowują colliderów. Trzy istniejące komponenty wyrzutu korzystają z tej samej informacji o ubytku. Utrzymano limit instancji, ograniczono jasność puchu i chmury, a głębszy profil zwiększa rozmiar grudek.

## Porównywalny test LOW

Oryginalna Łada, Drift Park, fizyka 120 Hz, kontrolowane wejścia gazu, skrętu i hamulca ręcznego, jedna pora dnia, 360 × 640, identyczna kamera. Natywne Godot 4.7.2, GL Compatibility, Mesa llvmpipe na Linux x86_64. Za każdym razem nowy proces, dwie kolejności odwrotne, 16 klatek rozgrzewki i 56 pomiarowych, bez zapisu PNG podczas pomiaru. Czas obejmuje pięć kroków modelu, prezentację i synchronizację z renderem. CPU obejmuje cały proces, w tym renderer programowy, 100% odpowiada jednemu rdzeniowi. Brak sprzętowego licznika GPU. Podczas pomiaru wstrzymano pozostałe natywne ujęcia. Część testów headless działała na tej samej maszynie.

| Metoda | Śr. FPS | Mediana ms | p95 ms | p99 ms | p95 prób 1/2 ms | CPU prób % | RSS maks. MiB | Draw calls¹ | Fizyka med. ms | Prezentacja med. ms |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Winter2 | 11.12 | 83.20 | 119.31 | 170.55 | 93.23/140.92 | 129/64 | 557 | 28 | 2.96 | 0.22 |
| A | 10.79 | 83.86 | 124.75 | 373.41 | 104.20/126.78 | 63/63 | 568 | 28 | 4.95 | 0.28 |
| B | 3.39 | 276.46 | 436.48 | 595.51 | 466.66/417.64 | 99/107 | 804 | 46 | 4.84 | 0.42 |
| C | 11.17 | 87.49 | 107.97 | 140.08 | 103.99/131.80 | 63/62 | 556 | 28 | 5.03 | 0.64 |

¹ Odczyt licznika w ostatniej klatce. Czasy z kolumny p95 liczone z 112 próbek danej metody. C osiąga zbiorczo wynik o 9,5% niższy od bazy. Osobno próba 1 przekracza cel o 1,5 punktu procentowego (+11,5%), próba 2 mieści się w nim (−6,5%). Rozrzut i liczba próbek ograniczają znaczenie p99. We wszystkich ośmiu przebiegach pełny skrót fizyki jest identyczny.

Na sześciu zmienionych kaflach mapa fizyczna zajęła 393 216 B, a profile 1 939 248 B. LOW C przesłał 9 734 928 B w ciągu 72 klatek wobec 6 291 456 B bazy. A/B przesłały 38 096 912 B. C zużył na rezydentne tekstury 2 385 220 B, A/B 9 331 012 B, baza 1 574 020 B. Zliczany czas CPU atlasu C w pierwszej próbie wyniósł 41,1 ms łącznie. W B nastąpiło 90 chybionych odczytów pamięci podręcznej. Pomiar obejmuje czas przygotowania i przekazania siatki. C LOW wykonał zero przebudów. Nie mierzono oddzielnie opóźnienia od prezentacji do panelu urządzenia ani kosztu fragmentów przez sprzętowy GPU. [Surowe warunki i agregaty](labs/winter3/results/benchmark.json)

## Przekrój i rozdzielczość

Trzy kierunki prostej, po 97 poprzecznych przekrojów co 62,5 mm, nominalna opona 234 mm. Pomiar co 2 mm na rzeczywistych maskach kół próbkowanych tak jak tekstura w grze. Szerokość liczona przy pokryciu 25%. RMS dotyczy odchylenia prawej krawędzi od średniego położenia. Oddzielny test brzegów uzyskał 240 mm przy progu 16/255 i sprawdził oba kanały halo bajt po bajcie.

| Próbka | Szerokość medianowa przy 0° / 30° / 45° (mm) | RMS krawędzi przy 30° / 45° (mm) |
|---|---:|---:|
| 40 mm | 236 / 236 / 232 | 2.52 / 1.52 |
| 80 mm | 264 / 258 / 254 | 5.37 / 4.13 |
| 125 mm | 228 / 282 / 264 | 12.77 / 8.08 |

40 mm najlepiej odtwarza szerokość i krzywe, 80 mm jest kompromisem, a 125 mm rozszerza ukośne ślady oraz zwiększa falowanie krawędzi. Bilinear po analitycznej rejestracji wystarcza do tego prototypu. Bicubic i pełny runtime SDF nie weszły do APK.

Dodatkowy przebieg C/HIGH przy 95 mm, 360 × 640, te same wejścia, jeden pomiar na rozdzielczość. Równolegle trwały inne zadania. Te wyniki opisują koszt próby na rendererze programowym i nie służą porównaniu LOW.

| Odstęp | Śr. FPS | p95 ms | Budowa siatki łącznie (ms) | Zdarzenia budowy | Przydział tekstur MiB |
|---|---:|---:|---:|---:|---:|
| 40 mm | 0.52 | 2476.0 | 2469.2 | 90 | 17.80 |
| 80 mm | 0.99 | 1482.8 | 510.7 | 90 | 6.74 |
| 125 mm | 0.87 | 1582.1 | 323.5 | 90 | 4.55 |

**55 / 80 / 95 / 120 mm.** Wszystkie cztery ustawienia po jednym przejeździe mają ten sam skrót fizycznego śniegu i tę samą pozycję auta. 55 mm umożliwia porównanie techniki z Winter 2.0, 80 mm jest subtelniejsze od 95 mm. 95 mm rekomenduję do przeglądu w makro i za autem. 120 mm wzmacnia uskok, lecz kontrast dna jest już mocno stylizowany i stała wysokość kół staje się bardziej widoczna.

## Jazda, powrót, multiplayer i replay

* **Nawierzchnia i ślady.** W kontrolowanym donucie 348, 696 i 3 480 odcinków kół po pierwszym, drugim i dziesiątym okrążeniu. Średni wskaźnik uniesionego puchu spadł z 0,990 do 0,550 i 0,059. Zmiana kamery, wyjazd na odległość ponad 300 m i ponowne wczytanie dały identyczny skrót mapy przed i po. Kadr na granicy kafli jest wycentrowany na x = 32,00 m, z = 28,49 m.
* **Trasy i kamery.** 157 oryginalnych obrazów w 16 seriach obejmuje prostą, łuk, donut, ósemkę, dziesięć okrążeń, powrót, wszystkie pory dnia i presety. LOW użył zera lokalnych fragmentów siatki, MEDIUM, HIGH i ULTRA po dziewięć w kontrolowanym kadrze. AUTO wybrało MEDIUM na tym stanowisku. Osobny film 1080 × 1920 zawiera 120 kolejnych klatek w pięć sekund, 24 kl./s odtwarzania. Samochód otrzymywał gaz, skręt i hamulec ręczny przez zwykły model jazdy. Ujęcia porównujące przekrój używają zadanej trajektorii nadwozia, aby koła przejeżdżały stale tą samą linią. Film i zdjęcia pochodzą z bufora klatki gry.
* **Dwa samochody.** Dwa procesy z osobnymi profilami zapisów wymieniały dane przez ENet. Gość dojechał do śladów gospodarza. W momencie zdjęcia dzieliło ich 9,89 m. Obaj uzyskali ten sam skrót zapisu fizycznego i profilu po drugim przejeździe, po recovery i po reconnect. Próba mieszana Winter 2 ↔ Winter 3 przeszła z każdą wersją w roli gospodarza. Dla pary mieszanej weryfikowano wspólne dane kanoniczne. Klient Winter 2 wyświetla swój oryginalny model śniegu.
* **Duży checkpoint.** Podczas pierwotnej trasy 803 s wspólny checkpoint miał 5,13 MB. Po 10 s przesłano 1,56 MB, co zablokowało potwierdzenie powrotu. Obecnie starszy klient dostaje pierwotny zapis, klient z możliwością v1 pełny monolityczny zapis, a klient v2 przy dużej mapie najpierw dostaje podstawę fizyczną. Historyczne profile docierają jako osobne skompresowane kafle. Zmiana kafla podczas przesyłania kieruje go na koniec kolejki. Ruch obu aut ma pierwszeństwo. W trakcie doczytywania stare ślady z daleka mogą przez pewien czas mieć tylko wygląd 125 mm. Kafel stale zmieniany przez jadące auta może poczekać na spokojniejszy moment. Format ma limit 49 MiB na pełny checkpoint. Zachowano limit 8 części do 1 014 B danych na interwał 50 ms. Próba 646 648 B zweryfikowała stan końcowy obu stron przy równoczesnym sterowaniu i zmianie przesyłanego kafla. Powtórzony długi Park z dwoma gospodarzami dotarł do końca.
* **Replay Studio 2.1.** Wersja pliku i układ 31-bajtowego rekordu koła pozostają zgodne z PR #140. Optyczny profil checkpointu służy przewijaniu wewnątrz procesu. Odtworzenie archiwalnego v3 korzysta z poprzedniej nawierzchni. V4 buduje profil z zapisanych kontaktów i przywraca wcześniej wypożyczoną scenę po wyjściu. Testy obejmują też wielopoziomową trasę, 11 tras zimowych, przełączanie położenia kamery, zapis, ponowne odczytanie i powrót do odwiedzonego miejsca.
* **Pamięć.** Przez 1 800,012 s rzeczywistych bez renderowania cztery piasty na ósemce wykonały 144 000 kontaktów. RSS procesu wyniósł 77 096 KiB początkowo i 78 856 KiB po pierwszej oraz po trzydziestej minucie. Osiem aktywnych stron zajęło 524 288 B na pole fizyczne i 2 585 664 B na profile. Ostatni pełny checkpoint został odtworzony bez utraty bajtów. Test nie mierzył przyrostu pamięci GPU ani jazdy przez nowe kilometry bez powtarzania trasy.

## Android i zależności

Godot `4.7.2.stable.official.ed1daf0bf`, GL Compatibility, standardowa precyzja. CPU i shader hybrydy są częścią projektu Godot. Eksport korzysta z oficjalnego szablonu, JDK 17 i Android SDK. Voxel Tools v1.7x z referencji Sola ma wydanie GDExtension z Android ARM64 oraz licencję MIT. Wersja v1.7 bez sufiksu to kompilacja modułowa. Hybryda wykorzystuje samodzielnie napisany profil, dlatego APK nie potrzebuje biblioteki Voxel Tools, godot-cpp ani dodatkowych natywnych zależności tej wtyczki. [Wydanie v1.7x](https://github.com/Zylann/godot_voxel/releases/tag/v1.7x) · [Dokumentacja](https://voxel-tools.readthedocs.io/en/latest/)

Identyfikator LAB-u to `com.karllondor.nitrowheelz.lab.winter3`, wersja 0.1.69, versionCode 69, wyłącznie `arm64-v8a`. Eksporter dopisuje preset do odrębnej kopii projektu. Repozytoryjny audyt dwóch kanałów przechodzi ze standardową konfiguracją. Lokalny instalator ma podpis APK v2/v3 i wyrównanie stron 16 KiB. Menu wydobyte z tego pakietu wczytano w Godocie i wciśnięto każdy przycisk A/B/C oraz 55/80/95/120. Wszystkie wybory zostały zapisane. W grze należy otworzyć konfigurację Drift Park, wybrać WINTER, metodę oraz głębokość, a następnie uruchomić jazdę swobodną.

Pierwszy podpisany APK CI przeszedł test uruchomienia i jazdy na emulatorze Android API 35 z ARM64 przez translację, przy 540 × 960 i LOW, na ANGLE/SwiftShader. Dla Drift Park WINTER test sceny uzyskał p95 491,0 ms. Oddzielna próba driftu przy włączonym wyrzucie osiągnęła p95 1 133,8 ms, po wyłączeniu 981,7 ms. Są to różne scenariusze pomiarowe. [Dowód emulatora](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48077183182/artifacts/16173914577)

## Co pozostaje otwarte

1. C przy HIGH nadal ma kosztowne pierwsze tworzenie siatki. Limitowane okno i pamięć podręczna pomagają przy powrocie. Pojedynczy szybki przejazd przez nowe sektory ujawnia najgorsze klatki. Profil HIGH wymaga fizycznego telefonu przed decyzją wydawniczą.
2. W porównaniu do oryginalnego punktu odniesienia Sola krawędź C jest gładsza, szczególnie na ukośnej trasie. Na płaskim świetle z daleka dno koleiny nadal potrafi przypominać jednolity pas. Pełne pole SDF daje ostrzejszą sylwetkę wałka. Jednoznaczna równoważność wizualna i odbiór podczas jazdy wymagają akceptacji właściciela.
3. Stałe osadzenie opon zachowuje zaakceptowaną fizykę. Przy 120 mm rozbieżność między głębokim wizualnie dnem a pozycją piasty jest bardziej widoczna. Najbardziej wiarygodnym kompromisem w tym materiale jest 95 mm. Profil cienkiej powierzchni nadaje się do kolein błota i lokalnego pędzla Track Buildera. Pełna destrukcja, nawisy i wykopy w MAD JACK wymagają oddzielnych objętości i kolizji.
4. Pomiary fizycznego Androida, temperatura, bateria, liczniki sprzętowego GPU, długi przejazd z renderowaniem na telefonie i porównanie paneli urządzeń pozostają **NOT RUN**. Przy ocenie mobilnej nie należy przenosić oznaczenia PASS z maszyn programowych. Niektóre natywne uruchomienia desktopowe zgłaszały dwa zasoby pozostające przy zamykaniu. Surowe logi zachowują te komunikaty.

## Odtworzenie

Ustawienia automatyzacji to `WINTER3_MODE=A|B|C`, `WINTER3_DEPTH=55|80|95|120`, `WINTER3_PITCH=40|80|125`. Ostatnia opcja służy kontrolowanym porównaniom i zastępuje dobór jakości. Do benchmarku i galerii należy skopiować ten sam `game/tests/winter2_capture.gd` do osobnego checkoutu Winter 2.0. Wymagany jest natywny wyświetlacz z OpenGL oraz czysty profil. `tools/winter3/measure.py --baseline <projekt-Winter2> --candidate game --out <nowy-katalog>` zapisuje surowe próbki każdej klatki. `tools/winter3/gallery.sh <projekt-Winter2> <nowy-katalog>` odtwarza porównania. Zmienna `OUT_JSON` wskazuje plik raportu dla `tools/winter3/transect.gd` i `game/tests/winter3_endurance.gd`. Przy `SNOW_REALTIME=1` próba trwa pełne 30 minut. [Źródła pomiarów](tools/winter3) · [LAB i testy Android](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48080704355)

## Instalator, pomiar opóźnienia i dowody

**Końcowa wersja runtime `2f79f5c`.** Dokładny APK z odrębnego zadania CI zainstalowano, uruchomiono i sprawdzono na Android API 35. Pakiet jest podpisany v2/v3. Jego SHA-256 to `15d2e77a8ffe269c0cf4343119bd4e7da5df430e0dbc43a70e95993457fe669e`. Lokalny eksport tego samego źródła ma 124,158,724 B, czyli 118.41 MiB. Rozmiar archiwum ZIP z GitHub Actions wynosi 103 836 487 B. Identyfikatory obu podpisanych plików i metryki zapisano w JSON. [Pobierz zweryfikowany APK w ZIP](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48080704355/artifacts/16175509365) · [Wynik emulatora i podpis](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48080704355/artifacts/16175294820) · [Dane](labs/winter3/results/validation.json)

Końcowy emulator podał dla zimowego Parku medianę 628.1 ms i p95 1268.4 ms. W odrębnym teście driftu włączenie wyrzutu zmieniło p95 z 1424.1 do 1532.2 ms. Duża różnica między uruchomieniami tego samego emulatora wzmacnia potrzebę testu sprzętowego.

Osobny pomiar natywny na LOW, 360 × 640, śnieg 55 mm, 28 klatek na metodę. Każda zawiera faktyczny zapis kontaktu. Dolna granica zaczyna się po powrocie ze zmieniającego stan kroku fizyki, górna przed wejściem do tego kroku. Obie kończą się po synchronizacji narysowanej klatki. Wszystkie cztery końcowe mapy mają ten sam skrót. Zerowy koszt przebudowy kolizji wynika z zachowania istniejących kolizji drogi.

| Metoda | Kontakt → render, p95 dolna granica ms | Górna granica ms | Aktualizacja sceny p95 ms | Przebudowa siatki p95 ms/klatkę |
|---|---:|---:|---:|---:|
| Winter2 | 84.75 | 86.61 | 0.31 | 0.00 |
| A | 83.22 | 87.28 | 1.01 | 0.00 |
| B | 502.59 | 505.79 | 167.25 | 166.37 |
| C | 89.23 | 92.71 | 0.89 | 0.00 |

W natywnym Replay Studio klatka przy 2,75 s po przewinięciu do 0,25 s i ponownym powrocie ma identyczne bajty PNG. Zarówno Winter 2, jak i Winter 3 zgłosiły podczas zamykania testu wycieki sześciu tekstur GL tych samych rozmiarów. Wydzielony test pamięci mapy nie obejmuje tego etapu zamykania renderera.

* [Astra, Sol i hybryda](https://drive.google.com/file/d/1ibjXzcJoWedumnpEmzPoc-FuaQAA6J7k/view?usp=drivesdk) · [Metody przy 55 mm](https://drive.google.com/file/d/1JRoMEoQeEvuwSw1jgcU1cinAIKXkfqwb/view?usp=drivesdk) · [Cztery głębokości](https://drive.google.com/file/d/16e6Wq0U92z28zSTDxjuwv_OFToP4rBex/view?usp=drivesdk) · [Trzy rozdzielczości](https://drive.google.com/file/d/1uDCIZoBLPziFGgysAg9iKssHQrdvhMgc/view?usp=drivesdk)
* [Kompletny przejazd 1080 × 1920](https://drive.google.com/file/d/1m0xsPkFxj-h9x0BHkABsFL95ZUqMaRpv/view?usp=drivesdk) · [Dwa auta na tej samej nawierzchni](https://drive.google.com/file/d/1ogcwRDtFnAziyPAkdMM4MKximoNPE9RE/view?usp=drivesdk) · [Oryginalne PNG](https://drive.google.com/drive/folders/1xj2_b4K7laRwdjoTvFeOZ5MNzfny_hvG)
* [Surowe klatki benchmarku, telemetria, RAM i próby LAN](https://drive.google.com/file/d/10nGweqYuhjq1WSc4dVauBw03uETH2g8p/view?usp=drivesdk) · [Cały prywatny pakiet produkcyjny](https://drive.google.com/drive/folders/19HWSaZkTS31cOBQjMgOIcq_98pJuxBMt)

**Regresja końcowa.** Pełny zestaw Godota przeszedł zarówno na rewizji gałęzi, jak i jako kontrola PR. Wczesna próba lokalna nie zmieściła się w limicie długiej sesji, a powtórzenie ujawniło wolny pierwotny reconnect. Te próby zachowano w paczce razem z wynikiem końcowym. Dziewięć testów Pythona, 14 testów kanałów, porównanie chronionych zasobów, eksport desktopowy i zwykły kontrolny build Androida również przeszły. [Pełna regresja źródła](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48080704380) · [Regresja PR](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48080717267) · [Eksporty desktopowe](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48080717275)
