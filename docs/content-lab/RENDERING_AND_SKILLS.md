# Renderowanie, możliwości Dotka i przenoszenie skills

## Kontrola jakości 2.2 — obowiązuje przed kosztowną produkcją

Odczytaj aktualny main:docs/content-lab/CONTENT_QUALITY.md. Przed TTS, montażem i renderowaniem wariantów zatwierdź wszystkie wybrane źródła, także supporting_media. Po eksporcie zatwierdź cały dokładny master. Uruchom tools/content_quality_check.py z właściwym --stage oraz aktualnym --holds docs/content-lab/quality/holds.json i zachowaj wynik. Wyłącznie PASS pozwala przejść do następnego etapu. Parametry ffprobe i poprawny upload nie dowodzą jakości jazdy. Narzędzie nie jest detektorem kolizji i nie instaluje hooka publishera.

Stan dokumentacji: **6 grudnia 2026**. Standard produkcyjny Nitro Wheelz Content Lab.

Seria: **Dev Log**. Aktualny podział źródeł i obowiązki wykonawców określa [kanoniczny workflow 2.1](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md): wszystkie pełne media na Drive w oryginalnej jakości, opisy/manifesty/indeks w Git. Nagrania Karlla odbieraj zgodnie z [OWNER_CAPTURE_INBOX.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/OWNER_CAPTURE_INBOX.md).

## 1. Co wiemy, a co trzeba zmierzyć

Dotek jest agentem, który zleca i wykonuje pracę za pomocą dostępnych narzędzi. Długość i jakość filmu zależą od materiałów, renderera, ustawień eksportu i środowiska wykonawczego. W sprawdzonej dokumentacji OpenAI nie znaleziono uniwersalnego limitu montowanego filmu wynoszącego 45 sekund ani maksymalnej rozdzielczości 720p. Nie oznacza to nieograniczonego czasu pracy lub transferu.

Przeanalizowana kopia przykładowej rolki miała 45,1 s, 720 × 1280, 30 FPS, H.264 i około 1,48 Mb/s strumienia obrazu. **To parametry jednego pliku, nie specyfikacja możliwości Dotka.** Nie ustalono, czy była to kopia podglądowa, oryginalny eksport czy plik zmniejszony przy dostarczeniu. Metadane eksportu wskazują na FFmpeg/x264, ale nie ujawniają całej konfiguracji zadania.

Nie przypisuj Dotkowi sprzętu, bibliotek ani uprawnień znalezionych w innym wątku lub środowisku ChatGPT. Raport możliwości musi powstać w środowisku, które rzeczywiście wyrenderuje film.

Źródło funkcji Dot: https://help.openai.com/en/articles/20001530-getting-started-with-your-dot

## 2. Master, plik publikacyjny i lekki podgląd

Przyjmujemy trzy osobne zastosowania plików. Mniejszy podgląd nie zastępuje mastera.

| Plik | Zastosowanie | Proponowane parametry |
|---|---|---|
| Źródła i projekt montażu | Ponowny eksport bez kolejnych generacji kompresji | Oryginalne klipy, grafiki, audio, fonty i projekt/JSON |
| Master publikacyjny | Upload do wybranego kanału | 1080 × 1920, 9:16, MP4, H.264, `yuv420p`, AAC 48 kHz |
| Podgląd | Szybka kontrola i wygodne przesłanie | Np. 720 × 1280, odpowiednio mniejszy bitrate, wyraźnie oznaczony jako preview |

Ustalony tutaj master jest wysokiej jakości plikiem publikacyjnym, nie obietnicą bezstratnego archiwum. Oryginalne źródła i projekt umożliwiają ponowny eksport.

**FPS:** domyślnie 30 dla narracji i materiałów opartych na zdjęciach. 60 stosować do ruchu nagranego lub poprawnie odtworzonego w 60 FPS, gdy przynosi widoczną korzyść. Powielanie klatek 30 FPS nie zwiększa płynności źródła. Samo przeskalowanie istniejącego 720p nie odzyskuje detalu; napisy i grafiki należy ponownie wyrenderować z oryginałów.

**Początkowy preset x264:** CRF 18–20 i preset `medium`, następnie kontrola faktycznego obrazu oraz wielkości pliku. Gdy pipeline wymaga docelowego bitrate, punktem startowym są 8–12 Mb/s dla 1080p30 oraz 12–20 Mb/s dla dynamicznego 1080p60. To zalecenia produkcyjne do sprawdzenia, nie wymogi ani limity Instagrama, TikToka lub YouTube.

Nie należy równocześnie wymuszać wszystkich powyższych metod regulacji bitrate bez świadomego ustawienia kodera. Wybierz kontrolę jakości albo świadomie skonfigurowany profil z ograniczeniem bitrate. Większa liczba Mb/s nie poprawi kompozycji, nie powiększy napisów ani nie uzupełni brakujących ujęć.

Zachowuj wariant z narracją i dźwiękami gry bez wtopionej muzyki, jeżeli muzyka będzie dodawana w aplikacji publikacyjnej. Zapisuj oddzielnie źródłową narrację i dźwięki gry. Mono jest poprawne dla pojedynczego lektora; nie zastępuje oryginalnego miksu stereo, jeśli ten stanowi część materiału.

Dokumentacja opcji kodera: https://ffmpeg.org/ffmpeg-codecs.html

## 3. Jednorazowy benchmark zamiast zgadywania limitów

Wykonawca przygotowuje `render_capabilities.json` i krótki raport czytelny dla człowieka. Nie zapisuje sekretów, tokenów, prywatnych zmiennych środowiskowych ani pełnych danych kont.

Raport zawiera:

1. Nazwę faktycznie używanego środowiska, datę, system oraz wersje potrzebnych narzędzi.
2. Dostępne CPU, RAM, wolne miejsce i enkodery. GPU odnotować tylko po sprawdzeniu, nie na podstawie założenia.
3. Rozdzielczość, FPS i długość wejść; nazwę szablonu, preset i polecenie renderu bez sekretów.
4. Czas renderowania, peak memory jeżeli dostępny, wynik `ffprobe`, rozmiar i sumę SHA-256 eksportu.
5. Wynik kontroli obrazu, napisów i dźwięku.
6. Przy błędzie: dokładny etap, komunikat, przyjętą poprawkę i wynik ponownej próby.

### Próba A — 10 sekund

Użyj reprezentatywnego fragmentu w **1080 × 1920**: dynamiczny gameplay, duży nagłówek, napisy, narracja i jedno rzeczywiste przejście. Nie benchmarkuj wyłącznie czarnego tła z tekstem, jeżeli odcinek będzie zawierał dym i szybką kamerę.

Najpierw sprawdź wariant 30 FPS. Wariant 60 FPS wykonuj, jeżeli przewiduje go odcinek i źródło. Obejrzyj wynik w rzeczywistym rozmiarze podglądu telefonu. Zapisz wartości z pomiaru, nie szacunki.

### Próba B — pełny odcinek około 45 sekund

Użyj tego samego szablonu i pełnego miksu. Sprawdź narastające zużycie pamięci, poprawne zakończenie pliku, synchronizację końcówki i czas eksportu. Wynik pozwala dobrać zapas czasu przed publikacją.

### Jeżeli potrzebne jest zmniejszenie pliku

Podaj osobno rozmiar mastera i proxy oraz powód redukcji: limit konkretnego kanału dostarczenia, wymaganie publikatora, brak miejsca, timeout albo świadomie wybrany lekki podgląd. Zachowaj master. Nie obniżaj automatycznie jakości publikacji tylko po to, żeby łatwiej przesłać preview.

Dostępność GPU ani skuteczność uploadu nie są potwierdzone samym udanym renderem. Render, dostarczenie i publikacja to osobne wyniki.

## 4. Chmura i Ubuntu

Dot może pracować na własnym komputerze w chmurze, tworzyć zadania w przygotowanym środowisku Codex Cloud oraz korzystać z podłączonego komputera użytkownika. Według OpenAI lokalny dostęp wymaga osobnego połączenia w aplikacji desktopowej. Samo Codex/Work Sync nie daje dostępu Dotkowi.

Po stronie użytkownika: profil Dotka → **Computers → Your computer → Allow access**. Komputer powinien być online z otwartą aplikacją. Konkretne nazwy i dostępność opcji należy sprawdzić w zainstalowanej wersji.

Rekomendowany podział pracy:

| Zadanie | Preferowany wykonawca |
|---|---|
| Wybór historii, scenariusz, opis, kolejność ujęć | Dotek |
| Przechowywanie identyfikatorów materiałów i dziennika publikacji | Repozytorium i indeks materiałów |
| Renderowanie scen Godot/Blender i pełnego montażu | Przygotowane środowisko z rzeczywistym dostępem do źródeł |
| Kontrola techniczna | Skrypt plus obejrzenie wyniku |
| Publikacja | Dotek przez już skonfigurowany, uprawniony kanał |

Ubuntu może ułatwić dostęp do źródeł, zainstalowanych fontów i skryptów. Jakość nadal zależy od materiałów i ustawień; lokalny komputer nie gwarantuje lepszego obrazu ani krótszego renderu.

Release notes OpenAI wymieniają aplikację Linux w public preview dla Ubuntu 24.04/26.04 LTS, Debiana 13 oraz Fedory 43/44. Obsługa przeglądarki jest dostępna, natomiast sterowanie innymi natywnymi aplikacjami przez GUI nie jest jeszcze obsługiwane. Dlatego ten workflow opiera się na CLI/skryptach, a nie na obietnicy automatycznego klikania w dowolnym edytorze wideo.

Źródła:

- https://help.openai.com/en/articles/20001530-getting-started-with-your-dot
- https://help.openai.com/en/articles/6825453-chatgpt-release-notes — sekcja „Linux desktop”.

## 5. JSON, FFmpeg i Remotion

JSON może opisywać historię montażu: źródła, czas wejścia i wyjścia, tekst, kadrowanie, animacje oraz miks. Nie jest formatem obrazu ani samodzielnym rendererem. Może być podstawą powtarzalnej produkcji, jeżeli szablon ma poprawne reguły.

**Nie wymieniaj działającego renderera tylko dlatego, że steruje nim JSON.** Najpierw sprawdź, czy potrafi wykonać potrzebne cropy, typografię, przejścia i miks. Dla prostszych odcinków wystarczają dobrze przygotowane skrypty FFmpeg. Remotion jest opcją dla parametryzowanych kompozycji i bardziej złożonych animacji; oficjalnie przyjmuje input props z JSON oraz rozmiar, FPS i czas kompozycji.

Minimalne zależności do zinwentaryzowania:

| Warstwa | Potrzebne składniki |
|---|---|
| Media i kontrola | FFmpeg, ffprobe, dostępny koder H.264/AAC, skrypt metadanych i checksum |
| Szablon FFmpeg | Python lub Node, jeśli wymaga ich istniejący skrypt; potrzebne filtry, np. obsługa napisów ASS |
| Szablon Remotion | Zgodne wersje Node i pakietów zapisane w lockfile; zależności przeglądarki wskazane przez używaną wersję |
| Wygląd | Faktyczne pliki zatwierdzonych fontów i zasobów, nie tylko ich nazwy |
| Narracja | Zatwierdzone źródło głosu twórcy oraz sposób uzyskania czasów wypowiedzi/napisów |
| Capture | Wersja Godota zgodna z projektem; potrzebne importy i zasoby; właściwy renderer |
| Publikacja | Działające połączenie z wybranym serwisem i weryfikowalny wynik uploadu |

Wersje zależności zapisz w projekcie. Zmiany szablonu powinny mieć numer wersji, żeby dało się odtworzyć wygląd starszego odcinka.

Źródła:

- https://www.remotion.dev/docs/passing-props
- https://www.remotion.dev/docs/composition
- https://ffmpeg.org/ffmpeg.html

## 6. Przenoszenie skilla Claude’a

Instrukcje, przykłady, skrypty i zasoby skilla można adaptować. Claude Code używa standardu Agent Skills i rozszerza go własnymi funkcjami. OpenAI również opisuje skills jako `SKILL.md` z instrukcjami i opcjonalnymi zasobami. Nie wynika z tego pełna zgodność każdej konkretnej paczki.

Przed instalacją konkretnego skilla:

1. Przeczytaj cały `SKILL.md`, skrypty i wskazane zależności.
2. Zachowaj zasady montażu, storyboardy, przykłady i użyteczne szablony.
3. Dostosuj nazwy narzędzi, ścieżki i rozszerzenia specyficzne dla Claude Code.
4. Sprawdź dostępność wymaganych programów, fontów i usług w środowisku wykonawcy.
5. Przetestuj jeden rzeczywisty odcinek przed włączeniem do codziennej produkcji.

Skill opisuje procedurę; nie instaluje automatycznie programu, nie zapewnia GPU i nie udziela uprawnień do konta. Ten dokument nie jest zainstalowanym skillem i nie potwierdza dostępności nieprzejrzanej paczki Claude’a.

Źródła:

- https://code.claude.com/docs/en/skills
- https://developers.openai.com/plugins/concepts/skills
- https://help.openai.com/en/articles/20001066-skills-in-chatgpt

## 7. Krótkie ujęcia z Godota: wykorzystaj istniejący replay

W repozytorium istnieje już praca nad nagrywaniem przejazdów i Cinematic Replay Studio w **PR #118**. Należy rozszerzyć tę implementację po jej integracji, zamiast budować drugi system od zera. Przy każdym zadaniu sprawdź aktualny stan PR i faktyczną bazę; otwarty PR nie oznacza automatycznie obecności funkcji w wydanej wersji.

W odczytanym punkcie kontrolnym:

- Automatyczny montage: 60 s, 640 × 360, 12 FPS, bez dźwięku — materiał diagnostyczny.
- Demonstracja portrait UI: 390 × 844, 30 FPS, bez dźwięku — materiał kontrolny interfejsu.
- Rejestracja pozycji replay: 30 Hz, limit przechowywanego przejazdu 10 minut — parametr funkcji gry, nie limit długości filmu Dotka.

Nie traktuj tych eksportów jako gotowych masterów 1080 × 1920. Rozszerzenie powinno zapewnić osobny profil social: poprawną kamerę portrait, zamierzony fragment przejazdu, odpowiednie tempo odtwarzania oraz dźwięk, jeżeli dany temat go wymaga. Eksport 60 FPS wymaga sprawdzenia płynności interpolacji replay i synchronizacji audio; samo ustawienie 60 w nagłówku pliku nie wystarczy.

Godot Movie Maker zapisuje obraz i audio poza czasem rzeczywistym. Można ustalić FPS i liczbę klatek, więc daje się przygotować krótkie ujęcia 5–10 sekund. To dobre narzędzie dla kontrolowanych przejazdów i kamer. Rozdzielczość wynika z konfiguracji viewportu; każdorazowo należy ją potwierdzić w wyjściowym pliku.

Schemat wywołania do dostosowania do istniejącego capture/replay, **nie gotowy, przetestowany preset Nitro**:

```bash
godot --path /path/to/project \
  --write-movie /path/to/output/shot.avi \
  --fixed-fps 60 \
  --quit-after 600 \
  --resolution 1080x1920
```

600 klatek przy 60 FPS daje 10 sekund. Ta komenda sama nie uruchamia właściwego przejazdu, nie wybiera kamery i nie pomija menu. To musi zapewnić istniejący skrypt capture lub scena.

**Rozróżnienie materiałów:** w nowych manifestach używaj pola `source_kind`: `offline_render`, `replay_studio`, `device_recording` (przy potwierdzonym urządzeniu), `other` lub `unknown`. Dawne opisy `realtime_capture` i `device_capture` zachowaj jako historyczne dane metody; nie nadpisuj ich ani nie wnioskuj o urządzeniu wyłącznie z etykiety. Plik danych replay oznacz `replay_data`; wymaga odtworzenia do filmu. Płynny render offline nie potwierdza wydajności na telefonie. Do historii o FPS, sterowaniu lub zachowaniu konkretnego urządzenia używaj odpowiedniego realnego nagrania.

Źródła projektu, punkt kontrolny `53baab7f075316357702c1e2e966c55eea08dd01`:

- https://github.com/karllondor/Nitro-Wheelz-/pull/118
- https://github.com/karllondor/Nitro-Wheelz-/blob/53baab7f075316357702c1e2e966c55eea08dd01/docs/dev/handoffs/v0167-task02-cinematic-replay.md
- https://github.com/karllondor/Nitro-Wheelz-/blob/53baab7f075316357702c1e2e966c55eea08dd01/game/tests/replay/capture_montage.gd

Dokumentacja Godota:

- https://docs.godotengine.org/en/stable/tutorials/animation/creating_movies.html
- https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html

## 8. Kontrola przed przekazaniem do publikacji

Sprawdź rzeczywisty eksport, nie tylko JSON: rozdzielczość i FPS, czytelność napisów, poprawny kadr, zgodność obrazu z narracją, brak niezamierzonych powtórek, synchronizację audio oraz końcówkę pliku. Odsłuchaj próbkę i finał; sam pomiar głośności nie potwierdza dobrego brzmienia.

Przy materiale o Engine Synth pokaż i zachowaj rzeczywisty dźwięk odpowiedniego buildu. Nie zastępuj go efektowną biblioteką silników w sposób sugerujący, że tak brzmi gra. Jeżeli nie da się potwierdzić materiału, pozostaw temat jako wymagający źródła i wybierz inną udokumentowaną historię.

Zapisz rezultat: `rendered`, `checked`, `published` wraz z identyfikatorem filmu, wersją szablonu i faktycznym linkiem publikacji. Udany render nie jest dowodem publikacji.


Dla pełnego zestawu ze zdjęciami lub innym nieobsługiwanym formatem zastosuj udokumentowane manual_complete z CONTENT_QUALITY.md (źródła i eksport), bez pomijania źródeł i bez fikcyjnego CLI PASS. Aktywne blokady i wszystkie wymagania jakości pozostają obowiązkowe.
