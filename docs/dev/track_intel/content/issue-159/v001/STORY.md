# Practice, Club i Pro na tej samej drodze — w obu kierunkach

Szablon workflow v2.2. Przeczytaj [MEDIA_WORKFLOW.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md).

- Story ID / revision: `nti159-event-intel` / v001
- Seria: Dev Log
- Producent: agent (Claude Code, sesja zadania #159)
- CONTENT_PLAN: zapisany w claimie na #159 przed zmianami. Before = produkcyjne ekrany Buildera i wyścigu eventu Workshop z `cd4a658` oraz zrzuty LAB z Gate A (istniejące ID na Drive). Attempt = pośrednie zrzuty i wyniki, które zmieniły decyzję. After = render offline LAB z commita Fazy B: ta sama geometria × trzy tryby × oba kierunki, legenda i walidator, telefon w pionie, zgodność z produkcją.
- Workflow: 2.2 / workflow_commit_sha: `92e369e318fede5aaf5156c71b98988e1121fed6` (odczytany z main `7a96eea` na starcie i przed handoffem)
- Gałąź metadanych: content-lab. Paczka przygotowana na gałęzi zadania `claude/gracious-pascal-148eed` pod `docs/dev/track_intel/content/issue-159/v001/`. Docelowa ścieżka: `docs/content-events/2026-12-11/issue-159/a70e57291a250faa795fe4639cf337815d49393a/v001/`. Wspólny indeks aktualizuje kolektor.
- Zadanie / PR: [#159](https://github.com/karllondor/Nitro-Wheelz-/issues/159) · brak PR (Gate B, przegląd właściciela)
- Data zdarzenia / data zapisu / strefa: 2026-12-11 / 2026-12-11 / Europe/London
- Filar: Create
- Stan funkcji: lab
- Test właściciela: pending — prośba o akceptację UI na Gate B (#159)
- Materiały: READY_FOR_EDIT (pliki zweryfikowane metadanymi; SOURCE_QUALITY nadal REVIEW_REQUIRED)
- Manifest: [manifest.json](manifest.json)
- Drive folder: `1DPr6o8HQZUEv25cegNb348HIpYqwnyYg` — [2026-12-11_ISSUE-159_Nitro-Event-Intel_a70e572](https://drive.google.com/drive/folders/1DPr6o8HQZUEv25cegNb348HIpYqwnyYg) w `01_STORIES`
- Zastępuje manifest: brak

## Cel

Właściciel widzi na jednej mapie, gdzie Practice, Club i Pro wymagają driftu na tej samej drodze i w obu kierunkach. Widzi też, co geometria zakrętu w ogóle oferuje i dlaczego każda strefa jest poprawna albo nie. Kod oceniania (#29) zostaje nietknięty: widok tylko czyta to, co gra naprawdę generuje.

## Przebieg

| Etap / data | Co zrobiliśmy i co naprawdę wyszło | Feedback / decyzja / źródło | Asset ID |
|---|---|---|---|
| Before / 2026-12-11 | Gate A `cd4a658`. Gra maluje strefy Club/Pro (`event_layout.gd`), a LAB Fazy A rysuje pięć pasm Z1–Z5. Nic nie pokazuje ich razem, nie pokazuje odwrotnego kierunku, możliwości zakrętu ani powodu, dla którego strefa jest dobra. Referencja: produkcyjny Builder (Club, Pro) i scena wyścigu Workshop, w której test produkcyjny ustawia auto w strefie i liczy 42 kroki fizyki (OUTSIDE +20). | Kod #29 bez zmian; odwrotny kierunek = przebudowana droga i nowa generacja, nie lustro — koordynator na #159 | `nti159__before__prod_builder_club__v001`, `…builder_pro…`, `…drive_e30…`, `…drive_blue…` |
| Istotna próba | Sprawdzenie „stary układ na odwróconej drodze”: oczekiwano FAIL wszędzie. Na Workshop wyszło 0 FAIL, bo strefy na S-ach przypadkiem zachowują strony; walidator daje 7 (Club) / 14 (Pro) WARN. | Test sprawdza FAIL lub WARN i zapisuje liczby; zbieg okoliczności jest opisany, nie ukryty | — (tekst; raport testu) |
| Feedback / poprawka | Pierwsze zrzuty: półprzezroczyste panele na mapie, etykiety skalowane do całego ekranu, ucięta legenda, w pionie przyciski zajmują większość telefonu, wypełnienie stref zasłania farbę gry. | Nieprzezroczyste panele, etykiety w pikselach, legenda w dwóch kolumnach, w pionie dolny arkusz z zakładkami LEGEND / VALIDATOR / DETAILS, półprzezroczyste strefy | `nti159__attempt__02_workshop_club_first_ui__wip__v001`, `nti159__attempt__30_portrait_workshop_club_first_ui__wip__v001` |
| After / evidence | 34 zrzuty z czystego commita `a70e572`: Workshop, Fuji i Touge w Practice/Club/Pro na identycznej geometrii (ten sam hash) i w obu kierunkach, szczegóły (wskazówki Practice, sama farba gry, sama nakładka, kandydaci vs strefy oceniane, obrys auta), krawężniki Fuji, Sweepers jako LAB what-if, trzy widoki pionowe telefonu i podgląd toru zapisanego w Builderze. Test produkcyjny powtórzony na `a70e572`: te same ślady eventu i teksty UI. | Stop na Gate B; Faza C dopiero po akceptacji właściciela | `nti159__01_…` … `nti159__34_…` |

Brak nieudanej próby technicznej poza opisanymi. Brak historycznego capture: nie dotyczy — before wyrenderowano w tej sesji tym samym testem produkcyjnym.

## Pochodzenie i warunki

- `archive_commit_sha`: nie dotyczy — pliki są tylko na Drive.
- `depicted_code_sha`: after = `a70e57291a250faa795fe4639cf337815d49393a` (czyste drzewo); before = `cd4a658021551a4ce3e632619b92f6d27ea5fcb9`; attempt = `cd4a658` + niezacommitowany WIP tej sesji.
- Source kind: offline_render · Capture origin: new_capture.
- Metoda / renderer: `tools/track_intel/event_capture.sh` (after/attempt) i `game/tests/event_workshop_test.gd` z `NITRO_EVENT_CAPTURES` (before). Godot 4.7.2 GL Compatibility pod xvfb, `llvmpipe (LLVM 20.1.2, 256 bits)`, OpenGL 4.5 Mesa 25.2.8, kontener w chmurze bez GPU. 1920×1080 i 1080×1920 PNG (LAB), 1280×720 (produkcja).
- Kamera: ortograficzna z góry (LAB); kamera testu produkcyjnego (before). Ustawienia każdego ujęcia i hashe w `shots.json` (na Drive) i w manifeście.
- Audio: brak.
- Jazda: tylko skryptowe ustawienie auta w strefie i 42 kroki fizyki w ujęciach before z testu produkcyjnego (bez człowieka, bez AI).

## Wynik

Faza B działa jako osobny LAB tylko do odczytu. Strefy oceniane pochodzą z niezmienionego `event_layout.gd` na prawdziwym torze, a odwrotny kierunek to przebudowana droga, nie lustro. Walidator strukturalny podaje stację w metrach, powód i sugestię, ale nic nie edytuje; walidacja dynamiczna: NOT RUN. Testy: 519 sprawdzeń Fazy B i 399 Fazy A bez błędów, pełna regresja gry: exit 0 (130 testów). Otwarte: akceptacja UI właściciela na Gate B oraz decyzje z GATE_B.md (Builder, obwiednia PRO, szew startu, próg SPACING).

- Ten materiał pokazuje: co gra ocenia w każdym trybie na tej samej geometrii i w obu kierunkach, co oferuje geometria zakrętu, granice i krawężniki oraz powód i stację każdej uwagi walidatora.
- Ten materiał nie dowodzi: że linia da się przejechać (walidacja dynamiczna NOT RUN), zachowania AI, trajektorii (niedostępne), prędkości ani kąta (brak kalibracji), dotyku ani wydajności telefonu.
