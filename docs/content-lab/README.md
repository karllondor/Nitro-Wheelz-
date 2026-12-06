# Nitro Wheelz — Content Lab / Dotek

Stan: 6 grudnia 2026. To katalog redakcyjny istniejącego repozytorium Nitro Wheelz, prowadzony na gałęzi `content-lab`. Filary: **Collect · Drift · Unlock · Create**. Planowanie po polsku; narracja filmów po angielsku.

## Wejście dla agentów i Dotka

Kanoniczne [MEDIA_WORKFLOW.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md), [konfiguracja Drive](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/drive-config.json) i szablony znajdują się na `main`. Kopie w tym katalogu ułatwiają odczyt; źródło wersji 2.0: `e52e5970cdfa7dc679809e9a5995a2026113da75`. Pełne nowe media contentowe trafiają do Drive; Git przechowuje historie, manifesty i najwyżej trzy miniatury na historię do 300 KiB każda. Zasada nie obejmuje rzeczywistych assetów gry.

- [Indeks historii](../content-events/index.json) — dwa zweryfikowane pakiety pilota do wyboru tematu.
- [Backfill i zlecenia](BACKFILL_INDEX.md) — dziewięć folderów PR oraz [zadanie #126](https://github.com/karllondor/Nitro-Wheelz-/issues/126).
- [STORY](templates/STORY.md) i [manifest v2](templates/media-manifest.example.json).

`main` przechowuje kanoniczne instrukcje; `content-lab` historie i rejestry. Jeden kolektor aktualizuje wspólny indeks. Agenci oddają mu paczki albo zapisują je w unikalnych ścieżkach. Nie scalać całych gałęzi gry w celu przeniesienia dokumentów.

## Biblioteka kreatywna

1. [STYLE_GUIDE.md](STYLE_GUIDE.md) — wygląd i rytm filmów.
2. [SOURCE_INDEX.md](SOURCE_INDEX.md) — archiwalne galerie i źródła.
3. [AGENT_CAPTURE_TASK.md](AGENT_CAPTURE_TASK.md) — instrukcja dla wykonawców.
4. [DOTEK_DAILY_BRIEF.md](DOTEK_DAILY_BRIEF.md) — brief Dotka w istniejącym zadaniu.
5. [PROJECT_STORY.md](PROJECT_STORY.md) — historia twórcy.
6. [episodes/WEEKEND_V2.md](episodes/WEEKEND_V2.md) — scenariusz i shot list.
7. [AUDIT_2026-12-06.md](AUDIT_2026-12-06.md) — audyt pierwszego filmu.
8. [RENDERING_AND_SKILLS.md](RENDERING_AND_SKILLS.md) — renderowanie i skills.

## Stan pilota

Do Drive przesłano 6 archiwalnych obrazów A86/Wheel Factory i 1 diagnostyczny klip replaya. Nazwy, foldery, rozmiary i SHA-256 kopii odpowiadają źródłom. Dwie historie mają `READY_FOR_EDIT` do redakcyjnego wyboru archiwalnego tematu; nie są gotowymi Reelami. Brakuje nowych masterów 1080 × 1920, a historyczne użycie ujęć pozostaje nieznane. Replay ma 390 × 844, 12 s, 30 fps i nie zawiera audio.

Zachowujemy istniejący harmonogram i publisher Dotka. Dostarczenie tych plików nie potwierdza wykonania nowego odcinka, uruchomienia kolektora ani publikacji. Gotowość materiału, status funkcji, test właściciela i status publikacji są osobnymi polami.
