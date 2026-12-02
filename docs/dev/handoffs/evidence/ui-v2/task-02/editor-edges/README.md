# Edytory przy krawędziach ekranu i wspólny HUD Drift Parku

[Bieżące zrzuty i poprzednia pełna galeria w ZIP](nitro-wheelz-ui.zip) · [Podgląd sześciu ekranów](podglad.jpg)

Początek tej korekty to `54e325bd3cfa8187af1b4d8a7df76b34d2688806`. Kod sprawdzony w gałęzi `feat/v0165-ui-v2-creative-tools` kończy się na `ec2e8165fcc66eac3b3a88921b6930afd9457fd3`.

## Menu i edytory

Skrót Developer ma wektorową ikonę {/} i korzysta ze wspólnego górnego paska na stronach menu głównego. Back wraca na stronę, z której otwarto Developer. Skrót pomija pierwsze powitanie i sam ekran Developer.

Node Editor, oba widoki Terrain Builder i Track Builder 3D mają prostokątne przyciski we wspólnej skórce. Obszar dotykowy rzędu ma 88 jednostek w mobilnym układzie projektowanym na szerokość 720, wobec poprzednich 54 w Node i Terrain. Desktop korzysta z 48 jednostek i własnego rozmieszczenia. Przyciski w 3D reagują również na zmianę rozmiaru okna. U góry i dołu interaktywny obszar kończy się na rzeczywistej bezpiecznej krawędzi okna. Gra przelicza obszar zwrócony przez system do współrzędnych widoku, co zapobiega ponownemu odliczeniu przestrzeni, którą system już wyłączył z okna.

| Pomiar mapy względem całego okna | Node Editor | Terrain Builder podczas rysowania | Track Builder 3D |
| --- | ---: | ---: | ---: |
| 720 × 1280, bez wcięć | 69,1% | 68,8% | 79,1% |
| 1280 × 720 | 69,7% | 70,0% | 78,5% |
| 720 × 1280, symulowane wcięcia 54 / 42 | 61,6% | 61,3% | — |

Poprzednie zrzuty poglądowe w pionie zawierały symulowane wcięcia. Przy tych samych wcięciach poprzednie wyniki Node i Terrain wynosiły 72,2% i 70,6%. Różnica wynika głównie z większej powierzchni przycisków. W galerii osobno pokazano Node Editor na płaskim ekranie i z wcięciami.

## Drift Park

Wyścig, swobodna jazda po Parku i lekcje używają klas HUD-u i kontrolek z gałęzi Task 03. Włączono kod i zasoby PR #99 z rewizji `db042fc6a59c113687a48c520e82aaa2cd7a46a8`, zachowując istniejące style menu z Task 02. Lekcja odczytuje położenie pedałów i kierownicy z aktywnej warstwy dotykowej. Powitanie pokazuje etykiety obok przyrządów. W aktywnej lekcji pozostaje wyróżnienie ćwiczonego elementu. Na PC instruktor pomija opisy niewidocznych kontrolek dotykowych.

## Weryfikacja

Godot 4.7.2, Linux x86_64, X11, renderer OpenGL Compatibility i Mesa llvmpipe. Archiwum zawiera 37 aktualnych obrazów w pełnej rozdzielczości oraz osobno opisaną poprzednią galerię. Ten przebieg badał układ telefonu i PC w oknie gry.

- Przeszły testy menu i powrotu z Developer, rysowania i zapisu w Track Builder 3D, dotyku w Terrain Builder, nawigacji edytorów, lekcji Parku, mapy HUD-u, minimapy i układu PC/Web. Creative Tools sprawdzono w 720×1280, 1080×2340, 1280×720 i 800×600. Test 3D sprawdza oba brzegi, wysokość kontrolki, dwa rzędy akcji oraz brak nakładania się mapy i narzędzi.
- Oba przebiegi z obrazem przeszły kontrolę wejścia do Developer i powrotu na stronę źródłową, a także tożsamości skryptów HUD-u w wyścigu i obu trybach Parku. W testach Godota użyto oddzielnych profili użytkownika. Przy zamykaniu części sesji z dźwiękiem Dummy silnik zgłosił dwie pozostające referencje do zasobów.
- Przeszło 8 testów Pythona w tests oraz 41 w tools. Zaktualizowano odczyt klawiszy i pozycji przyrządów w narzędziu QA do wersji HUD-u z PR #99. Kontrola projektu i limitu dużych plików przeszły.
- Test `ui_v2_touch_contract.gd` odtworzył dwa udokumentowane wcześniej przypadki restartu solo. Wpis dotyku Pause może pozostać z neutralnymi osiami po puszczeniu palca w oknie pauzy. Bezpośredni restart z przytrzymanym gazem i ręcznym może zachować ich wartości. Źródłowy raport Task 03 odnotowuje oba przypadki. [Raport Task 03](https://github.com/karllondor/Nitro-Wheelz-/blob/db042fc6a59c113687a48c520e82aaa2cd7a46a8/docs/dev/handoffs/issue-97-20261202-astra-ui-v2-task-03.md)
- W wyeksportowanej grze Linux rzeczywistymi zdarzeniami X11 otwarto Developer w prawym górnym rogu, wrócono do menu i kolejno otwarto Track Builder 3D, Node Editor z pomocą oraz Terrain Builder od wyboru kraju do rysowania.
- Fizyczny telefon z Androidem, Windows, sprzętowy kontroler i mobilna przeglądarka pozostają niezweryfikowane w tym przebiegu. Odbiór wizualny pozostaje po stronie właściciela.
