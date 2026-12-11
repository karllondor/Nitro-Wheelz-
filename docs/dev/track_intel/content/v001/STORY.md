# Każdy tor ma teraz pięć zmierzonych stref poprzecznych Z1–Z5

Szablon workflow v2.2. Przeczytaj [MEDIA_WORKFLOW.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md).

- Story ID / revision: `nti158-track-zones` / v001
- Seria: Dev Log
- Producent: agent (Claude Code, sesja zadania #158)
- CONTENT_PLAN: zapisany w claimie na #158 — before = zwykły widok gry (strefy wyłączone), after = te same kamery ze strefami Z1–Z5 na reprezentatywnych torach (wbudowane, Node Editor, Tile Builder, Terrain Builder, Drift Park, Cargo), szczegóły odwrócenia kierunku i skrzyżowań; render offline z commita zadania; upload bezpośredni na Drive.
- Workflow: 2.2 / workflow_commit_sha: `92e369e318fede5aaf5156c71b98988e1121fed6` (odczytany z main `7a96eea` na starcie i przed handoffem)
- Gałąź metadanych: content-lab; paczka przygotowana na gałęzi zadania `claude/gracious-pascal-148eed` pod `docs/dev/track_intel/content/v001/`; docelowa ścieżka: `docs/content-events/2026-12-11/issue-158/b372e8bcc2c4b798cba168dd26619432b29dba9e/v001/`; wspólny indeks aktualizuje kolektor
- Zadanie / PR: [#158](https://github.com/karllondor/Nitro-Wheelz-/issues/158) · brak PR (Gate A, przegląd właściciela)
- Data zdarzenia / data zapisu / strefa: 2026-12-11 / 2026-12-11 / Europe/London
- Filar: Create
- Stan funkcji: lab
- Test właściciela: pending — prośba o wizualny przegląd Gate A na #158
- Materiały: READY_FOR_EDIT (pliki zweryfikowane metadanymi; SOURCE_QUALITY nadal REVIEW_REQUIRED)
- Manifest: [manifest.json](manifest.json)
- Drive folder: `1zwJ1-pCikOE7zoWpnCkX04KvFdooIrzh` — [2026-12-11_ISSUE-158_Nitro-Track-Zones_b372e8b](https://drive.google.com/drive/folders/1zwJ1-pCikOE7zoWpnCkX04KvFdooIrzh) w `01_STORIES`
- Zastępuje manifest: brak

## Cel

Gracz (a później Driver Academy i AI) dostaje wspólną, zmierzoną mapę każdej trasy: pięć pasm Z1 (lewa) … Z5 (prawa) liczonych z rzeczywistej szerokości jezdni, z twardymi ścianami oddzielonymi od malowanych i wirtualnych granic.

## Przebieg

| Etap / data | Co zrobiliśmy i co naprawdę wyszło | Feedback / decyzja / źródło | Asset ID |
|---|---|---|---|
| Before / 2026-12-11 | Baza `9cc9dd8`: tory znają tylko nominalne presety szerokości (TRACK 24 m / ROAD 12 m); brak wspólnego odniesienia poprzecznego. Te same kamery bez nakładki. | Jeden kontrakt tylko do odczytu na istniejących systemach (Track DNA, Pro Route, Park, Cargo, multilevel) — #158 | `nti158__01_sweepers_overview_zones_off__v001`, `nti158__06_sweepers_corner_detail_off__v001` |
| Istotna próba | Pierwszy pełny test: 343 sprawdzenia, 13 błędów. Prawdziwy problem: twarda granica na Shin-Kawa rozjeżdżała się ze ścianą kolizyjną o 5,8 cm (przybliżenie cięciwą w Pro Route; na Driftwood 23 cm). | Dokładny pomiar: normalna stacji przecięta z krawędzią asfaltu i licem bariery. Wynik: 399 sprawdzeń, 0 błędów, 0,0000 m na 240 promieniach | — (tekst; log testu w raporcie) |
| Feedback / poprawka | Pierwszy przegląd zrzutów: etykiety przebarwione przez półprzezroczyste pasma, nakładające się na dużych widokach. | Etykiety rysowane nad pasmami, ok. 3 % wysokości widoku, deterministyczne usuwanie kolizji | `nti158__attempt__02_sweepers_overview_label_tint__wip__v001`, `nti158__attempt__08_driftwood_overview_label_clutter__wip__v001` |
| After / evidence | 26 zrzutów z commita `b372e8b`: Sweepers (także odwrócony i szew startu), Driftwood, Shin-Kawa (zmienna szerokość), Workshop i Touge (Terrain Builder, wzniesienia), Fuji (Node Editor), Tile Builder, Drift Park (trasa, ósemki, donut) i Cargo (dwa poziomy). | Stop na Gate A; Faza B dopiero po akceptacji właściciela | `nti158__02_…` … `nti158__26_lab_ui_park_route__v001` |

Brak próby nieudanej: udokumentowano (wyżej). Brak historycznego capture: nie dotyczy — before wyrenderowano w tej samej sesji z kamerą after.

## Pochodzenie i warunki

- `archive_commit_sha`: nie dotyczy — pliki są tylko na Drive.
- `depicted_code_sha`: after/before = `b372e8bcc2c4b798cba168dd26619432b29dba9e` (czyste drzewo); attempt = baza `9cc9dd8` + niezacommitowany WIP tej sesji.
- Source kind: offline_render · Capture origin: new_capture.
- Metoda / renderer: `tools/track_intel/capture.sh`, Godot 4.7.2 GL Compatibility pod xvfb, `opengl3 / llvmpipe (LLVM 20.1.2, 256 bits)`, kontener w chmurze bez GPU, 1600×1600 PNG.
- Kamera: ortograficzna z góry; ustawienia każdego ujęcia i hashe geometrii w `shots.json` (na Drive) i w manifeście.
- Audio: brak.

## Wynik

Kontrakt `nitro-track-geometry` 1.0.0 działa na wszystkich źródłach tras gry i jest sprawdzony testem 399 asercji ze złotą bazą. Zrzuty pokazują pasma Z1–Z5 zgodne ze znakami (Z1 na zewnątrz zakrętu w prawo), odwrócenie kierunku (lustrzane pasma), szew startu, zmienną szerokość, krzyżowania w Parku i dwa poziomy Cargo. Otwarte: przegląd właściciela Gate A.

- Ten materiał pokazuje: strefy i granice nakreślone z prawdziwej geometrii gry, na torach z każdego edytora.
- Ten materiał nie dowodzi: jazdy, AI, wydajności telefonu ani renderingu na Androidzie (nie testowano).
- Kolejne potrzebne ujęcie: Faza B — te same widoki z autem jadącym w pasmach (po akceptacji).

## Dla Dotka

- Proponowany hook: „Zanim nauczysz się toru, tor dostaje mapę: pięć stref od ściany do ściany.”
- Sekwencja: 01 (bez stref) → 02 (strefy) → 03 (odwrócony kierunek: kolory się zamieniają) → 19 (skrzyżowanie ósemki) → 24 (dwa poziomy Cargo).
- Para Before/After: 01 ↔ 02 oraz 06 ↔ 07 — ta sama kamera, skala i tor.
- Materiały referencyjne: `shots.json`; zrzuty attempt tylko jako historia poprawki etykiet.
- Wcześniejsze użycie / episode_id: unknown.

## Dostarczenie i publikacja

- Oryginalna jakość: natywne PNG 1600×1600, bez zmniejszania i ponownego kodowania; 3 miniatury JPEG 800×800 w Git (≤ 300 KiB) są osobnymi plikami pochodnymi.
- Upload: bezpośredni (konektor Google Drive w tej sesji) — 29 plików.
- Weryfikacja: ID, folder nadrzędny, nazwa i rozmiar zgodne dla wszystkich 29 plików (odpowiedzi create_file + pełna lista folderu, dwie strony); SHA-256 lokalnych oryginałów w manifeście; hash zapisanej kopii NIE został sprawdzony pobraniem.
- Status odcinka: draft.
- Braki: brak nagrania jazdy (Faza A nie ma auta z założenia), brak capture z telefonu, brak weryfikacji hasha zapisanej kopii.

## Kontrola jakości wybranych materiałów

- Przeznaczenie: feature_demo
- SOURCE_QUALITY: REVIEW_REQUIRED (brak raportu manual_complete; zrzuty obejrzał tylko producent)
- QUALITY_REVIEW: brak — wymagany przed lektorem i montażem
- Rejestr blokad: nie odczytano `content-lab:docs/content-lab/quality/holds.json` w tej sesji
- FINAL_QUALITY odcinka: nie dotyczy
