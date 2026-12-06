# Nitro Wheelz — Content Lab / Dotek v1

Stan: 6 grudnia 2026. Właściciel: Karll. Język materiałów: angielski; język planowania: polski.

## Cel

Każdy dzień pracy nad grą ma zostawić materiał, z którego Dotek potrafi samodzielnie wybrać historię, napisać narrację i zmontować czytelny film na telefon. Filary: **Collect · Drift · Unlock · Create**. W centrum jest mobilna gra arcade drift, pasja do samochodów i decyzje twórcy. AI jest częścią sposobu pracy.

Ten katalog zawiera przygotowany standard, przykłady i instrukcje wdrożenia. **Obecność dokumentów nie oznacza działającego kolektora, podłączonego renderera ani uruchomionego harmonogramu.** Nie zmienia instrukcji agentów pracujących na innych gałęziach. O stanie wdrożenia informuje sekcja na końcu.

## Czytaj w tej kolejności

1. [STYLE_GUIDE.md](STYLE_GUIDE.md) — wygląd i rytm filmów.
2. [SOURCE_INDEX.md](SOURCE_INDEX.md) — istniejące galerie, proces A86 i replay.
3. [AGENT_CAPTURE_TASK.md](AGENT_CAPTURE_TASK.md) — gotowa instrukcja dla agentów programistycznych i 3D.
4. [DOTEK_DAILY_BRIEF.md](DOTEK_DAILY_BRIEF.md) — gotowa instrukcja dla Dotka i codzienny przebieg.
5. [PROJECT_STORY.md](PROJECT_STORY.md) — historia założyciela, potwierdzone daty i scenariusz.
6. [episodes/WEEKEND_V2.md](episodes/WEEKEND_V2.md) — scenariusz, shot list i narracja weekendowa.
7. [AUDIT_2026-12-06.md](AUDIT_2026-12-06.md) — diagnoza dostarczonego filmu.
8. [RENDERING_AND_SKILLS.md](RENDERING_AND_SKILLS.md) — eksport, Ubuntu, Godot, JSON i skills.

## 1. Materiał powstaje podczas pracy

Agent zapisuje **zdarzenie**, nie wyłącznie końcowy screenshot. Minimalna paczka odpowiada na sześć pytań:

1. Co chcieliśmy osiągnąć i co ma z tego gracz?
2. Jak wyglądało to przed zmianą?
3. Co zrobiliśmy i co rzeczywiście nie zadziałało?
4. Jaką decyzję podjął Karll lub agent i dlaczego?
5. Jaki jest obecny wynik, pokazany w obrazie lub dźwięku?
6. Co nadal pozostaje niezweryfikowane i jaki jest kolejny krok?

Każda istotna próba ma osobny zapis z datą, źródłowym commitem i materiałem. Odrzuconego wyniku nie zastępujemy poprawionym pod tą samą nazwą. Nie aranżujemy błędów dla filmu.

**Przykład A86:** model źródłowy → pierwsza uproszczona wersja odrzucona wizualnie → odbudowa z wypaloną teksturą → poprawka szyb → ujęcie w Godot. Jest to historia decyzji, a nie pięć losowych renderów. Przyczynę każdej różnicy potwierdzamy w notatce technicznej.

## 2. Gałąź i współpraca agentów

`content-lab` jest wspólnym katalogiem redakcyjnym. Kod gry i jego integracja nadal mają własne gałęzie oraz reguły QA.

**Nie każemy wszystkim agentom równocześnie zmieniać jednego indeksu.** Każdy agent zapisuje swoją paczkę w gałęzi bieżącego zadania, w niepowtarzalnym katalogu:

`docs/content-events/YYYY-MM-DD/task-NNN/source-SHA/`

Paczka obejmuje `STORY.md`, manifest i odnośniki do materiałów. SHA identyfikuje kod/asset, który faktycznie nagrano; nie musi być commitem późniejszego dokumentu. Przy lokalnym WIP trzeba to jawnie zaznaczyć, zamiast podpisywać materiał czystym SHA.

Jeden kolektor zbiera nowe paczki na `content-lab`, aktualizuje indeks i rejestr użytych ujęć. Integruje wyłącznie dokumenty oraz dozwolone materiały, nie całe gałęzie z kodem. Przed zapisem pobiera aktualny head. W razie równoległego zapisu ponownie odczytuje head i scala nowe wpisy. Bez force-push i bez nadpisywania cudzych danych.

To **projekt procesu do wdrożenia**. Docelowo agent ma tylko dopisać krótki opis i uruchomić istniejący capture. Indeksowanie, parametry plików i kontaktówki powinny powstawać automatycznie.

## 3. GitHub jako punkt wejścia

W Git przechowujemy historie, manifesty, małe podglądy, indeks galerii, projekty/JSON montażu oraz raport publikacji. Materiały główne zachowujemy w trwałym magazynie dostępnym dla Dotka; możliwy jest Git LFS po sprawdzeniu limitów i dostępu.

Jeżeli Karll chce także pliki wideo na GitHubie, dobieramy LFS lub osobną dystrybucję plików. Nie dodajemy codziennie wszystkich masterów MP4 i sekwencji PNG do zwykłej historii repo. Osobna gałąź nie jest osobnym magazynem danych ani zmianą widoczności repo.

Manifest wskazuje stały identyfikator lub adres pliku oraz SHA-256. Wygasający adres pobrania i ścieżka istniejąca wyłącznie na jednym komputerze nie są wystarczającym źródłem dla agenta w chmurze. Rejestr może przechowywać identyfikator zasobu wymagającego autoryzacji, ale nie tokeny ani podpisane adresy.

Źródło zasad rozmiaru: [GitHub — large files](https://docs.github.com/en/repositories/working-with-files/managing-large-files/about-large-files-on-github).

## 4. Paczka materiałów

Podstawowe ujęcia dla widocznej zmiany:

| Ujęcie | Cel | Format |
|---|---|---|
| Before | Pokazać punkt wyjścia | 1:1 / 9:16; ta sama kamera co After |
| Attempt / failed | Pokazać rzeczywistą nieudaną próbę, jeżeli była | Zbliżenie problemu + krótki opis |
| After | Pokazać aktualny wynik | 1:1 / 9:16, porównywalne światło i kamera |
| Proof | Pokazać zmianę w użyciu | 6–10 s 9:16, bez napisów montażowych |

Nie wszystkie zadania wymagają czterech plików. Dla małej poprawki wystarczy para Before/After i pięć zdań. Dla zmiany dźwięku ważniejsze jest porównanie WAV/MP4 przy takim samym RPM, obciążeniu i głośności. Jeżeli nie było błędu, nie dopisujemy etapu failed.

Surowy klip ma zwykle **6–10 sekund, łącznie z około sekundą zapasu na początku i końcu**. Dotek używa z niego najczęściej 1–4 sekund. Każdy klip ma pokazywać jedno konkretne zjawisko.

Format nie gwarantuje kadru: auto musi być duże, koło widoczne, a różnica łatwa do wskazania. Zachowujemy oryginały bez napisów, plansz i muzyki. Oddzielny montaż robi Dotek.

## 5. Statusy, których nie wolno mieszać

| Stan | Co można powiedzieć |
|---|---|
| Plan | „Chcemy spróbować…” |
| Eksperyment / lab | „Testujemy…” |
| Implementacja na gałęzi | „To działa w tej wersji testowej…” — tylko w zakresie dowodu |
| Merge do QA | „Zmiana trafiła do wersji QA…” |
| Test właściciela | „Sprawdziłem to na telefonie…” — z rzeczywistym nagraniem/wynikiem |
| Wydanie | „Ta wersja jest dostępna…” — z potwierdzonym wydaniem |

Status techniczny i status publikacji są osobnymi polami. Film o nieudanej próbie może być gotowy do publikacji, choć funkcja nadal nie jest ukończona. Render Godot offline może pokazać wygląd, ale nie dowodzi liczby FPS na telefonie.

Zestaw siedmiu zadań nie oznacza siedmiu wydanych aktualizacji. Liczby w hooku muszą mieć potwierdzenie w zakresie danego odcinka.

## 6. Codzienny przebieg

Proponowane okno redakcyjne: **wieczorem, około 20:30 Europe/London**. To ustawienie robocze, nie deklaracja najlepszej godziny publikacji. Najpierw trzeba odczytać istniejące zadania Dotka i zaplanowane posty, aby uniknąć duplikatu.

1. Odczytaj nowe zdarzenia od ostatniego przetworzonego SHA, aktualne PR i stan QA; nie polegaj wyłącznie na `main` albo starym README.
2. Wybierz jedną historię z czytelnym obrazem, decyzją i efektem dla gracza.
3. Jeżeli nie ma nowej historii, użyj nieopublikowanego materiału z kolejki lub przygotuj krótki szkic. Nie wymuszaj publikacji powtórki.
4. Dopasuj każdą kwestię narratora do konkretnego asset ID. Najpierw dowód, potem scenariusz.
5. Zmontuj film, wyeksportuj master oraz lekki podgląd i sprawdź wynik.
6. Publikuj przez istniejący, autoryzowany workflow Dotka w zakresie ustalonej autonomii. Zmiana narzędzia lub błędna konfiguracja nie uzasadnia dublowania postów.
7. Zapisz identyfikator publikacji i wynik. Po timeout sprawdź, czy post już istnieje, zanim ponowisz upload.
8. Następnego dnia odczytaj dostępne wyniki i wybierz jedną zmianę do kolejnego testu.

## 7. Rola człowieka

Karll daje feedback wtedy, gdy pojawia się nowa decyzja artystyczna lub materiał nie ma jednoznacznego kontekstu. Agent nie powinien pytać o rutynowe kadrowanie, istniejący font, ponowne użycie zatwierdzonego szablonu ani publikowanie już objęte wcześniejszą zgodą.

Feedback z testów gry staje się wydarzeniem w historii: co zauważył właściciel, jaka była próba, co poprawiono i co jeszcze nie jest gotowe. To ogranicza potrzebę osobnego opowiadania Dotkowi całego dnia.

## 8. Rejestr powtórek i wyniki

Każdy opublikowany odcinek powinien zapisać: `episode_id`, temat, hook, asset IDs, zakresy klipów, SHA-256 źródeł i eksportu, platformę, post ID/URL, czas publikacji i status. Jedną osobą zapisującą do wspólnego rejestru jest kolektor/publisher.

SHA-256 wykrywa identyczne pliki, ale nie rozpoznaje tego samego ujęcia po innym kodowaniu. Do tego potrzebne są ID ujęcia, zakresy czasu źródła i ewentualnie podobieństwo obrazu. Zmiana cropu lub zoomu nie czyni zdjęcia nowym materiałem.

W pilotażu porównujemy materiały po zbliżonym czasie od publikacji. Interesują nas m.in. średni czas oglądania względem długości filmu, ukończenia (gdy dostępne), udostępnienia, zapisy i obserwacje przypisane do posta. Jeśli dana metryka nie jest dostępna, oznaczamy to wprost. Nie obiecujemy viralowości na podstawie samego montażu.

## Stan wdrożenia tego pakietu

- Przygotowane: zasady, diagnoza, historie, scenariusze, przykładowy manifest, indeks istniejących źródeł.
- Do wykonania przez agenta wdrożeniowego: podpięcie capture hook do aktywnego workflow, renderer/template, kolektor, trwały magazyn masterów i rejestr publikacji.
- Do wykonania w zadaniu Dotka: odczyt istniejących harmonogramów, zastosowanie briefu i uruchomienie codziennego przebiegu.
- Te dokumenty nie zmieniają gry, aktualnego release ani zakresu istniejących zgód.
