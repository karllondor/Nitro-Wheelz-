# PR #135 · Ciągłość rozruchu Nitro Hybrid

WORKFLOW_REF `7a96eea7453bc14135943d0c47546584bcced777` · 2.2.

CONTENT_PLAN — odtworzyć zgłoszone przejście z LAB `68de13e`, porównać pełne sekwencje rozruchu i dalszej jazdy w ACOUSTIC i DYNAMICS. Zachować WAV i telemetrię wału. Materiały trafią do istniejącego folderu PR #135 na Drive. [Uwagi Ownera](https://github.com/karllondor/Nitro-Wheelz-/pull/135#issuecomment-7589894650)

## Zmiana

W LAB `68de13e` STARTUP przechodził z pełnego DSP OPUS 2.0 do świeżego toru HYBRID. Kopiowanie kursora wału i korekta próbki nie przenosiły historii filtrów, ciśnienia w wydechu ani przebiegu barwy. Normalna jazda nie uruchamiała starego rozrusznika HYBRID.

W `2e1bf756da594aa9eeecb4248112321a1eb72fde` komponent rozrusznika wykorzystuje profil, tablicę zazębienia, szmer, uderzenia zębów i rezonanse obudowy z OPUS. Zegar wału HYBRID synchronizuje kompresję i spalanie od CRANK, przez pierwsze zapłony, do biegu jałowego. Te same banki, rezonatory, dolot i wydech przetwarzają wszystkie zdarzenia. Pinion zwalnia po zapłonie. W ACOUSTIC rozruch dołącza do mapy STOCK z krótkim przyrostem obrotów zależnym od profilu i gazu. W DYNAMICS istniejący OPUS 2.1 symuluje rozruch z zimnego stanu, sprzęgło oraz ustalenie obrotów. Przy wybranym HYBRID pierwszy gaz wyzwala normalny rozruch. Panel STARTUP uruchamia osobną próbę i po dwóch sekundach wraca do sterowania LIVE.

## Weryfikacja

- **PASS** — pięć aut, dwa tryby, cisza w OFF, ciągłość fazy i RPM przy przejściu do RUN, ustalenie po starcie, przyspieszanie, wysokie RPM i odjęcie. Dla obu źródeł użyto tego samego renderera produkcyjnego. Peak PCM HYBRID 0,983 FS. Pozostałe 30 plików PCM z wcześniejszego harnessu zgodne bajt w bajt. Test golden STOCK i integracja panelu sześciu głosów przeszły.
- W sekwencjach LIVE krok między ostatnim CATCH a pierwszym RUN wyniósł 0–7 RPM. W próbach STARTUP zmiana udziału energii przy granicy 0,95 s zmalała w każdej z pięciu konfiguracji w teście trzech pasm. Użyto sąsiednich okien 120 ms i pasm 40–150, 150–1000, 1000–6000 Hz względem energii 40–8000 Hz. To pomiar transjentu i ciągłości widmowej. Odsłuch nowego LAB pozostaje do oceny.
- **PASS** — dziesięć krótkich prób w scenie wyścigu i rzeczywistym torze sterowania desktopu. Po krótkim naciśnięciu gazu wszystkie auta przeszły OFF → CRANK → CATCH → RUN i zareagowały na ponowne dodanie gazu przy końcu CATCH. W oknach próby przyrost licznika pominięć wyniósł 0. Liczniki całych sesji, łącznie z inicjalizacją, odnotowały 0–12 underrunów. P95 generowania bloku 368 próbek wyniósł 1,13–1,77 ms na Linuxie, sterownik Dummy.
- RYU i BMW w DYNAMICS miały ustalone RPM po rozruchu około 773 i 897. Po syntetycznym szybkim wyhamowaniu do zera końcowe obroty tego modelu były podwyższone, około 1053 i 1262. To pomiar zakończenia opisanego śladu. Wyższe obroty po hamowaniu pozostają ograniczeniem obecnego modelu.
- **NOT RUN** — odsłuch, underruny i wydajność fizycznego urządzenia Android.

```sh
OUT_DIR=/tmp/hybrid-start godot --headless --path game --script res://tests/engine_hybrid_audition.gd
OUT_DIR=/tmp/hybrid-race godot --headless --max-fps 120 --path game --script res://tests/engine_hybrid_audition.gd -- race a86_kaiju dynamics
```

Materiały dla Dotka to porównania 01/02 całego STARTUP, 12-sekundowe sekwencje i surowe pliki obu trybów z CSV. Aktualizacja korzysta z dotychczasowego pakietu `com.karllondor.nitrowheelz.lab.engineaudition` i kodu wersji 71. [Drive](https://drive.google.com/drive/folders/1nhiJeo1rqIbBuK8BwaLEhcM1aoEA6E12) · [GitHub Actions LAB](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48577421686)

CONTENT_STATUS **READY_FOR_EDIT** · SOURCE_QUALITY **REVIEW_REQUIRED**. Wszystkie 13 plików sprawdzono według rozmiaru i SHA-256 zapisanej kopii na Drive. Do zamknięcia pozostaje odsłuch nowego LAB na urządzeniu. [STORY](../../content-events/2026-12-10-pr-135-hybrid-startup-continuity/STORY.md) · [Manifest](../../content-events/2026-12-10-pr-135-hybrid-startup-continuity/manifest.json)
