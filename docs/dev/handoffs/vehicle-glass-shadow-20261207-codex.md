# Vehicle glass shadows · P1

WORKFLOW_REF `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835` · Dev Log 2.1.

## CONTENT_PLAN

Przywrócić ciągłą sylwetkę kabiny w cieniu nowych aut. Zachować pełne obrazy PNG przed i po poprawce, przy identycznej pozie, kamerze i porze dnia. Punkt wyjścia to QA 0.1.69, `634836da509bf833c24d3d9f1f8c7696a07d659c`. Plan obejmuje DAY, DAWN i GOLDEN HOUR w Top Down, Chase i Replay Studio oraz odrębną próbę izolującą udział szyb w przebiegu cieni. Materiał powstanie na Godot 4.7.2 GL Compatibility. Dźwięk nie ilustruje tej zmiany. Konektor Drive odczytał skonfigurowany folder 01_STORIES. Dostęp zapisu potwierdzi dopiero zweryfikowany transfer.

## Zakres i przyczyna

- Model sesji: Codex (GPT-6). Dokładny wariant 6.2 i poziom High były w zleceniu. Identyfikatora wariantu i ustawienia effort nie udostępnił runtime.
- Branch `agent/vehicle-glass-shadow-fix`, baza `qa-channel@634836da509bf833c24d3d9f1f8c7696a07d659c` (QA 0.1.69). Osobny worktree. Przejrzano otwarte PR-y i issues, w tym #15, #48, #101, #109, #117, #118 i #131. Nie znaleziono osobnego issue o szybach. Zlecenie z rozmowy jest źródłem zakresu.
- Audyt objął 8 GLB karoserii, wariant Park w glTF i 13 GLB kół. Wszystkie powierzchnie `NW_Glass` są osobnymi, dwustronnymi prymitywami trójkątów z glTF `BLEND`. Karoserie, atlasy i koła są opaque. RYU-32 FLAME ma wyłącznie opaque `NW_Atlas` i nie wymaga dodatkowej siatki.
- Import Godot tworzy LOD-y i `ArrayMesh.shadow_mesh` dla karoserii. Zaimportowane instancje szyb mają cast mode ON i materiał z domyślną głębią opaque oraz `TRANSPARENCY_ALPHA_DEPTH_PRE_PASS`. W grze `NitroGlbCar` podmienia go na shader `nitro_car_glass`. Shader używa `blend_mix`, `cull_disabled` i zapisuje zmienne `ALPHA`. Nie używa `ALPHA_SCISSOR_THRESHOLD` ani `depth_prepass_alpha`. W Compatibility przezroczysta powierzchnia w tej konfiguracji omija przebieg cieni. Wymuszenie progu alpha lub zapisu głębi szyb wpłynęłoby na ich widoczność i nakładanie na wnętrze.
- `NitroGlbCar` wyprowadza jedną indeksowaną siatkę z samych pozycji wierzchołków `NW_Glass` na każdy mesh źródłowy. Współdzieli położenia identycznych wierzchołków i pomija niewłaściwe warianty UV2. Dwustronny opaque materiał trafia wyłącznie do przebiegu cieni przez `SHADOWS_ONLY`. Dziecko szyby dziedziczy widoczność i lokalny układ źródła oraz kopiuje jego warstwy. Regularne instancje współdzielą siatkę, a zasoby HQ zwalniają się z egzemplarzem.
- Istniejące castery karoserii, kół, przesuwnych lamp i zderzaków Park oraz kontaktowy cień asfaltu zachowują swoje ścieżki. Przebieg obrazu nadal używa pierwotnych materiałów. Globalna konfiguracja renderera, oświetlenia, kamera oraz źródłowe GLB, glTF i importy pozostały bez zmian.

| Auto | Trójkąty szyb w źródle i w jednym przebiegu nowej siatki |
|---|---:|
| KITSUNE, race / HQ | 2444 / 7904 |
| KAIJU, race / HQ | 2062 / 7112 |
| E30 Blessed | 536 |
| Lada 2106 RED, WHITE i Park WHITE | 464 |
| RYU-32 | 464 |
| RYU-32 FLAME | 0 |

## Dowody wizualne

- Fuji Speedway Short, stacja 822,02 m, skręt nadwozia +22°, Godot `4.7.2.stable.official.ed1daf0bf`, Debian 13 x86-64, Mesa 25.0.7 llvmpipe, OpenGL Compatibility, 1280 × 720, MEDIUM, atlas 4096, animacja chmur wstrzymana. Macierz zawiera 54 dopasowane pary z sześciu aut. Filmowy widok to rzeczywisty Replay Studio w trybie Side / Orbit ze stacjonarną próbką odtworzoną z tego samego położenia auta. Dla każdej pary porównano transformacje auta i kamery.
- Kontrola warsztatowa na obu A86 pokazała wypełnienie przerw kabiny w sylwetce cienia z góry, w widoku ukośnym i po translacji, obrocie, nachyleniu i zmianie skali. Po wyłączeniu cieni słońca oba stany siatki dały identyczny obraz piksel po pikselu w sześciu próbach. Przy aktywnych cieniach pojawia się oczekiwane lokalne zacienienie od szyb. W Top Down DAY cień E30 w tym punkcie mieścił się pod istniejącym obrysem i obrazy były identyczne.
- Garaż w profilu HIGH dał trzy identyczne pliki PNG przed i po zmianie (SHA-256) dla KITSUNE HQ, KAIJU HQ i E30.
- Pierwszy kontrolny pomiar A/B zmieniał cast mode na OFF i przez to wystawiał opaque proxy do przebiegu obrazu. Tę próbę odrzucono. W powtórce wyłączano widoczność proxy, zachowując `SHADOWS_ONLY`.
- Odtworzenie macierzy z aktywnym lokalnym ekranem GL, z katalogu głównego repozytorium.

```sh
OUT_DIR=/abs/unikalny-katalog godot --path game --rendering-driver opengl3 \
  --audio-driver Dummy --resolution 1280x720 --script res://tests/capture_vehicle_glass_shadows.gd
```

Użyj tej samej wersji skryptu przez ścieżkę absolutną w worktree bazy. Dodaj `CARS=a86_kitsune,a86_kaiju BENCH=1` dla próby kosztu siatki na gałęzi poprawki. Surowe dane obejmują `before/results.json`, `after/results.json` i `bench-verified/results.json` w katalogu dowodów sesji.

## Wydajność

- W każdej z 54 par licznik trójkątów przebiegu obrazu ma różnicę 0. Compatibility wykazał wzrost licznika wywołań dla klatki o 2 i wzrost trójkątów przebiegu cienia o dokładnie 2 × liczbę trójkątów szyby. Jest to jeden opaque draw na szybę zbiorczą auta w każdej z dwóch kaskad MEDIUM. Osobny licznik wywołań shadow zwraca w tym backendzie 0. Brak dodatkowego światła, tekstury, teksturowania w przebiegu głębi i pracy per frame po stronie GDScript.
- Czasy ścienne klatek llvmpipe, w milisekundach. W każdej komórce zmierzono 48 klatek na stan w kolejności ABBA, po odrzuceniu 8 klatek stabilizacji przed każdym blokiem. Scena, kamera, światło i przebieg obrazu były takie same. Dane pokazują obciążenie oraz zmienność na tym wykonawcy.

| Auto i próba | Mediana bez / z siatką | p95 bez / z siatką |
|---|---:|---:|
| KITSUNE · Top Down DAY | 85,55 / 84,39 | 114,28 / 113,68 |
| KITSUNE · Chase DAWN | 120,82 / 131,19 | 135,63 / 178,92 |
| KITSUNE · Replay GOLDEN HOUR | 115,30 / 110,68 | 139,33 / 122,87 |
| KAIJU · Top Down DAY | 80,19 / 82,08 | 87,26 / 92,56 |
| KAIJU · Chase DAWN | 133,09 / 132,19 | 146,53 / 159,29 |
| KAIJU · Replay GOLDEN HOUR | 117,08 / 114,94 | 135,62 / 134,96 |

Największy wzrost mediany i p95 wystąpił w KITSUNE Chase DAWN (+8,59% i +31,92%). W innych próbach mediana zmieniała się od −4,00% do +2,35%. Powtórka KITSUNE Chase DAWN po zakończeniu suity użyła 160 klatek na stan w dwóch odwróconych sekwencjach ABBA. Mediana wyniosła 122,72 / 123,29 ms (+0,47%), a p95 138,89 / 156,23 ms (+12,48%). Efekt w ogonie rozkładu wymaga weryfikacji na Androidzie. W garażu HIGH Godot raportował tę samą pamięć tekstur. Licznik buforów wzrósł o 0,1 MiB w zaokrągleniu dla każdego z dwóch HQ A86. Pomiar Android GPU i pamięci pozostaje NOT RUN.

## Testy i następny etap

Commit kodu i testów `54397941b2c8735f165ce700a21261159ad01606`. Wersja aplikacji pozostaje 0.1.69 na lokalnej gałęzi roboczej.

- PASS: 9 testów Python, trusted-base gate z `origin/main`, kontrola bez zmian zatwierdzonych źródeł oraz nowy test geometrii, materiału, transformacji, wariantów, zwalniania HQ i braku proxy dla FLAME.
- PASS: pełne `tools/run_godot_checks.sh` (kod wyjścia 0), 112 wpisów od importu po Replay Studio oraz trzy próby dwóch procesów LAN. Log zachowuje ostrzeżenia ObjectDB przy zamykaniu części scen.
- PASS: macierz 54 par w natywnym Compatibility oraz kontrola pikselowa A86. NOT RUN: fizyczny Android, emulator, sprzętowy GPU, Web, Windows, Xbox, podpisany APK i zdalny CI.
- Akceptacja na telefonie: na tym samym urządzeniu i profilu MEDIUM, z tą samą trasą i pozycją, porównać p50/p95 oraz powolną jazdę i zmianę Top Down ↔ Chase w DAY, DAWN i GOLDEN HOUR, a następnie przejść do Replay Studio. Szczególnie sprawdzić KITSUNE Chase DAWN, krawędź cienia kabiny i wizualną czytelność wnętrza.

## Dev Log

- WORKFLOW_REF `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, wersja 2.1. Konfigurację i instrukcję zweryfikowano ponownie przy handoffie.
- CONTENT_STATUS `READY_FOR_EDIT`. 126 pełnych oryginalnych PNG, 63 pary. Zweryfikowano identyfikatory, folder, nazwy, rozmiary i SHA-256 plików.
- STORY oraz MANIFEST są pod `docs/content-events/2026-12-07/task-vehicle-glass-shadow/54397941b2c8735f165ce700a21261159ad01606/v001/` na lokalnej gałęzi metadanych `agent/vehicle-glass-shadow-dev-log@0c4869a5513c2eda1c905559ce26f7b2d7edf175`, opartej o `content-lab`. Indeks pozostaje w gestii kolektora.
- DRIVE [Oryginały przed i po](https://drive.google.com/drive/folders/1IO2OazwIKcNAsrRQsKpcJLAMqa_GrNCx) · [Próbki wydajności](https://drive.google.com/file/d/18O0XyT1VWPqDbAQZfDycMjzO3Rivp_Nu/view?usp=drivesdk) · [Powtórka KITSUNE Chase DAWN](https://drive.google.com/file/d/18MwAxua-dvS6ZDs_2DGl-brY3yqVj_--/view?usp=drivesdk).
- BRAKI Do akceptacji gry pozostaje pomiar i kontrola fizycznego Androida. Handoff Dev Log korzysta z pełnych stilli zgodnie z CONTENT_PLAN. Publikacja odcinka pozostaje w istniejącym procesie redakcyjnym.
