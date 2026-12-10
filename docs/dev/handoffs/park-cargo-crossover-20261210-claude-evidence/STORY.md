# Drift Park: plac kontenerowy staje się Cargo Crossover

- Story ID / revision: park-cargo-crossover / v001
- Seria: Dev Log
- Producent: agent
- CONTENT_PLAN: ten sam widok z góry placu przed (stary CARGO RUN) i po (Cargo Crossover) oraz skok nad tunelem i dolna droga — rendery offline z prawdziwej sceny gry.
- Workflow: 2.2 / workflow_commit_sha: 7a96eea7453bc14135943d0c47546584bcced777
- Gałąź metadanych: content-lab (paczka czasowo na gałęzi zadania `claude/stoic-planck-absjy3`; przenosi kolektor)
- Zadanie / PR: prośba właściciela w sesji Claude Code; bez issue i bez PR
- Data zdarzenia / data zapisu / strefa: 2026-12-10 / 2026-12-10 / Europe/London
- Filar: Drift
- Stan funkcji: implemented
- Test właściciela: not_run
- Materiały: READY_FOR_EDIT (14 oryginałów na Drive, rozmiary zweryfikowane); SOURCE_QUALITY: REVIEW_REQUIRED
- Manifest: [manifest.json](manifest.json)
- Drive folder ID / link: 1D_uhyHn7KemjVnUXVVnUyhqGaFYD_1NH w 90_INBOX — https://drive.google.com/drive/folders/1D_uhyHn7KemjVnUXVVnUyhqGaFYD_1NH
- Zastępuje manifest: brak

## Cel

Gracz wjeżdża w ciasny korytarz między kontenerami, driftuje przez serpentyny i przeskakuje nad tunelem, którym chwilę później sam przejeżdża dołem.

## Przebieg

| Etap / data | Co zrobiliśmy i co naprawdę wyszło | Feedback / decyzja / źródło | Asset ID |
|---|---|---|---|
| Before / 2026-12-10 | Stary CARGO RUN: prostokątna pętla z kontenerów, dach tunelu w środku | Właściciel przysłał arkusz „Cargo Crossover V6” | 00_before_cargo_run_plan, 00_before_cargo_run_overview |
| Istotna próba | Trasa odrysowana z wektorów PDF; pierwsze zrzuty: czarne kontenery znikały z góry, napisy TUNNEL/JUMP leżały bokiem; bot klinował się na trzech najciaśniejszych nawrotach | Nowe kolory kontenerów, napisy obrócone do kierunku jazdy; nawroty zostawione jak na arkuszu i oznaczone do decyzji właściciela | — |
| After / evidence | Plan zgodny z arkuszem; przy 72 km/h auto przelatuje 5,77 m nad pokładem tunelu i ląduje na rampie | — | 01–12 |

Brak próby nieudanej: udokumentowana w tekście, bez osobnego ujęcia.
Brak historycznego capture: „before” to rekonstrukcja commitu 634836da wykonana 2026-12-10.

## Pochodzenie i warunki

- `archive_commit_sha`: nie dotyczy (oryginały tylko na Drive)
- `depicted_code_sha`: before → 634836da; after → niezacommitowany stan gałęzi `claude/stoic-planck-absjy3` (ten sam kod jest w commicie z tym plikiem)
- Source kind: offline_render · Capture origin: before = reconstructed_render, after = new_capture
- Metoda: Godot 4.7.2, xvfb + OpenGL3 (software), 1600 × 900, `game/tests/capture_cargo_crossover.gd`
- Tor: Nitro Wheelz Park, tryb free, czerwona Łada, kamera z góry (ortho) i pościgowa

## Wynik

Rendery pokazują nowy układ placu zgodny z arkuszem, ciągłe bariery, pierścień kontenerów, pudła na zakrętach i rampy nad tunelem. Test `park_site_test` przejeżdża całą trasę ze skokiem.

- Ten materiał pokazuje: wygląd i geometrię nowego odcinka w prawdziwej scenie gry.
- Ten materiał nie dowodzi: wydajności ani odczuć z jazdy na telefonie, jakości GPU, gry LAN na dwóch urządzeniach.
