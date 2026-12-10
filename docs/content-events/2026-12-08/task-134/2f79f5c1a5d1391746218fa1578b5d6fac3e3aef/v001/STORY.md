# Ile śniegu widać pod oponą Łady?

Karll zestawił dwie wersje Drift Parku. Winter 2.0 pamiętał przejazdy obu samochodów, działał z fizyką i Replay Studio, ale spod Łady wychodziły ciemne pasy. Oddzielny eksperyment Sola pokazał ściany kolein wycięte w 95 mm śniegu. Przy ziemi ich krawędzie tworzyły powtarzalne ząbki. Karll chciał zachować to, co działało w grze, i poprawić przekrój śladu.

Astra odtworzyła ten sam przejazd na trzech wersjach powierzchni. W pierwszej zapisywała dokładną granicę kontaktu każdej opony i oświetlała jej profil. W drugiej podzieliła istniejącą drogę na drobniejsze trójkąty tylko w pobliżu interesującego miejsca. Pierwsza próba z osobnymi płaszczyznami zajęła około 2,6 GiB. Po przycięciu trójkątów do lokalnych kwadratów udało się ukończyć trasę. Pierwsze kadry makro pokazały głównie drzwi zaparkowanej Łady, więc całą serię powtórzono z przeciwnej strony pętli.

Wariant C dobiera sposób rysowania do jakości i odległości. Na prostej opona o nominalnej szerokości 234 mm zostawiła zmierzony ślad 240 mm przy próbkowaniu co 40 mm. Na ukośnej linii drobniejsza siatka zmniejszyła wahania krawędzi. Po dziesięciu okrążeniach ilość unoszonego puchu spadła do około 6% wskaźnika pierwszego przejazdu. Na zdjęciu z LAN dwie czerwone Łady dzieli niecałe dziesięć metrów i jedna para kolein.

Długi objazd Parku ujawnił jeszcze jedną cenę dodatkowego szczegółu. Gość nie zdążył odzyskać ponad pięciu megabajtów danych podczas ponownego połączenia. W końcowej wersji gra najpierw przywraca stan potrzebny do jazdy. Potem spokojnie dosyła historyczne krawędzie kaflami. Oba samochody ukończyły próbę, także po zamianie gospodarza.

**Wybór do jazdy próbnej to C z pokrywą 95 mm.** Na LOW wspólny p95 z dwóch przebiegów desktopowych wyniósł 108,0 ms, przy 119,3 ms Winter 2.0 na tym samym rendererze programowym. Wymuszona lokalna geometria B osiągnęła 436,5 ms. Natywny film pokazuje 120 kolejnych klatek deterministycznego przejazdu odtworzonych w tempie 24 kl./s. Osobny APK przeszedł próbę emulatora Android API 35. Ocena wyglądu przez Karlla i długa jazda na fizycznym telefonie pozostają otwarte.

## Materiały do montażu

* [Trzy implementacje](https://drive.google.com/file/d/1ibjXzcJoWedumnpEmzPoc-FuaQAA6J7k/view) · [Metody przy jednakowych 55 mm](https://drive.google.com/file/d/1JRoMEoQeEvuwSw1jgcU1cinAIKXkfqwb/view)
* [Pełny film pionowy](https://drive.google.com/file/d/1m0xsPkFxj-h9x0BHkABsFL95ZUqMaRpv/view) · [Dwie Łady we wspólnej sesji](https://drive.google.com/file/d/1ogcwRDtFnAziyPAkdMM4MKximoNPE9RE/view)
* [Oryginalne obrazy](https://drive.google.com/drive/folders/1xj2_b4K7laRwdjoTvFeOZ5MNzfny_hvG) · [Kompletny pakiet, próby i 120 klatek źródłowych](https://drive.google.com/drive/folders/19HWSaZkTS31cOBQjMgOIcq_98pJuxBMt)

Materiał prywatny do przygotowania Dev Log. Kamera, trajektoria i warstwa Sola należą do jego osobnego LAB-u. Kontrolowane porównania technik, głębokości i próbkowania mają własne plansze z identycznymi warunkami. Brak nagrania fizycznego telefonu oraz decyzji o wydaniu.
