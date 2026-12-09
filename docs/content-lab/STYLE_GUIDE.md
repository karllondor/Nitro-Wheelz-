# Nitro Wheelz — Dev Log i styl krótkich filmów v1.1

Propozycja do pierwszej serii porównawczej, 6 grudnia 2026. Punktem wyjścia jest obecny styl Nitro: ciemna baza, biel, żółty i fiolet. Zmiany dotyczą czytelności oraz kadrowania. Nie jest to rebranding gry.

## Zasada redakcyjna

**Jeden film = jedno zdarzenie, jedna decyzja, jeden widoczny rezultat.**

Seria codzienna nazywa się **Dev Log**: pamiętnik dewelopera pokazujący świeży postęp gry. Tematem może być próba, odkryty błąd, test Karlla, zmiana decyzji albo poprawka. Nie każda historia oznacza ukończoną lub wydaną funkcję.

Codzienny Dev Log: zwykle 20–35 s. Podsumowanie weekendu: 40–55 s. Real Car → Nitro Wheelz: zwykle 8–15 s. To zakresy redakcyjne do testów, nie ograniczenia techniczne platform.

Najpierw pokazujemy rzecz, o którą chodzi: samochód, koło, światła, tor albo błąd. Tytuł i narracja wyjaśniają jej znaczenie.

## 1. Typografia

Master: 1080 × 1920. Wszystkie poniższe wymiary są roboczym standardem Nitro, do sprawdzenia na telefonie z faktycznymi nakładkami Reels/TikTok/Shorts.

| Element | Ustawienie wyjściowe |
|---|---|
| Hook u góry | 96–112 px, mocny krój, do 2 zwartych wierszy |
| Szerokość bloku hooka | około 75–85% szerokości; sprawdzić prawą kolumnę przycisków |
| Treść hooka | zwykle 3–7 słów; jedna obietnica lub problem |
| Napisy narracji | 60–72 px; grupy po 3–6 słów; najwyżej 2 wiersze |
| Etykiety Before/After/WIP | 40–48 px; krótkie i czytelne |
| Obszar startowy tekstu | x około 72–900, y około 180–1500; dopasować do platformy |

Nie traktujemy tych współrzędnych jak gwarantowanej uniwersalnej safe zone. Napisy nie mogą nachodzić na auto, wynik porównania ani przyciski platformy.

Zachowujemy używany krój marki po odczytaniu rzeczywistej nazwy i pliku fontu z projektu Dotka. Nie zgadujemy fontu na podstawie screenshotu. Jeśli go brakuje, raportujemy brak zasobu zamiast samowolnie podmieniać markę.

Jeden kolor podkreślenia na frazę; biel dla czytania. Żółty dla kluczowego słowa lub rezultatu, fiolet jako oszczędny motyw graficzny. Nie przełączamy kolorów każdego wyrazu.

Nagłówek zmienia się wraz z sensem sceny. `WHAT DID WE FINISH?` nie pozostaje przez cały film. Nie zasłaniamy obrazu wielkim stałym logotypem.

## 2. Obraz i kadrowanie

### Źródła i jakość

Wszystkie pełne zdjęcia, rendery, filmy, audio i mastery contentowe trafiają na prywatny Drive zgodnie z aktualnym [MEDIA_WORKFLOW.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md). Git przechowuje historię, manifest, indeks i opcjonalne małe podglądy: do 3 na historię, każdy do 300 KiB. Miniatura jest pomocą w wyborze, a źródłem montażu pozostaje pobrany oryginał.

Zachowuj najwyższą dostępną jakość oryginału bez zmniejszania i ponownego kodowania tylko na potrzeby transferu. Proxy, kadry i fragmenty montażowe zapisuj osobno z powiązaniem do źródła. Pełne nagranie pozostaje dostępne, nawet gdy do filmu wybierzesz klip 5–10 s. Pobieraj oryginalny plik przez jego Drive file ID; podgląd odtwarzany w Drive nie jest masterem. Mniejsze archiwalne źródło opisuj jego rzeczywistymi parametrami.

Uwzględniaj również [nagrania testów Karlla i Replay Studio](https://drive.google.com/drive/folders/1yEbtdhX9siVdLzMh4Eqo9z-Y331gxxJc) zgodnie z [OWNER_CAPTURE_INBOX.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/OWNER_CAPTURE_INBOX.md). Wynik testu właściciela pochodzi z jego rzeczywistego feedbacku. Sam film nie uprawnia do dopisania PASS; replay i render offline nie potwierdzają wydajności telefonu.

### Kompozycja

- Gameplay nagrywamy z kompozycją 9:16 i wypełnieniem kadru. Bez rozciągania proporcji auta.
- Dla modeli eksportujemy pojedyncze widoki: przód ¾, tył ¾, bok, detal. Auto w poziomym panelu zajmuje orientacyjnie 75–90% szerokości; koła i bryła pozostają kompletne.
- Top-down auta kadrujemy w pionie, bo samo auto jest wąskie. Kwadrat z dużymi pustymi bokami nie spełnia celu.
- Obraz 1:1 ma mieć użyteczną kompozycję. Zbiorcza plansza 3×3 jest indeksem; do filmu bierzemy pojedyncze oryginalne widoki.
- W źródłach nie wypalamy napisów, szachownic i ozdobnych ramek. Clean capture oraz wersja diagnostyczna są osobnymi materiałami.
- Tło z kropek może wystąpić w małej ilości przy zmianie segmentu. Nie powinno zajmować większej powierzchni niż materiał, o którym opowiadamy.

### Gdy źródło jest poziome

Najpierw sprawdź, czy zawiera zestawienie Before/After lub kilka paneli. Jeżeli tak, **wytnij logiczne panele** i ustaw pionowo albo pokaż kolejno w pełnej szerokości. Usuń puste marginesy, zachowując skalę auta i kontekst porównania.

Jeżeli jest to jedno szerokie zdjęcie auta, nie przecinaj go automatycznie na pół. Pokaż jeden duży panel ¾, następnie prawdziwe zbliżenie detalu; albo poproś worker o render kwadratowy. Dwie połówki jednego auta jedna nad drugą zwykle utrudniają czytanie sylwetki.

Dwa pełne kwadraty 1080 × 1080 mają łącznie 2160 px wysokości i nie mieszczą się w masterze 1080 × 1920. Dla dwóch paneli stosuj np. około 960 × 640 px każdy, z własnym kadrem. Nie ściskaj kwadratów. Bezpieczniej często pokazać dwa pełne obrazy kolejno.

### Dopasowanie do narracji

Zdanie o kole → widoczne koło. Zdanie o zmianie świateł → rzeczywiste Before/After lamp. Zdanie o utracie detalu → zbliżenie tej różnicy. Zdanie o grze na telefonie → dowód na telefonie albo jawne oznaczenie wersji testowej.

## 3. Rytm

- Pierwsza informacja wizualna od pierwszej klatki. Bez planszy powitalnej i czekania na logo.
- Pierwsza zmiana obrazu lub znaczenia zwykle w 1–2 s.
- Typowe ujęcie 1,5–3 s, dłużej jeśli widz potrzebuje czasu na ocenę różnicy albo frazę.
- Before/After pokazujemy z identycznej kamery: krótki cut, wipe lub dopasowany kadr.
- Jedna statyczna plansza nie powinna dominować przez 5–6 s bez nowej informacji.
- Ograniczamy wejścia tekstu do jednego ruchu: krótki slide albo scale settle. Brak obowiązkowego glitcha na każdym cięciu.
- CTA zwykle 1,5–2,5 s na mocnym obrazie. Bez przypadkowego cichego ogona.

To wskazówki, nie metronom. Cięcie ma wynikać z myśli, ruchu lub odsłonięcia rezultatu.

## 4. Powtarzalność i oryginalność

Powtarzalne są fonty, kolor, położenie napisów, zasady porównań i charakter dźwięku. Nowe są ujęcia, problem, punkt widzenia i wynik.

Domyślnie nie używamy w jednym filmie tego samego zdjęcia drugi raz. Dopuszczalne wyjątki to czytelne Before/After i celowe zamknięcie pętli. Nie zapętlamy tego samego klipu jako wypełniacza. W rejestrze zapisujemy także użycie między filmami; startowo chronimy ostatnich 7 opublikowanych odcinków przed przypadkowym powielaniem głównych ujęć.

Przy braku materiału skracamy film lub bierzemy inną historię. Ken Burns na tym samym obrazie nie zastępuje czterech prawdziwych etapów pracy.

## 5. Dźwięk i głos

Używamy istniejącego, zatwierdzonego głosu **karllai / Karol AI** zgodnie z rzeczywistą konfiguracją Dotka. Nie tworzymy nowego klonu ani nie przenosimy surowej próbki głosu do publicznego repo.

Narracja ma brzmieć jak Karll opowiadający o swojej decyzji. Krótkie zdania, konkretne rzeczowniki, pauza przy pokazaniu nieudanej próby. Nazwy modeli AI występują wtedy, gdy są częścią historii. Lista narzędzi nie zastępuje konfliktu.

Zachowujemy dźwięki gry i detale: silnik, klik wyboru, krótki akcent cięcia. W odcinku o Engine Synth porównanie brzmienia pozostaje słyszalne i nie jest przykryte muzyką. Wyrównujemy poziomy porównania, nie zmieniamy charakteru dźwięku, by sztucznie ulepszyć wynik.

Eksport bez wtopionej muzyki jest prawidłowy, gdy Karll dodaje utwór w Instagramie. Brak muzyki w pliku nie oznacza niedokończonego sound designu. Wersje na inne platformy wymagają własnego uzgodnionego źródła muzyki.

## 6. Real Car → Nitro Wheelz

To format charakterystyczny dla Nitro. Dobieramy prawdziwy materiał oraz istniejący model w grze. Match cut wymaga tej samej strony auta, orientacji, kąta, rozmiaru i kierunku ruchu. Auto pozostaje na ekranie w tym samym miejscu; cięcie wypada na wspólnym ruchu lub krótkim zasłonięciu.

Shot list: 2–3 s realnego samochodu → 0,2–0,4 s momentu przejścia → 3–5 s kontynuacji w grze → 1–2 s payoff/CTA. Dźwięk realnego silnika może wyprzedzać obraz gry, o ile nie sugeruje nieprawdziwego brzmienia samej gry; następnie słyszymy właściwe audio gry.

Nie podpisujemy dowolnej Łady jako pierwszego auta Karlla. Brak archiwalnego zdjęcia można zastąpić współczesną ilustracją z jasnym kontekstem.

## Kontrola przed eksportem

Odtwórz całość w wielkości telefonu i sprawdź pierwszy kadr, każdy nowy układ oraz koniec. Czy da się bez pauzowania przeczytać tekst? Czy obraz pokazuje przedmiot zdania? Czy auto jest wyraźne? Czy końcowy wynik naprawdę dotyczy tej historii? Popraw błędy kompozycji przed zwiększaniem bitrate.

## Kontrola jakości 2.2

Obowiązuje [CONTENT_QUALITY.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/CONTENT_QUALITY.md). Efektowny montaż nie kompensuje wadliwej jazdy. Każde ujęcie, także materiał pomocniczy, przechodzi kontrolę źródła przed lektorem i montażem; cały dokładny eksport przechodzi osobną kontrolę przed publikacją. Wypadek, tarcie o bandę lub przypadkowy spin nie mogą służyć jako przypadkowy pokaz driftu. Materiał o błędzie musi być celowy i jawnie opisany. Odrzucony plik i jego pochodne pozostają objęte aktualnymi blokadami.
