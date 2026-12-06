# TATRA 2 3D — ten sam zakręt, dwa tereny

- Story ID / revision · `nw-task05-pr115-tatra-terrain3d` / `v001`
- Seria · Dev Log · Producent · agent
- CONTENT_PLAN (odtworzony 6 grudnia) · zachować ujęcia tej samej Łady i zakrętu w dwóch wariantach, sprawdzić zgodność trasy i zmierzyć koszt Terrain3D. Źródłem są przejazdy A/B i ich zapis QA z 5 grudnia.
- Workflow · 2.1 · `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`. [Instrukcja](https://github.com/karllondor/Nitro-Wheelz-/blob/3582a3e3307eaa48db19a7dd3d1ab9b8fb166835/docs/content-lab/MEDIA_WORKFLOW.md)
- Task 05 / PR115 · stan funkcji `lab` · test właściciela `unknown`. [Zlecenie #112](https://github.com/karllondor/Nitro-Wheelz-/issues/112) · [Draft PR115](https://github.com/karllondor/Nitro-Wheelz-/pull/115)
- Zdarzenie 5 grudnia 2026 · zapis paczki 6 grudnia 2026 · Europe/London (UTC) · filar Create
- CONTENT_STATUS · `READY_FOR_EDIT` (materiał zdjęciowy). [Manifest](manifest.json) · [Prywatny folder PR115](https://drive.google.com/drive/folders/19xwOV7UzEwL0ls3dIntvPiiQFsAbxtRF)

## Cel

Gracz może w laboratorium przełączyć się między istniejącym terenem Tatr a TATRA 2 3D i przejechać ten sam odcinek czerwoną Ładą.

## Przebieg

| Etap | Co się wydarzyło | Feedback lub decyzja | Materiał |
|---|---|---|---|
| BEFORE | Katalog zawierał przepis na krajobraz Tatr. Do A/B zamrożono trasę z istniejącego testu, seed 1 / layout 11. Kadr kontrolny powstał w trakcie testu 5 grudnia. | Właściciel wymagał zachowania dotychczasowego terenu i zapisów gry. [Zlecenie](https://github.com/karllondor/Nitro-Wheelz-/issues/112) | `before__linux-chase`, `before__linux-overview` |
| ATTEMPT | Przy siatce 8 m różnica wysokości kolizji sięgała 1,724 m. Po zagęszczeniu siatki pięć promieni nadal mijało powierzchnię przy granicach. | Wynik testu skłonił do siatki 2 m i dokładnego obrotu kształtów kolizji o ćwierć obrotu. [Wyniki geometrii](https://github.com/karllondor/Nitro-Wheelz-/blob/e4c3995deb7b95f3d7843f199092fcb4e24099e9/docs/dev/handoffs/v0167-task05-tatra-terrain3d.md#geometry-and-materials) | Kadry prób po poprawce w manifeście. Obraz próby 8 m i pięciu chybień · missing. |
| AFTER | TATRA 2 3D odwzorowała 23 829 wysokości. Wszystkie 816 promieni trafiło w teren. Poza auta zgadzała się w obu wariantach. | Grunt stał się jaśniejszy, a cienie zboczy wyraźniejsze. Jezdnia i ułożenie scenerii są wspólne. [Dane Linux](https://github.com/karllondor/Nitro-Wheelz-/blob/e4c3995deb7b95f3d7843f199092fcb4e24099e9/docs/dev/handoffs/evidence/v0167-task05/linux.json) | `after__linux-chase`, `after__linux-overview` |
| PROOF | Na Linuksie (llvmpipe) prototyp dodał 50 draw calls i 40–48 MiB pamięci procesu. Chrome ze SwiftShader osiągnął 606 ms mediany klatki wobec 320 ms kontroli. | Werdykt · laboratorium na Linux i Windows ANGLE. Integracja produkcyjna NO-GO. Po odłączeniu dodatku oryginalny zapis przejechał tę samą trasę z identycznym hashem pliku. [Werdykt i pomiary](https://github.com/karllondor/Nitro-Wheelz-/blob/e4c3995deb7b95f3d7843f199092fcb4e24099e9/docs/dev/handoffs/v0167-task05-tatra-terrain3d.md) | `proof__linux-comparison`, `proof__web-selector-native`, dane QA |

Identyfikatory w tabeli są skrótami nazw. Pełne identyfikatory, odnośniki i skróty plików są w manifeście.

## Dla Dotka

- Hook · „Ten sam zakręt w Tatrach. Co zmienił Terrain3D?”
- Najpierw selektor, potem dwa kadry Chase w tym samym miejscu. Na koniec szeroki widok i liczby z Linuksa. Pokaż różnicę w materiale zboczy przy tej samej trasie. Wynik przypisz programowemu rendererowi.
- Obie pary mają po 640×360 przy tej samej skali, kamerze i pozie, z ustawieniami DAY i Standard. Dostępne są osobne PNG oraz archiwalna plansza 1280×780. Panele planszy mają piksele zgodne z czterema zachowanymi klatkami źródłowymi.
- Archiwalne nagranie przejazdu, samodzielne audio i master pionowy · missing. Punkty wejścia i wyjścia klipów są nieznane. Status odcinka `draft`. Wcześniejsze wykorzystanie · unknown.
- Android API 35/36 sprawdzono w emulatorach x86-64 z translacją ARM64. Weryfikacja na fizycznym telefonie pozostaje otwarta. [Wyniki emulatorów](https://github.com/karllondor/Nitro-Wheelz-/blob/e4c3995deb7b95f3d7843f199092fcb4e24099e9/docs/dev/handoffs/evidence/v0167-task05/android.json)

## Pochodzenie i dostarczenie

Pełne pliki PNG zachowano bajt w bajt. W pierwszych dwóch parach Linux użyto `760b7bc`, w ostatniej `6eae51d`. Planszę i selektor zapisano w repo w `e4c3995`. Dla wcześniejszych prób i testu Web dokładny stan roboczy jest nieznany. Czasy indywidualnych klatek pochodzą z zapisu pliku przez harness. Metody, warunki i stopień pewności są przypisane do każdego pliku w manifeście.

23 pliki przesłano bezpośrednio, a dwie identyczne kopie wykorzystano ponownie. Odczyt 25 rekordów Drive potwierdził nazwę, folder, rozmiar i zgodność SHA-256.

Materiały Windows pozostały w artefakcie CI. Pobranie do tego środowiska zwróciło 403, więc kadry Windows w paczce mają status `missing`. [Archiwum Windows](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47531799986/artifacts/15937521977)
