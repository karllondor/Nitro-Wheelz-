# Rozruch Nitro Hybrid zachowuje barwę silnika

- PR #135 · `2e1bf756da594aa9eeecb4248112321a1eb72fde` · Dev Log 2.2 · 2026-12-10
- CONTENT_STATUS **READY_FOR_EDIT** · SOURCE_QUALITY **REVIEW_REQUIRED**
- [Manifest](manifest.json) · [WAV i pomiary na Drive](https://drive.google.com/drive/folders/1nhiJeo1rqIbBuK8BwaLEhcM1aoEA6E12) · [Handoff](../../dev/handoffs/issue-135-hybrid-startup.md)

Owner zgłosił niezgodność między rozruchem a dalszą pracą HYBRID w LAB `68de13e`. W tej wersji po rozruchu zaczynał pracować inny tor wydechowy. Teraz zazębienie rozrusznika OPUS i zapłony korzystają z tego samego zegara wału HYBRID. Pięć aut zachowało swoje konfiguracje banków i wydechu. Testy desktopowe wykazały ciągłość fazy i zmianę obrotów 0–7 RPM przy przejściu do RUN.

Dla Dotka pierwsze materiały do oceny to `KAIJU-STARTUP-01-02.wav` i `LADA-13B-STARTUP-01-02.wav`. Fragment 01 to poprzedni LAB, a 02 aktualny. Zakresy 0–2,0 s i 2,4–4,4 s. Dla pełnego przejścia od rozruchu do jazdy użyj odpowiedniego `*-DYNAMICS.wav`. Pasek rozruchu zaczyna się około 0,2 s, przyspieszanie około 2,4 s, odjęcie przy 6 s. To proceduralne rendery offline na tym samym śladzie. Archiwum zawiera oba tryby, WAV bez korekcji głośności, CSV oraz ślady ze scen wyścigu. Odsłuch redakcyjny i test fizycznego telefonu pozostają otwarte.
