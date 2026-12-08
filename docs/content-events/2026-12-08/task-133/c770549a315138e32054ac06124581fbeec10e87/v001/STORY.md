# Five engine voices in one panel

Dev Log · #133 · PR #135 · source `c770549a315138e32054ac06124581fbeec10e87`

The three-voice baseline is in [the previous editorial handoff](https://github.com/karllondor/Nitro-Wheelz-/pull/137). The integrated candidate keeps STOCK as the first sound in a normal race. The existing Quick Panel can switch through OPUS 2.0, ASTRA 2.0, OPUS 2.1 and ASTRA 2.1 during the same run.

The first integration check stopped at a packed telemetry array conversion during PLAY TRACE. The corrected integration rendered all five clips from the same five-second synthetic KAIJU acceleration trace using ACOUSTIC and 0 dB trim. A second rendering with different mixer pulls reproduced each clip byte-for-byte. Use the common throttle rise for cuts between voices. Leave headroom changes separate from the originals.

Choose sounds in STOCK, OPUS 2.0, ASTRA 2.0, OPUS 2.1, ASTRA 2.1 order. The manifest links five original stereo WAVs at 22.05 kHz and 16 bit, verified against the private Drive bytes. The controlled trace is suitable for comparing sound character. Physical Android listening and Owner PASS are pending. [Private originals](https://drive.google.com/drive/folders/1eJ8MC4w7CPaOhNjtJM-ACjirPBvGX-8k)
