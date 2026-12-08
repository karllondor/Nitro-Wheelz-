# Silnik, który słychać z mechaniki: OPUS Engine System 2.1

Szablon workflow v2.1. Instrukcja: [MEDIA_WORKFLOW.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md).

- **Story ID / rewizja:** issue109-opus-engine-2-1 / v001.
- **Seria:** Dev Log. **Producent:** agent (Claude Opus 5.5).
- **CONTENT_PLAN:** before = OPUS 2.0 (A); próba = dynamika 2.1 ze starą akustyką (B) oraz kontrole: wał sztywny i sprzęgło otwarte; after = pełne 2.1 (C). Materiał: rendery offline wyrównane do −20 LUFS, wykresy i start w prawdziwej scenie z PR #123.
- **Workflow:** 2.1. workflow_commit_sha: 3582a3e3307eaa48db19a7dd3d1ab9b8fb166835.
- **Gałąź metadanych:** content-lab. Wspólny indeks aktualizuje kolektor. Ta paczka leży w unikalnej ścieżce gałęzi zadania.
- **Zadanie / PR:** [#109](https://github.com/karllondor/Nitro-Wheelz-/issues/109), draft PR [#151](https://github.com/karllondor/Nitro-Wheelz-/pull/151), gałąź `experiment/opus-engine-synth-2-1`.
- **Data zdarzenia / zapisu / strefa:** 2026-12-08 / 2026-12-08 / Europe/London.
- **Filar:** Drift.
- **Stan funkcji:** lab.
- **Test właściciela:** not_run. Właściciel porównuje ASTRA 2.1 i OPUS 2.1 na telefonie.
- **Materiały:** WAITING_FOR_UPLOADER. W tym środowisku nie ma konektora Drive.
- **Manifest:** [manifest.json](manifest.json).
- **Drive folder ID:** root 16kjqT6myF2dVagWOTrdq536Ry8WX8e4R (z drive-config.json). Nic nie zostało przesłane.
- **Zastępuje manifest:** brak.

## Cel

Gracz słyszy silnik, który pracuje jak mechanizm. Po zmianie biegu obroty spadają o tyle, ile wynika z przełożeń. Przy odzyskaniu przyczepności w poślizgu obroty łapią drogę. Odcięcie zapłonu brzmi tak, jak działa w danym aucie.

## Przebieg

| Etap / data | Co zrobiliśmy i co naprawdę wyszło | Feedback / decyzja / źródło | Asset ID |
|---|---|---|---|
| Before / 2026-12-08 | Zmierzone: OPUS 2.0 słyszy obroty syntezatora QA. Po każdej zmianie biegu mapa prędkości startuje od 3600 rpm (KAIJU), a z przełożeń wychodzi 5130–6067 rpm. Ogranicznik pracuje z 3,25 Hz na wszystkich sześciu autach, niezależnie od silnika. | Decyzja: obroty mają wynikać z modelu napędu. | issue109-opus21-kaiju-real-start-held-prod-v001 |
| Istotna próba / 2026-12-08 | B: nowa dynamika ze starą akustyką. Ogranicznik na biegu zawisał w ciągłym odcięciu przy kinematycznym kole; naprawiła to liniowa opona wzdłużna. Twarde zatrzymanie ściągało obroty do 711 rpm przy biegu jałowym 900; naprawiły to regulator biegu jałowego działający tylko w strefie idle i wcześniejsze wysprzęglenie. Teraz minimum wynosi 853 rpm. | Kontrole: wał sztywny i sprzęgło otwarte. Przy otwartym sprzęgle wał korbowy się nie zmienia. | issue109-opus21-kaiju-regrip-chart-v001, issue109-opus21-limiter-chart-v001 |
| After / evidence | C: pełne 2.1. 288 renderów: KAIJU i KITSUNE na 3 seedach, każde auto co najmniej raz. B i C mają identyczną mechanikę (60/60 przebiegów). | Do porównania na telefonie przez właściciela. | issue109-opus21-kaiju-pull-abc-v001 i pozostałe „after” w manifeście |

Brak próby nieudanej: nie dotyczy. Próby i poprawki opisano wyżej.
Brak historycznego capture: brak nagrania z telefonu. Wymaga zintegrowanego panelu.

## Pochodzenie i warunki

- **Archive commit:** nie dotyczy (nowe rendery).
- **depicted_code_sha:** 2beaf74c44ccb7a20fa73ff7c27379e7abd17c98 dla renderów z laboratorium. Rendery w real_scene_start_pr123 pochodzą z tych samych plików OPUS 2.1 w scratchowej kopii PR #123 (9bd0239a84ae660ff0610a4c9e389fc11332976d).
- **WIP / lokalny stan:** brak. Wszystkie rendery wygenerowano ponownie z commita.
- **Source kind:** offline_render. **Capture origin:** new_capture.
- **Metoda:** Godot 4.7.2 headless, sterownik audio Dummy, 22050 Hz, PCM 16-bit. Sterowanie 120 Hz, mechanika 960 Hz.
- **Warunki:** scenariusze z `game/tests/opus21_scenarios.gd` (start, blipy, przyspieszanie, odpuszczenie gazu, ogranicznik, regrip, drift). Seedy 1–3.
- **Audio:** obroty i obciążenie są w pliku CSV obok każdego renderu. Pliki ABC wyrównano do −20 LUFS (BS.1770-4 z bramkowaniem); zmiana wzmocnienia każdego pliku jest w lab_metrics.json.

## Wynik

Zmierzone, nie odsłuchane: Claude nie słyszy. Rendery pokazują, że w 2.1:
- spadek obrotów po zmianie biegu wynika z przełożeń;
- przy regripie obroty spadają o około 1177 rpm (KAIJU) i wracają na obroty drogi;
- przy otwartym sprzęgle wał się nie zmienia;
- ogranicznik ma częstotliwość wynikającą ze strategii odcięcia (KAIJU 21 Hz, KITSUNE 19 Hz).
Otwarte zostają: test na telefonie, decyzja właściciela i upload na Drive.

- **Ten materiał pokazuje:** różnice A/B/C w obrotach i dźwięku przy tej samej głośności oraz zachowanie mechaniki.
- **Ten materiał nie dowodzi:** wydajności ani brzmienia na telefonie, ani akceptacji właściciela.
- **Kolejne potrzebne ujęcie:** telefon, KAIJU, tryb DYNAMICS, OPUS 2.1, potem ASTRA 2.1. Start z wciśniętym gazem, przyspieszanie przez biegi, drift z regripem.

## Dla Dotka

- **Proponowany hook:** „Ten sam gaz, inny bieg: dlaczego silnik nie może kłamać”.
- **Sekwencja assetów:**
  1. kaiju-pull-abc → zmiany biegów, A potem C;
  2. shift-drops-chart → liczby spadków;
  3. kaiju-regrip-abc → poślizg i złapanie przyczepności;
  4. kaiju-regrip-chart → próba kontrolna ze sprzęgłem;
  5. kaiju-limiter-free-abc → ogranicznik.
- **Para Before/After:** kaiju-real-start-held-prod / kaiju-real-start-held-opus21. Ta sama scena, ten sam przebieg pedału.
- **Klipy:** pliki ABC to A, B i C następujące po sobie, każdy pełnej długości scenariusza. Wybór zakresów należy do Dotka.
- **Materiały referencyjne:** brak. Nie użyto nagrań prawdziwych silników.
- **Wcześniejsze użycie:** unknown.

## Dostarczenie i publikacja

- **Oryginalna jakość:** pełne rendery 22050 Hz PCM, bez kompresji i zmiany próbkowania.
- **Upload:** nie wykonano. Ścieżka B: centralny uploader albo właściciel.
- **Weryfikacja:** lokalne SHA-256 każdego pliku w SHA256SUMS.txt (684 pliki, 329 MB). Kopii na Drive brak.
- **WAITING_FOR_UPLOADER:** paczka na komputerze właściciela: `/home/karll/NITRO Wheelz/content-staging/2026-12-08/issue-109-opus-engine-2-1/v001`. Lista plików i SHA-256 jest w SHA256SUMS.txt (sha256 listy: 10dca33eea7eddb696b070fbc394e6605d6ceca672a20df9becf9424eb03e976).
- **Status odcinka:** draft.
- **Braki:** upload i weryfikacja na Drive, nagranie z telefonu.
