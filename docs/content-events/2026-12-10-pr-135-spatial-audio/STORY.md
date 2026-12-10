# SPATIAL AUDIO 3.0: silnik z przodu, wydech z tyłu, kamera słucha

- PR #135 (baza) · gałąź `claude/awesome-dirac-159ola` · kod `9741bbdc4303dfdc9d941123b528e86b6923c80a` · Dev Log 2.2 · 2026-12-10
- CONTENT_STATUS **READY_FOR_EDIT** · SOURCE_QUALITY **REVIEW_REQUIRED**
- [Manifest](manifest.json) · [FLAC i pomiary na Drive](https://drive.google.com/drive/folders/1SSdLNkh3yi6WXZS-mwkVP9GbHBDvEg90) · [Handoff](../../dev/handoffs/issue-135-spatial-audio.md)

Do tej pory cały silnik grał z jednego miejsca, stereo, tak samo z każdej kamery. Teraz ten sam jeden syntezator oddaje pięć warstw. Każda gra z miejsca w aucie, z danych auta albo z gniazda modelu: mechanika z komory silnika, wydech z końcówki, dolot lub turbo z jego miejsca, opony z osi, a uderzenie z boku, którym auto dotyka bandy. Słuchaczem jest kamera w wyścigu i w Replay Studio. Z tyłu wydech jest o 4–5 LU głośniejszy niż z przodu, z boku źródła rozkładają się w panoramie, z daleka auto cichnie o około 9 dB. Cięcie kamery nie restartuje silnika i nie zmienia wysokości dźwięku. LEGACY MIX zostaje do porównania A/B.

Dla Dotka: `spatial_a86_kaiju_OPUS_HYBRID.flac` według `LISTENING_MAP.md`. Najpierw 2,5 s LEGACY, potem CHASE, FRONT, REAR, LEFT i RIGHT. Na koniec od 44 s drift: najpierw kamera przy torze, potem za autem. Start na żywo: `start_*_OPUS_HYBRID.flac`. To rendery Godot Movie Maker z prawdziwego miksu sceny wyścigu, bez normalizacji, a nie nagrania z telefonu. Odsłuch redakcyjny, ocena Ownera i test na telefonie pozostają otwarte.
