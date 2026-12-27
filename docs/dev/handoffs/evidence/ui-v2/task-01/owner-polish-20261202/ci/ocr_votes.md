# Exported-runtime OCR: focused primary captions (tesseract 5.3.4, the CI's version; `tools/qa_platform_runtime.find_text`)

`find_text` accepts a label when at least 2 of its 7 preprocessing variants read it (and outnumber dissenting readings).
Votes measured on real renders (Xvfb + llvmpipe, `XDG_DATA_HOME` isolated), focused as in the QA flow:

| Caption | Window | pre-polish 9472ed0 | polish (2780a23) | + ring gap + word space (356505c) | + dark band (00fbc05, final) |
|---|---|---|---|---|---|
| DRIFT NOW | 1280x720 | 2/7 | 1/7 (CI: not found) | 3/7 | 3/7 |
| DRIFT NOW | 800x600 / 1920x1080 / 2560x1440 / 3440x1440 | – | 2 / 3 / 1 / – | 5 / 4 / 3 / 3 | 5 / 3 / 2 / 2 |
| RESUME | 1280x720 | 2/7 | 0/7 (CI: not found) | 0/7 | 3/7 |
| RESUME | 800x600 / 1920x1080 / 2560x1440 | – / 1 / 2 | – | – | 3 / 1 / 1 |
| FREE DRIVE (natural focus) | 1280x720 | – | – | – | 7/7 |

The QA runs at 1280x720 only. RESUME at 1920x1080 also failed on the pre-polish tree (1/7). Diagnosis by elimination on
the CI screenshots: removing only the white focus ring raised RESUME 0 -> 4/7 and DRIFT NOW 1 -> 3/7.
The QA tool and its thresholds are unchanged.
