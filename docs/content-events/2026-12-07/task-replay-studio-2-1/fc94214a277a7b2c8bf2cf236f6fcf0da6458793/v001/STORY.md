# Jeden drift, siedem aut i ujęcie z drona

**NW-REPLAY-STUDIO-2-1 · v001 · Dev Log · Create**

Producentem materiału jest agent. Funkcja jest zaimplementowana na gałęzi roboczej. Test właściciela pozostaje otwarty. Zdarzenie i zapis pochodzą z 7 grudnia 2026, UTC. [Manifest wszystkich oryginałów i pochodnych](manifest.json)

Gracz może zatrzymać zapisany drift, podmienić samochód i obejrzeć ten sam zakręt z drona. Dron czyta kierunek ruchu i wychylenie nadwozia. W klipie widać, jak zza KITSUNE przesuwa się na bok, kiedy auto wchodzi w poślizg.

## Co pokazał zapis

| Etap | Obserwacja i decyzja |
| --- | --- |
| Przed zmianą | O 5,000 s bazowy czerwony samochód zostawiał smugę w wyścigu. W replayu smuga prawie znikała. Oba obrazy mają identyczną kamerę i wejście kierowcy. Zachowano pierwotne PNG z AUTO i osobną rekonstrukcję bazy w ULTRA. |
| Pierwsza próba | Wspólne materiały i właściwe tylne koła pomogły, ale częstotliwość odświeżania nadal wpływała na gęstość dymu. Wprowadziliśmy zapis chwil włączenia i wyłączenia emisji oraz wspólny krok 120 Hz. |
| Próba filmu | Pierwszy zapis Movie Writer miał 1280 × 720. Zachowaliśmy go. W kopii projektu do nagrań ustawiliśmy pionowy viewport i nagraliśmy ujęcie ponownie w natywnym 1080 × 1920. |
| Po zmianie | W parze ULTRA średnia bezwzględna różnica wartości RGB w ustalonym obszarze smugi wyniosła 0,1154 wobec 59,69 w bazie. Kontakt opon z asfaltem zmierzono na wierzchołkach siatki. Największa odległość dla siedmiu aut na Ovalu wyniosła 1,19 mm. |

## Materiał do montażu

1. Otwórz ujęcia `ultra-before/live.png` i `ultra-before/replay.png`. Zestaw je w tej kolejności z `ultra-after/live.png` i `ultra-after/replay.png`. To ta sama sekunda, czerwone auto, seed 2201, światło DAY i ten sam kadr. Plansza `porownanie-dymu.png` służy do szybkiego porównania. Każdy panel ma osobny oryginał 1080 × 1920.
2. Zdjęcia `car-*.png` pokazują siedem modeli na jednej zapisanej pozie przy 5,000 s i GOLDEN_HOUR. Są ujęciami roboczej wersji. Wariant `car-flame.png` jest przeznaczony wyłącznie do wewnętrznej oceny.
3. W `drone-portrait.mp4` sześć sekund czystego obrazu pokazuje zmianę ustawienia drona. Źródłem są klatki 18–197 pełnego filmu, czyli przedział od 0,600 s do 6,600 s zapisu i od 2,000 s do 8,000 s replaya. Pionowy master FFV1 z PCM zawiera pełne wejście i wyjście. Oryginalne 199 plików PNG i WAV znajdują się w osobnym archiwum. Audio pochodzi z miksu gry. Silnik KITSUNE jest syntezowany z danych przejazdu.
4. `exported-photo.png` to wynik użycia funkcji eksportu na Linuksie. Plik `ultra-exported-photo.png` pochodzi z tego samego przycisku i pokazuje KITSUNE przy 6,200 s w pełnym 1080 × 1920. `ui-paused.png` i `ui-camera-list.png` pokazują wejście do funkcji z transportu i listy kamer.

**Proponowane pierwsze zdanie** „Co zobaczy dron, gdy ten sam zakręt przejedzie inne auto?”

## Pochodzenie i przekazanie

- Godot 4.7.2, Debian 13, GL Compatibility, Mesa llvmpipe. W ujęciach ULTRA gra renderowała obraz 1080 × 1920 z natywną skalą. Sterownik korzystał z obsługiwanego atlasu 4096. Płynność telefonu wymaga pomiaru na urządzeniu.
- Bazę QA identyfikuje `634836d`. Portret i porównanie po zmianie pokazują kod `9d7b244`. Późniejszy `fc94214` rozszerza nazwy przeszkód do wykrycia i testy. Nieznane identyfikatory wcześniejszych drzew roboczych są opisane przy konkretnych plikach.
- **CONTENT_PLAN** obejmował porównanie tego samego przejazdu, kontakt kół i ujęcie alternatywnego auta z drona. **WORKFLOW_REF** to kanoniczne `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, workflow 2.1.
- **CONTENT_STATUS** `WAITING_FOR_UPLOADER`. Paczka do odbioru z tej sesji to `replay-studio-2-1-dev-log.zip`. Zawiera pliki w oryginalnej jakości, sumy SHA-256, tę historię i wyniki QA. Docelowym katalogiem nadrzędnym na Drive jest `01_STORIES` o ID `13hrcVACoPZYjcIlg9Z-VjcSaRDf_6Pp9`. Potwierdzenie zapisu i identyfikatory kopii pozostają do uzupełnienia po transferze.
- Metadane są przygotowane dla kolektora gałęzi `content-lab`. Odcinek ma status draft. Wcześniejsze wykorzystanie i numer odcinka są nieznane. Do akceptacji pozostał test na fizycznym Androidzie.
