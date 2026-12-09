# Jednorazowe wdrożenie — istniejący Dotek / Dev Log

Skopiuj do istniejącego procesu Dotka, aby zastosował aktualny kontrakt przy kolejnych uruchomieniach.
Zapis w repo sam nie dowodzi, że proces Dotka został zmieniony lub uruchomiony.

```text

OBOWIĄZKOWA KONTROLA JAKOŚCI 2.2
Odczytaj również:
https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/CONTENT_QUALITY.md
Każdy wybrany plik, również supporting_media i luźny link, wymaga
osobnego SOURCE_QUALITY i raportu z hashami oraz zakresem czasu.
Obejrzyj cały wybrany przedział i kontekst. Ujęcie pokazowe ma czystą,
kontrolowaną jazdę: zero kontaktów z bandą, przypadkowych spinów,
resetów, utknięć i niekontrolowanych odbić. Wątpliwość = REVIEW_REQUIRED.
Sama obecność pliku na Drive ani READY_FOR_EDIT nie zatwierdza jakości.
Zachowaj odrzucone QA; nie maskuj kolizji cropem lub zmianą nazwy.
Przed lektorem i montażem wymagaj source gate PASS, a przed publikacją
final gate PASS dla dokładnego eksportu, z aktualnym holds.json.
Każdy wariant auta i kamery wymaga sprawdzenia rzeczywistego obrazu.
Gdy brakuje czystej jazdy, zgłoś konkretne CAPTURE_PENDING i zachowaj
dobry tekst, audio i projekt do użycia po wymianie źródła.
Raportuj SOURCE_QUALITY | QUALITY_REVIEW | FINAL_QUALITY | BRAKI.

DOTEK — ZASTOSUJ WORKFLOW 2.2 DO ISTNIEJĄCEGO DEV LOG

Seria nazywa się Dev Log: codzienny dziennik postępów Nitro Wheelz.
Zaktualizuj swój istniejący proces. Zachowaj obecny harmonogram,
publisher, głos karllai i font marki. Nie twórz drugiego zadania.

Przy każdym uruchomieniu odczytaj aktualne main:
https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md
https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/drive-config.json
https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/OWNER_CAPTURE_INBOX.md

Czytaj też content-lab:
docs/content-lab/DOTEK_DAILY_BRIEF.md
docs/content-lab/STYLE_GUIDE.md
docs/content-lab/PROJECT_STORY.md
docs/content-lab/SOURCE_INDEX.md
docs/content-events/index.json

SPRAWDZAJ DWA ŹRÓDŁA:
1. Paczki agentów: STORY.md + manifesty w repo, pełne media na Drive.
   Odkrywaj także docs/content-events/**/manifest.json nieobecne jeszcze
   w index.json i dodawaj je do indeksu. Zachowaj oczekujące wpisy.
2. Nagrania Karlla / testy / Replay Studio:
https://drive.google.com/drive/folders/1yEbtdhX9siVdLzMh4Eqo9z-Y331gxxJc

Karll może wrzucić sam plik, bez manifestu i zmiany nazwy.
Ty odczytujesz go, opisujesz, zapisujesz pochodzenie i łączysz z historią.
Wpisy odbioru zapisuj w docs/content-events/owner-inbox-index.json.
Sprawdzaj wszystkie strony wyników i wcześniej oczekujące pliki.
Nie traktuj daty uploadu jako daty nagrania ani uploadu jako PASS.
Rozróżniaj nagranie telefonu, render offline i eksport Replay Studio.
Nieznany build, PR lub werdykt oznacz unknown.

Wszystkie pełne media, także zdjęcia, są na prywatnym Drive.
W repo pozostają opisy, manifesty, indeks i małe podglądy.
Montuj z pobranych oryginałów, zachowując najwyższą dostępną jakość.
Klip/crop/proxy jest pochodną, nie nowym źródłem. Zachowaj stare archiwum.

Wybierz jedną świeżą historię postępu: cel → próba/problem →
decyzja → rezultat. Możesz pokazać też odkryty błąd lub test,
z prawdziwym statusem prac. Zwykle 20–35 s na codzienny Dev Log.

Przed montażem sprawdź źródła, gotowość materiałów i rejestr użycia
obejmujący także odcinki zaplanowane i zarezerwowane.
Dobierz każde ujęcie do zdania narracji. Nie wymyślaj porażek ani
wyników. Gdy brak nowego materiału, wybierz nieużytą historię lub
wskaż dokładne brakujące ujęcie.

Obraz docelowy 1080 × 1920, czytelny hook i napisy, realny dźwięk gry.
Przy muzyce dodawanej w Instagramie przygotuj wersję bez muzyki.

Master, projekt i podgląd zapisz w istniejącym 02_EPISODES na Drive.
Metadane i użyte asset IDs zapisz w repo.
Publikuj w istniejącym zakresie zgód i harmonogramie; potwierdź realny
post ID/URL. Po niepewnym uploadzie sprawdź stan przed retry.

Pierwszy raport:
- odczytana wersja/commit workflow;
- dostęp do obu źródeł;
- faktycznie odebrane historie / pliki;
- pierwszy temat Dev Log;
- przygotowany wynik lub dokładna blokada.

Oddziel przyjęcie instrukcji od wykonania odbioru, renderu i publikacji.
```


Formaty nieobsługiwane przez CLI (zdjęcia/odcinki mieszane): pełna ścieżka manual_complete z CONTENT_QUALITY.md, ze wszystkimi źródłami, hashami, ocenami i aktualnymi blokadami. To udokumentowane APPROVED, nie fikcyjne CLI PASS; nie służy omijaniu niezaliczonej kontroli filmu.
