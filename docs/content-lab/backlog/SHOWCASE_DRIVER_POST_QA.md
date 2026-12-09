# Kierowca pokazowy / treningowy — POST-QA

Zapis pomysłu Karlla · 9 grudnia 2026 · status POST_QA_BACKLOG, NOT_IMPLEMENTED, NOT_DISPATCHED.

Obecny cykl pozostaje zamrożony na stabilizację i testy właściciela. Podstawa: [ustalenie z 8 grudnia w #113](https://github.com/karllondor/Nitro-Wheelz-/issues/113#issuecomment-7516529436). Ten dokument nie uruchamia implementacji ani osobnej gałęzi gry.

## Cel

Uzyskać powtarzalny, atrakcyjny przejazd do Replay Studio i nauki: świadoma linia driftu, płynne przekładki, utrzymane tempo, kontrolowany zderzak przy bandzie, zero kontaktów i wypadków. Wzorem zachowania jest bardzo dobry kierowca driftowy. Nie obiecujemy matematycznie idealnej jazdy po każdym proceduralnym torze.

## Rozróżnienie funkcji

- Ghost odtwarza zapisany przebieg. Sam nie wybiera ani nie poprawia linii.
- Kierowca pokazowy steruje gazem, hamulcem, kierownicą i hamulcem ręcznym przez istniejącą fizykę oraz rejestruje wynik.
- Replay Studio odtwarza zaakceptowany przebieg i umożliwia filmowanie. Kamera lub podmiana modelu nie poprawia złego prowadzenia.

Przed realizacją odczytaj aktualną implementację replay/ghost, PR #118 i #152 oraz bieżące zmiany. Stan pamięci projektu nie dowodzi, że ghost jest wszędzie niezaimplementowany; ustal dokładne braki w aktualnym buildzie.

## Proponowane etapy po zamknięciu QA

1. Najmniejszy użyteczny krok: biblioteka kilku rzeczywiście czystych przejazdów Karlla lub operatora, z akceptacją contentową, jako źródła replay. Nie wymaga to obietnicy kierowcy AI.
2. Sterownik pokazowy na jednym znanym odcinku: zadana linia i punkty przejścia, profil prędkości/kąta, kontrola bieżącego błędu położenia i yaw. Algorytm dobierz po pomiarze istniejącej fizyki. Prowadzenie ma działać przez standardowe wejścia.
3. Oddzielne dopasowanie do samochodu, opon, nawierzchni i geometrii zakrętu. Margines przy ścianie wynika z obrysu auta oraz niepewności prowadzenia, a nie jednej stałej odległości osi od bandy.
4. Kontrolowany wybór najlepszego przejazdu, zapis do istniejącego replay oraz walidacja w różnych kamerach i wariantach auta. Generowane tory dopiero po potwierdzeniu pierwszego odcinka.
5. Opcjonalny tryb treningowy/ghost z demonstracją toru jazdy jako osobna decyzja produktowa po ocenie właściciela.

## Kryteria akceptacji przyszłej implementacji

- Rzeczywista fizyka i kolizje pozostają włączone. Brak teleportowania po spline, przenikania band i fałszowania prędkości.
- Zero kontaktów, resetów i niezamierzonych spinów; płynne wejście, kontrolowany drift, przekładki i stabilne wyjście.
- Ocena wizualna pełnego przejazdu plus dostępna telemetria kontaktów/off-track. Wysoki wynik punktowy sam nie zatwierdza estetyki.
- Powtarzalność oceniana w kilku powtórzeniach i na docelowych platformach; jawne ograniczenia dla wariantów aut i torów.
- Zmiana nadwozia nie może powodować wejścia większego auta w barierę; indywidualny przegląd wariantu.
- Przejazdy bota/demonstracyjne nie trafiają do rekordów gracza, gwiazdek i progresji. Tryb demonstracyjny jest jednoznacznie oznaczony w danych i UI.
- Budżet urządzenia mobilnego i wierność replay sprawdzone w osobnym QA. Zapis offline nie jest pomiarem FPS telefonu.

Do tego czasu obowiązuje [CONTENT_QUALITY.md](../CONTENT_QUALITY.md): prosta czysta jazda przechodzi, widowiskowy wypadek nie przechodzi jako pokaz gotowej funkcji.
