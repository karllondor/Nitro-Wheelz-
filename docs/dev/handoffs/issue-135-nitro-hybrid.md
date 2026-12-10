# #135 · Nitro Hybrid

WORKFLOW_REF 7a96eea7453bc14135943d0c47546584bcced777 · 2.2.

CONTENT_PLAN — zachować trzy źródłowe rendery każdego auta z identycznego śladu sterowania. Zestawić STOCK, STOCK + DYNAMICS i NITRO HYBRID + DYNAMICS po wyrównaniu poziomu. Osobno zarejestrować CRANK/CATCH oraz przejście do idle. Ocena właściciela wcześniejszych głosów stanowi dane wejściowe do projektu. Odsłuch nowego LAB będzie osobnym krokiem.

## Implementacja

Źródło LAB to `68de13efd859331619decbb102ada6d9cf560990`, oparte na `81d25d0f87d2854342262e0126c8f10bf313f76d`. STOCK + ACOUSTIC startuje domyślnie. W trybie STARTUP rozruch HYBRID wykorzystuje dokładnie tor OPUS 2.0. Przy przejściu do RUN przekazuje pozycję w cyklu oraz następne zdarzenie, po czym kończy pracę. Wygaszana przez 6 ms poprawka od ostatniej próbki zapewnia ciągłość. W RUN układ banków i wydech STOCK tworzą fundament. Kontrolowane pobudzenie obudowy korzysta ze zdarzenia tego samego spalania, a charakter impulsu wydechowego zależy od obrotów i napełnienia.

Profile w repozytorium dostarczają parametrów KAIJU 1UZ-FE turbo crossplane V8, KITSUNE 3S-GE BEAMS turbo I4, RYU 4.0 V8 ITB, BMW E30 M52B28 wolnossące I6 oraz LADA 13B-MSP bridgeport ITB. KAIJU zachowuje kolejność banków, a dodatkowe strojenie ogranicza świst turbo i górę wydechu. W 13B obwiednia wypływu przez port zastępuje obwiednię tłokową i zachowuje rytm bridgeport przy niskim napełnieniu. Tor obudowy w 13B pomija uderzenia mechanizmu zaworowego. Każde auto korzysta ze swojej konfiguracji dolotu, wydechu i zapłonów. Założenia o barwie wymagają odsłuchu.

ACOUSTIC steruje HYBRID mapą STOCK. DYNAMICS korzysta ze wspólnego OPUS 2.1 wraz z RPM, obciążeniem, biegiem, sprzęgłem i limiterem. Zmiana trybu i głosu przechodzi przez istniejący panel porównawczy. HUD i model jazdy pozostają na istniejącej ścieżce.

## Walidacja

- **PASS** — 39 renderów poprzednich głosów zgodnych bajt w bajt. Golden STOCK, panel sześciu głosów, trzy źródła i przełączanie przeszły. Test struktury i hashy assetów przeszedł.
- **PASS** — A to STOCK + ACOUSTIC, B to STOCK + DYNAMICS, C to HYBRID + DYNAMICS. Pięć aut z jednym śladem wejściowym na auto. Dla B/C identyczne RPM, load, sprzęgło, bieg, zmiana biegu i limiter co klatkę. Każda próba obejmuje idle, płynny wzrost pod obciążeniem, wysokie obroty, zmianę biegu i odjęcie. Powtórne renderowanie odtworzyło 35/35 plików WAV bajt w bajt. Użyto domyślnych stałych seedów silników.
- **PASS** — CRANK i CATCH HYBRID identyczne z OPUS 2.0 we wszystkich pięciu autach. Pierwsza próbka przejścia do RUN jest ciągła i rozrusznik przestaje wtedy generować. PCM skończone i poniżej pełnej skali. Szczyt HYBRID 0,983 FS. Stały gain na cały klip, również w rozruchu. Odstępy 0,4 s. Po zaokrągleniu odczytu EBU R128 wszystkie trzy fragmenty w zestawie miały tę samą głośność.
- Desktop offline, Godot 4.7.2, stereo PCM 16-bit i 22 050 Hz. Render HYBRID dla 183–184 próbek miał p95 0,49–0,58 ms, p99 0,63–1,46 ms. W wysokim oknie KAIJU względne pasmo 2–6 kHz spadło z −15,0 do −19,1 dB przy tym samym śladzie dynamiki. Pierwsza próba osłabiła środek w 13B na idle. Końcowy wariant utrzymuje ten zakres łagodnym wzmocnieniem trybu wydechu przy małym przepływie.
- Desktop w scenie wyścigu, HYBRID + DYNAMICS. KAIJU, KITSUNE i 13B wykonały odpowiednio 4, 3 i 6 zmian biegu audio. P95 bloku 368 próbek wyniósł 1,33–1,63 ms. W każdym 5,5-sekundowym oknie licznik pominięć generatora wzrósł o 0. Licznik diagnostyczny całej sesji sceny raportował dla tych aut 0, 4 i 1 underrun. Wynik dotyczy krótkiej próby z desktopowym sterownikiem Dummy.
- **NOT RUN** — odsłuch tej rewizji, wydajność i underruny na fizycznym Androidzie. Wcześniejszy feedback Ownera dotyczy poprzednich wersji.

```sh
OUT_DIR=/tmp/hybrid-raw godot --headless --path game --script res://tests/engine_hybrid_audition.gd
python3 tools/hybrid_evidence.py /tmp/hybrid-raw /tmp/hybrid-proof
OUT_DIR=/tmp/hybrid-race godot --headless --path game --script res://tests/engine_final_audition.gd -- race a86_kaiju HYBRID
```

## Dostawa

Audio LAB używa pakietu `com.karllondor.nitrowheelz.lab.engineaudition`, kodu wersji 70 i dotychczasowego podpisu Audio LAB. W trakcie jazdy przytrzymaj prawy górny róg 800 ms, otwórz AUDIO i wybierz NITRO HYBRID. Rozruch jest dostępny pod STARTUP.

CONTENT_STATUS **READY_FOR_EDIT** oznacza źródła dostępne do oceny. SOURCE_QUALITY **REVIEW_REQUIRED**. [Odsłuchy A/B/C, oryginały i telemetria](https://drive.google.com/drive/folders/1vPlnvxOwMedyYheQzWndY1Uojrr6WWFS) · [Historia i manifest dla Dotka](../../content-events/2026-12-10-pr-135-nitro-hybrid/STORY.md)
