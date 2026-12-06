# Zapis procesu dla Dotka — instrukcja wykonawcy

Kanoniczny standard: [MEDIA_WORKFLOW.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md), wersja 2.0; commit `e52e5970cdfa7dc679809e9a5995a2026113da75`. Jest częścią istniejącego workflow Nitro Wheelz. Nie zmienia zasad integracji gry.

```text
NITRO WHEELZ — CONTENT HANDOFF

Przeczytaj main:docs/content-lab/MEDIA_WORKFLOW.md oraz drive-config.json.
Pracuj w istniejącej izolowanej gałęzi zadania. Nie przełączaj wspólnego
checkoutu i nie scalaj gałęzi gry tylko w celu dostarczenia materiałów.

Zapisuj before/start, istotną próbę/feedback i after/evidence. Zachowaj
prawdziwe etapy i krótkie wyjaśnienie decyzji. Brak historycznego capture
oznacz missing; nowy render dawnego stanu jako reconstructed_render.
Rekonstrukcję wykonuj tylko w izolowanym worktree znanego SHA.

Nowe klipy zwykle 5–10 s, preferowane 1080x1920; stills 1:1 lub portrait.
Zachowaj czysty obraz i prawdziwe audio. Użyj dostępnych capture/replay.
Before/After pokazuj w zgodnych warunkach. Oryginał landscape zachowaj;
logiczną planszę można rozdzielić na osobne pochodne, bez rozciągania.
Render offline i rozmiar telefonu nie oznaczają testu fizycznego telefonu.

Wszystkie NOWE pełne obrazy, wideo, audio, proxy i mastery dla contentu
zapisz w skonfigurowanym Drive. Nie jest to zakaz assetów gry w Git.
W Git zostaw STORY.md i manifest.json; opcjonalnie max 3 miniatury
po max 300 KiB. Użyj szablonów z main:docs/content-lab/templates/.
Paczka: docs/content-events/YYYY-MM-DD/task-ID/source-SHA/v001/.

Rozróżnij archive_commit_sha i depicted_code_sha; unknown zapisz jawnie.
Wpisz workflow_version 2.0 i SHA przeczytanej kanonicznej instrukcji.
Po uploadzie sprawdź ID, folder, nazwę, rozmiar, dostępność i checksum,
jeśli dostępny. Dopiero sprawdzone dostępne źródła oznacz READY_FOR_EDIT.
Brak konektora: WAITING_FOR_UPLOADER, lokalny pakiet + lista/hash oraz
handoff do centralnego autoryzowanego uploadera. Nie wymuszaj nowych zgód.

Nie nadpisuj oryginałów; nowe wersje mają nowe ID. Metadane przekaż
kolektorowi lub własnej unikalnej ścieżce na content-lab. Wspólny indeks
aktualizuje tylko kolektor. Oddziel status funkcji, testu właściciela,
materiału i publikacji. Nie nazywaj samego uploadu opublikowanym Reelem.

Handoff: STORY ID | PR + SHA | BEFORE | ATTEMPT/FEEDBACK | AFTER |
DRIVE/MANIFEST | BRAKI | STATUS.

Zachowaj istniejący harmonogram Dotka. Nie deklaruj uruchomienia
uśpionego agenta, kolektora lub publikacji bez rzeczywistego wyniku.
```
