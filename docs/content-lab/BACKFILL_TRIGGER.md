# Jednorazowy trigger — siedem zadań do Dev Log

Ten prompt służy tylko do zebrania materiałów z obecnych Task 01–07 i przetestowania przepływu.
Przy kolejnych zadaniach content handoff wynika już z AGENTS.md/CLAUDE.md oraz workflow.

Skopiuj poniższą treść do istniejącej sesji właściwego wykonawcy:

```text

OBOWIĄZKOWA KONTROLA JAKOŚCI 2.2
Odczytaj również:
https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/CONTENT_QUALITY.md
Każdy wybrany plik, również supporting_media i luźny link, wymaga
osobnego SOURCE_QUALITY i raportu z hashami oraz zakresem czasu.
Obejrzyj cały wybrany przedział i kontekst. Ujęcie pokazowe ma czystą,
kontrolowaną jazdę: zero kontaktów z bandą, przypadkowych spinów,
resetów, utknięć i niekontrolowanych odbić. Wątpliwość = REVIEW_REQUIRED.
Sama obecność pliku na Drive ani READY_FOR_EDIT nie zatwierdza jakości.
Zachowaj odrzucone QA; nie maskuj kolizji cropem lub zmianą nazwy.
Przed lektorem i montażem wymagaj source gate PASS, a przed publikacją
final gate PASS dla dokładnego eksportu, z aktualnym holds.json.
Każdy wariant auta i kamery wymaga sprawdzenia rzeczywistego obrazu.
Gdy brakuje czystej jazdy, zgłoś konkretne CAPTURE_PENDING i zachowaj
dobry tekst, audio i projekt do użycia po wymianie źródła.
Raportuj SOURCE_QUALITY | QUALITY_REVIEW | FINAL_QUALITY | BRAKI.

NITRO WHEELZ — JEDNORAZOWY BACKFILL / TEST WORKFLOW DEV LOG

Repo: https://github.com/karllondor/Nitro-Wheelz-
Koordynacja: https://github.com/karllondor/Nitro-Wheelz-/issues/126

Przy najbliższym bezpiecznym checkpointcie przygotuj paczkę contentową
z TWOJEGO istniejącego zadania. Zachowaj trwające testy oraz WIP.

Zakres testu — wybierz swoje zadanie:
Task 01 / PR116 — niebo i atmosfera
Task 02 / PR118 — Replay Studio
Task 03 / PR121 — UI
Task 04 / PR117 — światła samochodów
Task 05 / PR115 — Terrain3D
Task 06 / PR119 — trasy wielopoziomowe
Task 07 / PR120 — oznaczenia i bariery Touge

Odczytaj bieżące kanoniczne pliki main:
docs/content-lab/MEDIA_WORKFLOW.md
docs/content-lab/drive-config.json
docs/content-lab/templates/STORY.md
docs/content-lab/templates/media-manifest.example.json

OBOWIĄZUJE: wszystkie pełne zdjęcia, rendery, filmy i audio na prywatny
Drive. GitHub przechowuje STORY.md, manifest, indeks i opcjonalne małe
podglądy. To zastępuje wariant „zdjęcia w GitHubie”.

Odtwórz rzeczywisty przebieg: cel → próby → feedback → decyzja → wynik.
Zbierz dostępne BEFORE / ATTEMPT / AFTER / PROOF. Braki oznacz missing.
Nie wymyślaj porażek, testów, dat, commitów ani akceptacji właściciela.
Nowy render dawnego stanu oznacz reconstructed_render.

Przekaż najwyższej jakości dostępne oryginały bez zmniejszania i
ponownego kodowania dla transferu. Zachowaj pełne nagrania; krótkie
czyste klipy 5–10 s i kadry do montażu są osobnymi pochodnymi.
Preferowany format krótkiego filmu to 1080 × 1920, bez dodanej muzyki
i napisów. Nie jest to limit rozdzielczości źródeł.

Użyj istniejącego folderu właściwego PR z drive-config.json.
Sprawdź zwrócone file IDs, folder, nazwy, rozmiary i dostępny checksum.
Istniejącego identycznego pliku nie przesyłaj drugi raz.

Zapisz historię i manifest pod unikalną ścieżką na content-lab:
docs/content-events/YYYY-MM-DD/task-ID/source-SHA-or-source-unknown/v001/

Uwzględnij rzeczywisty build/źródło, pochodzenie każdego pliku,
parametry i ograniczenia. Oddziel archive_commit_sha od depicted_code_sha.

Bez działającego Drive przygotuj i zachowaj realną paczkę oraz listę
plików z hashami, ustaw WAITING_FOR_UPLOADER i podaj faktycznie dostępną
trasę przekazania istniejącemu uploaderowi. Sama ścieżka na Twoim
komputerze nie oznacza, że Dotek może pobrać materiał.

READY_FOR_EDIT ustaw dopiero dla dostępnych, opisanych źródeł.
Nie zmieniaj zasad scalenia gry i nie uruchamiaj ponownie zakończonego
zadania tylko po to, żeby wykonać ten backfill.

Zakończ:
RESULT NW-CONTENT | TASK/PR | HEAD | WORKFLOW_REF | STORY | MANIFEST |
DRIVE FILE IDS | CONTENT_STATUS | BRAKI | CO DOTEK MOŻE POKAZAĆ

To jednorazowy test siedmiu zadań. W kolejnych issues wykonuj ten sam
obowiązek w normalnym cyklu start → praca → handoff, zgodnie z repo,
bez oczekiwania na kolejny prompt o materiały.
```

Dotychczasowy pilot A86/Wheel Factory pozostaje archiwalnym źródłem; nie rozszerza tej listy.
Wysłanie promptu przez Karlla nie jest jeszcze ACK ani potwierdzeniem dostarczenia paczki.


Formaty nieobsługiwane przez CLI (zdjęcia/odcinki mieszane): pełna ścieżka manual_complete z CONTENT_QUALITY.md, ze wszystkimi źródłami, hashami, ocenami i aktualnymi blokadami. To udokumentowane APPROVED, nie fikcyjne CLI PASS; nie służy omijaniu niezaliczonej kontroli filmu.
