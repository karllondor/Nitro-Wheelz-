# Astra · eksperymentalny dźwięk silnika

[Odsłuch A/B na telefonie](LISTEN.md) · [Surowe nagrania i źródła](media-manifest.json) · [Wyniki pomiarów](metrics.json)

Zamrożona baza i HEAD PR #123 w chwili rozpoczęcia pracy to `f6e2c46458d776f8ccf4948e7adb5857ec16a31c`. Celem próby są różnice przy jednakowym sterowaniu. Kod DSP kandydata ma SHA `f757ddd083dda0d8c23782f1282df589c67dd7f7`. Próba samego źródła ma SHA `84819d1535e003b44db5b5df02d8ab47de26a0ab`. Wybór brzmienia należy do właściciela po odsłuchu.

## Uruchomienie w grze

Na gałęzi `experiment/astra-engine-synth` uruchom Godot z katalogu repozytorium.

```sh
godot --path game
```

Wybierz KITSUNE lub KAIJU w garażu, rozpocznij jazdę i naciśnij gaz. Astra działa domyślnie. Na tej samej gałęzi polecenie `godot --path game -- --baseline-engine` uruchamia głos bazy w garażu i wyścigu. Opcja Developer → Audio Benchmark mierzy głos wybrany przy uruchomieniu. Odtwarzacz gry zachowuje częstotliwość 22 050 Hz i bloki po 368 ramek stereo.

## Trzy warianty

| Wariant renderera | Źródło | Start | Turbo |
| --- | --- | --- | --- |
| `baseline` | Wspólne koperty banków z zamrożonej wersji | Rozrusznik v6 | Oryginalny |
| `source` | Osobny przebieg każdego zdarzenia | Rozrusznik v6 | Oryginalny |
| `candidate` | Jak w próbie źródła dla aut A86 | Model wału, startera i spalania | Druga harmoniczna wygaszana przed Nyquistem |

**Impuls.** Każdy zapłon zapisuje bank, siłę i odchylenie od spodziewanej siły cylindra. Otwarcie zaworu lub portu jest kolejnym zdarzeniem wyznaczanym z obrotu wału. Gładkie odcinki opisują narastanie, szybki wypływ i późniejsze opróżnianie. Słabsze spalanie osiąga szczyt później. Kolejka i bufory banków zachowują nakładające się impulsy, również po przekroczeniu granicy bloku. Geometria portów, rozrzut czasu i skuteczna bezwładność są założeniami projektowymi.

**Rozruch.** W CRANK i CATCH model audio całkuje prędkość wału z momentu rozrusznika, sprężania, pracy spalania, tarcia i bezwładności. Siła pierwszego zapłonu zasila wydech i przyspiesza wał. Słaby zapłon w CATCH wnosi częściową pracę. Suw pompujący powietrze w CRANK obraca się pod wpływem rozrusznika. Model wyprowadza zazębienie i komutację z prędkości, a szerokie rezonanse obudowy mają stałe częstotliwości. Sprzęgło rozłącza napęd, kiedy silnik wyprzedzi rozrusznik. Gra nadal odmierza CRANK 0,60 s i CATCH 0,35 s oraz otwiera bramkę momentu dopiero w RUNNING. Render rozruchu podaje gaz dokładnie tak jak wyścig.

**Wydech i aliasing.** Przy identycznym impulsie testowym oba tory wydechowe dają tę samą odpowiedź. KAIJU zachowuje obie gałęzie i nierówną kolejność zapłonów V8. Na pełnym doładowaniu druga harmoniczna gwizdu turbiny składała się do 5650 Hz w KITSUNE i 9250 Hz w KAIJU. Kandydat wygasza ją przed częstotliwością Nyquista. Osobny pomiar obejmuje nieliniowe przekształcenia sygnału. [Próba toru akustycznego](ACOUSTICS.md)

## Powtórzenie pomiaru

Wymagana wersja silnika to Godot 4.7.2. Uruchom poniższe polecenia z katalogu repozytorium. Każda ścieżka wyjściowa wskazuje nowy katalog.

```sh
godot --headless --path game --import
out=$(mktemp -d)
for variant in baseline source candidate; do
  OUT_DIR="$out/raw" VARIANT="$variant" godot --headless --audio-driver Dummy \
    --path game --script res://tests/astra_wav_compare.gd || exit 1
done
python3 tools/analyze_astra_audio.py "$out/raw" "$out/review"
godot --headless --path game --script res://tests/astra_audio_test.gd
godot --headless --audio-driver Dummy --max-fps 60 --path game \
  --script res://tests/astra_audio_perf.gd -- "$out/performance.json"
```

Analiza wymaga NumPy i SciPy. Surowe WAV-y zachowują poziom sygnału renderera. Każdy wariant zawiera dwa auta, osiem scenariuszy i trzy seedy. Scenariusze stałych obrotów mają zadaną wartość RPM i jednakowe obciążenie. Zmiana biegu, odjęcie gazu i rozruch korzystają z publicznego sterowania. Manifest zapisuje przebieg sterowania, stan generatorów losowych i sumy kontrolne. Archiwa na Drive można rozpakować razem do katalogu `raw/` i ponowić samą analizę.

## Co zmieniło się w pomiarach

Mediany z trzech seedów. Dla udziału harmonicznych I4 użyto końca ustalonego odcinka 7700 RPM. Wskaźniki opisują konkretne pasma, poziomy i okna czasowe.

| Wskaźnik | KITSUNE baza → Astra | KAIJU baza → Astra |
| --- | ---: | ---: |
| Korelacja idle przy przesunięciu o cykl | 0,803 → 0,751 | 0,917 → 0,816 |
| Udział modulacji obwiedni 150–400 Hz związanej z zapłonami | 0,611 → 0,319 | 0,381 → 0,103 |
| Udział składowych tonalnych startera w paśmie 0,7–5 kHz | 0,143 → 0,165 | 0,186 → 0,154 |

Udział harmonicznych I4 przy 7700 RPM wyniósł 92,3% w bazie i 92,8% w Astrze. W próbie dopasowania źródeł różnica RMS przed kolektorem mieściła się w przedziale −0,163 do +0,281 dB. Na wyjściu KAIJU surowe idle było o 2,57 dB cichsze od bazy. W odsłuchowych WAV-ach oba fragmenty mają wyrównany poziom. Jedno wzmocnienie obejmuje cały rozruch. Poziom CATCH w KITSUNE różnił się o około 10 dB zależnie od seedu. [Próba źródła](analysis/source_tuning.md) · [Próby rozrusznika](analysis/starter_contact.json) · [Mapa wzmocnień i autorów](author_map.json)

Pozostał mierzalny alias w gałęzi tłumika pracującej z połową częstotliwości próbkowania. Przy idle KAIJU nowy impuls pobudza go silniej. Pomiary obudowy, tłumika i nieliniowości opisuje [raport akustyczny](ACOUSTICS.md). Całościowy kontrolny render silnika z wyższą częstotliwością próbkowania, odsłuch subiektywny i pomiary na fizycznym Androidzie mają status **NOT RUN**.

W 144 głównych plikach nie znaleziono NaN ani clippingu. Drugi render odtworzył wszystkie WAV-y bajt w bajt. Pliki `source` i `candidate` mają identyczne próbki na idle i przy wszystkich trzech stałych wartościach RPM w obu autach. Dlatego te osiem par odsłuchowych izoluje wpływ źródła. [Powtarzalność](analysis/reproducibility.json) · [Testy gry](checks.json) · [Koszt i underruns](performance.json)

## Wydajność na desktopie

Godot 4.7.2 na współdzielonej maszynie Linux x86_64, sterownik Dummy. Tabela podaje medianę z trzech prób w milisekundach czasu wykonania na sekundę generowanego audio. Górny punkt to 90% limitu danego profilu. Wartości służą do oceny kosztu tego prototypu.

| Auto | Idle baza → Astra | Wysokie obroty baza → Astra |
| --- | ---: | ---: |
| KITSUNE | 45,53 → 48,74 | 39,66 → 43,06 |
| KAIJU | 45,14 → 58,76 | 39,11 → 46,29 |

W czterech pięciosekundowych przebiegach samego odtwarzacza gry licznik pokazał zero opuszczonych miksów. Kontrolne wstrzymanie dostarczania próbek na 0,6 s wywołało od 66 do 82 opuszczonych miksów. W oddzielnej próbie sceny wyścigu obie Astry miały zero underrunów po aktywacji. Baza KITSUNE miała dwa, baza KAIJU zero. Próbę wyścigu wykonano raz na auto i wariant, współbieżnie z częścią testów na maszynie wirtualnej. [Pomiar odtwarzacza](performance.json) · [Pomiar sceny wyścigu](analysis/race_playback.json)
