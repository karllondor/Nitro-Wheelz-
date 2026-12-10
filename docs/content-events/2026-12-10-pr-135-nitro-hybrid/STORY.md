# Szósty głos w Nitro Audio LAB

- PR #135 · `68de13efd859331619decbb102ada6d9cf560990`
- Dev Log 2.2 · 10 grudnia 2026 r.
- CONTENT_STATUS **READY_FOR_EDIT** · SOURCE_QUALITY **REVIEW_REQUIRED** · Owner Phone QA **NOT RUN**
- [Manifest z hashami](manifest.json) · [Audio i oryginały na Drive](https://drive.google.com/drive/folders/1vPlnvxOwMedyYheQzWndY1Uojrr6WWFS) · [Raport techniczny](../../dev/handoffs/issue-135-nitro-hybrid.md)

Wcześniejsza próba Ownera wskazała rozruch OPUS 2.0 i głębię STOCK jako preferowane cechy. Poziom odniesienia w zestawie to A z mapą STOCK oraz B ze wspólną dynamiką OPUS 2.1. W C pracuje ta sama dynamika co w B. Przy pierwszej korekcie 13B widmo idle straciło energię w środku pasma. Dostosowano pobudzenie trybu wydechu przy małym przepływie i zrenderowano zestaw ponownie.

Do oceny redakcyjnej nadają się osobne klipy `KAIJU_start_ABC.wav`, `KAIJU_run_ABC.wav` i `LADA-13B_run_ABC.wav`. W klipach jazdy fragment B trwa od 8,0 do 15,6 s, C od 16,0 do 23,6 s. W klipach rozruchu czasy i jednorazowe korekty gainu zawiera `listening-order.json`. Materiał z porównania jest renderem proceduralnym z tego samego bezpośredniego toru Godota. Surowe rendery i CSV zawiera archiwum ZIP. Zadanie nie dostarcza nagrania z fizycznego telefonu. Weryfikacja materiału obejmuje zgodność bajtów z Drive, analizę PCM i telemetrię. Odsłuch redakcyjny oraz publikacja odcinka są otwarte.
