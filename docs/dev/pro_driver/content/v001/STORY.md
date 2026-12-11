# Autonomiczny kierowca driftu w LAB: SAFE jeździ czysto, PRO driftuje częściowo, CONTENT jeszcze nie

Szablon workflow v2.2. Instrukcja: [MEDIA_WORKFLOW.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md).

- Story ID / revision: `nw-issue157-pro-driver` / v001
- Seria: Dev Log
- Producent: agent
- CONTENT_PLAN: **nie został zapisany jako osobny wpis przed zmianami kodu** (odstępstwo od workflow). Plan wykonany według specyfikacji #157 §6 i §7.3, zapisany tu po fakcie: pełne, nieprzerwane filmy przejazdów PRO/CONTENT z prawdziwego Replay Studio, krótkie wybory (przejścia, blisko ściany, clipping), dowody porażek, pliki powtórek i telemetrii; źródło: kod gałęzi eksperymentalnej przy znanym SHA.
- Workflow: 2.2 / workflow_commit_sha: `92e369e318fede5aaf5156c71b98988e1121fed6` (odczytany z `main` @ `7a96eea7453bc14135943d0c47546584bcced777`)
- Gałąź metadanych: content-lab; ta paczka leży na gałęzi eksperymentalnej (patrz „Dostarczenie”), wspólny indeks aktualizuje kolektor
- Zadanie / PR: [issue #157](https://github.com/karllondor/Nitro-Wheelz-/issues/157), gałąź `experiment/nitro-pro-driver-v1`, bez PR
- Data zdarzenia / data zapisu / strefa: 2026-12-10…2026-12-11 / 2026-12-11 / Europe/London
- Filar: Drift
- Stan funkcji: lab
- Test właściciela: pending (brak wyniku właściciela)
- Materiały: WAITING_FOR_UPLOADER — pliki pochodne, powtórki i telemetria są na Drive i sprawdzone; pełnojakościowe mastery AVI czekają na uploader (przekraczają limit konektora)
- Manifest: [manifest.json](manifest.json)
- Drive folder ID / link: `1Gk7jtqYEwEYIoDxMTcSg_lqwWr2Y8CSA` (`2026-12-11_ISSUE-157_Nitro-Pro-Driver` w `01_STORIES`)
- Zastępuje manifest: brak

## Cel

Gracz (na razie tylko właściciel w LAB) ma zobaczyć, jak jeden autonomiczny kierowca, używając wyłącznie prawdziwych przycisków gazu, hamulca, ręcznego i kierownicy, przejeżdża tory gry w trzech stylach: SAFE, PRO DRIFTER i CONTENT.

## Przebieg

| Etap / data | Co zrobiliśmy i co naprawdę wyszło | Feedback / decyzja / źródło | Asset ID |
|---|---|---|---|
| Before / 2026-12-10 | Brak autonomicznego kierowcy driftu; specyfikacja #157 na `d4f4ebc`. | Zadanie właściciela | brak capture |
| Istotna próba / 2026-12-10 | Pierwsza pełna wersja (`dd92181`): PRO na Sweepers 6/21 czystych i 3 zaakceptowane, Touge 10/1. Przyczyna: plan kąta i prędkości niemożliwy do utrzymania. | Pomiar, `TUNING.md` | brak filmu (tylko liczby) |
| Poprawka / 2026-12-11 | Wersja 1.1: wykonalny kąt PRO i łagodniejsze zrzucanie kąta. Sweepers 19/4, Touge 13/0. Progi bez zmian. | 9 wariantów (e1–e9) zmierzonych względem bazy na 7 autach × 3 seedy | brak filmu (tylko liczby) |
| After / evidence 2026-12-11 | Macierz 252 prób (7 aut × 4 tory × 3 profile × 3 seedy): SAFE 81/84 zaakceptowanych, PRO 5/84, CONTENT 0/84. Pięć pełnych filmów Replay Studio i klipy. | `RESULTS.md`, `REPORT.md` | patrz manifest |

Nieudane próby: udokumentowane — kontakt ze ścianą na Fuji (klip `fuji-e30-pro-wall-contact-REJECTED`), przejazd CONTENT na Cargo odrzucony za wyjazd poza pas, zasłonięta kamera AUTO na Cargo.
Brak historycznego capture: etapów „before” i „attempt” nie nagrano na wideo, są tylko liczby z macierzy.

## Pochodzenie i warunki

- `archive_commit_sha`: nie dotyczy (nowe nagrania)
- `depicted_code_sha`: `9a498176da5c51536ebe003395f8b898112da486` dla wszystkich filmów i powtórek (kod kierowcy identyczny z `31b8fb1`, na którym policzono macierz)
- WIP / lokalny stan: brak zmian w `game/` względem tego SHA w chwili renderu (lokalnie zmieniane były tylko dokumenty)
- Source kind: `replay_studio` (filmy) / `replay_data` (`.nwr`, `.csv`)
- Capture origin: `new_capture`
- Metoda: przejazd headless 120 Hz zapisany produkcyjnym rejestratorem powtórek → odtworzony przez prawdziwe Replay Studio (`pd_render.gd`) i zapisany silnikiem Godot 4.7.2 `--write-movie` (MJPEG 1280×720, 30 fps, Xvfb, renderer Linux w kontenerze chmurowym)
- Warunki: SUMMER, sucho, ARCADE_PLUS; Sweepers (biały, PRO, seed 3), Touge `route_7` (czerwony, PRO, seed 2), Cargo Crossover V6 (biały PRO seed 1; e30 CONTENT seed 2), Fuji Speedway Short (e30, PRO, seed 3); kamery AUTO director; zaakceptowany przejazd Cargo także w trybie CHASE (pełny film bez zasłonięć kontenerami, poza ~1 s przy wjeździe do tunelu)
- Audio: dźwięk gry nagrany silnikiem bez zmian poziomu
- Filmy Cargo zaczynają się od ~19,7 s jazdy z punktu startu Parku do pola CARGO START (prawdziwe sterowanie, poza mierzonym przejazdem)

## Wynik

SAFE przejeżdża wszystkie cztery tory czysto (81/84). PRO jedzie czysto na Sweepers (19/21) i częściowo na Touge i Cargo, ale tylko 5 przejazdów spełnia próg stylu; na Fuji każdy przejazd PRO kończy się kontaktem ze ścianą. CONTENT nie ma żadnego czystego przejazdu. Ruch auta jest deterministyczny: dwie pełne macierze dały identyczne wyniki.

- Ten materiał pokazuje: prawdziwą jazdę autonomicznego kierowcy na istniejącej fizyce, przejścia i jazdę blisko ściany na Sweepers, Touge i Cargo oraz realne błędy (Fuji, zasłonięta kamera).
- Ten materiał nie dowodzi: poziomu Drift Masters, działania na Androidzie, płynności 120 Hz na telefonie, akceptacji właściciela ani wdrożenia do QA.
- Kolejne potrzebne ujęcie: ocena właściciela w LAB; przejazd PRO na Fuji po poprawce; nagranie z telefonu (Android NOT RUN).

## Dla Dotka

- Proponowany hook: „Jeden kierowca, trzy charaktery — który przejedzie Cargo bez dotknięcia kontenera?” (pomysł, nie nowy fakt)
- Sekwencja 3–5 assetów: `sweepers-white-pro-transition-clip` → `touge-red-pro-near-wall-clip` → `cargo-white-pro-chase-near-wall-clip` → `fuji-e30-pro-wall-contact-REJECTED` (tylko jako uczciwy „jeszcze nie działa”, nie showcase)
- Para Before/After: brak (etapy przed poprawką nie mają filmu)
- Klip i zakres: zakresy in/out w manifeście; wszystkie klipy 5–7 s wycięte z masterów
- Materiały referencyjne tylko do analizy: `cargo-white-auto-camera-occlusion-REJECTED`
- Wcześniejsze użycie / episode_id: brak znanych

## Dostarczenie i publikacja

- Oryginalna jakość: mastery AVI (MJPEG 1280×720, 30 fps, PCM) bez zmniejszania; klipy H.264 6 Mb/s w natywnej rozdzielczości; podglądy całych przejazdów 480p w częściach poniżej limitu konektora
- Upload: bezpośredni (ścieżka A) przez konektor Drive dla klipów, podglądów, powtórek i telemetrii; mastery: ścieżka B
- Weryfikacja: zwrócone ID, folder nadrzędny, nazwa, rozmiar równy lokalnemu i widoczność PRIVATE; upload przypięty do SHA-256 pliku lokalnego; hash zapisanej kopii nie był sprawdzony (konektor nie zwraca sumy kontrolnej)
- WAITING_FOR_UPLOADER: mastery są w kontenerze sesji (lista, rozmiary i SHA-256 w manifeście); centralny uploader nie ma do nich dostępu. Każdy master można odtworzyć z powtórki `.nwr` na Drive i `pd_render.gd` przy `depicted_code_sha` (ruch identyczny bitowo; faza nieba może się różnić)
- Status odcinka: draft
- Episode ID / post ID / URL: brak
- Braki lub blokada: transport masterów; ocena właściciela; Android

## Kontrola jakości wybranych materiałów

- Przeznaczenie: showcase_driving (kandydaci: Sweepers, Touge, Cargo PRO) / bug_evidence (Fuji, zasłonięta kamera)
- SOURCE_QUALITY: REVIEW_REQUIRED dla wszystkich plików
- QUALITY_REVIEW: brak przeglądu przez człowieka. Automatycznie: bramka maszynowa przejazdu (kontakty, odzyskania, wyjazdy, styl) oraz skan płaskich kadrów i obejrzenie wybranych klatek przez agenta
- Dopuszczone źródła: żadne, do czasu przeglądu właściciela
- Odrzucone zakresy i powód: Cargo biały PRO CHASE 58,75–59,75 s (kamera w dachu tunelu); Cargo biały PRO AUTO 37,0–37,8 s i 94,8–97,8 s; Cargo e30 CONTENT AUTO 39,0–39,5, 44–45,5, 91–91,5, 96–97, 98,5–99,3 s (kamera w kontenerze); Fuji e30 PRO 8,5–15,5 s (kontakt ze ścianą); cały przejazd Cargo e30 CONTENT (wyjazd poza pas, styl)
- Rejestr blokad i commit faktycznie odczytany: `content-lab:docs/content-lab/quality/holds.json` @ `2a575900605c5bf115f8eaa453d9ec0605103f72`; żaden plik tej paczki nie ma blokady; aktywna blokada „One Run. Three Cars.” przypomina, że właściciel odrzuca jazdę z kontaktem ze ścianą
- Wynik source gate: REVIEW_REQUIRED (brak raportu przeglądu, więc `content_quality_check.py` nie ma czego walidować)
- FINAL_QUALITY odcinka: nie dotyczy

Przestrzegaj [CONTENT_QUALITY.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/CONTENT_QUALITY.md). Dostępność pliku i status paczki nie zatwierdzają zawartości.
