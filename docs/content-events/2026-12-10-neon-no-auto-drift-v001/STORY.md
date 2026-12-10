# Reel: „No auto-drift.” — film w stylu Neon Tubes (lemo-opuscar)

- Story ID / rewizja: 2026-12-10-neon-no-auto-drift / v001
- Seria: Reel konta nitro.drift.wheelz (film objaśniający, nie Dev Log z rozgrywki)
- Producent: agent (Claude Code, sesja chmurowa)
- CONTENT_PLAN: Karll poprosił o film z biblioteki lemo-opuscar i o wybór stylu oraz tematu. Wybrany styl to Neon Tubes. Temat pochodzi z zasady nr 1 w PROJECT_BRIEF („not auto-drifting”) i z kryterium pierwszego wycinka („gas holds the angle, steering can control it and lifting recovers grip”). Format jest pionowy, 9:16, i bez dźwięku.
- Workflow: 2.2 / workflow_commit_sha: 7a96eea (main, sprawdzone ponownie przed oddaniem)
- Gałąź metadanych: zapis na `claude/awesome-cerf-k7xmj5`; kolektor przenosi go do content-lab
- Zadanie / PR: brak (prośba właściciela w czacie)
- Data zapisu / strefa: 2026-12-10 / Europe/London
- Filar: Drift
- Stan funkcji: film objaśnia założenie projektowe z briefu. Nie pokazuje stanu konkretnej wersji gry.
- Test właściciela: nie dotyczy (brak nagrań z gry)
- Materiały: WAITING_FOR_UPLOADER (MP4 przekazany Karllowi w czacie; folder `project/` renderuje go ponownie)
- Manifest: [manifest.json](manifest.json)
- Drive folder: 02_EPISODES 1h1N9YtB9zoNoP4gHvbOAf6HiJKcM7Ne6

## Cel

Widz bez dźwięku w 2 sekundy widzi, że napis AUTO-DRIFT pęka i gaśnie. Potem auto wpada w poślizg na zakręcie i obraca się. Gdy zapalają się GAS, STEER i LIFT → GRIP, to samo auto utrzymuje drift na tym samym zakręcie i wychodzi na prostą. Na końcu świeci już tylko NITRO WHEELZ, a pod nim widać @nitro.drift.wheelz.

## Przebieg

| Czas | Ujęcie | Co się dzieje |
|---|---|---|
| 0–3.2 s | szyld na budynku B | AUTO-DRIFT zapala się, mruga, o 2,5 s pęka w myślniku i gaśnie parami liter |
| 3.2–8.4 s | szyld zakrętu | auto (turkusowa rurka) jedzie po strzałce, wpada w poślizg i obraca się tyłem; strzałka przygasa |
| 8.4–12.8 s | najazd | zapala się GAS; auto zapala się ponownie bokiem na wejściu w zakręt; dwie pozy driftu zmieniają się na każdym bicie |
| 12.8–16.4 s | ruch w górę | STEER (argon, najpierw fioletowy, potem niebieski); auto prowadzi łuk |
| 16.4–19.6 s | stałe | LIFT, kąt maleje; potem → GRIP (LIFT dalej świeci); auto prosto wychodzi z zakrętu |
| 19.6–26 s | odjazd i najazd | zapala się NITRO WHEELZ, reszta gaśnie po jednym na bit, kadr kończy się na znaku i nazwie konta |

## Pochodzenie i warunki

- Cały obraz jest rysowany kodem: rurki, ściany, deszcz, auto. Film nie używa zdjęć, nagrań z gry, AI-obrazów ani logotypów. Napis NITRO WHEELZ jest złożony z neonowych liter, nie z pliku logo.
- Silnik graficzny (`lib.js`, `gl.js`, część `film.js`) pochodzi z dema Neon Tubes biblioteki lemo-opuscar (licencja MIT, szczegóły w [project/CREDITS.md](project/CREDITS.md)).
- Zmiany względem scenariusza są wypisane w [project/TREATMENT.md](project/TREATMENT.md), sekcja 9.

## Wynik

- Pokazuje: zasadę sterowania z briefu, czyli gaz trzyma kąt, skręt prowadzi, a puszczenie gazu przywraca przyczepność.
- Nie dowodzi: że obecna wersja gry tak się prowadzi, jakości driftu, testu na telefonie ani wydajności. To ilustracja założenia, nie rozgrywka.
- Ryzyko odbioru: widz może wziąć film za zapowiedź funkcji. Proponowany podpis mówi wprost, że to zasada, nad którą trwa praca.

## Propozycja podpisu (Instagram)

No auto-drift. Gas holds the angle, steering sets the line, lifting brings the grip back. That's the rule I'm building Nitro Wheelz around. Still a work in progress.
Send this to the friend who says mobile drift games drive themselves.
#driftgame #mobilegame #indiedev #gamedev #neon

Dźwięk: najlepiej utwór synth/city-pop w 120 BPM dodany w Instagramie. Cięcia, zapalenia i zmiany póz trafiają w siatkę 120 BPM.

## Kontrola jakości

- Przeznaczenie: explainer bez jazdy (contains_driving: false)
- SOURCE_QUALITY: nie dotyczy (brak mediów źródłowych; wszystko generowane)
- Rejestr blokad: content-lab ebcc921 — film nie używa żadnych plików z rejestru
- FINAL_QUALITY: REVIEW_REQUIRED — sprawdzone klatki, readcheck 8/8 OK (v1 miał 3 błędy, poprawione w v2), brak odtworzenia w czasie rzeczywistym; [quality-final.manual.json](quality-final.manual.json)
