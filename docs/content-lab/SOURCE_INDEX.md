# Galeria i źródła historii — start dla Dotka

Stan odczytu: 6 grudnia 2026. Linki do plików poniżej są przypięte do źródłowego SHA. Odtwarzają dany checkpoint; **przed opowiedzeniem o aktualnym stanie odczytaj nowsze PR**.

## A86: gotowa historia Before → odrzucona próba → odbudowa → korekta

Źródła: [galeria A86](https://github.com/karllondor/Nitro-Wheelz-/blob/1c4dfbdb1cdf712b0a903c0e1f34e5a292f3ca9f/docs/review/issue-109/REVIEW_GALLERY.md), [raport techniczny](https://github.com/karllondor/Nitro-Wheelz-/blob/1c4dfbdb1cdf712b0a903c0e1f34e5a292f3ca9f/docs/review/issue-109/TECHNICAL_REPORT.md), [PR #122](https://github.com/karllondor/Nitro-Wheelz-/pull/122).

### Etap 1: źródło i cel

Karll dostarczył dwa modele koncepcyjne AI. Chcieliśmy przygotować samochody do gry, zachowując rozpoznawalny wygląd oraz możliwość malowania i użycia świateł. Oryginalne concept GLB nie są w repo; dostępne są rendery porównawcze. Nie przedstawiaj całego arkusza jako jednego zdjęcia źródłowego.

![KITSUNE: źródło po lewej i odbudowany model po prawej, ten sam kadr](https://raw.githubusercontent.com/karllondor/Nitro-Wheelz-/1c4dfbdb1cdf712b0a903c0e1f34e5a292f3ca9f/docs/review/issue-109/02_a86_cars/blender_closeups_vs_source/a86_kitsune_source_vs_built_hq.jpg)

**Zastosowanie w filmie:** wyciąć jeden logiczny panel źródłowy, następnie odpowiadający mu panel wyniku. Oryginalne znaki/tablice widoczne po stronie źródła nie należą do aktualnego modelu gry.

### Etap 2: rzeczywista odrzucona próba v1

Raport opisuje około 15 tys. trójkątów nadwozia, płaskie regiony koloru, nierówne granice kolorów, uproszczone lampy i wgnieciony błotnik. Właściciel odrzucił wynik. To jest potwierdzony konflikt wizualny. Nie skracaj przyczyny do „samo zmniejszenie liczby trójkątów zawsze niszczy model”: zmieniono również sposób materiałów/tekstur.

![KITSUNE v1 — zachowana odrzucona próba](https://raw.githubusercontent.com/karllondor/Nitro-Wheelz-/1c4dfbdb1cdf712b0a903c0e1f34e5a292f3ca9f/docs/review/issue-109/02_a86_cars/v1_rejected_flat_colour/a86_kitsune_nine_closed.jpg)

**Zastosowanie:** powiększ jeden widok i faktyczny uszkodzony detal. Napis `FIRST ATTEMPT` lub `REJECTED`. Nie twórz nowej deformacji generatywnie.

### Etap 3: odbudowa z teksturą

W v2 tekstura źródłowego modelu została wypalona na uproszczoną siatkę, z osobnymi maskami lakieru i obsługą świateł. Usunięto znaki i tekst. Galeria pokazuje source/built z tej samej kamery i oddzielne widoki oraz wireframe. Są to etapy iteracji, nie dowód akceptacji na telefonie.

**Zastosowanie:** dopasowany Before/After na tym samym fragmencie nadwozia. Około 1–2 s na stan, potem krótkie pokazanie efektu w Godot.

### Etap 4: szyby nadal wymagały poprawy

Glass v3 wprowadziło gładkie tafle, poprawione obrysy i uszczelki. Galeria wskazuje, że wcześniejsze rendery Blender w częściach 2.1–2.3 powstały przed tą poprawką. Nie używaj ich jako dowodu najnowszych szyb.

![Glass v3 — rzeczywiste porównanie przed i po w Godot](https://raw.githubusercontent.com/karllondor/Nitro-Wheelz-/1c4dfbdb1cdf712b0a903c0e1f34e5a292f3ca9f/docs/review/issue-109/02_a86_cars/glass_v3/godot_glass_before_after.jpg)

**Zastosowanie:** to idealna mała codzienna historia: model wyglądał lepiej, ale szyby zdradzały problem → kolejna korekta. Pokazać ten sam fragment zamiast pełnej małej tabeli.

### Etap 5: wynik w grze

![KITSUNE w Godot — wybrać pojedynczy kadr z oryginałów](https://raw.githubusercontent.com/karllondor/Nitro-Wheelz-/1c4dfbdb1cdf712b0a903c0e1f34e5a292f3ca9f/docs/review/issue-109/02_a86_cars/godot/sheet_kitsune_day.jpg)

[Pojedyncze źródłowe PNG](https://github.com/karllondor/Nitro-Wheelz-/tree/1c4dfbdb1cdf712b0a903c0e1f34e5a292f3ca9f/docs/review/issue-109/02_a86_cars/godot) są lepszym wejściem montażowym niż cała plansza. PR #122 scalono do QA 5 grudnia; nie jest to automatycznie wydanie ani dowód pełnego testu fizycznego telefonu.

**Brakujący materiał do nagrania:** czysty 6–10 s obrót/hero obu aut i po jednym kontrolowanym przejeździe 9:16. Galeria checkpointu mówi, że w tej paczce nie nagrano filmów.

## Wheel Factory 2.0: druga gotowa historia

[Indeks](https://github.com/karllondor/Nitro-Wheelz-/blob/1c4dfbdb1cdf712b0a903c0e1f34e5a292f3ca9f/docs/review/issue-109/01_wheel_factory/README.md) · [QA](https://github.com/karllondor/Nitro-Wheelz-/blob/1c4dfbdb1cdf712b0a903c0e1f34e5a292f3ca9f/docs/car_factory/wheel_factory_v2/qa_report.md)

![Warianty projektu kół — używać pojedynczych widoków](https://raw.githubusercontent.com/karllondor/Nitro-Wheelz-/1c4dfbdb1cdf712b0a903c0e1f34e5a292f3ca9f/docs/car_factory/wheel_factory_v2/renders/sheet_designs.jpg)

Opowieść: zamiast każdorazowo improwizować koło, przygotowujemy element o powtarzalnych wymiarach, wariantach detalu i dopasowaniu. Raport opisuje 4 wzory × 2 fitmenty. Nie przypisuj tego rezultatu wszystkim autom w grze bez sprawdzenia integracji.

**Do filmu:** duże zbliżenie felgi → poziomy detalu z tej samej kamery → koło na KITSUNE → koło na KAIJU. Potrzebne osobne ujęcia; zapisane arkusze są indeksem.

## Siedem zadań weekendowych

| PR | Temat | Jak pokazać w filmie |
|---|---|---|
| [#115](https://github.com/karllondor/Nitro-Wheelz-/pull/115) | Terrain3D lab | Jeden przejazd, podpis eksperymentu |
| [#116](https://github.com/karllondor/Nitro-Wheelz-/pull/116) | Niebo i cienie chmur | Ta sama kamera, kolejne pory dnia |
| [#117](https://github.com/karllondor/Nitro-Wheelz-/pull/117) | Oświetlenie aut | Pozycyjne/STOP w parze porównawczej |
| [#118](https://github.com/karllondor/Nitro-Wheelz-/pull/118) | Cinematic Replay Studio | Jeden przejazd w dwóch kamerach |
| [#119](https://github.com/karllondor/Nitro-Wheelz-/pull/119) | Skrzyżowania wielopoziomowe | Widoczna różnica poziomów; lab |
| [#120](https://github.com/karllondor/Nitro-Wheelz-/pull/120) | Oznaczenia i bariery Touge | Konkretne miejsce przed/po |
| [#121](https://github.com/karllondor/Nitro-Wheelz-/pull/121) | Menu i edytory | Krótka sekwencja gest → efekt |

To siedem zadań, nie siedem wydanych aktualizacji. Stan PR i integracji trzeba odczytać ponownie w dniu publikacji.

## Audio i wspólna wersja

- [#123 — Engine Synth 2.0, audio checkpoint](https://github.com/karllondor/Nitro-Wheelz-/pull/123)
- [#124 — integracja v0.1.68](https://github.com/karllondor/Nitro-Wheelz-/pull/124)
- [#125 — połączenie audio i replay](https://github.com/karllondor/Nitro-Wheelz-/pull/125)

Starszy raport A86 opisuje stan sprzed tej części prac. Nie cytuj jego `NOT STARTED` jako dzisiejszej prawdy, jeśli istnieje późniejszy checkpoint. W chwili odczytu audio i integracja pozostawały otwarte. Przed filmem o dźwięku należy odsłuchać właściwe WAV i sprawdzić aktualny werdykt.

## Istniejący capture/replay

[Handoff PR #118](https://github.com/karllondor/Nitro-Wheelz-/blob/53baab7f075316357702c1e2e966c55eea08dd01/docs/dev/handoffs/v0167-task02-cinematic-replay.md) · [capture_montage.gd](https://github.com/karllondor/Nitro-Wheelz-/blob/53baab7f075316357702c1e2e966c55eea08dd01/game/tests/replay/capture_montage.gd)

Dokumentowane próbki 640 × 360 / 12 FPS i pionowa 390 × 844 / 30 FPS są materiałami diagnostycznymi bez audio. Nie nadajemy im etykiety masterów social. Używamy istniejącej infrastruktury do przygotowania właściwego kadru i eksportu, gdy jest dostępna na używanym head.
