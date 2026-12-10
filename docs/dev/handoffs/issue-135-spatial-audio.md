# PR #135 · SPATIAL AUDIO 3.0: pozycyjny dźwięk auta

WORKFLOW_REF `7a96eea7453bc14135943d0c47546584bcced777` (main, Dev Log 2.2). `MEDIA_WORKFLOW.md`, `drive-config.json` i `CONTENT_QUALITY.md` przeczytane z main na początku i przed handoffem. Ostatnia zmiana tych plików: `92e369e3`.

Gałąź `claude/awesome-dirac-159ola`, ta sama izolowana gałąź OPUS HYBRID oparta na #135. Kod: `b2d21050fa72dad032ad9c31716ab6b78d7ea62b` (warstwy, emitery, panel, testy). `LAB_SOURCE`: `9741bbdc4303dfdc9d941123b528e86b6923c80a` (UID skryptów i poprawka narzędzia raportu). Workflow LAB: `a441dd64`. Nie ma PR. Nic nie trafiło do main ani do integracji QA70.

CONTENT_PLAN: w tej samej scenie wyścigu i przy tym samym punkcie pracy silnika (70 km/h, gaz 0,55) nagrać LEGACY i SPATIAL. Kamery: CHASE, FRONT, REAR, LEFT, RIGHT, TOP, HIGH, FAR, TOP-DOWN, solo warstw z przodu i z tyłu, przełączenia LEGACY↔SPATIAL, cięcia kamery i drift z kamerą przy torze i za autem. Auta: KAIJU, KITSUNE, RYU, BMW E30 i LADA 13B; głosy STOCK, OPUS 2.0 i OPUS HYBRID. Dodatkowo start na żywo w SPATIAL. Pełne nagrania (FLAC 24 bit) i raporty trafiają na prywatny Drive, a w Git zostają STORY i manifest.

## 1. Architektura

Jeden syntezator, jeden model spalania i dynamiki: zegar zapłonów, bufor, RPM, obciążenie, bieg i ogranicznik są wspólne. W trybie SPATIAL ten sam blok 368 próbek oddaje przed końcowym miksem pięć warstw (`engine_voice.gd`: `stem_mode`, `stems`, `stem_active`):

| Warstwa | Co zawiera | Źródło w aucie |
|---|---|---|
| ENGINE / MECHANICAL | mechanika (rezonator `mech`), szum i klik rozrusznika | komora silnika |
| EXHAUST | kolektory, waveguide, rezonatory, rura, bas, strzały i oddech, saturacja | końcówka wydechu (gniazdo modelu albo dane auta) |
| INTAKE / TURBO | rezonans dolotu (ITB), świst i flutter turbo, blow-off | miejsce dolotu / turbo |
| TYRES | pisk opon | przednia i tylna oś |
| COLLISION | tarcie o bandę i uderzenia | punkt kontaktu (normalna ściany) |

EXHAUST to reszta `s − ENGINE − INTAKE − TYRES − COLLISION`, więc suma warstw jest dokładnie sygnałem przed pogłosem i limiterem. W trybie warstw dolot opuszcza saturację wydechu (inaczej nie dałoby się go odseparować). W LEGACY tor liczy dokładnie to samo co przed zmianą: 55 WAV (`engine_hybrid_audition`) i 70 WAV (`opus_hybrid_audition`) bajt w bajt identycznych z bazą.

`spatial_audio.gd` to sześć lekkich emiterów `AudioStreamPlayer3D` (ENGINE, EXHAUST, INTAKE, TYRES F, TYRES R, COLLISION) z generatorami mono na szynie „Car 3D” (wysyłka do Master, limiter −0,3 dB). Nie ma drugiej syntezy: emitery dostają gotowe próbki warstw. Model odległości: inverse distance, `unit_size` 12 m, `max_db` +6 dB (zapas na mikser), pochłanianie powietrza (filtr 6,5 kHz, −18 dB z odległością), panorama 1,6. Kierunkowość: wydech 65° wzdłuż osi końcówki (−10 dB filtru poza stożkiem, bas pozostaje dookólny), silnik 75° w górę i do przodu (−7 dB, tłumienie nadwozia), dolot 80° do przodu (−6 dB).

Słuchacz: `AudioListener3D` na bieżącej kamerze (wyścig: TOP-DOWN, CHASE, CHASE CLOSE; Replay Studio: kamera reżysera we wszystkich trybach). Dla kamery ortograficznej słuchacz siedzi nad środkiem kadru na wysokości `clamp(size × 0,25, 8, 40)` m, tak jak kamera perspektywiczna, która widziałaby ten sam fragment. Zmiana kamery przesuwa tylko słuchacza: syntezator się nie restartuje, a wysokość dźwięku się nie zmienia. Nie ma automatycznej normalizacji: jedna stała kalibracja `CALIBRATION_DB` +5,3 dB (pomiar KAIJU STOCK, kamera CHASE = LEGACY ±0,0 LU), więc różnice odległości i kierunku zostają.

Doppler (opcja „DOPPLER · COMPARE”, domyślnie wyłączona): jedno `pitch_scale` dla wszystkich emiterów (pierścienie zostają zsynchronizowane), z prędkości radialnych, ograniczone do 0,85–1,18, wygładzane. Cięcie kamery albo teleport zerują śledzenie i wysokość wraca płynnie, bez skoku.

Przełączanie LEGACY ↔ SPATIAL: przenikanie 0,12 s w próbkach, nie w głośnościach odtwarzaczy (odtwarzacz 3D stosuje `volume_db` o 1–2 klatki później niż 2D). Nowa ścieżka zaczyna od tylu próbek ciszy, ile stara ma w kolejce, więc blok k gra w obu w tym samym momencie. Przy przejściu na SPATIAL czekamy („arming”), aż emitery 3D naprawdę zaczną pobierać próbki (Godot startuje je na najbliższym ticku fizyki). Krzywa wzmocnienia jest znormalizowana dla korelacji 0,5, więc suma mieści się w ±1,8 dB dla korelacji 0–1. Emitery tworzone są dopiero przy pierwszym wyborze SPATIAL: wyścig w LEGACY ma dokładnie jeden, oryginalny odtwarzacz.

## 2. Pozycje źródeł (dane aut)

`game/cars/audio_emitters.json` (schema `nitro.audio_emitters/1`), klucz = nazwa profilu. Osobny plik, bo zmiana JSON profilu unieważniłaby SHA zapisanych powtórek. Kolejność: gniazdo modelu → dane auta → ogólne auto (`DEFAULT`, widoczne w panelu). Współrzędne w przestrzeni modelu (przód −z, prawo +x), skalowane z autem (1,15).

| Auto | Silnik | Dolot / turbo | Wydech | Opony | Pochodzenie |
|---|---|---|---|---|---|
| KAIJU `a86_kaiju` | (0, 0,66, −0,88) | turbo przód-prawo (0,34, 0,74, −1,52) | gniazdo `Exhaust_L` GLB (−0,485, 0,24, 2,13) | gniazda kół GLB, osie −1,19 / 1,21 | wydech i koła z modelu; komora: szacunek układu 1UZ-FE |
| KITSUNE `a86_kitsune` | (0, 0,62, −0,95) | turbo przód-prawo (0,30, 0,70, −1,45) | gniazdo `Exhaust_L` (−0,525, 0,185, 2,03) | gniazda kół, −1,17 / 1,23 | jw., 3S-GE |
| BMW E30 `e30_blessed` | (0, 0,62, −1,05) | airbox przód-lewo (−0,36, 0,72, −1,55) | lewa końcówka pod zderzakiem (−0,55, 0,25, 2,12) | gniazda kół, −1,40 / 1,17 | GLB bez gniazda wydechu: szacunek |
| LADA 13B `lada_13b` | (0, 0,58, −1,12) | trąbki ITB z lewej (−0,24, 0,72, −1,18) | prawa końcówka (0,50, 0,31, 2,02) | gniazda kół, −1,40 / 1,02 | wydech z `lada_lowpoly.gd`; 13B: szacunek |
| LADA N20 `lada_n20` | jw. | turbo przód-prawo | lewa końcówka (−0,50, 0,31, 2,02) | jw. | wydech z `lada_lowpoly.gd` |
| RYU `ryu32_v8` | (0, 0,62, −0,85) | ITB w „V” (0, 0,86, −0,85) | duża pojedyncza (−0,46, 0,29, 2,20) | gniazda kół, −1,23 / 1,38 | wydech z `coupe_lowpoly.gd` |

Żadne z tych aut nie ma wydechu bocznego. Schemat go obsługuje (dowolna pozycja i kierunek `dir`).

## 3. Przybliżenia (jawnie)

- **Opony:** brak telemetrii pojedynczych kół. Jedna warstwa pisku dzielona na oś przednią i tylną (`sqrt(1−r)` / `sqrt(r)`), `r` = 0,62 przy jeździe prosto do 0,92 przy poślizgu 30° (drift to tylne koła; te auta mają napęd na tył). Fizyka bez zmian, żadnej czterokrotnej kopii sygnału.
- **Kolizja:** w wyścigu emiter przesuwa się na bok nadwozia, którym auto dotyka bandy (normalna ściany, prostokąt 1,8 × 4,2 m). Replay Studio nie zapisuje normalnej, więc uderzenie gra ze środka auta.
- **Silnik i dolot:** pozycje komory i dolotu to szacunek układu (brak modeli komory silnika); źródło każdego punktu w `provenance`.
- **Rotary 13B:** OPUS 2.0, NITRO HYBRID i OPUS HYBRID z założenia nie mają mechaniki rozrządu dla silnika Wankla (`mech` 0). Emiter ENGINE niesie tam tylko rozrusznik, a przód auta brzmi dolotem ITB. STOCK ma bardzo słabe tło mechaniki, słyszalne w solo tylko z kamery FRONT.
- **OPUS HYBRID:** mechanika była w poprzednim zadaniu ściszona per auto (uwaga Ownera: „zbyt metaliczny”). Separacja działa (metal w osobnym emiterze w komorze, wydech prawie bez 2–6 kHz), ale warstwa ENGINE jest bardzo cicha. Ewentualne przywrócenie mechaniki przy masce to decyzja do odsłuchu Ownera.
- **Car Swap:** gałąź oparta na #135 nie ma Car Swap w Replay Studio. `set_spatial_target()` przenosi te same emitery na nowe auto (wywoływane ponownie przy zmianie auta), test nie ma czego zamieniać.

## 4. Obsługa głosów (macierz)

| Głos | SPATIAL 3D | Uwagi |
|---|---|---|
| STOCK | **tak** (5 warstw) | |
| NITRO HYBRID | **tak** | render STOCK + silnik rozrusznika |
| OPUS 2.0 | **tak** | |
| OPUS HYBRID | **tak** | rozruch na żywo CRANK→RUN w warstwach |
| ASTRA 2.0 | **nie** | własny render bez warstw → automatycznie LEGACY MIX, panel: „this voice has no separated layers” |
| ASTRA 2.1 | **nie** | jw. |
| OPUS 2.1 | **nie** | jw. |

ACOUSTIC i DYNAMICS działają z każdym obsługiwanym głosem (wspólna ścieżka `engine_comparison`, w tym TRACE i STARTUP).

## 5. Wyniki pomiarów

Godot 4.7.2, Movie Maker pod Xvfb (opengl3, `--fixed-fps 30`): prawdziwy mikser 3D sceny wyścigu, 48 kHz stereo, bez muzyki i bez normalizacji. Analiza: `tools/spatial_audio_evidence.py` (EBU R128 przez ffmpeg, pasma, centroid, okna 10 ms; zdarzenia mierzone obwiednią 50 ms). Ten sam punkt pracy we wszystkich segmentach stałych.

| car · voice | CHASE−LEGACY LU | REAR−FRONT LU | L/R from LEFT / RIGHT dB | ENGINE solo FRONT−REAR dB | INTAKE solo FRONT−REAR dB | EXHAUST solo REAR−FRONT dB | centroid ENGINE / EXHAUST solo Hz | FAR−CHASE LU | switch dip worst dB | cut dip worst dB | clicks > 2 | dropouts | peak dBFS |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| a86_kaiju · OPUS | +0.5 | +4.8 | -2.2 / +1.9 | +2.1 | +4.7 | +4.8 | 2447 / 776 | -9.2 | -1.93 | -0.46 | 0 | 0 | -3.51 |
| a86_kaiju · OPUS_HYBRID | +0.0 | +4.8 | -2.2 / +2.0 | +1.9 | +3.7 | +4.7 | 2386 / 181 | -9.3 | -2.76 | -0.38 | 0 | 0 | -4.41 |
| a86_kaiju · STOCK | +0.0 | +4.7 | -2.2 / +2.0 | +1.9 | +5.0 | +4.9 | 2476 / 198 | -9.2 | -2.58 | -0.31 | 0 | 0 | -3.71 |
| a86_kitsune · OPUS | +0.3 | +4.5 | -2.1 / +1.8 | +2.2 | +7.0 | +4.5 | 2574 / 1066 | -9.1 | -1.41 | -0.30 | 0 | 0 | -6.57 |
| a86_kitsune · OPUS_HYBRID | +0.8 | +4.6 | -2.1 / +1.9 | +1.8 | +3.7 | +4.6 | 2540 / 278 | -9.3 | -0.16 | -0.23 | 0 | 0 | -5.69 |
| a86_kitsune · STOCK | +0.7 | +4.4 | -2.1 / +1.9 | +2.5 | +7.2 | +4.6 | 2557 / 295 | -9.0 | -0.19 | -0.13 | 0 | 0 | -4.24 |
| blue · OPUS | +0.8 | +4.8 | -2.3 / +2.1 | +2.0 | +2.1 | +4.8 | 2508 / 624 | -9.3 | -2.23 | -0.35 | 0 | 0 | -2.15 |
| blue · OPUS_HYBRID | +1.0 | +5.0 | -2.3 / +2.1 | +2.1 | +1.7 | +4.8 | 2460 / 189 | -9.2 | -1.75 | -0.24 | 0 | 0 | -2.58 |
| blue · STOCK | +0.9 | +4.9 | -2.3 / +2.1 | +1.8 | +1.9 | +4.9 | 2506 / 204 | -9.2 | -1.43 | -0.23 | 0 | 0 | -1.93 |
| e30 · OPUS | +0.7 | +4.7 | -2.2 / +1.9 | +1.9 | +3.1 | +4.7 | 2342 / 644 | -9.2 | -1.49 | +0.03 | 0 | 0 | -4.02 |
| e30 · OPUS_HYBRID | +1.6 | +4.7 | -2.3 / +2.0 | +2.4 | +3.5 | +4.7 | 2294 / 218 | -9.4 | -0.12 | -0.30 | 0 | 0 | -4.91 |
| e30 · STOCK | +1.4 | +4.7 | -2.2 / +2.0 | +2.3 | +3.9 | +4.7 | 2362 / 227 | -9.2 | -0.10 | -0.11 | 0 | 0 | -4.26 |
| red · OPUS | +0.2 | +3.8 | -1.6 / +1.9 | +0.0 | +2.6 | +4.2 | 695 / 767 | -9.3 | -1.24 | -0.54 | 0 | 0 | -1.14 |
| red · OPUS_HYBRID | +0.6 | +4.0 | -1.7 / +1.9 | +0.0 | +2.5 | +4.6 | 344 / 355 | -9.2 | -0.40 | -0.29 | 1 | 0 | -2.61 |
| red · STOCK | +0.6 | +4.4 | -1.8 / +2.1 | +6.7 | +2.3 | +4.6 | 3035 / 374 | -9.1 | -0.33 | -0.33 | 0 | 0 | -3.79 |

Jak czytać:

- **CHASE − LEGACY:** 0,0…+1,6 LU. Kalibracja jest jedna, stała, z KAIJU STOCK, więc inne auta i głosy różnią się o tyle, ile różni się ich naturalna kierunkowość.
- **REAR − FRONT:** +3,8…+5,0 LU, czyli wydech z tyłu jest wyraźnie głośniejszy. Panorama z kamer bocznych wynosi około 2 dB w stronę tyłu auta, gdzie gra wydech. Dla 13B (końcówka z prawej) LEFT daje −1,6…−1,8 dB zamiast −2,2.
- **Solo:** ENGINE jest głośniejszy z przodu (+1,8…+2,5 dB), INTAKE z przodu (+1,7…+7,2 dB), EXHAUST z tyłu (+4,2…+4,9 dB).
- **Widmo:** centroid ENGINE ok. 2,3–3 kHz (mechanika), EXHAUST STOCK/OPUS HYBRID 180–380 Hz, OPUS 2.0 620–1070 Hz.
- **Odległość:** FAR − CHASE od −9,0 do −9,4 LU. TOP/HIGH −4 LU, TOP-DOWN ortho −2 LU względem CHASE.
- **Ciągłość:** cięcia kamery mają dołek najwyżej −0,54 dB. Przełączenie LEGACY↔SPATIAL ma dołek do −2,76 dB (najgorzej KAIJU OPUS HYBRID). To pozostałość po różnicy barwy dwóch ścieżek w trakcie 0,12 s przenikania.
- **Zakłócenia:** zero dziur 10 ms, zero próbek pełnej skali, szczyt −1,1…−6,6 dBFS. Jeden „klik” powyżej progu 2,0 (13B OPUS HYBRID, cięcie na RIGHT, 2,04): to skok panoramy przy natychmiastowej zmianie słuchacza, a nie przerwa.
- **Drift:** około 1 LU mniej przy kamerze trackside niż za autem, panorama od −0,7 do −0,9 dB w stronę auta.

**Ważne dla odsłuchu — poziomy warstw.** Przy 70 km/h i gazie 0,55 warstwa ENGINE (mechanika) jest 33–35 dB pod wydechem w STOCK i OPUS 2.0, a w OPUS HYBRID jest praktycznie cicha (−70 LUFS w solo, ściszona w poprzednim zadaniu po uwadze „zbyt metaliczny”). INTAKE jest 20–30 dB pod wydechem (najgłośniejszy w 13B ITB: −37…−40 LUFS). Separacja istnieje i daje się sprawdzić solo/mute w mikserze, ale w domyślnym miksie obraz przestrzenny tworzy głównie wydech (kierunkowość, odległość, panorama). Mikser ma +6 dB zapasu, czyli zgodnie z briefem za mało, żeby wyciągnąć mechanikę na pierwszy plan. To decyzja Ownera po odsłuchu (patrz NEXT ACTION).

Start na żywo w SPATIAL 3D (pierwszy gaz po aktywacji, CRANK→RUN, potem cięcia kamery na wolnych):

| car · voice | CRANK→RUN CHASE LUFS | IDLE FRONT LUFS | IDLE REAR LUFS | REAR−FRONT LU | 10 ms dropouts | cut dip worst dB | peak dBFS |
|---|---|---|---|---|---|---|---|
| a86_kaiju · OPUS | -25.2 | -24.4 | -19.5 | +4.9 | 0 | -1.34 | -11.3 |
| a86_kaiju · OPUS_HYBRID | -20.5 | -18.8 | -14.4 | +4.4 | 0 | -0.73 | -5.0 |
| a86_kitsune · OPUS | -27.8 | -26.2 | -21.5 | +4.7 | 0 | -1.37 | -11.78 |
| a86_kitsune · OPUS_HYBRID | -25.4 | -23.7 | -19.4 | +4.3 | 1 | -1.67 | -7.34 |
| blue · OPUS | -27.5 | -26.6 | -21.7 | +4.9 | 0 | -0.63 | -11.67 |
| blue · OPUS_HYBRID | -22.3 | -20.9 | -15.9 | +5.0 | 0 | -1.37 | -7.73 |
| e30 · OPUS | -26.3 | -25.4 | -20.7 | +4.7 | 0 | -0.18 | -10.69 |
| e30 · OPUS_HYBRID | -24.1 | -22.7 | -17.9 | +4.8 | 0 | -0.47 | -9.31 |
| red · OPUS | -32.5 | -31.4 | -27.1 | +4.3 | 0 | -4.33 | -14.29 |
| red · OPUS_HYBRID | -25.3 | -23.8 | -18.8 | +5.0 | 1 | -2.28 | -5.12 |

CRANK→RUN odbywa się w warstwach i emiterach bez restartu. Jedno okno 10 ms poniżej −60 dBFS (KITSUNE i 13B OPUS HYBRID, ok. 1,34 s) to płynne wygaszenie rozrusznika tuż przed pierwszym zapłonem (−42 → −52 → −70 → −21 dB w 50 ms), a nie przerwa w buforze. Większe wahania przy cięciach na wolnych w 13B wynikają z lope'u rotora.

Koszt warstw (`spatial_audio_test`, Linux, ten sam głos i punkt pracy): STOCK ×1,15 (ok. 384 → 442 µs na blok), NITRO HYBRID ×1,07–1,37, OPUS 2.0 ×1,08 (780 → 845 µs), OPUS HYBRID ×1,11–1,13. To 3–5 % czasu rzeczywistego bloku 16,7 ms. Emitery nie syntetyzują: dostają gotowe próbki (sześć pierścieni mono).

## 6. Testy

- **PASS** `game/tests/spatial_audio_test.gd`, prawdziwa scena wyścigu, 5 aut:
  - LEGACY ma jeden odtwarzacz;
  - SPATIAL 3D z panelu daje sześć emiterów, pozycje z danych aut i gniazd GLB, silnik przed wydechem;
  - strona kontaktu z bandą (prawo, tył, środek);
  - siedem głosów: cztery z warstwami, ASTRA 2.0/2.1 i OPUS 2.1 przechodzą na LEGACY;
  - zmiany kamery [1, 2, 0, 1] nie zmieniają głosu ani wysokości i nie przerywają syntezy;
  - pauza, powrót do LEGACY, zwolnienie emiterów przy wyjściu;
  - mikser: zakres, SOLO, MUTE;
  - koszt warstw.
- **PASS** `game/tests/replay/spatial_replay_test.gd` (po `recording_test` w tym samym profilu):
  - SPATIAL w Replay Studio na aucie powtórki;
  - siedem trybów reżysera ze słuchaczem na kamerze;
  - przewijanie zatrzymuje emitery i jest dokładnie jeden węzeł;
  - odtwarzanie wznawia te same emitery;
  - LEGACY↔SPATIAL;
  - zwolnienie przy zamknięciu.
- **PASS** `audio_synth_golden_test`, `engine_audio_test`, `audio_lifecycle_test`, `audio_regression_test`, `dev_quick_panel_test`, `opus21_panel_integration_test`, `garage_audio_test`, `tools/check_project.py`.
- **PASS** LEGACY bajt w bajt: 55 WAV (`engine_hybrid_audition`) i 70 WAV (`opus_hybrid_audition`) identycznych z bazą `e7e02b2`.
- **PASS** 15 nagrań matrycy i 10 nagrań startu (powyżej). Kadry kamer sprawdzone na stykówce (`kaiju_cameras.jpg`).
- **NOT RUN** — odsłuch Ownera, fizyczny telefon z Androidem (CPU, underruny i pauza/wznowienie na urządzeniu). Benchmark godzinny pominięto zgodnie z briefem.
- Car Swap: brak w tej gałęzi (opisane w punkcie 3).

```sh
godot --headless --path game --script res://tests/spatial_audio_test.gd
xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path game --resolution 320x180 --fixed-fps 30 \
  --write-movie /tmp/cap/frame.png --script res://tests/spatial_capture.gd -- a86_kaiju OPUS_HYBRID /tmp/cap
python3 tools/spatial_audio_evidence.py /tmp/cap --out /tmp/cap-report
```

## 7. APK_DELIVERY

**DELIVERED** — [GitHub prerelease `lab-spatial-audio-9741bbd`](https://github.com/karllondor/Nitro-Wheelz-/releases/tag/lab-spatial-audio-9741bbd), [Actions run 48641398643](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48641398643).

- Plik: `Nitro-Wheelz-Audio-LAB-SPATIAL-3D-9741bbd.apk`, 153 206 439 bajtów, SHA-256 `a21e0fc90b879372e9707abf80e204e8e74622196f138516d0756efeefbb773b`. Hash jest zgodny z digestem zasobu GitHub i z ponownym pobraniem przez publiczny link.
- Pobieranie: https://github.com/karllondor/Nitro-Wheelz-/releases/download/lab-spatial-audio-9741bbd/Nitro-Wheelz-Audio-LAB-SPATIAL-3D-9741bbd.apk
- Pakiet `com.karllondor.nitrowheelz.lab.engineaudition`, etykieta „Nitro Audio LAB” (ta sama tożsamość aktualizowanego Audio LAB). Wersja 0.1.69 / code 73 (poprzedni: OPUS HYBRID `e7e02b2`, code 72). Źródło `9741bbdc4303dfdc9d941123b528e86b6923c80a`.
- Podpis `CD:1A:E2:A4:…:9B:7B:E2` = `SIGNING_CERT_SHA256`, v2+v3. arm64-v8a i x86_64.
- W APK są `spatial_audio.gd`, `audio_emitters.json` i `opus_hybrid.gd`.
- Emulator Android 15 (API 35, x86_64):
  - czysta instalacja i start PASS;
  - aktualizacja z `lab-opus-hybrid-e7e02b2` (code 72) do code 73 i start PASS;
  - `GDSCRIPT_ERRORS_AFTER_START=NONE` w obu przypadkach.
- QA70, QA, STABLE i Black Box LAB bez zmian. Status: CODE_READY tak · CI_PASS tak (emulator) · APK_DELIVERED tak · OWNER_PHONE_PASS **NOT RUN**.

Instalacja i odsłuch:

1. Otwórz link na telefonie i zainstaluj APK. Zaktualizuje on istniejący Audio LAB.
2. Uruchom **Nitro Audio LAB**. Podczas jazdy przytrzymaj prawy górny róg przez 800 ms, aby otworzyć **AUDIO**.
3. Przełącznik **LEGACY MIX / SPATIAL 3D** działa z każdym głosem, z ACOUSTIC i z DYNAMICS.
4. Mikser: ENGINE, EXHAUST, INTAKE/TURBO, TYRES, COLLISION w zakresie −24…+6 dB, z przyciskami **M** (wycisz), **S** (solo) i **RESET MIX**. **DOPPLER · COMPARE** jest domyślnie wyłączony.
5. Proponowana kolejność: OPUS HYBRID, start na żywo w SPATIAL 3D, jazda w CHASE, przełączenie LEGACY ↔ SPATIAL, zmiana kamery, potem STOCK i OPUS.

## 8. Treści

CONTENT_STATUS **READY_FOR_EDIT** · SOURCE_QUALITY **REVIEW_REQUIRED** (żaden plik nie przeszedł jeszcze odsłuchu redakcyjnego; QUALITY_REVIEW nie istnieje).

- STORY: [STORY.md](../../content-events/2026-12-10-pr-135-spatial-audio/STORY.md).
- MANIFEST: [manifest.json](../../content-events/2026-12-10-pr-135-spatial-audio/manifest.json) (29 zasobów).
- DRIVE: [`01_STORIES/2026-12-10_PR-135_Spatial-Audio-3D_9741bbd`](https://drive.google.com/drive/folders/1SSdLNkh3yi6WXZS-mwkVP9GbHBDvEg90):
  - 15 nagrań matrycy w `audio_spatial_matrix`, każde 50 s, FLAC 48 kHz / 24 bit, bezstratnie z przechwytu int32;
  - 10 nagrań startu w `audio_start_live`;
  - `kaiju_cameras.jpg`, `LISTENING_MAP.md`, `reports.tar.gz` (JSON i MD dla każdego nagrania, `segments.json` z pozycjami emiterów) oraz `SHA256SUMS`.
- Weryfikacja: wszystkie pliki wysłano z odwołania przypiętego do lokalnego SHA-256. Rozmiar na Drive jest zgodny z lokalnym we wszystkich 29 plikach. Konektor nie zwraca `sha256Checksum`.
- BRAKI: odsłuch Ownera, test na telefonie, nagranie z urządzenia (obraz z dźwiękiem), kontrola jakości źródeł.

## Handoff

MODEL: zgłoszone w czacie | BRANCH/COMMIT: `claude/awesome-dirac-159ola` @ kod `b2d2105`, LAB_SOURCE `9741bbd`, workflow `a441dd6` | FILES: `scripts/audio/spatial_audio.gd`, `cars/audio_emitters.json`, `drive_audio.gd`, `engine_voice.gd`, `engine_synth.gd`, `variants/opus/engine_synth.gd`, `variants/opus_hybrid/opus_hybrid.gd`, `variants/hybrid/nitro_hybrid.gd`, `engine_comparison.gd`, `race/race.gd`, `replay/replay_stage.gd`, `ui/dev_quick_panel.gd`, `tests/spatial_audio_test.gd`, `tests/replay/spatial_replay_test.gd`, `tests/spatial_capture.gd`, `tools/spatial_audio_evidence.py`, `tools/run_godot_checks.sh`, `.github/workflows/spatial-audio-lab.yml`, `.github/lab/spatial-audio-smoke.sh` | TESTS: desktop PASS (punkt 6), Android NOT RUN | DEVICE: brak fizycznego urządzenia; emulator Android 15 w CI | EVIDENCE: Drive powyżej | APPROVED ART: nie dotyczy (tylko audio) | BLOCKERS: brak | NEXT ACTION: odsłuch Ownera LEGACY vs SPATIAL na telefonie. Decyzja, czy w SPATIAL podnieść mechanikę i dolot (np. osobny trym warstw tylko w trybie SPATIAL albo szerszy zakres miksera), zwłaszcza dla OPUS HYBRID, gdzie mechanika jest praktycznie cicha. Ewentualnie zmniejszenie dołka przełączenia (~2,5 dB) dłuższym przenikaniem.
