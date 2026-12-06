# Jeden tor, cztery pory dnia

- Story ID / rewizja — `2026-12-06-pr-116-four-skies` / `v001`
- Seria i filar — Dev Log / Drift
- Producent — agent Codex. Backfill przygotował `gpt-6.2-sol`.
- CONTENT_PLAN — pokazać tę samą scenę na Fuji w czterech porach dnia i udokumentować, co się zmieniło po pierwszym przeglądzie chmur. Plan odtworzony z briefu i istniejących testów Task 01.
- Workflow — 2.1, kanoniczny `main` @ `3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`. [Instrukcja](https://github.com/karllondor/Nitro-Wheelz-/blob/3582a3e3307eaa48db19a7dd3d1ab9b8fb166835/docs/content-lab/MEDIA_WORKFLOW.md)
- Zadanie — Task 01, w tym dopracowanie 01B. HEAD `62801cefe0470e372406e7dbbbd3893d44c0f6ec`. [Issue #110](https://github.com/karllondor/Nitro-Wheelz-/issues/110) · [PR #116](https://github.com/karllondor/Nitro-Wheelz-/pull/116)
- Data ujęć — 5 grudnia 2026. Data paczki — 6 grudnia 2026. Strefa — Europe/London (UTC w grudniu).
- Funkcja — zaimplementowana na gałęzi PR. Test właściciela — oczekuje na potwierdzenie. Publikacja odcinka — draft.
- Materiały — **READY_FOR_EDIT**. [Manifest](manifest.json) · [Prywatny folder źródeł PR #116](https://drive.google.com/drive/folders/1OQSNTydNdzUdH-AlPavtdL9NBHuVI-i-)

## Cel

Gracz ma widzieć czytelną zmianę od chłodnego świtu przez niebieskie popołudnie po ciepły zachód i granatową noc. Ruch chmur ma być widoczny również na drodze, gdzie w dzień ich cienie przesuwają się zgodnie z niebem.

## Przebieg

| Etap | Co pokazał materiał | Obserwacja i decyzja |
| --- | --- | --- |
| BEFORE | Klatki Fuji i Touge z bazowego kodu `7eeff8d`. | Punkt odniesienia dla czterech presetów obejmował wygląd nieba, światło na asfalcie oraz koszt renderowania. |
| ATTEMPT | Pierwsze niebo z PR przy `9557ad7` miało ruchome chmury i oddzielny stały wkład nieba do oświetlenia. | Pierwszy pomiar na rendererze programowym wskazał wzrost mediany o 26,7%. W zleceniu 01B właściciel poprosił o delikatniejszy róż świtu, większe zróżnicowanie chmur, zbadanie różowej strefy i przełącznik chmur. |
| ATTEMPT | Klatki `6faac2d` z pierwszej próby zagęszczania i cieniowania chmur przez wypieczoną teksturę. | Dwie niezależnie przesuwane warstwy korzystają z dwóch odczytów tekstury na piksel zamiast czterech. Cień nadal wykorzystuje głębokość sceny, dzięki czemu trafia w widoczną powierzchnię. |
| PROOF | W kadrze świtu wyłączono na próbę mesh malowania drogi. | Mesh odpowiadał za 99,75% pikseli wybranych przez maskę różu. To strefa punktacji FLICK. Złagodzono oświetlenie świtu, zachowując kolor i zasady strefy. |
| AFTER | Cztery dopracowane nieba z kodu `03f02e1`, do każdego para ON/OFF. | Świt jest spokojniejszy, a dzień i złota godzina zachowują swój charakter. Noc pokazuje księżyc, gwiazdy i czytelne światło auta. |
| PROOF | Pięć klatek obserwowanych przez minutę, 11 próbek cieni i test lamp na Park. | Chmury zmieniały położenie, a kierunkowa maska cieni DAY zachowała 99,86% pokrycia. Ze światłami Task 04B asfalt był jaśniejszy w trybie AUTO niż OFF na wszystkich pięciu odległościach 8–24 m. |

Chronologię i pomiary potwierdza zapis Task 01/01B. [Pierwsze wdrożenie](https://github.com/karllondor/Nitro-Wheelz-/blob/9557ad7a545e3cf1a6fb8c60a3e01a9318a14237/docs/dev/handoffs/v0167-task01-sky-atmosphere.md) · [Polerowanie i pomiary](https://github.com/karllondor/Nitro-Wheelz-/blob/62801cefe0470e372406e7dbbbd3893d44c0f6ec/docs/dev/handoffs/v0167-task01b-atmosphere-polish.md) · [Porównanie lamp](https://github.com/karllondor/Nitro-Wheelz-/pull/117#issuecomment-7441187250)

## Wynik

W dwóch blokach pomiarowych na Touge mediana wyniosła 312,85 ms dla bazy, 363,48 ms dla pierwszego stanu PR, 344,48 ms po polerowaniu z chmurami i 331,23 ms po ich wyłączeniu. Polerowanie obniżyło medianę o 5,2% względem pierwszego PR, przy koszcie 10,1% względem bazy. To pomiar Godot 4.7.2 w GL Compatibility na programowym Mesa llvmpipe, przy 960 × 540 i ustawieniu HIGH. Brak pomiarów z fizycznego telefonu i sprzętowego GPU. [Surowe pomiary i warunki](https://github.com/karllondor/Nitro-Wheelz-/blob/62801cefe0470e372406e7dbbbd3893d44c0f6ec/docs/dev/handoffs/v0167-task01b-atmosphere-polish.md#software-rendering-measurements)

## Dla Dotka

Hook do spróbowania — **„Jedna trasa, cztery nieba”**. Zacznij od porównania świtu w tej samej kamerze. Pokaż cztery horyzonty Fuji, a na koniec użyj pary DAY ON/OFF. Alternatywny punkt końcowy to noc z księżycem i reflektorami. Plansze z podpisami są podglądami, a w montażu można użyć pojedynczych klatek PNG.

| Ujęcie | Wybrane źródło |
| --- | --- |
| Fuji przed zmianą | `nw-pr116__before__fuji-horizon-dawn-original__v001` |
| Pierwszy świt z chmurami | `nw-pr116__attempt__fuji-horizon-dawn-first-pr__v001` |
| Świt po korekcie | `nw-pr116__after__fuji-horizon-dawn-clouds-on__v001` |
| Dzień z chmurami / bez | `nw-pr116__after__fuji-horizon-day-clouds-on__v001` / `nw-pr116__proof__fuji-horizon-day-clouds-off__v001` |
| Noc z księżycem | `nw-pr116__after__fuji-horizon-night-clouds-on__v001` |

W archiwum jest seria pięciu klatek w odstępach około 15 s i pochodna WebP. Zachowało się też 12 natywnych ujęć pionowych 390 × 844 na GLES. Ciągłe nagranie 60 s, źródło 1080p, klipy 5–10 s, ścieżka audio konkretnego testu i nagranie właściciela mają status `missing`. Pochodna stanowi materiał poklatkowy. Wcześniejsze użycie i identyfikator odcinka pozostają nieznane.

## Pochodzenie i dostarczenie

Pojedyncze PNG pochodzą z oryginalnych prób z 5 grudnia. Backfill kopiuje je bajt w bajt. Commit archiwum `62801ce` zawiera dokumentację i pochodną sekwencji WebP, a manifest wskazuje oddzielne SHA pokazanego kodu. Próba Park celowo łączy dwa stany atmosfery z tą samą wersją lamp Task 04B. Każdy plik ma rozmiar, SHA-256 i własny zapis pochodzenia.

W folderze PR zweryfikowano 137 plików dla 141 pozycji (138 źródeł i 3 pochodne). Dla każdego porównano ID, folder, nazwę, rozmiar i SHA-256 zwrócony przez Drive. Cztery pary ON/OFF o identycznych bajtach wskazują te same pliki. Po pełnym odczycie folderu sekwencję WebP powiązano ze starszą kopią o tym samym SHA-256. Pełna lista znajduje się w manifeście.
