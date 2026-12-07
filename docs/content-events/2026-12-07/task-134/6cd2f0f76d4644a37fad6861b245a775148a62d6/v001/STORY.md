# Jak zmienia się ten sam zakręt zimą

W Parku czerwona Łada jedzie po tym samym asfalcie w obu sezonach. W zimowym wariancie ubity śnieg wydłuża hamowanie z 10,37 do 15,86 m. Na lodzie próba kończy się po 28,02 m. Wszystkie trzy pomiary zaczynają się przy 72 km/h i kończą przy 1,8 km/h.

## Przebieg prac

| Etap | Co widać w materiałach | Decyzja |
|---|---|---|
| Przed zmianą | Park i istniejąca trasa Render Quality Touge w czterech porach dnia na QA 0.1.69 | Zachować auto, pozycję, kamerę i godzinę dla obu sezonów. |
| Pierwsza próba | W dziennym Parku na górach widać pasma. Na Touge śnieg pokrywa szachownicę na starcie. | Zmniejszyć powtarzalność faktury i zachować farbę oznaczeń. |
| Strojenie | Na początku lód za późno wprowadzał auto w poślizg. W końcowym teście Łada przekracza 10° po 0,61 s na lodzie i po 0,68 s na suchym. | Dostroić reakcję obrotową i powrót przyczepności. |
| Po poprawce | Zimowa noc w Parku, zimowy dzień na Touge, boczny wyrzut spod kół oraz dwa portretowe widoki wyboru sezonu. | Pozostawić zimowe przejazdy w LAB do decyzji o osobnych wynikach. |

## Montaż dla Dotka

Proponowany początek brzmi „Ile metrów potrzebuje ta sama Łada, żeby wyhamować na lodzie?”. Zestawić dzienny Park przed zmianą z pierwszą próbą i końcowym kadrem WINTER DAY. Następnie zestawić parkowe klipy SUMMER i WINTER. Mają identyczny harmonogram wejść, sześć sekund, 24 kl./s i oryginalne klatki PNG 540 × 960. Od 0,7 s kierowca skręca, po 1,2 s krótko zaciąga ręczny, po 2,4 s kontruje, a od 4,75 s hamuje. Na koniec pokazać światła STOP w Parku nocą. Dokładne identyfikatory klipów i par zawiera manifest.

Ujęcia pochodzą z Godota na Linuksie, OpenGL Compatibility, Mesa llvmpipe. Kadry Park/Touge mają 450 × 700 px. Auto, punkt startowy i światło są zgodne w porównywanych parach. W poruszających się ujęciach pozycje auta rozchodzą się wskutek różnicy w przyczepności. Klipy nie zawierają audio. Kod bazowy i końcowy, pochodzenie WIP, daty i sumy SHA-256 są zapisane przy każdym pliku. Akceptacja prowadzenia na fizycznym telefonie pozostaje otwarta.

## Przekazanie

CONTENT_STATUS — WAITING_FOR_UPLOADER. Dziesięć oryginałów ma potwierdzone identyfikatory, rozmiary i SHA-256 na prywatnym Drive. Cztery porównawcze kadry Summer Park są identyczne bajt w bajt z ich przesłanymi odpowiednikami. Pozostałych 18 różnych plików przygotowano w pakiecie lokalnym. Automatyczna kontrola uprawnień zatrzymała przesłanie kolejnych niepublicznych materiałów. Wznowienie wymaga zgody właściciela na ten zestaw i folder. Publikacja odcinka oraz decyzja o wydaniu gry pozostają po stronie właściciela.

WORKFLOW_REF — main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835, Dev Log 2.1. CONTENT_PLAN zapisano przy przejęciu zadania. [Zadanie 134](https://github.com/karllondor/Nitro-Wheelz-/issues/134) · [Implementacja i wyniki](https://github.com/karllondor/Nitro-Wheelz-/pull/136) · [Prywatny folder](https://drive.google.com/drive/folders/1fvsW1rhy4_OFbYHQwDtypdi9Ed4daW39) · [Manifest](manifest.json)
