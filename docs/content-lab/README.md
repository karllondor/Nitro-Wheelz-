# Nitro Wheelz Content Lab — stałe instrukcje

**Kontrola jakości 2.2:** [CONTENT_QUALITY.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/CONTENT_QUALITY.md). Ocena źródła przed lektorem/montażem i całego eksportu przed publikacją. READY_FOR_EDIT nie zastępuje oceny jazdy. [Kierowca pokazowy — tylko backlog po QA](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/backlog/SHOWCASE_DRIVER_POST_QA.md).

Kanoniczny standard zapisu materiałów jest w [MEDIA_WORKFLOW.md](MEDIA_WORKFLOW.md).
Konfiguracja rzeczywistego magazynu: [drive-config.json](drive-config.json).
Wykonawca oddaje [STORY.md](templates/STORY.md) oraz [manifest](templates/media-manifest.example.json).

Pełne zdjęcia, filmy, audio i mastery contentowe trafiają na [Google Drive](https://drive.google.com/drive/folders/16kjqT6myF2dVagWOTrdq536Ry8WX8e4R).
Git przechowuje krótką historię zmian, manifesty i opcjonalne małe podglądy.
Kod oraz rzeczywiste assety potrzebne grze nadal podlegają dotychczasowemu workflow.

## Gdzie Dotek czyta materiały

- Instrukcje obowiązujące wykonawców: ta ścieżka na `main`.
- [Biblioteka redakcyjna i styl](https://github.com/karllondor/Nitro-Wheelz-/tree/content-lab/docs/content-lab): gałąź `content-lab`.
- [Historie i manifesty](https://github.com/karllondor/Nitro-Wheelz-/tree/content-lab/docs/content-events): gałąź `content-lab`, osobne paczki zadań.
- [Pierwsza partia i statusy ACK](https://github.com/karllondor/Nitro-Wheelz-/issues/126).
- [Control Room](https://github.com/karllondor/Nitro-Wheelz-/issues/26) pozostaje wspólnym punktem koordynacji.

Collector aktualizuje wspólny indeks. Wykonawcy przekazują osobne paczki i nie nadpisują historii innych zadań.
Nie scalać gałęzi gry, aby przenieść te dokumenty. Aktywny worker może odczytać instrukcje z `main`, pozostając na swojej gałęzi.
Sam zapis instrukcji lub komentarz nie uruchamia agenta, kolektora, renderera ani nowego harmonogramu.

