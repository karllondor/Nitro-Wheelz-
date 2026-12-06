# Replay Studio: od ukośnych przycisków do czystego ujęcia

- Story ID `2026-12-06-task-02-replay-studio`, rewizja `v001`, seria **Dev Log**, filar **Create**, producent `agent`.
- CONTENT_PLAN — Pokazać trzy etapy układu na tym samym kadrze czerwonej Łady w OVAL, następnie wybór kamery i zniknięcie panelu. Backfill korzysta z historycznego capture na Linuksie. Najwcześniejszy porównywalny kadr to pierwszy działający odtwarzacz. [Początkowy brief i wymagania](https://github.com/karllondor/Nitro-Wheelz-/blob/7eeff8dd1a869dbb3a36b8982727ee391fdf7fd0/docs/dev/tasks/v0167-cinematic-environment/MASTER.md)
- Workflow 2.1, kanoniczny commit `3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`. [Instrukcja](https://github.com/karllondor/Nitro-Wheelz-/blob/3582a3e3307eaa48db19a7dd3d1ab9b8fb166835/docs/content-lab/MEDIA_WORKFLOW.md)
- Task 02 / 02B, obserwowany HEAD `53baab7f075316357702c1e2e966c55eea08dd01`. Implementacja jest w otwartym szkicu PR. Właściciel przekazał uwagi do wyglądu i rozstawu. Wynik jego testu na urządzeniu pozostaje nieznany. [PR #118](https://github.com/karllondor/Nitro-Wheelz-/pull/118) · [Issue #114](https://github.com/karllondor/Nitro-Wheelz-/issues/114)
- Zdarzenia i nagrania z 5 grudnia 2026 UTC. Opracowanie 6 grudnia 2026 UTC. [Manifest](manifest.json) · [Prywatny folder PR #118](https://drive.google.com/drive/folders/1d29zc3_jUj3g4JjDO0VQOD2y7SGFHQCS)

## Cel

Po przejeździe gracz może wrócić do zapisanej jazdy, znaleźć konkretny moment, ustawić kamerę i obejrzeć ujęcie bez interfejsu.

## Przebieg 5 grudnia

| Etap | Obserwacja i decyzja | Ujęcie |
| --- | --- | --- |
| BEFORE | Pierwsza wersja pozwalała obejrzeć zapisany przejazd. Na pauzie pokazywała dwa rzędy ukośnych przycisków z tekstem. | `slanted-toolbar` |
| ATTEMPT | Na prośbę właściciela zastosowano okrągłe przyciski SVG, większy pomarańczowy Play i cienką oś czasu. | `circular-toolbar` |
| FEEDBACK | Po uwadze o krawędziach zwiększono odstępy, co podniosło panel. Właściciel poprosił o dawną wysokość i o 10% mniejsze przyciski poboczne. Wygląd tych przycisków zmalał przy zachowaniu pól dotyku. Play i oba skoki o 5 sekund zachowały rozmiar. | `equal-padding` → `compact-toolbar` |
| AFTER | Właściciel zauważył, że przy górnej i dolnej krawędzi nadal jest ciasno, a przy osi zostało miejsce. Górny rząd zszedł o 8 px, dolny podniósł się o 10 px w renderze 390×844. Po obu stronach zostało ok. 17 px miejsca. Panel ma nadal 168 px wysokości, a oś pozostała w tym samym miejscu. | `balanced-toolbar` · `rows-comparison` |
| PROOF | Zrzuty i nagranie pokazują przewijanie, nazwany wybór kamery, ręczny kadr i tryb foto. Testy kierowały dotknięcia przy krawędziach przycisków oraz w prześwitach suwaka. | `controls-12s` · `manual-camera-cut` · `photo-preview` |

Osobna próba kamery umieściła przeszkodę w torze kamery 1,022 s po rozpoczęciu ujęcia. Pierwsza wersja przeskoczyła o 17,90 m między próbkami. Po zmianie doboru ujęcia AUTO od razu wybrało orbitę. Największy krok wyniósł 0,34 m w tej samej próbie. Zdarzenie jest udokumentowane pomiarem. Wideo z tej próby ma status `missing`. [Handoff 02B i wyniki pomiarów](https://github.com/karllondor/Nitro-Wheelz-/blob/53baab7f075316357702c1e2e966c55eea08dd01/docs/dev/handoffs/v0167-task02b-player.md)

## Wynik i ograniczenia dowodu

96 sprawdzeń przeszło w trzech rozmiarach okna eksportu Linux oraz w Chromium WebGL2. Dotyczą m.in. przycisków, osi, pauzy, ukrywania panelu, ręcznego kadru i odrębności plików gracza. Plansze WATCH REPLAY i RETRY pochodzą z próby integracyjnej z adapterem Task 09. Materiały pionowe to natywne klatki Godota na Linuksie w oknie 390×844. Brakuje nagrania z telefonu, czystego natywnego mastera 1080×1920 oraz udokumentowanego odsłuchu. Klipy są nieme. [Wyniki odtwarzacza](https://github.com/karllondor/Nitro-Wheelz-/blob/53baab7f075316357702c1e2e966c55eea08dd01/docs/dev/handoffs/v0167-task02b-player/runtime.txt) · [Próba integracji](https://github.com/karllondor/Nitro-Wheelz-/blob/53baab7f075316357702c1e2e966c55eea08dd01/docs/dev/handoffs/v0167-task02-cinematic-replay.md)

## Dla Dotka

- Hook: „Jak zrobić miejsce na filmowy kadr, kiedy sterujesz powtórką kciukiem?”
- Sekwencja: `slanted-toolbar` → `compact-toolbar` → `balanced-toolbar` → `manual-camera-cut` → `photo-preview`. Pierwsze trzy obrazy pokazują ten sam kadr OVAL przy 0:00 i są dostarczone jako pełne PNG. Jeśli potrzeba dłuższej chronologii, pomiędzy pierwszym a drugim pokaż `circular-toolbar` i `equal-padding`.
- `manual-camera-cut` pochodzi z zakresu 5,25–11,00 s pełnego `controls-12s`. Widać wybór kamery, zmianę kadru, czyste zdjęcie i powrót do panelu. Pełny 12-sekundowy klip jest dostępny do pobrania.
- `auto-camera-cut` to osobny fragment 3,00–11,00 s pełnego `auto-60s`. Pokazuje pracę AUTO bez interfejsu przed zmianą algorytmu w 02B. Do opowiadania o finalnym panelu użyj klipu 12-sekundowego i PNG z ostatniego etapu.
- ZIP-y zawierają komplet kolejnych oryginalnych JPEG bez ponownego kodowania. Pełny MP4 i krótkie klipy są osobnymi plikami. Plansza porównawcza zawiera kadry przycięte do dołu ekranu. Zakresy i pochodzenie są w manifeście.
- Pilota zachowano jako oddzielny zapis. Ten sam MP4 wskazuje to samo Drive ID. Wcześniejsze wykorzystanie klipu w odcinku pozostaje nieznane. [Archiwalny pilot](https://github.com/karllondor/Nitro-Wheelz-/blob/content-lab/docs/content-events/2026-12-06/pr-118/source-unknown/v001/STORY.md)

## Dostarczenie

**READY_FOR_EDIT.** Metadane wszystkich 24 plików odczytano w skonfigurowanym folderze. Nazwa, folder, rozmiar i SHA-256 każdego pliku zgadzają się z kopią zachowaną przez wykonawcę. Użyto ponownie 4 kopii z pilota. Dostęp potwierdzono dla konta Karllondor. Drive IDs i parametry są w manifeście. Transfer bez zmiany bajtów zdjęć, klipów, planszy i źródłowych JPEG w ZIP. Osobne krótkie klipy są pochodnymi.

Status odcinka `draft`. Identyfikator odcinka i postu pozostają nieprzypisane.
