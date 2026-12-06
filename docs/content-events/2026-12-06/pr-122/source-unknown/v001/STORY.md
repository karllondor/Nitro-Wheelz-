# A86 i Wheel Factory — notatka dla Dotka

Powiązanie: [PR #122](https://github.com/karllondor/Nitro-Wheelz-/pull/122), materiały warsztatu issue #109. To historia oparta na zapisanym checkpointcie, nie deklaracja aktualnego statusu wydania.

**Pochodzenie:** sześć obrazów pilota skopiowano z commitu archiwizującego `3eb8de9bb3c2e542e73fddaee2a73c1664a8e3bb`. Nie ustalono osobnego SHA kodu użytego do wyrenderowania każdego obrazu. Commit, z którego pobrano plik, nie jest automatycznie commitem przedstawionego builda. Dokładne ścieżki i sumy kontrolne są w [manifest.json](manifest.json).

## Przebieg udokumentowanych prac

**Cel.** Przenieść dwa koncepty A86 do gry jako osobne auta oraz stworzyć proceduralne, wielokrotnie używalne koła. Koła stanowią osobny etap warsztatu; ich dokumentacja mówi o pomiarze źródła AI i budowie nowej geometrii skryptami.

**Pierwsza próba.** Pierwsza wersja karoserii zamieniała teksturę AI w płaskie obszary kolorów na uproszczonej siatce. Zachowano ją w katalogu `v1_rejected_flat_colour`.

**Informacja zwrotna.** Opis metody odnotowuje odrzucenie tej wersji przez właściciela: poszarpane granice kolorów, niedopracowane lampy i wgnieciony błotnik. Nie sprowadzać całej przyczyny do samego zmniejszenia liczby trójkątów.

**Zmiana.** Wersja v2 zachowała wygląd źródła przez wypalanie tekstury na przebudowanej siatce. Późniejszy audyt szkła wykazał falujące powierzchnie, nierówne brzegi i białe smugi. Dokumentacja wiąże część problemu z klasyfikowaniem szyby po kolorze: odbicia w teksturze były traktowane jak fragmenty lakieru. Glass v3 wprowadziło geometrycznie wyznaczane, wygładzone tafle i uszczelki.

**Stan opisany w checkpointcie.** Galeria wskazuje zintegrowane modele Godot po glass v3 i kandydata QA. Akceptacja właściciela na telefonie pozostaje w tym dokumencie oczekująca. Starsze porównanie źródło → model HQ pochodzi **sprzed glass v3**. To nie jest finalne porównanie wszystkich poprawek.

**Następne kroki / braki.** Potrzebne są aktualne nagrania A86 w grze i potwierdzenie testu właściciela. Galeria mówi wprost, że na tym checkpointcie nie nagrano filmów A86. Oryginalne konceptowe GLB i wysokopoligonowy master koła nie są dołączone do repo. Nie dopowiadać rezultatu nowszych prac na podstawie tych obrazów.

## Jak wykorzystać pilot

| Materiał | Rola w historii |
|---|---|
| `01_a86_kitsune_source_vs_built_hq.jpg` | Źródło AI po lewej, model HQ po prawej; etap sprzed glass v3 |
| `02_a86_kitsune_v1_rejected_nine_closed.jpg` | Odrzucona wcześniejsza próba |
| `03_a86_kitsune_glass_before_race_tint.jpg` | Problem szkła przed poprawką |
| `04_a86_kitsune_glass_after_race_tint.jpg` | Odpowiadające mu widoki po poprawce |
| `05_a86_kitsune_day_current_snapshot.png` | Pojedynczy kadr Godot aktualny w opisanym checkpointcie |
| `06_wheel_factory_v2_closeups.jpg` | Osobny wątek: detale proceduralnych kół |

Oryginały zachowano bez zmian, także obrazy poziome i wielopanelowe. Nowe przycięcia lub rozdzielone panele należy tworzyć jako **osobne pochodne zgodnie z instrukcją montażu**, zachowując proporcje, źródło oraz oznaczenia przed/po. Nie nadpisywać oryginałów. Numeracja plików to kolejność w paczce, nie pełna chronologia projektu. Nie włączać filmu replaya z PR #118 do tej historii jako dowodu działania A86.

**Źródła:** [galeria](https://github.com/karllondor/Nitro-Wheelz-/blob/3eb8de9bb3c2e542e73fddaee2a73c1664a8e3bb/docs/review/issue-109/REVIEW_GALLERY.md), [metoda A86](https://github.com/karllondor/Nitro-Wheelz-/blob/3eb8de9bb3c2e542e73fddaee2a73c1664a8e3bb/docs/car_factory/a86/README.md), [glass v3](https://github.com/karllondor/Nitro-Wheelz-/blob/3eb8de9bb3c2e542e73fddaee2a73c1664a8e3bb/docs/review/issue-109/02_a86_cars/glass_v3/README.md), [Wheel Factory](https://github.com/karllondor/Nitro-Wheelz-/blob/3eb8de9bb3c2e542e73fddaee2a73c1664a8e3bb/docs/car_factory/wheel_factory_v2/README.md).

## Dostarczenie pilota

- Story ID: `2026-12-06-pr-122-archive-pilot`, v001; workflow 2.0, commit `e52e5970cdfa7dc679809e9a5995a2026113da75`.
- Manifest: [manifest.json](manifest.json). Metadane: gałąź `content-lab`.
- Folder: [2026-12-06_PR-122_A86-WheelFactory](https://drive.google.com/drive/folders/1gD1l8mxl4bKLc7p3GPpKQjT0n14KgTA5).
- Materiały: **READY_FOR_EDIT** do wyboru archiwalnego tematu. Zweryfikowano nazwy, foldery, rozmiary i SHA-256 zapisanych kopii.
- Brak: aktualnego czystego mastera 1080 × 1920; daty capture i SHA przedstawionego kodu pozostają nieznane.
- Publikacja: `not_started`; pilot nie uruchomił renderu odcinka ani publikacji. Wcześniejsze użycie materiałów: `unknown`.
- Dostęp potwierdzono dla konta uploadera. Dotek sprawdza dostęp we własnym środowisku przed montażem.
