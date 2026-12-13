# Co słychać, gdy tył znowu łapie asfalt?

Dev Log · 8 grudnia 2026 · ASTRA Engine 2.1 · #147 · materiał do montażu · test właściciela na telefonie oczekuje.

**Ujęcie otwierające.** Kierowca trzyma gaz w tym samym położeniu. Przyczepność wraca, a obroty spadają. Pod wykresem odtwórz silnik solo. Zmiana zaczyna się w drugiej sekundzie każdego czterosekundowego fragmentu.

W poprzedniej Astrze obciążenie podążało głównie za pedałem. W tej wersji każde spalanie przekazuje pracę na wał. Sprzęgło i sprężysty napęd łączą go z estymowaną prędkością kół. Pierwszy prototyp zachowaliśmy w trial-01_kaiju_regrip.wav. Później przeprojektowaliśmy obliczanie komór tłumika, bo próba z tonem 7 kHz wykazała dodatkową składową przy 4025 Hz.

**Montaż.** Zacznij od a86_kaiju_regrip.png i trzech fragmentów a86_kaiju_2106_regrip.wav. Kolejność w każdym pliku jest osobno w listening_key.json, przerwy mają 0,40 s. Następnie wybierz parę open/open_flat z clutch_torsion_controls.zip. Oba ślady generują identyczne próbki, mimo że przyczepność zmienia się tylko w jednym. Para regrip/rigid odpowiada na inne pytanie: jak dużo wnosi sama podatność. Zakończ przejazdem KITSUNE z a86_kitsune_2106_race.wav. Dźwięk tego przejazdu odtworzono z telemetrii zebranej w scenie gry.

**Źródła.** Kompletne surowe WAV-y stereo PCM16 22 050 Hz i CSV są w archiwach raw. Do montażu pobierz oryginały. Wersje telefoniczne mają jeden stały gain na fragment, także przez rozruch. Próby pochodzą z Linuksa i silnika Godot 4.7.2. Głośnik telefonu, prowadzenie przez właściciela i porównanie pięciu głosów w docelowym APK są kolejnym etapem. [Manifest](manifest.json) · [Materiały Drive](https://drive.google.com/drive/folders/1d36D29VJoJdHhtycbV81zJC5hwErMVJ9) · [PR gry](https://github.com/karllondor/Nitro-Wheelz-/pull/147)
