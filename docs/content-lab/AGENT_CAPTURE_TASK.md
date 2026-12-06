# Dev Log — stały obowiązek wykonawcy

Kanoniczny standard: [MEDIA_WORKFLOW.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md), workflow 2.1, oraz [drive-config.json](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/drive-config.json). Odczytuj aktualne kopie z `main`, także gdy gałąź zadania zawiera starsze pliki. Zapisz rzeczywisty commit instrukcji.

**Przygotowanie materiałów jest częścią każdego kolejnego właściwego zadania. Uruchomiony agent wykonuje ten etap bez osobnego promptu contentowego.** [Jednorazowy BACKFILL_TRIGGER.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/BACKFILL_TRIGGER.md) dotyczy wyłącznie obecnego testu na siedmiu zadaniach. Poniższa instrukcja pozostaje stała i nie zmienia zasad integracji gry.

```text
NITRO WHEELZ — MATERIAŁY DO DEV LOG W RAMACH ZADANIA

Na początku i przy wznowieniu pobierz aktualne main:
docs/content-lab/MEDIA_WORKFLOW.md oraz drive-config.json.
Wpisz CONTENT_PLAN: co pokaże postęp, potrzebne before/after,
wersja źródła i rzeczywisty stan dostępu do Drive w tym środowisku.
Zrób to w ramach zwykłego zadania; nie czekaj na osobny trigger contentu.

Pracuj w istniejącej izolowanej gałęzi zadania. Zachowaj WIP.
Nie przełączaj wspólnego checkoutu i nie scalaj gałęzi gry
tylko w celu dostarczenia materiałów.

Podczas pracy zapisuj before/start, istotną próbę/feedback i after/evidence.
Zachowaj prawdziwe etapy i krótkie wyjaśnienie decyzji. Brak historycznego
capture oznacz missing; nowy render dawnego stanu jako reconstructed_render.
Rekonstrukcję wykonuj tylko w izolowanym worktree znanego SHA.

Zachowaj oryginały w najwyższej dostępnej jakości: pełne wymiary,
rzeczywiste FPS i audio. Nie zmniejszaj ani nie koduj ponownie
tylko na potrzeby transferu. Podglądy/proxy są osobnymi plikami.
Zachowaj całe nagrania; czyste klipy 5–10 s są pochodnymi do montażu,
preferowane 1080x1920, jeśli źródło i capture rzeczywiście na to pozwalają.
Stills: pojedyncze kadry 1:1 lub portrait oraz niekadrowany oryginał.

Zachowaj czysty obraz i prawdziwe audio. Użyj dostępnych capture/replay.
Before/After pokazuj w zgodnych warunkach. Oryginał landscape zachowaj;
logiczną planszę można rozdzielić na osobne pochodne, bez rozciągania.
Render offline, Replay Studio i rozmiar telefonu nie dowodzą testu
fizycznego telefonu. Parametry i ograniczenia zapisuj zgodnie ze źródłem.

Wszystkie NOWE pełne obrazy, wideo, audio, projekty, proxy i mastery
dla contentu zapisz w skonfigurowanym prywatnym Drive.
Nie jest to zakaz rzeczywistych assetów gry w Git.
W Git zostaw STORY.md i manifest.json; opcjonalnie max 3 miniatury
po max 300 KiB. Użyj aktualnych szablonów z main:docs/content-lab/templates/.
Paczka: docs/content-events/YYYY-MM-DD/task-ID/source-SHA-or-source-unknown/v001/.

Zapisz cel → próbę/feedback → decyzję → rezultat → co pozostało.
Rozróżnij archive_commit_sha i depicted_code_sha; unknown zapisz jawnie.
Wpisz workflow_version 2.1 i SHA przeczytanej kanonicznej instrukcji.
Nie przerabiaj archiwalnych manifestów 2.0 tylko z powodu nowej instrukcji.

Po uploadzie sprawdź ID, folder, nazwę, rozmiar, dostępność i checksum,
jeśli dostępny. Dopiero sprawdzone dostępne źródła oznacz READY_FOR_EDIT.
Brak konektora: WAITING_FOR_UPLOADER, zachowana paczka + lista/hash
oraz rzeczywista droga przekazania do autoryzowanego uploadera.
Lokalny zapis jest etapem roboczym, nie dowodem dostarczenia do Drive.

Nie nadpisuj oryginałów; nowe wersje mają nowe ID. Metadane przekaż
wyznaczonemu wykonawcy albo zapisz we własnej unikalnej ścieżce.
Wspólny indeks aktualizuje jeden wykonawca w istniejącym procesie.
Oddziel status funkcji, testu właściciela, materiału i publikacji.

Przed raportem końcowym uzupełnij:
CONTENT_PLAN | CONTENT_STATUS | STORY | MANIFEST | DRIVE PACKAGE |
PR + SHA | BEFORE | ATTEMPT/FEEDBACK | AFTER | BRAKI | NEXT ACTION.
NO_MEDIA_NEEDED wymaga konkretnego uzasadnienia.
Brak uploadu raportuj jako zaległość materiałów, osobno od wyników testów.

Zachowaj istniejący harmonogram Dotka. Nie deklaruj uruchomienia
uśpionego agenta, kolektora lub publikacji bez rzeczywistego wyniku.
```

