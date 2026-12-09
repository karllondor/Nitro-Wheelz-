# Nitro Wheelz — materiały dla Dotka

Wersja 2.2 · 9 grudnia 2026 · instrukcja dla wykonawców zadań i montażysty.

**Dev Log: codzienny dziennik postępów Nitro Wheelz. Wszystkie pełne media przechowujemy na Google Drive. GitHub przechowuje historię, manifest, indeks i odnośniki.**

Decyzja właściciela z 6 grudnia 2026: obrazy, filmy, audio, oryginały i mastery contentowe mają jedno miejsce na Drive. Ta wersja zastępuje wcześniejszy wariant promptów „zdjęcia w GitHubie, filmy na Drive”. Obowiązek jest częścią zwykłej pracy nad każdym kolejnym zadaniem, od jego rozpoczęcia do przekazania wyniku. Osobny trigger służy wyłącznie jednorazowemu zebraniu obecnych siedmiu zadań.
Kanoniczna ścieżka instrukcji: `main:docs/content-lab/MEDIA_WORKFLOW.md`.
Gałąź `main` przechowuje kanoniczne instrukcje, konfigurację i szablony.
Gałąź `content-lab` przechowuje redakcyjne historie, manifesty i rejestry pod opieką kolektora.
Nie scalać całych gałęzi gry, aby przenieść materiały.
Ten dokument zastępuje wcześniejsze propozycje wyboru magazynu i ustanawiania nowego harmonogramu.
Zasady wyglądu filmu pozostają w [STYLE_GUIDE.md](https://github.com/karllondor/Nitro-Wheelz-/blob/content-lab/docs/content-lab/STYLE_GUIDE.md).

## Kontrola jakości 2.2 — przed kosztowną produkcją

Obowiązuje [CONTENT_QUALITY.md](CONTENT_QUALITY.md). Producent planuje i ocenia jazdę; Dotek wymaga osobnego raportu jakości każdego wybranego źródła **przed lektorem i montażem** oraz raportu dokładnego finalnego eksportu **przed publikacją lub planowaniem**. Dotyczy to także supporting_media, luźnych linków i plików Karlla.

SOURCE_QUALITY i FINAL_QUALITY: APPROVED / REJECTED / REVIEW_REQUIRED. READY_FOR_EDIT, poprawny upload i media_inspected=true nie zastępują tych werdyktów. Brak oceny zatrzymuje właściwy etap. Starsze materiały ocenia się przy kolejnym użyciu, bez masowego ponownego renderowania archiwum. Nagranie z wypadkiem może służyć wyłącznie jawnie opisanej historii błędu, nigdy przypadkowemu pokazowi efektownego driftu.

Aktualny rejestr blokad: content-lab:docs/content-lab/quality/holds.json. Narzędzie kontrolne: content-lab:tools/content_quality_check.py. Wykonawca zapisuje wynik faktycznego uruchomienia, dokładne hashe, zakresy oraz sposób oględzin/odsłuchu. Dokument i skrypt nie są samodzielnym obserwatorem ani automatycznym detektorem kolizji.

## 1. Gdzie zapisujemy pliki

| Miejsce | Zawartość |
|---|---|
| Google Drive | Wszystkie nowe pełne zdjęcia, rendery, nagrania, audio, proxy, mastery i duże projekty montażu tworzone dla contentu |
| GitHub | Krótki `STORY.md`, manifest JSON, instrukcje, indeks, rejestr użytych ujęć i publikacji |
| GitHub, opcjonalnie | Do 3 miniatur na historię, każda nie większa niż 300 KiB (307 200 bajtów) |
| Repozytorium gry | Rzeczywiste assety i kod potrzebne grze, zgodnie z istniejącym workflow |

Reguła Drive dotyczy materiałów social/content. **Nie zakazuje assetów gry w Git.**
Nie usuwaj istniejących galerii ani historii binarnej przy wdrażaniu tej zasady.
Istniejące archiwum pozostaje na miejscu. Nie wykonuj masowej migracji. Dla wybranej historii można przekazać brakujący oryginał do Drive, zapisując stare źródło i jego commit; istniejącej zweryfikowanej kopii nie przesyłaj ponownie.

Magazyn: [Nitro Wheelz Content Lab](https://drive.google.com/drive/folders/16kjqT6myF2dVagWOTrdq536Ry8WX8e4R).
Root folder ID: `16kjqT6myF2dVagWOTrdq536Ry8WX8e4R`.
Dokładne ID podfolderów i bieżących zadań odczytaj z [drive-config.json](drive-config.json).
Nie wyszukuj folderu po samej podobnej nazwie, gdy jego ID jest już zapisane.

- `01_STORIES`: materiały z kolejnych etapów zadań, w istniejącym folderze właściwego PR.
- `02_EPISODES`: projekt odcinka, narracja, master i podgląd.
- `03_BRAND`: zatwierdzone zasoby wyglądu i dźwięku używane przez montażystę.
- `04_KARLL_TESTS`: nagrania, zdjęcia i eksporty Replay Studio wrzucane bezpośrednio przez Karlla; opis oraz manifest tworzy Dotek.
- `90_INBOX`: pakiety oczekujące na przypisanie lub weryfikację.

Nie zmieniaj udostępniania folderu ani nie twórz publicznego zapisu. Użyj istniejącego dostępu.

## 2. Stały obowiązek przy każdym zadaniu

Każdy uruchomiony agent wykonuje ten etap bez osobnego polecenia contentowego. Przy starcie, wznowieniu i końcowym handoffie odczytaj aktualną instrukcję oraz konfigurację z kanonicznego main, również gdy lokalna gałąź zawiera starszą kopię. Zapisz użyty commit. Niedostępny odczyt zgłoś jako konkretny brak; zachowaj materiały i znaną wersję instrukcji, zamiast pomijać cały etap.

- **Start:** wpisz CONTENT_PLAN w istniejący handoff: cel, plan before/after, źródłowy build i rzeczywisty dostęp do Drive.
- **Praca:** zachowuj istotne próby, obserwacje, feedback i rezultaty, zanim nadpiszesz pliki robocze.
- **Koniec:** dostarcz STORY.md, manifest i media; wpisz CONTENT_STATUS oraz linki w raporcie i PR. NO_MEDIA_NEEDED wymaga konkretnego uzasadnienia i krótkiego opisu postępu.

Dokument nie uruchamia uśpionych agentów. Nowe zwykłe zadanie uruchamia sesję, a agent ma w niej wykonać content handoff jako część zadania. Nie jest potrzebny kolejny prompt pingujący o materiały.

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

## 3. Oryginalna jakość i ujęcia gotowe do montażu

**Przesyłaj najlepszy dostępny oryginał bez zmniejszania ani ponownego kodowania tylko na potrzeby transferu.** Zachowaj natywną rozdzielczość, rzeczywiste FPS, bitrate i audio. Wymiary 1080 × 1920 są celem krótkiego filmu, a nie limitem jakości źródeł. Pełne nagranie oraz oryginalny render pozostają zachowane; fragment, crop, proxy i lekki podgląd są oddzielnymi plikami z powiązaniem do źródła. Dotek pobiera oryginalny plik po Drive file ID, nie zapisuje miniatury ani obrazu odtwarzacza jako materiału do montażu.

Pliki lokalne agenta są etapem roboczym. Dostarczenie jest potwierdzone dopiero przez dostępny plik na Drive i manifest z wynikiem weryfikacji. Zachowaj lokalny oryginał do potwierdzenia odbioru; nie wymuszaj generowania sztucznie większego pliku ani upscalingu.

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
Zapisz `workflow_version: "2.2"` oraz commit kanonicznej instrukcji w `workflow_commit_sha`, gdy znany.
Jeśli SHA nie jest jeszcze znany, wpisz `null` i rzeczywisty powód; nie wstawiaj SHA zadania gry.
Przy nieznanym stanie kodu użyj `source-unknown`; przy WIP oznacz go jawnie.
Nazwa katalogu jest identyfikatorem paczki, nie dowodem pochodzenia każdego kadru.
Każdy asset otrzymuje stabilne `asset_id` i `shot_id` oraz własne pola pochodzenia. Schemat JSON pozostaje zgodny z 2.0; starsze manifesty są nadal obsługiwane bez przepisywania historii. W nowych zapisach dodaj series="Dev Log", producenta (agent/karll/unknown), source_kind i jawny wynik testu właściciela, jeśli jest znany. Szczegóły dla nagrań właściciela: [OWNER_CAPTURE_INBOX.md](OWNER_CAPTURE_INBOX.md).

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
`READY_FOR_EDIT` opisuje poprawne źródła, dostępne zweryfikowane pliki i czytelny STORY. Do faktycznego montażu dodatkowo wymagany jest SOURCE_QUALITY=APPROVED dla wszystkich wybranych plików i zakresów; sam status paczki nie udziela akceptacji jakości.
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
| `READY_FOR_EDIT` | Pliki i historia są dostępne; użycie wymaga osobnego SOURCE_QUALITY=APPROVED |
| `BLOCKED` | Konkretny problem wymaga rozwiązania; powód zapisany |
| `NO_MEDIA_NEEDED` | Zadanie nie wymaga nowych mediów; konkretny powód i krótki opis postępu zapisane |

Osobno zapisuj stan funkcji, wynik testu właściciela i stan publikacji.
Gotowy materiał o eksperymencie nie oznacza wydania funkcji; udany upload do Drive nie oznacza publikacji Reela.
`draft`, `scheduled`, `published`, `failed` i `uncertain` opisują odcinek, nie jakość implementacji.

## 7. Dev Log — odbiór przez istniejący proces Dotka

Zachowaj istniejący harmonogram i publisher Dotka. Dev Log ma pokazywać codzienny postęp: implementację, próbę, błąd ujawniony w teście, feedback, decyzję lub poprawkę. Nie wymaga codziennego wydania gry. Zwykle 20–35 s; podsumowanie tygodnia 40–55 s. Nie twórz nowego crona, drugiego zadania ani osobnego collectora. Collector oznacza rolę w istniejącym procesie, a nie usługę uruchomioną przez ten dokument.

Przy każdym uruchomieniu obecnego procesu:

1. Odczytaj kanoniczne instrukcje i konfigurację main oraz indeks historii na content-lab. Wylistuj również wszystkie nowe/zmienione manifesty pod docs/content-events/**/manifest.json i porównaj z indeksem. Zarejestruj dostępne paczki, których worker jeszcze nie dodał do wspólnego indeksu; indeks nie jest jedynym źródłem odkrywania.
2. Sprawdź dwa źródła: nowe/zmienione manifesty agentów oraz pliki w 04_KARLL_TESTS. Przejrzyj też wcześniej oczekujące wpisy. Pliki Karlla nie muszą mieć gotowego manifestu; utwórz go według OWNER_CAPTURE_INBOX.md.
3. Lista folderu musi obejmować wszystkie dostępne strony. Gdy odczyt jest częściowy albo brak dostępu, zachowaj kolejkę oczekującą i zgłoś to; nie uznawaj pustego wyniku za dowód braku materiałów.
4. Sprawdź aktualny status źródłowego zadania, źródła zdań narracji i dostępność oryginałów. Do montażu kolejkuj tylko dostępne READY_FOR_EDIT z SOURCE_QUALITY=APPROVED dla każdego wybranego źródła i zakresu; nieznany build lub brak PASS może być jawnie opisany, ale nie zamieniony w potwierdzony test.
5. Porównaj story_id + manifest_revision, Drive file ID, asset_id, shot_id, SHA-256 i zakresy klipów z rejestrem użycia, rezerwacji oraz zaplanowanych odcinków.
6. Zarezerwuj jedną historię pod episode_id. Jedno wykonanie Dotka aktualizuje wspólny indeks; inne przekazują mu unikalne paczki, bez równoległego nadpisywania rejestru.
7. Przed lektorem i montażem przeprowadź sprawdzenie źródeł według CONTENT_QUALITY.md i uruchom skrypt z aktualnym rejestrem blokad. Wynik inny niż PASS zatrzymuje produkcję. Montuj z oryginałów. Powiąż zdanie narracji z konkretnym ujęciem. Crop lub reencode nie tworzy nowego ujęcia; unikaj powtarzania obrazu jako wypełniacza.
8. Zapisz projekt, master i preview w 02_EPISODES na Drive; w repo zachowaj plan montażu, metadane oraz identyfikatory wyników.
9. Najpierw obejrzyj i odsłuchaj cały dokładny finalny eksport, zapisz FINAL_QUALITY=APPROVED oraz wynik sprawdzenia finalnego PASS. Ponownie sprawdź bieżące blokady. Dopiero wtedy publikuj w istniejącym zakresie zgody i harmonogramie. Zapisz faktyczny post ID/URL oraz użyte assety. Przy uncertain sprawdź zdalny stan przed ponowną próbą.
10. Zapisz kursor po zakończeniu przetwarzania i zachowaj pending IDs/revisions. Odczyt nie może polegać tylko na ostatniej dacie: starszy oczekujący plik lub manifest może dopiero później stać się gotowy.

Rejestr wcześniejszego użycia może być niepełny; zapisz unknown zamiast pewności unused. Gdy brakuje nowego materiału, wybierz nieużytą historię lub wskaż konkretne brakujące ujęcie. Status dokumentacji, wykonania procesu i publikacji raportuj osobno.

## 8. Krótki handoff wykonawcy

`STORY ID | PR + SHA | BEFORE | ATTEMPT/FEEDBACK | AFTER | DRIVE/MANIFEST | SOURCE_QUALITY | QUALITY_REVIEW | BRAKI | STATUS`

Podaj, co rzeczywiście zapisano i sprawdzono. Sam komentarz w GitHubie nie uruchamia uśpionego agenta.
Nie opisuj kolektora, renderera lub harmonogramu jako działającego bez wyniku ich rzeczywistego uruchomienia.

## 9. Jednorazowy test obecnych siedmiu zadań

Jednorazowy trigger: [BACKFILL_TRIGGER.md](BACKFILL_TRIGGER.md). Obejmuje Task 01–07: PR #116 (niebo), #118 (Replay Studio), #121 (UI), #117 (światła), #115 (Terrain3D), #119 (trasy wielopoziomowe), #120 (Touge). To zakres zbierania materiałów, nie deklaracja, że każdy PR jest scalony, wydany lub zaakceptowany na telefonie.

Każdy wykonawca uzupełnia własne istniejące zadanie przy bezpiecznym checkpointcie. Wcześniejszy dispatch do dziewięciu PR-ów pozostaje historycznym zapisem; dodatkowe #122/#123 nie rozszerzają tego siedmiozadaniowego testu. Archiwalny pilot A86 i replay zachowuje swoje źródła oraz status.

Przy kolejnych issues content handoff jest już częścią AGENTS.md, CLAUDE.md, szablonów handoff/PR i tej instrukcji. Nie wysyłamy ponownie triggera backfill.

## 10. Materiały Karlla i jednorazowe wdrożenie Dotka

Folder: [04_KARLL_TESTS](https://drive.google.com/drive/folders/1yEbtdhX9siVdLzMh4Eqo9z-Y331gxxJc).
Karll może wrzucić sam film lub zdjęcie. Nazwa builda/PR i krótka notatka są pomocne, ale opcjonalne. Dotek odpowiada za odbiór, opis i powiązanie z historią. Nie przenosi oryginałów z tego folderu tylko w celu ich katalogowania.

Protokół: [OWNER_CAPTURE_INBOX.md](OWNER_CAPTURE_INBOX.md).
Jednorazowa instrukcja aktualizacji istniejącego procesu Dotka: [DOTEK_START_PROMPT.md](DOTEK_START_PROMPT.md).

Nagranie telefonu, eksport Replay Studio i render offline mają różne znaczenie dowodowe. Upload nie oznacza PASS, a data uploadu nie jest datą nagrania. Nie przypisuj wyniku testu właściciela bez jego rzeczywistego feedbacku.



Formaty nieobsługiwane przez CLI (zdjęcia/odcinki mieszane): pełna ścieżka manual_complete z CONTENT_QUALITY.md, ze wszystkimi źródłami, hashami, ocenami i aktualnymi blokadami. To udokumentowane APPROVED, nie fikcyjne CLI PASS; nie służy omijaniu niezaliczonej kontroli filmu.
