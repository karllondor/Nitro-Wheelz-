# #135 — korekta po odsłuchu właściciela

WORKFLOW_REF 7a96eea7453bc14135943d0c47546584bcced777 · 2.2.

CONTENT_PLAN — ten sam ślad obrotów i obciążenia przed i po korekcie dla RYU V8, KAIJU V8 i 13B. Zachować źródłowe PCM, opisać poziomy odsłuchowe i pokazać reakcję skrzyni oraz sprzęgła z aktywnego modelu audio. Bazą odsłuchu jest e0d4c98b553231f7579bbbba5585f9dce6676b55. Test właściciela nowej wersji oczekuje.

## Co zmieniła korekta

- Cztery głosy eksperymentalne zachowują ścieżki komory, odbić i promieniowania poza zakresem idle. Przy rosnącej częstotliwości zdarzeń i napełnieniu rośnie udział bezpośredniego wypływu, a maleje wzmocnienie komory przed nieliniowością. Rezonans dolotu otrzymuje większy udział spójnego pobudzenia, zależny od obciążenia. Wydech na odjęciu gazu i odcince ma ograniczone pasmo impulsów. ASTRA rozwija istniejące zdarzenia blowdown. OPUS używa tego samego modelu wypływu w średnim i górnym zakresie i zachowuje własne banki, niski zakres i rozrusznik.
- 13B zachowuje dwa zdarzenia na obrót wału mimośrodowego. Otwarcie portu jest osobnym zdarzeniem z krótszym czołem i dłuższą fazą wypierania gazu z komory. Lope wykorzystuje różnice gazów resztkowych przy małym napełnieniu. Nierówne charakterystyki dwóch torów wydechu podtrzymują nieparzyste rzędy wału przy dużym przepływie. Dolot ITB ma większy udział pobudzenia spójnego pod gazem. Rozruch korzysta z własnego rytmu sprężania i istniejących rozruszników. Pobudzenia zaworowe są wyłączone. Kąty portów i stosunki amplitud są założeniami projektu. Starszy pomiar RX-7 wskazuje kierunek strojenia składowych, przy tym jest to inna i bliżej niezidentyfikowana konfiguracja. Porównanie z nagraniem dopasowanego bridgeport 13B-MSP + ITB nadal jest otwarte. [Analiza RX-7](https://github.com/karllondor/Nitro-Wheelz-/blob/380ad1188ee9503a45883a572508f2ed7622c9bc/docs/review/issue-109/03_engine_synth/analysis/v5_high_revs_vs_real.json#L1035-L1089)
- DYNAMICS domyślnie używa mechaniki OPUS 2.1 z #151 (`a51b82d549f30134444a9863d5de83ea38e5d62d`), przez istniejący `NitroPowertrain` i profil auta. Ten sam zegar mechaniki przechodzi między głosami w LIVE. RPM, napełnienie, bieg i stan odcinki sterują bieżącym rendererem. Wspólny tryb przenosi stan odcięcia w blokach sterowania. Natywne tryby 2.1 zachowują własne zdarzenia. NATIVE 2.1 DYNAMICS wybiera natywny model dla OPUS 2.1 lub ASTRA 2.1, a pozostałe trzy głosy dalej korzystają ze wspólnego modelu. STARTUP odtwarza osobną próbę rozrusznika danego głosu.
- Mała cyfra w cyfrowym i analogowym prędkościomierzu pochodzi z aktywnego renderera przy generowaniu dźwięku. Panel pokazuje faktycznie aktywny głos i provider, RPM, load, bieg audio, bieg gry (jeśli dostępny), sprzęgło, zmianę biegu i limiter. W TRACE pole GAME pochodzi ze zarejestrowanej telemetrii. Pasek diagnostyczny nie zależy od samego wyboru przycisku. Kolejka audio pozostaje elementem między generacją a odsłuchem.
- STOCK + ACOUSTIC jest domyślny. Plik STOCK DSP i profile auta są identyczne z bazą. `full_range_acoustics=false` w narzędziu renderującym zachowuje starszy tor czterech głosów, a wcześniejsze SHA i LAB pozostają punktami odniesienia.

## Dowody

Godot 4.7.2, Linux x86-64, Dummy. 39 oryginalnych plików PCM stereo 22 050 Hz odtworzono bajt w bajt. Każdy ślad z narzuconymi RPM i obciążeniem objął idle, 3200/3600/4000 RPM, punkt blisko limitera, ciągły wzrost, kontrolowane cięcie i odjęcie gazu. KITSUNE jest kontrastową próbą I4. Próbki z obu wersji są w tych samych warunkach. Odsłuchowe pary używają jednego stałego gainu na fragment, z dopasowaniem odczytu FFmpeg EBU R128 do 0,3 LU i przerwą 0,4 s.

- **PASS** — oryginalny fingerprint STOCK, porównanie STOCK + ACOUSTIC z bezpośrednim STOCK w trzech profilach, różne PCM STOCK + DYNAMICS na tych samych wejściach. CRANK/CATCH OPUS 2.0 na RYU i KAIJU są identyczne w PCM przed i po korekcie.
- **PASS** — pięć głosów na wspólnej dynamice, natywne OPUS 2.1 i ASTRA 2.1, LIVE / TRACE / STARTUP i przełączanie w oryginalnej scenie. Gest i istniejący test panelu przeszły bez błędów Godota po usunięciu wczesnego ładowania nieaktywnego renderera.
- **PASS** — PCM skończone i bez clippingu. W sześciu głównych parach bezwzględna różnica RMS sąsiednich okien wokół 3600 RPM w AFTER wyniosła 0,13–1,18 dB. Udział pasma ponad 1 kHz pozostaje zależny od RPM i auta. Kształt widma w oknach czasowych opisuje zmianę, a ocena słyszalnego charakteru wymaga odsłuchu.
- **PASS** — RYU, KAIJU i 13B po sześć zmian raportowanego biegu, zero underrunów w trzech 5,5-sekundowych oknach. Blok 368 próbek miał p95 od 2,16 do 2,54 ms w przejazdach ASTRA 2.1 z wspólną dynamiką, przy obserwowanym p95 do 1,85 ms w sześciu renderach odsłuchowych bez sceny. Są to krótkie pomiary desktopowe. Testy struktury i zatwierdzonych assetów przeszły.
- **NOT RUN** — urządzenie Android, odsłuch właściciela nowej wersji, pomiar głośnikowy i długie obciążenie telefonu. Niezależna sesja porównawcza powinna użyć poprawionej opcjonalnej kompilacji, gdy koordynator QA70 ją przygotuje.

```sh
OUT_DIR=/tmp/engine-final godot --headless --path game --script res://tests/engine_final_audition.gd
OUT_DIR=/tmp/engine-race godot --headless --audio-driver Dummy --max-fps 60 --path game --script res://tests/engine_final_audition.gd -- race blue
godot --headless --audio-driver Dummy --path game --script res://tests/opus21_panel_integration_test.gd
python tools/engine_final_evidence.py /tmp/engine-final /tmp/engine-race /tmp/engine-proof
```

CONTENT_STATUS **READY_FOR_EDIT** w rozumieniu dostępności plików. SOURCE_QUALITY i FINAL_QUALITY **REVIEW_REQUIRED**, brak odsłuchu właściciela. [DRIVE — osiem par, oryginalne WAV-y, znormalizowane poziomy i telemetria](https://drive.google.com/drive/folders/18HX-ySUnQQylTwW4brMMz5NNC9HgTmTW) · [Manifest i SHA-256](issue-135-engine-final.media.json)

## Integracja

Poprawka idzie jako jeden commit w istniejącym #135. Koordynator #113 może włączyć tę rewizję w opcjonalnym odsłuchu QA70, zachowując domyślny STOCK + ACOUSTIC. Potwierdzenie jakości eksperymentalnych głosów jest odrębną decyzją od stabilizacji gry. Ten etap dostarcza kod i dowody do integracji. Wydanie APK QA70 i akceptacja dźwięku pozostają po stronie koordynatora i właściciela.
