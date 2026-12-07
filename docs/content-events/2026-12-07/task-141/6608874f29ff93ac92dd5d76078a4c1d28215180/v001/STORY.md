# Gdy znika asfalt

Gracz zgłosił zanik drogi, terenu i karoserii podczas jazdy oraz w Replay Studio na Androidzie. Osobno opisał szare powierzchnie zasłaniające drogę przy ruchu kamery w Track Builderze. Zespół odtworzył mały błąd głębi w edytorze. Przyczyna zaniku podczas jazdy pozostaje niepotwierdzona. [Zgłoszenie #141](https://github.com/karllondor/Nitro-Wheelz-/issues/141) · [Draft PR #144](https://github.com/karllondor/Nitro-Wheelz-/pull/144)

W edytorze użyliśmy tej samej trasy Touge i tego samego ustawienia kamery. Przy oddaleniu 1880 m pobocze zasłoniło 28 pikseli wnętrza asfaltu, a przy 1900 m zasłoniło 47. Po korekcie bliskiej płaszczyzny oba liczniki wskazały zero. Oryginały mają 1080 × 1920. Ujęcia 3 i 4 w parach QA/candidate odpowiadają obu pomiarom. Różnica jest mała na pełnym obrazie. Liczniki pochodzą z dodatkowych ujęć z oznaczonym asfaltem.

W wyścigu i w Studiu ustawiliśmy RYU-32 na Fuji. Przełączaliśmy projekcję cieni przy stałym czasie chmur i porównaliśmy cztery pory dnia. Desktopowy renderer wyświetlał asfalt, teren oraz karoserię. NIGHT daje dwa identyczne obrazy, ponieważ obie próby używają nocnego wariantu. Żaden z tych kadrów nie przedstawia awarii telefonu.

**Dla Dotka.** Zacznij od pary `141-qa-builder-3` i `141-candidate-builder-3`, pokaż licznik, potem zestaw `141-race-LOW-DAY-on` i `141-race-LOW-DAY-off`. Zakończ ujęciem Studio. Do identyfikatorów materiałów w manifeście dopisano `-v001`. Zachowaj pełną szerokość, jeśli pokazujesz skalę zmiany na drodze.

**CONTENT_STATUS READY_FOR_EDIT.** Trzydzieści pozycji wskazuje 26 zweryfikowanych plików. Źródłem jest Linux, Godot 4.7.2 i Mesa llvmpipe. Stan testu telefonu właściciela pozostaje otwarty. WORKFLOW_REF `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, Dev Log 2.1. [Manifest](manifest.json) · [Oryginały na Drive](https://drive.google.com/drive/folders/18l2PlDMw9BGtO3FEMoPBZZXY4yMlu4PY)
