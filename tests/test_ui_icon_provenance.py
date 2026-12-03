import hashlib
import json
from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / 'docs/dev/handoffs/v0166-task01/icon-provenance.json'
VECTORS = ROOT / 'game/assets/ui/v2/icons'


class UiIconProvenanceTests(unittest.TestCase):
    def test_supplied_vectors_and_approved_originals(self):
        manifest = json.loads(MANIFEST.read_text(encoding='utf-8'))
        entries = manifest['icons']
        self.assertEqual(len(entries), 93)
        self.assertEqual(sum(icon['source'] == 'approved' for icon in entries), 12)
        self.assertEqual(
            {file.stem for file in VECTORS.glob('*.svg')},
            {icon['name'] for icon in entries},
        )
        for icon in entries:
            with self.subTest(icon=icon['name']):
                vector = VECTORS / Path(icon['file']).name
                content = vector.read_bytes()
                self.assertEqual(hashlib.sha256(content).hexdigest(), icon['sha256'])
                self.assertIn('type="DPITexture"', vector.with_suffix('.svg.import').read_text())
                if icon['source'] == 'approved':
                    self.assertEqual(content, (ROOT / icon['origin']).read_bytes())
