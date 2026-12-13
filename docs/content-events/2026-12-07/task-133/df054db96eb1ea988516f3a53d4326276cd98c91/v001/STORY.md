# Jeden KAIJU, trzy silniki do odsłuchu

W jednej próbie kierowca trzyma gaz przez trzy sekundy, a potem odpuszcza. Każdy syntezator dostaje zapis tej samej prędkości obrotowej, pozycji gazu, biegu i obciążenia. W montażu warto zachować moment odpuszczenia. [Zadanie #133](https://github.com/karllondor/Nitro-Wheelz-/issues/133)

**Punkt wyjścia.** W QA v0.1.69 silnik STOCK pojawia się na biegu jałowym. Plik `before-stock.wav` pochodzi sprzed podłączenia panelu. Wszystkie próbki pochodzą bezpośrednio z generatorów gry.

**Próba.** Pierwszy panel miał jeden wspólny poziom odsłuchu. Na wcześniejszym oryginale 720 × 1280 widać napis COMPARISON LEVEL. W aktualnym panelu poziom można zapamiętać dla każdego silnika. Wszystkie nagrania mają korektę 0 dB.

**Gotowe ujęcia.** `panel-audio.png` pokazuje panel nad nadal dostępnymi pedałami, a `panel-graphics.png` rozróżnia chmury zmieniane od razu i ustawienia następnego ładowania. Oba aktualne ujęcia mają 1080 × 1920 i pochodzą z Godota na Linuksie. Do porównania użyj trzech plików `trace-*.wav` po 5 s. Trzy pliki `start-*.wav` po 2 s pokazują osobno rozruch lub wejście na jałowe obroty. Oryginały są stereofoniczne, PCM 16-bit, 22 050 Hz.

**Stan odbioru.** Kod oczekuje na przegląd. Odsłuch Karlla i próba na fizycznym Androidzie pozostają otwarte. Manifest zawiera nazwy, warunki, identyfikatory Drive i sumy SHA-256 dziesięciu oryginałów. [Prywatne źródła](https://drive.google.com/drive/folders/1eJ8MC4w7CPaOhNjtJM-ACjirPBvGX-8k) · [Draft PR gry](https://github.com/karllondor/Nitro-Wheelz-/pull/135)
