# ui_desktop_layout_test — 150 s limit in the local full suite (pre-existing, data-dependent)

Local machine (4 cores, Godot 4.7.2 headless, `--audio-driver Dummy`). `tools/run_godot_checks.sh` stopped twice at
`ui_desktop_layout_test` ("did not finish within 150s"; test 81 of the list); everything before it passed.

Diagnosis (temporary trace lines, since removed; /proc thread sampling instead of gdb, ptrace_scope = 1):
- not a hang: the main thread was at 100 % CPU making progress (pc profile done, web 800x600 in progress at 150 s);
- every page build is ~7-25x slower than with a fresh profile (menu added in ~800 ms vs ~110 ms) because the earlier
  tests of the suite leave ~12 saved QA tracks and run records in user:// that the menus build cards / outlines for.

Same saved data (copy of the suite's XDG_DATA_HOME), standalone run:
- this branch (owner polish):       188 s, PASS
- owner-review tree 56c6a53:        186 s, PASS
- this branch, fresh profile:        21-22 s, PASS (7 runs, foreground / background / runner-style launch)

=> pre-existing and not caused by this change; the runner limit was NOT changed. GitHub CI passed the same test at 9472ed0.
The tests after it were run with the runner's own logic (`run_godot_checks_remaining_after_stall.log`): all PASS; the
Park LAN round script (`tools/test_net_rounds.py --park`) is timing-flaky on this loaded machine (1 of 3 runs fully
green; the failures were at different checks: stunt_end, remote height) and `--damage` passed twice; networking code is
untouched by this branch.
