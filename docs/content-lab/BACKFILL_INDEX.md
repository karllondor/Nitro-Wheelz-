# Jednorazowy backfill — test workflow Dev Log

Stan: 6 grudnia 2026. Koordynacja: [issue #126](https://github.com/karllondor/Nitro-Wheelz-/issues/126). Instrukcja: [kanoniczny workflow 2.1 na main](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md). [BACKFILL_TRIGGER.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/BACKFILL_TRIGGER.md) służy **jednorazowemu zebraniu materiałów z siedmiu obecnych zadań i przetestowaniu przepływu do Dotka**.

Przy kolejnych zadaniach uruchomiony agent planuje, zachowuje i dostarcza materiały w ramach zwykłej pracy zgodnie z `AGENTS.md`, `CLAUDE.md` i szablonami. Osobny prompt contentowy nie jest wymagany. Zapis instrukcji nie uruchamia uśpionej sesji.

## Siedem zadań do jednorazowego zebrania

| Zadanie / PR | Temat i istniejący folder Drive | Stan materiału w poprzednim pilocie |
|---|---|---|
| Task 01 · [#116](https://github.com/karllondor/Nitro-Wheelz-/pull/116) | [Skies](https://drive.google.com/drive/folders/1OQSNTydNdzUdH-AlPavtdL9NBHuVI-i-) | brak nowych mediów w poprzednim pilocie |
| Task 02 · [#118](https://github.com/karllondor/Nitro-Wheelz-/pull/118) | [Replay Studio](https://drive.google.com/drive/folders/1d29zc3_jUj3g4JjDO0VQOD2y7SGFHQCS) | 1 archiwalny MP4 diagnostyczny |
| Task 03 · [#121](https://github.com/karllondor/Nitro-Wheelz-/pull/121) | [UI Polish](https://drive.google.com/drive/folders/1m3kbDANjq05LxJee7erq1nrIAjh41iar) | brak nowych mediów w poprzednim pilocie |
| Task 04 · [#117](https://github.com/karllondor/Nitro-Wheelz-/pull/117) | [Vehicle Lighting](https://drive.google.com/drive/folders/1zA1Q3oafa4P8h09cbhlqHX_rirI9zAZ2) | brak nowych mediów w poprzednim pilocie |
| Task 05 · [#115](https://github.com/karllondor/Nitro-Wheelz-/pull/115) | [Terrain3D](https://drive.google.com/drive/folders/19xwOV7UzEwL0ls3dIntvPiiQFsAbxtRF) | brak nowych mediów w poprzednim pilocie |
| Task 06 · [#119](https://github.com/karllondor/Nitro-Wheelz-/pull/119) | [Multilevel Tracks](https://drive.google.com/drive/folders/1O_9dyCYgr47bYrvWmGRb7ugOzeGx4lTq) | brak nowych mediów w poprzednim pilocie |
| Task 07 · [#120](https://github.com/karllondor/Nitro-Wheelz-/pull/120) | [Touge Markings](https://drive.google.com/drive/folders/16qcSCs2tuIZsj0g8IftHsaEn10GHh-uk) | brak nowych mediów w poprzednim pilocie |

Ta lista wyznacza zakres zebrania materiałów. Nie oznacza, że wszystkie funkcje są scalone, zaakceptowane na telefonie albo opublikowane. Bieżący stan każdego PR i rzeczywiste dowody trzeba odczytać przed narracją.

Wykonawca zachowuje before / meaningful attempt or feedback / after wraz z opisem. Wszystkie pełne zdjęcia, filmy i audio trafiają na istniejący prywatny Drive w oryginalnej jakości; w Git pozostają `STORY.md`, manifest i ewentualne małe podglądy. Brak dostępu do uploadu oznacza `WAITING_FOR_UPLOADER` z zachowaną paczką i rzeczywistą drogą odbioru.

Brak historii oznaczaj `missing`; nie odtwarzaj fikcyjnego błędu. Nowy render znanego historycznego stanu oznacz `reconstructed_render` i wykonaj w izolowanym worktree. Nie wznawiaj wygasłego zadania gry ani bieżącej integracji audio tylko dla contentu.

## Wcześniejszy pilot i pozostałe źródła

Wcześniejszy pilot dostarczył **6 archiwalnych obrazów A86/Wheel Factory oraz 1 klip diagnostyczny replaya**. Oba [pakiety metadanych](../content-events/index.json) mają `READY_FOR_EDIT` do wyboru tematu; nie potwierdzają nowego mastera, testu telefonu ani publikacji. Klip replaya: 390 × 844, 12 s, 30 fps, bez audio.

| PR poza jednorazowym zestawem siedmiu | Istniejący folder | Zachowany kontekst |
|---|---|---|
| [#122 — A86/Wheel Factory](https://github.com/karllondor/Nitro-Wheelz-/pull/122) | [Folder](https://drive.google.com/drive/folders/1gD1l8mxl4bKLc7p3GPpKQjT0n14KgTA5) | 6 obrazów wcześniejszego pilota pozostaje dostępnych Dotkowi |
| [#123 — Engine Synth](https://github.com/karllondor/Nitro-Wheelz-/pull/123) | [Folder](https://drive.google.com/drive/folders/1B9l97g2fHCi6BgalIs_WVAOPLEbBdVZ4) | dalsze materiały według stałego workflow; bieżący stan dźwięku wymaga odczytu PR i feedbacku |

Archiwum i historyczne manifesty 2.0 pozostają na miejscu. Ten test nie wymaga ich migracji.

## Materiały Karlla

Niezależnie od paczek agentów Dotek przy każdym uruchomieniu odbiera nowe lub zmienione pliki z [04_KARLL_TESTS](https://drive.google.com/drive/folders/1yEbtdhX9siVdLzMh4Eqo9z-Y331gxxJc). Karll może wrzucić samo nagranie testu lub Replay Studio; manifest tworzy Dotek zgodnie z [OWNER_CAPTURE_INBOX.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/OWNER_CAPTURE_INBOX.md).

## Dowód wykonania przepływu

Komentarz z zadaniem, potwierdzenie odbioru, uruchomienie agenta, otrzymanie paczki i wykorzystanie przez Dotka są osobnymi zdarzeniami. Sam komentarz nie uruchamia wykonawcy. [Rejestr zleceń z 6 grudnia](dispatches/2026-12-06.json) dokumentuje wcześniejszy dispatch obejmujący dziewięć PR-ów; nie zmienia obecnego zakresu siedmiu ani nie stanowi potwierdzenia odbioru.

Test jest rozliczony, gdy dla każdego z siedmiu zadań istnieje dostępna paczka albo jawna lista braków, a Dotek potwierdzi odczyt rzeczywistych źródeł przez istniejący proces. Aktualizacja instrukcji sama nie jest wynikiem tego testu.

