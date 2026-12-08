# Nitro Technology LAB · Voxel Snow

Czerwona Łada 2106 jedzie po zaśnieżonym odcinku asfaltowego Nitro Wheelz Parku. Gaz i skręt zostawiają ślad każdej opony. Przy bocznym uślizgu koła rozcinają warstwę do asfaltu, wyrzucają pył i grudki oraz usypują śnieg na bokach koleiny. Przejazd można powtórzyć po tych samych śladach. [Raport i decyzja](ASSESSMENT.md) · [Dev Log](https://github.com/karllondor/Nitro-Wheelz-/pull/145)

## Jazda

- **Android ARM64**. Rozpakuj artefakt ZIP z GitHub Actions i zainstaluj podpisany APK „Nitro Voxel Snow LAB”. Na dole ekranu są dwa przyciski kierunku, gaz, hamulec i ręczny. Pakiet `com.karllondor.nitrowheelz.lab.voxelsnow` ma własny katalog danych. Retencja pobranego z CI artefaktu kończy się 7 marca 2027 r. Ta sama gałąź zawiera przepis na ponowny eksport. [Pobierz APK LAB](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47948237983/artifacts/16117601769)
- **Linux x86-64**. Rozpakuj cały ZIP, pozostawiając plik wykonywalny i bibliotekę `.so` w jednym katalogu. Uruchom `./VoxelSnow`. W/S sterują gazem i hamulcem lub cofaniem, A/D skrętem, spacja ręcznym. C zmienia kamerę, R ustawia auto na starcie. Na padzie te same funkcje jazdy obsługuje lewa gałka, spusty oraz przycisk A. [Wcześniejsza paczka Linux z tą samą fizyką i sterowaniem PC, rewizja 65b6a25](https://drive.google.com/file/d/1Rqlb19zEDJKkUynqmuCBbBawyE5YKnPk/view?usp=drivesdk)
- **Trasa**. Przejedź między rzędami pachołków, dodaj gazu przed zakrętem i krótko zaciągnij ręczny. Powrót auta na start (na Androidzie „POWRÓT”) zachowuje istniejące koleiny. „Jazda · nowy śnieg” i „Pomiar · nowy śnieg” przygotowują świeże pole.
- **Ustawienia LAB**. Wybierz 160, 80 lub 40 mm, aktualizację po każdym kole albo raz na klatkę, ewentualnie przebudowę kolizji. Pomiar odtwarza tę samą trajektorię i po 480 klatkach wraca do jazdy. Ekran pokazuje FPS oraz p95. Surowe dane trafiają do `user://snow-benchmark-*.json`. Na PC klawisz B uruchamia wybrany pomiar. Na Androidzie „OPCJE” otwiera wybór siatki, metody i kolizji. Dotknięcie przełącza wartość. „POMIAR” nad gazem uruchamia wybrany wariant, a „NOWY ŚNIEG” przygotowuje świeżą warstwę do jazdy.

## Uruchomienie ze źródeł

Z katalogu repozytorium, z Pythonem 3.9+, Gitem oraz oficjalnym Godotem 4.7.2-stable, wybierz nowy katalog poza checkoutem.

```sh
python3 labs/voxel_snow/stage.py /tmp/nitro-snow
godot --path /tmp/nitro-snow --editor --import
godot --path /tmp/nitro-snow
```

Opcja `--archive /ścieżka/GodotVoxelExtension.zip` korzysta z wcześniej pobranego archiwum. W obu wariantach staging sprawdza SHA-256, kopiuje śledzone zasoby z `game/` i montuje dodatek tylko w nowym projekcie. Eksport zawiera scenę LAB, jej zależności, model i koła oraz informacje licencyjne. Używa zwykłych szablonów 4.7.2-stable.

```sh
mkdir -p /tmp/nitro-snow-build
godot --headless --path /tmp/nitro-snow --export-release 'Linux LAB' /tmp/nitro-snow-build/VoxelSnow
godot --headless --path /tmp/nitro-snow --export-release 'Android LAB' /tmp/nitro-snow-build/Nitro-Voxel-Snow-LAB-arm64.apk
```

Eksport APK wymaga Android SDK Build Tools z apksignerem, JDK i skonfigurowanego klucza LAB. W CI `android.sh` przygotowuje osobny klucz testowy i weryfikuje podpis. Zainstalowana kopia o tym samym identyfikatorze pakietu wymaga zgodnego klucza do aktualizacji. [Eksport i sprawdzenie na Androidzie](android.sh)

## Powtórzenie pomiarów

```sh
godot --headless --path /tmp/nitro-snow -- --check=1 --cell=0.08 --out=/tmp/rut-80.json
python3 labs/voxel_snow/benchmark.py /tmp/nitro-snow-build/VoxelSnow /tmp/snow-matrix --repeat 2
python3 labs/voxel_snow/benchmark.py /tmp/nitro-snow-build/VoxelSnow /tmp/snow-soak --soak 1800 --resolution 480x270
godot --headless --path /tmp/nitro-snow --script "$PWD/labs/voxel_snow/stress.gd" -- --cell=0.08 --out=/tmp/snow-stress.json
```

Pierwszą komendę powtórz z `--cell=0.16` i `--cell=0.04` dla pozostałych przekrojów. Druga i trzecia wymagają działającego wyświetlacza, Linux `/proc` oraz `stdbuf`. Każda tworzy nowy katalog wynikowy. Ostatnia komenda przeprowadza 30 minut symulacji w przyspieszonym tempie i na Linuksie próbkuje RSS. Film z jazdy powstaje na oddzielnym uruchomieniu. Poniższa komenda zapisuje oryginał przez Movie Maker Godota.

```sh
mkdir -p /tmp/snow-shots
/tmp/nitro-snow-build/VoxelSnow --fixed-fps 30 --write-movie /tmp/snow-shots/drive.avi -- --clip --capture=/tmp/snow-shots
```

Do mastera 9:16 zapisz obok kopii wersji Linux plik `override.cfg` z poniższą konfiguracją i uruchom tę kopię w jej katalogu. Movie Maker pobiera rozmiar filmu z viewportu projektu. Sama opcja `--resolution` zmienia rozmiar okna.

```ini
[display]
window/size/viewport_width=1080
window/size/viewport_height=1920
```

## Warstwa

Pole 30,72 × 30,72 m składa się ze 144 kafli po 2,56 m. Świeży śnieg sięga 95 mm nad plac. Płaskie kafle współdzielą płaski mesh. Pierwsza zmiana przypisuje kaflowi natywny `VoxelBuffer` z 32-bitowym kanałem SDF. Kontakt biegnie od poprzedniej do bieżącej pozycji konkretnej piasty z GLB. Przesunięcie boczne względem ustawienia koła steruje głębokością oraz kierunkiem odkładania śniegu. Statyczne ziarno materiału uwidacznia nierówności w świetle.

Wysokość zmienionej kolumny jest zakodowana w próbkach SDF na całej jej wysokości. Ubytek zasila sąsiednie kolumny w ograniczonej proporcji, pozostała część reprezentuje zagęszczenie i wyrzut. Przy silnym poślizgu izopowierzchnia schodzi poniżej wysokości jezdni. Silnik pokazuje wtedy rzeczywistą geometrię parku. Edycja obejmuje także próbki sąsiednich kafli potrzebne do wyznaczenia normalnych na styku. `VoxelMesherTransvoxel.build_mesh` przebudowuje zmienione kafle. Limity pola i wysokości wałków wiążą koszt z rozmiarem odcinka.

Model jazdy i asfalt pochodzą z projektu. Łada zachowuje płaski model jazdy i przyczepność z gry. Głębokość koleiny zależy od profilu styku i uślizgu opony. Opcja kolizji tworzy trójkątne kształty w silniku fizyki do pomiaru ich kosztu. Stan śniegu utrzymuje się do założenia świeżej warstwy lub zakończenia sesji.
