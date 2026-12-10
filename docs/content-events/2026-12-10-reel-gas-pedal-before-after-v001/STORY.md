# Reel: „Tiny buttons. Bad drifts. Part 2” — pedał GAS przed → po

- Story ID / revision: 2026-12-10-reel-gas-pedal-before-after / v001
- Seria: Dev Log (Reel konta nitro.drift.wheelz)
- Producent: agent (Claude Code, sesja chmurowa)
- CONTENT_PLAN: kontynuacja najlepszego Reela z siatki („Tiny buttons. Bad drifts.”, 259 wyśw. na zrzucie Karlla z 2026-12-10) pokazująca dwa rzeczywiste etapy zmiany pedału GAS (#25, #28) z istniejących dowodów w repo; styl jak Reel intro z 2026-12-09.
- Workflow: 2.2 / workflow_commit_sha: 7a96eea (main)
- Gałąź metadanych: zapisane na `claude/awesome-cerf-k7xmj5`; kolektor przenosi do content-lab
- Zadanie / PR: issue #25 (L-kształtny GAS, v0.1.36), issue #28 (skośna twarz + animacja wciśnięcia); obie zmiany są na main (v0.1.55: `gas_shape`, `gas_visual` w race_touch.gd)
- Data zapisu / strefa: 2026-12-10 / Europe/London
- Filar: Drift
- Stan funkcji: merged (main v0.1.55)
- Test właściciela: unknown — handoff #25 zapisał test telefonu jako NOT RUN; nowszego wyniku agent nie znalazł
- Materiały: WAITING_FOR_UPLOADER (MP4 przekazany Karllowi w czacie)
- Manifest: [manifest.json](manifest.json)
- Drive folder: 02_EPISODES 1h1N9YtB9zoNoP4gHvbOAf6HiJKcM7Ne6

## Cel

Widz, który miał problem z małymi przyciskami w mobilnych grach driftowych, widzi, że GAS ma teraz większe pole i reaguje wizualnie na wciśnięcie.

## Przebieg

| Etap | Co pokazano | Źródło | Asset |
|---|---|---|---|
| Before | stare pedały (prostokątny GAS) | evidence/issue-25-pedals-before-after.png, lewa połowa | pedal_before |
| Step 1 | L-kształtny GAS nad hamulcem (#25) | ta sama ilustracja, prawa połowa; ekran gry przed/po: issue-25-screen-before-after.jpg (dolna część) | pedal_after, screen_before/after |
| Step 2 | skośna twarz wróciła, pole dotyku bez zmian, wygląd wciśnięcia (#28) | evidence/gas-minimap/gas_before_after.jpg, rząd NIGHT, kolumny AFTER rest / AFTER pressed | gas_rest, gas_pressed |
| After | eksport 1080×1920 | sha256 w manifeście | reel-gas-pedal-v001-master |

## Pochodzenie i warunki

- Źródła to zrzuty z kontenera (llvmpipe), nie z telefonu; tym samym skryptem przechwycono stan przed i po.
- Ekran gry przycięto do dolnej części: wyskakujące napisy wyniku nad autem („WALL! CHAIN LOST”) nie mają związku ze zmianą pedału i mogłyby sugerować fałszywy efekt.
- Animacja wciśnięcia w filmie to przełączanie dwóch prawdziwych klatek (rest / pressed), nie nagranie.

## Wynik

- Pokazuje: wygląd i kształt pedału GAS przed, po #25 i po #28.
- Nie dowodzi: lepszego driftu, wygody kciuka na telefonie, FPS ani testu urządzenia.
- Kolejne ujęcie: nagranie z telefonu, kciuk na GAS w trakcie driftu (po akceptacji jakości jazdy).

## Kontrola jakości

- Przeznaczenie: feature_demo bez jazdy
- SOURCE_QUALITY: REVIEW_REQUIRED (oględziny agenta, nie niezależne)
- Rejestr blokad: content-lab ebcc921 — żadne źródło nie jest zablokowane
- FINAL_QUALITY: REVIEW_REQUIRED — sprawdzone klatki, brak odtworzenia w czasie rzeczywistym; [quality-final.manual.json](quality-final.manual.json)
