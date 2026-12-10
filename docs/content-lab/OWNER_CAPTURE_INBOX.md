# Dev Log — odbiór nagrań Karlla

Workflow 2.2 · 9 grudnia 2026. Kanoniczna instrukcja: [MEDIA_WORKFLOW.md](MEDIA_WORKFLOW.md).
Konfiguracja i ID: [drive-config.json](drive-config.json).

## Dla Karlla

Wrzuć film, zdjęcie, nagranie ekranu lub eksport Replay Studio do
[04_KARLL_TESTS](https://drive.google.com/drive/folders/1yEbtdhX9siVdLzMh4Eqo9z-Y331gxxJc).
Możesz przesłać sam plik w jego oryginalnej jakości. Manifest, folder tematyczny i zmiana nazwy nie są wymagane.

Opcjonalnie dopisz build, PR i jedno zdanie o wyniku, np. „v0.1.68 — PR117 — STOP działa, poświata za mocna”.
Może to być nazwa pliku lub krótka notatka tekstowa obok nagrania. Bez notatki Dotek nadal odbiera materiał,
a nieznane dane zapisuje jako unknown. Samo przesłanie nie oznacza akceptacji funkcji.

## Dwa wejścia jednego istniejącego procesu

Przy każdym zwykłym uruchomieniu Dotek sprawdza:
1. manifesty agentów i oczekujące paczki w content-lab:docs/content-events/index.json;
   wykrywa też pliki docs/content-events/**/manifest.json nieobecne jeszcze w indeksie i rejestruje je;
2. nowe, zmienione oraz wcześniej oczekujące pliki w folderze 04_KARLL_TESTS.

Folder istnieje i jest miejscem dostarczania materiałów. Ten dokument nie instaluje obserwatora
folderu, nie uruchamia uśpionego Dotka i nie tworzy nowego harmonogramu. Odbiór jest krokiem w jego
istniejącym procesie, zgodnie z [DOTEK_START_PROMPT.md](DOTEK_START_PROMPT.md).

## Procedura odbioru

1. Odczytaj faktyczne ID folderu z konfiguracji. Listuj pliki z uwzględnieniem wszystkich stron;
   jeśli narzędzie zwraca częściowy wynik, kontynuuj stronami lub zapisz ograniczenie.
2. Porównaj Drive file ID, modified time i dostępny checksum z rejestrem
   content-lab:docs/content-events/owner-inbox-index.json. Odczyt obejmuje też pending IDs;
   sam kursor daty nie wystarcza.
3. Pomiń plik instrukcji i inne administracyjne pliki na podstawie treści/typu. Dla nowych mediów
   odczytaj metadane, pobierz oryginał i sprawdź rzeczywiste parametry.
   Zachowaj plik w jego dotychczasowym folderze; do katalogowania wystarczy wskazanie jego ID.
4. Utwórz stabilne asset_id i shot_id. Zapisz oryginalną nazwę, file ID, folder, rozmiar,
   checksum, detected_at, uploaded_at, modified_at i captured_at, jeśli ustalone.
   Czas przesłania na Drive nie zastępuje czasu nagrania.
5. Rozpoznaj source_kind na podstawie dowodów: device_recording, replay_studio, replay_data,
   offline_render, other lub unknown. Eksport Replay Studio może pokazywać przebieg jazdy,
   lecz nie dowodzi płynności renderowania na telefonie. Plik danych replay wymaga odtworzenia
   przez istniejące narzędzie; nie jest automatycznie gotowym filmem.
6. Powiąż z zadaniem, wersją i historią tylko wtedy, gdy wspierają to nazwa, notatka, widoczny
   build, metadane lub inne konkretne źródło. W przeciwnym razie related issue/PR i build
   pozostają nieznane. Dopuszczalna jest historia „test gry — build nieustalony”.
7. owner_test.status = pass/fail/notes wyłącznie według rzeczywistego feedbacku Karlla;
   zapisz jego źródło. Brak werdyktu to unknown. Upload ani wygląd pojedynczej klatki nie
   zastępują oceny właściciela.
8. Zapisz krótki STORY.md i zgodny manifest w unikalnej ścieżce, np.
   docs/content-events/YYYY-MM-DD/owner-capture-<Drive-file-ID>/source-unknown/v001/.
   Nowy materiał możesz też powiązać jako kolejną wersję istniejącej historii bez duplikowania
   tego samego pliku na Drive. Użyj znanego SHA zamiast source-unknown, gdy jest potwierdzony.
9. Sprawdź dostępność, treść i przydatność mediów. Przed wykorzystaniem zastosuj CONTENT_QUALITY.md: nagranie Karlla również wymaga SOURCE_QUALITY dla dokładnych zakresów. Przyjęcie pliku i owner PASS funkcji nie zatwierdzają estetyki ujęcia. READY_FOR_EDIT bez osobnej oceny jakości nie pozwala rozpocząć montażu. READY_FOR_EDIT dotyczy użytecznego materiału,
   nie ukończenia funkcji. Unknown build może pozostać jawny; brak dostępu, uszkodzony plik
   lub niepewna zawartość zostają VERIFYING/BLOCKED z konkretnym powodem.
10. Jeden istniejący proces Dotka aktualizuje rejestr i indeks. Przed zapisem odczytaj ich
    bieżącą wersję i zachowaj cudze wpisy. Przy konflikcie pobierz nowszą wersję i połącz wpisy;
    nie używaj force-push. Dopiero po zapisie oznacz dany stan pliku jako przetworzony.

## Minimalne dane rejestru odbioru

- Drive file ID + observed modified time + checksum, kiedy dostępny;
- asset_id, shot_id, story/manifest path i manifest revision;
- detected_at, uploaded_at, captured_at oraz źródło ustalenia dat;
- origin=karll, source_kind, build/PR i dowód przypisania;
- owner_test.status i źródło werdyktu;
- ingestion_status, pending_reason, last_checked_at;
- rezerwacja episode_id i użycie w draft/scheduled/published.

Zachowaj nieznane wartości. Istniejące manifesty workflow 2.0 pozostają czytelne; pola 2.1 są
dodatkowe i nie wymagają migracji. Pełne prywatne notatki zostają na Drive; Git zawiera krótki
opis bez zbędnych danych osobowych. Domyślny zakres wykorzystania nagrań Karlla w tym folderze
to content Nitro Wheelz; przypadkowe prywatne ekrany/notyfikacje należy wyciąć z pochodnej,
zachowując oryginał. Przy niejasnej zawartości wskaż konkretny fragment do wyjaśnienia.

## Jakość i powtórki

Pobieraj plik źródłowy, nie preview odtwarzacza. Oryginały pozostają bez zmiany rozdzielczości,
FPS i kodowania. Fragmenty 5–10 s, kadry, proxy i napisy mają własne pliki i powiązanie do źródła.
Crop/reencode/inna nazwa nie tworzą nowego ujęcia. Sprawdź rejestr odcinków opublikowanych,
zaplanowanych i zarezerwowanych. Starsze nieznane użycie pozostaje unknown.

## Raport po uruchomieniu

Liczba nowych/zmienionych/oczekujących plików; przyjęte story IDs; co nadaje się do Dev Log;
konkretny brak; rzeczywisty link do przygotowanego lub opublikowanego odcinka.
Nie raportuj odebrania plików, jeśli sprawdzono tylko dokumentację.

