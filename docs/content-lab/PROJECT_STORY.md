# Nitro Wheelz — historia projektu

Stan źródeł: **6 grudnia 2026**. Dokument dla Dotka i agentów przygotowujących content.

Historia osobista pochodzi z wypowiedzi Karlla. Historia prac pochodzi z repozytorium i wskazanych PR. Teksty narracji poniżej są propozycjami redakcyjnymi; nie są stenogramem ani dodatkowym źródłem faktów. Nazwa Nitro Wheelz pozostaje nazwą roboczą projektu, dopóki właściciel nie zatwierdzi zmiany.

## 1. Historia Karlla — wersja narracyjna do adaptacji

Pierwszy samochód kupiłem, kiedy miałem czternaście lat. To była Łada. Kiedy dziś pracuję nad Nitro Wheelz, właśnie od niej zaczyna się moja historia. Od prawdziwego samochodu i pasji, która nadal wpływa na to, co chcę tworzyć. Sama informacja, że robię grę, nie opowiada jeszcze, dlaczego samochody i drifting są dla mnie tak ważne.

Jako dziecko marzyłem też o własnym torze wyścigowym. To marzenie ma dzisiaj konkretny związek z projektem: chcę tworzyć miejsce, w którym można wybrać samochód, pojechać, spróbować kolejnego zakrętu i wrócić po lepszy przejazd. A potem zbudować własną trasę. Tworzenie gry stało się moim sposobem powrotu do tej pasji i nadania jej nowej formy.

Nitro Wheelz rozwijam jako mobilną grę arcade drift w Godot. Zależy mi na emocjach jazdy, charakterze samochodów i przyjemności kolekcjonowania. Chcę, żeby każde auto miało swój wygląd i żeby sama ochota na kolejny przejazd była dobrym powodem do uruchomienia gry. Ważna jest dla mnie również możliwość tworzenia: tor nie musi być tylko gotowym miejscem wybranym z listy.

Tę wizję porządkują cztery słowa: Collect, Drift, Unlock, Create. Kolekcjonuj samochody. Driftuj i poznawaj ich zachowanie. Odblokowuj kolejne możliwości. Twórz własne trasy. Te filary pomagają mi podejmować decyzje o projekcie i opowiadać o nim tak, żeby widz rozumiał, po co powstaje dana funkcja. To kierunek gry; stopień ukończenia każdej funkcji trzeba zawsze sprawdzić w bieżącym buildzie.

Pracuję nad nią razem z agentami AI. Mogę powierzać im różne zadania, porównywać rozwiązania i rozwijać kilka części projektu. Nadal potrzebne są jednak moje decyzje: jaki efekt chcę uzyskać, co wygląda dobrze, co działa podczas jazdy i co trzeba poprawić. Samo otrzymanie pliku albo informacji o ukończonym zadaniu nie kończy tej pracy.

Właśnie ten proces chcę pokazywać. Referencję, pierwszą próbę i to, co z niej wyszło. Moment, w którym wynik nie spełnia oczekiwań. Zmianę metody, kolejną wersję i sprawdzenie jej w grze. Przy samochodach, kołach czy dźwięku silnika pomiędzy pomysłem a dobrym rezultatem pojawiają się kolejne poprawki. To jest część historii tworzenia Nitro Wheelz.

Chcę dokumentować również te etapy, które nie nadają się jeszcze do pokazania jako gotowa funkcja. Dzięki nim można zobaczyć, skąd wzięła się zmiana i co rzeczywiście poprawiliśmy. Jeśli coś nadal wymaga sprawdzenia na telefonie albo odsłuchu, powinno tak zostać opisane. Widz powinien móc odróżnić pomysł, eksperyment i działający fragment gry.

Dlatego jednym z naszych formatów będzie przejście z prawdziwego samochodu do odpowiadającego mu kadru w Nitro Wheelz. Ten obraz łączy moją motoryzacyjną pasję z grą, którą buduję. Od Łady kupionej w wieku czternastu lat i marzenia o własnym torze do kolejnych samochodów, przejazdów i tras. Chcę, żeby ludzie mogli obserwować tę drogę, a później sami stać się jej częścią, grając i tworząc.

## 2. Chronologia udokumentowanych prac

Repozytorium powstało **17 listopada 2026 o 18:33 UTC**. To data utworzenia obecnego repozytorium, **nie data narodzin pomysłu, pierwszej Łady ani całej marki**. Metadane: [repozytorium](https://api.github.com/repos/karllondor/Nitro-Wheelz-).

Daty poniżej są w czasie Europe/London; w podanym okresie odpowiada on UTC. „Utworzono PR” oznacza publiczny zapis propozycji zmian, niekoniecznie początek pracy. „Scalono” oznacza scalenie wskazanego PR do jego gałęzi docelowej, nie automatycznie premierę ani akceptację na fizycznym telefonie.

| Etap | Utworzenie PR | Scalenie / stan na 6 XII | Co można rzetelnie opowiedzieć | Źródła |
|---|---|---|---|---|
| Pierwszy grywalny wycinek | 17 XI 2026 | PR #1, #2 i #3 scalone 17 XI do `main` | Driving Lab, pierwszy APK Android oraz Łada i mobilny HUD pojawiają się w pierwszym dniu historii tego repozytorium. | [#1](https://github.com/karllondor/Nitro-Wheelz-/pull/1), [#2](https://github.com/karllondor/Nitro-Wheelz-/pull/2), [#3](https://github.com/karllondor/Nitro-Wheelz-/pull/3) |
| Geometria tras i pierwszy edytor | 18 XI | #7 scalony 18 XI; #10 i #11 scalone 28 XI | Powstają walidacja Track DNA, generowanie tras oraz dotykowy edytor z zapisem i jazdą. Daty propozycji i integracji są różne. | [#7](https://github.com/karllondor/Nitro-Wheelz-/pull/7), [#10](https://github.com/karllondor/Nitro-Wheelz-/pull/10), [#11](https://github.com/karllondor/Nitro-Wheelz-/pull/11) |
| Łada, garaż i eksperymenty z audio | 19 XI | #14 scalony 28 XI | Wersja v0.1.12 rozwija proporcje Łady, czerwony/biały wariant, garaż i miksowanie zdarzeń dźwiękowych. To etap historyczny; późniejsze podejście do audio się zmieniało. | [#14](https://github.com/karllondor/Nitro-Wheelz-/pull/14) |
| Wspólny sposób pracy agentów | 21 XI | #21 scalony 22 XI do ówczesnej gałęzi rozwojowej | Pojawiają się wspólny protokół koordynacji, raporty per zadanie i indeks stanu po rozbieżnościach między pracami Claude i ChatGPT. | [#21](https://github.com/karllondor/Nitro-Wheelz-/pull/21) |
| Park, multiplayer i kolejne tory | 25 XI | #40, #41, #42 i #45 zamknięte bez scalenia tych PR; późniejszy zakres integracji opisuje #74 | Powstają propozycje Park 2.0, LAN free roam, obiektów fizycznych i trzech torów. Zamknięcie PR bez merge nie dowodzi, że jego kod nie trafił później do integracji inną drogą. | [#40](https://github.com/karllondor/Nitro-Wheelz-/pull/40), [#41](https://github.com/karllondor/Nitro-Wheelz-/pull/41), [#42](https://github.com/karllondor/Nitro-Wheelz-/pull/42), [#45](https://github.com/karllondor/Nitro-Wheelz-/pull/45), [#74](https://github.com/karllondor/Nitro-Wheelz-/pull/74) |
| Zatwierdzona baza i osobny kanał QA | 28 XI | #74 i #75 scalone 28 XI do `main` | Właściciel zatwierdza promocję v0.1.54; repo zachowuje historię zmian. Powstają osobne kanały QA i STABLE. | [#74](https://github.com/karllondor/Nitro-Wheelz-/pull/74), [#75](https://github.com/karllondor/Nitro-Wheelz-/pull/75) |
| Cienie i jakość obrazu | #81: 29 XI; #90: 1 XII | #81 scalony 29 XI, #90 scalony 1 XII do `qa-channel` | Kolejne iteracje obejmują cienie w DAY i integrację poprawek renderingu do v0.1.64. Wyniki konkretnych testów i akceptacja obrazu pozostają osobnymi faktami. | [#81](https://github.com/karllondor/Nitro-Wheelz-/pull/81), [#90](https://github.com/karllondor/Nitro-Wheelz-/pull/90) |
| UI/UX 2.0 i spójniejsze sterowanie | #95: 1 XII; #103, #105–108: 3 XII | #95, #103, #105 i #108 scalone 3 XII; #106–107 pozostają odrębnymi PR, a ich zakres opisuje integracja #108 | Gra otrzymuje kolejne wersje menu, edytorów, przycisków, HUD i cieni. Telefony pozostają w orientacji pionowej. | [#95](https://github.com/karllondor/Nitro-Wheelz-/pull/95), [#103](https://github.com/karllondor/Nitro-Wheelz-/pull/103), [#108](https://github.com/karllondor/Nitro-Wheelz-/pull/108) |
| Siedem równoległych obszarów weekendowej pracy | 5 XII | PR #115–121 otwarte; ich integracja jest przygotowywana w #124 | Terrain3D jako osobne laboratorium, niebo, światła, Cinematic Replay Studio, wielopoziomowe trasy, oznaczenia/bariery i poprawki UI. To siedem zadań, nie dowód siedmiu wydanych aktualizacji. | [#115](https://github.com/karllondor/Nitro-Wheelz-/pull/115), [#116](https://github.com/karllondor/Nitro-Wheelz-/pull/116), [#117](https://github.com/karllondor/Nitro-Wheelz-/pull/117), [#118](https://github.com/karllondor/Nitro-Wheelz-/pull/118), [#119](https://github.com/karllondor/Nitro-Wheelz-/pull/119), [#120](https://github.com/karllondor/Nitro-Wheelz-/pull/120), [#121](https://github.com/karllondor/Nitro-Wheelz-/pull/121) |
| Dwa A86 i standard kół | 5 XII | #122 scalony 5 XII o 23:05:58 do `qa-channel` | KITSUNE, KAIJU i Wheel Factory 2.0 trafiają do bazy QA v0.1.67. Galeria dokumentuje odrzucone v1, kolejne modele, szkło i garaż. Engine Synth 2.0 nie był częścią tego checkpointu. | [#122](https://github.com/karllondor/Nitro-Wheelz-/pull/122), [galeria](https://github.com/karllondor/Nitro-Wheelz-/blob/02121822fa1936ec9fd6e1404b135a86067f88b8/docs/review/issue-109/REVIEW_GALLERY.md) |
| Audio i przygotowania wspólnej wersji | 6 XII | #123, #124 i #125 otwarte; finalna akceptacja dźwięku i telefonu pozostaje do wykonania według tych zapisów | Trwają iteracje Engine Synth 2.0 oraz przygotowania v0.1.68. Integracja ujawniła dodatkowe problemy rozruchu i odtwarzania, które udokumentowano wraz z poprawkami. Nie komunikować gotowej premiery QA68 na podstawie samego draftu. | [#123](https://github.com/karllondor/Nitro-Wheelz-/pull/123), [#124](https://github.com/karllondor/Nitro-Wheelz-/pull/124), [#125](https://github.com/karllondor/Nitro-Wheelz-/pull/125) |

Aktualna baza QA w chwili audytu: `1c4dfbdb1cdf712b0a903c0e1f34e5a292f3ca9f`, wersja `0.1.67`. [Zapis tej wersji](https://github.com/karllondor/Nitro-Wheelz-/tree/1c4dfbdb1cdf712b0a903c0e1f34e5a292f3ca9f). Przed filmem o „dzisiejszym stanie” Dotek ponownie sprawdza head, PR i aktualny handoff.

## 3. Pochodzenie faktów i granice pewności

| Oznaczenie | Co obejmuje | Jak używać w narracji |
|---|---|---|
| `user_fact` | Pierwsza Łada kupiona w wieku 14 lat; dziecięce marzenie o własnym torze; powrót do pasji przez tworzenie gry; wizja Collect · Drift · Unlock · Create; Dotek produkuje i publikuje materiały według relacji Karlla. | Można opowiadać w pierwszej osobie jako historię Karlla. Nie dopisywać niepodanych szczegółów ani dokładnych dat. Samo działanie publikacji nie potwierdza konkretnych statystyk zasięgu. |
| `repo_evidence` | Daty repo/PR, kod, zapisany przebieg prób, galerie, raporty testów, rzeczywiste statusy integracji. | Cytować konkretny PR/commit. Rozróżniać implementację, test, scalenie, dostarczenie APK i akceptację właściciela. |
| `creative_proposal` | Ułożona narracja, nazwy odcinków, kolejność scen, metafory, CTA i zaproponowane ujęcia. | Są pomysłem montażowym, nie nowymi faktami biograficznymi ani informacją, że dane nagranie już istnieje. |
| `unverified` | Dokładny rok zakupu Łady, model i specyfikacja tamtego auta, miejsce zakupu, daty wcześniejszych etapów pomysłu oraz nieodnalezione materiały archiwalne. | Pozostawić otwarte do uzupełnienia. Nie generować pozornych dowodów archiwalnych. |

**Archiwum z 2024 roku.** Materiał o nazwie `Nitro Wheelz nft drift Cards_20241017_091146_0000.png` traktujemy jako historyczny materiał wizualny. Data w nazwie pliku i określenie NFT nie dowodzą daty rozpoczęcia obecnej gry ani wdrożenia NFT, blockchainu, mintingu czy handlu w aktualnym produkcie. Nie wprowadzamy tych funkcji do bieżącej komunikacji bez nowej, wyraźnej decyzji i dowodu implementacji.

**Historia procesu.** Odrzucona wersja modelu jest cennym materiałem. Słowa „rozlany model” można przypisać ocenie właściciela. Techniczny raport opisuje m.in. nadmiernie uproszczone nadwozie auta, płaskie regiony koloru, poszarpane granice i wgnieciony błotnik. Nie przypisujemy całego rezultatu jednemu parametrowi ani konkretnemu modelowi AI bez potwierdzenia w źródle.

## 4. Origin story — propozycja filmu po angielsku

### Voiceover

> I bought my first car when I was fourteen. It was a Lada. Back then, I dreamed of having my own race track. Today, that dream is becoming Nitro Wheelz: a mobile arcade drift game. I’m building it with AI agents, but every car, wheel and corner still needs decisions, testing and corrections. Some attempts work. Others send us back to try again. The goal is simple: collect cars, drift, unlock more, and create your own tracks. This is where my passion for real cars becomes something you can play. Follow the build.

Proponowana długość: około **40–45 sekund**, dopasowana do faktycznego tempa nagrania. Głos „karllai” wyłącznie zgodnie z istniejącą zgodą Karlla na content Nitro Wheelz. Zachować pauzę po „It was a Lada” i krótką pauzę przed „Today”. Ostateczne punkty cięć ustalić po wygenerowaniu i odsłuchaniu narracji.

### Sześć ujęć / bloków montażowych

| Orientacyjny czas | Ujęcie | Co musi być prawdą / dostępne | Tekst na ekranie |
|---|---|---|---|
| 0–6 s | Autentyczne zdjęcie lub film pierwszej Łady, jeśli istnieje. W zastępstwie współczesne własne ujęcie Łady wyraźnie przedstawione jako ilustracja. | Nie nazywać podobnego samochodu „moją pierwszą Ładą”. Oryginalnego archiwum nie zastępować wygenerowaną fikcją. | **MY FIRST CAR. / AGE 14.** |
| 6–12 s | Tor w obecnym Track Builderze: szeroki widok, potem czytelny fragment trasy. | To dzisiejsza wizualizacja marzenia. Nie przedstawiać współczesnego szkicu jako odnalezionego rysunku z dzieciństwa. | **I WANTED / MY OWN TRACK.** |
| 12–18 s | Real Car → Nitro Wheelz: rzeczywista Łada i odpowiadający jej widok auta w grze; cięcie w dopasowanym momencie ruchu. | Najpierw sprawdzić, jakie auto naprawdę przedstawia nagranie, geometrię sylwetki, stronę auta, skalę, kąt kamery, kierunek ruchu i prawa do materiału. Wykonać match cut tylko po dopasowaniu. Jeśli brak zgodnej pary, użyć uczciwego cięcia real footage → gameplay bez twierdzenia o identyczności. | **NOW I’M / BUILDING IT.** |
| 18–27 s | Trzy różne dowody procesu: referencja → nieudana próba → poprawiony model. Stały kąt w porównaniu, zbliżenie konkretnej wady. | Każda klatka ma przypisany asset ID, wersję i prawdziwy opis. Dla A86 wykorzystać istniejącą galerię, bez udawania, że zdjęcia przedstawiają Ładę. | **ATTEMPT. / TEST. / FIX.** |
| 27–38 s | Rzeczywisty krótki przejazd oraz garaż/edytor pokazane pełną szerokością pionowego kadru. | Pokazywać obecne funkcje. „Unlock” jako filar nie zastępuje potwierdzenia konkretnej dostępnej mechaniki. Nie sugerować pomiaru FPS telefonu na podstawie renderu offline. | **COLLECT · DRIFT / UNLOCK · CREATE** |
| 38–45 s | Najmocniejszy czysty gameplay lub hero auta; krótki podpis serii i CTA na działającym obrazie. | Podpis „work in progress” według faktycznego stanu. Bez obietnicy daty premiery. | **FOLLOW THE BUILD.** |

To scenariusz planowanych materiałów. Sam dokument nie oznacza, że archiwalne zdjęcie, dopasowana para Real Car → Game albo gotowy montaż zostały już przygotowane.

## 5. Trzy dane do późniejszego uzupełnienia

1. **Pierwsza Łada:** model i przybliżony rok zakupu oraz wskazanie prawdziwego zdjęcia/filmu, jeżeli Karll taki posiada. Pozwoli to opowiedzieć początek dokładniej; dzisiejsza narracja pozostaje prawdziwa bez tych danych.
2. **Punkt powrotu do projektu:** konkretna sytuacja, rozmowa lub pierwszy własny prototyp, po którym Karll zdecydował, że chce zbudować właśnie tę mobilną grę. Uzupełnić jego słowami i przybliżoną datą, zamiast dopisywać dramatyczny „moment przełomowy”.
3. **Łącznik między wcześniejszą marką a obecną grą:** co Karll faktycznie tworzył w etapie materiału z 2024 roku, jakie artefakty zachował oraz kiedy i dlaczego przyjął obecny kierunek arcade drift. To pozwoli napisać pełniejszą historię, nie utożsamiając dawnej koncepcji kart z funkcjami dzisiejszej gry.

Brak tych trzech uzupełnień nie blokuje obecnego filmu ani codziennych devlogów. Dotek korzysta teraz z potwierdzonego rdzenia historii i dopisuje późniejsze szczegóły wraz z ich źródłem.
