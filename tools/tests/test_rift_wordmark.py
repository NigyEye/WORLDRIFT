"""Проверки исходника надписи и атласа, который читает клиент."""
import base64
import io
from pathlib import Path
import re
import unittest
import xml.etree.ElementTree as ET

from PIL import Image
import resvg_py
import zstandard


ROOT = Path(__file__).resolve().parents[2]
MASTER = (ROOT / 'assets/ui/RiftWordmark.svg').read_text('utf8')
DATA = (ROOT / 'src/client/RiftWordmarkData.luau').read_text('ascii')


class WordmarkTests(unittest.TestCase):
    def test_slices(self):
        svg = ET.fromstring(MASTER)
        slices = [(g.get('id'), int(g.get('data-left')), int(g.get('data-width')))
                  for g in svg if g.get('data-left')]
        packed = [(name, int(x), int(width)) for name, x, width in
                  re.findall(r'\{"(\w+)",(\d+),(\d+)\}', DATA)]
        self.assertEqual(packed, slices)
        self.assertEqual(len(slices), 12)
        self.assertEqual(len(set(name for name, _, _ in slices)), 12)
        self.assertEqual(slices[6][0], 'Rift')
        edge = 0
        for name, x, width in slices:
            self.assertGreaterEqual(x, edge, name)
            self.assertGreater(width, 0)
            edge = x + width
        self.assertLessEqual(edge, int(svg.get('width')))

    def test_pixels(self):
        image = Image.open(io.BytesIO(resvg_py.svg_to_bytes(svg_string=MASTER))).convert('RGBA')
        self.assertLessEqual(max(image.size), 1024)
        self.assertIn(f'Size = Vector2.new({image.width},{image.height})', DATA)
        encoded = re.search(r'Pixels = "([^"]+)"', DATA).group(1)
        raw = zstandard.ZstdDecompressor().decompress(base64.b64decode(encoded))
        self.assertTrue(raw == image.tobytes(), 'Выполните python tools/build_rift_wordmark.py')
