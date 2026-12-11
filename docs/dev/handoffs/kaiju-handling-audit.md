# KAIJU · Handling review

**CONTENT_PLAN**

Porównać w tym samym widoku trajektorie KAIJU na płaskim asfalcie dla tych samych wejść w QA v0.1.69 i w eksperymencie. Zapisać inicjację gazem, utrzymanie driftu, trzy okrążenia w każdym kierunku i odzyskanie przyczepności. Pokazać metryki i zestawienie trajektorii w Owner QA. Odczyt kontraktu Dev Log 2.1 z `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`. Dowody z symulacji i odbiór na fizycznym telefonie mają osobne wyniki.

## BEFORE · reprodukcja przed zmianą

Baza `634836da509bf833c24d3d9f1f8c7696a07d659c` (QA v0.1.69), Godot 4.7.2, płaska nawierzchnia, krok 1/240 s i cyfrowy GAS. Przy wejściu z 43,2 km/h i skręcie 0,8 po 0,75 s auto ma 99 km/h i tylko 8,7° poślizgu. Z miejsca, GAS + DRIFT + pełny skręt daje po 16 s 207 km/h i tylko 0,89 obrotu nadwozia. REAL_POWER_TEST na tym samym wejściu obraca nadwozie szybciej, lecz powtarza wytracanie prędkości i pali poślizg aż do prawie poprzecznej jazdy.

`drive_accel × slide_drive_factor` daje 25,05 m/s² napędu w poślizgu w obu trybach arcade. Hamulec ręczny odbiera zaledwie 2 m/s² i zeruje obie dodatkowe składowe yaw od gazu. Przy rosnącej prędkości maleje blokada skrętu oraz dostępna rotacja. `rear_traction` osiąga 0,56 w poślizgu i 0,10 przy trzymanym DRIFT, więc w danych widać poślizg tylnej osi mimo zbyt dużego przyspieszenia wzdłużnego.

## Porównanie wersji i przyczyna

| Wersja lub element | Ustalenie |
|---|---|
| v0.1.66 · `84637c852740b5c3f50bee6a7d788e3371ace203` | KAIJU i KITSUNE nie występują w katalogu. Do QA v0.1.69 zmiany w `drive_model.gd` obejmują stan świateł cofania. Ślady pięciu wcześniejszych aut w trzech trybach są identyczne dla sekwencji jazdy na wprost, wejścia hamulcem ręcznym, gazu i odpuszczenia (15 porównań). |
| Wheel Factory 2.0 · `e90024a` | Nowe GLB, LOD, dobór fitmentu, skalowanie i zaciski. Zmiana kół w garażu zmienia wygląd i animację. Model dwuosiowy otrzymuje `wheelbase` z sekcji `handling`, bez szerokości opon, promienia GLB, masy i bezwładności kół. |
| Pierwszy KAIJU w QA · `1c4dfbd` | A86 wnosi własne liczby na wspólnym modelu. Napęd 27,23 m/s² i wysoki `slide_drive_factor` 0,92 pozwalają zachować 25,05 m/s² nawet wtedy, gdy model tylnej osi ogranicza już siłę boczną. Dotychczasowy A86 test akceptował dowolny pojedynczy krok z `is_drifting()` w 0,75 s próbie z ręcznym. |
| ARCADE | Historyczny profil per auto z podstawowym oporem kwadratowym. Sprawdzony bez nadpisania drag knee przez katalog, poza aktualnym przełącznikiem w menu. Opcja Baseline Physics w menu stosuje profil Łady do wszystkich aut. |
| ARCADE_PLUS | Domyślny tryb. Przy 100,8 km/h opór przechodzi w łagodniejszy wzrost z celem KAIJU 280 km/h. Napęd arcade w poślizgu dłużej przeważa nad rotacją. |
| REAL_POWER_TEST | Te same wejścia do wspólnego modelu przyczepności. Napęd korzysta z krzywej momentu, masy, zmiany biegów i limitu trakcji 5,0 m/s². Drag aerodynamiczny i hamowanie silnikiem różnią się od arcade. Wyniki trybu diagnostycznego nie są zapisywane. |

**Napęd i tylna oś.** `_power_grip_factor()` uzależnia boczną przyczepność od pedału i prędkości przez `pow(gas, 1.6)` i profil, a deklarowane 650 PS nie wchodzi bezpośrednio do wzoru. W KAIJU pełny gaz przy małej prędkości zabiera do 68% przyczepności, a w poślizgu model oddaje część tej redukcji, do 22% różnicy. Maksymalna siła boczna tylnej osi to `rear_grip × rear_traction × power_factor × brake_factor`. `rear_grip` wynosi 5,95, `rear_slide_grip` 0,56, a ręczny w BEFORE ustawia `rear_traction` na 0,10. Siła napędu wzdłuż nadwozia pozostaje wtedy duża. Podnosi składową prędkości wzdłużnej i osłabia kąt poślizgu, nawet gdy oś tylna pozostaje odczepiona.

**Wyzwalanie.** `powered_entry` wymaga GAS > 0,78, |steer| > 0,55, prędkości wzdłużnej > 8 m/s i poślizgu tylnej osi > 3,5°. `powered_donut` wymaga GAS > 0,95, |steer| > 0,88 i 2,5–8 m/s wzdłuż nadwozia. Pełny gaz na wprost nie wyzwala wejścia. Ręczny podpiera wówczas stan `sliding`, lecz wyłącza oba bonusy yaw od gazu. Okno pierwszego impulsu DRIFT trwa do 0,12 s. Progi i impulsy są takie same w BEFORE i AFTER. Utrata przyczepności przy 0,10 s w teście startu z miejsca już występowała w BEFORE, lecz auto następnie przyspieszało i nie osiągało 20° w 5 s.

**Yaw i przyczepność.** KAIJU ma bazowe tłumienie 1,16, zysk rotacji 0,50, pomoc kontry 0,56 oraz limit `clamp((13,5 + 2,6 × slide) / max(speed, 3), 0,29, 2,25)` rad/s. Maksymalny skręt to 36° przy postoju, 22° przy 72 km/h i 8° od 162 km/h. `reattach_seconds` 0,52 określa tempo powrotu współczynnika trakcji o pełną jednostkę. Do pełnego powrotu dochodzą czas pozostały w `slide_hold` i wyrównanie kąta. KITSUNE ma szybszy reattach 0,40, mocniejszą pomoc kontry 0,70 i mniejszy maksymalny ubytek przyczepności od gazu 58%. Własny model KAIJU nadal daje wyraźnie szybszy start w arcade (1,171 s do 100 km/h wobec 1,654 s KITSUNE). Ocena różnicy w odczuciu pozostaje częścią Owner QA.

**Android.** `race_touch.gd` jest identyczny w v0.1.66 i QA. GAS, DRIFT i joystick są przejmowane przez osobne ID. Scena wyścigu łączy te trzy osie we wspólnym kroku 120 Hz, następnie wykonuje dwa podkroki 240 Hz. Wstrzyknięte zdarzenia w portretowym oknie docierają do modelu w aktualnym Drift Parku, również w BEFORE. Anulowanie palca GAS zwalnia tylko gaz. Ten test obejmuje ścieżkę Godota na Linuxie. Androidowy backend dotykowy i fizyczne trzy palce mają status **NOT RUN**.

**Koła w praktyce.** Sygnatura KAIJU ma wizualnie 235/45R16 z przodu i 265/40R17 z tyłu (promienie montażu 0,309 i 0,3219 m). Zmiana z MESH CYAN na FIVE05 SILVER ładuje inne siatki i najbliższe dostępne fitmenty 16", skalowane do promieni piast KAIJU. Test produkcyjnej sceny wykazuje identyczną trajektorię przy tym samym wejściu na obu zestawach. Szacowana tabela biegu w REAL_POWER_TEST została osobno skalibrowana dla deklarowanej tylnej opony, lecz po wyborze felgi nie jest przeliczana. Rozmiar kół w menu sam nie tłumaczy objawu.

## AFTER · eksperyment KAIJU

Kod `a2844682aac5698ae17c3f64b988888bca0aad60`. Trzy opcjonalne parametry, aktywne w profilu KAIJU.

- `slide_drive_accel_limit = 4.6` m/s² ogranicza przenoszone przyspieszenie `× GAS` w stanie poślizgu, po zastosowaniu dotychczasowego `slide_drive_factor` i przed oporami. Podwozie może odzyskać rotację, zanim prędkość zmniejszy dostępny skręt.
- `powered_handbrake_grip = 0.45` zwiększa trakcję przy trzymanym DRIFT w stronę 0,45 proporcjonalnie do GAS i |steer| po impulsie wejścia. Naciśnięcie ręcznego nadal blokuje tylną oś w pierwszym kroku. Pełny GAS nie powoduje kolejnych impulsów.
- `slide_yaw_damping = 2.35` dodaje tłumienie wraz z kątem ruchu względem nadwozia między 8,6° i 37,2° oraz z udziałem poślizgu osi. Odjęcie samego wzdłużnego napędu w próbie pośredniej powodowało cykl nadrotacji i zwalniania w REAL_POWER_TEST. Zwiększenie tłumienia po wzroście kąta utrzymuje rotację i zapas na kontrę.

Deklaracja 650 PS i 780 Nm, tabela momentu, osiągi pełnego gazu na prostej, audio, zapisy, assety, układ dotyku i pozostałe profile zachowały parametry. Podczas szybkiego manewru testowego rozpoczętego przy 150 km/h końcowa prędkość w ARCADE_PLUS zmienia się z 219,7 na 183,6 km/h, a maksymalny yaw z 0,333 na 0,335 rad/s. To efekt ograniczenia siły przy wejściu w stan poślizgu, do oceny na telefonie przy wyjściu z szybkich zakrętów. Test ma z góry ustawiony ruch joysticka 0,65 przez 0,5 s, a potem pełny gaz na wprost.

### Wyniki z tych samych wejść

| Próba | BEFORE | AFTER |
|---|---:|---:|
| ARCADE_PLUS, GAS + skręt 0,8 z 43,2 km/h do 20° poślizgu | 5,63 s | 1,10 s |
| ARCADE_PLUS, GAS + pełny skręt z miejsca do 20° | brak w 5 s | 1,90 s |
| ARCADE_PLUS, utrzymany drift 15–55° w kontrolowanym zakresie prędkości | 0,00 s | 15,12 s |
| ARCADE_PLUS, ponowne wciśnięcie GAS, kąt przed i 0,5 s po | 31,9° → 26,9° | 27,8° → 29,4° |
| ARCADE_PLUS, 50% → 100% GAS, kąt przed i najwyższy w 2 s po | 14,0° → 18,4° | 13,7° → 40,2° |
| ARCADE_PLUS, GAS + DRIFT + pełny skręt, 18 s pomiaru po rozbiegu | 0,83 okrążenia, promień 199,8 m | 3,59 okrążenia, promień 4,50 m, ~20,3 km/h |
| ARCADE, ten sam donut | 1,13 okrążenia, promień 102,5 m | 3,59 okrążenia, promień 4,50 m |
| REAL_POWER_TEST, ten sam donut | 4,14 obrotu nadwozia, 1,61 okrążenia wokół wspólnego środka, błąd promienia do 4,87 m | 3,24 okrążenia, promień 6,29 m, błąd do 0,46 m |
| Dwie przekładki ósemki w ARCADE_PLUS / REAL_POWER_TEST | wymagane przecięcia nie wystąpiły | przecięcia śladu w odstępie 0,09 / 0,59 m |
| ARCADE_PLUS, odpuszczenie gazu i wyprostowanie, kąt < 5° i trakcja ≥ 0,99 | 2,69 s | 0,59 s |
| KAIJU, 0–100 km/h w ARCADE i ARCADE_PLUS / REAL_POWER_TEST | 1,171 / 6,096 s | 1,171 / 6,096 s |

Wynik donutów liczy kąt **pozycji auta** wokół wspólnego środka, kontroluje stałość promienia, prędkość, kąt poślizgu i obroty nadwozia. Pomiar dotyczy obu stron, osobno dla trzech trybów. Ósemka sprawdza dwa rzeczywiste przecięcia odcinków trajektorii w strefie przecięcia oraz znak poślizgu przeciwległych łuków. Pomiar jazdy porównawczej odczytuje dane co 0,05 s. Wszystkie 21 śladów kontroli jazdy (18 z pozostałych aut oraz trzy proste KAIJU) jest identycznych bajt w bajt między BEFORE i AFTER.

## Owner QA · Android

1. Zainstaluj **Nitro KAIJU BEFORE** i **Nitro KAIJU AFTER** obok siebie. To osobne, podpisane APK ARM64 dla Androida 7.0+, z pakietami `com.karllondor.nitrowheelz.lab.kaijubefore` oraz `com.karllondor.nitrowheelz.lab.kaijuafter`. Dane QA/STABLE należą do innych pakietów.
2. Wybierz KAIJU, ARCADE_PLUS i Drift Park → FREE DRIVE. Na tym samym pustym fragmencie asfaltu dojedź na wprost do 40–45 km/h, a potem przytrzymaj GAS i skręć joystickiem ok. 80%. Porównaj czas wejścia i ilość miejsca potrzebną na utrzymanie kąta.
3. Z podobnej prędkości wywołaj krótki poślizg DRIFT, puść DRIFT i dodaj GAS, gdy auto ma już wyraźny kąt. Następnie puść GAS i wycentruj joystick. Zapisz reakcję w obu fazach.
4. Od zera przytrzymaj GAS, DRIFT i joystick do oporu. Policz trzy pełne pętle wokół wspólnego punktu w prawo i w lewo. Spróbuj połączyć łuki, zmieniając kierunek przed domknięciem pierwszej pętli. Zwolnij sam GAS podczas trzymania dwóch pozostałych palców i sprawdź ich niezależność.
5. Powtórz w REAL_POWER_TEST. Porównaj też KITSUNE w ARCADE_PLUS, kontrolę przy kontrze oraz wyjście z szybszego łuku. Na końcu zmień MESH CYAN na FIVE05 SILVER i powtórz test bez zmiany trybu.
6. W wyniku zapisz wariant APK, Android/model telefonu, ustawienie fizyki i zakończenie każdej próby. W obu paczkach ekran podaje v0.1.69. Nazwa aplikacji wskazuje stronę porównania.

### Odtworzenie automatyczne

Na gałęzi testowej uruchom poniższe polecenia z głównego katalogu. Do BEFORE użyj oddzielnego worktree QA i tej samej wersji skryptu testowego. Negatywna kontrola zwraca kod 1.

```bash
mkdir -p /tmp/kaiju-after-data /tmp/kaiju-before-data /tmp/kaiju-before-source
KAIJU_TRACE_DIR=/tmp/kaiju-after-data godot --headless --path game \
  --script res://tests/kaiju_handling_test.gd
git worktree add --detach /tmp/kaiju-before-source 634836da509bf833c24d3d9f1f8c7696a07d659c
godot --headless --path /tmp/kaiju-before-source/game --editor --import
KAIJU_TRACE_DIR=/tmp/kaiju-before-data godot --headless --path /tmp/kaiju-before-source/game \
  --script "$PWD/game/tests/kaiju_handling_test.gd"
```

**Środowisko**

Codex (rodzina GPT-6, dokładny wariant niedostępny), Debian GNU/Linux 13 x86_64, Godot 4.7.2.stable.official.ed1daf0bf. Import, testy jazdy i podpis oraz struktura obu APK sprawdzone lokalnie. Fizyczny telefon, emulator Androida, Xbox i Windows mają status **NOT RUN**. Cloud nie wystawia CPU z VMX/SVM dla KVM, którego wymaga wspierana konfiguracja emulatora. Gałąź `agent/kaiju-handling-audit`, baza `qa-channel` v0.1.69. Odbiór na telefonie przed ewentualną integracją.

**Dowody**

[Metryki BEFORE](evidence/kaiju-handling/before.json) · [Metryki AFTER](evidence/kaiju-handling/after.json) · [Porównanie trajektorii](https://drive.google.com/file/d/1RriDamersZ0LslHj--DoSSkS--rCgfWv/view?usp=drivesdk)

| Paczka Android | SHA-256 APK po rozpakowaniu |
|---|---|
| [BEFORE · ZIP](https://drive.google.com/file/d/1U4KTUoEODDOlPuryZdMln97izzwuuSJV/view?usp=drivesdk) | `8ccd7c27a722183cc364783b2fda9d02960013f9a19250c6d5d788be668d421b` |
| [AFTER · ZIP](https://drive.google.com/file/d/1bfAZSMBo7ZDYao5LKQuKFzIJO3tDsJMB/view?usp=drivesdk) | `343b7ac329199b79cdeaf8f7da4a37614435017f20fcc62488df795bbc06c01f` |

Do instalacji rozpakuj ZIP i otwórz zawarty w nim APK. Kopie ZIP na Drive sprawdzono po ID, nazwie, folderze, rozmiarze i SHA-256. Dla APK sprawdzono tożsamość pakietu, architekturę, integralność ZIP i podpis v2/v3. Źródło AFTER zawiera wyłącznie zmianę fizyki `a284468`. Późniejsze commity na gałęzi dostarczają testy i dokumentację.

[Ślady CSV, wyniki testów i skrypt wykresu](https://drive.google.com/file/d/1_LUpL2QzoWC-lNF0zvFRuCNLr7HVTjKm/view?usp=drivesdk) · [Sumy śladów porównawczych](evidence/kaiju-handling/parity.json)

## Dev Log

- **WORKFLOW_REF** `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`
- **CONTENT_STATUS** `READY_FOR_EDIT` dla zweryfikowanego zestawienia telemetrycznego. Instalatory pozostają materiałem Owner QA.
- **STORY** [KAIJU · tor jazdy](../../content-events/2026-12-08/task-kaiju-handling/a2844682aac5698ae17c3f64b988888bca0aad60/v001/STORY.md)
- **MANIFEST** [Pochodzenie i odczyt Drive](../../content-events/2026-12-08/task-kaiju-handling/a2844682aac5698ae17c3f64b988888bca0aad60/v001/manifest.json)
- **DRIVE** [Prywatny folder KAIJU Handling Audit](https://drive.google.com/drive/folders/1K4FRTw3akpp09WNVAJzMYEEbS1LKHZV3)
- **BRAKI** Nagranie ze sterowania na fizycznym telefonie i ocena właściciela.
