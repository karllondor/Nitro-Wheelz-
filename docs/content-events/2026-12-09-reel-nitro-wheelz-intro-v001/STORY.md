# Reel: Nitro Wheelz intro w stylu kinetic text

- Story ID / revision: 2026-12-09-reel-nitro-wheelz-intro / v001
- Seria: Dev Log (Reel promocyjny konta nitro.drift.wheelz)
- Producent: agent (Claude Code, sesja chmurowa)
- CONTENT_PLAN: na prośbę Karlla odtworzyć styl Reela z jego zrzutu ekranu („It's called *content skills.*”: biały kadr, zaznaczenie tekstu, ikona, duży tytuł z kursywą, ciemna karta z tagami) dla Nitro Wheelz, wyłącznie z istniejących zasobów gry i zrzutów z repo; bez nowych nagrań jazdy.
- Workflow: 2.2 / workflow_commit_sha: 7a96eea (main, przeczytany 2026-12-09)
- Gałąź metadanych: zapisane na `claude/awesome-cerf-k7xmj5` (agent nie ma prawa push do content-lab); kolektor przenosi do content-lab
- Zadanie / PR: prośba właściciela w czacie; brak issue i PR
- Data zdarzenia / data zapisu / strefa: 2026-12-09 / 2026-12-09 / Europe/London
- Filar: Drift / Create
- Stan funkcji: nie dotyczy (materiał promocyjny, nie dowód funkcji)
- Test właściciela: pending (Karll ogląda cały film na telefonie)
- Materiały: WAITING_FOR_UPLOADER (MP4 przekazany Karllowi w czacie; agent nie ma ścieżki wysyłki 5 MB pliku na Drive)
- Manifest: [manifest.json](manifest.json)
- Drive folder ID / link: 02_EPISODES 1h1N9YtB9zoNoP4gHvbOAf6HiJKcM7Ne6
- Zastępuje manifest: brak

## Cel

Widz w 3 sekundy dowiaduje się, że to gra driftowa na telefon, zapamiętuje nazwę i ma powód, by wysłać Reela znajomemu.

## Przebieg

| Etap / data | Co zrobiliśmy i co naprawdę wyszło | Feedback / decyzja / źródło | Asset ID |
|---|---|---|---|
| Before / start | Zrzut Reela od Karlla jako wzór stylu | czat 2026-12-09 | brak (referencja, nie użyta w filmie) |
| Istotna próba | Próba postawienia projektu Remotion przez `npx create-video` | zablokowane przez kontrolę bezpieczeństwa sesji; zamiast tego HTML + Playwright + ffmpeg (ten sam model klatka = funkcja czasu) | — |
| Poprawka | v1: kolizja nagłówka z ikoną, łamanie zaznaczenia na końcu; v2: nachodzące napisy przy przejściach; v3: podpis „Gas holds the angle.” zmieniony, bo zrzut pokazuje 0° kąta, dodano etykietę KEY ART na grafice | przegląd klatek przez agenta | — |
| After / evidence | v3: 1080×1920, 30 fps, 25 s, bez audio | sha256 w manifeście | reel-intro-v003-master |

Brak próby nieudanej: udokumentowano powyżej (v1, v2 nie są zachowane jako pliki).
Brak historycznego capture: dotyczy — film nie zawiera nagrań jazdy.

## Pochodzenie i warunki

- Commit zawierający archiwalne pliki (`archive_commit_sha`): 7a96eea (main)
- Commit kodu/modelu pokazanego w każdym etapie: zrzuty z handoffów issue-27 (v0.1.39) i three-circuits (v0.1.49); grafika marki z game/assets/brand
- WIP lub zmieniony lokalny stan: brak
- Source kind: offline_render (motion graphics z nieruchomych zrzutów)
- Capture origin: reference (istniejące zrzuty i grafiki z repo)
- Metoda / urządzenie / renderer: Chromium (Playwright) → PNG → ffmpeg libx264 CRF 16
- Audio: brak; muzykę dodaje Karll w Instagramie

## Wynik

Gotowy roboczy Reel w stylu wzoru. Wszystkie ujęcia gry to prawdziwe zrzuty z repo; grafika ładowania jest oznaczona KEY ART. Film nie zawiera jazdy, więc nie dowodzi jakości driftu.

- Ten materiał pokazuje: markę, sterowanie dotykowe (zrzut), edytor torów (zrzut), styl nocny (grafika ładowania)
- Ten materiał nie dowodzi: jakości jazdy, FPS, testu telefonu, wydania funkcji
- Kolejne potrzebne ujęcie: czysty, zatwierdzony drift 5–10 s (np. z Replay Studio) zamiast nieruchomego zrzutu w scenie sterowania

## Dla Dotka

- Proponowany hook: „I'm building a *drift game.* for your phone.”
- Sekwencja: tekst+zaznaczenie → ikona+tytuł → karta z tagami → KEY ART → zrzut sterowania z tapnięciem GAS → trzy edytory torów → CTA „Send this to the friend who *drifts every roundabout.*”
- Projekt do edycji: [project/](project/)

## Dostarczenie i publikacja

- Oryginalna jakość: master 1080×1920 to oryginał renderu (brak wyższej wersji)
- Upload: owner upload; agent przekazał plik w czacie
- Weryfikacja: brak — plik nie jest jeszcze na Drive
- Jeśli WAITING_FOR_UPLOADER: wykonawca Claude Code; pakiet = MP4 przekazany w czacie + projekt w repo (odtwarza identyczne klatki); sha256 w manifeście
- Status odcinka: draft
- Episode ID / post ID / URL: brak
- Braki lub blokada: upload na 02_EPISODES; pełne obejrzenie przez Karlla

## Kontrola jakości wybranych materiałów

- Przeznaczenie: feature_demo (bez jazdy) / promocja marki
- SOURCE_QUALITY: REVIEW_REQUIRED — źródła to nieruchome zrzuty i grafiki; agent obejrzał je w całości, ale to nie jest niezależna ocena
- QUALITY_REVIEW: [quality-final.manual.json](quality-final.manual.json), agent, 2026-12-09, oględziny klatek
- Rejestr blokad i commit faktycznie odczytany: content-lab ebcc921 docs/content-lab/quality/holds.json — żadne źródło nie jest zablokowane
- Wynik source gate: REVIEW_REQUIRED (ścieżka manual_complete; CLI nie obsługuje zdjęć)
- FINAL_QUALITY odcinka: REVIEW_REQUIRED — agent sprawdził klatki, nie odtworzył filmu w czasie rzeczywistym; APPROVED wymaga pełnego obejrzenia
