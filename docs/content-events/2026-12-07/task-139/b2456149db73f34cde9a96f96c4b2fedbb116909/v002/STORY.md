# Cztery koleiny na asfalcie Drift Parku

Dev Log · #139 · v002 · 7 grudnia 2026 UTC · Sol / Codex · Drift. Status materiałów **READY_FOR_EDIT**. Funkcja jest grywalnym eksperymentem. Karll nie przekazał oceny z telefonu. [Zadanie](https://github.com/karllondor/Nitro-Wheelz-/issues/139) · [PR demonstratora](https://github.com/karllondor/Nitro-Wheelz-/pull/143)

**CONTENT_PLAN** zakładał pokazanie bazowego placu, świeżego śniegu i tego samego miejsca po przejeździe czerwonej Łady. W pierwszym ujęciu źródłowy park ma ciemny asfalt. Na kwadratowym polu testowym każda opona ścina osobny pas śniegu. Podczas uślizgu jego część trafia na boki toru jazdy.

| Etap | Ujęcie dla montażu | Pochodzenie |
|---|---|---|
| Start | 01 pokazuje oryginalny Drift Park przed pracą nad warstwą. | QA `634836d`, scena gry |
| Próba | Trzy oryginały z prefiksem `attempt` pokazują działającą deformację i prześwietlony śnieg. Na jasnej powierzchni ginęły drobne nierówności. | `8d9832a`, Voxel Tools 1.7 |
| Poprawka | 02 i 03 mają identyczną kamerę. Po zmianie materiału i światła widać powierzchnię świeżego śniegu, potem koleiny. 04 pokazuje wałki z bliska. | `b245614`, powtarzalna trajektoria czterech piast |
| Jazda | 05 to klatka z fizycznego modelu jazdy. 06 zawiera cały sześciosekundowy przejazd z gazem, skrętem i ręcznym. 07 to podgląd tego samego ujęcia. | `b245614`, wejście sterujące odtworzone w silniku |

Para 02/03 nadaje się na cięcie przed–po. Do montażu jazdy służy oryginał 06, 1280 × 720 przy 30 kl./s czasu symulacji. Ścieżka PCM jest cicha. Kwadratowe kadry PNG mają 1080 × 1080. Wszystkie ujęcia pochodzą z Godota w trybie GL Compatibility na Linuksie z llvmpipe. Piętnaście plików na prywatnym Drive ma potwierdzone rozmiary i SHA-256. [Manifest](manifest.json) · [Oryginały i podgląd](https://drive.google.com/drive/folders/1zl69KIfpHvaFE-x3fgICJrg3UU0ijhjS)

Dla montażu pionowego plik 08 zawiera pełne sześć sekund w natywnym 1080 × 1920 i 30 kl./s symulacji. Godot wyrenderował ten sam przejazd ponownie z pionowym viewportem. Plik 09 to podgląd H.264, a 12 to oryginalny kadr z jazdy. W próbie technicznej 10/11 pionowe okno dało osobny kadr pionowy, ale pierwsze AVI zachowało bazowe 1280 × 720. W pliku 08 rozmiar viewportu został ustawiony w kopii eksportu. [Master 9:16](https://drive.google.com/file/d/1sYjA97T6-3KcbUsT7gytBJ3gbTFAWWFN/view?usp=drivesdk) · [Pionowy podgląd](https://drive.google.com/file/d/16Dkd2tcoYXuyIkFOsxqDkuxRsovCdV1m/view?usp=drivesdk)

**WORKFLOW_REF** `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, Dev Log 2.1. **BRAKI** obejmują nagranie i ocenę na docelowym telefonie. [Instrukcja kanoniczna](https://github.com/karllondor/Nitro-Wheelz-/blob/3582a3e3307eaa48db19a7dd3d1ab9b8fb166835/docs/content-lab/MEDIA_WORKFLOW.md)
