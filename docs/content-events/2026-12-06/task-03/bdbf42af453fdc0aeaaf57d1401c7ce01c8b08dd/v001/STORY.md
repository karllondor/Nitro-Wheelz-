# UI Nitro Wheelz · od pierwszej próby do czytelnego ekranu wyników

- Story ID / revision · `2026-12-06-task-03-pr-121-ui` / `v001`
- Seria / filar / producent · Dev Log / Create / agent
- CONTENT_PLAN · Zebrać pełne klatki tego samego menu, Node Editora i wyników przed zmianą, po pierwszej próbie i po poprawkach. Zestawić przede wszystkim widoki 360 × 800, dołączyć klatki desktopowe i krótki dowód działania edytora. Folder PR #121 odczytano przez istniejące połączenie Karllondor.
- Workflow · 2.1 / `3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`. [Instrukcja użyta do paczki](https://github.com/karllondor/Nitro-Wheelz-/blob/3582a3e3307eaa48db19a7dd3d1ab9b8fb166835/docs/content-lab/MEDIA_WORKFLOW.md)
- Task 03 / PR #121 · zweryfikowany head `bdbf42af453fdc0aeaaf57d1401c7ce01c8b08dd`, build projektu 0.1.66. [Zadanie #111](https://github.com/karllondor/Nitro-Wheelz-/issues/111) · [Draft PR #121](https://github.com/karllondor/Nitro-Wheelz-/pull/121)
- Data zmiany · 5 grudnia 2026. Backfill i nowe nagranie · 6 grudnia 2026. Strefa · Europe/London.
- Stan funkcji · `implemented` w otwartym draft PR. Test właściciela · `notes`, feedback wizualny w rozmowie. Fizyczny test Androida · `missing`.
- Materiały · **READY_FOR_EDIT**. Manifest `v001` powstał na gałęzi `content-lab`. [Manifest](manifest.json) · [Skonfigurowany folder PR #121](https://drive.google.com/drive/folders/1m3kbDANjq05LxJee7erq1nrIAjh41iar)

## Cel

Gracz widzi profil i progres już na Home, dostaje więcej miejsca na trasę w edytorze i odczytuje wynik bez zasłaniania samochodu.

## Przebieg

| Etap | Co zobaczył gracz | Feedback i decyzja | Asset ID w manifeście |
| --- | --- | --- | --- |
| BEFORE, 5 grudnia | Profil miał pochylone tło. Node Editor miał szerokie przyciski BACK i HELP. W wynikach NEW BEST! wchodziło w kompozycję banera z samochodem. | Punktem wyjścia był QA v0.1.66 w commicie `7eeff8d`. | `before__home-360x800`, `before__node-360x800`, `before__results-best-360x800` |
| ATTEMPT, 5 grudnia | W pierwszej próbie Home dostał dwa okrągłe skróty, edytor okrągłe Back/Help, a YOUR BEST SCORE trafiło na górę banera. Próba przeniosła też metadane i zwiększyła samochód w kadrze. Nazwa gracza i gwiazdki na Home znalazły się w podpowiedzi. | Właściciel porównał oba ekrany i poprosił o przywrócenie dawnego układu wyników z komunikatem centralnie nad całością. [Pierwsza implementacja](https://github.com/karllondor/Nitro-Wheelz-/commit/3bab3315d52a0fe8c45470568efb80844ee9d9e5) | `attempt__home-360x800`, `attempt__node-360x800`, `attempt__results-best-360x800` oraz archiwalna plansza recenzji |
| AFTER, 5 grudnia | Wróciła kompozycja banera, punktów, okrążeń i przycisku RESTART. Komunikat jest nad całym panelem. W 03B przy avatarze znów widać nazwę i gwiazdki. Developer ma mały zaokrąglony kwadrat z ikoną kodu. Back i Help w edytorze są wizualnie o 17% mniejsze i 3 piksele referencyjne wyżej. | Zachowano pełne pola dotyku. Test zmiany rozdzielczości ujawnił, że Node Editor potrafił zatrzymać wcześniejszą skalę, więc podłączono odświeżanie do zmiany rozmiaru viewportu. [Poprawka wyników](https://github.com/karllondor/Nitro-Wheelz-/commit/c150912e3c43a9e22d55ba452f84623b057e5493) · [Handoff 03B i testy](https://github.com/karllondor/Nitro-Wheelz-/blob/bdbf42af453fdc0aeaaf57d1401c7ce01c8b08dd/docs/dev/handoffs/v0167-task03b-owner-corrections.md) | `after__results-best-360x800`, `after__home-360x800`, `after__node-360x800` |
| PROOF, 5–6 grudnia | Klatka z WATCH REPLAY pokazuje osobny przycisk przy wstrzykniętym callbacku testowym. Nowe nagranie offline pokazuje przeciągnięcie rzeczywistego węzła i cofnięcie edycji. Sprawdzono zmianę i odtworzenie współrzędnych. | Pierwszy zapis Movie Maker użył kadru 1280 × 720 i obciął nagłówek. Pełny oryginał jest zachowany jako diagnostyka, a ujęcie montażowe pochodzi z ponownego zapisu w natywnym 1080 × 1920. [Kod testów Results i edytora](https://github.com/karllondor/Nitro-Wheelz-/blob/bdbf42af453fdc0aeaaf57d1401c7ce01c8b08dd/game/tests/results_screen_test.gd) | `proof__results-replay-hook-360x800`, `proof__node-drag-undo-1080x1920`, `proof__node-drag-undo-edit-1080x1920` |

W tabeli podano środkową część identyfikatora. Pełne, stabilne ID zaczynają się od `nw-pr121-ui__` i kończą na `__v001`.

## Pochodzenie i wynik

Materiały pokazują natywne rendery UI Godot 4.7.2 GL Compatibility na Linux X11/Mesa llvmpipe. Klatki 360 × 800 mają symulowane odstępy Androida. W wynikach pokazano ten sam przykładowy przejazd Ojcowa niebieskim RYU-32. Node Editor używa domyślnego toru. Home w wersji 03B korzysta z kontrolnego zapisu z trzema gwiazdkami. To przykład wyświetlania postępu. Daty dawnych klatek pochodzą ze znaczników zapisu zachowanych plików.

Zachowane bajty klatek 03B i dawnej planszy zestawiono z plikami w Git. Manifest oddziela commit archiwum od kodu widocznego w każdym kadrze. Nowe nagranie odtworzono z czystego SHA PR w izolowanym worktree z lokalnym ustawieniem rozdzielczości nagrywania. Osobny MP4 obejmuje 0,40–6,00 s z pełnego AVI, zachowuje wymiary i pomija wyciszoną ścieżkę audio.

Materiał potwierdza układ UI, oddzielny callback WATCH REPLAY i działanie przeciągnięcia oraz Undo w nagraniu offline. Stan fizycznego Androida, podpięcie odtwarzania w zintegrowanym buildzie i publikacja pozostają oddzielnymi sprawami. Livery/Tuning pozostaje w osobnej propozycji pod zgłoszeniem #109 i nie wchodzi do tej historii.

## Dla Dotka

**Hook do rozważenia** · „Najlepszy wynik na samej górze. Samochód i stary układ wróciły na swoje miejsca.”

1. Zestaw pionowy BEFORE → ATTEMPT → AFTER wyników. To samo auto, tor, ustawienie kolumny i liczba punktów. Pierwsza próba pokazuje dodatkowy przycisk z testowym callbackiem.
2. Pokaż Home z nazwą i trzema gwiazdkami obok avatara. Wykorzystaj krótki ruch kadru przez obszar górnych skrótów albo pełny kadr w proporcjach źródła.
3. Zakończ na `proof__node-drag-undo-edit-1080x1920`. Film pokazuje chwilę pracy w edytorze z mniejszymi ikonami Back i Help. Pełny AVI pozostaje materiałem źródłowym.

Dawna plansza z etykietami Before/After jest referencją do decyzji właściciela. Do montażu są dostępne jej pełne kadry źródłowe. Historia jest gotowa do przygotowania odcinka. Wcześniejsze użycie materiałów jest nieznane, a `episode_id` i `post_id` są puste.

## Braki

`missing` · historyczny film i osobne audio z 5 grudnia, wcześniejsze nagranie błędu zmiany rozdzielczości, test na fizycznym Androidzie oraz dowód odtworzenia replayu ze zintegrowanego builda. Zachowano najwyższą dostępną natywną jakość klatek archiwalnych. Pionowe zdjęcia 360 × 800 nie były powiększane.

Oryginały i pochodna do montażu znajdują się w prywatnym folderze PR #121. Stan uploadu, rozmiary, file ID i weryfikacja bajtów są zapisane per asset w manifeście. [Manifest](manifest.json)
