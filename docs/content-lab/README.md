# Nitro Wheelz — Content Lab / Dev Log / Dotek

**Kontrola jakości 2.2:** [CONTENT_QUALITY.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/CONTENT_QUALITY.md). Ocena źródła przed lektorem/montażem i całego eksportu przed publikacją. READY_FOR_EDIT nie zastępuje oceny jazdy. [Kierowca pokazowy — tylko backlog po QA](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/backlog/SHOWCASE_DRIVER_POST_QA.md).

Stan: 6 grudnia 2026. To katalog redakcyjny istniejącego repozytorium Nitro Wheelz, prowadzony na gałęzi `content-lab`. Filary: **Collect · Drift · Unlock · Create**. Planowanie po polsku; narracja filmów po angielsku.

**Dev Log** to codzienny pamiętnik dewelopera: świeży postęp, próby, testy Karlla, decyzje i poprawki. Odcinek może opowiadać o nadal otwartym problemie; gotowy materiał nie oznacza wydanej funkcji.

## Stały workflow dla kolejnych zadań

Kanoniczne [MEDIA_WORKFLOW.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md), [konfiguracja Drive](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/drive-config.json) i szablony znajdują się na `main`. Przy każdym rozpoczęciu lub wznowieniu zadania odczytaj aktualne wersje z `main`, nawet jeśli masz lokalną kopię. Zapisuj wersję i rzeczywisty commit przeczytanej instrukcji.

Workflow 2.1 wymaga od uruchomionego agenta planu materiałów na początku, zachowania istotnych etapów podczas pracy i przekazania paczki przy zakończeniu. **Kolejne zadania nie wymagają osobnego promptu contentowego.** Jednorazowy trigger opisany niżej służy zebraniu obecnych siedmiu zadań i przetestowaniu przepływu. Dokumenty nie uruchamiają samodzielnie uśpionego agenta.

Wszystkie pełne nowe media contentowe — obrazy, wideo, audio i mastery — trafiają na prywatny Drive w najwyższej dostępnej jakości źródła, bez ponownego kodowania tylko na potrzeby przesłania. Git przechowuje historie, manifesty, indeks i najwyżej trzy miniatury na historię do 300 KiB każda. Zasada nie obejmuje rzeczywistych assetów gry. Podglądy i proxy są osobnymi plikami; Dotek montuje z pobranych oryginałów.

Istniejące manifesty 2.0 pozostają obsługiwane. Zachowujemy archiwalne źródła i ich pochodzenie bez wymuszania migracji.

## Dwa wejścia dla Dotka

- [Indeks historii agentów](../content-events/index.json) — paczki, ich statusy i manifesty.
- [04_KARLL_TESTS — testy Karlla i Replay Studio](https://drive.google.com/drive/folders/1yEbtdhX9siVdLzMh4Eqo9z-Y331gxxJc) — Karll wrzuca oryginalny film, zdjęcie lub audio; nazwa i notatka są opcjonalne, manifest przygotowuje Dotek przy odbiorze.
- [Protokół odbioru materiałów Karlla](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/OWNER_CAPTURE_INBOX.md) — rejestracja, weryfikacja pochodzenia, powiązanie z historią i unikanie duplikatów.
- [Jednorazowy start Dotka](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/DOTEK_START_PROMPT.md) — zastosowanie zasad w istniejącym procesie.

Przy każdym uruchomieniu Dotek sprawdza oba wejścia, wszystkie wymagane strony listowania oraz zachowane materiały oczekujące. Sam kursor daty nie może pomijać starszej paczki, która później stanie się `READY_FOR_EDIT`. Data przesłania, data nagrania, rodzaj źródła i werdykt właściciela są osobnymi informacjami.

`main` przechowuje kanoniczne instrukcje; `content-lab` historie i rejestry. Jeden wyznaczony wykonawca w istniejącym procesie aktualizuje wspólny indeks. Agenci przekazują mu paczki albo zapisują je w unikalnych ścieżkach. Nie scalać całych gałęzi gry w celu przeniesienia dokumentów.

## Jednorazowy test na siedmiu zadaniach

[BACKFILL_INDEX.md](BACKFILL_INDEX.md) wskazuje dokładnie siedem zadań Task 01–07, PR #115–121, oraz ich istniejące foldery. [BACKFILL_TRIGGER.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/BACKFILL_TRIGGER.md) uruchamia zebranie materiałów z tych prac. Koordynacja: [#126](https://github.com/karllondor/Nitro-Wheelz-/issues/126).

PR #122 i #123 pozostają poza tym jednorazowym zestawem. Istniejące archiwalne materiały A86 nadal są dostępne Dotkowi.

## Biblioteka kreatywna

1. [STYLE_GUIDE.md](STYLE_GUIDE.md) — wygląd i rytm filmów.
2. [SOURCE_INDEX.md](SOURCE_INDEX.md) — archiwalne galerie i źródła.
3. [AGENT_CAPTURE_TASK.md](AGENT_CAPTURE_TASK.md) — stały obowiązek wykonawców.
4. [DOTEK_DAILY_BRIEF.md](DOTEK_DAILY_BRIEF.md) — brief Dev Log w istniejącym procesie.
5. [PROJECT_STORY.md](PROJECT_STORY.md) — historia twórcy.
6. [episodes/WEEKEND_V2.md](episodes/WEEKEND_V2.md) — scenariusz i shot list.
7. [AUDIT_2026-12-06.md](AUDIT_2026-12-06.md) — audyt pierwszego filmu.
8. [RENDERING_AND_SKILLS.md](RENDERING_AND_SKILLS.md) — renderowanie i skills.
9. [STORY](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/templates/STORY.md) i [manifest](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/templates/media-manifest.example.json) — aktualne szablony.

## Stan wcześniejszego pilota

Do Drive przesłano 6 archiwalnych obrazów A86/Wheel Factory i 1 diagnostyczny klip replaya. Nazwy, foldery, rozmiary i SHA-256 kopii odpowiadają źródłom. Dwie historie mają `READY_FOR_EDIT` do redakcyjnego wyboru archiwalnego tematu; nie są gotowymi Reelami. Brakuje nowych masterów 1080 × 1920, a historyczne użycie ujęć pozostaje nieznane. Replay ma 390 × 844, 12 s, 30 fps i nie zawiera audio.

Zachowujemy istniejący harmonogram i publisher Dotka. Dostarczenie tych plików nie potwierdza wykonania nowego odcinka, uruchomienia kolektora ani publikacji. Gotowość materiału, status funkcji, test właściciela i status publikacji są osobnymi polami.


