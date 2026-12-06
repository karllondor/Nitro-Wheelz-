# Nitro Wheelz — materiały dla Dotka

Wersja 2.0 · 6 grudnia 2026 · instrukcja dla wykonawców zadań i montażysty.

**Google Drive przechowuje pełne media. GitHub przechowuje historię, manifest i odnośniki.**
Kanoniczna ścieżka instrukcji: `main:docs/content-lab/MEDIA_WORKFLOW.md`.
Gałąź `main` przechowuje kanoniczne instrukcje, konfigurację i szablony.
Gałąź `content-lab` przechowuje redakcyjne historie, manifesty i rejestry pod opieką kolektora.
Nie scalać całych gałęzi gry, aby przenieść materiały.
Ten dokument zastępuje wcześniejsze propozycje wyboru magazynu i ustanawiania nowego harmonogramu.
Zasady wyglądu filmu pozostają w [STYLE_GUIDE.md](https://github.com/karllondor/Nitro-Wheelz-/blob/content-lab/docs/content-lab/STYLE_GUIDE.md).

## 1. Gdzie zapisujemy pliki

| Miejsce | Zawartość |
|---|---|
| Google Drive | Wszystkie nowe pełne zdjęcia, rendery, nagrania, audio, proxy, mastery i duże projekty montażu tworzone dla contentu |
| GitHub | Krótki `STORY.md`, manifest JSON, instrukcje, indeks, rejestr użytych ujęć i publikacji |
| GitHub, opcjonalnie | Do 3 miniatur na historię, każda nie większa niż 300 KiB (307 200 bajtów) |
| Repozytorium gry | Rzeczywiste assety i kod potrzebne grze, zgodnie z istniejącym workflow |

Reguła Drive dotyczy materiałów social/content. **Nie zakazuje assetów gry w Git.**
Nie usuwaj istniejących galerii ani historii binarnej przy wdrażaniu tej zasady.
Backfill może skopiować ich pełne pliki do Drive, zachowując stare źródło i jego commit.

Magazyn: [Nitro Wheelz Content Lab](https://drive.google.com/drive/folders/16kjqT6myF2dVagWOTrdq536Ry8WX8e4R).
Root folder ID: `16kjqT6myF2dVagWOTrdq536Ry8WX8e4R`.
Dokładne ID podfolderów i bieżących zadań odczytaj z [drive-config.json](drive-config.json).
Nie wyszukuj folderu po samej podobnej nazwie, gdy jego ID jest już zapisane.

- `01_STORIES`: materiały z kolejnych etapów zadań, w istniejącym folderze właściwego PR.
- `02_EPISODES`: projekt odcinka, narracja, master i podgląd.
- `03_BRAND`: zatwierdzone zasoby wyglądu i dźwięku używane przez montażystę.
- `90_INBOX`: pakiety oczekujące na przypisanie lub weryfikację.

Nie zmieniaj udostępniania folderu ani nie twórz publicznego zapisu. Użyj istniejącego dostępu.

## 2. Zapisuj proces podczas pracy

Przed zmianą zapisz stan początkowy i krótkie zdanie o celu dla gracza.
Po istotnej próbie lub feedbacku zachowaj wynik i powód kolejnej decyzji.
Po zmianie zapisz rezultat oraz dowód użycia, a także to, czego jeszcze nie sprawdzono.

| Etap | Minimalny zapis |
|---|---|
| Before / start | Obraz lub dźwięk punktu wyjścia, stan kodu i cel |
| Attempt / feedback | Istotna próba, obserwacja, decyzja i jej źródło |
| After / evidence | Aktualny rezultat i porównywalny obraz, klip lub audio |

Nie każdy commit wymaga nagrania. Zachowuj momenty, które zmieniają historię lub pokazują różnicę.
Nie każda historia wymaga porażki. Gdy pierwsza próba działała, zapisz właśnie to.
Jeśli before nie zostało nagrane, wpisz `missing`; nie inscenizuj błędu.
Nowy render historycznego stanu oznacz `reconstructed_render` z rzeczywistą datą wykonania.
Wykonuj go w izolowanym worktree znanego SHA; nie cofaj aktywnej gałęzi i nie odtwarzaj integracji.
Zamknięty lub zastąpiony PR nie jest poleceniem ponownego uruchomienia dawnego zadania.

## 3. Ujęcia gotowe do montażu

- Nowe klipy: zwykle **5–10 s**, cel **1080 × 1920, 9:16**, jeśli renderer i źródło to umożliwiają.
- Zapas przed/po akcji mieści się w długości klipu. Jedno ujęcie pokazuje jedno zjawisko.
- Nowe rendery zdjęciowe: preferowane **1080 × 1080, 1:1**, albo dobrze skomponowany portrait.
- Zachowaj obraz bez napisów montażowych, ozdobnych ramek i dodanej muzyki.
- Before/After: ta sama kamera, skala, poza i warunki, z wyjątkiem celowo zmienianej cechy.
- Audio Before/After: zgodne RPM/load, zachowane oryginały i odnotowane korekty poziomu.

Najpierw użyj istniejących capture scripts i replay dostępnych w wybranej wersji.
Nie buduj drugiego systemu nagrywania tylko dla tej paczki.
Jeśli dostępny jest wyłącznie mniejszy capture, podaj prawdziwe parametry i zapisz brak mastera.
Upscaling nie jest nowym detalem ani dowodem natywnego nagrania 1080p.
Archiwalne klipy, w tym diagnostyczny 12-sekundowy materiał replay, zachowuj w całości jako źródło.
Wybrany fragment 5–10 s jest osobnym plikiem pochodnym z zakresem czasu źródła.

Oryginał landscape pozostaje w Drive. Z planszy porównawczej wytnij logiczne panele.
Z pojedynczego obrazu wytnij przydatny kadr bez rozciągania proporcji auta.
Zapisz współrzędne cropu i powiązanie z oryginałem; nie nazywaj cropu nowym etapem pracy.
Render offline pokazuje wygląd. Test wydajności telefonu wymaga rzeczywistego materiału z urządzenia.

## 4. Historia i pochodzenie

Użyj [templates/STORY.md](templates/STORY.md) i [templates/media-manifest.example.json](templates/media-manifest.example.json).
Na gałęzi `content-lab` zapisuj paczkę pod `docs/content-events/YYYY-MM-DD/task-ID/source-SHA/v001/`.
Zapisz `workflow_version: "2.0"` oraz commit kanonicznej instrukcji w `workflow_commit_sha`, gdy znany.
Jeśli SHA nie jest jeszcze znany, wpisz `null` i rzeczywisty powód; nie wstawiaj SHA zadania gry.
Przy nieznanym stanie kodu użyj `source-unknown`; przy WIP oznacz go jawnie.
Nazwa katalogu jest identyfikatorem paczki, nie dowodem pochodzenia każdego kadru.
Każdy asset otrzymuje stabilne `asset_id` i `shot_id` oraz własne pola pochodzenia.

| Pole | Znaczenie |
|---|---|
| `archive_commit_sha` | Commit repo, w którym znaleziono zapisany plik |
| `depicted_code_sha` | Commit kodu/modelu faktycznie pokazany na obrazie lub słyszany w nagraniu |
| `event_at` / `captured_at` | Czas zdarzenia i rzeczywisty czas wykonania nagrania, osobno |
| `sha256` | Hash bajtów konkretnego pliku, obliczony po eksporcie |
| `drive.file_id` | ID faktycznie zapisanej kopii, zwrócone przez Drive |

**`archive_commit_sha` nie oznacza automatycznie `depicted_code_sha`.**
Przed/po w jednym arkuszu może pokazywać dwa różne commity; opisz panele osobno.
Nieznane wartości zapisuj jako `null` z powodem w `unknowns`, nie zgaduj.
Git blob SHA nie jest SHA-256 pliku. Podpisany URL pobrania nie jest trwałym linkiem.
Nie zapisuj tokenów, cookies, prywatnych próbek głosu ani danych logowania w publicznym repo.

## 5. Bezpośredni upload albo centralny uploader

**Ścieżka A:** agent ma działające połączenie Drive i dostęp do skonfigurowanego folderu.
Przesyła pliki, odczytuje zwrócone ID, sprawdza wynik i uzupełnia manifest.

**Ścieżka B:** agent nie ma konektora lub nie może użyć istniejącego dostępu w swoim środowisku.
Zapisuje pliki i manifest w swoim katalogu wynikowym, zachowuje je do odbioru i ustawia `WAITING_FOR_UPLOADER`.
Przekazuje centralnemu, już autoryzowanemu uploaderowi dokładną lokalizację, listę plików, rozmiary i SHA-256.
Uploader musi mieć rzeczywisty dostęp do tych plików; ścieżka lokalna na innym komputerze nie wystarcza.
Jeśli nie ma transportu, zgłoś konkretny brak i zachowaj paczkę. Nie wymuszaj nowych uprawnień.

Przed oznaczeniem assetu `VERIFIED` sprawdź: zwrócone file ID, folder docelowy, nazwę, rozmiar i dostępność.
Potwierdź hash zapisanej kopii przez checksum Drive lub pobranie, gdy jest to dostępne; zapisz metodę.
Brak takiego sprawdzenia zapisz jawnie — nie twierdź, że zweryfikowano bajty tylko na podstawie rozmiaru.
Po niepewnym wyniku uploadu najpierw sprawdź docelowy folder/ID. Nie twórz od razu drugiej kopii.
`READY_FOR_EDIT` wymaga poprawnych źródeł, dostępnych zweryfikowanych plików i czytelnego STORY.
Nie wymaga wymyślenia brakującej próby ani testu telefonu, którego nie wykonano.

## 6. Wersje i statusy

Nowa próba lub poprawka ma nowe `asset_id`, nazwę wersji i file ID; nie nadpisuj oryginału.
Przykład nazwy: `story-id__after__rear-brake__v002.mp4`.
Paczka `v002` wskazuje `supersedes_manifest`, ale poprzedni manifest pozostaje w historii.
Ten sam niezmieniony plik może być wskazany ponownie przez istniejące file ID i hash, bez uploadu kopii.
Jeden kolektor aktualizuje wspólny indeks na `content-lab`; nie prowadź równoległych zapisów do tego indeksu.
Pracujący agenci przekazują mu teksty i manifest albo zapisują własną paczkę w unikalnej ścieżce.
Nie wykonuj force-push ani scalania gałęzi gry na potrzeby publikacji metadanych.

| Stan | Znaczenie |
|---|---|
| `CAPTURE_PENDING` | Brakuje nagrania; wiadomo, co i jak zarejestrować |
| `WAITING_FOR_UPLOADER` | Materiał istnieje, ale czeka na dostępnego wykonawcę uploadu |
| `VERIFYING` | Trwa sprawdzanie plików lub wynik zapisu jest niepewny |
| `READY_FOR_EDIT` | Dotek może pobrać pliki i użyć opisanego materiału |
| `BLOCKED` | Konkretny problem wymaga rozwiązania; powód zapisany |

Osobno zapisuj stan funkcji, wynik testu właściciela i stan publikacji.
Gotowy materiał o eksperymencie nie oznacza wydania funkcji; udany upload do Drive nie oznacza publikacji Reela.
`draft`, `scheduled`, `published`, `failed` i `uncertain` opisują odcinek, nie jakość implementacji.

## 7. Odczyt przez Dotka i unikanie powtórek

Zachowaj istniejący harmonogram i publisher Dotka. Ten dokument nie tworzy crona ani drugiego zadania.
Przy uruchomieniu obecnego procesu:

1. Odczytaj nowe/zmienione manifesty od zapisanego kursora; kolejkuj tylko `READY_FOR_EDIT`.
2. Sprawdź aktualny status źródłowego PR, źródła zdań narracji i dostępność plików w Drive.
3. Porównaj `story_id + manifest_revision`, `asset_id`, `shot_id`, SHA-256 i zakresy klipów z rejestrem użycia.
4. Zarezerwuj wybraną historię pod `episode_id`, aby równoległe zadanie nie wybrało jej ponownie.
5. Wybierz jeden temat; nie powtarzaj zdjęcia jako wypełniacza. Crop/reencode nie tworzy nowego ujęcia.
6. Zapisz master i preview w Drive; w repo zachowaj plan montażu i identyfikatory wyników.
7. Publikuj w istniejącym zakresie zgody; zapisz faktyczny post ID/URL i użyte assety.
8. Przy `uncertain` sprawdź stan zdalny przed retry. Przy braku historii wybierz nieużyty materiał lub szkic.

Rejestr zapisuje też materiały zarezerwowane i zaplanowane, nie tylko już opublikowane.
Brak dostępu do dawnych publikacji oznacz jako niepełny rejestr, nie pewność braku duplikatów.
Kursor odczytu i oczekujące manifesty przechowuj tak, aby późniejsze `READY_FOR_EDIT` nie zostało pominięte.

## 8. Krótki handoff wykonawcy

`STORY ID | PR + SHA | BEFORE | ATTEMPT/FEEDBACK | AFTER | DRIVE/MANIFEST | BRAKI | STATUS`

Podaj, co rzeczywiście zapisano i sprawdzono. Sam komentarz w GitHubie nie uruchamia uśpionego agenta.
Nie opisuj kolektora, renderera lub harmonogramu jako działającego bez wyniku ich rzeczywistego uruchomienia.
