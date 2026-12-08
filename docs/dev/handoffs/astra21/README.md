# ASTRA Engine 2.1
WORKFLOW_REF 3582a3e3307eaa48db19a7dd3d1ab9b8fb166835 · Dev Log 2.1.

CONTENT_PLAN — Capture the same startup, free rev, shifts and drift/regrip through frozen ASTRA, mechanical-only and complete ASTRA. Preserve raw audio at native quality, neutral phone auditions, controls and shaft telemetry. Show Dotek the regrip with the clutch connected and open. Record desktop and handset evidence separately.

## Co działa

Jednokierunkowy model działa w torze audio. Jedna zmienna kąta wyzwala zapłon, otwarcie wydechu i kolejne impulsy dla banku. Praca pojedynczej porcji gazów zależy od napełnienia, tabeli momentu auta i sprawności danego zapłonu. Model wydaje ją w funkcji przebytego kąta. Straty pompowania, tarcie i regulator idle działają także między zapłonami. RPM wynika z bilansu momentu. Tabela współczesnych aut zawiera moment ustalony pod boostem, więc przejściowe napełnienie jest normalizowane względem doładowania ustalonego dla tych obrotów. Rozrusznik zachowuje mechanikę ASTRA 2.0, a ostatnia prędkość CATCH przechodzi do RUN. Dźwięk w scenie wyścigu otrzymuje rzeczywisty gaz również podczas CATCH. Model ośmiopróbkowy pracuje z częstotliwością 2756,25 Hz. Kąt jest całkowany z interpolacją prędkości przy 22 050 Hz.

Druga bezwładność opisuje stronę napędzaną. Przełożenie przelicza moment i prędkość, a niejawny impuls prędkościowy rozwiązuje sprężystość i tłumienie przy ograniczonym momencie sprzęgła. Luz ma martwą strefę. Po otwarciu sprzęgła przenoszony moment wynosi zero. Koło ma własną szacowaną prędkość obrotową. Prędkość wzdłużna karoserii jest warunkiem ruchu drogi, tylna przyczepność ogranicza przenoszony moment opony. Poślizg boczny nadal steruje piskiem. Parametry bezwładności, tarcz, tłumienia, promienia i luzu są estymacjami projektowymi. Profile A86 używają sześciu przełożeń z danych auta. Dla pozostałych aut przełożenia wynikają z profilu prędkości poszczególnych biegów. W trybie REAL_POWER adapter przyjmuje bieg i cięcie gry. W arcade sam wyznacza bieg, hamowanie silnikiem, przerwę momentu i ponowne spięcie. Odcięcie ma profilowaną histerezę i zapłony bez dodatniej pracy.

A to zamrożony głos ASTRA 2.0. B zmienia samą dynamikę i zachowuje DSP 2.0. C dodatkowo wiąże poziom wypływu z pracą na objętość komory, zachowuje napełnienie z chwili zapłonu aż do otwarcia wydechu i oblicza komory tłumika z pełną częstotliwością próbkowania. Długości linii w próbkach, stałe filtrów i zaniki przeliczono dla pełnej częstotliwości. Wspólny ślad narzuconych RPM i load daje identyczne WAV dla A/B. Ślady mechaniczne B/C są identyczne w kontrolowanych scenariuszach. Geometria kolektora i kolejność obu banków V8 pozostają częścią charakterystyki auta.

## Co sprawdzono

- Pomiar 2.0 dla wszystkich sześciu profili dał 3,33 Hz na ustalonym odcięciu i około 558 ms zaniku 90% skoku przy pierwszej zmianie biegu. To konkretny test skokowy. Nie odtwarza wszystkich warunków wcześniejszego przedziału 280–600 ms. Dla KAIJU po kolejnych zmianach stosunki przełożeń dają ok. 5130–6068 RPM przy zmianie z 7100 RPM, a historyczna mapa rozpoczyna kolejny bieg od 3600 RPM. [Dane i próba energii](baseline_and_energy.json)
- Przy 17,5 m/s, 64% gazu i drugim biegu przyczepność rośnie od 0,32 do 1,00 w 220 ms. Największa różnica względem dalszego poślizgu, w ciągu pierwszej sekundy, wyniosła 2709–2735 RPM w KITSUNE i 2248–2261 RPM w KAIJU. W obu autach dla każdego seedu otwarte sprzęgło dało dokładnie zero różnicy RPM i identyczne pliki WAV pomimo różnych stanów kół. Różnica między sprzęgłem sztywnym i podatnym była znacznie mniejsza, 15–155 RPM. Duży spadek obrotów odpowiada przede wszystkim odzyskaniu obciążenia. Rozmiar tego spadku i model kontaktu opony wymagają oceny w jeździe. [Metryki](metrics.json)
- Izolowany test z energią początkową, bez napędu, hamulca i reakcji drogi sprawdza maksimum energii i wygaszenie ruchu względnego. Test zdarzeń sprawdza bank każdego kolejnego wypływu. Sześć profili, w tym I6 i dwurotorowy 13B, przeszło przebieg przyspieszenia, zwolnienia gazu i redukcji dla trzech seedów. [Kontrakty](contracts.json)
- Izolowana mokra gałąź tłumika, pobudzona 7 kHz przy idle, tworzyła w B obraz przy 4025 Hz na poziomie +7,59 dB względem silnie stłumionego tonu 7 kHz. C schodzi pod −180 dBc w tej cyfrowej próbie. Wynik dotyczy wyłącznie tego mechanizmu i tego miejsca pomiaru. [Próba tłumika](chamber.json)
- 228 surowych WAV w stereo PCM16/22 050 Hz. Drugi przebieg odtworzył wszystkie bajt w bajt. Przed kodowaniem test sprawdził wartości skończone i zakres każdego kanału. Dwa główne auta mają pełne próby A/B/C z seedami 2106, 4107 i 8128, łącznie z surowym sterowaniem z prawdziwej sceny wyścigu. Pozostałe profile mają krótsze rendery zgodności. 66 ślepych zestawów po trzy fragmenty. Jeden gain obejmuje cały fragment również podczas rozruchu. Kolejność i rzeczywiste LUFS zawiera listening_key.json w folderze Drive. Osobne zestawy porównują podatność, regrip i otwarte sprzęgło. [Hashe WAV](reproducibility.json)
- W scenie headless z prawdziwym graczem audio po przytrzymaniu akcji gazu zaobserwowano kolejno CRANK, CATCH i RUN oraz pedał 1,0 w CATCH. Skontrolowano zachowanie starego 13-polowego trace, wspólne/niezależne RPM, zwolnienie nieaktywnych głosów po 100 zmianach i tożsamość odtwarzacza. Domyślny handling sceny #135 działa również podczas odsłuchu rozruchu. Ograniczenia momentu w eksperymencie dotyczą toru audio.

## Koszt i opóźnienie

Linux x86_64, AMD EPYC 9V74, limit czterech CPU, Godot 4.7.2, Dummy. W próbie 368 próbek koszt C wyniósł 58–59 ms czasu generowania na głównym wątku na sekundę audio. p95 wyniósł 1,30–1,55 ms, p99 1,69–1,82 ms. W sparowanej próbie na postoju pierwszy zmieniony sygnał wyjściowy przekroczył 1 LSB po 8,12 ms w KAIJU i 10,48 ms w KITSUNE od początku bloku zmienionego sterowania. Są to opóźnienia na osi PCM. Dodatkowo rzeczywista scena czeka na następną generację i odtwarza wcześniej zakolejkowane próbki. [Odpowiedź PCM](response.json)

W ośmiu naprzemiennych próbach rozwojowych target 4095 porównano z 2576 próbkami, czyli siedmioma pełnymi blokami. Na współdzielonym desktopie p95 kolejki wynosił 184–277 ms dla poprzedniego celu i 174–262 ms dla niższego. Mechanizm adaptacyjny zwiększał kolejkę podczas długich klatek. Zaobserwowano jeden skip w mierzonym oknie KITSUNE przy niższym celu. Kandydat zachowuje istniejącą politykę bufora. Próby są krótkie i korzystają ze sterownika Dummy. Pomiar dotyk → głośnik, długotrwała stabilność termiczna, wydajność fizycznego Androida oraz preferencja właściciela mają status **NOT RUN**. [Wyniki ośmiu prób](race_performance.json) · [Próby końcowego hosta](final_race_performance.json)

## Odtworzenie

Z katalogu repozytorium, po imporcie projektu w Godot 4.7.2, użyj świeżego XDG_DATA_HOME. Narzędzie analityczne wymaga NumPy, SciPy i Matplotlib.

```sh
godot --path game res://scripts/audio/variants/astra21/race.tscn
godot --headless --path game --script res://tests/astra21/render.gd -- /tmp/raw
godot --headless --audio-driver Dummy --max-fps 60 --path game --script res://tests/astra21/race_probe.gd -- /tmp/kitsune.json a86_kitsune 4095
godot --headless --path game --script res://tests/astra21/render.gd -- /tmp/raw a86_kitsune /tmp/kitsune.json
godot --headless --audio-driver Dummy --max-fps 60 --path game --script res://tests/astra21/race_probe.gd -- /tmp/kaiju.json a86_kaiju 4095
godot --headless --path game --script res://tests/astra21/render.gd -- /tmp/raw a86_kaiju /tmp/kaiju.json
godot --headless --path game --script res://tests/astra21/contracts.gd -- /tmp/contracts.json
godot --headless --path game --script res://tests/astra21/research.gd -- /tmp/legacy.json
godot --headless --path game --script res://tests/astra21/response.gd -- /tmp/response.json
python tools/astra21/chamber_probe.py /tmp/chamber.json
python tools/astra21/evidence.py /tmp/raw /tmp/phone /tmp/metrics.json
```

Końcowy host na obu samochodach w kolejnych czterech próbach miał zero skipów. p95 kolejki wynosił 184,31 ms przy celu 4095 i 116,10 ms przy celu 2576. Przy mniejszym buforze p05 zapasu spadł do 13,06 ms. Na tej podstawie obniżenie celu pod obciążeniem telefonu wymaga dalszych prób.

Do reprodukcji archiwalnych WAV użyj obu źródłowych plików z katalogu replay w race_trials.zip. Nowy przejazd w pracującej scenie może mieć inny czas zdarzeń. Kontrakt dla wspólnego APK, sposób uruchomienia i znaczenie dwóch trybów porównań są w [instrukcji integracji](INTEGRATION.md).

## CONTENT_HANDOFF i status

- WORKFLOW_REF i CONTENT_PLAN są na początku raportu. CONTENT_STATUS **READY_FOR_EDIT**. Zweryfikowano folder, identyfikatory, rozmiary oraz SHA-256 wszystkich 25 przesłanych plików.
- STORY i MANIFEST są w [redakcyjnym draft PR #148](https://github.com/karllondor/Nitro-Wheelz-/pull/148). [DRIVE](https://drive.google.com/drive/folders/1d36D29VJoJdHhtycbV81zJC5hwErMVJ9) · [Indeks plików i hashy](media.json)
- BRAKI obejmują porównanie właściciela na fizycznym telefonie, pomiar opóźnienia urządzenia i wspólny pięciogłosowy APK od koordynatora po dostarczeniu OPUS 2.1. Testy na Linuxie nie rozstrzygają akceptacji.
- Kod runtime **ff857b3591766169e54c4f2861404698f7f68f70**. Gałąź experiment/astra-engine-synth-2-1. Codex, rodzina GPT-6, ASTRA jest nazwą wariantu. [Draft PR #147](https://github.com/karllondor/Nitro-Wheelz-/pull/147)
- Lokalny przebieg Godota zakończył się sukcesem po 113 etapach, łącznie z dwiema niezależnymi instancjami gry w LAN. Dziewięć testów Python, kontrola dużych plików i ochrona zatwierdzonych assetów przeszły. Część istniejących testów scen raportuje przy wyjściu ostrzeżenia ObjectDB. Dedykowana kontrola słabych referencji przeszła po 100 przełączeniach. Eksport debugowego APK i sprawdzenie tożsamości przeszły w CI dla commita runtime. [Macierz wyników](checks.json) · [Eksport Android](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48058323261/job/147449535969)
