# KAIJU · Utrzymać ciasny donut

**Dev Log · Drift** · `kaiju-handling` v001 · agent · 2026-12-08 UTC

**CONTENT_PLAN** Porównać dwa przejazdy KAIJU przy tych samych wejściach na płaskim asfalcie. Pokazać, jak dodanie gazu wpływa na ślad samochodu i czy kolejne obroty zamykają się wokół tego samego punktu. [Audyt i Owner QA](../../../../../dev/handoffs/kaiju-handling-audit.md)

- BEFORE · KAIJU rozpędzał się w ciasnym manewrze. W ARCADE_PLUS promień ustalonego łuku w pomiarze wynosił około 200 m. W REAL_POWER_TEST nadwozie obracało się wielokrotnie, lecz środek przejazdu wędrował.
- Próba pośrednia · Sam limit napędu podczas poślizgu poprawił slow drift w arcade. W trybie diagnostycznym nadal występował cykl nadrotacji i zwalniania, więc doszły częściowe odzyskanie tylnej przyczepności po ręcznym i tłumienie przy większych kątach.
- AFTER · ARCADE_PLUS zrobił 3,59 pętli w każdą stronę w 18 s pomiaru, z promieniem około 4,5 m. 650 PS i 780 Nm oraz pomiar przyspieszenia na prostej pozostały takie same.

**Materiał dla montażu**

`kaiju-telemetry-compare-v001` jest oryginalnym wykresem trajektorii z automatycznej symulacji Godot. Na górze widać A/B przy trzymanym GAS + DRIFT + skręcie. W środku widać kąt i prędkość po zwiększeniu gazu. Na dole widać przecięcie śladów ósemki AFTER. [Oryginał na Drive](https://drive.google.com/file/d/1RriDamersZ0LslHj--DoSSkS--rCgfWv/view?usp=drivesdk)

**READY_FOR_EDIT** dla porównania telemetrycznego. Workflow 2.1, `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`. Kadr z fizycznego Androida oraz ocena właściciela oczekują. Etap funkcji LAB, status publikacji draft. [Manifest](manifest.json)
