# Cztery koleiny na asfalcie Drift Parku

Dev Log · #139 · v001 · 7 grudnia 2026 UTC · Sol / Codex · Drift. Status materiałów **READY_FOR_EDIT**. Funkcja jest grywalnym eksperymentem. Karll nie przekazał oceny z telefonu. [Zadanie](https://github.com/karllondor/Nitro-Wheelz-/issues/139) · [PR demonstratora](https://github.com/karllondor/Nitro-Wheelz-/pull/143)

**CONTENT_PLAN** zakładał pokazanie bazowego placu, świeżego śniegu i tego samego miejsca po przejeździe czerwonej Łady. W pierwszym ujęciu źródłowy park ma ciemny asfalt. Na kwadratowym polu testowym każda opona ścina osobny pas śniegu. Podczas uślizgu jego część trafia na boki toru jazdy.

| Etap | Ujęcie dla montażu | Pochodzenie |
|---|---|---|
| Start | 01 pokazuje oryginalny Drift Park przed pracą nad warstwą. | QA `634836d`, scena gry |
| Próba | Trzy oryginały z prefiksem `attempt` pokazują działającą deformację i prześwietlony śnieg. Na jasnej powierzchni ginęły drobne nierówności. | `8d9832a`, Voxel Tools 1.7 |
| Poprawka | 02 i 03 mają identyczną kamerę. Po zmianie materiału i światła widać powierzchnię świeżego śniegu, potem koleiny. 04 pokazuje wałki z bliska. | `b245614`, powtarzalna trajektoria czterech piast |
| Jazda | 05 to klatka z fizycznego modelu jazdy. 06 zawiera cały sześciosekundowy przejazd z gazem, skrętem i ręcznym. 07 to podgląd tego samego ujęcia. | `b245614`, wejście sterujące odtworzone w silniku |

Para 02/03 nadaje się na cięcie przed–po. Do montażu jazdy służy oryginał 06, 1280 × 720 przy 30 kl./s czasu symulacji. Ścieżka PCM jest cicha. Kadry PNG mają 1080 × 1080. Wszystkie ujęcia pochodzą z Godota w trybie GL Compatibility na Linuksie z llvmpipe. Dziesięć plików na prywatnym Drive ma potwierdzone rozmiary i SHA-256. [Manifest](manifest.json) · [Oryginały i podgląd](https://drive.google.com/drive/folders/1zl69KIfpHvaFE-x3fgICJrg3UU0ijhjS)

**WORKFLOW_REF** `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, Dev Log 2.1. **BRAKI** obejmują nagranie i ocenę na docelowym telefonie. [Instrukcja kanoniczna](https://github.com/karllondor/Nitro-Wheelz-/blob/3582a3e3307eaa48db19a7dd3d1ab9b8fb166835/docs/content-lab/MEDIA_WORKFLOW.md)
