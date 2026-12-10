# Dev Log — kontrola jakości materiałów

Polityka 2.2 · 9 grudnia 2026 · obowiązkowa dla wykonawców, montażysty i istniejącego procesu Dotka.

Decyzja Karlla: ujęcie pokazowe nie może przedstawiać przypadkowego walenia w bandę, szorowania po niej ani niekontrolowanej jazdy. Dostępny plik i poprawny upload nie są akceptacją zawartości. Kontrola ma zatrzymać wadliwy materiał **przed generowaniem lektora, montażem i wielokrotnym renderowaniem wariantów**.

## 1. Odpowiedzialność i dwa sprawdzenia

- **Producent:** planuje akcję, nagrywa, ogląda wybrany fragment z zapasem i oddaje oryginał, zakres czasu oraz uwagi. Odrzucone nagranie zachowuje jako QA; nie przedstawia go jako gotowe do reklamy.
- **Kontroler jakości:** ocenia konkretny plik i zakres pod konkretny cel, zapisuje obserwacje oraz APPROVED / REJECTED / REVIEW_REQUIRED. W miarę dostępności jest to drugi agent lub recenzent. Gdy ten sam wykonawca robi drugi przegląd, zapisuje to uczciwie; nie nazywa go niezależnym.
- **Dotek:** odpowiada za zastosowanie obu sprawdzeń. Korzysta wyłącznie z zaakceptowanych źródeł i obejrzanego eksportu. Czyta aktualny rejestr blokad przed ponownym użyciem materiału.

**Sprawdzenie źródła:** przed lektorem i montażem. Każdy wybrany film ma akceptację dokładnych bajtów, zakresu i przeznaczenia.

**Sprawdzenie eksportu:** po montażu, przed przekazaniem jako gotowe oraz przed zleceniem publikacji lub planowania. Akceptacja dotyczy dokładnego finalnego pliku. Zmiana eksportu unieważnia poprzednią akceptację.

Nie powstaje dodatkowy harmonogram, konto ani usługa. To obowiązki istniejących wykonawców. Skrypt opisany niżej sprawdza raporty i tożsamość plików; sam nie ogląda filmu i nie przechwytuje wywołań publishera.

## 2. Jak przygotować i nagrać jazdę

1. Zapisz jedną akcję i jej cel: pełny drift przez zakręt, jedna płynna przekładka albo demonstracja konkretnej funkcji. Wybierz znany tor, stabilne auto i czytelną kamerę. Zapisz build/commit, tor/seed, samochód, pogodę, renderer i sposób sterowania, o ile znane.
2. Najpierw przejedź odcinek próbnie. Ustaw prędkość, punkt wejścia i wyjście, które umiesz powtarzalnie przejechać. Nie rozpoczynaj od trudnego przejazdu przy ścianie. Efektowna bliskość bandy jest opcją dopiero po potwierdzeniu kontroli nad autem.
3. Nagraj prawdziwy, ciągły przejazd z około sekundą zapasu przed i po akcji. Dla ujęcia jazdy zwykle wybierz 5–10 sekund obejmujące wejście, drift/przekładkę i opanowane wyjście. Krótsza demonstracja przycisku lub zmiany auta może być zasadna; nie musi udawać pełnego driftu.
4. Prowadź płynnie: stabilne tempo, zamierzony kąt, kontrolowane przejście i wyjście. Nie ustalamy jednej prędkości ani kąta dla wszystkich aut i torów. Kontrolowany donut w Parku może być zamierzonym tematem; przypadkowy spin nim nie jest.
5. Obejrzyj cały wybrany przedział i jego kontekst w normalnym tempie, razem z dźwiękiem, jeśli ma być użyty. W przypadku wątpliwego kontaktu obejrzyj go wolniej lub sprawdź istniejącą telemetrię. Brak pewności oznacza REVIEW_REQUIRED.
6. Dopiero po zatwierdzeniu przebiegu wykonuj kosztowne eksporty, inne kamery i podmiany aut. Każdy nowy samochód/kadr/eksport też wymaga oględzin: wspólna trajektoria nie gwarantuje, że większa karoseria nie wchodzi w bandę lub poza kadr.

Nie wyłączaj kolizji, nie przenoś auta po transformach, nie zmieniaj fizyki ani nie podkręcaj filmu, by przedstawić słaby przejazd jako czystą grę. Materiał filmowy lub rekonstrukcja ma być oznaczony zgodnie z prawdziwą metodą. Używaj istniejących capture/replay; ta polityka nie zezwala na rozbudowę gry podczas zamrożenia funkcji.

## 3. Kryteria odrzucenia

Dla showcase_driving oraz każdej feature_demo zawierającej jazdę wymagane są:

- Zero widocznych uderzeń, ocierania o ścianę, przepychania bandy, utknięcia lub niekontrolowanego odbicia w wybranym ujęciu. Sam przejazd po krawężniku nie jest dowodem kolizji; jazda blisko bariery jest dozwolona, jeśli pozostaje czytelnie kontrolowana i bez kontaktu.
- Brak niezamierzonego spinu, nagłego resetu, teleportu, cofania po błędzie i odzyskiwania auta po wypadku. Nie wolno przyspieszyć, wyciąć samego kontaktu lub zasłonić go napisami, aby ciągły przejazd wyglądał na bezbłędny.
- Widoczny samochód i akcja. Bez zasłonięcia auta kamerą, ścianą, tekstem lub nieczytelnym dymem; bez rozciągania karoserii i gubienia ważnego fragmentu poza kadrem.
- Brak oczywistego przenikania geometrii, błędnych kół, uszkodzonego obrazu, pustych klatek i zacięć uniemożliwiających ocenę. Deklarowane 30/60 FPS kontenera nie dowodzi płynnego renderowania ani testu telefonu.
- Narracja odpowiada temu, co rzeczywiście widać. Nazwanie klipu „feature demo” nie pozwala ominąć kontroli jazdy. Powtórzenie tego samego błędu z trzema samochodami to nadal jeden wadliwy przejazd.
- Dźwięk, jeśli używany, jest rzeczywiście odsłuchany, zsynchronizowany i nieprzesterowany. Waveform, metadane lub obecny strumień AAC nie oznaczają odsłuchu.

Ocena nie jest średnią punktów. Błąd krytyczny zatrzymuje materiał nawet przy ładnych napisach i dobrej muzyce. REJECTED lub brak dowodu nie przechodzi w APPROVED przez zmianę nazwy pliku, formatu ani miniatury.

### Rzeczywisty dziennik błędu

Materiały QA pozostają wartościowym archiwum. bug_evidence wymaga z góry uzasadnionego tematu, konkretnego opisu problemu oraz czytelnego oznaczenia błędu w odcinku. W raporcie EXPECTED_DEFECT opisuje zamierzony dowód, nigdy czystą jazdę. Nie wolno po odrzuceniu automatycznie zmienić kategorii na bug_evidence tylko w celu obejścia blokady. Aktywna blokada wskazanego pliku nadal obowiązuje.

## 4. Koszt pracy i poprawki

Najpierw sprawdź istniejące zaakceptowane ujęcie lub nagranie Karlla. Nie generuj nowych materiałów, jeśli dostępne źródło dobrze pokazuje temat.

Domyślny budżet jednego ujęcia to maksymalnie trzy zaplanowane próby. Po niepowodzeniu uprość odcinek, wybierz szerszy tor lub spokojniejszą kamerę. Jeżeli nadal nie ma czystej akcji, zgłoś CAPTURE_PENDING z dokładnym zamówieniem ujęcia zamiast wykonywać kolejne serie lektora i renderów. Wyższy budżet może wynikać z zakresu zadania, lecz musi mieć uzasadnienie.

Można użyć uczciwie wybranego czystego fragmentu dłuższej sesji po jego osobnej ocenie. Pozostaw oryginał i zakres; nie montuj tak, by fałszywie sugerować bezkolizyjny przejazd przez zdarzenie, które ukryto. Krótkie fragmenty przygotowuj dopiero po ocenie źródła.

Zachowaj tekst, lektora i projekt odrzuconego odcinka, jeśli nadal pasują do poprawionego obrazu. Nowy czysty przejazd powinien zastąpić wadliwą bazę, zamiast powodować odtwarzanie całej pracy. Korekta obrazu wymaga nowej oceny finalnego eksportu.

## 5. Pełna kontrola gotowego odcinka

Obejrzyj cały właściwy master od pierwszej do ostatniej klatki, w normalnym tempie, również w wielkości telefonu. Sprawdź każdą używaną wersję do publikacji:

- wszystkie ujęcia pochodzą z zatwierdzonych źródeł i przedziałów;
- jazda, zmiana auta i porównania nadal wyglądają poprawnie po kadrowaniu i montażu;
- źródła wspierają każde twierdzenie, status LAB/QA pozostaje prawdziwy;
- napisy są czytelne, nie zasłaniają akcji i nie wychodzą poza bezpieczny kadr;
- cięcia, porównania i powtórki mają sens; brak niezamierzonych pętli, czarnych klatek i pustej końcówki;
- rzeczywiście odsłuchano lektora i użyty dźwięk, a synchronizacja i poziomy są poprawne;
- zapisano SHA-256 dokładnego eksportu oraz recenzenta, czas, metodę i uwagi.

Prywatny podgląd roboczy może zostać pokazany z jawnym statusem REJECTED/REVIEW_REQUIRED. Nie nazywaj go gotowym do publikacji. Stary poprawny podgląd nie zatwierdza nowego mastera; mniejszy preview nie dowodzi rozdzielczości mastera.

## 6. Raporty, tożsamość i zgodność ze starszymi paczkami

CONTENT_STATUS opisuje dostępność materiałów. SOURCE_QUALITY opisuje ich przydatność do wybranego celu; FINAL_QUALITY opisuje finalny odcinek. Starsze READY_FOR_EDIT lub media_inspected=true nie są akceptacją jakości. Domyślnie stare źródło ma REVIEW_REQUIRED i jest oceniane dopiero wtedy, gdy ma zostać użyte. Nie przetwarzaj całego archiwum ponownie.

Zakres obejmuje assets[], supporting_media, załączniki PR, materiały właściciela i ad hoc linki. Każdy wybrany plik musi mieć źródłowy hash, tożsamość, przeznaczenie, in/out oraz raport. Dostępny link poza assets[] nie jest wyjątkiem.

Raport źródła: schema_version=1.0, policy_version=2.2, shots[] z asset_id, source_file, source_sha256, lineage_sha256, provenance_notes, in_s/out_s, purpose, contains_driving, verdict oraz review. Raport obejmuje pełny wybrany zakres i kontrole driving, visual, technical, truthfulness, audio. Dla rzeczywistej pochodnej zachowaj hashe wszystkich znanych rodziców, także po cropie i ponownym kodowaniu.

Raport eksportu wiąże selected_sources[] z ich raportami, hashami, zakresem i przeznaczeniem; obejmuje final_file, final_sha256, lineage_sha256, verdict oraz przegląd całego eksportu z kontrolą editing/captions. Zmiana bytes/range/purpose/car/camera wymaga ponownej oceny właściwego źródła lub pochodnej.

APPROVED wymaga rzeczywistego full_playback. Sam zestaw klatek lub odczyt metadanych może ujawnić problem i uzasadnić REJECTED, lecz nie wystarcza do APPROVED. Reviewer zapisuje obserwacje, nie same pola true. Ograniczony dostęp do obrazu lub dźwięku pozostaje NOT_REVIEWED i blokuje akceptację odpowiedniego sprawdzenia.

Dla zdjęć i samodzielnego audio stosuj odpowiednio pełne oględziny/odsłuch i identyczne zasady pochodzenia. Pierwsza wersja narzędzia CLI obsługuje czasowe źródła wideo/audio; nie twierdź, że jego wynik zatwierdza nieobsługiwany format. Wyjątek manualny wymaga kompletnego zapisu i nie omija aktywnej blokady.


### Pełna ścieżka ręcznej oceny formatów nieobsługiwanych

Gdy odcinek zawiera zdjęcia lub jest mieszany, wybierz gate_route=manual_complete dla kompletnych sprawdzeń źródeł i eksportu. Kontroler jakości (agent albo człowiek) zapisuje wyczerpującą listę wszystkich źródeł, ich rzeczywiste hashe, pochodzenie, przeznaczenie, zakresy filmów i osobne oceny. Ogląda całe zdjęcia w pełnej jakości, całe wybrane fragmenty filmów oraz cały finalny eksport; odsłuchuje użyte audio. Sprawdza bieżący holds.json względem każdego pliku i znanego rodzica, także przy zmianie przeznaczenia. Każdy obowiązujący punkt polityki musi mieć konkretny wynik i uwagę.

Ta ścieżka nie pozwala pomijać zdjęć w selected_sources, wpisać CLI PASS bez uruchomienia ani obejść aktywnej blokady. Obsługiwane klipy można dodatkowo sprawdzić narzędziem jako kompletne raporty source dla tych klipów. Zapisz wynik pełnej ręcznej oceny jako APPROVED / REJECTED / REVIEW_REQUIRED oraz tool_status=NOT_SUPPORTED_FOR_COMPLETE_MEDIA_SET. Nie zmieniaj ścieżki na ręczną tylko dlatego, że poprawnie obsługiwany film nie przeszedł kontroli, nie zgadza się hash lub brakuje oceny. Każda luka blokuje produkcję.

W wymaganiach workflow „sprawdzenie zaliczone” oznacza CLI PASS dla całkowicie obsługiwanego zestawu albo kompletny, udokumentowany manual_complete APPROVED dla formatów nieobsługiwanych. Gdy nie można zrealizować któregoś z nich, zgłoś BLOCKED zamiast pozorować automatyczną akceptację. Użyj templates/quality-manual.example.json.

## 7. Polecenie kontrolne i blokady

Narzędzie i bieżące blokady znajdują się na gałęzi content-lab:

- tools/content_quality_check.py
- docs/content-lab/quality/holds.json
- docs/content-lab/templates/quality-source.example.json
- docs/content-lab/templates/quality-final.example.json

Uruchamiaj z checkoutu lub sprawdzonego zestawu plików content-lab, bez przełączania aktywnego checkoutu gry:

```bash
python3 tools/content_quality_check.py source-review.json --stage source --media-root /absolute/media/path --holds docs/content-lab/quality/holds.json
python3 tools/content_quality_check.py final-review.json --stage final --media-root /absolute/media/path --holds docs/content-lab/quality/holds.json
```

Dla całkowicie obsługiwanego zestawu kontrola źródeł musi zakończyć się CLI PASS przed lektorem i montażem, kontrola finalna CLI PASS przed planowaniem/publikacją. Dla formatów nieobsługiwanych obowiązuje pełna ścieżka manual_complete powyżej. Brak raportu, pliku, aktualnego rejestru, zgodności hash/range lub udokumentowanej oceny blokuje ten etap. Zachowaj wynik polecenia w metadanych odcinka. Skrypt porównuje rzeczywiste bajty i parametry przez ffprobe, ale nie rozpoznaje automatycznie kolizji, jakości driftu ani prawdziwości twierdzenia recenzenta.

Aktualny holds.json jest obowiązkowy. Zapisz commit rejestru rzeczywiście użyty przy sprawdzeniu. Sprawdź blokady ponownie przed publikacją także dla wcześniej zaakceptowanych źródeł. Jeżeli rejestr zmienił się między sprawdzeniem a wysyłką, wykonaj kontrolę ponownie.

Zdjęcie blokady wymaga nowej udokumentowanej oceny właściwego pliku/celu i zachowania historii decyzji. Nie usuwaj wpisu po cichu, aby skrypt zwrócił PASS. Odrzuconego oryginału nie kasuj. Nowy plik odwołujący się do zablokowanego źródła dziedziczy konieczność wyjaśnienia pochodzenia; zmiana kontenera lub nazwy nie omija blokady.

## 8. Kierowca pokazowy

Pomysł kontrolowanego, widowiskowego kierowcy jest zapisany w [backlogu po QA](backlog/SHOWCASE_DRIVER_POST_QA.md). W tym cyklu wdrażamy reguły contentu. Nowy kierowca, ghost i zmiany fizyki nie są częścią tej zmiany.
