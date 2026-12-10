# PR #135 · OPUS HYBRID: korekta akustyczna

WORKFLOW_REF `7a96eea7453bc14135943d0c47546584bcced777` (main, Dev Log 2.2; `MEDIA_WORKFLOW.md` i `drive-config.json` przeczytane z main).

Gałąź `claude/awesome-dirac-159ola`. Baza: głowa PR #135 `71580b746a73c1424a17285a6fa2b47f323a0f58` plus merge dokumentów zarządczych z main `7a96eea` (`038b9769`, bez zmian w grze; w czterech konfliktach przyjęto wersję z main). Kod głosu: `e7e02b283387fa80f7e846e108003414700f0413`. Workflow LAB: `bb4b09ea`. Gałąź nie nadpisuje pracy integratora QA70 ani PR #135. Nie ma PR; nic nie trafiło do main.

CONTENT_PLAN — porównać A = STOCK + DYNAMICS, B = obecny NITRO HYBRID, C = nowy OPUS HYBRID oraz R = oryginalny OPUS 2.0 (bez full-range) na tej samej telemetrii. Wyrównać głośność (EBU R128) i zmierzyć rozruch, wolne obroty, niskie, średnie i wysokie obroty, zmianę biegu oraz odjęcie gazu. Pełne WAV, CSV i pomiary trafią na prywatny Drive, a w Git zostaną STORY i manifest.

## 1. Audyt wpływu nagrania big-block V8

Źródło: komentarze i `_why` w `game/scripts/audio/variants/opus/engine_synth.gd` (linie ~178–190, 235–290) oraz `variants/opus/profiles.gd`, a także handoffy #123. Nagranie Ownera (Plymouth Barracuda, starszy V8 z gaźnikiem i bezpośrednim rozrusznikiem) służyło za wzorzec przy tych elementach OPUS 2.0:

| Element OPUS 2.0 | Skąd | Ocena | OPUS HYBRID |
|---|---|---|---|
| Tablica zazębienia rozrusznika `MESH_ORDERS`, linia ~1,2/2,4 kHz, szmer, uderzenia zębów | Barracuda (rozruch) | Rozrusznik to cecha rozrusznika, nie V8; v6 już ściszył go do `START_WHINE` 0,4 pod oddechem tłoków | **Zachowane** (to rozruch, który Owner chwalił), poziom jak w OPUS 2.0 |
| „V8 idles 91–96 % poniżej 150 Hz”, Helmholtz 72 Hz, komory FDN, pochodna promieniowania | Barracuda + inne V8 na wolnych | Profil dużego V8 przyłożony do każdego auta przez wspólny „low voice” | **Usunięte** — bas i masa pochodzą z łańcucha STOCK, skalowanego per auto (`bass` 1,00–1,08) |
| Tykanie popychaczy (kurtoza 8–73), metaliczny mod głowicy `mech_hz×1,85`, klastry ticków | Barracuda / real idles | Główne źródło metaliczności na wolnych i niskich obrotach (mid 2–8 % w R) | **Usunięte**; mechanika STOCK ściszona per auto (`mech` 0–0,70, rotary 0) |
| Łaty KAIJU/RYU: bass 0,4, ring 1,5, pipe 3,5, ticks 1,3, body 1,5 | Pomiary „real V8 idle” | Charakter big-block przypisany 1UZ-FE i RYU | **Nieużywane**; z profilu OPUS brany jest wyłącznie blok `start` |
| Udział zapłonów w obwiedni pasm (firing-locked 0,00–0,22) | Barracuda | Fizycznie poprawne dla każdego tłokowego silnika | **Zachowane** jako podłoga impulsu (`pulse`) i tłumienie (`att`) |
| Wysoki „blowdown” full-range (ASTRA) od `81d25d0` | Nie Barracuda | Centroid 1,3–1,6 kHz przy wysokich obrotach, 11,5 % w 2–6 kHz dla KAIJU — najpewniej „F1” | **Brak**; ASTRA nie jest składnikiem. R w porównaniu = OPUS 2.0 z `full_range_acoustics=false` |

Prawdziwe cechy crossplane V8 (kolejność banków KAIJU `[0,1,1,0,1,0,0,1]`, nierówna wymiana w kolektorach) pochodzą z profilu auta i łańcucha STOCK, więc zostały.

## 2. Projekt

`game/scripts/audio/variants/opus_hybrid/opus_hybrid.gd` dziedziczy po `engine_synth.gd` (STOCK). Jeden tor: kolektory, waveguide wydechu, rezonatory, saturacja i limiter STOCK od CRANK do ogranicznika. Nie ma drugiego generatora, przejścia ani crossfade'u. Z OPUS 2.0 przeniesiono algorytm, nie generator:

- rozrusznik: klik, zazębienie, szmer, zęby, przyspieszanie wału przy każdym suwie, oddech tłoków wchodzący do **tego samego** wejścia wydechu; promieniowana pochodna oddechu (LP 800 Hz);
- pierwsze zapłony w ostatniej tercji CRANK, wypadające zapłony w CATCH (p = 0,3·(1−t)), bogata mieszanka, rozbieg wału po zapłonie;
- odpowiedź wału na spalanie, wędrowanie wolnych obrotów, wygładzanie `cyc_inc`/amplitudy co próbkę, dryf modów tłumika;
- podłoga impulsu spalania i tłumienie;
- na wolnych dodatkowy dzwon rezonatorów (×1,9) i rury (×2,6), wygaszane do +2500 rpm. To daje „nutę” zamiast plastikowego, czystego basu STOCK.

Charakter per auto (`CHARACTER` w pliku) jest zróżnicowany zamiast globalny:

| Auto (repo) | Silnik w JSON | Kluczowe różnice |
|---|---|---|
| KAIJU `a86_kaiju` | 1UZ-FE TURBO V8 | bas 1,08, rasp 0,70, mechanika 0,45, turbo 0,45 z oddechową wstęgą (pitch ≤ 4,6 kHz) |
| KITSUNE `a86_kitsune` | 3S-GE TURBO I4 | rasp 0,80, mechanika 0,70, turbo 0,60 (≤ 6 kHz) |
| RYU `blue` | V8 4.0 ITB | rasp 0,90, spójny dolot ITB 0,45 |
| BMW E30 `e30` | I6 M52B28 2.8 NA | mechanika 0,35, wyciszone surowe strzały przy odjęciu (patrz wyniki) |
| LADA `red` | 13B ROTARY ITB | brak mechaniki zaworów, lope rotora, ITB 0,55, dłuższy impuls 0,16 |

Integracja: `engine_comparison.gd` — głos `OPUS_HYBRID` („OPUS HYBRID”), `LIVE_START = ["HYBRID","OPUS_HYBRID"]` (rozruch na żywo przy pierwszym gazie, kontrakt `drive_start`), wspólne DYNAMICS (OPUS 2.1) i ACOUSTIC. `dev_quick_panel.gd` — drugi rząd panelu dla `*HYBRID`. STOCK, OPUS, NITRO HYBRID i pozostałe głosy są bez zmian (55 WAV z wcześniejszego harnessu bajt w bajt). Fizyka aut bez zmian.

## 3. Wyniki (rendery offline, Godot 4.7.2, 22 050 Hz)

Ten sam 14-sekundowy ślad DYNAMICS dla A/B/C/R: wolne, 0,38 gazu, pełny gaz do ogranicznika z biegami, odjęcie. Identyczne `_audible` na każdym ticku względem A.

Bas (20–150 Hz, poziom bezwzględny, C − A): wolne +1,8…+3,5 dB, niskie +0,7…+3,4, średnie −0,2…+0,7, wysokie 0…+1,9, odjęcie −1,1…+0,2 dB. Oryginalny OPUS 2.0 ma na wolnych −2,5…−5,1 dB względem STOCK.

Udział 2–6 kHz / centroid (szum metaliczny i „F1”):

| Auto | Okno | A STOCK | B NITRO HYBRID | C OPUS HYBRID | R OPUS 2.0 |
|---|---|---|---|---|---|
| KAIJU | wolne | 0,0 % / 77 Hz | 0,0 % / 74 Hz | 0,0 % / 108 Hz | 0,3 % / 164 Hz |
| KAIJU | wysokie | 2,4 % / 354 Hz | 0,9 % / 220 Hz | 1,2 % / 253 Hz | 2,4 % / 378 Hz |
| KITSUNE | wysokie | 3,6 % / 546 Hz | 1,8 % / 385 Hz | 2,8 % / 447 Hz | 3,6 % / 576 Hz |
| RYU | wysokie | 1,2 % / 288 Hz | 0,5 % / 218 Hz | 0,6 % / 244 Hz | 2,6 % / 371 Hz |
| BMW E30 | wysokie | 2,0 % / 402 Hz | 0,9 % / 323 Hz | 1,3 % / 357 Hz | 1,9 % / 399 Hz |
| BMW E30 | odjęcie | 35,8 % / 1561 Hz | 7,1 % / 484 Hz | 1,0 % / 266 Hz | 37,0 % / 1586 Hz |
| LADA 13B | wysokie | 2,8 % / 459 Hz | 1,0 % / 390 Hz | 1,9 % / 404 Hz | 2,6 % / 444 Hz |

Wcześniejszy pomiar OPUS z full-range dla KAIJU na wysokich obrotach: 11,5 % i centroid 1484 Hz. C ma mniej 2–6 kHz niż STOCK i OPUS 2.0 w każdym oknie, a na wolnych więcej „ciała” 150–500 Hz (16–27 % zamiast 4–15 %). Nie ma silnych tonów gwizdu (≤ 6 dB nad tłem) w oknach wysokich KAIJU/KITSUNE.

Rozruch ACOUSTIC (CRANK 0–0,60 s, CATCH 0,60–0,95 s):

| Auto | Centroid CRANK B / C / R | Udział 500–2000 Hz B / C / R | Wolne − CRANK [dB] B / C / R | Maks. skok 20 ms przy granicy B / C / R |
|---|---|---|---|---|
| KAIJU | 1292 / 865 / 826 Hz | 13 / 59 / 72 % | 22,2 / 8,6 / 6,1 | 2,7 / 4,0 / 5,4 dB |
| KITSUNE | 2174 / 1034 / 901 Hz | 22 / 67 / 44 % | 18,5 / 9,2 / 11,3 | 5,0 / 4,6 / 3,7 dB |
| RYU | 1766 / 878 / 882 Hz | 18 / 58 / 69 % | 21,6 / 9,8 / 6,3 | 3,7 / 2,9 / 3,2 dB |
| BMW E30 | 1284 / 899 / 741 Hz | 15 / 61 / 60 % | 20,6 / 7,5 / 8,2 | 3,8 / 5,0 / 2,6 dB |
| LADA 13B | 2301 / 1051 / 961 Hz | 29 / 68 / 62 % | 15,2 / 7,8 / 10,4 | 13,4 / 11,2 / 4,4 dB |

C ma rozruch z widmem i proporcją głośności bliską OPUS 2.0. B jest zdominowany przez szmer rozrusznika (centroid 1,3–2,3 kHz) i 15–22 dB cichszy od wolnych. Skok przy granicy to pojedyncze zapłony tłoków; w 13B lope rotora daje podobne wahania po obu stronach granicy (B również 13,4 dB). W ciągłych cyklach na żywo (`*_full_cycle_B_C.wav`) krok RMS CATCH→RUN dla C wyniósł 1,8–3,9 dB. W DYNAMICS wspólny model OPUS 2.1 po zapłonie podnosi obroty do ~1400–1580 rpm. To zachowanie istniejącego modelu, którego to zadanie nie zmienia.

Koszt: p95 renderu bloku 183 próbek — C 0,24–0,34 ms, A 0,22–0,39, R 0,47–0,78 ms (Linux, headless).

## 4. Testy

- **PASS** `game/tests/opus_hybrid_audition.gd` — pięć aut, A/B/C/R, STARTUP ACOUSTIC i DYNAMICS, cykle na żywo B i C; render deterministyczny (dwa przebiegi bajt w bajt).
- **PASS** sceny wyścigu ze startem (`-- race <auto> <tryb>`), pominięcia 0: kaiju i red w DYNAMICS i ACOUSTIC, blue, e30 i kitsune w ACOUSTIC.
- **PASS** `opus21_panel_integration_test` (siedem głosów, OPUS HYBRID w LIVE i DYNAMICS), `audio_synth_golden_test`, `engine_audio_test`, `audio_regression_test`, `audio_lifecycle_test`, `tools/check_project.py`; `engine_hybrid_audition.gd` — 55 WAV identycznych z bazą.
- **NOT RUN** — odsłuch Ownera, fizyczny telefon z Androidem (dźwięk, underruny, wydajność).

```sh
OUT_DIR=/tmp/opus-hybrid godot --headless --path game --script res://tests/opus_hybrid_audition.gd
OUT_DIR=/tmp/opus-hybrid-race godot --headless --max-fps 120 --path game --script res://tests/opus_hybrid_audition.gd -- race a86_kaiju dynamics
python3 tools/opus_hybrid_evidence.py /tmp/opus-hybrid /tmp/opus-hybrid-listen
```

## 5. Odsłuch

Kolejność: `*_start_OPUS20_vs_C.wav` (R, potem C), `*_start_ABC.wav`, `*_drive_ABC.wav` (A, B, C; po 14 s, przerwa 0,4 s), `*_full_cycle_B_C.wav`. Wszystkie pliki są wyrównane do −21 LUFS; wzmocnienia są w `listening-order.json`.

## 6. APK_DELIVERY

**DELIVERED** — [GitHub prerelease `lab-opus-hybrid-e7e02b2`](https://github.com/karllondor/Nitro-Wheelz-/releases/tag/lab-opus-hybrid-e7e02b2), [Actions run 48623746614](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48623746614).

- Plik: `Nitro-Wheelz-Audio-LAB-OPUS-HYBRID-e7e02b2.apk`, 153 152 430 bajtów, SHA-256 `0801188e5539f3a524ba6a6333bc714fe6830154f45435de84bc5878a3cc2a80` (zgodny z digestem zasobu GitHub). Pobieranie: https://github.com/karllondor/Nitro-Wheelz-/releases/download/lab-opus-hybrid-e7e02b2/Nitro-Wheelz-Audio-LAB-OPUS-HYBRID-e7e02b2.apk
- Pakiet `com.karllondor.nitrowheelz.lab.engineaudition`, etykieta „Nitro Audio LAB”, wersja 0.1.69 / code 72 (poprzedni Audio LAB: 71), źródło `e7e02b283387fa80f7e846e108003414700f0413`.
- Podpis `CD:1A:E2:A4:…:9B:7B:E2` = `SIGNING_CERT_SHA256` z `tools/channels.env`; arm64-v8a i x86_64.
- `opus_hybrid.gd` jest w APK (10 wystąpień ścieżki). Emulator Android 15 (API 35, x86_64): czysta instalacja i start PASS, aktualizacja z Audio LAB `2e1bf75` (code 71) do code 72 i start PASS.
- QA, STABLE i Black Box LAB nie zostały zmienione. Status: CODE_READY tak · CI_PASS tak (emulator) · APK_DELIVERED tak · OWNER_PHONE_PASS **NOT RUN**.

Instalacja: otwórz link na telefonie i zainstaluj APK. Zaktualizuje on istniejący Audio LAB. Uruchom **Nitro Audio LAB**, a podczas jazdy przytrzymaj prawy górny róg przez 800 ms, aby otworzyć **AUDIO**. Przed pierwszym gazem wybierz **OPUS HYBRID**, aby usłyszeć rozruch na żywo, albo naciśnij **STARTUP**. ACOUSTIC/DYNAMICS przełącza model obrotów.

## 7. Treści

CONTENT_STATUS **READY_FOR_EDIT** · SOURCE_QUALITY **REVIEW_REQUIRED** (żaden plik nie przeszedł jeszcze odsłuchu redakcyjnego; QUALITY_REVIEW nie istnieje). STORY: [STORY.md](../../content-events/2026-12-10-pr-135-opus-hybrid/STORY.md). MANIFEST: [manifest.json](../../content-events/2026-12-10-pr-135-opus-hybrid/manifest.json) (34 zasoby). DRIVE: [`01_STORIES/2026-12-10_PR-135_OPUS-Hybrid_e7e02b2`](https://drive.google.com/drive/folders/1PQgQh4bJJzspZP_94L4bRn2t_wLZ7YQl): 20 WAV, 10 ZIP z surowymi renderami i CSV, trzy pliki JSON i `SHA256SUMS.txt`. Wszystkie wysłano z odwołania przypiętego do lokalnego SHA-256; rozmiar na Drive jest zgodny z lokalnym. Konektor nie zwraca `sha256Checksum`. Archiwum 42 MB przekroczyło limit konektora, więc podzielono je na 10 paczek per auto bez rekompresji. BRAKI: odsłuch Ownera, test na telefonie, kontrola jakości źródeł.

## Handoff

MODEL: zgłoszone w czacie | BRANCH/COMMIT: `claude/awesome-dirac-159ola` @ kod `e7e02b2`, LAB `bb4b09e` | FILES: `variants/opus_hybrid/opus_hybrid.gd`, `engine_comparison.gd`, `ui/dev_quick_panel.gd`, `tests/opus_hybrid_audition.gd`, `tests/opus21_panel_integration_test.gd`, `tools/opus_hybrid_evidence.py`, `.github/workflows/opus-hybrid-lab.yml`, `.github/lab/opus-hybrid-smoke.sh` | TESTS: desktop PASS (powyżej), Android NOT RUN | DEVICE: brak fizycznego urządzenia; emulator Android 15 w CI | EVIDENCE: Drive powyżej | APPROVED ART: nie dotyczy (tylko audio) | BLOCKERS: brak | NEXT ACTION: odsłuch Ownera A/B/C i OPUS 2.0 vs C na telefonie; po akceptacji zastąpić NITRO HYBRID przez OPUS HYBRID w osobnym zadaniu.
