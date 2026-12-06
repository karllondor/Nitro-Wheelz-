# Nocne światła, po których widać hamowanie

- Story ID / revision: `2026-12-06-pr-117-vehicle-lighting` / `v001`
- Seria: Dev Log
- Producent: agent Codex. Dokładny model wykonawczy nie został ujawniony.
- CONTENT_PLAN: zebrać zachowane kadry porównawcze, oddzielić próby oświetlenia od diagnostyki i zachować czyste ujęcie zmiany stanu na aktualnym kodzie.
- Workflow: 2.1 / `3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`. [Instrukcja](https://github.com/karllondor/Nitro-Wheelz-/blob/3582a3e3307eaa48db19a7dd3d1ab9b8fb166835/docs/content-lab/MEDIA_WORKFLOW.md)
- Zadanie: Task 04. [Issue #46](https://github.com/karllondor/Nitro-Wheelz-/issues/46) · [Otwarty szkic PR #117](https://github.com/karllondor/Nitro-Wheelz-/pull/117)
- Zmiana gry: 5 grudnia 2026. Zebranie paczki i nowe nagranie: 6 grudnia 2026. Zapis godzin w UTC.
- Filar: Drift
- Stan funkcji: implemented na `3fcfebdee91d026b4f6aa282ccd691700e72df4a`.
- Test właściciela: notes. Uwagi Karlla dotyczyły dwóch plam STOP, wyraźnej czerwieni z góry oraz jaśniejszych pozycyjnych i halo. Końcowy test właściciela pozostaje pending.
- Manifest: [manifest.json](manifest.json)
- Folder: [PR #117 na prywatnym Drive](https://drive.google.com/drive/folders/1zA1Q3oafa4P8h09cbhlqHX_rirI9zAZ2)
- Zastępuje manifest: pierwsza wersja.

## Cel

Dać kierowcy czytelniejszy pas oświetlonej drogi i sprawić, by w nocnym ujęciu było widać moment hamowania.

## Przebieg

Skróty ujęć w tabeli rozwijają się w manifeście do `nw117-<skrót>-v001`.

| Etap | Co wyszło i jaka decyzja zapadła | Ujęcia |
|---|---|---|
| Before | Punkt odniesienia to reflektory 54 m / 18,5° i dawny, centralny rozlew STOP. Zachowane kadry są historycznymi porównaniami parametrów w tym samym stanowisku renderującym. | `stock-headlights`, `center-stop` |
| Pierwszy test Linuksa | Observer odczytał jeden zamrożony kadr cztery razy. Na tym samym pliku wykonywalnym observer, który poczekał na prezentację i potwierdził odpuszczenie wejścia, wykazał zmianę obu klastrów. | `linux-stale-frame`, `linux-original-exe-handbrake` |
| Próba reflektorów | Nominalny zasięg wzrósł do 64,8 m. Przy 22° dwa pola światła są lepiej rozróżnialne w pobliżu auta. 25° mocniej wypełnia odstęp. Wybrano 22° i wydłużono jasny pas w odpowiedzi na nocną referencję Karlla. | `testandori-before-22`, `testandori-brighter-22`, `testandori-brighter-25` |
| Feedback o czerwieni | Karll poprosił o plamę pod każdą lampą. Dwa osobne stożki dały czytelny podział z bliska. W szerokim kadrze czerwone plamy nadal ginęły, więc rozlew nocny poszerzono i obniżono. | `split-stop`, `weak-rear-positions-overhead`, `wider-rear-positions-overhead` |
| Próba rozlewu dziennego | Zbyt silny rozlew przesunął obszar pomiaru z kloszy na drogę. Jasne presety dostały krótszy rozlew. | `linux-day-spill-interference` |
| Ostatni feedback i wynik | Nocne pozycyjne przejęły jasność wcześniejszego STOP. Hamowanie wzmacnia oba klosze i dodaje miękką poświatę przy każdej lampie. Na tych samych punktach Testandori czerwony sygnał asfaltu rośnie z 71,8 / 76,6 na pozycyjnych do 92,7 / 99,0 na STOP. | `old-stop-side`, `positions-side`, `stop-halo`, `brake-sequence-edit` |

[Oryginalne niepowodzenie testu](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47529954282/job/145704681189) · [Handoff techniczny](https://github.com/karllondor/Nitro-Wheelz-/blob/3fcfebdee91d026b4f6aa282ccd691700e72df4a/docs/dev/handoffs/v0167-task04b-vehicle-lighting-correction.md)

## Pochodzenie i dowody

Zdjęcia to pełne klatki PNG z Godot 4.7.2, GL Compatibility, Linux / Mesa llvmpipe. Porównania boczne i górne wykorzystują białą Ładę na Testandori nocą. Mniejszy archiwalny materiał z Parku ma 960×540. Próby polegające na przestawieniu parametrów są oznaczone w manifeście jako stan kalibracyjny. Porównawcza plansza JPG ma osobne powiązania do trzech pełnych klatek.

Nowy materiał to studyjny render działania lamp z nieruchomej, tylnej kamery. Wejście hamulca zmienia stan auta na dokładnym HEAD. Oryginalny zapis obejmuje całe ujęcie. Osobny klip do montażu ma 8 s w 1080×1920 / 30 FPS i zawiera pozycje → STOP → pozycje.

Eksport Linuksa na końcowej rewizji przeszedł akceptację obu klastrów. Build Androida przeszedł w CI. Wersja robocza nie ma wyniku pomiaru na telefonie ani potwierdzenia wydania. [Linux](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47578303338/job/145856677200) · [Android](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47578303374/job/145856677666)

## Dla Dotka

- Hook: „Czy po samym świetle za autem widać, że kierowca hamuje?”
- Kolejność: `center-stop` → `split-stop` → `weak-rear-positions-overhead` → `stop-halo` → `brake-sequence-edit`.
- Dobierz `old-stop-side` i `positions-side` jako cięcie w tej samej kamerze. `stop-halo` dodaje trzeci stan z czytelną poświatą.
- Przy materiale o błędzie pokaż `linux-stale-frame` oraz `linux-original-exe-handbrake`. Napis powinien dotyczyć zamrożonego obrazu i późniejszego odczytu tego samego builda.
- Oznaczone `missing`: historyczne nagranie w ruchu sprzed zmian, materiał z telefonu oraz oryginalne audio z tamtej sesji. Źródłowe nagranie montażowe jest celowo ciche.
- Historia użycia: unknown. Odcinek, post i publikacja oczekują na decyzję redakcyjną Dotka.

## Dostarczenie

`READY_FOR_EDIT`. Sprawdzono nazwę, folder, rozmiar, dostęp przez skonfigurowane konto i SHA-256 każdej zapisanej kopii. W folderze jest 20 plików z tej paczki. Oryginały zachowano w natywnej jakości. MP4 jest osobną pochodną, a podpisana plansza korzysta z wcześniejszego file ID o tym samym SHA-256. [Folder źródeł](https://drive.google.com/drive/folders/1zA1Q3oafa4P8h09cbhlqHX_rirI9zAZ2) · [Klip 8 s](https://drive.google.com/file/d/1vUQRu1zsmv_iZT8DoE0LO52wMIWZCuH9/view?usp=drivesdk)
