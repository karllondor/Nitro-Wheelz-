# Wyniki eventów: CI wykryło jeszcze zbyt wysoki przycisk rekordów

- Story ID / revision: `issue-128-event-results-persistence` / **v002**.
- Seria: Dev Log. Producent opisu: agent, GPT-6 Astra Pro.
- Zadanie [#128](https://github.com/karllondor/Nitro-Wheelz-/issues/128) · [PR #129](https://github.com/karllondor/Nitro-Wheelz-/pull/129).
- Ta rewizja zastępuje [manifest v001](../v001/manifest.json), zachowując poprzednią paczkę i wszystkie oryginalne źródła.
- WORKFLOW_REF: `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, workflow 2.1, odczytany ponownie przed pracą.
- CONTENT_PLAN: zachować nową rzeczywistą porażkę CI, jej lokalne odtworzenie i wynik niezmienionego testu po minimalnej poprawce.
- CONTENT_STATUS: **CAPTURE_PENDING** dla obrazu after. Dostępne są dwa oryginalne zgłoszenia właściciela i pełne logi; logi nie są obrazami before/after.
- Nowy kandydat: `42ec4cb161d1bc07722a9dd4bb96e68608bb4d54`, drzewo `e10fce8054dba0c18e8bb0b8d69b8d2779ec6b1f`.
- Stan zapisany 6 grudnia 2026, 22:45 UTC / Europe/London: lokalny test układu **PASS**, pełne CI nowego kandydata **PENDING**, fizyczny telefon po poprawce **NOT RUN**.
- [Manifest v002](manifest.json) · [nowe logi](https://drive.google.com/file/d/1KqjOKsljfD2zuPSLRin6fbWL81mQ1Z-E/view?usp=drivesdk) · [folder dowodów](https://drive.google.com/drive/folders/1FharfL2voMKtgQqgX40boNdF56LFhIHU).

## Cel dla gracza

Ukończony event ma zachować wynik, a rekordy własnej lub tymczasowej trasy mają pozostać dostępne po restarcie. Dostęp do historii musi też mieścić się w małym oknie.

## Co pozostało z pierwszej rewizji

Karll pokazał dwa ukończone przejazdy z komunikatem „THIS RUN IS NOT SAVED”: PRO / TERIJAKI / 49 367 punktów oraz PRACTICE / MY TOUGE CIRCUIT / 20 681 punktów. Ich oryginały i wcześniejsze logi pozostają bez zmian. [Pełna pierwsza historia](../v001/STORY.md).

Lokalne testy zapisu i odczytu historii przeszły. Pierwszy kandydat `fa75cee7ed5f8522202d52092fe3da41f8f7eaea` przeszedł również [Android API35/API36 preflight](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47710244933), [foundation](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47710244954) i [desktop](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47710244934). Są to wyniki tego wcześniejszego SHA. Nie przenosimy ich automatycznie na nowy commit.

## Nowa próba i poprawka

| Etap | Rzeczywisty wynik | Dowód |
|---|---|---|
| Pełne CI pierwszego kandydata | Godot zatrzymał się na `ui_desktop_layout_test`. Przy 800 × 600 przycisk RECORDS przy niedostępnej historycznej trasie miał 121 jednostek UI wysokości, powyżej niezmienionego limitu 115,2. | [Nieudany run 47710245037](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47710245037). |
| Lokalne odtworzenie | Ten sam błąd wysokości został odtworzony w istniejącym scenariuszu profilu `qa_local_only`. | `before/ui_desktop_layout_test.log` — FAIL, 234 bajty. |
| Korekta | Przycisk został wyśrodkowany pionowo w wyższym wierszu. Zachowano jego minimalny rozmiar i tekst statusu trasy. Jedyna zmiana produkcyjna to `Control.SIZE_SHRINK_CENTER`; test pozostał niezmieniony. | [Dokładna różnica commitów](https://github.com/karllondor/Nitro-Wheelz-/compare/fa75cee7ed5f8522202d52092fe3da41f8f7eaea...42ec4cb161d1bc07722a9dd4bb96e68608bb4d54). |
| Lokalny test po zmianie | Niezmieniony test przechodzi sześć rozmiarów okna × PC/Web: osiem stron, pause i garage, limity kontrolek i czcionek, widoczność BACK, kliknięcia i fokus klawiatury. | `after/ui_desktop_layout_test.log` — PASS, 683 bajty. |
| Następna bramka | Nowy commit ma własne uruchomienie CI. Ta paczka nie deklaruje jeszcze jego pełnego PASS. | Bieżący stan w [PR #129](https://github.com/karllondor/Nitro-Wheelz-/pull/129). |

To był błąd układu interfejsu ujawniony po dodaniu widocznych rekordów historycznych. Nie ukryto nieudanego testu i nie podniesiono limitu wysokości. [Raport wykonawcy dla nowego SHA](https://github.com/karllondor/Nitro-Wheelz-/blob/42ec4cb161d1bc07722a9dd4bb96e68608bb4d54/docs/dev/handoffs/event-results-persistence-20261206-astra.md).

## Źródła zachowane bez duplikowania

| Asset ID | Dostępny plik | Znaczenie |
|---|---|---|
| `issue128-owner-event-unsaved-v001` | [Oryginał Pro](https://drive.google.com/file/d/1YZKLPvALegnbVxrXuRfhOS5qTYlz1zqL/view?usp=drivesdk) | Zgłoszenie właściciela; build nieustalony. |
| `issue128-owner-practice-unsaved-v001` | [Oryginał Practice](https://drive.google.com/file/d/1nhMkJ9MZM44YNTra61jXt--JGrza1Rkr/view?usp=drivesdk) | Zgłoszenie na własnej trasie; build nieustalony. |
| `issue128-diagnostic-logs-v001` | [Pierwsze 12 logów](https://drive.google.com/file/d/1vVabGWpWFlukFQfJIMITEOyKZbmBn3cM/view?usp=drivesdk) | Próby zapisu/odczytu, wcześniejsze porażki, kontrole bezpieczeństwa i nieudany Xorg. |
| `issue128-profile-layout-logs-v001` | [Nowe dwa logi](https://drive.google.com/file/d/1KqjOKsljfD2zuPSLRin6fbWL81mQ1Z-E/view?usp=drivesdk) | Lokalne FAIL → PASS testu układu. Pełne pliki tekstowe, bez obrazów. |

Pierwsze trzy pliki i ich Drive IDs są ponownie wskazane, bez ponownego uploadu. Nowy ZIP jest bezstratny, ma **2 076 bajtów** i SHA-256 `f56b8e6ba8bd4f18bce642bd0f4d37d3b027032b77abc64901de4855fda07679`. Po uploadzie sprawdzono jego nazwę, folder, rozmiar oraz identyczny SHA-256 z Drive. ZIP przeszedł kontrolę integralności, a oba spakowane logi zachowały swoje oryginalne sumy.

- Before log: `ff5d1a04fe883deb4d14150e3ad9d7f947a937992697da5c2e4a20edb35cd51d`.
- After log: `ab5d7293a9dca8cf87369d80696c242b2b4704c010e7fedd196c09b26467c0e0`.
- Drive file ID: `1KqjOKsljfD2zuPSLRin6fbWL81mQ1Z-E`.
- Upload: `2026-12-06T22:45:16.325Z`. To czas transferu, nie ustalony czas wykonania każdego testu.

## Dla Dotka i granice dowodów

Historia zyskała rzeczywisty etap: zapis już przechodził testy, lecz pełniejsze CI znalazło problem w małym oknie. Logi pozwalają poprzeć taką narrację, lecz nie mogą udawać filmu z interfejsu. Oryginalny zrzut Pro lub Practice może ilustrować zgłoszenie; do pokazania samego zmniejszonego przycisku nadal brakuje prawdziwego obrazu po poprawce.

**Braki pozostają jawne:** obraz after (lokalny Xorg wcześniej nie otworzył gniazd), akceptacja fizycznego telefonu i dokładne SHA pierwotnych screenshotów. Żaden dawny niezapisany wynik nie jest przedstawiony jako odzyskany. Brak rezerwacji lub publikacji odcinka; nie modyfikowano wspólnego indeksu ani harmonogramu.

Nowe źródła wizualne powinny mieć własne asset IDs i kolejną rewizję manifestu. Stan pełnego CI sprawdza się dla aktualnego SHA w PR, niezależnie od gotowości materiałów.
