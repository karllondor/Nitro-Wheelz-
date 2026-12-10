"""Copy and crop the repo images used by index.html into ./assets.

Run from the repository root:
  python3 docs/content-events/2026-12-10-reel-gas-pedal-before-after-v001/project/prepare_assets.py
"""
import shutil
from pathlib import Path
from PIL import Image

here = Path(__file__).resolve().parent
out = here / "assets"
out.mkdir(exist_ok=True)
for f in ["nw_initials.png", "nitro_wheelz_logo_pavement.png"]:
    shutil.copy(Path("game/assets/brand") / f, out / f)

ev = Path("docs/dev/handoffs/evidence")
# issue #25: pedals, left pane = before, right pane = after (980x450, panes of 490)
p = Image.open(ev / "issue-25-pedals-before-after.png").convert("RGB")
p.crop((0, 0, 490, 450)).save(out / "pedal_before.png")
p.crop((490, 0, 980, 450)).save(out / "pedal_after.png")
# issue #25: full HUD, left = before, right = after (910x1000, panes of 455);
# lower part only (car + controls), the score pop-ups above are unrelated to the pedal change
s = Image.open(ev / "issue-25-screen-before-after.jpg").convert("RGB")
s.crop((0, 470, 455, 1000)).save(out / "screen_before.jpg", quality=95)
s.crop((455, 470, 910, 1000)).save(out / "screen_after.jpg", quality=95)
# issue #28: GAS look, NIGHT row, columns: before rest | before pressed | after rest | after pressed
g = Image.open(ev / "gas-minimap/gas_before_after.jpg").convert("RGB")
g.crop((626, 664, 929, 976)).save(out / "gas_rest.jpg", quality=95)
g.crop((939, 664, 1242, 976)).save(out / "gas_pressed.jpg", quality=95)
print("assets ready in", out)
