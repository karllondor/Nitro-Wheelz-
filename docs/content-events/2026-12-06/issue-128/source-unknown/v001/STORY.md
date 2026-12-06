# Wynik eventu znikał po ukończeniu przejazdu

- Story ID / revision: `issue-128-event-results-persistence` / `v001`.
- Seria: Dev Log. Producent manifestu: agent, GPT-6 Astra Pro. Źródło kadru before: Karll.
- Zadanie: [#128](https://github.com/karllondor/Nitro-Wheelz-/issues/128), [PR #129](https://github.com/karllondor/Nitro-Wheelz-/pull/129).
- Kandydat: `fa75cee7ed5f8522202d52092fe3da41f8f7eaea`, drzewo `1bd091aed6465f309ba2926ea9c5e6a6a3f75710`, wersja 0.1.69 / code 69.
- WORKFLOW_REF: `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, workflow 2.1.
- CONTENT_PLAN: zachować rzeczywisty zrzut zgłoszonego błędu, diagnozę kodu, próby oraz dowód zapisu i odczytu po ponownym uruchomieniu. [Plan i raport wykonawcy](https://github.com/karllondor/Nitro-Wheelz-/blob/fa75cee7ed5f8522202d52092fe3da41f8f7eaea/docs/dev/handoffs/event-results-persistence-20261206-astra.md).
- CONTENT_STATUS: **CAPTURE_PENDING dla obrazu after**. Dwa oryginały before i rzeczywiste logi są zweryfikowane na Drive.
- Stan funkcji: **CODE_READY**, lokalne testy PASS; wspólne CI i Android preflight oczekują w chwili tego zapisu. Stan bieżący jest w PR. Fizyczny telefon po poprawce: **NOT RUN**.
- Data zgłoszenia: 6 grudnia 2026; dokładny czas wykonania zrzutu nieustalony. Zapis tego stanu: 6 grudnia 2026, 22:31 UTC / Europe/London.
- [Manifest](manifest.json). Unikalna paczka na `content-lab`; wspólny indeks pozostaje pod opieką kolektora.
- [Oryginał Karlla](https://drive.google.com/file/d/1YZKLPvALegnbVxrXuRfhOS5qTYlz1zqL/view?usp=drivesdk) · [Practice na trasie Karlla](https://drive.google.com/file/d/1nhMkJ9MZM44YNTra61jXt--JGrza1Rkr/view?usp=drivesdk) · [logi testów](https://drive.google.com/file/d/1vVabGWpWFlukFQfJIMITEOyKZbmBn3cM/view?usp=drivesdk) · [folder zadania](https://drive.google.com/drive/folders/1FharfL2voMKtgQqgX40boNdF56LFhIHU).

## Cel

Ukończony przejazd ma zostawić wynik, do którego gracz wróci także po zamknięciu i ponownym uruchomieniu gry — również dla eventów oraz tras tworzonych w edytorze.

## Rzeczywisty przebieg

| Etap | Obserwacja i decyzja | Dowód |
|---|---|---|
| Before / zgłoszenie Karlla | TERIJAKI, PRO EVENT, 3 okrążenia, 49 367 punktów. Ekran końcowy mówi „THIS RUN IS NOT SAVED”. Karll prosi o zapis na każdym rodzaju trasy. | `issue128-owner-event-unsaved-v001` |
| Diagnoza kodu | W bazie QA68 metoda `show_event` pomija `save_run` i nie otrzymuje ID trasy. Lista historii pomija wyniki tras nieobecnych już w katalogu. | [Kod QA68](https://github.com/karllondor/Nitro-Wheelz-/blob/7bf780e943a8c1af704bfe3e6259c77bb97f18d6/game/scripts/ui/race_results.gd) i raport wykonawcy. |
| Próby testów | Zachowano wcześniejsze nieudane porównania tablic danych, błąd brakującego klucza w próbnej konfiguracji eventu oraz późniejsze poprawione asercje pól. Zachowano też oczekiwane odmowy użycia niezabezpieczonej historii gracza. | Wczesne write/contract logs i guard logs w `issue128-diagnostic-logs-v001`. |
| After / testy automatyczne | Zapis ośmiu rzeczywistych scen wyścigu: cztery tryby × trasa otwarta/pętla. Powtórka, bankowanie, metadane, rozdzielenie trybów, błędy zapisu i wyłączenia przechodzą test. Osobny proces odczytuje historię i otwiera rekordy trasy tymczasowej z karty gracza. | `write-03.log`, `read-02-guard-positive.log`; oba PASS. |
| Kolejny feedback Karlla | Practice na własnej trasie MY TOUGE CIRCUIT również nie zapisuje: 20 681 punktów, 3:04.47, 3 okrążenia, sektory wyłączone. To drugi stan BEFORE, nie test niewydanego kandydata. | `issue128-owner-practice-unsaved-v001` |
| Próba capture | Lokalny Xorg nie mógł utworzyć gniazd nasłuchu. Żaden obraz after nie powstał. | `event-xorg.log`. |

Nie inscenizowano historycznego błędu. Kadr before pochodzi z rzeczywistego zgłoszenia. Nazwa pliku identyfikuje stały pakiet QA, ale dokładna wersja i SHA builda z telefonu pozostają nieustalone.

## Wynik kodu i granice testów

Wyniki standard/Practice/Club/Pro są zapisywane z prawdziwym ID trasy, nazwą, trybem, punktami, czasem, okrążeniami, kierowcą i autem. Historia pozostaje dostępna także po zniknięciu tymczasowej trasy. Zapis sprawdza rzeczywisty sukces operacji; nie nadpisuje uszkodzonej wcześniejszej historii. Zasady gwiazdek i wyłączenia sesji diagnostycznych/LAN pozostają zachowane. [Dokładny zakres zmiany i testy](https://github.com/karllondor/Nitro-Wheelz-/blob/fa75cee7ed5f8522202d52092fe3da41f8f7eaea/docs/dev/handoffs/event-results-persistence-20261206-astra.md).

Raport tego samego drzewa kandydata odnotowuje również dziesięć istniejących testów regresji, 9 testów Python, 14 testów kanału wydania oraz import Godot 4.7.2: PASS. Prywatny ZIP obejmuje 12 wskazanych logów zadania, a nie pełny eksport wszystkich logów CI. W szczególności wynik testu bez interfejsu graficznego na Linuxie nie zastępuje akceptacji telefonu, pomiaru FPS ani obrazu poprawionego ekranu.

Wyniki 49 367 i 20 681 punktów ze zgłoszeń nie zostały przedstawione jako odzyskane. Poprawka zapisu przyszłych ukończonych przejazdów nie dowodzi odzyskania starego niezapisanego przejazdu.

## Pochodzenie i jakość

Oryginał Karlla to JPEG 691 × 1536, 60 874 bajty, bez EXIF. Zachowano pełne bajty i nazwę pliku; nie wykonano cropu, skalowania ani ponownego kodowania. Biały samochód w banerze wyników nie stanowi dowodu, jakim samochodem wykonano przejazd.

SHA-256 oryginału: `1fbf02ef6f5d35437dc7a5c5f62b12d7ed96e5fb1ef663b84c0b515266472a66`.
Drive file ID: `1YZKLPvALegnbVxrXuRfhOS5qTYlz1zqL`; folder właściciela `1yEbtdhX9siVdLzMh4Eqo9z-Y331gxxJc`. Upload: `2026-12-06T22:19:53.340Z`, co nie oznacza czasu wykonania zrzutu.

ZIP logów to 15 467 bajtów; przechowuje oryginalne pliki tekstowe bez zmian, README i sumy kontrolne każdego logu. SHA-256 ZIP: `47fd246c5fdaca14a6ac4ff64228aa84337a124d2b831838d2d858ede6ca09a1`. Drive file ID: `1vVabGWpWFlukFQfJIMITEOyKZbmBn3cM`; folder zadania `1FharfL2voMKtgQqgX40boNdF56LFhIHU`. Upload: `2026-12-06T22:29:28.650Z`.

Dla wymienionego zrzutu Pro i ZIP odczyt metadanych po uploadzie potwierdził nazwę, folder, rozmiar oraz zgodność SHA-256. ZIP i sumy jego oryginalnych logów sprawdzono także lokalnie. Wcześniejsze próby WIP nie mają osobnych zachowanych commitów; manifest nie przypisuje ich fałszywie do końcowego SHA.

Drugi oryginał Karlla (Practice): JPEG 691 × 1536, 55 394 bajty, bez EXIF; zachowane bajty i pierwotna nazwa. SHA-256: `c64b06ee93f5d499bdbaf11ec8e3a51f17ece1a4483a032ba66c54eeca449b2d`. Drive file ID `1nhMkJ9MZM44YNTra61jXt--JGrza1Rkr`, ten sam folder właściciela; upload `2026-12-06T22:31:39.826Z`. Metadane i SHA-256 po uploadzie zgodne z oryginałem. Dokładny build i czas capture nadal nieustalone.

## Dla Dotka

Proponowany hook: „Przejechałem trzy okrążenia. Dlaczego gra nie zachowała wyniku?”

Dostępna część historii: rzeczywisty ekran zgłoszenia, diagnoza oraz potwierdzone w logach wyniki naprawy. Logi służą weryfikacji narracji; nie są filmem z gry. Pełne pokazanie różnicy wymaga kadru zapisanego eventu i historii po ponownym uruchomieniu. Nie tworzyć pozornej pary matched Before/After z różnych przejazdów i nie nazywać logów nagraniem after.

Wcześniejsze użycie: **unknown**, rejestru publikacji nie sprawdzano. Nie zarezerwowano ani nie opublikowano odcinka. Nie utworzono nowego collectora ani harmonogramu.

## Braki

- Rzeczywisty obraz after: lokalny capture zablokowany na uruchomieniu serwera Xorg.
- Fizyczny Android: aktualizacja, pełne zamknięcie/uruchomienie gry i akceptacja właściciela.
- Dokładna identyfikacja pierwotnego builda ze zrzutu.

Kolejny capture: wynik eventu z komunikatem zapisu, następnie historia po restarcie aplikacji, z dokładnym buildem i urządzeniem. Nowe materiały powinny mieć własne asset IDs oraz nową rewizję manifestu. Stan materiałów, testów, integracji QA i publikacji Dev Log pozostaje rozdzielony.
