# Wyniki eventów: poprawka przeszła testy i trafiła do QA

- Story ID / revision: `issue-128-event-results-persistence` / **v003**. Seria: Dev Log.
- Zadanie [#128](https://github.com/karllondor/Nitro-Wheelz-/issues/128) · [PR #129](https://github.com/karllondor/Nitro-Wheelz-/pull/129).
- Poprzednia rewizja: [v002](../v002/manifest.json). Wszystkie wcześniejsze oryginały, IDs i manifesty pozostają zachowane.
- WORKFLOW_REF: `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, workflow 2.1, ponownie odczytany przed tym przekazaniem.
- CONTENT_PLAN: zachować rzeczywistą kolejną porażkę Androida, jej pełny oryginalny artefakt i użyteczne kadry, następnie zapisać wynik nowego CI oraz faktyczne scalanie, oddzielnie od dostarczenia APK i akceptacji telefonu.
- Stan zapisany: **6 grudnia 2026, 23:27 UTC / Europe/London**.
- Funkcja: **MERGED_QA**. Sprawdzony kandydat: `6b91204684213d2dfcff64fd51bd8ba75f5132d9`. [Rzeczywisty merge QA](https://github.com/karllondor/Nitro-Wheelz-/commit/634836da509bf833c24d3d9f1f8c7696a07d659c): `634836da509bf833c24d3d9f1f8c7696a07d659c`.
- CONTENT_STATUS: **CAPTURE_PENDING dla obrazu wyników gry po poprawce**. Fizyczny telefon: **NOT RUN**. Wydanie QA69: **APK wyeksportowane i zweryfikowane; oba testy emulatorów po scaleniu PASS**, [run 47715408522](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47715408522).
- [Manifest v003](manifest.json) · [prywatny folder dowodów](https://drive.google.com/drive/folders/1FharfL2voMKtgQqgX40boNdF56LFhIHU).

## Cel dla gracza

Ukończony event ma zachować wynik, a historia własnej lub tymczasowej trasy powinna być dostępna także po ponownym uruchomieniu gry. Punkt wyjścia stanowią dwa prawdziwe zgłoszenia Karlla: PRO / TERIJAKI / 49 367 punktów oraz PRACTICE / MY TOUGE CIRCUIT / 20 681 punktów, oba z komunikatem o braku zapisu. [Pierwsze źródła i diagnoza](../v001/STORY.md).

W poprzedniej próbie pełne CI znalazło jeszcze zbyt wysoki przycisk RECORDS w oknie 800 × 600. Zostało to odtworzone i poprawione bez zmiany limitu testu. [Historia FAIL → PASS układu](../v002/STORY.md). Ta rewizja zachowuje kolejny rzeczywisty etap, dotyczący środowiska Androida.

## Rzeczywisty problem w API36

Kandydat `42ec4cb161d1bc07722a9dd4bb96e68608bb4d54` przeszedł [pełny Godot](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47711670717), [foundation](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47711670702), [desktop](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47711670666) i Android API35. [API36 w runie 47711670655](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47711670655) pozostał FAIL: pierwsze BACK nie wróciło z Developer, a kolejne sprawdzenia strony głównej także nie przeszły.

Oryginalne kadry pokazują **Viewing full screen / Got it** — komunikat SystemUI nad ekranem Developer. Pierwszego BACK nie ma w logu aplikacji. Główny wykonawca i audytor potwierdzili przechwycenie wejścia przez systemową nakładkę. Zachowano pełny werdykt i źródła; nie oznaczono tej próby jako PASS.

| Źródło | Co rzeczywiście pokazuje | Link |
|---|---|---|
| Pełny oryginalny artefakt API36 | Wszystkie osiem oryginalnych screenshotów, log, werdykt i sześć plików testu aktualizacji. | [ZIP](https://drive.google.com/file/d/1rw_VtIN4-UmTuzlDC7XU0OHgnHujQ8Nx/view?usp=drivesdk) |
| `ux-dev-top.png` | SystemUI „Viewing full screen” nad początkiem Developer. Oryginał 720 × 1280. | [PNG](https://drive.google.com/file/d/1_hehUKaztwFI6PGTWGcijFhwLDPwrQPy/view?usp=drivesdk) |
| `ux-main-back.png` | Nakładka nadal obecna przy stanie zarejestrowanym podczas sekwencji BACK. Oryginał 720 × 1280. | [PNG](https://drive.google.com/file/d/11HIX6NJ2-dILFHS8iRbmgEM9p6kU-rgX/view?usp=drivesdk) |

Rzeczywiście testowane APK pochodziło z **refs/pull/129/merge @ `e7b70197aedd8369895b10ed79d6a8d5c37d0854`**, powiązanego z head `42ec4cb`. Job `146278550899` zapisuje ten merge SHA, wersję 0.1.69 / code69 i checksum APK. Manifest oddziela head PR od faktycznego testowanego merge builda.

## Korekta setupu i nowy wynik

W `6b912046` zmieniono wyłącznie helper, harness/testy i dokumentację. Helper rozpoznaje dokładne etykiety w oknie należącym do `com.android.systemui`, sprawdza granice aktywnego przycisku, dopuszcza najwyżej jeden tap i potwierdza zniknięcie nakładki przed mierzonym wejściem. Nie używa przycisków gry ani BACK do setupu. Zachowuje oryginalne screenshoty, XML i dump okien. [Zmiana](https://github.com/karllondor/Nitro-Wheelz-/commit/6b91204684213d2dfcff64fd51bd8ba75f5132d9).

**W rzeczywistym nowym uruchomieniu obie wersje Androida przeszły test, ale we wszystkich ośmiu etapach każdej wersji nakładki nie było. Helper nie wysłał więc żadnego wejścia.** Brak `dismissal.txt` i `after.xml`; pozytywna ścieżka usunięcia nakładki **nie została przećwiczona na emulatorze**. To ograniczenie pozostaje jawne mimo przechodzących testów jednostkowych helpera.

Obie wersje zachowały sześć zapisanych plików bajt w bajt przy aktualizacji QA68 → QA69. Zmierzone przewijanie, systemowy `KEYCODE_BACK`, okna potwierdzeń, Garage i HUD przeszły testy. Próba gestu krawędziowego w API36 została opisana przez istniejący test jako **„not delivered by this emulator — not counted”**. Nie przedstawiamy jej jako zaliczonego dostarczenia gestu.

Nowe powtarzalne kadry bez nakładki nie zostały ponownie kopiowane na Drive. Zachowano dokładne odwołania i zweryfikowane sumy oryginalnych artefaktów:

| Artefakt z [runu 47713524137](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47713524137) | Rozmiar | SHA-256 |
|---|---:|---|
| [API35, ID 16014079351](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47713524137/artifacts/16014079351) | 15 586 540 B | `c030012b3f7a81a209887ae404af31921560371680eed4c19fc73f566aadb67e` |
| [API36, ID 16015120729](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47713524137/artifacts/16015120729) | 15 586 101 B | `a474de64a9dc0054380d39196a7d3ec7d74ce1f586702cb5f8beef919edfe21a` |

## Końcowe bramki i faktyczne scalanie

Dla dokładnego head `6b912046` końcowy zestaw ma **6 SUCCESS i 2 oczekiwane SKIPPED**: foundation i Godot dla PR oraz push, desktop i Android przeszły. Web jest pomijany według istniejącej polityki; osobny `qa-device` jest przeznaczony dla pliku instalacyjnego po pushu QA. Oba preflighty Androida zostały już wykonane wewnątrz zadania `android`. [PR i jego checks](https://github.com/karllondor/Nitro-Wheelz-/pull/129).

[Pełny log Godot PR](https://drive.google.com/file/d/1HSUm8YHJA5JTwrikxjXKA3cUAzaWDUIj/view?usp=drivesdk) zachowuje wszystkie ostrzeżenia i wyniki z [runu 47713524095](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47713524095), job `146284484899`. Pokazuje PASS ośmiu zakończeń open/closed, poprawne bankowanie i metadane, odmowy zapisu oraz osobny proces odczytujący standard/Practice/Club/Pro i otwierający rekordy tymczasowej trasy z profilu. Rzeczywisty checkout tego testu: merge `5b56562cf435a7728ca995df6f7a290109301d88`. [Push Godot 47713518569](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47713518569) również zakończył się PASS.

PR #129 został następnie scalony do **qa-channel** jako `634836da509bf833c24d3d9f1f8c7696a07d659c`. Zdalny odczyt potwierdził drzewo `db8cd9ee666dc6074252d9b01b52ad06ceea048f` — identyczne z drzewem przetestowanego kandydata — oraz rodziców QA68 i `6b912046`.

[Wydanie QA69 po scaleniu](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47715408522) zakończyło się **SUCCESS**. Rzeczywista budowa Androida `146290398837` oraz osobne bramki API35 `146290971802` i API36 `146290971755` przeszły. Źródłem wydanej paczki jest merge `634836da`, a nie tymczasowy merge PR.

Gotowy **Nitro-Wheelz-QA_v0.1.69_code69_634836da.apk** ma 152 610 879 bajtów i SHA-256 `a6c89c46635257128f0bc27f1800c792d01bacb68889a5c595952f08b7009340`. Root i agent contentowy niezależnie przeliczyli hash rzeczywistego APK; zgadza się z oryginalnym sidecarem i logiem CI. Podpis, pakiet i tożsamość aktualizacji przeszły weryfikację root.

| Artefakt rzeczywistego wydania | Rozmiar ZIP | SHA-256 ZIP |
|---|---:|---|
| [APK · 16015385534](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47715408522/artifacts/16015385534) | 133 353 712 B | `d192f7413af156f88bdd4b2ac4cf0348ae361f100970360ea0e9990cff03339f` |
| [API35 · 16014289669](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47715408522/artifacts/16014289669) | 15 586 567 B | `7b63dc425366a1e14d7124f82c1cf6036082f53a6d7ae364ef0acfd6c21e4bdf` |
| [API36 · 16015860973](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47715408522/artifacts/16015860973) | 15 586 236 B | `e4747f9887b270d337ab9828e4566fa23109ce6b7de36c4d5ff9ff47b12e0816` |

W obu rzeczywistych testach po scaleniu sześć plików zapisu pozostało identycznych bajtowo po aktualizacji 68→69. Pomiary swipe, systemowego BACK, dialogów, Garage i HUD przeszły. Wszystkie osiem etapów przygotowania na każdej z dwóch wersji systemu wykazało brak nakładki i nie wysłało wejścia. Także tutaj dodatnie zamknięcie nakładki nie zostało wykonane na emulatorze. Próba gestu krawędziowego API36 nie została dostarczona przez emulator i zgodnie z istniejącą polityką nie jest liczona jako zaliczona.

Artefakty instalacyjne gry pozostają w kanonicznym Actions; nie powstały ich kopie w magazynie contentowym. To osobne, rzeczywiste dowody wydania po scaleniu. Nadal nie stanowią akceptacji na fizycznym telefonie Karlla ani nagrania ekranu eventu po poprawce.

## Zachowanie źródeł i weryfikacja

Cztery wcześniejsze źródła z v002 mają te same asset IDs, Drive IDs i bajty. Dodano wyłącznie pełny artefakt nieudanej próby API36, dwa użyteczne oryginalne PNG i pełny log końcowego Godot PR. Powielone identyczne kadry `ux-gesture`/`ux-dev-top` i `ux-dev-scrolled`/`ux-main-back` pozostały w oryginalnym ZIP, bez osobnych duplikatów uploadu.

| Nowy zapis na Drive | Rozmiar | SHA-256 |
|---|---:|---|
| Artefakt API36 FAIL | 3 820 470 B | `75a46a5be734093c4590f5ea49e9ea82eca6fe370bfbb8885bacb6e3f4c6259c` |
| Developer + SystemUI PNG | 294 791 B | `75cd01a62686553ed36759ceb363652a000fac9f39d2c12f27e09d5e55e0bee7` |
| Stan BACK + SystemUI PNG | 282 837 B | `a1c76ac71a58d203598204ab7bb33a72769f7314c9aabeee288708184c75d8ef` |
| Pełny Godot PR log | 627 400 B | `d1d74d3bf693436134464e8933dd89052025b4250fde016a8ffb16a93463a8dc` |

Każdy upload sprawdzono przez odczyt metadanych: nazwa, właściwy folder, rozmiar i zgodny przechowywany SHA-256. ZIP odpowiada także digestowi GitHub artifact `16014410058` i przechodzi kontrolę integralności. Osobne PNG są identyczne bajtowo z właściwymi wpisami w ZIP. Nie wykonywano skalowania, kadrowania ani ponownego kodowania obrazów. Czas uploadu nie zastępuje czasu capture.

## Dla Dotka i pozostałe braki

Ta historia ma prawdziwy przebieg: zgłoszenie brakujących wyników → poprawka zapisu → błąd małego okna → poprawka układu → nieudany pomiar pod systemowym komunikatem → pełne bramki i merge QA. Materiały o SystemUI ilustrują diagnostykę emulatora, nie rezultat zapisywania eventu.

Nadal brakuje obrazu zapisanych wyników po poprawce oraz fizycznego testu telefonu po restarcie. Lokalny Xorg wcześniej nie otworzył gniazd i nie powstał z niego obraz after. Nie deklarujemy odzyskania dawnych 49 367 ani 20 681 punktów. Dokładne buildy pierwotnych zrzutów Karlla pozostają nieustalone.

Brak rezerwacji lub publikacji odcinka, brak nowego harmonogramu i brak zmian wspólnego indeksu. Nowe rzeczywiste materiały po poprawce powinny dostać własne asset IDs i kolejną rewizję. Zmiany samego statusu budowy nie wymagają pozornej nowej historii ani duplikowania źródeł.
