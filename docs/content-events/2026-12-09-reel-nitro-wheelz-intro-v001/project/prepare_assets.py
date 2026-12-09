"""Copy and crop the repo images used by index.html into ./assets.

Run from the repository root:
  python3 docs/content-events/2026-12-09-reel-nitro-wheelz-intro-v001/project/prepare_assets.py
"""
import shutil
from pathlib import Path
from PIL import Image

here = Path(__file__).resolve().parent
out = here / "assets"
out.mkdir(exist_ok=True)
for f in ["loading_screen.jpg", "nw_initials.png", "nitro_wheelz_logo_pavement.png"]:
    shutil.copy(Path("game/assets/brand") / f, out / f)

# Top-right phone screen of the 3x2 free-drive/lessons sheet
a = Image.open("docs/dev/handoffs/evidence/issue-27-free-drive-and-lessons.jpg")
cw = 1370 / 3
a.crop((int(2 * cw) + 4, 4, int(3 * cw) - 4, 1005 - 4)).save(out / "drive.jpg", quality=95)

# Track-editor row of the three-circuits runtime sheet
b = Image.open("docs/dev/handoffs/evidence/three-circuits/linux-godot-runtime.jpg").convert("RGB")
for i, (x0, x1) in enumerate([(0, 223), (275, 498), (550, 773)]):
    b.crop((x0, 0, x1, 488)).save(out / f"editor{i}.jpg", quality=95)
print("assets ready in", out)
