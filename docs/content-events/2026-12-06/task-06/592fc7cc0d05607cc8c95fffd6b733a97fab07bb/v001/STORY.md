# Ten sam tor, dwa poziomy

- **Story ID** `pr119-crossover-pass` · `v001` · Dev Log · Create · producent agent.
- **CONTENT_PLAN** Odtworzony na potrzeby backfillu. Zestawić archiwalne próby z przejazdem po obu poziomach i przez tunel oraz wskazać dowód rozdzielenia jezdni. Źródło to draft PR #119. Dostęp do przypisanego folderu sprawdzono w tym backfillu.
- **Stan funkcji** Grywalna scena testowa w drafcie PR #119. Test właściciela tego builda ma status `unknown`. W zgłoszeniu #53 jest feedback z wcześniejszego builda Android, v0.1.49. [PR #119](https://github.com/karllondor/Nitro-Wheelz-/pull/119) · [Feedback w #53](https://github.com/karllondor/Nitro-Wheelz-/issues/53)
- **Daty** Feedback 26 listopada 2026. Implementacja, próby i sprawdzenie 5 grudnia. Backfill 6 grudnia. Czasy w manifeście podano w UTC.
- **Workflow** v2.1, `3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`. [Instrukcja](https://github.com/karllondor/Nitro-Wheelz-/blob/3582a3e3307eaa48db19a7dd3d1ab9b8fb166835/docs/content-lab/MEDIA_WORKFLOW.md)
- **Materiały** `READY_FOR_EDIT`. [Manifest](manifest.json) · [Prywatny folder PR #119](https://drive.google.com/drive/folders/1O_9dyCYgr47bYrvWmGRb7ugOzeGx4lTq)

## Cel

Gracz ma przejechać nad własną trasą, po chwili znaleźć się pod tym samym mostem i wjechać do tunelu na dolnym odcinku.

## Przebieg

| Etap | Obserwacja i decyzja | Ujęcia |
| --- | --- | --- |
| **BEFORE** · 26 listopada i 5 grudnia | Po testach MY TOUGE ROUTE i MY FOREST ROUTE Karll opisał problem z budową skrzyżowania na dwóch wysokościach i poprosił o tunele. W późniejszym teście kontrolnym dotychczasowy wybór drogi według XZ przy tym samym skrzyżowaniu wskazał 11 m dla dolnej jezdni na 2 m. Punktem wyjścia był `7eeff8d`. [Zgłoszenie #53](https://github.com/karllondor/Nitro-Wheelz-/issues/53) · [Powtórzenie kontroli XZ](https://github.com/karllondor/Nitro-Wheelz-/blob/592fc7cc0d05607cc8c95fffd6b733a97fab07bb/game/tests/task06_crossover_test.gd) | `missing` dla historycznego kadru sprzed implementacji. |
| **ATTEMPT** · 5 grudnia | Pierwszy render grywalnego prototypu zachował most, portal i widok w stronę wyjazdu oraz ujęcia z reflektorami i bez nich. Przy próbie skierowania świateł z górnej drogi w dół sekcja asfaltu pod mostem była już osłonięta maską, ale pełna klatka wciąż różniła się od kontroli z wyłączonymi światłami. Świadome włączenie odbiornika na dolnym poziomie uwidoczniło przeciek. | `pr119-early-bridge-v001`, `pr119-early-leak-masked-v001`, `pr119-early-leak-off-v001`, `pr119-early-leak-unmasked-v001` |
| **DECYZJA** · 5 grudnia | Do wyboru drogi dołożyliśmy wysokość, ID segmentu i ciągłość postępu na trasie. Odbiorniki światła górnej i dolnej drogi rozdzieliliśmy także na spodzie mostu i terenie przy skrzyżowaniu. W wątkach zadań zapisaliśmy wspólny interfejs dla nawierzchni, oznaczeń i kamer. [Uzgodnienie oznaczeń](https://github.com/karllondor/Nitro-Wheelz-/issues/53#issuecomment-7439106100) · [Interfejs kamery](https://github.com/karllondor/Nitro-Wheelz-/issues/114#issuecomment-7439429139) | `pr119-leak-masked-v001` i `pr119-leak-unmasked-v001` |
| **AFTER** · 5 grudnia | Na Crossover Pass widać przejazd Łady po górnej jezdni, dolne podejście pod most oraz wjazd do oświetlonego tunelu i wyjazd na zakręt. Prześwit pod mostem to 8,2 m. Tunel ma 34 m długości i 5,2 m wolnej wysokości. [Handoff i warunki testu](https://github.com/karllondor/Nitro-Wheelz-/blob/592fc7cc0d05607cc8c95fffd6b733a97fab07bb/docs/dev/handoffs/v0167-task06-crossover.md) | `pr119-bridge-v001`, `pr119-lower-approach-v001`, `pr119-portal-v001`, `pr119-bore-lamps-on-v001` |
| **PROOF** · 5 grudnia | W końcowej kontroli obraz dolnej jezdni z maską zgadzał się piksel w piksel z kontrolą z wyłączonymi reflektorami. Po świadomym włączeniu dolnego odbiornika pojawił się przeciek. Testy w Godot na Linuksie i w Chromium WebGL pokonały po dwa pełne okrążenia w każdą stronę. Sprawdzono 324 punkty nawierzchni, 10 bramek w każdym kierunku i wznowienie jazdy na obu poziomach. [Weryfikator kadrów](https://github.com/karllondor/Nitro-Wheelz-/blob/592fc7cc0d05607cc8c95fffd6b733a97fab07bb/docs/dev/handoffs/v0167-task06-evidence/check_pixels.py) · [Macierz testów](https://github.com/karllondor/Nitro-Wheelz-/blob/592fc7cc0d05607cc8c95fffd6b733a97fab07bb/docs/dev/handoffs/v0167-task06-crossover.md#verification-and-qualification) | `pr119-leak-masked-v001`, `pr119-leak-off-v001`, `pr119-leak-unmasked-v001`, `pr119-web-forward-v001`, `pr119-web-reverse-v001` |

## Pochodzenie i ograniczenia

Zachowane klatki Godot GL to oryginalne PNG 960 × 540 z Linuksa i Mesa llvmpipe. Dwa zrzuty Chromium WebGL 2 mają ten sam rozmiar i zawierają HUD sceny. Wszystkie pokazują czerwoną Ładę na Crossover Pass, seed 53. Wczesna próba pochodzi z roboczego stanu sprzed pierwszego commita i dokładne SHA pokazanego kodu jest nieznane. Commit `592fc7c` archiwizuje końcowe klatki i zrzuty Web. Manifest osobno opisuje stan kodu podczas renderowania. Plansza JPEG 924 × 783 jest zachowaną pochodną sześciu wczesnych klatek.

**Missing** Historyczny obraz BEFORE, oryginały prywatnych materiałów z telefonu wymienione w #53, film z pełnego przejazdu, klip 5–10 s, osobna ścieżka audio i pionowy master. Materiał pokazuje działanie sceny testowej na Linuksie i WebGL. Kwalifikacja na Androidzie i wydajność na sprzęcie mobilnym pozostają otwarte.

## Dla Dotka

**Hook** „Najpierw przejeżdżasz po moście. Chwilę później jesteś pod nim, na tym samym torze.”

Kolejność ujęć **most z góry → ujęcie spod mostu → portal → wnętrze z wyjazdem**. Do pokazania poprawki użyj tej samej kamery z pary `pr119-leak-unmasked-v001` → `pr119-leak-masked-v001`. To kontrolowane porównanie maski w finalnej wersji. Do porównania oświetlenia tunelu użyj `pr119-bore-lamps-off-v001` → `pr119-bore-lamps-on-v001`. Wcześniejsze użycie w odcinku ma status `unknown`. Status publikacji tej historii to `draft`.

## Dostarczenie

W prywatnym folderze PR #119 jest 20 zweryfikowanych plików. Trzy identyczne kopie były już w folderze, a 17 dodano z zachowanych bajtów. Dwie końcowe klatki kontroli światła mają identyczny SHA-256 i wskazują jedno Drive file ID. Wszystkie identyfikatory, nazwy, folder, rozmiary, dostępność pobrania i sumy SHA-256 odczytano po zapisie. [Manifest](manifest.json)
