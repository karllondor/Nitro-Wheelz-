# Replay UI — notatka dla Dotka

Powiązanie: [PR #118](https://github.com/karllondor/Nitro-Wheelz-/pull/118), Task 02B. To osobny wątek względem A86 i Wheel Factory. Nie przedstawiać całej paczki pilota jako jednej chronologii zmian.

**Pochodzenie:** plik pobrano z commitu archiwizującego `53baab7f075316357702c1e2e966c55eea08dd01`. Nie ustalono osobnego SHA kodu przedstawionego w MP4. Obecność nagrania w danym commicie nie dowodzi, że zostało wyrenderowane z dokładnie tego kodu; późniejsze poprawki opisane w handoffie nie muszą być widoczne w starszym nagraniu.

## Przebieg udokumentowanych prac

**Cel.** Uporządkować obsługę kinowego replaya: odtwarzanie, przewijanie, wybór kamery, ręczne kadrowanie i zapis.

**Próba / punkt wyjścia.** Handoff porównuje wcześniejsze dwa rzędy ukośnych przycisków tekstowych z panelem opartym na okrągłych ikonach, większym pomarańczowym Play/Pause, cienkiej osi czasu oraz skróconych wskazaniach kamery i prędkości.

**Informacja zwrotna i weryfikacja.** Dokument opisuje kolejne korekty wysokości panelu, marginesów i rozstawu rzędów. Nie podaje pełnej rozmowy z właścicielem; nie dopisywać cytatów ani emocji. Osobny test kamery wykazał gwałtowny skok w kontrolowanej sytuacji z przeszkodą. Był to test diagnostyczny, nie pomiar normalnej jazdy na telefonie.

**Zmiana.** Uporządkowano panel i odstępy, zachowując obszary dotyku. Handoff opisuje też sprawdzanie kandydatów na ujęcie w rytmie nagrania, używanie właściwego punktu widoczności dla detali i przygotowywanie kolejnego ujęcia z wyprzedzeniem.

**Stan opisany w checkpointcie.** Dokument raportuje pozytywne testy eksportu Linux i przeglądarki, sterowania oraz wybranych zachowań kamery. Zawiera również otwarte komunikaty przy zamykaniu procesów. W chwili odczytu PR pozostawał otwarty i oznaczony jako draft. Nagranie nie dowodzi wdrożenia do wersji produkcyjnej.

**Następne kroki / braki.** W handoffie testy fizycznego telefonu i odsłuchu są oznaczone jako niewykonane. Do publikacji prezentującej jakość gry potrzebny jest aktualny, czysty master pionowy, nagrany dla konkretnego tematu. Nie obiecywać poprawy FPS na telefonie na podstawie tych testów.

## Co dokładnie zawiera pilot

`07_portrait_controls_pr118_diagnostic.mp4` to autentyczne nagranie diagnostyczne: **390 × 844, 12 sekund, 30 fps, 360 klatek, brak ścieżki audio**. Handoff opisuje je jako kolejne próbki framebufferów Godota. To Linux w rozmiarze telefonu, nie nagranie z fizycznego Androida i nie master 1080 × 1920.

Handoff przypisuje klipowi demonstrację przewijania, skoków czasowych, Play, zmiany kamery, pauzy, prędkości, wyboru ujęcia, ręcznego obrotu, czystego podglądu zdjęcia, Apply, Save i wznowienia. Obejrzane klatki potwierdzają czerwony samochód na OVAL, panel replaya, widok z góry oraz zbliżenie z boku i tyłu. To materiał o obsłudze replaya; nie używać go jako dowodu zmian w modelach A86.

Oryginał zachowano bez zmian i bez ponownego kodowania. Każdą nową wersję pionową, przycięcie albo montaż tworzyć jako osobny plik pochodny zgodnie z instrukcją. Nie rozciągać obrazu i nie przedstawiać powiększenia 390 × 844 jako nowego szczegółowego renderu 1080p. Poziome źródła i plansze z innych części pilota również zachować w oryginale; rozdzielenie ich paneli jest osobnym etapem montażu.

**Źródło:** [Task 02B — handoff](https://github.com/karllondor/Nitro-Wheelz-/blob/53baab7f075316357702c1e2e966c55eea08dd01/docs/dev/handoffs/v0167-task02b-player.md). Parametry i sumy kontrolne filmu: [manifest.json](manifest.json).

## Dostarczenie pilota

- Story ID: `2026-12-06-pr-118-archive-pilot`, v001; workflow 2.0, commit `e52e5970cdfa7dc679809e9a5995a2026113da75`.
- Manifest: [manifest.json](manifest.json). Metadane: gałąź `content-lab`.
- Folder: [2026-12-06_PR-118_Replay-Studio](https://drive.google.com/drive/folders/1d29zc3_jUj3g4JjDO0VQOD2y7SGFHQCS).
- Materiały: **READY_FOR_EDIT** do wyboru archiwalnego tematu. Zweryfikowano nazwy, foldery, rozmiary i SHA-256 zapisanych kopii.
- Brak: aktualnego czystego mastera 1080 × 1920; daty capture i SHA przedstawionego kodu pozostają nieznane.
- Publikacja: `not_started`; pilot nie uruchomił renderu odcinka ani publikacji. Wcześniejsze użycie materiałów: `unknown`.
- Dostęp potwierdzono dla konta uploadera. Dotek sprawdza dostęp we własnym środowisku przed montażem.
