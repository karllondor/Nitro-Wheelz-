# Gotowa instrukcja dla agentów Nitro — zapis procesu dla Content Lab

Poniższy blok można dołączyć do polecenia dla agenta wykonującego zadanie. Jest dodatkiem do obecnego QA, a nie zmianą zasad integracji gry.

```text
NITRO WHEELZ — CONTENT HANDOFF

Po każdym istotnym etapie aktualnego zadania zostaw materiał dla Dotka.
Przeczytaj standard na branch content-lab:
docs/content-lab/README.md
docs/content-lab/STYLE_GUIDE.md

Pracuj w dotychczasowej izolowanej gałęzi zadania. Nie przełączaj
współdzielonego checkoutu na content-lab i nie edytuj wspólnego indeksu.

Zapisz osobną paczkę:
docs/content-events/YYYY-MM-DD/task-ID/source-SHA/

1. STORY.md: cel gracza, stan przed zmianą, próba, co nie zadziałało,
   feedback/wybór, obecny rezultat, co nadal jest otwarte.
   Krótko i po ludzku. Dla każdej zmiany wskaż plik obrazu/audio/klipu.
2. Zrób Before i After z tej samej kamery, skali i oświetlenia,
   chyba że właśnie oświetlenie jest przedmiotem zmiany.
3. Zachowaj prawdziwe nieudane próby pod osobnymi nazwami.
   Nigdy nie odtwarzaj sztucznie błędu tylko dla storytellingu.
4. Zapisz czysty klip 6–10 s, jeśli dostępny renderer i temat tego wymagają.
   Preferowane 1080x1920, 30 FPS; 60 FPS jeśli faktycznie uzyskane.
   Około 1 s zapasu na początku i końcu mieści się w długości klipu.
   Dla stills preferuj 1080x1080 lub 1080x1920, duży obiekt i małe marginesy.
5. Eksportuj oddzielne widoki zamiast wyłącznie arkusza 3x3.
   Obrazy landscape ogranicz; zachowaj też oryginał, nie rozciągaj auta.
6. Podaj commit/source state, build, datę, metodę capture, faktyczną
   rozdzielczość/FPS, status funkcji oraz czy pokazano prawdziwy telefon.
   Test headless lub render offline nie potwierdza działania na urządzeniu.
7. Dla audio nagraj before/after w porównywalnych warunkach RPM/load,
   zachowaj WAV i zaznacz, czy to faktyczny dźwięk gry.
8. Wskaż materiały nadające się do publikacji w istniejącym zakresie
   zgody Karlla. Zachowaj referencje tylko do analizy, jeśli nie są
   materiałem do wykorzystania w publicznym filmie.

Wykorzystaj istniejące capture scripts i Cinematic Replay Studio tam,
gdzie znajdują się w aktualnie używanej wersji. Odczytaj źródła i head
przed użyciem. Nie implementuj drugiego systemu replay od zera.

Jeżeli capture jest niedostępny, zapisz capture_pending wraz z dokładną
sceną, kamerą, wejściem i komendą odtworzenia. Nie fabrykuj obrazów
ani oznaczeń PASS. Poinformuj w handoffie, czego brakuje workerowi.

Nie nadpisuj starych etapów i zaakceptowanych referencji. Nie dodawaj
sekretów, surowych próbek głosu i prywatnych ekranów do publicznego repo.
Zwykły Git zawiera krótkie notatki/manifest/miniatury. Duże masters
trafiają do wybranego trwałego magazynu, wskazanego w manifeście.

W końcowym handoffie dodaj:
CONTENT STORY | SOURCE SHA | BEFORE | ATTEMPT | AFTER | CLIP/AUDIO |
FEATURE STATUS | CAPTURE METHOD | MISSING MATERIAL | NEXT SHOT.

To zadanie nie zmienia uprawnień do merge, release, publikacji gry
ani nie deklaruje automatycznego uruchomienia kolektora.
```

## Co wymaga jednorazowego wdrożenia

Agent wdrożeniowy powinien dołączyć krótki odnośnik do tego kontraktu do aktywnych instrukcji pracy po normalnym review, przygotować helper tworzący paczkę, pomiar ffprobe/hash i indeks. Powinien użyć rzeczywistego PR/capture jako próby całej ścieżki. Samo dopisanie dokumentu na `content-lab` nie zmusi agentów na innych gałęziach do jego odczytu.

Przed zmianą aktywnych instrukcji sprawdź aktualne `AGENTS.md`, `CLAUDE.md`, handoff i branch. Nie zastępuj ich instrukcjami z historycznej gałęzi.
