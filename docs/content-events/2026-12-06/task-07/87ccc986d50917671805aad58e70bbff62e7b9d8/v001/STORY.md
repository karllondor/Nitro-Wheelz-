# Czerwone pasy na japońskim nawrocie

- Story ID `nw-pr120-touge`, rewizja `v001`, seria **Dev Log**, producent `agent`, filar **Drift**.
- CONTENT_PLAN zrekonstruowany z briefu i wykonanych ujęć. Pokazać czytelne oznaczenia Touge z góry i z kamery CHASE, zachować pary A/B oraz stan bariery przed i po uderzeniu w laboratorium.
- Kontrakt `2.1` z `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`. [Kontrakt](https://github.com/karllondor/Nitro-Wheelz-/blob/3582a3e3307eaa48db19a7dd3d1ab9b8fb166835/docs/content-lab/MEDIA_WORKFLOW.md)
- Task 07, materiał z 5 grudnia 2026, paczka z 6 grudnia 2026, Europe/London. Stan funkcji `lab`, źródłowy HEAD `87ccc986d50917671805aad58e70bbff62e7b9d8`. [Brief #55](https://github.com/karllondor/Nitro-Wheelz-/issues/55#issuecomment-7438822266) · [Draft PR #120](https://github.com/karllondor/Nitro-Wheelz-/pull/120)
- Test właściciela `notes` — kierunek przyjęty w rozmowie zadania, właściciel wskazał nierówne czerwone pasy i później odrzucił oddzielną grupę trzech białych kresek. Wynik testu końcowego właściciela pozostaje otwarty. [Handoff i ujęcia](https://github.com/karllondor/Nitro-Wheelz-/blob/87ccc986d50917671805aad58e70bbff62e7b9d8/docs/dev/handoffs/v0167-task07b-touge-marking-polish.md)
- Materiały **READY_FOR_EDIT**. [Manifest](manifest.json) · [Prywatny folder PR #120](https://drive.google.com/drive/folders/16qcSCs2tuIZsj0g8IftHsaEn10GHh-uk)

## Cel

Gracz ma czytać przebieg japońskiego nawrotu po czerwonych pasach i oznaczeniach przy krawędzi, także na pochyłej drodze.

## Przebieg

| Etap 5 grudnia | Co się wydarzyło | Ujęcie z manifestu |
| --- | --- | --- |
| Punkt wyjścia | W laboratorium były już dwa rodzaje czerwonej nawierzchni, wariant bez napisu i wariant z rzadkim 減速 oraz moduły barier. Ujęcie BEFORE do porównania poleru pokazuje pierwszą implementację, z pasami o odstępach liczonych wzdłuż osi trasy. | `nw-pr120-touge__before__hairpin-top__v001` |
| Próba po uwadze o nierównych pasach | Pasy dostały szerokość 1,08 m liczoną wzdłuż lokalnej stycznej i rozstaw środków 3,12 m liczony po malowanym pasie jezdni. Poprawiono kolor, szrafowanie i czytelność 減速. | `nw-pr120-touge__attempt__metric-hairpin-top__v001` |
| Próba po pierwszej uwadze o białych kreskach | Trzy kreski na początku zakrętu obrócono pod kąt szrafowania. W pierwszym podglądzie trzecia wypadła poza okno rozmieszczenia. Po jego wydłużeniu wróciła, ale cała grupa nadal odstawała położeniem. | `nw-pr120-touge__attempt__angled-two-blocks__v001` → `nw-pr120-touge__attempt__angled-three-blocks__v001` |
| Decyzja po ponownej uwadze właściciela | Usunięto osobną trójkę. Szrafowanie biegnie jednym ciągiem przy wewnętrznym poboczu. | `nw-pr120-touge__after__hairpin-top__v001` |
| Dowód z laboratorium | Dwa kadry z tej samej kamery pokazują barierę przed skryptowym zdarzeniem i otwór z odłamkami po uszkodzeniu trzech paneli. Testy geometrii, kolizji, puli i resetu są osobnym dowodem technicznym. | `nw-pr120-touge__proof__barrier-intact__v001` → `nw-pr120-touge__proof__barrier-impact__v001` |

Zachowane BEFORE przedstawia stan przed polerem 07B. Obydwie próby z białymi blokami są autentycznymi kadrami roboczymi.

## Pochodzenie i wynik

- Pełne kadry JPG z laboratorium Godot 4.7.2 stable, GL Compatibility, Linux Mesa llvmpipe. Ujęcia historii mają 1280 × 720, a dwie zachowane pionowe klatki A/B mają 540 × 1200. Auto to czerwona Łada, stałe światło dzienne i ta sama geometria testowej trasy trzech nawrotów. Identyczne skrypty kamery wiążą kadry głównej sekwencji.
- Archiwum Git to `8dfd9fc`, `8e4082a`, `fa09d3b` lub `87ccc98`, zależnie od pliku. Manifest rozróżnia commit archiwizujący, kod pokazany przed polerem oraz robocze stany pozostałych ujęć. Data kadru pochodzi z zapisu zachowanego pliku źródłowego. Backfill korzysta z istniejących ujęć.
- Potwierdzono geometrię oznaczeń i zachowanie bariery w izolowanym laboratorium. Testy telefonu i emulatora nie zostały wykonane. Wynik oprogramowanego renderera 540 × 1200 pozostaje pomiarem laboratoryjnym. [Testy i pomiary](https://github.com/karllondor/Nitro-Wheelz-/blob/87ccc986d50917671805aad58e70bbff62e7b9d8/docs/dev/handoffs/v0167-task07b-touge-marking-polish.md)

## Dla Dotka

- Hook do sprawdzenia w montażu — „Dlaczego trzy białe kreski wyleciały z zakrętu?”
- Proponowana sekwencja czterech kadrów z tej samej kamery i skali — `before__hairpin-top` → `attempt__metric-hairpin-top` → `attempt__angled-three-blocks` → `after__hairpin-top`. Para `proof__barrier-intact` i `proof__barrier-impact` nadaje się na osobną przebitkę.
- Przy przestawieniu na pion użyj źródła w pełnych wymiarach. Dwie pionowe klatki pokazują wyłącznie A/B napisu. Wcześniejsze użycie kadrów w odcinku ma stan `unknown`.

## Dostarczenie

- Zweryfikowano **28** pełnych oryginałów JPEG w istniejącym folderze na koncie Karllondor. Przesłano 24 i użyto 4 zgodnych kopii. Odczyt Drive potwierdził ID, folder, nazwę, rozmiar, SHA-256 i możliwość pobrania. Pliki zachowują oryginalne bajty.
- Braki `missing` obejmują porównywalny stan sprzed Task 07, pełne wideo, klipy 5–10 s, audio, materiał i pomiary z telefonu oraz prywatne pliki referencyjne z briefu. Brak końcowego werdyktu właściciela.
- Status odcinka `draft`.
