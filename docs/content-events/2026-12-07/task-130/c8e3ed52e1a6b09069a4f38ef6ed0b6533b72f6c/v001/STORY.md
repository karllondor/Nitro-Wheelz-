# Raport o błędzie grafiki z pauzy

**Dev Log · NW-130-REPORT-BUG · v001 · 7 grudnia 2026 · Europe/London**

Na torze gracz naciska **REPORT BUG** i zachowuje historię gry z chwili zgłoszenia. Przed eksportem widzi pojedynczy kadr oraz decyduje, czy dołączyć go do pliku ZIP. W Builderze może zgłosić zdarzenie z otwartego edytora.

| Etap | Ujęcie i decyzja |
| --- | --- |
| Before | Pauza z QA69, portret 540 × 960. Widoczne trzy podstawowe działania. |
| Pierwsza próba | Pięć ujęć 540 × 960. Po obejrzeniu podglądu zwiększyliśmy jego wysokość i doprecyzowaliśmy stan dołączenia obrazu. |
| After | Pięć natywnych ujęć 1080 × 1920. Widoczny stan OFF, opis notatki, eksport ZIP, katalog raportów i wejście w Terrain Builderze. |

**CONTENT_PLAN** Zachować pauzę z QA69, pokazać przejście do lokalnego ZIP w portrecie i historię sesji. Używać wyłącznie profilu syntetycznego.

**Dla montażu.** Zacznij od pauzy przed zmianą, zestaw ją z końcową pauzą, potem pokaż podgląd ze stanem OFF i katalog ZIP. Zakończ akcją w Builderze. ID kolejnych ujęć są w manifeście. Kadry porównawcze mają tę samą proporcję i różne natywne rozdzielczości. Wszystkie obrazy powstały na izolowanym profilu gry pod Godot 4.7.2, X11 i Mesa llvmpipe. Mamy wyłącznie statyczne ujęcia. Lista Saved Reports w materiale pokazuje bieżącą sesję. Weryfikacja poprzedniej sesji ma osobny test po przerwaniu procesu.

**Pochodzenie.** Pauza przed zmianą pochodzi z `634836da509bf833c24d3d9f1f8c7696a07d659c`. Pierwszą próbę zapisano z niezatwierdzonego drzewa roboczego. Ostateczny interfejs pochodzi z `c8e3ed52e1a6b09069a4f38ef6ed0b6533b72f6c`. Plików źródłowych nie archiwizowano w Git. Wszystkie raporty i wpisy w ujęciach są syntetyczne. Przyczyna rzeczywistej awarii właściciela pozostaje nieustalona.

**Dostawa.** READY_FOR_EDIT. Jedenaście pełnych oryginałów na prywatnym Drive. Sprawdzono identyfikatory, folder nadrzędny, liczbę bajtów i SHA-256 każdego pliku. Publikacja odcinka pozostaje w stanie draft. Test właściciela ma status NOT RUN. [Oryginały](https://drive.google.com/drive/folders/1Ba-rnLUJsmI6jsDvnDLpshrLov1q5Wpx) · [Manifest](manifest.json)

**Workflow** v2.1 z `3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`. Producent agent Codex. Filar Create. Osobna paczka metadanych dla kolektora gałęzi content-lab. [Zadanie #130](https://github.com/karllondor/Nitro-Wheelz-/issues/130) · [PR #131](https://github.com/karllondor/Nitro-Wheelz-/pull/131)
