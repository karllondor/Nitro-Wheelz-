# [Jedna zmiana widoczna lub słyszalna dla gracza]

Szablon workflow v2.2 (zgodny ze starszymi paczkami v2.0). Przeczytaj [MEDIA_WORKFLOW.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md).
Wypełnij krótko; zachowaj poprzednie wersje. Nie wymyślaj brakujących etapów.

- Story ID / revision: [stałe ID] / v001
- Seria: Dev Log
- Producent: agent / karll / unknown
- CONTENT_PLAN: [cel i plan capture zapisany przy rozpoczęciu zadania]
- Workflow: 2.2 / workflow_commit_sha: [SHA kanonicznej instrukcji albo null + powód]
- Gałąź metadanych: content-lab; wspólny indeks aktualizuje kolektor
- Zadanie / PR: [linki]
- Data zdarzenia / data zapisu / strefa: [wartości lub unknown] / Europe/London
- Filar: Collect / Drift / Unlock / Create
- Stan funkcji: plan / lab / implemented / merged_qa / released / unknown
- Test właściciela: pending / pass / fail / notes / not_run / unknown + źródło
- Materiały: CAPTURE_PENDING / WAITING_FOR_UPLOADER / VERIFYING / READY_FOR_EDIT / BLOCKED / NO_MEDIA_NEEDED (konkretny powód)
- Manifest: [manifest.json](manifest.json)
- Drive folder ID / link: [istniejący folder z drive-config.json]
- Zastępuje manifest: [poprzednia wersja lub brak]

## Cel

[Jedno zdanie: co gracz ma zobaczyć, zrobić lub poczuć po tej zmianie.]

## Przebieg

| Etap / data | Co zrobiliśmy i co naprawdę wyszło | Feedback / decyzja / źródło | Asset ID |
|---|---|---|---|
| Before / start | | | |
| Istotna próba | | | |
| Feedback / poprawka, jeśli były | | | |
| After / evidence | | | |

Brak próby nieudanej: [nie wystąpiła / nie udokumentowano / dotyczy].
Brak historycznego capture: [missing + czego konkretnie brakuje].

## Pochodzenie i warunki

- Commit zawierający archiwalne pliki (`archive_commit_sha`): [SHA / unknown / nie dotyczy]
- Commit kodu/modelu pokazanego w każdym etapie (`depicted_code_sha`): [mapowanie etap → SHA / unknown]
- WIP lub zmieniony lokalny stan: [opis; nie podpisuj czystym SHA]
- Source kind: device_recording / replay_studio / replay_data / offline_render / other / unknown
- Capture origin: archive_capture / new_capture / reconstructed_render / reference / missing
- Materiał Karlla bez manifestu: [Drive file ID, pierwotna nazwa i folder; opis przygotowuje Dotek]
- Powiązanie z zadaniem / buildem: [źródło potwierdzenia albo unknown]
- Metoda / urządzenie / renderer: [rzeczywiste dane lub unknown]
- Tor, seed, auto, kamera, poza/czas, światło, jakość: [istotne warunki porównania]
- Audio: [RPM/load, oryginalne źródło, jawne zmiany poziomu]
- Rzeczywista data nowych rekonstrukcji: [data lub nie dotyczy]

Każdy plik i panel porównania ma własne pochodzenie w manifeście.
Data zapisania pliku do Drive nie jest datą historycznego zdarzenia.

## Wynik

[2–4 zdania: co potwierdzono, jak to sprawdzono i co nadal jest otwarte.]

- Ten materiał pokazuje: [konkret]
- Ten materiał nie dowodzi: [np. testu telefonu, FPS, wdrożenia do QA]
- Kolejne potrzebne ujęcie: [scena/kamera/akcja lub brak]

## Dla Dotka

- Proponowany hook: [pomysł, nie nowy fakt]
- Sekwencja 3–5 assetów: [ID → co widz zobaczy]
- Para Before/After: [ID, zgodność kamery i skali]
- Klip i zakres: [oryginalny asset ID, in/out; nowe ujęcia 5–10 s jeśli dostępne]
- Materiały referencyjne tylko do analizy: [ID lub brak]
- Wcześniejsze użycie / episode_id: [znane wpisy lub unknown]

## Dostarczenie i publikacja

- Oryginalna jakość: [pełny oryginał bez zmniejszania; crop/proxy/fragment jako osobne pliki]
- Upload: [direct / central uploader / owner upload; rzeczywisty wynik]
- Weryfikacja: [ID, folder, rozmiar, dostępność; hash zapisanej kopii jeśli sprawdzony]
- Jeśli WAITING_FOR_UPLOADER: [wykonawca, dostępna lokalizacja pakietu, lista plików i SHA-256]
- Status odcinka: draft / scheduled / published / failed / uncertain
- Episode ID / post ID / URL: [dopiero po rzeczywistym wyniku]
- Braki lub blokada: [konkretny powód; bez deklaracji nowego harmonogramu]



## Kontrola jakości wybranych materiałów

- Przeznaczenie: showcase_driving / feature_demo / bug_evidence
- SOURCE_QUALITY: REVIEW_REQUIRED domyślnie; APPROVED / REJECTED z konkretnym raportem
- QUALITY_REVIEW: [report + reviewer + data + metoda + rzeczywiste obserwacje]
- Dopuszczone źródła: [asset ID + SHA-256 + dokładne in/out + lineage rodziców]
- Supporting media / luźne linki wybrane do montażu: [te same dane i ocena dla każdego]
- Odrzucone zakresy i powód: [czas + problem + nowe wymagane ujęcie]
- Rejestr blokad i commit faktycznie odczytany: [content-lab:docs/content-lab/quality/holds.json]
- Wynik source gate: [PASS / REJECTED / REVIEW_REQUIRED, link do logu]
- FINAL_QUALITY odcinka: [tylko po obejrzeniu/odsłuchu całego dokładnego eksportu]

Przestrzegaj [CONTENT_QUALITY.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/CONTENT_QUALITY.md). Dostępność pliku i status paczki nie zatwierdzają zawartości.
