# Dev Log · od pierwszego zapłonu do biegu jałowego

6 grudnia 2026 · Issue 109 · eksperyment na osobnej gałęzi

Właściciel zauważył, że po usunięciu części szumu na idle łatwiej usłyszeć silnik. Pozostał cyfrowy charakter rozruchu. Bazą do próby były dwa auta A86 ze wspólnego checkpointu PR #123. Oba odtworzenia zaczerpnęły z gry te same profile i polecenia gazu.

Pierwsza próba zastąpiła wspólną kopertę banku osobnym przebiegiem wypływu dla każdego cylindra. Mimo podobnej energii na wejściu do kolektora wydech KITSUNE oddał o 3,31 dB głośniejsze idle. Również 13B przekroczył dotychczasowy próg szczytowy gry. Szerszy przebieg przy małej prędkości usunął to przekroczenie. W osobnej próbie rozrusznik dostał wał napędzany silnikiem elektrycznym, a pierwsze spalania zaczęły go rzeczywiście przyspieszać. Do końcowej wersji trafiło pobudzenie obudowy wynikające ze zmian siły na zębach i szczotkach.

Do odsłuchu przygotowano po osiem krótkich prób na auto. Każdy plik zawiera A, przerwę i B. W osobnej mapie zapisano kolejność i wzmocnienie. Surowe pliki zawierają także wcześniejsze eksperymenty, dzięki czemu można sprawdzić, co zmieniło się po każdej próbie. Telefon pozostaje miejscem decyzji o brzmieniu i wydajności. Wynik oceny właściciela jest otwarty.

[Odsłuch](LISTEN.md) · [Manifest materiałów](media-manifest.json) · [Szczegóły prób i testów](README.md)
