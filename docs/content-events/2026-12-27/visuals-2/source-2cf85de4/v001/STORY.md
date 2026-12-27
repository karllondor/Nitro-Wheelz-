# Nitro Wheelz dostaje nową grafikę

- Story ID / revision: visuals-2 / v001 · Seria: Dev Log · Producent: agent
- Workflow: 2.2 / 7a96eea7453bc14135943d0c47546584bcced777
- Stan funkcji: implemented na gałęzi roboczej, bez merge · Test właściciela: not_run
- Materiały: WAITING_FOR_UPLOADER · Manifest: [manifest.json](manifest.json)

## Cel

Gracz ma od pierwszej sekundy widzieć lakier, asfalt, światło i świat, które wyglądają jak dopracowana kolekcja modeli.

## Przebieg

| Etap | Co wyszło | Decyzja |
|---|---|---|
| Before | Rozmyty asfalt, stożkowe drzewa, puste niebo nad horyzontem, miasto nocą bez świateł | Kod 790d5eed |
| Próba | Asfalt o zachodzie wyszedł brązowy jak ziemia, czerwona Łada w słońcu różowa | Balans bieli jezdni, słabszy połysk lakieru w wyścigu |
| Próba | Nowa trawa zgubiła obrazek trawy właściciela; wykrył to test | Obrazek wrócił do shadera jako wzór pola |
| Próba | Felgi E30 i Łady w garażu wyszły ciemniejsze niż przed zmianą | Usunięte przyciemnianie metalu według wysokości |
| After | Kamień i guma na jezdni, góry na horyzoncie, okna w mieście, kłębiący się dym | Kod 2cf85de4 |

## Wynik

Pełny zestaw testów Godot przeszedł lokalnie. Obrazy to rendery programowe, nie telefon.

- Materiał pokazuje: wygląd tych samych ujęć przed i po.
- Materiał nie dowodzi: płynności, wyglądu na telefonie ani jakości jazdy.
- Kolejne ujęcie: czysty drift 5–10 s o zachodzie, pion, z telefonu.

## Kontrola jakości

SOURCE_QUALITY: REVIEW_REQUIRED. Obrazy obejrzał tylko producent. Bez niezależnej oceny nie wolno ich montować ani publikować.
