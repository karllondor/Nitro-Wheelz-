# Kabina nowego auta rzuca pełny cień

Dev Log · `vehicle-glass-shadow` · v002 · 7 grudnia 2026 · producent agent. Stan funkcji implemented. Test właściciela NOT RUN.

**CONTENT_PLAN** Uzupełnić cień kabiny i zachować zgodne kadry przed i po zmianie. Fuji Speedway Short, trzy pory światła i trzy tryby kamery, plus kontrola warsztatowa A86.

**Workflow** v2.1 · `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`.

**CONTENT_STATUS** `READY_FOR_EDIT`. Zapisano 162 z 162 natywnych obrazów PNG. Rozmiar, folder, nazwy i SHA-256 sprawdzono względem oryginałów. [Drive](https://drive.google.com/drive/folders/1IO2OazwIKcNAsrRQsKpcJLAMqa_GrNCx) · [Manifest](manifest.json)

## Co widać

W pierwszym kadrze słońce przechodziło przez kabinę KITSUNE i wycinało jasne fragmenty w cieniu. Po zmianie szyby domykają obrys kabiny. Przezroczyste szyby w obrazie nadal zachowują swoje przyciemnienie i odbicia.

Pary porównawcze mają tę samą pozycję auta, kamerę i światło. Plansza warsztatowa pozwala zobaczyć obrys z góry i po zmianie pozy. Na Fuji widać tę samą zmianę w Top Down, Chase, Chase Close i Replay Studio przy DAY, DAWN i GOLDEN HOUR.

## Dla Dotka

- Hook: „Dlaczego w cieniu KITSUNE brakowało kabiny?”
- Zacznij od pary warsztatowej KITSUNE z góry, jeśli jest dostępna. Wybierz obie klatki z tego samego `shot_id`.
- Przejdź do pary `vehicle-glass-shadow-kitsune-replay-golden-hour` i kadru `vehicle-glass-shadow-kitsune-chase-dawn`. Kadruj na auto i fragment asfaltu w cieniu.
- Źródła to pełne obrazy 1280 × 720. Do pionowego odcinka zachowaj proporcje auta i użyj oryginałów po ich identyfikatorach.
- Odcinek jest szkicem. Pomiary wykonano programowo na Linuksie. Akceptacja na telefonie i publikacja oczekują na oddzielne rozstrzygnięcie.

## Pochodzenie

Dopasowane źródło bazowe `634836da509bf833c24d3d9f1f8c7696a07d659c`, poprawka `54397941b2c8735f165ce700a21261159ad01606`. Kontrola warsztatowa używa tej samej poprawki i świadomie ukrywa caster w kadrze przed. Macierz pokazuje rzeczywistą scenę Replay Studio uruchomioną z ustawioną próbką pozy. Wszystkie obrazy wyrenderowano programowo w Godot 4.7.2 OpenGL Compatibility. Nie było nagrania z telefonu.

## Uzupełnienie Chase Close

Dodaliśmy 18 dopasowanych par z Fuji w DAY, DAWN i GOLDEN HOUR. Ujęcia zarejestrowano z natywnego framebufferu OpenGL ES 3.2 na Mesa llvmpipe. W porównaniu z góry najlepiej widać obrys kabiny, a Chase Close pokazuje położenie cienia przy zmianie kamery. Do montażu można wykorzystać parę `vehicle-glass-shadow-kitsune-gles-chase-close-golden-hour`. Fizyczny Android oczekuje na QA. [Oryginały](https://drive.google.com/drive/folders/1IO2OazwIKcNAsrRQsKpcJLAMqa_GrNCx)

[Draft PR #142](https://github.com/karllondor/Nitro-Wheelz-/pull/142)
